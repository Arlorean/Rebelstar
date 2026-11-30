"""Run the M80 port in SkoolKit's Z80 simulator.

Runs the 48K build's snapshot (build/port/Rebelstar.sna, with the 48K ROM)
or, where tools/build_m80_port.cs wrote one, the 64K all-RAM image
(tools/gen_m80_data.cs --all-ram), with interrupts off as the port runs,
presses keys and saves screenshots:

    python tools/run_m80_port.py run:3000000 shot:prompt key:8:300000 run:30000000 shot:round
    python tools/run_m80_port.py --original ...   the same script on the original game (ROM, interrupts)
    python tools/run_m80_port.py --image DIR ...  the image tools/build_m80_port.cs --out DIR wrote; shots go there too

Steps: run:N (N instructions), key:K:N (hold key K for N instructions;
K is a letter, digit, ENTER, SPACE, SHIFT or SYM), shot:NAME (write
build/port/NAME.png). Each step reports the program counter.
"""
import os
import sys

from PIL import Image
from skoolkit.csimulator import CSimulator

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, 'build', 'port')
IMAGE = os.path.join(SHOTS, 'RebelstarAllRam.bin')
ORG = 0x8600

ROWS = ['SHIFT Z X C V', 'A S D F G', 'Q W E R T', '1 2 3 4 5',
        '0 9 8 7 6', 'P O I U Y', 'ENTER L K J H', 'SPACE SYM M N B']
KEYS = {k: (r, b) for r, row in enumerate(ROWS) for b, k in enumerate(row.split())}

PALETTE = [(0, 0, 0), (0, 0, 205), (205, 0, 0), (205, 0, 205), (0, 205, 0), (0, 205, 205), (205, 205, 0), (205, 205, 205)]
BRIGHT = [(0, 0, 0), (0, 0, 255), (255, 0, 0), (255, 0, 255), (0, 255, 0), (0, 255, 255), (255, 255, 0), (255, 255, 255)]


class Keyboard:
    def __init__(self):
        self.held = set()
        self.border = [(0, 0)]        # what SkoolKit's simulator keeps on its tracer
        self.outfe = 0
        self.outfffd = 0
        self.ay = [0] * 16
        self.spkr = None
        self.audio_log = []
        self.keyboard = None

    def read_port(self, registers, port):
        if port & 1:
            return 0xFF
        rows = (port >> 8) ^ 0xFF
        value = 0
        for k in self.held:
            r, b = KEYS[k]
            if rows & (1 << r):
                value |= 1 << b
        return (~value & 0x1F) | 0xE0

    def write_port(self, registers, port, value, offset=0):
        pass


def screenshot(memory, path):
    img = Image.new('RGB', (256, 192))
    px = img.load()
    for y in range(192):
        row = 0x4000 | ((y & 0xC0) << 5) | ((y & 7) << 8) | ((y & 0x38) << 2)
        for cx in range(32):
            attr = memory[0x5800 + (y // 8) * 32 + cx]
            pal = BRIGHT if attr & 0x40 else PALETTE
            ink, paper = pal[attr & 7], pal[(attr >> 3) & 7]
            byte = memory[row + cx]
            for b in range(8):
                px[cx * 8 + b, y] = ink if byte & (0x80 >> b) else paper
    img.resize((512, 384), Image.NEAREST).save(path)


def original():
    """The original game from Games/Rebelstar1P.Z80, with the 48K ROM and its interrupts."""
    from skoolkit.snapshot import Snapshot
    import skoolkit
    snap = Snapshot.get(os.path.join(ROOT, 'Games', 'Rebelstar1P.Z80'))
    memory = bytearray(65536)
    memory[:0x4000] = open(os.path.join(os.path.dirname(skoolkit.__file__), 'resources', '48.rom'), 'rb').read()
    memory[0x4000:] = bytes(snap.memory[0x4000:0x10000])
    registers = {r.upper(): getattr(snap, r) for r in ('a', 'f', 'bc', 'de', 'hl', 'ix', 'iy', 'sp', 'pc', 'i', 'r')}
    registers.update({'^AF': snap.a2 * 256 + snap.f2, '^BC': snap.bc2, '^DE': snap.de2, '^HL': snap.hl2})
    return CSimulator(memory, registers, {'im': snap.im, 'iff': snap.iff1}), True


def snapshot48k(path):
    """The 48K build's snapshot, with the 48K ROM, interrupts off."""
    from skoolkit.snapshot import Snapshot
    import skoolkit
    snap = Snapshot.get(path)
    memory = bytearray(65536)
    memory[:0x4000] = open(os.path.join(os.path.dirname(skoolkit.__file__), 'resources', '48.rom'), 'rb').read()
    memory[0x4000:] = bytes(snap.memory[0x4000:0x10000])
    return CSimulator(memory, {'PC': snap.pc, 'SP': snap.sp, 'IY': snap.iy}, {'im': 1, 'iff': 0})


def main(steps):
    global IMAGE, SHOTS
    if steps and steps[0] == '--image':
        SHOTS = steps[1]
        IMAGE = os.path.join(steps[1], 'RebelstarAllRam.bin')
        steps = steps[2:]
    if steps and steps[0] == '--original':
        sim, interrupts = original()
        steps = steps[1:]
    elif os.path.exists(IMAGE):
        sim, interrupts = CSimulator(bytearray(open(IMAGE, 'rb').read()), {'PC': ORG, 'SP': 0x0000}), False
    else:
        sim, interrupts = snapshot48k(os.path.join(SHOTS, 'Rebelstar.sna')), False
    keyboard = Keyboard()
    sim.set_tracer(keyboard)
    total = 0
    for step in steps:
        kind, _, rest = step.partition(':')
        if kind == 'run':
            n = int(rest)
            sim.trace(sim.registers[24], 0x10000, n, 0, interrupts, None, None, None, None, None)
            total += n
        elif kind == 'key':
            k, _, n = rest.rpartition(':')
            keyboard.held = {k.upper()}
            sim.trace(sim.registers[24], 0x10000, int(n), 0, interrupts, None, None, None, None, None)
            keyboard.held = set()
            total += int(n)
        elif kind == 'shot':
            path = os.path.join(SHOTS, ('original-' if interrupts else '') + rest + '.png')
            screenshot(sim.memory, path)
            print('wrote', path)
        else:
            sys.exit('unknown step ' + step)
        print('%-24s PC=$%04X SP=$%04X after %d instructions' % (step, sim.registers[24], sim.registers[12], total))


if __name__ == '__main__':
    main(sys.argv[1:] or ['run:3000000', 'shot:prompt'])
