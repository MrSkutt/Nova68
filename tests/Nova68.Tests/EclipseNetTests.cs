using System.Net;
using System.Net.Sockets;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Relay;

namespace Nova68.Tests;

/// <summary>Eclipse over the net (HD/system/apps/eclipse_net.i): two machines that meet in a room and play one game.</summary>
[Collection(nameof(CpuCollection))]
public class EclipseNetTests
{
    private const int Sun = 1, Moon = 2, Over = 2;

    // Both machines a frame each, over and over, until it is so
    private static void Run(dynamic[] players, int frames, Func<bool> until, string what)
    {
        for (var i = 0; i < frames; i++)
        {
            foreach (var p in players) p.Frames(1);
            if (until()) return;
            if (i % 4 == 0) Thread.Sleep(1);                    // (what is written goes through the switchboard's own threads)
        }
        Assert.Fail($"not {what}: " + string.Join("; ", players.Select(p => (string)p.State)));
    }

    private static bool Playing(params dynamic[] players) => players.All(p => p.W("net_ready") == 1 && p.W("moving") == 0 && p.W("wait_t") == 0);

    private static dynamic[] Meet(string server = "")
    {
        var room = "T " + Guid.NewGuid().ToString("N")[..8];    // (a space and a capital: what a link's name cannot have)
        dynamic[] both = [EclipsePlayer.Make(), EclipsePlayer.Make()];
        both[0].Join("Ann", room, server);
        Run(both, 600, () => both[0].W("net_me") == 1, "the first in the room");
        Assert.Equal(0, (int)both[0].W("net_ready"));
        both[1].Join("Bo", room, server);
        Run(both, 600, () => Playing(both), "playing");
        Assert.Equal("Bo", (string)both[0].Text("net_name"));
        Assert.Equal("Ann", (string)both[1].Text("net_name"));
        Assert.Equal(3, (int)both[0].W("net_side") + (int)both[1].W("net_side"));   // one the suns, the other the moons
        Same(both);
        return both;
    }

    private static void Same(dynamic[] both)
    {
        Assert.Equal((string)both[0].Board, (string)both[1].Board);
        Assert.Equal((int)both[0].W("turn"), (int)both[1].W("turn"));
    }

    // One move by the one whose turn it is, seen by both
    private static void Move(dynamic[] both, Random rnd)
    {
        var mine = both.Single(p => p.W("net_side") == p.W("turn"));
        var other = both.Single(p => !ReferenceEquals(p, mine));
        int[] moves = mine.Moves;
        other.Put(moves[0]);                                    // (not theirs to put: nothing)
        string before = mine.Board;
        Assert.Equal(before, (string)other.Board);
        mine.Put(moves[rnd.Next(moves.Length)]);
        Run(both, 900, () => mine.Board != before && mine.Board == other.Board
            && both.All(p => p.W("state") != 0 || p.W("moving") == 0 && p.W("wait_t") == 0), "the move made at both");
        Same(both);
    }

    private static void ToTheEnd(dynamic[] both, Random rnd)
    {
        while (both.All(p => p.W("state") == 0)) Move(both, rnd);
        Run(both, 900, () => both.All(p => p.W("state") == Over), "over");
    }

    [Theory]
    [InlineData(5)]
    [InlineData(17)]
    public void Two_play_to_the_end_and_again_with_the_suns_changed(int seed)
    {
        var both = Meet();
        try
        {
            var rnd = new Random(seed);
            ToTheEnd(both, rnd);
            Assert.Equal((int)both[0].W("suns"), (int)both[1].W("suns"));
            int suns = both[0].W("suns"), moons = both[0].W("moons");
            foreach (var p in both)                             // won at one, lost at the other
            {
                var ahead = p.W("net_side") == Sun ? suns - moons : moons - suns;
                Assert.Equal((ahead > 0 ? 1 : 0, ahead < 0 ? 1 : 0, ahead == 0 ? 1 : 0), ((int)p.W("net_won"), (int)p.W("net_won", 2u), (int)p.W("net_won", 4u)));
            }
            int side = both[0].W("net_side");
            both[1].Type("n");                                  // one wants another: it waits for the other
            Run(both, 120, () => both[0].W("net_wants") == 1, "asked");
            Assert.All(both, p => Assert.Equal(Over, (int)p.W("state")));
            both[0].Type("n");
            Run(both, 120, () => both.All(p => p.W("state") == 0) && Playing(both), "another");
            Assert.Equal(3 - side, (int)both[0].W("net_side"));
            Assert.Equal(side, (int)both[1].W("net_side"));
            Same(both);
            for (var i = 0; i < 6; i++) Move(both, rnd);
        }
        finally { foreach (var p in both) p.Dispose(); }
    }

    [Fact]
    public async Task Through_a_servers_relay_one_whose_link_broke_comes_back_to_the_game_as_it_stands()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Connect = false });
        relay.Start();
        var both = Meet($"http://127.0.0.1:{relay.Port}/");     // (as copied from a browser)
        try
        {
            var rnd = new Random(3);
            for (var i = 0; i < 9; i++) Move(both, rnd);
            string board = both[0].Board;
            int side = both[1].W("net_side"), turn = both[0].W("turn");
            string room = both[1].Text("keep", 154u);

            both[1].Leave();                                    // one leaves: the other's waits
            Assert.Equal(0, (int)both[1].W("mode"));            // (the game at its own machine back)
            Assert.Equal(EclipsePlayer.Fresh, (string)both[1].Board);
            Run(both, 300, () => both[0].W("net_other") == 0, "alone");
            Assert.Equal(0, (int)both[0].W("net_ready"));
            Assert.Equal(board, (string)both[0].Board);

            both[1].Join("", "", "");                           // (the fields as they were)
            Assert.Equal(room, (string)both[1].Text("keep", 154u));
            Run(both, 600, () => Playing(both), "playing again");
            Assert.Equal(board, (string)both[1].Board);
            Assert.Equal((side, turn), ((int)both[1].W("net_side"), (int)both[1].W("turn")));
            for (var i = 0; i < 4; i++) Move(both, rnd);

            both[0].W("bd", 33u, 0x0101);                       // a board that differs is noticed, and the right one asked for
            both[0].Refresh();
            var mine = both.Single(p => p.W("net_side") == p.W("turn"));
            mine.Put(((int[])mine.Moves)[0]);
            Run(both, 900, () => Playing(both) && both[0].Board == both[1].Board, "of one mind again");
            for (var i = 0; i < 3; i++) Move(both, rnd);

            both[0].Dispose();                                  // the plug pulled
            Run([both[1]], 600, () => both[1].W("net_other") == 0, "alone");
            await relay.DisposeAsync();                         // … and the server gone: said in the form, one's own game back
            Run([both[1]], 600, () => both[1].W("form") == 1, "told");
            Assert.Contains((string)both[1].Said, new[] { "The link was closed", "The link broke" });
            Assert.Equal(0, (int)both[1].W("mode"));
        }
        finally { foreach (var p in both) p.Dispose(); }
    }

    [Theory]
    [InlineData(null, "No answer from that server")]            // (nobody there at all)
    [InlineData("400 Bad Request", "No links there (WebSockets?)")]     // (a proxy that lets no WebSockets through)
    public async Task The_form_says_why_there_is_no_link(string? answer, string said)
    {
        using var server = new TcpListener(IPAddress.Loopback, 0);
        server.Start();
        var port = ((IPEndPoint)server.LocalEndpoint).Port;
        if (answer is null) server.Stop();
        var serving = answer is null ? Task.CompletedTask : Task.Run(async () =>
        {
            using var client = await server.AcceptTcpClientAsync();
            var stream = client.GetStream();
            await stream.ReadAtLeastAsync(new byte[4096], 16);
            await stream.WriteAsync(Encoding.ASCII.GetBytes($"HTTP/1.1 {answer}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"));
        });
        dynamic p = EclipsePlayer.Make();
        try
        {
            p.Join("Ann", "why", $"127.0.0.1:{port}");
            Run([p], 3000, () => p.W("form") == 1, "told");
            Assert.Equal(said, (string)p.Said);
            Assert.Equal(EclipsePlayer.Fresh, (string)p.Board);  // (one's own game back)
            await serving;
        }
        finally { p.Dispose(); }
    }

    [Fact]
    public void What_is_drawn_of_what_changed_over_the_net_is_what_is_drawn_whole()
    {
        var both = Meet();
        try
        {
            void Compare(string what)
            {
                foreach (var p in both)
                {
                    p.Frames(3);
                    Assert.True(p.DrawnRight, what);
                }
            }
            Compare("at the start");
            var rnd = new Random(9);
            for (var i = 0; i < 8; i++) Move(both, rnd);
            Compare("in the game");
            both[0].Type("w");
            Run(both, 120, () => both[1].W("net_waved") > 0, "waved");
            Compare("a wave");
            both[1].Leave();
            Run(both, 300, () => both[0].W("net_ready") == 0, "alone");
            Compare("alone");
            both[1].OpenForm();
            both[1].Type("x");
            Compare("the form");
        }
        finally { foreach (var p in both) p.Dispose(); }
    }
}

/// <summary>A machine with NovaOS and Eclipse open, in a context of its own (two processors at once), so dynamic.</summary>
public sealed class EclipsePlayer : IDisposable
{
    public static readonly string Fresh = new string('0', 27) + "21" + new string('0', 6) + "12" + new string('0', 27);

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "eclipse.s"), options).Symbols;
    });

    public static dynamic Make() => Activator.CreateInstance(new GrandSlidePlayer.Own()
        .LoadFromAssemblyPath(typeof(EclipsePlayer).Assembly.Location).GetType(typeof(EclipsePlayer).FullName!)!)!;

    private readonly string _dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
    private readonly Machine _m = new();
    private uint _app;
    private bool _gone;

    public EclipsePlayer()
    {
        Directory.CreateDirectory(Path.Combine(_dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(_dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "eclipse.app"), Path.Combine(_dir, "system", "apps", "eclipse.app"));
        _m.LoadRom(SystemRom.Load());
        _m.Host.Mount(_dir);
        _m.Host.BootPath = "system/apps/eclipse.app";
        _m.Host.Links = new NetLinks();
        _m.Host.AppLoaded += (_, at) => _app = at;
        _m.Reset();
        Frames(90);
    }

    private uint At(string name) => _app + (uint)Symbols.Value[name];
    public int W(string name, uint at = 0) => (short)_m.Bus.Read16(At(name) + at);
    public void W(string name, uint at, int v) => _m.Bus.Write16(At(name) + at, (ushort)v);
    public int L(string name) => (int)_m.Bus.Read32(At(name));
    public string Board => string.Concat(Enumerable.Range(0, 64).Select(c => _m.Bus.Read8(At("bd") + (uint)(c + c / 8 * 2 + 11))));
    public int[] Moves => Enumerable.Range(0, 64).Where(c => _m.Bus.Read8(At("legal") + (uint)c) != 0).ToArray();
    public string State => string.Join(' ', new[] { "mode", "state", "form", "net_me", "net_other", "net_side", "net_ready", "net_game", "net_owe", "net_move", "turn", "moving", "wait_t", "net_no" }
        .Select(n => $"{n} {W(n)}")) + $" err {L("net_err")} {Text("net_addr")} {Board}";

    public string Text(string name, uint at = 0) => TextAt(At(name) + at);

    /// <summary>What went wrong, as the form says it.</summary>
    public string Said => L("net_msg") is var at and not 0 ? TextAt((uint)at) : "";

    private string TextAt(uint at)
    {
        var text = "";
        for (byte c; (c = _m.Bus.Read8(at++)) != 0;) text += (char)c;
        return text;
    }

    public void Frames(int n) { for (var i = 0; i < n && !_gone; i++) _m.RunFrame(); }
    public void Type(string text) { _m.Input.Text(text); Frames(3); }
    private void Key(int code) { _m.Input.KeyDown(code); Frames(1); _m.Input.KeyUp(code); Frames(2); }

    /// <summary>A disc put in a cell with the keyboard: its frame there, Space.</summary>
    public void Put(int cell)
    {
        W("show_cur", 0, 1);
        W("cursor", 0, cell);
        Refresh();
        Type(" ");
    }

    /// <summary>All of it drawn again.</summary>
    public void Refresh() => W("full", 0, 1);

    /// <summary>Game → Over the Net...</summary>
    public void OpenForm()
    {
        void Click(int x, int y) { _m.Input.MouseMove(x, y); Frames(30); _m.Input.MouseButton(0, true); Frames(2); _m.Input.MouseButton(0, false); Frames(8); }
        Click(309, 8);
        Click(330, 138);
        Assert.Equal(1, W("form"));
    }

    /// <summary>The form filled in (nothing where a field is to stay as it is), Return.</summary>
    public void Join(string name, string room, string server)
    {
        OpenForm();
        foreach (var text in new[] { name, room, server }) { if (text != "") Type(text); Key(0x51); }
        Key(0x28);
    }

    public void Leave()
    {
        W("form", 0, 0);
        _m.Bus.Write8(At("letters"), (byte)'l');                // (the button's, given a key: L)
        _m.Bus.Write8(At("letters") + 1, 5);
        Type("l");
        _m.Bus.Write8(At("letters"), (byte)'n');
        _m.Bus.Write8(At("letters") + 1, 1);
    }

    /// <summary>Whether what has been drawn piece by piece is what is drawn when all of it is.</summary>
    public bool DrawnRight
    {
        get
        {
            uint[] Picture() => _m.Screen.AsSpan(0, _m.Video.ScreenWidth * _m.Video.ScreenHeight).ToArray();
            var pieces = Picture();
            Refresh();
            Frames(2);
            return Picture().Skip(_m.Video.ScreenWidth * 20).SequenceEqual(pieces.Skip(_m.Video.ScreenWidth * 20));
        }
    }

    public void Dispose()
    {
        if (_gone) return;
        _gone = true;
        _m.Dispose();
        Directory.Delete(_dir, true);
    }
}
