using System.Globalization;
using System.Security.Cryptography;
using Nova68.Core;

namespace Nova68.Music;

/// <summary>
/// A SID song on Nova 68's voices, frame by frame, as a register stream: its own player run on a 6502
/// (<see cref="SidPlayer"/>), and the SID's three voices each on one of Nova's, which were made after
/// them: the same four waves and their combinations, ring modulation and sync from the voice before,
/// the ADSR envelope with the SID's own times (its gate a key on and off), the filter on the voices
/// routed to it. Nova's sound, not the SID's: as PlaySID did on the Amiga.
/// </summary>
public static class SidStream
{
    private const double Gain = 30;
    /// <summary>The SID's attack, and decay and release, for each of their 16 settings, in ms.</summary>
    private static readonly double[] AttackMs = [2, 8, 16, 24, 38, 56, 68, 80, 100, 250, 500, 800, 1000, 3000, 5000, 8000];
    private static readonly double[] DecayMs = [6, 24, 48, 72, 114, 168, 204, 240, 300, 750, 1500, 2400, 3000, 9000, 15000, 24000];
    private static readonly double[] Pan = [-20, 0, 20];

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
        var stream = new RegisterStream { Title = title, Voices = 3, Rate = player.Rate, LoopFrame = 0 };
        var frames = (int)Math.Ceiling(Math.Clamp(seconds, 1, MostSeconds) * player.Rate);
        var written = new Dictionary<(int, uint), uint>();
        var gate = new bool[3];

        var lost = 0;
        for (var f = 0; f < frames; f++)
        {
            // a player that does not return, frame after frame, needs more of a C64 than there is: the song ends
            lost = player.PlayFrame() ? 0 : lost + 1;
            if (lost > 50) break;
            var s = player.Sid;
            var writes = new List<RegisterStream.Write>();
            void Set(int voice, uint reg, uint value)
            {
                if (written.TryGetValue((voice, reg), out var old) && old == value) return;
                written[(voice, reg)] = value;
                writes.Add(new(voice, reg, value));
            }
            if (f == 0)
                for (var v = 0; v < 3; v++)
                    for (var reg = Audio.VPitch; reg <= Audio.VLfo2Delay + 8; reg += 4)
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
                                _ => 0,
                            });

            var master = (s[0x18] & 15) / 15.0;
            var mode = s[0x18] >> 4 & 7;
            var voice3Off = (s[0x18] & 0x80) != 0;
            var routed = s[0x17] & 7;
            var cutoff = 30 + ((s[0x16] << 3) | (s[0x15] & 7)) * 5.8;
            var resonance = (s[0x17] >> 4) / 15.0 * 70;
            var filterMode = (mode & 1) != 0 ? 1u : (mode & 2) != 0 ? 3u : (mode & 4) != 0 ? 2u : 0u;   // low, band, high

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
                var filtered = (routed >> v & 1) != 0;
                var heard = waves != 0 && freq != 0 && !test
                    && !(waves == 4 && (pw == 0 || pw >= 4095))    // a pulse always high or low: no sound
                    && !(v == 2 && voice3Off && !filtered)
                    && !(filtered && filterMode == 0);             // routed to the filter, with no mode: silent

                Set(v, Audio.VWave, (uint)wave);
                Set(v, Audio.VPitch, Fixed(Semitones(freq * player.Clock / 16777216.0)));
                Set(v, Audio.VPulseWidth, Fixed(Math.Clamp(pw / 40.96, 1, 99)));
                Set(v, Audio.VVolume, Fixed(heard ? master * Gain : 0));
                Set(v, Audio.VAttack, Fixed(AttackMs[s[b + 5] >> 4]));
                Set(v, Audio.VDecay, Fixed(DecayMs[s[b + 5] & 15]));
                Set(v, Audio.VSustain, Fixed((s[b + 6] >> 4) / 15.0 * 100));
                Set(v, Audio.VRelease, Fixed(DecayMs[s[b + 6] & 15]));
                // ring modulation (on the triangle) and sync, both from the voice before: 1 from 3, 2 from 1, 3 from 2
                var before = (uint)((v + 2) % 3 + 1);
                var ring = (control & 4) != 0 && (waves & 1) != 0 ? before : 0;
                var sync = (control & 2) != 0 ? before : 0;
                Set(v, Audio.VModSource, ring | sync << 8);
                Set(v, Audio.VFilter, filtered ? filterMode : 0);
                if (filtered)
                {
                    Set(v, Audio.VCutoff, Fixed(cutoff));
                    Set(v, Audio.VResonance, Fixed(resonance));
                }
                // the gate: set (from clear, also again in this frame) is a key on; cleared, a key off
                var now = (control & 1) != 0;
                var on = player.GateSet[v] || now && !gate[v];
                if (on)
                {
                    writes.Add(new(v, Audio.VCmd, 1));
                    if (!now) writes.Add(new(v, Audio.VCmd, 2));
                }
                else if (gate[v] && !now) writes.Add(new(v, Audio.VCmd, 2));
                gate[v] = now;
            }
            stream.Frames.Add(writes);
        }
        return stream;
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
