"""Render the two game-over pictures by running the game's own drawing code
($7596 clear screen, $75D7 draw a 15x11 tile picture) in the Z80 simulator.

    python tools/render_endings.py      -> Docs/images/raiders_win.png, raiders_lose.png
"""
import os
import subprocess
import sys

import rslib
from z80call import Game

OUT = os.path.join(rslib.ROOT, 'Docs', 'images')
import skoolkit
SNA2IMG = os.path.normpath(os.path.join(os.path.dirname(skoolkit.__file__), '..', '..', 'Scripts', 'sna2img.py'))

os.makedirs(OUT, exist_ok=True)
for name, addr in (('raiders_win', 0x7603), ('raiders_lose', 0x76A8)):
    g = Game()
    g.call(0x7596)
    g.poke16(0x75D5, addr)
    g.call(0x75D7)
    scr = os.path.join(OUT, name + '.scr')
    with open(scr, 'wb') as f:
        f.write(bytes(g.mem[0x4000:0x5B00]))
    subprocess.run([sys.executable, SNA2IMG, scr, os.path.join(OUT, name + '.png')], check=True)
    os.remove(scr)
    print('wrote', os.path.join(OUT, name + '.png'))
