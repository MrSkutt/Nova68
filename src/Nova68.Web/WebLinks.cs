using System.Runtime.InteropServices.JavaScript;
using Nova68.Core;

namespace Nova68.Web;

/// <summary>
/// A program's connections in the browser, which makes none itself: a WebSocket to the server's
/// relay (Nova68.Relay, beside Caddy), which makes the connection, TLS too, and says "ok" or
/// "error N" first; then binary messages both ways. The page's WebSocket events come back in
/// here (<see cref="Program.LinkOpened"/> …) between frames, on the page's one thread. A link (link://)
/// goes to the same relay, or to the server it names; no relay ("") and only the latter can be made.
/// </summary>
[System.Runtime.Versioning.SupportedOSPlatform("browser")]
public sealed partial class WebLinks(string relay) : INetLinks
{
    private static readonly Dictionary<int, WebLink> s_links = [];

    public INetLink Connect(string host, int port, bool tls, bool anyCertificate)
    {
        if (!Reaches) return new FailedLink(HostInterface.ErrNoNet);
        return Open($"{relay}connect?host={Uri.EscapeDataString(host)}&port={port}&tls={(tls ? 1 : 0)}&any={(anyCertificate ? 1 : 0)}");
    }

    /// <summary>The page's server has a relay (<paramref name="relay"/>, its WebSocket address up to "relay/").</summary>
    public bool Reaches => relay.Length > 0;

    public INetLink Pair(LinkCable cable)
    {
        if (cable.Address is { } server) return Open(server.AbsoluteUri, true);
        return Reaches ? Open($"{relay[..^"relay/".Length]}{cable.Query}", true) : new FailedLink(HostInterface.ErrNoNet);
    }

    private static WebLink Open(string url, bool cable = false)
    {
        var link = new WebLink { Cable = cable };
        link.Id = LinkOpen(url);
        s_links[link.Id] = link;
        return link;
    }

    internal static void Opened(int id)
    {
        if (s_links.TryGetValue(id, out var link)) link.Opened();
    }

    internal static void Failed(int id, int error)
    {
        if (s_links.TryGetValue(id, out var link)) link.Fail(error);
    }

    internal static void Data(int id, byte[] bytes)
    {
        if (s_links.TryGetValue(id, out var link)) link.Came(bytes);
    }

    internal static void Closed(int id)
    {
        if (s_links.TryGetValue(id, out var link)) link.Ended();
    }

    [JSImport("linkOpen", "main.js")]
    private static partial int LinkOpen(string url);

    [JSImport("linkSend", "main.js")]
    private static partial void LinkSend(int id, [JSMarshalAs<JSType.MemoryView>] Span<byte> bytes);

    [JSImport("linkClose", "main.js")]
    private static partial void LinkClose(int id);

    private sealed class WebLink : INetLink
    {
        private readonly Queue<byte> _in = new();
        private readonly List<byte> _out = [];          // written before it was made
        private NetLinkState _state = NetLinkState.Connecting;
        private int _error;

        public int Id { get; set; }
        public bool Cable { get; init; }
        public NetLinkState State => _state;
        public int Error => _error;
        public int Waiting => _in.Count;

        public int Read(Span<byte> into)
        {
            var n = Math.Min(into.Length, _in.Count);
            for (var i = 0; i < n; i++) into[i] = _in.Dequeue();
            return n;
        }

        public int Write(ReadOnlySpan<byte> bytes)
        {
            switch (_state)
            {
                case NetLinkState.Open:
                    var copy = bytes.ToArray();
                    LinkSend(Id, copy);
                    return copy.Length;
                case NetLinkState.Connecting:
                    var n = Math.Min(bytes.Length, TcpLink.OutMax - _out.Count);
                    _out.AddRange(bytes[..n]);
                    return n;
                default:
                    return 0;
            }
        }

        public void Opened()
        {
            if (_state != NetLinkState.Connecting) return;
            _state = NetLinkState.Open;
            if (_out.Count > 0) LinkSend(Id, _out.ToArray());
            _out.Clear();
        }

        public void Fail(int error)
        {
            if (_state is NetLinkState.Closed or NetLinkState.Failed) return;
            _state = NetLinkState.Failed;
            _error = error;
        }

        public void Came(byte[] bytes)
        {
            if (_in.Count + bytes.Length > TcpLink.InMax * 4)          // a program that never reads: the rest dropped,
            {
                if (!Cable) return;                                    // but a link's words are not to come in halves:
                Fail(HostInterface.ErrIo);                             // it is broken
                LinkClose(Id);
                return;
            }
            foreach (var b in bytes) _in.Enqueue(b);
        }

        // The relay closed it: made, it ended; never made, it failed
        public void Ended()
        {
            if (_state == NetLinkState.Open) _state = NetLinkState.Closed;
            else Fail(HostInterface.ErrIo);
        }

        public void Dispose()
        {
            s_links.Remove(Id);
            LinkClose(Id);
        }
    }
}
