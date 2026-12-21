using System.Text;
using System.Text.RegularExpressions;

namespace Nova68.Editor.Music;

/// <summary>
/// A Maschine kit (a group, <c>.mxgrp</c>, as Native Instruments' Maschine and its expansions save them) read for its
/// pads: each one's name, pad 1 first, and the sample it plays, found in its library's Samples folder, or none (one
/// of Maschine's own drum synths, or a plug-in). The file is NI's own and not documented: a Boost archive in NI's
/// "hsin" container, whose numbers are each a byte of how many bytes it has and then those (0 a single 0). A pad's
/// name comes after the numbers of the objects it opens, one after another, and six small ones of the pad's (zero or
/// one byte each); that is how it is found, in both kinds of file the expansions have (Maschine 2's, and a later one
/// with five zeros). A kit whose pads are not all found gives its samples in their order.
/// </summary>
public static class MaschineKits
{
    public const string Extension = ".mxgrp";

    /// <summary>A pad of the kit: its name, and its sample's full path (null: no sample, or not found where its
    /// library is); <see cref="Synth"/> when it plays none (a drum synth of Maschine's or a plug-in).</summary>
    public sealed record Pad(string Name, string? Sample, bool Synth);

    private const string Int = @"(\x01[\x01-\xff]|\x02[\x00-\xff]{2}|\x03[\x00-\xff]{3})";

    // Maschine 2's: four objects' numbers, six small numbers of the pad's (the first pad: its class's version
    // between), two more objects', then the name's length (0: a pad with nothing on it)
    private static readonly Regex NameA = new(Int + Int + Int + Int +
        @"(?:\x00\x00\x00\x01\x01\x00\x00\x01\x01\x00|(?:\x00|\x01[\x00-\xff]){6}(?:\x01\x01\x00)?)" + Int + @"(?:\x00\x00)?" + Int +
        @"\x00(?:\x01([\x01-\x7f])|(\x00))", RegexOptions.CultureInvariant);

    // The later kind: three objects' numbers, five zeros, one more's, then the name's length
    private static readonly Regex NameB = new(Int + Int + Int + @"\x00{5}(?:\x01\x01\x00" + Int + @"\x00\x00|" + Int + @")(?:\x01([\x01-\x7f])|(\x00))",
        RegexOptions.CultureInvariant);

    private static readonly string[] Audio = [".wav", ".aif", ".aiff"];

    /// <summary>The kit's pads, pad 1 first: its 16 for a kit read whole (<paramref name="whole"/>), or its samples in
    /// their order if its pads could not all be found.</summary>
    public static List<Pad> Read(string path, out bool whole)
    {
        var data = File.ReadAllBytes(path);
        var text = Encoding.Latin1.GetString(data);                     // (a char a byte, for the patterns)
        var stem = Path.GetFileNameWithoutExtension(path);
        // (the later kind's empty pads only if its pads are not 16 without them: its numbers can look like one)
        var names = Names(data, text, NameA, stem, empty: true);
        if (names.Count == 0) names = Names(data, text, NameB, stem, empty: false);
        if (names.Count is > 0 and not DrumPads.Count && Names(data, text, NameB, stem, empty: true) is { Count: DrumPads.Count } withEmpty)
            names = withEmpty;
        var root = Path.GetDirectoryName(Path.GetFullPath(path))!;
        whole = names.Count == DrumPads.Count;
        if (whole)
            return names.Select((n, i) => Sound(n.Name, Samples(data, text, n.End, i + 1 < names.Count ? names[i + 1].Start : data.Length).FirstOrDefault(), root)).ToList();
        // not read whole: its samples, each a pad
        return Samples(data, text, 0, data.Length).Distinct().Take(Nova68.Music.Kits.MaxSounds)
            .Select(s => Sound(Path.GetFileNameWithoutExtension(s), s, root)).ToList();
    }

    private static Pad Sound(string name, string? sample, string root) =>
        sample is null ? new Pad(name, null, name.Length > 0) : new Pad(name, Find(sample, root), false);

    // The names, each where it starts (its object's numbers) and where it ends
    private static List<(string Name, int Start, int End)> Names(byte[] data, string text, Regex pattern, string stem, bool empty)
    {
        var found = new List<(string, int, int)>();
        foreach (Match m in pattern.Matches(text))
        {
            var groups = m.Groups.Cast<Group>().Skip(1).ToList();
            var numbers = groups.Where(g => g.Success && g.Length >= 2 && g.Value[0] is >= '\x01' and <= '\x03' && g.Length == g.Value[0] + 1)
                .Select(g => Number(g.Value)).ToList();
            if (numbers.Count < 3 || numbers.Zip(numbers.Skip(1)).Any(p => p.Second != p.First + 1)) continue;
            if (groups[^1].Success)
            {
                if (empty) found.Add(("", m.Index, m.Index + m.Length));  // a pad with nothing on it
                continue;
            }
            var length = groups[^2].Value[0];
            var end = m.Index + m.Length;
            if (end + length > data.Length) continue;
            string name;
            try { name = new UTF8Encoding(false, true).GetString(data, end, length).Trim(); }
            catch (DecoderFallbackException) { continue; }
            if (name.Length < 2 || name.Any(char.IsControl) || name == stem) continue;
            found.Add((name, m.Index, end + length));
        }
        return found;
    }

    private static int Number(string bytes)
    {
        var n = 0;
        for (var i = bytes.Length - 1; i >= 1; i--) n = n << 8 | bytes[i];
        return n;
    }

    // The samples' paths in its library between two places of the file: each Samples/… with its length before it (a
    // byte of how many bytes, then those: 01 n, or 02 lo hi for a long one)
    private static IEnumerable<string> Samples(byte[] data, string text, int from, int to)
    {
        for (var i = text.IndexOf("Samples/", from, StringComparison.Ordinal); i >= 0 && i < to;
             i = text.IndexOf("Samples/", i + 1, StringComparison.Ordinal))
        {
            int length;
            if (i >= 2 && data[i - 2] == 1 && data[i - 1] > 0) length = data[i - 1];
            else if (i >= 3 && data[i - 3] == 2) length = data[i - 2] | data[i - 1] << 8;
            else continue;
            if (i + length > data.Length) continue;
            string sample;
            try { sample = new UTF8Encoding(false, true).GetString(data, i, length); }
            catch (DecoderFallbackException) { continue; }
            if (Audio.Any(a => sample.EndsWith(a, StringComparison.OrdinalIgnoreCase))) yield return sample;
        }
    }

    // A sample's path in its library (Samples/…) as a file: in the kit's library (a folder above the kit with it),
    // or in a library beside it (a kit of one expansion may play another's); null if in neither
    private static string? Find(string sample, string kitFolder)
    {
        var relative = sample.Replace('/', Path.DirectorySeparatorChar);
        for (var dir = kitFolder; dir is not null; dir = Path.GetDirectoryName(dir))
        {
            var here = Path.Combine(dir, relative);
            if (File.Exists(here)) return here;
            if (Directory.Exists(Path.Combine(dir, "Samples")))
            {
                // the kit's library: else one beside it
                if (Path.GetDirectoryName(dir) is not { } libraries) return null;
                try
                {
                    return Directory.EnumerateDirectories(libraries).Select(d => Path.Combine(d, relative)).FirstOrDefault(File.Exists);
                }
                catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
            }
        }
        return null;
    }

    // ── The kit made of it ───────────────────────────────────────────

    /// <summary>The kit's sounds, pad 1 first: a pad's sample (named as the pad is, a hi-hat in choke group 1), or for
    /// one of Maschine's drum synths a sound of the same kind from <paramref name="standIns"/> (a ready kit: a kick
    /// for a kick, a clap for a clap …), else a silent pad of its name. → the sounds, and the pads that play a
    /// stand-in and those silent.</summary>
    public static (List<TrackerKitSound> Sounds, List<string> StandIns, List<string> Silent) Sounds(IReadOnlyList<Pad> pads,
        IReadOnlyList<TrackerKitSound>? standIns)
    {
        var sounds = new List<TrackerKitSound>();
        List<string> stood = [], silent = [];
        var used = new HashSet<string>();
        foreach (var pad in pads)
        {
            // its kind, as its name (or its sample's folder) says: its short name, a second of a short name numbered
            // (S2, O2, P2 …), a hi-hat in choke group 1
            var source = pad.Sample ?? $"{pad.Name}.wav";
            var (kindPad, kind) = KitSamples.PadFor(source, new HashSet<int>());
            var shortName = kind.Length > 0 ? kind : "SM";
            for (var n = 2; used.Contains(shortName) && n <= Nova68.Music.Kits.MaxSounds; n++) shortName = $"{(kind.Length > 0 ? kind : "S")[0]}{n}";
            if (pad.Name.Length > 0) used.Add(shortName);
            var hat = kindPad >= 0 && kind is "CH" or "OH" or "PH";
            if (pad.Sample is { } sample)
            {
                var sound = KitSamples.Sound(sample, shortName);
                sound.Name = sound.Sound.Name = pad.Name.Length > 0 ? pad.Name : sound.Name;
                sound.Sound.Choke = hat ? 1 : 0;
                sounds.Add(sound);
            }
            else if (pad.Synth && StandIn(pad.Name, kindPad >= 0 ? kind : "", standIns) is { } standIn)
            {
                standIn.Name = standIn.Sound.Name = pad.Name;
                standIn.Short = shortName;
                standIn.Sound.Choke = hat ? 1 : 0;
                sounds.Add(standIn);
                stood.Add(pad.Name);
            }
            else
            {
                sounds.Add(new TrackerKitSound
                {
                    Name = pad.Name, Short = pad.Name.Length > 0 ? shortName : "", Note = 60,
                    Sound = new TrackerInstrument { Name = pad.Name, Wave = "Sine", Volume = 0 },
                });
                if (pad.Name.Length > 0) silent.Add(pad.Name);
            }
        }
        // the empty pads after the last that has something are left off
        while (sounds.Count > 1 && sounds[^1].Name.Length == 0) sounds.RemoveAt(sounds.Count - 1);
        return (sounds, stood, silent);
    }

    // A ready kit's sound of the kind a drum synth's pad is (its short name, or words of its name), copied
    private static TrackerKitSound? StandIn(string name, string shortName, IReadOnlyList<TrackerKitSound>? kit)
    {
        if (kit is null) return null;
        var lower = name.ToLowerInvariant();
        string? want = shortName switch
        {
            "BD" or "SD" or "CP" or "RS" or "CH" or "OH" or "CY" or "RD" => shortName,
            "PH" => "CH",
            ['T', _] => lower.Contains("low") || lower.Contains("floor") ? "LT" : lower.Contains("high") || lower.Contains("hi ") ? "HT" : "MT",
            _ => lower.Contains("snap") ? "CP"
               : lower.Contains("shaker") || lower.Contains("maraca") ? "MA"
               : lower.Contains("cowbell") ? "CB"
               : lower.Contains("conga") || lower.Contains("bongo") || lower.Contains("perc") ? "HC"
               : lower.Contains("clave") || lower.Contains("block") ? "CL"
               : null,
        };
        var found = kit.FirstOrDefault(s => s.Short == want) ?? (want == "MA" ? kit.FirstOrDefault(s => s.Short == "CH") : null);
        if (found is null) return null;
        return new TrackerKitSound { Name = found.Name, Short = found.Short, Note = found.Note, Sound = InstrumentLibrary.Copy(found.Sound) };
    }
}
