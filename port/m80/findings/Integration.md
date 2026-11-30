# Findings: setting up the port

Found with the installed `m80` (0.3.0, built from M80_assembler at c11c2c9).

## 1. Code is placed over a pinned array, silently

```m80
var Blob : u8[4] @ $6010 = [ 1; 2; 3; 4 ]
var x : u8 = 0
fun a () = x = x + Blob[1]
fun main () =
    a ()
    a ()
```

`m80 Hole.m80 --org $6000` places `a` at $6010, on top of `Blob`. The
language reference (section 9, "A pin states three things") says a pin
colliding with the program's own layout is an error. **Workaround:** the
pinned tables are all above the end of the code, and
`tools/build_m80_port.cs` checks that the code ends below $A7AB.

## 2. A pinned array's initializer is not in the image

`var Units : u8[2240] @ $B608 = [ ... ]` compiles, but the `.tap`'s CODE
block stops at the end of the code: nothing is written at $B608. Section 9
says "A pin *with* an initializer emits image bytes at that address".
**Workaround:** the pinned tables are declared without initializers, and
the build tool puts the original's bytes into the snapshot and the tape.

## 3. A constant argument is not folded through a call

`unitRecord (203)`, a function of shifts and an add, is a `CALL` at run
time; `Math.mul` with two constant arguments is also called. Every record
lookup with a known id costs a call.

## 4. An absolute path exits with status 2 and prints nothing

`m80 C:/Users/.../Data.m80 ...` exits 2 with no message. The same files
given as relative paths compile. **Workaround:** the build runs `m80` with
relative paths.

## 6. A whole-array loop storing a non-constant value is malformed MIR

```m80
var A : u8[8] @ $C000
var x : u8 = 0
fun main () =
    for p in A do p[0] = x | 1
```

`error: the front end produced malformed MIR: main: has two blocks with the
same name; main:main.forin: branches to 'main.forinend', which is not a block
here`. It happens for any array length; storing a constant (`p[0] = 1`,
which becomes `LDIR`) compiles. **Workaround:** an index loop,
`for i in 0..n-1 do A[i] = ...`.

## 7. A one-byte argument is spilled before use

`mapSquare (x: u8, y: u8)` stores `x` to `mapSquare.v0` on entry and reloads it
for the final add, though no call intervenes.
