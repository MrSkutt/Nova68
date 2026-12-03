using Nova68.Core;

namespace Nova68.Tests;

public class BusTests
{
    [Fact]
    public void Ram_is_big_endian()
    {
        var bus = new Bus();
        bus.Write32(0x1000, 0x12345678);

        Assert.Equal(0x12, bus.Read8(0x1000));
        Assert.Equal(0x5678, bus.Read16(0x1002));
        Assert.Equal(0x12345678u, bus.Read32(0x1000));
    }

    [Fact]
    public void Rom_is_readable_but_not_writable()
    {
        var bus = new Bus();
        bus.LoadRom([0xCA, 0xFE, 0xBA, 0xBE]);
        bus.Write32(MemoryMap.RomBase, 0);

        Assert.Equal(0xCAFEBABEu, bus.Read32(MemoryMap.RomBase));
    }

    [Fact]
    public void Io_access_is_routed_to_attached_device()
    {
        var bus = new Bus();
        var dev = new FakeDevice();
        bus.Attach(MemoryMap.VideoRegs, dev);

        bus.Write16(MemoryMap.VideoRegs + 0x10, 0xABCD);

        Assert.Equal((0x10u, 0xABCDu, 2), dev.LastWrite);
        Assert.Equal(0x42, bus.Read8(MemoryMap.VideoRegs + 4));
    }

    [Fact]
    public void Unmapped_reads_return_zero()
    {
        var bus = new Bus();
        Assert.Equal(0u, bus.Read32(0x0800_0000));
        Assert.Equal(0u, bus.Read32(MemoryMap.AudioRegs));
    }

    [Fact]
    public void Frame_budget_matches_spec()
    {
        Assert.Equal(1_666_666, Timing.CyclesPerFrame);
    }

    private sealed class FakeDevice : IDevice
    {
        public (uint Offset, uint Value, int Size) LastWrite;
        public uint Read(uint offset, int size) => 0x42;
        public void Write(uint offset, uint value, int size) => LastWrite = (offset, value, size);
    }
}
