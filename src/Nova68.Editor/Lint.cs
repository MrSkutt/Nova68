using System.Text.RegularExpressions;

namespace Nova68.Editor;

/// <summary>
/// What the editor warns about in assembler as it is typed, beside the assembler's own warnings
/// (moveq past 127): D0 read after a ROM call that gives nothing back in it. The rom macro puts the
/// call's number in D0 (moveq #call,d0 then trap #1), so what was in D0 before the call is gone; a
/// call that gives an answer (→ D0 = … in the SDK) is read for that, and is not warned about.
/// The lines after the call are followed until D0 is written, or a label, a jump, a call or a
/// return ends the way (another way may come in there).
/// </summary>
public static partial class Lint
{
    public sealed record Note(int Line, string Message);

    [GeneratedRegex(@"(?<![\w.])d0(?!\w)", RegexOptions.IgnoreCase)]
    private static partial Regex D0();

    [GeneratedRegex(@"^(?:([A-Za-z_.][\w.]*):?)?\s+([A-Za-z][\w.]*)\s*(.*)$")]
    private static partial Regex Instruction();

    private static readonly HashSet<string> Ends = new(StringComparer.OrdinalIgnoreCase)
        { "rts", "rte", "rtr", "bra", "jmp", "bsr", "jsr", "trap", "rom", "illegal", "stop" };

    private static readonly HashSet<string> Branches = new(StringComparer.OrdinalIgnoreCase)
        { "beq", "bne", "bcc", "bcs", "bhi", "bls", "bpl", "bmi", "bge", "blt", "bgt", "ble", "bvc", "bvs", "bhs", "blo" };

    private static readonly HashSet<string> Writes = new(StringComparer.OrdinalIgnoreCase)
        { "move", "moveq", "clr", "st", "sf", "seq", "sne", "scc", "scs", "shi", "sls", "spl", "smi", "sge", "slt", "sgt", "sle", "svc", "svs", "shs", "slo" };

    /// <param name="givesD0">Whether a ROM call (its name) gives an answer in D0.</param>
    public static List<Note> Check(string text, Func<string, bool> givesD0)
    {
        var notes = new List<Note>();
        var lines = text.Split('\n');
        for (var i = 0; i < lines.Length; i++)
        {
            if (Parse(lines[i]) is not (_, var op, var args) || !op.Equals("rom", StringComparison.OrdinalIgnoreCase)) continue;
            var call = args.Trim();
            if (call.Length == 0 || givesD0(call)) continue;
            for (var j = i + 1; j < lines.Length && j <= i + 40; j++)
            {
                if (Parse(lines[j]) is not var (label, next, operands))
                {
                    if (StartsWithLabel(lines[j])) break;
                    continue;                           // (a comment, an empty line)
                }
                if (label is not null) break;
                var name = next.Split('.')[0];
                if (Ends.Contains(name) || name.StartsWith("db", StringComparison.OrdinalIgnoreCase)) break;
                if (Branches.Contains(name)) continue;  // (a branch that may not be taken: on after it)
                if (!CodeHelp.AsmInstructions.ContainsKey(name)) break;   // (a macro, data: not followed)
                var use = Use(name, Operands(operands));
                if (use == Uses.Writes) break;
                if (use == Uses.Reads)
                {
                    notes.Add(new Note(j + 1, $"D0 here is what the rom macro left in it: {call} gives nothing back in D0, and what was in it before the call is gone"));
                    break;
                }
            }
        }
        return notes;
    }

    private enum Uses { None, Reads, Writes }

    private static Uses Use(string op, List<string> operands)
    {
        if (!operands.Any(o => D0().IsMatch(o))) return Uses.None;
        if (op.Equals("movem", StringComparison.OrdinalIgnoreCase))
            return operands.Count == 2 && Holds(operands[1]) ? Uses.Writes : Uses.None;  // (kept to the stack: not a use)
        if (Writes.Contains(op) && operands.Count >= 1)
        {
            var target = operands[^1].Trim();
            var sources = operands.Take(operands.Count - 1);
            if (target.Equals("d0", StringComparison.OrdinalIgnoreCase) && !sources.Any(o => D0().IsMatch(o))) return Uses.Writes;
        }
        return Uses.Reads;
    }

    // A register list (d0-d3/a0, d0/d1) with D0 in it
    private static bool Holds(string list)
    {
        foreach (var part in list.Trim().Split('/'))
        {
            var range = part.Trim().ToLowerInvariant().Split('-');
            if (range[0] == "d0") return true;
            if (range.Length == 2 && range[0].StartsWith('d') && range[1].StartsWith('d')
                && int.TryParse(range[0][1..], out var a) && int.TryParse(range[1][1..], out var b) && a <= 0 && b >= 0) return true;
        }
        return false;
    }

    // The operands, split at the commas outside brackets; the comment after them left out
    private static List<string> Operands(string text)
    {
        var list = new List<string>();
        var depth = 0;
        var quote = '\0';
        var start = 0;
        for (var i = 0; i < text.Length; i++)
        {
            var c = text[i];
            if (quote != '\0') { if (c == '\\') i++; else if (c == quote) quote = '\0'; continue; }
            if (c is '"' or '\'') quote = c;
            else if (c == '(') depth++;
            else if (c == ')') depth--;
            else if (c == ',' && depth == 0) { list.Add(text[start..i]); start = i + 1; }
            else if (c == ';') { list.Add(text[start..i]); return list; }
            else if (char.IsWhiteSpace(c) && depth == 0)
            {
                // a space after a comma, or before one, is in the operands; else a comment follows (Devpac's)
                var before = text[start..i].TrimEnd();
                var after = text[i..].TrimStart();
                if (before.Length == 0 || before.EndsWith(',') || after.StartsWith(',')) continue;
                list.Add(text[start..i]);
                return list;
            }
        }
        list.Add(text[start..]);
        return list;
    }

    private static (string? Label, string Op, string Args)? Parse(string line)
    {
        line = line.TrimEnd('\r');
        var comment = line.IndexOf(';');
        if (comment >= 0 && line.IndexOf('"') is var q && (q < 0 || q > comment)) line = line[..comment];
        if (line.TrimStart().StartsWith('*') && !char.IsWhiteSpace(line.FirstOrDefault())) return null;
        var m = Instruction().Match(line);
        if (!m.Success) return null;
        var label = m.Groups[1].Success && m.Groups[1].Value.Length > 0 ? m.Groups[1].Value : null;
        return (label, m.Groups[2].Value, m.Groups[3].Value);
    }

    private static bool StartsWithLabel(string line) => line.Length > 0 && (char.IsLetter(line[0]) || line[0] is '_' or '.');
}
