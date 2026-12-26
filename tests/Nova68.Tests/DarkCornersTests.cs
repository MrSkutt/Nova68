using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Dark Corners (HD/examples/asm/darkcorners): the bunker seen from above, its walls rising round you, dark
/// but where the torch shines; the creatures that move only in the dark, and the one that listens; the stairs between
/// the bunker's three floors; the batteries, the card and the way out; the logs that tell what happened.</summary>
[Collection(nameof(CpuCollection))]
public class DarkCornersTests
{
    // its variables, as its source has them (offsets in its BSS, which frame begins)
    private static readonly IReadOnlyDictionary<string, long> Symbols = Assembled();
    private static readonly uint Frame = At("frame"), Px = At("px"), Py = At("py"), Pdir = At("pdir"), State = At("state"),
        Battery = At("battery"), TorchOn = At("torch_on"), Health = At("health"), HasKey = At("has_key"), Ammo = At("ammo"),
        Creatures = At("creature_list"), Grid = At("grid"), FloorNo = At("floor_no");
    private static readonly uint CrSize = (uint)Symbols["CR_SIZE"], CrOn = (uint)Symbols["CR_ON"], CrHp = (uint)Symbols["CR_HP"],
        CrKind = (uint)Symbols["CR_KIND"], CrHeard = (uint)Symbols["CR_HEARD"];

    private static uint At(string name) => (uint)(Symbols[name] - Symbols["frame"]);

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static IReadOnlyDictionary<string, long> Assembled()
    {
        var options = new Nova68.Assembler.AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "examples", "asm", "darkcorners", "darkcorners.s"), options).Symbols;
    }

    private const int Play = 1, Out = 3;
    private const int Cell = 16, PadX = 12, PadY = 11;

    private sealed class Game : IDisposable
    {
        private readonly string _dir = Directory.CreateTempSubdirectory("darkcorners").FullName;
        public string Dir => _dir;
        public readonly Machine M = new();
        private readonly uint _bss;
        public uint Bss => _bss;

        public Game()
        {
            var file = Path.Combine(_dir, "darkcorners.n68");
            File.Copy(Path.Combine(Root(), "HD", "examples", "asm", "darkcorners", "darkcorners.n68"), file);
            var program = File.ReadAllBytes(file);
            _bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = "darkcorners.n68";
            M.Reset();
            Frames(60);
        }

        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Tap(int key) { M.Input.KeyDown(key); Frames(2); M.Input.KeyUp(key); Frames(3); }
        // Space on the title, and on until the game is played (its floors drawn, soon enough)
        public void Start()
        {
            SetL(At("play_t"), 0);
            Tap(0x2C);
            var n = 0;
            while (L(At("play_t")) == 0 && n < 100) { Frames(1); n++; }
            Assert.InRange(n, 0, 6);
            Frames(2);
        }

        public int S(uint at) => (short)M.Bus.Read16(_bss + at);
        public int L(uint at) => (int)M.Bus.Read32(_bss + at);
        public void SetS(uint at, int v) => M.Bus.Write16(_bss + at, (ushort)v);
        public void SetL(uint at, int v) => M.Bus.Write32(_bss + at, (uint)v);

        // you at a cell of the map (its middle), facing so (65536ths of a turn, clockwise from the right)
        public void Put(int col, int row, int dir)
        {
            SetL(Px, ((PadX + col) * Cell + Cell / 2) * 256);
            SetL(Py, ((PadY + row) * Cell + Cell / 2) * 256);
            SetS(Pdir, dir);
        }

        // onto the stairs in a cell of the map, from the cell above it, and off them on the next floor
        public void Stairs(int col, int row)
        {
            Put(col, row - 1, 0);
            Frames(3);
            Put(col, row, 0);
            Frames(45);
        }

        // the screen's pixel's palette index, in the bitmap shown
        public int Pixel(int x, int y) => M.Bus.Ram[(int)(M.Bus.Read32(0xFF010004) + y * 320 + x)];

        public void Dispose()
        {
            M.Dispose();
            Directory.Delete(_dir, true);
        }
    }

    [Fact]
    public void You_walk_the_bunker_in_the_dark_the_torch_lighting_the_way_you_face_and_the_walls_stop_you()
    {
        using var g = new Game();
        Assert.Equal(0, g.S(State));                                // the title
        g.Start();
        Assert.Equal(Play, g.S(State));
        Assert.Equal(PadX + 32, g.L(Px) / 256 / Cell);              // in the cell
        g.Put(28, 22, 32768);                                       // outside its door
        g.Frames(2);
        var x0 = g.L(Px);
        var f0 = g.L(Frame);
        var m0 = g.M.System.Frame;
        g.M.Input.KeyDown(0x50);                                    // left, across the hall
        g.Frames(60);
        g.M.Input.KeyUp(0x50);
        Assert.InRange((x0 - g.L(Px)) / 256, 60, 75);               // about 1.2 pixels a frame
        Assert.True(g.L(Frame) - f0 >= 59, $"it keeps up: {g.L(Frame) - f0} of {g.M.System.Frame - m0} frames");
        g.M.Input.KeyDown(0x50);                                    // on, through the door, to the store room's wall
        g.Frames(400);
        g.M.Input.KeyUp(0x50);
        Assert.InRange(g.L(Px) / 256, (PadX + 14) * Cell + 5, (PadX + 14) * Cell + 6);
        // the torch: bright the way you face (its lowest shades, 0–63), dark behind you (the darkest, 192 on)
        g.Put(31, 18, 32768);                                       // facing left, across the hall
        g.Frames(4);
        Assert.InRange(g.Pixel(130, 90), 0, 63);
        Assert.InRange(g.Pixel(230, 90), 192, 255);
        g.Put(31, 18, 0);                                           // and turned round
        g.Frames(4);
        Assert.InRange(g.Pixel(230, 90), 0, 63);
        Assert.InRange(g.Pixel(90, 90), 192, 255);
        g.SetS(TorchOn, 0);                                         // the torch off: dark both ways
        g.Frames(4);
        Assert.InRange(g.Pixel(230, 90), 192, 255);
    }

    [Fact]
    public void A_creature_comes_for_you_in_the_dark_and_stands_still_in_your_light()
    {
        using var g = new Game();
        g.Start();
        int Cx() => g.L(Creatures) / 256;                           // the first creature: the study's (16, 3)
        Assert.Equal((PadX + 16) * Cell + Cell / 2, Cx());
        g.Put(19, 3, 0);                                            // three cells right of it, the torch away from it
        g.Frames(40);
        Assert.True(Cx() > (PadX + 16) * Cell + Cell / 2 + 10, $"it came: {Cx()}");
        g.Put(19, 3, 32768);                                        // the torch on it: it stands
        g.Frames(4);
        var held = g.L(Creatures);
        g.Frames(60);
        Assert.Equal(held, g.L(Creatures));
        g.SetS(TorchOn, 0);                                         // off: it comes, and hurts you
        g.Frames(120);
        Assert.Equal(2, g.S(Health));
    }

    [Fact]
    public void A_battery_fills_the_torch_and_the_way_out_opens_only_with_the_card()
    {
        using var g = new Game();
        g.Start();
        g.SetS(Battery, 300);
        g.Put(27, 3, 0);                                            // on the kitchen's battery
        g.Frames(3);
        Assert.InRange(g.S(Battery), 795, 800);
        g.Stairs(37, 23);                                           // the card: on level 1, in the children's room
        g.Put(25, 4, 0);
        g.Frames(3);
        Assert.Equal(1, g.S(HasKey));
        g.SetS(HasKey, 0);
        g.Stairs(37, 23);
        g.Stairs(37, 2);
        g.Put(3, 22, 0);                                            // the hatch on level 3, no card
        g.Frames(10);
        Assert.Equal(Play, g.S(State));
        g.SetS(HasKey, 1);
        g.Put(4, 22, 0);
        g.Frames(3);
        g.Put(3, 22, 0);                                            // with it: out
        g.Frames(10);
        Assert.Equal(Out, g.S(State));
    }

    [Fact]
    public void A_controllers_left_stick_walks_any_way_as_far_as_it_is_pushed_and_the_right_aims_the_torch_where_it_stays()
    {
        using var g = new Game();
        g.Start();
        g.Put(31, 18, 0);
        g.Frames(2);
        var x0 = g.L(Px);
        g.M.Input.SetPad(0, true, leftX: 30000);                     // pushed all the way right
        g.Frames(30);
        var full = g.L(Px) - x0;
        Assert.InRange(full / 256, 33, 37);
        g.Put(31, 18, 0);
        g.Frames(2);
        x0 = g.L(Px);
        var y0 = g.L(Py);
        g.M.Input.SetPad(0, true, leftX: 10000, leftY: 10000);       // a little, down and right: slowly
        g.Frames(30);
        Assert.InRange((g.L(Px) - x0) / 256, 4, 9);
        Assert.InRange((g.L(Py) - y0) / 256, 4, 9);
        g.M.Input.SetPad(0, true, rightY: 30000);                    // the right stick: the torch down
        g.Frames(3);
        Assert.InRange(g.S(Pdir), 16000, 16800);
        g.M.Input.SetPad(0, true, leftX: -30000);                    // let go, walking left: it stays down
        g.Frames(30);
        Assert.InRange(g.S(Pdir), 16000, 16800);
        g.M.Input.SetPad(0, true);
        g.M.Input.KeyDown(0x50);                                     // the keyboard: it turns the way you go
        g.Frames(30);
        g.M.Input.KeyUp(0x50);
        Assert.InRange(g.S(Pdir) & 0xFFFF, 32000, 33536);
    }

    [Fact]
    public void A_door_opens_as_you_walk_into_it_and_E_facing_it_shuts_it()
    {
        using var g = new Game();
        g.Start();
        const int door = (PadY + 22) * 64 + PadX + 23;              // the hall's door to the store room
        int Door() => g.M.Bus.Read8(g.Bss + Grid + door);
        Assert.Equal(0x82, Door());                                  // shut: a wall of a door's kind
        g.Put(25, 22, 32768);
        g.M.Input.KeyDown(0x50);                                     // walking into it
        g.Frames(30);
        g.M.Input.KeyUp(0x50);
        Assert.Equal(9, Door());                                     // open: the doorway (FT_DOORWAY)
        g.Put(24, 22, 32768);                                        // before it, facing it: E shuts it
        g.Frames(2);
        g.Tap(0x08);
        Assert.Equal(0x82, Door());
        g.Tap(0x08);                                                 // and opens it again
        Assert.Equal(9, Door());
    }

    [Fact]
    public void The_lights_edges_are_soft_its_cells_dithered_between_their_corners()
    {
        using var g = new Game();
        g.Start();
        g.Put(31, 18, 32768);
        g.Frames(4);
        var mixed = 0;                                               // 4 × 4 cells of the screen with pixels of two
        for (var cy = 0; cy < 45; cy++)                              // shades or more (one shade a cell before)
            for (var cx = 0; cx < 80; cx++)
            {
                var shades = new HashSet<int>();
                for (var y = 0; y < 4; y++)
                    for (var x = 0; x < 4; x++)
                        shades.Add(g.Pixel(cx * 4 + x, cy * 4 + y) >> 6);
                if (shades.Count > 1) mixed++;
            }
        Assert.True(mixed > 100, $"{mixed} cells mixed");
    }

    [Fact]
    public void Two_shots_kill_a_creature_in_the_line_of_the_torch_and_boxes_of_bullets_lie_about()
    {
        using var g = new Game();
        g.Start();
        Assert.Equal(6, g.S(Ammo));
        g.Put(19, 3, 32768);                                         // the study's creature three cells to your left,
        g.SetL(Creatures, ((PadX + 16) * Cell + Cell / 2) * 256);
        g.SetL(Creatures + 4, ((PadY + 3) * Cell + Cell / 2) * 256);
        g.Frames(30);                                                // the torch on it (it stands)
        int Hp() => g.S(Creatures + CrHp);
        int On() => g.S(Creatures + CrOn);
        Assert.Equal(2, Hp());
        g.Tap(0x2C);                                                 // a shot
        Assert.Equal(5, g.S(Ammo));
        Assert.Equal(1, Hp());
        g.Frames(20);
        g.Tap(0x2C);                                                 // the second: dead
        Assert.Equal(4, g.S(Ammo));
        Assert.Equal(0, On());
        g.Frames(20);
        g.Tap(0x2C);                                                 // nothing there: a shot gone into the wall
        Assert.Equal(3, g.S(Ammo));
        g.Put(13, 6, 0);                                             // the study's box of bullets
        g.Frames(3);
        Assert.Equal(9, g.S(Ammo));
        g.SetS(Ammo, 0);                                             // none left: a click, nothing more
        g.Frames(20);
        g.Tap(0x2C);
        Assert.Equal(0, g.S(Ammo));
    }

    [Fact]
    public void A_secret_code_on_the_title_opens_the_operators_menu_whose_settings_are_kept_and_played()
    {
        using var g = new Game();
        var cfg = Path.Combine(g.Dir, "darkcorners.cfg");
        Assert.False(File.Exists(cfg));
        foreach (var key in new[] { 0x50, 0x4F, 0x50, 0x4F, 0x52, 0x52, 0x51 }) g.Tap(key);   // ← → ← → ↑ ↑ ↓
        foreach (var key in new[] { 0x51, 0x51, 0x51, 0x51 }) g.Tap(key);                   // down to LIVES
        g.Tap(0x50);                                                 // 3, 2, 1, and no fewer
        g.Tap(0x50);
        g.Tap(0x50);
        g.Tap(0x51);                                                 // BATTERY: it never runs down
        g.Tap(0x50);
        g.Tap(0x50);
        g.Tap(0x50);
        g.Tap(0x29);                                                 // Esc: kept
        var kept = File.ReadAllBytes(cfg);
        Assert.Equal(0x44434F31u, BinaryPrimitives.ReadUInt32BigEndian(kept));   // "DCO1"
        Assert.Equal([2, 1, 1, 1, 0, 0, 2, 1, 1, 3, 1, 1, 0], kept[4..17]);
        Assert.Equal(0, g.S(State));                                 // the title again
        g.Start();
        Assert.Equal(1, g.S(Health));                                // one life
        g.Frames(600);
        Assert.Equal(1000, g.S(Battery));                            // and the battery as full as it was
    }

    [Fact]
    public void Stairs_lead_to_the_same_place_a_floor_up_or_down_and_each_floor_is_as_you_left_it()
    {
        using var g = new Game();
        g.Start();
        Assert.Equal(1, g.S(FloorNo));                               // the ground floor
        const int door = (PadY + 22) * 64 + PadX + 23;
        g.Put(24, 22, 32768);                                        // the store room's door opened
        g.Frames(2);
        g.Tap(0x08);
        Assert.Equal(9, g.M.Bus.Read8(g.Bss + Grid + (uint)door));
        g.SetS(Creatures + CrOn, 0);                                 // the study's creature dead
        g.Put(35, 23, 0);                                            // walking onto the stairs up
        g.Frames(2);
        g.M.Input.KeyDown(0x4F);
        g.Frames(30);
        Assert.Equal(1, g.S(FloorNo));                               // on them, the dark closing
        g.M.Input.KeyUp(0x4F);
        g.Frames(40);
        Assert.Equal(2, g.S(FloorNo));                               // level 1, at the same place …
        Assert.Equal(PadX + 37, g.L(Px) / 256 / Cell);
        Assert.Equal(PadY + 23, g.L(Py) / 256 / Cell);
        g.Frames(60);
        Assert.Equal(2, g.S(FloorNo));                               // … and standing on them you stay there
        Assert.NotEqual(9, g.M.Bus.Read8(g.Bss + Grid + (uint)door));
        Assert.Equal(1, g.S(Creatures + CrOn));                      // (its own creatures)
        g.Stairs(37, 23);                                            // off them and on again: down
        Assert.Equal(1, g.S(FloorNo));
        Assert.Equal(9, g.M.Bus.Read8(g.Bss + Grid + (uint)door));   // the door open, the creature dead yet
        Assert.Equal(0, g.S(Creatures + CrOn));
        g.Stairs(37, 2);                                             // the others: down to level 3
        Assert.Equal(0, g.S(FloorNo));
    }

    [Fact]
    public void Every_floor_keeps_up_sixty_frames_a_second_where_there_are_most_walls()
    {
        using var g = new Game();
        g.Start();
        void KeepsUp(int col, int row)
        {
            g.Put(col, row, 0);
            g.Frames(3);
            g.SetS(Health, 3);
            var f = g.L(Frame);
            g.Frames(30);
            Assert.True(g.L(Frame) - f >= 29, $"floor {g.S(FloorNo)}, {col},{row}: {g.L(Frame) - f} of 30");
        }
        KeepsUp(29, 5);
        KeepsUp(31, 15);
        KeepsUp(8, 15);                                              // among the tanks, all their lamps in sight
        KeepsUp(5, 18);
        g.Stairs(37, 23);
        KeepsUp(3, 19);
        KeepsUp(5, 13);
        g.Stairs(37, 23);
        g.Stairs(37, 2);
        KeepsUp(21, 5);                                              // between the store's racks
        KeepsUp(27, 5);
        KeepsUp(8, 3);                                               // in the ship
    }

    [Fact]
    public void The_listener_on_level_3_does_not_mind_the_light_but_comes_to_what_it_hears_and_not_to_one_who_creeps()
    {
        using var g = new Game();
        g.Start();
        g.Stairs(37, 2);
        var at = Enumerable.Range(0, 8).Select(i => Creatures + (uint)i * CrSize).Single(c => g.S(c + CrKind) == 1);
        Assert.Equal(4, g.S(at + CrHp));                             // twice as many shots
        void Place(int col, int row)
        {
            g.SetL(at, ((PadX + col) * Cell + Cell / 2) * 256);
            g.SetL(at + 4, ((PadY + row) * Cell + Cell / 2) * 256);
            g.SetS(at + CrHeard, 0);
        }
        int Col() => g.L(at) / 256 - PadX * Cell;
        Place(26, 18);                                               // the vault: it to the right, you to the left
        g.Put(16, 18, 32768);
        g.Frames(2);
        g.M.Input.KeyDown(0xE1);                                     // creeping (Shift) towards it: not a sound
        g.M.Input.KeyDown(0x4F);
        g.Frames(60);
        g.M.Input.KeyUp(0xE1);
        Assert.Equal(0, g.S(at + CrHeard));
        g.M.Input.KeyUp(0x4F);
        g.M.Input.SetPad(0, true, leftX: 10000);                     // so with the stick pushed a little
        g.Frames(40);
        Assert.Equal(0, g.S(at + CrHeard));
        g.M.Input.SetPad(0, true);
        Place(22, 18);
        g.Put(18, 18, 0);                                            // the torch on it, walking away: it hears, and comes
        g.M.Input.KeyDown(0x50);
        g.Frames(20);
        g.M.Input.KeyUp(0x50);
        Assert.True(g.S(at + CrHeard) > 0, "it heard you");
        var x = Col();
        g.Put(18, 18, 0);
        g.Frames(20);
        Assert.True(Col() < x - 10, $"in the light too: from {x} to {Col()}");
        Place(27, 5);                                                // a shot: heard far off, behind walls and doors
        g.Put(20, 18, 0);
        g.Frames(40);
        Assert.Equal(0, g.S(at + CrHeard));
        const uint wine = (PadY + 10) * 64 + PadX + 22;              // (the store's door open)
        g.M.Bus.Write8(g.Bss + Grid + wine, 9);
        g.Tap(0x2C);
        Assert.True(g.S(at + CrHeard) > 0, "it heard the shot");
    }

    [Fact]
    public void A_creatures_steps_are_heard_from_the_side_it_is_on()
    {
        using var g = new Game();
        foreach (var still in new[] { "OPT_HEART", "OPT_HUM" })       // (only them)
            g.M.Bus.Write8(g.Bss + At("opts") + (uint)Symbols[still], 0);
        g.Start();
        for (var i = 0u; i < 8; i++) g.SetS(Creatures + i * CrSize + CrOn, 0);
        (double Left, double Right) Heard(int from)
        {
            g.Put(15, 3, 0);                                         // the study; the torch off, so it comes
            g.SetS(TorchOn, 0);
            g.SetS(Creatures + CrOn, 1);
            g.SetS(Creatures + (uint)Symbols["CR_SEEN"], 1);         // (it has screamed)
            g.SetL(Creatures, ((PadX + from) * Cell + Cell / 2) * 256);
            g.SetL(Creatures + 4, ((PadY + 3) * Cell + Cell / 2) * 256);
            double left = 0, right = 0;
            for (var i = 0; i < 20; i++)
            {
                g.Frames(1);
                var samples = g.M.Audio.FrameSamples;
                for (var k = 0; k + 1 < samples.Length; k += 2) { left += Math.Abs(samples[k]); right += Math.Abs(samples[k + 1]); }
            }
            return (left, right);
        }
        g.Frames(400);
        double quiet = 0;
        foreach (var x in g.M.Audio.FrameSamples) quiet = Math.Max(quiet, Math.Abs(x));
        Assert.True(quiet < 0.001, $"quiet before: {quiet}");
        var (l, r) = Heard(18);
        Assert.True(r > 0.1 && r > l * 1.2, $"to your right: {l:F2} left, {r:F2} right");
        g.SetS(Creatures + CrOn, 0);
        g.Frames(400);
        (l, r) = Heard(12);
        Assert.True(l > 0.1 && l > r * 1.2, $"to your left: {l:F2} left, {r:F2} right");
    }

    [Fact]
    public void In_a_locker_or_under_a_bunk_the_creatures_do_not_find_you_unless_one_saw_you_hide()
    {
        using var g = new Game();
        g.Start();
        uint hidden = At("hidden"), saw = (uint)Symbols["CR_SAW"], on = CrOn;
        void Creature(int col, int row)
        {
            g.SetL(Creatures, ((PadX + col) * Cell + Cell / 2) * 256);
            g.SetL(Creatures + 4, ((PadY + row) * Cell + Cell / 2) * 256);
            g.SetS(Creatures + (uint)Symbols["CR_BACK"], 0);
        }
        int Far() => Math.Max(Math.Abs(g.L(Creatures) - g.L(Px)), Math.Abs(g.L(Creatures + 4) - g.L(Py))) / 256;
        for (var i = 1u; i < 8; i++) g.SetS(Creatures + i * CrSize + on, 0);
        g.SetS(TorchOn, 0);
        Creature(12, 5);                                             // the study: it far across the room, hunting
        g.Put(18, 1, 0);                                             // you before the locker in its corner
        g.Frames(2);
        g.Tap(0x08);                                                 // E: in
        Assert.Equal(1, g.S(hidden));
        Assert.Equal(0, g.S(Creatures + saw));
        var x = g.L(Px);
        g.M.Input.KeyDown(0x50);                                     // (you do not walk from there)
        g.Frames(150);
        g.M.Input.KeyUp(0x50);
        Assert.Equal(x, g.L(Px));
        Assert.InRange(Far(), 0, 40);                                // it looks for you there …
        g.Frames(400);
        Assert.Equal(3, g.S(Health));                                // … does not find you, and goes
        Assert.InRange(Far(), 48, 400);
        g.Tap(0x08);                                                 // E: out
        Assert.Equal(0, g.S(hidden));
        Creature(16, 2);                                             // so near that it sees you hide: it drags you out
        g.Put(18, 1, 0);
        g.Frames(2);
        g.Tap(0x08);
        Assert.Equal(1, g.S(hidden));
        Assert.Equal(1, g.S(Creatures + saw));
        g.Frames(120);
        Assert.Equal(0, g.S(hidden));
        Assert.Equal(2, g.S(Health));
        g.Stairs(37, 23);                                            // level 1: under a bunk, which no one
        g.Put(14, 13, 32768);                                        // walks through
        g.M.Input.KeyDown(0x50);
        g.Frames(60);
        g.M.Input.KeyUp(0x50);
        Assert.Equal(PadX + 13, g.L(Px) / 256 / Cell);
        g.Tap(0x08);
        Assert.Equal(1, g.S(hidden));
        g.Tap(0x08);
        Assert.Equal(0, g.S(hidden));
    }

    [Fact]
    public void A_bottle_thrown_smashes_where_it_lands_and_the_listener_goes_there()
    {
        using var g = new Game();
        g.Start();
        uint bottles = At("bottles"), flying = At("bottle_t");
        g.Stairs(37, 2);
        var at = Enumerable.Range(0, 8).Select(i => Creatures + (uint)i * CrSize).Single(c => g.S(c + CrKind) == 1);
        void Place(int col, int row)
        {
            g.SetL(at, ((PadX + col) * Cell + Cell / 2) * 256);
            g.SetL(at + 4, ((PadY + row) * Cell + Cell / 2) * 256);
            g.SetS(at + CrHeard, 0);
        }
        Assert.Equal(2, g.S(bottles));
        Place(20, 21);                                               // the vault: it nearer you than where the bottle falls
        g.Put(16, 18, 0);
        g.Frames(2);
        g.Tap(0x14);                                                 // Q: right, along the vault
        Assert.Equal(1, g.S(bottles));
        Assert.True(g.S(flying) > 0);
        Assert.Equal(0, g.S(at + CrHeard));                          // (nothing heard until it lands)
        g.Frames(60);
        Assert.Equal(0, g.S(flying));
        Assert.True(g.S(at + CrHeard) > 0, "it heard the glass");
        g.Frames(130);
        Assert.InRange(g.L(at) / 256 / Cell - PadX, 24, 27);         // there, and not by you
        Assert.InRange(g.L(at + 4) / 256 / Cell - PadY, 17, 19);
        g.Put(15, 16, 32768);                                        // at a wall: it does not go through
        g.Frames(2);
        g.M.Input.SetPad(0, true, buttons: 4);                       // X on a controller
        g.Frames(3);
        g.M.Input.SetPad(0, true);
        g.Frames(30);
        Assert.Equal(0, g.S(bottles));
        Assert.InRange(g.L(At("bottle_x")) / 256 / Cell - PadX, 14, 15);
        g.Tap(0x14);                                                 // none left
        Assert.Equal(0, g.S(flying));
        g.Put(24, 9, 0);                                             // one on the store's floor
        g.Frames(3);
        Assert.Equal(1, g.S(bottles));
    }

    [Fact]
    public void Ten_logs_lie_about_and_all_waits_while_you_read_one_and_you_can_read_them_again()
    {
        using var g = new Game();
        g.Start();
        uint played = At("play_t"), found = At("logs_found"), last = At("log_last");
        g.Put(28, 20, 0);
        g.Frames(2);
        void Read(int n)
        {
            Assert.Equal(n, g.S(last));
            var t = g.L(played);
            g.Frames(20);
            Assert.Equal(t, g.L(played));                            // all waits
            Assert.Equal(53, g.Pixel(4, 90));                        // its frame (C_GREEN), and no word over it
            for (var y = 5; y < 175; y++)
                for (var x = 304; x < 315; x++) Assert.True(g.Pixel(x, y) == 54, $"log {n} too wide at {x},{y}");
        }
        var floors = new[] { new[] { (28, 21), (17, 6), (8, 23) }, new[] { (20, 13), (28, 2), (37, 8) }, new[] { (33, 5), (15, 20), (6, 23), (6, 5) } };   // (the last in the ship)
        var log = 0;
        for (var f = 0; f < 3; f++)
        {
            if (f == 1) g.Stairs(37, 23);                            // up to level 1 …
            if (f == 2) { g.Stairs(37, 23); g.Stairs(37, 2); }       // … and down to level 3
            foreach (var (col, row) in floors[f])
            {
                g.SetS(Health, 3);
                g.Put(col, row, 0);
                g.Frames(4);
                Read(++log);
                Assert.Equal((1 << log) - 1, g.S(found));
                g.Tap(0x08);                                         // E: on
                var t = g.L(played);
                g.Frames(5);
                Assert.True(g.L(played) > t);
            }
        }
        g.Tap(0x2B);                                                 // Tab: the last one again, all of them there to turn to
        Read(10);
        g.Tap(0x4F);
        Read(1);
        g.Tap(0x50);
        g.Tap(0x50);
        Read(9);
        g.Tap(0x29);                                                 // Esc closes it, and not the game
        Assert.Equal(Play, g.S(State));
        g.M.Input.SetPad(0, true, buttons: 8);                       // Y on a controller
        g.Frames(3);
        g.M.Input.SetPad(0, true);
        Read(9);
    }

    [Fact]
    public void W_A_S_and_D_walk_and_do_nothing_else()
    {
        using var g = new Game();                                    // (a program sees the keyboard as a controller too, A as
        g.Start();                                                   // its X and S as its Y, unless it says no)
        g.Put(28, 17, 0);
        g.Frames(2);
        foreach (var (key, dx, dy) in new[] { (0x04, -1, 0), (0x16, 0, 1), (0x07, 1, 0), (0x1A, 0, -1) })
        {
            int x = g.L(Px), y = g.L(Py);
            g.M.Input.KeyDown(key);
            g.Frames(20);
            g.M.Input.KeyUp(key);
            g.Frames(2);
            Assert.Equal(dx, Math.Sign((g.L(Px) - x) / 256));
            Assert.Equal(dy, Math.Sign((g.L(Py) - y) / 256));
            Assert.Equal(2, g.S(At("bottles")));
            Assert.Equal(Play, g.S(State));
        }
    }

    [Fact]
    public void The_tanks_shine_in_the_dark_and_show_what_is_near_them_but_not_through_the_walls()
    {
        using var g = new Game();
        g.Start();
        uint lights = At("lgrid");
        int Light(int x, int y) => g.M.Bus.Read8(g.Bss + lights + (uint)(y / 4 * 81 + x / 4));
        g.Put(8, 19, 0);                                             // the tank hall, the torch off
        g.SetS(TorchOn, 0);
        g.Frames(4);
        int tx = 160 + (3 - 8) * Cell, ty = 90 + (17 - 19) * Cell;   // the tank in (3, 17)
        Assert.Equal(0, Light(tx, ty));
        Assert.InRange(Light(tx - 20, ty), 1, 2);
        Assert.Equal(3, Light(tx - 40, ty));
        Assert.Equal(3, Light(160 + (6 - 8) * Cell, 90 + (20 - 19) * Cell + 60));
        g.Put(14, 9, 0);                                             // the corridor over it: a wall between, nothing seen
        g.Frames(4);
        Assert.Equal(3, Light(160 + (10 - 14) * Cell, 90 + (14 - 9) * Cell));
    }

    [Fact]
    public void The_mouse_and_the_right_stick_each_aim_the_torch_from_the_frame_they_are_moved()
    {
        using var g = new Game();
        g.Start();
        g.Put(31, 17, 0);
        g.Frames(2);
        g.M.Input.SetPad(0, true, rightY: 30000);                    // from the start: the stick, down
        g.Frames(2);
        Assert.InRange(g.S(Pdir), 16000, 16800);
        g.M.Input.SetPad(0, true);
        g.M.Input.MouseMove(300, 90);                                // the mouse to the right: right, at once
        g.Frames(2);
        Assert.InRange(g.S(Pdir), -400, 400);
        g.M.Input.SetPad(0, true, rightX: -30000);                   // the stick again, left: at once, not in four seconds
        g.Frames(2);
        Assert.InRange(g.S(Pdir) & 0xFFFF, 32300, 33200);
        g.M.Input.SetPad(0, true);
        g.M.Input.MouseMove(301, 91);                                // a nudge of the table: nothing
        g.Frames(5);
        Assert.InRange(g.S(Pdir) & 0xFFFF, 32300, 33200);
        g.M.Input.MouseMove(160, 170);                               // moved: down
        g.Frames(2);
        Assert.InRange(g.S(Pdir), 16000, 16800);
        g.M.Input.SetPad(0, true, leftX: -30000);                    // and the left stick alone: the way you go
        g.Frames(30);
        Assert.InRange(g.S(Pdir) & 0xFFFF, 32300, 33200);
    }

    [Fact]
    public void A_tank_shot_to_pieces_goes_dark_what_slept_in_it_wakes_and_the_others_come_to_drink()
    {
        using var g = new Game();
        g.Start();
        uint lamps = At("lamp_n"), asleep = (uint)Symbols["CR_ASLEEP"];
        var tank = Grid + (uint)((PadY + 17) * 64 + PadX + 10);
        for (var i = 0u; i < 8; i++) g.SetS(Creatures + i * CrSize + CrOn, 0);
        void Creature(uint i, int col, int row)
        {
            g.SetL(Creatures + i * CrSize, ((PadX + col) * Cell + Cell / 2) * 256);
            g.SetL(Creatures + i * CrSize + 4, ((PadY + row) * Cell + Cell / 2) * 256);
            g.SetS(Creatures + i * CrSize + CrOn, 1);
        }
        Creature(0, 12, 17);                                         // one behind the tank: the tank takes the shot
        Creature(1, 2, 23);                                          // and one far across the hall
        g.Put(8, 17, 0);
        g.Frames(30);
        g.Put(8, 17, 0);
        Creature(0, 12, 17);
        var lit = g.S(lamps);
        Assert.Equal((int)Symbols["FT_TANK"], g.M.Bus.Read8(g.Bss + tank));
        g.Tap(0x2C);
        Assert.Equal((int)Symbols["FT_TANK2"], g.M.Bus.Read8(g.Bss + tank));
        Assert.Equal(lit - 1, g.S(lamps));
        Assert.Equal(2, g.S(Creatures + CrHp));
        var born = Creatures + 2 * CrSize;
        Assert.Equal(1, g.S(born + CrOn));
        Assert.InRange(g.S(born + asleep), 140, 150);
        Assert.True(g.S(Creatures + CrSize + CrHeard) > 0, "it smells the tank");
        g.SetS(TorchOn, 0);
        g.SetS(Creatures + CrOn, 0);
        g.Put(2, 14, 0);                                             // you out of the way, in the dark
        g.Frames(140);
        Assert.Equal(0, g.S(born + CrHeard));
        g.Frames(20);
        Assert.Equal(0, g.S(born + asleep));                         // awake, and as tough as the others
        Assert.Equal(2, g.S(born + CrHp));
        g.SetS(born + CrOn, 0);
        g.Frames(60);
        Assert.InRange(Math.Abs(g.L(Creatures + CrSize) / 256 / Cell - PadX - 10), 0, 1);   // the other by the tank, drinking
        Assert.InRange(Math.Abs(g.L(Creatures + CrSize + 4) / 256 / Cell - PadY - 17), 0, 1);
        g.Put(7, 18, 0);                                             // near it, and it minds nothing but the tank
        g.Frames(60);
        Assert.Equal(3, g.S(Health));
        Assert.InRange(Math.Abs(g.L(Creatures + CrSize) / 256 / Cell - PadX - 10), 0, 1);
        g.SetS(Creatures + CrSize + CrOn, 0);
        g.SetS(TorchOn, 1);
        g.Put(8, 20, 0);                                             // another tank: one shot is enough while it sleeps
        g.Frames(5);
        g.Tap(0x2C);
        Assert.Equal(lit - 2, g.S(lamps));
        var next = Enumerable.Range(0, 8).Select(i => Creatures + (uint)i * CrSize).Single(c => g.S(c + CrOn) == 1);
        g.Put(g.L(next) / 256 / Cell - PadX - 2, g.L(next + 4) / 256 / Cell - PadY, 0);
        g.Frames(20);
        g.Tap(0x2C);
        Assert.Equal(0, g.S(next + CrOn));
    }

    [Fact]
    public void In_the_mine_lies_the_ship_whose_heart_beats()
    {
        using var g = new Game();
        g.Start();
        var hum = 0xFF030000 + (uint)(Symbols["V_SHIP"] * Symbols["AUD_VOICE"] + Symbols["AUD_VOLUME"]);
        int Hum() => (int)(g.M.Bus.Read32(hum) >> 16);
        g.Frames(5);
        Assert.Equal(0, Hum());                                      // not on this floor
        g.Stairs(37, 2);
        Assert.Equal(0, Hum());                                      // nor from the stairs
        g.SetS(TorchOn, 0);
        g.Put(7, 8, 0);
        g.Frames(3);
        var outside = Hum();
        g.Put(6, 7, 0);
        g.Frames(3);
        Assert.True(outside > 10 && Hum() > outside, $"{outside}, then {Hum()}");
        var lights = new HashSet<int>();                             // its light beats, three pixels' cells from it
        for (var i = 0; i < 130; i++)
        {
            g.Frames(1);
            lights.Add(g.M.Bus.Read8(g.Bss + At("lgrid") + (uint)((90 + (4 - 7) * Cell) / 4 * 81 + (160 + (7 - 6) * Cell + 22) / 4)));
        }
        Assert.True(lights.Count > 1);
        g.Put(6, 5, 0);
        g.Frames(4);
        Assert.Equal(10, g.S(At("log_last")));                       // its splinter: the tenth log
        Assert.Equal(1, g.S(At("splinter")));
    }

    // on level 3 with the splinter in your hand, the listener the only one there: where it is in the list
    private static uint WithTheSplinter(Game g)
    {
        g.Start();
        g.Stairs(37, 2);
        var at = Enumerable.Range(0, 8).Select(i => Creatures + (uint)i * CrSize).Single(c => g.S(c + CrKind) == 1);
        for (var i = 0u; i < 8; i++) if (Creatures + i * CrSize != at) g.SetS(Creatures + i * CrSize + CrOn, 0);
        g.Put(6, 5, 0);
        g.Frames(4);
        g.Tap(0x08);                                                 // (read)
        Assert.Equal(1, g.S(At("splinter")));
        return at;
    }

    private static void PutIt(Game g, uint at, int col, int row)
    {
        g.SetL(at, ((PadX + col) * Cell + Cell / 2) * 256);
        g.SetL(at + 4, ((PadY + row) * Cell + Cell / 2) * 256);
    }

    [Fact]
    public void With_the_splinter_the_listener_comes_after_you_hidden_or_not_and_through_doors_when_it_has_knocked()
    {
        using var g = new Game();
        var at = WithTheSplinter(g);
        int Col() => g.L(at) / 256 / Cell - PadX;
        uint knock = At("knock_t");
        var door = Grid + (uint)((PadY + 19) * 64 + PadX + 30);
        PutIt(g, at, 26, 19);                                        // in the vault, the store's door shut between you
        g.Put(35, 19, 0);                                            // (you make no sound)
        g.Frames(60);
        Assert.Equal(0x82, g.M.Bus.Read8(g.Bss + door));
        Assert.InRange(g.S(knock), 1, 109);                          // it stands at it and knocks
        Assert.Equal(29, Col());
        for (var i = 0; i < 130 && g.M.Bus.Read8(g.Bss + door) == 0x82; i++) g.Frames(1);
        Assert.Equal(9, g.M.Bus.Read8(g.Bss + door));                // and opens it
        g.Put(37, 15, 0);                                            // into the locker in the corner: no use
        g.Frames(2);
        g.Tap(0x08);
        Assert.Equal(1, g.S(At("hidden")));
        g.Frames(200);
        Assert.Equal(2, g.S(Health));
        Assert.Equal(0, g.S(At("hidden")));
        g.SetS(Health, 3);                                           // a bottle takes it from you a while
        PutIt(g, at, 20, 21);
        g.SetS(at + (uint)Symbols["CR_BACK"], 0);
        g.Put(16, 18, 0);
        g.Frames(1);
        g.Tap(0x14);
        g.Frames(40);
        Assert.True(g.S(at + CrHeard) > 0);
        g.SetS(Health, 3);
        g.Put(17, 21, 0);
        PutIt(g, at, 20, 21);
        g.Frames(60);
        Assert.InRange(Col(), 21, 27);                               // towards the glass, away from you
        for (var i = 0; i < 400 && g.S(at + CrHeard) > 0; i++) g.Frames(1);
        g.Frames(150);
        Assert.True(Col() < 22, $"and after you again: {Col()}");
    }

    [Fact]
    public void Shot_down_with_the_splinter_to_follow_the_listener_gets_up_and_given_the_splinter_back_it_forgets_you()
    {
        using var g = new Game();
        var at = WithTheSplinter(g);
        var down = (uint)Symbols["CR_ASLEEP"];
        PutIt(g, at, 20, 18);
        g.SetS(at + CrHp, 1);
        g.Put(16, 18, 0);
        g.Frames(16);
        g.Tap(0x2C);
        Assert.Equal(1, g.S(at + CrOn));                             // down, not dead
        Assert.InRange(g.S(at + down), 150, 210);
        g.Frames(215);
        Assert.Equal(0, g.S(at + down));
        Assert.Equal(4, g.S(at + CrHp));
        PutIt(g, at, 20, 18);
        g.Put(6, 4, 0);                                              // the ship's heart, to your right: given back
        g.Frames(2);
        g.Tap(0x08);
        Assert.Equal(0, g.S(At("splinter")));
        g.SetS(at + CrOn, 1);
        PutIt(g, at, 8, 11);
        g.Put(7, 8, 0);
        g.SetS(Health, 3);
        g.Frames(15);
        var y = g.L(at + 4);
        g.Frames(25);
        Assert.True(Math.Abs(g.L(at + 4) - y) < 15 * 256, "it wanders, and does not come at you");
        Assert.Equal(1023 & (1 << 9), g.S(At("logs_found")) & (1 << 9));   // (what it said you remember)
    }

    [Fact]
    public void It_comes_after_you_by_the_stairs_and_the_end_is_another_with_the_splinter_and_without()
    {
        using var g = new Game();
        var at = WithTheSplinter(g);
        PutIt(g, at, 35, 6);                                         // close behind you
        g.Put(35, 2, 0);
        g.Frames(3);
        g.Stairs(37, 2);
        Assert.Equal(1, g.S(FloorNo));
        bool Here() => Enumerable.Range(0, 8).Select(i => Creatures + (uint)i * CrSize).Any(c => g.S(c + CrKind) == 1 && g.S(c + CrOn) == 1);
        Assert.False(Here());
        g.Put(34, 7, 0);
        for (var i = 0; i < 400 && !Here(); i++) g.Frames(1);
        Assert.True(Here(), "it came up the stairs");
        g.SetS(Health, 3);
        g.Stairs(37, 2);                                             // down, it behind you again, and out
        Assert.Equal(0, g.S(FloorNo));
        Assert.False(Here());
        int Lines(int top) { var n = 0; for (var x = 0; x < 320; x++) if (Enumerable.Range(top, 9).Any(y => g.M.Bus.Read8(g.Bss + At("words") + (uint)(y * 320 + x)) == 49)) n++; return n; }
        (int, int) End()
        {
            g.SetS(HasKey, 1);
            g.Put(3, 22, 0);
            g.Frames(20);
            Assert.Equal(Out, g.S(State));
            return (Lines(116), Lines(128));                         // (how wide its two lines are)
        }
        var ends = new HashSet<(int, int)>();
        foreach (var (splinter, logs) in new[] { (1, 512), (1, 1023), (0, 1023), (0, 3) })
        {
            if (ends.Count > 0)
            {
                g.Frames(5);
                g.Tap(0x2C);                                         // the title, and in again
                g.Frames(20);
                g.Start();
                g.Stairs(37, 2);
            }
            g.SetS(At("splinter"), splinter);
            g.SetS(At("logs_found"), logs);
            var end = End();
            Assert.InRange(Math.Max(end.Item1, end.Item2), 100, 316);
            Assert.True(ends.Add(end), $"splinter {splinter}, logs {logs}: an end of its own");
        }
    }

    [Fact]
    public void The_fuse_in_its_box_lights_a_floor_whose_creatures_stand_still_until_the_lamps_go_out()
    {
        using var g = new Game();
        g.Start();
        uint fuse = At("fuse"), lights = At("lights"), state = At("power_st"), left = At("power_t");
        g.Put(25, 12, 32768);                                        // level 2's box, no fuse
        g.Frames(2);
        g.Tap(0x08);
        g.Frames(60);
        Assert.Equal(0, g.S(lights));
        g.Stairs(37, 23);                                            // the fuse: on level 1, among the boxes
        for (var i = 1u; i < 8; i++) g.SetS(Creatures + i * CrSize + CrOn, 0);
        g.Put(8, 23, 0);
        g.Frames(3);
        Assert.Equal(1, g.S(fuse));
        var y = 90 + 60;                                             // (a place on the floor below you, off the torch)
        int Light() => g.M.Bus.Read8(g.Bss + At("lgrid") + (uint)(y / 4 * 81 + 160 / 4));
        g.Put(37, 12, 0);
        g.Frames(3);
        Assert.Equal(3, Light());
        g.Tap(0x08);                                                 // into level 1's box: in a moment there is light
        Assert.Equal(2, g.S(fuse));
        g.Frames(50);
        Assert.Equal(1, g.S(lights));
        Assert.Equal(1, Light());
        void Creature(int col, int row)
        {
            g.SetL(Creatures, ((PadX + col) * Cell + Cell / 2) * 256);
            g.SetL(Creatures + 4, ((PadY + row) * Cell + Cell / 2) * 256);
        }
        g.Put(24, 23, 0);                                            // a creature behind you, out of the torch: still
        Creature(24, 14);
        g.SetS(state, 0);
        g.SetS(left, 100);
        g.Frames(2);
        var was = g.L(Creatures + 4);
        g.Frames(60);
        Assert.Equal(was, g.L(Creatures + 4));
        g.SetS(state, 1);                                            // the lamps go out: it comes
        g.SetS(left, 1);
        g.Frames(40);
        Assert.Equal(0, g.S(lights));
        Assert.True(g.L(Creatures + 4) > was + 20 * 256, "it came in the dark");
        for (var i = 0; i < 130 && g.S(lights) == 0; i++) g.Frames(1);
        Assert.Equal(1, g.S(lights));                                // and on again by themselves
        g.SetS(Creatures + CrOn, 0);
        g.Stairs(37, 23);                                            // level 2 is dark, level 1 lit when you are back
        Assert.Equal(0, g.S(lights));
        Assert.Equal(3, Light());
        g.Stairs(37, 23);
        g.SetS(state, 0);
        g.SetS(left, 200);
        g.Frames(2);
        Assert.Equal(1, g.S(lights));
        g.Put(37, 12, 0);                                            // the fuse out again, for another floor
        g.Frames(2);
        g.Tap(0x08);
        Assert.Equal(1, g.S(fuse));
        g.Frames(2);
        Assert.Equal(0, g.S(lights));
    }

    [Fact]
    public void The_lamps_are_nothing_to_the_listener_but_it_hears_the_power_and_lit_floors_keep_up_too()
    {
        using var g = new Game();
        g.Start();
        g.SetS(At("fuse"), 1);
        g.Stairs(37, 2);
        var at = Enumerable.Range(0, 8).Select(i => Creatures + (uint)i * CrSize).Single(c => g.S(c + CrKind) == 1);
        for (var i = 0u; i < 8; i++) if (Creatures + i * CrSize != at) g.SetS(Creatures + i * CrSize + CrOn, 0);
        g.SetL(at, ((PadX + 34) * Cell + Cell / 2) * 256);           // in the passage from the stairs
        g.SetL(at + 4, ((PadY + 10) * Cell + Cell / 2) * 256);
        g.Put(32, 1, 32768);
        g.Frames(2);
        Assert.Equal(0, g.S(at + CrHeard));
        g.Tap(0x08);
        Assert.True(g.S(at + CrHeard) > 0, "it heard the power");
        g.Frames(50);
        Assert.Equal(1, g.S(At("lights")));
        int x = g.L(at), y = g.L(at + 4);
        g.SetS(At("power_t"), 200);
        g.Frames(30);
        Assert.True(Math.Abs(g.L(at) - x) + Math.Abs(g.L(at + 4) - y) > 20 * 256, "it comes in the light");
        g.SetS(at + CrOn, 0);
        foreach (var (col, row) in new[] { (21, 5), (20, 19), (8, 3) })
        {
            g.SetS(At("power_t"), 200);
            g.Put(col, row, 0);
            g.Frames(3);
            var f = g.L(Frame);
            g.Frames(30);
            Assert.True(g.L(Frame) - f >= 29, $"{col},{row}: {g.L(Frame) - f} of 30");
        }
    }

    [Fact]
    public void The_map_in_your_hand_draws_itself_from_what_you_have_seen_while_all_goes_on()
    {
        using var g = new Game();
        g.Start();
        uint open = At("map_open"), rise = At("map_rise"), paper = At("paper");
        var pad = (byte)Symbols["C_PALE2"];
        // the paper at a cell of the floor (its middle pixel): four pictures of 64 × 46, a cell three pixels
        int On(int col, int row) => g.M.Bus.Read8(g.Bss + paper + (uint)((col < 20 ? 0 : 2944) + (row < 12 ? 0 : 5888)
            + ((row < 12 ? 10 + 3 * row : 3 * (row - 12)) + 1) * 64 + (col < 20 ? 4 + 3 * col : 3 * (col - 20)) + 1));
        int Colour(string name) => (int)Symbols[name];
        void Press(ushort button) { g.M.Input.SetPad(0, true, buttons: button); g.Frames(3); g.M.Input.SetPad(0, true); g.Frames(20); }
        g.Frames(5);
        Press(2);                                                    // B: up
        Assert.Equal(1, g.S(open));
        Assert.Equal(8, g.S(rise));
        Assert.Equal(Colour("C_PALE"), On(32, 22));                  // the cell, its walls, its door, its bunk
        Assert.Equal(Colour("C_INK"), On(34, 22));
        Assert.Equal(Colour("C_DR_EW"), On(30, 22));
        Assert.Equal(Colour("C_WR_NS"), On(32, 24));
        Assert.Equal(pad, On(26, 22));                               // the hall outside: not seen yet
        Assert.Equal(pad, On(6, 17));                                // (nor the tank hall the title was in)
        var t = g.L(At("play_t"));                                   // all goes on, and the torch is not on the wall ahead
        g.Frames(10);
        Assert.Equal(t + 10, g.L(At("play_t")));
        Assert.Equal(0, g.S(At("cone_b")));
        uint Sprite(int n) => 0xFF010000 + (uint)Symbols["VID_SPRITE"] + (uint)(n * Symbols["VID_SPRITE_SIZE"]);
        var first = (int)Symbols["SPR_PAPER"];
        for (var i = 0; i < 4; i++) Assert.Equal(0x31, g.M.Bus.Read16(Sprite(first + i)));   // on, in front of all
        g.Put(26, 16, 0);                                            // out in the hall: it is drawn as you see it
        g.Frames(20);
        Assert.Equal(Colour("C_PALE"), On(26, 16));
        Assert.Equal(Colour("C_PALE"), On(32, 22));
        g.Tap(0x10);                                                 // M: away
        g.Frames(20);
        Assert.Equal(0, g.S(rise));
        Assert.Equal(0, g.M.Bus.Read16(Sprite(first)));
        Assert.NotEqual(0, g.S(At("cone_b")));
        g.Stairs(37, 23);                                            // another floor: another paper
        g.Tap(0x10);
        g.Frames(20);
        Assert.Equal(pad, On(26, 16));
        Assert.Equal(Colour("C_COAT2"), On(37, 23));                 // (the stairs)
        g.Stairs(37, 23);                                            // and the first one's as it was
        g.Frames(20);
        Assert.Equal(Colour("C_PALE"), On(26, 16));
        g.Frames(30);
        g.Tap(0x2C);                                                 // a shot: away with it
        Assert.Equal(0, g.S(open));
        var f = g.L(Frame);
        g.Tap(0x10);
        g.Put(8, 15, 0);                                             // among the tanks it keeps up too
        g.Frames(60);
        Assert.True(g.L(Frame) - f >= 63, $"{g.L(Frame) - f} of 65");
    }

    [Fact]
    public void The_radio_hisses_and_now_and_then_a_voice_from_outside_comes_through_which_R_turns_off()
    {
        using var g = new Game();
        g.Start();
        uint HasRadio = At("has_radio"), RadioOn = At("radio_on"), RadioT = At("radio_t"), RadioTalk = At("radio_talk"),
            RadioNext = At("radio_next"), Msg = At("msg");
        uint Reg(int voice, uint reg) => g.M.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4);
        string Words(uint at) { var b = new List<byte>(); while (g.M.Bus.Read8(at) is var c && c != 0) { b.Add(c); at++; } return System.Text.Encoding.UTF8.GetString(b.ToArray()); }
        const int voice = 3, hiss = 4;
        Assert.Equal(0, g.S(HasRadio));
        Assert.Equal(0u, Reg(hiss, Audio.VCmd) & 1);
        g.Put(36, 19, 0);                                           // on it, on level 2 beside your cell
        g.Frames(3);
        Assert.Equal(1, g.S(HasRadio));
        Assert.Equal(1, g.S(RadioOn));
        Assert.Equal(1u, Reg(hiss, Audio.VCmd) & 1);                // it hisses …
        Assert.InRange(g.S(RadioT), 250, 300);                      // … and a voice comes in a while
        Assert.Equal(0u, Reg(voice, Audio.VCmd) & 1);

        g.SetS(RadioT, 1);
        g.Frames(2);
        var line = "Mountain station, this is Valley Camp. Over.";
        Assert.Equal((uint)Speech.Say(line, new Speech.Voice(185, 1, 0x12666 / 65536.0, 1)).Length, Reg(voice, Audio.VSampleLength));
        Assert.Equal(1u, Reg(voice, Audio.VCmd) & 1);
        Assert.Equal((uint)Speech.Rate, Reg(voice, Audio.VSampleRate));
        Assert.Equal(line, Words((uint)g.L(Msg)));     // its words under the picture
        Assert.InRange(g.S(RadioTalk), 150, 260);
        Assert.Equal(1, g.S(RadioNext));
        Assert.InRange(g.S(RadioT), 1800, 3000);                    // the next in half a minute or more

        g.Tap(0x15);                                                // R: off, the voice too
        Assert.Equal(0, g.S(RadioOn));
        Assert.Equal(0u, Reg(voice, Audio.VCmd) & 1);
        Assert.Equal(0, g.S(RadioTalk));
        g.Frames(30);
        Assert.Equal(0u, Reg(hiss, Audio.VCmd) & 1);
        g.SetS(RadioT, 1);
        g.Frames(5);
        Assert.Equal(1, g.S(RadioNext));                            // nothing comes through while it is off
        g.Tap(0x15);                                                // on again
        Assert.Equal(1, g.S(RadioOn));
        Assert.Equal(1u, Reg(hiss, Audio.VCmd) & 1);

        g.SetS(RadioNext, 6);                                       // the beacon, the last, over and over
        g.SetS(RadioTalk, 0);
        g.SetS(RadioT, 1);
        g.Frames(2);
        Assert.Equal(6, g.S(RadioNext));
        Assert.Equal("Valley Camp. Food and doctors. Follow the river.", Words((uint)g.L(Msg)));
    }

    [Fact]
    public void A_creature_at_a_shut_door_with_you_behind_it_stays_and_scratches()
    {
        using var g = new Game();
        g.Start();
        g.SetS(TorchOn, 0);                                         // (in the dark, so that only the door holds it)
        g.Put(32, 22, 0);                                           // in your cell, its door shut …
        var c = Creatures;                                          // … and a creature outside it
        g.SetL(c + 0, ((PadX + 29) * Cell + Cell / 2) * 256);
        g.SetL(c + 4, ((PadY + 22) * Cell + Cell / 2) * 256);
        g.Frames(90);
        Assert.Equal(1, g.S(At("scratch_told")));
        var x = g.L(c + 0) / 256 - (PadX + 29) * Cell - Cell / 2;
        var y = g.L(c + 4) / 256 - (PadY + 22) * Cell - Cell / 2;
        Assert.InRange(Math.Abs(x) + Math.Abs(y), 0, 6);           // it stays at the door
        g.Put(36, 12, 0);                                           // far off: it scratches no more, and goes
        g.Frames(240);
        x = g.L(c + 0) / 256 - (PadX + 29) * Cell - Cell / 2;
        y = g.L(c + 4) / 256 - (PadY + 22) * Cell - Cell / 2;
        Assert.True(Math.Abs(x) + Math.Abs(y) > 8);
    }

    [Fact]
    public void The_fastest_way_out_is_kept_beside_the_game_and_shown()
    {
        using var g = new Game();
        g.Start();
        uint Record = At("record"), RecordNew = At("record_new");
        Assert.Equal(0, g.L(Record + 4));
        g.Stairs(37, 2);                                            // down to level 3, the card in your hand
        g.SetS(HasKey, 1);
        g.Put(4, 22, 0);
        g.Frames(3);
        g.Put(3, 22, 0);                                            // out
        g.Frames(10);
        Assert.Equal(Out, g.S(State));
        Assert.Equal(1, g.S(RecordNew));
        var time = g.L(Record + 4);
        Assert.InRange(time, 30, 400);
        var file = File.ReadAllBytes(Path.Combine(g.Dir, "darkcorners.hi"));
        Assert.Equal("DCR1"u8.ToArray(), file[..4]);
        Assert.Equal(time, BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(4)));
        g.SetL(Record + 4, 0);
        g.M.Reset();                                                // started again: read from the file
        g.Frames(60);
        Assert.Equal(time, g.L(Record + 4));
    }
}
