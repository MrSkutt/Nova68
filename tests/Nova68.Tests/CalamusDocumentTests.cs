using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A Calamus document made here, after the format as CalamusDocument reads it: numbered blocks, a tree of
/// pages, frames, a group and a master page, a text with its ruler and styles, a rectangle, lines and a vector
/// picture.</summary>
internal sealed class Cdk
{
    private readonly List<(int Id, byte[] Bytes)> _blocks = [];
    private int _next = 11;

    public static byte[] L(long v) => [(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v];
    public static byte[] W(int v) => [(byte)(v >> 8), (byte)v];
    public static byte[] Ref(int id) => L(0x80000000L | (uint)id);

    public int Reserve() => _next++;
    public void Put(int id, params byte[][] parts) => _blocks.Add((id, parts.SelectMany(p => p).ToArray()));
    public int Add(params byte[][] parts) { var id = Reserve(); Put(id, parts); return id; }

    /// <summary>A place: x, y, width and height in 1/720 inch.</summary>
    public int Place(int x, int y, int w, int h) => Add([10, 0, 0, 0x80], L(0), L(x), L(y), L(w), L(h), new byte[76]);

    /// <summary>A node (1 a frame, 2 a page, 3 a group, 4 a master page) at a place, holding those.</summary>
    public int Node(int kind, int place, params int[] holds) =>
        Add([9, (byte)kind, 0, 0], L(0), L(0), L(0xFFFFFFFF), Ref(place), L(holds.Length), holds.SelectMany(Ref).ToArray());

    public int Frame(int x, int y, int w, int h, int what) => Node(1, Place(x, y, w, h), what);

    /// <summary>A text frame's block and its text: the stream as it is given (rulers, styles and letters).</summary>
    public int Text(params byte[][] stream) => Turned(0, stream);

    /// <summary>… turned by so many tenths of a degree, anticlockwise.</summary>
    public int Turned(int angle, params byte[][] stream)
    {
        var text = Add([20, 0, 0, 0], L(0), L(0x80000000), L(1), stream.SelectMany(p => p).ToArray());
        return Add([11, 1, 0, 0], L(0), Ref(0), W(angle), new byte[20], Ref(text), Ref(0), new byte[34]);
    }

    /// <summary>A ruler: how its lines are set (0 to the left, 1 centred, 2 to the right, 3 justified), its tab stops in
    /// the order they were made (with $8000: a decimal point stands at it).</summary>
    public static byte[] Ruler(int set, params int[] stops) =>
        [12, .. W(21 + 2 * stops.Length), (byte)set, 0, 0, 0x14, .. new byte[12], .. W(stops.Length), .. stops.SelectMany(W)];
    /// <summary>A style: its size, its font, and how its letters are (1 underlined, 2 hollow, 4 shadowed, 8 raised, 16 lowered).</summary>
    public static byte[] Style(int tenths, int font, int look = 0) => [8, 1, .. W(tenths), (byte)look, (byte)font];

    public int Box(int width, int line, int fill) =>
        Add([16, 0, 0, 0], L(0), Ref(0), L(width), W(1), W(line), W(1), W(fill), W(1), W(0x1064), L(0), L(0x8E), L(0x8E), W(4), W(0));

    public int Line(int width) =>
        Add([15, 0, 0, 0], L(0), Ref(0), L(width), W(1), W(0x1064), W(1), W(0x1064), L(0), L(0x8E), L(0x8E), W(4), W(15));

    /// <summary>A vector picture of one path: its box, how it is drawn (the word after its line: $0100 its line
    /// alone), its points.</summary>
    public int Picture(int size, (int X, int Y, int W, int H) box, int mode, params (int X, int Y)[] points) =>
        Add([17, 0, 0, 0], L(0), Ref(0), L(size), L(size), Path(box, mode, points), W(0x30));

    private static byte[] Path((int X, int Y, int W, int H) box, int mode, (int X, int Y)[] points)
    {
        var rec = new List<byte>();
        foreach (var v in new[] { box.X, box.Y, box.W, box.H, 1, 0x1064, 1, 0x1064, mode, 0x1F }) rec.AddRange(W(v));
        rec.AddRange(W(0)); rec.AddRange(W(points[0].X)); rec.AddRange(W(points[0].Y));
        foreach (var p in points.Skip(1).Append(points[0])) { rec.AddRange(W(1)); rec.AddRange(W(p.X)); rec.AddRange(W(p.Y)); }
        rec.AddRange(W(15));
        return [.. W(4), .. L(6 + rec.Count), .. rec];
    }

    /// <summary>The same path as a picture of its own (a .cvg), square.</summary>
    public static byte[] Cvg(int size, (int X, int Y, int W, int H) box, int mode, params (int X, int Y)[] points)
    {
        var path = Path(box, mode, points);
        return [.. "CALAMUSCVG"u8, .. W(1000), .. W(3), .. L(path.Length + 4), .. W(size), .. W(size), .. path, .. W(0x30)];
    }

    /// <summary>A picture's record: its kind (4 a path, 1 a line, 5 a circle, 7 an arc; in a group with its top
    /// bit set), its box, how dark its ground and its line (0: none), its commands' words.</summary>
    public static byte[] Record(int kind, (int X, int Y, int W, int H) box, int fill, int line, params int[] words)
    {
        var rec = new List<byte>();
        // (fill −1: a white ground; line −1: a line set, of no colour, as Calamus writes a circle's that has none)
        foreach (var v in new[] { box.X, box.Y, box.W, box.H, fill != 0 ? 1 : 0, 0x1000 | Math.Max(fill, 0), line != 0 ? 1 : 0, line > 0 ? 0x1000 | line : 0, 0x0080, 0 }) rec.AddRange(W(v));
        foreach (var w in words) rec.AddRange(W(w));
        return [.. W(kind), .. L(6 + rec.Count), .. rec];
    }

    /// <summary>A group: its box, and the records it holds (their boxes within it).</summary>
    public static byte[] Group((int X, int Y, int W, int H) box, params byte[][] records)
    {
        var held = records.SelectMany(r => r).ToArray();
        return [.. W(32), .. L(14 + held.Length), .. W(box.X), .. W(box.Y), .. W(box.W), .. W(box.H), .. held];
    }

    /// <summary>A picture (a .cvg) of those records, square.</summary>
    public static byte[] CvgOf(int size, params byte[][] records)
    {
        var all = records.SelectMany(r => r).ToArray();
        return [.. "CALAMUSCVG"u8, .. W(1000), .. W(3), .. L(all.Length + 4), .. W(size), .. W(size), .. all, .. W(0x30)];
    }

    /// <summary>A circle's commands: from its right, a whole turn round its box's middle.</summary>
    public static readonly int[] Circle = [0, 0x4000, 0x2000, 3, 0x2000, 0x2000, 0x2000, 0x2000, 0, 360, 15];

    /// <summary>The document: its pages, its fonts' files.</summary>
    public byte[] File(int[] pages, params string[] fonts)
    {
        var fontBlocks = fonts.Select(_ => Add()).ToArray();
        Add([19, 0, 0, 0], L(0), L(fonts.Length), fontBlocks.SelectMany(i => L(i)).ToArray(), fonts.SelectMany(_ => new byte[] { 6, 0 }).ToArray(),
            fonts.SelectMany(f => Encoding.ASCII.GetBytes(f + "\0")).ToArray());
        var head = (Id: Reserve(), Bytes: new[] { new byte[] { 2, 0, 0, 0 }, new byte[32], L(1), L(0), L(pages.Length), L(fonts.Length), L(0),
            pages.SelectMany(Ref).ToArray(), fontBlocks.SelectMany(Ref).ToArray(), "E:\\TEST.CDK\0"u8.ToArray() }.SelectMany(p => p).ToArray());
        var all = _blocks.Prepend(head).ToList();
        var b = new List<byte>("DMC CALAMUS \0CDK"u8.ToArray());
        b.AddRange([1, 0, 0x12, 0x34, 0x56, 0x78, 0, 0, 0, 0, 0, 0x2A]);
        foreach (var (id, bytes) in all) { b.AddRange(L(id)); b.AddRange(L(bytes.Length)); }
        b.AddRange(L(0));
        foreach (var (_, bytes) in all) b.AddRange(bytes);
        return [.. b];
    }

    /// <summary>Two pages: on the first a text (centred; "Grün and bold" and, after a tab, "end", 24 points, "bold"
    /// in the bold sans; tab stops at two inches and one, and one for a decimal point) and a rectangle, on the second a picture (a ring: a square's line alone) and, in a group, an upright
    /// line; on both, from a master page, a line across; and a frame of a kind that is not read.</summary>
    public static byte[] Sample()
    {
        var c = new Cdk();
        var master = c.Node(4, c.Place(0, 0, 5953, 8419), c.Frame(720, 7200, 4320, 72, c.Line(5)));
        var text = c.Text(Ruler(1, 1440, 720, 0x8600), Style(240, 0), "Gr"u8.ToArray(), [0x81], "n"u8.ToArray(), [13], "and "u8.ToArray(), Style(240, 1), "bold"u8.ToArray(),
            [10], Style(240, 0), [9], "end"u8.ToArray(), [7, 0, 0x28, 0xFF, 0xE2], [10, 11]);
        var first = c.Node(2, c.Place(0, 0, 1, 0),
            c.Frame(720, 1440, 3600, 720, text),
            c.Frame(0, 0, 1440, 720, c.Box(20, 0x1064, 0x1019)),
            c.Frame(100, 100, 100, 100, c.Add([18, 0, 0, 0], L(0), new byte[16])),
            master);
        var ring = c.Picture(1000, (2048, 2048, 12288, 12288), 0x0100, (0, 0), (16384, 0), (16384, 16384), (0, 16384));
        var second = c.Node(2, c.Place(0, 0, 1, 0),
            c.Frame(1440, 1440, 1440, 1440, ring),
            c.Node(3, c.Place(2880, 720, 100, 1440), c.Frame(2880, 720, 10, 1440, c.Line(10))),
            master);
        return c.File([first, second], "TIME__50.CFN", "SWIS_100.CFN");
    }
}

public class CalamusDocumentTests
{
    private static int Be16(byte[] b, int o) => (b[o] << 8) | b[o + 1];

    /// <summary>A .folio's frames (version 7: after its head its paper, A4 upright, and no fonts of its own): each its
    /// record of 128 bytes, its text, its letters' styles and its picture.</summary>
    private static List<(byte[] Rec, string Text, byte[] Styles, byte[] Picture)> Frames(byte[] b)
    {
        Assert.Equal("FOLIO1", Encoding.ASCII.GetString(b, 0, 6));
        Assert.Equal((7, 0), (Be16(b, 6), Be16(b, 12)));
        Assert.Equal(new byte[] { 0, 0, 2, 6 }, b[14..18]);
        Assert.All(b[18..(18 + 6 * 24)], v => Assert.Equal(0, v));
        var frames = new List<(byte[], string, byte[], byte[])>();
        var o = 18 + 6 * 24;
        for (var i = 0; i < Be16(b, 8); i++)
        {
            var rec = b[o..(o + 128)]; o += 128;
            int len = Be16(rec, 14), plen = (Be16(rec, 16) << 16) | Be16(rec, 18);
            var text = Encoding.UTF8.GetString(b, o, len); o += len + (len & 1);
            byte[] styles = [];
            if (rec[30] == 1) { styles = b[o..(o + len)]; o += len + (len & 1); }
            var pic = b[o..(o + plen)]; o += plen + (plen & 1);
            frames.Add((rec, text, styles, pic));
        }
        Assert.Equal(b.Length, o);
        return frames;
    }

    [Fact]
    public void A_Calamus_document_becomes_a_folio_its_frames_where_they_were_its_text_with_its_size_face_and_styles()
    {
        var cdk = Cdk.Sample();
        Assert.True(CalamusDocument.IsCdk(cdk));
        var read = CalamusDocument.Read(cdk);
        Assert.Equal((2, 5, 1), (read.Pages, read.Frames, read.Left));         // (the frame of a kind that is not read: left)
        Assert.Equal(2, Be16(read.Folio, 10));
        var f = Frames(read.Folio);
        (int Kind, int X, int Y, int W, int H, int Page) Where(int i) => (f[i].Rec[0], Be16(f[i].Rec, 4), Be16(f[i].Rec, 6), Be16(f[i].Rec, 8), Be16(f[i].Rec, 10), f[i].Rec[21]);

        // the master page's line first (under the others), on every page: across its frame's middle, half a point wide
        Assert.Equal((4, 254, 2540 + 12, 1524, 0, 255), Where(0));
        Assert.Equal((0, 2), (f[0].Rec[25], f[0].Rec[26]));

        // the text: 1/720 inch as tenths of a millimetre; centred, serif, 24 points; a wrapped line's end a space,
        // a paragraph's end a new line, a tab kept, the Atari's ü; "bold" bold and sans (the bold sans), letter by
        // letter: its family a look of the text's, the first (Sans: 2, the frame's size), and so the line's end
        // after it; its tab stops the lowest first (an inch, two, and the decimal point's: its two
        // top bits set)
        Assert.Equal((1, 254, 508, 1270, 254, 0), Where(1));
        Assert.Equal("Grün and bold\n\tend", f[1].Text);
        Assert.Equal((0, 0, 1, 24, 0), (f[1].Rec[1], f[1].Rec[2], f[1].Rec[3], Be16(f[1].Rec, 12), f[1].Rec[29]));
        Assert.Equal(new[] { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x21, 0x21, 0x21, 0x21, 0x20, 0, 0, 0, 0 }, f[1].Styles.Select(s => (int)s));
        Assert.Equal(new byte[] { 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, f[1].Rec[64..80]);
        Assert.Equal((0, 3, 254, 508, 0xC000 | 542, 0), (Be16(f[1].Rec, 32), f[1].Rec[34], Be16(f[1].Rec, 36), Be16(f[1].Rec, 38), Be16(f[1].Rec, 40), Be16(f[1].Rec, 42)));
        Assert.All(f[1].Rec[80..], v => Assert.Equal(0, v));                   // (one format, the frame's own)
        Assert.Equal(0, f[0].Rec[34]);

        // the rectangle: a black line two points wide, its ground the light grey (25 %)
        Assert.Equal((3, 0, 0, 508, 254, 0), Where(2));
        Assert.Equal((4, 0, 8), (f[2].Rec[24], f[2].Rec[25], f[2].Rec[26]));

        // the second page: the picture as a .cvg (its records as they were), the group's line upright
        Assert.Equal((2, 508, 508, 508, 508, 1), Where(3));
        Assert.True(CvgFile.IsCvg(f[3].Picture));
        Assert.Equal((1000, 1000), CvgFile.Size(f[3].Picture));
        Assert.Equal(f[3].Picture.Length - 20, (Be16(f[3].Picture, 14) << 16) | Be16(f[3].Picture, 16));
        Assert.Equal((4, 1016 + 2, 254, 0, 508, 1), Where(4));
        Assert.Equal(4, f[4].Rec[26]);
    }

    [Fact]
    public void Each_of_the_seven_rasters_is_a_grey_of_its_own_from_the_palest_to_the_darkest()
    {
        var c = new Cdk();
        int[] rasters = [12, 25, 38, 50, 62, 75, 87, 100];
        var page = c.Node(2, c.Place(0, 0, 1, 0), [.. rasters.Select((r, i) => c.Frame(700 * i, 720, 600, 600, c.Box(10, 0x1000 | r, 0x1000 | r)))]);
        var f = Frames(CalamusDocument.Read(c.File([page], "TIME__50.CFN")).Folio);
        Assert.Equal(8, f.Count);
        // Folio's colours: 11 pale, 3 light, 12 silver, 2 grey, 13 slate, 1 dark, 14 charcoal, 0 black (a ground: the colour + 1)
        Assert.Equal([11, 3, 12, 2, 13, 1, 14, 0], f.Select(x => (int)x.Rec[25]));
        Assert.Equal([12, 4, 13, 3, 14, 2, 15, 1], f.Select(x => (int)x.Rec[24]));
    }

    [Fact]
    public void A_text_frame_keeps_its_angle_and_where_its_place_lay_off_the_page_its_middle_is_moved_back_when_it_is_turned()
    {
        var c = new Cdk();
        // a quarter turn; its place (the frame before it is turned) an inch off the page's left: its middle 1.5 inches in
        var side = c.Turned(900, Cdk.Ruler(1), Cdk.Style(90, 0), "up the side"u8.ToArray(), [11]);
        var tilt = c.Turned(-333, Cdk.Ruler(0), Cdk.Style(240, 0), "tilted"u8.ToArray(), [11]);
        var page = c.Node(2, c.Place(0, 0, 1, 0), c.Frame(-720, 1440, 3600, 720, side), c.Frame(1440, 3600, 2160, 720, tilt));
        var f = Frames(CalamusDocument.Read(c.File([page], "TIME__50.CFN")).Folio);
        Assert.Equal(2, f.Count);
        (int X, int Y, int W, int H, int Angle, int MoveX, int MoveY) Where(int i) =>
            (Be16(f[i].Rec, 4), Be16(f[i].Rec, 6), Be16(f[i].Rec, 8), Be16(f[i].Rec, 10), Be16(f[i].Rec, 32), (short)Be16(f[i].Rec, 60), (short)Be16(f[i].Rec, 62));
        Assert.Equal((0, 508, 1270, 254, 900, -254, 0), Where(0));             // (put on the page: an inch to the right)
        Assert.Equal((508, 1270, 762, 254, 3600 - 333, 0, 0), Where(1));       // (clockwise: as an angle anticlockwise)
        Assert.Equal("up the side", f[0].Text);
    }

    [Fact]
    public void Letters_of_another_size_or_family_keep_them_as_looks_of_the_text_and_past_seven_take_the_nearest()
    {
        var c = new Cdk();
        // A heading of 30 points in the sans, an empty line of its size, a body of 12 with one word of 9 and one in
        // the sans at 12: the frame is the body's (12, serif); the looks, those most letters have first
        var mixed = c.Text(Cdk.Ruler(0), Cdk.Style(300, 1), "Head"u8.ToArray(), [10, 10], Cdk.Style(120, 0), "body text with "u8.ToArray(),
            Cdk.Style(90, 0), "small"u8.ToArray(), Cdk.Style(120, 0), " and "u8.ToArray(), Cdk.Style(120, 1), "sans"u8.ToArray(), [10, 11]);
        // Nine sizes other than the frame's own (the letters x: 10 points): the seven most letters have are kept, and
        // those of the two left take the nearest of them in size (40 the 36; 13 the 12, as near as the 14 and more
        // letters')
        byte[] Sized(int pt, int n) => [.. Cdk.Style(pt * 10, 0), .. Enumerable.Repeat((byte)('a' + pt % 26), n)];
        var many = c.Text(Cdk.Ruler(0), Cdk.Style(100, 0), "xxxxxxxxxxxxxxxxxxxx"u8.ToArray(), Sized(8, 9), Sized(12, 8), Sized(14, 7), Sized(18, 6), Sized(24, 5), Sized(30, 4),
            Sized(36, 3), Sized(13, 1), Sized(40, 2), [11]);
        var page = c.Node(2, c.Place(0, 0, 1, 0), c.Frame(720, 720, 3600, 1440, mixed), c.Frame(720, 2880, 3600, 1440, many));
        var f = Frames(CalamusDocument.Read(c.File([page], "TIME__50.CFN", "SWIS__50.CFN")).Folio);
        Assert.Equal(2, f.Count);

        Assert.Equal("Head\n\nbody text with small and sans", f[0].Text);
        Assert.Equal((0, 12), (f[0].Rec[1], Be16(f[0].Rec, 12)));
        // (the heading's six bytes, its line's end and the empty line's among them: the first look; then 9 points; then the sans)
        Assert.Equal(new byte[] { 2, 30, 0, 9, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, f[0].Rec[64..80]);
        Assert.Equal("111111" + "000000000000000" + "22222" + "00000" + "3333", string.Concat(f[0].Styles.Select(v => (char)('0' + (v >> 5)))));
        Assert.All(f[0].Styles, v => Assert.Equal(0, v & 0x1F));               // (none bold or italic: the fonts are the plain ones)

        Assert.Equal(10, Be16(f[1].Rec, 12));
        Assert.Equal(new byte[] { 0, 8, 0, 12, 0, 14, 0, 18, 0, 24, 0, 30, 0, 36, 0, 0 }, f[1].Rec[64..80]);
        Assert.Equal(new string('0', 20) + new string('1', 9) + new string('2', 8) + new string('3', 7) + new string('4', 6) + new string('5', 5) + new string('6', 4)
            + new string('7', 3) + "2" + "77", string.Concat(f[1].Styles.Select(v => (char)('0' + (v >> 5)))));
    }

    [Fact]
    public void A_master_page_on_the_left_or_the_right_pages_alone_is_on_those_and_what_is_not_a_document_is_refused()
    {
        var c = new Cdk();
        var odd = c.Node(4, c.Place(0, 0, 1, 0), c.Frame(0, 0, 720, 720, c.Box(10, 0x1064, 0)));
        var even = c.Node(4, c.Place(0, 0, 1, 0), c.Frame(0, 0, 1440, 720, c.Box(10, 0x1064, 0)));
        var pages = Enumerable.Range(0, 4).Select(p => c.Node(2, c.Place(0, 0, 1, 0), p % 2 == 0 ? odd : even)).ToArray();
        var f = Frames(CalamusDocument.ToFolio(c.File(pages)));
        Assert.Equal([(254, 253), (508, 254)], f.Select(x => (Be16(x.Rec, 8), (int)x.Rec[21])));    // the right-hand pages (1, 3), the left-hand
        Assert.All(f, x => Assert.Equal((0, 4), (x.Rec[24], x.Rec[26])));                           // (no ground: its line alone, a point wide)

        Assert.False(CalamusDocument.IsCdk("FOLIO1"u8.ToArray()));
        Assert.Throws<InvalidDataException>(() => CalamusDocument.ToFolio("DMC CALAMUS DOKUMENT and nothing more than that"u8.ToArray()));
        var cut = Cdk.Sample();
        Assert.Throws<InvalidDataException>(() => CalamusDocument.ToFolio(cut[..(cut.Length / 2)]));
    }

    [Fact]
    public void A_pictures_points_may_lie_before_their_box_and_a_path_of_its_line_alone_is_not_filled()
    {
        byte[] Picture(int mode, (int X, int Y, int W, int H) box, params (int X, int Y)[] points)
        {
            var c = new Cdk();
            var page = c.Node(2, c.Place(0, 0, 1, 0), c.Frame(0, 0, 720, 720, c.Picture(1000, box, mode, points)));
            return Frames(CalamusDocument.ToFolio(c.File([page])))[0].Picture;
        }
        // a square whose box begins in the picture's middle, its points before it: the picture's top left quarter
        var px = CvgFile.Render(Picture(0x0200, (8192, 8192, 8192, 8192), (-16384, -16384), (0, -16384), (0, 0), (-16384, 0)), 40, 40);
        Assert.Equal(0xFF000000u, px[10 * 40 + 10]);
        Assert.Equal(0u, px[30 * 40 + 30] >> 24);
        // the same square as its line alone (a ring round what is under it): its inside see-through, its edge drawn
        px = CvgFile.Render(Picture(0x0100, (0, 0, 8192, 8192), (0, 0), (16384, 0), (16384, 16384), (0, 16384)), 40, 40);
        Assert.Equal(0u, px[10 * 40 + 10] >> 24);
        Assert.Equal(0xFF000000u, px[10 * 40 + 0]);
    }

    [Fact]
    public void A_pictures_circles_arcs_and_lines_are_drawn_and_what_a_group_holds_within_its_box()
    {
        var whole = (0, 0, 16384, 16384);
        bool Drawn(uint[] px, int x, int y) => Enumerable.Range(-1, 3).Any(dy => Enumerable.Range(-1, 3).Any(dx => px[(y + dy) * 40 + x + dx] >> 24 != 0));

        var px = CvgFile.Render(Cdk.CvgOf(1000, Cdk.Record(5, whole, 100, 0, Cdk.Circle)), 40, 40);                   // a circle, black
        Assert.Equal(0xFF000000u, px[20 * 40 + 20]);
        Assert.Equal(0xFF000000u, px[3 * 40 + 20]);
        Assert.Equal(0u, px[3 * 40 + 3] >> 24);                                                                         // (its box's corner: outside it)

        // an arc: a quarter turn from the right up to the top (anticlockwise), its line alone
        px = CvgFile.Render(Cdk.CvgOf(1000, Cdk.Record(7, whole, 0, 100, 0, 0x4000, 0x2000, 3, 0x2000, 0x2000, 0x2000, 0x2000, 0, 90, 5)), 40, 40);
        Assert.True(Drawn(px, 34, 6));
        Assert.False(Drawn(px, 6, 34));
        Assert.False(Drawn(px, 20, 20));

        // a bubble, as Calamus draws one: a black circle and on it a white one a little smaller, its line of no colour
        px = CvgFile.Render(Cdk.CvgOf(1000, Cdk.Record(5, whole, 100, 100, Cdk.Circle), Cdk.Record(5, (2048, 2048, 12288, 12288), -1, -1, Cdk.Circle)), 40, 40);
        Assert.Equal(0xFFFFFFFFu, px[20 * 40 + 20]);
        Assert.Equal(0xFF000000u, px[20 * 40 + 2]);                                                                     // (its ring)
        Assert.Equal(0xFF000000u, px[2 * 40 + 20]);
        Assert.All(CvgFile.Render(Cdk.CvgOf(1000, Cdk.Record(5, whole, 0, -1, Cdk.Circle)), 40, 40), p => Assert.Equal(0u, p >> 24));  // (no ground, no colour: nothing)

        px = CvgFile.Render(Cdk.CvgOf(1000, Cdk.Record(1, whole, 0, 100, 0, 0, 0, 1, 0x4000, 0x4000, 5)), 40, 40);     // a line, corner to corner
        Assert.True(Drawn(px, 10, 10));
        Assert.False(Drawn(px, 30, 10));

        // a group in the picture's bottom right quarter, in it a group in its own left half, in that a circle
        px = CvgFile.Render(Cdk.CvgOf(1000, Cdk.Group((8192, 8192, 8192, 8192), Cdk.Group((0, 0, 8192, 16384), Cdk.Record(0x8005, whole, 100, 0, Cdk.Circle)))), 40, 40);
        Assert.Equal(0xFF000000u, px[30 * 40 + 25]);                                                                    // (an oval: 10 wide, 20 high)
        Assert.Equal(0u, px[30 * 40 + 35] >> 24);
        Assert.Equal(0u, px[10 * 40 + 10] >> 24);
        Assert.Equal(0u, px[21 * 40 + 21] >> 24);
    }

    [Fact]
    public void A_text_keeps_its_letters_underlined_raised_and_lowered_and_each_paragraph_how_it_is_set()
    {
        var c = new Cdk();
        var text = c.Text(Cdk.Ruler(1), Cdk.Style(240, 0, 2), "Head"u8.ToArray(), [10],                        // centred, hollow
            Cdk.Ruler(3), Cdk.Style(120, 0), "35"u8.ToArray(), Cdk.Style(120, 0, 8), "o"u8.ToArray(), Cdk.Style(120, 0, 1), "u"u8.ToArray(),
            Cdk.Style(120, 0, 16), "2"u8.ToArray(), Cdk.Style(120, 0), "xxxx"u8.ToArray(), [10],               // justified
            Cdk.Ruler(2), Cdk.Style(120, 0, 4), "sh"u8.ToArray(), [10],                                        // to the right, shadowed
            Cdk.Ruler(3), Cdk.Style(120, 0), "same"u8.ToArray(), [10, 11]);                                    // as the second
        var page = c.Node(2, c.Place(0, 0, 1, 0), c.Frame(720, 720, 3600, 2160, text));
        var f = Assert.Single(Frames(CalamusDocument.Read(c.File([page], "TIME__50.CFN")).Folio));
        Assert.Equal("Head\n35ou2xxxx\nsh\nsame", f.Text);
        Assert.Equal((12, 1), (Be16(f.Rec, 12), f.Rec[3]));                     // (the frame's own: centred)
        // the formats: the frame's hollow, then justified, then to the right and shadowed (bit 7: in use)
        Assert.Equal(new byte[] { 4, 0, 0, 0, 0, 0x83, 0, 0, 0, 0, 0x80 | 8 | 2, 0, 0, 0, 0 }, f.Rec[84..99]);
        Assert.All(f.Rec[99..], v => Assert.Equal(0, v));
        // the letters': raised 8, underlined 4, lowered 16; a line feed's low bits the format after it
        Assert.Equal(new[] { 1, 0, 0, 8, 4, 16, 0, 0, 0, 0, 2, 0, 0, 1, 0, 0, 0, 0 }, f.Styles[4..].Select(v => v & 31));
        Assert.All(f.Styles[..4], v => Assert.Equal(1 << 5, v));                // (24 points: a look of its own)
    }

    [Fact]
    public void A_text_of_more_ways_to_set_a_paragraph_than_seven_has_the_rest_as_the_first()
    {
        var c = new Cdk();
        var parts = new List<byte[]>();
        for (var how = 0; how < 10; how++)                                      // (0-3 how it is set, + 2 or 4: hollow, shadowed)
            parts.AddRange([Cdk.Ruler(how % 4), Cdk.Style(120, 0, how / 4 * 2), "ab"u8.ToArray(), [10]]);
        var page = c.Node(2, c.Place(0, 0, 1, 0), c.Frame(720, 720, 3600, 2160, c.Text([.. parts, [11]])));
        var f = Assert.Single(Frames(CalamusDocument.Read(c.File([page], "TIME__50.CFN")).Folio));
        Assert.Equal([1, 2, 3, 4, 5, 6, 7, 0, 0], Enumerable.Range(0, f.Text.Length).Where(i => f.Text[i] == '\n').Select(i => f.Styles[i] & 31));
    }

    [Fact]
    public void A_drawing_of_Outline_Arts_is_read_as_a_Calamus_picture_and_what_an_effect_was_made_from_is_not_drawn()
    {
        var square = Cdk.Record(4, (0, 0, 16384, 16384), 100, 0, 0, 4096, 4096, 1, 12288, 4096, 1, 12288, 12288, 1, 4096, 12288, 1, 4096, 4096, 15);
        var source = Cdk.Record(34, (0, 0, 16384, 16384), 100, 100, 0, 0, 0, 1, 16384, 0, 1, 16384, 16384, 1, 0, 16384, 15);
        byte[] records = [.. source, .. square];
        byte[] ol = [.. "CALAMUSO_L"u8, .. Cdk.W(1000), .. Cdk.L(records.Length / 2), .. records];
        Assert.True(CvgFile.IsOl(ol));
        var cvg = CvgFile.FromOl(ol);
        Assert.True(CvgFile.IsCvg(cvg));
        Assert.Equal((16384, 16384), CvgFile.Size(cvg));
        Assert.Equal(records, cvg[22..]);
        Assert.True(OldPictures.Known("logo.OL"));
        var p = OldPictures.Read(ol, "logo.ol");
        Assert.Equal((256, 256), (p.Width, p.Height));
        Assert.Equal((0u, 0xFF000000u), (p.Pixels[20 * 256 + 20] >> 24, p.Pixels[128 * 256 + 128]));
    }
}
