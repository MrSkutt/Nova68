using System.Globalization;
using System.IO.Compression;
using System.Net;
using System.Text;

namespace Nova68.Core;

/// <summary>A server's answer to an HTTP request: its status, its headers (names in any case) and its body, unpacked.</summary>
public sealed record HttpAnswer(int Status, string Reason, IReadOnlyDictionary<string, string> Headers, byte[] Body)
{
    /// <summary>The body's kind, as the server names it ("text/html; charset=utf-8"), or "".</summary>
    public string Type => Headers.TryGetValue("content-type", out var type) ? type : "";
}

/// <summary>
/// The web for NovaOS's Browser: a page fetched over HTTP (through the same connector as Gemini's, so through a
/// relay too), and its HTML made the Markdown Help and Browser lay out. The text is text: headings, paragraphs,
/// lists, quotes, code and tables, each link a whole address; a picture is a line of its own, ![its caption](its address), in a link. A
/// form that searches is a link that asks for the text. No scripts are run, no styles followed and no cookies
/// kept, so a page that is made by its scripts is empty here.
/// </summary>
public static class HtmlPages
{
    /// <summary>What the browser calls itself to a server.</summary>
    public const string Agent = "Mozilla/5.0 (compatible; Nova 68 Browser)";

    /// <summary>
    /// In an address's fragment: the page asks for a text first, sent as the field named after it
    /// (https://host/search?lang=en#nova-ask=q, and the text typed: https://host/search?lang=en&amp;q=the+text).
    /// </summary>
    public const string Ask = "nova-ask=";

    /// <summary>As many links as the Markdown's layout keeps (markdown.i's LINKS_MAX): those after are text.</summary>
    public const int MaxLinks = 600;

    /// <summary>As many of a page's pictures are drawn in it; those after them are their captions, as links.</summary>
    public const int MaxPictures = 40;

    /// <summary>A link's address at most (markdown.i's LINK_SIZE, less its end): a longer one is text.</summary>
    public const int MaxAddress = 500;

    // ── HTTP ─────────────────────────────────────────────────────────────────

    /// <summary>GET, over a connection of its own that is closed after: the answer, its body whole (or its first <paramref name="maxBytes"/>).</summary>
    public static async Task<HttpAnswer> Get(INetConnector net, Uri uri, int maxBytes, CancellationToken cancel, string? accept = null)
    {
        var tls = uri.Scheme == "https";
        await using var stream = await net.ConnectAsync(uri.IdnHost, uri.Port > 0 ? uri.Port : tls ? 443 : 80, tls, false, cancel);
        var host = uri.IsDefaultPort ? uri.IdnHost : uri.IdnHost + ":" + uri.Port;
        var request = "GET " + uri.PathAndQuery + " HTTP/1.1\r\nHost: " + host + "\r\nUser-Agent: " + Agent
                      + "\r\nAccept: " + (accept ?? "text/html,application/xhtml+xml,text/plain;q=0.9,*/*;q=0.5") + "\r\nAccept-Encoding: gzip\r\nConnection: close\r\n\r\n";
        await stream.WriteAsync(Encoding.ASCII.GetBytes(request), cancel);
        await stream.FlushAsync(cancel);

        var reader = new Reader(stream, cancel);
        int status;
        string reason;
        Dictionary<string, string> headers;
        do
        {
            var first = await reader.Line() ?? throw new IOException("The server closed the connection without an answer.");
            var parts = first.Split(' ', 3);
            if (parts.Length < 2 || !parts[0].StartsWith("HTTP/", StringComparison.Ordinal) || !int.TryParse(parts[1], out status))
                throw new IOException("The server's answer is not a web server's.");
            reason = parts.Length > 2 ? parts[2].Trim() : "";
            headers = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            for (var n = 0; n < 400; n++)
            {
                var line = await reader.Line();
                if (string.IsNullOrEmpty(line)) break;
                var colon = line.IndexOf(':');
                if (colon > 0) headers[line[..colon].Trim()] = line[(colon + 1)..].Trim();
            }
        } while (status is >= 100 and < 200);                   // (103 Early Hints and the like: the answer follows)

        var body = new MemoryStream();
        if (status is 204 or 304) { }
        else if (headers.TryGetValue("transfer-encoding", out var coding) && coding.Contains("chunked", StringComparison.OrdinalIgnoreCase))
        {
            while (body.Length < maxBytes)
            {
                var size = await reader.Line();
                if (size is null) break;
                var semi = size.IndexOf(';');
                if (semi >= 0) size = size[..semi];
                if (!long.TryParse(size.Trim(), NumberStyles.HexNumber, CultureInfo.InvariantCulture, out var chunk) || chunk <= 0) break;
                await reader.Bytes(body, chunk, maxBytes);
                await reader.Line();                            // (the line's end after the chunk)
            }
        }
        else if (headers.TryGetValue("content-length", out var length) && long.TryParse(length, out var count) && count >= 0)
            await reader.Bytes(body, count, maxBytes);
        else
            await reader.Bytes(body, -1, maxBytes);

        var bytes = body.ToArray();
        if (headers.TryGetValue("content-encoding", out var packed) && bytes.Length > 0)
            bytes = Unpack(bytes, packed.Trim().ToLowerInvariant(), maxBytes);
        return new HttpAnswer(status, reason, headers, bytes);
    }

    private static byte[] Unpack(byte[] bytes, string how, int maxBytes)
    {
        Stream? Opened(bool raw) => how switch
        {
            "gzip" or "x-gzip" => new GZipStream(new MemoryStream(bytes), CompressionMode.Decompress),
            "deflate" => raw ? new DeflateStream(new MemoryStream(bytes), CompressionMode.Decompress)
                             : new ZLibStream(new MemoryStream(bytes), CompressionMode.Decompress),
            "br" => new BrotliStream(new MemoryStream(bytes), CompressionMode.Decompress),
            _ => null,
        };
        foreach (var raw in new[] { false, true })              // ("deflate" is zlib's, but some send it bare)
        {
            try
            {
                using var from = Opened(raw);
                if (from is null) return bytes;
                var to = new MemoryStream();
                var buffer = new byte[65536];
                int n;
                while (to.Length < maxBytes && (n = from.Read(buffer, 0, buffer.Length)) > 0) to.Write(buffer, 0, n);
                return to.ToArray();
            }
            catch (InvalidDataException) when (!raw && how == "deflate") { }
            catch (Exception e) when (e is InvalidDataException or PlatformNotSupportedException)
            {
                throw new IOException("The page came packed in a way that could not be unpacked.");
            }
        }
        throw new IOException("The page came packed in a way that could not be unpacked.");
    }

    // What has come over the connection, a line or a count of bytes at a time
    private sealed class Reader(Stream stream, CancellationToken cancel)
    {
        private readonly byte[] _buffer = new byte[32768];
        private int _at, _end;

        private async ValueTask<bool> Fill()
        {
            if (_at < _end) return true;
            _at = 0;
            _end = await stream.ReadAsync(_buffer, cancel);
            return _end > 0;
        }

        /// <summary>To the line's end, without it; null when nothing more comes.</summary>
        public async Task<string?> Line()
        {
            var line = new StringBuilder();
            var any = false;
            while (await Fill())
            {
                any = true;
                var b = _buffer[_at++];
                if (b == '\n') return line.ToString().TrimEnd('\r');
                if (line.Length >= 32768) throw new IOException("The server's answer is not a web server's.");
                line.Append((char)b);
            }
            return any ? line.ToString() : null;
        }

        /// <summary>As many bytes (all that come, if fewer than 0) into <paramref name="to"/>, till it holds <paramref name="most"/>.</summary>
        public async Task Bytes(MemoryStream to, long count, int most)
        {
            while (count != 0 && to.Length < most && await Fill())
            {
                var n = _end - _at;
                if (count > 0 && n > count) n = (int)count;
                to.Write(_buffer, _at, n);
                _at += n;
                if (count > 0) count -= n;
            }
        }
    }

    // ── The text of it ───────────────────────────────────────────────────────

    /// <summary>A page's bytes as text: in the letters its server or the page itself names, UTF-8 if none does (Windows' Latin if it is not that).</summary>
    public static string Text(byte[] body, string type)
    {
        if (body.Length >= 3 && body[0] == 0xEF && body[1] == 0xBB && body[2] == 0xBF) return Encoding.UTF8.GetString(body, 3, body.Length - 3);
        if (body.Length >= 2 && body[0] == 0xFF && body[1] == 0xFE) return Encoding.Unicode.GetString(body, 2, body.Length - 2);
        if (body.Length >= 2 && body[0] == 0xFE && body[1] == 0xFF) return Encoding.BigEndianUnicode.GetString(body, 2, body.Length - 2);
        var named = Charset(type) ?? Charset(Encoding.Latin1.GetString(body, 0, Math.Min(body.Length, 4096)).ToLowerInvariant());
        switch (named)
        {
            case null or "utf-8" or "utf8":
                try { return new UTF8Encoding(false, true).GetString(body); }
                catch (DecoderFallbackException) { return named is null ? Windows(body) : Encoding.UTF8.GetString(body); }
            case "iso-8859-1" or "iso8859-1" or "latin1" or "windows-1252" or "cp1252" or "iso-8859-15" or "us-ascii" or "ascii":
                return Windows(body);
            default:
                try { return Encoding.GetEncoding(named).GetString(body); }
                catch (Exception e) when (e is ArgumentException or NotSupportedException) { return Encoding.UTF8.GetString(body); }
        }
    }

    // "…charset=utf-8…", "… charset="iso-8859-1" …": the name, in small letters
    private static string? Charset(string text)
    {
        var at = text.IndexOf("charset=", StringComparison.OrdinalIgnoreCase);
        if (at < 0) return null;
        at += 8;
        while (at < text.Length && text[at] is '"' or '\'' or ' ') at++;
        var end = at;
        while (end < text.Length && (char.IsAsciiLetterOrDigit(text[end]) || text[end] is '-' or '_')) end++;
        return end > at ? text[at..end].ToLowerInvariant() : null;
    }

    private const string Windows80 = "€\u0081‚ƒ„…†‡ˆ‰Š‹Œ\u008DŽ\u008F\u0090‘’“”•–—˜™š›œ\u009DžŸ";

    private static string Windows(byte[] body) =>
        string.Create(body.Length, body, static (chars, bytes) =>
        {
            for (var i = 0; i < bytes.Length; i++) chars[i] = bytes[i] is >= 0x80 and <= 0x9F ? Windows80[bytes[i] - 0x80] : (char)bytes[i];
        });

    // ── HTML made Markdown ───────────────────────────────────────────────────

    /// <summary>The picture a newer kind's was made from, by its name: photo.jpg.webp is photo.jpg's, which the
    /// servers that name them so keep beside it. Null if the name tells of none.</summary>
    public static string? Older(string address)
    {
        if (!Uri.TryCreate(address, UriKind.Absolute, out var whole)) return null;
        var path = whole.AbsolutePath;
        foreach (var newer in (string[])[".webp", ".avif"])
        {
            if (!path.EndsWith(newer, StringComparison.OrdinalIgnoreCase)) continue;
            var before = path[..^newer.Length];
            foreach (var kind in (string[])[".jpg", ".jpeg", ".png", ".gif"])
                if (before.EndsWith(kind, StringComparison.OrdinalIgnoreCase))
                    return new UriBuilder(whole) { Path = before }.Uri.AbsoluteUri;
        }
        return null;
    }

    /// <summary>
    /// A page's HTML as Markdown, its links whole addresses (from <paramref name="address"/>, or the page's own
    /// base): its title a heading if it has no heading of its own.
    /// </summary>
    public static string ToMarkdown(string html, Uri address) => new Writer(address, Tokens(html)).Run();

    /// <summary>Where a page sends its reader at once (meta http-equiv="refresh", within five seconds, to another address);
    /// null if it does not.</summary>
    public static Uri? Elsewhere(string html, Uri address)
    {
        foreach (var token in Tokens(html.Length > 65536 ? html[..65536] : html))
        {
            if (token.Kind != Part.Open || token.Name != "meta" || !string.Equals(token["http-equiv"], "refresh", StringComparison.OrdinalIgnoreCase)) continue;
            var content = token["content"] ?? "";
            var semicolon = content.IndexOfAny([';', ',']);
            if (semicolon < 0) continue;                                // (itself again, after a while)
            if (!double.TryParse(content[..semicolon].Trim(), System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out var seconds)
                || seconds > 5) continue;
            var to = content[(semicolon + 1)..].Trim();
            if (to.StartsWith("url", StringComparison.OrdinalIgnoreCase) && to[3..].TrimStart().StartsWith('=')) to = to[(to.IndexOf('=') + 1)..].Trim();
            to = to.Trim('\'', '"', ' ');
            if (to.Length > 0 && Uri.TryCreate(address, to, out var whole) && whole.Scheme is "http" or "https"
                && whole.GetLeftPart(UriPartial.Query) != address.GetLeftPart(UriPartial.Query)) return whole;
        }
        return null;
    }

    private enum Part { Text, Open, Close }

    private sealed record Token(Part Kind, string Name, string Text, Dictionary<string, string>? Attributes)
    {
        public string? this[string name] => Attributes is not null && Attributes.TryGetValue(name, out var value) ? value : null;
        public bool Has(string name) => Attributes is not null && Attributes.ContainsKey(name);
    }

    // The page taken apart: its texts (their &…; read) and its tags, names and attributes' names in small letters.
    // What is in a script or a style is left out; a title's and a text area's is a text as it is
    private static List<Token> Tokens(string html)
    {
        var list = new List<Token>();
        int i = 0, n = html.Length;
        while (i < n)
        {
            var lt = html.IndexOf('<', i);
            if (lt < 0) lt = n;
            if (lt > i) list.Add(new Token(Part.Text, "", WebUtility.HtmlDecode(html[i..lt]), null));
            i = lt;
            if (i >= n) break;
            if (string.CompareOrdinal(html, i, "<!--", 0, 4) == 0)
            {
                var end = html.IndexOf("-->", i + 4, StringComparison.Ordinal);
                i = end < 0 ? n : end + 3;
                continue;
            }
            if (i + 1 < n && html[i + 1] is '!' or '?')
            {
                var end = html.IndexOf('>', i);
                i = end < 0 ? n : end + 1;
                continue;
            }
            var close = i + 1 < n && html[i + 1] == '/';
            var at = i + (close ? 2 : 1);
            if (at >= n || !char.IsAsciiLetter(html[at]))
            {
                list.Add(new Token(Part.Text, "", "<", null));
                i++;
                continue;
            }
            var start = at;
            while (at < n && (char.IsAsciiLetterOrDigit(html[at]) || html[at] is '-' or ':' or '_')) at++;
            var name = html[start..at].ToLowerInvariant();
            if (close)
            {
                var end = html.IndexOf('>', at);
                i = end < 0 ? n : end + 1;
                list.Add(new Token(Part.Close, name, "", null));
                continue;
            }
            Dictionary<string, string>? attributes = null;
            while (at < n && html[at] != '>')
            {
                if (char.IsWhiteSpace(html[at]) || html[at] == '/') { at++; continue; }
                var from = at;
                while (at < n && !char.IsWhiteSpace(html[at]) && html[at] is not ('=' or '>' or '/')) at++;
                var attribute = html[from..at].ToLowerInvariant();
                while (at < n && char.IsWhiteSpace(html[at])) at++;
                var value = "";
                if (at < n && html[at] == '=')
                {
                    at++;
                    while (at < n && char.IsWhiteSpace(html[at])) at++;
                    if (at < n && html[at] is '"' or '\'')
                    {
                        var end = html.IndexOf(html[at], at + 1);
                        if (end < 0) end = n;
                        value = html[(at + 1)..end];
                        at = Math.Min(n, end + 1);
                    }
                    else
                    {
                        var v = at;
                        while (at < n && !char.IsWhiteSpace(html[at]) && html[at] != '>') at++;
                        value = html[v..at];
                    }
                }
                if (attribute.Length > 0) (attributes ??= new Dictionary<string, string>())[attribute] = WebUtility.HtmlDecode(value);
            }
            i = at < n ? at + 1 : n;
            list.Add(new Token(Part.Open, name, "", attributes));
            if (name is "script" or "style" or "title" or "textarea" or "xmp")
            {
                var end = html.IndexOf("</" + name, i, StringComparison.OrdinalIgnoreCase);
                if (end < 0) end = n;
                if (name is "title" or "textarea") list.Add(new Token(Part.Text, "", WebUtility.HtmlDecode(html[i..end]), null));
                else if (name == "xmp") list.Add(new Token(Part.Text, "", html[i..end], null));
                i = end;
            }
        }
        return list;
    }

    private static bool Void(string name) =>
        name is "area" or "base" or "br" or "col" or "embed" or "hr" or "img" or "input" or "link" or "meta" or "param" or "source" or "track" or "wbr";

    private enum Block { None, Text, Item, Row }

    // The Markdown written, a block at a time
    private sealed class Writer(Uri address, List<Token> tokens)
    {
        private const char LinkFrom = '\u0001', LinkTo = '\u0002';      // round a link in a line: not broken there
        private Uri _base = address;
        private readonly StringBuilder _out = new();
        private readonly StringBuilder _line = new();                   // the block being read: its text so far
        private bool _space;                                            // a space is owed before its next word
        private int _bold, _italic, _code;                              // how deep in each the page is …
        private bool _isBold, _isItalic, _isCode;                       // … and which the line's text is in now
        private string? _href;                                          // in a link: where to, its text so far
        private readonly StringBuilder _label = new();
        private bool _labelSpace;
        private int _heading, _quote, _pre;
        private readonly StringBuilder _preText = new();
        private readonly List<(bool Ordered, int Next)> _lists = [];
        private string? _bullet;                                        // a list's item begun: what its line begins with
        private readonly List<bool> _tables = [];                       // the tables the page is in: true one of figures, laid out as one
        private List<string>? _cells;                                   // a row of such a table being read
        private bool _cell;
        private int _tableRows;
        private readonly List<string?> _forms = [];                     // the forms the page is in: a search's link, or null
        private int _links;
        private string _title = "";
        private bool _h1;
        private Block _last = Block.None;
        private bool _break;                                            // a paragraph ends before the next word
        private readonly List<(string Name, int Words, bool Break)> _blocks = [];   // the plain blocks the page is in
        private int _words;                                             // the words written so far
        private bool _tag;                                              // a tag has been passed since the last word …
        private char _lastLetter;                                       // … which ended so
        private string? _says;                                          // in a link: what it says of itself (aria-label, title) …
        private int _linkWords;                                         // … and how many words it has had
        private string? _shows;                                         // in a link: what its picture shows, its text if it has no other
        private bool _defer = true;                                     // menus and the like are kept for after the page's text
        private readonly List<(int From, int To)> _deferred = [];
        private bool _rule;                                             // a line across is owed before what is written next
        private readonly List<(string Caption, string Source, string? Link)> _owed = [];   // pictures met in the block being read: lines of their own before it
        private readonly HashSet<string> _drawn = [];                   // the pictures drawn so far: one is drawn once
        private (string Caption, string? Link, int Words)? _pictured;   // the last of them: what it shows, its link, the words before it
        private string? _sole;                                          // the block before was one link and nothing else: it

        public string Run()
        {
            // The page's text first; then, under a line, its menus, its footers and the like (what Chrome finds), which
            // on a page for a large screen come before and round the text
            Walk(0, tokens.Count);
            var headed = _h1;                                           // (a heading among the menus is not the page's)
            _defer = false;
            _rule = _out.Length > 0;
            foreach (var (from, to) in _deferred) Walk(from, to + 1);
            var title = Spaces(_title);
            var text = _out.ToString();
            if (title.Length > 0 && !headed) text = "# " + Inline(Cut(title, 200)) + "\n\n" + text;
            return text.Length > 0 ? text : "*The page has no text: it may be one that is made by its scripts, which are not run here.*\n";
        }

        // The tokens from one to (not with) another, as a piece by itself: what is open at its end is ended
        private void Walk(int from, int to)
        {
            for (var i = from; i < to; i++)
            {
                var token = tokens[i];
                if (token.Kind == Part.Text)
                {
                    Text(token.Text);
                    continue;
                }
                _tag = true;
                if (token.Kind == Part.Open) i = Open(token, i);
                else Close(token.Name);
            }
            EndRow();
            Flush();
            if (_pre > 0) EndPre();
            _href = null;
            _bullet = null;
            _bold = _italic = _code = _heading = _quote = 0;
            _lists.Clear();
            _tables.Clear();
            _forms.Clear();
            _blocks.Clear();
        }

        // ── Tags ──

        private int Open(Token t, int i)
        {
            var name = t.Name;
            if (Void(name))
            {
                Single(t);
                return i;
            }
            if (_defer && Chrome(t, i) is var end and > 0)
            {
                _deferred.Add((i, end));
                return end;
            }
            if (name is "script" or "style" or "textarea" or "template" or "svg" or "select" or "datalist" or "canvas"
                or "iframe" or "object" or "button" or "dialog" or "audio" or "video" or "map" or "math")
                return Past(i);
            if (name == "title")
            {
                if (_title.Length == 0 && i + 1 < tokens.Count && tokens[i + 1].Kind == Part.Text) _title = tokens[i + 1].Text;
                return Past(i);
            }
            if (name is not ("html" or "body") && Hidden(t)) return Past(i);
            switch (name)
            {
                case "a":
                    EndLink();
                    // (a link into the page itself before any text: "Skip to content", for those who cannot see the page)
                    if (t["href"] is { } into && into.StartsWith('#') && _out.Length == 0 && _line.Length == 0) return Past(i);
                    if (t["href"] is { } href && Target(href) is { } whole)
                    {
                        _href = whole;
                        _says = t["aria-label"] ?? t["title"];
                        _linkWords = 0;
                        _shows = null;
                        _label.Clear();
                        _labelSpace = false;
                    }
                    break;
                case "b" or "strong": _bold++; break;
                case "i" or "em" or "cite" or "dfn" or "var": _italic++; break;
                case "code" or "kbd" or "samp" or "tt": _code++; break;
                case "q": Word("\""); break;
                case "h1" or "h2" or "h3" or "h4" or "h5" or "h6":
                    Flush();
                    _heading = Math.Min(name[1] - '0', 3);
                    break;
                case "ul" or "ol" or "menu":
                    Flush();
                    _lists.Add((name == "ol", int.TryParse(t["start"], out var first) ? first : 1));
                    break;
                case "li":
                    Flush();
                    var indent = new string(' ', 2 * Math.Max(0, _lists.Count - 1));
                    if (_lists.Count > 0 && _lists[^1].Ordered)
                    {
                        _bullet = indent + _lists[^1].Next + ". ";
                        _lists[^1] = (true, _lists[^1].Next + 1);
                    }
                    else _bullet = indent + "- ";
                    break;
                case "blockquote":
                    Flush();
                    _quote++;
                    break;
                case "pre" or "listing" or "xmp":
                    Flush();
                    if (_pre++ == 0) _preText.Clear();
                    break;
                case "dt":
                    Flush();
                    _bold++;
                    break;
                case "figcaption" or "caption":
                    Flush();
                    _italic++;
                    break;
                case "table":
                    EndRow();
                    Flush();
                    _tables.Add(_tables.Count == 0 && OfFigures(i));
                    _tableRows = 0;
                    break;
                case "tr":
                    if (InFigures) { EndRow(); _cells = []; }
                    else Flush();
                    break;
                case "td" or "th":
                    if (InFigures)
                    {
                        EndCell();
                        _cells ??= [];
                        _cell = true;
                    }
                    else _space = true;
                    break;
                case "form":
                    Flush();
                    _forms.Add(Search(t, i));
                    break;
                default:
                    if (Blocks(name))                           // (it begins a paragraph: if it turns out to have text in it)
                    {
                        _blocks.Add((name, _words, _break));
                        _break = true;
                    }
                    break;
            }
            return i;
        }

        private void Close(string name)
        {
            switch (name)
            {
                case "a": EndLink(); break;
                case "b" or "strong": _bold = Math.Max(0, _bold - 1); break;
                case "i" or "em" or "cite" or "dfn" or "var": _italic = Math.Max(0, _italic - 1); break;
                case "code" or "kbd" or "samp" or "tt": _code = Math.Max(0, _code - 1); break;
                case "q": Word("\""); break;
                case "h1" or "h2" or "h3" or "h4" or "h5" or "h6":
                    Flush();
                    _heading = 0;
                    break;
                case "ul" or "ol" or "menu":
                    Flush();
                    _bullet = null;
                    if (_lists.Count > 0) _lists.RemoveAt(_lists.Count - 1);
                    if (_lists.Count == 0 && _last == Block.Item) _last = Block.Text;      // (the next list is another: a gap before it)
                    break;
                case "li":
                    Flush();
                    _bullet = null;
                    break;
                case "blockquote":
                    Flush();
                    _quote = Math.Max(0, _quote - 1);
                    break;
                case "pre" or "listing" or "xmp":
                    if (_pre > 0 && --_pre == 0) EndPre();
                    break;
                case "dt":
                    Flush();
                    _bold = Math.Max(0, _bold - 1);
                    break;
                case "figcaption" or "caption":
                    Flush();
                    _italic = Math.Max(0, _italic - 1);
                    break;
                case "table":
                    EndRow();
                    Flush();
                    if (_tables.Count > 0) _tables.RemoveAt(_tables.Count - 1);
                    break;
                case "tr":
                    if (InFigures) EndRow();
                    else Flush();
                    break;
                case "td" or "th":
                    if (InFigures) EndCell();
                    else _space = true;
                    break;
                case "form":
                    Flush();
                    if (_forms.Count > 0)
                    {
                        if (_forms[^1] is { } search) Write(Block.Text, search);
                        _forms.RemoveAt(_forms.Count - 1);
                    }
                    break;
                default:
                    if (!Blocks(name)) break;
                    var at = _blocks.FindLastIndex(block => block.Name == name);
                    // (one with no text in it ends nothing: the cells of a table that places things, a picture's frame)
                    _break = at < 0 || _words != _blocks[at].Words || _blocks[at].Break;
                    if (at >= 0) _blocks.RemoveRange(at, _blocks.Count - at);
                    break;
            }
        }

        // What is not the page's text, by its tag, its role or its name: a menu, a footer, a bar of tools, what pops up. It is
        // kept for after the text → its end; 0: it is of the text (and so is whatever has the page's heading in it)
        private int Chrome(Token t, int i)
        {
            if (t.Name is not ("nav" or "footer" or "aside" or "div" or "section" or "ul" or "ol" or "table" or "form" or "details" or "header")) return 0;
            // (a menu or a footer said to be one is one, whatever is in it but the page's text itself)
            var said = t.Name is "nav" or "footer" || t["role"] is "navigation" or "contentinfo" or "menu" or "menubar" or "dialog" or "alertdialog";
            // (the site's own header, with its sign, its menus and its search: not an article's, which has the heading)
            var banner = t["role"] == "banner" || t.Name == "header" && !_blocks.Exists(block => block.Name is "article" or "main");
            if (!said && !banner && t.Name != "aside" && t["role"] is not ("complementary" or "search") && !Named(t["class"]) && !Named(t["id"])) return 0;
            var end = Past(i);
            for (var j = i + 1; j < end; j++)
                if (tokens[j].Kind == Part.Open && (tokens[j].Name == "main" || !said && tokens[j].Name is "h1" or "article")) return 0;
            return end > i ? end : 0;
        }

        private static readonly HashSet<string> Names =
        [
            "nav", "navbar", "navigation", "menu", "dropdown", "sidebar", "footer", "breadcrumb", "breadcrumbs", "toolbar", "cookie",
            "cookies", "consent", "popup", "modal", "share", "social", "portlet", "toc", "interlanguage", "skiplink",
        ];

        private static readonly System.Text.RegularExpressions.Regex Parts = new(@"[\s_-]+|(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])");

        private static bool Named(string? names)
        {
            if (names is null) return false;
            // (its words: main-menu, site_nav, and as a page's tools write them, NoJsNavigation, topNav)
            foreach (var part in Parts.Split(names))
                if (part.Length > 0 && Names.Contains(part.ToLowerInvariant())) return true;
            return false;
        }

        // A tag that has no end: a line's break, a line across, a picture, where the page's addresses are from
        private void Single(Token t)
        {
            switch (t.Name)
            {
                case "br":
                    if (_pre > 0) _preText.Append('\n');
                    else if (_cells is not null) _space = true;
                    else Flush();
                    break;
                case "hr":
                    Flush();
                    if (_cells is null) Write(Block.Text, "---");
                    break;
                case "wbr":
                    break;
                case "base":
                    if (t["href"] is { } href && Uri.TryCreate(_base, href, out var from) && from.Scheme is "http" or "https") _base = from;
                    break;
                case "img":
                    if (Hidden(t)) break;                       // (one the page does not show: a counter of readers, often)
                    var alt = Spaces(t["alt"] ?? t["title"] ?? "");
                    // Drawn in the page: a line of its own before the block it is in, a press on it where its link goes (or to the
                    // picture itself). Not among the menus, in a table laid out as one, or more of them than are kept
                    if (_defer && _cells is null && _pre == 0 && !Tiny(t) && _drawn.Count < MaxPictures
                        && Source(t) is { } shown && Target(shown, pictures: true) is { } drawn && Readable(drawn))
                    {
                        // (the same picture again, cut another way for another screen: it shows the same, in the same link, no
                        // word between them; the page's styles show one of them)
                        var caption = Caption(alt);
                        var again = _pictured is var (showed, led, words) && words == _words && showed == caption && led == _href && (caption.Length > 0 || _href is not null);
                        if (!again && _drawn.Add(drawn))
                        {
                            if (_break) Flush();                // (the block before it has ended: its text first)
                            _owed.Add((caption, drawn, _href));
                            _pictured = (caption, _href, _words);
                        }
                        break;
                    }
                    if (_href is not null)                       // in a link: its text, or "Picture" if it has no other
                    {
                        if (alt.Length > 0 && !Tiny(t)) _shows ??= alt;
                        break;
                    }
                    // by itself: a link to it, under the text that says what it shows (one that says nothing is an ornament)
                    if (alt.Length == 0 || Tiny(t)) break;
                    var source = t["src"];
                    if (source is null || source.StartsWith("data:", StringComparison.OrdinalIgnoreCase)) source = t["data-src"] ?? First(t["srcset"] ?? t["data-srcset"]);
                    if (source is not null && Target(source, pictures: true) is { } picture)
                    {
                        if (_break) Flush();
                        Linked("Picture: " + Cut(alt, 100), picture);
                        _words++;
                    }
                    break;
            }
        }

        // The pictures met since the last block, each a line: [![what it shows](its address)](where a press on it goes)
        private void Pictures()
        {
            foreach (var (caption, source, link) in _owed)
            {
                // (a line no longer than the Browser reads one: 1,022 bytes, and a few more for what stands for a picture)
                var line = $"![{caption}]({source})";
                if (_links < MaxLinks && Encoding.UTF8.GetByteCount(line) + (link ?? source).Length + 4 <= 960)
                {
                    line = $"[{line}]({link ?? source})";
                    _links++;
                }
                if (Encoding.UTF8.GetByteCount(line) <= 960) Write(Block.Text, line);
            }
            _owed.Clear();
        }

        // What a picture shows, as its line has it: nothing in it that ends the line's parts or is a style's sign
        private static string Caption(string alt) =>
            string.Concat(Cut(alt, 100).Where(c => c >= ' ' && c is not ('[' or ']' or '*' or '`' or '\\' or '|'))).Trim();

        // Where a picture is fetched from: what a page that loads its pictures late keeps it in, else its src, or of
        // those it has for screens of several widths the one that fits a window best
        private static string? Source(Token t)
        {
            foreach (var late in new[] { "data-src", "data-lazy-src", "data-original" })
                if (t[late] is { Length: > 0 } kept && !kept.StartsWith("data:", StringComparison.OrdinalIgnoreCase)) return kept;
            var set = t["srcset"] ?? t["data-srcset"];
            if (Widest(set) is { } fitting) return fitting;
            if (t["src"] is { Length: > 0 } source && !source.StartsWith("data:", StringComparison.OrdinalIgnoreCase)) return source;
            return First(set);
        }

        // Of a srcset that tells its pictures' widths: the narrowest that is 600 pixels or more, else the widest. Null: it tells none
        private static string? Widest(string? set)
        {
            if (set is null) return null;
            (string Address, int Width)? best = null;
            foreach (var one in System.Text.RegularExpressions.Regex.Split(set.Trim(), @"\s*,\s+|(?<=\d[wx])\s*,\s*"))
            {
                var parts = one.Trim().Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries);
                if (parts.Length != 2 || !parts[1].EndsWith('w') || !int.TryParse(parts[1][..^1], out var width) || width <= 0) continue;
                if (best is not (_, var had) || (had < 600 ? width > had : width >= 600 && width < had)) best = (parts[0], width);
            }
            return best?.Address;
        }

        // Whether a picture at that address may be one that is read (not one drawn from lines, nor of the newest kinds,
        // unless its name tells of an older one it was made from: photo.jpg.webp), and is no stand-in for one that
        // the page puts there later
        private static bool Readable(string address)
        {
            var path = Uri.TryCreate(address, UriKind.Absolute, out var whole) ? whole.AbsolutePath : address;
            var name = path[(path.LastIndexOf('/') + 1)..];
            if (name.Contains("placeholder", StringComparison.OrdinalIgnoreCase) || name.Contains("spacer", StringComparison.OrdinalIgnoreCase)) return false;
            if (Older(address) is not null) return true;
            return !(path.EndsWith(".svg", StringComparison.OrdinalIgnoreCase) || path.EndsWith(".webp", StringComparison.OrdinalIgnoreCase)
                     || path.EndsWith(".avif", StringComparison.OrdinalIgnoreCase) || path.EndsWith(".svgz", StringComparison.OrdinalIgnoreCase));
        }

        private static string? First(string? set)               // (a srcset's first address)
        {
            if (set is null) return null;
            var first = set.Split(',')[0].Trim();
            var space = first.IndexOf(' ');
            return space > 0 ? first[..space] : first.Length > 0 ? first : null;
        }

        private static bool Tiny(Token t) =>
            int.TryParse(t["width"], out var w) && w <= 48 || int.TryParse(t["height"], out var h) && h <= 48;

        private static bool Hidden(Token t) =>
            t.Has("hidden") || t["aria-hidden"] == "true"
            || t["style"] is { } style && (style.Replace(" ", "").Contains("display:none", StringComparison.OrdinalIgnoreCase)
                                           || style.Replace(" ", "").Contains("visibility:hidden", StringComparison.OrdinalIgnoreCase));

        private static bool Blocks(string name) =>
            name is "address" or "article" or "aside" or "body" or "center" or "dd" or "details" or "div" or "dl" or "fieldset" or "figure"
                or "footer" or "header" or "hgroup" or "html" or "legend" or "main" or "nav" or "p" or "section" or "summary"
                or "thead" or "tbody" or "tfoot" or "option" or "optgroup";

        // The tag's own end (i if it has none): what is in it is passed over
        private int Past(int i)
        {
            var name = tokens[i].Name;
            var deep = 1;
            for (var j = i + 1; j < tokens.Count; j++)
            {
                if (tokens[j].Name != name) continue;
                if (tokens[j].Kind == Part.Open) deep++;
                else if (tokens[j].Kind == Part.Close && --deep == 0) return j;
            }
            return i;
        }

        // ── Text ──

        private void Text(string text)
        {
            // In the letters NovaOS has, before anything is made of it: a dot or a dash made a * or a - is text, not a list's
            text = NetPages.Fit(text);
            if (_pre > 0)
            {
                _preText.Append(text);
                return;
            }
            var from = -1;
            for (var i = 0; i <= text.Length; i++)
            {
                var white = i == text.Length || char.IsWhiteSpace(text[i]) || text[i] == '\u00A0';
                if (!white)
                {
                    if (from < 0) from = i;
                    continue;
                }
                if (from >= 0) Word(text[from..i]);
                from = -1;
                if (i < text.Length) Space();
            }
        }

        private void Space()
        {
            if (_href is not null && _label.Length > 0) _labelSpace = true;
            else _space = true;
        }

        private void Word(string word)
        {
            if (_break) Flush();
            // Two words with only tags between them, the second with a capital: a page that parts them by its styles
            if (_tag && _words > 0 && char.IsUpper(word[0]) && (char.IsLower(_lastLetter) || char.IsDigit(_lastLetter) || _lastLetter is '.' or ':' or '!' or '?')) Space();
            _tag = false;
            _lastLetter = word[^1];
            _words++;
            if (_href is not null)
            {
                if (_labelSpace) _label.Append(' ');
                _labelSpace = false;
                _label.Append(word);
                _linkWords++;
                return;
            }
            Styled(_code > 0);
            _line.Append(_isCode ? word.Replace('`', '\'') : Inline(word));
        }

        // The line's text put in the styles the page is in, before a word: those that end, then the space, then those that begin
        private void Styled(bool code)
        {
            var bold = _bold > 0 && _heading == 0;                      // (a heading is bold as it is)
            var italic = _italic > 0;
            if (_isBold != bold || _isItalic != italic || _isCode != code)
            {
                EndStyles();
                Spaced();
                if (bold) _line.Append("**");
                if (italic) _line.Append('*');
                if (code) _line.Append('`');
                (_isBold, _isItalic, _isCode) = (bold, italic, code);
            }
            else Spaced();
        }

        private void Spaced()
        {
            if (_space && _line.Length > 0) _line.Append(' ');
            _space = false;
        }

        private void EndStyles()
        {
            if (_isCode) _line.Append('`');
            if (_isItalic) _line.Append('*');
            if (_isBold) _line.Append("**");
            _isBold = _isItalic = _isCode = false;
        }

        // A word that is a link, in the line: [text](address). Past as many as are kept, it is its text
        private void Linked(string label, string target)
        {
            Styled(false);
            if (_links >= MaxLinks)
            {
                _line.Append(Inline(label));
                return;
            }
            var link = $"{LinkFrom}[{Inline(label).Replace(']', ')')}]({target}){LinkTo}";
            var before = _line.ToString();
            if (before.EndsWith(link, StringComparison.Ordinal) || before.EndsWith(link + " ", StringComparison.Ordinal)) return;   // (a sign and its text, both the link)
            if (before.TrimEnd('*', '`').EndsWith(LinkTo)) _line.Append(' ');       // (two links that only the page's styles part)
            _links++;
            _line.Append(link);
        }

        // The link the page is in ends (keep: only its text so far, as a block ends in it: it goes on after)
        private void EndLink(bool keep = false)
        {
            if (_href is null) return;
            var label = _label.ToString();
            // (a picture or a sign alone, in all of it: what the link says of itself, or nothing)
            if (label.Length == 0 && !keep && _linkWords == 0)
            {
                label = Spaces(NetPages.Fit(_shows ?? _says ?? ""));
                if (label.Length > 0)                                   // (its first word, and the only: what a word does)
                {
                    if (_break) Flush();
                    _words++;
                }
            }
            if (label.Length > 0) Linked(Cut(label, 160), _href);
            if (_labelSpace) _space = true;
            _label.Clear();
            _labelSpace = false;
            if (!keep) _href = null;
        }

        // Where a link goes, whole: a page's address (or a picture's), short enough to be kept. Null: it is text
        private string? Target(string href, bool pictures = false)
        {
            href = href.Trim();
            if (href.Length == 0 || href[0] == '#' || !Uri.TryCreate(_base, href, out var whole)) return null;
            if (whole.Scheme is not ("http" or "https") && (pictures || whole.Scheme is not ("gemini" or "gopher" or "ftp"))) return null;
            var url = whole.AbsoluteUri.Replace(")", "%29").Replace(" ", "%20").Replace("\u0001", "").Replace("\u0002", "");
            if (pictures) url = url.Replace("[", "%5B").Replace("]", "%5D");    // (a picture's stands inside a link's text)
            return url.Length <= MaxAddress ? url : null;
        }

        // ── Blocks ──

        // The block being read ends: its text is written, as what it is
        private void Flush()
        {
            _break = false;
            if (_pre > 0) return;
            if (_cells is not null)                                     // (in a table of figures: a cell's text goes on)
            {
                _space = true;
                return;
            }
            if (_href is not null) EndLink(keep: true);
            EndStyles();
            var text = _line.ToString().Trim();
            _line.Clear();
            _space = false;
            Pictures();                                     // (those in the block: before its text)
            if (text.Length == 0) return;
            // (the same link and nothing else, again: a card's picture, its heading and its text all lead to one place)
            var bare = text.Trim('*');
            var sole = bare.Length > 2 && bare[0] == LinkFrom && bare[^1] == LinkTo && bare.IndexOf(LinkFrom, 1) < 0 ? bare : null;
            if (sole is not null && sole == _sole) return;
            _sole = sole;
            if (_heading > 0 && text.Length <= 450)
            {
                if (_heading == 1) _h1 = true;
                _bullet = null;                             // (a list's item that is a heading: the heading)
                Write(Block.Text, new string('#', _heading) + " " + Plain(text));
            }
            else if (_bullet is not null)
            {
                Write(Block.Item, Lines(text, _bullet, ""));
                _bullet = null;
            }
            else if (_quote > 0) Write(Block.Text, Lines(text, "> ", "> "));
            else Write(Block.Text, Lines(text, "", ""));
        }

        private void Write(Block kind, string text)
        {
            if (_rule)
            {
                _out.Append("\n---\n");
                (_rule, _last) = (false, Block.Text);
            }
            if (_out.Length > 0 && !(kind == _last && kind is Block.Item or Block.Row)) _out.Append('\n');
            _out.Append(text).Append('\n');
            _last = kind;
        }

        private void EndPre()
        {
            _pre = 0;
            var text = _preText.ToString().Replace("\r", "").Replace("\t", "    ").Replace("```", "'''").Trim('\n');
            _preText.Clear();
            if (text.Trim().Length == 0) return;
            var lines = text.Split('\n').Select(line => line.Length > 900 ? line[..900] : line.TrimEnd());
            Write(Block.Text, "```\n" + string.Join('\n', lines) + "\n```");
        }

        // ── Tables ──

        private bool InFigures => _tables.Count > 0 && _tables[^1];

        // A table laid out as one: it has headings (th) and no table in it. Others place a page's parts: they are read row by row
        private bool OfFigures(int i)
        {
            var headings = false;
            var deep = 1;
            for (var j = i + 1; j < tokens.Count && deep > 0; j++)
            {
                var t = tokens[j];
                if (t.Name == "table")
                {
                    if (t.Kind == Part.Open) return false;
                    deep--;
                }
                else if (t.Kind == Part.Open && t.Name == "th") headings = true;
                else if (t.Kind == Part.Open && t.Name is "ul" or "ol" or "pre" or "blockquote" or "form") return false;
            }
            return headings;
        }

        private void EndCell()
        {
            if (!_cell || _cells is null) return;
            if (_href is not null) EndLink(keep: true);
            EndStyles();
            _cells.Add(Plain(_line.ToString().Trim()).Replace("|", "/"));
            _line.Clear();
            _space = false;
            _cell = false;
        }

        private void EndRow()
        {
            if (_cells is null) return;
            EndCell();
            var cells = _cells;
            _cells = null;
            _line.Clear();
            if (cells.All(cell => cell.Length == 0)) return;
            var row = "| " + string.Join(" | ", cells) + " |";
            if (Encoding.UTF8.GetByteCount(row) > 900)                  // (too long for a line: its cells a paragraph)
            {
                Write(Block.Text, Lines(string.Join(" / ", cells.Where(cell => cell.Length > 0)), "", ""));
                return;
            }
            Write(Block.Row, row);
            if (_tableRows++ == 0) Write(Block.Row, "|" + string.Concat(Enumerable.Repeat("---|", cells.Count)));
        }

        // ── Forms ──

        // A form that searches (it is sent in its address, and has one field to type in): a link that asks for the text
        private string? Search(Token form, int i)
        {
            if (!(form["method"] ?? "get").Trim().Equals("get", StringComparison.OrdinalIgnoreCase)) return null;
            string? field = null, says = null;
            var fields = 0;
            var others = new List<string>();
            for (var j = i + 1; j < tokens.Count; j++)
            {
                var t = tokens[j];
                if (t.Name == "form") break;
                if (t.Kind != Part.Open) continue;
                if (t.Name is "textarea" or "select") return null;
                if (t.Name != "input" || t["name"] is not { Length: > 0 } name) continue;
                switch ((t["type"] ?? "text").Trim().ToLowerInvariant())
                {
                    case "text" or "search" or "":
                        fields++;
                        field = name;
                        says = t["placeholder"] ?? t["aria-label"] ?? t["title"];
                        break;
                    case "hidden":
                        others.Add(Uri.EscapeDataString(name) + "=" + Uri.EscapeDataString(t["value"] ?? ""));
                        break;
                    case "password" or "file" or "email" or "checkbox" or "radio":
                        return null;
                }
            }
            if (fields != 1 || field is null || _links >= MaxLinks) return null;
            if (!Uri.TryCreate(_base, form["action"] ?? "", out var action) || action.Scheme is not ("http" or "https")) return null;
            var url = action.GetLeftPart(UriPartial.Path) + (others.Count > 0 ? "?" + string.Join('&', others) : "") + "#" + Ask + Uri.EscapeDataString(field);
            url = url.Replace(")", "%29");
            if (url.Length > MaxAddress) return null;
            _links++;
            var label = Spaces(says ?? "");
            return "[" + Inline(label.Length > 0 ? Cut(label, 80) : "Search").Replace(']', ')') + "...](" + url + ")";
        }

        // ── Lines ──

        // A block's text as lines no longer than the layout reads (it joins them again), never broken in a link; what
        // would begin a list, a heading or a table at a line's start is kept from it. A text longer than a
        // paragraph holds is more than one
        private static string Lines(string text, string first, string then)
        {
            var sb = new StringBuilder(text.Length + 16);
            int line = 0, paragraph = 0;
            var prefix = first;
            foreach (var word in Words(text))
            {
                var size = Encoding.UTF8.GetByteCount(word) + 1;
                if (line > 0 && line + size > 700)
                {
                    sb.Append('\n');
                    if (paragraph > 6000)
                    {
                        sb.Append('\n');
                        paragraph = 0;
                    }
                    line = 0;
                    prefix = then;
                }
                if (line == 0)
                {
                    sb.Append(prefix);
                    if (word[0] is '#' or '|' or '>' or '-' or '!' or '+' or (>= '0' and <= '9')) sb.Append('\\');
                }
                else sb.Append(' ');
                sb.Append(word);
                line += size;
                paragraph += size;
            }
            return sb.ToString();
        }

        // Its words: a link is one, whatever spaces its text has (the marks round it taken off); one too long is cut in pieces
        private static IEnumerable<string> Words(string text)
        {
            var at = 0;
            while (at < text.Length)
            {
                while (at < text.Length && text[at] == ' ') at++;
                if (at >= text.Length) break;
                var end = at;
                var link = false;
                while (end < text.Length && (link || text[end] != ' '))
                {
                    if (text[end] == LinkFrom) link = true;
                    else if (text[end] == LinkTo) link = false;
                    end++;
                }
                var word = text[at..end];
                at = end;
                if (word.Contains(LinkFrom))
                {
                    yield return Plain(word);
                    continue;
                }
                for (var from = 0; from < word.Length; from += 300) yield return word.Substring(from, Math.Min(300, word.Length - from));
            }
        }

        private static string Plain(string text) => text.Replace(LinkFrom.ToString(), "").Replace(LinkTo.ToString(), "");

        // A text as the layout shows it: its \ * ` [ kept from meaning something
        private static string Inline(string text)
        {
            if (text.AsSpan().IndexOfAny("\\*`[\u0001\u0002") < 0) return text;
            var sb = new StringBuilder(text.Length + 8);
            foreach (var c in text)
            {
                if (c is LinkFrom or LinkTo) continue;
                if (c is '\\' or '*' or '`' or '[') sb.Append('\\');
                sb.Append(c);
            }
            return sb.ToString();
        }

        private static string Spaces(string text) => string.Join(' ', text.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries));

        private static string Cut(string text, int most) => text.Length <= most ? text : text[..(most - 3)].TrimEnd() + "...";
    }
}
