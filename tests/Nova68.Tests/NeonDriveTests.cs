using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class NeonDriveTests
{
    // The game's variables at the start of its BSS (see neondrive.s)
    private const uint CamZ = 4, Speed = 12, State = 44, TimeLeft = 56;
    private const int Row = 2048, AtlasRows = 400;

    [Fact]
    public void The_road_is_drawn_line_by_line_from_the_atlas_and_a_race_runs()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var dir = Path.Combine(root.FullName, "HD", "examples", "asm", "neondrive");
        var program = File.ReadAllBytes(Path.Combine(dir, "neondrive.n68"));
        uint Header(int at) => BinaryPrimitives.ReadUInt32BigEndian(program.AsSpan(at));
        var bss = 0x100000 + Header(2) + Header(6);
        var atlas = bss + Header(10) - AtlasRows * Row;          // the last thing in the BSS

        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "neondrive.n68";
        m.Reset();
        for (var i = 0; i < 120; i++) m.RunFrame();

        // The line list: from the first line of road to the bottom, every line points into the atlas
        // (a line of it, as "line y shows line y" wants) and is scrolled
        var list = m.Bus.Read32(0xFF01_0000 + 0x10);
        var bitmaps = new Dictionary<int, uint>();
        var scrolled = new HashSet<int>();
        for (var at = list; m.Bus.Read16(at) != 0xFFFF; at += 8)
        {
            int line = m.Bus.Read16(at), reg = m.Bus.Read16(at + 2) & 0x3FFF;
            var value = m.Bus.Read32(at + 4);
            if (reg == 0x04) bitmaps[line] = value;
            if (reg == 0x30) scrolled.Add(line);
        }
        var top = bitmaps.Keys.Min();
        Assert.InRange(top, 40, 120);                           // the horizon, give or take a hill
        for (var y = top; y < 180; y++)
        {
            Assert.True(bitmaps.ContainsKey(y), $"line {y}");
            Assert.Contains(y, scrolled);
            var shown = bitmaps[y] + (uint)(y * Row);
            Assert.InRange(shown, atlas, atlas + (AtlasRows - 1) * Row);
            Assert.Equal(0u, (shown - atlas) % Row);
        }
        // the road gets wider towards the bottom
        Assert.True(bitmaps[179] + 179 * Row > bitmaps[top + 4] + (uint)((top + 4) * Row));

        // A race: three, two, one, then the gas held
        Assert.Equal(0, m.Bus.Read16(bss + State));             // the title
        m.Input.KeyDown(0x2C);
        m.RunFrame();
        m.Input.KeyUp(0x2C);
        for (var i = 0; i < 100; i++) m.RunFrame();
        Assert.Equal(1, m.Bus.Read16(bss + State));             // counting down, standing still
        Assert.Equal(0u, m.Bus.Read32(bss + Speed));
        for (var i = 0; i < 100; i++) m.RunFrame();
        Assert.Equal(2, m.Bus.Read16(bss + State));
        var z = m.Bus.Read32(bss + CamZ);
        m.Input.KeyDown(0x1D);                                  // Z: the gas
        for (var i = 0; i < 300; i++) m.RunFrame();
        Assert.InRange((int)m.Bus.Read32(bss + Speed) / 256, 100, 200);
        Assert.NotEqual(z, m.Bus.Read32(bss + CamZ));
        Assert.InRange((int)m.Bus.Read16(bss + TimeLeft), 30 * 60, 45 * 60 - 250);
    }
}
