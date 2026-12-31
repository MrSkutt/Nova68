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
    public void The_editors_Align_Columns_puts_the_assembler_in_Devpacs_columns_as_the_Mac_editor_does()
    {
        const string messy = "start: moveq #0,d0 ; clear it\n  move.l   d0,d1         ; copy\n.loop:     addq.l #1,d0\n\tbra.s .loop\n\nW equ 624\n";
        var dir = Drive(["editor"], ("prog.txt", messy));   // (a .s double-clicked is built and run)
        try
        {
            using var s = new Session(dir, null);
            NovaOSTests.OpenSecondOf(s.M);
            s.Frames(20);
            void Keys(params int[] keys)
            {
                foreach (var k in keys) { s.M.Input.KeyDown(k); s.Frames(2); }
                foreach (var k in keys.Reverse()) s.M.Input.KeyUp(k);
                s.Frames(20);
            }
            Keys(0xE2, 0x0F);                                           // Alt+L: aligned
            Keys(0xE2, 0x16);                                           // Alt+S: saved
            Assert.Equal(Nova68.Assembler.AsmColumns.AlignText(messy), File.ReadAllText(Path.Combine(dir, "prog.txt")));
            Assert.Contains("        move.l  d0,d1", File.ReadAllText(Path.Combine(dir, "prog.txt")));
            Keys(0xE3, 0x1D);                                           // Cmd+Z: all of it back, one step
            Keys(0xE2, 0x16);
            Assert.Equal(messy, File.ReadAllText(Path.Combine(dir, "prog.txt")));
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
            int x = left + 150, y = top + 12;
            s.M.Input.MouseMove(x, y); s.Frames(30);
            s.M.Input.MouseButton(1, true); s.Frames(3);
            s.M.Input.MouseButton(1, false); s.Frames(5);
            y += 3 + 17 * 3 + 7 + 8;
            s.M.Input.MouseMove(x + 20, y); s.Frames(10);
            s.M.Input.MouseMove(x + 150, y); s.Frames(10);
            var subTop = NovaOSTests.NovaWord(s.M, "sub_top");       // (where NovaOS put it: moved up to fit)
            s.Click(x + 150, subTop + 3 + 17 * 6 + 8);
            Assert.Equal(6, s.M.Bus.Read16(s.App + (uint)sym["tool"]));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_app_has_the_right_button_and_gives_way_to_the_bars_menus_when_they_are_held_out()
    {
        var dir = Drive(["paint"]);
        Directory.CreateDirectory(Path.Combine(dir, "system", "themes"));
        File.WriteAllText(Path.Combine(dir, "system", "themes", "Light.theme"), "menus held\n");
        try
        {
            using var s = new Session(dir, "system/apps/paint.app");
            int Open() => (short)NovaOSTests.NovaWord(s.M, "menu_open");
            var (top, left) = NovaOSTests.FrontOrigin(s.M);
            s.M.Input.MouseMove(left + 150, top + 60); s.Frames(30);
            s.M.Input.MouseButton(1, true); s.Frames(4);                // its own menu, at once
            var own = Open();
            Assert.True(own >= 0);
            s.M.Input.MouseMove(138, 8); s.Frames(4);                   // up to the bar: New instead
            Assert.Equal(2, Open());
            s.M.Input.MouseMove(600, 340); s.Frames(4);
            s.M.Input.MouseButton(1, false); s.Frames(6);
            Assert.Equal(-1, Open());
            s.M.Input.MouseMove(left + 150, top + 60); s.Frames(10);
            s.M.Input.MouseButton(1, true); s.Frames(3);
            s.M.Input.MouseButton(1, false); s.Frames(5);               // (a click: its menu stays)
            Assert.Equal(own, Open());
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

    [Fact]
    public void A_Basic_app_has_PROC_Press_PROC_Drag_and_a_POPUP_menu_whose_item_comes_to_PROC_Menu()
    {
        var dir = Drive([]);
        try
        {
            File.Copy(Path.Combine(Root(), "HD", "examples", "apps", "greeter", "greeter.form"), Path.Combine(dir, "greeter.form"));
            File.WriteAllText(Path.Combine(dir, "t.bas"), """
                APP "greeter.form"
                PROC Press(X%, Y%, B%)
                  IF B% = 2 THEN POPUP "Red", "-", "Blue" ELSE Answer.Text = "Pressed " & X% & "," & Y% & " " & B% & " "
                END PROC
                PROC Drag(X%, Y%)
                  Letters.Text = "Dragged " & X% & " "
                END PROC
                PROC Menu(N%)
                  Answer.Text = "Chose " & N% & " "
                END PROC
                """);
            var failure = Nova68.Basic.ProgramBuilder.Build(Path.Combine(dir, "t.bas"), Path.Combine(dir, "t.app"), [Path.Combine(Root(), "sdk")]);
            Assert.Null(failure);
            using var s = new Session(dir, "t.app");
            bool Shows(string text)
            {
                var ram = s.M.Bus.Ram;
                var key = Encoding.ASCII.GetBytes(text);
                for (var i = 0x1000000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            var (top, left) = NovaOSTests.FrontOrigin(s.M);
            s.M.Input.MouseMove(left + 200, top + 108); s.Frames(30);   // on no control: PROC Press, then held: PROC Drag
            s.M.Input.MouseButton(0, true); s.Frames(2);
            Assert.True(Shows("Pressed 200,108 1 "));
            s.M.Input.MouseMove(left + 210, top + 108); s.Frames(3);
            Assert.True(Shows("Dragged 210 "));
            s.M.Input.MouseButton(0, false); s.Frames(5);
            s.Choose(200, 108, 1, 1);                                   // the right button: POPUP's menu, Blue (its second)
            Assert.True(Shows("Chose 2 "));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Apps_menu_has_Basic_Apps_Basic_Programs_and_Demos_and_opens_and_runs_them()
    {
        var dir = Drive([]);
        try
        {
            foreach (var name in new[] { "notes", "counter" })                    // Basic's apps: the one named as its folder
            {
                var to = Path.Combine(dir, "examples", "apps", name);
                Directory.CreateDirectory(to);
                File.Copy(Path.Combine(Root(), "HD", "examples", "apps", name, name + ".app"), Path.Combine(to, name + ".app"));
            }
            File.Copy(Path.Combine(Root(), "HD", "examples", "apps", "notes", "notes_asm.app"), Path.Combine(dir, "examples", "apps", "notes", "notes_asm.app"));
            Directory.CreateDirectory(Path.Combine(dir, "t"));                  // a demo: it writes ran.txt
            File.WriteAllText(Path.Combine(dir, "t", "ran.s"), """
                        include "nova68.i"
                        text
                        lea     name,a0
                        moveq   #MODE_WRITE,d1
                        rom     ROM_OPEN
                        move.l  d0,d1
                        rom     ROM_CLOSE
                .stay:  bra.s   .stay
                        data
                name:   dc.b    "/ran.txt",0
                """);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var built = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(dir, "t", "ran.s"), options);
            Assert.True(built.Success, string.Join("\n", built.Errors));
            File.WriteAllBytes(Path.Combine(dir, "t", "ran.n68"), built.Output);
            File.WriteAllText(Path.Combine(dir, "examples", "demos.txt"), "# a note\nIt Ran=/t/ran.n68\n");
            Directory.CreateDirectory(Path.Combine(dir, "examples", "basic"));   // Basic's programs: built, run
            File.WriteAllText(Path.Combine(dir, "examples", "basic", "hi.bas"), "OPEN OUT 1, \"/hi.txt\"\nCLOSE 1\nDO : WAIT VBL : LOOP\n");

            var loaded = new List<string>();
            using var s = new Session(dir, null);
            s.M.Host.AppLoaded += (path, _) => loaded.Add(path);
            s.M.Host.Builder = (src, prg) => Nova68.Basic.ProgramBuilder.Build(src, prg, [Path.Combine(Root(), "sdk")]);
            int Item(int n, int lines) => 18 + 3 + 17 * n + 7 * lines + 8;
            void Open(int sub, int item)
            {
                s.M.Input.MouseMove(250, 8); s.Frames(20);
                s.M.Input.MouseButton(0, true); s.Frames(2); s.M.Input.MouseButton(0, false); s.Frames(10);
                s.M.Input.MouseMove(260, Item(sub, 0)); s.Frames(20);         // (no apps in system/apps here: these first)
                s.M.Input.MouseMove(400, Item(sub, 0)); s.Frames(20);
                s.Click(400, Item(sub, 0) + 17 * item);
            }
            Open(0, 1);                                                         // Basic Apps → Notes (Counter first)
            s.Frames(30);
            Assert.Contains(loaded, p => p.EndsWith("examples/apps/notes/notes.app"));
            Open(1, 0);                                                         // Basic Programs → Hi
            s.Frames(90);
            Assert.True(File.Exists(Path.Combine(dir, "examples", "basic", "hi.n68")));
            Assert.True(File.Exists(Path.Combine(dir, "hi.txt")));
            s.M.Reset();                                                        // (NovaOS again)
            s.Frames(120);
            Open(2, 0);                                                         // Demos → It Ran
            s.Frames(60);
            Assert.True(File.Exists(Path.Combine(dir, "ran.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }
}
