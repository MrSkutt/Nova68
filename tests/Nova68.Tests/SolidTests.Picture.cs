using System.Buffers.Binary;
using System.IO.Compression;

namespace Nova68.Tests;

/// <summary>Solid's lamps and camera (HD/system/apps/solid_light.i), kept with the objects, and the picture it makes of
/// them in full colour (solid_picture.i): lit, with shadows, a floor and something behind, saved as a PNG or copied.</summary>
public partial class SolidTests
{
    private const int KeyC = 0x06, KeyL = 0x0F, White = 0xFFFFFF, Yolk = 0xE0C000;
    private const int BackNone = 6, FloorNone = 0, FloorChecks = 2, FloorMirror = 3, ShineNone = 0, ShineMuch = 2;

    private sealed partial class Session
    {
        /// <summary>What is kept in the file of the lamps, the lens and the picture's looks: 22 bytes.</summary>
        public byte[] Scene => M.Bus.Ram.AsSpan((int)At("scene"), 22).ToArray();
        /// <summary>A press at a place of the lamps' panel, from its top left (200 × 116): its rows at 20, 40, 60, the light without
        /// lamps at 80, Stay with It at 99.</summary>
        public void Panel(int x, int y, params int[] held)
        {
            var (l, t) = Corner;
            Press(l + Long("pl_x") + x, t + Long("pl_y") + y, held);
        }
        /// <summary>One of the picture's lists in the band: Size at 60, Back 150, Floor 220, Shine 295; its item.</summary>
        public void Choose(int x, int item) { var (l, t) = Corner; Press(l + x, t + 15); Press(l + x + 20, t + 15 + 11 + 17 * item); Made(); }
        /// <summary>The picture finished, or not within half a minute.</summary>
        public void Made()
        {
            Frames(5);
            for (var i = 0; i < 1800 && Word("pr_going") != 0; i++) Frames(1);
            Assert.Equal((0, -1), (Word("pr_going"), -Math.Abs(Word("pic_on"))));
            Frames(5);
        }
        /// <summary>The whole screen but the view, the band above it and the line under it.</summary>
        public uint[] Round()
        {
            var ((x, y, w, _), all) = (View, Outside());
            for (var j = y - 30; j < y; j++) Array.Clear(all, j * M.Video.ScreenWidth + x, w);
            return all;
        }
        public (int W, int H) Size => (Long("pic_w"), Long("pic_h"));
        /// <summary>The mean of 5 × 5 of the picture's pixels round a place counted from its middle, and how much of it is there.</summary>
        public (int R, int G, int B, int A) Pixel(int dx, int dy)
        {
            var (w, h) = Size;
            var at = (uint)Long("pic_rgb");
            var sum = new int[4];
            for (var j = -2; j <= 2; j++)
                for (var i = -2; i <= 2; i++)
                {
                    var p = M.Bus.Read32(at + (uint)((h / 2 + dy + j) * w + w / 2 + dx + i) * 4);
                    for (var c = 0; c < 4; c++) sum[c] += (int)(p >> (24 - 8 * c) & 255);
                }
            return (sum[0] / 25, sum[1] / 25, sum[2] / 25, sum[3] / 25);
        }
    }

    private static int Light((int R, int G, int B) c) => c.R + c.G + c.B;
    private static int Light((int R, int G, int B, int A) c) => c.R + c.G + c.B;

    /// <summary>A white cube.</summary>
    private static byte[] Snow()
    {
        var b = Cube();
        for (var n = 0; n < 6; n++) { b[32 + n * 4 + 1] = 255; b[32 + n * 4 + 2] = 255; b[32 + n * 4 + 3] = 255; }
        return b;
    }

    private static uint Crc(ReadOnlySpan<byte> data)
    {
        var crc = 0xFFFF_FFFFu;
        foreach (var b in data) { crc ^= b; for (var i = 0; i < 8; i++) crc = (crc & 1) != 0 ? crc >> 1 ^ 0xEDB8_8320u : crc >> 1; }
        return ~crc;
    }

    /// <summary>A PNG as Solid writes one (no row filtered): its size, its bytes a pixel, a pixel.</summary>
    private static (int W, int H, int Bytes, Func<int, int, int> At) Read(byte[] png)
    {
        Assert.Equal([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10], png[..8]);
        int w = 0, h = 0, bytes = 0;
        var data = new MemoryStream();
        for (var at = 8; at < png.Length;)
        {
            var n = BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(at));
            var kind = System.Text.Encoding.ASCII.GetString(png, at + 4, 4);
            Assert.Equal(Crc(png.AsSpan(at + 4, n + 4)), BinaryPrimitives.ReadUInt32BigEndian(png.AsSpan(at + 8 + n)));
            if (kind == "IHDR") (w, h, bytes) = (BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(at + 8)), BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(at + 12)), png[at + 17] == 6 ? 4 : 3);
            if (kind == "IDAT") data.Write(png, at + 8, n);
            at += n + 12;
        }
        data.Position = 0;
        var raw = new MemoryStream();
        using (var z = new ZLibStream(data, CompressionMode.Decompress)) z.CopyTo(raw);
        var rows = raw.ToArray();
        Assert.Equal(h * (1 + w * bytes), rows.Length);
        for (var y = 0; y < h; y++) Assert.Equal(0, rows[y * (1 + w * bytes)]);
        return (w, h, bytes, (x, y) => { var o = y * (1 + w * bytes) + 1 + x * bytes; return (bytes == 4 ? rows[o + 3] : 255) << 24 | rows[o] << 16 | rows[o + 1] << 8 | rows[o + 2]; });
    }

    [Fact]
    public void Lamps_are_lit_moved_and_coloured_and_kept_with_the_objects()
    {
        using var s = new Session(files: ("snow.n68m", Snow()));
        s.Open("snow"); s.Side(1);
        var asItWas = s.Scene;
        var lit = Light(s.Around(0, 0));
        s.Key(KeyL, Cmd); s.Frames(10);
        Assert.NotEqual(0, s.Word("panel"));
        s.Panel(95, 20);                                        // the first lamp out: only what light there is without
        var dark = Light(s.Around(-20, -20));
        Assert.True(dark * 2 < lit, $"{dark} {lit}");
        Assert.Equal("* snow.n68m", s.Title);
        s.Panel(95, 40); s.Panel(186, 40);                      // the second lit, and its next colour
        Assert.Equal(0, s.Scene[8 + 4 + 3] & 0x80);
        Assert.NotEqual(asItWas[20..], s.Scene[20..]);
        s.Panel(192, 80);                                       // as light without them as it can be
        Assert.Equal(100, s.Scene[2]);
        Assert.True(Light(s.Around(-20, -20)) > lit, $"{s.Around(-20, -20)}");
        s.Panel(118 + 5, 80);
        Assert.Equal(0, s.Scene[2]);
        var before = s.Scene;
        s.Panel(20, 62);                                        // on the ball: the lamp in hand comes from the left
        Assert.NotEqual(before[12..15], s.Scene[12..15]);
        var mine = s.Scene;
        s.Key(KeyS, Cmd); s.Frames(30);
        Assert.Equal("snow.n68m", s.Title);
        var file = File.ReadAllBytes(Path.Combine(s.Dir, "examples", "models", "snow.n68m"));
        Assert.Equal(mine, file[10..32]);
        Parts(file);
        for (var n = 0; n < 6; n++) s.Key(KeyZ, Cmd);           // all of it undone: a step each
        Assert.Equal(asItWas, s.Scene);
        s.Key(KeyS, Cmd); s.Frames(30);
        File.WriteAllBytes(Path.Combine(s.Dir, "examples", "models", "again.n68m"), file);
        s.Open("again");
        Assert.Equal(mine, s.Scene);
        s.Open("ship");                                         // one that says nothing of lamps: as they are at first
        Assert.Equal(asItWas, s.Scene);
    }

    [Fact]
    public void A_lamp_is_the_viewers_or_stays_with_the_object()
    {
        using var s = new Session(files: ("snow.n68m", Snow()));
        s.Open("snow"); s.Side(1);
        s.Key(KeyL, Cmd); s.Frames(10);
        s.Panel(42, 62);                                        // from straight behind the viewer
        int From(int side) { s.Side(side); return Light(s.Around(-20, -20)); }
        var (front, behind) = (From(1), From(2));
        Assert.InRange(behind, front - 12, front + 12);
        s.Side(1); s.Panel(95, 99);                             // Stay with It: the back is in the dark now
        Assert.InRange(From(1), front - 12, front + 12);
        Assert.True(From(2) * 2 < front, $"{From(2)} {front}");
        s.Panel(95, 99);                                        // and the viewer's again: from where the viewer is
        Assert.True(From(2) * 2 < front);
        Assert.True(From(1) * 2 < front);
    }

    [Fact]
    public void A_wide_lens_makes_what_is_far_away_smaller_and_is_kept()
    {
        using var s = new Session(make: true);
        File.WriteAllBytes(Path.Combine(s.Dir, "examples", "models", "cube.n68m"), Cube());
        s.Open("cube");
        s.Set("four", 0); s.Side(1); s.Set("ms_pitch", 450);
        // from above the front: how much narrower the cyan side is at its far end than at the near one, in thousandths
        int Side()
        {
            s.Key(Up); s.Key(0x51); s.Frames(20);
            var (_, _, w, h) = s.View;
            var rows = Enumerable.Range(-h / 2 + 5, h - 10).Select(y => Enumerable.Range(-w / 4, w / 2).Count(x => s.Colour(x, y) == Cyan)).Where(n => n > 60).ToArray();
            return 1000 * rows[4] / rows.Max();
        }
        var usual = Side();
        s.Menu(2, 9, 3, 0);
        Assert.Equal(1, s.Scene[1]);
        var wide = Side();
        s.Menu(2, 9, 3, 2);
        Assert.Equal(2, s.Scene[1]);
        var far = Side();
        Assert.True(wide + 60 < usual && usual + 60 < far && far <= 1000, $"{wide} {usual} {far}");
        s.Menu(2, 9, 3, 1);
        Assert.Equal(0, s.Scene[1]);
        Assert.InRange(Side(), usual - 1, usual + 1);
    }

    [Fact]
    public void A_picture_has_the_colours_the_light_and_what_is_chosen_round_it()
    {
        using var s = new Session(files: ("cube.n68m", Cube()));
        s.Open("cube"); s.Side(1);
        s.Set("ms_pitch", 200);                                 // (a little from above: the cyan side too)
        s.Key(Return, Cmd); s.Made();
        var view = (s.Long("ms_vw"), s.Long("ms_vh"));
        Assert.Equal(view, s.Size);
        var red = s.Pixel(0, 12);
        Assert.True(red.R > 120 && red.G < red.R / 4 && red.B < red.R / 4, $"{red}");
        var floor = Enumerable.Range(-100, 200).Select(x => Light(s.Pixel(x, 74))).ToArray();
        Assert.True(floor.Max() > floor.Min() * 2, $"checks: {floor.Min()} {floor.Max()}");
        // Behind it: nothing, and no floor. What is not there is not there, and the cube is as it was
        s.Choose(220, FloorNone); s.Choose(150, BackNone);
        Assert.Equal((BackNone, FloorNone), (s.Scene[4], s.Scene[5]));
        var outside = s.Round();
        Assert.Equal(0, s.Pixel(-200, 0).A);
        Assert.Equal(0, s.Pixel(0, 80).A);
        Assert.Equal(255, s.Pixel(0, 12).A);
        Assert.InRange(Light(s.Pixel(0, 12)), Light(red) - 6, Light(red) + 6);
        // A shine is a light on top; a floor that mirrors shows the red side under it
        s.Choose(295, ShineMuch); 
        Assert.Equal(ShineMuch, s.Scene[6]);
        s.Choose(220, FloorMirror); s.Choose(150, 0);
        var mirrored = s.Pixel(0, 62);
        Assert.True(mirrored.R > mirrored.B + 20, $"{mirrored}");
        Assert.Equal(outside, s.Round());                     // nothing of it was drawn outside
        s.Key(Esc); s.Frames(20);
        Assert.Equal((0, 0, 0, 0), (s.Word("pic_on"), s.Long("pic_mem"), s.Long("pr_mem"), s.Long("pv_mem")));
        Assert.Equal(Red, s.Colour(0, 12));                     // the views again
    }

    [Fact]
    public void Its_lamps_have_colours_and_throw_shadows()
    {
        using var s = new Session(files: ("snow.n68m", Snow()));
        s.Open("snow"); s.Side(1); s.Set("ms_pitch", 300);
        s.Key(KeyL, Cmd); s.Frames(10);
        s.Panel(24, 45);                                        // from the left, rather high up
        s.Panel(118 + 5, 80);                                   // and no other light
        for (var n = 0; n < 5; n++) s.Panel(186, 20);           // blue
        Assert.Equal(5, s.Scene[21] & 15);
        s.Key(Return, Cmd); s.Made();
        s.Choose(295, ShineNone);
        var top = s.Pixel(0, -30);
        Assert.True(top.B * 2 > top.R * 3 && top.B * 2 > top.G * 3, $"{top}");
        // On the floor: as light as anywhere to the left, dark to the right where the cube is in the way
        int Most(int from) => Enumerable.Range(0, 40).Max(x => Light(s.Pixel(from + x, 46)));
        Assert.True(Most(-190) > 3 * Math.Max(1, Most(68)), $"{Most(-190)} {Most(68)}");
    }

    [Fact]
    public void F_shows_it_on_the_whole_screen_and_leaves_it_as_it_was()
    {
        using var s = new Session(files: ("cube.n68m", Cube()));
        s.Open("cube"); s.Side(1);
        s.Key(Return, Cmd); s.Made();
        s.Choose(60, 1);                                        // 320 × 180: twice as large there
        uint Mode() => s.M.Video.Read(Nova68.Core.Video.Mode, 2) & 0xFF;
        uint[] Made() => [.. Enumerable.Range(0, 320 * 180).Select(i => s.M.Bus.Read32((uint)(s.Long("pic_rgb") + i * 4)))];
        var (made, window) = (Made(), s.M.Screen.AsSpan(640 * 20).ToArray());
        s.M.Input.Text("f");
        for (var i = 0; i < 300 && Mode() != 7; i++) s.Frames(1);
        Assert.Equal(7u, Mode()); s.Frames(2);
        for (var y = 1; y < 179; y++)
            for (var x = 1; x < 319; x++)
                for (var c = 0; c < 24; c += 8)
                {
                    // four pixels of the screen are, together, the one they are made from and a little of those round it
                    uint At(int i, int j) => made[(y + j) * 320 + x + i] >> (c + 8) & 255;
                    var (least, most) = (255u, 0u);
                    for (var j = -1; j <= 1; j++) for (var i = -1; i <= 1; i++) (least, most) = (Math.Min(least, At(i, j)), Math.Max(most, At(i, j)));
                    for (var j = 0; j < 2; j++)
                        for (var i = 0; i < 2; i++)
                            Assert.InRange(s.M.Screen[(y * 2 + j) * 640 + x * 2 + i] >> c & 255, least < 2 ? 0 : least - 2, most);
                }
        s.Key(Esc); s.Frames(20);
        Assert.Equal(1u, Mode());
        Assert.Equal(made, Made());
        Assert.Equal(window, s.M.Screen.AsSpan(640 * 20).ToArray());
    }

    [Fact]
    public void It_is_saved_as_a_PNG_and_copied_for_the_other_programs()
    {
        using var s = new Session(files: ("cube.n68m", Cube()));
        s.Open("cube"); s.Side(1);
        s.Key(Return, Cmd); s.Made();
        s.Choose(60, 1);                                        // 320 × 180
        Assert.Equal((320, 180), s.Size);
        s.Key(KeyS, Cmd); s.Frames(15); s.Key(Return); s.Frames(60);
        var full = Read(File.ReadAllBytes(Path.Combine(s.Dir, "examples", "models", "cube.png")));
        Assert.Equal((320, 180, 3), (full.W, full.H, full.Bytes));
        for (var y = 0; y < 180; y += 7)
            for (var x = 0; x < 320; x += 5)
                Assert.Equal(M(x, y) >> 8, (uint)full.At(x, y) & 0xFFFFFF);
        uint M(int x, int y) => s.M.Bus.Read32((uint)(s.Long("pic_rgb") + (y * 320 + x) * 4));
        s.Choose(220, FloorNone); s.Choose(150, BackNone);
        s.Key(KeyS, Cmd); s.Frames(15); s.Type("clear"); s.Key(Return); s.Frames(60);
        var clear = Read(File.ReadAllBytes(Path.Combine(s.Dir, "examples", "models", "clear.png")));
        Assert.Equal((320, 180, 4), (clear.W, clear.H, clear.Bytes));
        Assert.Equal((0, 255), (clear.At(4, 4) >> 24 & 255, clear.At(160, 90) >> 24 & 255));
        Assert.True((clear.At(160, 90) >> 16 & 255) > 120);
        // Copied: NovaOS's colours, what is not there see-through
        s.M.Host.Clipboard = "old words"u8.ToArray();
        s.Key(KeyC, Cmd); s.Frames(30);
        Assert.StartsWith("Copied", s.Said);
        Assert.Empty(s.M.Host.Clipboard);                               // (what is pasted now is the picture, not words copied before)
        var scrap = File.ReadAllBytes(Path.Combine(s.Dir, "system", "scrap.n68i"));
        int W(int at) => BinaryPrimitives.ReadUInt16BigEndian(scrap.AsSpan(at));
        Assert.Equal(("N68I", 1, 320, 180, 0, 32 + 320 * 180), (System.Text.Encoding.ASCII.GetString(scrap, 0, 4), W(6), W(8), W(10), W(18), scrap.Length));
        Assert.Equal(0, scrap[32 + 4 * 320 + 4]);
        Assert.All(Enumerable.Range(0, 64), i => { var c = scrap[32 + (86 + i / 8) * 320 + 156 + i % 8] - 76; Assert.True(c / 30 >= 2 && c / 5 % 6 <= 1 && c % 5 <= 1, $"{c}"); });
    }
}
