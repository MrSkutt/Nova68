using AmosLikeBasic;
using Nova68.Core;

// Jämför Nova 68:s ljudchip med ChiptuneSynth i AMOS Like Basic: samma instrument,
// en ton på rad 0 och tonen släppt på rad 8, båda vid 44,1 kHz. Instrumentet översätts
// till chipets register som CompileInstrument gör det. Resultatet ska vara bit för bit lika.
//
// Kräver att AmosLikeBasic ligger bredvid Nova 68:  dotnet run -c Release
const int Rate = 44100;
const int ReleaseRow = 8, Speed = 6, Tempo = 125;
int tickSamples = (int)(Rate / (Tempo * 0.4));
// ChiptuneSynths första tick-period är ett sampel kortare, så släppet kommer ett sampel tidigt
int releaseAt = ReleaseRow * Speed * tickSamples - 1;
int compareSamples = releaseAt + Rate; // en sekund efter släppet

var wav = Path.Combine(AppContext.BaseDirectory, "loop.wav");
WriteWav(wav, 44100);

var tests = new (string Name, TrackerInstrument Inst, int Note)[]
{
    ("PWM + resonant lågpass + filterkuvert", new() { Wave = "Pulse", Volume = 0.4, PulseWidth = 30, PwmDepth = 20, PwmRate = 3,
        Attack = 5, Decay = 300, Sustain = 50, Release = 400, Filter = "Low", Cutoff = 600, Resonance = 70,
        FilterEnvDepth = 3000, FilterEnvAttack = 10, FilterEnvDecay = 250 }, 48),
    ("Supersåg: osc2 mix + pitch-LFO med delay + eko", new() { Wave = "Sawtooth", Volume = 0.3, Attack = 20, Decay = 200, Sustain = 80, Release = 300,
        Osc2Wave = "Sawtooth", Osc2Detune = 12, Osc2Mix = 50, Filter = "Low", Cutoff = 5000, Resonance = 10,
        Lfo1 = new TrackerLfo { Target = "Pitch", Shape = "Sine", Depth = 30, Rate = 5.5, Delay = 200, Retrigger = true },
        EchoMix = 30, EchoTime = 180, EchoFeedback = 45 }, 60),
    ("Triangel ring-moduleras av osc2, LFO på cutoff, högpass", new() { Wave = "Triangle", Volume = 0.5, Attack = 2, Decay = 100, Sustain = 60, Release = 200,
        Osc2Wave = "Square", Osc2Semitones = 7, Osc2Mode = "Ring", Filter = "High", Cutoff = 400, Resonance = 30,
        Lfo1 = new TrackerLfo { Target = "Cutoff", Shape = "Square", Depth = 12, Rate = 4, Retrigger = true } }, 57),
    ("PulseSaw + sync + vibrato, bandpass", new() { Wave = "PulseSaw", Volume = 0.5, PulseWidth = 40, Attack = 1, Decay = 50, Sustain = 90, Release = 150,
        Osc2Wave = "Sawtooth", Osc2Semitones = -5, Osc2Mode = "Sync", Vibrato = 40, VibratoRate = 6, Filter = "Band", Cutoff = 1500, Resonance = 50 }, 64),
    ("Brus + tremolo-LFO + pan-LFO", new() { Wave = "Noise", Volume = 0.3, Attack = 1, Decay = 400, Sustain = 30, Release = 100,
        Lfo1 = new TrackerLfo { Target = "Volume", Shape = "Triangle", Depth = 60, Rate = 7, Retrigger = true },
        Lfo2 = new TrackerLfo { Target = "Pan", Shape = "SawUp", Depth = 80, Rate = 2, Retrigger = true } }, 72),
    ("Sampling 16 bitar, loop, lågpass", new() { Wave = "Sample", Sample = wav, Volume = 0.6, SampleNote = 60, LoopStart = 1000, LoopEnd = 3000,
        Attack = 2, Decay = 0, Sustain = 100, Release = 200, Filter = "Low", Cutoff = 3000, Resonance = 20 }, 67),
        ("bara ring", new() { Wave = "Triangle", Volume = 0.5, Sustain = 60, Osc2Wave = "Square", Osc2Semitones = 7, Osc2Mode = "Ring" }, 57),
        ("bara cutoff-LFO", new() { Wave = "Triangle", Volume = 0.5, Sustain = 60, Filter = "High", Cutoff = 400,
            Lfo1 = new TrackerLfo { Target = "Cutoff", Shape = "Square", Depth = 12, Rate = 4, Retrigger = true } }, 57),
        ("bara högpass", new() { Wave = "Triangle", Volume = 0.5, Sustain = 60, Filter = "High", Cutoff = 400, Resonance = 30 }, 57),
        ("bara sync", new() { Wave = "Sawtooth", Volume = 0.5, Sustain = 90, Osc2Wave = "Sawtooth", Osc2Semitones = -5, Osc2Mode = "Sync" }, 64),
        ("bara vibrato", new() { Wave = "Sawtooth", Volume = 0.5, Sustain = 90, Vibrato = 40, VibratoRate = 6 }, 64),
        ("bara PulseSaw", new() { Wave = "PulseSaw", Volume = 0.5, PulseWidth = 40, Sustain = 90 }, 64),
        ("bara bandpass", new() { Wave = "Sawtooth", Volume = 0.5, Sustain = 90, Filter = "Band", Cutoff = 1500, Resonance = 50 }, 64),
        ("bara eko", new() { Wave = "Sawtooth", Volume = 0.3, Sustain = 80, EchoMix = 30, EchoTime = 180, EchoFeedback = 45 }, 60),
        ("bara pitch-LFO", new() { Wave = "Sawtooth", Volume = 0.3, Sustain = 80,
            Lfo1 = new TrackerLfo { Target = "Pitch", Shape = "Sine", Depth = 30, Rate = 5.5, Delay = 200, Retrigger = true } }, 60),
        ("bara osc2 mix", new() { Wave = "Sawtooth", Volume = 0.3, Sustain = 80, Osc2Wave = "Sawtooth", Osc2Detune = 12, Osc2Mix = 50 }, 60),
        ("bara sampling", new() { Wave = "Sample", Sample = wav, Volume = 0.6, SampleNote = 60, LoopStart = 1000, LoopEnd = 3000, Sustain = 100 }, 67),
    };

var worst = 0.0;
foreach (var (name, inst, note) in tests)
{
    var alb = RenderAlb(inst, note);
    var nova = RenderNova(inst, note, wav);
    double before = 0;
    for (int i = 0; i < releaseAt * 2; i++) before = Math.Max(before, Math.Abs((i < alb.Length ? alb[i] : 0) - nova[i]));
    double maxDiff = 0, peak = 0;
    int at = -1;
    for (int i = 0; i < compareSamples * 2; i++)
    {
        double a = i < alb.Length ? alb[i] : 0, n = nova[i];
        peak = Math.Max(peak, Math.Abs(a));
        if (Math.Abs(a - n) > maxDiff) { maxDiff = Math.Abs(a - n); at = i / 2; }
    }
    worst = Math.Max(worst, maxDiff);
    Console.WriteLine($"{name,-55} topp {peak:F3}  före släpp {before:E1}  totalt {maxDiff:E1} (sampel {at})");
}
Console.WriteLine(worst < 1e-6 ? "LIKA" : "OLIKA");
return worst < 1e-6 ? 0 : 1;

float[] RenderAlb(TrackerInstrument inst, int note)
{
    // ChiptuneSynths röster är statiska och behåller fas, LFSR och filtertillstånd mellan
    // renderingar. Byt till nya röster så att varje test börjar som Nova-chipet efter reset.
    var flags = System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static;
    var voices = (Array)typeof(ChiptuneSynth).GetField("_voices", flags)!.GetValue(null)!;
    var voiceType = voices.GetType().GetElementType()!;
    for (int i = 0; i < voices.Length; i++) voices.SetValue(Activator.CreateInstance(voiceType, true), i);
    typeof(ChiptuneSynth).GetField("_lfoSeed", flags)!.SetValue(null, 0x9E3779B9u);

    var song = new TrackerSong { Speed = Speed, Tempo = Tempo, Channels = 1 };
    song.Instruments.Add(inst);
    var p = new TrackerPattern();
    p[0, 0] = new TrackerCell(note, 1, '\0', 0);
    p[ReleaseRow, 0] = new TrackerCell(TrackerCell.NoteOff, 0, '\0', 0);
    song.Patterns[0] = p;
    return ChiptuneSynth.RenderSong(song, maxSeconds: 10, tailSeconds: 1);
}

float[] RenderNova(TrackerInstrument src, int note, string wavPath)
{
    var ram = new byte[1 << 20];
    var audio = new Audio(ram, Rate);
    const uint V = 0;
    void W(uint reg, uint value) => audio.Write(V + reg, value, 4);
    void F(uint reg, double x) => W(reg, (uint)(int)Math.Round(x * 65536));

    // Som CompileInstrument i ChiptuneSynth.Tracker.cs
    int Wave(string? w) => (w ?? "").ToUpperInvariant() switch
    {
        "SQUARE" => 0, "TRIANGLE" => 1, "SAWTOOTH" or "SAW" => 2, "NOISE" or "DRUMS" => 3, "SINE" => 6,
        "PULSESAW" => 7, "PULSETRI" or "PULSETRIANGLE" => 8, "SAWTRI" or "SAWTRIANGLE" => 9, "PULSESAWTRI" or "PULSESAWTRIANGLE" => 10, _ => 4
    };
    bool sample = (src.Wave ?? "").Equals("Sample", StringComparison.OrdinalIgnoreCase);
    W(Audio.VWave, (uint)Wave(src.Wave));
    F(Audio.VPulseWidth, src.PulseWidth);
    F(Audio.VPwmDepth, src.PwmDepth);
    F(Audio.VPwmRate, src.PwmRate);
    F(Audio.VAttack, Math.Max(1.5, src.Attack));
    F(Audio.VDecay, src.Decay);
    F(Audio.VSustain, src.Sustain);
    F(Audio.VRelease, src.Release);
    W(Audio.VFilter, (src.Filter ?? "Off").ToUpperInvariant() switch { "LOW" => 1u, "HIGH" => 2u, "BAND" => 3u, _ => 0u });
    F(Audio.VCutoff, src.Cutoff);
    F(Audio.VResonance, src.Resonance);
    F(Audio.VFenvDepth, src.FilterEnvDepth);
    F(Audio.VFenvAttack, src.FilterEnvAttack);
    F(Audio.VFenvDecay, src.FilterEnvDecay);
    F(Audio.VVibDepth, src.Vibrato);
    F(Audio.VVibRate, src.VibratoRate);
    var w2 = string.IsNullOrEmpty(src.Osc2Wave) || src.Osc2Wave == "Off" ? 0 : Wave(src.Osc2Wave) + 1;
    var mode = (src.Osc2Mode ?? "").ToUpperInvariant() switch { "RING" => 1, "SYNC" => 2, _ => 0 };
    W(Audio.VOsc2, (uint)(w2 | mode << 8));
    F(Audio.VOsc2Pitch, src.Osc2Semitones * 100 + src.Osc2Detune);
    F(Audio.VOsc2Mix, src.Osc2Mix);
    F(Audio.VEchoTime, src.EchoTime);
    F(Audio.VEchoFeedback, src.EchoFeedback);
    F(Audio.VEchoMix, src.EchoMix);
    F(Audio.VPan, src.Pan);
    Lfo(Audio.VLfo1, src.Lfo1);
    Lfo(Audio.VLfo2, src.Lfo2);
    if (sample)
    {
        var (frames, rate) = ReadWav(wavPath);
        for (int i = 0; i < frames.Length; i++) { ram[0x1000 + i * 2] = (byte)(frames[i] >> 8); ram[0x1001 + i * 2] = (byte)frames[i]; }
        W(Audio.VSampleAddr, 0x1000);
        W(Audio.VSampleLength, (uint)frames.Length);
        W(Audio.VLoopStart, (uint)src.LoopStart);
        W(Audio.VLoopEnd, (uint)Math.Min(src.LoopEnd, frames.Length));
        W(Audio.VSampleRate, (uint)rate);
        F(Audio.VSampleNote, src.SampleNote);
        W(Audio.VSampleFormat, 2);
    }
    F(Audio.VVolume, src.Volume * 100);
    F(Audio.VPitch, note);
    W(Audio.VCmd, Audio.CmdKeyOn);

    var outp = new float[compareSamples * 2 + audio.SamplesPerFrame * 2];
    int done = 0;
    bool released = false;
    while (done < compareSamples)
    {
        if (!released && releaseAt < done + audio.SamplesPerFrame)
        {
            audio.RenderTo(releaseAt - done);
            W(Audio.VCmd, Audio.CmdKeyOff);
            released = true;
        }
        audio.EndFrame();
        audio.FrameSamples.CopyTo(outp.AsSpan(done * 2));
        done += audio.SamplesPerFrame;
    }
    return outp;

    void Lfo(uint reg, TrackerLfo? l)
    {
        if (l == null || l.Depth == 0) return;
        int target = (l.Target ?? "").ToUpperInvariant() switch
        { "PITCH" => 1, "VOLUME" => 2, "CUTOFF" => 3, "RESONANCE" => 4, "PULSEWIDTH" => 5, "OSC2PITCH" => 6, "OSC2MIX" => 7, "PAN" => 8, _ => 0 };
        int shape = (l.Shape ?? "").ToUpperInvariant() switch
        { "TRIANGLE" => 1, "SQUARE" => 2, "SAWUP" or "SAW" => 3, "SAWDOWN" => 4, "RANDOM" => 5, _ => 0 };
        W(reg, (uint)(shape | target << 8 | (l.Retrigger ? 0x10000 : 0)));
        F(reg + 4, l.Rate);
        F(reg + 8, l.Depth);
        F(reg + 12, l.Delay);
    }
}

static void WriteWav(string path, int rate)
{
    var rnd = new Random(1);
    var data = new short[4000];
    for (int i = 0; i < data.Length; i++)
        data[i] = (short)(Math.Sin(i * 0.05) * 20000 + Math.Sin(i * 0.31) * 6000 + rnd.Next(-500, 500));
    using var w = new BinaryWriter(File.Create(path));
    w.Write("RIFF"u8); w.Write(36 + data.Length * 2); w.Write("WAVE"u8);
    w.Write("fmt "u8); w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate * 2); w.Write((short)2); w.Write((short)16);
    w.Write("data"u8); w.Write(data.Length * 2);
    foreach (var s in data) w.Write(s);
}

static (short[] Frames, int Rate) ReadWav(string path)
{
    var b = File.ReadAllBytes(path);
    int rate = BitConverter.ToInt32(b, 24);
    var f = new short[(b.Length - 44) / 2];
    for (int i = 0; i < f.Length; i++) f[i] = BitConverter.ToInt16(b, 44 + i * 2);
    return (f, rate);
}
