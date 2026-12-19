using Avalonia.Interactivity;

namespace Nova68.Editor.Music;

// Knob turns recorded (MIDI → Record Knob Turns as Effects): while the song plays the pattern shown in edit mode, the
// instrument page's cutoff, resonance and pulse width, turned by hand or from a controller, are written as effects at
// the row playing (Gxx, Hxx, Ixx), in the channels where the instrument sounds, and heard there at once (the ROM's
// player applies them as they are written: TrackerEngine.EffectNow). The instrument stays as it was: the effects last
// in a channel until its instrument changes, so a sweep holds over the notes after it. While a knob is being turned,
// what it recorded before on the rows the song comes to is written over (as a DAW's automation in touch mode), and
// the rows between two of its turns get the values between: the ROM's player glides from a row's G, H or I to the
// next row's, so the sweep is heard as smooth as it was turned.
public partial class TrackerWindow
{
    private bool _recordKnobs = true;
    private bool _knobsRecorded;            // the knobs show what was recorded, not the instrument: shown again at the stop
    private readonly Dictionary<string, Touch> _touches = [];

    // A knob being turned: its effect and parameter, the channels it writes in, the row it wrote last, and until when it
    // counts as turned
    private sealed record Touch(char Effect, int Param, List<int> Channels, int Row, DateTime Until);

    private static readonly TimeSpan TouchTime = TimeSpan.FromMilliseconds(750);
    public const int MostRowsFilled = 16;

    /// <summary>The effect a knob of the instrument page is recorded as, and its parameter for the value
    /// <paramref name="value"/> (the ROM's: Gxx 20 · 1000^(xx/255) Hz, Hxx xx/255 · 98 %, Ixx xx/255 of the wave).</summary>
    public static (char Effect, int Param)? EffectOfKnob(string key, double value) => key switch
    {
        "cutoff" => ('G', Math.Clamp((int)Math.Round(255 * Math.Log(Math.Max(value, 20) / 20) / Math.Log(1000)), 0, 255)),
        "resonance" => ('H', Math.Clamp((int)Math.Round(value / 98 * 255), 0, 255)),
        "width" => ('I', Math.Clamp((int)Math.Round(value / 100 * 255), 0, 255)),
        _ => null,
    };

    /// <summary>The rows between two turns of a knob (at <paramref name="fromRow"/> to <paramref name="fromParam"/>, at
    /// <paramref name="row"/> to <paramref name="param"/>) and the values between, as a straight line: none if the song
    /// went round between them or they are more than <see cref="MostRowsFilled"/> rows apart.</summary>
    public static IEnumerable<(int Row, int Param)> Between(int fromRow, int fromParam, int row, int param)
    {
        if (fromRow >= row - 1 || row - fromRow > MostRowsFilled) yield break;
        for (var r = fromRow + 1; r < row; r++)
            yield return (r, fromParam + (int)Math.Round((param - fromParam) * (double)(r - fromRow) / (row - fromRow)));
    }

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
        // The rows since its last turn: the values between
        if (_touches.TryGetValue(key, out var was) && DateTime.UtcNow <= was.Until)
            foreach (var (r, between) in Between(was.Row, was.Param, row, param))
                foreach (var c in written) Pattern.WriteEffect(r, c, effect, between, undo: false);
        _touches[key] = new Touch(effect, param, written, row, DateTime.UtcNow + TouchTime);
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
        if (_touches.Count == 0 || Pattern.PlayRow < 0) return;
        foreach (var (key, t) in _touches.ToList())
        {
            if (DateTime.UtcNow > t.Until || !Pattern.EditMode)
            {
                _touches.Remove(key);
                continue;
            }
            for (var row = Pattern.PlayRow; row <= Pattern.PlayRow + 1; row++)
                foreach (var c in t.Channels)
                    if (Pattern.ParamOf(row, c, t.Effect) is { } p && p != t.Param)
                    {
                        Pattern.WriteEffect(row, c, t.Effect, t.Param, undo: false);
                        if (row == Pattern.PlayRow) TryEngine(() => ChiptuneSynth.TrackEffectNow(c, t.Effect, t.Param));
                    }
        }
    }

    // The song stopped (or Edit off): the knobs show the instrument again
    private void EndKnobRecording()
    {
        _touches.Clear();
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
