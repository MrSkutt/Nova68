namespace Nova68.Editor;

/// <summary>
/// Find in Files (Shift+Cmd+F): a text looked for in every text file of a folder and the folders in
/// it (sources, include files, notes, Basic programs), each line it is on a hit. Folders whose names
/// begin with a dot, and bin and obj, are passed over, as are files larger than 4 MB.
/// </summary>
public static class FileSearch
{
    /// <summary>A line the text is on: its file, the line (from 1), where in it (from 0), the line itself.</summary>
    public sealed record Hit(string File, int Line, int Column, int Length, string Text);

    private static readonly HashSet<string> Kinds = new(StringComparer.OrdinalIgnoreCase)
    {
        ".s", ".i", ".asm", ".inc", ".bas", ".txt", ".md", ".todo", ".theme", ".cfg", ".json", ".xml", ".csv", ".inf",
    };

    private const long Largest = 4 << 20;

    /// <summary>The lines <paramref name="what"/> is on, file by file (by their paths), line by line;
    /// at most <paramref name="max"/>.</summary>
    public static List<Hit> Search(string folder, string what, bool matchCase, int max = 2000, CancellationToken cancel = default)
    {
        var hits = new List<Hit>();
        if (what.Length == 0 || !Directory.Exists(folder)) return hits;
        var comparison = matchCase ? StringComparison.Ordinal : StringComparison.OrdinalIgnoreCase;
        foreach (var file in AllFiles(folder).Where(f => Kinds.Contains(Path.GetExtension(f))).Order(StringComparer.OrdinalIgnoreCase))
        {
            cancel.ThrowIfCancellationRequested();
            string[] lines;
            try
            {
                if (new FileInfo(file).Length > Largest) continue;
                lines = File.ReadAllLines(file);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { continue; }
            for (var i = 0; i < lines.Length; i++)
            {
                var at = lines[i].IndexOf(what, comparison);
                if (at < 0) continue;
                hits.Add(new Hit(file, i + 1, at, what.Length, lines[i]));
                if (hits.Count >= max) return hits;
            }
        }
        return hits;
    }

    /// <summary>The folder's files and its folders' (hidden ones, bin and obj passed over).</summary>
    public static IEnumerable<string> AllFiles(string folder)
    {
        IEnumerable<string> here, inside;
        try
        {
            here = Directory.GetFiles(folder).Where(f => !Path.GetFileName(f).StartsWith('.'));
            inside = Directory.GetDirectories(folder).Where(d => Path.GetFileName(d) is var n && !n.StartsWith('.') && n is not ("bin" or "obj"));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { yield break; }
        foreach (var f in here) yield return f;
        foreach (var d in inside)
            foreach (var f in AllFiles(d)) yield return f;
    }
}

/// <summary>
/// Comment Lines (Cmd+/): lines made comments with a ; before them (where the least indented of them
/// begins), or, when all of them are comments already, their ; taken away (and a space after it).
/// Empty lines are left as they are. Assembler and Basic both begin a comment with ;.
/// </summary>
public static class Comments
{
    public static string Toggle(string text)
    {
        var lines = text.Split('\n');
        static int Indent(string l) => l.Length - l.TrimStart(' ', '\t').Length;
        var filled = lines.Where(l => l.Trim().Length > 0).ToList();
        if (filled.Count == 0) return text;
        if (filled.All(l => l.TrimStart(' ', '\t').StartsWith(';')))
        {
            for (var i = 0; i < lines.Length; i++)
            {
                if (lines[i].Trim().Length == 0) continue;
                var at = Indent(lines[i]);
                var cut = at + 1 < lines[i].Length && lines[i][at + 1] == ' ' ? 2 : 1;
                lines[i] = lines[i].Remove(at, cut);
            }
        }
        else
        {
            var least = filled.Min(Indent);
            for (var i = 0; i < lines.Length; i++)
                if (lines[i].Trim().Length > 0) lines[i] = lines[i].Insert(least, "; ");
        }
        return string.Join('\n', lines);
    }
}
