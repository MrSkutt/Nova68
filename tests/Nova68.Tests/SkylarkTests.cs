using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>Skylark (HD/examples/asm/skylark), the flying game: the post reaches its villages, the rings can be flown through,
/// nothing is ever hit, the land has no gaps in it, and hardly a frame is missed.</summary>
[Collection(nameof(CpuCollection))]
public class SkylarkTests
{
    private const byte Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52, Z = 0x1D, X = 0x1B, I = 0x0C, Return = 0x28, Space = 0x2C, Escape = 0x29;

    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static readonly string Folder = Path.Combine(Root(), "HD", "examples", "asm", "skylark");

    private static AssemblyResult Build()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleFile(Path.Combine(Folder, "skylark.s"), options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        return program;
    }

    private sealed class Flight : IDisposable
    {
        private readonly AssemblyResult _program = Build();
        private readonly string _dir;
        private readonly bool _own;
        private readonly HashSet<byte> _held = [];
        public readonly Machine M = new();

        /// <param name="ship">Whether the aircraft's own files are there, or only those in the program.</param>
        /// <param name="folder">A folder that is there already, and stays: with what an earlier flight left in it.</param>
        /// <param name="clock">The computer's clock, stood still: the game draws its weather and where the post begins from it.</param>
        public Flight(bool ship = true, string? folder = null, DateTime? clock = null)
        {
            if (clock is { } now) M.Host.FromOutside = _ => now.Ticks;
            _own = folder is null;
            _dir = folder ?? Directory.CreateTempSubdirectory("nova68-skylark").FullName;
            File.WriteAllBytes(Path.Combine(_dir, "skylark.n68"), _program.Output);
            if (ship)
                foreach (var file in new[] { "biplane.n68m", "skylark.n68m" }.Where(x => !File.Exists(Path.Combine(_dir, x))))
                    File.Copy(Path.Combine(Folder, file), Path.Combine(_dir, file));
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = "skylark.n68";
            M.Reset();
            for (var i = 0; i < 600 && Long("last_vbl") == 0; i++) M.RunFrame();
            Assert.NotEqual(0u, Long("last_vbl"));
        }

        private uint At(string label) => 0x0010_0000 + (uint)_program.Symbols[label];
        public uint Long(string label) => M.Bus.Read32(At(label));
        public int Signed(string label) => (int)Long(label);
        public int Word(string label) => M.Bus.Read16(At(label));
        public void Set(string label, uint value) => M.Bus.Write32(At(label), value);
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }

        public void Hold(byte key, bool on)
        {
            if (on && _held.Add(key)) M.Input.KeyDown(key);
            else if (!on && _held.Remove(key)) M.Input.KeyUp(key);
        }

        /// <summary>A key pressed and let go.</summary>
        public void Press(byte key) { Hold(key, true); Frames(3); Hold(key, false); Frames(3); }

        /// <summary>The jet instead of the biplane, chosen in the menu.</summary>
        public void Jet() { Press(Down); Press(Down); Press(Right); Assert.Equal(1, Word("cfg_plane")); Press(Up); Press(Up); }

        /// <summary>← → ← → ↑ ↑ ↓: the mechanic's notebook.</summary>
        public void Notebook() { foreach (var key in new[] { Left, Right, Left, Right, Up, Up, Down }) Press(key); Assert.Equal(1, Word("book_open")); }

        /// <summary>From the menu to the rings, or to the post.</summary>
        public void Rings() { Press(Down); Press(Return); Assert.Equal(2, Word("mode")); }
        public void Post() { Press(Return); Assert.Equal(1, Word("mode")); }

        /// <summary>The string at an address the program keeps.</summary>
        public string Text(uint at)
        {
            var text = "";
            for (; M.Bus.Read8(at) != 0; at++) text += (char)M.Bus.Read8(at);
            return text;
        }

        /// <summary>How far ahead of the ship the ring was when the bag was thrown, its line on the screen, and how many frames the bag fell.</summary>
        public double Thrown;
        public int Seen, Falling;
        private int _late;

        /// <summary>A frame of the post: towards the village, and the bag is thrown when it would land on the square, or so
        /// many frames <paramref name="late"/>, from so high over the village.</summary>
        public void Deliver(int height = 3_600, int late = 0)
        {
            var goal = At("goal");
            int To(uint offset, string label) => (int)((M.Bus.Read32(goal + offset) - Long(label)) << 11) >> 11;
            int dx = To(0, "pos_x"), dy = To(4, "pos_y");
            var turn = (short)((int)(Math.Atan2(-dx, dy) / Math.PI * 32768) - (short)(Long("yaw") >> 16));
            var far = Math.Sqrt((double)dx * dx + (double)dy * dy);
            if (far < 150_000 && Math.Abs((int)turn) > 5000) _away = 150;               // (too near to turn: away from it first)
            var steers = far > 25_000 && _away-- <= 0;
            var climb = (int)M.Bus.Read32(goal + 8) - 11_500 + height - Signed("pos_z");
            Hold(Left, steers && turn > 250);
            Hold(Right, steers && turn < -250);
            Hold(Up, climb > 700);
            Hold(Down, climb < -700);
            _late = Word("sight_is") == 1 || _late > 0 ? _late + 1 : 0;
            if (_late > late && Word("bag_is") == 0)
            {
                var trial = At("bag_trial");
                double x = (int)((M.Bus.Read32(trial) - Long("pos_x")) << 11) >> 11, y = (int)((M.Bus.Read32(trial + 4) - Long("pos_y")) << 11) >> 11;
                Thrown = Math.Sqrt(x * x + y * y);
                // as the camera has it: 560 pixels wide at as far away, its horizon where the game says
                Seen = (int)Long("horizon") + (int)(560 * (Signed("cam_z") - (int)M.Bus.Read32(trial + 8)) / (Thrown + 12_000));
            }
            if (Word("bag_is") > 0) Falling++;
            Hold(Space, _late > late);
            if (_late > late + 2) _late = 0;
            Frames(1);
        }

        private int _away;

        /// <summary>How high the ship is above the ground under it.</summary>
        public int High => Signed("pos_z") - Signed("under");

        /// <summary>A frame, steered towards the next ring.</summary>
        public void Fly()
        {
            var ring = At("course") + (uint)Word("next_ring") * 16;
            int To(uint offset, string label) => (int)((M.Bus.Read32(ring + offset) - Long(label)) << 11) >> 11;        // (the shortest way round)
            int dx = To(0, "pos_x"), dy = To(4, "pos_y"), dz = (int)M.Bus.Read32(ring + 8) - Signed("pos_z");
            var turn = (short)((int)(Math.Atan2(-dx, dy) / Math.PI * 32768) - (short)(Long("yaw") >> 16));
            var climb = Math.Atan2(dz, Math.Sqrt((double)dx * dx + (double)dy * dy)) / Math.PI * 32768 - (short)(Long("pitch") >> 16);
            Hold(Left, turn > 400);
            Hold(Right, turn < -400);
            Hold(Up, climb > 250);
            Hold(Down, climb < -250);
            Frames(1);
        }

        /// <summary>Pixels of the page that is shown which are as the sea behind it all, with land of one colour all round them (between two
        /// of the biplane's struts one does see through).</summary>
        public int Gaps()
        {
            var at = Long("shown");
            var page = new byte[640 * 360];
            for (var i = 0; i < page.Length; i++) page[i] = M.Bus.Read8(at + (uint)i);
            var gaps = 0;
            for (var y = 1; y < 359; y++)
                for (var x = 1; x < 639; x++)
                {
                    var o = y * 640 + x;
                    if (page[o] == 0 && page[o - 1] is var c and > 7 and < 176 && page[o + 1] == c && page[o - 640] == c && page[o + 640] == c) gaps++;
                }
            return gaps;
        }

        public void Dispose()
        {
            M.Dispose();
            if (_own) Directory.Delete(_dir, true);
        }
    }

    [Theory]
    [InlineData(true, 60, 68), InlineData(false, 71, 81)]               // a little more than a minute, and the biplane is slower
    public void The_course_is_flown_through_all_its_rings_and_again(bool jet, int quick, int slow)
    {
        using var f = new Flight();
        var best = jet ? "best" : "best_biplane";
        if (jet) f.Jet();
        f.Rings();
        int least = int.MaxValue, gaps = 0;
        for (var i = 0; i < 5500 && f.Long(best) == 0; i++)
        {
            f.Fly();
            least = Math.Min(least, f.High);
            if (i % 200 == 199) gaps += f.Gaps();
        }
        Assert.InRange((int)f.Long(best), quick * 60, slow * 60);
        Assert.Equal(0u, f.Long(jet ? "best_biplane" : "best"));        // (each has a best time of its own)
        Assert.Equal(0, f.Word("next_ring"));                           // and the first is the next again
        Assert.InRange(least, 300, 100_000);
        Assert.InRange((int)f.Long("missed"), 0, 30);                   // (of some 3,800)
        Assert.InRange(gaps, 0, 2);
    }

    [Theory]
    [InlineData(true, 1700u, 520u), InlineData(false, 1400u, 430u)]
    public void The_arrow_keys_turn_and_climb_and_two_keys_change_the_speed(bool jet, uint fast, uint slow)
    {
        using var f = new Flight(ship: false);                          // (the aircraft in the program itself)
        if (jet) f.Jet();
        Assert.NotEqual(0u, f.Long("ship_object"));
        Assert.Equal(jet, f.Long("blades_object") == 0);                // only the biplane has something that turns
        f.Rings();
        short Way() => (short)(f.Long("yaw") >> 16);
        var way = Way();
        f.Hold(Left, true); f.Frames(60);
        Assert.InRange((short)(Way() - way), 3000, 9000);               // against the clock, and it leans that way
        Assert.True(f.Signed("roll") > 0);
        f.Hold(Left, false); f.Hold(Right, true); f.Frames(120);
        Assert.True(f.Signed("roll") < 0);
        f.Hold(Right, false); f.Frames(120);
        way = Way(); f.Frames(30);
        Assert.InRange(Way() - way, -20, 20);                           // it straightens up by itself
        var z = f.Signed("pos_z");
        f.Hold(Up, true); f.Frames(60); f.Hold(Up, false);
        Assert.InRange(f.Signed("pos_z") - z, 6_000, 40_000);
        f.Hold(Z, true); f.Frames(200);
        Assert.InRange(f.Long("speed") >> 8, fast - 50, fast);
        f.Hold(Z, false); f.Hold(X, true); f.Frames(250);
        Assert.InRange(f.Long("speed") >> 8, slow, slow + 40);
    }

    [Fact]
    public void It_never_flies_into_the_ground_or_out_of_the_sky()
    {
        // (the clock stood still: where the post begins is drawn from it, and how low the dive ends is by the
        // land it is over then; it fell now and then by the clock alone, at 5,878 above a valley)
        using var f = new Flight(clock: new DateTime(2026, 12, 31, 12, 0, 0));
        f.Post();
        f.Hold(Z, true); f.Hold(Down, true);                            // straight down, as fast as it can, over hills and mountains
        for (var i = 0; i < 1500; i++) { f.Frames(1); Assert.InRange(f.High, 300, 100_000); }
        Assert.InRange(f.High, 300, 4_000);
        f.Hold(Down, false); f.Hold(Up, true);
        for (var i = 0; i < 600; i++) { f.Frames(1); Assert.InRange(f.Signed("pos_z"), 0, 50_000); }
        Assert.InRange(f.Signed("pos_z"), 44_000, 50_000);
    }

    [Fact]
    public void The_post_is_thrown_on_the_square_and_the_card_is_read()
    {
        using var f = new Flight();
        Assert.Equal(36u, f.Long("cards_there"));
        f.Post();
        int least = int.MaxValue, seen = 0, gaps = 0;
        for (var i = 0; i < 9000 && f.Long("delivered") < 3; i++)
        {
            f.Deliver();
            least = Math.Min(least, f.High);
            if (f.Word("sight_is") != 0) seen++;
            if (i % 200 == 199) gaps += f.Gaps();
        }
        Assert.Equal(3u, f.Long("delivered"));
        Assert.InRange(f.Long("on_square"), 1u, 3u);                    // (thrown at its edge while turning, one may land just outside)
        Assert.True(seen > 100);                                        // the ring on the ground where it would land
        Assert.InRange(least, 300, 100_000);
        Assert.InRange(gaps, 0, 2);
        Assert.InRange((int)f.Long("missed"), 0, 60);
        f.Frames(90);                                                   // the card has come in from above: the third one
        Assert.InRange(f.Signed("card_y") >> 16, 0, 40);
        Assert.StartsWith("Mr Penrose, he slept on the post bags", f.Text(f.M.Bus.Read32(f.Long("card_read"))));
        f.Frames(900);
        Assert.Equal(0, f.Word("card_step"));                           // and it has gone again
    }

    [Theory]
    [InlineData(5_000), InlineData(12_000), InlineData(25_000), InlineData(38_000)]
    public void The_bag_lands_where_one_sees_it_from_any_height_so_that_the_post_can_be_thrown_by_eye(int height)
    {
        using var f = new Flight();
        f.Post();
        for (var i = 0; i < 6000 && f.Long("delivered") < 1; i++) f.Deliver(height, 12);     // (pressed a fifth of a second late)
        Assert.Equal(1u, f.Long("delivered"));
        Assert.InRange(f.Thrown, 3_000, 7 * 16384);                                         // so far ahead of the ship it was to land
        Assert.InRange(f.Seen, 140, 350);                                                   // the ring on the screen: under the horizon, above its foot
        Assert.InRange(f.Falling, 10, 240);                                                 // and in four seconds at most it was down
    }

    [Fact]
    public void The_arrow_up_climbs_or_dives_as_one_likes_and_that_is_kept()
    {
        var folder = Directory.CreateTempSubdirectory("nova68-skylark").FullName;
        try
        {
            int Climbed(Flight f, byte key)
            {
                f.Frames(150);
                var z = f.Signed("pos_z");
                f.Hold(key, true); f.Frames(50); f.Hold(key, false);
                return f.Signed("pos_z") - z;
            }
            using (var f = new Flight(folder: folder))
            {
                f.Post();
                f.Set("pos_z", 30_000);
                Assert.True(Climbed(f, Up) > 4_000);
                f.Press(I);                                             // in the air
                Assert.Equal(1, f.Word("cfg_swapped"));
                Assert.True(Climbed(f, Up) < -4_000);
                Assert.True(Climbed(f, Down) > 4_000);
                f.Press(Escape);                                        // back to the menu, where it chooses as before
                Assert.Equal(0, f.Word("mode"));
                f.Press(Down); f.Press(Down);
                Assert.Equal(2, f.Word("chosen"));
                f.Press(Up); f.Press(Up); f.Press(Up);                  // from the first to the last
                Assert.Equal(7, f.Word("chosen"));
                f.Press(Return);                                        // THE END
                var clock = f.Long("clock"); f.Frames(90);
                Assert.True(f.Long("clock") < clock);                   // (it is what this machine starts, so it begins again)
            }
            Assert.True(File.Exists(Path.Combine(folder, "skylark.cfg")));
            using (var f = new Flight(folder: folder))
            {
                Assert.Equal(1, f.Word("cfg_swapped"));
                for (var i = 0; i < 5; i++) f.Press(Down);
                f.Press(Right);                                         // and in the menu
                Assert.Equal(0, f.Word("cfg_swapped"));
            }
        }
        finally { Directory.Delete(folder, true); }
    }

    [Fact]
    public void A_controllers_stick_chooses_in_the_menu_and_flies()
    {
        using var f = new Flight();
        void Stick(short x, short y, ushort buttons = 0) { f.M.Input.SetPad(0, true, buttons, x, y); f.Frames(3); }
        Stick(0, 32767); Stick(0, 0); Stick(0, 32767); Stick(0, 0);
        Assert.Equal(2, f.Word("chosen"));
        Stick(0, -32767); Stick(0, 0); Stick(0, -32767); Stick(0, 0);
        Assert.Equal(0, f.Word("chosen"));
        Stick(0, 0, 1); Stick(0, 0);                                    // A
        Assert.Equal(1, f.Word("mode"));
        f.Frames(200);
        var way = (short)(f.Long("yaw") >> 16);
        Stick(-32767, 0); f.Frames(60);
        Assert.InRange((short)((short)(f.Long("yaw") >> 16) - way), 3000, 9000);
    }

    [Fact]
    public void Cards_of_ones_own_are_flown_instead()
    {
        var folder = Directory.CreateTempSubdirectory("nova68-skylark").FullName;
        try
        {
            File.WriteAllText(Path.Combine(folder, "my postcards.txt"),
                "# mine\nTo Far End\nHello there!\n- Me\n\nTo Nowhere\nThis village is not on the map.\n\nTo Heron Bay\nAnd hello again.\n- Me\n");
            using var f = new Flight(folder: folder);
            Assert.Equal(2u, f.Long("cards_there"));
            f.Post();
            for (var i = 0; i < 9000 && f.Long("delivered") < 1; i++) f.Deliver();
            Assert.Equal(1u, f.Long("delivered"));
            Assert.Equal("Hello there!", f.Text(f.M.Bus.Read32(f.Long("card_read"))));
        }
        finally { Directory.Delete(folder, true); }
    }

    [Fact]
    public void The_days_light_changes_and_the_nights_lamps_are_lit()
    {
        using var f = new Flight();
        f.Press(Down); f.Press(Down); f.Press(Down);                    // TIME: …
        uint Zenith() => f.Long("sky") & 0xFFFFFF;
        var skies = new List<uint>();
        var dark = new List<int>();
        for (var i = 0; i < 6; i++)
        {
            f.Frames(60);
            skies.Add(Zenith());
            dark.Add(f.Word("dark"));
            if (f.Word("time_rule") == 5) Assert.Equal(1, f.Word("dark"));
            if (f.Word("time_rule") == 3) Assert.Equal(0, f.Word("dark"));
            f.Press(Right);
        }
        Assert.Equal(0, f.Word("time_rule"));                           // round to the first again
        Assert.True(skies.Distinct().Count() >= 4, string.Join(" ", skies.Select(x => x.ToString("X6"))));
        // time goes by: a day of twelve minutes
        f.Press(Up); f.Press(Up); f.Press(Up); f.Post();
        var at = f.Long("day_time"); f.Frames(600);
        Assert.InRange((f.Long("day_time") - at) / 4294967296.0 * 24, 0.2, 0.7);
    }

    [Fact]
    public void An_aircraft_of_ones_own_is_flown_and_its_part_named_Propeller_turns()
    {
        var folder = Directory.CreateTempSubdirectory("nova68-skylark").FullName;
        try
        {
            // the jet, with the biplane's propeller, saved as the biplane
            var jet = File.ReadAllBytes(Path.Combine(Folder, "skylark.n68m"));
            var biplane = File.ReadAllBytes(Path.Combine(Folder, "biplane.n68m"));
            var at = biplane.AsSpan().IndexOf("Propeller"u8);
            var own = jet.Concat(biplane[at..]).ToArray();
            own[7]++;
            File.WriteAllBytes(Path.Combine(folder, "biplane.n68m"), own);
            using var f = new Flight(folder: folder);
            uint Points(string which) => f.M.Bus.Read32(f.Long(which));
            Assert.Equal((uint)(biplane[at + 16] << 8 | biplane[at + 17]), Points("blades_object"));
            var still = Points("ship_object");
            f.Jet();
            Assert.Equal(still, Points("ship_object"));                 // the rest is the jet
            Assert.Equal(0u, f.Long("blades_object"));
        }
        finally { Directory.Delete(folder, true); }
    }

    [Fact]
    public void The_secret_code_opens_the_notebook_and_what_is_set_there_is_kept_and_flown()
    {
        var folder = Directory.CreateTempSubdirectory("nova68-skylark").FullName;
        try
        {
            // a file from before there was a notebook: what it has stays, the rest is as new
            byte[] old = [0x53, 0x4B, 0x59, 0x4C, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 5, 0, 0, 0, 4, 0, 0, 0x0F, 0];
            File.WriteAllBytes(Path.Combine(folder, "skylark.cfg"), old);
            using (var f = new Flight(folder: folder))
            {
                Assert.Equal((1, 1, 5u, 4u, 0xF00u), (f.Word("cfg_swapped"), f.Word("cfg_quiet"), f.Long("delivered"), f.Long("on_square"), f.Long("best")));
                Assert.Equal((0, 1, 2, 1), (f.Word("cfg_plane"), f.Word("opt_speed"), f.Word("opt_engine"), f.Word("opt_square")));
                Assert.Equal(800u, f.Long("cruise") >> 8);
                f.Notebook();
                Assert.Equal(0, f.Word("mode"));
                f.Press(Right);                                         // THE ENGINE: quicker
                Assert.Equal(1040u, f.Long("cruise") >> 8);
                for (var i = 0; i < 3; i++) f.Press(Down);
                f.Press(Left); f.Press(Left);                           // ENGINE SOUND: off
                Assert.Equal(0u, f.Long("engine_loud"));
                for (var i = 0; i < 3; i++) f.Press(Down);
                f.Press(Right);                                         // THE BAG HAS: no parachute
                Assert.Equal(1, f.Word("opt_bag"));
                f.Press(Escape);                                        // (only the notebook is closed)
                Assert.Equal((0, 0, 0), (f.Word("book_open"), f.Word("mode"), f.Word("leaving")));
                f.Post();
                for (var i = 0; i < 9000 && f.Word("bag_is") == 0; i++) f.Deliver();
                Assert.NotEqual(0, f.Word("bag_is"));
                f.Press(Escape);
            }
            Assert.Equal(52, new FileInfo(Path.Combine(folder, "skylark.cfg")).Length);
            using (var f = new Flight(folder: folder))
            {
                Assert.Equal((1040u, 0u, 1), (f.Long("cruise") >> 8, f.Long("engine_loud"), f.Word("opt_bag")));
                f.Notebook();
                f.Press(Up); f.Press(Up); f.Press(Return);              // AS IT CAME
                Assert.Equal((800u, 0), (f.Long("cruise") >> 8, f.Word("opt_bag")));
                Assert.NotEqual(0u, f.Long("engine_loud"));
                Assert.Equal(1, f.Word("cfg_swapped"));                 // (what is set in the menu stays)
                f.Press(Down); f.Press(Return);                         // CLOSE IT
                Assert.Equal(0, f.Word("book_open"));
            }
        }
        finally { Directory.Delete(folder, true); }
    }

    [Fact]
    public void Escape_ends_it()
    {
        using var f = new Flight();
        f.Frames(30);
        var clock = f.Long("clock");
        Assert.NotEqual(0u, clock);
        f.Hold(Escape, true); f.Frames(5); f.Hold(Escape, false); f.Frames(60);
        clock = f.Long("clock"); f.Frames(30);
        Assert.Equal(clock, f.Long("clock"));
    }
}
