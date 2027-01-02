using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>Switchback (HD/examples/asm/switchback), the race on a mountain road: a race begins at the back of the grid, a
/// lap driven by the keys is kept as the best and one the car drove itself is not, the little map has the cars on it, the
/// setup sheet is opened by the code and kept, the stick steers as sharply as the sheet has it, a car far from the road is
/// put back on it, and no picture is missed.</summary>
[Collection(nameof(CpuCollection))]
public class SwitchbackTests
{
    private const byte Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52, Z = 0x1D, Escape = 0x29;
    private const int Title = 0, Sheet = 1, Count = 2, Racing = 3, Done = 4;
    private const int Engine = 0, Tyres = 1, Rivals = 3, Laps = 5, Stick = 9;

    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static readonly Lazy<AssemblyResult> Program = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "examples", "asm", "switchback", "switchback.s"), options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        return program;
    });

    /// <summary>switchback.cfg as the game writes it: the sheet as it came, but for the lines given.</summary>
    private static byte[] Settings(params (int Line, int Choice)[] changed)
    {
        byte[] file = [(byte)'S', (byte)'W', (byte)'B', (byte)'2', 1, 1, 1, 2, 1, 1, 1, 1, 2, 1, 0, 0];
        foreach (var (line, choice) in changed) file[4 + line] = (byte)choice;
        return file;
    }

    private sealed class Game : IDisposable
    {
        private readonly AssemblyResult _program = Program.Value;
        private readonly string _dir;
        private readonly bool _own;
        private readonly HashSet<byte> _held = [];
        public readonly Machine M = new();

        /// <param name="folder">A folder that is there already, and stays: with what an earlier game left in it.</param>
        /// <param name="settings">A switchback.cfg to begin with.</param>
        public Game(string? folder = null, byte[]? settings = null)
        {
            _own = folder is null;
            _dir = folder ?? Directory.CreateTempSubdirectory("nova68-switchback").FullName;
            File.WriteAllBytes(Path.Combine(_dir, "switchback.n68"), _program.Output);
            if (settings is not null) File.WriteAllBytes(PathOf("switchback.cfg"), settings);
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = "switchback.n68";
            M.Reset();
            for (var i = 0; i < 900 && Long("last_vbl") == 0; i++) M.RunFrame();
            Assert.NotEqual(0u, Long("last_vbl"));
            Frames(10);
            Assert.Equal(Title, Word("state"));
        }

        public string PathOf(string name) => Path.Combine(_dir, name);
        public int Is(string constant) => (int)_program.Symbols[constant];
        private uint At(string label) => 0x0010_0000 + (uint)_program.Symbols[label];
        public uint Long(string label, int offset = 0) => M.Bus.Read32(At(label) + (uint)offset);
        public int Signed(string label, int offset = 0) => (int)Long(label, offset);
        public int Word(string label, int offset = 0) => (short)M.Bus.Read16(At(label) + (uint)offset);
        public int Byte(string label, int offset = 0) => M.Bus.Read8(At(label) + (uint)offset);
        public void Set(string label, ushort value) => M.Bus.Write16(At(label), value);
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }

        /// <summary>Something of the car's, by the name the program has for where it is in a car.</summary>
        public int Car(int which, string field) => Signed("cars", which * Is("C_SIZE") + Is(field));
        public int CarWord(int which, string field) => Word("cars", which * Is("C_SIZE") + Is(field));
        public void Move(int which, string field, int by) =>
            M.Bus.Write32(At("cars") + (uint)(which * Is("C_SIZE") + Is(field)), (uint)(Car(which, field) + by));

        /// <summary>The colour of a pixel of the page that is shown.</summary>
        public int Pixel(int x, int y) => M.Bus.Read8(Long("shown") + (uint)(y * Is("SW") + x));

        public void Hold(byte key, bool on)
        {
            if (on && _held.Add(key)) M.Input.KeyDown(key);
            else if (!on && _held.Remove(key)) M.Input.KeyUp(key);
        }

        /// <summary>A key pressed and let go.</summary>
        public void Press(byte key) { Hold(key, true); Frames(3); Hold(key, false); Frames(3); }

        /// <summary>← → ← → ↑ ↑ ↓ under the title: the setup sheet.</summary>
        public void Code() { foreach (var key in new[] { Left, Right, Left, Right, Up, Up, Down }) Press(key); Assert.Equal(Sheet, Word("state")); }

        /// <summary>From the title into a race, and past the count.</summary>
        public void Race()
        {
            Press(Z);
            Frames(10);
            Assert.Equal(Count, Word("state"));
            for (var i = 0; i < 400 && Word("state") == Count; i++) Frames(1);
            Assert.Equal(Racing, Word("state"));
        }

        /// <summary>How far from the road's middle yours was at the most, and how fast it went at the most (256ths a frame).</summary>
        public int Worst, Top;

        /// <summary>Frames of a race until it is over, or so many: yours driven by the keys as a hand would, towards a place of
        /// the road some way on (the arrows tapped as often as the wheel would be turned), the gas under what the road can
        /// be taken at and the brake over it. Or not driven at all, when it drives itself.</summary>
        public void Drive(int frames, bool keys = true)
        {
            var road = At("road");
            var count = (int)M.Bus.Read32(road);
            var turned = 0.0;
            for (var f = 0; f < frames && Word("state") != Done; f++)
            {
                if (keys)
                {
                    double x = Car(0, "C_X") / 256.0, y = Car(0, "C_Y") / 256.0, speed = Car(0, "C_SPEED") / 256.0;
                    var angle = (uint)Car(0, "C_HEADING") / 4294967296.0 * 2 * Math.PI;
                    var place = Car(0, "C_PLACE");
                    var to = road + 8 + (uint)((place + 2 + (int)(Math.Max(0, speed) / 44)) % count * 16);
                    double dx = (int)M.Bus.Read32(to) - x, dy = (int)M.Bus.Read32(to + 4) - y;
                    var sine = (dx * -Math.Cos(angle) + dy * -Math.Sin(angle)) / Math.Max(1, Math.Sqrt(dx * dx + dy * dy));
                    turned += Math.Clamp(900 * sine, -256, 256);
                    bool left = turned >= 128, right = turned <= -128;
                    if (left) turned -= 256;
                    if (right) turned += 256;
                    var limit = M.Bus.Read8(road + 8 + (uint)((place + 1) % count * 16 + 14)) * 0.95;
                    Hold(Left, left); Hold(Right, right); Hold(Up, speed < limit); Hold(Down, speed > limit + 3);
                }
                Frames(1);
                Worst = Math.Max(Worst, Math.Abs(Car(0, "C_ASIDE")));
                Top = Math.Max(Top, Car(0, "C_SPEED"));
            }
            foreach (var key in new[] { Left, Right, Up, Down }) Hold(key, false);
        }

        public void Dispose()
        {
            M.Dispose();
            if (_own) Directory.Delete(_dir, true);
        }
    }

    [Fact]
    public void A_race_begins_at_the_back_of_the_grid_after_the_count()
    {
        using var g = new Game();
        g.Press(Z);
        g.Frames(10);
        Assert.Equal(Count, g.Word("state"));
        Assert.Equal(6, g.Word("cars_on"));
        for (var car = 1; car < 6; car++)
        {
            Assert.True(g.Car(0, "C_PROGRESS") <= g.Car(car, "C_PROGRESS"), $"car {car} is behind yours");
            Assert.Equal(0, g.Car(car, "C_SPEED"));                     // nobody goes before the count is over
        }
        g.Hold(Up, true);                                               // the gas does nothing yet
        g.Frames(100);
        Assert.Equal(0, g.Car(0, "C_SPEED"));
        for (var i = 0; i < 300 && g.Word("state") == Count; i++) g.Frames(1);
        Assert.Equal(Racing, g.Word("state"));
        g.Frames(150);
        g.Hold(Up, false);
        Assert.True(g.Car(0, "C_SPEED") > 35 * 256, $"speed {g.Car(0, "C_SPEED") / 256}");
        Assert.True(g.Car(1, "C_SPEED") > 35 * 256);
        Assert.Equal(0u, g.Long("missed"));
        g.Press(Escape);                                                // back to the title
        Assert.Equal(Title, g.Word("state"));
    }

    [Fact]
    public void A_lap_driven_by_the_keys_is_kept_as_the_best()
    {
        using var g = new Game(settings: Settings((Laps, 0)));          // a race of one lap
        g.Race();
        Assert.Equal(1, g.Word("laps"));
        g.Drive(6_000);
        Assert.Equal(Done, g.Word("state"));
        Assert.Equal(0, g.CarWord(0, "C_AUTO"));
        Assert.Equal(0u, g.Long("missed"));
        Assert.True(g.Worst < 1_400, $"{g.Worst} from the road's middle");
        Assert.True(g.Top > 130 * 256, $"top speed {g.Top / 256}");
        var lap = g.Car(0, "C_BEST");
        Assert.InRange(lap, 55 * 60, 80 * 60);                          // about a minute
        g.Frames(5);
        var kept = File.ReadAllBytes(g.PathOf("switchback.rec"));
        Assert.Equal(12, kept.Length);
        Assert.Equal("SWR1", System.Text.Encoding.ASCII.GetString(kept, 0, 4));
        Assert.Equal(lap, (kept[4] << 24) | (kept[5] << 16) | (kept[6] << 8) | kept[7]);
        Assert.Equal(0, (kept[8] << 24) | (kept[9] << 16) | (kept[10] << 8) | kept[11]);       // one lap is not the race there is a record of
        g.Frames(110);
        g.Press(Z);                                                     // again
        g.Frames(10);
        Assert.Equal(Count, g.Word("state"));
    }

    [Fact]
    public void A_lap_the_car_drove_itself_is_no_record()
    {
        using var g = new Game(settings: Settings((Laps, 0)));
        g.Set("robot", 1);                                              // (nothing in the game sets it: it is for this)
        g.Race();
        g.Drive(6_500, keys: false);
        Assert.Equal(Done, g.Word("state"));
        Assert.Equal(1, g.Word("race_auto"));
        Assert.Equal(1, g.CarWord(0, "C_LAPS"));
        Assert.True(g.Worst < 1_500, $"{g.Worst} from the road's middle");
        Assert.Equal(0u, g.Long("missed"));
        g.Frames(5);
        Assert.False(File.Exists(g.PathOf("switchback.rec")));
        for (var car = 1; car < 6; car++)                               // and the others are on the road, and on their way
            Assert.True(Math.Abs(g.Car(car, "C_ASIDE")) < 1_500 && g.Car(car, "C_PROGRESS") > 400, $"car {car}");
    }

    [Fact]
    public void The_little_map_has_the_road_and_a_dot_where_your_car_is()
    {
        using var g = new Game();
        g.Press(Z);
        g.Frames(30);                                                   // the count: the cars stand still
        Assert.Equal(Count, g.Word("state"));
        int w = g.Word("map", g.Is("MAP_W")), h = g.Word("map", g.Is("MAP_H")), unit = g.Word("map", g.Is("MAP_UNIT"));
        int left = g.Signed("map", g.Is("MAP_LEFT")), top = g.Signed("map", g.Is("MAP_TOP"));
        int cornerX = g.Is("SW") - 4 - w, cornerY = g.Is("SH") - g.Is("STRIP") - 6 - h;
        int x = cornerX + ((g.Car(0, "C_X") >> 8) - left) / unit, y = cornerY + (top - (g.Car(0, "C_Y") >> 8)) / unit;
        Assert.InRange(x, cornerX + 2, cornerX + w - 3);
        Assert.InRange(y, cornerY + 2, cornerY + h - 3);
        var paint = g.Is("CAR_COLOURS") + (int)g.Long("paint_at") * g.Is("CAR_LIGHTS") + g.Is("MAP_LIGHT");
        for (var dy = -2; dy <= 2; dy++)
            for (var dx = -2; dx <= 2; dx++)                            // yours: its paint in a white frame
                Assert.Equal(Math.Max(Math.Abs(dx), Math.Abs(dy)) == 2 ? g.Is("INK_LINE") : paint, g.Pixel(x + dx, y + dy));
        var road = 0;                                                   // and the road, far from where the cars are
        var half = (int)g.Long("road") / 2;
        int farX = cornerX + (g.Signed("road", 8 + half * 16) - left) / unit, farY = cornerY + (top - g.Signed("road", 8 + half * 16 + 4)) / unit;
        Assert.Equal(g.Is("INK_LINE"), g.Pixel(farX, farY));
        for (var v = 0; v < h; v++)
            for (var u = 0; u < w; u++)
                if (g.Byte("map", g.Is("MAP_PICTURE") + v * w + u) == 2 && (Math.Abs(cornerX + u - x) > 6 || Math.Abs(cornerY + v - y) > 6))
                {
                    Assert.Equal(g.Is("INK_LINE"), g.Pixel(cornerX + u, cornerY + v));
                    road++;
                }
        Assert.True(road > 150, $"{road} pixels of road");
    }

    [Fact]
    public void The_setup_sheet_is_opened_by_the_code_and_kept()
    {
        var folder = Directory.CreateTempSubdirectory("nova68-switchback").FullName;
        try
        {
            using (var g = new Game(folder))
            {
                Assert.Equal(150, g.Signed("set_thrust"));
                g.Code();
                g.Press(Right);                                         // the engine: strong
                Assert.Equal(185, g.Signed("set_thrust"));
                g.Press(Up); g.Press(Up); g.Press(Up);                  // round to the stick's line
                Assert.Equal(Stick, g.Word("sheet_line"));
                g.Press(Right);
                Assert.Equal(400, g.Word("stick_gain"));
                g.Press(Escape);
                Assert.Equal(Title, g.Word("state"));
            }
            Assert.Equal(Settings((Engine, 2), (Stick, 2)), File.ReadAllBytes(Path.Combine(folder, "switchback.cfg")));
            using (var g = new Game(folder))
            {
                Assert.Equal(185, g.Signed("set_thrust"));
                Assert.Equal(400, g.Word("stick_gain"));
                Assert.Equal(0, g.Word("fair"));                        // no record with another engine
                g.Code();
                g.Press(Up); g.Press(Up);                               // AS IT CAME
                g.Press(Right);
                Assert.Equal(150, g.Signed("set_thrust"));
                Assert.Equal(256, g.Word("stick_gain"));
                Assert.Equal(1, g.Word("fair"));
                g.Press(Down);                                          // CLOSE IT
                g.Press(Right);
                Assert.Equal(Title, g.Word("state"));
            }
            Assert.Equal(Settings(), File.ReadAllBytes(Path.Combine(folder, "switchback.cfg")));
        }
        finally { Directory.Delete(folder, true); }
    }

    [Fact]
    public void A_sheet_from_before_the_sticks_line_is_read_and_one_that_is_none_is_not()
    {
        byte[] older = [(byte)'S', (byte)'W', (byte)'B', (byte)'1', 2, 0, 1, 2, 1, 1, 1, 1, 2, 0, 0, 0];
        using (var g = new Game(settings: older))
        {
            Assert.Equal(185, g.Signed("set_thrust"));                  // its engine and tyres are kept …
            Assert.Equal(214, g.Word("set_grip"));
            Assert.Equal(256, g.Word("stick_gain"));                    // … and the stick is as it came
            Assert.Equal(0, g.Word("stick_curve"));
            g.Code();
            g.Press(Escape);
            Assert.Equal(Settings((Engine, 2), (Tyres, 0)), File.ReadAllBytes(g.PathOf("switchback.cfg")));
        }
        foreach (var none in new[] { Settings((Rivals, 3)), Settings()[..12], [.. "SWB3"u8, .. Settings()[4..]] })
        {
            using var g = new Game(settings: none);                     // a choice there is not, too short, not one at all
            Assert.Equal(150, g.Signed("set_thrust"));
            Assert.Equal(6, g.Word("cars_on"));
        }
    }

    [Theory]
    [InlineData(0, -42), InlineData(1, -104), InlineData(2, -162), InlineData(3, -256)]
    public void The_stick_steers_as_sharply_as_the_sheet_has_it(int choice, int half)
    {
        using var g = new Game(settings: Settings((Stick, choice)));
        g.M.Input.SetPad(0, true, leftX: 3_000);                        // a stick at rest is never quite still
        g.Frames(3);
        Assert.Equal(0, g.Word("pad_wheel"));
        g.M.Input.SetPad(0, true, leftX: 16_384);                       // half way to the right
        g.Frames(3);
        Assert.Equal(half, g.Word("pad_wheel"));
        g.M.Input.SetPad(0, true, leftX: -16_384);
        g.Frames(3);
        Assert.Equal(-half, g.Word("pad_wheel"));
        g.M.Input.SetPad(0, true, leftX: -32_768);                      // all the way
        g.Frames(3);
        Assert.Equal(256, g.Word("pad_wheel"));
        g.M.Input.SetPad(0, true);
        g.Hold(Right, true);                                            // the keys are all or nothing, whatever the sheet says
        g.Frames(3);
        Assert.Equal(-256, g.Word("pad_wheel"));
        g.Hold(Right, false);
    }

    [Fact]
    public void A_car_far_from_the_road_is_put_back_on_it()
    {
        using var g = new Game(settings: Settings((Rivals, 0)));        // alone
        g.Race();
        Assert.Equal(1, g.Word("cars_on"));
        var place = g.Car(0, "C_PLACE");                                // to the left of the road, far out
        g.Move(0, "C_X", g.Word("road", 8 + place * 16 + g.Is("R_LEFT")) * 6_000 / 16_384 * 256);
        g.Move(0, "C_Y", g.Word("road", 8 + place * 16 + g.Is("R_LEFT") + 2) * 6_000 / 16_384 * 256);
        g.Frames(20);
        Assert.True(Math.Abs(g.Car(0, "C_ASIDE")) > g.Is("LOST"), $"{g.Car(0, "C_ASIDE")} aside");
        var back = 0;
        for (; back < 400 && Math.Abs(g.Car(0, "C_ASIDE")) > 100; back++) g.Frames(1);
        Assert.InRange(back, 100, 200);                                 // after two seconds and a half
        Assert.True(g.Car(0, "C_SPEED") < 256);                         // at rest
        g.Hold(Up, true);                                               // and it goes on from there
        g.Frames(200);
        g.Hold(Up, false);
        Assert.True(g.Car(0, "C_SPEED") > 40 * 256);
        Assert.True(Math.Abs(g.Car(0, "C_ASIDE")) < g.Is("LOST"));
    }
}
