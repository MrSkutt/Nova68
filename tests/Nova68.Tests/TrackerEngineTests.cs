using Nova68.Core;
using Nova68.Editor.Music;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class TrackerEngineTests
{
    // Tempo 150 and speed 1: a row a tick and a tick a frame, so the rows can be counted in frames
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

    private static void StepUntil(TrackerEngine e, Func<bool> done, int most = 40)
    {
        for (var i = 0; i < most && !done(); i++) e.Step();
        Assert.True(done());
    }

    [Fact]
    public void It_plays_the_song_with_the_ROMs_player_and_says_where()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        e.Play(Song(), null, 0, 0, patternOnly: false);
        Assert.True(e.IsPlaying);                                // at once, before the frame it starts in (the window follows)
        Assert.Equal((-1, -1), e.Where());
        StepUntil(e, () => e.Where().Position == 0);
        Assert.True(e.IsPlaying);
        Assert.Equal(60, Pitch(probe, 0));                       // C-4 on voice 0
        StepUntil(e, () => e.Where().Row >= 3);
        Assert.Equal(64, Pitch(probe, 0));                       // E-4 on row 2
        StepUntil(e, () => e.Where().Position == 1);              // on to the second place
        e.Step();
        Assert.Equal(67, Pitch(probe, 0));
        e.Stop();
        e.Step();
        e.Step();
        Assert.False(e.IsPlaying);
        Assert.Equal((-1, -1), e.Where());
    }

    [Fact]
    public void It_plays_from_a_row_and_takes_changes_while_it_plays()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        e.Play(song, null, 0, 2, patternOnly: true);              // from row 2: E-4
        StepUntil(e, () => e.Where().Row >= 2);
        Assert.Equal((0, 2), e.Where());
        Assert.Equal(64, Pitch(probe, 0));
        // A note written further down is heard when the player gets there, without starting again
        song.Patterns[0][10, 1] = new TrackerCell(72, 1, '\0', 0);
        e.Update(song);
        StepUntil(e, () => e.Where().Row >= 11);
        Assert.Equal(72, Pitch(probe, 1));
        // At its end the pattern goes round from its start
        StepUntil(e, () => e.Where() is (0, 0));
        e.Step();
        Assert.Equal(60, Pitch(probe, 0));
    }

    [Fact]
    public void A_muted_channel_is_quiet_and_a_note_can_be_tried_out()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        e.SetMute(0, true);
        e.Play(song, null, 0, 0, patternOnly: false);
        for (var i = 0; i < 6; i++) e.Step();
        Assert.Equal(0, e.Level(0));
        e.Stop();
        e.SetMute(0, false);
        for (var i = 0; i < 3; i++) e.Step();
        // Nothing plays: the note is a song of one note, as the ROM plays it
        e.Preview(song, null, 1, 69);
        for (var i = 0; i < 4; i++) e.Step();
        Assert.Equal(69, Pitch(probe, 0));
        Assert.True(e.Level(0) > 0.01);
        Assert.False(e.IsPlaying);                                // a preview is not the song
        e.PreviewRelease();
        for (var i = 0; i < 40; i++) e.Step();                    // its release dies away
        Assert.True(e.Level(0) < 0.01);
    }

    // An instrument whose table plays a chord (the note and its octave, a tick each, round and round), with a release
    private static TrackerSong Chord(int release = 400)
    {
        var song = Song();
        var inst = song.Instruments[0];
        inst.Table = ["+0", "+12"];
        inst.TableLoop = 0;
        inst.Release = release;
        return song;
    }

    private static int State(TrackerEngineProbe e, int voice) => (int)(e.Reg(voice, Audio.VCmd) >> 8) & 7;

    [Fact]
    public void A_note_tried_out_and_let_go_has_its_table_go_on_through_its_release()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Chord();
        e.Preview(song, null, 1, 69);
        for (var i = 0; i < 6; i++) e.Step();
        Assert.Equal(3, State(probe, 0));                         // (sustaining)
        e.PreviewRelease();
        e.Step();
        e.Step();
        // In its release the table goes on: both notes of the chord are heard, not the one it was let go on
        var heard = new HashSet<int>();
        var released = false;
        for (var i = 0; i < 12; i++)
        {
            e.Step();
            if (State(probe, 0) != 4) continue;                   // (releasing)
            released = true;
            heard.Add((int)Math.Round(Pitch(probe, 0)));
        }
        Assert.True(released);
        Assert.Equal([69, 81], heard.Order());
        Assert.True(probe.PlayerPlays());
        Assert.False(e.IsPlaying);                                // a preview is not the song
        // … and when it is quiet its song of one note is over
        StepUntil(e, () => !probe.PlayerPlays(), most: 200);
        for (var i = 0; i < 30; i++) e.Step();                    // (the level shown falls a little each frame)
        Assert.True(e.Level(0) < 0.01);
        // the next note tried out is played as the first was
        e.Preview(song, null, 1, 60);
        for (var i = 0; i < 6; i++) e.Step();
        Assert.Equal(3, State(probe, 0));
        Assert.Contains((int)Math.Round(Pitch(probe, 0)), new[] { 60, 72 });
    }

    [Fact]
    public void A_note_tried_out_and_let_go_before_its_song_has_started_is_let_go_all_the_same()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Chord(release: 50);
        e.Preview(song, null, 1, 69);
        e.PreviewRelease();                                       // (a quick tap: within the same frame)
        for (var i = 0; i < 12; i++) e.Step();
        Assert.NotEqual(3, State(probe, 0));                      // not held
        StepUntil(e, () => !probe.PlayerPlays(), most: 200);
        for (var i = 0; i < 30; i++) e.Step();                    // (the level shown falls a little each frame)
        Assert.True(e.Level(0) < 0.01);
    }

    [Fact]
    public void A_note_let_go_in_the_song_has_its_table_go_on_through_its_release()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Chord(release: 2000);
        song.Patterns[0][2, 0] = TrackerCell.Empty;
        song.Patterns[0][4, 0] = new TrackerCell(TrackerCell.NoteOff, 0, '\0', 0);
        e.Play(song, null, 0, 0, patternOnly: true);
        StepUntil(e, () => e.Where().Row >= 6);
        var heard = new HashSet<int>();
        for (var i = 0; i < 6; i++)
        {
            e.Step();
            Assert.Equal(4, State(probe, 0));                     // (releasing)
            heard.Add((int)Math.Round(Pitch(probe, 0)));
        }
        Assert.Equal([60, 72], heard.Order());
    }

    private static double Hz(TrackerEngineProbe e, int voice) => e.Reg(voice, Audio.VCutoff) / 65536.0;

    // A filtered instrument with a table that sets the wave on its first step only
    private static TrackerSong Filtered()
    {
        var song = Song();
        var inst = song.Instruments[0];
        inst.Filter = "Low";
        inst.Cutoff = 1000;
        return song;
    }

    [Fact]
    public void A_knob_turned_is_heard_on_the_notes_that_sound_with_it_while_the_song_plays()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Filtered();
        song.Patterns[0][2, 0] = TrackerCell.Empty;               // C-4 held
        e.Play(song, null, 0, 0, patternOnly: true);
        StepUntil(e, () => e.Where().Row >= 1);
        Assert.Equal(1000, Hz(probe, 0));
        song.Instruments[0].Cutoff = 4000;                        // turned: on the note held, not only the next
        song.Instruments[0].Pan = 50;
        e.Update(song);
        e.Step();
        e.Step();
        Assert.Equal(4000, Hz(probe, 0));
        Assert.Equal(50, (int)probe.Reg(0, Audio.VPan) / 65536.0);
        Assert.Equal(60, Pitch(probe, 0));                        // the same note, not struck again
        Assert.Equal(3, (int)(probe.Reg(0, Audio.VCmd) >> 8));      // (sustaining)
    }

    [Fact]
    public void A_knob_turned_is_heard_on_a_note_tried_out_and_on_one_beside_the_song()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Filtered();
        e.Preview(song, null, 1, 69);                             // nothing plays: a song of one note
        for (var i = 0; i < 4; i++) e.Step();
        Assert.Equal(1000, Hz(probe, 0));
        song.Instruments[0].Cutoff = 3000;
        e.Update(song);
        e.Step();
        e.Step();
        Assert.Equal(3000, Hz(probe, 0));
        e.PreviewRelease();
        for (var i = 0; i < 3; i++) e.Step();

        e.Play(song, null, 1, 0, patternOnly: true);              // the song plays: on the voice after its channels'
        StepUntil(e, () => e.IsPlaying && e.Where().Row >= 0);    // and the metronome's (4)
        e.Preview(song, null, 1, 72);
        e.Step();
        Assert.Equal(72, Pitch(probe, 5));
        song.Instruments[0].Cutoff = 500;
        e.Update(song);
        e.Step();
        Assert.Equal(500, Hz(probe, 5));
    }

    [Fact]
    public void A_song_is_rendered_once_with_its_tail()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var samples = e.Render(Song(), null, tail: 0.5);        // 32 rows, a frame each, then half a second
        var frames = samples.Length / 2.0 / (e.SampleRate / 60.0);
        Assert.InRange(frames, 32, 70);
        Assert.Contains(samples, x => Math.Abs(x) > 0.05);
        Assert.False(e.IsPlaying);
    }
}

/// <summary>An engine without a sound card, stepped by hand, and a look at its sound chip.</summary>
internal sealed class TrackerEngineProbe : IDisposable
{
    public TrackerEngine Engine { get; } = new(realtime: false);

    public uint Reg(int voice, uint reg)
    {
        var field = typeof(TrackerEngine).GetField("_machine", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)!;
        var m = (Machine)field.GetValue(Engine)!;
        return m.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4);
    }

    /// <summary>Whether the ROM's player plays (m_playing).</summary>
    public bool PlayerPlays()
    {
        var field = typeof(TrackerEngine).GetField("_machine", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)!;
        var m = (Machine)field.GetValue(Engine)!;
        return m.Bus.Read8(0x1004) != 0;
    }

    public void Dispose() => Engine.Dispose();
}
