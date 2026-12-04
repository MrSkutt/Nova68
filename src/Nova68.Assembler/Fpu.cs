namespace Nova68.Assembler;

/// <summary>The 68881/68882/68040 FPU instructions.</summary>
internal sealed partial class AsmState
{
    private static readonly Dictionary<string, int> FpOps = new()
    {
        ["fmove"] = 0x00, ["fint"] = 0x01, ["fsinh"] = 0x02, ["fintrz"] = 0x03, ["fsqrt"] = 0x04, ["flognp1"] = 0x06,
        ["fetoxm1"] = 0x08, ["ftanh"] = 0x09, ["fatan"] = 0x0A, ["fasin"] = 0x0C, ["fatanh"] = 0x0D, ["fsin"] = 0x0E,
        ["ftan"] = 0x0F, ["fetox"] = 0x10, ["ftwotox"] = 0x11, ["ftentox"] = 0x12, ["flogn"] = 0x14, ["flog10"] = 0x15,
        ["flog2"] = 0x16, ["fabs"] = 0x18, ["fcosh"] = 0x19, ["fneg"] = 0x1A, ["facos"] = 0x1C, ["fcos"] = 0x1D,
        ["fgetexp"] = 0x1E, ["fgetman"] = 0x1F, ["fdiv"] = 0x20, ["fmod"] = 0x21, ["fadd"] = 0x22, ["fmul"] = 0x23,
        ["fsgldiv"] = 0x24, ["frem"] = 0x25, ["fscale"] = 0x26, ["fsglmul"] = 0x27, ["fsub"] = 0x28, ["fcmp"] = 0x38,
        ["ftst"] = 0x3A,
        // 68040: rounded to single (fs…) or double (fd…) precision
        ["fsmove"] = 0x40, ["fssqrt"] = 0x41, ["fdmove"] = 0x44, ["fdsqrt"] = 0x45, ["fsabs"] = 0x58, ["fsneg"] = 0x5A,
        ["fdabs"] = 0x5C, ["fdneg"] = 0x5E, ["fsdiv"] = 0x60, ["fsadd"] = 0x62, ["fsmul"] = 0x63, ["fddiv"] = 0x64,
        ["fdadd"] = 0x66, ["fdmul"] = 0x67, ["fssub"] = 0x68, ["fdsub"] = 0x6C,
    };

    private static readonly Dictionary<string, int> FpConditions = new()
    {
        ["f"] = 0x00, ["eq"] = 0x01, ["ogt"] = 0x02, ["oge"] = 0x03, ["olt"] = 0x04, ["ole"] = 0x05, ["ogl"] = 0x06,
        ["or"] = 0x07, ["un"] = 0x08, ["ueq"] = 0x09, ["ugt"] = 0x0A, ["uge"] = 0x0B, ["ult"] = 0x0C, ["ule"] = 0x0D,
        ["ne"] = 0x0E, ["t"] = 0x0F, ["sf"] = 0x10, ["seq"] = 0x11, ["gt"] = 0x12, ["ge"] = 0x13, ["lt"] = 0x14,
        ["le"] = 0x15, ["gl"] = 0x16, ["gle"] = 0x17, ["ngle"] = 0x18, ["ngl"] = 0x19, ["nle"] = 0x1A, ["nlt"] = 0x1B,
        ["nge"] = 0x1C, ["ngt"] = 0x1D, ["sne"] = 0x1E, ["st"] = 0x1F, ["ra"] = 0x0F,
    };

    private static int FpFormat(char sz) => sz switch
    {
        'l' => 0, 's' => 1, 'x' => 2, 'p' => 3, 'w' => 4, 'd' => 5, 'b' => 6,
        _ => throw new AsmException($"Bad FPU size .{sz}"),
    };

    private static int FpBytes(char sz) => sz switch { 'b' => 1, 'w' => 2, 'l' or 's' => 4, 'd' => 8, _ => 12 };

    private bool Fpu(string name, char sz, List<Operand> ops)
    {
        switch (name)
        {
            case "fnop":
                Word(0xF280);
                Word(0);
                return true;
            case "fmovem":
                Fmovem(sz, ops);
                return true;
            case "fmovecr":
            {
                if (ops.Count != 2 || ops[0].Kind != OpKind.Imm || ops[1].Kind != OpKind.FpReg) throw Bad(name);
                var at = Loc;
                Word(0xF200);
                Word(0x5C00 | ops[1].Reg << 7);
                Field(ImmValue(ops[0]), at + 2, 0, 7, false, 0, 127);
                return true;
            }
            case "fsave" or "frestore":
            {
                if (ops.Count != 1) throw Bad(name);
                var ea = EncodeEa(ops[0], 4);
                Word((name == "fsave" ? 0xF300 : 0xF340) | ea.Bits);
                ea.Emit();
                return true;
            }
        }

        if (name.StartsWith("fb") && FpConditions.TryGetValue(name[2..], out var cond))
        {
            if (ops.Count != 1) throw Bad(name);
            var e = Target(ops[0]);
            var at = Loc;
            if (sz == 'l')
            {
                Word(0xF2C0 | cond);
                Rel(e, 4, at + 2);
            }
            else
            {
                Word(0xF280 | cond);
                Rel(e, 2, at + 2);
            }
            return true;
        }
        if (name.StartsWith("fdb") && FpConditions.TryGetValue(name[3..], out cond))
        {
            if (ops.Count != 2 || ops[0].Kind != OpKind.DataReg) throw Bad(name);
            var e = Target(ops[1]);
            var at = Loc;
            Word(0xF248 | ops[0].Reg);
            Word(cond);
            Rel(e, 2, at + 4);
            return true;
        }
        if (!FpOps.ContainsKey(name) && name.StartsWith("fs") && FpConditions.TryGetValue(name[2..], out cond))
        {
            if (ops.Count != 1 || !IsAlterable(ops[0]) || ops[0].Kind == OpKind.AddrReg) throw Bad(name);
            var ea = EncodeEa(ops[0], 1);
            Word(0xF240 | ea.Bits);
            Word(cond);
            ea.Emit();
            return true;
        }

        if (!FpOps.TryGetValue(name, out var opmode)) return false;

        // fmove to and from the control registers
        if (name == "fmove" && ops.Count == 2 && (ops[0].Kind == OpKind.FpCtrl || ops[1].Kind == OpKind.FpCtrl))
        {
            FmoveControl(ops[0], ops[1]);
            return true;
        }

        if (ops.Count is < 1 or > 2) throw Bad(name);
        var src = ops[0];

        // fmove fpN,<ea>: out to memory or a data register
        if (name is "fmove" or "fsmove" or "fdmove" && ops.Count == 2 && src.Kind == OpKind.FpReg && ops[1].Kind != OpKind.FpReg)
        {
            if (name != "fmove") throw Bad(name);
            var d = ops[1];
            var size = sz == '\0' ? (d.Kind == OpKind.DataReg ? 'l' : 'x') : sz;
            if (!IsAlterable(d) || d.Kind == OpKind.AddrReg || d.Kind == OpKind.DataReg && FpBytes(size) > 4) throw Bad(name);
            var ea = EncodeEa(d, FpBytes(size));
            Word(0xF200 | ea.Bits);
            Word(0x6000 | FpFormat(size) << 10 | src.Reg << 7);
            ea.Emit();
            return true;
        }

        int dst;
        if (ops.Count == 2)
        {
            if (ops[1].Kind != OpKind.FpReg) throw Bad(name);
            dst = ops[1].Reg;
        }
        else
        {
            // One operand: fsin.x fp1 works on fp1 itself (ftst only reads)
            if (src.Kind != OpKind.FpReg && name != "ftst") throw Bad(name);
            dst = name == "ftst" ? 0 : src.Reg;
        }

        if (src.Kind == OpKind.FpReg)
        {
            if (sz is not ('\0' or 'x')) throw new AsmException($"{name} between FPU registers is always .x");
            Word(0xF200);
            Word(src.Reg << 10 | dst << 7 | opmode);
            return true;
        }

        var fsz = sz == '\0' ? (src.Kind == OpKind.DataReg ? 'l' : 'x') : sz;
        if (src.Kind == OpKind.AddrReg || src.Kind == OpKind.DataReg && FpBytes(fsz) > 4) throw Bad(name);
        var sea = FpEa(src, fsz);
        Word(0xF200 | sea.Bits);
        Word(0x4000 | FpFormat(fsz) << 10 | dst << 7 | opmode);
        sea.Emit();
        return true;
    }

    private Ea FpEa(Operand op, char sz)
    {
        if (op.Kind != OpKind.Imm) return EncodeEa(op, FpBytes(sz));
        switch (sz)
        {
            case 'b' or 'w' or 'l':
                return EncodeEa(op, FpBytes(sz));
            case 's' or 'd' or 'x':
            {
                var bytes = FloatBytes(op.FloatText!, sz);
                return new Ea { Mode = 7, Reg = 4, Ext = () => Bytes(bytes) };
            }
            default:
                throw new AsmException("Packed decimal immediates are not supported");
        }
    }

    private void FmoveControl(Operand s, Operand d)
    {
        if (d.Kind == OpKind.FpCtrl)
        {
            var ea = EncodeEa(s, 4);
            Word(0xF200 | ea.Bits);
            Word(0x8000 | d.Mask << 10);
            ea.Emit();
        }
        else
        {
            if (!IsAlterable(d)) throw Bad("fmove");
            var ea = EncodeEa(d, 4);
            Word(0xF200 | ea.Bits);
            Word(0xA000 | s.Mask << 10);
            ea.Emit();
        }
    }

    private void Fmovem(char sz, List<Operand> ops)
    {
        if (ops.Count != 2) throw Bad("fmovem");
        var (s, d) = (ops[0], ops[1]);

        // The control registers
        if (s.Kind == OpKind.FpCtrl || d.Kind == OpKind.FpCtrl)
        {
            FmoveControl(s, d);
            return;
        }

        static bool IsList(Operand o) => o.Kind is OpKind.FpList or OpKind.FpReg or OpKind.DataReg;
        static int Mask(Operand o) => o.Kind == OpKind.FpReg ? 1 << o.Reg : o.Mask;

        bool toMemory;
        Operand list, mem;
        if (IsList(s) && d.IsMemory) (toMemory, list, mem) = (true, s, d);
        else if (IsList(d) && s.IsMemory) (toMemory, list, mem) = (false, d, s);
        else throw Bad("fmovem");
        if (sz is not ('\0' or 'x')) throw new AsmException("fmovem of data registers is always .x");
        if (toMemory && mem.Kind == OpKind.PostInc || !toMemory && mem.Kind == OpKind.PreDec) throw Bad("fmovem");

        var predec = mem.Kind == OpKind.PreDec;
        int ext;
        if (list.Kind == OpKind.DataReg)
            ext = (predec ? 1 : 3) << 11 | list.Reg << 4; // the list in a data register
        else
        {
            // -(An): bit 0 = fp0. Otherwise: bit 7 = fp0.
            var m = Mask(list);
            ext = (predec ? 0 : 2) << 11 | (predec ? m : Reverse8(m));
        }
        var ea = EncodeEa(mem, 12);
        Word(0xF200 | ea.Bits);
        Word(0xC000 | (toMemory ? 0x2000 : 0) | ext);
        ea.Emit();
    }

    private static int Reverse8(int m)
    {
        var r = 0;
        for (var i = 0; i < 8; i++)
            if ((m & 1 << i) != 0) r |= 1 << (7 - i);
        return r;
    }

    /// <summary>A floating-point value as single (.s), double (.d) or extended (.x) bytes.</summary>
    private byte[] FloatBytes(string text, char size)
    {
        double value;
        if (Expression.ParseFloat(text) is { } f && (text.Contains('.') || text.Contains('e') || text.Contains('E')))
            value = f;
        else
            value = KnownAbs(ParseExpr(text)) ?? throw new AsmException($"'{text}' must be a number known at this point");

        switch (size)
        {
            case 's':
            {
                var bits = BitConverter.SingleToInt32Bits((float)value);
                return [(byte)(bits >> 24), (byte)(bits >> 16), (byte)(bits >> 8), (byte)bits];
            }
            case 'd':
            {
                var bits = BitConverter.DoubleToInt64Bits(value);
                var b = new byte[8];
                for (var i = 0; i < 8; i++) b[i] = (byte)(bits >> (56 - 8 * i));
                return b;
            }
            default:
                return Extended(value);
        }
    }

    /// <summary>The 96-bit extended format: sign and 15-bit exponent, 16 zero bits, 64-bit mantissa with the integer bit.</summary>
    internal static byte[] Extended(double d)
    {
        var bits = BitConverter.DoubleToInt64Bits(d);
        var neg = bits < 0;
        var e = (int)((bits >> 52) & 0x7FF);
        var m = bits & 0xFFFFFFFFFFFFFL;
        int se;
        ulong mant;
        if (e == 0 && m == 0)
        {
            se = 0;
            mant = 0;
        }
        else if (e == 0x7FF)
        {
            se = 0x7FFF;
            mant = m == 0 ? 0 : 1UL << 63 | (ulong)m << 11;
        }
        else if (e == 0)
        {
            // Denormal double: normalise
            var shift = 0;
            while ((m & 1L << 52) == 0)
            {
                m <<= 1;
                shift++;
            }
            se = 1 - shift - 1023 + 16383;
            mant = (ulong)m << 11;
        }
        else
        {
            se = e - 1023 + 16383;
            mant = 1UL << 63 | (ulong)m << 11;
        }
        if (neg) se |= 0x8000;
        var b = new byte[12];
        b[0] = (byte)(se >> 8);
        b[1] = (byte)se;
        for (var i = 0; i < 8; i++) b[4 + i] = (byte)(mant >> (56 - 8 * i));
        return b;
    }
}
