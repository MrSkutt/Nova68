using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>The tracker's loop: some places of the order list played round, given to the player as a song of their own.</summary>
[Collection(nameof(CpuCollection))]
public class TrackerLoopTests
{
    // Four places of four rows each, a note at each one's start; speed 1 at tempo 150: a row a frame
    private static TrackerSong Song()
    {
        var song = TrackerSong.FromJson("""
            { "Speed": 1, "Tempo": 150, "Channels": 4,
              "Instruments": [ { "Wave": "Saw", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100 } ],
              "Patterns": [ [ "C-4 01" ] ],
              "Order": [ 0 ] }
            """);
        song.Patterns.Clear();
        for (var i = 0; i < 4; i++)
        {
            song.Patterns.Add(new TrackerPattern(4));
            song.Patterns[i][0, 0] = TrackerCell.Parse("C-4 01");
        }
        song.Order = [0, 1, 2, 3];
        return song;
    }

    [Fact]
    public void Some_places_of_a_song_are_a_song_of_their_own_with_the_channels_own_patterns()
    {
        var song = Song();
        song.SetPatternAt(2, 1, 0);                                     // channel 2 plays pattern 0's column at place 2
        var part = Clips.Places(song, 1, 2);
        Assert.Equal([1, 2], part.Order);
        Assert.Equal(1, part.PatternAt(0, 1));
        Assert.Equal(0, part.PatternAt(1, 1));                          // its own pattern there went with the place
        Assert.Equal(2, part.PatternAt(1, 0));
        Assert.Same(song.Patterns, part.Patterns);                      // the song's own patterns: a change is heard
        Assert.Equal((song.Speed, song.Tempo, song.Channels), (part.Speed, part.Tempo, part.Channels));
        Assert.Equal([3], Clips.Places(song, 3, 9).Order);              // as far as the song goes
        Assert.Equal([0, 1, 2, 3], Clips.Places(song, 5, 9).Order);     // none of them in the song: all of it
    }

    [Fact]
    public void The_loops_places_are_played_round_and_no_other()
    {
        using var e = new TrackerEngine(realtime: false);
        e.Play(Clips.Places(Song(), 1, 2), null, 0, 0, patternOnly: false);
        var places = new List<int>();
        for (var i = 0; i < 300; i++)
        {
            e.Step();
            var place = e.Where().Position;
            if (place >= 0 && (places.Count == 0 || places[^1] != place)) places.Add(place);
        }
        Assert.True(places.Count >= 6, $"the places played: {string.Join(" ", places)}");   // round, several times
        Assert.All(places, place => Assert.InRange(place, 0, 1));       // the loop's two, counted from its first
        Assert.Equal([0, 1, 0, 1], places.Take(4));
    }

    [Fact]
    public void Started_at_its_second_place_the_loop_goes_on_from_its_first()
    {
        using var e = new TrackerEngine(realtime: false);
        e.Play(Clips.Places(Song(), 1, 2), null, 1, 2, patternOnly: false);
        var seen = new List<(int Place, int Row)>();
        for (var i = 0; i < 120; i++)
        {
            e.Step();
            var at = e.Where();
            if (at.Position >= 0 && (seen.Count == 0 || seen[^1] != at)) seen.Add(at);
        }
        Assert.Equal((1, 2), seen[0]);                                  // where it was started
        Assert.Contains((0, 0), seen);                                  // then round: the loop's first place
        Assert.DoesNotContain(seen, at => at.Place > 1);
    }

    [Fact]
    public void Some_rows_of_a_place_are_played_round_and_a_change_to_them_is_heard()
    {
        using var e = new TrackerEngine(realtime: false);
        var song = Song();
        e.Play(Clips.Rows(song, 2, 1, 2), null, 0, 0, patternOnly: false);
        List<(int Place, int Row)> Heard(int steps)
        {
            var seen = new List<(int Place, int Row)>();
            for (var i = 0; i < steps; i++)
            {
                e.Step();
                var at = e.Where();
                if (at.Position >= 0 && (seen.Count == 0 || seen[^1] != at)) seen.Add(at);
            }
            return seen;
        }
        var rows = Heard(120);
        Assert.Equal([(0, 0), (0, 1), (0, 0), (0, 1)], rows.Take(4));   // the two rows, counted from the first of them
        Assert.DoesNotContain(rows, at => at.Place != 0 || at.Row > 1);
        // The song changed while they play: the rows are given anew, and go on being those two
        song.Patterns[2][1, 0] = TrackerCell.Parse("G-4 01");
        e.Update(Clips.Rows(song, 2, 1, 2));
        Assert.DoesNotContain(Heard(60), at => at.Place != 0 || at.Row > 1);
    }
}
