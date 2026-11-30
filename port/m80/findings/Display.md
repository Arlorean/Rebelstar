# Findings: Display ($82BF-$8BE2)

Installed `m80` 0.3.0. The area compiles to 1,657 bytes against about 1,231
for the original's code (+35%).

## 1. A character literal is refused in an expression

```m80
fun isSlash (c: u8) : bit = c == '/'
```

`error: expected an expression, found a character literal`. The language
reference, section 8, shows `if c == 'A' then ...`. **Workaround:** `$2F`.

## 2. `||` over comparisons materializes and spills every term

```m80
let north = (key == $1D) || (key == $15) || (key == $25)
```

Each comparison becomes `CP n / LD A,0 / JR NZ / INC A` to make a 0/1 value,
the partial result is stored to a slot and reloaded between terms, and the
`||` then tests that value with `OR A`. `checkMovementKey` written with four
such disjunctions was **419 bytes**; the same logic as an `if ... else if`
chain on the key is 142 (plus a 34-byte helper). A disjunction used only as
a condition could branch straight on the flags of each `CP`.

## 3. The high byte of a narrow value is masked, and the result discarded

In `drawCharacter`, `let row : u16 = u8 (...)` then `(row & $18) << 8` and
`(row & 7) << 5` each emit `LD A,H / AND $00`, whose result is never used
(H is overwritten next). The range of `row` (0..255) already says its high
byte is zero.

## 4. A loop's pointer lives in memory although HL is free

```m80
var screen : &u8 = ...
repeat 8 do
    screen[0] = glyph[0]
    glyph = glyph + 1
    screen = screen + 256
```

`screen` is loaded from and stored to `drawCharacter.v22` on every trip
(`LD HL,(v22)` twice, `LD (v22),HL` once) while the loop uses only DE, B and
A; `screen + 256` is `LD A,H / INC A / LD H,A` rather than `INC H`. The
original's loop is `LD A,(HL) / LD (DE),A / INC D / INC HL / DJNZ`: 5 bytes
and 33 T a row against 15 bytes and 101 T.

## 5. A constant multiplier needs the Math library

`p[MapWidth * row]` with `row : 0..10` is `no infix operator '*' accepts
(80, 0..10)` without `Math.m80`, and with it is a call. **Workaround:** a
pointer stepped by `MapWidth`.

## 6. Two near-identical loops cost almost as much as one with a flag

Merging `drawView` ($843C) and `drawViewByColumns` ($847A) into one function
with a `bit` parameter saved only 34 of 188 bytes: the `if byColumns` inside
the inner loop is tested every trip rather than the loop being chosen once.
