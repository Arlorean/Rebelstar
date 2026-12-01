# Plan: closer to the original's code, and register pins

Started 2026-12-01. The goal is code as close to the original's size as
M80 can get, or smaller. It is not a byte-for-byte copy. The plan has two
parts: fix the port's own sources where they cost bytes, and add the
compiler steps and the `@register` syntax that the comparison below showed
are missing.

## Where things stand

- **Rebelstar** (this repo, `main`): the port fits a 48K Spectrum.
  - Code and data: `$5B00`–`$FFB5`, 42,166 bytes.
  - Stack: 54 bytes at `$FFCA`, leaving 20 bytes free.
  - To build and run, see `port/m80/README.md`:
    `dotnet run tools/gen_m80_data.cs`, `dotnet run tools/build_m80_port.cs`,
    then `m80 run build/port/RebelstarM80.tap until:$5B00 run:100 shot:prompt key:8:5 run:1500 shot:round -o build/port`.
- **M80**: `../M80_assembler/M80`, `main` at 39de680.
  - 3,752 checks: `dotnet run --project tests/M80.Tests -c Release`.
  - M80.External's 498 checks and the seven benchmarks:
    `dotnet run --project tests/M80.External.Tests -c Release` in `../M80_assembler/M80.External`.
    The baseline figures are in M80's `notes/tasks.md`.
  - The last ADR is 0223, so new ones start at **0224**.
  - Reinstall `m80` with `dotnet install.cs` in the M80 checkout after each merge.

## Rules

These come from the user, `CLAUDE.md` and memory.

- Commit and push straight to `main` in both repositories. No feature branches.
- No Claude or AI attribution anywhere, and no Co-Authored-By lines.
- M80: write the ADR file and its line in `notes/decisions.md` **before** the code.
  - Say in both places when a decision amends or supersedes an earlier ADR.
  - No comments in source. US English.
  - Tests go in `tests/M80.Tests`. Every optimization degrades to the baseline, never to a wrong answer.
  - Update the check counts in `CLAUDE.md` and `notes/tasks.md` once a step is merged.
- Use the installed `m80` and `../M80_assembler`. Never touch `M80_main` or `M80_emulator`.
- No `.sh` files. Tooling is cross-platform `.cs`.
- Never commit game data: `Games/*.Z80`, `Games/*.TAP`, `Games/*.z80`, `port/m80/game/generated/`.

## The evidence: `drawCharacter`

| Version | Bytes | Time |
| --- | ---: | ---: |
| Original, `$82F2` | 62, plus a 48-byte row table at `$82C2` | ~634 T |
| Port, in the game build | 135 | 1,372 T |
| Port's source compiled alone (`a.m80` below) | 117 | 1,272 T |
| Same with byte types and ranges (`b.m80` below) | 121 | 1,430 T |
| Hand-written target | **51**, no table | **~510 T** |

The target takes `c @A` and keeps no registers for its caller, because
the whole program shows none needs them:

```
  LD L,A / LD H,0 / ADD HL,HL x3 / LD DE,(ptr) / ADD HL,DE   ; HL = glyph
  LD BC,(pos)                                                ; B = x, C = row
  LD A,C / AND $18 / OR $40 / LD D,A
  LD A,C / RRCA x3 / AND $E0 / OR B / LD E,A                 ; DE = screen
  LD B,8
loop: LD A,(HL) / LD (DE),A / INC D / INC HL / DJNZ loop
  LD A,C / RRCA x3 / AND 3 / OR $58 / LD D,A                 ; E is still the column
  LD A,(attr) / LD (DE),A / RET
```

Put these in a scratch folder as a regression figure. Compile with
`m80 a.m80 -o a`; the function's byte count is on its line in `a.lst`.

`common.inc`, followed by one of the two bodies, makes `a.m80` and `b.m80`:

```
const Pixels     : u8[6144] @ $4000
const Attributes : u8[768]  @ $5800
var Font : u8[8] = [ 1; 2; 3; 4; 5; 6; 7; 8 ]
var DrawBitmapPointer : &u8 = Font
var ScreenCharacterPositionToWriteToXY : u16 = 5132
var DrawColorAttribute : u8 = 68
var Ch : u8 = 65

fun main () =
    asm di
    while true do
        drawCharacter (Ch)
        ScreenCharacterPositionToWriteToXY = ScreenCharacterPositionToWriteToXY + 1
        drawCharacter (Ch + 1)
```

`a.m80`, the port's own body:

```
fun drawCharacter (c: u8) =
    let x = u8 (ScreenCharacterPositionToWriteToXY >> 8)
    let row : u16 = u8 (ScreenCharacterPositionToWriteToXY)
    var screen : &u8 = Pixels + ((row & $18) << 8) + ((row & 7) << 5) + x
    var glyph : &u8 = DrawBitmapPointer + (u16 (c) << 3)
    repeat 8 do
        screen[0] = glyph[0]
        glyph = glyph + 1
        screen = screen + 256
    let attribute : &u8 = Attributes + (row << 5) + x
    attribute[0] = DrawColorAttribute
```

`b.m80`, with byte types. The masks stand in for ranges that should come
from the globals' types, and M80 has no `%`:

```
fun drawCharacter (c: u8) =
    let x : 0..31 = u8 (ScreenCharacterPositionToWriteToXY >> 8) & 31
    let row : 0..15 = u8 (ScreenCharacterPositionToWriteToXY) & 15
    var glyph : &u8 = DrawBitmapPointer + (u16 (c) << 3)
    var screen : &u8 = Pixels + (u16 (row & $18) << 8) + u16 (((row & 7) << 5) | x)
    repeat 8 do
        screen[0] = glyph[0]
        glyph = glyph + 1
        screen = screen + 256
    let attribute : &u8 = Attributes + (u16 (row) << 5) + x
    attribute[0] = DrawColorAttribute
```

What `b` still does wrong, from its listing:

- `glyph` is reloaded from a static slot twice per pass, and HL is used as a copy of DE.
- `screen + 256` is `ADD A,$00 / ADC A,$01`.
- x and row go to static slots although C is free.
- The screen pointer is built as H with `L=0`, then `ADD HL,DE` with `PUSH`/`POP`.
- The attribute's low byte is recomputed.
- The position is loaded as `LD HL,(nn)` and split with `PUSH`/`POP`.
- `(v & 7) << 5` is `AND 7` plus five `ADD A,A`.

## Steps

Do them in this order: each step is measured before the next starts. For
every step:

1. Write the ADR.
2. Write the code, with tests that also break it (the repository's habit
   of "broken N ways").
3. Check that the M80 suite passes, and that M80.External passes with no
   benchmark larger. Record T either way.
4. Rebuild Rebelstar and run the `m80 run` line above. The `prompt` and
   `round` screens must match the baseline's. A port that compiles but no
   longer reaches the same screens is a miscompile, and must be found.
5. Record `drawCharacter`'s `a` and `b` figures and the Rebelstar total
   in the ADR's register line.
6. Commit and push, then reinstall `m80`.

### M80

1. **0224: a 16-bit bitwise constant byte that forces its result is a load.**
   - In `genBitwise16Imm` (`src/M80.Z80.Generation/Generator.fs`), `half` already skips a byte that changes nothing (`AND $FF`, `OR $00`).
   - Add the bytes that force the result: `AND $00` is `LD r,0`, and `OR $FF` is `LD r,$FF`.
   - Where the destination already holds that byte, emit nothing.
   - Check other paths that write the same `LD A,r / AND $00 / LD r,A` pattern.
2. **0225: a 16-bit add or subtract of a constant whose low byte is 0 touches only the high byte.**
   - In `inPlace16`, the `_, Const k` arm goes through `viaA` with an `ADD A,$00`.
   - Make it `INC hi`/`DEC hi` for a high byte of 1 to 3, else `LD A,hi / ADD A,kh / LD hi,A`.
   - Find and fix the same thing on the paths that are not in place.
3. **0226: `repeat n` with n at most 256 always counts in B.** Amends ADR 0032.
   - The counter's home is B. Any other value homed in B moves.
   - Where the body clobbers B (a call, an inner loop, `asm`), B is saved around exactly that with `PUSH BC`/`POP BC`. A nested `repeat` is the outer saving B around the inner loop.
   - The loop is `DJNZ` where it reaches, and `DEC B / JP NZ` otherwise.
   - Measure that a memory counter never wins. If it ever does on a benchmark, say so in the ADR.
4. **0227: register pins, `@R`, on parameters, locals and globals.**
   - The syntax is `fun f (c: u8 @A, p: &u8 @HL)`, `var n : u8 @B`, `let k @C = ...`, `var CurrentUnit : &Unit @IX` and `var Mode : u8 @IXL`.
   - Accept every nameable register: `A B C D E H L`, `BC DE HL`, `IX IY`, `IXH IXL IYH IYL`.
   - The type's size must equal the register's width. Report an error otherwise.
   - A pinned parameter is the calling convention for that argument.
   - A pinned local owns its register over its live range. The compiler saves it around anything that clobbers it, and an `asm` block that writes it is an error found through `Effects`.
   - A pinned global owns its register for the whole program, and nothing else is allocated there.
     - It overrides ADR 0111, which puts byte globals in IX's halves.
     - It overrides ADR 0218, which gives IY to record pointers.
     - It must not take SP. ADR 0219 reserves the stack.
     - `main`'s entry loads its initial value.
   - Update `notes/language-spec.md` (section 9 already calls `@` the placement operator) and the editor grammars in `editors/` if they list syntax.
   - The `@` here is distinct from `@name` splices inside `asm` and from `@cycles`. Make sure the lexer and parser keep them apart.
5. **0228: a loop's two pointers are homed in HL and DE.**
   - Find why `b.m80`'s `glyph` went to a static slot with HL free in the loop.
   - A pointer used for a load and a pointer used for a store in the same loop should get HL and DE, with `LD A,(HL) / LD (DE),A`, or `LD A,(DE) / LD (HL),A`.
   - This is the largest single item: about 13 bytes, and ~70 T per pass, in `drawCharacter` alone.
6. **0229: a pinned address is a known constant when splitting a pointer into bytes.**
   - In `src/M80.IR/Optimizer.fs`, `byteSplit`'s `setOfVal` reads `AddrOf _` as `0..$FFFF`.
   - A pinned object's address is one value. Read it as that, so that `Pixels + (hi << 8) + lo` with disjoint bits is split into `LD D,a / LD E,b`.
   - Check ADR 0190's carry-free `Add` becoming an `Or` over the same.
7. **0230: a small value stays in a free register rather than a static slot.**
   - In `b.m80`, x and row go to slots `v4`/`v8` although C is free across the loop.
   - Find why allocation spills there, and fix the case where a register is free over the whole live range.
8. **0231: byte-level value numbering.**
   - The attribute's low byte equals the screen pointer's low byte, which the loop never changes (`+ 256` writes only the high byte).
   - Find the byte that already holds it, so x is not needed after the loop.
   - This is the hardest item. Scope it to forward knowledge within a function, which is the same analysis as ADR 0186's "a register already holding its byte", extended from loads to computed bytes.
9. **0232: `(v & m) << k` is a rotate and a mask when that is shorter.**
   - `AND 7` plus five `ADD A,A` (7 bytes) becomes `RRCA x3 / AND $E0` (5 bytes).
   - The general rule: rotate left by k, or right by 8 − k when that is fewer, then mask with `(m << k) & $FF`.
10. **0233: a `bit` result is returned in a flag.**
    - A `: bit` result today is `LD A,1`/`XOR A` in the function and `OR A` at every call site.
    - Return it in carry (or Z) where the Z80 half finds that cheaper, and let `: bit @Carry` / `@Z` pin it, as 0227's syntax.
    - This is a Z80-half calling-convention decision. MIR stays without flags.
    - Rotate-through-carry and `ADC`/`SBC` chains stay library `asm` and are **not** part of this.
11. **0234: a tail call to the function placed next falls through.**
    - The port has 73 unconditional jumps that are tail calls into another function: 55 `JP` and 18 `JR`.
    - Order the layout so that a function follows a tail caller where it can, and delete the jump. That is up to about 200 bytes.
    - Respect pins (ADR 0206) and `@cycles` code.

Wherever a step finds that the current behavior was deliberate and
measured (the ADRs often say so), record why in the ADR instead of forcing
the change.

### The port (Rebelstar)

Do these after step 4, so pins exist, and measure each one.

1. **Retype the position globals.**
   - Split `ScreenCharacterPositionToWriteToXY` (a `u16` of x and row) into two byte globals with ranges, such as `CursorX : 0..31` and `CursorRow : 0..23`.
   - Update every reader and writer (Display, Player, Objects and others: grep for it).
   - Then go through `port/m80/game` for other `u16`s that hold a byte, and for globals whose range is known (view coordinates, cursor, counts). Give them range types so the compiler can drop masks and high bytes.
   - Re-run `gen_m80_data.cs`'s variable output only if needed: `core/Variables.m80` is owned by the port.
2. **`drawCharacter` and the other hot drawing routines** (`drawTile`, `drawViewInOrder`): rewrite them as byte arithmetic in the shape the target above has, and measure against 51 bytes.
3. **Pins where they pay.** Try a global `@IX` pointer for the unit record (`unitRecord`) that the original kept in IX. Earlier the saving was estimated at 100–250 bytes. Measure it against ADR 0218's IY use.
4. **Fix the open bug.** `cellRecord` is called with unit and object ids from `findCover` and `placeUnit`, and reads past the end of `MapCells`; the original read `FloorObjects` at `$F99C`. Find what the original meant and do that.
5. **Update the findings.**
   - `port/m80/findings/README.md`, *Since then*: the new totals, and what each ADR saved on the port.
   - `port/m80/README.md`: the memory map figures (code end, bytes free).

Not in this plan: the data savings in the findings' *Data review* table.

## The report at the end

List:

- each ADR, its commit, and what it saved on the seven benchmarks, on `drawCharacter` (`a` and `b`) and on Rebelstar's total;
- the check counts before and after;
- anything not done, and why.
