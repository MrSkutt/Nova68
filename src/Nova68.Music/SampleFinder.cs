namespace Nova68.Music;

/// <summary>
/// Finds the samples a song points at. An absolute path is used as it is. A relative
/// path, such as "Sound/Samples/choir.wav", is looked for in the song's folder and the folders above
/// it, and last in the extra folders.
/// </summary>
public sealed class SampleFinder(string songPath, IEnumerable<string>? extraFolders = null)
{
    private readonly List<string> _folders = Folders(songPath, extraFolders);
    private readonly Dictionary<string, SampleData?> _cache = new(StringComparer.OrdinalIgnoreCase);

    /// <summary>Samples not yet written anywhere (a module's, imported and not saved), by the paths the instruments name:
    /// found before the folders.</summary>
    public IReadOnlyDictionary<string, SampleData>? Kept { get; init; }

    private static List<string> Folders(string songPath, IEnumerable<string>? extra)
    {
        var folders = new List<string>();
        for (var dir = new FileInfo(songPath).Directory; dir != null; dir = dir.Parent)
            folders.Add(dir.FullName);
        folders.AddRange((extra ?? []).Select(Path.GetFullPath));
        return folders;
    }

    public string? Find(string path)
    {
        if (Path.IsPathRooted(path))
            return File.Exists(path) ? path : null;
        var clean = path.TrimStart('/', '\\');
        return _folders.Select(f => Path.Combine(f, clean)).FirstOrDefault(File.Exists);
    }

    public SampleData? Load(string path)
    {
        if (Kept is not null && Kept.TryGetValue(path, out var kept)) return kept;
        if (_cache.TryGetValue(path, out var s)) return s;
        try { s = Find(path) is { } file ? WavFile.Read(File.ReadAllBytes(file)) : null; }
        catch (InvalidDataException) { s = null; }
        return _cache[path] = s;
    }
}
