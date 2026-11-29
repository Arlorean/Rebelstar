"""Static recursive-descent code tracer.

Seeds: BASIC USR entry points ($607C init, $6144 main step) plus every
instruction the Spectrum Analyser recorded as executed.  Follows JP/JR/CALL/
DJNZ/RST; stops at RET/JP (HL)/JP (IX).  Prints code ranges, flagging those the
analyser never saw executed.
"""
import sys
import rslib

ENTRIES = [0x607C, 0x6144]


def trace(ram, seeds, extra_stop=()):
    seen = {}          # addr -> length
    todo = list(seeds)
    while todo:
        a = todo.pop()
        while 0x4000 <= a < 0x10000 and a not in seen:
            op, n = rslib.disasm(ram, a)
            seen[a] = (op, n)
            tg, ft = rslib.flow(op)
            for t in tg:
                if t >= 0x4000:
                    todo.append(t)
            if not ft or a in extra_stop:
                break
            a += n
    return seen


def ranges(addrs):
    rs = []
    for a in sorted(addrs):
        n = addrs[a][1]
        if rs and rs[-1][1] >= a:
            rs[-1][1] = max(rs[-1][1], a + n)
        else:
            rs.append([a, a + n])
    return rs


if __name__ == '__main__':
    ram = rslib.load_ram()
    an = rslib.load_analysis()
    seeds = ENTRIES + list(an.code)
    seen = trace(ram, seeds)
    known = set(an.code)
    tot = 0
    for s, e in ranges(seen):
        new = sum(1 for a in seen if s <= a < e and a not in known)
        tot += e - s
        print('%04X-%04X %5d bytes %s' % (s, e - 1, e - s, ('NEW %d instrs' % new) if new else ''))
    print('total', tot)
