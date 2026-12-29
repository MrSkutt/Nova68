using System.Collections.Concurrent;
using System.Net;
using System.Net.Security;
using System.Net.Sockets;
using System.Net.WebSockets;
using System.Security.Authentication;
using System.Security.Cryptography;
using System.Text;
using Nova68.Core;

namespace Nova68.Relay;

/// <summary>The ports the relay connects to: single ones and ranges, as "23,70,6660-6669".</summary>
public sealed class PortSet
{
    private readonly List<(int From, int To)> _ranges = [];

    public static PortSet Parse(string text)
    {
        var set = new PortSet();
        foreach (var part in text.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
        {
            var dash = part.IndexOf('-');
            if (dash < 0 && int.TryParse(part, out var one)) set._ranges.Add((one, one));
            else if (dash > 0 && int.TryParse(part[..dash], out var from) && int.TryParse(part[(dash + 1)..], out var to))
                set._ranges.Add((Math.Min(from, to), Math.Max(from, to)));
        }
        return set;
    }

    public bool Contains(int port) => _ranges.Exists(r => port >= r.From && port <= r.To);

    public override string ToString() => string.Join(",", _ranges.Select(r => r.From == r.To ? $"{r.From}" : $"{r.From}-{r.To}"));
}

/// <summary>What the relay does, from the environment (<see cref="FromEnvironment"/>).</summary>
public sealed record RelayOptions
{
    /// <summary>Where it listens: Caddy passes /relay to it (NOVA68_RELAY_LISTEN).</summary>
    public IPEndPoint Listen { get; init; } = new(IPAddress.Loopback, 8069);

    /// <summary>The ports it connects to (NOVA68_RELAY_PORTS): telnet, Gopher, finger, Gemini, IRC.</summary>
    public PortSet Ports { get; init; } = PortSet.Parse(DefaultPorts);

    public const string DefaultPorts = "23,70,79,1965,6660-6669,6697,7000";

    /// <summary>Whether it connects to the server's own network too (NOVA68_RELAY_PRIVATE=1); not by default.</summary>
    public bool Private { get; init; }

    /// <summary>Connections at once from one visitor (NOVA68_RELAY_PER_VISITOR) …</summary>
    public int PerVisitor { get; init; } = 8;

    /// <summary>… and from all of them.</summary>
    public int Total { get; init; } = 100;

    public TimeSpan ConnectTimeout { get; init; } = TimeSpan.FromSeconds(20);

    /// <summary>The pages that may use it, as "https://nova.example.org" (NOVA68_RELAY_ORIGINS, "*" any): none
    /// given, the one whose address the request came to (behind a proxy that changes it, give them).</summary>
    public IReadOnlyList<string>? Origins { get; init; }

    /// <summary>Whether programs connect through it (NOVA68_RELAY=off: not).</summary>
    public bool Connect { get; init; } = true;

    /// <summary>Whether machines meet here (link://, /relay/link; NOVA68_LINK=off: not).</summary>
    public bool Link { get; init; } = true;

    /// <summary>Machines linked at once, from one visitor (not when all come through a proxy at home) …</summary>
    public int LinksPerVisitor { get; init; } = 16;

    /// <summary>… and all of them (NOVA68_LINK_MAX).</summary>
    public int Links { get; init; } = 400;

    /// <summary>The server's drive written through it (NOVA68_DRIVE_WRITE), or null: read only.</summary>
    public DriveOptions? Drive { get; init; }

    /// <summary>The options (with neither connections nor the drive to write, nothing for it to do).</summary>
    public static RelayOptions FromEnvironment()
    {
        string? Env(string name) => Environment.GetEnvironmentVariable(name) is { Length: > 0 } v ? v.Trim() : null;
        var options = new RelayOptions { Drive = DriveOptions.FromEnvironment() };
        static bool Off(string? v) => v?.ToLowerInvariant() is "off" or "0" or "no" or "false";
        if (Off(Env("NOVA68_RELAY"))) options = options with { Connect = false };
        if (Off(Env("NOVA68_LINK"))) options = options with { Link = false };
        if (Env("NOVA68_LINK_MAX") is { } most && int.TryParse(most, out var links) && links > 0) options = options with { Links = links };
        if (Env("NOVA68_RELAY_LISTEN") is { } listen && IPEndPoint.TryParse(listen, out var end)) options = options with { Listen = end };
        if (Env("NOVA68_RELAY_PORTS") is { } ports) options = options with { Ports = PortSet.Parse(ports) };
        if (Env("NOVA68_RELAY_PRIVATE") is { } p) options = options with { Private = p.ToLowerInvariant() is "1" or "on" or "yes" or "true" };
        if (Env("NOVA68_RELAY_PER_VISITOR") is { } n && int.TryParse(n, out var per) && per > 0) options = options with { PerVisitor = per };
        if (Env("NOVA68_RELAY_ORIGINS") is { } origins)
            options = options with { Origins = origins.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).Select(o => o.TrimEnd('/')).ToList() };
        return options;
    }
}

/// <summary>
/// Programs in the browser connect to other computers through it: a WebSocket to
/// /relay/connect?host=…&amp;port=…&amp;tls=0|1&amp;any=0|1, and it makes the connection (doing TLS's
/// encryption when asked), says "ok" (a text), or "error N why" (N the host's error, as HOST_NETSTATE's)
/// and closes; then bytes go both ways as binary messages until either end closes. Only to the ports
/// allowed, and not into the server's own network unless allowed; a page from another site may not
/// use it (its Origin must be the page's). /relay/ answers with what it is, for the page to know it is there.
/// /relay/link?name=…&amp;places=… is where machines meet, from any page and any Nova 68 (link://server/name: two
/// that give the same name, or a room of several; <see cref="LinkRooms"/>): "ok" once linked, then their bytes.
/// Nothing of what goes through is kept, and none of it leaves the meeting.
/// /relay/drive is the server's drive, written by the page (<see cref="DriveService"/>).
/// </summary>
public sealed class RelayServer(RelayOptions options, TextWriter? log = null) : IAsyncDisposable
{
    public const int ErrNotFound = -1, ErrAccess = -3, ErrTooMany = -4, ErrIo = -5, ErrBadArgument = -6;
    private const string Magic = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";

    private readonly TcpListener _listener = new(options.Listen);
    private readonly CancellationTokenSource _stop = new();
    private readonly ConcurrentDictionary<string, int> _perVisitor = new();
    private readonly ConcurrentDictionary<string, int> _linksPerVisitor = new();
    private readonly LinkRooms _rooms = new() { BytesPerSecond = 64 << 10 };
    private int _links;
    private readonly DriveService _drive = new(options.Drive, text => log?.WriteLine($"{DateTime.Now:yyyy-MM-dd HH:mm:ss} {text}"));
    private int _total;
    private Task? _accepting;

    /// <summary>The port it listens on (the one given, or the one it got for 0).</summary>
    public int Port => ((IPEndPoint)_listener.LocalEndpoint).Port;

    public RelayOptions Options => options;

    public void Start()
    {
        _listener.Start();
        _accepting = Task.Run(Accept);
    }

    /// <summary>Until it is stopped.</summary>
    public Task Running => _accepting ?? Task.CompletedTask;

    public async ValueTask DisposeAsync()
    {
        _stop.Cancel();
        _listener.Stop();
        if (_accepting is not null)
            try { await _accepting; } catch (Exception) { }
    }

    private async Task Accept()
    {
        while (!_stop.IsCancellationRequested)
        {
            TcpClient client;
            try { client = await _listener.AcceptTcpClientAsync(_stop.Token); }
            catch (Exception) { return; }
            _ = Task.Run(() => Serve(client));
        }
    }

    private void Log(string text) => log?.WriteLine($"{DateTime.Now:yyyy-MM-dd HH:mm:ss} {text}");

    // An HTTP answer sent, its connection ended gently: no more sent (the page reads the answer to its
    // end), and what the page still sends read and let go (a body not read, as when a write is
    // refused) before it closes. Closed with that unread, the computer resets the connection, and the
    // answer is lost: on Windows, and to Caddy now and then, which then gives the page a 502.
    private static async Task Finish(TcpClient client)
    {
        try
        {
            client.Client.Shutdown(SocketShutdown.Send);
            using var time = new CancellationTokenSource(TimeSpan.FromSeconds(3));
            var buffer = new byte[16384];
            var stream = client.GetStream();
            for (long read = 0; read < 64L << 20;)
            {
                var n = await stream.ReadAsync(buffer, time.Token);
                if (n == 0) break;
                read += n;
            }
        }
        catch (Exception) { }
    }

    private async Task Serve(TcpClient client)
    {
        using var _ = client;
        var stream = client.GetStream();
        Request? request;
        try
        {
            using var reading = CancellationTokenSource.CreateLinkedTokenSource(_stop.Token);
            reading.CancelAfter(TimeSpan.FromSeconds(10));
            request = await Request.Read(stream, reading.Token);
        }
        catch (Exception) { return; }
        if (request is null) return;

        var path = request.Path.Split('?')[0].TrimEnd('/');
        if (path.Contains("/relay/drive", StringComparison.Ordinal))
        {
            await _drive.Handle(request, stream, request.Visitor(client), options.Origins);
            await Finish(client);
            return;
        }
        if (request.Method != "GET")
        {
            await Answer(stream, "405 Method Not Allowed", "Not here\n");
            await Finish(client);
            return;
        }
        if (path.EndsWith("/relay/link", StringComparison.Ordinal))
        {
            await Link(client, stream, request);
            return;
        }
        if (!path.EndsWith("/relay/connect", StringComparison.Ordinal) && path != "/relay/connect")
        {
            if (path.EndsWith("/relay", StringComparison.Ordinal) || path == "")
                await Answer(stream, "200 OK", $"Nova 68 relay\n{(options.Connect ? $"ports {options.Ports}" : "connections off")}\n"
                    + (options.Link ? "links\n" : ""));
            else await Answer(stream, "404 Not Found", "Not here\n");
            await Finish(client);
            return;
        }
        if (!options.Connect)
        {
            await Answer(stream, "404 Not Found", "Connections are off (NOVA68_RELAY)\n");
            await Finish(client);
            return;
        }
        if (!request.IsWebSocket(out var key))
        {
            await Answer(stream, "400 Bad Request", "A WebSocket, please\n");
            return;
        }
        if (!request.FromPage(options.Origins))
        {
            Log($"{request.Visitor(client)}: refused, from the page at {request.Header("Origin")} (the request came to {request.Header("X-Forwarded-Host") ?? request.Header("Host")}; NOVA68_RELAY_ORIGINS lets it)");
            await Answer(stream, "403 Forbidden", "Only for the page this server serves\n");
            return;
        }

        using var ws = await Upgrade(stream, key, new WebSocketCreationOptions { IsServer = true, KeepAliveInterval = TimeSpan.FromSeconds(30) });

        var visitor = request.Visitor(client);
        var query = request.Query;
        var host = query.GetValueOrDefault("host") ?? "";
        var tls = query.GetValueOrDefault("tls") == "1";
        var anyCertificate = query.GetValueOrDefault("any") == "1";
        if (!int.TryParse(query.GetValueOrDefault("port"), out var port) || port is < 1 or > 65535 || host.Length is 0 or > 255)
        {
            await Refuse(ws, ErrBadArgument, "not an address");
            return;
        }
        var place = $"{host}:{port}";
        if (!options.Ports.Contains(port))
        {
            Log($"{visitor} → {place}: refused, the port is not allowed");
            await Refuse(ws, ErrAccess, $"port {port} is not one this relay connects to ({options.Ports})");
            return;
        }
        if (Interlocked.Increment(ref _total) > options.Total || _perVisitor.AddOrUpdate(visitor, 1, (_, n) => n + 1) > options.PerVisitor)
        {
            Interlocked.Decrement(ref _total);
            _perVisitor.AddOrUpdate(visitor, 0, (_, n) => n - 1);
            Log($"{visitor} → {place}: refused, too many connections");
            await Refuse(ws, ErrTooMany, "too many connections at once");
            return;
        }
        try
        {
            await Relay(ws, visitor, host, port, tls, anyCertificate);
        }
        finally
        {
            Interlocked.Decrement(ref _total);
            _perVisitor.AddOrUpdate(visitor, 0, (_, n) => n - 1);
        }
    }

    private static async Task<WebSocket> Upgrade(NetworkStream stream, string key, WebSocketCreationOptions how)
    {
        var accept = Convert.ToBase64String(SHA1.HashData(Encoding.ASCII.GetBytes(key + Magic)));
        await stream.WriteAsync(Encoding.ASCII.GetBytes(
            $"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {accept}\r\n\r\n"));
        return WebSocket.CreateFromStream(stream, how);
    }

    // A machine meets the others that give the same name (any page's: a Nova 68 that is no page says no Origin
    // either, and there is nothing here to reach but those who are here for it)
    private async Task Link(TcpClient client, NetworkStream stream, Request request)
    {
        if (!options.Link)
        {
            await Answer(stream, "404 Not Found", "Links are off (NOVA68_LINK)\n");
            await Finish(client);
            return;
        }
        if (!request.IsWebSocket(out var key))
        {
            await Answer(stream, "400 Bad Request", "A WebSocket, please (a proxy before this must let them through)\n");
            await Finish(client);
            return;
        }
        client.NoDelay = true;                                      // (a game's keys: each at once)
        using var ws = await Upgrade(stream, key, new WebSocketCreationOptions
        {
            IsServer = true,
            KeepAliveInterval = TimeSpan.FromSeconds(15),           // (one whose computer went away without a word:
            KeepAliveTimeout = TimeSpan.FromSeconds(20),            // it goes too)
        });
        var visitor = request.Visitor(client);
        var name = request.Query.GetValueOrDefault("name") ?? "";
        if (!LinkRooms.IsName(name) || !int.TryParse(request.Query.GetValueOrDefault("places") ?? "0", out var places) || !LinkRooms.IsPlaces(places))
        {
            await Refuse(ws, ErrBadArgument, "not a link's name");
            return;
        }
        var what = places == 0 ? $"link {name}" : $"room {name} for {places}";
        try
        {
            // (behind a proxy of the server's own all come from its address, and no one's share can be told)
            var most = request.Header("X-Forwarded-For") is not null && IPAddress.TryParse(visitor, out var address) && IsPrivate(address)
                ? options.Links : options.LinksPerVisitor;
            if (Interlocked.Increment(ref _links) > options.Links | _linksPerVisitor.AddOrUpdate(visitor, 1, (_, n) => n + 1) > most)
            {
                Log($"{visitor}, {what}: refused, too many at once");
                await Refuse(ws, ErrTooMany, "too many links at once");
                return;
            }
            await _rooms.Serve(new LinkEnd(ws), name, places, text => Log($"{visitor}, {what}: {text}"), _stop.Token);
        }
        catch (Exception e) when (e is OperationCanceledException or WebSocketException or IOException) { }
        finally
        {
            Interlocked.Decrement(ref _links);
            if (_linksPerVisitor.AddOrUpdate(visitor, 0, (_, n) => n - 1) <= 0) _linksPerVisitor.TryRemove(new(visitor, 0));
        }
    }

    // A machine's end of a link, a WebSocket's: "ok" (a text) when it is linked, the bytes binary
    private sealed class LinkEnd(WebSocket ws) : LinkRooms.IEnd
    {
        public Task Linked(CancellationToken cancel) => ws.SendAsync("ok"u8.ToArray(), WebSocketMessageType.Text, true, cancel);

        public Task Send(ReadOnlyMemory<byte> bytes, CancellationToken cancel) => ws.SendAsync(bytes, WebSocketMessageType.Binary, true, cancel).AsTask();

        public async ValueTask<int> Receive(Memory<byte> into, CancellationToken cancel)
        {
            while (true)
            {
                var r = await ws.ReceiveAsync(into, cancel);
                if (r.MessageType == WebSocketMessageType.Close) return 0;
                if (r.Count > 0) return r.Count;                    // (an empty message is not the end)
            }
        }

        public Task EndSending() => ws.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, null, CancellationToken.None);
    }

    private async Task Relay(WebSocket ws, string visitor, string host, int port, bool tls, bool anyCertificate)
    {
        var place = $"{host}:{port}";
        using var tcp = new TcpClient();
        Stream stream;
        try
        {
            using var connecting = CancellationTokenSource.CreateLinkedTokenSource(_stop.Token);
            connecting.CancelAfter(options.ConnectTimeout);
            IPAddress[] addresses = IPAddress.TryParse(host, out var literal) ? [literal] : await Dns.GetHostAddressesAsync(host, connecting.Token);
            var allowed = options.Private ? addresses : addresses.Where(a => !IsPrivate(a)).ToArray();
            if (allowed.Length == 0)
            {
                Log($"{visitor} → {place}: refused, {(addresses.Length == 0 ? "no such computer" : "an address of the server's own network")}");
                await Refuse(ws, addresses.Length == 0 ? ErrNotFound : ErrAccess,
                    addresses.Length == 0 ? "no such computer" : "not into the server's own network");
                return;
            }
            await tcp.ConnectAsync(allowed, port, connecting.Token);
            tcp.NoDelay = true;
            stream = tcp.GetStream();
            if (tls)
            {
                var ssl = new SslStream(stream, false, anyCertificate ? (_, _, _, _) => true : null);
                await ssl.AuthenticateAsClientAsync(new SslClientAuthenticationOptions { TargetHost = host }, connecting.Token);
                stream = ssl;
            }
        }
        catch (Exception e)
        {
            var (code, why) = e switch
            {
                SocketException { SocketErrorCode: SocketError.HostNotFound or SocketError.NoData } => (ErrNotFound, "no such computer"),
                SocketException { SocketErrorCode: SocketError.ConnectionRefused or SocketError.HostUnreachable or SocketError.NetworkUnreachable }
                    => (ErrNotFound, "nobody answers on that port"),
                AuthenticationException => (ErrAccess, "its certificate is not one to trust"),
                _ => (ErrIo, "it took too long, or broke"),
            };
            Log($"{visitor} → {place}: {why}");
            await Refuse(ws, code, why);
            return;
        }

        Log($"{visitor} → {place}{(tls ? " (TLS)" : "")}: connected");
        long sent = 0, received = 0;
        await using (stream)
        {
            await ws.SendAsync("ok"u8.ToArray(), WebSocketMessageType.Text, true, _stop.Token);
            using var ending = CancellationTokenSource.CreateLinkedTokenSource(_stop.Token);
            var toServer = Task.Run(async () =>
            {
                var buffer = new byte[16384];
                try
                {
                    while (true)
                    {
                        var r = await ws.ReceiveAsync(buffer, ending.Token);
                        if (r.MessageType == WebSocketMessageType.Close) break;
                        await stream.WriteAsync(buffer.AsMemory(0, r.Count), ending.Token);
                        if (r.EndOfMessage) await stream.FlushAsync(ending.Token);
                        sent += r.Count;
                    }
                    tcp.Client.Shutdown(SocketShutdown.Send);
                }
                catch (Exception) { }
            });
            var toPage = Task.Run(async () =>
            {
                var buffer = new byte[16384];
                try
                {
                    int n;
                    while ((n = await stream.ReadAsync(buffer, ending.Token)) > 0)
                    {
                        await ws.SendAsync(buffer.AsMemory(0, n), WebSocketMessageType.Binary, true, ending.Token);
                        received += n;
                    }
                    await ws.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, "closed", ending.Token);
                }
                catch (Exception) { }
            });
            await Task.WhenAny(toServer, toPage);
            ending.CancelAfter(TimeSpan.FromSeconds(5));            // the other way a moment to finish
            await Task.WhenAll(toServer, toPage);
        }
        Log($"{visitor} → {place}: closed, {sent} bytes sent, {received} received");
    }

    private static async Task Refuse(WebSocket ws, int code, string why)
    {
        try
        {
            await ws.SendAsync(Encoding.UTF8.GetBytes($"error {code.ToString(System.Globalization.CultureInfo.InvariantCulture)} {why}"), WebSocketMessageType.Text, true, CancellationToken.None);
            await ws.CloseOutputAsync(WebSocketCloseStatus.PolicyViolation, null, CancellationToken.None);
        }
        catch (Exception) { }
    }

    private static async Task Answer(Stream stream, string status, string text)
    {
        var body = Encoding.UTF8.GetBytes(text);
        try
        {
            await stream.WriteAsync(Encoding.ASCII.GetBytes(
                $"HTTP/1.1 {status}\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: {body.Length}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"));
            await stream.WriteAsync(body);
        }
        catch (Exception) { }
    }

    /// <summary>An address of a network of one's own (the server's home, its own computer), or none to reach.</summary>
    public static bool IsPrivate(IPAddress a)
    {
        if (a.IsIPv4MappedToIPv6) a = a.MapToIPv4();
        if (a.AddressFamily == AddressFamily.InterNetwork)
        {
            var b = a.GetAddressBytes();
            return b[0] is 0 or 10 or 127 || b[0] >= 224
                || b[0] == 100 && (b[1] & 0xC0) == 64           // 100.64/10, the carriers' own
                || b[0] == 169 && b[1] == 254
                || b[0] == 172 && (b[1] & 0xF0) == 16
                || b[0] == 192 && b[1] == 168
                || b[0] == 192 && b[1] == 0 && b[2] == 0
                || b[0] == 198 && (b[1] & 0xFE) == 18;
        }
        if (a.AddressFamily == AddressFamily.InterNetworkV6)
        {
            if (IPAddress.IsLoopback(a) || a.Equals(IPAddress.IPv6Any) || a.IsIPv6LinkLocal || a.IsIPv6SiteLocal || a.IsIPv6Multicast) return true;
            var b = a.GetAddressBytes();
            if ((b[0] & 0xFE) == 0xFC) return true;            // fc00::/7, unique local
            if (b[0] == 0 && b[1] == 0x64 && b[2] == 0xFF && b[3] == 0x9B)   // 64:ff9b::/96, IPv4 through NAT64
                return IsPrivate(new IPAddress(b[12..16]));
            return false;
        }
        return true;
    }

    /// <summary>An HTTP request's first line and headers (what follows them, its body, left in the stream).</summary>
    internal sealed class Request
    {
        public string Method { get; private init; } = "";
        public string Path { get; private init; } = "";

        /// <summary>Its body's length, or null when it says none.</summary>
        public long? ContentLength => long.TryParse(Header("Content-Length"), out var n) && n >= 0 ? n : null;
        private readonly Dictionary<string, string> _headers = new(StringComparer.OrdinalIgnoreCase);

        public static async Task<Request?> Read(NetworkStream stream, CancellationToken cancel)
        {
            var bytes = new List<byte>();
            var one = new byte[1];
            while (bytes.Count < 8192)
            {
                if (await stream.ReadAsync(one, cancel) == 0) return null;
                bytes.Add(one[0]);
                var n = bytes.Count;
                if (n >= 4 && bytes[n - 4] == '\r' && bytes[n - 3] == '\n' && bytes[n - 2] == '\r' && bytes[n - 1] == '\n') break;
            }
            var lines = Encoding.ASCII.GetString([.. bytes]).Split("\r\n");
            var first = lines[0].Split(' ');
            if (first.Length < 3 || first[0] is not ("GET" or "PUT" or "POST" or "DELETE")) return null;
            var request = new Request { Method = first[0], Path = first[1] };
            foreach (var line in lines.Skip(1))
            {
                var colon = line.IndexOf(':');
                if (colon > 0) request._headers[line[..colon].Trim()] = line[(colon + 1)..].Trim();
            }
            return request;
        }

        public string? Header(string name) => _headers.GetValueOrDefault(name);

        public Dictionary<string, string> Query
        {
            get
            {
                var query = new Dictionary<string, string>(StringComparer.Ordinal);
                var q = Path.IndexOf('?');
                if (q < 0) return query;
                foreach (var pair in Path[(q + 1)..].Split('&', StringSplitOptions.RemoveEmptyEntries))
                {
                    var eq = pair.IndexOf('=');
                    var (k, v) = eq < 0 ? (pair, "") : (pair[..eq], pair[(eq + 1)..]);
                    query[Uri.UnescapeDataString(k)] = Uri.UnescapeDataString(v.Replace('+', ' '));
                }
                return query;
            }
        }

        public bool IsWebSocket(out string key)
        {
            key = Header("Sec-WebSocket-Key") ?? "";
            return key.Length > 0
                && string.Equals(Header("Upgrade"), "websocket", StringComparison.OrdinalIgnoreCase)
                && (Header("Connection") ?? "").Contains("upgrade", StringComparison.OrdinalIgnoreCase)
                && Header("Sec-WebSocket-Version") == "13";
        }

        /// <summary>From the page this server serves (a program elsewhere sends no Origin): one of those given, or
        /// else its Origin's host the one the request came to</summary>
        public bool FromPage(IReadOnlyList<string>? origins)
        {
            if (Header("Origin") is not { } origin) return true;
            if (origins is not null)
                return origins.Any(o => o == "*" || string.Equals(o, origin.TrimEnd('/'), StringComparison.OrdinalIgnoreCase));
            if (!Uri.TryCreate(origin, UriKind.Absolute, out var u)) return false;
            var host = Header("X-Forwarded-Host") ?? Header("Host") ?? "";
            return string.Equals(u.Authority, host, StringComparison.OrdinalIgnoreCase)
                || string.Equals(u.Host, host, StringComparison.OrdinalIgnoreCase);
        }

        /// <summary>Who asked: the address Caddy says it came from (it listens on this computer only), or the socket's own</summary>
        public string Visitor(TcpClient client)
        {
            var remote = (client.Client.RemoteEndPoint as IPEndPoint)?.Address;
            if (remote is not null && IPAddress.IsLoopback(remote) && Header("X-Forwarded-For") is { } forwarded)
                return forwarded.Split(',')[0].Trim();
            return remote?.ToString() ?? "?";
        }
    }
}
