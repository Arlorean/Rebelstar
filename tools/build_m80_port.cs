// Compiles the M80 port of Rebelstar for a 48K Spectrum.
//
//   dotnet run tools/build_m80_port.cs [--m80 <m80>] [--out <directory>] [-- <more m80 options>]
//
// Needs port/m80/game/generated/ from tools/gen_m80_data.cs, and an m80 that
// takes the modules the game imports (Math) from its own library (M80's
// ADR 0245). Writes m80's listing split by the source file that declares each
// name into port/m80/listing/<File>.lst, which is committed so a change to the
// generated code shows in a diff; Data.lst, the game's tables, is not, like
// generated/. Writes, in build/port/, m80's Rebelstar.tap and .lst, and:
//   - Rebelstar.sna, a snapshot: the program and its tables from $5B00, where
//     the compiler placed them, and the stack the compiler computed, reserved
//     at the top of memory, where main sets SP (M80's ADR 0219); nothing of the
//     ROM's system variables is kept.
//   - RebelstarM80.tap, a tape: a BASIC program whose REM line holds a loader,
//     and the program as one headerless block. The loader copies itself into
//     the screen, loads the block over the system variables and BASIC with the
//     ROM's LD-BYTES, entered past the point where it would re-enable
//     interrupts on return, and starts the program with interrupts off.

using System.Diagnostics;
using System.Text.RegularExpressions;

var m80 = "m80";
var output = Path.Combine("build", "port");
var extra = new List<string>();
for (var i = 0; i < args.Length; i++)
{
    if (args[i] == "--m80" && i + 1 < args.Length) m80 = args[++i];
    else if (args[i] == "--out" && i + 1 < args.Length) output = args[++i];
    else extra.Add(args[i]);
}

const int StubAt = 0x4000;                         // the top pixel rows, until the game clears the screen
const int StubStack = 0x4100;
var game = Path.Combine("port", "m80", "game");
var generated = Path.Combine(game, "generated");
if (!File.Exists(Path.Combine(generated, "Data.m80")))
    return Fail("build: run `dotnet run tools/gen_m80_data.cs` first");
const int Org = 0x5B00;

Directory.CreateDirectory(output);
var up = Path.GetRelativePath(output, ".");
var compile = new List<string> { Path.Combine(up, game), "--org", $"${Org:X4}", "-o", "Rebelstar" };
compile.AddRange(extra);
var exit = Run(m80, output, compile);
if (exit != 0) return Fail($"build: m80 failed (exit {exit})");

var (org, code) = CodeBlock(File.ReadAllBytes(Path.Combine(output, "Rebelstar.tap")));
var end = org + code.Length;
Console.WriteLine($"build: code and placed data ${org:X4}-${end - 1:X4}, {code.Length} bytes");

var listing = File.ReadAllLines(Path.Combine(output, "Rebelstar.lst"));
var listings = Path.Combine("port", "m80", "listing");
var areas = SplitListing(listing, end, game, listings);
Console.WriteLine($"build: {listings}: {string.Join(", ", areas.Select(a => $"{a.Area} {a.Bytes}"))} bytes");
int? Find(string pattern, int radix) => listing.Select(l => System.Text.RegularExpressions.Regex.Match(l, pattern))
    .Where(m => m.Success).Select(m => (int?)Convert.ToInt32(m.Groups[1].Value, radix)).FirstOrDefault();
var entry = Find(@"^([0-9A-F]{4})\s+main:", 16)!.Value;
var depth = Find(@"Stack\.Depth\s+EQU\s+([0-9]+)", 10);
var stackAt = Find(@"Stack\.Limit\s+EQU\s+\$([0-9A-F]+)", 16);
if (depth is null || stackAt is null) return Fail("build: m80 did not reserve the stack (no Stack.Depth and Stack.Limit in the listing)");
Console.WriteLine($"build: stack {depth} bytes, reserved at ${stackAt:X4}-$FFFF; {stackAt - end} bytes free between the program and the stack");

var ram = new byte[0xC000];
code.CopyTo(ram, org - 0x4000);
var sp = StubAt;
ram[sp - 0x4000] = (byte)(entry & 0xFF);
ram[sp + 1 - 0x4000] = (byte)(entry >> 8);
var header = new byte[27];
header[0] = 0x3F;                                   // I
header[19] = 0;                                     // IFF2 off
header[23] = (byte)(sp & 0xFF); header[24] = (byte)(sp >> 8);   // SP; PC is popped from it
header[25] = 1;                                     // IM 1
File.WriteAllBytes(Path.Combine(output, "Rebelstar.sna"), [.. header, .. ram]);

int done = StubAt + 28;
byte[] stub =
[
    0xF3,                                           // DI
    0x31, Lo(StubStack), Hi(StubStack),             // LD SP,StubStack
    0xDD, 0x21, Lo(org), Hi(org),                   // LD IX,org
    0x11, Lo(code.Length), Hi(code.Length),         // LD DE,length
    0x3E, 0xFF,                                     // LD A,$FF: a data block
    0x37,                                           // SCF: load, not verify
    0x14, 0x08, 0x15,                               // INC D / EX AF,AF' / DEC D, as LD-BYTES begins
    0x3E, 0x0F, 0xD3, 0xFE,                         // LD A,$0F / OUT ($FE),A
    0x21, Lo(done), Hi(done),                       // LD HL,done
    0xE5,                                           // PUSH HL: LD-BYTES returns here, not to SA/LD-RET
    0xC3, 0x62, 0x05,                               // JP $0562, LD-BYTES after its own PUSH
    0xD2, 0x00, 0x00,                               // done: JP NC,$0000 on a tape error
    0xAF, 0xD3, 0xFE,                               // XOR A / OUT ($FE),A: black border
    0xC3, Lo(entry), Hi(entry),                     // JP main, which sets SP itself
];
byte[] copier =
[
    0x60, 0x69,                                     // LD H,B / LD L,C: USR's address
    0x11, 17, 0,                                    // LD DE,17
    0x19,                                           // ADD HL,DE: the stub, after this copier
    0x11, Lo(StubAt), Hi(StubAt),                   // LD DE,StubAt
    0x01, (byte)stub.Length, 0,                     // LD BC,length
    0xED, 0xB0,                                     // LDIR
    0xC3, Lo(StubAt), Hi(StubAt),                   // JP StubAt
];
byte[] basic =
[
    .. Line(10, [0xEA, .. copier, .. stub]),        // REM
    .. Line(20, [0xF9, 0xC0, (byte)'(', 0xBE, .. Number(23635), (byte)'+', .. Number(256), (byte)'*',
        0xBE, .. Number(23636), (byte)'+', .. Number(5), (byte)')']),   // RANDOMIZE USR (PEEK PROG + 5)
];
byte[] tape = [.. Block(Header(0, "Rebelstar", basic.Length, 10, basic.Length)), .. Block([0xFF, .. basic]),
    .. Block([0xFF, .. code])];
File.WriteAllBytes(Path.Combine(output, "RebelstarM80.tap"), tape);
Console.WriteLine($"build: {Path.Combine(output, "Rebelstar.sna")} and RebelstarM80.tap, start at ${entry:X4}");
return 0;

static byte Lo(int n) => (byte)(n & 0xFF);
static byte Hi(int n) => (byte)(n >> 8);

static byte[] Number(int n)
{
    var digits = n.ToString().Select(c => (byte)c);
    return [.. digits, 0x0E, 0, 0, (byte)(n & 0xFF), (byte)(n >> 8), 0];
}

static byte[] Line(int number, byte[] body) =>
    [(byte)(number >> 8), (byte)(number & 0xFF), (byte)((body.Length + 1) & 0xFF), (byte)((body.Length + 1) >> 8), .. body, 0x0D];

static byte[] Header(int type, string name, int length, int param1, int param2)
{
    var h = new byte[18];
    h[0] = 0x00;
    h[1] = (byte)type;
    for (var k = 0; k < 10; k++) h[2 + k] = (byte)(k < name.Length ? name[k] : ' ');
    h[12] = (byte)(length & 0xFF); h[13] = (byte)(length >> 8);
    h[14] = (byte)(param1 & 0xFF); h[15] = (byte)(param1 >> 8);
    h[16] = (byte)(param2 & 0xFF); h[17] = (byte)(param2 >> 8);
    return h;
}

static byte[] Block(byte[] data)
{
    byte sum = 0;
    foreach (var b in data) sum ^= b;
    var n = data.Length + 1;
    return [(byte)(n & 0xFF), (byte)(n >> 8), .. data, sum];
}

static (int Org, byte[] Code) CodeBlock(byte[] tap)
{
    var blocks = new List<byte[]>();
    for (var i = 0; i + 2 <= tap.Length;)
    {
        var n = tap[i] | tap[i + 1] << 8;
        blocks.Add(tap[(i + 2)..(i + 2 + n)]);
        i += 2 + n;
    }
    for (var k = 0; k + 1 < blocks.Count; k++)
        if (blocks[k][0] == 0 && blocks[k][1] == 3)
            return (blocks[k][14] | blocks[k][15] << 8, blocks[k + 1][1..^1]);
    throw new Exception("no CODE block in m80's tape");
}

static int Run(string file, string dir, List<string> arguments)
{
    var start = new ProcessStartInfo(file) { WorkingDirectory = dir, UseShellExecute = false };
    foreach (var a in arguments) start.ArgumentList.Add(a);
    using var p = Process.Start(start)!;
    p.WaitForExit();
    return p.ExitCode;
}

// Each line of the listing goes to the file that declares the name it is for:
// an equate's name, or the label above it, or that label less its last .part
// (stepTowards.v17 is stepTowards's). A module the game imports (Math) is its
// own file; what is the build's (ORG, Stack.Depth) is Rebelstar.lst.
static List<(string Area, int Bytes)> SplitListing(string[] listing, int end, string game, string dir)
{
    var owners = new Dictionary<string, string>();
    var imported = new HashSet<string>();
    foreach (var file in Directory.GetFiles(game, "*.m80", SearchOption.AllDirectories).Order(StringComparer.Ordinal))
    {
        var area = Path.GetFileNameWithoutExtension(file);
        string? module = null;
        foreach (var line in File.ReadLines(file))
        {
            var m = Regex.Match(line, @"^module\s+([A-Za-z_][A-Za-z0-9_.]*)");
            if (m.Success) module = m.Groups[1].Value;
            var i = Regex.Match(line, @"^import\s+([A-Za-z_][A-Za-z0-9_.]*?)(\.\*|\.\{|\s*$)");
            if (i.Success) imported.Add(i.Groups[1].Value);
            var d = Regex.Match(line, @"^(?:fun|var|let|const|type)\s+([A-Za-z_][A-Za-z0-9_]*)");
            if (d.Success) owners[module is null ? d.Groups[1].Value : $"{module}.{d.Groups[1].Value}"] = area;
        }
    }
    string? Owner(string name)
    {
        for (var n = name; ; n = n[..n.LastIndexOf('.')])
        {
            if (owners.TryGetValue(n, out var area)) return area;
            if (imported.Contains(n)) return n;
            if (!n.Contains('.')) return null;
        }
    }
    var lines = new Dictionary<string, List<string>>();
    var bytes = new Dictionary<string, int>();
    var current = "Rebelstar";
    (string, int)? last = null;
    foreach (var line in listing)
    {
        var equ = Regex.Match(line, @"^\s+([A-Za-z_][A-Za-z0-9_.]*)\s+EQU\s");
        var label = Regex.Match(line, @"^[0-9A-F]{4}\s+([A-Za-z_][A-Za-z0-9_.]*)(?:\([^)]*\)[A-Za-z0-9_.]*)?:");  // Math.mul(u8,u8): is an overload
        var area = current;
        if (equ.Success) area = Owner(equ.Groups[1].Value) ?? "Rebelstar";
        else if (label.Success) area = current = Owner(label.Groups[1].Value) ?? current;
        else if (line.TrimStart().StartsWith("ORG")) area = current = "Rebelstar";
        if (!lines.TryGetValue(area, out var into)) lines[area] = into = [];
        into.Add(line);
        var at = Regex.Match(line, @"^([0-9A-F]{4}) ");
        if (at.Success)
        {
            var address = Convert.ToInt32(at.Groups[1].Value, 16);
            if (last is var (a, from)) bytes[a] = bytes.GetValueOrDefault(a) + address - from;
            last = (area, address);
        }
    }
    if (last is var (lastArea, lastFrom)) bytes[lastArea] = bytes.GetValueOrDefault(lastArea) + end - lastFrom;
    Directory.CreateDirectory(dir);
    foreach (var old in Directory.GetFiles(dir, "*.lst")) File.Delete(old);
    foreach (var (area, into) in lines)
        File.WriteAllText(Path.Combine(dir, area + ".lst"), string.Join("\n", into) + "\n");
    return [.. lines.Keys.Order(StringComparer.Ordinal).Select(a => (a, bytes.GetValueOrDefault(a)))];
}

static int Fail(string why) { Console.Error.WriteLine(why); return 1; }
