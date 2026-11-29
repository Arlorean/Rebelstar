# Porting Rebelstar to M80

Status and plan for porting the game to [M80](../../M80_assembler/M80/README.md).

## What exists

| Step | State | How to check |
|---|---|---|
| Disassembly reassembles byte-for-byte with M80's assembler | done | `m80 skool …` (see the README) → `Rebelstar1P.asm assembles to the snapshot, byte for byte` |
| Python reference of the combat arithmetic, checked against the original routines in a Z80 simulator | done | `python tools/test_rules.py` |
| First M80 module, `port/m80/Rules.m80` (div8, divRound, chanceToHit, snapChance, scatterAxis) | done | `python tools/m80_rules_check.py` (runs `m80 --interpret` and compares with the reference) |
| Data tables exported as JSON (units, weapons, map cells, damage table, map) | see `tools/dump_tables.py` | `python tools/dump_tables.py --json build/tables.json` |

So there is a chain of evidence: **original Z80 code ⇔ `tools/rules.py` ⇔ M80
port**, and every routine ported can be added to it.

## Suggested order

1. **Data.** Generate M80 declarations for the tables from `build/tables.json`
   (unit records, weapon records, map-cell records, the damage table, the
   80×50 map, text, the AI zone/route tables). A port that does not need
   binary compatibility can use M80 structs (compiler-chosen layout); one
   that runs alongside the original code needs the original byte offsets.
2. **Pure rules** (no screen, no keyboard): the rest of combat (damage,
   morale, melee), movement cost, start-of-turn recovery
   ([turns.md](turns.md)), deployment, victory checks. Each gets a Python
   reference function and a simulator test against the original, then an
   M80 version checked against the reference, as `Rules.m80` is.
3. **The AI** ([ai.md](ai.md)) — pure logic over the map and unit tables,
   apart from the line-of-sight test.
4. **Line of fire.** Pixel-exact against the fire-mode graphics
   ([combat.md](combat.md#the-fire-line-7da9-7e55)). Either port the
   bitmaps and the pixel tracer, or accept a cell-based approximation
   (which changes the odds).
5. **Screen, menus, input, sound** last; they have no rules in them.

## Things in the original a port must decide about

* **8-bit arithmetic that is part of the rules.** The chance to hit, AP
  costs, AI zone scores and the scatter divisor are all computed in 8 bits.
  Most of it never overflows with the shipped data. The scatter divisor
  does, and it **hangs the game** ([combat.md](combat.md#scatter--9a7f-81e9));
  `Rules.scatterAxis` computes it in 16 bits.
* **Quirks** that change results: scatter rounds *up* when the remainder is
  small; `$8F04` always rounds up for divisor 255 (droids' stamina,
  [turns.md](turns.md)); AI proximity table off-by-ones ([ai.md](ai.md)).
  Reproduce or fix them deliberately, never by accident.
* **Random numbers** are not reproducible on the original (they depend on
  the R register), so there is no RNG sequence to match. Only the
  distributions matter.
* **Parameters live in memory.** Nearly every routine reads its inputs
  from fixed variables (e.g. `RandomNumberMax` at `$7A47`,
  `CurrentSelectedUnitStats` at `$93AA`) rather than registers. That fits
  M80's `extern … reads {…} writes {…}`, which takes no register arguments
  today, so a hybrid build that calls original routines from M80 code
  needs no calling convention for most of them.

## M80 findings from this first module

These came up while writing `Rules.m80` with the installed compiler:

1. **`u8{0..232} + 65` has type `u8`, so it wraps**, exactly as the
   original's 8-bit `ADD A,$41` does. That is M80's rule (ADR 0089: a
   literal takes the width beside it, and a wider sum is written
   `u16 (a) + 65`), not a defect. The cast gives a plain `u16`, though, so
   the sum's range `65..297` is not carried to `Math.div`, which wants a
   divisor it can prove non-zero; `scatterAxis` divides by repeated
   subtraction instead. A range carried through the widened sum would let
   the type system both accept the 16-bit version and reject the 8-bit one
   that hangs.
2. `lib/math/Math.m80` is not found automatically. It has to be passed on
   the command line (`m80 --interpret port/m80 …/lib/math/Math.m80`).
