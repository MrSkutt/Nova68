using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The two demos to the song Silver Box: the room whose light is the 303's filter (HD/examples/asm/silverbox), and the
/// old-school one whose sixteen balls are its steps (acidbox). Both are led by the sound chip's registers, lose no frame, and
/// have the secret menu.</summary>
[Collection(nameof(CpuCollection))]
public class BoxDemoTests
{
    private sealed class Demo : IDisposable
    {
        public readonly Machine M = new();
        private readonly string _dir;
        private readonly IReadOnlyDictionary<string, long> _symbols;

        public Demo(string name, string? dir = null)
        {
            var root = new DirectoryInfo(AppContext.BaseDirectory);
            while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
            var source = Path.Combine(root.FullName, "HD", "examples", "asm", name);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
            _symbols = M68kAssembler.AssembleFile(Path.Combine(source, name + ".s"), options).Symbols.ToDictionary(s => s.Key, s => Convert.ToInt64(s.Value));
            _dir = dir ?? Directory.CreateTempSubdirectory(name).FullName;
            File.Copy(Path.Combine(source, name + ".n68"), Path.Combine(_dir, name + ".n68"), true);
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = name + ".n68";
            M.Reset();
            for (var i = 0; i < 300 && L("frames") == 0; i++) M.RunFrame();
            Assert.True(L("frames") > 0, "it starts");
        }

        public string Dir => _dir;
        public uint At(string name) => 0x100000 + (uint)_symbols[name];
        public int W(string name, int n = 0) => (short)M.Bus.Read16(At(name) + (uint)n * 2);
        public int B(string name, int n = 0) => M.Bus.Read8(At(name) + (uint)n);
        public uint L(string name) => M.Bus.Read32(At(name));
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Until(Func<bool> so, int most, string what) { for (var i = 0; i < most && !so(); i++) M.RunFrame(); Assert.True(so(), what); }
        public void Press(params int[] keys) { foreach (var k in keys) { M.Input.KeyDown(k); Frames(3); M.Input.KeyUp(k); Frames(3); } }
        public int Row => (int)(M.Bus.Read32(0x1022) & 0xFFFF);                  // (the player's own: m_posrow, after m_posorder)
        public int Place => (int)(M.Bus.Read32(0x1022) >> 16);
        public void Dispose() => M.Dispose();
    }

    private const int Left = 0x50, Right = 0x4F, Up = 0x52, Down = 0x51, Space = 0x2C, Esc = 0x29;
    private static readonly int[] Code = [Left, Right, Left, Right, Up, Up, Down];

    // How light the picture is on the whole, as it is shown
    private static double Light(Machine m)
    {
        var px = new uint[m.Video.ScreenWidth * m.Video.ScreenHeight];
        m.Video.Render(m.Bus.Ram, px);
        return px.Average(p => ((p >> 16 & 255) * 0.3 + (p >> 8 & 255) * 0.59 + (p & 255) * 0.11));
    }

    [Fact]
    public void The_lamp_wakes_as_the_filter_opens_and_no_frame_is_lost()
    {
        using var d = new Demo("silverbox");
        d.Frames(290);
        Assert.InRange(d.W("open"), 0, 33);                                     // the filter nearly shut: it sleeps …
        Assert.InRange(d.W("face"), 0, 2);
        Assert.Equal(0, d.W("sign_level"));                                     // … and the sign is out, until the first kick
        var dark = Light(d.M);
        d.Until(() => d.W("sign_on") == 1, 300, "the kick lights the sign");
        Assert.InRange(d.Place, 1, 1);
        // The key held is the note that sounds
        d.Until(() => d.W("saw_note") > 0, 60, "a note");
        Assert.Equal((int)(d.M.Audio.Read(Audio.VPitch, 4) + 0x8000 >> 16), d.W("saw_note"));
        Assert.InRange(d.W("key_shown", 0) + d.W("key_shown", 1), -1, 24);
        var f = d.L("frames");
        d.Frames(1800);
        Assert.InRange(d.L("frames") - f, 1799u, 1801u);
        Assert.True(d.W("open") > 120, $"open {d.W("open")}");
        Assert.True(d.W("face") > 2, "awake");
        Assert.True(Light(d.M) > dark * 1.2, $"{dark} {Light(d.M)}");
        // Space: on to the next part, where it is quiet
        d.Press(Space);
        d.Frames(10);
        Assert.Equal(10, d.Place);
    }

    [Fact]
    public void A_ball_leaps_at_its_steps_note_as_high_as_the_note_and_no_frame_is_lost()
    {
        using var d = new Demo("acidbox");
        d.Frames(200);
        // Each time a note is struck the ball of the step goes up; its colour says what the note was
        var hits = 0;
        var seen = d.W("heard", 1);
        for (var i = 0; i < 400; i++)
        {
            d.Frames(1);
            if (d.W("heard", 1) == seen) continue;
            seen = d.W("heard", 1);
            var ball = (d.W("row") & 15) * 4;
            Assert.True(d.W("step_balls", ball + 1) > 700, $"step {d.W("row") & 15}: speed {d.W("step_balls", ball + 1)}");
            Assert.Contains(d.W("step_balls", ball + 3), new[] { 0, 1, 3 });
            hits++;
        }
        Assert.True(hits > 20, $"{hits} notes");
        Assert.True(d.W("logo_y") > 0, "the logo has come");
        // Nowhere in the song is a frame lost: the shapes, the string, the pillar
        foreach (var place in new[] { 3, 6, 10, 13, 15, 17, 19 })
        {
            d.Press(Space);
            d.Frames(40);
            Assert.Equal(place, d.Place);
            var f = d.L("frames");
            d.Frames(240);
            Assert.InRange(d.L("frames") - f, 239u, 241u);
        }
    }

    [Theory]
    [InlineData("silverbox")]
    [InlineData("acidbox")]
    public void The_secret_menu_changes_things_and_keeps_them(string name)
    {
        var dir = Directory.CreateTempSubdirectory(name).FullName;
        try
        {
            using (var d = new Demo(name, dir))
            {
                d.Press(Left, Right, Left, Left, Right, Left, Right, Up, Down);
                Assert.Equal(0, d.W("secret_on"));                              // not that
                d.Press(Code);
                Assert.Equal(1, d.W("secret_on"));
                int first = d.B("chosen", 1), second = d.B("chosen", 2);
                d.Press(Down, Right, Down, Right, Right);
                Assert.Equal((first + 1, second + 2), (d.B("chosen", 1), d.B("chosen", 2)));
                var place = d.Place;
                d.Press(Space);                                                 // Space leaves it, and is not the demo's
                d.Frames(10);
                Assert.Equal((0, place), (d.W("secret_on"), d.Place));
                Assert.True(File.Exists(Path.Combine(dir, name + ".cfg")));
                // Where to go: at once. And Esc leaves the menu, not the demo
                d.Press(Code);
                d.Press(Right, Right, Right);
                Assert.True(d.Place >= 6, $"at {d.Place}");
                d.Press(Esc);
                var f = d.L("frames");
                d.Frames(60);
                Assert.InRange(d.L("frames") - f, 59u, 61u);
            }
            using (var d = new Demo(name, dir))                                 // the next time it is as it was left
            {
                Assert.True(d.B("chosen", 1) > 0 && d.B("chosen", 2) > 0);
                Assert.Equal(0, d.Place);                                       // (but it begins at the beginning)
            }
            File.WriteAllBytes(Path.Combine(dir, name + ".cfg"), [0x53, 0x45, 0x43, 0x52, 99, 99, 99, 99, 99, 99, 99]);
            using (var d = new Demo(name, dir)) Assert.True(d.B("chosen", 1) < 9);  // (a file that makes no sense: as it comes)
        }
        finally { Directory.Delete(dir, true); }
    }
}
