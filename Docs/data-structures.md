# Rebelstar (single player): data structures

This document describes the in-memory data structures of the 48K single-player
Rebelstar (Julian Gollop, 1986) as found in `Games/Rebelstar1P.Z80`.

- The SkoolKit overlay `skool/annotations/data.ctl` labels and comments every table described here.
- `tools/dump_tables.py` decodes the tables. Run `python tools/dump_tables.py --json` to write `build/tables.json` for a port.
- Sections marked "generated" were produced by that script.
- Turn sequence, combat formulas and the AI are covered in their own documents.

All addresses are hexadecimal. XY pairs are stored **Y first** (low byte) and then X
(high byte). For example, `LD DE,($8BDC)` gives E=Y, D=X.

![The map](map.png)

*The 80×50 map at the start of the game, rendered with the game's own tiles and attributes. No units are on it yet: they are placed at the start of the first turn.*

## Memory map ($6000-$FFFF)

| Range | Contents |
|---|---|
| $6000-$607B | Machine stack (`CLEAR 24699`) |
| $607C-$60D0 | `USR 24700`: initialise, ask the difficulty level |
| $60D1-$6108 | Difficulty table: 28 pointers to unit `+$1D` (see [Difficulty](#difficulty-level)) |
| $6144-$62A1 | `USR 24900`: one game step (both sides' turns) |
| $62A2-$6BF5 | Computer player (Operatives) AI code and its variables |
| $6BF6-$7531 | AI data: waypoint lists, zone rectangles ($6FC6, 52×5 bytes) |
| $7532-$7602 | End-of-turn code |
| $7603-$774C | Element-id layouts (not yet identified; drawn from init via $7596) |
| $774D-$79F6 | Reinforcements, player turn loop, movement |
| $778E | Team scores (16-bit, `$778E + 2*team`) |
| $77B5 | Turn number |
| $79F7-$7A9B | Random number generator and its table |
| $7A9C-$9C25 | Combat, fire line, view, cursor, menus, text printer, object actions |
| $8872-$8BAC | Message text (messages 0-30) |
| $8BAD-$8BD7 | Pile buffer: scenery underneath, then (object, ammo) pairs |
| $9527-$9652 | Message text (messages 34-41) |
| $9C26-$9D24 | Shot explosion animation frames, plus a pointer list at $9D09 |
| $9D25-$9EDA | Explosion, stat adjust, load, deploy code |
| $9EDB-$9F96 | Message table: 47 × (pointer, length) |
| $9F97-$A081 | Message text (messages 42-46) |
| $A087-$A5F2 | Opportunity fire, special objects, unit info, coffee |
| $A5F3-$A705 | Sound effect definitions (20 bytes each) |
| $A706-$A7AA | Sound player |
| $A7AB-$A96A | Name table: 112 × (pointer, length) |
| $A96B-$AF4B | Name text |
| $AF4C-$B04B | Element id → name index (256 bytes) |
| $B04C-$B14B | Unit sprites by class and held object (4 × 32 words) |
| $B14C-$B1BB | Damage table (14 rows × 8 bytes, 3 used) |
| $B220-$B607 | Two 500-byte buffers. Only $B414 is used, by opportunity fire, and it is set to $FF at the start of each Raiders turn |
| $B608-$BEC7 | Unit records (56 × 40 bytes; id 255 is junk) |
| $BEC8-$BF2F | Screen line addresses (52 words, $4021, $4121, …) used by the fire-line plotter |
| $BF30-$C32F | Character set: codes 0-31 from $BF30, space onwards from $C030 |
| $C350-$D2EF | Map: 80 × 50 element ids |
| $D2F0-$D5EF | Element graphics (normal view): 256 × (tile address, attribute) |
| $D5F0-$D8EC | Element graphics (fire-mode view) |
| $D8ED-$D8EE | Fire cursor |
| $D8EF-$F1FD | 200 tiles of 16×16 pixels (32 bytes each) |
| $F1FE-$F3DD | Object records (30 × 16 bytes, ids 146-175) |
| $F3E8-$F99B | Map-cell records (146 × 10 bytes, ids 0-145) |
| $F99C-$FD83 | Floor objects: 200 × 5 bytes |
| $FD84-$FFFF | Unused (zero) |

## Element ids

Each map square holds one byte:

| Id | Meaning | Record |
|---|---|---|
| 0 | Floor | map cell 0 |
| 1-145 | Scenery: walls, doors, furniture, craters, plants | map cell (10 bytes at $F3E8) |
| 146-175 | Objects: 146-154 weapons, 155 dead body, 156-160 droid wrecks, 161-166 items, 167-172 ammunition, 173 coffee, 174 dead body | object (16 bytes at $F1FE), with a floor-object entry giving position, ammo and the scenery underneath |
| 200-219 | Raiders (team 0) | unit (40 bytes at $B608) |
| 220-254 | Operatives (team 1, computer) | unit |

The name of any element is `names[index[id]]`: the byte at `$AF4C+id` indexes the
(pointer, length) table at `$A7AB`. A `/` in a string is a line break.

There is a naming quirk: unit 240's record is a patrol droid (class 4, remains 159), but its name index
says ANDROID.

## Unit record (40 bytes, `$B608 + 40*(id-200)`)

Found by `GetUnitStatsFrom_A_Into_IX` ($87DE). Positions are **not** stored: a unit is
wherever its id is on the map. The game finds units by scanning the map ($8C67).

| Off | Name | Meaning |
|---|---|---|
| +$00 | class | 0 human, 1 sentry droid, 2 android, 3 master droid, 4 patrol droid, 5 combat droid. Selects the held-object sprite row at $B04C |
| +$01 | active_ammo | Ammo of the object in use (a copy of that slot's ammo); $FF = unlimited |
| +$02 | value | Kill value. The killer's team score and the killer's morale both rise by this. Every unit on the victim's team then loses value/4 morale, and every unit on the other team (the killer's) gains value/4 (the $9D81 clamp applies) |
| +$03 | size | Two friendly units can pass each other only if their sizes sum to < 21 |
| +$04 | remains | Object left on the square at death (155 body, 156-160 wrecks; 0 = none) |
| +$05 | move_class | Map-cell AP-cost column: 0 legs, 1 tracks/droid, 2 hover (patrol droid) |
| +$06/+$07 | ap_max / ap | Action points |
| +$08/+$09 | con_max / con | Constitution; 0 = dead |
| +$0A | wound_level | WOUNDED! while con < this |
| +$0B/+$0C | morale_max / morale | Morale ($FF for droids). Displayed as PANICKED…GREAT in bands of 32 |
| +$0D | armour | Subtracted from each hit |
| +$0E | body | Damage-table column: 0 flesh, 1 metal |
| +$0F | unarmed_row | Damage-table row used when fighting with no weapon (11 for humans) |
| +$10 | skill | Weapon skill |
| +$11 | strength | BURDENED when carried weight ≥ strength; pick-up refused if weight would reach 2×strength. Operatives' values ($C9-$CD) are also read by the AI ($68CD) |
| +$12 | team | 0 Raiders, 1 Operatives |
| +$13 | active_object | Object in use (copy of a slot), 0 = none |
| +$14 | cell_under | Element under the unit, put back when it moves off |
| +$15…+$1C | slot1…slot4 | Four (object, ammo) pairs |
| +$1D | arrival_turn | Deployed when it equals the turn number ($77B5). Values ≥100 are reinforcements: once all three DEFENCE LASERs ($D17B, $D18E, $D19D) are destroyed, $774D sets the value to `turn + (value-100)`. $FF = removed by the difficulty level |
| +$1E/+$1F | deploy_y / deploy_x | Top-left of the deployment rectangle |
| +$20/+$21 | stamina_max / stamina | Stamina. Below 32, AP are halved at turn start. Displayed as FEEBLE…GREAT |
| +$22 | ap_spent | AP spent this turn (movement, shots and melee add to it) |
| +$23 | stamina_cost_div | At turn start stamina loses round(2·spent / this) |
| +$24 | stamina_rest_div | …and gains round((budget − 2·spent) / this); $FF ≈ never |
| +$25/+$26 | deploy_h / deploy_w | Deployment rectangle size: position = base + rand(0..n−1). Up to 255 tries for a square that is not a unit and that the unit can enter |
| +$27 | flags | b0 droid (MEDI vs DROID PROBE), b1 can't pick up/drop, b2 can't change object, b3 objects are built in (not dropped at death), b4 switched off by a DROID KEY (can't be selected), b6 cleared each turn (never set), b7 on opportunity fire this turn (can't be selected) |

### Turn-start recovery ($617C)

This is done for each unit of the side about to move. It is included here because it
defines +$22…+$24; the turn document has the details.

```
budget = 2*ap_max ; if wounded: budget /= 2
spent  = min(2*ap_spent, budget)
stamina += -round(spent/stamina_cost_div) + round((budget-spent)/stamina_rest_div)   (clamped)
if stamina < 32: budget /= 2
ap = budget/2 ; ap_spent = 0 ; flags &= ~(b6|b7)
```

`round()` is `Divide_A_by_B_return_C_roundedtonearestint` ($8F04), which rounds halves up.

## Object record (16 bytes, `$F1FE + 16*(id-146)`)

Found by `GetStatsForWeapon_A_Into_IX` ($87FB), which is used for every object id.

| Off | Name | Meaning |
|---|---|---|
| +$00 | flags | b0 usable in combat, b1 ranged (fire mode, LOAD) |
| +$01 | ammo | Weapons: damage drops by 1 per 8×this bullet AP (only AUTO-RIFLE = 6; $FF never). Ammunition: rounds supplied by the pack |
| +$02 | range | Bullet range in squares (×16 pixels). Each pixel costs 2 orthogonal or 3 diagonal (BLAST TORCH = 5) |
| +$03 | to_hit | Base % to hit. Melee: + weapon skill |
| +$04 | to_hit_per_skill | Ranged: + this × weapon skill |
| +$05 | ammo_type | Object id of the ammunition that LOADs it |
| +$06 | aimed_factor | Aimed shot costs int(ap_max·8 / this) AP |
| +$07 | snap_factor | Snap shot costs int(ap_max·8 / this) AP |
| +$08 | weight | Counts towards BURDENED / too heavy |
| +$09 | bulk | Floor space: a square takes < 10 objects with total bulk < 21 |
| +$0A | priority | The highest object in a pile is the one shown on the map |
| +$0B | melee_row | Damage-table row in melee: 0 clubbing with a firearm, 1 LIGHT SABRE |
| +$0C | shot_row | Damage-table row for a shot |
| +$0D | melee_power | Melee costs int(ap_max·8 / this) AP |
| +$0E/+$0F | | Unused |

## Map-cell record (10 bytes, `$F3E8 + 10*id`, ids 0-145)

Found by `GetMapCellStatsFrom_A_Into_IY` ($880C).

| Off | Name | Meaning |
|---|---|---|
| +0…+2 | ap_legs, ap_tracks, ap_hover | AP to enter, per unit move class; $FF = impassable. +1 for a diagonal step, ×2 when burdened |
| +3 | body | Damage-table column when shot or hit (always 2 = scenery) |
| +4 | toughness | Destroyed when the two damage dice total ≥ this; the square becomes floor (0). $FF indestructible |
| +5 | value | Added to the attacker's morale when destroyed (see quirks) |
| +6 | see_through | 1 = shots and sight pass. In the fire-mode view, see-through squares are drawn blank |
| +7 | protection | PROTEC: subtracted from damage to a unit standing on it |
| +8 | key | Moving into it while using this object operates it (171 KEY), costing round(ap_max/4) |
| +9 | becomes | …and it turns into this element (SECURITY DOOR 66/67 ↔ OPEN DOOR 141/140) |

## Damage table ($B14C, 8 bytes per row, columns 0-2 used)

Column 0 is flesh, 1 is metal, 2 is scenery. Each value is the maximum per die. A hit on a
unit rolls two dice, `rand(0..max) + rand(0..max)` (`ApplyWeaponDamageToHitUnit_A`, $7AA2),
then subtracts armour and then cell protection. Ranged damage is also reduced by distance.

Against scenery, a shot rolls `0..max-1` twice and melee rolls `0..max` twice; the total is
compared with the cell's toughness. `GetRandomNumberIn_A` ($7A48) returns 0..`RandomNumberMax`−1.

- Rows 2-10 are used by shots (object +$0C).
- Rows 0-1 are used by melee (object +$0B).
- Row 11 is used unarmed (unit +$0F).
- Rows 5, 9, 12 and 13 are never referenced.

## Floor objects ($F99C, 200 × 5 bytes)

`object, Y, X, scenery underneath, ammo`. A slot with object 0 is free.

- **Square contents**: the map square holds the top object of the pile (highest +$0A). The full pile is collected into $8BAE by `GatherObjectsOnSquare` ($8BE3).
- **Units on objects**: a unit standing on a pile keeps the top object in its `cell_under`.
- **Deaths**: `remains`, and every carried object (unless flag b3 is set), are added here at the death square.

## Map ($C350, 80 × 50)

The address of square (Y, X) is `$C350 + 80*Y + X`, from `GetMapElementAddressFrom_DE_Into_HL` ($8424).

- **View**: the 11×11 view's top-left is clamped to 0…69 / 0…39, so the whole 80×50 map can be seen and played on.
- **Victory cells**: the three DEFENCE LASERs (element 42) are at Y=45, X=27/46/61. Destroying all three triggers the Raider reinforcements.
- **Text render**: `python tools/dump_tables.py --map-text` prints the map as text (`#` wall, `X` other blocking scenery, `+` passable but blocks sight, `:` passable and see-through, `*` object).

## Graphics

- **$D2F0 table**: three bytes per element id: tile address, then attribute. `DrawMapElementId_A` ($779C) reads the table that `$779A` points to: $D2F0 normally, or $D5F0 in fire mode.
- **Fire-mode table ($D5F0)**: shows see-through scenery and objects as blank floor and units as circles.
- **Tiles**: 16×16 pixels, 32 bytes each, in TL, TR, BL, BR 8×8 order, with one attribute for all four. `Draw4x4Tile` ($83F6) draws them, using the ROM CHARS pointer as the bitmap pointer.
- **Held-object sprites**: `ShowEquippedItemIcon` ($904B) rewrites a unit's $D2F0 entry from `$B04C + 64*class + 2*(object-145)`, so the sprite shows what the unit holds.
- **HTML**: the HTML build renders every tile (images `tileNNN.png`).

## Strings

- **Messages** ($9EDB): 47 entries of (pointer, length), shown with `ShowMessage_A` ($8829). Entries 31-33 are empty.
- **Names** ($A7AB): 112 entries of (pointer, length), reached through the 256-byte index at $AF4C by `ShowMapItemName_A` ($8824). Names 110-111 are the difficulty prompt.
- **Formatting**: `/` starts a new line in the 8-column menu area.

## Difficulty level

`$607C` reads a key L from 1 to 8. The table at $60D1 lists 28 units in groups of four (usually
three Operatives and one Raider). For level L the first `4*(8-L)` entries get `+$1D = $FF`,
so those units never deploy:

- **Level 8**: everyone deploys.
- **Level 1**: 7 Raiders and 21 Operatives stay out.

## Object and item rules

All AP costs use `round(ap_max / n)`, rounding halves up. "Spend" means the action is
refused with NOT ENOUGH ACTION POINTS if AP < cost.

| Action | Routine | Cost | Rules |
|---|---|---|---|
| CHANGE OBJECT (O) | $8F1B | ap_max/10 (put away, or use when hands empty), ap_max/5 (swap) | Not for flag b2. The active object is copied from a slot. The slot is found again later by matching (object, ammo) |
| DROP (M) | $9136 | ap_max/10 | Not for flag b1. Needs room: < 10 objects, total bulk < 21 |
| PICKUP (P) | $944D | ap_max/4 | Not for flag b1. Lists up to 7 objects. Needs a free slot ("YOU ALREADY CARRY FOUR THINGS"). Refused if new total weight ≥ 2×strength. The picked object becomes the object in use. BURDENED is recomputed |
| LOAD (L) | $9DB2 | ap_max/2 | Weapon must be ranged. Consumes the slot holding object +$05 and sets ammo to that pack's +$01 (replaces, does not add) |
| Key / door | $96B7 | ap_max/4 | Move into scenery whose +8 is the object in use; it becomes +9 |
| MEDI PROBE | $A31B | all of ap_max (must be unused this turn) | Move into a non-droid unit: con += rand(0..8), clamped to max |
| DROID PROBE | $A338 | all of ap_max | Same, into a droid |
| DROID KEY | $A355 | ap_max/5 | Move into a droid: toggles flag b4 (switched off, can't be selected) |
| LAWN MOWER | $A3A5 | none | Moving while standing on grass or flowers (121-124) turns that square into floor |
| COFFEE TOKEN | $A3C3 | ap_max/3 | Move into a COFFEE MACHINE (77): the token becomes COFFEE (173) and is put in use |
| COFFEE | $A551 | all AP | When a unit at full AP holding coffee is selected, it offers a drink: morale +rand(0..19), stamina +rand(0..9), coffee used up, AP 0 |
| BURDENED | $9400 | | weight ≥ strength: movement AP ×2 |
| WOUNDED | $950E | | con < wound_level: next turn's AP budget halved |

## Quirks and probable bugs

- **Scenery score bug**: when scenery is destroyed ($9BB1 for shots, $9891 for melee), the code loads the cell's value and then overwrites A with the team number before `AddToTeamScore`. The team score therefore rises by 0 or 1, not by the value. The morale bonus is applied correctly.
- **Pile buffer**: `GatherObjectsOnSquare` stops after 20 objects but clears only 10 pairs. Drop limits keep piles below 10, so this is harmless.
- **PISTOL row**: PISTOL's `shot_row` is 3, the same as LASER PISTOL's. Row 5 (18/18/12) is never used and was probably meant for the PISTOL. Rows 12-13 are also unused.
- **Junk unit 255**: record 255 is leftover code. Only 55 units (200-254) are ever looped over.
- **Unit 240's name**: the record is a patrol droid, but the name index says ANDROID.

## Generated tables

Regenerate with `python tools/dump_tables.py`. Unit ids, object ids and element ids are decimal.

### Units ($B608, 40 bytes each)

| id | name | team | class | ap_max | con_max | wound | morale_max | stamina_max | armour | body | skill | strength | size | move | value | slots (object/ammo) | arrival | deploy y,x (h×w) | flags |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 200 | LEEDER KRENON | 0 | 0 | 22 | 36 | 12 | 250 | 250 | 0 | 0 | 6 | 22 | 8 | 0 | 12 | PHOTON/18 LIGHT SABRE/0 | 0 | 25,0 (11×3) | $00 |
| 201 | LEON TROTSKY | 0 | 0 | 19 | 32 | 10 | 230 | 180 | 0 | 0 | 2 | 20 | 8 | 0 | 12 | LASER GUN/6 LIGHT SABRE/0 LASER PACK-1/0 | 0 | 25,0 (11×3) | $00 |
| 202 | BILLY BRAGG | 0 | 0 | 17 | 29 | 10 | 220 | 220 | 0 | 0 | 1 | 21 | 8 | 0 | 12 | LASER GUN/6 LASER PISTOL/10 | 0 | 25,0 (11×3) | $00 |
| 203 | ELANE FREUYH | 0 | 0 | 18 | 26 | 9 | 250 | 175 | 0 | 0 | 4 | 16 | 8 | 0 | 12 | LASER GUN/6 LIGHT SABRE/0 MEDI-PROBE/0 | 0 | 25,0 (11×3) | $00 |
| 204 | JIM DIGRIZ | 0 | 0 | 20 | 27 | 9 | 200 | 190 | 0 | 0 | 3 | 21 | 8 | 0 | 12 | LASER GUN/6 LIGHT SABRE/0 | 0 | 40,4 (5×6) | $00 |
| 205 | JILL | 0 | 0 | 21 | 26 | 9 | 180 | 170 | 0 | 0 | 1 | 17 | 8 | 0 | 12 | LASER GUN/6 LASER PACK-1/0 | 0 | 40,4 (5×6) | $00 |
| 206 | KURT LEVINE | 0 | 0 | 18 | 33 | 11 | 250 | 240 | 0 | 0 | 5 | 22 | 8 | 0 | 12 | PHOTON/18 LIGHT SABRE/0 | 0 | 40,4 (5×6) | $00 |
| 207 | JOEY | 0 | 0 | 17 | 25 | 8 | 240 | 200 | 0 | 0 | 1 | 20 | 8 | 0 | 12 | LASER GUN/6 LASER PACK-1/0 LASER PACK-1/0 | 0 | 40,4 (5×6) | $00 |
| 208 | COMBAT DROID | 0 | 5 | 20 | 50 | 10 | 255 | 190 | 12 | 1 | 0 | 110 | 17 | 1 | 8 | BLAST TORCH/4 | 0 | 25,0 (11×3) | $0F |
| 209 | COMBAT DROID | 0 | 5 | 20 | 50 | 10 | 255 | 190 | 12 | 1 | 0 | 110 | 17 | 1 | 8 | BLAST TORCH/4 | 0 | 40,4 (5×6) | $0F |
| 210 | TOPPER HENLEY | 0 | 0 | 20 | 30 | 10 | 220 | 240 | 0 | 0 | 4 | 23 | 8 | 0 | 12 | PHOTON/18 LIGHT SABRE/0 LASER PACK-3/0 | 102 | 4,0 (9×4) | $00 |
| 211 | OBIWAN KENOBI | 0 | 0 | 16 | 34 | 11 | 170 | 185 | 0 | 0 | 1 | 24 | 8 | 0 | 12 | LASER GUN/6 LASER PISTOL/10 LASER PACK-1/0 | 102 | 4,0 (9×4) | $00 |
| 212 | JASPER PRUNE | 0 | 0 | 19 | 27 | 9 | 230 | 170 | 0 | 0 | 2 | 17 | 8 | 0 | 12 | LASER GUN/6 MEDI-PROBE/0 | 0 | 4,0 (9×4) | $00 |
| 213 | NELSON SMITH | 0 | 0 | 21 | 24 | 8 | 200 | 190 | 0 | 0 | 0 | 16 | 8 | 0 | 12 | LASER GUN/6 LASER PACK-1/0 | 0 | 4,0 (9×4) | $00 |
| 214 | COMBAT DROID | 0 | 5 | 20 | 50 | 10 | 255 | 190 | 12 | 1 | 0 | 110 | 17 | 1 | 8 | BLAST TORCH/4 | 0 | 4,0 (9×4) | $0F |
| 215 | ZEERA CAMAY | 0 | 0 | 19 | 28 | 10 | 250 | 200 | 0 | 0 | 7 | 19 | 8 | 0 | 12 | PHOTON/18 LASER PACK-3/0 LIGHT SABRE/0 | 104 | 38,51 (5×9) | $00 |
| 216 | SLARTY BARTFAST | 0 | 0 | 17 | 29 | 10 | 175 | 165 | 0 | 0 | 0 | 21 | 8 | 0 | 12 | LASER GUN/6 LASER PACK-1/0 LASER PACK-1/0 | 0 | 38,51 (5×9) | $00 |
| 217 | DON CALONI | 0 | 0 | 23 | 27 | 9 | 230 | 195 | 0 | 0 | 1 | 20 | 8 | 0 | 12 | LASER GUN/6 LIGHT SABRE/0 LASER PACK-1/0 | 0 | 38,51 (5×9) | $00 |
| 218 | RITA RUMPOLE | 0 | 0 | 24 | 26 | 8 | 205 | 195 | 0 | 0 | 2 | 18 | 8 | 0 | 12 | LASER GUN/6 LIGHT SABRE/0 LASER PACK-1/0 | 0 | 38,51 (5×9) | $00 |
| 219 | COMBAT DROID | 0 | 5 | 20 | 50 | 10 | 255 | 190 | 12 | 1 | 0 | 110 | 17 | 1 | 8 | BLAST TORCH/4 | 0 | 38,51 (5×9) | $0F |
| 220 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 201 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 5,16 (1×13) | $0F |
| 221 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 201 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 13,11 (11×18) | $0F |
| 222 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 201 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 30,19 (2×18) | $0F |
| 223 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 203 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 30,28 (16×19) | $0F |
| 224 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 202 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 13,45 (14×32) | $0F |
| 225 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 202 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 3,61 (43×17) | $0F |
| 226 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 204 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 13,11 (11×18) | $0F |
| 227 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 204 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 3,52 (1×24) | $0F |
| 228 | SENTRY DROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 205 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 8,34 (8×10) | $0F |
| 229 | ANDROID | 1 | 1 | 12 | 50 | 8 | 255 | 200 | 4 | 1 | 0 | 205 | 15 | 1 | 8 | LASER HEAD/255 | 0 | 21,29 (5×12) | $0F |
| 230 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 201 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 13,11 (11×18) | $0F |
| 231 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 201 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 11,16 (1×13) | $0F |
| 232 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 201 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 34,23 (1×5) | $0F |
| 233 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 201 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 30,19 (2×18) | $0F |
| 234 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 203 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 30,28 (16×19) | $0F |
| 235 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 202 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 13,45 (14×32) | $0F |
| 236 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 202 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 13,45 (14×32) | $0F |
| 237 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 204 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 13,11 (11×18) | $0F |
| 238 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 204 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 13,45 (1×31) | $0F |
| 239 | ANDROID | 1 | 2 | 18 | 36 | 10 | 250 | 250 | 0 | 1 | 3 | 205 | 5 | 1 | 12 | LASER PISTOL/255 | 0 | 8,34 (8×10) | $0F |
| 240 | ANDROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 201 | 3 | 2 | 8 | ZEEKER/255 | 0 | 13,11 (11×18) | $0F |
| 241 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 204 | 3 | 2 | 8 | ZEEKER/255 | 0 | 30,19 (2×18) | $0F |
| 242 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 204 | 3 | 2 | 8 | ZEEKER/255 | 0 | 7,26 (3×5) | $0F |
| 243 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 203 | 3 | 2 | 8 | ZEEKER/255 | 0 | 30,28 (16×19) | $0F |
| 244 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 202 | 3 | 2 | 8 | ZEEKER/255 | 0 | 13,45 (14×32) | $0F |
| 245 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 204 | 3 | 2 | 8 | ZEEKER/255 | 0 | 3,61 (43×17) | $0F |
| 246 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 204 | 3 | 2 | 8 | ZEEKER/255 | 0 | 13,11 (11×18) | $0F |
| 247 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 204 | 3 | 2 | 8 | ZEEKER/255 | 0 | 3,52 (1×24) | $0F |
| 248 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 204 | 3 | 2 | 8 | ZEEKER/255 | 0 | 31,45 (1×31) | $0F |
| 249 | PATROL DROID | 1 | 4 | 24 | 8 | 2 | 255 | 220 | 0 | 1 | 0 | 204 | 3 | 2 | 8 | ZEEKER/255 | 0 | 13,45 (1×31) | $0F |
| 250 | MASTER DROID | 1 | 3 | 10 | 120 | 40 | 250 | 250 | 8 | 1 | 0 | 201 | 5 | 1 | 24 | PISTOL/255 | 0 | 13,11 (11×18) | $0F |
| 251 | MASTER DROID | 1 | 3 | 10 | 120 | 40 | 250 | 250 | 8 | 1 | 0 | 202 | 5 | 1 | 24 | PISTOL/255 | 0 | 13,45 (14×32) | $0F |
| 252 | MASTER DROID | 1 | 3 | 10 | 120 | 40 | 250 | 250 | 8 | 1 | 0 | 204 | 5 | 1 | 24 | PISTOL/255 | 0 | 13,45 (1×31) | $0F |
| 253 | MASTER DROID | 1 | 3 | 10 | 120 | 40 | 250 | 250 | 8 | 1 | 0 | 205 | 5 | 1 | 24 | PISTOL/255 | 0 | 8,34 (8×10) | $0F |
| 254 | MASTER DROID | 1 | 3 | 10 | 120 | 40 | 250 | 250 | 8 | 1 | 0 | 205 | 5 | 1 | 24 | PISTOL/255 | 0 | 8,34 (8×10) | $0F |

### Objects ($F1FE, 16 bytes each)

| id | name | flags | ammo | range | to_hit | to_hit_per_skill | ammo_type | aimed_factor | snap_factor | weight | bulk | priority | melee_row | shot_row | melee_power |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 146 | LASER GUN | 3 | 255 | 255 | 24 | 4 | 167 | 8 | 16 | 5 | 2 | 1 | 0 | 2 | 48 |
| 147 | LASER PISTOL | 3 | 255 | 255 | 16 | 2 | 168 | 16 | 32 | 2 | 1 | 1 | 0 | 3 | 40 |
| 148 | LASER HEAD | 3 | 255 | 255 | 35 | 0 | 167 | 8 | 16 | 24 | 5 | 3 | 0 | 4 | 16 |
| 149 | PISTOL | 3 | 255 | 255 | 55 | 0 | 169 | 20 | 40 | 30 | 2 | 1 | 0 | 3 | 40 |
| 150 | AUTO-RIFLE | 3 | 6 | 255 | 27 | 3 | 170 | 10 | 16 | 4 | 2 | 1 | 0 | 6 | 40 |
| 151 | ZEEKER | 3 | 255 | 255 | 40 | 0 | 168 | 16 | 32 | 6 | 1 | 0 | 0 | 7 | 20 |
| 152 | BLAST TORCH | 3 | 255 | 5 | 85 | 0 | 0 | 11 | 16 | 52 | 6 | 2 | 0 | 8 | 24 |
| 153 | LIGHT SABRE | 1 | 0 | 0 | 20 | 7 | 0 | 0 | 0 | 3 | 1 | 0 | 1 | 9 | 40 |
| 154 | PHOTON | 3 | 255 | 255 | 4 | 2 | 172 | 32 | 64 | 10 | 8 | 2 | 0 | 10 | 40 |
| 155 | DEAD BODY | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 35 | 10 | 4 | 0 | 0 | 0 |
| 156 | SENTRY DROID | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 80 | 10 | 5 | 0 | 0 | 0 |
| 157 | ANDROID | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 71 | 15 | 4 | 0 | 0 | 0 |
| 158 | MASTER DROID | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 210 | 18 | 7 | 0 | 0 | 0 |
| 159 | PATROL DROID | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 10 | 4 | 2 | 0 | 0 | 0 |
| 160 | COMBAT DROID | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 110 | 14 | 6 | 0 | 0 | 0 |
| 161 | COFFEE TOKEN | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 162 | CRATES | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 50 | 20 | 6 | 0 | 0 | 0 |
| 163 | DROID PROBE | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| 164 | MEDI-PROBE | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| 165 | DROID KEY | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| 166 | LAWN MOWER | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 2 | 2 | 1 | 0 | 0 | 0 |
| 167 | LASER PACK-1 | 0 | 6 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| 168 | LASER PACK-2 | 0 | 10 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 |
| 169 | PISTOL CLIP | 0 | 8 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 170 | RIFLE CLIP | 0 | 14 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 171 | KEY | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 172 | LASER PACK-3 | 0 | 18 | 0 | 0 | 0 | 0 | 0 | 0 | 2 | 1 | 0 | 0 | 0 | 0 |
| 173 | COFFEE | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 174 | DEAD BODY | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 35 | 10 | 4 | 0 | 0 | 0 |
| 175 |  | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

### Map cells ($F3E8, 10 bytes each, ids 0-145)

| id | name | ap_legs | ap_tracks | ap_hover | body | toughness | value | see_through | protection | key | becomes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | (floor) | 2 | 2 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 189 |
| 1 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 2 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 3 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 4 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 5 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 6 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 7 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 8 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 9 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 10 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 11 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 12 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 13 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 14 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 15 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 16 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 17 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 18 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 19 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 20 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 21 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 22 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 23 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 24 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 25 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 26 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 27 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 28 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 29 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 30 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 31 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 32 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 33 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 34 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 35 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 36 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 37 | WALL | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 38 | DROID BAY | 255 | 2 | 2 | 2 | 255 | 0 | 1 | 200 | 0 | 0 |
| 39 | DROID BAY | 255 | 2 | 2 | 2 | 255 | 0 | 1 | 200 | 0 | 0 |
| 40 | DROID MEND | 255 | 2 | 2 | 2 | 255 | 0 | 1 | 50 | 0 | 0 |
| 41 | PILLAR | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 42 | DEFENCE LASER | 255 | 255 | 255 | 2 | 7 | 8 | 0 | 0 | 0 | 0 |
| 43 | SUIT RACK | 255 | 255 | 255 | 2 | 18 | 0 | 0 | 0 | 0 | 0 |
| 44 | GAS CANNIS-TERS | 255 | 255 | 255 | 2 | 10 | 0 | 0 | 0 | 0 | 0 |
| 45 | FUEL DRUMS | 255 | 255 | 255 | 2 | 8 | 0 | 0 | 0 | 0 | 0 |
| 46 | MOON ROVER | 255 | 255 | 255 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 47 | MOON ROVER | 255 | 255 | 255 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 48 | MOON ROVER | 255 | 255 | 255 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 49 | MOON ROVER | 255 | 255 | 255 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 50 | LOO | 2 | 255 | 2 | 2 | 20 | 0 | 1 | 0 | 0 | 0 |
| 51 | SPARE ENGINE | 255 | 255 | 255 | 2 | 28 | 0 | 0 | 0 | 0 | 0 |
| 52 | WALL CONTROLS | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 53 | WALL CONTROLS | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 54 | WALL CONTROLS | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 55 | WALL CONTROLS | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 56 | SMALL CRATER | 4 | 255 | 2 | 2 | 255 | 0 | 1 | 2 | 0 | 0 |
| 57 | LARGE CRATER | 4 | 255 | 2 | 2 | 255 | 0 | 1 | 2 | 0 | 0 |
| 58 | LARGE CRATER | 4 | 255 | 2 | 2 | 255 | 0 | 1 | 2 | 0 | 0 |
| 59 | LARGE CRATER | 4 | 255 | 2 | 2 | 255 | 0 | 1 | 2 | 0 | 0 |
| 60 | LARGE CRATER | 4 | 255 | 2 | 2 | 255 | 0 | 1 | 2 | 0 | 0 |
| 61 | AIRLOCK DOOR | 255 | 255 | 255 | 2 | 30 | 0 | 0 | 0 | 0 | 0 |
| 62 | AIRLOCK DOOR | 255 | 255 | 255 | 2 | 40 | 0 | 0 | 0 | 0 | 0 |
| 63 | SPARE TYRES | 255 | 255 | 255 | 2 | 8 | 0 | 0 | 0 | 0 | 0 |
| 64 | SLIDING DOOR | 4 | 4 | 4 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 65 | SLIDING DOOR | 4 | 4 | 4 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 66 | SECURITY DOOR | 255 | 255 | 255 | 2 | 40 | 0 | 0 | 0 | 171 | 141 |
| 67 | SECURITY DOOR | 255 | 255 | 255 | 2 | 40 | 0 | 0 | 0 | 171 | 140 |
| 68 | DESK | 4 | 255 | 2 | 2 | 10 | 0 | 1 | 4 | 0 | 0 |
| 69 | DESK | 4 | 255 | 2 | 2 | 8 | 0 | 1 | 4 | 0 | 0 |
| 70 | CHAIR | 3 | 255 | 2 | 2 | 10 | 0 | 1 | 0 | 0 | 0 |
| 71 | CHAIR | 3 | 255 | 2 | 2 | 10 | 0 | 1 | 0 | 0 | 0 |
| 72 | CHAIR | 3 | 255 | 2 | 2 | 10 | 0 | 1 | 0 | 0 | 0 |
| 73 | CHAIR | 3 | 255 | 2 | 2 | 10 | 0 | 1 | 0 | 0 | 0 |
| 74 | WORK BENCH | 4 | 255 | 2 | 2 | 15 | 0 | 1 | 2 | 0 | 0 |
| 75 | ANALYSER | 255 | 255 | 255 | 2 | 6 | 0 | 0 | 0 | 0 | 0 |
| 76 | CHAIRS | 4 | 255 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| 77 | COFFEE MACHINE | 255 | 255 | 255 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 78 | WINDOW | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 79 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 80 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 81 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 82 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 83 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 84 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 85 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 86 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 87 | WATER TANK | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 88 | WATER PUMP | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 89 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 90 | CONVEYOR BELT | 3 | 255 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| 91 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 92 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 93 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 94 | CONVEYOR BELT | 3 | 255 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| 95 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 96 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 97 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 98 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 99 | EXTRACT MACHINE | 255 | 255 | 255 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 100 | PROCESS REDUCER | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 101 | PILE OF RUBBLE | 4 | 255 | 2 | 2 | 0 | 0 | 1 | 4 | 0 | 0 |
| 102 | ALGAE TANK | 255 | 255 | 255 | 2 | 10 | 0 | 0 | 0 | 0 | 0 |
| 103 | ALGAE TANK | 255 | 255 | 255 | 2 | 10 | 0 | 0 | 0 | 0 | 0 |
| 104 | ALGAE TANK | 255 | 255 | 255 | 2 | 10 | 0 | 0 | 0 | 0 | 0 |
| 105 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 12 | 0 | 0 | 0 | 0 | 0 |
| 106 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 12 | 0 | 0 | 0 | 0 | 0 |
| 107 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 12 | 0 | 0 | 0 | 0 | 0 |
| 108 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 12 | 0 | 0 | 0 | 0 | 0 |
| 109 | VID-SCREEN | 255 | 255 | 255 | 2 | 8 | 0 | 0 | 0 | 0 | 0 |
| 110 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 8 | 0 | 0 | 0 | 0 | 0 |
| 111 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 8 | 0 | 0 | 0 | 0 | 0 |
| 112 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 8 | 0 | 0 | 0 | 0 | 0 |
| 113 | CONTROL SYSTEM | 255 | 255 | 255 | 2 | 8 | 0 | 0 | 0 | 0 | 0 |
| 114 | ISAAC COMP | 255 | 255 | 255 | 2 | 12 | 50 | 0 | 0 | 0 | 0 |
| 115 | BUSH | 5 | 255 | 2 | 2 | 8 | 0 | 0 | 2 | 0 | 0 |
| 116 | TREE | 2 | 2 | 2 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 117 | TREE | 2 | 2 | 2 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 118 | TREE | 2 | 2 | 2 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 119 | TREE | 2 | 2 | 2 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 120 | FOUNTAIN | 255 | 255 | 255 | 2 | 24 | 0 | 1 | 0 | 0 | 0 |
| 121 | FLOWER | 2 | 2 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| 122 | FLOWER | 2 | 2 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| 123 | FLOWER | 2 | 2 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| 124 | GRASS | 2 | 3 | 2 | 2 | 0 | 0 | 1 | 0 | 0 | 0 |
| 125 | REACTOR | 255 | 255 | 255 | 2 | 10 | 50 | 0 | 0 | 0 | 0 |
| 126 | ACCESS WAY | 255 | 255 | 255 | 2 | 20 | 0 | 0 | 0 | 0 | 0 |
| 127 | GENERA-TOR | 255 | 255 | 255 | 2 | 17 | 0 | 0 | 0 | 0 | 0 |
| 128 | GENERA-TOR | 255 | 255 | 255 | 2 | 17 | 0 | 0 | 0 | 0 | 0 |
| 129 | BED | 4 | 255 | 2 | 2 | 10 | 0 | 1 | 0 | 0 | 0 |
| 130 | BED | 4 | 255 | 2 | 2 | 10 | 0 | 1 | 0 | 0 | 0 |
| 131 | SHOWER | 2 | 255 | 2 | 2 | 10 | 0 | 0 | 2 | 0 | 0 |
| 132 | BATH | 3 | 255 | 2 | 2 | 19 | 0 | 1 | 0 | 0 | 0 |
| 133 | TABLE | 6 | 255 | 2 | 2 | 14 | 0 | 1 | 1 | 0 | 0 |
| 134 | LOCKERS | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 135 | LOCKERS | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 136 | FOOD MACHINE | 255 | 255 | 255 | 2 | 23 | 0 | 0 | 0 | 0 | 0 |
| 137 | MEDI-BE | 4 | 255 | 2 | 2 | 15 | 0 | 1 | 0 | 0 | 0 |
| 138 | LIFE MONITORS | 255 | 255 | 255 | 2 | 255 | 0 | 0 | 0 | 0 | 0 |
| 139 | CUPBOARD | 5 | 255 | 2 | 2 | 10 | 0 | 0 | 0 | 0 | 0 |
| 140 | OPEN DOOR | 2 | 2 | 2 | 2 | 40 | 0 | 0 | 0 | 171 | 67 |
| 141 | OPEN DOOR | 2 | 2 | 2 | 2 | 40 | 0 | 0 | 0 | 171 | 66 |

### Damage table ($B14C)

| row | use | flesh | metal | scenery |
|---|---|---|---|---|
| 0 | melee: firearm | 5 | 4 | 0 |
| 1 | melee: LIGHT SABRE | 20 | 14 | 20 |
| 2 | shot: LASER GUN | 22 | 17 | 12 |
| 3 | shot: LASER PISTOL, PISTOL | 16 | 14 | 10 |
| 4 | shot: LASER HEAD | 26 | 20 | 14 |
| 5 | (unused) | 18 | 18 | 12 |
| 6 | shot: AUTO-RIFLE | 24 | 24 | 14 |
| 7 | shot: ZEEKER | 8 | 7 | 6 |
| 8 | shot: BLAST TORCH | 60 | 70 | 90 |
| 9 | (unused) | 0 | 0 | 0 |
| 10 | shot: PHOTON | 26 | 22 | 16 |
| 11 | unarmed | 6 | 2 | 0 |
| 12 | (unused) | 30 | 18 | 16 |
| 13 | (unused) | 10 | 7 | 5 |

### Floor objects at the start ($F99C)

| slot | object | name | y | x | cell_under | ammo |
|---|---|---|---|---|---|---|
| 0 | 161 | COFFEE TOKEN | 16 | 18 | 0 | 0 |
| 1 | 161 | COFFEE TOKEN | 35 | 10 | 0 | 0 |
| 2 | 161 | COFFEE TOKEN | 37 | 40 | 0 | 0 |
| 3 | 161 | COFFEE TOKEN | 34 | 55 | 0 | 0 |
| 4 | 166 | LAWN MOWER | 24 | 73 | 0 | 0 |
| 5 | 164 | MEDI-PROBE | 6 | 73 | 0 | 0 |
| 6 | 161 | COFFEE TOKEN | 17 | 52 | 0 | 0 |
