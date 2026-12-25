namespace Nova68.Music;

/// <summary>A drum pattern ready to be written: its name, the drum machine it is most at home on (a kit of the library),
/// its tempo in beats a minute, how much it swings (0–2 ticks), and its bar or two of sixteenths, a voice each: X strong,
/// x as usual, o soft, a dot nothing.</summary>
public sealed record DrumGroove(string Name, string Kit, int Bpm, int Swing, params (string Voice, string Steps)[] Voices)
{
    public int Steps => Voices.Max(v => v.Steps.Length);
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

    /// <summary>
    /// The groove over <paramref name="rows"/> rows, for a kit whose sounds have the short names <paramref name="kit"/>.
    /// </summary>
    /// <param name="life">How much the bars after the first differ from it, 0–100: a soft stroke more, a hat less.</param>
    /// <param name="fill">Whether the last half bar is a fill.</param>
    /// <param name="swing">How many ticks late every other sixteenth is.</param>
    /// <param name="seed">What the life and the fill are chosen by: the same seed the same groove.</param>
    public static List<DrumHit> Write(DrumGroove groove, int rows, IReadOnlyList<string> kit, int life, bool fill, int swing, int seed)
    {
        var random = new Random(seed);
        var strokes = new SortedDictionary<int, List<(string Voice, int Volume)>>();
        void Strike(int row, string voice, char c)
        {
            var volume = c switch { 'X' => 64, 'x' => 48, 'o' => 26, _ => 0 };
            if (volume == 0 || row >= rows) return;
            if (!strokes.TryGetValue(row, out var there)) strokes[row] = there = [];
            there.RemoveAll(s => s.Voice == voice);
            there.Add((voice, volume));
        }

        var filled = fill && rows >= 16 ? rows - 8 : rows;
        foreach (var (voice, steps) in groove.Voices)
            for (var row = 0; row < filled; row++)
            {
                var c = steps[row % steps.Length];
                if (row >= 16 && random.Next(100) * 100 < life * 14)
                    c = (voice, c) switch
                    {
                        ("CH" or "SH", '.') => 'o', ("CH" or "SH", 'o') => '.', ("CH" or "SH", 'x') => 'o',
                        ("SD" or "RS" or "HC" or "CB", '.') when row % 4 != 0 && random.Next(3) == 0 => 'o',
                        ("BD", '.') when row % 2 == 1 && random.Next(3) == 0 => 'o',
                        _ => c,
                    };
                Strike(row, voice, c);
            }
        if (filled < rows)
            foreach (var (voice, steps) in Fills[random.Next(Fills.Length)])
                for (var i = 0; i < steps.Length; i++) Strike(filled + i, voice, steps[i]);
        // (a groove of four to the bar keeps its kick through the fill)
        if (filled < rows && groove.Voices.FirstOrDefault(v => v.Voice == "BD").Steps is { } kick)
            for (var row = filled; row < rows; row += 4)
                if (kick[row % kick.Length] == 'X') Strike(row, "BD", 'X');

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
