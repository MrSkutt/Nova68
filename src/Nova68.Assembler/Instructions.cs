namespace Nova68.Assembler;

/// <summary>An encoded effective address: mode and register for the operation word, and its extension words.</summary>
internal sealed class Ea
{
    public int Mode, Reg;
    public Action? Ext;
    public int Bits => Mode << 3 | Reg;
    public void Emit() => Ext?.Invoke();
}

internal sealed partial class AsmState
{
    private static readonly Dictionary<string, int> Conditions = new()
    {
        ["t"] = 0, ["f"] = 1, ["hi"] = 2, ["ls"] = 3, ["cc"] = 4, ["hs"] = 4, ["cs"] = 5, ["lo"] = 5,
        ["ne"] = 6, ["eq"] = 7, ["vc"] = 8, ["vs"] = 9, ["pl"] = 10, ["mi"] = 11, ["ge"] = 12, ["lt"] = 13,
        ["gt"] = 14, ["le"] = 15,
    };

    private static readonly Dictionary<string, int> ControlCodes = new()
    {
        ["sfc"] = 0x000, ["dfc"] = 0x001, ["cacr"] = 0x002, ["tc"] = 0x003, ["itt0"] = 0x004, ["itt1"] = 0x005,
        ["dtt0"] = 0x006, ["dtt1"] = 0x007, ["usp"] = 0x800, ["vbr"] = 0x801, ["caar"] = 0x802, ["msp"] = 0x803,
        ["isp"] = 0x804, ["mmusr"] = 0x805, ["urp"] = 0x806, ["srp"] = 0x807,
    };

    private static AsmException Bad(string name) => new($"Bad operands for {name}");

    private static int Bytes(char sz, int def = 2) => sz switch
    {
        'b' or 's' => 1,
        'w' => 2,
        'l' => 4,
        '\0' => def,
        _ => throw new AsmException($"Bad size .{sz}"),
    };

    private static int SizeBits(int bytes) => bytes switch { 1 => 0, 2 => 1, _ => 2 };

    private void Instruction(string name, char sz, string args)
    {
        var ops = args.Trim().Length == 0
            ? []
            : Expression.SplitOperands(args).Select(t => OperandParser.Parse(t, ParseExpr, name == "movec")).ToList();

        if (name.Length > 1 && name[0] == 'f' && Fpu(name, sz, ops)) return;

        void Count(int n)
        {
            if (ops.Count != n) throw new AsmException($"{name} takes {n} operand{(n == 1 ? "" : "s")}");
        }

        switch (name)
        {
            case "nop": Count(0); Word(0x4E71); return;
            case "rts": Count(0); Word(0x4E75); return;
            case "rte": Count(0); Word(0x4E73); return;
            case "rtr": Count(0); Word(0x4E77); return;
            case "reset": Count(0); Word(0x4E70); return;
            case "trapv": Count(0); Word(0x4E76); return;
            case "illegal": Count(0); Word(0x4AFC); return;
            case "stop":
                Count(1);
                if (ops[0].Kind != OpKind.Imm) throw Bad(name);
                Word(0x4E72);
                Data(ImmValue(ops[0]), 2, -32768, 65535);
                return;
            case "rtd":
                Count(1);
                if (ops[0].Kind != OpKind.Imm) throw Bad(name);
                Word(0x4E74);
                Data(ImmValue(ops[0]), 2, -32768, 32767);
                return;
            case "trap":
            {
                Count(1);
                if (ops[0].Kind != OpKind.Imm) throw Bad(name);
                var at = Loc;
                Word(0x4E40);
                Field(ImmValue(ops[0]), at, 0, 4, false, 0, 15);
                return;
            }
            case "bkpt":
            {
                Count(1);
                var at = Loc;
                Word(0x4848);
                Field(ImmValue(ops[0]), at, 0, 3, false, 0, 7);
                return;
            }
            case "link":
                Count(2);
                if (ops[0].Kind != OpKind.AddrReg || ops[1].Kind != OpKind.Imm) throw Bad(name);
                if (sz == 'l')
                {
                    Word(0x4808 | ops[0].Reg);
                    Data(ImmValue(ops[1]), 4, int.MinValue, int.MaxValue);
                }
                else
                {
                    Word(0x4E50 | ops[0].Reg);
                    Data(ImmValue(ops[1]), 2, -32768, 32767);
                }
                return;
            case "unlk":
                Count(1);
                if (ops[0].Kind != OpKind.AddrReg) throw Bad(name);
                Word(0x4E58 | ops[0].Reg);
                return;
            case "swap":
                Count(1);
                if (ops[0].Kind != OpKind.DataReg) throw Bad(name);
                Word(0x4840 | ops[0].Reg);
                return;
            case "ext":
                Count(1);
                if (ops[0].Kind != OpKind.DataReg) throw Bad(name);
                Word((Bytes(sz) == 4 ? 0x48C0 : 0x4880) | ops[0].Reg);
                return;
            case "extb":
                Count(1);
                if (ops[0].Kind != OpKind.DataReg) throw Bad(name);
                Word(0x49C0 | ops[0].Reg);
                return;
            case "exg":
            {
                Count(2);
                var (a, b) = (ops[0], ops[1]);
                if (!a.IsReg || !b.IsReg) throw Bad(name);
                if (a.Kind == b.Kind)
                    Word((a.Kind == OpKind.DataReg ? 0xC140 : 0xC148) | a.Reg << 9 | b.Reg);
                else
                {
                    var (d, ad) = a.Kind == OpKind.DataReg ? (a, b) : (b, a);
                    Word(0xC188 | d.Reg << 9 | ad.Reg);
                }
                return;
            }
            case "lea":
            {
                Count(2);
                if (ops[1].Kind != OpKind.AddrReg || !IsControl(ops[0])) throw Bad(name);
                var ea = EncodeEa(ops[0], 4);
                Word(0x41C0 | ops[1].Reg << 9 | ea.Bits);
                ea.Emit();
                return;
            }
            case "pea" or "jmp" or "jsr":
            {
                Count(1);
                if (!IsControl(ops[0])) throw Bad(name);
                var ea = EncodeEa(ops[0], 4);
                Word(name switch { "pea" => 0x4840, "jmp" => 0x4EC0, _ => 0x4E80 } | ea.Bits);
                ea.Emit();
                return;
            }
            case "clr" or "neg" or "negx" or "not" or "tst":
            {
                Count(1);
                var bytes = Bytes(sz);
                var o = ops[0];
                if (name != "tst" && (!IsAlterable(o) || o.Kind == OpKind.AddrReg)) throw Bad(name);
                if (o.Kind == OpKind.AddrReg && bytes == 1) throw Bad(name);
                var ea = EncodeEa(o, bytes);
                var op = name switch { "clr" => 0x4200, "neg" => 0x4400, "negx" => 0x4000, "not" => 0x4600, _ => 0x4A00 };
                Word(op | SizeBits(bytes) << 6 | ea.Bits);
                ea.Emit();
                return;
            }
            case "nbcd" or "tas":
            {
                Count(1);
                if (!IsAlterable(ops[0]) || ops[0].Kind == OpKind.AddrReg) throw Bad(name);
                var ea = EncodeEa(ops[0], 1);
                Word((name == "nbcd" ? 0x4800 : 0x4AC0) | ea.Bits);
                ea.Emit();
                return;
            }
            case "move" or "movea":
                Count(2);
                Move(name, sz, ops[0], ops[1]);
                return;
            case "moveq":
                Count(2);
                if (ops[0].Kind != OpKind.Imm || ops[1].Kind != OpKind.DataReg) throw Bad(name);
                _sec.Bytes.Add((byte)(0x70 | ops[1].Reg << 1));
                Data(ImmValue(ops[0]), 1, -128, 255, warn: (-128, 127,     // (128–255: as rmac, its byte, a warning)
                    n => $"moveq takes −128 to 127: #{n} becomes {(sbyte)n} in the register; move.l #{n} puts it whole"));
                return;
            case "movem":
                Count(2);
                Movem(sz, ops[0], ops[1]);
                return;
            case "movec":
                Count(2);
                Movec(ops[0], ops[1]);
                return;
            case "movep":
            {
                Count(2);
                var bytes = Bytes(sz);
                var (s, d) = (ops[0], ops[1]);
                var toMem = s.Kind == OpKind.DataReg;
                var (dn, mem) = toMem ? (s, d) : (d, s);
                if (dn.Kind != OpKind.DataReg || mem.Kind is not (OpKind.Ind or OpKind.Indexed) || mem.Pc || mem.HasIndex || mem.MemIndirect) throw Bad(name);
                Word(0x0108 | dn.Reg << 9 | (toMem ? 0x80 : 0) | (bytes == 4 ? 0x40 : 0) | mem.Reg);
                Data(mem.Value ?? new NumExpr(0), 2, -32768, 32767);
                return;
            }
            case "add" or "sub" or "and" or "or" or "eor" or "cmp" or "adda" or "suba" or "cmpa"
                or "addi" or "subi" or "andi" or "ori" or "eori" or "cmpi":
                Count(2);
                Arith(name, sz, ops[0], ops[1]);
                return;
            case "addq" or "subq":
            {
                Count(2);
                var bytes = Bytes(sz);
                if (ops[0].Kind != OpKind.Imm || !IsAlterable(ops[1])) throw Bad(name);
                if (ops[1].Kind == OpKind.AddrReg && bytes == 1) throw Bad(name);
                var ea = EncodeEa(ops[1], bytes);
                var at = Loc;
                Word((name == "addq" ? 0x5000 : 0x5100) | SizeBits(bytes) << 6 | ea.Bits);
                Field(ImmValue(ops[0]), at, 9, 3, true, 1, 8);
                ea.Emit();
                return;
            }
            case "addx" or "subx" or "abcd" or "sbcd":
            {
                Count(2);
                var (s, d) = (ops[0], ops[1]);
                var mem = s.Kind == OpKind.PreDec && d.Kind == OpKind.PreDec;
                if (!mem && (s.Kind != OpKind.DataReg || d.Kind != OpKind.DataReg)) throw Bad(name);
                var bcd = name is "abcd" or "sbcd";
                var op = name switch { "addx" => 0xD100, "subx" => 0x9100, "abcd" => 0xC100, _ => 0x8100 };
                Word(op | d.Reg << 9 | (bcd ? 0 : SizeBits(Bytes(sz)) << 6) | (mem ? 8 : 0) | s.Reg);
                return;
            }
            case "cmpm":
                Count(2);
                if (ops[0].Kind != OpKind.PostInc || ops[1].Kind != OpKind.PostInc) throw Bad(name);
                Word(0xB108 | ops[1].Reg << 9 | SizeBits(Bytes(sz)) << 6 | ops[0].Reg);
                return;
            case "move16":
                // 68040: a line of 16 bytes, (Ax)+,(Ay)+ (the form rmac knows); the addresses' low four bits are ignored
                Count(2);
                if (ops[0].Kind != OpKind.PostInc || ops[1].Kind != OpKind.PostInc) throw Bad(name);
                Word(0xF620 | ops[0].Reg);
                Word(0x8000 | ops[1].Reg << 12);
                return;
            case "mulu" or "muls" or "divu" or "divs" or "divul" or "divsl":
                Count(2);
                MulDiv(name, sz, ops[0], ops[1]);
                return;
            case "chk":
            {
                Count(2);
                if (ops[1].Kind != OpKind.DataReg || ops[0].Kind == OpKind.AddrReg) throw Bad(name);
                var bytes = Bytes(sz);
                var ea = EncodeEa(ops[0], bytes);
                Word((bytes == 4 ? 0x4100 : 0x4180) | ops[1].Reg << 9 | ea.Bits);
                ea.Emit();
                return;
            }
            case "asl" or "asr" or "lsl" or "lsr" or "rol" or "ror" or "roxl" or "roxr":
                Shift(name, sz, ops);
                return;
            case "btst" or "bchg" or "bclr" or "bset":
            {
                Count(2);
                var type = name switch { "btst" => 0, "bchg" => 1, "bclr" => 2, _ => 3 };
                var (s, d) = (ops[0], ops[1]);
                if (d.Kind == OpKind.AddrReg || type != 0 && !IsAlterable(d)) throw Bad(name);
                var ea = EncodeEa(d, 1);
                if (s.Kind == OpKind.DataReg)
                {
                    Word(0x0100 | s.Reg << 9 | type << 6 | ea.Bits);
                }
                else if (s.Kind == OpKind.Imm)
                {
                    Word(0x0800 | type << 6 | ea.Bits);
                    Data(ImmValue(s), 2, 0, 255);
                }
                else throw Bad(name);
                ea.Emit();
                return;
            }
            case "bra" or "bsr":
                Count(1);
                Branch(name == "bra" ? 0 : 1, sz, ops[0]);
                return;
            case "dbra":
                Count(2);
                DBranch(1, ops[0], ops[1]);
                return;
        }

        if (name.Length >= 3 && name[0] == 'b' && Conditions.TryGetValue(name[1..], out var cc) && cc > 1)
        {
            Count(1);
            Branch(cc, sz, ops[0]);
            return;
        }
        if (name.Length >= 3 && name.StartsWith("db") && Conditions.TryGetValue(name[2..], out cc))
        {
            Count(2);
            DBranch(cc, ops[0], ops[1]);
            return;
        }
        if (name.Length >= 2 && name[0] == 's' && Conditions.TryGetValue(name[1..], out cc))
        {
            Count(1);
            if (!IsAlterable(ops[0]) || ops[0].Kind == OpKind.AddrReg) throw Bad(name);
            var ea = EncodeEa(ops[0], 1);
            Word(0x50C0 | cc << 8 | ea.Bits);
            ea.Emit();
            return;
        }
        throw new AsmException($"Unknown instruction or macro '{name}'");
    }

    private static Expr ImmValue(Operand o) =>
        o.Value ?? throw new AsmException($"A floating-point value is only allowed in FPU instructions: {o.Text}");

    private static bool IsAlterable(Operand o) =>
        o.Kind is OpKind.DataReg or OpKind.AddrReg or OpKind.Ind or OpKind.PostInc or OpKind.PreDec or OpKind.Abs
        || o.Kind == OpKind.Indexed && !o.Pc;

    private static bool IsControl(Operand o) => o.Kind is OpKind.Ind or OpKind.Indexed or OpKind.Abs;

    // ── Effective addresses ──────────────────────────────────────────

    /// <param name="size">The operand size in bytes, for immediates.</param>
    private Ea EncodeEa(Operand op, int size)
    {
        switch (op.Kind)
        {
            case OpKind.DataReg: return new Ea { Mode = 0, Reg = op.Reg };
            case OpKind.AddrReg: return new Ea { Mode = 1, Reg = op.Reg };
            case OpKind.Ind: return new Ea { Mode = 2, Reg = op.Reg };
            case OpKind.PostInc: return new Ea { Mode = 3, Reg = op.Reg };
            case OpKind.PreDec: return new Ea { Mode = 4, Reg = op.Reg };
            case OpKind.Abs: return AbsEa(op.Value!, op.Size);
            case OpKind.Imm:
            {
                var e = ImmValue(op);
                return new Ea
                {
                    Mode = 7, Reg = 4,
                    Ext = size switch
                    {
                        1 => () =>
                        {
                            _sec.Bytes.Add(0);
                            Data(e, 1, -128, 255);
                        },
                        2 => () => Data(e, 2, -32768, 65535),
                        _ => () => Data(e, 4, int.MinValue, uint.MaxValue),
                    },
                };
            }
            case OpKind.Indexed: return IndexedEa(op);
            default: throw new AsmException($"'{op.Text}' cannot be used here");
        }
    }

    private static bool FitsWordAddress(long v)
    {
        if (v < int.MinValue || v > uint.MaxValue) return false;
        var i = (int)(v & 0xFFFFFFFF);
        return i is >= -32768 and <= 32767;
    }

    private Ea AbsEa(Expr e, int forced)
    {
        var size = forced;
        if (size == 0) size = KnownAbs(e) is { } k && FitsWordAddress(k) ? 2 : 4;
        return size == 2
            ? new Ea { Mode = 7, Reg = 0, Ext = () => Data(e, 2, -32768, 65535, wordAddress: true) }
            : new Ea { Mode = 7, Reg = 1, Ext = () => Data(e, 4, int.MinValue, uint.MaxValue) };
    }

    /// <summary>A PC-relative displacement if it is known now (estimated from the extension word right after the operation word).</summary>
    private long? PcKnown(Expr e)
    {
        try
        {
            if (TryEval(e) is not { } v) return null;
            if (v.IsAbsolute) return v.N;
            return SameSection(v) ? v.N - (Loc + 2) : null;
        }
        catch (AsmException)
        {
            return null;
        }
    }

    private static int IndexBits(Operand op) =>
        (op.IndexReg >= 8 ? 0x8000 : 0) | (op.IndexReg & 7) << 12 | (op.IndexLong ? 0x800 : 0)
        | (op.Scale switch { 1 => 0, 2 => 1, 4 => 2, _ => 3 }) << 9;

    private Ea IndexedEa(Operand op)
    {
        var pc = op.Pc;
        var disp = op.Value ?? new NumExpr(0);
        var mode = pc ? 7 : 6;
        var reg = pc ? 3 : op.Reg;
        long? known = op.Value is null ? 0 : pc ? PcKnown(disp) : KnownAbs(disp);

        if (!op.MemIndirect && !op.BaseSuppressed)
        {
            if (!op.HasIndex && (known is null || known is >= -32768 and <= 32767))
            {
                // d16(An) or d16(PC)
                return new Ea
                {
                    Mode = pc ? 7 : 5, Reg = pc ? 2 : op.Reg,
                    Ext = pc ? () => Rel(disp, 2, Loc) : () => Data(disp, 2, -32768, 32767),
                };
            }
            if (op.HasIndex && (known is null || known is >= -128 and <= 127))
            {
                // d8(An,Xn) or d8(PC,Xn), the brief extension word
                var hi = IndexBits(op);
                return new Ea
                {
                    Mode = mode, Reg = reg,
                    Ext = () =>
                    {
                        var at = Loc;
                        _sec.Bytes.Add((byte)(hi >> 8));
                        if (pc) Rel(disp, 1, at);
                        else Data(disp, 1, -128, 127);
                    },
                };
            }
        }

        // rmac writes a displacement over 16 bits as 16 bits without a word, and with an index loses its scale:
        // ours takes the long form, so the two would not give the same program
        if (!op.MemIndirect && !op.BaseSuppressed && !pc && known is { } far and (< -32768 or > 32767))
        {
            if (!op.HasIndex)
                Warning(System.FormattableString.Invariant($"rmac cuts the displacement {far} to 16 bits ({(short)far}) and says nothing: keep it within ±32767, or add it to the register first (add.l #{far},a{op.Reg})"));
            else if (op.Scale > 1)
                Warning(System.FormattableString.Invariant($"rmac drops the index's scale (*{op.Scale}) with a base displacement over 16 bits ({far}): keep it within ±32767, or scale the index first"));
        }

        // The full extension word (68020+): base and outer displacements, memory indirect
        var ext = (op.HasIndex ? IndexBits(op) : 0x40) | 0x100 | (op.BaseSuppressed ? 0x80 : 0);
        // Like rmac, a base displacement is always 32 bits; the outer one is 16 when it fits
        var bdSize = op.Value is null ? 1 : 3;
        var odSize = 0;
        long? odKnown = null;
        if (op.MemIndirect)
        {
            odKnown = KnownAbs(op.Outer);
            odSize = op.Outer is null ? 1 : odKnown is >= -32768 and <= 32767 ? 2 : 3;
            ext |= odSize | (op.PostIndexed && op.HasIndex ? 4 : 0);
        }
        ext |= bdSize << 4;
        var outer = op.Outer;
        return new Ea
        {
            Mode = mode, Reg = op.BaseSuppressed && !pc ? 0 : reg,
            Ext = () =>
            {
                var at = Loc;
                Word(ext);
                if (bdSize > 1)
                {
                    var n = bdSize == 2 ? 2 : 4;
                    if (pc && !op.BaseSuppressed) Rel(disp, n, at);
                    else Data(disp, n, n == 2 ? -32768 : int.MinValue, n == 2 ? 32767 : uint.MaxValue);
                }
                if (odSize > 1)
                {
                    var n = odSize == 2 ? 2 : 4;
                    Data(outer!, n, n == 2 ? -32768 : int.MinValue, n == 2 ? 32767 : uint.MaxValue);
                }
            },
        };
    }

    // ── Instruction groups ───────────────────────────────────────────

    private void Move(string name, char sz, Operand s, Operand d)
    {
        // Special registers
        if (d.Kind == OpKind.Special)
        {
            switch (d.Special)
            {
                case "sr" or "ccr":
                {
                    if (s.Kind == OpKind.AddrReg) throw Bad(name);
                    var ea = EncodeEa(s, 2);
                    Word((d.Special == "sr" ? 0x46C0 : 0x44C0) | ea.Bits);
                    ea.Emit();
                    return;
                }
                case "usp":
                    if (s.Kind != OpKind.AddrReg) throw Bad(name);
                    Word(0x4E60 | s.Reg);
                    return;
            }
            throw Bad(name);
        }
        if (s.Kind == OpKind.Special)
        {
            switch (s.Special)
            {
                case "sr" or "ccr":
                {
                    if (!IsAlterable(d) || d.Kind == OpKind.AddrReg) throw Bad(name);
                    var ea = EncodeEa(d, 2);
                    Word((s.Special == "sr" ? 0x40C0 : 0x42C0) | ea.Bits);
                    ea.Emit();
                    return;
                }
                case "usp":
                    if (d.Kind != OpKind.AddrReg) throw Bad(name);
                    Word(0x4E68 | d.Reg);
                    return;
            }
            throw Bad(name);
        }

        var bytes = Bytes(sz);
        if (d.Kind == OpKind.AddrReg || name == "movea")
        {
            if (d.Kind != OpKind.AddrReg || bytes == 1) throw Bad(name);
            var sea = EncodeEa(s, bytes);
            Word((bytes == 4 ? 0x2040 : 0x3040) | d.Reg << 9 | sea.Bits);
            sea.Emit();
            return;
        }

        // move.l #n,Dn → moveq when n fits (rmac's default optimisation)
        if (bytes == 4 && d.Kind == OpKind.DataReg && s.Kind == OpKind.Imm && KnownAbs(s.Value) is { } k
            && k is >= int.MinValue and <= uint.MaxValue && (int)(k & 0xFFFFFFFF) is >= -128 and <= 127)
        {
            Word(0x7000 | d.Reg << 9 | (int)(k & 0xFF));
            return;
        }

        if (!IsAlterable(d)) throw Bad(name);
        if (s.Kind == OpKind.AddrReg && bytes == 1) throw Bad(name);
        var src = EncodeEa(s, bytes);
        var dst = EncodeEa(d, bytes);
        var code = bytes switch { 1 => 1, 2 => 3, _ => 2 };
        Word(code << 12 | dst.Reg << 9 | dst.Mode << 6 | src.Bits);
        src.Emit();
        dst.Emit();
    }

    private static int RegMask(Operand o) => o.Kind switch
    {
        OpKind.RegList => o.Mask,
        OpKind.DataReg => 1 << o.Reg,
        OpKind.AddrReg => 1 << (o.Reg + 8),
        _ => -1,
    };

    private void Movem(char sz, Operand s, Operand d)
    {
        var bytes = Bytes(sz);
        if (bytes == 1) throw new AsmException("movem cannot move bytes");
        var sizeBit = bytes == 4 ? 0x40 : 0;
        if (RegMask(s) is var mask and >= 0 && d.IsMemory)
        {
            if (d.Kind == OpKind.PostInc || d.Kind == OpKind.Indexed && d.Pc) throw Bad("movem");
            if (d.Kind == OpKind.PreDec) mask = Reverse16(mask);
            var ea = EncodeEa(d, bytes);
            Word(0x4880 | sizeBit | ea.Bits);
            Word(mask);
            ea.Emit();
            return;
        }
        if (RegMask(d) is var m2 and >= 0 && s.IsMemory)
        {
            if (s.Kind == OpKind.PreDec) throw Bad("movem");
            var ea = EncodeEa(s, bytes);
            Word(0x4C80 | sizeBit | ea.Bits);
            Word(m2);
            ea.Emit();
            return;
        }
        throw Bad("movem");
    }

    private static int Reverse16(int m)
    {
        var r = 0;
        for (var i = 0; i < 16; i++)
            if ((m & 1 << i) != 0) r |= 1 << (15 - i);
        return r;
    }

    private void Movec(Operand s, Operand d)
    {
        if (s.Kind == OpKind.Special && d.IsReg && ControlCodes.TryGetValue(s.Special, out var code))
        {
            Word(0x4E7A);
            Word((d.Kind == OpKind.AddrReg ? 0x8000 : 0) | d.Reg << 12 | code);
            return;
        }
        if (d.Kind == OpKind.Special && s.IsReg && ControlCodes.TryGetValue(d.Special, out code))
        {
            Word(0x4E7B);
            Word((s.Kind == OpKind.AddrReg ? 0x8000 : 0) | s.Reg << 12 | code);
            return;
        }
        throw Bad("movec");
    }

    private void Arith(string name, char sz, Operand s, Operand d)
    {
        var baseName = name switch
        {
            "adda" or "addi" => "add",
            "suba" or "subi" => "sub",
            "cmpa" or "cmpi" => "cmp",
            "andi" => "and",
            "ori" => "or",
            "eori" => "eor",
            _ => name,
        };
        var forceA = name is "adda" or "suba" or "cmpa";
        var forceI = name is "addi" or "subi" or "cmpi" or "andi" or "ori" or "eori";

        // andi/ori/eori to sr and ccr
        if (d.Kind == OpKind.Special && d.Special is "sr" or "ccr" && baseName is "and" or "or" or "eor")
        {
            if (s.Kind != OpKind.Imm) throw Bad(name);
            var op = baseName switch { "and" => 0x0200, "or" => 0x0000, _ => 0x0A00 };
            if (d.Special == "sr")
            {
                Word(op | 0x7C);
                Data(ImmValue(s), 2, -32768, 65535);
            }
            else
            {
                Word(op | 0x3C);
                _sec.Bytes.Add(0);
                Data(ImmValue(s), 1, -128, 255);
            }
            return;
        }

        var bytes = Bytes(sz);
        var opBase = baseName switch { "add" => 0xD000, "sub" => 0x9000, "and" => 0xC000, "or" => 0x8000, "cmp" => 0xB000, _ => 0xB000 };

        if (forceA || d.Kind == OpKind.AddrReg)
        {
            if (baseName is not ("add" or "sub" or "cmp") || d.Kind != OpKind.AddrReg || bytes == 1) throw Bad(name);
            var ea = EncodeEa(s, bytes);
            Word(opBase | d.Reg << 9 | (bytes == 4 ? 0x1C0 : 0x0C0) | ea.Bits);
            ea.Emit();
            return;
        }

        if (forceI || s.Kind == OpKind.Imm && (d.Kind != OpKind.DataReg || baseName == "eor"))
        {
            if (s.Kind != OpKind.Imm) throw Bad(name);
            var cmpPc = baseName == "cmp" && d.Kind == OpKind.Indexed && d.Pc;
            if (!IsAlterable(d) && !cmpPc) throw Bad(name);
            var iop = baseName switch { "or" => 0x0000, "and" => 0x0200, "sub" => 0x0400, "add" => 0x0600, "eor" => 0x0A00, _ => 0x0C00 };
            var imm = EncodeEa(s, bytes);
            var dea = EncodeEa(d, bytes);
            Word(iop | SizeBits(bytes) << 6 | dea.Bits);
            imm.Emit();
            dea.Emit();
            return;
        }

        if (baseName == "cmp" && s.Kind == OpKind.PostInc && d.Kind == OpKind.PostInc)
        {
            Word(0xB108 | d.Reg << 9 | SizeBits(bytes) << 6 | s.Reg);
            return;
        }

        if (d.Kind == OpKind.DataReg && baseName != "eor")
        {
            if (s.Kind == OpKind.AddrReg && (bytes == 1 || baseName is "and" or "or")) throw Bad(name);
            var ea = EncodeEa(s, bytes);
            Word(opBase | d.Reg << 9 | SizeBits(bytes) << 6 | ea.Bits);
            ea.Emit();
            return;
        }

        if (s.Kind == OpKind.DataReg && baseName != "cmp")
        {
            if (!IsAlterable(d) || d.Kind == OpKind.AddrReg) throw Bad(name);
            var ea = EncodeEa(d, bytes);
            Word(opBase | s.Reg << 9 | (4 + SizeBits(bytes)) << 6 | ea.Bits);
            ea.Emit();
            return;
        }
        throw Bad(name);
    }

    private void MulDiv(string name, char sz, Operand s, Operand d)
    {
        var mul = name.StartsWith("mul");
        var signed = name is "muls" or "divs" or "divsl";
        var longForm = sz == 'l' || name is "divul" or "divsl";
        if (s.Kind == OpKind.AddrReg) throw Bad(name);

        if (!longForm)
        {
            if (d.Kind != OpKind.DataReg) throw Bad(name);
            var ea = EncodeEa(s, 2);
            var op = name switch { "mulu" => 0xC0C0, "muls" => 0xC1C0, "divu" => 0x80C0, _ => 0x81C0 };
            Word(op | d.Reg << 9 | ea.Bits);
            ea.Emit();
            return;
        }

        int ext;
        if (mul)
        {
            // mulu.l <ea>,Dl or <ea>,Dh:Dl
            ext = d.Kind switch
            {
                OpKind.DataReg => d.Reg << 12 | d.Reg,
                OpKind.RegPair => 0x400 | d.Reg2 << 12 | d.Reg,
                _ => throw Bad(name),
            };
        }
        else
        {
            // divu.l <ea>,Dq / <ea>,Dr:Dq (64 bit); divul.l <ea>,Dr:Dq (32 bit with remainder)
            ext = d.Kind switch
            {
                OpKind.DataReg => d.Reg << 12 | d.Reg,
                OpKind.RegPair => d.Reg2 << 12 | d.Reg | (name is "divu" or "divs" ? 0x400 : 0),
                _ => throw Bad(name),
            };
        }
        if (signed) ext |= 0x800;
        var lea = EncodeEa(s, 4);
        Word((mul ? 0x4C00 : 0x4C40) | lea.Bits);
        Word(ext);
        lea.Emit();
    }

    private void Shift(string name, char sz, List<Operand> ops)
    {
        var left = name[^1] == 'l';
        var type = name[..^1] switch { "as" => 0, "ls" => 1, "rox" => 2, _ => 3 };
        var dir = left ? 0x100 : 0;

        if (ops.Count == 1 && ops[0].Kind != OpKind.DataReg)
        {
            // Memory, one bit, word only
            if (sz is not ('\0' or 'w') || !IsAlterable(ops[0])) throw Bad(name);
            var ea = EncodeEa(ops[0], 2);
            Word(0xE0C0 | type << 9 | dir | ea.Bits);
            ea.Emit();
            return;
        }

        var bytes = Bytes(sz);
        if (ops.Count == 1)
        {
            Word(0xE000 | 1 << 9 | dir | SizeBits(bytes) << 6 | type << 3 | ops[0].Reg);
            return;
        }
        if (ops.Count != 2 || ops[1].Kind != OpKind.DataReg) throw Bad(name);
        var (s, d) = (ops[0], ops[1]);
        if (s.Kind == OpKind.Imm)
        {
            var at = Loc;
            Word(0xE000 | dir | SizeBits(bytes) << 6 | type << 3 | d.Reg);
            Field(ImmValue(s), at, 9, 3, true, 1, 8);
        }
        else if (s.Kind == OpKind.DataReg)
            Word(0xE000 | s.Reg << 9 | dir | SizeBits(bytes) << 6 | 0x20 | type << 3 | d.Reg);
        else throw Bad(name);
    }

    private static Expr Target(Operand o) =>
        o.Kind == OpKind.Abs && o.Size == 0 ? o.Value! : throw new AsmException($"Bad branch target '{o.Text}'");

    private void Branch(int cc, char sz, Operand target)
    {
        var e = Target(target);
        var at = Loc;
        var size = sz switch
        {
            's' or 'b' => 's',
            'w' => 'w',
            'l' => 'l',
            '\0' => 'w',
            _ => throw new AsmException($"Bad branch size .{sz}"),
        };
        if (sz == '\0')
        {
            // Like rmac: short when the target is already known (a backward branch) and close enough
            try
            {
                if (TryEval(e) is { } v && SameSection(v) && v.N - (at + 2) is var disp and >= -128 and <= 127 and not 0 and not -1)
                    size = 's';
            }
            catch (AsmException)
            {
            }
        }

        switch (size)
        {
            case 's':
                _sec.Bytes.Add((byte)(0x60 | cc));
                Rel(e, 1, at + 2, noBranchZero: true);
                break;
            case 'w':
                Word(0x6000 | cc << 8);
                Rel(e, 2, at + 2);
                break;
            default:
                Word(0x60FF | cc << 8);
                Rel(e, 4, at + 2);
                break;
        }
    }

    private void DBranch(int cc, Operand reg, Operand target)
    {
        if (reg.Kind != OpKind.DataReg) throw Bad("dbcc");
        var e = Target(target);
        var at = Loc;
        Word(0x50C8 | cc << 8 | reg.Reg);
        Rel(e, 2, at + 2);
    }
}
