#:project ../src/Nova68.Host/Nova68.Host.csproj
#:project ../src/Nova68.Basic/Nova68.Basic.csproj
#:property PublishAot=false
// Takes the pictures of the game in the manual's chapters Your First Game (docs/manual/12-first-game.md) and Make It
// Your Own (13-make-it-your-own.md): builds each step in HD/examples/basic/firstgame, plays it with a bot that reads
// where the stars and the rocks are, and saves a moment of it, its dots doubled, as docs/manual/figures/first-1.png to
// first-8.png and own-1.png, own-4.png and own-5.png (the other two look the same). After a change to a step or its
// pictures:
//   dotnet run tools/first_game_pictures.cs            all of them
//   dotnet run tools/first_game_pictures.cs own        those whose names begin so
// (The tools' windows in the second chapter are tools/tool_pictures.cs's.)
using System.Buffers.Binary;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Host;

var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", ".."));
if (!File.Exists(Path.Combine(root, "README.md"))) root = Directory.GetCurrentDirectory();
const int Space = 0x2C, Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52;
var composer = new PictureComposer();

var folder = Path.Combine(root, "HD", "examples", "basic", "firstgame");
foreach (var source in Directory.GetFiles(folder, "step*.bas").Order().Concat(Directory.GetFiles(folder, "your*.bas").Order()))
{
    var own = Path.GetFileName(source).StartsWith("your", StringComparison.Ordinal);
    var step = Path.GetFileName(source)[4] - '0' + (own ? 8 : 0);           // 1–8, and the second chapter's 9–13
    var name = own ? $"own-{step - 8}" : $"first-{step}";
    if (step is 10 or 11 || args.Length > 0 && !name.StartsWith(args[0], StringComparison.Ordinal)) continue;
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
        File.Copy(Path.Combine(folder, "mysong.n68s"), Path.Combine(drive, "mysong.n68s"));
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
                if (step == 13) { if (x < 52) dx = 40; else if (x > 268) dx = -40; }                 // the cliffs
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
            case 9: Frames(20); Hold(Space, 4); Play(() => V("SCORE") >= 40 && Falling("STARY") >= 3 && Falling("ROCKY") >= 2 && V("SAFE") == 0); break;
            case 12 or 13:
                Frames(20); Hold(Space, 4);
                var shooting = false;
                Play(() =>
                {
                    if (!shooting && V("SCORE") >= 100) { shooting = true; m.Input.KeyDown(Space); }
                    return V("SCORE") >= 150 && V("SAUCERY") is > 30 and < 90 && V("BOOM") is > 6 and < 20 && Falling("STARY") >= 2 && V("SAFE") == 0
                        && Enumerable.Range(1, 3).Count(n => A("SHOTY", n) > 20) >= 2 && (step == 12 || V("WAY") is > 110 and < 230)
                        && Enumerable.Range(1, 4).All(n => A("ROCKY", n) is < -10 or > 26);              // (none over the score)
                });
                break;
        }
        int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight;
        var pixels = m.Screen.ToArray().Take(w * h).Select(p => 0xFF000000 | (uint)p).ToArray();
        var png = Path.Combine(root, "docs", "manual", "figures", name + ".png");
        File.WriteAllBytes(png, PictureComposer.Png(composer.Compose(pixels, w, h, null, null, 2 * w, 2 * h)));
        Console.WriteLine($"{Path.GetFileName(png)}: {w} x {h}, score {V("SCORE")}, ships {V("LIVES")}, {new FileInfo(png).Length} bytes");
    }
    finally { Directory.Delete(drive, true); }
}
return 0;
