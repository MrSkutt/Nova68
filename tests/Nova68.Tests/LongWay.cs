using System.Net;
using System.Net.Sockets;
using System.Threading.Channels;

namespace Nova68.Tests;

/// <summary>A port here that leads to another one here, as if it were far away: everything takes a while each way.</summary>
internal static class LongWay
{
    private static long _late;

    /// <summary>How many milliseconds after its time something has gone out at most: next to nothing, but on a computer
    /// with more to do than it can.</summary>
    public static int Late => (int)Interlocked.Read(ref _late);

    public static TcpListener To(int port, int milliseconds)
    {
        var far = new TcpListener(IPAddress.Loopback, 0);
        far.Start();
        _ = Task.Run(async () =>
        {
            try
            {
                while (true)
                {
                    var from = await far.AcceptTcpClientAsync();
                    var to = new TcpClient { NoDelay = true };
                    from.NoDelay = true;
                    await to.ConnectAsync(IPAddress.Loopback, port);
                    _ = Carry(from.GetStream(), to.GetStream(), milliseconds);
                    _ = Carry(to.GetStream(), from.GetStream(), milliseconds);
                }
            }
            catch (Exception e) when (e is SocketException or ObjectDisposedException) { }
        });
        return far;
    }

    private static async Task Carry(NetworkStream from, NetworkStream to, int milliseconds)
    {
        var on = Channel.CreateUnbounded<(DateTime At, byte[] Bytes)>();
        _ = Task.Run(async () =>
        {
            try
            {
                await foreach (var (at, bytes) in on.Reader.ReadAllAsync())
                {
                    var left = at - DateTime.UtcNow;
                    if (left > TimeSpan.Zero) await Task.Delay(left);
                    var late = (long)(DateTime.UtcNow - at).TotalMilliseconds;
                    for (long was; late > (was = Interlocked.Read(ref _late)) && Interlocked.CompareExchange(ref _late, late, was) != was;) { }
                    await to.WriteAsync(bytes);
                }
                to.Socket.Shutdown(SocketShutdown.Send);
            }
            catch (Exception e) when (e is IOException or SocketException or ObjectDisposedException) { }
        });
        var buffer = new byte[4096];
        try
        {
            for (int n; (n = await from.ReadAsync(buffer)) > 0;)
                on.Writer.TryWrite((DateTime.UtcNow.AddMilliseconds(milliseconds), buffer[..n]));
        }
        catch (Exception e) when (e is IOException or ObjectDisposedException) { }
        on.Writer.Complete();
    }
}
