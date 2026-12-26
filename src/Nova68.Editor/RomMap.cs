using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>
/// The system ROM's routines by address, for the profiler: its source (copied beside the editor) assembled with the built-in
/// assembler, which gives the ROM's very bytes. If the source is not there, or is not the ROM the machine runs, there are no
/// names, and the ROM is "System ROM" as a whole.
/// </summary>
public sealed class RomMap
{
    private readonly uint[] _starts;
    private readonly string[] _names;

    private RomMap(uint[] starts, string[] names) => (_starts, _names) = (starts, names);

    private static readonly Lazy<RomMap?> Built = new(() => Build(Path.Combine(AppContext.BaseDirectory, "rom", "nova68.s"), Builder.SdkPath));

    /// <summary>The ROM's map, assembled the first time it is asked for; null if it cannot be.</summary>
    public static RomMap? Shared => Built.Value;

    /// <summary>The ROM's map from its source, if that assembles to the ROM the machine runs.</summary>
    public static RomMap? Build(string source, string sdk)
    {
        if (!File.Exists(source)) return null;
        try
        {
            var options = new AssemblerOptions { Format = OutputFormat.Raw };
            options.IncludePaths.Add(sdk);
            var r = M68kAssembler.AssembleFile(source, options);
            if (!r.Success || !r.Output.AsSpan().SequenceEqual(SystemRom.Load())) return null;
            var routines = r.Labels
                .Order(StringComparer.Ordinal).Where(l => !l.Contains('.') && r.Symbols[l] >= MemoryMap.RomBase && r.Symbols[l] < MemoryMap.RomBase + r.Output.Length)
                .GroupBy(l => (uint)r.Symbols[l]).Select(g => (Start: g.Key, Name: g.First()))
                .OrderBy(x => x.Start).ToArray();
            return new RomMap([.. routines.Select(x => x.Start)], [.. routines.Select(x => x.Name)]);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            return null;
        }
    }

    /// <summary>The routine an address in the ROM is in: the nearest label at or before it.</summary>
    public string? RoutineAt(uint pc)
    {
        var i = Array.BinarySearch(_starts, pc);
        if (i < 0) i = ~i - 1;
        return i >= 0 ? _names[i] : null;
    }
}
