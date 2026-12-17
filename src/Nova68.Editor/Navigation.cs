using System.Text.RegularExpressions;

namespace Nova68.Editor;

/// <summary>
/// Where a program's names are made, for Go to Definition (F12, or Cmd+click a name) and Go to Label:
/// in assembler its labels (a local one, .name, under the label before it), its equates and its
/// macros; in Basic its PROCs, FUNCTIONs and labels. A name not made in the text is looked for in
/// the files it includes (assembler: beside it, then the SDK's, and theirs in turn).
/// </summary>
public static partial class Navigation
{
    /// <summary>A name made on <see cref="Line"/> (from 1): label, local, constant, macro, proc, function.</summary>
    public sealed record Symbol(string Name, string Kind, int Line);

    /// <summary>Where a name is made: in the text (Path null) or in a file it includes.</summary>
    public sealed record Place(string? Path, Symbol Symbol);

    [GeneratedRegex(@"^([A-Za-z_.][\w.]*)(?::{1,2})?(?=\s|;|$)")]
    private static partial Regex AsmLabel();

    [GeneratedRegex(@"^\s+(?:equ|=|set|equr|reg)\b", RegexOptions.IgnoreCase)]
    private static partial Regex AsmEquate();

    [GeneratedRegex(@"^\s+macro\b", RegexOptions.IgnoreCase)]
    private static partial Regex AsmMacroAfter();

    [GeneratedRegex(@"^\s+\.?macro\s+([A-Za-z_]\w*)", RegexOptions.IgnoreCase)]
    private static partial Regex AsmMacroBefore();

    [GeneratedRegex(@"^\s*include\s+[""']?([^""'\s;]+)", RegexOptions.IgnoreCase)]
    private static partial Regex AsmInclude();

    [GeneratedRegex(@"^\s*(PROC|FUNCTION)\s+([A-Za-z_]\w*[$%]?)", RegexOptions.IgnoreCase)]
    private static partial Regex BasicProc();

    [GeneratedRegex(@"^\s*([A-Za-z_]\w*):(?!=)")]
    private static partial Regex BasicLabel();

    /// <summary>The names the text makes, in its order.</summary>
    public static List<Symbol> Symbols(string text, bool basic)
    {
        var list = new List<Symbol>();
        var lines = text.Split('\n');
        for (var i = 0; i < lines.Length; i++)
        {
            var line = lines[i].TrimEnd('\r');
            if (basic)
            {
                if (BasicProc().Match(line) is { Success: true } p)
                    list.Add(new Symbol(p.Groups[2].Value, p.Groups[1].Value.ToLowerInvariant() == "proc" ? "proc" : "function", i + 1));
                else if (BasicLabel().Match(line) is { Success: true } l && !BasicSyntax.Keywords.Contains(l.Groups[1].Value))
                    list.Add(new Symbol(l.Groups[1].Value, "label", i + 1));
                continue;
            }
            if (AsmMacroBefore().Match(line) is { Success: true } mb)
            {
                list.Add(new Symbol(mb.Groups[1].Value, "macro", i + 1));
                continue;
            }
            if (AsmLabel().Match(line) is not { Success: true } m) continue;
            var name = m.Groups[1].Value;
            if (name.Length == 1 && name[0] == '.') continue;
            var rest = line[m.Length..];
            var kind = AsmEquate().IsMatch(rest) ? "constant"
                : AsmMacroAfter().IsMatch(rest) ? "macro"
                : name.StartsWith('.') ? "local"
                : "label";
            list.Add(new Symbol(name, kind, i + 1));
        }
        return list;
    }

    /// <summary>The name at <paramref name="offset"/> in the text (a local label with its dot; in Basic
    /// with its $ or %), or null.</summary>
    public static string? WordAt(string text, int offset, bool basic)
    {
        static bool Part(char c) => char.IsLetterOrDigit(c) || c == '_';
        if (offset < 0 || offset > text.Length) return null;
        int start = offset, end = offset;
        while (start > 0 && Part(text[start - 1])) start--;
        while (end < text.Length && Part(text[end])) end++;
        if (basic && end < text.Length && text[end] is '$' or '%') end++;
        if (start == end || char.IsDigit(text[start])) return null;
        if (!basic && start > 0 && text[start - 1] == '.' && (start < 2 || !Part(text[start - 2]))) start--;   // .local (not move.w)
        return text[start..end];
    }

    /// <summary>Where <paramref name="word"/> is made, seen from <paramref name="line"/> (from 1) of the
    /// text at <paramref name="path"/> (null: not saved), or null.</summary>
    public static Place? Definition(string word, string text, bool basic, int line, string? path, IReadOnlyList<string> includeDirs)
    {
        var symbols = Symbols(text, basic);
        if (basic)
        {
            var found = symbols.FirstOrDefault(s => s.Name.Equals(word, StringComparison.OrdinalIgnoreCase));
            return found is null ? null : new Place(null, found);
        }
        if (word.StartsWith('.'))
        {
            // a local label: between the label before the line and the one after it
            var owner = symbols.LastOrDefault(s => s.Kind == "label" && s.Line <= line)?.Line ?? 0;
            var next = symbols.FirstOrDefault(s => s.Kind == "label" && s.Line > owner)?.Line ?? int.MaxValue;
            var local = symbols.FirstOrDefault(s => s.Kind == "local" && s.Name == word && s.Line > owner && s.Line < next);
            return local is null ? null : new Place(null, local);
        }
        if (symbols.FirstOrDefault(s => s.Kind != "local" && s.Name == word) is { } here) return new Place(null, here);
        var seen = new HashSet<string>(StringComparer.Ordinal);
        return InIncludes(word, text, path is null ? null : Path.GetDirectoryName(path), includeDirs, seen, 0);
    }

    /// <summary>The files the text includes (include "…"): their full paths, beside it first, then in
    /// <paramref name="includeDirs"/>; those not found left out.</summary>
    public static List<string> Includes(string text, string? folder, IReadOnlyList<string> includeDirs)
    {
        var files = new List<string>();
        foreach (var raw in text.Split('\n'))
        {
            if (AsmInclude().Match(raw.TrimEnd('\r')) is not { Success: true } m) continue;
            var name = m.Groups[1].Value;
            var file = new[] { folder }.Concat(includeDirs)
                .Where(d => d is not null)
                .Select(d => Path.GetFullPath(Path.Combine(d!, name)))
                .FirstOrDefault(File.Exists);
            if (file is not null) files.Add(file);
        }
        return files;
    }

    private static Place? InIncludes(string word, string text, string? folder, IReadOnlyList<string> includeDirs, HashSet<string> seen, int depth)
    {
        if (depth > 8) return null;
        foreach (var raw in text.Split('\n'))
        {
            if (AsmInclude().Match(raw.TrimEnd('\r')) is not { Success: true } m) continue;
            var name = m.Groups[1].Value;
            var file = new[] { folder }.Concat(includeDirs)
                .Where(d => d is not null)
                .Select(d => Path.GetFullPath(Path.Combine(d!, name)))
                .FirstOrDefault(File.Exists);
            if (file is null || !seen.Add(file)) continue;
            string included;
            try { included = File.ReadAllText(file); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { continue; }
            if (Symbols(included, basic: false).FirstOrDefault(s => s.Kind != "local" && s.Name == word) is { } there)
                return new Place(file, there);
            if (InIncludes(word, included, Path.GetDirectoryName(file), includeDirs, seen, depth + 1) is { } deeper) return deeper;
        }
        return null;
    }
}
