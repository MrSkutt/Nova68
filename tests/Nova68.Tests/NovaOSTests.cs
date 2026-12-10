using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class NovaOSTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static Machine Boot(string drive, string? program = null, int frames = 60, bool shift = false)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive);
        m.Host.BootPath = program;
        m.Reset();
        if (shift) m.Input.KeyDown(0xE1);
        for (var i = 0; i < frames; i++) m.RunFrame();
        return m;
    }

    private static uint Pixel(Machine m, int x, int y) => m.Screen[y * m.Video.ScreenWidth + x] & 0xFF_FFFF;

    [Fact]
    public void The_machine_without_a_program_starts_NovaOS_unless_Shift_is_held()
    {
        var examples = Path.Combine(Root(), "examples");
        var cfg = Path.Combine(examples, "system", "novaos.cfg");
        var kept = File.Exists(cfg) ? File.ReadAllBytes(cfg) : null;
        File.Delete(cfg);
        try
        {
            using (var m = Boot(examples))
            {
                Assert.Equal(0xF8F8FBu, Pixel(m, 300, 2));                  // the menu bar
                Assert.NotEqual(0u, m.Video.Read(Video.Copper, 4));         // the desktop's gradient
                Assert.NotEqual(Pixel(m, 600, 40), Pixel(m, 600, 340));     // dark at the top, light below
                Assert.Equal(0xFFFFFFu, Pixel(m, 250, 200));                // the drive's window, white inside
                Assert.True(m.Input.HidePointer);                           // its own pointer: the computer's hidden
            }
            using (var m = Boot(examples, shift: true))
                Assert.Contains(TextScreen.Read(m), l => l.Contains("The drive: /"));
        }
        finally
        {
            File.Delete(cfg);
            if (kept is not null) File.WriteAllBytes(cfg, kept);
        }
    }

    [Fact]
    public void Run_starts_a_program_instead_and_then_the_caller_again_told_how_it_ended()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-run-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "games"));
        try
        {
            // the shell: started afresh, it runs the game; told how it ended, it keeps that and waits
            Build(Path.Combine(dir, "shell.s"), """
                        include "nova68.i"
                        text
                start:  tst.l   d0
                        bne.s   .back
                        or.w    #INP_HIDEPOINTER,INP+INP_CTRL
                        lea     missing(pc),a0          ; not there: Run returns the error
                        rom     ROM_RUN
                        move.l  d0,$200008
                        lea     game(pc),a0
                        rom     ROM_RUN
                        bra.s   *
                .back:  move.l  d0,$200000
                        move.l  d1,$200004
                .wait:  rom     ROM_WAITVBL
                        bra.s   .wait
                missing:
                        dc.b    "/games/missing.n68",0
                game:   dc.b    "games/quit.n68",0
                """);
            Build(Path.Combine(dir, "games", "quit.s"), """
                        include "nova68.i"
                        text
                start:  move.l  #$12345678,$200010      ; it ran
                        move.w  INP+INP_CTRL,$200014    ; the input as after reset
                        lea     VID+VID_SPRITE,a0       ; a sprite left on, for the ROM to clear
                        move.w  #SPR_ON,SPR_CTRL(a0)
                        moveq   #7,d1
                        rom     ROM_EXIT
                """);
            using var m = Boot(dir, "shell.n68", frames: 20);
            Assert.Equal(-1, (int)m.Bus.Read32(0x200008));              // not found
            Assert.Equal(0x12345678u, m.Bus.Read32(0x200010));
            Assert.Equal(1, m.Bus.Read16(0x200014));                    // the keyboard pad, the pointer shown
            Assert.Equal(1u, m.Bus.Read32(0x200000));                   // it ended …
            Assert.Equal(7u, m.Bus.Read32(0x200004));                   // … with 7
            Assert.Equal(0u, m.Video.Read(Video.SpriteBase + Video.SCtrl, 2));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void DirInfo_lists_every_file_with_its_size_and_time_and_Time_tells_the_clock()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-dir-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "sub"));
        Directory.CreateDirectory(Path.Combine(dir, "bin"));            // build folders are left out
        File.WriteAllText(Path.Combine(dir, "b.txt"), "hello");
        File.WriteAllBytes(Path.Combine(dir, "a.n68"), new byte[1234]);
        File.WriteAllText(Path.Combine(dir, ".hidden"), "");
        var changed = new DateTime(2026, 12, 10, 14, 32, 0, DateTimeKind.Local);
        File.SetLastWriteTime(Path.Combine(dir, "b.txt"), changed);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            (int Size, uint Time, string Name)? Entry(int i)
            {
                m.Bus.Ram[0x200000] = 0;                                    // the folder: the top
                m.Bus.Write32(0xFF05_0004, 0x200000);
                m.Bus.Write32(0xFF05_0008, (uint)i);
                m.Bus.Write32(0xFF05_000C, 0x200100);
                m.Bus.Write32(0xFF05_0000, 9);
                if ((int)m.Bus.Read32(0xFF05_0010) <= 0) return null;
                var name = System.Text.Encoding.UTF8.GetString(m.Bus.Ram, 0x200108, 56).Split('\0')[0];
                return ((int)m.Bus.Read32(0x200100), m.Bus.Read32(0x200104), name);
            }
            Assert.Equal("sub/", Entry(0)!.Value.Name);
            Assert.Equal(-1, Entry(0)!.Value.Size);
            Assert.Equal(("a.n68", 1234), (Entry(1)!.Value.Name, Entry(1)!.Value.Size));
            Assert.Equal("b.txt", Entry(2)!.Value.Name);
            Assert.Equal((uint)(changed - DateTime.UnixEpoch).TotalSeconds, Entry(2)!.Value.Time);   // the wall clock's time
            Assert.Null(Entry(3));

            m.Bus.Write32(0xFF05_0004, 0x200200);
            m.Bus.Write32(0xFF05_0000, 10);
            var now = DateTime.Now;
            var time = m.Bus.Read32(0xFF05_0010);
            Assert.InRange((int)(time >> 16), 0, 23);
            Assert.Equal(now.Year, m.Bus.Read16(0x200200));
            Assert.Equal(now.Month, m.Bus.Read8(0x200202));
        }
        finally { Directory.Delete(dir, true); }
    }

    // A drive with NovaOS and one more file in its top folder (after system/ in the list)
    private static string DriveWith(string name, byte[] data)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        File.Copy(Path.Combine(Root(), "examples", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.WriteAllBytes(Path.Combine(dir, name), data);
        return dir;
    }

    // The drive's window: the arrow to the file after system/, and Return
    private static void OpenSecond(Machine m)
    {
        foreach (var key in new[] { 0x4F, 0x4F, 0x28 })
        {
            m.Input.KeyDown(key);
            for (var i = 0; i < 2; i++) m.RunFrame();
            m.Input.KeyUp(key);
            for (var i = 0; i < 2; i++) m.RunFrame();
        }
    }

    [Theory]
    [InlineData(false)]     // RGBA, 8 bits a channel, each row with another filter
    [InlineData(true)]      // 4 bits a pixel from a palette, see-through by tRNS
    public void NovaOS_reads_a_PNG_itself_and_shows_it_pixel_for_pixel(bool palette)
    {
        // 48 × 32 of pure colours (exact in the colour cube) and see-through pixels, packed by zlib
        const int W = 48, H = 32;
        uint[] colours = [0x00000000, 0xFF000000, 0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFF00, 0xFF00FFFF, 0xFFFF00FF, 0xFFFFFFFF];
        var random = new Random(68);
        var index = new byte[W * H];
        for (var i = 0; i < index.Length; i++) index[i] = (byte)random.Next(colours.Length);
        var picture = index.Select(i => colours[i]).ToArray();
        var dir = DriveWith("pic.png", palette ? PalettePng(index, colours, W, H) : Png(picture, W, H));
        try
        {
            using var m = Boot(dir);
            OpenSecond(m);
            for (var i = 0; i < 30; i++) m.RunFrame();
            // the window: cascaded after the drive's, the picture 8 times larger inside it
            int x0 = 80 + 26 + 1, y0 = 19 + 34 + 22 + 22;
            for (var y = 0; y < H; y++)
                for (var x = 0; x < W; x++)
                {
                    var shown = Pixel(m, x0 + x * 8 + 4, y0 + y * 8 + 4);
                    var want = picture[y * W + x];
                    if (want >> 24 == 0) Assert.Contains(shown, new[] { 0xFFFFFFu, 0xDADBE2u });    // the checked ground
                    else Assert.Equal(want & 0xFF_FFFF, shown);
                }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_folders_scroll_bar_pages_when_clicked_and_its_thumb_drags()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        for (var i = 0; i < 40; i++) File.WriteAllText(Path.Combine(dir, $"file{i:00}.txt"), "text");
        try
        {
            using var m = Boot(dir);
            void Mouse(int x, int y, bool? down = null)
            {
                m.Input.MouseMove(x, y);
                if (down is { } d) m.Input.MouseButton(0, d);
                for (var i = 0; i < 2; i++) m.RunFrame();
            }
            uint[] Window() => [.. Enumerable.Range(70, 230).SelectMany(y => Enumerable.Range(60, 400).Select(x => Pixel(m, x, y)))];
            // the drive's window: 440 wide from x 48, its scroll bar the 10 pixels at its right edge
            var top = Window();
            Mouse(482, 290, true);                      // below the thumb: a page down
            Mouse(482, 290, false);
            var paged = Window();
            Assert.False(top.SequenceEqual(paged), "a click below the thumb scrolls");
            Mouse(482, 200, true);                      // the thumb, now lower down (149–237), dragged to the top
            Mouse(482, 120);
            Mouse(482, 60);
            Mouse(482, 60, false);
            Assert.True(top.SequenceEqual(Window()), "the thumb dragged to the top shows the top again");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void NovaOS_plays_a_song_in_its_player()
    {
        var dir = DriveWith("song.n68s", File.ReadAllBytes(Path.Combine(Root(), "examples", "asm", "music", "neon_drive.n68s")));
        try
        {
            using var m = Boot(dir);
            OpenSecond(m);
            double sum = 0;
            for (var i = 0; i < 240; i++)
            {
                m.RunFrame();
                foreach (var v in m.Audio.FrameSamples) sum += v * v;
            }
            Assert.True(sum > 1, $"the song is heard ({sum:0.0})");
        }
        finally { Directory.Delete(dir, true); }
    }

    // A PNG of RGBA pixels: its rows filtered in turn by none, sub, up, average and Paeth
    private static byte[] Png(uint[] argb, int w, int h)
    {
        var raw = new byte[h * (1 + w * 4)];
        byte At(int x, int y, int c) => x < 0 || y < 0 ? (byte)0 : (byte)(argb[y * w + x] >> (c == 3 ? 24 : 16 - c * 8));
        for (var y = 0; y < h; y++)
        {
            var filter = y % 5;
            var row = y * (1 + w * 4);
            raw[row] = (byte)filter;
            for (var x = 0; x < w; x++)
                for (var c = 0; c < 4; c++)
                {
                    int v = At(x, y, c), a = At(x - 1, y, c), b = At(x, y - 1, c), d = At(x - 1, y - 1, c);
                    int p = a + b - d, pa = Math.Abs(p - a), pb = Math.Abs(p - b), pc = Math.Abs(p - d);
                    var predicted = filter switch
                    {
                        1 => a, 2 => b, 3 => (a + b) / 2,
                        4 => pa <= pb && pa <= pc ? a : pb <= pc ? b : d,
                        _ => 0,
                    };
                    raw[row + 1 + x * 4 + c] = (byte)(v - predicted);
                }
        }
        return PngFile(w, h, 8, 6, raw, []);
    }

    // A PNG of 4 bits a pixel from a palette (colour 0 see-through), unfiltered
    private static byte[] PalettePng(byte[] index, uint[] palette, int w, int h)
    {
        var row = (w + 1) / 2;
        var raw = new byte[h * (1 + row)];
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
                raw[y * (1 + row) + 1 + x / 2] |= (byte)(index[y * w + x] << (x % 2 == 0 ? 4 : 0));
        var plte = palette.SelectMany(c => new[] { (byte)(c >> 16), (byte)(c >> 8), (byte)c }).ToArray();
        var trns = palette.Select(c => (byte)(c >> 24)).ToArray();
        return PngFile(w, h, 4, 3, raw, [("PLTE", plte), ("tRNS", trns)]);
    }

    private static byte[] PngFile(int w, int h, byte depth, byte type, byte[] raw, (string Type, byte[] Data)[] chunks)
    {
        var packed = new MemoryStream();
        using (var z = new System.IO.Compression.ZLibStream(packed, System.IO.Compression.CompressionLevel.Optimal, true))
            z.Write(raw);
        var png = new MemoryStream();
        png.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        void Chunk(string type, byte[] data)
        {
            var body = System.Text.Encoding.ASCII.GetBytes(type).Concat(data).ToArray();
            png.Write(BigEndian((uint)data.Length));
            png.Write(body);
            png.Write(BigEndian(Crc(body)));
        }
        var header = BigEndian((uint)w).Concat(BigEndian((uint)h)).Concat(new byte[] { depth, type, 0, 0, 0 }).ToArray();
        Chunk("IHDR", header);
        foreach (var (type2, data) in chunks) Chunk(type2, data);
        Chunk("IDAT", packed.ToArray());
        Chunk("IEND", []);
        return png.ToArray();
    }

    private static byte[] BigEndian(uint v) => [(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v];

    private static uint Crc(byte[] data)
    {
        var crc = 0xFFFF_FFFFu;
        foreach (var b in data)
        {
            crc ^= b;
            for (var k = 0; k < 8; k++) crc = (crc & 1) != 0 ? 0xEDB8_8320 ^ (crc >> 1) : crc >> 1;
        }
        return ~crc;
    }

    private static void Build(string source, string text)
    {
        File.WriteAllText(source, text);
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleFile(source, options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        File.WriteAllBytes(Path.ChangeExtension(source, ".n68"), r.Output);
    }

    [Fact]
    public void NovaOS_is_byte_for_byte_the_program_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "examples", "system");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "novaos.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "novaos.n68")), r.Output);
    }
}
