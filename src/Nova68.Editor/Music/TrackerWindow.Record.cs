using Avalonia.Interactivity;

namespace Nova68.Editor.Music;

// Knob turns recorded (MIDI → Record Knob Turns as Effects): while the song plays the pattern shown in edit mode, the
// instrument page's cutoff, resonance and pulse width, turned by hand or from a controller, are written as effects at
// the row playing (Gxx, Hxx, Ixx), in the channels where the instrument sounds, and heard there at once (the ROM's
// player applies them as they are written: TrackerEngine.EffectNow). The instrument stays as it was: the effects last
// in a channel until its instrument changes, so a sweep holds over the notes after it. While a knob is being turned,
// what it recorded before on the rows the song comes to is written over (as a DAW's automation in touch mode).
public partial class TrackerWindow
{
    private bool _recordKnobs = true;
    private bool _knobsRecorded;            // the knobs show what was recorded, not the instrument: shown again at the stop
    private Touch? _touch;

    // A knob being turned: its effect and parameter, the channels it writes in, and until when it counts as turned
    private sealed record Touch(string Key, char Effect, int Param, List<int> Channels, DateTime Until);

    private static readonly TimeSpan TouchTime = TimeSpan.FromMilliseconds(400);

    /// <summary>The effect a knob of the instrument page is recorded as, and its parameter for the value
    /// <paramref name="value"/> (the ROM's: Gxx 20 · 1000^(xx/255) Hz, Hxx xx/255 · 98 %, Ixx xx/255 of the wave).</summary>
    public static (char Effect, int Param)? EffectOfKnob(string key, double value) => key switch
    {
        "cutoff" => ('G', Math.Clamp((int)Math.Round(255 * Math.Log(Math.Max(value, 20) / 20) / Math.Log(1000)), 0, 255)),
        "resonance" => ('H', Math.Clamp((int)Math.Round(value / 98 * 255), 0, 255)),
        "width" => ('I', Math.Clamp((int)Math.Round(value / 100 * 255), 0, 255)),
        _ => null,
    };

    // A knob turned: recorded (true), or not (false: it changes the instrument)
    private bool RecordKnob(string key, string label, double value)
    {
        if (!_recordKnobs || !Pattern.EditMode || Pattern.PlayRow < 0 || CurrentInstrument is not { } inst
            || EffectOfKnob(key, value) is not var (effect, param))
            return false;
        if (effect is 'G' or 'H' && inst.Filter is "Off")
            return false;                                       // (the filter off: an effect would turn one on)
        var row = Pattern.PlayRow;
        var channels = Pattern.ChannelsSounding(row, Pattern.Instrument);
        _knobsRecorded = true;
        if (channels.Count == 0)
        {
            SetStatus($"{label}: instrument {Pattern.Instrument:X2} does not sound at row {row:X2}, nothing written " +
                      "(Edit off, or the song stopped, to change the instrument itself)");
            return true;
        }
        PushUndo("rec:" + key);
        var written = channels.Where(c => Pattern.WriteEffect(row, c, effect, param, undo: false)).ToList();
        foreach (var c in written) TryEngine(() => ChiptuneSynth.TrackEffectNow(c, effect, param));
        _touch = new Touch(key, effect, param, written, DateTime.UtcNow + TouchTime);
        var where = string.Join(", ", written.Select(c => c + 1));
        var busy = channels.Count - written.Count;
        SetStatus((written.Count > 0 ? $"{label}: {effect}{param:X2} at row {row:X2}, channel {where}" : $"{label}: not written")
                  + (busy > 0 ? $" ({busy} with two other effects there)" : ""));
        return true;
    }

    // While a knob is being turned: what it recorded before on the row playing and the next is written over, so that
    // the song does not go back to it (the next row before the player reads it)
    private void KeepTouch()
    {
        if (_touch is not { } t || Pattern.PlayRow < 0) return;
        if (DateTime.UtcNow > t.Until || !Pattern.EditMode)
        {
            _touch = null;
            return;
        }
        for (var row = Pattern.PlayRow; row <= Pattern.PlayRow + 1; row++)
            foreach (var c in t.Channels)
                if (Pattern.ParamOf(row, c, t.Effect) is { } p && p != t.Param)
                {
                    Pattern.WriteEffect(row, c, t.Effect, t.Param, undo: false);
                    if (row == Pattern.PlayRow) TryEngine(() => ChiptuneSynth.TrackEffectNow(c, t.Effect, t.Param));
                }
    }

    // The song stopped (or Edit off): the knobs show the instrument again
    private void EndKnobRecording()
    {
        _touch = null;
        if (!_knobsRecorded) return;
        _knobsRecorded = false;
        RefreshInstrumentPanel();
    }

    private void MenuMidiRecordKnobs_OnClick(object? sender, RoutedEventArgs e)
    {
        _recordKnobs = !_recordKnobs;
        MenuMidiRecordKnobs.IsChecked = _recordKnobs;
        SaveMidiSettings();
        SetStatus(_recordKnobs
            ? "In edit mode while the song plays, cutoff, resonance and pulse width turned are written as effects (G, H, I)"
            : "Knobs turned change the instrument, the song playing or not");
    }
}
