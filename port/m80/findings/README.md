# What porting a whole game says about M80

Rebelstar, ported to M80 by area, compiles as one 2,900-line program with the
installed `m80` (0.3.0) and runs: the difficulty prompt, deployment, the
human turn (select, move, fire mode, aimed shot), and the computer's turn,
checked against the original in the same simulator. It does **not** fit a
48K Spectrum, and that is the headline finding.

The per-area files beside this one have the reproductions, workarounds and
listings; this file ranks them by what they cost a real program.

## Size

| Area | Original code (bytes) | M80 (bytes) | Ratio |
| --- | ---: | ---: | ---: |
| AI | 1,901 | 2,678 | 1.41 |
| Turns | ~1,500 | 1,948 | 1.30 |
| FireLine | ~1,360 | 2,027 | 1.49 |
| FireMode | 1,856 | 2,596 | 1.40 |
| Display | ~1,231 | 1,657 | 1.35 |
| Player | 2,095 | 3,059 | 1.46 |
| Objects | 2,180 | 3,117 | 1.43 |
| **Whole program** (one build) | **~13,000** | **19,929** in 226 functions | **~1.5** |

Each area was measured alone against stubs; the whole program is measured
in one build, where constant stubs no longer fold code away. The areas
had already rewritten their source to save space (`&&` as nested `if`s
saved 640 bytes in the AI alone), so this is after source-level effort.

On top of the code, **805 static slots for locals take 1,052 bytes**, and the
tables the original keeps below $A7AB take about 5 KB. Code and that data
need 27 KB where the original had 18.3 KB, so the port is built for a 64K
all-RAM machine and run in SkoolKit's simulator (see ../README.md).

## The improvements that would matter, in order

1. **Hold a record pointer in IX or IY and read fields as `(IX+d)`.** The
   game is records: units (40 bytes), objects, map cells. 251 field
   accesses in the source each compile to `LD DE,field / LD HL,(ptr) /
   ADD HL,DE / LD A,(HL)`, 8–10 bytes and ~34 T, where the original's
   `LD A,(IX+d)` is 3 bytes and 19 T. The listing has 331 `ADD HL,DE`.
   Estimated saving: 1.5 KB and a large share of the run time. Note that
   ADR 0111 gives IX's halves to one-byte globals, which competes for the
   same register.
2. **Keep locals in registers across calls, or in the stack, not in
   static slots.** Every area reports locals that live in memory slots
   even in leaf loops with registers free, values stored to two slots and
   read straight back, and pointers reloaded around every call. 805 slots,
   1,052 bytes of data, and a 3-byte load or store at most uses.
3. **Compile `&&` and `||` in a condition as branches.** Today each term
   becomes a 0/1 byte in a slot and is tested again: about 34 bytes per
   `&&` against 18 for nested `if`s. Programmers will write `&&`; the
   areas had to stop.
4. **`JR` where it reaches.** 482 conditional `JP` against 100 `JR`
   (ADR 0126 says a branch within reach is relative), and an early
   `return` in a one-armed `if` is an inverted branch plus a `JP` instead
   of `RET cc`. About 500 bytes.
5. **A size objective.** The search optimises modelled T-states only, and
   the default effort is spent before anything is measured; for a program
   that has to fit, there is no lever for bytes.
6. **Fold constant arguments through small functions.** `unitRecord (203)`
   and `Math.mul` with two constants are calls at run time.
7. **A chain of 16-bit range tests is large.** `pointerTo`, one
   `else if (a >= lo) && (a < hi)` per table, was 4,082 bytes for 73 arms
   (56 each). Reworked to five arms it is 230.

## Bugs found

- **A pinned array's initializer is dropped from the image**, silently
  (Integration 2). The tables are put into the snapshot by the build tool
  instead.
- **Code is placed over a pinned array**, silently (Integration 1).
- **`for p in A do p[0] = <non-constant>` is malformed MIR** for any array
  (Integration 6).
- **An absolute `C:/` path makes `m80` exit 2 with no message**
  (Integration 4).
- **Unreachable functions are not type-checked**, so an area compiled with
  stubs can hide errors until the whole program is built (Turns).

## Language friction

- **A character literal is refused in an expression or an array literal**,
  though the reference (section 8) shows `c == 'A'`. Every area used numeric
  codes.
- **`budget` and `target` are reserved words** the reference does not list,
  and the error does not say so.
- **A loop variable's width is its range**: `21 + k` with `k` from `0..3`
  is refused (the literal does not fit two bits), and `k + k` silently wraps
  at two bits. Every area that indexed record fields from a loop hit it.
- **A loop guard's refinement is lost through `&&`**, so a proven index is
  refused.
- An assignment cannot take a multi-line `if` expression, an unwanted
  result must be bound with `let`, and `+` beside a comparison needs
  brackets.
