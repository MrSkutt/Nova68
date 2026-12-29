using Nova68.Relay;

// nova68-relay: programs in Nova 68's web page connect to other computers through the server. Caddy
// passes /relay to it (docker/Caddyfile); it listens on this computer only. Set in the environment:
//   NOVA68_RELAY=off              none: programs in the page reach no net (as without it)
//   NOVA68_RELAY_PORTS=23,70,…    the ports it connects to (telnet, Gopher, finger, Gemini, IRC)
//   NOVA68_RELAY_PRIVATE=1        into the server's own network too (a BBS at home); not by default
//   NOVA68_RELAY_PER_VISITOR=8    connections at once from one visitor
//   NOVA68_RELAY_ORIGINS=https://nova.example.org   the pages that may use it ("*" any); none given,
//                                the one at the address asked (behind a proxy that changes it, give it)
//   NOVA68_RELAY_LISTEN=127.0.0.1:8069
// where machines meet, to play together (link://<this server>/name, from any page and any Nova 68):
//   NOVA68_LINK=off               none
//   NOVA68_LINK_MAX=400           machines at once
// and the server's drive, written by the page through it (Caddy serves it read only at /drive):
//   NOVA68_DRIVE_WRITE=open       anyone may write there (a server at home); a word of your own: those
//                                 who give it (the page asks for it once); not set: nobody, read only
//   NOVA68_DRIVE=/drive           its folder
//   NOVA68_DRIVE_MAX_MB=64        a file's size at most
//   NOVA68_DRIVE_OWNER=1000:1000  whose what is written is (else root's, as the container runs)
var options = RelayOptions.FromEnvironment();
if (!options.Connect && !options.Link && options.Drive is null)
{
    Console.WriteLine("nova68-relay: off (NOVA68_RELAY and NOVA68_LINK, and NOVA68_DRIVE_WRITE not set)");
    return 0;
}
await using var relay = new RelayServer(options, Console.Out);
relay.Start();
Console.WriteLine($"nova68-relay: on {options.Listen}, "
    + (options.Connect ? $"to ports {options.Ports}{(options.Private ? ", the server's own network too" : "")}" : "connections off")
    + (options.Link ? "; links" : "")
    + (options.Drive is { } drive ? $"; the drive {drive.Root} written by {(drive.Write == DriveWrite.Open ? "anyone" : "those with its password")}" : ""));
var stopping = new TaskCompletionSource();
Console.CancelKeyPress += (_, e) => { e.Cancel = true; stopping.TrySetResult(); };
AppDomain.CurrentDomain.ProcessExit += (_, _) => stopping.TrySetResult();
await Task.WhenAny(stopping.Task, relay.Running);
return 0;
