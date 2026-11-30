# Rebelstar

A disassembly of the ZX Spectrum single player **Rebelstar** game, its data
structures and rules, and groundwork for a port to
[M80](https://arlorean.github.io/M80/).

**The disassembly is published at <https://arlorean.github.io/Rebelstar/>.**
It is built locally and pushed to the `gh-pages` branch, which holds only the
generated site:

```
dotnet run tools/publish.cs [--m80 <path to m80>]
```

To work locally, place a copy of the single player z80 snapshot file named
`Rebelstar1P.Z80` in the `Games` folder (it is not in the repository), or make
one from the tape:

```
tap2sna.py --start 24740 -d Games "https://spectrumcomputing.co.uk/pub/sinclair/games/r/Rebelstar(1Player).tap.zip" Rebelstar1P.Z80
```

The whole map, drawn by SkoolKit from the snapshot with the game's own tiles
(the game shows 11 x 11 cells of it at a time):

![The Rebelstar map, rendered from the snapshot with the game's own tiles](Docs/map.png)

## Documents

| | |
|---|---|
| [Docs/data-structures.md](Docs/data-structures.md) | Memory map, unit/weapon/map-cell records, the map, objects |
| [Docs/combat.md](Docs/combat.md) | Chance to hit, scatter, line of fire, damage, morale, melee |
| [Docs/turns.md](Docs/turns.md) | Turn sequence, recovery, opportunity fire, deployment, difficulty, victory |
| [Docs/ai.md](Docs/ai.md) | How the computer plays the Operatives |
| [Docs/porting-m80.md](Docs/porting-m80.md) | The M80 port: what exists, plan, findings |
| [port/m80/README.md](port/m80/README.md) | **The whole game in M80**: how to build and run it, and [what it says about the compiler](port/m80/findings/README.md) |

## The disassembly (SkoolKit)

The SkoolKit disassembly is made by M80's `skool` command, which writes the
control file and runs SkoolKit's tools (Windows, macOS and Linux alike):

```
pip install skoolkit
m80 skool Games/Rebelstar1P.Z80 -o skool --ctl skool/annotations --analysis AnalysisJson/Rebelstar1P.json --ref skool/Rebelstar1P.ref --html build/html
```

It writes `skool/Rebelstar1P.ctl`, `.skool`, `.asm` and `.bas` (the BASIC
loader), checks that `skool2bin`'s image and M80's assembly of the `.asm`
are both the snapshot byte for byte, and with `--html` writes the HTML
disassembly to `build/html/Rebelstar1P/index.html`: the whole map and every
map element and tile as pictures, the two ending screens, every sound effect
as audio, and the bugs found so far.

The control file comes from three sources, the later winning:

1. a static trace of the code from every entry point the overlays declare
   (the BASIC loader's `USR 24700` = `$607C` and `USR 24900` = `$6144`) and
   every instruction the analyser saw executed, never entering a block an
   overlay declares as data;
2. the Spectrum Analyser annotations in `AnalysisJson/Rebelstar1P.json`;
3. hand-written overlays in `skool/annotations/*.ctl`: SkoolKit control-file
   directives, plus `! $ADDR` to remove an entry boundary and `+ $ADDR` for an
   extra entry point.

New annotations go in the overlays. The Spectrum Analyser still works as
before (`SpectrumAnalyser.exe`), and anything added there is picked up on
the next build. Pictures and sounds are SkoolKit macros in the overlays
(`graphics.ctl`, `sound.ctl`), computed from the snapshot's own data.

`m80 skool` needs an M80 built from source with the command (it is not in
the released installer yet): `dotnet build` in the M80 repository and run
`src/M80.Cli/bin/Debug/net10.0/m80`.

## Tools

| | |
|---|---|
| `tools/listing.py START END` | Quick annotated listing of a range (hex addresses) |
| `tools/trace_code.py` | Static code coverage vs. what the analyser saw |
| `tools/dump_tables.py` | Decoded tables as Markdown / JSON |
| `tools/dump_ai.py` | Decoded AI zone, route and weight tables |
| `tools/gen_data_ctl.py` | Regenerates `skool/annotations/data.ctl` from the table layouts |
| `tools/gen_m80_data.cs`, `tools/build_m80_port.cs` | Generate the port's tables from the snapshot, and build the port |
| `tools/run_m80_port.py` | Run the port (or the original) in a simulator with key presses and screenshots |
| `tools/publish.cs` | Builds the HTML with `m80 skool` and publishes it to GitHub Pages |
| `tools/render_endings.py` | Renders the game-over pictures by running the game's own code |
| `tools/z80call.py` | Call any routine of the original in a Z80 simulator |
| `tools/rules.py`, `tools/test_rules.py` | Reference rules, checked against the original code |
| `tools/m80_rules_check.py` | Checks the M80 port (`port/m80`) against the reference |

## Spectrum Analyser

[Spectrum Analyser](https://colourclash.co.uk/spectrum-analyser/) config
files are included; run `SpectrumAnalyser.exe` and it opens the game:

![image](https://github.com/Arlorean/Rebelstar/assets/1547800/b0899b5e-1f89-44ca-83e5-3c294776840b)
