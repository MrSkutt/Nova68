using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A Calamus font (.cfn: outlines) made a bitmap font (CalamusFont, HOST_FONTREAD): read as its file is
/// laid out, each letter's outline filled at the rows asked for. The font is made here, of rectangles and a
/// circle, so that every pixel can be said.</summary>
public class CalamusFontTests
{
    private const int Hair = 0x7C;                              // | here: a stroke far thinner than a pixel

    /// <summary>A contour's commands: a rectangle, clockwise on the screen (or the other way: a hole).</summary>
    private static int[] Box(int left, int top, int right, int bottom, bool hole = false) => hole
        ? [0, left, top, 1, left, bottom, 1, right, bottom, 1, right, top, 1, left, top]
        : [0, left, top, 1, right, top, 1, right, bottom, 1, left, bottom, 1, left, top];

    /// <summary>A circle of four Bézier curves.</summary>
    private static int[] Circle(int x, int y, int r)
    {
        var k = (int)Math.Round(r * 0.5523);
        return
        [
            0, x, y - r,
            2, x + k, y - r, x + r, y - k, x + r, y,
            2, x + r, y + k, x + k, y + r, x, y + r,
            2, x - k, y + r, x - r, y + k, x - r, y,
            2, x - r, y - k, x - k, y - r, x, y - r,
        ];
    }

    /// <summary>A Calamus font's file of these letters (by the Atari ST's codes), each its contours' commands.</summary>
    internal static byte[] Cfn(string name, Dictionary<int, int[][]> letters)
    {
        var file = new List<byte>();
        void W(int v) { file.Add((byte)(v >> 8)); file.Add((byte)v); }
        void L(uint v) { W((int)(v >> 16)); W((int)v); }
        file.AddRange("CALAMUSCFN"u8.ToArray());
        foreach (var v in new[] { 1001, 0, 1, 0, 0, 0, 224, 32, 23, 1, name.Length }) W(v);
        file.AddRange(System.Text.Encoding.Latin1.GetBytes(name));
        while (file.Count < 0x8E) file.Add(0);
        W(2); W(160); W(16);                                    // its name's picture
        file.AddRange(new byte[320]);
        W(3);                                                   // its lines' heights
        file.AddRange(new byte[218]);
        W(4); W(224);                                           // how near its letters are set
        file.AddRange(new byte[224 * 16]);
        var outlines = new List<byte>();
        var offsets = new uint[224];
        var edges = new (byte Left, byte Right)[224];
        Array.Fill(offsets, 0xFFFFFFFE);
        edges[0] = (110, 146);                                  // (the space: 36 × 64 units)
        foreach (var (code, contours) in letters)
        {
            offsets[code - 32] = (uint)outlines.Count;
            int left = int.MaxValue, right = 0;
            foreach (var c in contours)
                for (var i = 0; i < c.Length;)
                {
                    var points = c[i] == 2 ? 3 : 1;
                    outlines.Add(0); outlines.Add((byte)c[i++]);
                    for (var p = 0; p < points; p++, i += 2)
                    {
                        outlines.Add((byte)(c[i] >> 8)); outlines.Add((byte)c[i]);
                        outlines.Add((byte)(c[i + 1] >> 8)); outlines.Add((byte)c[i + 1]);
                        (left, right) = (Math.Min(left, c[i]), Math.Max(right, c[i]));
                    }
                }
            outlines.Add(0); outlines.Add(15);
            edges[code - 32] = ((byte)(left / 64), (byte)Math.Min(255, right / 64));
        }
        W(5); L(0); W(224);
        foreach (var o in offsets) L(o);
        W(6); L((uint)outlines.Count);
        file.AddRange(outlines);
        W(7); W(224);
        foreach (var (l, r) in edges) { file.Add(l); file.Add(r); }
        W(0xFFFF);
        return [.. file];
    }

    /// <summary>A font whose 12000 units from its highest to its lowest make 12 rows of a pixel each 1000: the
    /// capitals from 4000, the small letters from 8000, on the line at 12000.</summary>
    internal static byte[] Demo() => Cfn("DEMO 50", new()
    {
        // H: two stems and the bar across them both, lying over them
        ['H'] = [Box(2000, 4000, 3000, 12000), Box(7000, 4000, 8000, 12000), Box(2000, 7000, 8000, 8000)],
        ['x'] = [Box(2000, 8000, 6000, 12000)],
        ['o'] = [Box(2000, 8000, 7000, 12000), Box(3000, 9000, 6000, 11000, hole: true)],
        ['p'] = [Box(2000, 8000, 3000, 14000), Box(3000, 8000, 6000, 12000)],
        ['O'] = [Circle(8000, 8000, 4000)],
        ['W'] = [Box(0, 4000, 16000, 12000)],
        [Hair] = [Box(4000, 4000, 4100, 12000)],
        [0x8F] = [Box(2000, 4000, 6000, 12000), Box(3000, 2000, 5000, 3000)],      // Å, the Atari ST's 143
        [0xC0] = [Box(0, 0, 16384, 16384)],                                         // ĳ: none of Latin-1's
    });

    private static ushort[] Rows(BitmapFont font, int code) => font.At(code)!.Rows;

    [Fact]
    public void A_Calamus_font_s_outlines_are_filled_as_a_bitmap_font_of_the_rows_asked_for()
    {
        var file = Demo();
        Assert.True(CalamusFont.IsCfn(file));
        Assert.False(CalamusFont.IsCfn(BitmapFont.NovaOS().Write()));
        var (font, name, narrowed) = CalamusFont.ToBitmap(file, 12);
        Assert.Equal("DEMO 50", name);
        Assert.Equal((12, 32, 224, 0, 1, 0), (font.Height, font.First, font.Letters.Count, font.FixedWidth, font.Spacing, narrowed));

        // H: as wide as its ink, its bar lying over its stems (ink, not a hole)
        Assert.Equal(6, font.At('H')!.Width);
        Assert.Equal(new ushort[] { 0, 0, 0x8400, 0x8400, 0x8400, 0xFC00, 0x8400, 0x8400, 0x8400, 0x8400, 0, 0 }, Rows(font, 'H'));
        // x from the small letters' top to the line; o with its hole (it goes round the other way)
        Assert.Equal(new ushort[] { 0, 0, 0, 0, 0, 0, 0xF000, 0xF000, 0xF000, 0xF000, 0, 0 }, Rows(font, 'x'));
        Assert.Equal(new ushort[] { 0, 0, 0, 0, 0, 0, 0xF800, 0x8800, 0x8800, 0xF800, 0, 0 }, Rows(font, 'o'));
        // p under the line, to the last row; Å (by Latin-1's code) from the first
        Assert.Equal(new ushort[] { 0, 0, 0, 0, 0, 0, 0xF000, 0xF000, 0xF000, 0xF000, 0x8000, 0x8000 }, Rows(font, 'p'));
        Assert.Equal(new ushort[] { 0x6000, 0, 0xF000, 0xF000, 0xF000, 0xF000, 0xF000, 0xF000, 0xF000, 0xF000, 0, 0 }, Rows(font, 0xC5));
        // a circle of curves: round, the same from each side
        Assert.Equal(new ushort[] { 0, 0, 0x3C00, 0x7E00, 0xFF00, 0xFF00, 0xFF00, 0xFF00, 0x7E00, 0x3C00, 0, 0 }, Rows(font, 'O'));
        // a stroke a tenth of a pixel wide is a pixel wide: none is lost
        Assert.Equal(1, font.At(Hair)!.Width);
        Assert.Equal(new ushort[] { 0, 0, 0x8000, 0x8000, 0x8000, 0x8000, 0x8000, 0x8000, 0x8000, 0x8000, 0, 0 }, Rows(font, Hair));
        // 16 pixels fit; the space as wide as the font says; letters it has none of are not in it
        Assert.Equal(16, font.At('W')!.Width);
        Assert.Equal(2, font.Letters[0].Width);
        Assert.Null(font.At('Q'));
        Assert.Null(font.At(0xC0));
        Assert.Equal(9, font.Letters.Count(l => l.Width > 0));  // (the eight, and the space)

        // As a file it is an .n68f, two bytes a row (W is 16 wide)
        var read = BitmapFont.Read(font.Write());
        Assert.Equal((12, 2), (read.Height, read.RowBytes));
        Assert.Equal(Rows(font, 'H'), Rows(read, 'H'));
    }

    [Fact]
    public void Its_letters_stand_on_one_row_at_any_height_and_one_too_wide_for_16_pixels_is_narrowed()
    {
        var file = Demo();
        for (var height = CalamusFont.MinHeight; height <= CalamusFont.MaxHeight; height++)
        {
            var (font, _, narrowed) = CalamusFont.ToBitmap(file, height);
            Assert.Equal(height, font.Height);
            int Top(int code) => Array.FindIndex(Rows(font, code), r => r != 0);
            int Foot(int code) => Array.FindLastIndex(Rows(font, code), r => r != 0);
            // the line the letters stand on, and the small and the capital letters' tops, each on a row's edge:
            // every row of a letter between them is all ink or none
            Assert.Equal(Foot('H'), Foot('x'));
            Assert.Equal(Foot('H'), Foot('o'));
            Assert.Equal(Foot('H'), Foot(Hair));
            Assert.Equal(Top('x'), Top('o'));
            Assert.Equal(Top('H'), Top(Hair));
            Assert.True(Top('H') < Top('x') && Top('x') < Foot('x'));
            Assert.Equal(0, Top(0xC5));                         // from the first row (Å's ring) …
            Assert.Equal(height - 1, Foot('p'));                // … to the last (p's foot)
            var x = font.At('x')!;
            Assert.All(Rows(font, 'x'), r => Assert.True(r == 0 || r == (ushort)(0xFFFF << 16 - x.Width)));
            // W, 16000 units wide: as wide as the pixels its ink covers half of or more, and narrowed to 16
            // pixels where the rows make it wider (as is O, 8000 wide, past 24 rows)
            Assert.Equal((height > 12 ? 1 : 0) + (height > 24 ? 1 : 0), narrowed);
            Assert.Equal(Math.Min(16, (int)Math.Round(16000 * height / 12000.0)), font.At('W')!.Width);
            Assert.Equal(height > 20 ? 2 : 1, font.Spacing);
        }
        // (rows out of range are the nearest there are)
        Assert.Equal(6, CalamusFont.ToBitmap(file, 1).Font.Height);
        Assert.Equal(32, CalamusFont.ToBitmap(file, 99).Font.Height);
    }

    private static int Be(byte[] b, int o) => (b[o] << 8) | b[o + 1];

    [Fact]
    public void Its_outlines_are_kept_as_an_outline_font_drawn_at_any_size_and_its_bold_goes_by_its_name()
    {
        var (font, name) = CalamusFont.ToOutline(Demo());
        Assert.Equal("DEMO 50", name);
        Assert.Equal("N68O", System.Text.Encoding.ASCII.GetString(font, 0, 4));
        Assert.Equal((1, 1000), (Be(font, 4), Be(font, 6)));               // version 1, 1000 units an em: the font's square
        int ascent = Be(font, 8), descent = Be(font, 10), n = Be(font, 14);
        Assert.Equal(1000, ascent + descent);                               // the square: down to H's foot, and under it
        Assert.Equal(732, ascent);                                          // (H stands at 12000 of 16384)
        var codes = Enumerable.Range(0, n).Select(i => Be(font, 16 + 8 * i)).ToArray();
        Assert.Equal(codes.Order(), codes);                                 // in the order of their code points
        Assert.Contains((int)'H', codes); Assert.Contains((int)'x', codes); Assert.Contains(0xC5, codes);   // Å, from the Atari ST's 143
        Assert.Contains(32, codes);
        int At(int code) => 16 + 8 * Array.IndexOf(codes, code);
        // H: 6000 units of ink and the room letters stand apart by, of the square's 16384
        Assert.Equal((int)Math.Round((6000 + CalamusFont.Apart) * 1000 / 16384.0), Be(font, At('H') + 2));
        var o = (Be(font, At('H') + 4) << 16) | Be(font, At('H') + 6);      // its outline: a box, then its contours
        short S(int at) => (short)Be(font, at);
        Assert.Equal(S(o) + (S(o + 4) - S(o)), S(o + 4));
        Assert.True(S(o) >= 0 && S(o + 2) == 0 && S(o + 6) > 400, $"{S(o)} {S(o + 2)} {S(o + 4)} {S(o + 6)}");   // on the baseline, its top up the em
        Assert.Equal(1, Be(font, o + 8));                                   // a contour begins
        Assert.Equal("TIME_100", CalamusFont.BoldName("TIME__50"));
        Assert.Equal("TIME100I", CalamusFont.BoldName("TIME_50I"));
        Assert.Equal("SWIS_100", CalamusFont.BoldName("SWIS__25"));
        Assert.Null(CalamusFont.BoldName("TIME_100"));
        Assert.Null(CalamusFont.BoldName("DESKTOP"));
    }

    [Fact]
    public void What_is_no_Calamus_font_or_a_damaged_one_is_refused()
    {
        var file = Demo();
        Assert.Throws<InvalidDataException>(() => CalamusFont.Read(new byte[4000]));
        Assert.Throws<InvalidDataException>(() => CalamusFont.Read(file[..0x400]));     // (cut before its tables)
        var none = Cfn("EMPTY", []);                            // no letters at all
        Assert.Empty(CalamusFont.Read(none).Outlines);
        Assert.Throws<InvalidDataException>(() => CalamusFont.ToBitmap(none, 12));
        // cut in its outlines: the letters whole before it are read, none past the file's end
        var cut = file[..(file.Length - 500)];
        Assert.InRange(CalamusFont.Read(cut).Outlines.Count, 1, 9);
        // outlines' offsets past their end are no letters
        var wild = (byte[])file.Clone();
        var table = file.AsSpan().IndexOf(new byte[] { 0, 5, 0, 0, 0, 0, 0, 224 }) + 8;
        BinaryPrimitives.WriteUInt32BigEndian(wild.AsSpan(table + ('H' - 32) * 4), 0x00FFFFF0);
        Assert.False(CalamusFont.Read(wild).Outlines.ContainsKey('H'));
    }
}
