"""Run port/m80/rules/RulesTest.m80 in the M80 interpreter and compare its checksum
with the same sum computed from the Python reference (tools/rules.py).

    python tools/m80_rules_check.py [path/to/M80/lib/math/Math.m80]

The M80 scatterAxis computes the divisor in 16 bits (the bug fix), so the
reference is evaluated the same way here.
"""
import os
import re
import subprocess
import sys

import rules

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MATH = (sys.argv[1] if len(sys.argv) > 1 else
        os.path.join(ROOT, '..', 'M80_assembler', 'M80', 'lib', 'math', 'Math.m80'))


def scatter_fixed(multiple, axis, rd, coin):
    d = rd + 65                       # 16-bit: the intended divisor
    q, r = divmod(multiple >> 3, d)
    if r < (d >> 1):
        q += 1
    q &= 0xFF
    return (axis + q) & 0xFFFF if coin >= 50 else (axis - q) & 0xFFFF


def expected():
    acc = 0
    for a in range(256):
        for b in range(1, 256):
            acc += rules.div8(a, b) + rules.div_round(a, b)
    for s in range(8):
        for w in range(10):
            acc += rules.chance_to_hit((w * 9) & 255, w, s)
    for p in range(100):
        acc += rules.snap_chance(p)
    for rd in range(233):
        # where the original does not wrap, fixed == original
        if rd + 65 < 256:
            assert scatter_fixed(1683, 1000, rd, 30) == rules.scatter_axis(0, 1683, 1000, rd, 30)
        acc += scatter_fixed(1683, 1000, rd, 30) + scatter_fixed((rd << 7) & 0xFFFF, 500, rd, 70)
    return acc & 0xFFFF


def main():
    want = expected()
    out = subprocess.run(['m80', '--interpret', os.path.join(ROOT, "port", "m80", "rules"), MATH],
                         capture_output=True, text=True)
    m = re.search(r'main returned (\d+)', out.stdout + out.stderr)
    if not m:
        print(out.stdout + out.stderr)
        sys.exit('m80 did not report a result')
    got = int(m.group(1))
    print('M80 Rules: %d, Python reference: %d -> %s' % (got, want, 'MATCH' if got == want else 'MISMATCH'))
    sys.exit(0 if got == want else 1)


if __name__ == '__main__':
    main()
