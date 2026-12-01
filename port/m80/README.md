# Rebelstar in M80

The whole game, ported from the original Z80 to [M80](../../../M80_assembler/M80/README.md)
area by area: 2,900 lines in seven files plus a shared core. It compiles
with the installed `m80` and runs: the difficulty prompt, deployment, the
human turn (selecting, moving, fire mode, an aimed shot) and the
computer's turn.

![The M80 port running: the prompt, a selected unit, fire mode before and after an aimed shot, the computer's turn, back to the cursor](running.png)

**It fits a 48K Spectrum**: code and data run from `$5B00` to `$FDB6`,
41,655 bytes; the 50-byte stack the compiler computes is reserved at
`$FFCE`, where `main` sets SP, and 535 bytes are left between them. Only the screen and the
ROM stay where they were; the compiler places every table, and the generator leaves out what the port
never reads ([findings/README.md](findings/README.md), *Since then*). The
build makes a tape, `RebelstarM80.tap`, and a snapshot, `Rebelstar.sna`;
`m80 run` plays it headless with key presses and screenshots.

## Layout

| | |
| --- | --- |
| `game/core/` | record layouts and lookups, the machine (keyboard, screen), the original's variables |
| `game/<Area>.m80` | AI, Turns, FireLine, FireMode, Display, Player, Objects |
| `game/generated/` | the game's tables, from your snapshot (gitignored) |
| `listing/<File>.lst` | the compiled game's listing, split by the source file that declares each name, written by the build |
| `stubs/` | each area's API, used to compile one area alone |
| `findings/` | what the compiler did, area by area, and the summary |
| `rules/` | the earlier combat-rules module and its test |
| `PORTING.md` | the conventions the port was written to |

## Build and run

Needs `Games/Rebelstar1P.Z80`, the installed `m80` (which carries the
`Math` library the game imports) and .NET 10.

```
m80 skool Games/Rebelstar1P.Z80 -o skool --ctl skool/annotations --analysis AnalysisJson/Rebelstar1P.json
dotnet run tools/gen_m80_data.cs
dotnet run tools/build_m80_port.cs
m80 run build/port/RebelstarM80.tap until:$5B00 run:100 shot:prompt key:8:5 run:1500 shot:round -o build/port
```

`m80 run` plays the tape headless in M80's emulator, through the ROM:
`until:$5B00` waits for the loader to start the program, `run:N` runs N
frames, `key:K:N` holds a key for N frames, and `shot:NAME` writes
`build/port/NAME.png`. Each step prints PC and SP, and the run ends with
the lowest SP it saw. `m80 run Games/Rebelstar1P.Z80 ...` runs the same
steps on the original, and `m80 --window build/port/RebelstarM80.tap`
plays it.

The build also writes `listing/`: m80's listing of the whole game, one
file per source file (`AI.lst`, `Display.lst`, ...), each line with its
address, bytes, instruction and T-states, and the build prints each file's
bytes. They are committed, so a change to the source shows its effect on
the generated code in the same diff. `Data.lst`, the game's tables, is
gitignored like `generated/`, and `Rebelstar.lst` is what is the build's
own (`ORG`, the stack).

The tape's BASIC loader holds a short machine-code stub in a REM line: it
copies itself into the screen and loads the program over the system
variables and BASIC with the ROM's LD-BYTES, returning with interrupts
still off.

## Differences from the original

The behaviour is meant to be the original's; where an area changed it, its
findings file says so. The main ones: the Blast Torch's scatter cannot
hang (the divisor is 16-bit), deployment gives up cleanly after 255
tries, a zero-length message prints nothing, the keyboard is read without
the ROM, and interrupts are off (FRAMES does not count).
