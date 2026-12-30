using System.Buffers.Binary;
using System.Text;
using Nova68.Core;
using Nova68.Printer;

namespace Nova68.Tests;

/// <summary>Draft's texts, layers and hatching (draft_text.i, draft_edit.i), what is done with what is chosen, and its
/// drawings on paper (draft_print.i, ../printout.s).</summary>
public partial class DraftTests
{
    private const int Text = 6, KeyB = 0x05, KeyI = 0x0C, KeyP = 0x13;
    private const int MenuPrintFit = 16, MirrorX = 17, MirrorY = 18, Quarter = 19, TurnBy = 27, RoundIt = 28, Hatch = 34, NoHatch = 34, LayerItem = 70,
        Hide = 78, Only = 79, ShowAll = 84, Lock = 85, NameIt = 86;

    /// <summary>An item's bytes that an <see cref="Item"/> has not: its layer, its hatched part and that one's pattern.</summary>
    private static (int Layer, int Part, int Pattern) More(Session s, int i)
    {
        var at = (uint)(s.Long("items") + i * 32 + 28);
        return (s.M.Bus.Read8(at), s.M.Bus.Read8(at + 1), s.M.Bus.Read8(at + 2));
    }

    /// <summary>A text: its letters, its place in millimetres, its size in points, its angle, bold 1 and italic 2, and its font.</summary>
    private static (string Letters, double X, double Y, double Size, double Angle, int Look, string Font) Letters(Session s, int i)
    {
        var at = (uint)(s.Long("items") + i * 32);
        Assert.Equal(Text, s.M.Bus.Read8(at));
        int L(uint n) => (int)s.M.Bus.Read32(at + n);
        return (s.Text((uint)(s.Long("texts") + L(20))), L(4) / 100.0, L(8) / 100.0, L(12) / 10.0, L(16) / 100.0, L(24) >> 16,
                s.Text(s.At("fams") + (uint)(L(24) & 0xFFFF) * 24));
    }

    /// <summary>The item <paramref name="id"/> of Draft's menus chosen in the menu bar, in a submenu or not.</summary>
    private static void Choose(Session s, int id)
    {
        void Press(int x, int y) { s.M.Input.MouseMove(x, y); s.Frames(3); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(8); }
        int[] titles = [310, 344, 392, 434];
        int menu = 0, row = 3;
        for (var q = s.At("menu") + 4; ; q += 6)
        {
            var (v, text) = ((short)s.M.Bus.Read16(q), s.M.Bus.Read32(q + 2));
            Assert.True(v != -1, $"no item {id}");
            if (v == -2) { menu++; row = 3; continue; }
            if (v == 0) { row += 7; continue; }
            if (v == 0x7FFE)
            {
                var (inner, high) = (3, 6);
                for (var z = text + 4; (short)s.M.Bus.Read16(z) is var w and not -1; z += 6) high += w == 0 ? 7 : 17;
                var top = Math.Min(15 + row, 360 - high - 4);                           // (level with its item, or as far down as it has room)
                for (var z = text + 4; (short)s.M.Bus.Read16(z) is var w and not -1; z += 6)
                {
                    if (w == 0) { inner += 7; continue; }
                    if ((w & 0x3FFF) == id)
                    {
                        Press(titles[menu], 8);
                        s.M.Input.MouseMove(titles[menu] + 20, 27 + row); s.Frames(25);
                        var x = menu == 3 ? titles[menu] - 40 : titles[menu] + 200;     // (the last menu's open to the left)
                        s.M.Input.MouseMove(x, 27 + row); s.Frames(4);
                        Press(x, top + inner + 9); s.Frames(12);
                        return;
                    }
                    inner += 17;
                }
            }
            else if ((v & 0x3FFF) == id) { Press(titles[menu], 8); Press(titles[menu] + 20, 27 + row); s.Frames(12); return; }
            row += 17;
        }
    }

    // ── Texts ──

    [Fact]
    public void A_text_is_typed_where_it_begins_changed_and_turned()
    {
        using var s = new Session();
        s.Type("t"); s.Press(50, 100);
        s.Type("Räls 12 mm");
        Assert.Equal(0, s.Long("count"));                       // (not one yet)
        s.Key(Backspace); s.Key(Backspace); s.Key(Backspace);
        s.Key(KeyB, Cmd);                                       // bold while it is written: all of it
        s.Key(Return);
        Assert.Equal(1, s.Long("count"));
        Assert.Equal(("Räls 12", 50.0, 100.0, 10.0, 0.0, 1, "sans"), Letters(s, 0));
        s.Press(50, 60); s.Type("One"); s.Key(Return, Shift); s.Type("Two"); s.Key(Return);
        Assert.Equal("One\nTwo", Letters(s, 1).Letters);
        s.Press(80, 20); s.Key(Return);                         // nothing typed: no text
        s.Press(80, 20); s.Type("no"); s.Key(Esc);
        Assert.Equal(2, s.Long("count"));                       // (Esc: not that one)

        s.Key(Esc); s.Press(52, 101);
        Assert.Equal([0], s.Chosen);
        s.Key(Return);                                          // chosen, and Return: written on
        s.Type("!"); s.Key(Return);
        Assert.Equal("Räls 12!", Letters(s, 0).Letters);
        s.Key(KeyZ, Cmd);
        Assert.Equal("Räls 12", Letters(s, 0).Letters);
        s.Key(KeyZ, Cmd, Shift);
        Assert.Equal("Räls 12!", Letters(s, 0).Letters);

        s.Type("v"); s.Press(52, 101); s.Key(KeyI, Cmd);
        Assert.Equal(3, Letters(s, 0).Look);
        s.Enter("<90");
        Assert.Equal((60.0, 90.0, 90.0), (                      // (about its middle, on the grid)
            Math.Round(Letters(s, 0).X), Math.Round(Letters(s, 0).Y), Letters(s, 0).Angle));
        s.Enter("10,-5");
        Assert.Equal((70.0, 85.0), (Math.Round(Letters(s, 0).X), Math.Round(Letters(s, 0).Y)));
    }

    [Fact]
    public void A_texts_letters_are_drawn_as_large_as_its_points_say()
    {
        using var s = new Session();
        s.Type("t"); s.Press(50, 100);
        s.PressAt(60, 14); s.Frames(6);                         // the first popup is the texts': Size, its last (72 pt)
        Assert.Equal(0x7FFE, s.M.Bus.Read16(s.At("pop_text") + 6 * 6));
        s.M.Input.MouseMove(130, 199); s.Frames(25);
        // (a submenu's first item is an item like the others, not the menu bar's volume)
        var row = Enumerable.Range(0, 70).Count(x => (M(s, 236 + x, 190) & 0xFF) > 200 && (M(s, 236 + x, 190) >> 16) < 100);
        Assert.True(row < 20, $"{row}");
        s.M.Input.MouseMove(260, 199); s.Frames(3); s.M.Input.MouseMove(260, 343); s.Frames(3);
        s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(12);
        Assert.Equal(720, s.Long("tx_size"));
        s.Type("I"); s.Key(Return); s.Key(Esc);
        Assert.Equal(72, Letters(s, 0).Size);
        s.Move(200, 30);
        // 72 points: an inch, a capital 0.716 of it: 18 mm
        double high = 0;
        for (var y = 95.0; y < 130; y += 0.25)
            if (Enumerable.Range(0, 40).Any(x => (s.Colour(50 + x * 0.25, y) & 255) < 90)) high += 0.25;
        Assert.InRange(high, 16.5, 20.5);
    }
    private static uint M(Session s, int x, int y) => s.M.Screen[y * s.M.Video.ScreenWidth + x] & 0xFFFFFF;

    // ── What is chosen ──

    [Fact]
    public void Mirrored_turned_and_moved_as_far_as_is_typed()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10,
            new Item(Line, 0, 40, 40, 100, 60), new Item(Circle, 0, 60, 100, 20), new Item(Rect, 0, 40, 40, 60, 50), new Item(Arc, 0, 100, 60, 100, 100, 120, 80))));
        s.Open("t"); s.Key(KeyA, Cmd);                          // (from 40, 40 to 120, 120)
        Choose(s, MirrorX);
        Assert.Equal([new Item(Line, 0, 120, 40, 60, 60), new Item(Circle, 0, 100, 100, 20), new Item(Rect, 0, 120, 40, 100, 50), new Item(Arc, 0, 60, 60, 60, 100, 40, 80)], s.Items);
        s.Key(KeyZ, Cmd); s.Key(KeyA, Cmd);
        Choose(s, MirrorY);
        Assert.Equal([new Item(Line, 0, 40, 120, 100, 100), new Item(Circle, 0, 60, 60, 20), new Item(Rect, 0, 40, 120, 60, 110), new Item(Arc, 0, 100, 100, 100, 60, 120, 80)], s.Items);
        s.Key(KeyZ, Cmd); s.Key(KeyA, Cmd);
        Choose(s, Quarter);                                     // against the clock, about the middle
        Assert.Equal([new Item(Line, 0, 120, 40, 100, 100), new Item(Circle, 0, 60, 60, 20), new Item(Rect, 0, 120, 40, 110, 60), new Item(Arc, 0, 100, 100, 60, 100, 80, 120)], s.Items);
        for (var i = 0; i < 3; i++) Choose(s, Quarter);         // four of them: as it was
        Assert.Equal([new Item(Line, 0, 40, 40, 100, 60), new Item(Circle, 0, 60, 100, 20), new Item(Rect, 0, 40, 40, 60, 50), new Item(Arc, 0, 100, 60, 100, 100, 120, 80)], s.Items);
        s.Enter("10,-5.5");
        Assert.Equal(new Item(Line, 0, 50, 34.5, 110, 54.5), s.Items[0]);
        s.Enter("-10,5.5"); s.Enter("20<90");
        Assert.Equal(new Item(Circle, 0, 60, 120, 20), s.Items[1]);

        s.Key(Esc); s.Press(70, 70);                            // the line alone
        Assert.Equal([0], s.Chosen);
        s.Enter("30");                                          // so long, from its first point on
        var l = s.Items[0];
        Assert.Equal((40.0, 60.0, 30.0), (l.X1, l.Y1, Math.Round(Math.Sqrt(Math.Pow(l.X2 - l.X1, 2) + Math.Pow(l.Y2 - l.Y1, 2)), 1)));
        s.Press(80, 120); Assert.Equal([1], s.Chosen);
        s.Enter("12.5"); Assert.Equal(12.5, s.Items[1].X2);
        s.Enter("7,"); s.Enter("x");                            // (half a number, or none: nothing)
        Assert.Equal(new Item(Circle, 0, 60, 120, 12.5), s.Items[1]);
    }

    [Fact]
    public void Turned_by_an_angle_a_rectangle_becomes_four_lines()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Rect, 1, 60, 60, 120, 100))));
        s.Open("t"); s.Key(KeyA, Cmd);
        Choose(s, TurnBy);
        Assert.Equal(2, s.Word("asking"));
        s.Enter("30");
        Assert.Equal(4, s.Items.Length);
        Assert.All(s.Items, i => Assert.Equal((Line, 1), (i.Type, i.Style)));
        double c = Math.Cos(Math.PI / 6), n = Math.Sin(Math.PI / 6);
        (double, double) At(double x, double y) => (Math.Round(90 + (x - 90) * c - (y - 80) * n, 1), Math.Round(80 + (x - 90) * n + (y - 80) * c, 1));
        var corners = s.Items.SelectMany(i => new[] { (Math.Round(i.X1, 1), Math.Round(i.Y1, 1)), (Math.Round(i.X2, 1), Math.Round(i.Y2, 1)) }).ToHashSet();
        Assert.Equal(4, corners.Count);
        foreach (var (x, y) in new[] { At(60, 60), At(120, 60), At(120, 100), At(60, 100) })
            Assert.Contains(corners, k => Math.Abs(k.Item1 - x) < 0.15 && Math.Abs(k.Item2 - y) < 0.15);
        s.Key(KeyZ, Cmd);
        Assert.Equal([new Item(Rect, 1, 60, 60, 120, 100)], s.Items);
        s.Key(KeyA, Cmd); Choose(s, TurnBy); s.Key(Esc);
        Assert.Equal((0, 1), (s.Word("asking"), s.Items.Length));
    }

    [Fact]
    public void Two_lines_or_a_rectangle_have_their_corners_rounded()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Line, 0, 40, 40, 90, 40), new Item(Line, 0, 100, 50, 100, 100), new Item(Rect, 0, 140, 40, 200, 80))));
        s.Open("t"); s.Press(60, 40);
        s.M.Input.KeyDown(Shift); s.Press(100, 80); s.M.Input.KeyUp(Shift); s.Frames(3);
        Assert.Equal([0, 1], s.Chosen);
        Choose(s, RoundIt); s.Enter("0");                       // as far as where they meet
        Assert.Equal([new Item(Line, 0, 40, 40, 100, 40), new Item(Line, 0, 100, 40, 100, 100)], s.Items[..2]);
        Choose(s, RoundIt); s.Enter("20");
        Assert.Equal(4, s.Items.Length);
        Assert.Equal([new Item(Line, 0, 40, 40, 80, 40), new Item(Line, 0, 100, 60, 100, 100)], s.Items[..2]);
        var a = s.Items[3];
        Assert.Equal((Arc, 80.0, 40.0, 100.0, 60.0), (a.Type, a.X1, a.Y1, a.X2, a.Y2));
        Assert.Equal(20, Math.Sqrt(Math.Pow(a.X3 - 80, 2) + Math.Pow(a.Y3 - 60, 2)), 1);     // (its middle 80, 60)
        Assert.True(a.X3 > 90 && a.Y3 < 50);

        s.Key(Esc); s.Press(170, 40);
        Assert.Equal([2], s.Chosen);
        Choose(s, RoundIt); s.Enter("20");                      // half its height: no room for it
        Assert.Contains("radius", s.Said);
        Choose(s, RoundIt); s.Enter("5");
        Assert.Equal(4 + 7, s.Items.Length);
        Assert.Equal(4, s.Items.Count(i => i.Type == Arc && i != a));
        Assert.Equal(50.0 + 30 + 50 + 30, s.Items.Where((i, n) => i.Type == Line && n is > 1).Sum(i => Math.Abs(i.X2 - i.X1) + Math.Abs(i.Y2 - i.Y1)), 1);
        s.Key(KeyZ, Cmd); Assert.Equal(4, s.Items.Length);
    }

    [Fact]
    public void What_goes_all_the_way_round_is_hatched()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Rect, 0, 40, 40, 100, 100), new Item(Circle, 0, 70, 70, 15),
            new Item(Line, 0, 140, 40, 200, 40), new Item(Line, 0, 200, 40, 170, 90), new Item(Line, 0, 170, 90, 145, 45))));
        s.Open("t");
        int Ink(double x0, double y0, double x1, double y1)     // how many of the places there are dark
        {
            var n = 0;
            for (var x = x0; x < x1; x += 0.7) for (var y = y0; y < y1; y += 0.7) if ((s.Colour(x, y) & 255) < 140) n++;
            return n;
        }
        s.Drag(30, 30, 110, 110); s.Move(250, 180);
        Assert.Equal([0, 1], s.Chosen);
        Choose(s, Hatch + 1); s.Key(Esc); s.Move(250, 180);
        Assert.Equal((More(s, 0), 1), (More(s, 1), More(s, 0).Pattern));
        Assert.True(Ink(44, 44, 96, 53) > 80, $"{Ink(44, 44, 96, 53)}");
        Assert.True(Ink(62, 62, 78, 78) < 8, $"{Ink(62, 62, 78, 78)}");                     // … but not in the hole
        s.Drag(130, 30, 210, 100);
        Choose(s, Hatch + 3);                                   // (the third line ends at 145, 45: not where the first begins)
        Assert.Contains("all the way round", s.Said);
        Assert.Equal((0, 0, 0), More(s, 2));

        s.Key(Esc); s.Drag(30, 30, 110, 110); s.Key(KeyD, Cmd); // two of them: each a part of its own
        Assert.Equal(7, s.Items.Length);
        Assert.Equal(More(s, 5), More(s, 6));
        Assert.NotEqual(More(s, 0).Part, More(s, 5).Part);
        Choose(s, NoHatch);
        Assert.Equal((0, 1), (More(s, 5).Pattern, More(s, 0).Pattern));
    }

    [Fact]
    public void Layers_are_hidden_locked_named_and_have_their_colours()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Line, 0, 40, 40, 100, 40), new Item(Line, 0, 40, 80, 100, 80))));
        s.Open("t"); s.Press(70, 40);
        Choose(s, LayerItem + 3);                               // what is chosen goes there, and what is drawn from now on
        Assert.Equal((3, 3, 0), (s.Word("cur_layer"), More(s, 0).Layer, More(s, 1).Layer));
        s.Key(Esc); s.Move(250, 180);
        var (green, black) = (s.Colour(70, 40), s.Colour(70, 80));
        Assert.True((green >> 8 & 255) > (green >> 16) + 60 && black < 0x404050, $"{green:x} {black:x}");
        s.Type("l"); s.Press(40, 120); s.Press(100, 120); s.Key(Esc); s.Key(Esc);
        Assert.Equal(3, More(s, 2).Layer);

        Choose(s, NameIt); s.Enter("Holes");
        Assert.Equal("Holes", s.Text(s.At("layer_names") + 3 * 18));
        Choose(s, Lock);
        s.Press(70, 40); Assert.Empty(s.Chosen);
        s.Key(KeyA, Cmd); Assert.Equal([1], s.Chosen);
        Choose(s, Lock); Choose(s, Hide);
        Assert.Equal(0, s.Word("cur_layer"));                   // (drawn on is one that is seen)
        s.Move(250, 180);
        Assert.False(s.Dark(70, 40)); Assert.True(s.Dark(70, 80));
        s.Type("l"); s.Move(41, 42.5); Assert.Equal(0, s.Word("sn_kind"));                  // nor gone to
        s.Key(Esc); s.Key(KeyA, Cmd); Assert.Equal([1], s.Chosen);
        s.Key(KeyS, Cmd); s.Frames(40);
        s.Key(Esc); Choose(s, ShowAll); s.Move(250, 180);
        Assert.NotEqual(0xFFFFFF, s.Colour(70, 40));
        Choose(s, Only); s.Move(250, 180);
        Assert.Equal([0, 1, 1, 1, 1, 1, 1, 1], Enumerable.Range(0, 8).Select(i => (int)s.M.Bus.Read16(s.At("layer_flags") + (uint)i * 2)));

        var b = File.ReadAllBytes(Path.Combine(s.Dir, "examples", "drawings", "t.n68d"));   // as it was saved: hidden, named
        Assert.Equal((2, 1), (b[5], b[32 + 96 + 3 * 20 + 1]));
        Assert.Equal("Holes\0", Encoding.ASCII.GetString(b, 32 + 96 + 3 * 20 + 2, 6));
    }

    // ── Files ──

    [Fact]
    public void Texts_layers_and_hatching_are_saved_and_a_drawing_without_them_as_before()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Rect, 0, 40, 40, 100, 100))));
        var path = Path.Combine(s.Dir, "examples", "drawings", "t.n68d");
        s.Open("t"); s.Press(70, 40); s.Enter("10,0"); s.Key(KeyS, Cmd); s.Frames(40);
        Assert.Equal(File_(0, 1, 10, new Item(Rect, 0, 50, 40, 110, 100)), Drawing(File.ReadAllBytes(path)));
        Choose(s, Hatch + 4); s.Key(Esc);
        s.Type("t"); s.Press(50, 120); s.Type("Gone"); s.Key(Return);                       // (one taken away is not in the file)
        s.Press(50, 140); s.Type("Kept å"); s.Key(Return);
        s.Key(Esc); s.Press(51, 121); Assert.Equal([1], s.Chosen); s.Key(Backspace);
        s.Press(51, 141); s.Key(KeyD, Cmd);                     // (two with the same letters: once)
        s.Key(KeyS, Cmd); s.Frames(40);
        Assert.Equal("t.n68d", s.Title);
        var b = Drawing(File.ReadAllBytes(path));
        var tail = BinaryPrimitives.ReadInt32BigEndian(b.AsSpan(20));
        Assert.Equal((2, 3, b.Length), (b[5], BinaryPrimitives.ReadInt32BigEndian(b.AsSpan(16)), 32 + 96 + tail));
        Assert.DoesNotContain("Gone", Encoding.UTF8.GetString(b));
        Assert.Single(System.Text.RegularExpressions.Regex.Matches(Encoding.UTF8.GetString(b), "Kept å"));

        var (items, texts) = (s.Items, new[] { Letters(s, 1), Letters(s, 2) });
        s.Key(KeyN, Cmd); s.Frames(30); Assert.Equal(0, s.Long("count"));
        s.Open("t");
        Assert.Equal((3, "t.n68d", ""), (s.Long("count"), s.Title, s.Said));
        Assert.Equal(texts, new[] { Letters(s, 1), Letters(s, 2) });
        Assert.Equal((0, More(s, 0).Part, 4), More(s, 0));
        Assert.Equal(items[0], s.Items[0]);
        s.Open("cabin");
        Assert.Equal((70, "Walls"), (s.Long("count"), s.Text(s.At("layer_names"))));
    }

    [Fact]
    public void A_damaged_drawing_with_texts_is_refused()
    {
        var good = Drawing(File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "drawings", "cabin.n68d")));
        byte[] With(int at, int v) { var b = (byte[])good.Clone(); b[at] = (byte)v; return b; }
        var items = 32 + 70 * 32;
        var text = 32 + Enumerable.Range(0, 70).First(i => good[32 + i * 32] == 6) * 32;
        var bad = new List<byte[]>
        {
            good[..^1], good[..items], With(5, 1), With(23, good[23] + 1), With(5, 4), With(5, 0),
            With(text + 21, 1), With(text + 12, 1), With(text + 24, 1), With(text + 27, 2),                     // where its letters are, its size, its looks, its font
            With(32 + 28, 8), With(32 + 30, 5),                                                                 // its layer, its pattern
            With(items, 1), With(items + 2, 0), With(items + 161, 8), With(items + 163, 0), With(items + 163, 200), With(items + 164, '/'),
            With(good.Length - 1, 'x'),
        };
        var full = (byte[])good.Clone(); for (var i = items + 2; i < items + 20; i++) full[i] = (byte)'x'; bad.Add(full);   // a name without its end
        using var s = new Session(files: bad.Select((b, i) => ($"bad{(char)('a' + i)}.n68d", b)).Append(("good.n68d", good)).ToArray());
        s.Open("shelf");
        for (var i = 0; i < bad.Count; i++)
        {
            s.Open($"bad{(char)('a' + i)}");
            Assert.True(("shelf.n68d", 28) == (s.Title, s.Long("count")) && s.Said.Length > 0, $"{i}: {s.Title} {s.Said}");
        }
        s.Open("good");
        Assert.Equal(("good.n68d", 70, ""), (s.Title, s.Long("count"), s.Said));
    }

    // ── On paper ──

    private static PrintJob Printed(Session s, string name, int pins, out byte[] bytes)
    {
        var outs = Path.Combine(s.Dir, "Printouts");
        for (var i = 0; i < 600 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, name + "*.prn").Any()); i++) s.Frames(10);
        bytes = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, name + "*.prn")));
        return PrintJob.Print(bytes, pins: pins);
    }

    [Theory]
    [InlineData("66", 300)]                                     // a laser printer
    [InlineData("0", 9)]                                        // nine pins
    [InlineData("33", 24)]
    public void To_scale_a_drawing_is_as_large_on_paper_as_it_says(string printer, int pins)
    {
        using var s = new Session(files: ("t.n68d", File_(0, 10, 100, new Item(Rect, 1, 400, 400, 1600, 1000), new Item(Line, 1, 400, 400, 1600, 1000))));
        File.WriteAllText(Path.Combine(s.Dir, "system", "printer.cfg"), printer);
        s.Open("t");
        s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return);
        var job = Printed(s, "t", pins, out _);
        Assert.Equal(1, job.Pages);
        double w, h;                                            // 120 by 60 mm, 1:10 (lying: turned on the paper)
        if (pins == 300) (w, h) = (job.Marks.Max(m => m.X + m.W) - job.Marks.Min(m => m.X), job.Marks.Max(m => m.Y + m.H) - job.Marks.Min(m => m.Y));
        else (w, h) = (job.Dots.Max(d => d.X) - job.Dots.Min(d => d.X), job.Dots.Max(d => d.Y) - job.Dots.Min(d => d.Y));
        if (h > w) (w, h) = (h, w);
        Assert.Equal(120 / 25.4, w, 0.03);
        Assert.Equal(60 / 25.4, h, 0.03);
    }

    [Fact]
    public void What_is_larger_than_the_paper_is_on_several_sheets_that_lie_over_one_another()
    {
        using var s = new Session(files: ("t.n68d", File_(2, 1, 10, new Item(Rect, 1, 20, 20, 320, 220))));
        File.WriteAllText(Path.Combine(s.Dir, "system", "printer.cfg"), "66");
        s.Open("t");
        s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return);
        var job = Printed(s, "t", 300, out _);
        Assert.Equal(2, job.Pages);                             // 300 by 200 mm: two sheets, a centimetre of the one on the other
        Assert.Equal("", s.Said);

        // … and a drawing for more than sixty: not begun, but it goes on one, not to scale
        s.Key(KeyN, Cmd); s.Frames(30);
        s.Type("r"); s.Press(10, 10); s.Enter("9000,9000"); s.Key(Esc); s.Key(Esc);
        s.Key(KeyP, Cmd); s.Frames(20);
        Assert.Contains("60 sheets", s.Said);
        s.Key(KeyP, Cmd, Shift); s.Frames(10); s.Key(Return);
        var fits = Printed(s, "Draft", 300, out _);
        Assert.Equal(1, fits.Pages);
    }

    [Fact]
    public void The_layers_have_their_toners_on_a_colour_printer()
    {
        using var s = new Session();
        File.WriteAllText(Path.Combine(s.Dir, "system", "printer.cfg"), "98");
        s.Open("cabin");
        Choose(s, MenuPrintFit); s.Frames(10); s.Key(Return);
        var job = Printed(s, "cabin", PrintJob.ColourLaser, out _);
        Assert.Equal(1, job.Pages);
        Assert.Equal([0, 1, 2, 4], job.Marks.Select(m => (int)m.Colour).Distinct().Order());
        var scale = s.Double("v_scale");
        s.Move(200, 200); s.Frames(10);
        Assert.Equal(scale, s.Double("v_scale"));               // the screen as it was
        Assert.Equal(0, s.Word("printing"));
        s.Key(Esc); s.Key(KeyN, Cmd); s.Frames(30); s.Key(KeyP, Cmd); s.Frames(10);
        Assert.Contains("nothing to print", s.Said);
    }
}
