namespace Nova68.Editor;

/// <summary>
/// Colours a line of Nova 68 Basic: commands and the words of the language as
/// mnemonics, built-in functions as directives, labels, numbers, texts and comments.
/// </summary>
public static class BasicSyntax
{
    public static IReadOnlyCollection<string> Keywords => Words;
    public static IReadOnlyCollection<string> FunctionNames => Functions;

    private static readonly HashSet<string> Words = new(StringComparer.OrdinalIgnoreCase)
    {
        "PRINT", "LPRINT", "IF", "THEN", "ELSE", "ELSEIF", "ENDIF", "END", "FOR", "TO", "STEP", "NEXT", "WHILE", "WEND", "REPEAT",
        "UNTIL", "DO", "LOOP", "EXIT", "GOTO", "GOSUB", "RETURN", "ON", "PROC", "FUNCTION", "LOCAL", "DIM", "CONST",
        "SELECT", "CASE", "IS", "DEFAULT", "INC", "DEC", "SWAP", "DATA", "READ", "RESTORE", "INPUT", "LET", "AND",
        "OR", "XOR", "NOT", "MOD", "DIV", "CLS", "LOCATE", "INK", "PAPER", "WAIT", "VBL", "TRACK", "LOAD", "PLAY",
        "STOP", "POKE", "DOKE", "LOKE", "PALETTE", "BACKDROP", "RANDOMIZE", "ASM", "AT", "REM", "YM", "MSGBOX", "FORM", "DIALOG", "REDRAW", "POPUP",
        "PLOT", "LINE", "BOX", "BAR", "CIRCLE", "CIRCLEF", "ELLIPSE", "FILL", "CLSG", "INKG", "TEXT", "SPRITE", "IMAGE", "FONT",
        "OFF", "POS", "MOVE", "FRAME", "ZOOM", "ROTATE", "ALPHA", "HANDLE", "PRIORITY", "ANIM", "SCREEN", "DOUBLE", "BUFFER",
        "WIDTH", "HEIGHT", "TILE", "SCROLL", "MAP", "SET", "DRAW", "OBJECT", "OBJECTS", "MIDDLE", "SHOW", "CAMERA", "KEEP", "GROUP", "UNGROUP", "CLEARGROUP", "BOB", "PASTE", "GET", "OPEN", "CLOSE", "APPEND", "OUT", "IN", "NET", "ERROR", "RESUME", "SAM", "SAY", "VOICE", "LASER", "EXPLOSION", "COIN", "BLIP", "HIT", "POWERUP", "JUMP",
    };

    private static readonly HashSet<string> Functions = new(StringComparer.OrdinalIgnoreCase)
    {
        "ABS", "INT", "SGN", "SQR", "SIN", "COS", "TAN", "ATN", "EXP", "LOG", "LOG10", "LOG2", "MIN", "MAX", "RND", "LEN",
        "ASC", "VAL", "INSTR", "FIND", "FINDLAST", "PEEK", "DEEK", "LEEK", "MILLIS", "TICKS", "TIMER", "TRACKPLAYING",
        "TRACKPOS", "TRACKROW", "TRACKSYNC", "TRACKHIT", "TRACKPAD", "PI", "LEFT$", "RIGHT$", "MID$", "CHR$", "STR$", "HEX$", "HEX", "UPPER$", "LOWER$",
        "SPACE$", "STRING$", "TRIM$", "REPEAT$", "REPLACE$", "WORD$", "INKEY$", "POINT", "HITBOX", "HIT", "HITCIRCLE", "HITGROUP", "HITBOXGROUP", "HITCIRCLEGROUP", "SPRITE#",
        "KEYSTATE", "JOYSTATE", "JOYAXIS", "MOUSEX", "MOUSEY", "MOUSEKEY", "MOUSEWHEEL", "EOF", "LOC", "ERR$", "ERL",
    };

    public static List<Token> Tokenize(string line)
    {
        var tokens = new List<Token>();
        var p = 0;
        var first = true;
        while (p < line.Length)
        {
            var c = line[p];
            if (char.IsWhiteSpace(c))
            {
                p++;
                continue;
            }
            if (c == '\'' || c == ';' && (p == 0 || char.IsWhiteSpace(line[p - 1])))
            {
                tokens.Add(new Token(p, line.Length - p, TokenKind.Comment));
                break;
            }
            if (c == '"')
            {
                var start = p++;
                while (p < line.Length && line[p] != '"') p++;
                if (p < line.Length) p++;
                tokens.Add(new Token(start, p - start, TokenKind.String));
                first = false;
                continue;
            }
            if (char.IsAsciiDigit(c) || c == '$' && p + 1 < line.Length && char.IsAsciiHexDigit(line[p + 1])
                || c == '%' && p + 1 < line.Length && line[p + 1] is '0' or '1' && (p == 0 || !char.IsAsciiLetterOrDigit(line[p - 1])))
            {
                var start = p++;
                while (p < line.Length && (char.IsAsciiHexDigit(line[p]) || line[p] is '.' or 'x')) p++;
                tokens.Add(new Token(start, p - start, TokenKind.Number));
                first = false;
                continue;
            }
            if (char.IsAsciiLetter(c) || c == '_')
            {
                var start = p;
                while (p < line.Length && (char.IsAsciiLetterOrDigit(line[p]) || line[p] == '_')) p++;
                if (p < line.Length && line[p] is '$' or '%' or '#') p++;
                var word = line[start..p];
                if (word.Equals("REM", StringComparison.OrdinalIgnoreCase))
                {
                    tokens.Add(new Token(start, line.Length - start, TokenKind.Comment));
                    break;
                }
                var label = first && p < line.Length && line[p] == ':' && !Words.Contains(word);
                var kind = label ? TokenKind.Label
                    : Words.Contains(word) ? TokenKind.Mnemonic
                    : Functions.Contains(word) ? TokenKind.Directive
                    : TokenKind.Symbol;
                tokens.Add(new Token(start, p - start + (label ? 1 : 0), kind));
                if (label) p++;
                first = false;
                continue;
            }
            p++;
            first = false;
        }
        return tokens;
    }
}
