"""Regenerate skool/annotations/data.ctl (data-structure labels, per-record
comments and field-access comments) from tools/dump_tables.py.

    python tools/gen_data_ctl.py
"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rslib, dump_tables as dt
from trace_code import trace, ENTRIES
r = rslib.load_ram(); an = rslib.load_analysis(); t = dt.decode(r)
L = []; w = L.append
names = t['element_names']
UF = {o: (k, d) for o, k, d in dt.UNIT_FIELDS}
OF = {o: (k, d) for o, k, d in dt.OBJECT_FIELDS}
CF = {o: (k, d) for o, k, d in dt.CELL_FIELDS}
w('# Data structures overlay (data-structures fork). See Docs/data-structures.md.')
w('# Hand-editable; regenerate tables with tools/dump_tables.py if layouts change.')
w('')
w('# ---- record lookup routines')
ROUTINES = [
 ('87DE', None, 'Point IX at the 40-byte unit record for unit id A (200-254): IX = $B608 + 40*(A-200).',
  ['A Unit id (200-254)', 'IX Unit record (see #R$B608 for the layout)']),
 ('87FB', None, 'Point IX at the 16-byte object record for object id A (146-175): IX = $F1FE + 16*(A-146). Used for every object, not just weapons.',
  ['A Object id (146-175)', 'IX Object record (see #R$F1FE for the layout)']),
 ('880C', None, 'Point IY at the 10-byte map-cell record for scenery element A (0-145): IY = $F3E8 + 10*A.',
  ['A Map element id (0-145)', 'IY Map-cell record (see #R$F3E8 for the layout)']),
 ('8424', None, 'HL = $C350 + 80*E + D: address of map square (Y=E, X=D). XY pairs are stored Y first (low byte) then X.',
  ['E Y (0-49)', 'D X (0-79)']),
 ('8BE3', 'GatherObjectsOnSquare', 'Collect the floor objects (#R$F99C) on the selected square (#R$8BDC) into the list at $8BAE as (object, ammo) pairs; $8BAD receives the scenery element underneath the pile. Stops after 20 objects, although only the first 10 pairs are cleared.', []),
 ('90B9', 'FindTopObjectOfPile', '$90B8 = the object in the $8BAE list with the highest display priority (object +$0A); this is the element shown on the map square.', []),
 ('90FE', 'AddFloorObject', 'Store object $90FC (ammo $90FD) at the selected square (#R$8BDC) in the first free slot of the floor-object table #R$F99C, remembering the scenery element $8BDF underneath.', []),
 ('932E', 'RemoveFloorObject', 'Free the floor-object slot holding object $90FC with ammo $90FD at the selected square.', []),
 ('9235', 'IsThereRoomToDrop_NZ', 'NZ if object $90FC can be dropped on the selected square: fewer than 10 objects already there and total bulk (object +$09) including the new object < 21.', []),
 ('928D', 'ShowPickupList', 'List up to 7 objects on the square (from $8BAE) for the PICKUP menu; $928A ends as count+1.', []),
 ('936C', 'HasFreeSlot_NZ', 'NZ if the selected unit has an empty object slot, otherwise show YOU ALREADY CARRY FOUR THINGS and return Z.', []),
 ('93AC', 'SumCarriedWeight', '$936B = total weight (object +$08) of the objects in the selected unit\'s four slots.', []),
 ('93DD', 'IsTooHeavyToPickUp_NZ', 'NZ (too heavy) if carried weight + weight of object $90FC >= 2*strength (unit +$11).', []),
 ('9400', 'UpdateBurdenedFlag', 'BURDENED (#R$93FF = 1) when carried weight >= strength (unit +$11). Burdened units pay double AP to move.', []),
 ('9416', 'PutObjectInFreeSlot', 'Put object $90FC (ammo $90FD) in the first empty slot and make it the object in use.', []),
 ('950E', 'UpdateWoundedFlag', 'WOUNDED (#R$9526 = 1) when constitution (unit +$09) < wound level (unit +$0A).', []),
 ('9D81', 'AdjustStatPair', 'Add the signed amount $9D7F to the current value at IX+($9D80)+1, clamped to 0 and to the maximum at IX+($9D80). Used with $9D80 = $08 (constitution), $0B (morale) and $20 (stamina).', ['IX Unit record']),
 ('9D66', 'AddToTeamScore', 'Add A to the 16-bit score of team $9D65 at $778E+2*team.', []),
 ('904B', None, 'Point the selected unit\'s map-graphic entry (#R$D2F0 + 3*unit id) at the sprite showing its class (unit +$00) holding the object in use, from #R$B04C.', []),
 ('9DB2', None, 'LOAD: costs round(AP max/2). Finds the ammunition named by the weapon\'s object +$05 in a slot, removes it, and sets the weapon\'s ammo to the pack\'s object +$01 (it replaces, it does not add).', []),
 ('944D', None, 'PICKUP: choose from the pile; needs a free slot, costs round(AP max/4), fails (OBJECT IS TOO HEAVY) if the new total weight would reach 2*strength. The object goes in the first free slot and becomes the object in use.', []),
 ('9136', None, 'DROP the object in use: costs round(AP max/10); NO ROOM TO DROP OBJECT unless #R$9235 allows it. The object joins #R$F99C and the top object of the pile becomes the unit\'s cell-under (+$14).', []),
 ('8F1B', None, 'CHANGE OBJECT (not for units with flag bit 2): 0 = put away (round(AP max/10)), 1-4 = use slot n (round(AP max/10), or round(AP max/5) if something was already in use).', []),
 ('A310', None, 'Moving into a square while using a special object: MEDI PROBE into a non-droid or DROID PROBE into a droid costs all of AP max (must be untouched) and restores rand(0..8) constitution; DROID KEY into a droid costs round(AP max/5) and toggles its switched-off flag (+$27 bit 4); LAWN MOWER turns grass/flowers (121-124) under the unit into floor; COFFEE TOKEN into a COFFEE MACHINE (77) costs round(AP max/3) and becomes COFFEE (173). Otherwise falls through to #R$96B7 (keys and doors).', []),
 ('A551', None, 'When a unit with full AP is selected holding COFFEE (173): offer it; Y = morale +rand(0..19), stamina +rand(0..9), the coffee is used up and AP drop to 0.', []),
]
for addr, label, desc, regs in ROUTINES:
    if label:
        w('@ $%s label=%s' % (addr, label))
    w('D $%s %s' % (addr, desc))
    for rg in regs:
        w('R $%s %s' % (addr, rg))
w('N $96B7 Keys and doors: moving into scenery whose cell +8 equals the object in use costs round(AP max/4) and turns the square into cell +9 (KEY: SECURITY DOOR 66/67 <-> OPEN DOOR 141/140).')
w('')
w('# ---- unit records')
groups = [(0x00, 6, 'class, active ammo, kill value, size, remains, move class'), (0x06, 2, 'AP max, AP'),
          (0x08, 3, 'constitution max, constitution, wound level'), (0x0B, 2, 'morale max, morale'),
          (0x0D, 6, 'armour, body type, unarmed row, weapon skill, strength, team'),
          (0x13, 2, 'object in use, cell under unit'), (0x15, 8, 'slots 1-4 (object, ammo)'),
          (0x1D, 3, 'arrival turn, deployment Y, X'), (0x20, 5, 'stamina max, stamina, AP spent, stamina divisors'),
          (0x25, 3, 'deployment height, width, flags')]
for u in t['units']:
    a = int(u['address'][1:], 16)
    w('b $%04X Unit %d: %s (%s)' % (a, u['id'], u['name'], 'Raiders' if u['team'] == 0 else 'Operatives'))
    if u['id'] == 200:
        w('D $%04X Unit records: 40 bytes each for unit ids 200-254 (the 56th record, id 255, is junk). Map squares holding ids >= 200 are units; positions exist only on the map.' % a)
        for o in range(40):
            k, d = UF[o]
            w('B $%04X,1 +$%02X %s: %s' % (a + o, o, k, d))
        continue
    if u['id'] == 208:
        for o in range(40):
            w('B $%04X,1 +$%02X %s = %d' % (a + o, o, UF[o][0], u[UF[o][0]]))
        continue
    for o, n, desc in groups:
        vals = ', '.join(str(r[a + o + i]) for i in range(n))
        w('B $%04X,%d %s: %s' % (a + o, n, desc, vals))
w('b $BEA0 Unit record 255 (unused)')
w('D $BEA0 Would be unit 255; the bytes are left-over code and no unit with this id exists.')
w('B $BEA0,40,8')
w('')
w('# ---- held-object sprite table')
w('b $B04C UnitHeldObjectSprites')
w('@ $B04C label=UnitHeldObjectSprites')
w('D $B04C Tile addresses for a unit\'s map sprite: 32 words per unit class (+$00), indexed by (object in use - 145), 0 = empty hands. Classes 0-3 only (human, sentry, android, master droid); droids cannot change object.')
for c in range(4):
    w('W $%04X,64,16 Class %d (%s)' % (0xB04C + 64 * c, c, ['human', 'sentry droid', 'android', 'master droid'][c]))
w('')
w('# ---- damage table')
w('b $B14C WeaponTypeVsUnitTypeMaxDamageTable')
w('D $B14C Maximum damage per hit, 8 bytes per row (3 used): column 0 vs flesh (unit +$0E = 0), 1 vs metal (unit +$0E = 1), 2 vs scenery (cell +3 = 2). A hit does rand(0..max)+rand(0..max) before armour and protection. Rows 2-10 are shots (object +$0C), rows 0-1 melee (object +$0B), row 11 unarmed (unit +$0F); rows 12-13 are never used.')
rowname = {0: 'melee with a firearm', 1: 'LIGHT SABRE melee', 2: 'LASER GUN shot', 3: 'LASER PISTOL and PISTOL shot',
           4: 'LASER HEAD shot', 5: 'unused', 6: 'AUTO-RIFLE shot', 7: 'ZEEKER shot', 8: 'BLAST TORCH shot',
           9: 'unused (light sabre cannot shoot)', 10: 'PHOTON shot', 11: 'unarmed', 12: 'unreferenced', 13: 'unreferenced'}
for i, d in enumerate(t['damage_table']):
    w('B $%04X,8 Row %d %s: flesh %d, metal %d, scenery %d' % (0xB14C + 8 * i, i, rowname[i], d[0], d[1], d[2]))
w('')
w('b $B1BC Unused')
w('B $B1BC,100,8')
w('b $B220 OpportunityFireBuffers')
w('D $B220 Two 500-byte buffers at $B220+500*n; only the one at $B414 is ever selected (see #R$617C and #R$A0AC). Filled with $FF at the start of each Raiders turn.')
w('B $B220,1000,10')
w('')
w('# ---- object records')
for o in t['objects']:
    a = int(o['address'][1:], 16)
    w('b $%04X Object %d: %s' % (a, o['id'], o['name'] or '(unused)'))
    if o['id'] == 146:
        w('D $%04X Object records: 16 bytes each for object ids 146-175 (weapons, ammunition, bodies and wrecks, items).' % a)
        for off in range(16):
            k, d = OF[off]
            w('B $%04X,1 +$%02X %s: %s' % (a + off, off, k, d))
        continue
    vals = ' '.join('%s=%d' % (k, o[k]) for _, k, _ in dt.OBJECT_FIELDS if not k.startswith('unused') and o[k])
    w('B $%04X,16,8 %s' % (a, vals or 'all zero'))
w('b $F3DE Unused')
w('B $F3DE,10')
w('')
w('# ---- map cell records')
w('b $F3E8 MapCellStats')
w('D $F3E8 Map-cell records: 10 bytes each for scenery element ids 0-145. Ids 146+ are objects and units with records elsewhere; the floor-object table follows at #R$F99C.')
w('D $F3E8 +0..+2 AP to enter for move class 0/1/2 ($FF impassable), +3 damage-table column (always 2), +4 toughness ($FF indestructible), +5 value, +6 see-through, +7 protection, +8 key object, +9 element it becomes when operated.')
for c in t['cells']:
    a = int(c['address'][1:], 16)
    vals = 'AP %d/%d/%d tough %d val %d see %d prot %d' % (c['ap_legs'], c['ap_tracks'], c['ap_hover'], c['toughness'], c['value'], c['see_through'], c['protection'])
    if c['key']:
        vals += ' key %d -> %d' % (c['key'], c['becomes'])
    w('B $%04X,10 %d %s: %s' % (a, c['id'], c['name'], vals))
w('')
w('# ---- floor objects')
w('b $F99C FloorObjects')
w('@ $F99C label=FloorObjects')
w('D $F99C Objects lying on the map: 200 entries of 5 bytes - object id (0 = free), Y, X, scenery element underneath, ammo. The map square holds the pile\'s top object (highest object +$0A).')
prev = 0xF99C
for i in range(200):
    a = 0xF99C + 5 * i
    if r[a]:
        w('B $%04X,5 %s at Y=%d X=%d' % (a, names[r[a]], r[a + 1], r[a + 2]))
        prev = a + 5
w('B $%04X,%d,5 Free entries' % (prev, 0xFD84 - prev))
w('b $FD84 Unused')
w('')
w('# ---- map and graphics')
w('b $C350 GameCharacterMap')
w('D $C350 The map: 80 x 50 element ids, row-major (address = $C350 + 80*Y + X). 0 = floor, 1-145 scenery (#R$F3E8), 146-199 objects (#R$F1FE, details in #R$F99C), 200-254 units (#R$B608).')
for y in range(50):
    w('B $%04X,80,8 Row Y=%d' % (0xC350 + 80 * y, y))
w('b $D2F0 MapElementGraphicsTable')
w('@ $D2F0 label=MapElementGraphics')
w('D $D2F0 Normal view: 3 bytes per element id - tile address (a 32-byte 16x16 tile at #R$D8EF onwards), attribute. Unit entries are rewritten by #R$904B to show the object held. #R$779A points at this table or at #R$D5F0.')
def element_pictures(table, stem):
    for e in range(256):
        a = table + 3 * e
        tile = r[a] | r[a + 1] << 8
        picture = '#HTML(#UDGARRAY2,%d,4($%04X-$%04X-8)(%s%03d))' % (r[a + 2], tile, tile + 24, stem, e)
        w('B $%04X,3 %s %d %s' % (a, picture, e, names[e] or ''))
element_pictures(0xD2F0, 'element')
w('b $D5F0 FireModeElementGraphicsTable')
w('@ $D5F0 label=FireModeElementGraphics')
w('D $D5F0 Fire-mode view (same format as #R$D2F0): see-through scenery and objects are drawn as blank floor, units as circles. The fire line is stopped by any pixel these pictures set (#R$7E55).')
element_pictures(0xD5F0, 'firemode')
w('b $D8ED FireCursorBitmap')
w('B $D8ED,2')
users = {}
for e in range(256):
    bm = r[0xD2F0 + 3 * e] | r[0xD2F1 + 3 * e] << 8
    users.setdefault(bm, []).append((e, r[0xD2F2 + 3 * e]))
w('b $D8EF MapElementsBitmapData4x4')
w('D $D8EF 16x16 tiles, 32 bytes each: top-left, top-right, bottom-left, bottom-right 8x8 characters. Drawn by #R$83F6.')
end = 0xF1FE
ntiles = (end - 0xD8EF) // 32
for k in range(ntiles):
    a = 0xD8EF + 32 * k
    us = users.get(a, [])
    attr = us[0][1] if us else 0x47
    desc = ', '.join(sorted(set(names[e] or str(e) for e, _ in us)))[:90]
    w('B $%04X,32,8 #HTML(#UDGARRAY2,%d,4($%04X-$%04X-8)(tile%03d)) %s' % (a, attr, a, a + 24, k, desc))
tail = 0xD8EF + 32 * ntiles
w('B $%04X,%d' % (tail, end - tail))
w('')
w('# ---- field comments on code (generated)')
code = trace(r, ENTRIES + [a for a in an.code if a < 0xB000])
setter_pat = [(r'CALL \$87DE', 'U', 'IX'), (r'LD IX,\(\$93AA\)', 'U', 'IX'), (r'LD IY,\(\$93AA\)', 'U', 'IY'),
              (r'LD IX,\(\$7A9D\)', 'U', 'IX'), (r'LD IY,\(\$7A9D\)', 'U', 'IY'), (r'CALL \$87FB', 'O', 'IX'),
              (r'LD IX,\(\$8108\)', 'O', 'IX'), (r'LD IY,\(\$8108\)', 'O', 'IY'), (r'CALL \$880C', 'C', 'IY'),
              (r'LD IX,\(\$8BDA\)', 'F', 'IX'), (r'CALL \$950E', 'U', 'IX'), (r'CALL \$93AC', 'U', 'IX'),
              (r'CALL \$9400', 'U', 'IX'), (r'CALL \$93DD', 'U', 'IX')]
FF = {0: 'object', 1: 'Y', 2: 'X', 3: 'scenery underneath', 4: 'ammo'}
cur = {'IX': None, 'IY': None}
existing = {a for a, c in an.code.items() if c.get('Comment')}
count = 0
for a in sorted(code):
    if a in an.labels and an.labels[a]['LabelType'] == 1:
        cur = {'IX': None, 'IY': None}
    op = code[a][0]
    for pat, kind, reg in setter_pat:
        if re.search(pat, op):
            cur[reg] = kind
    m = re.search(r'\((I[XY])\+\$([0-9A-F]{2})\)', op)
    if not m or a in existing or a < 0x7532:
        continue
    reg, off = m.group(1), int(m.group(2), 16)
    kind = cur[reg]
    if kind == 'U' and off in UF:
        txt = 'unit +$%02X %s' % (off, UF[off][0])
    elif kind == 'O' and off in OF:
        txt = 'object +$%02X %s' % (off, OF[off][0])
    elif kind == 'C' and off in CF:
        txt = 'cell +%d %s' % (off, CF[off][0])
    elif kind == 'F' and off in FF:
        txt = 'floor entry +%d %s' % (off, FF[off])
    else:
        continue
    w('C $%04X %s' % (a, txt)); count += 1
open(r'C:/Users/adam/source/repos/Arlorean/Rebelstar/skool/annotations/data.ctl', 'w', newline='\n').write('\n'.join(L) + '\n')
print('lines', len(L), 'field comments', count)
