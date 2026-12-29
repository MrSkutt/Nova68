using System.Net.Security;
using System.Net.Sockets;
using System.Net.WebSockets;
using System.Text;

namespace Nova68.Core;

/// <summary>Where a connection is: HOST_NETSTATE gives it in its top byte.</summary>
public enum NetLinkState
{
    /// <summary>Still being made: what is written waits, nothing has come.</summary>
    Connecting = 0,
    /// <summary>Made: bytes go both ways.</summary>
    Open = 1,
    /// <summary>The other end has closed it: what came before can still be read.</summary>
    Closed = 2,
    /// <summary>It could not be made, or broke: <see cref="INetLink.Error"/> says why.</summary>
    Failed = 3,
}

/// <summary>
/// A connection over the net that a program opened (HOST_OPEN of tcp:// or tls://). Nothing here waits:
/// what has come is read, what is written is sent while the program goes on.
/// </summary>
public interface INetLink : IDisposable
{
    NetLinkState State { get; }

    /// <summary>Why it failed, as the host's errors (ERR_NOT_FOUND, ERR_ACCESS, ERR_IO); 0 while it has not.</summary>
    int Error { get; }

    /// <summary>The bytes that have come and are not read yet.</summary>
    int Waiting { get; }

    /// <summary>As much of what has come as fits → how much; 0 when nothing has.</summary>
    int Read(Span<byte> into);

    /// <summary>Bytes to send → how many it took (fewer when much is still waiting to go).</summary>
    int Write(ReadOnlySpan<byte> bytes);

    /// <summary>The terminal's new size, in columns and rows (an SSH session's; others take no notice).</summary>
    void Resize(int cols, int rows) { }
}

/// <summary>A connection that could not be made at all: it failed with <see cref="Error"/>.</summary>
public sealed class FailedLink(int error) : INetLink
{
    public NetLinkState State => NetLinkState.Failed;
    public int Error => error;
    public int Waiting => 0;
    public int Read(Span<byte> into) => 0;
    public int Write(ReadOnlySpan<byte> bytes) => 0;
    public void Dispose() { }
}

/// <summary>Makes connections for programs. Set on <see cref="HostInterface.Links"/> by the host; null where there is no net.</summary>
public interface INetLinks
{
    /// <summary>A connection to <paramref name="host"/>'s port, being made; with TLS the host does the encryption,
    /// trusting any certificate when asked (as Gemini's own, signed by themselves).</summary>
    INetLink Connect(string host, int port, bool tls, bool anyCertificate);

    /// <summary>
    /// An SSH session to <paramref name="host"/>'s port as <paramref name="user"/>, a terminal of
    /// <paramref name="cols"/> × <paramref name="rows"/>: the host does SSH, and asks what it must (a
    /// password, whether to trust a host key it does not know) through the connection itself, as text
    /// to show and lines typed. None where the host has no SSH.
    /// </summary>
    INetLink ConnectSsh(string user, string host, int port, int cols, int rows) => new FailedLink(HostInterface.ErrNoNet);

    /// <summary>The link (HOST_OPEN of link://…): a connection to the other machine that opens the same name, being
    /// made until there is one, or to a room. None where the host has no link.</summary>
    INetLink Pair(LinkCable cable) => new FailedLink(HostInterface.ErrNoNet);

    /// <summary>False: a program's own connections cannot be made from here, only links through a server that is
    /// named (a web page whose server has no relay).</summary>
    bool Reaches => true;
}

/// <summary>TCP connections, with TLS when asked, made from the computer the machine runs on.</summary>
public sealed class NetLinks : INetLinks
{
    public INetLink Connect(string host, int port, bool tls, bool anyCertificate) => new TcpLink(host, port, tls, anyCertificate);

    /// <summary>The link between the machines on this computer, through its <see cref="Switchboard"/>, or through the
    /// server named.</summary>
    public INetLink Pair(LinkCable cable) =>
        !LinkRooms.IsName(cable.Name) || !LinkRooms.IsPlaces(cable.Places) ? new FailedLink(HostInterface.ErrBadArgument)
        : cable.Address is { } server ? new TcpLink(server)
        : Switchboard.Pair(cable);
}

/// <summary>
/// One TCP connection: made, read and written on tasks of its own. What comes is kept (up to
/// <see cref="InMax"/>: past that it is not read, so the other end waits); what is written is kept
/// until sent (up to <see cref="OutMax"/>). Closing it sends what is left first.
/// </summary>
public sealed class TcpLink : INetLink
{
    public const int InMax = 64 << 10;
    public const int OutMax = 64 << 10;
    private static readonly TimeSpan ConnectTimeout = TimeSpan.FromSeconds(20);
    private static readonly TimeSpan CloseTimeout = TimeSpan.FromSeconds(5);

    private readonly object _lock = new();
    private readonly Queue<byte> _in = new();
    private readonly Queue<byte> _out = new();
    private readonly SemaphoreSlim _roomIn = new(0), _toSend = new(0);
    private readonly CancellationTokenSource _cancel = new();
    private NetLinkState _state = NetLinkState.Connecting;
    private int _error;
    private bool _closing;

    public TcpLink(string host, int port, bool tls, bool anyCertificate) =>
        _ = Task.Run(() => Run(host, port, tls, anyCertificate, null));

    // A link through a server's relay (/relay/link): a WebSocket there, which says "ok" when it is linked
    internal TcpLink(Uri server) => _ = Task.Run(() => RunLink(server));

    // One that is made, once connected, only when <paramref name="handshake"/> is done (the switchboard's: being made
    // until the other machine is there); refused, the switchboard is started here and it is tried again
    internal TcpLink(Func<Stream, CancellationToken, Task> handshake) =>
        _ = Task.Run(() => Run("127.0.0.1", Switchboard.Port, false, false, handshake));

    public NetLinkState State { get { lock (_lock) return _state; } }
    public int Error { get { lock (_lock) return _error; } }
    public int Waiting { get { lock (_lock) return _in.Count; } }

    public int Read(Span<byte> into)
    {
        int n;
        lock (_lock)
        {
            n = Math.Min(into.Length, _in.Count);
            for (var i = 0; i < n; i++) into[i] = _in.Dequeue();
        }
        if (n > 0) _roomIn.Release();
        return n;
    }

    public int Write(ReadOnlySpan<byte> bytes)
    {
        int n;
        lock (_lock)
        {
            if (_state is NetLinkState.Closed or NetLinkState.Failed || _closing) return 0;
            n = Math.Min(bytes.Length, OutMax - _out.Count);
            for (var i = 0; i < n; i++) _out.Enqueue(bytes[i]);
        }
        if (n > 0) _toSend.Release();
        return n;
    }

    /// <summary>Closed: what is still to be sent goes first (for a few seconds at most).</summary>
    public void Dispose()
    {
        lock (_lock)
        {
            if (_closing) return;
            _closing = true;
        }
        _toSend.Release();
        _roomIn.Release();
        _cancel.CancelAfter(CloseTimeout);
    }

    private void Fail(int error)
    {
        lock (_lock)
        {
            if (_state is NetLinkState.Failed or NetLinkState.Closed) return;
            _state = NetLinkState.Failed;
            _error = error;
        }
    }

    private TcpClient _tcp = new();

    private async Task Run(string host, int port, bool tls, bool anyCertificate, Func<Stream, CancellationToken, Task>? handshake)
    {
        try { await Running(host, port, tls, anyCertificate, handshake); }
        finally { _tcp.Dispose(); }
    }

    private async Task Running(string host, int port, bool tls, bool anyCertificate, Func<Stream, CancellationToken, Task>? handshake)
    {
        var cancel = _cancel.Token;
        Stream stream;
        try
        {
            using (var connecting = CancellationTokenSource.CreateLinkedTokenSource(cancel))
            {
                connecting.CancelAfter(ConnectTimeout);
                for (var tries = 0; ; tries++)
                {
                    try
                    {
                        await _tcp.ConnectAsync(host, port, connecting.Token);
                        break;
                    }
                    catch (SocketException e) when (handshake is not null && tries < 20 && e.SocketErrorCode == SocketError.ConnectionRefused)
                    {
                        Switchboard.Start();                    // none yet: this machine's host keeps it (or another's just did)
                        _tcp.Dispose();
                        _tcp = new TcpClient();
                        await Task.Delay(25, connecting.Token);
                    }
                }
                _tcp.NoDelay = true;
                stream = _tcp.GetStream();
                if (tls)
                {
                    var ssl = new SslStream(stream, false, anyCertificate ? (_, _, _, _) => true : null);
                    await ssl.AuthenticateAsClientAsync(new SslClientAuthenticationOptions { TargetHost = host }, connecting.Token);
                    stream = ssl;
                }
            }
            if (handshake is not null) await handshake(stream, cancel);
        }
        catch (SocketException e) when (e.SocketErrorCode is SocketError.HostNotFound or SocketError.NoData
                                                            or SocketError.ConnectionRefused or SocketError.HostUnreachable
                                                            or SocketError.NetworkUnreachable)
        {
            Fail(HostInterface.ErrNotFound);                // no such computer, or none answering on that port
            return;
        }
        catch (System.Security.Authentication.AuthenticationException)
        {
            Fail(HostInterface.ErrAccess);                  // its certificate is not one to trust
            return;
        }
        catch (Exception)
        {
            Fail(HostInterface.ErrIo);                      // it took too long, or broke on the way
            return;
        }

        await Going(stream, () => { _tcp.Client.Shutdown(SocketShutdown.Send); return Task.CompletedTask; });
    }

    // Made: bytes both ways, until it is closed or ends
    private async Task Going(Stream stream, Func<Task> endSending)
    {
        var cancel = _cancel.Token;
        await using (stream)
        {
            lock (_lock)
            {
                if (_state == NetLinkState.Connecting) _state = NetLinkState.Open;
            }
            var reading = Reading(stream, cancel);
            await Sending(stream, cancel);
            if (!reading.IsCompleted)
            {
                try { await endSending(); } catch (Exception) { }
                _cancel.Cancel();
            }
            try { await reading; } catch (Exception) { }
        }
    }

    private sealed class RefusedException(int error) : Exception
    {
        public int Error => error;
    }

    private async Task RunLink(Uri server)
    {
        var cancel = _cancel.Token;
        using var ws = new ClientWebSocket();
        ws.Options.KeepAliveInterval = TimeSpan.FromSeconds(15);
        ws.Options.KeepAliveTimeout = TimeSpan.FromSeconds(20);
        try
        {
            using (var connecting = CancellationTokenSource.CreateLinkedTokenSource(cancel))
            {
                connecting.CancelAfter(ConnectTimeout);
                await ws.ConnectAsync(server, connecting.Token);
            }
            var buffer = new byte[256];                     // "ok" once it is linked, however long that takes, or "error N why"
            var said = await ws.ReceiveAsync(buffer, cancel);
            var text = said.MessageType == WebSocketMessageType.Text ? Encoding.UTF8.GetString(buffer, 0, said.Count) : "";
            if (text != "ok")
                throw new RefusedException(text.Split(' ') is ["error", var code, ..] && int.TryParse(code, out var n) && n < 0 ? n : HostInterface.ErrIo);
        }
        catch (RefusedException e)
        {
            Fail(e.Error);
            return;
        }
        catch (WebSocketException e)
        {
            // no such computer, or none answering there; or one that answers, but has no link (or a proxy before it
            // that does not let WebSockets through)
            Fail(e.InnerException is HttpRequestException { HttpRequestError: HttpRequestError.NameResolutionError or HttpRequestError.ConnectionError }
                ? HostInterface.ErrNotFound
                : e.InnerException is HttpRequestException { HttpRequestError: HttpRequestError.SecureConnectionError } ? HostInterface.ErrAccess
                : HostInterface.ErrNoNet);
            return;
        }
        catch (Exception)
        {
            Fail(HostInterface.ErrIo);
            return;
        }
        await Going(WebSocketStream.Create(ws, WebSocketMessageType.Binary), () => ws.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, null, CancellationToken.None));
    }

    // What comes kept, until there is no room (the other end then waits) or it ends
    private async Task Reading(Stream stream, CancellationToken cancel)
    {
        var buffer = new byte[4096];
        try
        {
            while (true)
            {
                int room;
                lock (_lock)
                {
                    if (_closing) return;
                    room = InMax - _in.Count;
                }
                if (room == 0)
                {
                    await _roomIn.WaitAsync(cancel);
                    continue;
                }
                var n = await stream.ReadAsync(buffer.AsMemory(0, Math.Min(room, buffer.Length)), cancel);
                lock (_lock)
                {
                    if (n == 0)
                    {
                        if (_state == NetLinkState.Open) _state = NetLinkState.Closed;
                        break;
                    }
                    for (var i = 0; i < n; i++) _in.Enqueue(buffer[i]);
                }
            }
        }
        catch (OperationCanceledException) { }
        catch (Exception) { Fail(HostInterface.ErrIo); }
        _toSend.Release();                                  // (the sending sees it ended)
    }

    // What is written sent, until it is closed and all has gone, or the connection ends
    private async Task Sending(Stream stream, CancellationToken cancel)
    {
        var buffer = new byte[4096];
        try
        {
            while (true)
            {
                int n;
                bool closing;
                lock (_lock)
                {
                    n = Math.Min(buffer.Length, _out.Count);
                    for (var i = 0; i < n; i++) buffer[i] = _out.Dequeue();
                    closing = _closing;
                    if (n == 0 && (closing || _state != NetLinkState.Open)) return;
                }
                if (n == 0)
                {
                    await _toSend.WaitAsync(cancel);
                    continue;
                }
                await stream.WriteAsync(buffer.AsMemory(0, n), cancel);
                await stream.FlushAsync(cancel);
            }
        }
        catch (OperationCanceledException) { }
        catch (Exception) { Fail(HostInterface.ErrIo); }
    }
}
