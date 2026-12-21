namespace Nova68.Editor.Music;

/// <summary>
/// Samples as a drum kit's sounds: WAV files dropped on its pads or chosen for them, or a folder of them made a kit
/// (a sample library's, such as Native Instruments' Maschine and expansion libraries, whose drums are WAV files in
/// folders by kind). <see cref="Arrange"/> puts each on the pad its name says, as General MIDI lays the drums out (a
/// kick on pad 1, a snare on 3, a closed hat on 7, an open one on 11 …), the rest on the pads left. A sample is used
/// where it is until the song is saved; then <see cref="Collect"/> copies those from elsewhere beside the song, so the
/// song takes its sounds with it.
/// </summary>
public static class KitSamples
{
    public const string Extension = ".wav";

    // The kinds of drum a name says, the pads General MIDI gives them (the first free of them taken) and the short
    // names of those pads
    private static readonly (string[] Words, int[] Pads, string[] Shorts)[] Kinds =
    [
        (["kick", "bassdrum", "bass drum", "bd"], [0], ["BD"]),
        (["rim", "stick"], [1], ["RS"]),
        (["clap", "cp"], [3], ["CP"]),
        (["snare", "sd"], [2, 4], ["SD", "S2"]),
        (["open", "oh", "ohh"], [10], ["OH"]),
        (["pedal", "ph"], [8], ["PH"]),
        (["hat", "hh", "hihat", "chh", "ch"], [6, 8, 10], ["CH", "C2", "C3"]),
        (["crash", "cymbal", "cy", "splash", "china"], [13], ["CY"]),
        (["ride", "rd"], [15], ["RD"]),
        (["tom", "floor"], [5, 7, 9, 11, 12, 14], ["T1", "T2", "T3", "T4", "T5", "T6"]),
    ];

    // How low a tom is by its name, so toms go on GM's tom pads low to high: a floor tom, a low, a mid, a high one
    private static int TomRank(string path)
    {
        var words = Words(Path.GetFileNameWithoutExtension(path));
        bool Has(params string[] w) => words.Any(x => w.Any(x.Contains));
        return Has("floor") ? 0 : Has("low", "lo") ? 1 : Has("mid") ? 2 : Has("high", "hi") ? 3 : 2;
    }

    private static bool IsTom(string path) => Words(Path.GetFileNameWithoutExtension(path)).Any(w => w.Contains("tom"))
                                              || Words(Path.GetFileName(Path.GetDirectoryName(path) ?? "")).Any(w => w.Contains("tom"));

    /// <summary>The pad (0 – 15) a sample's name (and its folder's) asks for among those not taken, and its short name;
    /// (−1, …) when it says no drum the layout has a place for, or its places are taken.</summary>
    public static (int Pad, string Short) PadFor(string path, ISet<int> taken)
    {
        var name = Words(Path.GetFileNameWithoutExtension(path));
        var folder = Words(Path.GetFileName(Path.GetDirectoryName(path) ?? ""));
        foreach (var words in new[] { name, folder })
            foreach (var (kind, pads, shorts) in Kinds)
                if (kind.Any(k => words.Contains(k) || (k.Length > 2 && words.Any(w => w.Contains(k)))))
                {
                    var at = Array.FindIndex(pads, p => !taken.Contains(p));
                    return at < 0 ? (-1, ShortOf(path)) : (pads[at], shorts[at]);
                }
        return (-1, ShortOf(path));
    }

    /// <summary>Up to 16 samples on pads: each on the pad its name says (in the order given, the first of a kind
    /// first), the rest on the pads left from the first on; more than 16: the first that fit.</summary>
    public static List<(int Pad, string File, string Short)> Arrange(IEnumerable<string> files)
    {
        var taken = new HashSet<int>();
        var placed = new List<(int Pad, string File, string Short)>();
        var rest = new List<(string File, string Short)>();
        // (the toms low to high, so the floor tom gets GM's lowest tom pad; the rest in the order given)
        var list = files.ToList();
        var toms = list.Where(IsTom).OrderBy(TomRank).ToList();
        var t = 0;
        var ordered = list.Select(f => IsTom(f) ? toms[t++] : f).ToList();
        foreach (var file in ordered)
        {
            var (pad, shortName) = PadFor(file, taken);
            if (pad >= 0)
            {
                taken.Add(pad);
                placed.Add((pad, file, shortName));
            }
            else rest.Add((file, shortName));
        }
        foreach (var (file, shortName) in rest)
        {
            var pad = Enumerable.Range(0, Nova68.Music.Kits.MaxSounds).FirstOrDefault(p => !taken.Contains(p), -1);
            if (pad < 0) break;
            taken.Add(pad);
            placed.Add((pad, file, shortName));
        }
        return placed.OrderBy(p => p.Pad).ToList();
    }

    /// <summary>A kit's sound of a sample: named after the file, played as it was recorded (at C-4, its note C-4), once
    /// through, loud enough to sit beside the synth's drums; a hi-hat in choke group 1, so the closed one cuts the open.</summary>
    public static TrackerKitSound Sound(string path, string shortName)
    {
        var name = Name(path);
        return new TrackerKitSound
        {
            Name = name, Short = shortName, Note = 60,
            Sound = new TrackerInstrument
            {
                Name = name, Wave = "Sample", Sample = path, SampleNote = 60, Volume = 0.5,
                Attack = 0, Decay = 0, Sustain = 100, Release = 250, Choke = IsHat(shortName) ? 1 : 0,
            },
        };
    }

    // The short names Kinds gives the hi-hats
    private static bool IsHat(string shortName) => shortName is "CH" or "C2" or "C3" or "PH" or "OH";

    /// <summary>The WAV files of a folder and its folders (a library's kind of drum a folder each), A – Z by folder then
    /// name, at most <paramref name="most"/>.</summary>
    public static List<string> FilesIn(string folder, int most = 4000) =>
        Directory.EnumerateFiles(folder, "*", new EnumerationOptions { RecurseSubdirectories = true, IgnoreInaccessible = true, MaxRecursionDepth = 4 })
            .Where(f => Path.GetExtension(f).Equals(Extension, StringComparison.OrdinalIgnoreCase))
            .Take(most)
            .OrderBy(f => Path.GetDirectoryName(f), StringComparer.OrdinalIgnoreCase)
            .ThenBy(f => Path.GetFileName(f), StringComparer.OrdinalIgnoreCase)
            .ToList();

    /// <summary>
    /// Before a song is saved at <paramref name="songPath"/>: the samples its instruments (and its kits' sounds) take
    /// from elsewhere (a full path outside its folder) copied into Samples/&lt;instrument&gt;/ beside it, and named so
    /// there, so the song has them wherever it goes. → how many were copied.
    /// </summary>
    public static int Collect(TrackerSong song, string songPath)
    {
        var folder = Path.GetDirectoryName(Path.GetFullPath(songPath))!;
        var copied = 0;
        foreach (var inst in song.Instruments)
        {
            var group = SafeName(inst.Name is { Length: > 0 } n ? n : "Instrument");
            IEnumerable<TrackerInstrument> sounds = inst.Kit is { } kit ? kit.Select(s => s.Sound).Prepend(inst) : [inst];
            foreach (var sound in sounds)
            {
                if (sound.Sample is not { Length: > 0 } sample || !Path.IsPathRooted(sample)) continue;
                var from = Path.GetFullPath(sample);
                if (from.StartsWith(folder + Path.DirectorySeparatorChar, StringComparison.Ordinal))
                {
                    sound.Sample = Path.GetRelativePath(folder, from).Replace('\\', '/');   // (in its folder already)
                    continue;
                }
                if (!File.Exists(from)) continue;
                var relative = $"Samples/{group}/{Path.GetFileName(from)}";
                var to = Path.Combine(folder, relative);
                for (var i = 2; File.Exists(to) && !SameFile(from, to); i++)
                {
                    relative = $"Samples/{group}/{Path.GetFileNameWithoutExtension(from)} {i}{Path.GetExtension(from)}";
                    to = Path.Combine(folder, relative);
                }
                if (!File.Exists(to))
                {
                    Directory.CreateDirectory(Path.GetDirectoryName(to)!);
                    File.Copy(from, to);
                    copied++;
                }
                sound.Sample = relative;
            }
        }
        return copied;
    }

    private static bool SameFile(string a, string b) =>
        new FileInfo(a).Length == new FileInfo(b).Length && File.ReadAllBytes(a).AsSpan().SequenceEqual(File.ReadAllBytes(b));

    // A sample's name as a sound's: its file's, separators as spaces, a library's numbering and tempo left out
    public static string Name(string path)
    {
        var name = Path.GetFileNameWithoutExtension(path).Replace('_', ' ').Replace('-', ' ').Trim();
        while (name.Contains("  ")) name = name.Replace("  ", " ");
        return name.Length == 0 ? "Sample" : name;
    }

    // A short name from a sample's name: its first two letters (or the first letters of its first two words)
    private static string ShortOf(string path)
    {
        var words = Name(path).Split(' ', StringSplitOptions.RemoveEmptyEntries).Where(w => char.IsLetter(w[0])).ToList();
        var s = words.Count >= 2 ? $"{words[0][0]}{words[1][0]}" : words.Count == 1 ? words[0][..Math.Min(2, words[0].Length)] : "SM";
        return s.ToUpperInvariant();
    }

    private static List<string> Words(string text) =>
        System.Text.RegularExpressions.Regex.Split(text.ToLowerInvariant(), "[^a-z]+").Where(w => w.Length > 0).ToList();

    private static string SafeName(string name)
    {
        foreach (var c in Path.GetInvalidFileNameChars()) name = name.Replace(c, '_');
        return name.Trim().Length == 0 ? "Instrument" : name.Trim();
    }
}
