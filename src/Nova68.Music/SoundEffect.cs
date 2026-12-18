using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;

namespace Nova68.Music;

/// <summary>
/// A sound effect as the sound effect workshop makes it: a few numbers (the wave, where the pitch starts and how it
/// slides or jumps, how long it rings, a filter that sweeps, an echo), from which an instrument of the synth is made
/// (<see cref="ToInstrument"/>): its envelope, filter and echo the synth's own, its pitch a table of a step a tick
/// (50 a second), as long as the sound. The instrument keeps the numbers (its <c>Effect</c>), so that the workshop
/// shows them again. Played at C-4 (60): <c>TRACK SFX "Coin", "C-4"</c> in Basic. The editor's workshop and NovaOS's
/// (through the host's sound banks, <see cref="SoundBanks"/>) make the same instruments of them.
/// </summary>
public sealed class SoundEffect
{
    public const int Note = 60;                     // C-4, the note it is made for
    private const double TickMs = 20;               // the ROM's player: 50 ticks a second (tempo 125)
    private const int MostSteps = 250;              // a table of 5 seconds at most

    public static readonly string[] Waves = ["Square", "Pulse", "Triangle", "Sawtooth", "Sine", "Noise"];

    public string Wave { get; set; } = "Square";
    public double PulseWidth { get; set; } = 50;    // % (Pulse)
    public double Volume { get; set; } = 0.5;       // 0 – 1
    public double Pitch { get; set; }               // semitones from C-4 at its start
    public double Slide { get; set; }               // semitones a tick it slides (up +, down −)
    public double Curve { get; set; }               // what the slide changes by a tick: a curve
    public double Jump { get; set; }                // semitones it jumps …
    public double JumpAfter { get; set; } = 80;     // … after this many ms
    public double Repeat { get; set; }              // ms: the pitch's slide and jump again every so long (0: once)
    public double Vibrato { get; set; }             // cents
    public double VibratoRate { get; set; } = 8;    // Hz
    public double Attack { get; set; } = 1;         // ms
    public double Length { get; set; } = 250;       // ms: how long it rings after its attack, dying away
    public double Release { get; set; } = 40;       // ms, after it is let go
    public double Cutoff { get; set; } = 18000;     // Hz: a low-pass filter, 18000 = none
    public double Sweep { get; set; }               // Hz: the filter starts this much higher (− lower) and goes to the cutoff
    public double Resonance { get; set; }           // %
    public double Echo { get; set; }                // %: how loud the echo is, 0 = none
    public double EchoTime { get; set; } = 120;     // ms

    public SoundEffect Copy() => (SoundEffect)MemberwiseClone();

    /// <summary>What each number may be: its least, its most, its unit, and a word for it (the workshop's sliders).</summary>
    public static readonly (string Name, string Label, double Min, double Max, string Unit)[] Ranges =
    [
        (nameof(Volume), "Volume", 0, 1, ""),
        (nameof(PulseWidth), "Pulse width", 5, 95, "%"),
        (nameof(Pitch), "Pitch", -36, 36, "semitones"),
        (nameof(Slide), "Slide", -3, 3, "semitones a tick"),
        (nameof(Curve), "Curve", -0.2, 0.2, ""),
        (nameof(Jump), "Jump", -24, 24, "semitones"),
        (nameof(JumpAfter), "Jump after", 0, 500, "ms"),
        (nameof(Repeat), "Repeat every", 0, 500, "ms"),
        (nameof(Vibrato), "Vibrato", 0, 200, "cents"),
        (nameof(VibratoRate), "Vibrato speed", 1, 30, "Hz"),
        (nameof(Attack), "Attack", 0, 500, "ms"),
        (nameof(Length), "Length", 20, 2000, "ms"),
        (nameof(Release), "Release", 0, 1000, "ms"),
        (nameof(Cutoff), "Filter", 100, 18000, "Hz"),
        (nameof(Sweep), "Filter sweep", -8000, 8000, "Hz"),
        (nameof(Resonance), "Resonance", 0, 90, "%"),
        (nameof(Echo), "Echo", 0, 100, "%"),
        (nameof(EchoTime), "Echo time", 20, 1000, "ms"),
    ];

    public double Get(string name) => name switch
    {
        nameof(Volume) => Volume, nameof(PulseWidth) => PulseWidth, nameof(Pitch) => Pitch, nameof(Slide) => Slide,
        nameof(Curve) => Curve, nameof(Jump) => Jump, nameof(JumpAfter) => JumpAfter, nameof(Repeat) => Repeat,
        nameof(Vibrato) => Vibrato, nameof(VibratoRate) => VibratoRate, nameof(Attack) => Attack, nameof(Length) => Length,
        nameof(Release) => Release, nameof(Cutoff) => Cutoff, nameof(Sweep) => Sweep, nameof(Resonance) => Resonance,
        nameof(Echo) => Echo, nameof(EchoTime) => EchoTime,
        _ => throw new ArgumentException(name),
    };

    public void Set(string name, double v)
    {
        switch (name)
        {
            case nameof(Volume): Volume = v; break;
            case nameof(PulseWidth): PulseWidth = v; break;
            case nameof(Pitch): Pitch = v; break;
            case nameof(Slide): Slide = v; break;
            case nameof(Curve): Curve = v; break;
            case nameof(Jump): Jump = v; break;
            case nameof(JumpAfter): JumpAfter = v; break;
            case nameof(Repeat): Repeat = v; break;
            case nameof(Vibrato): Vibrato = v; break;
            case nameof(VibratoRate): VibratoRate = v; break;
            case nameof(Attack): Attack = v; break;
            case nameof(Length): Length = v; break;
            case nameof(Release): Release = v; break;
            case nameof(Cutoff): Cutoff = v; break;
            case nameof(Sweep): Sweep = v; break;
            case nameof(Resonance): Resonance = v; break;
            case nameof(Echo): Echo = v; break;
            case nameof(EchoTime): EchoTime = v; break;
            default: throw new ArgumentException(name);
        }
    }

    // ── Making them ──────────────────────────────────────────────────

    /// <summary>The kinds the workshop makes, each a button: a new one of that kind each time it is pressed.</summary>
    public static readonly string[] Kinds = ["Coin", "Laser", "Explosion", "Power-up", "Hit", "Jump", "Blip", "Random"];

    /// <summary>A new effect of the kind (one of <see cref="Kinds"/>), its numbers chosen by <paramref name="r"/>.</summary>
    public static SoundEffect Make(string kind, Random r)
    {
        double Between(double a, double b) => a + r.NextDouble() * (b - a);
        T Pick<T>(params T[] of) => of[r.Next(of.Length)];
        var e = new SoundEffect();
        switch (kind)
        {
            case "Coin":                            // a bright note, and a higher one after it
                e.Wave = Pick("Square", "Pulse");
                e.PulseWidth = Between(20, 50);
                e.Pitch = Math.Round(Between(10, 24));
                e.Jump = Pick(5, 7, 12);
                e.JumpAfter = Between(40, 100);
                e.Length = Between(150, 380);
                e.Release = Between(20, 80);
                e.Volume = 0.45;
                break;
            case "Laser":                           // a fast slide down
                e.Wave = Pick("Sawtooth", "Square", "Pulse");
                e.PulseWidth = Between(10, 50);
                e.Pitch = Between(12, 30);
                e.Slide = -Between(0.5, 1.8);
                e.Curve = Between(0, 0.04);
                e.Length = Between(120, 320);
                if (r.Next(3) == 0) { e.Vibrato = Between(20, 80); e.VibratoRate = Between(15, 30); }
                if (r.Next(2) == 0) e.Cutoff = Between(3000, 12000);
                e.Volume = 0.4;
                break;
            case "Explosion":                       // noise falling, its filter closing
                e.Wave = "Noise";
                e.Pitch = Between(-12, 6);
                e.Slide = -Between(0.05, 0.4);
                e.Length = Between(400, 1200);
                e.Release = Between(100, 300);
                e.Cutoff = Between(800, 4000);
                e.Sweep = Between(2000, 7000);
                e.Resonance = Between(0, 30);
                if (r.Next(3) == 0) { e.Echo = Between(20, 40); e.EchoTime = Between(60, 160); }
                if (r.Next(4) == 0) e.Repeat = Between(80, 200);
                e.Volume = 0.6;
                break;
            case "Power-up":                        // rising, again and again, or a slow climb
                e.Wave = Pick("Square", "Pulse", "Triangle");
                e.PulseWidth = Between(20, 50);
                e.Pitch = Math.Round(Between(-5, 7));
                if (r.Next(2) == 0) { e.Slide = Between(0.3, 0.9); e.Repeat = Between(80, 160); }
                else { e.Slide = Between(0.1, 0.35); e.Jump = Pick(7, 12); e.JumpAfter = Between(150, 300); }
                e.Length = Between(400, 800);
                if (r.Next(2) == 0) { e.Vibrato = Between(10, 40); e.VibratoRate = Between(6, 12); }
                e.Volume = 0.4;
                break;
            case "Hit":                             // a short knock falling
                e.Wave = Pick("Noise", "Sawtooth", "Square");
                e.Pitch = Between(-6, 8);
                e.Slide = -Between(0.4, 1.5);
                e.Length = Between(70, 220);
                e.Release = Between(10, 60);
                if (r.Next(2) == 0) e.Cutoff = Between(2000, 8000);
                e.Volume = 0.55;
                break;
            case "Jump":                            // a quick slide up
                e.Wave = Pick("Square", "Pulse", "Triangle");
                e.PulseWidth = Between(15, 50);
                e.Pitch = Between(-8, 6);
                e.Slide = Between(0.25, 0.8);
                e.Curve = -Between(0, 0.02);
                e.Length = Between(150, 320);
                e.Volume = 0.45;
                break;
            case "Blip":                            // a short beep
                e.Wave = Pick("Square", "Pulse", "Triangle", "Sine");
                e.PulseWidth = Between(10, 50);
                e.Pitch = Math.Round(Between(6, 28));
                e.Length = Between(40, 130);
                e.Release = Between(10, 40);
                e.Volume = 0.4;
                break;
            default:                                // anything at all
                e.Wave = Pick(Waves);
                foreach (var (name, _, min, max, _) in Ranges) e.Set(name, Between(min, max));
                e.Slide = Between(-1, 1);
                e.Curve = Between(-0.03, 0.03);
                e.Length = Between(80, 900);
                e.Attack = r.Next(3) == 0 ? Between(5, 120) : 1;
                e.Release = Between(20, 300);
                if (r.Next(2) == 0) { e.Cutoff = 18000; e.Sweep = 0; e.Resonance = 0; }
                if (r.Next(2) == 0) e.Jump = 0;
                if (r.Next(3) != 0) e.Repeat = 0;
                if (r.Next(3) != 0) e.Vibrato = 0;
                if (r.Next(3) != 0) e.Echo = 0;
                e.Volume = Between(0.35, 0.55);
                break;
        }
        e.Clamp();
        return e;
    }

    /// <summary>The effect a little changed: its pitch, its length and about half of what else it has (not the
    /// volume) moved a little, by chance; what it has not (no slide, no filter) stays so.</summary>
    public SoundEffect Mutated(Random r)
    {
        var e = Copy();
        foreach (var (name, _, min, max, _) in Ranges)
        {
            var v = Get(name);
            if (name == nameof(Volume) || v == 0 || (name == nameof(Cutoff) && v >= 17999)) continue;
            if (name is not (nameof(Pitch) or nameof(Length)) && r.Next(2) == 0) continue;
            e.Set(name, v + (r.NextDouble() * 2 - 1) * (max - min) * 0.05);
        }
        e.Clamp();
        return e;
    }

    /// <summary>Each number in its range.</summary>
    public void Clamp()
    {
        foreach (var (name, _, min, max, _) in Ranges) Set(name, Math.Clamp(Get(name), min, max));
        if (!Waves.Contains(Wave)) Wave = "Square";
    }

    // ── As an instrument ─────────────────────────────────────────────

    /// <summary>The pitch a tick from its start: semitones from the note, as the table has them.</summary>
    public double PitchAt(int tick)
    {
        var t = tick;
        if (Repeat > 0)
        {
            var every = Math.Max(1, (int)Math.Round(Repeat / TickMs));
            t = tick % every;
        }
        var p = Pitch + Slide * t + Curve * t * (t - 1) / 2;
        if (Jump != 0 && t * TickMs >= JumpAfter) p += Jump;
        return Math.Clamp(p, -96, 96);
    }

    /// <summary>How many ticks it sounds: its attack, its length and its release.</summary>
    [JsonIgnore]
    public int Ticks => Math.Clamp((int)Math.Ceiling((Attack + Length + Release) / TickMs), 1, MostSteps);

    /// <summary>The instrument the synth plays it with, named <paramref name="name"/>, keeping these numbers (its
    /// <c>Effect</c>), as a tracker song's JSON has it; what it does not say is as an instrument has it at first.</summary>
    public JsonObject ToInstrumentJson(string name)
    {
        var filtered = Cutoff < 17999 || Sweep != 0;
        var table = new List<string>();
        for (var t = 0; t < Ticks; t++) table.Add(Step(PitchAt(t)));
        // A table that does not move is one step (the sound still as long: its envelope fades it)
        if (table.Distinct().Count() == 1) table.RemoveRange(1, table.Count - 1);
        return new JsonObject
        {
            ["Name"] = name,
            ["Wave"] = Wave,
            ["PulseWidth"] = Math.Round(PulseWidth, 1),
            ["Volume"] = Math.Round(Volume, 3),
            ["Attack"] = Math.Round(Attack, 1),
            ["Decay"] = Math.Round(Length, 1),
            ["Sustain"] = 0.0,
            ["Release"] = Math.Round(Release, 1),
            ["Filter"] = filtered ? "Low" : "Off",
            ["Cutoff"] = Math.Round(Cutoff),
            ["Resonance"] = Math.Round(Resonance, 1),
            ["FilterEnvDepth"] = filtered ? Math.Round(Sweep) : 0.0,
            ["FilterEnvAttack"] = 1.0,
            ["FilterEnvDecay"] = Math.Round(Math.Max(20, Length), 1),
            ["Vibrato"] = Math.Round(Vibrato, 1),
            ["VibratoRate"] = Math.Round(VibratoRate, 1),
            ["EchoMix"] = Math.Round(Echo, 1),
            ["EchoTime"] = Math.Round(EchoTime),
            ["EchoFeedback"] = 30.0,
            ["Effect"] = JsonSerializer.SerializeToNode(Copy()),
            ["Table"] = new JsonArray([.. table.Select(t => (JsonNode)t)]),
            ["TableLoop"] = -1,
        };
    }

    private static string Step(double semitones) =>
        (semitones >= 0 ? "+" : "") + Math.Round(semitones, 2).ToString("0.##", CultureInfo.InvariantCulture);

    private static readonly JsonSerializerOptions ReadOptions = new() { PropertyNameCaseInsensitive = true, NumberHandling = JsonNumberHandling.AllowReadingFromString };

    /// <summary>
    /// The effect an instrument (a tracker song's JSON of one) is: its numbers if the workshop made it, else as near as
    /// its envelope, filter, echo and table come (made in the tracker, say: what the workshop cannot show is lost when it
    /// is changed there).
    /// </summary>
    public static SoundEffect Of(JsonNode? instrument)
    {
        if (instrument is JsonObject o && o.FirstOrDefault(p => p.Key.Equals("Effect", StringComparison.OrdinalIgnoreCase)).Value is JsonObject kept
            && kept.Deserialize<SoundEffect>(ReadOptions) is { } made)
        {
            made.Clamp();
            return made;
        }
        var inst = instrument?.Deserialize<TrackerInstrument>(ReadOptions) ?? new TrackerInstrument();
        inst.Table ??= [];
        double At(int i) => inst.Table.Count > i
            ? InstrumentCompiler.ParseTableStep(inst.Table[i], 1).Offset : 0;
        var e = new SoundEffect
        {
            Wave = Waves.FirstOrDefault(w => w.Equals(inst.Wave, StringComparison.OrdinalIgnoreCase)) ?? "Square",
            PulseWidth = inst.PulseWidth,
            Volume = inst.Volume,
            Attack = inst.Attack,
            Length = inst.Sustain > 0 ? Math.Max(inst.Decay, 250) : inst.Decay,
            Release = inst.Release,
            Cutoff = inst.Filter == "Low" ? inst.Cutoff : 18000,
            Sweep = inst.Filter == "Low" ? inst.FilterEnvDepth : 0,
            Resonance = inst.Resonance,
            Vibrato = inst.Vibrato,
            VibratoRate = inst.VibratoRate,
            Echo = inst.EchoMix,
            EchoTime = inst.EchoTime,
        };
        try
        {
            e.Pitch = At(0);
            e.Slide = inst.Table.Count > 1 ? At(1) - At(0) : 0;
        }
        catch (FormatException) { }
        e.Clamp();
        return e;
    }
}
