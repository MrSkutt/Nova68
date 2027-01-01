using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>New Game, in the editor (File → New Basic Game, New Assembler Game) and in NovaOS (New → Basic Game,
/// Assembler Game): a game to start from in a folder of its own, its pictures beside it, that builds and plays as
/// it is: a title screen, a ship flown, stars and rocks falling, game over, the best score kept in a file.</summary>
[Collection(nameof(CpuCollection))]
public class NewGameTests
{
    private const int Space = 0x2C, LeftAlt = 0xE2, KeyX = 0x1B;
    private const uint Sprites = 0xFF012000;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static string Templates => Path.Combine(Root(), "HD", "system", "templates");

    // Whether sprite n is on (SPR_CTRL's bit 0)
    private static bool On(Machine m, int n) => (m.Bus.Read32(Sprites + (uint)(n * 0x20)) >> 16 & 1) != 0;

    private static bool Shows(Machine m, string text)
    {
        var key = Encoding.UTF8.GetBytes(text);
        var ram = m.Bus.Ram;
        for (var i = 0x100000; i < ram.Length - key.Length; i++)
            if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
        return false;
    }

    [Theory]
    [InlineData(true, 1)]                   // Basic: the ship is sprite 1 …
    [InlineData(false, 0)]                  // … the assembler's sprite 0; the stars 10 on, the explosion 30
    public void The_editors_New_Game_makes_a_game_that_builds_and_plays_to_game_over(bool basic, int ship)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-newgame-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            var source = AppTemplate.MakeGame(Templates, dir, " Comet Catcher ", basic);
            var folder = Path.Combine(dir, "Comet Catcher");
            Assert.Equal(Path.Combine(folder, "Comet Catcher" + (basic ? ".bas" : ".s")), source);
            var text = File.ReadAllText(source);
            Assert.DoesNotContain("{name}", text);
            Assert.StartsWith("; Comet Catcher\n", text);
            var pictures = Directory.GetFiles(Path.Combine(Templates, "Game"), basic ? "*.png" : "*.n68i");
            Assert.Equal(4, pictures.Length);
            foreach (var p in pictures)                                     // its pictures, as they are
                Assert.Equal(File.ReadAllBytes(p), File.ReadAllBytes(Path.Combine(folder, Path.GetFileName(p))));
            Assert.Empty(Directory.GetFiles(folder, basic ? "*.n68i" : "*.png"));   // (only its language's)
            Assert.Throws<IOException>(() => AppTemplate.MakeGame(Templates, dir, "Comet Catcher", basic));

            var program = Path.ChangeExtension(source, ".n68");
            Assert.Null(Nova68.Basic.ProgramBuilder.Build(source, program, [Path.Combine(Root(), "sdk")]));

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(folder);
            m.Host.BootPath = Path.GetFileName(program);
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            Assert.Equal(0, m.Video.CurrentMode);                           // 320 × 180
            Assert.True(Shows(m, "COMET CATCHER"));                          // its title, in capitals
            Assert.True(On(m, ship));                                       // the ship on the title …
            Assert.False(On(m, 10));                                        // … no stars yet
            m.Input.KeyDown(Space); Frames(4); m.Input.KeyUp(Space);
            Frames(240);
            Assert.True(On(m, 10));                                         // playing: the stars fall

            // The ship left in the middle: the rocks take its ships, and game over keeps the best score
            var best = Path.Combine(folder, "best.txt");
            for (var i = 0; i < 12000 && !File.Exists(best); i += 60) Frames(60);
            Assert.True(File.Exists(best), "no game over");
            Assert.True(int.Parse(File.ReadAllText(best).Trim()) > 0);
            Frames(60);
            Assert.False(On(m, 10));                                        // the stars gone at game over
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData(8, true)]                   // New's items: Folder, File, Disk Image, a line, Basic Program, Assembler Source,
    [InlineData(9, false)]                  // a line, Basic App, Assembler App, Form, a line, Basic Game, Assembler Game
    public void NovaOS_New_Game_makes_the_same_game_that_builds_and_runs(int item, bool basic)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-newgame-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "editor.app"), Path.Combine(dir, "system", "apps", "editor.app"));
        foreach (var f in Directory.GetFiles(Templates, "*", SearchOption.AllDirectories))
        {
            var to = Path.Combine(dir, "system", "templates", Path.GetRelativePath(Templates, f));
            Directory.CreateDirectory(Path.GetDirectoryName(to)!);
            File.Copy(f, to);
        }
        try
        {
            using var m = new Machine();
            var loaded = new List<string>();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Builder = (src, prg) => Nova68.Basic.ProgramBuilder.Build(src, prg, [Path.Combine(Root(), "sdk")]);
            m.Host.AppLoaded += (path, _) => loaded.Add(path);
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(20);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
            }
            Frames(90);
            Click(137, 8);                                                  // New
            Click(160, 18 + 3 + 17 * item + 7 * 3 + 8);                     // (three lines above the games)
            Frames(60);

            var folder = Path.Combine(dir, "untitled game");
            var source = Path.Combine(folder, "untitled game" + (basic ? ".bas" : ".s"));
            var text = File.ReadAllText(source);
            Assert.StartsWith("; untitled game\n", text);
            Assert.DoesNotContain("{name}", text);
            Assert.Equal(File.ReadAllText(Path.Combine(Templates, basic ? "Basic Game.bas" : "Assembler Game.s")).Replace("{name}", "untitled game"), text);
            foreach (var p in Directory.GetFiles(Path.Combine(Templates, "Game"), basic ? "*.png" : "*.n68i"))
                Assert.Equal(File.ReadAllBytes(p), File.ReadAllBytes(Path.Combine(folder, Path.GetFileName(p))));
            Assert.Contains(loaded, p => p.EndsWith("system/apps/editor.app"));     // opened in the editor

            m.Input.KeyDown(LeftAlt); Frames(2);                            // Alt+X: built and run
            m.Input.KeyDown(KeyX); Frames(3); m.Input.KeyUp(KeyX); Frames(2);
            m.Input.KeyUp(LeftAlt);
            Frames(300);
            Assert.True(File.Exists(Path.Combine(folder, "untitled game.n68")));
            Assert.Equal(0, m.Video.CurrentMode);                           // the game runs, 320 × 180
            Assert.True(Shows(m, "UNTITLED GAME"));
        }
        finally { Directory.Delete(dir, true); }
    }
}
