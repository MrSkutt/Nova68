using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;

namespace Nova68.Editor.Music;

// The tracker's instrument library: Sound/Instruments/<Category>/<Name>.amosinst, one instrument per
// file as JSON (the same as in a song). The folders are the categories; a new folder is a new one.
// The ready-made instruments are written by Tools/build_instruments.py (AMOS Like Basic's), the kits by
// tools/assets/instruments/make_kits.py.
public static class InstrumentLibrary
{
    public const string Extension = ".amosinst";

    // The categories in the order a synth lists them; others (your own) come after, A – Z
    private static readonly string[] Order =
        { "Bass", "Lead", "Pad", "Keys", "Pluck", "Brass & Strings", "Chip", "Kits", "Drums", "Percussion", "Samples", "FX" };

    private static readonly JsonSerializerOptions Json = new()
    {
        WriteIndented = true,
        PropertyNameCaseInsensitive = true,
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
        Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping
    };

    // The library: the ready-made instruments beside the editor (Assets/Instruments, from AMOS Like
    // Basic), and your own, saved in Nova 68's folder of the user's application data
    public static string Folder => Path.Combine(AppContext.BaseDirectory, "Assets", "Instruments");

    public static string OwnFolder =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Nova68", "Instruments");

    private static IEnumerable<string> Folders => new[] { Folder, OwnFolder }.Where(Directory.Exists);

    public static List<string> Categories() =>
        Folders.SelectMany(Directory.GetDirectories)
            .Where(dir => Directory.EnumerateFiles(dir, "*" + Extension).Any())
            .Select(Path.GetFileName)
            .OfType<string>()
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .OrderBy(name => Array.IndexOf(Order, name) is var i && i >= 0 ? i : Order.Length)
            .ThenBy(name => name, StringComparer.OrdinalIgnoreCase)
            .ToList();

    // The instruments of a category: (name, file), A – Z; your own before a ready-made one of the same name
    public static List<(string name, string file)> Instruments(string category) =>
        new[] { OwnFolder, Folder }
            .Select(f => Path.Combine(f, category))
            .Where(Directory.Exists)
            .SelectMany(dir => Directory.GetFiles(dir, "*" + Extension))
            .Select(f => (Path.GetFileNameWithoutExtension(f), f))
            .DistinctBy(x => x.Item1, StringComparer.OrdinalIgnoreCase)
            .OrderBy(x => x.Item1, StringComparer.OrdinalIgnoreCase)
            .ToList();

    public static TrackerInstrument Load(string file)
    {
        var inst = JsonSerializer.Deserialize<TrackerInstrument>(File.ReadAllText(file), Json)
                   ?? throw new InvalidDataException($"{Path.GetFileName(file)} is not an instrument");
        inst.Table ??= new();
        inst.Envelope ??= new();
        inst.PanEnvelope ??= new();
        inst.Lfo1 ??= new();
        inst.Lfo2 ??= new();
        if (string.IsNullOrWhiteSpace(inst.Name)) inst.Name = Path.GetFileNameWithoutExtension(file);
        return inst;
    }

    public static void Save(TrackerInstrument inst, string file)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        Nova68.Core.SafeFile.WriteAllText(file, JsonSerializer.Serialize(inst, Json));
    }

    // Saves into a category of the library (in your own Sound folder); returns the file
    public static string SaveToLibrary(TrackerInstrument inst, string category)
    {
        string name = SafeName(string.IsNullOrWhiteSpace(inst.Name) ? "Instrument" : inst.Name);
        string file = Path.Combine(OwnFolder, SafeName(category), name + Extension);
        Save(inst, file);
        return file;
    }

    // A copy that does not share lists or LFOs with the original
    public static TrackerInstrument Copy(TrackerInstrument inst) =>
        JsonSerializer.Deserialize<TrackerInstrument>(JsonSerializer.Serialize(inst, Json), Json)!;

    private static string SafeName(string name)
    {
        foreach (var c in Path.GetInvalidFileNameChars()) name = name.Replace(c, '_');
        return name.Trim().Length == 0 ? "Instrument" : name.Trim();
    }
}
