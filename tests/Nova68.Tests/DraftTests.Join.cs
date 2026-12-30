using System.Buffers.Binary;
using System.Text;

namespace Nova68.Tests;

/// <summary>Draft's flow charts (draft_join.i): arrows from box to box that go along with them, things kept together as
/// one, and texts in the middle of a box.</summary>
public partial class DraftTests
{
    private const int GroupIt = 24, Apart = 25, Bent = 55, StraightOn = 56, HeadEnd = 57, HeadBoth = 58, HeadNone = 59;
    private const int KeyG = 0x0A, W1 = 4, W2 = 0x20;                                       // (W1, W2: an arrow's ways out, bits 0–2 and 3–5)

    private static int Group(Session s, int item) => s.M.Bus.Read8((uint)(s.Long("items") + item * 32 + 31));
    private static (double X, double Y)[] Way(Session s, int item)
    {
        var a = s.Items[item];
        Assert.Equal(Arrow, a.Type);
        return [(a.X1, a.Y1), (a.X2, a.Y2)];
    }
    private static Session Boxes(params Item[] more) => new(files: ("t.n68d", File_(0, 1, 5, [new Item(Rect, 0, 40, 100, 80, 120),
        new Item(Rect, 0, 140, 100, 180, 120), new Item(Rect, 0, 140, 40, 180, 60), new Item(Circle, 0, 240, 110, 15), .. more])));

    [Fact]
    public void An_arrow_goes_from_box_to_box_and_along_with_them()
    {
        using var s = Boxes(); s.Open("t");
        s.Type("w"); Assert.Equal(Arrow, s.Word("tool"));
        s.Press(52, 113); s.Press(171, 104);                                                // anywhere in them: from side to side
        Assert.Equal([(80, 110), (140, 110)], Way(s, 4));
        s.Press(147, 103); s.Press(152, 57);                                                // the one under it
        Assert.Equal([(160, 100), (160, 60)], Way(s, 5));
        s.Press(171, 117); s.Press(236, 113);                                               // a circle
        Assert.Equal([(180, 110), (225, 110)], Way(s, 6));
        s.Key(Esc); s.Key(Esc);
        Assert.Equal(0, s.Word("tool"));
        Assert.True(s.Dark(110, 110)); Assert.True(s.Dark(160, 80));

        s.Drag(140, 100, 140, 120);                                                         // the middle box up: its three arrows with it
        Assert.Equal(new Item(Rect, 0, 140, 120, 180, 140), s.Items[1]);
        Assert.Equal([(80, 110), (140, 130)], Way(s, 4));
        Assert.Equal([(160, 120), (160, 60)], Way(s, 5));
        Assert.Equal([(180, 130), (225, 110)], Way(s, 6));
        Assert.True(s.Dark(110, 120)); Assert.False(s.Dark(100, 113.3));                    // round corners, not on the slant
        s.Key(KeyZ, Cmd);
        Assert.Equal([(80, 110), (140, 110)], Way(s, 4));
        s.Press(150, 100); Assert.Equal([1], s.Chosen);
        s.Key(Right); Assert.Equal([(80, 110), (145, 110)], Way(s, 4));                     // with the arrow keys, and typed
        s.Enter("-5,10"); Assert.Equal([(80, 110), (140, 120)], Way(s, 4));
        Assert.Equal([(160, 110), (160, 60)], Way(s, 5));
    }

    /// <summary>What the screen shows along a line: dark at each of these places.</summary>
    private static void Drawn(Session s, params (double X, double Y)[] at) => Assert.All(at, p => Assert.True(s.Dark(p.X, p.Y), $"{p}"));

    [Fact]
    public void An_end_is_dragged_to_another_box_or_a_place_and_the_middle_part_aside()
    {
        using var s = Boxes(); s.Open("t");
        s.Type("w"); s.Press(52, 113); s.Press(171, 54); s.Key(Esc); s.Key(Esc);            // from the first to the one down at the right
        Assert.Equal([(80, 110), (140, 50)], Way(s, 4));
        Drawn(s, (95, 110), (110, 100), (110, 60), (125, 50));
        s.Press(95, 110); Assert.Equal([4], s.Chosen);
        s.Drag(110, 80, 125, 80);                                                           // its middle part
        Assert.Equal([(80, 110), (140, 50)], Way(s, 4));
        Assert.Equal(15, s.Items[4].X3);
        Drawn(s, (100, 110), (125, 90), (132, 50));
        s.Drag(140, 50, 236, 113);                                                          // its end to the circle
        Assert.Equal((225, 110), Way(s, 4)[1]);
        s.Drag(225, 110, 100, 180);                                                         // … and to a place where nothing is
        Assert.Equal([(80, 110), (100, 180)], Way(s, 4));
        s.Drag(80, 110, 160, 47);                                                           // the other to the box below
        Assert.Equal((100, 180), Way(s, 4)[1]);
        Assert.Contains(Way(s, 4)[0], new[] { (160.0, 60.0), (140.0, 50.0) });
        s.Key(Backspace); Assert.Equal(4, s.Items.Length);
    }

    [Fact]
    public void Arrows_have_corners_or_none_and_heads_where_one_likes()
    {
        using var s = Boxes(); s.Open("t");
        s.Type("w"); s.Press(52, 113); s.Press(171, 54); s.Key(Esc); s.Key(Esc);
        s.Press(95, 110);
        int Looks() => (int)Math.Round(s.Items[4].Y3 * 100) & ~0x3F;
        Assert.Equal(0, Looks());
        Choose(s, StraightOn); Assert.Equal(0x40, Looks());
        Drawn(s, (100, 90), (120, 70)); Assert.False(s.Dark(110, 100));
        Choose(s, HeadBoth); Assert.Equal(0xC0, Looks());
        Choose(s, HeadNone); Assert.Equal(0x140, Looks());
        Choose(s, Bent); Choose(s, HeadEnd); Assert.Equal(0, Looks());
        Choose(s, HeadNone); s.Key(Esc);
        s.Type("w"); s.Press(147, 103); s.Press(152, 57);                                   // the ones to come too
        Assert.Equal(0x100, (int)Math.Round(s.Items[5].Y3 * 100) & ~0x3F);
    }

    [Fact]
    public void An_arrow_goes_along_with_what_is_made_larger_turned_and_mirrored()
    {
        using var s = Boxes(); s.Open("t");
        s.Type("w"); s.Press(52, 113); s.Press(171, 104); s.Press(171, 117); s.Press(236, 113); s.Key(Esc); s.Key(Esc);
        s.Press(150, 100); s.Drag(140, 120, 140, 140);                                      // the box higher: the ends still in the middle of its sides
        Assert.Equal(new Item(Rect, 0, 140, 100, 180, 140), Whole(s.Items[1]));
        Assert.Equal([(80, 110), (140, 120)], Way(s, 4));
        Assert.Equal([(180, 120), (225, 110)], Way(s, 5));
        s.Drag(140, 100, 200, 160);                                                         // a corner past the one across: left is left still
        Assert.Equal(new Item(Rect, 0, 180, 140, 200, 160), Whole(s.Items[1]));
        Assert.Equal((180, 150), Way(s, 4)[1]); Assert.Equal((200, 150), Way(s, 5)[0]);
        s.Key(KeyZ, Cmd);
        s.Key(Esc); s.Press(240, 95); s.Enter("20");                                        // the circle larger
        Assert.Equal(new Item(Circle, 0, 240, 110, 20), s.Items[3]);
        Assert.Equal((220, 110), Way(s, 5)[1]);
        s.Key(Esc); s.Press(150, 100); Choose(s, Quarter);                                  // a quarter: what was at the left is under it
        Assert.Equal((160, 100), Way(s, 4)[1]); Assert.Equal((160, 140), Way(s, 5)[0]);
        Assert.Equal((80, 110), Way(s, 4)[0]); Assert.Equal([1], s.Chosen);
        s.Key(KeyZ, Cmd); Assert.Equal((140, 120), Way(s, 4)[1]);
        s.Press(150, 100); Choose(s, MirrorX);
        Assert.Equal((180, 120), Way(s, 4)[1]); Assert.Equal((140, 120), Way(s, 5)[0]);
        s.Key(KeyA, Cmd); Choose(s, MirrorX);                                               // all of it: the arrows as they were
        Assert.Equal(6, s.Items.Length);
        Assert.Equal(s.Items[0].X1 + s.Items[0].X2 > 200, true);
    }
    private static Item Whole(Item i) => i with { X1 = Math.Min(i.X1, i.X2), X2 = Math.Max(i.X1, i.X2), Y1 = Math.Min(i.Y1, i.Y2), Y2 = Math.Max(i.Y1, i.Y2) };

    [Fact]
    public void A_text_is_written_in_the_middle_of_a_box_and_goes_with_it()
    {
        using var s = Boxes(); s.Open("t");
        s.Type("t"); s.PressAt(60, 14); s.Frames(6);                                        // the letters' size: 36 points
        s.M.Input.MouseMove(130, 199); s.Frames(25); s.M.Input.MouseMove(260, 199); s.Frames(3); s.M.Input.MouseMove(260, 309); s.Frames(3);
        s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(12);
        s.Press(60, 110); s.Type("Hello"); s.Key(Return); s.Key(Esc); s.Key(Esc);
        Assert.Equal((6, 4, 60.0, 110.0), (s.Items[4].Type, s.Items[4].Style, s.Items[4].X1, s.Items[4].Y1));
        Assert.Equal(("Hello", 36.0), (Letters(s, 4).Letters, Letters(s, 4).Size));
        int Ink(double x0, double y0, double x1, double y1)
        {
            var (a, b) = (s.Pixel(x0, y0), s.Pixel(x1, y1)); var n = 0;
            for (var y = b.Y; y <= a.Y; y++) for (var x = a.X; x <= b.X; x++) if ((s.M.Screen[y * s.M.Video.ScreenWidth + x] & 255) < 140) n++;
            return n;
        }
        s.Move(20, 20);
        var (left, right) = (Ink(43, 103, 59.5, 117), Ink(60.5, 103, 77, 117));             // as much on both sides of the middle
        Assert.InRange(left, 10, 200); Assert.InRange(right, left * 0.5, left * 2.0);

        s.Drag(40, 100, 40, 130);                                                           // the box is dragged: the text too
        Assert.Equal((60.0, 140.0), (s.Items[4].X1, s.Items[4].Y1));
        Assert.Equal([0, 4], s.Chosen);
        s.Drag(80, 130, 90, 130);                                                           // … and a side of it: it stays in the middle
        Assert.Equal(65.0, s.Items[4].X1);
        s.Key(Esc);
        s.DoublePress(150, 110); s.Type("Is it?"); s.Key(Return); s.Key(Esc);               // twice in a box that has none
        Assert.Equal((160.0, 110.0, "Is it?"), (s.Items[5].X1, s.Items[5].Y1, Letters(s, 5).Letters));
        s.DoublePress(150, 110); s.Key(Backspace); s.Type(" 2?"); s.Key(Return); s.Key(Esc);
        Assert.Equal((6, "Is it 2?"), (s.Items.Length, Letters(s, 5).Letters));
        s.Press(240, 95); s.Key(Return); s.Type("End"); s.Key(Return);                      // Return in the one chosen
        Assert.Equal((240.0, 110.0, "End"), (s.Items[6].X1, s.Items[6].Y1, Letters(s, 6).Letters));
        s.Key(Esc); s.Key(Esc); s.Press(240, 95); s.Key(Backspace);                         // taken away together
        Assert.Equal(5, s.Items.Length);
    }

    [Fact]
    public void A_group_is_chosen_as_one_and_is_a_box_for_arrows()
    {
        using var s = Boxes(new Item(Line, 0, 30, 30, 50, 50), new Item(Line, 0, 50, 50, 70, 30), new Item(Line, 0, 70, 30, 30, 30)); s.Open("t");
        s.Drag(20, 20, 80, 60); Assert.Equal([4, 5, 6], s.Chosen);
        s.Key(KeyG, Cmd);
        Assert.True(Group(s, 4) != 0 && Group(s, 4) == Group(s, 5) && Group(s, 5) == Group(s, 6) && Group(s, 0) == 0);
        s.Key(Esc); s.Press(40, 40); Assert.Equal([4, 5, 6], s.Chosen);                     // one line of it: all of it
        s.Key(Esc); s.Type("w"); s.Press(52, 113); s.Press(50, 36); s.Key(Esc); s.Key(Esc); // to its top, where its lines are
        Assert.Equal([(60, 100), (50, 50)], Way(s, 7));
        s.Press(40, 40); s.Key(Right); Assert.Equal((55, 50), Way(s, 7)[1]);
        s.Key(KeyD, Cmd);                                                                   // another: a group of its own
        Assert.Equal(11, s.Items.Length);
        Assert.True(Group(s, 8) != 0 && Group(s, 8) == Group(s, 10) && Group(s, 8) != Group(s, 4));
        s.Key(Backspace); Assert.Equal(8, s.Items.Length);
        s.Press(45, 40); s.Key(KeyG, Cmd, Shift); s.Key(Esc); s.Press(45, 40);
        Assert.Equal([4], s.Chosen); Assert.Equal(0, Group(s, 5));
        s.Key(KeyG, Cmd); Assert.Contains("two things", s.Said);
    }

    [Fact]
    public void Arrows_groups_and_texts_in_boxes_are_saved_and_older_drawings_as_before()
    {
        using var s = Boxes(new Item(Line, 0, 30, 30, 50, 50), new Item(Line, 0, 50, 50, 70, 30));
        var path = Path.Combine(s.Dir, "examples", "drawings", "t.n68d");
        s.Open("t");
        s.Drag(20, 20, 80, 60); s.Key(KeyG, Cmd); s.Key(KeyS, Cmd); s.Frames(40);
        Assert.Equal(2, File.ReadAllBytes(path)[5]);                                        // a group alone: 0.18.0 opens it
        s.Key(Esc); s.Type("w"); s.Press(52, 113); s.Press(171, 54); s.Key(Esc); s.Key(Esc);
        s.DoublePress(60, 113); s.Type("Början"); s.Key(Return); s.Key(Esc); s.Key(KeyS, Cmd); s.Frames(40);
        var b = Drawing(File.ReadAllBytes(path)); Assert.Equal(3, b[5]);
        var (items, one) = (s.Items, Group(s, 4));
        s.Key(KeyN, Cmd); s.Frames(30); Assert.Equal(0, s.Long("count"));
        s.Open("t");
        Assert.Equal(items, s.Items); Assert.Equal((one, one, 0), (Group(s, 4), Group(s, 5), Group(s, 6)));
        Assert.Equal("Början", Letters(s, 7).Letters);
        foreach (var (at, v) in new[] { (32 + 6 * 32, 10), (32 + 6 * 32 + 25, 2), (32 + 1, 4), (5, 2) }.Select((x, i) => (x, i)).Take(3).Select(x => x.x))
        {
            var bad = (byte[])b.Clone(); bad[at] = (byte)v;                                 // a kind there is not, looks there are not, a line there is not
            File.WriteAllBytes(Path.Combine(s.Dir, "examples", "drawings", "bad.n68d"), bad);
            s.Open("bad"); Assert.True(s.Said != "", $"{at}");
        }
    }

    [Fact]
    public void A_box_with_a_text_is_mirrored_turned_and_rounded_with_its_arrow()
    {
        using var s = Boxes(); s.Open("t");
        s.DoublePress(50, 110); s.Type("One"); s.Key(Return); s.Key(Esc);
        s.Type("w"); s.Press(52, 113); s.Press(171, 104); s.Key(Esc); s.Key(Esc);
        s.Press(45, 100); Assert.Equal([0, 4], s.Chosen);
        Choose(s, MirrorX);
        Assert.Equal((60.0, 110.0, 0.0), (Letters(s, 4).X, Letters(s, 4).Y, Letters(s, 4).Angle));
        Assert.Equal([(40, 110), (140, 110)], Way(s, 5));                                   // (what was its right side is its left)
        s.Key(KeyZ, Cmd); s.Press(45, 100); Choose(s, Quarter);
        Assert.Equal((60.0, 110.0, 90.0), (Letters(s, 4).X, Letters(s, 4).Y, Letters(s, 4).Angle));
        Assert.Equal((60, 130), Way(s, 5)[0]);
        s.Key(KeyZ, Cmd); s.Press(45, 100); Choose(s, RoundIt); s.Enter("5");               // round corners: eight lines, and a box still
        Assert.Equal(4 + 1 + 1 + 7, s.Items.Length);
        var one = Group(s, 0); Assert.NotEqual(0, one);
        Assert.Equal(8, Enumerable.Range(0, 13).Count(i => Group(s, i) == one));
        s.Key(Esc); s.Press(60, 100); s.Key(Up);
        Assert.Equal(115, Letters(s, 4).Y); Assert.Equal([(80, 115), (140, 110)], Way(s, 5));
        Assert.Equal(9, s.Chosen.Length);
    }

    [Fact]
    public void Boxes_with_their_arrows_are_copied_and_a_part_is_one_thing()
    {
        using var s = Boxes(); s.Open("t");
        s.Type("w"); s.Press(52, 113); s.Press(171, 104); s.Key(Esc); s.Key(Esc);
        s.Drag(30, 90, 190, 130); Assert.Equal([0, 1, 4], s.Chosen);
        s.Key(KeyD, Cmd); Assert.Equal(8, s.Items.Length);
        var (dx, dy) = (s.Items[5].X1 - 40, s.Items[5].Y1 - 100);
        Assert.Equal([(80 + dx, 110 + dy), (140 + dx, 110 + dy)], Way(s, 7));
        s.Key(Up); Assert.Equal([(80 + dx, 115 + dy), (140 + dx, 115 + dy)], Way(s, 7));
        Assert.Equal([(80, 110), (140, 110)], Way(s, 4));                                   // the first ones stay
    }
}
