using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Input recordings (<see cref="InputTape"/>): a game played, recorded, and played again exactly so.</summary>
[Collection(nameof(CpuCollection))]
public class InputTapeTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static Machine Boot(string dir)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "darkcorners.n68";
        m.Reset();
        return m;
    }

    private static (uint[] Screen, byte[] Ram) Now(Machine m) =>
        (m.Screen[..(m.Video.ScreenWidth * m.Video.ScreenHeight)].ToArray(), m.Bus.Ram.AsSpan(0x100000, 0x400000).ToArray());

    [Fact]
    public void A_game_played_and_recorded_is_played_again_exactly_as_it_was()
    {
        var dir = Directory.CreateTempSubdirectory("tape").FullName;
        try
        {
            File.Copy(Path.Combine(Root(), "HD", "examples", "asm", "darkcorners", "darkcorners.n68"), Path.Combine(dir, "darkcorners.n68"));
            byte[] file;
            (uint[] Screen, byte[] Ram) played;
            using (var m = Boot(dir))
            {
                for (var i = 0; i < 120; i++) m.RunFrame();
                var tape = InputTape.Record(m);
                void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); tape.EndFrame(); } }
                m.Input.KeyDown(0x2C); Frames(3); m.Input.KeyUp(0x2C); Frames(120);   // Space: a game …
                m.Input.KeyDown(0x52); Frames(40); m.Input.KeyUp(0x52);               // … up, to the right, and the torch
                m.Input.KeyDown(0x4F); Frames(25); m.Input.KeyUp(0x4F);
                m.Input.Text("f"); m.Input.KeyDown(0x09); Frames(2); m.Input.KeyUp(0x09);
                m.Input.MouseMove(100, 80); Frames(60);
                tape.Stop();
                Assert.Equal(250, tape.Frames);
                played = Now(m);
                file = tape.Save();
            }
            Assert.True(file.Length < 1_000_000, $"{file.Length} bytes");

            var again = InputTape.Load(file);
            using (var m = Boot(dir))
            {
                m.RunFrame();
                again.Play(m);
                var frames = 0;
                while (again.BeginFrame()) { m.RunFrame(); again.EndFrame(); frames++; }
                Assert.Equal((250, false), (frames, again.Playing));
                var (screen, ram) = Now(m);
                Assert.True(played.Screen.AsSpan().SequenceEqual(screen), "the picture");
                Assert.True(played.Ram.AsSpan().SequenceEqual(ram), "the memory");
            }

            using (var m = Boot(dir))                                   // (and without the input it would not have been)
            {
                m.RunFrame();
                m.LoadState(again.Start);
                for (var i = 0; i < 250; i++) m.RunFrame();
                Assert.False(played.Ram.AsSpan().SequenceEqual(Now(m).Ram));
            }
            Assert.Throws<InvalidDataException>(() => InputTape.Load("N68Tjunk"u8));
            Assert.Throws<InvalidDataException>(() => InputTape.Load("nope"u8));
        }
        finally { Directory.Delete(dir, true); }
    }
}
