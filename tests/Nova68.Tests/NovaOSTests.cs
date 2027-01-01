using Nova68.Assembler;
using Nova68.Core;
using Nova68.Editor.Music;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public partial class NovaOSTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static Machine Boot(string drive, string? program = null, int frames = 60, bool shift = false)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive);
        m.Host.SongReader = (path, tune) => Nova68.Music.SongFiles.ToN68s(path, tune);
        m.Host.SoundReader = (path, tune) => Nova68.Music.SoundFiles.Open(path, tune);
        m.Host.SongInfoReader = Nova68.Music.SongFiles.Info;
        m.Host.Tracks = new Nova68.Music.TrackFiles();
        m.Host.Archives = new Nova68.Archives.Archives();
        m.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
        m.Host.BootPath = program;
        m.Reset();
        if (shift) m.Input.KeyDown(0xE1);
        for (var i = 0; i < frames; i++) m.RunFrame();
        return m;
    }

    // novaos.cfg's mixer (NOS9 on, after the settings, NOSA's after the look's name): the master's fader
    // and flags, then each strip's
    private const int MixerCfg = 8 + Nova68.Core.Audio.MixStrips * 8;
    private const int LookName = 24;

    private static uint Pixel(Machine m, int x, int y) => m.Screen[y * m.Video.ScreenWidth + x] & 0xFF_FFFF;

    [Fact]
    public void The_machine_without_a_program_starts_NovaOS_unless_Shift_is_held()
    {
        var examples = Path.Combine(Root(), "HD");
        var cfg = Path.Combine(examples, "system", "novaos.cfg");
        var kept = File.Exists(cfg) ? File.ReadAllBytes(cfg) : null;
        File.Delete(cfg);
        try
        {
            using (var m = Boot(examples))
            {
                Assert.Equal(0xF8F8FBu, Pixel(m, 300, 2));                  // the menu bar
                Assert.NotEqual(0u, m.Video.Read(Video.Copper, 4));         // the desktop's gradient
                Assert.NotEqual(Pixel(m, 600, 40), Pixel(m, 600, 340));     // dark at the top, light below
                Assert.Contains(0xFFFFFFu, Enumerable.Range(120, 300).Select(x => Pixel(m, x, 200)));   // the drive's window, white inside (whatever icons the drive has)
                Assert.True(m.Input.HidePointer);                           // its own pointer: the computer's hidden
            }
            using (var m = Boot(examples, shift: true))
                Assert.Contains(TextScreen.Read(m), l => l.Contains("The drive: /"));
        }
        finally
        {
            File.Delete(cfg);
            if (kept is not null) File.WriteAllBytes(cfg, kept);
        }
    }

    [Fact]
    public void Run_starts_a_program_instead_and_then_the_caller_again_told_how_it_ended()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-run-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "games"));
        try
        {
            // the shell: started afresh, it runs the game; told how it ended, it keeps that and waits
            Build(Path.Combine(dir, "shell.s"), """
                        include "nova68.i"
                        text
                start:  tst.l   d0
                        bne.s   .back
                        or.w    #INP_HIDEPOINTER,INP+INP_CTRL
                        lea     missing(pc),a0          ; not there: Run returns the error
                        rom     ROM_RUN
                        move.l  d0,$200008
                        lea     game(pc),a0
                        rom     ROM_RUN
                        bra.s   *
                .back:  move.l  d0,$200000
                        move.l  d1,$200004
                .wait:  rom     ROM_WAITVBL
                        bra.s   .wait
                missing:
                        dc.b    "/games/missing.n68",0
                game:   dc.b    "games/quit.n68",0
                """);
            Build(Path.Combine(dir, "games", "quit.s"), """
                        include "nova68.i"
                        text
                start:  move.l  #$12345678,$200010      ; it ran
                        move.w  INP+INP_CTRL,$200014    ; the input as after reset
                        lea     VID+VID_SPRITE,a0       ; a sprite left on, for the ROM to clear
                        move.w  #SPR_ON,SPR_CTRL(a0)
                        moveq   #7,d1
                        rom     ROM_EXIT
                """);
            using var m = Boot(dir, "shell.n68", frames: 20);
            Assert.Equal(-1, (int)m.Bus.Read32(0x200008));              // not found
            Assert.Equal(0x12345678u, m.Bus.Read32(0x200010));
            Assert.Equal(1, m.Bus.Read16(0x200014));                    // the keyboard pad, the pointer shown
            Assert.Equal(1u, m.Bus.Read32(0x200000));                   // it ended …
            Assert.Equal(7u, m.Bus.Read32(0x200004));                   // … with 7
            Assert.Equal(0u, m.Video.Read(Video.SpriteBase + Video.SCtrl, 2));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void DirInfo_lists_every_file_with_its_size_and_time_and_Time_tells_the_clock()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-dir-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "sub"));
        Directory.CreateDirectory(Path.Combine(dir, "bin"));            // build folders are left out
        File.WriteAllText(Path.Combine(dir, "b.txt"), "hello");
        File.WriteAllBytes(Path.Combine(dir, "a.n68"), new byte[1234]);
        File.WriteAllText(Path.Combine(dir, ".hidden"), "");
        var changed = new DateTime(2026, 12, 10, 14, 32, 0, DateTimeKind.Local);
        File.SetLastWriteTime(Path.Combine(dir, "b.txt"), changed);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            (int Size, uint Time, string Name)? Entry(int i)
            {
                m.Bus.Ram[0x200000] = 0;                                    // the folder: the top
                m.Bus.Write32(0xFF05_0004, 0x200000);
                m.Bus.Write32(0xFF05_0008, (uint)i);
                m.Bus.Write32(0xFF05_000C, 0x200100);
                m.Bus.Write32(0xFF05_0000, 9);
                if ((int)m.Bus.Read32(0xFF05_0010) <= 0) return null;
                var name = System.Text.Encoding.UTF8.GetString(m.Bus.Ram, 0x200108, 56).Split('\0')[0];
                return ((int)m.Bus.Read32(0x200100), m.Bus.Read32(0x200104), name);
            }
            Assert.Equal("sub/", Entry(0)!.Value.Name);
            Assert.Equal(-1, Entry(0)!.Value.Size);
            Assert.Equal(("a.n68", 1234), (Entry(1)!.Value.Name, Entry(1)!.Value.Size));
            Assert.Equal("b.txt", Entry(2)!.Value.Name);
            Assert.Equal((uint)(changed - DateTime.UnixEpoch).TotalSeconds, Entry(2)!.Value.Time);   // the wall clock's time
            Assert.Null(Entry(3));

            m.Bus.Write32(0xFF05_0004, 0x200200);
            m.Bus.Write32(0xFF05_0000, 10);
            var now = DateTime.Now;
            var time = m.Bus.Read32(0xFF05_0010);
            Assert.InRange((int)(time >> 16), 0, 23);
            Assert.Equal(now.Year, m.Bus.Read16(0x200200));
            Assert.Equal(now.Month, m.Bus.Read8(0x200202));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_host_makes_folders_and_renames_moves_copies_and_deletes_but_never_replaces()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-files-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "a", "deep"));
        File.WriteAllText(Path.Combine(dir, "a", "deep", "x.txt"), "x");
        File.WriteAllText(Path.Combine(dir, "note.txt"), "note");
        var outside = Path.Combine(Path.GetTempPath(), $"nova68-outside-{Guid.NewGuid():N}");
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            int Run(uint command, string a, string b = "")
            {
                var at = 0x200000;
                foreach (var (text, arg) in new[] { (a, 0xFF05_0004u), (b, 0xFF05_0008u) })
                {
                    var bytes = System.Text.Encoding.UTF8.GetBytes(text + "\0");
                    bytes.CopyTo(m.Bus.Ram, at);
                    m.Bus.Write32(arg, (uint)at);
                    at += 0x400;
                }
                m.Bus.Write32(0xFF05_0000, command);
                return (int)m.Bus.Read32(0xFF05_0010);
            }
            const uint MkDir = 11, Rename = 12, Copy = 13, Delete = 14;
            Assert.Equal(0, Run(MkDir, "/new"));
            Assert.True(Directory.Exists(Path.Combine(dir, "new")));
            Assert.Equal(-9, Run(MkDir, "/new"));                              // taken
            Assert.Equal(-1, Run(MkDir, "/none/new"));                         // no such folder to put it in
            Assert.Equal(0, Run(Rename, "/note.txt", "/new/moved.txt"));       // moved and renamed
            Assert.Equal("note", File.ReadAllText(Path.Combine(dir, "new", "moved.txt")));
            Assert.Equal(0, Run(Copy, "/a", "/new/a copy"));                   // a folder, all in it
            Assert.Equal("x", File.ReadAllText(Path.Combine(dir, "new", "a copy", "deep", "x.txt")));
            Assert.Equal(-9, Run(Copy, "/a", "/new/a copy"));                  // never replaced
            Assert.Equal(-9, Run(Rename, "/new/moved.txt", "/new/a copy"));
            Assert.Equal(-6, Run(Copy, "/a", "/a/deep/a"));                    // not into itself
            Assert.Equal(-6, Run(Rename, "/a", "/a/deep/a"));
            Assert.Equal(0, Run(Rename, "/new/moved.txt", "/new/MOVED.txt"));  // only its case
            Assert.Equal(["MOVED.txt"], Directory.GetFiles(Path.Combine(dir, "new"), "*.txt").Select(Path.GetFileName));
            Assert.Equal(-3, Run(Copy, "/a", "../" + Path.GetFileName(outside)));   // never out of the drive
            Assert.False(Directory.Exists(outside));
            Assert.Equal(-3, Run(Delete, "/"));                                // nor the drive itself
            Assert.Equal(0, Run(Delete, "/a"));
            Assert.False(Directory.Exists(Path.Combine(dir, "a")));
            Assert.Equal(-1, Run(Delete, "/a"));
        }
        finally
        {
            Directory.Delete(dir, true);
            if (Directory.Exists(outside)) Directory.Delete(outside, true);
        }
    }

    // A drive with NovaOS and one more file in its top folder (after system/ in the list)
    private static string DriveWith(string name, byte[] data)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));     // the player, the editor, the designer
        foreach (var app in new[] { "player.app", "editor.app", "designer.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", app), Path.Combine(dir, "system", "apps", app));
        Directory.CreateDirectory(Path.Combine(dir, "system", "templates"));  // what New makes files from
        foreach (var t in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "templates")))
            File.Copy(t, Path.Combine(dir, "system", "templates", Path.GetFileName(t)));
        File.WriteAllBytes(Path.Combine(dir, name), data);
        return dir;
    }

    // The drive's window: the arrow to the file after system/, and Return
    internal static void OpenSecondOf(Machine m) => OpenSecond(m);

    private static void OpenSecond(Machine m)
    {
        foreach (var key in new[] { 0x4F, 0x4F, 0x28 })
        {
            m.Input.KeyDown(key);
            for (var i = 0; i < 2; i++) m.RunFrame();
            m.Input.KeyUp(key);
            for (var i = 0; i < 2; i++) m.RunFrame();
        }
    }

    [Theory]
    [InlineData(false)]     // RGBA, 8 bits a channel, each row with another filter
    [InlineData(true)]      // 4 bits a pixel from a palette, see-through by tRNS
    public void NovaOS_reads_a_PNG_itself_and_shows_it_pixel_for_pixel(bool palette)
    {
        // 48 × 32 of pure colours (exact in the colour cube) and see-through pixels, packed by zlib
        const int W = 48, H = 32;
        uint[] colours = [0x00000000, 0xFF000000, 0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFF00, 0xFF00FFFF, 0xFFFF00FF, 0xFFFFFFFF];
        var random = new Random(68);
        var index = new byte[W * H];
        for (var i = 0; i < index.Length; i++) index[i] = (byte)random.Next(colours.Length);
        var picture = index.Select(i => colours[i]).ToArray();
        var dir = DriveWith("pic.png", palette ? PalettePng(index, colours, W, H) : Png(picture, W, H));
        try
        {
            using var m = Boot(dir);
            OpenSecond(m);
            for (var i = 0; i < 30; i++) m.RunFrame();
            // the window: cascaded after the drive's, the picture 8 times larger inside it (its bottom
            // under the Dock, which starts 45 lines from the screen's bottom)
            int x0 = 80 + 26 + 1, y0 = 19 + 34 + 22 + 22;
            for (var y = 0; y < H && y0 + y * 8 + 4 < 360 - 45; y++)
                for (var x = 0; x < W; x++)
                {
                    var shown = Pixel(m, x0 + x * 8 + 4, y0 + y * 8 + 4);
                    var want = picture[y * W + x];
                    if (want >> 24 == 0) Assert.Contains(shown, new[] { 0xFFFFFFu, 0xDADBE2u });    // the checked ground
                    else Assert.Equal(want & 0xFF_FFFF, shown);
                }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_folders_scroll_bar_pages_when_clicked_and_its_thumb_drags()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        for (var i = 0; i < 40; i++) File.WriteAllText(Path.Combine(dir, $"file{i:00}.txt"), "text");
        try
        {
            using var m = Boot(dir);
            void Mouse(int x, int y, bool? down = null)
            {
                m.Input.MouseMove(x, y);
                if (down is { } d) m.Input.MouseButton(0, d);
                for (var i = 0; i < 2; i++) m.RunFrame();
            }
            uint[] Window() => [.. Enumerable.Range(70, 230).SelectMany(y => Enumerable.Range(60, 400).Select(x => Pixel(m, x, y)))];
            // the drive's window: 440 wide from x 48, its scroll bar the 10 pixels at its right edge
            var top = Window();
            Mouse(482, 290, true);                      // below the thumb: a page down
            Mouse(482, 290, false);
            var paged = Window();
            Assert.False(top.SequenceEqual(paged), "a click below the thumb scrolls");
            Mouse(482, 200, true);                      // the thumb, now lower down (149–237), dragged to the top
            Mouse(482, 120);
            Mouse(482, 60);
            Mouse(482, 60, false);
            Assert.True(top.SequenceEqual(Window()), "the thumb dragged to the top shows the top again");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void NovaOS_copies_moves_to_the_Trash_duplicates_and_empties_the_Trash()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        File.WriteAllText(Path.Combine(dir, "b.txt"), "b");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Drag(int x0, int y0, int x1, int y1)
            {
                m.Input.MouseMove(x0, y0); Frames(40);          // (not the second click of a double-click)
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseMove((x0 + x1) / 2, (y0 + y1) / 2); Frames(2);
                m.Input.MouseMove(x1, y1); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            // the drive's window: system/, a.txt, b.txt in a row, their icons' middles 84 apart; the
            // Dock: the drive, a line, the Trash
            const int System = 137, A = 221, Row = 90, TrashX = 346, TrashY = 336;
            Drag(A, Row, TrashX, TrashY);                       // to the Trash: moved there
            Assert.True(File.Exists(Path.Combine(dir, ".trash", "a.txt")));
            Assert.False(File.Exists(Path.Combine(dir, "a.txt")));
            Drag(A, Row, System, Row);                          // b.txt, now second, onto system/: copied
            Assert.Equal("b", File.ReadAllText(Path.Combine(dir, "system", "b.txt")));
            Assert.True(File.Exists(Path.Combine(dir, "b.txt")));
            Keys(0xE3, 0x07);                                   // Cmd+D: b.txt, chosen, duplicated
            Assert.Equal("b", File.ReadAllText(Path.Combine(dir, "b copy.txt")));
            Keys(0xE3, 0xE1, 0x2A);                             // Cmd+Shift+Backspace: Empty Trash? Return
            Keys(0x28);
            Assert.Empty(Directory.GetFileSystemEntries(Path.Combine(dir, ".trash")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("prog.bas", "PRINT \"Hello\"\nDO\n  WAIT VBL\nLOOP\n", true)]
    [InlineData("prog.bas", "PRINT \"one\"\nPRNT \"two\"\n", false)]
    [InlineData("prog.s", "        include \"nova68.i\"\n        text\nstart:  rom     ROM_WAITVBL\n        bra.s   start\n", true)]
    [InlineData("prog.s", "        text\nstart:  mvoe.l  d0,d1\n", false)]
    public void A_double_click_on_a_Basic_program_or_a_source_builds_it_and_runs_it_or_shows_its_errors(string name, string source, bool good)
    {
        var dir = DriveWith(name, System.Text.Encoding.UTF8.GetBytes(source));
        try
        {
            using var m = Boot(dir);
            m.Host.Builder = (src, program) => Nova68.Basic.ProgramBuilder.Build(src, program, [Path.Combine(Root(), "sdk")]);
            m.Input.MouseMove(221, 90);                          // the source, after system/
            for (var i = 0; i < 2; i++)
            {
                m.Input.MouseButton(0, true); m.RunFrame(); m.RunFrame();
                m.Input.MouseButton(0, false); m.RunFrame(); m.RunFrame();
            }
            for (var i = 0; i < 30; i++) m.RunFrame();
            var program = Path.Combine(dir, "prog.n68");
            var running = System.Text.Encoding.ASCII.GetString(m.Bus.Ram, 0xC80, 64).Split('\0')[0];   // the ROM's sv_runpath
            if (good)
            {
                Assert.True(File.Exists(program));
                Assert.Equal("prog.n68", running);
            }
            else
            {
                Assert.False(File.Exists(program));
                Assert.Equal("system/novaos.n68", running);          // NovaOS still, showing the errors
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Control_Panels_settings_in_novaos_cfg_are_put_into_effect_when_NovaOS_starts()
    {
        var dir = DriveWith("red.png", Png(Enumerable.Repeat(0xFFFF0000u, 64).ToArray(), 8, 8));
        var cfg = new List<byte>("NOS5"u8.ToArray());
        void Word(int v) { cfg.Add((byte)(v >> 8)); cfg.Add((byte)v); }
        Word(0);                                                // folders in the same window
        Word(3); Word(2); Word(0); Word(4); Word(3);             // sunset, pink, slow, the arcade monitor, the Atari's
        Word(1);                                                // 1280 × 720
        var picture = new byte[128];
        "red.png"u8.CopyTo(picture);
        cfg.AddRange(picture);
        Word(0);                                                // no windows
        File.WriteAllBytes(Path.Combine(dir, "system", "novaos.cfg"), [.. cfg]);
        try
        {
            using var m = Boot(dir);
            Assert.Equal((1280, 720), (m.Video.ScreenWidth, m.Video.ScreenHeight));
            Assert.Equal(2, m.Video.CrtMode);                   // the picture tube on, as the arcade monitor
            Assert.Equal([75, 30, 70, 40, 135, 70], m.Video.CrtPercent);
            Assert.Equal(3u, m.Bus.Read16(0xFF01_002E));       // VID_FRAME: the Atari's monitor
            Assert.Equal(0xFFDE4896u, m.Bus.Read32(0xFF01_1000 + 9 * 4));   // the accent: pink
            Assert.Equal(0xFF0000u, Pixel(m, 4, 700));          // the desktop: the red picture, tiled
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_text_is_edited_saved_and_built_with_Devpacs_keys()
    {
        const string source = "        include \"nova68.i\"\n        text\nstart:  rom     ROM_WAITVBL\n        bra.s   start\n";
        var dir = DriveWith("prog.s", System.Text.Encoding.UTF8.GetBytes(source));
        var path = Path.Combine(dir, "prog.s");
        var program = Path.Combine(dir, "prog.n68");
        try
        {
            using var m = Boot(dir);
            m.Host.Builder = (src, prg) => Nova68.Basic.ProgramBuilder.Build(src, prg, [Path.Combine(Root(), "sdk")]);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(3);
            }
            void Type(string text) { m.Input.Text(text); Frames(3); }
            const int Alt = 0xE2, Cmd = 0xE3, Ctrl = 0xE0, Return = 0x28, Down = 0x51, End = 0x4D;
            // Alt with the double-click: the source as text, in the editor
            m.Input.MouseMove(221, 90); Frames(2);
            m.Input.KeyDown(Alt); Frames(1);
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            m.Input.KeyUp(Alt); Frames(10);
            Type("; mine"); Keys(Return);                       // a line at the top
            Keys(Down); Keys(End); Keys(Return); Type("nop");   // after "        text", as far in
            Keys(Alt, 0x16);                                    // Alt+S
            Assert.Equal("; mine\n        include \"nova68.i\"\n        text\n        nop\nstart:  rom     ROM_WAITVBL\n        bra.s   start\n",
                File.ReadAllText(path));
            Keys(Alt, 0x04);                                    // Alt+A: built
            Frames(10);
            Assert.True(File.Exists(program));
            Keys(Ctrl, 0x1C);                                   // Ctrl+Y: the nop out again
            Keys(Cmd, 0x52);                                    // Cmd+Up: to the top
            Type("  mvoe d0,d1"); Keys(Return);                 // an error
            File.Delete(program);
            Keys(Alt, 0x04);                                    // Alt+A: saved, not built
            Frames(10);
            Assert.False(File.Exists(program));
            Assert.Equal("  mvoe d0,d1\n  ; mine\n        include \"nova68.i\"\n        text\nstart:  rom     ROM_WAITVBL\n        bra.s   start\n",
                File.ReadAllText(path));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Text_is_chosen_cut_copied_pasted_and_undone_and_new_sources_start_from_a_template()
    {
        const string source = "one\ntwo\nthree\n";
        var dir = DriveWith("text.txt", System.Text.Encoding.UTF8.GetBytes(source));
        var path = Path.Combine(dir, "text.txt");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(3);
            }
            const int Alt = 0xE2, Cmd = 0xE3, Shift = 0xE1, Down = 0x51, S = 0x16, Z = 0x1D;
            string Saved() { Keys(Alt, S); return File.ReadAllText(path); }
            m.Input.MouseMove(221, 90); Frames(2);                  // a text: a double-click opens it
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            Frames(10);
            Keys(Shift, Down); Keys(Shift, Down);                   // "one" and "two" chosen …
            Keys(Cmd, 0x06);                                        // … copied
            Keys(Cmd, Down);                                        // to the end, and pasted
            Keys(Cmd, 0x19);
            Assert.Equal("one\ntwo\nthree\none\ntwo\n", Saved());
            Keys(Cmd, Z);                                           // undone
            Assert.Equal(source, Saved());
            Keys(Cmd, Shift, Z);                                    // done again
            Assert.Equal("one\ntwo\nthree\none\ntwo\n", Saved());
            Keys(Cmd, 0x04); Keys(Cmd, 0x1B);                       // all chosen, cut
            Assert.Equal("", Saved());
            m.Input.Text("x"); Frames(3);                           // typed, then pasted after it
            Keys(Cmd, 0x19);
            Assert.Equal("xone\ntwo\nthree\none\ntwo\n", Saved());
            Keys(Cmd, Z); Keys(Cmd, Z);                             // the paste and the typing undone
            Assert.Equal("", Saved());
            // New → Basic Program: untitled.bas, from its template (one that runs), beside the text in front
            m.Input.MouseMove(138, 8); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2);
            m.Input.MouseMove(160, 18 + 3 + 17 * 3 + 7 + 8); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);   // (under Folder, File, Disk Image and a line)
            Assert.Equal(File.ReadAllText(Path.Combine(Root(), "HD", "system", "templates", "Basic Program.bas")), File.ReadAllText(Path.Combine(dir, "untitled.bas")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_right_button_or_Ctrl_click_opens_a_menu_of_what_is_under_the_pointer()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Right(int x, int y, int x1, int y1)               // pressed at one place, let go at another
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(2);
                m.Input.MouseMove(x1, y1); Frames(2);
                m.Input.MouseButton(1, false); Frames(4);
            }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            // the drive's window: system/ and a.txt in a row. A menu at the pointer starts there, its
            // items 3 pixels down, 17 high, a line between 7: Open, Open as Text, Info | Rename, Duplicate, Move to Trash
            const int A = 221, Row = 90, TrashX = 346, TrashY = 336;          // (the Trash: in the Dock)
            Right(A, Row, A + 30, Row + 3 + 17 * 4 + 7 + 8);    // a.txt: Duplicate
            Assert.Equal("a", File.ReadAllText(Path.Combine(dir, "a copy.txt")));
            Right(A, Row, A + 30, Row + 3 + 17 * 5 + 7 + 8);    // "a copy.txt", now second: Move to Trash
            Assert.True(File.Exists(Path.Combine(dir, ".trash", "a copy.txt")));
            Assert.False(File.Exists(Path.Combine(dir, "a copy.txt")));
            m.Input.KeyDown(0xE0); Frames(1);                   // Ctrl+click on the Trash: its menu stays,
            Click(TrashX, TrashY);                              // above the pointer (no room below):
            m.Input.KeyUp(0xE0); Frames(1);                     // Open, Info | Empty Trash
            Click(TrashX + 40, TrashY - (6 + 17 + 17 + 7 + 17) + 3 + 17 + 17 + 7 + 8);
            Keys(0x28);                                         // Empty Trash? Return
            Assert.Empty(Directory.GetFileSystemEntries(Path.Combine(dir, ".trash")));
            Keys(0xE3, 0x1A);                                   // Cmd+W; the desktop: Control Panel, Save Desktop
            m.Input.MouseMove(300, 200); Frames(2);
            m.Input.MouseButton(1, true); Frames(2);            // let go where it was pressed: the menu stays
            m.Input.MouseButton(1, false); Frames(4);
            Assert.False(File.Exists(Path.Combine(dir, "system", "desktop.inf")));
            Click(330, 200 + 3 + 17 + 8);
            Assert.True(File.Exists(Path.Combine(dir, "system", "desktop.inf")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_program_is_packed_beside_it_from_its_menu_at_the_pointer()
    {
        var program = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "asm", "neondrive", "neondrive.n68"));
        var dir = DriveWith("p.n68", program);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            // the drive's window: system/ and p.n68 in a row; its menu: Open, Pack | Rename …
            const int A = 221, Row = 90;
            m.Input.MouseMove(A, Row); Frames(2);
            m.Input.MouseButton(1, true); Frames(2);
            m.Input.MouseMove(A + 30, Row + 3 + 17 + 8); Frames(2);
            m.Input.MouseButton(1, false); Frames(20);
            var packed = Path.Combine(dir, "p-packed.n68");
            Assert.True(File.Exists(packed));
            Assert.True(Nova68.Assembler.ProgramPacker.IsPacked(File.ReadAllBytes(packed)));
            Assert.True(new FileInfo(packed).Length < program.Length / 5);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Dock_takes_windows_put_away_keeps_favourites_and_both_are_kept_in_novaos_cfg()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Press(int button, int x, int y, int x1, int y1)
            {
                m.Input.MouseMove(x, y); Frames(40);                // (not the second click of a double-click)
                m.Input.MouseButton(button, true); Frames(2);
                m.Input.MouseMove((x + x1) / 2, (y + y1) / 2); Frames(2);
                m.Input.MouseMove(x1, y1); Frames(2);
                m.Input.MouseButton(button, false); Frames(20);     // (on its way into the Dock or out of it)
            }
            void Click(int x, int y) => Press(0, x, y, x, y);
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(20);
            }
            bool Shown() => Pixel(m, 300, 200) == 0xFFFFFF;          // the drive's window, its white inside
            // novaos.cfg (NOSA): the Dock's favourites, and the windows, each with whether it is in the Dock
            (List<string> Favourites, List<bool> InDock) Cfg()
            {
                var b = File.ReadAllBytes(Path.Combine(dir, "system", "novaos.cfg"));
                Assert.Equal("NOSA"u8.ToArray(), b[..4]);
                int Word(int at) => b[at] << 8 | b[at + 1];
                string Text(int at) => System.Text.Encoding.UTF8.GetString(b, at, Array.IndexOf(b, (byte)0, at) - at);
                var at = 4 + 8 * 2 + LookName + MixerCfg + 128;
                var favourites = Enumerable.Range(0, Word(at)).Select(i => Text(at + 2 + i * 128)).ToList();
                at += 2 + favourites.Count * 128;
                var windows = Enumerable.Range(0, Word(at)).Select(i => Word(at + 2 + i * 146 + 16) == 1).ToList();
                return (favourites, windows);
            }
            // the Dock, centred at the bottom: the drive, a line, then the windows put away and the Trash
            Assert.True(Shown());
            Click(48 + 27 + 6, 43 + 11);                        // the yellow button: into the Dock
            Assert.False(Shown());
            Assert.Equal([true], Cfg().InDock);
            m.Reset(soft: true);                                // a reset: still there, its picture small
            Frames(60);
            Assert.False(Shown());
            Assert.Equal(0xFFFFFFu, Pixel(m, 326, 336));
            Click(326, 336);                                    // clicked there: back
            Assert.True(Shown());
            Assert.Equal([false], Cfg().InDock);
            Keys(0xE3, 0x10);                                   // Cmd+M: into it again, and back
            Assert.False(Shown());
            Click(326, 336);
            Assert.True(Shown());
            Press(0, 221, 90, 293, 336);                        // a.txt dragged onto the Dock: kept there
            Assert.Equal(["a.txt"], Cfg().Favourites);
            Press(1, 313, 336, 313, 336);                       // its menu: Open | Remove from Dock
            Click(353, 336 - (6 + 17 + 7 + 17) + 3 + 17 + 7 + 8);
            Assert.Empty(Cfg().Favourites);
            Click(240, 54);                                     // the title clicked twice: zoomed, down to the Dock
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4);
            Assert.Equal(0xFFFFFFu, Pixel(m, 20, 300));
            Assert.NotEqual(0xFFFFFFu, Pixel(m, 20, 316));
            Keys(0xE3, 0x1A);                                   // closed: the drive in the Dock opens it again
            Assert.False(Shown());
            Click(293, 336);
            Assert.True(Shown());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_screens_size_is_kept_both_ways_and_the_Dock_can_hide_until_the_pointer_is_at_the_bottom()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(60);      // (NovaOS may start again)
            }
            const uint Dock = 0xE8E9EE;                         // its panel, at its left inside
            Click(30, 8); Click(70, 46);                        // NovaOS → Control Panel, above the Dock
            Click(110 + 110 + 150, 42 + 30 + 11);               // its tab General
            const int Row = 42 + 164 + 16 + 11;                 // its last row: the screen's size
            Click(110 + 20 + 80 + 40, Row);                     // 1280 × 720: NovaOS again, in it
            Assert.Equal(1280, m.Video.ScreenWidth);
            Click(110 + 20 + 40, Row);                          // and back to 640 × 360
            Assert.Equal(640, m.Video.ScreenWidth);
            Assert.Equal(Dock, Pixel(m, 271, 336));
            Click(110 + 230 + 60 + 30, 42 + 64 + 16 + 11);      // the Dock: Auto-hide, so away
            Assert.NotEqual(Dock, Pixel(m, 271, 336));
            var cfg = File.ReadAllBytes(Path.Combine(dir, "system", "novaos.cfg"));
            Assert.Equal((byte)1, cfg[19]);                     // (kept, after the screen's size)
            m.Input.MouseMove(300, 359); Frames(10);            // the pointer at the bottom: out
            Assert.Equal(Dock, Pixel(m, 271, 336));
            m.Input.MouseMove(300, 200); Frames(10);            // above it: away again
            Assert.NotEqual(Dock, Pixel(m, 271, 336));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Control_Panels_picture_tube_and_monitor_open_a_list_of_their_choices_on_their_names()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Press(int x, int y, int x1, int y1)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseMove(x1, y1); Frames(2);
                m.Input.MouseButton(0, false); Frames(10);
            }
            void Click(int x, int y) => Press(x, y, x, y);
            byte Kept(int at) => File.ReadAllBytes(Path.Combine(dir, "system", "novaos.cfg"))[at];
            Click(30, 8); Click(70, 46);                        // NovaOS → Control Panel, at 110, 42
            Click(110 + 110 + 150, 42 + 30 + 11);               // its tab General
            const int Box = 42 + 114 + 16;                      // the tube's and the monitor's boxes: their top
            // the monitor's name clicked: its list, below it, stays; C64, the third, clicked
            Click(110 + 230 + 90, Box + 11);
            Click(110 + 230 + 90, Box + 22 + 3 + 2 * 17 + 8);
            Assert.Equal((byte)2, Kept(15));
            // the tube's name pressed, the pointer moved to the third choice and let go there
            Press(110 + 20 + 90, Box + 11, 110 + 20 + 90, Box + 22 + 3 + 2 * 17 + 8);
            Assert.Equal((byte)2, Kept(13));
            Click(110 + 230 + 170, Box + 11);                   // the arrows still step: the monitor on
            Assert.Equal((byte)3, Kept(15));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_look_from_system_themes_gives_NovaOS_its_colours_and_is_kept_in_novaos_cfg()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        var themes = Path.Combine(dir, "system", "themes");
        Directory.CreateDirectory(themes);
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "themes")))
            File.Copy(f, Path.Combine(themes, Path.GetFileName(f)));
        // one of one's own: a remark, CR LF, = and :, big and small letters, a name it does not know,
        // a colour it cannot read (Light's then), and the accent's light half of it
        File.WriteAllText(Path.Combine(themes, "Mine.theme"),
            "; mine\r\n  Window = #102030 ; its inside\r\nTEXT: #a0B0c0\r\nnothing #123456\r\nborder #12\r\naccentlight 50%\r\n");
        Machine? m = null;
        try
        {
            m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(10);
            }
            uint Colour(int i) => m.Bus.Read32(0xFF01_1000u + (uint)i * 4) & 0xFF_FFFF;
            // Light, as NovaOS is made: the window white, the text dark, the accent's light 24 % of it on white
            Assert.Equal((0xFFFFFFu, 0x181820u, 0xCFDFFCu), (Colour(2), Colour(7), Colour(10)));
            Click(30, 8); Click(70, 46);                        // NovaOS → Control Panel, at 110, 42: Appearance
            const int Box = 42 + 64 + 16;                       // the look's box: its top
            Click(110 + 20 + 10, Box + 11);                     // < : the one before Light (Dark, Light, Midnight, Mine, Paper)
            Assert.Equal((0x1E1F24u, 0xE8E8EEu), (Colour(2), Colour(7)));
            Assert.Equal(0xFFFFFFu, Colour(255));               // (white, on the accent, as it was)
            Click(110 + 20 + 90, Box + 11);                     // its name: the list; the sixth, Mine
            Click(110 + 20 + 90, NovaWord(m, "menu_top") + 3 + 5 * 17 + 8);  // (after Bench Blue, Bench Grey, Dark, Light, Midnight)
            Assert.Equal((0x102030u, 0xA0B0C0u, 0xB0B2BEu), (Colour(2), Colour(7), Colour(5)));
            Assert.Equal(0x224C93u, Colour(10));                // (52, 120, 246) half way to (16, 32, 48)
            var cfg = File.ReadAllBytes(Path.Combine(dir, "system", "novaos.cfg"));
            Assert.Equal("NOSA", System.Text.Encoding.ASCII.GetString(cfg, 0, 4));
            Assert.Equal("Mine\0", System.Text.Encoding.ASCII.GetString(cfg, 20, 5));
            m.Dispose();
            m = Boot(dir);                                      // NovaOS again: in it
            Assert.Equal(0x102030u, Colour(2));
            File.Delete(Path.Combine(themes, "Mine.theme"));    // its file gone: Light's colours
            m.Dispose();
            m = Boot(dir);
            Assert.Equal((0xFFFFFFu, 0x181820u), (Colour(2), Colour(7)));
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void A_look_may_give_windows_other_shapes_and_bring_the_desktops_colours_and_an_accent()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        foreach (var sub in new[] { "themes", "fonts" })
        {
            Directory.CreateDirectory(Path.Combine(dir, "system", sub));
            foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", sub)))
                File.Copy(f, Path.Combine(dir, "system", sub, Path.GetFileName(f)));
        }
        Machine? m = null;
        try
        {
            m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(10);
            }
            uint Role(int i) => m.Bus.Read32(0xFF01_1000u + (uint)i * 4) & 0xFF_FFFF;
            uint Desk() { m.Input.MouseMove(300, 200); Frames(3); return Pixel(m, 2, 30); }
            void Panel() { Click(30, 8); Click(70, 46); }       // NovaOS → Control Panel, at 110, 42
            const int Box = 42 + 64 + 16;
            void Look(int n) { Click(110 + 20 + 90, Box + 11); Click(110 + 20 + 90, Box + 22 + 3 + n * 17 + 8); }
            const uint Blue = 0x3478F6, Orange = 0xEC7A18;

            Panel();
            Click(110 + 20 + 64 + 20, 42 + 128 + 10);           // the desktop: ocean
            var ocean = Desk();
            Assert.Equal(0xFFFFFFu, Pixel(m, 140, 42 + 60));    // (the panel is there, in white)
            Assert.NotEqual(Role(5), Pixel(m, 110, 42));        // Light: its corner is round
            // Bench Blue: square, white on blue with the bar the other way round, the desktop and an accent of its own
            Look(0);
            Assert.Equal((0x0A56A8u, 0xFFFFFFu, 0x0A56A8u, Orange), (Role(2), Role(7), Desk(), Role(9)));
            Assert.Equal(0xFFFFFFu, Pixel(m, 110, 42));         // the corner square
            Assert.Equal(0xFFFFFFu, Pixel(m, 110 + 390, 42 + 4));               // the bar's ground, and its lines:
            Assert.Equal(0x0A56A8u, Pixel(m, 110 + 390, 42 + 5));
            Assert.Equal(0xFFFFFFu, Pixel(m, 300, 2));          // the menu bar
            // … and icons and a pointer of its own (system/themes/bench.icons, bench.pointer), in NovaOS's own's place
            var system = Path.Combine(Root(), "HD", "system");
            byte[] Kept(string name, int length) => [.. Enumerable.Range(0, length).Select(i => m.Bus.Read8(0x100000 + (uint)NovaSymbols.Value[name] + (uint)i))];
            Assert.Equal(File.ReadAllBytes(Path.Combine(system, "themes", "bench.icons")), Kept("icons", 14080));
            Assert.Equal(File.ReadAllBytes(Path.Combine(system, "themes", "bench.pointer")), Kept("pictures", 12 * 19));
            Assert.NotEqual(File.ReadAllBytes(Path.Combine(system, "icons.bin")), Kept("icons", 14080));
            // Bench Grey: a desktop too, but no accent: the one there was
            Look(1);
            Assert.Equal((0xB4B4B4u, 0x8A8E96u, Blue), (Role(2), Desk(), Role(9)));
            Assert.Equal(0xFFFFFFu, Pixel(m, 111, 43));         // the close box: its light edge
            // the same after a new start
            m.Dispose();
            m = Boot(dir);
            Assert.Equal((0xB4B4B4u, 0x8A8E96u, Blue), (Role(2), Desk(), Role(9)));
            Panel(); Frames(60);
            // another of the desktop's colours can be chosen all the same: seven of them, closer to each other
            Click(110 + 20 + 2 * 54 + 20, 42 + 128 + 10);
            var forest = Desk();
            Assert.NotEqual(0x8A8E96u, forest);
            Click(110 + 20 + 6 * 54 + 20, 42 + 128 + 10);       // … and the look's own again
            Assert.Equal(0x8A8E96u, Desk());
            // the panel's buttons: close at the left, minimize at the right (it has no zoom), nothing where the dots were
            Click(110 + 27, 42 + 11);
            Assert.Equal(0xB4B4B4u, Pixel(m, 140, 42 + 60));
            Click(110 + 420 - 12, 42 + 11); Frames(60);
            Assert.Equal(0x8A8E96u, Pixel(m, 520, 42 + 60));    // (in the Dock)
            Panel(); Frames(60);
            Assert.Equal(0xB4B4B4u, Pixel(m, 140, 42 + 60));
            // Sixteen: a bar of dots, and an accent that is none of the eight, black
            Look(10);
            Assert.Equal((0xFFFFFFu, 0x2DB84Fu, 0u), (Role(2), Desk(), Role(9)));
            Assert.Equal(File.ReadAllBytes(Path.Combine(system, "themes", "sixteen.icons")), Kept("icons", 14080));
            for (var x = 0; x < 8; x++)
                Assert.NotEqual(Pixel(m, 110 + 300 + x, 42 + 7), Pixel(m, 110 + 301 + x, 42 + 7));
            Click(110 + 230 + 2 * 22 + 8, Box + 11);            // (another of the eight: that one)
            Assert.NotEqual(0u, Role(9));
            Click(110 + 20 + 90, Box + 11);                     // the last in the list: its name there, whole
            var name = m.Bus.Read32(0x100000 + (uint)NovaSymbols.Value["drop_items"] + 11 * 6 + 2);
            Assert.Equal("Sixteen Mono\0", new string([.. Enumerable.Range(0, 13).Select(i => (char)m.Bus.Read8(name + (uint)i))]));
            Click(600, 200);
            Look(11);
            Assert.Equal((0x8E8E8Eu, 0u), (Desk(), Role(9)));
            m.Dispose();
            m = Boot(dir);
            Assert.Equal((0x8E8E8Eu, 0u), (Desk(), Role(9)));
            Panel(); Frames(60);
            // Light again: what there was before them
            Look(3);
            Assert.Equal((0xFFFFFFu, ocean, Blue), (Role(2), Desk(), Role(9)));
            Assert.Equal(File.ReadAllBytes(Path.Combine(system, "icons.bin")), Kept("icons", 14080));   // (NovaOS's own icons again,
            Assert.Equal(File.ReadAllBytes(Path.Combine(system, "pictures.bin"))[..(12 * 19)], Kept("pictures", 12 * 19));   // and its pointer)
            Click(110 + 15, 42 + 11);
            Assert.NotEqual(0xFFFFFFu, Pixel(m, 520, 42 + 60)); // (closed, by its dot)
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void A_look_may_have_keys_at_the_right_or_stripes_and_white_on_a_dark_title_and_there_may_be_eighteen()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        Directory.CreateDirectory(Path.Combine(dir, "system", "themes"));
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "themes")))
            File.Copy(f, Path.Combine(dir, "system", "themes", Path.GetFileName(f)));
        for (var i = 0; i < 7; i++) File.WriteAllText(Path.Combine(dir, "system", "themes", $"Z{i}.theme"), $"window #00{i}0FF\n");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(10);
            }
            uint Role(int i) => m.Bus.Read32(0xFF01_1000u + (uint)i * 4) & 0xFF_FFFF;
            const int X = 110, Y = 42, Box = Y + 64 + 16;       // the Control Panel
            void Panel() { Click(30, 8); Click(70, 46); }
            void Look(int n) { Click(X + 110, Box + 11); Click(X + 110, NovaWord(m, "menu_top") + 3 + n * 17 + 8); Frames(4); }
            bool There() { m.Input.MouseMove(300, 330); Frames(3); return NovaWord(m, "zcount") == 2; }
            bool Has(uint colour, int x0, int x1, int y0, int y1) => (from x in Enumerable.Range(x0, x1 - x0) from y in Enumerable.Range(y0, y1 - y0) where Pixel(m, x, y) == colour select 1).Any();
            const uint White = 0xFFFFFF, Blue = 0x000088;

            Panel();
            bool Named(uint colour) => Has(colour, 560, 640, 64, 82);           // "Nova HD", under the drive on the desktop
            Assert.True(Named(White));
            Look(5);                                            // Panes: its name white on blue, in the middle
            Assert.False(Named(White));                         // (its desktop is light: the drive's name dark)
            Assert.True(Named(0));
            Assert.Equal(2, m.Bus.Read16(0xDC8));               // (its controls raised, the ROM told so: GuiShape)
            Assert.Equal((White, Blue, 0u), (Role(2), Role(3), Role(7)));
            Assert.True(Has(White, X + 150, X + 270, Y + 4, Y + 18));
            Assert.False(Has(0, X + 150, X + 270, Y + 4, Y + 18));
            Assert.Equal(Blue, Pixel(m, X + 30, Y + 8));
            Assert.Equal(0xC4C4C4u, Pixel(m, X + 3, Y + 5));    // the close key, and its light edge
            Assert.Equal(White, Pixel(m, X + 1, Y + 3));
            Click(X + 10, Y + 11);
            Assert.False(There());

            Panel();
            Look(6);                                            // Panes Teal: the name at the left, the keys at the right
            Assert.True(Has(White, X + 5, X + 100, Y + 4, Y + 18));
            Click(X + 10, Y + 11);                              // (no button there now)
            Assert.True(There());
            Click(X + 420 - 30, Y + 11); Frames(60);            // minimize beside it (it has no zoom)
            Assert.Equal(1, NovaWord(m, "mini_count"));
            Panel(); Frames(60);
            Assert.True(There());
            Click(X + 420 - 10, Y + 11);
            Assert.False(There());

            Panel();
            Look(9);                                            // Pinstripe: stripes from side to side, a line for a shadow
            for (var y = 5; y < 16; y++) Assert.Equal(y % 2 == 1 ? 0u : White, Pixel(m, X + 60, Y + y));
            Assert.Equal(0u, Pixel(m, X + 420, Y + 100));
            Assert.Equal(0xA4A4A4u, Pixel(m, X + 421, Y + 100));

            Assert.Equal(18, NovaWord(m, "look_count"));        // (nineteen files: the last is left out)
            Look(17);
            Assert.Equal(0x0050FFu, Role(2));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_menus_are_held_out_with_the_right_button_if_the_Control_Panel_or_the_look_says_so()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        Directory.CreateDirectory(Path.Combine(dir, "system", "themes"));
        File.WriteAllText(Path.Combine(dir, "system", "themes", "Light.theme"), "menus held\n");
        Machine? m = null;
        try
        {
            m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void To(int x, int y) { m.Input.MouseMove(x, y); Frames(3); }
            void Right(bool down) { m.Input.MouseButton(1, down); Frames(4); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(6);
            }
            int Open() => (short)NovaWord(m, "menu_open");
            uint[] Bar() => [.. Enumerable.Range(0, 420 * 14).Select(i => Pixel(m, 60 + i % 420, 2 + i / 420))];
            int Made() => Directory.GetDirectories(dir, "untitled*").Length;
            const int New = 138, Folder = 18 + 3 + 8;           // the menu New, and its first item
            // the window's titles: the menus shown while there is no Control Panel to say otherwise … held here
            To(300, 250);
            var title = Bar();
            Right(true);                                        // held: the names, no menu yet
            var names = Bar();
            Assert.NotEqual(title, names);
            Assert.Equal(-1, Open());
            To(New, 8);                                         // to a name: its menu; the next: that one's
            Assert.Equal(2, Open());
            To(New + 40, 8);
            Assert.Equal(3, Open());
            To(400, 250);                                       // let go on nothing: shut, nothing done
            Right(false);
            Assert.Equal(-1, Open());
            Assert.Equal(title, Bar());
            Assert.Equal(0, Made());
            Right(true); To(New, 8); To(New + 20, Folder); Right(false);        // let go on New → Folder
            Frames(20);
            Assert.Equal(1, Made());
            Assert.Equal(-1, Open());
            m.Input.KeyDown(0x29); Frames(2); m.Input.KeyUp(0x29); Frames(6);   // (its name not typed: Esc)
            // pressed and let go at once: the menu of what is there, as ever, which stays
            To(400, 330); Right(true);
            Assert.Equal(-1, Open());
            Right(false);
            Assert.True(Open() >= 0);
            Click(600, 100);
            Assert.Equal(-1, Open());
            // the left button on the bar: the menus as they are always opened
            Click(New, 8);
            Assert.Equal(2, Open());
            Assert.NotEqual(title, Bar());
            Click(New + 20, Folder); Frames(20);
            Assert.Equal(2, Made());
            m.Input.KeyDown(0x29); Frames(2); m.Input.KeyUp(0x29); Frames(6);
            // Ctrl and the left button as the right one
            To(300, 330);
            m.Input.KeyDown(0xE0); Frames(2);
            m.Input.MouseButton(0, true); Frames(4);
            To(New, 8);
            Assert.Equal(2, Open());
            To(New + 20, Folder);
            m.Input.MouseButton(0, false); Frames(4);
            m.Input.KeyUp(0xE0); Frames(20);
            Assert.Equal(3, Made());
            m.Input.KeyDown(0x29); Frames(2); m.Input.KeyUp(0x29); Frames(6);
            // the Control Panel, General: Always Shown, kept
            Click(30, 8); Click(70, 46);
            Click(110 + 259, 42 + 40);
            Click(110 + 20 + 150, 42 + 214 + 16 + 11);
            To(600, 200);
            Assert.Equal(names, Bar());
            m.Dispose();
            m = Boot(dir);
            Assert.Equal(1, NovaWord(m, "menu_way"));
            To(300, 250);
            Assert.Equal(names, Bar());
            Right(true); To(New, 8); Right(false);              // (the right button holds nothing out)
            Assert.True(Open() is -1 or >= 10);
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void A_folder_windows_buttons_are_boxes_at_both_ends_in_a_look_that_says_so()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        Directory.CreateDirectory(Path.Combine(dir, "sub", "inner"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "themes"));
        File.WriteAllText(Path.Combine(dir, "system", "themes", "Light.theme"),
            "Buttons: Boxes\nframe = round ; as it is\nframe hexagonal\nbuttons many\nshadow none\nname left\n");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            const uint White = 0xFFFFFF;
            const int X = 48, Y = 43, Bar = Y + 11;             // the drive's window: sub/, system/, a.txt
            uint At(int x, int y) { m.Input.MouseMove(600, 300); Frames(3); return Pixel(m, x, y); }
            var desk = At(X - 1, Y + 100);
            int Right() { m.Input.MouseMove(600, 300); Frames(3); var x = X + 60; while (Pixel(m, x, Y + 30) != Pixel(m, 630, Y + 30)) x++; return x - 1; }
            var right = Right();
            Assert.NotEqual(White, At(137, 90));                // sub's icon
            Click(137, 90); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
            Assert.Equal(White, At(221, 90));                   // sub: only inner/
            Click(X + 1 + 20 + 10, Bar);                        // back: beside close
            Assert.NotEqual(White, At(221, 90));
            Click(X + 1 + 40 + 10, Bar);                        // forward
            Assert.Equal(White, At(221, 90));
            Click(right - 10, Bar); Frames(60);                 // zoom: the last at the right
            Assert.NotEqual(desk, At(X - 20, Y + 60));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_look_may_name_a_font_that_all_of_NovaOS_is_drawn_with()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        foreach (var sub in new[] { "themes", "fonts" })
        {
            Directory.CreateDirectory(Path.Combine(dir, "system", sub));
            foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", sub)))
                File.Copy(f, Path.Combine(dir, "system", sub, Path.GetFileName(f)));
        }
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(10);
            }
            uint Text() => m.Bus.Read32(0xFF01_1000u + 7 * 4) & 0xFF_FFFF;
            // the menu bar's words: their text's pixels
            int Inked() => (from x in Enumerable.Range(0, 400) from y in Enumerable.Range(0, 18) where Pixel(m, x, y) == Text() select 1).Count();
            uint Font() => m.Bus.Read32(0x0DC0);
            Assert.Equal(0u, Font());                                   // Light: the ROM's
            var light = Inked();
            Click(30, 8); Click(70, 46);                                // the Control Panel: Appearance
            const int Box = 42 + 64 + 16;
            Click(110 + 20 + 90, Box + 11);                             // the looks: two Benches, Dark, Light, Midnight, two Panes, Paper, Phosphor
            Click(110 + 20 + 90, Box + 22 + 3 + 8 * 17 + 8);
            Assert.Equal(BitmapFont.Magic, m.Bus.Read32(Font()));      // its font, blocky.n68f
            Assert.Equal(0x8CFF9Eu, Text());
            Assert.True(Inked() > light * 4 / 3, $"{Inked()} after {light}");   // all drawn again: the letters thicker
            Click(110 + 20 + 10, Box + 11);                             // < : Paper, which names none
            Assert.Equal(0u, Font());
            Assert.Equal(light, Inked());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_folder_window_goes_back_and_forward_on_its_way_with_its_buttons_and_Cmd_brackets()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        Directory.CreateDirectory(Path.Combine(dir, "sub", "inner"));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);            // (not the second click of a double-click)
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            void Open(int x, int y) { Click(x, y); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            void Look() { m.Input.MouseMove(400, 250); Frames(2); }    // (the pointer out of the way)
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(6);
            }
            // the drive's window: sub/, system/, a.txt; sub: inner/; inner: nothing. Which one shows:
            const uint White = 0xFFFFFF;
            string Where() { Look(); return Pixel(m, 137, 90) == White ? "inner" : Pixel(m, 221, 90) == White ? "sub" : "top"; }
            const int Back = 48 + 64 + 8, Forward = 48 + 82 + 8, Buttons = 43 + 11;
            Assert.Equal("top", Where());
            Open(137, 90);
            Assert.Equal("sub", Where());
            Open(137, 90);
            Assert.Equal("inner", Where());
            Click(Back, Buttons);
            Assert.Equal("sub", Where());
            Click(Back, Buttons);
            Assert.Equal("top", Where());
            Click(Forward, Buttons);
            Assert.Equal("sub", Where());
            Keys(0xE3, 0x30);                                   // Cmd+]: forward
            Assert.Equal("inner", Where());
            Keys(0xE3, 0x2F);                                   // Cmd+[: back
            Assert.Equal("sub", Where());
            Keys(0x2A);                                         // Backspace: up, a new way: forward forgotten
            Assert.Equal("top", Where());
            Keys(0xE3, 0x30);
            Assert.Equal("top", Where());
            Click(Back, Buttons);                               // but back still goes back
            Assert.Equal("sub", Where());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_folder_windows_way_goes_up_after_a_reset_and_follows_a_folder_renamed()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        Directory.CreateDirectory(Path.Combine(dir, "sub", "inner"));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            void Open(int x, int y) { Click(x, y); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            void Look() { m.Input.MouseMove(400, 250); Frames(2); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(6);
            }
            const uint White = 0xFFFFFF;
            string Where() { Look(); return Pixel(m, 137, 90) == White ? "inner" : Pixel(m, 221, 90) == White ? "sub" : "top"; }
            const int Back = 48 + 64 + 8, Forward = 48 + 82 + 8, Buttons = 43 + 11;
            Open(137, 90);
            Open(137, 90);
            Assert.Equal("inner", Where());
            Frames(60);
            m.Reset(soft: true);                                // a reset: the window where it was, its way
            Frames(60);                                         // only that folder
            Assert.Equal("inner", Where());
            Click(Back, Buttons);                               // back: up, and up again
            Assert.Equal("sub", Where());
            Click(Back, Buttons);
            Assert.Equal("top", Where());
            Click(Forward, Buttons);                            // forward: down again, the way it came
            Assert.Equal("sub", Where());
            Click(Forward, Buttons);
            Assert.Equal("inner", Where());
            Click(Back, Buttons);
            Click(Back, Buttons);
            Assert.Equal("top", Where());
            Click(137, 90);                                     // sub renamed dub: the way follows it
            Keys(0x3B);
            m.Input.Text("dub"); Frames(12);
            Keys(0x28);
            Frames(10);
            Assert.True(Directory.Exists(Path.Combine(dir, "dub", "inner")));
            Click(Forward, Buttons);
            Assert.Equal("sub", Where());
            Click(Forward, Buttons);
            Assert.Equal("inner", Where());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Files_are_cut_copied_and_pasted_and_a_folder_never_into_itself()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        Directory.CreateDirectory(Path.Combine(dir, "sub"));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            void Open(int x, int y) { Click(x, y); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            void Cmd(int key)
            {
                m.Input.KeyDown(0xE3); Frames(1);
                m.Input.KeyDown(key); Frames(2);
                m.Input.KeyUp(key); m.Input.KeyUp(0xE3); Frames(6);
            }
            const int X = 0x1B, C = 0x06, V = 0x19, Back = 0x2F, Forward = 0x30;
            string[] In(string folder) => Directory.GetFiles(Path.Combine(dir, folder)).Select(Path.GetFileName).Order().ToArray()!;
            // the drive's window: sub/, system/, a.txt
            Click(305, 90); Cmd(C);                             // a.txt copied …
            Open(137, 90); Cmd(V);                              // … into sub, and again: "a copy"
            Cmd(V);
            Assert.Equal(["a copy.txt", "a.txt"], In("sub"));
            Assert.True(File.Exists(Path.Combine(dir, "a.txt")));
            Cmd(Back); Click(305, 90); Cmd(X);                  // cut, and pasted in sub: moved there
            Cmd(Forward); Cmd(V);
            Assert.False(File.Exists(Path.Combine(dir, "a.txt")));
            Assert.Equal(["a copy 2.txt", "a copy.txt", "a.txt"], In("sub"));
            Cmd(V);                                             // moved: forgotten, nothing more
            Assert.Equal(3, In("sub").Length);
            Cmd(Back); Click(137, 90); Cmd(C);                  // sub copied, pasted into itself: no
            Open(137, 90); Cmd(V);
            Assert.False(Directory.Exists(Path.Combine(dir, "sub", "sub")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void NovaOS_plays_a_song_larger_than_a_text_window_holds()
    {
        // 2 MB: a long silent sample first, then the one played, after the first megabyte
        const int Rate = 22050;
        var silent = new float[1_000_000];
        var tone = Enumerable.Range(0, Rate / 2).Select(i => MathF.Sin(i * MathF.Tau * 440 / Rate) * 0.8f).ToArray();
        static string Inst(string name) =>
            "{\"Name\":\"" + name + "\",\"Wave\":\"Sample\",\"Sample\":\"" + name + ".wav\",\"Volume\":1,\"SampleNote\":60,\"Sustain\":100}";
        var json = "{\"Format\":\"AmosTracker\",\"Version\":1,\"Title\":\"Big\",\"Speed\":6,\"Tempo\":125,\"Channels\":1,"
            + "\"Instruments\":[" + Inst("pad") + "," + Inst("tone") + "],"
            + "\"Order\":[0],\"Patterns\":[[\"C-4 02 ...\"" + string.Concat(Enumerable.Repeat(",\"--- .. ...\"", 63)) + "]]}";
        var song = Nova68.Music.TrackerSong.FromJson(json);
        var bytes = Nova68.Music.SongWriter.Write(song, name => new Nova68.Music.SampleData(name.StartsWith("pad") ? silent : tone, Rate));
        Assert.True(bytes.Length > 0x100000, $"the song is larger than 1 MB ({bytes.Length})");
        var dir = DriveWith("song.n68s", bytes);
        try
        {
            using var m = Boot(dir);
            OpenSecond(m);
            double sum = 0;
            for (var i = 0; i < 60; i++)
            {
                m.RunFrame();
                foreach (var v in m.Audio.FrameSamples) sum += v * v;
            }
            Assert.True(sum > 1, $"the sample after the first megabyte is heard ({sum:0.0})");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("song.mod")]
    [InlineData("song.xm")]
    [InlineData("song.amostrk")]
    public void NovaOS_plays_a_MOD_an_XM_and_a_tracker_song_as_they_are(string name)
    {
        var dir = DriveWith("x", []);
        File.Delete(Path.Combine(dir, "x"));
        ModuleTests.WriteSong(Path.Combine(dir, name));
        try
        {
            using var m = Boot(dir);
            OpenSecond(m);
            double sum = 0;
            for (var i = 0; i < 60; i++)
            {
                m.RunFrame();
                foreach (var v in m.Audio.FrameSamples) sum += v * v;
            }
            Assert.True(sum > 1, $"the song is heard ({sum:0.0})");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_player_lists_its_songs_folder_goes_back_and_forward_plays_the_next_and_takes_dropped_songs()
    {
        var dir = DriveWith("x", []);
        File.Delete(Path.Combine(dir, "x"));
        foreach (var n in new[] { "alpha.mod", "beta.xm", "delta.mod", "epsilon.xm", "gamma.amostrk" })
            ModuleTests.WriteSong(Path.Combine(dir, n));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Drag(int x0, int y0, int x1, int y1)
            {
                m.Input.MouseMove(x0, y0); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseMove((x0 + x1) / 2, (y0 + y1) / 2); Frames(2);
                m.Input.MouseMove(x1, y1); Frames(2);
                m.Input.MouseButton(0, false); Frames(6);
            }
            void Click(int x, int y) => Drag(x, y, x, y);
            var px = 96;                                        // the player, an app: in the middle, above the Dock (its
            const int Py = 19, Top = Py + 22 + 98, Row = 14, Buttons = Py + 22 + 66 + 11;    // top at the menu bar)
            bool Lit(int row) { m.Input.MouseMove(20, 340); Frames(2); return Pixel(m, px + 12, Top + row * Row + 5) == 0x3478F6; }
            int At() => Enumerable.Range(0, 8).FirstOrDefault(Lit, -1);
            OpenSecond(m);                                      // alpha.mod: the folder's five on its list
            Frames(4);
            Assert.Equal(0, At());
            Click(px + 134, Buttons);                           // >>
            Assert.Equal(1, At());
            Click(px + 26, Buttons);                            // <<
            Assert.Equal(0, At());
            Click(px + 60, Top + 3 * Row + 5);                  // a row: that one
            Assert.Equal(3, At());
            Frames(60 * 9);                                     // (a pattern of 64 rows at speed 6: 7.7 s) then the next
            Assert.Equal(4, At());
            Drag(px + 150, Py + 11, px + 150 + 244, Py + 11);   // the player aside, and alpha.mod dropped on it
            px += 244;
            Drag(221, 90, px + 200, Top + 60);                  // (beside the drive's window, now in front)
            Click(px + 200, Py + 11);                           // the player in front again
            m.Input.MouseMove(20, 340); Frames(2);
            var sixth = Enumerable.Range(px + 12, 60).Any(x => Pixel(m, x, Top + 5 * Row + 6) != 0xFFFFFF);
            Assert.True(sixth, "a sixth song on the list");
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>A sound the host "decodes": a tone, left 440 Hz and right 660 Hz, at half strength.</summary>
    private sealed class Tone(int rate, int frames) : ISoundSource
    {
        private int _at;
        public int Rate => rate;
        public long Frames => frames;
        public bool Disposed { get; private set; }
        public int Read(short[] stereo, int count)
        {
            var n = Math.Min(count, frames - _at);
            for (var i = 0; i < n; i++, _at++)
            {
                stereo[i * 2] = (short)(16000 * Math.Sin(2 * Math.PI * 440 * _at / rate));
                stereo[i * 2 + 1] = (short)(16000 * Math.Sin(2 * Math.PI * 660 * _at / rate));
            }
            return n;
        }
        public void Rewind() => _at = 0;
        public void Dispose() => Disposed = true;
    }

    [Fact]
    public void The_player_plays_an_MP3_the_host_decodes_through_the_sound_chips_stream()
    {
        var dir = DriveWith("tone.mp3", new byte[16]);
        try
        {
            using var m = Boot(dir);
            var tones = new List<Tone>();
            m.Host.SoundReader = (p, _) => p.EndsWith(".mp3") ? new Tone(32000, 64000) is var t && tones.Count < 99 ? Add(t) : null : null;
            Tone Add(Tone t) { tones.Add(t); return t; }
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            bool Shows(string text)
            {
                var key = System.Text.Encoding.UTF8.GetBytes(text);
                var ram = m.Bus.Ram;
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            double Loudest(int frames)
            {
                double peak = 0;
                for (var f = 0; f < frames; f++)
                {
                    m.RunFrame();
                    foreach (var x in m.Audio.FrameSamples) peak = Math.Max(peak, Math.Abs(x));
                }
                return peak;
            }
            m.Input.MouseMove(221, 90); Frames(20);             // tone.mp3, after system/: a double-click
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(3);
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false);
            Frames(40);
            Assert.True(m.Audio.StreamOnStereo16);              // the chip's stream, on the ring the host fills
            Assert.InRange(Loudest(30), 0.3, 1.0);              // the tone, heard
            Assert.True(Shows("0:01 of 0:02"));                 // where it is, of its length
            var first = tones[^1];
            Frames(90);                                         // past its two seconds: ended, its decoder closed,
            Assert.True(first.Disposed);                        // and the list's next (itself again) playing
            Assert.True(tones.Count >= 2 && !tones[^1].Disposed);
            Assert.True(m.Audio.StreamOnStereo16);
            m.Dispose();                                        // no file left open (that one is no MP3: NLayer,
            using (File.Open(Path.Combine(dir, "tone.mp3"), FileMode.Open, FileAccess.Read, FileShare.None)) { }   // failing, kept it)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_player_adds_songs_from_its_browser_and_shows_a_scope_and_a_spectrum_of_what_is_heard()
    {
        var dir = DriveWith("x", []);
        File.Delete(Path.Combine(dir, "x"));
        File.Copy(Path.Combine(Root(), "HD", "system", "icons.bin"), Path.Combine(dir, "system", "icons.bin"));
        Directory.CreateDirectory(Path.Combine(dir, "Music", "Mods"));
        foreach (var n in new[] { "alpha.amostrk", "beta.mod" })     // (the first a synth's note that lasts)
            ModuleTests.WriteSong(Path.Combine(dir, "Music", "Mods", n));
        try
        {
            using var m = Boot(dir, "system/apps/player.app");
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            const int ox = 96, oy = 41;                         // its contents: in the middle, at the menu bar
            void Click(int x, int y, int times = 1)
            {
                m.Input.MouseMove(ox + x, oy + y); Frames(30);
                for (var k = 0; k < times; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(3); }
                Frames(6);
            }
            void Tab() { m.Input.Char(9); Frames(4); }
            bool Shows(string text)
            {
                var key = System.Text.Encoding.UTF8.GetBytes(text);
                var ram = m.Bus.Ram;
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            uint Tap() => m.Audio.Read(Audio.GlobalBase + Audio.GTapAddr, 4);
            bool Green(int y0, int y1) => Enumerable.Range(y0, y1 - y0).Any(y => Enumerable.Range(ox + 8, 432).Any(x => Pixel(m, x, oy + y) == 0x34C759));
            Click(190, 77);                                     // Add...: /Music/, its folder above (..) and Mods
            Click(100, 96 + 22 + 16 + 8, 2);                    // Mods, double-clicked: in it
            Click(400, 106);                                    // Add All: its two songs, the first played
            Frames(10);
            Assert.True(Shows("/Music/Mods/alpha.amostrk\0"));
            Assert.True(Shows("/Music/Mods/beta.mod\0"));
            Click(190, 77);                                     // Done
            Assert.Equal(0u, Tap());
            Tab(); Tab();                                       // Info, then Scope: the chip copies what is heard
            Frames(60);
            var tap = (int)Tap();
            Assert.NotEqual(0, tap);
            Assert.Contains(Enumerable.Range(0, 2048), i => m.Bus.Ram[tap + i * 2] != 0 || m.Bus.Ram[tap + i * 2 + 1] != 0);
            Assert.True(Green(96, 270));                        // its wave
            Tab();                                              // Spectrum: lit blocks, green at the bottom
            Frames(60);
            Assert.True(Green(240, 270));
            Tab();                                              // the list again: no longer copied
            Assert.Equal(0u, Tap());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Files_are_chosen_with_Shift_and_Cmd_and_copied_and_dragged_together()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        File.WriteAllText(Path.Combine(dir, "b.txt"), "b");
        Directory.CreateDirectory(Path.Combine(dir, "sub"));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Drag(int x0, int y0, int x1, int y1, int modifier = 0)
            {
                m.Input.MouseMove(x0, y0); Frames(40);
                if (modifier != 0) { m.Input.KeyDown(modifier); Frames(1); }
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseMove((x0 + x1) / 2, (y0 + y1) / 2); Frames(2);
                m.Input.MouseMove(x1, y1); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
                if (modifier != 0) { m.Input.KeyUp(modifier); Frames(1); }
                Frames(4);
            }
            void Click(int x, int y, int modifier = 0) => Drag(x, y, x, y, modifier);
            void Open(int x, int y) { Click(x, y); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            void Cmd(int key)
            {
                m.Input.KeyDown(0xE3); Frames(1);
                m.Input.KeyDown(key); Frames(2);
                m.Input.KeyUp(key); m.Input.KeyUp(0xE3); Frames(6);
            }
            const int Shift = 0xE1, CmdKey = 0xE3, A = 305, B = 389, Row = 90;
            string[] In(string folder) => Directory.GetFiles(Path.Combine(dir, folder)).Select(Path.GetFileName).Order().ToArray()!;
            // the drive's window: sub/, system/, a.txt, b.txt
            Click(A, Row); Click(B, Row, Shift);                // a.txt, and with Shift b.txt: both
            Cmd(0x06);                                          // Cmd+C
            Open(137, Row); Cmd(0x19);                          // in sub, Cmd+V: both copied
            Assert.Equal(["a.txt", "b.txt"], In("sub"));
            Cmd(0x2F);                                          // back
            Click(A, Row); Click(B, Row, CmdKey);               // a.txt, and with Cmd b.txt
            Drag(A, Row, 346, 336);                             // both dragged into the Trash
            Assert.Equal(["a.txt", "b.txt"], In(".trash"));
            Assert.False(File.Exists(Path.Combine(dir, "a.txt")) || File.Exists(Path.Combine(dir, "b.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_app_opens_in_a_window_of_its_own_and_its_controls_answer_presses()
    {
        var app = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "apps", "controls", "controls.app"));
        var dir = DriveWith("controls.app", app);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(30);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
                m.Input.MouseMove(600, 300); Frames(4);
            }
            uint Pixel(int x, int y) => m.Screen[y * 640 + x] | 0xFF000000u;
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 })        // the drive's window: system/, controls.app
            {
                m.Input.KeyDown(key); Frames(2);
                m.Input.KeyUp(key); Frames(2);
            }
            Frames(10);
            // in the middle of the screen: 240 × 130 contents under its title bar, at 200, 134
            const int X = 200, Y = 134;
            var accent = Pixel(X + 20, Y + 36);                     // the default button's face
            Assert.NotEqual(accent, Pixel(X + 127, Y + 41));        // the box: not ticked
            Click(X + 127, Y + 41);
            Assert.Equal(accent, Pixel(X + 127, Y + 41));           // ticked
            var text = Enumerable.Range(0, 120 * 12).Select(i => Pixel(X + 16 + i % 120, Y + 12 + i / 120)).ToArray();
            Click(X + 40, Y + 40);                                  // the button: "Pressed 1 times"
            Assert.NotEqual(text, Enumerable.Range(0, 120 * 12).Select(i => Pixel(X + 16 + i % 120, Y + 12 + i / 120)).ToArray());
            Assert.NotEqual(accent, Pixel(X + 140, Y + 68));        // the second segment chosen, not the third …
            Click(X + 140, Y + 76);
            Assert.Equal(accent, Pixel(X + 140, Y + 68));           // … until it is pressed
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_apps_source_is_built_and_opened_as_an_app_which_takes_typing_keys_and_presses()
    {
        var source = File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "apps", "calculator.s"));
        var dir = DriveWith("calculator.s", source);
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator.form"), Path.Combine(dir, "calculator.form"));   // its form, beside it
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator_form.i"), Path.Combine(dir, "calculator_form.i"));   // and its ids
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator_icon.bin"), Path.Combine(dir, "calculator_icon.bin"));   // and its icon
        try
        {
            using var m = Boot(dir);
            m.Host.Builder = (src, program) => Nova68.Basic.ProgramBuilder.Build(src, program, [Path.Combine(Root(), "sdk")]);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            m.Input.MouseMove(221 + 84, 90);                        // the source, after system/ and its form
            for (var i = 0; i < 2; i++)
            {
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(2);
            }
            Frames(30);
            Assert.Equal("system/novaos.n68", System.Text.Encoding.ASCII.GetString(m.Bus.Ram, 0xC80, 64).Split('\0')[0]);
            // the app in its room: "NAPP", then its event routine moved there (in its text); the number it shows,
            // as text, after its text and data (the first of its BSS)
            var program = File.ReadAllBytes(Path.Combine(dir, "calculator.app"));
            var size = System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(program.AsSpan(2))
                     + System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(program.AsSpan(6));
            var ram = m.Bus.Ram;
            var at = Enumerable.Range(0, ram.Length / 2 - 4).Select(i => i * 2).First(i =>
                ram[i] == 'N' && ram[i + 1] == 'A' && ram[i + 2] == 'P' && ram[i + 3] == 'P'
                && System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(ram.AsSpan(i + 4)) - (uint)i is >= 16 and var d && d < (uint)size);
            string Shown() => System.Text.Encoding.ASCII.GetString(ram, at + size, 32).Split('\0')[0];
            void Type(string text) { m.Input.Text(text); Frames(4); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(2); }
            Type("12*3=");
            Assert.Equal("36", Shown());
            Key(0x29);                                          // Esc: cleared
            Assert.Equal("0", Shown());
            Type("7-10=");
            Assert.Equal("-3", Shown());
            Type("0.1+"); Type("0.2=");                         // decimals (in bits: the keyboard's queue holds 7)
            Assert.Equal("0.3", Shown());
            Type("10/4=");
            Assert.Equal("2.5", Shown());
            Type("=");                                          // = again: ÷ 4 once more
            Assert.Equal("0.625", Shown());
            Type("2,5");                                        // a comma as the point; Backspace takes a digit away
            Key(0x2A);
            Assert.Equal("2.", Shown());
            Type("1/0=");
            Assert.Equal("Error", Shown());
            // its window in the middle, above the Dock: 210 × 270 contents at 215, 42; the button 9 is the third of the
            // fourth row
            m.Input.MouseMove(215 + 12 + 2 * 48 + 21, 42 + 84 + 2 * 30 + 13); Frames(30);
            m.Input.MouseButton(0, true); Frames(2);
            m.Input.MouseButton(0, false); Frames(4);
            Assert.Equal("9", Shown());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_double_click_on_a_file_opens_the_app_in_system_apps_whose_header_lists_its_extension()
    {
        var dir = DriveWith("note.abc", "hello"u8.ToArray());
        try
        {
            // an app for .abc and .def files: what it is given, at $200000
            Build(Path.Combine(dir, "system", "apps", "abc.s"), """
                        include "nova68.i"
                        text
                        dc.l    "NAPP"
                        dc.l    event
                        dc.w    120,60
                        dc.l    title
                        dc.l    0
                        dc.l    types
                event:  cmp.l   #EV_FILE,d0
                        bne.s   .none
                        move.l  d2,$200000
                        move.l  d1,a0
                        lea     $200004,a1
                .copy:  move.b  (a0)+,(a1)+
                        bne.s   .copy
                .none:  moveq   #0,d0
                        rts
                        data
                title:  dc.b    "ABC",0
                types:  dc.b    "def",0,"abc",0,0
                """);
            File.Move(Path.Combine(dir, "system", "apps", "abc.n68"), Path.Combine(dir, "system", "apps", "abc.app"));
            using var m = Boot(dir);
            OpenSecond(m);                                      // note.abc, after system/
            for (var i = 0; i < 10; i++) m.RunFrame();
            Assert.Equal(0u, m.Bus.Read32(0x200000));           // opened with it
            Assert.Equal("/note.abc", System.Text.Encoding.ASCII.GetString(m.Bus.Ram, 0x200004, 64).Split('\0')[0]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_app_shows_its_own_icon_from_its_header_and_one_without_NovaOS_s()
    {
        var dir = DriveWith("x", []);
        File.Delete(Path.Combine(dir, "x"));
        try
        {
            // red.app: a red square for an icon (colour 19, C_RED); plain.app: none
            foreach (var (name, icon) in new[] { ("red", "icon"), ("plain", "0") })
            {
                Build(Path.Combine(dir, name + ".s"), $"""
                            include "nova68.i"
                            text
                            dc.l    "NAPP"
                            dc.l    event
                            dc.w    100,50
                            dc.l    title
                            dc.l    0,0
                            dc.l    {icon}
                    event:  moveq   #0,d0
                            rts
                            data
                    title:  dc.b    "{name}",0
                            even
                    icon:   dcb.b   32*32,19
                    """);
                File.Delete(Path.Combine(dir, name + ".s"));
                File.Move(Path.Combine(dir, name + ".n68"), Path.Combine(dir, name + ".app"));
            }
            using var m = Boot(dir);
            // the drive's window: plain.app, red.app, system/ … as icons, folders first: system/ at 137, then
            // plain.app at 221 and red.app at 305
            bool Red(int x0) => Enumerable.Range(0, 32 * 32).Any(i => Pixel(m, x0 - 16 + i % 32, 60 + i / 32) == 0xFF6058);
            Assert.False(Red(221));
            Assert.True(Red(305));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_app_has_up_to_four_menus_in_the_bar_and_where_it_has_no_room_those_after_the_first_are_its_submenus()
    {
        var dir = DriveWith("x", []);
        File.Delete(Path.Combine(dir, "x"));
        try
        {
            // an app with three menus (MENU_MORE after a menu's last item: another follows), what is chosen at $7F00000
            // (high in memory, far above what NovaOS draws in):
            // short.app's names all have room in the bar, long.app's have not at 640 across
            foreach (var (name, two, three) in new[] { ("short", "Two", "Three"), ("long", "A Second Menu With A Long Name", "And A Third One As Long As That") })
            {
                Build(Path.Combine(dir, name + ".s"), $"""
                            include "nova68.i"
                            text
                            dc.l    "NAPP"
                            dc.l    event
                            dc.w    200,100
                            dc.l    title
                            dc.l    0,0,0
                            dc.l    menu
                    event:  cmp.l   #EV_MENU,d0
                            bne.s   .none
                            move.l  d1,$7F00000
                    .none:  moveq   #0,d0
                            rts
                            data
                    title:  dc.b    "{name}",0
                    t1:     dc.b    "One",0
                    t2:     dc.b    "{two}",0
                    t3:     dc.b    "{three}",0
                    i1:     dc.b    "First",0
                    i2:     dc.b    "Second",0
                    i3:     dc.b    "Third",0
                    i4:     dc.b    "Fourth",0
                            even
                    menu:   dc.l    t1
                            dc.w    1
                            dc.l    i1
                            dc.w    MENU_MORE
                            dc.l    t2
                            dc.w    2
                            dc.l    i2
                            dc.w    3+MENU_CHECKED
                            dc.l    i3
                            dc.w    MENU_MORE
                            dc.l    t3
                            dc.w    4
                            dc.l    i4
                            dc.w    -1
                    """);
                File.Delete(Path.Combine(dir, name + ".s"));
                File.Move(Path.Combine(dir, name + ".n68"), Path.Combine(dir, name + ".app"));
            }
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            foreach (var folded in new[] { false, true })
            {
                using var m = Boot(dir, folded ? "long.app" : "short.app");
                Assert.Equal(640, m.Video.ScreenWidth);
                void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
                void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(40); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
                int Word(string name, int at = 0) => (short)m.Bus.Read16(At(name) + (uint)at);
                uint Chosen() => m.Bus.Read32(0x7F00000);
                Frames(20);
                if (!folded)
                {
                    Assert.Equal((9, 0), (Word("bar_menus"), Word("bar_folded")));      // NovaOS's six, and its three
                    Click(Word("menu_x", 2 * 7) + 4, 8);                                // Two: Second, Third (ticked)
                    Click(Word("menu_left") + 20, Word("menu_top") + 3 + 17 + 8);
                    Assert.Equal(3u, Chosen());                                         // (its id, without the tick)
                    Click(Word("menu_x", 2 * 8) + 4, 8);                                // Three: Fourth
                    Click(Word("menu_left") + 20, Word("menu_top") + 3 + 8);
                    Assert.Equal(4u, Chosen());
                    Click(Word("menu_x", 2 * 6) + 4, 8);                                // One: First
                    Click(Word("menu_left") + 20, Word("menu_top") + 3 + 8);
                    Assert.Equal(1u, Chosen());
                }
                else
                {
                    Assert.Equal((7, 1), (Word("bar_menus"), Word("bar_folded")));      // one in the bar: First, a line, then
                    Click(Word("menu_x", 2 * 6) + 4, 8);                                // the other two as submenus
                    m.Input.MouseMove(Word("menu_left") + 20, Word("menu_top") + 3 + 17 + 7 + 17 + 8); Frames(20);
                    Assert.Equal(3, Word("sub_open"));                                  // its third's, the second of them
                    Click(Word("sub_left") + 20, Word("sub_top") + 3 + 8);              // Fourth
                    Assert.Equal(4u, Chosen());
                    Click(Word("menu_x", 2 * 6) + 4, 8);
                    m.Input.MouseMove(Word("menu_left") + 20, Word("menu_top") + 3 + 17 + 7 + 8); Frames(20);
                    Assert.Equal(2, Word("sub_open"));
                    Click(Word("sub_left") + 20, Word("sub_top") + 3 + 17 + 8);         // Third
                    Assert.Equal(3u, Chosen());
                    Click(Word("menu_x", 2 * 6) + 4, 8);                                // and its own item still
                    Click(Word("menu_left") + 20, Word("menu_top") + 3 + 8);
                    Assert.Equal(1u, Chosen());
                }
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Run_in_the_editor_opens_an_apps_source_as_an_app_beside_it()
    {
        // two apps at once: the editor's room first among the apps', the calculator's after it
        // (it went to address 0 when a window that is not an app came before the editor's)
        var source = File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "apps", "calculator.s"));
        var dir = DriveWith("calc.s", source);
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator.form"), Path.Combine(dir, "calculator.form"));   // its form, beside it
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator_form.i"), Path.Combine(dir, "calculator_form.i"));   // and its ids
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator_icon.bin"), Path.Combine(dir, "calculator_icon.bin"));   // and its icon
        try
        {
            using var m = Boot(dir);
            m.Host.Builder = (src, prg) => Nova68.Basic.ProgramBuilder.Build(src, prg, [Path.Combine(Root(), "sdk")]);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            m.Input.MouseMove(221, 90); Frames(2);
            m.Input.KeyDown(0xE2); Frames(1);                   // Alt with the double-click: in the editor
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            m.Input.KeyUp(0xE2); Frames(20);
            m.Input.KeyDown(0xE2); Frames(1); m.Input.KeyDown(0x1B); Frames(3);    // Alt+X: built and run
            m.Input.KeyUp(0x1B); m.Input.KeyUp(0xE2); Frames(60);
            Assert.True(File.Exists(Path.Combine(dir, "calc.app")));
            Assert.DoesNotContain(TextScreen.Read(m), l => l.Contains("Exception"));
            Assert.Contains(Enumerable.Range(215 + 156, 42), x => Pixel(m, x, 42 + 234 + 13) == 0x3478F6);    // its = key, on the accent
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_designer_puts_a_control_on_a_form_and_saves_it_the_others_as_they_were()
    {
        var form = File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "apps", "calculator.form"));
        var dir = DriveWith("calc.form", form);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            m.Input.MouseMove(221, 90); Frames(2);              // a double-click on the form: the designer
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            Frames(20);
            // in its window's contents (wherever NovaOS put it: it is 600 wide): the toolbox's third
            // (Button, the first of its second row), then the form (at 162, 12 in them) clicked at
            // 170, 20: a button there, as far right as fits (130)
            var (top, left) = FrontOrigin(m);
            Click(left + 8 + 20, top + 8 + 23 + 10);
            Click(left + 162 + 170, top + 12 + 20);
            m.Input.KeyDown(0xE2); Frames(1); m.Input.KeyDown(0x16); Frames(3);    // Alt+S
            m.Input.KeyUp(0x16); m.Input.KeyUp(0xE2); Frames(4);
            var saved = File.ReadAllBytes(Path.Combine(dir, "calc.form"));
            static int W(byte[] b, int at) => b[at] << 8 | b[at + 1];
            Assert.Equal("NFRM"u8.ToArray(), saved[..4]);
            Assert.Equal(32, W(saved, 10));
            for (var i = 0; i < 31; i++)                        // kind, flags, id, x, y, w, h as they were
                Assert.Equal(form.AsSpan(16 + i * 20, 12).ToArray(), saved.AsSpan(16 + i * 20, 12).ToArray());
            var last = 16 + 31 * 20;
            Assert.Equal((2, 31, 130, 20, 80, 22), (saved[last], W(saved, last + 2), W(saved, last + 4), W(saved, last + 6), W(saved, last + 8), W(saved, last + 10)));
            int Text(int at) => System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(saved.AsSpan(at));
            string Str(int at) => System.Text.Encoding.UTF8.GetString(saved, at, Array.IndexOf(saved, (byte)0, at) - at);
            Assert.Equal("Button31", Str(Text(last + 16)));
            Assert.Equal("Shown", Str(Text(16 + 30 * 20 + 16)));
            var ids = File.ReadAllLines(Path.Combine(dir, "calc_form.i"));    // the ids, for assembler, beside it
            Assert.Contains("ID_KEY7         equ     13", ids);
            Assert.Contains("ID_SHOWN        equ     30", ids);
            Assert.Contains("ID_BUTTON31     equ     31", ids);
            Assert.Equal(File.ReadAllText(Path.Combine(Root(), "HD", "system", "apps", "calculator_form.i")).Replace("calculator.form", "calc.form"),
                string.Join("\n", ids.Where(l => !l.Contains("BUTTON31"))) + "\n");    // as tools/form.py writes it
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            int Count() => W(File.ReadAllBytes(Path.Combine(dir, "calc.form")), 10);
            Keys(0xE3, 0x1D);                                   // Cmd+Z: the button undone
            Keys(0xE2, 0x16);
            Assert.Equal(31, Count());
            Keys(0xE3, 0xE1, 0x1D);                             // Shift+Cmd+Z: done again
            Keys(0xE2, 0x16);
            Assert.Equal(32, Count());
            Keys(0xE3, 0x1D);                                   // and undone twice: the second too far, a beep
            Keys(0xE3, 0x1D);
            Keys(0xE2, 0x16);
            Assert.Equal(31, Count());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_player_plays_the_song_chosen_while_another_plays()
    {
        // (stopping the one that played lost the number of the one chosen: the first was played)
        var a = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "asm", "music", "neon_drive.n68s"));
        var b = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "asm", "music", "acid_sunrise.n68s"));
        var dir = DriveWith("a.n68s", a);
        File.WriteAllBytes(Path.Combine(dir, "b.n68s"), b);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            bool Loaded(byte[] song)                            // the song in the player's room
            {
                var ram = m.Bus.Ram;
                var key = song.AsSpan(64, 48).ToArray();
                for (var i = 0x1000000; i < ram.Length - 48; i += 2)
                    if (ram.AsSpan(i, 48).SequenceEqual(key)) return true;
                return false;
            }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(40); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            m.Input.MouseMove(221 + 84, 90); Frames(2);         // b double-clicked: it plays
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            Frames(30);
            Assert.True(Loaded(b));
            Click(96 + 50, 41 + 98 + 7);                        // the player above the Dock (its top at the menu bar): a, the first row
            Assert.True(Loaded(a));
            Click(96 + 134, 41 + 77);                           // >>: b
            Assert.True(Loaded(b));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Basic_program_with_APP_is_an_app_its_window_its_form_its_PROCs_called_by_its_controls()
    {
        var folder = Path.Combine(Root(), "HD", "examples", "apps", "counter");
        var dir = DriveWith("counter.bas", File.ReadAllBytes(Path.Combine(folder, "counter.bas")));
        File.Copy(Path.Combine(folder, "counter.form"), Path.Combine(dir, "counter.form"));
        try
        {
            using var m = Boot(dir);
            m.Host.Builder = (src, prg) => Nova68.Basic.ProgramBuilder.Build(src, prg, [Path.Combine(Root(), "sdk")]);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(40); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4); }
            bool Shows(string text)                             // a control's text, in the app's room
            {
                var ram = m.Bus.Ram;
                var key = System.Text.Encoding.ASCII.GetBytes(text + " ");
                for (var i = 0x1000000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            m.Input.MouseMove(221, 90); Frames(2);              // counter.bas double-clicked: built, opened
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            Frames(30);
            Assert.True(File.Exists(Path.Combine(dir, "counter.app")));
            // its window in the middle: 240 × 146 contents from 200, 126
            Click(200 + 84, 126 + 45);                          // + twice
            Click(200 + 84, 126 + 45);
            Assert.True(Shows("Count: 2"));
            Click(200 + 22, 126 + 74);                          // Steps of 10 ticked, then +
            Click(200 + 84, 126 + 45);
            Assert.True(Shows("Count: 12"));
            Click(200 + 16 + 5 + 99, 126 + 116);                // the slider at a half … and a little more
            Assert.True(Shows("Speed: 50%"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_band_dragged_round_icons_chooses_them_and_Move_to_Trash_takes_all_those_chosen()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        File.WriteAllText(Path.Combine(dir, "b.txt"), "b");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            // the drive's window: system/, a.txt, b.txt in a row; pressed under a.txt, dragged up past b.txt
            m.Input.MouseMove(190, 150); Frames(2);
            m.Input.MouseButton(0, true); Frames(2);
            m.Input.MouseMove(260, 110); Frames(2);
            m.Input.MouseMove(330, 80); Frames(2);
            m.Input.MouseButton(0, false); Frames(4);
            Keys(0xE3, 0x1B);                                   // Cmd+X: both cut, faded
            Keys(0xE3, 0x2A);                                   // Cmd+Backspace: both to the Trash
            Assert.True(File.Exists(Path.Combine(dir, ".trash", "a.txt")));
            Assert.True(File.Exists(Path.Combine(dir, ".trash", "b.txt")));
            Assert.True(Directory.Exists(Path.Combine(dir, "system")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Basic_apps_field_is_typed_into_and_its_other_keys_come_to_PROC_Key()
    {
        var folder = Path.Combine(Root(), "HD", "examples", "apps", "greeter");
        var dir = DriveWith("greeter.bas", File.ReadAllBytes(Path.Combine(folder, "greeter.bas")));
        File.Copy(Path.Combine(folder, "greeter.form"), Path.Combine(dir, "greeter.form"));
        try
        {
            using var m = Boot(dir);
            m.Host.Builder = (src, prg) => Nova68.Basic.ProgramBuilder.Build(src, prg, [Path.Combine(Root(), "sdk")]);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(40); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4); }
            bool Shows(string text)
            {
                var ram = m.Bus.Ram;
                var key = System.Text.Encoding.ASCII.GetBytes(text + " ");
                for (var i = 0x1000000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            m.Input.MouseMove(221, 90); Frames(2);              // greeter.bas double-clicked: built, opened
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            Frames(30);
            // its window in the middle: 260 × 120 contents from 190, 139; its field pressed, typed into
            Click(190 + 80, 139 + 41);
            m.Input.Text("Adam"); Frames(4);
            Assert.True(Shows("4 letters"));
            Key(0x2A);                                          // Backspace
            Assert.True(Shows("Ada"));
            Assert.True(Shows("3 letters"));
            Key(0x28);                                          // Return: PROC Name_Enter
            Assert.True(Shows("Hello, Ada!"));
            Key(0x29);                                          // Esc: PROC Key, END: closed
            Assert.Equal(0xFFFFFFu, Pixel(m, 190 + 240, 139 + 110));   // the drive's window there again
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_app_as_the_start_up_program_opens_in_NovaOS_which_tells_where_it_is()
    {
        // as the editor runs an app: its folder the drive, NovaOS from a system folder beside it
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-app-{Guid.NewGuid():N}");
        var system = Path.Combine(Path.GetTempPath(), $"nova68-sys-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        Directory.CreateDirectory(Path.Combine(system, "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator.app"), Path.Combine(dir, "calc.app"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(system, "novaos.n68"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SystemFolder = system;
            m.Host.BootPath = "calc.app";
            (string Path, uint Address)? loaded = null;
            m.Host.AppLoaded += (path, address) => loaded = (path, address);
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            Assert.Equal("system/novaos.n68", System.Text.Encoding.ASCII.GetString(m.Bus.Ram, 0xC80, 64).Split('\0')[0]);
            Assert.NotNull(loaded);
            Assert.Equal("/calc.app", loaded.Value.Path);
            Assert.Equal("NAPP"u8.ToArray(), m.Bus.Ram.AsSpan((int)loaded.Value.Address, 4).ToArray());
            Assert.Contains(Enumerable.Range(215 + 156, 42), x => Pixel(m, x, 42 + 234 + 13) == 0x3478F6);    // its = key, on the accent
            Assert.True(File.Exists(Path.Combine(system, "novaos.cfg")));                     // NovaOS's own, in that folder
            // with a debugger: the machine stops as it is loaded, before it runs (the editor moves its lines there)
            loaded = null;
            m.Host.StopOnAppLoad = true;
            m.Reset();
            var stopped = false;
            for (var i = 0; i < 120 && !stopped; i++) stopped = m.Run();
            Assert.True(stopped);
            Assert.NotNull(loaded);
        }
        finally
        {
            Directory.Delete(dir, true);
            Directory.Delete(system, true);
        }
    }

    [Fact]
    public void The_player_shows_what_the_songs_file_says_about_itself()
    {
        var dir = DriveWith("a.mod", Modules.Mod());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            OpenSecond(m);                                      // a.mod: the player opens and plays it
            Frames(20);
            m.Input.MouseMove(140 + 316, 41 + 75); Frames(40);  // its Info
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4);
            var ram = m.Bus.Ram;
            var key = "Title: test mod"u8.ToArray();
            Assert.Contains(Enumerable.Range(0x1000000, ram.Length - 0x1000000 - key.Length), i => ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_arrow_held_moves_again_and_again_as_NovaOS_repeats_it_and_stops_when_let_go()
    {
        var dir = DriveWith("a00.txt", "a"u8.ToArray());
        for (var i = 1; i < 30; i++) File.WriteAllText(Path.Combine(dir, $"a{i:00}.txt"), "x");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            int Chosen()
            {
                var front = m.Bus.Read8(At("zorder") + m.Bus.Read16(At("zcount")) - 1u);
                return (short)m.Bus.Read16(At("wins") + front * (uint)sym["W_SIZE"] + (uint)sym["W_SEL"]);
            }
            m.Input.KeyDown(0x4F); Frames(3); m.Input.KeyUp(0x4F); Frames(3);    // Right, tapped: the first, once
            Assert.Equal(0, Chosen());
            m.Input.KeyDown(0x4F); Frames(3); m.Input.KeyUp(0x4F); Frames(3);
            Assert.Equal(1, Chosen());
            m.Input.KeyDown(0x4F); Frames(20);                   // held: not yet again (0.4 s) …
            Assert.Equal(2, Chosen());
            Frames(20);                                         // … then again and again
            var held = Chosen();
            Assert.InRange(held, 8, 14);
            m.Input.KeyUp(0x4F); Frames(20);                    // let go: no more
            Assert.Equal(held, Chosen());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Letters_typed_in_a_folder_choose_the_first_entry_whose_name_starts_with_them()
    {
        var dir = DriveWith("apple.txt", "a"u8.ToArray());
        foreach (var name in new[] { "Banana.txt", "blue.txt", "cherry.txt" }) File.WriteAllText(Path.Combine(dir, name), "x");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            int Chosen()
            {
                var front = m.Bus.Read8(At("zorder") + m.Bus.Read16(At("zcount")) - 1u);
                return (short)m.Bus.Read16(At("wins") + front * (uint)sym["W_SIZE"] + (uint)sym["W_SEL"]);
            }
            // the drive's window: system/, apple.txt, Banana.txt, blue.txt, cherry.txt
            m.Input.Text("b"); Frames(3);
            Assert.Equal(2, Chosen());                          // Banana (capitals as small letters)
            m.Input.Text("l"); Frames(3);
            Assert.Equal(3, Chosen());                          // "bl": blue
            Frames(70);
            m.Input.Text("c"); Frames(3);                       // a second later: from the start
            Assert.Equal(4, Chosen());
            m.Input.Text("z"); Frames(3);                       // none starts so: as it was
            Assert.Equal(4, Chosen());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Apps_menu_lists_system_apps_and_opens_one_or_brings_it_to_the_front()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            var loaded = new List<string>();
            m.Host.AppLoaded += (path, _) => loaded.Add(path);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(40); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            // Apps: Development (Designer, Editor) and Music (Player), submenus by their kinds (APPF_KIND),
            // an item 17 high from 3 under the bar; a submenu opens beside its item as the pointer is on it
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            void Player()
            {
                Click(250, 8);
                m.Input.MouseMove(270, 18 + 3 + 17 + 8); Frames(20);       // Music: its submenu
                Assert.Equal(1, (short)m.Bus.Read16(At("sub_open")));
                int left = (short)m.Bus.Read16(At("sub_left")), top = (short)m.Bus.Read16(At("sub_top"));
                Click(left + 30, top + 3 + 8);                              // Player
            }
            Player();
            Assert.Equal(["/system/apps/player.app"], loaded);
            Player();                                                       // again: brought to the front, not opened again
            Assert.Single(loaded);
            Assert.Equal(-1, (short)m.Bus.Read16(At("sub_open")));        // (shut with its menu)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Apps_menu_has_room_for_every_app_and_program_of_the_drive_the_games_in_Games()
    {
        var hd = Path.Combine(Root(), "HD");
        var listed = new List<(string Name, string Path, string Kind)>();   // what examples/demos.txt lists, under its headings
        var heading = "Demos";
        foreach (var line in File.ReadAllLines(Path.Combine(hd, "examples", "demos.txt")).Where(l => l.Length > 0 && l[0] != '#'))
            if (line[0] == '[') heading = line.Trim('[', ']');
            else listed.Add((line.Split('=')[0], line.Split('=')[1], heading));
        Assert.All(listed, l => Assert.True(File.Exists(hd + l.Path), l.Path));
        Assert.Equal(["Games", "Assembler Programs", "Demos"], listed.Select(l => l.Kind).Distinct());

        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            foreach (var app in Directory.GetFiles(Path.Combine(hd, "system", "apps"), "*.app"))
                File.Copy(app, Path.Combine(dir, "system", "apps", Path.GetFileName(app)), true);
            Directory.CreateDirectory(Path.Combine(dir, "examples", "basic"));
            foreach (var bas in Directory.GetFiles(Path.Combine(hd, "examples", "basic"), "*.bas"))
                File.WriteAllText(Path.Combine(dir, "examples", "basic", Path.GetFileName(bas)), "");
            foreach (var app in Directory.GetDirectories(Path.Combine(hd, "examples", "apps")).Select(d => Path.GetFileName(d)!))
            {
                if (!File.Exists(Path.Combine(hd, "examples", "apps", app, app + ".app"))) continue;
                Directory.CreateDirectory(Path.Combine(dir, "examples", "apps", app));
                File.WriteAllText(Path.Combine(dir, "examples", "apps", app, app + ".app"), "");
            }
            File.Copy(Path.Combine(hd, "examples", "demos.txt"), Path.Combine(dir, "examples", "demos.txt"));
            var all = Directory.GetFiles(Path.Combine(dir, "system", "apps"), "*.app").Length
                + Directory.GetFiles(Path.Combine(dir, "examples", "basic")).Length
                + Directory.GetDirectories(Path.Combine(dir, "examples", "apps")).Length + listed.Count;

            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            m.Input.MouseMove(250, 8); Frames(30); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(20);
            var sym = NovaSymbols.Value;
            string Name(int i)
            {
                var at = 0x100000 + (uint)sym["apps_names"] + (uint)i * 32;
                var text = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0;) text.Add(c);
                return System.Text.Encoding.UTF8.GetString(text.ToArray());
            }
            Assert.True(all < (int)sym["APPS_MAX"], $"{all} apps and programs, room for {sym["APPS_MAX"]}");
            var kinds = new Dictionary<string, int> { ["Games"] = 5, ["Assembler Programs"] = (int)sym["KIND_ASM"], ["Demos"] = (int)sym["KIND_DEMOS"] };
            var menu = Enumerable.Range(0, all).Select(i => (Name: Name(i), Kind: (int)m.Bus.Read8(0x100000 + (uint)sym["apps_kinds"] + (uint)i))).ToList();
            Assert.All(menu, e => Assert.NotEqual("", e.Name));
            Assert.Equal("", Name(all));                                    // (and no more)
            Assert.Equal(listed.Select(l => (l.Name, kinds[l.Kind])), menu.TakeLast(listed.Count));
            Assert.Contains(("Eclipse", 5), menu);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Dock_icon_dragged_over_another_of_its_kind_changes_places_with_it()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        File.WriteAllText(Path.Combine(dir, "b.txt"), "b");
        var cfg = new List<byte>("NOS8"u8.ToArray());           // the Dock: the drive, a.txt, b.txt; no windows (an older
                                                                // novaos.cfg, read as it was; written again as NOSA)
        void Word(int v) { cfg.Add((byte)(v >> 8)); cfg.Add((byte)v); }
        foreach (var v in new[] { 0, 0, 0, 1, 0, 0, 0, 0 }) Word(v);
        cfg.AddRange(new byte[128]);
        Word(2);
        foreach (var name in new[] { "a.txt", "b.txt" })
        {
            var path = new byte[128];
            System.Text.Encoding.ASCII.GetBytes(name).CopyTo(path, 0);
            cfg.AddRange(path);
        }
        Word(0);
        File.WriteAllBytes(Path.Combine(dir, "system", "novaos.cfg"), [.. cfg]);
        try
        {
            using var m = Boot(dir);
            var loaded = new List<string>();
            m.Host.AppLoaded += (path, _) => loaded.Add(path);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            List<string> Favourites()
            {
                var b = File.ReadAllBytes(Path.Combine(dir, "system", "novaos.cfg"));
                var at = 4 + 8 * 2 + LookName + MixerCfg + 128;
                return Enumerable.Range(0, b[at] << 8 | b[at + 1]).Select(i => System.Text.Encoding.ASCII.GetString(b, at + 2 + i * 128, 128).Split('\0')[0]).ToList();
            }
            // the Dock, centred: four icons 40 apart from 233 (a.txt at 273, b.txt at 313), its top at 315
            m.Input.MouseMove(293, 335); Frames(40);
            m.Input.MouseButton(0, true); Frames(2);
            m.Input.MouseMove(313, 335); Frames(2);
            m.Input.MouseMove(333, 335); Frames(2);             // over b.txt: a.txt there
            m.Input.MouseButton(0, false); Frames(20);
            Assert.Equal(["b.txt", "a.txt"], Favourites());
            Assert.Empty(loaded);                               // (not opened as it was let go)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_editor_without_a_file_is_typed_in_and_saved_under_a_name_it_asks_for()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(40); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            void Keys(int mod, int key)
            {
                if (mod != 0) m.Input.KeyDown(mod);
                m.Input.KeyDown(key); Frames(2); m.Input.KeyUp(key);
                if (mod != 0) m.Input.KeyUp(mod);
                Frames(4);
            }
            const int Alt = 0xE2, Shift = 0xE1, Return = 0x28, S = 0x16;
            AppsMenu(m, 0, 1);                                  // Apps → Development → Editor: no file
            m.Input.Text("hello"); Frames(4);
            Keys(Alt, S);                                       // its name asked: untitled.txt, typed over
            m.Input.Text("b.txt"); Frames(4);                       // (7 letters a burst at most)
            Keys(0, Return);
            Assert.Equal("hello", File.ReadAllText(Path.Combine(dir, "b.txt")));
            m.Input.Text("!"); Frames(4);                       // then Alt+S saves it there
            Keys(Alt, S);
            Assert.Equal("hello!", File.ReadAllText(Path.Combine(dir, "b.txt")));
            m.Input.KeyDown(Shift); Keys(Alt, S); m.Input.KeyUp(Shift);   // Save As onto a.txt: Return again replaces it
            m.Input.Text("a.txt"); Frames(4);
            Keys(0, Return);
            Assert.Equal("a", File.ReadAllText(Path.Combine(dir, "a.txt")));
            Keys(0, Return);
            Assert.Equal("hello!", File.ReadAllText(Path.Combine(dir, "a.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_editor_opens_a_text_and_the_designer_saves_a_form_in_the_file_sheet()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        Directory.CreateDirectory(Path.Combine(dir, "Notes"));
        File.WriteAllText(Path.Combine(dir, "Notes", "plan.txt"), "the plan, word for word");
        File.Copy(Path.Combine(Root(), "HD", "system", "icons.bin"), Path.Combine(dir, "system", "icons.bin"));
        try
        {
            using var m = Boot(dir, "system/apps/editor.app");
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(6);
            }
            bool Shows(string text)
            {
                var key = System.Text.Encoding.UTF8.GetBytes(text);
                var ram = m.Bus.Ram;
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            const int Cmd = 0xE3, Alt = 0xE2, Return = 0x28, Down = 0x51, O = 0x12, S = 0x16;
            Assert.False(Shows("the plan, word for word"));
            Keys(Cmd, O);                                       // the sheet: the drive's top; Notes, the first,
            Keys(Down);                                         // chosen and opened; in it plan.txt: opened
            Keys(Return);                                       // in a window of its own
            Keys(Down);
            Keys(Return);
            Frames(30);
            Assert.True(Shows("the plan, word for word"));
            AppsMenu(m, 0, 0);                                  // Apps → Development → Designer: no file, Alt+S
            Frames(22);
            Keys(Alt, S);
            m.Input.Text("panel"); Frames(12);                  // its name typed over untitled.form, .form added
            Keys(Return);
            Assert.True(File.Exists(Path.Combine(dir, "panel.form")));
            Assert.True(File.Exists(Path.Combine(dir, "panel_form.i")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("editor")]
    [InlineData("designer")]
    [InlineData("write")]
    [InlineData("calc")]
    [InlineData("cards")]
    [InlineData("folio")]
    [InlineData("show")]
    [InlineData("base")]
    public void The_apps_with_the_file_sheet_are_byte_for_byte_what_rmac_builds(string app)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, app + ".s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, app + ".app")), r.Output);
    }

    [Fact]
    public void Text_without_a_file_is_saved_in_a_new_one_when_NovaOS_makes_way_for_a_program()
    {
        var dir = DriveWith("untitled.txt", "old"u8.ToArray());     // (taken: the next name)
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(40); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            AppsMenu(m, 0, 1);                                  // Apps → Development → Editor: no file
            m.Input.Text("hi"); Frames(4);
            Click(30, 8); Click(70, 18 + 3 + 4 * 17 + 7 + 17 + 7 + 8);   // NovaOS → Program List: the apps told first
            Assert.Equal("old", File.ReadAllText(Path.Combine(dir, "untitled.txt")));
            Assert.Equal("hi", File.ReadAllText(Path.Combine(dir, "untitled 2.txt")));
            var cfg = File.ReadAllBytes(Path.Combine(dir, "system", "novaos.cfg"));    // the window kept with its file
            Assert.True(cfg.AsSpan().IndexOf("/untitled 2.txt"u8) >= 0);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_click_on_the_menu_bar_right_of_the_last_menu_opens_none()
    {
        var dir = DriveWith("x", []);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(4);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
            }
            bool Open() => Enumerable.Range(150, 200).Any(x => Pixel(m, x, 2) == 0x3478F6);   // a menu's name lit
            Click(280, 8);                                      // right of Apps, the last
            Assert.False(Open());
            Click(560, 8);
            Assert.False(Open());
            Click(250, 8);                                      // Apps itself
            Assert.True(Open());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Save_Desktop_keeps_the_windows_for_a_hard_reset_while_a_reset_keeps_them_as_they_were()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(3);
            }
            bool Open() => Pixel(m, 300, 200) == 0xFFFFFF;            // the drive's window, its white inside
            Assert.True(Open());
            Assert.Equal(0u, m.Bus.Read32(0xFF00_0030));               // SYS_RESET: switched on
            Click(30, 8); Click(70, 79);                                // NovaOS → Save Desktop
            Assert.True(File.Exists(Path.Combine(dir, "system", "desktop.inf")));
            m.Input.KeyDown(0xE3); Frames(1);                           // Cmd+W: the window closed
            m.Input.KeyDown(0x1A); Frames(2);
            m.Input.KeyUp(0x1A); m.Input.KeyUp(0xE3); Frames(4);
            Assert.False(Open());
            m.Reset(soft: true);                                        // F12: as it was, no window
            Frames(60);
            Assert.Equal(1u, m.Bus.Read32(0xFF00_0030));
            Assert.False(Open());
            m.HardReset();                                              // Shift+F12: the desktop saved
            Frames(60);
            Assert.Equal(0u, m.Bus.Read32(0xFF00_0030));
            Assert.True(Open());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void NovaOS_plays_a_song_in_its_player()
    {
        var dir = DriveWith("song.n68s", File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "asm", "music", "neon_drive.n68s")));
        try
        {
            using var m = Boot(dir);
            OpenSecond(m);
            double sum = 0;
            for (var i = 0; i < 240; i++)
            {
                m.RunFrame();
                foreach (var v in m.Audio.FrameSamples) sum += v * v;
            }
            Assert.True(sum > 1, $"the song is heard ({sum:0.0})");
        }
        finally { Directory.Delete(dir, true); }
    }

    // A PNG of RGBA pixels: its rows filtered in turn by none, sub, up, average and Paeth
    private static byte[] Png(uint[] argb, int w, int h)
    {
        var raw = new byte[h * (1 + w * 4)];
        byte At(int x, int y, int c) => x < 0 || y < 0 ? (byte)0 : (byte)(argb[y * w + x] >> (c == 3 ? 24 : 16 - c * 8));
        for (var y = 0; y < h; y++)
        {
            var filter = y % 5;
            var row = y * (1 + w * 4);
            raw[row] = (byte)filter;
            for (var x = 0; x < w; x++)
                for (var c = 0; c < 4; c++)
                {
                    int v = At(x, y, c), a = At(x - 1, y, c), b = At(x, y - 1, c), d = At(x - 1, y - 1, c);
                    int p = a + b - d, pa = Math.Abs(p - a), pb = Math.Abs(p - b), pc = Math.Abs(p - d);
                    var predicted = filter switch
                    {
                        1 => a, 2 => b, 3 => (a + b) / 2,
                        4 => pa <= pb && pa <= pc ? a : pb <= pc ? b : d,
                        _ => 0,
                    };
                    raw[row + 1 + x * 4 + c] = (byte)(v - predicted);
                }
        }
        return PngFile(w, h, 8, 6, raw, [], idat: 61);     // (its data in IDAT chunks of 61 bytes)
    }

    // A PNG of 4 bits a pixel from a palette (colour 0 see-through), unfiltered
    private static byte[] PalettePng(byte[] index, uint[] palette, int w, int h)
    {
        var row = (w + 1) / 2;
        var raw = new byte[h * (1 + row)];
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
                raw[y * (1 + row) + 1 + x / 2] |= (byte)(index[y * w + x] << (x % 2 == 0 ? 4 : 0));
        var plte = palette.SelectMany(c => new[] { (byte)(c >> 16), (byte)(c >> 8), (byte)c }).ToArray();
        var trns = palette.Select(c => (byte)(c >> 24)).ToArray();
        return PngFile(w, h, 4, 3, raw, [("PLTE", plte), ("tRNS", trns)]);
    }

    private static byte[] PngFile(int w, int h, byte depth, byte type, byte[] raw, (string Type, byte[] Data)[] chunks, int idat = int.MaxValue)
    {
        var packed = new MemoryStream();
        using (var z = new System.IO.Compression.ZLibStream(packed, System.IO.Compression.CompressionLevel.Optimal, true))
            z.Write(raw);
        var png = new MemoryStream();
        png.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        void Chunk(string type, byte[] data)
        {
            var body = System.Text.Encoding.ASCII.GetBytes(type).Concat(data).ToArray();
            png.Write(BigEndian((uint)data.Length));
            png.Write(body);
            png.Write(BigEndian(Crc(body)));
        }
        var header = BigEndian((uint)w).Concat(BigEndian((uint)h)).Concat(new byte[] { depth, type, 0, 0, 0 }).ToArray();
        Chunk("IHDR", header);
        foreach (var (type2, data) in chunks) Chunk(type2, data);
        var zlib = packed.ToArray();
        for (var at = 0; at < zlib.Length; at += idat) Chunk("IDAT", zlib[at..Math.Min(zlib.Length, at + idat)]);
        Chunk("IEND", []);
        return png.ToArray();
    }

    private static byte[] BigEndian(uint v) => [(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v];

    private static uint Crc(byte[] data)
    {
        var crc = 0xFFFF_FFFFu;
        foreach (var b in data)
        {
            crc ^= b;
            for (var k = 0; k < 8; k++) crc = (crc & 1) != 0 ? 0xEDB8_8320 ^ (crc >> 1) : crc >> 1;
        }
        return ~crc;
    }

    private static void Build(string source, string text)
    {
        File.WriteAllText(source, text);
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleFile(source, options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        File.WriteAllBytes(Path.ChangeExtension(source, ".n68"), r.Output);
    }

    [Fact]
    public void The_terminal_lists_copies_moves_and_removes_files_as_a_shell_does()
    {
        var dir = DriveWith("a.txt", "hello\nworld\n"u8.ToArray());
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "terminal.app"), Path.Combine(dir, "system", "apps", "terminal.app"));
        File.SetLastWriteTime(Path.Combine(dir, "a.txt"), new DateTime(2024, 2, 29, 13, 5, 0));
        try
        {
            using var m = Boot(dir, "system/apps/terminal.app");
            var loaded = new List<string>();
            m.Host.AppLoaded += (path, _) => loaded.Add(path);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            void Type(string text)      // (each letter drawn takes about a frame)
            {
                for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); }
            }
            void Run(string line) { Type(line); Key(0x28); Frames(10); }
            bool Shows(string text)     // in what it shows: the colours' codes are bytes 1–8
            {
                var ram = m.Bus.Ram;
                var key = System.Text.Encoding.UTF8.GetBytes(text);
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            string P(string name) => Path.Combine(dir, name);

            Run("mkdir -p x/y");
            Assert.True(Directory.Exists(P("x/y")));
            Run("cp a.txt x/y");
            Assert.Equal("hello\nworld\n", File.ReadAllText(P("x/y/a.txt")));
            Run("mv a.txt b.txt");
            Assert.False(File.Exists(P("a.txt")));
            Assert.True(File.Exists(P("b.txt")));
            Run("echo hi there > c.txt");
            Run("echo more >> c.txt");
            Assert.Equal("hi there\nmore\n", File.ReadAllText(P("c.txt")));
            Run("grep -n wor b.txt");                           // its number green, what is found red
            Assert.True(Shows("\u00032\u0001:\u0005wor\u0001ld"));
            Run("ls -l");                                       // the date as the file has it
            Assert.True(Shows("\u00072024-02-29 13:05\u0001"));
            Run("cd x");
            Run("ls");                                          // a folder's name blue, and the prompt in it
            Assert.True(Shows("\u0004y/\u0001"));
            Assert.True(Shows(":\u0004/x\u0001$ "));
            Run("cd ..");
            Run("touch long\\ name.txt");
            Assert.True(File.Exists(P("long name.txt")));
            Type("cat lo");
            m.Input.Char(9);                                    // Tab: the name completed, its space kept
            Frames(6);
            Key(0x28);
            Assert.True(Shows("cat long\\ name.txt "));
            Run("rm *.txt");                                    // * matches them all
            Assert.Empty(Directory.GetFiles(dir));
            Run("rm x");
            Assert.True(Shows("rm: x: Is a folder (rm -r removes it)"));
            Run("rm -r x /system");                             // NovaOS's own folder is kept
            Assert.False(Directory.Exists(P("x")));
            Assert.True(Shows("rm: /system: Not to be removed"));
            Assert.True(File.Exists(P("system/novaos.n68")));
            Run("ls nothing");
            Assert.True(Shows("ls: nothing: No such file or folder"));
            Run("frobnicate");
            Assert.True(Shows("frobnicate: Not a command"));
            Run("say hello there");                             // read aloud on voice 30: some 22050 samples a second of it
            Assert.InRange((int)m.Bus.Read32(0xFF030000u + 30 * 256 + 0x70), 8000, 60000);   // (AUD_SMP_LENGTH)
            Run("history");
            Assert.True(Shows("    1  mkdir -p x/y"));
            Run("edit notes.txt");                              // made, and opened in the editor
            Assert.True(File.Exists(P("notes.txt")));
            Assert.Contains("/system/apps/editor.app", loaded);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_terminal_is_there_as_it_was_when_a_program_it_ran_ends()
    {
        // the terminal not the drive's window (the first): NovaOS lost such app windows as it started again
        var dir = DriveWith("b.txt", "b"u8.ToArray());
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "terminal.app"), Path.Combine(dir, "system", "apps", "terminal.app"));
        Directory.CreateDirectory(Path.Combine(dir, "sub"));
        Build(Path.Combine(dir, "quit.s"), "        include \"nova68.i\"\n        text\n        moveq   #0,d1\n        rom     ROM_EXIT\n");
        File.Delete(Path.Combine(dir, "quit.s"));
        try
        {
            using var m = Boot(dir, "system/apps/terminal.app");
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Run(string line)
            {
                for (var i = 0; i < line.Length; i += 7) { m.Input.Text(line.Substring(i, Math.Min(7, line.Length - i))); Frames(12); }
                m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(10);
            }
            Run("cd sub");
            Run("echo marker42");
            Run("../quit.n68");                                 // NovaOS makes way for it, and comes back
            Frames(200);
            Assert.Contains("marker42", File.ReadAllText(Path.Combine(dir, "system", ".terminal")));
            Run("echo back > r.txt");                           // in front again, in the folder it was in
            Assert.Equal("back\n", File.ReadAllText(Path.Combine(dir, "sub", "r.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Paint_draws_fills_undoes_saves_exports_and_opens_a_picture()
    {
        var dir = DriveWith("b.txt", "b"u8.ToArray());
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        // a picture made elsewhere, 4 × 2: its own palette, 1 a red not quite NovaOS's, 0 see-through
        var foreign = new byte[32 + 8 + 8];
        "N68I"u8.CopyTo(foreign);
        foreach (var (at, v) in new[] { (4, 1), (6, 1), (8, 4), (10, 2), (12, 1), (18, 2) })
            System.Buffers.Binary.BinaryPrimitives.WriteUInt16BigEndian(foreign.AsSpan(at), (ushort)v);
        foreach (var (at, v) in new[] { (20, 40u), (24, 8u), (28, 8u), (32, 0u), (36, 0xFFFA0A0Au) })
            System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(foreign.AsSpan(at), v);
        new byte[] { 1, 0, 1, 0, 0, 1, 0, 1 }.CopyTo(foreign, 40);
        File.WriteAllBytes(Path.Combine(dir, "foreign.n68i"), foreign);
        try
        {
            using var m = Boot(dir, "system/apps/paint.app");
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            const int ox = 91, oy = 93;                         // its contents (520 × 219 here)
            const int px = 126;                                 // the picture's left: 320 wide, in the middle
            void ClickAt(int x, int y) { m.Input.MouseMove(x, y); Frames(30); m.Input.MouseButton(0, true); Frames(3); m.Input.MouseButton(0, false); Frames(6); }
            void Click(int x, int y) => ClickAt(ox + x, oy + y);
            void Drag(int x0, int y0, int x1, int y1)
            {
                m.Input.MouseMove(ox + x0, oy + y0); Frames(30); m.Input.MouseButton(0, true); Frames(3);
                for (var k = 1; k <= 6; k++) { m.Input.MouseMove(ox + x0 + (x1 - x0) * k / 6, oy + y0 + (y1 - y0) * k / 6); Frames(2); }
                Frames(3); m.Input.MouseButton(0, false); Frames(6);
            }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(6);
            }
            void Type(string text)
            {
                for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); }
            }
            const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Backspace = 0x2A, S = 0x16, Z = 0x1D, O = 0x12;
            byte[] Saved(string name) { Keys(Cmd, S); return File.ReadAllBytes(Path.Combine(dir, name)); }
            static byte At(byte[] n68i, int x, int y) => n68i[1056 + y * 320 + x];

            Click(88 + 25 * 7 + 3, 158 + 3);                    // the cube's red (5, 0, 0): colour 226
            Type("R");                                          // a filled rectangle
            Drag(px + 10, 10, px + 29, 19);
            Keys(Cmd, S); Keys(Return);                         // no file yet: its name asked, untitled.n68i
            var pic = File.ReadAllBytes(Path.Combine(dir, "untitled.n68i"));
            Assert.Equal("N68I"u8.ToArray(), pic[..4]);
            Assert.Equal((226, 226, 255, 255), (At(pic, 10, 10), At(pic, 29, 19), At(pic, 30, 15), At(pic, 5, 5)));
            Assert.Equal(0xFFFF0000u, System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(pic.AsSpan(32 + 226 * 4)));

            Click(88 + 3, 158 + 3);                             // black: a rectangle round, filled inside,
            Type("r");                                          // and an oval round
            Drag(px + 40, 40, px + 60, 60);
            Type("f");
            Click(px + 50, 50);
            Type("o");
            Drag(px + 100, 40, px + 140, 80);
            Keys(Cmd, Z);                                       // the oval undone
            pic = Saved("untitled.n68i");
            Assert.Equal((76, 76, 76, 255, 255), (At(pic, 50, 50), At(pic, 40, 50), At(pic, 60, 60), At(pic, 70, 70), At(pic, 100, 60)));
            Keys(Cmd, Shift, Z);                                // and done again: round, not filled
            pic = Saved("untitled.n68i");
            Assert.Equal((76, 76, 255), (At(pic, 100, 60), At(pic, 140, 60), At(pic, 120, 60)));
            Assert.Equal((76, 76), (At(pic, 120, 40), At(pic, 120, 80)));

            ClickAt(295, 8);                                    // Picture → Export PNG: untitled.png
            ClickAt(300, 21 + 3 * 17 + 8);
            Keys(Return);
            var png = File.ReadAllBytes(Path.Combine(dir, "untitled.png"));
            Assert.Equal(new byte[] { 0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10 }, png[..8]);
            var chunks = new Dictionary<string, byte[]>();
            var idat = new MemoryStream();
            for (var at = 8; at < png.Length;)
            {
                var len = (int)System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(png.AsSpan(at));
                var kind = System.Text.Encoding.ASCII.GetString(png, at + 4, 4);
                Assert.Equal(Crc(png[(at + 4)..(at + 8 + len)]), System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(png.AsSpan(at + 8 + len)));
                chunks[kind] = png[(at + 8)..(at + 8 + len)];
                if (kind == "IDAT") idat.Write(chunks[kind]);
                at += 12 + len;
            }
            Assert.Equal(new byte[] { 0, 0, 1, 64, 0, 0, 0, 180, 8, 3, 0, 0, 0 }, chunks["IHDR"]);
            Assert.Equal(new byte[] { 255, 0, 0 }, chunks["PLTE"][(226 * 3)..(226 * 3 + 3)]);
            Assert.Equal(new byte[] { 0 }, chunks["tRNS"]);
            Assert.True(chunks.ContainsKey("IEND"));
            idat.Position = 0;
            var raw = new MemoryStream();
            using (var z = new System.IO.Compression.ZLibStream(idat, System.IO.Compression.CompressionMode.Decompress)) z.CopyTo(raw);
            var rows = raw.ToArray();
            Assert.Equal(180 * 321, rows.Length);
            Assert.Equal((0, 226, 76, 255), (rows[15 * 321], rows[15 * 321 + 1 + 15], rows[50 * 321 + 1 + 50], rows[5 * 321 + 1 + 5]));

            Keys(Cmd, O);                                       // a picture made elsewhere opened: the sheet,
            Type("foreign");                                    // its name begun, chosen
            Keys(Return);
            var opened = Saved("foreign.n68i");                 // saved again: its own colours kept, its red as it was
            Assert.Equal((4, 2), (opened[9], opened[11]));
            Assert.Equal(2, opened[18] << 8 | opened[19]);
            Assert.Equal(0xFFFA0A0Au, System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(opened.AsSpan(36)));
            Assert.Equal("CRNG", System.Text.Encoding.ASCII.GetString(opened, 40, 4));
            var data = (int)System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(opened.AsSpan(20));
            Assert.Equal(new byte[] { 1, 0, 1, 0, 0, 1, 0, 1 }, opened[data..(data + 8)]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Paint_opens_a_PNG_and_saves_it_as_a_PNG_again()
    {
        // 6 × 5 RGBA: two of NovaOS's greys, the cube's red, white, see-through, and a blue NovaOS has not
        var palette = File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "palette.bin"));
        uint Nova(int i) => System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(palette.AsSpan(i * 4)) | 0xFF000000;
        uint[] colours = [Nova(13), Nova(67), 0xFFFF0000, 0xFFFFFFFF, 0x00000000, 0xFF336699];   // (ink, silver: they stay, whatever the look)
        const int W = 6, H = 5;
        var picture = Enumerable.Range(0, W * H).Select(i => colours[(i + i / W) % colours.Length]).ToArray();
        var dir = DriveWith("photo.png", Png(picture, W, H));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        File.WriteAllBytes(Path.Combine(dir, "wide.png"), Png(new uint[700 * 2], 700, 2));
        try
        {
            using var m = Boot(dir, "system/apps/paint.app");
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(6);
            }
            void Type(string text)
            {
                for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); }
            }
            const int Cmd = 0xE3, Return = 0x28, Backspace = 0x2A, S = 0x16, O = 0x12;
            void Open(string name)                              // the sheet: the name begun, chosen
            {
                Keys(Cmd, O);
                Type(name);
                Keys(Return);
            }
            Open("wide");                                       // larger than Paint's pictures: not opened
            Open("photo");
            Keys(Cmd, S);                                       // saved as it was: a PNG
            var png = File.ReadAllBytes(Path.Combine(dir, "photo.png"));
            var chunks = new Dictionary<string, byte[]>();
            var idat = new MemoryStream();
            for (var at = 8; at < png.Length;)
            {
                var len = (int)System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(png.AsSpan(at));
                var kind = System.Text.Encoding.ASCII.GetString(png, at + 4, 4);
                chunks[kind] = png[(at + 8)..(at + 8 + len)];
                if (kind == "IDAT") idat.Write(chunks[kind]);
                at += 12 + len;
            }
            Assert.Equal(new byte[] { 0, 0, 0, W, 0, 0, 0, H, 8, 3 }, chunks["IHDR"][..10]);   // 8 bits from a palette
            idat.Position = 0;
            var raw = new MemoryStream();
            using (var z = new System.IO.Compression.ZLibStream(idat, System.IO.Compression.CompressionMode.Decompress)) z.CopyTo(raw);
            var rows = raw.ToArray();
            uint Colour(int index) => 0xFF000000u | (uint)(chunks["PLTE"][index * 3] << 16 | chunks["PLTE"][index * 3 + 1] << 8 | chunks["PLTE"][index * 3 + 2]);
            for (var y = 0; y < H; y++)
                for (var x = 0; x < W; x++)
                {
                    var index = rows[y * (W + 1) + 1 + x];
                    var want = picture[y * W + x];
                    if (want == 0) Assert.Equal(0, index);                              // see-through
                    else if (want == 0xFF336699) Assert.InRange(index, 76, 255);        // dithered in the cube
                    else Assert.Equal(want, Colour(index));                             // NovaOS's own: itself
                }
            Assert.Contains(rows.Where((_, i) => i % (W + 1) != 0), i => i == 13);      // (its ink, not the text's, which a look changes)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Paint_opens_a_symbol_of_Calamus_as_a_picture()
    {
        var heart = File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "symbols", "Shapes", "heart.cvg"));
        var dir = DriveWith("heart.cvg", heart);
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        try
        {
            using var m = Boot(dir, "system/apps/paint.app");
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(6);
            }
            const int Cmd = 0xE3, Return = 0x28, O = 0x12;
            int Dark() => m.Screen.Count(p => ((p >> 16 & 255) + (p >> 8 & 255) + (p & 255)) < 120);
            var before = Dark();
            Keys(Cmd, O);
            m.Input.Text("heart"); Frames(12);
            Keys(Return); Frames(30);
            var after = Dark();
            Assert.True(after > before + 5000, $"{before} dark pixels before, {after} after");   // the heart, 256 across, black
            var corner = m.Screen[96 * m.Video.ScreenWidth + 253];
            Assert.True(((corner >> 16 & 255) + (corner >> 8 & 255) + (corner & 255)) > 300, "see-through round it");
            if (Environment.GetEnvironmentVariable("NOVA_SHOT") is { } shot)
                File.WriteAllBytes(shot, Png(m.Screen.Select(p => p | 0xFF000000).ToArray(), m.Video.ScreenWidth, m.Video.ScreenHeight));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Paint_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "paint.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "paint.app")), r.Output);
    }

    [Fact]
    public void The_activity_monitor_shows_what_NovaOS_tells_and_shows_or_closes_a_window()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        foreach (var app in new[] { "monitor.app", "paint.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", app), Path.Combine(dir, "system", "apps", app));
        try
        {
            using var m = Boot(dir, "system/apps/paint.app");   // the drive's window 0, Paint 1
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void ClickAt(int x, int y) { m.Input.MouseMove(x, y); Frames(30); m.Input.MouseButton(0, true); Frames(3); m.Input.MouseButton(0, false); Frames(6); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(6); }
            AppsMenu(m, 1, 0);                                  // Apps → System → Activity Monitor: window 2
            Frames(120);
            // NovaOS's information: "NOSI", version 4, its 12 windows
            var ram = m.Bus.Ram;
            byte[] magic = [(byte)'N', (byte)'O', (byte)'S', (byte)'I', 0, 4, 0, 12];
            var info = Enumerable.Range(0x100000, 0x1000000).First(i => ram[i] == 'N' && ram.AsSpan(i, 8).SequenceEqual(magic));
            int W(int at) => System.Buffers.Binary.BinaryPrimitives.ReadUInt16BigEndian(ram.AsSpan(info + at));
            uint L(int at) => System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(ram.AsSpan(info + at));
            string Name(int win) => System.Text.Encoding.UTF8.GetString(ram, info + 172 + win * 52 + 16, 32).Split('\0')[0];
            int Kind(int win) => W(172 + win * 52);
            int Flags(int win) => W(172 + win * 52 + 2);
            Assert.InRange(L(152) + L(156), 0x7F00000u - 15, 0x7F00000u);   // the apps' pool: to the stack's MB
            Assert.True(L(156) > 80u * 1024 * 1024);
            Assert.Equal(128u * 1024 * 1024, L(140));
            Assert.True(L(160) > 100);                          // frames
            Assert.InRange(W(8), 1, 1000);                      // the CPU's share, tenths of a percent
            Assert.Contains(Enumerable.Range(0, 128), k => ram[info + 12 + k] <= 100);    // the seconds so far …
            Assert.Contains(Enumerable.Range(0, 128), k => ram[info + 12 + k] == 0xFF);   // … and those before
            Assert.Equal((1, 2, 2), (Kind(0), Kind(1), Kind(2)));    // a folder, two apps
            Assert.Equal(("Paint", "Activity Monitor"), (Name(1), Name(2)));
            Assert.True(L(172 + 52 + 8) > 4_000_000);           // Paint's room
            Assert.Equal(1, Flags(2) & 1);                      // the monitor in front
            // Down three times: NovaOS, the drive's window, Paint; Delete closes it as its button does
            Key(0x51); Key(0x51); Key(0x51);
            Key(0x4C);
            Frames(10);
            Assert.Equal(0, Kind(1));
            // nothing chosen now: Up from the last row (the monitor), again the drive's window; Return
            // shows it, in front
            Key(0x52); Key(0x52);
            Key(0x28);
            Frames(10);
            Assert.Equal(1, Flags(0) & 1);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_activity_monitor_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "monitor.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "monitor.app")), r.Output);
    }

    [Fact]
    public void Find_finds_files_by_name_and_by_what_is_in_them_and_opens_a_line_in_the_editor()
    {
        var dir = DriveWith("readme.txt", "first line\nsay Hello there\nlast\n"u8.ToArray());
        Directory.Delete(Path.Combine(dir, "system", "templates"), true);  // (their hellos not among those found)
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "find.app"), Path.Combine(dir, "system", "apps", "find.app"));
        Directory.CreateDirectory(Path.Combine(dir, "Music", "deep"));
        Directory.CreateDirectory(Path.Combine(dir, "src"));
        File.WriteAllBytes(Path.Combine(dir, "Music", "song one.mod"), new byte[100]);
        File.WriteAllBytes(Path.Combine(dir, "Music", "deep", "song two.xm"), new byte[100]);
        File.WriteAllText(Path.Combine(dir, "src", "hello.s"), "; HELLO world\n        moveq   #0,d0\n");
        File.WriteAllText(Path.Combine(dir, "notes.md"), "nothing here\n");
        try
        {
            using var m = Boot(dir, "system/apps/find.app");
            var loaded = new List<string>();
            m.Host.AppLoaded += (path, _) => loaded.Add(path);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(6); }
            void Type(string text)
            {
                for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); }
            }
            bool Shows(string text)
            {
                var key = System.Text.Encoding.UTF8.GetBytes(text);
                var ram = m.Bus.Ram;
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            Type("song");
            Key(0x28);                                          // Return: the drive looked through
            Frames(90);
            Assert.True(Shows("2 found in"));
            for (var i = 0; i < 4; i++) Key(0x2A);
            Type("*.xm");
            Key(0x28);
            Frames(90);
            Assert.True(Shows("1 found in"));
            for (var i = 0; i < 4; i++) Key(0x2A);
            Type("hello");
            m.Input.Char(9); Frames(6);                         // Tab: Contents
            Key(0x28);
            Frames(120);
            Assert.True(Shows("2 found in"));                   // src/hello.s line 1, readme.txt line 2
            Assert.True(Shows("say Hello there\0"));            // the line found, kept with it
            Key(0x51);                                          // Down: the first, hello.s; Return opens it
            Key(0x28);
            Frames(30);
            Assert.Contains("/system/apps/editor.app", loaded);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_player_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "player.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "player.app")), r.Output);
    }

    [Fact]
    public void Find_in_Folder_on_a_folders_menu_looks_in_that_folder()
    {
        var dir = DriveWith("song three.mod", new byte[100]);
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "find.app"), Path.Combine(dir, "system", "apps", "find.app"));
        Directory.CreateDirectory(Path.Combine(dir, "Music", "deep"));
        File.WriteAllBytes(Path.Combine(dir, "Music", "song one.mod"), new byte[100]);
        File.WriteAllBytes(Path.Combine(dir, "Music", "deep", "song two.xm"), new byte[100]);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            bool Shows(string text)
            {
                var key = System.Text.Encoding.UTF8.GetBytes(text);
                var ram = m.Bus.Ram;
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            m.Input.MouseMove(136, 90); Frames(20);             // the drive's window: Music, its first icon,
            m.Input.MouseButton(1, true); Frames(2);            // its menu (the right button)
            m.Input.MouseButton(1, false); Frames(4);
            m.Input.MouseMove(180, 117); Frames(10);            // Find in Folder, its second item
            m.Input.MouseButton(0, true); Frames(2);
            m.Input.MouseButton(0, false); Frames(30);
            Assert.True(Shows("/Music/\0"));                    // Find, looking in it
            m.Input.Text("song"); Frames(12);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(90);
            Assert.True(Shows("2 found in"));                   // not the drive's song three.mod
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Find_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "find.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "find.app")), r.Output);
    }

    [Fact]
    public void Help_reads_the_manual_a_chapter_at_a_time_and_follows_its_links()
    {
        var dir = DriveWith("x", []);
        File.Delete(Path.Combine(dir, "x"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "help.app"), Path.Combine(dir, "system", "apps", "help.app"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "manual"));
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "manual")))
            File.Copy(f, Path.Combine(dir, "system", "manual", Path.GetFileName(f)));
        try
        {
            using var m = Boot(dir, "system/apps/help.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(8); }
            void ClickAt(int x, int y) { m.Input.MouseMove(x, y); Frames(30); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(8); }
            var ram = m.Bus.Ram;
            byte[] magic = [(byte)'N', (byte)'O', (byte)'S', (byte)'I', 0, 4, 0, 12];
            var info = Enumerable.Range(0x100000, 0x1000000).First(i => ram[i] == 'N' && ram.AsSpan(i, 8).SequenceEqual(magic));
            string Title() => System.Text.Encoding.UTF8.GetString(ram, info + 172 + 52 + 16, 32).Split('\0')[0];   // window 1's
            Assert.Equal("Contents", Title());
            Key(0x4F);                                          // →: the first chapter, and the next
            Assert.Equal("Welcome", Title());
            Key(0x4F);
            Assert.StartsWith("Part: Part 1", Title());
            Key(0x2A);                                          // Backspace: back
            Assert.Equal("Welcome", Title());
            ClickAt(91 + 8 + 30, 93 + 11);                      // Contents (its button), then its first link
            Assert.Equal("Contents", Title());
            ClickAt(130, 194);
            Assert.Equal("Welcome", Title());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_manual_on_the_drive_is_the_manual()
    {
        // tools/build_manual.py copies the chapters to HD/system/manual for Help
        var src = Path.Combine(Root(), "docs", "manual");
        var drive = Path.Combine(Root(), "HD", "system", "manual");
        var names = Directory.GetFiles(src, "*.md").Select(Path.GetFileName).Where(n => n != "README.md").Order().ToList();
        Assert.Equal(names, Directory.GetFiles(drive, "*.md").Select(Path.GetFileName).Order().ToList());
        foreach (var n in names)
            Assert.True(File.ReadAllBytes(Path.Combine(src, n!)).SequenceEqual(File.ReadAllBytes(Path.Combine(drive, n!))), $"{n} as on the drive");
    }

    [Fact]
    public void Help_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "help.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "help.app")), r.Output);
    }

    [Fact]
    public void The_terminal_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "terminal.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "terminal.app")), r.Output);
    }

    // A window that can be sized shows it: the three diagonals in its bottom right corner (21 dots in
    // the grip's colour, Light's #9698A4), an app's as a folder's. The terminal's here: it lies over the
    // drive's window's corner. (An app's was not drawn: the ROM's canvas was still the app's contents.)
    [Fact]
    public void An_apps_window_that_can_be_sized_has_the_sizing_corner()
    {
        var dir = DriveWith("x.txt", "x"u8.ToArray());
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "terminal.app"), Path.Combine(dir, "system", "apps", "terminal.app"));
        try
        {
            using var m = Boot(dir, "system/apps/terminal.app", frames: 120);
            List<(int X, int Y)> Dots()
            {
                var dots = new List<(int, int)>();
                for (var y = 0; y < m.Video.ScreenHeight; y++)
                    for (var x = 0; x < m.Video.ScreenWidth; x++)
                        if (Pixel(m, x, y) == 0x9698A4) dots.Add((x, y));
                return dots;
            }
            var dots = Dots();
            Assert.Equal(21, dots.Count);
            Assert.All(dots, d => Assert.True(d.X > 560 && d.Y > 295, $"{d}"));   // the terminal's corner, not the drive's
            m.Input.Text("ls\n"); for (var i = 0; i < 30; i++) m.RunFrame();        // (drawn again as it asked: still there)
            Assert.Equal(dots, Dots());
        }
        finally { Directory.Delete(dir, true); }
    }

    // The front window: where it is, how large, and whether it is as large as the screen (W_ZOOMED)
    private static (int X, int Y, int W, int H, int Zoomed) FrontWindow(Machine m)
    {
        var sym = NovaSymbols.Value;
        uint At(string name) => 0x100000 + (uint)sym[name];
        var front = m.Bus.Read8(At("zorder") + m.Bus.Read16(At("zcount")) - 1u);
        var w = At("wins") + front * (uint)sym["W_SIZE"];
        int Field(string f) => (short)m.Bus.Read16(w + (uint)sym[f]);
        return (Field("W_X"), Field("W_Y"), Field("W_W"), Field("W_H"), Field("W_ZOOMED"));
    }

    // The green button of a window that can be sized makes it as large as the screen under the menu bar, and
    // as it was again: an app's as a folder's. (An app's was drawn, and did nothing: a press on it was taken
    // for one on the title.) The window of an app that keeps its size has none, and a press there does nothing.
    [Fact]
    public void The_green_button_makes_an_apps_window_that_can_be_sized_as_large_as_the_screen_and_back()
    {
        var dir = DriveWith("x.txt", "x"u8.ToArray());
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "terminal.app"), Path.Combine(dir, "system", "apps", "terminal.app"));
        try
        {
            const int ZoomX = 45 + 6, TitleY = 11, MenuH = 19;
            void Click(Machine m, int x, int y)
            {
                m.Input.MouseMove(x, y); for (var i = 0; i < 40; i++) m.RunFrame();    // (not a double-click's second)
                m.Input.MouseButton(0, true); m.RunFrame(); m.RunFrame();
                m.Input.MouseButton(0, false); for (var i = 0; i < 20; i++) m.RunFrame();
            }
            using (var m = Boot(dir, "system/apps/terminal.app", frames: 120))
            {
                var was = FrontWindow(m);
                Assert.Equal(0, was.Zoomed);
                Assert.True(was.W < m.Video.ScreenWidth && was.X > 0);
                Click(m, was.X + ZoomX, was.Y + TitleY);
                var large = FrontWindow(m);
                Assert.Equal((0, MenuH, m.Video.ScreenWidth, 1), (large.X, large.Y, large.W, large.Zoomed));
                Assert.True(large.H > was.H && large.Y + large.H <= m.Video.ScreenHeight);
                m.Input.Text("ls\n"); for (var i = 0; i < 30; i++) m.RunFrame();        // (the app goes on in it)
                Assert.Equal(large, FrontWindow(m));
                Click(m, ZoomX, MenuH + TitleY);                    // again: as it was
                Assert.Equal(was, FrontWindow(m));
            }
            using (var m = Boot(dir, "system/apps/player.app", frames: 120))   // an app that keeps its size
            {
                var was = FrontWindow(m);
                Click(m, was.X + ZoomX, was.Y + TitleY);
                Assert.Equal(was, FrontWindow(m));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    // New → File: an empty file in the folder in front, "untitled.txt" (the next name where that is taken),
    // chosen with its name to be typed over, extension and all; the folder's own menu has it too, and has
    // room on the smallest screen
    [Fact]
    public void New_File_makes_an_empty_file_in_the_folder_in_front_and_its_name_and_kind_are_typed()
    {
        var dir = DriveWith("untitled.txt", "old"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y, int button = 0)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(button, true); Frames(2);
                m.Input.MouseButton(button, false); Frames(20);
            }
            void Return() { m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(20); }
            string[] Files() => [.. Directory.GetFiles(dir).Select(f => Path.GetFileName(f)!).Order()];

            Click(138, 8);                                      // New, and File: its second item, under Folder
            Click(160, 18 + 3 + 17 + 8);
            Assert.Equal(["untitled 2.txt", "untitled.txt"], Files());
            Assert.Equal(0, new FileInfo(Path.Combine(dir, "untitled 2.txt")).Length);
            m.Input.Text("notes.md"); Frames(10);               // its name is chosen: typed over, and its kind with it
            Return();
            Assert.Equal(["notes.md", "untitled.txt"], Files());
            Assert.Equal("old", File.ReadAllText(Path.Combine(dir, "untitled.txt")));

            Click(250, 200, button: 1);                         // the folder's own menu, where it has no icon (too
            Click(250 + 30, 19 + 3 + 17 + 8);                   // long to go under or over the pointer on this
                                                                // screen: from the menu bar down): New File, under New Folder
            Assert.Equal(["notes.md", "untitled 2.txt", "untitled.txt"], Files());
            m.Input.KeyDown(0x29); Frames(2); m.Input.KeyUp(0x29); Frames(20);     // Esc: the name it has is kept
            Assert.Equal(["notes.md", "untitled 2.txt", "untitled.txt"], Files());

            // That menu has room on the smallest screen: what New makes from a template is in a menu beside
            // it, New from Template, its third item (with them all in it, its last items were under the screen)
            var sym = NovaSymbols.Value;
            int Word(string name) => (short)m.Bus.Read16(0x100000 + (uint)sym[name]);
            Click(250, 200, button: 1);
            Assert.True(Word("menu_top") + Word("menu_mh") <= m.Video.ScreenHeight, $"{Word("menu_top")} + {Word("menu_mh")}");
            m.Input.MouseMove(250 + 30, 19 + 3 + 17 * 2 + 8); Frames(10);
            Click(Word("sub_left") + 30, Word("sub_top") + 3 + 8);  // its first: Basic Program
            Assert.True(File.Exists(Path.Combine(dir, "untitled.bas")));
        }
        finally { Directory.Delete(dir, true); }
    }

    // New → Disk Image: an empty disk's image of the kind chosen in the menu beside it (a PC's of 720 KB or
    // 1.44 MB, an Atari ST's, an Amiga's with the old or the fast file system), formatted by the host as the
    // computer's own Format leaves a disk. It is named "Empty Disk" with the ending that says what it is (the
    // next name where that is taken), chosen with its name to be typed: a name typed without the ending keeps it
    [Fact]
    public void New_Disk_Image_makes_an_empty_disk_of_the_kind_chosen_and_a_typed_name_keeps_its_ending()
    {
        var dir = DriveWith("Empty Disk.adf", "old"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            var sym = NovaSymbols.Value;
            var archives = new Nova68.Archives.Archives();
            int Word(string name) => (short)m.Bus.Read16(0x100000 + (uint)sym[name]);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(20);
            }
            void Return() { m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(20); }
            string[] Files() => [.. Directory.GetFiles(dir).Select(f => Path.GetFileName(f)!).Order(StringComparer.Ordinal)];
            byte[] Disk(string name)
            {
                Assert.Contains(name, Files());
                Assert.Empty(archives.List(Path.Combine(dir, name))!);      // (a disk that is read, with no files)
                return File.ReadAllBytes(Path.Combine(dir, name));
            }
            void New(int kind)
            {
                Click(138, 8);                                  // New, and Disk Image: its third item, a menu beside it
                m.Input.MouseMove(160, 18 + 3 + 17 * 2 + 8); Frames(40);
                Click(Word("sub_left") + 30, Word("sub_top") + 3 + 17 * kind + 8);
            }

            New(1);                                             // a PC's of 1.44 MB
            var pc = Disk("Empty Disk.img");
            Assert.Equal((2880 * 512, 2880, 0xF0, 18), (pc.Length, pc[19] | pc[20] << 8, pc[21], pc[24]));
            m.Input.Text("Work"); Frames(10);                   // its name typed over, without the ending: kept
            Return();
            Assert.Equal(["Empty Disk.adf", "Work.img"], Files());
            Assert.Equal(pc, File.ReadAllBytes(Path.Combine(dir, "Work.img")));

            New(3);                                             // an Amiga's: "Empty Disk.adf" is taken, so the next name
            Return();                                           // (as it is named)
            var amiga = Disk("Empty Disk 2.adf");
            Assert.Equal((1760 * 512, "DOS\0"), (amiga.Length, System.Text.Encoding.Latin1.GetString(amiga, 0, 4)));
            Assert.Equal("Empty Disk 2", System.Text.Encoding.Latin1.GetString(amiga, 880 * 512 + 433, amiga[880 * 512 + 432]));
            Assert.Equal("old", File.ReadAllText(Path.Combine(dir, "Empty Disk.adf")));

            New(4);                                             // the same with the fast file system
            Assert.Equal((byte)1, Disk("Empty Disk 3.adf")[3]);
            m.Input.Text("Games.ADF"); Frames(10);              // typed with its ending, in capitals: as typed
            Return();
            Assert.Equal(["Empty Disk 2.adf", "Empty Disk.adf", "Games.ADF", "Work.img"], Files());
            var games = File.ReadAllBytes(Path.Combine(dir, "Games.ADF"));     // (and the disk on it is named as its file now)
            Assert.Equal("Games", System.Text.Encoding.Latin1.GetString(games, 880 * 512 + 433, games[880 * 512 + 432]));
            Assert.Equal((byte)1, games[3]);
            Assert.Empty(archives.List(Path.Combine(dir, "Games.ADF"))!);

            New(2);                                             // an Atari ST's
            var st = Disk("Empty Disk.st");
            Assert.Equal((1440 * 512, 0xF9, 5, 9), (st.Length, st[21], st[22] | st[23] << 8, st[24]));
            m.Input.Text("a.b"); Frames(10);                    // (another ending typed: its own after it)
            Return();
            Assert.Contains("a.b.st", Files());

            New(0);                                             // a PC's of 720 KB
            var low = Disk("Empty Disk.img");
            Assert.Equal((1440 * 512, 0xF9, 3, 9), (low.Length, low[21], low[22] | low[23] << 8, low[24]));
            m.Input.KeyDown(0x29); Frames(2); m.Input.KeyUp(0x29); Frames(20);     // Esc: the name it has is kept
            Assert.Equal(["Empty Disk 2.adf", "Empty Disk.adf", "Empty Disk.img", "Games.ADF", "Work.img", "a.b.st"], Files());

            // A file of any kind made next is renamed as ever: a name typed without an ending has none
            Click(138, 8);
            Click(160, 18 + 3 + 17 + 8);                        // New → File: untitled.txt
            m.Input.Text("plain"); Frames(10);
            Return();
            Assert.Contains("plain", Files());
        }
        finally { Directory.Delete(dir, true); }
    }

    // An empty disk, formatted, goes in drive A with Insert Disk, to be filled. When a disk whose files have been
    // changed leaves the drive (Eject, or another disk put in), NovaOS asks whether to write it to its image:
    // Write (Return) lays the image out anew from what is in the drive, Don't Write leaves the image as it was,
    // Cancel (Esc) keeps the disk in. More than the disk holds is said after Write, with how much, and the disk
    // stays in. An image of a kind that is not written (a packed one) is said so, and one that is not where it
    // was: Eject, or Cancel
    [Fact]
    public void A_changed_disk_in_drive_A_is_written_to_its_image_when_it_leaves_if_that_is_wanted()
    {
        var blank = BlankDisks.Make(BlankDisks.Pc1440, new DateTime(2027, 1, 1, 12, 0, 0))!;
        var dir = DriveWith("a.img", blank);
        var note = ArchiveWriters.Sample(3000, 4);
        File.WriteAllBytes(Path.Combine(dir, "note.txt"), note);
        var packed = ArchiveWriters.Msa(ArchiveWriters.AtariSt(("OLD.TXT", "old"u8.ToArray())));
        File.WriteAllBytes(Path.Combine(dir, "packed.msa"), packed);
        var archives = new Nova68.Archives.Archives();
        var sym = NovaSymbols.Value;
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(20);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(20);
            }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(30);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(30); }
            void Cmd(int key)
            {
                m.Input.KeyDown(0xE3); Frames(1);
                m.Input.KeyDown(key); Frames(2);
                m.Input.KeyUp(key); m.Input.KeyUp(0xE3); Frames(60);
            }
            const int Return = 0x28, Esc = 0x29, C = 0x06, V = 0x19;
            int In() => NovaWord(m, "disk_in");
            int Windows() => NovaWord(m, "zcount");
            string A(string name) => Path.Combine(dir, ".disk-a", name);
            string[] InA() => [.. Directory.GetFileSystemEntries(A("")).Select(f => Path.GetFileName(f)!).Where(f => f[0] != '.').Order(StringComparer.Ordinal)];
            string[] On(string image) => [.. archives.List(Path.Combine(dir, image))!.Select(e => $"{e.Path}:{e.Size}").Order(StringComparer.Ordinal)];
            byte[] Image(string name) => File.ReadAllBytes(Path.Combine(dir, name));
            string Said()
            {
                var b = new List<byte>();
                for (var at = 0x100000 + (uint)sym["disk_say"]; m.Bus.Read8(at) != 0 && b.Count < 240; at++) b.Add(m.Bus.Read8(at));
                return System.Text.Encoding.Latin1.GetString([.. b]);
            }
            // the drive's window: system/, a.img, note.txt and packed.msa in a row; an image's menu: Open, Insert Disk
            void Insert(int x) { Right(x, 90, x + 20, 90 + 3 + 17 + 8); Frames(300); }
            void Eject() => Right(600, 110, 560, 110 + 3 + 17 + 8);        // drive A's icon: Open, Eject
            var windows = Windows();
            var (hdTop, hdLeft) = FrontOrigin(m);

            // The empty disk goes in: the drive's folder with nothing in it, and whose image it is noted
            Insert(220);
            Assert.Equal(1, In());
            Assert.Empty(InA());
            Assert.Equal("/a.img", File.ReadAllText(A(".image")));     // (as NovaOS names it: from the drive's top)
            Assert.Equal(windows + 1, Windows());
            var (aTop, aLeft) = FrontOrigin(m);

            // Nothing changed on it: it leaves as ever, without a question
            Eject();
            Assert.Equal((0, windows), (In(), Windows()));
            Assert.False(Directory.Exists(A("")));
            Assert.Equal(blank, Image("a.img"));

            // In again, and a file copied to it from the drive: note.txt copied, and pasted in drive A's window
            Insert(220);
            Click(hdLeft + 200, hdTop - 10);                    // (the drive's window in front, by its title)
            Click(305, 90);
            Cmd(C);
            Click(aLeft + 430, aTop + 150);                     // (drive A's window, where the other does not cover it)
            Cmd(V);
            Assert.Equal(["note.txt"], InA());
            Assert.Equal(note, File.ReadAllBytes(A("note.txt")));

            // Eject: the question, in a window of its own. Cancel (Esc): the disk stays in, its image as it was
            Eject();
            Assert.Equal((1, windows + 2), (In(), Windows()));
            var (askTop, askLeft) = FrontOrigin(m);
            Key(Esc);
            Assert.Equal((1, windows + 1), (In(), Windows()));
            Assert.Equal(blank, Image("a.img"));
            Assert.Equal(["note.txt"], InA());

            // Don't Write: it leaves, and its image is the empty disk still
            Eject();
            Click(askLeft + 328, askTop + 76);
            Assert.Equal((0, windows), (In(), Windows()));
            Assert.Equal(blank, Image("a.img"));
            Assert.False(Directory.Exists(A("")));

            // In again, the file pasted again, and Write (Return): the image holds the file, and all else is as
            // Format left it
            Insert(220);
            Cmd(V);
            Assert.Equal(["note.txt"], InA());
            Eject();
            Assert.Equal(windows + 2, Windows());
            Key(Return);
            Assert.Equal((0, windows), (In(), Windows()));
            Assert.Equal(["note.txt:3000"], On("a.img"));
            var written = Image("a.img");
            Assert.Equal(blank[..512], written[..512]);
            Insert(220);                                        // (and the disk put in again has it)
            Assert.Equal(note, File.ReadAllBytes(A("note.txt")));

            // More on it than it holds: said after Write, with how much, and the disk stays in
            File.WriteAllBytes(A("huge.bin"), ArchiveWriters.Sample(1_500_000, 5));
            Eject();
            Key(Return);
            Assert.Equal((1, windows + 2), (In(), Windows()));
            Assert.StartsWith("What is on the disk in drive A is more than it holds: 1468 KB, and the disk has room for 1423 KB.", Said());
            Key(Return);                                        // OK
            Assert.Equal((1, windows + 1), (In(), Windows()));
            Assert.Equal(written, Image("a.img"));
            File.Delete(A("huge.bin"));

            // Another disk put in while this one has been changed: asked about first. Cancel: nothing happens
            File.WriteAllText(A("more.txt"), "more");
            Click(hdLeft + 200, hdTop - 10);
            Right(390, 90, 410, 90 + 3 + 17 + 8);               // packed.msa: Insert Disk
            Assert.Equal(windows + 2, Windows());
            Key(Esc);
            Assert.Equal((1, "/a.img"), (In(), File.ReadAllText(A(".image"))));
            Assert.Equal(["more.txt", "note.txt"], InA());
            Assert.Equal(written, Image("a.img"));
            // Write: written, and the other disk goes in
            Right(390, 90, 410, 90 + 3 + 17 + 8);
            Key(Return);
            Frames(300);
            Assert.Equal((1, "/packed.msa"), (In(), File.ReadAllText(A(".image"))));
            Assert.Equal(["more.txt:4", "note.txt:3000"], On("a.img"));
            Assert.Contains("OLD.TXT", InA());

            // A packed image is not written: changed, that is said. Cancel keeps it in, Eject (Return) lets it go
            File.WriteAllText(A("NEW.TXT"), "new");
            var count = Windows();
            Eject();
            Assert.Equal((1, count + 1), (In(), Windows()));
            Key(Esc);
            Assert.Equal((1, count), (In(), Windows()));
            Eject();
            Key(Return);
            Assert.Equal(0, In());
            Assert.Equal(packed, Image("packed.msa"));
            Assert.False(Directory.Exists(A("")));

            // The image renamed while its disk is in the drive: nothing to write to, which is said (Eject, Cancel)
            Insert(220);
            File.Move(Path.Combine(dir, "a.img"), Path.Combine(dir, "b.img"));
            count = Windows();
            Eject();
            Assert.Equal((1, count + 1), (In(), Windows()));
            Key(Esc);
            Assert.Equal(1, In());
            Eject();
            Key(Return);
            Assert.Equal(0, In());
            Assert.Equal(["more.txt:4", "note.txt:3000"], On("b.img"));
        }
        finally { Directory.Delete(dir, true); }
    }

    // A picture is shown by a double-click; the right button's menu on it (and File's) has Open in Paint, which
    // opens it in Paint, to be changed
    [Fact]
    public void Open_in_Paint_in_a_pictures_menu_opens_it_in_Paint()
    {
        var sym = NovaSymbols.Value;
        var dir = DriveWith("red.png", Png(Enumerable.Repeat(0xFFFF0000u, 64).ToArray(), 8, 8));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            string Text(uint at)
            {
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 200;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var windows = NovaWord(m, "zcount");
            // the drive's window: system/ and red.png in a row. The right button on red.png, let go on the second
            // item of its menu (Open, Open in Paint, Use as Desktop Picture, Info)
            const int Picture = 221, Row = 90;
            m.Input.MouseMove(Picture, Row); Frames(2);
            m.Input.MouseButton(1, true); Frames(2);
            m.Input.MouseMove(Picture + 30, Row + 3 + 17 + 8); Frames(2);
            m.Input.MouseButton(1, false); Frames(120);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            var opened = NovaWord(m, "app_opened");
            Assert.True(opened >= 0);
            var window = 0x100000 + (uint)sym["wins"] + (uint)(opened * sym["W_SIZE"]);
            Assert.Equal("system/apps/paint.app", Text(window + (uint)sym["W_PATH"]));
            Assert.Equal("/red.png", Text(0x100000 + (uint)sym["doc_path"]));     // (the file it was given)
        }
        finally { Directory.Delete(dir, true); }
    }

    // A quick double-click in a large folder: a folder window as large as the screen, with over a hundred icons,
    // takes several frames to draw again for the first click, and the second click, pressed and let go meanwhile,
    // was lost (the button was held as far as NovaOS had seen, so the click too short to be seen was dropped)
    [Fact]
    public void A_quick_double_click_opens_an_app_in_a_large_folder_too()
    {
        var sym = NovaSymbols.Value;
        var dir = DriveWith("a.app", File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "apps", "player.app")));
        for (var i = 0; i < 110; i++) File.WriteAllText(Path.Combine(dir, $"f{i:000}.txt"), "x");
        var cfg = new byte[148];                                            // NOS5: 1280 × 720, no windows
        "NOS5"u8.CopyTo(cfg);
        cfg[17] = 1;
        File.WriteAllBytes(Path.Combine(dir, "system", "novaos.cfg"), cfg);
        try
        {
            using var m = Boot(dir, frames: 120);
            Assert.Equal((1280, 720), (m.Video.ScreenWidth, m.Video.ScreenHeight));
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Twice(int x, int y, int gap)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(gap);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(120);
            }
            Twice(1233, 50, 6);                                             // the drive: its window
            Assert.Equal(1, NovaWord(m, "zcount"));
            m.Input.MouseMove(99, 54); Frames(20);                          // the green button: as large as the screen
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(60);
            Assert.Equal(0xFFFFFFu, Pixel(m, 900, 600));
            void Close() { m.Input.KeyDown(0xE3); Frames(1); m.Input.KeyDown(0x1A); Frames(2); m.Input.KeyUp(0x1A); m.Input.KeyUp(0xE3); Frames(60); }
            foreach (var gap in new[] { 2, 4, 5, 3, 1, 8 })                // a.app, after system/: twice, quickly.
            {                                                               // The second press let go before the
                Twice(172, 66, gap);                                        // folder is drawn (a click too short to
                Assert.Equal(2, NovaWord(m, "zcount"));                     // be seen), held still as it ends (pressed
                Assert.True(NovaWord(m, "app_opened") >= 0);                // again since), or after it
                Close();                                                    // (Cmd+W: the app's window)
                Assert.Equal(1, NovaWord(m, "zcount"));
            }
            m.Input.MouseMove(256, 66); Frames(40);                         // one click, held a while: one click
            m.Input.MouseButton(0, true); Frames(30); m.Input.MouseButton(0, false); Frames(60);
            Assert.Equal(1, NovaWord(m, "zcount"));
        }
        finally { Directory.Delete(dir, true); }
    }

    // A disk's image is put in drive A with Insert Disk, in the right button's menu on it: what is on the disk is
    // in a folder that is not shown, an icon A: is on the desktop under the drive's and its window opens, the
    // drive is heard, and the disk is still in after a new start. Eject, in the icon's menu, takes it out
    [Fact]
    public void A_disks_image_is_put_in_drive_A_and_taken_out()
    {
        var program = ArchiveWriters.Sample(5000, 6);
        var dir = DriveWith("games.st", ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray()), ("GAMES/PONG.PRG", program)));
        Directory.CreateDirectory(Path.Combine(dir, "system", "sounds", "disk"));   // the drive's recordings
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "sounds", "disk")))
            File.Copy(f, Path.Combine(dir, "system", "sounds", "disk", Path.GetFileName(f)));
        var sym = NovaSymbols.Value;
        Machine? m = null;
        try
        {
            m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            string FrontPath()
            {
                var front = m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1);
                var at = 0x100000 + (uint)sym["wins"] + front * (uint)sym["W_SIZE"] + (uint)sym["W_PATH"];
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 200;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var windows = NovaWord(m, "zcount");
            Assert.Equal(0, NovaWord(m, "disk_in"));
            var blank = Pixel(m, 600, 110);                                 // (the desktop, where the disk's icon will be)
            // the drive's window: system/ and games.st in a row; its menu: Open, Insert Disk
            Right(220, 90, 240, 90 + 3 + 17 + 8);
            Assert.Equal(1, NovaWord(m, "disk_in"));
            Assert.Equal("Atari ST\r\n", File.ReadAllText(Path.Combine(dir, ".disk-a", "README.TXT")));
            Assert.Equal(program, File.ReadAllBytes(Path.Combine(dir, ".disk-a", "GAMES", "PONG.PRG")));
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            Assert.Equal(".disk-a/", FrontPath());
            Assert.True(NovaWord(m, "disk_snd") > 0);                       // the drive is heard, for a while
            Assert.Equal(1u, m.Bus.Read32(0xFF03_0000u + 30 * 0x100) & 1);  // (a recording of it, in its voice:
            Assert.Equal(2u, m.Bus.Read32(0xFF03_0000u + 30 * 0x100 + 0x84));  // the disk going in, then it reads twice)
            Assert.NotEqual(0, m.Bus.Read8(0x100000 + (uint)sym["disk_queue"]));
            Frames(300);
            Assert.Equal(0, NovaWord(m, "disk_snd"));
            Assert.Equal(0u, m.Bus.Read32(0xFF03_0000u + 30 * 0x100 + 0x84));  // (the voice an oscillator's again)
            Assert.NotEqual(blank, Pixel(m, 600, 110));                     // its icon, under the drive's
            // a new start: the disk is still in
            m.Dispose();
            m = Boot(dir);
            Assert.Equal(1, NovaWord(m, "disk_in"));
            Assert.NotEqual(blank, Pixel(m, 600, 110));
            // the icon's menu: Open, Eject
            Right(600, 110, 560, 110 + 3 + 17 + 8);
            Assert.Equal(0, NovaWord(m, "disk_in"));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-a")));
            Assert.True(File.Exists(Path.Combine(dir, "games.st")));        // (the image is as it was)
            for (var i = 0; i < NovaWord(m, "zcount"); i++)
            {
                var w = 0x100000 + (uint)sym["wins"] + m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)i) * (uint)sym["W_SIZE"];
                Assert.NotEqual((byte)'.', m.Bus.Read8(w + (uint)sym["W_PATH"]));       // (no window on it)
            }
            Frames(10);
            Assert.Equal(blank, Pixel(m, 600, 110));
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    // A disk with nothing on it that can be read is said so in a box, and not put in the drive.
    // A copy is made a step each frame. At full speed a small one is there at once and nothing is shown. With
    // the drives as slow as they were (the Control Panel's Drives), a copy from a disk comes at the drive's 200
    // bytes a frame, the drive heard reading meanwhile, and a box tells how far it is: the files pasted counted
    // first. Esc or the box's close button stops it: what was made of the file at hand is removed. Full Speed:
    // the rest at once
    [Fact]
    public void A_copy_from_a_disk_comes_at_the_drives_speed_and_a_box_tells_how_far_it_is()
    {
        var text = ArchiveWriters.Sample(24000, 3);
        var small = ArchiveWriters.Sample(1000, 5);
        var dir = DriveWith("games.st", ArchiveWriters.AtariSt(("B.TXT", small), ("README.TXT", text)));
        File.WriteAllBytes(Path.Combine(dir, "blank.st"), new byte[720 * 1024]);
        var large = ArchiveWriters.Sample(600_000, 7);
        File.WriteAllBytes(Path.Combine(dir, "zz.bin"), large);
        Directory.CreateDirectory(Path.Combine(dir, "system", "sounds", "disk"));
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "sounds", "disk")))
            File.Copy(f, Path.Combine(dir, "system", "sounds", "disk", Path.GetFileName(f)));
        var sym = NovaSymbols.Value;
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(0, true); Frames(3);
                m.Input.MouseButton(0, false); Frames(3);
            }
            void Key(int key) { m.Input.KeyDown(key); Frames(2); m.Input.KeyUp(key); Frames(6); }
            void Cmd(int key)
            {
                m.Input.KeyDown(0xE3); Frames(1);
                m.Input.KeyDown(key); Frames(2);
                m.Input.KeyUp(key); m.Input.KeyUp(0xE3); Frames(6);
            }
            int Long(string name, int at = 0) => (int)m.Bus.Read32(0x100000 + (uint)sym[name] + (uint)at);
            int Copied() => Long("cp_done", 4) + Long("cp_now", 8);
            bool There(string name) => File.Exists(Path.Combine(dir, name));
            const int A = 0x04, C = 0x06, D = 0x07, V = 0x19, W = 0x1A, Return = 0x28, Esc = 0x29;
            // the drive's window: system/, blank.st, games.st and zz.bin in a row
            Right(220, 90, 240, 90 + 3 + 17 + 8);                           // blank.st: Insert Disk
            Frames(20);
            Assert.Equal(0, NovaWord(m, "disk_in"));                        // not in the drive: a box says why
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-a")));
            var windows = NovaWord(m, "zcount");                            // (the box: a window in front)
            Key(Return);                                                    // OK
            Frames(20);
            Assert.Equal(windows - 1, NovaWord(m, "zcount"));
            // the hard drive as slow as it was: a file on it duplicated comes at 8,333 bytes a frame, with the
            // box, and nothing is heard; Full Speed: the rest at once
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 4);
            Click(390, 90);                                                 // zz.bin
            Cmd(D);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.Equal(3, NovaWord(m, "cp_slow"));
            Assert.Equal((1, 600_000), (Long("cp_all"), Long("cp_all", 4)));
            var then = Copied();
            Frames(20);
            Assert.Equal(20 * 8333, Copied() - then);
            Assert.Equal(0, NovaWord(m, "disk_snd"));
            Click(139 + 1 + 172 + 41, 112 + 22 + 80 + 11);                  // Full Speed
            Frames(10);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(large, File.ReadAllBytes(Path.Combine(dir, "zz copy.bin")));
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 0);
            Right(305, 90, 325, 90 + 3 + 17 + 8);                           // games.st: Insert Disk
            Assert.Equal(1, NovaWord(m, "disk_in"));
            Frames(400);
            Assert.Equal(0, NovaWord(m, "disk_snd"));
            // the disk's window is in front: both its files copied, and pasted in the drive's. At full speed
            // they are there at once, and no box was shown
            Cmd(A); Cmd(C); Cmd(W);
            windows = NovaWord(m, "zcount");
            Cmd(V);
            Assert.Equal(text, File.ReadAllBytes(Path.Combine(dir, "README.TXT")));
            Assert.Equal(small, File.ReadAllBytes(Path.Combine(dir, "B.TXT")));
            Assert.Equal((0, windows), (NovaWord(m, "cp_win"), NovaWord(m, "zcount")));
            Assert.Equal(0, NovaWord(m, "disk_snd"));
            // as slow as they were: 200 bytes a frame, the box there, the drive heard
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 2);
            Cmd(V);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            Assert.Equal((2, 25000), (Long("cp_all"), Long("cp_all", 4)));  // (counted first: two files, all their bytes)
            var before = Copied();
            Frames(20);
            Assert.InRange(Copied() - before, 4000, 4400);
            Assert.True(NovaWord(m, "disk_snd") > 0);
            Assert.Equal(1u, m.Bus.Read32(0xFF03_0000u + 30 * 0x100) & 1);  // (a recording, in the drive's voice)
            Assert.True(There("B copy.TXT"));                               // (the small one is made, the other not yet)
            Assert.True(new FileInfo(Path.Combine(dir, "README copy.TXT")).Length < 24000);
            Frames(120);
            Assert.Equal((0, windows), (NovaWord(m, "cp_win"), NovaWord(m, "zcount")));     // made: the box away
            Assert.Equal(text, File.ReadAllBytes(Path.Combine(dir, "README copy.TXT")));
            Assert.Equal(0, Long("cp_all"));
            // Esc: stopped. The file at hand is removed, the one made before it stays
            Cmd(V);
            Frames(20);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Key(Esc);
            Frames(10);
            Assert.Equal((0, windows), (NovaWord(m, "cp_win"), NovaWord(m, "zcount")));
            Assert.True(There("B copy 2.TXT"));
            Assert.False(There("README copy 2.TXT"));
            Assert.Equal(0, NovaWord(m, "cp_stop"));
            // Full Speed, the box's other button: the rest at once (and the ones after it in the same paste)
            Cmd(V);
            Frames(10);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.False(There("README copy 2.TXT") && new FileInfo(Path.Combine(dir, "README copy 2.TXT")).Length == 24000);
            Click(139 + 1 + 172 + 41, 112 + 22 + 80 + 11);
            Frames(10);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(text, File.ReadAllBytes(Path.Combine(dir, "README copy 2.TXT")));
            Assert.Equal(small, File.ReadAllBytes(Path.Combine(dir, "B copy 3.TXT")));
            // the drives not heard, and as slow: the box all the same; its close button stops the copy
            Frames(400);
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 3);
            Cmd(V);
            Frames(20);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.Equal(0, NovaWord(m, "disk_snd"));
            Click(139 + 13, 112 + 11);
            Frames(10);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.False(There("README copy 3.TXT"));
        }
        finally { Directory.Delete(dir, true); }
    }

    // An Amiga's disk with an icon of its own (Disk.info at its top) has that on the desktop, in NovaOS's
    // nearest colours, as large as it is; another disk has drive A's plain one
    [Fact]
    public void An_Amiga_disk_with_an_icon_of_its_own_shows_it_on_the_desktop()
    {
        var dir = DriveWith("games.st", ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray())));
        File.WriteAllBytes(Path.Combine(dir, "work.adf"), ArchiveWriters.Adf("Work", true,
            ("Disk.info", ArchiveWriters.AmigaIcon(1)), ("Readme", "Hello from the Amiga\n"u8.ToArray())));
        var sym = NovaSymbols.Value;
        Machine? m = null;
        try
        {
            m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            (int, int) Own() => (NovaWord(m, "disk_own"), (short)m.Bus.Read16(0x100000 + (uint)sym["disk_own"] + 2));
            int Made(int x, int y) => m.Bus.Read8(0x100000 + (uint)sym["disk_pic"] + (uint)(y * 8 + x));
            // the drive's window: system/, games.st and work.adf in a row. Drive A's place on the desktop: a column
            // 64 wide from 562, its icon's top at 91
            Right(220, 90, 240, 90 + 3 + 17 + 8);                           // games.st: Insert Disk
            Assert.Equal(1, NovaWord(m, "disk_in"));
            Assert.Equal((0, 0), Own());                                    // an Atari ST's: drive A's plain icon
            var plain = Pixel(m, 562 + 32, 91 + 16);
            Frames(300);
            m.Input.MouseMove(300, 300); Frames(4);
            Right(600, 110, 560, 138);                                      // Eject
            Assert.Equal(0, NovaWord(m, "disk_in"));
            var desk = Pixel(m, 562 + 32, 91 + 16);
            Assert.NotEqual(plain, desk);
            Right(305, 90, 325, 90 + 3 + 17 + 8);                           // work.adf: Insert Disk
            Assert.Equal(1, NovaWord(m, "disk_in"));
            Assert.Equal((8, 8), Own());                                    // its own: 8 × 8, each row two
            Assert.Equal(0, Made(0, 0));                                    // around it: see-through
            Assert.Equal(76, Made(1, 0));                                   // black,
            Assert.Equal(255, Made(1, 2));                                  // white,
            Assert.InRange(Made(3, 2), 40, 254);                            // the later desktop's grey, inside it,
            Assert.InRange(Made(5, 2), 40, 254);                            // and blue
            Assert.NotEqual(Made(3, 2), Made(5, 2));
            m.Input.MouseMove(300, 300); Frames(4);
            Assert.Equal(0x000000u, Pixel(m, 562 + 28 + 1, 91));            // on the desktop, in the middle of its column
            Assert.Equal(0xFFFFFFu, Pixel(m, 562 + 28 + 1, 91 + 2));
            Assert.Equal(Pixel(m, 562 + 27, 91), Pixel(m, 562 + 28, 91));   // (its corner: the desktop, as beside it)
            m.Dispose();
            m = Boot(dir);                                                  // a new start: the disk is in, its icon too
            Assert.Equal(1, NovaWord(m, "disk_in"));
            Assert.Equal((8, 8), Own());
            Assert.Equal(0xFFFFFFu, Pixel(m, 562 + 28 + 1, 91 + 2));
            void Frames2(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            m.Input.MouseMove(600, 110); Frames2(2);                        // Eject: none
            m.Input.MouseButton(1, true); Frames2(4);
            m.Input.MouseMove(560, 138); Frames2(2);
            m.Input.MouseButton(1, false); Frames2(20);
            Assert.Equal(0, NovaWord(m, "disk_in"));
            Assert.Equal((0, 0), Own());
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    // The Control Panel's third tab, Drives: the drives heard or not; a disk's and a CD's, and the hard drive,
    // as fast as can be or as slow as they were; kept in novaos.cfg
    [Fact]
    public void The_Control_Panels_Drives_tab_sets_the_drives_sound_and_speed_and_they_are_kept()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        var sym = NovaSymbols.Value;
        Machine? m = null;
        try
        {
            m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(60);
            }
            int Set() => m.Bus.Read8(0x100000 + (uint)sym["disk_set"]);
            Assert.Equal(0, Set());                             // heard, and at full speed
            Click(30, 8); Click(70, 46);                        // NovaOS → Control Panel
            Click(110 + 62 + 250, 42 + 30 + 11);                // its tab Drives
            Assert.Equal(2, NovaWord(m, "panel_tab"));
            Click(110 + 20 + 110 + 55, 42 + 64 + 16 + 11);      // Drive Sounds: Off
            Assert.Equal(1, Set());
            Click(110 + 20 + 110 + 55, 42 + 114 + 16 + 11);     // Drive Speed: As It Was
            Assert.Equal(3, Set());
            Click(110 + 20 + 55, 42 + 64 + 16 + 11);            // Drive Sounds: On
            Assert.Equal(2, Set());
            Click(110 + 20 + 110 + 55, 42 + 164 + 16 + 11);     // Hard Drive Speed: As It Was
            Assert.Equal(6, Set());
            Click(110 + 20 + 55, 42 + 114 + 16 + 11);           // Disk and CD Speed: Full Speed
            Assert.Equal(4, Set());
            m.Dispose();
            m = Boot(dir);                                      // a new start: as it was set
            Assert.Equal(4, Set());
            Assert.Equal(0, NovaWord(m, "dock_hide"));
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    // A CD's image (.iso) goes in the CD drive, a drive of its own beside A: Insert Disk on it, an icon CD: on the
    // desktop (under A's when a disk is in that too) and its window; each is taken out by its own icon's Eject
    [Fact]
    public void A_CDs_image_is_put_in_the_CD_drive_beside_drive_A()
    {
        var program = ArchiveWriters.Sample(5000, 6);
        var dir = DriveWith("games.st", ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray())));
        File.WriteAllBytes(Path.Combine(dir, "cd.iso"), ArchiveWriters.Iso(true, ("Read Me.txt", "A CD\r\n"u8.ToArray()), ("Games/Pong, the game.prg", program)));
        var sym = NovaSymbols.Value;
        Machine? m = null;
        try
        {
            m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            int In(int drive) => (short)m.Bus.Read16(0x100000 + (uint)sym["disk_in"] + (uint)drive * 2);
            string FrontPath()
            {
                var front = m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1);
                var at = 0x100000 + (uint)sym["wins"] + front * (uint)sym["W_SIZE"] + (uint)sym["W_PATH"];
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 200;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var blank1 = Pixel(m, 600, 110);                                // (the desktop, where the icons will be)
            var blank2 = Pixel(m, 600, 168);
            // the drive's window: system/, cd.iso, games.st in a row
            Right(220, 90, 240, 90 + 3 + 17 + 8);                           // the CD's image: Insert Disk
            Assert.Equal((0, 1), (In(0), In(1)));
            Assert.Equal("A CD\r\n", File.ReadAllText(Path.Combine(dir, ".disk-cd", "Read Me.txt")));
            Assert.Equal(program, File.ReadAllBytes(Path.Combine(dir, ".disk-cd", "Games", "Pong, the game.prg")));
            Assert.Equal(".disk-cd/", FrontPath());
            Assert.NotEqual(blank1, Pixel(m, 600, 110));                    // its icon: the first place under the drive's
            Assert.Equal(blank2, Pixel(m, 600, 168));
            // a new start: the CD is still in
            m.Dispose();
            m = Boot(dir);
            Assert.Equal((0, 1), (In(0), In(1)));
            foreach (var key in new[] { 0xE3, 0x1A }) m.Input.KeyDown(key);     // Cmd+W: its window away,
            Frames(4);
            foreach (var key in new[] { 0x1A, 0xE3 }) m.Input.KeyUp(key);
            Frames(20);
            Assert.Equal("", FrontPath());                                  // the drive's in front
            Right(304, 90, 324, 90 + 3 + 17 + 8);                           // the disk's image: Insert Disk
            Assert.Equal((1, 1), (In(0), In(1)));
            Assert.Equal(".disk-a/", FrontPath());
            Assert.True(File.Exists(Path.Combine(dir, ".disk-cd", "Read Me.txt")));     // (the CD stays in)
            Assert.NotEqual(blank2, Pixel(m, 600, 168));                    // the CD's icon: now under the disk's
            m.Dispose();
            m = Boot(dir);
            Right(600, 168, 560, 168 + 3 + 17 + 8);                         // the CD's icon: Eject
            Assert.Equal((1, 0), (In(0), In(1)));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-cd")));
            Assert.True(Directory.Exists(Path.Combine(dir, ".disk-a")));
            Right(600, 110, 560, 110 + 3 + 17 + 8);                         // the disk's: Eject
            Assert.Equal((0, 0), (In(0), In(1)));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-a")));
            Frames(10);
            Assert.Equal((blank1, blank2), (Pixel(m, 600, 110), Pixel(m, 600, 168)));
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    private sealed class MadeUpDrive : IRealDrive
    {
        public RealDriveState Now;
        public (byte[] Image, string Name, string Ending)? Image;
        public int Started, Stopped;
        public string? Device() => "Greaseweazle F1, firmware 1.6";
        public void Start(bool list = false) { Started++; Listing = list; }
        public bool Listing;
        public List<(string Path, long Size, DateTime Time, bool IsFolder)>? Listed;
        public Dictionary<string, byte[]> Contents = [];
        public int Fetched, Closed;
        public IReadOnlyList<(string Path, long Size, DateTime Time, bool IsFolder)>? Files() => Listed;
        public byte[]? File(string path, Action<long>? progress = null, CancellationToken stop = default)
        {
            Fetched++;
            return Listed is null ? null : Contents.GetValueOrDefault(path);
        }
        public void Close() { Closed++; Listed = null; }
        public RealDriveState State() => Now;
        public (byte[] Image, string Name, string Ending)? Take() { var image = Image; Image = null; Now = default; return image; }
        public void Stop() { Stopped++; Now = default; }
        public int Watched = -1, News;
        public int Watch(bool on) { Watched = on ? 1 : 0; var news = on ? News : 0; News = 0; return news; }
        public Func<byte[], string, (byte[]? Image, int Reason)>? Layout;     // Keep's, for the test to call as the drive would
        public int Keeps;
        public bool Keep(Func<byte[], string, (byte[]? Image, int Reason)> layout)
        {
            if (Listed is null) return false;
            (Layout, Now) = (layout, new RealDriveState(1, 12, 160, 0, 3, 0));
            Keeps++;
            return true;
        }
        public bool Spoiled { get; set; }
        public byte[]? Writing;
        public int Writes;
        public bool Write(byte[] image)
        {
            if (image.Length is not (1440 * 512 or 1760 * 512 or 2880 * 512)) return false;
            (Writing, Now) = (image, new RealDriveState(1, 0, 160, 0, image.Length == 1760 * 512 ? 1 : 3, 0));
            Writes++;
            return true;
        }
    }

    // A real disk shown in drive A is written to when what is in drive A has been changed: it is asked a moment
    // after the change (Write, or Later: not asked by itself again), its icon's menu has Write Changes to Disk,
    // and it is asked when the disk leaves drive A (Write, Don't Write, Cancel). The host reads the rest of the
    // disk and lays it out anew (the box: read, then written), and drive A then shows the disk as it is. A
    // write-protected disk: said, and it stays shown. Left half written: it leaves drive A, and what was to be on
    // it is kept as an image in Disks. Taken out of its drive with that not written: it stays in drive A, said once
    [Fact]
    public void What_is_changed_on_a_real_disk_shown_is_asked_about_and_written_to_it()
    {
        var program = ArchiveWriters.Sample(30_000, 6);
        var readMe = "Atari ST\r\n"u8.ToArray();
        var st = ArchiveWriters.AtariSt(("README.TXT", readMe), ("GAMES/PONG.PRG", program));
        var dir = DriveWith("note.txt", "hello"u8.ToArray());
        var sym = NovaSymbols.Value;
        Machine? m = null;
        try
        {
            m = Boot(dir);
            var drive = new MadeUpDrive();
            m.Host.RealDrive = drive;
            const int Esc = 0x29, Return = 0x28;
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(0, true); Frames(3);
                m.Input.MouseButton(0, false); Frames(8);
            }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(3); m.Input.KeyUp(code); Frames(20); }
            int In() => (short)m.Bus.Read16(0x100000 + (uint)sym["disk_in"]);
            int Windows() => NovaWord(m, "zcount");
            uint State(int n) => m.Bus.Read32(0x100000 + (uint)sym["rd_state"] + (uint)n * 4);
            string A(string name) => Path.Combine(dir, ".disk-a", name);
            var written = new DateTime(1991, 11, 22, 10, 30, 0);
            void Show(params (string Path, byte[] Data)[] more)                // File → Show Real Disk, and the disk as the drive lists it
            {
                drive.Now = new RealDriveState(1, 0, 0, 0, 0, 0);
                Click(92, 8); Click(140, 311);
                drive.Listed = [("README.TXT", readMe.Length, written, false), ("GAMES", 0, default, true), ("GAMES/PONG.PRG", program.Length, written, false),
                    .. more.Select(f => (f.Path, (long)f.Data.Length, written, false))];
                drive.Contents = new() { ["README.TXT"] = readMe, ["GAMES/PONG.PRG"] = program };
                foreach (var (path, data) in more) drive.Contents[path] = data;
                drive.Now = new RealDriveState(2, 3, 160, 0, 2, 0);
                Frames(40);
            }
            // the disk's icon: Open, Create Image, Write Changes to Disk, Eject
            void WriteChanges() => Right(600, 110, 560, 110 + 3 + 17 * 2 + 8);
            void Eject() => Right(600, 110, 560, 110 + 3 + 17 * 3 + 8);
            bool Asked(int windows)                                         // the question comes by itself, within a few seconds
            {
                for (var n = 0; n < 40 && Windows() == windows; n++) Frames(10);
                return Windows() == windows + 1;
            }

            Show();
            Assert.Equal((1, 1), (In(), NovaWord(m, "rd_real")));
            var windows = Windows();

            // As it is: nothing is asked, and Write Changes to Disk says there is nothing to write
            Frames(300);
            Assert.Equal(windows, Windows());
            WriteChanges();
            Assert.Equal((windows + 1, 0), (Windows(), drive.Keeps));
            Key(Return);
            Assert.Equal(windows, Windows());

            // A file put in drive A: asked, a moment later. Later (Esc): not asked again
            File.WriteAllText(A("NEW.TXT"), "new");
            Assert.True(Asked(windows));
            Key(Esc);
            Assert.Equal((windows, 0, 1), (Windows(), drive.Keeps, NovaWord(m, "rd_later")));
            Frames(300);
            Assert.Equal(windows, Windows());

            // Write Changes to Disk, in the icon's menu: the host's to do. The box: the disk read, then written
            WriteChanges();
            Assert.Equal(1, drive.Keeps);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.Equal((3, 12u, 160u), (NovaWord(m, "cp_real"), State(0), State(1)));
            var reading = m.Screen.ToArray();
            var (now, why) = drive.Layout!(st, ".st");                      // (the drive has read it all: the host lays it out anew)
            Assert.Equal(0, why);
            var laid = Path.Combine(dir, "system", "laid.st");
            File.WriteAllBytes(laid, now!);
            Assert.Equal(new[] { "GAMES/PONG.PRG", "NEW.TXT", "README.TXT" },
                new Nova68.Archives.Archives().List(laid)!.Where(e => !e.IsFolder).Select(e => e.Path).Order());
            File.Delete(laid);
            drive.Now = new RealDriveState(5, 2, 7, 0, 2, 0);
            Frames(5);
            Assert.Equal((2, 2u, 7u), (NovaWord(m, "cp_real"), State(0), State(1)));
            Assert.NotEqual(reading, m.Screen.ToArray());
            // written: said, and drive A shows the disk as it is now (its new file listed, not read yet)
            drive.Listed!.Add(("NEW.TXT", 3, written, false));
            drive.Contents["NEW.TXT"] = "new"u8.ToArray();
            drive.Now = new RealDriveState(4, 7, 7, 0, 2, 0);
            Frames(20);
            Assert.Equal((0, windows + 1), (NovaWord(m, "cp_win"), Windows()));
            Key(Return);
            Assert.Equal((windows, 1, 1, 0), (Windows(), In(), NovaWord(m, "rd_real"), NovaWord(m, "rd_later")));
            Assert.Equal(new byte[3], File.ReadAllBytes(A("NEW.TXT")));
            Frames(300);
            Assert.Equal(windows, Windows());                               // (as the disk is: nothing to ask)

            // A file taken away: asked again. Write (Return), and the disk is write-protected: said; it stays shown,
            // and is not asked about by itself again
            File.Delete(A("README.TXT"));
            Assert.True(Asked(windows));
            Key(Return);
            Assert.Equal(2, drive.Keeps);
            drive.Now = new RealDriveState(3, 0, 0, 0, 2, 6);
            Frames(20);
            Assert.Equal((0, windows + 1), (NovaWord(m, "cp_win"), Windows()));
            Key(Return);
            Assert.Equal((windows, 1, 1), (Windows(), In(), NovaWord(m, "rd_later")));
            Frames(300);
            Assert.Equal(windows, Windows());

            // Eject asks: Cancel (Esc), and it stays. Write (Return), and a track does not read back: the disk is
            // left half written. It leaves drive A, and what was to be on it is an image in Disks
            Eject();
            Assert.Equal((windows + 1, 2), (Windows(), drive.Keeps));
            Key(Esc);
            Assert.Equal((windows, 1), (Windows(), In()));
            Eject();
            Key(Return);
            Assert.Equal(3, drive.Keeps);
            (now, why) = drive.Layout!(st, ".st");
            Assert.Equal(0, why);
            (drive.Spoiled, drive.Now) = (true, new RealDriveState(3, 0, 0, 1, 2, 7));
            Frames(30);
            Assert.Equal(0, In());
            Assert.False(Directory.Exists(A("")));
            Assert.Equal(now, File.ReadAllBytes(Path.Combine(dir, "Disks", "Disk not written.st")));
            Assert.Equal(windows, Windows());                               // (drive A's window closed, a box that says so)
            Key(Return);
            Assert.Equal(windows - 1, Windows());
            drive.Spoiled = false;

            // The drive watched, the disk shown anew and changed, and then taken out of its drive: it stays in drive
            // A, and that is said once. Eject asks still; Don't Write lets it go
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 8);
            Show();
            Assert.Equal((1, 1, windows), (In(), NovaWord(m, "rd_real"), Windows()));
            File.WriteAllText(A("MORE.TXT"), "more");
            drive.News = 2;
            Frames(40);
            Assert.Equal((1, windows + 1, 1), (In(), Windows(), NovaWord(m, "rd_out")));
            Key(Return);
            Assert.Equal(windows, Windows());
            drive.News = 2;
            Frames(300);
            Assert.Equal((1, windows), (In(), Windows()));                  // (not said again, nor asked by itself)
            Eject();
            Assert.Equal(windows + 1, Windows());
            var (askTop, askLeft) = FrontOrigin(m);                         // Don't Write: its second button, where the ROM laid it out
            const uint Second = 0x50000 + 16 + 8;
            Click(askLeft + m.Bus.Read16(Second) + m.Bus.Read16(Second + 4) / 2, askTop + m.Bus.Read16(Second + 2) + m.Bus.Read16(Second + 6) / 2);
            Assert.Equal((0, windows - 1, 3), (In(), Windows(), drive.Keeps));
            Assert.False(Directory.Exists(A("")));
            // … and with nothing changed, a disk taken out is out of drive A at once, as before
            Show();
            drive.News = 2;
            Frames(40);
            Assert.Equal((0, windows - 1), (In(), Windows()));
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    // Write to Real Disk..., in the menu on a disk's image, writes the image to the disk in the host's real drive,
    // and File → Format Real Disk... an empty disk of the kind chosen: all that is on the disk is gone, so it is
    // asked first (Esc: nothing happens). A box tells the track, with Stop; it is said when the disk is written,
    // and what is wrong: a write-protected disk, the writing stopped half way, an image of no disk that is written
    [Fact]
    public void An_image_is_written_to_a_real_disk_and_a_real_disk_formatted_after_a_question()
    {
        var image = BlankDisks.Make(BlankDisks.Pc1440, new DateTime(2027, 1, 1, 12, 0, 0))!;
        ArchiveWriters.Sample(3000, 2).CopyTo(image, 40 * 512);
        var dir = DriveWith("work.img", image);
        File.WriteAllBytes(Path.Combine(dir, "odd.st"), new byte[800 * 1024]);
        var sym = NovaSymbols.Value;
        try
        {
            using var m = Boot(dir);
            var drive = new MadeUpDrive();
            m.Host.RealDrive = drive;
            const int Esc = 0x29, Return = 0x28;
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(0, true); Frames(3);
                m.Input.MouseButton(0, false); Frames(8);
            }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(3); m.Input.KeyUp(code); Frames(20); }
            // the drive's window: system/, odd.st and work.img in a row; an image's menu: Open, Insert Disk, Write to Real Disk...
            void WriteToRealDisk(int x) => Right(x, 90, x + 20, 90 + 3 + 17 * 2 + 8);
            void FormatRealDisk() { Click(92, 8); Click(140, 345); }       // File → Format Real Disk... (its last item)
            int Windows() => NovaWord(m, "zcount");
            uint State(int n) => m.Bus.Read32(0x100000 + (uint)sym["rd_state"] + (uint)n * 4);
            string Asked()
            {
                var b = new List<byte>();
                for (var at = 0x100000 + (uint)sym["rd_text"]; m.Bus.Read8(at) != 0 && b.Count < 300; at++) b.Add(m.Bus.Read8(at));
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var windows = Windows();

            // Asked first: Cancel (Esc), and nothing is begun
            WriteToRealDisk(305);
            Assert.Equal(windows + 1, Windows());
            Assert.Equal("All that is on the disk in the real drive is replaced by what is in work.img. Nothing of what was on the disk can be had back.", Asked());
            Key(Esc);
            Assert.Equal((windows, 0), (Windows(), drive.Writes));

            // Write (Return): the image is the host's to write, a box tells the track, and that it is done
            WriteToRealDisk(305);
            Key(Return);
            Assert.Equal(1, drive.Writes);
            Assert.Equal(image, drive.Writing);
            Assert.Equal(2, NovaWord(m, "cp_real"));
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            var begun = m.Screen.ToArray();
            drive.Now = new RealDriveState(1, 80, 160, 0, 3, 0);
            Frames(5);
            Assert.Equal((80u, 160u, 3u), (State(0), State(1), State(3)));
            Assert.NotEqual(begun, m.Screen.ToArray());
            void Shot(string name)                              // (NOVA_SHOT=a folder: pictures of the boxes, to look at)
            {
                if (Environment.GetEnvironmentVariable("NOVA_SHOT") is { } folder && Directory.Exists(folder))
                    File.WriteAllBytes(Path.Combine(folder, name + ".png"), Png(m.Screen.Select(p => p | 0xFF000000).ToArray(), m.Video.ScreenWidth, m.Video.ScreenHeight));
            }
            Shot("write-1-track");
            drive.Now = new RealDriveState(4, 160, 160, 0, 3, 0);
            Frames(40);
            Assert.Equal((0, 0), (NovaWord(m, "cp_win"), NovaWord(m, "cp_real")));
            Assert.Equal(windows + 1, Windows());               // (the box that says it is written)
            Shot("write-2-written");
            Key(Return);
            Assert.Equal(windows, Windows());

            // A write-protected disk: said in a box
            WriteToRealDisk(305);
            Key(Return);
            drive.Now = new RealDriveState(3, 0, 0, 0, 3, 6);
            Frames(40);
            Assert.Equal((0, windows + 1), (NovaWord(m, "cp_win"), Windows()));
            Shot("write-3-protected");
            Key(Return);
            Assert.Equal(windows, Windows());

            // Stop (Esc) in the box: the host is told, and that the disk is half written is said
            WriteToRealDisk(305);
            Key(Return);
            drive.Now = new RealDriveState(1, 10, 160, 0, 3, 0);
            Frames(5);
            var stopped = drive.Stopped;
            Key(Esc);
            Frames(20);
            Assert.Equal(stopped + 1, drive.Stopped);
            Assert.Equal((0, windows + 1), (NovaWord(m, "cp_win"), Windows()));
            Shot("write-4-stopped");
            Key(Return);
            Assert.Equal(windows, Windows());

            // An image of no disk that is written (800 KB): said, and nothing begun
            var writes = drive.Writes;
            WriteToRealDisk(220);
            Key(Return);
            Frames(20);
            Assert.Equal(writes, drive.Writes);
            Assert.Equal((0, windows + 1), (NovaWord(m, "cp_win"), Windows()));
            Shot("write-5-no-such-disk");
            Key(Return);
            Assert.Equal(windows, Windows());

            // Format Real Disk...: the question's buttons are the kinds (the first a PC's of 1.44 MB), Cancel the last
            FormatRealDisk();
            Assert.Equal(windows + 1, Windows());
            Key(Esc);
            Assert.Equal((windows, writes), (Windows(), drive.Writes));
            FormatRealDisk();
            Key(Return);
            Assert.Equal(writes + 1, drive.Writes);
            Assert.Equal((2880 * 512, (byte)0xF0), (drive.Writing!.Length, drive.Writing[21]));
            Assert.Empty(new Nova68.Archives.Archives().List(WriteTemp(dir, drive.Writing))!);
            drive.Now = new RealDriveState(4, 160, 160, 0, 3, 0);
            Frames(40);
            Key(Return);
            Assert.Equal(windows, Windows());
        }
        finally { Directory.Delete(dir, true); }
    }

    private static string WriteTemp(string dir, byte[] bytes)
    {
        var path = Path.Combine(dir, "system", "written.img");
        File.WriteAllBytes(path, bytes);
        return path;
    }

    // File → Read Real Disk...: the disk in the host's real drive is read in the background, and a box tells how
    // far it is (whose disk, the track, the sectors not read) with Stop; its image is written in the folder Disks,
    // named as the disk is, and put in drive A; sectors that could not be read are told of afterwards; what is
    // wrong (no disk) is said in a box; an .img no larger than a disk goes in drive A, not among the hard disks
    [Fact]
    public void A_real_disk_is_read_into_an_image_and_put_in_drive_A()
    {
        var st = ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray()), ("GAMES/PONG.PRG", ArchiveWriters.Sample(40_000, 6)));
        var dir = DriveWith("note.txt", "hello"u8.ToArray());
        var sym = NovaSymbols.Value;
        Machine? m = null;
        try
        {
            m = Boot(dir);
            var drive = new MadeUpDrive();
            m.Host.RealDrive = drive;
            const int Esc = 0x29, Return = 0x28;
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(0, true); Frames(3);
                m.Input.MouseButton(0, false); Frames(8);
            }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(3); m.Input.KeyUp(code); Frames(8); }
            void ReadRealDisk() { Click(92, 8); Click(140, 328); }        // File → Read Real Disk to an Image...
            int In(int d) => (short)m.Bus.Read16(0x100000 + (uint)sym["disk_in"] + (uint)d * 2);
            uint State(int n) => m.Bus.Read32(0x100000 + (uint)sym["rd_state"] + (uint)n * 4);
            string Front()
            {
                var front = m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1);
                var at = 0x100000 + (uint)sym["wins"] + front * (uint)sym["W_SIZE"] + (uint)sym["W_PATH"];
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 200;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var windows = NovaWord(m, "zcount");

            drive.Now = new RealDriveState(1, 0, 0, 0, 0, 0);               // the disk is looked for
            ReadRealDisk();
            Assert.Equal(1, drive.Started);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));                      // the box
            Assert.Equal(1, NovaWord(m, "cp_real"));
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            var looking = m.Screen.ToArray();
            drive.Now = new RealDriveState(1, 57, 160, 2, 2, 0);            // an Atari ST's, track 57, two sectors not read
            Frames(5);
            Assert.Equal((57u, 160u, 2u, 2u), (State(0), State(1), State(2), State(3)));
            Assert.NotEqual(looking, m.Screen.ToArray());                   // (the box says so)
            Assert.False(Directory.Exists(Path.Combine(dir, "Disks")));
            drive.Image = (st, "GAMES", ".st");                             // read: its image in Disks, and in drive A
            drive.Now = new RealDriveState(2, 160, 160, 2, 2, 0);
            Frames(40);
            Assert.Equal(st, File.ReadAllBytes(Path.Combine(dir, "Disks", "GAMES.st")));
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(0, NovaWord(m, "cp_real"));
            Assert.Equal((1, 0, 0), (In(0), In(1), In(2)));
            Assert.Equal(2, NovaWord(m, "rd_real"));                        // (the real drive's disk, by its image)
            Assert.Equal("Atari ST\r\n", File.ReadAllText(Path.Combine(dir, ".disk-a", "README.TXT")));
            var text = new List<byte>();
            for (var at = 0x100000 + (uint)sym["rd_text"]; m.Bus.Read8(at) != 0; at++) text.Add(m.Bus.Read8(at));
            Assert.StartsWith("2 of the disk's sectors could not be read", System.Text.Encoding.UTF8.GetString([.. text]));
            Assert.Equal(windows + 2, NovaWord(m, "zcount"));               // drive A's window, and the box that tells of them
            Key(Return);
            Frames(20);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));

            // once more: a name of its own beside the first; Stop (Esc) ends the reading, and nothing is written
            drive.Now = new RealDriveState(1, 3, 160, 0, 2, 0);
            ReadRealDisk();
            drive.Image = (st, "GAMES", ".st");
            drive.Now = new RealDriveState(2, 160, 160, 0, 2, 0);
            Frames(40);
            Assert.True(File.Exists(Path.Combine(dir, "Disks", "GAMES 2.st")));
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));               // (every sector read: no box)
            drive.Now = new RealDriveState(1, 3, 160, 0, 3, 0);
            ReadRealDisk();
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            var stopped = drive.Stopped;
            Key(Esc);
            Frames(10);
            Assert.Equal(stopped + 1, drive.Stopped);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(2, Directory.GetFiles(Path.Combine(dir, "Disks")).Length);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));

            // no disk in the drive: said in a box; and where there is no real drive at all
            drive.Now = new RealDriveState(3, 0, 0, 0, 0, 3);
            ReadRealDisk();
            Frames(20);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(windows + 2, NovaWord(m, "zcount"));
            Key(Return);
            Frames(20);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            m.Host.RealDrive = null;
            ReadRealDisk();
            Frames(20);
            Assert.Equal(windows + 2, NovaWord(m, "zcount"));
            Key(Return);
            Frames(20);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));

            // the real drive watched (the Control Panel's Drives): the host is told; a disk put in is shown at once:
            // only its list of files is read, and they are in drive A with their sizes and times, but not their
            // bytes; a file is read from the disk when it is used (here: duplicated); taken out, the disk is out
            // of drive A too
            m.Host.RealDrive = drive;
            Assert.Equal(0, drive.Watched);                                 // (asked of, for the disk in drive A: not watched)
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 8);
            Frames(40);
            Assert.Equal(1, drive.Watched);
            Assert.Equal(1, In(0));                                         // (the disk read before is still there)
            var started = drive.Started;
            drive.Now = new RealDriveState(1, 0, 0, 0, 0, 0);
            drive.News = 1;
            Frames(40);
            Assert.Equal(started + 1, drive.Started);
            Assert.True(drive.Listing);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.Equal(1, NovaWord(m, "rd_list"));
            Assert.Equal(0, In(0));                                         // (drive A is empty while it is looked at)
            var program = ArchiveWriters.Sample(40_000, 6);
            var written = new DateTime(1991, 11, 22, 10, 30, 0);
            drive.Listed = [("README.TXT", 10, written, false), ("GAMES", 0, default, true), ("GAMES/PONG.PRG", program.Length, written, false)];
            drive.Contents = new() { ["README.TXT"] = "Atari ST\r\n"u8.ToArray(), ["GAMES/PONG.PRG"] = program };
            drive.Now = new RealDriveState(2, 3, 160, 0, 2, 0);
            Frames(40);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(1, In(0));
            Assert.Equal(1, NovaWord(m, "rd_real"));
            Assert.Equal(".disk-a/", Front());
            var readme = Path.Combine(dir, ".disk-a", "README.TXT");
            Assert.Equal(new byte[10], File.ReadAllBytes(readme));          // (listed: its size, not its bytes yet)
            Assert.Equal(written, File.GetLastWriteTime(readme));
            Assert.Equal(program.Length, new FileInfo(Path.Combine(dir, ".disk-a", "GAMES", "PONG.PRG")).Length);
            Assert.Equal(0, drive.Fetched);
            Frames(150);                                                    // (its window shown, watched: nothing is read for that)
            Assert.Equal(0, drive.Fetched);
            var shown = 0x100000 + (uint)sym["wins"] + m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1) * (uint)sym["W_SIZE"];
            Assert.Equal(2, m.Bus.Read16(shown + (uint)sym["W_COUNT"]));    // GAMES, README.TXT
            Click(m.Bus.Read16(shown + (uint)sym["W_X"]) + 87 + 84, m.Bus.Read16(shown + (uint)sym["W_Y"]) + 48);
            foreach (var key in new[] { 0xE3, 0x07 }) m.Input.KeyDown(key); // Cmd+D
            Frames(4);
            foreach (var key in new[] { 0x07, 0xE3 }) m.Input.KeyUp(key);
            Frames(60);
            Assert.Equal(1, drive.Fetched);
            Assert.Equal("Atari ST\r\n", File.ReadAllText(readme));
            Assert.Equal(2, Directory.GetFiles(Path.Combine(dir, ".disk-a")).Count(f => File.ReadAllText(f) == "Atari ST\r\n"));
            Assert.Equal(new byte[program.Length], File.ReadAllBytes(Path.Combine(dir, ".disk-a", "GAMES", "PONG.PRG")));
            // (the copy away again: what is changed in a real disk's folder is asked about, which a test of its own looks at)
            foreach (var copy in Directory.GetFiles(Path.Combine(dir, ".disk-a")).Where(f => f != readme && !Path.GetFileName(f).StartsWith('.'))) File.Delete(copy);

            // the icon of a real disk shown has Create Image in its menu: all of the disk is read (the box tells how
            // far it is), its image is in the folder Disks, which is opened, and drive A is as it was
            started = drive.Started;
            var closed = drive.Closed;
            drive.Now = new RealDriveState(1, 3, 160, 0, 2, 0);
            Right(600, 110, 560, 110 + 3 + 17 + 8);                         // the disk's icon: Create Image
            Assert.Equal(started + 1, drive.Started);
            Assert.False(drive.Listing);
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.Equal(0, NovaWord(m, "rd_list"));
            drive.Image = (st, "SHOWN", ".st");
            drive.Now = new RealDriveState(2, 160, 160, 0, 2, 0);
            Frames(40);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(st, File.ReadAllBytes(Path.Combine(dir, "Disks", "SHOWN.st")));
            Assert.Equal((1, 1), (In(0), NovaWord(m, "rd_real")));
            Assert.Equal(closed, drive.Closed);
            Assert.NotNull(drive.Listed);
            Assert.Equal(new byte[program.Length], File.ReadAllBytes(Path.Combine(dir, ".disk-a", "GAMES", "PONG.PRG")));
            Assert.Equal("Disks/", Front());
            foreach (var key in new[] { 0xE3, 0x1A }) m.Input.KeyDown(key);
            Frames(4);
            foreach (var key in new[] { 0x1A, 0xE3 }) m.Input.KeyUp(key);   // (the folder's window closed again)
            Frames(20);
            Assert.Equal(".disk-a/", Front());
            drive.News = 2;
            Frames(40);
            Assert.Equal(0, In(0));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-a")));
            Assert.True(drive.Closed > 0);
            Assert.Equal(windows, NovaWord(m, "zcount"));                   // (its window closed)
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 0);
            Frames(3);
            Assert.Equal(0, drive.Watched);
            // (drive A with a disk again, its window in front, for what follows)
            drive.Now = new RealDriveState(1, 3, 160, 0, 2, 0);
            ReadRealDisk();
            drive.Image = (st, "GAMES", ".st");
            drive.Now = new RealDriveState(2, 160, 160, 0, 2, 0);
            Frames(40);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));

            // a PC's disk as an .img: no larger than a disk, so it goes in drive A (Insert Disk), not among the
            // hard disks (the drive's window now: Disks/, system/, note.txt, pc.img)
            File.WriteAllBytes(Path.Combine(dir, "pc.img"), st);
            foreach (var key in new[] { 0xE3, 0x1A }) m.Input.KeyDown(key);
            Frames(4);
            foreach (var key in new[] { 0x1A, 0xE3 }) m.Input.KeyUp(key);   // (drive A's window closed: the drive's in front)
            Frames(150);                                                    // (and it has seen the new file)
            Right(390, 90, 410, 90 + 3 + 17 + 8);
            Assert.Equal((1, 0, 0), (In(0), In(1), In(2)));
            Assert.Equal(".disk-a/", Front());
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-hd")));
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    // A hard disk's image, as the emulators keep them, is a third drive: Mount Drive on it, an icon HD: on the
    // desktop and its window, its partitions as folders; nothing is heard. One that cannot be read, or that
    // holds more than the drive has room for, is said so in a box and not mounted. A copy from it comes at the
    // hard drive's speed, when that is set to be as it was
    [Fact]
    public void A_hard_disks_image_is_mounted_as_a_third_drive()
    {
        var program = ArchiveWriters.Sample(60_000, 6);
        var work = ArchiveWriters.Adf("Work", true, ("S/Startup-Sequence", "echo hello\n"u8.ToArray()), ("Tools/big", program));
        var large = ArchiveWriters.Sample(400_000, 8);
        var games = ArchiveWriters.Adf("Games", false, ("Pong/pong", large));
        var other = (byte[])games.Clone();
        "PFS\x01"u8.CopyTo(other);
        var dir = DriveWith("amiga.hdf", ArchiveWriters.Rdb(work, games));
        File.WriteAllBytes(Path.Combine(dir, "pfs.hdf"), ArchiveWriters.Rdb(other));
        File.WriteAllBytes(Path.Combine(dir, "st.img"), ArchiveWriters.Mbr((0x06, ArchiveWriters.Fat(16, ("AUTO/XBOOT.PRG", program), ("Read Me First.txt", "Hello\r\n"u8.ToArray())))));
        Directory.CreateDirectory(Path.Combine(dir, "system", "sounds", "disk"));
        File.WriteAllBytes(Path.Combine(dir, "system", "sounds", "disk", "insert.raw"), new byte[22050]);
        var sym = NovaSymbols.Value;
        Machine? m = null;
        try
        {
            m = Boot(dir);
            const int C = 0x06, V = 0x19, W = 0x1A, Return = 0x28;
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(0, true); Frames(3);
                m.Input.MouseButton(0, false); Frames(8);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(3); m.Input.KeyUp(code); Frames(8); }
            void Cmd(int code)
            {
                foreach (var key in new[] { 0xE3, code }) m.Input.KeyDown(key);
                Frames(4);
                foreach (var key in new[] { code, 0xE3 }) m.Input.KeyUp(key);
                Frames(20);
            }
            int In(int drive) => (short)m.Bus.Read16(0x100000 + (uint)sym["disk_in"] + (uint)drive * 2);
            string FrontPath()
            {
                var front = m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1);
                var at = 0x100000 + (uint)sym["wins"] + front * (uint)sym["W_SIZE"] + (uint)sym["W_PATH"];
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 200;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var blank = Pixel(m, 600, 110);                                 // (the desktop, where its icon will be)
            // the drive's window: system/, amiga.hdf, pfs.hdf, st.img in a row; its menu: Open, Mount Drive
            Right(220, 90, 240, 90 + 3 + 17 + 8);
            Assert.Equal((0, 0, 1), (In(0), In(1), In(2)));
            Assert.Equal("echo hello\n", File.ReadAllText(Path.Combine(dir, ".disk-hd", "Work", "S", "Startup-Sequence")));
            Assert.Equal(large, File.ReadAllBytes(Path.Combine(dir, ".disk-hd", "Games", "Pong", "pong")));
            Assert.Equal(".disk-hd/", FrontPath());
            Assert.Equal(0, NovaWord(m, "disk_snd"));                       // (no drive is heard)
            Assert.Equal(0, NovaWord(m, "busy"));
            Assert.NotEqual(blank, Pixel(m, 600, 110));                     // its icon, under the drive's
            // a new start: it is still mounted; a copy from it with the hard drive as slow as it was: its speed
            m.Dispose();
            m = Boot(dir);
            Assert.Equal(1, In(2));
            Assert.Equal(".disk-hd/", FrontPath());                         // its window: Games, Work
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 4);
            var window = 0x100000 + (uint)sym["wins"] + m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1) * (uint)sym["W_SIZE"];
            Click(m.Bus.Read16(window + (uint)sym["W_X"]) + 87, m.Bus.Read16(window + (uint)sym["W_Y"]) + 48);      // Games
            Cmd(C);
            Cmd(W);
            Cmd(V);                                                         // into the drive's own window
            Assert.NotEqual(0, NovaWord(m, "cp_win"));
            Assert.Equal(3, NovaWord(m, "cp_slow"));
            m.Bus.Write8(0x100000 + (uint)sym["disk_set"], 0);
            Click(139 + 1 + 172 + 41, 112 + 22 + 80 + 11);                  // Full Speed
            Frames(10);
            Assert.Equal(0, NovaWord(m, "cp_win"));
            Assert.Equal(large, File.ReadAllBytes(Path.Combine(dir, "Games", "Pong", "pong")));
            // another image mounted in its place: an Atari's, one partition, its files at the top, long names too
            // (the window now: Games/, system/, amiga.hdf and pfs.hdf in a row, st.img under them)
            Right(136, 164, 156, 164 + 3 + 17 + 8);
            Assert.Equal(1, In(2));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-hd", "Work")));
            Assert.Equal(program, File.ReadAllBytes(Path.Combine(dir, ".disk-hd", "AUTO", "XBOOT.PRG")));
            Assert.Equal("Hello\r\n", File.ReadAllText(Path.Combine(dir, ".disk-hd", "Read Me First.txt")));
            Cmd(W);
            // one of a file system that is not read: a box says so, and nothing is mounted
            var windows = NovaWord(m, "zcount");
            Right(390, 90, 410, 90 + 3 + 17 + 8);
            Frames(20);
            Assert.Equal(0, In(2));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-hd")));
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));               // (the box: a window in front)
            Key(Return);
            Frames(20);
            Assert.Equal(windows, NovaWord(m, "zcount"));
            // one that holds more than the drive has room for: a box, and nothing of it unpacked
            m.Host.Archives = new Nova68.Archives.Archives { Free = _ => Nova68.Archives.Archives.Spare + 1000 };
            Right(305, 90, 325, 90 + 3 + 17 + 8);                           // amiga.hdf
            Frames(20);
            Assert.Equal(0, In(2));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-hd")));
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            Key(Return);
            Frames(20);
            m.Host.Archives = new Nova68.Archives.Archives();
            Right(305, 90, 325, 90 + 3 + 17 + 8);
            Assert.Equal(1, In(2));
            Cmd(W);
            // the icon's menu: Open, Eject
            Right(600, 110, 560, 110 + 3 + 17 + 8);
            Assert.Equal(0, In(2));
            Assert.False(Directory.Exists(Path.Combine(dir, ".disk-hd")));
            Assert.True(File.Exists(Path.Combine(dir, "amiga.hdf")));       // (the image is as it was)
            Frames(10);
            Assert.Equal(blank, Pixel(m, 600, 110));
        }
        finally
        {
            m?.Dispose();
            Directory.Delete(dir, true);
        }
    }

    // A click on the name in an Info window edits it there, as in a folder: Return gives the file or the folder
    // the new name, the window says so in its title, and a folder's window goes with it; Esc forgets it
    [Fact]
    public void A_click_on_the_name_in_Info_gives_the_file_another_name()
    {
        var dir = DriveWith("notes.txt", new byte[30]);
        Directory.CreateDirectory(Path.Combine(dir, "letters"));
        File.WriteAllText(Path.Combine(dir, "letters", "one.txt"), "one");
        try
        {
            using var m = Boot(dir);
            var sym = NovaSymbols.Value;
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(2); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(20);
            }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(2); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(12); }
            uint Front()
            {
                var front = m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1);
                return 0x100000 + (uint)sym["wins"] + front * (uint)sym["W_SIZE"];
            }
            string Text(uint at)
            {
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 400;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            string Title() => Text(Front() + (uint)sym["W_PATH"]);
            void OnName()
            {
                var w = Front();
                Assert.Equal((uint)sym["KIND_INFO"], (uint)m.Bus.Read16(w + (uint)sym["W_KIND"]));
                Click((short)m.Bus.Read16(w + (uint)sym["W_X"]) + (int)sym["INFO_TEXT"] + 12,
                      (short)m.Bus.Read16(w + (uint)sym["W_Y"]) + (int)sym["TITLE_H"] + 16);
            }
            // the drive's window: letters/, system/ and notes.txt in a row
            Click(305, 90);
            Keys(0xE3, 0x0C);
            Assert.Equal("notes.txt Info", Title());
            OnName();
            Assert.True(NovaWord(m, "edit_win") >= 0);
            m.Input.Text("memo.md"); Frames(6);
            Keys(0x28);
            Assert.Equal(-1, (short)NovaWord(m, "edit_win"));
            Assert.Equal("memo.md Info", Title());
            Assert.True(File.Exists(Path.Combine(dir, "memo.md")));
            Assert.False(File.Exists(Path.Combine(dir, "notes.txt")));
            OnName();                                                       // again, and Esc: as it was
            m.Input.Text("other"); Frames(6);
            Keys(0x29);
            Assert.Equal("memo.md Info", Title());
            Assert.True(File.Exists(Path.Combine(dir, "memo.md")));
            OnName();                                                       // a name that is taken: a beep, as it was
            m.Input.Text("letters"); Frames(6);
            Keys(0x28);
            Assert.Equal("memo.md Info", Title());
            Assert.True(File.Exists(Path.Combine(dir, "memo.md")));
            Keys(0xE3, 0x1A);

            // a folder, with a window of its own open on it: the window follows it
            Click(136, 90);
            Keys(0xE3, 0x0C);
            Assert.Equal("letters Info", Title());
            OnName();
            m.Input.Text("post"); Frames(6);
            Click(600, 200);                                                // (a click elsewhere keeps the name, too)
            Assert.True(Directory.Exists(Path.Combine(dir, "post")));
            Assert.False(Directory.Exists(Path.Combine(dir, "letters")));
            OnName();                                                       // … and once more, from its new name
            m.Input.Text("mail"); Frames(6);
            Keys(0x28);
            Assert.Equal("mail Info", Title());
            Assert.True(File.Exists(Path.Combine(dir, "mail", "one.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    // Another icon chosen in a folder draws only the icons whose choice changed, not all of them (a hundred icons
    // took several frames): what is on the screen after it is what drawing the whole window gives, and a mark put
    // on the window's picture beside the icons is still there, where drawing it all would have taken it away
    [Fact]
    public void Choosing_another_icon_draws_only_those_that_changed()
    {
        var sym = NovaSymbols.Value;
        var dir = DriveWith("notes.txt", new byte[10]);
        for (var i = 0; i < 60; i++) File.WriteAllText(Path.Combine(dir, $"f{i:000}.txt"), "x");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            var window = 0x100000 + (uint)sym["wins"];                      // the drive's window, the first
            Assert.Equal((uint)sym["KIND_FOLDER"], (uint)m.Bus.Read16(window + (uint)sym["W_KIND"]));
            uint Scroll() => m.Bus.Read32(window + (uint)sym["W_SCROLL"]);
            int Word(string field) => (short)m.Bus.Read16(window + (uint)sym[field]);
            var (screenX, screenY) = (0, 0);
            uint[] Shown()                                                  // (under the menu bar and its clock,
            {                                                               // and without the mark)
                var shown = m.Screen.ToArray();
                shown[screenY * 640 + screenX] = 0;
                return shown[(24 * 640)..];
            }
            // the whole window drawn again: scrolled away and back
            void Again()
            {
                m.Input.Wheel(-2); Frames(20);
                var down = Scroll() != 0 ? -2 : 2;
                if (down == 2) { m.Input.Wheel(2); Frames(20); }
                Assert.NotEqual(0u, Scroll());
                for (var i = 0; i < 6 && Scroll() != 0; i++) { m.Input.Wheel(-down); Frames(20); }
                Assert.Equal(0u, Scroll());
            }
            var markX = 4;                                                  // left of the icons, under the title bar
            var markY = (int)sym["TITLE_H"] + 3;
            var mark = m.Bus.Read32(window + (uint)sym["W_BUF"]) + (uint)(markY * Word("W_W") + markX);
            (screenX, screenY) = (Word("W_X") + markX, Word("W_Y") + markY);
            void Same(Action choose)
            {
                var white = m.Bus.Read8(mark);
                m.Bus.Write8(mark, (byte)(white ^ 1));
                choose(); Frames(40);
                Assert.NotEqual(white, m.Bus.Read8(mark));                  // (only some icons were drawn)
                m.Bus.Write8(mark, white);
                var some = Shown();
                Again();
                Assert.Equal(some, Shown());
            }
            void Click(int x, int y, params int[] held)
            {
                foreach (var key in held) m.Input.KeyDown(key);
                Frames(2);
                m.Input.MouseMove(x, y); Frames(10);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2);
                foreach (var key in held) m.Input.KeyUp(key);
            }
            void Key(int key) { m.Input.KeyDown(key); Frames(2); m.Input.KeyUp(key); }
            Click(305, 152); Frames(400);                                   // (NovaOS keeps its settings after the first
            Same(() => Click(136, 90));                                     // press: system/ is new, the folder read again)
            Assert.Equal(0, Word("W_SEL"));                                 // one …
            Same(() => Click(220, 90));                                     // … another, the first no longer …
            Assert.Equal(1, Word("W_SEL"));
            Same(() => Click(305, 90, 0xE3));                               // … Cmd: one more …
            Same(() => Click(220, 152, 0xE1));                              // … Shift: all to one in the next row …
            Same(() => Click(305, 90, 0xE3));                               // … Cmd on a chosen one: not that one …
            Same(() => Key(0x4F));                                          // … and the arrow: the next one alone
            Same(() => Click(136, 152));
            // as a list: only the rows
            m.Bus.Write16(window + (uint)sym["W_VIEW"], 1);
            Again();
            int Row(int n) => Word("W_Y") + (int)sym["TITLE_H"] + (int)sym["LIST_HEAD"] + n * (int)sym["LIST_ROW"] + 9;
            var x = Word("W_X") + 90;
            Same(() => Click(x, Row(1)));
            Assert.Equal(1, Word("W_SEL"));
            Same(() => Click(x, Row(4)));
            Same(() => Click(x, Row(2), 0xE3));
            Same(() => Click(x, Row(7), 0xE1));
            Same(() => Click(x, Row(5), 0xE3));
            Same(() => Key(0x51));                                          // (the arrow down)
            Assert.Equal(0u, Scroll());
        }
        finally { Directory.Delete(dir, true); }
    }

    // An app that cannot be opened says why, where NovaOS only beeped: one that wants more memory than there is
    // (as a third window of a large app's does) gets a box, "… cannot be opened", and no window
    [Fact]
    public void An_app_there_is_no_room_for_in_memory_says_so_in_a_box()
    {
        var sym = NovaSymbols.Value;
        var app = File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "apps", "player.app"));
        var memory = 28 + (int)sym["APP_MEMORY"];                       // (its header: after the program's 28 bytes)
        Assert.Equal("NAPP", System.Text.Encoding.ASCII.GetString(app, 28, 4));
        (app[memory], app[memory + 1], app[memory + 2], app[memory + 3]) = (0x7F, 0xFF, 0xFF, 0xFF);
        var dir = DriveWith("large.app", app);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            string Text(string name)
            {
                var at = 0x100000 + (uint)sym[name];
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 200;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var before = NovaWord(m, "zcount");
            OpenSecond(m);                                              // large.app, after system/
            Frames(30);
            Assert.Equal(before + 1, NovaWord(m, "zcount"));            // the box: a window of its own
            Assert.Equal("large.app cannot be opened", Text("cannot_title"));
            Assert.Equal(-1, NovaWord(m, "app_opened"));
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(20);     // OK
            Assert.Equal(before, NovaWord(m, "zcount"));
            Assert.Equal(0, NovaWord(m, "cannot_why"));                 // (said once)
        }
        finally { Directory.Delete(dir, true); }
    }

    // Info: the right button's menu on a file or a folder has Info, as File's has, and Cmd+I is its key: a box
    // with its name as the title, then its kind, its size (a folder: how many things are in it), when it was
    // changed and where it is
    [Fact]
    public void Info_tells_what_the_file_or_folder_chosen_is()
    {
        var dir = DriveWith("notes.txt", new byte[3000]);
        Directory.CreateDirectory(Path.Combine(dir, "letters"));
        File.WriteAllText(Path.Combine(dir, "letters", "one.txt"), "one");
        File.SetLastWriteTime(Path.Combine(dir, "notes.txt"), new DateTime(2026, 12, 10, 14, 32, 0));
        try
        {
            using var m = Boot(dir);
            var sym = NovaSymbols.Value;
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(2); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(20);
            }
            string Text(string name)
            {
                var at = 0x100000 + (uint)sym[name];
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 400;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            var windows = NovaWord(m, "zcount");
            bool Asking() => NovaWord(m, "zcount") == windows + 1;     // (a window of its own)

            // the drive's window: letters/, system/ and notes.txt in a row. The right button on notes.txt, let go on
            // the third item of its menu (Open, Open as Text, Info)
            const int File3 = 305, Row = 90;
            m.Input.MouseMove(File3, Row); Frames(2);
            m.Input.MouseButton(1, true); Frames(2);
            m.Input.MouseMove(File3 + 30, Row + 3 + 17 * 2 + 8); Frames(2);
            m.Input.MouseButton(1, false); Frames(20);
            Assert.True(Asking());
            Assert.Equal("notes.txt", Text("name_buf"));
            Assert.Equal("Kind: Text\nSize: 3 KB (3000 bytes)\nModified: 2026-12-10 14:32\nWhere: /", Text("info_text"));
            Keys(0xE3, 0x1A);                                           // Cmd+W closes it
            Assert.False(Asking());

            // a folder, chosen by the arrows, and Cmd+I: how many things are in it
            Keys(0x50); Keys(0x50);                                     // (left twice: letters/)
            Keys(0xE3, 0x0C);
            Assert.True(Asking());
            Assert.Equal("letters", Text("name_buf"));
            Assert.StartsWith("Kind: Folder\nContains: 1 item\nSize: 3 B (1 file)\nModified: ", Text("info_text"));
            Keys(0xE3, 0x1A);
            Keys(0x4F);                                                 // system/: the system, its apps and templates
            Keys(0xE3, 0x0C);
            var inSystem = Directory.GetFileSystemEntries(Path.Combine(dir, "system")).Length;   // (what it holds now: NovaOS keeps files there)
            var allFiles = Directory.GetFiles(Path.Combine(dir, "system"), "*", SearchOption.AllDirectories);
            Assert.Matches($@"^Kind: Folder\nContains: {inSystem} items\nSize: [0-9.]+ [KM]B \({allFiles.Length} files\)\nModified: ", Text("info_text"));
            Keys(0xE3, 0x1A);

            // in a folder: where it is, without the / at its end; a program is not an app
            Keys(0x28);                                                 // system/ opened (Return), in the same window
            Frames(30);
            Keys(0x4F); Keys(0x4F); Keys(0x4F); Keys(0x4F);             // apps/, templates/, novaos.cfg, novaos.n68
            Keys(0xE3, 0x0C);
            Assert.Equal("novaos.n68", Text("name_buf"));
            Assert.StartsWith("Kind: Program\nSize: ", Text("info_text"));
            Assert.EndsWith("\nWhere: /system", Text("info_text"));
            Keys(0xE3, 0x1A);

            // nothing chosen: no box (a beep)
            Keys(0x29);
            m.Input.MouseMove(300, 220); Frames(2);
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
            Keys(0xE3, 0x0C);
            Assert.False(Asking());
        }
        finally { Directory.Delete(dir, true); }
    }

    // Info is a window that stays: several may be open, and Cmd+W closes the one in front. Several files and
    // folders chosen are told about together, and the drive and the Trash have Info in their menus
    [Fact]
    public void Info_stays_open_and_tells_of_several_the_drive_and_the_Trash()
    {
        var dir = DriveWith("notes.txt", new byte[3000]);
        Directory.CreateDirectory(Path.Combine(dir, "letters"));
        File.WriteAllText(Path.Combine(dir, "letters", "one.txt"), "one");
        File.WriteAllText(Path.Combine(dir, "letters", "two.txt"), "two!");
        try
        {
            using var m = Boot(dir);
            var sym = NovaSymbols.Value;
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(2); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(20);
            }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(2); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(12); }
            void Right(int x, int y, int toX, int toY)
            {
                m.Input.MouseMove(x, y); Frames(2);
                m.Input.MouseButton(1, true); Frames(4);
                m.Input.MouseMove(toX, toY); Frames(2);
                m.Input.MouseButton(1, false); Frames(20);
            }
            string Text(string name)
            {
                var at = 0x100000 + (uint)sym[name];
                var b = new List<byte>();
                for (byte c; (c = m.Bus.Read8(at++)) != 0 && b.Count < 400;) b.Add(c);
                return System.Text.Encoding.UTF8.GetString([.. b]);
            }
            int FrontKind()
            {
                var front = m.Bus.Read8(0x100000 + (uint)sym["zorder"] + (uint)NovaWord(m, "zcount") - 1);
                return m.Bus.Read16(0x100000 + (uint)sym["wins"] + front * (uint)sym["W_SIZE"] + (uint)sym["W_KIND"]);
            }
            var windows = NovaWord(m, "zcount");
            var inSystem = Directory.GetFiles(Path.Combine(dir, "system"), "*", SearchOption.AllDirectories).Length;

            // the drive's window: letters/, system/ and notes.txt in a row. The first, then Shift and the last: all three
            const int Folder1 = 136, File3 = 305, Row = 90;
            Click(Folder1, Row);
            m.Input.KeyDown(0xE1); Frames(2);
            Click(File3, Row);
            m.Input.KeyUp(0xE1); Frames(2);
            Keys(0xE3, 0x0C);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            Assert.Equal((int)sym["KIND_INFO"], FrontKind());
            Assert.Equal("3 items", Text("name_buf"));
            Assert.Matches($@"^Kind: 1 file, 2 folders\nSize: [0-9.]+ [KM]B \({inSystem + 3} files\)\nWhere: /$", Text("info_text"));

            // it stays: the folder's window in front again (its title bar), one folder chosen, and Info of it beside the first
            Click(300, 52);
            Click(Folder1, Row);
            Keys(0xE3, 0x0C);
            Assert.Equal(windows + 2, NovaWord(m, "zcount"));
            Assert.Equal("letters", Text("name_buf"));
            Assert.StartsWith("Kind: Folder\nContains: 2 items\nSize: 7 B (2 files)\nModified: ", Text("info_text"));

            // the drive on the desktop: the right button, and the second item of its menu (Open, Info)
            Right(600, 60, 540, 88);
            Assert.Equal(windows + 3, NovaWord(m, "zcount"));
            Assert.Equal("Nova HD", Text("name_buf"));
            Assert.Matches($@"^Kind: Drive\nContains: 3 items\nSize: [0-9.]+ [KM]B \({inSystem + 3} files\)\nFree: [0-9.]+ [KMG]?B of [0-9.]+ [KMG]B$", Text("info_text"));

            // the Trash in the Dock: its menu opens above the pointer (Open, Info | Empty Trash)
            Right(346, 336, 386, 336 - (6 + 17 + 17 + 7 + 17) + 3 + 17 + 8);
            Assert.Equal(windows + 4, NovaWord(m, "zcount"));
            Assert.Equal("Trash", Text("name_buf"));
            Assert.StartsWith("Kind: Trash\nContains: 0 items", Text("info_text"));

            // Cmd+W closes the one in front, one after the other: the three opened last, and the folder's window is
            // in front again, the first Info still behind it
            Keys(0xE3, 0x1A); Keys(0xE3, 0x1A); Keys(0xE3, 0x1A);
            Assert.Equal(windows + 1, NovaWord(m, "zcount"));
            Assert.Equal((int)sym["KIND_FOLDER"], FrontKind());
        }
        finally { Directory.Delete(dir, true); }
    }

    // A picture's Info has its width and height too: of a PNG, an .n68i and one of the Atari ST's, not of a file that only is called one
    [Fact]
    public void Info_tells_how_large_a_picture_is()
    {
        var dir = DriveWith("a.pi1", new byte[32034]);
        File.WriteAllBytes(Path.Combine(dir, "b.png"), Png(new uint[37 * 5], 37, 5));
        File.WriteAllBytes(Path.Combine(dir, "c.n68i"), [.. "N68I"u8, 0, 1, 0, 0, 1, 64, 0, 200, .. new byte[40]]);
        File.WriteAllBytes(Path.Combine(dir, "d.png"), new byte[2000]);
        try
        {
            using var m = Boot(dir);
            var at = 0x100000 + (uint)NovaSymbols.Value["info_text"];
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(2); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(20);
            }
            string Info()
            {
                Keys(0x4F);                                             // (the next one, and Cmd+I)
                Keys(0xE3, 0x0C);
                var text = string.Concat(Enumerable.Range(0, 400).Select(i => (char)m.Bus.Read8(at + (uint)i)).TakeWhile(c => c != 0));
                Keys(0xE3, 0x1A);                                       // (Cmd+W: its window closed)
                return text[..text.IndexOf("\nModified")];
            }
            Assert.StartsWith("Kind: Folder\n", Info());
            Assert.Equal("Kind: Picture\nSize: 32 KB (32034 bytes)\nDimensions: 320 x 200", Info());
            Assert.EndsWith(" B\nDimensions: 37 x 5", Info());
            Assert.Equal("Kind: Picture\nSize: 52 B\nDimensions: 320 x 200", Info());
            Assert.Equal("Kind: Picture\nSize: 2 KB (2000 bytes)", Info());
        }
        finally { Directory.Delete(dir, true); }
    }

    // A menu's items that have nothing to work on are dim, and are not under the pointer: Rename with
    // no file chosen in the folder in front (it beeped), dark once one is; Close Window is dark with
    // a window in front. View ticks the order the folder is in
    [Fact]
    public void A_menus_items_that_cannot_be_chosen_are_dim()
    {
        var dir = DriveWith("x.txt", "x"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(30);
                m.Input.MouseButton(0, true); Frames(3);
                m.Input.MouseButton(0, false); Frames(10);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(3); m.Input.KeyUp(code); Frames(8); }
            int Dark(int item, int lines)                               // the text's dark pixels in File's item
            {
                var n = 0;
                var top = 21 + item * 17 + lines * 7;
                for (var y = top; y < top + 17; y++)
                    for (var x = 95; x < 200; x++)
                        if (Pixel(m, x, y) == 0x181820) n++;
                return n;
            }
            Click(101, 8);                                              // File
            Assert.True(Dark(3, 0) > 20);                               // Close Window: there is one
            Assert.Equal(0, Dark(6, 1));                                // Rename: nothing chosen
            Assert.Equal(0, Dark(5, 1));                                // … nor Info, over it
            Assert.Equal(0, Dark(0, 0));                                // Open
            m.Input.MouseMove(130, 21 + 6 * 17 + 7 + 8); Frames(20);    // the pointer on Rename: not lit
            Assert.Equal(0xFFFFFFu, Pixel(m, 92, 21 + 6 * 17 + 7 + 8));
            m.Input.MouseMove(130, 21 + 3 * 17 + 8); Frames(20);        // on Close Window: lit
            Assert.NotEqual(0xFFFFFFu, Pixel(m, 92, 21 + 3 * 17 + 8));
            Key(0x29);
            Key(0x4F);                                                  // a file chosen
            Click(101, 8);
            Assert.True(Dark(6, 1) > 20);
            Assert.True(Dark(5, 1) > 10);                               // (Info)
            Assert.True(Dark(0, 0) > 10);
        }
        finally { Directory.Delete(dir, true); }
    }

    // A drive with every app, and the files they read beside them (forms, pictures)
    [Fact]
    public void Shut_Down_asks_first_and_closing_the_machines_window_asks_the_same()
    {
        using (var bare = new Machine()) Assert.False(bare.Host.PressPower());     // no program that asks: the host closes it
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(40);
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(20);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(20); }
            const int Return = 0x28, Esc = 0x29;
            int Windows() => NovaWord(m, "zcount");
            var before = Windows();

            // NovaOS → Shut Down... (its last item, under three lines): the question, in a window of its own
            Click(40, 8);
            Click(60, 18 + 3 + 17 * 6 + 7 * 3 + 8);
            Assert.Equal(before + 1, Windows());
            Assert.False(m.Host.PoweredOff);
            Key(Esc);                                           // Cancel: it stays on
            Assert.Equal(before, Windows());
            Assert.False(m.Host.PoweredOff);

            // The machine's window closed is its power button: NovaOS asks for it each frame, so the press is
            // NovaOS's, and it asks the same
            Assert.True(m.Host.PressPower());
            Frames(30);
            Assert.Equal(before + 1, Windows());
            Assert.False(m.Host.PressPower());                  // (closed again with the question unanswered: the host closes it)
            var (top, left) = FrontOrigin(m);
            Click(left + 12, top - 10);                         // the question's close button: Cancel, as Esc
            Assert.Equal(before, Windows());
            Assert.False(m.Host.PoweredOff);

            Assert.True(m.Host.PressPower());                   // answered: the button is NovaOS's again
            Frames(30);
            Assert.Equal(before + 1, Windows());
            Key(Return);                                        // Shut Down, the default: the windows kept, the machine off
            Assert.True(m.Host.PoweredOff);
            Assert.True(File.Exists(Path.Combine(dir, "system", "novaos.cfg")));

            m.Reset();                                          // switched on again: the button the host's until NovaOS asks
            Assert.False(m.Host.PoweredOff);
            Assert.False(m.Host.PressPower());
        }
        finally { Directory.Delete(dir, true); }
    }

    // The keys with Cmd are NovaOS's apps' while it runs, the machine's window's own again while a game does (HOST_POWER's
    // POWER_LEAVE), also in a state gone back to
    [Fact]
    public void The_host_knows_when_NovaOS_runs_and_when_a_game_has_the_machine()
    {
        var dir = DriveWith("game.txt", "x"u8.ToArray());
        try
        {
            Build(Path.Combine(dir, "game.s"), """
                        include "nova68.i"
                        text
                start:  move.l  #$12345678,$200010      ; it runs, until a key is pressed
                .wait:  rom     ROM_WAITVBL
                        tst.l   INP+INP_CHAR
                        beq.s   .wait
                        moveq   #0,d1
                        rom     ROM_EXIT
                """);
            File.Delete(Path.Combine(dir, "game.s"));
            File.Delete(Path.Combine(dir, "game.txt"));
            using var m = Boot(dir, frames: 0);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Assert.False(m.Host.RunsApps);
            Frames(60);
            Assert.True(m.Host.RunsApps);
            var desktop = m.SaveState();
            OpenSecond(m);                                      // game.n68
            Frames(30);
            Assert.Equal(0x12345678u, m.Bus.Read32(0x200010));
            Assert.False(m.Host.RunsApps);
            Assert.False(m.Host.PressPower());                  // (and the power button is the host's at once)
            var game = m.SaveState();
            m.LoadState(desktop);
            Assert.True(m.Host.RunsApps);
            m.LoadState(game);
            Assert.False(m.Host.RunsApps);
            m.Input.Text("x"); Frames(90);                      // ended: NovaOS again
            Assert.True(m.Host.RunsApps);
        }
        finally { Directory.Delete(dir, true); }
    }

    private static string DriveWithApps()
    {
        var dir = DriveWith("x.txt", "x"u8.ToArray());
        var apps = Path.Combine(Root(), "HD", "system", "apps");
        foreach (var f in Directory.GetFiles(apps).Where(f => Path.GetExtension(f) is ".app" or ".form" or ".bin"))
            File.Copy(f, Path.Combine(dir, "system", "apps", Path.GetFileName(f)), true);
        return dir;
    }

    public static TheoryData<string> Apps()
    {
        var data = new TheoryData<string>();
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "apps"), "*.app").Order())
            data.Add(Path.GetFileNameWithoutExtension(f));
        return data;
    }

    // Every app, opened, shows something in its window: under its title there is more than the
    // window's white (most tests read what an app saves, and none saw Write's page stay blank)
    [Theory]
    [MemberData(nameof(Apps))]
    public void An_app_opened_draws_in_its_window(string app)
    {
        var dir = DriveWithApps();
        try
        {
            uint[] desk;
            using (var alone = Boot(dir, frames: 120)) desk = alone.Screen.ToArray();
            using var m = Boot(dir, $"system/apps/{app}.app", frames: 120);
            int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight;
            int left = w, top = h, right = -1, bottom = -1;                 // its window: what is not as without it
            for (var y = 20; y < h; y++)
                for (var x = 0; x < w; x++)
                    if ((m.Screen[y * w + x] & 0xFFFFFF) != (desk[y * w + x] & 0xFFFFFF))
                    {
                        left = Math.Min(left, x); right = Math.Max(right, x);
                        top = Math.Min(top, y); bottom = Math.Max(bottom, y);
                    }
            Assert.True(right - left > 100 && bottom - top > 60, $"{app}: no window ({left}, {top}, {right}, {bottom})");
            var drawn = 0;
            for (var y = top + 26; y < bottom - 6; y++)
                for (var x = left + 3; x < right - 6; x++)
                    if (Pixel(m, x, y) != 0xFFFFFF) drawn++;
            Assert.True(drawn >= 150, $"{app}: {drawn} pixels drawn in its window");
        }
        finally { Directory.Delete(dir, true); }
    }

    // What is typed in an app is seen: the screen is another after it (by more than a cursor)
    [Theory]
    [InlineData("write", "Hello there")]
    [InlineData("editor", "Hello there")]
    [InlineData("calc", "12345")]
    [InlineData("show", "Hello there")]
    [InlineData("todo", "Hello there")]
    [InlineData("terminal", "hello there")]
    [InlineData("calculator", "12345")]
    [InlineData("find", "hello")]
    public void What_is_typed_in_an_app_is_drawn(string app, string text)
    {
        var dir = DriveWithApps();
        try
        {
            using var m = Boot(dir, $"system/apps/{app}.app", frames: 120);
            var before = m.Screen.ToArray();
            m.Input.Text(text);
            for (var i = 0; i < 40; i++) m.RunFrame();
            var after = m.Screen.ToArray();
            var changed = 0;
            for (var i = 0; i < before.Length; i++) if ((before[i] & 0xFFFFFF) != (after[i] & 0xFFFFFF)) changed++;
            Assert.True(changed >= 60, $"{app}: {changed} pixels changed by typing");
        }
        finally { Directory.Delete(dir, true); }
    }

    // A menu's frame goes round at its corners: the corner itself shows what is under it, and no
    // pixel inside the frame does (they did: a dot of the desktop in each corner)
    [Fact]
    public void A_menus_corners_are_its_frames()
    {
        var dir = DriveWith("x.txt", "x"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            m.Input.MouseMove(101, 8); for (var i = 0; i < 30; i++) m.RunFrame();
            m.Input.MouseButton(0, true); for (var i = 0; i < 3; i++) m.RunFrame();
            m.Input.MouseButton(0, false); for (var i = 0; i < 10; i++) m.RunFrame();
            int left = 0, top = 0;                                          // File's menu: its frame's left and top
            for (var x = 60; x < 120 && left == 0; x++) if (Pixel(m, x, 60) == 0xB0B2BE) left = x;
            for (var y = 15; y < 40 && top == 0; y++) if (Pixel(m, left + 60, y) == 0xB0B2BE) top = y;   // (clear of the pointer)
            Assert.True(left > 0 && top > 0);
            Assert.Equal(0xFFFFFFu, Pixel(m, left + 1, top + 2));           // inside the frame: the menu's white
            Assert.Equal(0xFFFFFFu, Pixel(m, left + 2, top + 1));
            Assert.Equal(0xB0B2BEu, Pixel(m, left + 1, top + 1));           // the frame, gone round
            Assert.NotEqual(0xB0B2BEu, Pixel(m, left, top));                // the corner: not the menu's
            Assert.NotEqual(0xFFFFFFu, Pixel(m, left, top));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void NovaOS_is_byte_for_byte_the_program_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "novaos.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "novaos.n68")), r.Output);
    }

    // A drive with NovaOS, its icons, the tracker and the song from Neon Drive in /Music
    private static string TrackerDrive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        var sys = Path.Combine(Root(), "HD", "system");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(sys, f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(sys, "apps", "tracker.app"), Path.Combine(dir, "system", "apps", "tracker.app"));
        Directory.CreateDirectory(Path.Combine(dir, "Music"));
        File.Copy(Path.Combine(Root(), "HD", "examples", "asm", "music", "neon_drive.amostrk"), Path.Combine(dir, "Music", "neon.amostrk"));
        return dir;
    }

    [Theory]
    [InlineData("gallery_asm.app")]
    [InlineData("gallery.app")]
    public void The_gallerys_controls_each_do_what_they_say_in_assembler_and_in_Basic(string app)
    {
        var folder = Path.Combine(Root(), "HD", "examples", "apps", "gallery");
        var dir = DriveWith("gallery.form", File.ReadAllBytes(Path.Combine(folder, "gallery.form")));
        if (app == "gallery.app")                                       // Basic's: built from gallery.bas
        {
            File.Copy(Path.Combine(folder, "gallery.bas"), Path.Combine(dir, "gallery.bas"));
            Assert.Null(Nova68.Basic.ProgramBuilder.Build(Path.Combine(dir, "gallery.bas"), Path.Combine(dir, app), [Path.Combine(Root(), "sdk")]));
        }
        else File.Copy(Path.Combine(folder, app), Path.Combine(dir, app));
        try
        {
            using var m = Boot(dir, app, frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            var (top, left) = TrackerOrigin(m);                         // its contents' top left
            void Click(int x, int y)
            {
                m.Input.MouseMove(left + x, top + y); Frames(20);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4);
            }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4); }
            bool Shows(string text)                                     // the status line's text, in its room
            {
                var ram = m.Bus.Ram;
                var key = System.Text.Encoding.ASCII.GetBytes(text + "\0");
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            Click(324, 41);                                             // the popup: its menu open over the list …
            Click(300, 51 + 1 + 16 + 8);                                // … its second: Banana
            Assert.True(Shows("Fruit: Banana"), "popup");
            Click(260, 62 + 1 + 3 * 16 + 8);                            // the list's fourth row
            Assert.True(Shows("Planet 4: Mars"), "list");
            m.Input.MouseMove(left + 260, top + 80); Frames(4);         // the wheel over it: two down
            m.Input.Wheel(-2); Frames(6);
            Click(260, 62 + 1 + 8);                                     // its first row shown: the third
            Assert.True(Shows("Planet 3: Earth"), "the wheel");
            Click(22, 126 + 36 + 9);                                    // the options' third
            Assert.True(Shows("Colour: Blue"), "options");
            Click(160, 107);                                            // the segments' third
            Assert.True(Shows("Size: Large"), "segments");
            Click(24, 199);                                             // the stepper's <: none below 0
            Assert.True(Shows("Counted to 0"), "stepper <");
            Click(184, 199); Click(184, 199);                           // its > twice
            Assert.True(Shows("Counted to 2"), "stepper >");
            var (filled, empty) = (Pixel(m, left + 208 + 80, top + 200), Pixel(m, left + 208 + 150, top + 200));
            Assert.Equal(filled, empty);                                // the bar at 30 %
            Click(208 + 5 + 83, 179);                                   // the slider at a half
            Assert.True(Shows("Volume: 50%"), "slider");
            Assert.NotEqual(Pixel(m, left + 208 + 80, top + 200), Pixel(m, left + 208 + 150, top + 200));   // the bar too
            Click(122, 73);                                             // the box ticked
            Assert.True(Shows("Loud"), "box");
            Click(100, 41);                                             // the field typed into, then Return
            m.Input.Text("Ada"); Frames(6);
            Key(0x28);
            Assert.True(Shows("HELLO, ADA!"), "field and button");
            Click(324, 41);                                             // the popup open again …
            Click(324, 41);                                             // … and closed: its menu gone
            Assert.True(Shows("HELLO, ADA!"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_example_apps_are_the_ones_their_sources_build()
    {
        foreach (var name in new[] { "pages", "notes", "counter", "greeter", "wave", "sketch" })
        {
            var example = Path.Combine(Root(), "HD", "examples", "apps", name);
            var made = Path.Combine(Path.GetTempPath(), $"nova68-{name}-{Guid.NewGuid():N}.app");
            try
            {
                Assert.Null(Nova68.Basic.ProgramBuilder.Build(Path.Combine(example, name + ".bas"), made, [Path.Combine(Root(), "sdk")]));
                Assert.Equal(File.ReadAllBytes(Path.Combine(example, name + ".app")), File.ReadAllBytes(made));
            }
            finally { File.Delete(made); }
        }
        var folder = Path.Combine(Root(), "HD", "examples", "apps", "gallery");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        foreach (var (where, name) in new[] { ("gallery", "gallery_asm"), ("notes", "notes_asm") })
        {
            var source = Path.Combine(Root(), "HD", "examples", "apps", where, name + ".s");
            var asm = M68kAssembler.AssembleFile(source, options);
            Assert.True(asm.Success, string.Join("\n", asm.Errors));
            Assert.Equal(File.ReadAllBytes(Path.ChangeExtension(source, ".app")), asm.Output);
        }
        var built = Path.Combine(Path.GetTempPath(), $"nova68-gallery-{Guid.NewGuid():N}.app");
        try
        {
            Assert.Null(Nova68.Basic.ProgramBuilder.Build(Path.Combine(folder, "gallery.bas"), built, [Path.Combine(Root(), "sdk")]));
            Assert.Equal(File.ReadAllBytes(Path.Combine(folder, "gallery.app")), File.ReadAllBytes(built));
        }
        finally { File.Delete(built); }
    }

    [Fact]
    public void A_Basic_app_shows_its_other_forms_with_FORM_each_keeping_its_values_the_window_their_size()
    {
        var folder = Path.Combine(Root(), "HD", "examples", "apps", "pages");
        var dir = DriveWith("pages.bas", File.ReadAllBytes(Path.Combine(folder, "pages.bas")));
        foreach (var form in new[] { "pages.form", "converter.form", "dice.form" })
            File.Copy(Path.Combine(folder, form), Path.Combine(dir, form));
        Assert.Null(Nova68.Basic.ProgramBuilder.Build(Path.Combine(dir, "pages.bas"), Path.Combine(dir, "pages.app"), [Path.Combine(Root(), "sdk")]));
        try
        {
            using var m = Boot(dir, "pages.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                var (top, left) = TrackerOrigin(m);
                m.Input.MouseMove(left + x, top + y); Frames(20);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            }
            (int W, int H) Size()                                       // the window in front's contents
            {
                var sym = NovaSymbols.Value;
                uint At(string name) => 0x100000 + (uint)sym[name];
                var front = m.Bus.Read8(At("zorder") + m.Bus.Read16(At("zcount")) - 1u);
                var w = At("wins") + front * (uint)sym["W_SIZE"];
                return (m.Bus.Read16(w + (uint)sym["W_W"]) - 2, m.Bus.Read16(w + (uint)sym["W_H"]) - (int)sym["TITLE_H"] - 1);
            }
            bool Shows(string text)
            {
                var ram = m.Bus.Ram;
                var key = System.Text.Encoding.ASCII.GetBytes(text + "\0");
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            Assert.Equal((240, 132), Size());                           // the menu
            Click(66, 48);                                              // Converter: its form, the window its size
            Assert.Equal((280, 120), Size());
            Click(130, 25);                                             // its field typed into
            m.Input.Text("100"); Frames(6);
            Assert.True(Shows("100 C is 212 F"), "converted");
            Click(232, 95);                                             // Back: the menu again, told where it was
            Assert.Equal((240, 132), Size());
            Assert.True(Shows("Last used: converter.form"), "FORM$");
            Click(66, 48);                                              // the converter again: its field as it was
            Click(130, 25);
            m.Input.Text("0"); Frames(6);
            Assert.True(Shows("1000 C is 1832 F"), "kept");
            Click(232, 95);
            Click(174, 48);                                             // Dice: rolled, and the menu's label told
            Assert.Equal((220, 200), Size());
            Click(60, 26);
            Assert.True(Shows("1 rolls of the dice"), "another form's control");
            Click(168, 173);                                            // its Back: the same PROC
            Assert.Equal((240, 132), Size());
            Assert.True(Shows("Last used: dice.form"), "shared Back");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Basic_apps_PROC_Draw_draws_on_its_window_under_its_form_again_at_FORM_REDRAW()
    {
        var folder = Path.Combine(Root(), "HD", "examples", "apps", "wave");
        var dir = DriveWith("wave.bas", File.ReadAllBytes(Path.Combine(folder, "wave.bas")));
        File.Copy(Path.Combine(folder, "wave.form"), Path.Combine(dir, "wave.form"));
        Assert.Null(Nova68.Basic.ProgramBuilder.Build(Path.Combine(dir, "wave.bas"), Path.Combine(dir, "wave.app"), [Path.Combine(Root(), "sdk")]));
        try
        {
            using var m = Boot(dir, "wave.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            var (top, left) = TrackerOrigin(m);
            void Click(int x, int y)
            {
                m.Input.MouseMove(left + x, top + y); Frames(20);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            }
            uint[] Picture() => [.. Enumerable.Range(8, 160).SelectMany(y => Enumerable.Range(8, 304).Select(x => Pixel(m, left + x, top + y)))];
            var ground = Pixel(m, left + 12, top + 164);                // PROC Draw's background, not NovaOS's white
            Assert.NotEqual(0xFFFFFFu, ground);
            Assert.Equal(ground, Pixel(m, left + 300, top + 30));
            Assert.Equal(0xFFFFFFu, Pixel(m, left + 4, top + 100));     // outside what it drew: white
            Assert.NotEqual(0xFFFFFFu, Pixel(m, left + 7, top + 100));  // its box's edge
            var sine = Picture();
            Assert.Contains(sine, p => p != ground && p != 0xFFFFFF);   // the wave, the grid
            bool Low() => Enumerable.Range(146, 10).Any(y => Pixel(m, left + 10, top + y) != ground);
            Assert.False(Low());                                        // a sine starts in the middle …
            Click(156, 191);                                            // Saw: drawn again
            var saw = Picture();
            Assert.NotEqual(sine, saw);
            Assert.True(Low());                                         // … a saw at the bottom
            Click(212, 191);                                            // the grid off
            Assert.NotEqual(saw, Picture());
            var still = Picture();
            Frames(10);
            Assert.Equal(still, Picture());                             // nothing moves …
            Click(258, 191);                                            // … until Moving: PROC Tick's FORM REDRAW
            var moving = Picture();
            Frames(10);
            Assert.NotEqual(moving, Picture());
            Assert.NotEqual(0xFFFFFFu, Pixel(m, left + 18, top + 239)); // the form drawn after it: its slider
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Controllers_shows_what_is_held_ticks_off_what_works_and_tells_of_a_stick_that_stays_off_its_middle()
    {
        var dir = DriveWith("readme.txt", "x"u8.ToArray());
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "controllers.app"), Path.Combine(dir, "controllers.app"));
        try
        {
            using var m = Boot(dir, "controllers.app", frames: 120);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            var app = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "controllers.s"), new Nova68.Assembler.AssemblerOptions { IncludePaths = { Path.Combine(Root(), "sdk") } });
            Assert.True(app.Success, string.Join("\n", app.Errors));
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "controllers.app")), app.Output);        // (built from what it is here)
            var sym = NovaSymbols.Value;
            int Field(uint w, string f) => (short)m.Bus.Read16(w + (uint)sym[f]);
            var (top, left) = (0, 0);
            for (var i = 0u; i < (uint)sym["MAX_WIN"]; i++)
            {
                var w = 0x100000 + (uint)sym["wins"] + i * (uint)sym["W_SIZE"];
                if (Field(w, "W_FLAGS") != 0 && Field(w, "W_KIND") == sym["KIND_APP"])
                    (top, left) = (Field(w, "W_Y") + (int)sym["TITLE_H"], Field(w, "W_X") + 1);
            }
            int V(string name) => (int)app.Symbols[name];
            uint At(int x, int y) => Pixel(m, left + x, top + y);
            uint Pic(int x, int y) => At(V("PIC_X") + x, V("PIC_Y") + y);
            void Click(int x, int y)
            {
                m.Input.MouseMove(left + x, top + y); Frames(8);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(8);
            }
            void Held(int pad, ushort buttons = 0, short lx = 0, short ly = 0, short rx = 0, short ry = 0, short lt = 0, short rt = 0) { m.Input.SetPad(pad, true, buttons, lx, ly, rx, ry, lt, rt); Frames(5); }
            int V2(int x, int y) { var c = At(x, y); return (int)(c >> 8 & 255); }

            // the second is there and the first is not: it is the one shown, with a light in its segment
            Held(1);
            const uint Lamp = 0x34C759;
            Assert.Equal(Lamp, At(10 + 44 + 34 + 2, 7 + 7 + 2));
            Assert.NotEqual(Lamp, At(10 + 34 + 2, 7 + 7 + 2));
            var dark = Pic(231 - 6, 72);
            Held(1, Nova68.Core.InputDevice.PadB);
            var lit = Pic(231 - 6, 72);
            Assert.True((lit >> 16 & 255) > 180 && (lit & 255) < 120 && lit != dark, $"B lit red: {lit:X6}, was {dark:X6}");
            Held(1);
            Assert.Equal(dark, Pic(231 - 6, 72));                         // let go: dark again, with a tick
            var tick = Pic(236, 81);
            Assert.True((tick >> 8 & 255) > (tick >> 16 & 255) + 60, $"a green tick: {tick:X6}");

            Held(1, lt: 16384);                                           // half pulled: half its bar
            Assert.True(V2(10 + 6, V("BAR_Y") + 50) > 150 && V2(10 + 6, V("BAR_Y") + 10) < 100);
            Held(1, lx: 32767, ly: 0);                                    // the stick to the right: its cap moves, that way is green
            Assert.Equal(Lamp, At(10 + 54, V("PLOT_Y") + 28));
            Assert.NotEqual(Lamp, At(10 + 1, V("PLOT_Y") + 28));

            // all of it, one by one, and round with both sticks: it says so
            for (var b = 0; b < 14; b++) { Held(1, (ushort)(1 << b)); Held(1); }
            Held(1, lt: 32767); Held(1, rt: 32767);
            for (var a = 0; a <= 32; a++) { short x = (short)(32700 * Math.Cos(a * Math.PI / 16)), y = (short)(32700 * Math.Sin(a * Math.PI / 16)); Held(1, 0, x, y, x, y); }
            Held(1);
            bool Words(uint colour, int y) => Enumerable.Range(10, 200).Any(x => Enumerable.Range(y, 10).Any(j => At(x, j) == colour));
            const uint Well = 0x208C3C, Wrong = 0xC43A34;
            Assert.True(Words(Well, V("FOOT_Y") + 20), "Everything works.");
            Held(1, lx: 6000); Frames(150);                               // let go, but not back in the middle
            Assert.True(Words(Wrong, V("FOOT_Y") + 20), "the left stick does not come back");
            Held(1);
            Assert.False(Words(Wrong, V("FOOT_Y") + 20));

            Click(452 - 40, 17);                                          // Start Over
            Assert.False(Words(Well, V("FOOT_Y") + 20));
            Click(10 + 6, V("KEYS_Y") + 6);                               // the keyboard plays controller 1: off, and back when the window closes
            Assert.Equal(0u, m.Bus.Read16(0xFF04000A) & 1u);
            m.Input.SetPad(1, false); Frames(10);
            Assert.True(m.Bus.Read32(0xFF000018) > 0);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_mixer_shows_each_strips_level_on_its_LEDs_and_its_faders_and_buttons_set_the_chips_mixer()
    {
        var dir = DriveWith("readme.txt", "x"u8.ToArray());
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "mixer.app"), Path.Combine(dir, "mixer.app"));
        try
        {
            var m = Boot(dir, "mixer.app", frames: 120);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            uint Fixed(double x) => (uint)(int)Math.Round(x * 65536);
            uint Mix(uint reg) => m.Audio.Read(Nova68.Core.Audio.GlobalBase + reg, 4);
            uint Strip(int n, uint field) => Nova68.Core.Audio.GMixStrip + (uint)n * Nova68.Core.Audio.MixStripSize + field;
            // voice 1 plays a loud square, the others nothing
            void Set(uint reg, double v) => m.Audio.Write(reg, Fixed(v), 4);
            m.Audio.Write(Nova68.Core.Audio.VWave, (uint)Nova68.Core.Audio.Wave.Square, 4);
            Set(Nova68.Core.Audio.VPitch, 57); Set(Nova68.Core.Audio.VAttack, 0); Set(Nova68.Core.Audio.VDecay, 0);
            Set(Nova68.Core.Audio.VSustain, 100); Set(Nova68.Core.Audio.VVolume, 60);
            m.Audio.Write(Nova68.Core.Audio.VCmd, Nova68.Core.Audio.CmdKeyOn, 4);
            Frames(10);
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            int Field(uint w, string f) => (short)m.Bus.Read16(w + (uint)sym[f]);
            var (top, left) = (0, 0);
            for (var i = 0u; i < (uint)sym["MAX_WIN"]; i++)                // the mixer's window: its contents' top left
            {
                var w = At("wins") + i * (uint)sym["W_SIZE"];
                if (Field(w, "W_FLAGS") != 0 && Field(w, "W_KIND") == sym["KIND_APP"])
                    (top, left) = (Field(w, "W_Y") + (int)sym["TITLE_H"], Field(w, "W_X") + 1);
            }
            const int Fy = 68, Fh = 150, Green = 0x34C759;
            void Click(int x, int y, int frames = 6)
            {
                m.Input.MouseMove(left + x, top + y); Frames(10);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(frames);
            }
            // a strip's lowest LED (slot k: x = 8 + k·24), lit green or not
            bool Lit(int slot) => Pixel(m, left + 8 + slot * 24 + 18, top + Fy + Fh - 10 + 4) == Green;
            Assert.True(Lit(0), "voice 1's LEDs");
            Assert.False(Lit(1), "voice 2's: nothing");
            Assert.Equal(Green, (int)Pixel(m, left + 552 + 28, top + Fy + Fh - 6));     // the master's left side

            Click(8 + 8, Fy + Fh - 4);                                   // voice 1's fader to the bottom
            Assert.Equal(0u, Mix(Strip(0, Nova68.Core.Audio.MixGain)));
            Frames(60);
            Assert.False(Lit(0), "after its fader: nothing comes through");
            Click(8 + 8, Fy + 40);                                       // a little way down: less than all, more than nothing
            var some = Mix(Strip(0, Nova68.Core.Audio.MixGain));
            Assert.InRange(some, Fixed(30), Fixed(90));
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            Assert.Equal(Fixed(100), Mix(Strip(0, Nova68.Core.Audio.MixGain)));        // a double-click: at the top

            Click(8 + 24 + 5, 54);                                       // voice 2's M, voice 1's S
            Assert.Equal(Nova68.Core.Audio.MixMuted, Mix(Strip(1, Nova68.Core.Audio.MixFlags)));
            Click(8 + 16, 54);
            Assert.Equal(Nova68.Core.Audio.MixSolo, Mix(Strip(0, Nova68.Core.Audio.MixFlags)));
            Click(8 + 56 + 20, 16);                                      // 17–32: voice 17's strip where voice 1's was
            Click(8 + 5, 54);
            Assert.Equal(Nova68.Core.Audio.MixMuted, Mix(Strip(16, Nova68.Core.Audio.MixFlags)));
            Click(552 + 5, 54);                                          // the master's M
            Assert.Equal(Nova68.Core.Audio.MixMuted, Mix(Nova68.Core.Audio.GMixMasterFlags));
            Click(600 - 8 - 30, 16);                                     // Reset: all at the top, none muted or solo
            Assert.Equal(0u, Mix(Nova68.Core.Audio.GMixMasterFlags));
            Assert.Equal(0u, Mix(Strip(0, Nova68.Core.Audio.MixFlags)) | Mix(Strip(1, Nova68.Core.Audio.MixFlags)) | Mix(Strip(16, Nova68.Core.Audio.MixFlags)));

            // The speaker in the menu bar: its menu's slider at its left end is nothing, Mute mutes
            var volX = (short)m.Bus.Read16(0x100000 + (uint)sym["vol_x"]);
            m.Input.MouseMove(volX + 8, 9); Frames(10);
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            var menuLeft = (short)m.Bus.Read16(0x100000 + (uint)sym["menu_left"]);
            var menuTop = (short)m.Bus.Read16(0x100000 + (uint)sym["menu_top"]);
            m.Input.MouseMove(menuLeft + 10, menuTop + 3 + 8); Frames(10);
            m.Input.MouseButton(0, true); Frames(2);
            Assert.Equal(0u, Mix(Nova68.Core.Audio.GMixMaster));
            m.Input.MouseMove(menuLeft + 300, menuTop + 3 + 8); Frames(4);          // dragged past its right end: all
            m.Input.MouseButton(0, false); Frames(6);
            Assert.Equal(Fixed(100), Mix(Nova68.Core.Audio.GMixMaster));
            m.Input.MouseMove(menuLeft + 20, menuTop + 3 + 17 + 7 + 8); Frames(10);   // Mute (after the slider and a line)
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            Assert.Equal(Nova68.Core.Audio.MixMuted, Mix(Nova68.Core.Audio.GMixMasterFlags));

            // Kept in novaos.cfg, and there again when NovaOS starts next time
            m.Audio.Write(Nova68.Core.Audio.GlobalBase + Strip(5, Nova68.Core.Audio.MixGain), Fixed(25), 4);
            Frames(80);
            Assert.Equal("NOSA"u8.ToArray(), File.ReadAllBytes(Path.Combine(dir, "system", "novaos.cfg"))[..4]);
            m.Dispose();
            m = Boot(dir, frames: 90);
            Assert.Equal(Fixed(25), Mix(Strip(5, Nova68.Core.Audio.MixGain)));
            Assert.Equal(Nova68.Core.Audio.MixMuted, Mix(Nova68.Core.Audio.GMixMasterFlags));
            m.Dispose();
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("notes.app", 1)]                                        // Basic's: About the first free number
    [InlineData("notes_asm.app", 2)]                                    // the assembler's: its own numbers
    public void An_apps_forms_open_in_windows_of_their_own_a_dialog_keeping_the_others_waiting(string app, int about)
    {
        var folder = Path.Combine(Root(), "HD", "examples", "apps", "notes");
        var dir = DriveWith("notes.bas", File.ReadAllBytes(Path.Combine(folder, "notes.bas")));
        foreach (var form in new[] { "notes.form", "note.form", "about.form" })
            File.Copy(Path.Combine(folder, form), Path.Combine(dir, form));
        if (app == "notes.app")
            Assert.Null(Nova68.Basic.ProgramBuilder.Build(Path.Combine(dir, "notes.bas"), Path.Combine(dir, app), [Path.Combine(Root(), "sdk")]));
        else File.Copy(Path.Combine(folder, app), Path.Combine(dir, app));
        try
        {
            using var m = Boot(dir, app, frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            int Field(uint w, string f) => (short)m.Bus.Read16(w + (uint)sym[f]);
            // the app's window D4 = n: its contents' top left and size (null: not open)
            (int Top, int Left, int W, int H)? Window(int n)
            {
                for (var i = 0u; i < (uint)sym["MAX_WIN"]; i++)
                {
                    var w = At("wins") + i * (uint)sym["W_SIZE"];
                    if (Field(w, "W_FLAGS") != 0 && Field(w, "W_KIND") == sym["KIND_APP"] && Field(w, "W_SUB") == n)
                        return (Field(w, "W_Y") + (int)sym["TITLE_H"], Field(w, "W_X") + 1, Field(w, "W_W") - 2, Field(w, "W_H") - (int)sym["TITLE_H"] - 1);
                }
                return null;
            }
            int Front()                                                 // the window in front: its number in the app
            {
                var front = m.Bus.Read8(At("zorder") + m.Bus.Read16(At("zcount")) - 1u);
                return Field(At("wins") + front * (uint)sym["W_SIZE"], "W_SUB");
            }
            void Click(int n, int x, int y)
            {
                var (top, left, _, _) = Window(n)!.Value;
                m.Input.MouseMove(left + x, top + y); Frames(20);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            }
            bool Shows(string text)
            {
                var ram = m.Bus.Ram;
                var key = System.Text.Encoding.ASCII.GetBytes(text + "\0");
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            Assert.Null(Window(1));
            Click(0, 66, 152);                                          // New Note…: the dialog, in front
            Assert.Equal((280, 104), (Window(1)!.Value.W, Window(1)!.Value.H));
            Assert.Equal(1, Front());
            Click(0, 100, 60);                                          // the first window waits: the dialog stays in front
            Assert.Equal(1, Front());
            Click(1, 110, 25);                                          // its field typed into, then Return: added, closed
            m.Input.Text("Milk"); Frames(6);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(8);
            Assert.Null(Window(1));
            Assert.True(Shows("1 notes"), "the first window's label, from the dialog's PROC");
            Assert.True(Shows("Milk"), "the list's item");
            Click(0, 156, 152);                                         // About: beside it
            Assert.Equal((250, 100), (Window(about)!.Value.W, Window(about)!.Value.H));
            Click(0, 100, 16);                                          // not a dialog: the first in front again (above it)
            Assert.Equal(0, Front());
            Click(0, 156, 152);                                         // About again: the same window in front again
            Assert.Equal(about, Front());
            Click(about, 198, 74);                                      // its Close
            Assert.Null(Window(about));
            Assert.NotNull(Window(0));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_folders_list_is_ordered_by_name_size_or_date_as_its_header_is_pressed_again_the_other_way()
    {
        var dir = DriveWith("a.txt", new byte[10]);
        File.WriteAllBytes(Path.Combine(dir, "big.bin"), new byte[5000]);
        File.WriteAllBytes(Path.Combine(dir, "mid.bin"), new byte[500]);
        Directory.CreateDirectory(Path.Combine(dir, "old"));
        File.SetLastWriteTime(Path.Combine(dir, "big.bin"), new DateTime(2025, 1, 1));
        File.SetLastWriteTime(Path.Combine(dir, "a.txt"), new DateTime(2026, 1, 1));
        File.SetLastWriteTime(Path.Combine(dir, "mid.bin"), new DateTime(2026, 6, 1));
        Directory.SetLastWriteTime(Path.Combine(dir, "old"), new DateTime(2020, 1, 1));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            uint Front() => At("wins") + m.Bus.Read8(At("zorder") + m.Bus.Read16(At("zcount")) - 1u) * (uint)sym["W_SIZE"];
            int Field(string f) => (short)m.Bus.Read16(Front() + (uint)sym[f]);
            string Names()
            {
                var ent = m.Bus.Read32(Front() + (uint)sym["W_ENT"]);
                return string.Join(" ", Enumerable.Range(0, Field("W_COUNT")).Select(i =>
                    System.Text.Encoding.ASCII.GetString(m.Bus.Ram, (int)ent + i * 64 + 8, 48).Split('\0')[0]));
            }
            var view = m.Bus.Read16(At("menu_x") + 4 * 2);              // View → as List
            int Item(int n) => (int)sym["MENU_H"] + 3 + n * 17 + (n >= 2 ? 7 : 0) + 8;
            Click(view + 4, 8);
            Click(view + 20, Item(1));
            Assert.Equal(1, Field("W_VIEW"));
            Assert.Equal("old/ system/ a.txt big.bin mid.bin", Names());
            int Header(string column) => (short)m.Bus.Read16(At(column));
            var y = Field("W_Y") + (int)sym["TITLE_H"] + 8;
            Click(Field("W_X") + Header("list_size") - 10, y);          // Size: the largest first (the folders by name)
            Assert.Equal("old/ system/ big.bin mid.bin a.txt", Names());
            Click(Field("W_X") + Header("list_size") - 10, y);          // again: the other way round
            Assert.Equal("system/ old/ a.txt mid.bin big.bin", Names());
            Click(Field("W_X") + Header("list_date") + 10, y);          // Modified: the newest first, the folders too
            Assert.Equal("system/ old/ mid.bin a.txt big.bin", Names());
            Click(Field("W_X") + 60, y);                                // Name …
            Assert.Equal("old/ system/ a.txt big.bin mid.bin", Names());
            Click(Field("W_X") + 60, y);                                // … and Z first
            Assert.Equal("system/ old/ mid.bin big.bin a.txt", Names());
            Click(view + 4, 8);                                         // View → by Size: the right way round
            Click(view + 20, Item(3));
            Assert.Equal("old/ system/ big.bin mid.bin a.txt", Names());
            Click(view + 4, 8);                                         // View → Reverse Order
            Click(view + 20, Item(5));
            Assert.Equal("system/ old/ a.txt mid.bin big.bin", Names());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_file_far_down_with_a_long_name_opens_and_a_folder_too_far_down_is_not_opened_as_another()
    {
        // Paths were copied without a limit: 126 bytes of folder and 55 of name into 130
        var dir = DriveWith("z.txt", "z"u8.ToArray());
        string A(char c) => new(c, 40);
        var third = Path.Combine(dir, A('a'), A('b'), A('c'));
        Directory.CreateDirectory(Path.Combine(third, A('d')));
        var name = new string('e', 90) + ".txt";                    // (and one longer than a program has room for)
        File.WriteAllText(Path.Combine(third, name), "far down");
        try
        {
            using var m = Boot(dir);
            void Key(int code) { m.Input.KeyDown(code); for (var i = 0; i < 2; i++) m.RunFrame(); m.Input.KeyUp(code); for (var i = 0; i < 6; i++) m.RunFrame(); }
            var sym = NovaSymbols.Value;
            uint Front() => 0x100000 + (uint)sym["wins"] + m.Bus.Read8(0x100000 + (uint)sym["zorder"] + m.Bus.Read16(0x100000 + (uint)sym["zcount"]) - 1u) * (uint)sym["W_SIZE"];
            string Text(uint at) => System.Text.Encoding.UTF8.GetString(m.Bus.Ram.AsSpan((int)at, 256)).Split('\0')[0];
            for (var level = 0; level < 3; level++) { Key(0x4F); Key(0x28); }
            var folder = $"{A('a')}/{A('b')}/{A('c')}/";
            Assert.Equal(folder, Text(Front() + (uint)sym["W_PATH"]));
            Key(0x4F); Key(0x28);                                   // the fourth: too long for a window, it stays
            Assert.Equal(folder, Text(Front() + (uint)sym["W_PATH"]));
            Key(0x4F); Key(0x28);                                   // the file: in the editor, its whole path
            for (var i = 0; i < 60; i++) m.RunFrame();
            Assert.Equal("system/apps/editor.app", Text(Front() + (uint)sym["W_PATH"]));
            Assert.Equal($"/{folder}{HostInterface.ShortName(name)}", Text(0x100000 + (uint)sym["doc_path"]));
            Assert.Contains("far down", System.Text.Encoding.Latin1.GetString(m.Bus.Ram));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData(1920, 1080, false, 640, 360)]
    [InlineData(2000, 1000, false, 720, 360)]
    [InlineData(640, 900, false, 640, 900)]
    [InlineData(2048, 5, true, 0, 0)]                               // (as high as the screen it would be 147,456 wide: more than a word)
    [InlineData(3, 2000, true, 0, 0)]
    [InlineData(100, 100, true, 0, 0)]
    public void The_desktops_picture_covers_the_screen_or_is_tiled_whatever_its_shape(int width, int height, bool tiled, int w, int h)
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        try
        {
            using var m = Boot(dir);
            var sym = NovaSymbols.Value;
            uint At(string name) => 0x100000 + (uint)sym[name];
            m.Bus.Write16(At("desk_pw"), (ushort)width);
            m.Bus.Write16(At("desk_ph"), (ushort)height);
            const uint stay = 0x800;                                // cover_size called, coming back to a bra to itself
            m.Bus.Write16(stay, 0x60FE);
            var sp = m.Cpu[CpuRegister.SP] - 4;
            m.Bus.Write32(sp, stay);
            m.Cpu[CpuRegister.SP] = sp;
            m.Cpu[CpuRegister.PC] = At("cover_size");           // (it waits for the next frame: there it goes on)
            m.RunFrame(); m.RunFrame();
            Assert.Equal(stay, m.Cpu[CpuRegister.PC]);
            Assert.Equal(tiled ? 1 : 0, NovaWord(m, "desk_tiled"));
            if (!tiled) Assert.Equal((w, h), (NovaWord(m, "cov_w"), NovaWord(m, "cov_h")));
        }
        finally { Directory.Delete(dir, true); }
    }

    // NovaOS's symbols (its window table and the like), as its source has them
    private static readonly Lazy<IReadOnlyDictionary<string, long>> NovaSymbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "novaos.s"), options).Symbols;
    });

    // The window in front's contents' top left, from NovaOS's window table
    internal static (int Top, int Left) FrontOrigin(Machine m) => TrackerOrigin(m);

    // A word of NovaOS's (its variable of that name)
    internal static int NovaWord(Machine m, string name) => (short)m.Bus.Read16(0x100000 + (uint)NovaSymbols.Value[name]);

    // Apps → the kind's submenu (its place among those there) → its app (its place in it)
    private static void AppsMenu(Machine m, int kind, int app)
    {
        void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
        void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(30); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(8); }
        var sym = NovaSymbols.Value;
        uint At(string name) => 0x100000 + (uint)sym[name];
        Click(250, 8);
        m.Input.MouseMove(270, 18 + 3 + kind * 17 + 8); Frames(20);
        int left = (short)m.Bus.Read16(At("sub_left")), top = (short)m.Bus.Read16(At("sub_top"));
        Click(left + 30, top + 3 + app * 17 + 8);
    }

    private static (int Top, int Left) TrackerOrigin(Machine m)
    {
        var sym = NovaSymbols.Value;
        uint At(string name) => 0x100000 + (uint)sym[name];
        var front = m.Bus.Read8(At("zorder") + m.Bus.Read16(At("zcount")) - 1u);
        var w = At("wins") + front * (uint)sym["W_SIZE"];
        int Field(string f) => (short)m.Bus.Read16(w + (uint)sym[f]);
        return (Field("W_Y") + (int)sym["TITLE_H"], Field("W_X") + 1);
    }

    // The tracker's song in the machine's memory (the image, "N68T" version 1)
    private static int TrackerImage(Machine m)
    {
        var ram = m.Bus.Ram;
        for (var i = 0x100000; i < ram.Length - 6; i += 2)
            if (ram[i] == 'N' && ram[i + 1] == '6' && ram[i + 2] == '8' && ram[i + 3] == 'T' && ram[i + 4] == 0 && ram[i + 5] == 1)
                return i;
        return -1;
    }

    [Fact]
    public void The_tracker_opens_a_song_and_saves_the_notes_typed_with_its_instruments_as_they_were()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            const int Cmd = 0xE3, Alt = 0xE2, Return = 0x28, Down = 0x51, Right = 0x4F, Z = 0x1D, Q = 0x14, A = 0x04, Four = 0x21;
            Keys(Cmd, 0x12);                                    // Cmd+O: the sheet; Music, then neon.amostrk
            m.Input.Char('M'); Frames(4); Keys(Return); Frames(10);
            m.Input.Char('n'); Frames(4); Keys(Return); Frames(20);
            Keys(Down); Keys(Down);                             // row 2: C-3 with the first instrument
            Keys(Z);
            Keys(Q);                                            // row 3: C-4
            Keys(Right); Keys(Right); Keys(Right);              // the volume's high digit, row 4: 40, then 4 again
            Keys(Four);
            Keys(Right); Keys(Right); Keys(A);                  // the effect: A, its value 04 … row 6
            Keys(Alt, 0x16);                                    // Alt+S: saved
            Frames(10);
            var before = Nova68.Music.TrackerSong.Load(Path.Combine(Root(), "HD", "examples", "asm", "music", "neon_drive.amostrk"));
            var after = Nova68.Music.TrackerSong.Load(Path.Combine(dir, "Music", "neon.amostrk"));
            var p = after.Patterns[after.Order[0]];
            Assert.Equal(new Nova68.Music.TrackerCell(48, 1, '\0', 0, -1, '\0', 0), p[2, 0]);
            Assert.Equal(60, p[3, 0].Note);
            Assert.Equal(0x40, p[4, 0].Volume);
            Assert.Equal('A', p[5, 0].Effect);
            Assert.Equal(before.Order, after.Order);
            Assert.Equal(System.Text.Json.JsonSerializer.Serialize(before.Instruments), System.Text.Json.JsonSerializer.Serialize(after.Instruments));
            for (var r = 6; r < p.GetLength(0); r++)                // the rest of the pattern as it was
                Assert.Equal(before.Patterns[before.Order[0]][r, 0], p[r, 0]);
            Assert.Equal(Nova68.Music.SongFiles.ToN68s(Path.Combine(dir, "Music", "neon.amostrk")),
                File.ReadAllBytes(Path.Combine(dir, "Music", "neon.n68s")));   // and for programs, beside it
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_tracker_opens_a_module_plays_it_and_saves_it_as_a_tracker_song_with_its_samples_beside_it()
    {
        var dir = TrackerDrive();
        var module = Path.Combine(dir, "Music", "Test Song.MOD");
        File.WriteAllBytes(module, Modules.Mod());
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            const int Cmd = 0xE3, Alt = 0xE2, Return = 0x28, Esc = 0x29;
            Keys(Cmd, 0x12);                                    // Cmd+O: the sheet shows modules too
            m.Input.Char('M'); Frames(4); Keys(Return); Frames(10);
            m.Input.Char('T'); Frames(4); Keys(Return); Frames(20);
            var image = TrackerImage(m);
            Assert.True(image > 0);
            var cell = m.Bus.Ram.AsSpan(image + 0x2800, 5).ToArray();
            Assert.Equal(new byte[] { 60, 1, 0xFF, (byte)'C', 0x20 }, cell);   // C-4 (ProTracker's C-2), its sample, C20

            Keys(Return);                                       // played: its square heard
            var peak = 0f;
            for (var i = 0; i < 20; i++) { m.RunFrame(); foreach (var x in m.Audio.FrameSamples) peak = Math.Max(peak, Math.Abs(x)); }
            Assert.True(peak > 0.02f, $"peak {peak}");
            Keys(Esc);

            var bytes = File.ReadAllBytes(module);
            Keys(Alt, 0x16);                                    // Alt+S: as a tracker song, named after it
            Frames(10);
            Keys(Return);
            Frames(20);
            Assert.Equal(bytes, File.ReadAllBytes(module));     // the module as it was
            var song = Path.Combine(dir, "Music", "Test Song.amostrk");
            Assert.True(File.Exists(song));
            Assert.True(File.Exists(Path.Combine(dir, "Music", "Samples", "Test Song", "01 square.wav")));
            Assert.Equal(Nova68.Music.SongFiles.ToN68s(module), Nova68.Music.SongFiles.ToN68s(song));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_tracker_follows_the_song_as_it_plays_with_Edit_on_until_F4_lets_it_go()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            const int Cmd = 0xE3, Return = 0x28, F4 = 0x3D;
            Keys(Cmd, 0x12);                                    // Neon Drive, Edit on as it opens
            m.Input.Char('M'); Frames(4); Keys(Return); Frames(10);
            m.Input.Char('n'); Frames(4); Keys(Return); Frames(20);
            bool Lit() => Enumerable.Range(0, m.Video.ScreenHeight).Any(y => Pixel(m, 300, y) == 0x208C3C);
            Keys(Return);                                       // played: its row lit, in sight all the way
            for (var i = 0; i < 12; i++)
            {
                Frames(100);
                Assert.True(Lit(), $"the row playing in sight after {(i + 1) * 100} frames");
            }
            Keys(F4);                                           // let go: the song goes on out of sight
            var seen = 0;
            for (var i = 0; i < 40; i++) { Frames(10); if (Lit()) seen++; }
            Assert.True(seen < 40, "the row playing out of sight at times");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_notes_are_undone_and_redone_and_the_song_plays_its_row_lit()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            const int Cmd = 0xE3, Shift = 0xE1, Z = 0x1D, X = 0x1B, Return = 0x28, Esc = 0x29;
            var image = TrackerImage(m);
            Assert.True(image > 0);
            int Note(int row) => m.Bus.Ram[image + 0x2800 + row * 256];
            Keys(Z); Keys(X);                                   // C-3, D-3 in rows 0 and 1
            Assert.Equal((48, 50), (Note(0), Note(1)));
            Keys(Cmd, Z);                                       // undone: D-3, then C-3
            Assert.Equal((48, 0), (Note(0), Note(1)));
            Keys(Cmd, Z);
            Assert.Equal((0, 0), (Note(0), Note(1)));
            Keys(Cmd, Shift, Z);                                // redone
            Assert.Equal((48, 0), (Note(0), Note(1)));
            Keys(Cmd, Shift, Z);
            Assert.Equal((48, 50), (Note(0), Note(1)));
            Keys(Return);                                       // the song: its row lit green as it goes
            Frames(40);
            bool Lit() => Enumerable.Range(0, m.Video.ScreenHeight).Any(y => Pixel(m, 300, y) == 0x208C3C);
            Assert.True(Lit());
            Keys(Esc);
            Frames(4);
            Assert.False(Lit());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_tracker_mutes_a_channel_puts_a_note_typed_into_the_pattern_playing_and_makes_an_instrument()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(3);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4);
            }
            const int Shift = 0xE1, Return = 0x28, Esc = 0x29, Z = 0x1D, F3 = 0x3C, Right = 0x4F;
            // the window's contents: the order list's dark ground is 50 under their top
            var (top, left) = TrackerOrigin(m);
            var image = TrackerImage(m);
            var song = image + 0x1102800;                       // what is heard, after the image
            uint Song32(int at) => m.Bus.Read32((uint)(song + at));

            Keys(0x3D);                                         // F4: not following, the cursor stays in row 0
            Keys(Shift, Return);                                // the pattern, again and again
            Frames(10);
            Assert.NotEqual(0, m.Bus.Read8(0x1004));            // (the ROM's player: playing)
            Click(left + 53 + 30 + 84 + 4, top + 56);           // channel 2's number: muted
            Assert.Equal(2u, m.Bus.Read32(0x104C));
            Keys(Z);                                            // C-3 in row 0 as it plays: into the song heard
            Frames(2);
            var cells = (int)Song32((int)Song32(0x18)) + 2;
            Assert.Equal(48, m.Bus.Ram[song + cells]);
            Keys(Esc);                                          // stopped: all heard again
            Assert.Equal(0u, m.Bus.Read32(0x104C));

            Keys(F3);                                           // the instrument's page: none yet; New Instrument
            Click(left + 596 - 44 - 10 + 22, top + 50 + 15);
            Assert.Equal(1, m.Bus.Read16((uint)(image + 16)));
            Keys(Right);                                        // its wave: Pulse to Square
            var rest = System.Text.Encoding.UTF8.GetString(m.Bus.Ram, image + 0x1002800, 4000);
            Assert.Contains("\"Wave\":\"Square\"", rest);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_instrument_changed_while_its_note_plays_is_put_into_the_song_without_starting_it_again()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            const int Shift = 0xE1, Return = 0x28, Up = 0x52, Down = 0x51, Right = 0x4F, Z = 0x1D, F3 = 0x3C;
            var (top, left) = TrackerOrigin(m);
            var image = TrackerImage(m);
            var song = image + 0x1102800;
            Keys(F3);                                           // an instrument, then a note of it in row 0
            m.Input.MouseMove(left + 596 - 44 - 10 + 22, top + 65); Frames(3);
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4);
            Keys(F3);
            Keys(Z);
            Keys(Up);
            Keys(Shift, Return);                                // the pattern plays: the note held
            Frames(30);
            uint Ticks() => m.Bus.Read32(0x1100 + 68);          // the ROM's channel 0: ticks since its note
            var before = Ticks();
            Assert.True(before > 0);
            Keys(F3);                                           // its volume: 30 % to 31 %
            Keys(Down);
            Keys(Right);
            Frames(2);
            Assert.True(Ticks() > before);                      // the note still sounding: not started again
            var inst = (int)m.Bus.Read32((uint)(song + 0x1C));
            Assert.Equal(0.31, BitConverter.Int64BitsToDouble((long)m.Bus.Read32((uint)(song + inst + 4)) << 32
                                                              | m.Bus.Read32((uint)(song + inst + 8))), 6);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_speed_is_heard_as_it_plays_its_channels_added_and_an_instrument_named()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(3);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(4);
            }
            const int Shift = 0xE1, Return = 0x28, Backspace = 0x2A, F3 = 0x3C;
            var (top, left) = TrackerOrigin(m);
            var image = TrackerImage(m);
            Keys(Shift, Return);                                // the pattern plays
            Frames(20);
            var row = m.Bus.Read16(0x1024);                     // (the ROM's player: the row heard)
            Click(left + 250 + 87 - 7, top + 15);               // Speed's >: 7, heard at once
            Assert.Equal(7, m.Bus.Read16(0x1016));
            Assert.Equal(7, m.Bus.Read16((uint)(image + 8)));
            Assert.NotEqual(0, m.Bus.Read8(0x1004));            // still playing, on from where it was
            Assert.True(m.Bus.Read16(0x1024) >= row);
            Click(left + 515 + 71 - 7, top + 15);               // the channels' >: 5
            Assert.Equal(5, m.Bus.Read16((uint)(image + 6)));

            Keys(F3);                                           // an instrument, named Lead in its field
            Click(left + 596 - 44 - 10 + 22, top + 65);
            Click(left + 52 + 30 + 40, top + 65);
            for (var i = 0; i < 12; i++) Keys(Backspace);       // ("Instrument 1" out)
            foreach (var c in "Lead") { m.Input.Char(c); Frames(3); }
            Keys(Return);
            Assert.Equal("Lead\0", System.Text.Encoding.UTF8.GetString(m.Bus.Ram, image + 0x600, 5));

            Keys(0x2B);                                         // Tab: its LFO 1: moving the pitch, 10 cents deep
            Keys(0x4F);
            Keys(0x51); Keys(0x51);
            Keys(Shift, 0x4F);
            var block = new byte[Nova68.Music.TrackFiles.InstBlock];
            var length = (int)(0x1002800 + m.Bus.Read32((uint)(image + 20)));
            new Nova68.Music.TrackFiles().GetInstrument(m.Bus.Ram.AsSpan(image, length), 1, block);
            Assert.Equal((1, 10), (block[64] << 8 | block[65], block[68] << 8 | block[69]));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_instrument_gets_envelopes_drawn_with_points_and_a_table()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            void Press(int x, int y, int key = 0)
            {
                m.Input.MouseMove(x, y); Frames(3);
                if (key != 0) m.Input.KeyDown(key);
                m.Input.MouseButton(0, true); Frames(2);
            }
            void Release(int key = 0)
            {
                m.Input.MouseButton(0, false); Frames(4);
                if (key != 0) m.Input.KeyUp(key);
                Frames(2);
            }
            const int Cmd = 0xE3, Alt = 0xE2, Shift = 0xE1, Return = 0x28, Right = 0x4F, Down = 0x51, Tab = 0x2B,
                F3 = 0x3C, Insert = 0x49;
            Keys(Cmd, 0x12);                                    // neon.amostrk opened
            m.Input.Char('M'); Frames(4); Keys(Return); Frames(10);
            m.Input.Char('n'); Frames(4); Keys(Return); Frames(20);
            var (top, left) = TrackerOrigin(m);
            var image = TrackerImage(m);
            var block = new byte[Nova68.Music.TrackFiles.InstBlock];
            int Get(int at)
            {
                var length = (int)(0x1002800 + m.Bus.Read32((uint)(image + 20)));
                new Nova68.Music.TrackFiles().GetInstrument(m.Bus.Ram.AsSpan(image, length), 1, block);
                return (short)(block[at] << 8 | block[at + 1]);
            }
            const int Env = 128, Pan = 240, Points = 10;

            // Its envelope drawn with points: made from its ADSR (0, 1, 9, 11 at tempo 112), the sustain on the third
            Keys(F3);
            Keys(Tab); Keys(Tab); Keys(Tab); Keys(Tab);
            Keys(Right);
            Assert.Equal((1, 4, 2), (Get(Env), Get(Env + 2), Get(Env + 4)));
            Assert.Equal((1, 9, 11), (Get(Env + Points + 4), Get(Env + Points + 8), Get(Env + Points + 12)));
            // A point put in at tick 5 (the graph 32 ticks across, from x 232 of 354), dragged down, then taken away
            int gx = left + 232, gy = top + 78;
            Press(gx + 55, gy + 20); Release();
            Assert.Equal((5, 5, 3), (Get(Env + 2), Get(Env + Points + 8), Get(Env + 4)));
            var level = Get(Env + Points + 10);
            Assert.InRange(level, 40, 60);
            Press(gx + 55, gy + 20);
            for (var y = 20; y <= 60; y += 10) { m.Input.MouseMove(gx + 55, gy + y); Frames(2); }
            Release();
            Assert.Equal(5, Get(Env + Points + 8));
            Assert.InRange(Get(Env + Points + 10), 10, level - 15);
            Press(gx + 55, gy + 60, Alt); Release(Alt);
            Assert.Equal((4, 9, 2), (Get(Env + 2), Get(Env + Points + 8), Get(Env + 4)));

            Keys(Tab); Keys(Right);                             // its pan envelope: from the middle, right, left and back
            Assert.Equal((1, 4, 0, 3), (Get(Pan), Get(Pan + 2), Get(Pan + 6), Get(Pan + 8)));

            Keys(Tab);                                          // its table: two steps, the first a noise an octave up
            Keys(Insert); Keys(Insert);
            Keys(Down); Keys(Down); Keys(Down);
            for (var i = 0; i < 6; i++) Keys(Right);
            Keys(Down); Keys(Shift, Right);
            Keys(Alt, 0x16);                                    // Alt+S: saved
            Frames(10);
            var inst = Nova68.Music.TrackerSong.Load(Path.Combine(dir, "Music", "neon.amostrk")).Instruments[0];
            Assert.Equal(["NOISE +12", "0"], inst.Table);
            Assert.Equal(4, inst.Envelope!.Count);
            Assert.Equal(2, inst.EnvelopeSustain);
            Assert.Equal(4, inst.PanEnvelope!.Count);
            Assert.True(File.Exists(Path.Combine(dir, "Music", "neon.n68s")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_instrument_is_given_a_sample_from_the_drive_and_its_loop()
    {
        var dir = TrackerDrive();
        try
        {
            TrackFilesTests.WriteWav(Path.Combine(dir, "Music", "ramp.wav"), 4000, 22050);
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(4);
            }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(3);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            }
            const int Cmd = 0xE3, Alt = 0xE2, Return = 0x28, Tab = 0x2B, F3 = 0x3C;
            Keys(Cmd, 0x12);                                    // neon.amostrk opened
            m.Input.Char('M'); Frames(4); Keys(Return); Frames(10);
            m.Input.Char('n'); Frames(4); Keys(Return); Frames(20);
            var (top, left) = TrackerOrigin(m);
            var image = TrackerImage(m);
            var block = new byte[Nova68.Music.TrackFiles.InstBlock];
            void Get()
            {
                var length = (int)(0x1002800 + m.Bus.Read32((uint)(image + 20)));
                new Nova68.Music.TrackFiles().GetInstrument(m.Bus.Ram.AsSpan(image, length), 1, block,
                    Path.Combine(dir, "Music"), dir);
            }
            int Word(int at) => (short)(block[at] << 8 | block[at + 1]);

            Keys(F3);                                           // its sample's page: Choose…, ramp.wav in the sheet
            for (var i = 0; i < 7; i++) Keys(Tab);
            Click(left + 62 + 50, top + 50 + 28 + 51 + 2 + 10);
            m.Input.Char('r'); Frames(4); Keys(Return); Frames(10);
            Get();
            Assert.Equal("/Music/ramp.wav", System.Text.Encoding.UTF8.GetString(block, 1024, 15));
            Assert.Equal((6, 4000), (Word(0), (int)System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(block.AsSpan(1160))));

            // Its loop: from a quarter (the start, the nearer end) to three quarters (the end, dragged)
            int gx = left + 232, gy = top + 78 + 30, w = 353;
            Click(gx + w / 4, gy);
            m.Input.MouseMove(gx + w - 2, gy); Frames(3);
            m.Input.MouseButton(0, true); Frames(2);
            for (var k = 1; k <= 5; k++) { m.Input.MouseMove(gx + w - 2 - (w / 4 - 2) * k / 5, gy); Frames(2); }
            m.Input.MouseButton(0, false); Frames(6);
            Get();
            Assert.InRange(Word(1154), 245, 255);
            Assert.InRange(Word(1156), 745, 755);

            Keys(Alt, 0x16);                                    // Alt+S: saved
            Frames(10);
            var inst = Nova68.Music.TrackerSong.Load(Path.Combine(dir, "Music", "neon.amostrk")).Instruments[0];
            Assert.Equal(("Sample", "Music/ramp.wav"), (inst.Wave, inst.Sample));
            Assert.InRange(inst.LoopStart, 980, 1020);
            Assert.InRange(inst.LoopEnd, 2980, 3020);
        }
        finally { Directory.Delete(dir, true); }
    }

    // The tracker as it runs: its variables by their names, its windows clicked and keyed
    private sealed class TrackerApp
    {
        public readonly Machine M;
        private readonly uint _text;
        private static readonly Lazy<AssemblyResult> App = new(() =>
        {
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "tracker.s"), options);
        });

        public TrackerApp(Machine m)
        {
            M = m;
            var ram = m.Bus.Ram;                                    // (where it runs: the one with a window's size, not the file read)
            for (var i = 0x100000; i < ram.Length - 64 && _text == 0; i += 2)
                if (ram[i] == 'N' && ram[i + 1] == 'A' && ram[i + 2] == 'P' && ram[i + 3] == 'P' && m.Bus.Read16((uint)i + 8) == 596
                    && m.Bus.Read16((uint)(i + App.Value.Symbols["win_w"])) >= 500) _text = (uint)i;
            Assert.NotEqual(0u, _text);
        }

        public int Symbol(string name) => (int)App.Value.Symbols[name];
        public uint At(string name) => _text + (uint)Symbol(name);
        public int W(string name) => (short)M.Bus.Read16(At(name));
        // A window's own (MX_…) and its line or groove (TMB_…): 0 303 Line, 1 Drum Groove
        public int Own(int window, string field) => (short)M.Bus.Read16(At("mctx") + (uint)(window * Symbol("MX_SIZE") + Symbol(field)));
        public uint Block(int window) => At("mctx") + (uint)(window * Symbol("MX_SIZE") + Symbol("MX_BLOCK"));
        public string Text(uint at) { var b = new List<byte>(); while (M.Bus.Read8(at) is var c and not 0) { b.Add((byte)c); at++; } return System.Text.Encoding.UTF8.GetString(b.ToArray()); }
        public string Name(int window) => Text(Block(window) + 8);
        public uint Image => M.Bus.Read32(At("image"));
        public (int Note, int Instrument, char Effect) Cell(int pattern, int row, int channel)
        {
            var at = Image + 0x2800 + (uint)(pattern * 0x10000 + row * 256 + channel * 8);
            return (M.Bus.Read8(at), M.Bus.Read8(at + 1), (char)M.Bus.Read8(at + 3));
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Key(params int[] codes)
        {
            foreach (var c in codes) { M.Input.KeyDown(c); Frames(1); }
            Frames(2);
            foreach (var c in codes.Reverse()) M.Input.KeyUp(c);
            Frames(4);
        }
        public void Click(int x, int y) => Drag(x, y, x, y);
        public void Drag(int x, int y, int x2, int y2)
        {
            var (top, left) = TrackerOrigin(M);
            M.Input.MouseMove(left + x, top + y); Frames(4);
            M.Input.MouseButton(0, true); Frames(3);
            for (var k = 1; k <= 10 && (x, y) != (x2, y2); k++) { M.Input.MouseMove(left + x + (x2 - x) * k / 10, top + y + (y2 - y) * k / 10); Frames(2); }
            M.Input.MouseButton(0, false); Frames(5);
        }
        public void RightClick(int x, int y)
        {
            var (top, left) = TrackerOrigin(M);
            M.Input.MouseMove(left + x, top + y); Frames(4);
            M.Input.MouseButton(1, true); Frames(3); M.Input.MouseButton(1, false); Frames(5);
        }
        // Its menu: the item at that height on the screen
        public void Menu(int y)
        {
            M.Input.MouseMove(310, 9); Frames(5); M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(8);
            M.Input.MouseMove(330, y); Frames(5); M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(15);
        }
        public const int Line = 214, Drums = 230, Effects = 264;
    }

    // The Arrange page (F9): its clips at 79 + 40 a position, 61 + 11 a channel; its roll's rows 8 wide, its keys 6 high
    [Fact]
    public void The_trackers_Arrange_page_chooses_clips_and_puts_moves_stretches_and_takes_away_notes()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int F9 = 0x42, F3 = 0x3C, Cmd = 0xE3, Alt = 0xE2, Shift = 0xE1, Z = 0x1D, A = 0x04, Delete = 0x4C, Right = 0x4F, Down = 0x51;
            t.Key(F9);
            Assert.Equal((2, 4, 64, 8), (t.W("view"), t.W("ar_lanes"), t.W("ar_rows"), t.W("ar_rw")));
            t.Click(79 + 10, 61 + 11 + 5);                                  // the clip of the second channel
            Assert.Equal((0, 1), (t.W("pos"), t.W("chan")));
            int X(int row) => 79 + row * 8 + 2;
            int Y(int note) => t.W("ar_ry") + 11 + (t.W("rl_high") - note) * 6 + 3;
            int Note(int row) => t.Cell(0, row, 1).Note;
            string Notes() => string.Join(" ", Enumerable.Range(0, 64).Where(r => Note(r) != 0).Select(r => $"{r}:{Note(r)}"));

            t.Click(X(8), Y(56));                                           // an empty place: a note of four rows
            Assert.Equal("8:56 12:255", Notes());
            Assert.Equal(1, t.Cell(0, 8, 1).Instrument);
            t.Drag(X(20), Y(52), X(25), Y(52));                             // dragged on: as long as that
            Assert.Equal("8:56 12:255 20:52 26:255", Notes());
            t.Drag(X(8), Y(56), X(10), Y(60));                              // by its body: moved, with its length
            Assert.Equal("10:60 14:255 20:52 26:255", Notes());
            t.Drag(X(13) + 4, Y(60), X(16), Y(60));                         // by its end: longer
            Assert.Equal("10:60 17:255 20:52 26:255", Notes());
            t.Key(Cmd, Z);                                                  // each drag a step to undo
            Assert.Equal("10:60 14:255 20:52 26:255", Notes());
            t.Key(Cmd, Z);
            Assert.Equal("8:56 12:255 20:52 26:255", Notes());
            t.Drag(X(8), Y(56), X(18), Y(56));                              // over another's beginning: the pattern's one note at a time
            Assert.Equal("18:56 22:255", Notes());
            t.Key(Cmd, Z);
            t.Drag(X(8), Y(56), X(20), Y(58));                              // and back again before it is let go
            t.Key(Cmd, Z);
            Assert.Equal("8:56 12:255 20:52 26:255", Notes());

            t.Click(X(12), Y(56));                                          // right after another: that one ends where it did
            Assert.Equal("8:56 12:56 16:255 20:52 26:255", Notes());
            t.RightClick(X(13), Y(56));
            Assert.Equal("8:56 12:255 20:52 26:255", Notes());
            t.Key(Cmd, A);                                                  // no block is chosen here but notes, and Esc: none
            Assert.Equal((0, 2), (t.W("sel_on"), t.W("rl_n")));
            t.Key(0x29);
            t.Click(X(22), t.W("ar_ry") + 5);                               // the ruler: the cursor's row, in the second note
            Assert.Equal(22, t.W("row"));
            t.Key(Delete);
            Assert.Equal("8:56 12:255", Notes());
            t.Key(Right);
            t.Key(Shift, Right);
            t.Key(Down);
            Assert.Equal((25, 2, 0), (t.W("row"), t.W("chan"), t.W("sel_on")));
            t.Key(F3);                                                      // the instrument's page, back from it, and from here
            Assert.Equal(1, t.W("view"));
            t.Key(F3);
            Assert.Equal(0, t.W("view"));
            t.RightClick(120, 100);                                         // the right button is the roll's only
            Assert.Equal((25, 2), (t.W("row"), t.W("chan")));
            t.Key(F9);
            t.Key(F9);
            Assert.Equal(0, t.W("view"));
        }
        finally { Directory.Delete(dir, true); }
    }

    // Several notes chosen in the piano roll (a band, Cmd+click, Cmd+A) go together, and a note's own effects go with it
    [Fact]
    public void The_trackers_piano_roll_chooses_several_notes_and_moves_stretches_copies_and_takes_them_away_with_their_effects()
    {
        var dir = TrackerDrive();
        try
        {
            string Cell(string c) => c + "|--- .. .. ...|--- .. .. ...|--- .. .. ...";
            var rows = Enumerable.Range(0, 64).Select(r => r switch
            {
                0 => Cell("C-4 01 40 G80 X00"), 4 => Cell("E-4 01 30 305"), 8 => Cell("=== .. .. ..."), 12 => Cell("G-4 01 .. F06 A04"),
                14 => Cell("=== .. .. ..."), 20 => Cell("--- .. .. H20"), 21 => Cell("--- .. .. G40 F06"), _ => Cell("--- .. .. ..."),
            });
            File.WriteAllText(Path.Combine(dir, "Music", "neon.amostrk"), "{\"Format\":\"AmosTracker\",\"Version\":1,\"Title\":\"Many\",\"Speed\":6,\"Tempo\":125,\"Channels\":4,"
                + "\"Instruments\":[{\"Name\":\"Lead\",\"Wave\":\"Pulse\"}],\"Order\":[0,0],\"Patterns\":[[" + string.Join(",", rows.Select(r => $"\"{r}\"")) + "]]}");
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int Cmd = 0xE3, Shift = 0xE1, O = 0x12, Z = 0x1D, A = 0x04, C = 0x06, V = 0x19, XKey = 0x1B, Return = 0x28, Esc = 0x29, Delete = 0x4C,
                Right = 0x4F, Left = 0x50, Up = 0x52, Down = 0x51, F9 = 0x42;
            t.Key(Cmd, O);
            m.Input.Char('M'); t.Frames(4); t.Key(Return); t.Frames(10);
            m.Input.Char('n'); t.Frames(4); t.Key(Return); t.Frames(20);
            t.Key(F9);
            int X(int row) => 79 + row * 8 + 2;
            int Y(int note) => t.W("ar_ry") + 11 + (t.W("rl_high") - note) * 6 + 3;
            string Fx(uint at) => m.Bus.Read8(at) is var letter and not 0 ? $"{(char)letter}{m.Bus.Read8(at + 1):X2}" : "";
            string Notes(int channel = 0) => string.Join(" ", Enumerable.Range(0, 64).Select(r =>
            {
                var at = t.Image + 0x2800 + (uint)(r * 256 + channel * 8);
                var note = m.Bus.Read8(at) switch { 0 => "", 255 => "off", var n => $"{n}" };
                var all = note + (m.Bus.Read8(at + 2) is var v and not 255 ? $"v{v}" : "") + Fx(at + 3) + Fx(at + 5);
                return all == "" ? "" : $"{r}:{all}";
            }).Where(x => x != ""));
            string Chosen() => string.Join(" ", Enumerable.Range(0, 256).Where(r => m.Bus.Read8(t.At("rl_on") + (uint)r) != 0));
            const string first = "0:60v64G80X00 4:64v48305 8:off 12:67F06A04 14:off 20:H20 21:G40F06";
            Assert.Equal(first, Notes());

            // One moved: its slide goes with it (the accent of the one before stays), and to a row whose own effect makes room
            t.Drag(X(5), Y(64), X(22), Y(65));
            Assert.Equal("0:60v64G80X00 4:off 12:67F06A04 14:off 20:H20 21:65v48G40F06 25:off", Notes());       // (it had no room there)
            Assert.StartsWith("An effect", t.Text(m.Bus.Read32(t.At("msg"))));
            t.Key(Cmd, Z);
            Assert.Equal(first, Notes());
            t.Drag(X(5), Y(64), X(21), Y(65));
            Assert.Equal("0:60v64G80X00 4:off 12:67F06A04 14:off 20:65v48305H20 21:G40F06 24:off", Notes());
            t.Key(Cmd, Z);

            // A band over two of them: they go together, as far as both have room for, and one arrow after another is one step to undo
            m.Input.KeyDown(Shift);
            t.Drag(X(2), Y(68), X(12), Y(63));
            m.Input.KeyUp(Shift); t.Frames(3);
            Assert.Equal(("4 12", 0), (Chosen(), t.W("dragging")));
            Assert.Equal("2 notes chosen", t.Text(m.Bus.Read32(t.At("msg"))));
            t.Drag(X(12), Y(67), X(14), Y(69));
            Assert.Equal("0:60v64G80X00 4:off 6:66v48305 10:off 12:F06 14:69A04 16:off 20:H20 21:G40F06", Notes());
            Assert.Equal("6 14", Chosen());
            t.Key(Left); t.Key(Left); t.Key(Down); t.Key(Down);
            Assert.Equal(first.Replace("F06A04", "A04F06"), Notes());       // (only a cell's first effect slides its volume)
            t.Key(Shift, Left); t.Key(Shift, Left);
            Assert.Equal(("0 8", 0), (Chosen(), t.W("row")));
            t.Key(Cmd, Z);
            Assert.Equal("6 14", string.Join(" ", Enumerable.Range(0, 64).Where(r => t.Cell(0, r, 0).Note is > 60 and < 128)));
            t.Key(Cmd, Z);
            Assert.Equal((first, 0), (Notes(), t.W("ucount")));

            // Cmd+click: one more, one less; by the end of one of them, all as much longer; all away; the arrows are the cursor's again
            t.Key(Esc);
            void CmdClick(int row, int note) { m.Input.KeyDown(Cmd); t.Click(X(row), Y(note)); m.Input.KeyUp(Cmd); t.Frames(3); }
            CmdClick(1, 60); CmdClick(5, 64); CmdClick(13, 67); CmdClick(1, 60);
            Assert.Equal("4 12", Chosen());
            t.Drag(X(13) + 4, Y(67), X(15), Y(67));
            Assert.Equal("0:60v64G80X00 4:64v48305 10:off 12:67F06A04 16:off 20:H20 21:G40F06", Notes());
            t.Key(Delete);
            Assert.Equal(("0:60v64G80X00 4:off 12:F06 20:H20 21:G40F06", ""), (Notes(), Chosen()));
            t.Key(Cmd, Z); t.Key(Cmd, Z);
            Assert.Equal(first, Notes());
            t.Key(Esc);
            t.Click(X(30), t.W("ar_ry") + 5);
            t.Key(Right); t.Key(Up);
            Assert.Equal((31, 3), (t.W("row"), t.W("chan")));
            t.Key(Down);

            // Copied, put at the cursor's row, chosen there; cut, put in another channel and on the pattern page; a block copied since is put again
            t.Key(Cmd, A);
            Assert.Equal("0 4 12", Chosen());
            t.Key(Cmd, C);
            t.Click(X(40), t.W("ar_ry") + 5);
            t.Key(Cmd, V);
            Assert.Equal(("40 44 52", first + " 40:60v64X00 44:64v48305 48:off 52:67A04 54:off"), (Chosen(), Notes()));
            t.Key(Cmd, XKey);
            Assert.Equal(first, Notes());
            t.Key(Down);
            t.Key(Cmd, V);
            Assert.Equal("40:60v64X00 44:64v48305 48:off 52:67A04 54:off", Notes(1));
            t.Key(Esc);
            t.Key(Down);
            t.Click(X(56), t.W("ar_ry") + 5);
            t.Key(F9);
            t.Key(Cmd, V);
            Assert.Equal("56:60v64X00 60:64v48305", Notes(2));
            t.Key(Cmd, C);                                                  // (a block: the cell at the cursor)
            t.Key(Down);
            t.Key(Cmd, V);
            Assert.Equal("56:60v64X00 57:60v64X00 60:64v48305", Notes(2));
        }
        finally { Directory.Delete(dir, true); }
    }

    // The curves under the piano roll, drawn; the notes copied to after themselves and put in time: all as the editor's tracker does it
    [Fact]
    public void The_trackers_curves_are_drawn_under_the_roll_and_its_notes_doubled_and_put_in_time_as_the_editors()
    {
        var dir = TrackerDrive();
        try
        {
            string Cell(string c) => c + "|--- .. .. ...|--- .. .. ...|--- .. .. ...";
            var rows = Enumerable.Range(0, 64).Select(r => r switch
            {
                0 => Cell("C-4 01 40 G80 X00"), 3 => Cell("E-4 01 30 305"), 5 => Cell("G-4 01 .. A04"), 9 => Cell("=== .. .. ..."), 13 => Cell("C-5 01 .. ..."),
                15 => Cell("=== .. .. ..."), 20 => Cell("--- .. .. G40 F06"), 21 => Cell("--- .. .. H20 F05"), _ => Cell("--- .. .. ..."),
            });
            File.WriteAllText(Path.Combine(dir, "Music", "neon.amostrk"), "{\"Format\":\"AmosTracker\",\"Version\":1,\"Title\":\"Curves\",\"Speed\":6,\"Tempo\":125,\"Channels\":4,"
                + "\"Instruments\":[{\"Name\":\"Lead\",\"Wave\":\"Pulse\"}],\"Order\":[0,0],\"Patterns\":[[" + string.Join(",", rows.Select(r => $"\"{r}\"")) + "]]}");
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int Cmd = 0xE3, Shift = 0xE1, Alt = 0xE2, O = 0x12, Z = 0x1D, A = 0x04, D = 0x07, K = 0x0E, U = 0x18, Return = 0x28, Esc = 0x29, F9 = 0x42;
            t.Key(Cmd, O);
            m.Input.Char('M'); t.Frames(4); t.Key(Return); t.Frames(10);
            m.Input.Char('n'); t.Frames(4); t.Key(Return); t.Frames(20);
            t.Key(F9);
            string Fx(char letter, int value) => letter is '\0' ? "" : $"{letter}{value:X2}";
            string Notes() => string.Join(" ", Enumerable.Range(0, 64).Select(r =>
            {
                var at = t.Image + 0x2800 + (uint)(r * 256);
                var note = m.Bus.Read8(at) switch { 0 => "", 255 => "off", var n => $"{n}" };
                var all = note + (m.Bus.Read8(at + 2) is var v and not 255 ? $"v{v}" : "") + Fx((char)m.Bus.Read8(at + 3), m.Bus.Read8(at + 4)) + Fx((char)m.Bus.Read8(at + 5), m.Bus.Read8(at + 6));
                return all == "" ? "" : $"{r}:{all}";
            }).Where(x => x != ""));
            // … and the editor's: the same done with its song
            TrackerPattern Mac()
            {
                var p = new TrackerPattern(64);
                foreach (var (row, r) in rows.Select((row, r) => (row, r))) p[r, 0] = TrackerCell.Parse(row.Split('|')[0]);
                return p;
            }
            string Of(TrackerPattern p) => string.Join(" ", Enumerable.Range(0, 64).Select(r =>
            {
                var c = p[r, 0];
                var all = (c.Note >= 0 ? $"{c.Note}" : c.Note == TrackerCell.NoteOff ? "off" : "") + (c.Volume != TrackerCell.NoVolume ? $"v{c.Volume}" : "")
                    + Fx(c.Effect, c.Param) + Fx(c.Effect2, c.Param2);
                return all == "" ? "" : $"{r}:{all}";
            }).Where(x => x != ""));
            string Chosen() => string.Join(" ", Enumerable.Range(0, 256).Where(r => m.Bus.Read8(t.At("rl_on") + (uint)r) != 0));
            string Said() => m.Bus.Read32(t.At("msg")) is var at and not 0 ? t.Text(at) : "";
            int X(int row) => 79 + row * 8 + 2;
            const string first = "0:60v64G80X00 3:64v48305 5:67A04 9:off 13:72 15:off 20:G40F06 21:H20F05";
            Assert.Equal((first, first), (Notes(), Of(Mac())));

            // Under the roll, on a screen as low as this one when they are asked for. All of them shown, none is drawn; the cut-off
            // alone: a drag draws it, one step to undo
            Assert.Equal((0, 4), (t.W("cu_y"), t.W("ar_lanes")));
            t.Key(Cmd, K);
            int cy = t.W("cu_y");
            Assert.Equal((t.W("win_h") - 16 - 47, 8), (cy, t.W("ar_keys")));
            int V(int value) => cy + 4 + 40 - (value * 40 + 127) / 255;     // a value's height (0 – 255 over 40 dots)
            t.Drag(X(30), V(100), X(33), V(100));
            Assert.Equal((first, 30), (Notes(), t.W("row")));
            Assert.StartsWith("Click a curve", Said());
            t.Click(60, cy + 1 + 9 + 4);
            Assert.Equal(2, t.W("cu_only"));
            t.Drag(X(30), cy + 4, X(32), cy + 4);
            Assert.Equal(first + " 30:GFF 31:GFF 32:GFF", Notes());
            Assert.Equal("CUT FF on row 32", Said());
            t.Key(Cmd, Z);
            Assert.Equal(first, Notes());

            // With Shift a straight line from the value set last; a row with two other effects is left as it is
            t.Click(X(24), cy + 4 + 40);
            m.Input.KeyDown(Shift);
            t.Drag(X(26), cy + 20, X(28), cy + 4);
            m.Input.KeyUp(Shift); t.Frames(3);
            var line = Mac();
            ClipAutomation.Set(line, 0, 24, AutoKind.Cutoff, 0);
            ClipAutomation.Draw(line, 0, AutoKind.Cutoff, 24, 0, 28, 255);
            Assert.Equal(first + " 24:G00 25:G40 26:G80 27:GBF 28:GFF", Of(line));
            Assert.Equal(Of(line), Notes());
            t.Click(X(21), cy + 4);
            Assert.Equal((Of(line), "That row has two other effects: no room for it"), (Notes(), Said()));

            // Smoothed by the menu's: the submenu The Piano Roll (left of the menu: no room at its right), its last
            t.Click(X(26), cy + 4);
            ClipAutomation.Set(line, 0, 26, AutoKind.Cutoff, 255);
            Assert.Equal(Of(line), Notes());
            t.Menu(321);
            m.Input.MouseMove(200, 346); t.Frames(5); m.Input.MouseButton(0, true); t.Frames(3); m.Input.MouseButton(0, false); t.Frames(15);
            var smooth = Mac();
            foreach (var r in Enumerable.Range(24, 5)) smooth[r, 0] = line[r, 0];
            Assert.Equal(3, ClipAutomation.Smooth(smooth, 0, 64, AutoKind.Cutoff));
            Assert.Equal((Of(smooth), "Smoothed (again: smoother)"), (Notes(), Said()));
            t.Key(Cmd, Z); t.Key(Cmd, Z);
            ClipAutomation.Set(line, 0, 26, AutoKind.Cutoff, 128);
            Assert.Equal(Of(line), Notes());

            // Taken away with Alt, and one with the right button
            m.Input.KeyDown(Alt);
            t.Drag(X(25), cy + 20, X(26), cy + 20);
            m.Input.KeyUp(Alt); t.Frames(3);
            t.RightClick(X(28), cy + 20);
            Assert.Equal(first + " 24:G00 27:GBF", Notes());
            t.Key(Cmd, Z); t.Key(Cmd, Z);
            Assert.Equal(Of(line), Notes());
            t.Key(Cmd, Z); t.Key(Cmd, Z);
            Assert.Equal(first, Notes());

            // The volume, 0 to 64: in its own column
            t.Click(60, cy + 1 + 4);
            t.Click(X(40), cy + 4);
            Assert.Equal(first + " 40:v64", Notes());
            t.Key(Cmd, Z);

            // Not shown, and again
            int keys = t.W("ar_keys");
            t.Key(Cmd, K);
            Assert.Equal((0, true), (t.W("cu_y"), t.W("ar_keys") > keys));
            t.Key(Cmd, K);
            Assert.Equal((cy, keys, 0), (t.W("cu_y"), t.W("ar_keys"), t.W("cu_only")));

            // The notes put in time: on every second row, then (the grid chosen in the menu) every fourth. None is lost, each sounds as long
            t.Key(Cmd, U);
            var mac = Mac();
            ClipNotes.Quantise(mac, 0, Enumerable.Range(0, 64), 2);
            Assert.Equal("0:60v64G80X00 4:64v48305 6:67A04 10:off 14:72 16:off 20:G40F06 21:H20F05", Of(mac));
            Assert.Equal((Of(mac), "", "3 notes put in time"), (Notes(), Chosen(), Said()));
            t.Key(Cmd, U);
            Assert.Equal((Of(mac), "The notes are in time already"), (Notes(), Said()));
            t.Key(Cmd, Z);
            Assert.Equal(first, Notes());
            m.Bus.Write16(t.At("rq_grid"), 4);
            t.Key(Cmd, A);
            t.Key(Cmd, U);
            mac = Mac();
            Assert.Equal(1, ClipNotes.Quantise(mac, 0, Enumerable.Range(0, 64), 4).Left);
            Assert.Equal((Of(mac), "0 4 5 12"), (Notes(), Chosen()));
            Assert.EndsWith("their rows are taken", Said());
            t.Key(Cmd, Z);
            Assert.Equal(first, Notes());

            // Copied to after themselves, in whole beats, again and again; one alone right after its end; nothing where there is no room
            t.Key(Cmd, A);
            t.Key(Cmd, D);
            mac = Mac();
            var at = ClipNotes.Duplicate(mac, 0, Enumerable.Range(0, 64));
            Assert.Equal((Of(mac), string.Join(" ", at)), (Notes(), Chosen()));
            Assert.Equal("16 19 21 29", Chosen());
            t.Key(Cmd, D);
            ClipNotes.Duplicate(mac, 0, at);
            Assert.Equal(Of(mac), Notes());
            t.Key(Cmd, Z); t.Key(Cmd, Z);
            Assert.Equal(first, Notes());
            t.Key(Esc);
            t.Key(Cmd, D);
            Assert.Equal(first, Notes());
            Assert.StartsWith("Choose the notes first", Said());

            // Any notes at all: columns of chance, put in time and copied as the editor does it
            // (a note-off where nothing sounds may be there or not)
            string Heard(string notes)
            {
                bool sounds = false;
                return string.Join(" ", notes.Split(' ').Select(x =>
                {
                    var (row, cell) = (x[..x.IndexOf(':')], x[(x.IndexOf(':') + 1)..]);
                    if (cell.StartsWith("off")) { if (!sounds) cell = cell[3..]; sounds = false; }
                    else if (char.IsDigit(cell[0])) sounds = true;
                    return cell == "" ? "" : $"{row}:{cell}";
                }).Where(x => x != ""));
            }
            var random = new Random(68);
            for (var n = 0; n < 20; n++)
            {
                var p = new TrackerPattern(64);
                bool sounds = false;
                for (var r = 0; r < 64; r++)
                {
                    int note = random.Next(6) switch { 0 or 1 => random.Next(50, 70), 2 when sounds => TrackerCell.NoteOff, _ => TrackerCell.NoNote };
                    sounds = note >= 0 || (sounds && note == TrackerCell.NoNote);
                    p[r, 0] = new TrackerCell(note, note >= 0 ? 1 : 0, random.Next(5) == 0 ? 'G' : note >= 0 && random.Next(3) == 0 ? '3' : '\0', 0x21);
                    var c = t.Image + 0x2800 + (uint)(r * 256);
                    m.Bus.Write8(c, (byte)(note >= 0 ? note : note == TrackerCell.NoteOff ? 255 : 0));
                    m.Bus.Write8(c + 1, (byte)p[r, 0].Instrument);
                    m.Bus.Write8(c + 2, 255);
                    m.Bus.Write8(c + 3, (byte)p[r, 0].Effect);
                    m.Bus.Write8(c + 4, (byte)(p[r, 0].Effect == '\0' ? 0 : 0x21));
                    m.Bus.Write16(c + 5, 0);
                }
                string was = Of(p);
                Assert.Equal(was, Notes());
                int grid = new[] { 2, 3, 4, 6, 8 }[n % 5];
                m.Bus.Write16(t.At("rq_grid"), (ushort)grid);
                t.Key(Cmd, A);
                t.Key(Cmd, U);
                ClipNotes.Quantise(p, 0, Enumerable.Range(0, 64), grid);
                Assert.True(Heard(Of(p)) == Heard(Notes()), $"every {grid}: {was}\n{Heard(Of(p))}\n{Heard(Notes())}");
                m.Input.KeyDown(Shift);
                t.Drag(X(random.Next(20)), t.W("ar_ry") + 11 + 2, X(random.Next(20, 40)), t.W("ar_ry") + 11 + 5 * 6);
                m.Input.KeyUp(Shift); t.Frames(3);
                var chosen = Enumerable.Range(0, 64).Where(r => m.Bus.Read8(t.At("rl_on") + (uint)r) != 0).ToArray();
                t.Key(Cmd, D);
                was = Of(p);
                ClipNotes.Duplicate(p, 0, chosen);
                Assert.True(Heard(Of(p)) == Heard(Notes()), $"{was}\n+ {string.Join(" ", chosen)}\n{Heard(Of(p))}\n{Heard(Notes())}");
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    // The loop: a drag along the clips' ruler, or along the piano roll's; the song goes round it, and what is told of it is the song's
    [Fact]
    public void The_trackers_song_goes_round_a_loop_of_positions_or_of_a_positions_rows()
    {
        var dir = TrackerDrive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "Music", "neon.amostrk"), TrackFilesTests.OwnSong().Replace("\"Order\":[0,1,0]", "\"Order\":[0,1,0,1]"));
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int Cmd = 0xE3, Shift = 0xE1, O = 0x12, L = 0x0F, Return = 0x28, Esc = 0x29, F9 = 0x42, F6 = 0x3F, Z = 0x1D;
            t.Key(Cmd, O);
            m.Input.Char('M'); t.Frames(4); t.Key(Return); t.Frames(10);
            m.Input.Char('n'); t.Frames(4); t.Key(Return); t.Frames(20);
            t.Key(F9);
            (int, int, int, int) Loop() => (m.Bus.Read16(t.Image + 0x68), m.Bus.Read16(t.Image + 0x6A), m.Bus.Read16(t.Image + 0x6C), m.Bus.Read16(t.Image + 0x6E));
            int P(int position) => 79 + position * 40 + 12;
            int R(int row) => 79 + row * 16 + 5;
            HashSet<(int, int)> Heard(int frames)
            {
                var heard = new HashSet<(int, int)>();
                for (var i = 0; i < frames; i++) { t.Frames(1); if (t.W("playrow") >= 0) heard.Add((t.W("playpos"), t.W("playrow"))); }
                return heard;
            }
            Assert.Equal(16, t.W("ar_rw"));

            // A click on the ruler is the cursor's; a drag, either way, the loop's
            t.Click(P(3), 55);
            Assert.Equal(((0, 0, 0, 0), 3), (Loop(), t.W("pos")));
            t.Drag(P(2), 55, P(1), 55);
            Assert.Equal(((2, 3, 0, 0), 0), (Loop(), t.W("dragging")));
            t.Click(P(0), 61 + 5);
            t.Key(Return);                                                  // (from outside it: at its beginning)
            var heard = Heard(16 * 6 * 5 / 2 + 200);
            Assert.Equal([1, 2], heard.Select(h => h.Item1).Distinct().Order());
            Assert.Equal(32, heard.Count);
            Assert.Contains(t.W("pos"), new[] { 1, 2 });                    // (the cursor goes with it)

            // While it plays: some rows of a position, whole beats of them, or with Shift the very ones
            t.Click(P(1), 61 + 5);
            t.Key(0x3D);                                                    // (F4: no longer following)
            t.Click(P(1), 61 + 11 + 5);                                     // (quick clicks on two clips are no double-click)
            t.Drag(R(5), t.W("ar_ry") + 5, R(9), t.W("ar_ry") + 5);
            Assert.Equal((2, 2, 4, 8), Loop());
            t.Frames(10);
            Assert.Equal(Enumerable.Range(4, 8).Select(r => (1, r)), Heard(200).Order());
            m.Input.KeyDown(Shift);
            t.Drag(R(2), t.W("ar_ry") + 5, R(3), t.W("ar_ry") + 5);
            m.Input.KeyUp(Shift);
            Assert.Equal((2, 2, 2, 2), Loop());
            t.Frames(10);
            Assert.Equal([(1, 2), (1, 3)], Heard(100).Order());
            // A note put there meanwhile is heard: the pattern made of the rows is made again
            t.Click(R(2), t.W("ar_ry") + 11 + 20);
            Assert.Equal(1, t.W("playing"));
            var part = m.Bus.Read32(t.At("song"));
            var cells = part + m.Bus.Read32(part + m.Bus.Read32(part + 0x18)) + 2;
            t.Frames(8);
            Assert.Equal(2, (int)m.Bus.Read16(cells - 2));
            Assert.NotEqual(67, t.Cell(1, 2, 1).Note);
            Assert.Equal(t.Cell(1, 2, 1).Note, m.Bus.Read8(cells + 8));
            t.Key(Cmd, Z);
            // The pattern alone is all of it; the right button on a ruler ends the loop, and so does a position put in
            t.Key(F6);
            Assert.Equal(16, Heard(200).Count);
            t.Key(Return);
            t.RightClick(R(5), t.W("ar_ry") + 5);
            Assert.Equal(0, Loop().Item1);
            Assert.Equal([0, 1, 2, 3], Heard(16 * 6 * 4 + 200).Select(h => h.Item1).Distinct().Order());
            t.Key(Esc);
            t.Key(Cmd, L);
            Assert.Equal((t.W("pos") + 1, t.W("pos") + 1, 0, 0), Loop());
            t.Key(Cmd, L);
            Assert.Equal(0, Loop().Item1);
            t.Key(Cmd, L);
            t.Drag(P(0), 55, P(2), 55);
            Assert.Equal((1, 3, 0, 0), Loop());
            t.RightClick(P(3), 55);
            Assert.Equal(0, Loop().Item1);
            t.Key(Cmd, L);
            t.Key(F9);
            for (var at = t.At("ctls"); (short)m.Bus.Read16(at) >= 0; at += 12)
                if (m.Bus.Read16(at + 10) == t.Symbol("ID_INSPOS")) t.Click(m.Bus.Read16(at + 2) + m.Bus.Read16(at + 6) / 2, m.Bus.Read16(at + 4) + m.Bus.Read16(at + 8) / 2);
            Assert.Equal((5, 0), ((int)m.Bus.Read16(t.Image + 12), Loop().Item1));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_tracker_shows_changes_and_undoes_the_pattern_a_channel_has_of_its_own_at_a_position()
    {
        var dir = TrackerDrive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "Music", "neon.amostrk"), TrackFilesTests.OwnSong());
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int Cmd = 0xE3, Alt = 0xE2, Shift = 0xE1, O = 0x12, S = 0x16, N = 0x11, Return = 0x28, Up = 0x52, Down = 0x51, Tab = 0x2B, F6 = 0x3F, F9 = 0x42, Z = 0x1D, V = 0x19, Esc = 0x29;
            t.Key(Cmd, O);
            m.Input.Char('M'); t.Frames(4); t.Key(Return); t.Frames(10);
            m.Input.Char('n'); t.Frames(4); t.Key(Return); t.Frames(20);
            int Own(int position, int channel) => m.Bus.Read16(t.Image + 0x10FE800 + (uint)(position * 64 + channel * 2)) - 1;
            int Word(int at) => m.Bus.Read16(t.Image + (uint)at);
            Assert.Equal((3, 3, 2, 1), (Word(12), Word(14), Own(1, 2), Own(2, 1)));

            // The second position: a note typed on its third channel goes into that one's own pattern, and is undone there
            t.Click(20, 50 + 3 + 11 + 5);
            t.Key(Tab); t.Key(Tab);
            Assert.Equal((1, 2, 0), (t.W("pos"), t.W("chan"), t.W("row")));
            t.Key(Z);
            Assert.Equal((48, 0), (t.Cell(2, 0, 2).Note, t.Cell(1, 0, 2).Note));
            // A block over all four channels: each cleared where it is, one step to undo, wherever the cursor is then
            t.Key(Cmd, 0x04);
            t.Key(0x4C);
            Assert.Equal((0, 0, 0, 0), (t.Cell(1, 0, 0).Note, t.Cell(1, 2, 1).Note, t.Cell(2, 0, 2).Note, t.Cell(2, 6, 2).Note));
            Assert.Equal((69, 60), (t.Cell(1, 4, 2).Note, t.Cell(0, 0, 0).Note));       // (the position's under it, and another's, are let be)
            t.Click(20, 50 + 3 + 5);
            t.Key(Cmd, Z);
            Assert.Equal((65, 67, 48, 74), (t.Cell(1, 0, 0).Note, t.Cell(1, 2, 1).Note, t.Cell(2, 0, 2).Note, t.Cell(2, 6, 2).Note));
            Assert.Equal(1, t.W("pos"));
            t.Key(Shift, Cmd, Z);
            Assert.Equal((0, 0), (t.Cell(1, 0, 0).Note, t.Cell(2, 6, 2).Note));
            t.Key(Cmd, Z);
            t.Key(Cmd, Z);
            Assert.Equal((65, 0, 72), (t.Cell(1, 0, 0).Note, t.Cell(2, 0, 2).Note, t.Cell(2, 2, 2).Note));
            // After its own pattern's last row there is nothing to put a note in
            while (t.W("row") < 12) t.Key(Down);
            while (t.W("chan") != 2) t.Key(Tab);
            t.Key(V);
            Assert.Equal((0, 0), (t.Cell(2, 12, 2).Note, t.Cell(1, 12, 2).Note));

            // The clip is its own pattern's, as long as that is, and so is the piano roll
            t.Key(F9);
            Assert.Equal((2, 8), (t.W("view"), t.W("ar_rows")));
            Assert.InRange(t.W("rl_high"), 74, 119);
            t.Click(79 + 3 * t.W("ar_rw") + 2, t.W("ar_ry") + 11 + (t.W("rl_high") - 67) * 6 + 3);
            Assert.Equal((67, 0), (t.Cell(2, 3, 2).Note, t.Cell(1, 3, 2).Note));
            t.Key(Cmd, Z);
            Assert.Equal(0, t.Cell(2, 3, 2).Note);
            t.Key(F9);

            // Put in, a position has the channels' own of the one before it; taken out, the rest move up with theirs
            t.Click(20, 50 + 3 + 5);
            int ctl = 0;
            void Press(int id)                                                      // (one of its controls, by its number)
            {
                for (var at = t.At("ctls"); (short)m.Bus.Read16(at) >= 0; at += 12)
                    if (m.Bus.Read16(at + 10) == id) { ctl++; t.Click(m.Bus.Read16(at + 2) + m.Bus.Read16(at + 6) / 2, m.Bus.Read16(at + 4) + m.Bus.Read16(at + 8) / 2); }
            }
            t.Click(20, 50 + 3 + 11 + 5);
            Press(t.Symbol("ID_INSPOS"));
            Assert.Equal((1, 4, 2, 2, 2, 1), (ctl, Word(12), t.W("pos"), Own(1, 2), Own(2, 2), Own(3, 1)));
            Assert.Equal(-1, Own(2, 1));
            t.Click(20, 50 + 3 + 5);
            Press(t.Symbol("ID_DELPOS"));
            Assert.Equal((3, 2, 2, 1, -1), (Word(12), Own(0, 2), Own(1, 2), Own(2, 1), Own(3, 1)));

            // One of its own (Alt+N): a copy of what it plays; then the ones beside it, the position's own again
            t.Click(20, 50 + 3 + 22 + 5);
            Assert.Equal((2, 2), (t.W("pos"), t.W("chan")));
            t.Key(Alt, N);
            Assert.Equal((4, 3, 16), (Word(14), Own(2, 2), Word(0x400 + 6)));
            Assert.Equal((64, 0), (t.Cell(3, 4, 2).Note, t.Cell(3, 0, 0).Note));
            t.Key(Alt, Down);
            Assert.Equal(2, Own(2, 2));
            t.Key(Alt, Down); t.Key(Alt, Down);
            Assert.Equal((-1, 1), (Own(2, 2), Own(2, 1)));
            t.Key(Alt, Down);
            Assert.Equal(-1, Own(2, 2));
            t.Key(Alt, Up);
            Assert.Equal(1, Own(2, 2));

            // Alone (F6) it is the position that is heard, with the channels' own; what is typed is heard without its starting again
            t.Key(F6);
            t.Frames(20);
            Assert.Equal((2, 2, 3), (t.W("playing"), t.W("playpat"), Word(24)));
            Assert.Equal(2, t.W("pos"));
            var heard = m.Bus.Read32(t.At("song"));
            var cells = heard + m.Bus.Read32(heard + m.Bus.Read32(heard + 0x18)) + 2;           // (its one pattern: the channels' put together)
            var wide = (uint)m.Bus.Read16(heard + 6) * 8;
            Assert.Equal((60, 67, 69), (m.Bus.Read8(cells), m.Bus.Read8(cells + 2 * wide + 8), m.Bus.Read8(cells + 4 * wide + 16)));
            const int F4 = 0x3D;
            t.Key(F4);                                                      // (the cursor let go of)
            while (t.W("row") != 9) t.Key(Down);
            t.Key(V);
            Assert.Equal((53, 0), (t.Cell(1, 9, 2).Note, t.Cell(0, 9, 2).Note));
            Assert.Equal((53, 2, 0), (m.Bus.Read8(cells + 9 * wide + 16), t.W("playing"), t.W("relive")));
            Assert.Equal(1, Word(30) + 1);                                  // (asked for in place, and that said no more)
            t.Key(Cmd, Z);
            Assert.Equal(0, m.Bus.Read8(cells + 9 * wide + 16));
            t.Key(F4);
            t.Key(Esc);

            t.Key(Alt, S);
            t.Frames(10);
            var song = Nova68.Music.TrackerSong.Load(Path.Combine(dir, "Music", "neon.amostrk"));
            Assert.Equal([1, 1, 0], song.Order);
            Assert.Equal([[-1, -1, 2, -1], [-1, -1, 2, -1], [-1, 1, 1, -1]], song.ChannelOrder);
            Assert.Equal(4, song.Patterns.Count);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_clips_are_dragged_copied_and_put_back_and_the_order_lists_changes_undone()
    {
        var dir = TrackerDrive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "Music", "neon.amostrk"), TrackFilesTests.OwnSong());
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int Cmd = 0xE3, Alt = 0xE2, Shift = 0xE1, O = 0x12, N = 0x11, Z = 0x1D, Return = 0x28, Up = 0x52, F9 = 0x42, Esc = 0x29;
            t.Key(Cmd, O);
            m.Input.Char('M'); t.Frames(4); t.Key(Return); t.Frames(10);
            m.Input.Char('n'); t.Frames(4); t.Key(Return); t.Frames(20);
            t.Key(F9);
            int Word(int at) => m.Bus.Read16(t.Image + (uint)at);
            int Plays(int position, int channel) => m.Bus.Read16(t.Image + 0x10FE800 + (uint)(position * 64 + channel * 2)) is var own and not 0 ? own - 1 : Word(0x200 + position * 2);
            string Notes(int position, int channel) => string.Join(" ", Enumerable.Range(0, Word(0x400 + Plays(position, channel) * 2))
                .Where(r => t.Cell(Plays(position, channel), r, channel).Note != 0).Select(r => $"{r}:{t.Cell(Plays(position, channel), r, channel).Note}"));
            string[] Song() => [.. Enumerable.Range(0, Word(12)).Select(p => string.Join(" | ", Enumerable.Range(0, 4).Select(c => Notes(p, c))))];
            (int, int) Clip(int position, int channel) => (79 + position * 40 + 12, 61 + channel * 11 + 5);
            void Take(int p, int c, int p2, int c2) { var ((x, y), (x2, y2)) = (Clip(p, c), Clip(p2, c2)); t.Drag(x, y, x2, y2); t.Frames(4); }
            string[] first = ["0:60 | 0:62 | 4:64 | ", "0:65 | 2:67 | 2:72 6:74 | ", "0:60 | 2:67 | 4:64 | "];
            Assert.Equal(first, Song());

            // To another position: its pattern goes there, and where it was there is nothing, though the pattern has it still
            Take(0, 0, 1, 0);
            Assert.Equal((1, 0, 0), (t.W("pos"), t.W("chan"), t.W("dragging")));
            Assert.Equal([" | 0:62 | 4:64 | ", "0:60 | 2:67 | 2:72 6:74 | ", "0:60 | 2:67 | 4:64 | "], Song());
            Assert.Equal(0, Plays(1, 0));
            // An empty one is not taken anywhere, and one let go where it was, or not wanted after all, stays
            Take(0, 3, 1, 3);
            var (x0, y0) = Clip(2, 2);
            var (top, left) = TrackerOrigin(m);
            m.Input.MouseMove(left + x0, top + y0); t.Frames(3); m.Input.MouseButton(0, true); t.Frames(3);
            m.Input.MouseMove(left + x0 - 80, top + y0); t.Frames(4);
            Assert.Equal((6, 2, 0), (t.W("dragging"), t.W("dc_from"), t.W("dc_pos")));
            t.Key(Esc);
            m.Input.MouseButton(0, false); t.Frames(6);
            Assert.Equal((0, 2), (t.W("dragging"), t.W("pos")));
            Assert.Equal([" | 0:62 | 4:64 | ", "0:60 | 2:67 | 2:72 6:74 | ", "0:60 | 2:67 | 4:64 | "], Song());
            t.Key(Cmd, Z);
            Assert.Equal(first, Song());
            Assert.Equal((3, 0), (Word(14), t.W("pos")));
            t.Key(Shift, Cmd, Z);
            Assert.Equal(" | 0:62 | 4:64 | ", Song()[0]);
            t.Key(Cmd, Z);

            // To another channel: a new pattern with its notes, as long as the position; a copy with Alt, which leaves it where it was
            Take(1, 2, 2, 3);
            Assert.Equal(["0:60 | 0:62 | 4:64 | ", "0:65 | 2:67 |  | ", "0:60 | 2:67 | 4:64 | 2:72 6:74"], Song());
            Assert.Equal(16, Word(0x400 + Plays(2, 3) * 2));
            Assert.Equal(16, Word(0x400 + Plays(1, 2) * 2));                // (what is empty is as long too: there is room to write)
            t.Key(Cmd, Z);
            Assert.Equal(first, Song());
            m.Input.KeyDown(Alt);
            Take(0, 1, 2, 1);
            m.Input.KeyUp(Alt); t.Frames(3);
            Assert.Equal(["0:60 | 0:62 | 4:64 | ", "0:65 | 2:67 | 2:72 6:74 | ", "0:60 | 0:62 | 4:64 | "], Song());
            Assert.Equal(0, m.Bus.Read16(t.Image + 0x10FE800 + 2 * 64 + 2));    // (the position's own pattern again)
            t.Key(Cmd, Z);
            Assert.Equal(first, Song());
            t.Key(F9);

            // The order list's changes too: a position in, one out, a new pattern, another; stepped on, it is one step
            void Press(int id, bool more = true)
            {
                for (var at = t.At("ctls"); (short)m.Bus.Read16(at) >= 0; at += 12)
                    if (m.Bus.Read16(at + 10) == id)
                        t.Click(m.Bus.Read16(at + 2) + (m.Bus.Read16(at) == 1 ? more ? m.Bus.Read16(at + 6) - 6 : 6 : m.Bus.Read16(at + 6) / 2), m.Bus.Read16(at + 4) + m.Bus.Read16(at + 8) / 2);
            }
            t.Click(20, 50 + 3 + 11 + 5);
            Press(t.Symbol("ID_INSPOS"));
            Assert.Equal(4, Word(12));
            Press(t.Symbol("ID_NEWPAT"));
            Assert.Equal((4, 3), (Word(14), Word(0x200 + 4)));
            Press(t.Symbol("ID_PAT"), more: false); Press(t.Symbol("ID_PAT"), more: false);
            Assert.Equal(1, Word(0x200 + 4));
            t.Click(20, 50 + 3 + 5);
            Press(t.Symbol("ID_DELPOS"));
            Assert.Equal(3, Word(12));
            t.Key(Alt, N);
            t.Key(Alt, Up);
            Assert.Equal(5, Word(14));
            for (var left_ = 0; left_ < 2; left_++) t.Key(Cmd, Z);
            Assert.Equal((4, 0), (Word(12), t.W("pos")));
            t.Key(Cmd, Z);
            Assert.Equal((3, 2), (Word(0x200 + 4), t.W("pos")));
            t.Key(Cmd, Z);
            t.Key(Cmd, Z);
            Assert.Equal((3, 3, 0), (Word(12), Word(14), t.W("ucount")));
            Assert.Equal(first, Song());
            for (var again = 0; again < 5; again++) t.Key(Shift, Cmd, Z);
            Assert.Equal((3, 5, 0), (Word(12), Word(14), t.W("rcount")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_Effects_are_the_editors_and_its_window_scrolls()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            t.Menu(TrackerApp.Effects);
            Assert.Equal(560, t.W("fx_w"));
            var lines = t.Symbol("FX_LINES");
            var most = lines - t.W("fx_lines_now");
            Assert.InRange(most, 1, lines);
            t.Key(0x4D);                                                    // End, a page up, Home
            Assert.Equal(most, t.W("fx_top"));
            t.Key(0x4B);
            Assert.Equal(most - t.W("fx_lines_now") + 1, t.W("fx_top"));
            t.Key(0x4A);
            Assert.Equal(0, t.W("fx_top"));
            t.Drag(553, 20, 553, 299);                                      // the scroll bar's thumb, to the bottom
            Assert.Equal(most, t.W("fx_top"));

            // Its lines put together are the texts of Help: Effects in the editor's tracker
            var heads = new List<string>();
            var effects = new List<(string Code, string Does)>();
            string Text(uint at) => t.Text(at >= t.At("fx_lines") && at < t.At("fx_lines") + 0x10000 ? at : at + t.At("fx_lines") - (uint)t.Symbol("fx_lines"));
            for (uint i = 0, at = t.At("fx_lines"); i < lines; i++, at += 8)
            {
                var (code, text) = (m.Bus.Read32(at), m.Bus.Read32(at + 4));
                if (text == 0) continue;
                if (code == 0xFFFFFFFF) heads.Add(Text(text));
                else if (code != 0) effects.Add((Text(code), Text(text)));
                else effects[^1] = (effects[^1].Code, effects[^1].Does + " " + Text(text));
            }
            Assert.Equal(Nova68.Editor.Music.TrackerEffects.Groups.Select(g => g.Title), heads);
            Assert.Equal(Nova68.Editor.Music.TrackerEffects.Groups.SelectMany(g => g.Rows)
                .Select(r => (r.Code, r.Does.Replace('"', '\'').Replace(" · ", " times "))), effects);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_303_Line_is_heard_as_it_is_made_and_written_kept_and_undone()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int Space = 0x2C, Return = 0x28, R = 0x15, Cmd = 0xE3, Z = 0x1D, Right = 0x4F, Up = 0x52, Esc = 0x29;
            t.Menu(TrackerApp.Line);
            Assert.Equal((1, 1, 0), (t.Own(0, "MX_OPEN"), t.Own(0, "MX_HEARD"), t.Own(0, "MX_WRITTEN")));
            Assert.Equal("By chance", t.Name(0));
            uint steps = t.Block(0) + (uint)t.Symbol("TML_STEPS");
            uint Step(int n) => m.Bus.Read32(steps + (uint)n * 4);
            uint[] All() => [.. Enumerable.Range(0, 16).Select(Step)];
            // Played: heard, though the pattern has nothing and the song no instrument
            t.Key(Space);
            t.Frames(30);
            Assert.Equal(2, t.W("playing"));
            Assert.NotEqual(0u, m.Bus.Read32(t.Image + 0x60));
            Assert.Equal((0, 0), (t.Cell(0, 0, 0).Note, m.Bus.Read16(t.Image + 16)));
            Assert.True(m.Audio.Read(Audio.VPitch, 4) > 0, "a voice has its note");
            // By chance, and back; a step struck by hand, lit, dragged: each a step to undo
            var first = All();
            t.Key(R);
            var second = All();
            Assert.NotEqual(first, second);
            t.Key(Cmd, Z);
            Assert.Equal(first, All());
            t.Key(0xE1, Cmd, Z);
            Assert.Equal(second, All());
            t.Click(140 + 27 * 5 + 13, 32 + 4 * 12 + 2);                    // step 6: an octave up
            if ((Step(5) >> 16 & 1) == 0) t.Click(140 + 27 * 5 + 13, 32 + 4 * 12 + 2);     // (it was there: it rested)
            Assert.Equal((12u, 1u), (Step(5) >> 24, Step(5) >> 16 & 1));
            var lamps = Step(6);
            t.Click(140 + 27 * 6 + 13, 139);
            t.Click(140 + 27 * 6 + 13, 151);
            Assert.Equal(lamps ^ 0x6_0000, Step(6));
            var before = All();
            t.Drag(140 + 27 * 8 + 13, 32 + 96, 140 + 27 * 12 + 13, 32 + 50);
            Assert.NotEqual(before, All());
            t.Key(Cmd, Z);
            Assert.Equal(before, All());
            t.Key(Right);
            Assert.Equal(before[15], Step(0));
            Assert.Equal(before[..15], All()[1..]);
            // A knob turned: heard, but no song's instrument yet
            t.Drag(116 + 30, 178, 116 + 80, 178);
            Assert.True(m.Bus.Read16(t.Block(0) + 64) > 900);
            Assert.Equal(0, m.Bus.Read16(t.Image + 16));
            // Kept under a name
            t.Click(57, 199);
            foreach (var c in "Quack") { m.Input.Char(c); t.Frames(2); }
            t.Key(Return);
            Assert.Equal("Quack", t.Name(0));
            Assert.Contains("Quack", File.ReadAllText(Path.Combine(dir, "system", "Tracker Lines.json")));
            var kept = All();
            // Written: in the pattern, with its 303
            t.Key(Return);
            Assert.Equal((1, 1), (t.Own(0, "MX_WRITTEN"), m.Bus.Read16(t.Image + 16)));
            Assert.Equal(0u, m.Bus.Read32(t.Image + 0x60));
            for (var r = 0; r < 64; r++)
                Assert.Equal((kept[r % 16] >> 16 & 1) == 0 ? 0 : 33 + (int)(kept[r % 16] >> 24), t.Cell(0, r, 0).Note);
            var inst = new byte[2048];
            new Nova68.Music.TrackFiles().GetInstrument(m.Bus.Ram.AsSpan((int)t.Image, 0x1002800 + 0x100000), 1, inst);
            Assert.True((inst[20] << 8 | inst[21]) > 4000, "its cut off as it was turned");
            // Another of the list: heard, the pattern as it was; undone in the tracker, the pattern is empty again and is what is heard
            t.Key(Up);
            Assert.Equal((1, 0), (t.Own(0, "MX_HEARD"), t.Own(0, "MX_WRITTEN")));
            t.Key(Cmd, Z);
            Assert.Equal(kept, All());
            Assert.Equal(1, t.Own(0, "MX_WRITTEN"));
            t.Key(Esc);
            Assert.Equal(0, t.Own(0, "MX_OPEN"));
            t.Key(Cmd, Z);
            Assert.Equal(0, t.Cell(0, 0, 0).Note);
            Assert.Equal(2, t.W("playing"));
            // Opened again: the pattern has none, it is there as it was
            t.Menu(TrackerApp.Line);
            Assert.Equal(kept, All());
            Assert.Equal(("Quack", 1), (t.Name(0), t.Own(0, "MX_HEARD")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Open_chosen_in_303_Line_brings_the_trackers_first_window_and_its_sheet_shows_the_song_that_is_open()
    {
        var dir = TrackerDrive();
        try
        {
            const int Cmd = 0xE3, O = 0x12, Return = 0x28, F2 = 0x3B, Esc = 0x29;
            using (var m = Boot(dir, "system/apps/tracker.app", frames: 90))
            {
                var t = new TrackerApp(m);
                t.Key(Cmd, O);
                m.Input.Char('M'); t.Frames(4); t.Key(Return); t.Frames(10);
                m.Input.Char('n'); t.Frames(4); t.Key(Return); t.Frames(20);
                t.Key(F2);
                Assert.Equal(4, t.W("octave"));
                t.Menu(TrackerApp.Line);
                Assert.Equal(1, t.Own(0, "MX_OPEN"));
                t.Key(Cmd, O);                                                  // chosen there: the first window in front with it
                t.Frames(10);
                Assert.Equal((1, 0, 0), (t.W("fs_on"), t.W("fs_top"), t.W("fs_sel")));
                t.Key(Esc);                                                     // (its key: the sheet closed, not the other window)
                Assert.Equal((0, 1), (t.W("fs_on"), t.Own(0, "MX_OPEN")));
                t.Menu(TrackerApp.Drums);                                       // (NovaOS writes down what is open)
                t.Frames(200);
            }
            // NovaOS started again: the song and the octave as they were, and the sheet's list with the song in sight
            using (var m = Boot(dir, "system/apps/tracker.app", frames: 90))
            {
                var t = new TrackerApp(m);
                Assert.Equal((4, "/Music/neon.amostrk"), (t.W("octave"), t.Text(t.At("keep"))));
                t.Key(Cmd, O);
                t.Frames(10);
                Assert.Equal((1, 0, 0), (t.W("fs_n"), t.W("fs_top"), t.W("fs_sel")));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_trackers_Drum_Groove_is_changed_shifted_and_written_beside_the_line()
    {
        var dir = TrackerDrive();
        try
        {
            using var m = Boot(dir, "system/apps/tracker.app", frames: 90);
            var t = new TrackerApp(m);
            const int Return = 0x28, Space = 0x2C, R = 0x15, Cmd = 0xE3, Z = 0x1D, Esc = 0x29;
            t.Menu(TrackerApp.Line);
            t.Key(Return);
            t.Menu(TrackerApp.Drums);
            Assert.Equal((1, "House"), (t.Own(1, "MX_OPEN"), t.Name(1)));
            Assert.Equal(1, m.Bus.Read16(t.Block(1) + 4));                      // four channels after the line's
            uint row = t.Block(1) + (uint)t.Symbol("TMG_ROW");
            int[] Row(int n) => [.. Enumerable.Range(0, 16).Select(i => (int)m.Bus.Read8(row + (uint)(n * 48 + 8 + i)))];
            Assert.Equal([64, 0, 0, 0, 64, 0, 0, 0, 64, 0, 0, 0, 64, 0, 0, 0], Row(0));
            // A step let be, another struck, painted along, made softer
            t.Click(140 + 12, 38);
            t.Drag(140 + 25 + 12, 38, 140 + 75 + 12, 38);
            Assert.Equal([0, 48, 48, 48, 64], Row(0)[..5]);
            t.Drag(140 + 100 + 12, 38, 140 + 100 + 12, 38 + 30);
            Assert.InRange(Row(0)[4], 30, 40);
            // The kick's light out: Random is not for it; the hats' volumes from 24 to 58
            t.Click(119, 38);
            var (kick, hats) = (Row(0), Row(3));
            t.Key(R);
            Assert.Equal(kick, Row(0));
            Assert.NotEqual(hats, Row(3));
            Assert.All(Row(3), v => Assert.True(v is 0 or >= 24 and <= 58));
            Assert.Equal(hats.Select(v => v > 0), Row(3).Select(v => v > 0));
            // The kick alone a step later, then all of it earlier
            t.Click(544 + 16 + 7, 38);
            Assert.Equal(kick[..15], Row(0)[1..]);
            var (moved, all) = (Row(0), Row(1));
            t.Click(116 + 7, 187);
            Assert.Equal(moved[1..], Row(0)[..15]);
            Assert.Equal(all[1..], Row(1)[..15]);
            t.Key(Cmd, Z);
            Assert.Equal(all, Row(1));
            // Written: its kit in the song, the line where it was
            var line = t.Cell(0, 0, 0);
            t.Key(Space);
            t.Frames(20);
            t.Key(Return);
            Assert.Equal((1, 2, 5), (t.Own(1, "MX_WRITTEN"), m.Bus.Read16(t.Image + 16), m.Bus.Read16(t.Image + 6)));
            Assert.Equal(line, t.Cell(0, 0, 0));
            Assert.Contains(Enumerable.Range(0, 64), r => t.Cell(0, r, 1) is { Note: 36, Instrument: 2 });
            t.Key(Esc);
            t.Key(Esc);
            Assert.Equal((0, 0), (t.Own(0, "MX_OPEN"), t.Own(1, "MX_OPEN")));
            long Drawn() { var from = NovaLong(m, "frame"); t.Frames(240); return NovaLong(m, "frame") - from; }
            var alone = Drawn();
            t.Menu(TrackerApp.Drums);
            Assert.Equal(("In the pattern now", 1), (t.Name(1), t.Own(1, "MX_WRITTEN")));
            // They take no frames from it as it plays (only the step that plays is drawn again)
            t.Menu(TrackerApp.Line);
            Assert.InRange(Drawn(), alone - 4, 241);
            Assert.Equal(2, t.W("playing"));
        }
        finally { Directory.Delete(dir, true); }
    }

    private static long NovaLong(Machine m, string name) => m.Bus.Read32(0x100000 + (uint)NovaSymbols.Value[name]);

    [Fact]
    public void The_tracker_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "tracker.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "tracker.app")), r.Output);
    }

    [Fact]
    public void A_key_typed_in_the_editor_costs_less_than_a_third_of_a_frame()
    {
        // An app's APP_REDRAW draws its contents again, not its frame and title bar too, and the
        // contents are made white once (it was twice, by the CPU a long at a time): 0.6 of a frame
        var dir = DriveWith("x", []);
        try
        {
            using var m = Boot(dir, "system/apps/editor.app", frames: 90);
            var profiler = m.StartProfiler(0x100000, 2);
            for (var i = 0; i < 40; i++) { m.Input.Text("a"); for (var k = 0; k < 3; k++) m.RunFrame(); }
            var s = profiler.Take();
            Assert.Equal(120, s.Frames);
            var perKey = (double)(s.Total - s.Wait) / 40 / Timing.CyclesPerFrame;
            Assert.InRange(perKey, 0.05, 1.0 / 3);                  // (and it typed: more than nothing)
            Assert.Contains("aaaa", System.Text.Encoding.Latin1.GetString(m.Bus.Ram, 0x100000, 0x4000000));
        }
        finally { Directory.Delete(dir, true); }
    }

    // A text opened in the editor: a double-click on the file after system/ in the drive's window
    private static void OpenInEditor(Machine m)
    {
        void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
        m.Input.MouseMove(221, 90); Frames(2);
        for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
        Frames(20);
    }

    [Fact]
    public void The_editors_scroll_bar_shows_and_pages_both_ways_and_its_thumb_drags()
    {
        var text = string.Join("\n", Enumerable.Range(1, 120).Select(i => $"line {i}")) + "\n";
        var dir = DriveWith("long.txt", System.Text.Encoding.UTF8.GetBytes(text));
        try
        {
            using var m = Boot(dir);
            OpenInEditor(m);
            void Mouse(int x, int y, bool? down = null)
            {
                m.Input.MouseMove(x, y);
                if (down is { } d) m.Input.MouseButton(0, d);
                for (var i = 0; i < 3; i++) m.RunFrame();
            }
            // the line numbers shown (the text beside them has the cursor, which blinks)
            uint[] Text() => [.. Enumerable.Range(95, 195).SelectMany(y => Enumerable.Range(92, 36).Select(x => Pixel(m, x, y)))];
            const uint Thumb = 0xBEC0CA;
            // the editor's window: its text from x 91 and y 92, its scroll bar the 10 pixels at its right
            Assert.Equal(Thumb, Pixel(m, 586, 100));                // the thumb shows, at the top
            var top = Text();
            Mouse(586, 260, true);                                  // below the thumb: a page down
            Mouse(586, 260, false);
            var paged = Text();
            Assert.False(top.SequenceEqual(paged), "a click below the thumb pages down");
            Assert.NotEqual(Thumb, Pixel(m, 586, 100));
            Mouse(586, 96, true);                                   // above it: a page up, to the top again
            Mouse(586, 96, false);
            Assert.True(top.SequenceEqual(Text()), "a click above the thumb pages up");
            Mouse(586, 100, true);                                  // the thumb dragged to the bottom: the end
            Mouse(586, 200);
            Mouse(586, 320);
            Mouse(586, 320, false);
            var end = Text();
            Assert.False(end.SequenceEqual(top) || end.SequenceEqual(paged), "the thumb dragged down shows the end");
            Assert.Equal(Thumb, Pixel(m, 586, 290));
            Mouse(586, 290, true);                                  // and back to the top
            Mouse(586, 150);
            Mouse(586, 40);
            Mouse(586, 40, false);
            Assert.True(top.SequenceEqual(Text()), "the thumb dragged up shows the top");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_editor_keeps_a_line_of_four_byte_letters_and_does_not_save_a_text_it_read_only_part_of()
    {
        // 300 four-byte letters on a line: more bytes than columns shown (each a column)
        var emoji = string.Concat(Enumerable.Repeat("\U0001F600", 300));
        var text = emoji + "\nend\n";
        var dir = DriveWith("smile.txt", System.Text.Encoding.UTF8.GetBytes(text));
        var big = new string('x', 99) + "\n";                       // 1.2 MB: more than the editor reads
        File.WriteAllText(Path.Combine(dir, "zbig.txt"), string.Concat(Enumerable.Repeat(big, 12_000)));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Keys(params int[] codes)
            {
                foreach (var c in codes) { m.Input.KeyDown(c); Frames(1); }
                Frames(2);
                foreach (var c in codes.Reverse()) m.Input.KeyUp(c);
                Frames(3);
            }
            const int Alt = 0xE2, Cmd = 0xE3, S = 0x16, W = 0x1A;
            OpenInEditor(m);
            Frames(10);                                             // drawn a few times
            m.Input.Text("x"); Frames(3);
            Keys(Alt, S);
            Assert.Equal("x" + text, File.ReadAllText(Path.Combine(dir, "smile.txt")));
            Keys(Cmd, W); Frames(10);                               // its window closed

            m.Input.MouseMove(305, 90); Frames(2);                  // zbig.txt: read only in part
            for (var k = 0; k < 2; k++) { m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(2); }
            Frames(30);
            Keys(Alt, S);
            Assert.Equal(1_200_000, new FileInfo(Path.Combine(dir, "zbig.txt")).Length);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Folders_moved_together_onto_a_folder_in_the_same_window_all_go_into_it()
    {
        var dir = DriveWith("a.txt", "a"u8.ToArray());
        foreach (var f in new[] { "alpha", "beta", "zeta" }) Directory.CreateDirectory(Path.Combine(dir, f));
        File.WriteAllText(Path.Combine(dir, "alpha", "in.txt"), "in");
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y, int modifier = 0)
            {
                m.Input.MouseMove(x, y); Frames(40);
                if (modifier != 0) { m.Input.KeyDown(modifier); Frames(1); }
                m.Input.MouseButton(0, true); Frames(2);
                m.Input.MouseButton(0, false); Frames(4);
                if (modifier != 0) { m.Input.KeyUp(modifier); Frames(1); }
                Frames(4);
            }
            const int CmdKey = 0xE3, Alpha = 137, Beta = 221, Zeta = 389, Row = 90;
            // the drive's window: alpha/, beta/, system/, zeta/, a.txt
            Click(Alpha, Row); Click(Beta, Row, CmdKey);            // alpha, and with Cmd beta
            m.Input.MouseMove(Alpha, Row); Frames(40);              // both dragged onto zeta, Cmd held
            m.Input.MouseButton(0, true); Frames(2);                // as the button goes up: moved
            m.Input.MouseMove(300, Row); Frames(2);
            m.Input.MouseMove(Zeta, Row); Frames(2);
            m.Input.KeyDown(CmdKey); Frames(2);
            m.Input.MouseButton(0, false); Frames(4);
            m.Input.KeyUp(CmdKey); Frames(10);
            Assert.Equal(["alpha", "beta"], Directory.GetDirectories(Path.Combine(dir, "zeta")).Select(Path.GetFileName).Order());
            Assert.True(File.Exists(Path.Combine(dir, "zeta", "alpha", "in.txt")));
            Assert.False(Directory.Exists(Path.Combine(dir, "alpha")) || Directory.Exists(Path.Combine(dir, "beta")));
            Assert.True(File.Exists(Path.Combine(dir, "a.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    public static TheoryData<string> Pictures => ["tall", "depth 0", "height 0", "a chunk too long", "a palette too long", "a kind there is not"];

    [Theory]
    [MemberData(nameof(Pictures))]
    public void A_very_tall_picture_is_shown_smaller_and_a_damaged_PNG_is_refused_and_NovaOS_goes_on(string kind)
    {
        var grey = new byte[9 * 8];                                 // 8 × 8, 8 bits of grey a pixel
        var png = kind switch
        {
            "tall" => PngFile(64, 5000, 8, 0, new byte[65 * 5000], []),
            "depth 0" => PngFile(8, 8, 0, 0, grey, []),
            "height 0" => PngFile(8, 0, 8, 0, [], []),
            "a palette too long" => PngFile(8, 8, 8, 3, grey, [("PLTE", new byte[3 * 4000])]),
            "a kind there is not" => PngFile(8, 8, 8, 7, grey, []),
            _ => PngFile(8, 8, 8, 0, grey, []),
        };
        if (kind == "a chunk too long")                             // after IHDR: a length that wraps round
            png = [.. png[..33], 0xFF, 0xFF, 0xFF, 0xF4, (byte)'t', (byte)'E', (byte)'X', (byte)'t', .. png[33..]];
        var dir = DriveWith("pic.png", png);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            OpenSecond(m);
            Frames(kind == "tall" ? 600 : 60);                      // (a tall one takes a while to unpack)
            if (kind == "tall")                                     // its window: the grey picture in it, smaller
                Assert.Contains(Enumerable.Range(100, 200).SelectMany(y => Enumerable.Range(80, 480).Select(x => Pixel(m, x, y))), p => p == 0);
            // NovaOS goes on: its File menu opens (over the picture's window)
            uint[] Under() => [.. Enumerable.Range(22, 60).SelectMany(y => Enumerable.Range(92, 100).Select(x => Pixel(m, x, y)))];
            var before = Under();
            m.Input.MouseMove(101, 8); Frames(3);
            m.Input.MouseButton(0, true); Frames(3);
            m.Input.MouseButton(0, false); Frames(5);
            Assert.False(before.SequenceEqual(Under()), "NovaOS answers: its File menu opens");
        }
        finally { Directory.Delete(dir, true); }
    }
}
