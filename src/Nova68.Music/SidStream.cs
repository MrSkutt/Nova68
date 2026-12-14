using System.Globalization;
using System.Security.Cryptography;
using Nova68.Core;

namespace Nova68.Music;

/// <summary>
/// A SID song on Nova 68's voices, frame by frame, as a register stream: its own player run on a 6502
/// (<see cref="SidPlayer"/>), and the SID's three voices each on one of Nova's, which were made after
/// them: the same four waves and their combinations, ring modulation and sync from the voice before,
/// the ADSR envelope with the SID's own times (its gate a key on and off), the filter on the voices
/// routed to it (the outputs its mode bits name added together, its cut-off as the 6581's or the
/// 8580's goes), the envelope's decay and release falling as the SID's do. Digitized sound, the volume
/// register written thousands of times a second, is a sample of its own on a fourth voice. Nova's
/// sound, not the SID's: as PlaySID did on the Amiga.
/// </summary>
public static class SidStream
{
    private const double Gain = 30;
    /// <summary>The SID's attack, and decay and release, for each of their 16 settings, in ms.</summary>
    private static readonly double[] AttackMs = [2, 8, 16, 24, 38, 56, 68, 80, 100, 250, 500, 800, 1000, 3000, 5000, 8000];
    private static readonly double[] DecayMs = [6, 24, 48, 72, 114, 168, 204, 240, 300, 750, 1500, 2400, 3000, 9000, 15000, 24000];
    private static readonly double[] Pan = [-20, 0, 20];
    private const double HeldMs = 30_000;

    /// <summary>A typical 6581's filter: its cut-off in Hz at these 11-bit settings, in between along a line.</summary>
    private static readonly (int Setting, double Hz)[] Cutoff6581 =
    [
        (0, 220), (128, 230), (256, 250), (384, 300), (512, 420), (640, 780), (768, 1600), (832, 2300),
        (896, 3200), (960, 4300), (992, 5000), (1008, 5400), (1016, 5700), (1023, 6000), (1024, 4600),
        (1032, 4800), (1056, 5300), (1088, 6000), (1120, 6600), (1152, 7200), (1280, 9500), (1408, 12000),
        (1536, 14500), (1664, 16000), (1792, 17100), (1920, 17700), (2047, 18000),
    ];

    /// <summary>The cut-off of the 11-bit setting <paramref name="fc"/>: the 8580's goes up evenly, the 6581's slowly, then steeply.</summary>
    public static double CutoffHz(int fc, bool mos8580)
    {
        if (mos8580) return 30 + fc * 5.8;
        var i = 1;
        while (i < Cutoff6581.Length - 1 && Cutoff6581[i].Setting < fc) i++;
        var (s0, f0) = Cutoff6581[i - 1];
        var (s1, f1) = Cutoff6581[i];
        return s1 == s0 ? f1 : f0 + (f1 - f0) * Math.Clamp((fc - s0) / (double)(s1 - s0), 0, 1);
    }

    /// <summary>A song played this long when HVSC's list of lengths does not know it.</summary>
    public const double DefaultSeconds = 180, MostSeconds = 600;

    private static uint Fixed(double x) => (uint)(int)Math.Clamp(Math.Round(x * 65536.0), int.MinValue, int.MaxValue);
    private static double Semitones(double hz) => 69 + 12 * Math.Log2(Math.Clamp(hz, 1, 30000) / 440.0);

    /// <summary>Tune <paramref name="song"/> (from 1; 0 = its own first) played for <paramref name="seconds"/>.</summary>
    public static RegisterStream From(SidFile sid, int song = 0, double seconds = DefaultSeconds)
    {
        if (song <= 0) song = sid.StartSong;
        var player = new SidPlayer(sid, song);
        var title = sid.Author.Length > 0 ? $"{sid.Name} – {sid.Author}" : sid.Name;
        if (sid.Songs > 1) title += $" ({song}/{sid.Songs})";
        var stream = new RegisterStream { Title = title, Voices = 3, Rate = player.Rate, LoopFrame = 0, Tune = song, Tunes = sid.Songs };
        var frames = (int)Math.Ceiling(Math.Clamp(seconds, 1, MostSeconds) * player.Rate);
        var written = new Dictionary<(int, uint), uint>();

        var letGo = new bool[3];
        var lost = 0;
        var volumeAt = 0;
        var digiFrames = 0;
        var period = player.Clock / player.Rate;
        for (var f = 0; f < frames; f++)
        {
            // a player that does not return, frame after frame, needs more of a C64 than there is: the song ends
            lost = player.PlayFrame() ? 0 : lost + 1;
            if (lost > 50) break;
            var s = player.Sid;
            // the volume register written this often in the frame: digitized sound, its voices at full volume
            var frameEnd = player.Start + (long)((f + 1) * period);
            var volumes = 0;
            while (volumeAt < player.VolumeWrites.Count && player.VolumeWrites[volumeAt].Time < frameEnd) { volumeAt++; volumes++; }
            var digi = volumes >= DigiWrites;
            if (digi) digiFrames++;
            var writes = new List<RegisterStream.Write>();
            void Set(int voice, uint reg, uint value)
            {
                if (written.TryGetValue((voice, reg), out var old) && old == value) return;
                written[(voice, reg)] = value;
                writes.Add(new(voice, reg, value));
            }
            if (f == 0)
                for (var v = 0; v < 3; v++)
                    for (var reg = Audio.VPitch; reg <= Audio.VEnvCurve; reg += 4)
                        if (reg != Audio.VSamplePos + 4)
                            Set(v, reg, reg switch
                            {
                                Audio.VPitch => Fixed(60),
                                Audio.VPan => Fixed(Pan[v]),
                                Audio.VPulseWidth => Fixed(50),
                                Audio.VSustain => Fixed(100),
                                Audio.VCutoff => Fixed(18000),
                                Audio.VFenvDecay => Fixed(1),
                                Audio.VEchoTime => Fixed(300),
                                Audio.VSampleNote => Fixed(60),
                                Audio.VSampleRate => 44100,
                                Audio.VEnvCurve => 1,
                                _ => 0,
                            });

            var master = digi ? 1 : (s[0x18] & 15) / 15.0;
            var mode = s[0x18] >> 4 & 7;
            var voice3Off = (s[0x18] & 0x80) != 0;
            var routed = s[0x17] & 7;
            var cutoff = CutoffHz((s[0x16] << 3) | (s[0x15] & 7), sid.Mos8580);
            // its Q from 0.707 to 1.707, as Nova's resonance (k = 1 / Q = 2 − 2 · resonance)
            var resonance = 100 * (1 - 0.5 / (0.707 + (s[0x17] >> 4) / 15.0));

            for (var v = 0; v < 3; v++)
            {
                var b = v * 7;
                var freq = s[b] | s[b + 1] << 8;
                var pw = s[b + 2] | (s[b + 3] & 15) << 8;
                var control = s[b + 4];
                var waves = control >> 4;
                var test = (control & 8) != 0;
                var wave = waves switch
                {
                    1 => Audio.Wave.Triangle,
                    2 => Audio.Wave.Sawtooth,
                    3 => Audio.Wave.SawTriangle,
                    4 => Audio.Wave.Pulse,
                    5 => Audio.Wave.PulseTriangle,
                    6 => Audio.Wave.PulseSaw,
                    7 => Audio.Wave.PulseSawTriangle,
                    _ => Audio.Wave.Noise,
                };
                // noise with another wave: their bits ANDed, and the noise's own soon all clear: silent
                var filtered = (routed >> v & 1) != 0;
                var heard = waves != 0 && freq != 0 && !test && waves <= 8
                    && !(waves == 4 && (pw == 0 || pw >= 4095))    // a pulse always high or low: no sound
                    && !(v == 2 && voice3Off && !filtered)
                    && !(filtered && mode == 0);                   // routed to the filter, with no mode: silent

                Set(v, Audio.VWave, (uint)wave);
                Set(v, Audio.VPitch, Fixed(Semitones(freq * player.Clock / 16777216.0)));
                Set(v, Audio.VPulseWidth, Fixed(Math.Clamp(pw / 40.96, 1, 99)));
                Set(v, Audio.VVolume, Fixed(heard ? master * Gain : 0));
                Set(v, Audio.VAttack, Fixed(AttackMs[s[b + 5] >> 4]));
                // (the chip's delay: a decay or release whose counter must wrap round first holds the level)
                var held = player.Envelopes[v].Held;
                Set(v, Audio.VDecay, Fixed(held ? HeldMs : DecayMs[s[b + 5] & 15]));
                Set(v, Audio.VSustain, Fixed((s[b + 6] >> 4) / 15.0 * 100));
                Set(v, Audio.VRelease, Fixed(held ? HeldMs : DecayMs[s[b + 6] & 15]));
                // ring modulation (on the triangle) and sync, both from the voice before: 1 from 3, 2 from 1, 3 from 2
                var before = (uint)((v + 2) % 3 + 1);
                var ring = (control & 4) != 0 && (waves & 1) != 0 ? before : 0;
                var sync = (control & 2) != 0 ? before : 0;
                Set(v, Audio.VModSource, ring | sync << 8);
                Set(v, Audio.VFilter, filtered ? (uint)mode << 4 : 0);   // its low, band and high outputs
                if (filtered)
                {
                    Set(v, Audio.VCutoff, Fixed(cutoff));
                    Set(v, Audio.VResonance, Fixed(resonance));
                }
                // a key on where the chip's envelope first rose after its gate was set, a key off where it
                // first fell after it was cleared: as late as the chip's delay makes them, or never
                var env = player.Envelopes[v];
                var (rose, fell) = (env.RoseAt, env.FellAt);
                if (letGo[v])
                {
                    writes.Add(new(v, Audio.VCmd, 2));                 // (a note let go last frame, as soon as it rose)
                    letGo[v] = false;
                }
                if (fell >= 0 && (rose < 0 || fell <= rose)) writes.Add(new(v, Audio.VCmd, 2));
                if (rose >= 0)
                {
                    // heard; let go in the same frame (or as it starts, wrapped round in the release): let go
                    // in the next, so that it sounds for a frame
                    writes.Add(new(v, Audio.VCmd, 1));
                    if (env.RoseLetGo || fell > rose) letGo[v] = true;
                }
                env.Take();
            }
            stream.Frames.Add(writes);
        }
        if (stream.Frames.Count > 0 && digiFrames * 20 >= stream.Frames.Count) AddDigi(stream, player);
        return stream;
    }

    // ── Digitized sound ──────────────────────────────────────────────

    /// <summary>A frame with this many writes to the volume register is digitized sound.</summary>
    private const int DigiWrites = 8;
    private const int DigiRate = 16_000;
    private const int DigiVoice = 3;

    /// <summary>
    /// The volume register's 4 bits as they were written, held between writes, at <see cref="DigiRate"/>
    /// from the first frame's play, the DC taken away (the C64's output has a capacitor too): a sample
    /// played on a fourth voice from the first frame, at its own rate.
    /// </summary>
    private static void AddDigi(RegisterStream stream, SidPlayer player)
    {
        var writes = player.VolumeWrites;
        var length = (int)(stream.Frames.Count / player.Rate * DigiRate);
        var samples = new sbyte[length];
        var perSample = player.Clock / DigiRate;
        var w = 0;
        var level = 15.0;
        while (w < writes.Count && writes[w].Time <= player.Start) level = writes[w++].Value & 15;
        double dc = level / 15, pole = Math.Exp(-2 * Math.PI * 20.0 / DigiRate);
        for (var i = 0; i < length; i++)
        {
            var at = player.Start + (long)(i * perSample);
            while (w < writes.Count && writes[w].Time <= at) level = writes[w++].Value & 15;
            var x = level / 15;
            dc = x + (dc - x) * pole;
            samples[i] = (sbyte)Math.Clamp(Math.Round((x - dc) * 200), -127, 127);
        }
        stream.Samples.Add(samples);
        stream.Voices = DigiVoice + 1;
        var first = stream.Frames[0];
        uint Fx(double x) => Fixed(x);
        first.AddRange(
        [
            new(DigiVoice, Audio.VSampleAddr, 0, stream.Samples.Count - 1),
            new(DigiVoice, Audio.VSampleLength, (uint)length),
            new(DigiVoice, Audio.VLoopStart, 0),
            new(DigiVoice, Audio.VLoopEnd, 0),
            new(DigiVoice, Audio.VSampleRate, DigiRate),
            new(DigiVoice, Audio.VSampleNote, Fx(60)),
            new(DigiVoice, Audio.VPitch, Fx(60)),
            new(DigiVoice, Audio.VSampleFormat, 1),
            new(DigiVoice, Audio.VVolume, Fx(Gain)),
            new(DigiVoice, Audio.VPan, Fx(0)),
            new(DigiVoice, Audio.VAttack, Fx(0)),
            new(DigiVoice, Audio.VDecay, Fx(0)),
            new(DigiVoice, Audio.VSustain, Fx(100)),
            new(DigiVoice, Audio.VRelease, Fx(5)),
            new(DigiVoice, Audio.VFilter, 0),
            new(DigiVoice, Audio.VCmd, Audio.CmdKeyOn),
        ]);
    }

    // ── HVSC's lengths ───────────────────────────────────────────────

    private static readonly Dictionary<string, Dictionary<string, double[]>> Lengths = new();

    /// <summary>
    /// The tunes' lengths in seconds from HVSC's Songlengths.md5 (in a DOCUMENTS folder, or beside, in
    /// the folders the song is in), by the song file's MD5; or null if there is none, or it is not there.
    /// </summary>
    public static double[]? SongLengths(string path, byte[] file)
    {
        for (var dir = Path.GetDirectoryName(Path.GetFullPath(path)); dir is not null; dir = Path.GetDirectoryName(dir))
        {
            foreach (var list in new[] { Path.Combine(dir, "DOCUMENTS", "Songlengths.md5"), Path.Combine(dir, "Songlengths.md5") })
            {
                if (!File.Exists(list)) continue;
                Dictionary<string, double[]>? table;
                lock (Lengths)
                    if (!Lengths.TryGetValue(list, out table))
                        Lengths[list] = table = ReadLengths(list);
                return table.TryGetValue(Convert.ToHexString(MD5.HashData(file)).ToLowerInvariant(), out var lengths) ? lengths : null;
            }
        }
        return null;
    }

    private static Dictionary<string, double[]> ReadLengths(string list)
    {
        var table = new Dictionary<string, double[]>();
        foreach (var line in File.ReadLines(list))
        {
            var eq = line.IndexOf('=');
            if (eq != 32 || line.StartsWith(';')) continue;
            table[line[..32].ToLowerInvariant()] = line[33..]
                .Split(' ', StringSplitOptions.RemoveEmptyEntries)
                .Select(Seconds).ToArray();
        }
        return table;
    }

    /// <summary>"3:25" or "3:25.120" (and a note in brackets after it) → seconds.</summary>
    private static double Seconds(string text)
    {
        var t = text.Split('(')[0];
        var colon = t.IndexOf(':');
        if (colon < 0) return DefaultSeconds;
        return int.TryParse(t[..colon], out var m) && double.TryParse(t[(colon + 1)..], NumberStyles.Float, CultureInfo.InvariantCulture, out var sec)
            ? m * 60 + sec : DefaultSeconds;
    }
}
