using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Wick (HD/examples/asm/wick): a candle in a dark keep, whose own flame lights it, pixel by pixel.</summary>
[Collection(nameof(CpuCollection))]
public class WickTests
{
    private const int Hall = 1, Store = 2, Chapel = 3, Well = 4;

    [Fact]
    public void The_keep_is_lit_from_its_first_brazier_to_its_last_every_frame_in_time()
    {
        using var w = new Keep();
        w.To(256, 400); w.To(376, 410); w.Frames(60);
        Assert.Equal(1, w.Burning);
        w.To(300, 400); w.To(300, 224); w.To(530, 224);
        Assert.Equal(Store, w.Word("room"));
        w.To(70, 224); w.To(70, 132); w.Frames(60);
        Assert.Equal(2, w.Burning);
        w.To(225, 200); w.To(225, 284); w.To(376, 284); w.To(376, 284); w.To(350, 284); w.To(350, 345); w.To(408, 345);     // the crate, round to …
        w.To(408, 196, 200); w.To(408, 215); w.Frames(8);                                                                 // … the high brazier, and up
        w.Jump(408, 170); w.Frames(12); w.Jump(408, 130); w.Frames(80);
        Assert.Equal(3, w.Burning);
        w.Jump(330, 200); w.To(224, 200); w.To(224, -20);
        Assert.Equal(Well, w.Word("room"));
        w.To(224, 300); w.To(320, 300); w.To(320, 180);
        while (w.LiftTop != 32) w.Frames(1);
        w.Jump(320, 128);
        while (w.LiftTop < 158) w.Frames(1);
        w.Frames(6); w.Jump(352, 36); w.To(415, 32); w.To(440, 32); w.Frames(80);
        Assert.Equal(4, w.Burning);
        w.To(400, 40); w.Jump(400, 110); w.To(300, 224); w.To(-20, 224);
        Assert.Equal(Chapel, w.Word("room"));
        while (w.Word("wind_time") != 311) w.Frames(1);                                                                    // (the gust is over)
        w.To(300, 224); w.To(200, 340); w.To(98, 340);
        w.Jump(98, 285); w.Frames(4); w.Jump(98, 225); w.Frames(4); w.Jump(98, 160); w.Frames(4); w.Jump(98, 118); w.Frames(80);
        Assert.Equal(5, w.Burning);
        Assert.Equal((1, 0), (w.Word("awake"), w.Word("gate_open")));                                                      // the keep awakes: its gate is seen as it opens …
        var looked = false;
        for (var i = 0; i < 700 && w.Word("waking") != 0; i++) { w.Frames(1); looked |= w.Word("room") == Hall; }
        Assert.Equal((true, Chapel, 1, 0), (looked, w.Word("room"), w.Word("gate_open"), w.Word("away")));
        w.To(150, 100, 60); w.To(200, 300); w.To(224, 440); w.To(224, 530);
        Assert.Equal(Hall, w.Word("room"));
        w.To(224, 160); w.To(224, 224); w.To(-20, 224);                                                                    // … and up he goes
        Assert.Equal(1, w.Word("on_stairs"));
        var top = 0.0;
        for (var i = 0; i < 900 && w.Word("on_stairs") != 0; i++) { w.Frames(1); top = Math.Max(top, w.Place("wick_z")); }
        w.Frames(60);
        Assert.InRange(top, 128, 220);
        Assert.Equal((1, 1, 0, 0), (w.Word("floor"), w.Word("room"), w.Burning, w.Word("awake")));                          // the next floor
        Assert.True(w.Late <= 8, $"{w.Late} frames late");                                                                 // (one or so as he goes through a door)
    }

    [Fact]
    public void Water_wind_and_shades_threaten_his_flame_and_a_crate_his_back_and_a_fire_save_him()
    {
        using var w = new Keep();
        w.In(Hall, 352, 224);                                   // in a drip's pool; and beside it
        Assert.True(w.Least(200) is > 90 and < 200);
        w.In(Hall, 352, 262);
        Assert.Equal(256, w.Least(200));

        w.In(Well, 224, 288);                                   // in the draught; and with a crate between him and the window
        Assert.True(w.Least(340) < 60);
        w.In(Well, 224, 288);
        w.Crate(96, 260);
        Assert.Equal(256, w.Least(340));

        foreach (var (facing, safe) in new[] { (5, false), (1, true) })     // his back to a shade, and his face
        {
            w.In(Store, 330, 300);
            w.Set("shades_at", 400 << 8); w.Set("shades_at", 370 << 8, 4); w.SetWord("shades_at", 0, 12);
            w.SetWord("facing", facing);
            Assert.Equal(safe, w.Least(300) == 256);
        }

        w.In(Store, 70, 132);                                   // a fire lit, and he goes out in the next room: here he wakes
        w.Frames(60);
        Assert.Equal(1, w.Burning);
        w.In(Well, 224, 288);
        w.SetWord("flame", 10);
        for (var i = 0; i < 400 && w.Word("out") == 0; i++) w.Frames(1);
        Assert.NotEqual(0, w.Word("out"));
        w.Frames(200);
        Assert.Equal((Store, 0, 256, 1), (w.Word("room"), w.Word("out"), w.Word("flame"), w.Burning));
        Assert.Equal((70, 132), ((int)w.Place("wick_x"), (int)w.Place("wick_y")));
    }

    [Fact]
    public void Another_floor_in_the_list_is_the_next_one_up()
    {
        using var w = new Keep();
        w.To(100, 224); w.To(-20, 224, 60);                     // the way up is shut till all burns
        Assert.Equal((Hall, 0), (w.Word("room"), w.Word("on_stairs")));
        w.Set("floor_list", w.Long("floor_list"), 4);           // (the first floor once more)
        w.Set("burning", 0b1_0001_0011 << 8);                   // … as it does with the Hall's own: he sees it from where he is
        w.To(300, 224); w.To(300, 400); w.To(376, 410); w.Frames(60);
        Assert.Equal(1, w.Word("awake"));
        for (var i = 0; i < 700 && w.Word("waking") != 0; i++) { w.Frames(1); Assert.Equal((Hall, 0), (w.Word("room"), w.Word("away"))); }
        w.To(300, 400); w.To(300, 224); w.To(-20, 224);
        for (var i = 0; i < 900 && w.Word("on_stairs") != 0; i++) w.Frames(1);
        w.Frames(60);
        Assert.Equal((1, Hall, 0, 0, 0, 0), (w.Word("floor"), w.Word("room"), w.Burning, w.Word("awake"), w.Word("gate_open"), w.Word("dawn")));
    }

    [Fact]
    public void On_the_second_floor_rafts_carry_him_water_costs_him_and_a_tide_lifts_what_floats()
    {
        const int Kitchen = 1, Cistern = 4;
        using var w = new Keep(play: false);
        w.SetByte("opts", 1);                                   // (START AT: the second floor)
        w.Press(0x2C); w.Frames(100);
        Assert.Equal((1, Kitchen, 32.0), (w.Word("floor"), w.Word("room"), w.Place("wick_z")));

        w.Jump(100, 224);                                       // onto the raft, and it carries him to the table
        Assert.True(w.Place("wick_z") > 32);
        var from = w.Place("wick_x");
        for (var i = 0; i < 600 && w.Raft < 262; i++) w.Frames(1);
        Assert.InRange(w.Place("wick_x") - from, 150, 230);
        w.To(300, 247, 30); w.Jump(320, 345); w.To(373, 352); w.Frames(90);
        Assert.Equal(1, w.Burning);
        Assert.Equal(48, w.Place("wick_z"));

        w.To(320, 335); w.Jump(320, 420);                       // into the water: it takes much of his flame, and he leaps out
        for (var i = 0; i < 60 && w.Word("flame") == 256; i++) w.Frames(1);
        Assert.Equal(256 - 150, w.Word("flame"));
        var top = 0.0;
        for (var i = 0; i < 30; i++) { w.Frames(1); top = Math.Max(top, w.Place("wick_z")); }
        Assert.InRange(top, 60, 100);
        for (var i = 0; i < 100 && w.Word("out") == 0; i++) w.Frames(1);
        w.Frames(200);                                          // out: he wakes on the table, by the fire
        Assert.Equal((0, Kitchen, 48.0), (w.Word("out"), w.Word("room"), w.Place("wick_z")));

        w.Set("wick_x", 480 << 8); w.Set("wick_y", 30 << 8); w.Set("wick_z", 96 << 8);
        w.SetWord("go_to", Cistern); w.Frames(90);
        Assert.Equal(96, w.Place("wick_z"));
        double low = 999, high = -999; int down = 999, up = 0;
        for (var i = 0; i < 1300; i++) { w.Frames(1); low = Math.Min(low, w.Place("water")); high = Math.Max(high, w.Place("water")); down = Math.Min(down, w.RaftTop); up = Math.Max(up, w.RaftTop); }
        Assert.Equal((-8.0, 84.0), (low, high));
        Assert.Equal(18, down);
        Assert.InRange(up, 95, 98);
        Assert.Equal((96.0, 256), (w.Place("wick_z"), w.Word("flame")));     // (he stands above it all)
    }

    [Fact]
    public void On_the_third_floor_bats_want_the_strongest_light_a_bell_sends_them_home_and_planks_give()
    {
        const int Library = 1, Attic = 3, Loft = 4, X = 0, Y = 4, State = 30;
        using var w = new Keep(play: false);
        w.SetByte("opts", 2);
        w.Press(0x2C); w.Frames(100);
        Assert.Equal((2, Library), (w.Word("floor"), w.Word("room")));

        double Bat(int bat, double x, double y) => Math.Sqrt(Math.Pow(w.Place("bats_at", bat * 38 + X) - x, 2) + Math.Pow(w.Place("bats_at", bat * 38 + Y) - y, 2));
        Assert.Equal((0, 0), (w.Word("bats_at", State), w.Word("bats_at", 38 + State)));    // asleep, till he comes near
        w.In(Library, 345, 180);
        w.Frames(300);
        Assert.Equal(1, w.Word("bats_at", 38 + State));
        Assert.InRange(Bat(1, 345, 180), 0, 60);
        Assert.InRange(w.Word("flame"), 100, 215);
        w.Put(326, 312, 128);                                   // a brazier lit: they fly round that, and he is let be
        w.Frames(60);
        Assert.Equal(1, w.Burning);
        w.Put(100, 200, 0);
        w.Frames(200);
        Assert.InRange(Bat(1, 352, 320), 0, 80);
        var flame = w.Word("flame");
        w.Frames(60);
        Assert.True(w.Word("flame") >= flame);

        w.In(Loft, 185, 140);                                   // the bell: a leap at its rope
        w.Frames(200);
        Assert.Equal(1, w.Word("bats_at", State));
        w.Put(256, 236, 0);
        w.Frames(5);
        Assert.Equal(0, w.Word("bell_time"));                   // (out of reach from the floor)
        w.Jump(256, 232);
        Assert.NotEqual(0, w.Word("bell_time"));
        w.Frames(150);
        Assert.Equal((0, 0, 0), (w.Word("bats_at", State), w.Word("bats_at", 38 + State), w.Word("bats_at", 76 + State)));

        w.SetWord("go_to", Attic); w.Frames(90);                // a loose plank carries him a little while, and is back later
        w.Put(128, 256, 97);
        w.Frames(20);
        Assert.Equal(96, w.Place("wick_z"));
        w.Frames(100);
        Assert.InRange(w.Place("wick_z"), 0, 8);
        w.Put(400, 400, 0);
        w.Frames(400);
        w.Put(128, 256, 97);
        w.Frames(20);
        Assert.Equal(96, w.Place("wick_z"));
    }

    [Fact]
    public void On_the_fourth_floor_he_slides_on_the_ice_and_has_a_hold_only_on_what_stands_on_it()
    {
        const int Frost = 1, Cellar = 2;
        using var w = new Keep(play: false);
        w.SetByte("opts", 3);                                   // (START AT: the fourth floor)
        w.Press(0x2C); w.Frames(100);
        Assert.Equal((3, Frost, 1), (w.Word("floor"), w.Word("room"), w.Word("ice_on")));

        w.Put(200, 224, 0); w.Frames(2);
        w.Hold(0, true); w.Frames(4);                           // he gets going but slowly …
        var started = w.Place("wick_x") - 200;
        Assert.InRange(started, 0.5, 4);
        w.Frames(60);
        var at = w.Place("wick_x");
        w.Release(); w.Frames(30);                              // … and goes on when let go
        Assert.InRange(w.Place("wick_x") - at, 30, 90);
        w.Frames(60);
        var still = w.Place("wick_x"); w.Frames(10);
        Assert.Equal(still, w.Place("wick_x"));                 // (but stops in the end)

        w.Put(180, 448, 32); w.Frames(4);                       // on the slab he has a hold
        Assert.Equal(1, w.Word("on_ground"));
        w.Hold(0, true); w.Frames(4);
        Assert.InRange(w.Place("wick_x") - 180, 8, 10);
        w.Release(); w.Frames(1);
        var on = w.Place("wick_x"); w.Frames(10);
        Assert.Equal(on, w.Place("wick_x"));

        w.To(300, 224, 300); w.To(530, 224, 600);               // and the next room is ice too
        Assert.Equal((Cellar, 1), (w.Word("room"), w.Word("ice_on")));
        w.SetWord("go_to", 1);                                  // (on the floor below there is none)
        w.SetByte("opts", 0);
    }

    [Fact]
    public void Every_brazier_of_the_fourth_floor_can_be_reached()
    {
        using var w = new Keep(play: false);
        w.SetByte("opts", 3);
        w.Press(0x2C); w.Frames(100);
        (int Room, int X, int Y, int Z)[] beside = [(1, 215, 448, 32), (1, 448, 110, 0), (2, 448, 140, 0), (2, 96, 436, 32), (3, 448, 400, 0), (3, 96, 370, 0), (3, 430, 110, 0), (4, 96, 402, 0)];
        var lit = 0;
        foreach (var (room, x, y, z) in beside)
        {
            if (w.Word("room") != room) w.In(room, x, y);
            w.Put(x, y, z); w.SetWord("flame", 256); w.Frames(12);
            Assert.True(w.Burning >= ++lit, $"room {room} at {x}, {y}: {w.Burning} lit");
        }
        w.Crate(384, 96); w.Put(412, 124, 56); w.Frames(4);     // and the high one, from the crate at its stone
        w.Jump(412, 60); w.Frames(20);
        Assert.Equal((9, 1), (w.Burning, w.Word("awake")));     // all nine: the floor awakes
    }

    [Fact]
    public void On_the_ice_a_pushed_crate_slides_till_the_stone_stops_it_and_is_a_step_up_to_the_brazier()
    {
        const int Crypt = 4;
        using var w = new Keep(play: false);
        w.SetByte("opts", 3);
        w.Press(0x2C); w.Frames(100);
        w.In(Crypt, 412, 345);
        Assert.Equal((Crypt, 1), (w.Word("room"), w.Word("ice_on")));
        Assert.Equal((384, 256), w.CrateAt());
        w.Hold(3, true);                                        // a push north …
        for (var i = 0; i < 90 && w.CrateAt().Y > 246; i++) w.Frames(1);
        w.Release();
        w.Frames(150);                                          // … and it goes on by itself, to the stone
        Assert.Equal((384, 96), w.CrateAt());
        Assert.True(w.Place("wick_y") > 200);                   // (he did not go with it)

        w.Put(412, 124, 56); w.Frames(4);                       // up on it, and up on the stone
        w.Jump(412, 60); w.Frames(80);
        Assert.Equal(128, w.Place("wick_z"));
        Assert.Equal(1, w.Burning);
    }

    [Fact]
    public void On_the_ice_a_gust_from_the_window_drives_him_before_it()
    {
        const int Gallery = 3;
        using var w = new Keep(play: false);
        w.SetByte("opts", 3);
        w.Press(0x2C); w.Frames(100);
        w.In(Gallery, 120, 288);                                // in the draught's way, nothing between him and the window
        Assert.Equal((Gallery, 1), (w.Word("room"), w.Word("wind_kind")));
        for (var i = 0; i < 900 && w.Word("blown") == 0; i++) { w.SetWord("flame", 256); w.Put(120, 288, 0); w.Frames(1); }
        Assert.NotEqual(0, w.Word("blown"));
        for (var i = 0; i < 40; i++) { w.SetWord("flame", 256); w.Frames(1); }
        Assert.InRange(w.Place("wick_x") - 120, 8, 200);
        Assert.InRange(Math.Abs(w.Place("wick_y") - 288), 0, 1);
    }

    [Fact]
    public void The_beacon_on_the_tower_is_answered_and_then_it_gets_light()
    {
        using var w = new Keep(play: false);
        w.SetByte("opts", 4);
        w.Press(0x2C); w.Frames(100);
        Assert.Equal((4, 1), (w.Word("floor"), w.Word("outdoors")));
        w.Put(192, 320, 0);                                     // between two merlons the storm has him, behind one it has not
        Assert.True(w.Least(340) < 100);
        w.Put(192, 288, 0);
        w.SetWord("flame", 256);
        Assert.Equal(256, w.Least(340));

        w.Put(256, 240, 33); w.Frames(20);
        Assert.Equal((1, 1), (w.Burning, w.Word("awake")));
        w.Frames(400);
        Assert.Equal((0, 0), (w.Word("far_lit"), w.Word("dawn")));                      // nobody answers …
        w.Frames(300);
        Assert.InRange(w.Word("far_lit"), 1, 3);                                        // … and then one does
        w.Frames(1450);
        Assert.Equal((11, 32, 3), (w.Word("far_lit"), w.Word("dawn"), w.Word("end_text")));
        w.Press(0x2C); w.Frames(100);
        Assert.Equal((1, 0, 0), (w.Word("on_title"), w.Word("outdoors"), w.Word("awake")));
        w.SetByte("opts", 0);
        w.Press(0x2C); w.Frames(100);
        Assert.Equal((0, Hall, 0), (w.Word("floor"), w.Word("room"), w.Burning));
    }

    [Fact]
    public void The_operators_code_opens_a_menu_whose_settings_are_kept()
    {
        using var w = new Keep(play: false);
        void Keys(params int[] keys) { foreach (var k in keys) { w.Press(k); w.Frames(3); } }
        const int right = 0x4F, left = 0x50, down = 0x51, up = 0x52, space = 0x2C, esc = 0x29;
        Keys(left, right, left, right, up, up, down);
        Assert.Equal((1, 1), (w.Word("service"), w.Word("on_title")));
        Keys(right);                                            // harder …
        Assert.Equal(new byte[] { 0, 0, 2, 1, 3, 3, 3, 2, 2, 1, 0 }, w.Bytes("opts", 11));
        Keys(down, down, right);                                // … but he never goes out
        Keys(esc);
        Assert.Equal((0, 1, 0), (w.Word("service"), w.Word("on_title"), w.Word("quit")));
        var saved = File.ReadAllBytes(Path.Combine(w.Folder, "wick.cfg"));
        Assert.Equal([.. "WKO1"u8, 0, 1, 2, 1, 3, 3, 3, 2, 2, 1, 0, 0], saved);
        Keys(space); w.Frames(100);
        Assert.Equal((0, Hall), (w.Word("on_title"), w.Word("room")));
        w.In(Well, 224, 288);
        Assert.Equal(256, w.Least(400));
    }

    [Fact]
    public void The_lift_waits_on_a_crate_or_on_his_head()
    {
        using var w = new Keep();
        w.In(Well, 320, 200);
        while (w.LiftTop < 120) w.Frames(1);
        w.Set("wick_y", 128 << 8);
        Assert.Equal(54 + 32, w.Lowest(520));
        Assert.Equal(0, w.Place("wick_z"));
        w.Set("wick_y", 200 << 8);
        Assert.Equal(32, w.Lowest(520));
        while (w.LiftTop < 120) w.Frames(1);
        w.Crate(292, 100);
        Assert.Equal(56 + 32, w.Lowest(520));
    }

    /// <summary>The game started, and a player of it.</summary>
    private sealed class Keep : IDisposable
    {
        private readonly Machine _m = new();
        private readonly Dictionary<string, long> _symbols;
        private readonly string _dir = Directory.CreateTempSubdirectory("wick").FullName;
        private readonly bool[] _held = new bool[4];
        private int _clock;
        public int Late;

        public Keep(bool play = true)
        {
            var root = new DirectoryInfo(AppContext.BaseDirectory);
            while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
            var game = Path.Combine(root.FullName, "HD", "examples", "asm", "wick");
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
            _symbols = M68kAssembler.AssembleFile(Path.Combine(game, "wick.s"), options).Symbols.ToDictionary(s => s.Key, s => (long)s.Value);
            File.Copy(Path.Combine(game, "wick.n68"), Path.Combine(_dir, "wick.n68"));
            _m.LoadRom(SystemRom.Load());
            _m.Host.Mount(_dir);
            _m.Host.BootPath = "wick.n68";
            _m.Reset();
            for (var i = 0; i < 600 && Word("clock") < 60; i++) _m.RunFrame();
            Assert.Equal(1, Word("on_title"));
            if (!play) return;
            _m.Input.KeyDown(0x2C);
            _m.RunFrame(); _m.RunFrame();
            _m.Input.KeyUp(0x2C);
            for (var i = 0; i < 100; i++) _m.RunFrame();
            Assert.Equal((0, Hall), (Word("on_title"), Word("room")));
            Late = 0;
        }

        public void Dispose() { _m.Dispose(); Directory.Delete(_dir, true); }

        private uint At(string name, int offset = 0) => 0x100000 + (uint)_symbols[name] + (uint)offset;
        public int Word(string name, int offset = 0) => (short)_m.Bus.Read16(At(name, offset));
        public double Place(string name, int offset = 0) => (int)_m.Bus.Read32(At(name, offset)) / 256.0;
        public void Put(int x, int y, int z) { Set("wick_x", x << 8); Set("wick_y", y << 8); Set("wick_z", z << 8); Set("speed_z", 0); }
        public string Folder => _dir;
        public byte[] Bytes(string name, int n) => [.. Enumerable.Range(0, n).Select(i => (byte)_m.Bus.Read8(At(name, i)))];
        public int Long(string name) => (int)_m.Bus.Read32(At(name));
        public void Set(string name, int value, int offset = 0) => _m.Bus.Write32(At(name, offset), (uint)value);
        public void SetWord(string name, int value, int offset = 0) => _m.Bus.Write16(At(name, offset), (ushort)value);
        public int Burning => System.Numerics.BitOperations.PopCount(_m.Bus.Read32(At("burning")));
        public void SetByte(string name, int value) => _m.Bus.Write8(At(name), (byte)value);
        public int Raft => (short)_m.Bus.Read16(_m.Bus.Read32(At("rafts")));
        public int RaftTop => (short)_m.Bus.Read16(_m.Bus.Read32(At("rafts")) + 10);
        public int LiftTop => _m.Bus.Read16(_m.Bus.Read32(At("lift_box")) + 10);

        public void Frames(int n)
        {
            for (; n > 0; n--)
            {
                _m.RunFrame();
                if (Word("clock") == _clock && Word("fade") == 0) Late++;
                _clock = Word("clock");
            }
        }

        /// <summary>Walks there with the arrows, until he is there, in another room, or it takes too long.</summary>
        public void To(double x, double y, int most = 400)
        {
            var room = Word("room");
            for (var i = 0; i < most && Word("room") == room; i++)
            {
                if (Math.Abs(x - Place("wick_x")) < 2.5 && Math.Abs(y - Place("wick_y")) < 2.5) break;
                Steer(x, y);
                Frames(1);
            }
            Release();
            if (Word("room") != room) Frames(30);
        }

        public void Press(int key) { _m.Input.KeyDown(key); Frames(3); _m.Input.KeyUp(key); }

        public void Jump(double x, double y)
        {
            _m.Input.KeyDown(0x2C);
            Frames(3);
            _m.Input.KeyUp(0x2C);
            for (var i = 0; i < 70; i++)
            {
                Steer(x, y);
                Frames(1);
                if (Word("on_ground") != 0) break;
            }
            Release();
        }

        private void Steer(double x, double y)
        {
            double dx = x - Place("wick_x"), dy = y - Place("wick_y");
            Hold(0, dx > 2); Hold(1, dx < -2); Hold(2, dy > 2); Hold(3, dy < -2);
        }

        public void Release() { for (var i = 0; i < 4; i++) Hold(i, false); }

        public void Hold(int arrow, bool on)
        {
            if (_held[arrow] == on) return;
            _held[arrow] = on;
            if (on) _m.Input.KeyDown(0x4F + arrow); else _m.Input.KeyUp(0x4F + arrow);
        }

        /// <summary>A room as it is when he comes in, he at a place in it, his flame full.</summary>
        public void In(int room, int x, int y)
        {
            SetWord("go_to", room);
            for (var i = 0; i < 90; i++) _m.RunFrame();
            Set("wick_x", x << 8); Set("wick_y", y << 8); Set("wick_z", 0);
            SetWord("flame", 256);
            Frames(1);
        }

        /// <summary>The room's first crate put somewhere: its box (what can be pushed has 1 in its flags), and its object.</summary>
        public void Crate(int x, int y)
        {
            var box = At("boxes");
            while (_m.Bus.Read16(box + 16) != 1) box += 20;
            _m.Bus.Write16(box, (ushort)x); _m.Bus.Write16(box + 2, (ushort)y);
            _m.Bus.Write16(box + 6, (ushort)(x + 56)); _m.Bus.Write16(box + 8, (ushort)(y + 56));
            var crate = _m.Bus.Read32(box + 12);
            _m.Bus.Write32(crate + 4, (uint)x << 8); _m.Bus.Write32(crate + 8, (uint)y << 8); _m.Bus.Write16(crate + 20, 1);
        }

        /// <summary>Where the room's first crate is: its box's corner.</summary>
        public (int X, int Y) CrateAt()
        {
            var box = At("boxes");
            while (_m.Bus.Read16(box + 16) != 1) box += 20;
            return (_m.Bus.Read16(box), _m.Bus.Read16(box + 2));
        }

        public int Least(int frames) { var least = 256; for (; frames > 0; frames--) { Frames(1); least = Math.Min(least, Word("flame")); } return least; }
        public int Lowest(int frames) { var low = 999; for (; frames > 0; frames--) { Frames(1); low = Math.Min(low, LiftTop); } return low; }
    }
}
