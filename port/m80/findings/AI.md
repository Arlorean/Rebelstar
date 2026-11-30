# Findings: the AI area

`game/AI.m80`, compiled alone with the other areas' API stubs (installed
`m80` 0.3.0). The area's code is **2,678 bytes** (27 functions) against the
original's **1,901**; it was 3,318 before the source was rewritten around
finding 1.

## 1. `&&` in a condition materializes a byte, then tests it

```m80
var L : u8[4] @ $C000
var hit : u8 = 0
fun both (a: u8, b: u8) =
    if (L[0] == a) && (L[1] == b) then hit = 1
fun nested (a: u8, b: u8) =
    if L[0] == a then
        if L[1] == b then hit = 1
```

`both` is **34 bytes**, `nested` **18**. `both` computes each comparison into
`A` as 0 or 1 (`LD A,0 / JR NZ / INC A`), moves it through `E`, and tests it
with `OR A` before branching. Expected: a condition is compiled to jumps, so
`&&` is the nested form. `||` does the same. **Workaround:** every condition in
`AI.m80` is nested `if`s, which cost 640 bytes less over the area. The source
is worse for it: `if candidate then` flags replace `||`.

## 2. Locals live in static slots even where registers are free

`sortTriples` (a leaf loop, no calls) keeps its counters `pass`, `k` and `i`
in memory and reloads them at each use, and spills `p[0]` to a slot between
loading it and comparing it:

```
LD    A,(DE)
LD    (sortTriples.v14),A
LD    A,(BC)
LD    C,A
LD    A,(sortTriples.v14)
CP    C
```

`findCover` stores the one value `cy` into two slots (`findCover.v0` and
`.v1`) and the one value `cx` into two more, then reloads them from both. A
`let` copied from a global becomes two homes, not one.

## 3. Indexing a pointer re-adds the base every time

`a[i]` with `a: &u8` and `i: 0..2` is `LD L,i / LD H,0 / ADD HL,base` for each
access, where the loop could step one pointer. The swap in `sortTriples` is
three such adds per byte.

## 4. `JP` where `JR` reaches

Short forward branches are `JP cc` (3 bytes) though the target is within
range: `JP NC,sortTriples.endif` skips $4D bytes, `JP Z,findCover.endif`
$22. About one byte per branch.

## 5. `target` is a reserved word

`fun canSee (..., target: u8)` fails with `expected a name, found target`.
The word is reserved for the build's `target` declaration; the message could
say it is reserved.
