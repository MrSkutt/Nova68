using System.Text.Json;
using System.Text.Json.Nodes;

namespace Nova68.Core;

/// <summary>How the person answered a program that wants to connect somewhere.</summary>
public enum NetAnswer
{
    /// <summary>Not there: the program's connection fails (ERR_ACCESS), and so do its others there until the host starts again.</summary>
    Deny,
    /// <summary>There, until the host starts again.</summary>
    Allow,
    /// <summary>There, from now on: kept (<see cref="NetPermissions.ToJson"/>).</summary>
    AlwaysAllow,
}

/// <summary>
/// Where programs may connect without asking: places (host:port) allowed for good, kept by the host
/// (net.json on the computer, the browser's storage on the web), and whether to ask at all.
/// </summary>
public sealed class NetPermissions
{
    private readonly HashSet<string> _always = new(StringComparer.OrdinalIgnoreCase);
    private readonly HashSet<string> _now = new(StringComparer.OrdinalIgnoreCase);       // until the host starts again
    private readonly HashSet<string> _denied = new(StringComparer.OrdinalIgnoreCase);

    /// <summary>False: every program connects where it likes, nobody asked.</summary>
    public bool Ask { get; set; } = true;

    /// <summary>The places allowed for good, as "host:port".</summary>
    public IReadOnlyCollection<string> Always => _always;

    public static string Place(string host, int port) => $"{host.Trim().TrimEnd('.').ToLowerInvariant()}:{port}";

    public bool IsAllowed(string host, int port) => !Ask || _always.Contains(Place(host, port)) || _now.Contains(Place(host, port));

    public bool IsDenied(string host, int port) => Ask && _denied.Contains(Place(host, port));

    /// <summary>The answer noted for the place; true if it is one to keep (<see cref="NetAnswer.AlwaysAllow"/>).</summary>
    public bool Note(string host, int port, NetAnswer answer)
    {
        var place = Place(host, port);
        _denied.Remove(place);
        switch (answer)
        {
            case NetAnswer.Deny: _denied.Add(place); return false;
            case NetAnswer.Allow: _now.Add(place); return false;
            default: _always.Add(place); return true;
        }
    }

    /// <summary>What is kept: { "ask": true, "allowed": ["irc.libera.chat:6697", …] }.</summary>
    public string ToJson() =>
        new JsonObject { ["ask"] = Ask, ["allowed"] = new JsonArray([.. _always.Order(StringComparer.Ordinal).Select(p => (JsonNode)p)]) }
            .ToJsonString(new JsonSerializerOptions { WriteIndented = true });

    /// <summary>What was kept (<see cref="ToJson"/>); anything that is not as it should be is passed over.</summary>
    public static NetPermissions FromJson(string? json)
    {
        var p = new NetPermissions();
        if (string.IsNullOrWhiteSpace(json)) return p;
        try
        {
            if (JsonNode.Parse(json) is not JsonObject o) return p;
            if (o["ask"] is JsonValue ask && ask.TryGetValue<bool>(out var a)) p.Ask = a;
            if (o["allowed"] is JsonArray allowed)
                foreach (var item in allowed)
                    if (item is JsonValue v && v.TryGetValue<string>(out var place) && place.Contains(':')) p._always.Add(place.ToLowerInvariant());
        }
        catch (JsonException) { }
        return p;
    }

    /// <summary>The permissions kept in a file (none there: asking, nothing allowed yet).</summary>
    public static NetPermissions Load(string path)
    {
        try { return FromJson(File.Exists(path) ? File.ReadAllText(path) : null); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return new NetPermissions(); }
    }

    public void Save(string path)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            SafeFile.WriteAllText(path, ToJson());
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }
}

/// <summary>A program wants to connect where it has not been allowed: the host asks the person, and answers.</summary>
public sealed record NetQuestion(string Host, int Port, bool Tls)
{
    /// <summary>Said to the person: where, and what it means.</summary>
    public string Text =>
        $"A program on the machine wants to connect to {Host}, port {Port}{(Tls ? " (encrypted)" : "")}.\n\n"
        + "A program that connects can reach any computer this one can, on the net and in your home. Let it?";
}

/// <summary>
/// Connections that ask first: one to a place not yet allowed waits (being made, as far as the
/// program can tell, what it writes kept) until the host has asked the person (<see cref="NextQuestion"/>,
/// <see cref="Answer"/>); then it is made, or fails with ERR_ACCESS.
/// </summary>
public sealed class AskingLinks(INetLinks inner, NetPermissions permissions) : INetLinks
{
    private readonly List<WaitingLink> _waiting = [];
    private readonly object _lock = new();

    public NetPermissions Permissions => permissions;

    /// <summary>Raised when an answer is to be kept (<see cref="NetAnswer.AlwaysAllow"/>): the host saves <see cref="Permissions"/>.</summary>
    public event Action? PermissionsChanged;

    public INetLink Connect(string host, int port, bool tls, bool anyCertificate) =>
        Asked(host, port, tls, () => inner.Connect(host, port, tls, anyCertificate));

    public INetLink ConnectSsh(string user, string host, int port, int cols, int rows) =>
        Asked(host, port, true, () => inner.ConnectSsh(user, host, port, cols, rows));

    /// <summary>The link between the machines on this computer (or a page's own server's) is not asked about; one through
    /// a server that is named is.</summary>
    public INetLink Pair(LinkCable cable) =>
        cable.Host is { } host ? Asked(host, cable.Port, cable.Tls, () => inner.Pair(cable)) : inner.Pair(cable);

    public bool Reaches => inner.Reaches;

    // Made at once where it is allowed; else waiting for the person's answer
    private INetLink Asked(string host, int port, bool tls, Func<INetLink> make)
    {
        if (permissions.IsAllowed(host, port)) return make();
        var link = new WaitingLink(host, port, tls, make);
        if (permissions.IsDenied(host, port))
        {
            link.Refuse();
            return link;
        }
        lock (_lock) _waiting.Add(link);
        return link;
    }

    /// <summary>The oldest place a program waits to connect to, or null.</summary>
    public NetQuestion? NextQuestion()
    {
        lock (_lock)
        {
            _waiting.RemoveAll(w => w.Closed);
            return _waiting.Count == 0 ? null : new NetQuestion(_waiting[0].Host, _waiting[0].Port, _waiting[0].Tls);
        }
    }

    /// <summary>The person's answer: every connection waiting for that place made, or refused.</summary>
    public void Answer(NetQuestion question, NetAnswer answer)
    {
        if (permissions.Note(question.Host, question.Port, answer)) PermissionsChanged?.Invoke();
        List<WaitingLink> those;
        lock (_lock)
        {
            those = _waiting.FindAll(w => NetPermissions.Place(w.Host, w.Port) == NetPermissions.Place(question.Host, question.Port));
            _waiting.RemoveAll(those.Contains);
        }
        foreach (var w in those)
        {
            if (w.Closed) continue;                                 // (closed by the program meanwhile)
            if (answer == NetAnswer.Deny) w.Refuse();
            else w.Begin(w.Make());
        }
    }

    /// <summary>A connection waiting for the person's answer, then the real one's.</summary>
    private sealed class WaitingLink(string host, int port, bool tls, Func<INetLink> make) : INetLink
    {
        private readonly object _lock = new();
        private readonly List<byte> _out = [];
        private INetLink? _link;
        private bool _refused, _closed;
        private (int Cols, int Rows)? _size;

        public string Host => host;
        public int Port => port;
        public bool Tls => tls;
        public INetLink Make() => make();

        public void Resize(int cols, int rows)
        {
            lock (_lock)
            {
                if (_link is { } link) link.Resize(cols, rows);
                else _size = (cols, rows);
            }
        }
        public bool Closed { get { lock (_lock) return _closed; } }

        public NetLinkState State
        {
            get
            {
                lock (_lock)
                    return _link?.State ?? (_refused ? NetLinkState.Failed : NetLinkState.Connecting);
            }
        }

        public int Error { get { lock (_lock) return _link?.Error ?? (_refused ? HostInterface.ErrAccess : 0); } }

        public int Waiting { get { lock (_lock) return _link?.Waiting ?? 0; } }

        public int Read(Span<byte> into)
        {
            INetLink? link;
            lock (_lock) link = _link;
            return link?.Read(into) ?? 0;
        }

        public int Write(ReadOnlySpan<byte> bytes)
        {
            lock (_lock)
            {
                if (_link is { } link) return link.Write(bytes);
                if (_refused || _closed) return 0;
                var n = Math.Min(bytes.Length, TcpLink.OutMax - _out.Count);
                _out.AddRange(bytes[..n]);
                return n;
            }
        }

        public void Refuse()
        {
            lock (_lock) _refused = true;
        }

        /// <summary>Allowed: the real connection, what was written before sent on it.</summary>
        public void Begin(INetLink link)
        {
            lock (_lock)
            {
                if (_closed)
                {
                    link.Dispose();
                    return;
                }
                _link = link;
                if (_size is { } size) link.Resize(size.Cols, size.Rows);
                if (_out.Count > 0) link.Write([.. _out]);
                _out.Clear();
            }
        }

        public void Dispose()
        {
            INetLink? link;
            lock (_lock)
            {
                _closed = true;
                link = _link;
            }
            link?.Dispose();
        }
    }
}
