using System.Net.Security;
using System.Net.Sockets;
using System.Text;

namespace Nova68.Core;

/// <summary>What a page fetched turned out to be.</summary>
public enum NetPageKind
{
    /// <summary>A page to show: its Markdown.</summary>
    Page,
    /// <summary>It asks for a text (a Gemini 1x, a Gopher search): its Markdown says what for.</summary>
    Input,
    /// <summary>A file that is no page (a picture, a zip …): its bytes, to be saved on the drive.</summary>
    File,
    /// <summary>It asks for a text not to be shown as it is typed (a password; Gemini's 11): its Markdown says what for.</summary>
    Secret,
}

/// <summary>A page fetched: where it ended up (after redirects), what it is, its Markdown, and a file's bytes and name.</summary>
public sealed record NetPage(string Url, NetPageKind Kind, string Markdown, byte[]? Bytes = null, string? FileName = null);

/// <summary>Fetches pages from the net for NovaOS's browser (NETGET). Set on <see cref="HostInterface.Net"/> by the host.</summary>
public interface INetPages
{
    /// <summary>The page at <paramref name="url"/>, with <paramref name="query"/> (null none) as its search's text.
    /// What went wrong is a page too.</summary>
    Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel);

    /// <summary>A file sent into the FTP folder at <paramref name="folder"/> under <paramref name="name"/>: the
    /// folder's page after it, or what went wrong as a page.</summary>
    Task<NetPage> PutAsync(string folder, string name, byte[] bytes, CancellationToken cancel) =>
        Task.FromResult(new NetPage(folder, NetPageKind.Page, "# Not sent\n\nFiles cannot be sent from here.\n"));

    /// <summary>A picture of a web page's, fetched and read (a PNG, a JPEG or a GIF), no larger than
    /// <see cref="NetPages.PictureMost"/> pixels across or down. Null: it could not be fetched, or is none that is read.</summary>
    Task<OldPicture?> PictureAsync(string url, CancellationToken cancel) => Task.FromResult<OldPicture?>(null);
}

/// <summary>
/// The pictures of web pages the host has fetched and keeps a while (<see cref="HostInterface"/>, NETPICTURE), and
/// those being fetched. They are the computer's doing, not the machine's state: a saved state leaves them out
/// (StateFields), and a state loaded leaves them as they are.
/// </summary>
internal sealed class FetchedPictures
{
    public sealed class Kept(Task<OldPicture?> fetched)
    {
        public readonly Task<OldPicture?> Fetched = fetched;
        public long Used;                                           // when it was last asked for (Clock then)
    }

    public readonly Dictionary<string, Kept> All = new(StringComparer.Ordinal);
    public CancellationTokenSource Cancel = new();                  // lets go of those being fetched
    public long Clock;
}

/// <summary>
/// Gemini (TLS, port 1965) and Gopher (port 70) pages, and the web's (<see cref="HtmlPages"/>), fetched and made
/// the Markdown NovaOS's Help and Browser lay out: Gemtext's lines, a Gopher menu's items, a web page's text, links
/// made whole URLs.
/// </summary>
public sealed class NetPages(INetConnector connector) : INetPages
{
    public const int MaxBytes = 8 << 20;
    private const int MaxRedirects = 5;
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(20);
    private static readonly TimeSpan PutTimeout = TimeSpan.FromMinutes(5);
    public const int PutMax = 64 << 20;

    /// <summary>A page's picture is kept no larger than this across or down: what a window shows is made from that.</summary>
    public const int PictureMost = 1024;

    // What a picture is asked for as: the kinds that are read (many servers have a picture in several, and send the newest unless told)
    private const string PictureKinds = "image/png,image/jpeg,image/gif,image/*;q=0.3";

    /// <summary>Fetched from the computer the machine runs on.</summary>
    public NetPages() : this(new TcpConnector()) { }

    public async Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel)
    {
        var page = await Fetch(connector, url, query, cancel);
        return page with { Markdown = Fit(page.Markdown) };
    }

    private static async Task<NetPage> Fetch(INetConnector net, string url, string? query, CancellationToken cancel)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        timeout.CancelAfter(Timeout);
        try
        {
            url = Normalise(url);
            if (query is not null) url = WithQuery(url, query);
            for (var hop = 0; ; hop++)
            {
                if (!Uri.TryCreate(url, UriKind.Absolute, out var uri)) return Problem(url, "Not an address", "That is not an address a page has: " + url);
                switch (uri.Scheme)
                {
                    case "gemini":
                        var (status, meta, body) = await Gemini(net, uri, timeout.Token);
                        if (status / 10 == 3)
                        {
                            if (hop >= MaxRedirects) return Problem(url, "Too many redirects", "It kept sending the browser elsewhere.");
                            url = Resolve(uri, meta) ?? url;
                            continue;
                        }
                        return GeminiPage(uri, status, meta, body);
                    case "gopher":
                        return GopherPage(uri, await Gopher(net, uri, timeout.Token));
                    case "ftp":
                        return await Ftp(net, uri, timeout.Token);
                    case "http" or "https":
                        if (query is null && uri.Fragment.StartsWith("#" + HtmlPages.Ask, StringComparison.Ordinal))      // (a search: its text first)
                            return new NetPage(url, NetPageKind.Input, "# " + Escape(uri.Host) + "\n\nA search: what is it to look for?\n");
                        var answer = await HtmlPages.Get(net, uri, MaxBytes, timeout.Token);
                        if (answer.Status is 301 or 302 or 303 or 307 or 308 && answer.Headers.TryGetValue("location", out var elsewhere))
                        {
                            if (hop >= MaxRedirects) return Problem(url, "Too many redirects", "It kept sending the browser elsewhere.");
                            url = Resolve(uri, elsewhere) ?? url;
                            continue;
                        }
                        // (a page that only says where to go, as a search's results do of their links)
                        if (answer.Status is >= 200 and < 300 && answer.Body.Length < 65536 && IsHtml(answer)
                            && HtmlPages.Elsewhere(HtmlPages.Text(answer.Body, answer.Type), uri) is { } sent)
                        {
                            if (hop >= MaxRedirects) return Problem(url, "Too many redirects", "It kept sending the browser elsewhere.");
                            url = sent.AbsoluteUri;
                            continue;
                        }
                        return WebPage(uri, answer);
                    default:
                        return Problem(url, "Not here", $"Only web pages (**https://**, **http://**) and **gemini://**, **gopher://** and **ftp://** ones can be read here, not {uri.Scheme}:// ones.\n\n```\n{url}\n```");
                }
            }
        }
        catch (OperationCanceledException) when (!cancel.IsCancellationRequested)
        {
            return Problem(url, "No answer", "The server did not answer in time.");
        }
        catch (Exception e) when (e is SocketException or IOException or System.Security.Authentication.AuthenticationException
                                      or PlatformNotSupportedException or InvalidOperationException or System.Net.WebSockets.WebSocketException)
        {
            return Problem(url, "Could not connect", e.Message);
        }
    }

    public Task<OldPicture?> PictureAsync(string url, CancellationToken cancel) => Picture(connector, url, cancel);

    private static async Task<OldPicture?> Picture(INetConnector net, string url, CancellationToken cancel)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        timeout.CancelAfter(Timeout);
        try
        {
            for (var hop = 0; hop <= MaxRedirects; hop++)
            {
                if (!Uri.TryCreate(url, UriKind.Absolute, out var uri) || uri.Scheme is not ("http" or "https")) return null;
                var answer = await HtmlPages.Get(net, uri, MaxBytes, timeout.Token, PictureKinds);
                if (answer.Status is 301 or 302 or 303 or 307 or 308 && answer.Headers.TryGetValue("location", out var elsewhere))
                {
                    url = Resolve(uri, elsewhere) ?? "";
                    continue;
                }
                if (answer.Status is < 200 or >= 300) return null;
                var b = answer.Body;
                // (one of a newer kind whose name tells of the older it was made from: that one, once)
                if (!PngPicture.Is(b) && !JpegPicture.Is(b) && !GifPicture.Is(b) && HtmlPages.Older(url) is { } older && older != url)
                {
                    url = older;
                    continue;
                }
                OldPicture picture;
                if (PngPicture.Is(b)) picture = PngPicture.Read(b);
                else if (JpegPicture.Is(b) || GifPicture.Is(b))
                {
                    // (a JPEG's and a GIF's pixels are all there, and their readers say nothing of it)
                    var read = JpegPicture.Is(b) ? JpegPicture.Read(b) : GifPicture.Read(b);
                    var whole = new uint[read.Width * read.Height];
                    for (var i = 0; i < whole.Length; i++) whole[i] = read.Pixels[i] | 0xFF000000;
                    picture = read with { Pixels = whole };
                }
                else return null;
                // (its colours as they are, not a palette's: made smaller it is each pixel the mean of those it covers)
                return OldPictures.Fit(picture with { Palette = null, Indices = null, Ranges = [], Frames = 1 }, PictureMost, PictureMost);
            }
            return null;
        }
        catch (Exception e) when (e is not OutOfMemoryException)
        {
            return null;                                    // (not fetched, or damaged: no picture)
        }
    }

    public async Task<NetPage> PutAsync(string folder, string name, byte[] bytes, CancellationToken cancel)
    {
        var page = await Put(connector, folder, name, bytes, cancel);
        return page with { Markdown = Fit(page.Markdown) };
    }

    // Into the FTP folder (a file's address: its folder), then the folder listed again, the file named first
    private static async Task<NetPage> Put(INetConnector net, string url, string name, byte[] bytes, CancellationToken cancel)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        timeout.CancelAfter(PutTimeout);
        try
        {
            url = Normalise(url);
            if (!Uri.TryCreate(url, UriKind.Absolute, out var uri) || uri.Scheme != "ftp")
                return Problem(url, "Not an FTP folder", "Files can be sent only into an FTP folder.");
            var path = Uri.UnescapeDataString(uri.AbsolutePath);
            var folder = path[..(path.LastIndexOf('/') + 1)];
            var folderUrl = new Uri(uri, Uri.EscapeDataString(folder).Replace("%2F", "/")).AbsoluteUri;
            using var ftp = new FtpClient(net);
            await ftp.Connect(uri, timeout.Token);
            if (await ftp.Command("CWD " + folder, timeout.Token) / 100 != 2) return Problem(folderUrl, "Not there", Escape(ftp.Last));
            if (!await ftp.Store(name, bytes, timeout.Token)) return Problem(folderUrl, "Not sent", Escape(ftp.Last));
            var entries = await ftp.List(timeout.Token);
            return new NetPage(folderUrl, NetPageKind.Page,
                $"*{Escape(name)}, {Size(bytes.Length)}, was sent here.*\n\n" + FtpListing(new Uri(folderUrl), entries) + UploadLink);
        }
        catch (OperationCanceledException) when (!cancel.IsCancellationRequested)
        {
            return Problem(url, "No answer", "The server did not answer in time.");
        }
        catch (Exception e) when (e is SocketException or IOException or System.Security.Authentication.AuthenticationException
                                      or PlatformNotSupportedException or InvalidOperationException or System.Net.WebSockets.WebSocketException)
        {
            return Problem(url, "Could not send it", e.Message);
        }
    }

    // Under an FTP folder: the browser's own link to send a file there
    public const string UploadLink = "\n- [Upload a file here...](nova:upload)\n";

    /// <summary>An address as typed made whole: https:// if it says nothing (the web), a / after a server alone.</summary>
    public static string Normalise(string url)
    {
        url = url.Trim();
        if (!url.Contains("://")) url = "https://" + url;
        var host = url.IndexOf("://", StringComparison.Ordinal) + 3;
        if (url.IndexOf('/', host) < 0) url += "/";
        return url;
    }

    /// <summary>The address with its search's text: Gemini's after ?, Gopher's after a tab (%09), a web form's as its field
    /// (named after <see cref="HtmlPages.Ask"/> in the address's fragment).</summary>
    public static string WithQuery(string url, string query)
    {
        if (url.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || url.StartsWith("https://", StringComparison.OrdinalIgnoreCase))
        {
            var ask = url.IndexOf("#" + HtmlPages.Ask, StringComparison.Ordinal);
            if (ask < 0) return url;
            var head = url[..ask];
            return head + (head.Contains('?') ? "&" : "?") + url[(ask + 1 + HtmlPages.Ask.Length)..] + "=" + Uri.EscapeDataString(query).Replace("%20", "+");
        }
        if (url.StartsWith("gopher://", StringComparison.OrdinalIgnoreCase))
        {
            var tab = url.IndexOf("%09", StringComparison.Ordinal);
            return (tab >= 0 ? url[..tab] : url) + "%09" + Uri.EscapeDataString(query);
        }
        var q = url.IndexOf('?');
        return (q >= 0 ? url[..q] : url) + "?" + Uri.EscapeDataString(query).Replace("+", "%2B");
    }

    // ── Gemini ───────────────────────────────────────────────────────────────

    private static async Task<(int Status, string Meta, byte[] Body)> Gemini(INetConnector net, Uri uri, CancellationToken cancel)
    {
        // Gemini's servers sign their own certificates: trusted as they are (no lists of who signs what)
        await using var tls = await net.ConnectAsync(uri.IdnHost, uri.Port > 0 ? uri.Port : 1965, tls: true, anyCertificate: true, cancel);
        var request = Encoding.UTF8.GetBytes(uri.AbsoluteUri + "\r\n");
        await tls.WriteAsync(request, cancel);
        var all = await ReadAll(tls, cancel);
        var end = Array.IndexOf(all, (byte)'\n');
        if (end < 0) return (40, "The server's answer had no header", []);
        var header = Encoding.UTF8.GetString(all, 0, end).TrimEnd('\r');
        var status = header.Length >= 2 && char.IsAsciiDigit(header[0]) && char.IsAsciiDigit(header[1]) ? (header[0] - '0') * 10 + header[1] - '0' : 40;
        var meta = header.Length > 3 ? header[3..].Trim() : "";
        return (status, meta, all[(end + 1)..]);
    }

    private static NetPage GeminiPage(Uri uri, int status, string meta, byte[] body)
    {
        var url = uri.AbsoluteUri;
        switch (status / 10)
        {
            case 1:
                return new NetPage(url, status == 11 ? NetPageKind.Secret : NetPageKind.Input,
                    "# " + Escape(uri.Host) + "\n\n" + Escape(meta.Length > 0 ? meta : "It asks for a text.") + "\n");
            case 2:
                var mime = meta.Length > 0 ? meta : "text/gemini";
                var type = mime.Split(';')[0].Trim().ToLowerInvariant();
                if (type == "text/gemini") return new NetPage(url, NetPageKind.Page, FromGemtext(Decode(body, mime), uri));
                if (type.StartsWith("text/")) return new NetPage(url, NetPageKind.Page, Plain(Decode(body, mime)));
                return new NetPage(url, NetPageKind.File, "", body, FileNameOf(uri, type));
            case 6:
                return Problem(url, "A certificate is asked for", "This page wants a client certificate, which the browser does not have. " + Escape(meta));
            default:
                return Problem(url, $"Error {status}", Escape(meta.Length > 0 ? meta : "The server said no."));
        }
    }

    // ── The web ──────────────────────────────────────────────────────────────

    // A web server's answer as a page: its HTML made Markdown, a plain text as it is, anything else a file to keep
    private static string TypeOf(HttpAnswer answer)
    {
        var type = answer.Type.Split(';')[0].Trim().ToLowerInvariant();
        return type.Length > 0 ? type : LooksLikeHtml(answer.Body) ? "text/html" : "application/octet-stream";
    }

    private static bool IsHtml(HttpAnswer answer) => TypeOf(answer) is "text/html" or "application/xhtml+xml";

    private static NetPage WebPage(Uri uri, HttpAnswer answer)
    {
        var url = uri.AbsoluteUri;
        var type = TypeOf(answer);
        var html = IsHtml(answer);
        if (answer.Status is < 200 or >= 300)
        {
            var why = answer.Status switch
            {
                401 or 407 => "The page asks for a name and a password, which the browser cannot give it.",
                403 => "The server does not let the browser read this page.",
                404 or 410 => "There is no page at this address.",
                429 => "The server says it has been asked too often: try again in a while.",
                >= 500 => "The server could not answer: something is wrong at its end.",
                _ => "The server did not give the page.",
            };
            var said = html && answer.Body.Length > 0 ? "\n\n---\n\n" + HtmlPages.ToMarkdown(HtmlPages.Text(answer.Body, answer.Type), uri) : "";
            return Problem(url, $"Error {answer.Status}", why + (answer.Reason.Length > 0 ? " (" + Escape(answer.Reason) + ")" : "") + said);
        }
        if (html) return new NetPage(url, NetPageKind.Page, HtmlPages.ToMarkdown(HtmlPages.Text(answer.Body, answer.Type), uri));
        if (type.StartsWith("text/") || type is "application/json" or "application/xml" or "application/rss+xml" or "application/atom+xml" or "application/javascript")
            return new NetPage(url, NetPageKind.Page, Plain(HtmlPages.Text(answer.Body, answer.Type)));
        return new NetPage(url, NetPageKind.File, "", answer.Body, FileNameOf(uri, type));
    }

    private static bool LooksLikeHtml(byte[] body)
    {
        var start = Encoding.Latin1.GetString(body, 0, Math.Min(body.Length, 512)).TrimStart('\uFEFF', ' ', '\r', '\n', '\t');
        return start.StartsWith("<!doctype html", StringComparison.OrdinalIgnoreCase) || start.StartsWith("<html", StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>Gemtext made Markdown: each text line a paragraph, => links a list of whole URLs, ``` as it is.</summary>
    public static string FromGemtext(string text, Uri base_)
    {
        var md = new StringBuilder();
        var pre = false;
        foreach (var raw in text.Replace("\r", "").Split('\n'))
        {
            if (raw.StartsWith("```"))
            {
                pre = !pre;
                md.Append(pre ? "\n```\n" : "```\n\n");
                continue;
            }
            if (pre) { md.Append(raw.Replace("```", "'''")).Append('\n'); continue; }
            var line = raw.TrimEnd();
            if (line.StartsWith("=>"))
            {
                var rest = line[2..].Trim();
                var cut = rest.IndexOfAny([' ', '\t']);
                var target = cut < 0 ? rest : rest[..cut];
                var label = cut < 0 ? "" : rest[cut..].Trim();
                if (target.Length == 0) continue;
                var whole = Resolve(base_, target) ?? target;
                md.Append(Link(label.Length > 0 ? label : target, whole)).Append('\n');
            }
            else if (line.StartsWith('#'))
            {
                var level = line.TakeWhile(c => c == '#').Count();
                md.Append('\n').Append(new string('#', Math.Min(level, 3))).Append(' ').Append(Escape(line[level..].Trim())).Append("\n\n");
            }
            else if (line.StartsWith("* ")) md.Append("- ").Append(Escape(line[2..])).Append('\n');
            else if (line.StartsWith('>')) md.Append("> ").Append(Escape(line[1..].TrimStart())).Append("\n\n");
            else if (line.Length == 0) md.Append('\n');
            else md.Append(Escape(line)).Append("\n\n");
        }
        if (pre) md.Append("```\n");
        return md.ToString();
    }

    // ── Gopher ───────────────────────────────────────────────────────────────

    private static async Task<byte[]> Gopher(INetConnector net, Uri uri, CancellationToken cancel)
    {
        await using var stream = await net.ConnectAsync(uri.IdnHost, uri.Port > 0 ? uri.Port : 70, false, false, cancel);
        var (_, selector, search) = GopherParts(uri);
        var request = Encoding.UTF8.GetBytes(selector + (search is null ? "" : "\t" + search) + "\r\n");
        await stream.WriteAsync(request, cancel);
        return await ReadAll(stream, cancel);
    }

    /// <summary>A gopher:// address's item type (1, a menu, if it has none), selector and search.</summary>
    public static (char Type, string Selector, string? Search) GopherParts(Uri uri)
    {
        var path = Uri.UnescapeDataString(uri.AbsolutePath + uri.Query);
        var type = path.Length > 1 ? path[1] : '1';
        var selector = path.Length > 2 ? path[2..] : "";
        string? search = null;
        var tab = selector.IndexOf('\t');
        if (tab >= 0) (selector, search) = (selector[..tab], selector[(tab + 1)..]);
        return (type, selector, search);
    }

    private static NetPage GopherPage(Uri uri, byte[] body)
    {
        var (type, selector, search) = GopherParts(uri);
        var url = uri.AbsoluteUri;
        switch (type)
        {
            case '1':
                return new NetPage(url, NetPageKind.Page, FromGopherMenu(Decode(body, null)));
            case '7':
                if (search is null) return new NetPage(url, NetPageKind.Input, "# " + Escape(uri.Host) + "\n\nA search: what is it to look for?\n");
                return new NetPage(url, NetPageKind.Page, FromGopherMenu(Decode(body, null)));
            case '0':
                return new NetPage(url, NetPageKind.Page, Plain(Unstuff(Decode(body, null))));
            case 'h':
                return new NetPage(url, NetPageKind.Page, Plain(Decode(body, null)));
            default:
                return new NetPage(url, NetPageKind.File, "", body, FileNameOf(uri, null, selector));
        }
    }

    /// <summary>A Gopher menu made Markdown: its texts (i) as they are, each item a link to its whole URL.</summary>
    public static string FromGopherMenu(string text)
    {
        var md = new StringBuilder();
        var info = false;
        foreach (var raw in text.Replace("\r", "").Split('\n'))
        {
            if (raw == ".") break;
            if (raw.Length == 0) continue;
            var f = raw[1..].Split('\t');
            var (type, show) = (raw[0], f[0]);
            if (type is 'i' or '3' || f.Length < 4)
            {
                if (!info) md.Append("\n```\n");
                info = true;
                md.Append((type is 'i' or '3' ? show : raw).Replace("```", "'''")).Append('\n');
                continue;
            }
            if (info) md.Append("```\n\n");
            info = false;
            var (selector, host, port) = (f[1], f[2], f[3].Trim());
            string target;
            if (type == 'h' && selector.StartsWith("URL:")) target = selector[4..];
            else target = $"gopher://{host}{(port is "70" or "" ? "" : ":" + port)}/{type}{EscapePath(selector)}";
            md.Append(Link(show.Length > 0 ? show : target, target, Kind(type))).Append('\n');
        }
        if (info) md.Append("```\n");
        return md.ToString();
    }

    private static string Kind(char type) => type switch
    {
        '1' => "",
        '0' => "",
        '7' => " (search)",
        'h' => " (web)",
        '9' or '5' or 's' or ';' => " (file)",
        'g' or 'I' or 'p' => " (picture)",
        _ => "",
    };

    /// <summary>A Gopher text's lines, a line of one dot at its end left out and .. made . again.</summary>
    private static string Unstuff(string text)
    {
        var lines = text.Replace("\r", "").Split('\n').ToList();
        var end = lines.IndexOf(".");
        if (end >= 0) lines.RemoveRange(end, lines.Count - end);
        return string.Join('\n', lines.Select(l => l.StartsWith("..") ? l[1..] : l));
    }

    // ── FTP ──────────────────────────────────────────────────────────────────

    private static readonly string[] TextKinds = [".txt", ".md", ".gmi", ".nfo", ".diz", ".readme", ".asc", ".s", ".asm", ".bas", ".i", ".log", ".me", ".1st"];

    /// <summary>
    /// An FTP address: a folder (the server goes into it) listed as links, folders first; a text shown;
    /// another file fetched, to be saved. Anonymous unless the address has a name and a password.
    /// </summary>
    private static async Task<NetPage> Ftp(INetConnector net, Uri uri, CancellationToken cancel)
    {
        using var ftp = new FtpClient(net);
        await ftp.Connect(uri, cancel);
        var path = Uri.UnescapeDataString(uri.AbsolutePath);
        var name = path.TrimEnd('/');
        var leaf = name[(name.LastIndexOf('/') + 1)..];
        if (path.EndsWith('/') || await ftp.Command("CWD " + (path.Length == 0 ? "/" : path), cancel) / 100 == 2)
        {
            if (path.EndsWith('/') && path != "/" && await ftp.Command("CWD " + path, cancel) / 100 != 2)
                return Problem(uri.AbsoluteUri, "Not there", Escape(ftp.Last));
            var entries = await ftp.List(cancel);
            var folder = uri.GetLeftPart(UriPartial.Path);
            if (!folder.EndsWith('/')) folder += "/";
            return new NetPage(folder, NetPageKind.Page, FtpListing(new Uri(folder), entries) + UploadLink);
        }
        var bytes = await ftp.Retrieve(path, cancel);
        if (bytes is null) return Problem(uri.AbsoluteUri, "Not fetched", Escape(ftp.Last));
        return FilePage(uri, bytes);
    }

    /// <summary>A file fetched from a folder (FTP's, SFTP's): a text shown, another kept to be saved.</summary>
    public static NetPage FilePage(Uri uri, byte[] bytes)
    {
        var leaf = Uri.UnescapeDataString(uri.AbsolutePath.TrimEnd('/'));
        leaf = leaf[(leaf.LastIndexOf('/') + 1)..];
        if (TextKinds.Contains(Path.GetExtension(leaf).ToLowerInvariant()) || leaf.StartsWith("readme", StringComparison.OrdinalIgnoreCase))
            return new NetPage(uri.AbsoluteUri, NetPageKind.Page, "# " + Escape(leaf) + "\n\n" + Plain(Decode(bytes, null)));
        return new NetPage(uri.AbsoluteUri, NetPageKind.File, "", bytes, FileNameOf(uri, null));
    }

    /// <summary>What went wrong, as a page: its title and its text (Markdown).</summary>
    public static NetPage ProblemPage(string url, string title, string text) => Problem(url, title, text);

    /// <summary>An FTP folder's entries made Markdown: up, then its folders, then its files with their sizes.</summary>
    public static string FtpListing(Uri folder, IEnumerable<(string Name, bool IsDir, long Size)> entries)
    {
        var md = new StringBuilder("# " + Escape(folder.Host + Uri.UnescapeDataString(folder.AbsolutePath)) + "\n\n");
        if (folder.AbsolutePath != "/") md.Append(Link("..", new Uri(folder, "..").AbsoluteUri)).Append('\n');
        foreach (var (name, isDir, size) in entries.Where(e => e.Name is not ("." or "..")).OrderBy(e => !e.IsDir).ThenBy(e => e.Name, StringComparer.OrdinalIgnoreCase))
        {
            var target = new Uri(folder, Uri.EscapeDataString(name) + (isDir ? "/" : "")).AbsoluteUri;
            md.Append(Link(isDir ? name + "/" : name, target, isDir ? "" : $" ({Size(size)})")).Append('\n');
        }
        return md.ToString();
    }

    /// <summary>A size as people say it: 983 bytes, 12.4 KB, 3.1 MB.</summary>
    public static string SizeText(long bytes) => Size(bytes);

    private static string Size(long bytes) => bytes switch
    {
        < 1024 => $"{bytes} bytes",
        < 1024 * 1024 => string.Create(System.Globalization.CultureInfo.InvariantCulture, $"{bytes / 1024.0:0.#} KB"),
        _ => string.Create(System.Globalization.CultureInfo.InvariantCulture, $"{bytes / (1024.0 * 1024):0.#} MB"),
    };

    /// <summary>Just enough of FTP: logged in, passive data connections (EPSV, else PASV), MLSD or LIST, RETR.</summary>
    private sealed class FtpClient(INetConnector net) : IDisposable
    {
        private StreamReader? _reader;
        private Stream? _stream;
        private string _host = "";
        public string Last { get; private set; } = "";

        public async Task Connect(Uri uri, CancellationToken cancel)
        {
            _host = uri.IdnHost;
            _stream = await net.ConnectAsync(_host, uri.Port > 0 ? uri.Port : 21, false, false, cancel);
            _reader = new StreamReader(_stream, Encoding.Latin1);
            if (await Reply(cancel) / 100 != 2) throw new IOException("The server did not greet: " + Last);
            var (user, password) = ("anonymous", "nova68@");
            if (uri.UserInfo.Length > 0)
            {
                var parts = uri.UserInfo.Split(':', 2);
                user = Uri.UnescapeDataString(parts[0]);
                password = parts.Length > 1 ? Uri.UnescapeDataString(parts[1]) : "";
            }
            var code = await Command("USER " + user, cancel);
            if (code / 100 == 3) code = await Command("PASS " + password, cancel);
            if (code / 100 != 2) throw new IOException("Not logged in: " + Last);
            await Command("TYPE I", cancel);
            await Command("OPTS UTF8 ON", cancel);
        }

        public async Task<int> Command(string line, CancellationToken cancel)
        {
            await _stream!.WriteAsync(Encoding.UTF8.GetBytes(line + "\r\n"), cancel);
            return await Reply(cancel);
        }

        // A reply: its code, its text in Last (a reply of many lines read to its last, "123 …")
        private async Task<int> Reply(CancellationToken cancel)
        {
            var line = await _reader!.ReadLineAsync(cancel) ?? throw new IOException("The server closed the connection");
            Last = line.Length > 4 ? line[4..] : line;
            if (line.Length < 3 || !int.TryParse(line[..3], out var code)) return 0;
            if (line.Length > 3 && line[3] == '-')
            {
                var end = line[..3] + " ";
                while ((line = await _reader.ReadLineAsync(cancel)) is not null && !line.StartsWith(end)) { }
                if (line is not null) Last = line.Length > 4 ? line[4..] : line;
            }
            return code;
        }

        // Where to make a passive data connection (EPSV, else PASV), or null
        private async Task<int?> PassivePort(CancellationToken cancel)
        {
            if (await Command("EPSV", cancel) == 229 && Last.Split('|') is { Length: >= 4 } e && int.TryParse(e[3], out var port)) return port;
            if (await Command("PASV", cancel) == 227 && System.Text.RegularExpressions.Regex.Match(Last, @"(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)") is { Success: true } m)
                return int.Parse(m.Groups[5].Value) * 256 + int.Parse(m.Groups[6].Value);       // (its address: the server's own, as NAT may lie)
            return null;
        }

        // A passive data connection, then the command that sends on it → what came, or null
        private async Task<byte[]?> Data(string command, CancellationToken cancel)
        {
            if (await PassivePort(cancel) is not { } port) return null;
            int code;
            byte[] bytes;
            await using (var data = await net.ConnectAsync(_host, port, false, false, cancel))
            {
                code = await Command(command, cancel);
                if (code / 100 != 1 && code / 100 != 2) return null;
                bytes = await ReadAll(data, cancel);
            }
            if (code / 100 == 1 && await Reply(cancel) / 100 != 2) return null;
            return bytes;
        }

        public Task<byte[]?> Retrieve(string path, CancellationToken cancel) => Data("RETR " + path, cancel);

        /// <summary>The bytes sent as the file <paramref name="name"/> in the folder it is in: true if the server took them.</summary>
        public async Task<bool> Store(string name, byte[] bytes, CancellationToken cancel)
        {
            if (await PassivePort(cancel) is not { } port) return false;
            int code;
            await using (var data = await net.ConnectAsync(_host, port, false, false, cancel))
            {
                code = await Command("STOR " + name, cancel);
                if (code / 100 != 1 && code / 100 != 2) return false;
                await data.WriteAsync(bytes, cancel);
                await data.FlushAsync(cancel);
            }
            return code / 100 != 1 || await Reply(cancel) / 100 == 2;
        }

        public async Task<List<(string Name, bool IsDir, long Size)>> List(CancellationToken cancel)
        {
            var found = new List<(string, bool, long)>();
            if (await Data("MLSD", cancel) is { } mlsd)
            {
                foreach (var line in Lines(mlsd))
                {
                    var space = line.IndexOf(' ');
                    if (space < 0) continue;
                    var facts = line[..space].Split(';', StringSplitOptions.RemoveEmptyEntries)
                        .Select(f => f.Split('=', 2)).Where(f => f.Length == 2).ToDictionary(f => f[0].ToLowerInvariant(), f => f[1].ToLowerInvariant());
                    var type = facts.GetValueOrDefault("type", "file");
                    if (type is "cdir" or "pdir") continue;
                    found.Add((line[(space + 1)..], type is "dir" || type.StartsWith("os.unix=slink"), long.TryParse(facts.GetValueOrDefault("size"), out var size) ? size : 0));
                }
                return found;
            }
            if (await Data("LIST", cancel) is not { } list) throw new IOException("The folder could not be listed: " + Last);
            foreach (var line in Lines(list))
            {
                // drwxr-xr-x  2 owner group  4096 Jan  1 12:00 name  (a link: name -> where)
                var f = line.Split(' ', 9, StringSplitOptions.RemoveEmptyEntries);
                if (f.Length < 9 || line.StartsWith("total")) continue;
                var name = f[8];
                var arrow = name.IndexOf(" -> ", StringComparison.Ordinal);
                if (arrow >= 0) name = name[..arrow];
                found.Add((name, line[0] is 'd' or 'l', long.TryParse(f[4], out var size) ? size : 0));
            }
            return found;
        }

        private static IEnumerable<string> Lines(byte[] bytes) =>
            Decode(bytes, null).Replace("\r", "").Split('\n', StringSplitOptions.RemoveEmptyEntries);

        public void Dispose()
        {
            try { _stream?.Write(Encoding.ASCII.GetBytes("QUIT\r\n")); } catch { }
            _stream?.Dispose();
        }
    }

    // ── Both ─────────────────────────────────────────────────────────────────

    private static async Task<byte[]> ReadAll(Stream stream, CancellationToken cancel)
    {
        using var all = new MemoryStream();
        var buffer = new byte[65536];
        int n;
        while ((n = await stream.ReadAsync(buffer, cancel)) > 0)
        {
            all.Write(buffer, 0, n);
            if (all.Length > MaxBytes) break;
        }
        return all.ToArray();
    }

    /// <summary>A text as UTF-8 (Latin-1 if it is not, or if its type says so).</summary>
    private static string Decode(byte[] body, string? mime)
    {
        if (mime is not null && mime.Contains("charset=", StringComparison.OrdinalIgnoreCase)
            && !mime.Contains("utf-8", StringComparison.OrdinalIgnoreCase) && !mime.Contains("us-ascii", StringComparison.OrdinalIgnoreCase))
            return Encoding.Latin1.GetString(body);
        try { return new UTF8Encoding(false, true).GetString(body); }
        catch (DecoderFallbackException) { return Encoding.Latin1.GetString(body); }
    }

    /// <summary>A plain text: as code, each letter as wide as the others.</summary>
    private static string Plain(string text) => "```\n" + text.Replace("\r", "").Replace("```", "'''").TrimEnd('\n') + "\n```\n";

    private static NetPage Problem(string url, string title, string text) =>
        new(url, NetPageKind.Page, "# " + title + "\n\n" + text + "\n");

    private static string? Resolve(Uri base_, string target)
    {
        if (target.Contains("://") || target.StartsWith("mailto:")) return target;
        return Uri.TryCreate(base_, target, out var whole) ? whole.AbsoluteUri : null;
    }

    private static string EscapePath(string selector) =>
        string.Concat(selector.Select(c => c is ' ' or '\t' or '%' or '?' or '#' or ')' || c < ' ' ? Uri.EscapeDataString(c.ToString()) : c.ToString()));

    /// <summary>A link as Markdown: [label](url), the label's ] and the URL's ) and spaces kept out of the way.</summary>
    private static string Link(string label, string url, string kind = "") =>
        "- [" + Escape(label).Replace("]", ")") + kind + "](" + url.Replace(")", "%29").Replace(" ", "%20") + ")";

    /// <summary>A text Markdown shows as it is: its * ` [ \ escaped, and what would start a list, a heading … at its start.</summary>
    public static string Escape(string text)
    {
        var sb = new StringBuilder(text.Length + 8);
        foreach (var c in text)
        {
            if (c is '\\' or '*' or '`' or '[') sb.Append('\\');
            if (c is '\t') { sb.Append("    "); continue; }
            sb.Append(c);
        }
        if (sb.Length > 0 && (sb[0] is '#' or '|' or '>' or '-' or '!' or '+' or (>= '0' and <= '9'))) sb.Insert(0, '\\');
        return sb.ToString();
    }

    /// <summary>
    /// A text in the letters NovaOS's font has (ASCII and åäöÅÄÖéü): quotes, dashes, dots, boxes'
    /// lines and the like made their ASCII look-alikes, accents left off, the rest a ?.
    /// </summary>
    public static string Fit(string text)
    {
        const string kept = "åäöÅÄÖéü\u00A0";
        var sb = new StringBuilder(text.Length);
        foreach (var rune in text.EnumerateRunes())
        {
            var v = rune.Value;
            if (v is 10 or 13 or 9 || v >= 32 && v < 127) { sb.Append((char)v); continue; }
            if (v < 0x10000 && kept.Contains((char)v)) { sb.Append((char)v); continue; }
            var look = v switch
            {
                0x2018 or 0x2019 or 0x201A or 0x2032 or 0xB4 or 0x60 => "'",
                0x201C or 0x201D or 0x201E or 0x2033 or 0xAB or 0xBB => "\"",
                0x2010 or 0x2011 or 0x2012 or 0x2013 or 0x2014 or 0x2015 or 0x2212 => "-",
                0x2026 => "...",
                0x2022 or 0x2023 or 0x25CF or 0x25E6 or 0x2043 or 0xB7 => "*",
                0x2192 or 0x21D2 or 0x27F6 => "->",
                0x2190 or 0x21D0 => "<-",
                0xA9 => "(c)",
                0xAE => "(R)",
                0x2122 => "(TM)",
                0xD7 => "x",
                0xA0 or 0x2002 or 0x2003 or 0x2009 or 0x200A or 0x202F => " ",
                0x200B or 0x200C or 0x200D or 0xFEFF or 0xAD => "",
                >= 0x2500 and <= 0x257F => Box(v),
                >= 0x2580 and <= 0x259F => "#",
                _ => null,
            };
            if (look is not null) { sb.Append(look); continue; }
            var bare = rune.ToString().Normalize(NormalizationForm.FormD);      // é stays; ã → a
            var first = bare.Length > 0 ? bare[0] : '?';
            sb.Append(first is >= ' ' and < (char)127 ? first : '?');
        }
        return sb.ToString();
    }

    // A box's line: ─ -, │ |, the corners and crossings +
    private static string Box(int v) => v switch
    {
        0x2500 or 0x2501 or 0x2504 or 0x2505 or 0x2508 or 0x2509 or 0x254C or 0x254D or 0x2550 => "-",
        0x2502 or 0x2503 or 0x2506 or 0x2507 or 0x250A or 0x250B or 0x254E or 0x254F or 0x2551 => "|",
        _ => "+",
    };

    /// <summary>A name to save a file under: its address's last part, or one made from its kind.</summary>
    private static string FileNameOf(Uri uri, string? mime, string? selector = null)
    {
        var name = Path.GetFileName((selector ?? Uri.UnescapeDataString(uri.AbsolutePath)).TrimEnd('/'));
        name = string.Concat(name.Select(c => Path.GetInvalidFileNameChars().Contains(c) || c is ':' or '\\' ? '_' : c));
        if (name.Length == 0 || name.StartsWith('.')) name = uri.Host + "-download";
        if (!Path.HasExtension(name) && mime is not null)
            name += mime switch
            {
                "image/png" => ".png",
                "image/jpeg" => ".jpg",
                "image/gif" => ".gif",
                "audio/mpeg" => ".mp3",
                "application/zip" => ".zip",
                "application/pdf" => ".pdf",
                _ => "",
            };
        return name.Length > 50 ? name[^50..] : name;
    }
}
