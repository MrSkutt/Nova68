using System.Text;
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

    // A page fetched slowly: done when the test says so; the fetch's cancelling is registered, as a real one's
    private sealed class SlowNet : INetPages
    {
        public TaskCompletionSource<NetPage> Page = new();
        public int Begun;                                               // how many fetches have begun

        public Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel)
        {
            var page = Page;
            cancel.Register(() => page.TrySetCanceled());
            Interlocked.Increment(ref Begun);
            return page.Task;
        }

        /// <summary>Waits until that many fetches have begun: the host begins one on a thread of its own, which on a
        /// busy computer may not have come to it yet (and one cancelled before it began is never asked for).</summary>
        public bool HasBegun(int fetches) => SpinWait.SpinUntil(() => Volatile.Read(ref Begun) >= fetches, 10_000);

        public Task<NetPage> PutAsync(string folder, string name, byte[] bytes, CancellationToken cancel) => FetchAsync(folder, null, cancel);
    }

    private const uint HostBase = 0xFF05_0000;

    private static int Host(Machine m, uint command, uint arg0 = 0, uint arg1 = 0, uint arg2 = 0, uint arg3 = 0)
    {
        m.Bus.Write32(HostBase + 4, arg0);
        m.Bus.Write32(HostBase + 8, arg1);
        m.Bus.Write32(HostBase + 12, arg2);
        m.Bus.Write32(HostBase + 0x14, arg3);
        m.Bus.Write32(HostBase, command);
        return (int)m.Bus.Read32(HostBase + 0x10);
    }

    [Fact]
    public void A_page_being_fetched_is_no_part_of_a_point_and_one_lost_going_back_is_answered_as_not_fetched()
    {
        // What the computer does for the machine (a fetch, its cancelling, a connection) is not the
        // machine's: kept with it, the reflection walked into the framework's own (and round, for ever)
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-rewind-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            using var m = Start(dir, null);
            var net = new SlowNet();
            m.Host.Net = net;
            var rewind = new Rewind(m);
            void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); rewind.Frame(); } }
            Frames(8);
            "gemini://a.b/\0"u8.CopyTo(m.Bus.Ram.AsSpan(0x200000));
            m.Bus.Written.Touch(0x200000, 16);
            Assert.Equal(1, Host(m, HostInterface.CmdNetGet, 0x200000, 0x210000, 0x1000));
            Assert.True(net.HasBegun(1));
            Frames(8);                                                  // points while it is fetched
            Assert.NotEmpty(m.SaveState());
            Assert.Equal(1, Host(m, HostInterface.CmdNetDone));
            net.Page.SetResult(new NetPage("gemini://a.b/", NetPageKind.Page, "# Here\n"));
            Assert.Equal(0, Host(m, HostInterface.CmdNetDone));         // the page, and the fetch no longer
            Frames(2);

            Assert.True(rewind.Back());                                 // back to when it was being fetched
            Assert.Equal(0, Host(m, HostInterface.CmdNetDone));         // answered: not fetched
            Assert.StartsWith("# Could not fetch it", Encoding.UTF8.GetString(m.Bus.Ram, 0x210000, 64));
            Assert.Contains("again", Encoding.UTF8.GetString(m.Bus.Ram, 0x210000, 256));

            Frames(4);                                                  // a point with none fetched
            net.Page = new TaskCompletionSource<NetPage>();             // one fetched since: let go
            Assert.Equal(1, Host(m, HostInterface.CmdNetGet, 0x200000, 0x210000, 0x1000));
            Assert.True(net.HasBegun(2));
            Frames(1);
            Assert.True(rewind.Back());
            Assert.True(net.Page.Task.IsCanceled);
            Assert.Equal(HostInterface.ErrBadArgument, Host(m, HostInterface.CmdNetDone));
        }
        finally { Directory.Delete(dir, true); }
    }

    private const System.Reflection.BindingFlags Fields = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.NonPublic;

    [Fact]
    public void A_large_array_put_in_another_place_since_the_last_point_is_the_one_kept_again_going_back()
    {
        // The sound's echo made longer, say: its array another one. Back to the last point, the one
        // that was there (as it was then) is put back in its place
        using var m = Start(Path.Combine(Root(), "HD", "examples", "asm", "effects"), "effects.n68");
        var rewind = new Rewind(m);
        for (var i = 0; i < 40; i++) { m.RunFrame(); rewind.Frame(); }
        var (owner, field, echo) = Echoes(m).MaxBy(x => x.Array.Length);
        var before = (float[])echo.Clone();
        m.RunFrame();
        rewind.Frame();
        field.SetValue(owner, new float[echo.Length + 7]);
        Assert.True(rewind.Back());
        Assert.Same(echo, field.GetValue(owner));
        Assert.Equal(before, echo);
    }

    // The large arrays of numbers in the sound with something in them (its echoes), where each is
    private static List<(object Owner, System.Reflection.FieldInfo Field, float[] Array)> Echoes(Machine m)
    {
        var found = new List<(object, System.Reflection.FieldInfo, float[])>();
        var seen = new HashSet<object>(ReferenceEqualityComparer.Instance);
        var todo = new Stack<object>([m.Audio]);
        while (todo.Count > 0)
        {
            var o = todo.Pop();
            if (!seen.Add(o)) continue;
            foreach (var f in o.GetType().GetFields(Fields))
            {
                if (f.FieldType.IsValueType || f.GetValue(o) is not { } v) continue;
                if (v is float[] a) { if (a.Length >= 1024 && a.Any(x => x != 0)) found.Add((o, f, a)); }
                else if (v is object[] items) { foreach (var e in items) if (e?.GetType().Namespace == "Nova68.Core") todo.Push(e); }
                else if (f.FieldType.Namespace == "Nova68.Core") todo.Push(v);
            }
        }
        Assert.NotEmpty(found);
        return found;
    }

    [Fact]
    public void Every_type_a_state_holds_is_the_machines_own_or_plain_data()
    {
        var describe = typeof(Machine).Assembly.GetType("Nova68.Core.StateFields")!.GetMethod("Describe")!;
        var text = new StringBuilder();
        var seen = new HashSet<Type>();
        foreach (var part in new[] { typeof(SystemRegisters), typeof(Video), typeof(Audio), typeof(Blitter), typeof(HostInterface) })
            describe.Invoke(null, [part, text, seen]);
        Assert.Contains("_netUrl", text.ToString());
        foreach (var t in seen)
            Assert.True(t.Namespace == "Nova68.Core" || t.IsPrimitive || t.IsEnum || t == typeof(string) || t.Namespace == "System" && t.IsValueType
                || t.IsGenericType && t.GetGenericTypeDefinition() == typeof(List<>) || t == typeof(MemoryStream) || t == typeof(Stream) || t == typeof(MarshalByRefObject),
                $"{t} is in a state");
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
