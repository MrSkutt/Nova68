using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class SystemRomTests
{
    private const uint ProgramStart = 0x0010_0000;

    /// <summary>Starts the machine with the system ROM and lets it finish starting up.</summary>
    private static Machine Boot()
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++)
            m.RunFrame();
        return m;
    }

    /// <summary>
    /// Puts a program in RAM and runs it. The ROM waits in STOP in its idle loop,
    /// so the next vblank interrupt saves the new PC and RTE jumps to the program.
    /// </summary>
    private static Machine RunProgram(ushort[] code, string? text = null, int frames = 3)
    {
        var m = Boot();
        var a = ProgramStart;
        foreach (var w in code)
        {
            m.Bus.Write16(a, w);
            a += 2;
        }
        if (text is not null)
            foreach (var b in Encoding.UTF8.GetBytes(text + "\0"))
                m.Bus.Write8(a++, b);

        m.Cpu[CpuRegister.PC] = ProgramStart;
        for (var i = 0; i < frames; i++)
            m.RunFrame();
        return m;
    }

    [Fact]
    public void Header_has_magic_version_and_font()
    {
        var rom = SystemRom.Load();
        uint L(int offset) => BinaryPrimitives.ReadUInt32BigEndian(rom.AsSpan(offset));

        Assert.Equal(SystemRom.Magic, L(SystemRom.MagicOffset));
        Assert.Equal(1u, L(SystemRom.VersionOffset));
        Assert.InRange(L(SystemRom.PcOffset), MemoryMap.RomBase + 0x20, MemoryMap.RomBase + (uint)rom.Length);
        Assert.Equal(MemoryMap.RomBase + (uint)rom.Length - 256 * 8, L(SystemRom.FontOffset));
        Assert.Equal(0x0010_0000u, L(SystemRom.FreeRamOffset));
    }

    [Fact]
    public void Boot_shows_text_screen_in_mode_1()
    {
        using var m = Boot();
        var text = TextScreen.Read(m);

        Assert.Equal(640, m.Video.ScreenWidth);
        Assert.Equal("  N O V A   6 8", text[1]);
        Assert.Equal("  68040 · 100 MHz · 128 MB RAM", text[3]);
        Assert.Equal("  System ROM 0.1", text[4]);
        Assert.Equal("  Ready.", text[6]);
        // The start screen is drawn with only background 0 and text colours 3, 14 and 15.
        var screen = (int)m.Video.Read(Video.Bitmap, 4);
        var used = m.Bus.Ram.AsSpan(screen, 640 * 360).ToArray().Distinct().Order();
        Assert.Equal(new byte[] { 0, 3, 14, 15 }, used);

        // The vblank and TRAP #1 vectors point into the ROM.
        Assert.Equal(MemoryMap.RomBase, m.Bus.Read32(0x78) & 0xFFF0_0000);
        Assert.Equal(MemoryMap.RomBase, m.Bus.Read32(0x84) & 0xFFF0_0000);
    }

    [Fact]
    public void Print_decodes_utf8_and_moves_cursor()
    {
        using var m = RunProgram(
        [
            0x7003, 0x7205, 0x740A, 0x4E41, // Locate 5, 10
            0x41FA, 0x000E,                 // lea     str(pc),a0
            0x7002, 0x4E41,                 // Print
            0x7009, 0x4E41,                 // GetCursor
            0x2E00,                         // move.l  d0,d7
            0x60FE,                         // bra.s   *
        ], "Hello åäö! €");

        Assert.Equal("     Hello åäö! ?", TextScreen.Read(m)[10]);
        Assert.Equal((17u << 16) | 10, m.Cpu[CpuRegister.D7]);
    }

    [Fact]
    public void Numbers_and_preserved_registers()
    {
        using var m = RunProgram(
        [
            0x7003, 0x7200, 0x7400, 0x4E41,         // Locate 0, 0
            0x223C, 0xDEAD, 0xBEEF, 0x7408, 0x7007, // PrintHex $DEADBEEF, 8 siffror
            0x4E41,
            0x7220, 0x7001, 0x4E41,                 // PutChar ' '
            0x223C, 0xFFFE, 0x1DC0, 0x7008, 0x4E41, // PrintDec -123456
            0x7063, 0x4E41,                         // unknown function 99
            0x2C00,                                 // move.l  d0,d6
            0x60FE,
        ]);

        Assert.Equal("DEADBEEF -123456", TextScreen.Read(m)[0]);
        Assert.Equal(0xFFFF_FFFFu, m.Cpu[CpuRegister.D6]);
        Assert.Equal(8u, m.Cpu[CpuRegister.D2]); // preserved through all calls
        Assert.Equal(0xFFFE_1DC0u, m.Cpu[CpuRegister.D1]);
    }

    [Fact]
    public void Printing_past_last_row_scrolls()
    {
        using var m = RunProgram(
        [
            0x7003, 0x7200, 0x742C, 0x4E41, // Locate 0, 44
            0x41FA, 0x0008,                 // lea     str(pc),a0
            0x7002, 0x4E41,                 // Print
            0x60FE,
        ], "A\nB");

        var text = TextScreen.Read(m);
        Assert.Equal("  N O V A   6 8", text[0]);
        Assert.Equal("A", text[43]);
        Assert.Equal("B", text[44]);
    }

    [Fact]
    public void WaitVbl_returns_after_next_vblank()
    {
        using var m = RunProgram(
        [
            0x7006, 0x4E41, 0x2C00, // WaitVbl → d6
            0x7006, 0x4E41, 0x2E00, // WaitVbl → d7
            0x60FE,
        ], frames: 4);

        Assert.Equal(m.Cpu[CpuRegister.D6] + 1, m.Cpu[CpuRegister.D7]);
    }

    [Fact]
    public void Unhandled_exception_shows_vector_and_pc()
    {
        using var m = RunProgram([0x4AFC]); // illegal

        Assert.Equal("*** Exception 4 (illegal instruction) at $00100000 ***", TextScreen.Read(m)[8]);
    }
}
