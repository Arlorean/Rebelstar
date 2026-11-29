"""Decode the computer-opponent (AI) tables from the snapshot as Markdown.

usage: python tools/dump_ai.py > build/ai-tables.md

Tables (see Docs/ai.md):
  $6FC6  zone rectangles   52 x [y1, y2, x1, x2, zone]   (y1<=Y<y2, x1<=X<x2)
  $70CA  zone proximity    lower-triangular matrix, rows terminated by $FF
  $6BF6  route table       FF from { FE y x zone... }*   (waypoints between zones)
  $67A3  group weights     6 x 40 bytes, one byte per zone, indexed by unit+$11 - 201
"""
import rslib

ZONES, NZONES = 0x6FC6, 0x34
PROX = 0x70C9
ROUTES = 0x6BF6
WEIGHTS = 0x677B          # + 40 * (group - 200); group = unit record +$11
UNITS = 0xB608
MAP, MAPW, MAPH = 0xC350, 80, 50


def zone_rects(ram):
    return [tuple(ram[ZONES + i * 5:ZONES + i * 5 + 5]) for i in range(NZONES)]


def zone_of(rects, y, x):
    """Exactly $62A4: first rectangle containing (y, x), else 255."""
    for y1, y2, x1, x2, z in rects:
        if y1 <= y < y2 and x1 <= x < x2:
            return z
    return 255


def proximity(ram, a, b):
    """Exactly $6956: proximity factor between zones a and b (6 if a == b)."""
    hi, lo = max(a, b), min(a, b)
    hl, count = PROX, 0
    while True:
        hl = (hl + 1) & 0xFFFF
        if ram[hl] == 0xFF:
            count = (count + 1) & 0xFF
            if count == hi:
                break
    v = ram[(hl + lo + 1) & 0xFFFF]
    return 6 if v == 0xFF else v


def routes(ram):
    """Yield (from_zone, [(y, x, [zones...]), ...]) from the route table."""
    a = ROUTES
    out = []
    while ram[a] == 0xFF and a < ZONES - 1:
        frm = ram[a + 1]
        a += 2
        legs = []
        while ram[a] == 0xFE:
            y, x = ram[a + 1], ram[a + 2]
            a += 3
            zs = []
            while ram[a] not in (0xFE, 0xFF):
                zs.append(ram[a])
                a += 1
            legs.append((y, x, zs))
        out.append((frm, legs))
    return out, a


def main():
    ram = rslib.load_ram()
    rects = zone_rects(ram)
    p = print
    p('# Rebelstar AI tables (decoded from the snapshot by tools/dump_ai.py)\n')
    p('Coordinates are map cells including the 5-cell border: Y = row 0-49, X = column 0-79.\n')

    p('## Zone rectangles ($6FC6)\n')
    p('| # | Y range | X range | zone |\n|---|---|---|---|')
    for i, (y1, y2, x1, x2, z) in enumerate(rects):
        p('| %d | %d-%d | %d-%d | %s |' % (i, y1, y2 - 1, x1, x2 - 1, 'none' if z == 255 else z))

    p('\n## Zone map\n')
    p('Each cell shows its zone (0-9, then A-Z, a-d for 10-39); `#` = wall-like map cell '
      '(LOS-opaque, map-cell stat +6 = 0), `.` = no zone.\n')
    p('```')
    digits = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcd'
    for y in range(MAPH):
        row = ''
        for x in range(MAPW):
            z = zone_of(rects, y, x)
            cell = ram[MAP + y * MAPW + x]
            opaque = cell < 0x92 and ram[0xF3E8 + cell * 10 + 6] == 0
            row += '#' if opaque else ('.' if z == 255 else digits[z])
        p('%2d %s' % (y, row))
    p('```')

    p('\n## Route table ($6BF6)\n')
    p('From zone F towards target zone T: walk to the waypoint of the first leg whose list '
      'contains T; if no list contains T, the last leg read is used (the default).\n')
    p('| from | waypoint (Y,X) | used for target zones |\n|---|---|---|')
    rs, end = routes(ram)
    for frm, legs in rs:
        for i, (y, x, zs) in enumerate(legs):
            p('| %s | (%d,%d) | %s |' % (frm if i == 0 else '', y, x,
                                        ', '.join(map(str, zs)) + ('' if zs else '*(default)*')))
    p('\n%d records (zones 0-39); the final $FF is at $%04X, just before the zone rectangles.'
      % (len(rs), end))

    p('\n## Zone proximity ($70CA)\n')
    p('Factor used to multiply a zone\'s score by how close it is to the unit\'s own zone. '
      'Same zone = 6.\n')
    p('```')
    p('    ' + ''.join('%3d' % j for j in range(40)))
    for i in range(40):
        p('%3d ' % i + ''.join('%3d' % proximity(ram, i, j) for j in range(40)))
    p('```')
    p('Quirks (the matrix above is what the game computes): proximity(0,0) needs a 256th $FF '
      'and returns %d; rows 36-38 are one entry short, so (35,36), (36,37) and (37,38) read '
      'the terminator and give 6; row 39 has no terminator, so proximity(39,39) = %d.'
      % (proximity(ram, 0, 0), proximity(ram, 39, 39)))

    p('\n## Group weights ($67A3, 40 bytes per group)\n')
    p('Weight given to an enemy (Raider) standing in each zone, per AI group. '
      'Group = unit record byte +$11 (201-206).\n')
    p('| group | ' + ' | '.join(str(z) for z in range(40)) + ' |')
    p('|---' * 41 + '|')
    for g in range(201, 207):
        a = WEIGHTS + 40 * (g - 200)
        p('| %d | ' % g + ' | '.join(str(v) for v in ram[a:a + 40]) + ' |')

    p('\n## Operative units\n')
    p('Units are placed by $9E63 on turn +$1D at a random cell in the box '
      'Y = +$1E + rand(+$25), X = +$1F + rand(+$26) (retrying cells that are occupied '
      'or impassable). Zone is the zone of the box origin.\n')
    p('| unit | type | group (+$11) | value (+$02) | turn (+$1D) | deploy Y | deploy X | zone |')
    p('|---|---|---|---|---|---|---|---|')
    names = {66: 'Sentry droid', 67: 'Android', 68: 'Master droid', 69: 'Patrol droid'}
    for u in range(200, 256):
        rec = ram[UNITS + (u - 200) * 40:UNITS + (u - 199) * 40]
        if rec[0x12] != 1:
            continue
        y, x, h, w = rec[0x1E], rec[0x1F], rec[0x25], rec[0x26]
        p('| %d | %s | %d | %d | %d | %d-%d | %d-%d | %s |' % (
            u, names.get(ram[0xAF4C + u], ram[0xAF4C + u]), rec[0x11], rec[0x02], rec[0x1D],
            y, y + max(h, 1) - 1, x, x + max(w, 1) - 1, zone_of(rects, y, x)))


if __name__ == '__main__':
    main()
