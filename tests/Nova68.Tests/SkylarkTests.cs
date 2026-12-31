using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>Skylark (HD/examples/asm/skylark), the flying game's first step: the course can be flown, nothing is ever hit, the
/// land has no gaps in it, and hardly a frame is missed.</summary>
[Collection(nameof(CpuCollection))]
public class SkylarkTests
{
    private const byte Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52, Z = 0x1D, X = 0x1B, Escape = 0x29;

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
        private readonly string _dir = Directory.CreateTempSubdirectory("nova68-skylark").FullName;
        private readonly HashSet<byte> _held = [];
        public readonly Machine M = new();

        /// <param name="ship">Whether the ship's own file is there, or only the one in the program.</param>
        public Flight(bool ship = true)
        {
            File.WriteAllBytes(Path.Combine(_dir, "skylark.n68"), _program.Output);
            if (ship) File.Copy(Path.Combine(Folder, "skylark.n68m"), Path.Combine(_dir, "skylark.n68m"));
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

        /// <summary>Pixels of the page that is shown which are as the sea behind it all, with land of one colour all round them.</summary>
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
                    if (page[o] == 0 && page[o - 1] is var c and > 7 && page[o + 1] == c && page[o - 640] == c && page[o + 640] == c) gaps++;
                }
            return gaps;
        }

        public void Dispose()
        {
            M.Dispose();
            Directory.Delete(_dir, true);
        }
    }

    [Fact]
    public void The_course_is_flown_through_all_its_rings_and_again()
    {
        using var f = new Flight();
        int least = int.MaxValue, gaps = 0;
        for (var i = 0; i < 4500 && f.Long("best") == 0; i++)
        {
            f.Fly();
            least = Math.Min(least, f.High);
            if (i % 200 == 199) gaps += f.Gaps();
        }
        Assert.InRange((int)f.Long("best"), 60 * 60, 68 * 60);          // a little more than a minute
        Assert.Equal(0, f.Word("next_ring"));                           // and the first is the next again
        Assert.InRange(least, 300, 100_000);
        Assert.InRange((int)f.Long("missed"), 0, 30);                   // (of some 3,800)
        Assert.InRange(gaps, 0, 2);
    }

    [Fact]
    public void The_arrow_keys_turn_and_climb_and_two_keys_change_the_speed()
    {
        using var f = new Flight(ship: false);                          // (the ship in the program itself)
        Assert.NotEqual(0u, f.Long("ship_object"));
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
        Assert.InRange(f.Signed("pos_z") - z, 8_000, 40_000);
        f.Hold(Z, true); f.Frames(200);
        Assert.InRange(f.Long("speed") >> 8, 1650u, 1700u);
        f.Hold(Z, false); f.Hold(X, true); f.Frames(250);
        Assert.InRange(f.Long("speed") >> 8, 520u, 560u);
    }

    [Fact]
    public void It_never_flies_into_the_ground_or_out_of_the_sky()
    {
        using var f = new Flight();
        f.Hold(Z, true); f.Hold(Down, true);                            // straight down, as fast as it can, over hills and mountains
        for (var i = 0; i < 1500; i++) { f.Frames(1); Assert.InRange(f.High, 300, 100_000); }
        Assert.InRange(f.High, 300, 4_000);
        f.Hold(Down, false); f.Hold(Up, true);
        for (var i = 0; i < 600; i++) { f.Frames(1); Assert.InRange(f.Signed("pos_z"), 0, 50_000); }
        Assert.InRange(f.Signed("pos_z"), 44_000, 50_000);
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
