using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class PulsarTests
{
    private const int FieldX = 10, BricksY = 44, BrickW = 28, BrickH = 10, Cols = 13, PaddleW = 52, PaddleY = 252, FieldBottom = 268;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "pulsar.s"), options).Symbols;
    });

    [Fact]
    public void Pulsar_launches_breaks_cracks_rings_bounces_pulses_clears_a_level_loses_and_ends()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "pulsar.app"), Path.Combine(dir, "system", "apps", "pulsar.app"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/pulsar.app";
            uint app = 0;
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            var sym = Symbols.Value;
            uint At(string name) => app + (uint)sym[name];
            int Word(string name) => (short)m.Bus.Read16(At(name));
            int Long(string name) => (int)m.Bus.Read32(At(name));
            void SetWord(string name, int v) => m.Bus.Write16(At(name), (ushort)v);
            void SetLong(string name, int v) => m.Bus.Write32(At(name), (uint)v);
            byte Brick(int row, int col) => m.Bus.Read8(At("bricks") + (uint)(row * Cols + col));
            void SetBrick(int row, int col, int v) => m.Bus.Write8(At("bricks") + (uint)(row * Cols + col), (byte)v);
            int Bricks() => Enumerable.Range(0, Cols * 9).Count(i => m.Bus.Read8(At("bricks") + (uint)i) != 0);
            void Ball(int x, int y, double vx, double vy)
            {
                SetLong("bx", x << 16); SetLong("by", y << 16);
                SetLong("vx", (int)(vx * 65536)); SetLong("vy", (int)(vy * 65536));
            }
            void Type(string c) { m.Input.Text(c); Frames(3); }
            // Under crystal (row, col), going straight up
            void Under(int row, int col) => Ball(FieldX + col * BrickW + 10, BricksY + row * BrickH + 20, 0, -2);

            Assert.Equal(0, Word("state"));                         // on the paddle
            Assert.Equal(65, Word("left"));                         // First Light: five rows
            Type(" ");                                              // sent off: up
            Assert.Equal(1, Word("state"));
            Assert.True(Long("vy") < 0);

            Under(6, 6);                                            // a crystal broken: its points, the charge
            Frames(6);
            Assert.Equal(0, Brick(6, 6));
            Assert.True(Long("vy") > 0, "turned back down");
            Assert.Equal(10, Long("score"));
            Assert.Equal(1, Word("charge"));
            Assert.Equal(64, Word("left"));

            SetBrick(6, 6, 7); SetWord("left", 65);                 // a white one: cracked, then broken
            Under(6, 6);
            Frames(6);
            Assert.Equal(8, Brick(6, 6));
            Under(6, 6);
            Frames(6);
            Assert.Equal(0, Brick(6, 6));
            Assert.Equal(40, Long("score"));

            SetBrick(6, 6, 9);                                      // steel: rings, stays
            Under(6, 6);
            Frames(6);
            Assert.Equal(9, Brick(6, 6));
            Assert.True(Long("vy") > 0);
            SetBrick(6, 6, 0);

            SetWord("paddle", 100);                                 // off the paddle: its left end left, its right end right
            Ball(98, PaddleY - 10, 0, 2);
            Frames(3);
            Assert.True(Long("vy") < 0 && Long("vx") < 0, $"{Long("vx")}, {Long("vy")}");
            SetWord("paddle", 100);
            Ball(100 + PaddleW - 2, PaddleY - 10, 0, 2);
            Frames(3);
            Assert.True(Long("vy") < 0 && Long("vx") > 0, $"{Long("vx")}, {Long("vy")}");

            SetWord("paddle", 150);                                 // Left held: the paddle goes left
            m.Input.KeyDown(0x50); Frames(5); m.Input.KeyUp(0x50);
            Assert.Equal(150 - 5 * 6, Word("paddle"));

            var before = Bricks();                                  // the pulse, charged: the crystals round it break
            SetWord("charge", 12);
            Ball(180, 140, 0, 0.5);
            Type(" ");
            Assert.True(Word("pulse_r") > 0);
            Assert.Equal(0, Word("charge"));
            Frames(16);
            Assert.Equal(0, Word("pulse_r"));
            Assert.Equal(0, Word("charge"));                        // (what it breaks charges none)
            Assert.Equal(0, Brick(6, 6));                           // (near)
            Assert.NotEqual(0, Brick(2, 0));                        // (far)
            Assert.True(Bricks() < before - 10, $"{before} → {Bricks()}");

            for (var i = 0; i < Cols * 9; i++) m.Bus.Write8(At("bricks") + (uint)i, 0);
            SetBrick(0, 0, 1); SetWord("left", 1);                  // the last one: the level cleared, the next laid out
            Under(0, 0);
            Frames(12);
            Assert.Equal(3, Word("state"));
            Frames(110);
            Assert.Equal(1, Word("level"));
            Assert.Equal(0, Word("state"));
            Assert.Equal(Bricks(), Word("left"));                   // (Pulsar: no steel)
            Assert.Equal(5, Brick(0, 6));

            Type("p");                                              // paused, and on again
            Assert.Equal(2, Word("state"));
            Type("p");
            Assert.Equal(0, Word("state"));

            Type(" ");                                              // lost below the paddle: one fewer, then on the paddle again
            SetWord("paddle", 200);
            Ball(20, FieldBottom - 8, 0, 3);
            Frames(4);
            Assert.Equal(4, Word("state"));
            Assert.Equal(2, Word("lives"));
            Frames(75);
            Assert.Equal(0, Word("state"));

            SetWord("lives", 1);                                    // the last one lost: the end, the best kept
            Type(" ");
            SetWord("paddle", 200);
            Ball(20, FieldBottom - 8, 0, 3);
            Frames(80);
            Assert.Equal(5, Word("state"));
            Assert.True(m.Bus.Read32(At("keep") + 4) > 0);
            Type("n");
            Assert.Equal(0, Word("state"));
            Assert.Equal(3, Word("lives"));
            Assert.Equal(0, Long("score"));
            Assert.Equal(65, Word("left"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void What_Pulsar_draws_of_what_changed_is_what_it_draws_whole()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "pulsar.app"), Path.Combine(dir, "system", "apps", "pulsar.app"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/pulsar.app";
            uint app = 0;
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            var sym = Symbols.Value;
            uint At(string name) => app + (uint)sym[name];
            int Word(string name) => (short)m.Bus.Read16(At(name));
            void SetWord(string name, int v) => m.Bus.Write16(At(name), (ushort)v);
            void SetLong(string name, int v) => m.Bus.Write32(At(name), (uint)v);
            uint[] Picture() => m.Screen.AsSpan(0, m.Video.ScreenWidth * m.Video.ScreenHeight).ToArray();

            SetWord("level", 3); SetWord("state", 3); SetWord("timer", 1); // Steel Gate: white crystals, steel
            Frames(3);
            Assert.Equal(4, Word("level"));
            m.Input.Text(" "); Frames(3);
            for (var f = 0; f < 1500 && Word("state") == 1; f++)  // the paddle under the pulsar, a pulse now and then
            {
                var x = (int)(m.Bus.Read32(At("bx")) >> 16);
                SetWord("paddle", Math.Clamp(x - 23, 10, 10 + 364 - PaddleW));
                if (f % 250 == 120) { SetWord("charge", 12); m.Input.Text(" "); }
                m.RunFrame();
            }
            Assert.Equal(1, Word("state"));
            Assert.True(Word("left") < 60, $"{Word("left")} left");  // (crystals broken, cracked)

            SetLong("vx", 0); SetLong("vy", 0); SetWord("charge", 0);  // still: the flares gone, the ring
            Frames(20);
            SetWord("phase", 0); Frames(2);
            var changes = Picture();
            SetWord("full", 1); Frames(2);
            var whole = Picture();
            var w = m.Video.ScreenWidth;
            var differ = Enumerable.Range(w * 20, changes.Length - w * 20).Where(i => changes[i] != whole[i]).ToArray();
            Assert.True(differ.Length == 0, $"{differ.Length} pixels differ, the first at {differ.FirstOrDefault() % w}, {differ.FirstOrDefault() / w}");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Pulsar_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "pulsar.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "pulsar.app")), r.Output);
    }
}
