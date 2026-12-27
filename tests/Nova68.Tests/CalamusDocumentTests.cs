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
    public int Text(params byte[][] stream)
    {
        var text = Add([20, 0, 0, 0], L(0), L(0x80000000), L(1), stream.SelectMany(p => p).ToArray());
        return Add([11, 1, 0, 0], L(0), Ref(0), new byte[22], Ref(text), Ref(0), new byte[34]);
    }

    public static byte[] Ruler(int set) => [12, 0, 21, (byte)set, 0, 0, 0x14, .. new byte[14]];
    public static byte[] Style(int tenths, int font) => [8, 1, .. W(tenths), 0, (byte)font];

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

    /// <summary>Two pages: on the first a text (centred; "Grün and bold" and "end", 24 points, "bold" in the bold
    /// sans) and a rectangle, on the second a picture (a ring: a square's line alone) and, in a group, an upright
    /// line; on both, from a master page, a line across; and a frame of a kind that is not read.</summary>
    public static byte[] Sample()
    {
        var c = new Cdk();
        var master = c.Node(4, c.Place(0, 0, 5953, 8419), c.Frame(720, 7200, 4320, 72, c.Line(5)));
        var text = c.Text(Ruler(1), Style(240, 0), "Gr"u8.ToArray(), [0x81], "n"u8.ToArray(), [13], "and "u8.ToArray(), Style(240, 1), "bold"u8.ToArray(),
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

    /// <summary>A .folio's frames: each its record of 32 bytes, its text, its letters' styles and its picture.</summary>
    private static List<(byte[] Rec, string Text, byte[] Styles, byte[] Picture)> Frames(byte[] b)
    {
        Assert.Equal("FOLIO1", Encoding.ASCII.GetString(b, 0, 6));
        Assert.Equal((2, 0), (Be16(b, 6), Be16(b, 12)));
        var frames = new List<(byte[], string, byte[], byte[])>();
        var o = 14;
        for (var i = 0; i < Be16(b, 8); i++)
        {
            var rec = b[o..(o + 32)]; o += 32;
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

        // the text: 1/720 inch as tenths of a millimetre; centred, serif, 24 points; a wrapped line's end and a tab
        // spaces, a paragraph's end a new line, the Atari's ü; "bold" bold (the bold sans), letter by letter
        Assert.Equal((1, 254, 508, 1270, 254, 0), Where(1));
        Assert.Equal("Grün and bold\nend", f[1].Text);
        Assert.Equal((0, 0, 1, 24, 0), (f[1].Rec[1], f[1].Rec[2], f[1].Rec[3], Be16(f[1].Rec, 12), f[1].Rec[29]));
        Assert.Equal("0000000000" + "1111" + "0000", string.Concat(f[1].Styles.Select(s => (char)('0' + s))));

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
}
