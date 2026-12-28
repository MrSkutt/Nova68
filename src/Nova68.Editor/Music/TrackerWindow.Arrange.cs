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
            if (moved && _playMode == PlayMode.Song) PlaySongAt(_orderPos, Pattern.CursorRow);
            KeepTypingFocus();
        };
        Arrange.Opened += (pos, channel) =>
        {
            if (pos != _orderPos) SelectOrder(pos);
            Pattern.SetCursor(Pattern.CursorRow, channel, 0);
            ShowInstrumentPage(false);
        };
        Arrange.MuteToggled += (channel, alone) => Pattern.ToggleMute(channel, alone);
        Arrange.LoopChanged += SetLoop;
        // A clip dragged to another place or channel (with Alt: a copy), or taken out with the right button
        Arrange.ClipDragged += (from, fromChannel, to, toChannel, copy) =>
        {
            if (!Clips.Room(_song))
            {
                SetStatus($"The song has its {Clips.MaxPatterns} patterns: no room for the clip's.");
                return;
            }
            PushUndo();
            if (copy) Clips.Copy(_song, from, fromChannel, to, toChannel);
            else Clips.Move(_song, from, fromChannel, to, toChannel);
            int p = _song.PatternAt(to, toChannel);
            string where = $"channel {toChannel + 1} at place {to:D2}";
            ClipsChanged(to, toChannel,
                fromChannel != toChannel ? $"{(copy ? "A copy" : "The clip")} on {where}: a pattern of its own ({p:D2})."
                : copy ? $"Pattern {p:D2} on {where} too: the same pattern, so a change to one is a change to both (Alt+N: its own)."
                : $"The clip moved to place {to:D2}; channel {fromChannel + 1} plays nothing at place {from:D2}.");
        };
        Arrange.ClipEmptied += (pos, channel) =>
        {
            if (!Clips.Room(_song))
            {
                SetStatus($"The song has its {Clips.MaxPatterns} patterns: no room for an empty one.");
                return;
            }
            PushUndo();
            Clips.Empty(_song, pos, channel);
            ClipsChanged(pos, channel, $"Channel {channel + 1} plays nothing at place {pos:D2} (Undo gives the clip back).");
        };

        Roll.NoteLabel = KitLabel;
        Roll.IsKit = i => i >= 1 && i <= _song.Instruments.Count && _song.Instruments[i - 1].IsKit;
        Roll.BeforeEdit += () => PushUndo();
        Roll.Edited += SongChanged;
        Roll.NotePreview += (ch, note, instrument) => TryEngine(() => ChiptuneSynth.TrackPreview(_song, instrument, note, ch));
        Roll.NoteRelease += ChiptuneSynth.TrackPreviewRelease;
        Roll.RowChosen += row => Pattern.SetCursor(row, Pattern.CursorChannel, 0);
        Roll.Said += SetStatus;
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
    // Cmd Left and Right are the pattern's Up and Down, and Up and Down the channel before and after. With notes
    // chosen in the roll some keys are its own first (PianoRollView.OwnKey): the arrows move them, Delete takes
    // them away, Esc lets them go, Cmd+C, Cmd+X and Cmd+V copy, cut and put them, Cmd+A chooses all the clip's.
    private void HandKeyOn(KeyEventArgs e, bool down)
    {
        if (e.Handled) return;
        if (down && Roll.OwnKey(e.Key, e.KeyModifiers))     // (the roll's own: its chosen notes moved, copied, taken away)
        {
            e.Handled = true;
            return;
        }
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

    // ── The loop: some places of the order list played round ─────────────────────────────────────────────
    //
    // A drag along the arrangement's ruler sets it (or Song → Loop the Place Chosen, Cmd+L: the place the cursor is
    // in, and again: none). PLAY SONG then plays those places round: the player is given them as a song of their own
    // (Clips.Places), so the places it tells of are counted from the loop's first (_playedFrom). A place put into the
    // order list or taken out of it ends the loop: its places would be others.

    private (int From, int To)? _loop;
    private int _loopPlaces;                    // the order list's length when the loop was set
    private int _playedFrom;                    // the place the song playing counts its places from

    private (int From, int To)? LoopNow
    {
        get
        {
            if (_loop is { } loop && (_loopPlaces != _song.Order.Count || loop.From >= _song.Order.Count)) _loop = null;
            return _loop;
        }
    }

    // The song as PLAY SONG plays it: the loop's places alone, if there is a loop
    private TrackerSong HeardSong => LoopNow is { } loop ? Clips.Places(Heard, loop.From, loop.To) : Heard;

    // The place of the order list that plays (−1 until the player has started)
    private int PlayingPlace => ChiptuneSynth.TrackPosition is var place && place >= 0 ? place + _playedFrom : -1;

    // The song played from a place and a row: with a loop, from its first place if that place is outside it
    private bool PlaySongAt(int place, int row, bool countIn = false)
    {
        var loop = LoopNow;
        if (loop is { } l && (place < l.From || place > l.To)) (place, row) = (l.From, 0);
        int from = loop?.From ?? 0;
        if (!TryEngine(() => ChiptuneSynth.TrackPlay(HeardSong, place - from, row, loop: true, countIn))) return false;
        _playedFrom = from;
        return true;
    }

    private void SetLoop((int From, int To)? loop)
    {
        int playing = _playMode == PlayMode.Song ? PlayingPlace : -1;
        _loop = loop is { } l ? (Math.Clamp(l.From, 0, _song.Order.Count - 1), Math.Clamp(l.To, 0, _song.Order.Count - 1)) : null;
        _loopPlaces = _song.Order.Count;
        MenuLoop.IsChecked = _loop != null;
        RefreshArrange();
        // While the song plays it goes on in the loop (from where it is, if that is inside it), or in the whole song
        if (_playMode == PlayMode.Song) PlaySongAt(playing >= 0 ? playing : _orderPos, playing >= 0 ? Math.Max(0, ChiptuneSynth.TrackRow) : 0);
        SetStatus(_loop is not { } set ? "No loop: PLAY SONG plays the whole song."
            : (set.From == set.To ? $"Loop: place {set.From:D2} is" : $"Loop: places {set.From:D2} to {set.To:D2} are")
              + " played round by PLAY SONG (F5). The right button on the arrangement's ruler ends it.");
        KeepTypingFocus();
    }

    // Song → Loop the Place Chosen (Cmd+L): the place the cursor is in played round, or with a loop set: none
    private void ToggleLoop() => SetLoop(LoopNow == null ? (_orderPos, _orderPos) : null);
    private void MenuLoop_OnClick(object? sender, RoutedEventArgs e) => ToggleLoop();

    // Edit → Split the Place (Cmd+E): the place of the order list is two from the cursor's row on, for every
    // channel; the cursor is then on the second part's first row, where it was in the song
    private void SplitPlace()
    {
        int pos = _orderPos, row = Pattern.CursorRow, rows = _song.Patterns[_song.Order[pos]].Rows;
        if (row <= 0 || row >= rows)
        {
            SetStatus("A place is split at the cursor's row, which is then the second part's first: put the cursor on another row than the first.");
            return;
        }
        if (_song.Patterns.Count + 2 > Clips.MaxPatterns || _song.Order.Count >= Clips.MaxPlaces)
        {
            SetStatus($"No room to split the place: a song has at most {Clips.MaxPatterns} patterns and {Clips.MaxPlaces} places.");
            return;
        }
        PushUndo();
        Clips.Split(_song, pos, row);
        RefreshOrderList();
        SelectOrder(pos + 1);
        SongChanged();
        SetStatus($"Place {pos:D2} split at row {row:D2}: its first {row} rows are pattern {_song.Order[pos]:D2}, the {rows - row} after them pattern {_song.Order[pos + 1]:D2} at the new place {pos + 1:D2}. The song sounds as it did.");
        KeepTypingFocus();
    }

    // Edit → Join the Place with the Next (Cmd+J): the two are one place, a pattern with the rows of both
    private void JoinPlaces()
    {
        int pos = _orderPos;
        if (pos + 1 >= _song.Order.Count)
        {
            SetStatus("The last place has no place after it to join.");
            return;
        }
        int rows = _song.Patterns[_song.Order[pos]].Rows, next = _song.Patterns[_song.Order[pos + 1]].Rows;
        if (rows + next > TrackerSong.MaxRows)
        {
            SetStatus($"Places {pos:D2} and {pos + 1:D2} have {rows + next} rows together: a pattern holds at most {TrackerSong.MaxRows}.");
            return;
        }
        if (_song.Patterns.Count >= Clips.MaxPatterns)
        {
            SetStatus($"The song has its {Clips.MaxPatterns} patterns: no room for the joined one.");
            return;
        }
        PushUndo();
        Clips.Join(_song, pos);
        RefreshOrderList();
        SelectOrder(pos, keepRow: true);
        SongChanged();
        SetStatus($"Places {pos:D2} and {pos + 1:D2} joined: pattern {_song.Order[pos]:D2}, {rows + next} rows. The song sounds as it did.");
        KeepTypingFocus();
    }

    private void SplitPlace_OnClick(object? sender, RoutedEventArgs e) => SplitPlace();
    private void JoinPlaces_OnClick(object? sender, RoutedEventArgs e) => JoinPlaces();

    // The arrangement's clips changed: the order list, the pattern and what plays follow, the cursor on the clip
    private void ClipsChanged(int position, int channel, string status)
    {
        RefreshOrderList();
        SelectOrder(position, keepRow: true);
        Pattern.SetCursor(Pattern.CursorRow, channel, 0);
        SongChanged();
        SetStatus(status);
        KeepTypingFocus();
    }

    // The Arrange page shows the song and the cursor as they are now
    private void RefreshArrange()
    {
        if (!ArrangePage.IsVisible) return;
        Arrange.Song = Roll.Song = _song;
        Arrange.Position = Roll.Position = _orderPos;
        Arrange.Channel = Roll.Channel = Pattern.CursorChannel;
        Arrange.CursorRow = Roll.CursorRow = Pattern.CursorRow;
        Arrange.Loop = LoopNow;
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
        int pos = _playMode == PlayMode.Song ? PlayingPlace : _orderPos;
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
