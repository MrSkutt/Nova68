using System.Net;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Runtime.Loader;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Relay;

namespace Nova68.Tests;

/// <summary>Grand Slide online (HD/examples/asm/grandslide/online.i): two to four machines that meet in a room and
/// each work out the whole race, from what every player does.</summary>
[Collection(nameof(CpuCollection))]
public class GrandSlideOnlineTests
{
    private const int Left = 0x50, Right = 0x4F, Space = 0x2C, Return = 0x28, Esc = 0x29, Z = 0x1D;
    private const uint CarSize = 80;

    private static readonly string[] Names = ["ann", "bo", "cy", "di"];

    private static dynamic[] Meet(int count, string server = "")
    {
        var room = "t" + Guid.NewGuid().ToString("N")[..8];
        var players = new dynamic[count];
        for (var i = 0; i < count; i++)
        {
            players[i] = GrandSlidePlayer.Make(Names[i], room, server);
            players[i].Tap(Return);
            var p = players[i];
            Run(players[..(i + 1)], 400, () => p.W("net_me") == i + 1, "in the room as number " + (i + 1));
        }
        Run(players, 400, () => players.All(p => Enumerable.Range(0, count).All(i => p.B("net_ver", (uint)i) == 1)), "all have said hello");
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
        Assert.Fail($"not {what}: " + string.Join("; ", players.Select(p => $"state {p.W("state")} run {p.W("net_run")} f {p.L("net_f")} err {p.L("net_err")} there {p.B("net_there")}\n{p.Words()}")));
    }

    // Each machine's cars at each frame of the race, by the race's time: the same everywhere
    private static void Same(dynamic[] players, Dictionary<int, string> seen)
    {
        foreach (var p in players)
        {
            if ((int)p.W("state") is not (2 or 3)) continue;
            int t = p.L("race_t");
            string now = p.Cars;
            if (seen.TryGetValue(t, out var cars)) Assert.Equal(cars, now);
            else seen[t] = now;
        }
    }

    [Fact]
    public void Two_race_each_on_a_machine_and_both_see_the_same_race_to_its_end()
    {
        var players = Meet(2);
        try
        {
            Assert.Contains("ANN", (string)players[1].Words());
            Assert.Contains("PRESS SPACE TO START", (string)players[0].Words());
            Assert.Contains("WAITING FOR ANN TO START", (string)players[1].Words());
            var season = File.ReadAllBytes(Path.Combine((string)players[0].Dir, "grandslide.sav"));
            players[0].Tap(Right);                                              // the host chooses: Pine Ridge, there too
            Run(players, 200, () => players[1].W("track_no") == 1, "the host's track");
            players[1].Tap(Right);                                              // (the other's keys do nothing)
            Assert.Equal(1, (int)players[1].W("track_no"));
            players[0].Hold(Space, true);
            Run(players, 200, () => players.All(p => p.W("state") == 1), "at the lights");
            players[0].Hold(Space, false);
            var seen = new Dictionary<int, string>();
            Run(players, 9000, () =>
            {
                Same(players, seen);
                return players.All(p => p.W("state") == 4);
            }, "over", p => p.Drive());
            Assert.True(seen.Count > 1500, $"{seen.Count} frames");
            Assert.All(players, p => Assert.Equal(0, (int)p.W("net_off")));
            Assert.Equal((int)players[0].W("cars", 40u), (int)players[1].W("cars", 40u));
            Assert.InRange((int)players[0].W("cars", 40u), 1, 4);
            Assert.InRange((int)players[0].W("cars", CarSize + 40), 1, 4);
            Run(players, 60, () => players.All(p => ((string)p.Words()).Contains("BO")), "the results with the names");
            foreach (var p in players) p.LetGo();

            // no records of it, nor points
            Assert.False(File.Exists(Path.Combine((string)players[0].Dir, "grandslide.rec")));
            Assert.Equal(season, File.ReadAllBytes(Path.Combine((string)players[0].Dir, "grandslide.sav")));

            // the room again, the next track, and another race
            Run(players, 60, () => false || players.All(p => p.W("state") == 4), "still there");
            foreach (var p in players) { p.Hold(Space, true); p.Frames(1); p.Hold(Space, false); }
            Run(players, 200, () => players.All(p => p.W("net_run") == 0 && p.W("track_no") == 2), "in the room again");
            Run(players, 200, () => ((string)players[0].Words()).Contains("PRESS SPACE TO START"), "ready again");
            players[0].Hold(Space, true);
            Run(players, 200, () => players.All(p => p.W("state") == 1), "at the lights again");
        }
        finally { foreach (var p in players) p.Dispose(); }
    }

    // The host starts, and all are racing
    private static void Start(dynamic[] players)
    {
        players[0].Hold(Space, true);
        Run(players, 200, () => players.All(p => p.W("state") == 1), "at the lights");
        players[0].Hold(Space, false);
        Run(players, 2000, () => players.All(p => p.W("state") == 2), "racing");
    }

    private static void Race(dynamic[] players, Dictionary<int, string> seen, int frames)
    {
        var to = (int)players[0].L("race_t") + frames;
        Run(players, 20 * frames, () =>
        {
            Same(players, seen);
            return players.All(p => p.L("race_t") >= to);
        }, $"at {to}", p => p.Drive());
    }

    [Fact]
    public async Task Four_race_through_a_servers_relay_and_the_car_of_one_who_goes_is_the_computers_everywhere()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Connect = false });
        relay.Start();
        var players = Meet(4, $"127.0.0.1:{relay.Port}");
        dynamic? late = null;
        try
        {
            Start(players);
            var seen = new Dictionary<int, string>();
            Race(players, seen, 200);
            Assert.Equal([1, 2, 3, 4], Enumerable.Range(0, 4).Select(c => (int)players[0].W("cars", (uint)c * CarSize + 68)));

            players[3].Dispose();                                               // one pulls the plug: from the same frame everywhere
            var three = players[..3];                                           // the computer drives their car
            Race(three, seen, 200);
            Assert.All(three, p => Assert.Equal(0, (int)p.W("cars", 3 * CarSize + 68)));

            three[2].LetGo();
            three[2].Tap(Esc);                                                  // another gives up, back to the room: the same
            Assert.Equal(0, (int)three[2].W("net_run"));
            var two = three[..2];
            Run(three, 60, () => ((string)three[2].Words()).Contains("RACING"), "in the room, and the others racing");
            Race([.. two], seen, 200);
            Assert.All(two, p => Assert.Equal(0, (int)p.W("cars", 2 * CarSize + 68)));
            Assert.All(two, p => Assert.Equal(2, (int)p.W("cars", CarSize + 68)));

            // one comes late, into the room with the others racing, and waits for the next
            late = GrandSlidePlayer.Make("eve", ((string)players[0].Room), $"127.0.0.1:{relay.Port}");
            late.Tap(Return);
            dynamic[] all = [two[0], two[1], three[2], late];
            Run(all, 400, () => late.W("net_me") == 4 && ((string)late.Words()).Contains("RACING"), "there, the others racing");
            Race([.. two], seen, 60);
            Assert.All(two, p => Assert.Equal(0, (int)p.W("cars", 3 * CarSize + 68)));

            foreach (var p in two) { p.LetGo(); p.Tap(Esc); }
            Run(all, 200, () => ((string)two[0].Words()).Contains("PRESS SPACE TO START"), "all in the room");
            Start(all);
            seen.Clear();
            Race(all, seen, 100);
            Assert.All(all, p => Assert.Equal(0, (int)p.W("net_off")));
        }
        finally
        {
            foreach (var p in players[..3]) p.Dispose();
            late?.Dispose();
        }
    }

    /// <summary>Each half second in the room a player says where they are. Said in the very frame a race is begun, with
    /// its number, it must not be that they are in the room: the others would let the computer have their car.</summary>
    [Fact]
    public void Where_you_are_said_in_the_frame_a_race_begins_does_not_put_you_out_of_it()
    {
        var players = Meet(2);
        try
        {
            players[0].Hold(Space, true);
            Run(players, 400, () => players.All(p => p.W("state") == 1), "at the lights", p => { if (p.W("state") != 1) p.Speak(); });
            players[0].Hold(Space, false);
            Run(players, 2000, () => players.All(p => p.W("state") == 2), "racing");
            Race(players, [], 150);
            Assert.All(players, p => Assert.Equal((0, 0), ((int)p.W("net_off"), (int)p.B("net_gone") & 3)));
        }
        finally { foreach (var p in players) p.Dispose(); }
    }

    [Fact]
    public void One_who_does_not_drive_has_half_a_minute_when_the_other_is_over_the_line()
    {
        var players = Meet(2);
        try
        {
            Start(players);
            var over = 0;
            Run(players, 12000, () =>
            {
                if (over == 0 && players[0].W("cars", 40u) != 0) over = players[0].L("race_t");
                if (over != 0 && players[1].L("race_t") == over + 600) Assert.Contains("TIME LEFT 20", (string)players[1].Words());
                return players.All(p => p.W("state") == 4);
            }, "over", p => { if (p.W("net_me") == 1) p.Drive(); });
            Assert.InRange((int)players[1].L("race_t") - over, 30 * 60 - 5, 30 * 60 + 5);
            Assert.Equal(0, (int)players[1].W("cars", CarSize + 40));
            Run(players, 60, () => ((string)players[1].Words()).Contains("-:--.--"), "the results");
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
            var seen = new Dictionary<int, string>();
            Race(players, seen, 100);
            var one = players[..1];                                             // (the other's machine stands still)
            Run(one, 200, () => ((string)players[0].Words()).Contains("WAITING FOR BO"), "waiting");
            var at = (int)players[0].L("race_t");
            players[0].Frames(100);
            Assert.Equal(at, (int)players[0].L("race_t"));
            for (var i = 0; i < 160 && players[0].L("race_t") == at; i++) { Thread.Sleep(100); players[0].Frames(20); }
            Assert.True(players[0].L("race_t") > at, "on without them");
            Assert.Equal(0, (int)players[0].W("cars", CarSize + 68));

            Run(players[1..], 200, () => ((string)players[1].Words()).Contains("THE LINK"), "told so");   // (put out: the form again)
            Assert.Equal(0, (int)players[1].W("net_on"));
            players[1].Tap(Return);
            Run(players, 200, () => players[1].W("net_me") == 2, "in again");

            foreach (var p in players) p.LetGo();
            players[0].Tap(Esc);
            Run(players, 60, () => players[0].W("net_run") == 0, "in the room");
            var laps = (int)players[0].B("opts");
            players[0].Tap(Esc);                                                // out of it, and the title
            Assert.Equal(0, (int)players[0].W("net_on"));
            Assert.Equal(laps, (int)players[0].B("opts"));
            Run(players[1..], 200, () => ((string)players[1].Words()).Contains("YOU") && players[1].B("net_there") == 2, "alone there");
            players[0].Tap(Esc);
            Assert.Contains("RACE 1 OF 8", (string)players[0].Words());
            Assert.Contains("ANN", System.Text.Encoding.ASCII.GetString(File.ReadAllBytes(Path.Combine((string)players[0].Dir, "grandslide.net"))));   // (kept)
        }
        finally { foreach (var p in players) p.Dispose(); }
    }
}

/// <summary>One player's machine, on a drive of its own, driven by <see cref="GrandSlideOnlineTests"/>. Made by <see cref="Make"/>:
/// there can be one machine only of a Nova68.Core (its processor is one), so each has a Core of its own.</summary>
public sealed class GrandSlidePlayer : IDisposable
{
    public readonly Machine M = new();
    public readonly string Dir = Directory.CreateTempSubdirectory("grandslide").FullName;
    private readonly HashSet<int> _held = [];
    private const int Up = 0x52, Down = 0x51, Left = 0x50, Right = 0x4F, Space = 0x2C, Z = 0x1D;
    private const uint CarSize = 80;

    private static readonly string Root = FindRoot();

    private static string FindRoot()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    // The game's names, as its source has them, and where its variables are
    private static readonly Lazy<(IReadOnlyDictionary<string, long> Names, byte[] Program)> Game = new(() =>
    {
        var game = Path.Combine(Root, "HD", "examples", "asm", "grandslide");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root, "sdk"));
        return (M68kAssembler.AssembleFile(Path.Combine(game, "grandslide.s"), options).Symbols, File.ReadAllBytes(Path.Combine(game, "grandslide.n68")));
    });

    /// <summary>A player whose machine is of a Core of its own (a <see cref="GrandSlidePlayer"/> of its context, so dynamic).</summary>
    public static dynamic Make(string name, string room, string server) =>
        Activator.CreateInstance(new Own().LoadFromAssemblyPath(typeof(GrandSlidePlayer).Assembly.Location).GetType(typeof(GrandSlidePlayer).FullName!)!, name, room, server)!;

    // This project's assemblies loaded again, and the processor from a copy of its library (the same file is loaded once only)
    internal sealed class Own() : AssemblyLoadContext("a player's")
    {
        private readonly string _dir = Path.GetDirectoryName(typeof(GrandSlidePlayer).Assembly.Location)!;
        private nint _cpu;

        protected override Assembly? Load(AssemblyName name) =>
            name.Name!.StartsWith("Nova68", StringComparison.Ordinal) && File.Exists(Path.Combine(_dir, name.Name + ".dll"))
                ? LoadFromAssemblyPath(Path.Combine(_dir, name.Name + ".dll")) : null;

        protected override nint LoadUnmanagedDll(string name)
        {
            if (_cpu != 0) return _cpu;                                         // (asked for each of its functions)
            var file = new[] { $"lib{name}.dylib", $"lib{name}.so", $"{name}.dll" }.Select(f => Path.Combine(_dir, f)).FirstOrDefault(File.Exists);
            if (file is null) return 0;
            var folder = Directory.CreateTempSubdirectory("nova68-own").FullName;
            var copy = Path.Combine(folder, Path.GetFileName(file));
            File.Copy(file, copy);
            _cpu = NativeLibrary.Load(copy);
            try { Directory.Delete(folder, true); }                             // (it is loaded; Windows keeps the file, though)
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
            return _cpu;
        }
    }

    /// <summary>The room it types.</summary>
    public readonly string Room;

    public GrandSlidePlayer(string name, string room, string server)
    {
        Room = room;
        File.WriteAllBytes(Path.Combine(Dir, "grandslide.n68"), Game.Value.Program);
        M.LoadRom(SystemRom.Load());
        M.Host.Mount(Dir);
        M.Host.BootPath = "grandslide.n68";
        M.Host.Links = new NetLinks();
        M.Reset();
        Frames(40);
        Tap(Up);                                                            // (one back from one player: online)
        Assert.Equal(2, W("title_mode"));
        Tap(Space);
        Type(name);
        Tap(Down);
        Type(room);
        Tap(Down);
        Type(server);
    }

    public uint At(string name) => 0x100000 + (uint)Game.Value.Names[name];
    public int W(string name, uint at = 0) => (short)M.Bus.Read16(At(name) + at);
    public int L(string name, uint at = 0) => (int)M.Bus.Read32(At(name) + at);
    public int B(string name, uint at = 0) => M.Bus.Read8(At(name) + at);
    public void Speak() => M.Bus.Write16(At("net_clock"), 31);              // in the room: its half second is up in the next frame
    public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
    public void Tap(int key) { M.Input.KeyDown(key); Frames(1); M.Input.KeyUp(key); Frames(4); }
    public void Type(string text) { foreach (var c in text) M.Input.Char(c); Frames(2); }

    public void Hold(int key, bool held)
    {
        if (held == _held.Contains(key)) return;
        if (held) { _held.Add(key); M.Input.KeyDown(key); }
        else { _held.Remove(key); M.Input.KeyUp(key); }
    }

    // Its car: where it is, how fast, which way, its lap, its place at the finish
    public string Car(int car) => string.Join(' ', new uint[] { 0, 4, 8, 12 }.Select(o => L("cars", (uint)car * CarSize + o))
        .Concat(new uint[] { 24, 34, 40, 68 }.Select(o => W("cars", (uint)car * CarSize + o))));

    public string Cars => string.Join(" | ", Enumerable.Range(0, 4).Select(Car)) + $" seed {L("seed")} at {L("race_t")}";

    // The wheel and the gas let go
    public void LetGo() { Hold(Z, false); Hold(Left, false); Hold(Right, false); }

    // Drives its car as a player would, to a point of the way a little ahead
    public void Drive()
    {
        var car = (uint)(W("net_me") - 1) * CarSize;
        int n = W("ways_n"), way = W("cars", car + 32);
        var at = (uint)L("ways") + (uint)((way + 4) % n) * 8;
        var want = Math.Atan2((short)M.Bus.Read16(at + 2) - L("cars", car + 4) / 256.0, (short)M.Bus.Read16(at) - L("cars", car) / 256.0);
        var turn = ((int)(want / (2 * Math.PI) * 65536) - (W("cars", car + 24) & 0xFFFF)) & 0xFFFF;
        if (turn >= 32768) turn -= 65536;
        Hold(Z, true);
        Hold(Left, turn < -1500);
        Hold(Right, turn > 1500);
    }

    // The words on its screen, line by line (the letters' sprites)
    public string Words()
    {
        var font = (uint)Game.Value.Names["S_FONT"] + At("sprites");
        var map = File.ReadAllBytes(Path.Combine(Root, "HD", "examples", "asm", "grandslide", "fontmap.bin"));
        var letters = new List<(int X, int Y, char C)>();
        for (var i = 68u; i < 255; i++)
        {
            var s = 0xFF01_2000 + i * 32;
            if ((M.Bus.Read16(s) & 1) == 0) continue;
            var image = Enumerable.Range(0, 32).Select(o => (uint)o).ToArray();
            var from = M.Bus.Read32(s + (uint)Game.Value.Names["SPR_IMAGE"]);
            if (from < font) continue;
            var glyph = (int)((from - font) / 63) % (int)Game.Value.Names["FONT_CHARS"];
            letters.Add(((short)M.Bus.Read16(s + (uint)Game.Value.Names["SPR_X"]), (short)M.Bus.Read16(s + (uint)Game.Value.Names["SPR_Y"]),
                (char)(32 + Array.IndexOf(map, (byte)glyph))));
        }
        return string.Join('\n', letters.GroupBy(l => l.Y).OrderBy(g => g.Key).Select(g =>
        {
            var line = "";
            int? last = null;
            foreach (var l in g.OrderBy(l => l.X))
            {
                if (last is { } x && l.X - x > 8) line += ' ';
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
