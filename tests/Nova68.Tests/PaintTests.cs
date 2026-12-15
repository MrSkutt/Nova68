using Nova68.Core;

namespace Nova68.Tests;

// Paint as Deluxe Paint has it: a brush taken from the picture and drawn with (turned over, round,
// larger), the spray, the picture magnified beside it, and the spare page
[Collection(nameof(CpuCollection))]
public class PaintTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new Nova68.Assembler.AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "paint.s"), options).Symbols;
    });

    [Fact]
    public void A_brush_is_taken_and_drawn_with_the_spray_sprays_the_magnified_view_draws_and_the_spare_page_swaps()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/paint.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            uint At(string n) => app + (uint)Symbols.Value[n];
            int pw = m.Bus.Read16(At("pw"));
            byte Pixel(int x, int y) => m.Bus.Read8(m.Bus.Read32(At("pic")) + (uint)(y * pw + x));
            const byte Red = 76 + 150, Blue = 76 + 4, White = 2;
            var pic = m.Bus.Read32(At("pic"));
            for (var y = 10; y < 14; y++)                       // a brush to be: 2 red and 4 blue, 4 high, a see-through corner
                for (var x = 10; x < 16; x++) m.Bus.Write8(pic + (uint)(y * pw + x), (byte)(x == 15 && y == 13 ? 0 : x < 12 ? Red : Blue));
            var (top, left) = NovaOSTests.FrontOrigin(m);
            int vx = m.Bus.Read16(At("view_x")), vy = m.Bus.Read16(At("view_y")), zs = m.Bus.Read16(At("zs"));
            (int X, int Y) W(int px, int py) => (left + vx + (px << zs) + (1 << zs) / 2, top + vy + (py << zs) + (1 << zs) / 2);
            void Type(string t) { m.Input.Text(t); Frames(6); }
            void Press((int X, int Y) a) { m.Input.MouseMove(a.X, a.Y); Frames(10); m.Input.MouseButton(0, true); Frames(2); }
            void Move((int X, int Y) a) { m.Input.MouseMove(a.X, a.Y); Frames(3); }
            void Up() { m.Input.MouseButton(0, false); Frames(6); }

            Type("b");                                          // B: the brush's box, from 10, 10 to 15, 13
            Press(W(10, 10)); Move(W(13, 12)); Move(W(15, 13)); Up();
            Assert.Equal((6, 4), (m.Bus.Read16(At("brush_w")), m.Bus.Read16(At("brush_h"))));
            Assert.Equal(0, m.Bus.Read16(At("tool")));          // (drawn with at once: the pencil)
            Press(W(100, 50)); Up();                            // drawn: its middle at the pointer (left 97, top 48)
            Assert.Equal((Red, Blue, White), (Pixel(97, 48), Pixel(101, 48), Pixel(102, 51)));   // (its see-through corner not drawn)
            Type("x");                                          // X: turned over, left to right
            Press(W(150, 50)); Up();
            Assert.Equal((Blue, Red), (Pixel(147, 48), Pixel(152, 48)));
            Type("x"); Type("z");                               // Z: a quarter round, clockwise: 4 wide, 6 high
            Assert.Equal((4, 6), (m.Bus.Read16(At("brush_w")), m.Bus.Read16(At("brush_h"))));
            Press(W(200, 50)); Up();                            // (red at its top now; left 198, top 47)
            Assert.Equal((Red, Blue), (Pixel(199, 47), Pixel(199, 52)));
            Type("H");                                          // Shift+H: twice as large; H: half again
            Assert.Equal((8, 12), (m.Bus.Read16(At("brush_w")), m.Bus.Read16(At("brush_h"))));
            Type("h");
            Assert.Equal((4, 6), (m.Bus.Read16(At("brush_w")), m.Bus.Read16(At("brush_h"))));
            Type(".");                                          // .: a pixel again
            Assert.Equal(0, m.Bus.Read16(At("brush_w")));

            Type("s");                                          // S: the spray, held: dots about the pointer
            m.Bus.Write16(At("colour"), Red);
            Press(W(250, 100)); Frames(20); Up();
            var dots = 0;
            for (var y = 92; y <= 108; y++) for (var x = 242; x <= 258; x++) if (Pixel(x, y) == Red) dots++;
            Assert.InRange(dots, 20, 289);
            Assert.Equal(White, Pixel(250 + 9, 100));           // (none further than its reach)

            Type("m");                                          // M: magnified beside it; a press there draws its pixel
            Assert.Equal(1, m.Bus.Read16(At("magnify")));
            uint mv = At("mag_view");
            int mzs = (short)m.Bus.Read16(mv), msx = (short)m.Bus.Read16(mv + 6), msy = (short)m.Bus.Read16(mv + 8);
            int mvx = (short)m.Bus.Read16(mv + 14), mvy = (short)m.Bus.Read16(mv + 16);
            Assert.Equal(zs + 2, mzs);                          // (four times as large)
            int px = msx + 3, py = msy + 2;
            m.Bus.Write16(At("colour"), Blue);
            Type("p");
            Press((left + mvx + ((px - msx) << mzs) + (1 << mzs) / 2, top + mvy + ((py - msy) << mzs) + (1 << mzs) / 2)); Up();
            Assert.Equal(Blue, Pixel(px, py));
            Type("m");
            Assert.Equal(0, m.Bus.Read16(At("magnify")));

            Type("j");                                          // J: the spare page, white; J again: this one back
            Assert.Equal(White, Pixel(97, 48));
            Assert.Equal(0, m.Bus.Read16(At("modified")));
            Type("j");
            Assert.Equal(Red, Pixel(97, 48));
            Assert.Equal(1, m.Bus.Read16(At("modified")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Polygons_curves_text_the_mirror_and_the_grid_draw_where_they_should()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/paint.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            uint At(string n) => app + (uint)Symbols.Value[n];
            int pw = m.Bus.Read16(At("pw"));
            byte Pixel(int x, int y) => m.Bus.Read8(m.Bus.Read32(At("pic")) + (uint)(y * pw + x));
            const byte Red = 76 + 150, Blue = 76 + 4, Black = 76, White = 2;
            var (top, left) = NovaOSTests.FrontOrigin(m);
            int vx = m.Bus.Read16(At("view_x")), vy = m.Bus.Read16(At("view_y")), zs = m.Bus.Read16(At("zs"));
            (int X, int Y) W(int px, int py) => (left + vx + (px << zs) + (1 << zs) / 2, top + vy + (py << zs) + (1 << zs) / 2);
            void Type(string t) { m.Input.Text(t); Frames(6); }
            void Click((int X, int Y) a) { m.Input.MouseMove(a.X, a.Y); Frames(8); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(30); }
            void Drag((int X, int Y) a, (int X, int Y) b) { m.Input.MouseMove(a.X, a.Y); Frames(8); m.Input.MouseButton(0, true); Frames(2); for (var i = 1; i <= 8; i++) { m.Input.MouseMove(a.X + (b.X - a.X) * i / 8, a.Y + (b.Y - a.Y) * i / 8); Frames(2); } m.Input.MouseButton(0, false); Frames(6); }
            void Colour(byte c) => m.Bus.Write16(At("colour"), c);

            Colour(Red);                                        // Shift+W: a filled polygon, closed on its first corner
            Type("W"); Click(W(20, 20)); Click(W(80, 20)); Click(W(50, 70)); Click(W(20, 20));
            Assert.Equal(0, m.Bus.Read16(At("poly_n")));
            Assert.Equal((Red, Red, White), (Pixel(50, 30), Pixel(50, 60), Pixel(20, 60)));
            Type("w"); Click(W(100, 20)); Click(W(140, 20)); Click(W(120, 50));   // W: its outline; Esc: not drawn
            Assert.Equal(3, m.Bus.Read16(At("poly_n")));
            m.Input.KeyDown(0x29); Frames(2); m.Input.KeyUp(0x29); Frames(6);
            Assert.Equal((0, White), (m.Bus.Read16(At("poly_n")), Pixel(120, 20)));

            Colour(Blue);                                       // V: a line dragged, bent to the pointer: its middle there
            Type("v"); Drag(W(160, 80), W(240, 80));
            m.Input.MouseMove(W(200, 40).X, W(200, 40).Y); Frames(10);
            Click(W(200, 40));
            Assert.Equal(0, m.Bus.Read16(At("curve_stage")));
            Assert.True(Enumerable.Range(38, 5).Any(y => Pixel(200, y) == Blue), "the curve through its middle");
            Assert.Equal(White, Pixel(200, 80));                // (not the line it was first)

            Colour(Black);                                      // T: text, typed where it was pressed; Return is done
            Type("t"); Click(W(20, 100));
            Type("Nova"); m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(6);
            Assert.Equal(0, m.Bus.Read16(At("text_on")));
            var inked = 0;
            for (var y = 100; y < 110; y++) for (var x = 20; x < 50; x++) if (Pixel(x, y) == Black) inked++;
            Assert.InRange(inked, 20, 200);

            Type("/"); Type("p");                               // /: mirrored too, left to right
            Click(W(10, 150));
            Assert.Equal((Black, Black), (Pixel(10, 150), Pixel(pw - 1 - 10, 150)));
            Type("/");
            Type("g");                                          // G: points on a grid of 8
            Click(W(43, 123));                                  // (to the grid's 40, 120)
            Assert.Equal(Black, Pixel(40, 120));
            Assert.Equal(White, Pixel(43, 123));
        }
        finally { Directory.Delete(dir, true); }
    }
}
