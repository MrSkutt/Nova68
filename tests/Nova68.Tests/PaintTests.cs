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
            const byte Red = 76 + 150, Blue = 76 + 4, White = 255;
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

    // Cmd+F: the picture alone on the whole screen, as its PNG has it until it is changed; then as it is painted
    [Fact]
    public void A_PNG_opened_is_seen_on_the_whole_screen_in_all_its_colours_until_it_is_painted_on()
    {
        const int W = 640, H = 360, F = 0x09, Esc = 0x29;
        var photo = new uint[W * H];
        for (var y = 0; y < H; y++)
            for (var x = 0; x < W; x++) photo[y * W + x] = 0xFF000000 | (uint)(x * 255 / W) << 16 | (uint)(y * 255 / H) << 8 | (uint)((x * 5 + y) & 255);
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        File.WriteAllBytes(Path.Combine(dir, "photo.png"), BasicTests.MakePng(W, H, photo));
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
            void Key(int code, int held = 0) { if (held != 0) m.Input.KeyDown(held); m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); if (held != 0) m.Input.KeyUp(held); Frames(5); }
            uint Mode() => m.Video.Read(Video.Mode, 2) & 0xFF;
            void Whole()
            {
                Key(F, 0xE3);
                for (var i = 0; i < 600 && Mode() != 7; i++) Frames(1);
                Assert.Equal(7u, Mode()); Frames(3);
            }
            void Back() { Key(Esc); Frames(20); Assert.Equal(1u, Mode()); }
            uint Seen(int x, int y) => m.Screen[y * 640 + x] & 0xFFFFFF;
            // A picture without a file: what is there, white, its pixels square
            int pw = m.Bus.Read16(At("pw")), ph = m.Bus.Read16(At("ph"));
            Whole();
            Assert.Equal(0xFFFFFFu, Seen(320, 180));
            Back();
            Key(0x12, 0xE3); Frames(10);
            foreach (var c in "photo") { m.Input.Text(c.ToString()); Frames(3); }
            Key(0x28); Frames(120);
            Assert.Equal((W, H), (m.Bus.Read16(At("pw")), m.Bus.Read16(At("ph"))));
            Whole();
            for (var y = 0; y < H; y++) for (var x = 0; x < W; x++) Assert.Equal(photo[y * W + x] & 0xFFFFFF, Seen(x, y));
            Back();
            Assert.Equal(0, m.Bus.Read16(At("modified")));
            // Painted on: what is painted, in NovaOS's colours
            var pic = m.Bus.Read32(At("pic"));
            for (var x = 0; x < W; x++) m.Bus.Write8(pic + (uint)(100 * W + x), 76 + 150);
            m.Bus.Write16(At("modified"), 1);
            Whole();
            for (var y = 0; y < H; y++)
                for (var x = 0; x < W; x++) Assert.Equal(m.Bus.Read32(At("pal") + 4u * m.Bus.Read8(pic + (uint)(y * W + x))) & 0xFFFFFF, Seen(x, y));
            Assert.Equal(0xFF0000u, Seen(300, 100));
            Back();
        }
        finally { Directory.Delete(dir, true); }
    }

    // Cmd+C puts the brush, or the picture, on the scrap (/system/scrap.n68i) for Folio, with its colours; Cmd+V takes
    // the scrap's as the brush: in NovaOS's colours, or in the picture's own
    [Fact]
    public void A_brush_is_copied_as_the_scraps_picture_and_the_scraps_is_pasted_as_the_brush_also_in_a_pictures_own_colours()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        var scrap = Path.Combine(dir, "system", "scrap.n68i");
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
            int pw = m.Bus.Read16(At("pw")), ph = m.Bus.Read16(At("ph"));
            byte Pixel(int x, int y) => m.Bus.Read8(m.Bus.Read32(At("pic")) + (uint)(y * pw + x));
            const byte Red = 76 + 150, Blue = 76 + 4, White = 255;
            void Key(int code) { m.Input.KeyDown(0xE3); m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); m.Input.KeyUp(0xE3); Frames(30); }
            const int C = 0x06, V = 0x19;

            Key(V);                                             // nothing copied: no brush
            Assert.Equal(0, m.Bus.Read16(At("brush_w")));
            var pic = m.Bus.Read32(At("pic"));
            for (var y = 10; y < 14; y++)
                for (var x = 10; x < 16; x++) m.Bus.Write8(pic + (uint)(y * pw + x), (byte)(x == 15 && y == 13 ? 0 : x < 12 ? Red : Blue));
            m.Host.Clipboard = "old words"u8.ToArray();
            Key(C);                                             // no brush taken: all of the picture
            Assert.Empty(m.Host.Clipboard);                     // (what is pasted now is the picture, not words copied before)
            var b = File.ReadAllBytes(scrap);
            int Be16(int o) => (b[o] << 8) | b[o + 1];
            Assert.Equal(("N68I", 1, pw, ph, 256, 1056), (System.Text.Encoding.ASCII.GetString(b, 0, 4), Be16(6), Be16(8), Be16(10), Be16(18), Be16(22)));
            Assert.Equal((1056 + pw * ph, Red, White), (b.Length, b[1056 + 10 * pw + 10], b[1056]));

            var (top, left) = NovaOSTests.FrontOrigin(m);
            int vx = m.Bus.Read16(At("view_x")), vy = m.Bus.Read16(At("view_y")), zs = m.Bus.Read16(At("zs"));
            (int X, int Y) W(int px, int py) => (left + vx + (px << zs) + (1 << zs) / 2, top + vy + (py << zs) + (1 << zs) / 2);
            void Click((int X, int Y) a) { m.Input.MouseMove(a.X, a.Y); Frames(10); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            m.Input.Text("b"); Frames(6);
            m.Input.MouseMove(W(10, 10).X, W(10, 10).Y); Frames(10); m.Input.MouseButton(0, true); Frames(3);
            m.Input.MouseMove(W(13, 12).X, W(13, 12).Y); Frames(3); m.Input.MouseMove(W(15, 13).X, W(15, 13).Y); Frames(3); m.Input.MouseButton(0, false); Frames(6);
            Key(C);
            b = File.ReadAllBytes(scrap);
            Assert.Equal((6, 4, 1056 + 24), (Be16(8), Be16(10), b.Length));
            Assert.Equal((Red, Blue, 0), (b[1056], b[1056 + 5], b[1056 + 23]));

            m.Input.Text("."); Frames(6);                       // a pixel again; then the scrap's as the brush, and drawn
            Assert.Equal(0, m.Bus.Read16(At("brush_w")));
            Key(V);
            Assert.Equal((6, 4, 0), (m.Bus.Read16(At("brush_w")), m.Bus.Read16(At("brush_h")), m.Bus.Read16(At("tool"))));
            Click(W(100, 50));
            Assert.Equal((Red, Blue, White), (Pixel(97, 48), Pixel(101, 48), Pixel(102, 51)));   // (its see-through corner not drawn)

            // the picture to its own colours, then a scrap as Calc's (no palette: NovaOS's colours): each the nearest of them
            m.Bus.Write16(At("own_pal"), 1); m.Bus.Write16(At("pal_n"), 3);
            m.Bus.Write32(At("pal") + 4, 0x101010); m.Bus.Write32(At("pal") + 8, 0xF02010); m.Bus.Write32(At("pal") + 12, 0xFFFFFF);
            var plain = new byte[32 + 3];
            "N68I"u8.CopyTo(plain); plain[5] = 1; plain[7] = 1; plain[9] = 3; plain[11] = 1; plain[13] = 1; plain[23] = 32; plain[27] = 3; plain[31] = 3;
            plain[32] = Red; plain[33] = 0; plain[34] = 76;     // red, see-through, black
            File.WriteAllBytes(scrap, plain);
            Key(V);
            var brush = m.Bus.Read32(At("brush"));
            Assert.Equal((3, 1), (m.Bus.Read16(At("brush_w")), m.Bus.Read16(At("brush_h"))));
            Assert.Equal((2, 0, 1), (m.Bus.Read8(brush), m.Bus.Read8(brush + 1), m.Bus.Read8(brush + 2)));
            Key(C);                                             // copied: its own colours with it
            b = File.ReadAllBytes(scrap);
            Assert.Equal((4, 0xF0, 0x20, 0x10), (Be16(18), (int)b[41], (int)b[42], (int)b[43]));
            Assert.Equal((2, 0, 1), (b[^3], b[^2], b[^1]));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_brush_drawn_on_the_grid_has_its_corner_on_it_and_the_grid_has_the_step_chosen()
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
            const byte Red = 76 + 150, Blue = 76 + 4, White = 255;
            var pic = m.Bus.Read32(At("pic"));
            for (var y = 10; y < 14; y++)                       // a brush to be, 6 × 4: 2 red, 4 blue
                for (var x = 10; x < 16; x++) m.Bus.Write8(pic + (uint)(y * pw + x), x < 12 ? Red : Blue);
            var (top, left) = NovaOSTests.FrontOrigin(m);
            int vx = m.Bus.Read16(At("view_x")), vy = m.Bus.Read16(At("view_y")), zs = m.Bus.Read16(At("zs"));
            (int X, int Y) W(int px, int py) => (left + vx + (px << zs) + (1 << zs) / 2, top + vy + (py << zs) + (1 << zs) / 2);
            void Type(string t) { m.Input.Text(t); Frames(6); }
            void Press((int X, int Y) a) { m.Input.MouseMove(a.X, a.Y); Frames(10); m.Input.MouseButton(0, true); Frames(2); }
            void Move((int X, int Y) a) { m.Input.MouseMove(a.X, a.Y); Frames(3); }
            void Up() { m.Input.MouseButton(0, false); Frames(6); }

            Type("b");                                          // the brush taken
            Press(W(10, 10)); Move(W(15, 13)); Up();
            Assert.Equal((6, 4), (m.Bus.Read16(At("brush_w")), m.Bus.Read16(At("brush_h"))));

            Assert.Equal(8, m.Bus.Read16(At("grid_step")));    // (8 to start with)
            m.Bus.Write16(At("grid_step"), 16);                 // the step chosen (Grid → Every 16 Pixels)
            Type("g");                                          // G: the grid on, with it
            Assert.Equal(16, m.Bus.Read16(At("grid")));
            Press(W(101, 37)); Up();                            // its corner at the nearest point: 96, 32
            Assert.Equal((Red, Red, Blue, Blue), (Pixel(96, 32), Pixel(97, 32), Pixel(98, 32), Pixel(101, 35)));
            Assert.Equal((White, White), (Pixel(95, 32), Pixel(96, 31)));

            // The step ticked in its submenu; the status line says it
            var steps = At("mi_steps");
            for (var i = 0; i < 6; i++)
                Assert.Equal(i == 3, (m.Bus.Read16(steps + (uint)(i * 6)) & 0x4000) != 0);
            var status = System.Text.Encoding.UTF8.GetString(Enumerable.Range(0, 120).Select(i => m.Bus.Read8(At("line_buf") + (uint)i)).TakeWhile(b => b != 0).ToArray());
            Assert.Contains("grid of 16", status);

            Type(".");                                          // a pixel again: the nearest point itself
            m.Bus.Write16(At("colour"), Blue);
            Press(W(53, 70)); Up();
            Assert.Equal(Blue, Pixel(48, 64));
            Type("g");
            Assert.Equal(0, m.Bus.Read16(At("grid")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Open_shows_the_Atari_STs_and_the_Amigas_pictures_too_Save_As_its_own_kinds()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        foreach (var f in new[] { "TITLE.PI1", "sky.neo", "king.lbm", "ship.n68i", "map.png", "notes.txt" }) File.WriteAllBytes(Path.Combine(dir, f), [0]);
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
            List<string> Shown()
            {
                var names = new List<string>();
                for (var i = 0; i < m.Bus.Read16(At("fs_n")); i++)
                {
                    var at = At("fs_ent") + (uint)(i * 64 + 8);
                    var name = new System.Text.StringBuilder();
                    for (byte b; (b = m.Bus.Read8(at)) != 0; at++) name.Append((char)b);
                    names.Add(name.ToString());
                }
                return names;
            }
            void Keys(params int[] keys)
            {
                foreach (var k in keys) { m.Input.KeyDown(k); Frames(2); }
                foreach (var k in keys.Reverse()) m.Input.KeyUp(k);
                Frames(20);
            }
            Keys(0xE3, 0x12);                                   // Cmd+O
            Assert.Equal(1, m.Bus.Read16(At("fs_on")));
            var shown = Shown();
            foreach (var f in new[] { "TITLE.PI1", "sky.neo", "king.lbm", "ship.n68i", "map.png" }) Assert.Contains(f, shown);
            Assert.DoesNotContain("notes.txt", shown);
            m.Input.KeyDown(0x29); Frames(2); m.Input.KeyUp(0x29); Frames(10);    // Esc
            Keys(0xE3, 0xE1, 0x16);                             // Shift+Cmd+S: Save As, its own kinds
            shown = Shown();
            Assert.Contains("ship.n68i", shown);
            Assert.DoesNotContain("TITLE.PI1", shown);
        }
        finally { Directory.Delete(dir, true); }
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Nova = new(() =>
    {
        var options = new Nova68.Assembler.AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "novaos.s"), options).Symbols;
    });

    [Fact]
    public void A_sprite_sheet_opens_as_frames_drawn_one_at_a_time_played_added_cut_and_saved()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        // A sheet of 2 × 2 cells of 16 × 16, three of them frames (as its name says): red, green, blue
        uint[] colours = [0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFFFF];
        var sheet = new uint[32 * 32];
        for (var y = 0; y < 32; y++) for (var x = 0; x < 32; x++) sheet[y * 32 + x] = colours[y / 16 * 2 + x / 16];
        File.WriteAllBytes(Path.Combine(dir, "hero_W16_H16_B3.png"), Nova68.Editor.Graphics.PngWriter.Encode(32, 32, sheet));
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
            int Word(string n) => m.Bus.Read16(At(n));
            byte Pixel(int x, int y) => m.Bus.Read8(m.Bus.Read32(At("pic")) + (uint)(y * Word("pw") + x));
            void Type(string t) { m.Input.Text(t); Frames(6); }
            void Keys(params int[] keys)
            {
                foreach (var k in keys) { m.Input.KeyDown(k); Frames(2); }
                foreach (var k in keys.Reverse()) m.Input.KeyUp(k);
                Frames(20);
            }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            // Picture → Frames → an item (its place, the lines above it)
            void FramesMenu(int item, int lines)
            {
                int x = m.Bus.Read16(0x100000 + (uint)Nova.Value["menu_x"] + (uint)Nova.Value["APP_SLOT"] * 2);
                int bar = (int)Nova.Value["MENU_H"];
                Click(x + 4, 8);
                m.Input.MouseMove(x + 30, bar + 3 + 15 * 17 + 2 * 7 + 8); Frames(20);
                int left = m.Bus.Read16(0x100000 + (uint)Nova.Value["sub_left"]), top = m.Bus.Read16(0x100000 + (uint)Nova.Value["sub_top"]);
                Click(left + 30, top + 3 + item * 17 + lines * 7 + 8);
            }
            const byte Red = 76 + 150, Green = 76 + 25, Blue = 76 + 4, White = 255;

            Keys(0xE3, 0x12);                                   // Cmd+O, "hero", Return
            Type("hero");
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(60);
            Assert.Equal((16, 16, 3, 0), (Word("pw"), Word("ph"), Word("frames"), Word("frame")));
            Assert.Equal(Red, Pixel(3, 3));
            Type("2");                                          // 2: the next …
            Assert.Equal((1, Green), (Word("frame"), Pixel(3, 3)));
            Type("2");
            Assert.Equal(Blue, Pixel(3, 3));
            Type("2");                                          // … round to the first; 1: the one before
            Assert.Equal((0, Red), (Word("frame"), Pixel(15, 15)));
            Type("1");
            Assert.Equal((2, Blue), (Word("frame"), Pixel(3, 3)));

            // Drawn on, one frame; undone from another: back on its own
            var (top, left) = NovaOSTests.FrontOrigin(m);
            int vx = Word("view_x"), vy = Word("view_y"), zs = Word("zs");
            m.Bus.Write16(At("colour"), White);
            Type("p");
            Click(left + vx + (5 << zs) + (1 << zs) / 2, top + vy + (5 << zs) + (1 << zs) / 2);
            Assert.Equal(White, Pixel(5, 5));
            Type("1");
            Assert.Equal((1, Green), (Word("frame"), Pixel(5, 5)));
            Keys(0xE3, 0x1D);                                   // Cmd+Z: frame 3 shown, its pixel blue again
            Assert.Equal((2, Blue), (Word("frame"), Pixel(5, 5)));

            Type("4");                                          // 4: played
            Assert.Equal(1, Word("playing"));
            var seen = new HashSet<int>();
            for (var i = 0; i < 40; i++) { Frames(1); seen.Add(Word("frame")); }
            Assert.Equal(3, seen.Count);
            Type("4");
            Assert.Equal(0, Word("playing"));

            // Frames: a copy after this one, one taken away, an empty one
            while (Word("frame") != 2) Type("2");
            FramesMenu(4, 1);                                   // Copy Frame
            Assert.Equal((4, 3, Blue), (Word("frames"), Word("frame"), Pixel(3, 3)));
            FramesMenu(5, 1);                                   // Delete Frame
            Assert.Equal((3, 2), (Word("frames"), Word("frame")));
            FramesMenu(3, 1);                                   // New Frame: see-through
            Assert.Equal((4, 3, 0), (Word("frames"), Word("frame"), Pixel(3, 3)));
            FramesMenu(13, 2);                                  // One Picture: 16 × 64
            Assert.Equal((1, 64), (Word("frames"), Word("ph")));
            Assert.Equal((Red, Green, Blue), (Pixel(3, 3), Pixel(3, 19), Pixel(3, 35)));
            FramesMenu(6, 2);                                   // Frames as Tall as Wide: 4 again
            Assert.Equal((4, 16, 0), (Word("frames"), Word("ph"), Word("frame")));

            Type("2"); Type("j");                               // J: the spare page, a frame's size; J: back on frame 2
            Assert.Equal((16, 16, 1), (Word("pw"), Word("ph"), Word("frames")));
            Type("j");
            Assert.Equal((4, 1, Green), (Word("frames"), Word("frame"), Pixel(3, 3)));

            Keys(0xE3, 0x16);                                   // Cmd+S: the PNG, its frames under each other
            Frames(30);
            var png = Nova68.Basic.Png.Decode(File.ReadAllBytes(Path.Combine(dir, "hero_W16_H16_B3.png")));
            Assert.Equal((16, 64), (png.Width, png.Height));
            Assert.Equal([0xFFFF0000, 0xFF00FF00, 0xFF0000FF], new[] { 3, 19, 35 }.Select(y => png.Pixels[y * 16 + 3]));
            Assert.Equal(0u, png.Pixels[51 * 16 + 3] >> 24);                // (the new one see-through)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_sprite_sheet_is_saved_in_the_layout_it_was_cut_from()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        // 3 × 2 cells of 16 × 16, five of them frames: red, green, blue | white, red
        uint[] colours = [0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFFFF, 0xFFFF0000, 0xFF000000];
        var sheet = new uint[48 * 32];
        for (var y = 0; y < 32; y++) for (var x = 0; x < 48; x++) sheet[y * 48 + x] = colours[y / 16 * 3 + x / 16];
        File.WriteAllBytes(Path.Combine(dir, "walk_W16_H16_B5.png"), Nova68.Editor.Graphics.PngWriter.Encode(48, 32, sheet));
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
            int Word(string n) => m.Bus.Read16(At(n));
            void Type(string t) { m.Input.Text(t); Frames(6); }
            void Keys(params int[] keys)
            {
                foreach (var k in keys) { m.Input.KeyDown(k); Frames(2); }
                foreach (var k in keys.Reverse()) m.Input.KeyUp(k);
                Frames(20);
            }
            Keys(0xE3, 0x12);                                   // Cmd+O, "walk", Return
            Type("walk");
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(60);
            Assert.Equal((16, 16, 5, 3), (Word("pw"), Word("ph"), Word("frames"), Word("sheet_cols")));
            Type("2");                                          // the second frame: a white pixel in it
            m.Bus.Write8(m.Bus.Read32(At("pic")) + 5 * 16 + 5, 255);
            m.Bus.Write16(At("modified"), 1);

            Keys(0xE3, 0x16);                                   // Cmd+S: as it was, 3 across
            Frames(30);
            var png = Nova68.Basic.Png.Decode(File.ReadAllBytes(Path.Combine(dir, "walk_W16_H16_B5.png")));
            Assert.Equal((48, 32), (png.Width, png.Height));
            uint P(int x, int y) => png.Pixels[y * 48 + x];
            Assert.Equal([0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFFFF, 0xFFFF0000], new[] { (3, 3), (19, 3), (35, 3), (3, 19), (19, 19) }.Select(p => P(p.Item1, p.Item2)));
            Assert.Equal(0xFFFFFFFFu, P(16 + 5, 5));                         // (drawn in the second)
            Assert.Equal(0u, P(35, 19) >> 24);                               // (the sixth cell: none, see-through)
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
            const byte Red = 76 + 150, Blue = 76 + 4, Black = 76, White = 255;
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

    [Fact]
    public void A_picture_of_its_own_colours_opens_with_them_changes_them_cycles_them_and_saves_them()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "paint.app"), Path.Combine(dir, "system", "apps", "paint.app"));
        // a DEGAS Elite picture: 16 colours (5 used, bars), colours 1 to 4 cycled
        var screen = new byte[32000];
        for (var y = 0; y < 200; y++)
            for (var x = 0; x < 320; x++)
            {
                var c = x / 64;
                for (var p = 0; p < 4; p++)
                    if ((c >> p & 1) != 0) screen[y * 160 + x / 16 * 8 + p * 2 + (x & 15) / 8] |= (byte)(0x80 >> (x & 7));
            }
        var palette = new byte[32];
        int[] words = [0x000, 0x700, 0x070, 0x007, 0x777];
        for (var i = 0; i < words.Length; i++) { palette[i * 2] = (byte)(words[i] >> 8); palette[i * 2 + 1] = (byte)words[i]; }
        byte[] anim = [0, 1, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 2, 0, 1, 0, 1, 0, 1, 0, 120, 0, 0, 0, 0, 0, 0];
        File.WriteAllBytes(Path.Combine(dir, "bars.pi1"), [0, 0, .. palette, .. screen, .. anim]);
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
            void Type(string t) { m.Input.Text(t); Frames(6); }
            uint Pal(int i) => m.Bus.Read32(At("pal") + (uint)(i * 4)) & 0xFFFFFF;
            m.Input.MouseMove(250, 53); Frames(20);             // bars.pi1 dropped on Paint
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
            m.Input.MouseMove(226, 93); Frames(20);
            m.Input.MouseButton(0, true); Frames(3);
            for (var i = 1; i <= 10; i++) { m.Input.MouseMove(226 + i * 32, 93 + i * 9); Frames(2); }
            Frames(10);
            m.Input.MouseButton(0, false); Frames(60);
            m.Input.MouseMove(560, 81); Frames(10);             // (Paint in front)
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);

            Assert.Equal((1, 16), (m.Bus.Read16(At("own_pal")), m.Bus.Read16(At("pal_n"))));   // its own: 16 colours
            Assert.Equal((0x000000u, 0xFF0000u, 0xFFFFFFu), (Pal(1), Pal(2), Pal(5)));          // (colour + 1: 0 see-through)
            var pic = m.Bus.Read32(At("pic"));
            Assert.Equal((1, 2, 5), (m.Bus.Read8(pic + 10), m.Bus.Read8(pic + 70), m.Bus.Read8(pic + 300)));
            Assert.Equal((2, 5, 1), (m.Bus.Read16(At("ranges")), m.Bus.Read16(At("ranges") + 2), m.Bus.Read16(At("ranges") + 6)));   // its animation: a range

            m.Bus.Write16(At("colour"), 2);                     // E: red's sliders; its green pulled up
            Type("e");
            var (top, left) = NovaOSTests.FrontOrigin(m);
            int winH = m.Bus.Read16(At("win_h"));
            int gx = left + 132 + 20 + 8 + 5 + 100, gy = top + winH - 16 + 8;
            m.Input.MouseMove(gx, gy); Frames(8);
            m.Input.MouseButton(0, true); Frames(3); m.Input.MouseButton(0, false); Frames(6);
            Assert.Equal(0xFFFF00u, Pal(2) & 0xFFFF00);         // red with green: yellow
            Type("e");

            Type("\t");                                         // Tab: its range turns, as shown
            int Shown(int i) => m.Bus.Read8(At("disp_map") + (uint)i);
            var before = Enumerable.Range(2, 4).Select(Shown).ToArray();
            var turned = false;
            for (var f = 0; f < 30 && !turned; f++) { Frames(1); turned = !before.SequenceEqual(Enumerable.Range(2, 4).Select(Shown)); }
            Assert.True(turned);
            Assert.Equal(Pal(2), m.Bus.Read32(At("pal") + 8) & 0xFFFFFF);   // (its colours as they were: only shown so)
            Type("\t");

            m.Input.KeyDown(0xE3); Frames(2); m.Input.KeyDown(0x16); Frames(3); m.Input.KeyUp(0x16); Frames(2); m.Input.KeyUp(0xE3); Frames(30);   // Cmd+S
            var saved = File.ReadAllBytes(Path.Combine(dir, "bars.n68i"));   // beside it: its own colours and its range
            Assert.Equal(17, saved[18] << 8 | saved[19]);
            Assert.Equal("CRNG", System.Text.Encoding.ASCII.GetString(saved, 32 + 17 * 4, 4));
            Assert.Equal((2, 5), (saved[32 + 17 * 4 + 6], saved[32 + 17 * 4 + 7]));

        }
        finally { Directory.Delete(dir, true); }
    }
}
