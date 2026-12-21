using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Dark Corners (HD/examples/asm/darkcorners): the house seen from above, its walls rising round you, dark
/// but where the torch shines; the creatures that move only in the dark; the batteries, the key and the way out.</summary>
[Collection(nameof(CpuCollection))]
public class DarkCornersTests
{
    // its variables (offsets in its BSS)
    private const uint Frame = 0, Px = 16, Py = 20, Pdir = 24, State = 40, Battery = 42, TorchOn = 44, Health = 50,
        HasKey = 56, Creatures = 300, CrSize = 24;
    private const int Play = 1, Out = 3;
    private const int Cell = 16, PadX = 12, PadY = 11;

    private sealed class Game : IDisposable
    {
        private readonly string _dir = Directory.CreateTempSubdirectory("darkcorners").FullName;
        public readonly Machine M = new();
        private readonly uint _bss;

        public Game()
        {
            var root = new DirectoryInfo(AppContext.BaseDirectory);
            while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
            var file = Path.Combine(_dir, "darkcorners.n68");
            File.Copy(Path.Combine(root.FullName, "HD", "examples", "asm", "darkcorners", "darkcorners.n68"), file);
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

        // the screen's pixel's palette index, in the bitmap shown
        public int Pixel(int x, int y) => M.Bus.Ram[(int)(M.Bus.Read32(0xFF010004) + y * 320 + x)];

        public void Dispose()
        {
            M.Dispose();
            Directory.Delete(_dir, true);
        }
    }

    [Fact]
    public void You_walk_the_house_in_the_dark_the_torch_lighting_the_way_you_face_and_the_walls_stop_you()
    {
        using var g = new Game();
        Assert.Equal(0, g.S(State));                                // the title
        g.Tap(0x2C);
        Assert.Equal(Play, g.S(State));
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
        g.Tap(0x2C);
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
    public void A_battery_fills_the_torch_and_the_way_out_opens_only_with_the_key()
    {
        using var g = new Game();
        g.Tap(0x2C);
        g.SetS(Battery, 300);
        g.Put(27, 3, 0);                                            // on the kitchen's battery
        g.Frames(3);
        Assert.InRange(g.S(Battery), 795, 800);
        g.Put(37, 2, 0);                                            // the hatch in the cellar, no key
        g.Frames(10);
        Assert.Equal(Play, g.S(State));
        g.SetS(HasKey, 1);
        g.Put(36, 2, 0);
        g.Frames(3);
        g.Put(37, 2, 0);                                            // with it: out
        g.Frames(10);
        Assert.Equal(Out, g.S(State));
    }
}
