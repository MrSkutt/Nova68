using System.Net.Security;
using System.Net.Sockets;
using System.Net.WebSockets;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// Makes the connections the host fetches over itself (NovaOS's browser, <see cref="NetPages"/>): a
/// stream to a host's port, TLS's encryption done on the way when asked.
/// </summary>
public interface INetConnector
{
    Task<Stream> ConnectAsync(string host, int port, bool tls, bool anyCertificate, CancellationToken cancel);
}

/// <summary>Straight from the computer the machine runs on.</summary>
public sealed class TcpConnector : INetConnector
{
    public async Task<Stream> ConnectAsync(string host, int port, bool tls, bool anyCertificate, CancellationToken cancel)
    {
        var socket = new Socket(SocketType.Stream, ProtocolType.Tcp);
        try
        {
            await socket.ConnectAsync(host, port, cancel);
            socket.NoDelay = true;
            Stream stream = new NetworkStream(socket, ownsSocket: true);
            if (!tls) return stream;
            var ssl = new SslStream(stream, false, anyCertificate ? (_, _, _, _) => true : null);
            try
            {
                await ssl.AuthenticateAsClientAsync(new SslClientAuthenticationOptions { TargetHost = host }, cancel);
            }
            catch
            {
                await ssl.DisposeAsync();
                throw;
            }
            return ssl;
        }
        catch
        {
            socket.Dispose();
            throw;
        }
    }
}

/// <summary>
/// Through a server's relay (Nova68.Relay, as the web version's server has), for a page that can
/// make no connections itself: a WebSocket to it (its address <paramref name="relay"/>,
/// ws:// or wss://…/relay/connect), which makes the connection, TLS too, and says "ok" or
/// "error N why"; then the bytes go as binary messages.
/// </summary>
public sealed class RelayConnector(string relay) : INetConnector
{
    public async Task<Stream> ConnectAsync(string host, int port, bool tls, bool anyCertificate, CancellationToken cancel)
    {
        var ws = new ClientWebSocket();
        try
        {
            var url = $"{relay}?host={Uri.EscapeDataString(host)}&port={port}&tls={(tls ? 1 : 0)}&any={(anyCertificate ? 1 : 0)}";
            await ws.ConnectAsync(new Uri(url), cancel);
            var buffer = new byte[1024];
            var first = await ws.ReceiveAsync(buffer, cancel);
            var said = first.MessageType == WebSocketMessageType.Text ? Encoding.UTF8.GetString(buffer, 0, first.Count) : "";
            if (said == "ok") return WebSocketStream.Create(ws, WebSocketMessageType.Binary, ownsWebSocket: true);
            // "error -3 port 21 is not one this relay connects to (…)": its why, without its number
            var parts = said.Split(' ', 3);
            throw new IOException(parts.Length == 3 && parts[0] == "error" ? "The server's relay: " + parts[2]
                : "The server's relay did not make the connection.");
        }
        catch
        {
            ws.Dispose();
            throw;
        }
    }
}
