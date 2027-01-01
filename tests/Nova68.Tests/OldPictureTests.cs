using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

// The Atari ST's and the Amiga's pictures (OldPictures), made here as their programs save them;
// NovaOS shows them, Paint opens them
[Collection(nameof(CpuCollection))]
public class OldPictureTests
{
    // An ST low-resolution screen: the colour of each pixel from a function, in 4 planes
    private static byte[] StLow(Func<int, int, int> colour, int lines = 200)
    {
        var s = new byte[lines * 160];
        for (var y = 0; y < lines; y++)
            for (var x = 0; x < 320; x++)
            {
                var c = colour(x, y);
                for (var p = 0; p < 4; p++)
                    if ((c >> p & 1) != 0)
                    {
                        var at = y * 160 + x / 16 * 8 + p * 2 + (x & 15) / 8;
                        s[at] |= (byte)(0x80 >> (x & 7));
                    }
            }
        return s;
    }

    private static byte[] Palette(params int[] words) => [.. Enumerable.Range(0, 16).SelectMany(i => new[] { (byte)((i < words.Length ? words[i] : 0) >> 8), (byte)(i < words.Length ? words[i] : 0) })];

    // PackBits: runs of 3 or more as runs, the rest as they are
    private static byte[] Pack(byte[] b)
    {
        var o = new List<byte>();
        for (var i = 0; i < b.Length;)
        {
            var run = 1;
            while (i + run < b.Length && run < 128 && b[i + run] == b[i]) run++;
            if (run >= 3) { o.Add((byte)(1 - run)); o.Add(b[i]); i += run; continue; }
            var start = i;
            while (i < b.Length && i - start < 128 && !(i + 2 < b.Length && b[i] == b[i + 1] && b[i] == b[i + 2])) i++;
            o.Add((byte)(i - start - 1));
            o.AddRange(b[start..i]);
        }
        return [.. o];
    }

    private static readonly int[] Colours = [0x000, 0x700, 0x070, 0x007, 0x777, 0x740];
    private static int Bars(int x, int y) => x / 64 + (y >= 100 ? 0 : 0);           // five bars, colours 0–4

    [Fact]
    public void DEGAS_and_its_packed_PC1_and_NEOchrome_read_as_the_ST_shows_them()
    {
        var screen = StLow(Bars);
        var pi1 = OldPictures.Read([0, 0, .. Palette(Colours), .. screen], "a.pi1");
        Assert.Equal((320, 200), (pi1.Width, pi1.Height));
        Assert.Equal([0x000000u, 0xFF0000, 0x00FF00, 0x0000FF, 0xFFFFFF], Enumerable.Range(0, 5).Select(i => pi1.Pixels[100 * 320 + i * 64 + 10]));

        // PC1: each line's planes one after another, PackBits
        var lines = new List<byte>();
        for (var y = 0; y < 200; y++)
            for (var p = 0; p < 4; p++)
                for (var i = 0; i < 40; i += 2)
                {
                    lines.Add(screen[y * 160 + i / 2 * 8 + p * 2]);
                    lines.Add(screen[y * 160 + i / 2 * 8 + p * 2 + 1]);
                }
        var packed = new List<byte>();
        for (var y = 0; y < 200; y++)
            for (var p = 0; p < 4; p++) packed.AddRange(Pack([.. lines.Skip((y * 4 + p) * 40).Take(40)]));
        var pc1 = OldPictures.Read([0x80, 0, .. Palette(Colours), .. packed, .. new byte[32]], "a.pc1");
        Assert.Equal(pi1.Pixels, pc1.Pixels);

        var neo = new byte[128];
        Palette(Colours).CopyTo(neo, 4);
        Assert.Equal(pi1.Pixels, OldPictures.Read([.. neo, .. screen], "a.neo").Pixels);

        var steColours = Palette(0x000, 0xF00);                 // an STE's 4 bits: its extra bit the lowest
        Assert.Equal(0xFF0000u, OldPictures.Read([0, 0, .. steColours, .. screen], "b.pi1").Pixels[64 + 10]);

        var medium = OldPictures.Read([0, 1, .. Palette(Colours), .. screen], "c.pi2");
        Assert.Equal((640, 400), (medium.Width, medium.Height));  // (its lines twice, its pixels tall)
        var high = OldPictures.Read([0, 2, .. Palette(Colours), .. screen], "d.pi3");
        Assert.Equal((640, 400), (high.Width, high.Height));
        Assert.Equal(0xFFFFFFu, high.Pixels[0]);                 // (bit 0: white)
    }

    [Fact]
    public void Spectrum_512_chooses_each_pixels_colour_from_its_lines_48_SPU_and_SPC()
    {
        // colour 2 everywhere: palette 0's, 1's or 2's colour 2 by where it is (FindIndex)
        var screen = StLow((_, _) => 2);
        var palettes = new byte[199 * 48 * 2];
        for (var line = 0; line < 199; line++)
            for (var set = 0; set < 3; set++)
            {
                var w = new[] { 0x700, 0x070, 0x007 }[set];
                palettes[(line * 48 + set * 16 + 2) * 2] = (byte)(w >> 8);
                palettes[(line * 48 + set * 16 + 2) * 2 + 1] = (byte)w;
            }
        var spu = OldPictures.Read([.. screen, .. palettes], "a.spu");
        Assert.Equal((320, 199), (spu.Width, spu.Height));
        // x1 = 10 × 2 + 1 = 21: before it palette 0, to 180 palette 1, after it palette 2
        Assert.Equal([0xFF0000u, 0x00FF00, 0x00FF00, 0x0000FF], new[] { 0, 21, 180, 181 }.Select(x => spu.Pixels[50 * 320 + x]));

        // SPC: the planes (lines 1–199) one after another, run-length packed; each palette its bits and colours
        var planes = new List<byte>();
        for (var p = 0; p < 4; p++)
            for (var at = 160; at < 32000; at += 8) { planes.Add(screen[at + p * 2]); planes.Add(screen[at + p * 2 + 1]); }
        var data = new List<byte>();
        for (var i = 0; i < planes.Count;)
        {
            var run = 1;
            while (i + run < planes.Count && run < 129 && planes[i + run] == planes[i]) run++;
            if (run >= 2) { data.Add((byte)(sbyte)(2 - run)); data.Add(planes[i]); i += run; }
            else { data.Add(0); data.Add(planes[i]); i++; }
        }
        var colours = new List<byte>();
        for (var k = 0; k < 597; k++) { colours.AddRange(new byte[] { 0, 4 }); colours.Add(palettes[(k * 16 + 2) * 2]); colours.Add(palettes[(k * 16 + 2) * 2 + 1]); }
        var head = new byte[12];
        head[0] = (byte)'S'; head[1] = (byte)'P';
        head[4] = (byte)(data.Count >> 24); head[5] = (byte)(data.Count >> 16); head[6] = (byte)(data.Count >> 8); head[7] = (byte)data.Count;
        head[10] = (byte)(colours.Count >> 8); head[11] = (byte)colours.Count;
        Assert.Equal(spu.Pixels, OldPictures.Read([.. head, .. data, .. colours], "a.spc").Pixels);
    }

    // An IFF ILBM: its BMHD, CMAP, CAMG and BODY (ByteRun1), the colour of each pixel from a function
    private static byte[] Ilbm(int w, int h, int planes, byte[] cmap, uint camg, Func<int, int, int> value)
    {
        var rowBytes = (w + 15) / 16 * 2;
        var body = new List<byte>();
        for (var y = 0; y < h; y++)
            for (var p = 0; p < planes; p++)
            {
                var row = new byte[rowBytes];
                for (var x = 0; x < w; x++)
                    if ((value(x, y) >> p & 1) != 0) row[x / 8] |= (byte)(0x80 >> (x & 7));
                body.AddRange(Pack(row));
            }
        static byte[] Chunk(string id, byte[] data) =>
            [.. Encoding.ASCII.GetBytes(id), (byte)(data.Length >> 24), (byte)(data.Length >> 16), (byte)(data.Length >> 8), (byte)data.Length, .. data, .. data.Length % 2 == 1 ? new byte[1] : []];
        byte[] bmhd = [(byte)(w >> 8), (byte)w, (byte)(h >> 8), (byte)h, 0, 0, 0, 0, (byte)planes, 0, 1, 0, 0, 0, 10, 11, (byte)(w >> 8), (byte)w, (byte)(h >> 8), (byte)h];
        byte[] inner = [.. "ILBM"u8, .. Chunk("BMHD", bmhd), .. Chunk("CMAP", cmap), .. Chunk("CAMG", [(byte)(camg >> 24), (byte)(camg >> 16), (byte)(camg >> 8), (byte)camg]), .. Chunk("BODY", [.. body])];
        return [.. "FORM"u8, (byte)(inner.Length >> 24), (byte)(inner.Length >> 16), (byte)(inner.Length >> 8), (byte)inner.Length, .. inner];
    }

    [Fact]
    public void Deluxe_Paints_IFF_reads_its_colours_Extra_Half_Brite_HAM6_and_PBM()
    {
        // 32 colours, their 4-bit values widened (as old programs wrote them: low halves 0)
        var cmap = new byte[32 * 3];
        cmap[3] = 0xF0;                                         // colour 1: red
        cmap[6 * 3 + 1] = 0xA0;                                 // colour 6: green, 10 of 15
        var five = OldPictures.Read(Ilbm(100, 20, 5, cmap, 0, (x, _) => x < 50 ? 1 : 6), "a.iff");
        Assert.Equal((100, 20), (five.Width, five.Height));
        Assert.Equal((0xFF0000u, 0x00AA00u), (five.Pixels[0], five.Pixels[99]));

        var ehb = OldPictures.Read(Ilbm(16, 1, 6, cmap, 0x80, (x, _) => x < 8 ? 1 : 33), "b.lbm");   // 33: colour 1 at half
        Assert.Equal((0xFF0000u, 0x7F0000u), (ehb.Pixels[0], ehb.Pixels[8]));

        // HAM6: colour 1, then green changed to 15, then blue to 8
        var ham = OldPictures.Read(Ilbm(3, 1, 6, cmap, 0x800, (x, _) => x switch { 0 => 1, 1 => 0x30 | 15, _ => 0x10 | 8 }), "c.iff");
        Assert.Equal([0xFF0000u, 0xFFFF00, 0xFFFF88], ham.Pixels);
        Assert.Contains("HAM6", ham.Kind);

        // PBM (Deluxe Paint on the PC): a byte a pixel, each line even
        static byte[] Chunk(string id, byte[] data) =>
            [.. Encoding.ASCII.GetBytes(id), (byte)(data.Length >> 24), (byte)(data.Length >> 16), (byte)(data.Length >> 8), (byte)data.Length, .. data, .. data.Length % 2 == 1 ? new byte[1] : []];
        byte[] inner = [.. "PBM "u8, .. Chunk("BMHD", [0, 3, 0, 2, 0, 0, 0, 0, 8, 0, 0, 0, 0, 0, 1, 1, 0, 3, 0, 2]), .. Chunk("CMAP", [0, 0, 0, 0x12, 0x34, 0x56]), .. Chunk("BODY", [1, 0, 1, 0, 0, 0, 1, 0])];
        var pbm = OldPictures.Read([.. "FORM"u8, 0, 0, 0, (byte)inner.Length, .. inner], "d.lbm");
        Assert.Equal([0x123456u, 0, 0x123456, 0, 0, 0x123456], pbm.Pixels);

        var png = OldPictures.Png(five);                        // as NovaOS gets it: a PNG
        Assert.Equal("\x89PNG", Encoding.Latin1.GetString(png, 0, 4));
        Assert.Throws<InvalidDataException>(() => OldPictures.Read("FORM\0\0\0\x04TDDD"u8.ToArray(), "x.iff"));
    }

    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    [Fact]
    public void NovaOS_shows_a_DEGAS_picture_and_Paint_opens_one_dropped_on_it_saving_it_beside_it_as_n68i()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        var pi1 = new byte[] { 0, 0 }.Concat(Palette(Colours)).Concat(StLow(Bars)).ToArray();
        File.WriteAllBytes(Path.Combine(dir, "t.pi1"), pi1);
        try
        {
            using (var m = new Machine())                       // a double-click: in a window of its own
            {
                m.LoadRom(SystemRom.Load());
                m.Host.Mount(dir);
                m.Reset();
                for (var i = 0; i < 90; i++) m.RunFrame();
                NovaOSTests.OpenSecondOf(m);
                for (var i = 0; i < 30; i++) m.RunFrame();
                var (top, left) = NovaOSTests.FrontOrigin(m);
                Assert.Equal(0xFF0000u, m.Screen[(top + 50) * m.Video.ScreenWidth + left + 64 + 20] & 0xFFFFFF);   // its red bar
            }
            using (var m = new Machine())                       // dropped on Paint: its picture, 320 × 200
            {
                uint app = 0;
                m.Host.AppLoaded += (_, at) => { if (app == 0) app = at; };
                m.LoadRom(SystemRom.Load());
                m.Host.Mount(dir);
                m.Host.BootPath = "system/apps/paint.app";
                m.Reset();
                void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
                Frames(90);
                m.Input.MouseMove(250, 53); Frames(20);         // the drive's window in front, t.pi1 dragged to Paint
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
                m.Input.MouseMove(226, 93); Frames(20);
                m.Input.MouseButton(0, true); Frames(3);
                for (var i = 1; i <= 10; i++) { m.Input.MouseMove(226 + i * 32, 93 + i * 9); Frames(2); }
                Frames(10);
                m.Input.MouseButton(0, false); Frames(60);
                var options = new Nova68.Assembler.AssemblerOptions();
                options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
                var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "paint.s"), options).Symbols;
                Assert.Equal((320, 200), ((int)m.Bus.Read16(app + (uint)sym["pw"]), (int)m.Bus.Read16(app + (uint)sym["ph"])));
                var keep = Encoding.ASCII.GetString(m.Bus.Ram, (int)(app + (uint)sym["keep"]), 16).Split('\0')[0];
                Assert.Equal("/t.n68i", keep);                  // (saved beside it, never over it)
            }
            Assert.Equal(pi1, File.ReadAllBytes(Path.Combine(dir, "t.pi1")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_symbol_of_Calamus_is_read_as_a_picture_256_on_its_longer_side_see_through_round_it()
    {
        var root = AppContext.BaseDirectory;
        while (!Directory.Exists(Path.Combine(root, "HD", "system", "symbols"))) root = Path.GetDirectoryName(root)!;
        var file = Path.Combine(root, "HD", "system", "symbols", "Shapes", "heart.cvg");
        Assert.True(OldPictures.Known(file));
        var p = OldPictures.Read(File.ReadAllBytes(file), file);
        Assert.Equal(OldPictures.CvgSide, Math.Max(p.Width, p.Height));
        Assert.Equal(0u, p.Pixels[0] >> 24);                                       // its corner see-through
        Assert.Equal(0xFFu, p.Pixels[p.Height / 2 * p.Width + p.Width / 2] >> 24);  // its middle drawn
        Assert.NotEmpty(OldPictures.Png(p));
    }

    [Fact]
    public void A_GEM_picture_is_read_its_lines_runs_patterns_and_repeats_and_XIMGs_colours()
    {
        // 20 × 5, one plane: a line of runs (8 black, 8 white, 4 as they are), one given three times (a pattern
        // of two bytes, then bytes as they are), and one of bytes as they are
        byte[] img =
        [
            0, 1, 0, 8, 0, 1, 0, 2, 0, 85, 0, 85, 0, 20, 0, 5,
            0x81, 0x01, 0x80, 1, 0xF0,
            0, 0, 0xFF, 3, 0, 1, 0xAA, 0x55, 0x80, 1, 0x00,
            0x80, 3, 0x0F, 0xF0, 0xA0,
        ];
        Assert.True(OldPictures.Known("duck.IMG"));
        var p = OldPictures.Read(img, "duck.img");
        Assert.Equal((20, 5, "GEM picture"), (p.Width, p.Height, p.Kind));
        string Row(int y) => string.Concat(Enumerable.Range(0, 20).Select(x => p.Pixels[y * 20 + x] == 0 ? '#' : '.'));
        Assert.Equal("########........####", Row(0));
        Assert.Equal("#.#.#.#..#.#.#.#....", Row(1));
        Assert.Equal((Row(1), Row(1)), (Row(2), Row(3)));
        Assert.Equal("....########....#.#.", Row(4));

        // two planes and XIMG's colours (thousandths): 4 × 1, the colours 0 to 3 from the left
        byte[] ximg =
        [
            0, 1, 0, 23, 0, 2, 0, 1, 0, 85, 0, 85, 0, 4, 0, 1, .. "XIMG"u8, 0, 0,
            0x03, 0xE8, 0x03, 0xE8, 0x03, 0xE8,   0x03, 0xE8, 0, 0, 0, 0,   0, 0, 0x03, 0xE8, 0, 0,   0, 0, 0, 0, 0x01, 0xF4,
            0x80, 1, 0x50, 0x80, 1, 0x30,
        ];
        var q = OldPictures.Read(ximg, "four.img");
        Assert.Equal([0xFFFFFFu, 0xFF0000u, 0x00FF00u, 0x00007Fu], q.Pixels);
        Assert.Equal(new byte[] { 0, 1, 2, 3 }, q.Indices);
        Assert.NotEmpty(OldPictures.Png(q));
        Assert.Throws<InvalidDataException>(() => OldPictures.Read(img[..10], "cut.img"));
    }

    [Fact]
    public void A_raster_picture_of_Calamus_is_read_its_runs_unpacked_into_lines_of_whole_bytes()
    {
        // 12 × 3: lines of two bytes, packed as one run of bytes: $81 v, v three times less… $80 + n: n + 1 times;
        // n below $80: n + 1 bytes as they are. Here: FF FF | FF 00 | 0F F0
        var data = new byte[] { 0x82, 0xFF, 0x02, 0x00, 0x0F, 0xF0 };
        byte[] crg =
        [
            .. "CALAMUSCRG"u8, 0x03, 0xE8, 0, 2, 0, 0, 0, 0, 0, 0x80,
            0, 0, 0, 12, 0, 0, 0, 3, 0, 0, 0, 2, 1, 0, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, (byte)data.Length,
            .. data,
        ];
        Assert.True(OldPictures.Known("camera.crg"));
        var p = OldPictures.Read(crg, "camera.crg");
        Assert.Equal((12, 3, "Calamus raster picture"), (p.Width, p.Height, p.Kind));
        string Row(int y) => string.Concat(Enumerable.Range(0, 12).Select(x => p.Pixels[y * 12 + x] == 0 ? '#' : '.'));
        Assert.Equal(("############", "########....", "....########"), (Row(0), Row(1), Row(2)));
        Assert.NotEmpty(OldPictures.Png(p));
        Assert.Throws<InvalidDataException>(() => OldPictures.Read(crg[..30], "cut.crg"));
    }

    // ── GIF, TIFF and JPEG ──────────────────────────────────────────────────────────────────────────────────

    // LZW as a GIF has it (the lowest bits first) or as a TIFF has it (the highest first, a code a bit wider one
    // code sooner, the table begun anew before it is quite full)
    private static byte[] Lzw(byte[] data, int least, bool tiff)
    {
        int clear = 1 << least, end = clear + 1, next = end + 1, width = least + 1;
        var table = new Dictionary<(int, byte), int>();
        var o = new List<byte>();
        ulong bits = 0;
        var have = 0;
        void Put(int code)
        {
            if (tiff) bits = bits << width | (uint)code;
            else bits |= (ulong)code << have;
            have += width;
            for (; have >= 8; have -= 8)
            {
                o.Add(tiff ? (byte)(bits >> have - 8) : (byte)bits);
                if (!tiff) bits >>= 8;
            }
        }
        Put(clear);
        var before = -1;
        foreach (var b in data)
        {
            if (before < 0) { before = b; continue; }
            if (table.TryGetValue((before, b), out var known)) { before = known; continue; }
            Put(before);
            if (next < (tiff ? 4094 : 4096))
            {
                table[(before, b)] = next++;
                if (next - (tiff ? 0 : 1) == 1 << width && width < 12) width++;
            }
            else
            {
                Put(clear);
                table.Clear();
                (next, width) = (end + 1, least + 1);
            }
            before = b;
        }
        if (before >= 0) Put(before);
        if (next + (tiff ? 1 : 0) == 1 << width && width < 12) width++;     // (the reader has made one more by now)
        Put(end);
        if (have > 0) o.Add(tiff ? (byte)(bits << 8 - have) : (byte)bits);
        return [.. o];
    }

    // A GIF of one image, as the programs write them: a graphics extension first, the image in the file's palette or
    // one of its own, its rows in order or interlaced, on a screen that may be larger than it
    internal static byte[] Gif(int w, int h, uint[] palette, byte[] indices, bool interlaced = false, bool own = false, (int W, int H, int Left, int Top)? screen = null)
    {
        var depth = 1;
        while (1 << depth < palette.Length) depth++;
        var colours = new byte[3 << depth];
        for (var i = 0; i < palette.Length; i++) (colours[i * 3], colours[i * 3 + 1], colours[i * 3 + 2]) = ((byte)(palette[i] >> 16), (byte)(palette[i] >> 8), (byte)palette[i]);
        var (sw, sh, left, top) = screen ?? (w, h, 0, 0);
        var rows = indices;
        if (interlaced)
        {
            var order = new[] { (From: 0, Step: 8), (From: 4, Step: 8), (From: 2, Step: 4), (From: 1, Step: 2) }
                .SelectMany(p => Enumerable.Range(0, h).Where(y => y >= p.From && (y - p.From) % p.Step == 0));
            rows = [.. order.SelectMany(y => indices.Skip(y * w).Take(w))];
        }
        var least = Math.Max(2, depth);
        var packed = Lzw(rows, least, false);
        var o = new List<byte>();
        void W16(int v) { o.Add((byte)v); o.Add((byte)(v >> 8)); }
        o.AddRange("GIF89a"u8.ToArray());
        W16(sw); W16(sh);
        o.Add((byte)(own ? 0 : 0x80 | depth - 1)); o.Add(0); o.Add(0);
        if (!own) o.AddRange(colours);
        o.AddRange(new byte[] { 0x21, 0xF9, 4, 0, 0, 0, 0, 0 });                    // (a graphics extension: passed over)
        o.Add(0x2C);
        W16(left); W16(top); W16(w); W16(h);
        o.Add((byte)((interlaced ? 0x40 : 0) | (own ? 0x80 | depth - 1 : 0)));
        if (own) o.AddRange(colours);
        o.Add((byte)least);
        for (var at = 0; at < packed.Length; at += 255)
        {
            var n = Math.Min(255, packed.Length - at);
            o.Add((byte)n);
            o.AddRange(packed.Skip(at).Take(n));
        }
        o.Add(0);
        o.Add(0x3B);
        return [.. o];
    }

    // Numbers that look thrown, the same every time: a picture that no packing makes much smaller
    private static byte[] Noise(int count, int colours)
    {
        var o = new byte[count];
        uint seed = 12345;
        for (var i = 0; i < count; i++)
        {
            seed = seed * 1103515245 + 12345;
            o[i] = (byte)((seed >> 16) % (uint)colours);
        }
        return o;
    }

    [Fact]
    public void A_GIF_is_read_in_its_own_palette_interlaced_or_not_and_on_the_screen_its_file_has()
    {
        // 160 × 120 of 16 colours, no pixel told by a rule from those before it: codes of every width, and more
        // of them than the table holds (so it is begun anew)
        uint[] palette = [.. Enumerable.Range(0, 16).Select(i => (uint)(i * 0x110000 | (15 - i) * 0x001100 | i * 7))];
        var noise = Noise(160 * 120, 16);
        Assert.True(OldPictures.Known("Shuttle.GIF"));
        var p = OldPictures.Read(Gif(160, 120, palette, noise), "shuttle.gif");
        Assert.Equal((160, 120, "GIF"), (p.Width, p.Height, p.Kind));
        Assert.Equal(noise, p.Indices);
        Assert.Equal(palette, p.Palette);
        Assert.Equal(noise.Select(i => palette[i]), p.Pixels);
        Assert.NotNull(OldPictures.N68i(p));                     // (its own palette: Paint has it as it is)

        // interlaced, in a palette of the image's own: the same picture
        var q = OldPictures.Read(Gif(160, 120, palette, noise, interlaced: true, own: true), "x.gif");
        Assert.Equal(noise, q.Indices);
        Assert.Equal(palette, q.Palette);

        // two colours (codes from 3 bits) in runs (a code that is the one being made), 5 × 3 at (2, 1) of a screen
        // of 10 × 6: on that screen, colour 0 round it
        byte[] small = [1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 1, 1, 1, 1, 1];
        var r = OldPictures.Read(Gif(5, 3, [0x000000, 0xFFFFFF], small, screen: (10, 6, 2, 1)), "y.gif");
        Assert.Equal((10, 6), (r.Width, r.Height));
        string Row(int y) => string.Concat(Enumerable.Range(0, 10).Select(x => r.Pixels[y * 10 + x] == 0 ? '.' : '#'));
        Assert.Equal(("..........", "..#####...", "..#...#...", "..#####...", ".........."), (Row(0), Row(1), Row(2), Row(3), Row(4)));

        // all 256 colours, 40 × 40
        uint[] many = [.. Enumerable.Range(0, 256).Select(i => (uint)(i << 16 | (255 - i) << 8 | i * 5 & 255))];
        var all = Noise(40 * 40, 256);
        Assert.Equal(all, OldPictures.Read(Gif(40, 40, many, all), "z.gif").Indices);

        // cut short: what there was of it; not a GIF at all: told so
        var cut = Gif(160, 120, palette, noise);
        var part = OldPictures.Read(cut[..(cut.Length / 2)], "cut.gif");
        Assert.Equal(noise[..1000], part.Indices![..1000]);
        Assert.Throws<InvalidDataException>(() => OldPictures.Read("GIF89a"u8.ToArray(), "no.gif"));
        Assert.Throws<InvalidDataException>(() => OldPictures.Read(new byte[64], "no.gif"));
    }

    // A TIFF as the programs write them: its rows in strips, packed or not, then its list of what it is
    private static byte[] Tiff(int w, int h, int kind, int bits, int samples, byte[] rows, int packing = 1, bool little = false,
        uint[]? palette = null, int rowsPerStrip = 0, bool differences = false, bool planes = false)
    {
        var o = new List<byte>();
        void W16(int v) { if (little) { o.Add((byte)v); o.Add((byte)(v >> 8)); } else { o.Add((byte)(v >> 8)); o.Add((byte)v); } }
        void W32(long v) { if (little) { W16((int)(v & 0xFFFF)); W16((int)(v >> 16)); } else { W16((int)(v >> 16)); W16((int)(v & 0xFFFF)); } }
        o.AddRange(little ? "II"u8.ToArray() : "MM"u8.ToArray());
        W16(42);
        W32(0);                                                 // (where its list is: put in at the end)
        if (rowsPerStrip == 0) rowsPerStrip = h;
        var inRow = planes ? 1 : samples;
        var rowBytes = (w * inRow * bits + 7) / 8;
        var offsets = new List<long>();
        var lengths = new List<long>();
        for (var p = 0; p < (planes ? samples : 1); p++)
            for (var y = 0; y < h; y += rowsPerStrip)
            {
                var strip = rows.Skip((p * h + y) * rowBytes).Take(Math.Min(rowsPerStrip, h - y) * rowBytes).ToArray();
                if (differences)                                // each sample as what it differs from the one before by
                    for (var row = 0; row < strip.Length; row += rowBytes)
                        for (var i = rowBytes - 1; i >= inRow; i--) strip[row + i] -= strip[row + i - inRow];
                byte[] packed = packing switch
                {
                    1 or 4 => strip,
                    5 => Lzw(strip, 8, true),
                    32773 => [.. Enumerable.Range(0, strip.Length / rowBytes).SelectMany(r => Pack(strip[(r * rowBytes)..((r + 1) * rowBytes)]))],
                    _ => Deflated(strip),
                };
                offsets.Add(o.Count);
                lengths.Add(packed.Length);
                o.AddRange(packed);
                if (o.Count % 2 != 0) o.Add(0);
            }
        long Words(IEnumerable<int> values)                     // values too many to be in the list itself: here, and where
        {
            var at = o.Count;
            foreach (var v in values) W16(v);
            return at;
        }
        long Longs(IEnumerable<long> values)
        {
            var at = o.Count;
            foreach (var v in values) W32(v);
            return at;
        }
        var depths = samples > 2 ? Words(Enumerable.Repeat(bits, samples)) : -1;
        var map = palette is null ? -1 : Words(new[] { 16, 8, 0 }.SelectMany(shift => Enumerable.Range(0, 1 << bits).Select(i => (int)((i < palette.Length ? palette[i] : 0) >> shift & 255) * 257)));
        var places = offsets.Count > 1 ? Longs(offsets) : -1;
        var sizes = offsets.Count > 1 ? Longs(lengths) : -1;
        var list = new List<(int Tag, int Type, long Count, long Value)>
        {
            (256, 3, 1, w), (257, 3, 1, h),
            (258, 3, samples, depths >= 0 ? depths : bits), (259, 3, 1, packing), (262, 3, 1, kind),
            (273, 4, offsets.Count, places >= 0 ? places : offsets[0]), (277, 3, 1, samples), (278, 3, 1, rowsPerStrip),
            (279, 4, offsets.Count, sizes >= 0 ? sizes : lengths[0]), (284, 3, 1, planes ? 2 : 1),
        };
        if (differences) list.Add((317, 3, 1, 2));
        if (palette is not null) list.Add((320, 3, 3 << bits, map));
        var start = o.Count;
        W16(list.Count);
        foreach (var (tag, type, count, value) in list)
        {
            W16(tag); W16(type); W32(count);
            if (type == 3 && count <= 2)                        // (a word or two: in the list itself, at the start of its four bytes)
            {
                W16((int)value);
                W16(count == 2 ? (int)value : 0);
            }
            else W32(value);
        }
        W32(0);
        var file = o.ToArray();
        for (var i = 0; i < 4; i++) file[4 + i] = (byte)(start >> (little ? i * 8 : 24 - i * 8));
        return file;
    }

    private static byte[] Deflated(byte[] data)
    {
        var o = new MemoryStream();
        using (var z = new System.IO.Compression.ZLibStream(o, System.IO.Compression.CompressionLevel.Optimal)) z.Write(data);
        return o.ToArray();
    }

    [Theory]
    [InlineData(1, false)]
    [InlineData(1, true)]
    [InlineData(5, false)]
    [InlineData(5, true)]
    [InlineData(32773, false)]
    [InlineData(8, true)]
    public void A_TIFF_is_read_of_either_byte_order_not_packed_or_packed_by_LZW_PackBits_or_Deflate(int packing, bool little)
    {
        // RGB, 61 × 47, in strips: half of it a slope, half with no rule to it (for LZW's widest codes, and its table
        // begun anew)
        const int W = 61, H = 47;
        var noise = Noise(W * H * 3, 256);
        var rgb = new byte[W * H * 3];
        for (var i = 0; i < rgb.Length; i++) rgb[i] = i < rgb.Length / 2 ? (byte)(i / 3 % W * 4 + i % 3 * 20) : noise[i];
        uint[] want = [.. Enumerable.Range(0, W * H).Select(i => (uint)(rgb[i * 3] << 16 | rgb[i * 3 + 1] << 8 | rgb[i * 3 + 2]))];
        Assert.True(OldPictures.Known("Birds.TIF") && OldPictures.Known("birds.tiff"));
        var p = OldPictures.Read(Tiff(W, H, 2, 8, 3, rgb, packing, little, rowsPerStrip: 40), "birds.tif");
        Assert.Equal((W, H, "TIFF"), (p.Width, p.Height, p.Kind));
        Assert.Equal(want, p.Pixels);
        Assert.Null(p.Palette);

        // the same as differences along each row, and a plane a colour
        Assert.Equal(want, OldPictures.Read(Tiff(W, H, 2, 8, 3, rgb, packing, little, rowsPerStrip: 8, differences: true), "d.tif").Pixels);
        byte[] apart = [.. Enumerable.Range(0, 3).SelectMany(s => Enumerable.Range(0, W * H).Select(i => rgb[i * 3 + s]))];
        Assert.Equal(want, OldPictures.Read(Tiff(W, H, 2, 8, 3, apart, packing, little, rowsPerStrip: 5, planes: true), "p.tif").Pixels);

        // a palette's of 4 bits, 19 × 7 (a row ends in half a byte): its own palette kept, as Paint wants it
        uint[] palette = [.. Enumerable.Range(0, 16).Select(i => (uint)(i * 0x110000 | (15 - i) * 0x001100 | i * 7))];
        var numbers = Noise(19 * 7, 16);
        var nibbles = new byte[10 * 7];
        for (var y = 0; y < 7; y++)
            for (var x = 0; x < 19; x++) nibbles[y * 10 + x / 2] |= (byte)(numbers[y * 19 + x] << (x % 2 == 0 ? 4 : 0));
        var q = OldPictures.Read(Tiff(19, 7, 3, 4, 1, nibbles, packing, little, palette), "flower.tif");
        Assert.Equal(numbers, q.Indices);
        Assert.Equal(palette, q.Palette);
        Assert.NotNull(OldPictures.N68i(q));

        // black and white, a bit a pixel, 11 × 2: a set bit white, and a set bit black
        byte[] bitmap = [0b1010_1010, 0b1110_0000, 0b0000_1111, 0b0000_0000];
        string Row(OldPicture t, int y) => string.Concat(Enumerable.Range(0, 11).Select(x => t.Pixels[y * 11 + x] == 0 ? '#' : '.'));
        var setWhite = OldPictures.Read(Tiff(11, 2, 1, 1, 1, bitmap, packing, little), "b.tif");
        Assert.Equal((".#.#.#.#...", "####....###"), (Row(setWhite, 0), Row(setWhite, 1)));
        var setBlack = OldPictures.Read(Tiff(11, 2, 0, 1, 1, bitmap, packing, little), "w.tif");
        Assert.Equal(("#.#.#.#.###", "....####..."), (Row(setBlack, 0), Row(setBlack, 1)));
    }

    [Fact]
    public void A_TIFF_of_16_bits_is_read_as_the_nearest_of_8_and_one_of_a_kind_not_read_is_told_so()
    {
        // greys of 16 bits, 3 × 1: none, half and all; both byte orders
        foreach (var little in new[] { false, true })
        {
            byte[] deep = little ? [0, 0, 0x00, 0x80, 0xFF, 0xFF] : [0, 0, 0x80, 0x00, 0xFF, 0xFF];
            Assert.Equal([0x000000u, 0x808080u, 0xFFFFFFu], OldPictures.Read(Tiff(3, 1, 1, 16, 1, deep, little: little), "g.tif").Pixels);
        }
        // the printer's four inks, 2 × 1: none of any (white), and all of the black one
        Assert.Equal([0xFFFFFFu, 0x000000u], OldPictures.Read(Tiff(2, 1, 5, 8, 4, [0, 0, 0, 0, 0, 0, 0, 255]), "ink.tif").Pixels);
        // a fax's packing, and a file cut short
        Assert.Throws<InvalidDataException>(() => OldPictures.Read(Tiff(8, 1, 0, 1, 1, [0xAA], packing: 4), "fax.tif"));
        var whole = Tiff(8, 8, 1, 8, 1, new byte[64]);
        Assert.Throws<InvalidDataException>(() => OldPictures.Read(whole[..(whole.Length - 20)], "cut.tif"));
        Assert.Throws<InvalidDataException>(() => OldPictures.Read("MM\0*"u8.ToArray(), "no.tif"));
    }

    // Four JPEGs of one made-up picture of 21 × 13 (red rising across, green down, blue falling both ways), written by
    // the Independent JPEG Group's cjpeg at quality 95: its colours as fine as its light; at half of it across and
    // down with a restart mark after every MCU; the same in passes (progressive); and its red alone as greys
    internal const string JpegWhole =
        "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoKBggLDAsKDAkKCgr/2wBDAQICAgICAgUDAwUKBwYHCgoKCg" +
        "oKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgr/wAARCAANABUDAREAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAABwj/xAAiEAAABAUFAQAAAAAAAAAAAAAABiKi" +
        "AQUHCCUREhQkMjX/xAAYAQEBAAMAAAAAAAAAAAAAAAAIBwIGCf/EACERAAIBAgYDAAAAAAAAAAAAAAAGBSIyBAcUISQxodHh/9oADAMBAAIRAxEAPwCbyja95xzQrWLMfus05OerahRKNr3nHMEIYs" +
        "x+6xVpzzbUJUjte6nzWiKymY/IvE1BPPDuGUo0fLCEMgMWJqkd9/JwET2LHUikUaPFhKGQEJYmuR39iqTmLHUiTI6PFjiabWQEUlGqR1H0TUExY7Rn/9k=";
    private const string JpegHalved =
        "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoKBggLDAsKDAkKCgr/2wBDAQICAgICAgUDAwUKBwYHCgoKCg" +
        "oKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgr/wAARCAANABUDASIAAhEBAxEB/8QAFwAAAwEAAAAAAAAAAAAAAAAAAAcICf/EACIQAAECBQQDAAAAAAAAAAAAAAAG" +
        "ogEFBwgiERIlMhQkNf/EABYBAQEBAAAAAAAAAAAAAAAAAAgABv/EACIRAAAEBQUBAAAAAAAAAAAAAAACBAcBFCEiMQMFI0Fhof/dAAQAAv/aAAwDAQACEQMRAD8Am9I2vdeOaNFI2vdeOYVekaPpjD" +
        "BkBpJGjyYxwZAnEf5dfcb6MQzzzK+OsehJEjte9T5rQNAJHR5MeJptZAAoLH+XTR7jZ9D9215lcjp1jgf/2Q==";
    private const string JpegPasses =
        "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoKBggLDAsKDAkKCgr/2wBDAQICAgICAgUDAwUKBwYHCgoKCg" +
        "oKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgr/wgARCAANABUDASIAAhEBAxEB/8QAFwAAAwEAAAAAAAAAAAAAAAAAAAYHCP/EABYBAQEBAAAAAAAAAAAAAAAAAAcA" +
        "Bf/aAAwDAQACEAMQAAABm7RWGmw5GaACd/8A/8QAGhAAAgMBAQAAAAAAAAAAAAAAAAQDBQYSIv/aAAgBAQABBQJTLimXIMv5Up1hSnWIKdbn/8QAGhEAAgIDAAAAAAAAAAAAAAAAAAYCAwQTIv/aAA" +
        "gBAwEBPwFPc7eTGc7dET//xAAZEQACAwEAAAAAAAAAAAAAAAABAwAGIRP/2gAIAQIBAT8BsV/fumOv7+p0z//EABYQAQEBAAAAAAAAAAAAAAAAADMAIP/aAAgBAQAGPwI448f/xAAaEAACAwEBAAAA" +
        "AAAAAAAAAAAAITGhwUHx/9oACAEBAAE/IYsEWDwxVUKqjh0f/9oADAMBAAIAAwAAABBH7//EABcRAAMBAAAAAAAAAAAAAAAAAAABMUH/2gAIAQMBAT8Q2nhSOH//xAAWEQEBAQAAAAAAAAAAAAAAAA" +
        "AAYeH/2gAIAQIBAT8Q0RQlf//EABgQAAIDAAAAAAAAAAAAAAAAAADhECGx/9oACAEBAAE/EJUtiPE2U+J//9k=";
    private const string JpegGrey =
        "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoKBggLDAsKDAkKCgr/wAALCAANABUBAREA/8QAFgABAQEAAA" +
        "AAAAAAAAAAAAAACQgK/8QAHRAAAQMFAQAAAAAAAAAAAAAAAAhEgQECBzaCsf/aAAgBAQAAPwCK0ktYFASS1gSLCWpW8+VMzqSWsCgJJawJFhLUrefKn//Z";

    [Theory]
    [InlineData(JpegWhole, 5, false)]
    [InlineData(JpegHalved, 9, false)]
    [InlineData(JpegPasses, 9, false)]
    [InlineData(JpegGrey, 2, true)]
    public void A_JPEG_is_read_whole_or_in_passes_its_colours_as_fine_as_its_light_or_coarser_and_greys(string file, int near, bool grey)
    {
        var jpeg = Convert.FromBase64String(file);
        Assert.True(OldPictures.Known("Fish.JPG") && OldPictures.Known("fish.jpeg"));
        var p = OldPictures.Read(jpeg, "fish.jpg");
        Assert.Equal((21, 13, "JPEG"), (p.Width, p.Height, p.Kind));
        for (var y = 0; y < 13; y++)
            for (var x = 0; x < 21; x++)
            {
                var (r, g, b) = grey ? (40 + x * 10, 40 + x * 10, 40 + x * 10) : (40 + x * 10, 30 + y * 16, 200 - x * 4 - y * 5);
                var c = p.Pixels[y * 21 + x];
                Assert.True(Math.Abs((int)(c >> 16 & 255) - r) <= near && Math.Abs((int)(c >> 8 & 255) - g) <= near && Math.Abs((int)(c & 255) - b) <= near,
                    $"({x}, {y}) is {c:X6}, not near {r:X2}{g:X2}{b:X2}");
            }
        Assert.Equal(grey, p.Palette is not null);               // (greys: a palette of them, as Paint wants it)
        Assert.NotEmpty(OldPictures.Png(p));

        // cut short anywhere: what there was of it, or told so; never another error
        for (var length = 4; length < jpeg.Length; length += 7)
            try { OldPictures.Read(jpeg[..length], "cut.jpg"); }
            catch (InvalidDataException) { }
        Assert.Throws<InvalidDataException>(() => OldPictures.Read([0xFF, 0xD8, 0xFF, 0xD9], "no.jpg"));
    }

    // An animation of True Paint's: a whole picture, then for each frame (and once more, back to the first) the
    // words that differ from the picture before, exclusive-ored
    private static byte[] Tpa(int w, int h, int planes, uint[]? palette, ushort[] whole, params (int Down, int Along, ushort[] Words)[][] frames)
    {
        var o = new List<byte>();
        void W16(int v) { o.Add((byte)(v >> 8)); o.Add((byte)v); }
        o.AddRange("TPA\0"u8.ToArray());
        W16(0x100); W16(planes == 16 ? 0 : 1 << planes); W16(w); W16(h); W16(planes); W16(0);
        W16(whole.Length * 2 >> 16); W16(whole.Length * 2 & 0xFFFF);
        o.AddRange(new byte[124 - o.Count]);
        W16(25); W16(frames.Length - 1);
        foreach (var c in palette ?? [])
            foreach (var shift in new[] { 16, 8, 0 }) W16((int)(c >> shift & 255) * 1000 / 255);
        foreach (var v in whole) W16(v);
        foreach (var frame in frames)
        {
            var bytes = frame.Sum(r => 6 + r.Words.Length * 2) + 2;
            W16(bytes >> 16); W16(bytes & 0xFFFF);
            foreach (var (down, along, words) in frame)
            {
                W16(down); W16(along); W16(words.Length - 1);
                foreach (var v in words) W16(v);
            }
            W16(0xFFFF);
        }
        return [.. o];
    }

    [Fact]
    public void An_animation_of_True_Paints_is_read_as_its_first_frame_in_planes_or_a_word_a_pixel()
    {
        // 32 × 3 in two planes: all of colour 0; frame 1 has colour 1 in its first 16 pixels of line 0 and colour 3 in
        // the last 8 of line 2; frame 2 none of that and colour 2 all along line 1; then back to frame 1
        uint[] palette = [0x000000, 0xFF0000, 0x00FF00, 0x0000FF];
        (int, int, ushort[])[] first = [(0, 0, [0xFFFF]), (2, 2, [0x00FF, 0x00FF])];
        (int, int, ushort[])[] second = [(0, 0, [0xFFFF]), (1, 1, [0xFFFF]), (0, 3, [0xFFFF]), (1, 2, [0x00FF, 0x00FF])];
        var file = Tpa(32, 3, 2, palette, new ushort[12], first, second, second);
        Assert.True(OldPictures.Known("Title.TPA"));
        var p = OldPictures.Read(file, "title.tpa");
        Assert.Equal((32, 3, "True Paint animation"), (p.Width, p.Height, p.Kind));
        string Row(OldPicture t, int y) => string.Concat(Enumerable.Range(0, 32).Select(x => (char)('0' + t.Indices![y * 32 + x])));
        Assert.Equal((new string('1', 16) + new string('0', 16), new string('0', 32), new string('0', 24) + new string('3', 8)), (Row(p, 0), Row(p, 1), Row(p, 2)));
        Assert.Equal(palette, p.Palette);
        Assert.Equal(0xFF0000u, p.Pixels[0]);
        Assert.Equal(2, TpaPicture.Frames(file));
        var two = TpaPicture.Read(file, 2);
        Assert.Equal((new string('0', 32), new string('2', 32), new string('0', 32)), (Row(two, 0), Row(two, 1), Row(two, 2)));
        Assert.All(TpaPicture.Read(file, 0).Indices!, i => Assert.Equal(0, i));     // (the whole picture before the frames)

        // a word a pixel, 2 × 1: five bits of red, six of green, five of blue; frame 1 turns the second from blue to white
        var deep = OldPictures.Read(Tpa(2, 1, 16, null, [0xF800, 0x001F], [(0, 1, [0xFFE0])], [(0, 1, [0x0000])]), "deep.tpa");
        Assert.Equal([0xFF0000u, 0xFFFFFFu], deep.Pixels);
        Assert.Null(deep.Palette);

        // cut short in its first frame: the whole picture as far as it goes; a run past the picture: told so
        Assert.Equal(new string('0', 32), Row(OldPictures.Read(file[..190], "cut.tpa"), 0));
        Assert.Throws<InvalidDataException>(() => OldPictures.Read(Tpa(32, 3, 2, palette, new ushort[12], [(3, 0, [1])], []), "bad.tpa"));
        Assert.Throws<InvalidDataException>(() => OldPictures.Read(file[..130], "short.tpa"));
    }

    // All the frames of an animation, under each other; those of a word a pixel get a palette chosen for them; the
    // host gives them as an .n68i of frames (HOST_PICREAD with Arg3's bits 0 and 1), each made smaller if they are
    // more than the buffer holds
    [Fact]
    public void An_animation_of_True_Paints_gives_all_its_frames_those_without_a_palette_in_one_chosen_for_them()
    {
        // (the animation of the test above: frame 1 colour 1 and 3 in lines 0 and 2, frame 2 colour 2 along line 1)
        uint[] palette = [0x000000, 0xFF0000, 0x00FF00, 0x0000FF];
        (int, int, ushort[])[] first = [(0, 0, [0xFFFF]), (2, 2, [0x00FF, 0x00FF])];
        (int, int, ushort[])[] second = [(0, 0, [0xFFFF]), (1, 1, [0xFFFF]), (0, 3, [0xFFFF]), (1, 2, [0x00FF, 0x00FF])];
        var file = Tpa(32, 3, 2, palette, new ushort[12], first, second, second);
        var all = OldPictures.Animation(file, "title.tpa");
        Assert.Equal((32, 3, 2, 32 * 3 * 2), (all.Width, all.Height, all.Frames, all.Indices!.Length));
        string Row(OldPicture t, int y) => string.Concat(Enumerable.Range(0, 32).Select(x => (char)('0' + t.Indices![y * 32 + x])));
        Assert.Equal((new string('1', 16) + new string('0', 16), new string('0', 32), new string('0', 24) + new string('3', 8)), (Row(all, 0), Row(all, 1), Row(all, 2)));
        Assert.Equal((new string('0', 32), new string('2', 32), new string('0', 32)), (Row(all, 3), Row(all, 4), Row(all, 5)));
        Assert.Same(all, OldPictures.Reduced(all));             // (it has a palette: as it is)
        var n68i = OldPictures.N68i(all)!;                      // an .n68i: a frame's height, its frames, all their bytes, a frame's
        int W(byte[] b, int at) => b[at] << 8 | b[at + 1];
        Assert.Equal((32, 3, 2, 192, 96), (W(n68i, 8), W(n68i, 10), W(n68i, 12), W(n68i, 26), W(n68i, 30)));
        Assert.Equal(1, OldPictures.Animation(file[..190], "cut.tpa").Frames);      // (cut short in its first frame: the picture before them)
        // (any other picture: the picture)
        Assert.Equal(1, OldPictures.Animation(Gif(4, 4, [0x000000, 0xFFFFFF], new byte[16]), "t.gif").Frames);

        // a word a pixel, 2 × 1, red and blue: frame 1 turns the second white, frame 2 black (and back): four pixels
        // of three colours, each its own in the palette chosen
        var deepFile = Tpa(2, 1, 16, null, [0xF800, 0x001F], [(0, 1, [0xFFE0])], [(0, 1, [0xFFFF])], [(0, 1, [0xFFFF])]);
        var deep = OldPictures.Animation(deepFile, "deep.tpa");
        Assert.Equal(2, deep.Frames);
        Assert.Equal([0xFF0000u, 0xFFFFFFu, 0xFF0000u, 0x000000u], deep.Pixels);
        var chosen = OldPictures.Reduced(deep);
        Assert.Equal((3, 2), (chosen.Palette!.Length, chosen.Frames));
        Assert.Equal(deep.Pixels, chosen.Pixels);
        Assert.Equal(deep.Pixels, chosen.Indices!.Select(i => chosen.Palette[i]));

        // more colours than the palette may have: 256 greys across, in 16: every pixel one of them, none far from its own
        var ramp = new OldPicture(256, 4, [.. Enumerable.Range(0, 1024).Select(i => (uint)(i % 256) * 0x010101)], "JPEG");
        var few = OldPictures.Reduced(ramp, 16);
        Assert.Equal(16, few.Palette!.Length);
        Assert.All(Enumerable.Range(0, 1024), i => Assert.InRange(Math.Abs((int)(few.Pixels[i] & 255) - i % 256), 0, 12));
        Assert.Equal(few.Pixels, few.Indices!.Select(i => few.Palette[i]));
        // (one of a palette, all its 256 colours in use: fewer chosen; with one not in use, as it is)
        uint[] greys = [.. Enumerable.Range(0, 256).Select(i => (uint)i * 0x010101)];
        var full = new OldPicture(16, 16, greys, "GIF") { Palette = greys, Indices = [.. Enumerable.Range(0, 256).Select(i => (byte)i)] };
        var fewer = OldPictures.Reduced(full);
        Assert.InRange(fewer.Palette!.Length, 16, 255);
        Assert.All(Enumerable.Range(0, 256), i => Assert.InRange(Math.Abs((int)(fewer.Pixels[i] & 255) - i), 0, 8));
        var spare = full with { Indices = [.. Enumerable.Range(0, 256).Select(i => (byte)(i == 255 ? 0 : i))] };
        Assert.Same(spare, OldPictures.Reduced(spare));

        // through the host: bits 0 and 1 of Arg3, all the frames in an .n68i of a palette chosen; bit 0 alone, or
        // neither, the first frame
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-pic-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "deep.tpa"), deepFile);
            File.WriteAllBytes(Path.Combine(dir, "title.tpa"), file);
            // 64 × 48, a word a pixel, three frames: the noise of the first, then a line turned in each
            var noise = Noise(64 * 48, 200);
            ushort[] picture = [.. noise.Select(v => (ushort)(v << 8 | v))];
            File.WriteAllBytes(Path.Combine(dir, "noise.tpa"), Tpa(64, 48, 16, null, picture,
                [(0, 0, [0xFFFF])], [(1, 0, [0xFFFF])], [(2, 0, [0xFFFF])], [(0, 0, [0xFFFF])]));
            var ram = new byte[1 << 20];
            using var h = new HostInterface(ram);
            h.Mount(dir);
            int Ask(string name, uint flags, uint size = 0x80000)
            {
                Encoding.ASCII.GetBytes(name + "\0").CopyTo(ram, 0x100);
                Array.Clear(ram, 0x1000, 64);
                h.Write(HostInterface.Arg0, 0x100, 4);
                h.Write(HostInterface.Arg1, 0x1000, 4);
                h.Write(HostInterface.Arg2, size, 4);
                h.Write(HostInterface.Arg3, flags, 4);
                h.Write(HostInterface.Command, HostInterface.CmdPicRead, 4);
                return (int)h.Read(HostInterface.Result, 4);
            }
            int Word(int at) => ram[at] << 8 | ram[at + 1];
            Assert.True(Ask("deep.tpa", 3 | 640 << 4 | 512 << 18) > 0);
            // (its frames 2, its colours 3 and the see-through one, its pixels: colour + 1)
            Assert.Equal(("N68I", 2, 1, 2, 4), (Encoding.ASCII.GetString(ram, 0x1000, 4), Word(0x1008), Word(0x100A), Word(0x100C), Word(0x1012)));
            var data = 0x1000 + (Word(0x1014) << 16 | Word(0x1016));
            uint Colour(int pixel) => (uint)(Word(0x1020 + ram[data + pixel] * 4) << 16 | Word(0x1022 + ram[data + pixel] * 4)) & 0xFFFFFF;
            Assert.Equal([0xFF0000u, 0xFFFFFFu, 0xFF0000u, 0x000000u], Enumerable.Range(0, 4).Select(Colour));
            Assert.True(Ask("deep.tpa", 0) > 0);                // (a PNG: its first frame)
            Assert.Equal((0x89, 2, 1), (ram[0x1000], Word(0x1000 + 18), Word(0x1000 + 22)));
            Assert.True(Ask("title.tpa", 1) > 0);               // (bit 0 alone: its first frame)
            Assert.Equal(("N68I", 3, 1), (Encoding.ASCII.GetString(ram, 0x1000, 4), Word(0x100A), Word(0x100C)));
            Assert.True(Ask("title.tpa", 3) > 0);
            Assert.Equal(("N68I", 3, 2), (Encoding.ASCII.GetString(ram, 0x1000, 4), Word(0x100A), Word(0x100C)));
            // more than the buffer holds (three frames of 64 × 48 are 9,216 bytes): each frame four fifths, 51 × 38
            var length = Ask("noise.tpa", 3 | 640 << 4 | 512 << 18, 7000);
            Assert.InRange(length, 3 * 51 * 38, 7000);
            Assert.Equal(("N68I", 51, 38, 3), (Encoding.ASCII.GetString(ram, 0x1000, 4), Word(0x1008), Word(0x100A), Word(0x100C)));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_picture_larger_than_asked_for_is_made_smaller_its_shape_and_its_palette_kept()
    {
        // 200 × 100 of four colours in quarters, to fit 64 × 64: 64 × 32, each quarter its colour still
        uint[] palette = [0xFF0000, 0x00FF00, 0x0000FF, 0xFFFF00];
        byte[] quarters = [.. Enumerable.Range(0, 200 * 100).Select(i => (byte)((i % 200 >= 100 ? 1 : 0) + (i / 200 >= 50 ? 2 : 0)))];
        var p = new OldPicture(200, 100, [.. quarters.Select(i => palette[i])], "GIF") { Palette = palette, Indices = quarters };
        var small = OldPictures.Fit(p, 64, 64);
        Assert.Equal((64, 32), (small.Width, small.Height));
        Assert.Equal(palette, small.Palette);
        Assert.Equal((0, 1, 2, 3), (small.Indices![8 * 64 + 16], small.Indices[8 * 64 + 48], small.Indices[24 * 64 + 16], small.Indices[24 * 64 + 48]));
        Assert.Same(p, OldPictures.Fit(p, 200, 100));            // (no larger than asked: as it is)
        Assert.Same(p, OldPictures.Fit(p, 0, 0));

        // without a palette: each pixel the mean of those it covers (black and white columns, to half: grey)
        var lines = new OldPicture(4, 4, [.. Enumerable.Range(0, 16).Select(i => i % 2 == 0 ? 0xFF000000u : 0xFFFFFFFFu)], "JPEG");
        Assert.All(OldPictures.Fit(lines, 2, 2).Pixels, c => Assert.Equal(0xFF808080u, c));

        // through the host (HOST_PICREAD): Arg3 = 1 (an .n68i of its own palette) + the most across << 4 and down << 18
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-pic-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "wide.gif"), Gif(200, 100, palette, quarters));
            var ram = new byte[1 << 20];
            using var h = new HostInterface(ram);
            h.Mount(dir);
            int Ask(string name, uint flags, uint size = 0x80000)
            {
                Encoding.ASCII.GetBytes(name + "\0").CopyTo(ram, 0x100);
                Array.Clear(ram, 0x1000, 64);
                h.Write(HostInterface.Arg0, 0x100, 4);
                h.Write(HostInterface.Arg1, 0x1000, 4);
                h.Write(HostInterface.Arg2, size, 4);
                h.Write(HostInterface.Arg3, flags, 4);
                h.Write(HostInterface.Command, HostInterface.CmdPicRead, 4);
                return (int)h.Read(HostInterface.Result, 4);
            }
            int Word(int at) => ram[at] << 8 | ram[at + 1];
            Assert.True(Ask("wide.gif", 0) > 0);                // a PNG, as large as it is
            Assert.Equal((0x89, (int)'P', 200, 100), (ram[0x1000], ram[0x1001], Word(0x1000 + 18), Word(0x1000 + 22)));
            Assert.True(Ask("wide.gif", 64 << 4 | 64 << 18) > 0);   // a PNG, made smaller
            Assert.Equal((64, 32), (Word(0x1000 + 18), Word(0x1000 + 22)));
            Assert.True(Ask("wide.gif", 1 | 640 << 4 | 512 << 18) > 0);     // an .n68i: it fits, as it is
            Assert.Equal(("N68I", 200, 100), (Encoding.ASCII.GetString(ram, 0x1000, 4), Word(0x1008), Word(0x100A)));
            Assert.True(Ask("wide.gif", 1 | 100 << 4 | 512 << 18) > 0);     // an .n68i, made smaller: its palette still (and colour 0)
            Assert.Equal(("N68I", 100, 50, 5), (Encoding.ASCII.GetString(ram, 0x1000, 4), Word(0x1008), Word(0x100A), Word(0x1012)));
            // more than the buffer holds, and it may be made smaller: smaller yet, until it is not
            File.WriteAllBytes(Path.Combine(dir, "noise.gif"), Gif(300, 300, [.. Enumerable.Range(0, 16).Select(i => (uint)i * 0x111111)], Noise(300 * 300, 16)));
            var length = Ask("noise.gif", 1 | 300 << 4 | 300 << 18, 0x8000);
            Assert.InRange(length, 1, 0x8000);
            Assert.InRange(Word(0x1008), 33, 299);
            Assert.Equal(Word(0x1008), Word(0x100A));
            // not one of the pictures: told so, and the app reads the file itself
            Assert.Equal(HostInterface.ErrNotPicture, Ask("wide.png", 0));
        }
        finally { Directory.Delete(dir, true); }
    }

    // A GIF of 1024 × 768 in four colours, a quarter each, given to Paint (whose sheet is 640 × 512 at most): opened
    // as 640 × 480 in its own palette, and Paint says that it was made smaller
    [Fact]
    public void Paint_opens_a_GIF_larger_than_its_sheet_made_smaller_to_fit_and_says_so()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        byte[] quarters = [.. Enumerable.Range(0, 1024 * 768).Select(i => (byte)((i % 1024 >= 512 ? 1 : 0) + (i / 1024 >= 384 ? 2 : 0)))];
        File.WriteAllBytes(Path.Combine(dir, "t.gif"), Gif(1024, 768, [0xFF0000, 0x00FF00, 0x0000FF, 0xFFFF00], quarters));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, at) => { if (app == 0) app = at; };
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/paint.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            m.Input.MouseMove(250, 53); Frames(20);             // the drive's window in front, t.gif dragged to Paint
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
            m.Input.MouseMove(226, 93); Frames(20);
            m.Input.MouseButton(0, true); Frames(3);
            for (var i = 1; i <= 10; i++) { m.Input.MouseMove(226 + i * 32, 93 + i * 9); Frames(2); }
            Frames(10);
            m.Input.MouseButton(0, false); Frames(120);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "paint.s"), options).Symbols;
            Assert.Equal((640, 480), ((int)m.Bus.Read16(app + (uint)sym["pw"]), (int)m.Bus.Read16(app + (uint)sym["ph"])));
            Assert.Equal(app + (uint)sym["txt_smaller"], m.Bus.Read32(app + (uint)sym["msg"]));
            var pic = m.Bus.Read32(app + (uint)sym["pic"]);     // its quarters: four colours still, each its own
            var corners = new[] { (100, 100), (500, 100), (100, 400), (500, 400) }.Select(c => m.Bus.Read8(pic + (uint)(c.Item2 * 640 + c.Item1))).ToArray();
            Assert.Equal(4, corners.Distinct().Count());
            var pal = app + (uint)sym["pal"];
            Assert.Equal([0xFF0000u, 0x00FF00u, 0x0000FFu, 0xFFFF00u], corners.Select(c => m.Bus.Read32(pal + (uint)c * 4) & 0xFFFFFF));
        }
        finally { Directory.Delete(dir, true); }
    }

    // An animation of True Paint's of eight frames of 320 × 200 (more than one picture's room: 512,000 bytes), each
    // frame one line more of colour 1, given to Paint: its frames, all of them, stepped through with 2; saved, an
    // .n68i of eight frames
    [Fact]
    public void Paint_opens_an_animation_of_True_Paints_with_all_its_frames_and_saves_them()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        // (four planes: 80 words a line; frame k turns line k's first word of plane 0; the last chunk back to frame 1)
        var chunks = Enumerable.Range(1, 8).Select(k => new (int, int, ushort[])[] { (k, 0, [(ushort)0xFFFF]) })
            .Append([.. Enumerable.Range(2, 7).Select(k => (k == 2 ? 2 : 1, 0, new ushort[] { 0xFFFF }))]).ToArray();
        uint[] palette = [.. Enumerable.Range(0, 16).Select(i => (uint)(i * 0x111111))];
        palette[0] = 0x2040C0; palette[1] = 0xFFE000;
        File.WriteAllBytes(Path.Combine(dir, "t.tpa"), Tpa(320, 200, 4, palette, new ushort[80 * 200], chunks));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, at) => { if (app == 0) app = at; };
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/paint.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            m.Input.KeyDown(0xE3); Frames(1);                   // Cmd+O, its name, Return
            m.Input.KeyDown(0x12); Frames(2);
            m.Input.KeyUp(0x12); m.Input.KeyUp(0xE3); Frames(20);
            m.Input.Text("t.tpa"); Frames(6);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(90);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "paint.s"), options).Symbols;
            int Word(string name) => m.Bus.Read16(app + (uint)sym[name]);
            uint Colour(int x, int y)
            {
                var pixel = m.Bus.Read8(m.Bus.Read32(app + (uint)sym["pic"]) + (uint)(y * 320 + x));
                return m.Bus.Read32(app + (uint)sym["pal"] + (uint)pixel * 4) & 0xFFFFFF;
            }
            Assert.Equal((320, 200, 8, 0), (Word("pw"), Word("ph"), Word("frames"), Word("frame")));
            Assert.Equal(0u, m.Bus.Read32(app + (uint)sym["msg"]));                 // (nothing made smaller)
            Assert.Equal((0xFFE000u, 0x2040C0u, 0x2040C0u), (Colour(0, 1), Colour(16, 1), Colour(0, 2)));
            for (var k = 2; k <= 8; k++)
            {
                m.Input.Text("2"); Frames(12);
                Assert.Equal(k - 1, Word("frame"));
                Assert.Equal((0xFFE000u, 0xFFE000u, 0x2040C0u), (Colour(0, 1), Colour(15, k), Colour(0, k + 1)));
            }
            m.Input.Text("2"); Frames(12);                      // (after the last, the first)
            Assert.Equal((0, 0x2040C0u), (Word("frame"), Colour(0, 2)));
            m.Input.KeyDown(0xE3); Frames(1);                   // Cmd+S: beside its file, an .n68i of its frames
            m.Input.KeyDown(0x16); Frames(2);
            m.Input.KeyUp(0x16); m.Input.KeyUp(0xE3); Frames(30);
            var saved = File.ReadAllBytes(Path.Combine(dir, "t.n68i"));
            int W(int at) => saved[at] << 8 | saved[at + 1];
            Assert.Equal((320, 200, 8), (W(8), W(10), W(12)));
            Assert.Equal(512_000, W(24) << 16 | W(26));
            Assert.True(saved.Length > 512_000);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("t.img")]
    [InlineData("t.crg")]
    [InlineData("t.gif")]
    [InlineData("t.tif")]
    [InlineData("t.tpa")]
    public void NovaOS_shows_a_GEM_picture_a_raster_picture_of_Calamus_a_GIF_a_TIFF_and_True_Paints_by_a_double_click(string name)
    {
        // 64 x 40, all black: GEM's a line given 40 times, Calamus's 320 bytes in runs of 128, 128 and 64; a GIF of
        // two colours, a TIFF of a bit a pixel (a set bit white), an animation of one plane whose colour 0 is black
        byte[] file = name[^3..] switch
        {
            "img" => [0, 1, 0, 8, 0, 1, 0, 1, 0, 85, 0, 85, 0, 64, 0, 40, 0, 0, 0xFF, 40, 0x88],
            "gif" => Gif(64, 40, [0x000000, 0xFFFFFF], new byte[64 * 40]),
            "tif" => Tiff(64, 40, 1, 1, 1, new byte[8 * 40], packing: 5),
            "tpa" => Tpa(64, 40, 1, [0x000000, 0xFFFFFF], new ushort[4 * 40], [], []),
            _ => [.. "CALAMUSCRG"u8, 0x03, 0xE8, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 64, 0, 0, 0, 40, 0, 0, 0, 8, 1, 0, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 6,
                0xFF, 0xFF, 0xFF, 0xFF, 0xBF, 0xFF],
        };
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.WriteAllBytes(Path.Combine(dir, name), file);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            for (var i = 0; i < 90; i++) m.RunFrame();
            NovaOSTests.OpenSecondOf(m);
            for (var i = 0; i < 30; i++) m.RunFrame();
            var (top, left) = NovaOSTests.FrontOrigin(m);
            Assert.Equal(0x000000u, m.Screen[(top + 50) * m.Video.ScreenWidth + left + 100] & 0xFFFFFF);
        }
        finally { Directory.Delete(dir, true); }
    }
}
