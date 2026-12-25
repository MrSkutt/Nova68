using System.Text.Json;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Editor.Music;

/// <summary>Things one has made and kept under names of their own, in a file beside the editor's settings.</summary>
/// <param name="name">A thing's name: one of the same name takes the place of the one before.</param>
/// <param name="sound">Whether what the file has is such a thing (else it is passed over).</param>
public sealed class KeptFile<T>(string fileName, Func<T, string> name, Func<T, bool> sound)
{
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, PropertyNameCaseInsensitive = true };

    private string Default => Path.Combine(Path.GetDirectoryName(Settings.FilePath)!, fileName);

    /// <summary>All of them, in the order they were kept. A file that cannot be read gives none (and is left as it is).</summary>
    public List<T> Load(string? file = null)
    {
        file ??= Default;
        try
        {
            return File.Exists(file) ? [.. (JsonSerializer.Deserialize<List<T>>(File.ReadAllText(file), Json) ?? []).Where(sound)] : [];
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { return []; }
    }

    /// <summary>One more, or one of the same name in place of that.</summary>
    public void Keep(T thing, string? file = null)
    {
        var all = Load(file);
        if (all.FindIndex(x => name(x) == name(thing)) is >= 0 and var at) all[at] = thing;
        else all.Add(thing);
        Save(all, file);
    }

    public void Forget(string named, string? file = null) => Save([.. Load(file).Where(x => name(x) != named)], file);

    private void Save(List<T> all, string? file)
    {
        file ??= Default;
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        SafeFile.WriteAllText(file, JsonSerializer.Serialize(all, Json));
    }
}

/// <summary>What one has kept in the tracker's Create windows. The ready-made ones are not in these files, and are never changed.</summary>
public static class Kept
{
    public static readonly KeptFile<DrumPattern> Grooves = new("grooves.json", g => g.Name, g => g.Name.Length > 0 && g.Rows.Count is > 0 and <= DrumPattern.MostRows
        && g.Rows.All(r => r.Volumes is { Length: 16 or 32 } v && v.Length == g.Steps && v.All(x => x is >= 0 and <= 64)));

    public static readonly KeptFile<NamedLine> Lines = new("lines.json", l => l.Name, l => l.Name.Length > 0 && l.Root is >= 24 and <= 48
        && l.Steps is { Length: > 0 and <= AcidLine.MostSteps } s && s.All(x => x.Note is >= 0 and <= AcidLine.MostOver));
}
