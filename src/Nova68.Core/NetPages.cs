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
}

/// <summary>A page fetched: where it ended up (after redirects), what it is, its Markdown, and a file's bytes and name.</summary>
public sealed record NetPage(string Url, NetPageKind Kind, string Markdown, byte[]? Bytes = null, string? FileName = null);

/// <summary>Fetches pages from the net for NovaOS's browser (NETGET). Set on <see cref="HostInterface.Net"/> by the host.</summary>
public interface INetPages
{
    /// <summary>The page at <paramref name="url"/>, with <paramref name="query"/> (null none) as its search's text.
    /// What went wrong is a page too.</summary>
    Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel);
}

/// <summary>
/// Gemini (TLS, port 1965) and Gopher (port 70) pages fetched and made the Markdown NovaOS's Help and
/// Browser lay out: Gemtext's lines and a Gopher menu's items, links made whole URLs.
/// </summary>
public sealed class NetPages : INetPages
{
    public const int MaxBytes = 8 << 20;
    private const int MaxRedirects = 5;
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(20);

    public async Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel)
    {
        var page = await Fetch(url, query, cancel);
        return page with { Markdown = Fit(page.Markdown) };
    }

    private static async Task<NetPage> Fetch(string url, string? query, CancellationToken cancel)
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
                        var (status, meta, body) = await Gemini(uri, timeout.Token);
                        if (status / 10 == 3)
                        {
                            if (hop >= MaxRedirects) return Problem(url, "Too many redirects", "It kept sending the browser elsewhere.");
                            url = Resolve(uri, meta) ?? url;
                            continue;
                        }
                        return GeminiPage(uri, status, meta, body);
                    case "gopher":
                        return GopherPage(uri, await Gopher(uri, timeout.Token));
                    default:
                        return Problem(url, "Not here", $"Only **gemini://** and **gopher://** pages can be read here, not {uri.Scheme}:// ones.\n\n```\n{url}\n```");
                }
            }
        }
        catch (OperationCanceledException) when (!cancel.IsCancellationRequested)
        {
            return Problem(url, "No answer", "The server did not answer in time.");
        }
        catch (Exception e) when (e is SocketException or IOException or System.Security.Authentication.AuthenticationException
                                      or PlatformNotSupportedException or InvalidOperationException)
        {
            return Problem(url, "Could not connect", e.Message);
        }
    }

    /// <summary>An address as typed made whole: gemini:// if it says nothing, a / after a server alone.</summary>
    public static string Normalise(string url)
    {
        url = url.Trim();
        if (!url.Contains("://")) url = "gemini://" + url;
        var host = url.IndexOf("://", StringComparison.Ordinal) + 3;
        if (url.IndexOf('/', host) < 0) url += "/";
        return url;
    }

    /// <summary>The address with its search's text: Gemini's after ?, Gopher's after a tab (%09).</summary>
    public static string WithQuery(string url, string query)
    {
        if (url.StartsWith("gopher://", StringComparison.OrdinalIgnoreCase))
        {
            var tab = url.IndexOf("%09", StringComparison.Ordinal);
            return (tab >= 0 ? url[..tab] : url) + "%09" + Uri.EscapeDataString(query);
        }
        var q = url.IndexOf('?');
        return (q >= 0 ? url[..q] : url) + "?" + Uri.EscapeDataString(query).Replace("+", "%2B");
    }

    // ── Gemini ───────────────────────────────────────────────────────────────

    private static async Task<(int Status, string Meta, byte[] Body)> Gemini(Uri uri, CancellationToken cancel)
    {
        using var tcp = new TcpClient();
        await tcp.ConnectAsync(uri.Host, uri.Port > 0 ? uri.Port : 1965, cancel);
        // Gemini's servers sign their own certificates: trusted as they are (no lists of who signs what)
        await using var tls = new SslStream(tcp.GetStream(), false, (_, _, _, _) => true);
        await tls.AuthenticateAsClientAsync(new SslClientAuthenticationOptions { TargetHost = uri.IdnHost }, cancel);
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
                return new NetPage(url, NetPageKind.Input, "# " + Escape(uri.Host) + "\n\n" + Escape(meta.Length > 0 ? meta : "It asks for a text.") + "\n");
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

    private static async Task<byte[]> Gopher(Uri uri, CancellationToken cancel)
    {
        using var tcp = new TcpClient();
        await tcp.ConnectAsync(uri.Host, uri.Port > 0 ? uri.Port : 70, cancel);
        var stream = tcp.GetStream();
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
