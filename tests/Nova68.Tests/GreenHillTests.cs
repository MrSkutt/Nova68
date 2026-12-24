using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The Hill Is Green (HD/examples/asm/greenhill): June, a torch, and an evening in the bunker of Dark Corners.</summary>
[Collection(nameof(CpuCollection))]
public class GreenHillTests
{
    private const int Things = 11, Crayons = 3, Lamp = 4, Door = 5, Pipe = 8, Blocks = 11, Mara = 12, Drawing = 16, Block = 17;
    private const int HerRoom = 1, Corridor = 2, Canteen = 3, Workshop = 4, Gate = 5, Sixten = 12, Cup = 18, Leaves = 19, Tea = 20, Aid = 21, Hill = 22;
    private const int Away = 0, InTheDoor = 1, AtThePipe = 2, Gone = 3;

    [Fact]
    public void Everything_in_her_room_can_be_looked_at_and_tried_and_she_never_gets_stuck()
    {
        using var g = new Bunker();
        Assert.StartsWith("Everyone is asleep.", g.Said);
        for (var thing = 1; thing <= Things; thing++)
        {
            g.Hush();
            g.Click(g.Find(thing), 1);
            Assert.NotEqual("", g.Said);
            g.Hush();
            g.Click(g.Find(thing));
            g.UntilThere();
            if (thing != Pipe) Assert.NotEqual("", g.Said);
        }
        g.Hush();
        var random = new Random(3);
        for (var i = 0; i < 25; i++)                                            // and all over the floor
        {
            var (x, y) = (random.Next(5, 635), random.Next(250, 355));
            if (g.ThingAt(x, y) != 0) continue;
            g.Click((x, y));
            g.UntilThere();
        }
        Assert.True(g.Late < 60, $"{g.Late} frames late");
    }

    [Fact]
    public void The_lamp_is_lit_and_put_out_and_the_pipe_answers()
    {
        using var g = new Bunker();
        g.Hush();
        g.Click(g.Find(Lamp));
        g.UntilThere();
        Assert.Equal((1, "Only for a minute."), (g.Word("lamp_on"), g.Said));
        g.Hush();
        g.Click(g.Find(Lamp));
        g.UntilThere();
        Assert.Equal(0, g.Word("lamp_on"));
        g.Hush();
        g.Click(g.Find(Pipe));
        g.UntilThere();
        Assert.Equal(1, g.Word("answers"));
        Assert.Equal("It's only the pipes. Pipes do that.", g.Said);
    }

    [Fact]
    public void June_draws_the_one_who_knocks_and_shows_him_to_Mara_and_gets_out()
    {
        using var g = new Bunker();
        g.Use(Crayons);
        Assert.Equal(0, g.Word("drawn"));                                       // nothing to draw yet; then no light to do it by
        g.Use(Pipe);
        g.Use(Crayons);
        Assert.StartsWith("I know what to draw.", g.LastSaid);
        g.Use(Lamp);
        g.Use(Crayons);
        Assert.Equal((1, Drawing), (g.Word("drawn"), g.Word("pocket")));
        Assert.Equal("And that's how many. Four.", g.LastSaid);

        g.Until(() => g.Word("mara_is") == InTheDoor);                          // the light is seen
        Assert.Equal((1, 1), (g.Word("door_is"), g.MaraHere));
        g.Use(Door);
        Assert.Equal("No, you're not.", g.LastSaid);
        g.Use(Drawing, Mara);
        Assert.Equal((AtThePipe, 0), (g.Word("mara_is"), g.Word("pocket")));
        Assert.Equal("Hush, June. Let me listen.", g.LastSaid);

        g.Use(Blocks);                                                          // (it can be taken as late as this)
        Assert.Equal((Block, 1), (g.Word("pocket"), g.Word("block_is")));
        g.Use(Block, Door);
        Assert.Equal((2, 2), (g.Word("block_is"), g.Word("door_is")));
        g.Until(() => g.Word("mara_is") == Gone);
        g.Calm();
        Assert.Equal((3, 0, 0), (g.Word("door_is"), g.Word("lamp_on"), g.MaraHere));
        Assert.Equal("It didn't say clunk.", g.LastSaid);

        g.Through(Door, Corridor);                                              // out
        Assert.Equal(Block, g.Word("pocket"));
    }

    [Fact]
    public void Sixten_hears_and_is_warm_and_sees_his_hill_again_and_the_way_down_is_open()
    {
        using var g = new Bunker();
        g.Hush();
        g.Out();
        foreach (var key in new[] { 5, 6, 7 }) g.Use(key);                      // the five lamps: wrong, and then as his song goes
        Assert.Equal(0, g.Word("shop_open"));
        g.Use(4);
        Assert.Equal(Corridor, g.Word("room"));
        foreach (var key in new[] { 6, 8, 9, 7, 5 }) g.Use(key);
        Assert.Equal((1, "That's my song! He has made a lock out of my song."), (g.Word("shop_open"), g.LastSaid));

        g.Through(4, Workshop);
        g.Use(4);
        Assert.Equal((Block, Aid), (g.Word("pocket"), g.Word("pocket", 2)));
        g.Through(1, Corridor);
        g.Through(10, Gate);
        g.Use(Sixten);
        Assert.Equal("Heaven? Yes, well. One can always hope.", g.LastSaid);
        g.Use(Aid, Sixten);
        Assert.Equal("So ought you.", g.LastSaid);
        g.Use(2);
        Assert.Equal(0, g.Word("gate_open"));

        g.Through(1, Corridor);
        g.Through(3, Canteen);
        g.Use(Block, 4);
        Assert.Equal("I've got nothing to put it in.", g.LastSaid);
        g.Use(3);
        g.Use(Cup, 4);
        Assert.Equal(1, g.Word("cup_is"));                                      // too high up, till she is an A taller
        g.Use(Block, 4);
        g.Use(Leaves, 7);
        Assert.Equal((Block, Tea, 0), (g.Word("pocket"), g.Word("pocket", 2), g.Word("pocket", 4)));

        g.Through(1, Corridor);
        g.Through(10, Gate);
        g.Use(Tea, Sixten);
        Assert.Equal((4, 1), (g.Word("cup_is"), g.Word("hill_is")));
        g.Through(1, Corridor);
        g.Through(2, HerRoom);
        g.Use(Lamp);
        g.Use(Crayons);
        Assert.StartsWith("I'd need the green one.", g.LastSaid);
        g.Through(Door, Corridor);
        g.Click(g.Find(11), 1);                                                 // by day it is yellow, at night it is green
        g.Through(2, HerRoom);
        g.Use(Crayons);
        Assert.Equal((2, Hill), (g.Word("hill_is"), g.Word("pocket", 2)));
        g.Through(Door, Corridor);
        g.Through(10, Gate);
        g.Use(Hill, Sixten);
        Assert.Equal((1, "Mind the third step."), (g.Word("gate_open"), g.LastSaid));

        g.Restart();                                                            // it is saved: on from there (the left half of the title)
        g.Click((120, 200));
        g.Frames(150);
        Assert.Equal((Gate, 1, Block), (g.Word("room"), g.Word("gate_open"), g.Word("pocket")));
        g.Use(2);
        Assert.Equal((1, 1), (g.Word("title"), g.Word("ended")));
        g.Restart();                                                            // and from the beginning (the right one)
        g.Click((520, 200));
        g.Frames(300);
        Assert.Equal((HerRoom, 0, 0), (g.Word("room"), g.Word("gate_open"), g.Word("pocket")));
    }

    [Fact]
    public void There_are_words_for_everything_in_every_room()
    {
        using var g = new Bunker();
        g.Hush();
        g.Out();
        g.SetWord("shop_open", 1);
        foreach (var (way, room) in new[] { (0, Corridor), (3, Canteen), (4, Workshop), (10, Gate) })
        {
            if (way != 0) g.Through(way, room);
            foreach (var thing in g.All())
            {
                g.LastSaid = "";
                g.Click(g.Find(thing), 1);
                g.Calm();
                Assert.True(g.LastSaid != "", $"room {room}: nothing about thing {thing}");
            }
            if (way != 0) g.Through(1, Corridor);
        }
        Assert.True(g.Late < 260, $"{g.Late} frames late");
    }

    [Fact]
    public void Mara_goes_when_the_lamp_is_put_out_and_comes_again_when_it_is_lit()
    {
        using var g = new Bunker();
        g.Hush();
        g.Use(Blocks);
        g.Use(Block, Door);
        Assert.Equal("There's no gap to put it in.", g.LastSaid);
        g.Use(Lamp);
        g.Until(() => g.Word("mara_is") == InTheDoor);
        g.Use(Block, Door);                                                     // she would see it
        Assert.Equal((1, "Not while she's standing there."), (g.Word("block_is"), g.LastSaid));
        g.Use(Pipe);
        Assert.Equal(0, g.Word("answers"));
        g.Use(Lamp);
        Assert.Equal((Away, 0, 0), (g.Word("mara_is"), g.Word("door_is"), g.MaraHere));
        g.Use(Lamp);
        g.Until(() => g.Word("mara_is") == InTheDoor);
        Assert.Equal(2, g.Word("visits"));
    }

    private sealed class Bunker : IDisposable
    {
        private readonly Machine _m = new();
        private readonly Dictionary<string, long> _symbols;
        private readonly string _dir = Directory.CreateTempSubdirectory("greenhill").FullName;
        private int _clock;
        public int Late;

        public Bunker()
        {
            var root = new DirectoryInfo(AppContext.BaseDirectory);
            while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
            var game = Path.Combine(root.FullName, "HD", "examples", "asm", "greenhill");
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
            _symbols = M68kAssembler.AssembleFile(Path.Combine(game, "greenhill.s"), options).Symbols.ToDictionary(s => s.Key, s => (long)s.Value);
            foreach (var file in Directory.GetFiles(game).Where(f => f.EndsWith(".n68") || f.EndsWith(".room") || f.EndsWith(".bin") || f.EndsWith(".drawing") || f.EndsWith("script.txt")))
                File.Copy(file, Path.Combine(_dir, Path.GetFileName(file)));
            _m.LoadRom(SystemRom.Load());
            _m.Host.Mount(_dir);
            _m.Host.BootPath = "greenhill.n68";
            Restart();
            Click((300, 200));
            Frames(300);
            Assert.Equal(0, Word("title"));
            Late = 0;
        }

        public void Dispose() { _m.Dispose(); Directory.Delete(_dir, true); }

        private uint At(string name, int offset = 0) => 0x100000 + (uint)_symbols[name] + (uint)offset;
        public int Word(string name, int offset = 0) => (short)_m.Bus.Read16(At(name, offset));
        public void Frames(int n) { for (; n > 0; n--) { _m.RunFrame(); if (Word("clock") == _clock) Late++; _clock = Word("clock"); if (Said is { Length: > 0 } said) LastSaid = said; } }
        public string LastSaid = "";
        public void Restart()
        {
            _m.Reset();
            for (var i = 0; i < 200; i++) _m.RunFrame();
            Assert.Equal(1, Word("title"));
        }
        public void SetWord(string name, int value) => _m.Bus.Write16(At(name), (ushort)value);
        /// <summary>Into the corridor, as if the first evening's puzzle were done</summary>
        public void Out()
        {
            foreach (var (name, value) in new[] { ("mara_is", Gone), ("block_is", 1), ("door_is", 1), ("pocket", Block), ("answers", 1), ("drawn", 1) }) SetWord(name, value);
            Through(Door, Corridor);
        }
        /// <summary>A click on a door, and into the room behind it</summary>
        public void Through(int door, int room)
        {
            Calm(); Click(Find(door));
            for (var i = 0; Word("room") != room || Word("fade") != 0; i++) { Assert.True(i < 1500, $"not in room {room}"); Frames(1); Skip(); }
            Calm();
        }
        /// <summary>All the things that are to be seen here</summary>
        public int[] All() => [.. Enumerable.Range(0, 160 * 90).Select(k => (int)_m.Bus.Read8(At("room_things", k))).Where(t => t != 0).Distinct().Concat(MaraHere != 0 ? [Mara] : [])];
        public int MaraHere => Other("p_here");
        private int Other(string field, int offset = 0) => Word("other", (int)(_symbols[field] - _symbols["who"]) + offset);
        public void Until(Func<bool> that) { for (var i = 0; !that(); i++) { Assert.True(i < 6000, "it never happens"); Frames(1); Skip(); } Calm(); }
        /// <summary>Till she stands still, all is said and no scene goes on (a click goes on to what is said next)</summary>
        public void Calm()
        {
            for (int i = 0, calm = 0; calm < 10 && Word("title") == 0; i++)     // (for ten frames: what happens can take more than one)
            {
                Assert.True(i < 6000, "it never comes to an end");
                calm = Word("walking") != 0 || Word("knock_time") != 0 || Word("speech_time") != 0 || _m.Bus.Read32(At("seq")) != 0 ? 0 : calm + 1;
                Frames(1); Skip();
            }
        }
        private void Skip()
        {
            if (Word("speech_time") == 0 || Word("speech_age") < 9 || Word("showing") != 0) return;
            _m.Input.MouseButton(0, true); Frames(2); _m.Input.MouseButton(0, false); Frames(2);
        }
        /// <summary>A click on the thing, and all that comes of it</summary>
        public void Use(int thing) { Calm(); Click(Find(thing)); Calm(); }
        public void Use(int item, int thing) { Calm(); Click(Find(item)); Assert.Equal(item, Word("held")); Click(Find(thing)); Calm(); }
        public void Click((int X, int Y) at, int button = 0)
        {
            _m.Input.MouseMove(at.X, at.Y); Frames(3);
            _m.Input.MouseButton(button, true); Frames(3);
            _m.Input.MouseButton(button, false); Frames(12);
        }
        public string Said
        {
            get
            {
                if (Word("speech_time") == 0) return "";
                var rows = Enumerable.Range(0, Word("speech_n")).Select(row => { var line = new List<byte>(); for (var i = 0; _m.Bus.Read8(At("speech_rows", row * 112 + i)) is var b && b != 0; i++) line.Add((byte)b); return Encoding.UTF8.GetString([.. line]); });
                return string.Join(" ", rows);
            }
        }
        public void Hush() { while (Word("speech_time") != 0) Click((5, 5)); }
        public int ThingAt(int x, int y) => _m.Bus.Read8(At("room_things", y / 4 * 160 + x / 4));
        public (int X, int Y) Find(int thing)
        {
            if (thing == Mara) return ((Other("p_rect") + Other("p_rect", 4)) / 2, Other("p_rect", 2) + (Other("p_rect", 6) - Other("p_rect", 2)) / 3);
            if (thing >= Drawing) return (36 + 54 * Enumerable.Range(0, 4).First(i => Word("pocket", i * 2) == thing), 290);
            var all = Enumerable.Range(0, 160 * 90).Where(k => _m.Bus.Read8(At("room_things", k)) == thing).ToList();
            var k = all[all.Count / 2];
            return (k % 160 * 4 + 2, k / 160 * 4 + 2);
        }
        public void UntilThere()
        {
            var n = 0;
            while (Word("walking") != 0 || Word("knock_time") != 0) { Frames(1); Assert.True(n++ < 900, "she never gets there"); }
            Frames(8);
        }
    }
}
