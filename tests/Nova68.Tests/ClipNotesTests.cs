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
    public void The_arrangements_places_start_where_the_patterns_before_them_end()
    {
        var song = new TrackerSong();
        song.Patterns.Add(new TrackerPattern(32));
        song.Order = [0, 1, 0];
        Assert.Equal([0, 64, 96, 160], ArrangeView.Starts(song));
    }
}
