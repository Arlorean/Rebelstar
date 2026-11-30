# Findings: the Turns area

`game/Turns.m80` is 1,948 bytes of code (measured with every function
reachable); the original's code for the same routines is about 1,500 bytes.

## Language and front end

1. **A character literal is refused in an expression.**
   `while (key < '1') || (key > '8') do ...` gives
   `error: expected an expression, found a character literal`. Section 8 of
   the language reference shows `if c == 'A' then ...` as legal.
   Workaround: `$31` and `$38`.

2. **`budget` is a reserved word, and the error does not say so.**
   ```m80
   var g : u8 = 0
   fun main () =
       if g == 0 then
           var budget : u8 = 1
           g = 3
   ```
   `error: expected a name, found budget`. `b` or `budget2` compile. The
   language reference lists no such keyword. Workaround: `apBudget`.

3. **Unreachable functions are not type-checked.** With the opportunity-fire
   functions reachable only from other areas' stubs, `Turns.m80` compiled
   cleanly while `aimAtMover` held an index error (4 below); it appeared only
   once a harness `main` called it. An area compiled alone can look correct
   and fail at integration.

4. **A loop guard's refinement does not survive `&&`.**
   `while (at < 3999) && (Map[at] != watcher) do at += 1` (with `at : u16`)
   gives `Map holds 4000 elements, so an index is 0..3999; this one is
   0..65535`. The right operand only runs when the left is true, so `at` is
   `0..3998` there. Workaround: `while at < 3999 do` with `if ... then break`.

5. **`a < b * c` must be parenthesised** (`'<' and '*' in one expression`).
   Stated by the error, but surprising next to every other language.

## Code generation (from `build/check-Turns/Harness.lst`)

6. **An early return is two jumps.** `if Map[3627] == DefenceLaser then return`
   compiles to `CP $2A / JP NZ,endif / JP end` where `JP Z,end` (or `RET Z`)
   would do: 3 bytes and a jump wasted per guard.

7. **`&&` and `||` are materialised.** Each operand is turned into 0/1
   (`LD A,0 / JR C / INC A`), stored to a memory slot, reloaded and tested,
   instead of branching on the flags. Rewriting `&&` as nested `if`s saved
   15-25 bytes in each of five functions.

8. **A record field is never addressed through IX or IY.** Every `u[UnitTeam]`
   is `LD DE,offset / LD HL,(slot) / ADD HL,DE / LD A,(HL)`; the original's
   `LD A,(IX+$12)` is 3 bytes and keeps the pointer in a register. This is the
   largest single cost in the area: almost every routine walks unit records.

9. **Locals live in static memory in any loop that calls something.** The
   unit pointer in `releaseSecondWave` is stored to two slots (`v11` and
   `v12`) and both are reloaded; booleans and counters go through memory too.

10. **A constant argument is not folded through a call** (also in
    Integration.md 3): `unitRecord (CurrentSelectedUnit)` in a loop over the
    units recomputes `Units + 40*(id-200)` with a call each time; walking a
    pointer by 40 would be one `ADD`.
