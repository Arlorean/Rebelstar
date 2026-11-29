# The computer opponent (AI)

In single-player Rebelstar the human plays the **Raiders** (team 0) and the
computer plays the **Operatives** (team 1): sentry droids, androids, patrol
droids and master droids. The computer's turn is `AIPlayTurn` ($6415), called
from the turn loop at $617C when `CurrentTeam` ($8C5D) is 1.

The AI has no memory between turns and no plan beyond the current unit. It uses
four hand-made tables:

| table | address | what it is |
|---|---|---|
| zone rectangles | $6FC6 | divides the map into 40 **zones** (rooms and corridors) |
| route table | $6BF6 | for each zone, which **waypoint** cell to head for to reach each other zone |
| zone proximity | $70CA | a 40×40 (triangular) matrix of how "close" two zones are, 1-4 (6 = same zone) |
| group weights | $67A3 | per AI group, how much the group cares about Raiders in each zone |

Every enemy unit belongs to an AI **group**, stored in byte +$11 of its unit
record (201-205; the table for 206 exists but no unit uses it). For Raiders
+$11 is carrying strength: `$9400` sets the burdened flag when the weight carried
is at least +$11, so a droid with 201+ is never burdened. Byte +$02 is the
unit's **value** (human Raider 12, combat droid 8; sentry/patrol droid 8, android
12, master droid 24). The AI uses it to rank targets, and $7B87 also uses it
when a unit is killed.

All positions here are map cells including the 5-cell border: **Y = row 0-49,
X = column 0-79**. The map is at $C350, 80 bytes per row
(`GetMapElementAddressFrom_DE_Into_HL`, $8424). Two-byte positions such as
`SelectedUnitXYPosition` ($8BDC) store **Y first, then X**.

## The turn

```
AIPlayTurn ($6415):
  for cell in map, top-left to bottom-right (row by row):
    u = map[cell]
    if u < 200: continue                        # not a unit
    if not SelectUnitUnderCursor(u): continue   # wrong team or 0 AP ($8CDB)
    if u.AP < 2: continue
    select u; centre view on it; compute burdened ($9400) and wounded ($950E)
    trail = [u.pos]                             # $649B, cells visited this turn
    AIUnitThink(u)                              # $64D3
    u.AP = 0                                    # so it isn't picked again further down the map
```

Units therefore act in **map order**, not unit-number order. A unit that walks
down the map has had its AP zeroed, so it is skipped when the scan reaches it
again. Morale is not consulted here: a panicked or tired unit just has fewer
action points (they are set at the start of the turn by $617C).

## Deciding what to do (`AIUnitThink`, $64D3)

```
AIUnitThink(u):
  visible = AIFindVisibleEnemies(u.pos)                      # $69E7
  if visible: goto Shoot

  # --- choose a target zone ---
  score[0..39] = 0                                           # $6893
  for each Raider r on the map:                              # $68BD
    z = zone(r.pos)
    if z != 255 and weight[u.group][z] != 0:
      score[z] += weight[u.group][z] * (r.value >> 2)        # 8-bit, wraps
  myZone = zone(u.pos)
  for z in 0..39: score[z] = (score[z] * proximity(myZone, z)) & 0xFF
  targetZone = first z with the highest score (ties -> lowest z)
  if max score == 0: return                                  # do nothing this turn

  # --- travel towards it ---
  loop:
    zoneNow = zone(u.pos)
    if zoneNow == targetZone: break
    waypoint = route(zoneNow, targetZone)                    # $62D9
    repeat:
      r = AIStepTowards(waypoint)                            # $6692
      if r == DEAD or r == BLOCKED: return
      visible = AIFindVisibleEnemies(u.pos)
      if u not standing on a friendly unit and visible: goto Shoot
    until u.pos == waypoint

  # --- in the target zone: close in on the nearest Raider in it ---
  target = nearest Raider in zone(u.pos) by distance()       # $6AAF
  loop:
    r = AIStepTowards(target)
    if r == DEAD or r == BLOCKED: return
    visible = AIFindVisibleEnemies(u.pos)
    if u not standing on a friendly unit and visible: goto Shoot

Shoot:                                                       # $65A0
  cost = (u.APmax * 8) / weapon[u.objectInUse].snapFactor    # weapon +$07, $7A8A (truncating)
  if u.AP >= cost + 3:
    target = visible[random(len(visible))]                   # $7A48, uniform
    fire a SNAP shot at target's cell                        # $99B4 - the same code the player uses
    goto AIUnitThink                                         # start again: maybe shoot again
  # TakeCover ($663F)
  loop:
    best = AIFindCover(u.pos)                                # $6B53
    if best == u.pos:                                        # already in the best spot
      if u.AP >= cost: fire a snap shot as above, then goto AIUnitThink
      return
    r = AIStepTowards(best, retreat=true)
    if r == DEAD or r == BLOCKED: return
    visible = AIFindVisibleEnemies(u.pos)
    if not visible:
      if u standing on a friendly unit: undo the last move ($8D62)
      return
```

The computer **only ever fires snap shots**. It never takes aimed shots and
never sets opportunity fire, but Raiders' opportunity fire is resolved against
it. It keeps 3 AP spare for retreating to cover, and spends them on one last
shot only if it is already in the best cover.

## Moving one cell (`AIStepTowards`, $6692)

```
AIStepTowards(target, retreat=false):
  candidates = the 8 neighbours of u.pos, sorted by distance(n, target)    # $636A
               (stable sort; tie order NW, N, NE, W, E, SW, S, SE)
  for n in candidates:
    diagonal = (n.y != u.y and n.x != u.x)
    result = TestForMovingOntoAnotherUnit(n)       # $789C, the player's movement rules
    if retreat and map[n] is a unit: continue
    if result == NOT_ENOUGH_AP (2): return BLOCKED
    if not retreat and n in trail[0..23]: continue
    if result == OK (5): break
  else: return BLOCKED
  u.AP -= cost; u.+$22 = AP before the move    # the player's code adds the cost to +$22 instead
  move u to n (restoring the cached cell under it, $6499 / +$14)
  re-centre view; show AP
  resolve opportunity fire against n ($A19E)
  if u.constitution == 0: return DEAD
  trail.append(n); return MOVED
```

The trail stops units oscillating between two cells within a turn. Units may
walk onto (and past) friendly units under the normal size rule
(`MoveOverUnitOfSameTeam`, $78D4). They never shoot while standing on one.

**Distance** ($630C) is `2*max(|dY|,|dX|) + min(|dY|,|dX|)`: the exact cost of
the cheapest 8-way path when a straight step costs 2 and a diagonal 3.

## Line of sight (`AIFindVisibleEnemies`, $69E7)

For each Raider on the map the shot-line stepping code (`CalculateFireLineDirection`
$7DA9, `AdvanceFireLineToNextPixel` $7EB2) is run **in map-cell units** (not
pixels), from the viewer's cell towards the Raider's cell. At each cell along the line:

* the Raider's own id → **visible**;
* any other unit (id ≥ 200) → blocked;
* an object (id 146-199) → transparent, continue;
* otherwise the map cell's stats byte **+6** (`MapCellStats` $F3E8, 10 bytes
  per id): non-zero = transparent, 0 = opaque (blocked).

The visible Raiders' (Y,X) are listed at $6996, and the count goes into
`RandomNumberMax` ($7A47) for the random target pick.

## Taking cover (`AIFindCover`, $6B53)

The unit's own cell and its 8 neighbours are each given the number of Raiders
visible from that cell (255 if the cell's stats +6 is 0). The unit's own cell is
blanked while doing this so it doesn't block its own view. The list is sorted
stably, so if the unit's own cell ties for best it stays put. Note that the
check doesn't consider whether a neighbour can be walked onto. If it can't,
`AIStepTowards` moves to whichever neighbour is nearest to it instead.

## Opportunity fire against the moving unit ($A19E)

After every AI step, each **other** team's watch list is checked. The list sits at
$B220 + 500×(team+1), with 3-byte entries (Y, X, shooter) and up to 166 of them,
$FF terminated; $617C clears team 0's list at $B414 at the start of the Raiders'
turn. A shooter fires if its entry matches the cell just entered, it is alive
(+$09), and it has ammo (+$01). It then needs at least its snap-shot cost in AP: if
so it fires a snap shot, otherwise its AP is set to 0. The opportunity-fire
**setup** (the U key, $9998) is not part of the AI. When the Raiders move, the list
checked is team 1's, at $B608, which is the unit table itself. That looks like a
latent bug, harmless in practice because those bytes never match a real cell.

## Data formats

### Zone rectangles ($6FC6, 52 × 5 bytes)

`y1, y2, x1, x2, zone`, where a cell is inside if `y1 <= Y < y2 and x1 <= X < x2`.
`GetZoneAt_DE` ($62A4) returns the zone of the first match, or 255. Rectangle 4
has zone 255 (a hole). There are 40 zones, numbered 0-39.

### Route table ($6BF6-$6FC5)

```
record := $FF from-zone leg+
leg    := $FE waypointY waypointX target-zone*
```

`AIGetWaypoint` ($62D9) finds the record for the current zone and reads its legs
in order, remembering each leg's waypoint. It stops at the first target zone
equal to the wanted zone, or at the end of the record, so **the last leg is
the default** route for any zone not listed. The table has records for zones 0-39
and ends where the zone rectangles begin.

### Zone proximity ($70CA-$73F9)

A lower-triangular matrix. Each row starts with $FF, and row *n* (n = 1..39)
holds the factors for columns 0..n-1. `AIZoneProximity` ($6956) finds row
max(a,b) by counting $FF bytes, then reads column min(a,b). Reading the
diagonal lands on the next row's $FF, which means "same zone" and gives 6.
Quirks, reproduced exactly by `tools/dump_ai.py`:

* **proximity(0,0)**: the count of $FF bytes starts at 1, so row 0 needs a
  256th $FF further on in memory. It returns 24 with the snapshot's contents.
* **Rows 36, 37, 38 are one byte short**, so (35,36), (36,37) and (37,38) read the
  terminator and count as "same zone" (6).
* **Row 39 has no terminator** (zeros follow), so proximity(39,39) = 0. A
  unit standing in zone 39 never targets zone 39.

$73FA-$7531 (312 bytes) is unused (zeros).

### Group weights ($67A3, 6 × 40 bytes)

`weight[group][zone]` sits at $677B + 40×(group − 200), pointed to by $67A1. All groups
weight zones 16-23 most heavily (5). Those are the rooms in the middle of the
base, so the droids converge on Raiders who reach the base's core.

### Unit record fields used by the AI

| offset | meaning |
|---|---|
| +$01 | ammo of object in use |
| +$02 | value (target weight ÷4) |
| +$06 / +$07 | action points max / current |
| +$09 | constitution (0 = dead) |
| +$11 | AI group (Operatives) / carrying strength (Raiders) |
| +$12 | team (0 Raiders, 1 Operatives) |
| +$13 | object in use (weapon id 146-154) |
| +$14 | map cell cached under the unit |
| +$1D | deployment turn ($9E63) |
| +$1E / +$1F | deployment box origin Y / X |
| +$22 | AP spent this turn (but see `AIStepTowards`) |
| +$25 / +$26 | deployment box height / width |

## Workspace

| address | name | use |
|---|---|---|
| $62D5/6 | `AIWaypointY/X` | where the unit is walking to |
| $62D7/8 | `AICurrentZone`, `AITargetZone` | |
| $6307-$630B | `DistancePointA/B` | inputs to `Distance2MaxPlusMin` |
| $6334-$634B | `AIStepCentreYX`, `AIOffsets9`, `AINeighbourOffsets` | neighbour/cover offset tables |
| $634C | `AICandidates` | 9 × (Y, X, key) |
| $63BE-$63C2 | `SortListBase` … | inputs to `SortTriplesByKey` ($63C3) |
| $6413 | `AIMapScanPointer` | unit scan |
| $6499 | `AIUnitCellAddress` | map address of the moving unit |
| $649B | `AITrail` | cells visited this turn (Y,X), $FF terminated |
| $668A | `AIRetreatMode` | |
| $668B | `AIFireAPThreshold` | snap cost + 3 |
| $6893 | `AIZoneScores` | 40 bytes |
| $6996 | `AITargetList` | visible Raiders (Y,X) or zone Raiders (Y,X,dist) |
| $6B52 | `AIStayInCover` | |

## Confidence and open questions

* High: unit order, LOS rules, zone/route/proximity formats, target-zone scoring,
  stepping, and snap-shot-only firing with a 3-AP reserve. All of this is read
  directly from the code, and the tables decode consistently: deployment boxes
  fall inside the zones the groups defend.
* Medium: the meaning of +$02 as a "value". It is only used by the AI and in the
  death handling at $7B87/$9D66, which the turns/morale write-up should confirm.
  Also whether the +$22 difference is a bug or deliberate.
* The route records and group weights were clearly hand-tuned for this map. A
  port should keep them as data, not try to derive them.

## Decoded tables

The rest of this document is generated by `python tools/dump_ai.py` from the
snapshot.


### Zone rectangles ($6FC6)

| # | Y range | X range | zone |
|---|---|---|---|
| 0 | 13-23 | 11-16 | 0 |
| 1 | 41-43 | 12-18 | 1 |
| 2 | 37-40 | 16-16 | 1 |
| 3 | 35-36 | 10-27 | 2 |
| 4 | 28-32 | 3-9 | none |
| 5 | 24-34 | 10-27 | 3 |
| 6 | 13-23 | 17-20 | 4 |
| 7 | 13-23 | 21-27 | 5 |
| 8 | 7-9 | 9-10 | 6 |
| 9 | 3-12 | 11-31 | 6 |
| 10 | 35-43 | 28-29 | 7 |
| 11 | 44-46 | 26-28 | 7 |
| 12 | 35-36 | 30-38 | 8 |
| 13 | 37-43 | 30-34 | 9 |
| 14 | 37-43 | 35-38 | 10 |
| 15 | 44-44 | 29-44 | 11 |
| 16 | 36-43 | 39-42 | 12 |
| 17 | 39-43 | 43-45 | 13 |
| 18 | 44-46 | 45-47 | 13 |
| 19 | 36-38 | 43-48 | 13 |
| 20 | 27-34 | 28-38 | 14 |
| 21 | 27-35 | 39-41 | 15 |
| 22 | 21-35 | 42-58 | 15 |
| 23 | 29-34 | 59-62 | 37 |
| 24 | 21-26 | 28-41 | 16 |
| 25 | 13-14 | 28-33 | 17 |
| 26 | 15-20 | 28-29 | 17 |
| 27 | 7-12 | 32-33 | 17 |
| 28 | 15-20 | 30-33 | 18 |
| 29 | 7-8 | 34-44 | 19 |
| 30 | 9-17 | 34-42 | 20 |
| 31 | 9-17 | 43-44 | 21 |
| 32 | 18-20 | 34-44 | 21 |
| 33 | 6-6 | 32-51 | 22 |
| 34 | 7-12 | 45-51 | 23 |
| 35 | 13-13 | 45-58 | 24 |
| 36 | 14-20 | 45-51 | 25 |
| 37 | 14-20 | 52-58 | 26 |
| 38 | 3-12 | 52-52 | 27 |
| 39 | 3-3 | 53-75 | 28 |
| 40 | 4-12 | 53-68 | 29 |
| 41 | 4-8 | 69-74 | 30 |
| 42 | 9-12 | 69-74 | 31 |
| 43 | 4-13 | 75-76 | 32 |
| 44 | 13-13 | 59-74 | 33 |
| 45 | 14-28 | 59-73 | 34 |
| 46 | 14-28 | 74-76 | 35 |
| 47 | 29-43 | 63-73 | 36 |
| 48 | 35-43 | 62-62 | 37 |
| 49 | 44-46 | 60-62 | 37 |
| 50 | 44-44 | 63-76 | 38 |
| 51 | 29-43 | 74-76 | 39 |

### Zone map

Each cell shows its zone (0-9, then A-Z, a-d for 10-39); `#` = wall-like map cell (LOS-opaque, map-cell stat +6 = 0), `.` = no zone.

```
 0 ................................................................................
 1 ................................................................................
 2 ..........#######################..................##########################...
 3 ..........#666666666666666666666#..................#RSSSSSSSSSSSSSSSSSSSSSSS#...
 4 ..........#666666666666666666666#..................#R######################W#...
 5 ..........#666666#6#6#6#66666666####################R##T#TTTTTTTTTTT#UUUU##W#...
 6 .....######666666666666666666666MMMMMMMMMMMMMMMMMMMMR#TT#T##TT#####T#UUUUU#W#...
 7 .....#...#66666###########6#6666####################R#TT#TTTT######T#UUUUU#W##..
 8 .....#...#6666666666666666#66666#HJJJJJJJJJJ#NNNNNN#R#TT#T##T#T####T#######WW#..
 9 .....#...#66666###########6#6666#H#########LLNNNNNN#R#TT#TTTT######T#VVVVV#WW#..
10 .....######666666666666666666666#H#KKKKKKK#L#NNNNNN#R#TT#T##TT#####T#VVVVV#WW#..
11 ..........#666666#6#6#6#66666666#H#KKKKKKK#L####N###R##T#TTTTTTTTTTT##VVV##W##..
12 ..........#666666666666666666666#H#KKK#KKK#L########R######################W#...
13 ..........#0######4######555#####H#KK###KK#L#OOOOOOOOOOOOOOXXXXXXXXXXXXXXXXW##..
14 ..........#0##0#044######555#HHHHH#KKK#KKK#L##############################ZZZ#..
15 ..........#0#0000444455##555#H#####KKKKKKK#L#PPPP##PQQ#QQQQ###YYYYYYYYY###ZZZ#..
16 ..........#0##000444##555555#H#III###########PPPP######QQQQ###YYYYYYYYY###ZZZ#..
17 ..........#0##00#44###5##555#H#III#########L#PPPP##PQ##QQQQ#YYYY#YYY#YYY###Z##..
18 ..........#0##0###4###5####5#H#III#LLLLL##LL#PPPP#PPQQ#QQQQ#YYYYYYYYYYYY#Y#Z#...
19 ..........#00000044445555555#H#III#LLLLL#LLL#PPPP#PPQQ#QQQQ#YY#YYYYYYY#Y###Z##..
20 ..........#0##0###4###5##5#5################################YYYYYYYYYYYYY#ZZZ#..
21 ..........#0#000#444#555#555#GGGGGG#GGGGG#FFFFFFFFFFFFFFFFF#YYYYYYYYYYYYY#ZZZ#..
22 ........###0###0#444###5###5#GGGGGG#######FFFFFFFFFFFFFFFFF#YYYYYYYYYYYYY#ZZZ#..
23 ........##.0###0#4#####5#555#GGGGGG#GGGGG#FF###FF###FF###FF#YY#YYYYYYY#Y###Z##..
24 ........##33#333#3###333#3#3#GGGGGG#GGGGG#FF####F####F####F#YYYYYYYYYYYY#Y#Z#...
25 .........#333333333333333333#GGGGGG#G#####FF###FF###FF###FF#YYYY#YYY#YYY###Z##..
26 .........#333333333333333333##############FFFFFFFFFFFFFFFFF###YYYYYYYYY###ZZZ#..
27 ...########33333333333333333EEEEEEEEEEEFFFFFFFFFFFFFFFFFFFF###YYYYYYYYY###ZZZ#..
28 ...#......#33333333333333333EEEEEEEEEEEFFFFFFFFFFFFFFFFFFFF###############ZZZ#..
29 ...#......#33333333333333333EEEEEEEEEEEFFFFFFFFFFFFFFFFFFFFbbbb#aaaaaaaaa##d##..
30 ...#......#333333##333333333##E###EEE##FF#FFF#FFF#FFF#######bbb#aaaaaaaaaa#d#...
31 ...#......#333333##333333333#EEEEEEEEE#FFFFFFFFFFFFFF#FFFF##b#b#a#a#a#a#a##d##..
32 ...#......#33333333333333333#####EEEE#####FFFFFFFFFFF#FFFF##bbb#a#a#a#a#a#ddd#..
33 ...########33333333333333333######E####FFFFFFFFFFFFFF##FFF##b#b#a#a#a#a#a#ddd#..
34 .........####333##333##3#3#3############F#FFFFFFFFF#F##FFF##b#b#aaaaaaaaa#ddd#..
35 .........#2##2#####2#########7888888888#####F###F#############b#a#a#a#a#a##d##..
36 ........##22222222222222222277#####8888#CCC#D###D#.....#.#...#b#a#a#a#a#aa#d#...
37 ........########1###########77#999#A##A#CCCDD###D#.....###...#b#a#a#a#a#a##d##..
38 ........###....#1#.........#77999##AA#A#CCC#DDDDD#...........#b#aaaaaaaaa#ddd#..
39 ...............#1#.........#77##99#A##A##C##DD####...........#b#a#a#a#a#a#ddd#..
40 .............###1###.......#77#99##AA#A#CCC#DD#..............#b#a#a#a#a#a#ddd#..
41 ..........####1111##.......#77##99#A##A#CCC#DD#..............#b#a#a#a#a#a##d##..
42 ..........#.#11111##.......#77#9999AAAACCCC#DD#..............#b#aaaaaaaaaa#d#...
43 ..........#####111##.....###77##############DD###..........###b############d#...
44 .............#######.....#777BBBBBBBBBBBBBBBBDDD#..........#bbbccccccccccccc#...
45 .........................#7#7################D#D#..........#b#b##############...
46 .........................#777#..##########..#DDD#..........#bbb#................
47 .........................#####..............#####..........#####................
48 ................................................................................
49 ................................................................................
```

### Route table ($6BF6)

From zone F towards target zone T: walk to the waypoint of the first leg whose list contains T; if no list contains T, the last leg read is used (the default).

| from | waypoint (Y,X) | used for target zones |
|---|---|---|
| 0 | (36,13) | 1, 2 |
|  | (25,15) | 3, 13, 14, 15, 16, 25, 26, 34, 36, 37, 38, 39, 35 |
|  | (35,19) | 7, 8, 9, 10, 11, 12 |
|  | (18,34) | 4, 5 |
|  | (11,19) | *(default)* |
| 1 | (36,16) | *(default)* |
| 2 | (41,16) | 1 |
|  | (36,28) | 7, 8, 9, 10, 11, 12, 13 |
|  | (34,19) | *(default)* |
| 3 | (19,14) | 0 |
|  | (19,18) | 4 |
|  | (12,27) | 5, 6, 22, 19, 17, 20, 21, 23, 27, 28 |
|  | (36,19) | 1, 2, 7, 8, 9, 10, 11, 12, 13 |
|  | (28,40) | *(default)* |
| 4 | (19,14) | 0 |
|  | (19,24) | 5 |
|  | (12,25) | 6, 22, 19, 17, 20, 21, 23, 28, 27, 29, 30, 31, 32, 24, 33 |
|  | (24,17) | *(default)* |
| 5 | (19,19) | 0, 4 |
|  | (12,27) | 6, 22, 19, 17, 20, 21, 23, 28, 27, 29, 30, 31, 32, 24, 33 |
|  | (29,22) | 2, 3, 1, 7, 8, 9, 10, 11, 12, 13 |
|  | (27,27) | *(default)* |
| 6 | (19,14) | 0 |
|  | (19,18) | 4, 3, 2, 1, 7, 8, 9, 10, 11, 12 |
|  | (19,27) | 14, 15, 34, 36, 35, 39, 37, 38, 16, 5, 13 |
|  | (6,32) | *(default)* |
| 7 | (36,27) | 2, 1, 3, 0, 4, 5, 6, 22, 14 |
|  | (35,30) | 8 |
|  | (44,29) | 11 |
|  | (38,30) | *(default)* |
| 8 | (35,29) | 7, 11, 2, 1, 3, 14, 0, 4, 5, 6, 22 |
|  | (42,38) | *(default)* |
| 9 | (38,29) | 7, 2, 1, 3, 0, 4, 5, 6, 22, 11 |
|  | (42,35) | *(default)* |
| 10 | (36,35) | 8 |
|  | (42,34) | 9, 7, 11, 2, 1, 3, 0, 4, 5, 6 |
|  | (42,39) | *(default)* |
| 11 | (43,29) | 7, 2, 1, 3, 0, 4, 5, 6 |
|  | (43,44) | *(default)* |
| 12 | (42,38) | 10, 9, 8, 7, 2, 1, 3, 0, 4, 5, 6 |
|  | (37,43) | *(default)* |
| 13 | (44,44) | 11 |
|  | (37,42) | 12, 10, 9, 8, 7, 2, 1 |
|  | (32,46) | *(default)* |
| 14 | (28,27) | 3, 2, 1, 7, 5, 4, 0, 6, 22, 19, 21 |
|  | (29,39) | *(default)* |
| 15 | (36,44) | 13, 12, 10, 9, 8, 7, 11, 2, 1 |
|  | (29,59) | 37, 36, 38, 39, 35 |
|  | (22,59) | 34 |
|  | (28,37) | 14, 3, 0, 4, 5, 6 |
|  | (21,41) | 16, 17, 18, 19, 20, 21 |
|  | (20,47) | 25, 24, 23, 27, 22, 28 |
|  | (20,56) | *(default)* |
| 16 | (17,18) | 19, 20, 21 |
|  | (21,42) | *(default)* |
| 17 | (8,34) | 19, 22, 6, 5, 4, 0, 27, 28, 29, 30, 23, 24, 33, 31, 32 |
|  | (13,34) | 20, 21 |
|  | (18,30) | 18 |
|  | (21,29) | *(default)* |
| 18 | (18,29) | *(default)* |
| 19 | (8,33) | 17, 16, 18 |
|  | (9,38) | 20 |
|  | (9,43) | 21, 23 |
|  | (7,43) | *(default)* |
| 20 | (8,38) | 19, 22, 6, 5, 4, 0, 3, 2, 1, 7, 8, 9, 27, 28, 29, 33, 30, 31, 32 |
|  | (13,43) | 21, 23 |
|  | (13,33) | *(default)* |
| 21 | (13,42) | 20, 17, 18, 16, 15, 14, 13, 12, 11, 10, 37, 36, 38, 39 |
|  | (8,43) | *(default)* |
| 22 | (7,43) | 16, 17, 18, 19, 20, 21 |
|  | (7,48) | 23 |
|  | (6,31) | 6, 0, 4, 5, 3, 2, 1, 14, 7, 8, 9 |
|  | (6,52) | *(default)* |
| 23 | (9,44) | 17, 19, 20, 21, 18, 16 |
|  | (6,48) | 22, 6, 0, 4, 5, 3, 2, 1 |
|  | (13,48) | *(default)* |
| 24 | (12,48) | 23, 19, 17, 20, 21, 18 |
|  | (14,47) | 25, 15, 16, 14, 13, 12, 11, 8, 9, 7, 3, 2, 1 |
|  | (14,56) | 26, 37, 36, 38 |
|  | (13,59) | 39, 33, 34, 35, 31, 32 |
|  | (12,55) | 29 |
|  | (12,52) | *(default)* |
| 25 | (13,47) | 24, 27, 23, 22, 33, 29, 28, 32, 30, 31, 20, 21, 19, 17, 6 |
|  | (18,52) | 26 |
|  | (21,47) | *(default)* |
| 26 | (13,56) | 24, 33, 27, 23, 29, 30, 31, 32, 28, 22, 19, 17, 20, 21, 6, 34 |
|  | (18,51) | 25 |
|  | (21,56) | *(default)* |
| 27 | (3,53) | 28, 30, 32 |
|  | (6,53) | 29 |
|  | (6,51) | 22, 19, 17, 18, 20, 21, 6, 0, 4, 5, 3, 2, 1 |
|  | (13,52) | *(default)* |
| 28 | (4,71) | 30 |
|  | (4,75) | 31, 32, 35, 39, 38, 37, 36, 34, 33 |
|  | (4,52) | *(default)* |
| 29 | (6,52) | 27, 22, 17, 19, 20, 21, 6, 0, 4, 5 |
|  | (13,55) | *(default)* |
| 30 | (3,71) | *(default)* |
| 31 | (13,71) | *(default)* |
| 32 | (3,75) | 28, 30 |
|  | (14,75) | 35, 39, 38, 36, 37, 34 |
|  | (13,74) | *(default)* |
| 33 | (14,66) | 34 |
|  | (13,75) | 32, 28, 30 |
|  | (12,71) | 31 |
|  | (14,74) | 35, 39, 38, 36, 37 |
|  | (13,58) | *(default)* |
| 34 | (13,66) | 33, 31, 32, 30, 28, 29, 24, 27, 23, 22, 19, 21, 6 |
|  | (21,74) | 35 |
|  | (29,66) | 36, 39, 38, 37 |
|  | (22,58) | *(default)* |
| 35 | (21,73) | 34 |
|  | (29,75) | 39, 38, 36, 37 |
|  | (13,74) | *(default)* |
| 36 | (28,66) | 34 |
|  | (44,68) | 38 |
|  | (33,74) | 39, 35, 30, 31, 32, 33, 28, 39 |
|  | (29,62) | *(default)* |
| 37 | (29,63) | 36, 34, 39, 32, 31, 30, 33, 28 |
|  | (44,63) | 38 |
|  | (29,58) | *(default)* |
| 38 | (43,68) | 36 |
|  | (43,75) | 39, 35, 34, 33, 22, 31, 30, 28 |
|  | (44,62) | *(default)* |
| 39 | (44,74) | 38, 37 |
|  | (28,75) | 35, 34, 30, 31, 32, 33, 28, 39, 27, 24, 23, 22, 17, 19, 20, 21, 6 |
|  | (33,73) | *(default)* |

40 records (zones 0-39); the final $FF is at $6FC5, just before the zone rectangles.

### Zone proximity ($70CA)

Factor used to multiply a zone's score by how close it is to the unit's own zone. Same zone = 6.

```
      0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39
  0  24  3  3  4  4  4  4  2  2  2  2  1  1  1  3  1  1  1  1  2  1  1  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1
  1   3  6  4  4  3  3  2  3  3  3  2  2  2  1  3  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1
  2   3  4  6  4  3  3  2  4  4  4  3  3  2  2  3  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1
  3   4  4  4  6  4  4  3  3  3  3  2  2  2  2  4  3  2  1  1  1  1  1  2  1  1  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1
  4   4  3  3  4  6  4  4  2  2  2  1  1  1  1  3  2  1  1  1  2  1  2  3  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1
  5   4  3  3  4  4  6  4  2  2  2  1  1  1  2  3  2  2  1  1  3  2  2  3  2  2  2  1  2  1  2  1  1  1  1  1  1  1  1  1  1
  6   4  2  2  3  4  4  6  1  1  1  1  1  1  1  3  1  1  2  1  3  2  3  4  3  2  1  1  2  1  2  1  1  1  1  1  1  1  1  1  1
  7   2  3  4  3  2  2  1  6  4  4  4  4  3  3  2  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1
  8   2  3  4  3  2  2  1  4  6  4  4  3  4  3  2  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1
  9   2  3  4  3  2  2  1  4  4  6  4  3  4  3  2  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1
 10   2  2  3  2  1  1  1  4  4  4  6  3  4  3  1  3  1  1  1  1  1  1  1  1  1  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1
 11   1  2  3  2  1  1  1  4  3  3  3  6  3  4  2  3  2  1  1  1  1  1  1  1  1  2  1  1  1  1  1  1  1  1  1  1  1  2  1  1
 12   1  2  2  2  1  1  1  3  4  4  4  3  6  4  3  3  2  1  1  1  1  1  1  2  2  2  2  1  1  1  1  1  1  1  1  1  1  2  1  1
 13   1  1  2  2  1  2  1  3  3  3  3  4  4  6  3  4  3  1  1  1  1  1  1  2  2  3  2  1  1  1  1  1  1  1  2  1  2  2  1  1
 14   3  3  3  4  3  3  3  2  2  2  1  2  3  3  6  4  3  2  2  1  1  1  2  3  3  3  2  2  1  1  1  1  1  1  2  1  2  2  1  1
 15   1  2  2  3  2  2  1  2  2  2  3  3  3  4  4  6  4  2  2  1  2  1  2  3  3  4  4  3  1  2  1  2  2  3  4  3  3  4  2  3
 16   1  1  1  2  1  2  1  1  1  1  1  2  2  3  3  4  6  4  4  2  3  3  2  3  3  4  3  2  1  2  1  1  1  2  2  2  2  2  1  1
 17   1  1  1  1  1  1  2  1  1  1  1  1  1  1  2  2  4  6  4  4  4  4  3  3  2  3  2  2  1  3  1  1  1  1  1  1  1  1  1  1
 18   1  1  1  1  1  1  1  1  1  1  1  1  1  1  2  2  4  4  6  3  3  3  2  2  1  2  2  1  1  2  1  1  1  1  1  1  1  1  1  1
 19   2  1  1  1  2  3  3  1  1  1  1  1  1  1  1  1  2  4  3  6  4  4  4  4  3  3  3  4  2  4  1  1  1  2  1  1  1  1  1  1
 20   1  1  1  1  1  2  2  1  1  1  1  1  1  1  1  2  3  4  3  4  6  4  4  4  3  3  3  4  2  3  1  1  1  2  1  1  1  1  1  1
 21   1  1  1  1  2  2  3  1  1  1  1  1  1  1  1  1  3  4  3  4  4  6  4  4  4  4  4  4  2  4  1  1  1  2  1  1  1  1  1  1
 22   2  1  1  2  3  3  4  1  1  1  1  1  1  1  2  2  2  3  2  4  4  4  6  4  4  3  4  4  3  4  2  2  2  3  2  1  1  1  1  1
 23   1  1  1  1  2  2  3  1  1  1  1  1  2  2  3  3  3  3  2  4  4  4  4  6  4  4  4  4  3  4  2  2  2  3  3  2  1  1  1  1
 24   1  1  1  1  1  2  2  1  1  1  1  1  2  2  3  3  3  2  1  3  3  4  4  4  6  4  4  4  3  4  2  3  3  4  3  2  2  2  1  1
 25   1  1  1  2  1  2  1  1  1  1  2  2  2  3  3  4  4  3  2  3  3  4  3  4  4  6  4  4  2  4  2  2  2  3  3  2  2  2  1  2
 26   1  1  1  1  1  1  1  1  1  1  1  1  2  2  2  4  3  2  2  3  3  4  4  4  4  4  6  4  2  4  2  3  2  4  3  2  3  2  1  2
 27   1  1  1  1  1  2  2  1  1  1  1  1  1  1  2  3  2  2  1  4  4  4  4  4  4  4  4  6  4  4  3  3  2  3  3  2  1  1  1  1
 28   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  2  2  2  3  3  3  2  2  4  6  4  4  3  4  3  3  3  1  2  1  2
 29   1  1  1  1  1  2  2  1  1  1  1  1  1  1  1  2  2  3  2  4  3  4  4  4  4  4  4  4  4  6  3  3  2  3  3  2  1  1  1  1
 30   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  2  2  2  2  2  3  4  3  6  3  4  3  2  2  2  2  1  2
 31   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  2  1  1  1  1  1  1  2  2  3  2  3  3  3  3  3  6  4  4  4  4  2  2  2  2
 32   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  2  1  1  1  1  1  1  2  2  3  2  2  2  4  2  4  4  6  4  3  4  2  2  2  3
 33   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  3  2  1  1  2  2  2  3  3  4  3  4  3  3  3  3  4  4  6  4  4  4  4  2  3
 34   1  1  1  1  1  1  1  1  1  1  1  1  1  2  2  4  2  1  1  1  1  1  2  3  3  3  3  3  3  3  2  4  3  4  6  4  4  3  3  4
 35   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  3  2  1  1  1  1  1  1  2  2  2  2  2  3  2  2  4  4  4  4  6  6  4  4  4
 36   1  1  1  1  1  1  1  1  1  1  1  1  1  2  2  3  2  1  1  1  1  1  1  1  2  2  3  1  1  1  2  2  2  4  4  6  1  6  4  4
 37   1  1  1  1  1  1  1  1  1  1  1  2  2  2  2  4  2  1  1  1  1  1  1  1  2  2  2  1  2  1  2  2  2  4  3  4  6  1  6  3
 38   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  2  1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  2  2  2  3  4  4  6  1  4
 39   1  1  1  1  1  1  1  1  1  1  1  1  1  1  1  3  1  1  1  1  1  1  1  1  1  2  2  1  2  1  2  2  3  3  4  4  4  3  4  0
```
Quirks (the matrix above is what the game computes): proximity(0,0) needs a 256th $FF and returns 24; rows 36-38 are one entry short, so (35,36), (36,37) and (37,38) read the terminator and give 6; row 39 has no terminator, so proximity(39,39) = 0.

### Group weights ($67A3, 40 bytes per group)

Weight given to an enemy (Raider) standing in each zone, per AI group. Group = unit record byte +$11 (201-206).

| group | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 38 | 39 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 201 | 3 | 0 | 2 | 3 | 3 | 3 | 2 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 5 | 5 | 5 | 5 | 5 | 5 | 3 | 5 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 1 | 1 | 1 | 1 |
| 202 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 3 | 4 | 5 | 5 | 5 | 5 | 5 | 3 | 5 | 3 | 2 | 2 | 3 | 2 | 4 | 1 | 1 | 1 | 2 | 1 | 1 | 1 | 1 | 1 | 1 |
| 203 | 1 | 3 | 4 | 1 | 1 | 1 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 3 | 1 | 1 | 4 | 5 | 5 | 5 | 5 | 5 | 3 | 5 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 1 | 1 | 1 | 1 |
| 204 | 1 | 1 | 1 | 1 | 1 | 1 | 2 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 2 | 4 | 5 | 5 | 5 | 5 | 5 | 4 | 5 | 3 | 2 | 2 | 3 | 2 | 3 | 1 | 1 | 1 | 2 | 1 | 1 | 1 | 1 | 1 | 1 |
| 205 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 3 | 2 | 3 | 5 | 3 | 0 | 2 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 206 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 4 | 5 | 5 | 5 | 5 | 5 | 2 | 5 | 3 | 2 | 2 | 3 | 2 | 3 | 1 | 1 | 1 | 1 | 0 | 1 | 0 | 0 | 0 | 0 |

### Operative units

Units are placed by $9E63 on turn +$1D at a random cell in the box Y = +$1E + rand(+$25), X = +$1F + rand(+$26) (retrying cells that are occupied or impassable). Zone is the zone of the box origin.

| unit | type | group (+$11) | value (+$02) | turn (+$1D) | deploy Y | deploy X | zone |
|---|---|---|---|---|---|---|---|
| 220 | Sentry droid | 201 | 8 | 0 | 5-5 | 16-28 | 6 |
| 221 | Sentry droid | 201 | 8 | 0 | 13-23 | 11-28 | 0 |
| 222 | Sentry droid | 201 | 8 | 0 | 30-31 | 19-36 | 3 |
| 223 | Sentry droid | 203 | 8 | 0 | 30-45 | 28-46 | 14 |
| 224 | Sentry droid | 202 | 8 | 0 | 13-26 | 45-76 | 24 |
| 225 | Sentry droid | 202 | 8 | 0 | 3-45 | 61-77 | 28 |
| 226 | Sentry droid | 204 | 8 | 0 | 13-23 | 11-28 | 0 |
| 227 | Sentry droid | 204 | 8 | 0 | 3-3 | 52-75 | 27 |
| 228 | Sentry droid | 205 | 8 | 0 | 8-15 | 34-43 | 19 |
| 229 | Android | 205 | 8 | 0 | 21-25 | 29-40 | 16 |
| 230 | Android | 201 | 12 | 0 | 13-23 | 11-28 | 0 |
| 231 | Android | 201 | 12 | 0 | 11-11 | 16-28 | 6 |
| 232 | Android | 201 | 12 | 0 | 34-34 | 23-27 | 3 |
| 233 | Android | 201 | 12 | 0 | 30-31 | 19-36 | 3 |
| 234 | Android | 203 | 12 | 0 | 30-45 | 28-46 | 14 |
| 235 | Android | 202 | 12 | 0 | 13-26 | 45-76 | 24 |
| 236 | Android | 202 | 12 | 0 | 13-26 | 45-76 | 24 |
| 237 | Android | 204 | 12 | 0 | 13-23 | 11-28 | 0 |
| 238 | Android | 204 | 12 | 0 | 13-13 | 45-75 | 24 |
| 239 | Android | 205 | 12 | 0 | 8-15 | 34-43 | 19 |
| 240 | Android | 201 | 8 | 0 | 13-23 | 11-28 | 0 |
| 241 | Patrol droid | 204 | 8 | 0 | 30-31 | 19-36 | 3 |
| 242 | Patrol droid | 204 | 8 | 0 | 7-9 | 26-30 | 6 |
| 243 | Patrol droid | 203 | 8 | 0 | 30-45 | 28-46 | 14 |
| 244 | Patrol droid | 202 | 8 | 0 | 13-26 | 45-76 | 24 |
| 245 | Patrol droid | 204 | 8 | 0 | 3-45 | 61-77 | 28 |
| 246 | Patrol droid | 204 | 8 | 0 | 13-23 | 11-28 | 0 |
| 247 | Patrol droid | 204 | 8 | 0 | 3-3 | 52-75 | 27 |
| 248 | Patrol droid | 204 | 8 | 0 | 31-31 | 45-75 | 15 |
| 249 | Patrol droid | 204 | 8 | 0 | 13-13 | 45-75 | 24 |
| 250 | Master droid | 201 | 24 | 0 | 13-23 | 11-28 | 0 |
| 251 | Master droid | 202 | 24 | 0 | 13-26 | 45-76 | 24 |
| 252 | Master droid | 204 | 24 | 0 | 13-13 | 45-75 | 24 |
| 253 | Master droid | 205 | 24 | 0 | 8-15 | 34-43 | 19 |
| 254 | Master droid | 205 | 24 | 0 | 8-15 | 34-43 | 19 |
