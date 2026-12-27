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
    private const int ToolText = 148, ToolBox = 248, ToolLine = 298, FontSans = 396, SizeField = 443, AlignJustify = 683, BarY = 87;
    private const int Cols2 = 777, PageNext = 1226, PageY = 664, InkSwatch = 873, FillSwatch = 927, Lw2 = 1040, SwatchY = 119;
    private const int KeyZ = 0x1D, KeyC = 0x06, KeyV = 0x19;
    private const int KeyP = 0x13, PageDown = 0x4E;
    private const int MenuPrint = 79, MenuPlaceText = 103, MenuPlacePicture = 120, MenuPlaceSymbol = 137, MenuLink = 161, MenuEvery = 195,
        MenuPageNumber = 212, MenuPageRoman = 229, MenuNewPage = 253, MenuWrap = 294;

    /// <summary>A place on the page (tenths of a mm) on the screen, the page seen whole in the window at 1280 × 720:
    /// its left 421, top 66 in the window (its content at 65, 71), 11077 pixels a tenth of a mm (16.16).</summary>
    private static (int X, int Y) At(int x, int y) => (65 + 421 + (int)Math.Round(x * 11077 / 65536.0), 71 + 66 + (int)Math.Round(y * 11077 / 65536.0));

    /// <summary>A colour among those the bar's Ink (ink: true) or Fill offers: its square's middle (Fill: 0 none, then each colour + 1).</summary>
    private static int Swatch(bool ink, int i) => (ink ? 863 : 917) + i * 22 + 10;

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
        public void Menu(int y) { Click(309, 9); Frames(8); Click(330, y); Frames(15); }
        public void Place(int item, string name) { Menu(item); Type(name); Key(Return); Frames(60); }
        public void SaveAs(string name) { Key(KeyS, Cmd, Shift); Frames(10); Type(name); Key(Return); Frames(30); }
        public uint Pixel(int x, int y) => M.Screen[y * M.Video.ScreenWidth + x] & 0xFFFFFF;
        public void Dispose() => M.Dispose();
    }

    private sealed record Frame(int Kind, int Font, int Bold, int Align, int X, int Y, int W, int H, int Pt, string Text, byte[] Picture,
        int Page = 0, int Next = 0, int Cols = 1, int Wrap = 0, int Italic = 0);

    private sealed record Doc(int Pages, int[] Guides, List<Frame> Frames);

    private static int Be16(byte[] b, int o) => (b[o] << 8) | b[o + 1];

    private static List<Frame> Page(string path) => Read(path).Frames;

    /// <summary>A .folio read: "FOLIO1", its version (2), its frames, pages and guides, the guides, then its frames each
    /// with its text and picture (padded even).</summary>
    private static Doc Read(string path)
    {
        var b = File.ReadAllBytes(path);
        Assert.Equal("FOLIO1", Encoding.ASCII.GetString(b, 0, 6));
        Assert.Equal(2, Be16(b, 6));
        var frames = new List<Frame>();
        var guides = Enumerable.Range(0, Be16(b, 12)).Select(i => Be16(b, 14 + 2 * i)).ToArray();
        var o = 14 + 2 * guides.Length;
        for (var i = 0; i < Be16(b, 8); i++)
        {
            var r = o; o += 32;
            var len = Be16(b, r + 14);
            var plen = (b[r + 16] << 24) | (b[r + 17] << 16) | (b[r + 18] << 8) | b[r + 19];
            var text = Encoding.UTF8.GetString(b, o, len); o += len + (len & 1);
            var pic = b[o..(o + plen)]; o += plen + (plen & 1);
            frames.Add(new Frame(b[r], b[r + 1], b[r + 2], b[r + 3], Be16(b, r + 4), Be16(b, r + 6), Be16(b, r + 8), Be16(b, r + 10), Be16(b, r + 12), text, pic,
                b[r + 21], b[r + 22], b[r + 23], b[r + 28], b[r + 29]));
        }
        Assert.Equal(b.Length, o);
        return new Doc(Be16(b, 10), guides, frames);
    }

    /// <summary>A .folio made: its pages, guides and frames (version 2).</summary>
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
            b.AddRange([0, (byte)f.Page, (byte)f.Next, (byte)f.Cols, 0, 0, 0, 0, (byte)f.Wrap, (byte)f.Italic, 0, 0]);
            b.AddRange(text); if ((text.Length & 1) != 0) b.Add(0);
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
            s.Click(FontSans, BarY);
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
    public void A_Write_documents_text_is_placed_without_its_styles()
    {
        var dir = Drive();
        // an .n68w: N68W, version 1, width 65, the text's length, the text, a style byte for each of its bytes
        var text = "Dear June,\nthe radio works.\n"u8.ToArray();
        var n68w = new List<byte>("N68W"u8.ToArray()) { 0, 1, 0, 65 };
        n68w.AddRange(BitConverter.GetBytes(text.Length).Reverse());
        n68w.AddRange(text);
        n68w.AddRange(Enumerable.Repeat((byte)1, text.Length));
        n68w.AddRange("PAGE"u8.ToArray()); n68w.AddRange([2, 0, 0]);
        File.WriteAllBytes(Path.Combine(dir, "letter.n68w"), [.. n68w]);
        try
        {
            using (var s = new Session(dir))
            {
                var (nx, ny) = At(1250, 2752);
                s.Click(nx, ny);
                s.Place(MenuPlaceText, "letter.n68w");
                s.SaveAs("w");
            }
            var frames = Page(Path.Combine(dir, "w.folio"));
            Assert.Single(frames);
            Assert.Equal("Dear June,\nthe radio works.\n", frames[0].Text);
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
            s.Key(KeyP, Cmd);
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
            s.Key(KeyP, Cmd);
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
                s.Click(FillSwatch, BarY); s.Click(Swatch(false, 10), SwatchY);   // blue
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
            int Look(int frame, int field) => b[14 + frame * 32 + field];
            Assert.Equal((10, 5, 8), (Look(0, 24), Look(0, 25), Look(0, 26)));   // blue + 1, red, 2 points in quarters
            Assert.Equal((0, 5, 8), (Look(1, 24), Look(1, 25), Look(1, 26)));
            Assert.Equal((10, 5, 8), (Look(2, 24), Look(2, 25), Look(2, 26)));
        }
        finally { Directory.Delete(dir, true); }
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
            Assert.Equal(5, File.ReadAllBytes(Path.Combine(dir, "hearts.folio"))[14 + 25]);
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
            Assert.Equal(0, File.ReadAllBytes(Path.Combine(dir, "around2.folio"))[14 + 32 + 28 + ((Story.Length * 14) + 1 & ~1)]);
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
}
