using System.Text;
using Nova68.Core;
using Renci.SshNet;
using Renci.SshNet.Common;

namespace Nova68.Ssh;

/// <summary>
/// NovaOS's browser's pages, SFTP's too: sftp://user@host/path here (SSH.NET), the rest as
/// <paramref name="inner"/> fetches them. A folder is listed as links (as an FTP folder is, a file
/// sent into it too), a text shown, another file kept to be saved. "/" is the user's home; a path
/// from the top starts with // (sftp://user@host//etc/). What it must ask it asks as a page that asks
/// for a text: whether to trust a host key it does not know (yes; kept in <paramref name="knownHosts"/>,
/// as Term's), and the password (a text not shown), kept until the host quits. The person's keys
/// (~/.ssh) are tried first, those without a passphrase.
/// </summary>
public sealed class SftpPages(INetPages inner, string knownHosts) : INetPages
{
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(30);
    private readonly Dictionary<string, string> _passwords = new(StringComparer.OrdinalIgnoreCase);   // user@host:port → its password
    private readonly Dictionary<string, string> _keysShown = new(StringComparer.OrdinalIgnoreCase);   // host:port → the key asked about
    private readonly object _lock = new();

    public Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel) =>
        IsSftp(url) ? Task.Run(() => Fitted(Fetch(url, query, null, cancel)), cancel) : inner.FetchAsync(url, query, cancel);

    public Task<NetPage> PutAsync(string folder, string name, byte[] bytes, CancellationToken cancel) =>
        IsSftp(folder) ? Task.Run(() => Fitted(Fetch(folder, null, (name, bytes), cancel)), cancel) : inner.PutAsync(folder, name, bytes, cancel);

    // (a web page's pictures are the inner one's to fetch: without this they would all be "none", as the
    // interface answers for one that fetches no pictures)
    public Task<OldPicture?> PictureAsync(string url, CancellationToken cancel) => inner.PictureAsync(url, cancel);

    private static NetPage Fitted(NetPage page) => page with { Markdown = NetPages.Fit(page.Markdown) };

    private static bool IsSftp(string url) => url.TrimStart().StartsWith("sftp://", StringComparison.OrdinalIgnoreCase);

    private NetPage Fetch(string url, string? query, (string Name, byte[] Bytes)? put, CancellationToken cancel)
    {
        url = url.Trim();
        if (!Uri.TryCreate(url, UriKind.Absolute, out var uri) || uri.Host.Length == 0)
            return NetPages.ProblemPage(url, "Not an address", "That is not an SFTP address: sftp://user@host/path");
        var userInfo = Uri.UnescapeDataString(uri.UserInfo);
        var user = userInfo.Split(':', 2)[0];
        if (user.Length == 0) return NetPages.ProblemPage(url, "Whose?", "SFTP logs in as someone: **sftp://user@host/**");
        var port = uri.IsDefaultPort || uri.Port < 1 ? 22 : uri.Port;
        var host = uri.IdnHost;
        var place = $"{host.ToLowerInvariant()}:{port}";
        var who = $"{user}@{place}";
        var clean = Clean(uri, user);                           // (the address shown, without a password)

        // The answer to what was asked: a host key trusted, or a password
        lock (_lock)
        {
            if (query is not null && _keysShown.Remove(place, out var key))
            {
                if (!query.Trim().Equals("yes", StringComparison.OrdinalIgnoreCase))
                    return NetPages.ProblemPage(clean, "Not connected", "The host's key was not trusted.");
                Trust(place, key);
                query = null;
            }
            else if (query is not null) _passwords[who] = query;
            if (userInfo.Contains(':')) _passwords[who] = userInfo.Split(':', 2)[1];
        }

        string? password;
        lock (_lock) _passwords.TryGetValue(who, out password);
        var methods = new List<AuthenticationMethod>();
        var keys = SshKeys.Files().Select(f => SshKeys.Open(f, null, out _)).OfType<IPrivateKeySource>().ToArray();
        if (keys.Length > 0) methods.Add(new PrivateKeyAuthenticationMethod(user, keys));
        if (password is not null) methods.Add(new PasswordAuthenticationMethod(user, password));
        else methods.Add(new NoneAuthenticationMethod(user));
        var info = new ConnectionInfo(host, port, user, [.. methods]) { Timeout = Timeout };

        string? unknownKey = null, changedKey = null;
        using var sftp = new SftpClient(info);
        sftp.HostKeyReceived += (_, e) =>
        {
            var seen = $"{e.HostKeyName} SHA256:{e.FingerPrintSHA256}";
            var known = Known(place);
            if (known == seen) e.CanTrust = true;
            else
            {
                e.CanTrust = false;
                if (known is null) unknownKey = seen;
                else changedKey = $"It was {known}, now {seen}.";
            }
        };
        try
        {
            sftp.ConnectAsync(cancel).GetAwaiter().GetResult();
        }
        catch (SshAuthenticationException)
        {
            lock (_lock)
            {
                var wrong = _passwords.Remove(who);
                return new NetPage(clean, NetPageKind.Secret, $"# {NetPages.Escape(host)}\n\n"
                    + (wrong ? "Permission denied. " : "") + $"The password for {NetPages.Escape(user)}:\n");
            }
        }
        catch (Exception e) when (e is SshException or System.Net.Sockets.SocketException or IOException or OperationCanceledException)
        {
            if (unknownKey is not null)
            {
                lock (_lock) _keysShown[place] = unknownKey;
                return new NetPage(clean, NetPageKind.Input, $"# {NetPages.Escape(host)}\n\nThe host is not known yet. Its key is\n\n"
                    + $"```\n{unknownKey}\n```\n\nType **yes** to trust it and go on.\n");
            }
            if (changedKey is not null)
                return NetPages.ProblemPage(clean, "Not the key it had",
                    $"The host key of {NetPages.Escape(host)} has changed: someone may be in between. {NetPages.Escape(changedKey)}\n\n"
                    + $"Not connected. (Take its line out of {NetPages.Escape(knownHosts)} to trust the new one.)");
            return NetPages.ProblemPage(clean, "Could not connect", NetPages.Escape(e.Message));
        }

        try
        {
            var path = Uri.UnescapeDataString(uri.AbsolutePath);
            var remote = path.StartsWith("//", StringComparison.Ordinal) ? path[1..] : path.Length <= 1 ? sftp.WorkingDirectory : sftp.WorkingDirectory.TrimEnd('/') + path;
            if (put is { } file)
            {
                var folder = remote.EndsWith('/') ? remote : remote[..(remote.LastIndexOf('/') + 1)];
                using (var stream = new MemoryStream(file.Bytes))
                    sftp.UploadFile(stream, folder.TrimEnd('/') + "/" + file.Name, true);
                var folderUrl = Folder(clean);
                return new NetPage(folderUrl, NetPageKind.Page, $"*{NetPages.Escape(file.Name)}, {NetPages.SizeText(file.Bytes.Length)}, was sent here.*\n\n"
                    + Listing(sftp, folder, new Uri(folderUrl)));
            }
            var attributes = sftp.GetAttributes(remote.Length > 1 ? remote.TrimEnd('/') : remote);
            if (attributes.IsDirectory)
            {
                var folderUrl = clean.EndsWith('/') ? clean : clean + "/";
                return new NetPage(folderUrl, NetPageKind.Page, Listing(sftp, remote, new Uri(folderUrl)));
            }
            if (attributes.Size > NetPages.MaxBytes)
                return NetPages.ProblemPage(clean, "Too large", $"It is {NetPages.SizeText(attributes.Size)}: the browser takes {NetPages.SizeText(NetPages.MaxBytes)} at most.");
            using var bytes = new MemoryStream();
            sftp.DownloadFile(remote, bytes);
            return NetPages.FilePage(new Uri(clean), bytes.ToArray());
        }
        catch (Exception e) when (e is SshException or IOException or InvalidOperationException)
        {
            return NetPages.ProblemPage(clean, put is null ? "Not there" : "Not sent", NetPages.Escape(e.Message));
        }
    }

    // A folder's entries as links (as an FTP folder's), and the link to send a file there
    private static string Listing(SftpClient sftp, string remote, Uri folder)
    {
        var entries = sftp.ListDirectory(remote.Length > 1 ? remote.TrimEnd('/') : remote)
            .Where(f => !f.Name.StartsWith('.'))
            .Select(f => (f.Name, f.IsDirectory, f.Length));
        return NetPages.FtpListing(folder, entries) + NetPages.UploadLink;
    }

    // The address without a password in it
    private static string Clean(Uri uri, string user)
    {
        var b = new UriBuilder(uri) { UserName = Uri.EscapeDataString(user), Password = "" };
        return b.Uri.AbsoluteUri.Replace("sftp://" + Uri.EscapeDataString(user) + ":@", "sftp://" + Uri.EscapeDataString(user) + "@");
    }

    private static string Folder(string url) => url.EndsWith('/') ? url : url[..(url.LastIndexOf('/') + 1)];

    private string? Known(string place)
    {
        try
        {
            if (!File.Exists(knownHosts)) return null;
            foreach (var line in File.ReadLines(knownHosts))
            {
                var parts = line.Split(' ', 2, StringSplitOptions.TrimEntries);
                if (parts.Length == 2 && parts[0].Equals(place, StringComparison.OrdinalIgnoreCase)) return parts[1];
            }
        }
        catch (Exception x) when (x is IOException or UnauthorizedAccessException) { }
        return null;
    }

    private void Trust(string place, string key)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(knownHosts)!);
            File.AppendAllText(knownHosts, $"{place} {key}\n", Encoding.UTF8);
        }
        catch (Exception x) when (x is IOException or UnauthorizedAccessException) { }
    }
}
