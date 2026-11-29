"""Quick annotated listing of an address range (for exploration).
usage: python listing.py START END   (hex)"""
import sys
import rslib
from trace_code import trace, ENTRIES

ram = rslib.load_ram()
an = rslib.load_analysis()
seeds = ENTRIES + [a for a in an.code if a < 0xB000]
code = trace(ram, seeds)
names = {a: l['Name'] for a, l in an.labels.items()}
cmt = {a: c['Comment'] for a, c in an.code.items() if c.get('Comment')}
s, e = int(sys.argv[1], 16), int(sys.argv[2], 16)
a = s
while a < e:
    if a in names:
        print('%s:' % names[a])
    if a in code:
        op, n = code[a]
        op = __import__('re').sub(r'\$([0-9A-F]{4})', lambda m: '$' + m.group(1) + ('{' + names[int(m.group(1), 16)] + '}' if int(m.group(1), 16) in names else ''), op)
        print('  %04X  %-40s %s' % (a, op, ('; ' + cmt[a].replace('\n', ' ')) if a in cmt else ''))
        a += n
    else:
        b = a
        while b < e and b not in code and (b == a or b not in names):
            b += 1
        bs = ram[a:b]
        for i in range(0, len(bs), 16):
            print('  %04X  DB %s' % (a + i, ' '.join('%02X' % x for x in bs[i:i + 16])))
        a = b
