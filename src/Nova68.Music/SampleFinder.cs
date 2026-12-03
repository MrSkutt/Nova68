namespace Nova68.Music;

/// <summary>
/// Hittar samplingarna som en låt pekar på. En absolut sökväg används som den är. En relativ
/// sökväg, som "Sound/Samples/choir.wav", letas efter i låtens mapp och mapparna ovanför
/// den, och sist i de extra mapparna.
/// </summary>
public sealed class SampleFinder(string songPath, IEnumerable<string>? extraFolders = null)
{
    private readonly List<string> _folders = Folders(songPath, extraFolders);
    private readonly Dictionary<string, SampleData?> _cache = new(StringComparer.OrdinalIgnoreCase);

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
        if (_cache.TryGetValue(path, out var s)) return s;
        try { s = Find(path) is { } file ? WavFile.Read(File.ReadAllBytes(file)) : null; }
        catch (InvalidDataException) { s = null; }
        return _cache[path] = s;
    }
}
