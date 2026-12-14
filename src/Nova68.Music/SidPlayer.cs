namespace Nova68.Music;

/// <summary>
/// A SID song's own player run on a 6502 in as much of a C64 as such players use: the SID's
/// registers (written, and voice 3's oscillator and envelope read), the first CIA's timer A, the
/// VIC's raster line, and the kernal's interrupt routines as small stubs. Each frame its play
/// routine is called (or its interrupt, for a song that sets its own), and the SID's registers are
/// what it left there. Each voice's envelope is followed as the chip makes it (<see cref="SidEnvelope"/>),
/// in the C64's time: the frames a frame's cycles apart, the writes at their cycle in the frame.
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

    private long _base, _frameTime, _cpuAtFrame;
    private int _frames;

    /// <summary>The C64's time now, in its cycles: the frame's start and the cycles played into it.</summary>
    private long Now => _frameTime + (_cpu.Cycles - _cpuAtFrame);

    public double Clock { get; }
    /// <summary>Its frames a second: once a screen (50 or 60), or the CIA timer's rate.</summary>
    public double Rate { get; private set; }

    private int _timerLatch = 0x4025;                              // the kernal's: 60 Hz on a PAL machine
    private bool _timerIrq = true, _rasterIrq;
    private int _lfsr = 0x7FFFF8;
    private readonly bool _jsr;

    private const int KernalIrq = 0xFF48, IrqEnd = 0xEA81;

    public SidPlayer(SidFile sid, int song)
    {
        _sid = sid;
        Clock = sid.Ntsc ? NtscClock : PalClock;
        var ram = _cpu.Ram;
        var end = Math.Min(0x10000, sid.Load + sid.Data.Length);
        sid.Data.AsSpan(0, end - sid.Load).CopyTo(ram.AsSpan(sid.Load));
        bool Free(int at, int length) => at + length <= sid.Load || at >= end;
        void Put(int at, params byte[] code) { if (Free(at, code.Length)) code.CopyTo(ram, at); }
        // The kernal's interrupt: its entry (A, X and Y saved, then the vector at $0314), its end, NMI's
        Put(KernalIrq, 0x48, 0x8A, 0x48, 0x98, 0x48, 0x6C, 0x14, 0x03);
        Put(0xEA31, 0x4C, 0x81, 0xEA);
        Put(IrqEnd, 0x68, 0xA8, 0x68, 0xAA, 0x68, 0x40);
        Put(0xFEBC, 0x68, 0xA8, 0x68, 0xAA, 0x68, 0x40);
        Put(0xFE47, 0x40);
        Put(0xFFFA, 0x47, 0xFE, 0x48, 0xFF, 0x48, 0xFF);
        Put(0x0314, 0x31, 0xEA);
        Put(0x0318, 0x47, 0xFE);
        ram[0] = 0x2F;
        ram[1] = 0x37;
        _cpu.ReadIo = ReadIo;
        _cpu.WriteIo = WriteIo;

        _cpu.Call(sid.Init, (byte)(song - 1), 2_000_000);
        _base = _frameTime = _cpu.Cycles;
        _cpuAtFrame = _cpu.Cycles;
        _jsr = sid.Play != 0 && !sid.Rsid;
        var screen = sid.Ntsc ? 59.826 : 50.125;
        if (_jsr)
            Rate = sid.ByTimer(song) ? Clock / (_timerLatch + 1) : screen;
        else
            Rate = _timerIrq && !_rasterIrq ? Clock / (_timerLatch + 1) : screen;
        Rate = Math.Clamp(Rate, 10, 1000);
    }

    /// <summary>A play routine's cycles at most: two frames' (it takes a small part of one).</summary>
    public const int MostCycles = 40_000;

    /// <summary>One frame: the play routine (or the interrupt) run; Sid and the gates as it left them → whether it returned.</summary>
    public bool PlayFrame()
    {
        var period = Clock / Rate;
        _frameTime = _base + (long)Math.Round(_frames * period);
        _cpuAtFrame = _cpu.Cycles;
        _frames++;
        var s = _cpu.S;
        bool done;
        if (_jsr)
            done = _cpu.Call(_sid.Play, 0, MostCycles);
        else
        {
            // an interrupt: through the kernal's entry when the kernal is there, otherwise the program's own vector
            var vector = (_cpu.Ram[1] & 2) != 0 ? KernalIrq : _cpu.Ram[0xFFFE] | _cpu.Ram[0xFFFF] << 8;
            done = _cpu.Call(vector, _cpu.A, MostCycles, interrupt: true);
        }
        if (!done) _cpu.S = s;                                     // (it ran away: its stack as it was)
        // the envelopes on to the middle of the frame: what starts or ends by then is this frame's, the rest the next's
        foreach (var e in Envelopes) e.ClockTo(_frameTime + (long)(period / 2));
        return done;
    }

    private byte ReadIo(int a)
    {
        switch (a)
        {
            case 0xD011:                                           // the raster line's high bit
                return (byte)(_io[0x011] & 0x7F | (Raster() >> 1 & 0x80));
            case 0xD012:
                return (byte)Raster();
            case 0xD019:
                return 0x81;
            case 0xD41B:                                           // voice 3's oscillator, its top 8 bits
                return Osc3();
            case 0xD41C:                                           // voice 3's envelope, as the chip's is now
                Envelopes[2].ClockTo(Now);
                return (byte)Envelopes[2].Level;
            case 0xDC04: return (byte)TimerCount();
            case 0xDC05: return (byte)(TimerCount() >> 8);
            case 0xDC0D: return 0x81;                              // (timer A's interrupt, read in its handler)
            case 0xDC00:
            case 0xDC01: return 0xFF;                              // no keys, no joystick
        }
        if (a is >= 0xD400 and <= 0xD7FF) return 0;
        return _io[a & 0xFFF];
    }

    private void WriteIo(int a, byte v)
    {
        _io[a & 0xFFF] = v;
        if (a is >= 0xD400 and <= 0xD41F)
        {
            var r = a & 0x1F;
            if (r < 21 && r % 7 >= 4) Envelopes[r / 7].Write(r % 7, v, Now);
            Sid[r] = v;
            return;
        }
        switch (a)
        {
            case 0xDC04: _timerLatch = _timerLatch & 0xFF00 | v; break;
            case 0xDC05: _timerLatch = _timerLatch & 0xFF | v << 8; break;
            case 0xDC0D:                                           // the interrupts it may give: bit 7 sets or clears
                if ((v & 1) != 0) _timerIrq = (v & 0x80) != 0;
                break;
            case 0xD01A: _rasterIrq = (v & 1) != 0; break;
        }
    }

    private int Raster() => (int)(_cpu.Cycles % (63 * 312) / 63);

    private int TimerCount() => _timerLatch - (int)(_cpu.Cycles % (_timerLatch + 1));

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
}
