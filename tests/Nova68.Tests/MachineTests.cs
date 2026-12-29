using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class MachineTests
{
    [Fact]
    public void The_system_registers_end_where_they_end()
    {
        var r = new SystemRegisters();
        for (var at = 0u; at < 0x48; at++)                      // (also across the end: a program gone astray)
            foreach (var size in new[] { 1, 2, 4 }) { r.Read(at, size); r.Write(at, 0, size); }
        Assert.Equal(0u, r.Read(0x46, 4));
    }

    [Fact]
    public void Vblank_interrupt_is_level_triggered_until_acknowledged()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        m.System.Write(SystemRegisters.IrqEnable, 0x40, 4);

        m.System.Raise(Machine.VblankLevel);
        Assert.Equal(6, m.System.ActiveLevel);

        m.System.Write(SystemRegisters.IrqPending, 0x40, 4);
        Assert.Equal(0, m.System.ActiveLevel);
    }

    [Fact]
    public void Video_registers_read_back_and_report_size()
    {
        var v = new Video();
        v.Write(Video.Mode, 3, 2);
        v.Write(Video.Bitmap, 0x0012_3456, 4);
        v.Write(Video.Palette + 4, 0xFF11_2233, 4);

        Assert.Equal(3u, v.Read(Video.Mode, 2));
        Assert.Equal(1280u, v.Read(Video.Width, 2));
        Assert.Equal(720u, v.Read(Video.Height, 2));
        Assert.Equal(0x0012_3456u, v.Read(Video.Bitmap, 4));
        Assert.Equal(0x22u, v.Read(Video.Palette + 6, 1));

        v.Write(Video.Mode, 9, 2);                      // no such mode: 0
        Assert.Equal(0u, v.Read(Video.Mode, 2));
    }

    [Fact]
    public void Mode2_renders_rgb565()
    {
        var v = new Video();
        var ram = new byte[0x10000];
        v.Write(Video.Mode, 2, 2);
        v.Write(Video.Control, Video.ControlBitmapOn, 2);
        v.Write(Video.Bitmap, 0, 4);
        BinaryPrimitives.WriteUInt16BigEndian(ram, 0xF800);  // red
        BinaryPrimitives.WriteUInt16BigEndian(ram.AsSpan(2), 0x07E0); // green

        var output = new uint[Video.MaxWidth * Video.MaxHeight];
        // 640×360×2 bytes do not fit in 64 kB: the lines outside RAM are not drawn
        v.Render(ram, output);
        Assert.Equal(0xFFFF_0000u, output[0]);
        Assert.Equal(0xFF00_0000u, output[359 * 640]);

        ram = new byte[640 * 360 * 2];
        BinaryPrimitives.WriteUInt16BigEndian(ram, 0xF800);
        BinaryPrimitives.WriteUInt16BigEndian(ram.AsSpan(2), 0x07E0);
        v.Render(ram, output);
        Assert.Equal(0xFFFF_0000u, output[0]);
        Assert.Equal(0xFF00_FF00u, output[1]);
    }

    [Fact]
    public void Display_off_shows_backdrop()
    {
        var v = new Video();
        v.Write(Video.Backdrop, 0x0012_3456, 4);
        var output = new uint[Video.MaxWidth * Video.MaxHeight];
        v.Render(new byte[16], output);
        Assert.Equal(0xFF12_3456u, output[0]);
        Assert.Equal(0xFF12_3456u, output[320 * 180 - 1]);
    }
}
