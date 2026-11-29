# Computer opponent (team 1, the Operatives) - see Docs/ai.md
# Coordinates: map cells including the 5-cell border, Y = row 0-49, X = column 0-79.
# SelectedUnitXYPosition ($8BDC) holds Y at $8BDC and X at $8BDD.

# ---------------------------------------------------------------- zone helpers
b $62A2 AI: zone table scan pointer
@ $62A2 label=AIZoneScanPointer
W $62A2,2 Pointer into #R$6FC6 while searching
c $62A4 AI: find the zone containing a map cell
@ $62A4 label=GetZoneAt_DE
D $62A4 Scans the 52 zone rectangles at #R$6FC6 and returns the zone of the first one that contains the cell.
R $62A4 E Y (row)
R $62A4 D X (column)
R $62A4 O:A Zone (0-39), or 255 if the cell is in no zone
C $62A4 52 rectangles
C $62B0 Y < y1?
C $62B5 Y >= y2?
C $62BA X < x1?
C $62BE X >= x2?
C $62C2 A=zone number
C $62C5 Next rectangle (5 bytes)
C $62D2 Not in any zone
b $62D5 AI: movement waypoint and zones
@ $62D5 label=AIWaypointY
B $62D5,1 Waypoint/target cell Y the unit is walking towards
@ $62D6 label=AIWaypointX
B $62D6,1 Waypoint/target cell X
@ $62D7 label=AICurrentZone
B $62D7,1 Zone the unit is in
@ $62D8 label=AITargetZone
B $62D8,1 Zone the unit has chosen to attack
! $62D6
! $62D7
! $62D8
c $62D9 AI: look up the waypoint from the current zone towards the target zone
@ $62D9 label=AIGetWaypoint
D $62D9 Searches the route table at #R$6BF6 for the record of #R$62D7, then reads its legs (FE y x zone...). The waypoint of the last leg read is left in #R$62D5; reading stops at the first zone equal to #R$62D8, or at the end of the record (so the last leg is the default route).
C $62D9 Route table
C $62DC Find the next $FF record marker
C $62E2 B=record's 'from' zone
C $62E3 Is it the current zone?
C $62EA $FE starts a leg: FE waypointY waypointX
C $62F0 Waypoint Y
C $62F5 Waypoint X
C $62FA Is this the target zone?
C $62FF Yes: use this leg's waypoint
C $6300 End of record: use the last (default) leg
b $6307 AI: distance calculation workspace
@ $6307 label=DistancePointA
B $6307,2 Point A (Y,X)
@ $6309 label=DistancePointB
B $6309,2 Point B (Y,X)
@ $630B label=DistanceAbsDY
B $630B,1 |dY|
! $6308
! $6309
! $630A
! $630B
c $630C AI: distance between two cells (2*max + min)
@ $630C label=Distance2MaxPlusMin
D $630C Returns 2*max(|dY|,|dX|) + min(|dY|,|dX|) between #R$6307 and #R$6309. This is the exact cost of the shortest 8-way path when straight steps cost 2 and diagonal steps cost 3.
R $630C O:A Distance
C $630C |Ya - Yb|
C $631B |Xa - Xb|
C $632A |dX| < |dY|?
C $632D 2*|dX| + |dY|
C $6331 |dX| + 2*|dY|
b $6334 AI: step and cover workspace
@ $6334 label=AIStepCentreYX
B $6334,2 Cell (Y,X) the 8 neighbours are built around
@ $6336 label=AIListPointer
W $6336,2 List pointer; also used as a byte for the best zone score in #R$64D3
@ $6338 label=AIOffsetPointer
W $6338,2 Pointer into the offset table below
@ $633A label=AIOffsets9
B $633A,2 (0,0) - the cell itself; first, so it wins ties in #R$6B53
@ $633C label=AINeighbourOffsets
B $633C,16,2 (dY,dX) for NW, N, NE, W, E, SW, S, SE
@ $634C label=AICandidates
B $634C,30,3 9 x (Y, X, key) candidate cells; key is a distance (#R$636A) or a visible-enemy count (#R$6B53)
! $6335
! $6336
! $6338
! $634C
c $636A AI: list the 8 neighbours of a cell sorted by distance to the waypoint
@ $636A label=AIBuildNeighbourList
D $636A For each of the 8 neighbours of #R$6334 stores (Y, X, distance to #R$62D5) at #R$634C, then sorts the list by distance (ties keep the NW, N, NE, W, E, SW, S, SE order).
C $6376 Distance is measured to the waypoint
C $6390 Neighbour Y
C $6399 Neighbour X
C $63A1 Distance to waypoint
C $63B5 Sort 8 entries (7 passes)
b $63BE AI: sort workspace
@ $63BE label=SortListBase
W $63BE,2 First entry of the list to sort
@ $63C0 label=SortPointer
W $63C0,2 Entry being compared
@ $63C2 label=SortCount
B $63C2,1 Number of entries minus 1
! $63C0
! $63C2
c $63C3 AI: bubble sort a list of 3-byte entries by their third byte
@ $63C3 label=SortTriplesByKey
D $63C3 Sorts #R$63C2+1 entries of (Y, X, key) at #R$63BE into ascending order of key. Equal keys are never swapped, so the sort is stable.
C $63E5 Is this entry's key smaller than the previous entry's?
C $63E8 Yes: swap the two 3-byte entries

# ---------------------------------------------------------------- turn
b $6413 AI: map scan pointer
@ $6413 label=AIMapScanPointer
W $6413,2 Next map cell to look at for a unit to move
c $6415 AI: play the computer's (Operatives') turn
@ $6415 label=AIPlayTurn
D $6415 Called from #R$617C when team 1 is to move. Scans the map from the top-left cell to the bottom-right, so units act in map order (row by row). Each unit of the current team with at least 2 action points is selected, the view is centred on it and #R$64D3 decides what it does. Afterwards its action points are set to 0 so it is not picked again when it has moved further down the map.
C $6422 Is it a unit?
C $6426 Current team with action points?
C $6438 Action points
C $643B Fewer than 2: skip it
C $6445 Remember the unit's map cell address
C $644B Map address -> (Y,X)
C $644E Centre the view on the unit
C $6454 Burdened?
C $6457 Wounded?
C $645D Clear the trail of visited cells
C $646A The trail starts with the unit's own cell
C $6476 Decide and act
C $647D The unit has finished: no action points left
C $6489 Until the end of the map
b $6498 AI: unit state
@ $6498 label=AIChaseZone
B $6498,1 Zone used by #R$6AAF
@ $6499 label=AIUnitCellAddress
W $6499,2 Map address of the moving unit's cell
@ $649B label=AITrail
B $649B,54,2 Cells (Y,X) visited this turn, $FF terminated; #R$6692 won't step back onto one
@ $64D1 label=AITrailPointer
W $64D1,2 Next free slot in #R$649B
! $6499
! $649B
! $64D1
c $64D3 AI: decide what a unit does
@ $64D3 label=AIUnitThink
D $64D3 The decision loop for one unit:
D $64D3 1. If any Raider is visible (#R$69E7) go to #R$65A0 and shoot.
D $64D3 2. Otherwise score every zone (#R$68BD): for each zone the sum of weight[group][zone] * (unit value / 4) over the Raiders standing in it, multiplied by the proximity of that zone to the unit's own zone (#R$6956). The highest score is the target zone (ties go to the lowest zone number). If every score is 0 the unit does nothing.
D $64D3 3. While not in the target zone, walk to the waypoint for (current zone, target zone) from the route table (#R$62D9), one cell at a time (#R$6692), then look up the next waypoint.
D $64D3 4. In the target zone, walk towards the nearest Raider in that zone (#R$6AAF).
D $64D3 After every step, if the unit is not standing on a friendly unit and a Raider is visible, it goes to #R$65A0. A step that fails (blocked, or not enough action points) ends the unit's turn.
C $64D3 Any Raider in line of sight?
C $64DB Yes: shoot (or take cover)
C $64DE Score zones by the Raiders in them
C $64E5 Unit's own zone
C $64EB For each of the 40 zones
C $64FA A=proximity(own zone, zone)
C $6501 score = score * proximity (8-bit, so it can wrap)
C $650F Find the zone with the highest score
C $6521 Strictly higher scores only: ties keep the lowest zone
C $6530 No Raider worth attacking: do nothing
C $6535 Which zone is the unit in now?
C $6542 Already in the target zone?
C $6545 Get the waypoint towards the target zone
C $6548 Take a step towards the waypoint
C $654B Unit was killed (by opportunity fire)
C $654C Couldn't move
C $654F Any Raider in line of sight now?
C $6556 Cell under the unit
C $6559 Standing on a friendly unit: don't shoot
C $6565 Reached the waypoint?
C $6577 Yes: pick the next waypoint
C $6579 In the target zone: list Raiders in this zone, nearest first
C $657C Walk towards the nearest one
C $6582 Take a step towards it
C $6589 Any Raider in line of sight now?
@ $65A0 label=AIShoot
N $65A0 A Raider is in line of sight. Shoot if there are enough action points for a snap shot plus 3 spare, otherwise look for cover.
C $65A4 Object in use (weapon)
C $65B2 Action points max
C $65B5 Weapon snap shot factor
C $65B8 C=snap shot cost = APmax*8/factor
C $65BC Keep 3 action points in reserve
C $65CD Not enough: take cover instead
@ $65CF label=AIFireSnapShot
C $65CF Save the view so it can be restored after the shot
C $65E1 Fire origin = the unit
C $65E4 Pick one of the visible Raiders at random
C $65F0 View top-left = target cell (Y)
C $65F5 View top-left = target cell (X)
C $65F9 Cursor at the centre of the view's top-left cell = the target
C $6607 The computer always fires snap shots
C $660F Restore the view
C $663C Think again (shoot again while action points allow)
@ $663F label=AITakeCover
N $663F Not enough action points to shoot and keep a reserve. Move to the adjacent cell that can see the fewest Raiders.
C $663F Find the adjacent cell with the fewest Raiders in view
C $6642 Already in the best cell?
C $6648 Yes: fire anyway if there are enough action points for the shot itself
C $665C Step to the best cell (retreat mode: never onto a unit, may revisit cells)
C $6673 Still seen by a Raider? Try again
C $6681 Don't finish the turn standing on a friendly unit
b $668A AI: shooting and retreat state
@ $668A label=AIRetreatMode
B $668A,1 1 while stepping into cover
@ $668B label=AIFireAPThreshold
B $668B,1 Snap shot cost + 3
@ $668C label=AISavedViewCursor
W $668C,2
@ $668E label=AISavedViewStart
W $668E,2
@ $6690 label=AISavedUnitYX
W $6690,2
! $668B
! $668C
! $668E
! $6690
c $6692 AI: take one step towards #R$62D5
@ $6692 label=AIStepTowards
D $6692 Tries the 8 neighbours in order of distance to the waypoint, using the same movement rules as the player (#R$789C). The first legal one is moved onto; cells already on the trail #R$649B are skipped (except in retreat mode, which instead skips cells holding a unit). Opportunity fire is resolved after the move (#R$A19E).
R $6692 O:F Z if the unit was killed
R $6692 O:A 1 if it could not move (blocked or not enough action points), 2 if it moved
C $6698 8 neighbours sorted by distance to the waypoint
C $66A4 Candidate cell
C $66B8 Diagonal move? (both Y and X differ)
C $66D5 Check the move as if the player had made it
C $66DE Retreat mode?
C $66E4 Cell holds a unit: try the next candidate
C $66EC Result 2 = not enough action points: stop
C $66F9 Has the unit already been here this turn?
C $6715 Yes: try the next candidate
C $6721 Result 5 = move is legal
C $6730 No neighbour could be moved onto
C $673C Make the move
C $674D Spend the action point cost
C $6754 Sets +$22 to the action points before the move (the player's move adds the cost to +$22 instead)
C $6758 Put back what was under the unit in its old cell
C $6765 Remember what is under the unit in its new cell
C $676C Put the unit in the new cell
C $677F Opportunity fire from Raiders watching this cell
C $6786 Constitution
C $678A Killed: return with Z set
C $678B Add the cell to the trail
C $679B Moved
b $679F AI: candidate cell
@ $679F label=AICandidateYX
W $679F,2 Neighbour (Y,X) being tried
b $67A1 AI: group weight tables
@ $67A1 label=AIGroupWeightsPointer
W $67A1,2 Weight table for the unit being moved
@ $67A3 label=AIGroupWeights
D $67A3 One 40-byte table per AI group, indexed by zone. The group is the unit record's +$11 byte (201-206); for Raiders that byte is carrying strength, and droids never become burdened because it is 200 or more. A zone's weight says how much the group cares about Raiders standing in that zone.
B $67A3,40,8 Group 201
B $67CB,40,8 Group 202
B $67F3,40,8 Group 203
B $681B,40,8 Group 204
B $6843,40,8 Group 205
B $686B,40,8 Group 206 (no unit uses it)
@ $6893 label=AIZoneScores
B $6893,40,8 Score for each zone (#R$68BD, #R$64D3)
! $6893
b $68BB AI: saved unit position
@ $68BB label=AISavedYX
B $68BB,2 Unit (Y,X) while other cells are examined
! $68BC
c $68BD AI: score the zones by the Raiders in them
@ $68BD label=AIScoreZones
D $68BD Clears #R$6893, then for each Raider (team 0) on the map adds weight[group][zone] * (Raider's +$02 value / 4) to the score of the zone the Raider stands in. The value is 12 for human Raiders and 8 for combat droids. The sum is 8-bit and can wrap.
C $68C3 Weight tables start at #R$67A3 for group 201
C $68CD Group = unit +$11
C $68D6 Weight table for this unit's group
C $68D9 Clear the 40 zone scores
C $68F0 A unit?
C $68F7 Raiders only (team 0)
C $6907 Zone of the Raider
C $6918 Weight of that zone for this group
C $6921 Raider's value (+$02) / 4
C $692A weight * value/4
C $6930 Add to the zone's score
b $6952 AI: zone proximity lookup
@ $6952 label=AIUnitZone
B $6952,1 Zone of the unit being moved
@ $6953 label=AIZoneIndex
B $6953,1 Zone being scored
@ $6954 label=AIZoneMax
B $6954,1
@ $6955 label=AIZoneMin
B $6955,1
! $6953
! $6954
! $6955
c $6956 AI: proximity factor between two zones
@ $6956 label=AIZoneProximity
D $6956 Looks up proximity(#R$6952, #R$6953) in the triangular matrix at #R$70CA: row max(a,b) (found by counting $FF markers) at column min(a,b). The diagonal reads the row's $FF terminator and returns 6. See Docs/ai.md for the data quirks (zone 0, rows 36-39).
R $6956 O:A Factor (1-4 between zones, 6 within a zone)
C $6971 Matrix, one byte before its first $FF
C $6974 Count $FF row markers until row max(a,b)
C $6988 Column min(a,b)
C $698D Diagonal: same zone
b $6990 AI: line of sight workspace
B $6990,2 Unused
@ $6992 label=AIMapScanPointer2
W $6992,2
@ $6994 label=AIListWritePointer
W $6994,2
@ $6996 label=AITargetList
D $6996 Visible Raiders as (Y,X) pairs (#R$69E7), or Raiders in the unit's zone as (Y,X,distance) (#R$6AAF); $FF terminated.
B $6996,78,8
@ $69E4 label=AITargetListSentinel
B $69E4,2 Never cleared
@ $69E6 label=AILOSTargetUnit
B $69E6,1 Unit whose visibility is being tested
! $6992
! $6994
! $6996
! $69E6
c $69E7 AI: list the Raiders the unit can see
@ $69E7 label=AIFindVisibleEnemies
D $69E7 For every Raider (team 0) on the map, traces a line from the unit's cell #R$8BDC to the Raider's cell in map-cell steps using the shot line code (#R$7DA9, #R$7EB2). The Raider is visible if the line reaches it before entering a cell that holds another unit or a map cell whose stats byte +6 is 0 (opaque). Objects (ids 146-199) do not block. Each visible Raider's (Y,X) is added to #R$6996, and #R$7A47 is set to the count so that #R$7A48 can pick one at random.
C $69E7 Map
C $69F3 Clear the list
C $69FD Viewer cell
C $6A03 Count of visible Raiders
C $6A0F A unit?
C $6A16 Raiders only
C $6A1F Raider (Y,X)
C $6A22 Trace from the viewer (in map cells, not pixels)
C $6A4F Set up the line to the Raider
C $6A52 Next cell along the line
C $6A60 Reached the Raider?
C $6A67 Another unit blocks the view
C $6A6C Objects (146-199) don't block
C $6A70 Map cell stats +6: 0 = opaque
C $6A7B Visible: add (Y,X) to the list
C $6A8B Count it
b $6AAD AI: zone list pointer
@ $6AAD label=AIZoneListPointer
W $6AAD,2
c $6AAF AI: list the Raiders in the unit's zone, nearest first
@ $6AAF label=AIListEnemiesInZone
D $6AAF Stores (Y, X, distance) at #R$6996 for each Raider in the same zone as the unit, then sorts the list by distance (#R$630C, #R$63C3), so the nearest comes first.
C $6AC3 Unit's zone
C $6AE0 Raiders only
C $6AF0 Raider's zone
C $6AF6 Same zone as the unit?
C $6B15 Distance from the unit
C $6B3D Sort 25 entries
b $6B4C AI: cover search workspace
@ $6B4C label=AICoverListPointer
W $6B4C,2
@ $6B4E label=AICoverOffsetPointer
W $6B4E,2
@ $6B50 label=AICoverCentreYX
B $6B50,2
@ $6B52 label=AIStayInCover
B $6B52,1 1 if the unit's own cell is the best cover
! $6B4E
! $6B50
! $6B51
! $6B52
c $6B53 AI: find the adjacent cell that can see the fewest Raiders
@ $6B53 label=AIFindCover
D $6B53 For the unit's own cell and its 8 neighbours, counts the Raiders visible from there (#R$69E7); an opaque cell counts 255. The unit's own cell is emptied while doing this so it doesn't block its own view. The 9 (Y, X, count) entries at #R$634C are sorted, so the first is the best cover; the own cell comes first in the offsets, so it wins ties. #R$6B52 is set to 1 if the best cell is the unit's own.
C $6B6C Empty the unit's cell while looking
C $6B74 Own cell and 8 neighbours
C $6BA4 Map cell stats +6: 0 = opaque
C $6BAA Can't stand there: worst possible
C $6BAE Count Raiders visible from this cell
C $6BCF Put the unit back
C $6BD8 Sort the 9 entries (8 passes)
C $6BE0 Is the best cell the unit's own?

# ---------------------------------------------------------------- data tables
b $6BF6 AI: route table (waypoints between zones)
@ $6BF6 label=AIRouteTable
D $6BF6 One record per zone: $FF, from-zone, then legs of $FE, waypoint Y, waypoint X, target zones... A unit in the from-zone heading for a target zone walks to the waypoint of the leg listing that target zone; the last leg of a record is the default for unlisted zones. Decoded by tools/dump_ai.py.
B $6BF6,976,16
b $6FC6 AI: zone rectangles
@ $6FC6 label=AIZoneRectangles
D $6FC6 52 entries of y1, y2, x1, x2, zone: a cell (Y,X) is in the zone if y1 <= Y < y2 and x1 <= X < x2. The first matching entry wins; zone 255 means no zone. There are 40 zones (0-39).
B $6FC6,260,5
b $70CA AI: zone proximity matrix
@ $70CA label=AIZoneProximityMatrix
D $70CA Lower-triangular matrix of factors (1-4) between pairs of zones, used to favour nearby zones when choosing a target. Each row starts with $FF; row n holds columns 0..n-1. Rows 36-38 are one byte short and row 39 has no terminator; see Docs/ai.md.
B $70CA,816,16
b $73FA Unused
B $73FA,312,16
