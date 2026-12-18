namespace Nova68.Assembler;

/// <summary>
/// Edit → Align Columns: assembler's lines put in columns, as Devpac writes them. The label at the line's start, the
/// instruction at column 8, its operands 8 further on (each at the next eighth column when what is before it is
/// longer), the comment at the column the lines round it mostly have theirs (40, 48 …: the nearest eighth; 40 if
/// none is in a column).
/// <para>
/// Lines that declare (equates, at 16 as their names are before them, and data: a table of texts, the variables)
/// are a block, at the column nearly all of them need, one with a longer name further on: so
/// <c>W               equ     624</c> under <c>SLIDER_STEP     equ     4</c>. A block already in one column stays in
/// it (the variables at 12). The code of a stretch (lines with no blank one between) is at the column most of it is,
/// at an eighth (8 if it is less); a label before an instruction longer than that pushes its line on.
/// </para>
/// Tabs if the lines are written with them, else spaces. A blank line, a comment line and a line it does not
/// understand are left as they are; nothing but the space between the parts is changed.
/// </summary>
public static class AsmColumns
{
    public const int Instruction = 8, Operands = 16, CommentDefault = 40;

    /// <summary>A line's parts: its label (with its colon), instruction, operands and comment (with its ;), the
    /// columns its instruction and comment started at, and the space it had before its comment.</summary>
    public sealed record Parts(string Label, string Instruction, string Operands, string Comment, int InstructionColumn, int CommentColumn, int Gap)
    {
        public bool HasCode => Instruction.Length > 0;
    }

    /// <summary>A line of code taken apart, or null: blank, a comment line, or not understood.</summary>
    public static Parts? Split(string line)
    {
        var comment = CommentStart(line);
        var code = line[..comment];
        if (code.Trim().Length == 0) return null;
        string label = "", instruction = "";
        int p = 0, at = 0;
        // The label: at the line's start (up to a space or =), or written further in with a colon
        if (!char.IsWhiteSpace(line[0]))
        {
            while (p < comment && !char.IsWhiteSpace(line[p]) && line[p] != '=') p++;
            label = line[..p];
        }
        Skip(line, ref p, comment);
        if (p < comment && IdentStart(line[p]))
        {
            var e = p;
            while (e < comment && IdentChar(line[e])) e++;
            if (e < comment && line[e] == ':')
            {
                if (label.Length > 0) return null;                  // (two labels: not one it knows)
                label = line[p..(e + 1)];
                p = e + 1;
                Skip(line, ref p, comment);
            }
        }
        var end = p;
        if (p < comment)
        {
            // The instruction (= on its own); "name equ value" written further in: name the label
            var start = p;
            if (line[p] == '=') p++;
            else
                while (p < comment && !char.IsWhiteSpace(line[p])) p++;
            var word = line[start..p];
            if (label.Length == 0)
            {
                var q = p;
                Skip(line, ref q, comment);
                var e = q;
                while (e < comment && !char.IsWhiteSpace(line[e])) e++;
                if (line[q..e].ToLowerInvariant() is "equ" or "set" or "=" or "macro")
                {
                    label = word;
                    start = q;
                    p = e;
                    word = line[q..e];
                }
            }
            instruction = word;
            at = Column(line, start);
            end = p;
        }
        var operands = code[end..].Trim();
        if (instruction.Length == 0 && operands.Length > 0) return null;
        if (operands.Length > 0 && !char.IsWhiteSpace(code[end])) return null;     // (glued to the instruction)
        var gap = Column(line, comment) - Column(line, code.TrimEnd().Length);
        var parts = new Parts(label, instruction, operands, line[comment..].TrimEnd(), at, Column(line, comment), gap);
        // (nothing lost or added but space)
        return Bare(label + instruction + operands + parts.Comment) == Bare(line) ? parts : null;
    }

    /// <summary>Where a line's comment starts (; outside quotes, or * at its start), or its length.</summary>
    public static int CommentStart(string line)
    {
        if (line.Length > 0 && line[0] == '*') return 0;
        for (var i = 0; i < line.Length; i++)
        {
            var c = line[i];
            if (c == ';') return i;
            if (c is '\'' or '"')
                for (i++; i < line.Length && line[i] != c; i++) { }
        }
        return line.Length;
    }

    private static void Skip(string s, ref int p, int end)
    {
        while (p < end && char.IsWhiteSpace(s[p])) p++;
    }

    private static bool IdentStart(char c) => char.IsAsciiLetter(c) || c is '_' or '.';
    private static bool IdentChar(char c) => char.IsAsciiLetterOrDigit(c) || c is '_' or '.' or '$' or '?' or '@';

    /// <summary>A text's lines put in columns (its line ends kept, LF or CR LF).</summary>
    public static string AlignText(string text)
    {
        var crlf = text.Contains("\r\n");
        var lines = text.Replace("\r\n", "\n").Split('\n');
        return string.Join(crlf ? "\r\n" : "\n", Align(lines));
    }

    /// <summary>The lines put in columns: the same count back, each the same but for the space between its parts.</summary>
    public static List<string> Align(IReadOnlyList<string> lines)
    {
        var parts = lines.Select(Split).ToList();
        var coded = parts.Select((p, i) => (p, i)).Where(x => x.p is not null).ToList();
        var tabs = coded.Count(x => lines[x.i][..CommentStart(lines[x.i])].Contains('\t')) * 2 > coded.Count;
        var fallback = CommentColumn(coded.Select(x => x.p!)) ?? CommentDefault;
        var result = lines.ToList();

        // Each stretch of lines with no blank one between
        for (var start = 0; start < lines.Count;)
        {
            if (lines[start].Trim().Length == 0)
            {
                start++;
                continue;
            }
            var stop = start;
            while (stop < lines.Count && lines[stop].Trim().Length > 0) stop++;
            var stretch = parts.Skip(start).Take(stop - start).OfType<Parts>().ToList();
            var commentAt = CommentColumn(stretch) ?? fallback;
            var plain = stretch.Where(p => p.HasCode && p.Label.Length == 0 && !Declares(p)).Select(p => p.InstructionColumn).ToList();
            var codeAt = plain.Count == 0 ? Instruction : Eighth(Most(plain));

            for (var i = start; i < stop;)
            {
                if (parts[i] is not { } first)
                {
                    i++;
                    continue;
                }
                if (!Declares(first))
                {
                    // Code (a label before it pushing it on), or a label alone
                    var at = Math.Max(codeAt, Need(first));
                    result[i] = Write(first, at, OperandsAt(first, at), commentAt, tabs);
                    i++;
                    continue;
                }
                // A block of declarations (a comment line between them not ending it)
                var j = i + 1;
                while (j < stop && (parts[j] is null || Declares(parts[j]!))) j++;
                while (parts[j - 1] is null) j--;
                var block = parts.Skip(i).Take(j - i).OfType<Parts>().ToList();
                var columns = block.Select(p => p.InstructionColumn).Distinct().ToList();
                int blockAt;
                var kept = block.Count >= 2 && columns.Count == 1 && columns[0] >= Instruction && (!tabs || columns[0] % 8 == 0);
                if (kept)
                    blockAt = columns[0];                   // (in one column already: it stays there, all of it)
                else
                {
                    var needs = block.Select(Need).Order().ToList();
                    blockAt = needs[(int)Math.Ceiling(0.9 * needs.Count) - 1];
                }
                for (var k = i; k < j; k++)
                    if (parts[k] is { } p)
                    {
                        var at = kept ? blockAt : Math.Max(blockAt, Need(p));
                        result[k] = Write(p, at, OperandsAt(p, at), commentAt, tabs);
                    }
                i = j;
            }
            start = stop;
        }
        return result;
    }

    private static readonly HashSet<string> Equates = new(StringComparer.OrdinalIgnoreCase) { "equ", "set", "=", "equr", "reg", "rs", "rsset", "rsreset", "so" };
    private static readonly HashSet<string> Data = new(StringComparer.OrdinalIgnoreCase) { "dc", "ds", "dcb", "incbin" };

    private static string Base(Parts p) => p.Instruction.Split('.')[0];

    private static bool Declares(Parts p) => p.HasCode && (Equates.Contains(Base(p)) || Data.Contains(Base(p)));

    // The instruction's column a line needs: after its label, at 8 (an equate's at 16), or the next eighth
    private static int Need(Parts p) =>
        Stop(Math.Max(p.HasCode && Equates.Contains(Base(p)) ? Operands : Instruction, p.Label.Length + 1));

    // The operands' column: 8 after the instruction, or the next eighth after a longer one
    private static int OperandsAt(Parts p, int at) =>
        p.Instruction.Length < Operands - Instruction ? at + Operands - Instruction : Stop(at + p.Instruction.Length + 1);

    // A line written from its parts at the columns
    private static string Write(Parts p, int at, int operandsAt, int commentAt, bool tabs)
    {
        var line = new System.Text.StringBuilder(p.Label);
        var column = p.Label.Length;
        void To(int target)
        {
            if (tabs)
                while (column < target)
                {
                    line.Append('\t');
                    column = Stop(column + 1);
                }
            else
            {
                line.Append(' ', Math.Max(1, target - column));
                column = Math.Max(column + 1, target);
            }
        }
        if (p.HasCode)
        {
            To(at);
            line.Append(p.Instruction);
            column += p.Instruction.Length;
            if (p.Operands.Length > 0)
            {
                To(operandsAt);
                line.Append(p.Operands);
                column += p.Operands.Length;
            }
        }
        if (p.Comment.Length > 0)
        {
            // (past the column: as far after it as it was, up to 8)
            To(column < commentAt ? (tabs ? Stop(commentAt) : commentAt) : tabs ? Stop(column + 1) : column + Math.Clamp(p.Gap, 1, 8));
            line.Append(p.Comment);
        }
        return line.ToString();
    }

    // The comment column most of the lines have theirs at (as they are), at the nearest eighth: of those in a column
    // (32 on, not just after the code); null if none is
    private static int? CommentColumn(IEnumerable<Parts> parts)
    {
        var columns = parts.Where(p => p.Comment.Length > 0 && (p.HasCode || p.Label.Length > 0) && p.CommentColumn >= 32 && p.Gap >= 2)
            .Select(p => p.CommentColumn).ToList();
        return columns.Count == 0 ? null : Eighth(Most(columns));
    }

    private static int Most(List<int> values) => values.GroupBy(v => v).OrderByDescending(g => g.Count()).ThenBy(g => g.Key).First().Key;

    // At the nearest eighth column, 8 at the least
    private static int Eighth(int column) => Math.Max(Instruction, (column + 4) / 8 * 8);

    private static int Stop(int column) => (column + 7) / 8 * 8;

    // The column a place in a line is shown at, tabs eight wide
    private static int Column(string line, int index)
    {
        var column = 0;
        for (var i = 0; i < index && i < line.Length; i++) column = line[i] == '\t' ? Stop(column + 1) : column + 1;
        return column;
    }

    private static string Bare(string s) => string.Concat(s.Where(c => !char.IsWhiteSpace(c)));
}
