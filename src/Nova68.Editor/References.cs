namespace Nova68.Editor;

/// <summary>
/// Find All References (Shift+F12) and Rename (F2): where a name is used as code (not in comments
/// nor in texts), a whole word. In assembler the names match as written (rmac minds their case) and
/// are looked for in the project's sources (.s, .i, .asm, .inc), a local label (.loop) only under
/// its label; in Basic their case is not minded, and a program is a file of its own.
/// </summary>
public static class References
{
    /// <summary>A place a name is used: its file, line (from 1), where (from 0), whether it is made there.</summary>
    public sealed record Place(string File, int Line, int Column, int Length, string Text, bool Made);

    private static readonly HashSet<string> Sources = new(StringComparer.OrdinalIgnoreCase) { ".s", ".i", ".asm", ".inc" };

    /// <summary>Where <paramref name="name"/> is used in the text: (line from 1, column), as code.</summary>
    public static List<(int Line, int Column)> InText(string text, string name, bool basic, int fromLine = 1, int toLine = int.MaxValue)
    {
        var found = new List<(int, int)>();
        if (name.Length == 0) return found;
        var compare = basic ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal;
        var lines = text.Split('\n');
        for (var i = Math.Max(0, fromLine - 1); i < lines.Length && i < toLine; i++)
        {
            var line = lines[i].TrimEnd('\r');
            if (line.IndexOf(name, compare) < 0) continue;
            var tokens = basic ? BasicSyntax.Tokenize(line) : AsmSyntax.Tokenize(line);
            bool NotCode(int at) => tokens.Any(t => t.Kind is TokenKind.Comment or TokenKind.String && at >= t.Start && at < t.Start + t.Length);
            for (var at = line.IndexOf(name, compare); at >= 0; at = line.IndexOf(name, at + 1, compare))
                if (Whole(line, at, name, basic) && !NotCode(at)) found.Add((i + 1, at));
        }
        return found;
    }

    // The name at `at` a word of its own: no letter, digit or _ joined to it (in assembler no . before
    // it, unless it is a local label's; in Basic no $ or % after it, unless it has one)
    private static bool Whole(string line, int at, string name, bool basic)
    {
        static bool Part(char c) => char.IsLetterOrDigit(c) || c == '_';
        if (at > 0)
        {
            var before = line[at - 1];
            if (Part(before) || (!basic && before == '.' && !name.StartsWith('.'))) return false;
            if (!basic && name.StartsWith('.') && Part(before)) return false;
        }
        var end = at + name.Length;
        if (end < line.Length)
        {
            var after = line[end];
            if (Part(after)) return false;
            if (basic && after is '$' or '%' && name[^1] is not ('$' or '%')) return false;
        }
        return true;
    }

    /// <summary>The lines a local label (.name) is known on, seen from <paramref name="line"/>: from the
    /// label before it to the one after (lines from 1, the last not included).</summary>
    public static (int From, int To) LocalScope(string text, int line)
    {
        var labels = Navigation.Symbols(text, basic: false).Where(s => s.Kind == "label").Select(s => s.Line).ToList();
        var from = labels.LastOrDefault(l => l <= line, 1);
        var to = labels.FirstOrDefault(l => l > from, int.MaxValue);
        return (from, to);
    }

    /// <summary>The project's sources (assembler), its folders' too: hidden ones, bin and obj passed over.</summary>
    public static IEnumerable<string> SourceFiles(string folder) =>
        FileSearch.AllFiles(folder).Where(f => Sources.Contains(Path.GetExtension(f)));

    /// <summary>The programs a name made in <paramref name="madeIn"/> belongs to: the folder's sources whose
    /// own files (they and those they include, on and on) hold that file; and those files.</summary>
    public sealed record Reach(HashSet<string> Files, List<string> Programs, Dictionary<string, HashSet<string>> Parts);

    public static Reach ReachOf(string madeIn, string path, string text, string? folder, Func<string, string?> openText, IReadOnlyList<string> includeDirs)
    {
        path = Path.GetFullPath(path.StartsWith('(') ? Path.Combine(folder ?? ".", "untitled.s") : path);
        string Read(string f) => f == path ? text : openText(f) ?? (File.Exists(f) ? SafeRead(f) : "");
        HashSet<string> PartsOf(string file)
        {
            var parts = new HashSet<string>(StringComparer.Ordinal) { file };
            var todo = new Stack<string>([file]);
            while (todo.Count > 0)
            {
                var f = todo.Pop();
                foreach (var inc in Navigation.Includes(Read(f), Path.GetDirectoryName(f), includeDirs))
                    if (parts.Add(inc)) todo.Push(inc);
            }
            return parts;
        }
        var sources = (folder is null ? [] : SourceFiles(folder).Select(Path.GetFullPath)).Append(path).Distinct().ToList();
        var parts = sources.ToDictionary(s => s, PartsOf);
        var target = Path.GetFullPath(madeIn);
        var programs = sources.Where(s => parts[s].Contains(target)).ToList();
        if (programs.Count == 0) programs.Add(path);
        var files = programs.SelectMany(p => parts[p]).Where(f => f == path || folder is not null && Inside(f, folder)).ToHashSet(StringComparer.Ordinal);
        return new Reach(files, programs, parts);
    }

    private static string SafeRead(string f)
    {
        try { return File.ReadAllText(f); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ""; }
    }

    public static bool Inside(string file, string folder) =>
        Path.GetFullPath(file).StartsWith(Path.GetFullPath(folder).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar, StringComparison.Ordinal);

    /// <summary>
    /// Where <paramref name="name"/> is used, seen from line <paramref name="line"/> of the file
    /// <paramref name="path"/> (its text <paramref name="text"/>): in assembler in the files of the
    /// programs it belongs to (<see cref="ReachOf"/>: where it is made, found from the text with
    /// <paramref name="includeDirs"/>; an open file's text from <paramref name="openText"/>, as it is
    /// now), a local label only in its scope; in Basic only the file.
    /// </summary>
    public static List<Place> Find(string name, string path, string text, int line, bool basic, string? folder, Func<string, string?> openText,
        IReadOnlyList<string>? includeDirs = null)
    {
        var places = new List<Place>();
        void In(string file, string content, int from = 1, int to = int.MaxValue)
        {
            var made = Navigation.Symbols(content, basic)
                .Where(s => string.Equals(s.Name, name, basic ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal))
                .Select(s => s.Line).ToHashSet();
            var lines = content.Split('\n');
            foreach (var (l, c) in InText(content, name, basic, from, to))
                places.Add(new Place(file, l, c, name.Length, lines[l - 1].TrimEnd('\r'), made.Contains(l) && Starts(lines[l - 1], c, basic)));
        }
        if (basic) In(path, text);
        else if (name.StartsWith('.'))
        {
            var (from, to) = LocalScope(text, line);
            In(path, text, from, to);
        }
        else
        {
            In(path, text);
            includeDirs ??= [];
            var made = Navigation.Definition(name, text, false, line, path.StartsWith('(') ? null : path, includeDirs);
            var reach = ReachOf(made?.Path ?? path, path, text, folder, openText, includeDirs);
            var self = path.StartsWith('(') ? null : Path.GetFullPath(path);
            foreach (var full in reach.Files.Order(StringComparer.OrdinalIgnoreCase))
            {
                if (full == self) continue;
                if ((openText(full) ?? SafeReadOrNull(full)) is { } content) In(full, content);
            }
        }
        return places;
    }

    private static string? SafeReadOrNull(string f) => File.Exists(f) ? SafeRead(f) : null;

    // Where a name is made: in assembler at the line's start (a label, an equate), in Basic after PROC or
    // FUNCTION, or a label at its start
    private static bool Starts(string line, int column, bool basic) =>
        basic ? line[..column].Trim().Length == 0 || line[..column].Trim().ToUpperInvariant() is "PROC" or "FUNCTION"
              : column == 0 || line[..column].Trim().TrimStart('.').Equals("macro", StringComparison.OrdinalIgnoreCase);

    /// <summary>Why <paramref name="name"/> cannot be renamed <paramref name="to"/>, or null if it can.</summary>
    public static string? Refuse(string name, string to, bool basic)
    {
        if (to == name) return "it has that name already";
        if (basic)
        {
            if (!System.Text.RegularExpressions.Regex.IsMatch(to, @"^[A-Za-z_]\w*[$%]?$")) return "a name of letters, digits and _ (and a $ or % after it)";
            char Kind(string n) => n[^1] is '$' or '%' ? n[^1] : ' ';
            if (Kind(name) != Kind(to)) return name[^1] is '$' or '%' ? $"a name ending with {name[^1]}, as its kind" : "a name without $ or %, as its kind";
            if (BasicSyntax.Keywords.Contains(to) || BasicSyntax.FunctionNames.Contains(to)) return $"{to} is one of Basic's own words";
            return null;
        }
        if (name.StartsWith('.') != to.StartsWith('.')) return name.StartsWith('.') ? "a local label's name begins with a dot" : "a name without a dot first (a dot makes a local label)";
        if (!System.Text.RegularExpressions.Regex.IsMatch(to, @"^\.?[A-Za-z_]\w*$")) return "a name of letters, digits and _";
        if (AsmSyntax.IsReserved(to)) return $"{to} is a register, an instruction or a directive";
        return null;
    }
}
