# Combat rules

How Rebelstar (single player) resolves shooting and close combat. Every
formula here is taken from the code, and the ones marked ✔ are checked against
the original routines running in a Z80 simulator by `tools/test_rules.py`
(reference implementation: `tools/rules.py`).

Notation: `rand(n)` is a uniform integer in `[0, n)` — the game's
`GetRandomNumberIn_A` (`$7A48`) with `RandomNumberMax = n`. Integer division
truncates unless stated. Unit fields are `unit+$nn` (40-byte records at
`$B608`), weapon fields `weapon+$nn` (16-byte records at `$F1FE`), map-cell
fields `cell+$nn` (10-byte records at `$F3E8`); see
[data-structures.md](data-structures.md).

## Random numbers (`$7A48`)

The generator adds together the R register, a ROM byte at `$06xx` (indexed by
R), a byte from a rolling 32-byte seed table (`$79F7`, which it also
increments) and the low byte of FRAMES, then rejection-samples: up to 255
attempts to get a value below `RandomNumberMax`, otherwise it returns
`RandomNumberMax/2`. It is not reproducible from a seed (R depends on exact
timing), so a port should simply use a good uniform RNG.

## Ranged fire

### Chance to hit ✔ (`$813F`)

```
P_aimed = weapon+$03 + unit.weaponSkill(+$10) * weapon+$04      (8-bit)
P_snap  = P_aimed / 2                                            ($99C4)
```

The distance to the target does **not** affect the chance; distance matters
through scatter, range and line of fire (below). Units whose weapon skill is
255 cannot enter fire mode (`$991C`).

### Action point cost ✔

```
aimedCost = APmax(+$06) * 8 / weapon+$06
snapCost  = APmax(+$06) * 8 / weapon+$07
```

The cost is checked before the shot (`$9202`) but only deducted after it
(`$9BF5`). Each shot uses one round from the object slot in use and from the
cached ammo count `unit+$01`; with 0 rounds the shot is refused.

### Weapons

Generated from the snapshot (weapon ids are map element ids):

| Id | Weapon | Ranged | Base % | +%/skill | Range (cells) | Falloff | Aimed AP div | Snap AP div | Max dmg H/D/S (ranged) | Melee row | Melee dmg H/D/S | Melee AP div | Ammo item |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 146 | LASER GUN | yes | 24 | 4 | unlimited | none | 8 | 16 | 22/17/12 | 0 | 5/4/0 | 48 | 167 |
| 147 | LASER PISTOL | yes | 16 | 2 | unlimited | none | 16 | 32 | 16/14/10 | 0 | 5/4/0 | 40 | 168 |
| 148 | LASER HEAD | yes | 35 | 0 | unlimited | none | 8 | 16 | 26/20/14 | 0 | 5/4/0 | 16 | 167 |
| 149 | PISTOL | yes | 55 | 0 | unlimited | none | 20 | 40 | 16/14/10 | 0 | 5/4/0 | 40 | 169 |
| 150 | AUTO-RIFLE | yes | 27 | 3 | unlimited | 6 | 10 | 16 | 24/24/14 | 0 | 5/4/0 | 40 | 170 |
| 151 | ZEEKER | yes | 40 | 0 | unlimited | none | 16 | 32 | 8/7/6 | 0 | 5/4/0 | 20 | 168 |
| 152 | BLAST TORCH | yes | 85 | 0 | 5 | none | 11 | 16 | 60/70/90 | 0 | 5/4/0 | 24 | - |
| 153 | LIGHT SABRE | no | 20 | 7 | - | 0 | - | - | - | 1 | 20/14/20 | 40 | - |
| 154 | PHOTON | yes | 4 | 2 | unlimited | none | 32 | 64 | 26/22/16 | 0 | 5/4/0 | 40 | 172 |

H/D/S = max damage against humans / droids / scenery (columns 0/1/2 of the
damage table, `$B14C`, 8 bytes per row, row = attack type). Example: a
Raider with weapon skill 4 and 18 APmax firing a laser gun has an aimed shot
at 40% for 18 AP, or a snap shot at 20% for 9 AP.

### On target or off target (`$9A6B`)

```
roll = rand(100)
if roll < P:  ON TARGET — the line is fired straight at the cursor point
else:         OFF TARGET — the target point is scattered, then fired at
```

A shot "on target" can still miss (something in the way), and a shot "off
target" can still hit the intended or another unit: what is hit is whatever
the fire line touches first.

### Scatter ✔ (`$9A7F`, `$81E9`)

Coordinates are global pixels (map cell × 16, cell centre +8).

```
m  = roll - P + 1                                  # miss margin, 1..100-P
L  = 2*max(|dx|,|dy|) + min(|dx|,|dy|)             # dx,dy = target - firer
M  = (m/2 + 1) * L                                 # 16-bit
for each axis (X then Y):
    D = (65 + rand(85 + P + P/2)) & 255            # 8-bit!
    q, r = divmod(M/8, D)
    if r < D/2: q += 1                             # sic: rounds up when r is SMALL
    axis += q if rand(100) >= 50 else -q
```

So the scatter grows with how badly the roll missed and with the distance,
and shrinks with a higher chance to hit.

**Bug — the game can hang.** `D` is computed in 8 bits. When
`85 + P + P/2 > 191` (P ≥ 71) the random term can reach 191, making `D = 0`;
the division loop at `$820F` then never terminates. Values 192..232 give a
tiny `D` and a wildly scattered shot. Only an **aimed Blast Torch** shot
(P = 85, carried by the Raiders' combat droids) gets there: a miss (15%)
hangs with probability ≈ 2/212, i.e. about 1 aimed Blast Torch shot in 700.
Reproduced in the simulator (`test_rules.py`). A port should compute `D` in
16 bits (`65..297`), which is evidently what was intended.

### The fire line (`$7DA9`, `$7E55`)

The line starts at the centre of the firer's cell and is stepped with a
Bresenham-style accumulator (`$7D92`: start at longest/2, add the shortest
length each step; on overflow subtract the longest and step diagonally). It
does not stop at the target point: it continues until

* it touches a pixel that is already set in the fire-mode view of the map
  (a hit — what was hit is the map cell under that pixel, `$8241`), or
* the weapon's range is used up: each orthogonal pixel costs 2 "bullet AP",
  each diagonal pixel 3, and the budget is `weapon+$02 * 16` (255 cells for
  everything except the Blast Torch, 5 cells), or
* it runs off the map. The view scrolls as the line crosses its edge.

Before tracing, the map is redrawn with the fire-mode graphics (`$D5F0`:
walls and scenery as solid shapes, units as circles) and the firer's own cell
is blanked, so **line of fire is pixel-exact against those shapes**. A port
that wants identical results must reproduce the fire-mode bitmaps, not just
cell occupancy.

### Range falloff ✔ (`$9B3F`)

```
reduction = bulletAPSpent / (8 * weapon+$01)
maxDamage = table[weapon+$0C][targetColumn] - reduction   (no damage if < 0)
```

`weapon+$01` is 255 (no falloff in practice) for every weapon except the
AUTO-RIFLE (6): it loses 1 max damage per 48 bullet AP — every 24 pixels
(1.5 cells) orthogonally or 16 pixels (1 cell) diagonally.

### Damage to a unit ✔ (`$7AA2`)

```
if maxDamage == 0: nothing
dmg = rand(maxDamage+1) + rand(maxDamage+1)        # 0..2*max, triangular
dmg -= target.armour (+$0D);            stop if <= 0
dmg -= cell.protection (+$07)           # cell the target stands on
                                        stop if <= 0
dmg  = min(dmg, target.constitution (+$09))
target.constitution -= dmg
```

If the target survives it loses morale ✔:

```
loss = 16 * ((dmg*8) / target.constitutionMax (+$08))   # 16 per 1/8 lost
target.morale (+$0C) -= min(loss, morale)
```

If it dies (constitution 0) the map cell reverts to what it stood on, it
drops its objects (`$90FE`), and (`$7B87`):

```
killerTeam.score += victim.points (+$02)          ($9D66, 16-bit scores at $778E)
killer.morale    += victim.points                 (clamped to moraleMax)
for every unit 200..254:
    morale += points/4, or -= points/4 if it is on the victim's team
```

(The analyser label `HandleFriendlyFire` at `$7BDC` is really "victim's team
loses morale"; renamed `VictimsTeamLosesMorale`.)

### Damage to scenery (`$9B6C`)

A hit on a map element below 146 that is not a unit:

```
max = table[weapon+$0C][cell+$03] - reduction         (stop if < 0)
destroyed if rand(max) + rand(max) >= cell.strength (+$04)   # 255 = indestructible
```

Note `rand(max)` here, not `rand(max+1)` as for units. A destroyed element
becomes empty floor (0) and the firer gains `cell+$05` morale (clamped).

**Bug:** the code means to add `cell+$05` to the team score too, but
`LD A,(IY+$05)` is immediately overwritten by `LD A,(team)` before
`CALL $9D66` (`$9BB1`, and `$9891` for melee), so the team scores its own
team number, 0 or 1. Harmless in practice: the scores are never read
([turns.md](turns.md)).

## Close combat

Moving into a cell resolves through `$789C` (`MovementAnalysisResult`):
moving into an **enemy unit** (result 0) is a melee attack on it; moving
into **blocked scenery** (result 1) is a melee attack on the scenery if it is
destructible. A unit standing on top of a friendly unit cannot attack
("NO COMBAT, YOU ARE MOVING PAST A FRIENDLY UNIT").

### Melee setup (`$975A`)

| | Chance to hit | Damage row | AP divisor B |
|---|---|---|---|
| Weapon in use (`weapon+$00` bit 0) | `weapon+$03 + skill` | `weapon+$0B` (0 = weapon butt, 1 = light sabre) | `weapon+$0D` |
| Unarmed | `20 + 2*skill` | `unit+$0F` (11 for every Raider: 6/2/0) | 40 |

Cost: `APmax*8 / B`, also added to `unit+$22` (AP used this turn).

### Melee on a unit (`$9797`)

```
hit if rand(100) < chance
damage as for a shot, with maxDamage = table[row][target+$0E]
```

There is no scatter and no line of fire. Armour and the target's cell
protection still apply.

### Melee on scenery (`$9832`)

No to-hit roll:

```
max = table[row][cell+$03]
destroyed if rand(max+1) + rand(max+1) >= cell.strength
```

with the same morale reward (and the same score bug) as shooting it.

## Movement costs (summary)

From `$789C`–`$79B3` (annotated in the analyser): the AP cost of entering a
cell is `cell[unit+$05]` (the unit's movement class: column 0, 1 or 2 of
the map-cell record; 255 = impassable for that class), +1 for a diagonal
move, ×2 if the unit is burdened. A unit can move through a friendly unit
only if the two units' sizes (`unit+$03`) sum to less than 21, and may not
end its move there. If fewer than 2 AP remain after a move, they are set to 0.

## Open questions

* Rows 5, 12 and 13 of the damage table are not used by any object. The
  PISTOL uses row 3, the LASER PISTOL's, so row 5 was probably meant for the
  PISTOL ([data-structures.md](data-structures.md)).
* Opportunity fire (`$A0AC`) reuses this shot code; how the reaction is
  triggered is covered in [turns.md](turns.md).
