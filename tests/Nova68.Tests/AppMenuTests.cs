using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

// The apps' menus at the pointer: the right button (APPF_RIGHT), its menu (APP_POPUP), an item chosen
[Collection(nameof(CpuCollection))]
public class AppMenuTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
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

    // An app's symbols, as its source has them
    private static IReadOnlyDictionary<string, long> Symbols(string app)
    {
        var options = new Nova68.Assembler.AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", app + ".s"), options).Symbols;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public uint App;                                                // the first app loaded: where

        public Session(string dir, string? program)
        {
            M.Host.AppLoaded += (_, w) => { if (App == 0) App = w; };
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.Archives = new Nova68.Archives.Archives();
            M.Host.BootPath = program;
            M.Reset();
            Frames(90);
        }

        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }

        public void Click(int x, int y)
        {
            M.Input.MouseMove(x, y); Frames(30);
            M.Input.MouseButton(0, true); Frames(2); M.Input.MouseButton(0, false); Frames(8);
        }

        // The right button at x, y (in the front window's contents), then the menu's item: its place
        // among the items and the lines above it
        public void Choose(int x, int y, int item, int lines)
        {
            var (top, left) = NovaOSTests.FrontOrigin(M);
            M.Input.MouseMove(left + x, top + y); Frames(30);
            M.Input.MouseButton(1, true); Frames(3);
            M.Input.MouseButton(1, false); Frames(5);
            Click(left + x + 20, top + y + 3 + 17 * item + 7 * lines + 8);
        }

        public void Dispose() => M.Dispose();
    }

    [Fact]
    public void The_editor_s_menu_chooses_all_copies_cuts_pastes_and_undoes()
    {
        var dir = Drive(["editor"], ("a.txt", "Hello world\nSecond line\n"));
        try
        {
            using var s = new Session(dir, null);
            NovaOSTests.OpenSecondOf(s.M);
            s.Frames(20);
            s.Choose(80, 8, 5, 2);                                      // Select All
            s.Choose(80, 8, 3, 1);                                      // Copy (on what is chosen: it stays)
            Assert.Equal("Hello world\nSecond line\n", Encoding.UTF8.GetString(s.M.Host.Clipboard));
            s.Choose(80, 8, 2, 1);                                      // Cut: all of it out
            s.Choose(80, 8, 4, 1);                                      // Paste: back
            s.Choose(80, 8, 4, 1);                                      // … and again
            s.Choose(80, 8, 0, 0);                                      // Undo: once only
            var save = new[] { 0xE2, 0x16 };                            // Alt+S
            s.M.Input.KeyDown(save[0]); s.Frames(2); s.M.Input.KeyDown(save[1]); s.Frames(3);
            s.M.Input.KeyUp(save[1]); s.Frames(2); s.M.Input.KeyUp(save[0]); s.Frames(20);
            Assert.Equal("Hello world\nSecond line\n", File.ReadAllText(Path.Combine(dir, "a.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Paint_s_menu_takes_the_colour_under_the_pointer_and_chooses_a_tool()
    {
        var dir = Drive(["paint"]);
        try
        {
            using var s = new Session(dir, "system/apps/paint.app");
            var sym = Symbols("paint");
            var pic = s.M.Bus.Read32(s.App + (uint)sym["pic"]);
            int w = s.M.Bus.Read16(s.App + (uint)sym["pw"]), h = s.M.Bus.Read16(s.App + (uint)sym["ph"]);
            for (var i = 0; i < w * h; i++) s.M.Bus.Write8(pic + (uint)i, 76 + 150);   // all of it red
            s.Choose(150, 60, 2, 1);                                    // Take This Colour
            Assert.Equal(76 + 150, s.M.Bus.Read16(s.App + (uint)sym["colour"]));
            var (top, left) = NovaOSTests.FrontOrigin(s.M);             // Tool → Fill, in its submenu
            int x = left + 150, y = top + 60;
            s.M.Input.MouseMove(x, y); s.Frames(30);
            s.M.Input.MouseButton(1, true); s.Frames(3);
            s.M.Input.MouseButton(1, false); s.Frames(5);
            y += 3 + 17 * 3 + 7 + 8;
            s.M.Input.MouseMove(x + 20, y); s.Frames(10);
            s.M.Input.MouseMove(x + 150, y); s.Frames(10);
            s.Click(x + 150, y + 17 * 6);
            Assert.Equal(6, s.M.Bus.Read16(s.App + (uint)sym["tool"]));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Archives_menu_extracts_the_row_pressed()
    {
        var dir = Drive(["archives"]);
        using (var z = System.IO.Compression.ZipFile.Open(Path.Combine(dir, "t.zip"), System.IO.Compression.ZipArchiveMode.Create))
        {
            using (var w = new StreamWriter(z.CreateEntry("a.txt").Open())) w.Write("A");
            using (var w = new StreamWriter(z.CreateEntry("docs/b.txt").Open())) w.Write("BB");
        }
        try
        {
            using var s = new Session(dir, null);
            NovaOSTests.OpenSecondOf(s.M);                              // t.zip, in Archives
            s.Frames(20);
            s.Choose(100, 34 + 18 + 8, 0, 0);                           // its first row: Extract
            Assert.Equal("A", File.ReadAllText(Path.Combine(dir, "t", "a.txt")));
            Assert.False(File.Exists(Path.Combine(dir, "t", "docs", "b.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void To_Do_s_menu_ticks_moves_and_deletes_the_row_pressed()
    {
        var dir = Drive(["todo"], ("system/To Do.todo", "# A\n- [ ] One\n- [ ] Two\n"));
        try
        {
            using var s = new Session(dir, "system/apps/todo.app");
            string Saved() => File.ReadAllText(Path.Combine(dir, "system", "To Do.todo"));
            int Row(int n) => 36 + 2 + n * 18 + 9;
            s.Choose(120, Row(1), 0, 0);                                // One: Mark Done
            Assert.Equal("# A\n- [x] One\n- [ ] Two\n", Saved());
            s.Choose(120, Row(1), 3, 1);                                // … Move Down
            Assert.Equal("# A\n- [ ] Two\n- [x] One\n", Saved());
            s.Choose(120, Row(1), 0, 0);                                // Two: Mark Done
            s.Choose(120, Row(1), 0, 0);                                // … and Not Done again
            Assert.Equal("# A\n- [ ] Two\n- [x] One\n", Saved());
            s.Choose(120, Row(2), 4, 2);                                // One: Delete
            Assert.Equal("# A\n- [ ] Two\n", Saved());
            s.Choose(120, Row(6), 0, 0);                                // below the rows: Clear Done
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_calendar_s_menu_adds_an_event_on_the_day_pressed_and_removes_it()
    {
        var dir = Drive(["calendar"], ("system/Calendar.cal", "# Days\n"));
        try
        {
            using var s = new Session(dir, "system/apps/calendar.app");
            string Saved() => File.ReadAllText(Path.Combine(dir, "system", "Calendar.cal"));
            s.Choose(38 + 2 * 40 + 20, 56 + 2 * 28 + 14, 0, 0);       // a day: New Event, typed, Return
            s.M.Input.Text("Swim"); s.Frames(12);
            s.M.Input.KeyDown(0x28); s.Frames(2); s.M.Input.KeyUp(0x28); s.Frames(6);
            Assert.Matches(@"^# Days\n\d{4}-\d\d-\d\d Swim\n$", Saved());
            s.M.Input.KeyDown(0x29); s.Frames(2); s.M.Input.KeyUp(0x29); s.Frames(6);   // (Esc: out of the field)
            s.Choose(326 + 30, 38 + 4 + 9, 0, 0);                       // the event: Remove
            Assert.Equal("# Days\n", Saved());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_terminal_s_menu_pastes()
    {
        var dir = Drive(["terminal"]);
        try
        {
            using var s = new Session(dir, "system/apps/terminal.app");
            s.M.Host.Clipboard = Encoding.UTF8.GetBytes("mkdir made\nmkdir not");
            s.Choose(100, 60, 0, 0);                                    // Paste: its first line typed
            s.M.Input.KeyDown(0x28); s.Frames(2); s.M.Input.KeyUp(0x28); s.Frames(20);
            Assert.True(Directory.Exists(Path.Combine(dir, "made")));
            Assert.False(Directory.Exists(Path.Combine(dir, "not")));
        }
        finally { Directory.Delete(dir, true); }
    }
}
