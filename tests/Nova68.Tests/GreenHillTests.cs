using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The Hill Is Green (HD/examples/asm/greenhill): June, a torch, and an evening in the bunker of Dark Corners.</summary>
[Collection(nameof(CpuCollection))]
public class GreenHillTests
{
    private const int Things = 10, Lamp = 4, Pipe = 8;

    [Fact]
    public void Everything_in_her_room_can_be_looked_at_and_tried_and_she_never_gets_stuck()
    {
        using var g = new Bunker();
        Assert.StartsWith("Everyone is asleep.", g.Said);
        for (var thing = 1; thing <= Things; thing++)
        {
            g.Hush();
            g.Click(g.Find(thing), 1);
            Assert.NotEqual("", g.Said);
            g.Hush();
            g.Click(g.Find(thing));
            g.UntilThere();
            if (thing != Pipe) Assert.NotEqual("", g.Said);
        }
        g.Hush();
        var random = new Random(3);
        for (var i = 0; i < 25; i++)                                            // and all over the floor
        {
            var (x, y) = (random.Next(5, 635), random.Next(250, 355));
            if (g.ThingAt(x, y) != 0) continue;
            g.Click((x, y));
            g.UntilThere();
        }
        Assert.True(g.Late < 60, $"{g.Late} frames late");
    }

    [Fact]
    public void The_lamp_is_lit_and_put_out_and_the_pipe_answers()
    {
        using var g = new Bunker();
        g.Hush();
        g.Click(g.Find(Lamp));
        g.UntilThere();
        Assert.Equal((1, "Only for a minute."), (g.Word("lamp_on"), g.Said));
        g.Hush();
        g.Click(g.Find(Lamp));
        g.UntilThere();
        Assert.Equal(0, g.Word("lamp_on"));
        g.Hush();
        g.Click(g.Find(Pipe));
        g.UntilThere();
        Assert.Equal(1, g.Word("answers"));
        Assert.Equal("It's only the pipes. Pipes do that.", g.Said);
    }

    private sealed class Bunker : IDisposable
    {
        private readonly Machine _m = new();
        private readonly Dictionary<string, long> _symbols;
        private readonly string _dir = Directory.CreateTempSubdirectory("greenhill").FullName;
        private int _clock;
        public int Late;

        public Bunker()
        {
            var root = new DirectoryInfo(AppContext.BaseDirectory);
            while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
            var game = Path.Combine(root.FullName, "HD", "examples", "asm", "greenhill");
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
            _symbols = M68kAssembler.AssembleFile(Path.Combine(game, "greenhill.s"), options).Symbols.ToDictionary(s => s.Key, s => (long)s.Value);
            foreach (var file in Directory.GetFiles(game).Where(f => f.EndsWith(".n68") || f.EndsWith(".room") || f.EndsWith(".bin") || f.EndsWith("script.txt")))
                File.Copy(file, Path.Combine(_dir, Path.GetFileName(file)));
            _m.LoadRom(SystemRom.Load());
            _m.Host.Mount(_dir);
            _m.Host.BootPath = "greenhill.n68";
            _m.Reset();
            for (var i = 0; i < 600 && Word("clock") < 60; i++) _m.RunFrame();
            Assert.Equal(1, Word("title"));
            Click((300, 200));
            Frames(300);
            Assert.Equal(0, Word("title"));
            Late = 0;
        }

        public void Dispose() { _m.Dispose(); Directory.Delete(_dir, true); }

        private uint At(string name, int offset = 0) => 0x100000 + (uint)_symbols[name] + (uint)offset;
        public int Word(string name, int offset = 0) => (short)_m.Bus.Read16(At(name, offset));
        public void Frames(int n) { for (; n > 0; n--) { _m.RunFrame(); if (Word("clock") == _clock) Late++; _clock = Word("clock"); } }
        public void Click((int X, int Y) at, int button = 0)
        {
            _m.Input.MouseMove(at.X, at.Y); Frames(3);
            _m.Input.MouseButton(button, true); Frames(3);
            _m.Input.MouseButton(button, false); Frames(12);
        }
        public string Said
        {
            get
            {
                if (Word("speech_time") == 0) return "";
                var rows = Enumerable.Range(0, Word("speech_n")).Select(row => { var line = new List<byte>(); for (var i = 0; _m.Bus.Read8(At("speech_rows", row * 112 + i)) is var b && b != 0; i++) line.Add((byte)b); return Encoding.UTF8.GetString([.. line]); });
                return string.Join(" ", rows);
            }
        }
        public void Hush() { while (Word("speech_time") != 0) Click((5, 5)); }
        public int ThingAt(int x, int y) => _m.Bus.Read8(At("room_things", y / 4 * 160 + x / 4));
        public (int X, int Y) Find(int thing)
        {
            var all = Enumerable.Range(0, 160 * 90).Where(k => _m.Bus.Read8(At("room_things", k)) == thing).ToList();
            var k = all[all.Count / 2];
            return (k % 160 * 4 + 2, k / 160 * 4 + 2);
        }
        public void UntilThere()
        {
            var n = 0;
            while (Word("walking") != 0 || Word("knock_time") != 0) { Frames(1); Assert.True(n++ < 900, "she never gets there"); }
            Frames(8);
        }
    }
}
