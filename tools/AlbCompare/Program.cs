using AmosLikeBasic;
using Nova68.Core;
using Nova68.Music;
using TrackerInstrument = AmosLikeBasic.TrackerInstrument;
using TrackerLfo = AmosLikeBasic.TrackerLfo;
using TrackerSong = AmosLikeBasic.TrackerSong;
using TrackerPattern = AmosLikeBasic.TrackerPattern;
using TrackerCell = AmosLikeBasic.TrackerCell;

// Compares Nova 68's sound chip with ChiptuneSynth in AMOS Like Basic: the same instrument,
// a note on row 0 released on row 8, both at 44.1 kHz. The instrument is translated
// to the chip's registers the way CompileInstrument does it. The result should match bit for bit.
//
// Requires AmosLikeBasic next to Nova 68:  dotnet run -c Release
// With "songs" whole songs are played instead: ALB's RenderSong against the ROM's 68k player.
const int Rate = 44100;
if (args.Contains("songs")) return CompareSongs(args.Where(a => a != "songs").ToArray());
const int ReleaseRow = 8, Speed = 6, Tempo = 125;
int tickSamples = (int)(Rate / (Tempo * 0.4));
// ChiptuneSynth's first tick period is one sample shorter, so the release comes one sample early
int releaseAt = ReleaseRow * Speed * tickSamples - 1;
int compareSamples = releaseAt + Rate; // one second after the release

var wav = Path.Combine(AppContext.BaseDirectory, "loop.wav");
WriteWav(wav, 44100);
var wav8 = Path.Combine(AppContext.BaseDirectory, "loop8.wav");
WriteWav8(wav8, 16000);

var tests = new (string Name, TrackerInstrument Inst, int Note)[]
{
    ("PWM + resonant low-pass + filter envelope", new() { Wave = "Pulse", Volume = 0.4, PulseWidth = 30, PwmDepth = 20, PwmRate = 3,
        Attack = 5, Decay = 300, Sustain = 50, Release = 400, Filter = "Low", Cutoff = 600, Resonance = 70,
        FilterEnvDepth = 3000, FilterEnvAttack = 10, FilterEnvDecay = 250 }, 48),
    ("Supersaw: osc2 mix + pitch LFO with delay + echo", new() { Wave = "Sawtooth", Volume = 0.3, Attack = 20, Decay = 200, Sustain = 80, Release = 300,
        Osc2Wave = "Sawtooth", Osc2Detune = 12, Osc2Mix = 50, Filter = "Low", Cutoff = 5000, Resonance = 10,
        Lfo1 = new TrackerLfo { Target = "Pitch", Shape = "Sine", Depth = 30, Rate = 5.5, Delay = 200, Retrigger = true },
        EchoMix = 30, EchoTime = 180, EchoFeedback = 45 }, 60),
    ("Triangle ring-modulated by osc2, LFO on cut-off, high-pass", new() { Wave = "Triangle", Volume = 0.5, Attack = 2, Decay = 100, Sustain = 60, Release = 200,
        Osc2Wave = "Square", Osc2Semitones = 7, Osc2Mode = "Ring", Filter = "High", Cutoff = 400, Resonance = 30,
        Lfo1 = new TrackerLfo { Target = "Cutoff", Shape = "Square", Depth = 12, Rate = 4, Retrigger = true } }, 57),
    ("PulseSaw + sync + vibrato, band-pass", new() { Wave = "PulseSaw", Volume = 0.5, PulseWidth = 40, Attack = 1, Decay = 50, Sustain = 90, Release = 150,
        Osc2Wave = "Sawtooth", Osc2Semitones = -5, Osc2Mode = "Sync", Vibrato = 40, VibratoRate = 6, Filter = "Band", Cutoff = 1500, Resonance = 50 }, 64),
    ("Noise + tremolo LFO + pan LFO", new() { Wave = "Noise", Volume = 0.3, Attack = 1, Decay = 400, Sustain = 30, Release = 100,
        Lfo1 = new TrackerLfo { Target = "Volume", Shape = "Triangle", Depth = 60, Rate = 7, Retrigger = true },
        Lfo2 = new TrackerLfo { Target = "Pan", Shape = "SawUp", Depth = 80, Rate = 2, Retrigger = true } }, 72),
    ("16-bit sample, loop, low-pass", new() { Wave = "Sample", Sample = wav, Volume = 0.6, SampleNote = 60, LoopStart = 1000, LoopEnd = 3000,
        Attack = 2, Decay = 0, Sustain = 100, Release = 200, Filter = "Low", Cutoff = 3000, Resonance = 20 }, 67),
        ("ring only", new() { Wave = "Triangle", Volume = 0.5, Sustain = 60, Osc2Wave = "Square", Osc2Semitones = 7, Osc2Mode = "Ring" }, 57),
        ("cut-off LFO only", new() { Wave = "Triangle", Volume = 0.5, Sustain = 60, Filter = "High", Cutoff = 400,
            Lfo1 = new TrackerLfo { Target = "Cutoff", Shape = "Square", Depth = 12, Rate = 4, Retrigger = true } }, 57),
        ("high-pass only", new() { Wave = "Triangle", Volume = 0.5, Sustain = 60, Filter = "High", Cutoff = 400, Resonance = 30 }, 57),
        ("sync only", new() { Wave = "Sawtooth", Volume = 0.5, Sustain = 90, Osc2Wave = "Sawtooth", Osc2Semitones = -5, Osc2Mode = "Sync" }, 64),
        ("vibrato only", new() { Wave = "Sawtooth", Volume = 0.5, Sustain = 90, Vibrato = 40, VibratoRate = 6 }, 64),
        ("PulseSaw only", new() { Wave = "PulseSaw", Volume = 0.5, PulseWidth = 40, Sustain = 90 }, 64),
        ("band-pass only", new() { Wave = "Sawtooth", Volume = 0.5, Sustain = 90, Filter = "Band", Cutoff = 1500, Resonance = 50 }, 64),
        ("echo only", new() { Wave = "Sawtooth", Volume = 0.3, Sustain = 80, EchoMix = 30, EchoTime = 180, EchoFeedback = 45 }, 60),
        ("pitch LFO only", new() { Wave = "Sawtooth", Volume = 0.3, Sustain = 80,
            Lfo1 = new TrackerLfo { Target = "Pitch", Shape = "Sine", Depth = 30, Rate = 5.5, Delay = 200, Retrigger = true } }, 60),
        ("osc2 mix only", new() { Wave = "Sawtooth", Volume = 0.3, Sustain = 80, Osc2Wave = "Sawtooth", Osc2Detune = 12, Osc2Mix = 50 }, 60),
        ("8-bit sample", new() { Wave = "Sample", Sample = wav8, Volume = 0.5, SampleNote = 64, LoopStart = 500, LoopEnd = 1500, Sustain = 100 }, 60),
        ("sample only", new() { Wave = "Sample", Sample = wav, Volume = 0.6, SampleNote = 60, LoopStart = 1000, LoopEnd = 3000, Sustain = 100 }, 67),
    };

// Every instrument in ALB's library and songs that has no table, point envelope or
// song-synced timing: those are handled by the player, not the chip.
var albRoot = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "../../../../../../AmosLikeBasic"));
Environment.CurrentDirectory = albRoot; // where ALB looks for samples
var finder = new SampleFinder(Path.Combine(albRoot, "Sound", "x.amostrk"));
var library = Directory.GetFiles(Path.Combine(albRoot, "Sound", "Instruments"), "*.amosinst", SearchOption.AllDirectories)
    .Select(f => (Name: "library: " + Path.GetFileNameWithoutExtension(f), Inst: System.Text.Json.JsonSerializer.Deserialize<TrackerInstrument>(File.ReadAllText(f))!))
    .Concat(Directory.GetFiles(Path.Combine(albRoot, "Sound", "Tracker"), "*.amostrk")
        .Select(f => (File: f, Song: TrackerSong.Load(f))).Where(x => x.Song.Ym == null)
        .SelectMany(x => x.Song.Instruments.Select(i => (Name: Path.GetFileNameWithoutExtension(x.File) + ": " + i.Name, Inst: i))))
    .Where(x => (x.Inst.Table == null || x.Inst.Table.Count == 0) && (x.Inst.Envelope?.Count ?? 0) < 2 && (x.Inst.PanEnvelope?.Count ?? 0) < 2
                && x.Inst.Lfo1.SyncRows == 0 && x.Inst.Lfo2.SyncRows == 0 && x.Inst.EchoSyncRows == 0)
    .ToList();
tests = tests.Concat(library.Select(x => (x.Name, x.Inst, 60))).ToArray();

var worst = 0.0;
foreach (var (name, inst, note) in tests)
{
    var alb = RenderAlb(inst, note);
    var nova = RenderNova(inst, note, wav);
    double before = 0;
    for (int i = 0; i < releaseAt * 2; i++) before = Math.Max(before, Math.Abs((i < alb.Length ? alb[i] : 0) - nova[i]));
    double maxDiff = 0, peak = 0;
    int at = -1;
    // RenderSong trims quiet sound at the end (below 0.0005), so compare only as far as ALB has sound
    for (int i = 0; i < Math.Min(compareSamples * 2, alb.Length); i++)
    {
        double a = i < alb.Length ? alb[i] : 0, n = nova[i];
        peak = Math.Max(peak, Math.Abs(a));
        if (Math.Abs(a - n) > maxDiff) { maxDiff = Math.Abs(a - n); at = i / 2; }
    }
    worst = Math.Max(worst, maxDiff);
    if (Environment.GetEnvironmentVariable("DUMP") is { } d && name.Contains(d))
    {
        int first = -1;
        for (int i = 0; i < compareSamples * 2 && first < 0; i++) if ((i < alb.Length ? alb[i] : 0) != nova[i]) first = i / 2;
        Console.WriteLine($"  first difference at sample {first}");
        for (int i = Math.Max(0, first - 3); i < first + 5; i++) Console.WriteLine($"  {i}: alb {(i * 2 < alb.Length ? alb[i * 2] : 0):E6} nova {nova[i * 2]:E6}");
    }
    Console.WriteLine($"{name[..Math.Min(55, name.Length)],-55} peak {peak:F3}  before release {before:E1}  total {maxDiff:E1} (sample {at})");
}
Console.WriteLine(worst < 1e-6 ? "EQUAL" : "DIFFERENT");
return worst < 1e-6 ? 0 : 1;

float[] RenderAlb(TrackerInstrument inst, int note)
{
    // ChiptuneSynth's voices are static and keep phase, LFSR and filter state between
    // renders. Swap in new voices so that each test starts like the Nova chip after reset.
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
    void W(uint reg, uint value) => audio.Write(reg, value, 4);

    // The instrument goes through Nova 68's converter: ALB's instrument as JSON into its model
    var json = System.Text.Json.JsonSerializer.Serialize(src);
    var nova = System.Text.Json.JsonSerializer.Deserialize<Nova68.Music.TrackerInstrument>(json)!;
    var inst = InstrumentCompiler.Compile(nova, 1, path => Path.IsPathRooted(path) ? WavFile.Read(File.ReadAllBytes(path)) : finder.Load(path));

    for (int r = 0; r < CompiledInstrument.RegisterCount; r++)
        W(CompiledInstrument.FirstRegister + (uint)r * 4, inst.Registers[r]);
    if (inst.Sample is { } s)
    {
        const uint at = 0x1000;
        if (s.Bytes8 != null) for (int i = 0; i < s.Bytes8.Length; i++) ram[at + i] = (byte)s.Bytes8[i];
        else for (int i = 0; i < s.Frames.Length; i++)
        {
            var v = (short)Math.Clamp(Math.Round(s.Frames[i] * 32768.0), short.MinValue, short.MaxValue);
            ram[at + i * 2] = (byte)(v >> 8); ram[at + i * 2 + 1] = (byte)v;
        }
        W(Audio.VSampleAddr, at);
    }
    // What the player does at the start of the note: volume (the instrument's, starting volume 64), pan and pitch
    W(Audio.VVolume, InstrumentCompiler.Fixed(inst.Volume * inst.DefaultVolume / 64.0 * 100));
    W(Audio.VPan, InstrumentCompiler.Fixed(inst.PanPercent));
    W(Audio.VPitch, InstrumentCompiler.Fixed(note));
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

static void WriteWav8(string path, int rate)
{
    var data = new byte[2000];
    for (int i = 0; i < data.Length; i++) data[i] = (byte)(128 + Math.Sin(i * 0.07) * 100);
    using var w = new BinaryWriter(File.Create(path));
    w.Write("RIFF"u8); w.Write(36 + data.Length); w.Write("WAVE"u8);
    w.Write("fmt "u8); w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate); w.Write((short)1); w.Write((short)8);
    w.Write("data"u8); w.Write(data.Length); w.Write(data);
}

// ── Whole songs ───────────────────────────────────────────────────────

static int CompareSongs(string[] only)
{
    var albRoot = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "../../../../../../AmosLikeBasic"));
    Environment.CurrentDirectory = albRoot;
    var files = Directory.GetFiles(Path.Combine(albRoot, "Sound", "Tracker"), "*.amostrk")
        .Where(f => only.Length == 0 || only.Any(o => Path.GetFileName(f).Contains(o))).OrderBy(f => f).ToList();
    var worstAll = 0.0;
    foreach (var file in files)
    {
        var albSong = TrackerSong.Load(file);
        if (albSong.Ym != null) continue;
        var name = Path.GetFileNameWithoutExtension(file);

        var novaSong = Nova68.Music.TrackerSong.Load(file);
        if (Environment.GetEnvironmentVariable("ONLY") is { } onlyText && int.TryParse(onlyText, out var keep))
        {
            // Only channel keep (from 1) plays, in both
            foreach (var p in albSong.Patterns)
                for (int r = 0; r < p.Rows; r++)
                    for (int c = 0; c < AmosLikeBasic.TrackerSong.MaxChannels; c++)
                        if (c != keep - 1) p[r, c] = TrackerCell.Empty;
            foreach (var p in novaSong.Patterns)
                for (int r = 0; r < p.GetLength(0); r++)
                    for (int c = 0; c < Nova68.Music.TrackerSong.MaxChannels; c++)
                        if (c != keep - 1) p[r, c] = Nova68.Music.TrackerCell.Empty;
        }

        ResetAlbVoices();
        var alb = ChiptuneSynth.RenderSong(albSong, maxSeconds: 600, tailSeconds: 1);

        var song = SongWriter.Write(novaSong, new SampleFinder(file).Load);
        var nova = RenderNovaSong(song, alb.Length / 2 + Rate);

        double worst = 0, peak = 0;
        int at = -1;
        for (int i = 0; i < alb.Length; i++)
        {
            peak = Math.Max(peak, Math.Abs(alb[i]));
            var d = Math.Abs(alb[i] - nova[i]);
            if (d > worst) { worst = d; at = i / 2; }
        }
        worstAll = Math.Max(worstAll, worst);
        int first = -1;
        for (int i = 0; i < alb.Length && first < 0; i++) if (Math.Abs(alb[i] - nova[i]) > 1e-3) first = i / 2;
        Console.WriteLine($"{name,-20} first > 1e-3 at {(first < 0 ? "-" : (first / (double)Rate).ToString("F3") + " s (sample " + first + ")")}");
        Console.WriteLine($"{name,-20} {alb.Length / 2.0 / Rate,6:F1} s  peak {peak:F3}  largest difference {worst:E1} at {at / (double)Rate:F3} s");
        if (Environment.GetEnvironmentVariable("DUMP") is { } d0 && name.Contains(d0))
            for (int i = Math.Max(0, at - 4); i < at + 4; i++) Console.WriteLine($"  {i}: alb {alb[i * 2]:E5} nova {nova[i * 2]:E5}");
    }
    Console.WriteLine(worstAll < 1e-3 ? "CLOSE" : "DIFFERENT");
    return 0;
}

static void ResetAlbVoices()
{
    var flags = System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static;
    var voices = (Array)typeof(ChiptuneSynth).GetField("_voices", flags)!.GetValue(null)!;
    var voiceType = voices.GetType().GetElementType()!;
    for (int i = 0; i < voices.Length; i++) voices.SetValue(Activator.CreateInstance(voiceType, true), i);
    typeof(ChiptuneSynth).GetField("_lfoSeed", flags)!.SetValue(null, 0x9E3779B9u);
}

// The song is played by the ROM's player in a machine at 44.1 kHz. Out: stereo from the first tick.
static float[] RenderNovaSong(byte[] song, int samples)
{
    const uint songAt = 0x0020_0000, programAt = 0x0010_0000;
    using var m = new Machine(Rate);
    m.LoadRom(SystemRom.Load());
    m.Reset();
    var all = new List<float>();
    void Frame()
    {
        m.RunFrame();
        foreach (var x in m.Audio.FrameSamples) all.Add(x);
        if (Environment.GetEnvironmentVariable("REGS") is { } at && m.System.Timer.StartSample > 0)
        {
            var t = (all.Count / 2 - m.System.Timer.StartSample) / (double)Rate;
            if (Math.Abs(t - double.Parse(at, System.Globalization.CultureInfo.InvariantCulture)) < 0.12)
                Console.WriteLine($"  t={t:F3} pitch={(int)m.Audio.Read(Audio.VPitch, 4) / 65536.0:F4} vol={(int)m.Audio.Read(Audio.VVolume, 4) / 65536.0:F4} wave={m.Audio.Read(Audio.VWave, 4)} status={m.Audio.Read(Audio.VCmd, 4):X}");
        }
    }
    for (int i = 0; i < 3; i++) Frame();

    song.CopyTo(m.Bus.Ram, songAt);
    ushort[] code =
    [
        0x41F9, 0x0020, 0x0000, // lea     $200000,a0
        0x7200,                 // moveq   #0,d1          no loop
        0x7012,                 // moveq   #18,d0         MusicPlay
        0x4E41,                 // trap    #1
        0x60FE,                 // bra.s   *
    ];
    for (int i = 0; i < code.Length; i++) m.Bus.Write16(programAt + (uint)i * 2, code[i]);
    m.Cpu[CpuRegister.PC] = programAt; // the ROM waits in STOP; the next vblank carries on here

    while (all.Count / 2 < m.System.Timer.StartSample + samples || m.System.Timer.StartSample == 0) Frame();
    var start = (int)m.System.Timer.StartSample;
    return all.GetRange(start * 2, samples * 2).ToArray();
}