using System.Text.RegularExpressions;

namespace Nova68.Assembler;

public enum OutputFormat
{
    /// <summary>An Atari ST/TOS program (.prg, .n68) with a relocation table.</summary>
    Prg,
    /// <summary>The bytes as they are, from the address given by org (for example a ROM).</summary>
    Raw,
}

public sealed class AssemblerOptions
{
    public OutputFormat Format { get; set; } = OutputFormat.Prg;

    /// <summary>Folders searched for include and incbin, after the including file's own folder.</summary>
    public List<string> IncludePaths { get; } = [];

    /// <summary>Symbols defined before the source starts (-d on the command line).</summary>
    public Dictionary<string, long> Defines { get; } = [];

    /// <summary>Reads a file, or returns null if it does not exist. Defaults to the file system.</summary>
    public Func<string, byte[]?>? ReadFile { get; set; }
}

public sealed record Diagnostic(string File, int Line, string Message)
{
    /// <summary>A change to the line that mends it: the text in it to replace, and with what.</summary>
    public TextFix? Fix { get; init; }

    public override string ToString() => Line > 0 ? $"{File}:{Line}: {Message}" : $"{File}: {Message}";
}

public sealed record TextFix(string Text, string Replacement);

/// <summary>The address of a source line: an offset in the program (from the start of the text section), or an absolute address in raw output.</summary>
public readonly record struct LineAddress(long Address, string File, int Line);

public sealed class AssemblyResult
{
    public byte[] Output { get; init; } = [];
    public IReadOnlyList<Diagnostic> Errors { get; init; } = [];
    public bool Success => Errors.Count == 0;

    /// <summary>What is assembled as rmac does but is likely a mistake (moveq #128 is −128): the editor
    /// shows them; the program is made all the same.</summary>
    public IReadOnlyList<Diagnostic> Warnings { get; init; } = [];

    /// <summary>Every symbol with its final value (labels as program offsets or absolute addresses).</summary>
    public IReadOnlyDictionary<string, long> Symbols { get; init; } = new Dictionary<string, long>();

    /// <summary>The symbols that are addresses in the program (labels), not plain numbers.</summary>
    public IReadOnlySet<string> Labels { get; init; } = new HashSet<string>();

    public IReadOnlyList<LineAddress> Lines { get; init; } = [];
    public long TextSize { get; init; }
    public long DataSize { get; init; }
    public long BssSize { get; init; }
}

/// <summary>
/// The built-in 68k assembler: 68000–68040 and the 68881/68040 FPU, in Motorola
/// syntax compatible with rmac, vasm and Devpac. It gives the same bytes as rmac
/// for the same source (with rmac's default optimisations).
/// </summary>
public static class M68kAssembler
{
    public static AssemblyResult AssembleFile(string path, AssemblerOptions? options = null)
    {
        options ??= new AssemblerOptions();
        var state = new AsmState(options);
        return state.Run(Path.GetFullPath(path), null);
    }

    /// <summary>Assembles source text, for example from the editor. Includes are looked up next to <paramref name="path"/>.</summary>
    /// <param name="encoding">The characters as the file has them (default UTF-8).</param>
    public static AssemblyResult AssembleText(string source, string path, AssemblerOptions? options = null, System.Text.Encoding? encoding = null)
    {
        options ??= new AssemblerOptions();
        var state = new AsmState(options);
        return state.Run(Path.GetFullPath(path), (encoding ?? System.Text.Encoding.UTF8).GetBytes(source));
    }
}

internal sealed record SrcLine(string Text, string File, int Line, string? Macro = null);

internal sealed class Section(string name, int index, bool bss)
{
    public string Name { get; } = name;
    public int Index { get; } = index;
    public bool IsBss { get; } = bss;
    public List<byte> Bytes { get; } = [];
    public long BssSize;
    public long? Org;
    public long Loc => IsBss ? BssSize : Bytes.Count;
}

internal sealed class Fixup
{
    public int Sec;
    public int Offset;
    public int Size;              // 1, 2 or 4 bytes; 0 = a bit field in the word at Offset
    public Expr E = null!;
    public bool Rel;              // PC-relative: value − (address of Base)
    public long Base;
    public long Lo, Hi;
    public bool NoBranchZero;     // bra.s: 0 and −1 are not allowed
    public bool WordAddress;      // abs.w: also $FFFF8000–$FFFFFFFF
    public int Shift, Bits;       // bit field
    public bool Quick;            // addq/shift count: 1–8, 8 is stored as 0
    public SrcLine Where = null!;
    public Func<long, string>? Warn;  // a value past WarnLo–WarnHi: allowed (Lo–Hi), but a warning
    public long WarnLo, WarnHi;
}

internal sealed class Symbol
{
    public Value? V;
    public Expr? Lazy;
    public bool Resolving;
    public bool Redefinable;
    public SrcLine? Where;
}

internal sealed class MacroDef(string name, List<SrcLine> body)
{
    public string Name { get; } = name;
    public List<SrcLine> Body { get; } = body;
}

internal sealed partial class AsmState(AssemblerOptions options) : IExprContext
{
    private readonly List<Diagnostic> _errors = [];
    private readonly List<Diagnostic> _warnings = [];
    private readonly Dictionary<string, Symbol> _symbols = new(StringComparer.Ordinal);
    private readonly Dictionary<string, MacroDef> _macros = new(StringComparer.OrdinalIgnoreCase);
    private readonly Section[] _sections = [new("text", 0, false), new("data", 1, false), new("bss", 2, true)];
    private readonly List<Fixup> _fixups = [];
    private readonly List<(int Sec, long Offset, SrcLine Line)> _lineMap = [];
    private readonly Stack<IEnumerator<SrcLine>> _input = new();
    private readonly Stack<(bool Active, bool Taken, bool Else)> _conds = new();
    private Section _sec = null!;
    private SrcLine _line = new("", "", 0);
    private string _lastGlobal = "";
    private int _unique;
    private bool _ended;
    private long _rs;
    private long[]? _finalBase; // set when the sections have their final addresses
    private string? _missing;
    private Value? _star; // the value of * while a dc line is being emitted

    private bool Active => _conds.Count == 0 || _conds.Peek().Active;

    // ── Running ──────────────────────────────────────────────────────

    public AssemblyResult Run(string path, byte[]? source)
    {
        _sec = _sections[0];
        foreach (var (k, v) in options.Defines)
            _symbols[k] = new Symbol { V = new Value(v), Redefinable = true };

        try
        {
            var bytes = source ?? ReadFile(path) ?? throw new AsmException($"Cannot read {path}");
            _input.Push(Lines(path, bytes).GetEnumerator());
        }
        catch (AsmException e)
        {
            _errors.Add(new Diagnostic(path, 0, e.Message));
            return new AssemblyResult { Errors = _errors };
        }

        while (!_ended && NextLine() is { } line)
        {
            _line = line;
            try
            {
                Process(line);
            }
            catch (AsmException e)
            {
                Error(e.Message);
            }
        }

        if (_conds.Count > 0) Error("An if has no endc/endif");
        return Finish();
    }

    private SrcLine? NextLine()
    {
        while (_input.Count > 0)
        {
            if (_input.Peek().MoveNext()) return _input.Peek().Current;
            _input.Pop();
        }
        return null;
    }

    private static IEnumerable<SrcLine> Lines(string file, byte[] bytes)
    {
        // Byte for byte (Latin-1), so that UTF-8 text in strings passes through unchanged
        var text = Expression.Latin1.GetString(bytes);
        if (text.StartsWith("ï»¿")) text = text[3..]; // UTF-8 byte order mark
        var lines = text.Split('\n');
        for (var i = 0; i < lines.Length; i++)
            yield return new SrcLine(lines[i].TrimEnd('\r'), file, i + 1);
    }

    private byte[]? ReadFile(string path) =>
        options.ReadFile is { } read ? read(path) : File.Exists(path) ? File.ReadAllBytes(path) : null;

    private string FindFile(string name)
    {
        var dir = Path.GetDirectoryName(_line.File) ?? ".";
        var candidates = new List<string> { Path.Combine(dir, name) };
        candidates.AddRange(options.IncludePaths.Select(p => Path.Combine(p, name)));
        foreach (var c in candidates)
        {
            var full = Path.GetFullPath(c);
            if (options.ReadFile is null ? File.Exists(full) : options.ReadFile(full) is not null) return full;
        }
        throw new AsmException($"Cannot find '{name}'");
    }

    private void Error(string message)
    {
        var where = _line.Macro is null ? message : $"{message} (in macro {_line.Macro})";
        _errors.Add(new Diagnostic(_line.File, _line.Line, where));
    }

    private void Warning(string message, TextFix? fix = null)
    {
        var warning = new Diagnostic(_line.File, _line.Line, _line.Macro is null ? message : $"{message} (in macro {_line.Macro})") { Fix = fix };
        if (!_warnings.Contains(warning)) _warnings.Add(warning);    // (a line's operands may be read more than once)
    }

    // ── Lines ────────────────────────────────────────────────────────

    private static readonly Regex IndentedLabel = new(@"^([A-Za-z_.][\w.$?@]*):+", RegexOptions.Compiled);
    private static readonly HashSet<string> LabelDirectives = new(StringComparer.OrdinalIgnoreCase)
        { "equ", "set", "=", "macro", "rs.b", "rs.w", "rs.l", "rs", "equr", "reg" };

    /// <summary>Splits a line into label, mnemonic and operands, without side effects.</summary>
    internal static (string? Label, string? Op, string Args) Fields(string text)
    {
        var s = StripComment(text);
        if (s.Length == 0 || s.Trim().Length == 0) return (null, null, "");
        if (s[0] == '*') return (null, null, "");

        string? label = null;
        var p = 0;
        if (!char.IsWhiteSpace(s[0]))
        {
            while (p < s.Length && !char.IsWhiteSpace(s[p]) && s[p] != ':' && s[p] != '=') p++;
            label = s[..p];
            while (p < s.Length && s[p] == ':') p++;
        }
        var rest = s[p..].TrimStart();
        if (label is null && IndentedLabel.Match(rest) is { Success: true } m)
        {
            label = m.Groups[1].Value;
            rest = rest[m.Length..].TrimStart();
        }
        if (rest.Length == 0) return (label, null, "");

        // The mnemonic: up to white space, or '=' on its own
        int e;
        if (rest[0] == '=') e = 1;
        else
        {
            e = 0;
            while (e < rest.Length && !char.IsWhiteSpace(rest[e]) && rest[e] != '=') e++;
        }
        var op = rest[..e];
        var args = rest[e..].Trim();

        // "name equ value" written indented and without a colon
        if (label is null && args.Length > 0)
        {
            var next = args.Split((char[]?)null, 2, StringSplitOptions.RemoveEmptyEntries);
            var word = args[0] == '=' ? "=" : next[0];
            if (LabelDirectives.Contains(word) && Expression.IsIdentStart(op[0]))
            {
                label = op;
                op = word;
                args = args[word.Length..].Trim();
            }
        }
        return (label, op, args);
    }

    internal static string StripComment(string s)
    {
        for (var i = 0; i < s.Length; i++)
        {
            var c = s[i];
            if (c == ';') return s[..i].TrimEnd();
            if (c is '\'' or '"') i = Expression.ClosingQuote(s, i);
        }
        return s.TrimEnd();
    }

    private static (string Name, char Size) SplitSize(string op)
    {
        var dot = op.LastIndexOf('.');
        if (dot > 0 && dot == op.Length - 2 && char.ToLowerInvariant(op[^1]) is 'b' or 'w' or 'l' or 's' or 'd' or 'x' or 'p' or 'q')
            return (op[..dot].ToLowerInvariant(), char.ToLowerInvariant(op[^1]));
        return (op.ToLowerInvariant(), '\0');
    }

    private void Process(SrcLine line)
    {
        var (label, op, args) = Fields(line.Text);
        var (name, size) = op is null ? ("", '\0') : SplitSize(op);

        // Conditional assembly is followed even inside skipped blocks
        if (Conditional(name, args)) return;
        if (!Active) return;

        if (name == "macro")
        {
            var macroName = label ?? args.Trim();
            if (macroName.Length == 0) throw new AsmException("The macro has no name");
            CollectMacro(macroName);
            return;
        }
        if (name is "rept" or "repeat")
        {
            if (label is not null) DefineLabel(label);
            var count = RequireAbs(args, "rept");
            var body = CollectBlock("rept", "endr");
            var all = new List<SrcLine>();
            for (var i = 0; i < count; i++) all.AddRange(body);
            _input.Push(all.GetEnumerator());
            return;
        }

        switch (name)
        {
            case "equ" or "=" or "set" or "==":
                if (label is null) throw new AsmException($"{op} needs a name");
                DefineValue(label, args, redefinable: name is "set" or "=");
                return;
            case "rs" when size != '\0':
            case "rs.b" or "rs.w" or "rs.l":
            {
                var sz = name == "rs" ? size : name[^1];
                if (label is not null) DefineValue(label, new Value(_rs));
                _rs += RequireAbs(args, "rs") * SizeOf(sz);
                return;
            }
            case "rsreset":
                _rs = 0;
                return;
            case "rsset":
                _rs = RequireAbs(args, "rsset");
                return;
        }

        if (label is not null) DefineLabel(label);
        if (op is null) return;

        if (_macros.TryGetValue(op.Contains('.') ? op[..op.LastIndexOf('.')] : op, out var macro))
        {
            Expand(macro, args, op.Contains('.') ? op[(op.LastIndexOf('.') + 1)..] : "");
            return;
        }

        if (Directive(name, size, args)) return;

        if (_sec.IsBss) throw new AsmException("Code cannot be placed in the bss section");
        _lineMap.Add((_sec.Index, _sec.Loc, line));
        Instruction(name, size, args);
    }

    private bool Conditional(string name, string args)
    {
        switch (name)
        {
            case "if" or "ifne" or "ifeq" or "ifgt" or "ifge" or "iflt" or "ifle" or "ifd" or "ifnd" or "ifdef" or "ifndef":
            {
                if (!Active)
                {
                    _conds.Push((false, true, false));
                    return true;
                }
                bool c;
                if (name is "ifd" or "ifdef" or "ifnd" or "ifndef")
                {
                    var n = Qualify(args.Trim());
                    var defined = _symbols.TryGetValue(n, out var s) && (s.V is not null || s.Lazy is not null) || _macros.ContainsKey(n);
                    c = name is "ifd" or "ifdef" ? defined : !defined;
                }
                else
                {
                    var v = RequireAbs(args, name);
                    c = name switch
                    {
                        "ifeq" => v == 0,
                        "ifgt" => v > 0,
                        "ifge" => v >= 0,
                        "iflt" => v < 0,
                        "ifle" => v <= 0,
                        _ => v != 0,
                    };
                }
                _conds.Push((c, c, false));
                return true;
            }
            case "else" or "elseif":
            {
                if (_conds.Count == 0) throw new AsmException("else without if");
                var (_, taken, _) = _conds.Pop();
                var parent = _conds.Count == 0 || _conds.Peek().Active;
                var now = parent && !taken;
                if (name == "elseif" && now) now = RequireAbs(args, "elseif") != 0;
                _conds.Push((now, taken || now, name == "else"));
                return true;
            }
            case "endc" or "endif":
                if (_conds.Count == 0) throw new AsmException($"{name} without if");
                _conds.Pop();
                return true;
        }
        return false;
    }

    private List<SrcLine> CollectBlock(string open, string close)
    {
        var body = new List<SrcLine>();
        var depth = 1;
        var start = _line;
        while (NextLine() is { } l)
        {
            var (_, op, _) = Fields(l.Text);
            var n = op is null ? "" : SplitSize(op).Name;
            if (n == open || open == "rept" && n == "repeat") depth++;
            else if (n == close || close == "endr" && n == "endrepeat")
            {
                if (--depth == 0) return body;
            }
            body.Add(l);
        }
        _line = start;
        throw new AsmException($"{open} without {close}");
    }

    private void CollectMacro(string name)
    {
        var body = new List<SrcLine>();
        var start = _line;
        while (NextLine() is { } l)
        {
            var (_, op, _) = Fields(l.Text);
            if (op is not null && SplitSize(op).Name is "endm" or "endmacro")
            {
                _macros[name] = new MacroDef(name, body);
                return;
            }
            body.Add(l);
        }
        _line = start;
        throw new AsmException($"The macro {name} has no endm");
    }

    private void Expand(MacroDef macro, string args, string size)
    {
        if (_input.Count > 200) throw new AsmException($"Macros nested too deep ({macro.Name})");
        var list = SplitMacroArgs(args);
        var unique = $"_{++_unique:D5}";
        var call = _line;
        var lines = new List<SrcLine>(macro.Body.Count);
        foreach (var l in macro.Body)
            lines.Add(new SrcLine(Substitute(l.Text, list, size, unique), call.File, call.Line, macro.Name));
        _input.Push(lines.GetEnumerator());
    }

    private static List<string> SplitMacroArgs(string args)
    {
        var list = new List<string>();
        if (args.Trim().Length == 0) return list;
        foreach (var a in Expression.SplitOperands(args))
            list.Add(a.StartsWith('<') && a.EndsWith('>') ? a[1..^1] : a);
        return list;
    }

    private static string Substitute(string text, List<string> args, string size, string unique)
    {
        if (!text.Contains('\\')) return text;
        var sb = new System.Text.StringBuilder(text.Length + 16);
        for (var i = 0; i < text.Length; i++)
        {
            if (text[i] != '\\' || i + 1 >= text.Length) { sb.Append(text[i]); continue; }
            var c = text[i + 1];
            if (c is >= '1' and <= '9')
            {
                var n = c - '1';
                if (n < args.Count) sb.Append(args[n]);
                i++;
            }
            else if (c == '0') { sb.Append(size); i++; }
            else if (c == '@') { sb.Append(unique); i++; }
            else if (c == '#') { sb.Append(args.Count); i++; }
            else if (c == '\\') { sb.Append('\\'); i++; }      // (as rmac: "\\n" in a macro is "\n" in its text)
            else sb.Append('\\');
        }
        return sb.ToString();
    }

    // ── Symbols ──────────────────────────────────────────────────────

    internal string Qualify(string name) =>
        name.Length > 1 && name[0] == '.' ? _lastGlobal + name : name;

    private void DefineLabel(string label)
    {
        if (label.EndsWith(':')) label = label.TrimEnd(':');
        if (label.Length == 0) return;
        if (!Expression.IsIdentStart(label[0]) || label.Any(c => !Expression.IsIdentChar(c)))
            throw new AsmException($"Bad label '{label}'");
        if (label[0] != '.') _lastGlobal = label;
        DefineValue(Qualify(label), new Value(_sec.Loc, _sec.Index));
    }

    private void DefineValue(string name, string expr, bool redefinable)
    {
        var full = Qualify(name);
        var e = ParseExpr(expr);
        var v = e.Eval(this);
        if (_symbols.TryGetValue(full, out var s))
        {
            if (!(s.Redefinable && redefinable)) throw new AsmException($"'{full}' is already defined");
            s.V = v;
            s.Lazy = v is null ? e : null;
            return;
        }
        if (redefinable && v is null) throw new AsmException($"Undefined symbol in '{expr}'");
        _symbols[full] = new Symbol { V = v, Lazy = v is null ? e : null, Redefinable = redefinable, Where = _line };
    }

    private void DefineValue(string name, Value v)
    {
        if (_symbols.TryGetValue(name, out var s) && !s.Redefinable)
            throw new AsmException($"'{name}' is already defined");
        _symbols[name] = new Symbol { V = v, Where = _line };
    }

    public Value? Lookup(string name)
    {
        if (!_symbols.TryGetValue(name, out var s))
        {
            _missing ??= name;
            return null;
        }
        if (s.V is { } v) return v;
        if (s.Lazy is null || s.Resolving) return null;
        s.Resolving = true;
        try
        {
            var r = s.Lazy.Eval(this);
            if (r is not null)
            {
                s.V = r;
                s.Lazy = null;
            }
            return r;
        }
        finally
        {
            s.Resolving = false;
        }
    }

    public long? Absolute(Value v)
    {
        if (v.IsAbsolute) return v.N;
        if (_finalBase is not null && options.Format == OutputFormat.Raw) return _finalBase[v.Section] + v.N;
        return _sections[v.Section].Org is { } org ? org + v.N : null;
    }

    internal Expr ParseExpr(string text)
    {
        var e = Expression.Parse(text, Qualify, _star ?? new Value(_sec.Loc, _sec.Index), out var rmac);
        if (rmac is var (reads, write))
            Warning($"rmac reads {text.Trim()} from left to right, as {reads}: write {write} for the same value in both", new TextFix(text.Trim(), write));
        return e;
    }

    internal Value? TryEval(Expr e)
    {
        _missing = null;
        return e.Eval(this);
    }

    /// <summary>The value as a plain number if it is known at this point in the source.</summary>
    internal long? KnownAbs(Expr? e)
    {
        if (e is null) return null;
        try
        {
            return TryEval(e) is { } v ? Absolute(v) : null;
        }
        catch (AsmException)
        {
            return null;
        }
    }

    private long RequireAbs(string text, string what)
    {
        var e = ParseExpr(text);
        var v = TryEval(e) ?? throw new AsmException($"Undefined symbol '{_missing}' in {what} (it must be defined earlier)");
        return Absolute(v) ?? throw new AsmException($"{what} needs a number, not an address");
    }

    private static long SizeOf(char size) => size switch
    {
        'b' => 1,
        'w' or '\0' => 2,
        'l' or 's' => 4,
        'd' => 8,
        'x' or 'p' => 12,
        _ => throw new AsmException($"Bad size .{size}"),
    };

    // ── Directives ───────────────────────────────────────────────────

    private bool Directive(string name, char size, string args)
    {
        switch (name)
        {
            case "dc":
                _lineMap.Add((_sec.Index, _sec.Loc, _line));
                DefineConstants(size == '\0' ? 'w' : size, args);
                return true;
            case "ds":
            {
                var count = RequireAbs(args, "ds");
                if (count < 0) throw new AsmException("ds with a negative count");
                if (size != 'b') Align(2);
                Space(count * SizeOf(size));
                return true;
            }
            case "dcb":
            {
                var parts = Expression.SplitOperands(args);
                var count = RequireAbs(parts[0], "dcb");
                if (size != 'b') Align(2);
                var value = parts.Count > 1 ? parts[1] : "0";
                for (var i = 0; i < count; i++) DefineConstants(size == '\0' ? 'w' : size, value);
                return true;
            }
            case "even":
                Align(2);
                return true;
            case "odd":
                if ((_sec.Loc & 1) == 0) Space(1);
                return true;
            case "cnop":
            {
                var parts = Expression.SplitOperands(args);
                if (parts.Count != 2) throw new AsmException("cnop needs offset,alignment");
                var off = RequireAbs(parts[0], "cnop");
                var align = RequireAbs(parts[1], "cnop");
                if (align <= 0) throw new AsmException("Bad alignment");
                var target = (_sec.Loc + align - 1) / align * align + off;
                if (target < _sec.Loc) target += align;
                Space(target - _sec.Loc);
                return true;
            }
            case "align":
            {
                // vasm: align n = 2^n bytes
                var n = RequireAbs(args, "align");
                Align(1L << (int)n);
                return true;
            }
            case "long":
                Align(4);
                return true;
            case "text" or "code":
                _sec = _sections[0];
                return true;
            case "data":
                _sec = _sections[1];
                return true;
            case "bss":
                _sec = _sections[2];
                return true;
            case "section":
            {
                var parts = Expression.SplitOperands(args);
                var kind = (parts.Count > 1 ? parts[1] : parts[0]).Trim().Trim('"', '\'').TrimStart('.').ToLowerInvariant();
                _sec = kind switch
                {
                    "text" or "code" => _sections[0],
                    "data" => _sections[1],
                    "bss" => _sections[2],
                    _ => throw new AsmException($"Unknown section '{kind}' (use text, data or bss)"),
                };
                return true;
            }
            case "org":
                Org(RequireAbs(args, "org"));
                return true;
            case "include":
            {
                var file = FindFile(Unquote(args));
                if (_input.Count > 200) throw new AsmException("Includes nested too deep");
                var bytes = ReadFile(file) ?? throw new AsmException($"Cannot read '{file}'");
                _input.Push(Lines(file, bytes).GetEnumerator());
                return true;
            }
            case "incbin":
            {
                var parts = Expression.SplitOperands(args);
                var file = FindFile(Unquote(parts[0]));
                var bytes = ReadFile(file) ?? throw new AsmException($"Cannot read '{file}'");
                var offset = parts.Count > 1 ? RequireAbs(parts[1], "incbin") : 0;
                var length = parts.Count > 2 ? RequireAbs(parts[2], "incbin") : bytes.Length - offset;
                if (offset < 0 || length < 0 || offset + length > bytes.Length) throw new AsmException("incbin range outside the file");
                if (_sec.IsBss) throw new AsmException("incbin cannot be used in the bss section");
                _lineMap.Add((_sec.Index, _sec.Loc, _line));
                _sec.Bytes.AddRange(bytes.AsSpan((int)offset, (int)length).ToArray());
                return true;
            }
            case "incdir":
                foreach (var d in Expression.SplitOperands(args))
                    options.IncludePaths.Add(Path.Combine(Path.GetDirectoryName(_line.File) ?? ".", Unquote(d)));
                return true;
            case "end":
                _ended = true;
                return true;
            case "fail":
                throw new AsmException(args.Length > 0 ? Unquote(args) : "fail");
            case "endm" or "endmacro":
                throw new AsmException("endm without macro");
            case "endr":
                throw new AsmException("endr without rept");
            case "opt" or "output" or "list" or "nolist" or "page" or "nopage" or "title" or "ttl" or "subttl" or "spc"
                or "xdef" or "xref" or "globl" or "global" or "public" or "extern" or "machine" or "mc68000" or "mc68020"
                or "mc68030" or "mc68040" or "mc68881" or "fpu" or "plen" or "llen" or "comment" or "near" or "far" or "printt" or "printv" or "echo":
                return true;
        }
        return false;
    }

    private static string Unquote(string s)
    {
        s = s.Trim();
        return s.Length >= 2 && s[0] is '"' or '\'' or '<' && s[^1] == (s[0] == '<' ? '>' : s[0]) ? s[1..^1] : s;
    }

    private void Org(long address)
    {
        if (options.Format != OutputFormat.Raw)
            throw new AsmException("org is only for raw output (a program is relocated when it is loaded)");
        if (_sec.Org is null)
        {
            if (_sec.Loc != 0) throw new AsmException("org must come before the section's first byte");
            _sec.Org = address;
            return;
        }
        var target = address - _sec.Org.Value;
        if (target < _sec.Loc) throw new AsmException("org cannot go backwards");
        Space(target - _sec.Loc);
    }

    private void Align(long n)
    {
        var pad = (n - _sec.Loc % n) % n;
        Space(pad);
    }

    private void Space(long n)
    {
        if (n <= 0) return;
        if (_sec.IsBss) _sec.BssSize += n;
        else _sec.Bytes.AddRange(new byte[n]);
    }

    private void DefineConstants(char size, string args)
    {
        if (_sec.IsBss) throw new AsmException("dc cannot be used in the bss section (use ds)");
        if (size is 'w' or 'l' or 's' or 'd' or 'x') Align(2);
        _star = new Value(_sec.Loc, _sec.Index);
        try
        {
            DefineItems(size, args);
        }
        finally
        {
            _star = null;
        }
    }

    private void DefineItems(char size, string args)
    {
        foreach (var item in Expression.SplitOperands(args))
        {
            if (item.Length == 0) throw new AsmException("Empty value in dc");
            if (size == 'b' && Expression.QuotedString(item, out var unknown) is { } str)
            {
                if (unknown is { } u) Warning($"\\{u} means nothing in a string: both characters are kept (\\\\ is a backslash)");
                _sec.Bytes.AddRange(str);
                continue;
            }
            if (size is 's' or 'd' or 'x')
            {
                Bytes(FloatBytes(item, size));
                continue;
            }
            var bytes = size switch { 'b' => 1, 'w' => 2, 'l' => 4, _ => throw new AsmException($"Bad size dc.{size}") };
            if (size != 'b' && Expression.QuotedString(item) is { } s2 && s2.Length > bytes)
            {
                // A longer string in dc.w/dc.l: the characters, padded to the size
                var padded = new byte[(s2.Length + bytes - 1) / bytes * bytes];
                s2.CopyTo(padded, 0);
                Bytes(padded);
                continue;
            }
            Data(ParseExpr(item), bytes, bytes switch { 1 => -128L, 2 => -32768L, _ => int.MinValue }, bytes switch { 1 => 255L, 2 => 65535L, _ => uint.MaxValue });
        }
    }

    // ── Emitting ─────────────────────────────────────────────────────

    internal long Loc => _sec.Loc;

    internal void Word(int w)
    {
        _sec.Bytes.Add((byte)(w >> 8));
        _sec.Bytes.Add((byte)w);
    }

    internal void Long(long v)
    {
        Word((int)(v >> 16));
        Word((int)v);
    }

    internal void Bytes(byte[] b) => _sec.Bytes.AddRange(b);

    /// <summary>A value of 1, 2 or 4 bytes, filled in when the program is linked.</summary>
    internal void Data(Expr e, int size, long lo, long hi, bool wordAddress = false, (long Lo, long Hi, Func<long, string> Say)? warn = null)
    {
        _fixups.Add(new Fixup
        {
            Sec = _sec.Index, Offset = (int)Loc, Size = size, E = e, Lo = lo, Hi = hi, WordAddress = wordAddress, Where = _line,
            Warn = warn?.Say, WarnLo = warn?.Lo ?? 0, WarnHi = warn?.Hi ?? 0,
        });
        _sec.Bytes.AddRange(new byte[size]);
    }

    /// <summary>A PC-relative value: target − (section offset <paramref name="pcBase"/>).</summary>
    internal void Rel(Expr e, int size, long pcBase, bool noBranchZero = false)
    {
        var (lo, hi) = size switch { 1 => (-128L, 127L), 2 => (-32768L, 32767L), _ => ((long)int.MinValue, (long)int.MaxValue) };
        _fixups.Add(new Fixup
        {
            Sec = _sec.Index, Offset = (int)Loc, Size = size, E = e, Rel = true, Base = pcBase, Lo = lo, Hi = hi,
            NoBranchZero = noBranchZero, Where = _line,
        });
        _sec.Bytes.AddRange(new byte[size]);
    }

    /// <summary>A bit field in an already emitted word at section offset <paramref name="wordOffset"/>.</summary>
    internal void Field(Expr e, long wordOffset, int shift, int bits, bool quick, long lo, long hi)
    {
        _fixups.Add(new Fixup
        {
            Sec = _sec.Index, Offset = (int)wordOffset, Size = 0, E = e, Shift = shift, Bits = bits, Quick = quick, Lo = lo, Hi = hi, Where = _line,
        });
    }

    /// <summary>Whether a label value lies in the current section, so a branch distance is known.</summary>
    internal bool SameSection(Value v) => v.Section == _sec.Index;

    // ── Linking ──────────────────────────────────────────────────────

    private AssemblyResult Finish()
    {
        foreach (var s in _sections)
        {
            if (s.IsBss) s.BssSize = (s.BssSize + 1) & ~1L;
            else if ((s.Bytes.Count & 1) != 0) s.Bytes.Add(0);
        }

        var bases = new long[3];
        if (options.Format == OutputFormat.Raw)
        {
            long next = 0;
            foreach (var s in _sections)
            {
                bases[s.Index] = s.Org ?? next;
                next = bases[s.Index] + s.Loc;
            }
        }
        else
        {
            bases[1] = _sections[0].Loc;
            bases[2] = bases[1] + _sections[1].Loc;
        }
        _finalBase = bases;

        var relocs = new List<long>();
        foreach (var f in _fixups)
        {
            _line = f.Where;
            try
            {
                Resolve(f, bases, relocs);
            }
            catch (AsmException e)
            {
                Error(e.Message);
            }
        }

        var symbols = new Dictionary<string, long>(StringComparer.Ordinal);
        var labels = new HashSet<string>(StringComparer.Ordinal);
        foreach (var (name, s) in _symbols)
        {
            if ((s.V ?? Lookup(name)) is not { } v) continue;
            symbols[name] = v.IsAbsolute ? v.N : bases[v.Section] + v.N;
            if (!v.IsAbsolute) labels.Add(name);
        }

        var lines = _lineMap.Select(l => new LineAddress(bases[l.Sec] + l.Offset, l.Line.File, l.Line.Line)).ToList();
        var result = new AssemblyResult
        {
            Errors = _errors,
            Warnings = _warnings,
            Symbols = symbols,
            Labels = labels,
            Lines = lines,
            TextSize = _sections[0].Loc,
            DataSize = _sections[1].Loc,
            BssSize = _sections[2].Loc,
        };
        if (_errors.Count > 0) return result;
        return new AssemblyResult
        {
            Output = options.Format == OutputFormat.Prg ? Prg(relocs) : RawImage(),
            Errors = _errors, Warnings = _warnings, Symbols = symbols, Labels = labels, Lines = lines,
            TextSize = result.TextSize, DataSize = result.DataSize, BssSize = result.BssSize,
        };
    }

    private void Resolve(Fixup f, long[] bases, List<long> relocs)
    {
        _missing = null;
        var v = f.E.Eval(this) ?? throw new AsmException($"Undefined symbol '{_missing}'");
        long n;
        if (f.Rel)
        {
            if (v.IsAbsolute) n = v.N; // a plain number is the displacement itself, as in 8(pc)
            else n = bases[v.Section] + v.N - (bases[f.Sec] + f.Base);
            if (f.NoBranchZero && n is 0 or -1)
                throw new AsmException(n == 0 ? "A short branch cannot go to the next instruction" : "A short branch cannot have the distance −1");
            if (n < f.Lo || n > f.Hi)
                throw new AsmException($"Branch or PC-relative distance {n} out of range");
        }
        else
        {
            if (v.IsAbsolute) n = v.N;
            else if (options.Format == OutputFormat.Raw || _sections[v.Section].Org is not null) n = bases[v.Section] + v.N;
            else if (f.Size == 4)
            {
                n = bases[v.Section] + v.N;
                relocs.Add(bases[f.Sec] + f.Offset);
            }
            else throw new AsmException("An address needs 32 bits here (the program is relocated when it is loaded)");

            if (f.WordAddress && n is >= 0xFFFF8000 and <= 0xFFFFFFFF) n = (int)(n & 0xFFFFFFFF);
            if (n < f.Lo || n > f.Hi)
                throw new AsmException($"Value {n} (${n & 0xFFFFFFFF:X}) out of range {f.Lo}–{f.Hi}");
            if (f.Warn is { } warn && (n < f.WarnLo || n > f.WarnHi))
                _warnings.Add(new Diagnostic(f.Where.File, f.Where.Line, warn(n)));
        }

        var bytes = _sections[f.Sec].Bytes;
        if (f.Size == 0)
        {
            var field = f.Quick && n == 8 ? 0 : n & ((1L << f.Bits) - 1);
            var w = bytes[f.Offset] << 8 | bytes[f.Offset + 1];
            w |= (int)(field << f.Shift);
            bytes[f.Offset] = (byte)(w >> 8);
            bytes[f.Offset + 1] = (byte)w;
            return;
        }
        for (var i = 0; i < f.Size; i++)
            bytes[f.Offset + i] = (byte)(n >> (8 * (f.Size - 1 - i)));
    }

    private byte[] Prg(List<long> relocs)
    {
        var text = _sections[0].Bytes;
        var data = _sections[1].Bytes;
        var o = new List<byte>(28 + text.Count + data.Count + relocs.Count + 8);
        void W(int v) { o.Add((byte)(v >> 8)); o.Add((byte)v); }
        void L(long v) { W((int)(v >> 16)); W((int)v); }
        W(0x601A);
        L(text.Count);
        L(data.Count);
        L(_sections[2].BssSize);
        L(0); // symbols
        L(0); // reserved
        L(0); // flags
        W(0); // relocation present
        o.AddRange(text);
        o.AddRange(data);

        relocs.Sort();
        if (relocs.Count == 0) L(0);
        else
        {
            L(relocs[0]);
            for (var i = 1; i < relocs.Count; i++)
            {
                var d = relocs[i] - relocs[i - 1];
                while (d > 254)
                {
                    o.Add(1);
                    d -= 254;
                }
                o.Add((byte)d);
            }
            o.Add(0);
        }
        return o.ToArray();
    }

    private byte[] RawImage()
    {
        var o = new List<byte>(_sections[0].Bytes);
        o.AddRange(_sections[1].Bytes);
        return o.ToArray();
    }
}
