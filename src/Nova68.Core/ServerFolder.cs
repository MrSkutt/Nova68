using System.Text.Json;
using System.Text.RegularExpressions;

namespace Nova68.Core;

/// <summary>
/// A folder of the drive that is another computer's: <see cref="HostInterface"/> asks for each path in
/// it before using it (<see cref="Fetch"/>), and lists its files at the size <see cref="SizeOf"/> says
/// while they are not fetched yet. It writes there only when it is <see cref="Writable"/>: what it
/// makes or changes is sent there (<see cref="Push"/>), and what is made, removed, moved or copied
/// there is done there first; each answers 0, or HostInterface's error.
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

    /// <summary>Whether it may be written now.</summary>
    bool Writable => false;

    /// <summary>A file made or changed here sent there; a folder made there, and what in it is not as there.</summary>
    int Push(string fullPath) => HostInterface.ErrAccess;

    /// <summary>A folder made there, then here.</summary>
    int MakeFolder(string fullPath) => HostInterface.ErrAccess;

    /// <summary>A file, or a folder with all in it, removed there, then here.</summary>
    int Remove(string fullPath) => HostInterface.ErrAccess;

    /// <summary>A file or a folder moved or copied there (both paths its own), then here.</summary>
    int Move(string from, string to, bool copy) => HostInterface.ErrAccess;

    /// <summary>A file being written here (<paramref name="on"/>), until it is sent: what is listed there leaves it be.</summary>
    void Writing(string fullPath, bool on) { }

    /// <summary>Something was to be written there, and was not: it may not be written now.</summary>
    void Refused(string fullPath) { }
}

/// <summary>
/// The web version's server drive: a folder the server serves (Caddy's <c>file_server browse</c>, which
/// lists a folder as JSON when asked for it), made in the browser's own files as it is used: a folder
/// listed into empty files and folders, a file's bytes fetched when it is opened. What changed on the
/// server is seen when a folder is listed again, a few seconds later at the soonest. Written (when the
/// server lets the page: <see cref="Writable"/>), through its relay's /relay/drive: a file sent whole when
/// it is closed, a folder made, something removed, moved or copied there first; what the server answers
/// for a file (its size and time) is kept, so that it is not fetched again. A change sent that the server
/// refused is undone by the next listing, as the server has it.
/// </summary>
public sealed class ServerFolder : IRemoteFolder
{
    /// <summary>A request that changes the server's drive, waited for: its method, URL and body → its status
    /// (0: no answer) and what it answered.</summary>
    public delegate (int Status, byte[] Body) Sender(string method, string url, byte[]? body);

    private readonly Func<string, bool, byte[]?> _get;
    private readonly Sender? _send;
    private readonly string _writeUrl;
    private readonly HashSet<string> _writing = new(StringComparer.Ordinal);                               // files being written here
    private readonly string _url;
    private readonly Dictionary<string, (long Size, DateTime Time)> _known = new(StringComparer.Ordinal);   // its files, as the server said
    private readonly Dictionary<string, long> _waiting = new(StringComparer.Ordinal);                     // those not fetched: their size
    private readonly Dictionary<string, long> _listedAt = new(StringComparer.Ordinal);                    // its folders listed: when

    /// <param name="root">Where it is here.</param>
    /// <param name="url">Where the server has it ("drive/"), from the page.</param>
    /// <param name="get">Fetches a URL there and waits for it: a folder's listing as JSON (true), or a
    /// file's bytes (false); null if there is none.</param>
    /// <param name="send">Changes the drive there (null: it is read only).</param>
    /// <param name="writeUrl">Where the server takes the changes ("relay/drive/").</param>
    public ServerFolder(string root, string url, Func<string, bool, byte[]?> get, Sender? send = null, string writeUrl = "relay/drive/")
    {
        Root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(root));
        _url = url.EndsWith('/') ? url : url + "/";
        _get = get;
        _send = send;
        _writeUrl = writeUrl.EndsWith('/') ? writeUrl : writeUrl + "/";
        Directory.CreateDirectory(Root);
    }

    public string Root { get; }

    /// <summary>Whether the server lets this page write there now (its answer to relay/drive, the password given).</summary>
    public bool Writable { get; set; }

    /// <summary>Why it may not be written now, said when something was to be (null: nothing said).</summary>
    public string? ReadOnlyWhy { get; set; }

    /// <summary>What to tell the person when a change is not made: why (it is read only, the server's answer).</summary>
    public Action<string>? Told { get; set; }

    public void Refused(string fullPath)
    {
        if (ReadOnlyWhy is { } why) Told?.Invoke(why);
    }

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
                if (_writing.Contains(path)) continue;          // (being written here: sent when it is done)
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
            if (!seen.Contains(entry) && !_writing.Contains(entry))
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

    private string UrlOf(string full) => UrlOf(_url, full);

    private string UrlOf(string baseUrl, string full)
    {
        var relative = Path.GetRelativePath(Root, full);
        if (relative == ".") return baseUrl;
        return baseUrl + Relative(full);
    }

    private string Relative(string full) =>
        string.Join('/', Path.GetRelativePath(Root, full).Split(Path.DirectorySeparatorChar).Select(Uri.EscapeDataString));

    // ── Written ────────────────────────────────────────────────────────

    public void Writing(string fullPath, bool on)
    {
        if (on) _writing.Add(fullPath);
        else _writing.Remove(fullPath);
    }

    public int Push(string fullPath)
    {
        if (!CanWrite(fullPath)) return HostInterface.ErrAccess;
        if (Directory.Exists(fullPath))
        {
            if (fullPath != Root)
            {
                var made = Send("POST", Write(fullPath) + "?op=mkdir", null, out _);
                if (made is not (0 or HostInterface.ErrExists)) return made;
            }
            foreach (var file in Directory.GetFiles(fullPath))
                if (!_waiting.ContainsKey(file) && Changed(file) && Push(file) is var e && e != 0) return e;
            foreach (var sub in Directory.GetDirectories(fullPath))
                if (Push(sub) is var e && e != 0) return e;
            return 0;
        }
        if (!File.Exists(fullPath)) return HostInterface.ErrNotFound;
        var result = Send("PUT", Write(fullPath), File.ReadAllBytes(fullPath), out var answer);
        if (result == 0) Sent(fullPath, answer);
        return result;
    }

    public int MakeFolder(string fullPath)
    {
        if (!CanWrite(fullPath) || fullPath == Root) return HostInterface.ErrAccess;
        var result = Send("POST", Write(fullPath) + "?op=mkdir", null, out _);
        if (result == 0) Directory.CreateDirectory(fullPath);
        return result;
    }

    public int Remove(string fullPath)
    {
        if (!CanWrite(fullPath) || fullPath == Root) return HostInterface.ErrAccess;
        var result = Send("DELETE", Write(fullPath), null, out _);
        if (result is not (0 or HostInterface.ErrNotFound)) return result;
        if (Directory.Exists(fullPath)) Directory.Delete(fullPath, recursive: true);
        else if (File.Exists(fullPath)) File.Delete(fullPath);
        ForgetUnder(fullPath);
        return result;
    }

    public int Move(string from, string to, bool copy)
    {
        if (!CanWrite(from) || !CanWrite(to) || from == Root || to == Root) return HostInterface.ErrAccess;
        var result = Send("POST", Write(from) + $"?op={(copy ? "copy" : "move")}&to={Uri.EscapeDataString(Path.GetRelativePath(Root, to).Replace(Path.DirectorySeparatorChar, '/'))}", null, out _);
        if (result != 0) return result;
        if (!copy && (Directory.Exists(from) || File.Exists(from)))
        {
            // Moved there as it was (its time too): here as well, what was fetched of it kept
            if (Directory.Exists(to)) Directory.Delete(to, recursive: true);
            else if (File.Exists(to)) File.Delete(to);
            if (Directory.Exists(from)) Directory.Move(from, to);
            else File.Move(from, to);
            Rekey(_known, from, to);
            Rekey(_waiting, from, to);
            Rekey(_listedAt, from, to);
        }
        Relist(Path.GetDirectoryName(to)!);                // (as the server has it now: what was copied to fetch)
        return 0;
    }

    private static void Rekey<T>(Dictionary<string, T> paths, string from, string to)
    {
        foreach (var key in paths.Keys.Where(k => k == from || k.StartsWith(from + Path.DirectorySeparatorChar, StringComparison.Ordinal)).ToList())
        {
            paths[to + key[from.Length..]] = paths[key];
            paths.Remove(key);
        }
    }

    private bool CanWrite(string fullPath) =>
        Writable && _send is not null
        && (fullPath == Root || fullPath.StartsWith(Root + Path.DirectorySeparatorChar, StringComparison.Ordinal));

    private string Write(string full) => UrlOf(_writeUrl, full);

    // Not as the server has it: written here since (its size or time other than the server's), or not there
    private bool Changed(string file) =>
        !_known.TryGetValue(file, out var there) || there != (new FileInfo(file).Length, File.GetLastWriteTimeUtc(file));

    // What the server said of a file sent: kept, the file here at its time, so that it is not fetched again
    private void Sent(string file, byte[] answer)
    {
        try
        {
            using var doc = JsonDocument.Parse(answer);
            var e = doc.RootElement;
            var size = e.TryGetProperty("size", out var s) && s.TryGetInt64(out var v) ? v : new FileInfo(file).Length;
            if (e.TryGetProperty("mod_time", out var t) && t.GetString() is { } text
                && DateTimeOffset.TryParse(Fraction.Replace(text, "$1"), out var parsed))
            {
                File.SetLastWriteTimeUtc(file, parsed.UtcDateTime);
                _known[file] = (size, parsed.UtcDateTime);
            }
        }
        catch (JsonException) { _known.Remove(file); }
        _waiting.Remove(file);
    }

    private void ForgetUnder(string full)
    {
        foreach (var key in _known.Keys.Where(k => k == full || k.StartsWith(full + Path.DirectorySeparatorChar, StringComparison.Ordinal)).ToList())
        {
            _known.Remove(key);
            _waiting.Remove(key);
        }
        foreach (var key in _listedAt.Keys.Where(k => k == full || k.StartsWith(full + Path.DirectorySeparatorChar, StringComparison.Ordinal)).ToList())
            _listedAt.Remove(key);
    }

    private void Relist(string folder)
    {
        if (!Directory.Exists(folder)) return;
        _listedAt.Remove(folder);
        List(folder, again: true);
    }

    // A change sent, waited for → 0, or the error the server's answer means (and what it said, told)
    private int Send(string method, string url, byte[]? body, out byte[] answer)
    {
        (int status, answer) = _send!(method, url, body);
        if (status is < 200 or >= 300 and not 404 and not 409)
        {
            string? said = null;
            try
            {
                using var doc = JsonDocument.Parse(answer);
                said = doc.RootElement.TryGetProperty("error", out var e) ? e.GetString() : null;
            }
            catch (JsonException) { }
            var path = Uri.UnescapeDataString(url.Split('?')[0][Math.Min(url.Length, _writeUrl.Length)..]);
            Told?.Invoke(status == 0
                ? $"The server's drive did not answer: /{Path.GetFileName(Root)}/{path} was not written."
                : $"The server's drive did not take /{Path.GetFileName(Root)}/{path}: {said ?? $"it answered {status}"}.");
        }
        return status switch
        {
            >= 200 and < 300 => 0,
            401 or 403 => HostInterface.ErrAccess,
            404 => HostInterface.ErrNotFound,
            409 => HostInterface.ErrExists,
            400 or 413 => HostInterface.ErrBadArgument,
            _ => HostInterface.ErrIo,
        };
    }
}
