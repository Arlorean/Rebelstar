"""Call routines of the original game in a Z80 simulator (SkoolKit's).

Lets the rules documentation be *checked against the real code*, and gives a
future port (M80 or otherwise) an oracle to compare its routines with.

    from z80call import Game
    g = Game()                       # fresh copy of the snapshot + 48K ROM
    g.rng = [30, 10]                 # values returned by GetRandomNumberIn_A ($7A48)
    g.poke(0x813C, 85)
    regs = g.call(0x81E9, HL=0)      # returns final register dict
    g.peek16(0x823C)

GetRandomNumberIn_A is replaced by a stub that returns the queued values in
order (it raises if the queue runs out), so results are deterministic.
"""
import os

import rslib
from skoolkit.simulator import Simulator

ROM = os.path.join(os.path.dirname(__import__('skoolkit').__file__), 'resources', '48.rom')
RNG_ENTRY = 0x7A48
STUB = 0xFF00          # unused RAM (>$FA00 is zero in the snapshot)
QUEUE_PTR = 0xFF20
QUEUE = 0xFF22
RETURN_TRAP = 0xFFF0

REG = {'A': 0, 'F': 1, 'B': 2, 'C': 3, 'D': 4, 'E': 5, 'H': 6, 'L': 7,
       'IXh': 8, 'IXl': 9, 'IYh': 10, 'IYl': 11, 'SP': 12, 'PC': 24, 'T': 25}


class RngExhausted(Exception):
    pass


class Timeout(Exception):
    pass


class Game:
    def __init__(self):
        self.mem = rslib.load_ram()
        with open(ROM, 'rb') as f:
            self.mem[0:0x4000] = f.read()
        # RNG stub:  PUSH HL / LD HL,(QUEUE_PTR) / LD A,(HL) / INC HL /
        #            LD (QUEUE_PTR),HL / POP HL / RET
        stub = [0xE5, 0x2A, QUEUE_PTR & 255, QUEUE_PTR >> 8, 0x7E, 0x23,
                0x22, QUEUE_PTR & 255, QUEUE_PTR >> 8, 0xE1, 0xC9]
        self.mem[STUB:STUB + len(stub)] = bytes(stub)
        self.mem[RNG_ENTRY:RNG_ENTRY + 3] = bytes([0xC3, STUB & 255, STUB >> 8])
        self.rng = []

    # memory helpers
    def peek(self, a):
        return self.mem[a]

    def peek16(self, a):
        return self.mem[a] | self.mem[a + 1] << 8

    def poke(self, a, *vals):
        for i, v in enumerate(vals):
            self.mem[a + i] = v & 255

    def poke16(self, a, v):
        self.poke(a, v & 255, v >> 8)

    def call(self, addr, limit=2_000_000, **regs):
        q = list(self.rng)
        if len(q) > 200:
            raise ValueError('rng queue too long')
        self.mem[QUEUE:QUEUE + len(q) + 1] = bytes(q + [0])
        self.poke16(QUEUE_PTR, QUEUE)
        r = {'SP': 0xFE00, 'PC': addr}
        r.update(regs)        # A, B, HL, DE, IX, IY ... as SkoolKit accepts them
        sim = Simulator(self.mem, r)
        sp = sim.registers[12] - 2
        sim.registers[12] = sp
        self.mem[sp] = RETURN_TRAP & 255
        self.mem[sp + 1] = RETURN_TRAP >> 8
        n = 0
        regs_ = sim.registers
        while regs_[24] != RETURN_TRAP:
            if regs_[24] == STUB:
                used = self.peek16(QUEUE_PTR) - QUEUE
                if used >= len(q):
                    raise RngExhausted('RNG queue exhausted after %d values' % used)
            sim.run()
            n += 1
            if n > limit:
                raise Timeout('no return after %d instructions (PC=$%04X)' % (n, regs_[24]))
        self.rng_used = self.peek16(QUEUE_PTR) - QUEUE
        self.steps = n
        return {k: regs_[i] for k, i in REG.items()}

