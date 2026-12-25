using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Updraft (HD/examples/asm/updraft): a shoot 'em up whose tunnel bends, so that right becomes up.</summary>
[Collection(nameof(CpuCollection))]
public class UpdraftTests
{
    [Theory]
    [InlineData(0, 0)]                                          // the mountain, from its start …
    [InlineData(4, 1)]                                          // … the deep ice, and the circuits:
    [InlineData(7, 2)]                                          // where the operator's menu says
    public void A_level_is_flown_to_its_boss_every_frame_in_time_and_the_next_one_follows(byte start, int level)
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var game = Path.Combine(root.FullName, "HD", "examples", "asm", "updraft");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
        var symbols = M68kAssembler.AssembleFile(Path.Combine(game, "updraft.s"), options).Symbols;
        var dir = Directory.CreateTempSubdirectory("updraft").FullName;
        try
        {
            File.Copy(Path.Combine(game, "updraft.n68"), Path.Combine(dir, "updraft.n68"));
            // As updraft.cfg has the operator's settings: nothing hurts you, all else as the game comes
            File.WriteAllBytes(Path.Combine(dir, "updraft.cfg"), [.. "UDO1"u8, 2, 2, 1, 3, 1, 2, 1, 2, 2, 1, 2, 2, start, 1, 0, 0]);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "updraft.n68";
            m.Reset();
            int Word(string name) => (short)m.Bus.Read16(0x100000 + (uint)symbols[name]);
            for (var i = 0; i < 150; i++) m.RunFrame();
            Assert.Equal(1, Word("title"));
            m.Input.KeyDown(0x2C);                              // space: a game, and held it shoots
            for (var i = 0; i < 8; i++) m.RunFrame();
            Assert.Equal((0, level), (Word("title"), Word("level")));

            var held = new bool[4];
            void Hold(int arrow, bool on)
            {
                if (held[arrow] == on) return;
                held[arrow] = on;
                if (on) m.Input.KeyDown(0x4F + arrow); else m.Input.KeyUp(0x4F + arrow);
            }
            int was = Word("at"), late = 0, frames = 0, turned = 0;
            var last = symbols[level switch { 0 => "PATH_LEN", 1 => "PATH2_LEN", _ => "PATH3_LEN" }] - 1;
            for (; Word("level") == level && frames < 60 * 150; frames++)
            {
                // Behind the screen's middle, swaying from side to side, whichever way is forwards
                double way = Word("heading") * Math.PI * 2 / 65536, aside = 50 * Math.Sin(frames / 35.0);
                var dx = -50 * Math.Cos(way) - aside * Math.Sin(way) - Word("ship_x") / 64.0;
                var dy = -50 * Math.Sin(way) + aside * Math.Cos(way) - Word("ship_y") / 64.0;
                Hold(0, dx > 3); Hold(1, dx < -3); Hold(2, dy > 3); Hold(3, dy < -3);
                m.RunFrame();
                var at = Word("at");
                if (at != was + 1 && was < last && Word("level") == level) late++;
                if (Math.Abs(Math.Sin(way)) > 0.9) turned++;    // (up, or down: the arrows are the screen's all the same)
                was = at;
            }
            Assert.Equal((level + 1) % 3, Word("level"));       // the boss gone: the next level
            Assert.Equal(0, late);
            Assert.True(turned > 300, $"{turned}");
            Assert.True(m.Bus.Read32(0x100000 + (uint)symbols["score"]) > 5000);
            Assert.Equal(["updraft.cfg", "updraft.n68"], Directory.GetFiles(dir).Select(Path.GetFileName).Order());
        }
        finally { Directory.Delete(dir, true); }
    }
}
