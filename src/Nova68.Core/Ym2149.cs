namespace Nova68.Core;

/// <summary>
/// The YM2149, the Atari ST's sound chip (General Instrument's AY-3-8910 as Yamaha made it): three square
/// waves, a noise and an envelope of 32 steps, each channel at one of its levels (1.5 dB apart) or the
/// envelope's, the tone and the noise mixed in or not. Run at its own clock (the ST's 2 MHz) an eighth of a
/// tick at a time, and averaged down to the sound chip's rate; like the real one, what it puts out never goes
/// below 0, so a level written fast is a sample (the ST's digitized sound), and a capacitor takes the DC away.
/// The timer effects that ST players made with the MFP (a SID voice, a digidrum, a sync buzzer, as YM5 and
/// YM6 songs have them) it does itself, as Arnaud Carré's ST-Sound does.
/// </summary>
public sealed class Ym2149
{
    // Nova's registers, from the YM's block in the sound chip (AUD_YM)
    public const uint Registers = 0x00;   // 16 longs: the chip's registers 0–15 (bits 0–7)
    public const uint ClockReg = 0x40;    // Hz (integer)
    public const uint VolumeReg = 0x44;   // percent
    public const uint PanReg = 0x48;      // percent, a long for each channel, A first
    public const uint FxReg = 0x60;       // per channel, $10 apart: the effect …
    public const uint FxRate = 0x04;      // … its rate in Hz …
    public const uint FxAddr = 0x08;      // … a digidrum's address in RAM …
    public const uint FxLength = 0x0C;    // … and its length in bytes
    public const uint Size = 0x90;

    public const int FxNone = 0, FxSid = 1, FxDrum = 2, FxSync = 3;
    public const int DefaultClock = 2_000_000;
    /// <summary>A channel at its loudest, after the capacitor: ±0.25 (a voice at its reset volume is ±0.3), room
    /// left for the jumps a level written makes before the capacitor has followed.</summary>
    private const double Gain = 0.5;

    /// <summary>The 32 levels: 1.5 dB apart, 0 silent; a fixed volume v is level 2v + 1.</summary>
    private static readonly double[] Levels = Enumerable.Range(0, 32).Select(n => n == 0 ? 0 : Math.Pow(2, (n - 31) / 4.0)).ToArray();

    private readonly byte[] _ram;
    private readonly int _rate;
    public readonly uint[] Regs = new uint[Size / 4];

    // What the registers say
    private double _tickRate, _volume = 1;
    private readonly double[] _panL = new double[3], _panR = new double[3];
    // Its state
    private readonly int[] _toneCount = new int[3];
    private readonly bool[] _toneOut = new bool[3];
    private int _noiseCount, _rng = 1;
    private bool _noisePrescale, _noiseOut;
    private int _envCount, _envStep, _envAttack, _envHold, _envAlternate;
    private bool _envHolding;
    private readonly int[] _fx = new int[3];
    private readonly double[] _fxRate = new double[3], _fxPhase = new double[3];
    private readonly uint[] _fxAddr = new uint[3];
    private readonly int[] _fxLength = new int[3];
    private double _ticks, _dcL, _dcR;
    private readonly double _dcPole;

    public Ym2149(byte[] ram, int sampleRate)
    {
        _ram = ram;
        _rate = sampleRate;
        _dcPole = Math.Exp(-2 * Math.PI * 10.0 / sampleRate);   // the capacitor: 10 Hz
        Reset();
    }

    public void Reset()
    {
        Array.Clear(Regs);
        Regs[7] = 0x3F;                                            // tone and noise off
        Regs[ClockReg / 4] = DefaultClock;
        Regs[VolumeReg / 4] = 100 << 16;
        _tickRate = DefaultClock / 8.0;
        _volume = 1;
        for (var c = 0; c < 3; c++)
        {
            _panL[c] = _panR[c] = 1;
            _toneCount[c] = 0;
            _toneOut[c] = false;
            _fx[c] = FxNone;
            _fxRate[c] = _fxPhase[c] = 0;
            _fxAddr[c] = 0;
            _fxLength[c] = 0;
        }
        _noiseCount = 0; _rng = 1; _noisePrescale = _noiseOut = false;
        _envCount = 0;
        StartEnvelope();
        _ticks = _dcL = _dcR = 0;
    }

    /// <summary>Whether it is silent and will stay so: every level 0, no effect (and the capacitor empty).</summary>
    private bool Quiet => (Regs[8] | Regs[9] | Regs[10]) == 0 && (_fx[0] | _fx[1] | _fx[2]) == 0
        && Math.Abs(_dcL) < 1e-6 && Math.Abs(_dcR) < 1e-6;

    /// <summary>A register written (the long as it is now), at <paramref name="offset"/> in the YM's block.</summary>
    public void Write(uint offset, uint value)
    {
        var reg = offset & ~3u;
        if (reg >= Size) return;
        var r = (int)(reg / 4);
        if (reg < 0x40) value &= 0xFF;
        Regs[r] = value;
        if (reg < 0x40)
        {
            if (r == 13) StartEnvelope();                          // (written, even as it was: again from its start)
            return;
        }
        switch (reg)
        {
            case ClockReg:
                _tickRate = Math.Clamp(value, 100_000u, 8_000_000u) / 8.0;
                break;
            case VolumeReg:
                _volume = Math.Clamp((int)value / 65536.0, 0, 200) / 100;
                break;
            case >= PanReg and < PanReg + 12:
                var c = (int)(reg - PanReg) / 4;
                var pan = Math.Clamp((int)value / 65536.0, -100, 100) / 100;
                // as the voices: towards a side the other side fades out
                _panL[c] = pan > 0 ? 1 - pan : 1;
                _panR[c] = pan < 0 ? 1 + pan : 1;
                break;
            case >= FxReg and < FxReg + 0x30:
                var ch = (int)(reg - FxReg) / 0x10;
                switch ((reg - FxReg) % 0x10)
                {
                    case 0:
                        var kind = value <= FxSync ? (int)value : FxNone;
                        if (kind == FxDrum || kind != _fx[ch]) _fxPhase[ch] = 0;   // a digidrum from its start
                        _fx[ch] = kind;
                        break;
                    case FxRate: _fxRate[ch] = Math.Clamp((int)value / 65536.0, 0, 100_000); break;
                    case FxAddr: _fxAddr[ch] = value; break;
                    case FxLength: _fxLength[ch] = (int)Math.Min(value, int.MaxValue); break;
                }
                break;
        }
    }

    private void StartEnvelope()
    {
        var shape = (int)Regs[13] & 15;
        _envAttack = (shape & 4) != 0 ? 31 : 0;
        if ((shape & 8) == 0)
        {
            _envHold = 1;                                          // 0–7: one ramp, then silent
            _envAlternate = _envAttack;
        }
        else
        {
            _envHold = shape & 1;
            _envAlternate = shape & 2;
        }
        _envStep = 31;
        _envHolding = false;
        _envCount = 0;
    }

    /// <summary>The envelope's level now, 0–31.</summary>
    public int EnvelopeLevel => _envStep ^ _envAttack;

    /// <summary>One sample at the sound chip's rate: its ticks since the last averaged, panned, the DC taken away.</summary>
    /// <summary>The sound chip's mixer's faders for A, B and C (1 all of it).</summary>
    public readonly double[] ChannelGain = [1, 1, 1];

    /// <summary>The loudest each channel has been (after its fader) since the sound chip's mixer last took it.</summary>
    public readonly double[] ChannelPeak = new double[3];

    public void Next(out double left, out double right)
    {
        left = right = 0;
        if (Quiet)
        {
            _ticks = 0;
            return;
        }
        _ticks += _tickRate / _rate;
        var n = (int)_ticks;
        _ticks -= n;
        double sumL = 0, sumR = 0;
        var mixer = (int)Regs[7];
        for (var t = 0; t < n; t++)
        {
            Tick();
            for (var c = 0; c < 3; c++)
            {
                var tone = _toneOut[c] || (mixer >> c & 1) != 0;
                var noise = _noiseOut || (mixer >> (c + 3) & 1) != 0;
                if (!(tone && noise)) continue;
                var amp = Level(c) * ChannelGain[c];
                var heard = amp * Gain * _volume;
                if (heard > ChannelPeak[c]) ChannelPeak[c] = heard;
                sumL += amp * _panL[c];
                sumR += amp * _panR[c];
            }
        }
        if (n > 0)
        {
            sumL /= n;
            sumR /= n;
        }
        // the capacitor: what goes through is the change, the DC it holds following slowly
        _dcL = sumL + (_dcL - sumL) * _dcPole;
        _dcR = sumR + (_dcR - sumR) * _dcPole;
        left = (sumL - _dcL) * Gain * _volume;
        right = (sumR - _dcR) * Gain * _volume;
    }

    /// <summary>Channel <paramref name="c"/>'s level now: its volume or the envelope's, or its digidrum's, the SID voice's gate on it.</summary>
    private double Level(int c)
    {
        if (_fx[c] == FxDrum)
        {
            var i = (int)_fxPhase[c];
            var at = (long)_fxAddr[c] + i;
            return at < _ram.Length ? ((sbyte)_ram[at] + 128) / 255.0 : 0;
        }
        var v = (int)Regs[8 + c];
        var level = (v & 0x10) != 0 ? Levels[EnvelopeLevel] : (v & 15) == 0 ? 0 : Levels[(v & 15) * 2 + 1];
        if (_fx[c] == FxSid && _fxPhase[c] >= 0.5) return 0;
        return level;
    }

    /// <summary>A tick of the chip's clock / 8: the tones, the noise, the envelope and the effects go on.</summary>
    private void Tick()
    {
        for (var c = 0; c < 3; c++)
        {
            var period = Math.Max(1, (int)(Regs[c * 2] | (Regs[c * 2 + 1] & 15) << 8));
            if (++_toneCount[c] >= period)
            {
                _toneCount[c] = 0;
                _toneOut[c] = !_toneOut[c];
            }
        }
        var noisePeriod = Math.Max(1, (int)Regs[6] & 31);
        if (++_noiseCount >= noisePeriod)
        {
            _noiseCount = 0;
            _noisePrescale = !_noisePrescale;
            if (!_noisePrescale)
            {
                // 17 bits: its new bit 16 is bit 0 xor bit 3
                _rng ^= ((_rng & 1) ^ (_rng >> 3 & 1)) << 17;
                _rng >>= 1;
                _noiseOut = (_rng & 1) != 0;
            }
        }
        if (!_envHolding)
        {
            var envPeriod = Math.Max(1, (int)(Regs[11] | Regs[12] << 8));
            if (++_envCount >= envPeriod)
            {
                _envCount = 0;
                if (--_envStep < 0)
                {
                    if (_envHold != 0)
                    {
                        if (_envAlternate != 0) _envAttack ^= 31;
                        _envHolding = true;
                        _envStep = 0;
                    }
                    else
                    {
                        if (_envAlternate != 0) _envAttack ^= 31;
                        _envStep = 31;
                    }
                }
            }
        }
        for (var c = 0; c < 3; c++)
        {
            switch (_fx[c])
            {
                case FxSid:
                    _fxPhase[c] += _fxRate[c] / _tickRate;
                    if (_fxPhase[c] >= 1) _fxPhase[c] -= Math.Floor(_fxPhase[c]);
                    break;
                case FxSync:
                    _fxPhase[c] += _fxRate[c] / _tickRate;
                    if (_fxPhase[c] >= 1)
                    {
                        _fxPhase[c] -= Math.Floor(_fxPhase[c]);
                        StartEnvelope();                            // the envelope again from its start, at the timer's rate
                    }
                    break;
                case FxDrum:
                    _fxPhase[c] += _fxRate[c] / _tickRate;
                    if (_fxPhase[c] >= _fxLength[c])
                    {
                        _fx[c] = FxNone;                            // played: the channel's own volume again
                        Regs[(FxReg + c * 0x10) / 4] = FxNone;
                    }
                    break;
            }
        }
    }
}
