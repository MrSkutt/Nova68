#:project ../src/Nova68.Host/Nova68.Host.csproj
// Records the README's GIFs, as Cmd+G in the machine's window would:  dotnet run tools/readme_gifs.cs
//
//   docs/images/greenwood.gif   Greenwood's first level, played by a bot: right held, and the jumps
//                               that bring Pip through unhurt (found by trying, since the machine
//                               runs the same way every time; searched again if the level changed)
//   docs/images/overdrive.gif   the five parts of the Overdrive demo, a moment of each; the plasma
//                               and the rotozoomer, which change every pixel, shorter and at 20 a second
//   docs/images/neondrive.gif   Neon Drive raced by a bot: the gas held, steering back to the middle
//                               of the road, over the hills and through the checkpoint halfway
using System.Runtime.InteropServices;
using Nova68.Core;
using Nova68.Host;

var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", ".."));
if (!File.Exists(Path.Combine(root, "README.md"))) root = Directory.GetCurrentDirectory();
var images = Path.Combine(root, "docs", "images");

Greenwood(Path.Combine(root, "HD", "examples", "asm", "greenwood", "greenwood.n68"), Path.Combine(images, "greenwood.gif"), 6.5);
Overdrive(Path.Combine(root, "HD", "examples", "asm", "overdrive", "overdrive.n68"), Path.Combine(images, "overdrive.gif"));
NeonDrive(Path.Combine(root, "HD", "examples", "asm", "neondrive", "neondrive.n68"), Path.Combine(images, "neondrive.gif"));

static Machine Start(string program)
{
    var m = new Machine();
    m.LoadRom(SystemRom.Load());
    m.Host.Mount(Path.GetDirectoryName(program));
    m.Host.BootPath = Path.GetFileName(program);
    m.Reset();
    return m;
}

static void Report(string path, int pictures) =>
    Console.WriteLine($"{Path.GetFileName(path)}: {pictures} pictures, {new FileInfo(path).Length / 1e6:0.00} MB");

// ── Greenwood ────────────────────────────────────────────────────────

static void Greenwood(string program, string gifPath, double seconds)
{
    // the variables: after the text and the data, whose sizes the .n68's header gives
    var header = File.ReadAllBytes(program).AsSpan(0, 10).ToArray();
    var bss = 0x100000u + (uint)(header[2] << 24 | header[3] << 16 | header[4] << 8 | header[5])
                        + (uint)(header[6] << 24 | header[7] << 16 | header[8] << 8 | header[9]);
    const int Title = 70;                                // the title: space starts
    var frames = (int)(seconds * 60);
    var jumps = new List<(int At, int Len)> { (225, 6), (352, 24) };

    // The game with these jumps: the first frame Pip is hurt or falls, or −1; recorded if asked
    int Run(List<(int At, int Len)> js, GifRecorder? gif)
    {
        using var m = Start(program);
        var hearts = -1;
        for (var f = 0; f < Title + 10 + frames + 40; f++)
        {
            if (f == Title) m.Input.KeyDown(44);
            if (f == Title + 3) m.Input.KeyUp(44);
            var t = f - Title - 10;
            if (t == 0) m.Input.KeyDown(79);             // right, held
            foreach (var (at, len) in js)
            {
                if (t == at) m.Input.KeyDown(44);
                if (t == at + len) m.Input.KeyUp(44);
            }
            m.RunFrame();
            if (t < 0) continue;
            if (gif is not null && t < frames) gif.Add(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, [], null, null);
            int state = m.Bus.Read16(bss + 4), h = m.Bus.Read16(bss + 0x34);
            if (hearts < 0) hearts = h;
            if (h < hearts || state == 2) return t;
        }
        return -1;
    }

    // a jump a little before each hurt, the one that carries Pip furthest
    for (var hurt = Run(jumps, null); hurt >= 0;)
    {
        (int At, int Len)? best = null;
        var bestHurt = hurt;
        foreach (var len in new[] { 6, 14, 24 })
            for (var k = 4; k <= 40 && bestHurt != int.MaxValue; k += 3)
            {
                var at = hurt - k;
                if (at < 0 || jumps.Any(j => at < j.At + j.Len + 2 && j.At < at + len + 2)) continue;
                var h = Run([.. jumps.Append((At: at, Len: len)).OrderBy(j => j.At)], null);
                if (h < 0 || h > bestHurt) (bestHurt, best) = (h < 0 ? int.MaxValue : h, (at, len));
            }
        if (best is null) throw new InvalidOperationException($"Pip cannot get past frame {hurt}");
        jumps = [.. jumps.Append(best.Value).OrderBy(j => j.At)];
        hurt = bestHurt == int.MaxValue ? -1 : bestHurt;
        Console.WriteLine($"greenwood: a jump at {best.Value.At} for {best.Value.Len} frames");
    }

    var recorder = new GifRecorder(gifPath, 640, 360);
    Run(jumps, recorder);
    recorder.StopAsync().GetAwaiter().GetResult();
    Report(gifPath, recorder.Pictures);
}

// ── Overdrive ────────────────────────────────────────────────────────

static void Overdrive(string program, string gifPath)
{
    (double Seconds, int Every)[] parts = [(1.8, 2), (0.9, 3), (0.9, 3), (1.8, 2), (1.8, 2)];
    using var m = Start(program);
    using var composer = new PictureComposer();
    using var gif = new GifWriter(File.Create(gifPath), 640, 360);
    for (var p = 0; p < parts.Length; p++)
    {
        if (p > 0)
        {
            m.Input.KeyDown(44);                         // space: the next part
            m.RunFrame();
            m.RunFrame();
            m.Input.KeyUp(44);
        }
        for (var i = 0; i < 120; i++) m.RunFrame();      // past its fade
        var (seconds, every) = parts[p];
        for (var i = 0; i < (int)(seconds * 60); i++)
        {
            m.RunFrame();
            if (i % every != 0) continue;
            var shown = composer.Compose(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, null, null, 640, 360);
            gif.Add(MemoryMarshal.Cast<byte, uint>(shown.GetPixelSpan()), every / 60.0);
        }
    }
    gif.Finish();
    Report(gifPath, gif.Pictures);
}

// ── Neon Drive ───────────────────────────────────────────────────────

static void NeonDrive(string program, string gifPath)
{
    const int From = 1250, Frames = 6 * 60;
    var header = File.ReadAllBytes(program).AsSpan(0, 10).ToArray();
    var bss = 0x100000u + (uint)(header[2] << 24 | header[3] << 16 | header[4] << 8 | header[5])
                        + (uint)(header[6] << 24 | header[7] << 16 | header[8] << 8 | header[9]);
    using var m = Start(program);
    var gif = new GifRecorder(gifPath, 640, 360);
    var steer = 0;
    for (var f = 0; f < From + Frames; f++)
    {
        if (f == 100) m.Input.KeyDown(44);                   // space: a race
        if (f == 104) m.Input.KeyUp(44);
        if (f == 110) m.Input.KeyDown(29);                   // Z: the gas, held
        var px = (int)m.Bus.Read32(bss + 8) / 256;           // the car across the road (neondrive.s: px)
        var want = px > 250 ? -1 : px < -250 ? 1 : 0;
        if (want != steer)
        {
            if (steer == -1) m.Input.KeyUp(80);
            if (steer == 1) m.Input.KeyUp(79);
            if (want == -1) m.Input.KeyDown(80);
            if (want == 1) m.Input.KeyDown(79);
            steer = want;
        }
        m.RunFrame();
        if (f >= From) gif.Add(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, [], null, null);
    }
    gif.StopAsync().GetAwaiter().GetResult();
    Report(gifPath, gif.Pictures);
}
