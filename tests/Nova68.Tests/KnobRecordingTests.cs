using Nova68.Core;
using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>Knobs turned while the tracker records: written as effects, and heard at once through the ROM's player.</summary>
[Collection(nameof(CpuCollection))]
public class KnobRecordingTests
{
    [Fact]
    public void A_knob_is_written_as_the_effect_the_ROM_reads_back_as_its_value()
    {
        Assert.Equal(('G', 0), TrackerWindow.EffectOfKnob("cutoff", 20));
        Assert.Equal(('G', 128), TrackerWindow.EffectOfKnob("cutoff", 640));      // 20 · 1000^(128/255) = 640 Hz
        Assert.Equal(('G', 251), TrackerWindow.EffectOfKnob("cutoff", 18000));    // (the table's 18 000 Hz)
        Assert.Equal(('H', 255), TrackerWindow.EffectOfKnob("resonance", 98));
        Assert.Equal(('H', 255), TrackerWindow.EffectOfKnob("resonance", 100));
        Assert.Equal(('I', 128), TrackerWindow.EffectOfKnob("width", 50));
        Assert.Null(TrackerWindow.EffectOfKnob("attack", 5));
    }

    [Fact]
    public void The_rows_between_two_turns_get_the_values_between()
    {
        Assert.Equal([(5, 0x50), (6, 0x60), (7, 0x70)], TrackerWindow.Between(4, 0x40, 8, 0x80));
        Assert.Equal([(3, 0x60)], TrackerWindow.Between(2, 0x80, 4, 0x40));       // down too
        Assert.Empty(TrackerWindow.Between(4, 0x40, 5, 0x80));                   // the next row: none between
        Assert.Empty(TrackerWindow.Between(60, 0x40, 2, 0x80));                  // round the pattern since
        Assert.Empty(TrackerWindow.Between(0, 0x40, TrackerWindow.MostRowsFilled + 1, 0x80));
    }

    // Speed 6 at tempo 150: a tick a frame, a row six frames. Row 0 sets the cutoff (G10), row 1 has a vibrato
    private static TrackerSong Song()
    {
        var song = TrackerSong.FromJson("""
            { "Speed": 6, "Tempo": 150, "Channels": 4,
              "Instruments": [ { "Wave": "Saw", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100, "Filter": "Low", "Cutoff": 1000 } ],
              "Patterns": [ [ "C-4 01 .. G10", "--- .. .. 444" ] ],
              "Order": [ 0 ] }
            """);
        song.Patterns[0].Resize(16);
        return song;
    }

    private static double Hz(TrackerEngineProbe e, int voice) => e.Reg(voice, Audio.VCutoff) / 65536.0;

    // A channel's effect of the row as the player keeps it (rom/music.s: MUS_CH, CH_SIZE, CH_EFFECT, CH_PARAM)
    private static (char, int) RowEffect(TrackerEngineProbe e, int channel)
    {
        var field = typeof(TrackerEngine).GetField("_machine", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance)!;
        var bus = ((Machine)field.GetValue(e.Engine)!).Bus;
        var at = 0x1100u + (uint)channel * 128;
        return ((char)bus.Read8(at + 114), bus.Read8(at + 115));
    }

    [Fact]
    public void An_effect_given_now_is_heard_at_the_next_tick_over_the_patterns_and_the_rows_own_goes_on()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        e.Play(Song(), null, 0, 0, patternOnly: true);
        for (var i = 0; i < 40 && e.Where().Row < 1; i++) e.Step();
        e.Step();
        Assert.Equal(20 * Math.Pow(1000, 16 / 255.0), Hz(probe, 0), 0);       // G10, from row 0
        Assert.Equal(('4', 0x44), RowEffect(probe, 0));
        e.EffectNow(0, 'G', 0xC0);
        e.EffectNow(2, 'G', 0xC0);                                              // two channels: each its own
        e.Step();
        Assert.Equal(20 * Math.Pow(1000, 0xC0 / 255.0), Hz(probe, 0), 0);     // as a knob turned while it records
        Assert.Equal(('4', 0x44), RowEffect(probe, 0));                         // the row's vibrato goes on
        var row = e.Where().Row;
        for (var i = 0; i < 8; i++) e.Step();
        Assert.Equal(20 * Math.Pow(1000, 0xC0 / 255.0), Hz(probe, 0), 0);     // and the cutoff stays
        Assert.True(e.Where().Row > row);                                       // the song on
    }

    [Fact]
    public void The_second_effect_column_does_its_row_part_too()
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = TrackerSong.FromJson("""
            { "Speed": 6, "Tempo": 150, "Channels": 4,
              "Instruments": [ { "Wave": "Saw", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100, "Filter": "Low", "Cutoff": 1000 } ],
              "Patterns": [ [ "C-4 01 .. 444 GC0", "--- .. .. H80 I40" ] ],
              "Order": [ 0 ] }
            """);
        song.Patterns[0].Resize(16);
        Assert.Equal('G', song.Patterns[0][0, 0].Effect2);
        e.Play(song, null, 0, 0, patternOnly: true);
        for (var i = 0; i < 40 && e.Where().Row < 0; i++) e.Step();
        e.Step();                                                               // (row 0's ticks)
        Assert.Equal(20 * Math.Pow(1000, 0xC0 / 255.0), Hz(probe, 0), 0);     // G in the second column
        Assert.Equal(('4', 0x44), RowEffect(probe, 0));                         // the first's ticks: its vibrato
        for (var i = 0; i < 40 && e.Where().Row < 2; i++) e.Step();
        Assert.Equal(0x40 / 255.0 * 100, probe.Reg(0, Audio.VPulseWidth) / 65536.0, 1);   // both columns at row 1
        Assert.Equal(0x80 / 255.0 * 98, probe.Reg(0, Audio.VResonance) / 65536.0, 1);
    }

    // The cut-offs heard frame by frame (a tick a frame) as a pattern of two rows' G plays from its start
    private static List<double> Cutoffs(params string[] rows)
    {
        using var probe = new TrackerEngineProbe();
        var e = probe.Engine;
        var song = TrackerSong.FromJson($$"""
            { "Speed": 6, "Tempo": 150, "Channels": 4,
              "Instruments": [ { "Wave": "Saw", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100, "Filter": "Low", "Cutoff": 1000 } ],
              "Patterns": [ [ {{string.Join(", ", rows.Select(r => $"\"{r}\""))}} ] ],
              "Order": [ 0 ] }
            """);
        song.Patterns[0].Resize(16);
        e.Play(song, null, 0, 0, patternOnly: true);
        var heard = new List<double>();
        for (var i = 0; i < 24; i++)
        {
            e.Step();
            if (e.Where().Row >= 0) heard.Add(Math.Round(Hz(probe, 0)));
        }
        return heard;
    }

    private static double G(int param) => Math.Round(20 * Math.Pow(1000, param / 255.0));

    [Fact]
    public void A_G_H_or_I_with_the_same_on_the_next_row_glides_to_it_over_its_row()
    {
        var heard = Cutoffs("C-4 01 .. G40", "--- .. .. G80");
        Assert.Equal(G(0x40), heard[0]);
        var glide = heard.TakeWhile(hz => hz < G(0x80)).ToList();
        Assert.Equal(6, glide.Count);                                           // the row's six ticks …
        Assert.True(glide.Zip(glide.Skip(1)).All(p => p.Second > p.First));    // … rising
        Assert.Contains(G(0x40 + 0x40 * 3 / 6), glide);                         // half way at its fourth
        Assert.All(heard.Skip(6), hz => Assert.Equal(G(0x80), hz));              // the next row's, and held

        var steps = Cutoffs("C-4 01 .. G40", "--- .. .. ...", "--- .. .. G80");  // a row between: it steps
        Assert.Equal([G(0x40), G(0x80)], steps.Distinct());
    }
}
