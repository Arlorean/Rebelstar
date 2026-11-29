# Data structures overlay (data-structures fork). See Docs/data-structures.md.
# Hand-editable; regenerate tables with tools/dump_tables.py if layouts change.

# ---- record lookup routines
D $87DE Point IX at the 40-byte unit record for unit id A (200-254): IX = $B608 + 40*(A-200).
R $87DE A Unit id (200-254)
R $87DE IX Unit record (see #R$B608 for the layout)
D $87FB Point IX at the 16-byte object record for object id A (146-175): IX = $F1FE + 16*(A-146). Used for every object, not just weapons.
R $87FB A Object id (146-175)
R $87FB IX Object record (see #R$F1FE for the layout)
D $880C Point IY at the 10-byte map-cell record for scenery element A (0-145): IY = $F3E8 + 10*A.
R $880C A Map element id (0-145)
R $880C IY Map-cell record (see #R$F3E8 for the layout)
D $8424 HL = $C350 + 80*E + D: address of map square (Y=E, X=D). XY pairs are stored Y first (low byte) then X.
R $8424 E Y (0-49)
R $8424 D X (0-79)
@ $8BE3 label=GatherObjectsOnSquare
D $8BE3 Collect the floor objects (#R$F99C) on the selected square (#R$8BDC) into the list at $8BAE as (object, ammo) pairs; $8BAD receives the scenery element underneath the pile. Stops after 20 objects, although only the first 10 pairs are cleared.
@ $90B9 label=FindTopObjectOfPile
D $90B9 $90B8 = the object in the $8BAE list with the highest display priority (object +$0A); this is the element shown on the map square.
@ $90FE label=AddFloorObject
D $90FE Store object $90FC (ammo $90FD) at the selected square (#R$8BDC) in the first free slot of the floor-object table #R$F99C, remembering the scenery element $8BDF underneath.
@ $932E label=RemoveFloorObject
D $932E Free the floor-object slot holding object $90FC with ammo $90FD at the selected square.
@ $9235 label=IsThereRoomToDrop_NZ
D $9235 NZ if object $90FC can be dropped on the selected square: fewer than 10 objects already there and total bulk (object +$09) including the new object < 21.
@ $928D label=ShowPickupList
D $928D List up to 7 objects on the square (from $8BAE) for the PICKUP menu; $928A ends as count+1.
@ $936C label=HasFreeSlot_NZ
D $936C NZ if the selected unit has an empty object slot, otherwise show YOU ALREADY CARRY FOUR THINGS and return Z.
@ $93AC label=SumCarriedWeight
D $93AC $936B = total weight (object +$08) of the objects in the selected unit's four slots.
@ $93DD label=IsTooHeavyToPickUp_NZ
D $93DD NZ (too heavy) if carried weight + weight of object $90FC >= 2*strength (unit +$11).
@ $9400 label=UpdateBurdenedFlag
D $9400 BURDENED (#R$93FF = 1) when carried weight >= strength (unit +$11). Burdened units pay double AP to move.
@ $9416 label=PutObjectInFreeSlot
D $9416 Put object $90FC (ammo $90FD) in the first empty slot and make it the object in use.
@ $950E label=UpdateWoundedFlag
D $950E WOUNDED (#R$9526 = 1) when constitution (unit +$09) < wound level (unit +$0A).
@ $9D81 label=AdjustStatPair
D $9D81 Add the signed amount $9D7F to the current value at IX+($9D80)+1, clamped to 0 and to the maximum at IX+($9D80). Used with $9D80 = $08 (constitution), $0B (morale) and $20 (stamina).
R $9D81 IX Unit record
@ $9D66 label=AddToTeamScore
D $9D66 Add A to the 16-bit score of team $9D65 at $778E+2*team.
D $904B Point the selected unit's map-graphic entry (#R$D2F0 + 3*unit id) at the sprite showing its class (unit +$00) holding the object in use, from #R$B04C.
D $9DB2 LOAD: costs round(AP max/2). Finds the ammunition named by the weapon's object +$05 in a slot, removes it, and sets the weapon's ammo to the pack's object +$01 (it replaces, it does not add).
D $944D PICKUP: choose from the pile; needs a free slot, costs round(AP max/4), fails (OBJECT IS TOO HEAVY) if the new total weight would reach 2*strength. The object goes in the first free slot and becomes the object in use.
D $9136 DROP the object in use: costs round(AP max/10); NO ROOM TO DROP OBJECT unless #R$9235 allows it. The object joins #R$F99C and the top object of the pile becomes the unit's cell-under (+$14).
D $8F1B CHANGE OBJECT (not for units with flag bit 2): 0 = put away (round(AP max/10)), 1-4 = use slot n (round(AP max/10), or round(AP max/5) if something was already in use).
D $A310 Moving into a square while using a special object: MEDI PROBE into a non-droid or DROID PROBE into a droid costs all of AP max (must be untouched) and restores rand(0..8) constitution; DROID KEY into a droid costs round(AP max/5) and toggles its switched-off flag (+$27 bit 4); LAWN MOWER turns grass/flowers (121-124) under the unit into floor; COFFEE TOKEN into a COFFEE MACHINE (77) costs round(AP max/3) and becomes COFFEE (173). Otherwise falls through to #R$96B7 (keys and doors).
D $A551 When a unit with full AP is selected holding COFFEE (173): offer it; Y = morale +rand(0..19), stamina +rand(0..9), the coffee is used up and AP drop to 0.
N $96B7 Keys and doors: moving into scenery whose cell +8 equals the object in use costs round(AP max/4) and turns the square into cell +9 (KEY: SECURITY DOOR 66/67 <-> OPEN DOOR 141/140).

# ---- unit records
b $B608 Unit 200: LEEDER KRENON (Raiders)
D $B608 Unit records: 40 bytes each for unit ids 200-254 (the 56th record, id 255, is junk). Map squares holding ids >= 200 are units; positions exist only on the map.
B $B608,1 +$00 class: Unit class: 0=human 1=sentry 2=android 3=master 4=patrol 5=combat droid (selects held-object sprites at $B04C)
B $B609,1 +$01 active_ammo: Ammo of the object in use (copy of the slot ammo); $FF = unlimited
B $B60A,1 +$02 value: Kill value: added to the killer team score and the killer's morale; value/4 to every other unit's morale (+ enemies of the victim, - its friends)
B $B60B,1 +$03 size: Bulk: two friendly units may swap squares only if their sizes sum to < 21
B $B60C,1 +$04 remains: Object id left on the map when killed (155 dead body, 156-160 droid wrecks); 0 = nothing
B $B60D,1 +$05 move_class: Movement class: column of map-cell AP costs (0=legs 1=tracks 2=hover)
B $B60E,1 +$06 ap_max: Action points max
B $B60F,1 +$07 ap: Action points current
B $B610,1 +$08 con_max: Constitution max
B $B611,1 +$09 con: Constitution current (0 = dead)
B $B612,1 +$0A wound_level: WOUNDED! when constitution < this
B $B613,1 +$0B morale_max: Morale max ($FF for droids)
B $B614,1 +$0C morale: Morale current
B $B615,1 +$0D armour: Armour: subtracted from every hit
B $B616,1 +$0E body: Body type: damage-table column (0=flesh 1=metal)
B $B617,1 +$0F unarmed_row: Damage-table row used when fighting unarmed (11 for humans)
B $B618,1 +$10 skill: Weapon skill
B $B619,1 +$11 strength: Strength: BURDENED when carried weight >= strength; cannot pick up if weight would reach 2*strength (enemy values $C9-$CD may also serve the AI)
B $B61A,1 +$12 team: Team: 0=Raiders 1=Operatives
B $B61B,1 +$13 active_object: Object in use (copy of one slot object), 0 = none
B $B61C,1 +$14 cell_under: Map element the unit is standing on (restored when it moves)
B $B61D,1 +$15 slot1: Slot 1 object
B $B61E,1 +$16 slot1_ammo: Slot 1 ammo
B $B61F,1 +$17 slot2: Slot 2 object
B $B620,1 +$18 slot2_ammo: Slot 2 ammo
B $B621,1 +$19 slot3: Slot 3 object
B $B622,1 +$1A slot3_ammo: Slot 3 ammo
B $B623,1 +$1B slot4: Slot 4 object
B $B624,1 +$1C slot4_ammo: Slot 4 ammo
B $B625,1 +$1D arrival_turn: Turn on which the unit is deployed; >=100 = reinforcement (arrives value-100 turns after all three DEFENCE LASERs are gone); $FF = removed by difficulty level
B $B626,1 +$1E deploy_y: Deployment area top (Y)
B $B627,1 +$1F deploy_x: Deployment area left (X)
B $B628,1 +$20 stamina_max: Stamina max
B $B629,1 +$21 stamina: Stamina current (< 32 halves AP at turn start)
B $B62A,1 +$22 ap_spent: AP spent this turn (doubled at the start of the next turn to drive stamina)
B $B62B,1 +$23 stamina_cost_div: Stamina lost at turn start = round(2*ap_spent / this)
B $B62C,1 +$24 stamina_rest_div: Stamina regained = round((2*ap_budget - 2*ap_spent) / this); $FF = none
B $B62D,1 +$25 deploy_h: Deployment area height (random 0..h-1 added to deploy_y)
B $B62E,1 +$26 deploy_w: Deployment area width (random 0..w-1 added to deploy_x)
B $B62F,1 +$27 flags: b0 droid, b1 cannot pick up/drop, b2 cannot change object, b3 objects are built in (not dropped on death), b4 switched off (DROID KEY), b6 cleared each turn, b7 on opportunity fire
b $B630 Unit 201: LEON TROTSKY (Raiders)
B $B630,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B636,2 AP max, AP: 19, 19
B $B638,3 constitution max, constitution, wound level: 32, 32, 10
B $B63B,2 morale max, morale: 230, 230
B $B63D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 2, 20, 0
B $B643,2 object in use, cell under unit: 0, 0
B $B645,8 slots 1-4 (object, ammo): 146, 6, 153, 0, 167, 0, 0, 0
B $B64D,3 arrival turn, deployment Y, X: 0, 25, 0
B $B650,5 stamina max, stamina, AP spent, stamina divisors: 180, 180, 0, 2, 1
B $B655,3 deployment height, width, flags: 11, 3, 0
b $B658 Unit 202: BILLY BRAGG (Raiders)
B $B658,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B65E,2 AP max, AP: 17, 17
B $B660,3 constitution max, constitution, wound level: 29, 29, 10
B $B663,2 morale max, morale: 220, 220
B $B665,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 1, 21, 0
B $B66B,2 object in use, cell under unit: 0, 0
B $B66D,8 slots 1-4 (object, ammo): 146, 6, 147, 10, 0, 0, 0, 0
B $B675,3 arrival turn, deployment Y, X: 0, 25, 0
B $B678,5 stamina max, stamina, AP spent, stamina divisors: 220, 220, 0, 2, 1
B $B67D,3 deployment height, width, flags: 11, 3, 0
b $B680 Unit 203: ELANE FREUYH (Raiders)
B $B680,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B686,2 AP max, AP: 18, 18
B $B688,3 constitution max, constitution, wound level: 26, 26, 9
B $B68B,2 morale max, morale: 250, 250
B $B68D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 4, 16, 0
B $B693,2 object in use, cell under unit: 0, 0
B $B695,8 slots 1-4 (object, ammo): 146, 6, 153, 0, 164, 0, 0, 0
B $B69D,3 arrival turn, deployment Y, X: 0, 25, 0
B $B6A0,5 stamina max, stamina, AP spent, stamina divisors: 175, 175, 0, 2, 1
B $B6A5,3 deployment height, width, flags: 11, 3, 0
b $B6A8 Unit 204: JIM DIGRIZ (Raiders)
B $B6A8,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B6AE,2 AP max, AP: 20, 20
B $B6B0,3 constitution max, constitution, wound level: 27, 27, 9
B $B6B3,2 morale max, morale: 200, 200
B $B6B5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 3, 21, 0
B $B6BB,2 object in use, cell under unit: 0, 0
B $B6BD,8 slots 1-4 (object, ammo): 146, 6, 153, 0, 0, 0, 0, 0
B $B6C5,3 arrival turn, deployment Y, X: 0, 40, 4
B $B6C8,5 stamina max, stamina, AP spent, stamina divisors: 190, 190, 0, 2, 1
B $B6CD,3 deployment height, width, flags: 5, 6, 0
b $B6D0 Unit 205: JILL (Raiders)
B $B6D0,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B6D6,2 AP max, AP: 21, 21
B $B6D8,3 constitution max, constitution, wound level: 26, 26, 9
B $B6DB,2 morale max, morale: 180, 180
B $B6DD,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 1, 17, 0
B $B6E3,2 object in use, cell under unit: 0, 0
B $B6E5,8 slots 1-4 (object, ammo): 146, 6, 167, 0, 0, 0, 0, 0
B $B6ED,3 arrival turn, deployment Y, X: 0, 40, 4
B $B6F0,5 stamina max, stamina, AP spent, stamina divisors: 170, 170, 0, 2, 1
B $B6F5,3 deployment height, width, flags: 5, 6, 0
b $B6F8 Unit 206: KURT LEVINE (Raiders)
B $B6F8,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B6FE,2 AP max, AP: 18, 18
B $B700,3 constitution max, constitution, wound level: 33, 33, 11
B $B703,2 morale max, morale: 250, 250
B $B705,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 5, 22, 0
B $B70B,2 object in use, cell under unit: 0, 0
B $B70D,8 slots 1-4 (object, ammo): 154, 18, 153, 0, 0, 0, 0, 0
B $B715,3 arrival turn, deployment Y, X: 0, 40, 4
B $B718,5 stamina max, stamina, AP spent, stamina divisors: 240, 240, 0, 2, 1
B $B71D,3 deployment height, width, flags: 5, 6, 0
b $B720 Unit 207: JOEY (Raiders)
B $B720,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B726,2 AP max, AP: 17, 17
B $B728,3 constitution max, constitution, wound level: 25, 25, 8
B $B72B,2 morale max, morale: 240, 240
B $B72D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 1, 20, 0
B $B733,2 object in use, cell under unit: 0, 0
B $B735,8 slots 1-4 (object, ammo): 146, 6, 167, 0, 167, 0, 0, 0
B $B73D,3 arrival turn, deployment Y, X: 0, 40, 4
B $B740,5 stamina max, stamina, AP spent, stamina divisors: 200, 200, 0, 2, 1
B $B745,3 deployment height, width, flags: 5, 6, 0
b $B748 Unit 208: COMBAT DROID (Raiders)
B $B748,1 +$00 class = 5
B $B749,1 +$01 active_ammo = 4
B $B74A,1 +$02 value = 8
B $B74B,1 +$03 size = 17
B $B74C,1 +$04 remains = 160
B $B74D,1 +$05 move_class = 1
B $B74E,1 +$06 ap_max = 20
B $B74F,1 +$07 ap = 20
B $B750,1 +$08 con_max = 50
B $B751,1 +$09 con = 50
B $B752,1 +$0A wound_level = 10
B $B753,1 +$0B morale_max = 255
B $B754,1 +$0C morale = 255
B $B755,1 +$0D armour = 12
B $B756,1 +$0E body = 1
B $B757,1 +$0F unarmed_row = 11
B $B758,1 +$10 skill = 0
B $B759,1 +$11 strength = 110
B $B75A,1 +$12 team = 0
B $B75B,1 +$13 active_object = 152
B $B75C,1 +$14 cell_under = 0
B $B75D,1 +$15 slot1 = 152
B $B75E,1 +$16 slot1_ammo = 4
B $B75F,1 +$17 slot2 = 0
B $B760,1 +$18 slot2_ammo = 0
B $B761,1 +$19 slot3 = 0
B $B762,1 +$1A slot3_ammo = 0
B $B763,1 +$1B slot4 = 0
B $B764,1 +$1C slot4_ammo = 0
B $B765,1 +$1D arrival_turn = 0
B $B766,1 +$1E deploy_y = 25
B $B767,1 +$1F deploy_x = 0
B $B768,1 +$20 stamina_max = 190
B $B769,1 +$21 stamina = 190
B $B76A,1 +$22 ap_spent = 0
B $B76B,1 +$23 stamina_cost_div = 4
B $B76C,1 +$24 stamina_rest_div = 255
B $B76D,1 +$25 deploy_h = 11
B $B76E,1 +$26 deploy_w = 3
B $B76F,1 +$27 flags = 15
b $B770 Unit 209: COMBAT DROID (Raiders)
B $B770,6 class, active ammo, kill value, size, remains, move class: 5, 4, 8, 17, 160, 1
B $B776,2 AP max, AP: 20, 20
B $B778,3 constitution max, constitution, wound level: 50, 50, 10
B $B77B,2 morale max, morale: 255, 255
B $B77D,6 armour, body type, unarmed row, weapon skill, strength, team: 12, 1, 11, 0, 110, 0
B $B783,2 object in use, cell under unit: 152, 0
B $B785,8 slots 1-4 (object, ammo): 152, 4, 0, 0, 0, 0, 0, 0
B $B78D,3 arrival turn, deployment Y, X: 0, 40, 4
B $B790,5 stamina max, stamina, AP spent, stamina divisors: 190, 190, 0, 4, 255
B $B795,3 deployment height, width, flags: 5, 6, 15
b $B798 Unit 210: TOPPER HENLEY (Raiders)
B $B798,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B79E,2 AP max, AP: 20, 20
B $B7A0,3 constitution max, constitution, wound level: 30, 30, 10
B $B7A3,2 morale max, morale: 220, 220
B $B7A5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 4, 23, 0
B $B7AB,2 object in use, cell under unit: 0, 0
B $B7AD,8 slots 1-4 (object, ammo): 154, 18, 153, 0, 172, 0, 0, 0
B $B7B5,3 arrival turn, deployment Y, X: 102, 4, 0
B $B7B8,5 stamina max, stamina, AP spent, stamina divisors: 240, 240, 0, 2, 1
B $B7BD,3 deployment height, width, flags: 9, 4, 0
b $B7C0 Unit 211: OBIWAN KENOBI (Raiders)
B $B7C0,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B7C6,2 AP max, AP: 16, 16
B $B7C8,3 constitution max, constitution, wound level: 34, 34, 11
B $B7CB,2 morale max, morale: 170, 170
B $B7CD,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 1, 24, 0
B $B7D3,2 object in use, cell under unit: 0, 0
B $B7D5,8 slots 1-4 (object, ammo): 146, 6, 147, 10, 167, 0, 0, 0
B $B7DD,3 arrival turn, deployment Y, X: 102, 4, 0
B $B7E0,5 stamina max, stamina, AP spent, stamina divisors: 185, 185, 0, 2, 1
B $B7E5,3 deployment height, width, flags: 9, 4, 0
b $B7E8 Unit 212: JASPER PRUNE (Raiders)
B $B7E8,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B7EE,2 AP max, AP: 19, 19
B $B7F0,3 constitution max, constitution, wound level: 27, 27, 9
B $B7F3,2 morale max, morale: 230, 230
B $B7F5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 2, 17, 0
B $B7FB,2 object in use, cell under unit: 0, 0
B $B7FD,8 slots 1-4 (object, ammo): 146, 6, 164, 0, 0, 0, 0, 0
B $B805,3 arrival turn, deployment Y, X: 0, 4, 0
B $B808,5 stamina max, stamina, AP spent, stamina divisors: 170, 170, 0, 2, 1
B $B80D,3 deployment height, width, flags: 9, 4, 0
b $B810 Unit 213: NELSON SMITH (Raiders)
B $B810,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B816,2 AP max, AP: 21, 21
B $B818,3 constitution max, constitution, wound level: 24, 24, 8
B $B81B,2 morale max, morale: 200, 200
B $B81D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 0, 16, 0
B $B823,2 object in use, cell under unit: 0, 0
B $B825,8 slots 1-4 (object, ammo): 146, 6, 167, 0, 0, 0, 0, 0
B $B82D,3 arrival turn, deployment Y, X: 0, 4, 0
B $B830,5 stamina max, stamina, AP spent, stamina divisors: 190, 190, 0, 2, 1
B $B835,3 deployment height, width, flags: 9, 4, 0
b $B838 Unit 214: COMBAT DROID (Raiders)
B $B838,6 class, active ammo, kill value, size, remains, move class: 5, 4, 8, 17, 160, 1
B $B83E,2 AP max, AP: 20, 20
B $B840,3 constitution max, constitution, wound level: 50, 50, 10
B $B843,2 morale max, morale: 255, 255
B $B845,6 armour, body type, unarmed row, weapon skill, strength, team: 12, 1, 11, 0, 110, 0
B $B84B,2 object in use, cell under unit: 152, 0
B $B84D,8 slots 1-4 (object, ammo): 152, 4, 0, 0, 0, 0, 0, 0
B $B855,3 arrival turn, deployment Y, X: 0, 4, 0
B $B858,5 stamina max, stamina, AP spent, stamina divisors: 190, 190, 0, 4, 255
B $B85D,3 deployment height, width, flags: 9, 4, 15
b $B860 Unit 215: ZEERA CAMAY (Raiders)
B $B860,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B866,2 AP max, AP: 19, 19
B $B868,3 constitution max, constitution, wound level: 28, 28, 10
B $B86B,2 morale max, morale: 250, 250
B $B86D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 7, 19, 0
B $B873,2 object in use, cell under unit: 0, 0
B $B875,8 slots 1-4 (object, ammo): 154, 18, 172, 0, 153, 0, 0, 0
B $B87D,3 arrival turn, deployment Y, X: 104, 38, 51
B $B880,5 stamina max, stamina, AP spent, stamina divisors: 200, 200, 0, 2, 1
B $B885,3 deployment height, width, flags: 5, 9, 0
b $B888 Unit 216: SLARTY BARTFAST (Raiders)
B $B888,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B88E,2 AP max, AP: 17, 17
B $B890,3 constitution max, constitution, wound level: 29, 29, 10
B $B893,2 morale max, morale: 175, 175
B $B895,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 0, 21, 0
B $B89B,2 object in use, cell under unit: 0, 0
B $B89D,8 slots 1-4 (object, ammo): 146, 6, 167, 0, 167, 0, 0, 0
B $B8A5,3 arrival turn, deployment Y, X: 0, 38, 51
B $B8A8,5 stamina max, stamina, AP spent, stamina divisors: 165, 165, 0, 2, 1
B $B8AD,3 deployment height, width, flags: 5, 9, 0
b $B8B0 Unit 217: DON CALONI (Raiders)
B $B8B0,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B8B6,2 AP max, AP: 23, 23
B $B8B8,3 constitution max, constitution, wound level: 27, 27, 9
B $B8BB,2 morale max, morale: 230, 230
B $B8BD,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 1, 20, 0
B $B8C3,2 object in use, cell under unit: 0, 0
B $B8C5,8 slots 1-4 (object, ammo): 146, 6, 153, 0, 167, 0, 0, 0
B $B8CD,3 arrival turn, deployment Y, X: 0, 38, 51
B $B8D0,5 stamina max, stamina, AP spent, stamina divisors: 195, 195, 0, 2, 1
B $B8D5,3 deployment height, width, flags: 5, 9, 0
b $B8D8 Unit 218: RITA RUMPOLE (Raiders)
B $B8D8,6 class, active ammo, kill value, size, remains, move class: 0, 0, 12, 8, 155, 0
B $B8DE,2 AP max, AP: 24, 24
B $B8E0,3 constitution max, constitution, wound level: 26, 26, 8
B $B8E3,2 morale max, morale: 205, 205
B $B8E5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 0, 11, 2, 18, 0
B $B8EB,2 object in use, cell under unit: 0, 0
B $B8ED,8 slots 1-4 (object, ammo): 146, 6, 153, 0, 167, 0, 0, 0
B $B8F5,3 arrival turn, deployment Y, X: 0, 38, 51
B $B8F8,5 stamina max, stamina, AP spent, stamina divisors: 195, 195, 0, 2, 1
B $B8FD,3 deployment height, width, flags: 5, 9, 0
b $B900 Unit 219: COMBAT DROID (Raiders)
B $B900,6 class, active ammo, kill value, size, remains, move class: 5, 4, 8, 17, 160, 1
B $B906,2 AP max, AP: 20, 20
B $B908,3 constitution max, constitution, wound level: 50, 50, 10
B $B90B,2 morale max, morale: 255, 255
B $B90D,6 armour, body type, unarmed row, weapon skill, strength, team: 12, 1, 11, 0, 110, 0
B $B913,2 object in use, cell under unit: 152, 0
B $B915,8 slots 1-4 (object, ammo): 152, 4, 0, 0, 0, 0, 0, 0
B $B91D,3 arrival turn, deployment Y, X: 0, 38, 51
B $B920,5 stamina max, stamina, AP spent, stamina divisors: 190, 190, 0, 4, 255
B $B925,3 deployment height, width, flags: 5, 9, 15
b $B928 Unit 220: SENTRY DROID (Operatives)
B $B928,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $B92E,2 AP max, AP: 12, 12
B $B930,3 constitution max, constitution, wound level: 50, 50, 8
B $B933,2 morale max, morale: 255, 255
B $B935,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 201, 1
B $B93B,2 object in use, cell under unit: 148, 0
B $B93D,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $B945,3 arrival turn, deployment Y, X: 0, 5, 16
B $B948,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $B94D,3 deployment height, width, flags: 1, 13, 15
b $B950 Unit 221: SENTRY DROID (Operatives)
B $B950,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $B956,2 AP max, AP: 12, 12
B $B958,3 constitution max, constitution, wound level: 50, 50, 8
B $B95B,2 morale max, morale: 255, 255
B $B95D,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 201, 1
B $B963,2 object in use, cell under unit: 148, 0
B $B965,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $B96D,3 arrival turn, deployment Y, X: 0, 13, 11
B $B970,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $B975,3 deployment height, width, flags: 11, 18, 15
b $B978 Unit 222: SENTRY DROID (Operatives)
B $B978,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $B97E,2 AP max, AP: 12, 12
B $B980,3 constitution max, constitution, wound level: 50, 50, 8
B $B983,2 morale max, morale: 255, 255
B $B985,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 201, 1
B $B98B,2 object in use, cell under unit: 148, 0
B $B98D,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $B995,3 arrival turn, deployment Y, X: 0, 30, 19
B $B998,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $B99D,3 deployment height, width, flags: 2, 18, 15
b $B9A0 Unit 223: SENTRY DROID (Operatives)
B $B9A0,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $B9A6,2 AP max, AP: 12, 12
B $B9A8,3 constitution max, constitution, wound level: 50, 50, 8
B $B9AB,2 morale max, morale: 255, 255
B $B9AD,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 203, 1
B $B9B3,2 object in use, cell under unit: 148, 0
B $B9B5,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $B9BD,3 arrival turn, deployment Y, X: 0, 30, 28
B $B9C0,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $B9C5,3 deployment height, width, flags: 16, 19, 15
b $B9C8 Unit 224: SENTRY DROID (Operatives)
B $B9C8,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $B9CE,2 AP max, AP: 12, 12
B $B9D0,3 constitution max, constitution, wound level: 50, 50, 8
B $B9D3,2 morale max, morale: 255, 255
B $B9D5,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 202, 1
B $B9DB,2 object in use, cell under unit: 148, 0
B $B9DD,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $B9E5,3 arrival turn, deployment Y, X: 0, 13, 45
B $B9E8,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $B9ED,3 deployment height, width, flags: 14, 32, 15
b $B9F0 Unit 225: SENTRY DROID (Operatives)
B $B9F0,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $B9F6,2 AP max, AP: 12, 12
B $B9F8,3 constitution max, constitution, wound level: 50, 50, 8
B $B9FB,2 morale max, morale: 255, 255
B $B9FD,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 202, 1
B $BA03,2 object in use, cell under unit: 148, 0
B $BA05,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $BA0D,3 arrival turn, deployment Y, X: 0, 3, 61
B $BA10,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $BA15,3 deployment height, width, flags: 43, 17, 15
b $BA18 Unit 226: SENTRY DROID (Operatives)
B $BA18,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $BA1E,2 AP max, AP: 12, 12
B $BA20,3 constitution max, constitution, wound level: 50, 50, 8
B $BA23,2 morale max, morale: 255, 255
B $BA25,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 204, 1
B $BA2B,2 object in use, cell under unit: 148, 0
B $BA2D,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $BA35,3 arrival turn, deployment Y, X: 0, 13, 11
B $BA38,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $BA3D,3 deployment height, width, flags: 11, 18, 15
b $BA40 Unit 227: SENTRY DROID (Operatives)
B $BA40,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $BA46,2 AP max, AP: 12, 12
B $BA48,3 constitution max, constitution, wound level: 50, 50, 8
B $BA4B,2 morale max, morale: 255, 255
B $BA4D,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 204, 1
B $BA53,2 object in use, cell under unit: 148, 0
B $BA55,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $BA5D,3 arrival turn, deployment Y, X: 0, 3, 52
B $BA60,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $BA65,3 deployment height, width, flags: 1, 24, 15
b $BA68 Unit 228: SENTRY DROID (Operatives)
B $BA68,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $BA6E,2 AP max, AP: 12, 12
B $BA70,3 constitution max, constitution, wound level: 50, 50, 8
B $BA73,2 morale max, morale: 255, 255
B $BA75,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 205, 1
B $BA7B,2 object in use, cell under unit: 148, 0
B $BA7D,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $BA85,3 arrival turn, deployment Y, X: 0, 8, 34
B $BA88,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $BA8D,3 deployment height, width, flags: 8, 10, 15
b $BA90 Unit 229: ANDROID (Operatives)
B $BA90,6 class, active ammo, kill value, size, remains, move class: 1, 255, 8, 15, 156, 1
B $BA96,2 AP max, AP: 12, 12
B $BA98,3 constitution max, constitution, wound level: 50, 50, 8
B $BA9B,2 morale max, morale: 255, 255
B $BA9D,6 armour, body type, unarmed row, weapon skill, strength, team: 4, 1, 0, 0, 205, 1
B $BAA3,2 object in use, cell under unit: 148, 0
B $BAA5,8 slots 1-4 (object, ammo): 148, 255, 0, 0, 0, 0, 0, 0
B $BAAD,3 arrival turn, deployment Y, X: 0, 21, 29
B $BAB0,5 stamina max, stamina, AP spent, stamina divisors: 200, 197, 0, 4, 255
B $BAB5,3 deployment height, width, flags: 5, 12, 15
b $BAB8 Unit 230: ANDROID (Operatives)
B $BAB8,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BABE,2 AP max, AP: 18, 18
B $BAC0,3 constitution max, constitution, wound level: 36, 36, 10
B $BAC3,2 morale max, morale: 250, 250
B $BAC5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 201, 1
B $BACB,2 object in use, cell under unit: 147, 0
B $BACD,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BAD5,3 arrival turn, deployment Y, X: 0, 13, 11
B $BAD8,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BADD,3 deployment height, width, flags: 11, 18, 15
b $BAE0 Unit 231: ANDROID (Operatives)
B $BAE0,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BAE6,2 AP max, AP: 18, 18
B $BAE8,3 constitution max, constitution, wound level: 36, 36, 10
B $BAEB,2 morale max, morale: 250, 250
B $BAED,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 201, 1
B $BAF3,2 object in use, cell under unit: 147, 0
B $BAF5,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BAFD,3 arrival turn, deployment Y, X: 0, 11, 16
B $BB00,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BB05,3 deployment height, width, flags: 1, 13, 15
b $BB08 Unit 232: ANDROID (Operatives)
B $BB08,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BB0E,2 AP max, AP: 18, 18
B $BB10,3 constitution max, constitution, wound level: 36, 36, 10
B $BB13,2 morale max, morale: 250, 250
B $BB15,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 201, 1
B $BB1B,2 object in use, cell under unit: 147, 0
B $BB1D,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BB25,3 arrival turn, deployment Y, X: 0, 34, 23
B $BB28,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BB2D,3 deployment height, width, flags: 1, 5, 15
b $BB30 Unit 233: ANDROID (Operatives)
B $BB30,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BB36,2 AP max, AP: 18, 18
B $BB38,3 constitution max, constitution, wound level: 36, 36, 10
B $BB3B,2 morale max, morale: 250, 250
B $BB3D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 201, 1
B $BB43,2 object in use, cell under unit: 147, 0
B $BB45,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BB4D,3 arrival turn, deployment Y, X: 0, 30, 19
B $BB50,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BB55,3 deployment height, width, flags: 2, 18, 15
b $BB58 Unit 234: ANDROID (Operatives)
B $BB58,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BB5E,2 AP max, AP: 18, 18
B $BB60,3 constitution max, constitution, wound level: 36, 36, 10
B $BB63,2 morale max, morale: 250, 250
B $BB65,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 203, 1
B $BB6B,2 object in use, cell under unit: 147, 0
B $BB6D,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BB75,3 arrival turn, deployment Y, X: 0, 30, 28
B $BB78,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BB7D,3 deployment height, width, flags: 16, 19, 15
b $BB80 Unit 235: ANDROID (Operatives)
B $BB80,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BB86,2 AP max, AP: 18, 18
B $BB88,3 constitution max, constitution, wound level: 36, 36, 10
B $BB8B,2 morale max, morale: 250, 250
B $BB8D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 202, 1
B $BB93,2 object in use, cell under unit: 147, 0
B $BB95,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BB9D,3 arrival turn, deployment Y, X: 0, 13, 45
B $BBA0,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BBA5,3 deployment height, width, flags: 14, 32, 15
b $BBA8 Unit 236: ANDROID (Operatives)
B $BBA8,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BBAE,2 AP max, AP: 18, 18
B $BBB0,3 constitution max, constitution, wound level: 36, 36, 10
B $BBB3,2 morale max, morale: 250, 250
B $BBB5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 202, 1
B $BBBB,2 object in use, cell under unit: 147, 0
B $BBBD,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BBC5,3 arrival turn, deployment Y, X: 0, 13, 45
B $BBC8,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BBCD,3 deployment height, width, flags: 14, 32, 15
b $BBD0 Unit 237: ANDROID (Operatives)
B $BBD0,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BBD6,2 AP max, AP: 18, 18
B $BBD8,3 constitution max, constitution, wound level: 36, 36, 10
B $BBDB,2 morale max, morale: 250, 250
B $BBDD,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 204, 1
B $BBE3,2 object in use, cell under unit: 147, 0
B $BBE5,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BBED,3 arrival turn, deployment Y, X: 0, 13, 11
B $BBF0,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BBF5,3 deployment height, width, flags: 11, 18, 15
b $BBF8 Unit 238: ANDROID (Operatives)
B $BBF8,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BBFE,2 AP max, AP: 18, 18
B $BC00,3 constitution max, constitution, wound level: 36, 36, 10
B $BC03,2 morale max, morale: 250, 250
B $BC05,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 204, 1
B $BC0B,2 object in use, cell under unit: 147, 0
B $BC0D,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BC15,3 arrival turn, deployment Y, X: 0, 13, 45
B $BC18,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BC1D,3 deployment height, width, flags: 1, 31, 15
b $BC20 Unit 239: ANDROID (Operatives)
B $BC20,6 class, active ammo, kill value, size, remains, move class: 2, 255, 12, 5, 157, 1
B $BC26,2 AP max, AP: 18, 18
B $BC28,3 constitution max, constitution, wound level: 36, 36, 10
B $BC2B,2 morale max, morale: 250, 250
B $BC2D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 3, 205, 1
B $BC33,2 object in use, cell under unit: 147, 0
B $BC35,8 slots 1-4 (object, ammo): 147, 255, 0, 0, 0, 0, 0, 0
B $BC3D,3 arrival turn, deployment Y, X: 0, 8, 34
B $BC40,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BC45,3 deployment height, width, flags: 8, 10, 15
b $BC48 Unit 240: ANDROID (Operatives)
B $BC48,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BC4E,2 AP max, AP: 24, 24
B $BC50,3 constitution max, constitution, wound level: 8, 8, 2
B $BC53,2 morale max, morale: 255, 255
B $BC55,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 201, 1
B $BC5B,2 object in use, cell under unit: 151, 0
B $BC5D,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BC65,3 arrival turn, deployment Y, X: 0, 13, 11
B $BC68,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BC6D,3 deployment height, width, flags: 11, 18, 15
b $BC70 Unit 241: PATROL DROID (Operatives)
B $BC70,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BC76,2 AP max, AP: 24, 24
B $BC78,3 constitution max, constitution, wound level: 8, 8, 2
B $BC7B,2 morale max, morale: 255, 255
B $BC7D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 204, 1
B $BC83,2 object in use, cell under unit: 151, 0
B $BC85,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BC8D,3 arrival turn, deployment Y, X: 0, 30, 19
B $BC90,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BC95,3 deployment height, width, flags: 2, 18, 15
b $BC98 Unit 242: PATROL DROID (Operatives)
B $BC98,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BC9E,2 AP max, AP: 24, 24
B $BCA0,3 constitution max, constitution, wound level: 8, 8, 2
B $BCA3,2 morale max, morale: 255, 255
B $BCA5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 204, 1
B $BCAB,2 object in use, cell under unit: 151, 0
B $BCAD,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BCB5,3 arrival turn, deployment Y, X: 0, 7, 26
B $BCB8,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BCBD,3 deployment height, width, flags: 3, 5, 15
b $BCC0 Unit 243: PATROL DROID (Operatives)
B $BCC0,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BCC6,2 AP max, AP: 24, 24
B $BCC8,3 constitution max, constitution, wound level: 8, 8, 2
B $BCCB,2 morale max, morale: 255, 255
B $BCCD,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 203, 1
B $BCD3,2 object in use, cell under unit: 151, 0
B $BCD5,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BCDD,3 arrival turn, deployment Y, X: 0, 30, 28
B $BCE0,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BCE5,3 deployment height, width, flags: 16, 19, 15
b $BCE8 Unit 244: PATROL DROID (Operatives)
B $BCE8,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BCEE,2 AP max, AP: 24, 24
B $BCF0,3 constitution max, constitution, wound level: 8, 8, 2
B $BCF3,2 morale max, morale: 255, 255
B $BCF5,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 202, 1
B $BCFB,2 object in use, cell under unit: 151, 0
B $BCFD,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BD05,3 arrival turn, deployment Y, X: 0, 13, 45
B $BD08,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BD0D,3 deployment height, width, flags: 14, 32, 15
b $BD10 Unit 245: PATROL DROID (Operatives)
B $BD10,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BD16,2 AP max, AP: 24, 24
B $BD18,3 constitution max, constitution, wound level: 8, 8, 2
B $BD1B,2 morale max, morale: 255, 255
B $BD1D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 204, 1
B $BD23,2 object in use, cell under unit: 151, 0
B $BD25,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BD2D,3 arrival turn, deployment Y, X: 0, 3, 61
B $BD30,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BD35,3 deployment height, width, flags: 43, 17, 15
b $BD38 Unit 246: PATROL DROID (Operatives)
B $BD38,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BD3E,2 AP max, AP: 24, 24
B $BD40,3 constitution max, constitution, wound level: 8, 8, 2
B $BD43,2 morale max, morale: 255, 255
B $BD45,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 204, 1
B $BD4B,2 object in use, cell under unit: 151, 0
B $BD4D,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BD55,3 arrival turn, deployment Y, X: 0, 13, 11
B $BD58,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BD5D,3 deployment height, width, flags: 11, 18, 15
b $BD60 Unit 247: PATROL DROID (Operatives)
B $BD60,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BD66,2 AP max, AP: 24, 24
B $BD68,3 constitution max, constitution, wound level: 8, 8, 2
B $BD6B,2 morale max, morale: 255, 255
B $BD6D,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 204, 1
B $BD73,2 object in use, cell under unit: 151, 0
B $BD75,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BD7D,3 arrival turn, deployment Y, X: 0, 3, 52
B $BD80,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BD85,3 deployment height, width, flags: 1, 24, 15
b $BD88 Unit 248: PATROL DROID (Operatives)
B $BD88,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BD8E,2 AP max, AP: 24, 24
B $BD90,3 constitution max, constitution, wound level: 8, 8, 2
B $BD93,2 morale max, morale: 255, 255
B $BD95,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 204, 1
B $BD9B,2 object in use, cell under unit: 151, 0
B $BD9D,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BDA5,3 arrival turn, deployment Y, X: 0, 31, 45
B $BDA8,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BDAD,3 deployment height, width, flags: 1, 31, 15
b $BDB0 Unit 249: PATROL DROID (Operatives)
B $BDB0,6 class, active ammo, kill value, size, remains, move class: 4, 255, 8, 3, 159, 2
B $BDB6,2 AP max, AP: 24, 24
B $BDB8,3 constitution max, constitution, wound level: 8, 8, 2
B $BDBB,2 morale max, morale: 255, 255
B $BDBD,6 armour, body type, unarmed row, weapon skill, strength, team: 0, 1, 0, 0, 204, 1
B $BDC3,2 object in use, cell under unit: 151, 0
B $BDC5,8 slots 1-4 (object, ammo): 151, 255, 0, 0, 0, 0, 0, 0
B $BDCD,3 arrival turn, deployment Y, X: 0, 13, 45
B $BDD0,5 stamina max, stamina, AP spent, stamina divisors: 220, 206, 0, 4, 255
B $BDD5,3 deployment height, width, flags: 1, 31, 15
b $BDD8 Unit 250: MASTER DROID (Operatives)
B $BDD8,6 class, active ammo, kill value, size, remains, move class: 3, 255, 24, 5, 158, 1
B $BDDE,2 AP max, AP: 10, 10
B $BDE0,3 constitution max, constitution, wound level: 120, 120, 40
B $BDE3,2 morale max, morale: 250, 250
B $BDE5,6 armour, body type, unarmed row, weapon skill, strength, team: 8, 1, 0, 0, 201, 1
B $BDEB,2 object in use, cell under unit: 149, 0
B $BDED,8 slots 1-4 (object, ammo): 149, 255, 0, 0, 0, 0, 0, 0
B $BDF5,3 arrival turn, deployment Y, X: 0, 13, 11
B $BDF8,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BDFD,3 deployment height, width, flags: 11, 18, 15
b $BE00 Unit 251: MASTER DROID (Operatives)
B $BE00,6 class, active ammo, kill value, size, remains, move class: 3, 255, 24, 5, 158, 1
B $BE06,2 AP max, AP: 10, 10
B $BE08,3 constitution max, constitution, wound level: 120, 120, 40
B $BE0B,2 morale max, morale: 250, 250
B $BE0D,6 armour, body type, unarmed row, weapon skill, strength, team: 8, 1, 0, 0, 202, 1
B $BE13,2 object in use, cell under unit: 149, 0
B $BE15,8 slots 1-4 (object, ammo): 149, 255, 0, 0, 0, 0, 0, 0
B $BE1D,3 arrival turn, deployment Y, X: 0, 13, 45
B $BE20,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BE25,3 deployment height, width, flags: 14, 32, 15
b $BE28 Unit 252: MASTER DROID (Operatives)
B $BE28,6 class, active ammo, kill value, size, remains, move class: 3, 255, 24, 5, 158, 1
B $BE2E,2 AP max, AP: 10, 10
B $BE30,3 constitution max, constitution, wound level: 120, 120, 40
B $BE33,2 morale max, morale: 250, 250
B $BE35,6 armour, body type, unarmed row, weapon skill, strength, team: 8, 1, 0, 0, 204, 1
B $BE3B,2 object in use, cell under unit: 149, 0
B $BE3D,8 slots 1-4 (object, ammo): 149, 255, 0, 0, 0, 0, 0, 0
B $BE45,3 arrival turn, deployment Y, X: 0, 13, 45
B $BE48,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BE4D,3 deployment height, width, flags: 1, 31, 15
b $BE50 Unit 253: MASTER DROID (Operatives)
B $BE50,6 class, active ammo, kill value, size, remains, move class: 3, 255, 24, 5, 158, 1
B $BE56,2 AP max, AP: 10, 10
B $BE58,3 constitution max, constitution, wound level: 120, 120, 40
B $BE5B,2 morale max, morale: 250, 250
B $BE5D,6 armour, body type, unarmed row, weapon skill, strength, team: 8, 1, 0, 0, 205, 1
B $BE63,2 object in use, cell under unit: 149, 0
B $BE65,8 slots 1-4 (object, ammo): 149, 255, 0, 0, 0, 0, 0, 0
B $BE6D,3 arrival turn, deployment Y, X: 0, 8, 34
B $BE70,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BE75,3 deployment height, width, flags: 8, 10, 15
b $BE78 Unit 254: MASTER DROID (Operatives)
B $BE78,6 class, active ammo, kill value, size, remains, move class: 3, 255, 24, 5, 158, 1
B $BE7E,2 AP max, AP: 10, 10
B $BE80,3 constitution max, constitution, wound level: 120, 120, 40
B $BE83,2 morale max, morale: 250, 250
B $BE85,6 armour, body type, unarmed row, weapon skill, strength, team: 8, 1, 0, 0, 205, 1
B $BE8B,2 object in use, cell under unit: 149, 0
B $BE8D,8 slots 1-4 (object, ammo): 149, 255, 0, 0, 0, 0, 0, 0
B $BE95,3 arrival turn, deployment Y, X: 0, 8, 34
B $BE98,5 stamina max, stamina, AP spent, stamina divisors: 250, 250, 0, 4, 1
B $BE9D,3 deployment height, width, flags: 8, 10, 15
b $BEA0 Unit record 255 (unused)
D $BEA0 Would be unit 255; the bytes are left-over code and no unit with this id exists.
B $BEA0,40,8

# ---- held-object sprite table
b $B04C UnitHeldObjectSprites
@ $B04C label=UnitHeldObjectSprites
D $B04C Tile addresses for a unit's map sprite: 32 words per unit class (+$00), indexed by (object in use - 145), 0 = empty hands. Classes 0-3 only (human, sentry, android, master droid); droids cannot change object.
W $B04C,64,16 Class 0 (human)
W $B08C,64,16 Class 1 (sentry droid)
W $B0CC,64,16 Class 2 (android)
W $B10C,64,16 Class 3 (master droid)

# ---- damage table
b $B14C WeaponTypeVsUnitTypeMaxDamageTable
D $B14C Maximum damage per hit, 8 bytes per row (3 used): column 0 vs flesh (unit +$0E = 0), 1 vs metal (unit +$0E = 1), 2 vs scenery (cell +3 = 2). A hit does rand(0..max)+rand(0..max) before armour and protection. Rows 2-10 are shots (object +$0C), rows 0-1 melee (object +$0B), row 11 unarmed (unit +$0F); rows 12-13 are never used.
B $B14C,8 Row 0 melee with a firearm: flesh 5, metal 4, scenery 0
B $B154,8 Row 1 LIGHT SABRE melee: flesh 20, metal 14, scenery 20
B $B15C,8 Row 2 LASER GUN shot: flesh 22, metal 17, scenery 12
B $B164,8 Row 3 LASER PISTOL and PISTOL shot: flesh 16, metal 14, scenery 10
B $B16C,8 Row 4 LASER HEAD shot: flesh 26, metal 20, scenery 14
B $B174,8 Row 5 unused: flesh 18, metal 18, scenery 12
B $B17C,8 Row 6 AUTO-RIFLE shot: flesh 24, metal 24, scenery 14
B $B184,8 Row 7 ZEEKER shot: flesh 8, metal 7, scenery 6
B $B18C,8 Row 8 BLAST TORCH shot: flesh 60, metal 70, scenery 90
B $B194,8 Row 9 unused (light sabre cannot shoot): flesh 0, metal 0, scenery 0
B $B19C,8 Row 10 PHOTON shot: flesh 26, metal 22, scenery 16
B $B1A4,8 Row 11 unarmed: flesh 6, metal 2, scenery 0
B $B1AC,8 Row 12 unreferenced: flesh 30, metal 18, scenery 16
B $B1B4,8 Row 13 unreferenced: flesh 10, metal 7, scenery 5

b $B1BC Unused
B $B1BC,100,8
b $B220 OpportunityFireBuffers
D $B220 Two 500-byte buffers at $B220+500*n; only the one at $B414 is ever selected (see #R$617C and #R$A0AC). Filled with $FF at the start of each Raiders turn.
B $B220,1000,10

# ---- object records
b $F1FE Object 146: LASER GUN
D $F1FE Object records: 16 bytes each for object ids 146-175 (weapons, ammunition, bodies and wrecks, items).
B $F1FE,1 +$00 flags: b0 usable in combat, b1 ranged weapon (can fire / be loaded)
B $F1FF,1 +$01 ammo: Weapons: damage falls by 1 per (8*this) bullet AP ($FF = never). Ammo packs/clips: rounds supplied
B $F200,1 +$02 range: Bullet range in map squares (x16 pixels, 2 AP per orthogonal pixel, 3 per diagonal); $FF = unlimited
B $F201,1 +$03 to_hit: Base % chance to hit (melee: plus skill)
B $F202,1 +$04 to_hit_per_skill: Ranged % chance to hit added per point of weapon skill
B $F203,1 +$05 ammo_type: Object id of the ammunition that loads it
B $F204,1 +$06 aimed_factor: Aimed shot AP cost = int(ap_max*8/this)
B $F205,1 +$07 snap_factor: Snap shot AP cost = int(ap_max*8/this)
B $F206,1 +$08 weight: Weight (counts toward BURDENED / too heavy)
B $F207,1 +$09 bulk: Floor space: a square holds < 10 objects with total bulk < 21
B $F208,1 +$0A priority: Display priority: the object with the highest value is drawn on top of a pile
B $F209,1 +$0B melee_row: Damage-table row when used in melee (0 = clubbing, 1 = light sabre)
B $F20A,1 +$0C shot_row: Damage-table row for a shot from this weapon
B $F20B,1 +$0D melee_power: Melee AP cost = ap_max*8/this
B $F20C,1 +$0E unused_0e: Unused (0)
B $F20D,1 +$0F unused_0f: Unused (0)
b $F20E Object 147: LASER PISTOL
B $F20E,16,8 flags=3 ammo=255 range=255 to_hit=16 to_hit_per_skill=2 ammo_type=168 aimed_factor=16 snap_factor=32 weight=2 bulk=1 priority=1 shot_row=3 melee_power=40
b $F21E Object 148: LASER HEAD
B $F21E,16,8 flags=3 ammo=255 range=255 to_hit=35 ammo_type=167 aimed_factor=8 snap_factor=16 weight=24 bulk=5 priority=3 shot_row=4 melee_power=16
b $F22E Object 149: PISTOL
B $F22E,16,8 flags=3 ammo=255 range=255 to_hit=55 ammo_type=169 aimed_factor=20 snap_factor=40 weight=30 bulk=2 priority=1 shot_row=3 melee_power=40
b $F23E Object 150: AUTO-RIFLE
B $F23E,16,8 flags=3 ammo=6 range=255 to_hit=27 to_hit_per_skill=3 ammo_type=170 aimed_factor=10 snap_factor=16 weight=4 bulk=2 priority=1 shot_row=6 melee_power=40
b $F24E Object 151: ZEEKER
B $F24E,16,8 flags=3 ammo=255 range=255 to_hit=40 ammo_type=168 aimed_factor=16 snap_factor=32 weight=6 bulk=1 shot_row=7 melee_power=20
b $F25E Object 152: BLAST TORCH
B $F25E,16,8 flags=3 ammo=255 range=5 to_hit=85 aimed_factor=11 snap_factor=16 weight=52 bulk=6 priority=2 shot_row=8 melee_power=24
b $F26E Object 153: LIGHT SABRE
B $F26E,16,8 flags=1 to_hit=20 to_hit_per_skill=7 weight=3 bulk=1 melee_row=1 shot_row=9 melee_power=40
b $F27E Object 154: PHOTON
B $F27E,16,8 flags=3 ammo=255 range=255 to_hit=4 to_hit_per_skill=2 ammo_type=172 aimed_factor=32 snap_factor=64 weight=10 bulk=8 priority=2 shot_row=10 melee_power=40
b $F28E Object 155: DEAD BODY
B $F28E,16,8 weight=35 bulk=10 priority=4
b $F29E Object 156: SENTRY DROID
B $F29E,16,8 weight=80 bulk=10 priority=5
b $F2AE Object 157: ANDROID
B $F2AE,16,8 weight=71 bulk=15 priority=4
b $F2BE Object 158: MASTER DROID
B $F2BE,16,8 weight=210 bulk=18 priority=7
b $F2CE Object 159: PATROL DROID
B $F2CE,16,8 weight=10 bulk=4 priority=2
b $F2DE Object 160: COMBAT DROID
B $F2DE,16,8 weight=110 bulk=14 priority=6
b $F2EE Object 161: COFFEE TOKEN
B $F2EE,16,8 all zero
b $F2FE Object 162: CRATES
B $F2FE,16,8 weight=50 bulk=20 priority=6
b $F30E Object 163: DROID PROBE
B $F30E,16,8 weight=1
b $F31E Object 164: MEDI-PROBE
B $F31E,16,8 weight=1
b $F32E Object 165: DROID KEY
B $F32E,16,8 weight=1
b $F33E Object 166: LAWN MOWER
B $F33E,16,8 weight=2 bulk=2 priority=1
b $F34E Object 167: LASER PACK-1
B $F34E,16,8 ammo=6 weight=1
b $F35E Object 168: LASER PACK-2
B $F35E,16,8 ammo=10 weight=1
b $F36E Object 169: PISTOL CLIP
B $F36E,16,8 ammo=8
b $F37E Object 170: RIFLE CLIP
B $F37E,16,8 ammo=14
b $F38E Object 171: KEY
B $F38E,16,8 all zero
b $F39E Object 172: LASER PACK-3
B $F39E,16,8 ammo=18 weight=2 bulk=1
b $F3AE Object 173: COFFEE
B $F3AE,16,8 all zero
b $F3BE Object 174: DEAD BODY
B $F3BE,16,8 weight=35 bulk=10 priority=4
b $F3CE Object 175: (unused)
B $F3CE,16,8 all zero
b $F3DE Unused
B $F3DE,10

# ---- map cell records
b $F3E8 MapCellStats
D $F3E8 Map-cell records: 10 bytes each for scenery element ids 0-145. Ids 146+ are objects and units with records elsewhere; the floor-object table follows at #R$F99C.
D $F3E8 +0..+2 AP to enter for move class 0/1/2 ($FF impassable), +3 damage-table column (always 2), +4 toughness ($FF indestructible), +5 value, +6 see-through, +7 protection, +8 key object, +9 element it becomes when operated.
B $F3E8,10 0 (floor): AP 2/2/2 tough 0 val 0 see 1 prot 0
B $F3F2,10 1 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F3FC,10 2 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F406,10 3 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F410,10 4 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F41A,10 5 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F424,10 6 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F42E,10 7 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F438,10 8 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F442,10 9 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F44C,10 10 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F456,10 11 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F460,10 12 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F46A,10 13 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F474,10 14 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F47E,10 15 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F488,10 16 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F492,10 17 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F49C,10 18 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4A6,10 19 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4B0,10 20 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4BA,10 21 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4C4,10 22 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4CE,10 23 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4D8,10 24 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4E2,10 25 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4EC,10 26 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F4F6,10 27 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F500,10 28 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F50A,10 29 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F514,10 30 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F51E,10 31 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F528,10 32 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F532,10 33 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F53C,10 34 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F546,10 35 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F550,10 36 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F55A,10 37 WALL: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F564,10 38 DROID BAY: AP 255/2/2 tough 255 val 0 see 1 prot 200
B $F56E,10 39 DROID BAY: AP 255/2/2 tough 255 val 0 see 1 prot 200
B $F578,10 40 DROID MEND: AP 255/2/2 tough 255 val 0 see 1 prot 50
B $F582,10 41 PILLAR: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F58C,10 42 DEFENCE LASER: AP 255/255/255 tough 7 val 8 see 0 prot 0
B $F596,10 43 SUIT RACK: AP 255/255/255 tough 18 val 0 see 0 prot 0
B $F5A0,10 44 GAS CANNIS-TERS: AP 255/255/255 tough 10 val 0 see 0 prot 0
B $F5AA,10 45 FUEL DRUMS: AP 255/255/255 tough 8 val 0 see 0 prot 0
B $F5B4,10 46 MOON ROVER: AP 255/255/255 tough 20 val 0 see 0 prot 0
B $F5BE,10 47 MOON ROVER: AP 255/255/255 tough 20 val 0 see 0 prot 0
B $F5C8,10 48 MOON ROVER: AP 255/255/255 tough 20 val 0 see 0 prot 0
B $F5D2,10 49 MOON ROVER: AP 255/255/255 tough 20 val 0 see 0 prot 0
B $F5DC,10 50 LOO: AP 2/255/2 tough 20 val 0 see 1 prot 0
B $F5E6,10 51 SPARE ENGINE: AP 255/255/255 tough 28 val 0 see 0 prot 0
B $F5F0,10 52 WALL CONTROLS: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F5FA,10 53 WALL CONTROLS: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F604,10 54 WALL CONTROLS: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F60E,10 55 WALL CONTROLS: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F618,10 56 SMALL CRATER: AP 4/255/2 tough 255 val 0 see 1 prot 2
B $F622,10 57 LARGE CRATER: AP 4/255/2 tough 255 val 0 see 1 prot 2
B $F62C,10 58 LARGE CRATER: AP 4/255/2 tough 255 val 0 see 1 prot 2
B $F636,10 59 LARGE CRATER: AP 4/255/2 tough 255 val 0 see 1 prot 2
B $F640,10 60 LARGE CRATER: AP 4/255/2 tough 255 val 0 see 1 prot 2
B $F64A,10 61 AIRLOCK DOOR: AP 255/255/255 tough 30 val 0 see 0 prot 0
B $F654,10 62 AIRLOCK DOOR: AP 255/255/255 tough 40 val 0 see 0 prot 0
B $F65E,10 63 SPARE TYRES: AP 255/255/255 tough 8 val 0 see 0 prot 0
B $F668,10 64 SLIDING DOOR: AP 4/4/4 tough 20 val 0 see 0 prot 0
B $F672,10 65 SLIDING DOOR: AP 4/4/4 tough 20 val 0 see 0 prot 0
B $F67C,10 66 SECURITY DOOR: AP 255/255/255 tough 40 val 0 see 0 prot 0 key 171 -> 141
B $F686,10 67 SECURITY DOOR: AP 255/255/255 tough 40 val 0 see 0 prot 0 key 171 -> 140
B $F690,10 68 DESK: AP 4/255/2 tough 10 val 0 see 1 prot 4
B $F69A,10 69 DESK: AP 4/255/2 tough 8 val 0 see 1 prot 4
B $F6A4,10 70 CHAIR: AP 3/255/2 tough 10 val 0 see 1 prot 0
B $F6AE,10 71 CHAIR: AP 3/255/2 tough 10 val 0 see 1 prot 0
B $F6B8,10 72 CHAIR: AP 3/255/2 tough 10 val 0 see 1 prot 0
B $F6C2,10 73 CHAIR: AP 3/255/2 tough 10 val 0 see 1 prot 0
B $F6CC,10 74 WORK BENCH: AP 4/255/2 tough 15 val 0 see 1 prot 2
B $F6D6,10 75 ANALYSER: AP 255/255/255 tough 6 val 0 see 0 prot 0
B $F6E0,10 76 CHAIRS: AP 4/255/2 tough 0 val 0 see 1 prot 0
B $F6EA,10 77 COFFEE MACHINE: AP 255/255/255 tough 20 val 0 see 0 prot 0
B $F6F4,10 78 WINDOW: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F6FE,10 79 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F708,10 80 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F712,10 81 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F71C,10 82 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F726,10 83 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F730,10 84 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F73A,10 85 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F744,10 86 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F74E,10 87 WATER TANK: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F758,10 88 WATER PUMP: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F762,10 89 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F76C,10 90 CONVEYOR BELT: AP 3/255/2 tough 0 val 0 see 1 prot 0
B $F776,10 91 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F780,10 92 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F78A,10 93 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F794,10 94 CONVEYOR BELT: AP 3/255/2 tough 0 val 0 see 1 prot 0
B $F79E,10 95 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F7A8,10 96 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F7B2,10 97 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F7BC,10 98 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F7C6,10 99 EXTRACT MACHINE: AP 255/255/255 tough 20 val 0 see 0 prot 0
B $F7D0,10 100 PROCESS REDUCER: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F7DA,10 101 PILE OF RUBBLE: AP 4/255/2 tough 0 val 0 see 1 prot 4
B $F7E4,10 102 ALGAE TANK: AP 255/255/255 tough 10 val 0 see 0 prot 0
B $F7EE,10 103 ALGAE TANK: AP 255/255/255 tough 10 val 0 see 0 prot 0
B $F7F8,10 104 ALGAE TANK: AP 255/255/255 tough 10 val 0 see 0 prot 0
B $F802,10 105 CONTROL SYSTEM: AP 255/255/255 tough 12 val 0 see 0 prot 0
B $F80C,10 106 CONTROL SYSTEM: AP 255/255/255 tough 12 val 0 see 0 prot 0
B $F816,10 107 CONTROL SYSTEM: AP 255/255/255 tough 12 val 0 see 0 prot 0
B $F820,10 108 CONTROL SYSTEM: AP 255/255/255 tough 12 val 0 see 0 prot 0
B $F82A,10 109 VID-SCREEN: AP 255/255/255 tough 8 val 0 see 0 prot 0
B $F834,10 110 CONTROL SYSTEM: AP 255/255/255 tough 8 val 0 see 0 prot 0
B $F83E,10 111 CONTROL SYSTEM: AP 255/255/255 tough 8 val 0 see 0 prot 0
B $F848,10 112 CONTROL SYSTEM: AP 255/255/255 tough 8 val 0 see 0 prot 0
B $F852,10 113 CONTROL SYSTEM: AP 255/255/255 tough 8 val 0 see 0 prot 0
B $F85C,10 114 ISAAC COMP: AP 255/255/255 tough 12 val 50 see 0 prot 0
B $F866,10 115 BUSH: AP 5/255/2 tough 8 val 0 see 0 prot 2
B $F870,10 116 TREE: AP 2/2/2 tough 20 val 0 see 0 prot 0
B $F87A,10 117 TREE: AP 2/2/2 tough 20 val 0 see 0 prot 0
B $F884,10 118 TREE: AP 2/2/2 tough 20 val 0 see 0 prot 0
B $F88E,10 119 TREE: AP 2/2/2 tough 20 val 0 see 0 prot 0
B $F898,10 120 FOUNTAIN: AP 255/255/255 tough 24 val 0 see 1 prot 0
B $F8A2,10 121 FLOWER: AP 2/2/2 tough 0 val 0 see 1 prot 0
B $F8AC,10 122 FLOWER: AP 2/2/2 tough 0 val 0 see 1 prot 0
B $F8B6,10 123 FLOWER: AP 2/2/2 tough 0 val 0 see 1 prot 0
B $F8C0,10 124 GRASS: AP 2/3/2 tough 0 val 0 see 1 prot 0
B $F8CA,10 125 REACTOR: AP 255/255/255 tough 10 val 50 see 0 prot 0
B $F8D4,10 126 ACCESS WAY: AP 255/255/255 tough 20 val 0 see 0 prot 0
B $F8DE,10 127 GENERA-TOR: AP 255/255/255 tough 17 val 0 see 0 prot 0
B $F8E8,10 128 GENERA-TOR: AP 255/255/255 tough 17 val 0 see 0 prot 0
B $F8F2,10 129 BED: AP 4/255/2 tough 10 val 0 see 1 prot 0
B $F8FC,10 130 BED: AP 4/255/2 tough 10 val 0 see 1 prot 0
B $F906,10 131 SHOWER: AP 2/255/2 tough 10 val 0 see 0 prot 2
B $F910,10 132 BATH: AP 3/255/2 tough 19 val 0 see 1 prot 0
B $F91A,10 133 TABLE: AP 6/255/2 tough 14 val 0 see 1 prot 1
B $F924,10 134 LOCKERS: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F92E,10 135 LOCKERS: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F938,10 136 FOOD MACHINE: AP 255/255/255 tough 23 val 0 see 0 prot 0
B $F942,10 137 MEDI-BE: AP 4/255/2 tough 15 val 0 see 1 prot 0
B $F94C,10 138 LIFE MONITORS: AP 255/255/255 tough 255 val 0 see 0 prot 0
B $F956,10 139 CUPBOARD: AP 5/255/2 tough 10 val 0 see 0 prot 0
B $F960,10 140 OPEN DOOR: AP 2/2/2 tough 40 val 0 see 0 prot 0 key 171 -> 67
B $F96A,10 141 OPEN DOOR: AP 2/2/2 tough 40 val 0 see 0 prot 0 key 171 -> 66
B $F974,10 142 : AP 0/0/0 tough 0 val 0 see 0 prot 0
B $F97E,10 143 : AP 0/0/0 tough 0 val 0 see 0 prot 0
B $F988,10 144 : AP 0/0/0 tough 0 val 0 see 0 prot 0
B $F992,10 145 : AP 255/0/0 tough 0 val 0 see 0 prot 0

# ---- floor objects
b $F99C FloorObjects
@ $F99C label=FloorObjects
D $F99C Objects lying on the map: 200 entries of 5 bytes - object id (0 = free), Y, X, scenery element underneath, ammo. The map square holds the pile's top object (highest object +$0A).
B $F99C,5 COFFEE TOKEN at Y=16 X=18
B $F9A1,5 COFFEE TOKEN at Y=35 X=10
B $F9A6,5 COFFEE TOKEN at Y=37 X=40
B $F9AB,5 COFFEE TOKEN at Y=34 X=55
B $F9B0,5 LAWN MOWER at Y=24 X=73
B $F9B5,5 MEDI-PROBE at Y=6 X=73
B $F9BA,5 COFFEE TOKEN at Y=17 X=52
B $F9BF,965,5 Free entries
b $FD84 Unused

# ---- map and graphics
b $C350 GameCharacterMap
D $C350 The map: 80 x 50 element ids, row-major (address = $C350 + 80*Y + X). 0 = floor, 1-145 scenery (#R$F3E8), 146-199 objects (#R$F1FE, details in #R$F99C), 200-254 units (#R$B608).
B $C350,80,8 Row Y=0
B $C3A0,80,8 Row Y=1
B $C3F0,80,8 Row Y=2
B $C440,80,8 Row Y=3
B $C490,80,8 Row Y=4
B $C4E0,80,8 Row Y=5
B $C530,80,8 Row Y=6
B $C580,80,8 Row Y=7
B $C5D0,80,8 Row Y=8
B $C620,80,8 Row Y=9
B $C670,80,8 Row Y=10
B $C6C0,80,8 Row Y=11
B $C710,80,8 Row Y=12
B $C760,80,8 Row Y=13
B $C7B0,80,8 Row Y=14
B $C800,80,8 Row Y=15
B $C850,80,8 Row Y=16
B $C8A0,80,8 Row Y=17
B $C8F0,80,8 Row Y=18
B $C940,80,8 Row Y=19
B $C990,80,8 Row Y=20
B $C9E0,80,8 Row Y=21
B $CA30,80,8 Row Y=22
B $CA80,80,8 Row Y=23
B $CAD0,80,8 Row Y=24
B $CB20,80,8 Row Y=25
B $CB70,80,8 Row Y=26
B $CBC0,80,8 Row Y=27
B $CC10,80,8 Row Y=28
B $CC60,80,8 Row Y=29
B $CCB0,80,8 Row Y=30
B $CD00,80,8 Row Y=31
B $CD50,80,8 Row Y=32
B $CDA0,80,8 Row Y=33
B $CDF0,80,8 Row Y=34
B $CE40,80,8 Row Y=35
B $CE90,80,8 Row Y=36
B $CEE0,80,8 Row Y=37
B $CF30,80,8 Row Y=38
B $CF80,80,8 Row Y=39
B $CFD0,80,8 Row Y=40
B $D020,80,8 Row Y=41
B $D070,80,8 Row Y=42
B $D0C0,80,8 Row Y=43
B $D110,80,8 Row Y=44
B $D160,80,8 Row Y=45
B $D1B0,80,8 Row Y=46
B $D200,80,8 Row Y=47
B $D250,80,8 Row Y=48
B $D2A0,80,8 Row Y=49
b $D2F0 MapElementGraphicsTable
@ $D2F0 label=MapElementGraphics
D $D2F0 Normal view: 3 bytes per element id - tile address (a 32-byte 16x16 tile at #R$D8EF onwards), attribute. Unit entries are rewritten by #R$904B to show the object held. #R$779A points at this table or at #R$D5F0.
B $D2F0,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(element000)) 0 
B $D2F3,3 #HTML(#UDGARRAY2,69,4($D90F-$D927-8)(element001)) 1 WALL
B $D2F6,3 #HTML(#UDGARRAY2,69,4($D92F-$D947-8)(element002)) 2 WALL
B $D2F9,3 #HTML(#UDGARRAY2,69,4($D94F-$D967-8)(element003)) 3 WALL
B $D2FC,3 #HTML(#UDGARRAY2,69,4($D96F-$D987-8)(element004)) 4 WALL
B $D2FF,3 #HTML(#UDGARRAY2,69,4($D98F-$D9A7-8)(element005)) 5 WALL
B $D302,3 #HTML(#UDGARRAY2,69,4($D9AF-$D9C7-8)(element006)) 6 WALL
B $D305,3 #HTML(#UDGARRAY2,69,4($D9CF-$D9E7-8)(element007)) 7 WALL
B $D308,3 #HTML(#UDGARRAY2,69,4($D9EF-$DA07-8)(element008)) 8 WALL
B $D30B,3 #HTML(#UDGARRAY2,69,4($DA0F-$DA27-8)(element009)) 9 WALL
B $D30E,3 #HTML(#UDGARRAY2,69,4($DA2F-$DA47-8)(element010)) 10 WALL
B $D311,3 #HTML(#UDGARRAY2,69,4($DA4F-$DA67-8)(element011)) 11 WALL
B $D314,3 #HTML(#UDGARRAY2,69,4($DA6F-$DA87-8)(element012)) 12 WALL
B $D317,3 #HTML(#UDGARRAY2,69,4($DA8F-$DAA7-8)(element013)) 13 WALL
B $D31A,3 #HTML(#UDGARRAY2,69,4($DAAF-$DAC7-8)(element014)) 14 WALL
B $D31D,3 #HTML(#UDGARRAY2,69,4($DACF-$DAE7-8)(element015)) 15 WALL
B $D320,3 #HTML(#UDGARRAY2,69,4($DAEF-$DB07-8)(element016)) 16 WALL
B $D323,3 #HTML(#UDGARRAY2,69,4($DB0F-$DB27-8)(element017)) 17 WALL
B $D326,3 #HTML(#UDGARRAY2,69,4($DB2F-$DB47-8)(element018)) 18 WALL
B $D329,3 #HTML(#UDGARRAY2,69,4($DB4F-$DB67-8)(element019)) 19 WALL
B $D32C,3 #HTML(#UDGARRAY2,69,4($DB6F-$DB87-8)(element020)) 20 WALL
B $D32F,3 #HTML(#UDGARRAY2,69,4($DB8F-$DBA7-8)(element021)) 21 WALL
B $D332,3 #HTML(#UDGARRAY2,69,4($DBAF-$DBC7-8)(element022)) 22 WALL
B $D335,3 #HTML(#UDGARRAY2,69,4($DBCF-$DBE7-8)(element023)) 23 WALL
B $D338,3 #HTML(#UDGARRAY2,69,4($DBEF-$DC07-8)(element024)) 24 WALL
B $D33B,3 #HTML(#UDGARRAY2,69,4($DC0F-$DC27-8)(element025)) 25 WALL
B $D33E,3 #HTML(#UDGARRAY2,69,4($DC2F-$DC47-8)(element026)) 26 WALL
B $D341,3 #HTML(#UDGARRAY2,69,4($DC4F-$DC67-8)(element027)) 27 WALL
B $D344,3 #HTML(#UDGARRAY2,69,4($DC6F-$DC87-8)(element028)) 28 WALL
B $D347,3 #HTML(#UDGARRAY2,69,4($DC8F-$DCA7-8)(element029)) 29 WALL
B $D34A,3 #HTML(#UDGARRAY2,69,4($DCAF-$DCC7-8)(element030)) 30 WALL
B $D34D,3 #HTML(#UDGARRAY2,69,4($DCCF-$DCE7-8)(element031)) 31 WALL
B $D350,3 #HTML(#UDGARRAY2,69,4($DCEF-$DD07-8)(element032)) 32 WALL
B $D353,3 #HTML(#UDGARRAY2,69,4($DD0F-$DD27-8)(element033)) 33 WALL
B $D356,3 #HTML(#UDGARRAY2,69,4($DD2F-$DD47-8)(element034)) 34 WALL
B $D359,3 #HTML(#UDGARRAY2,69,4($DD4F-$DD67-8)(element035)) 35 WALL
B $D35C,3 #HTML(#UDGARRAY2,69,4($DD6F-$DD87-8)(element036)) 36 WALL
B $D35F,3 #HTML(#UDGARRAY2,69,4($DD8F-$DDA7-8)(element037)) 37 WALL
B $D362,3 #HTML(#UDGARRAY2,68,4($DDAF-$DDC7-8)(element038)) 38 DROID BAY
B $D365,3 #HTML(#UDGARRAY2,68,4($DDCF-$DDE7-8)(element039)) 39 DROID BAY
B $D368,3 #HTML(#UDGARRAY2,122,4($DDEF-$DE07-8)(element040)) 40 DROID MEND
B $D36B,3 #HTML(#UDGARRAY2,69,4($DE0F-$DE27-8)(element041)) 41 PILLAR
B $D36E,3 #HTML(#UDGARRAY2,86,4($DE2F-$DE47-8)(element042)) 42 DEFENCE LASER
B $D371,3 #HTML(#UDGARRAY2,71,4($DE4F-$DE67-8)(element043)) 43 SUIT RACK
B $D374,3 #HTML(#UDGARRAY2,70,4($DE6F-$DE87-8)(element044)) 44 GAS CANNIS-TERS
B $D377,3 #HTML(#UDGARRAY2,67,4($DE8F-$DEA7-8)(element045)) 45 FUEL DRUMS
B $D37A,3 #HTML(#UDGARRAY2,6,4($DEAF-$DEC7-8)(element046)) 46 MOON ROVER
B $D37D,3 #HTML(#UDGARRAY2,6,4($DECF-$DEE7-8)(element047)) 47 MOON ROVER
B $D380,3 #HTML(#UDGARRAY2,6,4($DEEF-$DF07-8)(element048)) 48 MOON ROVER
B $D383,3 #HTML(#UDGARRAY2,6,4($DF0F-$DF27-8)(element049)) 49 MOON ROVER
B $D386,3 #HTML(#UDGARRAY2,69,4($DF2F-$DF47-8)(element050)) 50 LOO
B $D389,3 #HTML(#UDGARRAY2,70,4($DF4F-$DF67-8)(element051)) 51 SPARE ENGINE
B $D38C,3 #HTML(#UDGARRAY2,69,4($DF6F-$DF87-8)(element052)) 52 WALL CONTROLS
B $D38F,3 #HTML(#UDGARRAY2,69,4($DF8F-$DFA7-8)(element053)) 53 WALL CONTROLS
B $D392,3 #HTML(#UDGARRAY2,69,4($DFAF-$DFC7-8)(element054)) 54 WALL CONTROLS
B $D395,3 #HTML(#UDGARRAY2,69,4($DFCF-$DFE7-8)(element055)) 55 WALL CONTROLS
B $D398,3 #HTML(#UDGARRAY2,7,4($DFEF-$E007-8)(element056)) 56 SMALL CRATER
B $D39B,3 #HTML(#UDGARRAY2,7,4($E00F-$E027-8)(element057)) 57 LARGE CRATER
B $D39E,3 #HTML(#UDGARRAY2,7,4($E02F-$E047-8)(element058)) 58 LARGE CRATER
B $D3A1,3 #HTML(#UDGARRAY2,7,4($E04F-$E067-8)(element059)) 59 LARGE CRATER
B $D3A4,3 #HTML(#UDGARRAY2,7,4($E06F-$E087-8)(element060)) 60 LARGE CRATER
B $D3A7,3 #HTML(#UDGARRAY2,7,4($E08F-$E0A7-8)(element061)) 61 AIRLOCK DOOR
B $D3AA,3 #HTML(#UDGARRAY2,7,4($E0AF-$E0C7-8)(element062)) 62 AIRLOCK DOOR
B $D3AD,3 #HTML(#UDGARRAY2,70,4($E0CF-$E0E7-8)(element063)) 63 SPARE TYRES
B $D3B0,3 #HTML(#UDGARRAY2,7,4($E0EF-$E107-8)(element064)) 64 SLIDING DOOR
B $D3B3,3 #HTML(#UDGARRAY2,7,4($E10F-$E127-8)(element065)) 65 SLIDING DOOR
B $D3B6,3 #HTML(#UDGARRAY2,70,4($E12F-$E147-8)(element066)) 66 SECURITY DOOR
B $D3B9,3 #HTML(#UDGARRAY2,70,4($E14F-$E167-8)(element067)) 67 SECURITY DOOR
B $D3BC,3 #HTML(#UDGARRAY2,67,4($E16F-$E187-8)(element068)) 68 DESK
B $D3BF,3 #HTML(#UDGARRAY2,67,4($E18F-$E1A7-8)(element069)) 69 DESK
B $D3C2,3 #HTML(#UDGARRAY2,67,4($E1AF-$E1C7-8)(element070)) 70 CHAIR
B $D3C5,3 #HTML(#UDGARRAY2,67,4($E1CF-$E1E7-8)(element071)) 71 CHAIR
B $D3C8,3 #HTML(#UDGARRAY2,67,4($E1EF-$E207-8)(element072)) 72 CHAIR
B $D3CB,3 #HTML(#UDGARRAY2,67,4($E20F-$E227-8)(element073)) 73 CHAIR
B $D3CE,3 #HTML(#UDGARRAY2,69,4($E22F-$E247-8)(element074)) 74 WORK BENCH
B $D3D1,3 #HTML(#UDGARRAY2,70,4($E24F-$E267-8)(element075)) 75 ANALYSER
B $D3D4,3 #HTML(#UDGARRAY2,68,4($E26F-$E287-8)(element076)) 76 CHAIRS
B $D3D7,3 #HTML(#UDGARRAY2,83,4($E28F-$E2A7-8)(element077)) 77 COFFEE MACHINE
B $D3DA,3 #HTML(#UDGARRAY2,71,4($E2AF-$E2C7-8)(element078)) 78 WINDOW
B $D3DD,3 #HTML(#UDGARRAY2,77,4($E2CF-$E2E7-8)(element079)) 79 WATER TANK
B $D3E0,3 #HTML(#UDGARRAY2,77,4($E2EF-$E307-8)(element080)) 80 WATER TANK
B $D3E3,3 #HTML(#UDGARRAY2,77,4($E30F-$E327-8)(element081)) 81 WATER TANK
B $D3E6,3 #HTML(#UDGARRAY2,77,4($E32F-$E347-8)(element082)) 82 WATER TANK
B $D3E9,3 #HTML(#UDGARRAY2,77,4($E34F-$E367-8)(element083)) 83 WATER TANK
B $D3EC,3 #HTML(#UDGARRAY2,77,4($E36F-$E387-8)(element084)) 84 WATER TANK
B $D3EF,3 #HTML(#UDGARRAY2,77,4($E38F-$E3A7-8)(element085)) 85 WATER TANK
B $D3F2,3 #HTML(#UDGARRAY2,77,4($E3AF-$E3C7-8)(element086)) 86 WATER TANK
B $D3F5,3 #HTML(#UDGARRAY2,77,4($E3CF-$E3E7-8)(element087)) 87 WATER TANK
B $D3F8,3 #HTML(#UDGARRAY2,69,4($E3EF-$E407-8)(element088)) 88 WATER PUMP
B $D3FB,3 #HTML(#UDGARRAY2,69,4($E40F-$E427-8)(element089)) 89 PROCESS REDUCER
B $D3FE,3 #HTML(#UDGARRAY2,70,4($E42F-$E447-8)(element090)) 90 CONVEYOR BELT
B $D401,3 #HTML(#UDGARRAY2,69,4($E44F-$E467-8)(element091)) 91 PROCESS REDUCER
B $D404,3 #HTML(#UDGARRAY2,69,4($E46F-$E487-8)(element092)) 92 PROCESS REDUCER
B $D407,3 #HTML(#UDGARRAY2,69,4($E48F-$E4A7-8)(element093)) 93 PROCESS REDUCER
B $D40A,3 #HTML(#UDGARRAY2,70,4($E4AF-$E4C7-8)(element094)) 94 CONVEYOR BELT
B $D40D,3 #HTML(#UDGARRAY2,69,4($E4CF-$E4E7-8)(element095)) 95 PROCESS REDUCER
B $D410,3 #HTML(#UDGARRAY2,69,4($E4EF-$E507-8)(element096)) 96 PROCESS REDUCER
B $D413,3 #HTML(#UDGARRAY2,69,4($E50F-$E527-8)(element097)) 97 PROCESS REDUCER
B $D416,3 #HTML(#UDGARRAY2,69,4($E52F-$E547-8)(element098)) 98 PROCESS REDUCER
B $D419,3 #HTML(#UDGARRAY2,70,4($E54F-$E567-8)(element099)) 99 EXTRACT MACHINE
B $D41C,3 #HTML(#UDGARRAY2,69,4($E56F-$E587-8)(element100)) 100 PROCESS REDUCER
B $D41F,3 #HTML(#UDGARRAY2,66,4($E58F-$E5A7-8)(element101)) 101 PILE OF RUBBLE
B $D422,3 #HTML(#UDGARRAY2,68,4($E5AF-$E5C7-8)(element102)) 102 ALGAE TANK
B $D425,3 #HTML(#UDGARRAY2,68,4($E5CF-$E5E7-8)(element103)) 103 ALGAE TANK
B $D428,3 #HTML(#UDGARRAY2,68,4($E5EF-$E607-8)(element104)) 104 ALGAE TANK
B $D42B,3 #HTML(#UDGARRAY2,70,4($E60F-$E627-8)(element105)) 105 CONTROL SYSTEM
B $D42E,3 #HTML(#UDGARRAY2,70,4($E62F-$E647-8)(element106)) 106 CONTROL SYSTEM
B $D431,3 #HTML(#UDGARRAY2,70,4($E64F-$E667-8)(element107)) 107 CONTROL SYSTEM
B $D434,3 #HTML(#UDGARRAY2,70,4($E66F-$E687-8)(element108)) 108 CONTROL SYSTEM
B $D437,3 #HTML(#UDGARRAY2,70,4($E68F-$E6A7-8)(element109)) 109 VID-SCREEN
B $D43A,3 #HTML(#UDGARRAY2,70,4($E6AF-$E6C7-8)(element110)) 110 CONTROL SYSTEM
B $D43D,3 #HTML(#UDGARRAY2,70,4($E6CF-$E6E7-8)(element111)) 111 CONTROL SYSTEM
B $D440,3 #HTML(#UDGARRAY2,70,4($E6EF-$E707-8)(element112)) 112 CONTROL SYSTEM
B $D443,3 #HTML(#UDGARRAY2,70,4($E70F-$E727-8)(element113)) 113 CONTROL SYSTEM
B $D446,3 #HTML(#UDGARRAY2,214,4($E72F-$E747-8)(element114)) 114 ISAAC COMP
B $D449,3 #HTML(#UDGARRAY2,68,4($E74F-$E767-8)(element115)) 115 BUSH
B $D44C,3 #HTML(#UDGARRAY2,68,4($E76F-$E787-8)(element116)) 116 TREE
B $D44F,3 #HTML(#UDGARRAY2,68,4($E78F-$E7A7-8)(element117)) 117 TREE
B $D452,3 #HTML(#UDGARRAY2,68,4($E7AF-$E7C7-8)(element118)) 118 TREE
B $D455,3 #HTML(#UDGARRAY2,68,4($E7CF-$E7E7-8)(element119)) 119 TREE
B $D458,3 #HTML(#UDGARRAY2,5,4($E7EF-$E807-8)(element120)) 120 FOUNTAIN
B $D45B,3 #HTML(#UDGARRAY2,70,4($E80F-$E827-8)(element121)) 121 FLOWER
B $D45E,3 #HTML(#UDGARRAY2,67,4($E82F-$E847-8)(element122)) 122 FLOWER
B $D461,3 #HTML(#UDGARRAY2,71,4($E84F-$E867-8)(element123)) 123 FLOWER
B $D464,3 #HTML(#UDGARRAY2,68,4($E86F-$E887-8)(element124)) 124 GRASS
B $D467,3 #HTML(#UDGARRAY2,214,4($E88F-$E8A7-8)(element125)) 125 REACTOR
B $D46A,3 #HTML(#UDGARRAY2,69,4($E8AF-$E8C7-8)(element126)) 126 ACCESS WAY
B $D46D,3 #HTML(#UDGARRAY2,69,4($E8CF-$E8E7-8)(element127)) 127 GENERA-TOR
B $D470,3 #HTML(#UDGARRAY2,69,4($E8EF-$E907-8)(element128)) 128 GENERA-TOR
B $D473,3 #HTML(#UDGARRAY2,6,4($E90F-$E927-8)(element129)) 129 BED
B $D476,3 #HTML(#UDGARRAY2,6,4($E92F-$E947-8)(element130)) 130 BED
B $D479,3 #HTML(#UDGARRAY2,5,4($E94F-$E967-8)(element131)) 131 SHOWER
B $D47C,3 #HTML(#UDGARRAY2,7,4($E96F-$E987-8)(element132)) 132 BATH
B $D47F,3 #HTML(#UDGARRAY2,7,4($E98F-$E9A7-8)(element133)) 133 TABLE
B $D482,3 #HTML(#UDGARRAY2,69,4($E9AF-$E9C7-8)(element134)) 134 LOCKERS
B $D485,3 #HTML(#UDGARRAY2,69,4($E9CF-$E9E7-8)(element135)) 135 LOCKERS
B $D488,3 #HTML(#UDGARRAY2,6,4($E9EF-$EA07-8)(element136)) 136 FOOD MACHINE
B $D48B,3 #HTML(#UDGARRAY2,68,4($EA0F-$EA27-8)(element137)) 137 MEDI-BE
B $D48E,3 #HTML(#UDGARRAY2,69,4($EA2F-$EA47-8)(element138)) 138 LIFE MONITORS
B $D491,3 #HTML(#UDGARRAY2,7,4($EA4F-$EA67-8)(element139)) 139 CUPBOARD
B $D494,3 #HTML(#UDGARRAY2,70,4($EA6F-$EA87-8)(element140)) 140 OPEN DOOR
B $D497,3 #HTML(#UDGARRAY2,70,4($EA8F-$EAA7-8)(element141)) 141 OPEN DOOR
B $D49A,3 #HTML(#UDGARRAY2,69,4($EAAF-$EAC7-8)(element142)) 142 
B $D49D,3 #HTML(#UDGARRAY2,66,4($EACF-$EAE7-8)(element143)) 143 
B $D4A0,3 #HTML(#UDGARRAY2,71,4($EAEF-$EB07-8)(element144)) 144 
B $D4A3,3 #HTML(#UDGARRAY2,70,4($EB0F-$EB27-8)(element145)) 145 
B $D4A6,3 #HTML(#UDGARRAY2,69,4($EAAF-$EAC7-8)(element146)) 146 LASER GUN
B $D4A9,3 #HTML(#UDGARRAY2,69,4($EBEF-$EC07-8)(element147)) 147 LASER PISTOL
B $D4AC,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(element148)) 148 LASER HEAD
B $D4AF,3 #HTML(#UDGARRAY2,7,4($ED4F-$ED67-8)(element149)) 149 PISTOL
B $D4B2,3 #HTML(#UDGARRAY2,7,4($ED6F-$ED87-8)(element150)) 150 AUTO-RIFLE
B $D4B5,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(element151)) 151 ZEEKER
B $D4B8,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(element152)) 152 BLAST TORCH
B $D4BB,3 #HTML(#UDGARRAY2,71,4($EAEF-$EB07-8)(element153)) 153 LIGHT SABRE
B $D4BE,3 #HTML(#UDGARRAY2,70,4($EDEF-$EE07-8)(element154)) 154 PHOTON
B $D4C1,3 #HTML(#UDGARRAY2,70,4($EB0F-$EB27-8)(element155)) 155 DEAD BODY
B $D4C4,3 #HTML(#UDGARRAY2,69,4($EE0F-$EE27-8)(element156)) 156 SENTRY DROID
B $D4C7,3 #HTML(#UDGARRAY2,69,4($EE2F-$EE47-8)(element157)) 157 ANDROID
B $D4CA,3 #HTML(#UDGARRAY2,69,4($EE4F-$EE67-8)(element158)) 158 MASTER DROID
B $D4CD,3 #HTML(#UDGARRAY2,69,4($EE6F-$EE87-8)(element159)) 159 PATROL DROID
B $D4D0,3 #HTML(#UDGARRAY2,69,4($EE8F-$EEA7-8)(element160)) 160 COMBAT DROID
B $D4D3,3 #HTML(#UDGARRAY2,67,4($EEAF-$EEC7-8)(element161)) 161 COFFEE TOKEN
B $D4D6,3 #HTML(#UDGARRAY2,6,4($EECF-$EEE7-8)(element162)) 162 CRATES
B $D4D9,3 #HTML(#UDGARRAY2,69,4($EEEF-$EF07-8)(element163)) 163 DROID PROBE
B $D4DC,3 #HTML(#UDGARRAY2,70,4($EF0F-$EF27-8)(element164)) 164 MEDI-PROBE
B $D4DF,3 #HTML(#UDGARRAY2,69,4($EF2F-$EF47-8)(element165)) 165 DROID KEY
B $D4E2,3 #HTML(#UDGARRAY2,7,4($F02F-$F047-8)(element166)) 166 LAWN MOWER
B $D4E5,3 #HTML(#UDGARRAY2,70,4($EF6F-$EF87-8)(element167)) 167 LASER PACK-1
B $D4E8,3 #HTML(#UDGARRAY2,70,4($EF8F-$EFA7-8)(element168)) 168 LASER PACK-2
B $D4EB,3 #HTML(#UDGARRAY2,7,4($EFCF-$EFE7-8)(element169)) 169 PISTOL CLIP
B $D4EE,3 #HTML(#UDGARRAY2,7,4($EFEF-$F007-8)(element170)) 170 RIFLE CLIP
B $D4F1,3 #HTML(#UDGARRAY2,66,4($EACF-$EAE7-8)(element171)) 171 KEY
B $D4F4,3 #HTML(#UDGARRAY2,70,4($EFAF-$EFC7-8)(element172)) 172 LASER PACK-3
B $D4F7,3 #HTML(#UDGARRAY2,7,4($F00F-$F027-8)(element173)) 173 COFFEE
B $D4FA,3 #HTML(#UDGARRAY2,68,4($EB0F-$EB27-8)(element174)) 174 DEAD BODY
B $D4FD,3 #HTML(#UDGARRAY2,6,4($EECF-$EEE7-8)(element175)) 175 
B $D500,3 #HTML(#UDGARRAY2,69,4($EEEF-$EF07-8)(element176)) 176 
B $D503,3 #HTML(#UDGARRAY2,70,4($EF0F-$EF27-8)(element177)) 177 
B $D506,3 #HTML(#UDGARRAY2,69,4($EF2F-$EF47-8)(element178)) 178 
B $D509,3 #HTML(#UDGARRAY2,7,4($EF4F-$EF67-8)(element179)) 179 
B $D50C,3 #HTML(#UDGARRAY2,70,4($EF6F-$EF87-8)(element180)) 180 
B $D50F,3 #HTML(#UDGARRAY2,70,4($EF8F-$EFA7-8)(element181)) 181 
B $D512,3 #HTML(#UDGARRAY2,70,4($EFAF-$EFC7-8)(element182)) 182 
B $D515,3 #HTML(#UDGARRAY2,7,4($EFCF-$EFE7-8)(element183)) 183 
B $D518,3 #HTML(#UDGARRAY2,7,4($EFEF-$F007-8)(element184)) 184 
B $D51B,3 #HTML(#UDGARRAY2,7,4($F00F-$F027-8)(element185)) 185 
B $D51E,3 #HTML(#UDGARRAY2,6,4($F02F-$F047-8)(element186)) 186 
B $D521,3 #HTML(#UDGARRAY2,69,4($F04F-$F067-8)(element187)) 187 
B $D524,3 #HTML(#UDGARRAY2,69,4($F06F-$F087-8)(element188)) 188 
B $D527,3 #HTML(#UDGARRAY2,69,4($F08F-$F0A7-8)(element189)) 189 
B $D52A,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element190)) 190 
B $D52D,3 #HTML(#UDGARRAY2,69,4($F0CF-$F0E7-8)(element191)) 191 
B $D530,3 #HTML(#UDGARRAY2,69,4($F0EF-$F107-8)(element192)) 192 
B $D533,3 #HTML(#UDGARRAY2,69,4($F10F-$F127-8)(element193)) 193 
B $D536,3 #HTML(#UDGARRAY2,7,4($F12F-$F147-8)(element194)) 194 
B $D539,3 #HTML(#UDGARRAY2,68,4($F14F-$F167-8)(element195)) 195 
B $D53C,3 #HTML(#UDGARRAY2,68,4($F16F-$F187-8)(element196)) 196 
B $D53F,3 #HTML(#UDGARRAY2,68,4($F18F-$F1A7-8)(element197)) 197 
B $D542,3 #HTML(#UDGARRAY2,68,4($F1AF-$F1C7-8)(element198)) 198 
B $D545,3 #HTML(#UDGARRAY2,68,4($F1CF-$F1E7-8)(element199)) 199 
B $D548,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element200)) 200 LEEDER KRENON
B $D54B,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element201)) 201 LEON TROTSKY
B $D54E,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element202)) 202 BILLY BRAGG
B $D551,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element203)) 203 ELANE FREUYH
B $D554,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element204)) 204 JIM DIGRIZ
B $D557,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element205)) 205 JILL
B $D55A,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element206)) 206 KURT LEVINE
B $D55D,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element207)) 207 JOEY
B $D560,3 #HTML(#UDGARRAY2,69,4($F0CF-$F0E7-8)(element208)) 208 COMBAT DROID
B $D563,3 #HTML(#UDGARRAY2,69,4($F0CF-$F0E7-8)(element209)) 209 COMBAT DROID
B $D566,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element210)) 210 TOPPER HENLEY
B $D569,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element211)) 211 OBIWAN KENOBI
B $D56C,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element212)) 212 JASPER PRUNE
B $D56F,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element213)) 213 NELSON SMITH
B $D572,3 #HTML(#UDGARRAY2,69,4($F0CF-$F0E7-8)(element214)) 214 COMBAT DROID
B $D575,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element215)) 215 ZEERA CAMAY
B $D578,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element216)) 216 SLARTY BARTFAST
B $D57B,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element217)) 217 DON CALONI
B $D57E,3 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(element218)) 218 RITA RUMPOLE
B $D581,3 #HTML(#UDGARRAY2,69,4($F0CF-$F0E7-8)(element219)) 219 COMBAT DROID
B $D584,3 #HTML(#UDGARRAY2,70,4($F04F-$F067-8)(element220)) 220 SENTRY DROID
B $D587,3 #HTML(#UDGARRAY2,70,4($F04F-$F067-8)(element221)) 221 SENTRY DROID
B $D58A,3 #HTML(#UDGARRAY2,70,4($F04F-$F067-8)(element222)) 222 SENTRY DROID
B $D58D,3 #HTML(#UDGARRAY2,69,4($F04F-$F067-8)(element223)) 223 SENTRY DROID
B $D590,3 #HTML(#UDGARRAY2,70,4($F04F-$F067-8)(element224)) 224 SENTRY DROID
B $D593,3 #HTML(#UDGARRAY2,70,4($F04F-$F067-8)(element225)) 225 SENTRY DROID
B $D596,3 #HTML(#UDGARRAY2,69,4($F04F-$F067-8)(element226)) 226 SENTRY DROID
B $D599,3 #HTML(#UDGARRAY2,68,4($F04F-$F067-8)(element227)) 227 SENTRY DROID
B $D59C,3 #HTML(#UDGARRAY2,68,4($F04F-$F067-8)(element228)) 228 SENTRY DROID
B $D59F,3 #HTML(#UDGARRAY2,68,4($F04F-$F067-8)(element229)) 229 ANDROID
B $D5A2,3 #HTML(#UDGARRAY2,68,4($F06F-$F087-8)(element230)) 230 ANDROID
B $D5A5,3 #HTML(#UDGARRAY2,68,4($F06F-$F087-8)(element231)) 231 ANDROID
B $D5A8,3 #HTML(#UDGARRAY2,68,4($F06F-$F087-8)(element232)) 232 ANDROID
B $D5AB,3 #HTML(#UDGARRAY2,68,4($F06F-$F087-8)(element233)) 233 ANDROID
B $D5AE,3 #HTML(#UDGARRAY2,68,4($F06F-$F087-8)(element234)) 234 ANDROID
B $D5B1,3 #HTML(#UDGARRAY2,69,4($F06F-$F087-8)(element235)) 235 ANDROID
B $D5B4,3 #HTML(#UDGARRAY2,68,4($F06F-$F087-8)(element236)) 236 ANDROID
B $D5B7,3 #HTML(#UDGARRAY2,68,4($F06F-$F087-8)(element237)) 237 ANDROID
B $D5BA,3 #HTML(#UDGARRAY2,69,4($F06F-$F087-8)(element238)) 238 ANDROID
B $D5BD,3 #HTML(#UDGARRAY2,69,4($F06F-$F087-8)(element239)) 239 ANDROID
B $D5C0,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element240)) 240 ANDROID
B $D5C3,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element241)) 241 PATROL DROID
B $D5C6,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element242)) 242 PATROL DROID
B $D5C9,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element243)) 243 PATROL DROID
B $D5CC,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element244)) 244 PATROL DROID
B $D5CF,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element245)) 245 PATROL DROID
B $D5D2,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(element246)) 246 PATROL DROID
B $D5D5,3 #HTML(#UDGARRAY2,68,4($F0AF-$F0C7-8)(element247)) 247 PATROL DROID
B $D5D8,3 #HTML(#UDGARRAY2,68,4($F0AF-$F0C7-8)(element248)) 248 PATROL DROID
B $D5DB,3 #HTML(#UDGARRAY2,68,4($F0AF-$F0C7-8)(element249)) 249 PATROL DROID
B $D5DE,3 #HTML(#UDGARRAY2,68,4($F10F-$F127-8)(element250)) 250 MASTER DROID
B $D5E1,3 #HTML(#UDGARRAY2,68,4($F10F-$F127-8)(element251)) 251 MASTER DROID
B $D5E4,3 #HTML(#UDGARRAY2,68,4($F10F-$F127-8)(element252)) 252 MASTER DROID
B $D5E7,3 #HTML(#UDGARRAY2,68,4($F10F-$F127-8)(element253)) 253 MASTER DROID
B $D5EA,3 #HTML(#UDGARRAY2,68,4($F10F-$F127-8)(element254)) 254 MASTER DROID
B $D5ED,3 #HTML(#UDGARRAY2,68,4($EB2F-$EB47-8)(element255)) 255 MASTER DROID
b $D5F0 FireModeElementGraphicsTable
@ $D5F0 label=FireModeElementGraphics
D $D5F0 Fire-mode view (same format as #R$D2F0): see-through scenery and objects are drawn as blank floor, units as circles. The fire line is stopped by any pixel these pictures set (#R$7E55).
B $D5F0,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode000)) 0 
B $D5F3,3 #HTML(#UDGARRAY2,69,4($D90F-$D927-8)(firemode001)) 1 WALL
B $D5F6,3 #HTML(#UDGARRAY2,69,4($D92F-$D947-8)(firemode002)) 2 WALL
B $D5F9,3 #HTML(#UDGARRAY2,69,4($D94F-$D967-8)(firemode003)) 3 WALL
B $D5FC,3 #HTML(#UDGARRAY2,69,4($D96F-$D987-8)(firemode004)) 4 WALL
B $D5FF,3 #HTML(#UDGARRAY2,69,4($D98F-$D9A7-8)(firemode005)) 5 WALL
B $D602,3 #HTML(#UDGARRAY2,69,4($D9AF-$D9C7-8)(firemode006)) 6 WALL
B $D605,3 #HTML(#UDGARRAY2,69,4($D9CF-$D9E7-8)(firemode007)) 7 WALL
B $D608,3 #HTML(#UDGARRAY2,69,4($D9EF-$DA07-8)(firemode008)) 8 WALL
B $D60B,3 #HTML(#UDGARRAY2,69,4($DA0F-$DA27-8)(firemode009)) 9 WALL
B $D60E,3 #HTML(#UDGARRAY2,69,4($DA2F-$DA47-8)(firemode010)) 10 WALL
B $D611,3 #HTML(#UDGARRAY2,69,4($DA4F-$DA67-8)(firemode011)) 11 WALL
B $D614,3 #HTML(#UDGARRAY2,69,4($DA6F-$DA87-8)(firemode012)) 12 WALL
B $D617,3 #HTML(#UDGARRAY2,69,4($DA8F-$DAA7-8)(firemode013)) 13 WALL
B $D61A,3 #HTML(#UDGARRAY2,69,4($DAAF-$DAC7-8)(firemode014)) 14 WALL
B $D61D,3 #HTML(#UDGARRAY2,69,4($DACF-$DAE7-8)(firemode015)) 15 WALL
B $D620,3 #HTML(#UDGARRAY2,69,4($DAEF-$DB07-8)(firemode016)) 16 WALL
B $D623,3 #HTML(#UDGARRAY2,69,4($DB0F-$DB27-8)(firemode017)) 17 WALL
B $D626,3 #HTML(#UDGARRAY2,69,4($DB2F-$DB47-8)(firemode018)) 18 WALL
B $D629,3 #HTML(#UDGARRAY2,69,4($DB4F-$DB67-8)(firemode019)) 19 WALL
B $D62C,3 #HTML(#UDGARRAY2,69,4($DB6F-$DB87-8)(firemode020)) 20 WALL
B $D62F,3 #HTML(#UDGARRAY2,69,4($DB8F-$DBA7-8)(firemode021)) 21 WALL
B $D632,3 #HTML(#UDGARRAY2,69,4($DBAF-$DBC7-8)(firemode022)) 22 WALL
B $D635,3 #HTML(#UDGARRAY2,69,4($DBCF-$DBE7-8)(firemode023)) 23 WALL
B $D638,3 #HTML(#UDGARRAY2,69,4($DBEF-$DC07-8)(firemode024)) 24 WALL
B $D63B,3 #HTML(#UDGARRAY2,69,4($DC0F-$DC27-8)(firemode025)) 25 WALL
B $D63E,3 #HTML(#UDGARRAY2,69,4($DC2F-$DC47-8)(firemode026)) 26 WALL
B $D641,3 #HTML(#UDGARRAY2,69,4($DC4F-$DC67-8)(firemode027)) 27 WALL
B $D644,3 #HTML(#UDGARRAY2,69,4($DC6F-$DC87-8)(firemode028)) 28 WALL
B $D647,3 #HTML(#UDGARRAY2,69,4($DC8F-$DCA7-8)(firemode029)) 29 WALL
B $D64A,3 #HTML(#UDGARRAY2,69,4($DCAF-$DCC7-8)(firemode030)) 30 WALL
B $D64D,3 #HTML(#UDGARRAY2,69,4($DCCF-$DCE7-8)(firemode031)) 31 WALL
B $D650,3 #HTML(#UDGARRAY2,69,4($DCEF-$DD07-8)(firemode032)) 32 WALL
B $D653,3 #HTML(#UDGARRAY2,69,4($DD0F-$DD27-8)(firemode033)) 33 WALL
B $D656,3 #HTML(#UDGARRAY2,69,4($DD2F-$DD47-8)(firemode034)) 34 WALL
B $D659,3 #HTML(#UDGARRAY2,69,4($DD4F-$DD67-8)(firemode035)) 35 WALL
B $D65C,3 #HTML(#UDGARRAY2,69,4($DD6F-$DD87-8)(firemode036)) 36 WALL
B $D65F,3 #HTML(#UDGARRAY2,69,4($DD8F-$DDA7-8)(firemode037)) 37 WALL
B $D662,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode038)) 38 DROID BAY
B $D665,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode039)) 39 DROID BAY
B $D668,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode040)) 40 DROID MEND
B $D66B,3 #HTML(#UDGARRAY2,69,4($DE0F-$DE27-8)(firemode041)) 41 PILLAR
B $D66E,3 #HTML(#UDGARRAY2,86,4($DE2F-$DE47-8)(firemode042)) 42 DEFENCE LASER
B $D671,3 #HTML(#UDGARRAY2,71,4($DE4F-$DE67-8)(firemode043)) 43 SUIT RACK
B $D674,3 #HTML(#UDGARRAY2,70,4($DE6F-$DE87-8)(firemode044)) 44 GAS CANNIS-TERS
B $D677,3 #HTML(#UDGARRAY2,67,4($DE8F-$DEA7-8)(firemode045)) 45 FUEL DRUMS
B $D67A,3 #HTML(#UDGARRAY2,6,4($DEAF-$DEC7-8)(firemode046)) 46 MOON ROVER
B $D67D,3 #HTML(#UDGARRAY2,6,4($DECF-$DEE7-8)(firemode047)) 47 MOON ROVER
B $D680,3 #HTML(#UDGARRAY2,6,4($DEEF-$DF07-8)(firemode048)) 48 MOON ROVER
B $D683,3 #HTML(#UDGARRAY2,6,4($DF0F-$DF27-8)(firemode049)) 49 MOON ROVER
B $D686,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode050)) 50 LOO
B $D689,3 #HTML(#UDGARRAY2,70,4($DF4F-$DF67-8)(firemode051)) 51 SPARE ENGINE
B $D68C,3 #HTML(#UDGARRAY2,69,4($DF6F-$DF87-8)(firemode052)) 52 WALL CONTROLS
B $D68F,3 #HTML(#UDGARRAY2,69,4($DF8F-$DFA7-8)(firemode053)) 53 WALL CONTROLS
B $D692,3 #HTML(#UDGARRAY2,69,4($DFAF-$DFC7-8)(firemode054)) 54 WALL CONTROLS
B $D695,3 #HTML(#UDGARRAY2,69,4($DFCF-$DFE7-8)(firemode055)) 55 WALL CONTROLS
B $D698,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode056)) 56 SMALL CRATER
B $D69B,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode057)) 57 LARGE CRATER
B $D69E,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode058)) 58 LARGE CRATER
B $D6A1,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode059)) 59 LARGE CRATER
B $D6A4,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode060)) 60 LARGE CRATER
B $D6A7,3 #HTML(#UDGARRAY2,7,4($E08F-$E0A7-8)(firemode061)) 61 AIRLOCK DOOR
B $D6AA,3 #HTML(#UDGARRAY2,7,4($E0AF-$E0C7-8)(firemode062)) 62 AIRLOCK DOOR
B $D6AD,3 #HTML(#UDGARRAY2,70,4($E0CF-$E0E7-8)(firemode063)) 63 SPARE TYRES
B $D6B0,3 #HTML(#UDGARRAY2,7,4($E0EF-$E107-8)(firemode064)) 64 SLIDING DOOR
B $D6B3,3 #HTML(#UDGARRAY2,7,4($E10F-$E127-8)(firemode065)) 65 SLIDING DOOR
B $D6B6,3 #HTML(#UDGARRAY2,70,4($E12F-$E147-8)(firemode066)) 66 SECURITY DOOR
B $D6B9,3 #HTML(#UDGARRAY2,70,4($E14F-$E167-8)(firemode067)) 67 SECURITY DOOR
B $D6BC,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode068)) 68 DESK
B $D6BF,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode069)) 69 DESK
B $D6C2,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode070)) 70 CHAIR
B $D6C5,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode071)) 71 CHAIR
B $D6C8,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode072)) 72 CHAIR
B $D6CB,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode073)) 73 CHAIR
B $D6CE,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode074)) 74 WORK BENCH
B $D6D1,3 #HTML(#UDGARRAY2,70,4($E24F-$E267-8)(firemode075)) 75 ANALYSER
B $D6D4,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode076)) 76 CHAIRS
B $D6D7,3 #HTML(#UDGARRAY2,83,4($E28F-$E2A7-8)(firemode077)) 77 COFFEE MACHINE
B $D6DA,3 #HTML(#UDGARRAY2,71,4($E2AF-$E2C7-8)(firemode078)) 78 WINDOW
B $D6DD,3 #HTML(#UDGARRAY2,77,4($E2CF-$E2E7-8)(firemode079)) 79 WATER TANK
B $D6E0,3 #HTML(#UDGARRAY2,77,4($E2EF-$E307-8)(firemode080)) 80 WATER TANK
B $D6E3,3 #HTML(#UDGARRAY2,77,4($E30F-$E327-8)(firemode081)) 81 WATER TANK
B $D6E6,3 #HTML(#UDGARRAY2,77,4($E32F-$E347-8)(firemode082)) 82 WATER TANK
B $D6E9,3 #HTML(#UDGARRAY2,77,4($E34F-$E367-8)(firemode083)) 83 WATER TANK
B $D6EC,3 #HTML(#UDGARRAY2,77,4($E36F-$E387-8)(firemode084)) 84 WATER TANK
B $D6EF,3 #HTML(#UDGARRAY2,77,4($E38F-$E3A7-8)(firemode085)) 85 WATER TANK
B $D6F2,3 #HTML(#UDGARRAY2,77,4($E3AF-$E3C7-8)(firemode086)) 86 WATER TANK
B $D6F5,3 #HTML(#UDGARRAY2,77,4($E3CF-$E3E7-8)(firemode087)) 87 WATER TANK
B $D6F8,3 #HTML(#UDGARRAY2,69,4($E3EF-$E407-8)(firemode088)) 88 WATER PUMP
B $D6FB,3 #HTML(#UDGARRAY2,69,4($E40F-$E427-8)(firemode089)) 89 PROCESS REDUCER
B $D6FE,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode090)) 90 CONVEYOR BELT
B $D701,3 #HTML(#UDGARRAY2,69,4($E44F-$E467-8)(firemode091)) 91 PROCESS REDUCER
B $D704,3 #HTML(#UDGARRAY2,69,4($E46F-$E487-8)(firemode092)) 92 PROCESS REDUCER
B $D707,3 #HTML(#UDGARRAY2,69,4($E48F-$E4A7-8)(firemode093)) 93 PROCESS REDUCER
B $D70A,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode094)) 94 CONVEYOR BELT
B $D70D,3 #HTML(#UDGARRAY2,69,4($E4CF-$E4E7-8)(firemode095)) 95 PROCESS REDUCER
B $D710,3 #HTML(#UDGARRAY2,69,4($E4EF-$E507-8)(firemode096)) 96 PROCESS REDUCER
B $D713,3 #HTML(#UDGARRAY2,69,4($E50F-$E527-8)(firemode097)) 97 PROCESS REDUCER
B $D716,3 #HTML(#UDGARRAY2,69,4($E52F-$E547-8)(firemode098)) 98 PROCESS REDUCER
B $D719,3 #HTML(#UDGARRAY2,70,4($E54F-$E567-8)(firemode099)) 99 EXTRACT MACHINE
B $D71C,3 #HTML(#UDGARRAY2,69,4($E56F-$E587-8)(firemode100)) 100 PROCESS REDUCER
B $D71F,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode101)) 101 PILE OF RUBBLE
B $D722,3 #HTML(#UDGARRAY2,68,4($E5AF-$E5C7-8)(firemode102)) 102 ALGAE TANK
B $D725,3 #HTML(#UDGARRAY2,68,4($E5CF-$E5E7-8)(firemode103)) 103 ALGAE TANK
B $D728,3 #HTML(#UDGARRAY2,68,4($E5EF-$E607-8)(firemode104)) 104 ALGAE TANK
B $D72B,3 #HTML(#UDGARRAY2,70,4($E60F-$E627-8)(firemode105)) 105 CONTROL SYSTEM
B $D72E,3 #HTML(#UDGARRAY2,70,4($E62F-$E647-8)(firemode106)) 106 CONTROL SYSTEM
B $D731,3 #HTML(#UDGARRAY2,70,4($E64F-$E667-8)(firemode107)) 107 CONTROL SYSTEM
B $D734,3 #HTML(#UDGARRAY2,70,4($E66F-$E687-8)(firemode108)) 108 CONTROL SYSTEM
B $D737,3 #HTML(#UDGARRAY2,70,4($E68F-$E6A7-8)(firemode109)) 109 VID-SCREEN
B $D73A,3 #HTML(#UDGARRAY2,70,4($E6AF-$E6C7-8)(firemode110)) 110 CONTROL SYSTEM
B $D73D,3 #HTML(#UDGARRAY2,70,4($E6CF-$E6E7-8)(firemode111)) 111 CONTROL SYSTEM
B $D740,3 #HTML(#UDGARRAY2,70,4($E6EF-$E707-8)(firemode112)) 112 CONTROL SYSTEM
B $D743,3 #HTML(#UDGARRAY2,70,4($E70F-$E727-8)(firemode113)) 113 CONTROL SYSTEM
B $D746,3 #HTML(#UDGARRAY2,214,4($E72F-$E747-8)(firemode114)) 114 ISAAC COMP
B $D749,3 #HTML(#UDGARRAY2,68,4($F1CF-$F1E7-8)(firemode115)) 115 BUSH
B $D74C,3 #HTML(#UDGARRAY2,68,4($F1AF-$F1C7-8)(firemode116)) 116 TREE
B $D74F,3 #HTML(#UDGARRAY2,68,4($F18F-$F1A7-8)(firemode117)) 117 TREE
B $D752,3 #HTML(#UDGARRAY2,68,4($F14F-$F167-8)(firemode118)) 118 TREE
B $D755,3 #HTML(#UDGARRAY2,68,4($F16F-$F187-8)(firemode119)) 119 TREE
B $D758,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode120)) 120 FOUNTAIN
B $D75B,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode121)) 121 FLOWER
B $D75E,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode122)) 122 FLOWER
B $D761,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode123)) 123 FLOWER
B $D764,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode124)) 124 GRASS
B $D767,3 #HTML(#UDGARRAY2,214,4($E88F-$E8A7-8)(firemode125)) 125 REACTOR
B $D76A,3 #HTML(#UDGARRAY2,69,4($E8AF-$E8C7-8)(firemode126)) 126 ACCESS WAY
B $D76D,3 #HTML(#UDGARRAY2,69,4($E8CF-$E8E7-8)(firemode127)) 127 GENERA-TOR
B $D770,3 #HTML(#UDGARRAY2,69,4($E8EF-$E907-8)(firemode128)) 128 GENERA-TOR
B $D773,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode129)) 129 BED
B $D776,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode130)) 130 BED
B $D779,3 #HTML(#UDGARRAY2,5,4($E94F-$E967-8)(firemode131)) 131 SHOWER
B $D77C,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode132)) 132 BATH
B $D77F,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode133)) 133 TABLE
B $D782,3 #HTML(#UDGARRAY2,69,4($E9AF-$E9C7-8)(firemode134)) 134 LOCKERS
B $D785,3 #HTML(#UDGARRAY2,69,4($E9CF-$E9E7-8)(firemode135)) 135 LOCKERS
B $D788,3 #HTML(#UDGARRAY2,6,4($E9EF-$EA07-8)(firemode136)) 136 FOOD MACHINE
B $D78B,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode137)) 137 MEDI-BE
B $D78E,3 #HTML(#UDGARRAY2,69,4($EA2F-$EA47-8)(firemode138)) 138 LIFE MONITORS
B $D791,3 #HTML(#UDGARRAY2,7,4($EA4F-$EA67-8)(firemode139)) 139 CUPBOARD
B $D794,3 #HTML(#UDGARRAY2,69,4($EA6F-$EA87-8)(firemode140)) 140 OPEN DOOR
B $D797,3 #HTML(#UDGARRAY2,69,4($EA8F-$EAA7-8)(firemode141)) 141 OPEN DOOR
B $D79A,3 #HTML(#UDGARRAY2,69,4($EAAF-$EAC7-8)(firemode142)) 142 
B $D79D,3 #HTML(#UDGARRAY2,69,4($EACF-$EAE7-8)(firemode143)) 143 
B $D7A0,3 #HTML(#UDGARRAY2,69,4($EAEF-$EB07-8)(firemode144)) 144 
B $D7A3,3 #HTML(#UDGARRAY2,69,4($EB0F-$EB27-8)(firemode145)) 145 
B $D7A6,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode146)) 146 LASER GUN
B $D7A9,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode147)) 147 LASER PISTOL
B $D7AC,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode148)) 148 LASER HEAD
B $D7AF,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode149)) 149 PISTOL
B $D7B2,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode150)) 150 AUTO-RIFLE
B $D7B5,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode151)) 151 ZEEKER
B $D7B8,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode152)) 152 BLAST TORCH
B $D7BB,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode153)) 153 LIGHT SABRE
B $D7BE,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode154)) 154 PHOTON
B $D7C1,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode155)) 155 DEAD BODY
B $D7C4,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode156)) 156 SENTRY DROID
B $D7C7,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode157)) 157 ANDROID
B $D7CA,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode158)) 158 MASTER DROID
B $D7CD,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode159)) 159 PATROL DROID
B $D7D0,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode160)) 160 COMBAT DROID
B $D7D3,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode161)) 161 COFFEE TOKEN
B $D7D6,3 #HTML(#UDGARRAY2,6,4($EECF-$EEE7-8)(firemode162)) 162 CRATES
B $D7D9,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode163)) 163 DROID PROBE
B $D7DC,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode164)) 164 MEDI-PROBE
B $D7DF,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode165)) 165 DROID KEY
B $D7E2,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode166)) 166 LAWN MOWER
B $D7E5,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode167)) 167 LASER PACK-1
B $D7E8,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode168)) 168 LASER PACK-2
B $D7EB,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode169)) 169 PISTOL CLIP
B $D7EE,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode170)) 170 RIFLE CLIP
B $D7F1,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode171)) 171 KEY
B $D7F4,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode172)) 172 LASER PACK-3
B $D7F7,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode173)) 173 COFFEE
B $D7FA,3 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(firemode174)) 174 DEAD BODY
B $D7FD,3 #HTML(#UDGARRAY2,6,4($EECF-$EEE7-8)(firemode175)) 175 
B $D800,3 #HTML(#UDGARRAY2,69,4($EEEF-$EF07-8)(firemode176)) 176 
B $D803,3 #HTML(#UDGARRAY2,70,4($EF0F-$EF27-8)(firemode177)) 177 
B $D806,3 #HTML(#UDGARRAY2,69,4($EF2F-$EF47-8)(firemode178)) 178 
B $D809,3 #HTML(#UDGARRAY2,7,4($EF4F-$EF67-8)(firemode179)) 179 
B $D80C,3 #HTML(#UDGARRAY2,70,4($EF6F-$EF87-8)(firemode180)) 180 
B $D80F,3 #HTML(#UDGARRAY2,70,4($EF8F-$EFA7-8)(firemode181)) 181 
B $D812,3 #HTML(#UDGARRAY2,70,4($EFAF-$EFC7-8)(firemode182)) 182 
B $D815,3 #HTML(#UDGARRAY2,7,4($EFCF-$EFE7-8)(firemode183)) 183 
B $D818,3 #HTML(#UDGARRAY2,7,4($EFEF-$F007-8)(firemode184)) 184 
B $D81B,3 #HTML(#UDGARRAY2,7,4($F00F-$F027-8)(firemode185)) 185 
B $D81E,3 #HTML(#UDGARRAY2,6,4($F02F-$F047-8)(firemode186)) 186 
B $D821,3 #HTML(#UDGARRAY2,69,4($F04F-$F067-8)(firemode187)) 187 
B $D824,3 #HTML(#UDGARRAY2,69,4($F06F-$F087-8)(firemode188)) 188 
B $D827,3 #HTML(#UDGARRAY2,69,4($F08F-$F0A7-8)(firemode189)) 189 
B $D82A,3 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(firemode190)) 190 
B $D82D,3 #HTML(#UDGARRAY2,69,4($F0CF-$F0E7-8)(firemode191)) 191 
B $D830,3 #HTML(#UDGARRAY2,69,4($F0EF-$F107-8)(firemode192)) 192 
B $D833,3 #HTML(#UDGARRAY2,69,4($F10F-$F127-8)(firemode193)) 193 
B $D836,3 #HTML(#UDGARRAY2,7,4($F12F-$F147-8)(firemode194)) 194 
B $D839,3 #HTML(#UDGARRAY2,68,4($F14F-$F167-8)(firemode195)) 195 
B $D83C,3 #HTML(#UDGARRAY2,68,4($F16F-$F187-8)(firemode196)) 196 
B $D83F,3 #HTML(#UDGARRAY2,68,4($F18F-$F1A7-8)(firemode197)) 197 
B $D842,3 #HTML(#UDGARRAY2,68,4($F1AF-$F1C7-8)(firemode198)) 198 
B $D845,3 #HTML(#UDGARRAY2,68,4($F1CF-$F1E7-8)(firemode199)) 199 
B $D848,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode200)) 200 LEEDER KRENON
B $D84B,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode201)) 201 LEON TROTSKY
B $D84E,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode202)) 202 BILLY BRAGG
B $D851,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode203)) 203 ELANE FREUYH
B $D854,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode204)) 204 JIM DIGRIZ
B $D857,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode205)) 205 JILL
B $D85A,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode206)) 206 KURT LEVINE
B $D85D,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode207)) 207 JOEY
B $D860,3 #HTML(#UDGARRAY2,6,4($EF4F-$EF67-8)(firemode208)) 208 COMBAT DROID
B $D863,3 #HTML(#UDGARRAY2,6,4($EF4F-$EF67-8)(firemode209)) 209 COMBAT DROID
B $D866,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode210)) 210 TOPPER HENLEY
B $D869,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode211)) 211 OBIWAN KENOBI
B $D86C,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode212)) 212 JASPER PRUNE
B $D86F,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode213)) 213 NELSON SMITH
B $D872,3 #HTML(#UDGARRAY2,6,4($EF4F-$EF67-8)(firemode214)) 214 COMBAT DROID
B $D875,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode215)) 215 ZEERA CAMAY
B $D878,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode216)) 216 SLARTY BARTFAST
B $D87B,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode217)) 217 DON CALONI
B $D87E,3 #HTML(#UDGARRAY2,70,4($EDAF-$EDC7-8)(firemode218)) 218 RITA RUMPOLE
B $D881,3 #HTML(#UDGARRAY2,6,4($EF4F-$EF67-8)(firemode219)) 219 COMBAT DROID
B $D884,3 #HTML(#UDGARRAY2,70,4($EDCF-$EDE7-8)(firemode220)) 220 SENTRY DROID
B $D887,3 #HTML(#UDGARRAY2,70,4($EDCF-$EDE7-8)(firemode221)) 221 SENTRY DROID
B $D88A,3 #HTML(#UDGARRAY2,70,4($EDCF-$EDE7-8)(firemode222)) 222 SENTRY DROID
B $D88D,3 #HTML(#UDGARRAY2,7,4($EDCF-$EDE7-8)(firemode223)) 223 SENTRY DROID
B $D890,3 #HTML(#UDGARRAY2,70,4($EDCF-$EDE7-8)(firemode224)) 224 SENTRY DROID
B $D893,3 #HTML(#UDGARRAY2,70,4($EDCF-$EDE7-8)(firemode225)) 225 SENTRY DROID
B $D896,3 #HTML(#UDGARRAY2,7,4($EDCF-$EDE7-8)(firemode226)) 226 SENTRY DROID
B $D899,3 #HTML(#UDGARRAY2,68,4($EDCF-$EDE7-8)(firemode227)) 227 SENTRY DROID
B $D89C,3 #HTML(#UDGARRAY2,68,4($EDCF-$EDE7-8)(firemode228)) 228 SENTRY DROID
B $D89F,3 #HTML(#UDGARRAY2,68,4($EDCF-$EDE7-8)(firemode229)) 229 ANDROID
B $D8A2,3 #HTML(#UDGARRAY2,68,4($EDAF-$EDC7-8)(firemode230)) 230 ANDROID
B $D8A5,3 #HTML(#UDGARRAY2,68,4($EDAF-$EDC7-8)(firemode231)) 231 ANDROID
B $D8A8,3 #HTML(#UDGARRAY2,68,4($EDAF-$EDC7-8)(firemode232)) 232 ANDROID
B $D8AB,3 #HTML(#UDGARRAY2,68,4($EDAF-$EDC7-8)(firemode233)) 233 ANDROID
B $D8AE,3 #HTML(#UDGARRAY2,68,4($EDAF-$EDC7-8)(firemode234)) 234 ANDROID
B $D8B1,3 #HTML(#UDGARRAY2,7,4($EDAF-$EDC7-8)(firemode235)) 235 ANDROID
B $D8B4,3 #HTML(#UDGARRAY2,68,4($EDAF-$EDC7-8)(firemode236)) 236 ANDROID
B $D8B7,3 #HTML(#UDGARRAY2,68,4($EDAF-$EDC7-8)(firemode237)) 237 ANDROID
B $D8BA,3 #HTML(#UDGARRAY2,7,4($EDAF-$EDC7-8)(firemode238)) 238 ANDROID
B $D8BD,3 #HTML(#UDGARRAY2,7,4($EDAF-$EDC7-8)(firemode239)) 239 ANDROID
B $D8C0,3 #HTML(#UDGARRAY2,7,4($ED8F-$EDA7-8)(firemode240)) 240 ANDROID
B $D8C3,3 #HTML(#UDGARRAY2,7,4($ED8F-$EDA7-8)(firemode241)) 241 PATROL DROID
B $D8C6,3 #HTML(#UDGARRAY2,7,4($ED8F-$EDA7-8)(firemode242)) 242 PATROL DROID
B $D8C9,3 #HTML(#UDGARRAY2,7,4($ED8F-$EDA7-8)(firemode243)) 243 PATROL DROID
B $D8CC,3 #HTML(#UDGARRAY2,7,4($ED8F-$EDA7-8)(firemode244)) 244 PATROL DROID
B $D8CF,3 #HTML(#UDGARRAY2,7,4($ED8F-$EDA7-8)(firemode245)) 245 PATROL DROID
B $D8D2,3 #HTML(#UDGARRAY2,7,4($ED8F-$EDA7-8)(firemode246)) 246 PATROL DROID
B $D8D5,3 #HTML(#UDGARRAY2,68,4($ED8F-$EDA7-8)(firemode247)) 247 PATROL DROID
B $D8D8,3 #HTML(#UDGARRAY2,68,4($ED8F-$EDA7-8)(firemode248)) 248 PATROL DROID
B $D8DB,3 #HTML(#UDGARRAY2,68,4($ED8F-$EDA7-8)(firemode249)) 249 PATROL DROID
B $D8DE,3 #HTML(#UDGARRAY2,68,4($F12F-$F147-8)(firemode250)) 250 MASTER DROID
B $D8E1,3 #HTML(#UDGARRAY2,68,4($F12F-$F147-8)(firemode251)) 251 MASTER DROID
B $D8E4,3 #HTML(#UDGARRAY2,68,4($F12F-$F147-8)(firemode252)) 252 MASTER DROID
B $D8E7,3 #HTML(#UDGARRAY2,68,4($F12F-$F147-8)(firemode253)) 253 MASTER DROID
B $D8EA,3 #HTML(#UDGARRAY2,68,4($F12F-$F147-8)(firemode254)) 254 MASTER DROID
B $D8ED,3 #HTML(#UDGARRAY2,0,4($EDAF-$EDC7-8)(firemode255)) 255 MASTER DROID
b $D8ED FireCursorBitmap
B $D8ED,2
b $D8EF MapElementsBitmapData4x4
D $D8EF 16x16 tiles, 32 bytes each: top-left, top-right, bottom-left, bottom-right 8x8 characters. Drawn by #R$83F6.
B $D8EF,32,8 #HTML(#UDGARRAY2,71,4($D8EF-$D907-8)(tile000)) 0, BLAST TORCH, LASER HEAD, ZEEKER
B $D90F,32,8 #HTML(#UDGARRAY2,69,4($D90F-$D927-8)(tile001)) WALL
B $D92F,32,8 #HTML(#UDGARRAY2,69,4($D92F-$D947-8)(tile002)) WALL
B $D94F,32,8 #HTML(#UDGARRAY2,69,4($D94F-$D967-8)(tile003)) WALL
B $D96F,32,8 #HTML(#UDGARRAY2,69,4($D96F-$D987-8)(tile004)) WALL
B $D98F,32,8 #HTML(#UDGARRAY2,69,4($D98F-$D9A7-8)(tile005)) WALL
B $D9AF,32,8 #HTML(#UDGARRAY2,69,4($D9AF-$D9C7-8)(tile006)) WALL
B $D9CF,32,8 #HTML(#UDGARRAY2,69,4($D9CF-$D9E7-8)(tile007)) WALL
B $D9EF,32,8 #HTML(#UDGARRAY2,69,4($D9EF-$DA07-8)(tile008)) WALL
B $DA0F,32,8 #HTML(#UDGARRAY2,69,4($DA0F-$DA27-8)(tile009)) WALL
B $DA2F,32,8 #HTML(#UDGARRAY2,69,4($DA2F-$DA47-8)(tile010)) WALL
B $DA4F,32,8 #HTML(#UDGARRAY2,69,4($DA4F-$DA67-8)(tile011)) WALL
B $DA6F,32,8 #HTML(#UDGARRAY2,69,4($DA6F-$DA87-8)(tile012)) WALL
B $DA8F,32,8 #HTML(#UDGARRAY2,69,4($DA8F-$DAA7-8)(tile013)) WALL
B $DAAF,32,8 #HTML(#UDGARRAY2,69,4($DAAF-$DAC7-8)(tile014)) WALL
B $DACF,32,8 #HTML(#UDGARRAY2,69,4($DACF-$DAE7-8)(tile015)) WALL
B $DAEF,32,8 #HTML(#UDGARRAY2,69,4($DAEF-$DB07-8)(tile016)) WALL
B $DB0F,32,8 #HTML(#UDGARRAY2,69,4($DB0F-$DB27-8)(tile017)) WALL
B $DB2F,32,8 #HTML(#UDGARRAY2,69,4($DB2F-$DB47-8)(tile018)) WALL
B $DB4F,32,8 #HTML(#UDGARRAY2,69,4($DB4F-$DB67-8)(tile019)) WALL
B $DB6F,32,8 #HTML(#UDGARRAY2,69,4($DB6F-$DB87-8)(tile020)) WALL
B $DB8F,32,8 #HTML(#UDGARRAY2,69,4($DB8F-$DBA7-8)(tile021)) WALL
B $DBAF,32,8 #HTML(#UDGARRAY2,69,4($DBAF-$DBC7-8)(tile022)) WALL
B $DBCF,32,8 #HTML(#UDGARRAY2,69,4($DBCF-$DBE7-8)(tile023)) WALL
B $DBEF,32,8 #HTML(#UDGARRAY2,69,4($DBEF-$DC07-8)(tile024)) WALL
B $DC0F,32,8 #HTML(#UDGARRAY2,69,4($DC0F-$DC27-8)(tile025)) WALL
B $DC2F,32,8 #HTML(#UDGARRAY2,69,4($DC2F-$DC47-8)(tile026)) WALL
B $DC4F,32,8 #HTML(#UDGARRAY2,69,4($DC4F-$DC67-8)(tile027)) WALL
B $DC6F,32,8 #HTML(#UDGARRAY2,69,4($DC6F-$DC87-8)(tile028)) WALL
B $DC8F,32,8 #HTML(#UDGARRAY2,69,4($DC8F-$DCA7-8)(tile029)) WALL
B $DCAF,32,8 #HTML(#UDGARRAY2,69,4($DCAF-$DCC7-8)(tile030)) WALL
B $DCCF,32,8 #HTML(#UDGARRAY2,69,4($DCCF-$DCE7-8)(tile031)) WALL
B $DCEF,32,8 #HTML(#UDGARRAY2,69,4($DCEF-$DD07-8)(tile032)) WALL
B $DD0F,32,8 #HTML(#UDGARRAY2,69,4($DD0F-$DD27-8)(tile033)) WALL
B $DD2F,32,8 #HTML(#UDGARRAY2,69,4($DD2F-$DD47-8)(tile034)) WALL
B $DD4F,32,8 #HTML(#UDGARRAY2,69,4($DD4F-$DD67-8)(tile035)) WALL
B $DD6F,32,8 #HTML(#UDGARRAY2,69,4($DD6F-$DD87-8)(tile036)) WALL
B $DD8F,32,8 #HTML(#UDGARRAY2,69,4($DD8F-$DDA7-8)(tile037)) WALL
B $DDAF,32,8 #HTML(#UDGARRAY2,68,4($DDAF-$DDC7-8)(tile038)) DROID BAY
B $DDCF,32,8 #HTML(#UDGARRAY2,68,4($DDCF-$DDE7-8)(tile039)) DROID BAY
B $DDEF,32,8 #HTML(#UDGARRAY2,122,4($DDEF-$DE07-8)(tile040)) DROID MEND
B $DE0F,32,8 #HTML(#UDGARRAY2,69,4($DE0F-$DE27-8)(tile041)) PILLAR
B $DE2F,32,8 #HTML(#UDGARRAY2,86,4($DE2F-$DE47-8)(tile042)) DEFENCE LASER
B $DE4F,32,8 #HTML(#UDGARRAY2,71,4($DE4F-$DE67-8)(tile043)) SUIT RACK
B $DE6F,32,8 #HTML(#UDGARRAY2,70,4($DE6F-$DE87-8)(tile044)) GAS CANNIS-TERS
B $DE8F,32,8 #HTML(#UDGARRAY2,67,4($DE8F-$DEA7-8)(tile045)) FUEL DRUMS
B $DEAF,32,8 #HTML(#UDGARRAY2,6,4($DEAF-$DEC7-8)(tile046)) MOON ROVER
B $DECF,32,8 #HTML(#UDGARRAY2,6,4($DECF-$DEE7-8)(tile047)) MOON ROVER
B $DEEF,32,8 #HTML(#UDGARRAY2,6,4($DEEF-$DF07-8)(tile048)) MOON ROVER
B $DF0F,32,8 #HTML(#UDGARRAY2,6,4($DF0F-$DF27-8)(tile049)) MOON ROVER
B $DF2F,32,8 #HTML(#UDGARRAY2,69,4($DF2F-$DF47-8)(tile050)) LOO
B $DF4F,32,8 #HTML(#UDGARRAY2,70,4($DF4F-$DF67-8)(tile051)) SPARE ENGINE
B $DF6F,32,8 #HTML(#UDGARRAY2,69,4($DF6F-$DF87-8)(tile052)) WALL CONTROLS
B $DF8F,32,8 #HTML(#UDGARRAY2,69,4($DF8F-$DFA7-8)(tile053)) WALL CONTROLS
B $DFAF,32,8 #HTML(#UDGARRAY2,69,4($DFAF-$DFC7-8)(tile054)) WALL CONTROLS
B $DFCF,32,8 #HTML(#UDGARRAY2,69,4($DFCF-$DFE7-8)(tile055)) WALL CONTROLS
B $DFEF,32,8 #HTML(#UDGARRAY2,7,4($DFEF-$E007-8)(tile056)) SMALL CRATER
B $E00F,32,8 #HTML(#UDGARRAY2,7,4($E00F-$E027-8)(tile057)) LARGE CRATER
B $E02F,32,8 #HTML(#UDGARRAY2,7,4($E02F-$E047-8)(tile058)) LARGE CRATER
B $E04F,32,8 #HTML(#UDGARRAY2,7,4($E04F-$E067-8)(tile059)) LARGE CRATER
B $E06F,32,8 #HTML(#UDGARRAY2,7,4($E06F-$E087-8)(tile060)) LARGE CRATER
B $E08F,32,8 #HTML(#UDGARRAY2,7,4($E08F-$E0A7-8)(tile061)) AIRLOCK DOOR
B $E0AF,32,8 #HTML(#UDGARRAY2,7,4($E0AF-$E0C7-8)(tile062)) AIRLOCK DOOR
B $E0CF,32,8 #HTML(#UDGARRAY2,70,4($E0CF-$E0E7-8)(tile063)) SPARE TYRES
B $E0EF,32,8 #HTML(#UDGARRAY2,7,4($E0EF-$E107-8)(tile064)) SLIDING DOOR
B $E10F,32,8 #HTML(#UDGARRAY2,7,4($E10F-$E127-8)(tile065)) SLIDING DOOR
B $E12F,32,8 #HTML(#UDGARRAY2,70,4($E12F-$E147-8)(tile066)) SECURITY DOOR
B $E14F,32,8 #HTML(#UDGARRAY2,70,4($E14F-$E167-8)(tile067)) SECURITY DOOR
B $E16F,32,8 #HTML(#UDGARRAY2,67,4($E16F-$E187-8)(tile068)) DESK
B $E18F,32,8 #HTML(#UDGARRAY2,67,4($E18F-$E1A7-8)(tile069)) DESK
B $E1AF,32,8 #HTML(#UDGARRAY2,67,4($E1AF-$E1C7-8)(tile070)) CHAIR
B $E1CF,32,8 #HTML(#UDGARRAY2,67,4($E1CF-$E1E7-8)(tile071)) CHAIR
B $E1EF,32,8 #HTML(#UDGARRAY2,67,4($E1EF-$E207-8)(tile072)) CHAIR
B $E20F,32,8 #HTML(#UDGARRAY2,67,4($E20F-$E227-8)(tile073)) CHAIR
B $E22F,32,8 #HTML(#UDGARRAY2,69,4($E22F-$E247-8)(tile074)) WORK BENCH
B $E24F,32,8 #HTML(#UDGARRAY2,70,4($E24F-$E267-8)(tile075)) ANALYSER
B $E26F,32,8 #HTML(#UDGARRAY2,68,4($E26F-$E287-8)(tile076)) CHAIRS
B $E28F,32,8 #HTML(#UDGARRAY2,83,4($E28F-$E2A7-8)(tile077)) COFFEE MACHINE
B $E2AF,32,8 #HTML(#UDGARRAY2,71,4($E2AF-$E2C7-8)(tile078)) WINDOW
B $E2CF,32,8 #HTML(#UDGARRAY2,77,4($E2CF-$E2E7-8)(tile079)) WATER TANK
B $E2EF,32,8 #HTML(#UDGARRAY2,77,4($E2EF-$E307-8)(tile080)) WATER TANK
B $E30F,32,8 #HTML(#UDGARRAY2,77,4($E30F-$E327-8)(tile081)) WATER TANK
B $E32F,32,8 #HTML(#UDGARRAY2,77,4($E32F-$E347-8)(tile082)) WATER TANK
B $E34F,32,8 #HTML(#UDGARRAY2,77,4($E34F-$E367-8)(tile083)) WATER TANK
B $E36F,32,8 #HTML(#UDGARRAY2,77,4($E36F-$E387-8)(tile084)) WATER TANK
B $E38F,32,8 #HTML(#UDGARRAY2,77,4($E38F-$E3A7-8)(tile085)) WATER TANK
B $E3AF,32,8 #HTML(#UDGARRAY2,77,4($E3AF-$E3C7-8)(tile086)) WATER TANK
B $E3CF,32,8 #HTML(#UDGARRAY2,77,4($E3CF-$E3E7-8)(tile087)) WATER TANK
B $E3EF,32,8 #HTML(#UDGARRAY2,69,4($E3EF-$E407-8)(tile088)) WATER PUMP
B $E40F,32,8 #HTML(#UDGARRAY2,69,4($E40F-$E427-8)(tile089)) PROCESS REDUCER
B $E42F,32,8 #HTML(#UDGARRAY2,70,4($E42F-$E447-8)(tile090)) CONVEYOR BELT
B $E44F,32,8 #HTML(#UDGARRAY2,69,4($E44F-$E467-8)(tile091)) PROCESS REDUCER
B $E46F,32,8 #HTML(#UDGARRAY2,69,4($E46F-$E487-8)(tile092)) PROCESS REDUCER
B $E48F,32,8 #HTML(#UDGARRAY2,69,4($E48F-$E4A7-8)(tile093)) PROCESS REDUCER
B $E4AF,32,8 #HTML(#UDGARRAY2,70,4($E4AF-$E4C7-8)(tile094)) CONVEYOR BELT
B $E4CF,32,8 #HTML(#UDGARRAY2,69,4($E4CF-$E4E7-8)(tile095)) PROCESS REDUCER
B $E4EF,32,8 #HTML(#UDGARRAY2,69,4($E4EF-$E507-8)(tile096)) PROCESS REDUCER
B $E50F,32,8 #HTML(#UDGARRAY2,69,4($E50F-$E527-8)(tile097)) PROCESS REDUCER
B $E52F,32,8 #HTML(#UDGARRAY2,69,4($E52F-$E547-8)(tile098)) PROCESS REDUCER
B $E54F,32,8 #HTML(#UDGARRAY2,70,4($E54F-$E567-8)(tile099)) EXTRACT MACHINE
B $E56F,32,8 #HTML(#UDGARRAY2,69,4($E56F-$E587-8)(tile100)) PROCESS REDUCER
B $E58F,32,8 #HTML(#UDGARRAY2,66,4($E58F-$E5A7-8)(tile101)) PILE OF RUBBLE
B $E5AF,32,8 #HTML(#UDGARRAY2,68,4($E5AF-$E5C7-8)(tile102)) ALGAE TANK
B $E5CF,32,8 #HTML(#UDGARRAY2,68,4($E5CF-$E5E7-8)(tile103)) ALGAE TANK
B $E5EF,32,8 #HTML(#UDGARRAY2,68,4($E5EF-$E607-8)(tile104)) ALGAE TANK
B $E60F,32,8 #HTML(#UDGARRAY2,70,4($E60F-$E627-8)(tile105)) CONTROL SYSTEM
B $E62F,32,8 #HTML(#UDGARRAY2,70,4($E62F-$E647-8)(tile106)) CONTROL SYSTEM
B $E64F,32,8 #HTML(#UDGARRAY2,70,4($E64F-$E667-8)(tile107)) CONTROL SYSTEM
B $E66F,32,8 #HTML(#UDGARRAY2,70,4($E66F-$E687-8)(tile108)) CONTROL SYSTEM
B $E68F,32,8 #HTML(#UDGARRAY2,70,4($E68F-$E6A7-8)(tile109)) VID-SCREEN
B $E6AF,32,8 #HTML(#UDGARRAY2,70,4($E6AF-$E6C7-8)(tile110)) CONTROL SYSTEM
B $E6CF,32,8 #HTML(#UDGARRAY2,70,4($E6CF-$E6E7-8)(tile111)) CONTROL SYSTEM
B $E6EF,32,8 #HTML(#UDGARRAY2,70,4($E6EF-$E707-8)(tile112)) CONTROL SYSTEM
B $E70F,32,8 #HTML(#UDGARRAY2,70,4($E70F-$E727-8)(tile113)) CONTROL SYSTEM
B $E72F,32,8 #HTML(#UDGARRAY2,214,4($E72F-$E747-8)(tile114)) ISAAC COMP
B $E74F,32,8 #HTML(#UDGARRAY2,68,4($E74F-$E767-8)(tile115)) BUSH
B $E76F,32,8 #HTML(#UDGARRAY2,68,4($E76F-$E787-8)(tile116)) TREE
B $E78F,32,8 #HTML(#UDGARRAY2,68,4($E78F-$E7A7-8)(tile117)) TREE
B $E7AF,32,8 #HTML(#UDGARRAY2,68,4($E7AF-$E7C7-8)(tile118)) TREE
B $E7CF,32,8 #HTML(#UDGARRAY2,68,4($E7CF-$E7E7-8)(tile119)) TREE
B $E7EF,32,8 #HTML(#UDGARRAY2,5,4($E7EF-$E807-8)(tile120)) FOUNTAIN
B $E80F,32,8 #HTML(#UDGARRAY2,70,4($E80F-$E827-8)(tile121)) FLOWER
B $E82F,32,8 #HTML(#UDGARRAY2,67,4($E82F-$E847-8)(tile122)) FLOWER
B $E84F,32,8 #HTML(#UDGARRAY2,71,4($E84F-$E867-8)(tile123)) FLOWER
B $E86F,32,8 #HTML(#UDGARRAY2,68,4($E86F-$E887-8)(tile124)) GRASS
B $E88F,32,8 #HTML(#UDGARRAY2,214,4($E88F-$E8A7-8)(tile125)) REACTOR
B $E8AF,32,8 #HTML(#UDGARRAY2,69,4($E8AF-$E8C7-8)(tile126)) ACCESS WAY
B $E8CF,32,8 #HTML(#UDGARRAY2,69,4($E8CF-$E8E7-8)(tile127)) GENERA-TOR
B $E8EF,32,8 #HTML(#UDGARRAY2,69,4($E8EF-$E907-8)(tile128)) GENERA-TOR
B $E90F,32,8 #HTML(#UDGARRAY2,6,4($E90F-$E927-8)(tile129)) BED
B $E92F,32,8 #HTML(#UDGARRAY2,6,4($E92F-$E947-8)(tile130)) BED
B $E94F,32,8 #HTML(#UDGARRAY2,5,4($E94F-$E967-8)(tile131)) SHOWER
B $E96F,32,8 #HTML(#UDGARRAY2,7,4($E96F-$E987-8)(tile132)) BATH
B $E98F,32,8 #HTML(#UDGARRAY2,7,4($E98F-$E9A7-8)(tile133)) TABLE
B $E9AF,32,8 #HTML(#UDGARRAY2,69,4($E9AF-$E9C7-8)(tile134)) LOCKERS
B $E9CF,32,8 #HTML(#UDGARRAY2,69,4($E9CF-$E9E7-8)(tile135)) LOCKERS
B $E9EF,32,8 #HTML(#UDGARRAY2,6,4($E9EF-$EA07-8)(tile136)) FOOD MACHINE
B $EA0F,32,8 #HTML(#UDGARRAY2,68,4($EA0F-$EA27-8)(tile137)) MEDI-BE
B $EA2F,32,8 #HTML(#UDGARRAY2,69,4($EA2F-$EA47-8)(tile138)) LIFE MONITORS
B $EA4F,32,8 #HTML(#UDGARRAY2,7,4($EA4F-$EA67-8)(tile139)) CUPBOARD
B $EA6F,32,8 #HTML(#UDGARRAY2,70,4($EA6F-$EA87-8)(tile140)) OPEN DOOR
B $EA8F,32,8 #HTML(#UDGARRAY2,70,4($EA8F-$EAA7-8)(tile141)) OPEN DOOR
B $EAAF,32,8 #HTML(#UDGARRAY2,69,4($EAAF-$EAC7-8)(tile142)) 142, LASER GUN
B $EACF,32,8 #HTML(#UDGARRAY2,66,4($EACF-$EAE7-8)(tile143)) 143, KEY
B $EAEF,32,8 #HTML(#UDGARRAY2,71,4($EAEF-$EB07-8)(tile144)) 144, LIGHT SABRE
B $EB0F,32,8 #HTML(#UDGARRAY2,70,4($EB0F-$EB27-8)(tile145)) 145, DEAD BODY
B $EB2F,32,8 #HTML(#UDGARRAY2,70,4($EB2F-$EB47-8)(tile146)) BILLY BRAGG, DON CALONI, ELANE FREUYH, JASPER PRUNE, JILL, JIM DIGRIZ, JOEY, KURT LEVINE, 
B $EB4F,32,8 #HTML(#UDGARRAY2,71,4($EB4F-$EB67-8)(tile147)) 
B $EB6F,32,8 #HTML(#UDGARRAY2,71,4($EB6F-$EB87-8)(tile148)) 
B $EB8F,32,8 #HTML(#UDGARRAY2,71,4($EB8F-$EBA7-8)(tile149)) 
B $EBAF,32,8 #HTML(#UDGARRAY2,71,4($EBAF-$EBC7-8)(tile150)) 
B $EBCF,32,8 #HTML(#UDGARRAY2,71,4($EBCF-$EBE7-8)(tile151)) 
B $EBEF,32,8 #HTML(#UDGARRAY2,69,4($EBEF-$EC07-8)(tile152)) LASER PISTOL
B $EC0F,32,8 #HTML(#UDGARRAY2,71,4($EC0F-$EC27-8)(tile153)) 
B $EC2F,32,8 #HTML(#UDGARRAY2,71,4($EC2F-$EC47-8)(tile154)) 
B $EC4F,32,8 #HTML(#UDGARRAY2,71,4($EC4F-$EC67-8)(tile155)) 
B $EC6F,32,8 #HTML(#UDGARRAY2,71,4($EC6F-$EC87-8)(tile156)) 
B $EC8F,32,8 #HTML(#UDGARRAY2,71,4($EC8F-$ECA7-8)(tile157)) 
B $ECAF,32,8 #HTML(#UDGARRAY2,71,4($ECAF-$ECC7-8)(tile158)) 
B $ECCF,32,8 #HTML(#UDGARRAY2,71,4($ECCF-$ECE7-8)(tile159)) 
B $ECEF,32,8 #HTML(#UDGARRAY2,71,4($ECEF-$ED07-8)(tile160)) 
B $ED0F,32,8 #HTML(#UDGARRAY2,71,4($ED0F-$ED27-8)(tile161)) 
B $ED2F,32,8 #HTML(#UDGARRAY2,71,4($ED2F-$ED47-8)(tile162)) 
B $ED4F,32,8 #HTML(#UDGARRAY2,7,4($ED4F-$ED67-8)(tile163)) PISTOL
B $ED6F,32,8 #HTML(#UDGARRAY2,7,4($ED6F-$ED87-8)(tile164)) AUTO-RIFLE
B $ED8F,32,8 #HTML(#UDGARRAY2,71,4($ED8F-$EDA7-8)(tile165)) 
B $EDAF,32,8 #HTML(#UDGARRAY2,71,4($EDAF-$EDC7-8)(tile166)) 
B $EDCF,32,8 #HTML(#UDGARRAY2,71,4($EDCF-$EDE7-8)(tile167)) 
B $EDEF,32,8 #HTML(#UDGARRAY2,70,4($EDEF-$EE07-8)(tile168)) PHOTON
B $EE0F,32,8 #HTML(#UDGARRAY2,69,4($EE0F-$EE27-8)(tile169)) SENTRY DROID
B $EE2F,32,8 #HTML(#UDGARRAY2,69,4($EE2F-$EE47-8)(tile170)) ANDROID
B $EE4F,32,8 #HTML(#UDGARRAY2,69,4($EE4F-$EE67-8)(tile171)) MASTER DROID
B $EE6F,32,8 #HTML(#UDGARRAY2,69,4($EE6F-$EE87-8)(tile172)) PATROL DROID
B $EE8F,32,8 #HTML(#UDGARRAY2,69,4($EE8F-$EEA7-8)(tile173)) COMBAT DROID
B $EEAF,32,8 #HTML(#UDGARRAY2,67,4($EEAF-$EEC7-8)(tile174)) COFFEE TOKEN
B $EECF,32,8 #HTML(#UDGARRAY2,6,4($EECF-$EEE7-8)(tile175)) 175, CRATES
B $EEEF,32,8 #HTML(#UDGARRAY2,69,4($EEEF-$EF07-8)(tile176)) 176, DROID PROBE
B $EF0F,32,8 #HTML(#UDGARRAY2,70,4($EF0F-$EF27-8)(tile177)) 177, MEDI-PROBE
B $EF2F,32,8 #HTML(#UDGARRAY2,69,4($EF2F-$EF47-8)(tile178)) 178, DROID KEY
B $EF4F,32,8 #HTML(#UDGARRAY2,7,4($EF4F-$EF67-8)(tile179)) 179
B $EF6F,32,8 #HTML(#UDGARRAY2,70,4($EF6F-$EF87-8)(tile180)) 180, LASER PACK-1
B $EF8F,32,8 #HTML(#UDGARRAY2,70,4($EF8F-$EFA7-8)(tile181)) 181, LASER PACK-2
B $EFAF,32,8 #HTML(#UDGARRAY2,70,4($EFAF-$EFC7-8)(tile182)) 182, LASER PACK-3
B $EFCF,32,8 #HTML(#UDGARRAY2,7,4($EFCF-$EFE7-8)(tile183)) 183, PISTOL CLIP
B $EFEF,32,8 #HTML(#UDGARRAY2,7,4($EFEF-$F007-8)(tile184)) 184, RIFLE CLIP
B $F00F,32,8 #HTML(#UDGARRAY2,7,4($F00F-$F027-8)(tile185)) 185, COFFEE
B $F02F,32,8 #HTML(#UDGARRAY2,7,4($F02F-$F047-8)(tile186)) 186, LAWN MOWER
B $F04F,32,8 #HTML(#UDGARRAY2,69,4($F04F-$F067-8)(tile187)) 187, ANDROID, SENTRY DROID
B $F06F,32,8 #HTML(#UDGARRAY2,69,4($F06F-$F087-8)(tile188)) 188, ANDROID
B $F08F,32,8 #HTML(#UDGARRAY2,69,4($F08F-$F0A7-8)(tile189)) 189
B $F0AF,32,8 #HTML(#UDGARRAY2,69,4($F0AF-$F0C7-8)(tile190)) 190, ANDROID, PATROL DROID
B $F0CF,32,8 #HTML(#UDGARRAY2,69,4($F0CF-$F0E7-8)(tile191)) 191, COMBAT DROID
B $F0EF,32,8 #HTML(#UDGARRAY2,69,4($F0EF-$F107-8)(tile192)) 192
B $F10F,32,8 #HTML(#UDGARRAY2,69,4($F10F-$F127-8)(tile193)) 193, MASTER DROID
B $F12F,32,8 #HTML(#UDGARRAY2,7,4($F12F-$F147-8)(tile194)) 194
B $F14F,32,8 #HTML(#UDGARRAY2,68,4($F14F-$F167-8)(tile195)) 195
B $F16F,32,8 #HTML(#UDGARRAY2,68,4($F16F-$F187-8)(tile196)) 196
B $F18F,32,8 #HTML(#UDGARRAY2,68,4($F18F-$F1A7-8)(tile197)) 197
B $F1AF,32,8 #HTML(#UDGARRAY2,68,4($F1AF-$F1C7-8)(tile198)) 198
B $F1CF,32,8 #HTML(#UDGARRAY2,68,4($F1CF-$F1E7-8)(tile199)) 199
B $F1EF,15

# ---- field comments on code (generated)
C $754A unit +$12 team
C $776D unit +$12 team
C $7773 unit +$1D arrival_turn
C $777A unit +$1D arrival_turn
C $7783 unit +$1D arrival_turn
C $7802 unit +$27 flags
C $7863 unit +$27 flags
C $78C8 unit +$14 cell_under
C $78F9 object +$0A priority
C $7B33 unit +$04 remains
C $7B44 unit +$27 flags
C $7B8B unit +$02 value
C $7B96 unit +$12 team
C $8C0B floor entry +0 object
C $8C14 floor entry +1 Y
C $8C1C floor entry +2 X
C $8C21 floor entry +3 scenery underneath
C $8C2A floor entry +0 object
C $8C2F floor entry +4 ammo
C $8C7A unit +$12 team
C $8C83 unit +$07 ap
C $8DB0 unit +$07 ap
C $8F22 unit +$27 flags
C $8F53 unit +$13 active_object
C $8F62 unit +$01 active_ammo
C $90D2 object +$0A priority
C $90DE object +$0A priority
C $913D unit +$27 flags
C $9142 unit +$13 active_object
C $914D unit +$06 ap_max
C $918F unit +$01 active_ammo
C $91A7 unit +$14 cell_under
C $91AD unit +$07 ap
C $91D6 unit +$13 active_object
C $91E0 unit +$01 active_ammo
C $91ED unit +$13 active_object
C $91F0 unit +$01 active_ammo
C $9257 object +$09 bulk
C $9277 object +$09 bulk
C $93CD object +$08 weight
C $93E6 object +$08 weight
C $93F1 unit +$11 strength
C $9406 unit +$11 strength
C $943B unit +$01 active_ammo
C $9443 unit +$13 active_object
C $9451 unit +$27 flags
C $9497 unit +$06 ap_max
C $94F0 unit +$14 cell_under
C $94F9 unit +$14 cell_under
C $94FF unit +$07 ap
C $9512 unit +$09 con
C $9515 unit +$0A wound_level
C $96C2 cell +8 key
C $96CC unit +$13 active_object
C $96D1 unit +$06 ap_max
C $96DF cell +9 becomes
C $96E9 unit +$07 ap
C $9767 object +$00 flags
C $9788 unit +$10 skill
C $978B unit +$10 skill
C $9791 unit +$0F unarmed_row
C $97A2 unit +$06 ap_max
C $97A8 unit +$07 ap
C $97E0 unit +$07 ap
C $97E3 unit +$22 ap_spent
C $97E7 unit +$22 ap_spent
C $980D unit +$0E body
C $9823 unit +$07 ap
C $9850 cell +4 toughness
C $9879 cell +3 body
C $988B cell +4 toughness
C $9891 cell +5 value
C $989D unit +$0C morale
C $98A0 cell +5 value
C $98A3 unit +$0B morale_max
C $98A8 unit +$0B morale_max
C $98AB unit +$0C morale
C $9B77 object +$0C shot_row
C $9B7A cell +3 body
C $9B91 cell +4 toughness
C $9BA3 cell +5 value
C $9BB1 cell +5 value
C $9BB4 unit +$12 team
C $9DB6 unit +$13 active_object
C $9DC2 object +$00 flags
C $9DCB unit +$06 ap_max
C $9DF2 object +$05 ammo_type
C $9E1D object +$01 ammo
C $9E2E unit +$13 active_object
C $9E35 unit +$01 active_ammo
C $9E3B unit +$01 active_ammo
C $9E41 unit +$07 ap
C $9E71 unit +$12 team
C $9E7A unit +$1D arrival_turn
C $9E86 unit +$25 deploy_h
C $9E8F unit +$1E deploy_y
C $9E95 unit +$26 deploy_w
C $9E9E unit +$1F deploy_x
C $9EAF unit +$14 cell_under
C $9EBB unit +$05 move_class
C $9EC0 cell +0 ap_legs
C $A225 unit +$09 con
C $A22B unit +$01 active_ammo
C $A231 unit +$13 active_object
C $A243 unit +$06 ap_max
C $A246 object +$07 snap_factor
C $A24C unit +$07 ap
C $A254 unit +$07 ap
C $A32A unit +$27 flags
C $A347 unit +$27 flags
C $A365 unit +$27 flags
C $A370 unit +$06 ap_max
C $A382 unit +$07 ap
C $A389 unit +$27 flags
C $A38F unit +$27 flags
C $A395 unit +$27 flags
C $A414 unit +$06 ap_max
C $A41E unit +$07 ap
C $A4B9 unit +$12 team
C $A4CC unit +$0C morale
C $A4D8 unit +$0B morale_max
C $A4E4 unit +$21 stamina
C $A4F0 unit +$20 stamina_max
C $A4FC unit +$09 con
C $A508 unit +$08 con_max
C $A514 unit +$0D armour
C $A520 unit +$07 ap
C $A52C unit +$06 ap_max
C $A538 unit +$10 skill
