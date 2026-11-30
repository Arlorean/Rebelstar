# Findings: FireLine ($7A1B-$8030)

Installed `m80` 0.3.0. Sizes are from `build/check-FireLine/FireLine.lst`
(compiled against the other areas' API stubs).

**Size.** The area's functions are 2,027 bytes; the original's code for the
same range is about 1,360 bytes (data excluded): **+49%**. Nearly all of the
difference is the code generator's handling of locals and record fields, not
the source, which is shorter than the original's assembly.

## 1. Locals with a call in their live range live in static slots

`killUnit` (390 bytes) keeps its loop counters in memory: every iteration is
`LD A,(killUnit.v44) / CP $FE / ... / LD A,(killUnit.v44) / INC A / LD (killUnit.v44),A`.
In `random`, which calls `refresh ()` twice per iteration, six intermediate
sums each go to their own slot (`random.v5` ... `random.v17`) and are read
straight back. A value is stored to two slots at once (`LD (killUnit.v42),A`
/ `LD (killUnit.v43),A`; `LD (killUnit.v45),HL` / `LD (killUnit.v46),HL`)
and both are then read. The call is the only live-range split (as
`notes/tasks.md` records), and in game code almost every loop body calls.

## 2. A record pointer is never held in IX or IY

`u[UnitTeam]` on a `&u8` local is `LD DE,UnitTeam / LD HL,(slot) / ADD HL,DE
/ LD A,(HL)`, 34 T and 8 bytes, every time. The original holds the record in
IX and reads `LD A,(IX+$12)`, 19 T and 3 bytes. Rebelstar's code is built on
IX/IY records (units, objects, map cells); this one pattern is most of the
size difference.

## 3. `p[k]` with a constant `k` through a local copy of an array is computed

`let b : &u8 = T` then `b[7]` is `LD DE,T / LD HL,$0007 / ADD HL,DE`, where
`LD A,(T+7)` would do. Likewise `T + 32` in a comparison is computed at run
time rather than folded to the address constant `T+32`.

## 4. Address arithmetic that cancels is not cancelled

`Pixels + (row - $4000)` (`Pixels` pinned at $4000) emits `SBC HL,DE` with
DE = $4000 and then `ADD A,$40` into H: two operations that undo each other.

## 5. No `LD DE,(nn)` or `LD BC,(nn)`

Two 16-bit globals in one expression are `LD HL,(a) / LD (tmp),HL /
LD HL,(b) / EX DE,HL / LD HL,(tmp)` (`setUpFireLine`): 5 instructions and a
spill for what `LD DE,(b) / LD HL,(a)` does in 2. Globals compared and then
used are reloaded after the comparison.

## 6. Small things

- A `u8` to `i8` cast, `i8 (points)`, is `XOR $80 / SUB $80`, which leaves
  the byte unchanged; it should cost nothing.
- `AND $08` is followed by `OR A` before the branch on Z.
- `refresh ()`, a one-instruction `asm` body, is called rather than inlined.
- Conditional jumps within `JR` range are sometimes `JP` (3 bytes).

## 7. A loop variable's width is its range, so arithmetic on it wraps there

```m80
for k in 0..3 do
    let slot = UnitSlot1 + k + k          // error: no '+' accepts (21, u2)
```

`k` is a `u2`, so `21 + k` is refused (the constant cannot fill a width
the operand already states), and `k + k` would compile and **wrap at two
bits** (`2 + 2` is 0). The rule is ADR 0089's and is consistent, but in a
loop over slot numbers it is a trap: the natural expression is either
refused or silently wrong. **Workaround:** `let index : u8 = k`.

## 8. Precedence: `+` with a comparison needs brackets

`if at + 2 >= TrailBytes` and `if p == T + 32` are refused until
parenthesised. Deliberate (section 6), but it is the most frequent
compile error in this port.

## Data

- `ScreenRowAddresses` is declared as 104 bytes ($BEC8-$BF2F) but the
  table the original reads is 176 words ($BEC8-$C027), running on into
  what Data.m80 calls `Font`. `plotFireLinePixel` indexes through a pointer
  (unchecked), which works because the two pinned arrays are adjacent.
  The table boundary in `tools/gen_m80_data.cs` should be $C028.
- `pointerTo` compiles to **4,507 bytes** (one comparison per array). One
  call anywhere costs that; FireLine no longer calls it.
