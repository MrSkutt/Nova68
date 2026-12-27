using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Show, NovaOS's slides (HD/system/apps/show.s): a title page and a slide of points typed in and saved as
/// the text a .show is, a show opened and its slides duplicated, moved and deleted, its layout, theme and font chosen in
/// the bar, its letters drawn from the outline fonts with smooth edges, and the slides shown one after the other.</summary>
[Collection(nameof(CpuCollection))]
public class ShowTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Esc = 0x29, Backspace = 0x2A, Tab = 0x2B, Right = 0x4F, Down = 0x51,
        PageUp = 0x4B, F5 = 0x3E, KeyD = 0x07, KeyN = 0x11, KeyO = 0x12, KeyS = 0x16;
    // Its bar, in its window's contents
    private const int BarY = 16, LayoutText = 88 + 2 * 54 + 27, ThemeNext = 316 + 116 - 10, Serif = 448;

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-show-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "fonts"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "show.app"), Path.Combine(dir, "system", "apps", "show.app"));
        foreach (var f in new[] { "serif", "serif_bold", "sans", "sans_bold" })
            File.Copy(Path.Combine(Root(), "HD", "system", "fonts", f + ".n68o"), Path.Combine(dir, "system", "fonts", f + ".n68o"));
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public readonly int X, Y;                       // its window's contents on the screen
        public Session(string dir)
        {
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.BootPath = "system/apps/show.app";
            M.Reset();
            Frames(120);
            var (top, left) = NovaOSTests.FrontOrigin(M);
            X = left; Y = top;
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Click(int x, int y) { M.Input.MouseMove(X + x, Y + y); Frames(40); M.Input.MouseButton(0, true); Frames(2); M.Input.MouseButton(0, false); Frames(10); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(4);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(4);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(3); } Frames(4); }
        public void SaveAs(string name) { Key(KeyS, Cmd, Shift); Frames(10); Type(name); Key(Return); Frames(30); }
        public void Open(string name) { Key(KeyO, Cmd); Frames(10); Type(name); Key(Return); Frames(60); }
        public uint Pixel(int x, int y) => M.Screen[y * M.Video.ScreenWidth + x] & 0xFFFFFF;
        public void Dispose() => M.Dispose();
    }

    private const string Talk =
        "NovaOS Show 1\ntheme 0\nserif 0\n" +
        "\n--- title\n# One\n| The first\n" +
        "\n--- bullets\n# Two\n- A point\n  - Under it\n" +
        "\n--- text\n# Three\n| A line\n| Another\n";

    [Fact]
    public void Slides_typed_in_are_saved_as_a_text()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Key(Return); s.Type("Nova 68");                   // the title page: its title, Return its text
            s.Key(Return); s.Type("Smörgåsbord");
            s.Key(Esc);
            s.Key(KeyN, Cmd); s.Type("Why");                    // a slide of points after it, its title typed in
            s.Key(Return); s.Type("First");
            s.Key(Return); s.Key(Tab); s.Type("Under it");      // Tab: a point under the one above …
            s.Key(Return); s.Type("And this");                  // … Return another there …
            s.Key(Return); s.Key(Tab, Shift); s.Type("Secondx"); // … Shift+Tab back
            s.Key(Backspace);
            s.Key(Esc);
            s.SaveAs("talk");
            Assert.Equal(
                "NovaOS Show 1\ntheme 0\nserif 0\n" +
                "\n--- title\n# Nova 68\n| Smörgåsbord\n" +
                "\n--- bullets\n# Why\n- First\n  - Under it\n  - And this\n- Second\n",
                File.ReadAllText(Path.Combine(dir, "talk.show"), Encoding.UTF8));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_show_opened_has_its_slides_duplicated_moved_and_deleted_and_its_looks_chosen()
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "talk.show"), Talk);
            using var s = new Session(dir);
            s.Open("talk");
            s.SaveAs("same");                                   // saved as it was read
            Assert.Equal(Talk, File.ReadAllText(Path.Combine(dir, "same.show")));
            s.Key(KeyD, Cmd);                                   // One, One, Two, Three: the second chosen
            s.Key(Down, Cmd);                                   // One, Two, One, Three: the third chosen
            s.Key(Down);                                        // Three chosen …
            s.Key(Backspace, Cmd);                              // … and deleted: the last chosen
            s.Click(LayoutText, BarY);                          // its layout: Text
            s.Click(ThemeNext, BarY);                           // the theme after Paper: Night
            s.Click(Serif, BarY);
            s.Key(PageUp);                                      // Two …
            s.Click(400, 56); s.Type("!");                     // … a press in its title: typed at its end
            s.Key(Esc);
            s.Key(KeyS, Cmd); s.Frames(30);
            Assert.Equal(
                "NovaOS Show 1\ntheme 1\nserif 1\n" +
                "\n--- title\n# One\n| The first\n" +
                "\n--- bullets\n# Two!\n- A point\n  - Under it\n" +
                "\n--- text\n# One\n| The first\n",
                File.ReadAllText(Path.Combine(dir, "same.show")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Its_letters_are_drawn_from_the_outlines_with_smooth_edges_in_the_themes_colours()
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "talk.show"), Talk);
            using var s = new Session(dir);
            s.Open("talk");
            // The slide shown large: 200 × 150 at 252, 44 in the contents; a miniature 80 × 60 at 18, 40
            Dictionary<uint, int> Colours(int x, int y, int w, int h)
            {
                var seen = new Dictionary<uint, int>();
                for (var j = 0; j < h; j++)
                    for (var i = 0; i < w; i++) { var c = s.Pixel(s.X + x + i, s.Y + y + j); seen[c] = seen.GetValueOrDefault(c) + 1; }
                return seen;
            }
            var large = Colours(252, 44, 200, 130);
            var paper = large.MaxBy(c => c.Value).Key;
            Assert.Equal(0xFFFFFFu, paper);                                     // Paper's ground
            Assert.True(large.ContainsKey(0x003380), "the title's ink");        // … and its title's blue
            Assert.True(large.Count >= 6, $"{large.Count} colours: the edges between");
            Assert.InRange(large.Where(c => c.Key != paper).Sum(c => c.Value), 300, 4000);
            var small = Colours(18, 40, 80, 50);
            Assert.InRange(small.Where(c => c.Key != paper).Sum(c => c.Value), 40, 900);   // the same, small

            s.Click(ThemeNext, BarY);                                           // Night: dark, its title yellow
            var night = Colours(252, 44, 200, 130);
            Assert.Equal(0x000040u, night.MaxBy(c => c.Value).Key);
            Assert.True(night.ContainsKey(0xFFCC00), "Night's title");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Play_shows_the_slides_one_after_the_other_as_large_as_the_screen_has_room_for()
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "talk.show"), Talk);
            using var s = new Session(dir);
            s.Open("talk");
            int w = s.M.Video.ScreenWidth;
            int White(int y) { var n = 0; for (var x = 0; x < w; x++) if (s.Pixel(x, y) == 0xFFFFFF) n++; return n; }
            var before = White(200);
            s.Key(F5); s.Frames(30);
            Assert.Equal(0x000000u, s.Pixel(40, 200));                          // black beside the slide …
            Assert.True(White(200) > before + 40, "the slide larger");         // … which is larger than it was
            s.Key(Right); s.Frames(10);                                         // the second …
            s.Key(Right); s.Frames(10);                                         // … the third
            s.Key(Backspace); s.Frames(10);                                     // back: the second
            s.Key(Esc); s.Frames(30);
            Assert.NotEqual(0x000000u, s.Pixel(40, 200));                       // its window as it was
            s.Key(Return); s.Type("?"); s.Key(Esc);                             // the slide chosen: the one it was left at
            s.SaveAs("after");
            Assert.Contains("# Two?\n", File.ReadAllText(Path.Combine(dir, "after.show")));
            s.Key(F5); s.Frames(30);                                            // from the second: after the last it ends
            s.Key(Right); s.Frames(10);
            Assert.Equal(0x000000u, s.Pixel(40, 200));
            s.Key(Right); s.Frames(30);
            Assert.NotEqual(0x000000u, s.Pixel(40, 200));
        }
        finally { Directory.Delete(dir, true); }
    }
}
