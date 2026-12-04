using System.Text.RegularExpressions;

namespace Nova68.Assembler;

internal enum OpKind
{
    DataReg,    // Dn
    AddrReg,    // An
    Ind,        // (An)
    PostInc,    // (An)+
    PreDec,     // -(An)
    Indexed,    // d16(An), d8(An,Xn), (bd,An,Xn), ([bd,An],Xn,od) … also with PC
    Abs,        // address, with Size 0 (choose), 2 (.w) or 4 (.l)
    Imm,        // #value
    RegList,    // d0-d3/a0 (movem), Mask: bit 0 = d0 … bit 15 = a7
    RegPair,    // d1:d2
    FpReg,      // fp0–fp7
    FpList,     // fp0-fp3/fp7, Mask: bit 0 = fp0
    FpCtrl,     // fpcr/fpsr/fpiar, Mask: 4 = fpcr, 2 = fpsr, 1 = fpiar
    Special,    // sr, ccr, usp, and control registers for movec
}

internal sealed class Operand
{
    public OpKind Kind;
    public int Reg;               // Dn/An/FPn number, base register for Indexed
    public string Text = "";
    public string Special = "";   // lower-case name for Special
    public int Mask;
    public int Reg2;              // the second register of a RegPair

    public Expr? Value;           // displacement, address or immediate
    public int Size;              // Abs: 0, 2 or 4
    public string? FloatText;     // Imm: the literal text, for FPU floats

    // Indexed
    public bool Pc;               // the base is the program counter
    public bool BaseSuppressed;   // no base register
    public bool HasIndex;
    public int IndexReg;          // 0–7 data, 8–15 address
    public bool IndexLong;
    public int Scale = 1;
    public bool MemIndirect;
    public bool PostIndexed;      // ([bd,An],Xn,od)
    public Expr? Outer;           // the outer displacement od
    public bool HasDisp => Value is not null;

    public bool IsReg => Kind is OpKind.DataReg or OpKind.AddrReg;
    public bool IsMemory => Kind is OpKind.Ind or OpKind.PostInc or OpKind.PreDec or OpKind.Indexed or OpKind.Abs;
}

internal static class OperandParser
{
    private static readonly Regex RegListRx = new(@"^(?:(?:d[0-7]|a[0-7]|sp)(?:-(?:d[0-7]|a[0-7]|sp))?)(?:/(?:(?:d[0-7]|a[0-7]|sp)(?:-(?:d[0-7]|a[0-7]|sp))?))*$", RegexOptions.IgnoreCase);
    private static readonly Regex FpListRx = new(@"^fp[0-7](?:-fp[0-7])?(?:/fp[0-7](?:-fp[0-7])?)*$", RegexOptions.IgnoreCase);
    private static readonly Regex IndexRx = new(@"^(d[0-7]|a[0-7]|sp)(?:\.(w|l))?(?:\*([1248]))?$", RegexOptions.IgnoreCase);

    public static readonly HashSet<string> ControlRegs = new(StringComparer.OrdinalIgnoreCase)
    {
        "sfc", "dfc", "cacr", "tc", "itt0", "itt1", "dtt0", "dtt1", "vbr", "caar", "msp", "isp", "mmusr", "urp", "srp",
    };

    /// <summary>D0–D7 = 0–7, A0–A7/SP = 8–15, otherwise −1.</summary>
    public static int Register(string s)
    {
        s = s.Trim();
        if (s.Equals("sp", StringComparison.OrdinalIgnoreCase)) return 15;
        if (s.Length == 2 && s[1] is >= '0' and <= '7')
        {
            if (s[0] is 'd' or 'D') return s[1] - '0';
            if (s[0] is 'a' or 'A') return 8 + s[1] - '0';
        }
        return -1;
    }

    public static int FpRegister(string s)
    {
        s = s.Trim();
        return s.Length == 3 && s.StartsWith("fp", StringComparison.OrdinalIgnoreCase) && s[2] is >= '0' and <= '7' ? s[2] - '0' : -1;
    }

    public static Operand Parse(string text, Func<string, Expr> expr, bool controlRegs)
    {
        var t = text.Trim();
        var op = new Operand { Text = t };
        if (t.Length == 0) throw new AsmException("Missing operand");
        var lower = t.ToLowerInvariant();

        if (t[0] == '#')
        {
            op.Kind = OpKind.Imm;
            op.FloatText = t[1..];
            try
            {
                op.Value = expr(t[1..]);
            }
            catch (AsmException) when (Expression.ParseFloat(t[1..]) is not null)
            {
                op.Value = null; // a floating-point literal, for the FPU
            }
            return op;
        }

        var r = Register(t);
        if (r >= 0)
        {
            op.Kind = r < 8 ? OpKind.DataReg : OpKind.AddrReg;
            op.Reg = r & 7;
            return op;
        }
        if (FpRegister(t) is var fp and >= 0)
        {
            op.Kind = OpKind.FpReg;
            op.Reg = fp;
            return op;
        }
        if (lower is "sr" or "ccr" or "usp" || controlRegs && ControlRegs.Contains(lower))
        {
            op.Kind = OpKind.Special;
            op.Special = lower;
            return op;
        }
        if (lower.Split('/') is var ctl && ctl.All(x => x is "fpcr" or "fpsr" or "fpiar"))
        {
            op.Kind = OpKind.FpCtrl;
            foreach (var c in ctl) op.Mask |= c switch { "fpcr" => 4, "fpsr" => 2, _ => 1 };
            return op;
        }
        if (RegListRx.IsMatch(t) && (t.Contains('/') || t.Contains('-')))
        {
            op.Kind = OpKind.RegList;
            op.Mask = ListMask(t, Register);
            return op;
        }
        if (FpListRx.IsMatch(t))
        {
            op.Kind = OpKind.FpList;
            op.Mask = ListMask(t, FpRegister);
            return op;
        }
        if (t.Split(':') is [var a, var b] && Register(a) is >= 0 and < 8 && Register(b) is >= 0 and < 8)
        {
            op.Kind = OpKind.RegPair;
            op.Reg = Register(a);
            op.Reg2 = Register(b);
            return op;
        }

        // -(An) and (An)+
        if (lower.StartsWith("-(") && lower.EndsWith(')') && Register(t[2..^1]) is >= 8 and var pr)
        {
            op.Kind = OpKind.PreDec;
            op.Reg = pr & 7;
            return op;
        }
        if (lower.StartsWith('(') && lower.EndsWith(")+") && Register(t[1..^2]) is >= 8 and var ir)
        {
            op.Kind = OpKind.PostInc;
            op.Reg = ir & 7;
            return op;
        }

        // A forced absolute size: label.w, (label).l
        var forced = 0;
        if (lower.Length > 2 && lower[^2] == '.' && lower[^1] is 'w' or 'l')
        {
            forced = lower[^1] == 'w' ? 2 : 4;
            t = t[..^2];
            lower = lower[..^2];
        }

        if (t.EndsWith(')') && MatchingOpen(t, t.Length - 1) is var open and >= 0)
        {
            var inner = t[(open + 1)..^1];
            var outerDisp = t[..open].Trim();
            if (ParseIndirect(op, inner, outerDisp, expr))
            {
                if (forced != 0) throw new AsmException($"Bad size on '{text.Trim()}'");
                return op;
            }
        }

        op.Kind = OpKind.Abs;
        op.Size = forced;
        op.Value = expr(t);
        return op;
    }

    private static int ListMask(string t, Func<string, int> reg)
    {
        var mask = 0;
        foreach (var part in t.Split('/'))
        {
            var range = part.Split('-');
            var from = reg(range[0]);
            var to = range.Length > 1 ? reg(range[1]) : from;
            if (to < from) (from, to) = (to, from);
            for (var i = from; i <= to; i++) mask |= 1 << i;
        }
        return mask;
    }

    private static int MatchingOpen(string s, int close)
    {
        var depth = 0;
        for (var i = close; i >= 0; i--)
        {
            if (s[i] is ')' or ']') depth++;
            else if (s[i] is '(' or '[')
            {
                if (--depth == 0) return s[i] == '(' ? i : -1;
            }
            else if (s[i] is '\'' or '"') return -1;
        }
        return -1;
    }

    /// <summary>
    /// The parts inside the parentheses: base register, index, displacement, and a
    /// [ ] group for memory indirect. Returns false when there is no register at all,
    /// so that (label) is an address.
    /// </summary>
    private static bool ParseIndirect(Operand op, string inner, string outerDisp, Func<string, Expr> expr)
    {
        var parts = Expression.SplitOperands(inner);
        // Without a register it is an expression such as label+(4*8), not an addressing mode
        if (!parts.Any(p => HasRegister(p.Trim()))) return false;
        var anyReg = false;
        string? disp = outerDisp.Length > 0 ? outerDisp : null;
        string? od = null;
        var haveBase = false;

        foreach (var raw in parts)
        {
            var p = raw.Trim();
            if (p.StartsWith('[') && p.EndsWith(']'))
            {
                op.MemIndirect = true;
                anyReg = true;
                foreach (var q in Expression.SplitOperands(p[1..^1]))
                {
                    if (!Element(op, q.Trim(), ref haveBase, ref disp, inMemory: true))
                        disp = disp is null ? q : throw new AsmException($"Two displacements in '{op.Text}'");
                }
                continue;
            }
            if (Element(op, p, ref haveBase, ref disp, inMemory: false))
            {
                anyReg = true;
                continue;
            }
            // An expression: the displacement, or after [ ] the outer displacement
            if (op.MemIndirect) od = od is null ? p : throw new AsmException($"Two outer displacements in '{op.Text}'");
            else disp = disp is null ? p : throw new AsmException($"Two displacements in '{op.Text}'");
        }

        if (!anyReg) return false;
        op.Kind = OpKind.Indexed;
        if (!haveBase) op.BaseSuppressed = true;
        if (disp is not null) op.Value = expr(disp);
        if (od is not null) op.Outer = expr(od);
        if (op is { MemIndirect: false, HasIndex: false, HasDisp: false, Pc: false, BaseSuppressed: false })
            op.Kind = OpKind.Ind;
        return true;
    }

    private static bool HasRegister(string p)
    {
        if (p.StartsWith('[') && p.EndsWith(']'))
            return Expression.SplitOperands(p[1..^1]).Any(q => HasRegister(q.Trim()));
        return p.Equals("pc", StringComparison.OrdinalIgnoreCase) || p.Equals("zpc", StringComparison.OrdinalIgnoreCase) || IndexRx.IsMatch(p);
    }

    private static bool Element(Operand op, string p, ref bool haveBase, ref string? disp, bool inMemory)
    {
        if (p.Equals("pc", StringComparison.OrdinalIgnoreCase) || p.Equals("zpc", StringComparison.OrdinalIgnoreCase))
        {
            if (haveBase) throw new AsmException($"Two base registers in '{op.Text}'");
            op.Pc = true;
            haveBase = true;
            if (p.Length == 3) op.BaseSuppressed = true;
            return true;
        }
        var m = IndexRx.Match(p);
        if (!m.Success) return false;
        var reg = Register(m.Groups[1].Value);
        var plain = !m.Groups[2].Success && !m.Groups[3].Success;
        if (!haveBase && reg >= 8 && plain)
        {
            op.Reg = reg & 7;
            haveBase = true;
            return true;
        }
        if (op.HasIndex) throw new AsmException($"Two index registers in '{op.Text}'");
        op.HasIndex = true;
        op.IndexReg = reg;
        op.IndexLong = m.Groups[2].Value.Equals("l", StringComparison.OrdinalIgnoreCase);
        op.Scale = m.Groups[3].Success ? m.Groups[3].Value[0] - '0' : 1;
        if (op.MemIndirect && !inMemory) op.PostIndexed = true;
        return true;
    }
}
