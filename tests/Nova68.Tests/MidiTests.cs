using System.Collections.Concurrent;
using Nova68.Core;
using Nova68.Core.Midi;
using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>MIDI in: bytes made messages, a Mac's CoreMIDI (a source of the test's own sends what a keyboard
/// would), and the tracker's engine playing notes live, several at once.</summary>
[Collection(nameof(CpuCollection))]
public class MidiTests
{
    private static List<(byte, byte, byte)> Parse(params byte[] bytes)
    {
        var got = new List<(byte, byte, byte)>();
        new MidiParser().Feed(bytes, (s, a, b) => got.Add((s, a, b)));
        return got;
    }

    [Fact]
    public void Bytes_become_messages_with_running_status_and_the_clock_and_sysex_left_out()
    {
        Assert.Equal([(0x90, 60, 100), (0x90, 64, 90), (0x80, 60, 0)],
            Parse(0x90, 60, 100, 64, 90, 0x80, 60, 0));                         // running status: 64 90 a note on too
        Assert.Equal([(0xB0, 14, 70)], Parse(0xB0, 0xF8, 14, 0xF8, 70));          // the clock in the middle of one
        Assert.Equal([(0xC0, 5, 0), (0x90, 1, 2)],
            Parse(0xF0, 0x7E, 0x90, 1, 0xF7, 0xC0, 5, 0x90, 1, 2));              // sysex skipped; a program change has one byte
        Assert.Empty(Parse(60, 100));                                          // data with no status before it
        var m = new MidiMessage("Keys", 0x91, 60, 0);
        Assert.True(m.IsNoteOff && !m.IsNoteOn && m.Channel == 1);             // a note on of velocity 0 lets go
        Assert.True(new MidiMessage("Keys", 0xC0, 4, 0) is { IsProgram: true, IsControl: false });   // a sound chosen
    }

    [Fact]
    public void A_Macs_CoreMIDI_hears_a_source_as_a_controller()
    {
        if (!OperatingSystem.IsMacOS()) return;
        var input = Assert.IsType<CoreMidiInput>(MidiInput.Shared);
        var got = new ConcurrentQueue<MidiMessage>();
        void Take(MidiMessage m) { if (m.Port == "Nova 68 test") got.Enqueue(m); }
        input.Received += Take;
        try
        {
            using var source = new CoreMidiInput.VirtualSource(input, "Nova 68 test");
            for (var i = 0; i < 40 && !input.Ports.Contains("Nova 68 test"); i++) { input.Rescan(); Thread.Sleep(25); }
            Assert.Contains("Nova 68 test", input.Ports);
            source.Send(0x90, 60, 100);
            source.Send(0xB0, 14, 64, 15, 10);
            source.Send(0x80, 60, 0);
            for (var i = 0; i < 100 && got.Count < 4; i++) Thread.Sleep(10);
            Assert.Equal(["90 3C 64", "B0 0E 40", "B0 0F 0A", "80 3C 00"], got.Select(m => $"{m.Status:X2} {m.Data1:X2} {m.Data2:X2}"));
        }
        finally { input.Received -= Take; }
    }

    private static TrackerSong Song() => TrackerSong.FromJson("""
        { "Speed": 6, "Tempo": 125, "Channels": 4,
          "Instruments": [ { "Wave": "Sine", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100, "Release": 1000 } ],
          "Patterns": [ [ "C-4 01 .. ...", "--- .. .. ..." ] ], "Order": [ 0 ] }
        """);

    private static int Stage(TrackerEngineProbe p, int voice) => (int)(p.Reg(voice, Audio.VCmd) >> 8);
    private static int Pitch(TrackerEngineProbe p, int voice) => (int)(p.Reg(voice, Audio.VPitch) >> 16);
    private const int Sustain = 3, Release = 4, Idle = 0;

    private static void Frames(TrackerEngine e, int n) { for (var i = 0; i < n; i++) e.Step(); }

    [Fact]
    public void Notes_played_live_sound_together_until_each_is_let_go_and_do_not_come_round_again()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        e.LiveNote(song, null, 60, 1, 60);                                     // a chord: C, E, G
        e.LiveNote(song, null, 64, 1, 64);
        e.LiveNote(song, null, 67, 1, 67);
        Frames(e, 6);
        Assert.False(e.IsPlaying);                                             // (not the song)
        Assert.Equal([60, 64, 67], Enumerable.Range(0, 3).Select(v => Pitch(probe, v)));
        Assert.All(Enumerable.Range(0, 3), v => Assert.Equal(Sustain, Stage(probe, v)));

        e.LiveRelease(64);                                                     // E let go: its release; C and G held
        Frames(e, 5);
        Assert.Equal(Release, Stage(probe, 1));
        Assert.Equal(Sustain, Stage(probe, 0));
        Assert.Equal(Sustain, Stage(probe, 2));
        e.LiveNote(song, null, 72, 1, 72);                                     // another goes where none has been
        Frames(e, 5);
        Assert.Equal(72, Pitch(probe, 3));
        Assert.Equal(Release, Stage(probe, 1));

        Frames(e, 120);                                                        // the live song round twice
        Assert.Equal(Idle, Stage(probe, 1));                                   // E not played again
        Assert.Equal(Sustain, Stage(probe, 0));                                // C still held: not struck again
        Assert.Equal(Sustain, Stage(probe, 3));
        foreach (var id in new[] { 60, 67, 72 }) e.LiveRelease(id);
        Frames(e, 5);
        Assert.All(new[] { 0, 2, 3 }, v => Assert.Equal(Release, Stage(probe, v)));
    }

    [Fact]
    public void A_quick_tap_sounds_and_its_velocity_is_its_volume()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        e.LiveNote(song, null, 1, 1, 60, 64);
        e.LiveNote(song, null, 2, 1, 62, 32);
        e.LiveRelease(1);                                                      // let go before it has played
        Frames(e, 8);
        Assert.Equal(60, Pitch(probe, 0));                                     // it sounded, then let go
        Assert.Equal(Release, Stage(probe, 0));
        Assert.Equal(Sustain, Stage(probe, 1));
        Assert.Equal(0.5, (double)probe.Reg(1, Audio.VVolume) / probe.Reg(0, Audio.VVolume), 2);
    }

    [Fact]
    public void A_kits_notes_played_live_with_the_song_stopped_are_its_sounds_at_their_own_notes()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = TrackerSong.FromJson("""
            { "Speed": 6, "Tempo": 125, "Channels": 4,
              "Instruments": [
                { "Name": "Lead", "Wave": "Saw", "Volume": 0.3 },
                { "Name": "Kit", "Wave": "Sine", "Kit": [
                    { "Name": "Kick", "Short": "BD", "Note": 33, "Sound": { "Wave": "Sine", "Volume": 0.6, "Sustain": 100 } },
                    { "Name": "Hat", "Short": "CH", "Note": 96, "Sound": { "Wave": "Noise", "Volume": 0.2, "Sustain": 100 } } ] } ],
              "Patterns": [ [ "--- .. .. ..." ] ] }
            """);
        e.LiveNote(song, null, 1, 2, 36);                                      // pad 1: the kick, at A-1
        e.LiveNote(song, null, 2, 2, 37);                                      // pad 2: the hat, at C-7
        e.LiveNote(song, null, 3, 2, 38);                                      // beyond its sounds: nothing
        Frames(e, 8);
        Assert.False(e.IsPlaying);
        Assert.Equal([33, 96], Enumerable.Range(0, 8).Where(v => Stage(probe, v) != Idle).Select(v => Pitch(probe, v)).Order());
    }

    [Fact]
    public void A_kits_sampled_sound_played_live_while_the_song_plays_is_heard_from_the_songs_own_sample()
    {
        var dir = Directory.CreateTempSubdirectory("kitlive").FullName;
        try
        {
            var wav = Nova68.Music.WavFile.Write(new Nova68.Music.SampleData(
                Enumerable.Range(0, 22050).Select(i => 0.8f * MathF.Sin(i * 0.3f)).ToArray(), 44100, null));
            File.WriteAllBytes(Path.Combine(dir, "Hat.wav"), wav);
            var songPath = Path.Combine(dir, "song.amostrk");
            using var probe = new TrackerEngineProbe();
            var e = probe.Engine;
            var song = TrackerSong.FromJson("""
                { "Speed": 6, "Tempo": 125, "Channels": 4,
                  "Instruments": [
                    { "Name": "Lead", "Wave": "Saw", "Volume": 0.3 },
                    { "Name": "Kit", "Wave": "Sine", "Kit": [
                        { "Name": "Kick", "Short": "BD", "Note": 33, "Sound": { "Wave": "Sine", "Volume": 0.6, "Sustain": 100 } },
                        { "Name": "Hat", "Short": "CH", "Note": 60, "Sound": { "Name": "Hat", "Wave": "Sample", "Sample": "Hat.wav", "SampleNote": 60, "Volume": 0.5, "Sustain": 100 } } ] } ],
                  "Patterns": [ [ "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ..." ] ] }
                """);
            e.Play(song, songPath, 0, 0, patternOnly: true);
            for (var i = 0; i < 40 && !(e.IsPlaying && e.Where().Row >= 0); i++) e.Step();
            e.LiveNote(song, songPath, 1, 2, 37);                              // pad 2: the sampled hat
            Frames(e, 3);
            var voice = Enumerable.Range(4, 8).Single(v => Stage(probe, v) != Idle);   // (on a voice after the song's)
            Assert.Equal(2u, probe.Reg(voice, Audio.VSampleFormat));          // its sample, 16 bits …
            Assert.Equal(22050u, probe.Reg(voice, Audio.VSampleLength));
            Assert.InRange(probe.Reg(voice, Audio.VSampleAddr), 0x0020_0000u, 0x0030_0000u);   // … in the song's place
            Assert.Equal(60, Pitch(probe, voice));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_closed_hat_played_live_chokes_the_open_one_with_the_song_stopped_or_playing(bool playing)
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        TrackerSong Hats(int choke) => TrackerSong.FromJson($$"""
            { "Speed": 6, "Tempo": 125, "Channels": 4,
              "Instruments": [ { "Name": "Hats", "Wave": "Noise", "Kit": [
                { "Name": "Closed", "Short": "CH", "Note": 84, "Sound": { "Wave": "Noise", "Volume": 0.3, "Sustain": 100, "Release": 2000, "Choke": {{choke}} } },
                { "Name": "Open", "Short": "OH", "Note": 85, "Sound": { "Wave": "Noise", "Volume": 0.3, "Sustain": 100, "Release": 2000, "Choke": {{choke}} } } ] } ],
              "Patterns": [ [ "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ..." ] ] }
            """);
        int StageAt(int pitch) => Enumerable.Range(0, Audio.Voices).Where(v => Pitch(probe, v) == pitch).Select(v => Stage(probe, v)).DefaultIfEmpty(-1).Max();
        foreach (var choke in new[] { 0, 1 })
        {
            var song = Hats(choke);
            if (playing)
            {
                e.Play(song, null, 0, 0, patternOnly: true);
                for (var i = 0; i < 40 && !(e.IsPlaying && e.Where().Row >= 0); i++) e.Step();
            }
            e.LiveNote(song, null, 1, 1, 37);                                  // the open hat, held
            Frames(e, 6);
            e.LiveRelease(1);                                                  // (let go: its long release rings on)
            e.LiveNote(song, null, 2, 1, 36);                                  // the closed hat
            Frames(e, 6);
            Assert.Equal(Sustain, StageAt(84));
            if (choke > 0) Assert.Equal(Idle, StageAt(85));                    // the open one cut
            else Assert.Equal(Release, StageAt(85));                           // … or ringing on as it was let go
            e.LiveRelease(2);
            e.Stop();
            Frames(e, 200);
        }
    }

    // The live song's voice that sounds the note (a channel of eight, the one let go of longest ago)
    private static int VoiceOf(TrackerEngineProbe p, int note) =>
        Enumerable.Range(0, 8).Single(v => Pitch(p, v) == note && Stage(p, v) != Idle);

    [Fact]
    public void A_note_played_live_is_heard_in_the_frame_after_and_a_knob_turned_on_it_while_held()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        song.Instruments[0].Filter = "Low";
        song.Instruments[0].Cutoff = 1000;
        e.LiveNote(song, null, 1, 1, 48);                                     // (the live song starts)
        Frames(e, 10);
        for (var wait = 0; wait < 12; wait++)                                  // wherever the tick is between frames:
        {
            e.LiveNote(song, null, 2, 1, 60 + wait);
            e.Step();                                                          // heard from the frame's start
            Assert.InRange(Stage(probe, VoiceOf(probe, 60 + wait)), 1, Sustain);
            e.LiveRelease(2);
            Frames(e, 1 + wait % 4);
        }
        song.Instruments[0].Cutoff = 2500;                                     // a knob turned: the note held changes
        e.Update(song);
        Frames(e, 2);
        var held = VoiceOf(probe, 48);
        Assert.Equal(2500, (int)(probe.Reg(held, Audio.VCutoff) >> 16));
        Assert.Equal(Sustain, Stage(probe, held));
    }

    [Fact]
    public void A_key_let_go_a_few_ticks_after_it_was_pressed_is_let_go()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        e.LiveNote(song, null, 1, 1, 48);
        Frames(e, 10);
        e.LiveRelease(1);
        Frames(e, 10);
        for (var after = 1; after <= 6; after++)                               // pressed, let go so many frames after
        {
            e.LiveNote(song, null, 1, 1, 60 + after);
            Frames(e, after);
            var voice = VoiceOf(probe, 60 + after);
            e.LiveRelease(1);
            Frames(e, 3);
            Assert.Equal(Release, Stage(probe, voice));
            Frames(e, 120);
            Assert.Equal(Idle, Stage(probe, voice));                           // and not played again as it goes round
        }
    }

    [Fact]
    public void The_scope_stays_with_the_instrument_whichever_voice_its_notes_go_to()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        song.Instruments.Add(TrackerSong.FromJson(song.ToJson()).Instruments[0]);
        Assert.Equal(-1, e.VoiceWithInstrument(1));
        e.LiveNote(song, null, 1, 1, 60);
        Frames(e, 3);
        var shown = e.VoiceWithInstrument(1);
        Assert.Equal(VoiceOf(probe, 60), shown);
        e.LiveNote(song, null, 2, 1, 64);                                      // a chord: the note shown stays
        Frames(e, 2);
        e.LiveNote(song, null, 3, 1, 67);
        Frames(e, 2);
        Assert.Equal(shown, e.VoiceWithInstrument(1));
        Assert.Equal(-1, e.VoiceWithInstrument(2));
        e.LiveRelease(1);                                                      // let go: the one struck last
        Frames(e, 3);
        Assert.Equal(VoiceOf(probe, 67), e.VoiceWithInstrument(1));
        e.LiveNote(song, null, 4, 2, 72);                                      // another instrument's
        Frames(e, 2);
        Assert.Equal(VoiceOf(probe, 72), e.VoiceWithInstrument(2));
        foreach (var id in new[] { 2, 3, 4 }) e.LiveRelease(id);
        Frames(e, 3);
        Assert.NotEqual(-1, e.VoiceWithInstrument(1));                         // its release, heard
        Frames(e, 120);
        Assert.Equal(-1, e.VoiceWithInstrument(1));

        e.Play(song, null, 0, 0, patternOnly: true);                           // the song: its channel …
        Frames(e, 3);
        Assert.Equal(0, e.VoiceWithInstrument(1));
        e.LiveNote(song, null, 5, 1, 76);                                      // … and a key played beside it before it
        Frames(e, 1);                                                          // (after the metronome's channel, 4)
        Assert.Equal(5, e.VoiceWithInstrument(1));
    }

    [Fact]
    public void While_the_song_plays_notes_played_live_go_to_voices_after_its_channels_and_the_metronomes()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        e.Play(song, null, 0, 0, patternOnly: true);
        Frames(e, 4);
        Assert.True(e.IsPlaying);
        e.LiveNote(song, null, 1, 1, 70);
        e.LiveNote(song, null, 2, 1, 74);
        Frames(e, 2);
        Assert.Equal((70, 74), (Pitch(probe, 5), Pitch(probe, 6)));             // (4: the metronome's channel)
        var volume = (double)probe.Reg(6, Audio.VVolume);
        Assert.Equal(60, Pitch(probe, 0));                                     // the song's own C-4 goes on
        e.LiveRelease(1);
        Frames(e, 2);
        Assert.Equal(Release, Stage(probe, 5));
        Assert.Equal(Sustain, Stage(probe, 6));
        Assert.True(e.IsPlaying);
        song.Instruments[0].Volume = 0.25;                                     // a knob turned: heard on the one held
        e.Update(song);
        Frames(e, 1);
        Assert.Equal(0.5, (double)probe.Reg(6, Audio.VVolume) / volume, 2);
    }

    // A pattern of four channels for MidiWriting: what is written in it, a channel of another instrument's
    private sealed class Sheet
    {
        public readonly Dictionary<(int Row, int Channel), int> Notes = [];      // −2: a note-off
        public readonly HashSet<int> Other = [];

        public (int, int, bool) Press(MidiWriting w, int note, long ms, int row, int channel = 0, int playRow = -1)
        {
            var p = w.Press(note, ms, row, channel, playRow, 4, c => !Other.Contains(c), Sounds);
            foreach (var c in p.LetGo) Notes[(p.Row, c)] = -2;
            if (p.Channel >= 0) Notes[(p.Row, p.Channel)] = note;
            return (p.Row, p.Channel, p.Advance);
        }

        public void Release(MidiWriting w, int note, int playRow)
        {
            if (w.Release(note, playRow) is var (row, channel) && !Notes.ContainsKey((row, channel))) Notes[(row, channel)] = -2;
        }

        private bool Sounds(int row, int channel)
        {
            var above = Notes.Where(n => n.Key.Channel == channel && n.Key.Row <= row).ToList();
            return above.Count > 0 && above.MaxBy(n => n.Key.Row).Value >= 0;
        }
    }

    [Fact]
    public void A_key_alone_goes_at_the_cursor_and_a_chords_keys_beside_it()
    {
        var w = new MidiWriting();
        var s = new Sheet();
        Assert.Equal((4, 1, true), s.Press(w, 60, 1000, row: 4, channel: 1));
        Assert.Equal((4, 2, false), s.Press(w, 64, 1030, 5, 1));                       // with it: beside it, the cursor on
        Assert.Equal((4, 3, false), s.Press(w, 67, 1060, 5, 1));
        Assert.Equal((-1, -1, false), s.Press(w, 70, 1080, 5, 1));                     // no channel left
        foreach (var n in new[] { 60, 64, 67, 70 }) w.Release(n);
        Assert.Equal((5, 1, true), s.Press(w, 62, 2000, 5, 1));                        // alone again: at the cursor
        // Legato: the next key pressed before this one is let go, but later than a chord's: under it
        Assert.Equal((6, 1, true), s.Press(w, 64, 2000 + MidiWriting.ChordMs + 80, 6, 1));
    }

    [Fact]
    public void While_the_song_plays_a_note_goes_at_the_row_playing_and_the_cursor_stays()
    {
        var w = new MidiWriting();
        var s = new Sheet();
        Assert.Equal((12, 0, false), s.Press(w, 60, 0, row: 3, playRow: 12));
        Assert.Equal((12, 1, false), s.Press(w, 64, 20, 3, playRow: 13));              // a chord: on its row
        w.Clear();
        Assert.Equal((20, 0, false), s.Press(w, 60, 500, 3, playRow: 20));
    }

    [Fact]
    public void A_chord_goes_round_a_channel_of_something_else_and_takes_as_many_channels_as_it_may()
    {
        var w = new MidiWriting();
        var s = new Sheet();
        s.Other.Add(1);                                                                // the bass in channel 2
        Assert.Equal((0, 0, true), s.Press(w, 60, 0, row: 0));
        Assert.Equal((0, 2, false), s.Press(w, 64, 10, 1));                            // gone round, not written over
        Assert.Equal((0, 3, false), s.Press(w, 67, 20, 1));
        w.Clear();
        w.ChordChannels = 2;                                                           // MIDI → Chord Channels: 2
        Assert.Equal((8, 0, true), s.Press(w, 60, 1000, 8));
        Assert.Equal((8, 2, false), s.Press(w, 65, 1010, 9));
        Assert.Equal((-1, -1, false), s.Press(w, 69, 1020, 9));                         // its third key: heard, not written
        w.Clear();
        w.ChordChannels = 1;                                                           // 1: no chords
        Assert.Equal((16, 0, true), s.Press(w, 60, 2000, 16));
        Assert.Equal((-1, -1, false), s.Press(w, 64, 2010, 17));
    }

    [Fact]
    public void A_chord_lets_go_of_the_notes_of_the_one_before_that_it_has_not()
    {
        var w = new MidiWriting();
        var s = new Sheet();
        foreach (var (note, ms) in new[] { (60, 0), (64, 10), (67, 20), (71, 30) }) s.Press(w, note, ms, 0);   // four notes on row 0
        w.Clear();
        s.Press(w, 62, 1000, 4);                                                       // a chord of two on row 4
        s.Press(w, 65, 1010, 5);
        w.Clear();
        Assert.Equal([62, 65, -2, -2], Enumerable.Range(0, 4).Select(c => s.Notes[(4, c)]));
        s.Press(w, 60, 2000, 8);                                                       // three on row 8: the note-off
        s.Press(w, 64, 2010, 9);                                                       // written over by its third
        s.Press(w, 67, 2020, 9);
        w.Clear();
        Assert.Equal([60, 64, 67], Enumerable.Range(0, 3).Select(c => s.Notes[(8, c)]));
        Assert.False(s.Notes.ContainsKey((8, 3)));                                     // (silent there since row 4)
        s.Press(w, 72, 3000, 12);                                                      // a key alone: a melody over it,
        Assert.False(s.Notes.ContainsKey((12, 1)));                                    // nothing let go
    }

    [Fact]
    public void While_the_song_plays_a_key_let_go_is_a_note_off_at_the_row_playing_unless_its_channel_went_on()
    {
        var w = new MidiWriting();
        var s = new Sheet();
        s.Press(w, 60, 0, row: 0, playRow: 4);
        s.Release(w, 60, playRow: 7);
        Assert.Equal(-2, s.Notes[(7, 0)]);
        s.Press(w, 62, 1000, 0, playRow: 8);                                           // let go on its own row: heard a row
        Assert.Equal((9, 0), w.Release(62, 8));
        s.Press(w, 60, 2000, 0, playRow: 12);                                          // a chord of two …
        s.Press(w, 64, 2010, 0, playRow: 12);
        s.Press(w, 67, 2500, 0, playRow: 14);                                          // … a melody over it (legato, the cursor's channel)
        Assert.Null(w.Release(60, 15));                                                // its first key's channel went on: the next note ends it
        Assert.Equal((15, 1), w.Release(64, 15));
        Assert.Equal((16, 0), w.Release(67, 16));
        s.Press(w, 60, 3000, 0, playRow: 60);                                          // held over the end of the pattern:
        Assert.Null(w.Release(60, 2));                                                 // not at its top, where other notes are
        s.Press(w, 60, 4000, 5);                                                       // the song stopped: a note a step
        Assert.Null(w.Release(60, 9));
        w.NoteOffs = false;                                                            // MIDI → Letting Go Writes a Note-Off: off
        s.Press(w, 60, 5000, 0, playRow: 20);
        Assert.Null(w.Release(60, 24));
        s.Press(w, 60, 6000, 0, playRow: 30);
        w.NoteOffs = true;
        w.Clear();                                                                     // all notes off: nothing written
        Assert.Null(w.Release(60, 34));
    }

    [Fact]
    public void A_controllers_pads_learned_each_play_an_instrument_and_its_keys_still_play_notes()
    {
        var pads = new DrumPads();
        Assert.Equal(-1, pads.PadOf("Maschine MK3 Ctrl MIDI", 36));                  // not learned
        (pads.Port, pads.First, pads.On) = ("Maschine MK3 Ctrl MIDI", 36, true);    // the first pad struck: note 36
        Assert.Equal(0, pads.PadOf("Maschine MK3 Ctrl MIDI", 36));
        Assert.Equal(15, pads.PadOf("Maschine MK3 Ctrl MIDI", 51));
        Assert.Equal(-1, pads.PadOf("Maschine MK3 Ctrl MIDI", 52));                  // above the pads
        Assert.Equal(-1, pads.PadOf("Komplete Kontrol M32", 40));                     // another controller's keys: notes
        Assert.Equal(1, pads.InstrumentOf(0));
        Assert.Equal(16, pads.InstrumentOf(15));
        pads.FirstInstrument = 5;                                                     // the kit from instrument 05 on
        Assert.Equal(7, pads.InstrumentOf(2));
        pads.On = false;
        Assert.Equal(-1, pads.PadOf("Maschine MK3 Ctrl MIDI", 36));                  // off: the pads play notes
    }

    [Fact]
    public void A_pad_plays_its_instrument_at_the_note_the_song_has_it_at_most()
    {
        var song = new TrackerSong();
        var p = song.Patterns[0];
        for (var r = 0; r < 16; r += 4) p[r, 0] = new TrackerCell(36, 1, '\0', 0);   // the kick at C-2, four times
        p[2, 0] = new TrackerCell(38, 1, '\0', 0);                                    // and once at D-2
        p[1, 1] = new TrackerCell(84, 2, '\0', 0);                                    // the hat at C-6
        p[3, 1] = new TrackerCell(86, 2, '\0', 0);                                    // as often at D-6: the lower
        Assert.Equal(36, DrumPads.KitNote(song, 1, 60));
        Assert.Equal(84, DrumPads.KitNote(song, 2, 60));
        Assert.Equal(60, DrumPads.KitNote(song, 3, 60));                              // none yet: the octave chosen's C
    }

    [Fact]
    public void Each_pads_instrument_is_written_in_a_channel_of_its_own_and_pads_struck_together_on_one_row()
    {
        var w = new MidiWriting();
        // four channels: the kick's notes in channel 2, channel 3 a bass's, the rest empty
        var owner = new Dictionary<int, int> { [1] = 1, [2] = 9 };
        bool Own(int c, int i) => owner.TryGetValue(c, out var o) && o == i;
        bool Free(int c, int i) => !owner.TryGetValue(c, out var o) || o == i;
        (int, int, bool) Strike(int instrument, long ms, int row, int playRow = -1)
        {
            var p = w.PadPress(ms, row, 0, playRow, 4, c => Own(c, instrument), c => Free(c, instrument));
            if (p.Channel >= 0) owner.TryAdd(p.Channel, instrument);
            return (p.Row, p.Channel, p.Advance);
        }
        Assert.Equal((0, 1, true), Strike(1, 1000, 0));                               // the kick: to its channel
        Assert.Equal((1, 0, true), Strike(2, 2000, 1));                               // the snare: the first empty
        Assert.Equal((2, 1, true), Strike(1, 3000, 2));                               // the kick, the hat together:
        Assert.Equal((2, 3, false), Strike(3, 3030, 3));                              //   one row, the hat round the bass
        Assert.Equal((-1, -1, false), Strike(4, 3040, 3));                            // a fourth sound: no channel left
        Assert.Equal((12, 0, false), Strike(2, 5000, 3, playRow: 12));                // the song playing: at its row
    }
}
