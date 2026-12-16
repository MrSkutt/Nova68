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
if (RelayOptions.FromEnvironment() is not { } options)
{
    Console.WriteLine("nova68-relay: off (NOVA68_RELAY)");
    return 0;
}
await using var relay = new RelayServer(options, Console.Out);
relay.Start();
Console.WriteLine($"nova68-relay: on {options.Listen}, to ports {options.Ports}{(options.Private ? ", the server's own network too" : "")}");
var stopping = new TaskCompletionSource();
Console.CancelKeyPress += (_, e) => { e.Cancel = true; stopping.TrySetResult(); };
AppDomain.CurrentDomain.ProcessExit += (_, _) => stopping.TrySetResult();
await Task.WhenAny(stopping.Task, relay.Running);
return 0;
