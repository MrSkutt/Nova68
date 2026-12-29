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
/// what the tracker does not edit (the instruments …) rides along as JSON ("the rest") and goes back
/// into the file as it was. The channels' own patterns (TrackerSong.ChannelOrder) are a table at its end. A ProTracker or FastTracker 2 module (.mod,
/// .xm) is read as the editor's tracker reads one: a new song, its samples kept here until it is
/// saved, then written beside it as WAV files (Samples/module/…). See docs/manual/35-songs.md.
/// </summary>
public sealed partial class TrackFiles : ITrackFiles
{
    public const uint Magic = 0x4E36_3854;  // "N68T"
    public const int Version = 1;

    public const int MaxPositions = 256, MaxPatterns = 256, MaxRows = 256, Channels = 32, CellSize = 8;
    public const int MaxInstruments = 255, NameSize = 32, TitleSize = 64, PathSize = 256;
    public const int RowSize = Channels * CellSize;
    public const int PatternSize = MaxRows * RowSize;

    // The header's fields
    public const int HVersion = 4, HChannels = 6, HSpeed = 8, HTempo = 10, HPositions = 12, HPatterns = 14,
        HInstruments = 16, HFlags = 18, HRestLength = 20, HPlay = 24, HPlayA = 26, HPlayB = 28,
        HLoopFrom = 0x68, HLoopTo = 0x6A, HLoopRow = 0x6C, HLoopRows = 0x6E;
    // Where the parts are
    public const int TitleAt = 0x20, PathAt = 0x100, OrderAt = 0x200, RowsAt = 0x400, NamesAt = 0x600,
        PatternsAt = 0x2800, RestAt = PatternsAt + MaxPatterns * PatternSize;
    public const int OwnSize = MaxPositions * Channels * 2, RestMax = 1024 * 1024 - OwnSize;
    /// <summary>The channels' own patterns, a row of 32 for each position: the pattern + 1, 0 the position's
    /// (only looked at with <see cref="FlagChannelOrder"/>), and the size of an image with them.</summary>
    public const int OwnAt = RestAt + RestMax, Size = OwnAt + OwnSize;

    public const int FlagChannelOrder = 1, FlagYm = 2;
    public const int PlaySong = 0, PlayPattern = 1, PlayNote = 2, PlayPlace = 3;

    private static readonly JsonSerializerOptions WriteOptions = new()
    {
        WriteIndented = true,
        NewLine = "\n",                                 // (on Windows too: the drive's files are LF)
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
    private static readonly string[] Own = ["Title", "Speed", "Tempo", "Channels", "Order", "Patterns", "ChannelOrder"];

    private readonly Dictionary<string, SampleFinder> _finders = new(StringComparer.Ordinal);

    // The samples of the module read last, under the names its song gives them, until it is saved
    private readonly Dictionary<string, SampleData> _imported = new(StringComparer.OrdinalIgnoreCase);

    /// <summary>Whether the tracker reads a file of this name as a module (.mod, .xm).</summary>
    public static bool IsModule(string path) =>
        Path.GetExtension(path).ToLowerInvariant() is ".mod" or ".xm";

    // ── An .amostrk (or a module) → the image ─────────────────────────

    public byte[]? Read(string? fullPath, string drivePath)
    {
        TrackerSong song;
        JsonObject rest;
        if (fullPath is not null && IsModule(fullPath))
            (song, rest) = Import(fullPath);
        else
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
            song = TrackerSong.FromJson(root.ToJsonString());      // (checked as the player reads it)
            rest = new JsonObject();
            foreach (var (key, value) in root)
                if (!Own.Contains(key, StringComparer.OrdinalIgnoreCase))
                    rest[key] = value?.DeepClone();
        }
        if (song.Order.Count > MaxPositions || song.Patterns.Count > MaxPatterns)
            throw new FormatException("The song has more positions or patterns than the tracker holds");

        var restBytes = Encoding.UTF8.GetBytes(rest.ToJsonString());
        if (restBytes.Length + 1 > RestMax) throw new FormatException("The song's instruments take too much room");

        var image = new byte[song.HasChannelOrder ? Size : RestAt + restBytes.Length + 1];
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
        if (song.HasChannelOrder)
            for (var p = 0; p < Math.Min(song.Order.Count, song.ChannelOrder.Count); p++)
                if (song.ChannelOrder[p] is { } own)
                    for (var c = 0; c < Math.Min(own.Length, Channels); c++)
                        W16(span, OwnAt + (p * Channels + c) * 2, Math.Max(own[c], -1) + 1);
        return image;
    }

    // The channels' own patterns as the image has them, a position's row null where every channel plays its
    // pattern (none after the last that is not); an image from before the table: what its rest has
    private static List<int[]?> OwnPatterns(ReadOnlySpan<byte> image, JsonObject rest, int positions, int patterns, int channels)
    {
        var all = new List<int[]?>();
        if ((R16(image, HFlags) & FlagChannelOrder) != 0 && image.Length >= Size)
            for (var p = 0; p < positions; p++)
            {
                var own = new int[channels];
                for (var c = 0; c < channels; c++) own[c] = R16(image, OwnAt + (p * Channels + c) * 2) - 1;
                all.Add(own);
            }
        else
            all.AddRange(Get(rest, "ChannelOrder")?.Deserialize<List<int[]?>>(ReadOptions) ?? []);
        for (var p = 0; p < all.Count; p++)
        {
            all[p] = all[p]?.Select(o => o >= 0 && o < patterns ? o : -1).ToArray();
            if (all[p]?.All(o => o < 0) == true) all[p] = null;
        }
        while (all.Count > 0 && (all[^1] is null || all.Count > positions)) all.RemoveAt(all.Count - 1);
        return all;
    }

    // A module made a tracker song, as the editor's tracker reads one (ModImport, XmImport): its
    // samples named Samples/<module>/<sample>.wav, as the editor's tracker writes them, and kept here
    private (TrackerSong, JsonObject) Import(string fullPath)
    {
        var bytes = File.ReadAllBytes(fullPath);
        var name = Path.GetFileNameWithoutExtension(fullPath);
        ImportedSong imported;
        try
        {
            imported = XmImport.IsXm(bytes) ? XmImport.Import(bytes, name)
                : ModImport.IsMod(bytes) ? ModImport.Import(bytes, name)
                : throw new FormatException("Not a ProTracker or FastTracker 2 module");
        }
        catch (InvalidDataException e) { throw new FormatException(e.Message, e); }
        _imported.Clear();
        var folder = "Samples/" + ModImport.Safe(name) + "/";
        var song = imported.Song;
        foreach (var inst in song.Instruments)
            if (inst.Sample.Length > 0 && imported.Sample(inst.Sample) is { } data)
            {
                inst.Sample = folder + inst.Sample + ".wav";
                _imported[inst.Sample] = data;
            }
        var rest = new JsonObject
        {
            ["Format"] = "AmosTracker",
            ["Version"] = 1,
            ["Instruments"] = JsonSerializer.SerializeToNode(song.Instruments),
        };
        return (song, rest);
    }

    // ── The sound effect workshop's banks (SoundBanks) ──

    public byte[] ReadBank(string? fullPath) => SoundBanks.Read(fullPath);
    public int BankLength(ReadOnlySpan<byte> header) => SoundBanks.Length(header);
    public void WriteBank(ReadOnlySpan<byte> image, string fullPath) => SoundBanks.Write(image, fullPath);
    public byte[] BankSound(ReadOnlySpan<byte> image, int effect) => SoundBanks.Sound(image, effect);
    public void MakeEffect(Span<byte> block, int kind, int seed) => SoundBanks.Make(block, kind, seed);
    public int EffectCurve(ReadOnlySpan<byte> block, Span<byte> pixels, int w, int h, uint colours) => SoundBanks.Curve(block, pixels, w, h, colours);
    public string EffectInstrument(ReadOnlySpan<byte> image, int effect) => SoundBanks.InstrumentFile(image, effect);

    public int Length(ReadOnlySpan<byte> header) => LengthOf(header);

    private static int LengthOf(ReadOnlySpan<byte> header)
    {
        if (header.Length < 24 || BinaryPrimitives.ReadUInt32BigEndian(header) != Magic) return 0;
        var rest = BinaryPrimitives.ReadInt32BigEndian(header[HRestLength..]);
        return rest is <= 0 or > RestMax ? 0 : (R16(header, HFlags) & FlagChannelOrder) != 0 ? Size : RestAt + rest;
    }

    // ── The image → an .amostrk ───────────────────────────────────────

    public void Write(ReadOnlySpan<byte> image, string fullPath)
    {
        if (!fullPath.EndsWith(".amostrk", StringComparison.OrdinalIgnoreCase))
            throw new FormatException("A tracker song is saved as an .amostrk");   // (never over a module)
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
        var own = OwnPatterns(image, rest, order.Count, patterns.Count, channels);
        Take(rest, "ChannelOrder");
        if (own.Count > 0)
            root["ChannelOrder"] = new JsonArray([.. own.Select(o => o is null ? null : (JsonNode)new JsonArray([.. o.Select(p => (JsonNode)p)]))]);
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
        Core.SafeFile.WriteAllText(fullPath, root.ToJsonString(WriteOptions));
        WriteSamples(root["Instruments"] as JsonArray, Path.GetDirectoryName(Path.GetFullPath(fullPath))!);
        // Beside it the song as programs play it, as the editor's tracker writes it (none for a YM song)
        try
        {
            if (SongFiles.ToN68s(fullPath) is { } n68s)
                Core.SafeFile.WriteAllBytes(Path.ChangeExtension(fullPath, ".n68s"), n68s);
        }
        catch (Exception e) when (e is NotSupportedException or FormatException or InvalidOperationException or ArgumentException) { }
    }

    // The samples of a module read that the song names, beside it as WAV files where it names them
    // (one there already is left as it is)
    private void WriteSamples(JsonArray? instruments, string folder)
    {
        foreach (var inst in instruments ?? [])
        {
            if (inst is not JsonObject o || Get(o, "Sample")?.GetValueKind() != JsonValueKind.String) continue;
            var name = Get(o, "Sample")!.GetValue<string>();
            if (!_imported.TryGetValue(name, out var data) || Path.IsPathRooted(name)) continue;
            var file = Path.GetFullPath(Path.Combine(folder, name));
            if (!file.StartsWith(Path.TrimEndingDirectorySeparator(folder) + Path.DirectorySeparatorChar, StringComparison.Ordinal)
                || File.Exists(file)) continue;                     // (only in its folder)
            Directory.CreateDirectory(Path.GetDirectoryName(file)!);
            Core.SafeFile.WriteAllBytes(file, WavFile.Write(data));
        }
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

    // The song cut to the image's loop, if it has one: some positions (TRK_LOOPFROM, TRK_LOOPTO), or of one position some rows
    // (TRK_LOOPROW, TRK_LOOPROWS), played round. Where it starts then: outside the loop, at its beginning
    private static (int Position, int Row) Loop(ReadOnlySpan<byte> image, TrackerSong song, int position, int row)
    {
        var (from, to) = (R16(image, HLoopFrom) - 1, Math.Min(R16(image, HLoopTo), song.Order.Count) - 1);
        if (from < 0 || from > to) return (position, row);
        if (position < from || position > to) (position, row) = (from, 0);
        var (first, count) = (R16(image, HLoopRow), R16(image, HLoopRows));
        if (from == to && count > 0 && song.Composed(from) is var whole && first < whole.GetLength(0))
        {
            var part = new TrackerCell[Math.Min(count, whole.GetLength(0) - first), whole.GetLength(1)];
            for (var r = 0; r < part.GetLength(0); r++)
            for (var c = 0; c < part.GetLength(1); c++)
                part[r, c] = whole[first + r, c];
            song.Patterns = [part];
            song.Order = [0];
            song.ChannelOrder = [];
            return (0, row >= first && row < first + part.GetLength(0) ? row - first : 0);
        }
        song.Order = song.Order.GetRange(from, to - from + 1);
        song.ChannelOrder = [.. Enumerable.Range(from, to - from + 1).Select(p => p < song.ChannelOrder.Count ? song.ChannelOrder[p] : null)];
        return (position - from, row);
    }

    public byte[]? Compile(ReadOnlySpan<byte> image, string? songFolder, ReadOnlySpan<byte> line = default, ReadOnlySpan<byte> drums = default)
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
            ChannelOrder = OwnPatterns(image, rest, positions, count, Channels),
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

        if (!noteAlone)                                         // (what is tried in it: a 303's line, a drum groove)
        {
            Try(song, line);
            Try(song, drums);
        }
        var a = R16(image, HPlayA);
        var b = R16(image, HPlayB);
        var start = (Position: 0, Row: 0);
        switch (R16(image, HPlay))
        {
            case PlaySong:                                      // all of it, from a position and a row
                start = Loop(image, song, Math.Clamp(a, 0, song.Order.Count - 1), b);
                break;
            case PlayPattern:                                   // the one, from a row, again and again
                song.Order = [Math.Clamp(a, 0, song.Patterns.Count - 1)];
                song.ChannelOrder = [];
                start = (0, b);
                break;
            case PlayPlace:                                     // a position alone, each channel its own pattern there
                a = Math.Clamp(a, 0, song.Order.Count - 1);
                song.ChannelOrder = a < song.ChannelOrder.Count ? [song.ChannelOrder[a]] : [];
                song.Order = [song.Order[a]];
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
        var n68s = SongWriter.Write(song, name => Sample(songFolder, name));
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
    public const int InstBlock = 2048, NameAt = 40, BlockName = 24;

    /// <summary>Its envelopes in the block (IPE_… from each): drawn with points or not, how many, the
    /// sustain point, the loop's first and last (−1 none), then each point's tick and level.</summary>
    public const int EnvAt = 128, PanEnvAt = 240, EnvSize = 112, EnvPointsAt = 10, EnvPoints = 25;

    /// <summary>Its table in the block: how many steps, the step it loops from (−1 none), then each step
    /// (IPS_…): its wave (0 as it was), semitones in hundredths, pulse width (0 as it was), osc 2's
    /// semitones in hundredths (NoOsc2: as they were).</summary>
    public const int TableAt = 352, TableLoopAt = 354, StepsAt = 356, StepSize = 8, MaxSteps = 64, NoOsc2 = -9700;

    /// <summary>Its sample in the block: its file (a path on the drive, "/…", or as the song has it),
    /// the note it sounds at, its loop's start and end in tenths of a percent of it (the end 0: played
    /// once), and as the host found it: its frames, its rate, and how loud each 512th of it is (0–255).</summary>
    public const int SampleAt = 1024, SampleSize = 128, SampleNoteAt = 1152, LoopStartAt = 1154, LoopEndAt = 1156,
        FramesAt = 1160, RateAt = 1164, PeaksAt = 1168, Peaks = 512;

    private static readonly string[] Waves = ["Pulse", "Square", "Triangle", "Sawtooth", "Sine", "Noise", "Sample",
        "PulseSaw", "PulseTri", "SawTri", "PulseSawTri"];
    private static readonly string[] Filters = ["Off", "Low", "High", "Band"];
    private static readonly string[] Osc2Waves = ["Off", "Pulse", "Square", "Triangle", "Sawtooth", "Sine", "Noise"];
    private static readonly string[] LfoTargets = ["Off", "Pitch", "Volume", "Cutoff", "Resonance", "Pulse width",
        "Osc 2 pitch", "Osc 2 mix", "Pan"];
    private static readonly string[] LfoShapes = ["Sine", "Triangle", "Square", "Saw up", "Saw down", "Random"];

    private enum Kind { Number, Choice, Flag }

    // A parameter's place in the block, its property (Lfo1.Depth: in the instrument's Lfo1), its kind,
    // its scale (a number is in the block · scale, whole), its range, and a choice's names
    private sealed record Field(int At, string Path, Kind Kind, double Scale = 1, int Min = 0, int Max = 0, string[]? Names = null);

    private static readonly Field[] Fields =
    [
        new(0, "Wave", Kind.Choice, Names: Waves), new(18, "Filter", Kind.Choice, Names: Filters),
        new(30, "Osc2Wave", Kind.Choice, Names: Osc2Waves),
        new(2, "Volume", Kind.Number, 100, 0, 100), new(4, "PulseWidth", Kind.Number, 1, 1, 99),
        new(6, "PwmDepth", Kind.Number, 1, 0, 49), new(8, "PwmRate", Kind.Number, 10, 0, 200),
        new(10, "Attack", Kind.Number, 1, 1, 5000), new(12, "Decay", Kind.Number, 1, 1, 5000),
        new(14, "Sustain", Kind.Number, 1, 0, 100), new(16, "Release", Kind.Number, 1, 1, 5000),
        new(20, "Cutoff", Kind.Number, 1, 20, 18000), new(22, "Resonance", Kind.Number, 1, 0, 100),
        new(24, "Vibrato", Kind.Number, 1, 0, 200), new(26, "VibratoRate", Kind.Number, 10, 0, 300),
        new(28, "Pan", Kind.Number, 1, -100, 100), new(32, "Osc2Semitones", Kind.Number, 1, -24, 24),
        new(34, "Osc2Detune", Kind.Number, 1, -100, 100), new(36, "Osc2Mix", Kind.Number, 1, 0, 100),
        .. Lfo(64, "Lfo1"), .. Lfo(78, "Lfo2"),
        new(92, "EchoMix", Kind.Number, 1, 0, 100), new(94, "EchoTime", Kind.Number, 1, 10, 2000),
        new(96, "EchoFeedback", Kind.Number, 1, 0, 90), new(98, "EchoSyncRows", Kind.Number, 1, 0, 16),
        new(100, "FadeOut", Kind.Number, 1, 0, 20000), new(SampleNoteAt, "SampleNote", Kind.Number, 1, 0, 119),
    ];

    private static Field[] Lfo(int at, string name) =>
    [
        new(at, name + ".Target", Kind.Choice, Names: LfoTargets), new(at + 2, name + ".Shape", Kind.Choice, Names: LfoShapes),
        new(at + 4, name + ".Depth", Kind.Number, 1, -1200, 1200), new(at + 6, name + ".Rate", Kind.Number, 100, 5, 5000),
        new(at + 8, name + ".SyncRows", Kind.Number, 1, 0, 64), new(at + 10, name + ".Delay", Kind.Number, 1, 0, 5000),
        new(at + 12, name + ".Retrigger", Kind.Flag),
    ];

    public void GetInstrument(ReadOnlySpan<byte> image, int number, Span<byte> block, string? songFolder = null, string? driveRoot = null)
    {
        var list = Get(Rest(image), "Instruments") as JsonArray ?? [];
        if (number < 1 || number > list.Count) throw new ArgumentException("No such instrument");
        var inst = list[number - 1]?.Deserialize<TrackerInstrument>(ReadOptions) ?? new TrackerInstrument();
        block[..InstBlock].Clear();
        foreach (var f in Fields) W16(block, f.At, Value(inst, f));
        Text(block.Slice(NameAt, BlockName), inst.Name);
        PutEnvelope(block[EnvAt..], inst, "Envelope");
        PutEnvelope(block[PanEnvAt..], inst, "PanEnvelope");
        PutTable(block, inst);
        PutSample(block, inst, songFolder, driveRoot);
    }

    public int SetInstrument(Span<byte> room, int number, ReadOnlySpan<byte> block, string? songFolder = null, string? driveRoot = null)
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
        var had = node.Deserialize<TrackerInstrument>(ReadOptions) ?? new TrackerInstrument();
        foreach (var f in Fields)
        {
            var given = (short)R16(block, f.At);
            if (given == Value(had, f)) continue;               // (as it was: its own value kept exactly)
            JsonNode value = f.Kind switch
            {
                Kind.Choice => f.Names![Math.Clamp((int)given, 0, f.Names.Length - 1)],
                Kind.Flag => given != 0,
                _ => Math.Clamp((int)given, f.Min, f.Max) / f.Scale,
            };
            PutPath(node, f.Path, value);
        }
        var newName = TextAt(block.Slice(NameAt, BlockName));     // (its name as the block had it: kept whole)
        if (newName != Cut(had.Name ?? "", BlockName))
            Put(node, "Name", newName);
        var tempo = Math.Clamp(R16(room, HTempo), 32, 255);
        SetEnvelope(node, block[EnvAt..], had, "Envelope", tempo);
        SetEnvelope(node, block[PanEnvAt..], had, "PanEnvelope", tempo);
        SetTable(node, block, had);
        SetSample(node, block, had, songFolder, driveRoot);
        SetRest(room, rest);
        return number;
    }

    // ── Its sample ──

    // A sample the song names: found from its folder, else one of the module read
    private SampleData? Sample(string? folder, string name) =>
        Finder(folder)?.Load(name) ?? _imported.GetValueOrDefault(name);

    // The samples, found from a song's folder (and the folders above it)
    private SampleFinder? Finder(string? folder)
    {
        if (folder is null) return null;
        if (!_finders.TryGetValue(folder, out var finder))
            _finders[folder] = finder = new SampleFinder(Path.Combine(folder, "song.amostrk"));
        return finder;
    }

    // The sample's file as the tracker sees it: on the drive ("/Sound/a.wav") if it is found there,
    // else as the song has it
    private string SamplePath(string? stored, string? folder, string? root)
    {
        if (string.IsNullOrEmpty(stored)) return "";
        if (root is not null && Finder(folder)?.Find(stored) is { } full)
        {
            var inside = Path.GetRelativePath(root, full);
            if (inside != ".." && !inside.StartsWith(".." + Path.DirectorySeparatorChar) && !Path.IsPathRooted(inside))
                return "/" + inside.Replace('\\', '/');
        }
        return stored;
    }

    private static int Tenths(int frame, int frames) =>
        frames == 0 ? 0 : (int)Math.Clamp(Math.Round(frame * 1000.0 / frames), 0, 1000);

    private void PutSample(Span<byte> block, TrackerInstrument inst, string? folder, string? root)
    {
        Text(block.Slice(SampleAt, SampleSize), SamplePath(inst.Sample, folder, root));
        var data = string.IsNullOrEmpty(inst.Sample) ? null : Sample(folder, inst.Sample);
        var frames = data?.Frames ?? [];
        BinaryPrimitives.WriteInt32BigEndian(block[FramesAt..], frames.Length);
        BinaryPrimitives.WriteInt32BigEndian(block[RateAt..], data?.Rate ?? 0);
        W16(block, LoopStartAt, Tenths(inst.LoopStart, frames.Length));
        W16(block, LoopEndAt, inst.LoopEnd <= 0 ? 0 : Math.Max(1, Tenths(inst.LoopEnd, frames.Length)));
        for (var k = 0; k < Peaks && frames.Length > 0; k++)
        {
            int from = (int)((long)k * frames.Length / Peaks), to = Math.Max(from + 1, (int)((long)(k + 1) * frames.Length / Peaks));
            var peak = 0f;
            for (var f = from; f < to && f < frames.Length; f++) peak = Math.Max(peak, Math.Abs(frames[f]));
            block[PeaksAt + k] = (byte)Math.Clamp((int)Math.Round(peak * 255), 0, 255);
        }
    }

    // A new sample chosen (its loop from its start, none, as the editor's tracker does), or its loop moved
    private void SetSample(JsonObject node, ReadOnlySpan<byte> block, TrackerInstrument had, string? folder, string? root)
    {
        var given = TextAt(block.Slice(SampleAt, SampleSize));
        if (given != Cut(SamplePath(had.Sample, folder, root), SampleSize))
        {
            Put(node, "Sample", root is not null && given.StartsWith('/') ? given[1..] : given);
            if (had.LoopStart != 0) Put(node, "LoopStart", 0);
            if (had.LoopEnd != 0) Put(node, "LoopEnd", 0);
            return;
        }
        var frames = string.IsNullOrEmpty(had.Sample) ? 0 : Sample(folder, had.Sample)?.Frames.Length ?? 0;
        if (frames == 0) return;
        var start = Math.Clamp(S16(block, LoopStartAt), 0, 1000);
        var end = Math.Clamp(S16(block, LoopEndAt), 0, 1000);
        if (start != Tenths(had.LoopStart, frames))
            Put(node, "LoopStart", Math.Clamp((int)Math.Round(start * frames / 1000.0), 0, frames - 1));
        if (end != (had.LoopEnd <= 0 ? 0 : Math.Max(1, Tenths(had.LoopEnd, frames))))
            Put(node, "LoopEnd", end == 0 ? 0 : Math.Clamp((int)Math.Round(end * frames / 1000.0), 1, frames));
    }

    // ── Its envelopes drawn with points ──

    private static List<TrackerEnvelopePoint> Points(TrackerInstrument inst, string name) =>
        ((typeof(TrackerInstrument).GetProperty(name)!.GetValue(inst) as List<TrackerEnvelopePoint>) ?? [])
        .Where(p => p != null).ToList();

    private static int Index(TrackerInstrument inst, string name) =>
        Math.Clamp((int)typeof(TrackerInstrument).GetProperty(name)!.GetValue(inst)!, -1, EnvPoints - 1);

    // The envelope Envelope or PanEnvelope in the block at its place
    private static void PutEnvelope(Span<byte> at, TrackerInstrument inst, string name)
    {
        var points = Points(inst, name);
        var n = Math.Min(points.Count, EnvPoints);
        at[..EnvSize].Clear();
        W16(at, 0, points.Count >= 2 ? 1 : 0);
        W16(at, 2, n);
        W16(at, 4, Index(inst, name + "Sustain"));
        W16(at, 6, Index(inst, name + "LoopStart"));
        W16(at, 8, Index(inst, name + "LoopEnd"));
        for (var k = 0; k < n; k++)
        {
            W16(at, EnvPointsAt + k * 4, Math.Clamp(points[k].Tick, 0, 65535));
            W16(at, EnvPointsAt + k * 4 + 2, Math.Clamp(points[k].Level, 0, 64));
        }
    }

    // The envelope as the block has it, if it changed there: off, on (one made as the editor's tracker
    // makes it), its points, sustain and loop (the loop's ends kept in order, as the editor's knobs do)
    private static void SetEnvelope(JsonObject node, ReadOnlySpan<byte> block, TrackerInstrument had, string name, int tempo)
    {
        var given = block[..EnvSize].ToArray();
        var was = new byte[EnvSize];
        PutEnvelope(was, had, name);
        if (given.AsSpan().SequenceEqual(was)) return;
        var hadPoints = Points(had, name);
        int Was(int at) => S16(was, at);
        void Mark(string part, int value, int at)
        {
            if (value != Was(at)) Put(node, name + part, value);
        }
        void Make(params (int Tick, int Level)[] points)
        {
            Put(node, name, new JsonArray(points.Select(p => (JsonNode)new JsonObject { ["Tick"] = p.Tick, ["Level"] = p.Level }).ToArray()));
        }

        if (R16(given, 0) == 0)                                 // off: its points gone
        {
            if (hadPoints.Count < 2) return;
            Put(node, name, new JsonArray());
            Mark("Sustain", -1, 4); Mark("LoopStart", -1, 6); Mark("LoopEnd", -1, 8);
            return;
        }
        if (hadPoints.Count < 2)                                // on: points to start from
        {
            if (name == "PanEnvelope")
            {
                Make((0, 32), (12, 64), (36, 0), (48, 32));
                Mark("Sustain", -1, 4); Mark("LoopStart", 0, 6); Mark("LoopEnd", 3, 8);
                return;
            }
            var tickMs = 2500.0 / tempo;                        // (the ADSR's, in ticks at the song's tempo)
            int Ticks(double ms) => Math.Max(1, (int)Math.Round(ms / tickMs));
            int a = Ticks(had.Attack), d = a + Ticks(had.Decay), r = d + Ticks(had.Release);
            var s = (int)Math.Round(Math.Clamp(had.Sustain, 0, 100) / 100 * 64);
            Make((0, 0), (a, 64), (d, s), (r, 0));
            Mark("Sustain", 2, 4); Mark("LoopStart", -1, 6); Mark("LoopEnd", -1, 8);
            return;
        }

        var n = Math.Clamp(S16(given, 2), 2, EnvPoints);
        if (!given.AsSpan(2, 2).SequenceEqual(was.AsSpan(2, 2)) || !given.AsSpan(EnvPointsAt, EnvPoints * 4).SequenceEqual(was.AsSpan(EnvPointsAt, EnvPoints * 4)))
        {
            var points = new (int, int)[n];                     // (the first at tick 0, each after the one before)
            var last = -1;
            for (var k = 0; k < n; k++)
            {
                var tick = k == 0 ? 0 : Math.Clamp(R16(given, EnvPointsAt + k * 4), last + 1, 65535);
                points[k] = (tick, Math.Clamp(S16(given, EnvPointsAt + k * 4 + 2), 0, 64));
                last = tick;
            }
            Make(points);
        }
        int Given(int at) => Math.Clamp(S16(given, at), -1, n - 1);
        int start = Given(6), end = Given(8);
        if (start != Was(6))
        {
            if (start < 0) end = -1;
            else if (end < start) end = start;
        }
        else if (end != Was(8))
        {
            if (end < 0) start = -1;
            else if (start < 0 || start > end) start = end;
        }
        Mark("Sustain", Given(4), 4); Mark("LoopStart", start, 6); Mark("LoopEnd", end, 8);
    }

    // ── Its table ──

    private static readonly string[] StepWaves = ["PULSE", "SQUARE", "TRIANGLE", "SAWTOOTH", "SINE", "NOISE",
        "PULSESAW", "PULSETRI", "SAWTRI", "PULSESAWTRI"];

    private static void PutTable(Span<byte> block, TrackerInstrument inst)
    {
        var steps = inst.Table ?? [];
        W16(block, TableAt, Math.Min(steps.Count, MaxSteps));
        W16(block, TableLoopAt, Math.Clamp(inst.TableLoop, -1, MaxSteps - 1));
        for (var k = 0; k < MaxSteps; k++)                      // (the rest as a new step is)
            PutStep(block.Slice(StepsAt + k * StepSize, StepSize), k < steps.Count ? steps[k] : null);
    }

    // A step ("NOISE +24 P30 O-12") in the block (one that cannot be read as a step that changes nothing)
    private static void PutStep(Span<byte> at, string? text)
    {
        TableStep step;
        try { step = InstrumentCompiler.ParseTableStep(text ?? "", 0); }
        catch (FormatException) { step = new TableStep(null, 0, null, null); }
        W16(at, 0, step.Wave is { } wave ? Array.FindIndex(StepWaves, w => InstrumentCompiler.ParseWave(w) == wave) + 1 : 0);
        W16(at, 2, (int)Math.Round(step.Offset * 100));
        W16(at, 4, step.PulseWidth is { } width ? Math.Clamp((int)Math.Round(width), 1, 99) : 0);
        W16(at, 6, step.Osc2 is { } osc2 ? (int)Math.Round(osc2 * 100) : NoOsc2);
    }

    // A step from the block as the editor's tracker writes one
    private static string StepText(ReadOnlySpan<byte> at)
    {
        static string Semitones(int hundredths) => hundredths == 0 ? "0"
            : (hundredths > 0 ? "+" : "-") + (Math.Abs(hundredths) / 100.0).ToString("0.##", CultureInfo.InvariantCulture);
        var parts = new List<string>();
        var wave = S16(at, 0);
        int semi = Math.Clamp(S16(at, 2), -9600, 9600), width = S16(at, 4), osc2 = S16(at, 6);
        if (wave >= 1 && wave <= StepWaves.Length) parts.Add(StepWaves[wave - 1]);
        if (semi != 0 || (parts.Count == 0 && width <= 0 && osc2 < -9600)) parts.Add(Semitones(semi));
        if (width > 0) parts.Add("P" + Math.Min(width, 99));
        if (osc2 >= -9600) parts.Add("O" + Semitones(Math.Min(osc2, 9600)));
        return string.Join(" ", parts);
    }

    // The table as the block has it: each step that changed written again, the others kept as they were
    private static void SetTable(JsonObject node, ReadOnlySpan<byte> block, TrackerInstrument had)
    {
        var was = new byte[InstBlock];
        PutTable(was, had);
        var hadSteps = had.Table ?? [];
        var count = Math.Clamp(S16(block, TableAt), 0, MaxSteps);
        var steps = new List<string>();
        for (var k = 0; k < count; k++)
        {
            var given = block.Slice(StepsAt + k * StepSize, StepSize);
            steps.Add(k < hadSteps.Count && given.SequenceEqual(was.AsSpan(StepsAt + k * StepSize, StepSize))
                ? hadSteps[k] : StepText(given));
        }
        if (count == MaxSteps) steps.AddRange(hadSteps.Skip(MaxSteps));     // (more than the block holds: kept)
        var changed = !steps.SequenceEqual(hadSteps);
        if (changed) Put(node, "Table", new JsonArray(steps.Select(s => (JsonNode)s).ToArray()));
        var loop = S16(block, TableLoopAt);
        if (loop == S16(was, TableLoopAt) && !changed) return;
        loop = Math.Clamp(loop, -1, steps.Count - 1);
        if (loop != had.TableLoop) Put(node, "TableLoop", loop);
    }

    // A parameter's value in the block
    private static short Value(TrackerInstrument inst, Field f)
    {
        var parts = f.Path.Split('.');
        object? o = inst;
        foreach (var part in parts)
        {
            var property = o?.GetType().GetProperty(part);
            o = property?.GetValue(o) ?? (part.StartsWith("Lfo") ? new TrackerLfo() : null);
        }
        switch (f.Kind)
        {
            case Kind.Flag:
                return (short)(o is true ? 1 : 0);
            case Kind.Choice:
                var name = o as string ?? "";
                static string Plain(string n) => n.Replace(" ", "").ToUpperInvariant();
                if (f.Names == Waves || f.Names == Osc2Waves)   // (a wave by what it plays: "Saw" is Sawtooth)
                {
                    if (f.Names == Osc2Waves && (name.Length == 0 || Plain(name) == "OFF")) return 0;
                    if (Plain(name) == "SAMPLE") return (short)Array.IndexOf(Waves, "Sample");
                    var wave = InstrumentCompiler.ParseWave(name);
                    return (short)Math.Max(0, Array.FindIndex(f.Names, n => n != "Off" && n != "Sample" && InstrumentCompiler.ParseWave(n) == wave));
                }
                var plain = Plain(name) == "SAW" ? "SAWUP" : Plain(name);
                return (short)Math.Max(0, Array.FindIndex(f.Names!, n => Plain(n) == plain));
            default:
                return (short)Math.Clamp((int)Math.Round(Convert.ToDouble(o ?? 0) * f.Scale), f.Min, f.Max);
        }
    }

    // A property set by its path (Lfo1.Depth: the instrument's Lfo1 made if it has none)
    private static void PutPath(JsonObject node, string path, JsonNode value)
    {
        var parts = path.Split('.');
        for (var i = 0; i < parts.Length - 1; i++)
        {
            if (Get(node, parts[i]) is not JsonObject inner)
                Put(node, parts[i], inner = []);
            node = inner;
        }
        Put(node, parts[^1], value);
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
        return LengthOf(room);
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
    private static int S16(ReadOnlySpan<byte> s, int at) => BinaryPrimitives.ReadInt16BigEndian(s[at..]);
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
