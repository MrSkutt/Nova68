using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class MachineStateTests
{
    private static string Example(string name)
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return Path.Combine(root.FullName, "HD", "examples", "asm", name);
    }

    private static Machine Start(string name)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(Example(name));
        m.Host.BootPath = name + ".n68";
        m.Reset();
        return m;
    }

    // What the machine shows and plays over some frames, with a key held part of the time
    private static (List<uint[]> Pictures, List<float[]> Sound) Run(Machine m, int frames, int key)
    {
        var pictures = new List<uint[]>();
        var sound = new List<float[]>();
        for (var i = 0; i < frames; i++)
        {
            if (i == 10) m.Input.KeyDown(key);
            if (i == frames - 10) m.Input.KeyUp(key);
            m.RunFrame();
            pictures.Add(m.Screen[..(m.Video.ScreenWidth * m.Video.ScreenHeight)]);
            sound.Add(m.Audio.FrameSamples.ToArray());
        }
        return (pictures, sound);
    }

    [Theory]
    [InlineData("neondrive", 0x2C)]     // a race (space starts it) with its music, engine and line list
    [InlineData("greenwood", 0x4F)]     // a platform game, walking right
    [InlineData("effects", 0x15)]       // the reverb and the delay, R turns the reverb off
    public void A_loaded_state_carries_on_exactly_as_the_machine_did(string name, int key)
    {
        using var m = Start(name);
        for (var i = 0; i < 150; i++) m.RunFrame();
        var state = m.SaveState();
        var first = Run(m, 120, key);

        m.LoadState(state);
        var again = Run(m, 120, key);
        for (var i = 0; i < first.Pictures.Count; i++)
        {
            Assert.True(first.Pictures[i].AsSpan().SequenceEqual(again.Pictures[i]), $"the picture of frame {i}");
            Assert.True(first.Sound[i].AsSpan().SequenceEqual(again.Sound[i]), $"the sound of frame {i}");
        }
        Assert.Contains(first.Sound, s => s.Any(x => Math.Abs(x) > 0.01f));
        Assert.InRange(state.Length, 1000, 4_000_000);           // the RAM in use, packed
    }

    [Fact]
    public void A_state_can_be_saved_where_the_debugger_stopped_in_the_middle_of_a_frame()
    {
        using var m = Start("neondrive");
        for (var i = 0; i < 100; i++) m.RunFrame();
        for (var i = 0; i < 2000; i++) m.Step();                 // somewhere in a frame
        Assert.True(m.InFrame);
        var pc = m.Cpu[CpuRegister.PC];
        var state = m.SaveState();
        var first = Run(m, 30, 0x1D);

        m.LoadState(state);
        Assert.True(m.InFrame);
        Assert.Equal(pc, m.Cpu[CpuRegister.PC]);
        var again = Run(m, 30, 0x1D);
        for (var i = 0; i < first.Pictures.Count; i++)
        {
            Assert.True(first.Pictures[i].AsSpan().SequenceEqual(again.Pictures[i]), $"the picture of frame {i}");
            Assert.True(first.Sound[i].AsSpan().SequenceEqual(again.Sound[i]), $"the sound of frame {i}");
        }
    }

    [Fact]
    public void A_build_asked_for_in_the_middle_lends_out_the_CPU_and_the_machine_carries_on_as_if_nothing_happened()
    {
        // The first run: what greenwood shows and plays (its music) over 60 frames from frame 100
        (List<uint[]> Pictures, List<float[]> Sound) Frames(Machine m, int n)
        {
            var (pictures, sound) = (new List<uint[]>(), new List<float[]>());
            for (var i = 0; i < n; i++)
            {
                m.RunFrame();
                pictures.Add(m.Screen[..(m.Video.ScreenWidth * m.Video.ScreenHeight)]);
                sound.Add(m.Audio.FrameSamples.ToArray());
            }
            return (pictures, sound);
        }
        (List<uint[]> Pictures, List<float[]> Sound) first;
        using (var m = Start("greenwood"))
        {
            for (var i = 0; i < 100; i++) m.RunFrame();
            first = Frames(m, 60);
        }
        // Again, with a build asked for at frame 100: the Basic compiler renders its TRACK SFX
        // sounds in a machine of its own, while greenwood's CPU is lent out
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var basic = Path.Combine(root.FullName, "HD", "examples", "basic");
        var temp = Path.Combine(Path.GetTempPath(), $"nova68-build-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(temp, "blaster"));
        Directory.CreateDirectory(Path.Combine(temp, "sounds"));
        File.Copy(Path.Combine(basic, "blaster", "blaster.bas"), Path.Combine(temp, "blaster", "blaster.bas"));
        foreach (var f in Directory.GetFiles(Path.Combine(basic, "blaster")).Where(f => !f.EndsWith(".n68") && !f.EndsWith(".bas")))
            File.Copy(f, Path.Combine(temp, "blaster", Path.GetFileName(f)));
        foreach (var f in Directory.GetFiles(Path.Combine(basic, "sounds")))
            File.Copy(f, Path.Combine(temp, "sounds", Path.GetFileName(f)));
        try
        {
            using var m = Start("greenwood");
            var built = 0;
            m.Host.Builder = (source, program) =>
            {
                built++;
                return Nova68.Basic.ProgramBuilder.Build(source, program, [Path.Combine(root.FullName, "sdk")]);
            };
            for (var i = 0; i < 100; i++) m.RunFrame();
            var ram = m.Bus.Ram;
            m.Host.Mount(Path.GetTempPath());                    // (the drive, for a moment, where the source is)
            var path = System.Text.Encoding.UTF8.GetBytes("/" + Path.GetFileName(temp) + "/blaster/blaster.bas\0");
            var saved = ram[0x7F0000..(0x7F0000 + 0x200)];
            path.CopyTo(ram, 0x7F0000);
            m.Bus.Write32(0xFF05_0004, 0x7F0000);
            m.Bus.Write32(0xFF05_0008, 0x7F0100);
            m.Bus.Write32(0xFF05_0000, 15);
            Assert.Equal(1, (int)m.Bus.Read32(0xFF05_0010));       // being built
            var during = Frames(m, 1);                            // built between two time slices
            m.Bus.Write32(0xFF05_0000, 16);
            Assert.Equal(0, (int)m.Bus.Read32(0xFF05_0010));
            Assert.Equal(1, built);
            Assert.True(File.Exists(Path.Combine(temp, "blaster", "blaster.n68")));
            saved.CopyTo(ram, 0x7F0000);
            m.Host.Mount(Example("greenwood"));
            var again = Frames(m, 59);
            again.Pictures.InsertRange(0, during.Pictures);
            again.Sound.InsertRange(0, during.Sound);
            for (var i = 0; i < 60; i++)
            {
                Assert.True(first.Pictures[i].AsSpan().SequenceEqual(again.Pictures[i]), $"the picture of frame {i}");
                Assert.True(first.Sound[i].AsSpan().SequenceEqual(again.Sound[i]), $"the sound of frame {i}");
            }
            Assert.Contains(first.Sound, f => f.Any(x => Math.Abs(x) > 0.01f));   // (its music plays)
        }
        finally { Directory.Delete(temp, true); }
    }

    [Fact]
    public void Something_that_is_not_a_state_is_refused_and_the_machine_is_left_as_it_was()
    {
        using var m = Start("greenwood");
        for (var i = 0; i < 30; i++) m.RunFrame();
        var pc = m.Cpu[CpuRegister.PC];
        var state = m.SaveState();
        Assert.Throws<InvalidDataException>(() => m.LoadState("hello"u8));
        var broken = state[..(state.Length / 2)];
        Assert.Throws<InvalidDataException>(() => m.LoadState(broken));
        var other = (byte[])state.Clone();
        other[9] ^= 0xFF;                                         // the fingerprint of another version
        Assert.Throws<InvalidDataException>(() => m.LoadState(other));
        Assert.Equal(pc, m.Cpu[CpuRegister.PC]);
        m.RunFrame();
    }
}
