namespace Nova68.Music;

/// <summary>
/// The Atari ST's MFP, the 68901, as much of it as ST music uses: its four timers (A–D, counting down at
/// 2.4576 MHz over a pre-divider, an interrupt each time they reach 0), and the interrupts they give: each
/// enabled, pending, masked and in service as the chip has them, on level 6 with a vector of its own (the
/// vector register's upper four bits and the channel). Its registers are the odd bytes from $FFFA01. Time
/// is the CPU's cycles; the timers' event and pulse modes, its ports and its serial line are not there.
/// </summary>
public sealed class Mfp68901
{
    public const double Clock = 2_457_600;
    private static readonly int[] PreDivide = [0, 4, 10, 16, 50, 64, 100, 200];
    /// <summary>The timers' interrupt channels: A 13, B 8, C 5, D 4.</summary>
    private static readonly int[] Channel = [13, 8, 5, 4];

    private readonly double _cpuPerTick;            // the CPU's cycles to a tick of the MFP's clock
    private readonly byte[] _regs = new byte[24];   // (the odd addresses, $FFFA01 + 2n)
    private int _ier, _ipr, _isr, _imr;              // channels 15–8 in the upper byte (the "A" registers)
    private readonly int[] _data = new int[4];       // what a timer starts again from (0: 256)
    private readonly int[] _counter = new int[4];    // a stopped timer's count
    private readonly double[] _due = new double[4];  // a running timer's next 0, in the CPU's cycles
    private double _now;

    public Mfp68901(double cpuClock)
    {
        _cpuPerTick = cpuClock / Clock;
        _regs[11] = 0x48;                            // VR as TOS leaves it: vectors from $40, in service until cleared
        for (var t = 0; t < 4; t++) _data[t] = _counter[t] = 256;
    }

    private int Mode(int t) => t switch
    {
        0 => _regs[12] & 15,                         // TACR
        1 => _regs[13] & 15,                         // TBCR
        2 => _regs[14] >> 4 & 7,                     // TCDCR: C in bits 4–6 …
        _ => _regs[14] & 7,                          // … D in 0–2
    };

    /// <summary>Whether timer <paramref name="t"/> counts down (the delay mode, 1–7: its pre-divider).</summary>
    private bool Running(int t) => Mode(t) is >= 1 and <= 7;

    /// <summary>
    /// An event on timer A's input (on the STE: the DMA sound's frame ends): in the event mode (8) it
    /// counts down, at 0 asking for its interrupt and starting again from its data.
    /// </summary>
    public void TimerAEvent(double now)
    {
        if (Mode(0) != 8) return;
        Advance(now);
        if (--_counter[0] > 0) return;
        _counter[0] = _data[0];
        var bit = 1 << Channel[0];
        if ((_ier & bit) != 0) _ipr |= bit;
    }

    private double Period(int t) => PreDivide[Mode(t)] * (double)_data[t] * _cpuPerTick;

    /// <summary>When the next timer reaches 0 (the CPU's cycles), or never.</summary>
    public double NextEvent
    {
        get
        {
            var next = double.MaxValue;
            for (var t = 0; t < 4; t++)
                if (Running(t)) next = Math.Min(next, _due[t]);
            return next;
        }
    }

    /// <summary>On to cycle <paramref name="now"/>: the timers that reach 0 on the way ask for their interrupts.</summary>
    public void Advance(double now)
    {
        for (var t = 0; t < 4; t++)
        {
            if (!Running(t)) continue;
            while (_due[t] <= now)
            {
                _due[t] += Math.Max(Period(t), 1);
                var bit = 1 << Channel[t];
                if ((_ier & bit) != 0) _ipr |= bit;
            }
        }
        _now = now;
    }

    /// <summary>The highest channel asking to be served: pending, unmasked, above any in service; −1 none.</summary>
    private int Asking()
    {
        var want = _ipr & _imr;
        for (var c = 15; c >= 0; c--)
        {
            if ((_isr & 1 << c) != 0) return -1;     // one in service holds back those below it
            if ((want & 1 << c) != 0) return c;
        }
        return -1;
    }

    /// <summary>Whether it asks for an interrupt (level 6).</summary>
    public bool Irq => Asking() >= 0;

    /// <summary>The CPU takes the interrupt → its vector (in service from now, as VR's S bit says), or −1 (none: spurious).</summary>
    public int Acknowledge()
    {
        var c = Asking();
        if (c < 0) return -1;
        _ipr &= ~(1 << c);
        if ((_regs[11] & 8) != 0) _isr |= 1 << c;
        return (_regs[11] & 0xF0) | c;
    }

    /// <summary>A register at its odd address in $FFFA01–$FFFA2F (from $FFFA00), the CPU at cycle <paramref name="now"/>.</summary>
    public byte Read(int offset, double now)
    {
        if ((offset & 1) == 0 || offset > 0x2F) return 0xFF;
        Advance(now);
        var r = offset >> 1;
        return r switch
        {
            0 => 0xFF,                               // GPIP: nothing waiting, a colour monitor
            3 => (byte)(_ier >> 8), 4 => (byte)_ier,
            5 => (byte)(_ipr >> 8), 6 => (byte)_ipr,
            7 => (byte)(_isr >> 8), 8 => (byte)_isr,
            9 => (byte)(_imr >> 8), 10 => (byte)_imr,
            >= 15 and <= 18 => (byte)Count(r - 15),
            _ => _regs[r],
        };
    }

    /// <summary>Timer <paramref name="t"/>'s count now (256 read as 0).</summary>
    private int Count(int t)
    {
        if (!Running(t)) return _counter[t] & 0xFF;
        var ticks = (_due[t] - _now) / (PreDivide[Mode(t)] * _cpuPerTick);
        return (int)Math.Clamp(Math.Ceiling(ticks), 1, 256) & 0xFF;
    }

    public void Write(int offset, byte value, double now)
    {
        if ((offset & 1) == 0 || offset > 0x2F) return;
        Advance(now);
        var r = offset >> 1;
        var running = new bool[4];
        var counts = new int[4];
        for (var t = 0; t < 4; t++)
        {
            running[t] = Running(t);
            counts[t] = Count(t);
        }
        switch (r)
        {
            case 3: _ier = value << 8 | _ier & 0xFF; _ipr &= _ier; break;   // disabled: no longer pending
            case 4: _ier = _ier & 0xFF00 | value; _ipr &= _ier; break;
            case 5: _ipr &= value << 8 | 0xFF; break;                       // 0s written clear
            case 6: _ipr &= 0xFF00 | value; break;
            case 7: _isr &= value << 8 | 0xFF; break;                       // the end of an interrupt
            case 8: _isr &= 0xFF00 | value; break;
            case 9: _imr = value << 8 | _imr & 0xFF; break;
            case 10: _imr = _imr & 0xFF00 | value; break;
            case >= 15 and <= 18:
                var t = r - 15;
                _data[t] = value == 0 ? 256 : value;
                if (!running[t]) _counter[t] = _data[t];   // a stopped timer takes it at once
                _regs[r] = value;
                break;
            default:
                if (r < _regs.Length) _regs[r] = value;
                break;
        }
        // a timer started from its count, a stopped one keeping it
        for (var t = 0; t < 4; t++)
        {
            var runs = Running(t);
            if (runs && !running[t]) _due[t] = now + PreDivide[Mode(t)] * (double)_counter[t] * _cpuPerTick;
            else if (!runs && running[t]) _counter[t] = counts[t] == 0 ? 256 : counts[t];
        }
    }

    /// <summary>Where channel <paramref name="channel"/>'s vector is in memory (as the vector register says).</summary>
    public int VectorOf(int channel) => ((_regs[11] & 0xF0) | channel) * 4;

    /// <summary>A timer's channel (for Xbtimer, Mfpint, Jenabint …).</summary>
    public static int TimerChannel(int t) => Channel[t & 3];

    /// <summary>An interrupt channel enabled and unmasked (Jenabint), or disabled and masked (Jdisint).</summary>
    public void Enable(int channel, bool on, double now)
    {
        Advance(now);
        var bit = 1 << (channel & 15);
        if (on) { _ier |= bit; _imr |= bit; }
        else { _ier &= ~bit; _imr &= ~bit; _ipr &= ~bit; }
    }

    /// <summary>Timer <paramref name="t"/> set as Xbtimer does: stopped, its data, its control.</summary>
    public void SetTimer(int t, int control, int data, double now)
    {
        int Ctrl(int v) => t switch { 0 => 0x19, 1 => 0x1B, _ => 0x1D };
        if (t >= 2)
        {
            var other = t == 2 ? _regs[14] & 7 : _regs[14] & 0x70;
            Write(0x1D, (byte)(t == 2 ? other : other), now);          // stopped
            Write(0x1F + t * 2, (byte)data, now);
            Write(0x1D, (byte)(t == 2 ? other | (control & 7) << 4 : other | control & 7), now);
        }
        else
        {
            Write(Ctrl(t), 0, now);
            Write(0x1F + t * 2, (byte)data, now);
            Write(Ctrl(t), (byte)control, now);
        }
    }
}
