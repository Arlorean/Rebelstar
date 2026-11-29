// Builds the SkoolKit disassembly with `m80 skool` and publishes the HTML to the
// gh-pages branch, which GitHub Pages serves at https://arlorean.github.io/Rebelstar/
//
//   dotnet run tools/publish.cs [--m80 <path to m80>] [--no-build]
//
// Run it from the repository root. It needs Games/Rebelstar1P.Z80, SkoolKit
// (pip install skoolkit), and an m80 that has the `skool` command.

using System.Diagnostics;

var m80 = "m80";
var build = true;
for (var i = 0; i < args.Length; i++)
{
    if (args[i] == "--m80" && i + 1 < args.Length) m80 = args[++i];
    else if (args[i] == "--no-build") build = false;
    else return Fail($"publish: `{args[i]}' is not understood");
}

if (!Directory.Exists(Path.Combine("skool", "annotations")))
    return Fail("publish: run this from the repository root");

if (build)
{
    var made = Run(m80, ".", "skool", Path.Combine("Games", "Rebelstar1P.Z80"),
        "-o", "skool",
        "--ctl", Path.Combine("skool", "annotations"),
        "--analysis", Path.Combine("AnalysisJson", "Rebelstar1P.json"),
        "--ref", Path.Combine("skool", "Rebelstar1P.ref"),
        "--html", Path.Combine("build", "html"));
    if (made != 0) return Fail("publish: m80 skool failed, so nothing was published");
}

var site = Path.Combine("build", "html", "Rebelstar1P");
if (!File.Exists(Path.Combine(site, "index.html")))
    return Fail($"publish: {site} has no index.html; build it first");
File.WriteAllText(Path.Combine(site, ".nojekyll"), "");

var origin = Output("git", ".", "remote", "get-url", "origin").Trim();
if (!Directory.Exists(Path.Combine(site, ".git")))
{
    Run("git", site, "init", "-q");
    Run("git", site, "checkout", "-q", "-b", "gh-pages");
}
Run("git", site, "add", "-A");
if (Run("git", site, "diff", "--cached", "--quiet") != 0)
    Run("git", site, "commit", "-q", "-m", "Publish the SkoolKit disassembly");
return Run("git", site, "push", "-f", origin, "gh-pages") == 0
    ? Done("published to the gh-pages branch: https://arlorean.github.io/Rebelstar/")
    : Fail("publish: git push failed");

static int Run(string file, string dir, params string[] args)
{
    var start = new ProcessStartInfo(file) { WorkingDirectory = dir, UseShellExecute = false };
    foreach (var a in args) start.ArgumentList.Add(a);
    using var p = Process.Start(start)!;
    p.WaitForExit();
    return p.ExitCode;
}

static string Output(string file, string dir, params string[] args)
{
    var start = new ProcessStartInfo(file) { WorkingDirectory = dir, UseShellExecute = false, RedirectStandardOutput = true };
    foreach (var a in args) start.ArgumentList.Add(a);
    using var p = Process.Start(start)!;
    var text = p.StandardOutput.ReadToEnd();
    p.WaitForExit();
    return text;
}

static int Fail(string why) { Console.Error.WriteLine(why); return 1; }
static int Done(string what) { Console.WriteLine(what); return 0; }
