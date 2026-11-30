# Findings: the Player area

`game/Player.m80` compiles alone with the installed `m80` (0.3.0). Its code is
about 3,056 bytes against the original's 2,095 for the same routines (+46%).
Most of the difference is the first three findings.

## 1. A record field is never read with IX/IY+d

`u[UnitTeam]`, with `u : &u8` a record pointer and the field a `const`, is

```
LD   DE,UnitTeam    ; 3
LD   HL,(f.v10)     ; 3  the pointer is reloaded from its slot every time
ADD  HL,DE          ; 1
LD   A,(HL)         ; 1
```

eight or nine bytes per field, where the original's `LD A,(IX+$12)` is three
and leaves the pointer in IX. Rebelstar reads unit, object and map-cell
records by field everywhere; `showUnitInfo` read ten fields of one record
for 10 x ~14 bytes before it was rewritten as a loop over two tables.
A record pointer used several times in a function is a natural candidate
for IX or IY with `(IX+d)` addressing.

## 2. A value is stored to two slots and read back at once

```m80
var element : u8 = square[0]
FireTargetMapCell = element
```

```
LD   A,(DE)
LD   (moveResult.v6),A
LD   (moveResult.v7),A
LD   A,(moveResult.v6)
LD   (FireTargetMapCell),A
```

The same shape follows every `let x = p[0]` that is used twice
(`showUnitInfo.v4`/`v5`, `moveResult.v20`/`v7`, `v36`/`v37`). A in hand is
stored twice and reloaded from the first copy.

## 3. Short-lived locals and arguments live in memory

`mapSquare (Data8BDD, SelectedUnitXYPosition)` with `SelectedUnitXYPosition`
in IXH compiles to

```
LD   A,(Data8BDD)
LD   (f.v0),A
LD   A,IXH
LD   E,A
LD   A,(f.v0)
CALL mapSquare
```

where `LD A,IXH / LD E,A / LD A,(Data8BDD)` needs no slot.

## 4. `i8 (x)` of a `u8` emits two instructions

`adjustUnitStat (u, UnitMoraleMax, i8 (random (20)))`: the cast is
`XOR $80 / SUB $80`, which changes no bit of an 8-bit value. A cast between
two one-byte types should cost nothing (spec section 4: "nothing when the
operand already fits").

## 5. A character literal is refused in an expression

`drawCharacter ('0' + n)`: `error: expected an expression, found a character
literal`. Spec section 8 shows `if c == 'A' then ...`. **Workaround:**
`const Digit0 = $30`.

## 6. `target` cannot name a local

`var target : u8 = square[0]` then `target = ...`: `error: expected a name, found
target`. The spec does not list `target` among the reserved words; the
message could say it is one. **Workaround:** `element`.

## 7. An early return in a one-armed `if` jumps twice

`if id < FirstUnit then return` is `CP FirstUnit / JP NC,endif / JP end`
rather than `JP C,end` (or `RET C` where nothing follows).
