using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Rewinding (Nova68.Core/Rewind.cs): points kept every few frames, gone back to, and the machine on from there.</summary>
[Collection(nameof(CpuCollection))]
public class RewindTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static Machine Start(string drive, string? boot)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive);
        m.Host.BootPath = boot;
        m.Reset();
        return m;
    }

    [Theory]
    [InlineData("neondrive", 0x2C)]     // a race, its music and its line list (space starts it)
    [InlineData("greenwood", 0x4F)]     // a platform game, walking right
    [InlineData("effects", 0x15)]       // the reverb and the delay: the sound's large echoes
    public void Gone_back_the_machine_carries_on_exactly_as_it_did_from_there(string name, int key)
    {
        using var m = Start(Path.Combine(Root(), "HD", "examples", "asm", name), name + ".n68");
        var rewind = new Rewind(m) { Verify = true };
        var pictures = new List<uint[]>();
        var sound = new List<float[]>();
        for (var i = 0; i < 400; i++)
        {
            if (i == 100) m.Input.KeyDown(key);
            if (i == 160) m.Input.KeyUp(key);
            m.RunFrame();
            rewind.Frame();
            pictures.Add(m.Screen[..(m.Video.ScreenWidth * m.Video.ScreenHeight)]);
            sound.Add(m.Audio.FrameSamples.ToArray());
        }
        Assert.Equal(0, rewind.Untracked);                  // every page that changed was marked as written
        Assert.Equal(100, rewind.Points);                   // a point every 4 frames
        Assert.Equal(396 / 60.0, rewind.Seconds, 3);

        // 25 points back: as after frame 300 (the last point is after the 400th, frame 399)
        for (var i = 0; i < 25; i++) Assert.True(rewind.Back());
        var from = 399 - 25 * 4;
        for (var i = from + 1; i < 400; i++)
        {
            m.RunFrame();
            rewind.Frame();
            Assert.True(m.Screen.AsSpan(0, pictures[i].Length).SequenceEqual(pictures[i]), $"the picture of frame {i}");
            Assert.True(m.Audio.FrameSamples.SequenceEqual(sound[i]), $"the sound of frame {i}");
        }
        Assert.Contains(sound, s => s.Any(x => Math.Abs(x) > 0.01f));
    }

    [Fact]
    public void Back_first_goes_to_the_last_point_then_one_further_each_time_until_the_oldest()
    {
        using var m = Start(Path.Combine(Root(), "HD", "examples", "asm", "neondrive"), "neondrive.n68");
        var rewind = new Rewind(m, framesApart: 10, seconds: 1);
        var pictures = new List<uint[]>();
        for (var i = 0; i < 205; i++)
        {
            m.RunFrame();
            rewind.Frame();
            pictures.Add(m.Screen[..(m.Video.ScreenWidth * m.Video.ScreenHeight)]);
        }
        Assert.Equal(7, rewind.Points);                     // a second's worth: six points apart, and the one it is at
        Assert.True(rewind.Back());                         // 5 frames since the last point: back to it (after frame 199)
        Assert.True(m.Screen.AsSpan(0, pictures[199].Length).SequenceEqual(pictures[199]));
        Assert.True(rewind.Back());                         // and one further
        Assert.True(m.Screen.AsSpan(0, pictures[189].Length).SequenceEqual(pictures[189]));
        while (rewind.Back()) { }                           // to the oldest
        Assert.Equal(1, rewind.Points);
        Assert.True(m.Screen.AsSpan(0, pictures[139].Length).SequenceEqual(pictures[139]));
        Assert.False(rewind.Back());                        // (it stays there)
        Assert.Equal(0, rewind.Seconds);
    }

    [Fact]
    public void NovaOS_and_its_apps_mark_all_they_write_through_the_host()
    {
        // The drive's window, folders read and listed, an app loaded from the drive, a song, the
        // clock: all that the host writes into the program's memory is seen
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-rewind-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        foreach (var app in new[] { "player.app", "todo.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", app), Path.Combine(dir, "system", "apps", app));
        File.WriteAllText(Path.Combine(dir, "system", "To Do.todo"), "# Today\n- [ ] Rewind\n- [x] Themes\n");
        try
        {
            using var m = Start(dir, "system/apps/todo.app");
            var rewind = new Rewind(m) { Verify = true };
            void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); rewind.Frame(); } }
            Frames(120);
            m.Input.Text("A task"); Frames(20);
            m.Input.KeyDown(0x28); Frames(3); m.Input.KeyUp(0x28); Frames(90);   // added, and its file written
            Assert.Equal(0, rewind.Untracked);
            Assert.True(rewind.Points > 50);
            while (rewind.Back()) { }
            Frames(60);
            Assert.Equal(0, rewind.Untracked);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void It_keeps_no_more_than_its_budget_the_oldest_points_going_first()
    {
        using var m = Start(Path.Combine(Root(), "HD", "examples", "asm", "overdrive"), "overdrive.n68");
        var rewind = new Rewind(m, budget: 4L << 20);
        for (var i = 0; i < 300; i++)
        {
            m.RunFrame();
            rewind.Frame();
        }
        Assert.InRange(rewind.Bytes, 1, 4L << 20);
        Assert.InRange(rewind.Points, 2, 74);
        Assert.True(rewind.Back());
    }

    [Fact]
    public void A_state_loaded_or_a_hard_reset_is_a_point_like_any_other()
    {
        using var m = Start(Path.Combine(Root(), "HD", "examples", "asm", "greenwood"), "greenwood.n68");
        var rewind = new Rewind(m) { Verify = true };
        void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); rewind.Frame(); } }
        Frames(100);
        var state = m.SaveState();
        Frames(100);
        m.LoadState(state);                                 // (all of the RAM written: looked at whole)
        Frames(40);
        m.HardReset();
        Frames(40);
        Assert.Equal(0, rewind.Untracked);
        var points = rewind.Points;
        for (var i = 0; i < 15; i++) Assert.True(rewind.Back());     // back past the hard reset, into the game
        Assert.Equal(points - 15, rewind.Points);
        Frames(8);
        Assert.Equal(0, rewind.Untracked);
    }
}
