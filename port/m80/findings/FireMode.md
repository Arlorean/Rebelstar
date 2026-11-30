# Findings: the FireMode area

`game/FireMode.m80`: aiming, the fire-mode menu, shots and melee ($8031-$82BE,
$975A-$9D65, $A087-$A0AB). Compiled alone with the other areas' API stubs
replaced by opaque bodies (a stub returning a constant lets the compiler
delete the code that depends on it, which makes sizes meaningless).

**Size: 2,596 bytes at the default effort (1024), 2,405 at 16384, 2,395 at
131072, against 1,856 bytes of original code** — 29-40% larger. The
original's 777 instructions became 33 functions of about 330 lines.

## 1. Every local lives in a memory slot

`useRound` keeps its four locals (`u`, `k`, `object`, `ammo`) in
`useRound.v0`, `v3`, `v6`, `v15` for the whole loop, though B, C, H, L and
most of the time D and E are free:

```
useRound.while:
  LD A,(useRound.v15)   ; k
  LD L,A / LD H,D / EX DE,HL
  LD HL,(useRound.v0)   ; u
  ADD HL,DE
  LD A,(HL) / LD (useRound.v9),A
  LD A,(useRound.v3)    ; object
  LD C,A / LD A,(useRound.v9) / CP C
```

The same in `scatterTarget`, `meleeSetup` and every function with more than
two values live: an `if` expression's value goes to a slot and is reloaded,
a value stored to a global is also stored to a slot and the global
reloaded (`LD (FireLineLengthY),HL / LD (scatterTarget.v6),HL / LD
HL,(FireLineLengthX) / EX DE,HL / LD HL,(scatterTarget.v6)`).

## 2. A record field is a 16-bit add, never `(IX+d)`

`u[UnitSkill]` with `u` a pointer is `LD DE,UnitSkill / LD HL,(slot) / ADD
HL,DE / LD A,(HL)` — 8-10 bytes, reloading the pointer each time. The
original holds a record in IX and reads `LD A,(IX+$10)`, 3 bytes. This
game is records (units, objects, map cells) read field by field; IX/IY
with a displacement for a pointer used at constant offsets is the largest
single saving available. (IX currently holds one-byte globals.)

## 3. `&&` and `||` in a condition are materialised

`if (held != 0) && ((o[ObjectFlags] & 1) != 0) then` computes each side to
0/1 in A, stores it to a slot, reloads it and tests it with `OR A` before
branching. Rewritten as nested `if`s the same function shrank from 147 to
90 bytes. A short-circuit operator in branch position should be branches.

## 4. Branch to a branch

```
  JP NZ,useRound.endif
  ...
  JP NZ,useRound.endif1
  JP useRound.wend
useRound.endif1:
useRound.endif:
```

`JP NZ` over an unconditional `JP` instead of one inverted conditional jump;
and `JP` where a `JR` reaches, in most functions.

## 5. The default effort is spent before anything is measured

`--verbose` at 1024: *1017 of 1024 evaluations spent, 213 levers set ... an
effort of 1024 buys the baseline and no candidate, so nothing was
measured*. With a whole area in the build the budget divided by the levers
leaves nothing to search with; 16384 is 7% smaller. The search also times
`main`, which for a game (or a stub main) is not the code that matters.

## 6. Smaller things

- **A multi-line `if` expression cannot be assigned**: `x =` followed by an
  indented `if ... then ... else ...` is *expected an expression, found an
  indented block*. Workaround: a `let` on one line.
- **`target` is reserved** (it is a build keyword), so `let target = ...` is
  *expected a name, found target*. The language reference lists it only in §11.
- **A result can only be ignored by binding it**: `let wasSet = plotFireLinePixel (...)`.
- **`16-bit * small`** calls `Math.mul(u16,u16)`; `(m/2+1) * length` with a
  7-bit multiplier could be the shift-and-add the original wrote inline.
- **The listing's `-- N bytes` is 0 for a function whose body was removed**
  but whose label is still emitted (with stub bodies).

## Deviations from the original

- `scatter` ($81E9) computes its divisor in 16 bits: the original's 8-bit sum
  can be 0 and hang (Docs/combat.md).
- `falloff` returns 0 for a weapon whose falloff field is 0 (the original
  would loop forever; no weapon has 0).
- The cursor circle and the explosion frames are index loops rather than the
  original's pointer variables `Data8083` and `Data9D23`, which are unused.
- The melee tails the original reached by jumping into the unit menu
  ($9707, $9735) are the caller's: `meleeAttackScenery` returns 0 (then
  `resumeUnitMenu ()`) or the result for `cannotMove (result)`.
