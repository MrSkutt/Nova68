using System.Globalization;

namespace Nova68.Core;

/// <summary>
/// A link's address: <c>link://name</c>, a cable between two machines, or <c>link://name?4</c>, a room for up to so
/// many (2–16); with a server before the name, <c>link://nova.example.org/name?4</c>, over the internet, through the
/// server's nova68-relay (its /relay/link): encrypted, or not when a port is given (<c>nova.home:8068</c>; 443 is).
/// </summary>
public sealed record LinkCable(string Name, int Places = 0, string? Host = null, int Port = 443)
{
    private const string Scheme = "link://";

    public bool Tls => Port == 443;

    /// <summary>Whether the text is a link's address at all, right or not.</summary>
    public static bool Is(string address) => address.StartsWith(Scheme, StringComparison.OrdinalIgnoreCase);

    /// <summary>The address's parts, or null when it is not one, or not right.</summary>
    public static LinkCable? Parse(string address)
    {
        if (!Is(address)) return null;
        var rest = address[Scheme.Length..];
        var places = 0;
        if (rest.LastIndexOf('?') is >= 0 and var q)
        {
            if (!int.TryParse(rest[(q + 1)..], NumberStyles.None, CultureInfo.InvariantCulture, out places)
                || places == 0 || !LinkRooms.IsPlaces(places)) return null;
            rest = rest[..q];
        }
        var slash = rest.LastIndexOf('/');
        var name = rest[(slash + 1)..];
        if (!LinkRooms.IsName(name)) return null;
        if (slash < 0) return new LinkCable(name, places);
        var server = rest[..slash];
        if (server.Contains('/') || !Uri.TryCreate("tcp://" + server, UriKind.Absolute, out var uri)
            || uri.DnsSafeHost.Length == 0 || uri.UserInfo.Length > 0 || uri.Query.Length > 0 || uri.Port == 0) return null;
        return new LinkCable(name, places, uri.DnsSafeHost, uri.Port < 0 ? 443 : uri.Port);
    }

    /// <summary>What a server's relay is asked at (after its address): the name, and a room's places.</summary>
    public string Query => $"relay/link?name={Uri.EscapeDataString(Name)}&places={Places.ToString(CultureInfo.InvariantCulture)}";

    /// <summary>The server's address for a WebSocket (none: null).</summary>
    public Uri? Address => Host is null ? null
        : new Uri($"{(Tls ? "wss" : "ws")}://{(Host.Contains(':') ? $"[{Host}]" : Host)}:{Port.ToString(CultureInfo.InvariantCulture)}/{Query}");

    public static implicit operator LinkCable(string name) => new(name);
}
