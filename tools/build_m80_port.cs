// Compiles the M80 port of Rebelstar and makes a snapshot that runs it:
// with the `all-ram` layout (gen_m80_data.cs --all-ram), a 64K memory image
// instead, for tools/run_m80_port.py, because the port does not fit 48K.
//
//   dotnet run tools/build_m80_port.cs [--m80 <m80>] [--lib <M80's lib directory>] [--out <directory>] [-- <more m80 options>]
//
// Needs port/m80/game/generated/ from tools/gen_m80_data.cs. Writes
// build/port/Rebelstar.tap and .lst (m80's) and build/port/Rebelstar.sna:
// the original's screen and system variables ($4000-$5FFF), the compiled
// code from $6000, and the original's tables from $A7AB, which M80 cannot
// yet initialize at a pinned address. The program starts at $6000 with
// interrupts off.

using System.Diagnostics;

var m80 = "m80";
var lib = Path.Combine("..", "M80_assembler", "M80", "lib");
var output = Path.Combine("build", "port");
var extra = new List<string>();
for (var i = 0; i < args.Length; i++)
{
    if (args[i] == "--m80" && i + 1 < args.Length) m80 = args[++i];
    else if (args[i] == "--lib" && i + 1 < args.Length) lib = args[++i];
    else if (args[i] == "--out" && i + 1 < args.Length) output = args[++i];
    else extra.Add(args[i]);
}

const int PinnedFrom = 0xA7AB;
const int SplitAt = 0xD8EF;
var game = Path.Combine("port", "m80", "game");
var generated = Path.Combine(game, "generated");
if (!File.Exists(Path.Combine(generated, "high.bin")))
    return Fail("build: run `dotnet run tools/gen_m80_data.cs` first");
var layout = File.ReadAllLines(Path.Combine(generated, "layout.txt"));
var allRam = layout[0].Trim() == "all-ram";
var Org = allRam ? 0x8600 : 0x6000;
var limit = allRam ? 0x10000 : PinnedFrom;

Directory.CreateDirectory(output);
var up = Path.GetRelativePath(output, ".");
var compile = new List<string> { Path.Combine(up, game), Path.Combine(up, lib, "math", "Math.m80"), "--org", $"${Org:X4}", "-o", "Rebelstar" };
compile.AddRange(extra);
var exit = Run(m80, output, compile);
if (exit != 0) return Fail($"build: m80 failed (exit {exit})");

var (org, code) = CodeBlock(File.ReadAllBytes(Path.Combine(output, "Rebelstar.tap")));
var end = org + code.Length;
Console.WriteLine($"build: code and placed data ${org:X4}-${end - 1:X4}, {code.Length} bytes; {limit - end} bytes to spare below ${limit:X4}");
if (end > limit) return Fail($"build: the code runs {end - limit} bytes past ${limit:X4}");

if (allRam)
{
    var memory = new byte[0x10000];
    var tables = File.ReadAllBytes(Path.Combine(generated, "high.bin"));
    foreach (var line in layout.Skip(1))
    {
        var f = line.Split(' ');
        int from = Convert.ToInt32(f[0], 16) - PinnedFrom, to = Convert.ToInt32(f[1], 16), n = int.Parse(f[2]);
        tables[from..(from + n)].CopyTo(memory, to);
    }
    code.CopyTo(memory, org);
    File.WriteAllBytes(Path.Combine(output, "RebelstarAllRam.bin"), memory);
    Console.WriteLine($"build: {Path.Combine(output, "RebelstarAllRam.bin")}: 64K, start at ${org:X4} (python tools/run_m80_port.py)");
    return 0;
}

var ram = new byte[0xC000];
File.ReadAllBytes(Path.Combine(generated, "low.bin")).CopyTo(ram, 0);
code.CopyTo(ram, org - 0x4000);
File.ReadAllBytes(Path.Combine(generated, "high.bin")).CopyTo(ram, PinnedFrom - 0x4000);
const int Sp = 0x5FFE;
ram[Sp - 0x4000] = (byte)(org & 0xFF);
ram[Sp + 1 - 0x4000] = (byte)(org >> 8);

var header = new byte[27];
header[0] = 0x3F;                                   // I
header[15] = 0x3A; header[16] = 0x5C;               // IY = $5C3A, the ROM's
header[19] = 0;                                     // IFF2 off
header[23] = Sp & 0xFF; header[24] = Sp >> 8;       // SP; PC is popped from it
header[25] = 1;                                     // IM 1
File.WriteAllBytes(Path.Combine(output, "Rebelstar.sna"), [.. header, .. ram]);

var high = File.ReadAllBytes(Path.Combine(generated, "high.bin"));
byte[] loader = [.. Line(10, [0xFD, .. Number(Org - 1), (byte)':', 0xEF, (byte)'"', (byte)'"', 0xAF, (byte)':',
    0xEF, (byte)'"', (byte)'"', 0xAF, (byte)':', 0xF9, 0xC0, .. Number(Org)])];
byte[] tape = [.. Block(Header(0, "Rebelstar", loader.Length, 10, loader.Length)), .. Block([0xFF, .. loader]),
    .. Block(Header(3, "code", code.Length, org, 32768)), .. Block([0xFF, .. code]),
    .. Block(Header(3, "tables", high.Length, PinnedFrom, 32768)), .. Block([0xFF, .. high])];
File.WriteAllBytes(Path.Combine(output, "RebelstarM80.tap"), tape);
Console.WriteLine($"build: {Path.Combine(output, "Rebelstar.sna")} and RebelstarM80.tap");
return 0;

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

static int Fail(string why) { Console.Error.WriteLine(why); return 1; }
