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
    public void The_printer_strikes_letters_line_by_line_brings_its_carriage_back_at_its_speed_and_feeds_its_pages()
    {
        var job = Print("HELLO\r\nWORLD\r\n");
        Assert.Equal(2, job.Passes.Count);
        Assert.All(job.Passes, p => Assert.True(p.X1 > p.X0));                 // each left to right …
        Assert.Single(job.Returns);                                             // … the carriage brought back between
        Assert.InRange(job.Returns[0].T0, job.Passes[0].T1 - 0.001f, job.Passes[1].T0);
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
            Click(232 + 2 * 80 + 40);                                   // Laser: the paper, chosen first
            Assert.Equal("2", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")));
            Assert.Equal(2, m.Host.Printer!.Paper);
            var pdf = Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(dir, "test.pdf")));
            Assert.Contains("/MediaBox [0 0 612 792]", pdf);            // its PDF on it: 8.5 × 11 inches
            Click(8 + 30);                                              // Print
            Assert.Equal(1, m.Bus.Read16(At("printing")));
            Assert.Equal(1, m.Bus.Read16(At("playing")));               // its sound: the clock
            var length = m.Bus.Read32(At("length"));
            Assert.InRange(length, 1000u, 20000u);
            var before = m.Bus.Read32(At("now"));
            Frames(60);
            var after = m.Bus.Read32(At("now"));
            Assert.InRange(after - before, 700u, 1300u);                // a second on
            Frames(60);
            Click(8 + 72 + 30);                                         // Finish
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
            Click(480 + 20);                                            // Landscape: sideways, opened again on it
            Assert.Equal("18", File.ReadAllText(Path.Combine(dir, "system", "printer.cfg")));
            Assert.True(m.Host.Printer!.Landscape);
            Assert.Equal(1, m.Bus.Read16(At("ready")));
            Assert.NotEqual(length, m.Bus.Read32(At("length")));
            Assert.Contains("/Rotate 90", Encoding.Latin1.GetString(File.ReadAllBytes(Path.Combine(dir, "test.pdf"))));
            Click(8 + 30);                                              // printed sideways, to its end by itself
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
        Frames(30);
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
                for (var i = 0; i < 30; i++) m.RunFrame();
            }
            Assert.Equal("Some notes\n\f", File.ReadAllText(Path.Combine(dir, "Printouts", "notes.prn")));
        }
        finally { Directory.Delete(dir, true); }
    }
}
