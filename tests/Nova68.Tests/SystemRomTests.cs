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
        Assert.Equal(21u, L(SystemRom.VersionOffset));
        Assert.InRange(L(SystemRom.PcOffset), MemoryMap.RomBase + 0x20, MemoryMap.RomBase + (uint)rom.Length);
        Assert.Equal(MemoryMap.RomBase + (uint)rom.Length - 256 * 8, L(SystemRom.FontOffset));
        Assert.Equal(0x0010_0000u, L(SystemRom.FreeRamOffset));
    }

    [Fact]
    public void WaitVbl_is_woken_by_a_vblank_that_comes_just_before_its_STOP()
    {
        // moveq #6,d0 / trap #1 (WaitVbl) / addq.l #1,$200000 / bra.s the first
        using var m = RunProgram([0x7006, 0x4E41, 0x52B9, 0x0020, 0x0000, 0x60F4]);
        uint Waited() => m.Bus.Read32(0x200000);
        uint Frame() => m.Bus.Read32(0xFF000018);
        var before = Waited();
        for (var i = 0; i < 10; i++) m.RunFrame();
        Assert.Equal(before + 10, Waited());

        before = Waited();
        for (var i = 0; i < 1000 && Waited() == before; i++) m.Step();                         // a frame begins, the program goes round
        for (var i = 0; i < 1000 && m.Bus.Read16(m.Cpu[CpuRegister.PC]) != 0x4E72; i++) m.Step();
        Assert.Equal(0x4E72, m.Bus.Read16(m.Cpu[CpuRegister.PC]));                             // STOP is next
        before = Waited();
        var frame = Frame();
        m.System.Raise(Machine.VblankLevel);
        for (var i = 0; i < 1000 && Waited() == before && Frame() == frame; i++) m.Step();
        Assert.Equal(frame, Frame());                                                          // (not slept through until the next)
        Assert.Equal(before + 1, Waited());
    }

    [Fact]
    public void Boot_shows_text_screen_in_mode_1()
    {
        using var m = Boot();
        var text = TextScreen.Read(m);

        Assert.Equal(640, m.Video.ScreenWidth);
        Assert.Equal("  N O V A   6 8", text[1]);
        Assert.Equal("  68040 · 100 MHz · 128 MB RAM", text[3]);
        // … its version the latest the changelog tells of (the text was once left behind)
        var root = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(root, "Nova68.slnx"))) root = Path.GetDirectoryName(root)!;
        var log = File.ReadAllText(Path.Combine(root, "CHANGELOG.md"));
        var latest = System.Text.RegularExpressions.Regex.Matches(log, @"ROM 0\.(\d+)").Max(r => int.Parse(r.Groups[1].Value));
        Assert.Equal($"  System ROM 0.{latest}", text[4]);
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

[Collection(nameof(CpuCollection))]
public class ProgramListTests
{
    private static void Press(Machine m, int key)
    {
        m.Input.KeyDown(key);
        m.RunFrame();
        m.Input.KeyUp(key);
        m.RunFrame();
    }

    [Fact]
    public void The_rom_lists_the_drive_and_starts_a_program()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-list").FullName;
        try
        {
            // A program in a folder: it writes $600D to $3F00000 and waits
            var program = Nova68.Assembler.M68kAssembler.AssembleText("""
                        text
                start:  move.l  #$600D,$3F00000
                .wait:  bra.s   .wait
                """, "p.s");
            Directory.CreateDirectory(Path.Combine(dir, "games"));
            File.WriteAllBytes(Path.Combine(dir, "games", "good.n68"), program.Output);
            // A program in a folder reads a file beside it: it runs in its own folder
            var reader = Nova68.Assembler.M68kAssembler.AssembleText("""
                        text
                start:  lea     name(pc),a0
                        lea     $3F00100,a1
                        moveq   #16,d1
                        moveq   #17,d0                  ; ROM_LOAD
                        trap    #1
                        move.l  d0,$3F00004
                .wait:  bra.s   .wait
                name:   dc.b    "data.txt",0
                """, "r.s");
            File.WriteAllBytes(Path.Combine(dir, "games", "reader.n68"), reader.Output);
            File.WriteAllText(Path.Combine(dir, "games", "data.txt"), "hello");
            File.WriteAllBytes(Path.Combine(dir, "alpha.n68"), program.Output);
            File.WriteAllText(Path.Combine(dir, "notes.txt"), "not a program");
            Directory.CreateDirectory(Path.Combine(dir, ".hidden"));

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            var screen = TextScreen.Read(m);
            // The folders first, then the programs; other files and hidden folders are left out
            Assert.Contains(screen, l => l.Contains("The drive: /"));
            Assert.Equal("games/", screen[9].Trim());
            Assert.Equal("alpha.n68", screen[10].Trim());
            Assert.DoesNotContain(screen, l => l.Contains("notes") || l.Contains("hidden"));

            Press(m, 0x28);                                         // Return: into games/
            Assert.Contains(TextScreen.Read(m), l => l.Contains("The drive: /games/"));
            Assert.Equal("good.n68", TextScreen.Read(m)[9].Trim());
            Press(m, 0x2A);                                         // Backspace: back
            Assert.Contains(TextScreen.Read(m), l => l.TrimEnd().EndsWith("The drive: /"));
            Press(m, 0x51);                                         // Down to alpha.n68 …
            Press(m, 0x28);                                         // … and start it
            for (var i = 0; i < 5; i++) m.RunFrame();
            Assert.Equal(0x600Du, m.Bus.Read32(0x3F00000));

            // From the list again (reset), into games/ and the reader
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            Press(m, 0x28);                                         // games/
            Press(m, 0x51);                                         // good.n68 → reader.n68
            Press(m, 0x28);
            for (var i = 0; i < 5; i++) m.RunFrame();
            Assert.Equal(5u, m.Bus.Read32(0x3F00004));             // "hello"
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}
