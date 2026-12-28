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

    [Theory]
    [InlineData("t.img")]
    [InlineData("t.crg")]
    public void NovaOS_shows_a_GEM_picture_and_a_raster_picture_of_Calamus_by_a_double_click(string name)
    {
        // 64 x 40, all black: GEM's a line given 40 times, Calamus's 320 bytes in runs of 128, 128 and 64
        byte[] file = name.EndsWith("img")
            ? [0, 1, 0, 8, 0, 1, 0, 1, 0, 85, 0, 85, 0, 64, 0, 40, 0, 0, 0xFF, 40, 0x88]
            : [.. "CALAMUSCRG"u8, 0x03, 0xE8, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 64, 0, 0, 0, 40, 0, 0, 0, 8, 1, 0, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 6,
                0xFF, 0xFF, 0xFF, 0xFF, 0xBF, 0xFF];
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
