using System.Globalization;
using System.Text;

namespace Nova68.Host;

/// <summary>
/// A breakpoint's condition: it stops only when this holds (and Stop When's: it stops when this comes to hold).
/// Comparisons of registers, memory and numbers, and values that change, joined by <c>and</c> and <c>or</c> (<c>and</c>
/// first):
/// <code>
/// d0 = 5            d1.w &lt; 0          a0 &gt;= $FF000000      (a0).b = 0       4(a1).w != $FFFF
/// ($1000).l &gt; 99    score &gt; 10 and lives = 0              d0 = 5 or d1 = 5
/// d0 changes        (score).l changes   lives changes and lives = 0
/// </code>
/// A value <c>changes</c> when it is not what it was when the condition was tested before (at a breakpoint: the time
/// before it was come to; for Stop When: the instruction before).
/// Registers d0–d7, a0–a7, sp, pc, sr and usp, a long unless .b or .w follows; memory in brackets, its address a
/// register, a number, a label or a sum of them (a number before the brackets added to it), a long unless .b, .w or
/// .l (.d: a decimal number of 8 bytes, as Basic keeps them). Numbers as assembler writes them: 10, $FF, %1010, 'A',
/// −1, 1.5. = and != compare at the size (d0.b = $FF and d0.b = −1 both hold for $FF); &lt;, &lt;=, &gt; and &gt;= compare
/// data registers and memory as signed numbers, the other registers as unsigned. A name the editor knows (a label, a
/// Basic variable) is given to <see cref="Parse"/> by its resolver; the machine is sent the condition with them
/// written out (<see cref="Text"/>).
/// </summary>
public sealed class BreakCondition
{
    /// <summary>The condition as the machine is sent it: its names written out, its sizes said.</summary>
    public string Text { get; }

    private readonly Node _root;

    private BreakCondition(Node root)
    {
        _root = root;
        Text = root.ToString()!;
    }

    // ── What a name stands for (the editor's resolver gives these) ──

    /// <summary>What a name in a condition is: a number (a label's address, a constant), or memory (a variable).</summary>
    public abstract record Operand;

    /// <summary>A number: a label's address, a constant.</summary>
    public static Operand Number(double value) => new Num(value, null);

    /// <summary>Memory at an address: <paramref name="bits"/> 8, 16 or 32 a whole number, 64 a decimal one.</summary>
    public static Operand Memory(uint address, int bits) => new Mem([new Num(address, null)], [1], bits);

    private sealed record Num(double Value, string? Written) : Operand
    {
        public override string ToString() => Written ?? (Value == Math.Floor(Value) && Value is >= 0 and < 256
            ? ((long)Value).ToString(CultureInfo.InvariantCulture)
            : Value == Math.Floor(Value) && Math.Abs(Value) <= uint.MaxValue
                ? (Value < 0 ? "-$" : "$") + ((long)Math.Abs(Value)).ToString("X", CultureInfo.InvariantCulture)
                : Value.ToString("R", CultureInfo.InvariantCulture));
    }

    private sealed record Reg(string Name, int Bits) : Operand
    {
        public override string ToString() => Name + Bits switch { 8 => ".b", 16 => ".w", _ => "" };
    }

    /// <summary>Memory: its address the sum of the parts, each with its sign.</summary>
    private sealed record Mem(Operand[] Parts, int[] Signs, int Bits) : Operand
    {
        public override string ToString()
        {
            var s = new StringBuilder("(");
            for (var i = 0; i < Parts.Length; i++)
            {
                if (i > 0) s.Append(Signs[i] < 0 ? "-" : "+");
                else if (Signs[i] < 0) s.Append('-');
                s.Append(Parts[i]);
            }
            return s.Append(')').Append(Bits switch { 8 => ".b", 16 => ".w", 64 => ".d", _ => ".l" }).ToString();
        }
    }

    private abstract record Node;
    private sealed record Compare(Operand Left, string Op, Operand Right) : Node
    {
        public override string ToString() => $"{Left} {Op} {Right}";
    }
    private sealed record Join(Node Left, bool And, Node Right) : Node
    {
        public override string ToString() => $"{Left} {(And ? "and" : "or")} {Right}";
    }
    private sealed record Changes(Operand Value, int Slot) : Node
    {
        public override string ToString() => $"{Value} changes";
    }

    // ── Reading one ──

    private static readonly string[] Registers =
        ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "a0", "a1", "a2", "a3", "a4", "a5", "a6", "a7", "sp", "pc", "sr", "usp"];

    /// <summary>The condition in <paramref name="text"/>; a name in it is asked of <paramref name="names"/> (null: none
    /// known). Throws <see cref="FormatException"/>, saying what is wrong, if it is not one.</summary>
    public static BreakCondition Parse(string text, Func<string, Operand?>? names = null) =>
        new(new Parser(text, names).All());

    /// <summary>The condition, or null and why not.</summary>
    public static (BreakCondition? Condition, string? Error) TryParse(string text, Func<string, Operand?>? names = null)
    {
        try { return (Parse(text, names), null); }
        catch (FormatException e) { return (null, e.Message); }
    }

    private sealed class Parser(string text, Func<string, Operand?>? names)
    {
        private int _at;
        private int _slots;                                     // (the values that may change: a place for each)

        public Node All()
        {
            if (string.IsNullOrWhiteSpace(text)) throw new FormatException("no condition: write one, such as d0 = 5");
            var node = Or();
            Space();
            if (_at < text.Length) throw new FormatException($"\"{text[_at..]}\" is not understood: comparisons are joined by and, or");
            return node;
        }

        private Node Or()
        {
            var left = And();
            while (Word("or") || Symbol("||")) left = new Join(left, false, And());
            return left;
        }

        private Node And()
        {
            var left = Comparison();
            while (Word("and") || Symbol("&&")) left = new Join(left, true, Comparison());
            return left;
        }

        private Node Comparison()
        {
            Space();
            var from = _at;
            var left = Value();
            if (Word("changes") || Word("changed")) return new Changes(left, _slots++);
            var typed = text[from.._at].Trim();                 // (as it was written: its names, not their addresses)
            Space();
            string? op = null;
            foreach (var o in new[] { "==", "!=", "<>", "<=", ">=", "=", "<", ">" })
                if (Symbol(o)) { op = o; break; }
            if (op is null) throw new FormatException($"a comparison after {typed}: =, !=, <, <=, > or >=, such as {typed} = 5, or changes");
            op = op switch { "==" => "=", "<>" => "!=", _ => op };
            return new Compare(left, op, Value());
        }

        private Operand Value()
        {
            Space();
            if (_at >= text.Length) throw new FormatException("something to compare is missing at its end");
            var start = _at;
            if (text[_at] == '(') return Sized(MemoryAt(null), memory: true);
            if (Number() is { } n)
            {
                Space();
                if (_at < text.Length && text[_at] == '(') return Sized(MemoryAt(n), memory: true);   // 4(a0): its offset
                return n;
            }
            var name = Name() ?? throw new FormatException($"\"{text[start..]}\" is not a register, a number or a name");
            if (Registers.Contains(name.ToLowerInvariant()))
                return Sized(new Reg(name.ToLowerInvariant() == "a7" ? "sp" : name.ToLowerInvariant(), 32), memory: false);
            var known = names?.Invoke(name) ?? throw new FormatException($"{name} is not a register, nor a label or variable of the program");
            return known is Mem m && Peek() == '.' ? Sized(m, memory: true) : known;
        }

        // Memory in brackets: its address a sum (with an offset before them)
        private Mem MemoryAt(Num? offset)
        {
            _at++;                                              // (
            var parts = new List<Operand>();
            var signs = new List<int>();
            if (offset is not null) { parts.Add(offset); signs.Add(1); }
            var sign = 1;
            while (true)
            {
                Space();
                if (Symbol("-")) sign = -sign;
                else if (Symbol("+")) { }
                var part = Value() switch
                {
                    Reg r => r with { Bits = 32 },
                    Num v => v,
                    Mem => throw new FormatException("memory in memory: an address is a register, a number or a label, or a sum of them"),
                    var o => o,
                };
                parts.Add(part);
                signs.Add(sign);
                sign = 1;
                Space();
                if (Symbol(")")) break;
                if (_at < text.Length && text[_at] is '+' or '-') continue;
                throw new FormatException("a ) is missing after an address");
            }
            return new Mem([.. parts], [.. signs], 32);
        }

        // A size after it: .b, .w, .l (and for memory .d)
        private Operand Sized(Operand o, bool memory)
        {
            if (Peek() != '.') return o;
            var size = _at + 1 < text.Length ? char.ToLowerInvariant(text[_at + 1]) : ' ';
            var bits = size switch { 'b' => 8, 'w' => 16, 'l' => 32, 'd' when memory => 64, _ => 0 };
            if (bits == 0 || (_at + 2 < text.Length && char.IsLetterOrDigit(text[_at + 2])))
                throw new FormatException($"a size is .b, .w or .l{(memory ? " (.d: a decimal number)" : "")}");
            _at += 2;
            return o switch { Reg r => r with { Bits = bits }, Mem m => m with { Bits = bits }, _ => o };
        }

        private Num? Number()
        {
            var start = _at;
            var negative = false;
            if (Peek() == '-') { negative = true; _at++; Space(); }
            double? value = null;
            if (Peek() == '$' || (Peek() == '0' && _at + 1 < text.Length && text[_at + 1] is 'x' or 'X'))
            {
                _at += Peek() == '$' ? 1 : 2;
                var digits = Run(char.IsAsciiHexDigit);
                if (digits.Length == 0) throw new FormatException("hex digits after $");
                value = ulong.Parse(digits, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
            }
            else if (Peek() == '%' && _at + 1 < text.Length && text[_at + 1] is '0' or '1')
            {
                _at++;
                value = Convert.ToUInt64(Run(c => c is '0' or '1'), 2);
            }
            else if (Peek() == '\'' && text.IndexOf('\'', _at + 1) is var close && close > _at + 1 && close <= _at + 5)
            {
                value = 0;                                      // 'A' … 'NOVA': as assembler packs them
                foreach (var c in text[(_at + 1)..close]) value = value * 256 + (c & 0xFF);
                _at = close + 1;
            }
            else if (char.IsAsciiDigit(Peek()))
                value = double.Parse(Run(c => char.IsAsciiDigit(c) || c == '.'), CultureInfo.InvariantCulture);
            if (value is null)
            {
                _at = start;
                return null;
            }
            return new Num(negative ? -value.Value : value.Value, text[start.._at].Replace(" ", ""));
        }

        private string? Name()
        {
            if (!(char.IsLetter(Peek()) || Peek() == '_' || Peek() == '.')) return null;
            var start = _at;
            _at++;
            Run(c => char.IsLetterOrDigit(c) || c is '_' or '%' or '#' or '$');
            // A size after a register or variable is not part of its name
            return text[start.._at];
        }

        private string Run(Func<char, bool> taken)
        {
            var start = _at;
            while (_at < text.Length && taken(text[_at])) _at++;
            return text[start.._at];
        }

        private bool Word(string word)
        {
            Space();
            if (_at + word.Length > text.Length || !text.AsSpan(_at, word.Length).Equals(word, StringComparison.OrdinalIgnoreCase)) return false;
            if (_at + word.Length < text.Length && char.IsLetterOrDigit(text[_at + word.Length])) return false;
            _at += word.Length;
            return true;
        }

        private bool Symbol(string symbol)
        {
            Space();
            if (!text.AsSpan(_at).StartsWith(symbol, StringComparison.Ordinal)) return false;
            _at += symbol.Length;
            return true;
        }

        private char Peek() => _at < text.Length ? text[_at] : '\0';

        private void Space()
        {
            while (_at < text.Length && char.IsWhiteSpace(text[_at])) _at++;
        }
    }

    // ── Whether it holds ──

    /// <summary>Whether it holds now: <paramref name="register"/> gives a register by its name (d0 … sp, pc, sr,
    /// usp), <paramref name="peek"/> memory's bytes.</summary>
    public bool Holds(Func<string, uint> register, Func<uint, int, byte[]> peek) => Holds(_root, register, peek);

    private bool Holds(Node node, Func<string, uint> register, Func<uint, int, byte[]> peek)
    {
        switch (node)
        {
            case Join j:
                // Both sides tested (a value's change is noted whichever way the other goes)
                bool left = Holds(j.Left, register, peek), right = Holds(j.Right, register, peek);
                return j.And ? left && right : left || right;
            case Compare c:
                return Test(Evaluate(c.Left, register, peek), c.Op, Evaluate(c.Right, register, peek));
            case Changes ch:
            {
                var now = Evaluate(ch.Value, register, peek);
                var had = _was.TryGetValue(ch.Slot, out var before);
                _was[ch.Slot] = now;
                return had && (now.Whole ? now.Raw != before.Raw : now.Number != before.Number);
            }
            default:
                return false;
        }
    }

    private readonly Dictionary<int, Value> _was = [];          // each changing value as it was tested before

    // ── For the CPU's own test (Stop When) ──

    /// <summary>The condition as code the CPU's core tests before each instruction (Cpu.SetCondition): a stack's
    /// operations, each a long and its arguments after it, as nova68cpu.c's C_… have them.</summary>
    public long[] Compile()
    {
        var code = new List<long>();
        Emit(_root, code);
        return [.. code];
    }

    private const long CNum = 1, CReg = 2, CMem = 3, CAdd = 4, CSub = 5, CNeg = 6, CCmp = 7, CAnd = 8, COr = 9, CChanged = 10;
    private static readonly string[] Ops = ["=", "!=", "<", "<=", ">", ">="];

    private static void Emit(Node node, List<long> code)
    {
        switch (node)
        {
            case Join j:
                Emit(j.Left, code);
                Emit(j.Right, code);
                code.Add(j.And ? CAnd : COr);
                break;
            case Compare c:
                Emit(c.Left, code);
                Emit(c.Right, code);
                code.AddRange([CCmp, Array.IndexOf(Ops, c.Op)]);
                break;
            case Changes ch:
                Emit(ch.Value, code);
                code.AddRange([CChanged, ch.Slot]);
                break;
        }
    }

    private static void Emit(Operand o, List<long> code)
    {
        switch (o)
        {
            case Num n:
                code.AddRange([CNum, BitConverter.DoubleToInt64Bits(n.Value)]);
                break;
            case Reg r:
                var index = r.Name switch
                {
                    "pc" => 16, "sr" => 17, "usp" => 18, "sp" => 15,
                    _ => (r.Name[0] == 'd' ? 0 : 8) + (r.Name[1] - '0'),
                };
                code.AddRange([CReg, index, r.Bits, r.Name.StartsWith('d') ? 1 : 0]);
                break;
            case Mem m:
                for (var i = 0; i < m.Parts.Length; i++)
                {
                    Emit(m.Parts[i], code);
                    if (i == 0 && m.Signs[0] < 0) code.Add(CNeg);
                    if (i > 0) code.Add(m.Signs[i] < 0 ? CSub : CAdd);
                }
                code.AddRange([CMem, m.Bits]);
                break;
        }
    }

    // A value: as a number (signed or not, as it is compared by size), its bits as they are, its size (0: a number
    // as written), whether it is whole
    private readonly record struct Value(double Number, long Raw, int Bits, bool Whole);

    private static Value Evaluate(Operand o, Func<string, uint> register, Func<uint, int, byte[]> peek)
    {
        switch (o)
        {
            case Num n:
                return new Value(n.Value, n.Value == Math.Floor(n.Value) ? (long)n.Value : 0, 0, n.Value == Math.Floor(n.Value));
            case Reg r:
            {
                var raw = (long)register(r.Name) & Mask(r.Bits);
                var signed = r.Name.StartsWith('d');
                return new Value(signed ? Signed(raw, r.Bits) : raw, raw, r.Bits, true);
            }
            case Mem m:
            {
                long address = 0;
                for (var i = 0; i < m.Parts.Length; i++)
                {
                    var part = Evaluate(m.Parts[i], register, peek);
                    address += m.Signs[i] * (part.Bits == 0 ? (long)part.Number : part.Raw);
                }
                var at = (uint)(address & 0xFFFFFFFF);
                var bytes = peek(at, m.Bits / 8);
                if (m.Bits == 64)
                {
                    var d = System.Buffers.Binary.BinaryPrimitives.ReadDoubleBigEndian(bytes);
                    return new Value(d, 0, 64, false);
                }
                long raw = 0;
                foreach (var b in bytes) raw = raw << 8 | b;
                return new Value(Signed(raw, m.Bits), raw, m.Bits, true);
            }
            default:
                return default;
        }
    }

    private static long Mask(int bits) => bits >= 64 ? -1 : (1L << bits) - 1;

    private static long Signed(long raw, int bits) => bits >= 64 ? raw : (raw ^ (1L << (bits - 1))) - (1L << (bits - 1));

    private static bool Test(Value a, string op, Value b)
    {
        if (op is "=" or "!=" && a.Whole && b.Whole)
        {
            var bits = Math.Max(a.Bits, b.Bits);
            var same = bits == 0 ? a.Raw == b.Raw : (a.Raw & Mask(bits)) == (b.Raw & Mask(bits));
            return op == "=" ? same : !same;
        }
        return op switch
        {
            "=" => a.Number == b.Number,
            "!=" => a.Number != b.Number,
            "<" => a.Number < b.Number,
            "<=" => a.Number <= b.Number,
            ">" => a.Number > b.Number,
            ">=" => a.Number >= b.Number,
            _ => false,
        };
    }
}
