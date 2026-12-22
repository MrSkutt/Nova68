using Nova68.Assembler;

namespace Nova68.Editor;

/// <summary>
/// Edit → Add rmac's Brackets: rmac computes an expression from left to right, without precedence
/// (VID_PALETTE+64*4 as (VID_PALETTE+64)*4), and the assembler warns where that gives another value
/// than here, with the expression written so both compute the same (VID_PALETTE+(64*4)). This puts
/// that in the lines: each expression warned about replaced where it stands in the line's code.
/// </summary>
public static class RmacBrackets
{
    /// <summary>The fixes for the file <paramref name="path"/> by line (from 1).</summary>
    public static Dictionary<int, List<TextFix>> Of(AssemblyResult result, string path) =>
        result.Warnings
            .Where(w => w.Fix is not null && w.Line > 0 && string.Equals(Path.GetFullPath(w.File), path, StringComparison.Ordinal))
            .GroupBy(w => w.Line)
            .ToDictionary(g => g.Key, g => g.Select(w => w.Fix!).Distinct().ToList());

    /// <summary>The line with the fixes made, or null if none was found in it: a fix's text is
    /// replaced where it stands alone (not part of a longer name or number), before the comment.</summary>
    public static string? Line(string line, IEnumerable<TextFix> fixes)
    {
        var changed = false;
        foreach (var fix in fixes)
        {
            var code = CodeLength(line);
            var at = 0;
            while ((at = line.IndexOf(fix.Text, at, StringComparison.Ordinal)) >= 0 && at + fix.Text.Length <= code)
            {
                var end = at + fix.Text.Length;
                if ((at > 0 && (Word(line[at - 1]) || line[at - 1] is '.' or '$' or '@' or '?')) || (end < line.Length && Word(line[end])))
                {
                    at++;
                    continue;
                }
                line = line[..at] + fix.Replacement + line[end..];
                code += fix.Replacement.Length - fix.Text.Length;
                at += fix.Replacement.Length;
                changed = true;
            }
        }
        return changed ? line : null;
    }

    private static bool Word(char c) => char.IsAsciiLetterOrDigit(c) || c == '_';     // (a size after it, .w: not)

    // Where the line's comment starts (a ; outside quotes, or * at its start), or its length
    private static int CodeLength(string line)
    {
        if (line.StartsWith('*')) return 0;
        var quote = '\0';
        for (var i = 0; i < line.Length; i++)
        {
            var c = line[i];
            if (quote != '\0') { if (c == '\\') i++; else if (c == quote) quote = '\0'; }
            else if (c is '"' or '\'') quote = c;
            else if (c == ';') return i;
        }
        return line.Length;
    }
}
