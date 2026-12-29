using System.Net;
using System.Net.Sockets;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// The link between the machines on one computer (HOST_OPEN of link://name): <see cref="LinkRooms"/> on the
/// computer's own loopback. The host of the first machine to need it starts it, in its own process, and keeps it
/// while it runs. A machine's end is a <see cref="TcpLink"/> to it, being made until it is linked.
/// </summary>
/// <remarks>
/// It says <c>NOVA68 LINK 1</c> to each that comes; that one gives the name on a line of its own (a room's with its
/// places after it: <c>name?4</c>); when it is linked it is told <c>PAIRED</c>, and from then on come the bytes.
/// </remarks>
public static class Switchboard
{
    /// <summary>Its port, on 127.0.0.1.</summary>
    public const int Port = 6868;

    private const string Greeting = "NOVA68 LINK 1", Paired = "PAIRED";

    private static readonly Lock _lock = new();
    private static readonly LinkRooms _rooms = new();
    private static TcpListener? _listener;

    /// <summary>This machine's end of the link on this computer.</summary>
    public static INetLink Pair(LinkCable cable) => new TcpLink(async (stream, cancel) =>
    {
        if (await LinkRooms.Line(stream, cancel) != Greeting) throw new IOException("not the switchboard");
        var line = cable.Places > 0 ? $"{cable.Name}?{cable.Places}" : cable.Name;
        await stream.WriteAsync(Encoding.ASCII.GetBytes(line + "\n"), cancel);
        if (await LinkRooms.Line(stream, cancel) != Paired) throw new IOException("not paired");
    });

    /// <summary>The switchboard started in this process, unless it is already (here, or the port is another's).</summary>
    public static void Start()
    {
        lock (_lock)
        {
            if (_listener is not null) return;
            var listener = new TcpListener(IPAddress.Loopback, Port);
            try { listener.Start(); }
            catch (SocketException) { return; }             // (another process's: it is used)
            _listener = listener;
            _ = Accepting(listener);
        }
    }

    private static async Task Accepting(TcpListener listener)
    {
        while (true)
        {
            Socket socket;
            try { socket = await listener.AcceptSocketAsync(); }
            catch (Exception) { return; }
            _ = Serving(socket);
        }
    }

    private static async Task Serving(Socket socket)
    {
        socket.NoDelay = true;
        try
        {
            await using var stream = new NetworkStream(socket, ownsSocket: true);
            await stream.WriteAsync(Encoding.ASCII.GetBytes(Greeting + "\n"));
            string? line;
            using (var naming = new CancellationTokenSource(TimeSpan.FromSeconds(10))) line = await LinkRooms.Line(stream, naming.Token);
            if (line is null || LinkCable.Parse("link://" + line) is not { Host: null } cable) return;
            await _rooms.Serve(new End(socket, stream), cable.Name, cable.Places, null, CancellationToken.None);
        }
        catch (Exception) { }
    }

    private sealed class End(Socket socket, NetworkStream stream) : LinkRooms.IEnd
    {
        public Task Linked(CancellationToken cancel) => stream.WriteAsync(Encoding.ASCII.GetBytes(Paired + "\n"), cancel).AsTask();
        public Task Send(ReadOnlyMemory<byte> bytes, CancellationToken cancel) => stream.WriteAsync(bytes, cancel).AsTask();
        public ValueTask<int> Receive(Memory<byte> into, CancellationToken cancel) => stream.ReadAsync(into, cancel);
        public Task EndSending()
        {
            socket.Shutdown(SocketShutdown.Send);
            return Task.CompletedTask;
        }
    }
}
