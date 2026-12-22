using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The Christmas demo (HD/examples/asm/christmas): the greetings of a text file written by the snow over a picture that
/// is as it was when they have blown away, sixty frames a second.</summary>
[Collection(nameof(CpuCollection))]
public class ChristmasTests
{
    private static string Source()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return Path.Combine(root.FullName, "HD", "examples", "asm", "christmas");
    }

    private static void Run(Dictionary<string, string> files, Action<Machine, Func<string, uint>, Action<int>> test)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Source(), "..", "..", "..", "..", "sdk"));
        var symbols = M68kAssembler.AssembleFile(Path.Combine(Source(), "christmas.s"), options).Symbols;
        var dir = Directory.CreateTempSubdirectory("christmas").FullName;
        try
        {
            File.Copy(Path.Combine(Source(), "christmas.n68"), Path.Combine(dir, "christmas.n68"));
            foreach (var (name, text) in files) File.WriteAllText(Path.Combine(dir, name), text);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "christmas.n68";
            m.Reset();
            uint At(string name) => 0x100000 + (uint)symbols[name];
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            for (var i = 0; i < 120 && m.Bus.Read32(At("frames")) == 0; i++) Frames(1);
            Assert.True(m.Bus.Read32(At("frames")) > 0);
            test(m, At, Frames);
        }
        finally { Directory.Delete(dir, true); }
    }

    // the picture's lines of the greeting, as the snow has written them
    private static int White(Machine m, uint picture, int top, int lines)
    {
        var white = 0;
        for (var i = 0; i < lines * 640; i++)
            if (m.Bus.Ram.AsSpan((int)picture + (top * 640 + i) * 3, 3) is [255, 255, 255]) white++;
        return white;
    }

    [Fact]
    public void The_snow_writes_the_greetings_of_the_file_and_the_song_lights_the_lamps() => Run(new()
    {
        ["greetings.txt"] = """
            # a remark

            God Jul
            och ett Gott Nytt År

            till alla våra vänner
            nära och långt borta
            till dig som sitter vid en skärm i natt
            till alla som minns ljudet av en diskettstation
            Merry Christmas to all of you out there
            """,
    }, (m, at, frames) =>
    {
        int W(string name, uint n = 0) => (short)m.Bus.Read16(at(name) + n * 2);
        int Drawn() => (int)m.Bus.Read32(at("frames"));
        var picture = at("picture");
        var clean = at("clean");
        Assert.Equal(7, W("lines_n"));                               // (its remarks and empty lines are none)
        Assert.True(White(m, clean, 0, 80) > 0 || m.Bus.Ram.AsSpan((int)clean, 80 * 1920).ToArray().Max() > 240, "the title is in the picture");
        var before = White(m, picture, 120, 45);
        var f = Drawn();
        var loudest = 0f;
        var beats = new HashSet<int>();
        for (var i = 0; i < 2400; i++)
        {
            frames(1);
            foreach (var x in m.Audio.FrameSamples) loudest = Math.Max(loudest, Math.Abs(x));
            for (var k = 0u; k < 4; k++) if (W("strings", k) > 200) beats.Add((int)k);
        }
        Assert.Equal(2400, Drawn() - f);                             // no frame lost
        Assert.InRange(loudest, 0.2f, 0.99f);
        Assert.Equal(4, beats.Count);                                // every string of lamps has been lit
        Assert.True(W("greeting") >= 3);

        for (var i = 0; i < 1500 && !(W("frozen") == 1 && W("greet_state") == 2); i++) frames(1);
        Assert.Equal((1, 2), (W("frozen"), W("greet_state")));       // all its flakes in their places: readable
        Assert.True(White(m, picture, 120, 45) > before + 300);
        for (var i = 0; i < 1500 && !(W("greet_state") == 0 && W("called") == 0); i++) frames(1);
        // … and when they have left, the picture is what it was wherever no flake is now
        var flakes = new HashSet<uint>();
        for (var i = 0u; i < 5000; i++) flakes.Add(m.Bus.Read32(at("flakes") + i * 44 + 12));
        for (var i = 0u; i < 640 * 360; i++)
            if (!flakes.Contains(picture + i * 3))
                for (var c = 0u; c < 3; c++)
                    if (m.Bus.Read8(picture + i * 3 + c) != m.Bus.Read8(clean + i * 3 + c)) Assert.Fail($"left behind at {i % 640}, {i / 640}");

        m.Input.KeyDown(0x29);                                       // Esc
        frames(5);
        m.Input.KeyUp(0x29);
        f = Drawn();
        frames(20);
        Assert.InRange(Drawn(), 0, f);
    });

    [Fact]
    public void Our_own_file_is_taken_first_long_greetings_are_two_lines_and_Space_goes_on() => Run(new()
    {
        ["greetings.txt"] = "Wrong\nwrong\nwrong",
        ["my-greetings.txt"] = "﻿# ours\r\nGod Jul\r\n\r\n  och Gott Nytt År  \r\n" + "Åsa, Örjan, Ängla, José, Zoë 🎅 och alla de andra i det stora huset längst bort på Björkgatan\r\n" + new string('M', 80) + "\r\nsist",
    }, (m, at, frames) =>
    {
        int W(string name) => (short)m.Bus.Read16(at(name));
        void Written() { for (var i = 0; i < 1500 && !(W("frozen") == 1 && W("greet_state") == 2); i++) frames(1); Assert.Equal((1, 2), (W("frozen"), W("greet_state"))); }
        void Space() { m.Input.KeyDown(0x2C); frames(3); m.Input.KeyUp(0x2C); for (var i = 0; i < 400 && W("greet_state") != 1; i++) frames(1); frames(5); }
        Assert.Equal(5, W("lines_n"));
        var f = m.Bus.Read32(at("frames"));
        var from = White(m, at("picture"), 110, 38) + White(m, at("picture"), 150, 36);
        Written();                                                   // two lines, the first a little higher
        Assert.InRange(W("called"), 2000, 4600);
        Assert.True(White(m, at("picture"), 110, 38) > 300 && White(m, at("picture"), 150, 36) > 300 && White(m, at("picture"), 110, 38) + White(m, at("picture"), 150, 36) > from + 1500);
        Space();
        Written();                                                   // one word too wide for the screen: as much as there is room for
        Assert.InRange(W("called"), 1000, 4600);
        Space();
        Written();
        Assert.InRange(W("called"), 50, 400);
        Space();
        Assert.Equal(1, W("greeting"));                              // and from the first again
        Assert.InRange(m.Bus.Read32(at("frames")) - f, 600u, 4000u);
    });

    [Fact]
    public void Without_a_file_it_snows_all_the_same() => Run([], (m, at, frames) =>
    {
        frames(600);
        Assert.Equal(0, (short)m.Bus.Read16(at("called")));
        Assert.Equal(0, (short)m.Bus.Read16(at("lines_n")));
        Assert.True(m.Bus.Read32(at("frames")) > 600);
    });
}
