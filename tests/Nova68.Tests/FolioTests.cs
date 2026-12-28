using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Folio, NovaOS's page layout (HD/system/apps/folio.s), at 1280 × 720: a text frame drawn on the A4 page, typed
/// in, given its font, size and place, made larger by a corner and moved by the arrows, saved as a .folio; a Calamus
/// picture (.cvg) placed and drawn, the texts of a Calamus document (.cdk) read from its Atari characters, the page
/// saved, opened again and saved the same. The Calamus files are made here, after the formats as Folio reads them.</summary>
[Collection(nameof(CpuCollection))]
public class FolioTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Esc = 0x29, Backspace = 0x2A, Right = 0x4F, Down = 0x51;
    private const int KeyO = 0x12, KeyS = 0x16;
    // Its bar and menu, as they are on the screen (its window's contents from 65, 71)
    private const int ToolText = 148, ToolBox = 248, ToolLine = 298, FontButton = 375, SizeField = 443, AlignJustify = 683, BarY = 87;
    private const int Cols2 = 777, PageNext = 1226, PageY = 664, InkSwatch = 873, FillSwatch = 927, Lw2 = 1040, SwatchY = 119;
    private const int KeyZ = 0x1D, KeyC = 0x06, KeyV = 0x19;
    private const int KeyP = 0x13, PageDown = 0x4E;
    // Its four menus in the bar (Folio, Text, Page, Frame): each item's menu's name across, and the item down
    private const int BarFolio = 309, BarText = 350, BarPage = 391, BarFrame = 436;
    private static readonly (int X, int Y) MenuOpen = (BarFolio, 28), MenuSetup = (BarFolio, 79), MenuPrint = (BarFolio, 96), MenuPlaceText = (BarFolio, 120),
        MenuPlacePicture = (BarFolio, 137), MenuPlaceSymbol = (BarFolio, 154), MenuBold = (BarText, 28), MenuItalic = (BarText, 45), MenuUnderline = (BarText, 62), MenuSuper = (BarText, 79), MenuSub = (BarText, 96),
        MenuLink = (BarText, 120), MenuUnlink = (BarText, 137),
        MenuPageNumber = (BarText, 161), MenuPageRoman = (BarText, 178), MenuNewPage = (BarPage, 28), MenuWrap = (BarFrame, 69),
        MenuEvery = (BarFrame, 86), MenuTurnLeft = (BarFrame, 110), MenuTurnRight = (BarFrame, 127), MenuTurnQuarter = (BarFrame, 144),
        MenuUpright = (BarFrame, 161), MenuArch = (BarText, 202), MenuBowl = (BarText, 219);
    private const int AlignCentre = 586;

    /// <summary>A place on the page (tenths of a mm) on the screen, the page seen whole in the window at 1280 × 720:
    /// its left 421, top 66 in the window (its content at 65, 71), 11077 pixels a tenth of a mm (16.16).</summary>
    private static (int X, int Y) At(int x, int y) => (65 + 421 + (int)Math.Round(x * 11077 / 65536.0), 71 + 66 + (int)Math.Round(y * 11077 / 65536.0));

    /// <summary>The colours in the order the bar's Ink and Fill offer them: the greys from black to white (0 black, 14 charcoal,
    /// 1 dark, 13 slate, 2 grey, 12 silver, 3 light, 11 pale, 4 white), then red, orange, yellow, green, blue and violet.</summary>
    private static readonly int[] Offered = [0, 14, 1, 13, 2, 12, 3, 11, 4, 5, 6, 7, 8, 9, 10];

    /// <summary>A colour among those the bar's Ink (ink: true) or Fill offers: its square's middle (Fill: none first; its
    /// row begins further left than its button, as it would go past the window's right side).</summary>
    private static int Swatch(bool ink, int colour) => (ink ? 863 : 891) + (Array.IndexOf(Offered, colour) + (ink ? 0 : 1)) * 22 + 10;

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-folio-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "fonts"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "folio.app"), Path.Combine(dir, "system", "apps", "folio.app"));
        foreach (var f in new[] { "serif", "serif_bold", "sans", "sans_bold" })
            File.Copy(Path.Combine(Root(), "HD", "system", "fonts", f + ".n68o"), Path.Combine(dir, "system", "fonts", f + ".n68o"));
        var cfg = new List<byte>("NOS5"u8.ToArray());                    // NovaOS at 1280 × 720
        void Word(int v) { cfg.Add((byte)(v >> 8)); cfg.Add((byte)v); }
        Word(0); Word(0); Word(0); Word(0); Word(0); Word(0);
        Word(1);
        cfg.AddRange(new byte[128]);
        Word(0);
        File.WriteAllBytes(Path.Combine(dir, "system", "novaos.cfg"), [.. cfg]);
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public Session(string dir)
        {
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
            M.Host.BootPath = "system/apps/folio.app";
            M.Reset();
            Frames(120);
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        // (presses 40 frames apart: two nearer are a double-click)
        public void Click(int x, int y) { M.Input.MouseMove(x, y); Frames(40); M.Input.MouseButton(0, true); Frames(2); M.Input.MouseButton(0, false); Frames(10); }
        public void DoubleClick(int x, int y)
        {
            M.Input.MouseMove(x, y); Frames(40);
            for (var i = 0; i < 2; i++) { M.Input.MouseButton(0, true); Frames(2); M.Input.MouseButton(0, false); Frames(4); }
            Frames(10);
        }
        public void Drag(int x0, int y0, int x1, int y1)
        {
            M.Input.MouseMove(x0, y0); Frames(40); M.Input.MouseButton(0, true); Frames(2);
            for (var i = 1; i <= 10; i++) { M.Input.MouseMove(x0 + (x1 - x0) * i / 10, y0 + (y1 - y0) * i / 10); Frames(2); }
            Frames(10); M.Input.MouseButton(0, false); Frames(10);     // (held still a moment, as a hand does)
        }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(4);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(4);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(4); } Frames(6); }
        public void Menu((int X, int Y) item) { Click(item.X, 9); Frames(8); Click(item.X + 21, item.Y); Frames(15); }
        public void Place((int X, int Y) item, string name) { Menu(item); Type(name); Key(Return); Frames(60); }
        public void SaveAs(string name) { Key(KeyS, Cmd, Shift); Frames(10); Type(name); Key(Return); Frames(30); }
        /// <summary>The bar's font pressed, and an item of the menu that opens at the pointer chosen (0 Serif, 1 Sans, then
        /// the fonts found in system/fonts; after them a line and Add Calamus Font: <paramref name="add"/>).</summary>
        public void Font(int item, bool add = false) { Click(FontButton, BarY); Frames(8); Click(FontButton + 30, BarY + 10 + 17 * item + (add ? 7 : 0)); Frames(15); }
        /// <summary>Cmd+P, and Print's sheet taken as it is (Return).</summary>
        public void Print() { Key(KeyP, Cmd); Frames(10); Key(Return); }
        public uint Pixel(int x, int y) => M.Screen[y * M.Video.ScreenWidth + x] & 0xFFFFFF;
        public void Dispose() => M.Dispose();
    }

    /// <summary>Styles: a digit for each byte of its text, if any of its letters has a style of its own (1 turns the
    /// frame's bold, 2 its italic, 3 both). Curve: its line along an arch (1) or a bowl (2).</summary>
    private sealed record Frame(int Kind, int Font, int Bold, int Align, int X, int Y, int W, int H, int Pt, string Text, byte[] Picture,
        int Page = 0, int Next = 0, int Cols = 1, int Wrap = 0, int Italic = 0, string Styles = "", int[]? Tabs = null, int Angle = 0, int Curve = 0,
        string Looks = "")
    {
        /// <summary>Which of its text's looks (0: the frame's own size and font; 1–7) each byte of its text is in.</summary>
        public string LookOf => string.Concat(Styles.Select(c => (char)('0' + ((c - '0') >> 5))));

        /// <summary>Its letters' styles without their looks: the bits of bold, italic, underlined, raised and lowered.</summary>
        public string Plain => string.Concat(Styles.Select(c => (char)('0' + ((c - '0') & 31))));
    }

    private sealed record Doc(int Pages, int[] Guides, List<Frame> Frames, List<Pixels> Pixels, int Paper = 0, int Landscape = 0, int Dpi = 2, string[]? Fonts = null);

    /// <summary>A picture of pixels kept after a page's frames: its number (what a frame's picture names), its size, its
    /// bytes (NovaOS's colours, 0 see-through).</summary>
    private sealed record Pixels(int Id, int W, int H, byte[] Bytes)
    {
        public byte At(int x, int y) => Bytes[y * W + x];
    }

    private static int Be16(byte[] b, int o) => (b[o] << 8) | b[o + 1];

    /// <summary>Where the frames of a saved page without guides begin: after its head (14 bytes), its paper (4) and its
    /// own fonts' names (6 of 24).</summary>
    private const int Frames0 = 14 + 4 + 6 * 24;

    /// <summary>A frame's record in a saved page: so many bytes.</summary>
    private const int Record = 80;

    private static List<Frame> Page(string path) => Read(path).Frames;

    /// <summary>A .folio read: "FOLIO1", its version (5), its frames, pages and guides, the guides, its paper (which, lying
    /// or not, how fine it is printed) and the names of its six own fonts (24 bytes each), then its frames each
    /// (a record of 80 bytes: after the first 32, a word kept for an angle, its tab stops: how many, and twelve words;
    /// after 64, its letters' seven looks, each a font's family + 1 and a size in points, 0 where the frame's own is
    /// meant: Looks has those taken, as "family+1/points" with spaces between)
    /// with its text, its letters' styles if it has them (a byte for each of its text's) and its picture (each padded
    /// even).</summary>
    private static Doc Read(string path)
    {
        var b = File.ReadAllBytes(path);
        Assert.Equal("FOLIO1", Encoding.ASCII.GetString(b, 0, 6));
        Assert.Equal(5, Be16(b, 6));
        var frames = new List<Frame>();
        var guides = Enumerable.Range(0, Be16(b, 12)).Select(i => Be16(b, 14 + 2 * i)).ToArray();
        var o = 14 + 2 * guides.Length;
        int paper = b[o], landscape = b[o + 1], dpi = b[o + 2];
        Assert.Equal(6, b[o + 3]);
        var fonts = Enumerable.Range(0, 6).Select(i => Encoding.UTF8.GetString(b, o + 4 + 24 * i, 24).Split('\0')[0]).ToArray();
        o += 4 + 6 * 24;
        for (var i = 0; i < Be16(b, 8); i++)
        {
            var r = o; o += Record;
            var len = Be16(b, r + 14);
            var plen = (b[r + 16] << 24) | (b[r + 17] << 16) | (b[r + 18] << 8) | b[r + 19];
            var text = Encoding.UTF8.GetString(b, o, len); o += len + (len & 1);
            var styles = "";
            if (b[r + 30] == 1) { styles = string.Concat(b[o..(o + len)].Select(v => (char)('0' + v))); o += len + (len & 1); }
            else Assert.Equal(0, b[r + 30]);
            var pic = b[o..(o + plen)]; o += plen + (plen & 1);
            frames.Add(new Frame(b[r], b[r + 1], b[r + 2], b[r + 3], Be16(b, r + 4), Be16(b, r + 6), Be16(b, r + 8), Be16(b, r + 10), Be16(b, r + 12), text, pic,
                b[r + 21], b[r + 22], b[r + 23], b[r + 28], b[r + 29], styles,
                b[r + 34] == 0 ? null : [.. Enumerable.Range(0, b[r + 34]).Select(t => Be16(b, r + 36 + 2 * t))], Be16(b, r + 32), b[r + 31],
                string.Join(" ", Enumerable.Range(0, 7).Where(k => b[r + 64 + 2 * k] != 0 || b[r + 65 + 2 * k] != 0).Select(k => $"{b[r + 64 + 2 * k]}/{b[r + 65 + 2 * k]}"))));
            Assert.Equal(0, Be16(b, r + 78));
        }
        var pixels = new List<Pixels>();
        if (o < b.Length)                                               // its pictures of pixels: "RAST", how many, then each
        {
            Assert.Equal("RAST", Encoding.ASCII.GetString(b, o, 4));
            var n = Be16(b, o + 4);
            o += 8;
            for (var i = 0; i < n; i++)
            {
                int w = Be16(b, o + 2), h = Be16(b, o + 4), len = (b[o + 8] << 24) | (b[o + 9] << 16) | (b[o + 10] << 8) | b[o + 11];
                Assert.Equal(0, Be16(b, o + 6));                        // (its bytes as they are)
                Assert.Equal(w * h, len);
                pixels.Add(new Pixels(Be16(b, o), w, h, b[(o + 12)..(o + 12 + len)]));
                o += 12 + len;
            }
        }
        Assert.Equal(b.Length, o);
        return new Doc(Be16(b, 10), guides, frames, pixels, paper, landscape, dpi, fonts);
    }

    /// <summary>A .folio made: its pages, guides and frames, as version 2 wrote one (a frame's record 32 bytes).</summary>
    private static byte[] Make(int pages, int[] guides, params Frame[] frames)
    {
        var b = new List<byte>("FOLIO1"u8.ToArray());
        void Word(int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }
        Word(2); Word(frames.Length); Word(pages); Word(guides.Length);
        foreach (var g in guides) Word(g);
        foreach (var f in frames)
        {
            var text = Encoding.UTF8.GetBytes(f.Text);
            b.AddRange([(byte)f.Kind, (byte)f.Font, (byte)f.Bold, (byte)f.Align]);
            Word(f.X); Word(f.Y); Word(f.W); Word(f.H); Word(f.Pt); Word(text.Length);
            Word(f.Picture.Length >> 16); Word(f.Picture.Length & 0xFFFF);
            b.AddRange([0, (byte)f.Page, (byte)f.Next, (byte)f.Cols, 0, 0, 0, 0, (byte)f.Wrap, (byte)f.Italic, (byte)(f.Styles == "" ? 0 : 1), (byte)f.Curve]);
            b.AddRange(text); if ((text.Length & 1) != 0) b.Add(0);
            if (f.Styles != "") { b.AddRange(f.Styles.Select(c => (byte)(c - '0'))); if ((text.Length & 1) != 0) b.Add(0); }
            b.AddRange(f.Picture); if ((f.Picture.Length & 1) != 0) b.Add(0);
        }
        return [.. b];
    }

    /// <summary>The pixels in a rectangle of the screen that are neither the page's white nor the frames' and guides' blues.</summary>
    private static int Ink(Session s, int x0, int y0, int x1, int y1)
    {
        var n = 0;
        for (var y = y0; y < y1; y++)
            for (var x = x0; x < x1; x++)
            {
                var c = s.Pixel(x, y);
                var r = (c >> 16) & 255; var g = (c >> 8) & 255; var bl = c & 255;
                if (c != 0xFFFFFF && !(bl > r + 40 && bl > 150)) n++;
            }
        return n;
    }

    /// <summary>A Calamus picture: "CALAMUSCVG", its size, then paths, each a box (0–16384 in the picture), its fill
    /// (how dark, %) and its moves and lines (0–16384 in the box), 15 their end.</summary>
    private static byte[] Cvg(int w, int h, params (int X, int Y, int W, int H, int Fill, int[] Commands)[] paths)
    {
        var b = new List<byte>("CALAMUSCVG"u8.ToArray());
        void Word(int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }
        Word(1000); Word(3);
        var sizeAt = b.Count; Word(0); Word(0);
        Word(w); Word(h);
        foreach (var p in paths)
        {
            var start = b.Count;
            Word(4); Word(0); Word(0);                                  // a path, its length after
            Word(p.X); Word(p.Y); Word(p.W); Word(p.H);
            Word(1); Word(p.Fill); Word(0); Word(0); Word(0); Word(0);  // filled, no line
            foreach (var c in p.Commands) Word(c);
            var len = b.Count - start;
            b[start + 2] = (byte)(len >> 24); b[start + 3] = (byte)(len >> 16); b[start + 4] = (byte)(len >> 8); b[start + 5] = (byte)len;
        }
        var after = b.Count - 20;
        b[sizeAt] = (byte)(after >> 24); b[sizeAt + 1] = (byte)(after >> 16); b[sizeAt + 2] = (byte)(after >> 8); b[sizeAt + 3] = (byte)after;
        return [.. b];
    }

    private static readonly int[] Square = [0, 0, 0, 1, 16384, 0, 1, 16384, 16384, 1, 0, 16384, 15];

    [Fact]
    public void A_text_frame_is_drawn_typed_in_given_its_font_size_and_place_made_larger_moved_and_saved()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            Assert.Equal((1280, 720), (s.M.Video.ScreenWidth, s.M.Video.ScreenHeight));
            s.Click(ToolText, BarY);
            var (x0, y0) = At(160, 170); var (x1, y1) = At(1940, 800); var (x2, y2) = At(2060, 970);
            s.Drag(x0, y0, x1, y1);                                     // a frame drawn: 16 × 17 mm on, 178 × 63 mm
            s.Type("Folio, a page");
            s.Key(Return);
            s.Type("Åsa läser.");
            s.Key(Esc);
            s.Font(1);
            s.Click(SizeField, BarY); s.Key(Backspace); s.Key(Backspace); s.Type("20"); s.Key(Return);
            s.Click(AlignJustify, BarY);
            s.Drag(x1, y1, x2, y2);                                     // its corner: larger, on whole millimetres
            s.Key(Right);                                               // a millimetre right, a centimetre down
            s.Key(Down, Shift);
            s.Frames(20);
            var dark = 0;                                               // its letters drawn, smooth: greys and black
            for (var y = 160; y < 230; y++)
                for (var x = 420; x < 740; x++)
                    if (s.Pixel(x, y) != 0xFFFFFF && s.Pixel(x, y) != 0x3478F6 && s.Pixel(x, y) != 0xB4D2FA) dark++;
            Assert.InRange(dark, 200, 20000);
            s.SaveAs("page");
            var f = Assert.Single(Page(Path.Combine(dir, "page.folio")));
            Assert.Equal(new Frame(1, 1, 0, 3, 170, 270, 1900, 800, 20, "Folio, a page\nÅsa läser.", []), f with { Picture = [] });
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Calamus_document_is_opened_whole_as_a_new_page_and_a_pictures_ring_and_points_before_its_box_are_drawn_so()
    {
        var dir = Drive();
        var cdk = Cdk.Sample();
        File.WriteAllBytes(Path.Combine(dir, "paper.cdk"), cdk);
        // a square's line alone (a ring), and a square whose points lie before its box: the picture's top left quarter
        File.WriteAllBytes(Path.Combine(dir, "ring.cvg"), Cdk.Cvg(1000, (2048, 2048, 12288, 12288), 0x0100, (0, 0), (16384, 0), (16384, 16384), (0, 16384)));
        File.WriteAllBytes(Path.Combine(dir, "shapes.cvg"), Cdk.CvgOf(1000,
            Cdk.Group((8192, 0, 8192, 8192), Cdk.Record(0x8005, (0, 0, 16384, 16384), 100, 0, Cdk.Circle)),
            Cdk.Record(1, (0, 0, 16384, 16384), 0, 100, 0, 0, 12288, 1, 16384, 12288, 5),
            Cdk.Record(5, (10240, 2048, 4096, 4096), 0, -1, Cdk.Circle),            // (within the black circle)
            Cdk.Record(5, (1024, 9216, 2048, 2048), 100, 100, Cdk.Circle),          // a bubble, small: 7.5 mm across
            Cdk.Record(5, (1152, 9344, 1792, 1792), -1, -1, Cdk.Circle)));
        File.WriteAllBytes(Path.Combine(dir, "quarter.cvg"), Cdk.Cvg(1000, (8192, 8192, 8192, 8192), 0x0200, (-16384, -16384), (0, -16384), (0, 0), (-16384, 0)));
        try
        {
            using (var s = new Session(dir))
            {
                s.Menu(MenuOpen); s.Type("paper.cdk"); s.Key(Return); s.Frames(60);     // read by the host as a page (HOST_DOCREAD)
                var (gx, gy) = At(400, 40);                             // its first page: the rectangle's light grey ground,
                Assert.Equal(0xBAC2D2u, s.Pixel(gx, gy));               // (left of the text, which lies over part of it)
                var (tx0, ty0) = At(254, 508); var (tx1, ty1) = At(1524, 762);
                Assert.True(Ink(s, tx0, ty0, tx1, ty1) > 40);           // … and the text, in its frame
                s.SaveAs("paper");                                      // a new page: it has no file yet
            }
            Assert.Equal(cdk, File.ReadAllBytes(Path.Combine(dir, "paper.cdk")));      // (the document itself: as it was)
            var doc = Read(Path.Combine(dir, "paper.folio"));
            Assert.Equal(2, doc.Pages);
            var f = doc.Frames;
            Assert.Equal([(4, 255), (1, 0), (3, 0), (2, 1), (4, 1)], f.Select(x => (x.Kind, x.Page)));
            Assert.Equal((254, 2552, 1524, 0), (f[0].X, f[0].Y, f[0].W, f[0].H));       // the master page's line, on every page
            Assert.Equal((254, 508, 1270, 254, 24, 1, 0, 0), (f[1].X, f[1].Y, f[1].W, f[1].H, f[1].Pt, f[1].Align, f[1].Font, f[1].Bold));
            Assert.Equal("Gr\u00FCn and bold\n\tend", f[1].Text);               // (its tab kept, and its tab stops)
            // ("bold" is in the bold sans: bold, and its family a look of the text's, as its line's end is)
            Assert.Equal(("0000000000" + "1111" + "00000", "0000000000" + "1111" + "10000", "2/0"), (f[1].Plain, f[1].LookOf, f[1].Looks));
            Assert.Equal([254, 508], f[1].Tabs);
            Assert.True(Nova68.Core.CvgFile.IsCvg(f[3].Picture));
            Assert.Equal((1018, 254, 0, 508), (f[4].X, f[4].Y, f[4].W, f[4].H));        // the group's line, upright

            using (var s = new Session(dir))
            {
                s.Place(MenuPlacePicture, "ring.cvg");                  // a new picture frame: 75 × 60 mm on, 60 × 60 mm
                s.Frames(20);
                var (ix0, iy0) = At(900, 750); var (ix1, iy1) = At(1200, 1050);
                Assert.Equal(0, Ink(s, ix0, iy0, ix1, iy1));            // the ring's inside: the page
                var (lx0, ly0) = At(805, 800); var (lx1, ly1) = At(845, 1000);
                Assert.True(Ink(s, lx0, ly0, lx1, ly1) > 10);           // its line, down its left side (82.5 mm)
                s.Place(MenuPlacePicture, "quarter.cvg");               // in the frame chosen, the one just made
                s.Frames(20);
                var (qx, qy) = At(900, 750); var (wx, wy) = At(1200, 1050);
                Assert.Equal(0x000000u, s.Pixel(qx, qy));               // the quarter: black
                Assert.Equal(0xFFFFFFu, s.Pixel(wx, wy));               // the rest: the page
                s.Place(MenuPlacePicture, "shapes.cvg");                // a circle in a group (the top right quarter) and
                s.Frames(20);                                           // a line across, three quarters down
                var (cx, cy) = At(1200, 750); var (ex, ey) = At(1062, 612); var (ox, oy) = At(900, 750);
                Assert.Equal(0x000000u, s.Pixel(cx, cy));               // the circle,
                Assert.Equal(0xFFFFFFu, s.Pixel(ex, ey));               // its quarter's corner: outside it,
                Assert.Equal(0xFFFFFFu, s.Pixel(ox, oy));               // the quarter beside it: the page
                var (hx0, hy0) = At(900, 1035); var (hx1, hy1) = At(1200, 1065);
                Assert.True(Ink(s, hx0, hy0, hx1, hy1) > 20);           // the line
                var (rx0, ry0) = At(785, 935); var (rx1, ry1) = At(865, 1015);
                Assert.True(Ink(s, rx0, ry0, rx1, ry1) > 8);            // a bubble's ring: a white circle on a black one
                var (bx, by) = At(825, 975);
                Assert.Equal(0xFFFFFFu, s.Pixel(bx, by));               // (white within)
                var (nx, ny) = At(1275, 750);                           // a circle of no ground and a line of no colour, on
                for (var dy = -2; dy <= 2; dy++)                        // the black one: nothing of it is seen
                    for (var dx = -2; dx <= 2; dx++) Assert.Equal(0x000000u, s.Pixel(nx + dx, ny + dy));
                s.Menu(MenuOpen); s.Type("paper.cdk"); s.Key(Return);   // this page is not empty: NovaOS gives the
                s.Frames(120);                                          // document to a window of its own, opened whole
                s.SaveAs("again");                                      // there too
            }
            var again = Read(Path.Combine(dir, "again.folio"));
            Assert.Equal((2, 5), (again.Pages, again.Frames.Count));
            Assert.Equal("Gr\u00FCn and bold\n\tend", again.Frames[1].Text);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_text_frame_is_turned_about_its_middle_its_letters_with_it_chosen_where_it_is_seen_and_typed_in_upright()
    {
        var dir = Drive();
        try
        {
            // a frame 80 mm wide, 20 high, its middle at 100, 100 mm: a line of letters along its top
            var (x0, y0) = At(600, 900); var (x1, y1) = At(1400, 1100);
            // where that line is: upright (left of the middle), and after a quarter turn to the left (below it, upwards)
            var (ul, ut) = At(610, 905); var (ur, ub) = At(930, 990);
            var (tl, tt) = At(900, 1090); var (tr, tb) = At(990, 1390);
            using (var s = new Session(dir))
            {
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);
                s.Click(ToolText, BarY);
                s.Drag(x0, y0, x1, y1);
                s.Type("HHHHHHHH"); s.Key(Esc); s.Frames(10);
                Assert.InRange(Ink(s, ul, ut, ur, ub), 150, 20000);
                Assert.Equal(0, Ink(s, tl, tt, tr, tb));
                s.Menu(MenuTurnQuarter); s.Frames(20);                  // a quarter turn to the left: up its side
                Assert.Equal(0, Ink(s, ul, ut, x0 + (x1 - x0) / 3, ub));
                Assert.InRange(Ink(s, tl, tt, tr, tb), 150, 20000);
                s.SaveAs("turned");
                s.Click(At(300, 300).X, At(300, 300).Y); s.Frames(10);  // (none chosen)
                s.Click((tl + tr) / 2, tb - 20); s.Frames(10);          // chosen where it is seen …
                s.Key(Return); s.Frames(20);                            // … and typed in: upright meanwhile
                Assert.InRange(Ink(s, ul, ut, ur, ub), 150, 20000);
                s.Type("H"); s.Key(Esc); s.Frames(20);                  // left: turned again
                Assert.Equal(0, Ink(s, ul, ut, x0 + (x1 - x0) / 3, ub));
                s.Menu(MenuTurnRight); s.Frames(10);                    // 15 degrees back to the right: 75
                s.SaveAs("tilted");
                s.Menu(MenuUpright); s.Frames(20);
                Assert.InRange(Ink(s, ul, ut, ur, ub), 150, 20000);
                Assert.Equal(0, Ink(s, tl, tt + 40, tr, tb));
                s.Key(KeyZ, Cmd); s.Frames(20);                         // undone: turned
                Assert.Equal(0, Ink(s, ul, ut, x0 + (x1 - x0) / 3, ub));
                s.Click(At(300, 300).X, At(300, 300).Y); s.Frames(10);
                s.Click((ul + ur) / 2, (ut + ub) / 2);                  // where it was before it was turned: nothing there
                s.Key(Backspace); s.Frames(10);
                s.SaveAs("still");
                s.Click((tl + tr) / 2, tb - 60); s.Frames(10);          // where it is seen (75 degrees: near enough): taken away
                s.Key(Backspace); s.Frames(10);
                s.SaveAs("gone");
            }
            Assert.Equal(900, Assert.Single(Page(Path.Combine(dir, "turned.folio"))).Angle);
            var tilted = Assert.Single(Page(Path.Combine(dir, "tilted.folio")));
            Assert.Equal((750, "HHHHHHHHH"), (tilted.Angle, tilted.Text));
            Assert.Single(Page(Path.Combine(dir, "still.folio")));
            Assert.Empty(Page(Path.Combine(dir, "gone.folio")));
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>The page saved under a name on the drive opened and printed: its printout's bands of graphics, and the
    /// dots in them.</summary>
    private static (int Bands, int Dots) PrintedBands(string dir, string name)
    {
        using var s = new Session(dir);
        s.Key(KeyO, Cmd); s.Frames(10); s.Type(name); s.Key(Return); s.Frames(150);
        s.Print();
        var outs = Path.Combine(dir, "Printouts");
        for (var i = 0; i < 400 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, name + "*.prn").Any()); i++) s.Frames(10);
        var prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, name + "*.prn")));
        int bands = 0, dots = 0;
        for (var i = 0; i < prn.Length;)
            if (prn[i] == 27 && prn[i + 1] == '*')
            {
                var n = prn[i + 3] | (prn[i + 4] << 8);
                for (var c = 0; c < n; c++) dots += System.Numerics.BitOperations.PopCount(prn[i + 5 + c]);
                bands++; i += 5 + n;
            }
            else if (prn[i] == 27 && prn[i + 1] == '+') i += 3;
            else if (prn[i] == 27 && prn[i + 1] == '@') i += 2;
            else i++;
        return (bands, dots);
    }

    [Fact]
    public void A_text_frame_turned_is_printed_turned()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), "66");    // laser sheets, a laser printer
        try
        {
            using (var s = new Session(dir))
            {
                var (x0, y0) = At(600, 900); var (x1, y1) = At(1400, 1100);
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);
                s.Click(ToolText, BarY);
                s.Drag(x0, y0, x1, y1);
                s.Type("HHHHHHHH"); s.Key(Esc); s.Frames(10);
                s.SaveAs("level");
                s.Menu(MenuTurnQuarter); s.Frames(20);
                s.SaveAs("upward");
            }
            (int Bands, int Dots) Printed(string name) => PrintedBands(dir, name);
            var level = Printed("level"); var upward = Printed("upward");
            Assert.InRange(level.Bands, 5, 16);                         // a line of letters: 8 rows a band, some 6 mm of them
            Assert.InRange(upward.Bands, 50, 110);                      // up the page: as many bands as it was wide
            Assert.InRange(upward.Dots, level.Dots * 3 / 4, level.Dots * 4 / 3);    // the same letters, as black
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_text_frames_line_lies_along_an_arch_or_a_bowl_its_letters_standing_on_it_and_it_is_typed_in_as_any_other_frame()
    {
        var dir = Drive();
        try
        {
            // a frame 100 mm wide, 50 high, its top at 80 mm: ten letters of 24 points, some 60 mm of them
            var (x0, y0) = At(500, 800); var (x1, y1) = At(1500, 1300);
            var (cx, cy) = ((x0 + x1) / 2, (y0 + y1) / 2);
            // where they are: in a line along its top from its left; on an arch, the middle ones at its top's middle and
            // none in its top's left (the first is 40 degrees round, well under the top); in a bowl at its bottom's middle
            var (ll, lt) = At(510, 805); var (lr, lb) = At(700, 880);
            var (ml, mt) = At(940, 805); var (mr, mb) = At(1060, 890);
            var (bl, bt) = At(940, 1210); var (br, bb) = At(1060, 1295);
            using (var s = new Session(dir))
            {
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);
                s.Click(ToolText, BarY);
                s.Drag(x0, y0, x1, y1);
                s.Type("HHHHHHHHHH"); s.Key(Esc); s.Frames(10);
                Assert.InRange(Ink(s, ll, lt, lr, lb), 150, 20000);
                Assert.Equal(0, Ink(s, bl, bt, br, bb));
                s.Menu(MenuArch); s.Frames(20);                         // along an arch: over the top, centred on it
                Assert.Equal(0, Ink(s, ll, lt, lr, lb));
                Assert.InRange(Ink(s, ml, mt, mr, mb), 100, 20000);
                Assert.Equal(0, Ink(s, bl, bt, br, bb));
                s.SaveAs("arch");
                s.Click(cx, cy); s.Frames(10);
                s.Menu(MenuBowl); s.Frames(20);                         // along a bowl: under, its letters upright there
                Assert.Equal(0, Ink(s, ml, mt, mr, mb));
                Assert.InRange(Ink(s, bl, bt, br, bb), 100, 20000);
                s.SaveAs("bowl");
                s.Click(At(300, 300).X, At(300, 300).Y); s.Frames(10);  // (none chosen)
                s.Click(cx, cy); s.Frames(10);                          // chosen by its frame …
                s.Key(Return); s.Frames(20);                            // … and typed in: a line as any other meanwhile
                Assert.InRange(Ink(s, ml, mt, mr, mb), 100, 20000);
                Assert.Equal(0, Ink(s, bl, bt, br, bb));
                s.Type("H"); s.Key(Esc); s.Frames(20);                  // left: along the bowl again
                Assert.Equal(0, Ink(s, ml, mt, mr, mb));
                Assert.InRange(Ink(s, bl, bt, br, bb), 100, 20000);
                s.Menu(MenuBowl); s.Frames(20);                         // chosen again: as any other frame
                Assert.InRange(Ink(s, ml, mt, mr, mb), 100, 20000);
                Assert.Equal(0, Ink(s, bl, bt, br, bb));
                s.SaveAs("straight");
                s.Key(KeyZ, Cmd); s.Frames(20);                         // undone: along the bowl
                Assert.InRange(Ink(s, bl, bt, br, bb), 100, 20000);
            }
            var arch = Assert.Single(Page(Path.Combine(dir, "arch.folio")));
            Assert.Equal((1, 1, "HHHHHHHHHH"), (arch.Curve, arch.Align, arch.Text));    // (set left: centred when put on the arch)
            Assert.Equal(2, Assert.Single(Page(Path.Combine(dir, "bowl.folio"))).Curve);
            var straight = Assert.Single(Page(Path.Combine(dir, "straight.folio")));
            Assert.Equal((0, "HHHHHHHHHHH"), (straight.Curve, straight.Text));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_justified_line_along_an_arch_is_spread_all_the_way_round_the_circle_of_a_square_frame()
    {
        var dir = Drive();
        try
        {
            // a frame 80 mm square from 60, 80 mm: the circle that fits it, sixteen letters of 24 points (some 98 mm of the
            // 200 round it): justified they go all the way round, under the middle too; centred, over the top only
            File.WriteAllBytes(Path.Combine(dir, "ring.folio"), Make(1, [], new Frame(1, 0, 0, 3, 600, 800, 800, 800, 24, "HHHHHHHHHHHHHHHH", [], Curve: 1)));
            var (tl, tt) = At(900, 805); var (tr, tb) = At(1100, 900);  // its top's middle
            var (ul, ut) = At(850, 1500); var (ur, ub) = At(1150, 1595);    // its bottom's middle
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("ring"); s.Key(Return); s.Frames(150);
            Assert.InRange(Ink(s, tl, tt, tr, tb), 100, 20000);
            Assert.InRange(Ink(s, ul, ut, ur, ub), 100, 20000);
            s.Click(At(1000, 1200).X, At(1000, 1200).Y); s.Frames(10);  // chosen (by its frame: its middle is empty)
            s.Click(AlignCentre, BarY); s.Frames(20);
            Assert.InRange(Ink(s, tl, tt, tr, tb), 100, 20000);
            Assert.Equal(0, Ink(s, ul, ut, ur, ub));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_line_along_an_arch_is_printed_along_it()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), "66");    // laser sheets, a laser printer
        try
        {
            using (var s = new Session(dir))
            {
                var (x0, y0) = At(500, 800); var (x1, y1) = At(1500, 1300);
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);
                s.Click(ToolText, BarY);
                s.Drag(x0, y0, x1, y1);
                s.Type("HHHHHHHHHH"); s.Key(Esc); s.Frames(10);
                s.SaveAs("level");
                s.Menu(MenuArch); s.Frames(20);
                s.SaveAs("arched");
            }
            var level = PrintedBands(dir, "level"); var arched = PrintedBands(dir, "arched");
            Assert.InRange(level.Bands, 5, 16);                         // a line of letters: some 6 mm of them
            Assert.InRange(arched.Bands, level.Bands * 3 / 2, level.Bands * 5);     // over an arch: from its top down to its first letter
            Assert.InRange(arched.Dots, level.Dots * 2 / 3, level.Dots * 3 / 2);    // the same letters, as black
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_tab_goes_on_to_the_next_tab_stop_set_on_the_ruler_while_typing_dragged_along_it_and_taken_away()
    {
        const int Tab = 0x2B, RulerY = 71 + 34 + 8;                     // (the top ruler: under the bar, 16 pixels high)
        var dir = Drive();
        try
        {
            var (x0, y0) = At(200, 200); var (x1, y1) = At(1900, 900);
            // where the first letter at or after a place across begins, in the frame's first line
            static int Begins(Session s, int from)
            {
                var (_, top) = At(0, 205); var (_, bottom) = At(0, 300);
                for (var x = from; x < from + 400; x++)
                    if (Ink(s, x, top, x + 1, bottom) > 0) return x;
                return -1;
            }
            using (var s = new Session(dir))
            {
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);
                s.Click(ToolText, BarY);
                s.Drag(x0, y0, x1, y1);                                 // a text frame, its left 20 mm in: typed in at once
                s.Type("I"); s.Key(Tab); s.Type("I"); s.Frames(10);
                // no tab stops of its own: on to the next whole centimetre from its left, 30 mm
                Assert.InRange(Begins(s, x0 + 8), At(300, 0).X - 1, At(300, 0).X + 2);
                s.Click(At(700, 0).X, RulerY); s.Frames(20);            // a press on the ruler: a stop there, 50 mm from its left
                Assert.InRange(Begins(s, x0 + 8), At(700, 0).X - 1, At(700, 0).X + 2);
                s.Type("."); s.Frames(10);                              // (still typed in)
                s.Drag(At(700, 0).X, RulerY, At(900, 0).X, RulerY); s.Frames(20);   // dragged along it: 70 mm
                Assert.InRange(Begins(s, x0 + 8), At(900, 0).X - 1, At(900, 0).X + 2);
                s.Key(Tab); s.Type("I"); s.Frames(10);                  // past its last stop: the next whole centimetre, 80 mm
                Assert.InRange(Begins(s, At(900, 0).X + 12), At(1000, 0).X - 1, At(1000, 0).X + 2);
                s.SaveAs("tabs");
                s.Drag(At(900, 0).X, RulerY, At(900, 0).X, RulerY + 60); s.Frames(20);   // pulled down off the ruler: gone
                Assert.InRange(Begins(s, x0 + 8), At(300, 0).X - 1, At(300, 0).X + 2);
                s.Key(KeyZ, Cmd); s.Frames(20);                         // undone: there again
                Assert.InRange(Begins(s, x0 + 8), At(900, 0).X - 1, At(900, 0).X + 2);
            }
            var f = Assert.Single(Page(Path.Combine(dir, "tabs.folio")));
            Assert.Equal("I\tI.\tI", f.Text);
            Assert.Equal([700], f.Tabs);
            using (var s = new Session(dir))                            // opened again: its stop with it
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("tabs"); s.Key(Return); s.Frames(80);
                Assert.InRange(Begins(s, x0 + 8), At(900, 0).X - 1, At(900, 0).X + 2);
                Assert.InRange(Begins(s, At(900, 0).X + 12), At(1000, 0).X - 1, At(1000, 0).X + 2);
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Calamus_picture_and_the_texts_of_a_Calamus_document_are_placed_and_the_page_saved_and_opened_again()
    {
        var dir = Drive();
        // a picture twice as wide as high: a black half, a grey half (50 %)
        var cvg = Cvg(200, 100, (0, 0, 8192, 16384, 100, Square), (8192, 0, 8192, 16384, 50, Square));
        File.WriteAllBytes(Path.Combine(dir, "sun.cvg"), cvg);
        // a Calamus document: its texts runs of Atari characters ending with $19 among what is not text, $1B and 7
        // bytes (a letter's look) in them; a run of signs and one that does not end so left out
        var cdk = new List<byte>("DMC CALAMUS DOKUMENT"u8.ToArray());
        cdk.AddRange([0, 0, 0x12, 0x34, 0, 7]);
        cdk.AddRange("Hello there,"u8.ToArray()); cdk.Add(0x0D); cdk.AddRange("world"u8.ToArray()); cdk.Add(0x19);
        cdk.AddRange([0, 0, 3]);
        cdk.Add((byte)'K'); cdk.Add(0x84); cdk.AddRange("rlek "u8.ToArray());
        cdk.AddRange([0x1B, 1, 2, 3, 4, 5, 6, 7]);
        cdk.AddRange("och fr"u8.ToArray()); cdk.Add(0x86); cdk.AddRange("gor"u8.ToArray()); cdk.Add(0x0A); cdk.AddRange("Ny rad"u8.ToArray()); cdk.Add(0x19);
        cdk.AddRange([0, 1]);
        cdk.AddRange("#{|}~@#{"u8.ToArray()); cdk.Add(0x19);
        cdk.AddRange([0]);
        cdk.AddRange("not ended here"u8.ToArray()); cdk.Add(0);
        File.WriteAllBytes(Path.Combine(dir, "letter.cdk"), [.. cdk]);
        try
        {
            using (var s = new Session(dir))
            {
                s.Place(MenuPlacePicture, "sun.cvg");                  // a new picture frame: 75 × 60 mm on, 60 × 60 mm
                s.Frames(20);
                var (bx, by) = At(906, 894); var (gx, _) = At(1192, 894); var (wx, wy) = At(1049, 682);
                Assert.Equal(0x000000u, s.Pixel(bx, by));              // the picture, as wide as the frame, in its middle
                Assert.Equal(0x6E788Eu, s.Pixel(gx, by));
                Assert.Equal(0xFFFFFFu, s.Pixel(wx, wy));              // (above it: the page)
                var (nx, ny) = At(1250, 2752);
                s.Click(nx, ny);                                        // nothing chosen: the text in a new frame
                s.Place(MenuPlaceText, "letter.cdk");
                s.SaveAs("two");
            }
            var frames = Page(Path.Combine(dir, "two.folio"));
            Assert.Equal(2, frames.Count);
            Assert.Equal((2, 750, 600, 600, 600), (frames[0].Kind, frames[0].X, frames[0].Y, frames[0].W, frames[0].H));
            Assert.Equal(cvg, frames[0].Picture);
            Assert.Equal(1, frames[1].Kind);
            Assert.Equal("Hello there, world\n\nKärlek och frågor\nNy rad", frames[1].Text);
            using (var s = new Session(dir))
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("two"); s.Key(Return); s.Frames(60);   // opened in its window
                s.Frames(20);
                var (bx, by) = At(906, 894);
                Assert.Equal(0x000000u, s.Pixel(bx, by));
                s.SaveAs("three");
            }
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "two.folio")), File.ReadAllBytes(Path.Combine(dir, "three.folio")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Write_documents_text_is_placed_its_bold_italic_and_underlined_with_it()
    {
        var dir = Drive();
        // an .n68w: N68W, version 1, width 65, the text's length, the text, a style byte for each of its bytes (1 bold,
        // 2 italic, 4 underlined; a paragraph's end its place in bits 4–5), then its page
        var text = "Dear June,\nthe radio works.\n"u8.ToArray();
        //          0123456789 0123456789012345 6
        var styles = new byte[text.Length];
        for (var i = 5; i < 9; i++) styles[i] = 1;                      // June: bold
        for (var i = 15; i < 20; i++) styles[i] = 2;                    // radio: italic
        for (var i = 21; i < 26; i++) styles[i] = 4 | 3;                // works: underlined, bold and italic
        styles[10] = 0x10; styles[27] = 0x20;                           // (in the middle, at the right: the frame's own here)
        var n68w = new List<byte>("N68W"u8.ToArray()) { 0, 1, 0, 65 };
        n68w.AddRange(BitConverter.GetBytes(text.Length).Reverse());
        n68w.AddRange(text);
        n68w.AddRange(styles);
        n68w.AddRange("PAGE"u8.ToArray()); n68w.AddRange([2, 0, 0]);
        File.WriteAllBytes(Path.Combine(dir, "letter.n68w"), [.. n68w]);
        // and one cut short, without its styles: plain
        File.WriteAllBytes(Path.Combine(dir, "short.n68w"), [.. n68w.Take(12 + text.Length)]);
        try
        {
            using (var s = new Session(dir))
            {
                var (nx, ny) = At(1250, 2752);
                s.Click(nx, ny);
                s.Place(MenuPlaceText, "letter.n68w");
                s.SaveAs("w");
                s.Place(MenuPlaceText, "short.n68w");                   // (in the frame chosen: in place of its text)
                s.SaveAs("plain");
            }
            var f = Assert.Single(Page(Path.Combine(dir, "w.folio")));
            Assert.Equal("Dear June,\nthe radio works.\n", f.Text);
            Assert.Equal("00000" + "1111" + "0" + "0" + "0000" + "22222" + "0" + "77777" + "00", f.Styles);
            Assert.Equal((0, 0), (f.Bold, f.Italic));
            var plain = Assert.Single(Page(Path.Combine(dir, "plain.folio")));
            Assert.Equal(("Dear June,\nthe radio works.\n", ""), (plain.Text, plain.Styles));
            using (var s = new Session(dir))                            // opened again and saved: the same
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("w.folio"); s.Key(Return); s.Frames(40);
                s.SaveAs("again");
            }
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "w.folio")), File.ReadAllBytes(Path.Combine(dir, "again.folio")));
        }
        finally { Directory.Delete(dir, true); }
    }

    private sealed class Computer : IClipboard
    {
        public string? Text;
        public string? GetText() => Text;
        public void SetText(string text) => Text = text;
    }

    [Fact]
    public void Cmd_with_Home_End_Up_or_Down_goes_to_the_texts_start_and_end_and_with_Shift_chooses_as_far()
    {
        const int Left = 0x50, Up = 0x52, Home = 0x4A, End = 0x4D;
        var dir = Drive();
        try
        {
            var computer = new Computer();
            using (var s = new Session(dir))
            {
                s.M.Host.HostClipboard = computer;
                s.Click(ToolText, BarY);
                var (x0, y0) = At(200, 200); var (x1, y1) = At(1900, 1500);
                s.Drag(x0, y0, x1, y1);
                s.Type("one"); s.Key(Return); s.Type("two"); s.Key(Return); s.Type("three");
                s.Key(Up); s.Key(Left);                                 // in the second of its three lines
                s.Key(Home, Cmd); s.Type("A");                          // the text's start, not the line's
                s.Key(Down); s.Key(End, Cmd); s.Type("Z");              // its end
                s.Key(Up); s.Key(Up, Cmd); s.Type("B");                 // Cmd+Up and Cmd+Down: the same
                s.Key(Down, Cmd); s.Type("Y");
                s.Key(Up); s.Key(Home);                                 // Home alone: its line's start, as before
                s.Type("-");
                s.SaveAs("ends");
                s.Key(End, Cmd);                                        // (to the end, and from the line before …)
                s.Key(Up); s.Key(Home);
                s.Key(End, Cmd, Shift); s.Frames(6);                    // … with Shift: chosen as far as the text goes
                s.Key(KeyC, Cmd); s.Frames(6);
            }
            var f = Assert.Single(Page(Path.Combine(dir, "ends.folio")));
            Assert.Equal("BAone\n-two\nthreeZY", f.Text);
            Assert.Equal("-two\nthreeZY", computer.Text);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Letters_are_chosen_with_Shift_a_drag_or_a_double_click_made_bold_or_italic_typed_over_copied_and_saved()
    {
        const int Left = 0x50, Home = 0x4A, End = 0x4D, KeyA = 0x04, KeyB = 0x05, KeyI = 0x0C, KeyX = 0x1B;
        var dir = Drive();
        try
        {
            var computer = new Computer();
            using (var s = new Session(dir))
            {
                s.M.Host.HostClipboard = computer;
                int Chosen(int x0, int y0, int x1, int y1)              // (pixels of the ground letters chosen are on)
                {
                    var n = 0;
                    for (var y = y0; y < y1; y++) for (var x = x0; x < x1; x++) if (s.Pixel(x, y) == 0x99CCFF) n++;
                    return n;
                }
                uint[] Seen(int x0, int y0, int x1, int y1)
                {
                    var seen = new List<uint>();
                    for (var y = y0; y < y1; y++) for (var x = x0; x < x1; x++) seen.Add(s.Pixel(x, y));
                    return [.. seen];
                }
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);  // (new frames' letters: 24 points)
                s.Click(ToolText, BarY);
                var (x0, y0) = At(200, 200); var (x1, y1) = At(1900, 900);
                s.Drag(x0, y0, x1, y1);
                s.Type("one two three");
                for (var i = 0; i < 6; i++) s.Key(Left);                // after "two"; with Shift back over it
                Assert.Equal(0, Chosen(x0, y0, x1, y1));
                for (var i = 0; i < 3; i++) s.Key(Left, Shift);
                s.Frames(10);
                var two = Chosen(x0, y0, x1, y1);
                Assert.InRange(two, 120, 6000);
                var before = Seen(x0, y0, x1, y1);
                s.Key(KeyB, Cmd); s.Frames(10);                         // bold: drawn so, and still chosen
                Assert.NotEqual(before, Seen(x0, y0, x1, y1));
                Assert.InRange(Chosen(x0, y0, x1, y1), 120, 6000);
                s.Key(Right); s.Frames(6);                              // Right: none chosen, the cursor after them
                Assert.Equal(0, Chosen(x0, y0, x1, y1));
                s.Type("s");                                            // typed after a bold letter: bold
                s.Key(End);
                s.Key(KeyI, Cmd); s.Type("!");                          // Italic chosen for what is typed next
                s.Key(KeyA, Cmd); s.Frames(6);                          // all of it chosen and copied
                Assert.True(Chosen(x0, y0, x1, y1) > two * 2);
                s.Key(KeyC, Cmd); s.Frames(6);
                Assert.Equal("one twos three!", computer.Text);
                s.Key(Home);
                for (var i = 0; i < 4; i++) s.Key(Right, Shift);        // "one " chosen: typed over (at the text's
                s.Type("A ");                                           // start: as its first letter is, bold)
                s.SaveAs("typed");
                for (var i = 0; i < 2; i++) s.Key(Right, Shift);        // "tw" cut
                s.Key(KeyX, Cmd); s.Frames(6);
                Assert.Equal("tw", computer.Text);
                s.SaveAs("cut");
            }
            var f = Assert.Single(Page(Path.Combine(dir, "typed.folio")));
            Assert.Equal(("A twos three!", "1111110000002", 0, 0), (f.Text, f.Styles, f.Bold, f.Italic));
            f = Assert.Single(Page(Path.Combine(dir, "cut.folio")));
            Assert.Equal(("A os three!", "11110000002"), (f.Text, f.Styles));

            using (var s = new Session(dir))                            // by the mouse: a word by a double-click, a line by a drag
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("cut.folio"); s.Key(Return); s.Frames(40);
                var (x0, y0) = At(200, 200);
                s.DoubleClick(x0 + 45, y0 + 12);                        // into it …
                s.DoubleClick(x0 + 45, y0 + 12);                        // … and the word there chosen: "three!"
                s.Menu(MenuBold);                                       // bold, from the Text menu
                s.SaveAs("word");
                s.Drag(x0 + 2, y0 + 12, x0 + 560, y0 + 14);             // the line from end to end
                s.Menu(MenuItalic);                                     // italic, all of it as its first letter was not
                s.SaveAs("mouse");
            }
            f = Assert.Single(Page(Path.Combine(dir, "word.folio")));
            Assert.Equal(("A os three!", "11110111113"), (f.Text, f.Styles));
            f = Assert.Single(Page(Path.Combine(dir, "mouse.folio")));
            Assert.Equal(("A os three!", "33332333333"), (f.Text, f.Styles));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Letters_are_underlined_a_line_under_them_from_the_runs_start_to_its_end_turned_and_along_an_arc_kept_and_printed()
    {
        const int Left = 0x50, End = 0x4D, KeyU = 0x18;
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), "66");    // laser sheets, a laser printer
        try
        {
            using (var s = new Session(dir))
            {
                bool Ink(int x, int y) { var p = s.Pixel(x, y); return ((p >> 16 & 255) + (p >> 8 & 255) + (p & 255)) < 360; }
                (int Length, int X, int Y) Longest(int x0, int y0, int x1, int y1)     // the longest row of ink there
                {
                    var best = (Length: 0, X: 0, Y: 0);
                    for (var y = y0; y < y1; y++)
                        for (int x = x0, run = 0; x < x1; x++)
                        {
                            run = Ink(x, y) ? run + 1 : 0;
                            if (run > best.Length) best = (run, x - run + 1, y);
                        }
                    return best;
                }
                int Inked(int x0, int y0, int x1, int y1)
                {
                    var n = 0;
                    for (var y = y0; y < y1; y++) for (var x = x0; x < x1; x++) if (Ink(x, y)) n++;
                    return n;
                }
                (int From, int To) Chosen(int x0, int y0, int x1, int y1)               // (the ground of the letters chosen: across)
                {
                    int from = int.MaxValue, to = 0;
                    for (var y = y0; y < y1; y++) for (var x = x0; x < x1; x++) if (s.Pixel(x, y) == 0x99CCFF) { from = Math.Min(from, x); to = Math.Max(to, x); }
                    return (from, to);
                }
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);  // (new frames' letters: 24 points)
                s.Click(ToolText, BarY);
                var (x0, y0) = At(600, 900); var (x1, y1) = At(1500, 1100);
                s.Drag(x0, y0, x1, y1);
                s.Type("one two three");
                s.Frames(10);
                Assert.InRange(Longest(x0 + 3, y0 + 3, x1 - 3, y1 - 3).Length, 2, 12);  // letters: no long row of ink
                for (var i = 0; i < 6; i++) s.Key(Left);                // after "two"; with Shift back over it
                for (var i = 0; i < 3; i++) s.Key(Left, Shift);
                s.Frames(10);
                var two = Chosen(x0, y0, x1, y1);
                Assert.InRange(two.To - two.From, 20, 60);
                s.Key(KeyU, Cmd); s.Frames(10);                         // underlined: a line under them, and no further
                s.Key(End); s.Frames(10);
                var line = Longest(x0 + 3, y0 + 3, x1 - 3, y1 - 3);
                Assert.InRange(line.Length, (two.To - two.From) * 3 / 4, two.To - two.From + 3);
                Assert.InRange(line.X, two.From - 2, two.From + 4);
                s.Key(KeyU, Cmd); s.Type("!");                          // Underline chosen for what is typed next
                s.SaveAs("typed");
                s.Key(Esc); s.Frames(10);                               // the frame chosen: all its letters, as its first is not
                s.Key(KeyU, Cmd); s.Frames(10);
                s.SaveAs("lined");
                s.Click(x1 + 60, y1 + 200); s.Frames(10);               // (none chosen: the page as it is printed)
                var all = Longest(x0 + 3, y0 + 3, x1 - 3, y1 - 3);
                Assert.InRange(all.Length, (two.To - two.From) * 3, x1 - x0);           // one line, under all of it
                var (ax0, ay0) = At(300, 500); var (ax1, ay1) = At(1800, 1500);         // turned: the line with its letters
                var level = Inked(ax0, ay0, ax1, ay1);
                s.Click(x0 + 20, y0 + 10); s.Frames(10);
                s.Menu(MenuTurnLeft); s.Frames(20);
                s.Click(x1 + 60, y1 + 200); s.Frames(10);
                Assert.InRange(Longest(ax0, ay0, ax1, ay1).Length, 2, all.Length / 3);
                Assert.InRange(Inked(ax0, ay0, ax1, ay1), level * 3 / 4, level * 4 / 3);
                s.Click(x0 + 20, y0 + 10); s.Frames(10);                // along an arch: on the arc, under each letter
                s.Menu(MenuUpright); s.Frames(20);
                s.Menu(MenuArch); s.Frames(20);
                s.SaveAs("arched");
                s.Click(x1 + 60, y1 + 200); s.Frames(10);
                var arched = Inked(ax0, ay0, ax1, ay1);
                Assert.InRange(Longest(ax0, ay0, ax1, ay1).Length, 2, all.Length / 2);
                s.Click((x0 + x1) / 2, y0 + 6); s.Frames(10);
                s.Menu(MenuUnderline); s.Frames(20);                    // the Text menu's Underline: off again
                s.SaveAs("plain");
                s.Click(x1 + 60, y1 + 200); s.Frames(10);
                Assert.InRange(Inked(ax0, ay0, ax1, ay1), arched / 3, arched * 9 / 10);
            }
            var f = Assert.Single(Page(Path.Combine(dir, "typed.folio")));
            Assert.Equal(("one two three!", "00004440000004"), (f.Text, f.Styles));
            f = Assert.Single(Page(Path.Combine(dir, "lined.folio")));
            Assert.Equal(("one two three!", "44444444444444"), (f.Text, f.Styles));
            f = Assert.Single(Page(Path.Combine(dir, "arched.folio")));
            Assert.Equal("44444444444444", f.Styles);
            f = Assert.Single(Page(Path.Combine(dir, "plain.folio")));
            Assert.Equal(("one two three!", ""), (f.Text, f.Styles));
            // printed: the line's dots with the letters' (the page saved last is the one in front when Folio starts,
            // so it is the second of the two printed)
            var lined = PrintedBands(dir, "arched"); var bare = PrintedBands(dir, "plain");
            Assert.InRange(lined.Dots, bare.Dots * 11 / 10, bare.Dots * 3);
            Assert.InRange(lined.Bands, bare.Bands, bare.Bands + 4);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Letters_are_raised_or_lowered_smaller_on_a_baseline_of_their_own_never_both_and_kept_in_the_file()
    {
        const int KeyA = 0x04;
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                // (a thin stroke is grey: any pixel that is not the paper's white counts)
                bool Ink(int x, int y) { var p = s.Pixel(x, y); return ((p >> 16 & 255) + (p >> 8 & 255) + (p & 255)) < 600; }
                // the letters there, from the left: each one's columns of ink, and its first and last row
                List<(int Left, int Right, int Top, int Bottom)> Letters(int x0, int y0, int x1, int y1)
                {
                    var found = new List<(int, int, int, int)>();
                    int left = -1, top = 0, bottom = 0, blank = 0;
                    for (var x = x0; x <= x1; x++)
                    {
                        int t = int.MaxValue, b = -1;
                        if (x < x1) for (var y = y0; y < y1; y++) if (Ink(x, y)) { t = Math.Min(t, y); b = y; }
                        if (b >= 0)
                        {
                            if (left < 0) { left = x; top = t; bottom = b; }
                            top = Math.Min(top, t); bottom = Math.Max(bottom, b); blank = 0;
                        }
                        else if (left >= 0 && ++blank >= 3) { found.Add((left, x - blank, top, bottom)); left = -1; }
                    }
                    return found;
                }
                s.Click(SizeField, BarY); s.Type("48"); s.Key(Return);  // (large letters: a pixel is little of them)
                s.Click(ToolText, BarY);
                var (x0, y0) = At(300, 600); var (x1, y1) = At(1900, 1100);
                s.Drag(x0, y0, x1, y1);
                s.Type("H H ");
                s.Menu(MenuSuper); s.Type("H");                         // raised, for what is typed next
                s.Menu(MenuSuper); s.Type(" ");                         // … and level again
                s.Menu(MenuSub); s.Type("H");                           // lowered
                s.SaveAs("lift");
                s.Key(Esc); s.Frames(10);
                s.Click(x1 + 60, y1 + 200); s.Frames(10);               // (none chosen: the page as it is printed)
                var h = Letters(x0 + 3, y0 + 3, x1 - 3, y1 - 3);
                Assert.Equal(4, h.Count);
                int Height(int i) => h[i].Bottom - h[i].Top + 1;
                Assert.InRange(Height(0), 14, 26);
                Assert.Equal((h[0].Top, h[0].Bottom), (h[1].Top, h[1].Bottom));
                Assert.InRange(Height(2), Height(0) * 50 / 100, Height(0) * 75 / 100);  // five eighths as large …
                Assert.InRange(Height(3), Height(0) * 50 / 100, Height(0) * 75 / 100);
                Assert.InRange(h[2].Right - h[2].Left, (h[0].Right - h[0].Left) * 50 / 100, (h[0].Right - h[0].Left) * 75 / 100);
                Assert.True(h[2].Top < h[0].Top && h[2].Bottom < h[0].Bottom - 4);      // … raised: above the others' tops
                Assert.True(h[3].Bottom > h[0].Bottom + 1 && h[3].Top > h[0].Top + 4);  // … lowered: under their feet
                s.Click(x0 + 20, y0 + 10); s.Frames(10);                // the frame chosen: all its letters, as its first is not
                s.Menu(MenuSuper); s.Frames(20);
                s.SaveAs("up");
                s.Menu(MenuSub); s.Frames(20);                          // lowered: no longer raised
                s.SaveAs("down");
                s.Click(x1 + 60, y1 + 200); s.Frames(10);
                var low = Letters(x0 + 3, y0 + 3, x1 - 3, y1 - 3);
                Assert.Equal(4, low.Count);                             // all small, and the line as much shorter
                Assert.InRange(low[3].Right - low[0].Left, (h[3].Right - h[0].Left) * 50 / 100, (h[3].Right - h[0].Left) * 80 / 100);
                s.Click(x0 + 20, y0 + 10); s.Frames(10);
                s.Menu(MenuSub); s.Frames(20);                          // … and level again
                s.SaveAs("level");
            }
            var f = Assert.Single(Page(Path.Combine(dir, "lift.folio")));
            Assert.Equal(("H H H H", "0000" + "8" + "0" + "@"), (f.Text, f.Styles));    // (8 raised, 16 lowered: '0' + 16 is @)
            Assert.Equal("8888888", Assert.Single(Page(Path.Combine(dir, "up.folio"))).Styles);
            Assert.Equal("@@@@@@@", Assert.Single(Page(Path.Combine(dir, "down.folio"))).Styles);
            Assert.Equal("", Assert.Single(Page(Path.Combine(dir, "level.folio"))).Styles);
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>The letters in a part of the screen, from the left: each one's columns of ink, and its first and last
    /// row (a thin stroke is grey: any pixel that is not nearly the paper's white counts).</summary>
    private static List<(int Left, int Right, int Top, int Bottom)> InkLetters(Session s, int x0, int y0, int x1, int y1)
    {
        bool Ink(int x, int y) { var p = s.Pixel(x, y); return ((p >> 16 & 255) + (p >> 8 & 255) + (p & 255)) < 600; }
        var found = new List<(int, int, int, int)>();
        int left = -1, top = 0, bottom = 0, blank = 0;
        for (var x = x0; x <= x1; x++)
        {
            int t = int.MaxValue, b = -1;
            if (x < x1) for (var y = y0; y < y1; y++) if (Ink(x, y)) { t = Math.Min(t, y); b = y; }
            if (b >= 0)
            {
                if (left < 0) { left = x; top = t; bottom = b; }
                top = Math.Min(top, t); bottom = Math.Max(bottom, b); blank = 0;
            }
            else if (left >= 0 && ++blank >= 3) { found.Add((left, x - blank, top, bottom)); left = -1; }
        }
        return found;
    }

    [Fact]
    public void Letters_have_sizes_and_fonts_of_their_own_a_line_as_tall_as_its_largest_letter_and_they_are_kept_in_the_file()
    {
        const int KeyA = 0x04, Left = 0x50, End = 0x4D, Home = 0x4A;
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                s.Click(SizeField, BarY); s.Type("24"); s.Key(Return);
                s.Click(ToolText, BarY);
                var (x0, y0) = At(300, 600); var (x1, y1) = At(1900, 1500);
                s.Drag(x0, y0, x1, y1);
                s.Type("H  H"); s.Key(Return); s.Type("H  H");          // (two spaces: the letters well apart)
                s.Key(Esc); s.Frames(10); s.Click(x1 + 60, y1 + 200); s.Frames(10);
                // Two lines of letters all alike: the second line's are a line under the first's
                var first0 = InkLetters(s, x0 + 3, y0 + 3, x1 - 3, y0 + 19);
                Assert.Equal(2, first0.Count);
                int tall = first0[0].Bottom - first0[0].Top + 1;                         // an H of 24 points, the page seen small
                Assert.InRange(tall, 7, 13);
                var second0 = InkLetters(s, x0 + 3, first0[0].Bottom + 2, x1 - 3, y1 - 3);
                Assert.Equal(2, second0.Count);
                int pitch = second0[0].Top - first0[0].Top;
                Assert.InRange(pitch, tall + 2, tall * 2 + 2);

                // The second H of the first line, alone, twice as large: it stands on the line the first does, the
                // line is as tall as it is (the small one that much further down in it), and the next line comes
                // as much further down the page
                s.DoubleClick(x0 + 20, y0 + 10); s.Frames(10);                           // typed in again, in its first line
                s.Key(End); s.Key(Left, Shift); s.Frames(6);
                s.Click(SizeField, BarY); s.Type("48"); s.Key(Return); s.Frames(20);
                s.SaveAs("large");
                s.Key(Esc); s.Frames(10); s.Click(x1 + 60, y1 + 200); s.Frames(10);
                var first = InkLetters(s, x0 + 3, y0 + 3, x1 - 3, y0 + 3 + tall * 3);    // the first line alone
                Assert.Equal(2, first.Count);
                int small = first[0].Bottom - first[0].Top + 1, large = first[1].Bottom - first[1].Top + 1;
                Assert.InRange(small, tall - 1, tall + 1);
                Assert.InRange(large, small * 17 / 10, small * 23 / 10);
                Assert.InRange(first[1].Bottom - first[0].Bottom, -1, 1);               // one baseline
                Assert.InRange(first[0].Top - first0[0].Top, tall - 1, pitch + 2);      // (about a small line further down)
                var second = InkLetters(s, x0 + 3, first[1].Bottom + 2, x1 - 3, y1 - 3);
                Assert.Equal(2, second.Count);
                Assert.InRange(second[0].Bottom - second[0].Top + 1, tall - 1, tall + 1);
                Assert.InRange(second[0].Top - second0[0].Top, pitch - 2, pitch + 2);   // the first line is as tall as two were

                // A font of its own: the second line's first H in Sans; and what is typed next, small, after it
                s.DoubleClick(x0 + 20, y0 + 10); s.Frames(10);
                s.Key(Down); s.Key(Home); s.Key(Right, Shift); s.Frames(6);
                s.Font(1); s.Frames(10);
                s.SaveAs("sans");
                s.Key(End); s.Frames(6);
                s.Click(SizeField, BarY); s.Type("12"); s.Key(Return); s.Frames(10);
                s.Type("h");
                s.SaveAs("typed");
                // The frame's own size changed: its own letters follow, and the Sans one (which has the frame's size);
                // the large one and the small one keep theirs
                s.Key(Esc); s.Frames(10); s.Click(x0 + 20, y0 + 10); s.Frames(10);       // (the frame chosen, not typed in)
                s.Click(SizeField, BarY); s.Type("30"); s.Key(Return); s.Frames(20);
                s.SaveAs("frame");
                // All of them the frame's size again: the sizes of their own are gone, the font is not
                s.DoubleClick(x0 + 20, y0 + 10); s.Frames(10); s.Key(KeyA, Cmd); s.Frames(6);
                s.Click(SizeField, BarY); s.Type("30"); s.Key(Return); s.Frames(20);
                s.SaveAs("level");
                s.Key(KeyZ, Cmd); s.Frames(30);                                         // … and undone
                s.SaveAs("undone");
            }
            var f = Assert.Single(Page(Path.Combine(dir, "large.folio")));
            Assert.Equal(("H  H\nH  H", 24, "000100000", "0/48"), (f.Text, f.Pt, f.LookOf, f.Looks));
            f = Assert.Single(Page(Path.Combine(dir, "sans.folio")));
            Assert.Equal(("000102000", "0/48 2/0"), (f.LookOf, f.Looks));                  // (a font's family + 1: Sans is 2; its size the frame's)
            f = Assert.Single(Page(Path.Combine(dir, "typed.folio")));
            Assert.Equal(("H  H\nH  Hh", "0001020003", "0/48 2/0 0/12", "0000000000"), (f.Text, f.LookOf, f.Looks, f.Plain));
            f = Assert.Single(Page(Path.Combine(dir, "frame.folio")));
            Assert.Equal((30, "0001020003", "0/48 2/0 0/12"), (f.Pt, f.LookOf, f.Looks));
            f = Assert.Single(Page(Path.Combine(dir, "level.folio")));
            Assert.Equal((30, "0000020000", "2/0"), (f.Pt, f.LookOf, f.Looks));
            f = Assert.Single(Page(Path.Combine(dir, "undone.folio")));
            Assert.Equal((30, "0001020003", "0/48 2/0 0/12"), (f.Pt, f.LookOf, f.Looks));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_pages_are_shown_in_small_at_the_right_and_one_is_gone_to_by_a_click()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "three.folio"), Make(3, [],
            new Frame(1, 0, 0, 0, 150, 150, 1800, 1000, 11, Story, [], Page: 0),
            new Frame(2, 0, 0, 0, 150, 1500, 900, 900, 12, "", Cvg(200, 100, (0, 0, 16384, 16384, 100, Square)), Page: 1),
            new Frame(1, 0, 0, 0, 1050, 150, 900, 2600, 11, Story, [], Page: 2),
            new Frame(4, 0, 0, 0, 150, 2700, 1800, 120, 0, "", [], Page: 1)));   // (a line: its dots)
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("three"); s.Key(Return); s.Frames(150);
            const int Left = 65 + 1180 - 92 + (92 - 56) / 2, Top = 71 + 34 + 16 + 8;  // the first small page
            const int Per = 79 + 22;
            Assert.Equal(0xFFFFFFu, s.Pixel(Left + 50, Top + 70));      // three pages, white
            Assert.Equal(0xFFFFFFu, s.Pixel(Left + 50, Top + Per + 70));
            Assert.Equal(0xFFFFFFu, s.Pixel(Left + 50, Top + 2 * Per + 70));
            Assert.NotEqual(0xFFFFFFu, s.Pixel(Left + 10, Top + Per + 50));   // the second's picture, grey
            Assert.Equal(0xFFFFFFu, s.Pixel(Left + 10, Top + 2 * Per + 50));  // the third's text at the right only
            s.Click(Left + 28, Top + 2 * Per + 40);                     // the third gone to
            s.Frames(200);
            var (tx, ty) = At(1100, 300); var (ux, uy) = At(1900, 2700);
            Assert.InRange(Ink(s, tx, ty, ux, uy), 50, 200000);         // its text, on the page
            var (lx, ly) = At(150, 300); var (mx, my) = At(950, 1000);
            Assert.Equal(0, Ink(s, lx, ly, mx, my));                    // (nothing at its left)
        }
        finally { Directory.Delete(dir, true); }
    }

    private const string Story = "The valley lies still under the snow, and the river has frozen from the mill to the bridge. " +
        "In the evenings the lamps are lit one by one along the road, and the children skate until they are called in. ";

    [Fact]
    public void A_text_runs_on_in_columns_and_into_the_frame_on_the_next_page_numbered_on_every_page_and_printed()
    {
        var dir = Drive();
        var text = string.Concat(Enumerable.Repeat(Story, 30));
        File.WriteAllBytes(Path.Combine(dir, "winter.folio"), Make(2, [150 | 0x8000],
            new Frame(1, 0, 0, 0, 150, 150, 1800, 1000, 11, text, [], Page: 0, Next: 2, Cols: 2),
            new Frame(1, 0, 0, 0, 150, 150, 1800, 1000, 11, "", [], Page: 1),
            new Frame(1, 1, 0, 1, 150, 2800, 1800, 100, 9, "Page \u0001", [], Page: 255)));
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("winter"); s.Key(Return); s.Frames(150);
            var (l, t) = At(150, 150); var (r, b) = At(1950, 1150); var (m, _) = At(1050, 0);
            Assert.InRange(Ink(s, l, t, m - 4, b), 2000, 60000);       // both columns full
            Assert.InRange(Ink(s, m + 4, t, r, b), 2000, 60000);
            var (fl, ft) = At(150, 2800); var (fr, fb) = At(1950, 2900);
            var footer = Ink(s, fl, ft, fr, fb);                        // the page number, on this page
            Assert.InRange(footer, 10, 3000);
            s.Key(PageDown); s.Frames(120);
            Assert.InRange(Ink(s, l, t, r, b), 500, 60000);            // the rest on the next page
            Assert.InRange(Ink(s, fl, ft, fr, fb), 10, 3000);          // and its number
            s.Print();
            var outs = Path.Combine(dir, "Printouts");
            for (var i = 0; i < 400 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "*.prn").Any()); i++) s.Frames(10);
            var prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "winter*.prn")));
            int pages = 0, bands = 0, other = 0;                        // two pages struck as graphics, 240 columns an inch
            for (var i = 0; i < prn.Length;)
                if (prn[i] == 27 && prn[i + 1] == '*') { Assert.Equal(3, prn[i + 2]); bands++; i += 5 + (prn[i + 3] | (prn[i + 4] << 8)); }
                else if (prn[i] == 27 && prn[i + 1] == 'J') i += 3;
                else if (prn[i] == 27 && prn[i + 1] == '@') i += 2;
                else if (prn[i] == 12) { pages++; i++; }
                else if (prn[i] == 13) i++;
                else { other++; i++; }
            Assert.Equal((2, 0), (pages, other));
            Assert.InRange(bands, 50, 2000);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Frames_are_linked_put_on_every_page_numbered_a_page_added_and_a_guide_drawn()
    {
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                var (ax, ay) = At(200, 200); var (bx, by) = At(1000, 1000);
                var (cx, cy) = At(1100, 200); var (dx, dy) = At(1900, 1000);
                s.Click(ToolText, BarY); s.Drag(ax, ay, bx, by);       // two text frames, the first in two columns
                s.Type(string.Concat(Enumerable.Repeat(Story, 12)));
                s.Key(Esc);
                s.Click(Cols2, BarY);
                s.Click(ToolText, BarY); s.Drag(cx, cy, dx, dy);
                s.Key(Esc);
                s.Click(ax + 20, ay + 20);                              // the first chosen, its text on in the second
                s.Menu(MenuLink); s.Click(cx + 20, cy + 20);
                s.Frames(60);
                Assert.InRange(Ink(s, cx, cy, dx, dy), 500, 60000);
                var (ex, ey) = At(200, 2800); var (fx, fy) = At(1900, 2900);
                s.Click(ToolText, BarY); s.Drag(ex, ey, fx, fy);       // a foot on every page, its number
                s.Type("Page ");
                s.Menu(MenuPageNumber);
                s.Type(" ");
                s.Menu(MenuPageRoman);                                  // and in Roman numerals
                s.Key(Esc);
                s.Menu(MenuEvery);
                s.Drag(300, 113, 300, At(0, 500).Y);                    // a guide from the top ruler, 50 mm down
                s.Menu(MenuNewPage);
                s.Frames(60);
                Assert.InRange(Ink(s, ex, ey, fx, fy), 10, 3000);       // the foot on the new page too
                s.SaveAs("linked");
            }
            var doc = Read(Path.Combine(dir, "linked.folio"));
            Assert.Equal(2, doc.Pages);
            Assert.Equal([500], doc.Guides);
            Assert.Equal(3, doc.Frames.Count);
            Assert.Equal((0, 2, 2), (doc.Frames[0].Page, doc.Frames[0].Next, doc.Frames[0].Cols));
            Assert.Equal((0, 0, 2), (doc.Frames[1].Page, doc.Frames[1].Next, doc.Frames[1].Cols));   // (new ones as the last)
            Assert.Equal(255, doc.Frames[2].Page);
            Assert.Equal("Page \u0001 \u0002", doc.Frames[2].Text);
            Assert.Equal("", doc.Frames[1].Text);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Letters_styles_go_with_their_text_as_frames_are_linked_unlinked_and_copied()
    {
        var dir = Drive();
        // two text frames, the first with room for one line, each with letters of a style of their own
        File.WriteAllBytes(Path.Combine(dir, "two.folio"), Make(1, [],
            new Frame(1, 0, 0, 0, 200, 200, 800, 60, 12, "ab", [], Styles: "10"),
            new Frame(1, 0, 0, 0, 200, 600, 800, 400, 12, "cd", [], Styles: "03")));
        try
        {
            using (var s = new Session(dir))
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("two"); s.Key(Return); s.Frames(60);
                var (ax, ay) = At(200, 200); var (bx, by) = At(200, 600);
                s.Click(ax + 30, ay + 5);                               // the first chosen, its text on in the second:
                s.Menu(MenuLink); s.Click(bx + 30, by + 30); s.Frames(30);   // the second's after it, a paragraph on
                s.SaveAs("linked");
                s.Click(ax + 30, ay + 5);
                s.Menu(MenuUnlink); s.Frames(30);                       // what was in the second stays there
                s.SaveAs("unlinked");
                s.Click(bx + 30, by + 30);                              // the second copied and pasted
                s.Key(KeyC, Cmd); s.Key(KeyV, Cmd); s.Frames(20);
                s.SaveAs("copied");
            }
            var linked = Page(Path.Combine(dir, "linked.folio"));
            Assert.Equal(("ab\ncd", "10003", 2), (linked[0].Text, linked[0].Styles, linked[0].Next));
            Assert.Equal(("", ""), (linked[1].Text, linked[1].Styles));
            var unlinked = Page(Path.Combine(dir, "unlinked.folio"));
            Assert.Equal(("ab\n", "100", 0), (unlinked[0].Text, unlinked[0].Styles, unlinked[0].Next));
            Assert.Equal(("cd", "03"), (unlinked[1].Text, unlinked[1].Styles));
            var copied = Page(Path.Combine(dir, "copied.folio"));
            Assert.Equal(3, copied.Count);
            Assert.Equal(("cd", "03", 250, 650), (copied[2].Text, copied[2].Styles, copied[2].X, copied[2].Y));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_frame_on_the_right_hand_pages_is_on_1_and_3_one_on_the_left_hand_on_2()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "book.folio"), Make(3, [],
            new Frame(1, 0, 1, 0, 1200, 2700, 700, 200, 24, "RIGHT", [], Page: 253),
            new Frame(1, 0, 1, 0, 150, 2700, 700, 200, 24, "LEFT", [], Page: 254)));
        var (rx, ry) = At(1200, 2700); var (rx2, ry2) = At(1900, 2900);
        var (lx, ly) = At(150, 2700); var (lx2, ly2) = At(850, 2900);
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("book"); s.Key(Return); s.Frames(120);
            Assert.True(Ink(s, rx, ry, rx2, ry2) > 20, "page 1: its right-hand foot");
            Assert.True(Ink(s, lx, ly, lx2, ly2) < 5, "page 1: no left-hand foot");
            s.Key(PageDown); s.Frames(120);
            Assert.True(Ink(s, rx, ry, rx2, ry2) < 5, "page 2: no right-hand foot");
            Assert.True(Ink(s, lx, ly, lx2, ly2) > 20, "page 2: its left-hand foot");
            s.Key(PageDown); s.Frames(120);
            Assert.True(Ink(s, rx, ry, rx2, ry2) > 20, "page 3: the right-hand again");
            Assert.True(Ink(s, lx, ly, lx2, ly2) < 5, "page 3: no left-hand foot");
        }
        finally { Directory.Delete(dir, true); }
    }

    // Page Setup's sheet, in the window's middle (its contents 1180 × 602 from 65, 71): a row's choices
    private static (int X, int Y) SetupPaper(int i) => (539 + 56 * i + 28, 333);
    private static (int X, int Y) SetupLying(int i) => (539 + 84 * i + 42, 363);
    private static (int X, int Y) SetupDots(int i) => (539 + 56 * i + 28, 393);

    /// <summary>A printout's bytes sorted: how many bands of each of ESC *'s ways, its pages, what ESC J fed, and what it
    /// begins with.</summary>
    private static (Dictionary<int, int> Bands, int Pages, List<int> Fed, byte[] Start) Printout(byte[] prn)
    {
        var bands = new Dictionary<int, int>(); var fed = new List<int>(); var pages = 0;
        for (var i = 0; i < prn.Length;)
            if (prn[i] == 27 && prn[i + 1] == '*') { bands[prn[i + 2]] = bands.GetValueOrDefault(prn[i + 2]) + 1; i += 5 + (prn[i + 3] | (prn[i + 4] << 8)); }
            else if (prn[i] == 27 && prn[i + 1] == 'J') { fed.Add(prn[i + 2]); i += 3; }
            else if (prn[i] == 27 && (prn[i + 1] == '+' || prn[i + 1] == '~')) i += 3;
            else if (prn[i] == 27 && prn[i + 1] == '@') i += 2;
            else { if (prn[i] == 12) pages++; i++; }
        return (bands, pages, fed, prn[..Math.Min(prn.Length, 5)]);
    }

    private static byte[] Printed(Session s, string dir, string name)
    {
        var outs = Path.Combine(dir, "Printouts");
        for (var i = 0; i < 400 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, name + "*.prn").Any()); i++) s.Frames(10);
        return File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, name + "*.prn")));
    }

    [Fact]
    public void Page_Setup_gives_the_page_another_paper_lying_kept_with_it_and_printed_sideways_at_the_dots_an_inch_chosen()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "sheet.folio"), Make(1, [],
            new Frame(1, 0, 0, 0, 1500, 2300, 500, 600, 12, "Low on an upright page.", []),
            new Frame(3, 0, 0, 0, 200, 200, 600, 400, 12, "", [])));
        try
        {
            using (var s = new Session(dir))
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("sheet"); s.Key(Return); s.Frames(150);
                s.Menu(MenuSetup);                                      // A5, lying, 72 dots an inch: taken with Return
                var (px, py) = SetupPaper(2); s.Click(px, py);
                var (lx, ly) = SetupLying(1); s.Click(lx, ly);
                var (dx, dy) = SetupDots(0); s.Click(dx, dy);
                s.Key(Return); s.Frames(30);
                s.SaveAs("lying");
                var doc = Read(Path.Combine(dir, "lying.folio"));
                Assert.Equal((2, 1, 0), (doc.Paper, doc.Landscape, doc.Dpi));
                var low = doc.Frames[0];                                // its frames kept on the page: 210 × 148 mm now
                Assert.True(low.X + low.W <= 2100 && low.Y + low.H <= 1480, $"{low.X} {low.Y} {low.W} {low.H}");
                Assert.Equal((200, 200, 600, 400), (doc.Frames[1].X, doc.Frames[1].Y, doc.Frames[1].W, doc.Frames[1].H));
                s.Print();
                var (bands, pages, fed, start) = Printout(Printed(s, dir, "lying"));
                Assert.Equal(new byte[] { 27, (byte)'~', 1, 27, (byte)'@' }, start);     // its pages lie: laid out sideways
                Assert.Equal(1, pages);
                Assert.Equal([5], bands.Keys);                          // 72 columns an inch, a pass a band
                Assert.All(fed, f => Assert.Equal(24, f));              // … the paper on 8 rows of them
                s.Key(KeyZ, Cmd); s.Frames(20);                         // undone: A4, upright again
                s.SaveAs("back");
                var back = Read(Path.Combine(dir, "back.folio"));
                Assert.Equal((0, 0, 2), (back.Paper, back.Landscape, back.Dpi));
                Assert.Equal((1500, 2300), (back.Frames[0].X, back.Frames[0].Y));
            }
            using (var s = new Session(dir))                           // opened again: lying, as it was saved
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("lying"); s.Key(Return); s.Frames(150);
                s.SaveAs("again");
                Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "lying.folio")), File.ReadAllBytes(Path.Combine(dir, "again.folio")));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Print_asks_for_the_printer_the_pages_and_the_copies_and_the_printer_chosen_is_the_Printers_too()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "two.folio"), Make(2, [],
            new Frame(1, 0, 0, 0, 200, 200, 1600, 400, 24, "The first page.", []),
            new Frame(1, 0, 0, 0, 200, 200, 1600, 400, 24, "The second page.", [], Page: 1)));
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("two"); s.Key(Return); s.Frames(150);
            s.Key(KeyP, Cmd); s.Frames(10);
            s.Key(Esc); s.Frames(30);                                   // Esc: nothing printed
            Assert.False(Directory.Exists(Path.Combine(dir, "Printouts")) && Directory.EnumerateFiles(Path.Combine(dir, "Printouts")).Any());
            s.Menu(MenuPrint); s.Frames(10);                            // NovaOS's sheet, told its pages and the one shown
            var (px, py) = PrintSheet.Printer(s.M); s.Click(px, py);   // the printers' list down: the laser printer,
            var (rx, ry) = PrintSheet.PrinterRow(s.M, 2); s.Click(rx, ry);
            var (fx, fy) = PrintSheet.FromMore(s.M, shown: true); s.Click(fx, fy);   // from page 2 (to 2), twice
            var (cx, cy) = PrintSheet.CopiesMore(s.M); s.Click(cx, cy);
            s.Key(Return);
            var (bands, pages, _, start) = Printout(Printed(s, dir, "two"));
            Assert.Equal([30], bands.Keys);                             // a laser printer's own graphics
            Assert.Equal(2, pages);
            Assert.Equal(new byte[] { 27, (byte)'@' }, start[..2]);    // (upright: as the printer is set)
            Assert.Equal("66", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")).Trim());   // a laser printer, its sheets
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Calamus_font_is_added_from_the_bars_menu_kept_in_system_fonts_and_with_the_page()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "DEMO__50.CFN"), CalamusFontTests.Demo());
        File.WriteAllBytes(Path.Combine(dir, "DEMO_100.CFN"), CalamusFontTests.Demo());   // (its bold, by Calamus's names)
        try
        {
            var (x0, y0) = At(160, 170); var (x1, y1) = At(1940, 800);
            int serif, demo;
            using (var s = new Session(dir))
            {
                s.Click(ToolText, BarY);
                s.Drag(x0, y0, x1, y1);
                s.Click(SizeField, BarY); s.Key(Backspace); s.Key(Backspace); s.Type("48"); s.Key(Return);
                s.Type("xxxx"); s.Key(Esc); s.Frames(20);
                serif = Ink(s, x0, y0, x1, y1);
                s.Font(2, add: true);                                   // Add Calamus Font...: its file, in the sheet
                s.Type("DEMO__50"); s.Key(Return); s.Frames(80);
                Assert.Equal(["Demo 50.n68o", "Demo 50_bold.n68o", "sans.n68o", "sans_bold.n68o", "serif.n68o", "serif_bold.n68o"],
                    Directory.GetFiles(Path.Combine(dir, "system", "fonts")).Select(Path.GetFileName).Order(StringComparer.Ordinal));
                foreach (var f in new[] { "Demo 50.n68o", "Demo 50_bold.n68o" })
                    Assert.Equal("N68O", Encoding.ASCII.GetString(File.ReadAllBytes(Path.Combine(dir, "system", "fonts", f)), 0, 4));
                demo = Ink(s, x0, y0, x1, y1);                          // its x is a filled square: other ink than Serif's
                Assert.True(demo > 100 && demo != serif, $"{serif} {demo}");
                s.SaveAs("fonted");
                var doc = Read(Path.Combine(dir, "fonted.folio"));
                Assert.Equal(2, doc.Frames[0].Font);                    // the first of the page's own fonts
                Assert.Equal("Demo 50", doc.Fonts![0]);
                s.Font(0); s.Frames(20);                                // Serif again, and the font from the menu's list
                Assert.Equal(serif, Ink(s, x0, y0, x1, y1));
                s.Font(2); s.Frames(20);
                Assert.Equal(demo, Ink(s, x0, y0, x1, y1));
            }
            using (var s = new Session(dir))                           // opened again: its font read with it
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("fonted"); s.Key(Return); s.Frames(150);
                Assert.Equal(demo, Ink(s, x0, y0, x1, y1));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_frame_drawn_is_not_sized_on_by_a_press_on_the_bar_with_the_pointer_still_moving()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var (x0, y0) = At(400, 400); var (x1, y1) = At(1400, 900);
            s.Click(ToolText, BarY);
            s.Drag(x0, y0, x1, y1);
            s.Type("Here"); s.Key(Esc); s.Frames(10);
            s.M.Input.MouseMove(ToolBox, BarY); s.M.Input.MouseButton(0, true); s.Frames(6);   // (the pointer and the button at once)
            s.M.Input.MouseButton(0, false); s.Frames(10);
            s.Click(65 + 20, BarY);                                     // (the pointer tool again)
            s.SaveAs("kept");
            var f = Assert.Single(Page(Path.Combine(dir, "kept.folio")));
            Assert.Equal((400, 400, 1000, 500), (f.X, f.Y, f.W, f.H));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void On_a_laser_printer_the_page_is_printed_at_300_dots_an_inch_in_its_own_graphics()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), "66");    // laser sheets, a laser printer
        File.WriteAllBytes(Path.Combine(dir, "sheet.folio"), Make(1, [],
            new Frame(1, 0, 0, 3, 150, 150, 1800, 1200, 11, string.Concat(Enumerable.Repeat(Story, 8)), [], Cols: 2),
            new Frame(2, 0, 0, 0, 150, 1500, 600, 600, 12, "", Cvg(200, 100, (0, 0, 8192, 16384, 100, Square), (8192, 0, 8192, 16384, 50, Square)))));
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("sheet"); s.Key(Return); s.Frames(150);
            s.Print();
            var outs = Path.Combine(dir, "Printouts");
            for (var i = 0; i < 400 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "*.prn").Any()); i++) s.Frames(10);
            var prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "sheet*.prn")));
            int pages = 0, bands = 0, fed = 0, dots = 0, other = 0;
            for (var i = 0; i < prn.Length;)
                if (prn[i] == 27 && prn[i + 1] == '*')
                {
                    Assert.Equal(30, prn[i + 2]);                       // its own graphics, 300 an inch
                    var n = prn[i + 3] | (prn[i + 4] << 8);
                    Assert.InRange(n, 140, 139 + 2121);                 // in the middle of its 8 inches
                    for (var c = 0; c < n; c++) dots += System.Numerics.BitOperations.PopCount(prn[i + 5 + c]);
                    bands++; i += 5 + n;
                }
                else if (prn[i] == 27 && prn[i + 1] == '+') { fed += prn[i + 2]; i += 3; }
                else if (prn[i] == 27 && prn[i + 1] == '@') i += 2;
                else if (prn[i] == 12) { pages++; i++; }
                else if (prn[i] == 13) i++;
                else { other++; i++; }
            Assert.Equal((1, 0), (pages, other));
            Assert.InRange(bands, 100, 375);                            // bands of 8 rows, the empty ones only fed
            Assert.InRange(fed, 1500, 3000);                            // (the page down to its last ink, 10 inches at most)
            Assert.InRange(dots, 100_000, 2_000_000);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Rectangles_and_lines_are_drawn_in_colours_undone_redone_copied_and_pasted()
    {
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                var (ax, ay) = At(200, 200); var (bx, by) = At(1000, 800);
                s.Click(ToolBox, BarY); s.Drag(ax, ay, bx, by);        // a rectangle: light grey, 1 point
                s.Click(FillSwatch, BarY); s.Click(Swatch(false, 9), SwatchY);    // blue
                s.Click(InkSwatch, BarY); s.Click(Swatch(true, 5), SwatchY);      // its lines red
                s.Click(Lw2, BarY);                                     // 2 points
                s.Frames(30);
                var (mx, my) = At(600, 500);
                Assert.Equal(0x0066BFu, s.Pixel(mx, my));               // blue within
                Assert.Equal(0xCC0000u, s.Pixel(mx, ay));               // red at its top
                var (cx, cy) = At(1200, 1000); var (dx, _) = At(1900, 1000);
                s.Click(ToolLine, BarY); s.Drag(cx, cy, dx, cy + 2);   // a line across, nearly: made straight
                s.Frames(30);
                Assert.Equal(0xCC0000u, s.Pixel((cx + dx) / 2, cy));   // (in the ink chosen last)
                s.Key(KeyZ, Cmd); s.Frames(120);                        // the line gone
                Assert.Equal(0xFFFFFFu, s.Pixel((cx + dx) / 2, cy));
                s.Key(KeyZ, Cmd); s.Frames(120);                        // the lines black, 1 point again
                s.Key(KeyZ, Shift, Cmd); s.Frames(120);                 // and back
                s.Key(KeyZ, Shift, Cmd); s.Frames(120);
                Assert.Equal(0xCC0000u, s.Pixel((cx + dx) / 2, cy));
                s.Click(mx, my); s.Key(KeyC, Cmd); s.Key(KeyV, Cmd);   // the rectangle copied, pasted 5 mm on
                s.Frames(60);
                s.SaveAs("shapes");
            }
            var doc = Read(Path.Combine(dir, "shapes.folio"));
            Assert.Equal(3, doc.Frames.Count);
            var box = doc.Frames[0]; var line = doc.Frames[1]; var copy = doc.Frames[2];
            Assert.Equal((3, 200, 200, 800, 600), (box.Kind, box.X, box.Y, box.W, box.H));
            Assert.Equal((4, 1200, 1000, 700, 0), (line.Kind, line.X, line.Y, line.W, line.H));
            Assert.Equal((3, 250, 250, 800, 600), (copy.Kind, copy.X, copy.Y, copy.W, copy.H));
            var b = File.ReadAllBytes(Path.Combine(dir, "shapes.folio"));
            int Look(int frame, int field) => b[Frames0 + frame * Record + field];
            Assert.Equal((10, 5, 8), (Look(0, 24), Look(0, 25), Look(0, 26)));   // blue + 1, red, 2 points in quarters
            Assert.Equal((0, 5, 8), (Look(1, 24), Look(1, 25), Look(1, 26)));
            Assert.Equal((10, 5, 8), (Look(2, 24), Look(2, 25), Look(2, 26)));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_greys_are_offered_from_black_to_white_and_the_four_between_the_old_three_are_drawn_and_kept()
    {
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                var (ax, ay) = At(200, 200); var (bx, by) = At(1000, 800);
                s.Click(ToolBox, BarY); s.Drag(ax, ay, bx, by);
                s.Click(FillSwatch, BarY); s.Frames(10);                // the colours open: none, then black … white, then the others
                uint[] greys = [0x000000, 0x181820, 0x282C3C, 0x666680, 0x6E788E, 0x96A0B4, 0xBAC2D2, 0xD6DAE4, 0xFFFFFF, 0xCC0000];
                for (var i = 0; i < greys.Length; i++) Assert.Equal(greys[i], s.Pixel(Swatch(false, Offered[i]), SwatchY));
                var (mx, my) = At(600, 500);
                foreach (var (colour, seen) in new[] { (14, 0x181820u), (11, 0xD6DAE4u), (12, 0x96A0B4u), (13, 0x666680u) })
                {
                    if (colour != 14) s.Click(FillSwatch, BarY);
                    s.Click(Swatch(false, colour), SwatchY); s.Frames(30);
                    Assert.Equal(seen, s.Pixel(mx, my));                // charcoal, pale, silver, slate: its ground
                }
                s.Click(InkSwatch, BarY); s.Click(Swatch(true, 14), SwatchY); s.Frames(30);     // its lines charcoal
                s.SaveAs("greys");
            }
            var b = File.ReadAllBytes(Path.Combine(dir, "greys.folio"));
            Assert.Equal((14, 14), (b[Frames0 + 24], b[Frames0 + 25]));         // slate + 1, charcoal
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Each_grey_from_the_palest_to_black_is_printed_darker_than_the_one_before()
    {
        // A rectangle, 80 by 60 mm, its ground each grey in turn: pale, light, silver, grey, slate, dark, charcoal, black
        // (a drive each: a document opened over one with a file goes to a window of its own)
        int[] greys = [11, 3, 12, 2, 13, 1, 14, 0];
        var dots = new List<int>();
        foreach (var grey in greys)
        {
            var dir = Drive();
            File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), "66");    // laser sheets, a laser printer
            try
            {
                using (var s = new Session(dir))
                {
                    var (ax, ay) = At(200, 200); var (bx, by) = At(1000, 800);
                    s.Click(ToolBox, BarY); s.Drag(ax, ay, bx, by);
                    s.Click(FillSwatch, BarY); s.Click(Swatch(false, grey), SwatchY); s.Frames(20);
                    s.SaveAs("shade");
                }
                dots.Add(PrintedBands(dir, "shade").Dots);
            }
            finally { Directory.Delete(dir, true); }
        }
        Assert.True(dots[0] > 2000, string.Join(" ", dots));            // (the palest: seen)
        for (var i = 1; i < dots.Count; i++) Assert.True(dots[i] > dots[i - 1] * 21 / 20, string.Join(" ", dots));
    }

    // A printout's dots (ESC * 30) counted for each ink they were sent in (ESC r), and how often the sheet was
    // taken back to its top (ESC <)
    private static (Dictionary<int, int> Dots, int Tops) Toners(byte[] prn)
    {
        var dots = new Dictionary<int, int>();
        int ink = -1, tops = 0;
        for (var i = 0; i < prn.Length;)
            if (prn[i] == 27 && prn[i + 1] == '*')
            {
                var n = prn[i + 3] | (prn[i + 4] << 8);
                var sum = 0;
                for (var c = 0; c < n; c++) sum += System.Numerics.BitOperations.PopCount(prn[i + 5 + c]);
                dots[ink] = dots.GetValueOrDefault(ink) + sum;
                i += 5 + n;
            }
            else if (prn[i] == 27 && prn[i + 1] == 'r') { ink = prn[i + 2]; i += 3; }
            else if (prn[i] == 27 && prn[i + 1] == '<') { tops++; i += 2; }
            else if (prn[i] == 27 && prn[i + 1] == '+') i += 3;
            else if (prn[i] == 27 && prn[i + 1] == '@') i += 2;
            else i++;
        return (dots, tops);
    }

    [Fact]
    public void A_colour_laser_printer_prints_a_page_a_toner_at_a_time_and_a_page_without_colours_in_black_alone()
    {
        // A rectangle, 80 by 60 mm, its ground red, with a line of black letters under it; and one whose ground is grey
        // (a drive each: a document opened over one with a file goes to a window of its own)
        byte[] Printed(int colour, bool letters, string cfg)
        {
            var dir = Drive();
            File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), cfg);
            try
            {
                using (var s = new Session(dir))
                {
                    var (ax, ay) = At(200, 200); var (bx, by) = At(1000, 800);
                    s.Click(ToolBox, BarY); s.Drag(ax, ay, bx, by);
                    s.Click(FillSwatch, BarY); s.Click(Swatch(false, colour), SwatchY); s.Frames(20);
                    if (letters)
                    {
                        var (tx, ty) = At(200, 1000); var (ux, uy) = At(1400, 1200);
                        s.Click(ToolText, BarY); s.Drag(tx, ty, ux, uy);
                        s.Type("Black letters"); s.Key(Esc); s.Frames(10);
                    }
                    s.SaveAs("page");
                }
                using var p = new Session(dir);
                p.Key(KeyO, Cmd); p.Frames(10); p.Type("page"); p.Key(Return); p.Frames(150);
                p.Print();
                var outs = Path.Combine(dir, "Printouts");
                for (var i = 0; i < 600 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "page*.prn").Any()); i++) p.Frames(10);
                return File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "page*.prn")));
            }
            finally { Directory.Delete(dir, true); }
        }

        // 98: laser sheets, the colour laser printer (PRN_COLOUR)
        var red = Printed(5, true, "98");
        var (dots, tops) = Toners(red);
        Assert.Equal(3, tops);                                          // black, then cyan, magenta and yellow from the sheet's top
        Assert.True(dots.GetValueOrDefault(1) > 100_000, string.Join(" ", dots));           // magenta and yellow: most of the rectangle's dots
        Assert.InRange(dots.GetValueOrDefault(4), dots[1] * 9 / 10, dots[1] * 11 / 10);
        Assert.Equal(0, dots.GetValueOrDefault(2));                     // no cyan in red
        Assert.True(dots.GetValueOrDefault(0) > 20_000, string.Join(" ", dots));            // the letters, and the black there is in the red
        Assert.DoesNotContain(-1, dots.Keys);                           // (nothing sent before an ink was chosen)

        // … as the printer prints it: the rectangle red, the letters black, the paper white
        var job = Nova68.Printer.PrintJob.Print(red, pins: Nova68.Printer.PrintJob.ColourLaser);
        Assert.Equal(1, job.Pages);
        var marks = job.Marks.Where(m => m.Colour != 0).ToList();
        float l = marks.Min(m => m.X), t = marks.Min(m => m.Y), r = marks.Max(m => m.X + m.W), b = marks.Max(m => m.Y + m.H);
        Assert.InRange((r - l) / (b - t), 1.25f, 1.42f);                // (80 by 60)
        var rgb = Nova68.Printer.Paper.Render(job, l + 0.2f, t + 0.2f, 120, 120, 300, kind: Nova68.Printer.PaperKind.Laser);
        int mr = 0, mg = 0, mb = 0;
        for (var i = 0; i < rgb.Length; i += 3) { mr += rgb[i]; mg += rgb[i + 1]; mb += rgb[i + 2]; }
        (mr, mg, mb) = (mr * 3 / rgb.Length, mg * 3 / rgb.Length, mb * 3 / rgb.Length);
        Assert.True(mr is > 160 and < 235 && mg < 70 && mb < 60, $"{mr} {mg} {mb}");        // (on the screen 204, 0, 0)
        var letters = job.Marks.Where(m => m.Colour == 0 && m.Y > b + 0.1f).ToList();
        Assert.NotEmpty(letters);                                       // the letters under it: black toner alone
        Assert.DoesNotContain(job.Marks, m => m.Colour != 0 && m.Y > b + 0.1f);

        // A page of greys: black toner alone, the sheet never taken back
        var (grey, none) = Toners(Printed(2, false, "98"));
        Assert.Equal(0, none);
        Assert.Equal([0], grey.Keys.ToArray());
        Assert.True(grey[0] > 100_000, string.Join(" ", grey));

        // The laser printer with black toner alone is sent no inks: the red as dark as it is, as before
        var (plain, never) = Toners(Printed(5, false, "66"));
        Assert.Equal(0, never);
        Assert.Equal([-1], plain.Keys.ToArray());
    }

    [Fact]
    public void Every_symbol_is_a_whole_Calamus_picture_and_one_is_placed_from_its_category()
    {
        var root = Path.Combine(Root(), "HD", "system", "symbols");
        var files = Directory.GetFiles(root, "*.cvg", SearchOption.AllDirectories);
        Assert.InRange(files.Length, 60, 1000);
        Assert.InRange(Directory.GetDirectories(root).Length, 8, 40);
        foreach (var f in files)
        {
            var b = File.ReadAllBytes(f);
            Assert.Equal("CALAMUSCVG", System.Text.Encoding.ASCII.GetString(b, 0, 10));
            Assert.Equal(b.Length - 22, (Be16(b, 14) << 16) | Be16(b, 16));
            var p = 22;
            while (p < b.Length)
            {
                Assert.Equal(4, Be16(b, p));                                 // a path
                var len = (Be16(b, p + 2) << 16) | Be16(b, p + 4);
                Assert.True(len >= 28 && p + len <= b.Length, f);
                for (var k = 0; k < 4; k++) Assert.InRange(Be16(b, p + 6 + 2 * k), 0, 16384);
                Assert.InRange(Be16(b, p + 16), 0, 100);                     // how dark
                var q = p + 26;                                              // its commands, to 15 at its end
                while (Be16(b, q) != 15)
                {
                    var n = Be16(b, q) switch { 0 or 1 => 1, 2 => 3, _ => throw new Xunit.Sdk.XunitException($"{f}: command {Be16(b, q)}") };
                    for (var k = 0; k < 2 * n; k++) Assert.InRange(Be16(b, q + 2 + 2 * k), 0, 16384);
                    q += 2 + 4 * n;
                }
                Assert.Equal(p + len, q + 2);
                p += len;
            }
        }

        var dir = Drive();
        try
        {
            CopyAll(root, Path.Combine(dir, "system", "symbols"));
            using (var s = new Session(dir))
            {
                s.Menu(MenuPlaceSymbol);                                    // the symbols' sheet: the categories, a category's drawn
                const int bx = 65 + 250, by = 71 + 34;                      // (680 × 552 in the window's middle)
                var black = 0;                                              // Arrows' first symbol drawn in its cell
                for (var y = by + 40; y < by + 40 + 60; y++)
                    for (var x = bx + 168; x < bx + 168 + 100; x++)
                        if (s.Pixel(x, y) == 0) black++;
                Assert.InRange(black, 200, 3000);
                s.Click(bx + 74, by + 40 + 8 * 22 + 6); s.Frames(30);       // Shapes: burst, diamond, heart …
                s.Click(bx + 168 + 2 * 100 + 50, by + 40 + 30); s.Frames(60);  // the heart: a new picture frame
                var (cx, cy) = At(750 + 300, 600 + 300);
                Assert.Equal(0u, s.Pixel(cx, cy));                          // black in its middle
                s.Click(InkSwatch, BarY); s.Click(Swatch(true, 5), SwatchY); s.Frames(30);
                Assert.Equal(0xCC0000u, s.Pixel(cx, cy));                   // drawn in the frame's ink: red
                s.Menu(MenuPlaceSymbol);                                    // Other File...: the file sheet, in the symbols' folder
                s.Click(bx + 680 - 2 * 108 - 4 + 50, by + 552 - 22 - 12 + 10); s.Frames(30);
                s.Type("Shapes"); s.Key(Return); s.Frames(30);
                s.Type("heart"); s.Key(Return); s.Frames(60);               // (in the frame chosen, as it was)
                s.SaveAs("hearts");
            }
            var frames = Page(Path.Combine(dir, "hearts.folio"));
            Assert.Equal(2, Assert.Single(frames).Kind);
            Assert.Equal(File.ReadAllBytes(Path.Combine(root, "Shapes", "heart.cvg")), frames[0].Picture);
            Assert.Equal(5, File.ReadAllBytes(Path.Combine(dir, "hearts.folio"))[Frames0 + 25]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Text_flows_around_a_frame_marked_so_and_over_it_when_unmarked()
    {
        var dir = Drive();
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "around.folio"), Make(1, [],
                new Frame(1, 0, 0, 0, 150, 200, 1800, 1800, 11, string.Concat(Enumerable.Repeat(Story, 14)), []),
                new Frame(3, 0, 0, 0, 1300, 400, 600, 600, 12, "", [], Wrap: 1)));   // a rectangle, unseen: no ground, no lines
            var (l, t) = At(1330, 430); var (r, b) = At(1870, 970);      // inside the rectangle
            var (l2, _) = At(200, 0); var (r2, _) = At(1200, 0);         // beside it
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("around"); s.Key(Return); s.Frames(150);
            Assert.Equal(0, Ink(s, l, t, r, b));                         // the text kept off it …
            Assert.InRange(Ink(s, l2, t, r2, b), 2000, 60000);           // … running beside it
            s.Click((l + r) / 2, (t + b) / 2);                           // the rectangle chosen, unmarked
            s.Menu(MenuWrap); s.Frames(60);
            Assert.InRange(Ink(s, l, t, r, b), 500, 60000);              // the text over it again
            s.SaveAs("around2");
            Assert.Equal(0, File.ReadAllBytes(Path.Combine(dir, "around2.folio"))[Frames0 + Record + 28 + ((Story.Length * 14) + 1 & ~1)]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Text_flows_round_a_pictures_own_shape_not_its_frame()
    {
        var dir = Drive();
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "shape.folio"), Make(1, [],     // a square picture, ink in its right half only
                new Frame(1, 0, 0, 0, 150, 200, 1800, 1800, 11, string.Concat(Enumerable.Repeat(Story, 14)), []),
                new Frame(2, 0, 0, 0, 1000, 400, 800, 800, 12, "", Cvg(100, 100, (8192, 0, 8192, 16384, 30, Square)), Wrap: 1)));
            var (l, t) = At(1030, 440); var (r, b) = At(1370, 1160);      // the frame's left half: no ink of its own
            var (l2, _) = At(1430, 0); var (r2, _) = At(1770, 0);         // its right half: the picture's ink
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("shape"); s.Key(Return); s.Frames(150);
            Assert.InRange(Ink(s, l, t, r, b), 800, 60000);              // the text in beside the shape (round the frame: none there)
            if (Environment.GetEnvironmentVariable("NOVA_SHOT") is { } shot) File.WriteAllBytes(shot, s.M.Screen.SelectMany(p => new[] { (byte)(p >> 16), (byte)(p >> 8), (byte)p }).ToArray());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_click_shorter_than_a_frame_is_not_lost()
    {
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                s.M.Input.MouseMove(ToolBox, BarY); s.Frames(40);          // Box, pressed and let go within a frame
                s.M.Input.MouseButton(0, true); s.M.Input.MouseButton(0, false); s.Frames(20);
                var (ax, ay) = At(200, 200); var (bx, by) = At(800, 600);
                s.Drag(ax, ay, bx, by);
                s.SaveAs("quick");
            }
            Assert.Equal(3, Assert.Single(Page(Path.Combine(dir, "quick.folio"))).Kind);
        }
        finally { Directory.Delete(dir, true); }
    }

    private static void CopyAll(string from, string to)
    {
        Directory.CreateDirectory(to);
        foreach (var f in Directory.GetFiles(from)) File.Copy(f, Path.Combine(to, Path.GetFileName(f)));
        foreach (var d in Directory.GetDirectories(from)) CopyAll(d, Path.Combine(to, Path.GetFileName(d)));
    }

    [Fact]
    public void Italic_slants_a_text_frames_letters_kept_in_the_file()
    {
        // The dark pixels' middle across, in the top half of the letters and the bottom half
        (double Top, double Bottom) Lean(int italic)
        {
            var dir = Drive();
            File.WriteAllBytes(Path.Combine(dir, "lean.folio"), Make(1, [],
                new Frame(1, 1, 1, 0, 300, 300, 1500, 600, 96, "IIII", [], Italic: italic)));
            try
            {
                using var s = new Session(dir);
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("lean"); s.Key(Return); s.Frames(150);
                var dark = new List<(int X, int Y)>();
                for (var y = 140; y < 400; y++)                               // (the page's top, the frame on it)
                    for (var x = 490; x < 835; x++)
                        if (s.Pixel(x, y) is var c && ((c >> 16) & 255) < 90 && ((c >> 8) & 255) < 90 && (c & 255) < 90) dark.Add((x, y));
                Assert.True(dark.Count > 50, $"{dark.Count} dark");
                int y0 = dark.Min(p => p.Y), y1 = dark.Max(p => p.Y), mid = (y0 + y1) / 2;
                if (italic == 1)                                              // (saved again: italic still)
                {
                    s.SaveAs("again");
                    Assert.Equal(1, Read(Path.Combine(dir, "again.folio")).Frames[0].Italic);
                }
                return (dark.Where(p => p.Y < mid).Average(p => p.X), dark.Where(p => p.Y > mid).Average(p => p.X));
            }
            finally { Directory.Delete(dir, true); }
        }
        var upright = Lean(0);
        var italic = Lean(1);
        Assert.InRange(upright.Top - upright.Bottom, -1.0, 1.0);
        Assert.True(italic.Top - italic.Bottom > 2, $"{italic.Top} over {italic.Bottom}");
    }

    /// <summary>A PNG of 8 bits a channel with alpha, from its pixels ($AARRGGBB), a row after the other.</summary>
    private static byte[] Png(int w, int h, Func<int, int, uint> pixel)
    {
        var raw = new MemoryStream();
        for (var y = 0; y < h; y++)
        {
            raw.WriteByte(0);
            for (var x = 0; x < w; x++) { var c = pixel(x, y); raw.Write([(byte)(c >> 16), (byte)(c >> 8), (byte)c, (byte)(c >> 24)]); }
        }
        var packed = new MemoryStream();
        using (var z = new System.IO.Compression.ZLibStream(packed, System.IO.Compression.CompressionLevel.Optimal, true)) z.Write(raw.ToArray());
        var png = new MemoryStream();
        png.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        static byte[] Be32(uint v) => [(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v];
        void Chunk(string type, byte[] data)
        {
            var body = Encoding.ASCII.GetBytes(type).Concat(data).ToArray();
            var crc = 0xFFFF_FFFFu;
            foreach (var b in body)
            {
                crc ^= b;
                for (var k = 0; k < 8; k++) crc = (crc & 1) != 0 ? 0xEDB8_8320 ^ (crc >> 1) : crc >> 1;
            }
            png.Write(Be32((uint)data.Length)); png.Write(body); png.Write(Be32(~crc));
        }
        Chunk("IHDR", [.. Be32((uint)w), .. Be32((uint)h), 8, 6, 0, 0, 0]);
        Chunk("IDAT", packed.ToArray());
        Chunk("IEND", []);
        return png.ToArray();
    }

    /// <summary>An .n68i of a byte a pixel: its own colours ($AARRGGBB) from `first` on, then its pixels.</summary>
    private static byte[] N68i(int w, int h, int first, uint[] colours, Func<int, int, int> pixel)
    {
        var b = new List<byte>("N68I"u8.ToArray());
        void Word(int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }
        void Long(uint v) { Word((int)(v >> 16)); Word((int)(v & 0xFFFF)); }
        Word(1); Word(1); Word(w); Word(h); Word(1); Word(0); Word(first); Word(colours.Length);
        Long((uint)(32 + 4 * colours.Length)); Long((uint)(w * h)); Long((uint)(w * h));
        foreach (var c in colours) Long(c);
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++) b.Add((byte)pixel(x, y));
        return [.. b];
    }

    [Fact]
    public void A_PNG_and_an_n68i_are_placed_as_pixels_undone_copied_saved_with_the_page_and_opened_again()
    {
        var dir = Drive();
        // 96 × 48: black and red above, blue below, its top left corner see-through
        File.WriteAllBytes(Path.Combine(dir, "flag.png"), Png(96, 48, (x, y) =>
            x < 16 && y < 16 ? 0x00FFFFFFu : y >= 24 ? 0xFF0000FFu : x < 48 ? 0xFF000000u : 0xFFFF0000u));
        // 32 × 32 in two colours of its own (1 red, 2 black), its top left corner see-through
        File.WriteAllBytes(Path.Combine(dir, "tile.n68i"), N68i(32, 32, 1, [0xFFFF0000, 0xFF000000], (x, y) =>
            x < 8 && y < 8 ? 0 : x < 16 ? 1 : 2));
        // (a pixel of the flag in its frame at 20, 20 mm, as large as it is at 96 pixels an inch: on the screen)
        static (int X, int Y) Flag(int px, int py, int at = 200) => At(at + (int)((px + 0.5) * 254 / 96), at + (int)((py + 0.5) * 254 / 96));
        try
        {
            using (var s = new Session(dir))
            {
                s.Place(MenuPlacePicture, "flag.png");                 // a new picture frame, as large as the picture
                s.Frames(60);
                var (kx, ky) = Flag(32, 12); var (rx, ry) = Flag(72, 12); var (ux, uy) = Flag(48, 36); var (cx, cy) = Flag(6, 6);
                Assert.Equal(0x000000u, s.Pixel(kx, ky));
                Assert.Equal(0xFF0000u, s.Pixel(rx, ry));
                Assert.Equal(0x0000FFu, s.Pixel(ux, uy));
                Assert.Equal(0xFFFFFFu, s.Pixel(cx, cy));              // (see-through: the page)
                var (nx, ny) = At(1250, 2752);
                s.Click(nx, ny);                                        // nothing chosen: the next in a frame of its own
                s.Place(MenuPlacePicture, "tile.n68i");
                s.Frames(60);
                var (tx, ty) = At(222, 254);                            // (its pixel 8, 20: red)
                Assert.Equal(0xFF0000u, s.Pixel(tx, ty));
                s.Key(KeyZ, Cmd); s.Frames(120);                        // gone: the flag's black there again
                Assert.Equal(0x000000u, s.Pixel(tx, ty));
                s.Key(KeyZ, Shift, Cmd); s.Frames(120);                 // and back, its pixels still there
                Assert.Equal(0xFF0000u, s.Pixel(tx, ty));
                var (fx, fy) = Flag(40, 4);
                s.Click(fx, fy); s.Key(KeyC, Cmd); s.Key(KeyV, Cmd);   // the flag copied, pasted 5 mm on: the same pixels
                s.Frames(60);
                var (px, py) = Flag(72, 12, 250);
                Assert.Equal(0xFF0000u, s.Pixel(px, py));              // (its red over the first one)
                s.SaveAs("pix");
            }
            var doc = Read(Path.Combine(dir, "pix.folio"));
            Assert.Equal(3, doc.Frames.Count);
            var flag = doc.Frames[0]; var tile = doc.Frames[1]; var copy = doc.Frames[2];
            Assert.Equal((2, 200, 200, 254, 127), (flag.Kind, flag.X, flag.Y, flag.W, flag.H));
            Assert.Equal((2, 200, 200, 84, 84), (tile.Kind, tile.X, tile.Y, tile.W, tile.H));
            Assert.Equal((2, 250, 250, 254, 127), (copy.Kind, copy.X, copy.Y, copy.W, copy.H));
            foreach (var f in doc.Frames)                               // each frame's picture: which pixels, their size
            {
                Assert.Equal(24, f.Picture.Length);
                Assert.Equal("PIXS", Encoding.ASCII.GetString(f.Picture, 0, 4));
            }
            Assert.Equal(flag.Picture, copy.Picture);                   // (the copy shows the same ones)
            Assert.Equal((96, 48), (Be16(flag.Picture, 18), Be16(flag.Picture, 20)));
            Assert.Equal((32, 32), (Be16(tile.Picture, 18), Be16(tile.Picture, 20)));
            Assert.Equal(2, doc.Pixels.Count);                          // each picture's pixels once
            var flagPx = doc.Pixels.Single(p => p.Id == Be16(flag.Picture, 4));
            var tilePx = doc.Pixels.Single(p => p.Id == Be16(tile.Picture, 4));
            Assert.Equal((96, 48), (flagPx.W, flagPx.H));
            Assert.Equal((76, 226, 80, 0), (flagPx.At(32, 12), flagPx.At(72, 12), flagPx.At(48, 36), flagPx.At(6, 6)));   // NovaOS's own black, red, blue
            Assert.Equal((32, 32), (tilePx.W, tilePx.H));
            Assert.Equal((226, 76, 0), (tilePx.At(8, 20), tilePx.At(24, 4), tilePx.At(3, 3)));
            using (var s = new Session(dir))
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("pix"); s.Key(Return); s.Frames(150);   // opened in its window
                var (kx, ky) = Flag(32, 12); var (tx, ty) = At(222, 254); var (px, py) = Flag(72, 12, 250);
                Assert.Equal(0x000000u, s.Pixel(kx, ky));
                Assert.Equal(0xFF0000u, s.Pixel(tx, ty));
                Assert.Equal(0xFF0000u, s.Pixel(px, py));
                s.SaveAs("again");                                      // and saved the same
                s.Print();                                       // printed: its colours as how dark they are
                var outs = Path.Combine(dir, "Printouts");
                for (var i = 0; i < 400 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "*.prn").Any()); i++) s.Frames(10);
                var prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "again*.prn")));
                var struck = 0;                                         // (the pins struck, in its bands of graphics)
                for (var i = 0; i < prn.Length;)
                    if (prn[i] == 27 && prn[i + 1] == '*')
                    {
                        var n = prn[i + 3] | (prn[i + 4] << 8);
                        for (var k = 0; k < n; k++) struck += System.Numerics.BitOperations.PopCount(prn[i + 5 + k]);
                        i += 5 + n;
                    }
                    else if (prn[i] == 27 && prn[i + 1] == 'J') i += 3;
                    else if (prn[i] == 27 && prn[i + 1] == '@') i += 2;
                    else i++;
                Assert.InRange(struck, 5000, 400000);
            }
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "pix.folio")).Length, File.ReadAllBytes(Path.Combine(dir, "again.folio")).Length);
            var again = Read(Path.Combine(dir, "again.folio"));
            Assert.Equal(2, again.Pixels.Count);
            Assert.Equal(flagPx.Bytes, again.Pixels.Single(p => p.Id == Be16(again.Frames[0].Picture, 4)).Bytes);
            Assert.Equal(tilePx.Bytes, again.Pixels.Single(p => p.Id == Be16(again.Frames[1].Picture, 4)).Bytes);
            Assert.Equal(again.Frames[0].Picture, again.Frames[2].Picture);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_scraps_picture_is_pasted_in_a_new_frame_until_a_frame_is_copied_here()
    {
        var dir = Drive();
        var scrap = Path.Combine(dir, "system", "scrap.n68i");
        // (as Calc copies a chart: NovaOS's colours, none of its own; black on a see-through ground)
        File.WriteAllBytes(scrap, N68i(96, 96, 0, [], (x, y) => x >= 24 && x < 72 && y >= 24 && y < 72 ? 76 : 0));
        try
        {
            using (var s = new Session(dir))
            {
                s.Key(KeyV, Cmd); s.Frames(60);                         // pasted: a picture frame as large as it is
                var (mx, my) = At(200 + 127, 200 + 127); var (ex, ey) = At(200 + 20, 200 + 20);
                Assert.Equal(0x000000u, s.Pixel(mx, my));
                Assert.Equal(0xFFFFFFu, s.Pixel(ex, ey));
                s.Key(KeyC, Cmd); s.Frames(20);                         // the frame copied here: it is what Paste gives now
                Assert.Empty(File.ReadAllBytes(scrap));
                s.Key(KeyV, Cmd); s.Frames(60);
                s.SaveAs("pasted");
            }
            var doc = Read(Path.Combine(dir, "pasted.folio"));
            Assert.Equal(2, doc.Frames.Count);
            Assert.Equal((2, 200, 200, 254, 254), (doc.Frames[0].Kind, doc.Frames[0].X, doc.Frames[0].Y, doc.Frames[0].W, doc.Frames[0].H));
            Assert.Equal((2, 250, 250, 254, 254), (doc.Frames[1].Kind, doc.Frames[1].X, doc.Frames[1].Y, doc.Frames[1].W, doc.Frames[1].H));
            var px = Assert.Single(doc.Pixels);                         // (both show the same pixels)
            Assert.Equal((76, 0), (px.At(48, 48), px.At(4, 4)));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_Atari_ST_picture_is_placed_by_way_of_the_host_as_pixels()
    {
        var dir = Drive();
        var pi1 = new byte[34 + 32000];                                 // DEGAS, low resolution: 320 × 200, all its first colour, red
        pi1[2] = 0x07;
        File.WriteAllBytes(Path.Combine(dir, "red.pi1"), pi1);
        try
        {
            using (var s = new Session(dir))
            {
                s.Place(MenuPlacePicture, "red.pi1");
                s.Frames(120);
                var (mx, my) = At(200 + 400, 200 + 260);
                var c = s.Pixel(mx, my);
                Assert.True((c >> 16) > 200 && ((c >> 8) & 255) < 60 && (c & 255) < 60, $"{c:X6}");
                s.SaveAs("st");
            }
            var doc = Read(Path.Combine(dir, "st.folio"));
            var f = Assert.Single(doc.Frames);
            Assert.Equal((2, 200, 200, 846, 529), (f.Kind, f.X, f.Y, f.W, f.H));       // 320 × 200 at 96 pixels an inch
            var px = Assert.Single(doc.Pixels);
            Assert.Equal((320, 200), (px.W, px.H));
            Assert.All(px.Bytes, b => Assert.Equal(px.Bytes[0], b));
            Assert.NotEqual(0, px.Bytes[0]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_text_frames_size_is_chosen_from_the_list_under_its_field_typed_in_its_place_and_stepped()
    {
        var dir = Drive();
        const int Up = 0x52, ListX = 437, Row12 = 171, Row24 = 227;        // (the list's rows: 14 apart, from 108 in the window)
        try
        {
            using var s = new Session(dir);
            var (x0, y0) = At(160, 170); var (x1, y1) = At(1500, 700);
            s.Click(ToolText, BarY);
            s.Drag(x0, y0, x1, y1);
            s.Type("Sizes");
            s.Key(Esc);
            int Pt(string name) { s.SaveAs(name); return Assert.Single(Page(Path.Combine(dir, name + ".folio"))).Pt; }
            s.Click(SizeField, BarY); s.Frames(10);                     // the field pressed: the sizes under it, 12 marked
            Assert.Equal(0x3478F6u, s.Pixel(ListX + 25, Row12));
            Assert.Equal(0xFFFFFFu, s.Pixel(ListX + 25, Row24));
            s.Click(ListX, Row24); s.Frames(20);                        // one chosen
            Assert.Equal(24, Pt("chosen"));
            s.Click(SizeField, BarY); s.Type("36"); s.Key(Return);      // typed: in place of what was there
            Assert.Equal(36, Pt("typed"));
            s.Click(SizeField, BarY); s.Key(Up); s.Key(Up); s.Key(Esc); // Up: a point larger at once
            Assert.Equal(38, Pt("stepped"));
            s.Click(SizeField, BarY); s.Type("9"); s.Key(Esc);          // Esc: as it was
            Assert.Equal(38, Pt("left"));
            s.Click(SizeField, BarY); s.Frames(10);                     // pressed elsewhere: the list away, nothing changed
            var (ex, ey) = At(1800, 2600);
            s.Click(ex, ey); s.Frames(10);
            Assert.NotEqual(0x3478F6u, s.Pixel(ListX + 25, Row12));
        }
        finally { Directory.Delete(dir, true); }
    }
}
