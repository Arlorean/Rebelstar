# Turn flow, deployment, recovery, opportunity fire and victory

How Rebelstar (single player) sequences the game, from the BASIC loader to the
game-over screen, written so it can be re-implemented. Addresses are those of the
snapshot; labels are defined in `skool/annotations/turns.ctl`.

## Terms

- **Round** - both teams take one turn. `RoundCounter` ($77B5) counts rounds from 1.
- **Turn** - one team's go. Team 0 = the Raiders (human player), team 1 = the
  Operatives (computer).
- **Unit record** - 40 bytes at `$B608 + 40*(id-200)` for unit ids 200-254
  (`GetUnitStatsFrom_A_Into_IX`, $87DE). Fields used by the turn code:

| Offset | Meaning |
|---|---|
| +$05 | Movement type: index of the AP-cost byte in a map cell's stats ($FF = can't enter) |
| +$06 / +$07 | AP max / AP current |
| +$08 / +$09 | Constitution max / current (0 = dead) |
| +$0A | Wound threshold: WOUNDED while constitution < this |
| +$11 | Strength: BURDENED while carried weight >= this |
| +$12 | Team (0 Raiders, 1 Operatives) |
| +$14 | Map cell under the unit (put back when it moves off) |
| +$15..+$1C | Four (object, ammo) carry slots |
| +$1D | Arrival round: 0 = at the start, 100+k = second wave, $FF = never (difficulty) |
| +$1E / +$1F | Deployment area origin: row / column |
| +$20 / +$21 | Stamina max / current |
| +$22 | AP spent this turn |
| +$23 | Stamina cost divisor (2 humans, 4 droids) |
| +$24 | Stamina recovery divisor (1 humans, androids and master droids; 255 other droids) |
| +$25 / +$26 | Deployment area size: rows / columns |
| +$27 | Flags. Bit 7 = on opportunity fire. Bits 6 and 7 are cleared at the start of each turn (bit 6 is never seen being set). Bits 0-4 are used by objects and combat |

Map coordinates are column 0-79, row 0-49 of the 80x50 map at $C350:
`address = $C350 + 80*row + column` (`GetMapElementAddressFrom_DE_Into_HL`, $8424,
D=column, E=row).

## From BASIC to the game

```
2 CLEAR 24699: LOAD ""SCREEN$
4 LOAD ""CODE : RANDOMIZE USR 24700     ' $607C InitGameAndChooseDifficulty
5 RANDOMIZE USR 24900: GO TO 5          ' $6144 GameStep - one round per call
```

The game never returns to BASIC for good: `CheckForGameOver` ends it with `JP 0`,
resetting the Spectrum.

## Difficulty level ($607C)

"WHAT DIFFICULTY LEVEL DO YOU WANT? (PRESS 1 TO 8)" - only keys 1-8 are accepted.

```
removed = 4 * (8 - level)                 # level 8 -> 0 ... level 1 -> 28
for k in 0 .. removed-1:
    *DifficultyRemovalTable[k] = $FF      # the unit's arrival round (+$1D)
```

`DifficultyRemovalTable` ($60D1) holds 28 pointers in removal order. A removed unit
never deploys (the round counter never reaches 255). So **higher numbers are harder**;
8 is the full game. Both sides lose units - 7 Raiders and 21 Operatives over all 28
entries:

| Level | Removed in addition to the level above |
|---|---|
| 7 | 250 Master droid, 241 Patrol droid, 224 Sentry droid, 213 Nelson Smith (Raider) |
| 6 | 220 Sentry droid, 232 Android, 249 Patrol droid, 201 Leon Trotsky (Raider) |
| 5 | 254 Master droid, 233 Android, 244 Patrol droid, 204 Jim Digriz (Raider) |
| 4 | 246 Patrol droid, 237 Android, 227 Sentry droid, 216 Slarty Bartfast (Raider) |
| 3 | 252 Master droid, 230 Android, 228 Sentry droid, 202 Billy Bragg (Raider) |
| 2 | 240 "Android" (patrol droid stats), 235 Android, 225 Sentry droid, 218 Rita Rumpole (Raider) |
| 1 | 253 Master droid, 247 Patrol droid, 238 Android, 211 Obiwan Kenobi (Raider) |

## The game step and the round ($6144, $617C)

```
GameStep:                                   # $6144, once per BASIC loop
    if RoundCounter == 0:                   # first call only
        DeployArrivingUnits(team 0); DeployArrivingUnits(team 1)   # arrival round 0
    DrawViewBorder(); DrawView11x11Grid()
    CheckSecondWaveTrigger()                # $774D
    PlayRound()                             # $617C

PlayRound:
    RoundCounter += 1
    for team in 0 .. NumberOfTeams-1:       # NumberOfTeams ($8C64) = 2
        if team == 0:                       # only the Raiders have opportunity fire
            fill OpportunityFireBuffer ($B414, 500 bytes) with $FF
            OpportunityFireCellsLeft = 166
        show "THE RAIDERS" / "THE OPERATIVES"
        for each unit 200..254 of this team with APmax != 0:
            StartOfTurnRecovery(unit)       # even units not (yet) on the map
        pause; sound; draw menu and view
        DeployArrivingUnits(team)           # arrival round == RoundCounter
        if team == 1: ComputerTurn()        # $6415 - the AI
        else:         HumanPlayerTurn()     # $77B6 - returns on '0' (END TURN)
        CheckForGameOver()                  # $7532 - never returns if the game is over
```

## Deployment ($9E63)

```
DeployArrivingUnits(team):
    for unit in 200..254 with unit.team == team and unit.arrival == RoundCounter:
        repeat up to 255 times:
            row = unit[+$1E] + RND(unit[+$25])     # RND(n) = 0..n-1 (GetRandomNumberIn_A)
            col = unit[+$1F] + RND(unit[+$26])
            cell = map[row][col]
            unit[+$14] = cell
            if cell < 200 and MapCellStats[cell][unit[+$05]] != $FF:
                map[row][col] = unit.id
                continue with the next unit
        return          # 255 failures: give up on this and all later units
```

Units arrive with whatever their record holds. Recovery runs before deployment, so a
unit arriving this turn has already had it applied.

### The Raiders' second wave ($774D)

Three DEFENCE LASERs (element $2A) stand at row 45, columns 27, 46 and 61. While any
still stands nothing happens. Once all three are gone, at the start of every round:

```
for each Raider with arrival >= 100:
    arrival = arrival - 100 + RoundCounter
```

so units coded 100+k (Topper Henley and Obiwan Kenobi k=2, Zeera Camay k=4) land k
rounds after the lasers fall.

*Quirk (from the code, untested):* the rule is re-applied every round to any value >= 100,
including $FF (removed by the difficulty level). If the lasers fall early (before about
round 13), a removed Raider's arrival can drop to a reachable round and it appears
after all.

### Deployment table

Names come from the map-element name table. 229 and 240 have sentry and patrol droid
stats (record byte +$00 = 1 and 4) despite the name Android.

| Unit | Name | Team | Arrives | Columns | Rows | AP max | Stamina -/+ divisors | Wounded below | Removed at levels |
|---|---|---|---|---|---|---|---|---|---|
| 200 | Leeder Krenon | Raiders | round 0 | 0-2 | 25-35 | 22 | 2 / 1 | 12 | - |
| 201 | Leon Trotsky | Raiders | round 0 | 0-2 | 25-35 | 19 | 2 / 1 | 10 | 1-6 |
| 202 | Billy Bragg | Raiders | round 0 | 0-2 | 25-35 | 17 | 2 / 1 | 10 | 1-3 |
| 203 | Elane Freuyh | Raiders | round 0 | 0-2 | 25-35 | 18 | 2 / 1 | 9 | - |
| 204 | Jim Digriz | Raiders | round 0 | 4-9 | 40-44 | 20 | 2 / 1 | 9 | 1-5 |
| 205 | Jill | Raiders | round 0 | 4-9 | 40-44 | 21 | 2 / 1 | 9 | - |
| 206 | Kurt Levine | Raiders | round 0 | 4-9 | 40-44 | 18 | 2 / 1 | 11 | - |
| 207 | Joey | Raiders | round 0 | 4-9 | 40-44 | 17 | 2 / 1 | 8 | - |
| 208 | Combat Droid | Raiders | round 0 | 0-2 | 25-35 | 20 | 4 / 255 | 10 | - |
| 209 | Combat Droid | Raiders | round 0 | 4-9 | 40-44 | 20 | 4 / 255 | 10 | - |
| 210 | Topper Henley | Raiders | wave 2 +2 | 0-3 | 4-12 | 20 | 2 / 1 | 10 | - |
| 211 | Obiwan Kenobi | Raiders | wave 2 +2 | 0-3 | 4-12 | 16 | 2 / 1 | 11 | 1 |
| 212 | Jasper Prune | Raiders | round 0 | 0-3 | 4-12 | 19 | 2 / 1 | 9 | - |
| 213 | Nelson Smith | Raiders | round 0 | 0-3 | 4-12 | 21 | 2 / 1 | 8 | 1-7 |
| 214 | Combat Droid | Raiders | round 0 | 0-3 | 4-12 | 20 | 4 / 255 | 10 | - |
| 215 | Zeera Camay | Raiders | wave 2 +4 | 51-59 | 38-42 | 19 | 2 / 1 | 10 | - |
| 216 | Slarty Bartfast | Raiders | round 0 | 51-59 | 38-42 | 17 | 2 / 1 | 10 | 1-4 |
| 217 | Don Caloni | Raiders | round 0 | 51-59 | 38-42 | 23 | 2 / 1 | 9 | - |
| 218 | Rita Rumpole | Raiders | round 0 | 51-59 | 38-42 | 24 | 2 / 1 | 8 | 1-2 |
| 219 | Combat Droid | Raiders | round 0 | 51-59 | 38-42 | 20 | 4 / 255 | 10 | - |
| 220 | Sentry Droid | Operatives | round 0 | 16-28 | 5 | 12 | 4 / 255 | 8 | 1-6 |
| 221 | Sentry Droid | Operatives | round 0 | 11-28 | 13-23 | 12 | 4 / 255 | 8 | - |
| 222 | Sentry Droid | Operatives | round 0 | 19-36 | 30-31 | 12 | 4 / 255 | 8 | - |
| 223 | Sentry Droid | Operatives | round 0 | 28-46 | 30-45 | 12 | 4 / 255 | 8 | - |
| 224 | Sentry Droid | Operatives | round 0 | 45-76 | 13-26 | 12 | 4 / 255 | 8 | 1-7 |
| 225 | Sentry Droid | Operatives | round 0 | 61-77 | 3-45 | 12 | 4 / 255 | 8 | 1-2 |
| 226 | Sentry Droid | Operatives | round 0 | 11-28 | 13-23 | 12 | 4 / 255 | 8 | - |
| 227 | Sentry Droid | Operatives | round 0 | 52-75 | 3 | 12 | 4 / 255 | 8 | 1-4 |
| 228 | Sentry Droid | Operatives | round 0 | 34-43 | 8-15 | 12 | 4 / 255 | 8 | 1-3 |
| 229 | Android (sentry stats) | Operatives | round 0 | 29-40 | 21-25 | 12 | 4 / 255 | 8 | - |
| 230 | Android | Operatives | round 0 | 11-28 | 13-23 | 18 | 4 / 1 | 10 | 1-3 |
| 231 | Android | Operatives | round 0 | 16-28 | 11 | 18 | 4 / 1 | 10 | - |
| 232 | Android | Operatives | round 0 | 23-27 | 34 | 18 | 4 / 1 | 10 | 1-6 |
| 233 | Android | Operatives | round 0 | 19-36 | 30-31 | 18 | 4 / 1 | 10 | 1-5 |
| 234 | Android | Operatives | round 0 | 28-46 | 30-45 | 18 | 4 / 1 | 10 | - |
| 235 | Android | Operatives | round 0 | 45-76 | 13-26 | 18 | 4 / 1 | 10 | 1-2 |
| 236 | Android | Operatives | round 0 | 45-76 | 13-26 | 18 | 4 / 1 | 10 | - |
| 237 | Android | Operatives | round 0 | 11-28 | 13-23 | 18 | 4 / 1 | 10 | 1-4 |
| 238 | Android | Operatives | round 0 | 45-75 | 13 | 18 | 4 / 1 | 10 | 1 |
| 239 | Android | Operatives | round 0 | 34-43 | 8-15 | 18 | 4 / 1 | 10 | - |
| 240 | Android (patrol stats) | Operatives | round 0 | 11-28 | 13-23 | 24 | 4 / 255 | 2 | 1-2 |
| 241 | Patrol Droid | Operatives | round 0 | 19-36 | 30-31 | 24 | 4 / 255 | 2 | 1-7 |
| 242 | Patrol Droid | Operatives | round 0 | 26-30 | 7-9 | 24 | 4 / 255 | 2 | - |
| 243 | Patrol Droid | Operatives | round 0 | 28-46 | 30-45 | 24 | 4 / 255 | 2 | - |
| 244 | Patrol Droid | Operatives | round 0 | 45-76 | 13-26 | 24 | 4 / 255 | 2 | 1-5 |
| 245 | Patrol Droid | Operatives | round 0 | 61-77 | 3-45 | 24 | 4 / 255 | 2 | - |
| 246 | Patrol Droid | Operatives | round 0 | 11-28 | 13-23 | 24 | 4 / 255 | 2 | 1-4 |
| 247 | Patrol Droid | Operatives | round 0 | 52-75 | 3 | 24 | 4 / 255 | 2 | 1 |
| 248 | Patrol Droid | Operatives | round 0 | 45-75 | 31 | 24 | 4 / 255 | 2 | - |
| 249 | Patrol Droid | Operatives | round 0 | 45-75 | 13 | 24 | 4 / 255 | 2 | 1-6 |
| 250 | Master Droid | Operatives | round 0 | 11-28 | 13-23 | 10 | 4 / 1 | 40 | 1-7 |
| 251 | Master Droid | Operatives | round 0 | 45-76 | 13-26 | 10 | 4 / 1 | 40 | - |
| 252 | Master Droid | Operatives | round 0 | 45-75 | 13 | 10 | 4 / 1 | 40 | 1-3 |
| 253 | Master Droid | Operatives | round 0 | 34-43 | 8-15 | 10 | 4 / 1 | 40 | 1 |
| 254 | Master Droid | Operatives | round 0 | 34-43 | 8-15 | 10 | 4 / 1 | 40 | 1-5 |

(Several Operative groups share one rectangle, e.g. 11-28 x 13-23.)

## Start-of-turn recovery ($617C)

```
StartOfTurnRecovery(u):
    T = 2 * u.APmax
    if u.constitution < u.woundThreshold: T = T / 2        # WOUNDED (UpdateWoundedFlag $950E)
    S = min(2 * u.APspent, T)                              # AP spent (+$22) last turn
    delta = R(T - S, u[+$24]) - R(S, u[+$23])
    u.stamina = clamp(u.stamina + delta, 0, u.staminaMax)  # AdjustUnitStat $9D81, offset $20
    if u.stamina < 32: T = T / 2                           # FEEBLE (uses the new stamina)
    u.AP = T / 2
    u.APspent = 0
    u.flags &= ~(bit6 | bit7)                              # opportunity fire ends
```

All arithmetic is 8-bit unsigned; `/` truncates. `R(a, b)` is
`Divide_A_by_B_return_C_roundedtonearestint` ($8F04):

```
R(a, b) = a / b  +  (1 if a % b >= ((b + 1) & 255) >> 1 else 0)
```

i.e. round-half-up - except that for b = 255, `(b+1)&255 = 0` and it always rounds
**up**, so R(x, 255) = 1 for every x < 255. What that means:

- **Humans** (divisors 2 / 1): `delta = (T-S) - R(S,2)`. In AP terms, with A AP
  available and s spent, stamina changes by about `2A - 3s`: it rises unless more than
  2/3 of the AP were used. Leeder Krenon (APmax 22): spend all 22 -> -22; spend 10 ->
  +14; rest -> +44 (capped at max).
- **Androids and master droids** (4 / 1): `delta = (T-S) - R(S,4)`.
- **Sentry, patrol and combat droids** (4 / 255): `delta = 1 - R(S,4)` - they barely
  recover; a combat droid using all 20 AP loses 9 stamina a turn.
- **Effects:** wounded -> half AP; stamina < 32 -> half again. Morale is not used by the
  turn code at all (no panic phase). It changes only in combat: a kill adds the victim's
  +$02 value to the killer's morale, and a quarter of it to every unit of the killer's
  side, taking the same quarter from every unit of the victim's side ($7B87).
- **BURDENED** (`UpdateBurdenedFlag` $9400): total of byte +$08 (weight) of the four
  carried objects' table entries >= strength (+$11). Movement then costs double AP. An
  object can't be picked up if the total including it would be >= 2 x strength
  (`IsObjectTooHeavy_NZ` $93DD).

## Opportunity fire

**Declaring** - `DeclareOpportunityFire` ($A0AC), key U in fire mode with the cursor
on a cell:

- Sets flag bit 7 (+$27). That ends the unit's selection and stops it being selected
  again this turn (`SelectObjectUnderCursor` $77FD, menu loop $7834).
- **No AP are spent**; whatever the unit has left is its reserve for the enemy turn.
- Traces a line of map cells from the unit to the cursor cell with the fire-line stepper
  (2 points per straight step, 3 per diagonal, budget `2*longest + shortest`, so it ends
  exactly on the cursor cell). Each cell entered is appended to
  `OpportunityFireBuffer` ($B414) as (row, column, unit); a diagonal step also records
  the cell after its row move. The unit's own cell isn't recorded; the target cell is.
- The Raiders share **166 cells per turn** (`OpportunityFireCellsLeft` $A084). When they
  run out: "NO MORE OPPORTUNITY FIRE AVAILABLE".

**Resolving** - `CheckOpportunityFire` ($A19E) is called only from the computer's
movement code ($677F), after each step an Operative makes. It scans the buffer of every
team other than the moving one; only team 0 has one, so **only the human side can use
opportunity fire**.

```
for each buffer entry (row, col, watcher) until $FF:
    if (row, col) == mover's cell:
        OpportunityFireShot(watcher)               # $A215

OpportunityFireShot(w):
    if w.constitution == 0 or w.ammo (+$01) == 0: w.AP = 0; return
    cost = INT(w.APmax * 8 / weapon[+$07])         # the snap shot cost
    if w.AP < cost: w.AP = 0; return
    aim the fire cursor at the mover; ExecuteSnapShot ($99B4)   # normal snap shot rules
```

Entries are never removed during the enemy turn, so a watcher fires again on every
further step the enemy takes along its line while its AP and ammo last, and several
watchers whose lines share a cell all fire. The buffer is cleared at the start of the
next Raider turn and bit 7 at the start of the unit's next turn.

## End of the game ($7532)

`CheckForGameOver` runs at the end of **every** team's turn:

```
if RoundCounter == 80:                        -> Operatives win
if no unit of team 0 anywhere on the map:     -> Operatives win
if map[row 13][col 38] ($C786) != $72:        -> Raiders win   (ISAAC COMP destroyed)
otherwise the game continues
```

- The time limit is tested first and is hit at the end of the Raiders' 80th turn, so the
  Operatives get 79 turns, and destroying ISAAC during the 80th Raider turn doesn't count.
- Raiders not yet arrived aren't on the map and don't count: losing every deployed
  Raider while the second wave is pending loses the game.
- Victory is only checked at the end of a turn, whoever destroys ISAAC.

The ending clears the screen, draws a 15x11 picture of map tiles
(`DrawGameOverPicture` $75D7 - `RaidersVictoryPicture` $7603 or
`OperativesVictoryPicture` $76A8), plays a jingle ($75A4), waits for a key ($79CB) and
does `JP 0`. Rendered by running that code in the simulator
(`python tools/render_endings.py`):

| `$7603` (ISAAC COMP destroyed) | `$76A8` (time up / no Raiders left) |
|---|---|
| ![RAIDERS WIN](images/raiders_win.png) | ![RAIDERS LOSE](images/raiders_lose.png) |

`TeamScores` ($778E) - a 16-bit score per team, added to by `AddToTeamScore` ($9D66) on
kills (victim's +$02) and on destroyed scenery - is never read: there is no score at the
end.

## Where the rest is

| What | Address |
|---|---|
| Human turn: cursor-mode keys, unit menu | `HumanPlayerTurn` $77B6, $9653 |
| Computer turn (AI) | $6415 (separate document) |
| Movement AP costs | $789C... (analyser annotations) |
| Shots, to-hit, damage, morale loss | [combat.md](combat.md) |

## Open questions

- What sets bit 6 of +$27? Nothing in the traced code; it is only cleared.
- The removed-Raider second-wave quirk has not been checked in an emulator.
