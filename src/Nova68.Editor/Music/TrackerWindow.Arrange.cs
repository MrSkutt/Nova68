using System;
using System.Collections.Generic;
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
        // Clips dragged to another place or channel (with Alt: copies), or taken out with the right button or Delete
        Arrange.ClipsDragged += drag => TakeClips(drag.Clips, drag.Places, drag.Channels, drag.Copy);
        Arrange.ClipsEmptied += clips =>
        {
            string was = _song.ToJson();
            int gone = Clips.EmptyAll(_song, clips);
            if (gone == 0)
            {
                SetStatus($"The song has its {Clips.MaxPatterns} patterns: no room for an empty one.");
                return;
            }
            KeepUndo(was);
            var (pos, channel) = clips[0];
            ClipsChanged(pos, channel, clips.Count == 1 ? $"Channel {channel + 1} plays nothing at place {pos:D2} (Undo gives the clip back)."
                : gone < clips.Count ? $"{gone} of the {clips.Count} clips taken out: the song has no room for more empty patterns."
                : $"{gone} clips taken out (Undo gives them back).");
        };
        Arrange.ClipsChosen += count =>
        {
            if (count > 0) Roll.ChooseNone();       // (Delete, Esc and Cmd+D are the clips' then)
            SetStatus(count == 0 ? "No clip chosen."
                : $"{(count == 1 ? "1 clip" : $"{count} clips")} chosen: a drag takes {(count == 1 ? "it" : "them")} along (Alt: a copy), Delete takes {(count == 1 ? "it" : "them")} out, {CmdKey}+D copies (Esc: none).");
        };

        Roll.NoteLabel = KitLabel;
        Roll.IsKit = i => i >= 1 && i <= _song.Instruments.Count && _song.Instruments[i - 1].IsKit;
        Roll.BeforeEdit += () => PushUndo();
        Roll.Edited += SongChanged;
        Roll.NotePreview += (ch, note, instrument) => TryEngine(() => ChiptuneSynth.TrackPreview(_song, instrument, note, ch));
        Roll.NoteRelease += ChiptuneSynth.TrackPreviewRelease;
        Roll.RowChosen += row => Pattern.SetCursor(row, Pattern.CursorChannel, 0);
        Roll.Said += SetStatus;
        Roll.NotesChosen += () => Arrange.Choose([]);
        Roll.LoopChanged += rows => SetLoop(rows is null ? null : (_orderPos, _orderPos), rows);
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
        // (the clips' or the notes' own: those chosen moved, copied, taken away)
        if (down && (Arrange.OwnKey(e.Key, e.KeyModifiers) || Roll.OwnKey(e.Key, e.KeyModifiers)))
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

    // ── Clips and notes: what is done with the ones chosen ───────────────────────────────────────────────

    private static readonly string CmdKey = OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl";

    // Clips taken, or copied, as many places and channels away. A new place at the song's end leaves the loop as it is
    private bool TakeClips(IReadOnlyList<(int Place, int Channel)> clips, int places, int channels, bool copy)
    {
        var loop = LoopNow;
        int had = _song.Order.Count;
        var (from, fromChannel) = clips[0];
        string was = _song.ToJson();
        if (Clips.Take(_song, clips, places, channels, copy) is not { } at)
        {
            SetStatus($"No room: a song has at most {Clips.MaxPatterns} patterns and {Clips.MaxPlaces} places.");
            return false;
        }
        KeepUndo(was);
        if (loop != null) _loopPlaces = _song.Order.Count;
        (places, channels) = Clips.Fit(_song, clips, places, channels);
        int to = from + places, toChannel = fromChannel + channels, pattern = _song.PatternAt(to, toChannel);
        string where = $"channel {toChannel + 1} at place {to:D2}";
        int made = _song.Order.Count - had;
        string longer = made == 0 ? "" : made == 1 ? $" The song has a new place, {had:D2}." : $" The song has {made} new places from {had:D2} on.";
        ClipsChanged(to, toChannel, (clips.Count > 1 ? $"{at.Count} clips {(copy ? "copied" : "moved")}, and chosen."
            : channels != 0 ? $"{(copy ? "A copy" : "The clip")} on {where}: a pattern of its own ({pattern:D2})."
            : copy ? $"Pattern {pattern:D2} on {where} too: the same pattern, so a change to one is a change to both (Alt+N: its own)."
            : $"The clip moved to place {to:D2}; channel {fromChannel + 1} plays nothing at place {from:D2}.") + longer);
        Arrange.Choose(clips.Count > 1 ? at : []);
        return true;
    }

    // Edit → Duplicate (Cmd+D): the clips chosen, or the notes chosen in the piano roll, copied to after themselves
    private void DuplicateChosen()
    {
        if (ArrangePage.IsVisible && Arrange.ChosenClips is { Length: > 0 } clips)
        {
            int first = clips[0].Place, after = clips[^1].Place + 1;
            if (TakeClips(clips, after - first, 0, copy: true))
                Arrange.Choose(Array.ConvertAll(clips, c => (c.Place + after - first, c.Channel)));     // (one too: done again it goes on)
        }
        else if (ArrangePage.IsVisible && Roll.ChosenRows.Length > 0) Roll.Duplicate();
        else SetStatus($"Choose the notes or the clips to copy first, on the Arrange page (F8): {CmdKey} and a drag round them.");
        KeepTypingFocus();
    }

    // Edit → Quantise the Notes (Cmd+U: the grid chosen last): the piano roll's notes chosen, or all of the clip's
    private int _grid = 2;

    private void QuantiseNotes(int grid)
    {
        _grid = grid;
        MarkGrid();
        if (ArrangePage.IsVisible) Roll.Quantise(grid);
        else SetStatus("Notes are quantised in the piano roll, on the Arrange page (F8).");
        KeepTypingFocus();
    }

    private void MarkGrid()
    {
        foreach (var item in MenuQuantise.Items)
            if (item is Avalonia.Controls.MenuItem { Tag: string tag } grid)
            {
                bool now = tag == _grid.ToString();
                grid.IsChecked = now;
                grid.InputGesture = now ? new KeyGesture(Key.U, OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control) : null;
            }
    }

    // Edit → Smooth the Curve Shown: the one shown alone under the piano roll
    private void SmoothCurve()
    {
        if (ArrangePage.IsVisible) Roll.Smooth();
        else SetStatus("The curves are under the piano roll, on the Arrange page (F8).");
        KeepTypingFocus();
    }

    // Edit → Remove the Patterns No Place Plays
    private void RemoveUnplayed()
    {
        var unplayed = Clips.Unplayed(_song);
        if (unplayed.Count == 0)
        {
            SetStatus("Every pattern of the song is played at some place.");
            return;
        }
        PushUndo();
        Clips.RemoveUnplayed(_song);
        RefreshOrderList();
        SelectOrder(_orderPos, keepRow: true);
        SongChanged();
        SetStatus($"{(unplayed.Count == 1 ? $"Pattern {unplayed[0]:D2}, which" : $"{unplayed.Count} patterns that")} no place played {(unplayed.Count == 1 ? "is" : "are")} gone, and those after numbered anew. The song sounds as it did (Undo gives {(unplayed.Count == 1 ? "it" : "them")} back).");
        KeepTypingFocus();
    }

    private void Duplicate_OnClick(object? sender, RoutedEventArgs e) => DuplicateChosen();
    private void Quantise_OnClick(object? sender, RoutedEventArgs e)
    {
        if (sender is Avalonia.Controls.MenuItem { Tag: string tag } && int.TryParse(tag, out int grid)) QuantiseNotes(grid);
    }
    private void SmoothCurve_OnClick(object? sender, RoutedEventArgs e) => SmoothCurve();
    private void RemoveUnplayed_OnClick(object? sender, RoutedEventArgs e) => RemoveUnplayed();

    // ── The loop: some places of the order list played round ─────────────────────────────────────────────
    //
    // A drag along the arrangement's ruler sets it (or Song → Loop the Place Chosen, Cmd+L: the place the cursor is
    // in, and again: none). PLAY SONG then plays those places round: the player is given them as a song of their own
    // (Clips.Places), so the places it tells of are counted from the loop's first (_playedFrom). A place put into the
    // order list or taken out of it ends the loop: its places would be others.
    // A drag along the piano roll's ruler sets a loop inside a place: some rows of it (_loopRows), beats or a bar. The
    // player is given those rows as a song of one place (Clips.Rows), and its rows are counted from the first of them
    // (_playedRow).

    private (int From, int To)? _loop;
    private int _loopPlaces;                    // the order list's length when the loop was set
    private int _playedFrom;                    // the place the song playing counts its places from
    private (int From, int To)? _loopRows;      // with a loop of one place: the rows of it played round, or all
    private int _playedRow;                     // the row the song playing counts its rows from

    private (int From, int To)? LoopNow
    {
        get
        {
            if (_loop is { } loop && (_loopPlaces != _song.Order.Count || loop.From >= _song.Order.Count)) _loop = null;
            return _loop;
        }
    }

    private (int From, int To)? LoopRowsNow =>
        LoopNow is { } loop && loop.From == loop.To && _loopRows is { } rows && rows.To < _song.Patterns[_song.Order[loop.From]].Rows ? rows : null;

    // The song as PLAY SONG plays it: the loop's places alone, or its rows, if there is a loop
    private TrackerSong HeardSong => LoopNow is not { } loop ? Heard
        : LoopRowsNow is { } rows ? Clips.Rows(Heard, loop.From, rows.From, rows.To) : Clips.Places(Heard, loop.From, loop.To);

    // The row that plays, as the pattern counts it (−1 until the player has started)
    private int RowNow => ChiptuneSynth.TrackRow is var row && row >= 0 ? row + _playedRow : row;

    // The place of the order list that plays (−1 until the player has started)
    private int PlayingPlace => ChiptuneSynth.TrackPosition is var place && place >= 0 ? place + _playedFrom : -1;

    // The song played from a place and a row: with a loop, from its first place if that place is outside it
    private bool PlaySongAt(int place, int row, bool countIn = false)
    {
        var loop = LoopNow;
        if (loop is { } l && (place < l.From || place > l.To)) (place, row) = (l.From, 0);
        int from = loop?.From ?? 0, first = LoopRowsNow?.From ?? 0;
        if (LoopRowsNow is { } rows) row = row >= rows.From && row <= rows.To ? row - rows.From : 0;
        if (!TryEngine(() => ChiptuneSynth.TrackPlay(HeardSong, place - from, row, loop: true, countIn))) return false;
        _playedFrom = from;
        _playedRow = first;
        return true;
    }

    private void SetLoop((int From, int To)? loop) => SetLoop(loop, null);

    private void SetLoop((int From, int To)? loop, (int From, int To)? rows)
    {
        int playing = _playMode == PlayMode.Song ? PlayingPlace : -1, row = Math.Max(0, RowNow);
        _loop = loop is { } l ? (Math.Clamp(l.From, 0, _song.Order.Count - 1), Math.Clamp(l.To, 0, _song.Order.Count - 1)) : null;
        _loopPlaces = _song.Order.Count;
        // (all the rows of the place: the place itself)
        _loopRows = _loop is { } one && rows is { } r && (r.From > 0 || r.To < _song.Patterns[_song.Order[one.From]].Rows - 1) ? r : null;
        MenuLoop.IsChecked = _loop != null;
        RefreshArrange();
        // While the song plays it goes on in the loop (from where it is, if that is inside it), or in the whole song
        if (_playMode == PlayMode.Song) PlaySongAt(playing >= 0 ? playing : _orderPos, playing >= 0 ? row : 0);
        SetStatus(_loop is not { } set ? "No loop: PLAY SONG plays the whole song."
            : _loopRows is { } some ? $"Loop: rows {some.From:D2} to {some.To:D2} of place {set.From:D2} are played round by PLAY SONG (F5). The right button on the ruler ends it."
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
        Arrange.LoopRows = LoopRowsNow;
        Arrange.Loop = LoopNow;
        Roll.Loop = LoopNow is { } loop && loop.From == _orderPos ? LoopRowsNow : null;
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
        int row = playing ? RowNow : -1;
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
