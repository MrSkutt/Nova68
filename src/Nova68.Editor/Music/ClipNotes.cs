using System;
using System.Collections.Generic;

namespace Nova68.Editor.Music;

/// <summary>A note of a channel's column as a piano roll shows it: the row it starts at, the rows it sounds (to the
/// next note, a note-off or the pattern's end), its pitch, instrument and volume, and whether a note-off (===) ends it.</summary>
public readonly record struct RollNote(int Row, int Length, int Note, int Instrument, int Volume, bool Ended);

/// <summary>
/// A channel's column of a pattern read, and changed, as notes with lengths: what the tracker's DAW view (the
/// arrangement's clips and the piano roll) shows and edits. The pattern stays the song: a note is a cell with a
/// note, and its length is where the next note or note-off is. A channel plays one note at a time, so a note put
/// where another sounds ends that one there, as it does in the pattern. A kit's sound is a hit: it has no length
/// to set, and is put, moved and taken away as a cell alone (<c>oneShot</c>).
/// </summary>
public static class ClipNotes
{
    /// <summary>The notes a piano roll has room for: C-0 to B-8, as the pattern's keys reach.</summary>
    public const int LowestNote = 12, HighestNote = 119;

    /// <summary>A length that reaches the next note or the pattern's end: no note-off is written.</summary>
    public const int Open = int.MaxValue;

    /// <summary>The notes of a channel's column, the first first.</summary>
    public static List<RollNote> Of(TrackerPattern p, int channel)
    {
        var notes = new List<RollNote>();
        int start = -1;
        for (int r = 0; r <= p.Rows; r++)
        {
            int note = r < p.Rows ? p[r, channel].Note : TrackerCell.NoNote;
            if (r < p.Rows && note < 0 && note != TrackerCell.NoteOff) continue;
            if (start >= 0)
            {
                var s = p[start, channel];
                notes.Add(new RollNote(start, r - start, s.Note, s.Instrument, s.Volume, r < p.Rows && note == TrackerCell.NoteOff));
            }
            start = note >= 0 ? r : -1;
        }
        return notes;
    }

    /// <summary>The note that sounds at a row, if one does.</summary>
    public static RollNote? At(TrackerPattern p, int channel, int row)
    {
        foreach (var n in Of(p, channel))
            if (row >= n.Row && row < n.Row + n.Length) return n;
        return null;
    }

    /// <summary>The row of the next note or note-off after a row, or the pattern's rows if there is none.</summary>
    private static int NextEvent(TrackerPattern p, int channel, int row)
    {
        for (int r = row + 1; r < p.Rows; r++)
            if (p[r, channel].Note >= 0 || p[r, channel].Note == TrackerCell.NoteOff) return r;
        return p.Rows;
    }

    /// <summary>A note put at a row, of an instrument and a length (<see cref="Open"/>: to the next note; 0: a hit,
    /// nothing written of its length): what the row had of effects is kept, a note there is replaced.</summary>
    public static void Put(TrackerPattern p, int channel, int row, int note, int instrument, int length)
    {
        if (row < 0 || row >= p.Rows) return;
        p[row, channel] = p[row, channel].WithNote(Math.Clamp(note, LowestNote, HighestNote), instrument);
        if (length > 0) SetLength(p, channel, row, length);
    }

    /// <summary>The length of the note at a row set: its note-off moved there, or taken away where it reaches the next
    /// note or the pattern's end.</summary>
    public static void SetLength(TrackerPattern p, int channel, int row, int length)
    {
        if (row < 0 || row >= p.Rows || p[row, channel].Note < 0) return;
        int next = NextEvent(p, channel, row);
        if (next < p.Rows && p[next, channel].Note == TrackerCell.NoteOff)
        {
            p[next, channel] = p[next, channel].WithNote(TrackerCell.NoNote, 0);    // (its own note-off: an effect on that row is kept)
            next = NextEvent(p, channel, row);
        }
        int end = length >= p.Rows ? p.Rows : row + Math.Max(1, length);
        if (end < next) p[end, channel] = p[end, channel].WithNote(TrackerCell.NoteOff, 0);
    }

    /// <summary>The note at a row taken away, with the note-off that ended it. A note before it that sounded up to it
    /// still ends there (a note-off in its place), so that nothing else is heard longer than it was. A hit
    /// (<paramref name="oneShot"/>) is taken away alone: its cell's note, and nothing else.</summary>
    public static void Erase(TrackerPattern p, int channel, int row, bool oneShot = false)
    {
        if (row < 0 || row >= p.Rows || p[row, channel].Note < 0) return;
        bool cut = !oneShot && row > 0 && At(p, channel, row - 1) != null;          // (a note sounding into it)
        int next = NextEvent(p, channel, row);
        if (!oneShot && next < p.Rows && p[next, channel].Note == TrackerCell.NoteOff)
            p[next, channel] = p[next, channel].WithNote(TrackerCell.NoNote, 0);
        p[row, channel] = p[row, channel].WithNote(cut ? TrackerCell.NoteOff : TrackerCell.NoNote, 0).WithVolume(TrackerCell.NoVolume);
    }

    /// <summary>The note at a row moved to another row and pitch, its instrument, volume and length with it (false if
    /// there is none, or the row is outside the pattern). A note at the new row is replaced. A hit
    /// (<paramref name="oneShot"/>) has no length to take with it.</summary>
    public static bool Move(TrackerPattern p, int channel, int row, int toRow, int toNote, bool oneShot = false)
    {
        if (row < 0 || row >= p.Rows || toRow < 0 || toRow >= p.Rows || p[row, channel].Note < 0) return false;
        toNote = Math.Clamp(toNote, LowestNote, HighestNote);
        var cell = p[row, channel];
        if (toRow == row)
        {
            p[row, channel] = cell.WithNote(toNote, cell.Instrument);
            return true;
        }
        var was = At(p, channel, row)!.Value;
        Erase(p, channel, row, oneShot);
        p[toRow, channel] = p[toRow, channel].WithNote(toNote, cell.Instrument).WithVolume(cell.Volume);
        if (!oneShot) SetLength(p, channel, toRow, was.Ended ? was.Length : Open);
        return true;
    }

    /// <summary>A channel's column as it is, to put back (<see cref="Restore"/>): what a drag changes is changed from
    /// how the column was when it began, so that a note dragged across another leaves it as it was.</summary>
    public static TrackerCell[] Column(TrackerPattern p, int channel)
    {
        var cells = new TrackerCell[p.Rows];
        for (int r = 0; r < p.Rows; r++) cells[r] = p[r, channel];
        return cells;
    }

    public static void Restore(TrackerPattern p, int channel, TrackerCell[] cells)
    {
        for (int r = 0; r < p.Rows && r < cells.Length; r++) p[r, channel] = cells[r];
    }
}

/// <summary>What the DAW view's automation lane draws as a curve: a value a channel's column sets, row by row, with
/// its volume column or an effect.</summary>
public enum AutoKind { Volume, Cutoff, Resonance, Width, Pan }

/// <summary>A value set on a row, the row it lasts to (not included), and whether the player glides from it to the
/// next row's.</summary>
public readonly record struct AutoPoint(int Row, int Value, int Until, bool Glides);

/// <summary>
/// The values a channel's column sets, read as the ROM's player takes them: the volume (the volume column, or
/// <c>Cxx</c>: 0 – 64), the filter's cut-off and resonance and the pulse wave's width (<c>Gxx</c>, <c>Hxx</c>,
/// <c>Ixx</c>) and the place between the speakers (<c>8xx</c>: 0 – 255). A volume lasts until a row with an
/// instrument's number, which has that instrument's own again; the others last until the channel's instrument
/// changes. The player goes smoothly from a row's G, H or I to the next row's, so a knob's turn recorded row by
/// row is a curve; a value alone, or a volume or a place, is a step.
/// </summary>
public static class ClipAutomation
{
    public static readonly AutoKind[] Kinds = [AutoKind.Volume, AutoKind.Cutoff, AutoKind.Resonance, AutoKind.Width, AutoKind.Pan];

    public static string Name(AutoKind kind) => kind switch
    {
        AutoKind.Volume => "VOL",
        AutoKind.Cutoff => "CUT",
        AutoKind.Resonance => "RES",
        AutoKind.Width => "PW",
        _ => "PAN",
    };

    /// <summary>The effect that sets it (the volume has its own column too).</summary>
    public static char Effect(AutoKind kind) => kind switch
    {
        AutoKind.Volume => 'C',
        AutoKind.Cutoff => 'G',
        AutoKind.Resonance => 'H',
        AutoKind.Width => 'I',
        _ => '8',
    };

    /// <summary>Its largest value: 64 for the volume, 255 for the rest.</summary>
    public static int Max(AutoKind kind) => kind == AutoKind.Volume ? 64 : 255;

    /// <summary>The value a cell sets, if it sets one: an effect's (the first of its two that is the kind's), and for
    /// the volume else its volume column's.</summary>
    public static int? ValueOf(TrackerCell cell, AutoKind kind)
    {
        char effect = Effect(kind);
        int? value = cell.Effect == effect ? cell.Param : cell.Effect2 == effect ? cell.Param2 : null;
        if (kind == AutoKind.Volume && value is null && cell.Volume != TrackerCell.NoVolume) value = cell.Volume;
        return value is { } v ? Math.Clamp(v, 0, Max(kind)) : null;
    }

    /// <summary>The values of a kind in the first rows of a channel's column, the first first.</summary>
    public static List<AutoPoint> Points(TrackerPattern p, int channel, int rows, AutoKind kind)
    {
        var points = new List<AutoPoint>();
        rows = Math.Min(rows, p.Rows);
        bool glides = kind is AutoKind.Cutoff or AutoKind.Resonance or AutoKind.Width;
        int instrument = 0;                         // the channel's, as far as the clip says (0: as it was before it)
        bool open = false;                          // the last value lasts still
        void End(int row)
        {
            if (open) points[^1] = points[^1] with { Until = row };
            open = false;
        }
        for (int r = 0; r < rows; r++)
        {
            var cell = p[r, channel];
            if (cell.Instrument > 0)
            {
                if (kind == AutoKind.Volume || (instrument != 0 && cell.Instrument != instrument)) End(r);
                instrument = cell.Instrument;
            }
            if (ValueOf(cell, kind) is not { } value) continue;
            if (open) points[^1] = points[^1] with { Until = r, Glides = glides && points[^1].Row == r - 1 };
            points.Add(new AutoPoint(r, value, rows, false));
            open = true;
        }
        return points;
    }

    /// <summary>Whether a channel's column sets any value of a kind in its first rows.</summary>
    public static bool Has(TrackerPattern p, int channel, int rows, AutoKind kind)
    {
        rows = Math.Min(rows, p.Rows);
        for (int r = 0; r < rows; r++)
            if (ValueOf(p[r, channel], kind) is not null) return true;
        return false;
    }
}
