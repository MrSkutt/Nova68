using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Write's spelling (HD/system/apps/write_spell.i): words not in a language's list underlined in red, gone through
/// with Cmd+K and its bar or the right button's menu, the words they may be, those ignored and those learned; and the list
/// itself (HD/system/words, tools/assets/system/make_words.py).</summary>
[Collection(nameof(CpuCollection))]
public class WriteSpellTests
{
    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Esc = 0x29, Tab = 0x2B, Home = 0x4A, Up = 0x52;
    private const int KeyA = 0x04, KeyK = 0x0E, KeyO = 0x12, KeyS = 0x16, KeyZ = 0x1D;
    private const byte Red = 19;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static readonly Lazy<AssemblyResult> Write = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "write.s"), options);
    });

    private static string Drive(params (string Name, string Text)[] lists)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-spell-{Guid.NewGuid():N}");
        foreach (var d in new[] { "apps", "words" }) Directory.CreateDirectory(Path.Combine(dir, "system", d));
        foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/write.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        foreach (var (name, text) in lists) File.WriteAllText(Path.Combine(dir, "system", "words", name), text);
        return dir;
    }

    private static string Swedish => File.ReadAllText(Path.Combine(Root(), "HD", "system", "words", "Svenska.txt"));
    private static string English => File.ReadAllText(Path.Combine(Root(), "HD", "system", "words", "English.txt"));

    private sealed class Session : IDisposable
    {
        private uint _app;
        public Machine M { get; } = new();

        public Session(string dir)
        {
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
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
            Frames(30);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(1); } Frames(5); }
        public void Press(int x, int y, int button = 0) { M.Input.MouseMove(x, y); Frames(4); M.Input.MouseButton(button, true); Frames(3); M.Input.MouseButton(button, false); Frames(35); }
        public uint At(string label) => _app + (uint)Write.Value.Symbols[label];
        public int Word(string label) => (short)M.Bus.Read16(At(label));
        public int Long(string label) => (int)M.Bus.Read32(At(label));
        public string String(uint at) { var b = new List<byte>(); while (M.Bus.Read8(at) is var c and not 0) { b.Add(c); at++; } return Encoding.UTF8.GetString(b.ToArray()); }
        public string Text { get { var at = (uint)Long("text"); return Encoding.UTF8.GetString(Enumerable.Range(0, Long("len") - 1).Select(i => M.Bus.Read8(at + (uint)i)).ToArray()); } }
        public string Chosen { get { var at = (uint)Long("text"); int a = Long("anchor"), c = Long("cur"); return Encoding.UTF8.GetString(Enumerable.Range(a, Math.Max(0, c - a)).Select(i => M.Bus.Read8(at + (uint)i)).ToArray()); } }
        public string[] Suggested => Enumerable.Range(0, Word("sp_nsugs")).Select(i => String(At("sp_shown") + (uint)i * 96)).ToArray();
        public string Message => Long("msg") is var at and not 0 ? String((uint)at) : "";

        /// <summary>The words underlined in the text's first lines, in the typewriter's letters: by the red under them.</summary>
        public string[] Underlined()
        {
            int x0 = Word("text_x") + WindowX, y0 = Word("page_y0") + WindowY + 10, bpl = 640;
            var screen = M.Bus.Read32(MemoryMap.VideoRegs + Video.Bitmap);
            var found = new List<string>();
            var lines = Enumerable.Range(0, Long("nlines")).Select(i => (int)M.Bus.Read32((uint)Long("lines") + (uint)i * 4)).Append(Long("len")).ToArray();
            var bytes = Encoding.UTF8.GetBytes(Text + "\n");
            for (var l = 0; l + 1 < lines.Length && l < 8; l++)
            {
                var line = Encoding.UTF8.GetString(bytes, lines[l], lines[l + 1] - lines[l]);
                var word = "";
                for (var c = 0; c <= line.Length; c++)
                {
                    var red = c < line.Length && Enumerable.Range(0, 6).Count(dx => new[] { 9, 10, 11, 12 }.Any(dy => M.Bus.Read8(screen + (uint)((y0 + l * 12 + dy) * bpl + x0 + c * 6 + dx)) == Red)) >= 4;
                    if (red) word += line[c];
                    else if (word != "") { found.Add(word); word = ""; }
                }
            }
            return found.ToArray();
        }
        private int WindowX => 91;
        private int WindowY => 92;
    }

    private const string Few = "# a few words\nEnglish\nI\nJune\nMonday\na\nand\ncaf\u00e9\ncan't\nis\nradio\nreceive\nrelieve?\nthe\nto\nwas\nword\nwords\n\u00e5\n\u00e5ng\n\u00f6l\n";

    [Fact]
    public void Words_not_in_the_list_are_underlined_but_not_while_they_are_typed()
    {
        var dir = Drive(("English.txt", Few));
        try
        {
            using var s = new Session(dir);
            s.Type("The radio wsa");
            Assert.Empty(s.Underlined());                                   // (no language in use: off, until it is asked for)
            s.Key(KeyK, Cmd);
            Assert.Equal("wsa", s.Chosen);
            Assert.Equal(["was"], s.Suggested);
            s.Key(Esc);
            Assert.Equal(0, s.Word("sp_bar"));
            Assert.Equal("The radio wsa", s.Text);

            s.Key(KeyA, Cmd);
            s.Type("Teh");
            Assert.Empty(s.Underlined());                                   // being typed
            s.Type(" word, ");
            Assert.Equal(["Teh"], s.Underlined());
            s.Type("radoi");
            Assert.Equal(["Teh"], s.Underlined());
            s.Key(Home);
            Assert.Equal(["Teh", "radoi"], s.Underlined());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    // known: a capital first, 's after it, letters in Latin-1, both apostrophes, words together by hyphens
    [InlineData("The word's caf\u00e9, \u00e5ng \u00d6l \u00c5 Can't can\u2019t the-word-was \u201cwords\u201d", "")]
    // left alone: letters alone, all in capitals, with a digit, addresses, letters Latin-1 has not
    [InlineData("x NASAA rx7ab me@nowher.se www.nowher.org nowher/els some_nam \u0142odz", "")]
    [InlineData("english monday i June june", "english monday june")]       // (names have their capital)
    [InlineData("wrd, (wrod) 'wodr' the-wrod", "wrd wrod wodr wrod")]
    [InlineData("caf\u00e4 \u00e4ng the.", "caf\u00e4 \u00e4ng")]
    public void What_is_looked_up_and_what_is_left_alone(string text, string wrong)
    {
        var dir = Drive(("English.txt", Few));
        try
        {
            using var s = new Session(dir);
            s.Type(text + " ");
            var got = new List<string>();
            s.Key(Home); s.Key(Up, Cmd);
            s.Key(KeyK, Cmd);
            for (var i = 0; i < 10 && s.Word("sp_bar") == 1 && !(got.Count > 0 && s.Long("anchor") <= 0); i++)
            {
                got.Add(s.Chosen);
                var at = s.Long("anchor");
                s.Key(Tab);
                if (s.Long("anchor") <= at) break;                          // (round again)
            }
            Assert.Equal(wrong, string.Join(' ', got));
            if (wrong == "") Assert.Equal("No misspelled words", s.Message);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_bar_goes_from_word_to_word_puts_in_what_is_chosen_and_a_step_undoes_it()
    {
        var dir = Drive(("English.txt", English));
        try
        {
            using var s = new Session(dir);
            s.Type("Definately I recieve teh radio on wensday, and teh parts.");
            s.Key(Home);
            s.Key(KeyK, Cmd);
            Assert.Equal(("Definately", "Definitely"), (s.Chosen, s.Suggested[0]));   // with its capital
            s.Key(Return);
            Assert.Equal(("recieve", "receive"), (s.Chosen, s.Suggested[0]));
            s.Key(0x1F);                                                    // 2: a key without a letter does nothing …
            s.Key(Home); s.Key(KeyK, Cmd);
            Assert.Equal("recieve", s.Chosen);
            var second = s.Suggested[1];
            s.M.Input.Text("2"); s.Frames(40);                              // … its letter chooses the second
            Assert.StartsWith($"Definitely I {second} teh radio", s.Text);
            Assert.Equal(("teh", "the"), (s.Chosen, s.Suggested[0]));
            s.Key(Tab);                                                     // left as it is
            Assert.Equal(("wensday", "Wednesday"), (s.Chosen, s.Suggested[0]));
            s.Key(Return);
            Assert.Equal("teh", s.Chosen);
            Assert.True(s.Long("anchor") > 30);
            s.Key(Return);
            Assert.Equal("teh", s.Chosen);                                  // round from the start: the one left
            Assert.True(s.Long("anchor") < 30);
            s.Key(Return);
            Assert.Equal((0, "No misspelled words"), (s.Word("sp_bar"), s.Message));
            Assert.Equal($"Definitely I {second} the radio on Wednesday, and the parts.", s.Text);
            s.Key(KeyZ, Cmd);
            Assert.Equal($"Definitely I {second} teh radio on Wednesday, and the parts.", s.Text);
            for (var i = 0; i < 4; i++) s.Key(KeyZ, Cmd);
            Assert.Equal("Definately I recieve teh radio on wensday, and teh parts.", s.Text);

            s.Key(Home); s.Key(KeyK, Cmd);                                  // a letter typed is in the word's place
            Assert.Equal("Definately", s.Chosen);
            s.Type("Now");
            Assert.Equal(0, s.Word("sp_bar"));
            Assert.StartsWith("Now I recieve", s.Text);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("teh", "the")]
    [InlineData("hte", "the")]
    [InlineData("adn", "and")]
    [InlineData("recieve", "receive")]
    [InlineData("seperate", "separate")]
    [InlineData("accomodate", "accommodate")]
    [InlineData("neccessary", "necessary")]
    [InlineData("tommorow", "tomorrow")]
    [InlineData("wierd", "weird")]
    [InlineData("begining", "beginning")]
    [InlineData("occured", "occurred")]
    [InlineData("freind", "friend")]
    [InlineData("untill", "until")]
    [InlineData("becuase", "because")]
    [InlineData("goverment", "government")]
    [InlineData("calender", "calendar")]
    [InlineData("grammer", "grammar")]
    [InlineData("intresting", "interesting")]
    [InlineData("english", "English")]
    [InlineData("monday", "Monday")]
    [InlineData("jello", "hello")]
    [InlineData("eceive", "receive")]
    public void Common_mistakes_are_understood(string wrong, string right)
    {
        var dir = Drive(("English.txt", English));
        try
        {
            using var s = new Session(dir);
            s.Type(wrong + " ");
            s.Key(KeyK, Cmd);
            s.Frames(30);
            Assert.Equal(wrong, s.Chosen);
            Assert.Contains(right, s.Suggested);
            Assert.True(Array.IndexOf(s.Suggested, right) < (wrong is "jello" ? 5 : 2), string.Join(' ', s.Suggested));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void What_is_suggested_is_the_likest_there_is()
    {
        // the same measure, without any of the shortcuts, over a list of made-up words near one another
        var random = new Random(68);
        string Made() => new(Enumerable.Range(0, random.Next(2, 9)).Select(_ => "abeilnorst\u00e5"[random.Next(11)]).ToArray());
        var words = Enumerable.Range(0, 3000).Select(_ => Made()).Distinct().OrderBy(w => w, StringComparer.Ordinal).ToArray();
        var list = words.Select((w, i) => (Word: w, Rare: i % 3 == 0)).ToArray();
        var dir = Drive(("English.txt", string.Concat(list.Select(w => w.Word + (w.Rare ? "?" : "") + "\n"))));
        try
        {
            using var s = new Session(dir);
            s.Type("a "); s.Key(KeyK, Cmd);
            for (var n = 0; n < 40; n++)
            {
                var word = Made();
                if (words.Contains(word)) continue;
                s.Key(KeyA, Cmd);
                s.Type(word + " ");
                s.Key(KeyK, Cmd);
                Assert.Equal(word, s.Chosen);
                var far = word.Length <= 3 ? 4 : 8;
                var ranks = list.Where(w => w.Word[0] == word[0] || w.Word[0] == word[1] || w.Word[1] == word[0] || w.Word[1] == word[1])
                    .Where(w => Math.Abs(w.Word.Length - word.Length) <= 2 && Unlike(word, w.Word) <= far)
                    .ToDictionary(w => w.Word, w => Unlike(word, w.Word) * 4 + (w.Rare ? 3 : 0) + (w.Word[0] != word[0] ? 3 : 0));
                var best = ranks.Values.Order().Take(5).ToArray();
                Assert.True(best.SequenceEqual(s.Suggested.Select(w => ranks.GetValueOrDefault(w, -1))), $"{word}: {string.Join(' ', s.Suggested.Select(w => $"{w} {ranks.GetValueOrDefault(w, -1)}"))}, and not {string.Join(' ', ranks.OrderBy(r => r.Value).Take(8).Select(r => $"{r.Key} {r.Value}"))}");
            }
        }
        finally { Directory.Delete(dir, true); }

        static int Unlike(string a, string b)
        {
            static bool V(char c) => "aeiouy\u00e5".Contains(c);
            var d = new int[a.Length + 1, b.Length + 1];
            for (var i = 0; i <= a.Length; i++)
                for (var j = 0; j <= b.Length; j++)
                {
                    if (i == 0 || j == 0) { d[i, j] = 4 * (i + j); continue; }
                    var least = d[i - 1, j - 1] + (a[i - 1] == b[j - 1] ? 0 : V(a[i - 1]) && V(b[j - 1]) ? 3 : 4);
                    least = Math.Min(least, d[i - 1, j] + (i > 1 && a[i - 2] == a[i - 1] ? 2 : 4));
                    least = Math.Min(least, d[i, j - 1] + (j > 1 && b[j - 2] == b[j - 1] ? 2 : 4));
                    if (i > 1 && j > 1 && a[i - 2] == b[j - 1] && a[i - 1] == b[j - 2]) least = Math.Min(least, d[i - 2, j - 2] + 3);
                    d[i, j] = least;
                }
            return d[a.Length, b.Length];
        }
    }

    [Fact]
    public void Words_are_learned_and_ignored_and_the_language_is_kept()
    {
        var dir = Drive(("English.txt", Few), ("Klingon.txt", "nuq\r\nqapla\r\n"));
        try
        {
            using (var s = new Session(dir))
            {
                s.Type("The bl\u00e5ster was wrod and bl\u00e5ster zyx zyx ");
                s.Key(Home); s.Key(KeyK, Cmd);
                Assert.Equal("bl\u00e5ster", s.Chosen);
                int y = 92 + s.Word("page_y1") + 9, right = 91 + s.Word("win_w") - 26;
                s.Press(right - 20, y);                                     // Learn: and on to the next
                Assert.Equal("wrod", s.Chosen);
                Assert.Equal("bl\u00e5ster\n", File.ReadAllText(Path.Combine(dir, "system", "words", "My Words.txt")));
                s.Press(right - 130, y);                                    // Next
                Assert.Equal("zyx", s.Chosen);
                s.Press(right - 70, y);                                     // Ignore: both of them
                Assert.Equal("wrod", s.Chosen);
                s.Key(Esc); s.Key(Home);
                Assert.Equal(["wrod"], s.Underlined());
                Assert.Equal("1English", File.ReadAllText(Path.Combine(dir, "system", "write.cfg")));
            }
            using (var s = new Session(dir))                                // another day: the language and the word learned
            {
                s.Type("The bl\u00e5ster zyx wsa ");
                Assert.Equal(["zyx", "wsa"], s.Underlined());
                Menu(s, 2);                                                 // Klingon (lines that end as Windows ends them)
                s.Key(KeyA, Cmd);
                s.Type("Nuq qapla the bl\u00e5ster ");
                Assert.Equal(["the"], s.Underlined());
                Menu(s, 0);                                                 // Off
                Assert.Empty(s.Underlined());
                Assert.Equal("0Klingon", File.ReadAllText(Path.Combine(dir, "system", "write.cfg")));
            }
            using (var s = new Session(dir))
            {
                s.Type("the ");
                Assert.Empty(s.Underlined());
                s.Key(KeyK, Cmd);                                           // on again: the one used last
                Assert.Equal("the", s.Chosen);
            }
        }
        finally { Directory.Delete(dir, true); }

        // Write → Spelling → its item
        static void Menu(Session s, int item) { s.Press(308, 8); s.M.Input.MouseMove(340, 162); s.Frames(30); s.Press(500, 162 + item * 17); }
    }

    [Fact]
    public void The_right_button_on_a_word_has_what_it_may_be_and_leaves_what_is_chosen()
    {
        var dir = Drive(("English.txt", Few));
        try
        {
            using var s = new Session(dir);
            s.Type("the wrod was recieve the ");
            s.Key(KeyK, Cmd); s.Key(Esc);
            int x = 91 + s.Word("text_x"), y = 92 + s.Word("page_y0") + 10 + 6;
            s.Press(x + 6 * 16, y, 1);                                      // on "recieve"
            Assert.Equal("recieve", s.Chosen);
            Assert.Equal(["receive", "relieve"], s.Suggested);
            s.Key(Esc);
            s.Press(x + 6 * 16, y, 1);
            s.Press(x + 6 * 16 + 15, 30);                                   // the first in the menu (there from the bar down)
            Assert.Equal("the wrod was receive the ", s.Text);
            s.Key(KeyA, Cmd);
            s.Press(x + 6 * 5, y, 1);                                       // in what is chosen: that stays chosen
            Assert.Equal(s.Text, s.Chosen);
            s.Key(Esc);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Without_word_lists_it_says_so()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type("wrod ");
            s.Key(KeyK, Cmd);
            Assert.Equal("There are no word lists in /system/words", s.Message);
            Assert.Empty(s.Underlined());
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>What Write is to do with a list's marks, done simply: the words of the list, and those put together of them.</summary>
    private sealed class Known
    {
        private readonly Dictionary<string, string> _marks = [];
        public Known(string list)
        {
            foreach (var line in list.Split('\n').Where(l => l != "" && l[0] != '#'))
            {
                var end = line.Length;
                while (line[end - 1] < '@' && line[end - 1] != '\'') end--;
                _marks[line[..end]] = line[end..];
            }
        }
        public IReadOnlyDictionary<string, string> Marks => _marks;
        private bool Has(string word, char mark) => _marks.TryGetValue(word, out var m) && m.Contains(mark);
        public bool Alone(string word) => _marks.TryGetValue(word, out var m) ? !m.Contains(';') && !m.Contains('/')
            : word[^1] == 's' && Has(word[..^1], '=') && !Has(word[..^1], ';');
        public bool Is(string word) => Either(word) || Either(char.ToLowerInvariant(word[0]) + word[1..]);
        private bool Either(string word) => Alone(word) || (!_marks.ContainsKey(word) && Joined(word));
        public bool Joined(string word) => Enumerable.Range(2, Math.Max(0, word.Length - 3)).Any(i => Has(word[..i], '<') && Rest(word, i, 2, word[..i]));
        private bool Rest(string word, int i, int parts, string before)
        {
            // a letter there three times where they meet is written twice
            if (i > 1 && word[i - 1] == word[i - 2] && From(word, i - 1, parts, before)) return true;
            if (i < word.Length && i > 1 && word[i] == word[i - 1] && word[i - 1] == word[i - 2]) return false;
            if (i + 1 < word.Length && word[i - 1] == word[i] && word[i] == word[i + 1]) return false;
            return From(word, i, parts, before);
        }
        private bool From(string word, int i, int parts, string before)
        {
            var rest = word[i..];
            if (rest.Length < 3) return false;
            if (rest != before && (Has(rest, '>') || (rest[^1] == 's' && Has(rest[..^1], '>') && Has(rest[..^1], '=')))) return true;
            return parts < 4 && Enumerable.Range(3, Math.Max(0, rest.Length - 4)).Any(j => Has(rest[..j], '<') && Rest(word, i + j, parts + 1, rest[..j]));
        }
    }

    [Fact]
    public void Swedish_words_are_put_together_of_those_in_the_list()
    {
        var known = new Known(Swedish);
        var random = new Random(1230);
        var words = known.Marks.Keys.Where(w => w.Length is > 1 and < 17 && w == w.ToLowerInvariant()).OrderBy(w => w, StringComparer.Ordinal).ToArray();
        var first = words.Where(w => known.Marks[w].Contains('<')).ToArray();
        var last = words.Where(w => known.Marks[w].Contains('>')).ToArray();
        const string letters = "abdefghijklmnoprstuv\u00e5\u00e4\u00f6";
        string Any(string[] of) => of[random.Next(of.Length)];
        string Wrong(string w) { var i = random.Next(w.Length); return random.Next(3) switch { 0 => w.Remove(i, 1), 1 => w.Insert(i, $"{letters[random.Next(letters.Length)]}"), _ => w.Insert(i, w[i..(i + 1)]) }; }
        string[] Made(int n) => Enumerable.Range(0, n).Select(i => (i % 8) switch
        {
            0 => Any(words), 1 => Any(words) + "s", 2 or 3 => Any(first) + Any(last), 4 => Any(first) + Any(first) + Any(last),
            5 => Any(first) + Any(last) + "s", 6 => Wrong(Any(words)), _ => Wrong(Any(first) + Any(last)),
        }).Where(w => w.Length is > 1 and < 40).ToArray();
        var dir = Drive(("Svenska.txt", Swedish));
        try
        {
            File.WriteAllText(Path.Combine(dir, "system", "write.cfg"), "1Svenska");
            using var s = new Session(dir);
            Assert.Equal(1, s.Word("sp_joins"));
            int right = 0, wrong = 0;
            for (var page = 0; page < 18; page++)
            {
                var made = Made(13);
                s.Key(KeyA, Cmd);
                s.Type(string.Join(' ', made) + " .");
                var expected = made.Where(w => !known.Is(w)).ToArray();
                Assert.InRange(s.Long("nlines"), 1, 6);
                Assert.Equal(expected, s.Underlined());
                wrong += expected.Length; right += made.Length - expected.Length;
            }
            Assert.True(wrong > 20 && right > 100, $"{wrong} {right}");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("Det var en g\u00e5ng en liten flicka som bodde i ett hus vid havet. Hon hette Karin.", "")]
    [InlineData("Fotbollsspelaren sk\u00f6t bollen, och barnvaktens kaffebryggare gick s\u00f6nder p\u00e5 k\u00f6ksbordet.", "")]
    [InlineData("H\u00e4lso- och sjukv\u00e5rden, flick- och pojkskola, damfotbollsspelarens tangentbordsgenv\u00e4gar", "")]
    [InlineData("h\u00e4lso och flick", "h\u00e4lso flick")]                       // (parts alone: no words)
    [InlineData("fallucka falllucka mattallrik matttallrik", "falllucka matttallrik")]
    [InlineData("jag skrev ett bref med fell stafning i Stokholm", "bref fell stafning Stokholm")]
    public void Swedish_is_looked_up(string text, string wrong)
    {
        var dir = Drive(("Svenska.txt", Swedish));
        try
        {
            File.WriteAllText(Path.Combine(dir, "system", "write.cfg"), "1Svenska");
            using var s = new Session(dir);
            s.Type(text + " ");
            Assert.Equal(wrong.Split(' ', StringSplitOptions.RemoveEmptyEntries), s.Underlined());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("bref", "brev")]
    [InlineData("stafning", "stavning")]
    [InlineData("intresant", "intressant")]
    [InlineData("tillsamans", "tillsammans")]
    [InlineData("eftesom", "eftersom")]
    [InlineData("kontrolera", "kontrollera")]
    [InlineData("medelande", "meddelande")]
    [InlineData("Svrige", "Sverige")]
    [InlineData("flikcas", "flickas")]                                      // (the list has flicka, and that it may have an s)
    [InlineData("barnvgn", "barnvagn")]                                     // put together: the last part wrong …
    [InlineData("fotbolspelare", "fotbollspelare")]                         // … the first …
    [InlineData("damfotbolsspelare", "damfotbollsspelare")]                 // … and one in the middle
    [InlineData("jultomtnen", "jultomten")]
    [InlineData("matttallrik", "mattallrik")]
    [InlineData("Utbildningsdepartemang", "Utbildningsdepartement")]
    public void Common_Swedish_mistakes_are_understood(string wrong, string right)
    {
        var dir = Drive(("Svenska.txt", Swedish));
        try
        {
            File.WriteAllText(Path.Combine(dir, "system", "write.cfg"), "1Svenska");
            using var s = new Session(dir);
            s.Type(wrong + " ");
            s.Key(KeyK, Cmd);
            s.Frames(150);
            Assert.Equal(wrong, s.Chosen);
            Assert.True(Array.IndexOf(s.Suggested, right) is 0 or 1, string.Join(' ', s.Suggested));
            Assert.Equal(s.Suggested.Length, s.Suggested.Distinct().Count());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_Swedish_list_is_in_order_and_has_what_it_should()
    {
        var lines = Swedish.Split('\n');
        Assert.Equal(["#Svenska", "#compounds"], lines[..2]);
        Assert.Equal("", lines[^1]);
        Assert.StartsWith("# From Den stora svenska ordlistan", lines[2]);
        var words = lines[3..^1];
        Assert.InRange(words.Length, 300_000, 400_000);
        Assert.All(words, w => Assert.Matches("^[A-Za-z\u00c0-\u00ff]+(/|<?>?=?!?;?[?]?)$", w));
        var bare = words.Select(w => w.TrimEnd('/', '<', '>', '=', '!', ';', '?')).ToArray();
        for (var i = 1; i < bare.Length; i++) Assert.True(string.CompareOrdinal(bare[i - 1], bare[i]) < 0, bare[i]);
        Assert.All(bare, w => Assert.True(w.Length < 48, w));
        var known = new Known(Swedish);
        foreach (var w in "och att \u00e5r \u00f6ar flicka flickas Stockholm Stockholms barnvagn fotbollsspelare inbjudan tillsammans jultomtarnas sjuksk\u00f6terskornas".Split(' ')) Assert.True(known.Is(w), w);
        foreach (var w in "nogrann intresant stockholm Stokholm h\u00e4lso stafning eftersomm s\u00e5nn\u00e4".Split(' ')) Assert.False(known.Is(w), w);
        Assert.All(known.Marks.Where(m => m.Value == "/"), m => Assert.True(known.Joined(m.Key), m.Key));   // (only those needed)
    }

    [Fact]
    public void The_English_list_is_in_order_and_has_what_it_should()
    {
        var lines = English.Split('\n');
        Assert.Equal("", lines[^1]);
        var words = lines[..^1].SkipWhile(l => l.StartsWith('#')).ToArray();
        var bare = words.Select(w => w.TrimEnd('?')).ToArray();
        Assert.InRange(words.Length, 80_000, 120_000);
        for (var i = 1; i < bare.Length; i++) Assert.True(string.CompareOrdinal(bare[i - 1], bare[i]) < 0, bare[i]);
        Assert.All(words, w => Assert.Matches(@"^[A-Za-z\u00c0-\u00ff]+('[A-Za-z]+)*\??$", w));
        var all = bare.ToHashSet();
        foreach (var w in "the colour color organise organize Monday English I'm don't can't NovaOS blitter sprite receive".Split(' ')) Assert.Contains(w, all);
        foreach (var w in "teh recieve alot definately wierd".Split(' ')) Assert.DoesNotContain(w, all);
    }
}
