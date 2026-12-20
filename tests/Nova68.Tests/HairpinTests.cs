using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Hairpin (HD/examples/asm/hairpin): a racing game seen from above, on tracks bigger than the screen.</summary>
[Collection(nameof(CpuCollection))]
public class HairpinTests
{
    // The game's variables at the start of its BSS (see hairpin.s)
    private const uint Frame = 0, RaceT = 8, CamX = 12, CamY = 16, Ways = 32, State = 60, WaysN = 64, Cars = 198;
    private const uint CarSize = 76, X = 0, Y = 4, Fwd = 16, Dir = 24, Way = 32, Lap = 34, Done = 40, Best = 56, Level = 70, Air = 72;
    private const int Title = 0, Count = 1, Race = 2, Results = 4;
    private const uint Time = 60;

    // The game alone on a drive of its own, so that its records (hairpin.rec) are written there and not beside it
    private sealed class GameDrive : IDisposable
    {
        public readonly string Dir = Directory.CreateTempSubdirectory("hairpin").FullName;

        public GameDrive(string root) =>
            File.Copy(Path.Combine(root, "HD", "examples", "asm", "hairpin", "hairpin.n68"), Path.Combine(Dir, "hairpin.n68"));

        public void Dispose() => Directory.Delete(Dir, true);
    }

    // hairpin.rec: "HPR1", then for each of 16 tracks its record lap and race in frames (0 = none)
    private static byte[] Records(params (uint Lap, uint Race)[] tracks)
    {
        var data = new byte[4 + 16 * 8];
        BinaryPrimitives.WriteUInt32BigEndian(data, 0x48505231);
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
        var program = File.ReadAllBytes(Path.Combine(dir, "hairpin.n68"));
        uint Header(int at) => BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(at));
        var bss = 0x100000 + Header(2) + Header(6);
        // the records before: a lap no one can beat, a race anyone can, on the first track; the second's left as they are
        File.WriteAllBytes(Path.Combine(dir, "hairpin.rec"), Records((1, 99_999), (1234, 5678)));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "hairpin.n68";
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

        // The records kept: the race's beaten by yours, the lap's not; the other tracks' as they were
        m.RunFrame();
        var kept = File.ReadAllBytes(Path.Combine(dir, "hairpin.rec"));
        Assert.Equal(Records((1, (uint)Car(0, Time)), (1234, 5678)), kept);
    }

    [Fact]
    public void A_controllers_triggers_are_the_gas_and_the_brake_as_far_as_they_are_pressed()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        using var drive = new GameDrive(root.FullName);
        var dir = drive.Dir;
        var program = File.ReadAllBytes(Path.Combine(dir, "hairpin.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        int Speed(Machine m) => (int)m.Bus.Read32(bss + Cars + Fwd);
        int Run(short gas)
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "hairpin.n68";
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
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
        var program = File.ReadAllBytes(Path.Combine(dir, "hairpin.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "hairpin.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(int car, uint at) => at is Dir or Way or Lap or Done ? S(Cars + (uint)car * CarSize + at) : L(Cars + (uint)car * CarSize + at);
        void Tap(int key) { m.Input.KeyDown(key); m.RunFrame(); m.Input.KeyUp(key); m.RunFrame(); }
        for (var i = 0; i < 60; i++) m.RunFrame();
        Tap(0x51);                                                  // Down: two players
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
        var program = File.ReadAllBytes(Path.Combine(dir, "hairpin.n68"));
        var bss = 0x100000 + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(6));
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "hairpin.n68";
        m.Reset();
        int S(uint at) => (short)m.Bus.Read16(bss + at);
        int L(uint at) => (int)m.Bus.Read32(bss + at);
        int Car(uint at) => at is Dir or Way or Lap or Level or Air ? S(Cars + at) : L(Cars + at);
        for (var i = 0; i < 60; i++) m.RunFrame();
        for (var t = 0; t < 3; t++) { m.Input.KeyDown(0x4F); m.RunFrame(); m.Input.KeyUp(0x4F); m.RunFrame(); }   // the fourth track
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
