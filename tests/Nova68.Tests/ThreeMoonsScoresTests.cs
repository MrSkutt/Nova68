using System.Buffers.Binary;
using System.Text;

namespace Nova68.Tests;

/// <summary>Three Moons' belts and its list of the best (HD/examples/asm/threemoons/scores.i).</summary>
public partial class ThreeMoonsTests
{
    private const int Name = 9, List = 10, Wins = 58, Return = 0x28, Esc = 0x29;

    // The round is over at once, each with these points
    private static void EndRound(Fight g, int white, int red, int blue)
    {
        g.Set(White, Points, white); g.Set(Red, Points, red); g.Set(Blue, Points, blue);
        g.SetWord("time", 2);
        for (var i = 0; i < 20 && g.Word("state") == 2; i++) g.Frames(1);
        Assert.Equal(3, g.Word("state"));
    }

    // The colours of a fighter's belt in its pictures: those of belt n, every pixel of it
    private static bool Wears(Fight g, int who, int belt)
    {
        int pixels = g.Where("belt_pixels"), looks = g.Where("looks") + who * g.Symbol("FIGHTER_SIZE") * 2, colours = g.Where("belt_colours") + belt * 16;
        for (var i = 0; i < g.Symbol("BELT_PIXELS"); i += 7)
        {
            var p = g.Memory32(pixels + 4 * i);
            if (g.Memory16(looks + (p >> 3) * 2) != g.Memory16(colours + (p & 7) * 2)) return false;
        }
        return true;
    }

    private static (string Name, int Belt, int Score, int Round)[] Best(byte[] file)
    {
        Assert.Equal((4 + 8 * 16, "TMH1"), (file.Length, Encoding.ASCII.GetString(file, 0, 4)));
        return [.. Enumerable.Range(0, 8).Select(i => file.AsSpan(4 + 16 * i, 16).ToArray()).Select(e =>
            (Encoding.ASCII.GetString(e, 0, Array.IndexOf(e, (byte)0)), (int)e[9], BinaryPrimitives.ReadInt32BigEndian(e.AsSpan(10)), (int)BinaryPrimitives.ReadInt16BigEndian(e.AsSpan(14))))];
    }

    [Fact]
    public void A_round_won_gives_the_next_belt_and_those_that_play_themselves_wear_one_as_good_as_they_are()
    {
        using var g = new Fight();
        Assert.True(Wears(g, White, 0) && Wears(g, Red, 0) && Wears(g, Blue, 0));                                         // all in white the first round
        g.Late = 0;
        EndRound(g, 5, 0, 3);
        g.Frames(60);
        Assert.Equal(1, g.Get(White, Wins));
        Assert.True(Wears(g, White, 1) && Wears(g, Red, 0));                                                              // yellow, while the arm is up
        for (var i = 0; i < 600 && g.Word("state") != 2; i++) g.Frames(1);
        Assert.True(Wears(g, White, 1) && Wears(g, Red, 1) && Wears(g, Blue, 1));                                         // the second round's
        g.Set(White, Wins, 9);                                                                                            // the black one, and it stays black
        g.SetWord("level", 5);
        g.Frames(40);
        Assert.True(Wears(g, White, 6) && Wears(g, Red, 4) && Wears(g, Blue, 4));
        Assert.True(g.Late == 0, $"{g.Late} frames late");
    }

    [Fact]
    public void One_of_the_best_writes_a_name_and_the_list_is_kept()
    {
        byte[] file;
        using (var g = new Fight())
        {
            EndRound(g, 4, 0, 2);
            for (var i = 0; i < 600 && g.Word("state") != 2; i++) g.Frames(1);
            g.SetLong("score", 5600);
            EndRound(g, 0, 3, 4);                                                                                         // the third of three
            for (var i = 0; i < 600 && g.Word("state") == 3; i++) g.Frames(1);
            Assert.Equal((Name, 3, false), (g.Word("state"), g.Word("hs_row"), g.Has("threemoons.hi")));                   // (under 6500, over 5000)
            g.Type("Åsa m!");
            g.Press(0x10);                                                                                                // (M is a letter: the music goes on)
            Assert.Equal(0, g.Word("music_off"));
            g.Press(0x2A);                                                                                                // Backspace
            g.Type("-68 and more");                                                                                       // eight letters, and no more
            g.Press(Return);
            Assert.Equal(List, g.Word("state"));
            file = g.File("threemoons.hi");
            var best = Best(file);
            Assert.Equal(("ASA-68AN", 1, 5600, 2), best[3]);
            Assert.Equal((10000, "CALLISTO", "MIMAS"), (best[0].Score, best[4].Name, best[7].Name));                       // (the last of them is out)
            Assert.Equal(best.OrderByDescending(b => b.Score), best);
            g.Frames(30);
            g.Press(Kick);
            Assert.Equal(0, g.Word("state"));
        }
        using (var g = new Fight(hi: file))
        {
            Assert.Equal(10000, g.Long("best"));
            g.SetLong("score", 5600);                                                                                     // as good comes after; and Esc gives up a game, not its score
            g.Press(Esc);
            Assert.Equal((Name, 4), (g.Word("state"), g.Word("hs_row")));
            g.Press(Return);                                                                                              // no name: the fighter's own
            Assert.Equal(("WHITE", 0, 5600, 1), Best(g.File("threemoons.hi"))[4]);
            g.Frames(30);
            g.Press(Esc);
            Assert.Equal(0, g.Word("state"));
            g.Frames(30);
            g.Start(0x1E);
            g.SetLong("score", 900);                                                                                      // not among them: the title at once
            g.Press(Esc);
            Assert.Equal(0, g.Word("state"));
        }
    }

    [Fact]
    public void Two_players_have_a_score_each_and_write_a_name_each_also_with_a_controller()
    {
        using var g = new Fight(two: true);
        EndRound(g, 4, 0, 3);
        Assert.Equal((400 + 500, 300), (g.Long("score"), g.Long("score2")));
        g.SetLong("score", 2500); g.SetLong("score2", 12000);
        g.Press(Esc);
        Assert.Equal((Name, 0, 6), (g.Word("state"), g.Word("hs_who"), g.Word("hs_row")));
        g.Type("Io");
        g.Press(Return);
        Assert.Equal((Name, 1, 0), (g.Word("state"), g.Word("hs_who"), g.Word("hs_row")));
        void Pad(int button) { g.Input.SetPad(1, true, (ushort)button); g.Frames(3); g.Input.SetPad(1, true); g.Frames(3); }
        Pad(1 << 10); Pad(1 << 11); Pad(1 << 11); Pad(1 << 13); Pad(1 << 10); Pad(1 << 13); Pad(1 << 12);                 // up: A, down: ., - ; right: another, up: B; right, left
        Pad(1);
        Assert.Equal(List, g.Word("state"));
        var best = Best(g.File("threemoons.hi"));
        Assert.Equal(("-B", 0, 12000, 1), best[0]);
        Assert.Equal(("IO", 1, 2500, 1), best[7]);
    }

    [Fact]
    public void The_list_comes_by_itself_the_arrows_lead_back_to_the_title_and_the_operator_clears_it()
    {
        // (a file that is not a list, its scores in no order: the first eight)
        var bad = new byte[4 + 8 * 16];
        "TMH1"u8.CopyTo(bad); bad[4 + 16 + 10] = 1;
        using var g = new Fight(title: true, hi: bad);
        Assert.Equal((10000, "LUNA"), (g.Long("best"), g.Text("hs_list")));
        for (var i = 0; i < 1300 && g.Word("state") == 0; i++) g.Frames(1);
        Assert.Equal((List, -1), (g.Word("state"), g.Word("hs_row")));
        for (var i = 0; i < 900 && g.Word("state") == List; i++) g.Frames(1);
        Assert.Equal(0, g.Word("state"));                                                                                 // and goes by itself
        g.Frames(30);
        g.Press(0x21);                                                                                                    // 4
        Assert.Equal(List, g.Word("state"));
        g.Frames(30);
        g.SetLong("hs_list", 0x4D4F4F4E);                                                                                 // (MOON)
        foreach (var k in Code) g.Press(k);                                                                               // the first of them leaves the list
        Assert.Equal(7, g.Word("state"));
        g.Press(Up); g.Press(Up); g.Press(Kick);                                                                          // CLEAR THE BEST
        Assert.Equal(("LUNA", "LUNA"), (g.Text("hs_list"), Best(g.File("threemoons.hi"))[0].Name));
        Assert.True(g.Late == 0, $"{g.Late} frames late");
    }
}
