#:project ../src/Nova68.Host/Nova68.Host.csproj
#:project ../src/Nova68.Basic/Nova68.Basic.csproj
#:property PublishAot=false
// Takes the pictures of the manual's chapter Your First Game (docs/manual/12-first-game.md): builds each step in
// HD/examples/basic/firstgame, plays it with a bot that reads where the stars and the rocks are, and saves a moment
// of it, its dots doubled, as docs/manual/figures/first-1.png to first-8.png. After a change to a step or its pictures:
//   dotnet run tools/first_game_pictures.cs
using System.Buffers.Binary;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Host;

var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", ".."));
if (!File.Exists(Path.Combine(root, "README.md"))) root = Directory.GetCurrentDirectory();
const int Space = 0x2C, Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52;
var composer = new PictureComposer();

foreach (var source in Directory.GetFiles(Path.Combine(root, "HD", "examples", "basic", "firstgame"), "step*.bas").Order())
{
    var step = Path.GetFileName(source)[4] - '0';
    var options = new AssemblerOptions();
    options.IncludePaths.Add(Path.Combine(root, "sdk"));
    var r = BasicCompiler.CompileFile(source, options);
    if (!r.Success) { Console.Error.WriteLine(string.Join("\n", r.Errors)); return 1; }
    var names = r.Assembly.Symbols;
    var drive = Directory.CreateTempSubdirectory("firstgame").FullName;     // (its best score is its own)
    try
    {
        File.WriteAllBytes(Path.Combine(drive, "game.n68"), r.Assembly.Output);
        File.WriteAllText(Path.Combine(drive, "best.txt"), "240\n");
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive);
        m.Host.BootPath = "game.n68";
        m.Reset();
        void Frames(int n) { for (; n > 0; n--) m.RunFrame(); }
        double Number(int at) => BinaryPrimitives.ReadDoubleBigEndian(m.Bus.Ram.AsSpan(at, 8));
        double V(string name) => names.TryGetValue("V_" + name, out var at) ? Number(0x100000 + (int)at) : 0;
        double A(string name, int i) => Number((int)m.Bus.Read32(0x100000 + (uint)names["A_" + name]) + 12 + 8 * i);
        void Hold(int key, int frames) { m.Input.KeyDown(key); Frames(frames); m.Input.KeyUp(key); Frames(2); }

        // Flies to the star that is easiest to reach and away from the rocks, until it is so
        void Play(Func<bool> until)
        {
            var held = new HashSet<int>();
            for (var i = 0; i < 20000 && !until(); i++)
            {
                double x = V("X"), y = V("Y"), dx = 0, dy = 150 - y;
                var star = Enumerable.Range(1, 4).Select(n => (X: A("STARX", n), Y: A("STARY", n))).Where(s => s.Y > -10 && s.Y < y + 10)
                    .OrderBy(s => Math.Abs(s.X - x) - s.Y).FirstOrDefault();
                if (star.X > 0) dx = star.X - x;
                if (step >= 6)
                    foreach (var n in Enumerable.Range(1, 4))
                    {
                        double rx = A("ROCKX", n) - x, ry = y - A("ROCKY", n);
                        if (Math.Abs(rx) < 26 && ry > -14 && ry < 60) dx = rx > 0 && x > 40 || x > 290 ? -40 : 40;
                    }
                var want = new HashSet<int>();
                if (dx < -3) want.Add(Left); else if (dx > 3) want.Add(Right);
                if (dy < -3) want.Add(Up); else if (dy > 3) want.Add(Down);
                foreach (var k in held.Except(want).ToList()) { m.Input.KeyUp(k); held.Remove(k); }
                foreach (var k in want.Except(held).ToList()) { m.Input.KeyDown(k); held.Add(k); }
                Frames(1);
            }
            foreach (var k in held) m.Input.KeyUp(k);
        }
        int Falling(string what, double from = 20, double to = 140) => Enumerable.Range(1, 4).Count(n => A(what, n) > from && A(what, n) < to);

        Frames(40);
        switch (step)
        {
            case 2: Hold(Right, 26); m.Input.KeyDown(Up); Frames(18); break;
            case 3: for (var i = 0; i < 400 && V("STARY") < 84; i++) Frames(1); Hold(Left, 9); break;
            case 4: for (var i = 0; i < 2000 && Falling("STARY") < 4; i++) Frames(1); Hold(Right, 12); break;
            case 5: Play(() => V("SCORE") >= 60 && Falling("STARY") >= 3); break;
            case 6: Play(() => V("SCORE") >= 80 && Falling("STARY") >= 2 && Falling("ROCKY") >= 3 && V("SAFE") == 0); Frames(1); break;
            case 7: Frames(20); break;
            case 8: Frames(20); Hold(Space, 4); Play(() => V("LEVEL") >= 3 && Falling("STARY") >= 3 && Falling("ROCKY") >= 3 && V("SAFE") == 0); break;
        }
        int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight;
        var pixels = m.Screen.ToArray().Take(w * h).Select(p => 0xFF000000 | (uint)p).ToArray();
        var png = Path.Combine(root, "docs", "manual", "figures", $"first-{step}.png");
        File.WriteAllBytes(png, PictureComposer.Png(composer.Compose(pixels, w, h, null, null, 2 * w, 2 * h)));
        Console.WriteLine($"{Path.GetFileName(png)}: {w} x {h}, score {V("SCORE")}, ships {V("LIVES")}, {new FileInfo(png).Length} bytes");
    }
    finally { Directory.Delete(drive, true); }
}
return 0;
