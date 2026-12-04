using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

public class BlitterTests
{
    private readonly byte[] _ram = new byte[0x10000];
    private readonly Blitter _b;

    public BlitterTests() => _b = new Blitter(_ram) { Clock = () => 0 };

    private void Set(uint reg, uint value, int size) => _b.Write(reg, value, size);

    private void Rect(uint src, int srcStride, uint dst, int dstStride, int w, int h, int format = 0, int flags = 0)
    {
        Set(Blitter.Src, src, 4);
        Set(Blitter.SrcStride, (uint)srcStride, 4);
        Set(Blitter.Dst, dst, 4);
        Set(Blitter.DstStride, (uint)dstStride, 4);
        Set(Blitter.Width, (uint)w, 2);
        Set(Blitter.Height, (uint)h, 2);
        Set(Blitter.Format, (uint)format, 2);
        Set(Blitter.Flags, (uint)flags, 2);
    }

    private void Run(uint command)
    {
        Set(Blitter.Command, command, 4);
        _b.Finish();
    }

    private ushort W16(int at) => BinaryPrimitives.ReadUInt16BigEndian(_ram.AsSpan(at));

    [Fact]
    public void Fill_writes_only_the_rectangle()
    {
        Rect(0, 0, 0x1000 + 2 * 16 + 3, 16, 4, 2);
        Set(Blitter.FillColour, 7, 4);
        Run(Blitter.CmdFill);

        Assert.Equal(7, _ram[0x1000 + 2 * 16 + 3]);
        Assert.Equal(7, _ram[0x1000 + 3 * 16 + 6]);
        Assert.Equal(0, _ram[0x1000 + 2 * 16 + 7]);
        Assert.Equal(0, _ram[0x1000 + 4 * 16 + 3]);
        Assert.Equal(0, _ram[0x1000 + 2 * 16 + 2]);
    }

    [Fact]
    public void Copy_with_mask_and_flip()
    {
        byte[] src = [1, 0, 2, 3]; // one row, colour 0 is the mask
        src.CopyTo(_ram, 0x100);
        Array.Fill(_ram, (byte)9, 0x200, 4);
        Rect(0x100, 4, 0x200, 4, 4, 1, flags: Blitter.FlagMask | Blitter.FlagFlipX);
        Set(Blitter.MaskColour, 0, 4);
        Run(Blitter.CmdCopy);

        Assert.Equal(new byte[] { 3, 2, 9, 1 }, _ram[0x200..0x204]);
    }

    [Fact]
    public void Overlapping_copy_scrolls_in_place()
    {
        for (var i = 0; i < 4 * 8; i++) _ram[0x300 + i] = (byte)(i / 8 + 1); // rows 1, 2, 3, 4
        Rect(0x300 + 8, 8, 0x300, 8, 8, 3); // rows 1–3 up one row
        Run(Blitter.CmdCopy);

        Assert.Equal(new byte[] { 2, 3, 4, 4 }, new[] { _ram[0x300], _ram[0x308], _ram[0x310], _ram[0x318] });
    }

    [Fact]
    public void Scaling_uses_the_nearest_pixel()
    {
        byte[] src = [1, 2, 3, 4]; // 2 × 2
        src.CopyTo(_ram, 0x100);
        Rect(0x100, 2, 0x400, 4, 4, 4);
        Set(Blitter.SrcWidth, 2, 2);
        Set(Blitter.SrcHeight, 2, 2);
        Run(Blitter.CmdCopy);

        Assert.Equal(new byte[] { 1, 1, 2, 2 }, _ram[0x400..0x404]);
        Assert.Equal(new byte[] { 1, 1, 2, 2 }, _ram[0x404..0x408]);
        Assert.Equal(new byte[] { 3, 3, 4, 4 }, _ram[0x408..0x40C]);
    }

    [Fact]
    public void Rgb565_fill_blends_with_alpha()
    {
        BinaryPrimitives.WriteUInt16BigEndian(_ram.AsSpan(0x500), 0x0000); // black
        Rect(0, 0, 0x500, 2, 1, 1, format: Blitter.Format16, flags: Blitter.FlagBlend);
        Set(Blitter.FillColour, 0xFFFF, 4);  // white
        Set(Blitter.Alpha, 128, 2);
        Run(Blitter.CmdFill);

        // 31 · 128 / 255 ≈ 16, 63 · 128 / 255 ≈ 32
        Assert.Equal((ushort)(16 << 11 | 32 << 5 | 16), W16(0x500));
    }

    [Fact]
    public void Busy_until_done_and_a_new_command_finishes_the_old_one()
    {
        var finished = 0;
        _b.Finished += () => finished++;
        Rect(0, 0, 0x600, 10, 10, 10);
        Set(Blitter.FillColour, 5, 4);
        Set(Blitter.Command, Blitter.CmdFill, 4);

        Assert.True(_b.Busy);
        Assert.Equal(1u, _b.Read(Blitter.Command, 4));
        Assert.Equal(Blitter.SetupCycles + 100 * Blitter.CyclesPerPixel, _b.DoneAt);
        Assert.Equal(0, _ram[0x600]); // nothing written yet

        Set(Blitter.FillColour, 6, 4);
        Set(Blitter.Command, Blitter.CmdFill, 4); // the first fill is done at once
        Assert.Equal(1, finished);
        Assert.Equal(5, _ram[0x600]);

        _b.Finish();
        Assert.Equal(2, finished);
        Assert.Equal(6, _ram[0x600]);
        Assert.Equal(0u, _b.Read(Blitter.Command, 4));
    }
}

[Collection(nameof(CpuCollection))]
public class BlitterTimingTests
{
    [Fact]
    public void Cpu_runs_while_the_blitter_works_and_level_3_is_raised()
    {
        ushort[] code =
        [
            0x41F9, 0xFF02, 0x0000,         // lea     $ff020000,a0
            0x217C, 0x0010, 0x0000, 0x000C, // move.l  #$100000,$c(a0)     destination
            0x217C, 0x0000, 0x0064, 0x0010, // move.l  #100,$10(a0)        stride
            0x317C, 0x0064, 0x0014,         // move.w  #100,$14(a0)        width
            0x317C, 0x0064, 0x0016,         // move.w  #100,$16(a0)        height
            0x217C, 0x0000, 0x0007, 0x0024, // move.l  #7,$24(a0)          fill colour
            0x7E00,                         // moveq   #0,d7
            0x20BC, 0x0000, 0x0001,         // move.l  #1,(a0)             fill
            0x5287,                         // w: addq.l #1,d7
            0x0828, 0x0000, 0x0003,         //    btst  #0,3(a0)           busy?
            0x66F6,                         //    bne.s w
            0x1C39, 0x0010, 0x0000,         // move.b  $100000,d6
            0x60FE,                         // bra.s   *
        ];
        var rom = new byte[8 + code.Length * 2];
        BinaryPrimitives.WriteUInt32BigEndian(rom, 0x0001_0000);
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), MemoryMap.RomBase + 8);
        for (var i = 0; i < code.Length; i++)
            BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(8 + i * 2), code[i]);

        using var m = new Machine();
        m.LoadRom(rom);
        m.Reset();
        m.RunFrame();

        Assert.True(m.Cpu[CpuRegister.D7] > 100, $"only {m.Cpu[CpuRegister.D7]} polls: the blitter did not run alongside");
        Assert.Equal(7u, m.Cpu[CpuRegister.D6] & 0xFF);    // the result was there once the busy bit cleared
        Assert.Equal(7, m.Bus.Ram[0x100000 + 99 * 100 + 99]);
        Assert.NotEqual(0u, m.System.Read(SystemRegisters.IrqPending, 4) & (1u << Machine.BlitterLevel));
    }
}
