using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class SystemRomTests
{
    private const uint ProgramStart = 0x0010_0000;
    private const int Cols = 80;
    private const int Rows = 45;

    /// <summary>Startar maskinen med system-ROM:en och låter den gå klart med uppstarten.</summary>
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
    /// Lägger ett program i RAM och kör det. ROM:en väntar i STOP i tomgångsloopen,
    /// så nästa vblank-avbrott sparar den nya PC:n och RTE hoppar till programmet.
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

    /// <summary>
    /// Läser textskärmen genom att jämföra varje 8×8-ruta i framebuffern med
    /// ROM:ens typsnitt. Rutor i en enda färg blir mellanslag.
    /// </summary>
    private static string[] ReadText(Machine m)
    {
        var rom = m.Bus.Rom;
        var font = BinaryPrimitives.ReadUInt32BigEndian(rom.AsSpan(SystemRom.FontOffset)) - MemoryMap.RomBase;
        var glyphs = new Dictionary<ulong, char>();
        foreach (var c in Enumerable.Range(0x20, 0xE0).Concat(Enumerable.Range(0, 0x20)))
            glyphs.TryAdd(BinaryPrimitives.ReadUInt64BigEndian(rom.AsSpan((int)font + c * 8)), (char)c);

        var screen = (int)m.Video.Read(Video.Bitmap, 4);
        var lines = new string[Rows];
        for (var row = 0; row < Rows; row++)
        {
            var sb = new StringBuilder();
            for (var col = 0; col < Cols; col++)
            {
                var cell = screen + row * 8 * 640 + col * 8;
                var inks = new HashSet<byte>();
                for (var y = 0; y < 8; y++)
                for (var x = 0; x < 8; x++)
                    inks.Add(m.Bus.Ram[cell + y * 640 + x]);

                var ch = inks.Count == 1 ? ' ' : '¤';
                if (inks.Count == 2)
                    foreach (var ink in inks)
                    {
                        ulong bits = 0;
                        for (var y = 0; y < 8; y++)
                        for (var x = 0; x < 8; x++)
                            bits = bits << 1 | (m.Bus.Ram[cell + y * 640 + x] == ink ? 1ul : 0);
                        if (glyphs.TryGetValue(bits, out var g))
                        {
                            ch = g;
                            break;
                        }
                    }
                sb.Append(ch);
            }
            lines[row] = sb.ToString().TrimEnd();
        }
        return lines;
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
        var text = ReadText(m);

        Assert.Equal(640, m.Video.ScreenWidth);
        Assert.Equal("  N O V A   6 8", text[1]);
        Assert.Equal("  68040 · 100 MHz · 128 MB RAM", text[3]);
        Assert.Equal("  System-ROM 0.1", text[4]);
        Assert.Equal("  Klar.", text[6]);
        // Startskärmen ritas bara med bakgrund 0 och textfärgerna 3, 14 och 15.
        var screen = (int)m.Video.Read(Video.Bitmap, 4);
        var used = m.Bus.Ram.AsSpan(screen, 640 * 360).ToArray().Distinct().Order();
        Assert.Equal(new byte[] { 0, 3, 14, 15 }, used);

        // Vblank- och TRAP #1-vektorerna pekar in i ROM:en.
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
        ], "Hej åäö! €");

        Assert.Equal("     Hej åäö! ?", ReadText(m)[10]);
        Assert.Equal((15u << 16) | 10, m.Cpu[CpuRegister.D7]);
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
            0x7063, 0x4E41,                         // okänd funktion 99
            0x2C00,                                 // move.l  d0,d6
            0x60FE,
        ]);

        Assert.Equal("DEADBEEF -123456", ReadText(m)[0]);
        Assert.Equal(0xFFFF_FFFFu, m.Cpu[CpuRegister.D6]);
        Assert.Equal(8u, m.Cpu[CpuRegister.D2]); // bevarat genom alla anrop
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

        var text = ReadText(m);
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

        Assert.Equal("*** Undantag 4 (otillåten instruktion) vid $00100000 ***", ReadText(m)[8]);
    }
}
