using System.Buffers.Binary;
using System.Globalization;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using Nova68.Core;

namespace Nova68.Music;

/// <summary>
/// NovaOS's tracker's songs: an .amostrk as the image ("N68T") the tracker edits in the machine's
/// memory, back to an .amostrk, and what the tracker asks to hear, as an .n68s. The image has every
/// pattern at a place of its own (256 rows of 32 cells), so that the 68k code never moves memory;
/// what the tracker does not edit (the instruments, a channel's own order …) rides along as JSON
/// ("the rest") and goes back into the file as it was. See docs/manual/35-songs.md.
/// </summary>
public sealed class TrackFiles : ITrackFiles
{
    public const uint Magic = 0x4E36_3854;  // "N68T"
    public const int Version = 1;

    public const int MaxPositions = 256, MaxPatterns = 256, MaxRows = 256, Channels = 32, CellSize = 8;
    public const int MaxInstruments = 255, NameSize = 32, TitleSize = 64, PathSize = 256;
    public const int RowSize = Channels * CellSize;
    public const int PatternSize = MaxRows * RowSize;

    // The header's fields
    public const int HVersion = 4, HChannels = 6, HSpeed = 8, HTempo = 10, HPositions = 12, HPatterns = 14,
        HInstruments = 16, HFlags = 18, HRestLength = 20, HPlay = 24, HPlayA = 26, HPlayB = 28;
    // Where the parts are
    public const int TitleAt = 0x20, PathAt = 0x100, OrderAt = 0x200, RowsAt = 0x400, NamesAt = 0x600,
        PatternsAt = 0x2800, RestAt = PatternsAt + MaxPatterns * PatternSize;
    public const int RestMax = 1024 * 1024;

    public const int FlagChannelOrder = 1, FlagYm = 2;
    public const int PlaySong = 0, PlayPattern = 1, PlayNote = 2;

    private static readonly JsonSerializerOptions WriteOptions = new()
    {
        WriteIndented = true,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    private static readonly JsonSerializerOptions ReadOptions = new()
    {
        PropertyNameCaseInsensitive = true,
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
    };

    private static readonly JsonDocumentOptions DocumentOptions = new()
    {
        CommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
    };

    // What the image holds itself; the rest of the file rides along
    private static readonly string[] Own = ["Title", "Speed", "Tempo", "Channels", "Order", "Patterns"];

    private readonly Dictionary<string, SampleFinder> _finders = new(StringComparer.Ordinal);

    // ── An .amostrk → the image ───────────────────────────────────────

    public byte[]? Read(string? fullPath, string drivePath)
    {
        JsonObject root;
        if (fullPath is null)
            root = NewSong();
        else
        {
            if (!fullPath.EndsWith(".amostrk", StringComparison.OrdinalIgnoreCase)) return null;
            root = JsonNode.Parse(File.ReadAllText(fullPath), documentOptions: DocumentOptions) as JsonObject
                   ?? throw new FormatException("The song file is not a JSON object");
        }
        var song = TrackerSong.FromJson(root.ToJsonString());      // (checked as the player reads it)
        if (song.Order.Count > MaxPositions || song.Patterns.Count > MaxPatterns)
            throw new FormatException("The song has more positions or patterns than the tracker holds");

        var rest = new JsonObject();
        foreach (var (key, value) in root)
            if (!Own.Contains(key, StringComparer.OrdinalIgnoreCase))
                rest[key] = value?.DeepClone();
        var restBytes = Encoding.UTF8.GetBytes(rest.ToJsonString());
        if (restBytes.Length + 1 > RestMax) throw new FormatException("The song's instruments take too much room");

        var image = new byte[RestAt + restBytes.Length + 1];
        var span = image.AsSpan();
        BinaryPrimitives.WriteUInt32BigEndian(span, Magic);
        W16(span, HVersion, Version);
        W16(span, HChannels, song.Channels);
        W16(span, HSpeed, song.Speed);
        W16(span, HTempo, song.Tempo);
        W16(span, HPositions, song.Order.Count);
        W16(span, HPatterns, song.Patterns.Count);
        W16(span, HInstruments, Math.Min(song.Instruments.Count, MaxInstruments));
        W16(span, HFlags, (song.HasChannelOrder ? FlagChannelOrder : 0) | (song.IsYm ? FlagYm : 0));
        BinaryPrimitives.WriteInt32BigEndian(span[HRestLength..], restBytes.Length + 1);
        Text(span.Slice(TitleAt, TitleSize), song.Title);
        Text(span.Slice(PathAt, PathSize), fullPath is null ? "" : drivePath);
        for (var p = 0; p < song.Order.Count; p++) W16(span, OrderAt + p * 2, song.Order[p]);
        for (var i = 0; i < Math.Min(song.Instruments.Count, MaxInstruments); i++)
            Text(span.Slice(NamesAt + i * NameSize, NameSize), song.Instruments[i].Name);
        for (var p = 0; p < song.Patterns.Count; p++)
        {
            var pattern = song.Patterns[p];
            var rows = pattern.GetLength(0);
            W16(span, RowsAt + p * 2, rows);
            for (var r = 0; r < rows; r++)
            for (var c = 0; c < Channels; c++)
                PutCell(span.Slice(PatternsAt + p * PatternSize + r * RowSize + c * CellSize, CellSize), pattern[r, c]);
        }
        restBytes.CopyTo(span[RestAt..]);
        return image;
    }

    public int Length(ReadOnlySpan<byte> header)
    {
        if (header.Length < 24 || BinaryPrimitives.ReadUInt32BigEndian(header) != Magic) return 0;
        var rest = BinaryPrimitives.ReadInt32BigEndian(header[HRestLength..]);
        return rest is > 0 and <= RestMax ? RestAt + rest : 0;
    }

    // ── The image → an .amostrk ───────────────────────────────────────

    public void Write(ReadOnlySpan<byte> image, string fullPath)
    {
        var (rest, title, speed, tempo, channels, order, patterns) = Parts(image);
        // In the order the tracker in the editor writes them
        var root = new JsonObject
        {
            ["Format"] = Take(rest, "Format") ?? "AmosTracker",
            ["Version"] = Take(rest, "Version") ?? 1,
            ["Title"] = title,
            ["Speed"] = speed,
            ["Tempo"] = tempo,
            ["Channels"] = channels,
        };
        if (Take(rest, "Mode") is { } mode) root["Mode"] = mode;
        root["Instruments"] = Take(rest, "Instruments") ?? new JsonArray();
        root["Order"] = new JsonArray([.. order.Select(o => (JsonNode)o)]);
        if (Take(rest, "ChannelOrder") is { } own) root["ChannelOrder"] = own;
        if (Take(rest, "Ym") is { } ym) root["Ym"] = ym;
        var all = new JsonArray();
        foreach (var rows in patterns)
            all.Add(new JsonArray([.. rows.Select(r => (JsonNode)r)]));
        root["Patterns"] = all;
        foreach (var (key, value) in rest.ToList())         // (what else the file had)
        {
            rest.Remove(key);
            root[key] = value;
        }
        File.WriteAllText(fullPath, root.ToJsonString(WriteOptions));
        // Beside it the song as programs play it, as the editor's tracker writes it (none for a YM song)
        try
        {
            if (SongFiles.ToN68s(fullPath) is { } n68s)
                File.WriteAllBytes(Path.ChangeExtension(fullPath, ".n68s"), n68s);
        }
        catch (Exception e) when (e is NotSupportedException or FormatException or InvalidOperationException or ArgumentException) { }
    }

    // The rest, the title, speed, tempo, channels, the order and each pattern's rows as text
    private static (JsonObject, string, int, int, int, List<int>, List<List<string>>) Parts(ReadOnlySpan<byte> image)
    {
        if (image.Length < RestAt || BinaryPrimitives.ReadUInt32BigEndian(image) != Magic)
            throw new FormatException("Not a tracker image");
        var rest = JsonNode.Parse(TextAt(image[RestAt..]), documentOptions: DocumentOptions) as JsonObject
                   ?? throw new FormatException("The image's rest is not a JSON object");
        var channels = Math.Clamp(R16(image, HChannels), 3, Channels);
        var positions = Math.Clamp(R16(image, HPositions), 1, MaxPositions);
        var count = Math.Clamp(R16(image, HPatterns), 1, MaxPatterns);
        var order = new List<int>();
        for (var p = 0; p < positions; p++) order.Add(Math.Min(R16(image, OrderAt + p * 2), count - 1));
        var patterns = new List<List<string>>();
        for (var p = 0; p < count; p++)
        {
            var rows = Math.Clamp(R16(image, RowsAt + p * 2), 1, MaxRows);
            var list = new List<string>(rows);
            for (var r = 0; r < rows; r++)
            {
                var parts = new string[channels];
                for (var c = 0; c < channels; c++)
                    parts[c] = CellText(image.Slice(PatternsAt + p * PatternSize + r * RowSize + c * CellSize, CellSize));
                list.Add(string.Join("|", parts));
            }
            patterns.Add(list);
        }
        return (rest, TextAt(image.Slice(TitleAt, TitleSize)), Math.Clamp(R16(image, HSpeed), 1, 31),
            Math.Clamp(R16(image, HTempo), 32, 255), channels, order, patterns);
    }

    // ── What the tracker asks to hear → an .n68s ─────────────────────────

    public byte[]? Compile(ReadOnlySpan<byte> image, string? songFolder)
    {
        if (image.Length < RestAt || BinaryPrimitives.ReadUInt32BigEndian(image) != Magic)
            throw new FormatException("Not a tracker image");
        var rest = JsonNode.Parse(TextAt(image[RestAt..]), documentOptions: DocumentOptions) as JsonObject
                   ?? throw new FormatException("The image's rest is not a JSON object");
        var positions = Math.Clamp(R16(image, HPositions), 1, MaxPositions);
        var count = Math.Clamp(R16(image, HPatterns), 1, MaxPatterns);
        var order = new List<int>();
        for (var p = 0; p < positions; p++) order.Add(Math.Min(R16(image, OrderAt + p * 2), count - 1));
        var song = new TrackerSong
        {
            Title = TextAt(image.Slice(TitleAt, TitleSize)),
            Speed = Math.Clamp(R16(image, HSpeed), 1, 31),
            Tempo = Math.Clamp(R16(image, HTempo), 32, 255),
            Channels = Math.Clamp(R16(image, HChannels), 3, Channels),
            Order = order,
            Instruments = Get(rest, "Instruments")?.Deserialize<List<TrackerInstrument>>(ReadOptions) ?? [],
            ChannelOrder = Get(rest, "ChannelOrder")?.Deserialize<List<int[]?>>(ReadOptions) ?? [],
            IsYm = Get(rest, "Ym") is { } ym && ym.GetValueKind() != JsonValueKind.Null,
        };
        var noteAlone = R16(image, HPlay) == PlayNote;
        for (var p = 0; p < count; p++)                         // (a note alone needs none of them)
        {
            var rows = noteAlone ? 1 : Math.Clamp(R16(image, RowsAt + p * 2), 1, MaxRows);
            var pattern = new TrackerCell[rows, TrackerSong.MaxChannels];
            for (var r = 0; r < rows; r++)
            for (var c = 0; c < TrackerSong.MaxChannels; c++)
                pattern[r, c] = noteAlone ? TrackerCell.Empty
                    : CellOf(image.Slice(PatternsAt + p * PatternSize + r * RowSize + c * CellSize, CellSize));
            song.Patterns.Add(pattern);
        }
        song.ChannelOrder = [.. song.ChannelOrder.Select(o => o?.Select(p => p < song.Patterns.Count ? p : -1).ToArray())];

        var a = R16(image, HPlayA);
        var b = R16(image, HPlayB);
        var start = (Position: 0, Row: 0);
        switch (R16(image, HPlay))
        {
            case PlaySong:                                      // all of it, from a position and a row
                start = (Math.Clamp(a, 0, song.Order.Count - 1), b);
                break;
            case PlayPattern:                                   // the one, from a row, again and again
                song.Order = [Math.Clamp(a, 0, song.Patterns.Count - 1)];
                song.ChannelOrder = [];
                start = (0, b);
                break;
            case PlayNote:                                      // a note on the first channel, let go after 4 rows
            {
                var note = new TrackerCell[16, TrackerSong.MaxChannels];
                for (var r = 0; r < 16; r++)
                for (var c = 0; c < TrackerSong.MaxChannels; c++)
                    note[r, c] = TrackerCell.Empty;
                note[0, 0] = TrackerCell.Empty with { Note = Math.Clamp(a, 12, 131), Instrument = Math.Clamp(b, 0, 255) };
                note[4, 0] = TrackerCell.Empty with { Note = TrackerCell.NoteOff };
                song.Patterns.Add(note);
                song.Order = [song.Patterns.Count - 1];
                song.ChannelOrder = [];
                break;
            }
            default:
                return null;
        }
        Func<string, SampleData?> samples = _ => null;
        if (songFolder is not null)
        {
            if (!_finders.TryGetValue(songFolder, out var finder))
                _finders[songFolder] = finder = new SampleFinder(Path.Combine(songFolder, "song.amostrk"));
            samples = finder.Load;
        }
        var n68s = SongWriter.Write(song, samples);
        W16(n68s, StartAt, start.Position);                     // where the ROM's player starts it
        W16(n68s, StartAt + 2, start.Row);
        return n68s;
    }

    /// <summary>Where an .n68s's player starts: a position, then its row (both words).</summary>
    public const int StartAt = 0x2C;

    // ── Instruments ──────────────────────────────────────────────────────

    public int TakeInstruments(Span<byte> room, string fullPath)
    {
        var other = JsonNode.Parse(File.ReadAllText(fullPath), documentOptions: DocumentOptions) as JsonObject
                    ?? throw new FormatException("The song file is not a JSON object");
        TrackerSong.FromJson(other.ToJsonString());             // (a song that can be read)
        var rest = Rest(room);
        Put(rest, "Instruments", Get(other, "Instruments")?.DeepClone() ?? new JsonArray());
        return SetRest(room, rest);
    }

    /// <summary>The parameters' block (IP_…): its size, and the name's place in it.</summary>
    public const int InstBlock = 64, NameAt = 40, BlockName = 24;

    private static readonly string[] Waves = ["Pulse", "Square", "Triangle", "Sawtooth", "Sine", "Noise", "Sample",
        "PulseSaw", "PulseTri", "SawTri", "PulseSawTri"];
    private static readonly string[] Filters = ["Off", "Low", "High", "Band"];
    private static readonly string[] Osc2Waves = ["Off", "Pulse", "Square", "Triangle", "Sawtooth", "Sine", "Noise"];

    // A number's place in the block, its property, and its scale (the block has it · scale, whole)
    private static readonly (int At, string Name, double Scale, int Min, int Max)[] Numbers =
    [
        (2, "Volume", 100, 0, 100), (4, "PulseWidth", 1, 1, 99), (6, "PwmDepth", 1, 0, 49), (8, "PwmRate", 10, 0, 200),
        (10, "Attack", 1, 1, 5000), (12, "Decay", 1, 1, 5000), (14, "Sustain", 1, 0, 100), (16, "Release", 1, 1, 5000),
        (20, "Cutoff", 1, 20, 18000), (22, "Resonance", 1, 0, 100), (24, "Vibrato", 1, 0, 200), (26, "VibratoRate", 10, 0, 300),
        (28, "Pan", 1, -100, 100), (32, "Osc2Semitones", 1, -24, 24), (34, "Osc2Detune", 1, -100, 100), (36, "Osc2Mix", 1, 0, 100),
    ];

    public void GetInstrument(ReadOnlySpan<byte> image, int number, Span<byte> block)
    {
        var list = Get(Rest(image), "Instruments") as JsonArray ?? [];
        if (number < 1 || number > list.Count) throw new ArgumentException("No such instrument");
        var inst = list[number - 1]?.Deserialize<TrackerInstrument>(ReadOptions) ?? new TrackerInstrument();
        block.Clear();
        foreach (var (at, value) in Values(inst)) W16(block, at, value);
        Text(block.Slice(NameAt, BlockName), inst.Name);
    }

    public int SetInstrument(Span<byte> room, int number, ReadOnlySpan<byte> block)
    {
        var rest = Rest(room);
        if (Get(rest, "Instruments") is not JsonArray list)
            Put(rest, "Instruments", list = []);
        if (number == 0)                                        // a new one, as the editor's tracker makes it
        {                                                       // (the block not looked at)
            if (list.Count >= MaxInstruments) throw new ArgumentException("No room for another instrument");
            list.Add(JsonSerializer.SerializeToNode(new TrackerInstrument { Name = $"Instrument {list.Count + 1}" }));
            SetRest(room, rest);
            return list.Count;
        }
        if (number < 1 || number > list.Count || list[number - 1] is not JsonObject node)
            throw new ArgumentException("No such instrument");
        var had = Values(node.Deserialize<TrackerInstrument>(ReadOptions) ?? new TrackerInstrument()).ToDictionary();
        var given16 = new short[InstBlock / 2];
        for (var i = 0; i < given16.Length; i++) given16[i] = (short)R16(block, i * 2);
        string Choice(string[] names, int at) => names[Math.Clamp((int)given16[at / 2], 0, names.Length - 1)];
        foreach (var (at, value) in had)
        {
            var given = given16[at / 2];
            if (given == value) continue;                       // (as it was: its own value kept exactly)
            switch (at)
            {
                case 0: Put(node, "Wave", Choice(Waves, at)); break;
                case 18: Put(node, "Filter", Choice(Filters, at)); break;
                case 30: Put(node, "Osc2Wave", Choice(Osc2Waves, at)); break;
                default:
                    var (_, name, scale, min, max) = Numbers.First(n => n.At == at);
                    Put(node, name, Math.Clamp(given, min, max) / scale);
                    break;
            }
        }
        var newName = TextAt(block.Slice(NameAt, BlockName));     // (its name as the block had it: kept whole)
        if (newName != Cut(node.Deserialize<TrackerInstrument>(ReadOptions)?.Name ?? "", BlockName))
            Put(node, "Name", newName);
        SetRest(room, rest);
        return number;
    }

    // An instrument's values in the block: its place, then the value
    private static IEnumerable<(int, short)> Values(TrackerInstrument inst)
    {
        static int Index(string[] names, string? name, Func<string, int>? same = null) =>
            Math.Max(0, Array.FindIndex(names, n => n.Equals(name ?? "", StringComparison.OrdinalIgnoreCase)
                || same != null && name is not null && !name.Equals("Sample", StringComparison.OrdinalIgnoreCase)
                   && !n.Equals("Sample") && same(n) == same(name)));
        yield return (0, (short)Index(Waves, inst.Wave, InstrumentCompiler.ParseWave));
        yield return (18, (short)Index(Filters, inst.Filter));
        yield return (30, (short)(string.Equals(inst.Osc2Wave, "Off", StringComparison.OrdinalIgnoreCase) || string.IsNullOrEmpty(inst.Osc2Wave)
            ? 0 : Index(Osc2Waves, inst.Osc2Wave, InstrumentCompiler.ParseWave)));
        var values = new Dictionary<string, double>
        {
            ["Volume"] = inst.Volume, ["PulseWidth"] = inst.PulseWidth, ["PwmDepth"] = inst.PwmDepth, ["PwmRate"] = inst.PwmRate,
            ["Attack"] = inst.Attack, ["Decay"] = inst.Decay, ["Sustain"] = inst.Sustain, ["Release"] = inst.Release,
            ["Cutoff"] = inst.Cutoff, ["Resonance"] = inst.Resonance, ["Vibrato"] = inst.Vibrato, ["VibratoRate"] = inst.VibratoRate,
            ["Pan"] = inst.Pan, ["Osc2Semitones"] = inst.Osc2Semitones, ["Osc2Detune"] = inst.Osc2Detune, ["Osc2Mix"] = inst.Osc2Mix,
        };
        foreach (var (at, name, scale, min, max) in Numbers)
            yield return (at, (short)Math.Clamp((int)Math.Round(values[name] * scale), min, max));
    }

    // The rest of the image's song (its JSON)
    private static JsonObject Rest(ReadOnlySpan<byte> image)
    {
        if (image.Length < RestAt || BinaryPrimitives.ReadUInt32BigEndian(image) != Magic)
            throw new FormatException("Not a tracker image");
        return JsonNode.Parse(TextAt(image[RestAt..]), documentOptions: DocumentOptions) as JsonObject
               ?? throw new FormatException("The image's rest is not a JSON object");
    }

    // The rest put in the image, its instruments' names and count with it → the image's length
    private static int SetRest(Span<byte> room, JsonObject rest)
    {
        var bytes = Encoding.UTF8.GetBytes(rest.ToJsonString());
        if (bytes.Length + 1 > RestMax || room.Length < RestAt + bytes.Length + 1)
            throw new FormatException("The song's instruments take too much room");
        bytes.CopyTo(room[RestAt..]);
        room[RestAt + bytes.Length] = 0;
        BinaryPrimitives.WriteInt32BigEndian(room[HRestLength..], bytes.Length + 1);
        var list = Get(rest, "Instruments") as JsonArray ?? [];
        var count = Math.Min(list.Count, MaxInstruments);
        W16(room, HInstruments, count);
        room.Slice(NamesAt, MaxInstruments * NameSize).Clear();
        for (var i = 0; i < count; i++)
            Text(room.Slice(NamesAt + i * NameSize, NameSize), (string?)Get(list[i] as JsonObject ?? [], "Name") ?? "");
        return RestAt + bytes.Length + 1;
    }

    // A property set, by the name it has in any case, or this one
    private static void Put(JsonObject o, string name, JsonNode? value)
    {
        var key = o.Select(kv => kv.Key).FirstOrDefault(k => k.Equals(name, StringComparison.OrdinalIgnoreCase)) ?? name;
        o[key] = value;
    }

    // ── Pieces ────────────────────────────────────────────────────────

    private static JsonObject NewSong() => new()
    {
        ["Format"] = "AmosTracker",
        ["Version"] = 1,
        ["Title"] = "",
        ["Speed"] = 6,
        ["Tempo"] = 125,
        ["Channels"] = 4,
        ["Instruments"] = new JsonArray(),
        ["Order"] = new JsonArray((JsonNode)0),
        ["Patterns"] = new JsonArray(new JsonArray([.. Enumerable.Repeat("--- .. .. ...|--- .. .. ...|--- .. .. ...|--- .. .. ...", 64)
            .Select(r => (JsonNode)r)])),
    };

    // A property of the rest, its name in any case
    private static JsonNode? Get(JsonObject o, string name) =>
        o.FirstOrDefault(kv => kv.Key.Equals(name, StringComparison.OrdinalIgnoreCase)).Value;

    // The same, taken out of it
    private static JsonNode? Take(JsonObject o, string name)
    {
        var key = o.Select(kv => kv.Key).FirstOrDefault(k => k.Equals(name, StringComparison.OrdinalIgnoreCase));
        if (key is null) return null;
        var value = o[key];
        o.Remove(key);
        return value;
    }

    private static readonly string[] NoteNames = ["C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-"];

    // A cell as the tracker in the editor writes it: "C-4 01 40 A04", "--- .. .. ...", a 2nd effect after
    private static string CellText(ReadOnlySpan<byte> c)
    {
        var note = c[0] switch
        {
            0 => "---",
            0xFF => "===",
            var n => NoteNames[n % 12] + (n / 12 - 1).ToString(CultureInfo.InvariantCulture),
        };
        var inst = c[1] == 0 ? ".." : c[1].ToString("X2", CultureInfo.InvariantCulture);
        var volume = c[2] == 0xFF ? ".." : Math.Min((int)c[2], 64).ToString("X2", CultureInfo.InvariantCulture);
        var effect = c[3] == 0 ? "..." : (char)c[3] + c[4].ToString("X2", CultureInfo.InvariantCulture);
        return c[5] == 0 ? $"{note} {inst} {volume} {effect}"
            : $"{note} {inst} {volume} {effect} {(char)c[5]}{c[6].ToString("X2", CultureInfo.InvariantCulture)}";
    }

    // A cell of the image as the song's (as the text the editor's tracker writes would be read)
    private static TrackerCell CellOf(ReadOnlySpan<byte> c)
    {
        var effect = (char)c[3];
        if (effect == '0' && c[4] == 0) effect = '\0';
        var effect2 = (char)c[5];
        return new TrackerCell(c[0] switch { 0 => TrackerCell.NoNote, 0xFF => TrackerCell.NoteOff, var n => n },
            c[1], effect, effect == '\0' ? 0 : c[4], c[2] == 0xFF ? TrackerCell.NoVolume : Math.Min((int)c[2], 64),
            effect2, effect2 == '\0' ? 0 : c[6]);
    }

    private static void PutCell(Span<byte> c, TrackerCell cell)
    {
        c[0] = cell.Note switch
        {
            TrackerCell.NoNote => 0,
            TrackerCell.NoteOff => 0xFF,
            var n => (byte)Math.Clamp(n, 12, 131),
        };
        c[1] = (byte)cell.Instrument;
        c[2] = cell.Volume < 0 ? (byte)0xFF : (byte)cell.Volume;
        c[3] = (byte)cell.Effect;
        c[4] = (byte)cell.Param;
        c[5] = (byte)cell.Effect2;
        c[6] = (byte)cell.Param2;
        c[7] = 0;
    }

    private static int R16(ReadOnlySpan<byte> s, int at) => BinaryPrimitives.ReadUInt16BigEndian(s[at..]);
    private static void W16(Span<byte> s, int at, int value) => BinaryPrimitives.WriteUInt16BigEndian(s[at..], (ushort)value);

    // UTF-8 text, zero-terminated, cut to the room (between letters)
    private static void Text(Span<byte> room, string text)
    {
        var bytes = Encoding.UTF8.GetBytes(text);
        var n = Math.Min(bytes.Length, room.Length - 1);
        while (n > 0 && n < bytes.Length && (bytes[n] & 0xC0) == 0x80) n--;
        bytes.AsSpan(0, n).CopyTo(room);
        room[n..].Clear();
    }

    // A text as Text puts it in a room of that many bytes
    private static string Cut(string text, int room)
    {
        var bytes = new byte[room];
        Text(bytes, text);
        return TextAt(bytes);
    }

    private static string TextAt(ReadOnlySpan<byte> s)
    {
        var end = s.IndexOf((byte)0);
        return Encoding.UTF8.GetString(end < 0 ? s : s[..end]);
    }
}
