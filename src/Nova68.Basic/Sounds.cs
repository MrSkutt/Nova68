namespace Nova68.Basic;

/// <summary>
/// The sounds of a program, made when it is compiled: AMOS Like Basic's sound effects
/// (PLAY LASER and so on, worked out exactly as its ChiptuneSynth does) and WAV files for
/// SAM. Each becomes 16-bit mono samples, big endian, that a voice of the sound chip plays.
/// </summary>
public sealed class SoundSet
{
    public sealed record Entry(string Key, short[] Samples, int Rate, int Index);

    private readonly List<Entry> _entries = [];

    public IReadOnlyList<Entry> Entries => _entries;

    /// <summary>The effects of PLAY, by name.</summary>
    public static readonly string[] Effects = ["JUMP", "LASER", "EXPLOSION", "COIN", "BLIP", "HIT", "POWERUP"];

    private const int EffectRate = 22_050;

    public int AddEffect(string name)
    {
        var key = "effect:" + name;
        var found = _entries.FindIndex(e => e.Key == key);
        if (found >= 0) return found;
        var samples = name switch
        {
            "LASER" => Effect(0.15, 0.25, p => 1200 - 1000 * p, Sq, 0.01, 0.02, 0.3, 0.1),
            "EXPLOSION" => Effect(0.5, 0.4, _ => 0, Wn, 0.01, 0.1, 0.2, 0.35),
            "JUMP" => Effect(0.2, 0.3, p => 400 + 400 * p, Sq, 0.01, 0.05, 0.5, 0.1),
            "COIN" => Effect(0.15, 0.3, Arpeggio([523.25, 659.25, 783.99], 0.15, 0.05), Sq, 0.01, 0.02, 0.6, 0.08),
            "HIT" => Effect(0.1, 0.5, _ => 0, Wn, 0.001, 0.02, 0.1, 0.05),
            "POWERUP" => Effect(0.4, 0.3, Arpeggio([261.63, 329.63, 392.00, 523.25], 0.4, 0.1), Tri, 0.01, 0.1, 0.7, 0.2),
            "BLIP" => Effect(0.08, 0.25, _ => 800, Sq, 0.01, 0.01, 0.5, 0.05),
            _ => throw new ArgumentException(name),
        };
        _entries.Add(new Entry(key, samples, EffectRate, _entries.Count));
        return _entries.Count - 1;
    }

    /// <summary>The drums of PLAY WAVE "Drums", in the order the runtime knows them.</summary>
    public static readonly string[] DrumNames = ["BD", "SD", "HH", "OH", "CY", "TM"];

    /// <summary>The sound numbers of the drums, once they are added.</summary>
    public int[]? Drums { get; private set; }

    public void AddDrums()
    {
        if (Drums is not null) return;
        Drums = DrumNames.Select(name =>
        {
            var samples = name switch
            {
                "BD" => Drum(0.25, (p, ph, r) => (Math.Sin(2 * Math.PI * ph) + r * 0.1) * (1 - p) * 0.9, p => 180 - 160 * p),
                "SD" => Drum(0.15, (p, ph, r) => (Math.Sin(2 * Math.PI * ph) * 0.4 + r * 0.6) * Math.Exp(-p * 8) * 0.8, _ => 180),
                "HH" => Drum(0.05, (p, _, r) => r * Math.Exp(-p * 20) * 0.6, _ => 0),
                "OH" => Drum(0.15, (p, _, r) => r * Math.Exp(-p * 6) * 0.6, _ => 0),
                "CY" => Drum(0.4, (p, _, r) => r * Math.Exp(-p * 4) * 0.5, _ => 0),
                _ => Drum(0.2, (p, ph, r) => (Math.Sin(2 * Math.PI * ph) + r * 0.15) * Math.Exp(-p * 6) * 0.8, p => 120 - 80 * p),
            };
            _entries.Add(new Entry("drum:" + name, samples, EffectRate, _entries.Count));
            return _entries.Count - 1;
        }).ToArray();
    }

    // ChiptuneSynth's drums: shape(fraction of the sound, phase, noise) at the pitch freq(fraction)
    private static short[] Drum(double seconds, Func<double, double, double, double> shape, Func<double, double> freq)
    {
        var rnd = new Random(1);
        var n = (int)(EffectRate * seconds);
        var buf = new short[n];
        double phase = 0;
        for (var i = 0; i < n; i++)
        {
            var p = (double)i / n;
            buf[i] = (short)Math.Clamp(Math.Round(shape(p, phase, rnd.NextDouble() * 2 - 1) * 32767), -32768, 32767);
            phase += freq(p) / EffectRate;
            if (phase >= 1) phase -= 1;
        }
        return buf;
    }

    /// <summary>A sound made by <paramref name="make"/> once for its key (TRACK SFX's recordings).</summary>
    public int AddRecorded(string key, Func<short[]> make, int rate)
    {
        var found = _entries.FindIndex(e => e.Key == key);
        if (found >= 0) return found;
        _entries.Add(new Entry(key, make(), rate, _entries.Count));
        return _entries.Count - 1;
    }

    /// <summary>Words as speech (SAY), in the speech synthesizer's default voice.</summary>
    public int AddSpeech(string text)
    {
        var key = "say:" + text;
        var found = _entries.FindIndex(e => e.Key == key);
        if (found >= 0) return found;
        var samples = Nova68.Core.Speech.Say(text);
        if (samples.Length == 0) samples = new short[1];
        _entries.Add(new Entry(key, samples, Nova68.Core.Speech.Rate, _entries.Count));
        return _entries.Count - 1;
    }

    /// <summary>A WAV file (PCM, 8 or 16 bits, mono or stereo), made mono.</summary>
    public int AddWav(string path, int line)
    {
        var key = "wav:" + path;
        var found = _entries.FindIndex(e => e.Key == key);
        if (found >= 0) return found;
        byte[] data;
        try
        {
            data = File.ReadAllBytes(path);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            throw new BasicError(line, $"Cannot read the sound {Path.GetFileName(path)}: {e.Message}");
        }
        var (samples, rate) = ReadWav(data) ?? throw new BasicError(line,
            $"{Path.GetFileName(path)} is not a WAV file Nova 68 can play (PCM, 8 or 16 bits, mono or stereo)");
        _entries.Add(new Entry(key, samples, rate, _entries.Count));
        return _entries.Count - 1;
    }

    public static (short[] Samples, int Rate)? ReadWav(byte[] d)
    {
        static int U16(byte[] b, int p) => b[p] | b[p + 1] << 8;
        static int U32(byte[] b, int p) => b[p] | b[p + 1] << 8 | b[p + 2] << 16 | b[p + 3] << 24;
        if (d.Length < 12 || U32(d, 0) != 0x46464952 || U32(d, 8) != 0x45564157) return null; // RIFF, WAVE
        int channels = 0, rate = 0, bits = 0, format = 0;
        for (var p = 12; p + 8 <= d.Length;)
        {
            var id = U32(d, p);
            var size = U32(d, p + 4);
            var body = p + 8;
            if (size < 0 || body + size > d.Length) size = d.Length - body;
            if (id == 0x20746D66 && size >= 16) // "fmt "
            {
                format = U16(d, body);
                channels = U16(d, body + 2);
                rate = U32(d, body + 4);
                bits = U16(d, body + 14);
                if (format == 0xFFFE && size >= 26) format = U16(d, body + 24); // WAVE_FORMAT_EXTENSIBLE
            }
            else if (id == 0x61746164) // "data"
            {
                if (format != 1 || channels is < 1 or > 2 || bits is not (8 or 16) || rate <= 0) return null;
                var frameSize = channels * bits / 8;
                var frames = size / frameSize;
                var samples = new short[frames];
                for (var f = 0; f < frames; f++)
                {
                    var sum = 0;
                    for (var c = 0; c < channels; c++)
                    {
                        var at = body + f * frameSize + c * bits / 8;
                        sum += bits == 8 ? (d[at] - 128) << 8 : (short)U16(d, at);
                    }
                    samples[f] = (short)(sum / channels);
                }
                return (samples, rate);
            }
            p = body + size + (size & 1);
        }
        return null;
    }

    /// <summary>The samples as the sound chip reads them: 16 bits, big endian.</summary>
    public static byte[] BigEndian(short[] samples)
    {
        var b = new byte[samples.Length * 2];
        for (var i = 0; i < samples.Length; i++)
        {
            b[i * 2] = (byte)(samples[i] >> 8);
            b[i * 2 + 1] = (byte)samples[i];
        }
        return b;
    }

    // ── ChiptuneSynth's effects ──────────────────────────────────────

    private static short[] Effect(double seconds, double volume, Func<double, double> freqAt,
        Func<double, double, double> wave, double attack, double decay, double sustain, double release)
    {
        var rnd = new Random(2);
        var n = (int)(EffectRate * seconds);
        var buf = new short[n];
        double phase = 0;
        int a = (int)(EffectRate * attack), d = (int)(EffectRate * decay), r = (int)(EffectRate * release);
        if (a + d + r > n) a = d = r = n / 3;
        for (var i = 0; i < n; i++)
        {
            var p = (double)i / n;
            var env = i < a ? (double)i / a
                : i < a + d ? 1.0 - (double)(i - a) / d * (1 - sustain)
                : i < n - r ? sustain
                : sustain * (1.0 - (double)(i - (n - r)) / r);
            var v = wave(phase, rnd.NextDouble() * 2 - 1) * volume * env;
            buf[i] = (short)Math.Clamp(Math.Round(v * 32767), -32768, 32767);
            phase += freqAt(p) / EffectRate;
            if (phase >= 1) phase -= 1;
        }
        return buf;
    }

    private static double Sq(double ph, double _) => ph < 0.5 ? 1 : -1;
    private static double Tri(double ph, double _) => ph < 0.5 ? 4 * ph - 1 : 3 - 4 * ph;
    private static double Wn(double _, double r) => r;

    private static Func<double, double> Arpeggio(double[] notes, double total, double step) =>
        p => notes[(int)(p * total / step) % notes.Length];
}
