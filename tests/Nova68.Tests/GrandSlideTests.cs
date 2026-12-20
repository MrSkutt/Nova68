using System.Buffers.Binary;
using System.Runtime.CompilerServices;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Grand Slide (HD/examples/asm/grandslide): a racing game seen from above, on tracks bigger than the screen.</summary>
[Collection(nameof(CpuCollection))]
public class GrandSlideTests
{
    // The game's variables at the start of its BSS (see grandslide.s)
    private const uint Frame = 0, RaceT = 8, CamX = 12, CamY = 16, Ways = 32, State = 60, WaysN = 64, Cars = 198;
    private const uint CarSize = 80, X = 0, Y = 4, Fwd = 16, Dir = 24, Way = 32, Lap = 34, Done = 40, Best = 56, Level = 70, Air = 72;
    private const int Title = 0, Count = 1, Race = 2, Results = 4;
    private const uint Time = 60, Crash = 76, Surf = 30;
    private const uint Sprites = 0xFF01_2000, GhostSprite = Sprites + 57 * 32, AudVolume = 8;

    // The weather dry for the race to come: on the title R when it is wet (the asphalt's colour darker then)
    private static void Dry(Machine m, string root)
    {
        var dry = BinaryPrimitives.ReadUInt32BigEndian(File.ReadAllBytes(Path.Combine(root, "HD", "examples", "asm", "grandslide", "palette.bin")).AsSpan(4));
        if (m.Bus.Read32(0xFF01_1000 + 4) == dry) return;
        m.Input.KeyDown(0x15);
        m.RunFrame();
        m.Input.KeyUp(0x15);
        m.RunFrame();
        m.RunFrame();
        Assert.Equal(dry, m.Bus.Read32(0xFF01_1000 + 4));
    }

    // A value from the game's assets.i (made by make_assets.py)
    private static int Asset(string root, string name) =>
        int.Parse(File.ReadLines(Path.Combine(root, "HD", "examples", "asm", "grandslide", "assets.i"))
            .Select(l => l.Split(' ', StringSplitOptions.RemoveEmptyEntries)).First(w => w.Length >= 3 && w[0] == name)[2]);

    // each machine's driver: frames it has hardly moved, frames left of backing out (as the computer's cars do)
    private static readonly ConditionalWeakTable<Machine, int[]> Stuck = [];

    // Steers car 0 towards a point of the way four ahead, as a player would (the arrow keys); stuck against a wall
    // (spun round on oil) it backs out a while, Down held and the gas let go
    private static void Steer(Machine m, Func<uint, int> s, Func<uint, int> l, uint bss, ref bool left, ref bool right)
    {
        int Car(uint at) => at is Dir or Way ? s(Cars + at) : l(Cars + at);
        var stuck = Stuck.GetValue(m, _ => new int[2]);
        if (stuck[1] > 0)
        {
            if (--stuck[1] == 0) { m.Input.KeyUp(0x51); m.Input.KeyDown(0x1D); }
            return;
        }
        stuck[0] = s(State) == Race && Math.Abs(Car(Fwd)) < 30 && s(Cars + Crash) == 0 ? stuck[0] + 1 : 0;
        if (stuck[0] > 50)
        {
            stuck[0] = 0;
            stuck[1] = 45;
            m.Input.KeyUp(0x1D);
            m.Input.KeyDown(0x51);
            return;
        }
        var n = s(WaysN);
        var at = (uint)l(Ways) + (uint)((Car(Way) + 4) % n) * 8;
        var want = Math.Atan2((short)m.Bus.Read16(at + 2) - Car(Y) / 256.0, (short)m.Bus.Read16(at) - Car(X) / 256.0);
        var turn = ((int)(want / (2 * Math.PI) * 65536) - (Car(Dir) & 0xFFFF)) & 0xFFFF;
        if (turn >= 32768) turn -= 65536;
        bool lt = turn < -1500, rt = turn > 1500;
        if (lt != left) { if (lt) m.Input.KeyDown(0x50); else m.Input.KeyUp(0x50); left = lt; }
        if (rt != right) { if (rt) m.Input.KeyDown(0x4F); else m.Input.KeyUp(0x4F); right = rt; }
    }

    // The game alone on a drive of its own, so that its records (grandslide.rec) are written there and not beside it
    private sealed class GameDrive : IDisposable
    {
        public readonly string Dir = Directory.CreateTempSubdirectory("grandslide").FullName;

        public GameDrive(string root) =>
            File.Copy(Path.Combine(root, "HD", "examples", "asm", "grandslide", "grandslide.n68"), Path.Combine(Dir, "grandslide.n68"));

        public void Dispose() => Directory.Delete(Dir, true);
    }

    // grandslide.rec: "GSR1", then for each of 16 tracks its record lap and race in frames (0 = none)
    private static byte[] Records(params (uint Lap, uint Race)[] tracks)
    {
        var data = new byte[4 + 16 * 8];
        BinaryPrimitives.WriteUInt32BigEndian(data, 0x47535231);
        for (var t = 0; t < tracks.Length; t++)
        {
            BinaryPrimitives.WriteUInt32BigEndian(data.AsSpan(4 + t * 8), tracks[t].Lap);
            BinaryPrimitives.WriteUInt32BigEndian(data.AsSpan(8 + t * 8), tracks[t].Race);
        }
        return data;
    }

    [Fact]
    public void The_cars_race_round_the_track_and_the_screen_scrolls_with_yours_to_the_finish()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var dir = drive.Dir;
        var program = File.ReadAllBytes(Path.Combine(dir, "grandslide.n68"));
        uint Header(int at) => BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(at));
        var bss = 0x100000 + Header(2) + Header(6);
        // the records before: a lap no one can beat, a race anyone can, on the first track; the second's left as they are
        File.WriteAllBytes(Path.Combine(dir, "grandslide.rec"), Records((1, 99_999), (1234, 5678)));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(int car, uint at) => at is Dir or Way or Lap or Done ? S(Cars + (uint)car * CarSize + at) : L(Cars + (uint)car * CarSize + at);

        // The title: the four cars race by themselves, to the title's tune (on the chip's first eight voices)
        bool Music() => Enumerable.Range(0, 8).Any(v => (m.Bus.Read32(0xFF03_0000 + (uint)v * 0x100) & 1) != 0);
        var loudest = 0f;
        for (var i = 0; i < 300; i++)
        {
            m.RunFrame();
            foreach (var x in m.Audio.FrameSamples) loudest = Math.Max(loudest, Math.Abs(x));
        }
        Assert.Equal(Title, S(State));
        Assert.True(Music());
        Assert.InRange(loudest, 0.1f, 1f);                          // heard, and not clipped
        Assert.All(Enumerable.Range(0, 4), c => Assert.InRange(Car(c, Fwd), 300, 1000));

        // A race: three red lights, then green, you held at the line until then
        Dry(m, root.FullName);
        m.Input.KeyDown(0x2C);
        m.RunFrame();
        m.Input.KeyUp(0x2C);
        m.Input.KeyDown(0x1D);                                      // Z: the gas, held from the start
        for (var i = 0; i < 120; i++) m.RunFrame();
        Assert.Equal(Count, S(State));
        Assert.Equal(0, Car(0, Fwd));
        Assert.False(Music());                                      // the race: only the engines
        var start = (Car(0, X), Car(0, Y));
        for (var i = 0; i < 70; i++) m.RunFrame();
        Assert.Equal(Race, S(State));

        // Driven round by the test, towards a point of the way a little ahead, as a player would
        bool left = false, right = false;
        int xs = int.MaxValue, xe = int.MinValue, ys = int.MaxValue, ye = int.MinValue;
        for (var i = 0; i < 4000 && S(State) != Results; i++)
        {
            var n = S(WaysN);
            var at = (uint)L(Ways) + (uint)((Car(0, Way) + 4) % n) * 8;
            var want = Math.Atan2((short)m.Bus.Read16(at + 2) - Car(0, Y) / 256.0, (short)m.Bus.Read16(at) - Car(0, X) / 256.0);
            var turn = ((int)(want / (2 * Math.PI) * 65536) - (Car(0, Dir) & 0xFFFF)) & 0xFFFF;
            if (turn >= 32768) turn -= 65536;
            bool l = turn < -1500, r = turn > 1500;
            if (l != left) { if (l) m.Input.KeyDown(0x50); else m.Input.KeyUp(0x50); left = l; }
            if (r != right) { if (r) m.Input.KeyDown(0x4F); else m.Input.KeyUp(0x4F); right = r; }
            m.RunFrame();
            (xs, xe, ys, ye) = (Math.Min(xs, L(CamX)), Math.Max(xe, L(CamX)), Math.Min(ys, L(CamY)), Math.Max(ye, L(CamY)));
        }
        Assert.Equal(Results, S(State));
        Assert.NotEqual(start, (Car(0, X), Car(0, Y)));
        Assert.True((xe - xs) / 256 > 2 * 320 - 100, "the screen scrolls across the track, two screens and more");
        Assert.True((ye - ys) / 256 > 2 * 180, "and down it, two screens and more");
        Assert.All(Enumerable.Range(0, 4), c => Assert.InRange(Car(c, Done), 1, 4));    // all four over the line
        Assert.Equal([1, 2, 3, 4], Enumerable.Range(0, 4).Select(c => Car(c, Done)).Order());
        Assert.InRange(Car(0, Best), 10 * 60, 25 * 60);             // a lap of 10–25 seconds
        Assert.InRange(L(RaceT), 3 * 10 * 60, 3 * 25 * 60);
        Assert.Equal((uint)L(Frame) + 1, m.System.Frame);           // not a frame missed

        // The records kept: the race's beaten by yours, the lap's not (so no ghost); the other tracks' as they were
        m.RunFrame();
        var kept = File.ReadAllBytes(Path.Combine(dir, "grandslide.rec"));
        Assert.Equal(Records((1, (uint)Car(0, Time)), (1234, 5678)), kept);
        Assert.False(File.Exists(Path.Combine(dir, "ghost01.gsg")));
    }

    [Fact]
    public void A_big_jump_taken_too_slowly_drops_the_car_in_and_it_comes_back_before_the_jump()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        int leap = Asset(root.FullName, "T3_LEAP0"), run = Asset(root.FullName, "LEAP_RUN");
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive.Dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(uint at) => at is Dir or Way or Lap or Air or Crash ? S(Cars + at) : L(Cars + at);
        for (var i = 0; i < 60; i++) m.RunFrame();
        for (var t = 0; t < 2; t++) { m.Input.KeyDown(0x4F); m.RunFrame(); m.Input.KeyUp(0x4F); m.RunFrame(); }   // Red Mesa
        Dry(m, root.FullName);
        m.Input.KeyDown(0x2C);
        m.RunFrame();
        m.Input.KeyUp(0x2C);
        for (var i = 0; i < 190; i++) m.RunFrame();
        m.Input.KeyDown(0x1D);
        bool left = false, right = false, braking = false;
        // to the ramp braking: off it too slowly, down into the chasm
        var fell = -1;
        for (var i = 0; i < 1500 && fell < 0; i++)
        {
            Steer(m, S, L, bss, ref left, ref right);
            var slow = Car(Way) > leap - 12 && Car(Way) < leap && Car(Fwd) > 300;
            if (slow != braking) { if (slow) { m.Input.KeyUp(0x1D); m.Input.KeyDown(0x1B); } else { m.Input.KeyUp(0x1B); m.Input.KeyDown(0x1D); } braking = slow; }
            m.RunFrame();
            if (Car(Crash) > 0) fell = i;
        }
        Assert.True(fell >= 0, "fallen in");
        Assert.InRange(Car(Way), leap, leap + 8);
        for (var i = 0; i < 20; i++) m.RunFrame();
        Assert.InRange(m.Bus.Read32(Sprites + 36 * 32 + 0x14) / 65536.0, 0.3, 0.9);        // going down: smaller
        Assert.Equal(0, m.Bus.Read16(Sprites + 32 * 32) & 1);                                   // its shadow gone
        Assert.Equal(0, Car(Fwd));
        for (var i = 0; i < 100 && Car(Crash) > 0; i++) m.RunFrame();
        Assert.True(Car(Crash) < 0, "back, blinking");
        Assert.Equal(leap - run, Car(Way));                                                     // well before the jump
        var at = (uint)L(Ways) + (uint)(leap - run) * 8;
        Assert.Equal((short)m.Bus.Read16(at), Car(X) >> 8);
        Assert.Equal((short)m.Bus.Read16(at + 2), Car(Y) >> 8);
        // the gas all the way this time: over it
        m.Input.KeyUp(0x1B);
        m.Input.KeyDown(0x1D);
        var flew = false;
        for (var i = 0; i < 600 && Car(Way) < leap + 14; i++)
        {
            Steer(m, S, L, bss, ref left, ref right);
            m.RunFrame();
            if (Car(Air) > 0) flew = true;
            Assert.True(Car(Crash) <= 0, "not in again");
        }
        Assert.True(flew, "flown over");
        Assert.Equal(0, Car(Crash));
    }

    [Fact]
    public void A_race_won_buys_a_better_engine_in_the_garage_and_the_car_is_quicker_off_the_mark()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive.Dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(int car, uint at) => at is Dir or Way or Lap or Done ? S(Cars + (uint)car * CarSize + at) : L(Cars + (uint)car * CarSize + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); for (var i = 0; i < 4; i++) m.RunFrame(); }
        // a race: how fast half a second after the green light, and its place
        int RunRace()
        {
            Dry(m, root.FullName);
            Tap(0x2C);
            while (S(State) != Race) m.RunFrame();
            m.Input.KeyDown(0x1D);
            bool left = false, right = false;
            var off = 0;
            for (var i = 0; i < 4000 && S(State) != Results; i++)
            {
                Steer(m, S, L, bss, ref left, ref right);
                m.RunFrame();
                if (i == 30) off = Car(0, Fwd);
            }
            m.Input.KeyUp(0x1D);
            m.Input.KeyUp(0x50);
            m.Input.KeyUp(0x4F);
            Assert.Equal(Results, S(State));
            return off;
        }
        for (var i = 0; i < 60; i++) m.RunFrame();
        var before = RunRace();
        Assert.InRange(Car(0, Done), 1, 2);                         // 3 points, or 2: enough for an engine
        for (var i = 0; i < 30; i++) m.RunFrame();
        Tap(0x2C);                                                  // the garage
        Assert.Equal(Results, S(State));                            // (its state is the results')
        Tap(0x51);                                                  // Down: the engine
        Tap(0x2C);                                                  // bought
        Tap(0x51);
        Tap(0x51);                                                  // RACE ON
        Tap(0x2C);
        Assert.Equal(Title, S(State));
        for (var i = 0; i < 30; i++) m.RunFrame();
        var after = RunRace();
        Assert.True(after > before * 1.05, $"half a second off the line: {before} before, {after} after");
    }

    // grandslide.sav: "GSS1", the races run, the ghost on, each car's upgrades (4 bytes), points to spend, the season's
    private static byte[] Season(int races, int ghost, byte[] kits, short[] points, short[] totals)
    {
        var data = new byte[4 + 2 + 2 + 16 + 8 + 8];
        BinaryPrimitives.WriteUInt32BigEndian(data, 0x47535331);
        BinaryPrimitives.WriteInt16BigEndian(data.AsSpan(4), (short)races);
        BinaryPrimitives.WriteInt16BigEndian(data.AsSpan(6), (short)ghost);
        kits.CopyTo(data.AsSpan(8));
        for (var c = 0; c < 4; c++)
        {
            BinaryPrimitives.WriteInt16BigEndian(data.AsSpan(24 + 2 * c), points[c]);
            BinaryPrimitives.WriteInt16BigEndian(data.AsSpan(32 + 2 * c), totals[c]);
        }
        return data;
    }

    [Fact]
    public void A_season_is_kept_race_by_race_and_after_its_last_a_new_one_begins()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var save = Path.Combine(drive.Dir, "grandslide.sav");
        var kits = new byte[16];
        kits[0] = 2;                                                // your tyres two levels up
        File.WriteAllBytes(save, Season(7, 0, kits, [1, 0, 0, 0], [12, 15, 3, 0]));   // the last race next, no ghost
        var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive.Dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(int car, uint at) => at is Dir or Way or Lap or Done ? S(Cars + (uint)car * CarSize + at) : L(Cars + (uint)car * CarSize + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); for (var i = 0; i < 4; i++) m.RunFrame(); }
        for (var i = 0; i < 60; i++) m.RunFrame();
        Dry(m, root.FullName);
        Tap(0x2C);
        while (S(State) != Race) m.RunFrame();
        m.Input.KeyDown(0x1D);
        bool left = false, right = false;
        for (var i = 0; i < 4000 && S(State) != Results; i++)
        {
            Steer(m, S, L, bss, ref left, ref right);
            m.RunFrame();
            Assert.Equal(0, m.Bus.Read16(GhostSprite) & 1);         // (the ghost off: none, though the lap is a record)
        }
        m.Input.KeyUp(0x1D);
        m.Input.KeyUp(0x50);
        m.Input.KeyUp(0x4F);
        Assert.Equal(Results, S(State));
        // the points for the places added to the season's and kept, the race counted
        for (var i = 0; i < 3; i++) m.RunFrame();
        var prize = new short[] { 0, 3, 2, 1, 0 };
        var kept = File.ReadAllBytes(save);
        Assert.Equal(8, BinaryPrimitives.ReadInt16BigEndian(kept.AsSpan(4)));
        Assert.Equal(2, kept[8]);
        int[] totals = [12, 15, 3, 0];
        for (var c = 0; c < 4; c++)
            Assert.Equal(totals[c] + prize[Car(c, Done)], BinaryPrimitives.ReadInt16BigEndian(kept.AsSpan(32 + 2 * c)));
        Assert.Equal(1 + prize[Car(0, Done)], BinaryPrimitives.ReadInt16BigEndian(kept.AsSpan(24)));
        // the garage, then the champion (the season's last), then a new season: all from nothing, the ghost as it was
        for (var i = 0; i < 30; i++) m.RunFrame();
        Tap(0x2C);
        Tap(0x52);                                                  // Up: round to RACE ON
        Tap(0x2C);
        for (var i = 0; i < 30; i++) m.RunFrame();
        Assert.Equal(Results, S(State));                            // (the champion's screen)
        Tap(0x2C);
        Assert.Equal(Title, S(State));
        Assert.Equal(Season(0, 0, new byte[16], [0, 0, 0, 0], [0, 0, 0, 0]), File.ReadAllBytes(save));
    }

    [Fact]
    public void In_the_rain_the_asphalt_is_darker_drops_fall_over_the_screen_and_it_is_heard()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        var dry = BinaryPrimitives.ReadUInt32BigEndian(File.ReadAllBytes(Path.Combine(root.FullName, "HD", "examples", "asm", "grandslide", "palette.bin")).AsSpan(4));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive.Dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); for (var i = 0; i < 4; i++) m.RunFrame(); }
        for (var i = 0; i < 60; i++) m.RunFrame();
        if (m.Bus.Read32(0xFF01_1000 + 4) == dry) Tap(0x15);       // R: wet
        var wet = m.Bus.Read32(0xFF01_1000 + 4);
        foreach (var shift in new[] { 16, 8 })                       // red and green 3/4, blue 3/4 and a little more
            Assert.Equal((dry >> shift & 0xFF) * 3 / 4, wet >> shift & 0xFF);
        Assert.Equal(Math.Min(255, (dry & 0xFF) * 3 / 4 + 12), wet & 0xFF);
        Tap(0x2C);
        while (S(State) != Race) m.RunFrame();
        m.Input.KeyDown(0x1D);
        for (var i = 0; i < 30; i++) m.RunFrame();
        const uint Drop = Sprites + 200 * 32;
        var y0 = (int)m.Bus.Read32(Drop + 8) >> 16;
        m.RunFrame();
        var y1 = (int)m.Bus.Read32(Drop + 8) >> 16;
        Assert.Equal(0x31, m.Bus.Read16(Drop));                     // on, over all else
        Assert.True(Enumerable.Range(0, 48).All(d => (m.Bus.Read16(Sprites + (uint)(200 + d) * 32) & 1) == 1));
        Assert.True(y1 != y0, "falling");
        Assert.True(m.Bus.Read32(0xFF03_0000 + 19 * 0x100 + AudVolume) > 0, "the rain heard");
        // on the results: gone, and quiet
        m.Bus.Write16(bss + State, (ushort)Results);
        for (var i = 0; i < 10; i++) m.RunFrame();
        Assert.Equal(0, m.Bus.Read16(Drop) & 1);
        Assert.Equal(0u, m.Bus.Read32(0xFF03_0000 + 19 * 0x100 + AudVolume));
    }

    [Fact]
    public void With_two_players_each_has_the_ghost_in_its_own_half()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        // a record lap of 3000 frames, its ghost standing still at the 20th point of the way
        File.WriteAllBytes(Path.Combine(drive.Dir, "grandslide.rec"), Records((3000, 0)));
        var way = File.ReadAllBytes(Path.Combine(root.FullName, "HD", "examples", "asm", "grandslide", "track1_way.bin"));
        var ghost = new byte[12 + 8 * 3000];
        BinaryPrimitives.WriteUInt32BigEndian(ghost, 0x47534731);
        BinaryPrimitives.WriteUInt32BigEndian(ghost.AsSpan(4), 3000);
        BinaryPrimitives.WriteUInt32BigEndian(ghost.AsSpan(8), 3000);
        for (var k = 0; k < 3000; k++) way.AsSpan(20 * 8, 4).CopyTo(ghost.AsSpan(12 + 8 * k));
        File.WriteAllBytes(Path.Combine(drive.Dir, "ghost01.gsg"), ghost);
        var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive.Dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); for (var i = 0; i < 4; i++) m.RunFrame(); }
        for (var i = 0; i < 60; i++) m.RunFrame();
        Tap(0x51);                                                  // two players
        Dry(m, root.FullName);
        Tap(0x2C);
        while (S(State) != Race) m.RunFrame();
        m.Input.KeyDown(0x1D);                                      // both on the gas, over the line ahead
        m.Input.KeyDown(0x1A);
        uint BarCtrl()
        {
            for (var at = m.Bus.Read32(0xFF01_0000 + 0x10); m.Bus.Read16(at) != 0xFFFF; at += 8)
                if (m.Bus.Read16(at + 2) == 0x2000 + 57 * 32) return m.Bus.Read32(at + 4);
            return 0xDEAD;
        }
        Assert.Equal(0u, BarCtrl());                                // no ghost before the line
        Assert.Equal(0, m.Bus.Read16(GhostSprite) & 1);
        for (var i = 0; i < 300 && (S(Cars + Lap) < 1 || S(Cars + CarSize + Lap) < 1); i++) m.RunFrame();
        Assert.True(S(Cars + Lap) >= 1 && S(Cars + CarSize + Lap) >= 1, "both over the line");
        m.RunFrame();
        Assert.Equal(0x21, m.Bus.Read16(GhostSprite));              // the first's in the top half …
        Assert.Equal(120, m.Bus.Read16(GhostSprite + 2));
        Assert.Equal(0x0021_0078u, BarCtrl());                      // … the second's from the bar, see-through
        m.Input.KeyUp(0x1D);
        m.Input.KeyUp(0x1A);
    }

    [Fact]
    public void A_secret_code_on_the_title_opens_the_operators_menu_and_its_laps_are_the_races()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive.Dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(uint at) => at is Dir or Way or Lap or Done ? S(Cars + at) : L(Cars + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); for (var i = 0; i < 4; i++) m.RunFrame(); }
        for (var i = 0; i < 60; i++) m.RunFrame();
        var cfg = Path.Combine(drive.Dir, "grandslide.cfg");
        Assert.False(File.Exists(cfg));
        foreach (var key in new[] { 0x50, 0x4F, 0x50, 0x4F, 0x52, 0x52, 0x51 }) Tap(key);   // ← → ← → ↑ ↑ ↓
        Assert.Equal(0, S(62));                                     // (the track as it was)
        Tap(0x50);                                                  // the laps: 2, 1, and no fewer
        Tap(0x50);
        Tap(0x50);
        Tap(0x29);                                                  // Esc: kept
        var kept = File.ReadAllBytes(cfg);
        Assert.Equal(0x47534F31u, BinaryPrimitives.ReadUInt32BigEndian(kept));
        Assert.Equal(0, kept[4]);                                   // a lap (laps − 1)
        Assert.Equal([3, 3, 1, 2, 4, 2, 1, 0, 1, 1, 0], kept[5..16]);   // the rest as they came
        Assert.Equal(Title, S(State));
        // a race of one lap: over after it
        Dry(m, root.FullName);
        Tap(0x2C);
        while (S(State) != Race) m.RunFrame();
        m.Input.KeyDown(0x1D);
        bool left = false, right = false;
        for (var i = 0; i < 4000 && S(State) != Results; i++)
        {
            Steer(m, S, L, bss, ref left, ref right);
            m.RunFrame();
        }
        Assert.Equal(Results, S(State));
        Assert.Equal(2, Car(Lap));                                  // over the line twice: one lap
        Assert.InRange(Car(Best), 10 * 60, 40 * 60);                // (its one lap)
        // its lap a record (the first), but not the race: a race's record is one of three laps
        m.RunFrame();
        Assert.Equal(Records(((uint)Car(Best), 0)), File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.rec")));
    }

    // grandslide.cfg: "GSO1", then the operator's 16 settings as they came, but your top speed's and the rivals'
    private static byte[] Options(byte speed, byte rivals)
    {
        byte[] data = [0x47, 0x53, 0x4F, 0x31, 2, 3, 3, 1, 2, 4, 2, 1, 0, 1, 1, 0, 0, 0, 0, 0];
        data[4 + 1] = speed;
        data[4 + 2] = rivals;
        return data;
    }

    [Fact]
    public void The_operators_top_speeds_make_your_car_and_the_rivals_faster_or_slower()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        // the fastest each is in the first ten seconds of a race: yours, the rivals'
        (int You, int Rivals) Fastest(byte speed, byte rivals)
        {
            using var drive = new GameDrive(root.FullName);
            File.WriteAllBytes(Path.Combine(drive.Dir, "grandslide.cfg"), Options(speed, rivals));
            var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
            var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(drive.Dir);
            m.Host.BootPath = "grandslide.n68";
            m.Reset();
            int S(uint at) => (short)m.Bus.Read16(bss + at);
            int L(uint at) => (int)m.Bus.Read32(bss + at);
            int Car(int car, uint at) => L(Cars + (uint)car * CarSize + at);
            for (var i = 0; i < 60; i++) m.RunFrame();
            Dry(m, root.FullName);
            m.Input.KeyDown(0x2C);
            m.RunFrame();
            m.Input.KeyUp(0x2C);
            while (S(State) != Race) m.RunFrame();
            m.Input.KeyDown(0x1D);
            bool left = false, right = false;
            int you = 0, them = 0;
            for (var i = 0; i < 600; i++)
            {
                Steer(m, S, L, bss, ref left, ref right);
                m.RunFrame();
                you = Math.Max(you, Car(0, Fwd));
                for (var c = 1; c < 4; c++) them = Math.Max(them, Car(c, Fwd));
            }
            return (you, them);
        }
        var slow = Fastest(0, 0);                                   // 70 %
        var usual = Fastest(3, 3);                                  // 100 %
        var fast = Fastest(6, 6);                                   // 130 %
        Assert.True(slow.You < usual.You * 0.85 && fast.You > usual.You * 1.15, $"yours: {slow.You}, {usual.You}, {fast.You}");
        Assert.True(slow.Rivals < usual.Rivals * 0.85 && fast.Rivals > usual.Rivals * 1.15, $"the rivals': {slow.Rivals}, {usual.Rivals}, {fast.Rivals}");
    }

    [Fact]
    public void On_snow_the_cars_slide_more_and_slither_over_ice_but_get_round()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var program = File.ReadAllBytes(Path.Combine(drive.Dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        Assert.Equal(2, Asset(root.FullName, "T7_GROUND"));
        Assert.Equal(1, Asset(root.FullName, "T6_GROUND"));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive.Dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(int car, uint at) => at is Dir or Way or Lap or Done or Surf ? S(Cars + (uint)car * CarSize + at) : L(Cars + (uint)car * CarSize + at);
        for (var i = 0; i < 60; i++) m.RunFrame();
        for (var t = 0; t < 2; t++) { m.Input.KeyDown(0x50); m.RunFrame(); m.Input.KeyUp(0x50); m.RunFrame(); }   // Left, Left: Frostbite
        Dry(m, root.FullName);
        m.Input.KeyDown(0x2C);
        m.RunFrame();
        m.Input.KeyUp(0x2C);
        for (var i = 0; i < 190; i++) m.RunFrame();
        m.Input.KeyDown(0x1D);
        bool left = false, right = false;
        int ice = 0, slide = 0;
        for (var i = 0; i < 6000 && S(State) != Results; i++)
        {
            Steer(m, S, L, bss, ref left, ref right);
            m.RunFrame();
            if (Car(0, Surf) == 3) ice++;
            slide = Math.Max(slide, Math.Abs(Car(0, 20)));
        }
        Assert.Equal(Results, S(State));
        Assert.Equal([1, 2, 3, 4], Enumerable.Range(0, 4).Select(c => Car(c, Done)).Order());   // all four round
        Assert.InRange(Car(0, Best), 12 * 60, 22 * 60);
        Assert.True(ice > 60, $"on the ice {ice} frames");
        Assert.True(slide > 200, $"its slide at the most {slide}");
    }

    [Fact]
    public void The_record_lap_drives_again_as_a_ghost_and_is_kept_for_the_next_race()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var dir = drive.Dir;
        var program = File.ReadAllBytes(Path.Combine(dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        int halfW = Asset(root.FullName, "S_CAR_0_W") / 2, halfH = Asset(root.FullName, "S_CAR_0_H") / 2;
        File.WriteAllBytes(Path.Combine(dir, "grandslide.rec"), Records((99_999, 0)));     // a lap record any lap beats
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(uint at) => at is Dir or Way or Lap ? S(Cars + at) : L(Cars + at);
        for (var i = 0; i < 60; i++) m.RunFrame();
        Dry(m, root.FullName);
        m.Input.KeyDown(0x2C);
        m.RunFrame();
        m.Input.KeyUp(0x2C);
        for (var i = 0; i < 190; i++) m.RunFrame();
        m.Input.KeyDown(0x1D);
        bool left = false, right = false;
        var first = new List<(int X, int Y)>();                     // the first lap as it was driven
        int into = 0, seen = 0;
        for (var i = 0; i < 4000 && S(State) != Results; i++)
        {
            Steer(m, S, L, bss, ref left, ref right);
            m.RunFrame();
            if (Car(Lap) == 1)
            {
                first.Add((Car(X) >> 8, Car(Y) >> 8));
                Assert.Equal(0, m.Bus.Read16(GhostSprite) & 1);     // no ghost yet
            }
            else if (Car(Lap) == 2)
            {
                var k = into++;                                     // the second: the first again beside it, see-through
                if (k >= first.Count || k % 40 != 20) continue;
                Assert.Equal(1, m.Bus.Read16(GhostSprite) & 1);
                Assert.Equal(120, m.Bus.Read16(GhostSprite + 2));
                var x = (((int)m.Bus.Read32(GhostSprite + 4) + (halfW << 16)) >> 8) + L(CamX) >> 8;
                var y = (((int)m.Bus.Read32(GhostSprite + 8) + (halfH << 16)) >> 8) + L(CamY) >> 8;
                Assert.Equal(first[k], (x, y));
                seen++;
            }
        }
        Assert.Equal(Results, S(State));
        Assert.True(seen > 10, $"the ghost seen {seen} times");
        Assert.Equal(0, m.Bus.Read16(GhostSprite) & 1);             // (not on the results)

        // the record lap's ghost kept in ghost01.gsg: "GSG1", the lap, its samples (a frame each), then them
        m.RunFrame();
        var rec = File.ReadAllBytes(Path.Combine(dir, "grandslide.rec"));
        var lap = BinaryPrimitives.ReadUInt32BigEndian(rec.AsSpan(4));
        Assert.InRange(lap, 10 * 60u, (uint)first.Count);
        var ghost = File.ReadAllBytes(Path.Combine(dir, "ghost01.gsg"));
        Assert.Equal(0x47534731u, BinaryPrimitives.ReadUInt32BigEndian(ghost));
        Assert.Equal(lap, BinaryPrimitives.ReadUInt32BigEndian(ghost.AsSpan(4)));
        Assert.Equal(lap, BinaryPrimitives.ReadUInt32BigEndian(ghost.AsSpan(8)));
        Assert.Equal(12 + 8 * (int)lap, ghost.Length);
    }

    [Fact]
    public void A_controllers_triggers_are_the_gas_and_the_brake_as_far_as_they_are_pressed()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var dir = drive.Dir;
        var program = File.ReadAllBytes(Path.Combine(dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        int Speed(Machine m) => (int)m.Bus.Read32(bss + Cars + Fwd);
        int Run(short gas)
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "grandslide.n68";
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            Dry(m, root.FullName);
            m.Input.KeyDown(0x2C);
            m.RunFrame();
            m.Input.KeyUp(0x2C);
            for (var i = 0; i < 190; i++) m.RunFrame();           // the lights
            m.Input.SetPad(0, true, rightTrigger: gas);
            for (var i = 0; i < 150; i++) m.RunFrame();           // down the straight
            return Speed(m);
        }
        var full = Run(32767);
        var half = Run(16384);
        Assert.InRange(full, 700, 830);
        Assert.InRange(half, full * 4 / 10, full * 6 / 10);         // half way down: about half the speed
        Assert.Equal(0, Run(1000));                                 // (resting on it: nothing)
    }

    [Fact]
    public void Two_players_race_each_in_a_half_of_the_screen_split_by_the_line_list()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var dir = drive.Dir;
        var program = File.ReadAllBytes(Path.Combine(dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(int car, uint at) => at is Dir or Way or Lap or Done ? S(Cars + (uint)car * CarSize + at) : L(Cars + (uint)car * CarSize + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); m.RunFrame(); }
        for (var i = 0; i < 60; i++) m.RunFrame();
        Tap(0x51);                                                  // Down: two players
        Dry(m, root.FullName);
        Tap(0x2C);
        for (var i = 0; i < 190; i++) m.RunFrame();
        Assert.Equal(Race, S(State));
        Assert.Equal(4, m.Bus.Read16(0xFF01_0000 + 0x00));          // 320 × 240
        m.Input.KeyDown(0x1D);                                      // the first's gas (Z) …
        m.Input.KeyDown(0x1A);                                      // … and the second's (W)
        var held = new Dictionary<int, bool>();
        void Key(int key, bool down) { if (held.GetValueOrDefault(key) != down) { if (down) m.Input.KeyDown(key); else m.Input.KeyUp(key); held[key] = down; } }
        void Steer(int car, int left, int right)
        {
            var n = S(WaysN);
            var at = (uint)L(Ways) + (uint)((Car(car, Way) + 4) % n) * 8;
            var want = Math.Atan2((short)m.Bus.Read16(at + 2) - Car(car, Y) / 256.0, (short)m.Bus.Read16(at) - Car(car, X) / 256.0);
            var turn = ((int)(want / (2 * Math.PI) * 65536) - (Car(car, Dir) & 0xFFFF)) & 0xFFFF;
            if (turn >= 32768) turn -= 65536;
            Key(left, turn < -1500);
            Key(right, turn > 1500);
        }
        for (var i = 0; i < 600; i++)
        {
            Steer(0, 0x50, 0x4F);                                   // the arrows
            Steer(1, 0x04, 0x07);                                   // A and D
            m.RunFrame();
        }
        Assert.True(Car(0, Way) is > 20 and < 140 && Car(0, Lap) == 1, $"the first at {Car(0, Way)}");
        Assert.True(Car(1, Way) is > 20 and < 140 && Car(1, Lap) == 1, $"the second at {Car(1, Way)}");
        // the line list: at the bar the layers' scroll and the cars moved for the second half
        var list = m.Bus.Read32(0xFF01_0000 + 0x10);
        var regs = new HashSet<int>();
        for (var at = list; m.Bus.Read16(at) != 0xFFFF; at += 8)
        {
            Assert.Equal(119, m.Bus.Read16(at));
            regs.Add(m.Bus.Read16(at + 2));
        }
        Assert.Contains(0x110, regs);                               // (layer 0's scroll x)
        Assert.Contains(0x2000 + 36 * 32 + 4, regs);                // (the first car's x)
    }

    [Fact]
    public void On_Crossways_the_way_goes_up_over_itself_and_a_jump_throws_the_car_into_the_air()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var dir = drive.Dir;
        var program = File.ReadAllBytes(Path.Combine(dir, "grandslide.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "grandslide.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(uint at) => at is Dir or Way or Lap or Level or Air ? S(Cars + at) : L(Cars + at);
        for (var i = 0; i < 60; i++) m.RunFrame();
        for (var t = 0; t < 3; t++) { m.Input.KeyDown(0x4F); m.RunFrame(); m.Input.KeyUp(0x4F); m.RunFrame(); }   // the fourth track
        Dry(m, root.FullName);
        m.Input.KeyDown(0x2C);
        m.RunFrame();
        m.Input.KeyUp(0x2C);
        for (var i = 0; i < 190; i++) m.RunFrame();
        m.Input.KeyDown(0x1D);
        bool left = false, right = false, up = false, down = false, flew = false;
        var biggest = 0.0;
        for (var i = 0; i < 1300; i++)
        {
            var n = S(WaysN);
            var at = (uint)L(Ways) + (uint)((Car(Way) + 4) % n) * 8;
            var want = Math.Atan2((short)m.Bus.Read16(at + 2) - Car(Y) / 256.0, (short)m.Bus.Read16(at) - Car(X) / 256.0);
            var turn = ((int)(want / (2 * Math.PI) * 65536) - (Car(Dir) & 0xFFFF)) & 0xFFFF;
            if (turn >= 32768) turn -= 65536;
            bool l = turn < -1500, r = turn > 1500;
            if (l != left) { if (l) m.Input.KeyDown(0x50); else m.Input.KeyUp(0x50); left = l; }
            if (r != right) { if (r) m.Input.KeyDown(0x4F); else m.Input.KeyUp(0x4F); right = r; }
            m.RunFrame();
            if (Car(Level) == 1)
            {
                up = true;
                Assert.Equal(3, m.Bus.Read16(0xFF01_2000 + 36 * 32) >> 4 & 3);                  // over the bridge's deck
            }
            else if (up) down = true;
            if (Car(Air) > 0)
            {
                flew = true;
                biggest = Math.Max(biggest, m.Bus.Read32(0xFF01_2000 + 36 * 32 + 0x14) / 65536.0);   // bigger in the air
            }
        }
        Assert.True(up && down, "up on the bridge and down again");
        Assert.True(flew, "off a jump");
        Assert.InRange(biggest, 1.15, 1.5);
        Assert.Equal(2, Car(Lap));                                  // a lap round, the second begun
    }
}
