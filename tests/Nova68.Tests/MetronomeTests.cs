using Nova68.Core;
using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>The tracker's metronome: played by the ROM's player in a channel after the song's.</summary>
[Collection(nameof(CpuCollection))]
public class MetronomeTests
{
    // Tempo 150 and speed 1: a row a frame. Four channels: the metronome's is voice 4
    private static TrackerSong Song()
    {
        var song = TrackerSong.FromJson("""
            { "Speed": 1, "Tempo": 150, "Channels": 4,
              "Instruments": [ { "Wave": "Sine", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100 } ],
              "Patterns": [ [ "C-4 01 .. ...", "--- .. .. ...", "E-4 01 .. ..." ], [ "G-4 01 .. ...", "--- .. .. ..." ] ],
              "Order": [ 0, 1 ] }
            """);
        song.Patterns[0].Resize(16);
        song.Patterns[1].Resize(16);
        return song;
    }

    private static double Pitch(TrackerEngineProbe e, int voice) => e.Reg(voice, Audio.VPitch) / 65536.0;

    private static void StepUntil(TrackerEngine e, Func<bool> done, int most = 80)
    {
        for (var i = 0; i < most && !done(); i++) e.Step();
        Assert.True(done());
    }

    [Fact]
    public void It_sounds_on_every_beat_the_first_of_a_bar_its_own()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        e.SetMetronome(new Metronome("Click", true));
        e.Play(Song(), null, 0, 0, patternOnly: false);
        StepUntil(e, () => e.Where().Row >= 1);
        Assert.Equal(96, Pitch(probe, 4));                          // the bar's
        StepUntil(e, () => e.Where().Row >= 5);
        Assert.Equal(84, Pitch(probe, 4));                          // a beat's
        StepUntil(e, () => e.Where() is (1, >= 1));
        Assert.Equal(96, Pitch(probe, 4));                          // the next bar
    }

    [Fact]
    public void Turned_on_while_the_song_plays_it_comes_in_without_the_song_starting_again()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        e.Play(Song(), null, 0, 0, patternOnly: false);
        StepUntil(e, () => e.Where().Row >= 2);
        Assert.Equal(0, e.Level(4));                                // off: its channel silent
        e.SetMetronome(new Metronome("Wood", true));
        var was = e.Where();
        for (var i = 0; i < 6; i++)
        {
            e.Step();
            var now = e.Where();
            Assert.True(now.Row > was.Row, $"{now} after {was}");    // on and on, never from a place again
            was = now;
        }
        Assert.Equal(83, Pitch(probe, 4));                          // Wood's beat on row 4
    }

    [Fact]
    public void A_count_in_is_a_bar_of_it_before_the_song_and_its_last_row_says_where_the_song_starts()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        e.SetMetronome(new Metronome("Beep", false));               // (off: the count-in sounds all the same)
        e.Play(Song(), null, 0, 0, patternOnly: false, countIn: true);
        Assert.True(e.IsPlaying);
        Assert.True(e.CountingIn);
        e.Step();
        e.Step();
        Assert.Equal((-1, -1), e.Where());                          // not in the song yet
        Assert.Equal(93, Pitch(probe, 4));                          // the bar's
        Assert.Equal(0, e.Level(0));                                // (the song's channels silent)
        StepUntil(e, () => !e.CountingIn);
        Assert.Equal((0, 0), e.Where());                            // its last row: the song's start, for a key struck early
        Assert.Equal(81, Pitch(probe, 4));                          // its last beat's
        StepUntil(e, () => e.Where().Row >= 1);
        Assert.True(e.Level(0) > 0);                                // the song
        StepUntil(e, () => e.Where() is (1, >= 2));
        StepUntil(e, () => e.Where() is (0, >= 1));                 // round again: without a count-in
        Assert.False(e.CountingIn);
    }

    [Fact]
    public void Notes_played_beside_the_song_go_after_the_metronomes_channel_and_a_render_has_none_of_it()
    {
        var song = Song();
        float[] without;
        using (var plain = new TrackerEngineProbe()) without = plain.Engine.Render(song, null, tail: 0.1);
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        e.SetMetronome(new Metronome("Click", true));
        Assert.Equal(without, e.Render(song, null, tail: 0.1));
        e.Play(song, null, 0, 0, patternOnly: false);
        StepUntil(e, () => e.Where().Row >= 1);
        e.LiveNote(song, null, 1, 1, 72);
        e.Step();
        Assert.Equal(72, Pitch(probe, 5));                          // voices 0–3 the song's, 4 the metronome's
        Assert.Equal(96, Pitch(probe, 4));
    }
}
