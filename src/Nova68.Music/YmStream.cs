using Nova68.Core;

namespace Nova68.Music;

/// <summary>
/// A YM song on Nova 68's voices, frame by frame, as a register stream. The YM2149's three channels
/// each get a square-wave voice for their tone, a noise voice and a sample voice for its digidrums:
/// <list type="bullet">
/// <item>the tone's period and the noise's become pitches, the 4-bit volumes the chip's levels (3 dB steps);</item>
/// <item>the envelope is followed frame by frame; fast and repeating (a buzzer) it is a waveform of its own,
/// a saw or a triangle, ring-modulated by the tone when that is on;</item>
/// <item>YM5 and YM6's effects: digidrums are played as samples at the timer's rate; SID voices are a
/// ring modulation at the timer's rate; a sync buzzer is a buzzer at it.</item>
/// </list>
/// Not the chip itself, but its sound on Nova's: what the Amiga's PlaySID did for the C64.
/// </summary>
public static class YmStream
{
    private const int Tone = 0, Noise = 3, Drum = 6;
    private const double ToneGain = 30, NoiseGain = 20, BuzzGain = 26, DrumGain = 40;
    /// <summary>From this many envelope ramps a second a repeating envelope is a sound (a buzzer), not a fade.</summary>
    private const double BuzzFrom = 30;
    private const double MfpClock = 2_457_600;
    private static readonly int[] PreDivide = [0, 4, 10, 16, 50, 64, 100, 200];
    private static readonly double[] Pan = [-30, 0, 30];

    /// <summary>The chip's output for a level 0 – 15 (fractions too): 3 dB a step, 0 silent.</summary>
    public static double Level(double level) => level <= 0 ? 0 : Math.Pow(2, (Math.Min(level, 15) - 15) / 2.0);

    private static uint Fixed(double x) => (uint)(int)Math.Clamp(Math.Round(x * 65536.0), int.MinValue, int.MaxValue);
    private static double Semitones(double hz) => 69 + 12 * Math.Log2(Math.Clamp(hz, 1, 30000) / 440.0);

    public static RegisterStream From(YmFile ym)
    {
        var stream = new RegisterStream
        {
            Title = ym.Author.Length > 0 ? $"{ym.Title} – {ym.Author}" : ym.Title,
            Voices = 9,
            Rate = ym.Rate,
            LoopFrame = ym.LoopFrame,
        };
        stream.Samples.AddRange(ym.Drums);
        var written = new Dictionary<(int, uint), uint>();
        double envPos = 0;
        var shape = 0;
        var dt = 1.0 / ym.Rate;

        for (var f = 0; f < ym.Frames.Length; f++)
        {
            var r = ym.Frames[f];
            var writes = new List<RegisterStream.Write>();
            void Set(int voice, uint reg, uint value)
            {
                if (written.TryGetValue((voice, reg), out var old) && old == value) return;
                written[(voice, reg)] = value;
                writes.Add(new(voice, reg, value));
            }
            void Command(int voice, uint command) => writes.Add(new(voice, Audio.VCmd, command));

            if (f == 0)
                for (var v = 0; v < 9; v++)
                {
                    // every register the voice has, as this song wants it: nothing left from another song
                    for (var reg = Audio.VPitch; reg <= Audio.VLfo2Delay + 8; reg += 4)
                        if (reg != Audio.VSamplePos + 4) Set(v, reg, reg switch
                        {
                            Audio.VPitch => Fixed(60),
                            Audio.VPan => Fixed(Pan[v % 3]),
                            Audio.VWave => (uint)(v / 3 == 1 ? Audio.Wave.Noise : Audio.Wave.Square),
                            Audio.VPulseWidth => Fixed(50),
                            Audio.VAttack => Fixed(1),
                            Audio.VSustain => Fixed(100),
                            Audio.VRelease => Fixed(5),
                            Audio.VCutoff => Fixed(18000),
                            Audio.VFenvDecay => Fixed(1),
                            Audio.VEchoTime => Fixed(300),
                            Audio.VSampleNote => Fixed(60),
                            Audio.VSampleRate => 44100,
                            _ => 0,
                        });
                    if (v < Drum) Command(v, 1);                   // key on: the volume does the rest
                }

            // The envelope: restarted when its shape is written (0xFF: not written)
            if (r[13] != 0xFF) { shape = r[13] & 15; envPos = 0; }
            var period = r[11] | r[12] << 8;
            var ramps = ym.Clock / (256.0 * Math.Max(1, period));  // a second
            var noisePeriod = Math.Max(1, r[6] & 31);
            var noiseHz = ym.Clock / (16.0 * noisePeriod) / 16;    // Nova's noise steps 16 times its pitch

            // The effects of YM5 and YM6: on which channel, what, and the timer's rate
            var sid = new double[3];
            var sync = new double[3];
            var drum = new[] { -1, -1, -1 };
            var drumRate = new double[3];
            if (ym.Version >= 5)
            {
                Effect(r[1] >> 4, r[6] >> 5, r[14], ym.Version == 5 ? 0 : -1);
                Effect(r[3] >> 4, r[8] >> 5, r[15], ym.Version == 5 ? 1 : -1);
                void Effect(int code, int tp, int tc, int kind)
                {
                    var channel = (code & 3) - 1;
                    if (channel < 0 || tp == 0 || tc == 0) return;
                    var type = kind >= 0 ? kind : code >> 2 & 3;
                    var hz = MfpClock / PreDivide[tp & 7] / tc;
                    switch (type)
                    {
                        case 0:                                     // SID voice
                        case 2: sid[channel] = hz; break;           // (a sine SID: the same)
                        case 1:                                     // a digidrum: its number in the channel's volume
                            drum[channel] = r[8 + channel] & 31;
                            drumRate[channel] = hz;
                            break;
                        case 3: sync[channel] = hz; break;          // sync buzzer
                    }
                }
            }

            for (var c = 0; c < 3; c++)
            {
                var tonePeriod = Math.Max(1, r[2 * c] | (r[2 * c + 1] & 15) << 8);
                var toneHz = ym.Clock / (16.0 * tonePeriod);
                var toneOn = (r[7] & (1 << c)) == 0 && toneHz < 15000;
                var noiseOn = (r[7] & (8 << c)) == 0;
                var volume = r[8 + c] & 0x1F;
                var envelope = (volume & 0x10) != 0;
                var repeating = (shape & 8) != 0 && (shape & 1) == 0;
                var buzz = envelope && (sync[c] > 0 || repeating && ramps >= BuzzFrom);
                var level = envelope ? EnvelopeLevel(shape, envPos + ramps * dt / 2) : volume & 15;
                if (drum[c] >= 0) level = 0;                        // (the volume holds the drum's number)

                // The tone's voice: a square at the tone, or the buzzer's wave, ring-modulated by the tone
                if (buzz && (toneOn || !noiseOn))
                {
                    var triangle = shape is 10 or 14;
                    var waveHz = sync[c] > 0 ? sync[c] : triangle ? ramps / 2 : ramps;
                    Set(Tone + c, Audio.VWave, (uint)(triangle ? Audio.Wave.Triangle : Audio.Wave.Sawtooth));
                    Set(Tone + c, Audio.VPitch, Fixed(Semitones(waveHz)));
                    Set(Tone + c, Audio.VVolume, Fixed(BuzzGain));
                    Ring(c, toneOn ? toneHz / waveHz : 0);
                }
                else
                {
                    var hz = toneOn ? toneHz : sid[c];              // a SID voice without the tone: a square at its rate
                    Set(Tone + c, Audio.VWave, (uint)Audio.Wave.Square);
                    Set(Tone + c, Audio.VPitch, Fixed(Semitones(hz > 0 ? hz : 440)));
                    Set(Tone + c, Audio.VVolume, Fixed(toneOn || sid[c] > 0 ? Level(level) * ToneGain : 0));
                    Ring(c, toneOn && sid[c] > 0 ? sid[c] / toneHz : 0);
                }

                // The noise's voice
                Set(Noise + c, Audio.VPitch, Fixed(Semitones(noiseHz)));
                Set(Noise + c, Audio.VVolume, Fixed(noiseOn ? (buzz ? 0.35 : Level(level)) * NoiseGain : 0));

                // A digidrum: its sample from the start, at the timer's rate (each frame it is there, as ST-Sound)
                if (drum[c] >= 0 && drum[c] < ym.Drums.Count)
                {
                    var d = Drum + c;
                    writes.Add(new(d, Audio.VSampleAddr, 0, drum[c]));
                    Set(d, Audio.VSampleLength, (uint)ym.Drums[drum[c]].Length);
                    Set(d, Audio.VSampleRate, (uint)Math.Round(drumRate[c]));
                    Set(d, Audio.VSampleFormat, 1);
                    Set(d, Audio.VVolume, Fixed(DrumGain));
                    writes.Add(new(d, Audio.VSamplePos, 0));
                    Command(d, 1);
                }
            }
            envPos += ramps * dt;
            if (envPos > 1e6) envPos = 2 + envPos % 2;              // (only whether it is past its first ramp, and its phase, matter)
            stream.Frames.Add(writes);

            void Ring(int c, double ratio)
            {
                if (ratio <= 0)
                {
                    Set(Tone + c, Audio.VOsc2, 0);
                    return;
                }
                Set(Tone + c, Audio.VOsc2, 1 | 1 << 8);            // a square, ringing
                Set(Tone + c, Audio.VOsc2Pitch, Fixed(1200 * Math.Log2(ratio)));
            }
        }
        return stream;
    }

    /// <summary>The envelope's level 0 – 15 at <paramref name="pos"/> ramps from its start, for shape 0 – 15.</summary>
    public static double EnvelopeLevel(int shape, double pos)
    {
        var n = (int)Math.Floor(pos);
        var frac = pos - n;
        var attack = (shape & 4) != 0;
        if ((shape & 8) == 0)                                       // 0 – 7: one ramp, then silence
            return n == 0 ? attack ? 15 * frac : 15 * (1 - frac) : 0;
        var alternate = (shape & 2) != 0;
        if ((shape & 1) != 0)                                       // 9, 11, 13, 15: one ramp, then held
        {
            if (n == 0) return attack ? 15 * frac : 15 * (1 - frac);
            return attack ^ alternate ? 15 : 0;
        }
        var up = attack ^ (alternate && (n & 1) == 1);              // 8, 10, 12, 14: round and round
        return up ? 15 * frac : 15 * (1 - frac);
    }
}
