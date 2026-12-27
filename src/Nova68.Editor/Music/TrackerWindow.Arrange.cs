using System;
using Avalonia.Input;
using Avalonia.Interactivity;

namespace Nova68.Editor.Music;

// The tracker's DAW view: the Arrange page (F8). The song as clips on the channels' lanes (ArrangeView), and
// under them the clip chosen as a piano roll (PianoRollView). It is the same song as the pattern page's and
// has the same cursor (the place in the order list, the channel, the row): what is chosen or changed on one
// page is so on the other. The keyboard's keys are the pattern's own there too (the notes, Space, F5 – F7,
// Cmd+Z …), but the arrows go as the roll lies: Left and Right a row, Up and Down a channel.
public partial class TrackerWindow
{
    private void InitArrange()
    {
        Arrange.Muted = Pattern.Muted;
        Arrange.Chosen += (pos, channel, row) =>
        {
            bool moved = pos != _orderPos;
            if (moved) SelectOrder(pos);
            Pattern.SetCursor(Math.Min(row, _song.Patterns[Pattern.PatternIndex].Rows - 1), channel, 0);
            // While the song plays, a click on another place goes on playing from there
            if (moved && _playMode == PlayMode.Song) TryEngine(() => ChiptuneSynth.TrackPlay(Heard, _orderPos, Pattern.CursorRow, loop: true));
            KeepTypingFocus();
        };
        Arrange.Opened += (pos, channel) =>
        {
            if (pos != _orderPos) SelectOrder(pos);
            Pattern.SetCursor(Pattern.CursorRow, channel, 0);
            ShowInstrumentPage(false);
        };
        Arrange.MuteToggled += (channel, alone) => Pattern.ToggleMute(channel, alone);

        Roll.NoteLabel = KitLabel;
        Roll.IsKit = i => i >= 1 && i <= _song.Instruments.Count && _song.Instruments[i - 1].IsKit;
        Roll.BeforeEdit += () => PushUndo();
        Roll.Edited += SongChanged;
        Roll.NotePreview += (ch, note, instrument) => TryEngine(() => ChiptuneSynth.TrackPreview(_song, instrument, note, ch));
        Roll.NoteRelease += ChiptuneSynth.TrackPreviewRelease;
        Roll.RowChosen += row => Pattern.SetCursor(row, Pattern.CursorChannel, 0);
        Roll.KeyDown += (_, e) => HandKeyOn(e, down: true);
        Roll.KeyUp += (_, e) => HandKeyOn(e, down: false);

        Pattern.CursorMoved += () =>
        {
            if (!ArrangePage.IsVisible) return;
            RefreshArrange();
            Arrange.Show(_orderPos, Pattern.CursorRow);
            Arrange.ShowLane(Pattern.CursorChannel);
            Roll.Show(Pattern.CursorRow);
        };
        Pattern.MuteChanged += RefreshArrange;
    }

    // A key pressed in the piano roll: the pattern's, handed on. The roll's rows go across, so without Shift or
    // Cmd Left and Right are the pattern's Up and Down, and Up and Down the channel before and after.
    private void HandKeyOn(KeyEventArgs e, bool down)
    {
        if (e.Handled) return;
        var key = e.Key;
        var mods = e.KeyModifiers;
        if (mods == KeyModifiers.None)
        {
            switch (key)
            {
                case Key.Left: key = Key.Up; break;
                case Key.Right: key = Key.Down; break;
                case Key.Up: key = Key.Tab; mods = KeyModifiers.Shift; break;
                case Key.Down: key = Key.Tab; break;
            }
        }
        var handed = new KeyEventArgs { RoutedEvent = down ? KeyDownEvent : KeyUpEvent, Key = key, KeyModifiers = mods, PhysicalKey = e.PhysicalKey, KeySymbol = e.KeySymbol };
        Pattern.HandKey(handed, down);
        if (handed.Handled) e.Handled = true;
        if (down && e.Handled) Pattern.SetCursor(Pattern.CursorRow, Pattern.CursorChannel, 0);     // (the note's column: the keys play)
    }

    // The Arrange page shows the song and the cursor as they are now
    private void RefreshArrange()
    {
        if (!ArrangePage.IsVisible) return;
        Arrange.Song = Roll.Song = _song;
        Arrange.Position = Roll.Position = _orderPos;
        Arrange.Channel = Roll.Channel = Pattern.CursorChannel;
        Arrange.CursorRow = Roll.CursorRow = Pattern.CursorRow;
        Roll.Instrument = Pattern.Instrument;
        Roll.EditMode = Pattern.EditMode;
        Arrange.InvalidateVisual();
        Roll.InvalidateVisual();
    }

    // … and where the song plays
    private void ArrangePlayback()
    {
        if (!ArrangePage.IsVisible) return;
        bool playing = _playMode != PlayMode.None;
        int pos = _playMode == PlayMode.Song ? ChiptuneSynth.TrackPosition : _orderPos;
        int row = playing ? ChiptuneSynth.TrackRow : -1;
        Arrange.PlayPosition = playing ? pos : -1;
        Arrange.PlayRow = row;
        Roll.PlayRow = playing && pos == _orderPos ? row : -1;
        if (playing && FollowCheck.IsChecked == true && pos >= 0)
        {
            Arrange.Show(pos, row);
            if (Roll.PlayRow >= 0) Roll.Show(row);
        }
        Arrange.InvalidateVisual();
        Roll.InvalidateVisual();
    }

    private void ShowArrangePage()
    {
        ReleasePageNotes();
        PatternPage.IsVisible = false;
        InstrumentPage.IsVisible = false;
        ArrangePage.IsVisible = true;
        PatternTab.IsChecked = false;
        InstrumentTab.IsChecked = false;
        ArrangeTab.IsChecked = true;
        Pattern.SetCursor(Pattern.CursorRow, Pattern.CursorChannel, 0);
        RefreshArrange();
        ArrangePlayback();
        Arrange.Show(_orderPos, Pattern.CursorRow);
        Arrange.ShowLane(Pattern.CursorChannel);
        KeepTypingFocus();
    }

    private void ArrangeTab_OnClick(object? sender, RoutedEventArgs e) => ShowArrangePage();
}
