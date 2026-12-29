namespace Nova68.Tests;

/// <summary>Three Moons' bonus rounds (HD/examples/asm/threemoons/bonus.i), played by one that reads where all is.</summary>
public partial class ThreeMoonsTests
{
    private const int Bonus = 8;

    // The round before it is over, and what is to be done is read
    private static void ToBonus(Fight g, int level)
    {
        g.SetWord("level", level - 1);
        g.Set(White, Points, 5); g.Set(Red, Points, 0); g.Set(Blue, Points, 4);
        g.SetWord("time", 2);
        for (var i = 0; i < 700 && g.Word("state") != Bonus; i++) g.Frames(1);
        Assert.Equal((Bonus, 0, level), (g.Word("state"), g.Word("bonus_step"), g.Word("level")));
        for (var i = 0; i < 300 && g.Word("bonus_step") == 0; i++) g.Frames(1);
        Assert.Equal(1, g.Word("bonus_step"));
    }

    // Plays White, a frame at a time, till it is over
    private static void PlayBonus(Fight g, Action? each = null)
    {
        var held = new List<int>();
        var wait = 0;
        for (var i = 0; i < 6000 && g.Word("bonus_step") == 1; i++)
        {
            g.Frames(1);
            each?.Invoke();
            if (wait > 0) { if (--wait == 0) { foreach (var k in held) g.Up(k); held.Clear(); } continue; }
            if (g.Get(White, Move) > 2) continue;
            int at = g.Get(White, Pos), face = g.Get(White, Face);
            var fires = g.Word("bonus_kind") == 1;
            var near = Enumerable.Range(0, 8).Where(t => g.Thing(t, "BT_KIND") == 1)
                .Select(t => (X: g.Thing(t, "BT_X") - at, Y: g.Thing(t, "BT_Y"), V: g.Thing(t, "BT_VX", true) / 65536.0))
                .Where(t => fires || t.X * t.V < 0).OrderBy(t => Math.Abs(t.X)).ToList();
            foreach (var k in held) g.Up(k);
            held.Clear();
            if (near.Count == 0) continue;
            var (x, y, v) = near[0];
            if (fires)
            {
                if (Math.Abs(x) > 50 || y > 24) { if (Math.Abs(x) > 50) held.Add(x > 0 ? Right : Left); }
                else if (x * face > 0) { held.AddRange([Down, Kick]); wait = 6; }
                else held.Add(x > 0 ? Right : Left);
            }
            else if (x * face > 0 && Math.Abs(x) - 9 * Math.Abs(v) < (y > 80 ? 74 : y > 30 ? 66 : 54))
            {
                held.AddRange(y > 80 ? [Punch] : y > 30 ? [Kick] : [Down, Kick]);
                wait = 6;
            }
            foreach (var k in held) g.Second(k, true);
        }
        foreach (var k in held) g.Up(k);
        Assert.Equal(2, g.Word("bonus_step"));
    }

    // One thing alone, here and now, and no more to come but one, later
    private static void Alone(Fight g, int x, int y, double speed, int fuse = 1000)
    {
        for (var i = 0; i < 400 && g.Get(White, Move) > 2; i++) g.Frames(1);
        for (var t = 0; t < 8; t++) g.SetThing(t, "BT_KIND", 0);
        g.SetWord("bonus_left", 1); g.SetWord("bonus_wait", 5000);
        g.SetThing(0, "BT_X", x); g.SetThing(0, "BT_Y", y); g.SetThing(0, "BT_T", fuse); g.SetThing(0, "BT_FULL", 1000);
        g.SetThing(0, "BT_VX", (int)Math.Floor(speed)); g.SetThing(0, "BT_VX", (int)((speed - Math.Floor(speed)) * 65536), 2);
        g.SetThing(0, "BT_KIND", 1);
        g.Set(White, Pos, 320); g.Set(White, Face, x < 320 ? -1 : 1);
    }

    [Fact]
    public void After_every_second_round_there_is_a_bonus_round_and_all_the_moons_give_a_thousand_more()
    {
        using var g = new Fight();
        ToBonus(g, 3);
        Assert.Equal((0, 24), (g.Word("bonus_kind"), g.Word("bonus_all")));
        var before = g.Long("score");
        g.Late = 0;
        PlayBonus(g);
        Assert.Equal(24, g.Word("bonus_got"));
        Assert.Equal((before + 24 * 100 + 1000, 0), (g.Long("score"), g.Word("winner")));
        for (var i = 0; i < 700 && g.Word("state") == Bonus; i++) g.Frames(1);
        Assert.Equal((1, 3, 0, 1), (g.Word("state"), g.Word("level"), g.Get(White, Points), g.Get(White, Who)));          // the third round, as ever
        for (var i = 0; i < 300 && g.Word("state") != 2; i++) g.Frames(1);
        g.Set(White, Points, 5); g.Set(Red, Points, 0); g.Set(Blue, Points, 4); g.SetWord("time", 2);
        for (var i = 0; i < 700 && g.Word("state") != 1; i++) { g.Frames(1); Assert.NotEqual(Bonus, g.Word("state")); }   // and straight on to the fourth
        Assert.Equal(4, g.Word("level"));

        for (var i = 0; i < 300 && g.Word("state") != 2; i++) g.Frames(1);
        ToBonus(g, 5);
        Assert.Equal((1, 16), (g.Word("bonus_kind"), g.Word("bonus_all")));
        PlayBonus(g);
        Assert.InRange(g.Word("bonus_got"), 9, 16);
        Assert.True(g.Late == 0, $"{g.Late} frames late");
    }

    [Fact]
    public void A_moon_is_struck_at_its_own_height_ducked_or_parried_or_throws_one_down()
    {
        using var g = new Fight();
        ToBonus(g, 3);
        foreach (var (y, keys, hit) in new[] { (92, new[] { Punch }, true), (56, [Kick], true), (12, [Down, Kick], true), (92, [Kick], false), (12, [Punch], false) })
        {
            Alone(g, 420, y, -3);
            g.Set(White, Points, 0);
            var score = g.Long("score");
            foreach (var k in keys) g.Second(k, true);
            g.Frames(6);
            foreach (var k in keys) g.Second(k, false);
            for (var i = 0; i < 50 && g.Thing(0, "BT_KIND") == 1; i++) g.Frames(1);
            Assert.Equal((hit ? 1 : 0, hit ? 100 : 0), (g.Get(White, Points), g.Long("score") - score));
            Assert.Equal(hit ? 0 : 1, g.Get(White, Down_));                                                               // (missed: it lies)
        }
        Alone(g, 420, 92, -3);                                                                                            // over one that ducks
        g.Second(Down, true);
        g.Frames(60);
        g.Second(Down, false);
        Assert.Equal((1, 0), (g.Thing(0, "BT_KIND"), g.Get(White, Down_)));
        Alone(g, 420, 56, -3);                                                                                            // down and backwards: parried, for nothing
        g.Set(White, Points, 0);
        g.Second(Down, true); g.Second(Left, true);
        g.Frames(45);
        g.Second(Down, false); g.Second(Left, false);
        Assert.Equal((0, 0), (g.Get(White, Points), g.Get(White, Down_)));
        Assert.NotEqual(1, g.Thing(0, "BT_KIND"));
        Alone(g, 200, 56, 3);                                                                                             // behind one that looks the other way: it turns
        g.Set(White, Face, 1);
        g.Frames(3);
        Assert.Equal(-1, g.Get(White, Face));
    }

    [Fact]
    public void A_firework_whose_fuse_burns_down_throws_down_those_near_it()
    {
        using var g = new Fight();
        ToBonus(g, 5);
        Alone(g, 370, 16, 0, 20);
        g.Frames(40);
        Assert.Equal((0, 1, 0), (g.Thing(0, "BT_KIND"), g.Get(White, Down_), g.Get(White, Points)));
        Assert.True(g.Get(White, Pos) < 310);
        Alone(g, 440, 16, 0, 20);                                                                                         // far enough away
        g.Frames(40);
        Assert.Equal((0, 0), (g.Thing(0, "BT_KIND"), g.Get(White, Down_)));
        Alone(g, 370, 16, 0);                                                                                             // swept: out over the sea, and there
        g.Second(Down, true); g.Second(Kick, true);
        g.Frames(6);
        g.Second(Down, false); g.Second(Kick, false);
        g.Frames(20);
        Assert.Equal((2, 1), (g.Thing(0, "BT_KIND"), g.Get(White, Points)));
        var (high, x) = (0, 0);
        for (var i = 0; i < 60 && g.Thing(0, "BT_KIND") == 2; i++) { high = Math.Max(high, g.Thing(0, "BT_Y")); x = g.Thing(0, "BT_X"); g.Frames(1); }
        Assert.InRange(high, 190, 240);
        Assert.InRange(x, 430, 480);
        Alone(g, 610, 16, 0);                                                                                             // never out of the picture
        g.Set(White, Pos, 570);
        g.Second(Down, true); g.Second(Kick, true);
        g.Frames(6);
        g.Second(Down, false); g.Second(Kick, false);
        for (var i = 0; i < 90 && g.Thing(0, "BT_KIND") != 0; i++) { x = g.Thing(0, "BT_X"); g.Frames(1); }
        Assert.InRange(x, 560, 590);
    }

    [Fact]
    public void Two_have_a_bonus_round_together_and_the_one_with_the_most_wins_it()
    {
        using var g = new Fight(two: true);
        ToBonus(g, 3);
        Assert.Equal((1, 0, 2), (g.Get(White, Who), g.Get(Red, Who), g.Get(Blue, Who)));
        Alone(g, 470, 56, -3);
        g.Set(White, Pos, 200); g.Set(Blue, Pos, 370); g.Set(Blue, Face, 1);
        var score = g.Long("score");
        g.Second(0x09, true); g.Frames(6); g.Second(0x09, false);                                                         // F: Blue's kick
        g.Frames(30);
        Assert.Equal((0, 1, 0), (g.Get(White, Points), g.Get(Blue, Points), g.Long("score") - score));
        g.SetWord("bonus_left", 0);
        for (var i = 0; i < 100 && g.Word("bonus_step") == 1; i++) g.Frames(1);
        Assert.Equal((2, 2, 1), (g.Word("bonus_step"), g.Word("winner"), g.Word("bonus_got")));
    }

    [Fact]
    public void The_operator_can_do_without_bonus_rounds()
    {
        using var g = new Fight(cfg: [0x54, 0x4D, 0x4F, 0x31, 3, 3, 0, 1, 1, 0, 1, 1, 1, 2, 1, 0, 0]);
        g.SetWord("level", 2);
        g.Set(White, Points, 5); g.Set(Red, Points, 0); g.Set(Blue, Points, 4); g.SetWord("time", 2);
        for (var i = 0; i < 700 && g.Word("state") != 1; i++) { g.Frames(1); Assert.NotEqual(Bonus, g.Word("state")); }
        Assert.Equal((1, 3), (g.Word("state"), g.Word("level")));
    }
}
