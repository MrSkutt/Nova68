using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Nova68.Music;

/// <summary>
/// A song from the tracker in AMOS Like Basic (.amostrk, JSON). The fields and rules are
/// the same as in TrackerSong in AMOS Like Basic, so that a song is read the same way.
/// </summary>
public sealed class TrackerSong
{
    public const int MaxChannels = 32;
    public const int MaxRows = 256;

    public string Title { get; set; } = "";
    public int Speed { get; set; } = 6;
    public int Tempo { get; set; } = 125;
    public int Channels { get; set; } = 4;
    public List<TrackerInstrument> Instruments { get; set; } = [];
    public List<int> Order { get; set; } = [0];
    public List<TrackerCell[,]> Patterns { get; set; } = [];
    public List<int[]?> ChannelOrder { get; set; } = [];
    public bool IsYm { get; set; }

    public bool HasChannelOrder => ChannelOrder.Any(c => c != null && c.Any(p => p >= 0));

    /// <summary>The pattern a channel plays at a position in the order list.</summary>
    public int PatternAt(int position, int channel)
    {
        if (position < 0 || position >= Order.Count) return 0;
        if (position < ChannelOrder.Count && ChannelOrder[position] is { } own && channel < own.Length
            && own[channel] >= 0 && own[channel] < Patterns.Count)
            return own[channel];
        return Order[position];
    }

    /// <summary>What a position in the order list plays, each channel from its own pattern, as one pattern.</summary>
    public TrackerCell[,] Composed(int position)
    {
        var main = Patterns[Math.Clamp(Order[Math.Clamp(position, 0, Order.Count - 1)], 0, Patterns.Count - 1)];
        var rows = main.GetLength(0);
        var result = new TrackerCell[rows, MaxChannels];
        for (var c = 0; c < MaxChannels; c++)
        {
            var from = Patterns[PatternAt(position, c)];
            for (var r = 0; r < rows; r++)
                result[r, c] = r < from.GetLength(0) ? from[r, c] : TrackerCell.Empty;
        }
        return result;
    }

    // ── The file ─────────────────────────────────────────────────────

    private sealed class SongFile
    {
        public int Version { get; set; } = 1;
        public string? Title { get; set; }
        public int Speed { get; set; } = 6;
        public int Tempo { get; set; } = 125;
        public int Channels { get; set; } = 4;
        public List<TrackerInstrument>? Instruments { get; set; }
        public List<int>? Order { get; set; }
        public List<int[]?>? ChannelOrder { get; set; }
        public JsonElement? Ym { get; set; }
        public List<List<string>?>? Patterns { get; set; }
    }

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
        PropertyNameCaseInsensitive = true,
    };

    public static TrackerSong Load(string path) => FromJson(File.ReadAllText(path));

    public static TrackerSong FromJson(string json)
    {
        SongFile? file;
        try { file = JsonSerializer.Deserialize<SongFile>(json, JsonOptions); }
        catch (JsonException e) { throw new FormatException($"The song file is not valid JSON: {e.Message}"); }
        if (file == null) throw new FormatException("The song file is empty");
        if (file.Version > 1) throw new FormatException($"The song file is version {file.Version}, and only version 1 can be read");

        var song = new TrackerSong
        {
            Title = file.Title ?? "",
            Speed = Math.Clamp(file.Speed, 1, 31),
            Tempo = Math.Clamp(file.Tempo, 32, 255),
            Channels = Math.Clamp(file.Channels, 3, MaxChannels),
            Instruments = file.Instruments ?? [],
            Order = file.Order ?? [],
            IsYm = file.Ym is { ValueKind: not JsonValueKind.Null },
        };
        var patterns = file.Patterns ?? [];
        for (var p = 0; p < patterns.Count; p++)
        {
            var rows = patterns[p] ?? [];
            if (rows.Count > MaxRows)
                throw new FormatException($"Pattern {p} has {rows.Count} rows, and at most {MaxRows} are allowed");
            var pattern = new TrackerCell[Math.Max(1, rows.Count), MaxChannels];
            for (var r = 0; r < pattern.GetLength(0); r++)
            {
                var parts = r < rows.Count ? (rows[r] ?? "").Split('|') : [];
                for (var c = 0; c < MaxChannels; c++)
                {
                    try { pattern[r, c] = c < parts.Length ? TrackerCell.Parse(parts[c]) : TrackerCell.Empty; }
                    catch (FormatException e) { throw new FormatException($"Pattern {p}, row {r}, channel {c + 1}: {e.Message}"); }
                }
            }
            song.Patterns.Add(pattern);
        }
        if (song.Patterns.Count == 0) song.Patterns.Add(EmptyPattern(64));
        if (song.Order.Count == 0) song.Order.Add(0);
        foreach (var o in song.Order)
            if (o < 0 || o >= song.Patterns.Count)
                throw new FormatException($"The order list points to pattern {o}, which does not exist");
        song.ChannelOrder = file.ChannelOrder ?? [];
        foreach (var own in song.ChannelOrder)
            if (own != null && own.Any(p => p >= song.Patterns.Count))
                throw new FormatException("A channel's order points to a pattern that does not exist");
        return song;
    }

    /// <summary>A pattern of <paramref name="rows"/> rows, every cell empty.</summary>
    public static TrackerCell[,] NewPattern(int rows) => EmptyPattern(rows);

    private static TrackerCell[,] EmptyPattern(int rows)
    {
        var p = new TrackerCell[rows, MaxChannels];
        for (var r = 0; r < rows; r++)
        for (var c = 0; c < MaxChannels; c++)
            p[r, c] = TrackerCell.Empty;
        return p;
    }
}

/// <summary>A cell in a pattern: note, instrument, volume and up to two effects.</summary>
public readonly record struct TrackerCell(int Note, int Instrument, char Effect, int Param, int Volume, char Effect2, int Param2)
{
    public const int NoNote = -1;
    public const int NoteOff = -2;
    public const int NoVolume = -1;

    public static readonly TrackerCell Empty = new(NoNote, 0, '\0', 0, NoVolume, '\0', 0);

    private static readonly string[] NoteNames = ["C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-"];

    /// <summary>"C-4", "C#4", "---" (none), "===" or "OFF" (release the note).</summary>
    public static int ParseNote(string text)
    {
        text = text.Trim().ToUpperInvariant();
        if (text is "---" or "..." or "") return NoNote;
        if (text is "===" or "OFF" or "^^^") return NoteOff;
        if (text.Length != 3 || !char.IsDigit(text[2]))
            throw new FormatException($"'{text}' is not a note");
        var semi = Array.IndexOf(NoteNames, text[..2]);
        if (semi < 0) throw new FormatException($"'{text}' is not a note");
        return (text[2] - '0' + 1) * 12 + semi;
    }

    /// <summary>"C-4 01 40 A04": note, instrument, volume and effect. Older songs have "C-4 01 A04".</summary>
    public static TrackerCell Parse(string text)
    {
        var parts = text.Split([' ', '\t'], StringSplitOptions.RemoveEmptyEntries);
        var note = parts.Length > 0 ? ParseNote(parts[0]) : NoNote;
        var (effect2, param2) = parts.Length > 4 ? ParseEffect(parts[4]) : ('\0', 0);

        var volume = NoVolume;
        if (parts.Length > 3)
        {
            if (parts[2].Trim('.', '-').Length > 0
                && (parts[2].Length != 2 || !int.TryParse(parts[2], NumberStyles.HexNumber, CultureInfo.InvariantCulture, out volume) || volume > 64))
                throw new FormatException($"'{parts[2]}' is not a volume (two hex digits, 00–40)");
            parts = [parts[0], parts[1], parts[3]];
        }

        var inst = 0;
        if (parts.Length > 1 && parts[1].Trim('.', '-').Length > 0 &&
            !int.TryParse(parts[1], NumberStyles.HexNumber, CultureInfo.InvariantCulture, out inst))
            throw new FormatException($"'{parts[1]}' is not an instrument number");

        var (effect, param) = parts.Length > 2 ? ParseEffect(parts[2]) : ('\0', 0);
        if (effect == '0' && param == 0) effect = '\0';
        return new TrackerCell(note, Math.Clamp(inst, 0, 255), effect, param,
            volume < 0 ? NoVolume : Math.Min(volume, 64), effect2, effect2 == '\0' ? 0 : param2);
    }

    private static (char, int) ParseEffect(string text)
    {
        if (text.Trim('.', '-').Length == 0) return ('\0', 0);
        var e = text.ToUpperInvariant();
        if (e.Length != 3 || !char.IsLetterOrDigit(e[0]) ||
            !int.TryParse(e[1..], NumberStyles.HexNumber, CultureInfo.InvariantCulture, out var param))
            throw new FormatException($"'{text}' is not an effect");
        return (e[0], param);
    }
}

/// <summary>An instrument in the tracker, with the same fields and units as in AMOS Like Basic.</summary>
public sealed class TrackerInstrument
{
    public string Name { get; set; } = "";
    public string Wave { get; set; } = "Pulse";
    public double Volume { get; set; } = 0.3;
    public double PulseWidth { get; set; } = 50;
    public double PwmDepth { get; set; }
    public double PwmRate { get; set; }
    public double Attack { get; set; } = 2;
    public double Decay { get; set; } = 100;
    public double Sustain { get; set; } = 70;
    public double Release { get; set; } = 100;
    public string Filter { get; set; } = "Off";
    public double Cutoff { get; set; } = 2000;
    public double Resonance { get; set; }
    public double FilterEnvDepth { get; set; }
    public double FilterEnvAttack { get; set; } = 5;
    public double FilterEnvDecay { get; set; } = 200;
    public double Vibrato { get; set; }
    public double VibratoRate { get; set; } = 6;
    public int Ring { get; set; }
    public int Sync { get; set; }
    public string Osc2Wave { get; set; } = "Off";
    public double Osc2Semitones { get; set; }
    public double Osc2Detune { get; set; }
    public double Osc2Mix { get; set; } = 50;
    public string Osc2Mode { get; set; } = "Mix";
    public string Sample { get; set; } = "";
    public int DefaultVolume { get; set; } = 64;
    public int SampleNote { get; set; } = 60;
    public int LoopStart { get; set; }
    public int LoopEnd { get; set; }
    public double Pan { get; set; }
    public List<TrackerEnvelopePoint>? Envelope { get; set; } = [];
    public int EnvelopeSustain { get; set; } = -1;
    public int EnvelopeLoopStart { get; set; } = -1;
    public int EnvelopeLoopEnd { get; set; } = -1;
    public double FadeOut { get; set; }
    public List<TrackerEnvelopePoint>? PanEnvelope { get; set; } = [];
    public int PanEnvelopeSustain { get; set; } = -1;
    public int PanEnvelopeLoopStart { get; set; } = -1;
    public int PanEnvelopeLoopEnd { get; set; } = -1;
    public double EchoTime { get; set; } = 300;
    public int EchoSyncRows { get; set; }
    public double EchoFeedback { get; set; } = 40;
    public double EchoMix { get; set; }
    public TrackerLfo? Lfo1 { get; set; } = new();
    public TrackerLfo? Lfo2 { get; set; } = new();
    public List<string>? Table { get; set; } = [];
    public int TableLoop { get; set; } = -1;

    /// <summary>A choke group, 1 – <see cref="Kits.ChokeGroups"/> (0: none): a note of it cuts the notes of the
    /// group's instruments sounding in other channels, as a closed hi-hat cuts an open one.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingDefault)]
    public int Choke { get; set; }

    /// <summary>The filter a TB-303's (a ladder of four poles) instead of the voice's own low-pass, with
    /// <see cref="Filter"/> "Low": so a program that does not know of it, as AMOS Like Basic, plays its low-pass.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingDefault)]
    public bool Ladder { get; set; }

    /// <summary>How much of its row a note is held before it is let go by itself, in percent (0: until it is let go).</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingDefault)]
    public double Gate { get; set; }

    /// <summary>How much the effect X00 accents a note, in percent (null: <see cref="DefaultAccent"/>).</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public double? Accent { get; set; }

    /// <summary>How long the effect Z00 takes to slide to the next note, in ms (null: <see cref="DefaultGlide"/>).</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public double? Glide { get; set; }

    public const double DefaultAccent = 50, DefaultGlide = 60;

    /// <summary>A drum kit's sounds (null: an instrument of its own, as AMOS Like Basic's are): a note of the song
    /// chooses one (<see cref="Kits"/>).</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<TrackerKitSound>? Kit { get; set; }
}

/// <summary>A sound of a drum kit: its name, a short one for the pattern (BD, SD …), the note it sounds at and the
/// instrument that makes it (synthesized, or a sample).</summary>
public sealed class TrackerKitSound
{
    public string Name { get; set; } = "";
    public string Short { get; set; } = "";
    public int Note { get; set; } = 60;
    public TrackerInstrument Sound { get; set; } = new();
}

public sealed class TrackerEnvelopePoint
{
    public int Tick { get; set; }
    public int Level { get; set; }
}

public sealed class TrackerLfo
{
    public string Shape { get; set; } = "Sine";
    public string Target { get; set; } = "Off";
    public double Rate { get; set; } = 4;
    public int SyncRows { get; set; }
    public double Depth { get; set; }
    public double Delay { get; set; }
    public bool Retrigger { get; set; } = true;
}
