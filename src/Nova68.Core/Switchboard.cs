using System.Net;
using System.Net.Sockets;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// The link cable between the machines on one computer (HOST_OPEN of link://name). A switchboard on the computer's
/// own loopback pairs the connections that give the same name, two by two, and passes what each sends to the
/// other; the host of the first machine to need it starts it, in its own process, and keeps it while it runs.
/// A machine's end is a <see cref="TcpLink"/> to it, being made until the other machine is there.
/// </summary>
/// <remarks>
/// It says <c>NOVA68 LINK 1</c> to each that comes; that one gives the name on a line of its own; when another has
/// given the same, both are told <c>PAIRED</c>, and from then on the bytes go through as they are. One of a pair
/// going away closes the other's end; one that goes while it waits is forgotten. A third with the same name waits
/// for a fourth.
/// </remarks>
public static class Switchboard
{
    /// <summary>Its port, on 127.0.0.1.</summary>
    public const int Port = 6868;

    private const string Greeting = "NOVA68 LINK 1", Paired = "PAIRED";
    private const int NameMax = 64;

    private static readonly Lock _lock = new();
    private static readonly Dictionary<string, End> _waiting = new(StringComparer.Ordinal);
    private static TcpListener? _listener;

    /// <summary>Whether the name is one a link can have: 1–64 letters, digits, '-', '_' and '.'.</summary>
    public static bool IsName(string name) =>
        name.Length is > 0 and <= NameMax && name.All(c => c is (>= 'a' and <= 'z') or (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '-' or '_' or '.');

    /// <summary>This machine's end of the link called <paramref name="name"/>.</summary>
    public static INetLink Pair(string name)
    {
        if (!IsName(name)) return new FailedLink(HostInterface.ErrBadArgument);
        return new TcpLink(async (stream, cancel) =>
        {
            if (await Line(stream, cancel) != Greeting) throw new IOException("not the switchboard");
            await stream.WriteAsync(Encoding.ASCII.GetBytes(name + "\n"), cancel);
            if (await Line(stream, cancel) != Paired) throw new IOException("not paired");
        });
    }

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

    private sealed class End(Socket socket, string name)
    {
        public Socket Socket { get; } = socket;
        public string Name { get; } = name;
        public TaskCompletionSource<End> Partner { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);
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
        End? me = null;
        try
        {
            await using var stream = new NetworkStream(socket, ownsSocket: false);
            await stream.WriteAsync(Encoding.ASCII.GetBytes(Greeting + "\n"));
            using (var naming = new CancellationTokenSource(TimeSpan.FromSeconds(10)))
            {
                var name = await Line(stream, naming.Token);
                if (name is null || !IsName(name)) return;
                me = new End(socket, name);
            }
            var paired = Encoding.ASCII.GetBytes(Paired + "\n");
            while (true)
            {
                End? other;
                lock (_lock)
                    if (!_waiting.Remove(me.Name, out other)) _waiting[me.Name] = me;
                if (other is null) break;                       // the first: it waits
                try { await other.Socket.SendAsync(paired); }
                catch (Exception)                               // (that one had gone: the next, or wait)
                {
                    other.Partner.TrySetCanceled();
                    continue;
                }
                await socket.SendAsync(paired);
                other.Partner.TrySetResult(me);
                me.Partner.TrySetResult(other);
                break;
            }
            var buffer = new byte[4096];
            while (true)
            {
                var n = await socket.ReceiveAsync(buffer);
                if (n == 0) break;
                var to = await me.Partner.Task;                 // (it says nothing before it is paired; if it does, it waits)
                await to.Socket.SendAsync(buffer.AsMemory(0, n));
            }
        }
        catch (Exception) { }
        finally
        {
            if (me is not null)
            {
                lock (_lock)
                    if (_waiting.TryGetValue(me.Name, out var w) && w == me) _waiting.Remove(me.Name);
                if (me.Partner.Task.IsCompletedSuccessfully)
                    try { me.Partner.Task.Result.Socket.Shutdown(SocketShutdown.Send); } catch (Exception) { }
                me.Partner.TrySetCanceled();
            }
            socket.Dispose();
        }
    }

    // A line (without its \n) read a byte at a time, so that nothing after it is taken; null at the end
    private static async Task<string?> Line(Stream stream, CancellationToken cancel)
    {
        var line = new StringBuilder();
        var one = new byte[1];
        while (line.Length <= NameMax + 16)
        {
            if (await stream.ReadAsync(one, cancel) == 0) return null;
            if (one[0] == '\n') return line.ToString();
            line.Append((char)one[0]);
        }
        return null;
    }
}
