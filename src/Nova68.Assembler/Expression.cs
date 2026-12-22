using System.Globalization;
using System.Text;

namespace Nova68.Assembler;

/// <summary>
/// A value: a plain number (<see cref="Section"/> &lt; 0), or an offset in a section,
/// which becomes an address when the program is linked.
/// </summary>
public readonly record struct Value(long N, int Section = -1)
{
    public bool IsAbsolute => Section < 0;
}

/// <summary>An error in the source; the assembler reports it with the file and line.</summary>
public sealed class AsmException(string message) : Exception(message);

internal interface IExprContext
{
    /// <summary>The symbol's value, or null if it is not (yet) defined.</summary>
    Value? Lookup(string name);

    /// <summary>A section value as a plain number when the section has a fixed address (org), otherwise null.</summary>
    long? Absolute(Value v);
}

internal abstract class Expr
{
    public abstract Value? Eval(IExprContext ctx);
}

internal sealed class NumExpr(long n) : Expr
{
    public long N { get; } = n;
    public override Value? Eval(IExprContext ctx) => new Value(N);
}

internal sealed class LocExpr(Value v) : Expr
{
    public override Value? Eval(IExprContext ctx) => v;
}

internal sealed class SymExpr(string name) : Expr
{
    public string Name { get; } = name;
    public override Value? Eval(IExprContext ctx) => ctx.Lookup(Name);
}

internal sealed class UnaryExpr(string op, Expr e) : Expr
{
    public override Value? Eval(IExprContext ctx)
    {
        if (e.Eval(ctx) is not { } v) return null;
        if (op == "+") return v;
        var n = Expression.Abs(ctx, v, op);
        return new Value(op switch
        {
            "-" => -n,
            "~" => ~n,
            "!" => n == 0 ? -1 : 0,
            _ => throw new AsmException($"Unknown operator {op}"),
        });
    }
}

internal sealed class BinaryExpr(string op, Expr a, Expr b) : Expr
{
    /// <summary>Written in brackets.</summary>
    public bool Bracketed { get; set; }

    public override Value? Eval(IExprContext ctx)
    {
        if (a.Eval(ctx) is not { } x || b.Eval(ctx) is not { } y) return null;
        switch (op)
        {
            case "+":
                if (!x.IsAbsolute && !y.IsAbsolute)
                    throw new AsmException("Two addresses cannot be added");
                return x.IsAbsolute ? y with { N = x.N + y.N } : x with { N = x.N + y.N };
            case "-":
                if (x.Section == y.Section) return new Value(x.N - y.N);
                if (y.IsAbsolute) return x with { N = x.N - y.N };
                // Different sections with fixed addresses still give a number
                if (ctx.Absolute(x) is { } ax && ctx.Absolute(y) is { } ay) return new Value(ax - ay);
                throw new AsmException("Addresses in different sections cannot be subtracted");
        }

        var l = Expression.Abs(ctx, x, op);
        var r = Expression.Abs(ctx, y, op);
        static long T(bool c) => c ? -1 : 0;
        return new Value(op switch
        {
            "*" => l * r,
            "/" => r == 0 ? throw new AsmException("Division by zero") : l / r,
            "%" or "//" => r == 0 ? throw new AsmException("Division by zero") : l % r,
            "<<" => (long)((ulong)l << (int)(r & 63)),
            ">>" => (long)((ulong)l >> (int)(r & 63)),
            "&" => l & r,
            "|" or "!" => l | r,
            "^" => l ^ r,
            "=" or "==" => T(l == r),
            "!=" or "<>" => T(l != r),
            "<" => T(l < r),
            ">" => T(l > r),
            "<=" => T(l <= r),
            ">=" => T(l >= r),
            "&&" => T(l != 0 && r != 0),
            "||" => T(l != 0 || r != 0),
            _ => throw new AsmException($"Unknown operator {op}"),
        });
    }
}

/// <summary>
/// Parses expressions with the usual (C-like) operator precedence, as vasm and Devpac
/// do. Numbers: 123, $7F, 0x7F, %1010, @17, 'AB'. <c>*</c> is the current address.
/// rmac has no precedence: it computes from left to right, A+B*4 as (A+B)*4. Where that
/// groups an expression otherwise (an operator after one of lower precedence, outside
/// brackets), the parse tells it, with the brackets that make the two the same.
/// </summary>
internal sealed class Expression
{
    private readonly string _s;
    private int _p;
    private readonly Func<string, string> _qualify;
    private readonly Value _location;
    private readonly List<(int From, int To)> _leftToRight = [];   // what rmac would not compute first

    private Expression(string s, Func<string, string> qualify, Value location)
    {
        _s = s;
        _qualify = qualify;
        _location = location;
    }

    public static long Abs(IExprContext ctx, Value v, string op)
    {
        if (v.IsAbsolute) return v.N;
        return ctx.Absolute(v) ?? throw new AsmException($"An address cannot be used with {op} (it is relocated when the program is loaded)");
    }

    /// <param name="qualify">Turns a local label (.name) into its full name.</param>
    /// <param name="location">The value of <c>*</c>.</param>
    public static Expr Parse(string text, Func<string, string> qualify, Value location) =>
        Parse(text, qualify, location, out _);

    /// <param name="rmac">Null, or how rmac reads the expression (written so it reads so here
    /// too) and how it must be written for rmac to compute it as it is computed here: brackets
    /// around each part rmac would not compute first.</param>
    public static Expr Parse(string text, Func<string, string> qualify, Value location, out (string Reads, string Write)? rmac)
    {
        var p = new Expression(text, qualify, location);
        var e = p.ParseBinary(0);
        p.Skip();
        if (p._p < p._s.Length)
            throw new AsmException($"Unexpected '{text[p._p..]}' in expression '{text.Trim()}'");
        rmac = p.Bracketed() is { } write ? (new Expression(text, qualify, location).LeftToRight(), write) : null;
        return e;
    }

    // The text with brackets around the parts found (from the right, so the places stay)
    private string? Bracketed()
    {
        if (_leftToRight.Count == 0) return null;
        var marks = _leftToRight.SelectMany(r => new[] { (At: r.From, Mark: "(", Order: 1), (At: r.To, Mark: ")", Order: 0) })
            .OrderByDescending(m => m.At).ThenByDescending(m => m.Order);
        var text = _s;
        foreach (var (at, mark, _) in marks) text = text.Insert(at, mark);
        return text.Trim();
    }

    // The expression as rmac reads it, from left to right, with the brackets that make the usual
    // precedence read it so: what comes before an operator that binds harder than one in it, in brackets
    private string LeftToRight()
    {
        var text = LeftToRightOperand();
        var lowest = int.MaxValue;                     // the loosest operator outside brackets so far
        while (true)
        {
            Skip();
            if (Operator() is not var (op, level)) return text;
            _p += op.Length;
            var operand = LeftToRightOperand();
            if (lowest < level) text = $"({text})";
            text += op + operand;
            lowest = lowest < level ? level : Math.Min(lowest, level);
        }
    }

    // A value, or what is in brackets as rmac reads it
    private string LeftToRightOperand()
    {
        Skip();
        if (_p < _s.Length && _s[_p] is '-' or '+' or '~' or '!')
            return _s[_p++] + LeftToRightOperand();
        if (_p < _s.Length && _s[_p] == '(')
        {
            _p++;
            var inside = LeftToRight();
            Skip();
            _p++;                                      // (the bracket closed: the parse found it)
            return $"({inside})";
        }
        var start = _p;
        ParseUnary();
        return _s[start.._p].Trim();
    }

    private (string Op, int Level)? Operator()
    {
        for (var level = 0; level < Levels.Length; level++)
            if (OperatorOf(level) is { } op) return (op, level);
        return null;
    }

    private static readonly string[][] Levels =
    [
        ["||"],
        ["&&"],
        ["|", "!"],
        ["^"],
        ["&"],
        ["==", "!=", "<>", "="],
        ["<=", ">=", "<", ">"],
        ["<<", ">>"],
        ["+", "-"],
        ["*", "//", "/", "%"],
    ];

    private Expr ParseBinary(int level)
    {
        if (level == Levels.Length) return ParseUnary();
        var left = ParseBinary(level + 1);
        while (true)
        {
            Skip();
            var op = OperatorOf(level);
            if (op is null) return left;
            _p += op.Length;
            Skip();
            var from = _p;
            var right = ParseBinary(level + 1);
            if (right is BinaryExpr { Bracketed: false })     // an operator of higher precedence after this one: rmac
            {                                                  // computes this one first
                var to = _p;
                while (to > from && char.IsWhiteSpace(_s[to - 1])) to--;
                _leftToRight.Add((from, to));
            }
            left = new BinaryExpr(op, left, right);
        }
    }

    // The operator of the level here, if one is
    private string? OperatorOf(int level) =>
        Levels[level].FirstOrDefault(o => At(o) && !(o == "!" && At("!=")) && !(o == "<" && (At("<<") || At("<=") || At("<>")))
            && !(o == ">" && (At(">>") || At(">="))) && !(o == "|" && At("||")) && !(o == "&" && At("&&")) && !(o == "=" && At("==")) && !(o == "/" && At("//")));

    private bool At(string s) => string.CompareOrdinal(_s, _p, s, 0, s.Length) == 0;

    private void Skip()
    {
        while (_p < _s.Length && char.IsWhiteSpace(_s[_p])) _p++;
    }

    private Expr ParseUnary()
    {
        Skip();
        if (_p >= _s.Length) throw new AsmException($"Missing value in expression '{_s.Trim()}'");
        var c = _s[_p];
        if (c is '-' or '+' or '~' or '!')
        {
            _p++;
            var e = ParseUnary();
            if (c == '-' && e is NumExpr n) return new NumExpr(-n.N);
            return new UnaryExpr(c.ToString(), e);
        }
        if (c == '(')
        {
            _p++;
            var e = ParseBinary(0);
            Skip();
            if (_p >= _s.Length || _s[_p] != ')') throw new AsmException($"Missing ) in '{_s.Trim()}'");
            _p++;
            if (e is BinaryExpr b) b.Bracketed = true;
            return e;
        }
        if (c == '*')
        {
            _p++;
            return new LocExpr(_location);
        }
        if (c is '\'' or '"')
            return new NumExpr(ParseChars());
        if (c == '$' || c == '%' || c == '@' || char.IsAsciiDigit(c))
            return new NumExpr(ParseNumber());
        if (IsIdentStart(c))
        {
            var start = _p;
            while (_p < _s.Length && IsIdentChar(_s[_p])) _p++;
            return new SymExpr(_qualify(_s[start.._p]));
        }
        throw new AsmException($"Unexpected '{c}' in expression '{_s.Trim()}'");
    }

    public static bool IsIdentStart(char c) => char.IsAsciiLetter(c) || c is '_' or '.';
    public static bool IsIdentChar(char c) => char.IsAsciiLetterOrDigit(c) || c is '_' or '.' or '$' or '?' or '@';

    private long ParseChars()
    {
        var quote = _s[_p++];
        long v = 0;
        var count = 0;
        while (true)
        {
            if (_p >= _s.Length) throw new AsmException("Missing closing quote");
            var ch = _s[_p++];
            if (ch == quote)
            {
                if (_p < _s.Length && _s[_p] == quote) _p++; // '' is a quote
                else break;
            }
            else if (ch == '\\' && _p < _s.Length && Escape(_s[_p]) is { } escaped)
            {
                ch = escaped;
                _p++;
            }
            v = v << 8 | (byte)ch; // source text is read byte for byte (Latin-1)
            if (++count > 4) throw new AsmException("A character constant can hold at most 4 characters");
        }
        return v;
    }

    private long ParseNumber()
    {
        int radix = 10;
        var c = _s[_p];
        if (c == '$') { radix = 16; _p++; }
        else if (c == '%') { radix = 2; _p++; }
        else if (c == '@') { radix = 8; _p++; }
        else if (c == '0' && _p + 1 < _s.Length && _s[_p + 1] is 'x' or 'X') { radix = 16; _p += 2; }

        var start = _p;
        ulong v = 0;
        while (_p < _s.Length)
        {
            var d = HexDigit(_s[_p]);
            if (d < 0 || d >= radix) break;
            v = v * (ulong)radix + (ulong)d;
            _p++;
        }
        if (_p == start) throw new AsmException($"Bad number in '{_s.Trim()}'");
        if (_p < _s.Length && (_s[_p] == '.' && _p + 1 < _s.Length && char.IsAsciiDigit(_s[_p + 1]) || IsIdentChar(_s[_p]) && _s[_p] != '.'))
            throw new AsmException($"Bad number in '{_s.Trim()}'");
        return (long)v;
    }

    private static int HexDigit(char c) => c switch
    {
        >= '0' and <= '9' => c - '0',
        >= 'a' and <= 'f' => c - 'a' + 10,
        >= 'A' and <= 'F' => c - 'A' + 10,
        _ => -1,
    };

    /// <summary>A floating-point literal (1.5, -2e3, or an integer), or null if the text is not one.</summary>
    public static double? ParseFloat(string text)
    {
        var t = text.Trim();
        if (t.Length == 0 || t[0] == '$' || t[0] == '%' || t[0] == '@') return null;
        return double.TryParse(t, NumberStyles.Float, CultureInfo.InvariantCulture, out var d) ? d : null;
    }

    /// <summary>Splits on commas outside parentheses, brackets and quotes.</summary>
    public static List<string> SplitOperands(string s)
    {
        var parts = new List<string>();
        var depth = 0;
        var start = 0;
        for (var i = 0; i < s.Length; i++)
        {
            var c = s[i];
            if (c is '\'' or '"') i = ClosingQuote(s, i);
            else if (c is '(' or '[' or '{') depth++;
            else if (c is ')' or ']' or '}') depth--;
            else if (c == ',' && depth == 0)
            {
                parts.Add(s[start..i].Trim());
                start = i + 1;
            }
        }
        var last = s[start..].Trim();
        if (last.Length > 0 || parts.Count > 0) parts.Add(last);
        return parts;
    }

    /// <summary>What a backslash and <paramref name="c"/> are in quotes, as rmac has them (\n a line feed, \" the quote
    /// itself, …), or null: then both characters are kept.</summary>
    public static char? Escape(char c) => c switch
    {
        'b' => '\b', 'e' => '\x1B', 'f' => '\f', 'n' => '\n', 'r' => '\r', 't' => '\t',
        '\\' or '!' or '{' => '\\', '"' or '\'' => c, _ => null,
    };

    /// <summary>Where the quote that opens at <paramref name="open"/> is closed (past quotes written twice and those
    /// after a backslash), or the text's length.</summary>
    public static int ClosingQuote(string s, int open)
    {
        for (var i = open + 1; i < s.Length; i++)
        {
            if (s[i] == '\\') i++;
            else if (s[i] == s[open])
            {
                if (i + 1 < s.Length && s[i + 1] == s[open]) i++;
                else return i;
            }
        }
        return s.Length;
    }

    /// <summary>The bytes of a quoted string, or null if the text is not exactly one quoted string.</summary>
    public static byte[]? QuotedString(string text) => QuotedString(text, out _);

    /// <summary>… and the first character after a backslash that means nothing there, or null.</summary>
    public static byte[]? QuotedString(string text, out char? unknown)
    {
        unknown = null;
        var t = text.Trim();
        if (t.Length < 2 || t[0] is not ('\'' or '"') || t[^1] != t[0]) return null;
        var q = t[0];
        var sb = new List<byte>();
        for (var i = 1; i < t.Length - 1; i++)
        {
            if (t[i] == q)
            {
                if (i + 1 < t.Length - 1 && t[i + 1] == q) { sb.Add((byte)q); i++; continue; }
                return null; // more after the closing quote
            }
            if (t[i] == '\\')
            {
                if (i + 1 >= t.Length - 1) return null; // (the last quote is the string's own: it is not closed)
                if (Escape(t[i + 1]) is { } escaped)
                {
                    sb.Add((byte)escaped);
                    i++;
                    continue;
                }
                unknown ??= t[i + 1];
            }
            sb.Add((byte)t[i]);
        }
        return sb.ToArray();
    }

    internal static readonly Encoding Latin1 = Encoding.Latin1;
}
