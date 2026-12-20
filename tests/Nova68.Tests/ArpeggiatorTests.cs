using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>The tracker's arpeggiator (MIDI → Arpeggiator) and chord mode (MIDI → Chord Mode).</summary>
[Collection(nameof(CpuCollection))]
public class ArpeggiatorTests
{
    private static int[] Run(Arpeggiator a, int n) => [.. Enumerable.Range(0, n).Select(_ => a.Next())];

    private static Arpeggiator Held(ArpOrder order, int octaves, params int[] keys)
    {
        var a = new Arpeggiator { Order = order, Octaves = octaves };
        foreach (var k in keys) a.Press(k);
        return a;
    }

    [Fact]
    public void The_keys_held_go_up_down_and_up_and_down_over_the_octaves_chosen()
    {
        Assert.Equal([60, 64, 67, 60, 64], Run(Held(ArpOrder.Up, 1, 67, 60, 64), 5));
        Assert.Equal([67, 64, 60, 67], Run(Held(ArpOrder.Down, 1, 60, 64, 67), 4));
        Assert.Equal([60, 64, 67, 72, 76, 79, 60], Run(Held(ArpOrder.Up, 2, 60, 64, 67), 7));
        Assert.Equal([60, 64, 67, 72, 67, 64, 60, 64], Run(Held(ArpOrder.UpAndDown, 1, 60, 67, 64, 72), 8));   // the top and the bottom once
        Assert.Equal([67, 60, 64, 67], Run(Held(ArpOrder.AsPlayed, 1, 67, 60, 64), 4));
        Assert.Equal([60, 60, 60], Run(Held(ArpOrder.UpAndDown, 1, 60), 3));
        var random = Run(Held(ArpOrder.Random, 2, 60, 64, 67), 200);
        Assert.All(random, n => Assert.Contains(n, new[] { 60, 64, 67, 72, 76, 79 }));
        Assert.All(random.Zip(random.Skip(1)), p => Assert.NotEqual(p.First, p.Second));
        Assert.Equal(6, random.Distinct().Count());
    }

    [Fact]
    public void A_key_pressed_or_let_go_meanwhile_goes_in_or_out_and_nothing_held_is_none()
    {
        var a = Held(ArpOrder.Up, 1, 60, 64);
        Assert.Equal([60, 64], Run(a, 2));
        a.Press(67);
        Assert.Equal(67, a.Next());
        a.Release(64);
        Assert.Equal([60, 67], Run(a, 2));                             // on from the last played, never it again
        a.Release(60);
        a.Release(67);
        Assert.False(a.Holding);
        Assert.Equal(-1, a.Next());
        a.Press(62);
        Assert.Equal(62, a.Next());                                    // from the start again
        Assert.Equal([100, 104, 112, 116], Held(ArpOrder.Up, 3, 100, 104).Notes());   // (nothing above 119)
    }

    [Fact]
    public void A_key_in_chord_mode_is_the_chord_chosen_on_it()
    {
        Assert.Equal([60], MidiChords.Of(null, 60));
        Assert.Equal([60, 64, 67], MidiChords.Of("Major", 60));
        Assert.Equal([57, 60, 64], MidiChords.Of("Minor", 57));
        Assert.Equal([62, 66, 69, 72], MidiChords.Of("Seventh", 62));
        Assert.Equal([48, 55, 60], MidiChords.Of("Power Chord", 48));
        Assert.Equal([115, 119], MidiChords.Of("Major", 115));          // (nothing above 119)
    }

    private static TrackerSong Song() => TrackerSong.FromJson("""
        { "Speed": 3, "Tempo": 150, "Channels": 4,
          "Instruments": [ { "Wave": "Sine", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100, "Release": 50 } ],
          "Patterns": [ [ "--- .. .. ..." ] ], "Order": [ 0 ] }
        """);

    [Fact]
    public void In_the_engine_it_steps_in_the_songs_time_and_on_its_rows_while_it_plays()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = Song();
        song.Patterns[0].Resize(32);
        var steps = new List<(int Note, int Row, int Frame)>();
        var frame = 0;
        e.ArpStepped += (n, r) => steps.Add((n, r, frame));
        e.SetArp(ArpOrder.Up, 1, 2);
        e.Step();
        // Stopped: at tempo 150 a tick a frame, speed 3, every 2 rows: a note every 6 frames, the first at once
        e.ArpPress(song, null, 1, [60, 64, 67]);
        for (frame = 1; frame <= 32; frame++) e.Step();
        Assert.Equal([60, 64, 67, 60, 64, 67], steps.Select(s => s.Note).Take(6));
        Assert.All(steps, s => Assert.Equal(-1, s.Row));
        Assert.Equal([6], steps.Zip(steps.Skip(1)).Select(p => p.Second.Frame - p.First.Frame).Distinct());
        e.ArpRelease([60, 64, 67]);
        e.Step();
        var count = steps.Count;
        for (var i = 0; i < 20; i++) e.Step();
        Assert.Equal(count, steps.Count);                              // let go: it stops
        // The song playing: on its rows, every second one
        steps.Clear();
        e.Play(song, null, 0, 0, patternOnly: true);
        for (var i = 0; i < 4; i++) e.Step();
        e.ArpPress(song, null, 1, [60, 67]);
        for (var i = 0; i < 40; i++) e.Step();
        Assert.True(steps.Count >= 6, $"{steps.Count} steps");
        Assert.All(steps.Skip(1), s => Assert.Equal(0, s.Row % 2));
        Assert.Equal([60, 67, 60, 67], steps.Select(s => s.Note).Take(4));
    }
}
