using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Snapshot (HD/system/apps/snapshot.s): pictures of the screen, a window or a part of it; and the packed
/// PNG files it makes (HD/system/pngmake.s).</summary>
[Collection(nameof(CpuCollection))]
public class SnapshotTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const uint VidPalette = 0xFF01_1000;
    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Esc = 0x29, Space = 0x2C;
    private const int Key1 = 0x1E, Key2 = 0x1F, Key3 = 0x20, KeyC = 0x06, KeyE = 0x08, KeyS = 0x16, KeyW = 0x1A;

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "snapshot.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Symbols;
    });

    private static string Drive(params string[] more)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-snapshot-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        foreach (var f in new[] { "snapshot.app" }.Concat(more))
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", f), Path.Combine(dir, "system", "apps", f));
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        private uint _app;
        public Session(string dir, bool again = false)
        {
            M.Host.AppLoaded += (path, a) => { if (path.Contains("snapshot")) _app = a; };
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            if (!again) M.Host.BootPath = "system/apps/snapshot.app";
            M.Reset();
            Frames(90);
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        private uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Long(string name) => (int)M.Bus.Read32(At(name));
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        public string? Said => Long("said") is var at and not 0 ? Text((uint)at) : null;
        private string Text(uint at) { var e = at; while (M.Bus.Read8(e) != 0) e++; return Encoding.UTF8.GetString(M.Bus.Ram, (int)at, (int)(e - at)); }
        /// <summary>NovaOS's windows as it tells its apps (NI_LIST, NI_PICTURES), those on the screen from the back.</summary>
        public (string Name, int X, int Y, int W, int H, uint Pixels, string Path)[] Windows()
        {
            var ni = (uint)Long("info");
            Assert.Equal(4, M.Bus.Read16(ni + 4));
            var np = ni + M.Bus.Read16(ni + 170);
            return Enumerable.Range(0, M.Bus.Read16(ni + 6)).Select(i => (Order: M.Bus.Read16(np + (uint)i * 20 + 12), I: (uint)i))
                .Where(o => o.Order != 0).OrderBy(o => o.Order).Select(o =>
                {
                    var p = np + o.I * 20;
                    return (Text(ni + 172 + o.I * 52 + 16), (int)(short)M.Bus.Read16(p), (int)(short)M.Bus.Read16(p + 2),
                        (int)M.Bus.Read16(p + 4), (int)M.Bus.Read16(p + 6), M.Bus.Read32(p + 8), Text(M.Bus.Read32(p + 16)));
                }).ToArray();
        }
        public string? Front => Windows() is { Length: > 0 } w ? w[^1].Name : null;
        public (int W, int H) Size => Long("pic") == 0 ? (0, 0) : (Long("pic_w"), Long("pic_h"));
        public uint[] Screen() => M.Screen.ToArray().Take(M.Video.ScreenWidth * M.Video.ScreenHeight).Select(p => 0xFF00_0000 | (p & 0xFF_FFFF)).ToArray();
        public void Key(int code, params int[] held)
        {
            foreach (var h in held) { M.Input.KeyDown(h); Frames(1); }
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var h in held) M.Input.KeyUp(h);
            Frames(4);
        }
        public void Move(int x, int y) { M.Input.MouseMove(x, y); Frames(4); }
        public void Click(int x, int y, int button = 0)
        {
            Move(x, y);
            M.Input.MouseButton(button, true); Frames(3);
            M.Input.MouseButton(button, false); Frames(6);
        }
        public void Drag(int x0, int y0, int x1, int y1)
        {
            Move(x0, y0);
            M.Input.MouseButton(0, true); Frames(3);
            Move((x0 + x1) / 2, (y0 + y1) / 2);
            Move(x1, y1);
            M.Input.MouseButton(0, false); Frames(6);
        }
        /// <summary>Runs until its own window is there again (at most ten seconds) → the frames it took.</summary>
        public int Back()
        {
            for (var i = 0; i < 600; i++)
            {
                if (Word("waiting") == 0 && Front == "Snapshot") return i;
                Frames(1);
            }
            throw new Xunit.Sdk.XunitException("Snapshot did not come back");
        }
        public void Dispose() => M.Dispose();
    }

    [Fact]
    public void The_whole_screen_is_taken_without_its_own_window_and_saved_as_it_was()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            Assert.Equal("Snapshot", s.Front);
            Assert.Equal((0, 0), s.Size);
            s.M.Input.KeyDown(Cmd); s.Frames(1);
            s.M.Input.KeyDown(Key1); s.Frames(1);
            uint[]? before = null;
            for (var i = 0; i < 20 && s.Size.W == 0; i++) { if (s.Word("waiting") == 1) before = s.Screen(); s.Frames(1); }
            s.M.Input.KeyUp(Key1); s.M.Input.KeyUp(Cmd);
            var took = s.Back();
            Assert.InRange(took, 0, 40);
            Assert.Equal((640, 360), s.Size);
            Assert.NotNull(before);
            s.M.Input.KeyDown(Cmd); s.Frames(1); s.M.Input.KeyDown(KeyS); s.Frames(1);
            var saving = 0;
            for (; saving < 200 && s.Said == null; saving++) s.Frames(1);
            s.M.Input.KeyUp(KeyS); s.M.Input.KeyUp(Cmd); s.Frames(5);
            Assert.InRange(saving, 0, 50);
            Assert.Equal("Saved: Pictures/Snapshot 1.png", s.Said);
            var file = File.ReadAllBytes(Path.Combine(dir, "Pictures", "Snapshot 1.png"));
            var picture = Read(file, out var w, out var h);
            Assert.Equal((640, 360), (w, h));
            // the desktop's gradient too, whose colour is another on each line; but not the pointer
            Assert.InRange(picture.Zip(before).Count(p => p.First != p.Second), 1, 250);
            Assert.InRange(file.Length, 1000, 640 * 360 / 2);                       // (packed)

            s.Key(KeyS, Cmd);                                                       // once is enough
            Assert.StartsWith("Saved already", s.Said);
            s.Key(Key1, Cmd); s.Back();                                             // the next has the next number
            s.Key(KeyS, Cmd); s.Frames(60);
            Assert.True(File.Exists(Path.Combine(dir, "Pictures", "Snapshot 2.png")));
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>What was taken, saved and read again.</summary>
    private static uint[] Saved(Session s, string dir, int number, out int w, out int h)
    {
        s.Key(KeyS, Cmd); s.Frames(120);
        Assert.Equal($"Saved: Pictures/Snapshot {number}.png", s.Said);
        return Read(File.ReadAllBytes(Path.Combine(dir, "Pictures", $"Snapshot {number}.png")), out w, out h);
    }

    [Fact]
    public void The_pointer_is_in_it_if_it_is_wanted()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Click(80 + 340, 34 + 21 + 167);                                       // With the pointer
            Assert.Equal(1, s.Long("with_pointer"));
            s.M.Input.MouseMove(300, 200);
            s.M.Input.KeyDown(Cmd); s.Frames(1);
            s.M.Input.KeyDown(Key1); s.Frames(1);
            uint[]? before = null;
            for (var i = 0; i < 20 && s.Size.W == 0; i++) { if (s.Word("waiting") == 1) before = s.Screen(); s.Frames(1); }
            s.M.Input.KeyUp(Key1); s.M.Input.KeyUp(Cmd);
            s.Back();
            Assert.Equal(before, Saved(s, dir, 1, out _, out _));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_window_is_taken_whole_also_where_another_is_over_it()
    {
        var dir = Drive("paint.app");
        try
        {
            using var s = new Session(dir);
            s.Key(Key1, Cmd); s.Back();
            s.Key(KeyE, Cmd); s.Frames(200);                                        // saved, and open in Paint
            Assert.Equal("Snapshot 1.png", s.Front);
            Assert.True(File.Exists(Path.Combine(dir, "Pictures", "Snapshot 1.png")));
            var folder = s.Windows().Single(w => w.Path == "");
            var paint = s.Windows()[^1];
            Assert.Equal("system/apps/paint.app", paint.Path);
            var own = s.Windows().Single(w => w.Name == "Snapshot");
            s.Click(own.X + 100, own.Y + 5);                                        // Snapshot in front again
            Assert.Equal("Snapshot", s.Front);

            s.Key(Key2, Cmd); s.Frames(20);
            Assert.Equal(0, s.Word("waiting"));
            // a place in the folder that Paint is not over
            var (x, y) = (from dy in Enumerable.Range(0, folder.H) from dx in Enumerable.Range(0, folder.W) select (X: folder.X + dx, Y: folder.Y + dy))
                .First(p => p.X > folder.X + 8 && p.Y > folder.Y + 30 && !(p.X >= paint.X && p.X < paint.X + paint.W && p.Y >= paint.Y && p.Y < paint.Y + paint.H));
            Assert.True(folder.X + folder.W > paint.X && folder.Y + folder.H > paint.Y);   // (it is over some of it)
            s.Move(x, y);
            Assert.NotEqual(0, s.Long("lit"));
            s.Click(x, y);
            s.Back();
            Assert.Equal((folder.W, folder.H), s.Size);
            var picture = Saved(s, dir, 2, out var w, out var h);
            Assert.Equal((folder.W, folder.H), (w, h));
            Assert.Equal(0u, picture[0]);                                           // its corner: nothing there
            Assert.All(new[] { folder.W * 40 + 60, folder.W * folder.H / 2 + folder.W / 2 }, at => Assert.NotEqual(0u, picture[at]));
            Assert.InRange(picture.Count(p => p == 0), 4, 200);                     // (only its corners)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_part_is_dragged_over_and_Esc_leaves_it_and_Space_takes_a_window_instead()
    {
        var dir = Drive();
        try
        {
            Directory.CreateDirectory(Path.Combine(dir, "Pictures"));
            using var s = new Session(dir);
            s.Key(Key1, Cmd); s.Back();
            var all = Saved(s, dir, 1, out _, out _);
            s.Key(Key3, Cmd); s.Frames(20);
            Assert.DoesNotContain(s.Windows(), w => w.Name == "Snapshot");          // away while it is chosen
            s.Click(200, 100);                                                      // (a click is no part)
            Assert.DoesNotContain(s.Windows(), w => w.Name == "Snapshot");
            s.Drag(420, 240, 150, 60);                                              // from its foot to its top
            s.Back();
            Assert.Equal((271, 181), s.Size);
            var part = Saved(s, dir, 2, out var w, out var h);
            Assert.Equal((271, 181), (w, h));
            for (var y = 0; y < h; y++)
                for (var x = 0; x < w; x++)
                    Assert.Equal(all[(60 + y) * 640 + 150 + x], part[y * w + x]);

            s.Key(Key3, Cmd); s.Frames(20);
            s.Key(Esc);
            s.Back();
            Assert.Equal("Nothing was taken", s.Said);
            Assert.Equal((271, 181), s.Size);                                       // the one before it still there

            s.Key(Key3, Cmd); s.Frames(20);
            s.Key(Space);
            var folder = s.Windows()[^1];
            s.Click(folder.X + 100, folder.Y + 100);
            s.Back();
            Assert.Equal((folder.W, folder.H), s.Size);

            s.Key(Key2, Cmd); s.Frames(20);                                         // the right button leaves it too
            s.Click(folder.X + 100, folder.Y + 100, 1);
            s.Back();
            Assert.Equal("Nothing was taken", s.Said);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void It_waits_so_that_a_menu_can_be_opened()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Click(80 + 380, 34 + 21 + 139);                                       // 3 s
            Assert.Equal(1, s.Long("delay"));
            s.Key(Key1, Cmd);
            Assert.InRange(s.Word("waiting"), 150, 184);
            s.Click(101, 8);                                                        // NovaOS's File menu
            s.Frames(30);
            var open = s.Screen();
            Assert.Equal((0, 0), s.Size);
            for (var i = 0; i < 300 && s.Size.W == 0; i++) s.Frames(1);
            s.Key(Esc);
            s.Back();
            var picture = Saved(s, dir, 1, out _, out _);
            var differs = 0;                                                        // under its name, but for the pointer
            for (var y = 30; y < 100; y++) for (var x = 95; x < 180; x++) if (open[y * 640 + x] != picture[y * 640 + x]) differs++;
            Assert.Equal(0, differs);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void What_is_copied_is_in_NovaOSs_colours_for_Paint_and_the_others()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.M.Host.Clipboard = "words"u8.ToArray();
            s.Key(Key1, Cmd); s.Back();
            s.Key(KeyC, Cmd); s.Frames(60);
            Assert.StartsWith("Copied", s.Said);
            var scrap = File.ReadAllBytes(Path.Combine(dir, "system", "scrap.n68i"));
            Assert.Equal(32 + 640 * 360, scrap.Length);
            Assert.Equal("N68I", Encoding.ASCII.GetString(scrap, 0, 4));
            Assert.Equal((640, 360), (BinaryPrimitives.ReadInt16BigEndian(scrap.AsSpan(8)), BinaryPrimitives.ReadInt16BigEndian(scrap.AsSpan(10))));
            Assert.DoesNotContain((byte)0, scrap[32..]);                            // the desktop's colour is one of the cube's now
            Assert.Empty(s.M.Host.Clipboard);
            var picture = Saved(s, dir, 1, out _, out _);                           // … near what it was
            long far = 0; var n = 0;
            for (var y = 100; y < 300; y++)
                for (var x = 560; x < 640; x++, n++)
                {
                    var c = s.M.Bus.Read32(VidPalette + scrap[32 + y * 640 + x] * 4u);
                    far += (int)(c >> 16 & 255) - (int)(picture[y * 640 + x] >> 16 & 255);
                }
            Assert.InRange(far / (double)n, -8, 8);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void One_not_saved_is_asked_about_and_NovaOS_saves_it_when_it_is_shut_down()
    {
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                s.Click(80 + 340, 34 + 21 + 167);                                   // With the pointer, 5 s
                s.Click(80 + 415, 34 + 21 + 139);
                Assert.Equal((2, 1), (s.Long("delay"), s.Long("with_pointer")));
                s.Click(80 + 340, 34 + 21 + 139);                                   // (no wait)
                s.Key(Key1, Cmd); s.Back();
                s.Click(80 + 415, 34 + 21 + 139);
                var own = s.Windows()[^1];
                s.Click(own.X + 14, own.Y + 10); s.Frames(20);                      // closed: asked, and Esc is Cancel
                s.Key(Esc); s.Frames(20);
                Assert.Equal("Snapshot", s.Front);
                Assert.False(Directory.Exists(Path.Combine(dir, "Pictures")));
                Assert.True(s.M.Host.PressPower()); s.Frames(30);                   // shut down
                s.Key(Return); s.Frames(200);
                Assert.True(s.M.Host.PoweredOff);
                Assert.True(File.Exists(Path.Combine(dir, "Pictures", "Snapshot 1.png")));
            }
            using (var s = new Session(dir, again: true))                           // there again, as it was set
            {
                Assert.Equal("Snapshot", s.Front);
                Assert.Equal((2, 1), (s.Long("delay"), s.Long("with_pointer")));
                s.Click(80 + 340, 34 + 21 + 139);
                s.Key(Key1, Cmd); s.Back();
                var own = s.Windows()[^1];
                s.Click(own.X + 14, own.Y + 10); s.Frames(20);
                s.Key(Return); s.Frames(150);                                       // Save
                Assert.True(File.Exists(Path.Combine(dir, "Pictures", "Snapshot 2.png")));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_largest_screen_is_taken_too()
    {
        var dir = Drive();
        try
        {
            var cfg = new byte[148];                                                // NOS5: 1280 × 720
            "NOS5"u8.CopyTo(cfg);
            cfg[17] = 1;
            File.WriteAllBytes(Path.Combine(dir, "system", "novaos.cfg"), cfg);
            using var s = new Session(dir);
            Assert.Equal(1280, s.M.Video.ScreenWidth);
            s.Key(Key3, Cmd); s.Frames(40);
            s.Drag(10, 10, 1200, 700);
            s.Back();
            Assert.Equal((1191, 691), s.Size);
            s.Key(Key1, Cmd); s.Back();
            s.Key(KeyS, Cmd); s.Frames(200);
            Read(File.ReadAllBytes(Path.Combine(dir, "Pictures", "Snapshot 1.png")), out var w, out var h);
            Assert.Equal((1280, 720), (w, h));
        }
        finally { Directory.Delete(dir, true); }
    }

    // ── The packing on its own (pngmake.s) ──

    private const uint Pixels = 0x0200_0000, Palette = 0x0300_0000, Work = 0x0380_0000, Made = 0x0500_0000;

    [Theory]
    [InlineData("noise", 301, 97, false)]
    [InlineData("noise", 64, 40, true)]
    [InlineData("one", 640, 360, false)]
    [InlineData("one", 1, 1, false)]
    [InlineData("one", 2, 1, true)]
    [InlineData("rows", 777, 210, false)]                                           // (alike as far back as 32768, and farther)
    [InlineData("runs", 1000, 300, false)]                                          // every length there is, and every distance's code
    [InlineData("runs", 500, 300, true)]
    public void The_packed_PNG_unpacks_to_what_it_was_made_of(string kind, int w, int h, bool three)
    {
        var system = Path.Combine(Root(), "HD", "system");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        options.IncludePaths.Add(system);
        var program = M68kAssembler.AssembleText($"""
                include "nova68.i"
                text
        start:
        .wait:  tst.w   go
                beq.s   .wait
                move.l  #{Pixels},a0
                move.l  pal,a1
                move.l  #{Made},a2
                move.l  #{Work},a3
                move.l  wide,d0
                move.l  high,d1
                moveq   #1,d2
                bsr     png_make_file
                move.l  d0,result
                clr.w   go
                bra.s   .wait
                include "pngmake.s"
                bss
                even
        go:     ds.w    1
        wide:   ds.l    1
        high:   ds.l    1
        pal:    ds.l    1
        result: ds.l    1
        """, Path.Combine(system, "pngmake_test.s"), options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var r = new Random(68);
        var n = w * h * (three ? 3 : 1);
        var bytes = new byte[n];
        switch (kind)
        {
            case "noise": r.NextBytes(bytes); break;
            case "one": Array.Fill(bytes, (byte)7); break;
            case "rows": for (var i = 0; i < n; i++) bytes[i] = i < 32768 + 900 ? (byte)r.Next(256) : bytes[i - 32768 + (i / 5000 % 3 - 1) * 2]; break;
            case "runs":
                for (var i = 0; i < n;)
                    if (i > 4 && r.Next(3) > 0)
                    {
                        var back = Math.Min(i, 1 + (int)(Math.Pow(2, r.NextDouble() * 15)));
                        for (var k = r.Next(3, 300); k > 0 && i < n; k--, i++) bytes[i] = bytes[i - back];
                    }
                    else for (var k = r.Next(1, 9); k > 0 && i < n; k--) bytes[i++] = (byte)r.Next(256);
                break;
        }
        var pal = Enumerable.Range(0, 256).Select(i => 0xFF00_0000 | (uint)(i * 66_051 & 0xFF_FFFF)).ToArray();
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-pngmake-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        File.WriteAllBytes(Path.Combine(dir, "p.n68"), program.Output);
        using var m = new Machine();
        uint app = 0;
        m.Host.AppLoaded += (_, at) => { if (app == 0) app = at; };
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "p.n68";
        m.Reset();
        for (var i = 0; i < 10; i++) m.RunFrame();
        Directory.Delete(dir, true);
        bytes.CopyTo(m.Bus.Ram, (int)Pixels);
        for (var i = 0; i < 256; i++) BinaryPrimitives.WriteUInt32BigEndian(m.Bus.Ram.AsSpan((int)Palette + i * 4), pal[i]);
        uint At(string name) => (app == 0 ? 0x100000u : app) + (uint)program.Symbols[name];
        m.Bus.Write32(At("wide"), (uint)w);
        m.Bus.Write32(At("high"), (uint)h);
        m.Bus.Write32(At("pal"), three ? 0 : Palette);
        m.Bus.Write16(At("go"), 1);
        for (var i = 0; i < 1000 && m.Bus.Read16(At("go")) != 0; i++) m.RunFrame();
        Assert.Equal(0, m.Bus.Read16(At("go")));
        var length = (int)m.Bus.Read32(At("result"));
        Assert.InRange(length, 60, 2048 + (w * (three ? 3 : 1) + 1) * h * 9 / 8 + 9);   // (the room it is given)
        var got = Read(m.Bus.Ram.AsSpan((int)Made, length).ToArray(), out var pw, out var ph);
        Assert.Equal((w, h), (pw, ph));
        for (var i = 0; i < w * h; i++)
            Assert.Equal(three ? 0xFF00_0000 | (uint)(bytes[i * 3] << 16 | bytes[i * 3 + 1] << 8 | bytes[i * 3 + 2]) : bytes[i] == 0 ? 0 : pal[bytes[i]], got[i]);
    }

    // A PNG of 8 bits and a palette, read by the letter: each chunk's CRC, the rows' sum → its colours, 0 what is
    // see-through
    private static uint[] Read(byte[] file, out int w, out int h)
    {
        Assert.Equal(new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A }, file[..8]);
        w = h = 0;
        uint[] pal = [];
        var three = false;
        var data = new MemoryStream();
        var at = 8;
        var kinds = new List<string>();
        while (at < file.Length)
        {
            var n = BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(at));
            var kind = Encoding.ASCII.GetString(file, at + 4, 4);
            var chunk = file.AsSpan(at + 8, n);
            Assert.Equal(Crc(file.AsSpan(at + 4, n + 4)), BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(at + 8 + n)));
            kinds.Add(kind);
            switch (kind)
            {
                case "IHDR":
                    w = BinaryPrimitives.ReadInt32BigEndian(chunk); h = BinaryPrimitives.ReadInt32BigEndian(chunk[4..]);
                    three = chunk[9] == 2;                                          // (all colours, or a palette)
                    Assert.Equal(new byte[] { 8, (byte)(three ? 2 : 3), 0, 0, 0 }, chunk[8..].ToArray());
                    break;
                case "PLTE":
                    pal = new uint[n / 3];
                    for (var i = 0; i < pal.Length; i++) pal[i] = 0xFF00_0000 | (uint)(chunk[i * 3] << 16 | chunk[i * 3 + 1] << 8 | chunk[i * 3 + 2]);
                    break;
                case "tRNS": Assert.Equal(1, n); pal[0] = 0; break;
                case "IDAT": data.Write(chunk); break;
            }
            at += n + 12;
        }
        Assert.Equal("IEND", kinds[^1]);
        data.Position = 0;
        using var z = new ZLibStream(data, CompressionMode.Decompress);            // (it checks Adler-32's sum)
        var raw = new MemoryStream();
        z.CopyTo(raw);
        var bytes = raw.ToArray();
        var row = three ? w * 3 : w;
        Assert.Equal((row + 1) * h, bytes.Length);
        Assert.Equal(three, pal.Length == 0);
        var c = new uint[w * h];
        for (var y = 0; y < h; y++)
        {
            Assert.Equal(0, bytes[y * (row + 1)]);
            var r = bytes.AsSpan(y * (row + 1) + 1, row);
            for (var x = 0; x < w; x++)
                c[y * w + x] = three ? 0xFF00_0000 | (uint)(r[x * 3] << 16 | r[x * 3 + 1] << 8 | r[x * 3 + 2]) : pal[r[x]];
        }
        return c;
    }

    private static uint Crc(ReadOnlySpan<byte> bytes)
    {
        var c = 0xFFFF_FFFFu;
        foreach (var b in bytes) { c ^= b; for (var i = 0; i < 8; i++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1; }
        return ~c;
    }
}
