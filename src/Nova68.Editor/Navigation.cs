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

    // ── The outline beside the code ──

    /// <summary>A line of the outline: a heading, or a name the text makes (<see cref="Symbol"/>'s kinds), on
    /// <see cref="Line"/> (from 1), <see cref="Depth"/> in from the left; a local's routine in
    /// <see cref="Owner"/> when it is shown away from it (filtered).</summary>
    public sealed record Entry(string Name, string Kind, int Line, int Depth, string? Owner = null);

    // A comment's rule: ── ══ ━━ -- == ** (two or more)
    private const string Rule = @"[─═━=*\-]";

    // ; ── A heading ─────   (or with -, =, *; a rule after it, or a line's of ─ ═ ━ before it)
    [GeneratedRegex(@"^\s*(?:;+|\*)\s*(?<a>" + Rule + @"{2,})\s*(?<t>[^─═━=*\-\s].*?)\s*(?<b>" + Rule + @"{2,})?\s*$")]
    private static partial Regex HeadingLine();

    // ; ══════   alone: a banner's rule, a heading between two of them
    [GeneratedRegex(@"^\s*(?:;+|\*)\s*" + Rule + @"{4,}\s*$")]
    private static partial Regex RuleLine();

    [GeneratedRegex(@"^\s*(?:;+|\*)\s*(?<t>\S.*?)\s*$")]
    private static partial Regex CommentLine();

    /// <summary>The text's headings: a comment with a rule round it (<c>; ── Drawing ──</c>) or a line between two
    /// rules (<c>; ════</c>, <c>; The main loop</c>, <c>; ════</c>), each on the line its name is on.</summary>
    public static List<Symbol> Headings(string text)
    {
        var list = new List<Symbol>();
        var lines = text.Split('\n');
        for (var i = 0; i < lines.Length; i++)
        {
            var line = lines[i].TrimEnd('\r');
            if (RuleLine().IsMatch(line))
            {
                if (i + 2 < lines.Length && RuleLine().IsMatch(lines[i + 2].TrimEnd('\r')) && !RuleLine().IsMatch(lines[i + 1].TrimEnd('\r'))
                    && CommentLine().Match(lines[i + 1].TrimEnd('\r')) is { Success: true } banner)
                {
                    list.Add(new Symbol(banner.Groups["t"].Value, "heading", i + 2));
                    i += 2;
                }
                continue;
            }
            if (HeadingLine().Match(line) is { Success: true } h
                && (h.Groups["b"].Success || h.Groups["a"].Value.IndexOfAny(['─', '═', '━']) >= 0))
                list.Add(new Symbol(h.Groups["t"].Value, "heading", i + 1));
        }
        return list;
    }

    /// <summary>
    /// The outline of a text: its headings, and under them the names it makes in their order; a routine's locals
    /// under it, those of the routine that <paramref name="caretLine"/> is in only. With a
    /// <paramref name="filter"/>: those whose name has it in it, locals too (with their routine), not under
    /// headings.
    /// </summary>
    public static List<Entry> Outline(string text, bool basic, int caretLine, string? filter = null)
    {
        var symbols = Symbols(text, basic);
        var headings = Headings(text);
        var owners = new Dictionary<Symbol, Symbol?>();
        Symbol? label = null;
        foreach (var s in symbols)
        {
            if (s.Kind == "label") label = s;
            else if (s.Kind == "local") owners[s] = label;
        }
        var list = new List<Entry>();
        if (!string.IsNullOrWhiteSpace(filter))
        {
            var f = filter.Trim();
            foreach (var s in headings.Concat(symbols).OrderBy(s => s.Line))
                if (s.Name.Contains(f, StringComparison.OrdinalIgnoreCase))
                    list.Add(new Entry(s.Name, s.Kind, s.Line, 0, s.Kind == "local" ? owners[s]?.Name : null));
            return list;
        }
        var open = symbols.LastOrDefault(s => s.Kind == "label" && s.Line <= caretLine);
        var under = 0;
        int hi = 0, si = 0;
        while (hi < headings.Count || si < symbols.Count)
        {
            if (hi < headings.Count && (si >= symbols.Count || headings[hi].Line <= symbols[si].Line))
            {
                var h = headings[hi++];
                list.Add(new Entry(h.Name, h.Kind, h.Line, 0));
                under = 1;
                continue;
            }
            var s = symbols[si++];
            if (s.Kind == "local")
            {
                if (open is not null && owners[s] == open) list.Add(new Entry(s.Name, s.Kind, s.Line, under + 1));
                continue;
            }
            list.Add(new Entry(s.Name, s.Kind, s.Line, under));
        }
        return list;
    }

    /// <summary>The entry of an outline the caret's line is in: the last one at or before it, or −1.</summary>
    public static int EntryAt(IReadOnlyList<Entry> outline, int line)
    {
        var at = -1;
        for (var i = 0; i < outline.Count && outline[i].Line <= line; i++) at = i;
        return at;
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
