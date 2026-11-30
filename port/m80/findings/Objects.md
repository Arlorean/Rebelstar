# Findings: the Objects area

`game/Objects.m80`, compiled alone with the other areas' API stubs, installed
`m80` 0.3.0. **3,117 bytes of code for 2,180 bytes of the original** (1.43x),
after rewriting once for the code generator; the first, index-style version
was 3,782.

## 1. `&&` in a condition is materialised through memory

```m80
fun putAway (u: &u8, object: u8, ammo: u8) =
    var slot : &u8 = u + 21
    repeat 4 do
        if (slot[0] == object) && (slot[1] == ammo) then
            slot[0] = 0
            return
        slot = slot + 2
```

Each comparison is turned into 0/1 in `A` (`LD A,$00 / JR NZ / INC A`), stored
to a static slot, and reloaded and tested, about 25 bytes per `&&`. Nested
`if`s branch on the flags directly. **Workaround:** nested `if`s throughout;
this alone took about 300 bytes off the area.

## 2. A literal beside a small loop counter is refused

```m80
for k in 0..3 do
    let o = u[21 + k + k]      // error: no infix operator '+' accepts (21, u2)
```

`k` is a `u2`, so `21` takes that width and does not fit (ADR 0089). Record
fields are constants and slots are indexed by small counters, so this comes
up constantly. **Workaround:** a helper with a `u8` parameter, then walking a
pointer instead.

## 3. Copies that are never read

```
CALL  keyboard
LD    (pickupObject.v12),A
LD    (pickupObject.v13),A      ; v12 and v13 hold the same value
LD    A,(pickupObject.v12)
```

A value bound once is stored to two slots (also `v34`/`v35` after
`topObjectOfPile ()`), and loop-invariant addresses computed before a loop are
copied again into further slots that are never read (`putAwayObjectInUse.v17`,
`.v18`).

## 4. Locals live in static slots

Pointer locals (`u`, a slot pointer) are kept in memory and reloaded with
`LD HL,(slot)` around every call, even in functions with free pairs. This is
most of the remaining size difference.

## 5. An early `return` is two jumps

```m80
if (u[UnitFlags] & 2) != 0 then return
```

becomes `JR Z,endif / JP end` and later `end: RET`, where `RET NZ` (or
`JP NZ,end`) is one instruction. Out-of-range `JP`s are also used where a `JR`
reaches.

## 6. A splice goes through a spare register

`asm ld b, @period` with `period` arriving in `A` emits `LD D,A / LD B,D`
rather than `LD B,A`.

## 7. Smaller things

- `target` cannot be a local's name (`error: expected a name, found target`);
  it is not in the language reference's reserved words.
- An `asm` label written at the `asm` keyword's indentation ends the block,
  with `error: expected the end of the block, found :`. Correct by the layout
  rule, but the message does not say why.
- `key < Key1 + 4` needs brackets (`'<' and '+' in one expression`): by
  design, and the message says what to do.
