using System.Text.Json;
using Nova68.Core;

namespace Nova68.Music;

/// <summary>Things one has made and kept under names of their own, in a file.</summary>
/// <param name="file">Where it is, unless a call says another.</param>
/// <param name="name">A thing's name: one of the same name takes the place of the one before.</param>
/// <param name="sound">Whether what the file has is such a thing (else it is passed over).</param>
public sealed class KeptFile<T>(Func<string> file, Func<T, string> name, Func<T, bool> sound)
{
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, PropertyNameCaseInsensitive = true };

    /// <summary>All of them, in the order they were kept. A file that cannot be read gives none (and is left as it is).</summary>
    public List<T> Load(string? at = null)
    {
        var path = at ?? file();
        try
        {
            return File.Exists(path) ? [.. (JsonSerializer.Deserialize<List<T>>(File.ReadAllText(path), Json) ?? []).Where(sound)] : [];
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { return []; }
    }

    /// <summary>One more, or one of the same name in place of that.</summary>
    public void Keep(T thing, string? at = null)
    {
        var all = Load(at);
        if (all.FindIndex(x => name(x) == name(thing)) is >= 0 and var place) all[place] = thing;
        else all.Add(thing);
        Save(all, at);
    }

    public void Forget(string named, string? at = null) => Save([.. Load(at).Where(x => name(x) != named)], at);

    private void Save(List<T> all, string? at)
    {
        var path = at ?? file();
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        SafeFile.WriteAllText(path, JsonSerializer.Serialize(all, Json));
    }
}

/// <summary>The grooves and the lines one has kept in a tracker's Drum Groove and 303 Line: the same file in the editor's tracker (beside its
/// settings) and in NovaOS's (on the drive). The ready-made ones are not in them, and are never changed.</summary>
public static class KeptFiles
{
    public static KeptFile<DrumPattern> Grooves(Func<string> file) => new(file, g => g.Name, g => g.Name.Length > 0 && g.Rows.Count is > 0 and <= DrumPattern.MostRows
        && g.Rows.All(r => r.Volumes is { Length: 16 or 32 } v && v.Length == g.Steps && v.All(x => x is >= 0 and <= 64)));

    public static KeptFile<NamedLine> Lines(Func<string> file) => new(file, l => l.Name, l => l.Name.Length > 0 && l.Root is >= 24 and <= 48
        && l.Steps is { Length: > 0 and <= AcidLine.MostSteps } s && s.All(x => x.Note is >= 0 and <= AcidLine.MostOver));
}
