namespace Nova68.Editor;

public enum TokenKind
{
    Comment,
    Label,
    Mnemonic,
    Directive,
    Register,
    Number,
    String,
    MacroArg,
    Symbol,
}

public readonly record struct Token(int Start, int Length, TokenKind Kind);

/// <summary>
/// Splits a line of 68k assembler into coloured parts. Works on one line at a time and
/// never fails: half-written code just gets fewer colours.
/// </summary>
public static class AsmSyntax
{
    public static readonly HashSet<string> Directives = new(StringComparer.OrdinalIgnoreCase)
    {
        "equ", "set", "=", "dc", "ds", "dcb", "even", "odd", "cnop", "align", "long", "text", "code", "data", "bss",
        "section", "org", "include", "incbin", "incdir", "end", "fail", "macro", "endm", "endmacro", "rept", "repeat",
        "endr", "if", "ifne", "ifeq", "ifgt", "ifge", "iflt", "ifle", "ifd", "ifnd", "ifdef", "ifndef", "else",
        "elseif", "endc", "endif", "rs", "rsreset", "rsset", "opt", "output", "list", "nolist", "xdef", "xref",
        "globl", "global", "public",
    };

    private static readonly HashSet<string> Registers = new(StringComparer.OrdinalIgnoreCase)
    {
        "d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "a0", "a1", "a2", "a3", "a4", "a5", "a6", "a7", "sp", "pc", "zpc",
        "sr", "ccr", "usp", "vbr", "cacr", "sfc", "dfc", "msp", "isp", "fp0", "fp1", "fp2", "fp3", "fp4", "fp5", "fp6",
        "fp7", "fpcr", "fpsr", "fpiar",
    };

    /// <summary>A register, a directive or an instruction (its size after a dot not minded): not a name of one's own.</summary>
    public static bool IsReserved(string word) =>
        Registers.Contains(word) || Directives.Contains(word) || CodeHelp.AsmInstructions.ContainsKey(word.Split('.')[0]);

    private static bool IdentStart(char c) => char.IsAsciiLetter(c) || c is '_' or '.';
    private static bool IdentChar(char c) => char.IsAsciiLetterOrDigit(c) || c is '_' or '.' or '$' or '?' or '@';

    public static List<Token> Tokenize(string line)
    {
        var tokens = new List<Token>();
        var code = CommentStart(line);
        if (code < line.Length) tokens.Add(new Token(code, line.Length - code, TokenKind.Comment));

        var p = 0;
        // A label at column 0
        if (code > 0 && !char.IsWhiteSpace(line[0]))
        {
            while (p < code && !char.IsWhiteSpace(line[p]) && line[p] != '=') p++;
            tokens.Add(new Token(0, p, TokenKind.Label));
        }
        Skip(line, ref p, code);

        // An indented label with a colon
        if (p < code && IdentStart(line[p]))
        {
            var e = p;
            while (e < code && IdentChar(line[e])) e++;
            if (e < code && line[e] == ':')
            {
                tokens.Add(new Token(p, e + 1 - p, TokenKind.Label));
                p = e + 1;
                Skip(line, ref p, code);
            }
        }

        // The mnemonic
        if (p < code)
        {
            var start = p;
            if (line[p] == '=') p++;
            else
                while (p < code && !char.IsWhiteSpace(line[p])) p++;
            var word = line[start..p];

            // "name equ value" written indented
            var q = p;
            Skip(line, ref q, code);
            var e = q;
            while (e < code && !char.IsWhiteSpace(line[e])) e++;
            var next = line[q..e];
            if (tokens.Count == 0 || tokens[^1].Kind != TokenKind.Label)
            {
                if (next.Length > 0 && next.ToLowerInvariant() is "equ" or "set" or "=" or "macro")
                {
                    tokens.Add(new Token(start, p - start, TokenKind.Label));
                    start = q;
                    p = e;
                    word = next;
                }
            }

            var name = word.Contains('.') ? word[..word.LastIndexOf('.')] : word;
            tokens.Add(new Token(start, p - start, Directives.Contains(name) ? TokenKind.Directive : TokenKind.Mnemonic));
        }

        Operands(line, p, code, tokens);
        tokens.Sort((a, b) => a.Start.CompareTo(b.Start));
        return tokens;
    }

    private static void Skip(string s, ref int p, int end)
    {
        while (p < end && char.IsWhiteSpace(s[p])) p++;
    }

    /// <summary>Where the comment starts (; outside quotes, or * at column 0), or the line length.</summary>
    public static int CommentStart(string line)
    {
        if (line.Length > 0 && line[0] == '*') return 0;
        for (var i = 0; i < line.Length; i++)
        {
            var c = line[i];
            if (c == ';') return i;
            if (c is '\'' or '"')
            {
                for (i++; i < line.Length && line[i] != c; i++)
                    if (line[i] == '\\') i++;                    // (\" is in the string)
            }
        }
        return line.Length;
    }

    private static void Operands(string s, int p, int end, List<Token> tokens)
    {
        while (p < end)
        {
            var c = s[p];
            if (c is '\'' or '"')
            {
                var start = p++;
                while (p < end && s[p] != c) p += s[p] == '\\' ? 2 : 1;
                p = Math.Min(p + 1, end);
                tokens.Add(new Token(start, p - start, TokenKind.String));
            }
            else if (c == '\\' && p + 1 < end)
            {
                tokens.Add(new Token(p, 2, TokenKind.MacroArg));
                p += 2;
            }
            else if (c == '#' || c == '$' || c == '%' && p + 1 < end && s[p + 1] is '0' or '1' || char.IsAsciiDigit(c))
            {
                var start = p;
                if (c == '#') p++;
                if (p < end && s[p] is '$' or '%' or '@') p++;
                var digits = p;
                while (p < end && (char.IsAsciiHexDigit(s[p]) || s[p] is 'x' or 'X' or '.' && p > digits)) p++;
                if (p == digits && c == '#')
                {
                    // # before a symbol: colour only the #
                    tokens.Add(new Token(start, 1, TokenKind.Number));
                    continue;
                }
                tokens.Add(new Token(start, Math.Max(1, p - start), TokenKind.Number));
                if (p == start) p++;
            }
            else if (IdentStart(c))
            {
                var start = p;
                while (p < end && IdentChar(s[p])) p++;
                var word = s[start..p];
                var bare = word.Length > 2 && word[^2] == '.' ? word[..^2] : word; // d0.w, a1.l
                tokens.Add(new Token(start, p - start, Registers.Contains(bare) || Registers.Contains(word) ? TokenKind.Register : TokenKind.Symbol));
            }
            else p++;
        }
    }
}
