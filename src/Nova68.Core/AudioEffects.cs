namespace Nova68.Core;

/// <summary>
/// The sound chip's global effects and streaming: a reverb and a delay that the voices
/// send to, and a ring buffer in RAM that the program fills with its own sound.
/// </summary>
/// <remarks>
/// Without sends and without the stream nothing here runs, so the voices sound exactly
/// as in AMOS Like Basic.
/// </remarks>
public sealed partial class Audio
{
    // Voice registers
    public const uint VReverbSend = 0xB0;   // percent, how much of the voice goes to the reverb
    public const uint VDelaySend = 0xB4;    // percent, how much goes to the delay

    // Global registers, offset from GlobalBase
    public const uint GReverbSize = 0x10;     // percent, the size of the room
    public const uint GReverbDamp = 0x14;     // percent, how much the high frequencies are damped
    public const uint GReverbLevel = 0x18;    // percent, the reverb's level in the mix
    public const uint GDelayTime = 0x20;      // ms, 1–2000
    public const uint GDelayFeedback = 0x24;  // percent, 0–95
    public const uint GDelayLevel = 0x28;     // percent
    public const uint GDelayMode = 0x2C;      // integer: 0 stereo, 1 ping-pong
    public const uint GStreamCtrl = 0x40;     // integer: bit 0 on, bit 2 interrupt, bits 4–5 format. R: bit 8 = playing the second half
    public const uint GStreamAddr = 0x44;     // integer: the ring buffer in RAM
    public const uint GStreamFrames = 0x48;   // integer: the buffer's length in frames (even)
    public const uint GStreamPos = 0x4C;      // integer: the frame being played (read and write)
    public const uint GStreamRate = 0x50;     // integer: Hz, 0 = the chip's own rate
    public const uint GStreamVolume = 0x54;   // percent
    public const uint GTapAddr = 0x60;        // integer: what is heard, copied into a ring in RAM (16 bits, mono), 0 = not
    public const uint GTapFrames = 0x64;      // integer: the ring's length in samples
    public const uint GTapPos = 0x68;         // integer: where the next sample goes (read and write)

    public const uint StreamOn = 1, StreamIrq = 4, StreamSecondHalf = 0x100;
    public const int StreamStereo16 = 0, StreamMono16 = 1, StreamMono8 = 2;
    public const int StreamLevel = 4;

    private const int GlobalRegs = 0x70 / 4;
    private readonly uint[] _global = new uint[GlobalRegs];

    /// <summary>The stream has played half of its buffer, or all of it (raised while rendering).</summary>
    public event Action? StreamInterrupt;

    /// <summary>
    /// The stream has played a half of its buffer (0 the first, 1 the second), whether it interrupts or
    /// not: the host fills it again with a sound it plays (HOST_SOUNDPLAY).
    /// </summary>
    public event Action<int>? StreamHalfPlayed;

    /// <summary>The stream: on, its buffer, its length in frames (16-bit stereo), and the frame playing.</summary>
    public bool StreamOnStereo16 => StreamPlaying && StreamFormat == StreamStereo16;
    public uint StreamAddress => _global[GStreamAddr / 4];
    public int StreamLength => StreamFrames;
    public double StreamPosition => _streamPos;

    // ── Reverb (Freeverb by Jezar at Dreampoint, public domain) ──────

    private static readonly int[] CombTuning = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
    private static readonly int[] AllpassTuning = [556, 441, 341, 225];
    private const int StereoSpread = 23;

    private sealed class Comb(int length)
    {
        public readonly double[] Buffer = new double[length];
        public int Pos;
        public double Store;

        public double Process(double input, double feedback, double damp)
        {
            var output = Buffer[Pos];
            Store = output * (1 - damp) + Store * damp;
            Buffer[Pos] = input + Store * feedback;
            if (++Pos >= Buffer.Length) Pos = 0;
            return output;
        }
    }

    private sealed class Allpass(int length)
    {
        public readonly double[] Buffer = new double[length];
        public int Pos;

        public double Process(double input)
        {
            var b = Buffer[Pos];
            Buffer[Pos] = input + b * 0.5;
            if (++Pos >= Buffer.Length) Pos = 0;
            return b - input;
        }
    }

    private Comb[] _combL = [], _combR = [];
    private Allpass[] _allpassL = [], _allpassR = [];
    private double _roomFeedback, _reverbDamp, _reverbLevel;

    // ── Delay ────────────────────────────────────────────────────────

    private float[] _delayL = [], _delayR = [];
    private int _delayPos, _delaySamples;
    private double _delayFeedback, _delayLevel, _delayToneL, _delayToneR;
    private bool _pingPong;

    // ── Effects state ────────────────────────────────────────────────

    private int _sendingVoices;   // voices with a reverb or delay send
    private int _effectTail;      // samples to keep the effects running after the last send

    // ── Stream ───────────────────────────────────────────────────────

    private double _streamPos;    // in frames, with a fraction
    private double _streamStep;   // frames per output sample
    private double _streamVolume = 1;

    private void InitEffects()
    {
        double scale = _rate / 44_100.0;
        int Len(int n) => Math.Max(1, (int)(n * scale));
        _combL = CombTuning.Select(n => new Comb(Len(n))).ToArray();
        _combR = CombTuning.Select(n => new Comb(Len(n + StereoSpread))).ToArray();
        _allpassL = AllpassTuning.Select(n => new Allpass(Len(n))).ToArray();
        _allpassR = AllpassTuning.Select(n => new Allpass(Len(n + StereoSpread))).ToArray();
        _delayL = new float[_maxEcho];
        _delayR = new float[_maxEcho];
    }

    private void ResetEffects()
    {
        foreach (var c in _combL.Concat(_combR))
        {
            Array.Clear(c.Buffer);
            c.Pos = 0;
            c.Store = 0;
        }
        foreach (var a in _allpassL.Concat(_allpassR))
        {
            Array.Clear(a.Buffer);
            a.Pos = 0;
        }
        Array.Clear(_delayL);
        Array.Clear(_delayR);
        _delayPos = 0;
        _delayToneL = _delayToneR = 0;
        _sendingVoices = 0;
        _effectTail = 0;
        _streamPos = 0;
        _tapPos = 0;

        Array.Clear(_global);
        SetGlobal(GMasterVolume, 100);
        SetGlobal(GReverbSize, 50);
        SetGlobal(GReverbDamp, 50);
        SetGlobal(GReverbLevel, 100);
        SetGlobal(GDelayTime, 300);
        SetGlobal(GDelayFeedback, 40);
        SetGlobal(GDelayLevel, 100);
        SetGlobal(GStreamVolume, 100);
        for (var r = GReverbSize; r < GlobalRegs * 4; r += 4) ApplyGlobal(r);
    }

    private void SetGlobal(uint reg, double value) => _global[reg / 4] = ToFixed(value);

    private uint ReadGlobal(uint reg)
    {
        if (reg == GRate) return (uint)_rate;
        if (reg == GStreamPos) return (uint)_streamPos;
        if (reg == GTapPos) return (uint)_tapPos;
        if (reg == GStreamCtrl)
        {
            var frames = StreamFrames;
            return _global[reg / 4] | (frames > 0 && _streamPos >= frames / 2 ? StreamSecondHalf : 0);
        }
        return reg / 4 < GlobalRegs ? _global[reg / 4] : 0;
    }

    private void WriteGlobal(uint reg, uint offset, uint value, int size)
    {
        if (reg / 4 >= GlobalRegs) return;
        var full = Merge(reg == GStreamPos ? (uint)_streamPos : _global[reg / 4], offset, value, size);
        if (reg == GStreamPos)
        {
            _streamPos = StreamFrames > 0 ? full % (uint)StreamFrames : 0;
            return;
        }
        if (reg == GTapPos)
        {
            _tapPos = TapFrames > 0 ? (int)(full % (uint)TapFrames) : 0;
            return;
        }
        if (reg == GStreamCtrl) full &= ~StreamSecondHalf;
        _global[reg / 4] = full;
        ApplyGlobal(reg);
    }

    private void ApplyGlobal(uint reg)
    {
        var raw = _global[reg / 4];
        var x = FromFixed(raw);
        switch (reg)
        {
            case GMasterVolume:
                _masterReg = raw;
                _master = Math.Max(0, x / 100.0);
                break;
            case GReverbSize:
            case GReverbDamp:
                // Freeverb: room 0.7–0.98, damping 0–0.4
                _roomFeedback = 0.7 + 0.28 * Math.Clamp(FromFixed(_global[GReverbSize / 4]) / 100.0, 0, 1);
                _reverbDamp = 0.4 * Math.Clamp(FromFixed(_global[GReverbDamp / 4]) / 100.0, 0, 1);
                break;
            case GReverbLevel: _reverbLevel = Math.Clamp(x / 100.0, 0, 2); break;
            case GDelayTime: _delaySamples = Math.Clamp((int)(Math.Clamp(x, 1, MaxEchoSeconds * 1000) / 1000.0 * _rate), 1, _maxEcho - 1); break;
            case GDelayFeedback: _delayFeedback = Math.Clamp(x / 100.0, 0, 0.95); break;
            case GDelayLevel: _delayLevel = Math.Clamp(x / 100.0, 0, 2); break;
            case GDelayMode: _pingPong = (raw & 1) != 0; break;
            case GStreamFrames:
                if (StreamFrames > 0 && _streamPos >= StreamFrames) _streamPos = 0;
                break;
            case GStreamRate:
                _streamStep = (raw == 0 ? _rate : Math.Min(raw, 1_000_000u)) / (double)_rate;
                break;
            case GStreamVolume: _streamVolume = Math.Clamp(x / 100.0, 0, 2); break;
        }
    }

    private void UpdateSends()
    {
        _sendingVoices = 0;
        foreach (var v in _voices)
            if (v.ReverbSend > 0 || v.DelaySend > 0) _sendingVoices++;
    }

    private int _tapPos;
    private int TapFrames => (int)Math.Min(_global[GTapFrames / 4], 1u << 24);

    /// <summary>
    /// The sample just made (as it is heard, both sides together) into the ring a program asked for
    /// (GTapAddr): for a scope, or a spectrum, of what plays.
    /// </summary>
    private void Tap(double left, double right)
    {
        var addr = (long)_global[GTapAddr / 4];
        var frames = TapFrames;
        if (addr == 0 || frames <= 0) return;
        var at = addr + _tapPos * 2L;
        if (at >= 0 && at + 1 < _ram.Length)
        {
            var s = (short)Math.Clamp((int)Math.Round((left + right) * 0.5 * 32767), short.MinValue, short.MaxValue);
            _ram[at] = (byte)(s >> 8);
            _ram[at + 1] = (byte)s;
            Written?.Touch(at, 2);
        }
        if (++_tapPos >= frames) _tapPos = 0;
    }

    private bool StreamPlaying => (_global[GStreamCtrl / 4] & StreamOn) != 0 && StreamFrames > 0;
    private int StreamFrames => (int)Math.Min(_global[GStreamFrames / 4] & ~1u, 1u << 24);
    private int StreamFormat => (int)(_global[GStreamCtrl / 4] >> 4) & 3;

    /// <summary>The sample in this frame where the stream reaches the next half of its buffer, or int.MaxValue.</summary>
    public int NextStreamInterrupt()
    {
        if (!StreamPlaying || (_global[GStreamCtrl / 4] & StreamIrq) == 0 || _streamStep <= 0) return int.MaxValue;
        var half = StreamFrames / 2;
        var next = _streamPos < half ? half : StreamFrames;
        // Rendering sample n moves the position from p to p + step; the interrupt comes when it reaches next
        var samples = (int)Math.Ceiling((next - _streamPos) / _streamStep);
        var at = _position + Math.Max(samples, 1);
        return at <= SamplesPerFrame ? at : int.MaxValue;
    }

    /// <summary>Adds the effects and the stream to one output sample.</summary>
    private void Effects(ref double left, ref double right, double sendRevL, double sendRevR, double sendDelL, double sendDelR)
    {
        if (_sendingVoices > 0) _effectTail = _rate * 12; // long enough for the longest delay tail
        if (_effectTail > 0)
        {
            _effectTail--;

            // Reverb: the sends in mono into eight combs and four all-passes per side
            var input = (sendRevL + sendRevR) * 0.015;
            double outL = 0, outR = 0;
            for (var i = 0; i < _combL.Length; i++)
            {
                outL += _combL[i].Process(input, _roomFeedback, _reverbDamp);
                outR += _combR[i].Process(input, _roomFeedback, _reverbDamp);
            }
            foreach (var a in _allpassL) outL = a.Process(outL);
            foreach (var a in _allpassR) outR = a.Process(outR);
            outL *= _reverbLevel * Mix(MixReverb);
            outR *= _reverbLevel * Mix(MixReverb);
            Meter(MixReverb, Math.Max(Math.Abs(outL), Math.Abs(outR)));
            left += outL;
            right += outR;

            // Delay, with a gentle low-pass on the repeats
            var read = _delayPos - _delaySamples;
            if (read < 0) read += _delayL.Length;
            double dl = _delayL[read], dr = _delayR[read];
            _delayToneL += (dl - _delayToneL) * 0.5;
            _delayToneR += (dr - _delayToneR) * 0.5;
            if (_pingPong)
            {
                _delayL[_delayPos] = (float)((sendDelL + sendDelR) * 0.5 + _delayToneR * _delayFeedback);
                _delayR[_delayPos] = (float)(_delayToneL * _delayFeedback);
            }
            else
            {
                _delayL[_delayPos] = (float)(sendDelL + _delayToneL * _delayFeedback);
                _delayR[_delayPos] = (float)(sendDelR + _delayToneR * _delayFeedback);
            }
            if (++_delayPos >= _delayL.Length) _delayPos = 0;
            var delayGain = _delayLevel * Mix(MixDelay);
            Meter(MixDelay, Math.Max(Math.Abs(dl), Math.Abs(dr)) * delayGain);
            left += dl * delayGain;
            right += dr * delayGain;
        }

        if (StreamPlaying) Stream(ref left, ref right);
    }

    private void Stream(ref double left, ref double right)
    {
        var frames = StreamFrames;
        var format = StreamFormat;
        var i = (int)_streamPos;
        var frac = _streamPos - i;
        var (l0, r0) = StreamFrame(i, format);
        var (l1, r1) = StreamFrame(i + 1 < frames ? i + 1 : 0, format);
        var gain = _streamVolume * Mix(MixStream);
        var sl = (l0 + (l1 - l0) * frac) * gain;
        var sr = (r0 + (r1 - r0) * frac) * gain;
        Meter(MixStream, Math.Max(Math.Abs(sl), Math.Abs(sr)));
        left += sl;
        right += sr;

        var before = _streamPos;
        _streamPos += _streamStep;
        var half = frames / 2;
        var irq = (_global[GStreamCtrl / 4] & StreamIrq) != 0;
        if (_streamPos >= frames)
        {
            _streamPos -= frames;
            if (_streamPos >= frames) _streamPos %= frames;
            StreamHalfPlayed?.Invoke(1);
            if (irq) StreamInterrupt?.Invoke();
        }
        else if (before < half && _streamPos >= half)
        {
            StreamHalfPlayed?.Invoke(0);
            if (irq) StreamInterrupt?.Invoke();
        }
    }

    /// <summary>One frame of the stream, −1…1: 16-bit stereo, 16-bit mono or 8-bit mono, big endian, signed.</summary>
    private (double L, double R) StreamFrame(int index, int format)
    {
        var addr = (long)_global[GStreamAddr / 4];
        switch (format)
        {
            case StreamMono16:
            {
                var a = addr + index * 2L;
                if (a + 2 > _ram.Length) return (0, 0);
                var s = (short)(_ram[a] << 8 | _ram[a + 1]) / 32768.0;
                return (s, s);
            }
            case StreamMono8:
            {
                var a = addr + index;
                if (a + 1 > _ram.Length) return (0, 0);
                var s = (sbyte)_ram[a] / 128.0;
                return (s, s);
            }
            default:
            {
                var a = addr + index * 4L;
                if (a + 4 > _ram.Length) return (0, 0);
                return ((short)(_ram[a] << 8 | _ram[a + 1]) / 32768.0, (short)(_ram[a + 2] << 8 | _ram[a + 3]) / 32768.0);
            }
        }
    }
}
