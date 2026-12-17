using System.Buffers.Binary;
using System.Numerics;
using System.Reflection;
using Nova68.Assembler;

namespace Nova68.Editor;

/// <summary>
/// The cycles of the lines chosen, on the 68040 as Nova 68's CPU counts them (Musashi's table for it,
/// tools/make_cycles.py: Assets/cycles_68040.bin, a byte an opcode), shown in the status bar. The
/// instructions are those the lines were assembled into (a macro's too), read from the program the
/// check as it is typed made; movem's registers add theirs. A branch is counted as taken, and a loop
/// once round: how many times it goes round the program decides.
/// </summary>
public static class Cycles
{
    private static readonly Lazy<byte[]> Table = new(() =>
    {
        using var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("Nova68.Cycles68040");
        var table = new byte[0x10000];
        stream?.ReadExactly(table);
        return table;
    });

    private const int MovemPerRegister = 1 << 2;     // (m68k_in.c: count << CYC_MOVEM_W or _L, both 2 on the
                                                     // 68040; its shifts add nothing there, as on the 68020)
    private const int ProgramHeader = 28;            // (a program's header before its text)

    /// <summary>The cycles of the instruction <paramref name="opcode"/> (its first word).</summary>
    public static int Of(ushort opcode) => Table.Value[opcode];

    public sealed record Count(int Instructions, long Cycles);

    /// <summary>The instructions lines <paramref name="from"/> to <paramref name="to"/> (from 1) of
    /// <paramref name="file"/> were assembled into and their cycles, or null if they were none;
    /// <paramref name="lineText"/> gives a line's text (data in the code, dc and incbin, left out).</summary>
    public static Count? OfLines(AssemblyResult program, string file, int from, int to, Func<int, string?> lineText)
    {
        if (!program.Success || program.Output.Length < ProgramHeader) return null;
        var image = program.Output.AsSpan(ProgramHeader);
        var addresses = program.Lines
            .Where(l => l.Line >= from && l.Line <= to && l.Address < program.TextSize && string.Equals(l.File, file, StringComparison.Ordinal))
            .Where(l => !IsData(lineText(l.Line)))
            .Select(l => l.Address).Distinct().ToList();
        if (addresses.Count == 0) return null;
        long cycles = 0;
        foreach (var a in addresses)
        {
            if (a + 2 > image.Length) continue;
            var op = BinaryPrimitives.ReadUInt16BigEndian(image[(int)a..]);
            cycles += Of(op);
            if ((op & 0xFB80) == 0x4880 && (op & 0x38) != 0 && a + 4 <= image.Length)   // movem: each register moved
                                                                                // (with Dn it is ext)
                cycles += MovemPerRegister * BitOperations.PopCount(BinaryPrimitives.ReadUInt16BigEndian(image[((int)a + 2)..]));
        }
        return new Count(addresses.Count, cycles);
    }

    private static bool IsData(string? line)
    {
        if (line is null) return false;
        foreach (var t in AsmSyntax.Tokenize(line))
            if (t.Kind is TokenKind.Directive or TokenKind.Mnemonic)
                return t.Kind == TokenKind.Directive;
        return false;
    }

    /// <summary>The count as the status bar says it: cycles, the time at the CPU's speed, a frame's share.</summary>
    public static string Say(Count count, int lines)
    {
        var micro = count.Cycles * 1_000_000.0 / Nova68.Core.Timing.CpuHz;
        var frame = count.Cycles * 100.0 / Nova68.Core.Timing.CyclesPerFrame;
        return $"{lines} line{(lines == 1 ? "" : "s")}: {count.Instructions} instruction{(count.Instructions == 1 ? "" : "s")}, " +
               $"{count.Cycles} cycles, {micro:0.##} µs, {frame:0.###} % of a frame (branches as taken, loops once round)";
    }
}
