using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Draft's box of parts (draft_parts.i): what is in it (HD/system/parts, made by make_parts.py), a part taken out,
/// turned, mirrored and put in the drawing, signs that are as large on the paper whatever the scale, and one's own.</summary>
public partial class DraftTests
{
    private const int PartTool = 12, HoldTool = 13, KeepPart = 20, ScaleItem = 60, Down = 0x51, Left = 0x50;

    private static string Box => Path.Combine(Root(), "HD", "system", "parts");

    /// <summary>A part's file: its place to be held by in millimetres (0, 0: none said), a sign or a thing of its size.</summary>
    private static byte[] Part(double x, double y, bool sign, params Item[] items)
    {
        var b = File_(0, 1, 10, items);
        b[11] = (byte)(sign ? 1 : 0);
        BinaryPrimitives.WriteInt32BigEndian(b.AsSpan(24), (int)Math.Round(x * 100));
        BinaryPrimitives.WriteInt32BigEndian(b.AsSpan(28), (int)Math.Round(y * 100));
        return b;
    }

    private static Session WithParts(params (string Path, byte[] Holds)[] parts)
    {
        var s = new Session();
        foreach (var (path, holds) in parts)
        {
            var to = Path.Combine(s.Dir, "system", "parts", path + ".n68d");
            Directory.CreateDirectory(Path.GetDirectoryName(to)!);
            File.WriteAllBytes(to, holds);
        }
        return s;
    }

    private static string[] Shown(Session s) => Enumerable.Range(0, s.Long("parts_n")).Select(i => s.Text(s.At("parts_of") + (uint)i * 36)).ToArray();
    private static string Kind(Session s) => s.Text(s.At("kind_is"));
    private static (double W, double H) Size(Session s, int i) =>
        ((int)s.M.Bus.Read32(s.At("part_w") + (uint)i * 4) / 100.0, (int)s.M.Bus.Read32(s.At("part_h") + (uint)i * 4) / 100.0);
    /// <summary>The middle of the box's row <paramref name="i"/> in the window.</summary>
    private static (int X, int Y) Row(Session s, int i) => (s.Long("view_r") + 70, 56 + 36 * i + 18 - s.Long("box_top"));
    private static void PressRow(Session s, int i) { var (x, y) = Row(s, i); s.PressAt(x, y); }

    private static readonly Item[] Flag = [new(Line, 0, 100, 100, 100, 140), new(Rect, 1, 100, 120, 130, 140)];
    private static Item[] FlagAt(double x, double y) => [new(Line, 0, x, y, x, y + 40), new(Rect, 1, x, y + 20, x + 30, y + 40)];

    [Fact]
    public void The_ready_parts_are_all_there_each_with_its_picture()
    {
        using var s = new Session();
        foreach (var f in Directory.GetFiles(Box, "*.n68d", SearchOption.AllDirectories))
        {
            var to = Path.Combine(s.Dir, "system", "parts", Path.GetRelativePath(Box, f));
            Directory.CreateDirectory(Path.GetDirectoryName(to)!);
            File.Copy(f, to);
        }
        string[] kinds = ["Doors and Windows", "Electrical", "Flow Charts", "Furniture", "Garden and Street", "Kitchen and Bath", "Screws and Nuts"];
        s.Type("b"); s.Frames(30);
        for (var k = 0; k < kinds.Length; k++)
        {
            Assert.Equal((PartTool, kinds[k], kinds.Length), (s.Word("tool"), Kind(s), s.Long("kinds_n")));
            var there = Directory.GetFiles(Path.Combine(Box, kinds[k])).Select(f => Path.GetFileNameWithoutExtension(f)!).ToHashSet();
            Assert.Superset(there, Shown(s).ToHashSet());
            Assert.Equal(there.Count, s.Long("parts_n"));       // (none is damaged)
            for (var i = 0; i < there.Count; i++)
            {
                var (at, dark) = (s.Long("box_pic") + i * 44 * 30, 0);
                for (var p = 0; p < 44 * 30; p++) dark += s.M.Bus.Read8((uint)(at + p)) == 255 ? 0 : 1;
                Assert.InRange(dark, 20, 1000);
                Assert.True(Shown(s)[i].Length <= 17, Shown(s)[i]);
            }
            if (kinds[k].StartsWith("Screws"))                  // the numbers in their names as numbers
                Assert.Equal(["M6 Nut", "M6 Nut Side", "M6 Washer", "M6 Washer Side", "M6 x 20", "M6 x 20 Cap", "M6 x 40", "M8 Nut"], Shown(s)[..8]);
            if (kinds[k].StartsWith("Screws"))                  // (its centre lines are not of its size)
                Assert.Equal((11.5, 10.0), (Size(s, 0).W, Math.Round(Size(s, 0).H)));
            if (kinds[k] == "Furniture") Assert.Equal((900.0, 2000.0), Size(s, Array.IndexOf(Shown(s), "Bed 900")));
            s.Key(Right); s.Frames(30);
        }
        Assert.Equal("Screws and Nuts", Kind(s));               // (there is none after it)
        s.Key(Left); s.Frames(30);
        Assert.Equal("Kitchen and Bath", Kind(s));
        s.Type("b");                                            // closed, and opened where it was
        Assert.Equal((0, 0), (s.Word("tool"), s.Word("box_shown")));
        s.Type("b"); s.Frames(30);
        Assert.Equal((1, "Kitchen and Bath"), (s.Word("box_shown"), Kind(s)));
    }

    [Fact]
    public void A_part_is_taken_and_put_where_it_is_held_as_often_as_one_likes()
    {
        using var s = WithParts(("Flags/Flag", Part(100, 100, false, Flag)), ("Flags/No Place", Part(0, 0, false, Flag[1])));
        Choose(s, 140 + 3); Choose(s, 70 + 2);                  // (the layer Blue)
        s.Type("b"); s.Frames(20);
        Assert.Equal(["Flag", "No Place"], Shown(s));
        Assert.Equal((30.0, 40.0), Size(s, 0));
        Assert.Equal(s.Long("win_w") - 160, s.Long("view_r"));
        s.Press(50, 50);                                        // none in the hand
        Assert.Equal(0, s.Long("count"));
        PressRow(s, 0);
        Assert.Equal((2, 0), (s.Long("part_n"), s.Long("count")));
        s.Move(51, 49);
        Assert.True((s.Colour(50, 70) >> 16) < 110 && (s.Colour(50, 70) & 255) > 180, $"{s.Colour(50, 70):x}");       // (seen there, in blue)
        s.Press(51, 49);                                        // to the grid
        s.Press(148, 101);
        Assert.Equal([.. FlagAt(50, 50), .. FlagAt(150, 100)], s.Items);
        Assert.Equal((2, 2), (More(s, 0).Layer, More(s, 3).Layer));
        Assert.True(Group(s, 0) != 0 && Group(s, 0) == Group(s, 1) && Group(s, 2) == Group(s, 3) && Group(s, 2) != Group(s, 0) && Group(s, 2) != 0);
        Assert.Empty(s.Chosen);
        s.Key(KeyZ, Cmd);                                       // each a change of its own
        Assert.Equal(FlagAt(50, 50), s.Items);
        s.Move(52, 92);                                         // to a point there is: the flag's top
        Assert.Equal((50.0, 90.0), s.Pointed);
        s.Enter("20,30.5");                                     // a place typed
        Assert.Equal(FlagAt(20, 30.5), s.Items[2..]);
        s.Key(Down);                                            // the next one: no place of its own, its lower left corner
        Assert.Equal((1, 1), (s.Long("part_i"), s.Long("part_n")));
        s.Press(200, 60);
        Assert.Equal(new Item(Rect, 1, 200, 60, 230, 80), s.Items[4]);
        s.Key(Esc);
        Assert.Equal((0, PartTool), (s.Long("part_n"), s.Word("tool")));
        s.Key(Esc);
        Assert.Equal((0, 0), (s.Word("tool"), s.Word("box_shown")));
        Assert.Equal(s.Long("win_w"), s.Long("view_r"));
    }

    [Fact]
    public void In_the_hand_a_part_is_turned_and_mirrored_about_where_it_is_held()
    {
        using var s = WithParts(("Flags/Flag", Part(100, 100, false, [.. Flag, new Item(Circle, 0, 100, 145, 5)])));
        s.Type("b"); s.Frames(20); PressRow(s, 0);
        s.Type(" ");                                            // a quarter against the clock
        s.Press(100, 100);
        Assert.Equal([new Item(Line, 0, 100, 100, 60, 100), new Item(Rect, 1, 80, 100, 60, 130), new Item(Circle, 0, 55, 100, 5)], s.Items);
        s.Type("   m");                                         // back up, and its other side
        s.Press(200, 100);
        Assert.Equal([new Item(Line, 0, 200, 100, 200, 140), new Item(Rect, 1, 200, 120, 170, 140), new Item(Circle, 0, 200, 145, 5)], s.Items[3..]);
        s.Type("m"); s.Enter("<30");                            // turned: a rectangle is four lines
        Assert.Equal(6, s.Long("part_n"));
        s.Press(150, 50);
        var line = s.Items[6];
        Assert.Equal((150.0, 50.0), (line.X1, line.Y1));
        Assert.InRange(line.X2, 130 - 0.02, 130 + 0.02); Assert.InRange(line.Y2, 50 + 34.62, 50 + 34.66);
        Assert.Equal(12, s.Long("count"));
        s.Enter("<x");
        Assert.Equal((6, 12), (s.Long("part_n"), s.Long("count")));
    }

    [Fact]
    public void Dragged_out_of_the_box_a_part_is_put_where_it_is_let_go()
    {
        using var s = WithParts(("Flags/Flag", Part(100, 100, false, Flag)));
        s.Type("b"); s.Frames(20);
        void DragTo(double x, double y)
        {
            var (px, py) = s.Pixel(x, y); var (fx, fy) = Row(s, 0); var (left, top) = s.Pixel(0, 0);
            left -= (int)Math.Floor(s.Double("v_ox")); top -= (int)Math.Floor(s.Double("v_oy"));
            s.M.Input.MouseMove(left + fx, top + fy); s.Frames(3); s.M.Input.MouseButton(0, true); s.Frames(3);
            for (var i = 1; i <= 8; i++) { s.M.Input.MouseMove(left + fx + (px - left - fx) * i / 8, top + fy + (py - top - fy) * i / 8); s.Frames(2); }
            s.M.Input.MouseButton(0, false); s.Frames(12);
        }
        DragTo(100, 60);
        Assert.Equal(FlagAt(100, 60), s.Items);
        Assert.Equal((0, PartTool), (s.Long("part_n"), s.Word("tool")));
        s.Press(200, 60);                                       // (it is not in the hand any longer)
        Assert.Equal(2, s.Long("count"));
        PressRow(s, 0);                                         // let go in the box itself: still in the hand
        Assert.Equal(2, s.Long("part_n"));
    }

    [Fact]
    public void A_sign_is_as_large_on_the_paper_whatever_the_scale_and_a_thing_as_large_as_it_is()
    {
        using var s = WithParts(("All/A Sign", Part(100, 100, true, new Item(Line, 0, 100, 100, 110, 100), new Item(Circle, 0, 105, 100, 4))),
                                ("All/B Thing", Part(100, 100, false, new Item(Line, 0, 100, 100, 500, 100))));
        s.Type("b"); s.Frames(20); PressRow(s, 0);
        Choose(s, 13); Choose(s, 13);                           // (to the grid, off and on: still in the hand)
        Assert.Equal(2, s.Long("part_n"));
        s.PressAt(210, 14); s.Frames(6);                        // 1:10, while it is in the hand
        var (px, py) = (210 + 20, 14 + 10 + 3 * 17);
        s.PressAt(px, py);
        Assert.Equal((10, 2), (s.Word("den"), s.Long("part_n")));
        s.Press(500, 500);
        Assert.Equal([new Item(Line, 0, 500, 500, 600, 500), new Item(Circle, 0, 550, 500, 40)], s.Items);
        PressRow(s, 1);
        Assert.Equal("", s.Said);
        s.Press(1000, 1000);
        Assert.Equal(new Item(Line, 0, 1000, 1000, 1400, 1000), s.Items[2]);
        s.Key(KeyN, Cmd); s.Frames(20);
    }

    [Fact]
    public void A_part_larger_than_the_sheet_says_so()
    {
        using var s = WithParts(("All/Long", Part(0, 0, false, new Item(Line, 0, 0, 0, 400, 0))));
        s.Type("b"); s.Frames(20); PressRow(s, 0);
        Assert.Equal((1, "It is larger than the sheet: choose a smaller scale above"), (s.Long("part_n"), s.Said));
    }

    [Fact]
    public void What_is_chosen_is_kept_as_a_part_with_its_letters_and_its_hatching()
    {
        using var s = new Session();
        s.Type("b");
        Assert.Equal((0, "There is no box: the folder /system/parts is not there"), (s.Word("tool"), s.Said));
        Choose(s, KeepPart);
        Assert.Equal((0, "First choose what the part is to be made of"), (s.Word("asking"), s.Said));
        Choose(s, 70 + 1);
        s.Type("r"); s.Press(40, 40); s.Press(80, 60);
        s.Type("v"); s.Press(60, 40); Choose(s, Hatch + 1);
        s.Type("t"); s.Press(110, 50); s.Type("Räls"); s.Key(Return); s.Key(Esc);
        Assert.Equal((110.0, 50.0), (Letters(s, 1).X, Letters(s, 1).Y));
        s.Type("l"); s.Press(200, 20); s.Press(250, 20); s.Key(Esc); s.Key(Esc);
        s.Drag(20, 20, 150, 90);
        Assert.Equal([0, 1], s.Chosen);
        var before = s.Items;
        Choose(s, KeepPart);
        s.Type("A/B:C"); s.Key(Return);                         // (a file's name has no / or :)
        Assert.Equal(HoldTool, s.Word("tool"));
        s.Press(40, 40); s.Frames(30);
        Assert.Equal((PartTool, "Own", "Kept in the box, among your own"), (s.Word("tool"), Kind(s), s.Said));
        Assert.Equal(["ABC"], Shown(s));
        Assert.Equal(before, s.Items);
        var file = Path.Combine(s.Dir, "system", "parts", "Own", "ABC.n68d");
        var kept = File.ReadAllBytes(file);
        Assert.Equal(2, BinaryPrimitives.ReadInt32BigEndian(kept.AsSpan(16)));
        var (hx, hy) = (BinaryPrimitives.ReadInt32BigEndian(kept.AsSpan(24)) / 100.0, BinaryPrimitives.ReadInt32BigEndian(kept.AsSpan(28)) / 100.0);
        Assert.Equal(new Item(Rect, 0, hx, hy, hx + 40, hy + 20), Items(kept.AsSpan(32, 32))[0]);
        Assert.InRange(hx, 100, 140); Assert.InRange(hy, 80, 110);                          // (in the middle of its sheet)

        PressRow(s, 0); s.Press(100, 100); s.Press(100, 140);
        Assert.Equal(7, s.Long("count"));
        Assert.Equal(new Item(Rect, 0, 100, 100, 140, 120), s.Items[3]);
        Assert.Equal(("Räls", 170.0, 110.0), (Letters(s, 4).Letters, Letters(s, 4).X, Letters(s, 4).Y));
        Assert.Equal(("Räls", 170.0, 150.0), (Letters(s, 6).Letters, Letters(s, 6).X, Letters(s, 6).Y));
        int[] parts = [More(s, 0).Part, More(s, 3).Part, More(s, 5).Part];
        Assert.Equal(3, parts.Distinct().Count());              // (each hatched by itself)
        Assert.Equal((1, 1, 1), (More(s, 0).Pattern, More(s, 3).Pattern, More(s, 5).Pattern));

        // the same name: asked for, and not without a yes; and a part is a drawing like any other
        s.Key(Esc); s.Key(Esc); s.Press(220, 20);
        Choose(s, KeepPart); s.Type("ABC"); s.Key(Return);
        s.Press(200, 20); s.Frames(20); s.Key(Esc); s.Frames(20);
        Assert.Equal(kept, File.ReadAllBytes(file));
        Assert.Equal(0, s.Word("tool"));
        Choose(s, KeepPart); s.Type("ABC"); s.Key(Return);
        s.Press(200, 20); s.Frames(20); s.Key(Return); s.Frames(30);
        Assert.Equal(1, BinaryPrimitives.ReadInt32BigEndian(File.ReadAllBytes(file).AsSpan(16)));
        Assert.Equal(["ABC"], Shown(s));
    }

    [Fact]
    public void A_parts_drawing_opened_and_saved_is_still_held_where_it_was()
    {
        var part = Part(100, 100, true, Flag);
        using var s = new Session(files: ("part.n68d", part));
        s.Open("part");
        Assert.Equal(Flag, s.Items);
        s.Type("l"); s.Press(10, 10); s.Press(20, 10); s.Key(Esc); s.Key(KeyZ, Cmd);
        s.Key(KeyS, Cmd); s.Frames(20);
        Assert.Equal(part, Drawing(File.ReadAllBytes(Path.Combine(s.Dir, "examples", "drawings", "part.n68d"))));
        s.Key(KeyN, Cmd); s.Frames(20);
        Assert.Equal((0, 0, 0), (s.Word("base_kind"), s.Long("base_x"), s.Long("base_y")));
    }

    [Fact]
    public void The_box_leaves_out_what_is_damaged_and_shows_a_folder_with_nothing_in_it()
    {
        var bad = Part(100, 100, false, Flag); bad[32] = 77;
        var far = Part(100, 100, false, Flag); far[24] = 0x7F;
        using var s = WithParts(("A/1 Good", Part(0, 0, false, Flag)), ("A/2 Bad", bad), ("A/3 Far", far), ("A/4 Short", bad[..20]), ("A/5 None", Part(0, 0, false)),
                                ("A/6 Good", Part(0, 0, false, Flag[0])));
        Directory.CreateDirectory(Path.Combine(s.Dir, "system", "parts", "B"));
        File.WriteAllText(Path.Combine(s.Dir, "system", "parts", "A", "notes.txt"), "not a part");
        s.Type("b"); s.Frames(20);
        Assert.Equal(["1 Good", "6 Good"], Shown(s));
        Assert.Equal((0.0, 40.0), Size(s, 1));
        PressRow(s, 1); s.Press(50, 50);
        Assert.Equal([new Item(Line, 0, 50, 50, 50, 90)], s.Items);
        s.Key(Right); s.Frames(20);
        Assert.Equal(("B", 0, 0), (Kind(s), s.Long("parts_n"), s.Long("part_n")));
        PressRow(s, 0); s.Press(50, 50);
        Assert.Equal(1, s.Long("count"));
        s.Key(Left); s.Frames(20);
        File.Delete(Path.Combine(s.Dir, "system", "parts", "A", "1 Good.n68d"));
        PressRow(s, 0);                                         // gone since the box was opened
        Assert.Equal((0, "That part is not there any longer, or it is damaged"), (s.Long("part_n"), s.Said));
    }

    [Fact]
    public void The_box_is_moved_down_by_the_wheel_the_bar_and_the_arrows_and_has_a_menu_of_kinds()
    {
        var many = Enumerable.Range(1, 40).Select(i => ($"Many/Part {i}", Part(0, 0, false, new Item(Line, 0, 0, 0, i, 0)))).ToArray();
        using var s = WithParts([.. many, ("Other/One", Part(0, 0, false, Flag))]);
        s.Type("b"); s.Frames(30);
        Assert.Equal(Enumerable.Range(1, 40).Select(i => $"Part {i}"), Shown(s));
        var seen = s.Long("clip_b") - 56; var most = 40 * 36 - seen;
        var (x, y) = Row(s, 1);
        void Wheel(int by) { s.PressAt(s.Long("view_r") + 60, 48); s.M.Input.Wheel(by); s.Frames(6); }
        s.PressAt(x, y);
        s.M.Input.Wheel(-2); s.Frames(6);
        Assert.InRange(s.Long("box_top"), 36, 72);
        var top = s.Long("box_top");
        PressRow(s, 4);
        Assert.Equal(4, s.Long("part_i"));
        s.M.Input.Wheel(9); s.Frames(6); s.M.Input.Wheel(9); s.Frames(6);
        Assert.Equal(0, s.Long("box_top"));
        for (var i = 0; i < 6; i++) s.Key(Down);                // the one in the hand is seen
        Assert.Equal(10, s.Long("part_i"));
        Assert.InRange(10 * 36 + 36 - s.Long("box_top"), 36, seen);
        s.PressAt(s.Long("win_w") - 4, s.Long("clip_b") - 2);   // the bar's end
        Assert.Equal(most, s.Long("box_top"));
        PressRow(s, 39);
        Assert.Equal(39, s.Long("part_i"));
        s.PressAt(s.Long("win_w") - 4, 58);
        Assert.Equal(0, s.Long("box_top"));
        s.PressAt(s.Long("view_r") + 70, 40); s.Frames(6);      // the kinds
        s.PressAt(s.Long("view_r") + 40, 40 + 10 + 17); s.Frames(20);
        Assert.Equal("Other", Kind(s));
        Assert.Equal((1, 0), (s.Long("parts_n"), s.Long("part_n")));
    }
}
