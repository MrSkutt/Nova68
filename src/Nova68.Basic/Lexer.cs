using System.Globalization;
using System.Text;

namespace Nova68.Basic;

public enum Tok { Num, Str, Ident, Op, NewLine, Eof }

public sealed record Token(Tok Kind, string Text, int Line, double Value = 0, bool IsInt = false)
{
    public bool Is(string word) => Kind is Tok.Ident or Tok.Op && Text == word;
    public override string ToString() => Kind switch { Tok.NewLine => "end of line", Tok.Eof => "end of program", Tok.Str => $"\"{Text}\"", _ => Text };
}

public sealed class BasicError(int line, string message) : Exception(message)
{
    public int Line { get; } = line;
}

/// <summary>
/// Splits Basic source into tokens. Names are upper-cased (Basic ignores case);
/// a name keeps its $ or % at the end. Comments: ; with a space or the line start
/// in front, ' and REM.
/// </summary>
public static class Lexer
{
    public static List<Token> Lex(string source, out Dictionary<int, List<string>> asmBlocks)
    {
        var tokens = new List<Token>();
        asmBlocks = [];
        var lines = source.Replace("\r\n", "\n").Replace('\r', '\n').Split('\n');
        for (var n = 0; n < lines.Length; n++)
        {
            var lineNo = n + 1;
            var text = lines[n];

            // ASM … END ASM: the lines go to the assembler as they are
            if (text.Trim().Equals("ASM", StringComparison.OrdinalIgnoreCase))
            {
                var block = new List<string>();
                var end = n + 1;
                while (end < lines.Length && !lines[end].Trim().Equals("END ASM", StringComparison.OrdinalIgnoreCase))
                    block.Add(lines[end++]);
                if (end >= lines.Length) throw new BasicError(lineNo, "ASM without END ASM");
                asmBlocks[lineNo] = block;
                tokens.Add(new Token(Tok.Ident, "ASM", lineNo));
                tokens.Add(new Token(Tok.NewLine, "", lineNo));
                n = end;
                continue;
            }
            LexLine(text, lineNo, tokens);
            tokens.Add(new Token(Tok.NewLine, "", lineNo));
        }
        tokens.Add(new Token(Tok.Eof, "", lines.Length));
        return tokens;
    }

    private static void LexLine(string s, int line, List<Token> tokens)
    {
        var p = 0;
        while (p < s.Length)
        {
            var c = s[p];
            if (c is ' ' or '\t')
            {
                p++;
                continue;
            }
            // Comments
            if (c == '\'' || c == ';' && (p == 0 || char.IsWhiteSpace(s[p - 1]) || tokens.Count == 0 || tokens[^1].Kind == Tok.NewLine))
                return;
            if (char.IsAsciiLetter(c) || c == '_')
            {
                var start = p;
                while (p < s.Length && (char.IsAsciiLetterOrDigit(s[p]) || s[p] == '_')) p++;
                // A control's property in an app: Name.Text, Name.Value (one name, a dot in it)
                if (p + 1 < s.Length && s[p] == '.' && char.IsAsciiLetter(s[p + 1]))
                {
                    p++;
                    while (p < s.Length && (char.IsAsciiLetterOrDigit(s[p]) || s[p] == '_')) p++;
                }
                else if (p < s.Length && s[p] is '$' or '%' or '#') p++;
                var word = s[start..p].ToUpperInvariant();
                if (word == "REM") return;
                // &H hex is handled below; here only names
                tokens.Add(new Token(Tok.Ident, word, line));
                continue;
            }
            if (char.IsAsciiDigit(c) || c == '.' && p + 1 < s.Length && char.IsAsciiDigit(s[p + 1]))
            {
                var start = p;
                while (p < s.Length && char.IsAsciiDigit(s[p])) p++;
                var isInt = true;
                if (p < s.Length && s[p] == '.' && !(p + 1 < s.Length && char.IsAsciiLetter(s[p + 1])))
                {
                    isInt = false;
                    p++;
                    while (p < s.Length && char.IsAsciiDigit(s[p])) p++;
                }
                if (p < s.Length && s[p] is 'e' or 'E' && p + 1 < s.Length && (char.IsAsciiDigit(s[p + 1]) || s[p + 1] is '+' or '-' && p + 2 < s.Length && char.IsAsciiDigit(s[p + 2])))
                {
                    isInt = false;
                    p += 2;
                    while (p < s.Length && char.IsAsciiDigit(s[p])) p++;
                }
                var t = s[start..p];
                var v = double.Parse(t, CultureInfo.InvariantCulture);
                tokens.Add(Number(t, v, isInt, line));
                continue;
            }
            if (c == '$' && p + 1 < s.Length && char.IsAsciiHexDigit(s[p + 1]) || c == '&' && p + 2 < s.Length && s[p + 1] is 'H' or 'h' && char.IsAsciiHexDigit(s[p + 2]))
            {
                p += c == '$' ? 1 : 2;
                var start = p;
                while (p < s.Length && char.IsAsciiHexDigit(s[p])) p++;
                var v = ulong.Parse(s[start..p], NumberStyles.HexNumber);
                tokens.Add(Number(s[start..p], (double)(int)(uint)v, true, line));
                continue;
            }
            if (c == '%' && p + 1 < s.Length && s[p + 1] is '0' or '1' && (tokens.Count == 0 || tokens[^1].Kind is Tok.Op or Tok.NewLine || tokens[^1].Kind == Tok.Ident && IsOperatorWord(tokens[^1].Text)))
            {
                p++;
                var start = p;
                while (p < s.Length && s[p] is '0' or '1') p++;
                var v = Convert.ToUInt32(s[start..p], 2);
                tokens.Add(Number(s[start..p], (int)v, true, line));
                continue;
            }
            if (c == '"')
            {
                var sb = new StringBuilder();
                p++;
                while (p < s.Length)
                {
                    if (s[p] == '"')
                    {
                        if (p + 1 < s.Length && s[p + 1] == '"')
                        {
                            sb.Append('"');
                            p += 2;
                            continue;
                        }
                        break;
                    }
                    sb.Append(s[p++]);
                }
                if (p >= s.Length) throw new BasicError(line, "The text has no closing quotation mark");
                p++;
                tokens.Add(new Token(Tok.Str, sb.ToString(), line));
                continue;
            }
            // Operators
            foreach (var op in Ops)
            {
                if (string.CompareOrdinal(s, p, op, 0, op.Length) != 0) continue;
                tokens.Add(new Token(Tok.Op, op, line));
                p += op.Length;
                goto next;
            }
            throw new BasicError(line, $"Unexpected character '{c}'");
            next: ;
        }
    }

    private static readonly string[] Ops = ["<>", "<=", ">=", "=", "<", ">", "+", "-", "*", "/", "\\", "^", "&", "(", ")", "[", "]", ",", ";", ":", "#"];

    private static bool IsOperatorWord(string w) => w is "AND" or "OR" or "XOR" or "NOT" or "MOD" or "DIV" or "TO" or "STEP" or "THEN" or "PRINT";

    private static Token Number(string text, double v, bool isInt, int line) =>
        new(Tok.Num, text, line, v, isInt && v is >= int.MinValue and <= int.MaxValue);
}
