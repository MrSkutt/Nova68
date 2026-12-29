using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Write, NovaOS's word processor (HD/system/apps/write.s): a page 65 letters wide, paragraphs placed left, in
/// the middle or right, letters bold, italic and underlined, saved as an .n68w and printed as the screen shows it.</summary>
[Collection(nameof(CpuCollection))]
public class WriteTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Left = 0x50, Up = 0x52;
    private const int KeyB = 0x05, KeyE = 0x08, KeyI = 0x0C, KeyL = 0x0F, KeyO = 0x12, KeyP = 0x13, KeyR = 0x15, KeyS = 0x16, KeyU = 0x18;

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-write-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        foreach (var f in new[] { "write.app", "printer.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", f), Path.Combine(dir, "system", "apps", f));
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
            M.Host.BootPath = "system/apps/write.app";
            M.Reset();
            Frames(90);
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(2);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(1); } Frames(3); }
        public void Dispose() => M.Dispose();
    }

    private const string Letter = "Dear June, the radio works again. We heard voices from the camp by the river, and they asked for food and doctors. Tell the others that the old road is open as far as the bridge, and that we will meet there when the snow is gone.";

    // The .n68w's text, each letter's style in {} where it changes, each paragraph's place after its end
    private static string Shown(byte[] file)
    {
        Assert.Equal("N68W"u8.ToArray(), file[..4]);
        Assert.Equal((1, 65), (file[4] << 8 | file[5], file[6] << 8 | file[7]));
        var n = file[8] << 24 | file[9] << 16 | file[10] << 8 | file[11];
        Assert.Equal(12 + 2 * n, file.Length);
        var text = System.Text.Encoding.UTF8.GetString(file, 12, n);
        var styles = file[(12 + n)..];
        var shown = new System.Text.StringBuilder();
        int? style = null;
        var at = 0;
        foreach (var r in text.EnumerateRunes())
        {
            var s = styles[at];
            at += r.Utf8SequenceLength;
            if (r.Value == 10) { shown.Append($"|{s >> 4}\n"); continue; }
            if (s != style) { shown.Append($"{{{s}}}"); style = s; }
            shown.Append(r.ToString());
        }
        return shown.ToString();
    }

    [Fact]
    public void A_letter_is_typed_styled_placed_saved_opened_again_and_printed_as_the_screen_shows_it()
    {
        var dir = Drive();
        try
        {
            byte[] printed;
            using (var s = new Session(dir))
            {
                s.Type("A letter from the bunker"); s.Key(KeyE, Cmd);          // in the middle
                s.Key(Return); s.Key(KeyL, Cmd); s.Key(Return);                // the next ones at the left
                s.Type(Letter);
                s.Key(Return); s.Key(Return);
                s.Type("Yours, Pip"); s.Key(KeyR, Cmd);                        // at the right
                for (var i = 0; i < 3; i++) s.Key(Left, Shift);                // "Pip" chosen: bold, italic
                s.Key(KeyB, Cmd); s.Key(KeyI, Cmd);
                s.Key(Up); s.Key(Up); s.Key(Up);                               // up into the letter: "d tha" underlined
                for (var i = 0; i < 5; i++) s.Key(Left, Shift);
                s.Key(KeyU, Cmd);
                s.Key(KeyS, Cmd);                                              // Cmd+S, no file yet: the sheet
                s.Type("letter"); s.Key(Return); s.Frames(20);
                Assert.Equal(
                    "{0}A letter from the bunker|1\n|0\n"
                    + "Dear June, the radio works again. We heard voices from the camp by the river, and they asked for food and doctors. Tell the others that the old road is open as far as the bridge, an{4}d tha{0}t we will meet there when the snow is gone.|0\n|0\n"
                    + "Yours, {3}Pip|2\n",
                    Shown(File.ReadAllBytes(Path.Combine(dir, "letter.n68w"))));
                s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);                                // printed: as the page is
                printed = File.ReadAllBytes(Path.Combine(dir, "Printouts", "letter.prn"));
            }
            var margin = new string(' ', 10);
            Assert.Equal(
                "\u001b@\r\n\r\n\r\n"
                + margin + new string(' ', 20) + "A letter from the bunker\r\n"
                + margin + "\r\n"
                + margin + "Dear June, the radio works again. We heard voices from the camp \r\n"
                + margin + "by the river, and they asked for food and doctors. Tell the \r\n"
                + margin + "others that the old road is open as far as the bridge, an\u001b-1d tha\u001b-0t \r\n"
                + margin + "we will meet there when the snow is gone.\r\n"
                + margin + "\r\n"
                + margin + new string(' ', 55) + "Yours, \u001bE\u001b4Pip\u001bF\u001b5\r\n"
                + string.Concat(Enumerable.Repeat("\r\n", 54 - 8))           // (the page made up: its foot in its place)
                + "\r\n\r\n" + new string(' ', 40) + "- 1 -\r\n\f",
                System.Text.Encoding.UTF8.GetString(printed));
            File.Delete(Path.Combine(dir, "Printouts", "letter.prn"));
            File.Delete(Path.Combine(dir, "system", "novaos.cfg"));            // (NovaOS afresh: not the windows it had)
            using (var s = new Session(dir))                                   // opened again (Cmd+O): the same
            {
                s.Key(KeyO, Cmd);
                s.Type("l"); s.Key(Return); s.Frames(20);
                s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);
                var again = Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single();   // ("letter 2": its PDF is there)
                Assert.Equal(printed, File.ReadAllBytes(again));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_text_is_opened_a_line_a_paragraph_its_tabs_spaces_and_saved_as_text_again()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "notes.txt"), "Shopping\r\n\tbread\r\n\tcandles åäö\r\n");
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd);
            s.Type("n"); s.Key(Return); s.Frames(20);
            s.Key(Up, Cmd);                                                    // the top: "Shopping" in the middle
            s.Key(KeyE, Cmd);
            s.Type("My ");
            s.Key(KeyS, Cmd); s.Frames(10);                                    // saved as text: no places, no styles
            Assert.Equal("My Shopping\n        bread\n        candles åäö\n", File.ReadAllText(Path.Combine(dir, "notes.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Text_is_found_replaced_letters_case_aside_and_the_steps_undone_and_redone()
    {
        const int KeyF = 0x09, KeyZ = 0x1D, Tab = 0x2B, Esc = 0x29;
        var dir = Drive();
        var path = Path.Combine(dir, "notes.txt");
        File.WriteAllText(path, "The river is frozen.\nThe River runs.\n");
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd);
            s.Type("n"); s.Key(Return); s.Frames(20);
            s.Key(KeyF, Cmd);                                                  // the find bar
            s.Type("river"); s.Key(Tab); s.Type("lake");
            s.Key(Return);                                                     // the first found …
            s.Key(Return);                                                     // … replaced, the next found
            s.Key(Return);                                                     // … replaced too
            s.Key(Esc);
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal("The lake is frozen.\nThe lake runs.\n", File.ReadAllText(path));
            s.Key(KeyZ, Cmd);                                                  // the last replacing undone
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal("The lake is frozen.\nThe River runs.\n", File.ReadAllText(path));
            s.Key(KeyZ, Shift, Cmd);                                           // and done again
            s.Type("!!");                                                      // typed on from there: one step
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal("The lake is frozen.\nThe lake!! runs.\n", File.ReadAllText(path));
            s.Key(KeyZ, Cmd);
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal("The lake is frozen.\nThe lake runs.\n", File.ReadAllText(path));
            s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);                                // back to the start
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal("The river is frozen.\nThe River runs.\n", File.ReadAllText(path));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Backspace_and_Delete_take_out_one_letter_wherever_in_the_text()
    {
        const int Backspace = 0x2A, Del = 0x4C, Home = 0x4A;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type("Hello wörldö");                                            // (letters of one byte and of two)
            s.Key(Backspace); s.Key(Backspace); s.Key(Backspace); s.Type("k");
            s.Key(Return);
            for (var i = 0; i < 30; i++) s.Type("åbc defghi ");                // … and far into it: byte 256 and on
            s.Key(Backspace); s.Key(Backspace);
            s.Key(Return); s.Type("x"); s.Key(Backspace); s.Key(Backspace);    // … a line of its own, and back
            s.Key(Home); s.Key(Del);
            s.Key(KeyS, Cmd); s.Type("back"); s.Key(Return); s.Frames(20);
            var all = string.Concat(Enumerable.Repeat("åbc defghi ", 30))[..^2];
            var text = File.ReadAllBytes(Path.Combine(dir, "back.n68w"));
            var n = (text[8] << 24) | (text[9] << 16) | (text[10] << 8) | text[11];
            var got = System.Text.Encoding.UTF8.GetString(text, 12, n);
            var line = got.Split('\n');
            Assert.Equal("Hello wörk", line[0]);
            Assert.Equal(all.Length - 1, line[1].Length);                      // (one letter gone at its last line's start)
            Assert.StartsWith("åbc defghi åbc", line[1]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Page_Setup_gives_a_header_a_footer_with_its_page_number_and_double_lines_kept_in_the_file()
    {
        const int Tab = 0x2B, Backspace = 0x2A;
        var dir = Drive();
        try
        {
            void Click(Session s, int x, int y) { s.M.Input.MouseMove(x, y); s.Frames(20); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20); }
            using (var s = new Session(dir))
            {
                for (var p = 0; p < 70; p++) { s.Type($"Line {p + 1} of a long letter."); s.Key(Return); }
                Click(s, 308, 8); Click(s, 330, 77);                           // Write → Page Setup...
                s.Type("Letter to Hedda"); s.Key(Tab);
                for (var i = 0; i < 5; i++) s.Key(Backspace);                  // "- # -" taken away
                s.Type("Page #");
                Click(s, 425, 218); Click(s, 400, 279);                        // Double, OK
                s.Key(KeyS, Cmd); s.Type("long"); s.Key(Return); s.Frames(20);
            }
            File.Delete(Path.Combine(dir, "system", "novaos.cfg"));
            using (var s = new Session(dir))                                   // opened again: the same, printed
            {
                s.Key(KeyO, Cmd); s.Type("lo"); s.Key(Return); s.Frames(20);
                s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(90);
                var pages = System.Text.Encoding.UTF8.GetString(File.ReadAllBytes(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single())).Split('\f');
                Assert.Equal(4, pages.Length);                                 // 70 lines, 27 a page: three
                Assert.StartsWith("\u001b@\r\n" + new string(' ', 35) + "Letter to Hedda\r\n\r\n\u001bA\u0018", pages[0]);
                Assert.EndsWith("\u001b2\r\n\r\n" + new string(' ', 39) + "Page 2\r\n", pages[1]);
                Assert.Equal(27, pages[1].Split("of a long letter.").Length - 1);
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Page_Setup_gives_a_narrower_line_laid_out_kept_in_the_file_and_printed_in_the_middle()
    {
        var dir = Drive();
        try
        {
            void Click(Session s, int x, int y) { s.M.Input.MouseMove(x, y); s.Frames(20); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20); }
            using (var s = new Session(dir))
            {
                s.Type(Letter);
                Click(s, 308, 8); Click(s, 330, 77);                           // Write → Page Setup...
                Click(s, 259, 244); Click(s, 400, 279);                        // 50, OK
                s.Key(KeyS, Cmd); s.Type("narrow"); s.Key(Return); s.Frames(20);
            }
            var file = File.ReadAllBytes(Path.Combine(dir, "narrow.n68w"));
            Assert.Equal(50, file[6] << 8 | file[7]);
            File.Delete(Path.Combine(dir, "system", "novaos.cfg"));
            using (var s = new Session(dir))                                   // opened again: 50, printed so
            {
                s.Key(KeyO, Cmd); s.Type("na"); s.Key(Return); s.Frames(20);
                s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(90);
                var lines = System.Text.Encoding.UTF8.GetString(File.ReadAllBytes(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single()))
                    .Split("\r\n").Where(l => l.Contains("radio") || l.Contains("bridge") || l.Contains("food")).ToList();
                Assert.NotEmpty(lines);
                foreach (var l in lines)
                {
                    Assert.StartsWith(new string(' ', 17), l);                 // (85 − 50) / 2 in
                    Assert.InRange(l.TrimEnd().Length - 17, 40, 50);
                }
                Assert.Equal("Dear June, the radio works again. We heard voices", lines[0].Trim());
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    // What is typed is seen: black letters on the page, and none where nothing is (the tests above
    // read the file, and were as glad when the page stayed white)
    [Fact]
    public void What_is_typed_is_drawn_on_the_page()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            int Black(int x0, int y0, int x1, int y1)
            {
                var n = 0;
                for (var y = y0; y < y1; y++)
                    for (var x = x0; x < x1; x++)
                        if ((s.M.Screen[y * s.M.Video.ScreenWidth + x] & 0xFF_FFFF) == 0) n++;
                return n;
            }
            s.Type("Hello there"); s.Key(Return); s.Key(Return); s.Type("Yours"); s.Frames(40);
            Assert.InRange(Black(140, 140, 300, 160), 60, 400);                // the first line's letters
            Assert.Equal(0, Black(140, 162, 300, 170));                        // the empty line
            Assert.InRange(Black(140, 172, 300, 184), 20, 300);                // the third
        }
        finally { Directory.Delete(dir, true); }
    }
}
