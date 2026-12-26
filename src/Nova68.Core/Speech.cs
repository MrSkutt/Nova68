namespace Nova68.Core;

/// <summary>
/// The speech synthesizer: English text, or phonemes in brackets ("[HH AH L OW]"), to 16-bit
/// mono samples at <see cref="Rate"/> that a voice of the sound chip plays. The letters become
/// phonemes by the rules of the Naval Research Laboratory (<see cref="SpeechRules"/>); each phoneme
/// is a target for a formant synthesizer in the manner of Klatt's: a glottal pulse through three
/// formants (and two fixed above them) for the vowels, noise through a band for the fricatives,
/// a closure and a burst for the stops. Formants and amplitudes glide from target to target.
/// </summary>
public static class Speech
{
    public const int Rate = 22_050;

    /// <summary>How it speaks: its pitch (Hz), speed (1 normal), the size of its throat (1 normal; above: a smaller one) and how much its pitch moves (0 a robot's).</summary>
    public readonly record struct Voice(double Pitch = 110, double Speed = 1, double Throat = 1, double Melody = 1)
    {
        public static readonly Voice Default = new(110, 1, 1, 1);
    }

    /// <summary>The text spoken in the default voice.</summary>
    public static short[] Say(string text) => Say(text, Voice.Default);

    public static short[] Say(string text, Voice voice)
    {
        var phonemes = SpeechRules.ToPhonemes(text);
        return Synthesize(phonemes, voice);
    }

    // ── Phonemes ─────────────────────────────────────────────────────

    private enum Kind { Vowel, Diphthong, Glide, Nasal, Fricative, VoicedFricative, Aspirate, Stop, VoicedStop, Affricate, VoicedAffricate, Pause }

    /// <summary>A phoneme's target: formants (Hz), its length (ms), and for a fricative or a burst its noise's band.</summary>
    private sealed record Ph(Kind Kind, int Ms, double F1, double F2, double F3,
        double E1 = 0, double E2 = 0, double E3 = 0, double Noise = 0, double Band = 0, double Loud = 1);

    private static readonly Dictionary<string, Ph> Table = new()
    {
        // vowels
        ["IY"] = new(Kind.Vowel, 130, 300, 2200, 2950),
        ["IH"] = new(Kind.Vowel, 90, 400, 1900, 2550),
        ["EH"] = new(Kind.Vowel, 100, 550, 1750, 2500),
        ["AE"] = new(Kind.Vowel, 140, 680, 1650, 2450),
        ["AA"] = new(Kind.Vowel, 140, 720, 1150, 2550),
        ["AO"] = new(Kind.Vowel, 140, 580, 900, 2550),
        ["AH"] = new(Kind.Vowel, 90, 620, 1200, 2550),
        ["UH"] = new(Kind.Vowel, 90, 460, 1100, 2350),
        ["UW"] = new(Kind.Vowel, 130, 320, 950, 2250),
        ["ER"] = new(Kind.Vowel, 130, 480, 1350, 1650),
        ["AX"] = new(Kind.Vowel, 60, 520, 1450, 2500, Loud: 0.8),
        // diphthongs: from F1–F3 to E1–E3
        ["EY"] = new(Kind.Diphthong, 150, 500, 1900, 2550, 320, 2200, 2900),
        ["AY"] = new(Kind.Diphthong, 170, 720, 1250, 2550, 350, 2050, 2800),
        ["OW"] = new(Kind.Diphthong, 150, 560, 1000, 2400, 360, 850, 2300),
        ["AW"] = new(Kind.Diphthong, 170, 720, 1250, 2550, 420, 950, 2350),
        ["OY"] = new(Kind.Diphthong, 180, 560, 900, 2450, 360, 2000, 2700),
        // glides and liquids
        ["W"] = new(Kind.Glide, 60, 300, 650, 2200, Loud: 0.7),
        ["WH"] = new(Kind.Glide, 70, 300, 650, 2200, Loud: 0.6),
        ["Y"] = new(Kind.Glide, 55, 270, 2100, 3000, Loud: 0.7),
        ["R"] = new(Kind.Glide, 60, 320, 1100, 1450, Loud: 0.7),
        ["L"] = new(Kind.Glide, 60, 330, 1050, 2800, Loud: 0.7),
        // nasals
        ["M"] = new(Kind.Nasal, 70, 260, 1100, 2150, Loud: 0.45),
        ["N"] = new(Kind.Nasal, 60, 260, 1700, 2600, Loud: 0.45),
        ["NG"] = new(Kind.Nasal, 70, 260, 2050, 2700, Loud: 0.45),
        // fricatives: their noise's centre and band
        ["S"] = new(Kind.Fricative, 100, 320, 1600, 2600, Noise: 5500, Band: 2000, Loud: 0.55),
        ["Z"] = new(Kind.VoicedFricative, 80, 260, 1600, 2600, Noise: 5500, Band: 2000, Loud: 0.4),
        ["SH"] = new(Kind.Fricative, 100, 320, 1800, 2400, Noise: 2800, Band: 1500, Loud: 0.6),
        ["ZH"] = new(Kind.VoicedFricative, 80, 260, 1800, 2400, Noise: 2800, Band: 1500, Loud: 0.4),
        ["F"] = new(Kind.Fricative, 90, 320, 1000, 2300, Noise: 6000, Band: 4000, Loud: 0.2),
        ["V"] = new(Kind.VoicedFricative, 60, 260, 1000, 2300, Noise: 6000, Band: 4000, Loud: 0.15),
        ["TH"] = new(Kind.Fricative, 80, 320, 1400, 2600, Noise: 5000, Band: 4000, Loud: 0.2),
        ["DH"] = new(Kind.VoicedFricative, 45, 260, 1400, 2600, Noise: 5000, Band: 4000, Loud: 0.12),
        ["HH"] = new(Kind.Aspirate, 55, 0, 0, 0, Loud: 0.5),
        // stops: the formants they start the next sound from, and their burst's band
        ["P"] = new(Kind.Stop, 60, 250, 900, 2200, Noise: 1200, Band: 2000, Loud: 0.4),
        ["B"] = new(Kind.VoicedStop, 50, 250, 900, 2200, Noise: 1200, Band: 2000, Loud: 0.3),
        ["T"] = new(Kind.Stop, 55, 250, 1750, 2700, Noise: 4500, Band: 2500, Loud: 0.5),
        ["D"] = new(Kind.VoicedStop, 45, 250, 1750, 2700, Noise: 4500, Band: 2500, Loud: 0.35),
        ["K"] = new(Kind.Stop, 60, 250, 1900, 2400, Noise: 2200, Band: 1500, Loud: 0.5),
        ["G"] = new(Kind.VoicedStop, 50, 250, 1900, 2400, Noise: 2200, Band: 1500, Loud: 0.35),
        ["CH"] = new(Kind.Affricate, 50, 300, 1800, 2400, Noise: 2800, Band: 1500, Loud: 0.6),
        ["JH"] = new(Kind.VoicedAffricate, 45, 260, 1800, 2400, Noise: 2800, Band: 1500, Loud: 0.4),
        // silences: a word's end (_), a comma's (,), a sentence's (.)
        ["_"] = new(Kind.Pause, 30, 0, 0, 0),
        [","] = new(Kind.Pause, 200, 0, 0, 0),
        ["."] = new(Kind.Pause, 350, 0, 0, 0),
        ["?"] = new(Kind.Pause, 350, 0, 0, 0),
    };

    /// <summary>The phonemes it knows, as they are written in brackets.</summary>
    public static IEnumerable<string> PhonemeNames => Table.Keys.Where(k => char.IsLetter(k[0]));

    public static bool IsPhoneme(string name) => Table.ContainsKey(name);

    // ── Segments ─────────────────────────────────────────────────────

    /// <summary>A stretch of sound with steady targets (or, for a diphthong, moving ones).</summary>
    private struct Seg
    {
        public int Length;                      // samples
        public double F1, F2, F3, E1, E2, E3;   // formants at its start and its end
        public double Voice;                    // the glottal pulse
        public double Aspiration;               // noise into the formants (HH)
        public double Frication, Noise, Band;   // noise through a band
        public double Pitch;                    // a factor on the voice's pitch at its middle
        public bool Follow;                     // its formants are the next sound's (HH, a stop's aspiration)
        public bool Sharp;                      // amplitudes change at once (a burst)
    }

    private static short[] Synthesize(List<string> phonemes, Voice voice)
    {
        if (!phonemes.Any(p => Table.TryGetValue(p, out var ph) && ph.Kind != Kind.Pause)) return [];
        var segs = Segments(phonemes, voice);
        var total = segs.Sum(s => s.Length);
        var output = new double[total];
        Render(segs, voice, output);
        return Normalize(output);
    }

    private static List<Seg> Segments(List<string> phonemes, Voice voice)
    {
        var segs = new List<Seg>();
        double speed = Math.Clamp(voice.Speed, 0.25, 4);
        int Samples(double ms) => Math.Max(1, (int)(ms * 0.85 / speed * Rate / 1000));

        // Where each phrase ends, for the melody: the pitch falls to its end, and rises before a question
        var count = phonemes.Count;
        var phraseEnd = new int[count];
        var question = new bool[count];
        for (int i = count - 1, end = count, q = 0; i >= 0; i--)
        {
            if (phonemes[i] is "." or "?" or ",") { end = i; q = phonemes[i] == "?" ? 1 : 0; }
            phraseEnd[i] = end;
            question[i] = q == 1;
        }
        var phraseStart = 0;
        var firstVowelOfWord = true;
        double melody = Math.Clamp(voice.Melody, 0, 3);

        for (var i = 0; i < count; i++)
        {
            var name = phonemes[i];
            if (!Table.TryGetValue(name, out var ph)) continue;
            var next = NextSounding(phonemes, i + 1);
            var lastVowel = ph.Kind is Kind.Vowel or Kind.Diphthong && !HasVowelBefore(phonemes, i + 1, phraseEnd[i]);
            // the melody: the phrase falls from 1.1 to 0.85, a word's first vowel a little above it, and the last vowel of a question rises
            double along = phraseEnd[i] > phraseStart ? (double)(i - phraseStart) / (phraseEnd[i] - phraseStart) : 0;
            var pitch = 1.1 - 0.25 * along;
            if (ph.Kind is Kind.Vowel or Kind.Diphthong)
            {
                if (firstVowelOfWord) pitch += 0.12;
                firstVowelOfWord = false;
                if (lastVowel && question[i]) pitch = 1.35;
            }
            pitch = 1 + (pitch - 1) * melody;

            switch (ph.Kind)
            {
                case Kind.Pause:
                    segs.Add(new Seg { Length = Samples(ph.Ms), F1 = 500, F2 = 1500, F3 = 2500, Follow = true, Pitch = pitch });
                    firstVowelOfWord = true;
                    if (name != "_") phraseStart = i + 1;
                    break;
                case Kind.Vowel or Kind.Diphthong or Kind.Glide or Kind.Nasal:
                {
                    var ms = ph.Ms * (lastVowel ? 1.4 : 1.0);
                    var end = ph.Kind == Kind.Diphthong;
                    segs.Add(new Seg
                    {
                        Length = Samples(ms), F1 = ph.F1, F2 = ph.F2, F3 = ph.F3,
                        E1 = end ? ph.E1 : ph.F1, E2 = end ? ph.E2 : ph.F2, E3 = end ? ph.E3 : ph.F3,
                        Voice = ph.Loud, Pitch = pitch,
                    });
                    break;
                }
                case Kind.Fricative or Kind.VoicedFricative:
                {
                    var voiced = ph.Kind == Kind.VoicedFricative;
                    segs.Add(Steady(Samples(ph.Ms), ph, pitch) with
                    {
                        Voice = voiced ? 0.35 : 0, Frication = ph.Loud, Noise = ph.Noise, Band = ph.Band,
                    });
                    break;
                }
                case Kind.Aspirate:
                    segs.Add(new Seg { Length = Samples(ph.Ms), Aspiration = ph.Loud, Follow = true, Pitch = pitch });
                    break;
                case Kind.Stop or Kind.VoicedStop or Kind.Affricate or Kind.VoicedAffricate:
                {
                    var voiced = ph.Kind is Kind.VoicedStop or Kind.VoicedAffricate;
                    var affricate = ph.Kind is Kind.Affricate or Kind.VoicedAffricate;
                    // the closure: silence, or the voice's low hum through the closed mouth
                    segs.Add(Steady(Samples(ph.Ms), ph, pitch) with { Voice = voiced ? 0.08 : 0 });
                    if (affricate)
                        segs.Add(Steady(Samples(voiced ? 60 : 75), ph, pitch) with
                        {
                            Voice = voiced ? 0.3 : 0, Frication = ph.Loud, Noise = ph.Noise, Band = ph.Band, Sharp = true,
                        });
                    else
                    {
                        segs.Add(Steady(Samples(12), ph, pitch) with
                        {
                            Frication = ph.Loud * 1.3, Noise = ph.Noise, Band = ph.Band, Sharp = true,
                            Voice = voiced ? 0.15 : 0,
                        });
                        // a voiceless stop before a vowel breathes into it
                        if (!voiced && next is { } n && Table[n].Kind is Kind.Vowel or Kind.Diphthong or Kind.Glide)
                            segs.Add(new Seg { Length = Samples(40), Aspiration = 0.45, Follow = true, Pitch = pitch });
                    }
                    break;
                }
            }
        }

        // The formants of HH, an aspiration and a pause are the next sound's
        for (var i = segs.Count - 1; i >= 0; i--)
        {
            if (!segs[i].Follow) continue;
            var s = segs[i];
            if (i + 1 < segs.Count) { s.F1 = s.E1 = segs[i + 1].F1; s.F2 = s.E2 = segs[i + 1].F2; s.F3 = s.E3 = segs[i + 1].F3; }
            else if (i > 0) { s.F1 = s.E1 = segs[i - 1].E1; s.F2 = s.E2 = segs[i - 1].E2; s.F3 = s.E3 = segs[i - 1].E3; }
            else { s.F1 = s.E1 = 500; s.F2 = s.E2 = 1500; s.F3 = s.E3 = 2500; }
            segs[i] = s;
        }
        // A little silence at the end, for the last sound to fade
        segs.Add(new Seg
        {
            Length = Samples(60), Follow = true, Pitch = segs.Count > 0 ? segs[^1].Pitch : 1,
            F1 = segs.Count > 0 ? segs[^1].E1 : 500, F2 = segs.Count > 0 ? segs[^1].E2 : 1500, F3 = segs.Count > 0 ? segs[^1].E3 : 2500,
        });
        for (var i = 0; i < segs.Count; i++)
        {
            var s = segs[i];
            if (s.E1 == 0) { s.E1 = s.F1; s.E2 = s.F2; s.E3 = s.F3; }
            segs[i] = s;
        }
        return segs;
    }

    private static Seg Steady(int length, Ph ph, double pitch) => new()
    {
        Length = length, F1 = ph.F1, F2 = ph.F2, F3 = ph.F3, E1 = ph.F1, E2 = ph.F2, E3 = ph.F3, Pitch = pitch,
    };

    private static string? NextSounding(List<string> phonemes, int from)
    {
        for (var i = from; i < phonemes.Count; i++)
            if (Table.TryGetValue(phonemes[i], out var ph)) return ph.Kind == Kind.Pause ? null : phonemes[i];
        return null;
    }

    private static bool HasVowelBefore(List<string> phonemes, int from, int end)
    {
        for (var i = from; i < end && i < phonemes.Count; i++)
            if (Table.TryGetValue(phonemes[i], out var ph) && ph.Kind is Kind.Vowel or Kind.Diphthong) return true;
        return false;
    }

    // ── The synthesizer ──────────────────────────────────────────────

    /// <summary>Klatt's resonator: unity gain at 0 Hz.</summary>
    private struct Resonator
    {
        private double _a, _b, _c, _y1, _y2;

        public void Set(double freq, double band)
        {
            var r = Math.Exp(-Math.PI * band / Rate);
            _c = -r * r;
            _b = 2 * r * Math.Cos(2 * Math.PI * freq / Rate);
            _a = 1 - _b - _c;
        }

        public double Run(double x)
        {
            var y = _a * x + _b * _y1 + _c * _y2;
            _y2 = _y1;
            _y1 = y;
            return y;
        }
    }

    /// <summary>A band-pass of 0 dB at its centre (the RBJ cookbook's), for the noise of the fricatives.</summary>
    private struct BandPass
    {
        private double _b0, _b2, _a1, _a2, _x1, _x2, _y1, _y2;

        public void Set(double freq, double band)
        {
            freq = Math.Min(freq, Rate * 0.45);
            var w = 2 * Math.PI * freq / Rate;
            var q = Math.Max(0.3, freq / Math.Max(band, 1));
            var alpha = Math.Sin(w) / (2 * q);
            var a0 = 1 + alpha;
            _b0 = alpha / a0;
            _b2 = -alpha / a0;
            _a1 = -2 * Math.Cos(w) / a0;
            _a2 = (1 - alpha) / a0;
        }

        public double Run(double x)
        {
            var y = _b0 * x + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
            _x2 = _x1; _x1 = x;
            _y2 = _y1; _y1 = y;
            return y;
        }
    }

    /// <summary>A value that follows its target smoothly (two one-pole filters after each other).</summary>
    private struct Glide(double ms)
    {
        private readonly double _k = 1 - Math.Exp(-1000.0 / (Math.Max(ms, 0.1) * Rate));
        private double _a, _b;
        private bool _started;

        public double Run(double target)
        {
            if (!_started) { _a = _b = target; _started = true; }
            _a += (target - _a) * _k;
            _b += (_a - _b) * _k;
            return _b;
        }
    }

    private static void Render(List<Seg> segs, Voice voice, double[] output)
    {
        var rnd = new Random(68);
        double Noise() => rnd.NextDouble() * 2 - 1;
        var throat = Math.Clamp(voice.Throat, 0.6, 1.6);
        var basePitch = Math.Clamp(voice.Pitch, 40, 600);
        double melody = Math.Clamp(voice.Melody, 0, 3);

        Resonator r1 = new(), r2 = new(), r3 = new(), r4 = new(), r5 = new();
        r4.Set(3500 * throat, 250);
        r5.Set(4500 * Math.Min(throat, 1.15), 300);
        var fric = new BandPass();
        Glide g1 = new(14), g2 = new(16), g3 = new(18), gPitch = new(40), gNoise = new(5);
        Glide gVoiceSoft = new(10), gAspSoft = new(8), gFricSoft = new(8);
        Glide gVoiceSharp = new(2), gAspSharp = new(2), gFricSharp = new(1.5);

        double phase = 0, glottis = 0, lastGlottis = 0;
        var at = 0;
        foreach (var s in segs)
        {
            for (var n = 0; n < s.Length; n++, at++)
            {
                var t = (double)n / s.Length;
                // the targets: a diphthong moves through its length
                var f1 = g1.Run((s.F1 + (s.E1 - s.F1) * t) * throat);
                var f2 = g2.Run((s.F2 + (s.E2 - s.F2) * t) * throat);
                var f3 = g3.Run((s.F3 + (s.E3 - s.F3) * t) * throat);
                var av = s.Sharp ? gVoiceSharp.Run(s.Voice) : gVoiceSoft.Run(s.Voice);
                var ah = s.Sharp ? gAspSharp.Run(s.Aspiration) : gAspSoft.Run(s.Aspiration);
                var af = s.Sharp ? gFricSharp.Run(s.Frication) : gFricSoft.Run(s.Frication);
                if (s.Sharp) { gVoiceSoft.Run(av); gAspSoft.Run(ah); gFricSoft.Run(af); }
                else { gVoiceSharp.Run(av); gAspSharp.Run(ah); gFricSharp.Run(af); }
                var noiseCentre = gNoise.Run(s.Noise > 0 ? s.Noise * Math.Min(throat, 1.2) : 3000);

                // the pitch: the melody, a slow wander and a little vibrato
                var wander = 1 + melody * (0.012 * Math.Sin(at * 2 * Math.PI * 5.2 / Rate) + 0.008 * Math.Sin(at * 2 * Math.PI * 1.3 / Rate));
                var f0 = basePitch * gPitch.Run(s.Pitch) * wander;

                // the glottal pulse (Rosenberg's), and its slope as the lips radiate it
                phase += f0 / Rate;
                if (phase >= 1) phase -= 1;
                const double open = 0.4, close = 0.16;
                glottis = phase < open ? 0.5 * (1 - Math.Cos(Math.PI * phase / open))
                    : phase < open + close ? Math.Cos(Math.PI * (phase - open) / (2 * close))
                    : 0;
                var pulse = (glottis - lastGlottis) * Rate / (f0 * 4);
                lastGlottis = glottis;
                var breath = Noise() * 0.03 * (glottis > 0.05 ? 1 : 0.3);

                r1.Set(f1, 60 + f1 * 0.08);
                r2.Set(f2, 80 + f2 * 0.05);
                r3.Set(f3, 120 + f3 * 0.04);
                var source = av * (pulse + breath) + ah * Noise() * 0.6;
                var cascade = r5.Run(r4.Run(r3.Run(r2.Run(r1.Run(source)))));

                fric.Set(noiseCentre, Math.Max(s.Band, 500));
                var hiss = fric.Run(Noise()) * af;
                output[at] = cascade * 0.5 + hiss * 2.6;
            }
        }
    }

    private static short[] Normalize(double[] x)
    {
        // a gentle high-pass, so that no offset is left, then the peak at 90 %
        double prevIn = 0, prevOut = 0;
        for (var i = 0; i < x.Length; i++)
        {
            var y = x[i] - prevIn + 0.995 * prevOut;
            prevIn = x[i];
            prevOut = y;
            x[i] = y;
        }
        var peak = x.Length == 0 ? 0 : x.Max(Math.Abs);
        var gain = peak > 1e-9 ? 0.9 * 32767 / peak : 0;
        var result = new short[x.Length];
        for (var i = 0; i < x.Length; i++) result[i] = (short)Math.Clamp(Math.Round(x[i] * gain), -32768, 32767);
        return result;
    }
}
