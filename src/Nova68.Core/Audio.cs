namespace Nova68.Core;

/// <summary>
/// The sound chip at $FF03 0000: 32 voices with the same voice model as the synth in
/// AMOS Like Basic (ChiptuneSynth), mixed to stereo. See docs/manual/24-sound.md.
/// </summary>
/// <remarks>
/// <para>
/// The DSP code is ported from ChiptuneSynth.cs in AMOS Like Basic, so that the same
/// settings sound the same. The sequencer, the tracker's effects and point
/// envelopes are not here. They are handled per tick by a player in 68k code that writes
/// the registers.
/// </para>
/// <para>
/// All fractional values in the registers are signed 16.16 fixed point, in the same units as
/// the tracker's instruments: semitones, Hz, milliseconds, percent and cents. Whole numbers are then exact,
/// and the chip converts them exactly as ChiptuneSynth does. Sound is rendered up to
/// the current CPU cycle before a register changes, so that changes are heard on the right sample.
/// </para>
/// </remarks>
public sealed partial class Audio : IDevice
{
    public const int Voices = 32;
    public const uint VoiceStride = 0x100;
    public const uint GlobalBase = 0x2000;
    /// <summary>The YM2149's registers (<see cref="Ym2149"/>): in the sound chip's block, so a register stream reaches them as voice $30's.</summary>
    public const uint YmBase = 0x3000;

    // Voice registers, offset within the voice
    public const uint VCmd = 0x00;          // W: 1 key on, 2 key off, 3 silence, 4 clear the echo. R: status
    public const uint VPitch = 0x04;        // semitones, MIDI numbering (A4 = 69)
    public const uint VVolume = 0x08;       // percent, 0–100
    public const uint VPan = 0x0C;          // percent, −100 left – 100 right
    public const uint VWave = 0x10;         // waveform of oscillator 1 (integer)
    public const uint VOsc2 = 0x14;         // bits 0–7 waveform + 1 (0 = off), bits 8–9 mode
    public const uint VOsc2Pitch = 0x18;    // cents from the note
    public const uint VOsc2Mix = 0x1C;      // procent
    public const uint VPulseWidth = 0x20;   // percent, 1–99
    public const uint VPwmDepth = 0x24;     // percent, 0–49
    public const uint VPwmRate = 0x28;      // Hz
    public const uint VAttack = 0x2C;       // ms
    public const uint VDecay = 0x30;        // ms
    public const uint VSustain = 0x34;      // procent
    public const uint VRelease = 0x38;      // ms
    public const uint VFilter = 0x3C;       // bits 0–1 mode, bit 8 the LED filter
    public const uint VCutoff = 0x40;       // Hz, 20–18 000
    public const uint VResonance = 0x44;    // percent, 0–98
    public const uint VFenvDepth = 0x48;    // Hz, ±18 000
    public const uint VFenvAttack = 0x4C;   // ms
    public const uint VFenvDecay = 0x50;    // ms, minst 1
    public const uint VVibDepth = 0x54;     // cent
    public const uint VVibRate = 0x58;      // Hz
    public const uint VModSource = 0x5C;    // bits 0–7 ring source + 1, bits 8–15 sync source + 1
    public const uint VEchoTime = 0x60;     // ms, 1–2000
    public const uint VEchoFeedback = 0x64; // percent, 0–90
    public const uint VEchoMix = 0x68;      // procent
    public const uint VSampleAddr = 0x6C;   // address in RAM
    public const uint VSampleLength = 0x70; // antal ramar
    public const uint VLoopStart = 0x74;    // ram
    public const uint VLoopEnd = 0x78;      // frame, ≤ start = no loop
    public const uint VSampleRate = 0x7C;   // the sample's own rate, Hz (integer)
    public const uint VSampleNote = 0x80;   // the note at which the sample plays at its own rate, semitones
    public const uint VSampleFormat = 0x84; // 0 = oscillator, 1 = 8 bits, 2 = 16 bits
    public const uint VSamplePos = 0x88;    // position in frames (integer, read and write)
    public const uint VLfo1 = 0x90;         // bits 0–7 shape, bits 8–15 target, bit 16 restart on a note
    public const uint VLfo1Rate = 0x94;     // Hz
    public const uint VLfo1Depth = 0x98;    // cents for pitch, semitones for cut-off, otherwise percent
    public const uint VLfo1Delay = 0x9C;    // ms
    public const uint VLfo2 = 0xA0;
    public const uint VLfo2Rate = 0xA4;
    public const uint VLfo2Depth = 0xA8;
    public const uint VLfo2Delay = 0xAC;
    public const uint VEnvCurve = 0xB8;     // 0 straight, 1 the SID's: decay and release fall fast at first, then ever slower

    // Global registers, offset from GlobalBase
    public const uint GRate = 0x00;         // R: the sample rate in Hz (integer)
    public const uint GMasterVolume = 0x04; // percent, 100 after reset

    public const uint CmdKeyOn = 1;
    public const uint CmdKeyOff = 2;
    public const uint CmdCut = 3;
    public const uint CmdClearEcho = 4;

    /// <summary>FILTER's bits 4–6: the filter's outputs added together, as the SID's mode bits (low, band, high).</summary>
    public const uint FilterLowOut = 0x10, FilterBandOut = 0x20, FilterHighOut = 0x40;

    public const int DefaultSampleRate = 48_000;
    public const double MaxEchoSeconds = 2.0;
    private const uint Percent100 = 100 << 16;

    public enum Wave { Square, Triangle, Sawtooth, Noise, Pulse, Reserved, Sine, PulseSaw, PulseTriangle, SawTriangle, PulseSawTriangle }
    public enum FilterMode { Off, Low, High, Band }
    public enum Osc2Mode { Mix, Ring, Sync }
    public enum LfoShape { Sine, Triangle, Square, SawUp, SawDown, Random }
    public enum LfoTarget { Off, Pitch, Volume, Cutoff, Resonance, PulseWidth, Osc2Pitch, Osc2Mix, Pan }
    private enum EnvStage { Idle, Attack, Decay, Sustain, Release }

    private readonly byte[] _ram;
    private readonly Voice[] _voices;
    private readonly Ym2149 _ym;
    private readonly int _rate;
    private readonly double _dt;
    private readonly int _maxEcho;
    private readonly (double b0, double b1, double b2, double a1, double a2) _led;
    // ChiptuneSynth's smoothing is per sample at 44.1 kHz; the same time at other rates
    private readonly double _gainSmooth, _cutoffSmooth, _sustainSmooth;
    private uint _lfoSeed = 0x9E37_79B9;
    private uint _masterReg = Percent100;
    private double _master = 1;

    private readonly float[] _buffer;
    private int _position; // samples rendered in the current frame
    private int _hold = int.MaxValue; // audio sync: do not render past this sample

    /// <summary>Gives the current position in the frame in samples (set by <see cref="Machine"/>).</summary>
    public Func<int>? Clock { get; set; }

    /// <summary>Where the pages it writes (the tap's ring) are marked (the machine's <see cref="Bus.Written"/>).</summary>
    public RamPages? Written { get; set; }

    public Audio(byte[] ram, int sampleRate = DefaultSampleRate)
    {
        _ram = ram;
        _rate = sampleRate;
        _dt = 1.0 / sampleRate;
        _maxEcho = (int)(MaxEchoSeconds * sampleRate) + 1;
        SamplesPerFrame = sampleRate / Timing.FrameRate;
        _buffer = new float[SamplesPerFrame * 2];
        _led = Butterworth(3275);
        _gainSmooth = PerSample(0.002);
        _cutoffSmooth = PerSample(0.005);
        _sustainSmooth = PerSample(0.002);
        _voices = new Voice[Voices];
        for (var i = 0; i < Voices; i++)
            _voices[i] = new Voice(_maxEcho);
        _ym = new Ym2149(ram, sampleRate);
        InitMixer();
        InitEffects();
        Reset();
    }

    public int SampleRate => _rate;

    /// <summary>The YM2149 in the sound chip (its registers at <see cref="YmBase"/>).</summary>
    public Ym2149 Ym => _ym;
    public int SamplesPerFrame { get; }

    /// <summary>The last frame's sound: <see cref="SamplesPerFrame"/> stereo pairs, left first.</summary>
    public ReadOnlySpan<float> FrameSamples => _buffer;

    private double PerSample(double coefficientAt44k) =>
        1 - Math.Pow(1 - coefficientAt44k, 44_100.0 / _rate);

    public void Reset()
    {
        foreach (var v in _voices)
            v.Reset();
        _ym.Reset();
        _masterReg = Percent100;
        _master = 1;
        ResetEffects();
        _lfoSeed = 0x9E37_79B9;
        _position = 0;
        _hold = int.MaxValue;
    }

    // ── Registers ────────────────────────────────────────────────────

    public uint Read(uint offset, int size)
    {
        var reg = offset & ~3u;
        uint value;
        if (reg - YmBase < Ym2149.Size)
        {
            CatchUp();
            value = _ym.Regs[(reg - YmBase) / 4];
        }
        else if (reg >= GlobalBase && IsMixer(reg - GlobalBase))
        {
            CatchUp();
            value = ReadMixer(reg - GlobalBase);
        }
        else if (reg < GlobalBase)
        {
            var voice = (int)(reg / VoiceStride);
            var r = reg % VoiceStride;
            CatchUp();
            var v = _voices[voice];
            value = r switch
            {
                VCmd => (v.Stage != EnvStage.Idle ? 1u : 0) | ((uint)v.Stage << 8),
                VSamplePos => (uint)Math.Min(v.SamplePos, int.MaxValue),
                _ => r < VoiceStride ? v.Regs[r / 4] : 0,
            };
        }
        else
        {
            CatchUp();
            value = ReadGlobal(reg - GlobalBase);
        }
        return SubRegister(value, offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        var reg = offset & ~3u;
        CatchUp();
        if (reg - YmBase < Ym2149.Size)
        {
            _ym.Write(reg - YmBase, Merge(_ym.Regs[(reg - YmBase) / 4], offset, value, size));
            return;
        }
        if (reg < GlobalBase)
        {
            var v = _voices[reg / VoiceStride];
            var r = reg % VoiceStride;
            var full = Merge(v.Regs[r / 4], offset, value, size);
            if (r == VCmd)
            {
                Command(v, full);
                return;
            }
            v.Regs[r / 4] = full;
            Apply(v, r, full);
        }
        else if (IsMixer(reg - GlobalBase)) WriteMixer(reg - GlobalBase, offset, value, size);
        else WriteGlobal(reg - GlobalBase, offset, value, size);
    }

    private static double FromFixed(uint v) => (int)v / 65536.0;

    private static uint ToFixed(double x) =>
        (uint)(int)Math.Clamp(Math.Round(x * 65536.0), int.MinValue, int.MaxValue);

    private void Command(Voice v, uint cmd)
    {
        switch (cmd)
        {
            case CmdKeyOn:
                // As TriggerTrackNote: from the current level, without a click
                v.LfoTime = 0;
                for (var k = 0; k < 2; k++)
                    if (v.Lfos[k] is { Retrigger: true })
                    {
                        v.LfoPhases[k] = 0;
                        v.LfoRandom[k] = NextLfoRandom();
                    }
                v.Stage = EnvStage.Attack;
                v.FilterEnvRising = true;
                v.LfoPhase = 0;
                v.SamplePos = 0;
                break;
            case CmdKeyOff:
                if (v.Stage is EnvStage.Attack or EnvStage.Decay or EnvStage.Sustain)
                    v.Stage = EnvStage.Release;
                break;
            case CmdCut:
                v.Stage = EnvStage.Idle;
                v.Env = 0;
                break;
            case CmdClearEcho:
                Array.Clear(v.EchoBuffer);
                break;
        }
    }

    private void Apply(Voice v, uint reg, uint raw)
    {
        var x = FromFixed(raw);
        switch (reg)
        {
            case VPitch: v.Freq = Math.Clamp(NoteFrequency(x), 1, _rate * 0.45); break;
            case VVolume: v.Volume = Math.Clamp(x / 100.0, 0, 1); break;
            case VPan: v.Pan = Math.Clamp(x / 100.0, -1, 1); break;
            case VWave: v.Wave = raw <= (uint)Wave.PulseSawTriangle ? (Wave)raw : Wave.Reserved; break;
            case VOsc2:
                var w2 = (int)(raw & 0xFF) - 1;
                v.Osc2Wave = w2 is >= 0 and <= (int)Wave.PulseSawTriangle ? (Wave)w2 : null;
                v.Osc2Mode = ((raw >> 8) & 3) switch { 1 => Osc2Mode.Ring, 2 => Osc2Mode.Sync, _ => Osc2Mode.Mix };
                break;
            case VOsc2Pitch: v.Osc2Ratio = Math.Pow(2, Math.Clamp(x, -9600, 9600) / 100.0 / 12.0); break;
            case VOsc2Mix: v.Osc2Mix = Math.Clamp(x / 100.0, 0, 1); break;
            case VPulseWidth: v.PulseWidth = Math.Clamp(x / 100.0, 0.01, 0.99); break;
            case VPwmDepth: v.PwmDepth = Math.Clamp(x / 100.0, 0, 0.49); break;
            case VPwmRate: v.PwmRate = Math.Max(0, x); break;
            case VAttack: v.Attack = Math.Max(0, x) / 1000.0; break;
            case VDecay: v.Decay = Math.Max(0, x) / 1000.0; break;
            case VSustain: v.Sustain = Math.Clamp(x / 100.0, 0, 1); break;
            case VRelease: v.Release = Math.Max(0, x) / 1000.0; break;
            case VFilter:
                v.Filter = (FilterMode)(raw & 3);
                v.FilterOuts = (int)(raw >> 4 & 7);
                v.LedFilter = (raw & 0x100) != 0;
                break;
            case VCutoff: v.Cutoff = Math.Clamp(x, 20, 18000); break;
            case VResonance: v.Resonance = Math.Clamp(x / 100.0, 0, 0.98); break;
            case VFenvDepth: v.FilterEnvDepth = Math.Clamp(x, -18000, 18000); break;
            case VFenvAttack: v.FilterEnvAttack = Math.Max(0, x) / 1000.0; break;
            case VFenvDecay: v.FilterEnvDecay = Math.Max(1, x) / 1000.0; break;
            case VVibDepth: v.VibratoDepth = Math.Max(0, x) / 100.0; break;
            case VVibRate: v.VibratoRate = Math.Max(0, x); break;
            case VModSource:
                v.RingSource = Source(raw & 0xFF);
                v.SyncSource = Source((raw >> 8) & 0xFF);
                foreach (var each in _voices) each.Modulates = false;
                foreach (var each in _voices)
                {
                    if (each.RingSource >= 0) _voices[each.RingSource].Modulates = true;
                    if (each.SyncSource >= 0) _voices[each.SyncSource].Modulates = true;
                }
                break;
            case VEnvCurve: v.SidCurve = (raw & 1) != 0; break;
            case VEchoTime: v.EchoTime = Math.Clamp(x, 1, MaxEchoSeconds * 1000) / 1000.0; break;
            case VEchoFeedback: v.EchoFeedback = Math.Clamp(x / 100.0, 0, 0.9); break;
            case VEchoMix:
                var mix = Math.Clamp(x / 100.0, 0, 1);
                if (v.EchoMix <= 0 && mix > 0) Array.Clear(v.EchoBuffer); // a new echo starts empty
                v.EchoMix = mix;
                break;
            case VSampleAddr:
                if (raw != v.SampleAddr) v.SamplePos = 0; // another sample: from the start
                v.SampleAddr = raw;
                break;
            case VSampleLength: v.SampleLength = (int)Math.Min(raw, int.MaxValue); break;
            case VLoopStart: v.LoopStart = (int)Math.Min(raw, int.MaxValue); break;
            case VLoopEnd: v.LoopEnd = (int)Math.Min(raw, int.MaxValue); break;
            case VSampleRate: v.SampleRate = Math.Min(raw, 1_000_000); break;
            case VSampleNote: v.SampleBaseFreq = NoteFrequency(Math.Clamp(x, 0, 127)); break;
            case VSampleFormat: v.SampleFormat = raw is 1 or 2 ? (int)raw : 0; break;
            case VSamplePos: v.SamplePos = raw; break;
            case VLfo1: case VLfo1Rate: case VLfo1Depth: case VLfo1Delay: v.Lfos[0] = Lfo(v, VLfo1); break;
            case VLfo2: case VLfo2Rate: case VLfo2Depth: case VLfo2Delay: v.Lfos[1] = Lfo(v, VLfo2); break;
            case VReverbSend: v.ReverbSend = Math.Clamp(x / 100.0, 0, 1); UpdateSends(); break;
            case VDelaySend: v.DelaySend = Math.Clamp(x / 100.0, 0, 1); UpdateSends(); break;
        }
    }

    // As UpdateTrackVoice in ChiptuneSynth
    private static double NoteFrequency(double semitones) => 440.0 * Math.Pow(2, (semitones - 69) / 12.0);

    private static int Source(uint field) => field is >= 1 and <= Voices ? (int)field - 1 : -1;

    private static LfoSettings? Lfo(Voice v, uint reg)
    {
        var mode = v.Regs[reg / 4];
        var target = (LfoTarget)Math.Min((mode >> 8) & 0xFF, (uint)LfoTarget.Pan);
        var depthIn = FromFixed(v.Regs[reg / 4 + 2]);
        if (target == LfoTarget.Off || depthIn == 0) return null;
        var shape = (LfoShape)Math.Min(mode & 0xFF, (uint)LfoShape.Random);
        // As MakeLfo in ChiptuneSynth: cents become semitones, percent becomes 0–1
        var depth = target switch
        {
            LfoTarget.Pitch or LfoTarget.Osc2Pitch => Math.Clamp(depthIn, -4800, 4800) / 100.0,
            LfoTarget.Cutoff => Math.Clamp(depthIn, -96, 96),
            LfoTarget.PulseWidth => Math.Clamp(depthIn, -49, 49) / 100.0,
            _ => Math.Clamp(depthIn, -100, 100) / 100.0,
        };
        return new LfoSettings(shape, target, Math.Clamp(FromFixed(v.Regs[reg / 4 + 1]), 0, 100), depth,
            Math.Max(0, FromFixed(v.Regs[reg / 4 + 3])) / 1000.0, (mode & 0x1_0000) != 0);
    }

    private static uint SubRegister(uint value, uint offset, int size)
    {
        var shift = (4 - (int)(offset & 3) - size) * 8;
        return shift < 0 ? 0 : (value >> shift) & (size == 4 ? 0xFFFF_FFFF : (1u << (size * 8)) - 1);
    }

    private static uint Merge(uint current, uint offset, uint value, int size)
    {
        var shift = (4 - (int)(offset & 3) - size) * 8;
        if (shift < 0) return current;
        var mask = (size == 4 ? 0xFFFF_FFFF : (1u << (size * 8)) - 1) << shift;
        return (current & ~mask) | ((value << shift) & mask);
    }

    // ── Rendering ────────────────────────────────────────────────────

    private void CatchUp()
    {
        if (Clock is { } clock)
            RenderTo(Math.Min(clock(), _hold));
    }

    /// <summary>
    /// Holds the sound at sample <paramref name="sample"/> in the frame: changes land there
    /// until <see cref="Release"/> is called. Used for the timer's audio sync.
    /// </summary>
    public void Hold(int sample)
    {
        RenderTo(sample);
        _hold = Math.Max(sample, _position);
    }

    public void Release() => _hold = int.MaxValue;

    /// <summary>The sound is waiting for the timer interrupt to be acknowledged.</summary>
    public bool Held => _hold != int.MaxValue;

    /// <summary>The samples a voice's scope keeps (a power of two).</summary>
    public const int ScopeLength = 1024;

    /// <summary>The loudest a voice has been since the last call (−1…1 is full scale), for a meter. It starts again from 0.</summary>
    public double TakePeak(int voice)
    {
        var v = _voices[voice];
        var peak = v.Peak;
        v.Peak = 0;
        return peak;
    }

    /// <summary>A voice's latest samples, the oldest first, into <paramref name="dest"/> (at most <see cref="ScopeLength"/>).
    /// Only what it renders: reading it changes nothing in the sound.</summary>
    public void ReadScope(int voice, Span<float> dest)
    {
        var v = _voices[voice];
        var n = Math.Min(dest.Length, ScopeLength);
        var from = (v.ScopeAt - n) & (ScopeLength - 1);
        for (var i = 0; i < n; i++) dest[i] = v.Scope[(from + i) & (ScopeLength - 1)];
    }

    /// <summary>Renders up to sample <paramref name="target"/> in the current frame.</summary>
    public void RenderTo(int target)
    {
        target = Math.Min(target, SamplesPerFrame);
        for (; _position < target; _position++)
        {
            RenderFrame(out var left, out var right);
            _buffer[_position * 2] = (float)SoftClip(left * _master * _mixMaster);
            _buffer[_position * 2 + 1] = (float)SoftClip(right * _master * _mixMaster);
            if (Math.Abs(_buffer[_position * 2]) > _mixPeakL) _mixPeakL = Math.Abs(_buffer[_position * 2]);
            if (Math.Abs(_buffer[_position * 2 + 1]) > _mixPeakR) _mixPeakR = Math.Abs(_buffer[_position * 2 + 1]);
            Tap(_buffer[_position * 2], _buffer[_position * 2 + 1]);
        }
    }

    /// <summary>Renders the rest of the frame. After that the next frame starts from sample 0.</summary>
    public void EndFrame()
    {
        RenderTo(SamplesPerFrame);
        _position = 0;
        _hold = int.MaxValue;
    }

    private void RenderFrame(out double left, out double right)
    {
        left = right = 0;
        double revL = 0, revR = 0, delL = 0, delR = 0;
        for (var i = 0; i < _voices.Length; i++)
        {
            var v = _voices[i];
            var s = RenderVoice(v);
            var level = Math.Abs(s);
            if (level > v.Peak) v.Peak = level;
            v.Scope[v.ScopeAt] = (float)s;
            v.ScopeAt = (v.ScopeAt + 1) & (ScopeLength - 1);
            s *= Mix(i);                                    // the mixer's fader (its sends after it, too)
            Meter(i, s);
            // In the centre as loud on both sides as in mono; towards a side the other side fades out
            var pan = v.PanNow;
            var l = pan > 0 ? s * (1 - pan) : s;
            var r = pan < 0 ? s * (1 + pan) : s;
            left += l;
            right += r;
            if (v.ReverbSend > 0)
            {
                revL += l * v.ReverbSend;
                revR += r * v.ReverbSend;
            }
            if (v.DelaySend > 0)
            {
                delL += l * v.DelaySend;
                delR += r * v.DelaySend;
            }
        }
        _ym.Next(out var ymLeft, out var ymRight);
        left += ymLeft;
        right += ymRight;
        for (var c = 0; c < 3; c++)
        {
            Meter(MixYm + c, _ym.ChannelPeak[c]);
            _ym.ChannelPeak[c] = 0;
        }
        if (_sendingVoices > 0 || _effectTail > 0 || StreamPlaying)
            Effects(ref left, ref right, revL, revR, delL, delR);
    }

    private static double SoftClip(double x)
    {
        var a = Math.Abs(x);
        if (a <= 0.75) return x;
        return Math.Sign(x) * (0.75 + 0.25 * Math.Tanh((a - 0.75) / 0.25));
    }

    // The voice and its echo, which carries on after the note has ended
    private double RenderVoice(Voice v)
    {
        var dry = RenderDry(v);
        if (v.EchoMix <= 0) return dry;
        var buffer = v.EchoBuffer;
        var delay = Math.Clamp((int)(v.EchoTime * _rate), 1, buffer.Length - 1);
        var read = v.EchoPos - delay;
        if (read < 0) read += buffer.Length;
        double wet = buffer[read];
        buffer[v.EchoPos] = (float)(dry + wet * v.EchoFeedback);
        if (++v.EchoPos >= buffer.Length) v.EchoPos = 0;
        return dry + wet * v.EchoMix;
    }

    private double RenderDry(Voice v)
    {
        if (v.Stage == EnvStage.Idle)
        {
            // silent, but its oscillator runs on while it rings or syncs another voice, as the SID's do
            v.Wrapped = false;
            if (v.Modulates)
            {
                v.Phase += Math.Min(v.Freq * _dt, 0.5);
                v.Wrapped = v.Phase >= 1.0;
                if (v.Wrapped) v.Phase -= 1.0;
            }
            return 0;
        }

        var dt = _dt;
        // Volume without crackle when it changes; a silent voice gets its volume at once
        if (v.Env < 1e-4) v.Gain = v.Volume;
        else v.Gain += (v.Volume - v.Gain) * _gainSmooth;

        var mod = NextModulation(v, dt);
        v.PanNow = Math.Clamp(v.Pan + mod.Pan, -1, 1);
        var semis = mod.Semis;
        if (v.VibratoDepth > 0)
        {
            v.LfoPhase += v.VibratoRate * dt;
            if (v.LfoPhase >= 1) v.LfoPhase -= 1;
            semis += v.VibratoDepth * Math.Sin(2 * Math.PI * v.LfoPhase);
        }

        var freq = semis == 0 ? v.Freq : v.Freq * Math.Pow(2, semis / 12.0);
        var inc = Math.Min(freq * dt, 0.5);

        if (v.SyncSource >= 0 && _voices[v.SyncSource].Wrapped) v.Phase = 0;

        // Oscillator 2 as a modulator: the first one restarts when it goes round (sync)
        // or is turned upside down in its second half (ring)
        var ring = false;
        if (v.Osc2Mode != Osc2Mode.Mix)
        {
            var ratio = mod.Osc2Semis == 0 ? v.Osc2Ratio : v.Osc2Ratio * Math.Pow(2, mod.Osc2Semis / 12.0);
            v.Osc2Phase += Math.Min(freq * ratio * dt, 0.5);
            var wrapped = v.Osc2Phase >= 1.0;
            if (wrapped) v.Osc2Phase -= 1.0;
            if (v.Osc2Mode == Osc2Mode.Sync && wrapped) v.Phase = 0;
            ring = v.Osc2Mode == Osc2Mode.Ring && v.Osc2Phase >= 0.5;
        }

        var t = v.Phase;
        var width = v.Wave == Wave.Square ? 0.5 : v.PulseWidth;
        if (v.PwmDepth > 0 && v.PwmRate > 0)
        {
            v.PwmPhase += v.PwmRate * dt;
            if (v.PwmPhase >= 1) v.PwmPhase -= 1;
            if (v.Wave != Wave.Square) width += v.PwmDepth * Math.Sin(2 * Math.PI * v.PwmPhase);
        }
        width = Math.Clamp(width + mod.PulseWidth, 0.01, 0.99);
        var sample = v.SampleFormat != 0 ? NextSampleFrame(v, freq)
            : Oscillator(v.Wave, t, inc, width, ref v.NoiseClock, ref v.Lfsr, ref v.NoiseOut);

        if (ring) sample = -sample;

        if (v.Osc2Mode == Osc2Mode.Mix && v.Osc2Wave is { } wave2)
        {
            var ratio = mod.Osc2Semis == 0 ? v.Osc2Ratio : v.Osc2Ratio * Math.Pow(2, mod.Osc2Semis / 12.0);
            var inc2 = Math.Min(freq * ratio * dt, 0.5);
            var width2 = wave2 == Wave.Square ? 0.5 : width;
            var s2 = Oscillator(wave2, v.Osc2Phase, inc2, width2, ref v.NoiseClock2, ref v.Lfsr2, ref v.NoiseOut2);
            v.Osc2Phase += inc2;
            if (v.Osc2Phase >= 1.0) v.Osc2Phase -= 1.0;
            var mix = Math.Clamp(v.Osc2Mix + mod.Mix, 0, 1);
            sample = sample * (1 - mix) + s2 * mix;
        }

        if (v.RingSource >= 0 && _voices[v.RingSource].Phase >= 0.5) sample = -sample;

        v.Phase += inc;
        v.Wrapped = v.Phase >= 1.0;
        if (v.Wrapped) v.Phase -= 1.0;

        sample *= NextEnvelope(v, dt) * v.Gain * mod.Volume;
        if (v.LedFilter) sample = Led(v, sample);
        if (v.Filter != FilterMode.Off || v.FilterOuts != 0)
            sample = ApplyFilter(v, sample, NextFilterEnvelope(v, dt), mod.Cutoff, mod.Resonance);
        return sample;
    }

    // The sample at its position, smoothed between frames; the position moves at the note's rate
    private double NextSampleFrame(Voice v, double freq)
    {
        var length = v.SampleLength;
        var pos = v.SamplePos;
        if (pos < 0 || pos >= length) return 0;
        var loops = v.LoopEnd > v.LoopStart && v.LoopStart < length;
        var loopEnd = Math.Min(v.LoopEnd, length);
        var i = (int)pos;
        var frac = pos - i;
        var a = SampleAt(v, i);
        var b = i + 1 < length && !(loops && i + 1 >= loopEnd) ? SampleAt(v, i + 1) : loops ? SampleAt(v, v.LoopStart) : 0;
        pos += v.SampleRate / _rate * freq / v.SampleBaseFreq;
        if (loops && pos >= loopEnd)
            pos = v.LoopStart + (pos - loopEnd) % (loopEnd - v.LoopStart);
        v.SamplePos = pos;
        return a + (b - a) * frac;
    }

    private double SampleAt(Voice v, int frame)
    {
        if (v.SampleFormat == 1)
        {
            var addr = (long)v.SampleAddr + frame;
            return addr < _ram.Length ? (sbyte)_ram[addr] / 128.0 : 0;
        }
        var a2 = (long)v.SampleAddr + frame * 2L;
        return a2 + 1 < _ram.Length ? (short)(_ram[a2] << 8 | _ram[a2 + 1]) / 32768.0 : 0;
    }

    private static double Oscillator(Wave wave, double t, double inc, double width,
                                     ref double noiseClock, ref int lfsr, ref double noiseOut)
    {
        switch (wave)
        {
            case Wave.Square:
                return PulseWave(t, inc, 0.5);
            case Wave.Pulse:
                return PulseWave(t, inc, width);
            case Wave.Triangle:
                return t < 0.5 ? 4.0 * t - 1.0 : 3.0 - 4.0 * t;
            case Wave.Sawtooth:
                return 2.0 * t - 1.0 - PolyBlep(t, inc);
            case Wave.Sine:
                return Math.Sin(2 * Math.PI * t);
            case Wave.Noise:
            {
                // A 15-bit shift register as on the NES, clocked in step with the pitch
                noiseClock += inc * 16;
                while (noiseClock >= 1)
                {
                    noiseClock -= 1;
                    var bit = (lfsr ^ (lfsr >> 1)) & 1;
                    lfsr = (lfsr >> 1) | (bit << 14);
                    noiseOut = (lfsr & 1) != 0 ? 1.0 : -1.0;
                }
                return noiseOut;
            }
            case Wave.PulseSaw:
            case Wave.PulseTriangle:
            case Wave.SawTriangle:
            case Wave.PulseSawTriangle:
                return Combined(wave, t, width) - CombinedMean(wave, width);
            default:
                return 0;
        }
    }

    // The SID's combined waveforms: the waves' 12-bit values ANDed, −1 – 1
    private static double Combined(Wave wave, double t, double width)
    {
        var saw = Math.Min(4095, (int)(t * 4096));
        var tri = Math.Min(4095, (int)((t < 0.5 ? t : 1 - t) * 8192));
        var pulse = t < width ? 4095 : 0;
        var v = wave switch
        {
            Wave.PulseSaw => pulse & saw,
            Wave.PulseTriangle => pulse & tri,
            Wave.SawTriangle => saw & tri,
            _ => pulse & saw & tri,
        };
        return v / 2047.5 - 1;
    }

    private static readonly System.Collections.Concurrent.ConcurrentDictionary<int, double> CombinedMeans = new();

    private static double CombinedMean(Wave wave, double width)
    {
        var w = (int)Math.Round(Math.Clamp(width, 0, 1) * 256);
        return CombinedMeans.GetOrAdd((int)wave << 10 | w, _ =>
        {
            double sum = 0;
            for (var i = 0; i < 1024; i++) sum += Combined(wave, (i + 0.5) / 1024, w / 256.0);
            return sum / 1024;
        });
    }

    private static double PulseWave(double t, double inc, double width)
    {
        var s = t < width ? 1.0 : -1.0;
        s += PolyBlep(t, inc);
        var t2 = t - width;
        if (t2 < 0) t2 += 1;
        s -= PolyBlep(t2, inc);
        return s;
    }

    private static double PolyBlep(double t, double dt)
    {
        if (t < dt) { var x = t / dt; return x + x - x * x - 1.0; }
        if (t > 1.0 - dt) { var x = (t - 1.0) / dt; return x * x + x + x + 1.0; }
        return 0;
    }

    private double NextEnvelope(Voice v, double dt)
    {
        switch (v.Stage)
        {
            case EnvStage.Attack:
                v.Env += v.Attack > 0 ? dt / v.Attack : 1;
                if (v.Env >= 1) { v.Env = 1; v.Stage = EnvStage.Decay; }
                break;
            case EnvStage.Decay:
                v.Env -= v.Decay <= 0 ? 1 : v.SidCurve ? dt / v.Decay * SidSlope(v.Env) : dt / v.Decay * (1 - v.Sustain);
                if (v.Env <= v.Sustain) { v.Env = v.Sustain; v.Stage = EnvStage.Sustain; }
                break;
            case EnvStage.Sustain:
                v.Env += (v.Sustain - v.Env) * _sustainSmooth;
                break;
            case EnvStage.Release:
                v.Env -= v.Release <= 0 ? 1 : v.SidCurve ? dt / v.Release * SidSlope(v.Env) : dt / v.Release;
                if (v.Env <= 0) { v.Env = 0; v.Stage = EnvStage.Idle; }
                break;
        }
        return v.Env;
    }

    /// <summary>
    /// The SID's decay and release: a step down each time its rate's counter goes round, but at levels
    /// below 94, 55, 27, 15 and 7 (of 255) only every 2nd, 4th, 8th, 16th and 30th time. From full to
    /// silent is 756 rounds, the time set; this is how much of full it falls in that time at <paramref name="env"/>.
    /// </summary>
    private static double SidSlope(double env)
    {
        var level = env * 255;
        var every = level > 93 ? 1 : level > 54 ? 2 : level > 26 ? 4 : level > 14 ? 8 : level > 6 ? 16 : 30;
        return 756.0 / 255 / every;
    }

    private static double NextFilterEnvelope(Voice v, double dt)
    {
        if (v.FilterEnvDepth == 0) return 0;
        if (v.FilterEnvRising)
        {
            v.FilterEnv += v.FilterEnvAttack > 0 ? dt / v.FilterEnvAttack : 1;
            if (v.FilterEnv >= 1) { v.FilterEnv = 1; v.FilterEnvRising = false; }
        }
        else
            v.FilterEnv *= Math.Exp(-3.0 * dt / v.FilterEnvDecay);
        return v.FilterEnv * v.FilterEnvDepth;
    }

    // A state variable filter (TPT), stable even when the cut-off changes all the time
    private double ApplyFilter(Voice v, double x, double envOffset, double cutoffFactor, double resonanceAdd)
    {
        v.SmoothCutoff += (v.Cutoff - v.SmoothCutoff) * _cutoffSmooth;
        var cutoff = Math.Clamp((v.SmoothCutoff + envOffset) * cutoffFactor, 20, _rate * 0.45);
        var g = Math.Tan(Math.PI * cutoff / _rate);
        var k = 2.0 - 2.0 * Math.Clamp(v.Resonance + resonanceAdd, 0, 0.98);
        var a1 = 1.0 / (1.0 + g * (g + k));
        var a2 = g * a1;
        var a3 = g * a2;
        var v3 = x - v.Ic2;
        var v1 = a1 * v.Ic1 + a2 * v3;
        var v2 = v.Ic2 + a2 * v.Ic1 + a3 * v3;
        v.Ic1 = 2 * v1 - v.Ic1;
        v.Ic2 = 2 * v2 - v.Ic2;
        if (v.FilterOuts != 0)
            return ((v.FilterOuts & 1) != 0 ? v2 : 0) + ((v.FilterOuts & 2) != 0 ? v1 : 0)
                 + ((v.FilterOuts & 4) != 0 ? x - k * v1 - v2 : 0);
        return v.Filter switch
        {
            FilterMode.Low => v2,
            FilterMode.Band => v1,
            FilterMode.High => x - k * v1 - v2,
            _ => x,
        };
    }

    // The Amiga's "LED" filter: a Butterworth low-pass at 3275 Hz
    private (double, double, double, double, double) Butterworth(double fc)
    {
        double k = Math.Tan(Math.PI * fc / _rate), q = Math.Sqrt(0.5);
        var norm = 1 / (1 + k / q + k * k);
        var b0 = k * k * norm;
        return (b0, 2 * b0, b0, 2 * (k * k - 1) * norm, (1 - k / q + k * k) * norm);
    }

    private double Led(Voice v, double x)
    {
        var (b0, b1, b2, a1, a2) = _led;
        var y = b0 * x + b1 * v.LedIn1 + b2 * v.LedIn2 - a1 * v.Led1 - a2 * v.Led2;
        v.LedIn2 = v.LedIn1; v.LedIn1 = x;
        v.Led2 = v.Led1; v.Led1 = y;
        return y;
    }

    // ── LFOs ─────────────────────────────────────────────────────────

    private sealed record LfoSettings(LfoShape Shape, LfoTarget Target, double Rate, double Depth, double Delay, bool Retrigger);

    private struct Modulation
    {
        public double Semis, Volume, Cutoff, Resonance, PulseWidth, Osc2Semis, Mix, Pan;
    }

    private static double LfoWave(LfoShape shape, double phase, double random) => shape switch
    {
        LfoShape.Triangle => phase < 0.5 ? 4 * phase - 1 : 3 - 4 * phase,
        LfoShape.Square => phase < 0.5 ? 1 : -1,
        LfoShape.SawUp => 2 * phase - 1,
        LfoShape.SawDown => 1 - 2 * phase,
        LfoShape.Random => random,
        _ => Math.Sin(2 * Math.PI * phase),
    };

    private double NextLfoRandom()
    {
        _lfoSeed ^= _lfoSeed << 13; _lfoSeed ^= _lfoSeed >> 17; _lfoSeed ^= _lfoSeed << 5;
        return _lfoSeed / (double)uint.MaxValue * 2 - 1;
    }

    private Modulation NextModulation(Voice v, double dt)
    {
        var m = new Modulation { Volume = 1, Cutoff = 1 };
        for (var k = 0; k < 2; k++)
        {
            var l = v.Lfos[k];
            if (l is null) continue;
            v.LfoPhases[k] += l.Rate * dt;
            if (v.LfoPhases[k] >= 1)
            {
                v.LfoPhases[k] -= Math.Floor(v.LfoPhases[k]);
                v.LfoRandom[k] = NextLfoRandom();
            }
            var fade = l.Delay > 0 ? Math.Min(1, v.LfoTime / l.Delay) : 1;
            var wave = LfoWave(l.Shape, v.LfoPhases[k], v.LfoRandom[k]);
            var x = wave * fade;
            switch (l.Target)
            {
                case LfoTarget.Pitch: m.Semis += x * l.Depth; break;
                case LfoTarget.Volume: m.Volume *= 1 - l.Depth * fade * (1 - wave) / 2; break;
                case LfoTarget.Cutoff: m.Cutoff *= Math.Pow(2, x * l.Depth / 12); break;
                case LfoTarget.Resonance: m.Resonance += x * l.Depth; break;
                case LfoTarget.PulseWidth: m.PulseWidth += x * l.Depth; break;
                case LfoTarget.Osc2Pitch: m.Osc2Semis += x * l.Depth; break;
                case LfoTarget.Osc2Mix: m.Mix += x * l.Depth; break;
                case LfoTarget.Pan: m.Pan += x * l.Depth; break;
            }
        }
        v.LfoTime += dt;
        return m;
    }

    // ── A voice ───────────────────────────────────────────────────────

    private sealed class Voice(int echoLength)
    {
        public readonly uint[] Regs = new uint[VoiceStride / 4];

        // For a tracker's meters and scopes: the loudest sample since it was last read, and the latest ones
        public double Peak;
        public readonly float[] Scope = new float[ScopeLength];
        public int ScopeAt;

        // Settings, from the registers
        public Wave Wave;
        public double Freq, Volume, Pan, PulseWidth, PwmDepth, PwmRate;
        public double Attack, Decay, Sustain, Release;
        public FilterMode Filter;
        public int FilterOuts;
        public bool LedFilter, SidCurve;
        public double Cutoff, Resonance, FilterEnvDepth, FilterEnvAttack, FilterEnvDecay;
        public double VibratoDepth, VibratoRate;
        public int RingSource, SyncSource;
        public Wave? Osc2Wave;
        public double Osc2Ratio, Osc2Mix;
        public Osc2Mode Osc2Mode;
        public readonly LfoSettings?[] Lfos = new LfoSettings?[2];
        public double EchoTime, EchoFeedback, EchoMix;
        public uint SampleAddr;
        public int SampleLength, LoopStart, LoopEnd, SampleFormat;
        public double SampleRate, SampleBaseFreq;
        public double ReverbSend, DelaySend;

        // State
        public double Phase;
        public bool Wrapped, Modulates;
        public int Lfsr, Lfsr2;
        public double NoiseClock, NoiseOut, NoiseClock2, NoiseOut2;
        public EnvStage Stage;
        public double Env, Gain;
        public double LfoPhase, PwmPhase, Osc2Phase;
        public readonly double[] LfoPhases = new double[2], LfoRandom = new double[2];
        public double LfoTime;
        public readonly float[] EchoBuffer = new float[echoLength];
        public int EchoPos;
        public double PanNow, SamplePos;
        public double Ic1, Ic2, SmoothCutoff, FilterEnv;
        public bool FilterEnvRising;
        public double Led1, Led2, LedIn1, LedIn2;

        /// <summary>The values after reset, the same as a new voice in ChiptuneSynth.</summary>
        public void Reset()
        {
            Array.Clear(Regs);
            Set(VPitch, 60); Set(VVolume, 30); Set(VPulseWidth, 25);
            Set(VAttack, 20); Set(VDecay, 50); Set(VSustain, 70); Set(VRelease, 100);
            Set(VCutoff, 2000); Set(VFenvAttack, 5); Set(VFenvDecay, 200); Set(VVibRate, 6);
            Set(VOsc2Mix, 50); Set(VEchoTime, 300); Set(VEchoFeedback, 40);
            Regs[VSampleRate / 4] = 44_100; Set(VSampleNote, 60);

            Wave = Wave.Square; Freq = NoteFrequency(60); Volume = 0.3; Pan = 0; PulseWidth = 0.25; PwmDepth = PwmRate = 0;
            Attack = 0.02; Decay = 0.05; Sustain = 0.7; Release = 0.1;
            Filter = FilterMode.Off; FilterOuts = 0; LedFilter = SidCurve = false; Cutoff = 2000; Resonance = 0;
            FilterEnvDepth = 0; FilterEnvAttack = 0.005; FilterEnvDecay = 0.2;
            VibratoDepth = 0; VibratoRate = 6; RingSource = SyncSource = -1;
            Osc2Wave = null; Osc2Ratio = 1; Osc2Mix = 0.5; Osc2Mode = Osc2Mode.Mix;
            Lfos[0] = Lfos[1] = null;
            EchoTime = 0.3; EchoFeedback = 0.4; EchoMix = 0;
            SampleAddr = 0; SampleLength = LoopStart = LoopEnd = SampleFormat = 0;
            SampleRate = 44_100; SampleBaseFreq = NoteFrequency(60);
            ReverbSend = DelaySend = 0;

            Phase = 0; Wrapped = Modulates = false; Lfsr = Lfsr2 = 1;
            NoiseClock = NoiseClock2 = 0; NoiseOut = NoiseOut2 = 1;
            Stage = EnvStage.Idle; Env = 0; Gain = 0.3;
            LfoPhase = PwmPhase = Osc2Phase = 0;
            Array.Clear(LfoPhases); Array.Clear(LfoRandom); LfoTime = 0;
            Array.Clear(EchoBuffer); EchoPos = 0;
            PanNow = 0; SamplePos = 0;
            Ic1 = Ic2 = 0; SmoothCutoff = 2000; FilterEnv = 0; FilterEnvRising = false;
            Led1 = Led2 = LedIn1 = LedIn2 = 0;
        }

        private void Set(uint reg, double value) => Regs[reg / 4] = ToFixed(value);
    }
}
