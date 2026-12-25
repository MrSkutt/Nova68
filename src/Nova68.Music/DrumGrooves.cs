namespace Nova68.Music;

/// <summary>A drum pattern ready to be written: its name, the drum machine it is most at home on (a kit of the library),
/// its tempo in beats a minute, how much it swings (0–2 ticks), and its bar or two of sixteenths, a voice each: X strong,
/// x as usual, o soft, a dot nothing.</summary>
public sealed record DrumGroove(string Name, string Kit, int Bpm, int Swing, params (string Voice, string Steps)[] Voices)
{
    public int Steps => Voices.Max(v => v.Steps.Length);
}

/// <summary>A drum of a <see cref="DrumPattern"/>: its voice (a kit's short name) and how loud each step is, 0 (nothing) – 64.</summary>
public sealed class DrumRow
{
    public string Voice { get; set; } = "";
    public int[] Volumes { get; set; } = [];

    /// <summary>How many steps later than it was made (<see cref="DrumPattern.Shift"/>), and whether the volumes made by chance are for it too.</summary>
    [System.Text.Json.Serialization.JsonIgnore] public int Shifted { get; set; }
    [System.Text.Json.Serialization.JsonIgnore] public bool Chosen { get; set; } = true;
}

/// <summary>
/// A groove to change: its drums struck or not, each as loud as one wants, by hand or by chance, and moved some sixteenths. It
/// is made of a ready one (<see cref="Of"/>), which stays as it is.
/// </summary>
public sealed class DrumPattern
{
    public const int MostRows = 10;
    public string Name { get; set; } = "";
    public string Kit { get; set; } = "909 Style";
    public int Bpm { get; set; } = 125;
    public int Swing { get; set; }
    public List<DrumRow> Rows { get; set; } = [];

    /// <summary>How many steps before it comes round, 16 or 32. Made longer, what there is comes again in the new ones.</summary>
    [System.Text.Json.Serialization.JsonIgnore]
    public int Steps
    {
        get => Rows.Count == 0 ? 16 : Rows[0].Volumes.Length;
        set { foreach (var r in Rows) r.Volumes = [.. Enumerable.Range(0, value).Select(i => r.Volumes[i % r.Volumes.Length])]; }
    }

    public static DrumPattern Of(DrumGroove g) => new()
    {
        Name = g.Name, Kit = g.Kit, Bpm = g.Bpm, Swing = g.Swing,
        Rows = [.. g.Voices.Select(v => new DrumRow { Voice = v.Voice, Volumes = [.. Enumerable.Range(0, g.Steps).Select(i => DrumGrooves.VolumeOf(v.Steps[i % v.Steps.Length]))] })],
    };

    public DrumPattern Copy() => new()
    {
        Name = Name, Kit = Kit, Bpm = Bpm, Swing = Swing,
        Rows = [.. Rows.Select(r => new DrumRow { Voice = r.Voice, Volumes = [.. r.Volumes], Shifted = r.Shifted, Chosen = r.Chosen })],
    };

    /// <summary>All of it so many sixteenths later (or earlier), round its end; or one drum only.</summary>
    public void Shift(int by, DrumRow? only = null)
    {
        foreach (var r in Rows)
        {
            if (only is not null && r != only) continue;
            var n = r.Volumes.Length;
            r.Volumes = [.. Enumerable.Range(0, n).Select(i => r.Volumes[((i - by) % n + n) % n])];
            r.Shifted = ((r.Shifted + by) % n + n) % n;
        }
    }

    /// <summary>Each stroke of the drums chosen as loud as chance has it, from <paramref name="least"/> to <paramref name="most"/>.</summary>
    public void RandomVolumes(int least, int most, Random random)
    {
        foreach (var r in Rows.Where(r => r.Chosen))
            for (var i = 0; i < r.Volumes.Length; i++)
                if (r.Volumes[i] > 0) r.Volumes[i] = DrumGrooves.Between(least, most, random);
    }

    /// <summary>A drum more, silent as yet; null if it is there already or there is no room.</summary>
    public DrumRow? Add(string voice)
    {
        if (Rows.Count >= MostRows || Rows.Any(r => r.Voice == voice)) return null;
        var row = new DrumRow { Voice = voice, Volumes = new int[Steps] };
        Rows.Add(row);
        return row;
    }

    public bool SameAs(DrumPattern o) => Kit == o.Kit && Rows.Count == o.Rows.Count
        && Rows.Zip(o.Rows).All(p => p.First.Voice == p.Second.Voice && p.First.Volumes.SequenceEqual(p.Second.Volumes));

    /// <summary>What is in a pattern already (each stroke's row, voice and volume), as a groove: of 16 steps if its first two bars are
    /// the same, else of 32. Null if there is nothing.</summary>
    public static DrumPattern? Read(IEnumerable<(int Row, string Voice, int Volume)> strokes, string name, string kit)
    {
        var all = strokes.Where(s => s.Row < 32 && s.Volume > 0).ToList();
        if (all.Count == 0) return null;
        var p = new DrumPattern { Name = name, Kit = kit };
        foreach (var of in all.GroupBy(s => s.Voice).OrderBy(g => DrumGrooves.PlaceOf(g.Key)).Take(MostRows))
        {
            var row = new DrumRow { Voice = of.Key, Volumes = new int[32] };
            foreach (var s in of) row.Volumes[s.Row] = Math.Min(64, s.Volume);
            p.Rows.Add(row);
        }
        if (p.Rows.All(r => r.Volumes.AsSpan(0, 16).SequenceEqual(r.Volumes.AsSpan(16)))) p.Steps = 16;
        return p;
    }
}

/// <summary>A drum struck: the row, which of the groove's channels (from 0), the sound's place in the kit, its volume
/// (0–64) and how many ticks late it is (swing).</summary>
public readonly record struct DrumHit(int Row, int Lane, int Pad, int Volume, int Late);

/// <summary>
/// Drum patterns for the tracker (its Drum Groove), as they are played in many a song of their kind, and how they are
/// written: over a pattern's rows, with a little life in the bars after the first, a fill in the last, and in as few
/// channels as they need. The voices are the kits' short names; a kit that lacks one plays the nearest it has.
/// </summary>
public static class DrumGrooves
{
    /// <summary>The most channels a groove is written in.</summary>
    public const int Lanes = 4;

    public static readonly DrumGroove[] All =
    [
        new("House", "909 Style", 124, 0, ("BD", "X...X...X...X..."), ("CP", "....X.......X..."), ("OH", "..x...x...x...x."), ("CH", "xo.oxo.oxo.oxo.o")),
        new("Acid House", "909 Style", 126, 0, ("BD", "X...X...X...X..."), ("CP", "....X.......X..o"), ("OH", "..X...X...X...X."), ("CH", "oo.ooo.ooo.ooo.o"), ("RS", "...x..x....x..x.")),
        new("Chicago Jack", "909 Style", 122, 1, ("BD", "X...X...X...X..o"), ("SD", "....X..o.o..X..o"), ("CH", "x.xxx.xxx.xxx.xx"), ("LT", "..........x..x..")),
        new("Deep House", "909 Style", 120, 1, ("BD", "X...X...X...X..."), ("RS", "....x..x.x..x..."), ("OH", "..x...x...x...x."), ("CH", "o..oo..oo..oo.oo"), ("RD", "x...............")),
        new("Techno", "909 Style", 134, 0, ("BD", "X...X...X...X..."), ("CP", "............x..."), ("OH", "..X...X...X...X."), ("CH", "xx.xxx.xxx.xxx.x")),
        new("Detroit", "909 Style", 128, 0, ("BD", "X...X...X...X..."), ("CP", "....x.......x..."), ("RD", "x.x.x.x.x.x.x.x."), ("RS", "...x...x..x....x"), ("OH", "..............x.")),
        new("Hard Techno", "909 Style", 145, 0, ("BD", "X..oX..oX..oX.oo"), ("CP", "....X.......X..."), ("RD", "..x...x...x...x."), ("CH", "xxxxxxxxxxxxxxxx")),
        new("Trance", "909 Style", 138, 0, ("BD", "X...X...X...X..."), ("CP", "....X.......X..."), ("OH", "..X...X...X...X."), ("CH", "oo.ooo.ooo.ooo.o")),
        new("Electro", "808 Style", 125, 0, ("BD", "X.....X...X....."), ("SD", "....X.......X..."), ("CH", "x.xxx.xxx.xxx.xx"), ("CB", "..x..x....x..x..")),
        new("Miami Bass", "808 Style", 128, 0, ("BD", "X..x..X.....x...X..x..X...x....."), ("CP", "....X.......X......X....X...X..."), ("CH", "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"), ("CB", "................x.xx.x..x.x.x...")),
        new("Hip-Hop 808", "808 Style", 92, 1, ("BD", "X..x...x..X....."), ("SD", "....X.......X..."), ("CH", "x.x.x.x.x.x.x.xo"), ("OH", "..............x.")),
        new("Trap", "808 Style", 140, 0, ("BD", "X......x..X.........X.....x....."), ("CP", "........X...............X......."), ("CH", "x.x.x.xxx.x.xxxxx.x.xxx.x.xxxoxo"), ("OH", "..............................x.")),
        new("Slow Jam", "808 Style", 72, 0, ("BD", "X..x......X..x.."), ("CP", "....X.......X..."), ("CH", "xoxoxoxoxoxoxoxo"), ("RS", ".......x..x....."), ("MC", "......x........x")),
        new("Freestyle", "808 Style", 116, 0, ("BD", "X..X..X...X....."), ("SD", "....X.......X..x"), ("CH", "x.xxx.xxx.xxx.xx"), ("HC", ".x...x...x...x.."), ("LC", "...x.......x....")),
        new("Dembow", "808 Style", 94, 0, ("BD", "X...X...X...X..."), ("SD", "...X..X....X..X."), ("CH", "x.x.x.x.x.x.x.x.")),
        new("Bossa Nova", "Analog", 130, 0, ("BD", "X..xX..xX..xX..x"), ("RS", "x..x..x...x..x.."), ("SH", "xoxoxoxoxoxoxoxo")),
        new("Samba", "Analog", 104, 0, ("BD", "o..xX..xo..xX..x"), ("SD", "x.xx.x.xx.xx.x.x"), ("SH", "xooxxooxxooxxoox"), ("CB", "x.x.xx.x.xx.x.x.")),
        new("Cha-Cha", "Analog", 118, 0, ("BD", "X.......X......."), ("CB", "x...x...x...x..."), ("GU", "x...xx..x...xx.."), ("HC", "....x.......x.xx"), ("LC", "..............xx")),
        new("Disco", "909 Style", 118, 0, ("BD", "X...X...X...X..."), ("SD", "....X.......X..."), ("OH", "..X...X...X...X."), ("CH", "xx..xx..xx..xx..")),
        new("Funk", "909 Style", 102, 1, ("BD", "X.x....x..x..x.."), ("SD", "....X..o.o..X..o"), ("CH", "xxxxxxx.xxxxxxxx"), ("OH", ".......x........")),
        new("Breakbeat", "909 Style", 132, 0, ("BD", "X.X.......XX...."), ("SD", "....X..o.o..X..o"), ("CH", "x.x.x.x.x.x.x.x.")),
        new("Drum 'n' Bass", "909 Style", 174, 0, ("BD", "X.........X.....X.........X..x.."), ("SD", "....X..o....X..o....X..o.o..X..."), ("CH", "x.x.x.x.x.x.x.xxx.x.x.x.x.x.x.x.")),
        new("Jungle", "909 Style", 164, 0, ("BD", "X.X.......XX....X.X.......X....."), ("SD", "....X..x.x..X..x....X..x.x....X."), ("CH", "x.x.x.x.x.x.x.x.x.x.x.x.x.x.x..."), ("CY", "..............................x.")),
        new("UK Garage", "909 Style", 132, 2, ("BD", "X.........X..x.."), ("CP", "....X.......X..."), ("CH", "..xo.xxo..xo.xx."), ("OH", "........x.......")),
        new("Boom Bap", "909 Style", 90, 2, ("BD", "X......x.xX....."), ("SD", "....X.......X..."), ("CH", "x.x.x.x.x.x.x.x.")),
        new("Rock", "909 Style", 120, 0, ("BD", "X.....x.X.x....."), ("SD", "....X.......X..."), ("CH", "X.x.X.x.X.x.X.x.")),
        new("Motorik", "909 Style", 150, 0, ("BD", "X.x...x.X.x...x."), ("SD", "....X.......X..."), ("CH", "x.x.x.x.x.x.x.x.")),
        new("Synthwave", "909 Style", 100, 0, ("BD", "X.......X......."), ("SD", "....X.......X..."), ("CH", "x.xxx.xxx.xxx.xx"), ("LT", "..............x."), ("MT", ".............x..")),
        new("One Drop", "909 Style", 144, 1, ("BD", "........X......."), ("RS", "........X..x...."), ("CH", "x.x.x.x.x.x.x.xx")),
        new("Game", "Chip", 140, 0, ("BD", "X..x..X.X..x...."), ("SD", "....X.......X.xx"), ("CH", "x.x.x.x.x.x.x.x.")),
    ];

    // What plays a voice in a kit that lacks it, the nearest first
    private static readonly Dictionary<string, string[]> StandIns = new()
    {
        ["CP"] = ["SD", "BR", "NS"], ["SD"] = ["CP"], ["OH"] = ["CH"], ["CH"] = ["PH", "TK"], ["RS"] = ["WB", "CL", "TK", "BL"],
        ["CB"] = ["WB", "BL", "RS"], ["RD"] = ["PH", "SH", "MA", "TK", "CY"], ["CY"] = ["RD", "OH"], ["SH"] = ["MA", "PH", "TK", "CH"],
        ["GU"] = ["MA", "SH", "PH", "TK", "CH"], ["LT"] = ["FT", "LB", "LC"], ["MT"] = ["LM", "LC", "HB", "LT"], ["HT"] = ["HM", "HB", "HC"],
        ["HC"] = ["HB", "HT", "HM"], ["MC"] = ["LC", "MT", "LB"], ["LC"] = ["LB", "LT"], ["BD"] = [],
    };

    // Where a voice goes if its channel is free: the kick by itself, the snares, the hats, the rest
    private static int LaneOf(string voice) => voice switch { "BD" => 0, "SD" or "CP" => 1, "CH" or "OH" or "RD" or "SH" => 2, _ => 3 };

    // Fills, the last half bar of a pattern (after its beginning, eight steps): a roll, down the toms, and a breath
    private static readonly (string Voice, string Steps)[][] Fills =
    [
        [("SD", "o.x.xxXX")], [("HT", "Xx......"), ("MT", "..Xx...."), ("LT", "....XxXx")],
        [("BD", "X.......") , ("OH", "..x....."), ("SD", "......xX")], [("SD", "x..x..X."), ("LT", ".x..x..X"), ("BD", "X..x..x.")],
    ];

    /// <summary>The place in a kit of the sound that plays <paramref name="voice"/>, or −1.</summary>
    public static int Pad(IReadOnlyList<string> kit, string voice)
    {
        foreach (var name in StandIns.TryGetValue(voice, out var others) ? others.Prepend(voice) : [voice])
            for (var i = 0; i < kit.Count; i++)
                if (kit[i].Equals(name, StringComparison.OrdinalIgnoreCase)) return i;
        return -1;
    }

    /// <summary>How loud a stroke is as a groove has it written: X, x and o.</summary>
    internal static int VolumeOf(char c) => c switch { 'X' => 64, 'x' => 48, 'o' => 26, _ => 0 };

    internal static int Between(int least, int most, Random random)
    {
        least = Math.Clamp(least, 1, 64);
        return random.Next(least, Math.Clamp(most, least, 64) + 1);
    }

    /// <summary>The voices a groove can have, and where among them one is (the kick first).</summary>
    public static readonly string[] Voices = ["BD", "SD", "CP", "RS", "CH", "OH", "RD", "CY", "LT", "MT", "HT", "CB", "LC", "MC", "HC", "SH", "GU"];

    internal static int PlaceOf(string voice) => Array.IndexOf(Voices, voice) is >= 0 and var i ? i : Voices.Length;

    /// <summary>A ready groove as it is (<see cref="Write(DrumPattern, int, IReadOnlyList{string}, int, bool, int, int, (int, int)?)"/>).</summary>
    public static List<DrumHit> Write(DrumGroove groove, int rows, IReadOnlyList<string> kit, int life, bool fill, int swing, int seed) =>
        Write(DrumPattern.Of(groove), rows, kit, life, fill, swing, seed);

    /// <summary>
    /// The groove over <paramref name="rows"/> rows, for a kit whose sounds have the short names <paramref name="kit"/>.
    /// </summary>
    /// <param name="life">How much the bars after the first differ from it, 0–100: a soft stroke more, a hat less.</param>
    /// <param name="fill">Whether the last half bar is a fill.</param>
    /// <param name="swing">How many ticks late every other sixteenth is.</param>
    /// <param name="seed">What the life and the fill are chosen by: the same seed the same groove.</param>
    /// <param name="each">Volumes for each time round of their own, by chance between these two, for the drums chosen.</param>
    public static List<DrumHit> Write(DrumPattern groove, int rows, IReadOnlyList<string> kit, int life, bool fill, int swing, int seed, (int Least, int Most)? each = null)
    {
        var random = new Random(seed);
        var chance = new Random(seed * 31 + 7);
        var strokes = new SortedDictionary<int, List<(string Voice, int Volume)>>();
        void Strike(int row, string voice, int volume)
        {
            if (volume == 0 || row >= rows) return;
            if (!strokes.TryGetValue(row, out var there)) strokes[row] = there = [];
            there.RemoveAll(s => s.Voice == voice);
            there.Add((voice, volume));
        }

        var filled = fill && rows >= 16 ? rows - 8 : rows;
        foreach (var drum in groove.Rows)
            for (var row = 0; row < filled; row++)
            {
                var (voice, volume) = (drum.Voice, drum.Volumes[row % drum.Volumes.Length]);
                if (each is { } v && drum.Chosen && volume > 0 && row >= drum.Volumes.Length) volume = Between(v.Least, v.Most, chance);
                if (row >= 16 && random.Next(100) * 100 < life * 14)
                    volume = (voice, volume) switch
                    {
                        ("CH" or "SH", 0) => 26, ("CH" or "SH", <= 32) => 0, ("CH" or "SH", <= 52) => 26,
                        ("SD" or "RS" or "HC" or "CB", 0) when row % 4 != 0 && random.Next(3) == 0 => 26,
                        ("BD", 0) when row % 2 == 1 && random.Next(3) == 0 => 26,
                        _ => volume,
                    };
                Strike(row, voice, volume);
            }
        if (filled < rows)
            foreach (var (voice, steps) in Fills[random.Next(Fills.Length)])
                for (var i = 0; i < steps.Length; i++) Strike(filled + i, voice, VolumeOf(steps[i]));
        // (a groove of four to the bar keeps its kick through the fill)
        if (filled < rows && groove.Rows.FirstOrDefault(r => r.Voice == "BD")?.Volumes is { } kick)
            for (var row = filled; row < rows; row += 4)
                if (kick[row % kick.Length] > 52) Strike(row, "BD", kick[row % kick.Length]);

        var hits = new List<DrumHit>();
        foreach (var (row, there) in strokes)
        {
            var taken = new bool[Lanes];
            var pads = new HashSet<int>();
            // A hat closed and open at once is the open one; the strongest first, each in its own channel or one that is free
            if (there.Any(s => s.Voice == "OH")) there.RemoveAll(s => s.Voice == "CH");
            foreach (var (voice, volume) in there.OrderBy(s => LaneOf(s.Voice) == 3 ? 1 : 0).ThenByDescending(s => s.Volume))
            {
                var pad = Pad(kit, voice);
                if (pad < 0 || !pads.Add(pad)) continue;
                var lane = LaneOf(voice);
                if (taken[lane]) lane = Array.LastIndexOf(taken, false);
                if (lane < 0) continue;
                taken[lane] = true;
                hits.Add(new DrumHit(row, lane, pad, volume, row % 2 == 1 ? swing : 0));
            }
        }
        return hits;
    }
}
