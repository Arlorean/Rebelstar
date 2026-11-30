# Porting Rebelstar to M80

The goal is the whole game in **idiomatic M80** that compiles with the
installed `m80` and runs, so that a complete program shows how M80 reads
and where its compiler can improve. It need not be byte-for-byte the
original, and it may be larger or smaller.

The language is `../M80_assembler/M80/notes/language-spec.md`; the example
program closest to a game is `../M80_assembler/M80/examples/Dungeon/`.
Read the M80 sources there; do not edit that repository.

## Layout

```
port/m80/
  game/                     everything in the game build (compiled as one directory)
    core/Records.m80        record field offsets; unitRecord, objectRecord, cellRecord, mapSquare
    core/Machine.m80        Pixels, Attributes, keyScan, keyboard, beeper, refresh
    core/Variables.m80      the original's 1- and 2-byte variables, as `var`s (shared; see below)
    generated/Data.m80      the tables (gitignored; tools/gen_m80_data.cs), and pointerTo
    <Area>.m80              one file per area below
  stubs/api/<Area>.m80      the area's exports: final signatures, trivial bodies
  stubs/<Area>Main.m80      a main that calls the area's functions, for compiling it alone
  findings/<Area>.md        what the compiler got wrong or could do better
```

## Areas

| Area | File | Original addresses |
| --- | --- | --- |
| AI | `AI.m80` | $62A4-$6BF5 |
| Turns | `Turns.m80` | $607C-$62A3, $7532-$779B, $9D66-$9DB1, $9E63-$A086, $A0AC-$A30F; and `main` |
| FireLine | `FireLine.m80` | $7A1B-$8030 |
| FireMode | `FireMode.m80` | $8031-$82BE, $975A-$9D65, $A087-$A0AB |
| Display | `Display.m80` | $82BF-$8BE2, except the four lookups in core/Records.m80 |
| Player | `Player.m80` | $779C-$7A1A, $8BE3-$8F1A, $9653-$9759, $A442-$A5F2 |
| Objects | `Objects.m80` | $8F1B-$9652, $9DB2-$9E62, $A310-$A441, $A5F3-$A7AA |

`skool/Rebelstar1P.skool` (or `.asm`) is the annotated original; `Docs/` explains
the rules. `python tools/listing.py START END` prints a range with its labels.

## Conventions

- **One global module.** No `module` line; every name is global, so names must not collide.
- **Functions** are `lowerCamelCase`, named for what they do, and end their
  first line with the original's address: `fun applyHit (maxDamage: u8) =     // $7AA2`.
- **The original's routine boundaries may move.** Merge fall-through code,
  split a routine that others jump into the middle of, and turn flags into
  `bit` results. Keep behaviour.
- **Registers become parameters and results.** A becomes `u8`, HL or DE as an address becomes `&u8`,
  IX/IY as a record becomes `&u8` (`u[UnitAp]`), carry or zero as a result becomes `bit`.
  No recursion (M80 refuses call cycles), and no function values.
- **Memory.** Tables are arrays from `generated/Data.m80`: `Map`, `Units`,
  `Objects`, `MapCells`, `Tiles`, `ElementGraphics`, `Font`, ... and the
  placed ones (`TextMessages`, `AIRouteTable`, `SoundMovement`, ...). An
  address the original stored in a table (a tile address, a text pointer)
  becomes a pointer with `pointerTo (address)`. Never use an absolute
  address for data: the placed arrays are not where they were.
- **Variables** are in `core/Variables.m80`, named from the analysis. An area owns
  the variables in its address range and may change their type (for example to
  `&u8` with an initializer such as `= Units`, or a narrower range) with a
  careful Edit; do not rename or delete them, and add new ones in your own file.
- **`asm` only where M80 cannot say it**: `OUT`/`IN` and timing loops in
  sound, `LD A,R`, a ROM call (use core/Machine.m80). Everything else is M80.
- **Interrupts are off** for the whole program (`main` starts with `asm di`);
  FRAMES does not count. Use `refresh ()` where the original read R.
- **Comments** sparingly: what the code cannot say.
- **Size.** Code and placed data must end below $A7AB, about 12 KB for all
  code. Prefer a call to a copy; do not unroll.

## Phase 1: the API

Write `stubs/api/<Area>.m80`: every function your area exports (the list you
were given), with its final signature, its address comment, a one-line
description, and a trivial body (`false`, `0`, `Units`, or nothing). Other
areas compile against these files, so change a signature only by telling
the integrator.

## Phase 2: the port

Write `game/<Area>.m80` and `stubs/<Area>Main.m80`, and compile alone, from the repo root:

```
mkdir -p build/check-<Area> && cd build/check-<Area>
m80 ../../port/m80/game/core ../../port/m80/game/generated ../../port/m80/game/<Area>.m80 \
    <every stubs/api/*.m80 except yours, as ../../port/m80/stubs/api/X.m80> \
    ../../port/m80/stubs/<Area>Main.m80 ../../../M80_assembler/M80/lib/math/Math.m80 -o <Area>
```

Paths must be relative (`m80` exits silently with an absolute `C:/` path).
The listing `<Area>.lst` shows the code and its size. Record compiler
problems in `findings/<Area>.md`: a minimal reproduction, what was expected,
and the workaround used. Do not work around a compiler bug silently.
