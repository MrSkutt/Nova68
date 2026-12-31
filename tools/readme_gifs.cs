#:project ../src/Nova68.Host/Nova68.Host.csproj
// Records the README's GIFs, as Cmd+G in the machine's window would, and its picture of NovaOS:
//   dotnet run tools/readme_gifs.cs            all of them
//   dotnet run tools/readme_gifs.cs novaos     those named (greenwood, overdrive, echovalley, silverbox, acidbox, neondrive, grandslide, updraft, wick, threemoons, skylark, dots, novaos, folio)
//
//   docs/images/greenwood.gif   Greenwood's first level, played by a bot: right held, and the jumps
//                               that bring Pip through unhurt (found by trying, since the machine
//                               runs the same way every time; searched again if the level changed)
//   docs/images/overdrive.gif   the five parts of the Overdrive demo, a moment of each; the plasma
//                               and the rotozoomer, which change every pixel, shorter and at 20 a second
//   docs/images/echovalley.gif  a moment of each of Echo Valley's scenes: the valley, the cave, the city
//                               and the sea, at 15 a second
//   docs/images/silverbox.gif   the room of Silver Box: the lamp asleep, awake, alone with the box, and all of it
//   docs/images/acidbox.gif     a moment of each of Acid Box's parts
//   docs/images/neondrive.gif   Neon Drive raced by a bot: the gas held, steering back to the middle
//                               of the road, over the hills and through the checkpoint halfway
//   docs/images/grandslide.gif  Grand Slide raced by a bot on Dockside: the lights, the start, a slide
//                               or two and the big jump over the water (in a folder of its own, so no
//                               records or season are written beside the game)
//   docs/images/updraft.gif     Updraft flown by a bot that nothing hurts (the operator's menu's setting): round
//                               the bend of the mountain and up the shaft, then the deep ice's circle
//   docs/images/wick.gif        Wick played by a bot, a moment of each floor: a brazier lit in the Store, the raft and
//                               the table in the flooded Kitchen, the Library, and the storm on the tower's top (not the end)
//   docs/images/threemoons.gif  Three Moons: a moment of a round where all three play themselves, and moons knocked
//                               out of the air by a bot in a bonus round
//   docs/images/skylark.gif  Skylark: the biplane on its way to a village, the post thrown down, and the card
//   docs/images/dots.png        the four shapes of Dots, when each has as many dots as there is room for
//   docs/images/novaos.png      NovaOS at 640 × 360, its pixels doubled: the editor, the terminal and
//                               the calculator, opened and laid out with the mouse and the keys, the
//                               drive's window and the music player (playing) put away in the Dock
//   docs/images/folio.png       Folio at 1280 × 720, a page laid out with the mouse and the keys: a headline, a line,
//                               a text in two columns with a large first letter, a picture, a line of text along
//                               an arch and a frame turned, seen at 100 %
using System.Diagnostics;
using System.Runtime.InteropServices;
using Nova68.Core;
using Nova68.Host;

var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", ".."));
if (!File.Exists(Path.Combine(root, "README.md"))) root = Directory.GetCurrentDirectory();
var images = Path.Combine(root, "docs", "images");

bool Wanted(string name) => args.Length == 0 || args.Contains(name, StringComparer.OrdinalIgnoreCase);
if (Wanted("greenwood")) Greenwood(Path.Combine(root, "HD", "examples", "asm", "greenwood", "greenwood.n68"), Path.Combine(images, "greenwood.gif"), 6.5);
if (Wanted("overdrive")) Overdrive(Path.Combine(root, "HD", "examples", "asm", "overdrive", "overdrive.n68"), Path.Combine(images, "overdrive.gif"));
string Asm(string name) => Path.Combine(root, "HD", "examples", "asm", name, name + ".n68");
if (Wanted("echovalley")) Moments(Asm("echovalley"), Path.Combine(images, "echovalley.gif"), 640, 360, [(5.5, 2.6), (0, 0), (7.5, 2.4), (19, 2.6), (7.6, 2.6)]);
if (Wanted("silverbox")) Moments(Asm("silverbox"), Path.Combine(images, "silverbox.gif"), 640, 360, [(4.5, 1.8), (3.4, 2.2), (0, 0), (2.0, 2.0)], every: 6);
if (Wanted("acidbox")) Moments(Asm("acidbox"), Path.Combine(images, "acidbox.gif"), 480, 360, [(3.0, 1.9), (3.8, 1.9), (3.4, 1.9), (3.6, 1.9), (0, 0), (2.4, 1.9), (3.2, 1.9)]);
if (Wanted("neondrive")) NeonDrive(Path.Combine(root, "HD", "examples", "asm", "neondrive", "neondrive.n68"), Path.Combine(images, "neondrive.gif"));
if (Wanted("grandslide")) GrandSlide(Path.Combine(root, "HD", "examples", "asm", "grandslide", "grandslide.n68"), Path.Combine(images, "grandslide.gif"));
if (Wanted("updraft")) Updraft(root, Path.Combine(root, "HD", "examples", "asm", "updraft", "updraft.n68"), Path.Combine(images, "updraft.gif"));
if (Wanted("wick")) Wick(root, Path.Combine(root, "HD", "examples", "asm", "wick", "wick.n68"), Path.Combine(images, "wick.gif"));
if (Wanted("threemoons")) ThreeMoons(root, Asm("threemoons"), Path.Combine(images, "threemoons.gif"));
if (Wanted("skylark")) Skylark(root, Asm("skylark"), Path.Combine(images, "skylark.gif"));
if (Wanted("dots")) Dots(Asm("dots"), Path.Combine(images, "dots.png"));
if (Wanted("novaos")) NovaOS(root, Path.Combine(images, "novaos.png"));
if (Wanted("folio")) Folio(root, Path.Combine(images, "folio.png"));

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

// ── The demos that go to their next part at Space ────────────────────

// For each of its parts: how many seconds in the moment begins, and how long it is (0: not shown), a picture every so many frames
static void Moments(string program, string gifPath, int width, int height, (double From, double Seconds)[] parts, int every = 4)
{
    using var m = Start(program);
    using var composer = new PictureComposer();
    using var gif = new GifWriter(File.Create(gifPath), width, height);
    for (var i = 0; i < 70; i++) m.RunFrame();           // past the start
    for (var p = 0; p < parts.Length; p++)
    {
        if (p > 0)
        {
            m.Input.KeyDown(44);
            m.RunFrame();
            m.RunFrame();
            m.Input.KeyUp(44);
        }
        for (var i = 0; i < (int)(parts[p].From * 60) + 4; i++) m.RunFrame();
        for (var i = 0; i < (int)(parts[p].Seconds * 60); i++)
        {
            m.RunFrame();
            if (i % every != 0) continue;
            var shown = composer.Compose(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, null, null, width, height);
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

// ── Grand Slide ──────────────────────────────────────────────────────

static void GrandSlide(string program, string gifPath)
{
    const int From = 80, Frames = 270, Every = 3;           // from a moment after the green light, 20 a second
    const uint State = 60, Ways = 32, WaysN = 64, Car = 198; // grandslide.s: state, ways, ways_n, cars
    var dir = Directory.CreateTempSubdirectory("grandslide").FullName;
    File.Copy(program, Path.Combine(dir, "grandslide.n68"));
    var dry = File.ReadAllBytes(Path.Combine(Path.GetDirectoryName(program)!, "palette.bin")).AsSpan(4, 4).ToArray();
    var header = File.ReadAllBytes(program).AsSpan(0, 10).ToArray();
    var bss = 0x100000u + (uint)(header[2] << 24 | header[3] << 16 | header[4] << 8 | header[5])
                        + (uint)(header[6] << 24 | header[7] << 16 | header[8] << 8 | header[9]);
    using (var m = Start(Path.Combine(dir, "grandslide.n68")))
    {
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); for (var i = 0; i < 4; i++) m.RunFrame(); }
        for (var i = 0; i < 90; i++) m.RunFrame();
        if (m.Bus.Read32(0xFF01_1004) != (uint)(dry[0] << 24 | dry[1] << 16 | dry[2] << 8 | dry[3])) Tap(21);   // R: dry
        Tap(44);                                             // space: a race
        while (S(State) != 2) m.RunFrame();                  // to the green light
        using var composer = new PictureComposer();
        using var gif = new GifWriter(File.Create(gifPath), 640, 360);
        m.Input.KeyDown(29);                                 // Z: the gas, held
        bool left = false, right = false;
        for (var f = 0; f < From + Frames; f++)
        {
            var n = S(WaysN);                                // steered at a point of the way four ahead
            var at = (uint)L(Ways) + (uint)((S(Car + 32) + 4) % n) * 8;
            var want = Math.Atan2((short)m.Bus.Read16(at + 2) - L(Car + 4) / 256.0, (short)m.Bus.Read16(at) - L(Car) / 256.0);
            var turn = ((int)(want / (2 * Math.PI) * 65536) - (S(Car + 24) & 0xFFFF)) & 0xFFFF;
            if (turn >= 32768) turn -= 65536;
            bool l = turn < -1500, r = turn > 1500;
            if (l != left) { if (l) m.Input.KeyDown(80); else m.Input.KeyUp(80); left = l; }
            if (r != right) { if (r) m.Input.KeyDown(79); else m.Input.KeyUp(79); right = r; }
            m.RunFrame();
            if (f < From || (f - From) % Every != 0) continue;
            var shown = composer.Compose(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, null, null, 640, 360);
            gif.Add(MemoryMarshal.Cast<byte, uint>(shown.GetPixelSpan()), Every / 60.0);
        }
        gif.Finish();
        Report(gifPath, gif.Pictures);
    }
    Directory.Delete(dir, true);
}

// ── Updraft ──────────────────────────────────────────────────────────

static void Updraft(string root, string program, string gifPath)
{
    const int Every = 4;                                    // 15 a second
    var options = new Nova68.Assembler.AssemblerOptions();
    options.IncludePaths.Add(Path.Combine(root, "sdk"));
    var symbols = Nova68.Assembler.M68kAssembler.AssembleFile(Path.ChangeExtension(program, ".s"), options).Symbols;
    var dir = Directory.CreateTempSubdirectory("updraft").FullName;
    File.Copy(program, Path.Combine(dir, "updraft.n68"));
    using var composer = new PictureComposer();
    using (var gif = new GifWriter(File.Create(gifPath), 320, 240))
    {
        // (where it starts, as the operator's menu has it: 1 the bend, 5 the circle; and which frames are shown)
        foreach (var (start, from, frames) in new[] { ((byte)1, 150, 330), ((byte)5, 100, 300) })
        {
            File.WriteAllBytes(Path.Combine(dir, "updraft.cfg"), [.. "UDO1"u8, 2, 2, 1, 3, 2, 2, 1, 2, 2, 1, 2, 2, start, 1, 0, 0]);
            using var m = Start(Path.Combine(dir, "updraft.n68"));
            double Word(string name) => (short)m.Bus.Read16(0x100000 + (uint)symbols[name]);
            for (var i = 0; i < 150; i++) m.RunFrame();
            m.Input.KeyDown(0x2C);                          // space: a game, and held it shoots
            var held = new bool[4];
            void Hold(int arrow, bool on)
            {
                if (held[arrow] == on) return;
                held[arrow] = on;
                if (on) m.Input.KeyDown(0x4F + arrow); else m.Input.KeyUp(0x4F + arrow);
            }
            for (var f = 0; f < from + frames; f++)
            {
                // Behind the middle, swaying from side to side, whichever way is forwards
                double way = Word("heading") * Math.PI * 2 / 65536, ahead = -50, aside = 42 * Math.Sin(f / 34.0);
                var dx = ahead * Math.Cos(way) - aside * Math.Sin(way) - Word("ship_x") / 64;
                var dy = ahead * Math.Sin(way) + aside * Math.Cos(way) - Word("ship_y") / 64;
                Hold(0, dx > 3); Hold(1, dx < -3); Hold(2, dy > 3); Hold(3, dy < -3);
                m.RunFrame();
                if (f < from || (f - from) % Every != 0) continue;
                var shown = composer.Compose(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, null, null, 320, 240);
                gif.Add(MemoryMarshal.Cast<byte, uint>(shown.GetPixelSpan()), Every / 60.0);
            }
        }
        gif.Finish();
        Report(gifPath, gif.Pictures);
    }
    Directory.Delete(dir, true);
}

// ── Wick ─────────────────────────────────────────────────────────────

static void Wick(string root, string program, string gifPath)
{
    const int Every = 6, Wide = 320, High = 180;            // 10 a second
    var options = new Nova68.Assembler.AssemblerOptions();
    options.IncludePaths.Add(Path.Combine(root, "sdk"));
    var symbols = Nova68.Assembler.M68kAssembler.AssembleFile(Path.ChangeExtension(program, ".s"), options).Symbols;
    var dir = Directory.CreateTempSubdirectory("wick").FullName;
    File.Copy(program, Path.Combine(dir, "wick.n68"));
    using var composer = new PictureComposer();
    using (var gif = new GifWriter(File.Create(gifPath), Wide, High))
    {
        // (the floor, a room of it to go to first, where in it he comes in, and what he does there: walk to, or leap to, a
        // place along x and y; or a number of frames to wait)
        (int X, int Y, bool Leaps) To(int x, int y) => (x, y, false);
        (int X, int Y, bool Leaps) Leap(int x, int y) => (x, y, true);
        (int X, int Y, bool Leaps) Wait(int frames) => (-frames, 0, false);
        foreach (var (floor, room, x, y, z, way) in new[]
        {
            (0, 2, 40, 224, 0, new[] { To(70, 224), To(70, 134), Wait(60), To(170, 210), Wait(10) }),
            (1, 1, 32, 224, 32, new[] { To(48, 224), Leap(100, 226), Wait(80), To(270, 246), Leap(316, 345), To(372, 352), Wait(80) }),
            (2, 1, 200, 200, 0, new[] { To(224, 270), Leap(224, 312), Leap(292, 312), To(326, 320), Wait(70), To(300, 300), Leap(300, 244), Wait(40) }),
            (3, 1, 192, 288, 0, new[] { Wait(130), To(196, 262), Wait(10) }),
        })
        {
            // (its settings: the floor it starts on, and nothing else but as it comes)
            File.WriteAllBytes(Path.Combine(dir, "wick.cfg"), [.. "WKO1"u8, (byte)floor, 0, 1, 2, 2, 2, 2, 1, 1, 1, 0, 0]);
            using var m = Start(Path.Combine(dir, "wick.n68"));
            uint At(string name) => 0x100000 + (uint)symbols[name];
            double Place(string name) => (int)m.Bus.Read32(At(name)) / 256.0;
            int Word(string name) => (short)m.Bus.Read16(At(name));
            for (var i = 0; i < 700 && Word("clock") < 60; i++) m.RunFrame();
            m.Input.KeyDown(0x2C); m.RunFrame(); m.RunFrame(); m.Input.KeyUp(0x2C);
            for (var i = 0; i < 80; i++) m.RunFrame();
            if (Word("room") != room)
            {
                m.Bus.Write16(At("go_to"), (ushort)room);
                foreach (var (name, at) in new[] { ("wick_x", x), ("wick_y", y), ("wick_z", z) }) m.Bus.Write32(At(name), (uint)at << 8);
                for (var i = 0; i < 80; i++) m.RunFrame();
            }
            var shown = 0;
            var held = new bool[4];
            void Hold(int arrow, bool on)
            {
                if (held[arrow] == on) return;
                held[arrow] = on;
                if (on) m.Input.KeyDown(0x4F + arrow); else m.Input.KeyUp(0x4F + arrow);
            }
            void Frame()
            {
                m.RunFrame();
                if (shown++ % Every != 0) return;
                var picture = composer.Compose(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, null, null, Wide, High);
                gif.Add(MemoryMarshal.Cast<byte, uint>(picture.GetPixelSpan()), Every / 60.0);
            }
            foreach (var (goX, goY, leaps) in way)
            {
                for (var i = goX; i < 0; i++) Frame();
                if (goX < 0) continue;
                if (leaps) { m.Input.KeyDown(0x2C); Frame(); Frame(); m.Input.KeyUp(0x2C); }
                for (var i = 0; i < 240; i++)
                {
                    double dx = goX - Place("wick_x"), dy = goY - Place("wick_y");
                    if (leaps ? i > 2 && Word("on_ground") != 0 : Math.Abs(dx) < 3 && Math.Abs(dy) < 3) break;
                    Hold(0, dx > 2); Hold(1, dx < -2); Hold(2, dy > 2); Hold(3, dy < -2);
                    Frame();
                }
                for (var i = 0; i < 4; i++) Hold(i, false);
            }
        }
        gif.Finish();
        Report(gifPath, gif.Pictures);
    }
    Directory.Delete(dir, true);
}

// ── Three Moons ──────────────────────────────────────────────────────

static void ThreeMoons(string root, string program, string gifPath)
{
    const int Every = 5, Wide = 400, High = 225;            // 12 a second
    var options = new Nova68.Assembler.AssemblerOptions();
    options.IncludePaths.Add(Path.Combine(root, "sdk"));
    var symbols = Nova68.Assembler.M68kAssembler.AssembleFile(Path.ChangeExtension(program, ".s"), options).Symbols;
    var dir = Directory.CreateTempSubdirectory("threemoons").FullName;
    File.Copy(program, Path.Combine(dir, "threemoons.n68"));
    using var composer = new PictureComposer();
    using (var m = Start(Path.Combine(dir, "threemoons.n68")))
    using (var gif = new GifWriter(File.Create(gifPath), Wide, High))
    {
        uint At(string name) => 0x100000 + (uint)(long)symbols[name];
        int Word(string name) => (short)m.Bus.Read16(At(name));
        void Set(string name, int value) => m.Bus.Write16(At(name), (ushort)value);
        int White(string field) => (short)m.Bus.Read16(At("fighters") + (uint)(long)symbols[field]);
        var shown = 0;
        void Frame(bool seen)
        {
            m.RunFrame();
            if (!seen || shown++ % Every != 0) return;
            var picture = composer.Compose(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, null, null, Wide, High);
            gif.Add(MemoryMarshal.Cast<byte, uint>(picture.GetPixelSpan()), Every / 60.0);
        }
        void To(int state) { for (var i = 0; i < 1000 && Word("state") != state; i++) Frame(false); }

        for (var i = 0; i < 700 && Word("clock") < 60; i++) Frame(false);
        m.Input.KeyDown(0x1E); for (var i = 0; i < 4; i++) Frame(false); m.Input.KeyUp(0x1E);     // 1: a game
        Set("level", 4);
        To(2);
        m.Bus.Write16(At("fighters") + (uint)(long)symbols["FT_WHO"], 0);                             // (White plays itself)
        m.Bus.Write16(At("fighters") + (uint)(long)symbols["FT_WINS"], 3);
        for (var i = 0; i < 120; i++) Frame(false);
        for (var i = 0; i < 280; i++) Frame(true);

        // the bonus round: to the nearest moon that comes, with the blow for its height
        m.Bus.Write16(At("fighters") + (uint)(long)symbols["FT_WHO"], 1);
        m.Bus.Write16(At("fighters") + (uint)(long)symbols["FT_POINTS"], 5);
        Set("level", 2); Set("time", 2);
        To(8);
        for (var i = 0; i < 600 && Word("bonus_step") == 0; i++) Frame(false);
        var held = new List<int>();
        for (int i = 0, wait = 0; i < 430; i++)
        {
            Frame(i >= 200);
            if (wait > 0) { if (--wait == 0) { held.ForEach(m.Input.KeyUp); held.Clear(); } continue; }
            if (White("FT_MOVE") > 2) continue;
            int Thing(int t, string field) => (short)m.Bus.Read16(At("things") + (uint)(t * 24 + (long)symbols[field]));
            var near = Enumerable.Range(0, 8).Where(t => Thing(t, "BT_KIND") == 1)
                .Select(t => (X: Thing(t, "BT_X") - White("FT_POS"), Y: Thing(t, "BT_Y"), V: (int)m.Bus.Read32(At("things") + (uint)(t * 24 + (long)symbols["BT_VX"])) / 65536.0))
                .Where(t => t.X * t.V < 0).OrderBy(t => Math.Abs(t.X)).ToList();
            if (near.Count == 0) continue;
            var (x, y, v) = near[0];
            if (x * White("FT_FACE") <= 0 || Math.Abs(x) - 9 * Math.Abs(v) >= (y > 80 ? 74 : y > 30 ? 66 : 54)) continue;
            held.AddRange(y > 80 ? [0x1B] : y > 30 ? [0x1D] : [0x51, 0x1D]);
            held.ForEach(m.Input.KeyDown);
            wait = 6;
        }
        gif.Finish();
        Report(gifPath, gif.Pictures);
    }
    Directory.Delete(dir, true);
}

// ── Skylark ──────────────────────────────────────────────────────────

static void Skylark(string root, string program, string gifPath)
{
    const int Every = 5, Wide = 400, High = 225;            // 12 a second
    var options = new Nova68.Assembler.AssemblerOptions();
    options.IncludePaths.Add(Path.Combine(root, "sdk"));
    var symbols = Nova68.Assembler.M68kAssembler.AssembleFile(Path.ChangeExtension(program, ".s"), options).Symbols;
    var dir = Directory.CreateTempSubdirectory("skylark").FullName;
    File.Copy(program, Path.Combine(dir, "skylark.n68"));
    using var composer = new PictureComposer();
    using (var m = Start(Path.Combine(dir, "skylark.n68")))
    using (var gif = new GifWriter(File.Create(gifPath), Wide, High))
    {
        uint At(string name) => 0x100000 + (uint)(long)symbols[name];
        uint Long(string name) => m.Bus.Read32(At(name));
        int Word(string name) => (short)m.Bus.Read16(At(name));
        var held = new HashSet<byte>();
        void Key(byte key, bool on)
        {
            if (on && held.Add(key)) m.Input.KeyDown(key);
            else if (!on && held.Remove(key)) m.Input.KeyUp(key);
        }
        int shown = 0, away = 0;
        double far = 1e9;
        void Frame(bool seen)
        {
            // towards the village, and the bag is thrown when it would land on its square
            var goal = At("goal");
            int To(uint offset, string name) => (int)((m.Bus.Read32(goal + offset) - Long(name)) << 11) >> 11;
            int dx = To(0, "pos_x"), dy = To(4, "pos_y");
            var turn = (short)((int)(Math.Atan2(-dx, dy) / Math.PI * 32768) - (short)(Long("yaw") >> 16));
            far = Math.Sqrt((double)dx * dx + (double)dy * dy);
            if (far < 150_000 && Math.Abs((int)turn) > 5000) away = 150;
            var steers = far > 25_000 && away-- <= 0 && Word("mode") == 1;
            var ahead = turn - ((int)Long("roll") >> 16) / 5;
            Key(0x50, steers && ahead > 350 && turn > 0);
            Key(0x4F, steers && ahead < -350 && turn < 0);
            var climb = (int)m.Bus.Read32(goal + 8) - 6_500 - (int)Long("pos_z");
            Key(0x52, Word("mode") == 1 && climb > 1200);
            Key(0x51, Word("mode") == 1 && climb < -1200);
            Key(0x2C, Word("mode") == 1 && Word("sight_is") == 1);
            m.RunFrame();
            if (!seen || shown++ % Every != 0) return;
            var picture = composer.Compose(m.Screen, m.Video.ScreenWidth, m.Video.ScreenHeight, null, null, Wide, High);
            gif.Add(MemoryMarshal.Cast<byte, uint>(picture.GetPixelSpan()), Every / 60.0);
        }
        for (var i = 0; i < 700 && Long("last_vbl") == 0; i++) m.RunFrame();
        Frame(false);
        m.Input.KeyDown(0x28); for (var i = 0; i < 4; i++) m.RunFrame(); m.Input.KeyUp(0x28);         // the post
        for (var i = 0; i < 900; i++) Frame(false);                                                  // (what the keys do has gone)
        for (var i = 0; i < 9000 && !(far < 400_000 && Word("card_step") == 0); i++) Frame(false);
        var before = Long("delivered");
        for (var i = 0; i < 900 && Long("delivered") == before; i++) Frame(true);
        for (var i = 0; i < 160; i++) Frame(true);
        gif.Finish();
        Report(gifPath, gif.Pictures);
    }
    Directory.Delete(dir, true);
}

// ── NovaOS ───────────────────────────────────────────────────────────

// ── Dots ─────────────────────────────────────────────────────────────

// Its four shapes beside and under each other, each when the counter has stopped
static void Dots(string program, string pngPath)
{
    using var m = Start(program);
    int w = 640, h = 480;
    var pixels = new uint[w * 2 * h * 2];
    int[] at = [900, 900, 1500, 1400];                  // (a scene is 1792 frames, and goes the same way every time)
    var frame = 0;
    void Frames(int n) { for (var i = 0; i < n; i++, frame++) m.RunFrame(); }
    Frames(90);
    for (var k = 0; k < at.Length; k++)
    {
        Frames(at[k]);
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
                pixels[(k / 2 * h + y) * w * 2 + k % 2 * w + x] = 0xFF00_0000 | (m.Screen[y * w + x] & 0xFF_FFFF);
        m.Input.KeyDown(44); Frames(4); m.Input.KeyUp(44); Frames(4);
    }
    using var composer = new PictureComposer();
    File.WriteAllBytes(pngPath, PictureComposer.Png(composer.Compose(pixels, w * 2, h * 2, null, null, w * 2, h * 2)));
    Console.WriteLine($"{Path.GetFileName(pngPath)}: {w * 2} × {h * 2}, {new FileInfo(pngPath).Length / 1e3:0} kB");
}

// A drive of HD's own files, as git has them: no one's desktop or settings
static string CleanDrive(string root)
{
    var drive = Path.Combine(Path.GetTempPath(), $"nova68-novaos-{Guid.NewGuid():N}");
    var git = Process.Start(new ProcessStartInfo("git", "ls-files -z HD") { WorkingDirectory = root, RedirectStandardOutput = true })!;
    foreach (var f in git.StandardOutput.ReadToEnd().Split('\0', StringSplitOptions.RemoveEmptyEntries))
    {
        var to = Path.Combine(drive, Path.GetRelativePath("HD", f));
        Directory.CreateDirectory(Path.GetDirectoryName(to)!);
        File.Copy(Path.Combine(root, f), to);
    }
    git.WaitForExit();
    return drive;
}

static void NovaOS(string root, string pngPath)
{
    var drive = CleanDrive(root);
    try
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive);
        m.Host.SongReader = (path, tune) => Nova68.Music.SongFiles.ToN68s(path, tune);
        m.Host.SoundReader = (path, tune) => Nova68.Music.SoundFiles.Open(path, tune);
        m.Host.SongInfoReader = Nova68.Music.SongFiles.Info;
        m.Host.BootPath = "system/apps/terminal.app";      // NovaOS, with the terminal open
        m.Reset();
        void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
        void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
        void Type(string text)                              // (a letter drawn takes about a frame)
        {
            for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); }
        }
        void Run(string line) { Type(line); Key(0x28); Frames(20); }
        void Mouse(int x, int y, bool? down = null) { m.Input.MouseMove(x, y); if (down is { } d) m.Input.MouseButton(0, d); Frames(3); }
        void Click(int x, int y) { Mouse(x, y); Frames(30); Mouse(x, y, true); Mouse(x, y, false); Frames(5); }
        void Drag(int x0, int y0, int x1, int y1)
        {
            Mouse(x0, y0); Frames(30);
            Mouse(x0, y0, true); Mouse((x0 + x1) / 2, (y0 + y1) / 2); Mouse(x1, y1); Mouse(x1, y1, false);
            Frames(5);
        }

        Frames(120);
        Click(81, 54);                                      // the drive's window into the Dock
        Frames(60);
        Run("cd /examples/asm/greenwood");
        Run("open /examples/basic/acid_sunrise.n68s");      // the player, playing, into the Dock too
        Frames(120);
        Click(128, 30);
        Frames(60);
        Run("edit greenwood.s");                            // the editor, over the terminal (90, 71, 501 × 241)
        Frames(30);
        Drag(380, 81, 294, 32);                             // to the top left, smaller
        Drag(500, 258, 410, 238);
        Click(500, 81);                                     // the terminal: smaller, below it
        Drag(574, 306, 404, 206);
        Drag(250, 81, 280, 180);
        Run("calculator");                                  // the calculator at the right, a sum done
        Frames(30);
        Drag(320, 30, 533, 30);
        Type("1280*720=");
        Frames(30);
        Click(360, 180);                                    // the terminal: the Basic examples, in their colours
        Run("clear");
        Run("ls /examples/basic");
        Mouse(604, 289);                                    // the pointer on the calculator's =
        Frames(30);

        int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight;
        var pixels = m.Screen.ToArray().Select(p => 0xFF00_0000 | (p & 0xFF_FFFF)).ToArray();
        using var composer = new PictureComposer();
        var (sw, sh) = PictureComposer.SizeFor(w, h, false, 720);
        File.WriteAllBytes(pngPath, PictureComposer.Png(composer.Compose(pixels, w, h, null, null, sw, sh)));
        Console.WriteLine($"{Path.GetFileName(pngPath)}: {sw} × {sh}, {new FileInfo(pngPath).Length / 1e3:0} kB");
    }
    finally { Directory.Delete(drive, true); }
}

// ── Folio ────────────────────────────────────────────────────────────

static void Folio(string root, string pngPath)
{
    var drive = CleanDrive(root);
    try
    {
        var cfg = new List<byte>("NOS5"u8.ToArray());       // NovaOS at 1280 × 720: Folio is made for it
        void Word(int v) { cfg.Add((byte)(v >> 8)); cfg.Add((byte)v); }
        for (var i = 0; i < 6; i++) Word(0);
        Word(1);
        cfg.AddRange(new byte[128]);
        Word(0);
        File.WriteAllBytes(Path.Combine(drive, "system", "novaos.cfg"), [.. cfg]);
        File.Copy(Path.Combine(root, "docs", "images", "greenwood.png"), Path.Combine(drive, "greenwood.png"));   // a picture to place

        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive);
        m.Host.BootPath = "system/apps/folio.app";
        m.Reset();
        void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
        void Key(int code, int with = 0)
        {
            if (with != 0) { m.Input.KeyDown(with); Frames(1); }
            m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(2);
            if (with != 0) { m.Input.KeyUp(with); Frames(1); }
            Frames(6);
        }
        void Type(string text)                              // (as a fast hand types: a long text is laid out again at each letter)
        {
            for (var i = 0; i < text.Length; i += 3) { m.Input.Text(text.Substring(i, Math.Min(3, text.Length - i))); Frames(12); }
            Frames(30);
        }
        void Mouse(int x, int y, bool? down = null) { m.Input.MouseMove(x, y); if (down is { } d) m.Input.MouseButton(0, d); Frames(3); }
        void Click(int x, int y) { Mouse(x, y); Frames(20); Mouse(x, y, true); Mouse(x, y, false); Frames(18); }
        void Drag(int x0, int y0, int x1, int y1)
        {
            Mouse(x0, y0); Frames(20);
            Mouse(x0, y0, true); Mouse((x0 + x1) / 2, (y0 + y1) / 2); Mouse(x1, y1); Mouse(x1, y1, false);
            Frames(18);
        }
        // The bar (y 87): the tools, the size, the alignments, the columns, the zoom; the menus at 309 (Folio),
        // 350 (Text) and 436 (Frame). The page seen whole: a millimetre 1.66 pixels, its corner at 487, 138.
        const int Return = 0x28, Esc = 0x29, Cmd = 0xE3, BarY = 87, Text = 147, Picture = 198, Line = 298, Size = 443, Centre = 586, Justify = 683;
        void Points(int n) { Click(Size, BarY); Type($"{n}"); Key(Return); }
        void Away() { Key(Esc); Frames(10); Click(900, 600); }   // typing ended, nothing chosen
        void Menu(int x, int y) { Click(x, 8); Click(x + 21, y); Frames(20); }

        Frames(150);
        Points(40); Click(Centre, BarY);                    // the headline
        Click(Text, BarY); Drag(511, 161, 816, 207);
        Type("The Nova Gazette");
        Away();
        Points(12);                                         // under it, in italics
        Click(Text, BarY); Drag(511, 209, 816, 221);
        Key(0x0C, Cmd);
        Type("Laid out in Folio, on a 68040 that never was");
        Away();
        Click(Line, BarY); Drag(511, 225, 816, 225);        // a line across
        Click(900, 600);
        Points(11); Click(Justify, BarY);                   // the text: justified, its first letter large
        Click(Text, BarY); Drag(511, 234, 697, 345);
        Points(30); Type("N"); Points(11);
        Type("ova 68 is a computer that never was: a 68040 with a sound chip of thirty-two voices, sprites, tiles and a line list, and a desktop of its own. Its office writes, counts, files and lays out pages, and prints them on its own printers.");
        Key(Return);
        Type("Frames of text and of pictures are put where they are wanted. A letter has a size and a font of its own, a frame is turned, and a line of text follows an arc. A page made in Calamus on an Atari ST opens here as it was.");
        Key(Return);
        Type("Write keeps the words, Calc the sums, Cards the addresses, Base the tables and Show the slides. Folio puts them on a page.");
        Key(Esc); Frames(10);
        Click(777, BarY);                                   // in two columns
        Click(900, 600);
        Click(Picture, BarY); Drag(711, 234, 816, 293);     // a picture frame, and Place Picture
        Menu(309, 137);
        Type("greenwood.png"); Key(Return);
        Frames(400);                                        // (the host reads the PNG, Folio takes its colours)
        Click(900, 600);
        Click(756, BarY);                                   // one column again for what is drawn next
        Points(18); Click(Centre, BarY);
        Click(Text, BarY); Drag(711, 300, 816, 350);
        Type("made on a 68040");
        Key(Esc); Frames(10);
        Menu(350, 202);                                     // Text: Along an Arch
        Click(900, 600);
        Points(20);
        Click(Text, BarY); Drag(711, 372, 816, 400);
        Type("New: Folio");
        Key(Esc); Frames(10);
        Menu(436, 110);                                     // Frame: Turn Left
        Click(900, 600);
        Click(1163, BarY);                                  // at 100 %
        Frames(200);
        Mouse(1200, 500);
        Frames(30);

        int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight;
        var pixels = m.Screen.ToArray().Select(p => 0xFF00_0000 | (p & 0xFF_FFFF)).ToArray();
        using var composer = new PictureComposer();
        File.WriteAllBytes(pngPath, PictureComposer.Png(composer.Compose(pixels, w, h, null, null, w, h)));
        Console.WriteLine($"{Path.GetFileName(pngPath)}: {w} × {h}, {new FileInfo(pngPath).Length / 1e3:0} kB");
    }
    finally { Directory.Delete(drive, true); }
}
