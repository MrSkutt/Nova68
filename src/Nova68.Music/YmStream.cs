using Nova68.Core;

namespace Nova68.Music;

/// <summary>
/// A YM song on Nova 68's YM2149 (<see cref="Ym2149"/>), frame by frame, as a register stream: each frame
/// the registers that changed, written to the chip in the sound chip's block (voice $30's place); the
/// envelope's shape whenever the frame writes it (which starts it again, as on the chip). YM5 and YM6's
/// effects, which ST players made with the MFP's timers, the chip does itself: a SID voice, a digidrum (its
/// sample in the song) and a sync buzzer, at the timer's rate.
/// </summary>
public static class YmStream
{
    /// <summary>The stream's "voice" for the YM's registers: <see cref="Audio.YmBase"/> / $100.</summary>
    public const int YmVoice = (int)(Audio.YmBase / Audio.VoiceStride);
    private const double MfpClock = 2_457_600;
    private static readonly int[] PreDivide = [0, 4, 10, 16, 50, 64, 100, 200];
    private static readonly double[] Pan = [-30, 0, 30];

    /// <summary>The chip's output for a level 0 – 15 (fractions too): 3 dB a step, 0 silent.</summary>
    public static double Level(double level) => level <= 0 ? 0 : Math.Pow(2, (Math.Min(level, 15) - 15) / 2.0);

    private static uint Fixed(double x) => (uint)(int)Math.Clamp(Math.Round(x * 65536.0), int.MinValue, int.MaxValue);

    public static RegisterStream From(YmFile ym)
    {
        var stream = new RegisterStream
        {
            Title = ym.Author.Length > 0 ? $"{ym.Title} – {ym.Author}" : ym.Title,
            Voices = 0,
            Ym = true,
            Rate = ym.Rate,
            LoopFrame = ym.LoopFrame,
        };
        stream.Samples.AddRange(ym.Drums);
        var written = new Dictionary<uint, uint>();

        for (var f = 0; f < ym.Frames.Length; f++)
        {
            var r = ym.Frames[f];
            var writes = new List<RegisterStream.Write>();
            void Set(uint reg, uint value, bool always = false)
            {
                if (!always && written.TryGetValue(reg, out var old) && old == value) return;
                written[reg] = value;
                writes.Add(new(YmVoice, reg, value));
            }

            if (f == 0)
            {
                // the chip as this song wants it: its clock, its channels spread a little, nothing left from another song
                Set(Ym2149.ClockReg, (uint)Math.Clamp(ym.Clock, 100_000, 8_000_000));
                Set(Ym2149.VolumeReg, Fixed(100));
                for (var c = 0; c < 3; c++)
                {
                    Set(Ym2149.PanReg + (uint)c * 4, Fixed(Pan[c]));
                    Set(Ym2149.FxReg + (uint)c * 0x10, Ym2149.FxNone);
                }
            }

            // The effects of YM5 and YM6: on which channel, what, and the timer's rate
            var fx = new int[3];
            var rate = new double[3];
            var drum = new[] { -1, -1, -1 };
            if (ym.Version >= 5)
            {
                Effect(r[1] >> 4, r[6] >> 5, r[14], ym.Version == 5 ? 0 : -1);
                Effect(r[3] >> 4, r[8] >> 5, r[15], ym.Version == 5 ? 1 : -1);
                void Effect(int code, int tp, int tc, int kind)
                {
                    var channel = (code & 3) - 1;
                    if (channel < 0 || tp == 0 || tc == 0) return;
                    var type = kind >= 0 ? kind : code >> 2 & 3;
                    rate[channel] = MfpClock / PreDivide[tp & 7] / tc;
                    switch (type)
                    {
                        case 0:                                     // SID voice
                        case 2: fx[channel] = Ym2149.FxSid; break;  // (a sine SID: the same)
                        case 1:                                     // a digidrum: its number in the channel's volume
                            drum[channel] = r[8 + channel] & 31;
                            if (drum[channel] < ym.Drums.Count) fx[channel] = Ym2149.FxDrum;
                            break;
                        case 3: fx[channel] = Ym2149.FxSync; break; // sync buzzer
                    }
                }
            }

            // The registers: the effects' bits taken out of 1, 3, 6 and 8–10 (a digidrum's number is not a volume)
            for (var reg = 0; reg < 13; reg++)
            {
                var value = (uint)r[reg];
                if (ym.Version >= 5)
                    value = reg switch
                    {
                        1 or 3 or 5 => value & 15,
                        6 => value & 31,
                        8 or 9 or 10 => fx[reg - 8] == Ym2149.FxDrum ? 0 : value & 31,
                        _ => value,
                    };
                Set((uint)reg * 4, value);
            }
            if (r[13] != 0xFF) Set(13 * 4, (uint)(r[13] & 15), always: true);   // written: the envelope starts again

            for (var c = 0; c < 3; c++)
            {
                var at = Ym2149.FxReg + (uint)c * 0x10;
                if (fx[c] != Ym2149.FxNone) Set(at + Ym2149.FxRate, Fixed(rate[c]));
                if (fx[c] == Ym2149.FxDrum)
                {
                    // a digidrum: from its start (each frame it is there, as ST-Sound)
                    var d = drum[c];
                    writes.Add(new(YmVoice, at + Ym2149.FxAddr, 0, d));
                    Set(at + Ym2149.FxLength, (uint)ym.Drums[d].Length);
                    Set(at, Ym2149.FxDrum, always: true);
                }
                else if (fx[c] != Ym2149.FxNone || written.GetValueOrDefault(at) != Ym2149.FxDrum)
                    Set(at, (uint)fx[c]);                           // (a digidrum plays on to its end, as ST-Sound's)
            }
            stream.Frames.Add(writes);
        }
        return stream;
    }
}
