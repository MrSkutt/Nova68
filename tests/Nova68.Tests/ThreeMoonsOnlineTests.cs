using System.Diagnostics;
using System.Net;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Relay;

namespace Nova68.Tests;

/// <summary>Three Moons online (HD/examples/asm/threemoons/online.i): two or three machines that meet in a room and
/// each work out the whole fight, from what every player holds down.</summary>
[Collection(nameof(CpuCollection))]
public class ThreeMoonsOnlineTests
{
    private const int Left = 0x50, Right = 0x4F, Space = 0x2C, Return = 0x28, Esc = 0x29;
    private const int Title = 0, Bow = 1, Fight = 2, Final = 4, Form = 5, Room = 6;
    private static readonly string[] Names = ["ann", "bo", "cy"];

    private static dynamic[] Meet(int count, string server = "", Action<string>? drive = null)
    {
        var room = "t" + Guid.NewGuid().ToString("N")[..8];
        var players = new dynamic[count];
        for (var i = 0; i < count; i++)
        {
            players[i] = MoonPlayer.Make(Names[i], room, server, i == 0 ? drive : null);
            players[i].Tap(Return);
            var p = players[i];
            Run(players[..(i + 1)], 400, () => p.W("net_me") == i + 1, "in the room as number " + (i + 1));
        }
        Run(players, 400, () => players.All(p => Enumerable.Range(0, count).All(i => p.B("net_ver", (uint)i) == p.Version)), "all have said hello");
        return players;
    }

    // All the machines a frame each, over and over, until it is so
    private static void Run(dynamic[] players, int frames, Func<bool> until, string what, Action<dynamic>? each = null)
    {
        for (var i = 0; i < frames; i++)
        {
            foreach (var p in players) { each?.Invoke(p); p.Frames(1); }
            if (until()) return;
            Thread.Sleep(each is null ? 2 : 0);                                 // (what is written goes through the switchboard's own threads)
        }
        Assert.Fail($"not {what}: " + string.Join("; ", players.Select(p =>
            $"state {p.W("state")} run {p.W("net_run")} f {p.L("net_f")} err {p.L("net_err")} off {p.W("net_off")} there {p.B("net_there")} wait {p.W("net_wait")}")));
    }

    // Each machine's fighters at each frame of the match: the same everywhere
    private static void Same(dynamic[] players, Dictionary<int, string> seen)
    {
        foreach (var p in players)
        {
            if ((int)p.W("net_run") != 1) continue;
            int f = p.L("net_f");
            string now = p.Fighters;
            if (seen.TryGetValue(f, out var fighters)) Assert.Equal(fighters, now);
            else seen[f] = now;
        }
    }

    // The host starts, and all are fighting
    private static void Start(dynamic[] players)
    {
        players[0].Hold(Space, true);
        Run(players, 200, () => players.All(p => p.W("state") == Bow && p.W("net_run") == 1), "bowing");
        players[0].Hold(Space, false);
        Run(players, 400, () => players.All(p => p.W("state") == Fight), "fighting");
    }

    private static void Go(dynamic[] players, Dictionary<int, string> seen, int frames)
    {
        var to = (int)players[0].L("net_f") + frames;
        Run(players, 20 * frames, () =>
        {
            Same(players, seen);
            return players.All(p => p.L("net_f") >= to || p.W("net_run") == 2);
        }, $"at {to}", p => p.Play());
    }

    [Fact]
    public void Two_fight_each_on_a_machine_and_both_see_the_same_match_to_its_end()
    {
        // the host's operator has the computer hard, the blows throwing far and the music off: the match goes so on both
        var players = Meet(2, drive: d => File.WriteAllBytes(Path.Combine(d, "threemoons.cfg"), [0x54, 0x4D, 0x4F, 0x31, 1, 0, 2, 2, 2, 1, 2, 1, 1, 2, 0, 0]));
        try
        {
            string host = players[0].Words(), other = players[1].Words();
            Assert.Contains("WHITE ANN YOU HOST", host);
            Assert.Contains("BLUE THE COMPUTER", host);
            Assert.Contains("< FIRST TO 3 ROUNDS >", host);
            Assert.Contains("KICK TO START", host);
            Assert.Contains("RED BO YOU", other);
            Assert.Contains("WAITING FOR ANN TO START", other);
            players[0].Tap(Left);                                               // the host chooses: two rounds, told there too
            Run(players, 200, () => ((string)players[1].Words()).Contains("FIRST TO 2 ROUNDS"), "the host's rounds");
            players[1].Tap(Right);                                              // (the other's keys do nothing)
            players[1].Tap(Space);
            Assert.Equal((Room, 2), ((int)players[1].W("state"), (int)players[1].W("net_rounds")));

            Start(players);
            Assert.Equal([1, 2, 0], Enumerable.Range(0, 3).Select(k => (int)players[1].F(k, 36)));
            Assert.Equal((3, 4), ((int)players[1].W("level"), (int)players[1].W("max_points")));
            Assert.Equal(1, (int)players[1].B("opts", 10));                     // (the music is each one's own)
            var seen = new Dictionary<int, string>();
            Run(players, 20000, () =>
            {
                Same(players, seen);
                return players.All(p => p.W("state") == Final);
            }, "over", p => p.Play());
            Assert.True(seen.Count > 700, $"{seen.Count} frames");
            Assert.All(players, p => Assert.Equal(0, (int)p.W("net_off")));
            var wins = Enumerable.Range(0, 3).Select(k => (int)players[0].F(k, 58)).ToArray();
            Assert.Equal(2, wins.Max());
            Assert.Equal(wins, Enumerable.Range(0, 3).Select(k => (int)players[1].F(k, 58)));
            var winner = new[] { "ANN", "BO", "BLUE" }[Array.IndexOf(wins, 2)];
            foreach (var p in players)
            {
                p.LetGo();
                p.Frames(2);
                Assert.Contains(winner + " WINS THE MATCH", (string)p.Words());
                Assert.Contains("WON 2", (string)p.Words());
            }

            // the room again, each with their own settings, and another match
            Run(players, 40, () => false || players.All(p => p.W("state_t") > 35), "still there");
            foreach (var p in players) p.Tap(Space);
            Run(players, 200, () => players.All(p => p.W("state") == Room && p.W("net_run") == 0), "in the room again");
            Assert.Equal((4, 6), ((int)players[0].W("max_points"), (int)players[1].W("max_points")));
            Run(players, 200, () => ((string)players[0].Words()).Contains("KICK TO START"), "ready again");
            seen.Clear();
            Start(players);
            Go(players, seen, 100);
        }
        finally { foreach (var p in players) p.Dispose(); }
    }

    [Fact]
    public async Task Three_fight_through_a_servers_relay_and_the_fighter_of_one_who_goes_is_the_computers_everywhere()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Connect = false });
        relay.Start();
        var players = Meet(3, $"127.0.0.1:{relay.Port}");
        dynamic? late = null;
        try
        {
            players[0].Hold(Space, true);
            Run(players, 200, () => players.All(p => p.W("state") == Bow), "bowing");
            players[0].Hold(Space, false);
            Run(players, 60, () => players.All(p => p.W("state_t") > 20), "seen to bow");
            Assert.Contains("ANN YOU CY", (string)players[1].Words());          // (over their heads)
            Run(players, 400, () => players.All(p => p.W("state") == Fight), "fighting");
            var seen = new Dictionary<int, string>();
            Go(players, seen, 250);
            Assert.Equal([1, 2, 3], Enumerable.Range(0, 3).Select(k => (int)players[0].F(k, 36)));

            players[2].Dispose();                                               // one pulls the plug: from the same frame everywhere
            var two = players[..2];                                             // the computer fights on for them
            Go(two, seen, 150);
            Assert.All(two, p => Assert.Equal(0, (int)p.F(2, 36)));

            // one comes late, into the room with the others fighting, and waits for the next
            late = MoonPlayer.Make("eve", (string)players[0].Room, $"127.0.0.1:{relay.Port}", null);
            late.Tap(Return);
            dynamic[] all = [two[0], two[1], late];
            Run(all, 400, () => late.W("net_me") == 3 && ((string)late.Words()).Contains("ANN") && ((string)late.Words()).Contains("FIGHTING"), "there, the others fighting");
            Go(two, seen, 60);
            Assert.All(two, p => Assert.Equal(0, (int)p.F(2, 36)));

            two[1].LetGo();
            two[1].Tap(Esc);                                                    // another gives up, back to the room: the same
            Assert.Equal((Room, 0), ((int)two[1].W("state"), (int)two[1].W("net_run")));
            Go(two[..1], seen, 60);
            Assert.Equal((1, 0), ((int)two[0].F(0, 36), (int)two[0].F(1, 36)));
            two[0].LetGo();
            two[0].Tap(Esc);
            Run(all, 200, () => ((string)two[0].Words()).Contains("KICK TO START"), "all in the room");
            seen.Clear();
            Start(all);
            Go(all, seen, 100);
            Assert.All(all, p => Assert.Equal(0, (int)p.W("net_off")));
        }
        finally
        {
            foreach (var p in players) p.Dispose();
            late?.Dispose();
        }
    }

    [Fact]
    public async Task A_long_way_is_measured_and_the_fight_goes_on_without_standing_still()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Connect = false });
        relay.Start();
        using var far = LongWay.To(relay.Port, 25);                             // from one to the other by the server: 50 ms
        var players = Meet(2, $"127.0.0.1:{((IPEndPoint)far.LocalEndpoint).Port}");
        try
        {
            var clock = Stopwatch.StartNew();                                   // sixty frames a second, as it is played
            var n = 0;
            void Real(int frames, Action? each = null)
            {
                for (var i = 0; i < frames; i++)
                {
                    foreach (var p in players) { if (each is not null) p.Play(); p.Frames(1); }
                    each?.Invoke();
                    var ahead = TimeSpan.FromSeconds(++n / 60.0) - clock.Elapsed;
                    if (ahead > TimeSpan.Zero) Thread.Sleep(ahead);
                }
            }
            Real(240);                                                          // (it measures in the room)
            players[0].Hold(Space, true);
            Real(30);
            players[0].Hold(Space, false);
            for (var i = 0; i < 20 && !players.All(p => p.W("state") == Fight); i++) Real(30);
            var seen = new Dictionary<int, string>();
            var from = (int)players[1].L("net_f");
            Real(600, () => Same(players, seen));
            var fought = (int)players[1].L("net_f") - from;
            Assert.Equal((int)players[0].L("net_delay"), (int)players[1].L("net_delay"));
            var busy = LongWay.Late > 60;                                       // (a computer with more to do than it can: the way is longer)
            Assert.InRange((int)players[0].L("net_delay"), 4, busy ? 24 : 14);
            Assert.Equal((1, 1), ((int)players[0].W("net_run"), (int)players[1].W("net_run")));
            Assert.True(fought > (busy ? 150 : 480), $"{fought} frames fought of 600, {players[0].L("net_delay")} ahead, the way {LongWay.Late} ms late");
            Assert.All(players, p => Assert.Equal(0, (int)p.W("net_off")));
        }
        finally { foreach (var p in players) p.Dispose(); }
    }

    /// <summary>Each half second in the room a player says where they are. Said in the very frame a match is begun, with
    /// its number, it must not be that they are in the room: the others would let the computer have their fighter, and
    /// they would not.</summary>
    [Fact]
    public void Where_you_are_said_in_the_frame_a_match_begins_does_not_put_you_out_of_it()
    {
        var players = Meet(2);
        try
        {
            players[0].Hold(Space, true);
            Run(players, 400, () => players.All(p => p.W("net_run") == 1), "in a match", p => { if (p.W("net_run") != 1) p.Speak(); });
            players[0].Hold(Space, false);
            Run(players, 600, () => players.All(p => p.W("state") == Fight), "fighting");
            Go(players, [], 150);
            Assert.All(players, p => Assert.Equal((1, 0, 0), ((int)p.W("net_run"), (int)p.W("net_off"), (int)p.B("net_gone") & 3)));
            Assert.All(players, p => Assert.Equal((1, 2), ((int)p.F(0, 36), (int)p.F(1, 36))));
        }
        finally { foreach (var p in players) p.Dispose(); }
    }

    [Fact]
    public void One_that_stops_is_waited_for_and_then_put_out_and_Esc_leaves_the_room()
    {
        var players = Meet(2);
        try
        {
            Start(players);
            Go(players, [], 60);
            players[0].LetGo();
            var one = players[..1];                                             // (the other's machine stands still)
            Run(one, 200, () => ((string)players[0].Words()).Contains("WAITING FOR BO"), "waiting");
            var at = (int)players[0].L("net_f");
            players[0].Frames(100);
            Assert.Equal(at, (int)players[0].L("net_f"));
            for (var i = 0; i < 160 && players[0].L("net_f") == at; i++) { Thread.Sleep(100); players[0].Frames(20); }
            Assert.True(players[0].L("net_f") > at, "on without them");
            Assert.Equal(0, (int)players[0].F(1, 36));

            Run(players[1..], 200, () => players[1].W("state") == Form && ((string)players[1].Words()).Contains("THE LINK"), "told so");   // (put out: the form again)
            Assert.Equal((0, 0), ((int)players[1].W("net_on"), (int)players[1].W("net_lent")));
            players[1].LetGo();
            players[1].Tap(Return);
            Run(players, 200, () => players[1].W("net_me") == 2, "in again");

            players[0].Tap(Esc);
            Assert.Equal(Room, (int)players[0].W("state"));
            players[0].Tap(Esc);                                                // out of it, and the title
            Assert.Equal((Form, 0), ((int)players[0].W("state"), (int)players[0].W("net_on")));
            Run(players[1..], 200, () => players[1].B("net_there") == 2 && ((string)players[1].Words()).Contains("RED BO YOU HOST"), "alone there, and the host");
            players[0].Tap(Esc);
            Assert.Equal(Title, (int)players[0].W("state"));
            Assert.Contains("ANN", System.Text.Encoding.ASCII.GetString(File.ReadAllBytes(Path.Combine((string)players[0].Dir, "threemoons.net"))));   // (kept)
        }
        finally { foreach (var p in players) p.Dispose(); }
    }

    [Fact]
    public void Machines_that_no_longer_agree_stop_the_match_and_say_so()
    {
        var players = Meet(2);
        try
        {
            Start(players);
            players[1].Move(0, 7);                                              // (as if it had worked out something else)
            Run(players, 200, () => players.All(p => p.W("state") == Room && p.W("state_t") > 4), "in the room");
            Assert.All(players, p => Assert.Contains("OUT OF STEP", (string)p.Words()));
        }
        finally { foreach (var p in players) p.Dispose(); }
    }
}

/// <summary>One player's machine, on a drive of its own, played by <see cref="ThreeMoonsOnlineTests"/>. Made by
/// <see cref="Make"/>, with a Core of its own (see <see cref="GrandSlidePlayer"/>).</summary>
public sealed class MoonPlayer : IDisposable
{
    public readonly Machine M = new();
    public readonly string Dir = Directory.CreateTempSubdirectory("moon").FullName;
    public readonly string Room;
    private readonly HashSet<int> _held = [];
    private readonly Random _chance;
    private const int Up = 0x52, Down = 0x51, Left = 0x50, Right = 0x4F, Z = 0x1D, X = 0x1B, Size = 64;

    private static readonly Lazy<(IReadOnlyDictionary<string, long> Names, byte[] Program, byte[] Letters)> Game = new(() =>
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var game = Path.Combine(root.FullName, "HD", "examples", "asm", "threemoons");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
        return (M68kAssembler.AssembleFile(Path.Combine(game, "threemoons.s"), options).Symbols, File.ReadAllBytes(Path.Combine(game, "threemoons.n68")),
            File.ReadAllBytes(Path.Combine(game, "letters.bin")));
    });

    public static dynamic Make(string name, string room, string server, Action<string>? drive) =>
        Activator.CreateInstance(new GrandSlidePlayer.Own().LoadFromAssemblyPath(typeof(MoonPlayer).Assembly.Location).GetType(typeof(MoonPlayer).FullName!)!, name, room, server, drive)!;

    public MoonPlayer(string name, string room, string server, Action<string>? drive)
    {
        Room = room;
        _chance = new Random(name[0]);
        File.WriteAllBytes(Path.Combine(Dir, "threemoons.n68"), Game.Value.Program);
        drive?.Invoke(Dir);
        M.LoadRom(SystemRom.Load());
        M.Host.Mount(Dir);
        M.Host.BootPath = "threemoons.n68";
        M.Host.Links = new NetLinks();
        M.Reset();
        for (var i = 0; i < 600 && W("clock") < 40; i++) Frames(1);
        Tap(0x20);                                                          // 3: online
        Type(name);
        Tap(Down);
        Type(room);
        Tap(Down);
        Type(server);
    }

    public int Version => (int)Game.Value.Names["NET_VERSION"];
    public uint At(string name) => 0x100000 + (uint)Game.Value.Names[name];
    public int W(string name, uint at = 0) => (short)M.Bus.Read16(At(name) + at);
    public int L(string name, uint at = 0) => (int)M.Bus.Read32(At(name) + at);
    public int B(string name, uint at = 0) => M.Bus.Read8(At(name) + at);
    public int F(int who, int what) => W("fighters", (uint)(who * Size + what));
    public void Move(int who, int by) => M.Bus.Write16(At("fighters") + (uint)(who * Size), (ushort)(F(who, 0) + by));
    public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
    public void Tap(int key) { M.Input.KeyDown(key); Frames(2); M.Input.KeyUp(key); Frames(4); }
    public void Type(string text) { foreach (var c in text) M.Input.Char(c); Frames(3); }
    public void Speak() => M.Bus.Write16(At("net_clock"), 31);              // in the room: its half second is up in the next frame

    public void Hold(int key, bool held)
    {
        if (held == _held.Contains(key)) return;
        if (held) { _held.Add(key); M.Input.KeyDown(key); }
        else { _held.Remove(key); M.Input.KeyUp(key); }
    }

    public void LetGo() { foreach (var k in _held.ToArray()) Hold(k, false); }

    // Something else held or let go now and then, as one who knows no better
    public void Play()
    {
        if (W("net_run") != 1) { LetGo(); return; }
        foreach (var (key, on, off) in new[] { (Left, 30, 20), (Right, 30, 20), (Up, 60, 8), (Down, 50, 15), (Z, 25, 5), (X, 30, 5) })
            if (_chance.Next(_held.Contains(key) ? off : on) == 0) Hold(key, !_held.Contains(key));
    }

    // Everything the fight goes by
    public string Fighters => string.Join(" | ", Enumerable.Range(0, 3).Select(k => $"{L("fighters", (uint)k * Size)} {L("fighters", (uint)k * Size + 4)} " +
        string.Join(' ', Enumerable.Range(8, 26).Select(o => F(k, o * 2))))) + $" seed {L("seed")} time {W("time")} stop {W("stop")} state {W("state")} {W("state_t")} level {W("level")}";

    // The words on its screen, line by line: the letters' sprites, or over a dark page those drawn on it
    public string Words()
    {
        const int n = 18;
        var letters = Game.Value.Letters;
        var count = letters.Length / (n * n);
        var chars = Enumerable.Range(0, count).Select(i => (char)B("chars", (uint)i)).ToArray();
        var found = new List<(int X, int Y, char C)>();
        if (W("state") < 5)
        {
            var from = At("letters4");
            for (var i = 0u; i < 256; i++)
            {
                var s = 0xFF01_2000 + i * 32;
                var image = M.Bus.Read32(s + (uint)Game.Value.Names["SPR_IMAGE"]);
                if ((M.Bus.Read16(s + (uint)Game.Value.Names["SPR_CTRL"]) & 1) == 0 || image < from || image >= from + count * n * n * 4) continue;
                found.Add(((short)M.Bus.Read16(s + (uint)Game.Value.Names["SPR_X"]), (short)M.Bus.Read16(s + (uint)Game.Value.Names["SPR_Y"]), chars[(image - from) / (n * n) % count]));
            }
        }
        else
        {
            var page = new ushort[640 * 360];
            var shown = M.Bus.Read32(0xFF01_0000 + (uint)Game.Value.Names["VID_BITMAP"]);
            for (var i = 0; i < page.Length; i++) page[i] = M.Bus.Read16(shown + (uint)i * 2);
            var glyphs = Enumerable.Range(0, count * 4).Select(g => Enumerable.Range(0, n * n)
                .Where(i => letters[g % count * n * n + i] != 0 && i % n < 14)          // (the next letter's edge lies over the rest)
                .Select(i => (At: i % n + i / n * 640, Is: M.Bus.Read16(At("letters565") + (uint)((g * n * n + i) * 2)))).ToArray()).ToArray();
            bool Here((int At, ushort Is)[] glyph, int at)
            {
                foreach (var (o, c) in glyph)
                    if (page[at + o] != c) return false;
                return true;
            }
            for (var y = 0; y <= 360 - n; y++)
                for (var x = 0; x <= 640 - n; x++)
                {
                    var best = -1;
                    for (var g = 0; g < glyphs.Length; g++)
                        if ((best < 0 || glyphs[g].Length > glyphs[best].Length) && Here(glyphs[g], y * 640 + x)) best = g;
                    if (best >= 0) found.Add((x, y, chars[best % count]));
                }
            found.RemoveAll(l => found.Any(o => o.Y == l.Y && o.C is ':' or '!' or '%' && l.C is '.' or '\'' && Math.Abs(o.X - l.X) < 10));
        }
        return string.Join('\n', found.GroupBy(l => l.Y).OrderBy(g => g.Key).Select(g =>
        {
            var line = "";
            int? last = null;
            foreach (var l in g.OrderBy(l => l.X))
            {
                if (last is { } x && l.X - x > 16) line += ' ';
                line += l.C;
                last = l.X;
            }
            return line;
        }));
    }

    public void Dispose()
    {
        if (!Directory.Exists(Dir)) return;                                     // (already)
        M.Dispose();
        Directory.Delete(Dir, true);
    }
}
