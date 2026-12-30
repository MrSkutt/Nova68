using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Write's fonts and sizes (HD/system/apps/write_fonts.i): each letter has its own, on the screen, in the
/// file's LOOK block and where the lines break; and only the paragraph changed is laid out again.</summary>
[Collection(nameof(CpuCollection))]
public class WriteFontsTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Backspace = 0x2A, Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52;
    private const int KeyA = 0x04, KeyB = 0x05, KeyE = 0x08, KeyO = 0x12, KeyS = 0x16, KeyV = 0x19, KeyX = 0x1B, KeyZ = 0x1D, Comma = 0x36, Period = 0x37;

    // Where the band's popups are, and the rows of the menu under the pointer
    private const int FontX = 420, SizeX = 505, BandY = 108, Row = 17;

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "write.s"), options).Symbols;
    });

    private sealed class Session : IDisposable
    {
        private readonly string _dir = Path.Combine(Path.GetTempPath(), $"nova68-write-{Guid.NewGuid():N}");
        private uint _app;
        public Machine M { get; } = new();

        public Session(bool fonts = true, string? file = null, byte[]? holds = null)
        {
            Directory.CreateDirectory(Path.Combine(_dir, "system", "apps"));
            Directory.CreateDirectory(Path.Combine(_dir, "system", "fonts"));
            foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/write.app" })
                File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(_dir, "system", f));
            if (fonts)
            {
                foreach (var f in new[] { "serif", "serif_bold", "sans", "sans_bold" })
                    File.Copy(Path.Combine(Root(), "HD", "system", "fonts", f + ".n68o"), Path.Combine(_dir, "system", "fonts", f + ".n68o"));
                File.Copy(Path.Combine(Root(), "HD", "system", "fonts", "sans.n68o"), Path.Combine(_dir, "system", "fonts", "Hill Hand.n68o"));
            }
            if (file != null) File.WriteAllBytes(Path.Combine(_dir, file), holds!);
            File.WriteAllText(Path.Combine(_dir, "plain.txt"), "Only letters\n");
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = "system/apps/write.app";
            M.Host.AppLoaded += (_, at) => _app = at;
            M.Reset();
            Frames(90);
        }

        public void Dispose() { M.Dispose(); Directory.Delete(_dir, true); }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(2);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(1); } Frames(3); }
        public void Press(int x, int y, int held = 3) { M.Input.MouseMove(x, y); Frames(4); M.Input.MouseButton(0, true); Frames(held); M.Input.MouseButton(0, false); Frames(3); }
        /// <summary>A row of a popup's menu: the fonts' opens at the pointer, the sizes' is too tall for that and starts under the bar.</summary>
        public void Choose(int x, int row) { Press(x, BandY); Frames(6); Press(x + 20, (x == SizeX ? 30 : BandY + 10) + Row * row); Frames(8); }
        public void Open(string name) { Key(KeyO, Cmd); Frames(10); Type(name); Key(Return); Frames(40); }
        public byte[] Save(string? name = null)
        {
            Key(KeyS, Cmd); if (name != null) { Type(name); Key(Return); }
            Frames(20);
            return File.ReadAllBytes(Directory.GetFiles(_dir, "*.n68w").Single());
        }
        private uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Long(string name) => (int)M.Bus.Read32(At(name));
        public int Word(string name, int i = 0) => (short)M.Bus.Read16(At(name) + (uint)(2 * i));
        private byte[] Table(string name, int n) => Enumerable.Range(0, n).Select(i => (byte)M.Bus.Read8((uint)(Long(name) + i))).ToArray();
        public string Text => System.Text.Encoding.UTF8.GetString(Table("text", Long("len")));
        public string Chosen { get { var (a, b) = (Math.Min(Long("cur"), Long("anchor")), Math.Max(Long("cur"), Long("anchor"))); return System.Text.Encoding.UTF8.GetString(Table("text", b)[a..]); } }
        /// <summary>The letters' looks, where they change: how many × look.</summary>
        public string Looks => Runs(Table("looks", Long("len")));
        /// <summary>The text as it is laid out: each line's start, place, baseline, height, how far down it is, its page.</summary>
        public string Lines
        {
            get
            {
                var n = Long("nlines");
                var (starts, tops, pages) = (Table("lines", 4 * n), Table("ltop", 4 * n + 4), Table("lpage", 2 * n));
                return $"{Convert.ToHexString(starts)} {Convert.ToHexString(Table("lalign", n))} {Convert.ToHexString(Table("lbase", n))} {Convert.ToHexString(Table("lown", n))} "
                    + $"{Convert.ToHexString(Table("lhigh", n))} {Convert.ToHexString(tops)} {Convert.ToHexString(pages)}";
            }
        }
        public int LineTall(int line) => (byte)M.Bus.Read8((uint)(Long("lhigh") + line));
        /// <summary>How many pixels of the page are not its white.</summary>
        public int Ink(int x, int y, int w, int h)
        {
            var ink = 0;
            for (var v = y; v < y + h; v++) for (var u = x; u < x + w; u++) if ((M.Screen[v * M.Video.ScreenWidth + u] & 0xFFFFFF) != 0xFFFFFF) ink++;
            return ink;
        }
    }

    private static string Runs(byte[] b)
    {
        var s = "";
        for (int i = 0, j; i < b.Length; i = j) { for (j = i; j < b.Length && b[j] == b[i]; j++) { } s += $"{j - i}×{b[i]:X2} "; }
        return s.TrimEnd();
    }

    [Fact]
    public void The_Format_menu_has_the_fonts_and_the_sizes_beside_it_and_ticks_one_place()
    {
        using var s = new Session();
        s.Type("Hill"); s.Key(KeyA, Cmd);
        int Row(string first, int i) => s.Word(first, 3 * i);
        Assert.Equal((0x7FFE, 0x7FFE), (Row("mi_bold", 4), Row("mi_bold", 5)));         // (MENU_SUB: not lost by the ticks, as in 0.17.1)
        int[] Ticks() => [.. new[] { 0, 1, 2, 7, 8, 9 }.Where(i => (Row("mi_bold", i) & 0x4000) != 0)];
        Assert.Equal([7], Ticks());
        s.Key(0x08, Cmd); s.Key(0x05, Cmd); Assert.Equal([0, 8], Ticks());              // in the middle, bold
        s.Key(0x15, Cmd); s.Key(0x05, Cmd); Assert.Equal([9], Ticks());                 // at the right

        s.Key(Down, Cmd); s.Key(Return); s.Key(0x05, Cmd); s.Key(Period, Cmd, Shift);   // bold and then larger, before anything is typed: both
        s.Type("News");
        Assert.Contains(0, Ticks());
        Assert.EndsWith("×15", s.Looks);
    }

    [Fact]
    public void A_font_and_a_size_are_chosen_shown_kept_in_the_file_and_undone()
    {
        byte[] file;
        using (var s = new Session())
        {
            s.Type("Hill News"); s.Key(Return);
            Assert.Equal("11×00", s.Looks);                                     // the typewriter's, as always
            Assert.Equal((12, 12), (s.LineTall(0), s.LineTall(1)));
            s.Key(Up); s.Key(KeyA, Cmd);                                 // (all but the text's last end)
            s.Choose(FontX, 2);                                                 // Sans
            Assert.Equal("10×20 1×00", s.Looks);
            s.Choose(SizeX, 9);                                                 // 24 points
            Assert.Equal("10×29 1×00", s.Looks);
            Assert.InRange(s.LineTall(0), 28, 32);
            s.Key(Period, Cmd, Shift); Assert.Equal("10×2A 1×00", s.Looks);          // larger, smaller
            s.Key(Comma, Cmd, Shift); s.Key(Comma, Cmd, Shift); Assert.Equal("10×28 1×00", s.Looks);
            s.Key(KeyZ, Cmd); Assert.Equal("10×29 1×00", s.Looks);
            s.Key(Down, Cmd); s.Choose(FontX, 1); s.Choose(SizeX, 4);           // on in 12-point Serif
            s.Type("Ice on the river.");
            Assert.Equal("10×29 18×10", s.Looks);
            s.Choose(FontX, 3); s.Type(" Yes!");                                // the drive's own font: the text's first
            Assert.Equal("10×29 17×10 5×30 1×10", s.Looks);
            file = s.Save("news");
        }
        var n = file[8] << 24 | file[9] << 16 | file[10] << 8 | file[11];
        Assert.Equal((byte)1, file[5]);
        var look = file.AsSpan(12 + 2 * n);
        Assert.Equal("LOOK", System.Text.Encoding.ASCII.GetString(look[..4]));
        Assert.Contains("Hill Hand\0", System.Text.Encoding.ASCII.GetString(look[..^n]));
        Assert.Equal("10×29 17×10 5×30 1×10", Runs(look[^n..].ToArray()));

        using (var s = new Session(file: "news.n68w", holds: file))             // opened: the same, and saved the same
        {
            s.Open("news");
            Assert.Equal("10×29 17×10 5×30 1×10", s.Looks);
            Assert.InRange(s.LineTall(0), 28, 32);
            Assert.InRange(s.Ink(152, 146, 100, 32), 300, 2500);                // (the headline: large letters)
            s.Type("x"); s.Key(Backspace);
            Assert.Equal(file, s.Save());
        }
        using (var s = new Session())                                           // a plain text: the typewriter's
        {
            s.Open("plain");
            Assert.Equal(("Only letters\n", "13×00", 12), (s.Text, s.Looks, s.LineTall(0)));
        }
        using (var s = new Session(fonts: false, file: "news.n68w", holds: file))   // without the fonts: its text, and they are not lost
        {
            s.Open("news");
            Assert.StartsWith("Hill News\nIce on the river. Yes!", s.Text);
            Assert.True(s.Ink(152, 146, 100, 40) > 50);
            s.Type("x"); s.Key(Backspace);
            Assert.Equal(file, s.Save());
        }
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    [InlineData(3)]
    public void What_is_changed_is_laid_out_as_all_of_the_text_would_be(int seed)
    {
        var r = new Random(seed);
        using var s = new Session();
        for (var p = 0; p < 9; p++)
        {
            for (var w = r.Next(1, 30); w > 0; w--) s.Type(new string((char)('a' + r.Next(26)), r.Next(1, 10)) + " ");
            s.Key(Return);
        }
        s.Save("text");
        for (var step = 0; step < 45; step++)
        {
            for (var j = r.Next(5); j > 0; j--) s.Key(r.Next(5) switch { 0 => Up, 1 => Down, 2 => 0x4B, 3 => 0x4E, _ => Left });
            var what = r.Next(9);
            if (what is >= 2 and <= 5) { s.M.Input.KeyDown(Shift); for (var j = r.Next(1, 7); j > 0; j--) s.Key(r.Next(3) == 0 ? Down : Right); s.M.Input.KeyUp(Shift); s.Frames(2); }
            switch (what)
            {
                case 0: s.Type("wörd "); break;
                case 1: s.Key(Return); break;
                case 2: s.Key(KeyX, Cmd); break;
                case 3: s.Key(Period, Cmd, Shift); break;
                case 4: s.Key(KeyB, Cmd); break;
                case 5: s.Key(KeyE, Cmd); break;
                case 6: s.Key(KeyV, Cmd); break;
                case 7: s.Key(KeyZ, Cmd); break;
                default: s.Key(Backspace); break;
            }
            s.Frames(12);
        }
        var (lines, text, looks) = (s.Lines, s.Text, s.Looks);
        s.Save(); s.Open("text");                                               // opened: all of it laid out
        Assert.Equal(text, s.Text);
        Assert.Equal(looks, s.Looks);
        Assert.Equal(lines, s.Lines);
    }

    [Fact]
    public void A_double_click_chooses_a_word_and_goes_on_by_words_while_held()
    {
        using var s = new Session();
        s.Type("Nova News is here");
        s.Press(168, 152); s.Press(168, 152, 9);                                // (held a while: still the word)
        Assert.Equal("Nova", s.Chosen);
        s.Frames(60);
        s.Press(190, 152); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseMove(212, 152); s.Frames(5);
        Assert.Equal("News is", s.Chosen);
        s.M.Input.MouseMove(160, 152); s.Frames(5); s.M.Input.MouseButton(0, false); s.Frames(5);
        Assert.Equal("Nova News", s.Chosen);
    }
}
