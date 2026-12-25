using System.Text.Json;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Editor.Music;

/// <summary>The grooves you have kept (Drum Groove, KEEP): a file beside the editor's settings. The ready-made ones are not in it, and are never changed.</summary>
public static class OwnGrooves
{
    private static readonly JsonSerializerOptions Json = new() { WriteIndented = true, PropertyNameCaseInsensitive = true };

    internal static string FilePath => Path.Combine(Path.GetDirectoryName(Settings.FilePath)!, "grooves.json");

    /// <summary>All of them, in the order they were kept. A file that cannot be read gives none (and is left as it is).</summary>
    public static List<DrumPattern> Load(string? file = null)
    {
        file ??= FilePath;
        try
        {
            if (!File.Exists(file)) return [];
            var all = JsonSerializer.Deserialize<List<DrumPattern>>(File.ReadAllText(file), Json) ?? [];
            return [.. all.Where(Sound)];
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { return []; }
    }

    private static bool Sound(DrumPattern p) => p.Name.Length > 0 && p.Rows.Count is > 0 and <= DrumPattern.MostRows
        && p.Rows.All(r => r.Volumes is { Length: 16 or 32 } v && v.Length == p.Steps && v.All(x => x is >= 0 and <= 64));

    /// <summary>One more, or one of the same name in place of that.</summary>
    public static void Keep(DrumPattern groove, string? file = null)
    {
        var all = Load(file);
        var kept = groove.Copy();
        if (all.FindIndex(g => g.Name == groove.Name) is >= 0 and var at) all[at] = kept;
        else all.Add(kept);
        Save(all, file);
    }

    public static void Forget(string name, string? file = null) => Save([.. Load(file).Where(g => g.Name != name)], file);

    private static void Save(List<DrumPattern> all, string? file)
    {
        file ??= FilePath;
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        SafeFile.WriteAllText(file, JsonSerializer.Serialize(all, Json));
    }
}
