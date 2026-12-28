using System.Buffers.Binary;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// A Calamus document (.cdk, Calamus 1.09 for the Atari ST) read for Folio (HOST_DOCREAD) as a .folio: its pages, its
/// frames at their places, their texts with their letters' sizes and faces, its lines, rectangles and vector
/// pictures.
///
/// The file: "DMC CALAMUS ", a zero and three letters, twelve bytes, then from 28 a table of blocks, each a long
/// (its number) and a long (its bytes), ended by a zero long; the blocks' bytes follow in the table's order. A block
/// begins with its kind (a byte), three bytes of flags and, in most, its owner's number; a reference to a block is
/// its number with the top bit set. The kinds read here:
///   2   the document: at 44 how many pages, at 48 how many fonts, from 56 the pages, then the fonts
///   9   a node of the tree: its second byte 2 a page, 1 a frame, 3 a group of frames, 4 a master page (a node
///       shared by the pages it is on); at 16 its place (a block of kind 10), at 20 how many it holds, from 24 those
///   10  a place: at 8 x, y, width and height, in 1/720 inch from the page's top left
///   11  a text frame's: at 12 its angle (tenths of a degree, anticlockwise, about its place's middle; the place
///       itself is the frame before it is turned, and may lie off the page), at 34 its text (kind 20)
///   15  a line's and 16 a rectangle's: at 12 the line's width (1/720 inch), at 16 whether a line is drawn and at 18
///       how dark (its low byte, a percentage of black), at 20 and 22 the same for its ground
///   17  a vector picture: from 20 the records of a .cvg (CvgFile), its size at 12 and 16
///   19  the fonts: at 8 how many, then a long and a word for each, then their files' names
///   20  a text: from 16 its letters in the Atari ST's set, with 13 where a line was wrapped, 10 a paragraph's end,
///       9 a tab, and among them 12 a ruler (a word: its bytes from the 12 on; the byte after, how it is set: 0 to
///       the left, 1 centred, 2 to the right, 3 justified; 19 bytes in, a word: its tab stops, then each, from the
///       column's left, in the order they were made, its top bit set: the decimal point stands at it), 8 a style (1,
///       a word: the size in tenths of a point, a byte: 1 underlined, 2 hollow, 4 shadowed, 8 raised, 16 lowered, and
///       the font's number in the list), 7 with four bytes, and 11 at its end
///
/// Of these the documents the format was read from have 0 and 1 of how a text is set, and 2 and 8 of the styles; the
/// others follow the order Calamus's own buttons and help have them in.
///
/// A text's tabs are kept, with its first ruler's stops. How a paragraph is set, and whether most of its letters are
/// hollow or shadowed, is a format of the text's (FR_PARS: a text has seven besides its first ruler's; a paragraph of
/// yet another is as the first). A text frame's angle is kept; where its place lay off the page it is put on it, and its
/// middle moved back when it is turned (FR_TX, FR_TY). A frame takes the size and the family most of its letters
/// have; a letter of another size or family has it as a look of its own (FR_LOOKS: a text has seven, so the seven
/// most letters have are kept, and a letter of yet another takes the nearest in size), and bold and italic are
/// kept letter by letter, from the fonts' names, as are underlined, raised and lowered. What is not read is left:
/// pictures of pixels and whatever other kinds a frame may hold, a ruler's margins and distances, and a text that goes
/// on in another frame. Pages are taken as A4: every document the format was read from is.
/// </summary>
public static class CalamusDocument
{
    private const int MaxFrames = 96, MaxPages = 99, TextMax = 16000, PicMax = 32768;   // Folio's (folio.s)
    private const int PageW = 2100, PageH = 2970;                                       // A4, in tenths of a millimetre
    private const int Every = 255, EveryLeft = 254, EveryRight = 253;                   // (FR_PAGE) on every page, the even, the odd
    private const int KText = 1, KPicture = 2, KBox = 3, KLine = 4;
    private const int MaxTabs = 12;                                                     // (FR_TABS)
    private const int MaxFormats = 8, FormatSize = 5;                                   // (FR_PARS: a text's paragraphs' formats, the first the frame's)
    private const int Hollow = 4, Shadow = 8, FormatUsed = 0x80;                        // (PF_HOLLOW, PF_SHADOW, PF_USED; bits 0-1 how it is set)
    private const int MaxLooks = 7;                                                     // (FR_LOOKS: a text's sizes and fonts of letters' own)

    public static bool IsCdk(ReadOnlySpan<byte> file) => file.Length >= 36 && file[..12].SequenceEqual("DMC CALAMUS "u8);

    /// <summary>What was read: the pages, the frames taken, and those left out (a kind Folio has none of, or one
    /// too many).</summary>
    public sealed record Result(byte[] Folio, int Pages, int Frames, int Left);

    /// <summary>The document as a .folio (version 7).</summary>
    /// <exception cref="InvalidDataException">Not a Calamus document, or damaged.</exception>
    public static byte[] ToFolio(byte[] file) => Read(file).Folio;

    public static Result Read(byte[] file)
    {
        if (!IsCdk(file)) throw new InvalidDataException("not a Calamus document (.cdk)");
        var blocks = Blocks(file);
        var head = blocks.Values.FirstOrDefault(b => b.Length >= 56 && b[0] == 2) ?? throw new InvalidDataException("a Calamus document without its head");
        var pages = new List<int>();
        var count = (int)Math.Min(U32(head, 44), 1000);
        for (var i = 0; i < count && 60 + 4 * i <= head.Length; i++)
            if (Ref(head, 56 + 4 * i) is var id && blocks.TryGetValue(id, out var p) && p.Length >= 24 && p[0] == 9 && p[1] == 2) pages.Add(id);
        if (pages.Count == 0) throw new InvalidDataException("a Calamus document without pages");
        if (pages.Count > MaxPages) pages.RemoveRange(MaxPages, pages.Count - MaxPages);
        var fonts = Fonts(blocks);

        // each page's frames, back to front; a master page's are taken once, with the pages it is on
        var own = new List<(int Page, Frame Frame)>();
        var masters = new Dictionary<int, (List<Frame> Frames, SortedSet<int> Pages)>();
        var left = 0;
        for (var page = 0; page < pages.Count; page++)
        {
            var seen = new HashSet<int>();
            void Walk(int id, List<Frame> into, int depth)
            {
                if (depth > 32 || !seen.Add(id) || !blocks.TryGetValue(id, out var node) || node.Length < 24 || node[0] != 9) return;
                var kids = (int)Math.Min(U32(node, 20), (uint)(node.Length - 24) / 4);
                if (node[1] == 4)                               // a master page
                {
                    if (!masters.TryGetValue(id, out var m))
                    {
                        masters[id] = m = ([], []);
                        for (var k = 0; k < kids; k++) Walk(Ref(node, 24 + 4 * k), m.Frames, depth + 1);
                    }
                    m.Pages.Add(page);
                    return;
                }
                if (node[1] == 1 && kids > 0 && blocks.TryGetValue(Ref(node, 16), out var place) && place.Length >= 24 && place[0] == 10
                    && blocks.TryGetValue(Ref(node, 24), out var what))
                {
                    if (FrameOf(place, what, blocks, fonts) is { } f) into.Add(f); else left++;
                    return;
                }
                for (var k = 0; k < kids; k++) Walk(Ref(node, 24 + 4 * k), into, depth + 1);
            }
            var frames = new List<Frame>();
            Walk(pages[page], frames, 0);
            own.AddRange(frames.Select(f => (page, f)));
        }

        var all = new List<(int Page, Frame Frame)>();
        foreach (var (frames, on) in masters.Values)
        {
            var where = pages.Count > 1 && on.Count == pages.Count ? Every
                : pages.Count > 2 && on.SetEquals(Enumerable.Range(0, pages.Count).Where(p => p % 2 == 1)) ? EveryLeft
                : pages.Count > 2 && on.SetEquals(Enumerable.Range(0, pages.Count).Where(p => p % 2 == 0)) ? EveryRight : -1;
            if (where >= 0) all.AddRange(frames.Select(f => (where, f)));
            else foreach (var p in on) all.AddRange(frames.Select(f => (p, f)));
        }
        all.AddRange(own);
        if (all.Count > MaxFrames) { left += all.Count - MaxFrames; all.RemoveRange(MaxFrames, all.Count - MaxFrames); }

        var o = new List<byte>("FOLIO1"u8.ToArray());
        void Word(int v) { o.Add((byte)(v >> 8)); o.Add((byte)v); }
        void Even() { if ((o.Count & 1) != 0) o.Add(0); }
        Word(7); Word(all.Count); Word(pages.Count); Word(0);           // (version 7: a frame's record is 128 bytes)
        o.AddRange([0, 0, 2, 6]); o.AddRange(new byte[6 * 24]);        // A4, upright, as fine as the printer has it; no fonts of its own
        foreach (var (page, f) in all)
        {
            o.AddRange([(byte)f.Kind, (byte)f.Font, (byte)(f.Bold ? 1 : 0), (byte)f.Align]);
            Word(f.X); Word(f.Y); Word(f.W); Word(f.H); Word(f.Pt); Word(f.Text.Length);
            Word(f.Picture.Length >> 16); Word(f.Picture.Length & 0xFFFF);
            var styled = f.Styles.Any(s => s != 0);
            o.AddRange([0, (byte)page, 0, 1, (byte)f.Fill, (byte)f.Ink, (byte)f.LineWidth, 0, 0, (byte)(f.Italic ? 1 : 0), (byte)(styled ? 1 : 0), 0]);
            Word(f.Angle); o.Add((byte)f.Tabs.Length); o.Add(0);        // its angle, its tab stops, the lowest first
            for (var i = 0; i < MaxTabs; i++) Word(i < f.Tabs.Length ? f.Tabs[i] : 0);
            Word(f.MoveX & 0xFFFF); Word(f.MoveY & 0xFFFF);             // turned, its middle is moved so
            o.AddRange(f.Looks); Word(0);                               // its letters' looks: each a family + 1 and a size, 0 the frame's
            o.AddRange(new byte[4]);                                    // a rectangle, its lines whole, not locked, in no group
            o.AddRange(f.Formats); o.AddRange(new byte[4]);             // its paragraphs' formats; the first paragraph has the frame's own
            o.AddRange(f.Text); Even();
            if (styled) { o.AddRange(f.Styles); Even(); }
            o.AddRange(f.Picture); Even();
        }
        return new Result([.. o], pages.Count, all.Count, left);
    }

    private sealed record Frame(int Kind, int X, int Y, int W, int H)
    {
        public int Font, Align, Pt = 12, Fill, Ink, LineWidth;
        public bool Bold, Italic;
        public byte[] Text = [], Styles = [], Picture = [], Looks = new byte[2 * MaxLooks], Formats = new byte[MaxFormats * FormatSize];
        public int[] Tabs = [];
        public int Angle, MoveX, MoveY;                         // tenths of a degree anticlockwise; turned, its middle moved so
    }

    private static uint U32(byte[] b, int at) => at + 4 <= b.Length ? BinaryPrimitives.ReadUInt32BigEndian(b.AsSpan(at)) : 0;
    private static int U16(byte[] b, int at) => at + 2 <= b.Length ? BinaryPrimitives.ReadUInt16BigEndian(b.AsSpan(at)) : 0;
    private static int Ref(byte[] b, int at) => U32(b, at) is var v && (v & 0x80000000) != 0 ? (int)(v & 0x7FFFFFFF) : -1;

    private static Dictionary<int, byte[]> Blocks(byte[] file)
    {
        var table = new List<(int Id, int Size)>();
        var at = 28;
        while (true)
        {
            if (at + 4 > file.Length) throw new InvalidDataException("a Calamus document cut short");
            var id = U32(file, at);
            if (id == 0) { at += 4; break; }
            var size = U32(file, at + 4);
            if (at + 8 > file.Length || id > int.MaxValue || size > (uint)file.Length || table.Count > 100000) throw new InvalidDataException("a Calamus document cut short");
            table.Add(((int)id, (int)size));
            at += 8;
        }
        var blocks = new Dictionary<int, byte[]>();
        foreach (var (id, size) in table)
        {
            if (at + size > file.Length) throw new InvalidDataException("a Calamus document cut short");
            blocks[id] = file[at..(at + size)];
            at += size;
        }
        return blocks;
    }

    /// <summary>The fonts by their numbers in a style: sans (SWIS…), bold (…100) and italic (…I) from their files' names.</summary>
    private static List<(bool Sans, bool Bold, bool Italic)> Fonts(Dictionary<int, byte[]> blocks)
    {
        var fonts = new List<(bool, bool, bool)>();
        if (blocks.Values.FirstOrDefault(b => b.Length >= 12 && b[0] == 19) is not { } list) return fonts;
        var n = (int)Math.Min(U32(list, 8), 256);
        var at = 12 + 6 * n;
        for (var i = 0; i < n && at < list.Length; i++)
        {
            var end = Array.IndexOf(list, (byte)0, at);
            if (end < 0) end = list.Length;
            var name = Encoding.ASCII.GetString(list, at, end - at).ToUpperInvariant();
            if (name.EndsWith(".CFN")) name = name[..^4];
            fonts.Add((name.StartsWith("SWIS"), name.Contains("100"), name.EndsWith('I')));
            at = end + 1;
        }
        return fonts;
    }

    /// <summary>1/720 inch as tenths of a millimetre.</summary>
    private static int Tenths(long units) => (int)Math.Round(units * 254.0 / 720);

    private static Frame? FrameOf(byte[] place, byte[] what, Dictionary<int, byte[]> blocks, List<(bool Sans, bool Bold, bool Italic)> fonts)
    {
        if (what.Length < 12) return null;
        long x = (int)U32(place, 8), y = (int)U32(place, 12), w = (int)U32(place, 16), h = (int)U32(place, 20);
        if (w < 0 || h < 0 || w > 100000 || h > 100000 || Math.Abs(x) > 100000 || Math.Abs(y) > 100000) return null;
        int fw = Math.Clamp(Tenths(w), 0, PageW), fh = Math.Clamp(Tenths(h), 0, PageH);
        int fx = Math.Clamp(Tenths(x), 0, PageW - fw), fy = Math.Clamp(Tenths(y), 0, PageH - fh);
        switch (what[0])
        {
            case 11:
            {
                if (!blocks.TryGetValue(Ref(what, 34), out var text) || text.Length < 16 || text[0] != 20) text = null;
                var f = new Frame(KText, fx, fy, Math.Max(fw, 20), Math.Max(fh, 20));
                if (text != null) Text(text, fonts, f);
                f.Angle = ((BinaryPrimitives.ReadInt16BigEndian(what.AsSpan(12)) % 3600) + 3600) % 3600;
                if (f.Angle != 0)                               // turned about its place's middle: where that was
                {
                    f.MoveX = Math.Clamp(Tenths(2 * x + w) / 2 - (f.X + f.W / 2), -PageH, PageH);
                    f.MoveY = Math.Clamp(Tenths(2 * y + h) / 2 - (f.Y + f.H / 2), -PageH, PageH);
                }
                return f;
            }
            case 15:                                            // a line: across its frame's middle, the longer way
            {
                var across = fw >= fh;
                var f = across ? new Frame(KLine, fx, fy + fh / 2, Math.Max(fw, 1), 0) : new Frame(KLine, fx + fw / 2, fy, 0, Math.Max(fh, 1));
                f.Ink = Colour(U16(what, 18));
                f.LineWidth = Math.Max(1, Quarters(U32(what, 12)));
                return f;
            }
            case 16:
            {
                var f = new Frame(KBox, fx, fy, Math.Max(fw, 1), Math.Max(fh, 1));
                var lined = U16(what, 16) != 0 && U32(what, 12) != 0;
                f.Ink = Colour(U16(what, 18));
                f.LineWidth = lined ? Math.Max(1, Quarters(U32(what, 12))) : 0;
                var fill = U16(what, 22);
                f.Fill = U16(what, 20) != 0 && (fill >> 8) == 0x10 && (fill & 0xFF) > 0 ? Colour(fill) + 1 : 0;
                return f.LineWidth == 0 && f.Fill == 0 ? null : f;
            }
            case 17:
            {
                if (what.Length < 26) return null;
                var cvg = new List<byte>("CALAMUSCVG"u8.ToArray());
                void Word(int v) { cvg.Add((byte)(v >> 8)); cvg.Add((byte)v); }
                var records = what.AsSpan(20);
                Word(1000); Word(3); Word((records.Length + 2) >> 16); Word(records.Length + 2);
                Word((int)Math.Clamp(U32(what, 12), 1, 0xFFFF)); Word((int)Math.Clamp(U32(what, 16), 1, 0xFFFF));
                cvg.AddRange(records);
                if (cvg.Count > PicMax) return null;
                return new Frame(KPicture, fx, fy, Math.Max(fw, 10), Math.Max(fh, 10)) { Picture = [.. cvg] };
            }
            default: return null;
        }
    }

    /// <summary>A line's width (1/720 inch) in quarter points, four points at most.</summary>
    private static int Quarters(uint units) => (int)Math.Clamp(Math.Round(units * 4 / 10.0), 0, 16);

    /// <summary>How dark (a raster: $10, a percentage of black) as the nearest of Folio's greys, from black to the palest:
    /// each of Calamus's seven rasters (12, 25, 38, 50, 62, 75 and 87 %) is a grey of its own (never white: what is drawn
    /// is seen). Folio's colours: 0 black, 1 dark, 2 grey, 3 light, and 11 pale, 12 silver, 13 slate, 14 charcoal.</summary>
    internal static int Colour(int raster)
    {
        var dark = Math.Clamp(raster & 0xFF, 0, 100);
        return dark >= 94 ? 0 : dark >= 81 ? 14 : dark >= 69 ? 1 : dark >= 57 ? 13 : dark >= 44 ? 2 : dark >= 32 ? 12 : dark >= 19 ? 3 : 11;
    }

    internal static readonly ushort[] Atari =                   // the Atari ST's letters from 128 (0: none Folio has)
    [
        0xC7, 0xFC, 0xE9, 0xE2, 0xE4, 0xE0, 0xE5, 0xE7, 0xEA, 0xEB, 0xE8, 0xEF, 0xEE, 0xEC, 0xC4, 0xC5,
        0xC9, 0xE6, 0xC6, 0xF4, 0xF6, 0xF2, 0xFB, 0xF9, 0xFF, 0xD6, 0xDC, 0xA2, 0xA3, 0xA5, 0xDF, 0,
        0xE1, 0xED, 0xF3, 0xFA, 0xF1, 0xD1, 0xAA, 0xBA, 0xBF, 0, 0xAC, 0xBD, 0xBC, 0xA1, 0xAB, 0xBB,
        0xE3, 0xF5, 0xD8, 0xF8, 0, 0, 0xC0, 0xC3, 0xD5, 0xA8, 0xB4, 0, 0xB6, 0xA9, 0xAE, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xA7, 0, 0,
        0, 0xDF, 0, 0, 0, 0, 0xB5, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0xB1, 0, 0, 0, 0, 0xF7, 0, 0xB0, 0, 0xB7, 0, 0, 0xB2, 0xB3, 0xAF,
    ];

    /// <summary>A text's letters as UTF-8, a wrapped line's end a space, a paragraph's a new line, its tabs kept
    /// with its first ruler's stops; the frame's size, family, weight and slant those most letters have, a letter's
    /// own bold and italic where it differs, whether it is underlined, raised or lowered, and its own size and family
    /// as a look of the text's (a style's bits 5 to 7: which of the seven); a line feed's bits 0 to 2 the format of the
    /// paragraph after it.</summary>
    private static void Text(byte[] t, List<(bool Sans, bool Bold, bool Italic)> fonts, Frame f)
    {
        var letters = new List<(char C, int Size, bool Sans, bool Bold, bool Italic, int Look, int Set)>();     // (Look: the style's byte)
        int size = 120, align = -1, set = 0, look = 0;
        bool sans = false, bold = false, italic = false;
        for (var at = 16; at < t.Length;)
        {
            var c = t[at];
            if (c == 12)                                        // a ruler
            {
                var n = U16(t, at + 1);
                if (n < 4 || at + n > t.Length) break;
                set = t[at + 3] <= 3 ? t[at + 3] : 0;
                if (align < 0)
                {
                    align = set;
                    if (n >= 21)                                // its tab stops: within the frame, the lowest first; a stop's
                                                                // two top bits its kind (0 text begins at it, 3 its decimal point stands there)
                        f.Tabs = [.. Enumerable.Range(0, Math.Min(U16(t, at + 19), (n - 21) / 2)).Select(i => U16(t, at + 21 + 2 * i))
                            .Select(s => (At: Tenths(s & 0x7FFF), Kind: (s & 0x8000) != 0 ? 3 : 0))
                            .Where(s => s.At > 0 && s.At < f.W).DistinctBy(s => s.At).OrderBy(s => s.At).Take(MaxTabs).Select(s => s.Kind << 14 | s.At)];
                }
                at += n;
            }
            else if (c == 8)                                    // a style
            {
                if (at + 6 > t.Length) break;
                size = U16(t, at + 2);
                look = t[at + 4];
                (sans, bold, italic) = t[at + 5] < fonts.Count ? fonts[t[at + 5]] : (false, false, false);
                at += 6;
            }
            else if (c == 7) at += 5;
            else
            {
                at++;
                var last = letters.Count > 0 ? letters[^1].C : '\n';
                char ch;
                if (c == 10) ch = '\n';
                else if (c == 9) ch = '\t';
                else if (c == 13) { if (last is ' ' or '\n' or '\t') continue; ch = ' '; }
                else if (c < 32) continue;
                else if (c < 128) ch = (char)c;
                else if (Atari[c - 128] is var u && u != 0) ch = (char)u;
                else ch = '?';
                letters.Add((ch, size, sans, bold, italic, look, set));
            }
        }
        while (letters.Count > 0 && letters[^1].C is '\n' or ' ' or '\t') letters.RemoveAt(letters.Count - 1);
        if (align >= 0) f.Align = align;
        if (letters.Count == 0) return;

        var seen = letters.Where(l => l.C is not ('\n' or ' ' or '\t')).DefaultIfEmpty(letters[0]).ToList();
        f.Pt = Math.Clamp((seen.GroupBy(l => l.Size).OrderByDescending(g => g.Count()).First().Key + 5) / 10, 4, 200);
        f.Font = seen.Count(l => l.Sans) * 2 > seen.Count ? 1 : 0;
        f.Bold = seen.Count(l => l.Bold) * 2 > seen.Count;
        f.Italic = seen.Count(l => l.Italic) * 2 > seen.Count;
        // Sizes and families other than the frame's: the seven most letters have are the text's looks (a line's end
        // counts: a line of none is as tall as its size), and a letter of yet another takes the nearest in size
        static int Points(int size) => Math.Clamp((size + 5) / 10, 4, 200);
        var own = (Pt: f.Pt, Sans: f.Font == 1);
        var looks = letters.Where(l => l.C is not (' ' or '\t')).Select(l => (Pt: Points(l.Size), l.Sans)).Where(k => k != own)
            .GroupBy(k => k).OrderByDescending(g => g.Count()).ThenBy(g => g.Key.Pt).Select(g => g.Key).Take(MaxLooks).ToList();
        for (var i = 0; i < looks.Count; i++)
        {
            f.Looks[2 * i] = (byte)(looks[i].Sans == own.Sans ? 0 : looks[i].Sans ? 2 : 1);     // (a family + 1: Serif 1, Sans 2)
            f.Looks[2 * i + 1] = (byte)(looks[i].Pt == own.Pt ? 0 : looks[i].Pt);
        }
        int LookOf(int size, bool sans)
        {
            var k = (Pt: Points(size), Sans: sans);
            if (k == own) return 0;
            if (looks.IndexOf(k) is >= 0 and var at) return at + 1;
            return Enumerable.Range(0, looks.Count + 1).MinBy(i => { var c = i == 0 ? own : looks[i - 1]; return (Math.Abs(c.Pt - k.Pt), c.Sans == k.Sans ? 0 : 1, i); });
        }
        // The paragraphs' formats: the first's is the frame's own (0), each other that differs one of the seven after it
        int FormatOf(int from)
        {
            var to = letters.FindIndex(from, l => l.C == '\n');
            var its = letters[from..(to < 0 ? letters.Count : to)].Where(l => l.C is not (' ' or '\t')).ToList();
            var how = from < letters.Count ? letters[from].Set : 0;
            if (its.Count(l => (l.Look & 2) != 0) * 2 > its.Count) how |= Hollow;
            if (its.Count(l => (l.Look & 4) != 0) * 2 > its.Count) how |= Shadow;
            return how;
        }
        var formats = new List<int> { FormatOf(0) };
        f.Align = formats[0] & 3;
        f.Formats[0] = (byte)(formats[0] & (Hollow | Shadow));
        var text = new List<byte>();
        var styles = new List<byte>();
        Span<byte> utf = stackalloc byte[4];
        for (var k = 0; k < letters.Count; k++)
        {
            var l = letters[k];
            var n = new Rune(l.C).EncodeToUtf8(utf);
            if (text.Count + n >= TextMax) break;
            var family = LookOf(l.Size, l.Sans) << 5;
            var style = family;
            if (l.C == '\n')
            {
                var how = FormatOf(k + 1);
                var which = formats.IndexOf(how);
                if (which < 0 && formats.Count < MaxFormats)
                {
                    which = formats.Count;
                    formats.Add(how);
                    f.Formats[which * FormatSize] = (byte)(FormatUsed | how);
                }
                style |= Math.Max(which, 0);
            }
            else if (l.C != '\t')
                style |= (l.Bold != f.Bold ? 1 : 0) | (l.Italic != f.Italic ? 2 : 0) | ((l.Look & 1) != 0 ? 4 : 0)
                    | ((l.Look & 8) != 0 ? 8 : (l.Look & 16) != 0 ? 16 : 0);
            for (var i = 0; i < n; i++) { text.Add(utf[i]); styles.Add((byte)style); }
        }
        f.Text = [.. text];
        f.Styles = [.. styles];
    }
}
