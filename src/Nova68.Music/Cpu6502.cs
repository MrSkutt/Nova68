namespace Nova68.Music;

/// <summary>
/// The C64's processor, a 6510 (a 6502), for running SID songs' own players: every instruction,
/// the undocumented ones SID players use as well (LAX, SAX, DCP, ISC, SLO, RLA, SRE, RRA and the
/// rest), decimal mode as the NMOS chip does it, and each instruction's cycles. Memory is 64 KB of
/// RAM; the I/O area (when the processor port shows it) goes to <see cref="ReadIo"/> and <see cref="WriteIo"/>.
/// </summary>
public sealed class Cpu6502
{
    public byte A, X, Y, S = 0xFF, P = 0x24;
    public ushort PC;
    public long Cycles;
    public bool Jammed;
    public readonly byte[] Ram = new byte[65536];
    public Func<int, byte>? ReadIo;
    public Action<int, byte>? WriteIo;

    private const byte C = 1, Z = 2, I = 4, D = 8, B = 16, U = 32, V = 64, N = 128;

    private enum M : byte { Imp, Acc, Imm, Zp, Zpx, Zpy, Abs, Abx, Aby, Ind, Inx, Iny, Rel }

    private enum O : byte
    {
        JAM, LDA, LDX, LDY, STA, STX, STY, ORA, AND, EOR, ADC, SBC, CMP, CPX, CPY, BIT,
        ASL, LSR, ROL, ROR, INC, DEC, BPL, BMI, BVC, BVS, BCC, BCS, BNE, BEQ, JMP, JSR, RTS, RTI, BRK,
        PHA, PLA, PHP, PLP, CLC, SEC, CLI, SEI, CLV, CLD, SED, TAX, TAY, TXA, TYA, TSX, TXS,
        INX, INY, DEX, DEY, NOP, LAX, SAX, SLO, RLA, SRE, RRA, DCP, ISC, ANC, ALR, ARR, XAA, LXA,
        SBX, LAS, SHA, SHX, SHY, TAS,
    }

    private static readonly M[] Mode = new M[256];
    private static readonly byte[] Base = new byte[256];
    private static readonly O[] Op = new O[256];
    private static readonly bool[] PageCycle = new bool[256];

    static Cpu6502()
    {
        void Set(string op, M mode, byte cycles, params int[] codes)
        {
            foreach (var c in codes) { Op[c] = Enum.Parse<O>(op); Mode[c] = mode; Base[c] = cycles; }
        }
        for (var c = 0; c < 256; c++) { Op[c] = O.JAM; Mode[c] = M.Imp; Base[c] = 2; }
        // The eight ALU instructions, in their eight modes each
        string[] alu = ["ORA", "AND", "EOR", "ADC", "STA", "LDA", "CMP", "SBC"];
        for (var g = 0; g < 8; g++)
        {
            var b = g << 5;
            Set(alu[g], M.Inx, 6, b | 0x01);
            Set(alu[g], M.Zp, 3, b | 0x05);
            if (g != 4) Set(alu[g], M.Imm, 2, b | 0x09);
            Set(alu[g], M.Abs, 4, b | 0x0D);
            Set(alu[g], M.Iny, (byte)(g == 4 ? 6 : 5), b | 0x11);
            Set(alu[g], M.Zpx, 4, b | 0x15);
            Set(alu[g], M.Aby, (byte)(g == 4 ? 5 : 4), b | 0x19);
            Set(alu[g], M.Abx, (byte)(g == 4 ? 5 : 4), b | 0x1D);
        }
        // Shifts and increments
        string[] rmw = ["ASL", "ROL", "LSR", "ROR"];
        for (var g = 0; g < 4; g++)
        {
            var b = g << 5;
            Set(rmw[g], M.Zp, 5, b | 0x06);
            Set(rmw[g], M.Acc, 2, b | 0x0A);
            Set(rmw[g], M.Abs, 6, b | 0x0E);
            Set(rmw[g], M.Zpx, 6, b | 0x16);
            Set(rmw[g], M.Abx, 7, b | 0x1E);
        }
        Set("DEC", M.Zp, 5, 0xC6); Set("DEC", M.Abs, 6, 0xCE); Set("DEC", M.Zpx, 6, 0xD6); Set("DEC", M.Abx, 7, 0xDE);
        Set("INC", M.Zp, 5, 0xE6); Set("INC", M.Abs, 6, 0xEE); Set("INC", M.Zpx, 6, 0xF6); Set("INC", M.Abx, 7, 0xFE);
        // Loads and stores of X and Y, compares
        Set("LDX", M.Imm, 2, 0xA2); Set("LDX", M.Zp, 3, 0xA6); Set("LDX", M.Abs, 4, 0xAE); Set("LDX", M.Zpy, 4, 0xB6); Set("LDX", M.Aby, 4, 0xBE);
        Set("LDY", M.Imm, 2, 0xA0); Set("LDY", M.Zp, 3, 0xA4); Set("LDY", M.Abs, 4, 0xAC); Set("LDY", M.Zpx, 4, 0xB4); Set("LDY", M.Abx, 4, 0xBC);
        Set("STX", M.Zp, 3, 0x86); Set("STX", M.Abs, 4, 0x8E); Set("STX", M.Zpy, 4, 0x96);
        Set("STY", M.Zp, 3, 0x84); Set("STY", M.Abs, 4, 0x8C); Set("STY", M.Zpx, 4, 0x94);
        Set("CPX", M.Imm, 2, 0xE0); Set("CPX", M.Zp, 3, 0xE4); Set("CPX", M.Abs, 4, 0xEC);
        Set("CPY", M.Imm, 2, 0xC0); Set("CPY", M.Zp, 3, 0xC4); Set("CPY", M.Abs, 4, 0xCC);
        Set("BIT", M.Zp, 3, 0x24); Set("BIT", M.Abs, 4, 0x2C);
        // Branches, jumps, the stack, the flags, transfers
        Set("BPL", M.Rel, 2, 0x10); Set("BMI", M.Rel, 2, 0x30); Set("BVC", M.Rel, 2, 0x50); Set("BVS", M.Rel, 2, 0x70);
        Set("BCC", M.Rel, 2, 0x90); Set("BCS", M.Rel, 2, 0xB0); Set("BNE", M.Rel, 2, 0xD0); Set("BEQ", M.Rel, 2, 0xF0);
        Set("BRK", M.Imp, 7, 0x00); Set("JSR", M.Abs, 6, 0x20); Set("RTI", M.Imp, 6, 0x40); Set("RTS", M.Imp, 6, 0x60);
        Set("JMP", M.Abs, 3, 0x4C); Set("JMP", M.Ind, 5, 0x6C);
        Set("PHP", M.Imp, 3, 0x08); Set("PLP", M.Imp, 4, 0x28); Set("PHA", M.Imp, 3, 0x48); Set("PLA", M.Imp, 4, 0x68);
        Set("CLC", M.Imp, 2, 0x18); Set("SEC", M.Imp, 2, 0x38); Set("CLI", M.Imp, 2, 0x58); Set("SEI", M.Imp, 2, 0x78);
        Set("CLV", M.Imp, 2, 0xB8); Set("CLD", M.Imp, 2, 0xD8); Set("SED", M.Imp, 2, 0xF8);
        Set("DEY", M.Imp, 2, 0x88); Set("TXA", M.Imp, 2, 0x8A); Set("TYA", M.Imp, 2, 0x98); Set("TXS", M.Imp, 2, 0x9A);
        Set("TAY", M.Imp, 2, 0xA8); Set("TAX", M.Imp, 2, 0xAA); Set("TSX", M.Imp, 2, 0xBA); Set("INY", M.Imp, 2, 0xC8);
        Set("DEX", M.Imp, 2, 0xCA); Set("INX", M.Imp, 2, 0xE8); Set("NOP", M.Imp, 2, 0xEA);
        // The undocumented ones: read-modify-write and ALU at once, in the ALU's modes
        string[] combo = ["SLO", "RLA", "SRE", "RRA", "SAX", "LAX", "DCP", "ISC"];
        for (var g = 0; g < 8; g++)
        {
            var b = g << 5;
            var store = g == 4;
            var load = g == 5;
            Set(combo[g], M.Inx, (byte)(store ? 6 : load ? 6 : 8), b | 0x03);
            Set(combo[g], M.Zp, (byte)(store || load ? 3 : 5), b | 0x07);
            Set(combo[g], M.Abs, (byte)(store || load ? 4 : 6), b | 0x0F);
            if (!store) Set(combo[g], M.Iny, (byte)(load ? 5 : 8), b | 0x13);
            Set(combo[g], store || load ? M.Zpy : M.Zpx, (byte)(store || load ? 4 : 6), b | 0x17);
            if (!store && !load) Set(combo[g], M.Aby, 7, b | 0x1B);
            Set(combo[g], store || load ? M.Aby : M.Abx, (byte)(store ? 5 : load ? 4 : 7), b | 0x1F);
        }
        Set("SHA", M.Iny, 6, 0x93); Set("SHA", M.Aby, 5, 0x9F); Set("TAS", M.Aby, 5, 0x9B);
        Set("SHY", M.Abx, 5, 0x9C); Set("SHX", M.Aby, 5, 0x9E); Set("LAS", M.Aby, 4, 0xBB);
        Set("ANC", M.Imm, 2, 0x0B, 0x2B); Set("ALR", M.Imm, 2, 0x4B); Set("ARR", M.Imm, 2, 0x6B);
        Set("XAA", M.Imm, 2, 0x8B); Set("LXA", M.Imm, 2, 0xAB); Set("SBX", M.Imm, 2, 0xCB); Set("SBC", M.Imm, 2, 0xEB);
        Set("NOP", M.Imp, 2, 0x1A, 0x3A, 0x5A, 0x7A, 0xDA, 0xFA);
        Set("NOP", M.Imm, 2, 0x80, 0x82, 0x89, 0xC2, 0xE2);
        Set("NOP", M.Zp, 3, 0x04, 0x44, 0x64);
        Set("NOP", M.Zpx, 4, 0x14, 0x34, 0x54, 0x74, 0xD4, 0xF4);
        Set("NOP", M.Abs, 4, 0x0C);
        Set("NOP", M.Abx, 4, 0x1C, 0x3C, 0x5C, 0x7C, 0xDC, 0xFC);
        // reads that cross a page take a cycle more (not the stores, nor read-modify-write)
        for (var c = 0; c < 256; c++)
            PageCycle[c] = Op[c] is O.ORA or O.AND or O.EOR or O.ADC or O.LDA or O.CMP or O.SBC or O.LDX or O.LDY
                or O.LAX or O.LAS or O.NOP;
    }

    // ── Memory ───────────────────────────────────────────────────────

    /// <summary>Whether $D000–$DFFF is the I/O area: the processor port ($01) shows it.</summary>
    private bool IoVisible => (Ram[1] & 4) != 0 && (Ram[1] & 3) != 0;

    public byte Read(int a)
    {
        a &= 0xFFFF;
        return a is >= 0xD000 and <= 0xDFFF && IoVisible && ReadIo is not null ? ReadIo(a) : Ram[a];
    }

    public void Write(int a, byte v)
    {
        a &= 0xFFFF;
        if (a is >= 0xD000 and <= 0xDFFF && IoVisible && WriteIo is not null) WriteIo(a, v);
        else Ram[a] = v;
    }

    private byte Fetch() => Read(PC++);
    private int Fetch16() { var lo = Fetch(); return lo | Fetch() << 8; }
    private void Push(byte v) { Ram[0x100 | S] = v; S--; }
    private byte Pull() { S++; return Ram[0x100 | S]; }

    // ── Running ──────────────────────────────────────────────────────

    /// <summary>
    /// Runs from <paramref name="address"/> as a subroutine (A = <paramref name="a"/>) until it returns,
    /// or as an interrupt (its return pushed as one, RTI ending it) → whether it ended within the cycles.
    /// </summary>
    public bool Call(int address, byte a = 0, long maxCycles = 1_000_000, bool interrupt = false)
    {
        const int Stop = 0x0000;                                   // (pushed: the routine returns to it)
        if (interrupt)
        {
            Push(Stop >> 8); Push(Stop & 0xFF);
            Push((byte)((P | U) & ~B));
            P |= I;
        }
        else
        {
            Push((Stop - 1) >> 8 & 0xFF); Push((Stop - 1) & 0xFF);
        }
        PC = (ushort)address;
        A = a;
        var end = Cycles + maxCycles;
        Jammed = false;
        while (PC != Stop)
        {
            if (Cycles >= end || Jammed) return false;
            Step();
        }
        return true;
    }

    /// <summary>The RTIs run: an interrupt's end (the C64 counts them against the interrupts it gave).</summary>
    public long Returns;

    /// <summary>An interrupt taken: the return and the flags pushed (B clear), I set, on from the vector at <paramref name="vector"/> (IRQ $FFFE, NMI $FFFA).</summary>
    public void Interrupt(int vector)
    {
        Push((byte)(PC >> 8));
        Push((byte)PC);
        Push((byte)((P | U) & ~B));
        P |= I;
        PC = (ushort)(Read(vector) | Read(vector + 1) << 8);
        Cycles += 7;
    }

    /// <summary>As an interrupt, but on at <paramref name="address"/> (a player's own call, made as an interrupt is).</summary>
    public void InterruptTo(int address)
    {
        Push((byte)(PC >> 8));
        Push((byte)PC);
        Push((byte)((P | U) & ~B));
        P |= I;
        PC = (ushort)address;
        Cycles += 7;
    }

    /// <summary>A subroutine call to <paramref name="address"/> made now, its return to <paramref name="returnTo"/>.</summary>
    public void Jsr(int address, int returnTo)
    {
        Push((byte)((returnTo - 1) >> 8));
        Push((byte)(returnTo - 1));
        PC = (ushort)address;
    }

    /// <summary>Whether interrupts are held off (the I flag).</summary>
    public bool IrqMasked => (P & I) != 0;

    private void SetNZ(int v)
    {
        P = (byte)(P & ~(N | Z) | (v & 0x80) | ((v & 0xFF) == 0 ? Z : 0));
    }

    private void Flag(byte f, bool on) => P = (byte)(on ? P | f : P & ~f);

    public void Step()
    {
        var code = Fetch();
        var mode = Mode[code];
        Cycles += Base[code];
        var addr = 0;
        var crossed = false;
        switch (mode)
        {
            case M.Imm: addr = PC++; break;
            case M.Zp: addr = Fetch(); break;
            case M.Zpx: addr = (Fetch() + X) & 0xFF; break;
            case M.Zpy: addr = (Fetch() + Y) & 0xFF; break;
            case M.Abs: addr = Fetch16(); break;
            case M.Abx: { var b = Fetch16(); addr = (b + X) & 0xFFFF; crossed = (b & 0xFF00) != (addr & 0xFF00); break; }
            case M.Aby: { var b = Fetch16(); addr = (b + Y) & 0xFFFF; crossed = (b & 0xFF00) != (addr & 0xFF00); break; }
            case M.Ind: { var p = Fetch16(); addr = Read(p) | Read((p & 0xFF00) | ((p + 1) & 0xFF)) << 8; break; }
            case M.Inx: { var z = (Fetch() + X) & 0xFF; addr = Ram[z] | Ram[(z + 1) & 0xFF] << 8; break; }
            case M.Iny: { var z = Fetch(); var b = Ram[z] | Ram[(z + 1) & 0xFF] << 8; addr = (b + Y) & 0xFFFF; crossed = (b & 0xFF00) != (addr & 0xFF00); break; }
            case M.Rel: addr = (sbyte)Fetch(); break;
        }
        if (crossed && PageCycle[code]) Cycles++;

        var op = Op[code];
        switch (op)
        {
            case O.LDA: A = Read(addr); SetNZ(A); break;
            case O.LDX: X = Read(addr); SetNZ(X); break;
            case O.LDY: Y = Read(addr); SetNZ(Y); break;
            case O.STA: Write(addr, A); break;
            case O.STX: Write(addr, X); break;
            case O.STY: Write(addr, Y); break;
            case O.ORA: A |= Read(addr); SetNZ(A); break;
            case O.AND: A &= Read(addr); SetNZ(A); break;
            case O.EOR: A ^= Read(addr); SetNZ(A); break;
            case O.ADC: Adc(Read(addr)); break;
            case O.SBC: Sbc(Read(addr)); break;
            case O.CMP: Compare(A, Read(addr)); break;
            case O.CPX: Compare(X, Read(addr)); break;
            case O.CPY: Compare(Y, Read(addr)); break;
            case O.BIT:
            {
                var v = Read(addr);
                P = (byte)(P & ~(N | V | Z) | (v & (N | V)) | ((A & v) == 0 ? Z : 0));
                break;
            }
            case O.ASL: case O.LSR: case O.ROL: case O.ROR: case O.INC: case O.DEC:
            case O.SLO: case O.RLA: case O.SRE: case O.RRA: case O.DCP: case O.ISC:
                if (mode == M.Acc) A = Rmw(op, A);
                else
                {
                    var v = Read(addr);
                    Write(addr, v);                                // (the 6502 writes the old value back first)
                    Write(addr, Rmw(op, v));
                }
                break;
            case O.BPL: Branch(addr, (P & N) == 0); break;
            case O.BMI: Branch(addr, (P & N) != 0); break;
            case O.BVC: Branch(addr, (P & V) == 0); break;
            case O.BVS: Branch(addr, (P & V) != 0); break;
            case O.BCC: Branch(addr, (P & C) == 0); break;
            case O.BCS: Branch(addr, (P & C) != 0); break;
            case O.BNE: Branch(addr, (P & Z) == 0); break;
            case O.BEQ: Branch(addr, (P & Z) != 0); break;
            case O.JMP: PC = (ushort)addr; break;
            case O.JSR:
                Push((byte)((PC - 1) >> 8)); Push((byte)(PC - 1));
                PC = (ushort)addr;
                break;
            case O.RTS: { var lo = Pull(); PC = (ushort)((lo | Pull() << 8) + 1); break; }
            case O.RTI: { P = (byte)(Pull() | U); var lo = Pull(); PC = (ushort)(lo | Pull() << 8); Returns++; break; }
            case O.BRK:
                PC++;
                Push((byte)(PC >> 8)); Push((byte)PC);
                Push((byte)(P | B | U));
                P |= I;
                PC = (ushort)(Read(0xFFFE) | Read(0xFFFF) << 8);
                break;
            case O.PHA: Push(A); break;
            case O.PLA: A = Pull(); SetNZ(A); break;
            case O.PHP: Push((byte)(P | B | U)); break;
            case O.PLP: P = (byte)(Pull() & ~B | U); break;
            case O.CLC: Flag(C, false); break;
            case O.SEC: Flag(C, true); break;
            case O.CLI: Flag(I, false); break;
            case O.SEI: Flag(I, true); break;
            case O.CLV: Flag(V, false); break;
            case O.CLD: Flag(D, false); break;
            case O.SED: Flag(D, true); break;
            case O.TAX: X = A; SetNZ(X); break;
            case O.TAY: Y = A; SetNZ(Y); break;
            case O.TXA: A = X; SetNZ(A); break;
            case O.TYA: A = Y; SetNZ(A); break;
            case O.TSX: X = S; SetNZ(X); break;
            case O.TXS: S = X; break;
            case O.INX: X++; SetNZ(X); break;
            case O.INY: Y++; SetNZ(Y); break;
            case O.DEX: X--; SetNZ(X); break;
            case O.DEY: Y--; SetNZ(Y); break;
            case O.NOP: if (mode != M.Imp && mode != M.Imm) Read(addr); break;
            // the undocumented ones
            case O.LAX: A = X = Read(addr); SetNZ(A); break;
            case O.SAX: Write(addr, (byte)(A & X)); break;
            case O.ANC: A &= Read(addr); SetNZ(A); Flag(C, (A & 0x80) != 0); break;
            case O.ALR: A &= Read(addr); Flag(C, (A & 1) != 0); A >>= 1; SetNZ(A); break;
            case O.ARR:
                A &= Read(addr);
                A = (byte)(A >> 1 | (P & C) << 7);
                SetNZ(A);
                Flag(C, (A & 0x40) != 0);
                Flag(V, ((A >> 6 ^ A >> 5) & 1) != 0);
                break;
            case O.XAA: A = (byte)((A | 0xEE) & X & Read(addr)); SetNZ(A); break;
            case O.LXA: A = X = (byte)((A | 0xEE) & Read(addr)); SetNZ(A); break;
            case O.SBX:
            {
                var d = (A & X) - Read(addr);
                Flag(C, d >= 0);
                X = (byte)d;
                SetNZ(X);
                break;
            }
            case O.LAS: A = X = S = (byte)(Read(addr) & S); SetNZ(A); break;
            case O.SHA: Write(addr, (byte)(A & X & ((addr >> 8) + 1))); break;
            case O.SHX: Write(addr, (byte)(X & ((addr >> 8) + 1))); break;
            case O.SHY: Write(addr, (byte)(Y & ((addr >> 8) + 1))); break;
            case O.TAS: S = (byte)(A & X); Write(addr, (byte)(S & ((addr >> 8) + 1))); break;
            case O.JAM: Jammed = true; PC--; break;
        }
    }

    /// <summary>A read-modify-write instruction on the value: the shifts, INC and DEC, and the undocumented ones that go on to the ALU.</summary>
    private byte Rmw(O op, byte v)
    {
        byte r;
        switch (op)
        {
            case O.ASL: Flag(C, (v & 0x80) != 0); r = (byte)(v << 1); SetNZ(r); return r;
            case O.LSR: Flag(C, (v & 1) != 0); r = (byte)(v >> 1); SetNZ(r); return r;
            case O.ROL: { var c = P & C; Flag(C, (v & 0x80) != 0); r = (byte)(v << 1 | c); SetNZ(r); return r; }
            case O.ROR: { var c = (P & C) << 7; Flag(C, (v & 1) != 0); r = (byte)(v >> 1 | c); SetNZ(r); return r; }
            case O.INC: r = (byte)(v + 1); SetNZ(r); return r;
            case O.DEC: r = (byte)(v - 1); SetNZ(r); return r;
            case O.SLO: Flag(C, (v & 0x80) != 0); r = (byte)(v << 1); A |= r; SetNZ(A); return r;
            case O.RLA: { var c = P & C; Flag(C, (v & 0x80) != 0); r = (byte)(v << 1 | c); A &= r; SetNZ(A); return r; }
            case O.SRE: Flag(C, (v & 1) != 0); r = (byte)(v >> 1); A ^= r; SetNZ(A); return r;
            case O.RRA: { var c = (P & C) << 7; Flag(C, (v & 1) != 0); r = (byte)(v >> 1 | c); Adc(r); return r; }
            case O.DCP: r = (byte)(v - 1); Compare(A, r); return r;
            default: r = (byte)(v + 1); Sbc(r); return r;      // ISC
        }
    }

    private void Branch(int offset, bool taken)
    {
        if (!taken) return;
        var target = (PC + offset) & 0xFFFF;
        Cycles += (PC & 0xFF00) != (target & 0xFF00) ? 2 : 1;
        PC = (ushort)target;
    }

    private void Compare(byte r, byte v)
    {
        var d = r - v;
        Flag(C, d >= 0);
        SetNZ(d);
    }

    private void Adc(byte v)
    {
        var c = P & C;
        if ((P & D) != 0)
        {
            var lo = (A & 0x0F) + (v & 0x0F) + c;
            var hi = (A & 0xF0) + (v & 0xF0);
            Flag(Z, ((A + v + c) & 0xFF) == 0);
            if (lo > 9) { lo += 6; hi += 0x10; }
            Flag(N, (hi & 0x80) != 0);
            Flag(V, (~(A ^ v) & (A ^ hi) & 0x80) != 0);
            if (hi > 0x90) hi += 0x60;
            Flag(C, hi > 0xFF);
            A = (byte)((lo & 0x0F) | (hi & 0xF0));
        }
        else
        {
            var r = A + v + c;
            Flag(V, (~(A ^ v) & (A ^ r) & 0x80) != 0);
            Flag(C, r > 0xFF);
            A = (byte)r;
            SetNZ(A);
        }
    }

    private void Sbc(byte v)
    {
        var borrow = 1 - (P & C);
        var r = A - v - borrow;
        Flag(V, ((A ^ v) & (A ^ r) & 0x80) != 0);
        Flag(C, r >= 0);
        SetNZ(r);
        if ((P & D) != 0)
        {
            var lo = (A & 0x0F) - (v & 0x0F) - borrow;
            var hi = (A & 0xF0) - (v & 0xF0);
            if (lo < 0) { lo -= 6; hi -= 0x10; }
            if (hi < 0) hi -= 0x60;
            A = (byte)((lo & 0x0F) | (hi & 0xF0));
        }
        else A = (byte)r;
    }
}
