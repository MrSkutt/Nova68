using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using Nova68.Core;

namespace Nova68.Music;

/// <summary>
/// An SNDH song played as the Atari ST played it, a sound the host makes (an "N68P" for HOST_SONG): its
/// own code on a 68000 of its own (a second Musashi, native/st68), in as much of an ST as such music
/// uses. 4 MB of RAM with its 24-bit addresses, the YM2149 at $FF8800 (the same chip as Nova's,
/// <see cref="Ym2149"/>), the MFP's timers and their interrupts (<see cref="Mfp68901"/>: SID voices and
/// digidrums made with them), a VBL 50 times a second, and of TOS what such players call: Super,
/// Supexec, Giaccess, Xbtimer, Mfpint, Jenabint, Jdisint and Setexc. It is an STE (its cookies say so):
/// its DMA sound plays 8-bit samples from RAM at $FF8900 (mono or stereo, 6–50 kHz, a frame looped or
/// not, each frame's end counted by timer A in its event mode), and the Microwire sets the volumes and
/// how the YM is mixed in. Init is called with the tune, then play at the song's rate; what the YM and
/// the DMA put out is what is heard, at the sound chip's rate.
/// </summary>
public sealed unsafe partial class SndhSound : ISoundSource, ISoundTunes
{
    public const double CpuClock = 8_010_613;                  // a PAL ST's 68000
    public const double DefaultSeconds = 180;
    private const int RamSize = 4 << 20;
    private const int Rate48 = Audio.DefaultSampleRate;
    // Where things are in its RAM: the host's few routines and an OS header at its very top,
    // above the screen and _memtop (players take what TOS says is free, from _membot, and clear it, and
    // use the vectors' unused places too)
    private const uint Top = 0x3FFF00;
    private const uint Idle = Top, RteStub = Top + 6, PlayStub = Top + 8, Trap1 = Top + 0x18, Trap13 = Top + 0x26,
        Trap14 = Top + 0x34, Jam = Top + 0x52, TimerC = Top + 0x58, OsHeader = Top + 0x80, Screen = 0x3F8000;
    /// <summary>The cookie jar low in memory, as TOS has it: players read its pointer ($5A0) as a word.</summary>
    private const uint CookieJar = 0x600;
    private const uint StackTop = 0x1FFF0, UserStack = 0x1E000, CodeAt = 0x20000;
    private const uint HostPort = 0xFFFB00;                     // (nothing of the ST's there: GEMDOS, BIOS and XBIOS asked at +0, +4 and +8)

    private readonly SndhFile _sndh;
    private readonly int _tune;
    private readonly byte[] _ram = GC.AllocateArray<byte>(RamSize, pinned: true);
    private readonly byte[] _context;
    private readonly Ym2149 _ym;
    private Mfp68901 _mfp = new(CpuClock);
    private int _ymSelect;
    private uint _hostResult;
    private double _now, _nextPlay, _nextVbl;
    private bool _nmi, _vbl, _jammed;
    private long _frame;
    private uint _heap;
    // The STE's DMA sound: its registers, the frame playing and where it is; the Microwire's volumes
    private readonly byte[] _dma = new byte[0x40];
    private uint _dmaStart, _dmaEnd, _dmaAt;
    private double _dmaStep;
    private int _mwData, _mwMask;
    private double _mwShifted;                                  // (when the Microwire's shift began)
    private double _mwMaster, _mwLeft, _mwRight, _ymMix;
    private static readonly int[] DmaRates = [6258, 12517, 25033, 50066];

    private static SndhSound? s_current;
    private static readonly Lock s_lock = new();
    private static bool s_ready;

    public int Rate => Rate48;
    public long Frames { get; }
    public int Tune => _tune;
    public int Tunes => _sndh.Tunes;

    /// <summary>Tune <paramref name="tune"/> of the song (from 1; 0 or one it does not have: its own first).</summary>
    public SndhSound(SndhFile sndh, int tune = 0)
    {
        _sndh = sndh;
        _tune = tune >= 1 && tune <= sndh.Tunes ? tune : sndh.StartTune;
        Frames = (long)(sndh.SecondsOf(_tune, DefaultSeconds) * Rate48);
        _ym = new Ym2149(_ram, Rate48);
        lock (s_lock)
        {
            if (!s_ready)
            {
                Native.st68_init();
                s_ready = true;
            }
            // its CPU as a 68000 (what Musashi keeps of its kind is in the context too)
            _context = new byte[Native.st68_context_size()];
            fixed (byte* c = _context)
                Native.st68_get_context(c);
        }
        Rewind();
    }

    public void Dispose() { }

    /// <summary>From the start: the ST as it was switched on, the song put in it and its tune started.</summary>
    public void Rewind()
    {
        Array.Clear(_ram);
        _ym.Reset();
        _ym.Write(Ym2149.VolumeReg, 70 << 16);                  // (room left: an ST's music is loud, its digis on all three)
        _mfp = new Mfp68901(CpuClock);
        _mfp.Write(0x23, 192, 0);                               // TOS's timer C: 2 457 600 / 64 / 192 = 200 Hz
        _mfp.Write(0x1D, 0x50, 0);
        _mfp.Write(0x09, 0x20, 0);                              // its interrupt enabled and unmasked
        _mfp.Write(0x15, 0x20, 0);
        _ymSelect = 0;
        _now = 0;
        _frame = 0;
        _nmi = _vbl = _jammed = false;
        Array.Clear(_dma);
        _dmaStart = _dmaEnd = _dmaAt = 0;
        _dmaStep = 0;
        _mwData = 0;
        _mwMask = 0x07FF;
        _mwShifted = -1000;
        _mwMaster = _mwLeft = _mwRight = _ymMix = 1;
        var code = _sndh.Code;
        code.AsSpan(0, Math.Min(code.Length, RamSize - (int)CodeAt - 16)).CopyTo(_ram.AsSpan((int)CodeAt));

        // The vectors: a stray exception stops it for good (a bus error, an illegal instruction …), the
        // VBL and the rest return, NMI calls play, the traps go to TOS's few calls below
        for (uint v = 2; v < 256; v++) Long(v * 4, RteStub);
        for (uint v = 2; v <= 11; v++) Long(v * 4, Jam);
        Long(0x7C, PlayStub);
        Long(0x84, Trap1);
        Long(0xB4, Trap13);
        Long(0xB8, Trap14);
        // TOS's variables a player may read: its memory (4 MB, the screen at its top, free from after the
        // song), the VBLs, its OS header (TOS 2.06, an STE's) and the cookie jar (an STE with its DMA sound)
        var free = (CodeAt + (uint)code.Length + 0xFFF) & ~0xFFFu;
        _heap = free;
        Long(0x42E, RamSize);                                   // phystop
        Long(0x432, free);                                      // _membot
        Long(0x436, Screen);                                    // _memtop
        Long(0x44E, Screen);                                    // _v_bas_ad
        Word(0x454, 1);                                         // nvbls
        Long(0x4F2, OsHeader);                                  // _sysbase
        Long(0x5A0, CookieJar);
        Code(OsHeader, 0x6000, 0x0206);                         // os_entry, os_version
        Long(OsHeader + 4, 0xE00000); Long(OsHeader + 8, 0xE00000); Long(OsHeader + 12, 0);
        Long(CookieJar, 0x5F4D4348); Long(CookieJar + 4, 0x00010000);       // _MCH
        Long(CookieJar + 8, 0x5F534E44); Long(CookieJar + 12, 3);           // _SND: the YM and 8-bit DMA
        Long(CookieJar + 16, 0); Long(CookieJar + 20, 4);

        // idle: stop #$2300, bra idle. rte. play: movem.l d0-a6,-(sp), jsr play, movem.l (sp)+,d0-a6, rte
        Code(Idle, 0x4E72, 0x2300, 0x60FA, 0x4E73);
        Code(PlayStub, 0x48E7, 0xFFFE, 0x4EB9);
        Long(PlayStub + 6, CodeAt + 8);
        Code(PlayStub + 10, 0x4CDF, 0x7FFF, 0x4E73);
        // GEMDOS, BIOS and XBIOS: asked of the host through its port (move.l sp,port; move.l port,d0; rte),
        // but Supexec, which calls its routine here
        Code(Trap1, 0x23CF, 0x00FF, 0xFB00, 0x2039, 0x00FF, 0xFB00, 0x4E73);
        Code(Trap13, 0x23CF, 0x00FF, 0xFB04, 0x2039, 0x00FF, 0xFB00, 0x4E73);
        Code(Trap14, 0x0C6F, 0x0026, 0x0006, 0x6608, 0x206F, 0x0008, 0x4E90, 0x4E73,
             0x23CF, 0x00FF, 0xFB08, 0x2039, 0x00FF, 0xFB00, 0x4E73);
        Code(Jam, 0x4E72, 0x2700, 0x60FA);                      // stop #$2700, for good
        // TOS's 200 Hz: timer C (÷64, 192) counting _hz_200, its interrupt ended in ISRB
        Code(TimerC, 0x52B8, 0x04BA, 0x08B8, 0x0005, 0xFA11, 0x4E73);
        Long(0x114, TimerC);

        lock (s_lock)
        {
            Enter();
            Native.st68_reset(StackTop, CodeAt);
            Native.st68_set_reg(RegUsp, UserStack);
            Native.st68_set_reg(RegSr, 0x2300);
            // init: D0 the tune, its return to idle
            var sp = StackTop - 4;
            Long(sp, Idle);
            Native.st68_set_reg(RegSp, sp);
            Native.st68_set_reg(RegD0, (uint)_tune);
            Native.st68_set_irq(0);
            // init, while the ST runs on as it does (its VBL, TOS's 200 Hz timer: a player may count them)
            _nextVbl = CpuClock / 50;
            _nextPlay = double.MaxValue;
            for (var run = 0; run < 400 && !IsIdle && !_jammed; run++)   // (at most 5 seconds of the ST's)
                RunUntil(_now + 100_000);
            Leave();
        }
        _nextPlay = _now;
    }

    private const int RegD0 = 0, RegPc = 16, RegSr = 17, RegSp = 18, RegUsp = 19;

    private bool IsIdle
    {
        get
        {
            var pc = Native.st68_get_reg(RegPc) & 0xFFFFFF;
            return pc is Idle or Idle + 4;
        }
    }

    /// <summary>The ST's next frames of sound, stereo, into <paramref name="stereo"/>.</summary>
    public int Read(short[] stereo, int frames)
    {
        var n = (int)Math.Min(frames, Frames - _frame);
        if (n <= 0) return 0;
        var perSample = CpuClock / Rate48;
        var playEvery = CpuClock / _sndh.Rate;
        lock (s_lock)
        {
            Enter();
            for (var i = 0; i < n; i++)
            {
                var until = _now + perSample;
                RunUntil(until, playEvery);
                if (_jammed) _now = until;
                _ym.Next(out var left, out var right);
                left *= _ymMix;
                right *= _ymMix;
                if ((_dma[1] & 1) != 0) Dma(ref left, ref right);
                left *= _mwMaster * _mwLeft;
                right *= _mwMaster * _mwRight;
                stereo[i * 2] = (short)Math.Clamp(Math.Round(left * 32767), short.MinValue, short.MaxValue);
                stereo[i * 2 + 1] = (short)Math.Clamp(Math.Round(right * 32767), short.MinValue, short.MaxValue);
            }
            Leave();
        }
        _frame += n;
        return n;
    }

    /// <summary>
    /// The ST on to cycle <paramref name="until"/>: its VBL, the MFP's timers and their interrupts, and
    /// play when it is due (every <paramref name="playEvery"/> cycles; 0: not yet) and the ST is idle.
    /// </summary>
    private void RunUntil(double until, double playEvery = 0)
    {
        while (_now < until && !_jammed)
        {
            // play when it is due and the ST is idle (never in the middle of an interrupt)
            if (playEvery > 0 && _now >= _nextPlay && !_nmi && IsIdle)
            {
                _nmi = true;
                _nextPlay += playEvery;
                if (_nextPlay < _now) _nextPlay = _now + playEvery;
                Line();
            }
            if (_now >= _nextVbl)
            {
                _vbl = true;
                _nextVbl += CpuClock / 50;
                Long(0x462, Long(0x462) + 1);                       // _vbclock and _frclock, as TOS counts them
                Long(0x466, Long(0x466) + 1);
                Line();
            }
            var next = Math.Min(until, Math.Min(_mfp.NextEvent, Math.Min(_nextVbl, playEvery > 0 && _nextPlay > _now ? _nextPlay : until)));
            Run(Math.Max(1, (int)Math.Ceiling(next - _now)));
            _mfp.Advance(_now);
            Line();
        }
    }

    private void Run(int cycles)
    {
        var ran = Native.st68_run(cycles);
        _now += Math.Max(ran, cycles);
        if ((Native.st68_get_reg(RegPc) & 0xFFFFFF) == Jam + 4) _jammed = true;   // it went astray: silent from here
    }

    /// <summary>The interrupt line: NMI (play) above the MFP's 6 above the VBL's 4.</summary>
    private void Line() => Native.st68_set_irq(_nmi ? 7u : _mfp.Irq ? 6u : _vbl ? 4u : 0u);

    private void Enter()
    {
        s_current = this;
        fixed (byte* ram = _ram)
            Native.st68_attach(ram, RamSize, &OnRead, &OnWrite, &OnAck);
        fixed (byte* c = _context)
            Native.st68_set_context(c);
    }

    private void Leave()
    {
        fixed (byte* c = _context)
            Native.st68_get_context(c);
        s_current = null;
    }

    // ── The ST's I/O ─────────────────────────────────────────────────

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static uint OnRead(uint address, int size) => s_current?.IoRead(address, size) ?? 0;

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static void OnWrite(uint address, uint value, int size) => s_current?.IoWrite(address, value, size);

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static int OnAck(int level) => s_current?.Acknowledge(level) ?? -1;

    // ── The STE's DMA sound and Microwire ─────────────────────────────

    /// <summary>The DMA's sample now into the sound, and on: at a frame's end timer A counts it, and the frame starts again (looped) or the DMA stops.</summary>
    private void Dma(ref double left, ref double right)
    {
        var mono = (_dma[0x21] & 0x80) != 0;
        if (_dmaAt + (mono ? 1u : 2u) <= RamSize)
        {
            var l = (sbyte)_ram[_dmaAt] / 128.0;
            var r = mono ? l : (sbyte)_ram[_dmaAt + 1] / 128.0;
            left += l * 0.35;
            right += r * 0.35;
        }
        _dmaStep += DmaRates[_dma[0x21] & 3] / (double)Rate48;
        while (_dmaStep >= 1)
        {
            _dmaStep -= 1;
            _dmaAt += mono ? 1u : 2u;
            if (_dmaAt < _dmaEnd) continue;
            _mfp.TimerAEvent(_now);
            Line();
            if ((_dma[1] & 2) != 0) DmaFrame();
            else
            {
                _dma[1] &= 0xFE;                                    // played once: stopped
                break;
            }
        }
    }

    /// <summary>A frame starts: its start and end as the registers say now.</summary>
    private void DmaFrame()
    {
        _dmaStart = (uint)(_dma[3] << 16 | _dma[5] << 8 | _dma[7] & 0xFE);
        _dmaEnd = (uint)(_dma[0x0F] << 16 | _dma[0x11] << 8 | _dma[0x13] & 0xFE);
        _dmaAt = _dmaStart;
        if (_dmaEnd <= _dmaStart) _dmaEnd = _dmaStart + 2;
    }

    private byte DmaRead(int r) => r switch
    {
        0x09 => (byte)(_dmaAt >> 16), 0x0B => (byte)(_dmaAt >> 8), 0x0D => (byte)_dmaAt,
        0x22 => (byte)(_mwData >> 8), 0x23 => (byte)_mwData,
        0x24 => (byte)(MicrowireMask() >> 8), 0x25 => (byte)MicrowireMask(),
        _ => _dma[r],
    };

    /// <summary>The mask as it reads: turning round a bit a µs while its 16 bits are shifted out (players wait for that), then as it was.</summary>
    private int MicrowireMask()
    {
        var bits = (int)((_now + Native.st68_cycles_run() - _mwShifted) / 8);
        if (bits < 0 || bits >= 16) return _mwMask;
        var n = bits + 1;
        return (_mwMask << n | _mwMask >> (16 - n)) & 0xFFFF;
    }

    private void DmaWrite(int r, byte v)
    {
        switch (r)
        {
            case 0x01:
                var was = _dma[1] & 1;
                _dma[1] = (byte)(v & 3);
                if (was == 0 && (v & 1) != 0)
                {
                    DmaFrame();
                    _dmaStep = 0;
                }
                return;
            case 0x22: _mwData = v << 8 | _mwData & 0xFF; return;
            case 0x23:
                _mwData = _mwData & 0xFF00 | v;
                _mwShifted = _now + Native.st68_cycles_run();
                Microwire();
                return;
            case 0x24: _mwMask = v << 8 | _mwMask & 0xFF; return;
            case 0x25: _mwMask = _mwMask & 0xFF00 | v; return;
        }
        _dma[r] = v;
    }

    /// <summary>
    /// The Microwire's word to the LMC1992 (the data's bits where the mask has them, the first the
    /// highest): its address (2), a command and a value: the master volume (2 dB steps from −80), left
    /// and right (from −40), and how the YM is mixed in (−12 dB, as it is, or not at all).
    /// </summary>
    private void Microwire()
    {
        var bits = 0;
        for (var b = 15; b >= 0; b--)
            if ((_mwMask >> b & 1) != 0) bits = bits << 1 | (_mwData >> b & 1);
        if ((bits >> 9 & 3) != 2) return;
        var value = bits & 63;
        double Db(double db) => Math.Pow(10, db / 20);
        switch (bits >> 6 & 7)
        {
            case 3: _mwMaster = Db(-80 + 2 * Math.Min(value, 40)); break;
            case 5: _mwLeft = Db(-40 + 2 * Math.Min(value, 20)); break;
            case 4: _mwRight = Db(-40 + 2 * Math.Min(value, 20)); break;
            case 0: _ymMix = (value & 3) switch { 0 => Db(-12), 1 => 1, _ => 0 }; break;
        }
    }

    private uint IoRead(uint a, int size)
    {
        if (a == HostPort) return _hostResult;
        uint v = 0;
        for (var i = 0; i < size; i++) v = v << 8 | ReadByte(a + (uint)i);
        return v;
    }

    private byte ReadByte(uint a)
    {
        if (a >= 0xFF8800 && a < 0xFF8900) return (a & 2) == 0 ? (byte)_ym.Regs[_ymSelect] : (byte)0xFF;
        if (a >= 0xFF8900 && a < 0xFF8940) return DmaRead((int)(a - 0xFF8900));
        if (a >= 0xFFFA00 && a < 0xFFFA40) return _mfp.Read((int)(a - 0xFFFA00), _now + Native.st68_cycles_run());
        return 0;
    }

    private void IoWrite(uint a, uint v, int size)
    {
        if (a is HostPort or HostPort + 4 or HostPort + 8 && size == 4)
        {
            _hostResult = Tos((int)(a - HostPort) / 4, v & 0xFFFFFF);
            return;
        }
        if (a >= 0xFF8800 && a < 0xFF8900)
        {
            // the YM is on the upper half of the data bus: a byte written (the 68000 puts it on both
            // halves) reaches it at an odd address too; of a word, only its upper byte
            if (size == 1) YmByte(a, (byte)v);
            else for (var w = 0; w < size; w += 2) YmByte(a + (uint)w, (byte)(v >> (8 * (size - 1 - w))));
            return;
        }
        for (var i = 0; i < size; i++) WriteByte(a + (uint)i, (byte)(v >> (8 * (size - 1 - i))));
    }

    private void YmByte(uint a, byte v)
    {
        if ((a & 2) == 0) _ymSelect = v & 15;                       // $FF8800: the register chosen
        else _ym.Write((uint)_ymSelect * 4, v);                      // $FF8802: written
    }

    private void WriteByte(uint a, byte v)
    {
        if (a >= 0xFF8900 && a < 0xFF8940)
        {
            DmaWrite((int)(a - 0xFF8900), v);
            return;
        }
        if (a >= 0xFFFA00 && a < 0xFFFA40)
        {
            _mfp.Write((int)(a - 0xFFFA00), v, _now + Native.st68_cycles_run());
            Line();
        }
    }

    private int Acknowledge(int level)
    {
        int vector;
        switch (level)
        {
            case 7: _nmi = false; vector = -1; break;           // (autovectors)
            case 4: _vbl = false; vector = -1; break;
            case 6: vector = _mfp.Acknowledge(); if (vector < 0) vector = -2; break;   // (none: spurious)
            default: vector = -1; break;
        }
        Line();
        return vector;
    }

    /// <summary>
    /// GEMDOS (<paramref name="os"/> 0), BIOS (1) or XBIOS (2) for the trap whose stack is at
    /// <paramref name="sp"/>: the function's number at sp + 6, its arguments after it.
    /// </summary>
    private uint Tos(int os, uint sp)
    {
        var f = Word(sp + 6);
        var now = _now + Native.st68_cycles_run();
        if (os == 0)
        {
            switch (f)
            {
                case 0x20: return sp;                           // Super: (it is already) the stack
                case 0x30: return 0x1900;                       // Sversion
                case 0x44:                                      // Mxalloc and Malloc: from _membot up, 16 bytes
                case 0x48:                                      // at a time; −1: how much is free
                {
                    var amount = Long(sp + 8);
                    if (amount == 0xFFFFFFFF) return Screen - _heap;
                    if (amount > Screen - _heap) return 0;
                    var at = _heap;
                    _heap = (_heap + amount + 15) & ~15u;
                    return at;
                }
                default: return 0;                              // Mfree, Mshrink and the rest: done
            }
        }
        if (os == 1)
        {
            if (f == 5)                                         // Setexc(vector, address): the old one
            {
                var at = (uint)Word(sp + 8) * 4;
                var old = Long(at);
                var to = Long(sp + 10);
                if (to != 0xFFFFFFFF && at < 0x400) Long(at, to);
                return old;
            }
            return 0;
        }
        switch (f)
        {
            case 28:                                            // Giaccess(data, register): bit 7 set writes
            {
                var data = Word(sp + 8) & 0xFF;
                var reg = Word(sp + 10);
                if ((reg & 0x80) != 0) _ym.Write((uint)(reg & 15) * 4, (uint)data);
                return _ym.Regs[reg & 15];
            }
            case 31:                                            // Xbtimer(timer, control, data, vector)
            {
                var t = Word(sp + 8) & 3;
                var vector = Long(sp + 14);
                var channel = Mfp68901.TimerChannel(t);
                _mfp.Enable(channel, false, now);
                _mfp.SetTimer(t, Word(sp + 10), Word(sp + 12), now);
                Long((uint)_mfp.VectorOf(channel), vector);
                _mfp.Enable(channel, true, now);
                Line();
                return 0;
            }
            case 13:                                            // Mfpint(channel, vector)
            {
                var channel = Word(sp + 8) & 15;
                _mfp.Enable(channel, false, now);
                Long((uint)_mfp.VectorOf(channel), Long(sp + 10));
                Line();
                return 0;
            }
            case 26: _mfp.Enable(Word(sp + 8) & 15, false, now); Line(); return 0;   // Jdisint
            case 27: _mfp.Enable(Word(sp + 8) & 15, true, now); Line(); return 0;    // Jenabint
        }
        return 0;
    }

    // ── Its RAM ──────────────────────────────────────────────────────

    private int Word(uint at) => at + 2 <= RamSize ? _ram[at] << 8 | _ram[at + 1] : 0;
    private uint Long(uint at) => at + 4 <= RamSize ? (uint)(_ram[at] << 24 | _ram[at + 1] << 16 | _ram[at + 2] << 8 | _ram[at + 3]) : 0;
    private void Word(uint at, int v) { _ram[at] = (byte)(v >> 8); _ram[at + 1] = (byte)v; }

    private void Long(uint at, uint v)
    {
        if (at + 4 > RamSize) return;
        _ram[at] = (byte)(v >> 24); _ram[at + 1] = (byte)(v >> 16); _ram[at + 2] = (byte)(v >> 8); _ram[at + 3] = (byte)v;
    }

    private void Code(uint at, params int[] words)
    {
        foreach (var w in words) { Word(at, w); at += 2; }
    }

    private static partial class Native
    {
        private const string Lib = "nova68cpu";
        [LibraryImport(Lib)] public static partial void st68_attach(byte* ram, uint size,
            delegate* unmanaged[Cdecl]<uint, int, uint> read, delegate* unmanaged[Cdecl]<uint, uint, int, void> write,
            delegate* unmanaged[Cdecl]<int, int> ack);
        [LibraryImport(Lib)] public static partial void st68_init();
        [LibraryImport(Lib)] public static partial void st68_reset(uint ssp, uint pc);
        [LibraryImport(Lib)] public static partial int st68_run(int cycles);
        [LibraryImport(Lib)] public static partial int st68_cycles_run();
        [LibraryImport(Lib)] public static partial void st68_set_irq(uint level);
        [LibraryImport(Lib)] public static partial uint st68_get_reg(int reg);
        [LibraryImport(Lib)] public static partial void st68_set_reg(int reg, uint value);
        [LibraryImport(Lib)] public static partial uint st68_context_size();
        [LibraryImport(Lib)] public static partial void st68_get_context(byte* dst);
        [LibraryImport(Lib)] public static partial void st68_set_context(byte* src);
    }
}
