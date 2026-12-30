using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Making objects in Solid (HD/system/apps/solid_make.i, solid_edit.i, solid_doc.i): its shapes, letters, spun
/// profiles and outlines with depth, all closed; choosing, moving, sizing and turning; undo; files.</summary>
public partial class SolidTests
{
    private const int KeyN = 0x11, KeyS = 0x16, KeyZ = 0x1D, KeyA = 0x04, KeyD = 0x07, KeyG = 0x0A, KeyR = 0x15, KeyW = 0x1A;
    private const int Esc = 0x29, Backspace = 0x2A, Tab = 0x2B, Right = 0x4F, Up = 0x52, Alt = 0xE2;
    private const int Front = 0, FromRight = 1, Above = 2, Camera = 3;
    private const int Box = 0, Wedge = 1, Ball = 3, Cylinder = 4, Letters = 9, Spin = 11, Outline = 12;

    /// <summary>One object: its points (hundredths; x to the right, y away, z up) and its faces, seen from outside with the clock.</summary>
    private sealed record Part(string Name, bool Chosen, (int X, int Y, int Z)[] Points, (int A, int B, int C, int Colour, int Edges)[] Faces)
    {
        public (int, int, int) Least => (Points.Min(p => p.X), Points.Min(p => p.Y), Points.Min(p => p.Z));
        public (int X, int Y, int Z) Size => (Points.Max(p => p.X) - Points.Min(p => p.X), Points.Max(p => p.Y) - Points.Min(p => p.Y), Points.Max(p => p.Z) - Points.Min(p => p.Z));
        /// <summary>In whole units cubed: more than nothing only if its faces look outwards.</summary>
        public double Volume => Faces.Sum(f =>
        {
            var (a, b, c) = (Points[f.A], Points[f.B], Points[f.C]);
            return a.X * ((double)b.Y * c.Z - (double)b.Z * c.Y) - a.Y * ((double)b.X * c.Z - (double)b.Z * c.X) + a.Z * ((double)b.X * c.Y - (double)b.Y * c.X);
        }) / 6e6;
        /// <summary>Every side of a face is another's too, the other way; and how many pieces less how many holes (a ball 1, a ring 0).</summary>
        public int Closed()
        {
            var sides = new HashSet<(int, int)>();
            foreach (var f in Faces)
                foreach (var side in new[] { (f.A, f.B), (f.B, f.C), (f.C, f.A) }) Assert.True(sides.Add(side), $"{Name}: {side} twice");
            foreach (var (a, b) in sides) Assert.True(sides.Contains((b, a)), $"{Name}: open at {Points[a]} {Points[b]}");
            Assert.Equal(Points.Length, sides.Select(e => e.Item1).Distinct().Count());
            Assert.True(Volume > 0, $"{Name}: {Volume}");
            var pieces = Points.Length - Faces.Length / 2;
            Assert.Equal(0, pieces % 2);
            return pieces / 2;
        }
    }

    /// <summary>What a .n68m holds; everything in it is checked: no face has a point there is not.</summary>
    private static Part[] Parts(byte[] b)
    {
        int W(int at) => BinaryPrimitives.ReadUInt16BigEndian(b.AsSpan(at));
        int S(int at) => BinaryPrimitives.ReadInt16BigEndian(b.AsSpan(at));
        Assert.Equal("N68M"u8.ToArray(), b[..4]);
        var parts = new Part[W(6)];
        var at = 32 + W(8) * 4;
        for (var n = 0; n < parts.Length; n++)
        {
            var (np, nf) = (W(at + 16), W(at + 18));
            var name = Encoding.UTF8.GetString(b, at, 16).TrimEnd('\0');
            var chosen = W(at + 20) != 0 || W(at + 22) != 0;
            at += 24;
            var points = Enumerable.Range(0, np).Select(i => (S(at + i * 6), S(at + i * 6 + 2), S(at + i * 6 + 4))).ToArray();
            at += np * 6;
            var faces = Enumerable.Range(0, nf).Select(i => (W(at + i * 8), W(at + i * 8 + 2), W(at + i * 8 + 4), b[at + i * 8 + 7] & 255, W(at + i * 8 + 6) >> 8)).ToArray();
            at += nf * 8;
            Assert.All(faces, f => Assert.True(f.Item1 < np && f.Item2 < np && f.Item3 < np && f.Item4 < W(8), $"{name}: {f}"));
            parts[n] = new Part(name, chosen, points, faces);
        }
        Assert.Equal(b.Length, at);
        return parts;
    }

    private sealed partial class Session
    {
        private void ForMaking()
        {
            Directory.CreateDirectory(Path.Combine(Dir, "system", "fonts"));
            foreach (var f in new[] { "serif", "serif_bold", "sans", "sans_bold" })
                File.Copy(Path.Combine(Root(), "HD", "system", "fonts", f + ".n68o"), Path.Combine(Dir, "system", "fonts", f + ".n68o"));
            File.WriteAllBytes(Path.Combine(Dir, "system", "novaos.cfg"), [.. "NOS5"u8, .. new byte[12], 0, 1, .. new byte[130]]);   // (1280 × 720)
        }

        public byte[] Bytes => Long("doc") is var at and not 0 ? M.Bus.Ram.AsSpan(at, Long("doc_len")).ToArray() : [];
        public Part[] Doc => Bytes is { Length: > 0 } b ? Parts(b) : [];
        public Part Only => Assert.Single(Doc, p => p.Chosen);

        private (int X, int Y) Corner { get { var (top, left) = NovaOSTests.FrontOrigin(M); return (left, top); } }
        public void To(int x, int y) { M.Input.MouseMove(x, y); Frames(3); }
        public void Press(int x, int y, params int[] held) => Drag(x, y, x, y, held);
        public void Drag(int x0, int y0, int x1, int y1, params int[] held)
        {
            To(x0, y0);
            foreach (var k in held) M.Input.KeyDown(k);
            Frames(2);
            M.Input.MouseButton(0, true); Frames(3);
            if ((x0, y0) != (x1, y1)) for (var i = 1; i <= 4; i++) { M.Input.MouseMove(x0 + (x1 - x0) * i / 4, y0 + (y1 - y0) * i / 4); Frames(3); }
            Frames(4);
            M.Input.MouseButton(0, false); Frames(4);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(30);                                         // (two presses nearer each other: a double-click)
        }
        /// <summary>Something of the band above the views, so far from its left.</summary>
        public void Band(int x, int y = 15) { var (l, t) = Corner; Press(l + x, t + y); }
        /// <summary>One of Add's: the shapes 0–8, then Letters …</summary>
        public void Add(int item)
        {
            var (l, t) = Corner;
            Press(l + 290, t + 15);
            Press(l + 320, t + 15 + 11 + 17 * item + (item > 8 ? 7 : 0) + (item > 10 ? 7 : 0));
            Frames(20);
            To(l + 300, t + 5);
        }

        /// <summary>Where a view is on the screen, as Solid lays them out: above and the camera at the top, the front and the right under them.</summary>
        public (int X, int Y, int W, int H) Pane(int pane)
        {
            var (l, t) = Corner;
            var (w, h) = (Long("ms_vw"), Long("ms_vh"));
            return (l + (pane % 2) * (w + 2), t + 30 + (pane < 2 ? h + 2 : 0), w, h);
        }
        /// <summary>A place (hundredths) on the screen in one of the flat views.</summary>
        public (int X, int Y) At(int pane, int x, int y, int z)
        {
            var (l, t, w, h) = Pane(pane);
            var f = BitConverter.Int64BitsToDouble((long)M.Bus.Read32(At("f_scale")) << 32 | M.Bus.Read32(At("f_scale") + 4));
            int Mid(int n) => (int)M.Bus.Read32(At("wc") + (uint)n * 4);
            var (u, v) = pane switch { Front => (x - Mid(0), z - Mid(2)), FromRight => (y - Mid(1), z - Mid(2)), _ => (x - Mid(0), y - Mid(1)) };
            return (l + w / 2 + (int)Math.Round(u * f), t + h / 2 - (int)Math.Round(v * f));
        }
        public void Drag(int pane, (int X, int Y, int Z) from, (int X, int Y, int Z) to, params int[] held)
        {
            var (a, b) = (At(pane, from.X, from.Y, from.Z), At(pane, to.X, to.Y, to.Z));
            Drag(a.X, a.Y, b.X, b.Y, held);
        }
        public void Press(int pane, (int X, int Y, int Z) at, params int[] held) => Drag(pane, at, at, held);
        /// <summary>The whole screen but Solid's window and the menu bar.</summary>
        public uint[] Beyond()
        {
            var ((l, t), w, h) = (Corner, Long("ms_vw") * 2 + 2, Long("ms_vh") * 2 + 2 + 46);
            var all = M.Screen.AsSpan(0, M.Video.ScreenWidth * M.Video.ScreenHeight).ToArray();
            for (var j = t - 24; j < t + h + 8; j++) Array.Clear(all, j * M.Video.ScreenWidth + l - 3, w + 10);
            Array.Clear(all, 0, 20 * M.Video.ScreenWidth);
            return all;
        }
        /// <summary>Asked for something, or with something chosen: this is typed, and Return.</summary>
        public void Answer(string text) { Type(text); Key(Return); Frames(25); }
        /// <summary>The menus of Solid itself: Solid 0, Edit 1, View 2, Add 3; the item is so many rows and lines down.</summary>
        public void Menu(int menu, int rows, int lines, int subRows = -1)
        {
            var x = new[] { 308, 347, 385, 422 }[menu];
            Press(x, 9); 
            var y = 29 + 17 * rows + 7 * lines;
            if (subRows < 0) { Press(x + 12, y); return; }
            Press(x + 12, y); Press(x + 180, y + 17 * subRows);
        }
    }

    [Fact]
    public void Every_shape_there_is_ready_is_closed_as_large_as_it_says_and_looks_outwards()
    {
        using var s = new Session(make: true);
        Assert.Empty(s.Doc);
        Assert.Equal("Solid", s.Title);
        foreach (var (item, name, points, pieces, volume) in new[]
        {
            (0, "Box", 8, 1, 1000.0), (1, "Wedge", 6, 1, 500), (2, "Pyramid", 5, 1, 333), (3, "Ball", 114, 1, 490), (4, "Cylinder", 32, 1, 765),
            (5, "Cone", 17, 1, 255), (6, "Tube", 64, 0, 490), (7, "Ring", 128, 0, 0), (8, "Star", 20, 1, 0),
        })
        {
            s.Add(item);
            var one = Assert.Single(s.Doc);
            Assert.True(one.Chosen);
            Assert.Equal((name, points), (one.Name, one.Points.Length));
            Assert.Equal(pieces, one.Closed());
            if (volume > 0) Assert.InRange(one.Volume, volume * 0.93, volume * 1.03);
            if (item < 7) Assert.Equal((1000, 1000, 1000), one.Size);
            Assert.StartsWith("* ", s.Title);
            s.Key(Backspace);
            Assert.Empty(s.Doc);
        }
        s.Menu(3, 13, 2, 0);                                    // four sides: a cylinder is then a box, standing flat
        s.Add(Cylinder);
        Assert.Equal((8, 12), (s.Only.Points.Length, s.Only.Faces.Length));
        Assert.Equal(4, s.Only.Points.Select(p => (p.X, p.Y)).Distinct().Count());
        Assert.Equal(2, s.Only.Points.Select(p => p.X).Distinct().Count());
    }

    [Fact]
    public void Letters_have_depth_and_their_holes_go_through()
    {
        using var s = new Session(make: true);
        foreach (var (text, pieces) in new[] { ("", 2), ("l", 1), ("o", 0), ("B8", -2), ("i%", 3), ("Åäö", 4), ("Hi & @", 0) })
        {
            s.Add(Letters);                                     // (Nova is there from the start: N, v whole, o, a with a hole)
            s.Answer(text);
            var one = Assert.Single(s.Doc);
            if (text != "Hi & @") Assert.Equal((text, pieces), (text, one.Closed())); else one.Closed();
            Assert.Equal(text == "" ? "Nova" : text, one.Name);
            Assert.Equal(300, one.Size.Y);
            Assert.True(one.Volume < one.Size.X * 3.0 * one.Size.Z / 1e4 * (text == "l" ? 1.001 : 0.95), text);
            s.Key(Backspace);
        }
        var sans = 0.0;
        foreach (var font in new[] { 0, 1, 2, 3 })              // Sans, Sans Bold, Serif, Serif Bold: the bold ones have more to them
        {
            s.Menu(3, 10, 1, font);
            s.Add(Letters);
            s.Answer("nova");
            var volume = s.Only.Volume;
            Assert.Equal(2, s.Only.Closed());
            if (font % 2 == 0) sans = volume; else Assert.True(volume > sans * 1.15, $"{font}: {sans} {volume}");
            s.Key(Backspace);
        }
        s.Add(Letters); s.Type("abc"); s.Key(Esc); s.Frames(10);
        Assert.Empty(s.Doc);
    }

    [Fact]
    public void A_profile_is_spun_and_an_outline_given_depth_as_drawn()
    {
        using var s = new Session(make: true);
        s.Add(Spin);
        foreach (var (x, z) in new[] { (0, 800), (600, 800), (600, 0), (200, -200), (200, -800) }) s.Press(Front, (x, 0, z));
        s.Key(Return); s.Frames(20);
        var one = Assert.Single(s.Doc);                         // its top is a point in the middle, its foot is given a floor
        Assert.Equal((1, 1600), (one.Closed(), one.Size.Z));
        Assert.Equal(1, one.Points.Count(p => p.Z == 800 && (p.X, p.Y) == (0, 0)));
        Assert.Equal(16, one.Points.Count(p => p.Z == 0));
        Assert.All(one.Points.Where(p => p.Z == 0), p => Assert.InRange(Math.Sqrt(p.X * p.X + p.Y * p.Y), 597, 603));
        s.Key(Backspace);

        s.Add(Spin);                                            // a line that ends where it began, beside the middle: a ring
        foreach (var (x, z) in new[] { (400, 300), (800, 300), (800, -300), (400, -300), (400, 300) }) s.Press(Front, (x, 0, z));
        s.Frames(20);
        if (s.Doc.Length == 0) { s.Key(Return); s.Frames(20); }
        one = Assert.Single(s.Doc);
        Assert.Equal((0, 64), (one.Closed(), one.Points.Length));
        s.Key(Backspace);

        s.Add(Outline);                                         // an L, going with the clock; and the same against it
        (int X, int Z)[] l = [(-800, 800), (-400, 800), (-400, -400), (400, -400), (400, -800), (-800, -800)];
        foreach (var way in new[] { l, l.Reverse().ToArray() })
        {
            if (s.Doc.Length > 0) { s.Key(Backspace); s.Add(Outline); }
            foreach (var (x, z) in way) s.Press(Front, (x, 0, z));
            s.Key(Return); s.Frames(10);
            s.Answer("5");
            one = Assert.Single(s.Doc);
            Assert.Equal((1, 12, (1200, 500, 1600)), (one.Closed(), one.Points.Length, one.Size));
            Assert.Equal((12 * 16 - 8 * 12) * 5, one.Volume, 1);
        }
        s.Key(Backspace);
        s.Add(Outline);                                         // Backspace takes back a point, Esc all of it
        foreach (var (x, z) in l) s.Press(Front, (x, 0, z));
        s.Key(Backspace);
        Assert.Equal(5, s.Word("mk_n"));
        s.Key(Esc); s.Frames(10);
        Assert.Equal((0, 0), (s.Word("making"), s.Doc.Length));
    }

    [Fact]
    public void What_is_chosen_is_moved_sized_and_turned_with_the_mouse()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        var before = s.Bytes;
        s.Drag(Front, (0, 0, 0), (420, 0, 290));                // on the grid, a unit at a time
        Assert.Equal(((-100, -500, -200), (1000, 1000, 1000)), (s.Only.Least, s.Only.Size));
        s.Drag(FromRight, (0, 0, 300), (0, 600, 380), Shift);   // with Shift one way only
        Assert.Equal((-100, 100, -200), s.Only.Least);
        s.Drag(Above, (400, 600, 0), (-600, 600, 0));
        Assert.Equal((-1100, 100, -200), s.Only.Least);
        for (var i = 0; i < 3; i++) s.Key(KeyZ, Cmd);
        Assert.Equal(before, s.Bytes);
        for (var i = 0; i < 3; i++) s.Key(KeyZ, Cmd, Shift);
        Assert.Equal((-1100, 100, -200), s.Only.Least);
        for (var i = 0; i < 3; i++) s.Key(KeyZ, Cmd);

        s.Drag(Front, (500, 0, 500), (1500, 0, 1000));          // a corner: all of it larger, the corner opposite still
        Assert.Equal(((-500, -1000, -500), (2000, 2000, 2000)), (s.Only.Least, s.Only.Size));
        s.Key(KeyZ, Cmd);
        s.Drag(Front, (500, 0, 500), (1500, 0, 1000), Shift);   // with Shift as wide and as high as the pointer says
        Assert.Equal(((-500, -500, -500), (2000, 1000, 1500)), (s.Only.Least, s.Only.Size));
        s.Drag(Front, (500, 0, -500), (500, 0, -1000));         // the middle of a side: that way only
        Assert.Equal(((-500, -500, -1000), (2000, 1000, 2000)), (s.Only.Least, s.Only.Size));
        Assert.Equal(1, s.Only.Closed());
        s.Drag(Front, (-500, 0, 0), (2500, 0, 0));              // past the other side: turned over, still looking outwards
        Assert.True(s.Only.Closed() == 1 && s.Only.Volume > 0);
        s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
        Assert.Equal(before, s.Bytes);

        s.Key(Backspace);
        s.Add(Wedge);                                           // turned a quarter by its round handle: its upright side is then under it
        var (x, y) = s.At(Front, 0, 0, 500);
        var (mx, my) = s.At(Front, 0, 0, 0);
        s.Drag(x, y - 18, mx + 60, my);
        var w = s.Only;
        Assert.Equal((1, (1000, 1000, 1000)), (w.Closed(), w.Size));
        Assert.All(w.Points.Where(p => p.X == 500), p => Assert.Equal(-500, p.Z));
        s.Key(KeyZ, Cmd);
        s.Key(KeyR, Cmd); s.Key(KeyR, Cmd); s.Key(KeyR, Cmd); s.Key(KeyR, Cmd);
        var again = s.Only;                                     // four quarters: as it was
        s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
        Assert.Equal(s.Only.Points, again.Points);
        s.Key(Right); s.Key(Up);
        Assert.Equal((-400, -500, -400), s.Only.Least);
    }

    [Fact]
    public void What_is_chosen_is_moved_sized_and_turned_by_numbers()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        s.Answer("10,-5.5,2.25");
        Assert.Equal((500, -1050, -275), s.Only.Least);
        s.Answer("=20,5,2.5");                                  // about its middle
        Assert.Equal(((0, -800, 100), (2000, 500, 250)), (s.Only.Least, s.Only.Size));
        s.Answer("*2");
        Assert.Equal((4000, 1000, 500), s.Only.Size);
        s.Answer("<90");                                        // against the clock in the view pressed last: the front
        Assert.Equal((500, 1000, 4000), s.Only.Size);
        var (x, y, _, _) = s.Pane(Above);
        s.Press(x + 4, y + 30); s.Key(KeyA, Cmd);
        s.Answer("<90");
        Assert.Equal((1000, 500, 4000), s.Only.Size);
        s.Answer("<45");
        Assert.InRange(s.Only.Size.X, 1055, 1065);
        Assert.Equal(1, s.Only.Closed());
        var before = s.Bytes;
        foreach (var wrong in new[] { "*0", "=0,1,1", "400,0,0", "=9999,1,1", "1,2,3,4,5", "<", "--3" })
        {
            s.Answer(wrong);
            Assert.True(before.AsSpan().SequenceEqual(s.Bytes), wrong);
            if (s.Word("asking") != 0) { s.Key(Esc); s.Frames(5); }
        }
    }

    [Fact]
    public void Objects_are_chosen_by_a_click_in_any_view_with_Shift_with_a_box_or_all()
    {
        using var s = new Session(make: true);
        string Chosen() => string.Join(" ", s.Doc.Where(p => p.Chosen).Select(p => p.Name));
        s.Add(Box); s.Answer("-15,0,0");
        s.Add(Ball); s.Answer("15,0,0");
        s.Add(Cylinder);
        Assert.Equal("Cylinder", Chosen());
        s.Key(Esc); s.Type("0"); s.Frames(10);                  // (with something chosen, 0 would be the first of a number)
        s.Press(Front, (-1500, 0, 0)); Assert.Equal("Box", Chosen());
        s.Press(Front, (1500, 0, 0), Shift); Assert.Equal("Box Ball", Chosen());
        s.Press(Front, (-1500, 0, 0), Shift); Assert.Equal("Ball", Chosen());
        s.Press(Above, (0, 0, 0)); Assert.Equal("Cylinder", Chosen());
        s.Press(Above, (0, 1500, 0)); Assert.Equal("", Chosen());
        s.Drag(Front, (-2200, 0, 700), (700, 0, -700)); Assert.Equal("Box Cylinder", Chosen());
        s.Drag(Front, (800, 0, 700), (2200, 0, -700), Shift); Assert.Equal("Box Ball Cylinder", Chosen());
        s.Key(Esc); s.Frames(5); Assert.Equal("", Chosen());
        s.Key(KeyA, Cmd); Assert.Equal("Box Ball Cylinder", Chosen());
        var (x, y, w, h) = s.Pane(Camera);                      // the camera's: the cylinder is in the middle
        s.Press(x + w / 2, y + h / 2); Assert.Equal("Cylinder", Chosen());
        s.Key(Backspace);
        Assert.Equal(["Box", "Ball"], s.Doc.Select(p => p.Name));

        s.Press(FromRight, (0, 0, 0)); Assert.Equal("Ball", Chosen());    // seen from the right, the ball is the nearer
        var (ax, ay) = s.At(Above, -1500, 0, 0);                // twice on a view: that alone, and back
        s.Press(ax, ay + 40); 
        s.To(ax, ay + 40);
        for (var i = 0; i < 2; i++) { s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(3); }
        s.Frames(20);
        Assert.Equal(Above + 1, s.Word("big"));
        s.Key(Tab); s.Frames(10);
        Assert.Equal(0, s.Word("big"));
    }

    [Fact]
    public void Copies_mirrors_names_and_colours()
    {
        using var s = new Session(make: true);
        s.Add(Wedge);
        s.Key(KeyD, Cmd);
        Assert.Equal(["Wedge", "Wedge"], s.Doc.Select(p => p.Name));
        s.Key(Backspace); s.Key(KeyA, Cmd);
        var high = (int x) => s.Only.Points.Where(p => p.Z == 500).All(p => p.X == x);
        Assert.True(high(500));
        s.Menu(1, 5, 2, 0);                                     // left and right changed over
        Assert.True(high(-500));
        Assert.Equal(1, s.Only.Closed());

        s.Menu(1, 7, 2); s.Answer("3,0,20,0");                  // three in a row, away from us
        Assert.Equal([-500, 1500, 3500], s.Doc.Select(p => p.Points.Min(q => q.Y)));
        s.Key(KeyG, Cmd);                                       // put together: one
        Assert.Equal((3, 18), (s.Only.Closed(), s.Only.Points.Length));
        s.Menu(1, 10, 3); s.Answer("Roofs, all three of them");
        Assert.Equal("Roofs, all thre", s.Only.Name);
        s.Menu(1, 10, 3); s.Answer("ÅÄÖåäöÅÄÖ");                // (fifteen bytes, and no half letter)
        Assert.Equal("ÅÄÖåäöÅ", s.Only.Name);
        s.Menu(1, 10, 3); s.Answer("Roof");
        Assert.Equal("Roof", s.Only.Name);
        s.Band(328 + 4 * 11 + 5, 9);                            // the fifth colour of the upper row: red
        var colour = Assert.Single(s.Only.Faces.Select(f => f.Colour).Distinct());
        var at = 32 + colour * 4;
        Assert.True(s.Bytes[at + 1] > 150 && s.Bytes[at + 2] < 90 && s.Bytes[at + 3] < 110, Convert.ToHexString(s.Bytes, at, 4));

        s.Key(KeyA, Cmd); s.Key(Backspace);
        s.Add(Box); s.Answer("20,0,0"); s.Answer("*0.5");
        s.Press(Above, (2000, 0, 0));                           // four round the middle, as the view pressed last sees it
        s.Menu(1, 8, 2); s.Answer("4");
        Assert.Equal(4, s.Doc.Length);
        Assert.Equal([(-2250, -250), (-250, -2250), (-250, 1750), (1750, -250)], s.Doc.Select(p => (p.Points.Min(q => q.X), p.Points.Min(q => q.Y))).Order());
        Assert.All(s.Doc, p => Assert.Equal(1, p.Closed()));
    }

    [Fact]
    public void What_is_made_is_saved_and_opened_and_asked_about()
    {
        using var s = new Session(make: true);
        var castle = File.ReadAllBytes(Path.Combine(s.Dir, "examples", "models", "castle.3D2"));
        File.WriteAllBytes(Path.Combine(s.Dir, "castle.3D2"), castle);
        s.Add(Cylinder); s.Add(Box); s.Answer("0,0,10");
        s.Key(KeyS, Cmd); s.Frames(20);
        s.Type("tower"); s.Key(Return); s.Frames(30);
        Assert.Equal("tower.n68m", s.Title);
        var file = File.ReadAllBytes(Directory.GetFiles(s.Dir, "tower.n68m", SearchOption.AllDirectories).Single());
        Assert.Equal(["Cylinder", "Box"], Parts(file).Select(p => p.Name));
        Assert.All(Parts(file), p => Assert.False(p.Chosen));   // (that is not the file's)
        s.Key(KeyA, Cmd); s.Answer("1,0,0");
        Assert.Equal("* tower.n68m", s.Title);
        s.Key(KeyN, Cmd); s.Frames(20);                         // asked: Esc, nothing is lost
        s.Key(Esc); s.Frames(20);
        Assert.Equal(("* tower.n68m", 2), (s.Title, s.Doc.Length));
        s.Key(KeyS, Cmd); s.Frames(20);
        Assert.Equal("tower.n68m", s.Title);
        s.Open("castle");                                       // CAD-3D's: saved as one of Nova's, under a name it asks for
        Assert.Equal(("castle.3D2", 8), (s.Title, s.Doc.Length));
        s.Key(KeyA, Cmd); s.Answer("<90");
        s.Key(KeyS, Cmd); s.Frames(20);
        s.Key(Return); s.Frames(30);
        Assert.Equal("castle.n68m", s.Title);
        Assert.Equal(castle, File.ReadAllBytes(Path.Combine(s.Dir, "castle.3D2")));
        Assert.Equal(8, Parts(File.ReadAllBytes(Path.Combine(s.Dir, "castle.n68m"))).Length);
        s.Open("tower");
        Assert.Equal(("tower.n68m", 2), (s.Title, s.Doc.Length));
        Assert.Equal((100, 0), (s.Doc[0].Points.Max(p => p.X) - 500, s.Word("asking")));
    }

    [Fact]
    public void Whatever_is_done_its_objects_hold_together_and_nothing_is_drawn_outside_the_window()
    {
        using var s = new Session(make: true);
        s.Frames(10);
        s.To(900, 600); s.Frames(5);
        var outside = s.Beyond();
        var random = new Random(68);
        (int X, int Y) Any(int pane) { var (x, y, w, h) = s.Pane(pane); return (x + random.Next(w), y + random.Next(h)); }
        for (var n = 0; n < 260; n++)
        {
            var did = random.Next(14);
            switch (did)
            {
                case 0: case 1: if (s.Doc.Length < 12) s.Add(random.Next(9)); break;
                case 2: case 3: case 4: case 5:
                {
                    var pane = random.Next(4);
                    var (a, b) = (Any(pane), Any(pane));
                    s.Drag(a.X, a.Y, b.X, b.Y, random.Next(4) switch { 0 => [Shift], 1 when pane != Camera => [Alt], _ => [] });
                    break;
                }
                case 6: s.Key(KeyZ, random.Next(3) == 0 ? [Cmd, Shift] : [Cmd]); break;
                case 7: s.Key(KeyA, Cmd); s.Answer($"{(random.Next(2) == 0 ? "*0." : "<")}{random.Next(1, 99)}"); s.Key(Esc); break;
                case 8: s.Key(new[] { s.Doc.Length < 12 ? KeyD : KeyR, KeyR, KeyG }[random.Next(3)], Cmd); break;
                case 9: s.Type("0"); break;
                case 10: s.Set("ms_look", random.Next(4)); s.Type("p"); break;
                case 11: s.To(s.Pane(random.Next(4)).X + 40, s.Pane(random.Next(4)).Y + 40); s.M.Input.Wheel(random.Next(-6, 7)); s.Frames(8); break;
                case 12:
                    s.Add(random.Next(2) == 0 ? Spin : Outline);
                    for (var i = random.Next(2, 9); i > 0; i--) { var (x, y) = Any(Front); s.Press(x, y, random.Next(3) == 0 ? [Shift] : []); }
                    s.Key(Return); s.Frames(5); s.Key(Return); s.Frames(5); s.Key(Esc);
                    break;
                case 13: s.Key(random.Next(3) == 0 ? Backspace : Tab); break;
            }
            s.Frames(3);
            for (var i = 0; i < 200 && s.Word("doing") != 0; i++) s.Frames(1);
            Assert.True(s.Word("big") >= 0 && s.Word("doing") == 0, $"{n}: {did}");
            foreach (var part in s.Doc) Assert.True(part.Faces.Length > 0 && part.Points.Length > 0, $"{n}: {did}");
            Assert.Equal((s.Doc.Sum(p => p.Points.Length), s.Doc.Sum(p => p.Faces.Length)), s.Counts);
        }
        s.Key(Esc); s.To(900, 600); s.Frames(20);
        if (s.Word("big") != 0) { s.Key(Tab); s.Frames(20); }
        var now = s.Beyond();
        Assert.Equal(-1, Enumerable.Range(0, now.Length).FirstOrDefault(i => now[i] != outside[i], -1));
        while (s.Long("hist_i") > 0) { var was = s.Long("hist_i"); s.Key(KeyZ, Cmd); if (s.Long("hist_i") == was) break; }
        Assert.InRange(s.Long("hist_n"), 1, 101);
    }

    /// <summary>A key pressed and let go of while an app is busy comes with the keys that were held then: a quick
    /// Cmd+Z undoes, it is not a z. And what is typed is not slow because what is shown is large.</summary>
    [Fact]
    public void Quick_keys_are_not_lost_while_a_large_object_is_drawn()
    {
        using var s = new Session(make: true);
        s.Open("castle"); s.Key(KeyA, Cmd); s.Menu(2, 0, 0); s.Frames(30);
        for (var n = 0; n < 3; n++) { s.Key(KeyD, Cmd); s.Frames(60); }
        s.Key(KeyA, Cmd); s.Frames(90);
        var (steps, faces) = (s.Long("hist_i"), s.Counts.Faces);
        Assert.Equal(4 * 988, faces);

        s.M.Input.KeyDown(Cmd); s.M.Input.KeyDown(KeyZ); s.M.Input.KeyUp(KeyZ); s.M.Input.KeyUp(Cmd); // … all in one frame
        s.Frames(120);
        Assert.Equal(steps - 1, s.Long("hist_i"));
        s.M.Input.KeyDown(Cmd); s.M.Input.KeyDown(Shift); s.M.Input.KeyDown(KeyZ);
        s.M.Input.KeyUp(KeyZ); s.M.Input.KeyUp(Shift); s.M.Input.KeyUp(Cmd);
        s.Frames(120);
        Assert.Equal(steps, s.Long("hist_i"));

        s.Type("1"); s.Frames(90);
        const string more = "0.5,20.25,-3.75";
        foreach (var ch in more) s.M.Input.Text(ch.ToString());
        s.Frames(8);
        Assert.Equal("1" + more, s.Text(s.At("ask_buf")));
        for (var n = 0; n < 6; n++) s.Key(Backspace);
        Assert.Equal("10.5,20.25", s.Text(s.At("ask_buf")));
        s.Key(Esc); s.Frames(90);
        Assert.Equal((0, steps), (s.Word("asking"), s.Long("hist_i")));
    }
}
