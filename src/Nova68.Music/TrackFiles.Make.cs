using System.Buffers.Binary;
using System.Globalization;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Nova68.Music;

// The 303 lines and the drum grooves of NovaOS's tracker (its windows 303 Line and Drum Groove): what the app has of one is a
// block in the machine (TMB_… in nova68.i), which it draws and changes; making them by chance, the ready-made ones, putting one in a
// pattern and keeping it are done here, by the same AcidLine and DrumGrooves as in the editor's tracker.
public sealed partial class TrackFiles
{
    /// <summary>The block's size, a name's in the list, and the most names there are room for.</summary>
    public const int MakeSize = 640, MakeName = 32, MakeNames = 128;

    /// <summary>What is asked for (TMK_…).</summary>
    public const int MakeList = 0, MakeTake = 1, MakeRead = 2, MakeRandom = 3, MakeFit = 4, MakeKit = 5, MakeVoice = 6, MakeChannel = 7,
        MakeSound = 8, MakeIsIn = 9, MakeWrite = 10, MakeKeep = 11, MakeForget = 12;

    /// <summary>It cannot be written: a channel has other notes (ERR_EXISTS); it makes no sense (ERR_BAD_ARG); not kept (ERR_IO).</summary>
    public const int MakeTaken = -9, MakeBad = -6, MakeIo = -5;

    // The block, the same for both …
    private const int MKind = 0, MPattern = 2, MChannel = 4, MOther = 6, MName = 8, MLength = 40, MInst = 42, MHomePattern = 44, MHomeChannel = 46, MPlace = 600;
    // … a line's …
    private const int LRoot = 48, LScale = 50, LNotes = 52, LSlides = 54, LAccents = 56, LOctaves = 58, LWave = 60, LMask = 62, LKnobs = 64, LTexts = 84,
        LRootName = 192, LScaleName = 200, LSteps = 256, TextSize = 12;
    // … and a groove's
    private const int GKit = 48, GKitSize = 24, GBpm = 72, GSwing = 74, GLife = 76, GFill = 78, GSeed = 80, GEach = 82, GLeast = 84, GMost = 86, GTempo = 88, GRows = 90,
        GRow = 96, GRowSize = 48, GShifted = 4, GChosen = 6, GVolumes = 8;

    private const string ByChance = "By chance", There = "In the pattern now";
    private static readonly string[] NoteNames12 = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];

    // ── The instruments ──────────────────────────────────────────────

    private const string Acid = "303 Style Saw";
    private static readonly string[] LibraryKits = ["909 Style", "808 Style", "Analog", "Chip"];

    // An instrument of the library's, or null
    private static string? Library(string name)
    {
        using var stream = typeof(TrackFiles).Assembly.GetManifestResourceStream("Instruments." + name);
        return stream is null ? null : new StreamReader(stream).ReadToEnd();
    }

    private static TrackerInstrument? Instrument(string? json) => json is null ? null : JsonSerializer.Deserialize<TrackerInstrument>(json, ReadOptions);

    private static bool Is303(TrackerInstrument i) => i is { Ladder: true, Kit: null };

    // The song's 303: the one the block has if it is one, else the first (0: none)
    private static int AcidNumber(IReadOnlyList<TrackerInstrument> all, ReadOnlySpan<byte> block)
    {
        var n = R16(block, MInst);
        return n >= 1 && n <= all.Count && Is303(all[n - 1]) ? n : all.ToList().FindIndex(Is303) + 1;
    }

    // A knob of the 303's: 0–1000 in the block. Curve: 0 even, 1 even through the octaves, 2 finer at its beginning
    private sealed record Knob(string Property, double Min, double Max, int Curve, Func<TrackerInstrument, double> Get, Action<TrackerInstrument, double> Set, Func<double, string> Text, int Digits = 0)
    {
        public int Place(double v)
        {
            v = Math.Clamp(v, Min, Max);
            var p = Curve switch { 1 => Math.Log(v / Min) / Math.Log(Max / Min), 2 => Math.Sqrt((v - Min) / (Max - Min)), _ => (v - Min) / (Max - Min) };
            return (int)Math.Round(p * 1000);
        }

        public double Value(int place)
        {
            var p = Math.Clamp(place, 0, 1000) / 1000.0;
            return Math.Round(Curve switch { 1 => Min * Math.Pow(Max / Min, p), 2 => Min + p * p * (Max - Min), _ => Min + p * (Max - Min) }, Digits);
        }
    }

    private static string Plain(double v, string unit) => v.ToString("0", CultureInfo.InvariantCulture) + unit;

    private static readonly Knob[] Knobs =
    [
        new("Cutoff", 80, 6000, 1, i => i.Cutoff, (i, v) => i.Cutoff = v, v => Plain(v, " Hz")),
        new("Resonance", 0, 98, 0, i => i.Resonance, (i, v) => i.Resonance = v, v => Plain(v, " %")),
        new("FilterEnvDepth", 0, 15000, 2, i => i.FilterEnvDepth, (i, v) => i.FilterEnvDepth = v, v => Math.Log2(1 + v / 500).ToString("0.0", CultureInfo.InvariantCulture) + " oct"),
        new("FilterEnvDecay", 100, 3000, 1, i => i.FilterEnvDecay, (i, v) => i.FilterEnvDecay = v, v => Plain(v, " ms")),
        new("Accent", 0, 100, 0, i => i.Accent ?? TrackerInstrument.DefaultAccent, (i, v) => i.Accent = v, v => Plain(v, " %")),
        new("Glide", 5, 400, 1, i => i.Glide ?? TrackerInstrument.DefaultGlide, (i, v) => i.Glide = v, v => Plain(v, " ms")),
        new("Gate", 10, 100, 0, i => i.Gate <= 0 ? 100 : i.Gate, (i, v) => i.Gate = v, v => Plain(v, " %")),
        new("EchoMix", 0, 60, 0, i => i.EchoMix, (i, v) => i.EchoMix = v, v => Plain(v, " %")),
        new("Volume", 0, 1, 0, i => i.Volume, (i, v) => i.Volume = v, v => Plain(v * 100, " %"), Digits: 3),
    ];

    private static bool Square(TrackerInstrument i) => i.Wave.Equals("Square", StringComparison.OrdinalIgnoreCase);

    // The instrument as the block's knobs have it → what was changed, by its name
    private static List<(string Property, JsonNode Value)> Turn(ReadOnlySpan<byte> block, TrackerInstrument inst)
    {
        var changed = new List<(string, JsonNode)>();
        for (var k = 0; k < Knobs.Length; k++)
        {
            var (knob, place) = (Knobs[k], Math.Clamp(S16(block, LKnobs + k * 2), 0, 1000));
            if (place == knob.Place(knob.Get(inst))) continue;          // (as it was: its own value, exactly)
            var value = knob.Value(place);
            knob.Set(inst, value);
            changed.Add((knob.Property, value));
            if (knob.Property != "EchoMix" || inst.EchoSyncRows != 0) continue;
            inst.EchoSyncRows = 3;                                      // (its echoes three steps apart)
            changed.Add(("EchoSyncRows", 3));
        }
        if ((R16(block, LWave) != 0) == Square(inst)) return changed;
        inst.Wave = R16(block, LWave) != 0 ? "Square" : "Sawtooth";
        changed.Add(("Wave", inst.Wave));
        return changed;
    }

    // The knobs as the instrument has them, and what they say
    private static void Show(Span<byte> block, TrackerInstrument inst)
    {
        for (var k = 0; k < Knobs.Length; k++)
        {
            var v = Knobs[k].Get(inst);
            W16(block, LKnobs + k * 2, Knobs[k].Place(v));
            Text(block.Slice(LTexts + k * TextSize, TextSize), Knobs[k].Text(v));
        }
        W16(block, LWave, Square(inst) ? 1 : 0);
    }

    // ── A line and a groove, and their blocks ────────────────────────

    private static AcidLine LineOf(ReadOnlySpan<byte> block, int? seed = null)
    {
        var line = new AcidLine(seed)
        {
            Root = Math.Clamp(S16(block, LRoot), 24, 48), Scale = Math.Clamp(S16(block, LScale), 0, AcidLine.Scales.Length - 1),
            Notes = Math.Clamp(S16(block, LNotes), 0, 100), Slides = Math.Clamp(S16(block, LSlides), 0, 100),
            Accents = Math.Clamp(S16(block, LAccents), 0, 100), Octaves = Math.Clamp(S16(block, LOctaves), 0, 100),
        };
        var steps = new AcidStep[Math.Clamp(S16(block, MLength), 1, AcidLine.MostSteps)];
        for (var i = 0; i < steps.Length; i++)
        {
            var (note, flags) = (block[LSteps + i * 4], block[LSteps + i * 4 + 1]);
            steps[i] = new AcidStep(Math.Min((int)note, AcidLine.MostOver), (flags & 1) != 0, (flags & 2) != 0, (flags & 4) != 0);
        }
        line.Restore(steps);
        return line;
    }

    private static void PutLine(Span<byte> block, AcidLine line, string? name = null)
    {
        if (name is not null) Text(block.Slice(MName, MakeName), name);
        W16(block, MLength, line.Length);
        W16(block, LRoot, line.Root);
        W16(block, LScale, line.Scale);
        W16(block, LMask, AcidLine.Scales[line.Scale].Notes.Aggregate(0, (m, n) => m | 1 << n));
        Text(block.Slice(LRootName, 8), $"{NoteNames12[line.Root % 12]}-{line.Root / 12 - 1}");
        Text(block.Slice(LScaleName, 24), AcidLine.Scales[line.Scale].Name);
        block.Slice(LSteps, AcidLine.MostSteps * 4).Clear();
        for (var i = 0; i < line.Length; i++)
        {
            block[LSteps + i * 4] = (byte)line[i].Note;
            block[LSteps + i * 4 + 1] = (byte)((line[i].On ? 1 : 0) | (line[i].Slide ? 2 : 0) | (line[i].Accent ? 4 : 0));
        }
    }

    private static DrumPattern GrooveOf(ReadOnlySpan<byte> block)
    {
        var steps = S16(block, MLength) > 16 ? 32 : 16;
        var p = new DrumPattern
        {
            Name = TextAt(block.Slice(MName, MakeName)), Kit = TextAt(block.Slice(GKit, GKitSize)), Bpm = Math.Clamp(S16(block, GBpm), 32, 255), Swing = Math.Clamp(S16(block, GSwing), 0, 3),
        };
        for (var r = 0; r < Math.Clamp(S16(block, GRows), 0, DrumPattern.MostRows); r++)
        {
            var at = block.Slice(GRow + r * GRowSize, GRowSize);
            p.Rows.Add(new DrumRow { Voice = TextAt(at[..4]), Shifted = S16(at, GShifted), Chosen = R16(at, GChosen) != 0, Volumes = [.. at.Slice(GVolumes, steps).ToArray().Select(v => Math.Min((int)v, 64))] });
        }
        return p;
    }

    private static void PutGroove(Span<byte> block, DrumPattern p)
    {
        Text(block.Slice(MName, MakeName), p.Name);
        Text(block.Slice(GKit, GKitSize), p.Kit);
        W16(block, MLength, p.Steps);
        W16(block, GBpm, p.Bpm);
        W16(block, GSwing, p.Swing);
        W16(block, GRows, p.Rows.Count);
        block.Slice(GRow, DrumPattern.MostRows * GRowSize).Clear();
        for (var r = 0; r < p.Rows.Count; r++)
        {
            var at = block.Slice(GRow + r * GRowSize, GRowSize);
            Text(at[..4], p.Rows[r].Voice);
            W16(at, GShifted, p.Rows[r].Shifted);
            W16(at, GChosen, p.Rows[r].Chosen ? 1 : 0);
            for (var i = 0; i < p.Rows[r].Volumes.Length; i++) at[GVolumes + i] = (byte)p.Rows[r].Volumes[i];
        }
    }

    // ── What a pattern has ───────────────────────────────────────────

    private static bool Empty(TrackerCell[,] p, int c) => Enumerable.Range(0, p.GetLength(0)).All(r => p[r, c].Instrument == 0);

    // Whether a channel has notes, and only such an instrument's
    private static bool OnlyOf(TrackerCell[,] p, int c, Func<int, bool> number)
    {
        var some = false;
        for (var r = 0; r < p.GetLength(0); r++)
        {
            if (p[r, c].Instrument == 0) continue;
            if (!number(p[r, c].Instrument)) return false;
            some = true;
        }
        return some;
    }

    private static bool OnlyDrums(TrackerCell[,] p, int c, IReadOnlyList<TrackerInstrument> all) => Empty(p, c) || OnlyOf(p, c, n => n <= all.Count && all[n - 1].Kit is not null);

    // The first of the four channels with drums in the pattern, or −1
    private static int DrumsAt(TrackerCell[,] p, int channels, IReadOnlyList<TrackerInstrument> all) => Enumerable.Range(0, Math.Max(0, channels - DrumGrooves.Lanes + 1))
        .Where(c => !Empty(p, c) && Enumerable.Range(c, DrumGrooves.Lanes).All(k => OnlyDrums(p, k, all))).Append(-1).First();

    // So many channels beside each other with nothing in them, the cursor's first; after the last with something if there are none
    private static int FreeAt(TrackerCell[,] p, int channels, int many, int cursor, IEnumerable<int> others)
    {
        var taken = others.ToHashSet();
        bool Free(int c) => Enumerable.Range(c, many).All(k => k < channels && !taken.Contains(k) && Empty(p, k));
        if (cursor >= 0 && Free(cursor)) return cursor;
        var at = Enumerable.Range(0, channels).Where(Free).Append(-1).First();
        if (at < 0) at = Enumerable.Range(0, channels).Where(c => !Empty(p, c)).Concat(taken).Append(-1).Max() + 1;
        return Math.Min(at, Channels - many);
    }

    private static List<(int? Note, bool Accent, bool Slide)> RowsOf(TrackerCell[,] p, int c) => [.. Enumerable.Range(0, p.GetLength(0)).Select(r => p[r, c]).Select(x =>
        ((int?)(x.Note >= 0 ? x.Note : null), x.Effect == 'X' || x.Effect2 == 'X', x.Effect == 'Z' || x.Effect2 == 'Z'))];

    // Whether what is in the block may go in its channel(s): nothing there, or its own kind
    private static bool Fits(ReadOnlySpan<byte> block, TrackerCell[,] p, int channels, IReadOnlyList<TrackerInstrument> all, int channel)
    {
        var (line, other) = (R16(block, MKind) == 0, S16(block, MOther));
        var many = line ? 1 : DrumGrooves.Lanes;
        if (channel < 0 || channel + many > Channels) return false;
        if (other >= 0 && channel < other + (line ? DrumGrooves.Lanes : 1) && other < channel + many) return false;     // (the other window's)
        var acid = line ? AcidNumber(all, block) : 0;
        return Enumerable.Range(channel, many).All(c => c >= channels || Empty(p, c) || (line ? acid > 0 && OnlyOf(p, c, n => n == acid) : OnlyDrums(p, c, all)));
    }

    // ── Put in a pattern ─────────────────────────────────────────────

    // The line written in a pattern's channel, by instrument number: the filter's effects that are there (G, H, I: a knob recorded) stay where there is
    // room beside an accent and a slide, and it goes out of the channel it was in
    private static void Write(TrackerCell[,] p, ReadOnlySpan<byte> block, int number)
    {
        var line = LineOf(block);
        var (channel, home) = (S16(block, MChannel), S16(block, MHomeChannel));
        if (S16(block, MHomePattern) != S16(block, MPattern) || home < 0 || home >= Channels || !OnlyOf(p, home, n => n == number)) home = channel;
        var rows = p.GetLength(0);
        var swept = Enumerable.Range(0, rows).Select(r => p[r, home]).Select(c => new (char Effect, int Param)[] { (c.Effect, c.Param), (c.Effect2, c.Param2) }.Where(e => e.Effect is 'G' or 'H' or 'I').ToList()).ToList();
        if (home != channel) for (var r = 0; r < rows; r++) p[r, home] = TrackerCell.Empty;
        for (var r = 0; r < rows; r++)
        {
            var (note, effects) = line.Cell(r);
            var all = effects.Select(e => (Effect: e, Param: 0)).Concat(swept[r]).Take(2).ToList();
            var cell = note is { } n ? TrackerCell.Empty with { Note = n, Instrument = number } : TrackerCell.Empty;
            if (all.Count > 0) cell = cell with { Effect = all[0].Effect, Param = all[0].Param };
            if (all.Count > 1) cell = cell with { Effect2 = all[1].Effect, Param2 = all[1].Param };
            p[r, channel] = cell;
        }
    }

    // The groove written in a pattern's four channels, by kit number
    private static void Write(TrackerCell[,] p, ReadOnlySpan<byte> block, int number, TrackerInstrument kit, int speed)
    {
        var (groove, first, rows) = (GrooveOf(block), S16(block, MChannel), p.GetLength(0));
        for (var c = first; c < first + DrumGrooves.Lanes; c++) for (var r = 0; r < rows; r++) p[r, c] = TrackerCell.Empty;
        var late = Math.Min(groove.Swing, Math.Max(0, speed - 1));
        (int, int)? each = R16(block, GEach) != 0 ? (S16(block, GLeast), S16(block, GMost)) : null;
        foreach (var hit in DrumGrooves.Write(groove, rows, [.. kit.Kit!.Select(s => s.Short)], Math.Clamp(S16(block, GLife), 0, 100), R16(block, GFill) != 0, late, R16(block, GSeed), each))
            p[hit.Row, first + hit.Lane] = new TrackerCell(Kits.FirstNote + hit.Pad, number, hit.Late > 0 ? 'E' : '\0', hit.Late > 0 ? 0xD0 + hit.Late : 0,
                hit.Volume == 64 ? TrackerCell.NoVolume : hit.Volume, '\0', 0);
    }

    private static int TempoOf(ReadOnlySpan<byte> block, int speed) => Math.Clamp(S16(block, GBpm) * speed / 6, 32, 255);

    // What is in a block heard in a song that is to be played, though it is not in the image
    private static void Try(TrackerSong song, ReadOnlySpan<byte> block)
    {
        if (block.Length < MakeSize) return;
        var (pattern, channel) = (S16(block, MPattern), S16(block, MChannel));
        if (pattern < 0 || pattern >= song.Patterns.Count) return;
        // The position's, each channel from its own pattern there, or the pattern alone
        var place = R16(block, MPlace) - 1;
        if (place >= song.Order.Count || place >= 0 && song.Order[place] != pattern) place = -1;
        var p = place < 0 ? song.Patterns[pattern] : song.Composed(place);
        if (!Fits(block, p, song.Channels, song.Instruments, channel)) return;
        void Put()
        {
            if (place < 0) return;
            for (var c = 0; c < TrackerSong.MaxChannels; c++)
            {
                var into = song.Patterns[song.PatternAt(place, c)];
                for (var r = 0; r < Math.Min(p.GetLength(0), into.GetLength(0)); r++) into[r, c] = p[r, c];
            }
        }
        if (R16(block, MKind) == 0)
        {
            var number = AcidNumber(song.Instruments, block);
            if (number == 0)
            {
                if (song.Instruments.Count >= MaxInstruments || Instrument(Library(Acid)) is not { } acid) return;
                song.Instruments.Add(acid);
                number = song.Instruments.Count;
            }
            Turn(block, song.Instruments[number - 1]);
            song.Channels = Math.Max(song.Channels, channel + 1);
            Write(p, block, number);
            Put();
            return;
        }
        var name = TextAt(block.Slice(GKit, GKitSize));
        var at = song.Instruments.FindIndex(i => i.Kit is not null && Named(i, name));
        if (at < 0)
        {
            if (song.Instruments.Count >= MaxInstruments || Instrument(Library(name)) is not { Kit: not null } kit) return;
            song.Instruments.Add(kit);
            at = song.Instruments.Count - 1;
        }
        song.Channels = Math.Max(song.Channels, channel + DrumGrooves.Lanes);
        if (R16(block, GTempo) != 0) song.Tempo = TempoOf(block, song.Speed);
        Write(p, block, at + 1, song.Instruments[at], song.Speed);
        Put();
    }

    private static bool Named(TrackerInstrument i, string name) => Cut(i.Name, GKitSize) == name;

    // ── What the app asks for ────────────────────────────────────────

    public int Make(Span<byte> room, Span<byte> block, int op, uint value, Span<byte> names, string? kept)
    {
        var line = R16(block, MKind) == 0;
        var keptLines = KeptFiles.Lines(() => Path.Combine(kept!, "Tracker Lines.json"));
        var keptGrooves = KeptFiles.Grooves(() => Path.Combine(kept!, "Tracker Grooves.json"));
        List<NamedLine> Lines() => [.. NamedLine.All, .. kept is null ? [] : keptLines.Load()];
        List<DrumPattern> Grooves() => [.. DrumGrooves.All.Select(DrumPattern.Of), .. kept is null ? [] : keptGrooves.Load()];
        var ready = line ? NamedLine.All.Length : DrumGrooves.All.Length;

        switch (op)
        {
            case MakeList:                                              // the names, and in the upper word how many are ready-made
            {
                var all = (line ? Lines().Select(l => l.Name) : Grooves().Select(g => g.Name)).Take(Math.Min(MakeNames, names.Length / MakeName)).ToList();
                for (var i = 0; i < all.Count; i++) Text(names.Slice(i * MakeName, MakeName), all[i]);
                return ready << 16 | all.Count;
            }
            case MakeTake when line:
                if (value >= Lines().Count) return MakeBad;
                var taken = Lines()[(int)value];
                var into = LineOf(block);
                into.Restore(taken.Steps);
                (into.Root, into.Scale) = (taken.Root, taken.ScaleNumber);
                PutLine(block, into, taken.Name);
                return 0;
            case MakeTake:
                if (value >= Grooves().Count) return MakeBad;
                PutGroove(block, Grooves()[(int)value]);
                return 0;
            case MakeRandom when line:
            {
                var made = LineOf(block, (int)(value & 0xFFF_FFFF));
                switch (value >> 28)
                {
                    case 0: made.New(); break;
                    case 1: made.NewNotes(); break;
                    case 2: made.NewRhythm(); break;
                    case 3: made.NewSlides(); break;
                    default: made.NewAccents(); break;
                }
                PutLine(block, made, value >> 28 == 0 ? ByChance : null);
                return 0;
            }
            case MakeRandom:
            {
                var p = GrooveOf(block);
                p.RandomVolumes(S16(block, GLeast), S16(block, GMost), new Random((int)(value & 0xFFF_FFFF)));
                PutGroove(block, p);
                return 0;
            }
            case MakeFit when line:                                     // another length (0: as it is), its notes into its scale (bit 8)
            {
                var l = LineOf(block);
                if ((value & 0xFF) != 0) l.Length = (int)(value & 0xFF);
                if ((value & 0x100) != 0) l.Fit();
                PutLine(block, l);
                return 0;
            }
            case MakeFit:
            {
                var p = GrooveOf(block);
                if ((value & 0xFF) != 0) p.Steps = (value & 0xFF) > 16 ? 32 : 16;
                PutGroove(block, p);
                return 0;
            }
        }

        // The rest has to do with the song
        var rest = Rest(room);
        var instruments = Get(rest, "Instruments")?.Deserialize<List<TrackerInstrument>>(ReadOptions) ?? [];
        var channels = Math.Clamp(R16(room, HChannels), 3, Channels);
        var speed = Math.Clamp(R16(room, HSpeed), 1, 31);
        var number = R16(block, MPattern);
        if (number >= R16(room, HPatterns) || number >= MaxPatterns) return MakeBad;
        var pattern = PatternOf(room, block);
        switch (op)
        {
            case MakeRead: return line ? ReadLine(block, pattern, channels, instruments) : ReadDrums(block, pattern, channels, instruments);
            case MakeKit when !line:                                    // the next kit there is, the library's and the song's own, or the one before
            {
                var kits = LibraryKits.Concat(instruments.Where(i => i.Kit is not null).Select(i => Cut(i.Name, GKitSize))).Distinct().ToList();
                var at = kits.IndexOf(TextAt(block.Slice(GKit, GKitSize)));
                Text(block.Slice(GKit, GKitSize), kits[((at < 0 ? 0 : at + (int)value) % kits.Count + kits.Count) % kits.Count]);
                return 0;
            }
            case MakeVoice when !line:                                  // a drum's sound another of the kit's (after its last: a drum more)
            {
                var p = GrooveOf(block);
                var sounds = (KitOf(instruments, p.Kit)?.Kit ?? []).Select(s => s.Short).Distinct().ToList();
                var row = (int)(value & 0xFF);
                var free = sounds.Where(s => p.Rows.All(r => r.Voice != s)).ToList();
                if (free.Count == 0) return MakeBad;
                if (row >= p.Rows.Count)
                {
                    if (p.Add(free[0]) is null) return MakeBad;
                }
                else
                {
                    var at = sounds.IndexOf(p.Rows[row].Voice);
                    var by = (value & 0x100) != 0 ? -1 : 1;
                    do at = ((at + by) % sounds.Count + sounds.Count) % sounds.Count; while (!free.Contains(sounds[at]));
                    p.Rows[row].Voice = sounds[at];
                }
                PutGroove(block, p);
                return 0;
            }
            case MakeChannel:                                           // the next channel that way with room for it
            {
                var (by, most) = ((int)value < 0 ? -1 : 1, Math.Min(Channels, channels + (line ? 1 : DrumGrooves.Lanes)));
                for (var c = S16(block, MChannel) + by; c >= 0 && c < most; c += by)
                    if (Fits(block, pattern, channels, instruments, c))
                    {
                        W16(block, MChannel, c);
                        return 0;
                    }
                return MakeBad;
            }
            case MakeSound when line:                                   // its knobs: the song's 303's at once, if it has one
            {
                var at = AcidNumber(instruments, block);
                W16(block, MInst, at);
                var inst = at > 0 ? instruments[at - 1] : Instrument(Library(Acid))!;
                var changed = Turn(block, inst);
                Show(block, inst);
                if (at == 0 || changed.Count == 0 || (Get(rest, "Instruments") as JsonArray)?[at - 1] is not JsonObject node) return at;
                foreach (var (property, v) in changed) Put(node, property, v);
                SetRest(room, rest);
                return at;
            }
            case MakeIsIn: return IsIn(block, pattern, channels, instruments, speed) ? 1 : 0;
            case MakeWrite: return Write(room, block, rest, instruments, pattern, channels, speed);
            case MakeKeep: return Keep(block, line, kept, keptLines, keptGrooves);
            case MakeForget:
            {
                if (kept is null) return MakeIo;
                if (value < ready || value >= (line ? Lines().Count : Grooves().Count)) return MakeBad;
                if (line) keptLines.Forget(Lines()[(int)value].Name);
                else keptGrooves.Forget(Grooves()[(int)value].Name);
                return 0;
            }
            default: return MakeBad;
        }
    }

    // The pattern a block is for, or, for a position (TMB_PLACE), each channel from its own pattern there
    private static TrackerCell[,] PatternOf(ReadOnlySpan<byte> image, ReadOnlySpan<byte> block)
    {
        var rows = Math.Clamp(R16(image, RowsAt + R16(block, MPattern) * 2), 1, MaxRows);
        var p = new TrackerCell[rows, Channels];
        for (var c = 0; c < Channels; c++)
        {
            var number = PatternFor(image, block, c);
            var has = Math.Clamp(R16(image, RowsAt + number * 2), 1, MaxRows);
            for (var r = 0; r < rows; r++)
                p[r, c] = r < has ? CellOf(image.Slice(PatternsAt + number * PatternSize + r * RowSize + c * CellSize, CellSize)) : TrackerCell.Empty;
        }
        return p;
    }

    private static int PatternFor(ReadOnlySpan<byte> image, ReadOnlySpan<byte> block, int channel)
    {
        var place = R16(block, MPlace) - 1;
        if (place < 0 || place >= MaxPositions || (R16(image, HFlags) & FlagChannelOrder) == 0 || image.Length < Size) return R16(block, MPattern);
        var own = R16(image, OwnAt + (place * Channels + channel) * 2) - 1;
        return own >= 0 && own < Math.Min(R16(image, HPatterns), MaxPatterns) ? own : R16(block, MPattern);
    }

    private static TrackerInstrument? KitOf(List<TrackerInstrument> all, string name) => all.Find(i => i.Kit is not null && Named(i, name)) ?? Instrument(Library(name));

    // The line there is in the pattern (the cursor's channel first), or a channel for a new one; the 303 as the song has it
    private static int ReadLine(Span<byte> block, TrackerCell[,] p, int channels, List<TrackerInstrument> all)
    {
        var acid = AcidNumber(all, block);
        W16(block, MInst, acid);
        Show(block, acid > 0 ? all[acid - 1] : Instrument(Library(Acid))!);
        var cursor = S16(block, MChannel);
        var line = LineOf(block);
        var at = acid == 0 ? -1 : Enumerable.Range(0, channels).OrderBy(c => c == cursor ? 0 : 1)
            .Where(c => OnlyOf(p, c, n => n == acid) && line.Read(RowsOf(p, c))).Append(-1).First();
        W16(block, MHomePattern, at >= 0 ? R16(block, MPattern) : -1);
        W16(block, MHomeChannel, at);
        if (at >= 0)
        {
            W16(block, MChannel, at);
            PutLine(block, line, There);
            return 1;
        }
        var drums = S16(block, MOther) is >= 0 and var other ? other : DrumsAt(p, channels, all);
        W16(block, MChannel, FreeAt(p, channels, 1, cursor, drums < 0 ? [] : Enumerable.Range(drums, DrumGrooves.Lanes)));
        return 0;
    }

    // The drums there are, or four channels for new ones
    private static int ReadDrums(Span<byte> block, TrackerCell[,] p, int channels, List<TrackerInstrument> all)
    {
        var (cursor, other) = (S16(block, MChannel), S16(block, MOther));
        var at = DrumsAt(p, channels, all);
        if (at >= 0 && other >= at && other < at + DrumGrooves.Lanes) at = -1;
        W16(block, MHomePattern, at >= 0 ? R16(block, MPattern) : -1);
        W16(block, MHomeChannel, at);
        if (at < 0)
        {
            W16(block, MChannel, FreeAt(p, channels, DrumGrooves.Lanes, cursor, other < 0 ? [] : [other]));
            return 0;
        }
        W16(block, MChannel, at);
        var strokes = new List<(int, string, int)>();
        string? kit = null;
        var late = 0;
        for (var c = at; c < at + DrumGrooves.Lanes; c++)
            for (var r = 0; r < p.GetLength(0); r++)
            {
                var cell = p[r, c];
                if (cell.Note < Kits.FirstNote || cell.Instrument < 1 || cell.Instrument > all.Count || all[cell.Instrument - 1] is not { Kit: { } pads } inst || cell.Note - Kits.FirstNote >= pads.Count) continue;
                kit ??= Cut(inst.Name, GKitSize);
                strokes.Add((r, pads[cell.Note - Kits.FirstNote].Short, cell.Volume == TrackerCell.NoVolume ? 64 : cell.Volume));
                if (cell is { Effect: 'E', Param: > 0xD0 and < 0xE0 }) late = cell.Param - 0xD0;
            }
        if (kit is null || DrumPattern.Read(strokes, There, kit) is not { } read) return 0;
        read.Swing = Math.Min(late, 2);
        read.Bpm = Math.Clamp(R16(block, GBpm) is 0 ? 125 : R16(block, GBpm), 32, 255);
        PutGroove(block, read);
        foreach (var at_ in new[] { GLife, GFill, GEach, GTempo }) W16(block, at_, 0);        // (nothing made of it that is not there)
        return 1;
    }

    // Whether the pattern has it as it is in the block
    private static bool IsIn(ReadOnlySpan<byte> block, TrackerCell[,] p, int channels, List<TrackerInstrument> all, int speed)
    {
        var channel = S16(block, MChannel);
        if (channel < 0) return false;
        if (R16(block, MKind) == 0)
        {
            var acid = AcidNumber(all, block);
            if (channel >= channels || acid == 0 || !OnlyOf(p, channel, n => n == acid)) return false;
            var line = LineOf(block);
            return RowsOf(p, channel).Select((there, r) => (there, line.Cell(r))).All(x => x.there == (x.Item2.Note, x.Item2.Effects.Contains('X'), x.Item2.Effects.Contains('Z')));
        }
        var kit = TextAt(block.Slice(GKit, GKitSize));
        var at = all.FindIndex(i => i.Kit is not null && Named(i, kit));
        if (channel + DrumGrooves.Lanes > channels || at < 0) return false;
        var as_ = (TrackerCell[,])p.Clone();
        Write(as_, block, at + 1, all[at], speed);
        for (var c = channel; c < channel + DrumGrooves.Lanes; c++)
            for (var r = 0; r < p.GetLength(0); r++)
                if (p[r, c] != as_[r, c]) return false;
        return true;
    }

    // It is put in the image: its instrument, its channels, its notes
    private static int Write(Span<byte> room, Span<byte> block, JsonObject rest, List<TrackerInstrument> all, TrackerCell[,] p, int channels, int speed)
    {
        var (line, channel, number) = (R16(block, MKind) == 0, S16(block, MChannel), R16(block, MPattern));
        if (!Fits(block, p, channels, all, channel)) return MakeTaken;
        var name = TextAt(block.Slice(GKit, GKitSize));
        var at = line ? AcidNumber(all, block) : all.FindIndex(i => i.Kit is not null && Named(i, name)) + 1;
        if (at == 0)                                                    // (the library's, as the knobs have it, last in the song)
        {
            if (Library(line ? Acid : name) is not { } json || all.Count >= MaxInstruments) return MakeBad;
            var (inst, node) = (Instrument(json)!, (JsonObject)JsonNode.Parse(json, documentOptions: DocumentOptions)!);
            if (line) foreach (var (property, v) in Turn(block, inst)) Put(node, property, v);
            if (Get(rest, "Instruments") is not JsonArray list) Put(rest, "Instruments", list = []);
            list.Add((JsonNode)node);
            all.Add(inst);
            at = all.Count;
            SetRest(room, rest);
        }
        var was = (TrackerCell[,])p.Clone();
        if (line) Write(p, block, at);
        else Write(p, block, at, all[at - 1], speed);
        for (var c = 0; c < Channels; c++)
        {
            var into = PatternFor(room, block, c);
            for (var r = 0; r < Math.Min(p.GetLength(0), Math.Clamp(R16(room, RowsAt + into * 2), 1, MaxRows)); r++)
                if (p[r, c] != was[r, c]) PutCell(room.Slice(PatternsAt + into * PatternSize + r * RowSize + c * CellSize, CellSize), p[r, c]);
        }
        W16(room, HChannels, Math.Max(channels, channel + (line ? 1 : DrumGrooves.Lanes)));
        if (!line && R16(block, GTempo) != 0) W16(room, HTempo, TempoOf(block, speed));
        W16(block, MInst, at);
        W16(block, MHomePattern, number);
        W16(block, MHomeChannel, channel);
        return 0;
    }

    // It is kept under its name, or one like it, among one's own → its place in the list
    private static int Keep(Span<byte> block, bool line, string? kept, KeptFile<NamedLine> lines, KeptFile<DrumPattern> grooves)
    {
        if (kept is null) return MakeIo;
        var own = line ? lines.Load().Select(l => l.Name).ToList() : grooves.Load().Select(g => g.Name).ToList();
        List<string> ready = line ? [.. NamedLine.All.Select(l => l.Name)] : [.. DrumGrooves.All.Select(g => g.Name)];
        var name = TextAt(block.Slice(MName, MakeName)).Trim();
        if (name is "" or ByChance or There)
        {
            var plain = line ? "My Line" : "My Groove";
            name = plain;
            for (var k = 2; own.Contains(name); k++) name = $"{plain} {k}";
        }
        while (ready.Contains(name)) name = Cut($"My {name}", MakeName);         // (never the name of a ready-made one)
        if (!own.Contains(name) && own.Count + ready.Count >= MakeNames) return MakeIo;
        Text(block.Slice(MName, MakeName), name);
        if (line)
        {
            lines.Keep(NamedLine.Of(LineOf(block), name));
            return ready.Count + lines.Load().FindIndex(l => l.Name == name);
        }
        var p = GrooveOf(block);
        p.Name = name;
        grooves.Keep(p);
        for (var r = 0; r < p.Rows.Count; r++) W16(block, GRow + r * GRowSize + GShifted, 0);
        return ready.Count + grooves.Load().FindIndex(g => g.Name == name);
    }
}
