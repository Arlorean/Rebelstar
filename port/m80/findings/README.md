# What porting a whole game says about M80

Rebelstar, ported to M80 by area, compiles as one 2,900-line program with the
installed `m80` (0.3.0) and runs: the difficulty prompt, deployment, the
human turn (select, move, fire mode, aimed shot), and the computer's turn,
checked against the original in the same simulator. It does **not** fit a
48K Spectrum, and that is the headline finding.

The per-area files beside this one have the reproductions, workarounds and
listings; this file ranks them by what they cost a real program.

## Since then

M80 took up every item below (its ADRs 0201–0218), measured on this port
with the installed `m80`:

| | at 0.3.0 | now |
| --- | ---: | ---: |
| all-RAM build, code and placed data | 27,510 bytes | 21,832 bytes |
| 48K layout, fastest configuration | 8,655 bytes over | 3,067 over |
| 48K layout, smallest the size objective finds | 7,323 bytes over | 2,655 over |
| static slots for locals | 805, 1,052 bytes | 242, 342 bytes |
| `JP cc` / `JR cc` / `RET cc` | 482 / 100 / 0 | 24 / 467 / 83 |
| `ADD HL,DE` / `(IY+d)` | 331 / 0 | 211 / 203 |

- `&&` and `||` in a condition are branches, no bigger than nested `if`s
  (ADRs 0209, 0210); the right operand sees the left's refinement.
- Every branch that reaches is a `JR`, decided after layout; an early
  return is `RET cc` (0211, 0212).
- Values are placed in registers at once where the search's budget ran out,
  wait on the stack with `PUSH`/`POP` where their accesses nest, and a byte
  argument may arrive in `D` (0213, 0214, 0216). Where accesses do not nest,
  a static slot measured cheaper than an IX frame, which is a lever,
  `local.place=stack` (0215).
- A record pointer lives in IY (the port starts with `di` and never
  returns, so the ROM's interrupt handler cannot run) and a field is
  `(IY+d)` (0217, 0218).
- A pinned initializer is in the image, code flows around pins, and a
  program that does not fit trades time for bytes, cheapest first, and
  says how far over it is (0205–0207).
- Character literals, `budget` and `target` as names, the whole-array loop,
  type-checking uncalled functions and path handling are fixed
  (0201–0204). The absolute-path exit printed its message on standard
  error; it was never silent.
- **It now fits a 48K Spectrum**, 42,166 bytes from `$5B00` to `$FFB5`,
  and the 54-byte stack M80 computes (its ADR 0219) at `$FFCA`, 20 bytes
  to spare. The compiler was not the last step: the build stopped
  keeping the original's memory map. The tables are no longer pinned at
  their own addresses, so the compiler places them; the program starts
  at `$5B00`, since it never returns to BASIC and needs nothing of the
  system variables; the generator leaves out the tables the port never
  names (the two the original leaves unused among them) and the entries
  it can never index (unit 255, objects 174-175, characters past `y`,
  the held-object sprites of every row but the Raiders', AI group 5, the
  first opportunity-fire buffer, which only the original's addressing
  skipped). Two places in the port relied on tables being adjacent
  (`CharacterBase`, from the end of `ScreenRowAddresses`; the
  Operatives' opportunity-fire buffer, which was `Units`) and now say so.
  About 1 KB more is removable by the generator alone (unused tiles and
  names, packed text) and about 6 KB more with code changes (map cells
  by type, tiles as shared 8x8 cells, constant unit fields); see the
  data review below.
- **Then 41,655 bytes, to `$FDB6`**, with the 50-byte stack at `$FFCE`
  and 535 bytes to spare, after [compact-code-plan.md](compact-code-plan.md):
  M80's ADRs 0225–0237 took the port from 42,166 to 41,854 bytes, and
  the port's own changes to 41,639, before the `cellRecord` fix spent
  126 of them; ADRs 0238–0242, from `drawCharacter`'s remaining gap,
  took it to 41,655.

  | Step | Port (bytes) |
  | --- | ---: |
  | 0225: a bitwise byte the constant forces is a load | 42,166 → 42,159 |
  | 0226: a page step is `INC`/`DEC` of the high byte | → 42,142 |
  | 0227: a `repeat` counter in `B` where that measures cheaper | → 42,118 |
  | 0228: register pins, `@R` (the port pins nothing) | 42,118 |
  | 0229: a loop's two pointers in `HL` and `DE` | → 42,079 |
  | 0230: a word's bits read from what built it | 42,079 |
  | 0231: a once-defined byte copy is its value | → 42,036 |
  | 0232: CSE across dominating blocks; one spelling of a shifted byte | → 42,027 |
  | 0233: a left shift is a rotate where shorter | → 42,025 |
  | 0234: a branched-on `bit` result in carry | → 41,981 |
  | 0235: a tail call to the next function falls through | → 41,949 |
  | 0236: an `asm` label at any indentation | 41,949 |
  | 0237: inlining only where the program is no larger | → 41,854 |
  | `drawCharacter` reads `u5` column and row; 36 unread variables gone | → 41,783 |
  | `drawTile` sets the cursor once and steps it | → 41,771 |
  | the current unit's record indexed through the global | → 41,639 |
  | `placeUnit` and `findCover` read the floor under objects | → 41,765 |
  | 0238: a pointer's low byte survives a page step | → 41,758 |
  | 0239: a byte kept across a loop offered a free register | 41,758 |
  | 0240: `LD (DE),A` where `DE` went through `HL` | → 41,721 |
  | 0241: a constant loaded where it is copied | → 41,681 |
  | 0242: a byte copied direct, not through a dead register | → 41,655 |

  `drawCharacter` is 70 bytes and 612 T, from 135 and 1,372 T; the
  hand-written target is 51. What is left there: the row kept in a slot
  across the loop, where `C` would need `BC` saved round the glyph's add,
  which the model scores dearer; the position loaded into `HL` and
  shuffled rather than into `BC`; the glyph built after the screen address,
  so its add goes through `PUSH`/`POP`; and the `u5` masks.
- **Measured and not kept.** Splitting
  `ScreenCharacterPositionToWriteToXY` into byte globals `CursorX` and
  `CursorRow`, and its line-start partner likewise, made the port 207
  bytes larger to save 5 in `drawCharacter`: a constant `$XXYY` store is
  `LD HL,nn / LD (nn),HL`, 6 bytes, and two byte stores are 10, at every
  one of some 40 writers, and every `at` parameter splits too. Range types
  on the view coordinates are refused without a mask at each move, since
  the moves compare with `ScreenMaxCoord`, a variable. The unit record
  pinned `@IX`, as the original kept it, is 82 bytes larger than leaving
  it unpinned, and `@IY` 532, because the compiler's own `IY` use
  (198 `(IY+d)` accesses) is worth more than any one fixed pointer.
  `drawViewInOrder` with stride variables was 149 bytes to its 122.
- **The `cellRecord` bug is fixed.** The original's `placeUnit` (`$9EB6`)
  and `findCover` (`$6B53`) pass `$880C` whatever the square holds; an
  object id reads past `MapCells` into `FloorObjects`, a unit id further.
  Moving onto objects and the menu already resolve an object to the floor
  under it, and a unit to the square being taken, so now both do:
  `floorUnder (x, y)` reads an object square's `FloorUnder`, and
  `findCover` scores a square another unit stands on `$FF`.
- Still open: constant folding through calls (item 6), and the
  random-number seed, which reads `R`, so unit positions move whenever the
  code changes.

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
need 27 KB where the original had 18.3 KB, so the port was built for a 64K
all-RAM machine and run in SkoolKit's simulator, until it fitted (above).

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

## Data review

What else in the game's data could go, measured from the snapshot against
what the port reads. Not done yet; the build fits without it.

| Change | Bytes | Needs |
| --- | ---: | --- |
| Tiles: 17 never referenced, 2 duplicates, a 15-byte tail | 623 | the generator (rewrite the tile addresses it stores) |
| Text: 19 names never shown, the rest packed with shared substrings | 444 | the generator (rewrite the (address, length) entries) |
| Map cells: 43 distinct records of 142, as an index and a type table | ~850 | `cellRecord` |
| Tiles as four indices into 534 distinct 8x8 cells of 732 | ~800 | `drawTile` |
| Unit fields constant per class (11 of 40) in a class table | ~540 | every reader of those fields |
| A run of spaces as one byte in text | ~520 | `displayText` |
| Fire-mode graphics from a rule, not a table | ~500 | the fire-mode drawing |
| Floor objects: at most 103 can exist, not 200 | 480 | three loops |

Two things it found in the port: `SoundA66B`'s five tones run two bytes
past the block the control file gives it, which the generator now
includes; and `cellRecord` is called with unit and object ids from
`findCover` and `placeUnit`, which index past the end of `MapCells` and
read whatever the compiler placed after it (the original read `$F99C`
on, `FloorObjects`). That one is fixed (*Since then*).
