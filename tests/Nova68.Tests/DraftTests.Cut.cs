using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Draft's tools that begin with a line already drawn (draft_cut.i): what crosses it cuts it, it is made longer to
/// the next one, another is drawn beside it, and a circle's radius and the angle of two lines are measured.</summary>
public partial class DraftTests
{
    private const int Radius = 7, Angle = 8, Arrow = 9, TrimTool = 10, ParallelTool = 11, Thin = 1;

    private static Session With(params Item[] items)
    {
        var s = new Session(files: ("t.n68d", File_(0, 1, 10, items)));
        s.Open("t");
        if (s.Long("count") == items.Length) return s;
        var said = s.Said;
        s.Dispose();
        throw new Xunit.Sdk.XunitException($"not opened: {said}");
    }

    /// <summary>The circle an arc is a part of, from its three points.</summary>
    private static (double X, double Y, double R) Round(Item a)
    {
        double ax = a.X2 - a.X1, ay = a.Y2 - a.Y1, bx = a.X3 - a.X1, by = a.Y3 - a.Y1, d = 2 * (ax * by - ay * bx);
        double x = (by * (ax * ax + ay * ay) - ay * (bx * bx + by * by)) / d, y = (ax * (bx * bx + by * by) - bx * (ax * ax + ay * ay)) / d;
        return (a.X1 + x, a.Y1 + y, Math.Sqrt(x * x + y * y));
    }

    private static void On(Item arc, double x, double y, double r)
    {
        var (cx, cy, cr) = Round(arc);
        Assert.InRange(cx, x - 0.02, x + 0.02); Assert.InRange(cy, y - 0.02, y + 0.02); Assert.InRange(cr, r - 0.02, r + 0.02);
    }

    private static void Held(Session s, Action what) { s.M.Input.KeyDown(Shift); s.Frames(2); what(); s.M.Input.KeyUp(Shift); s.Frames(2); }

    // ── Trim ──

    [Fact]
    public void Trimmed_a_line_loses_the_part_between_those_that_cross_it()
    {
        using var s = With(new Item(Line, 2, 40, 60, 200, 60), new Item(Line, 0, 100, 20, 100, 140), new Item(Line, 0, 160, 20, 160, 140));
        s.Type("x");
        Assert.Equal(TrimTool, s.Word("tool"));
        s.Press(130, 62);                                       // in the middle: two of it, as it was drawn
        Assert.Equal([new Item(Line, 2, 40, 60, 100, 60), new Item(Line, 0, 100, 20, 100, 140), new Item(Line, 0, 160, 20, 160, 140),
                      new Item(Line, 2, 160, 60, 200, 60)], s.Items);
        s.Press(100, 100);                                      // it only ends at the first: that is cut there, too
        Assert.Equal(new Item(Line, 0, 100, 20, 100, 60), s.Items[1]);
        s.Press(190, 60);                                       // nothing between it and its end: all of it
        Assert.Equal(3, s.Long("count"));
        s.Press(130, 62);
        Assert.Equal((3, "There is no line there"), (s.Long("count"), s.Said));
        s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);   // each press a change of its own
        Assert.Equal(new Item(Line, 2, 40, 60, 200, 60), s.Items[0]);
        Assert.Equal(3, s.Long("count"));
    }

    [Fact]
    public void Trimmed_a_circle_is_an_arc_and_an_arc_two()
    {
        using var s = With(new Item(Circle, 0, 100, 100, 50), new Item(Line, 0, 40, 130, 200, 130), new Item(Line, 0, 100, 30, 100, 90));
        s.Type("x");
        s.Press(100, 150);                                      // the part over the line: from (60, 130) to (140, 130)
        var arc = s.Items[0];
        Assert.Equal(Arc, arc.Type);
        Assert.Equal([(60.0, 130.0), (140.0, 130.0)], new[] { (arc.X1, arc.Y1), (arc.X2, arc.Y2) }.Order());
        On(arc, 100, 100, 50);
        Assert.True(arc.Y3 < 60);                               // (round under it)
        s.Press(128, 58);                                       // on the right of what crosses it at its foot
        Assert.Equal((Arc, 3), (s.Items[0].Type, s.Long("count")));
        Assert.Contains((100.0, 50.0), new[] { (s.Items[0].X1, s.Items[0].Y1), (s.Items[0].X2, s.Items[0].Y2) });
        On(s.Items[0], 100, 100, 50);
        s.Press(100, 70);                                       // that line, from its end up to the circle
        Assert.Equal(new Item(Line, 0, 100, 30, 100, 50), s.Items[2]);
        s.Press(100, 130);                                      // the line's middle has nothing across it now but the arc's end
        Assert.Equal(new Item(Line, 0, 40, 130, 60, 130), s.Items[1]);
    }

    [Fact]
    public void An_arc_cut_in_its_middle_is_two_of_the_same_circle()
    {
        using var s = With(new Item(Arc, 3, 50, 100, 150, 100, 100, 150), new Item(Line, 0, 80, 20, 80, 190), new Item(Line, 0, 120, 20, 120, 190));
        s.Type("x"); s.Press(100, 150);
        Assert.Equal(4, s.Long("count"));
        foreach (var a in new[] { s.Items[0], s.Items[3] }) { Assert.Equal((Arc, 3), (a.Type, a.Style)); On(a, 100, 100, 50); }
        Assert.Equal((50.0, 100.0, 80.0, 145.83), (s.Items[0].X1, s.Items[0].Y1, s.Items[0].X2, s.Items[0].Y2));
        Assert.Equal((120.0, 145.83, 150.0, 100.0), (s.Items[3].X1, s.Items[3].Y1, s.Items[3].X2, s.Items[3].Y2));
    }

    [Fact]
    public void Circles_cut_each_other_and_a_side_of_a_rectangle_goes_alone()
    {
        using var s = With(new Item(Circle, 0, 80, 100, 40), new Item(Circle, 0, 130, 100, 30), new Item(Rect, 0, 200, 60, 260, 120),
                           new Item(Line, 0, 220, 40, 220, 80));
        s.Type("x");
        s.Press(120, 100);                                      // the first's part inside the other: they meet at x = 112
        var a = s.Items[0];
        Assert.Equal(Arc, a.Type);
        On(a, 80, 100, 40);
        Assert.Equal([(112.0, 76.0), (112.0, 124.0)], new[] { (a.X1, a.Y1), (a.X2, a.Y2) }.Order());
        s.Press(230, 60);                                       // the lower side, from where the line crosses it
        Assert.Equal(7, s.Long("count"));                       // (three sides whole, and what is left of that one)
        var lines = s.Items.Where(i => i.Type == Line).ToArray();
        Assert.Contains(new Item(Line, 0, 200, 60, 220, 60), lines);
        Assert.Contains(new Item(Line, 0, 260, 60, 260, 120), lines);
        Assert.Contains(new Item(Line, 0, 260, 120, 200, 120), lines);
        Assert.Contains(new Item(Line, 0, 200, 120, 200, 60), lines);
    }

    [Fact]
    public void With_Shift_a_line_goes_on_to_the_next_it_meets()
    {
        using var s = With(new Item(Line, 0, 40, 60, 90, 60), new Item(Line, 0, 160, 20, 160, 140), new Item(Line, 0, 220, 20, 220, 140),
                           new Item(Circle, 0, 260, 110, 15));
        s.Type("x");
        Held(s, () => { s.Press(85, 60); });
        Assert.Equal(new Item(Line, 0, 40, 60, 160, 60), s.Items[0]);
        Held(s, () => { s.Press(150, 60); });                   // and then to the one after that
        Assert.Equal(new Item(Line, 0, 40, 60, 220, 60), s.Items[0]);
        Held(s, () => { s.Press(45, 60); });
        Assert.Equal("It would meet nothing that way", s.Said);
        Held(s, () => { s.Press(230, 180); });
        Assert.Equal((4, "There is no line there"), (s.Long("count"), s.Said));
        Held(s, () => { s.Press(245, 110); });                  // a circle has no end
        Assert.Equal((4, "Only a line or an arc is made longer"), (s.Long("count"), s.Said));
    }

    [Fact]
    public void An_arc_goes_on_round_its_circle_to_a_line()
    {
        using var s = With(new Item(Arc, 0, 60, 110, 100, 150, 76, 142), new Item(Line, 0, 20, 86, 180, 86));
        s.Type("x");
        Held(s, () => { s.Press(93, 149); });                   // (100 + 32, 110 − 24): on its circle
        Assert.Equal((60.0, 110.0, 132.0, 86.0), (s.Items[0].X1, s.Items[0].Y1, s.Items[0].X2, s.Items[0].Y2));
        On(s.Items[0], 100, 110, 40);
        Held(s, () => { s.Press(61, 118); });
        Assert.Equal((68.0, 86.0, 132.0, 86.0), (s.Items[0].X1, s.Items[0].Y1, s.Items[0].X2, s.Items[0].Y2));
        On(s.Items[0], 100, 110, 40);
    }

    [Fact]
    public void What_is_locked_or_hidden_is_not_trimmed_and_the_hidden_cuts_nothing()
    {
        using var s = With(new Item(Line, 0, 40, 60, 200, 60), new Item(Line, 0, 100, 20, 100, 140));
        s.Press(150, 60); Choose(s, LayerItem + 1);             // the first on the second layer, and that one locked
        s.Key(Esc); Choose(s, Lock); Choose(s, LayerItem);
        s.Type("x"); s.Press(150, 60);
        Assert.Equal((2, "There is no line there"), (s.Long("count"), s.Said));
        s.Press(100, 100);                                      // (it cuts, though)
        Assert.Equal(new Item(Line, 0, 100, 20, 100, 60), s.Items[1]);
        s.Key(KeyZ, Cmd);
        Choose(s, LayerItem + 1); Choose(s, Lock); Choose(s, Hide); Choose(s, LayerItem);
        s.Type("x"); s.Press(100, 100);
        Assert.Equal([new Item(Line, 0, 40, 60, 200, 60)], s.Items);    // nothing seen crosses it: all of it
    }

    [Fact]
    public void A_trimmed_side_of_what_is_hatched_takes_the_hatching_away()
    {
        using var s = With(new Item(Rect, 0, 60, 60, 160, 140), new Item(Line, 0, 100, 20, 100, 170));
        s.Press(60, 100); Choose(s, Hatch + 1); s.Key(Esc);
        Assert.NotEqual(0, More(s, 0).Pattern);
        s.Type("x"); s.Press(130, 60);
        Assert.Equal(5, s.Long("count"));
        for (var i = 0; i < 5; i++) Assert.Equal((0, 0), (More(s, i).Part, More(s, i).Pattern));
    }

    // ── Parallel ──

    [Fact]
    public void Beside_a_line_where_it_is_pressed_or_as_far_as_is_typed()
    {
        using var s = With(new Item(Line, 2, 40, 60, 140, 60), new Item(Line, 0, 160, 20, 220, 100));
        s.Type("o");
        Assert.Equal(ParallelTool, s.Word("tool"));
        s.Press(80, 60); s.Move(90, 81);
        Assert.Equal("20 mm", s.Told);
        s.Press(90, 81);
        Assert.Equal(new Item(Line, 2, 40, 80, 140, 80), s.Items[2]);
        s.Press(80, 60); s.Move(80, 40); s.Enter("12.5");       // on the side the pointer is
        Assert.Equal(new Item(Line, 2, 40, 47.5, 140, 47.5), s.Items[3]);
        s.Press(190, 60); s.Move(240, 60); s.Key(Return);       // Return alone: as far as the last one
        Assert.Equal(new Item(Line, 0, 170, 12.5, 230, 92.5), s.Items[4]);
        s.Drag(80, 60, 80, 110);                                // drawn from it
        Assert.Equal(new Item(Line, 2, 40, 110, 140, 110), s.Items[5]);
        s.Press(80, 60); s.Enter("0");
        s.Press(250, 180); s.Press(250, 180);
        Assert.Equal(7, s.Long("count"));
        s.Press(10, 190);
        Assert.Equal("There is no line there", s.Said);
    }

    [Fact]
    public void Beside_a_rectangle_a_circle_and_an_arc_is_a_larger_or_a_smaller_one()
    {
        using var s = With(new Item(Rect, 1, 60, 60, 120, 100), new Item(Circle, 0, 200, 80, 30), new Item(Arc, 0, 60, 150, 100, 150, 80, 170));
        s.Type("o");
        s.Press(90, 60); s.Move(90, 30); s.Enter("10");
        Assert.Equal(new Item(Rect, 1, 50, 50, 130, 110), s.Items[3]);
        s.Press(90, 60); s.Move(90, 80); s.Enter("15");
        Assert.Equal(new Item(Rect, 1, 75, 75, 105, 85), s.Items[4]);
        s.Press(90, 60); s.Move(90, 80); s.Enter("20");         // (nothing would be left of it)
        Assert.Equal(5, s.Long("count"));
        s.Key(Esc);
        s.Press(230, 80); s.Move(200, 80); s.Enter("5");
        Assert.Equal(new Item(Circle, 0, 200, 80, 25), s.Items[5]);
        s.Press(80, 170); s.Move(80, 190); s.Enter("10");
        On(s.Items[6], 80, 150, 30);
        Assert.Equal((50.0, 150.0, 110.0, 150.0), (s.Items[6].X1, s.Items[6].Y1, s.Items[6].X2, s.Items[6].Y2));
    }

    // ── Radius and angle ──

    [Fact]
    public void A_circles_diameter_an_arcs_radius_and_with_Shift_the_other()
    {
        using var s = With(new Item(Circle, 0, 80, 100, 40), new Item(Arc, 0, 160, 60, 240, 60, 200, 100));
        s.Type("u");
        Assert.Equal(Radius, s.Word("tool"));
        s.Press(80, 140); s.Move(130, 170);
        Assert.Equal("Ø 80 mm", s.Told);
        s.Press(130, 170);
        Assert.Equal(new Item(Radius, Thin, 80, 100, 80, 140, 130, 170), s.Items[2]);
        s.Press(200, 100); s.Move(200, 130);
        Assert.Equal("R 40 mm", s.Told);
        s.Press(200, 130);
        Assert.Equal(new Item(Radius, Thin, 200, 60, 240, 60, 200, 130), s.Items[3]);
        s.Press(80, 140);
        Held(s, () => s.Press(60, 80));
        Assert.Equal(new Item(Radius, Thin, 80, 100, 120, 100, 60, 80), s.Items[4]);
        s.Press(30, 30);
        Assert.Equal("There is no circle or arc there", s.Said);
        s.Key(Esc);
        s.Press(130, 170);                                      // chosen by its number, and that dragged
        Assert.Equal([2], s.Chosen);
        s.Drag(130, 170, 30, 180);
        Assert.Equal(new Item(Radius, Thin, 80, 100, 80, 140, 30, 180), s.Items[2]);
        Choose(s, Quarter);                                     // turned, it still says the diameter
        var r = s.Items[2];
        Assert.Equal((r.X1, r.Y1 + 40), (r.X2, r.Y2));
        Choose(s, MirrorX); Choose(s, MirrorY);
        r = s.Items[2];
        Assert.Equal((r.X1, r.Y1 + 40), (r.X2, r.Y2));
    }

    [Fact]
    public void The_angle_of_two_lines_on_the_side_the_pointer_is()
    {
        using var s = With(new Item(Line, 0, 100, 60, 200, 60), new Item(Line, 0, 120, 80, 180, 140), new Item(Rect, 0, 220, 40, 280, 100));
        double Of(int i)
        {
            var a = s.Items[i];
            Assert.Equal((Angle, Thin), (a.Type, a.Style));
            var d = Math.Abs(Math.Atan2(a.Y2 - a.Y1, a.X2 - a.X1) - Math.Atan2(a.Y3 - a.Y1, a.X3 - a.X1)) * 180 / Math.PI;
            return d > 180 ? 360 - d : d;
        }
        s.Type("n");
        Assert.Equal(Angle, s.Word("tool"));
        s.Press(180, 60); s.Press(160, 120);                    // (they meet at 100, 60, before the second begins)
        s.Move(160, 80);
        Assert.Equal("45°", s.Told);
        s.Press(160, 80);
        Assert.Equal((100.0, 60.0), (s.Items[3].X1, s.Items[3].Y1));
        Assert.InRange(Of(3), 44.99, 45.01);
        s.Press(180, 60); s.Press(160, 120); s.Move(90, 90);    // to their left: the rest of the half turn
        Assert.Equal("135°", s.Told);
        s.Press(90, 90);
        Assert.InRange(Of(4), 134.99, 135.01);
        s.Press(250, 40); s.Press(220, 70); s.Press(240, 60);   // a rectangle's sides
        Assert.InRange(Of(5), 89.99, 90.01);
        s.Press(180, 60); s.Press(250, 100);                    // those are side by side
        Assert.Equal(("Those two never meet", 1), (s.Said, s.Word("n")));
        s.Key(Esc); s.Key(Esc);
        var far = Math.Sqrt(Math.Pow(s.Items[3].X2 - 100, 2) + Math.Pow(s.Items[3].Y2 - 60, 2));
        var (cos, sin) = (Math.Cos(Math.PI / 8), Math.Sin(Math.PI / 8));
        s.Press(100 + far * cos, 60 + far * sin);               // chosen by its arc, and that made larger by its middle
        Assert.Equal([3], s.Chosen);
        s.Drag(100 + far * cos, 60 + far * sin, 100 + 80 * cos, 60 + 80 * sin);
        Assert.InRange(s.Items[3].X2, 170, 190);         // (the grid is 10 mm)
        Assert.InRange(Of(3), 44.99, 45.01);
        Choose(s, MirrorX); Assert.InRange(Of(3), 44.99, 45.01);
        Choose(s, Quarter); Assert.InRange(Of(3), 44.99, 45.01);
    }

    // ── All of them ──

    [Fact]
    public void Radius_and_angle_are_saved_and_a_drawing_with_them_opens_again()
    {
        using var s = With(new Item(Circle, 0, 80, 100, 40), new Item(Line, 0, 100, 60, 200, 60), new Item(Line, 0, 120, 80, 180, 140));
        s.Type("u"); s.Press(80, 140); s.Press(130, 170);
        s.Type("n"); s.Press(180, 60); s.Press(160, 120); s.Press(160, 80);
        var were = s.Items;
        Assert.Equal(5, were.Length);
        s.Key(KeyS, Cmd); s.Frames(20);
        var saved = File.ReadAllBytes(Path.Combine(s.Dir, "examples", "drawings", "t.n68d"));
        Assert.Equal(2, saved[5]);                              // (what an older Draft does not know)
        s.Key(KeyN, Cmd); s.Frames(10);
        s.Open("t");
        Assert.Equal(were, s.Items);
        saved[32 + 4 * 32] = 9;                                 // no such kind
        File.WriteAllBytes(Path.Combine(s.Dir, "examples", "drawings", "bad.n68d"), saved);
        s.Open("bad");
        Assert.Equal(were, s.Items);
        Assert.NotEqual("", s.Said);
    }

    [Fact]
    public void The_tools_are_at_the_left_and_in_the_menu_and_fit_a_small_window()
    {
        using var s = WithParts(("Flags/Flag", Part(0, 0, false, Flag)));
        var high = (s.Long("win_h") - 45) / 13;
        for (var i = PartTool; i >= 0; i--)
        {
            s.PressAt(12, 29 + (i * 2 + 1) * high / 2);
            Assert.Equal(i, s.Word("tool"));
        }
        Choose(s, 140 + ParallelTool);
        Assert.Equal(ParallelTool, s.Word("tool"));
        s.Type("lx"); Assert.Equal(TrimTool, s.Word("tool"));
        s.Type("5"); Assert.Equal(0, s.M.Bus.Read8(s.At("typed")));   // (there is nothing to type there)
    }
}
