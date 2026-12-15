using System.Text.Json;
using System.Text.RegularExpressions;

namespace Nova68.Core;

/// <summary>
/// A folder of the drive that is another computer's: <see cref="HostInterface"/> asks for each path in
/// it before using it (<see cref="Fetch"/>), never writes there, and lists its files at the size
/// <see cref="SizeOf"/> says while they are not fetched yet.
/// </summary>
public interface IRemoteFolder
{
    /// <summary>Its place on this computer (a full path): everything in it is the other computer's.</summary>
    string Root { get; }

    /// <summary>The path made there as it is over there: the folders on the way listed, a folder listed
    /// (again, when it was a while ago), a file fetched; with <paramref name="all"/> a folder's every file too.</summary>
    void Fetch(string fullPath, bool all = false);

    /// <summary>A file not fetched yet: its size over there (null: it is here as it is).</summary>
    long? SizeOf(string fullPath);
}

/// <summary>
/// The web version's server drive: a folder the server serves (Caddy's <c>file_server browse</c>, which
/// lists a folder as JSON when asked for it), made in the browser's own files as it is used: a folder
/// listed into empty files and folders, a file's bytes fetched when it is opened. What changed on the
/// server is seen when a folder is listed again, a few seconds later at the soonest.
/// </summary>
public sealed class ServerFolder : IRemoteFolder
{
    private readonly Func<string, bool, byte[]?> _get;
    private readonly string _url;
    private readonly Dictionary<string, (long Size, DateTime Time)> _known = new(StringComparer.Ordinal);   // its files, as the server said
    private readonly Dictionary<string, long> _waiting = new(StringComparer.Ordinal);                     // those not fetched: their size
    private readonly Dictionary<string, long> _listedAt = new(StringComparer.Ordinal);                    // its folders listed: when

    /// <param name="root">Where it is here.</param>
    /// <param name="url">Where the server has it ("drive/"), from the page.</param>
    /// <param name="get">Fetches a URL there and waits for it: a folder's listing as JSON (true), or a
    /// file's bytes (false); null if there is none.</param>
    public ServerFolder(string root, string url, Func<string, bool, byte[]?> get)
    {
        Root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(root));
        _url = url.EndsWith('/') ? url : url + "/";
        _get = get;
        Directory.CreateDirectory(Root);
    }

    public string Root { get; }

    /// <summary>How long a folder's listing is taken as it is, before the server is asked again.</summary>
    public TimeSpan Fresh { get; set; } = TimeSpan.FromSeconds(5);

    public long? SizeOf(string fullPath) => _waiting.TryGetValue(fullPath, out var size) ? size : null;

    public void Fetch(string fullPath, bool all = false)
    {
        if (fullPath != Root && !fullPath.StartsWith(Root + Path.DirectorySeparatorChar, StringComparison.Ordinal)) return;
        var parts = Path.GetRelativePath(Root, fullPath).Split(Path.DirectorySeparatorChar, StringSplitOptions.RemoveEmptyEntries);
        if (parts is ["."]) parts = [];
        var folder = Root;
        foreach (var part in parts)                     // the folders on the way: listed once
        {
            List(folder, again: false);
            var next = Path.Combine(folder, part);
            if (!Directory.Exists(next))
            {
                if (File.Exists(next)) Download(next);
                return;
            }
            folder = next;
        }
        List(folder, again: true);
        if (all) FetchAll(folder);
    }

    private void FetchAll(string folder)
    {
        foreach (var file in Directory.GetFiles(folder))
            if (_waiting.ContainsKey(file)) Download(file);
        foreach (var sub in Directory.GetDirectories(folder))
        {
            List(sub, again: false);
            FetchAll(sub);
        }
    }

    private static readonly Regex Fraction = new(@"(\.\d{7})\d+", RegexOptions.Compiled);

    /// <summary>A folder made as the server lists it: what is new or changed there an empty file to fetch, what is gone gone.</summary>
    private void List(string folder, bool again)
    {
        var now = Environment.TickCount64;
        if (_listedAt.TryGetValue(folder, out var at) && (!again || now - at < Fresh.TotalMilliseconds)) return;
        _listedAt[folder] = now;
        var json = _get(UrlOf(folder) + (folder == Root ? "" : "/"), true);
        if (json is null) return;
        var seen = new HashSet<string>(StringComparer.Ordinal);
        try
        {
            using var doc = JsonDocument.Parse(json);
            if (doc.RootElement.ValueKind != JsonValueKind.Array) return;
            foreach (var e in doc.RootElement.EnumerateArray())
            {
                var name = e.TryGetProperty("name", out var n) ? n.GetString()?.TrimEnd('/') : null;
                if (string.IsNullOrEmpty(name) || name is "." or ".." || name.Contains('/') || name.Contains('\\')) continue;
                var isDir = e.TryGetProperty("is_dir", out var d) && d.ValueKind == JsonValueKind.True;
                var size = e.TryGetProperty("size", out var s) && s.TryGetInt64(out var v) ? v : 0;
                var time = e.TryGetProperty("mod_time", out var t) && t.GetString() is { } text
                    && DateTimeOffset.TryParse(Fraction.Replace(text, "$1"), out var parsed) ? parsed.UtcDateTime : DateTime.UtcNow;
                var path = Path.Combine(folder, name);
                seen.Add(path);
                if (isDir)
                {
                    if (File.Exists(path)) Forget(path);
                    if (!Directory.Exists(path)) Directory.CreateDirectory(path);
                    Directory.SetLastWriteTimeUtc(path, time);
                    continue;
                }
                if (Directory.Exists(path)) Directory.Delete(path, recursive: true);
                if (_known.TryGetValue(path, out var was) && was == (size, time) && File.Exists(path)) continue;
                File.WriteAllBytes(path, []);                   // new or changed: fetched when it is used
                File.SetLastWriteTimeUtc(path, time);
                _known[path] = (size, time);
                _waiting[path] = size;
            }
        }
        catch (JsonException) { return; }
        foreach (var entry in Directory.GetFileSystemEntries(folder))
            if (!seen.Contains(entry))
            {
                if (Directory.Exists(entry)) Directory.Delete(entry, recursive: true);
                else Forget(entry);
            }
    }

    private void Forget(string file)
    {
        File.Delete(file);
        _known.Remove(file);
        _waiting.Remove(file);
    }

    private void Download(string file)
    {
        if (!_waiting.TryGetValue(file, out _)) return;
        var bytes = _get(UrlOf(file), false);
        if (bytes is null) return;
        File.WriteAllBytes(file, bytes);
        if (_known.TryGetValue(file, out var was)) File.SetLastWriteTimeUtc(file, was.Time);
        _waiting.Remove(file);
    }

    private string UrlOf(string full)
    {
        var relative = Path.GetRelativePath(Root, full);
        if (relative == ".") return _url;
        return _url + string.Join('/', relative.Split(Path.DirectorySeparatorChar).Select(Uri.EscapeDataString));
    }
}
