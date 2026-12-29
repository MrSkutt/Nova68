using System.Net;
using System.Net.Sockets;
using System.Threading.Channels;
using Nova68.Basic;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Relay;

namespace Nova68.Tests;

/// <summary>Trails (HD/examples/basic/trails.bas): two machines in a room, each working out the same game from both's keys.</summary>
[Collection(nameof(CpuCollection))]
public class TrailsTests
{
    private static void Run(dynamic[] both, int frames, Func<bool> until, string what, Action? each = null)
    {
        for (var i = 0; i < frames; i++)
        {
            each?.Invoke();
            foreach (var p in both) p.Frames(1);
            if (until()) return;
            Thread.Sleep(1);                                    // (what is written goes through the switchboard's own threads)
        }
        Assert.Fail($"not {what}: " + string.Join("; ", both.Select(p => (string)p.State)));
    }

    // The two in a room, some rounds with the keys pressed at chance: the same field, score and frame by frame the same trails
    private static void Play(string server, int ahead = 3)
    {
        var room = "R " + Guid.NewGuid().ToString("N")[..8];
        dynamic[] both = [TrailsPlayer.Make(), TrailsPlayer.Make()];
        try
        {
            both[0].Enter(room, server);
            both[1].Frames(7);                                  // (started at the same moment they would draw the same numbers)
            both[1].Enter(room, server);
            Run(both, 9000, () => both.All(p => p.N("V_F_I") > 0), "playing");
            Assert.Equal(1, (int)both[0].D("V_ME") + (int)both[1].D("V_ME"));
            Assert.Equal((int)both[0].N("V_AHEAD_I"), (int)both[1].N("V_AHEAD_I"));
            Assert.InRange((int)both[0].N("V_AHEAD_I"), ahead, 30);

            var rnd = new Random(7);
            var seen = new Dictionary<int, string>[] { [], [] };
            void Note()
            {
                for (var i = 0; i < 2; i++) seen[i][(int)both[i].N("V_F_I")] = both[i].Trails;
                if (rnd.Next(12) == 0) both[rnd.Next(2)].Steer(rnd.Next(4));
            }
            Run(both, 6000, () => both.All(p => p.Rounds >= 2), "two rounds over", Note);
            var shared = seen[0].Keys.Intersect(seen[1].Keys).ToList();
            Assert.True(shared.Count > 200, $"only {shared.Count} frames seen at both");
            Assert.All(shared, f => Assert.Equal(seen[0][f], seen[1][f]));
            Assert.Contains(shared, f => seen[0][f].Contains("dir 1") || seen[0][f].Contains("dir 3"));    // (somebody has turned)

            both[1].Dispose();                                  // one goes: the other is told, back at the title
            Run([both[0]], 900, () => both[0].S("V_WHY_S") != "", "told");
            Assert.Equal("The other has gone.", (string)both[0].S("V_WHY_S"));
            Assert.Equal(room, (string)both[0].S("V_ROOM_S"));
        }
        finally { foreach (var p in both) p.Dispose(); }
    }

    [Fact]
    public void Trails_is_the_same_game_at_both_machines_on_one_computer() => Play("");

    [Fact]
    public async Task Trails_is_the_same_game_at_both_machines_through_a_servers_relay()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Connect = false });
        relay.Start();
        Play($"http://127.0.0.1:{relay.Port}/");
    }

    [Fact]
    public async Task Trails_sends_its_keys_further_ahead_when_the_way_is_long()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Connect = false });
        relay.Start();
        using var far = new TcpListener(IPAddress.Loopback, 0);     // before it: 50 ms each way
        far.Start();
        _ = Task.Run(async () =>
        {
            while (true)
            {
                var from = await far.AcceptTcpClientAsync();
                var to = new TcpClient { NoDelay = true };
                from.NoDelay = true;
                await to.ConnectAsync(IPAddress.Loopback, relay.Port);
                _ = Late(from.GetStream(), to.GetStream());
                _ = Late(to.GetStream(), from.GetStream());
            }
        });
        Play($"127.0.0.1:{((IPEndPoint)far.LocalEndpoint).Port}", ahead: 6);

        static async Task Late(NetworkStream from, NetworkStream to)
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
                    on.Writer.TryWrite((DateTime.UtcNow.AddMilliseconds(50), buffer[..n]));
            }
            catch (Exception e) when (e is IOException or ObjectDisposedException) { }
            on.Writer.Complete();
        }
    }

    [Fact]
    public void Trails_says_what_was_wrong_with_a_server_that_does_not_answer()
    {
        dynamic p = TrailsPlayer.Make();
        try
        {
            p.Enter("x", "127.0.0.1:9");
            Run([p], 1200, () => p.S("V_WHY_S") != "", "told");
            p.Frames(5);
            Assert.True(p.Why, (string)p.S("V_WHY_S"));
            Assert.StartsWith("Not connected: ", (string)p.S("V_WHY_S"));
        }
        finally { p.Dispose(); }
    }
}

/// <summary>A machine with Trails running, in a context of its own (two processors at once), so dynamic.</summary>
public sealed class TrailsPlayer : IDisposable
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static readonly Lazy<(byte[] Program, IReadOnlyDictionary<string, long> Names)> Game = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = BasicCompiler.CompileFile(Path.Combine(Root(), "HD", "examples", "basic", "trails.bas"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return (r.Assembly.Output, r.Assembly.Symbols);
    });

    public static dynamic Make() => Activator.CreateInstance(new GrandSlidePlayer.Own()
        .LoadFromAssemblyPath(typeof(TrailsPlayer).Assembly.Location).GetType(typeof(TrailsPlayer).FullName!)!)!;

    private readonly string _dir = Directory.CreateTempSubdirectory("nova68-trails").FullName;
    private readonly Machine _m = new();
    private int _held = -1;
    private bool _gone;

    public TrailsPlayer()
    {
        File.WriteAllBytes(Path.Combine(_dir, "trails.n68"), Game.Value.Program);
        _m.LoadRom(SystemRom.Load());
        _m.Host.Mount(_dir);
        _m.Host.BootPath = "trails.n68";
        _m.Host.Links = new NetLinks();
        _m.Reset();
        Frames(30);
    }

    private uint At(string name) => 0x100000 + (uint)Game.Value.Names[name];
    public int N(string name) => (int)_m.Bus.Read32(At(name));
    public double D(string name) => BitConverter.Int64BitsToDouble((long)((ulong)_m.Bus.Read32(At(name)) << 32 | _m.Bus.Read32(At(name) + 4)));
    public string S(string name)
    {
        var at = _m.Bus.Read32(At(name));
        var text = "";
        if (at != 0) for (var i = 0u; i < _m.Bus.Read32(at + 4); i++) text += (char)_m.Bus.Read8(at + 8 + i);
        return text;
    }

    public string State => $"F {N("V_F_I")} ahead {N("V_AHEAD_I")} mine {N("V_MINE_I")} theirs {N("V_THEIRS_I")} why '{S("V_WHY_S")}'";
    public void Frames(int n) { for (var i = 0; i < n && !_gone; i++) _m.RunFrame(); }

    /// <summary>The room and the server typed in, Return after each.</summary>
    public void Enter(string room, string server)
    {
        foreach (var c in room + "\n" + server + "\n") { _m.Input.Char(c); Frames(2); }
    }

    /// <summary>An arrow key held in place of the one before (0 up, 1 right, 2 down, 3 left).</summary>
    public void Steer(int way)
    {
        if (_held >= 0) _m.Input.KeyUp(_held);
        _m.Input.KeyDown(_held = new[] { 0x52, 0x4F, 0x51, 0x50 }[way]);
    }

    private int Array(string name, int i) => (int)_m.Bus.Read32(_m.Bus.Read32(At(name)) + 12 + (uint)i * 4);
    public string Trails => string.Join(' ', Enumerable.Range(0, 2).Select(p => $"at {Array("A_X_I", p)},{Array("A_Y_I", p)} dir {Array("A_DIR_I", p)} won {Array("A_SCORE_I", p)}"));
    public int Rounds => Array("A_SCORE_I", 0) + Array("A_SCORE_I", 1);

    /// <summary>Whether the title says what went wrong (its line in the orange of the words there).</summary>
    public bool Why => Enumerable.Range(272, 8).Any(y => Enumerable.Range(0, 640).Any(x => (_m.Screen[y * _m.Video.ScreenWidth + x] & 0xFFFFFF) == 0xFF8A3D));

    public void Dispose()
    {
        if (_gone) return;
        _gone = true;
        _m.Dispose();
        Directory.Delete(_dir, true);
    }
}
