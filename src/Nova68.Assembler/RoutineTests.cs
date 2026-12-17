using System.Text;
using System.Text.RegularExpressions;

namespace Nova68.Assembler;

/// <summary>
/// A test of one of the program's own routines, written as a comment above its label (rmac and the other
/// assemblers pass over it):
/// <code>
/// ; test: d0=7 d1=6 => d0=42
/// mul16:  muls.w  d1,d0
///         rts
/// </code>
/// Before =>, what it is given: registers (d0=7, d0.w=-1: the low word, the rest as a register not given),
/// memory for a register to point at ("text" with a zero after it, dc.b(1,2,"hi"), dc.w(…), dc.l(…),
/// ds.b(16) cleared, ds.w(…), ds.l(…)), memory at an address ((score).w=5, (buf)="hi") and the flags (x=1).
/// After =>, what is to be so when it returns: registers (d0=42, d0.w=5; a0=a0+5: a register in a value is
/// as it was given), memory ((a1)="ABC": where a1 pointed when it was called), the flags (z=1), its cycles
/// (cycles&lt;=200) and the registers it keeps (keeps=d2-d7/a2-a6). A test may name its routine
/// (; test strlen: …) and then stand anywhere. In a file, "; tests keep: d2-d7/a2-a6" asks that of each test
/// in it, and "; tests from: label" runs the program to the label first (its setting up done), each test
/// then from there. The machine's RoutineRunner (Nova68.Core) runs them.
/// </summary>
/// <param name="Routine">The label called (a local one with its global label: start.loop).</param>
/// <param name="Text">The test as it is written, after "test:".</param>
/// <param name="Keeps">The registers it must keep (; tests keep: in its file): d0–d7 bits 0–7, a0–a6 bits 8–14.</param>
/// <param name="Error">Why it cannot be run as written, or null.</param>
public sealed record RoutineTest(string File, int Line, string Routine, string Text, ushort Keeps = 0, string? Error = null)
{
    /// <summary>What it is given (before =>).</summary>
    public string Given => Split(Text).Given;

    /// <summary>What is to be so after it (after =>), or "".</summary>
    public string Expected => Split(Text).Expected;

    internal static (string Given, string Expected) Split(string text)
    {
        var at = RoutineTests.Outside(text, "=>");
        return at < 0 ? (text.Trim(), "") : (text[..at].Trim(), text[(at + 2)..].Trim());
    }
}

/// <summary>The tests of a program, from its sources, and where they start.</summary>
/// <param name="From">"; tests from: label": the label the program is run to before them, or null (they start
/// where the program does, nothing of it run).</param>
public sealed record RoutineTestSet(IReadOnlyList<RoutineTest> Tests, string? From = null, string? FromFile = null, int FromLine = 0);

/// <summary>A test made ready to run, the program loaded at a base: the numbers given and the ones looked for.</summary>
public sealed class RoutineCall
{
    /// <summary>What a register not given holds when the routine is called (so a routine that reads one finds out).</summary>
    public const uint Unset = 0xDEADBEEF;

    /// <summary>The bytes before and after each piece of memory given (to see it written past): their value.</summary>
    public const byte GuardByte = 0xA5;

    public const int GuardLength = 16;

    /// <summary>The routine's address.</summary>
    public uint Address { get; set; }

    /// <summary>d0–d7, a0–a6: the value given and which of its bits (0: not given).</summary>
    public (uint Value, uint Mask)[] Registers { get; } = new (uint, uint)[15];

    /// <summary>The flags given (x n z v c: bits 4–0) and which.</summary>
    public (int Value, int Mask) Flags { get; set; }

    /// <summary>The memory given: where, and what.</summary>
    public List<(uint Address, byte[] Bytes)> Memory { get; } = [];

    /// <summary>The bytes round the memory given for registers to point at, which are to stay as they are.</summary>
    public List<RoutineGuard> Guards { get; } = [];

    public List<RoutineCheck> Checks { get; } = [];

    /// <summary>The registers it must keep, as <see cref="RoutineTest.Keeps"/>.</summary>
    public ushort Keeps { get; set; }

    /// <summary>The most cycles it may take (cycles&lt;=), or null.</summary>
    public long? MaxCycles { get; set; }

    /// <summary>Why it cannot be run, or null.</summary>
    public string? Error { get; set; }

    /// <summary>The value a register holds when the routine is called: as given, the rest <see cref="Unset"/>.</summary>
    public uint AtCall(int register)
    {
        var (value, mask) = Registers[register];
        return (Unset & ~mask) | (value & mask);
    }

    public static string RegisterName(int register) => register < 8 ? $"d{register}" : $"a{register - 8}";
}

/// <param name="What">The item that gave it (a1=ds.b(16)).</param>
/// <param name="After">After the memory given (else before it).</param>
public sealed record RoutineGuard(uint Address, string What, bool After);

/// <summary>Something looked for when the routine has returned; <see cref="Text"/> as it is written.</summary>
public abstract record RoutineCheck(string Text);

/// <param name="Register">d0–d7, a0–a6: 0–14.</param>
/// <param name="Size">1, 2 or 4: the low byte, word or all of it.</param>
public sealed record RegisterCheck(string Text, int Register, int Size, uint Value) : RoutineCheck(Text);

/// <param name="IsText">Written as text ("ABC"), so shown as text too.</param>
/// <param name="IsNumber">A number in a size ((score).w=5), so shown as a number.</param>
public sealed record MemoryCheck(string Text, uint Address, byte[] Bytes, bool IsText, bool IsNumber = false) : RoutineCheck(Text);

/// <param name="Bit">x n z v c: 4–0.</param>
public sealed record FlagCheck(string Text, int Bit, bool Set) : RoutineCheck(Text);

/// <param name="Less">cycles&lt;N (else cycles&lt;=N, or = when <paramref name="Equal"/>).</param>
public sealed record CyclesCheck(string Text, long Cycles, bool Less, bool Equal) : RoutineCheck(Text);

public static partial class RoutineTests
{
    [GeneratedRegex(@"^(?:\s*;+|\*)\s*test(?:\s+(?<name>[A-Za-z_.][\w.$?@]*))?\s*:(?<body>.*)$", RegexOptions.IgnoreCase)]
    private static partial Regex TestLine();

    [GeneratedRegex(@"^(?:\s*;+|\*)\s*tests\s+(?<what>from|keep)\s*:\s*(?<body>.*?)\s*$", RegexOptions.IgnoreCase)]
    private static partial Regex SettingLine();

    // A label at the line's start (a colon after it optional), or after spaces with a colon
    [GeneratedRegex(@"^(?:(?<name>[A-Za-z_.][\w.$?@]*)(?=:|\s|$)|\s+(?<name>[A-Za-z_.][\w.$?@]*):)")]
    private static partial Regex LabelLine();

    /// <summary>The tests in the sources of <paramref name="program"/> (each file it was made from).</summary>
    public static RoutineTestSet Find(AssemblyResult program)
    {
        var tests = new List<RoutineTest>();
        string? from = null, fromFile = null;
        var fromLine = 0;
        foreach (var file in program.Lines.Select(l => l.File).Distinct())
        {
            string[] lines;
            try { lines = File.ReadAllLines(file); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { continue; }
            var set = Find(file, lines);
            tests.AddRange(set.Tests);
            if (from is null && set.From is not null) (from, fromFile, fromLine) = (set.From, set.FromFile, set.FromLine);
        }
        return new RoutineTestSet(tests, from, fromFile, fromLine);
    }

    /// <summary>The tests in one file's lines.</summary>
    public static RoutineTestSet Find(string file, IReadOnlyList<string> lines)
    {
        var tests = new List<RoutineTest>();
        var waiting = new List<(int Line, string Text)>();     // tests above the next label
        ushort keeps = 0;
        string? global = null, from = null;
        var fromLine = 0;
        string Qualify(string name) => name.StartsWith('.') && global is not null ? global + name : name;

        for (var i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (SettingLine().Match(line) is { Success: true } setting)
            {
                var body = setting.Groups["body"].Value;
                if (setting.Groups["what"].Value.Equals("keep", StringComparison.OrdinalIgnoreCase))
                {
                    if (RegisterList(body) is { } list) keeps = list;
                    else tests.Add(new RoutineTest(file, i + 1, "", line.Trim(), Error: $"\"{body}\" is not a list of registers (d2-d7/a2-a6)"));
                }
                else if (from is null)
                {
                    from = body;
                    fromLine = i + 1;
                }
                continue;
            }
            if (TestLine().Match(line) is { Success: true } test)
            {
                var text = test.Groups["body"].Value.Trim();
                if (test.Groups["name"].Success) tests.Add(new RoutineTest(file, i + 1, Qualify(test.Groups["name"].Value), text, keeps));
                else waiting.Add((i + 1, text));
                continue;
            }
            var trimmed = line.TrimStart();
            if (trimmed.Length == 0 || trimmed[0] == ';' || line.StartsWith('*')) continue;
            string? label = null;
            if (LabelLine().Match(line) is { Success: true } m)
            {
                label = m.Groups["name"].Value;
                if (!label.StartsWith('.')) global = label;
            }
            foreach (var (n, text) in waiting)
                tests.Add(label is null
                    ? new RoutineTest(file, n, "", text, keeps, "a test stands just above the label of its routine (or names it: ; test name: …)")
                    : new RoutineTest(file, n, Qualify(label), text, keeps));
            waiting.Clear();
        }
        foreach (var (n, text) in waiting)
            tests.Add(new RoutineTest(file, n, "", text, keeps, "a test stands just above the label of its routine (or names it: ; test name: …)"));
        return new RoutineTestSet([.. tests.OrderBy(t => t.Line)], from, from is null ? null : file, fromLine);
    }

    /// <summary>
    /// <paramref name="test"/> made ready to run: <paramref name="program"/> loaded at <paramref name="baseAddress"/>,
    /// what it gives registers to point at placed from <paramref name="scratch"/> on.
    /// </summary>
    public static RoutineCall Plan(RoutineTest test, AssemblyResult program, uint baseAddress, uint scratch)
    {
        var call = new RoutineCall { Keeps = test.Keeps };
        if (test.Error is not null)
        {
            call.Error = test.Error;
            return call;
        }
        try
        {
            var plan = new Planner(program, baseAddress, scratch, test.Routine, call);
            if (!program.Labels.Contains(test.Routine))
                throw new AsmException(program.Symbols.ContainsKey(test.Routine)
                    ? $"{test.Routine} is not a label in the program" : $"there is no label {test.Routine}");
            call.Address = baseAddress + (uint)program.Symbols[test.Routine];
            var (given, expected) = RoutineTest.Split(test.Text);
            plan.Given(Items(given));
            plan.Expected(Items(expected));
        }
        catch (AsmException e)
        {
            call.Error = e.Message;
        }
        return call;
    }

    // ── Reading the items ──────────────────────────────────────────────

    /// <summary>Where <paramref name="what"/> is in <paramref name="text"/> outside quotes and brackets, or −1.</summary>
    public static int Outside(string text, string what)
    {
        var depth = 0;
        for (var i = 0; i < text.Length; i++)
        {
            var c = text[i];
            if (c is '"' or '\'')
            {
                for (i++; i < text.Length && text[i] != c; i++) { }
                continue;
            }
            if (c == '(') depth++;
            else if (c == ')') depth--;
            else if (depth == 0 && string.CompareOrdinal(text, i, what, 0, what.Length) == 0) return i;
        }
        return -1;
    }

    // The items, apart where there are spaces or commas outside quotes and brackets
    private static List<string> Items(string text)
    {
        var items = new List<string>();
        var depth = 0;
        var start = 0;
        for (var i = 0; i < text.Length; i++)
        {
            var c = text[i];
            if (c is '"' or '\'')
            {
                var q = c;
                for (i++; i < text.Length; i++)
                {
                    if (text[i] != q) continue;
                    if (i + 1 < text.Length && text[i + 1] == q) { i++; continue; }
                    break;
                }
            }
            else if (c == '(') depth++;
            else if (c == ')') depth--;
            else if (depth == 0 && (char.IsWhiteSpace(c) || c == ','))
            {
                if (i > start) items.Add(text[start..i]);
                start = i + 1;
            }
        }
        if (start < text.Length) items.Add(text[start..]);
        return items;
    }

    /// <summary>A register list as movem writes it (d2-d7/a2-a6), as a mask (d0–d7 bits 0–7, a0–a6 bits 8–14), or null.</summary>
    public static ushort? RegisterList(string text)
    {
        ushort mask = 0;
        foreach (var part in text.Split('/', StringSplitOptions.TrimEntries))
        {
            var range = part.Split('-', StringSplitOptions.TrimEntries);
            if (range.Length is < 1 or > 2 || Register(range[0]) is not { } first) return null;
            var last = range.Length == 2 ? Register(range[1]) : first;
            if (last is null || last < first || (first < 8) != (last < 8)) return null;
            for (var r = first; r <= last; r++) mask |= (ushort)(1 << r);
        }
        return mask;
    }

    // d0–d7, a0–a6: 0–14; a7 and sp: 15
    private static int? Register(string name)
    {
        var n = name.ToLowerInvariant();
        if (n == "sp") return 15;
        if (n.Length == 2 && n[0] is 'd' or 'a' && n[1] is >= '0' and <= '7') return (n[0] == 'd' ? 0 : 8) + n[1] - '0';
        return null;
    }

    /// <summary>The registers of a mask, as a list (d0-d1/a0).</summary>
    public static string RegisterNames(ushort mask)
    {
        var parts = new List<string>();
        for (var r = 0; r < 15; r++)
        {
            if ((mask & (1 << r)) == 0) continue;
            var end = r;
            while (end + 1 < 15 && end + 1 != 8 && (mask & (1 << (end + 1))) != 0) end++;
            parts.Add(end == r ? RoutineCall.RegisterName(r) : $"{RoutineCall.RegisterName(r)}-{RoutineCall.RegisterName(end)}");
            r = end;
        }
        return string.Join("/", parts);
    }

    private const string Flags = "xnzvc";

    private sealed class Planner(AssemblyResult program, uint baseAddress, uint scratch, string routine, RoutineCall call) : IExprContext
    {
        private uint _free = scratch;
        private string? _unknown;
        private int? _unset;                                // a register not given, read in an address
        private readonly string? _global = routine.Split('.')[0] is { Length: > 0 } g ? g : null;

        public void Given(List<string> items)
        {
            var memory = new List<(string Item, string Target, string Value)>();
            foreach (var item in items)
            {
                var (target, op, value) = Apart(item);
                if (op != "=") throw new AsmException($"{item}: what is given is given with = ({target}=…)");
                var t = target.ToLowerInvariant();
                if (t.StartsWith('(')) { memory.Add((item, target, value)); continue; }
                if (t.Length == 1 && Flags.Contains(t[0]))
                {
                    var bit = 4 - Flags.IndexOf(t[0]);
                    var set = Number(value, item);
                    if (set is not (0 or 1)) throw new AsmException($"{item}: a flag is 0 or 1");
                    call.Flags = ((call.Flags.Value & ~(1 << bit)) | (int)set << bit, call.Flags.Mask | 1 << bit);
                    continue;
                }
                var (register, size) = RegisterTarget(target, item);
                if (Block(value, item) is { } block)
                {
                    if (size != 4) throw new AsmException($"{item}: memory given is pointed at with all of a register ({target.Split('.')[0]}=…)");
                    call.Registers[register] = (Place(block.Bytes, item), uint.MaxValue);
                    continue;
                }
                var mask = Mask(size);
                call.Registers[register] = ((uint)Fits(Number(value, item), size, item) & mask, mask);
            }
            foreach (var (item, target, value) in memory)
            {
                var (address, size) = MemoryTarget(target, item);
                var bytes = Block(value, item)?.Bytes ?? Bytes(Fits(Number(value, item), size ?? Unsized(item), item), size!.Value);
                call.Memory.Add((address, bytes));
            }
        }

        public void Expected(List<string> items)
        {
            foreach (var item in items)
            {
                var (target, op, value) = Apart(item);
                var t = target.ToLowerInvariant();
                if (t == "cycles")
                {
                    var n = Number(value, item);
                    if (n < 0) throw new AsmException($"{item}: cycles are counted from 0");
                    call.Checks.Add(new CyclesCheck(item, n, op == "<", op == "="));
                    var most = op == "<" ? n - 1 : n;
                    call.MaxCycles = call.MaxCycles is { } before ? Math.Min(before, most) : most;
                    continue;
                }
                if (op != "=") throw new AsmException($"{item}: only cycles are compared with < and <=; the rest with =");
                if (t == "keeps")
                {
                    call.Keeps |= RegisterList(value) ?? throw new AsmException($"{item}: keeps= takes a list of registers (d2-d7/a2-a6)");
                    continue;
                }
                if (t.Length == 1 && Flags.Contains(t[0]))
                {
                    var set = Number(value, item);
                    if (set is not (0 or 1)) throw new AsmException($"{item}: a flag is 0 or 1");
                    call.Checks.Add(new FlagCheck(item, 4 - Flags.IndexOf(t[0]), set == 1));
                    continue;
                }
                if (t.StartsWith('('))
                {
                    var (address, size) = MemoryTarget(target, item);
                    if (Block(value, item) is { } block) call.Checks.Add(new MemoryCheck(item, address, block.Bytes, block.IsText));
                    else
                    {
                        var s = size ?? Unsized(item);
                        call.Checks.Add(new MemoryCheck(item, address, Bytes(Fits(Number(value, item), s, item), s), false, true));
                    }
                    continue;
                }
                var (register, rsize) = RegisterTarget(target, item);
                if (Block(value, item) is not null)
                    throw new AsmException($"{item}: a register holds a number; ({target.Split('.')[0]})={value} looks at the memory it points at");
                call.Checks.Add(new RegisterCheck(item, register, rsize, (uint)Fits(Number(value, item), rsize, item) & Mask(rsize)));
            }
        }

        // target, operator (= < <=), value
        private static (string Target, string Op, string Value) Apart(string item)
        {
            var depth = 0;
            for (var i = 0; i < item.Length; i++)
            {
                var c = item[i];
                if (c is '"' or '\'')
                {
                    for (i++; i < item.Length && item[i] != c; i++) { }
                    continue;
                }
                if (c == '(') depth++;
                else if (c == ')') depth--;
                else if (depth == 0 && c is '=' or '<')
                {
                    var op = c == '<' && i + 1 < item.Length && item[i + 1] == '=' ? "<=" : c.ToString();
                    var value = item[(i + op.Length)..];
                    if (i == 0 || value.Length == 0) break;
                    return (item[..i], op, value);
                }
            }
            throw new AsmException($"{item}: write what and its value, as d0=5");
        }

        private static (int Register, int Size) RegisterTarget(string target, string item)
        {
            var dot = target.IndexOf('.');
            var size = dot < 0 ? 4 : Size(target[(dot + 1)..], item);
            var register = Register(dot < 0 ? target : target[..dot]);
            if (register is null)
                throw new AsmException($"{item}: {target} is not a register (d0–d7, a0–a6), a flag (x n z v c) or memory ((address))");
            if (register == 15) throw new AsmException($"{item}: the stack is the test's own (the routine is called with SP pointing at where it returns to)");
            return (register.Value, size);
        }

        private (uint Address, int? Size) MemoryTarget(string target, string item)
        {
            var close = target.LastIndexOf(')');
            int? size = null;
            if (close < target.Length - 1)
            {
                if (target[close + 1] != '.') throw new AsmException($"{item}: memory is written (address), (address).b, .w or .l");
                size = Size(target[(close + 2)..], item);
            }
            _unset = null;
            var address = (uint)Number(target[1..close], item);
            if (_unset is { } r)
                throw new AsmException($"{item}: {RoutineCall.RegisterName(r)} is not given, so it points nowhere (give it memory: {RoutineCall.RegisterName(r)}=ds.b(16))");
            return (address, size);
        }

        private static int Size(string suffix, string item) => suffix.ToLowerInvariant() switch
        {
            "b" => 1,
            "w" => 2,
            "l" => 4,
            _ => throw new AsmException($"{item}: the size is .b, .w or .l"),
        };

        private static int Unsized(string item) =>
            throw new AsmException($"{item}: say how much: .b, .w or .l after the brackets (or give text or dc.b(…))");

        private static uint Mask(int size) => size == 4 ? uint.MaxValue : (1u << (size * 8)) - 1;

        private static long Fits(long value, int size, string item)
        {
            var bits = size * 8;
            if (value < -(1L << (bits - 1)) || value >= 1L << bits)
                throw new AsmException(FormattableString.Invariant($"{item}: {value} does not fit in {(size == 1 ? "a byte" : size == 2 ? "a word" : "a long")}"));
            return value;
        }

        private static byte[] Bytes(long value, int size)
        {
            var bytes = new byte[size];
            for (var i = 0; i < size; i++) bytes[i] = (byte)(value >> ((size - 1 - i) * 8));
            return bytes;
        }

        // "text" (a zero after it), dc.b(…), dc.w(…), dc.l(…), ds.b(n), ds.w(n), ds.l(n); else null (a number)
        private (byte[] Bytes, bool IsText)? Block(string value, string item)
        {
            if (value.StartsWith('"'))
            {
                var text = Expression.QuotedString(value) ?? throw new AsmException($"{item}: the text is not closed with \"");
                return ([.. text, 0], true);
            }
            if (value.Length < 6 || value[2] != '.' || value[4] != '(' || value[^1] != ')') return null;
            var kind = value[..2].ToLowerInvariant();
            if (kind is not ("dc" or "ds")) return null;
            var size = Size(value[3..4], item);
            var inside = value[5..^1];
            if (kind == "ds")
            {
                var count = Number(inside, item);
                if (count is <= 0 or > 1 << 20) throw new AsmException($"{item}: ds takes how many, 1 to 1048576");
                return (new byte[count * size], false);
            }
            var bytes = new List<byte>();
            foreach (var part in Expression.SplitOperands(inside))
            {
                if (size == 1 && part.StartsWith('"') && Expression.QuotedString(part) is { } text) bytes.AddRange(text);
                else bytes.AddRange(Bytes(Fits(Number(part, item), size, item), size));
            }
            return ([.. bytes], false);
        }

        // Placed in the scratch memory, with guard bytes before and after: its address
        private uint Place(byte[] bytes, string item)
        {
            var before = _free;
            var at = before + RoutineCall.GuardLength;
            var after = at + (uint)bytes.Length;
            var guard = new byte[RoutineCall.GuardLength];
            Array.Fill(guard, RoutineCall.GuardByte);
            call.Memory.Add((before, guard));
            call.Memory.Add((at, bytes));
            call.Memory.Add((after, guard));
            call.Guards.Add(new RoutineGuard(before, item, After: false));
            call.Guards.Add(new RoutineGuard(after, item, After: true));
            _free = (after + RoutineCall.GuardLength + 15) & ~15u;
            return at;
        }

        private long Number(string text, string item)
        {
            _unknown = null;
            Value? value;
            try
            {
                value = Expression.Parse(text, name => name.StartsWith('.') && _global is not null ? _global + name : name, new Value(0)).Eval(this);
            }
            catch (AsmException e)
            {
                throw new AsmException($"{item}: {e.Message}");
            }
            if (value is not { } v) throw new AsmException($"{item}: {_unknown ?? text} is not known in the program");
            return v.N;
        }

        public Value? Lookup(string name)
        {
            if (Register(name) is { } r and < 15)
            {
                if (call.Registers[r].Mask != uint.MaxValue) _unset ??= r;
                return new Value(call.AtCall(r));
            }
            if (program.Symbols.TryGetValue(name, out var n))
                return new Value(program.Labels.Contains(name) ? baseAddress + n : n);
            _unknown ??= name;
            return null;
        }

        public long? Absolute(Value v) => v.IsAbsolute ? v.N : null;
    }

    /// <summary>Bytes shown as hex (at most <paramref name="most"/>, … after), and as text if they are.</summary>
    public static string Show(ReadOnlySpan<byte> bytes, bool asText, int most = 24)
    {
        var shown = bytes[..Math.Min(bytes.Length, most)];
        var hex = new StringBuilder();
        foreach (var b in shown) hex.Append(hex.Length == 0 ? "" : " ").Append(b.ToString("X2"));
        if (bytes.Length > most) hex.Append(" …");
        if (!asText) return hex.ToString();
        var text = new StringBuilder("\"");
        foreach (var b in shown)
        {
            if (b == 0) break;
            text.Append(b is >= 32 and < 127 ? (char)b : '·');
        }
        return $"{text}\" ({hex})";
    }
}
