"""Check tools/rules.py against the original routines running in a Z80 simulator.

    python tools/test_rules.py
"""
import random
import sys

import rules
from z80call import Game, Timeout

UNITS, WEAPONS = 0xB608, 0xF1FE
FAILS = []


def check(name, got, want, ctx):
    if got != want:
        FAILS.append('%s %s: original=%r reference=%r' % (name, ctx, got, want))


def quiet(g):
    """Patch out delays/sound/animation so routines run quickly."""
    for a in (0x8587, 0xA70F, 0x7C3E, 0x9D25):
        g.poke(a, 0xC9)        # RET


def test_div():
    g = Game()
    for a in range(0, 256, 7):
        for b in range(1, 256, 5):
            o = g.call(0x7A8A, A=a, B=b)
            check('div8', o['C'], rules.div8(a, b), (a, b))
            o = g.call(0x8F04, A=a, B=b)
            check('div_round', o['C'], rules.div_round(a, b), (a, b))


def test_fire_menu():
    """$813F: chance to hit and AP costs for every unit x ranged weapon."""
    g = Game()
    quiet(g)
    for u in range(55):
        ua = UNITS + 40 * u
        for w in range(9):
            wa = WEAPONS + 16 * w
            if not g.peek(wa) & 2:
                continue
            g.poke16(0x93AA, ua)
            g.poke16(0x8108, wa)
            g.call(0x813F)
            skill, apmax = g.peek(ua + 0x10), g.peek(ua + 6)
            p = rules.chance_to_hit(g.peek(wa + 3), g.peek(wa + 4), skill)
            check('chance', g.peek(0x813C), p, (200 + u, 146 + w))
            check('aimed AP', g.peek(0x813D), rules.shot_ap_cost(apmax, g.peek(wa + 6)), (200 + u, 146 + w))
            check('snap AP', g.peek(0x813E), rules.shot_ap_cost(apmax, g.peek(wa + 7)), (200 + u, 146 + w))


def test_scatter(n=400):
    g = Game()
    rnd = random.Random(1)
    hangs = 0
    for _ in range(n):
        p = rnd.randrange(0, 100)
        mult = rnd.randrange(0, 30000)
        axis = rnd.randrange(0, 1200)
        rng_max = rules.scatter_range(p)
        rd = rnd.randrange(0, rng_max) if rng_max else 0
        if rnd.random() < 0.05 and rng_max > 191:
            rd = 191
        coin = rnd.randrange(0, 100)
        g.poke(0x813C, p)
        g.poke16(0x823C, mult)
        g.poke16(0x823E, axis)
        g.rng = [rd, coin]
        try:
            want = rules.scatter_axis(p, mult, axis, rd, coin)
        except RuntimeError:
            want = 'hang'
        try:
            o = g.call(0x81E9, limit=200_000)
            got = o['H'] << 8 | o['L']
        except Timeout:
            got = 'hang'
            hangs += 1
        check('scatter', got, want, (p, mult, axis, rd, coin))
    return hangs


def place_target(g, unit, x=20, y=20, cell_under=0):
    ua = UNITS + 40 * (unit - 200)
    g.poke(0xC350 + 80 * y + x, unit)
    g.poke(ua + 0x14, cell_under)
    g.poke(0x7A9C, unit)
    g.poke(0x8BDC, y, x)          # SelectedUnitXYPosition: Y then X
    return ua


def test_unit_damage(n=300):
    g0 = Game()
    rnd = random.Random(2)
    table = g0.mem[0xB14C:0xB14C + 256]
    for _ in range(n):
        g = Game()
        quiet(g)
        unit = rnd.choice([200, 203, 208, 220, 230, 240, 250])
        cell = rnd.choice([0, 56, 68, 74])           # floor, crater, desk, bench
        ua = place_target(g, unit, cell_under=cell)
        g.poke(0x93AA, 0x08, 0xB6)                   # shooter = unit 200 (only its team matters)
        con = rnd.randrange(1, g.peek(ua + 8) + 1)
        g.poke(ua + 9, con)
        mx = rnd.randrange(0, 40)
        r1, r2 = rnd.randrange(0, mx + 1), rnd.randrange(0, mx + 1)
        g.rng = [r1, r2]
        morale = g.peek(ua + 0x0C)
        try:
            g.call(0x7AA2, A=mx, limit=3_000_000)
        except Exception as e:
            FAILS.append('unit_damage raised %s for %r' % (e, (unit, cell, mx, r1, r2)))
            continue
        prot = g0.peek(0xF3E8 + 10 * cell + 7)
        dmg = rules.unit_damage(mx, r1, r2, g.peek(ua + 0x0D), prot, con)
        check('constitution', g.peek(ua + 9), con - dmg, (unit, cell, mx, r1, r2))
        if 0 < dmg < con:
            check('morale', g.peek(ua + 0x0C), morale - rules.morale_loss(dmg, g.peek(ua + 8), morale),
                  (unit, cell, mx, r1, r2))


if __name__ == '__main__':
    test_div()
    test_fire_menu()
    hangs = test_scatter()
    test_unit_damage()
    if FAILS:
        print('\n'.join(FAILS[:40]))
        print('%d mismatches' % len(FAILS))
        sys.exit(1)
    print('all reference rules match the original code (scatter hangs reproduced: %d)' % hangs)
