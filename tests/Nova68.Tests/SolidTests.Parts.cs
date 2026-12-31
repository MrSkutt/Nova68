using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Faces and corners of Solid's objects (HD/system/apps/solid_part.i): chosen in the views, moved, sized and coloured, pulled
/// out, halved and put together, and the objects without a hole all the while.</summary>
public partial class SolidTests
{
    private const int KeyDelete = 0x4C;

    private sealed partial class Session
    {
        /// <summary>What of the faces, or the corners, is chosen.</summary>
        public int[] ChosenFaces => Marked("sel_f", Long("sel_nf"));
        public int[] ChosenCorners => Marked("sel_v", Long("sel_nv"));
        public void BandTwice(int x, int y)
        {
            var (l, t) = Corner; To(l + x, t + y);
            for (var i = 0; i < 2; i++) { M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(3); }
            Frames(30);
        }
        /// <summary>The document's colours.</summary>
        public int[] Colours { get { var b = Bytes; return [.. Enumerable.Range(0, b[8] << 8 | b[9]).Select(i => b[33 + i * 4] << 16 | b[34 + i * 4] << 8 | b[35 + i * 4])]; } }
        /// <summary>The slider of red, green or blue taken to a value.</summary>
        public void Slide(int which, int value)
        {
            var (l, t) = Corner; var (x, y) = (l + Long("cp_x") + 42 + 5, t + 30 + 20 + 18 * which + 7);
            Drag(x + 64, y, x + value / 2, y);
        }
        private int[] Marked(string name, int n) { var at = (uint)Long(name); return [.. Enumerable.Range(0, n).Where(i => M.Bus.Read8(at + (uint)i) != 0)]; }
        public (int X, int Y, int Z)[] Corners { get { var all = Doc.SelectMany(p => p.Points).ToArray(); return [.. ChosenCorners.Select(i => all[i]).Order()]; } }
        /// <summary>A click on point n (of them all) as the camera sees it, once the camera's view is the last drawn.</summary>
        public void PressSeen(int n, params int[] held)
        {
            Type("+"); Type("-");                               // (all four drawn, the camera's last)
            var at = (uint)Long("ms_points") + (uint)n * 16;
            var (l, t, _, _) = Pane(Camera);
            Press(l + ((int)M.Bus.Read32(at) >> 4), t + ((int)M.Bus.Read32(at + 4) >> 4), held);
        }
    }

    [Fact]
    public void A_flat_face_is_chosen_whole_coloured_moved_and_sized()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        s.Type("f");
        Assert.Equal((1, 0), (s.Word("part"), s.ChosenFaces.Length));
        s.Press(Above, (100, 200, 0));                          // its top: two three-cornered ones
        Assert.Equal(2, s.ChosenFaces.Length);
        Assert.All(s.Corners, p => Assert.Equal(500, p.Z));
        Assert.Equal(4, s.Corners.Length);
        var before = s.Doc[0].Faces.Select(f => f.Colour).ToArray();
        s.Band(328 + 4 * 11 + 5, 9);                            // red, for it alone
        var now = s.Doc[0].Faces.Select(f => f.Colour).ToArray();
        Assert.Equal(s.ChosenFaces, Enumerable.Range(0, now.Length).Where(i => now[i] != before[i]));
        Assert.Single(s.ChosenFaces.Select(i => now[i]).Distinct());

        s.Drag(Front, (100, 0, 500), (100, 0, 900));            // seen from its edge: up
        Assert.Equal((1000, 1000, 1400), s.Doc[0].Size);
        Assert.Equal(1, s.Doc[0].Closed());
        Assert.Equal(2, s.ChosenFaces.Length);
        s.Drag(Above, (500, 500, 0), (0, 0, 0));                // and made half as large by a handle: the corner across stays
        Assert.Equal([(-500, -500, 900), (-500, 0, 900), (0, -500, 900), (0, 0, 900)], s.Corners);
        Assert.Equal((1000, 1000, 1400), s.Doc[0].Size);
        Assert.Equal(1, s.Doc[0].Closed());
        s.Answer("<45");                                        // typed: turned
        Assert.Equal(1, s.Doc[0].Closed());
        s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
        Assert.Equal((1000, 1000, 1000), s.Doc[0].Size);

        s.Press(Front, (0, 0, 0));                              // the front, and with Shift the right one too
        s.Press(FromRight, (0, 0, 0), Shift);
        Assert.Equal(4, s.ChosenFaces.Length);
        s.Press(Front, (0, 0, 0), Shift);
        Assert.Equal(2, s.ChosenFaces.Length);
        Assert.All(s.Corners, p => Assert.Equal(500, p.X));
        s.Key(Esc);
        Assert.Equal((0, 1), (s.ChosenFaces.Length, s.Word("part")));
        s.Key(Esc);
        Assert.Equal(0, s.Word("part"));
        Assert.True(s.Doc[0].Chosen);                           // (as it was)
    }

    [Fact]
    public void Faces_are_pulled_out_and_pushed_in()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        s.Type("e");
        Assert.StartsWith("First F", s.Said);
        s.Type("f"); s.Press(Above, (0, 0, 0));
        s.Type("e"); s.Answer("3");
        Assert.Equal((1000, 1000, 1300), s.Doc[0].Size);
        Assert.Equal((1, 12, 20), (s.Doc[0].Closed(), s.Doc[0].Points.Length, s.Doc[0].Faces.Length));
        Assert.Equal(1300, s.Doc[0].Volume, 3);
        Assert.Equal(2, s.ChosenFaces.Length);                  // the same face, higher up
        Assert.All(s.Corners, p => Assert.Equal(800, p.Z));
        s.Press(Front, (0, 0, 600));                            // and its side is one with the old one
        Assert.Equal(4, s.ChosenFaces.Length);
        s.Press(Above, (300, 300, 0));

        s.Type("e"); s.Answer("0"); s.Answer("*0.5");           // a smaller one in it, pushed in: a pocket
        s.Type("e"); s.Answer("-4");
        Assert.Equal(1300 - 5 * 5 * 4, s.Doc[0].Volume, 3);
        Assert.Equal(1, s.Doc[0].Closed());
        Assert.All(s.Corners, p => Assert.Equal(400, p.Z));
        Assert.Equal([(-250, -250), (-250, 250), (250, -250), (250, 250)], s.Corners.Select(p => (p.X, p.Y)));

        s.Key(KeyN, Cmd); s.Frames(20); s.Key(Return); s.Frames(20);
        Assert.Equal(0, s.Word("part"));
        s.Add(Cylinder); s.Type("f"); s.Press(Front, (0, 0, 0));     // one of its sides: outwards
        s.Type("e"); s.Answer("5");
        Assert.Equal(1, s.Doc[0].Closed());
        Assert.Equal(-1000, s.Doc[0].Points.Min(p => p.Y), 12.0);
        s.Key(KeyA, Cmd); var was = s.Bytes;                    // all of it round: nothing to pull it from
        s.Type("e"); s.Answer("5");
        Assert.Equal(1, s.Doc[0].Closed());
        Assert.Equal(was.Length, s.Bytes.Length);
    }

    [Fact]
    public void Faces_pulled_out_may_get_smaller_and_edges_a_slant()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        s.Type("f"); s.Press(Above, (0, 0, 0));
        s.Type("e"); s.Answer("2,1");                           // a slanting edge round the top
        Assert.Equal([(-400, -400, 700), (-400, 400, 700), (400, -400, 700), (400, 400, 700)], s.Corners);
        Assert.Equal(1000 + 2 / 3.0 * (100 + 64 + 80), s.Doc[0].Volume, 1);
        Assert.Equal((1, 12, 20), (s.Doc[0].Closed(), s.Doc[0].Points.Length, s.Doc[0].Faces.Length));
        s.Type("e"); s.Answer("0,-0.5"); s.Type("e"); s.Answer("0,1.5"); s.Type("e"); s.Answer("-3");
        Assert.Equal(1, s.Doc[0].Closed());
        Assert.Equal([(-300, -300, 400), (-300, 300, 400), (300, -300, 400), (300, 300, 400)], s.Corners);
        var was = s.Bytes;
        s.Type("e"); s.Answer("1,4");                           // more than there is
        Assert.Contains("no room", s.Said);
        Assert.Equal(was, s.Bytes);

        s.Key(KeyN, Cmd); s.Frames(20); s.Key(Return); s.Frames(20);
        s.Add(Letters); s.Answer("Bo8"); s.Type("f");           // letters: their fronts, by a box from above, holes and all
        var (from, to) = (s.Doc.Min(p => p.Points.Min(q => q.X)), s.Doc.Max(p => p.Points.Max(q => q.X)));
        var front = s.Doc[0].Points.Min(p => p.Y);
        var volume = s.Doc.Sum(p => p.Volume);
        s.Drag(Above, (from - 300, front - 200, 0), (to + 300, front + 60, 0));
        Assert.All(s.Corners, p => Assert.Equal(front, p.Y));
        var fronts = s.ChosenFaces;
        s.Key(Esc);
        s.Drag(Front, (from - 200, 0, -900), (to + 200, 0, 900));    // (or by one round them from the front: those one sees)
        Assert.Equal(fronts, s.ChosenFaces);
        s.Type("e"); s.Answer("0.3,0.2");
        Assert.All(s.Corners, p => Assert.Equal(front - 30, p.Y));
        foreach (var part in s.Doc) part.Closed();
        Assert.InRange(s.Doc.Sum(p => p.Volume), volume * 1.02, volume * 1.3);
        Assert.Equal(s.Corners.Length, s.Corners.Distinct().Count());
        Assert.InRange(s.Corners.Min(p => p.X), from + 15, from + 25);
        Assert.InRange(s.Corners.Max(p => p.X), to - 25, to - 15);
    }

    [Fact]
    public void Letters_of_every_kind_get_slanting_edges()
    {
        using var s = new Session(make: true);
        foreach (var text in new[] { "S8", "%g", "&ä", "NM" })  // (short curves that close, holes, dots, sharp corners)
        {
            s.Add(Letters); s.Answer(text); s.Type("f");
            var x = s.Doc.SelectMany(p => p.Points).Max(p => Math.Abs(p.X));
            var volume = s.Doc.Sum(p => p.Volume);
            foreach (var a in new[] { "0.3,0.1", "0.3,0.3", "0.3,-0.3" })
            {
                s.Drag(Front, (-x - 300, 0, -1200), (x + 300, 0, 1200));
                s.Type("e"); s.Answer(a);
                Assert.Equal("", s.Said);
                foreach (var part in s.Doc) part.Closed();
                Assert.InRange(s.Doc.Sum(p => p.Volume), volume * 1.02, volume * 1.35);
                s.Key(KeyZ, Cmd);
            }
            s.Key(KeyA, Cmd); s.Key(KeyDelete);
        }
    }

    [Fact]
    public void Corners_are_moved_halved_and_put_together()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        s.Type("c");
        s.Press(Front, (500, 0, 500));                          // the two that are in line there
        Assert.Equal([(500, -500, 500), (500, 500, 500)], s.Corners);
        s.Drag(Front, (500, 0, 500), (0, 0, 500));
        Assert.Equal(750, s.Doc[0].Volume, 3);
        Assert.Equal(1, s.Doc[0].Closed());
        s.Key(KeyZ, Cmd);
        Assert.Equal(1000, s.Doc[0].Volume, 3);

        s.Press(Front, (500, 0, 500));
        s.Type("m");                                            // the line between them halved: a corner in its middle, chosen
        Assert.Equal([(500, 0, 500)], s.Corners);
        Assert.Equal((1, 9, 14), (s.Doc[0].Closed(), s.Doc[0].Points.Length, s.Doc[0].Faces.Length));
        Assert.Equal(1000, s.Doc[0].Volume, 3);
        s.Type("f"); s.Press(Above, (0, 0, 0));                 // the top is still one face
        Assert.Equal(3, s.ChosenFaces.Length);
        s.Key(KeyZ, Cmd);
        Assert.Equal(8, s.Doc[0].Points.Length);

        s.Type("c"); s.Key(Esc); s.Type("c");
        s.Drag(Front, (-900, 0, 900), (900, 0, 300));           // a box round the four at the top: together they are a point
        Assert.Equal(4, s.Corners.Length);
        s.Key(KeyG, Cmd);
        Assert.Equal([(0, 0, 500)], s.Corners);
        Assert.Equal((1, 5, 6), (s.Doc[0].Closed(), s.Doc[0].Points.Length, s.Doc[0].Faces.Length));
        Assert.Equal(1000 / 3.0, s.Doc[0].Volume, 3);
        foreach (var f in s.Doc[0].Faces)                       // … with a line along every edge, whichever face one asks
        {
            var p = s.Doc[0].Points;
            var up = new[] { p[f.A], p[f.B], p[f.C] }.Count(q => q.Z == 500);
            Assert.Equal(up == 1 ? 3 : 2, int.PopCount(f.Edges));
        }
    }

    [Fact]
    public void A_face_gets_a_corner_in_its_middle_and_becomes_a_roof()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        s.Type("f"); s.Press(Above, (0, 0, 0));
        s.Type("m");
        Assert.Equal((2, 1), (s.Word("part"), s.ChosenCorners.Length));
        Assert.Equal([(0, 0, 500)], s.Corners);
        s.Drag(Front, (0, 0, 500), (0, 0, 1100));
        Assert.Equal(1000 + 100 * 6 / 3.0, s.Doc[0].Volume, 3);
        Assert.Equal((1, 9, 14), (s.Doc[0].Closed(), s.Doc[0].Points.Length, s.Doc[0].Faces.Length));

        s.Key(KeyN, Cmd); s.Frames(20); s.Key(Return); s.Frames(20);
        s.Add(Letters); s.Answer("L");                          // its middle does not see all of an L: not done, and said
        s.Type("f"); s.Press(Front, s.Doc[0].Points.Where(p => p.Y < 0).Select(p => (p.X + 60, 0, p.Z + 60)).Min());
        Assert.NotEmpty(s.ChosenFaces);
        var was = s.Bytes;
        s.Type("m");
        Assert.Contains("does not see", s.Said);
        Assert.Equal(was, s.Bytes);
    }

    [Fact]
    public void A_corner_is_chosen_alone_in_the_cameras_view_and_a_face_can_go()
    {
        using var s = new Session(make: true);
        s.Add(Box); s.Type("c");
        var points = s.Doc[0].Points;
        var near = Enumerable.Range(0, 8).MaxBy(i => -points[i].Y * 2 + points[i].Z - points[i].X * Math.Sign(180 - 145));
        s.PressSeen(near);
        Assert.Equal([points[near]], s.Corners);
        s.Answer("0,0,2");
        Assert.Single(s.Doc[0].Points, p => p.Z == points[near].Z + 200);
        Assert.Equal(1, s.Doc[0].Closed());
        s.Key(KeyDelete);
        Assert.Contains("Corners go", s.Said);
        s.Type("f"); s.Press(Above, (-300, 300, 0)); s.Key(KeyDelete);
        Assert.True(s.Doc[0].Faces.Length is 10 or 11);
        s.Key(KeyA, Cmd); s.Key(KeyDelete);                     // all of them: and the object is gone
        Assert.Empty(s.Doc);
        Assert.Equal(0, s.Word("part"));
        s.Key(KeyZ, Cmd);
        Assert.Single(s.Doc);
    }

    [Fact]
    public void A_colour_of_ones_own_is_made_with_three_sliders()
    {
        using var s = new Session(make: true);
        s.Add(Box);
        var start = s.Colours;
        s.BandTwice(328 + 3 * 11 + 5, 9);
        Assert.Equal(1, s.Word("colour_on"));
        s.Slide(0, 200); s.Slide(1, 100); s.Slide(2, 50);
        Assert.Equal(0xC86432, s.Long("cur_rgb"));
        Assert.Contains(0xC86432, s.Colours);
        Assert.Equal(start.Length + 1, s.Colours.Length);       // (and not those on the way)
        Assert.Single(s.Doc[0].Faces.Select(f => f.Colour).Distinct());
        Assert.Equal(0xC86432, s.Colours[s.Doc[0].Faces[0].Colour]);
        s.Frames(20);
        Assert.Contains(0xC86432, Enumerable.Range(0, 16).Select(i => (int)s.M.Bus.Read32(s.At("pal") + 4 * (uint)i)));

        s.Band(328 + 5, 9);                                     // another one; and it, beside the sixteen, again
        Assert.Equal(1, s.Word("own_n"));
        s.Band(s.Long("cp_x") + 8 + 5, 30 + 76 + 5);
        Assert.Equal(0xC86432, s.Long("cur_rgb"));
        Assert.Equal(0xC86432, s.Colours[s.Doc[0].Faces[0].Colour]);
        s.Type("f"); s.Press(Front, (0, 0, 0));                 // for a face; the object keeps the other
        s.Slide(2, 254); s.Slide(2, 0); s.Slide(2, 128);
        Assert.Equal(start.Length + 2, s.Colours.Length);
        Assert.Equal([0xC86432, 0xC86480], s.Doc[0].Faces.Select(f => s.Colours[f.Colour]).Distinct().Order());
        Assert.Equal(2, s.Doc[0].Faces.Count(f => s.Colours[f.Colour] == 0xC86480));
        s.Key(KeyZ, Cmd);
        Assert.Equal([0xC86400, 0xC86432], s.Doc[0].Faces.Select(f => s.Colours[f.Colour]).Distinct().Order());
        s.Key(Esc);
        Assert.Equal((0, 1), (s.Word("colour_on"), s.Word("part")));
        Assert.Equal(1, s.Doc[0].Closed());
    }

    [Fact]
    public void Whatever_is_done_with_faces_and_corners_there_are_no_holes_and_nothing_is_drawn_outside()
    {
        using var s = new Session(make: true);
        var random = new Random(68);
        s.Add(Box); s.Answer("-12,0,0"); s.Add(Cylinder); s.Answer("12,0,0"); s.Add(Letters); s.Answer("Bo"); s.Answer("0,0,12");
        s.Key(0x27);                                            // (0: all of it)
        var beyond = s.Beyond();
        for (var n = 0; n < 60; n++)
        {
            (int, int, int) Place() => (random.Next(-2000, 2000), random.Next(-600, 600), random.Next(-800, 2000));
            var what = random.Next(12);
            switch (what)
            {
                case 0: s.Type("f"); break;
                case 1: s.Type("c"); break;
                case 2: case 3: s.Press(random.Next(4), Place()); break;
                case 4: s.Press(random.Next(4), Place(), Shift); break;
                case 5: s.Drag(random.Next(3), Place(), Place()); break;
                case 6: s.Type("m"); break;
                case 7: if (s.Word("part") == 1 && s.ChosenFaces.Length > 0) { s.Type("e"); s.Answer(random.Next(-3, 6).ToString(System.Globalization.CultureInfo.InvariantCulture)); } break;
                case 8: s.Answer("*1.1"); break;
                case 9: if (s.Word("part") != 0) s.Key(KeyG, Cmd); break;
                case 10: s.Key(KeyZ, Cmd); break;
                case 11: s.Band(328 + random.Next(8) * 11 + 5, 9); break;
            }
            if (s.Word("asking") != 0) s.Key(Esc);
            Assert.NotEmpty(s.Doc);
            foreach (var part in s.Doc)
            {
                var sides = new Dictionary<(int, int), int>();
                foreach (var f in part.Faces) foreach (var side in new[] { (f.A, f.B), (f.B, f.C), (f.C, f.A) }) sides[side] = sides.GetValueOrDefault(side) + 1;
                foreach (var ((a, b), many) in sides) Assert.True(sides.GetValueOrDefault((b, a)) == many, $"{n}, {what}, {part.Name}: open at {part.Points[a]} {part.Points[b]}");
            }
            Assert.Equal(beyond, s.Beyond());
        }
    }
}
