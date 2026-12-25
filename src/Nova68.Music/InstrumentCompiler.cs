using System.Globalization;
using Nova68.Core;

namespace Nova68.Music;

/// <summary>A sample, decoded as in AMOS Like Basic.</summary>
/// <param name="Frames">The frames, −1 – 1 (mono).</param>
/// <param name="Rate">The sample's own rate in Hz.</param>
/// <param name="Bytes8">If the file was 8-bit mono: the frames as signed 8 bits, otherwise null.</param>
public sealed record SampleData(float[] Frames, int Rate, sbyte[]? Bytes8 = null);

public sealed record TableStep(int? Wave, double Offset, double? PulseWidth, double? Osc2);

public sealed record Envelope(int[] Ticks, int[] Levels, int Sustain, int LoopStart, int LoopEnd);

/// <summary>An instrument precomputed for Nova 68, the way CompileInstrument in AMOS Like Basic does it.</summary>
public sealed class CompiledInstrument
{
    public const int FlagSample = 1, FlagVolumeEnvelope = 2, FlagPanEnvelope = 4,
        FlagLfo1Sync = 8, FlagLfo2Sync = 16, FlagEchoSync = 32;

    /// <summary>The first voice register in the image ($10, WAVE) and the number of registers (up to $AC).</summary>
    public const uint FirstRegister = Audio.VWave;
    public const int RegisterCount = (int)((Audio.VLfo2Delay + 4 - Audio.VWave) / 4);

    public string Name = "";
    public int Flags;
    public int DefaultVolume;
    public double Volume;
    public double PanPercent;
    public double FadeOutMs;
    public int Lfo1SyncRows, Lfo2SyncRows, EchoSyncRows;
    public int Choke;                                   // the choke group, 0 none
    public int GatePercent, AccentPercent;              // how much of its row a note is held (0: until let go); X00
    public double GlideMs;                              // Z00
    public int Pad;                                     // a drum kit's sound: its pad, 1–16, 0 none (SongWriter)
    public TableStep[] Table = [];
    public int TableLoop = -1;
    public Envelope? VolumeEnvelope, PanEnvelope;
    public SampleData? Sample;

    /// <summary>The voice registers $10–$AC as they are to be written, except SMP_ADDR, which is set when the sample has its place.</summary>
    public readonly uint[] Registers = new uint[RegisterCount];

    public uint this[uint register]
    {
        get => Registers[(register - FirstRegister) / 4];
        set => Registers[(register - FirstRegister) / 4] = value;
    }
}

public static class InstrumentCompiler
{
    private const double MinAttackMs = 1.5;

    public static uint Fixed(double x) => (uint)(int)Math.Clamp(Math.Round(x * 65536.0), int.MinValue, int.MaxValue);

    public static int ParseWave(string? wave) => (wave ?? "").Trim().ToUpperInvariant() switch
    {
        "SQUARE" => (int)Audio.Wave.Square,
        "TRIANGLE" => (int)Audio.Wave.Triangle,
        "SAWTOOTH" or "SAW" => (int)Audio.Wave.Sawtooth,
        "NOISE" or "DRUMS" => (int)Audio.Wave.Noise, // drums become noise, as in CompileInstrument
        "PULSE" => (int)Audio.Wave.Pulse,
        "SINE" => (int)Audio.Wave.Sine,
        "PULSESAW" => (int)Audio.Wave.PulseSaw,
        "PULSETRI" or "PULSETRIANGLE" => (int)Audio.Wave.PulseTriangle,
        "SAWTRI" or "SAWTRIANGLE" => (int)Audio.Wave.SawTriangle,
        "PULSESAWTRI" or "PULSESAWTRIANGLE" => (int)Audio.Wave.PulseSawTriangle,
        _ => (int)Audio.Wave.Square,
    };

    private static uint FilterMode(string? mode) => (mode ?? "").Trim().ToUpperInvariant() switch
    {
        "LOW" or "LOWPASS" or "LP" => 1,
        "HIGH" or "HIGHPASS" or "HP" => 2,
        "BAND" or "BANDPASS" or "BP" => 3,
        _ => 0,
    };

    /// <param name="src">The instrument from the song.</param>
    /// <param name="number">The instrument's number from 1, for error messages.</param>
    /// <param name="loadSample">Fetches a sample from the path in the instrument, null if it is missing.</param>
    public static CompiledInstrument Compile(TrackerInstrument src, int number, Func<string, SampleData?> loadSample)
    {
        var steps = (src.Table ?? []).Select(t => ParseTableStep(t, number)).ToArray();
        var env = (src.Envelope ?? []).Where(p => p != null).OrderBy(p => p.Tick).ToList();
        var points = env.Count >= 2;
        var pan = (src.PanEnvelope ?? []).Where(p => p != null).OrderBy(p => p.Tick).ToList();
        var sample = (src.Wave ?? "").Equals("Sample", StringComparison.OrdinalIgnoreCase) && !string.IsNullOrWhiteSpace(src.Sample)
            ? loadSample(src.Sample) ?? new SampleData([], 44100) : null;
        var length = sample?.Frames.Length ?? 0;

        var c = new CompiledInstrument
        {
            Name = src.Name ?? "",
            DefaultVolume = Math.Clamp(src.DefaultVolume, 0, 64),
            Volume = Math.Clamp(src.Volume, 0, 1),
            PanPercent = Math.Clamp(src.Pan, -100, 100),
            FadeOutMs = Math.Clamp(src.FadeOut, 0, 60000),
            Choke = Math.Clamp(src.Choke, 0, Kits.ChokeGroups),
            GatePercent = (int)Math.Round(Math.Clamp(src.Gate, 0, 100)),
            AccentPercent = (int)Math.Round(Math.Clamp(src.Accent ?? TrackerInstrument.DefaultAccent, 0, 100)),
            GlideMs = Math.Clamp(src.Glide ?? TrackerInstrument.DefaultGlide, 0, 2000),
            Table = steps,
            TableLoop = src.TableLoop < steps.Length ? src.TableLoop : -1,
            Sample = sample,
            VolumeEnvelope = points ? MakeEnvelope(env, src.EnvelopeSustain, src.EnvelopeLoopStart, src.EnvelopeLoopEnd) : null,
            PanEnvelope = pan.Count >= 2 ? MakeEnvelope(pan, src.PanEnvelopeSustain, src.PanEnvelopeLoopStart, src.PanEnvelopeLoopEnd) : null,
        };
        if (sample != null) c.Flags |= CompiledInstrument.FlagSample;
        if (c.VolumeEnvelope != null) c.Flags |= CompiledInstrument.FlagVolumeEnvelope;
        if (c.PanEnvelope != null) c.Flags |= CompiledInstrument.FlagPanEnvelope;

        c[Audio.VWave] = (uint)ParseWave(src.Wave);
        var osc2 = string.IsNullOrWhiteSpace(src.Osc2Wave) || src.Osc2Wave.Trim().Equals("Off", StringComparison.OrdinalIgnoreCase)
            ? 0u : (uint)ParseWave(src.Osc2Wave) + 1;
        var osc2Mode = (src.Osc2Mode ?? "").ToUpperInvariant() switch { "RING" => 1u, "SYNC" => 2u, _ => 0u };
        c[Audio.VOsc2] = osc2 | osc2Mode << 8;
        c[Audio.VOsc2Pitch] = Fixed(Math.Clamp(src.Osc2Semitones, -48, 48) * 100 + Math.Clamp(src.Osc2Detune, -1200, 1200));
        c[Audio.VOsc2Mix] = Fixed(Math.Clamp(src.Osc2Mix, 0, 100));
        c[Audio.VPulseWidth] = Fixed(Math.Clamp(src.PulseWidth, 1, 99));
        c[Audio.VPwmDepth] = Fixed(Math.Clamp(src.PwmDepth, 0, 49));
        c[Audio.VPwmRate] = Fixed(Math.Max(0, src.PwmRate));
        // With a point envelope the voice's own one is only there to start and stop without a click
        c[Audio.VAttack] = Fixed(Math.Max(MinAttackMs, points ? 0 : src.Attack));
        c[Audio.VDecay] = Fixed(points ? 0 : Math.Max(0, src.Decay));
        c[Audio.VSustain] = Fixed(points ? 100 : Math.Clamp(src.Sustain, 0, 100));
        c[Audio.VRelease] = Fixed(points ? 5 : Math.Max(0, src.Release));
        c[Audio.VFilter] = FilterMode(src.Filter);
        if (src.Ladder && c[Audio.VFilter] == 1) c[Audio.VFilter] |= Audio.FilterLadder;
        c[Audio.VCutoff] = Fixed(Math.Clamp(src.Cutoff, 20, 18000));
        c[Audio.VResonance] = Fixed(Math.Clamp(src.Resonance, 0, 98));
        c[Audio.VFenvDepth] = Fixed(Math.Clamp(src.FilterEnvDepth, -18000, 18000));
        c[Audio.VFenvAttack] = Fixed(Math.Max(0, src.FilterEnvAttack));
        c[Audio.VFenvDecay] = Fixed(Math.Max(1, src.FilterEnvDecay));
        c[Audio.VVibDepth] = Fixed(Math.Max(0, src.Vibrato));
        c[Audio.VVibRate] = Fixed(Math.Max(0, src.VibratoRate));
        var ring = src.Ring <= 0 ? 0u : (uint)Math.Clamp(src.Ring - 1, 0, Audio.Voices - 1) + 1;
        var sync = src.Sync <= 0 ? 0u : (uint)Math.Clamp(src.Sync - 1, 0, Audio.Voices - 1) + 1;
        c[Audio.VModSource] = ring | sync << 8;

        c.EchoSyncRows = Math.Clamp(src.EchoSyncRows, 0, 64);
        if (c.EchoSyncRows > 0) c.Flags |= CompiledInstrument.FlagEchoSync;
        c[Audio.VEchoTime] = c.EchoSyncRows > 0 ? 0 : Fixed(Math.Clamp(src.EchoTime, 1, Audio.MaxEchoSeconds * 1000));
        c[Audio.VEchoFeedback] = Fixed(Math.Clamp(src.EchoFeedback, 0, 90));
        c[Audio.VEchoMix] = Fixed(Math.Clamp(src.EchoMix, 0, 100));

        if (sample != null)
        {
            c[Audio.VSampleLength] = (uint)length;
            c[Audio.VLoopStart] = length == 0 ? 0 : (uint)Math.Clamp(src.LoopStart, 0, length - 1);
            c[Audio.VLoopEnd] = length == 0 || src.LoopEnd <= src.LoopStart ? 0 : (uint)Math.Min(src.LoopEnd, length);
            c[Audio.VSampleRate] = (uint)sample.Rate;
            c[Audio.VSampleNote] = Fixed(Math.Clamp(src.SampleNote, 0, 127));
            c[Audio.VSampleFormat] = sample.Bytes8 != null ? 1u : 2u;
        }
        else
        {
            c[Audio.VSampleRate] = 44100;
            c[Audio.VSampleNote] = Fixed(60);
        }

        c.Lfo1SyncRows = Lfo(c, Audio.VLfo1, src.Lfo1, CompiledInstrument.FlagLfo1Sync);
        c.Lfo2SyncRows = Lfo(c, Audio.VLfo2, src.Lfo2, CompiledInstrument.FlagLfo2Sync);
        return c;
    }

    // As MakeLfo: no LFO when the depth is 0 or the target is off
    private static int Lfo(CompiledInstrument c, uint reg, TrackerLfo? l, int syncFlag)
    {
        if (l == null || l.Depth == 0) return 0;
        var target = (l.Target ?? "Off").Replace(" ", "").ToUpperInvariant() switch
        {
            "PITCH" => Audio.LfoTarget.Pitch,
            "VOLUME" => Audio.LfoTarget.Volume,
            "CUTOFF" => Audio.LfoTarget.Cutoff,
            "RESONANCE" => Audio.LfoTarget.Resonance,
            "PULSEWIDTH" => Audio.LfoTarget.PulseWidth,
            "OSC2PITCH" => Audio.LfoTarget.Osc2Pitch,
            "OSC2MIX" => Audio.LfoTarget.Osc2Mix,
            "PAN" => Audio.LfoTarget.Pan,
            _ => Audio.LfoTarget.Off,
        };
        if (target == Audio.LfoTarget.Off) return 0;
        var shape = (l.Shape ?? "Sine").Replace(" ", "").ToUpperInvariant() switch
        {
            "TRIANGLE" => Audio.LfoShape.Triangle,
            "SQUARE" => Audio.LfoShape.Square,
            "SAWUP" or "SAW" => Audio.LfoShape.SawUp,
            "SAWDOWN" => Audio.LfoShape.SawDown,
            "RANDOM" => Audio.LfoShape.Random,
            _ => Audio.LfoShape.Sine,
        };
        var syncRows = Math.Clamp(l.SyncRows, 0, 256);
        if (syncRows > 0) c.Flags |= syncFlag;
        c[reg] = (uint)shape | (uint)target << 8 | (l.Retrigger ? 0x1_0000u : 0);
        c[reg + 4] = syncRows > 0 ? 0 : Fixed(Math.Clamp(l.Rate, 0, 100));
        c[reg + 8] = Fixed(l.Depth);
        c[reg + 12] = Fixed(Math.Max(0, l.Delay));
        return syncRows;
    }

    private static Envelope MakeEnvelope(List<TrackerEnvelopePoint> points, int sustain, int loopStart, int loopEnd)
    {
        var n = points.Count;
        var loopOk = loopStart >= 0 && loopStart <= loopEnd && loopEnd < n;
        return new Envelope(
            points.Select((p, k) => k == 0 ? 0 : Math.Clamp(p.Tick, 0, 65535)).ToArray(),
            points.Select(p => Math.Clamp(p.Level, 0, 64)).ToArray(),
            sustain < n ? sustain : -1,
            loopOk ? loopStart : -1,
            loopOk ? loopEnd : -1);
    }

    /// <summary>"NOISE +24", "PULSE", "-12", "+0.25", "P30", "TRIANGLE 0 P50", "O-12" (osc 2).</summary>
    public static TableStep ParseTableStep(string text, int instrument)
    {
        int? wave = null;
        double offset = 0;
        double? pulse = null, osc2 = null;
        foreach (var word in text.Split([' ', ',', '\t'], StringSplitOptions.RemoveEmptyEntries))
        {
            if (double.TryParse(word, NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out var n))
                offset = Math.Clamp(n, -96, 96);
            else if (word[0] is 'P' or 'p' && word.Length > 1 &&
                     double.TryParse(word[1..], NumberStyles.Float, CultureInfo.InvariantCulture, out var pw))
                pulse = Math.Clamp(pw, 1, 99);
            else if (word[0] is 'O' or 'o' && word.Length > 1 &&
                     double.TryParse(word[1..], NumberStyles.Float, CultureInfo.InvariantCulture, out var o2))
                osc2 = Math.Clamp(o2, -96, 96);
            else if (word.ToUpperInvariant() is "SQUARE" or "PULSE" or "TRIANGLE" or "SAWTOOTH" or "SAW" or "SINE" or "NOISE"
                     or "PULSESAW" or "PULSETRI" or "SAWTRI" or "PULSESAWTRI")
                wave = ParseWave(word);
            else
                throw new FormatException($"Instrument {instrument:X2}: '{text}' is not a table step");
        }
        return new TableStep(wave, offset, pulse, osc2);
    }
}
