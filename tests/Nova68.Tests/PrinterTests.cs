using System.Text;
using Nova68.Core;
using Nova68.Printer;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class PrinterTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static PrintJob Print(string text) => PrintJob.Print(Encoding.Latin1.GetBytes(text));

    [Fact]
    public void The_printer_strikes_letters_line_by_line_both_ways_graphics_one_way_at_its_speed_and_feeds_its_pages()
    {
        var job = Print("HELLO\r\nWORLD\r\n");
        Assert.Equal(2, job.Passes.Count);
        Assert.True(job.Passes[0].X1 > job.Passes[0].X0);                       // left to right …
        Assert.True(job.Passes[1].X1 < job.Passes[1].X0);                       // … and back again, printing
        Assert.Equal(job.Passes[0].X1, job.Passes[1].X0, 2);                    // (from where it was)
        Assert.Empty(job.Returns);
        var times = job.Dots.Select(d => d.Time).ToList();                      // struck as the head comes to them
        Assert.Equal(times.Order(), times);
        Assert.True(job.Dots.Last().X < job.Dots[^40].X);
        var far = Print("HELLO\r\n" + new string(' ', 60) + "WORLD\r\nX\r\n");  // the end of a line it is nearer: it starts there
        Assert.True(far.Passes[1].X1 > far.Passes[1].X0);                       // (WORLD far to the right: its left end nearer)
        Assert.Equal(2, far.Returns.Count);                                     // the carriage taken there, not printing, and back for X
        Assert.InRange(far.Returns[0].T0, far.Passes[0].T1 - 0.001f, far.Passes[1].T0);
        Assert.True(far.Returns[0].X1 > far.Returns[0].X0 && far.Returns[1].X1 < far.Returns[1].X0);
        var bars = "\u001bK\u0004\u0000\u00ff\u0081\u0081\u00ff\r\n";
        var graphics = Print("HELLO\r\n" + bars + bars);                        // graphics: always left to right
        Assert.All(graphics.Passes, p => Assert.True(p.X1 > p.X0));
        Assert.Equal(2, graphics.Returns.Count);                                // the carriage brought back for each
        Assert.All(graphics.Returns, r => Assert.True(r.X1 < r.X0));
        Assert.All(job.Dots, d => Assert.InRange(d.X, PrintJob.LeftMargin - 0.01f, PrintJob.LeftMargin + 0.5f));
        var line = job.Passes[0];                                               // 80 characters a second
        Assert.InRange(line.T1 - line.T0, 0.4f / PrintJob.HeadSpeed, 0.5f / PrintJob.HeadSpeed);
        Assert.Equal(1, job.Pages);
        var lines = string.Concat(Enumerable.Range(0, 70).Select(i => $"line {i}\r\n"));
        Assert.Equal(2, Print(lines).Pages);                                    // 60 lines to a sheet
        Assert.Equal(2, Print("one\fTWO\r\n").Pages);                           // a form feed: the next
        Assert.Equal(1, Print("one\r\n\f").Pages);                              // (but not an empty one)
        var plain = Print("B").Dots.Count;
        Assert.Equal(plain * 2, Print("\u001bEB").Dots.Count);                   // bold: each dot twice
        Assert.True(Print("\u001b-\u0001B").Dots.Count > plain);                    // underlined: a line under it
        Assert.Equal(Print("\u00e5").Dots.Count, PrintJob.Print([0xC3, 0xA5]).Dots.Count);   // UTF-8 as Latin-1 (å)
    }

    [Fact]
    public void The_printers_sound_is_made_as_it_plays_the_same_each_time_and_the_head_heard_where_it_is()
    {
        var job = Print("HELLO\r\n" + new string(' ', 70) + "WORLD\r\n\f");
        using var sound = new PrinterSound(job);
        Assert.Equal(PrinterSound.SampleRate, sound.Rate);
        Assert.InRange(sound.Frames, (long)(job.Duration * 44100), (long)((job.Duration + 1) * 44100));
        short[] All()
        {
            var all = new List<short>();
            var part = new short[2 * 500];
            int n;
            while ((n = sound.Read(part, 500)) > 0) all.AddRange(part.AsSpan(0, n * 2));
            return [.. all];
        }
        var first = All();
        Assert.Equal(sound.Frames * 2, first.Length);                          // all of it, then its end
        Assert.Equal(0, sound.Read(new short[2], 1));
        sound.Rewind();
        Assert.Equal(first, All());                                             // again: the same
        double Loud(float t0, float t1, int side)
        {
            double sum = 0;
            for (var i = (int)(t0 * 44100); i < (int)(t1 * 44100); i++) sum += (double)first[2 * i + side] * first[2 * i + side];
            return Math.Sqrt(sum / ((t1 - t0) * 44100));
        }
        var (hello, world) = (job.Passes[0], job.Passes[1]);
        Assert.True(Loud(hello.T0, hello.T1, 0) > 1000);                        // the pins: heard …
        Assert.True(Loud(hello.T0, hello.T1, 0) > Loud(hello.T0, hello.T1, 1) * 1.2);   // … at the left, where HELLO is,
        Assert.True(Loud(world.T0, world.T1, 1) > Loud(world.T0, world.T1, 0) * 1.2);   // and at the right
        var feed = job.Feeds[^1];                                               // the form feed: the paper's motor, quieter than the pins
        Assert.InRange(Loud(feed.T0 + 0.2f, feed.T1 - 0.2f, 0), 300, Loud(hello.T0, hello.T1, 0));
        Assert.True(Loud(job.Duration + 0.4f, job.Duration + 0.55f, 0) < 300);  // and then quiet
    }

    [Fact]
    public void A_24_pin_head_prints_the_same_letters_with_their_strokes_whole_slower_and_sideways_too()
    {
        var text = Encoding.Latin1.GetBytes("HELLO, World\r\n\u000fcondensed\u0012 \u001b4italic\u001b5\r\n");
        var draft = PrintJob.Print(text);
        var fine = PrintJob.Print(text, pins: 24);
        Assert.Equal(9, draft.Pins);
        Assert.Equal(24, fine.Pins);
        Assert.All(draft.Dots, d => Assert.False(d.Fine));
        Assert.All(fine.Dots, d => Assert.True(d.Fine));                // its thinner pins
        Assert.True(fine.Dots.Count > draft.Dots.Count * 2);            // close together: the strokes whole
        Assert.All(fine.Dots, d => Assert.Equal(MathF.Round((d.Y - PrintJob.TopMargin) * 180), (d.Y - PrintJob.TopMargin) * 180, 2));   // on its rows, 1/180 inch
        Assert.InRange(fine.Dots.Min(d => d.X) - draft.Dots.Min(d => d.X), -0.02f, 0.02f);     // the letters where they were …
        Assert.InRange(fine.Dots.Max(d => d.X) - draft.Dots.Max(d => d.X), -0.02f, 0.02f);
        Assert.InRange(fine.Dots.Max(d => d.Y) - draft.Dots.Max(d => d.Y), -0.02f, 0.04f);     // (its comma's tail a little longer)
        int Top(PrintJob job) => job.Dots.Where(d => d.Y < PrintJob.TopMargin + 0.009f && d.X < PrintJob.LeftMargin + 0.1f).Select(d => d.X).Distinct().Count();
        Assert.Equal(2, Top(draft));                                    // H's top: 9 pins strike its two uprights, a dot each;
        Assert.InRange(Top(fine), 8, 16);                               // 24 its own letter's serifs, a line across each
        var o = PrintJob.Print("o"u8, pins: 24).Dots;                   // its own letters: an o is round, nothing struck in its middle
        var (cx, cy) = ((o.Min(d => d.X) + o.Max(d => d.X)) / 2, (o.Min(d => d.Y) + o.Max(d => d.Y)) / 2);
        Assert.InRange(o.Max(d => d.X) - o.Min(d => d.X), 0.055f, 0.075f);
        Assert.InRange(o.Max(d => d.Y) - o.Min(d => d.Y), 0.055f, 0.075f);
        Assert.All(o, d => Assert.InRange(MathF.Sqrt((d.X - cx) * (d.X - cx) + (d.Y - cy) * (d.Y - cy)), 0.02f, 0.04f));
        for (var code = 33; code < 256; code++)                         // a letter for each of Latin-1's, the Swedish ones too
        {
            if (code is >= 127 and <= 160 or 0xAD) continue;
            Assert.True(PrintJob.Print([(byte)code], pins: 24).Dots.Count > 3, $"no letter for {code}");
        }
        Assert.True(PrintJob.Print([0xC5], pins: 24).Dots.Min(d => d.Y) < PrintJob.Print("A"u8, pins: 24).Dots.Min(d => d.Y) + 0.004f);   // Å: its ring within the line
        Assert.Empty(PrintJob.Print(" "u8, pins: 24).Dots);
        Assert.Equal(draft.Passes.Count, fine.Passes.Count);
        Assert.True(fine.Duration > draft.Duration);                    // … and printed slower
        var across = fine.Dots.Where(d => d.Y < PrintJob.TopMargin + 0.12f).Select(d => d.X).Distinct().Order().ToList();
        Assert.InRange(across.Zip(across.Skip(1), (a, b) => b - a).Where(gap => gap < 0.02f).Max(), 0.004f, 1 / 150f);   // a column each 1/180 inch
        Assert.Equal(2, PrintJob.Print(PrintJob.FromText("one\fTWO"), pins: 24).Pages);
        var turned = PrintJob.Print(text, landscape: true, pins: 24);  // sideways: bands of its 24 rows
        Assert.All(turned.Dots, d => Assert.True(d.Fine));
        Assert.InRange(turned.Dots.Count, fine.Dots.Count / 2, fine.Dots.Count * 2);
        Assert.True(turned.Passes.Count < PrintJob.Print(text, landscape: true).Passes.Count);
        var printer = new DotMatrixPrinter { Pins = 24 };
        Assert.Equal(24, ((Printout)printer.Open(text)).Job.Pins);
        Assert.StartsWith("%PDF-1.4", Encoding.Latin1.GetString(printer.Pdf(text)));
    }

    [Fact]
    public void A_laser_printer_prints_a_sheet_at_a_time_its_letters_and_pictures_whole_at_300_dots_an_inch()
    {
        var text = PrintJob.FromText("Hello, laser\nline two");
        var job = PrintJob.Print(text, pins: 300);
        Assert.True(job.Laser);
        Assert.Empty(job.Dots);                                         // nothing struck: no head, no passes
        Assert.Empty(job.Passes);
        Assert.Empty(job.Returns);
        Assert.NotEmpty(job.Marks);
        Assert.Single(job.Feeds);                                       // the sheet, through it once: 8 a minute
        Assert.Equal(PrintJob.WarmUp, job.Feeds[0].T0, 3);
        Assert.Equal(PrintJob.PageHeight / PrintJob.SheetSpeed, job.Feeds[0].T1 - job.Feeds[0].T0, 3);
        Assert.All(job.Marks, m =>                                      // its toner: on the 300 dots an inch, on the sheet
        {
            Assert.InRange(MathF.Abs(m.X * 300 - MathF.Round(m.X * 300)), 0, 0.01f);
            Assert.InRange(MathF.Abs(m.Y * 300 - MathF.Round(m.Y * 300)), 0, 0.01f);
            Assert.InRange(m.X, Paper.LaserLeft, Paper.LaserLeft + Paper.LaserWidth);
            Assert.InRange(m.Time, job.Feeds[0].T0, job.Feeds[0].T1);  // (out with its part of the sheet, top first)
        });
        Assert.True(job.Marks.Zip(job.Marks.Skip(1), (a, b) => a.Y <= b.Y && a.Time <= b.Time).All(ok => ok));
        // the same letters as 24 pins': as wide and as high, where they stand
        var fine = PrintJob.Print(text, pins: 24);
        Assert.InRange(job.Marks.Min(m => m.X) - fine.Dots.Min(d => d.X), -0.01f, 0.01f);
        Assert.InRange(job.Marks.Max(m => m.X + m.W) - fine.Dots.Max(d => d.X), -0.01f, 0.012f);
        Assert.InRange(job.Marks.Min(m => m.Y) - fine.Dots.Min(d => d.Y), -0.01f, 0.01f);
        Assert.Equal(2, PrintJob.Print(PrintJob.FromText("one\fTWO"), pins: 300).Pages);
        Assert.Equal(2, PrintJob.Print(PrintJob.FromText("one\fTWO"), pins: 300).Feeds.Count);

        // graphics: a dot the whole square of its row and column (72 an inch: 4 or 5 of the printer's dots),
        // black where they are next to each other; a colour ribbon's ink a grey, a smaller square
        byte[] Picture(byte ink) => [27, (byte)'r', ink, 27, (byte)'*', 5, 4, 0, 0xFF, 0xFF, 0xFF, 0xFF];
        var black = PrintJob.Print(Picture(0), pins: 300);
        Assert.Equal(32, black.Marks.Count);
        Assert.Equal(4 / 72f * 8 / 72f, black.Marks.Sum(m => m.W * m.H), 3);
        // (printed between the rows, the paper fed a third of one, as Folio prints: a dot as high as that)
        byte[] between = [27, (byte)'*', 3, 2, 0, 0x80, 0x80, 13, 27, (byte)'J', 1, 27, (byte)'*', 3, 2, 0, 0x80, 0x80, 13, 27, (byte)'J', 1];
        var close = PrintJob.Print(between, pins: 300);
        Assert.Equal(4, close.Marks.Count);
        Assert.InRange(close.Marks.Sum(m => m.W * m.H), 2 / 240f * 2 / 216f * 0.6f, 2 / 240f * 2 / 216f * 1.5f);     // (on its own dots)
        Assert.All(close.Marks, m => Assert.InRange(m.H, 1 / 300f - 1e-5f, 2 / 300f + 1e-5f));
        // … made for pins, whose dots run together there: said (the program that printed it prints it better for this
        // printer), as its own graphics are on pins; not a picture a dot a row, nor letters
        Assert.True(close.OtherHead);
        Assert.False(PrintJob.Print(between).OtherHead);
        Assert.False(black.OtherHead);
        Assert.False(job.OtherHead);
        byte[] lasers = [27, (byte)'*', 30, 2, 0, 0x80, 0x80, 27, (byte)'+', 8];
        Assert.False(PrintJob.Print(lasers, pins: 300).OtherHead);
        Assert.True(PrintJob.Print(lasers).OtherHead);
        Assert.True(PrintJob.Print(lasers, pins: 24).OtherHead);
        // its own graphics, ESC * 30: 300 dots an inch either way, 8 rows of its dots a column, the paper
        // on by ESC + n (n of its dots) — a band under the other without a gap, each dot one of its own
        byte[] own = [27, (byte)'*', 30, 3, 0, 0xFF, 0x81, 0xFF, 13, 27, (byte)'+', 8, 27, (byte)'*', 30, 3, 0, 0xFF, 0xFF, 0xFF];
        var sharp = PrintJob.Print(own, pins: 300);
        Assert.Equal(8 + 2 + 8 + 24, sharp.Marks.Count);
        Assert.All(sharp.Marks, m => { Assert.Equal(1 / 300f, m.W, 5); Assert.Equal(1 / 300f, m.H, 5); });
        Assert.Equal(16, sharp.Marks.Select(m => MathF.Round(m.Y * 300)).Distinct().Count());
        Assert.Equal(15 / 300f, sharp.Marks.Max(m => m.Y) - sharp.Marks.Min(m => m.Y), 4);
        Assert.Equal(3 / 300f, sharp.Marks.Max(m => m.X + m.W) - sharp.Marks.Min(m => m.X), 4);
        var page = Paper.Render(sharp, PrintJob.LeftMargin, PrintJob.TopMargin, 3, 16, 300, kind: PaperKind.Laser);
        for (var i = 0; i < 16 * 3; i++) Assert.Equal(i is >= 3 + 1 and < 7 * 3 && i % 3 == 1, page[i * 3] > 128);      // (the hole in its first band: paper)
        var struck = PrintJob.Print(own);                               // (pins strike them where they are, as they can)
        Assert.Equal(42, struck.Dots.Count);
        Assert.Equal(15 / 300f, struck.Dots.Max(d => d.Y) - struck.Dots.Min(d => d.Y), 4);
        Assert.InRange(PrintJob.Print([.. own, .. Picture(0)], pins: 300).Marks.Max(m => m.H), 3.9f / 300, 5.1f / 300);    // (ESC + : no row for the pins' graphics, still 1/72 inch)
        var yellow = PrintJob.Print(Picture(4), pins: 300);
        Assert.InRange(yellow.Marks.Sum(m => m.W * m.H) / black.Marks.Sum(m => m.W * m.H), 0.03f, 0.3f);
        var rgb = Paper.Render(black, PrintJob.LeftMargin, PrintJob.TopMargin, 16, 30, 300, kind: PaperKind.Laser);
        for (var i = 0; i < rgb.Length; i += 3) Assert.True(rgb[i] < 40, $"not black at {i / 3}");     // no paper between its squares
        var before = Paper.Render(black, PrintJob.LeftMargin, PrintJob.TopMargin, 16, 30, 300, until: 1, kind: PaperKind.Laser);
        Assert.All(before, v => Assert.True(v > 200));                  // (not out yet: nothing to see)

        // sideways: the page turned onto the sheet, as much toner
        var turned = PrintJob.Print(text, landscape: true, pins: 300);
        Assert.InRange(turned.Marks.Count, job.Marks.Count * 0.8, job.Marks.Count * 1.25);      // (its letters a little wider, as the pins print them)
        Assert.True(turned.Marks.Max(m => m.Y + m.H) - turned.Marks.Min(m => m.Y) > 1);       // (its line down the sheet)
        Assert.True(turned.Marks.Max(m => m.X + m.W) - turned.Marks.Min(m => m.X) < 0.5f);

        // watched: the sheet out of its slot, whatever the paper chosen; heard: no pins, quieter than them
        var printer = new DotMatrixPrinter { Pins = 300 };
        var printout = (Printout)printer.Open(text);
        Assert.Equal(PaperKind.Laser, printout.Paper);
        Assert.Equal(0, printout.PaperY(1), 3);
        Assert.Equal(PrintJob.PageHeight, printout.PaperY(job.Duration), 3);
        var pixels = new byte[600 * 228];
        printout.View(pixels, 600, 228, 4);
        Assert.Contains(pixels, p => p == 76 + 5 * 30 + 5 * 5 + 4);     // (the sheet's white)
        static double Loud(ISoundSource s)
        {
            var buffer = new short[8192]; double sum = 0; long n = 0; int got;
            while ((got = s.Read(buffer, 4096)) > 0) { for (var i = 0; i < got * 2; i++) sum += (double)buffer[i] * buffer[i]; n += got * 2; }
            return Math.Sqrt(sum / n);
        }
        var laser = Loud(printout.Sound());
        Assert.InRange(laser, 200, Loud(new Printout(PrintJob.Print(text)).Sound()));
        var pdf = Encoding.Latin1.GetString(printer.Pdf(text));
        Assert.Contains("/MediaBox [0 0 612 792]", pdf);                // its PDF: the sheet, at its 300 dots an inch
        Assert.Contains("/Width 2550 /Height 3300", pdf);
    }

    [Fact]
    public void A_printout_is_a_PDF_a_sheet_a_page()
    {
        var pdf = new DotMatrixPrinter().Pdf(PrintJob.FromText("Page one\fPage two"));
        var text = Encoding.Latin1.GetString(pdf);
        Assert.StartsWith("%PDF-1.4", text);
        Assert.Contains("/Count 2", text);
        Assert.EndsWith("%%EOF\n", text);
    }

    [Fact]
    public void The_printer_example_prints_a_page_into_Printouts()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-prn-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        File.Copy(Path.Combine(Root(), "HD", "examples", "asm", "printer", "printer.n68"), Path.Combine(dir, "printer.n68"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Printer = new DotMatrixPrinter();
            m.Host.BootPath = "printer.n68";
            m.Reset();
            for (var i = 0; i < 30; i++) m.RunFrame();
            var pdf = Path.Combine(dir, "Printouts", "Printer test.pdf");
            Assert.True(File.Exists(pdf));
            Assert.StartsWith("%PDF", Encoding.ASCII.GetString(File.ReadAllBytes(pdf), 0, 4));
            var prn = File.ReadAllBytes(Path.Combine(dir, "Printouts", "Printer test.prn"));
            Assert.Equal(1, PrintJob.Print(prn).Pages);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Printer_app_prints_a_printout_again_as_its_sound_plays_and_finishes_it_at_once()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "printer.app"), Path.Combine(dir, "system", "apps", "printer.app"));
        File.WriteAllBytes(Path.Combine(dir, "test.prn"), PrintJob.FromText(string.Join("\n", Enumerable.Range(1, 30).Select(i => $"Line {i}"))));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Printer = new DotMatrixPrinter();
            uint app = 0;
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(60);
            NovaOSTests.OpenSecondOf(m);                                // test.prn: opened in the Printer, its types say
            Frames(10);
            Assert.NotEqual(0u, app);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "printer.s"), options).Symbols;
            uint At(string name) => app + (uint)sym[name];
            Assert.Equal(1, m.Bus.Read16(At("ready")));                 // opened: waiting for Print
            Assert.Equal(0, m.Bus.Read16(At("printing")));
            var (top, left) = NovaOSTests.FrontOrigin(m);
            void Click(int x) { m.Input.MouseMove(left + x, top + 5 + 11); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            Click(184 + 2 * 62 + 31);                                   // Sheets: the paper, chosen first
            Assert.Equal("2", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")));
            Assert.Equal(2, m.Host.Printer!.Paper);
            var pdf = Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(dir, "test.pdf")));
            Assert.Contains("/MediaBox [0 0 612 792]", pdf);            // its PDF on it: 8.5 × 11 inches
            Assert.Equal(0, m.Bus.Read16(At("head")));                  // which printer it is: Print's sheet's to choose, only said here
            Click(374 + 46 + 23);                                       // (where its choice was: nothing there now)
            Assert.Equal("2", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")));
            Assert.Equal(9, m.Host.Printer!.Pins);
            Click(8 + 24);                                              // Print
            Assert.Equal(1, m.Bus.Read16(At("printing")));
            Assert.Equal(1, m.Bus.Read16(At("playing")));               // its sound: the clock
            var length = m.Bus.Read32(At("length"));
            Assert.InRange(length, 1000u, 20000u);
            var before = m.Bus.Read32(At("now"));
            Frames(60);
            var after = m.Bus.Read32(At("now"));
            Assert.InRange(after - before, 700u, 1300u);                // a second on
            Frames(60);
            Click(8 + 52 + 26);                                         // Finish
            Assert.Equal(0, m.Bus.Read16(At("printing")));
            Assert.Equal(0, m.Bus.Read16(At("playing")));
            Assert.Equal(length, m.Bus.Read32(At("now")));
            uint Back() => m.Bus.Read32(At("back"));
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(2); }
            Assert.Equal(0u, Back());                                   // printed: the paper pulled back to read it
            Key(0x4A);                                                  // Home: its start
            var start = Back();
            Assert.InRange(start, 72u * 3, 72u * 8);                    // (30 lines: some 5 inches, less what is in sight)
            m.Input.Wheel(-2); Frames(4);                               // the wheel down: on again, a line a step
            Assert.Equal(start - 24, Back());
            Key(0x52);                                                  // Up: a line back again
            Assert.Equal(start - 12, Back());
            Key(0x4D);                                                  // End: its end
            Assert.Equal(0u, Back());
            var knob = Printout.KnobPlace(600, 228);                    // the knob (at the printer's right), dragged down: the paper back with it
            Assert.InRange(knob.Left, 544, 560);                        // (where the app takes it: KNOB_X, KNOB_Y)
            Assert.InRange(knob.Top, 116, 125);
            m.Input.MouseMove(left + 600 - 26, top + 229); Frames(10);
            m.Input.MouseButton(0, true); Frames(3);
            m.Input.MouseMove(left + 600 - 26, top + 249); Frames(6);
            m.Input.MouseButton(0, false); Frames(4);
            Assert.Equal(40u, Back());                                  // (20 pixels: 2/72 inch each)
            Assert.Equal(0, m.Bus.Read16(At("turning")));
            Click(516 + 20);                                            // Landscape: sideways, opened again on it
            Assert.Equal("18", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")));
            Assert.True(m.Host.Printer!.Landscape);
            Assert.Equal(1, m.Bus.Read16(At("ready")));
            Assert.NotEqual(length, m.Bus.Read32(At("length")));
            Assert.Contains("/Rotate 90", Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(dir, "test.pdf"))));
            Click(8 + 24);                                              // printed sideways, to its end by itself
            length = m.Bus.Read32(At("length"));
            Frames((int)(length * 60 / 1000) + 60);
            Assert.Equal(0, m.Bus.Read16(At("printing")));
            Assert.Equal(length, m.Bus.Read32(At("now")));              // (its end shown, not its start)
        }
        finally { Directory.Delete(dir, true); }
    }

    // A drive with NovaOS, its icons and the apps named; the files given
    private static string Drive(string[] apps, params (string Name, string Text)[] files)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        foreach (var app in apps)
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", app + ".app"), Path.Combine(dir, "system", "apps", app + ".app"));
        foreach (var (name, text) in files) File.WriteAllText(Path.Combine(dir, name), text);
        return dir;
    }

    private static Machine Boot(string dir, string? program, List<string> loaded, Action<uint>? at = null)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.Printer = new DotMatrixPrinter();
        m.Host.BootPath = program;
        m.Host.AppLoaded += (path, where) => { loaded.Add(path); at?.Invoke(where); };
        m.Reset();
        for (var i = 0; i < 90; i++) m.RunFrame();
        return m;
    }

    private static void CmdP(Machine m)
    {
        void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
        m.Input.KeyDown(0xE3); Frames(2); m.Input.KeyDown(0x13); Frames(3); m.Input.KeyUp(0x13); Frames(2); m.Input.KeyUp(0xE3);
        Frames(10);
        m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28);          // Print's sheet: as it is (Return)
        Frames(90);
    }

    [Fact]
    public void Paint_prints_its_picture_as_dots_dithered_72_an_inch()
    {
        var dir = Drive(["paint", "printer"]);
        try
        {
            var loaded = new List<string>();
            uint app = 0;
            using (var m = Boot(dir, "system/apps/paint.app", loaded, a => { if (app == 0) app = a; }))
            {
                var options = new Nova68.Assembler.AssemblerOptions();
                options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
                var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "paint.s"), options).Symbols;
                var pic = m.Bus.Read32(app + (uint)sym["pic"]);
                var w = m.Bus.Read16(app + (uint)sym["pw"]);
                Assert.Equal(320, w);
                for (var y = 0; y < 20; y++)                            // a black block, 40 × 20, at 10,4
                    for (var x = 0; x < 40; x++) m.Bus.Write8(pic + (uint)((4 + y) * w + 10 + x), 76);
                CmdP(m);
            }
            var prn = File.ReadAllBytes(Path.Combine(dir, "Printouts", "Picture.prn"));
            Assert.Contains("Picture", Encoding.Latin1.GetString(prn));
            Assert.True(File.Exists(Path.Combine(dir, "Printouts", "Picture.pdf")));
            Assert.Contains("/system/apps/printer.app", loaded);
            var job = PrintJob.Print(prn);
            var dots = job.Dots.Where(d => d.Y > 0.7f).ToList();       // (below its name)
            Assert.Equal(40 * 20, dots.Count);                          // black: every dot, the white none
            Assert.Equal(39 / 72f, dots.Max(d => d.X) - dots.Min(d => d.X), 3);
            Assert.Equal(19 / 72f, dots.Max(d => d.Y) - dots.Min(d => d.Y), 3);
            Assert.All(dots, d => Assert.Equal(0, d.Colour));

            Directory.Delete(dir, true);                                // (a new drive: NovaOS would bring the Printer back in front)
            dir = Drive(["paint", "printer"]);
            app = 0;
            using (var m = Boot(dir, "system/apps/paint.app", loaded, a => { if (app == 0) app = a; }))
            {
                var options = new Nova68.Assembler.AssemblerOptions();
                options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
                var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "paint.s"), options).Symbols;
                var pic = m.Bus.Read32(app + (uint)sym["pic"]);
                for (var y = 0; y < 20; y++)                            // a red block (the cube's 5, 0, 0)
                    for (var x = 0; x < 40; x++) m.Bus.Write8(pic + (uint)((4 + y) * 320 + 10 + x), 76 + 150);
                m.Bus.Write16(app + (uint)sym["print_mode"], 3);        // in colour, the full page
                CmdP(m);
            }
            job = PrintJob.Print(File.ReadAllBytes(Path.Combine(dir, "Printouts", "Picture.prn")));
            dots = job.Dots.Where(d => d.Y > 0.7f).ToList();
            Assert.Equal([1, 4], dots.Select(d => (int)d.Colour).Distinct().Order());   // red: magenta and yellow
            var scale = 576f / 320;                                     // 320 wide: the line's 8 inches
            Assert.InRange(dots.Max(d => d.X) - dots.Min(d => d.X), 40 * scale / 72 - 0.05f, 40 * scale / 72 + 0.02f);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Basic_app_prints_with_LPRINT_and_the_Printer_shows_it()
    {
        var dir = Drive(["printer"]);
        var notes = Path.Combine(dir, "notes");
        Directory.CreateDirectory(notes);
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "examples", "apps", "notes")))
            File.Copy(f, Path.Combine(notes, Path.GetFileName(f)));
        try
        {
            var loaded = new List<string>();
            using (var m = Boot(dir, "notes/notes.app", loaded))
            {
                var (top, left) = NovaOSTests.FrontOrigin(m);
                m.Input.MouseMove(left + 196 + 24, top + 140 + 12); for (var i = 0; i < 10; i++) m.RunFrame();
                m.Input.MouseButton(0, true); m.RunFrame(); m.RunFrame(); m.Input.MouseButton(0, false);
                for (var i = 0; i < 30; i++) m.RunFrame();
            }
            var prn = Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(dir, "Printouts", "Notes.prn")));  // (named as its window)
            Assert.Contains("\u001bENotes\u001bF", prn);
            Assert.Contains("(none yet)", prn);
            Assert.True(File.Exists(Path.Combine(dir, "Printouts", "Notes.pdf")));
            Assert.Contains("/system/apps/printer.app", loaded);       // watched in the Printer
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_editor_To_Do_and_the_terminal_print_and_the_Printer_shows_it_printed()
    {
        var dir = Drive(["editor", "todo", "terminal", "printer"], ("a.txt", "Hello from the editor\nå ä ö\n"),
            ("To Do.todo", "# Next\n- [ ] Print\n- [x] Calendar\n"), ("notes.txt", "Some notes\n"));
        try
        {
            var loaded = new List<string>();
            using (var m = Boot(dir, null, loaded))                     // the editor: a.txt opened, Cmd+P
            {
                NovaOSTests.OpenSecondOf(m);
                for (var i = 0; i < 20; i++) m.RunFrame();
                CmdP(m);
            }
            var a = Encoding.UTF8.GetString(File.ReadAllBytes(Path.Combine(dir, "Printouts", "a.prn")));
            Assert.Contains("a.txt", a);                               // its name bold at the top
            Assert.Contains("Hello from the editor\nå ä ö\n", a);
            Assert.True(File.Exists(Path.Combine(dir, "Printouts", "a.pdf")));
            Assert.Contains("/system/apps/printer.app", loaded);       // and watched in the Printer

            using (var m = Boot(dir, "system/apps/todo.app", loaded))   // To Do: Cmd+P
                CmdP(m);
            var todo = Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(dir, "Printouts", "To Do.prn")));
            Assert.Contains("Next", todo);
            Assert.Contains("  [ ] Print\r\n  [x] Calendar\r\n", todo);

            using (var m = Boot(dir, "system/apps/terminal.app", loaded))   // the terminal: lpr
            {
                m.Input.Text("lpr not"); for (var i = 0; i < 12; i++) m.RunFrame();
                m.Input.Text("es.txt"); for (var i = 0; i < 12; i++) m.RunFrame();
                m.Input.KeyDown(0x28); m.RunFrame(); m.RunFrame(); m.Input.KeyUp(0x28);
                for (var i = 0; i < 12; i++) m.RunFrame();
                m.Input.KeyDown(0x28); m.RunFrame(); m.RunFrame(); m.Input.KeyUp(0x28);     // (Print's sheet: as it is)
                for (var i = 0; i < 30; i++) m.RunFrame();
            }
            Assert.Equal("Some notes\n\f", File.ReadAllText(Path.Combine(dir, "Printouts", "notes.prn")));
        }
        finally { Directory.Delete(dir, true); }
    }
    [Fact]
    public void A_printout_that_says_its_pages_lie_is_laid_out_sideways_its_dots_a_216th_apart_across_the_paper_too()
    {
        // ESC ~ 1 at its start (a page layout program's own lying pages), then three columns of graphics, 240 an inch
        // (ESC * 3), each the top pin: across the page, 1/240 inch apart
        byte[] lying = [27, (byte)'~', 1, 27, (byte)'@', 27, (byte)'*', 3, 3, 0, 0x80, 0x80, 0x80, 13, 12];
        Assert.True(PrintJob.Sideways(lying));
        Assert.False(PrintJob.Sideways([27, (byte)'~', 0, 65]));
        Assert.Null(PrintJob.Sideways("Text"u8));                           // (says nothing: as the printer is set)
        var job = PrintJob.Print(lying);                                    // (the printer set upright)
        Assert.True(job.Landscape);
        var rows = job.Dots.Select(d => (int)MathF.Round(d.Y * 216)).Distinct().Order().ToArray();
        Assert.Equal(3, rows.Length);                                       // down the paper now: each a row of its own,
        Assert.Equal(2, rows[^1] - rows[0]);                                // a 216th apart (three passes of the pins)
        Assert.Equal(3, job.Passes.Count);
        Assert.Single(job.Dots.Select(d => MathF.Round(d.X * 1000)).Distinct());   // (and one column across it)
        var upright = PrintJob.Print(lying[3..]);                           // without it: as the printer is set
        Assert.False(upright.Landscape);
        Assert.Single(upright.Dots.Select(d => MathF.Round(d.Y * 1000)).Distinct());
        // the same set sideways by the printer (a text's way): its dots on the pins' own rows, a 72nd apart
        var coarse = PrintJob.Print(lying[3..], landscape: true);
        Assert.True(coarse.Passes.Count < 3);
        // 72 and 144 columns an inch (ESC * 5, ESC * 7)
        float Span(byte mode) => PrintJob.Print([27, (byte)'*', mode, 2, 0, 0x80, 0x80, 13]).Dots.Select(d => d.X).Order().ToArray() is { } x ? x[^1] - x[0] : 0;
        Assert.Equal(1 / 72f, Span(5), 4);
        Assert.Equal(1 / 144f, Span(7), 4);
    }

    [Fact]
    public void The_printer_prints_the_pages_and_copies_asked_for_of_what_it_is_sent()
    {
        // three pages: the first ended by a form feed, the second by the paper's end (bold from its second line on)
        var first = "\u001bEOne\u001bF\r\n\f";
        var rest = "Two\r\n\u001bE" + string.Concat(Enumerable.Range(2, 70).Select(i => $"line {i}\r\n")) + "Three\r\n";
        var data = Encoding.Latin1.GetBytes(first + rest);
        Assert.Equal(3, PrintJob.Print(data).Pages);
        Assert.Equal(data, PrintJob.Select(data, 1, 0, 1));                 // all of it, once: as it is
        string Sel(int from, int last, int copies = 1) => Encoding.Latin1.GetString(PrintJob.Select(data, from, last, copies));
        Assert.Equal(first, Sel(1, 1));
        const string Plain = "\u001bE\u001bF", Bold = "\u001bE\u001bF\u001bE";   // what set the printer before a page, sent before it
        var two = Sel(2, 2);
        Assert.StartsWith(Plain + "Two\r\n\u001bEline 2\r\n", two);
        Assert.Equal(1, PrintJob.Print(PrintJob.Select(data, 2, 2, 1)).Pages);
        var three = Sel(3, 0);
        Assert.StartsWith(Bold + "line 6", three);                          // (bold, as it was at its top)
        Assert.EndsWith("Three\r\n", three);
        Assert.Equal(rest, two[Plain.Length..] + three[Bold.Length..]);     // cut where the printer begins its third page
        Assert.True(PrintJob.Print(Encoding.Latin1.GetBytes(three)).Dots.Count > PrintJob.Print(Encoding.Latin1.GetBytes(three[Bold.Length..])).Dots.Count);
        Assert.Equal(2, PrintJob.Print(PrintJob.Select(data, 2, 3, 1)).Pages);
        Assert.Equal("\u001bEOne\u001bF\r\n\f\u001b@\u001bEOne\u001bF\r\n\f", Sel(1, 1, 2));     // twice: the printer set anew between
        Assert.Equal(2, PrintJob.Print(PrintJob.Select(data, 3, 3, 2)).Pages);         // (its last page not ended: fed out between)
        Assert.Equal(6, PrintJob.Print(PrintJob.Select(data, 1, 0, 2)).Pages);
        Assert.Empty(PrintJob.Select(data, 4, 5, 1));                       // no such pages: nothing
        Assert.Equal("One\f", Encoding.Latin1.GetString(PrintJob.Select("One\fTwo\f"u8, 1, 1, 1)));
        Assert.Equal("One\fTwo\f", Encoding.Latin1.GetString(PrintJob.Select("One\fTwo\f"u8, 1, 9, 1)));   // (the page its last form feed begins: none)
        byte[] lying = [27, (byte)'~', 1, .. "One\fTwo\f"u8];
        Assert.Equal([27, (byte)'~', 1, .. "Two\f"u8], PrintJob.Select(lying, 2, 2, 1));      // what it says of its pages stays first
    }

    [Fact]
    public void Print_asks_in_a_sheet_of_NovaOS_for_the_printer_the_pages_and_the_copies()
    {
        var pages = "First page\n\fSecond page\n\fThird page\n";
        var dir = Drive(["todo", "terminal", "printer"], ("To Do.todo", "# Next\n- [ ] Print\n"), ("pages.txt", pages));
        try
        {
            var loaded = new List<string>();
            var outs = Path.Combine(dir, "Printouts");
            static void Frames(Machine m, int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            static void Click(Machine m, (int X, int Y) at) { m.Input.MouseMove(at.X, at.Y); Frames(m, 20); m.Input.MouseButton(0, true); Frames(m, 2); m.Input.MouseButton(0, false); Frames(m, 8); }
            static void Key(Machine m, int code) { m.Input.KeyDown(code); Frames(m, 2); m.Input.KeyUp(code); Frames(m, 8); }
            static void AskPrint(Machine m) { m.Input.KeyDown(0xE3); Frames(m, 2); m.Input.KeyDown(0x13); Frames(m, 3); m.Input.KeyUp(0x13); Frames(m, 2); m.Input.KeyUp(0xE3); Frames(m, 10); }
            using (var m = Boot(dir, "system/apps/todo.app", loaded))       // To Do: Cmd+P
            {
                var windows = NovaOSTests.NovaWord(m, "zcount");
                AskPrint(m);
                Assert.Equal(windows + 1, NovaOSTests.NovaWord(m, "zcount"));            // its sheet, a window in front
                Key(m, 0x29);                                                // Esc: not printed
                Frames(m, 30);
                Assert.Equal(windows, NovaOSTests.NovaWord(m, "zcount"));
                Assert.False(Directory.Exists(outs));
                AskPrint(m);
                var (top, left) = NovaOSTests.FrontOrigin(m);
                Click(m, (left - 1 + 13, top - 11));                         // its close button: not printed either
                Frames(m, 30);
                Assert.Equal(windows, NovaOSTests.NovaWord(m, "zcount"));
                Assert.False(Directory.Exists(outs));
                AskPrint(m);
                Click(m, PrintSheet.Printer(m));                             // the printers' list down: the laser printer, clicked
                Assert.Equal(1, NovaOSTests.NovaWord(m, "ps_drop"));
                Click(m, PrintSheet.PrinterRow(m, 2));
                Assert.Equal(0, NovaOSTests.NovaWord(m, "ps_drop"));
                Assert.Equal(2, NovaOSTests.NovaWord(m, "ps_printer"));
                Click(m, PrintSheet.CopiesMore(m));                          // two copies
                Click(m, PrintSheet.Print(m));                               // Print
                Frames(m, 60);
                Assert.Equal("66", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")));   // a laser printer, its sheets
                Assert.Equal(300, m.Host.Printer!.Pins);
                var todo = Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(outs, "To Do.prn")));
                Assert.Equal(2, todo.Split("  [ ] Print\r\n").Length - 1);  // printed twice, by the printer
                Assert.Contains("/system/apps/printer.app", loaded);
                Assert.Contains("/Count 2", Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(outs, "To Do.pdf"))));
            }
            using (var m = Boot(dir, "system/apps/terminal.app", loaded))   // the terminal's lpr: asked too
            {
                m.Input.Text("lpr pag"); Frames(m, 12);
                m.Input.Text("es.txt"); Frames(m, 12);
                Key(m, 0x28); Frames(m, 12);
                Assert.Equal(2, NovaOSTests.NovaWord(m, "ps_printer"));      // (the printer chosen last)
                var open = PrintSheet.Printer(m);
                Click(m, open);                                              // the list down, by a click …
                Assert.Equal(1, NovaOSTests.NovaWord(m, "ps_drop"));
                Click(m, PrintSheet.CopiesMore(m));                          // … a press off it: away, nothing chosen (nor pressed under it)
                Assert.Equal(0, NovaOSTests.NovaWord(m, "ps_drop"));
                Assert.Equal((2, 1), (NovaOSTests.NovaWord(m, "ps_printer"), NovaOSTests.NovaWord(m, "ps_copies")));
                var nine = PrintSheet.PrinterRow(m, 0);                      // nine pins again: pressed, drawn down to it, let go
                m.Input.MouseMove(open.X, open.Y); Frames(m, 20);
                m.Input.MouseButton(0, true); Frames(m, 4);
                m.Input.MouseMove(nine.X, nine.Y); Frames(m, 6);
                Assert.Equal(0, NovaOSTests.NovaWord(m, "ps_hover"));
                m.Input.MouseButton(0, false); Frames(m, 6);
                Assert.Equal((0, 0), (NovaOSTests.NovaWord(m, "ps_printer"), NovaOSTests.NovaWord(m, "ps_drop")));
                Click(m, PrintSheet.FromMore(m, shown: false));              // from page 2 …
                Click(m, PrintSheet.ToMore(m, shown: false));                // … to 3
                Assert.Equal((2, 2, 3), (NovaOSTests.NovaWord(m, "ps_pages"), NovaOSTests.NovaWord(m, "ps_from"), NovaOSTests.NovaWord(m, "ps_to")));
                Key(m, 0x28);                                                // Return: printed
                Frames(m, 60);
                Assert.Equal("0", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")));    // pins after a laser printer: fan-fold paper again
                Assert.Equal("Second page\n\fThird page\n\f", File.ReadAllText(Path.Combine(outs, "pages.prn")));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_laser_printers_sheet_lies_where_it_came_out_and_the_next_comes_out_over_it()
    {
        var text = string.Concat(Enumerable.Range(1, 58).Select(i => $"Line {i} of the first sheet, to its right edge and on\r\n")) + "\fSecond\r\n";
        var job = PrintJob.Print(Encoding.Latin1.GetBytes(text), pins: 300);
        Assert.Equal(2, job.Pages);
        var printout = new Printout(job);
        const int W = 600, H = 228;
        byte[] rest = new byte[W * H], over = new byte[W * H], pulled = new byte[W * H];
        Feed first = job.Feeds[0], second = job.Feeds[1];
        printout.View(rest, W, H, (first.T1 + second.T0) / 2);         // between them: the first out, its foot at the slot
        var some = second.T0 + (second.T1 - second.T0) * 0.1;          // a tenth of the second out: 1.1 inches of it
        printout.View(over, W, H, some);
        var dpi = W / Printout.ViewInches;
        int line = (int)(H * 0.7f), edge = line - (int)(1.05f * dpi);  // (the slot, and the second's top edge above it)
        byte[] Rows(byte[] view, int from, int to) => view[(from * W)..(to * W)];
        Assert.Contains(Rows(rest, 0, edge - 6), b => b != rest[0]);   // (the first's last lines are there)
        Assert.Equal(Rows(rest, 0, edge - 6), Rows(over, 0, edge - 6));           // above the edge: the first, where it lay
        Assert.NotEqual(Rows(rest, edge + 4, line - 6), Rows(over, edge + 4, line - 6));   // under it: the second, over the first's lines
        printout.Scroll = 0.5;                                          // pulled back to be read: one after the other, as a strip
        printout.View(pulled, W, H, some);
        Assert.NotEqual(Rows(rest, 0, edge - 6), Rows(pulled, 0, edge - 6));
    }

    [Fact]
    public void A_24_pin_head_strikes_fine_graphics_with_its_thinner_pins_and_a_coarse_pictures_dots_whole()
    {
        byte[] Band(int mode) => [27, (byte)'*', (byte)mode, 4, 0, 0xFF, 0x81, 0xFF, 0x81, 13, 10];
        PrintJob nine = PrintJob.Print(Band(3), pins: 9), fine = PrintJob.Print(Band(3), pins: 24);
        Assert.Equal(20, nine.Dots.Count);
        Assert.Equal(nine.Dots.Select(d => (d.X, d.Y)), fine.Dots.Select(d => (d.X, d.Y)));     // the same dots, where they were
        Assert.All(nine.Dots, d => Assert.False(d.Fine));
        Assert.All(fine.Dots, d => Assert.True(d.Fine));                                         // ESC * 3, 240 an inch: its thin pins (sharper)
        Assert.All(PrintJob.Print(Band(7), pins: 24).Dots, d => Assert.True(d.Fine));           // ESC * 7, 144 an inch too
        var coarse = PrintJob.Print(Band(5), pins: 24);                                          // ESC * 5, 72 an inch: a dot a pixel, whole
        Assert.Equal(20, coarse.Dots.Count);
        Assert.All(coarse.Dots, d => Assert.False(d.Fine));
        // … and the page it makes is not the 9-pin head's
        var printer = new DotMatrixPrinter();
        var draft = printer.Pdf(Band(3));
        printer.Pins = 24;
        Assert.NotEqual(draft, printer.Pdf(Band(3)));
    }
}

/// <summary>Print's sheet (NovaOS's, the window in front): where its controls are on the screen.</summary>
internal static class PrintSheet
{
    private static (int X, int Y) At(Machine m, int x, int y) { var (top, left) = NovaOSTests.FrontOrigin(m); return (left + x, top + y); }
    /// <summary>The printer's name: pressed, its list drops down.</summary>
    public static (int X, int Y) Printer(Machine m) => At(m, 96 + 100, 16 + 10);
    /// <summary>A row of the list (0 nine pins, 1 24 pins, 2 the laser printer).</summary>
    public static (int X, int Y) PrinterRow(Machine m, int row) => At(m, 96 + 100, 16 + 20 + 1 + 18 * row + 9);
    /// <summary>From's "more" (<paramref name="shown"/>: the app told the page shown, so This is there too).</summary>
    public static (int X, int Y) FromMore(Machine m, bool shown) => At(m, 96 + (shown ? 3 : 2) * 52 + 12 + 48 + 10, 46 + 10);
    public static (int X, int Y) ToMore(Machine m, bool shown) => At(m, 96 + (shown ? 3 : 2) * 52 + 12 + 96 + 48 + 10, 46 + 10);
    public static (int X, int Y) CopiesMore(Machine m) => At(m, 96 + 48 + 10, 76 + 10);
    public static (int X, int Y) Print(Machine m) => At(m, 444 - 2 * 90 - 8 + 41, 150 - 22 - 12 + 11);
}
