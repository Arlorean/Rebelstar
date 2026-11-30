# Rebelstar in M80

The whole game, ported from the original Z80 to [M80](../../../M80_assembler/M80/README.md)
area by area: 2,900 lines in seven files plus a shared core. It compiles
with the installed `m80` and runs: the difficulty prompt, deployment, the
human turn (selecting, moving, fire mode, an aimed shot) and the
computer's turn.

![The M80 port running: the prompt, a selected unit, fire mode before and after an aimed shot, the computer's turn, back to the cursor](running.png)

**It does not fit a 48K Spectrum yet.** It was 7,323 bytes over with M80
0.3.0 and is 2,655 over now ([findings/README.md](findings/README.md),
*Since then*): with the original's tables there is still no room. So it is built for a 64K machine with RAM where the ROM was, and
run in SkoolKit's Z80 simulator, which the harness drives with key presses
and screenshots. [findings/README.md](findings/README.md) says why it is
bigger and what in the compiler would fix it.

## Layout

| | |
| --- | --- |
| `game/core/` | record layouts and lookups, the machine (keyboard, screen), the original's variables |
| `game/<Area>.m80` | AI, Turns, FireLine, FireMode, Display, Player, Objects |
| `game/generated/` | the game's tables, from your snapshot (gitignored) |
| `stubs/` | each area's API, used to compile one area alone |
| `findings/` | what the compiler did, area by area, and the summary |
| `rules/` | the earlier combat-rules module and its test |
| `PORTING.md` | the conventions the port was written to |

## Build and run

Needs `Games/Rebelstar1P.Z80`, the installed `m80`, the M80 sources beside
this repository (for `lib/math`), .NET 10 and `pip install skoolkit`.

```
m80 skool Games/Rebelstar1P.Z80 -o skool --ctl skool/annotations --analysis AnalysisJson/Rebelstar1P.json
dotnet run tools/gen_m80_data.cs -- --all-ram
dotnet run tools/build_m80_port.cs
python tools/run_m80_port.py run:2000000 shot:prompt key:8:200000 run:30000000 shot:round
```

Screenshots go to `build/port/`. `python tools/run_m80_port.py --original ...`
runs the same script on the original game (with its ROM and interrupts),
for comparison. Without `--all-ram`, the generator lays the tables out as
the original does and the build tool makes a 48K tape and snapshot, and
stops with the number of bytes the code is over.

## Differences from the original

The behaviour is meant to be the original's; where an area changed it, its
findings file says so. The main ones: the Blast Torch's scatter cannot
hang (the divisor is 16-bit), deployment gives up cleanly after 255
tries, a zero-length message prints nothing, the keyboard is read without
the ROM, and interrupts are off (FRAMES does not count).
