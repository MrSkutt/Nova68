using System.Diagnostics;
using System.Globalization;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Nova68.Relay;

/// <summary>Who may write on the server's drive: nobody (as Caddy serves it, read only), anyone, or
/// those who give its password.</summary>
public enum DriveWrite { Off, Open, Password }

/// <summary>The server's drive, written through the relay (<see cref="FromEnvironment"/>).</summary>
public sealed record DriveOptions
{
    /// <summary>Its folder (NOVA68_DRIVE): the one Caddy serves at /drive.</summary>
    public string Root { get; init; } = "/drive";

    /// <summary>Who may write (NOVA68_DRIVE_WRITE: "open", or a password).</summary>
    public DriveWrite Write { get; init; }

    public string? Password { get; init; }

    /// <summary>A file's bytes at most (NOVA68_DRIVE_MAX_MB).</summary>
    public long MaxBytes { get; init; } = 64L << 20;

    /// <summary>Whose what is written is, "uid:gid" (NOVA68_DRIVE_OWNER): the relay runs as root in the
    /// container, and the files would be root's on the server too.</summary>
    public string? Owner { get; init; }

    /// <summary>The options, or null when nobody may write (NOVA68_DRIVE_WRITE not set, or off).</summary>
    public static DriveOptions? FromEnvironment()
    {
        string? Env(string name) => Environment.GetEnvironmentVariable(name) is { Length: > 0 } v ? v.Trim() : null;
        if (Env("NOVA68_DRIVE_WRITE") is not { } write || write.ToLowerInvariant() is "off" or "0" or "no" or "false") return null;
        var options = write.ToLowerInvariant() is "open" or "on" or "1" or "yes" or "true"
            ? new DriveOptions { Write = DriveWrite.Open }
            : new DriveOptions { Write = DriveWrite.Password, Password = write };
        if (Env("NOVA68_DRIVE") is { } root) options = options with { Root = root };
        if (Env("NOVA68_DRIVE_MAX_MB") is { } max && long.TryParse(max, out var mb) && mb > 0) options = options with { MaxBytes = mb << 20 };
        if (Env("NOVA68_DRIVE_OWNER") is { } owner && owner.Contains(':')) options = options with { Owner = owner };
        return options;
    }
}

/// <summary>
/// The server's drive written by the page (Caddy serves it read only at /drive; it passes /relay to the
/// relay): GET /relay/drive says whether the page may write ({"write":"yes"}, "password" when it is to
/// give one, in X-Nova68-Drive, or "off"); PUT /relay/drive/a/b.txt writes a file (replacing one there),
/// POST …?op=mkdir makes a folder, ?op=move&amp;to=c/d and ?op=copy&amp;to=c/d move or copy a file or a
/// folder (nothing is replaced), DELETE removes one, a folder with all in it. What is written is
/// answered as Caddy lists it ({ name, size, mod_time, is_dir }). Only from the page this server serves,
/// never outside its folder nor to a name beginning with a dot (Caddy hides them).
/// </summary>
internal sealed class DriveService(DriveOptions? options, Action<string> log)
{

    public async Task Handle(RelayServer.Request request, NetworkStream stream, string visitor, IReadOnlyList<string>? origins)
    {
        var rest = request.Path.Split('?')[0];
        rest = rest[(rest.IndexOf("/relay/drive", StringComparison.Ordinal) + "/relay/drive".Length)..].Trim('/');
        if (request.Method == "GET" && rest.Length == 0)
        {
            var write = options is null ? "off" : Allowed(request) ? "yes" : "password";
            await Answer(stream, "200 OK", $"{{\"write\":\"{write}\"}}");
            return;
        }
        if (options is null)
        {
            await Answer(stream, "403 Forbidden", "{\"error\":\"the server's drive is read only (NOVA68_DRIVE_WRITE)\"}");
            return;
        }
        if (!request.FromPage(origins))
        {
            log($"{visitor}: drive: refused, from the page at {request.Header("Origin")}");
            await Answer(stream, "403 Forbidden", "{\"error\":\"only for the page this server serves\"}");
            return;
        }
        if (!Allowed(request))
        {
            log($"{visitor}: drive: refused, {(request.Header("X-Nova68-Drive") is null ? "no password" : "the wrong password")}");
            await Task.Delay(500);                      // (guessing made slow)
            await Answer(stream, "403 Forbidden", "{\"error\":\"the password, please\"}");
            return;
        }
        if (Place(rest) is not { } full)
        {
            await Answer(stream, "400 Bad Request", "{\"error\":\"not a path on the drive\"}");
            return;
        }
        rest = Path.GetRelativePath(Path.GetFullPath(options.Root), full).Replace(Path.DirectorySeparatorChar, '/');   // (as it is named, for the log)
        try
        {
            var op = request.Query.GetValueOrDefault("op");
            switch (request.Method)
            {
                case "PUT":
                    await Put(request, stream, visitor, rest, full);
                    return;
                case "DELETE":
                    if (Directory.Exists(full)) Directory.Delete(full, recursive: true);
                    else if (File.Exists(full)) File.Delete(full);
                    else { await Answer(stream, "404 Not Found", "{\"error\":\"not there\"}"); return; }
                    log($"{visitor}: drive: deleted /{rest}");
                    await Answer(stream, "200 OK", "{}");
                    return;
                case "POST" when op == "mkdir":
                    if (File.Exists(full) || Directory.Exists(full)) { await Answer(stream, "409 Conflict", "{\"error\":\"there already\"}"); return; }
                    if (!Directory.Exists(Path.GetDirectoryName(full))) { await Answer(stream, "404 Not Found", "{\"error\":\"no such folder\"}"); return; }
                    Directory.CreateDirectory(full);
                    Own(full);
                    log($"{visitor}: drive: made /{rest}/");
                    await Answer(stream, "200 OK", Entry(full));
                    return;
                case "POST" when op is "move" or "copy":
                    var toPath = (request.Query.GetValueOrDefault("to") ?? "").Trim('/');
                    if (Place(toPath, escaped: false) is not { } to) { await Answer(stream, "400 Bad Request", "{\"error\":\"not a path on the drive\"}"); return; }
                    var isFolder = Directory.Exists(full);
                    if (!isFolder && !File.Exists(full)) { await Answer(stream, "404 Not Found", "{\"error\":\"not there\"}"); return; }
                    if (!Directory.Exists(Path.GetDirectoryName(to))) { await Answer(stream, "404 Not Found", "{\"error\":\"no such folder\"}"); return; }
                    var caseOnly = op == "move" && !string.Equals(full, to, StringComparison.Ordinal) && string.Equals(full, to, StringComparison.OrdinalIgnoreCase);
                    if (!caseOnly && (File.Exists(to) || Directory.Exists(to))) { await Answer(stream, "409 Conflict", "{\"error\":\"there already\"}"); return; }
                    if (isFolder && to.StartsWith(full + Path.DirectorySeparatorChar, StringComparison.Ordinal))
                    { await Answer(stream, "400 Bad Request", "{\"error\":\"not into itself\"}"); return; }
                    if (op == "copy")
                    {
                        if (isFolder) CopyFolder(full, to);
                        else { File.Copy(full, to); Own(to); }
                    }
                    else if (isFolder) Directory.Move(full, to);
                    else File.Move(full, to);
                    log($"{visitor}: drive: {(op == "copy" ? "copied" : "moved")} /{rest} to /{toPath}");
                    await Answer(stream, "200 OK", Entry(to));
                    return;
                default:
                    await Answer(stream, "405 Method Not Allowed", "{\"error\":\"not a thing the drive does\"}");
                    return;
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            log($"{visitor}: drive: /{rest}: {e.Message}");
            await Answer(stream, "500 Internal Server Error", "{\"error\":\"the server could not\"}");
        }
        catch (Exception e)                             // (anything else answered too: never a connection just closed)
        {
            log($"{visitor}: drive: /{rest}: {e.GetType().Name}: {e.Message}");
            await Answer(stream, "500 Internal Server Error", "{\"error\":\"the server went wrong\"}");
        }
    }

    // A file written: its bytes into a hidden one beside it, then put in its place at once
    private async Task Put(RelayServer.Request request, NetworkStream stream, string visitor, string rest, string full)
    {
        if (request.ContentLength is not { } length) { await Answer(stream, "411 Length Required", "{\"error\":\"its length, please\"}"); return; }
        if (length > options!.MaxBytes) { await Answer(stream, "413 Content Too Large", $"{{\"error\":\"larger than {options.MaxBytes >> 20} MB\"}}"); return; }
        if (Directory.Exists(full)) { await Answer(stream, "409 Conflict", "{\"error\":\"a folder is there\"}"); return; }
        var folder = Path.GetDirectoryName(full)!;
        if (!Directory.Exists(folder)) { await Answer(stream, "404 Not Found", "{\"error\":\"no such folder\"}"); return; }
        var temp = Path.Combine(folder, $".nova68-{Guid.NewGuid():N}");
        try
        {
            using (var reading = new CancellationTokenSource(TimeSpan.FromMinutes(5)))
            await using (var file = new FileStream(temp, FileMode.CreateNew, FileAccess.Write))
            {
                var buffer = new byte[65536];
                for (var left = length; left > 0;)
                {
                    var n = await stream.ReadAsync(buffer.AsMemory(0, (int)Math.Min(buffer.Length, left)), reading.Token);
                    if (n == 0) throw new IOException("the page stopped sending");
                    await file.WriteAsync(buffer.AsMemory(0, n), reading.Token);
                    left -= n;
                }
            }
            File.Move(temp, full, overwrite: true);
        }
        catch (Exception e) when (e is IOException or OperationCanceledException or UnauthorizedAccessException)
        {
            try { File.Delete(temp); } catch (Exception) { }
            log($"{visitor}: drive: /{rest} not written: {e.Message}");
            await Answer(stream, "500 Internal Server Error", "{\"error\":\"not written\"}");
            return;
        }
        Own(full);
        log($"{visitor}: drive: wrote /{rest} ({length} bytes)");
        await Answer(stream, "200 OK", Entry(full));
    }

    private bool Allowed(RelayServer.Request request)
    {
        if (options is null) return false;
        if (options.Write == DriveWrite.Open) return true;
        var given = Encoding.UTF8.GetBytes(request.Header("X-Nova68-Drive") ?? "");
        return CryptographicOperations.FixedTimeEquals(given, Encoding.UTF8.GetBytes(options.Password ?? ""));
    }

    /// <summary>A path on the drive ("a/b.txt", escaped as in a URL unless <paramref name="escaped"/> is false: a
    /// query's value, unescaped already) made a full path in its folder, or null if it is not one: empty, through
    /// "..", to a name beginning with a dot, or outside the folder.</summary>
    public string? Place(string path, bool escaped = true)
    {
        if (options is null || path.Length == 0) return null;
        var parts = new List<string>();
        foreach (var raw in path.Split('/'))
        {
            string part;
            try { part = escaped ? Uri.UnescapeDataString(raw) : raw; }
            catch (UriFormatException) { return null; }
            if (part.Length == 0 || part.StartsWith('.') || part.IndexOfAny(['/', '\\', '\0']) >= 0) return null;
            parts.Add(part);
        }
        var root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(options.Root));
        var full = Path.GetFullPath(Path.Combine([root, .. parts]));
        return full.StartsWith(root + Path.DirectorySeparatorChar, StringComparison.Ordinal) ? full : null;
    }

    private void CopyFolder(string from, string to)
    {
        Directory.CreateDirectory(to);
        Own(to);
        foreach (var file in Directory.GetFiles(from))
        {
            var target = Path.Combine(to, Path.GetFileName(file));
            File.Copy(file, target);
            Own(target);
        }
        foreach (var folder in Directory.GetDirectories(from)) CopyFolder(folder, Path.Combine(to, Path.GetFileName(folder)));
    }

    // Whose it is (NOVA68_DRIVE_OWNER): chown, as the container has it
    private void Own(string path)
    {
        if (options?.Owner is not { } owner || !OperatingSystem.IsLinux()) return;
        try
        {
            using var chown = Process.Start(new ProcessStartInfo("chown", [owner, path]) { UseShellExecute = false });
            chown?.WaitForExit(5000);
        }
        catch (Exception e) when (e is System.ComponentModel.Win32Exception or InvalidOperationException) { }
    }

    // (written by hand: the relay is published trimmed, where System.Text.Json cannot serialize by reflection)
    public static string Entry(string full)
    {
        var isDir = Directory.Exists(full);
        var info = isDir ? (FileSystemInfo)new DirectoryInfo(full) : new FileInfo(full);
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            json.WriteStartObject();
            json.WriteString("name", info.Name + (isDir ? "/" : ""));
            json.WriteNumber("size", isDir ? 0 : ((FileInfo)info).Length);
            json.WriteString("mod_time", info.LastWriteTimeUtc.ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture));
            json.WriteBoolean("is_dir", isDir);
            json.WriteEndObject();
        }
        return Encoding.UTF8.GetString(buffer.ToArray());
    }

    private static async Task Answer(Stream stream, string status, string json)
    {
        var body = Encoding.UTF8.GetBytes(json);
        try
        {
            await stream.WriteAsync(Encoding.ASCII.GetBytes(
                $"HTTP/1.1 {status}\r\nContent-Type: application/json\r\nContent-Length: {body.Length}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"));
            await stream.WriteAsync(body);
        }
        catch (Exception) { }
    }
}
