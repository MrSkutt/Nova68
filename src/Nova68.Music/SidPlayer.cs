namespace Nova68.Music;

/// <summary>
/// A SID song's own player on a 6502 in as much of a C64 as SID music uses, running on as the C64 does:
/// the two CIAs' timers (the first's interrupts an IRQ, the second's an NMI, so digitized sound played
/// from NMIs plays), the VIC's raster line and its interrupt, the SID's registers (voice 3's oscillator
/// and envelope read back), and the kernal's interrupt entries and exits as stubs. Init runs first (an
/// RSID song's may never return: it is the program); a PSID song's play routine is then called at its
/// rate, as its driver would call it, whenever the C64 waits (never in the middle of an interrupt). The
/// driver has no code in the C64: waiting is a return to $0000, where nothing runs, and its interrupts
/// return there too. Each frame the SID's registers are taken half way between two
/// calls; each voice's envelope is followed cycle by cycle (<see cref="SidEnvelope"/>), and every write to
/// the volume register is kept with its cycle (digitized sound is made with it).
/// </summary>
public sealed class SidPlayer
{
    public const double PalClock = 985_248, NtscClock = 1_022_727;

    private readonly Cpu6502 _cpu = new();
    private readonly SidFile _sid;
    private readonly byte[] _io = new byte[0x1000];

    /// <summary>The SID's registers as written.</summary>
    public readonly byte[] Sid = new byte[32];
    /// <summary>Each voice's envelope, as the chip's: when a note was heard to start and to be let go.</summary>
    public readonly SidEnvelope[] Envelopes = [new(), new(), new()];
    /// <summary>Every write to the volume register ($D418): its cycle and value.</summary>
    public readonly List<(long Time, byte Value)> VolumeWrites = [];

    public double Clock { get; }
    /// <summary>Its frames a second: once a screen (50 or 60), or the CIA timer's rate.</summary>
    public double Rate { get; private set; }
    /// <summary>The cycle of the first frame's play: frame f's is at Start + f · Clock / Rate.</summary>
    public long Start { get; private set; }

    private readonly Cia _cia1, _cia2;
    private readonly int _cyclesPerLine, _lines;
    private int _rasterLine;
    private byte _vicFlags, _vicEnabled;
    private long _rasterDue = long.MaxValue;
    private bool _nmi, _lastNmiLine;
    private int _lfsr = 0x7FFFF8;
    private readonly bool _psidPlay;
    private const int Idle = 0x0000;                                  // (a return here: the C64 waits)
    private double _period;
    private long _nextPlay = long.MaxValue, _nextEvent;
    private bool _playPending, _playRunsOn;
    private long _playCalled;
    private int _missed, _frames;
    private long _interrupts;

    private const int KernalIrq = 0xFF48, IrqEnd = 0xEA81, KernalNmi = 0xFE43;

    public SidPlayer(SidFile sid, int song)
    {
        _sid = sid;
        Clock = sid.Ntsc ? NtscClock : PalClock;
        (_cyclesPerLine, _lines) = sid.Ntsc ? (65, 263) : (63, 312);
        _cia1 = new Cia(() => { });
        _cia2 = new Cia(NmiLine);
        var ram = _cpu.Ram;
        var end = Math.Min(0x10000, sid.Load + sid.Data.Length);
        sid.Data.AsSpan(0, end - sid.Load).CopyTo(ram.AsSpan(sid.Load));
        bool Free(int at, int length) => at + length <= sid.Load || at >= end;
        void Put(int at, params byte[] code) { if (Free(at, code.Length)) code.CopyTo(ram, at); }
        // The kernal's interrupts: the IRQ's entry (A, X and Y saved, then the vector at $0314), its
        // handler acknowledging the CIA, its end; the NMI's entry (on through $0318) and end
        Put(KernalIrq, 0x48, 0x8A, 0x48, 0x98, 0x48, 0x6C, 0x14, 0x03);
        Put(0xEA31, 0xAD, 0x0D, 0xDC, 0x4C, 0x81, 0xEA);
        Put(IrqEnd, 0x68, 0xA8, 0x68, 0xAA, 0x68, 0x40);
        Put(0xFEBC, 0x68, 0xA8, 0x68, 0xAA, 0x68, 0x40);
        Put(KernalNmi, 0x78, 0x6C, 0x18, 0x03);
        Put(0xFE47, 0x40);
        Put(0xFFFA, KernalNmi & 0xFF, KernalNmi >> 8, 0x48, 0xFF, KernalIrq & 0xFF, KernalIrq >> 8);
        Put(0x0314, 0x31, 0xEA);
        Put(0x0318, 0x47, 0xFE);
        ram[0] = 0x2F;
        ram[1] = 0x37;
        _cpu.ReadIo = ReadIo;
        _cpu.WriteIo = WriteIo;

        // The C64 as the kernal leaves it: CIA 1's timer A at 60 Hz, giving its IRQ; then init (SEI, JSR
        // init, CLI, wait), A the tune. A PSID's play is called by the driver instead of that IRQ.
        _psidPlay = sid.Play != 0 && !sid.Rsid;
        _cia1.Write(0x04, (byte)(sid.Ntsc ? 0x95 : 0x25), 0);
        _cia1.Write(0x05, (byte)(sid.Ntsc ? 0x42 : 0x40), 0);
        if (!_psidPlay) _cia1.Write(0x0D, 0x81, 0);
        _cia1.Write(0x0E, 0x11, 0);
        _rasterLine = 0x137 % _lines;
        _cpu.S = 0xFF;
        _cpu.Jsr(sid.Init, Idle);
        _cpu.A = (byte)(song - 1);
        _cpu.P |= 0x04;
        _nextEvent = 0;
        var waitInit = sid.Rsid ? 200_000 : 2_000_000;           // (an RSID's init may be the program)
        while (_cpu.PC != Idle && _cpu.Cycles < waitInit && !_cpu.Jammed) RunTo(Math.Min(waitInit, _cpu.Cycles + 1000));
        if (_cpu.PC == Idle) _cpu.P &= 0xFB;                       // (CLI: its interrupts from here)
        Start = _cpu.Cycles;

        var screen = sid.Ntsc ? 59.826 : 50.125;
        if (_psidPlay)
            Rate = sid.ByTimer(song) ? Clock / (_cia1.LatchA + 1) : screen;
        else
            Rate = _cia1.TimerAInterrupts ? Clock / (_cia1.LatchA + 1) : screen;
        Rate = Math.Clamp(Rate, 10, 1000);
        _period = Clock / Rate;
        if (_psidPlay) _nextPlay = Start;
        _nextEvent = 0;
    }

    /// <summary>A play routine's cycles at most: two frames' (it takes a small part of one).</summary>
    public const int MostCycles = 40_000;

    /// <summary>
    /// One frame: on to half way to the next play (and out of any interrupt), the SID's registers as
    /// they are then → whether it plays on (its player did not stop, or run away).
    /// </summary>
    public bool PlayFrame()
    {
        var sampleAt = Start + (long)((_frames + 0.5) * _period);
        _frames++;
        RunTo(sampleAt);
        var limit = sampleAt + (long)_period;
        while (InInterrupt && _cpu.Cycles < limit && !_cpu.Jammed) RunTo(_cpu.Cycles + 1);
        if (_interrupts > _cpu.Returns) _interrupts = _cpu.Returns;    // (an interrupt left without an RTI: counted out)
        foreach (var e in Envelopes) e.ClockTo(_cpu.Cycles);
        if (_cpu.Jammed) return false;
        if (_missed > 0)
        {
            _missed = 0;
            return false;                                          // (a play not called: the last still running)
        }
        return true;
    }

    // ── The C64 running ──────────────────────────────────────────────

    /// <summary>
    /// The IRQ line: CIA 1 or the VIC asking. A PSID song with a play routine gets none (its driver's call
    /// of play is its interrupt; what its init turns on besides, a raster interrupt never acknowledged,
    /// would only run away).
    /// </summary>
    private bool IrqLine => !_psidPlay && (_cia1.Irq || (_vicFlags & _vicEnabled & 0x0F) != 0);

    /// <summary>In an interrupt (or a PSID's play): its registers being written.</summary>
    private bool InInterrupt => _psidPlay ? !_playRunsOn && _cpu.PC != Idle : _interrupts > _cpu.Returns;

    private void RunTo(long until)
    {
        while (_cpu.Cycles < until && !_cpu.Jammed)
        {
            var now = _cpu.Cycles;
            if (now >= _nextEvent) Events(now);
            if (_nmi)
            {
                _nmi = false;
                _cpu.Interrupt(0xFFFA);
                _interrupts++;
                continue;
            }
            if (IrqLine && !_cpu.IrqMasked)
            {
                _cpu.Interrupt(0xFFFE);
                _interrupts++;
                continue;
            }
            var pc = _cpu.PC;
            if (_playPending && pc == Idle)
            {
                // the driver's call: play as an interrupt would call it, its return to waiting
                _playPending = false;
                _cpu.Jsr(_sid.Play, Idle);
                _cpu.P |= 0x04;
                _cpu.Cycles += 7;
                _playCalled = _cpu.Cycles;
                continue;
            }
            // waiting, or a loop that jumps to itself: on to whatever happens next
            if (pc == Idle || _cpu.Ram[pc] == 0x4C && _cpu.Ram[(pc + 1) & 0xFFFF] == (pc & 0xFF) && _cpu.Ram[(pc + 2) & 0xFFFF] == pc >> 8)
            {
                var next = Math.Min(until, _nextEvent);
                if (next > now || pc == Idle)
                {
                    _cpu.Cycles = Math.Max(next, now + 1);          // (nothing runs at $0000)
                    continue;
                }
            }
            _cpu.Step();
        }
    }

    /// <summary>What happens at cycle <paramref name="now"/>: the CIAs' timers, the raster line, a play due; and when next.</summary>
    private void Events(long now)
    {
        _cia1.Advance(now);
        _cia2.Advance(now);
        if (_rasterDue == long.MaxValue) _rasterDue = NextRaster(now);
        while (_rasterDue <= now)
        {
            _vicFlags |= 1;
            _rasterDue = NextRaster(_rasterDue + 1);
        }
        // a play that has not returned in half a second is the program now (its own loops its timing), as on
        // the C64, where it would run on in its interrupt
        if (_psidPlay && !_playRunsOn && _cpu.PC != Idle && now - _playCalled > Clock / 2 && _playCalled > 0)
        {
            _playRunsOn = true;
            _playPending = false;
            _missed = 0;
            _nextPlay = long.MaxValue;
        }
        while (_nextPlay <= now)
        {
            if (_playPending) _missed++;
            _playPending = true;
            _nextPlay += (long)_period;
        }
        _nextEvent = Math.Min(Math.Min(_cia1.Next, _cia2.Next), Math.Min(_nextPlay, (_vicEnabled & 1) != 0 ? _rasterDue : long.MaxValue));
    }

    private long NextRaster(long from)
    {
        var frame = (long)_cyclesPerLine * _lines;
        var at = from - from % frame + (long)(_rasterLine % _lines) * _cyclesPerLine;
        return at >= from ? at : at + frame;
    }

    private void NmiLine()
    {
        var line = _cia2.Irq;
        if (line && !_lastNmiLine) _nmi = true;                    // (an NMI is an edge)
        _lastNmiLine = line;
    }

    private int Raster() => (int)(_cpu.Cycles % ((long)_cyclesPerLine * _lines) / _cyclesPerLine);

    private byte ReadIo(int a)
    {
        var now = _cpu.Cycles;
        switch (a)
        {
            case 0xD011:                                           // the raster line's high bit
                return (byte)(_io[0x011] & 0x7F | (Raster() >> 1 & 0x80));
            case 0xD012:
                return (byte)Raster();
            case 0xD019:
                Events(now);
                return (byte)(_vicFlags | 0x70 | ((_vicFlags & _vicEnabled & 0x0F) != 0 ? 0x80 : 0));
            case 0xD01A:
                return (byte)(_vicEnabled | 0xF0);
            case 0xD41B:                                           // voice 3's oscillator, its top 8 bits
                return Osc3();
            case 0xD41C:                                           // voice 3's envelope, as the chip's is now
                Envelopes[2].ClockTo(now);
                return (byte)Envelopes[2].Level;
        }
        if (a is >= 0xDC00 and <= 0xDCFF)
        {
            var v = _cia1.Read(a & 15, now);
            if ((a & 15) == 0x0D) _nextEvent = now;
            return v;
        }
        if (a is >= 0xDD00 and <= 0xDDFF)
        {
            var v = _cia2.Read(a & 15, now);
            if ((a & 15) == 0x0D) NmiLine();
            return v;
        }
        if (a is >= 0xD400 and <= 0xD7FF) return 0;
        return _io[a & 0xFFF];
    }

    private void WriteIo(int a, byte v)
    {
        var now = _cpu.Cycles;
        _io[a & 0xFFF] = v;
        if (a is >= 0xD400 and <= 0xD7FF)
        {
            var r = a & 0x1F;
            if (r < 21 && r % 7 >= 4) Envelopes[r / 7].Write(r % 7, v, now);
            if (r == 0x18) VolumeWrites.Add((now, v));
            if (r < Sid.Length) Sid[r] = v;
            return;
        }
        switch (a)
        {
            case 0xD011:
                _rasterLine = _rasterLine & 0xFF | (v & 0x80) << 1;
                _rasterDue = long.MaxValue;
                break;
            case 0xD012:
                _rasterLine = _rasterLine & 0x100 | v;
                _rasterDue = long.MaxValue;
                break;
            case 0xD019: _vicFlags &= (byte)~v; break;             // (1s written: acknowledged)
            case 0xD01A: _vicEnabled = (byte)(v & 0x0F); break;
        }
        if (a is >= 0xDC00 and <= 0xDCFF) _cia1.Write(a & 15, v, now);
        else if (a is >= 0xDD00 and <= 0xDDFF)
        {
            _cia2.Write(a & 15, v, now);
            NmiLine();
        }
        _nextEvent = now;                                          // (what happens next may have changed)
    }

    private byte Osc3()
    {
        var freq = Sid[14] | Sid[15] << 8;
        var acc = (int)((long)freq * _cpu.Cycles & 0xFFFFFF);
        var wave = Sid[18] >> 4;
        if ((wave & 8) != 0)
        {
            for (var k = 0; k < 8; k++) _lfsr = (_lfsr << 1 | ((_lfsr >> 22 ^ _lfsr >> 17) & 1)) & 0x7FFFFF;
            return (byte)_lfsr;
        }
        if ((wave & 2) != 0) return (byte)(acc >> 16);
        if ((wave & 1) != 0) return (byte)((acc & 0x800000) != 0 ? ~(acc >> 15) : acc >> 15);
        if ((wave & 4) != 0) return (byte)((acc >> 12) >= (Sid[16] | (Sid[17] & 15) << 8) ? 0xFF : 0);
        return 0;
    }

    /// <summary>
    /// A 6526 CIA, as much of it as music uses: its two timers (counting the clock, or B timer A's
    /// underflows; going round, or once), their interrupt flags and mask; the ports read as nothing pressed.
    /// </summary>
    private sealed class Cia(Action changed)
    {
        public int LatchA = 0xFFFF, LatchB = 0xFFFF;
        private byte _cra, _crb, _mask, _flags;
        private int _countA = 0xFFFF, _countB = 0xFFFF;
        private long _dueA = long.MaxValue, _dueB = long.MaxValue;

        public bool Irq => (_flags & _mask & 0x1F) != 0;
        public bool TimerAInterrupts => (_cra & 1) != 0 && (_mask & 1) != 0;
        public long Next => Math.Min(_dueA, _dueB);

        private bool RunsA => (_cra & 1) != 0 && (_cra & 0x20) == 0;
        private bool RunsB => (_crb & 1) != 0 && (_crb & 0x60) == 0;
        private bool BCountsA => (_crb & 1) != 0 && (_crb & 0x60) == 0x40;

        public void Advance(long now)
        {
            var before = Irq;
            while (_dueA <= now)
            {
                _flags |= 1;
                if (BCountsA && --_countB < 0)
                {
                    _flags |= 2;
                    _countB = LatchB;
                    if ((_crb & 8) != 0) _crb &= 0xFE;
                }
                if ((_cra & 8) != 0)
                {
                    _cra &= 0xFE;                                    // once: stopped, its latch loaded
                    _countA = LatchA;
                    _dueA = long.MaxValue;
                }
                else _dueA += LatchA + 1;
            }
            while (_dueB <= now)
            {
                _flags |= 2;
                if ((_crb & 8) != 0)
                {
                    _crb &= 0xFE;
                    _countB = LatchB;
                    _dueB = long.MaxValue;
                }
                else _dueB += LatchB + 1;
            }
            if (Irq != before) changed();
        }

        private int CountA(long now) => RunsA ? (int)Math.Clamp(_dueA - now - 1, 0, 0xFFFF) : _countA;
        private int CountB(long now) => RunsB ? (int)Math.Clamp(_dueB - now - 1, 0, 0xFFFF) : _countB;

        public byte Read(int r, long now)
        {
            Advance(now);
            switch (r)
            {
                case 0x04: return (byte)CountA(now);
                case 0x05: return (byte)(CountA(now) >> 8);
                case 0x06: return (byte)CountB(now);
                case 0x07: return (byte)(CountB(now) >> 8);
                case 0x0D:
                    var v = (byte)(_flags | (Irq ? 0x80 : 0));
                    var was = Irq;
                    _flags = 0;                                        // read: acknowledged
                    if (was) changed();
                    return v;
                case 0x0E: return (byte)(_cra & 0xEF);
                case 0x0F: return (byte)(_crb & 0xEF);
                default: return 0xFF;                                  // (the ports: nothing pressed)
            }
        }

        public void Write(int r, byte v, long now)
        {
            Advance(now);
            var before = Irq;
            switch (r)
            {
                case 0x04: LatchA = LatchA & 0xFF00 | v; break;
                case 0x05:
                    LatchA = LatchA & 0xFF | v << 8;
                    if (!RunsA) _countA = LatchA;                      // a stopped timer takes it at once
                    break;
                case 0x06: LatchB = LatchB & 0xFF00 | v; break;
                case 0x07:
                    LatchB = LatchB & 0xFF | v << 8;
                    if (!RunsB) _countB = LatchB;
                    break;
                case 0x0D:
                    if ((v & 0x80) != 0) _mask |= (byte)(v & 0x1F);
                    else _mask &= (byte)~(v & 0x1F);
                    break;
                case 0x0E:
                {
                    var count = CountA(now);
                    var ran = RunsA;
                    _cra = (byte)(v & 0xEF);
                    if ((v & 0x10) != 0) count = LatchA;              // forced to its latch
                    _countA = count;
                    _dueA = RunsA ? now + count + 1 : long.MaxValue;
                    if (!RunsA && ran) _countA = count;
                    break;
                }
                case 0x0F:
                {
                    var count = CountB(now);
                    _crb = (byte)(v & 0xEF);
                    if ((v & 0x10) != 0) count = LatchB;
                    _countB = count;
                    _dueB = RunsB ? now + count + 1 : long.MaxValue;
                    break;
                }
            }
            if (Irq != before) changed();
        }
    }
}
