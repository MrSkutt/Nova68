using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>The tracker's DAW view reads a channel's column as notes with lengths, and changes it so: the pattern
/// stays what the song is.</summary>
public class ClipNotesTests
{
    private static TrackerPattern Column(params string[] cells)
    {
        var p = new TrackerPattern(cells.Length);
        for (var r = 0; r < cells.Length; r++) p[r, 0] = TrackerCell.Parse(cells[r]);
        return p;
    }

    /// <summary>The column's cells as the pattern shows them, an empty one as "-".</summary>
    private static string[] Cells(TrackerPattern p) =>
        [.. Enumerable.Range(0, p.Rows).Select(r => p[r, 0].IsEmpty ? "-" : p[r, 0].ToString())];

    [Fact]
    public void A_columns_notes_each_last_to_the_next_note_a_note_off_or_the_patterns_end()
    {
        var p = Column("C-4 01", "---", "E-4 01", "---", "===", "---", "G-4 02 20 ...", "---");
        Assert.Equal(
        [
            new RollNote(0, 2, 60, 1, TrackerCell.NoVolume, false),      // cut by the next note
            new RollNote(2, 2, 64, 1, TrackerCell.NoVolume, true),       // ended by the note-off
            new RollNote(6, 2, 67, 2, 0x20, false),                      // to the pattern's end
        ], ClipNotes.Of(p, 0));
        Assert.Equal(64, ClipNotes.At(p, 0, 3)!.Value.Note);
        Assert.Null(ClipNotes.At(p, 0, 4));                             // (after the note-off: nothing sounds)
        Assert.Null(ClipNotes.At(p, 0, 5));
        Assert.Empty(ClipNotes.Of(p, 1));                               // another channel's column
    }

    [Fact]
    public void A_note_put_has_its_length_as_a_note_off_unless_it_reaches_the_next_note()
    {
        var p = Column("---", "---", "---", "---", "G-4 02", "---", "---", "---");
        ClipNotes.Put(p, 0, 1, 60, 3, 2);
        Assert.Equal(["-", "C-4 03 .. ...", "-", "=== .. .. ...", "G-4 02 .. ...", "-", "-", "-"], Cells(p));
        ClipNotes.SetLength(p, 0, 1, 3);                                // up to the next note: no note-off is needed
        Assert.Equal(["-", "C-4 03 .. ...", "-", "-", "G-4 02 .. ...", "-", "-", "-"], Cells(p));
        ClipNotes.SetLength(p, 0, 1, 1);
        Assert.Equal(["-", "C-4 03 .. ...", "=== .. .. ...", "-", "G-4 02 .. ...", "-", "-", "-"], Cells(p));
        ClipNotes.SetLength(p, 0, 4, 2);
        ClipNotes.SetLength(p, 0, 4, ClipNotes.Open);                   // to the pattern's end: its note-off taken away
        Assert.Equal(["-", "C-4 03 .. ...", "=== .. .. ...", "-", "G-4 02 .. ...", "-", "-", "-"], Cells(p));
        ClipNotes.Put(p, 0, 4, 62, 5, 1);                               // a note where one is: in its place
        Assert.Equal(["-", "C-4 03 .. ...", "=== .. .. ...", "-", "D-4 05 .. ...", "=== .. .. ...", "-", "-"], Cells(p));
    }

    [Fact]
    public void A_notes_effects_and_a_rows_effect_under_a_note_off_are_kept()
    {
        var p = Column("C-4 01 .. 401", "---", "=== .. .. A04", "---");
        ClipNotes.SetLength(p, 0, 0, 3);
        Assert.Equal(["C-4 01 .. 401", "-", "--- .. .. A04", "=== .. .. ..."], Cells(p));
        ClipNotes.Put(p, 0, 0, 72, 2, ClipNotes.Open);
        Assert.Equal(["C-5 02 .. 401", "-", "--- .. .. A04", "-"], Cells(p));
    }

    [Fact]
    public void A_note_taken_away_takes_its_note_off_and_one_that_sounded_into_it_still_ends_there()
    {
        var p = Column("C-4 01", "---", "E-4 01 30 ...", "---", "===", "---");
        ClipNotes.Erase(p, 0, 2);
        Assert.Equal(["C-4 01 .. ...", "-", "=== .. .. ...", "-", "-", "-"], Cells(p));
        Assert.Equal([new RollNote(0, 2, 60, 1, TrackerCell.NoVolume, true)], ClipNotes.Of(p, 0));
        ClipNotes.Erase(p, 0, 0);
        Assert.All(Cells(p), c => Assert.Equal("-", c));
        ClipNotes.Erase(p, 0, 3);                                       // (no note there: nothing)
        Assert.All(Cells(p), c => Assert.Equal("-", c));
    }

    [Fact]
    public void A_note_is_moved_to_another_row_and_pitch_with_its_instrument_volume_and_length()
    {
        var p = Column("---", "C-4 03 20 ...", "---", "===", "---", "---", "---", "---");
        Assert.True(ClipNotes.Move(p, 0, 1, 4, 62));
        Assert.Equal(["-", "-", "-", "-", "D-4 03 20 ...", "-", "=== .. .. ...", "-"], Cells(p));
        Assert.True(ClipNotes.Move(p, 0, 4, 4, 65));                    // another pitch only
        Assert.Equal("F-4 03 20 ...", p[4, 0].ToString());
        Assert.True(ClipNotes.Move(p, 0, 4, 6, 200));                   // (kept within the keys there are)
        Assert.Equal(["-", "-", "-", "-", "-", "-", "B-8 03 20 ...", "-"], Cells(p));
        Assert.False(ClipNotes.Move(p, 0, 6, 8, 60));                   // outside the pattern
        Assert.False(ClipNotes.Move(p, 0, 2, 3, 60));                   // no note there
        Assert.Equal("B-8 03 20 ...", p[6, 0].ToString());
    }

    [Fact]
    public void A_note_that_lasted_to_the_next_note_still_does_where_it_is_moved()
    {
        var p = Column("C-4 01", "---", "---", "---", "G-4 01", "---");
        Assert.True(ClipNotes.Move(p, 0, 0, 2, 60));                    // no note-off is written: it still reaches G-4
        Assert.Equal(["-", "-", "C-4 01 .. ...", "-", "G-4 01 .. ...", "-"], Cells(p));
    }

    [Fact]
    public void A_kits_hit_is_put_moved_and_taken_away_as_a_cell_alone_with_no_note_off_written()
    {
        var p = Column("C-2 03", "---", "---", "---", "C-2 03", "---", "===", "---");
        ClipNotes.Put(p, 0, 2, 38, 3, 0);
        Assert.Equal(["C-2 03 .. ...", "-", "D-2 03 .. ...", "-", "C-2 03 .. ...", "-", "=== .. .. ...", "-"], Cells(p));
        Assert.True(ClipNotes.Move(p, 0, 2, 3, 40, oneShot: true));
        Assert.Equal(["C-2 03 .. ...", "-", "-", "E-2 03 .. ...", "C-2 03 .. ...", "-", "=== .. .. ...", "-"], Cells(p));
        ClipNotes.Erase(p, 0, 4, oneShot: true);                        // (the === after it is not the hit's: it stays)
        Assert.Equal(["C-2 03 .. ...", "-", "-", "E-2 03 .. ...", "-", "-", "=== .. .. ...", "-"], Cells(p));
    }

    [Fact]
    public void A_drag_is_made_from_the_column_as_it_was_so_a_note_dragged_across_another_leaves_it()
    {
        var p = Column("C-4 01", "===", "---", "E-4 02 30 A04", "---", "===", "---", "---");
        var was = ClipNotes.Column(p, 0);
        foreach (var to in new[] { 2, 3, 4, 6 })                        // dragged row by row across the E-4
        {
            ClipNotes.Restore(p, 0, was);
            Assert.True(ClipNotes.Move(p, 0, 0, to, 60));
        }
        Assert.Equal(["-", "-", "-", "E-4 02 30 A04", "-", "=== .. .. ...", "C-4 01 .. ...", "=== .. .. ..."], Cells(p));
        ClipNotes.Restore(p, 0, was);                                   // dragged back: as it was
        Assert.Equal(["C-4 01 .. ...", "=== .. .. ...", "-", "E-4 02 30 A04", "-", "=== .. .. ...", "-", "-"], Cells(p));
    }

    private static string Curve(TrackerPattern p, AutoKind kind, int rows = int.MaxValue) =>
        string.Join(" ", ClipAutomation.Points(p, 0, rows, kind).Select(a => $"{a.Row}:{a.Value}{(a.Glides ? "/" : "-")}{a.Until}"));

    [Fact]
    public void A_cut_off_turned_row_by_row_is_a_curve_and_a_value_alone_lasts_to_the_next_or_the_end()
    {
        // G on rows 0, 1 and 2: the player glides from each to the next row's. The last of them lasts to the next
        // G, at row 6 (the H between is another value's), and that one to the clip's end
        var p = Column("C-4 01 .. G10", "--- .. .. G20", "--- .. .. G30", "--- .. .. H80", "---", "---", "--- .. .. G08", "---");
        Assert.Equal("0:16/1 1:32/2 2:48-6 6:8-8", Curve(p, AutoKind.Cutoff));
        Assert.Equal("3:128-8", Curve(p, AutoKind.Resonance));
        Assert.Equal("", Curve(p, AutoKind.Width));
        Assert.Equal("0:16/1 1:32/2 2:48-4", Curve(p, AutoKind.Cutoff, rows: 4));        // (a clip of the first four rows)
        Assert.True(ClipAutomation.Has(p, 0, 8, AutoKind.Cutoff));
        Assert.False(ClipAutomation.Has(p, 0, 8, AutoKind.Pan));
        Assert.False(ClipAutomation.Has(p, 0, 3, AutoKind.Resonance));
    }

    [Fact]
    public void A_volume_lasts_until_a_row_with_an_instrument_and_a_sounds_value_until_the_instrument_changes()
    {
        // The volume column, and Cxx (which the player takes after it): each a step. A note with an instrument's
        // number has that instrument's own volume again, so the value before it ends there
        var p = Column("C-4 01 20 ...", "---", "--- .. .. C10", "E-4 01", "--- .. 30 C08", "---", "G-4 02 40 ...", "---");
        Assert.Equal("0:32-2 2:16-3 4:8-6 6:64-8", Curve(p, AutoKind.Volume));
        // G, H, I and 8 last while the instrument is the same (a note of it again does not end them), and no longer
        p = Column("C-4 01 .. G40", "---", "E-4 01", "---", "G-4 02", "--- .. .. 8C0", "A-4 02 .. 820", "B-4 03");
        Assert.Equal("0:64-4", Curve(p, AutoKind.Cutoff));
        Assert.Equal("5:192-6 6:32-7", Curve(p, AutoKind.Pan));                           // (a place does not glide: a step)
        // The second effect of a cell counts as the first does
        var both = new TrackerPattern(2);
        both[0, 0] = TrackerCell.Parse("C-4 01 .. A04").WithEffect2('I', 0x80);
        Assert.Equal("0:128-2", string.Join(" ", ClipAutomation.Points(both, 0, 2, AutoKind.Width).Select(a => $"{a.Row}:{a.Value}-{a.Until}")));
    }

    [Fact]
    public void A_value_drawn_is_the_cells_volume_column_or_an_effect_in_a_column_that_is_free()
    {
        var p = Column("C-4 01", "--- .. .. A04", "--- .. .. G10", "--- .. 20 C30", "---", "---");
        p[5, 0] = TrackerCell.Parse("--- .. .. A04").WithEffect2('4', 0x82);
        // The cut-off: a free first column, the second beside another effect, and the cell's own G again
        Assert.True(ClipAutomation.Set(p, 0, 0, AutoKind.Cutoff, 0x40));
        Assert.True(ClipAutomation.Set(p, 0, 1, AutoKind.Cutoff, 0x50));
        Assert.True(ClipAutomation.Set(p, 0, 2, AutoKind.Cutoff, 0x60));
        Assert.False(ClipAutomation.Set(p, 0, 5, AutoKind.Cutoff, 0x70));                 // both columns another effect's: left
        Assert.False(ClipAutomation.Set(p, 0, 6, AutoKind.Cutoff, 0x70));                 // (no such row)
        // The volume: the volume column, but where the cell has a C, which the player takes after it, that
        Assert.True(ClipAutomation.Set(p, 0, 0, AutoKind.Volume, 0x18));
        Assert.True(ClipAutomation.Set(p, 0, 3, AutoKind.Volume, 99));                    // (no more than 64)
        Assert.True(ClipAutomation.Set(p, 0, 5, AutoKind.Volume, 0));                     // (a column of its own: always room)
        Assert.Equal(["C-4 01 18 G40", "--- .. .. A04 G50", "--- .. .. G60", "--- .. 20 C40", "-", "--- .. 00 A04 482"], Cells(p));
        Assert.Equal("0:64/1 1:80/2 2:96-6", Curve(p, AutoKind.Cutoff));                 // (a row after the other: a curve)

        // Taken away: the effect, and for the volume the volume column with it; the note and the rest stay
        Assert.True(ClipAutomation.Clear(p, 0, 1, AutoKind.Cutoff));
        Assert.True(ClipAutomation.Clear(p, 0, 3, AutoKind.Volume));
        Assert.True(ClipAutomation.Clear(p, 0, 0, AutoKind.Volume));
        Assert.False(ClipAutomation.Clear(p, 0, 4, AutoKind.Cutoff));                     // (it set none)
        Assert.False(ClipAutomation.Clear(p, 0, 5, AutoKind.Cutoff));
        Assert.Equal(["C-4 01 .. G40", "--- .. .. A04", "--- .. .. G60", "-", "-", "--- .. 00 A04 482"], Cells(p));
    }

    [Fact]
    public void A_line_drawn_gives_every_row_it_passes_its_value_on_the_line_and_one_wiped_takes_them_away()
    {
        var p = Column("C-4 01", "---", "---", "---", "---", "---", "---", "---", "---");
        // The press: its row alone. The drag on: the rows after it, not the one it came from again
        Assert.Equal(1, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 0, 0, 0, 0x10));
        Assert.Equal(4, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 0, 0x10, 4, 0x50));
        Assert.Equal("0:16/1 1:32/2 2:48/3 3:64/4 4:80-9", Curve(p, AutoKind.Cutoff));
        // Back to the left, down: the rows between on the line, the row left as it is
        Assert.Equal(2, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 4, 0x50, 2, 0x00));
        Assert.Equal("0:16/1 1:32/2 2:0/3 3:40/4 4:80-9", Curve(p, AutoKind.Cutoff));
        // The pointer up and down on one row: that row; where nothing changes, nothing is counted
        Assert.Equal(1, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 2, 0x00, 2, 0xFF));
        Assert.Equal(0, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 2, 0xFF, 2, 0xFF));
        // Past the pattern's end: the rows there are
        Assert.Equal(2, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 6, 0x80, 12, 0x20));
        Assert.Equal("0:16/1 1:32/2 2:255/3 3:40/4 4:80-7 7:112/8 8:96-9", Curve(p, AutoKind.Cutoff));
        // Wiped (no value): the press its row, the drag the rows passed
        Assert.Equal(1, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 1, -1, 1, -1));
        Assert.Equal(3, ClipAutomation.Draw(p, 0, AutoKind.Cutoff, 1, -1, 6, -1));       // (rows 2, 3 and 4 had one)
        Assert.Equal("0:16-7 7:112/8 8:96-9", Curve(p, AutoKind.Cutoff));
        Assert.Equal("C-4 01 .. G10", p[0, 0].ToString());                              // (the note is the note still)
    }

    /// <summary>A song of three places, a pattern of eight rows each, with a note of channel 1's in the first two.</summary>
    private static TrackerSong ThreePlaces()
    {
        var song = new TrackerSong();
        song.Patterns.Clear();
        for (var i = 0; i < 3; i++) song.Patterns.Add(new TrackerPattern(8));
        song.Order = [0, 1, 2];
        song.Patterns[0][0, 0] = TrackerCell.Parse("C-4 01");
        song.Patterns[0][4, 0] = TrackerCell.Parse("E-4 01 .. G40");
        song.Patterns[1][0, 0] = TrackerCell.Parse("G-4 01");
        return song;
    }

    private static string Plays(TrackerSong song, int channel) =>
        string.Join(" ", Enumerable.Range(0, song.Order.Count).Select(pos => song.PatternAt(pos, channel)));

    [Fact]
    public void A_clip_copied_is_the_same_pattern_on_its_own_lane_and_a_pattern_of_its_own_on_another()
    {
        var song = ThreePlaces();
        Assert.False(Clips.IsEmpty(song, 0, 0));
        Assert.True(Clips.IsEmpty(song, 2, 0));
        Assert.True(Clips.IsEmpty(song, 0, 1));
        // Its own lane: the place plays the same pattern, the other channels there what they did
        Assert.True(Clips.Copy(song, 0, 0, 2, 0));
        Assert.Equal("0 1 0", Plays(song, 0));
        Assert.Equal("0 1 2", Plays(song, 1));
        Assert.Equal(3, song.Patterns.Count);
        Assert.False(Clips.IsEmpty(song, 2, 0));
        // Another lane: a new pattern, the column copied to that channel's
        Assert.True(Clips.Copy(song, 0, 0, 1, 3));
        Assert.Equal("0 3 2", Plays(song, 3));
        Assert.Equal(4, song.Patterns.Count);
        Assert.Equal("C-4 01 .. ...", song.Patterns[3][0, 3].ToString());
        Assert.Equal("E-4 01 .. G40", song.Patterns[3][4, 3].ToString());
        Assert.True(song.Patterns[3][0, 0].IsEmpty);                                    // (the column alone)
        Assert.Equal("0 1 0", Plays(song, 0));                                         // … and the clip is where it was
        // Onto itself: nothing; back onto the place's own pattern: the place has no pattern of the channel's own
        Assert.False(Clips.Copy(song, 0, 0, 0, 0));
        Assert.True(Clips.Copy(song, 1, 0, 2, 0));
        Assert.True(Clips.Copy(song, 0, 0, 0, 0) is false && Clips.Copy(song, 2, 0, 2, 0) is false);
        Assert.Equal("0 1 1", Plays(song, 0));
    }

    [Fact]
    public void A_clip_moved_leaves_its_place_playing_nothing_in_a_column_that_is_that_places_alone()
    {
        var song = ThreePlaces();
        song.Patterns[2][0, 0] = TrackerCell.Parse("A-4 02");                           // (every place has a clip of channel 1's)
        // Moved along its lane: the place it lands on plays its pattern, and where it was a new, empty pattern
        // (no pattern's column of channel 1's is empty and played nowhere)
        Assert.True(Clips.Move(song, 0, 0, 1, 0));
        Assert.Equal("3 0 2", Plays(song, 0));
        Assert.Equal(4, song.Patterns.Count);
        Assert.True(Clips.IsEmpty(song, 0, 0));
        Assert.False(Clips.IsEmpty(song, 1, 0));
        Assert.Equal("0 1 2", Plays(song, 1));                                         // (the other channels: as they were)
        // Moved back: its place plays its own pattern again, and the place left the empty column nothing plays now
        // (pattern 1's own column has its note still: it is not emptied, only not played there)
        Assert.True(Clips.Move(song, 1, 0, 0, 0));
        Assert.Equal("0 3 2", Plays(song, 0));
        Assert.Equal(4, song.Patterns.Count);
        Assert.Equal("G-4 01 .. ...", song.Patterns[1][0, 0].ToString());
        // To another lane: a pattern of its own there, and its place empty in a column no other place plays
        Assert.True(Clips.Move(song, 2, 0, 2, 5));
        Assert.Equal("0 3 4", Plays(song, 0));                                         // (3 is place 1's; the new pattern's
        Assert.Equal("0 1 4", Plays(song, 5));                                         // column of channel 1's is empty, and its own)
        Assert.Equal(5, song.Patterns.Count);
        Assert.Equal("A-4 02 .. ...", song.Patterns[4][0, 5].ToString());
        Assert.True(Clips.IsEmpty(song, 2, 0));
        // Taken out where the place's own pattern has nothing of the channel's: the place plays its own again
        Assert.True(Clips.Empty(song, 2, 5));
        Assert.Equal("0 1 2", Plays(song, 5));
        Assert.True(Clips.IsEmpty(song, 2, 5));
    }

    [Fact]
    public void A_place_split_is_two_places_with_patterns_of_their_own_and_joined_one_again_the_song_as_it_sounded()
    {
        var song = ThreePlaces();
        song.Patterns[1][5, 1] = TrackerCell.Parse("A-3 02");
        song.SetPatternAt(0, 1, 1);                                     // channel 2 plays pattern 1's column at place 0
        song.SetPatternAt(2, 3, 0);                                     // and channel 4 pattern 0's at the last place
        // Every row of the song in turn, as its first channels play it
        string Sounds() => string.Join("/", Enumerable.Range(0, song.Order.Count).SelectMany(pos =>
        {
            var p = song.Composed(pos);
            return Enumerable.Range(0, p.Rows).Select(r => $"{p[r, 0]}|{p[r, 1]}|{p[r, 3]}");
        }));
        string before = Sounds();

        Assert.False(Clips.Split(song, 0, 0));                          // at its first row: nothing to split off
        Assert.False(Clips.Split(song, 0, 8));
        Assert.True(Clips.Split(song, 0, 4));
        Assert.Equal([3, 4, 1, 2], song.Order);
        Assert.Equal("3 4 1 2", Plays(song, 1));                        // the parts hold channel 2's column as the place played it
        Assert.Equal((4, 4), (song.Patterns[3].Rows, song.Patterns[4].Rows));
        Assert.Equal("C-4 01 .. ...", song.Patterns[3][0, 0].ToString());
        Assert.Equal("E-4 01 .. G40", song.Patterns[4][0, 0].ToString());
        Assert.Equal("A-3 02 .. ...", song.Patterns[4][1, 1].ToString());
        Assert.Equal(0, song.PatternAt(3, 3));                          // the place after them: its channel's own pattern went with it
        Assert.Equal(8, song.Patterns[0].Rows);                         // the pattern the place played is whole, and in the song
        Assert.Equal(before, Sounds());

        Assert.True(Clips.Join(song, 0));
        Assert.Equal([5, 1, 2], song.Order);
        Assert.Equal("5 1 2", Plays(song, 1));
        Assert.Equal(8, song.Patterns[5].Rows);
        Assert.Equal(0, song.PatternAt(2, 3));
        Assert.Equal(before, Sounds());
        Assert.False(Clips.Join(song, 2));                              // the last place has none after it

        song.Patterns.Add(new TrackerPattern(200));                     // two places of 200 rows: more than a pattern holds
        song.Order = [6, 6];
        Assert.False(Clips.Join(song, 0));
    }

    [Fact]
    public void A_song_with_all_its_patterns_has_no_room_for_a_clips_own()
    {
        var song = ThreePlaces();
        while (song.Patterns.Count < Clips.MaxPatterns - 1) song.Patterns.Add(new TrackerPattern(8));
        for (var q = 3; q < song.Patterns.Count; q++) song.Patterns[q][0, 0] = TrackerCell.Parse("C-4 01");
        song.Patterns[2][0, 0] = TrackerCell.Parse("C-4 01");
        Assert.False(Clips.Room(song));
        Assert.False(Clips.Move(song, 0, 0, 1, 0));
        Assert.Equal("0 1 2", Plays(song, 0));                                         // (nothing is half done)
        Assert.True(Clips.Copy(song, 0, 0, 1, 0));                                     // (the same pattern: no new one)
    }

    [Fact]
    public void The_arrangements_places_start_where_the_patterns_before_them_end()
    {
        var song = new TrackerSong();
        song.Patterns.Add(new TrackerPattern(32));
        song.Order = [0, 1, 0];
        Assert.Equal([0, 64, 96, 160], ArrangeView.Starts(song));
    }

    /// <summary>The views' own scroll bars: the thumb is as large a part of its track as what is seen is of all, and
    /// as far along it as the scroll is along its own way.</summary>
    [Fact]
    public void Notes_chosen_are_moved_together_each_with_its_instrument_volume_and_length()
    {
        var p = Column("C-4 01", "---", "===", "E-4 01", "---", "G-4 01 20 ...", "---", "---", "===", "A-4 02", "---", "---");
        Assert.Equal([1, 4, 6], ClipNotes.MoveAll(p, 0, [0, 3, 5], 1, 2));
        Assert.Equal(
        [
            new RollNote(1, 2, 62, 1, TrackerCell.NoVolume, true),      // its note-off went with it
            new RollNote(4, 2, 66, 1, TrackerCell.NoVolume, false),     // it lasted to the next of them, and does
            new RollNote(6, 3, 69, 1, 0x20, false),                     // it reaches the note that was not chosen: no note-off
            new RollNote(9, 3, 69, 2, TrackerCell.NoVolume, false),
        ], ClipNotes.Of(p, 0));
        Assert.Equal(["-", "D-4 01 .. ...", "-", "=== .. .. ...", "F#4 01 .. ...", "-", "A-4 01 20 ...", "-", "-", "A-4 02 .. ...", "-", "-"], Cells(p));

        // Another key alone: the rows are left as they are, lengths and all
        Assert.Equal([1, 4, 6], ClipNotes.MoveAll(p, 0, [1, 4, 6], 0, -12));
        Assert.Equal(["-", "D-3 01 .. ...", "-", "=== .. .. ...", "F#3 01 .. ...", "-", "A-3 01 20 ...", "-", "-", "A-4 02 .. ...", "-", "-"], Cells(p));
    }

    [Fact]
    public void Notes_moved_together_may_land_where_one_of_them_was_and_go_no_further_than_all_have_room()
    {
        var p = Column("C-4 01", "---", "===", "E-4 01", "---", "===", "---", "---");
        Assert.Equal([3, 6], ClipNotes.MoveAll(p, 0, [0, 3], 3, 0));
        Assert.Equal(["-", "-", "-", "C-4 01 .. ...", "-", "=== .. .. ...", "E-4 01 .. ...", "-"], Cells(p));

        var notes = ClipNotes.Chosen(p, 0, [3, 6, 7]);                   // (row 7 has no note: it is left out)
        Assert.Equal([3, 6], notes.Select(n => n.Row));
        Assert.Equal((1, 55), ClipNotes.Fit(notes, 8, 5, 100));         // the last is a row from the end, the highest 55 keys from the top
        Assert.Equal((-3, -48), ClipNotes.Fit(notes, 8, -9, -100));
        Assert.Equal((0, 0), ClipNotes.Fit(notes, 7, 2, 0));            // a clip of 7 rows: the last note is on its last row
        Assert.Equal([4, 7], ClipNotes.MoveAll(p, 0, [3, 6], 5, 0));    // asked five rows on: one is what there is
        Assert.Equal(["-", "-", "-", "-", "C-4 01 .. ...", "-", "=== .. .. ...", "E-4 01 .. ..."], Cells(p));
    }

    [Fact]
    public void Notes_taken_away_together_leave_no_note_off_between_them_and_one_before_them_ends_where_it_did()
    {
        var p = Column("C-4 01", "---", "E-4 01", "---", "===", "G-4 01", "---", "---");
        Assert.Equal(2, ClipNotes.EraseAll(p, 0, [2, 5]));
        Assert.Equal(["C-4 01 .. ...", "-", "=== .. .. ...", "-", "-", "-", "-", "-"], Cells(p));

        p = Column("C-4 01", "---", "E-4 01", "---", "---", "---");     // one sounds into the next, both chosen
        Assert.Equal(2, ClipNotes.EraseAll(p, 0, [0, 2]));
        Assert.Equal(["-", "-", "-", "-", "-", "-"], Cells(p));
    }

    [Fact]
    public void Notes_lengths_are_changed_together_by_as_many_rows_none_shorter_than_a_row_and_a_hit_has_none()
    {
        var p = Column("C-4 01", "===", "---", "E-4 01", "---", "===", "G-4 03", "---");
        ClipNotes.Lengthen(p, 0, [0, 3, 6], 1, oneShot: i => i == 3);
        Assert.Equal(["C-4 01 .. ...", "-", "=== .. .. ...", "E-4 01 .. ...", "-", "-", "G-4 03 .. ...", "-"], Cells(p));
        ClipNotes.Lengthen(p, 0, [0, 3, 6], -5, oneShot: i => i == 3);
        Assert.Equal(["C-4 01 .. ...", "=== .. .. ...", "-", "E-4 01 .. ...", "=== .. .. ...", "-", "G-4 03 .. ...", "-"], Cells(p));
    }

    [Fact]
    public void Notes_copied_are_put_at_another_row_each_as_long_as_it_sounded_and_those_past_the_end_left_out()
    {
        var from = Column("---", "C-4 01", "---", "E-4 02 30 ...", "---", "===", "---", "---");
        var copy = ClipNotes.Copy(from, 0, [1, 3]);
        Assert.Equal(
        [
            new RollNote(0, 2, 60, 1, TrackerCell.NoVolume, false),     // rows from the first's
            new RollNote(2, 2, 64, 2, 0x30, true),
        ], copy);

        var p = Column("---", "---", "---", "---", "---", "G-4 05", "---", "---");
        Assert.Equal([2, 4], ClipNotes.Paste(p, 0, 2, copy));
        // The second is cut by the note that was there after a row; the first reaches the second: no note-off
        Assert.Equal(["-", "-", "C-4 01 .. ...", "-", "E-4 02 30 ...", "G-4 05 .. ...", "-", "-"], Cells(p));

        p = Column("---", "---", "---", "---", "---", "---", "---", "---");
        Assert.Equal([4], ClipNotes.Paste(p, 0, 4, copy, clipRows: 6)); // the second would start at the clip's end
        Assert.Equal(["-", "-", "-", "-", "C-4 01 .. ...", "-", "=== .. .. ...", "-"], Cells(p));

        // A note that lasts to the pattern's end is as long as the clip lets it sound
        var tail = Column("---", "---", "---", "---", "G-4 01", "---", "---", "---");
        Assert.Equal([new RollNote(0, 2, 67, 1, TrackerCell.NoVolume, false)], ClipNotes.Copy(tail, 0, [4], clipRows: 6));
    }

    [Fact]
    public void Notes_volumes_are_turned_together_within_0_and_64_and_one_with_none_counts_from_the_full_64()
    {
        var p = Column("C-4 01", "---", "E-4 01 20 ...", "--- .. 10 ...", "G-4 01 02 ...", "---");
        Assert.Equal(0, ClipNotes.Louder(p, 0, [0], 4));                // no volume is the full one: none louder
        Assert.Equal("C-4 01 .. ...", p[0, 0].ToString());
        Assert.Equal(3, ClipNotes.Louder(p, 0, [0, 2, 4], -4));
        // (row 3's volume is no note's: it is left)
        Assert.Equal(["C-4 01 3C ...", "-", "E-4 01 1C ...", "--- .. 10 ...", "G-4 01 00 ...", "-"], Cells(p));
        Assert.Equal(2, ClipNotes.Louder(p, 0, [0, 2, 4], -100));       // the last is at 0 already
        Assert.Equal([0, 0, 0], ClipNotes.Of(p, 0).Select(ClipNotes.Loudness));
        Assert.Equal(3, ClipNotes.Louder(p, 0, [0, 2, 4], 100));
        Assert.Equal(["C-4 01 40 ...", "-", "E-4 01 40 ...", "--- .. 10 ...", "G-4 01 40 ...", "-"], Cells(p));
    }

    [Fact]
    public void A_scroll_bars_thumb_is_the_part_seen_and_stands_where_the_scroll_is()
    {
        Assert.Equal((0, 400), ScrollThumb.Of(400, 800, 800, 0));               // all of it seen: the whole track
        Assert.Equal((0, 200), ScrollThumb.Of(400, 800, 1600, 0));              // half of it seen: half the track
        Assert.Equal((100, 200), ScrollThumb.Of(400, 800, 1600, 400));          // … half-way scrolled, half-way along the room
        Assert.Equal((200, 200), ScrollThumb.Of(400, 800, 1600, 800));          // … and at the end
        Assert.Equal((200, 200), ScrollThumb.Of(400, 800, 1600, 5000));         // (never past it)
        Assert.Equal(28, ScrollThumb.Of(400, 800, 800_000, 0).Length);          // a long song: not too small to take hold of
        Assert.Equal((0, 0), ScrollThumb.Of(0, 800, 1600, 0));
    }

    [Fact]
    public void A_thumb_dragged_scrolls_as_far_along_as_it_is_along_its_track()
    {
        Assert.Equal(0, ScrollThumb.Scrolled(400, 800, 1600, 0));
        Assert.Equal(400, ScrollThumb.Scrolled(400, 800, 1600, 100));
        Assert.Equal(800, ScrollThumb.Scrolled(400, 800, 1600, 200));
        Assert.Equal(800, ScrollThumb.Scrolled(400, 800, 1600, 900));           // past the track's end: the end
        Assert.Equal(0, ScrollThumb.Scrolled(400, 800, 1600, -50));
        Assert.Equal(0, ScrollThumb.Scrolled(400, 800, 800, 100));              // nothing to scroll
        // … and back again: where the thumb is drawn for a scroll is the place that gives that scroll
        foreach (double scrolled in new[] { 0.0, 123, 4000, 79_200 })
            Assert.Equal(scrolled, ScrollThumb.Scrolled(400, 800, 80_000, ScrollThumb.Of(400, 800, 80_000, scrolled).At), 6);
        // the piano roll's keys: 24 of 96 seen, the thumb at least 24 pixels
        Assert.Equal(72, ScrollThumb.Scrolled(300, 24, 96, 225, 24));
    }
}
