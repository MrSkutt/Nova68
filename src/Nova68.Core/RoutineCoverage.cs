using Nova68.Assembler;

namespace Nova68.Core;

/// <summary>A file's lines of code in the tested routines, and those of them no test ran (both from 1, in order).</summary>
public sealed record CoveredFile(string File, int[] Code, int[] NotRun);

/// <summary>
/// What the tests of a program's routines ran: the lines of code of each routine a test calls (from its label to
/// the next label that is not a local one), and of them those no test ran, in each file. Data in a routine (dc, ds,
/// even …) is not code; routines no test calls are not counted (their code is not to be run by a test).
/// </summary>
public sealed record RoutineCoverage(IReadOnlyList<CoveredFile> Files)
{
    /// <summary>The lines of code in the tested routines.</summary>
    public int Lines => Files.Sum(f => f.Code.Length);

    /// <summary>Those a test ran.</summary>
    public int Run => Lines - Files.Sum(f => f.NotRun.Length);

    private static readonly HashSet<string> Data = new(StringComparer.OrdinalIgnoreCase)
        { "dc", "ds", "dcb", "incbin", "even", "odd", "cnop", "align", "rs" };

    /// <summary>The coverage of <paramref name="set"/>'s tests of <paramref name="program"/>, from the counts
    /// <see cref="RoutineRunner.Run"/> filled (a word's not 0: the instruction there was run).</summary>
    public static RoutineCoverage Of(AssemblyResult program, RoutineTestSet set, ulong[] counts)
    {
        var globals = program.Labels.Where(l => !l.Contains('.') && program.Symbols.TryGetValue(l, out var at) && at >= 0 && at < program.TextSize)
            .Select(l => program.Symbols[l]).Distinct().Order().ToList();
        var routines = set.Tests.Where(t => t.Error is null && program.Labels.Contains(t.Routine)).Select(t => program.Symbols[t.Routine])
            .Where(at => at >= 0 && at < program.TextSize).Distinct().ToList();
        var texts = new Dictionary<string, string[]>();
        var lines = new Dictionary<(string File, int Line), bool>();       // a line of code, and whether it was run
        foreach (var start in routines)
        {
            var end = globals.FirstOrDefault(g => g > start, program.TextSize);
            foreach (var l in program.Lines.Where(l => l.Address >= start && l.Address < end))
            {
                if (IsData(l.File, l.Line, texts)) continue;
                var word = l.Address / 2;
                var run = word < counts.Length && counts[word] != 0;
                lines[(l.File, l.Line)] = lines.GetValueOrDefault((l.File, l.Line)) || run;
            }
        }
        return new RoutineCoverage([.. lines.GroupBy(l => l.Key.File).OrderBy(g => g.Key, StringComparer.Ordinal).Select(g => new CoveredFile(g.Key,
            [.. g.Select(l => l.Key.Line).Order()], [.. g.Where(l => !l.Value).Select(l => l.Key.Line).Order()]))]);
    }

    // A line of data, not of code: its instruction (after a label, if it has one) dc, ds, even …
    private static bool IsData(string file, int line, Dictionary<string, string[]> texts)
    {
        if (!texts.TryGetValue(file, out var text))
        {
            try { text = File.ReadAllLines(file); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { text = []; }
            texts[file] = text;
        }
        if (line < 1 || line > text.Length) return false;
        var words = text[line - 1].Split(';')[0].Split((char[])[' ', '\t'], StringSplitOptions.RemoveEmptyEntries);
        var at = text[line - 1].Length > 0 && !char.IsWhiteSpace(text[line - 1][0]) || words.Length > 0 && words[0].EndsWith(':') ? 1 : 0;
        return at < words.Length && Data.Contains(words[at].Split('.')[0]);
    }
}
