"""Shared helpers for the Rebelstar disassembly tools.

- load_ram():       64K memory image from Games/Rebelstar1P.Z80 (ROM area zero-filled)
- load_analysis():  Spectrum Analyser JSON -> dicts keyed by absolute address
- disasm(ram, a):   (text, length) for the instruction at address a
"""
import json
import os
import re
from types import SimpleNamespace

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SNAPSHOT = os.path.join(ROOT, 'Games', 'Rebelstar1P.Z80')
ANALYSIS = os.path.join(ROOT, 'AnalysisJson', 'Rebelstar1P.json')


def load_ram(path=SNAPSHOT):
    from skoolkit.snapshot import Snapshot
    snap = Snapshot.get(path)
    ram = bytearray(65536)
    ram[0x4000:] = bytes(snap.memory[0x4000:0x10000])
    return ram


def page_base(page_id):
    # Spectrum Analyser numbers 1K pages; ids 32+ are the 48K RAM at $4000.
    return 0x4000 + (page_id - 32) * 0x400


def load_analysis(path=ANALYSIS):
    with open(path) as f:
        d = json.load(f)
    code, data, labels, blocks = {}, {}, {}, {}
    for p in d['Pages']:
        base = page_base(p['PageId'])
        for c in p.get('CodeInfo', []):
            code[base + c['Address']] = c
        for c in p.get('DataInfo', []):
            data[base + c['Address']] = c
        for c in p.get('LabelInfo', []):
            labels[base + c['Address']] = c
        for c in p.get('CommentBlocks', []):
            blocks[base + c['Address']] = c
    return SimpleNamespace(raw=d, code=code, data=data, labels=labels, blocks=blocks)


class _Instr:
    def __init__(self, address, operation, data):
        self.address, self.operation, self.bytes = address, operation, data


_DIS = None


def disasm(ram, addr):
    global _DIS
    from skoolkit.disassembler import Disassembler
    if _DIS is None or _DIS.snapshot is not ram:
        cfg = SimpleNamespace(asm_hex=True, asm_lower=False, defb_size=8, defm_size=66,
                              defw_size=1, handle_rst=False, wrap=False, opcodes='',
                              imaker=_Instr)
        _DIS = Disassembler(ram, cfg)
    ins = _DIS.disassemble(addr, addr + 1, 'h')[0]
    return ins.operation, len(ins.bytes)


# --- control flow ----------------------------------------------------------
_JP = re.compile(r'^(JP|JR|CALL|DJNZ)\s+(?:(NZ|Z|NC|C|PO|PE|P|M),)?\$?([0-9A-F]{4})$')


def flow(op):
    """Return (targets, falls_through) for an instruction text."""
    m = _JP.match(op)
    if m:
        kind, cond, tgt = m.groups()
        tgt = int(tgt, 16)
        if kind in ('CALL', 'DJNZ') or cond:
            return [tgt], True
        return [tgt], False
    if op in ('RET', 'RETI', 'RETN') or op.startswith('JP (') or op == 'HALT_':
        return [], False
    if op.startswith('RST'):
        return [], True
    return [], True
