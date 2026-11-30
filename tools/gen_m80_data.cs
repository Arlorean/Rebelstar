// Writes the game's data for the M80 port from the local snapshot, so no game
// data is stored in the repository:
//
//   dotnet run tools/gen_m80_data.cs
//
// Reads Games/Rebelstar1P.Z80 and skool/Rebelstar1P.ctl (made by `m80 skool`),
// and writes port/m80/game/generated/ (gitignored):
//   - Data.m80: every table the port names, as an array the compiler places,
//     with the original's bytes: the tables from $A7AB up and every data block
//     below it longer than two bytes. Tables the port never names (and the two
//     the original leaves unused) are left out;
//   - pointerTo (address), which turns an address the original stored in a
//     table into a pointer into whichever array now holds that byte: only the
//     arrays those stored addresses point into have an arm.
// With --all-ram, a 64K machine instead: the tables from $A7AB are pinned
// where the ROM was and after the screen, with no initializer, and
// tools/build_m80_port.cs puts their bytes (high.bin) into the image.
// One- and two-byte variables below $A7AB go to port/m80/game/core/Variables.m80,
// written only if it is not there: the port owns it.

using System.Text;
using System.Text.RegularExpressions;

const int PinnedFrom = 0xA7AB;
const int CodeFrom = 0x607C;

var allRam = args.Contains("--all-ram");
var memory = LoadZ80(Path.Combine("Games", "Rebelstar1P.Z80"));
var ctl = File.ReadAllLines(Path.Combine("skool", "Rebelstar1P.ctl"));

var entries = new SortedDictionary<int, char>();
var labels = new Dictionary<int, string>();
var unused = new HashSet<int>();
foreach (var line in ctl)
{
    var e = Regex.Match(line, @"^([bcgistuw]) \$([0-9A-F]{4})");
    if (e.Success) entries[Convert.ToInt32(e.Groups[2].Value, 16)] = e.Groups[1].Value[0];
    if (e.Success && line.TrimEnd().EndsWith(" Unused")) unused.Add(Convert.ToInt32(e.Groups[2].Value, 16));
    var l = Regex.Match(line, @"^@ \$([0-9A-F]{4}) label=(\S+)");
    if (l.Success) labels[Convert.ToInt32(l.Groups[1].Value, 16)] = l.Groups[2].Value;
}

var tables = new SortedDictionary<int, string>
{
    [0xA7AB] = "MapItemNamePointers", [0xA96B] = "MapItemNameText", [0xAF4C] = "MapItemNameIndices",
    [0xB04C] = "UnitHeldObjectSprites", [0xB14C] = "DamageTable", [0xB1BC] = "UnusedB1BC",
    [0xB220] = "OpportunityFireBuffers", [0xB608] = "Units", [0xBEC8] = "ScreenRowAddresses",
    [0xC028] = "Font", [0xC350] = "Map", [0xD2F0] = "ElementGraphics", [0xD5F0] = "FireModeElementGraphics",
    [0xD8ED] = "FireCursorBitmap", [0xD8EF] = "Tiles", [0xF1FE] = "Objects", [0xF3E8] = "MapCells",
    [0xF99C] = "FloorObjects", [0xFD84] = "UnusedFD84",
};

var bounds = new SortedSet<int>(entries.Keys.Where(a => a >= CodeFrom && a < PinnedFrom));
foreach (var a in labels.Keys) if (a >= CodeFrom && a < PinnedFrom) bounds.Add(a);
bounds.Add(PinnedFrom);
var low = bounds.ToList();
var isCode = new bool[0x10000];
var codeStarts = entries.Where(e => e.Value == 'c').Select(e => e.Key).ToList();
foreach (var a in entries.Keys)
{
    var next = entries.Keys.FirstOrDefault(b => b > a, 0x10000);
    if (entries[a] == 'c') for (var k = a; k < next; k++) isCode[k] = true;
}

var arrays = new List<(string Name, int At, int Length, bool Pinned)>();
var scalars = new List<(string Name, int At, int Length)>();
for (var i = 0; i + 1 < low.Count; i++)
{
    var at = low[i];
    if (isCode[at] || unused.Contains(at)) continue;
    var end = at + 1;
    while (end < low[i + 1] && !isCode[end]) end++;
    var name = labels.TryGetValue(at, out var n) ? n : $"Data{at:X4}";
    var length = end - at;
    if (length > 2) arrays.Add((name, at, length, false));
    else scalars.Add((name, at, length));
}
var pins = tables.Keys.ToList();
for (var i = 0; i < pins.Count; i++)
    arrays.Add((tables[pins[i]], pins[i], (i + 1 < pins.Count ? pins[i + 1] : 0x10000) - pins[i], allRam));

// FireModeElementGraphics' last entry (element 255) runs on through
// FireCursorBitmap into the first byte of Tiles, so where the tables are not
// kept together it carries those three bytes itself.
if (!allRam)
{
    var fire = arrays.FindIndex(a => a.Name == "FireModeElementGraphics");
    arrays[fire] = arrays[fire] with { Length = 768 };
    arrays.RemoveAll(a => a.Name == "FireCursorBitmap");

    // What the port can read of each table, where that is not all of it:
    // the entries after these are never indexed (ids that never occur, rows
    // nothing selects, bytes the ctl marks unused). SoundA66B is the other way
    // round: its five tones run two bytes past the block the ctl gives it.
    var reads = new Dictionary<string, int>
    {
        ["Units"] = 55 * 40,                  // ids 200..254; 255 is never a unit
        ["Objects"] = 28 * 16,                // ids 146..173
        ["Font"] = (122 - 31) * 8,            // characters 31..121; no text uses a later one
        ["UnitHeldObjectSprites"] = 29 * 2,   // row 0 only: showHeldObject runs for Raider humans
        ["AIGroupWeights"] = 5 * 40,          // groups 0..4
        ["DamageTable"] = 11 * 8 + 3,         // nothing indexes past row 11, column 2
        ["DifficultyRemovalTable"] = 28 * 2,  // seven levels of four; the ctl marks the rest unused
        ["TeamScores"] = 4,
        ["AICandidates"] = 27,
        ["RandomNumberTable"] = 32,
        ["IsFireModeEnabled"] = 1,
        ["Data8BAD"] = 41,
        ["SoundA66B"] = 14,
    };
    for (var i = 0; i < arrays.Count; i++)
        if (reads.TryGetValue(arrays[i].Name, out var length)) arrays[i] = arrays[i] with { Length = length };

    // Of the two opportunity-fire buffers only the Raiders' second one is ever
    // written or read (the Operatives' lookup lands on Units, as the original's does).
    var buffers = arrays.FindIndex(a => a.Name == "OpportunityFireBuffers");
    arrays[buffers] = arrays[buffers] with { At = arrays[buffers].At + 500, Length = 500 };
}

// The addresses the original stored in its tables, which pointerTo turns into
// pointers: (table, offset of the first, bytes from one to the next, how many).
(string Table, int Offset, int Stride, int Count)[] stored =
[
    ("MapItemNamePointers", 0, 4, 112), ("MessagePointerTable", 0, 4, 47),
    ("DifficultyRemovalTable", 0, 2, 28), ("ExecutingShotFlag", 0x9D09 - 0x9C26, 2, 13),
];
var targets = new HashSet<string>();
foreach (var (table, offset, stride, count) in stored)
{
    var from = arrays.First(a => a.Name == table).At + offset;
    for (var k = 0; k < count; k++)
    {
        var address = memory[from + k * stride] | memory[from + k * stride + 1] << 8;
        var into = arrays.FirstOrDefault(a => address >= a.At && address < a.At + a.Length);
        if (into.Name != null) targets.Add(into.Name);
    }
}

// The 48K layout leaves out what the port never names.
var source = string.Join("\n", Directory.GetFiles(Path.Combine("port", "m80", "game"), "*.m80", SearchOption.AllDirectories)
    .Where(f => !f.Contains(Path.Combine("game", "generated"))).Select(File.ReadAllText));
if (!allRam) arrays.RemoveAll(a => !targets.Contains(a.Name) && !Regex.IsMatch(source, $@"\b{a.Name}\b"));

// --all-ram: a 64K machine with RAM where the ROM was, for running a port that
// does not fit a 48K Spectrum. SkoolKit's simulator, which runs it, ignores
// writes below $4000 as a 48K does, so the tables the game never writes go
// there and the ones it writes go after the screen; the code starts at $8600.
string[] written = ["OpportunityFireBuffers", "Units", "Map", "ElementGraphics", "FireModeElementGraphics",
    "Objects", "FloorObjects", "UnusedB1BC", "UnusedFD84"];
var placedAt = new Dictionary<int, int>();
if (allRam)
{
    int readOnlyAt = 0, writtenAt = 0x5B00;
    foreach (var a in tables.Keys)
    {
        var length = arrays.First(x => x.Pinned && x.At == a).Length;
        if (written.Contains(tables[a])) { placedAt[a] = writtenAt; writtenAt += length; }
        else { placedAt[a] = readOnlyAt; readOnlyAt += length; }
    }
}

var o = new StringBuilder();
o.AppendLine("// Generated by tools/gen_m80_data.cs from the local snapshot. Do not edit or commit.");
o.AppendLine();
foreach (var (name, at, length, pinned) in arrays)
{
    if (pinned)
    {
        o.AppendLine($"var {name} : u8[{length}] @ ${placedAt[at]:X4}    // ${at:X4}, loaded from high.bin");
        continue;
    }
    var bytes = string.Join("; ", Enumerable.Range(at, length).Select(a => memory[a].ToString()));
    o.AppendLine($"var {name} : u8[{length}] = [ {bytes} ]    // ${at:X4}");
}
o.AppendLine();
// An arm for each array a stored address points into, highest first, so each
// arm needs only its lower bound.
o.AppendLine("fun pointerTo (address: u16) : &u8 =");
var first = true;
foreach (var (name, at, length, _) in arrays.Where(a => targets.Contains(a.Name)).OrderByDescending(x => x.At))
{
    o.AppendLine($"    {(first ? "if" : "else if")} address >= ${at:X4} then {name} + (address - ${at:X4})");
    first = false;
}
o.AppendLine("    else DataNowhere");
o.AppendLine();
o.AppendLine("var DataNowhere : u8[1] = [ 0 ]");

var outDir = Path.Combine("port", "m80", "game", "generated");
Directory.CreateDirectory(outDir);
File.WriteAllText(Path.Combine(outDir, "Data.m80"), o.ToString());
if (allRam) File.WriteAllBytes(Path.Combine(outDir, "high.bin"), memory[PinnedFrom..]);
File.WriteAllText(Path.Combine(outDir, "layout.txt"), allRam
    ? "all-ram\n" + string.Join("\n", placedAt.Select(p => $"{p.Key:X4} {p.Value:X4} {arrays.First(x => x.Pinned && x.At == p.Key).Length}"))
    : "48k");

var v = new StringBuilder();
v.AppendLine("// The original's one- and two-byte variables below $A7AB, with their values at the difficulty prompt.");
v.AppendLine("// Generated once by tools/gen_m80_data.cs; the port owns it from then on.");
v.AppendLine();
foreach (var (name, at, length) in scalars)
{
    var value = length == 1 ? memory[at] : memory[at] | memory[at + 1] << 8;
    v.AppendLine($"var {name} : {(length == 1 ? "u8" : "u16")} = {value}    // ${at:X4}");
}
var variables = Path.Combine("port", "m80", "game", "core", "Variables.m80");
if (!File.Exists(variables)) File.WriteAllText(variables, v.ToString());

Console.WriteLine($"{arrays.Count(a => a.Pinned)} pinned arrays, {arrays.Count(a => !a.Pinned)} placed arrays, {scalars.Count} variables -> {outDir}");
return 0;

static byte[] LoadZ80(string path)
{
    var f = File.ReadAllBytes(path);
    var memory = new byte[0x10000];
    var pc = f[6] | f[7] << 8;
    if (pc != 0)
    {
        var data = (f[12] & 0x20) != 0 ? Expand(f, 30, f.Length, 0xC000) : f[30..(30 + 0xC000)];
        data.CopyTo(memory, 0x4000);
        return memory;
    }
    var at = 32 + (f[30] | f[31] << 8);
    while (at < f.Length)
    {
        var length = f[at] | f[at + 1] << 8;
        var page = f[at + 2];
        at += 3;
        var bytes = length == 0xFFFF ? f[at..(at + 0x4000)] : Expand(f, at, at + length, 0x4000);
        at += length == 0xFFFF ? 0x4000 : length;
        var org = page switch { 4 => 0x8000, 5 => 0xC000, 8 => 0x4000, _ => -1 };
        if (org >= 0) bytes.CopyTo(memory, org);
    }
    return memory;
}

static byte[] Expand(byte[] f, int from, int to, int size)
{
    var o = new byte[size];
    var n = 0;
    for (var i = from; i < to && n < size;)
    {
        if (f[i] == 0xED && i + 1 < to && f[i + 1] == 0xED)
        {
            for (var k = 0; k < f[i + 2] && n < size; k++) o[n++] = f[i + 3];
            i += 4;
        }
        else o[n++] = f[i++];
    }
    return o;
}
