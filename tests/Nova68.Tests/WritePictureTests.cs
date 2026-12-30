using System.Buffers.Binary;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;
using VP = Nova68.Tests.VectorPicture;

namespace Nova68.Tests;

/// <summary>Pictures in Write's text (HD/system/apps/write_picture.i): each a letter of its own on a line to itself, placed
/// from a drawing, a PNG or an .n68i, or pasted; kept in the text's file, and printed as dots between the letters.</summary>
[Collection(nameof(CpuCollection))]
public class WritePictureTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Backspace = 0x2A, Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52;
    private const int KeyA = 0x04, KeyC = 0x06, KeyE = 0x08, KeyI = 0x0C, KeyO = 0x12, KeyP = 0x13, KeyR = 0x15, KeyS = 0x16, KeyV = 0x19, KeyX = 0x1B, KeyZ = 0x1D;
    private const int Comma = 0x36, Period = 0x37;

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "write.s"), options).Symbols;
    });

    /// <summary>A drive with NovaOS, Write and its letters, and a drawing, a PNG and an .n68i to place.</summary>
    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-writepic-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "fonts"));
        foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/write.app", "apps/printer.app", "fonts/serif.n68o", "fonts/serif_bold.n68o" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.WriteAllBytes(Path.Combine(dir, "sketch.n68d"), VP.Sketch().File());
        return dir;
    }

    private sealed class Session : IDisposable
    {
        private uint _app;
        public Machine M { get; } = new();

        public Session(string dir)
        {
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
            M.Host.BootPath = "system/apps/write.app";
            M.Host.AppLoaded += (_, at) => _app = at;
            M.Reset();
            Frames(90);
        }

        public void Dispose() => M.Dispose();
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(2);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(1); } Frames(3); }
        /// <summary>The font (0 the typewriter, 1 Serif), the size (its row in the menu, 0 is 12 points) and the style typed next.</summary>
        public void Look(int font, int size, int style = 0) { M.Bus.Write16(At("tlook"), (ushort)(font << 4 | size)); M.Bus.Write16(At("tstyle"), (ushort)style); }
        public void Press(int x, int y, int held = 3) { M.Input.MouseMove(x, y); Frames(4); M.Input.MouseButton(0, true); Frames(held); M.Input.MouseButton(0, false); Frames(4); }
        public void Drag(int x0, int y0, int x1, int y1, int steps = 10)
        {
            M.Input.MouseMove(x0, y0); Frames(4); M.Input.MouseButton(0, true); Frames(3);
            for (var i = 1; i <= steps; i++) { M.Input.MouseMove(x0 + (x1 - x0) * i / steps, y0 + (y1 - y0) * i / steps); Frames(2); }
            M.Input.MouseButton(0, false); Frames(12);
        }
        public void Open(string name) { Key(KeyO, Cmd); Frames(10); Type(name); Key(Return); Frames(40); }
        public void Place(string name) { Key(KeyI, Cmd, Shift); Frames(10); Type(name); Key(Return); Frames(60); }
        public void SaveAs(string name) { Key(KeyS, Cmd, Shift); Frames(10); Key(KeyA, Cmd); Type(name); Key(Return); Frames(30); }

        public uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Long(string name, int i = 0) => (int)M.Bus.Read32(At(name) + (uint)(4 * i));
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        private byte[] Table(string name, int n) => Enumerable.Range(0, n).Select(i => (byte)M.Bus.Read8((uint)(Long(name) + i))).ToArray();
        public string Text => Encoding.UTF8.GetString(Table("text", Long("len"))).Replace('\x01', '□');
        public int[] Bytes(string name) => Table(name, Long("nlines")).Select(b => (int)b).ToArray();
        public byte[] Styles => Table("styles", Long("len"));
        public byte[] Looks => Table("looks", Long("len"));
        /// <summary>The picture drawn last: its place on the screen, and its size.</summary>
        public (int X, int Y, int W, int H) Box => (91 + Long("wp_box"), 93 + Long("wp_box", 1), Long("wp_box", 2), Long("wp_box", 3));
        /// <summary>The picture drawn last clicked, where it is seen: chosen.</summary>
        public void Pick() { var (x, y, w, h) = Box; Press(x + w / 3, (Math.Max(y, 138) + Math.Min(y + h, 292)) / 2); }
        public (int Cur, int Anchor) Chosen => (Long("cur"), Long("anchor"));
        public int[] Tops => Enumerable.Range(0, Long("nlines") + 1).Select(i => (int)M.Bus.Read32((uint)(Long("ltop") + 4 * i))).ToArray();
        public int[] Pages => Enumerable.Range(0, Long("nlines")).Select(i => (int)M.Bus.Read16((uint)(Long("lpage") + 2 * i))).ToArray();
        public uint Pixel(int x, int y) => M.Screen[y * M.Video.ScreenWidth + x] & 0xFFFFFF;
    }

    private const uint Red = 0xCC0000, Black = 0x000000, White = 0xFFFFFF, Orange = 0xFF3300;

    /// <summary>An .n68w: its text (a picture □), each letter's style and look, and its pictures' files by their numbers.</summary>
    private static (string Text, byte[] Styles, byte[] Looks, Dictionary<int, byte[]> Pictures) Read(byte[] f)
    {
        Assert.Equal("N68W", Encoding.ASCII.GetString(f, 0, 4));
        var n = BinaryPrimitives.ReadInt32BigEndian(f.AsSpan(8));
        byte[] styles = f[(12 + n)..(12 + 2 * n)], looks = new byte[n];
        var pictures = new Dictionary<int, byte[]>();
        var at = 12 + 2 * n;
        if (at + 4 <= f.Length && Encoding.ASCII.GetString(f, at, 4) == "LOOK")
        {
            var names = f[at + 4];
            for (at += 5; names > 0; at++) if (f[at] == 0) names--;
            looks = f[at..(at + n)]; at += n;
        }
        if (at < f.Length)
        {
            Assert.Equal("PICS", Encoding.ASCII.GetString(f, at, 4));
            var many = BinaryPrimitives.ReadUInt16BigEndian(f.AsSpan(at + 4)); at += 6;
            for (var i = 0; i < many; i++)
            {
                var bytes = BinaryPrimitives.ReadInt32BigEndian(f.AsSpan(at + 2));
                pictures.Add(BinaryPrimitives.ReadUInt16BigEndian(f.AsSpan(at)), f[(at + 6)..(at + 6 + bytes)]);
                at += 6 + (bytes + 1 & ~1);
            }
            Assert.Equal(f.Length, at);
        }
        return (Encoding.UTF8.GetString(f, 12, n).Replace('\x01', '□'), styles, looks, pictures);
    }

    private static byte[] Halves(int w, int h) => BasicTests.MakePng(w, h,
        [.. Enumerable.Range(0, w * h).Select(i => i % w < w / 2 ? 0xFF000000u | Red : 0xFF0033BFu)]);

    [Fact]
    public void A_drawing_placed_is_a_letter_on_a_line_of_its_own_at_its_place_made_smaller_by_its_corner_and_undone()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type("The bracket:");
            s.Press(355, 8); s.Frames(10); s.Press(400, 186); s.Frames(10);     // Format: Place Picture...
            s.Type("sketch"); s.Key(Return); s.Frames(40);
            Assert.Equal("The bracket:\n□\n\n", s.Text);
            Assert.Equal([0, 12, 156, 168], s.Tops);                            // (50 mm high: twelve lines of the page)
            var (x, y, w, h) = s.Box;
            Assert.Equal((151, 236, 118), (x, w, h));                           // as large as on its paper, 60 pixels an inch
            Assert.Equal(Red, s.Pixel(x + w / 4, y + h * 7 / 10));
            Assert.Equal(White, s.Pixel(x + w / 2, y + h * 7 / 10));
            Assert.Equal(Black, s.Pixel(x + w / 2, y + 2));
            s.Key(Up); s.Key(KeyE, Cmd); Assert.Equal(151 + (390 - 236) / 2, s.Box.X);
            s.Key(KeyR, Cmd); Assert.Equal(151 + 390 - 236, s.Box.X);
            s.Key(KeyE, Cmd);

            (x, y, w, h) = s.Box;                                               // clicked: chosen; its corner brought in
            s.Pick();
            Assert.Equal((14, 13), s.Chosen);
            s.Drag(x + w - 1, y + h - 1, x + w - 1 - 20, y + h - 1);            // (in the middle: both its sides move)
            Assert.Equal(50, s.Looks[13]);
            Assert.Equal((151 + 98, 195, 98), (s.Box.X, s.Box.W, s.Box.H));
            s.Key(KeyZ, Cmd); Assert.Equal((0, 236), (s.Looks[13], s.Box.W));
            s.Key(KeyZ, Cmd, Shift); Assert.Equal((50, 195), (s.Looks[13], s.Box.W));
            s.Pick();
            s.Key(Comma, Cmd, Shift); Assert.Equal(45, s.Looks[13]);
            s.Key(Period, Cmd, Shift); s.Key(Period, Cmd, Shift); Assert.Equal(55, s.Looks[13]);

            s.Key(Backspace);                                                   // gone, and back as it was
            Assert.Equal("The bracket:\n\n\n", s.Text);
            s.Key(KeyZ, Cmd);
            Assert.Equal(("The bracket:\n□\n\n", 55), (s.Text, s.Looks[13]));
            Assert.Equal(Red, s.Pixel(s.Box.X + s.Box.W / 4, s.Box.Y + s.Box.H * 7 / 10));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Pictures_are_saved_with_the_text_and_opened_again_and_plain_text_has_none()
    {
        var dir = Drive();
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "photo.png"), Halves(300, 151));
            using (var s = new Session(dir))
            {
                s.Type("One"); s.Place("sketch"); s.Type("Two"); s.Place("photo"); s.Type("Three");
                Assert.Equal("One\n□\nTwo\n□\nThree\n", s.Text);
                s.Pick(); s.Key(Comma, Cmd, Shift);
                s.SaveAs("news");
            }
            var file = File.ReadAllBytes(Path.Combine(dir, "news.n68w"));
            var (text, styles, looks, pictures) = Read(file);
            Assert.Equal("One\n□\nTwo\n□\nThree\n", text);
            Assert.Equal([0, 1], pictures.Keys.Order().ToArray());
            Assert.Equal((0, 1), (styles[4], styles[10]));                      // which picture each mark is
            Assert.Equal(0, looks[4]); Assert.InRange(looks[10], 1, 99);
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "photo.png")), pictures[1]);
            Assert.Equal(VP.Sketch().Bytes(), pictures[0]);

            using (var s = new Session(dir))                                    // opened: the same, and saved again the same
            {
                s.Open("news");
                Assert.Equal("One\n□\nTwo\n□\nThree\n", s.Text);
                s.M.Input.MouseMove(320, 200); s.M.Input.Wheel(-20); s.Frames(6); s.M.Input.Wheel(1); s.Frames(6);
                s.SaveAs("again");
                s.SaveAs("plain.txt");
            }
            Assert.Equal(file, File.ReadAllBytes(Path.Combine(dir, "again.n68w")));
            Assert.Equal("One\n\nTwo\n\nThree\n", File.ReadAllText(Path.Combine(dir, "plain.txt")));

            // One deleted is not saved any more; one whose bytes are broken is a frame, and the rest is there
            using (var s = new Session(dir))
            {
                s.Open("news");
                s.Key(Down, Cmd); for (var i = 0; i < 7; i++) s.Key(Backspace);
                Assert.Equal("One\n□\nTwo\n\n", s.Text);
                s.SaveAs("less");
            }
            Assert.Equal([0], Read(File.ReadAllBytes(Path.Combine(dir, "less.n68w"))).Pictures.Keys);
            var broken = (byte[])file.Clone();
            broken[file.AsSpan().IndexOf("N68V"u8)] = 0;
            File.WriteAllBytes(Path.Combine(dir, "broken.n68w"), broken);
            File.WriteAllBytes(Path.Combine(dir, "cut.n68w"), file[..^200]);
            using (var s = new Session(dir))
            {
                s.Open("broken");
                Assert.Equal("One\n□\nTwo\n□\nThree\n", s.Text);
                Assert.Equal(36, s.Tops[2] - s.Tops[1]);                         // (three lines high)
            }
            using (var s = new Session(dir)) { s.Open("cut"); Assert.Equal("One\n□\nTwo\n□\nThree\n", s.Text); }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void What_was_copied_elsewhere_is_pasted_a_drawing_as_its_lines_and_else_as_its_pixels()
    {
        var dir = Drive();
        try
        {
            VP.Sketch(77).OnScrap(dir, 77);
            using (var s = new Session(dir))
            {
                s.Key(KeyV, Cmd); s.Frames(30);                                 // no letters copied: the drawing, by its number
                Assert.Equal("□\n\n", s.Text);
                Assert.Equal((236, 118), (s.Box.W, s.Box.H));
                Assert.Equal(Red, s.Pixel(s.Box.X + 59, s.Box.Y + 82));
                VP.Sketch(78).OnScrap(dir, 77);                                 // another drawing copied since: the pixels
                s.Key(KeyV, Cmd); s.Frames(30);
                Assert.Equal("□\n□\n\n", s.Text);
                Assert.Equal((40, 20), (s.Box.W, s.Box.H));
                Assert.Equal(Orange, s.Pixel(s.Box.X + 20, s.Box.Y + 10));
                s.M.Host.Clipboard = "words"u8.ToArray();                       // and letters, when they were copied last
                s.Key(KeyV, Cmd); s.Frames(30);
                Assert.Equal("□\n□\nwords\n", s.Text);
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_picture_copied_here_is_pasted_as_it_was_alone_or_among_letters_and_is_there_for_other_programs()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type("One"); s.Place("sketch"); s.Type("Two");
            s.Pick();
            s.Key(Comma, Cmd, Shift);
            var size = s.Looks[4];
            Assert.InRange(size, 50, 60);
            s.M.Host.Clipboard = "old"u8.ToArray();
            s.Key(KeyC, Cmd); s.Frames(20);
            Assert.Empty(s.M.Host.Clipboard);
            var pixels = File.ReadAllBytes(Path.Combine(dir, "system", "scrap.n68i"));
            var drawing = VP.Read(File.ReadAllBytes(Path.Combine(dir, "system", "scrap.n68d")));
            Assert.Equal("N68I", Encoding.ASCII.GetString(pixels, 0, 4));
            Assert.Equal("DRAF", Encoding.ASCII.GetString(pixels, 32, 4));
            Assert.Equal(BinaryPrimitives.ReadUInt32BigEndian(pixels.AsSpan(36)), drawing.Stamp);
            Assert.Equal(VP.Sketch().Bytes(), (drawing with { Stamp = 0 }).Bytes());

            s.Key(Down, Cmd); s.Key(KeyV, Cmd); s.Frames(30);                   // alone: under the last line, as large
            Assert.Equal("One\n□\nTwo\n□\n\n", s.Text);
            Assert.Equal(size, s.Looks[10]);
            Assert.Equal(s.Styles[4], s.Styles[10]);                            // (the same picture: once in the file)

            s.Key(KeyA, Cmd); s.Key(KeyX, Cmd);                                 // all cut, and pasted twice
            Assert.Equal("\n", s.Text);
            Assert.Equal("One\n\nTwo\n\n", Encoding.UTF8.GetString(s.M.Host.Clipboard));
            s.Place("sketch");                                                  // (one placed between: not over what was cut)
            s.Key(KeyV, Cmd); s.Frames(30);
            Assert.Equal("□\nOne\n□\nTwo\n□\n\n", s.Text.TrimEnd('\n') + "\n\n");
            Assert.NotEqual(s.Styles[0], s.Styles[6]);
            Assert.Equal((size, size), (s.Looks[6], s.Looks[12]));
            s.SaveAs("both");
            Assert.Equal(2, Read(File.ReadAllBytes(Path.Combine(dir, "both.n68w"))).Pictures.Count);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_picture_file_dropped_on_the_window_is_in_the_text_and_one_that_cannot_be_there_says_why()
    {
        var dir = Drive();
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "photo.png"), Halves(300, 151));
            using var s = new Session(dir);
            string Msg() { var at = (uint)s.Long("msg"); var b = new List<byte>(); while (at != 0 && s.M.Bus.Read8(at) is not 0 and var c) { b.Add((byte)c); at++; } return Encoding.UTF8.GetString([.. b]); }
            s.Type("One");
            s.Press(250, 53); s.Drag(221, 90, 540, 200, 20); s.Frames(60);      // photo.png's icon, the folder's window in front
            Assert.Equal("One\n□\n\n", s.Text);
            Assert.Equal((300, 151), (s.Box.W, s.Box.H));                       // (60 pixels an inch: as on the screen)
            s.Press(560, 82); s.Frames(10);                                     // (Write in front)

            File.WriteAllBytes(Path.Combine(dir, "bad.png"), Halves(20, 10)[..40]);
            File.WriteAllBytes(Path.Combine(dir, "large.png"), Halves(2000, 20));
            File.WriteAllBytes(Path.Combine(dir, "old.n68d"), VP.Sketch().File()[..32]);
            foreach (var (name, says) in new[] { ("bad", "That picture could not be read"), ("large", "That picture is too large: 1920 by 1200 pixels at most"),
                ("old", "There is no picture in that drawing yet: open it in Draft, and save it") })
            {
                s.Place(name);
                Assert.Equal(("One\n□\n\n", says), (s.Text, Msg()));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Pages_break_before_a_picture_that_does_not_fit_and_one_taller_than_the_window_is_scrolled_through()
    {
        var dir = Drive();
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "tall.png"), Halves(300, 400));
            File.WriteAllBytes(Path.Combine(dir, "long.png"), Halves(100, 1200));
            using var s = new Session(dir);
            s.Type("One"); s.Place("tall"); s.Type("Two"); s.Place("tall"); s.Type("Three");
            Assert.Equal("One\n□\nTwo\n□\nThree\n", s.Text);
            Assert.Equal([0, 0, 0, 1, 1], s.Pages);                             // 40 lines each: the second on a page of its own
            Assert.Equal(480, s.Tops[2] - s.Tops[1]);                           // (400 pixels at 60 an inch: 480 of the page's)

            s.M.Input.MouseMove(320, 200); s.Key(Up, Cmd); s.Frames(10);
            Assert.Equal((0, 0), (s.Long("top"), s.Long("top_px")));
            int Down1() { var y = s.Tops[s.Long("top")] + s.Long("top_px"); s.M.Input.Wheel(-1); s.Frames(4); return s.Tops[s.Long("top")] + s.Long("top_px") - y; }
            var steps = Enumerable.Range(0, 8).Select(_ => Down1()).ToList();
            Assert.Single(steps.Distinct());                                    // as far each time, through the picture too
            Assert.Equal(1, s.Long("top")); Assert.InRange(s.Long("top_px"), 1, 479);
            var (x, y, w, _) = s.Box;
            Assert.True(y < 138);                                               // (its top is above the window)
            Assert.Equal((Red, 0x0033BFu), (s.Pixel(x + w / 4, 200), s.Pixel(x + w * 3 / 4, 200)));
            Assert.NotEqual(Red, s.Pixel(x + w / 4, 134));                      // nothing of it on the ruler, or on the status line
            Assert.NotEqual(Red, s.Pixel(x + w / 4, 300));
            s.M.Input.Wheel(-200); s.Frames(10);                                // to the end, and back
            Assert.Equal(3, s.Long("top")); var end = s.Long("top_px"); Assert.True(end > 300);
            s.M.Input.Wheel(-5); s.Frames(6); Assert.Equal(end, s.Long("top_px"));
            s.M.Input.Wheel(200); s.Frames(10); Assert.Equal((0, 0), (s.Long("top"), s.Long("top_px")));
            s.Drag(606, 150, 606, 215); Assert.InRange(s.Tops[s.Long("top")] + s.Long("top_px"), 300, 700);     // by its thumb

            for (var i = 0; i < 4; i++) { s.Key(Down); Assert.InRange(s.Tops[s.Long("top")] + s.Long("top_px"), 0, s.Tops[^1]); }
            s.Type("!");                                                        // the cursor where it is typed is seen
            Assert.Equal("One\n□\nTwo\n□\n!Three\n", s.Text.Replace("Three!", "!Three"));

            s.Place("long");                                                    // no taller than a page
            var line = s.Text[..s.Text.LastIndexOf('□')].Count(c => c == '\n');
            Assert.Equal(54 * 12, s.Tops[line + 1] - s.Tops[line]);
            Assert.InRange(s.Box.H, 530, 540);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_text_has_64_pictures_at_most_and_the_place_of_one_no_longer_there_is_used_again()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            for (var i = 0; i < 64; i++) s.Place("sketch");
            Assert.Equal(64, s.Text.Count(c => c == '□'));
            Assert.Equal(Enumerable.Range(0, 64), s.Text.Select((c, i) => (c, i)).Where(p => p.c == '□').Select(p => (int)s.Styles[p.i]));
            var text = s.Text;
            s.Place("sketch");
            Assert.Equal(text, s.Text);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("0", 9, 0)]
    [InlineData("32", 24, 0)]
    [InlineData("64", 300, 0)]
    [InlineData("64", 300, 2)]                                                  // (its lines twice as far apart)
    [InlineData("96", Nova68.Printer.PrintJob.ColourLaser, 0)]
    public void Printed_a_picture_is_as_large_as_it_is_and_the_lines_after_it_are_where_they_were_on_the_page(string printer, int pins, int spacing)
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), printer);
            File.WriteAllBytes(Path.Combine(dir, "tall.png"), Halves(300, 400));
            byte[] prn;
            using (var s = new Session(dir))
            {
                s.M.Bus.Write16(s.At("spacing"), (ushort)spacing);
                s.Type("One"); s.Place("sketch"); s.Type("Two"); s.Key(Return); s.Type("Four"); s.Place("tall"); s.Type("Three");
                Assert.Equal([0, 0, 0, 0, 1, 1], s.Pages);                      // (1, 12, 2 and 40 lines of 54: the second on the next page)
                s.SaveAs("page");
                s.Key(KeyP, Cmd); s.Frames(20); s.Key(Return);
                var outs = Path.Combine(dir, "Printouts");
                for (var i = 0; i < 300 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "*.prn").Any()); i++) s.Frames(10);
                prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "*.prn")));
            }
            var job = Nova68.Printer.PrintJob.Print(prn, pins: pins);
            Assert.Equal(2, job.Pages);
            // its dots, or a laser printer's marks: where each is on the paper in inches, and its colour
            var all = job.Laser ? job.Marks.Select(m => (m.X, m.Y, R: m.X + m.W, B: m.Y + m.H, m.Colour)).ToList()
                : job.Dots.Select(d => (d.X, d.Y, R: d.X, B: d.Y, d.Colour)).ToList();
            var first = all.Min(d => d.Y);                                      // "One"'s letters: then two lines down
            var Line = (2 + spacing) / 12f; var (small, large) = spacing == 0 ? (12, 40) : (6, 20);
            var sketch = all.Where(d => d.Y > first + Line * 0.95f && d.Y < first + (small + 1 - 0.2f / (1 + spacing)) * Line).ToList();
            float l = sketch.Min(d => d.X), t = sketch.Min(d => d.Y), r = sketch.Max(d => d.R), b = sketch.Max(d => d.B);
            Assert.InRange(r - l, 98.5f / 25.4f - 0.03f, 98.5f / 25.4f + 0.03f);
            Assert.InRange(b - t, 48.5f / 25.4f - 0.03f, 48.5f / 25.4f + 0.03f);
            // "Two" thirteen lines under "One", as if twelve lines of letters had been there
            var two = all.Where(d => d.Y > first + (small + 1 - 0.2f / (1 + spacing)) * Line && d.Y < first + (small + 2) * Line).Min(d => d.Y);
            Assert.InRange(two - first, (small + 1) * Line - 0.02f, (small + 1) * Line + 0.02f);
            // the next page: the picture from its top, 5 inches wide and 6 2/3 high, then "Three", and the page's number
            var top = all.Where(d => d.Y > 11).Min(d => d.Y);
            var tall = all.Where(d => d.Y > 11 && d.Y < top + (large - 0.5f) * Line).ToList();
            Assert.InRange(tall.Max(d => d.R) - tall.Min(d => d.X), 4.95f, 5.03f);
            Assert.InRange(top, 11.9f, 12.1f);
            var three = all.Where(d => d.Y > top + (large + 0.1f) * Line).Min(d => d.Y);
            Assert.InRange(three - top, large * Line, (large + 1) * Line);
            if (job.InColour)                                                   // its triangle red, its line blue; the letters black
            {
                byte[] At(float x, float y) => Nova68.Printer.Paper.Render(job, x, y, 1, 1, 100, kind: Nova68.Printer.PaperKind.Laser)[..3];
                var red = At(l + (r - l) * 0.25f, t + (b - t) * 0.7f);
                Assert.True(red[0] > 180 && red[1] < 90 && red[2] < 90, string.Join(" ", red));
                Assert.DoesNotContain(all, d => d.Colour != 0 && d.Y < first + Line * 0.9f);
            }
            else Assert.All(all, d => Assert.Equal(0, d.Colour));
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>With letters in fonts: every line as wide on the paper, and as far down it, as on the screen; the
    /// typewriter's letters, the printer's own, on the same line as the others; a picture where it is.</summary>
    [Theory]
    [InlineData("0", 9, 0)]
    [InlineData("32", 24, 1)]
    [InlineData("64", 300, 0)]
    [InlineData("64", 300, 2)]
    [InlineData("96", Nova68.Printer.PrintJob.ColourLaser, 0)]
    public void Letters_in_fonts_are_printed_where_they_are_on_the_screen(string printer, int pins, int spacing)
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), printer);
            byte[] prn;
            int[] tops, bases, pages;
            var wide = new List<(float L, float R)>();
            using (var s = new Session(dir))
            {
                s.M.Bus.Write16(s.At("spacing"), (ushort)spacing);
                s.Look(1, 9); s.Type("HHH HH"); s.Key(Return);                                  // 0: 24 points
                s.Look(1, 0); s.Type(string.Concat(Enumerable.Repeat("HHHH HH ", 13)) + "H"); s.Key(Return);      // 1–2: twelve, two lines
                s.Type("HHH"); s.Look(0, 0); s.Type("HHH "); s.Look(1, 6); s.Type("HH"); s.Look(0, 0, 1); s.Type(" HH"); s.Key(Return);     // 3
                s.Look(1, 0, 4); s.Type("HHHH"); s.Look(1, 0); s.Key(Return);                   // 4: underlined
                s.Place("sketch"); s.Type("HH H");                                              // 5, 6
                var lines = s.Pages.Length;
                Assert.Equal(7, lines);
                while (s.Pages[^1] == 0) s.Key(Return);
                s.Look(1, 12); s.Type("HH");                                                    // on the next page: 36 points
                (tops, bases, pages) = (s.Tops, s.Bytes("lbase"), s.Pages);
                s.Key(Up, Cmd); s.Frames(20);
                for (var i = 0; i < 4; i++)
                {
                    // (the text's left edge is at 151, where the cursor is, its first line's top at 150)
                    var xs = Enumerable.Range(152, 400).Where(x => Enumerable.Range(152 + tops[i], tops[i + 1] - tops[i] - 3).Any(y => (s.Pixel(x, y) & 0xFF) < 0xD0)).ToList();
                    wide.Add(((xs.Min() - 151) / 60f, (xs.Max() + 1 - 151) / 60f));
                }
                s.SaveAs("page");
                s.Key(KeyP, Cmd); s.Frames(20); s.Key(Return);
                var outs = Path.Combine(dir, "Printouts");
                for (var i = 0; i < 300 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "*.prn").Any()); i++) s.Frames(10);
                prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "*.prn")));
            }
            var job = Nova68.Printer.PrintJob.Print(prn, pins: pins);
            Assert.Equal(2, job.Pages);
            var all = job.Laser ? job.Marks.Select(m => (m.X, m.Y, R: m.X + m.W, B: m.Y + m.H)).ToList()
                : job.Dots.Select(d => (d.X, d.Y, R: d.X, B: d.Y)).ToList();
            // each line's baseline: the lines as far apart as asked for, the picture as high as it is (fewer of them)
            float Down(int line) => 1f + (tops[line] - tops[Array.IndexOf(pages, pages[line])] - (line == 6 ? 144 - 288 / (2 + spacing) : 0)) * (2 + spacing) / 144f
                + bases[line] / 72f + 11 * pages[line];
            List<(float X, float Y, float R, float B)> Line(int i) => all.Where(d => d.B < Down(i) + 0.03f && d.Y > Down(i) - bases[i] / 72f).ToList();
            var left = Line(0).Min(d => d.X) - wide[0].L;                                       // the paper's margin
            for (var i = 0; i < 4; i++)
            {
                var ink = Line(i);
                Assert.InRange(ink.Max(d => d.B), Down(i) - 0.012f, Down(i) + 0.012f);
                Assert.InRange(ink.Min(d => d.X) - left, wide[i].L - 0.03f, wide[i].L + 0.03f);
                Assert.InRange(ink.Max(d => d.R) - left, wide[i].R - (i == 3 ? 0.04f : 0.03f), wide[i].R + (i == 3 ? 0.05f : 0.035f));      // (the printer's bold is wider)
            }
            // the typewriter's letters among the others, all on their line
            foreach (var part in Line(3).GroupBy(d => (int)((d.X - left) / 0.12f)))
                if (part.Count() > 12) Assert.InRange(part.Max(d => d.B), Down(3) - 0.015f, Down(3) + 0.012f);
            var under = all.Where(d => d.Y > Down(4) + 0.005f && d.Y < Down(4) + 0.04f).ToList();
            Assert.InRange(under.Max(d => d.R) - under.Min(d => d.X), 0.45f, 0.51f);
            var sketch = all.Where(d => d.Y > Down(4) + 0.05f && d.B < Down(6) - bases[6] / 72f).ToList();
            Assert.InRange(sketch.Max(d => d.R) - sketch.Min(d => d.X), 98.5f / 25.4f - 0.03f, 98.5f / 25.4f + 0.03f);
            Assert.InRange(Line(6).Max(d => d.B), Down(6) - 0.012f, Down(6) + 0.012f);
            var last = Array.FindLastIndex(pages, p => p == 1);
            Assert.InRange(Line(last).Max(d => d.B), Down(last) - 0.012f, Down(last) + 0.012f);
            Assert.InRange(Line(last).Max(d => d.B) - Line(last).Min(d => d.Y), 0.29f, 0.36f);  // (a capital of 36 points)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Letters_chosen_with_a_picture_get_a_font_and_the_picture_keeps_its_size()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type("One"); s.Place("sketch"); s.Type("Two");
            s.Pick(); s.Key(Comma, Cmd, Shift);
            var (style, look) = (s.Styles[4], s.Looks[4]);
            s.Key(KeyA, Cmd);
            s.Key(0x05, Cmd);                                                   // bold, then larger: the letters
            s.Key(Period, Cmd, Shift);
            Assert.Equal((style, look), (s.Styles[4], s.Looks[4]));
            Assert.All(new[] { 0, 1, 2, 6, 7, 8 }, i => Assert.Equal((1, 5), (s.Styles[i] & 7, s.Looks[i] & 15)));
            Assert.Equal((236 * look * 390 / 100 / 236 + 1) / 4, (s.Box.W + 1) / 4);
        }
        finally { Directory.Delete(dir, true); }
    }
}
