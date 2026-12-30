using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Show, NovaOS's slides (HD/system/apps/show.s): a title page and a slide of points typed in and saved as
/// the text a .show is, a show opened and its slides duplicated, moved and deleted, its layout, theme and font chosen in
/// the bar, its letters drawn from the outline fonts with smooth edges, the slides shown one after the other, and
/// the pictures on them (show_picture.i).</summary>
[Collection(nameof(CpuCollection))]
public partial class ShowTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Esc = 0x29, Backspace = 0x2A, Tab = 0x2B, Right = 0x4F, Down = 0x51, Up = 0x52, Home = 0x4A,
        PageUp = 0x4B, PageDown = 0x4E, F5 = 0x3E, KeyD = 0x07, KeyI = 0x0C, KeyN = 0x11, KeyO = 0x12, KeyS = 0x16, KeyV = 0x19;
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

    [Fact]
    public void Play_has_the_whole_screen_and_shows_a_picture_in_colours_NovaOS_does_not_have()
    {
        var dir = Drive();
        try
        {
            // 480 × 360: a slide of its own, a pixel for a pixel; and one under a title, half of it see-through
            var photo = new uint[480 * 360];
            for (var y = 0; y < 360; y++)
                for (var x = 0; x < 480; x++) photo[y * 480 + x] = 0xFF000000 | (uint)(x / 2) << 16 | (uint)(y / 2) << 8 | (uint)((x + y) & 255);
            File.WriteAllBytes(Path.Combine(dir, "photo.png"), BasicTests.MakePng(480, 360, photo));
            File.WriteAllBytes(Path.Combine(dir, "clear.png"), BasicTests.MakePng(40, 40,
                [.. Enumerable.Range(0, 1600).Select(i => i % 40 < 20 ? 0u : 0xFF123457u)]));
            File.WriteAllText(Path.Combine(dir, "talk.show"), "NovaOS Show 1\ntheme 1\nserif 0\n\n--- text\n# \n! photo.png\n\n--- bullets\n# Two\n! clear.png\n\n--- bullets\n# Three\n- A point\n");
            using var s = new Session(dir);
            uint Mode() => s.M.Video.Read(Video.Mode, 2) & 0xFF;
            void Until(uint mode) { for (var i = 0; i < 600 && Mode() != mode; i++) s.Frames(1); Assert.Equal(mode, Mode()); s.Frames(3); }
            void Photo()
            {
                for (var y = 0; y < 360; y++)
                    for (var x = 0; x < 640; x++)
                        Assert.Equal(x is < 80 or >= 560 ? 0 : photo[y * 480 + x - 80] & 0xFFFFFF, s.Pixel(x, y));
            }
            s.Open("talk"); s.Frames(120);
            Assert.Equal(1u, Mode());
            var window = s.M.Screen.AsSpan(640 * 20).ToArray();
            s.Key(F5); Until(7);
            Photo();
            s.Key(Right); s.Frames(60);
            Assert.Equal(Night, s.Pixel(100, 340));                             // the slide's ground, and through the picture
            var own = Enumerable.Range(0, 640 * 360).Where(i => s.Pixel(i % 640, i / 640) == 0x123457).ToArray();
            Assert.NotEmpty(own);
            var (left, right, high) = (own.Min(i => i % 640), own.Max(i => i % 640) + 1, own.Length / (own.Max(i => i % 640) + 1 - own.Min(i => i % 640)));
            Assert.InRange(high, (right - left) * 2 - 4, (right - left) * 2 + 4);
            Assert.Equal(Night, s.Pixel(left - 20, own[own.Length / 2] / 640));
            // The right button goes back, the left one on; after the last slide the window as it was, but at that slide
            void Click(int button) { s.M.Input.MouseButton(button, true); s.Frames(3); s.M.Input.MouseButton(button, false); s.Frames(60); }
            Click(1);
            Photo();
            Click(0); Click(0);
            Assert.Equal(7u, Mode());
            Assert.DoesNotContain(0x123457u, Enumerable.Range(0, 640 * 360).Select(i => s.Pixel(i % 640, i / 640)));
            Click(0);
            Until(1);
            s.Key(PageUp); s.Key(PageUp); s.Frames(120);
            Assert.Equal(window, s.M.Screen.AsSpan(640 * 20).ToArray());
            // Esc ends it, anywhere
            s.Key(F5); Until(7);
            s.Key(Esc); Until(1);
            s.Frames(120);
            Assert.Equal(window, s.M.Screen.AsSpan(640 * 20).ToArray());
        }
        finally { Directory.Delete(dir, true); }
    }

    private const uint Night = 0x000040, Red = 0xFF0000, Blue = 0x0000FF;

    /// <summary>A picture whose left half is red and its right half blue; a strip at its top see-through.</summary>
    private static byte[] Halves(int w, int h, int clear = 0) => BasicTests.MakePng(w, h,
        Enumerable.Range(0, w * h).Select(i => i / w < clear ? 0u : 0xFF000000 | (i % w < w / 2 ? Red : Blue)).ToArray());

    /// <summary>The slide shown large (200 × 150 at 252, 44 in the contents): where a colour is on it, in its pixels.</summary>
    private static (int X, int Y, int W, int H) Where(Session s, params uint[] colours)
    {
        int left = 999, top = 999, right = -1, bottom = -1;
        for (var y = 0; y < 150; y++)
            for (var x = 0; x < 200; x++)
                if (colours.Contains(s.Pixel(s.X + 252 + x, s.Y + 44 + y))) (left, top, right, bottom) = (Math.Min(left, x), Math.Min(top, y), Math.Max(right, x), Math.Max(bottom, y));
        return right < 0 ? (0, 0, 0, 0) : (left, top, right + 1 - left, bottom + 1 - top);
    }

    [Fact]
    public void A_picture_has_the_room_its_slide_leaves_it()
    {
        var dir = Drive();
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "wide.png"), Halves(80, 40));
            File.WriteAllBytes(Path.Combine(dir, "hål i.png"), Halves(40, 40, clear: 20));
            var talk = "NovaOS Show 1\ntheme 1\nserif 0\n" +
                "\n--- text\n# \n! wide.png\n" +
                "\n--- bullets\n# Wide\n! wide.png\n" +
                "\n--- bullets\n# Beside\n! wide.png\n- A point\n  - Under it\n" +
                "\n--- title\n# A page\n! wide.png\n| Its text\n" +
                "\n--- text\n# Clear\n! hål i.png\n" +
                "\n--- text\n# None\n! nowhere.png\n| Text\n";
            File.WriteAllText(Path.Combine(dir, "talk.show"), talk);
            using var s = new Session(dir);
            s.Open("talk"); s.Frames(30);
            // Alone: all the slide's width (it has a frame), in its middle, the two halves whole, and no hints
            Assert.Equal((1, 23, 198, 99), Where(s, Red, Blue));
            Assert.Equal((1, 23, 99, 99), Where(s, Red));
            for (var y = 2; y < 100; y++) Assert.Equal(y < 23 ? Night : Red, s.Pixel(s.X + 252 + 20, s.Y + 44 + y));
            // Under a title: as wide as the words may be; beside a text the right half of that; on a title page above the title
            s.Key(PageDown); s.Frames(30);
            var under = Where(s, Red, Blue);
            Assert.InRange(under.W, 165, 180); Assert.InRange(under.H, under.W / 2 - 1, under.W / 2 + 1); Assert.InRange(under.Y, 30, 60);
            s.Key(PageDown); s.Frames(30);
            var beside = Where(s, Red, Blue);
            Assert.InRange(beside.W, 78, 90); Assert.InRange(beside.X + beside.W, under.X + under.W - 1, under.X + under.W + 1);
            s.Key(PageDown); s.Frames(30);
            var above = Where(s, Red, Blue);
            Assert.InRange(above.X * 2 + above.W, 198, 202); Assert.InRange(above.Y + above.H, 60, 80);
            // See-through: the slide's ground
            s.Key(PageDown); s.Frames(30);
            var half = Where(s, Red, Blue);
            Assert.InRange(half.W, half.H * 2 - 2, half.H * 2 + 2);
            for (var y = 2; y < half.H - 2; y++) Assert.Equal(Night, s.Pixel(s.X + 252 + half.X + 4, s.Y + 44 + half.Y - 1 - y));
            // One there is not: said where it would be
            s.Key(PageDown); s.Frames(30);
            Assert.Equal((0, 0, 0, 0), Where(s, Red, Blue));
            // Saved as it was read; and as large as there is room for in Play
            s.SaveAs("same"); 
            Assert.Equal(talk, File.ReadAllText(Path.Combine(dir, "same.show")));
            for (var i = 0; i < 5; i++) s.Key(PageUp);
            s.Key(F5); s.Frames(40);
            int w = s.M.Video.ScreenWidth, red = 0, blue = 0;
            for (var x = 0; x < w; x++) { if (s.Pixel(x, 200) == Red) red++; if (s.Pixel(x, 200) == Blue) blue++; }
            Assert.InRange(red, 150, w / 2); Assert.Equal(red, blue);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_example_has_all_its_pictures()
    {
        var shows = Path.Combine(Root(), "HD", "examples", "shows");
        var pictures = File.ReadAllLines(Path.Combine(shows, "solid.show")).Where(l => l.StartsWith("! ")).Select(l => l[2..]).ToArray();
        Assert.Equal(["ship.png", "goblet.png", "rings.png", "castle.png"], pictures);
        var dir = Drive();
        try
        {
            foreach (var f in Directory.GetFiles(shows)) File.Copy(f, Path.Combine(dir, Path.GetFileName(f)));
            using var s = new Session(dir);
            s.Open("solid");
            for (var n = 0; n < pictures.Length; n++)
            {
                s.Frames(40);
                var colours = new HashSet<uint>();
                for (var y = 4; y < 140; y++) for (var x = 4; x < 190; x++) colours.Add(s.Pixel(s.X + 252 + x, s.Y + 44 + y));
                Assert.True(colours.Count > 25, $"{pictures[n]}: {colours.Count} colours");
                s.Key(PageDown);
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_picture_is_chosen_pasted_and_removed_and_follows_the_show_to_another_folder()
    {
        var dir = Drive();
        try
        {
            Directory.CreateDirectory(Path.Combine(dir, "talks")); Directory.CreateDirectory(Path.Combine(dir, "other"));
            File.WriteAllBytes(Path.Combine(dir, "talks", "halves.png"), Halves(80, 40));
            File.WriteAllText(Path.Combine(dir, "talks", "talk.show"), "NovaOS Show 1\ntheme 1\nserif 0\n\n--- bullets\n# One\n");
            // What was copied in Paint: 60 × 30, its right half see-through, the left a colour of its own (yellow)
            var copied = new List<byte>("N68I"u8.ToArray());
            void W(int v) { copied.Add((byte)(v >> 8)); copied.Add((byte)v); }
            W(1); W(1); W(60); W(30); W(1); W(0); W(9); W(1); W(0); W(36); W(0); W(1800); W(0); W(1800); W(0xFFFF); W(0xFF00);
            copied.AddRange(Enumerable.Range(0, 1800).Select(i => (byte)(i % 60 < 30 ? 9 : 0)));
            using var s = new Session(dir);
            string Saved(string name) => File.ReadAllText(Path.Combine(dir, name));
            // A show of no file yet has no folder for what is pasted
            File.WriteAllBytes(Path.Combine(dir, "system", "scrap.n68i"), copied.ToArray());
            s.Key(KeyV, Cmd); s.Frames(10);
            Assert.Empty(Directory.GetFiles(dir));
            s.Open("talks"); s.Frames(5); s.Type("talk"); s.Key(Return); s.Frames(60);
            s.Key(KeyI, Cmd); s.Frames(10); s.Type("halves"); s.Key(Return); s.Frames(60);
            Assert.NotEqual((0, 0, 0, 0), Where(s, Red, Blue));
            s.Key(KeyS, Cmd); s.Frames(30);
            Assert.Equal("NovaOS Show 1\ntheme 1\nserif 0\n\n--- bullets\n# One\n! halves.png\n", Saved("talks/talk.show"));
            // Pasted on a slide of its own: a file beside the show, which is the copy
            s.Key(KeyN, Cmd); s.Type("Two"); s.Key(Esc);
            s.Key(KeyV, Cmd); s.Frames(60);
            Assert.Equal((0, 0, 0, 0), Where(s, Red, Blue));
            Assert.InRange(Where(s, 0xFFFF00).W, 80, 90);
            Assert.Equal(copied, File.ReadAllBytes(Path.Combine(dir, "talks", "talk-1.n68i")));
            s.Key(KeyS, Cmd); s.Frames(30);
            Assert.EndsWith("# Two\n! talk-1.n68i\n", Saved("talks/talk.show"));
            // Another folder: the pictures are where they were
            s.Key(KeyS, Cmd, Shift); s.Frames(10);
            s.Key(Up, Cmd); s.Frames(5); s.Key(Home); s.Key(Down, Cmd); s.Frames(5);   // up, and into the first: "other"
            s.Type("copy"); s.Key(Return); s.Frames(40);
            Assert.True(File.Exists(Path.Combine(dir, "other", "copy.show")), "saved in the other folder");
            Assert.Contains("# One\n! /talks/halves.png\n", Saved("other/copy.show"));
            Assert.Contains("# Two\n! /talks/talk-1.n68i\n", Saved("other/copy.show"));
            Assert.InRange(Where(s, 0xFFFF00).W, 80, 90);
        }
        finally { Directory.Delete(dir, true); }
    }
}
