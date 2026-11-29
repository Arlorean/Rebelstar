"""Decode Rebelstar 1P's data tables from the snapshot.

usage:
  python tools/dump_tables.py                 Markdown tables to stdout
  python tools/dump_tables.py --json FILE     also write all tables as JSON (default build/tables.json)
  python tools/dump_tables.py --map-png FILE  render the 80x50 map with the game's own tiles
  python tools/dump_tables.py --map-text      ASCII map (element ids as symbols)

Layouts are documented in Docs/data-structures.md.
"""
import json
import os
import sys

import rslib

UNITS, UNIT_SIZE, FIRST_UNIT, NUM_UNITS = 0xB608, 40, 200, 55   # id 255's record is junk
OBJECTS, OBJECT_SIZE, FIRST_OBJECT, NUM_OBJECTS = 0xF1FE, 16, 146, 30
CELLS, CELL_SIZE, NUM_CELLS = 0xF3E8, 10, 146                   # ids 0-145
FLOOR, FLOOR_SIZE, NUM_FLOOR = 0xF99C, 5, 200
DAMAGE, DAMAGE_ROWS = 0xB14C, 14
MAP, MAP_W, MAP_H = 0xC350, 80, 50
GFX, GFX_FIRE = 0xD2F0, 0xD5F0
MESSAGES, NUM_MESSAGES = 0x9EDB, 47
NAMES, NUM_NAMES = 0xA7AB, 112
NAME_INDEX = 0xAF4C
DIFFICULTY_TABLE = 0x60D1

UNIT_FIELDS = [
    (0x00, 'class', 'Unit class: 0=human 1=sentry 2=android 3=master 4=patrol 5=combat droid (selects held-object sprites at $B04C)'),
    (0x01, 'active_ammo', 'Ammo of the object in use (copy of the slot ammo); $FF = unlimited'),
    (0x02, 'value', 'Kill value: added to the killer team score and the killer\'s morale; value/4 to every other unit\'s morale (+ enemies of the victim, - its friends)'),
    (0x03, 'size', 'Bulk: two friendly units may swap squares only if their sizes sum to < 21'),
    (0x04, 'remains', 'Object id left on the map when killed (155 dead body, 156-160 droid wrecks); 0 = nothing'),
    (0x05, 'move_class', 'Movement class: column of map-cell AP costs (0=legs 1=tracks 2=hover)'),
    (0x06, 'ap_max', 'Action points max'),
    (0x07, 'ap', 'Action points current'),
    (0x08, 'con_max', 'Constitution max'),
    (0x09, 'con', 'Constitution current (0 = dead)'),
    (0x0A, 'wound_level', 'WOUNDED! when constitution < this'),
    (0x0B, 'morale_max', 'Morale max ($FF for droids)'),
    (0x0C, 'morale', 'Morale current'),
    (0x0D, 'armour', 'Armour: subtracted from every hit'),
    (0x0E, 'body', 'Body type: damage-table column (0=flesh 1=metal)'),
    (0x0F, 'unarmed_row', 'Damage-table row used when fighting unarmed (11 for humans)'),
    (0x10, 'skill', 'Weapon skill'),
    (0x11, 'strength', 'Strength: BURDENED when carried weight >= strength; cannot pick up if weight would reach 2*strength (enemy values $C9-$CD may also serve the AI)'),
    (0x12, 'team', 'Team: 0=Raiders 1=Operatives'),
    (0x13, 'active_object', 'Object in use (copy of one slot object), 0 = none'),
    (0x14, 'cell_under', 'Map element the unit is standing on (restored when it moves)'),
    (0x15, 'slot1', 'Slot 1 object'), (0x16, 'slot1_ammo', 'Slot 1 ammo'),
    (0x17, 'slot2', 'Slot 2 object'), (0x18, 'slot2_ammo', 'Slot 2 ammo'),
    (0x19, 'slot3', 'Slot 3 object'), (0x1A, 'slot3_ammo', 'Slot 3 ammo'),
    (0x1B, 'slot4', 'Slot 4 object'), (0x1C, 'slot4_ammo', 'Slot 4 ammo'),
    (0x1D, 'arrival_turn', 'Turn on which the unit is deployed; >=100 = reinforcement (arrives value-100 turns after all three DEFENCE LASERs are gone); $FF = removed by difficulty level'),
    (0x1E, 'deploy_y', 'Deployment area top (Y)'),
    (0x1F, 'deploy_x', 'Deployment area left (X)'),
    (0x20, 'stamina_max', 'Stamina max'),
    (0x21, 'stamina', 'Stamina current (< 32 halves AP at turn start)'),
    (0x22, 'ap_spent', 'AP spent this turn (doubled at the start of the next turn to drive stamina)'),
    (0x23, 'stamina_cost_div', 'Stamina lost at turn start = round(2*ap_spent / this)'),
    (0x24, 'stamina_rest_div', 'Stamina regained = round((2*ap_budget - 2*ap_spent) / this); $FF = none'),
    (0x25, 'deploy_h', 'Deployment area height (random 0..h-1 added to deploy_y)'),
    (0x26, 'deploy_w', 'Deployment area width (random 0..w-1 added to deploy_x)'),
    (0x27, 'flags', 'b0 droid, b1 cannot pick up/drop, b2 cannot change object, b3 objects are built in (not dropped on death), b4 switched off (DROID KEY), b6 cleared each turn, b7 on opportunity fire'),
]

OBJECT_FIELDS = [
    (0x00, 'flags', 'b0 usable in combat, b1 ranged weapon (can fire / be loaded)'),
    (0x01, 'ammo', 'Weapons: damage falls by 1 per (8*this) bullet AP ($FF = never). Ammo packs/clips: rounds supplied'),
    (0x02, 'range', 'Bullet range in map squares (x16 pixels, 2 AP per orthogonal pixel, 3 per diagonal); $FF = unlimited'),
    (0x03, 'to_hit', 'Base % chance to hit (melee: plus skill)'),
    (0x04, 'to_hit_per_skill', 'Ranged % chance to hit added per point of weapon skill'),
    (0x05, 'ammo_type', 'Object id of the ammunition that loads it'),
    (0x06, 'aimed_factor', 'Aimed shot AP cost = int(ap_max*8/this)'),
    (0x07, 'snap_factor', 'Snap shot AP cost = int(ap_max*8/this)'),
    (0x08, 'weight', 'Weight (counts toward BURDENED / too heavy)'),
    (0x09, 'bulk', 'Floor space: a square holds < 10 objects with total bulk < 21'),
    (0x0A, 'priority', 'Display priority: the object with the highest value is drawn on top of a pile'),
    (0x0B, 'melee_row', 'Damage-table row when used in melee (0 = clubbing, 1 = light sabre)'),
    (0x0C, 'shot_row', 'Damage-table row for a shot from this weapon'),
    (0x0D, 'melee_power', 'Melee AP cost = ap_max*8/this'),
    (0x0E, 'unused_0e', 'Unused (0)'),
    (0x0F, 'unused_0f', 'Unused (0)'),
]

CELL_FIELDS = [
    (0, 'ap_legs', 'AP to enter for move class 0 ($FF = impassable)'),
    (1, 'ap_tracks', 'AP to enter for move class 1'),
    (2, 'ap_hover', 'AP to enter for move class 2'),
    (3, 'body', 'Damage-table column when hit (always 2)'),
    (4, 'toughness', 'Destroyed (becomes empty floor, 0) when 2 damage rolls total >= this; $FF = indestructible'),
    (5, 'value', 'Morale bonus to whoever destroys it (score credit is buggy, see docs)'),
    (6, 'see_through', '1 = shots and line of sight pass through; 0 = blocks (drawn in fire mode)'),
    (7, 'protection', 'PROTEC: subtracted from damage to a unit standing here'),
    (8, 'key', 'Object that operates it when the unit moves into it holding the object (171 KEY)'),
    (9, 'becomes', 'Element it turns into when operated (doors open/close)'),
]


def word(r, a):
    return r[a] | r[a + 1] << 8


def string_table(r, base, n):
    out = []
    for i in range(n):
        p, l = word(r, base + 4 * i), word(r, base + 4 * i + 2)
        out.append(bytes(r[p:p + l]).decode('latin1'))
    return out


def element_name(r, names, e):
    return names[r[NAME_INDEX + e]].replace('/', ' ').replace('- ', '-').strip()


def decode(r):
    names = string_table(r, NAMES, NUM_NAMES)
    msgs = string_table(r, MESSAGES, NUM_MESSAGES)
    units = []
    for i in range(NUM_UNITS):
        a = UNITS + UNIT_SIZE * i
        u = {'id': FIRST_UNIT + i, 'address': '$%04X' % a, 'name': element_name(r, names, FIRST_UNIT + i)}
        for off, key, _ in UNIT_FIELDS:
            u[key] = r[a + off]
        units.append(u)
    objects = []
    for i in range(NUM_OBJECTS):
        a = OBJECTS + OBJECT_SIZE * i
        o = {'id': FIRST_OBJECT + i, 'address': '$%04X' % a, 'name': element_name(r, names, FIRST_OBJECT + i)}
        for off, key, _ in OBJECT_FIELDS:
            o[key] = r[a + off]
        objects.append(o)
    cells = []
    for e in range(NUM_CELLS):
        a = CELLS + CELL_SIZE * e
        c = {'id': e, 'address': '$%04X' % a, 'name': element_name(r, names, e) if e else '(floor)'}
        for off, key, _ in CELL_FIELDS:
            c[key] = r[a + off]
        cells.append(c)
    damage = [list(r[DAMAGE + 8 * i:DAMAGE + 8 * i + 3]) for i in range(DAMAGE_ROWS)]
    floor = []
    for i in range(NUM_FLOOR):
        a = FLOOR + FLOOR_SIZE * i
        if r[a]:
            floor.append({'slot': i, 'object': r[a], 'name': element_name(r, names, r[a]),
                          'y': r[a + 1], 'x': r[a + 2], 'cell_under': r[a + 3], 'ammo': r[a + 4]})
    gfx = [{'bitmap': '$%04X' % word(r, GFX + 3 * e), 'attr': r[GFX + 3 * e + 2],
            'fire_bitmap': '$%04X' % word(r, GFX_FIRE + 3 * e), 'fire_attr': r[GFX_FIRE + 3 * e + 2]}
           for e in range(256)]
    difficulty = []
    for i in range(28):
        p = word(r, DIFFICULTY_TABLE + 2 * i)
        u, off = divmod(p - UNITS, UNIT_SIZE)
        difficulty.append({'level_removed_below': 8 - i // 4, 'unit': FIRST_UNIT + u, 'field_offset': off})
    mp = [list(r[MAP + MAP_W * y:MAP + MAP_W * (y + 1)]) for y in range(MAP_H)]
    return {
        'units': units, 'objects': objects, 'cells': cells, 'damage_table': damage,
        'floor_objects': floor, 'graphics': gfx, 'difficulty_removals': difficulty,
        'element_names': [element_name(r, names, e) for e in range(256)],
        'names': names, 'messages': msgs, 'map': mp,
        'layouts': {'unit': [(o, k, d) for o, k, d in UNIT_FIELDS],
                    'object': [(o, k, d) for o, k, d in OBJECT_FIELDS],
                    'cell': [(o, k, d) for o, k, d in CELL_FIELDS]},
    }


def md_table(rows, keys, header=None):
    header = header or keys
    out = ['| ' + ' | '.join(header) + ' |', '|' + '---|' * len(header)]
    for row in rows:
        out.append('| ' + ' | '.join(str(row[k]) for k in keys) + ' |')
    return '\n'.join(out)


def markdown(t):
    out = []
    ukeys = ['id', 'name', 'team', 'class', 'ap_max', 'con_max', 'wound_level', 'morale_max', 'stamina_max',
             'armour', 'body', 'skill', 'strength', 'size', 'move_class', 'value', 'active_object', 'active_ammo',
             'slot1', 'slot1_ammo', 'slot2', 'slot2_ammo', 'slot3', 'slot3_ammo', 'slot4', 'slot4_ammo',
             'arrival_turn', 'deploy_y', 'deploy_x', 'deploy_h', 'deploy_w', 'flags']
    rows = [dict(u, flags='$%02X' % u['flags']) for u in t['units']]
    out.append('### Units ($B608, 40 bytes each)\n\n' + md_table(rows, ukeys))
    okeys = [k for _, k, _ in OBJECT_FIELDS if not k.startswith('unused')]
    out.append('### Objects ($F1FE, 16 bytes each)\n\n' + md_table(t['objects'], ['id', 'name'] + okeys))
    ckeys = [k for _, k, _ in CELL_FIELDS]
    out.append('### Map cells ($F3E8, 10 bytes each, ids 0-145)\n\n' + md_table(t['cells'], ['id', 'name'] + ckeys))
    rows = [{'row': i, 'flesh': d[0], 'metal': d[1], 'scenery': d[2]} for i, d in enumerate(t['damage_table'])]
    out.append('### Damage table ($B14C, 8 bytes per row, 3 used)\n\n' + md_table(rows, ['row', 'flesh', 'metal', 'scenery']))
    out.append('### Floor objects at start ($F99C, 5 bytes each)\n\n' + md_table(
        t['floor_objects'], ['slot', 'object', 'name', 'y', 'x', 'cell_under', 'ammo']))
    return '\n\n'.join(out) + '\n'


SYMBOLS = {0: ' '}


def map_text(t):
    def sym(e):
        if e == 0:
            return '.'
        if e < 38 or e in (41, 52, 53, 54, 55, 78, 134, 135, 138):
            return '#'
        if e >= 200:
            return 'R' if e < 220 else 'O'
        if e >= 146:
            return '*'
        c = t['cells'][e]
        if c['ap_legs'] == 255 and c['ap_tracks'] == 255:
            return 'X'
        return ':' if c['see_through'] else '+'
    lines = ['    ' + ''.join(str(x // 10) for x in range(MAP_W)), '    ' + ''.join(str(x % 10) for x in range(MAP_W))]
    for y, row in enumerate(t['map']):
        lines.append('%3d ' % y + ''.join(sym(e) for e in row))
    return '\n'.join(lines)


def map_png(r, t, path):
    from PIL import Image
    ink_pal = [(0, 0, 0), (0, 0, 215), (215, 0, 0), (215, 0, 215), (0, 215, 0), (0, 215, 215), (215, 215, 0), (215, 215, 215)]
    img = Image.new('RGB', (MAP_W * 16, MAP_H * 16))
    px = img.load()
    for y, row in enumerate(t['map']):
        for x, e in enumerate(row):
            bm, attr = word(r, GFX + 3 * e), r[GFX + 3 * e + 2]
            bright = 40 if attr & 64 else 0
            ink = tuple(min(255, c + bright) if c else 0 for c in ink_pal[attr & 7])
            paper = tuple(min(255, c + bright) if c else 0 for c in ink_pal[(attr >> 3) & 7])
            for q in range(4):
                for line in range(8):
                    b = r[bm + q * 8 + line]
                    for bit in range(8):
                        px[x * 16 + (q & 1) * 8 + bit, y * 16 + (q >> 1) * 8 + line] = ink if b & (128 >> bit) else paper
    img.save(path)


def main():
    r = rslib.load_ram()
    t = decode(r)
    args = sys.argv[1:]
    if '--json' in args:
        i = args.index('--json')
        path = args[i + 1] if i + 1 < len(args) and not args[i + 1].startswith('--') else os.path.join(rslib.ROOT, 'build', 'tables.json')
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w') as f:
            json.dump(t, f, indent=1)
        print('wrote', path, file=sys.stderr)
    if '--map-png' in args:
        map_png(r, t, args[args.index('--map-png') + 1])
    if '--map-text' in args:
        print(map_text(t))
    if not any(a in args for a in ('--json', '--map-png', '--map-text')):
        print(markdown(t))


if __name__ == '__main__':
    main()
