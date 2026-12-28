using System;
using System.Collections.Generic;

namespace Nova68.Editor.Music;

/// <summary>A note of a channel's column as a piano roll shows it: the row it starts at, the rows it sounds (to the
/// next note, a note-off or the pattern's end), its pitch, instrument and volume, and whether a note-off (===) ends it.</summary>
public readonly record struct RollNote(int Row, int Length, int Note, int Instrument, int Volume, bool Ended)
{
    /// <summary>The effects of its first row that are its own: they go where it goes.</summary>
    public NoteEffects Own { get; init; }
}

/// <summary>
/// The effects on a note's first row that are the note's: the slide to it, its accent, its hold into the next, its
/// arpeggio, volume or cut … What a row has of the song's (the speed, a jump, a marker), of the channel's settings and of
/// the curves (the filter, the pulse width, the place) is the row's own, and stays when a note is moved from it.
/// </summary>
public readonly record struct NoteEffects(char First, int FirstParam, char Second, int SecondParam)
{
    public int Count => (First == '\0' ? 0 : 1) + (Second == '\0' ? 0 : 1);

    /// <summary>Whether an effect is a note's, not its row's.</summary>
    public static bool IsNotes(char effect, int param) => effect switch
    {
        '\0' or 'G' or 'H' or 'I' or '8' or 'P' or 'F' or 'B' or 'D' or 'S' or 'V' or 'W' => false,
        'E' => (param >> 4) is not (0x0 or 0x3 or 0x4 or 0x6 or 0x7 or 0xE),
        _ => true,
    };

    /// <summary>Whether an effect does its work on the row's ticks, or on how its note is struck: only a cell's first
    /// effect does that.</summary>
    private static bool FirstOnly(char effect, int param) => effect switch
    {
        '0' or '1' or '2' or '3' or '4' or '5' or '6' or '7' or 'A' or 'J' or 'P' or 'R' or 'T' or 'W' => true,
        'K' => param != 0,
        'E' => (param >> 4) is 0x9 or 0xD || param is > 0xC0 and <= 0xCF,
        _ => false,
    };

    public static NoteEffects Of(TrackerCell cell)
    {
        bool first = IsNotes(cell.Effect, cell.Param), second = IsNotes(cell.Effect2, cell.Param2);
        return new NoteEffects(first ? cell.Effect : '\0', first ? cell.Param : 0, second ? cell.Effect2 : '\0', second ? cell.Param2 : 0);
    }

    /// <summary>A cell without the effects that are its note's.</summary>
    public static TrackerCell Without(TrackerCell cell)
    {
        if (IsNotes(cell.Effect, cell.Param)) cell = cell.WithEffect('\0', 0);
        return IsNotes(cell.Effect2, cell.Param2) ? cell.WithEffect2('\0', 0) : cell;
    }

    /// <summary>A cell a note is put in with these: the effects of the note that was there go with that one, and those
    /// of the row stay. Each goes in the first column that is free; one that only a cell's first effect does has the
    /// row's move over for it. One there is no room for is left out.</summary>
    public TrackerCell In(TrackerCell cell)
    {
        if (cell.Note >= 0 || Count > 0) cell = Without(cell);
        if (First != '\0') cell = Put(cell, First, FirstParam);
        return Second == '\0' ? cell : Put(cell, Second, SecondParam);
    }

    private static TrackerCell Put(TrackerCell cell, char effect, int param)
    {
        if (cell.Effect == '\0') return cell.WithEffect(effect, param);
        if (cell.Effect2 != '\0') return cell;
        if (!FirstOnly(effect, param)) return cell.WithEffect2(effect, param);
        return FirstOnly(cell.Effect, cell.Param) ? cell : cell.WithEffect2(cell.Effect, cell.Param).WithEffect(effect, param);
    }
}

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
                notes.Add(new RollNote(start, r - start, s.Note, s.Instrument, s.Volume, r < p.Rows && note == TrackerCell.NoteOff) { Own = NoteEffects.Of(s) });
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

    /// <summary>The note at a row taken away, with the note-off that ended it and the effects that are its own. A note before it that sounded up to it
    /// still ends there (a note-off in its place), so that nothing else is heard longer than it was. A hit
    /// (<paramref name="oneShot"/>) is taken away alone: no note-off with it.</summary>
    public static void Erase(TrackerPattern p, int channel, int row, bool oneShot = false)
    {
        if (row < 0 || row >= p.Rows || p[row, channel].Note < 0) return;
        bool cut = !oneShot && row > 0 && At(p, channel, row - 1) != null;          // (a note sounding into it)
        int next = NextEvent(p, channel, row);
        if (!oneShot && next < p.Rows && p[next, channel].Note == TrackerCell.NoteOff)
            p[next, channel] = p[next, channel].WithNote(TrackerCell.NoNote, 0);
        p[row, channel] = NoteEffects.Without(p[row, channel]).WithNote(cut ? TrackerCell.NoteOff : TrackerCell.NoNote, 0).WithVolume(TrackerCell.NoVolume);
    }

    // A note put in a cell, whole: its instrument, its volume and its own effects with it
    private static TrackerCell With(TrackerCell cell, int note, int instrument, int volume, NoteEffects own) =>
        own.In(cell).WithNote(note, instrument).WithVolume(volume);

    /// <summary>The note at a row moved to another row and pitch, its instrument, volume, length and own effects with it (false if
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
        p[toRow, channel] = With(p[toRow, channel], toNote, cell.Instrument, cell.Volume, was.Own);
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

    // ── Several notes at once: the piano roll's chosen notes, told by the rows they start at ──────────────

    /// <summary>The notes copied in a piano roll last, their rows counted from the first's (null: the pattern's own
    /// block was copied since, and Cmd+V is that one's).</summary>
    public static List<RollNote>? Clipboard { get; set; }

    /// <summary>The notes that start at some rows of a channel's column, the first first: a row with none is left out.</summary>
    public static List<RollNote> Chosen(TrackerPattern p, int channel, IEnumerable<int> rows)
    {
        var set = rows as ISet<int> ?? new HashSet<int>(rows);
        return Of(p, channel).FindAll(n => set.Contains(n.Row));
    }

    /// <summary>How far notes can go together and each stay in the column's first rows and on the roll's keys: the
    /// rows and the semitones asked for, drawn in to what all of them have room for.</summary>
    public static (int Rows, int Notes) Fit(IReadOnlyList<RollNote> notes, int rows, int byRows, int byNotes)
    {
        foreach (var n in notes)
        {
            byRows = Math.Clamp(byRows, -n.Row, Math.Max(-n.Row, rows - 1 - n.Row));
            byNotes = Math.Clamp(byNotes, LowestNote - n.Note, HighestNote - n.Note);
        }
        return (byRows, byNotes);
    }

    /// <summary>Notes moved together, as many rows and semitones (drawn in to what they have room for in the first
    /// <paramref name="clipRows"/> rows: <see cref="Fit"/>), each with what is its own as
    /// <see cref="Move"/> takes one: they are taken out first and then put, so one may land where another was. A
    /// note of the column that was not among them is replaced where one lands. The rows they start at then.</summary>
    public static List<int> MoveAll(TrackerPattern p, int channel, IEnumerable<int> rows, int byRows, int byNotes,
        Func<int, bool>? oneShot = null, int clipRows = int.MaxValue)
    {
        var notes = Chosen(p, channel, rows);
        (byRows, byNotes) = Fit(notes, Math.Min(clipRows, p.Rows), byRows, byNotes);
        var at = new List<int>(notes.Count);
        if (byRows == 0)
        {
            foreach (var n in notes)
            {
                p[n.Row, channel] = p[n.Row, channel].WithNote(n.Note + byNotes, n.Instrument);
                at.Add(n.Row);
            }
            return at;
        }
        for (int i = notes.Count - 1; i >= 0; i--) Erase(p, channel, notes[i].Row, oneShot?.Invoke(notes[i].Instrument) == true);
        foreach (var n in notes)
        {
            p[n.Row + byRows, channel] = With(p[n.Row + byRows, channel], n.Note + byNotes, n.Instrument, n.Volume, n.Own);
            at.Add(n.Row + byRows);
        }
        foreach (var n in notes)
            if (oneShot?.Invoke(n.Instrument) != true) SetLength(p, channel, n.Row + byRows, n.Ended ? n.Length : Open);
        return at;
    }

    /// <summary>Notes taken away together (<see cref="Erase"/> each, the last first, so that one that sounded into
    /// the next leaves no note-off behind). How many there were.</summary>
    public static int EraseAll(TrackerPattern p, int channel, IEnumerable<int> rows, Func<int, bool>? oneShot = null)
    {
        var notes = Chosen(p, channel, rows);
        for (int i = notes.Count - 1; i >= 0; i--) Erase(p, channel, notes[i].Row, oneShot?.Invoke(notes[i].Instrument) == true);
        return notes.Count;
    }

    /// <summary>The lengths of notes changed together by as many rows, none shorter than a row; a hit has none.</summary>
    public static void Lengthen(TrackerPattern p, int channel, IEnumerable<int> rows, int by, Func<int, bool>? oneShot = null)
    {
        foreach (var n in Chosen(p, channel, rows))
            if (oneShot?.Invoke(n.Instrument) != true) SetLength(p, channel, n.Row, Math.Max(1, n.Length + by));
    }

    /// <summary>A note's volume as it sounds: its volume column's, or with none there its instrument's own, the
    /// full 64.</summary>
    public static int Loudness(RollNote n) => n.Volume == TrackerCell.NoVolume ? 64 : Math.Clamp(n.Volume, 0, 64);

    /// <summary>The volumes of notes changed together by as much, each kept within 0 – 64 and written in its row's
    /// volume column; one that would sound as it did is left as it is (a note with no volume turned up stays without
    /// one). How many were changed.</summary>
    public static int Louder(TrackerPattern p, int channel, IEnumerable<int> rows, int by)
    {
        int changed = 0;
        foreach (var n in Chosen(p, channel, rows))
        {
            int volume = Math.Clamp(Loudness(n) + by, 0, 64);
            if (volume == Loudness(n)) continue;
            p[n.Row, channel] = p[n.Row, channel].WithVolume(volume);
            changed++;
        }
        return changed;
    }

    /// <summary>Notes as a clipboard keeps them: their rows counted from the first's, each as long as it sounds in the
    /// column's first <paramref name="clipRows"/> rows.</summary>
    public static List<RollNote> Copy(TrackerPattern p, int channel, IEnumerable<int> rows, int clipRows = int.MaxValue)
    {
        var notes = Chosen(p, channel, rows).FindAll(n => n.Row < clipRows);
        if (notes.Count == 0) return notes;
        int first = notes[0].Row;
        return notes.ConvertAll(n => n with { Row = n.Row - first, Length = Math.Max(1, Math.Min(n.Length, clipRows - n.Row)) });
    }

    /// <summary>Copied notes put from a row on, each as long as it sounded (a hit as it is); one that would start past
    /// the first <paramref name="clipRows"/> rows is left out. A note of the column is replaced where one lands, and
    /// ends where one lands in it. The rows they start at.</summary>
    public static List<int> Paste(TrackerPattern p, int channel, int atRow, IReadOnlyList<RollNote> notes,
        Func<int, bool>? oneShot = null, int clipRows = int.MaxValue)
    {
        clipRows = Math.Min(clipRows, p.Rows);
        var at = new List<int>(notes.Count);
        foreach (var n in notes)
        {
            int row = atRow + n.Row;
            if (row < 0 || row >= clipRows) continue;
            p[row, channel] = With(p[row, channel], Math.Clamp(n.Note, LowestNote, HighestNote), n.Instrument, n.Volume, n.Own);
            at.Add(row);
        }
        foreach (var n in notes)
        {
            int row = atRow + n.Row;
            if (row >= 0 && row < clipRows && oneShot?.Invoke(n.Instrument) != true) SetLength(p, channel, row, n.Length);
        }
        return at;
    }

    /// <summary>The rows of a beat, as the views draw them and the metronome counts them.</summary>
    public const int Beat = 4;

    /// <summary>How many rows on a copy of notes goes that is put after them (<see cref="Duplicate"/>): as many whole
    /// beats as they fill from the first's row on, so that the copy lies in the beat as they do. A note alone with a
    /// length of its own: its length, so that the copy follows it. One that sounds to the clip's end counts a row.</summary>
    public static int Stride(IReadOnlyList<RollNote> notes, Func<int, bool>? oneShot = null, int clipRows = int.MaxValue)
    {
        if (notes.Count == 0) return 0;
        int Rows(RollNote n) => oneShot?.Invoke(n.Instrument) == true || (!n.Ended && n.Row + n.Length >= clipRows) ? 1 : Math.Max(1, n.Length);
        if (notes.Count == 1 && notes[0].Ended && oneShot?.Invoke(notes[0].Instrument) != true) return Rows(notes[0]);
        int first = notes[0].Row, end = first + 1;
        foreach (var n in notes) end = Math.Max(end, n.Row + Rows(n));
        return (end - first + Beat - 1) / Beat * Beat;
    }

    /// <summary>Notes copied to after themselves (<see cref="Stride"/> rows on), as <see cref="Paste"/> puts them. The
    /// rows the copies start at: fewer than the notes where the clip ends before them, none if it has no room.</summary>
    public static List<int> Duplicate(TrackerPattern p, int channel, IEnumerable<int> rows, Func<int, bool>? oneShot = null, int clipRows = int.MaxValue)
    {
        clipRows = Math.Min(clipRows, p.Rows);
        var notes = Chosen(p, channel, rows).FindAll(n => n.Row < clipRows);
        if (notes.Count == 0) return [];
        int at = notes[0].Row + Stride(notes, oneShot, clipRows);
        return at >= clipRows ? [] : Paste(p, channel, at, Copy(p, channel, notes.ConvertAll(n => n.Row), clipRows), oneShot, clipRows);
    }

    /// <summary>Notes quantised: each moved to the nearest row that is a multiple of <paramref name="grid"/> (half way:
    /// the later), with what is its own. No note is lost by it: of several nearest to one row the
    /// nearest of them goes there, and the others stay where they are, as does one whose row another note has, or is
    /// past the first <paramref name="clipRows"/> rows. A note that sounded into the next one does so still. The rows
    /// they start at then, how many went, and how many had to stay off the grid.</summary>
    public static (List<int> Rows, int Moved, int Left) Quantise(TrackerPattern p, int channel, IEnumerable<int> rows, int grid,
        Func<int, bool>? oneShot = null, int clipRows = int.MaxValue)
    {
        grid = Math.Max(1, grid);
        clipRows = Math.Min(clipRows, p.Rows);
        var notes = Chosen(p, channel, rows);
        int Line(int row) => (row + grid / 2) / grid * grid;
        var goes = new Dictionary<int, int>();                      // the row on the grid → the row of the note that goes there
        int off = 0;
        foreach (var n in notes)
        {
            int to = Line(n.Row);
            if (to == n.Row) continue;
            off++;
            if (to >= clipRows || p[to, channel].Note >= 0) continue;
            if (!goes.TryGetValue(to, out int other) || Math.Abs(n.Row - to) < Math.Abs(other - to)) goes[to] = n.Row;
        }
        var target = new Dictionary<int, int>();
        foreach (var (to, from) in goes) target[from] = to;
        var at = notes.ConvertAll(n => target.GetValueOrDefault(n.Row, n.Row));
        if (target.Count == 0) return (at, 0, off);

        var open = Of(p, channel).FindAll(n => !n.Ended).ConvertAll(n => target.GetValueOrDefault(n.Row, n.Row));
        var moved = notes.FindAll(n => target.ContainsKey(n.Row));
        for (int i = moved.Count - 1; i >= 0; i--) Erase(p, channel, moved[i].Row, oneShot?.Invoke(moved[i].Instrument) == true);
        foreach (var n in moved)
            p[target[n.Row], channel] = With(p[target[n.Row], channel], n.Note, n.Instrument, n.Volume, n.Own);
        foreach (var n in moved)
            if (n.Ended && oneShot?.Invoke(n.Instrument) != true) SetLength(p, channel, target[n.Row], n.Length);
        foreach (int row in open) SetLength(p, channel, row, Open);
        return (at, target.Count, off - target.Count);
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

    /// <summary>Whether a cell has room for a value of a kind: the volume always (its own column), another in the
    /// effect that sets it already or in one of the two effect columns that is free.</summary>
    public static bool Room(TrackerCell cell, AutoKind kind) =>
        kind == AutoKind.Volume || cell.Effect == Effect(kind) || cell.Effect2 == Effect(kind) || cell.Effect == '\0' || cell.Effect2 == '\0';

    /// <summary>A row is given a value of a kind (drawn in the DAW view's lane): in the effect of the cell's that sets
    /// it already, else (the volume) in its volume column, else in the first of its two effect columns that is free.
    /// False if both hold other effects: the row is left as it is.</summary>
    public static bool Set(TrackerPattern p, int channel, int row, AutoKind kind, int value)
    {
        if (row < 0 || row >= p.Rows) return false;
        value = Math.Clamp(value, 0, Max(kind));
        var cell = p[row, channel];
        char effect = Effect(kind);
        if (cell.Effect == effect) cell = cell.WithEffect(effect, value);
        else if (cell.Effect2 == effect) cell = cell.WithEffect2(effect, value);
        else if (kind == AutoKind.Volume) cell = cell.WithVolume(value);
        else if (cell.Effect == '\0') cell = cell.WithEffect(effect, value);
        else if (cell.Effect2 == '\0') cell = cell.WithEffect2(effect, value);
        else return false;
        p[row, channel] = cell;
        return true;
    }

    /// <summary>A row's value of a kind is taken away (its effect, and for the volume its volume column's too): the
    /// value before it lasts on. False if the row set none.</summary>
    public static bool Clear(TrackerPattern p, int channel, int row, AutoKind kind)
    {
        if (row < 0 || row >= p.Rows) return false;
        var cell = p[row, channel];
        if (ValueOf(cell, kind) is null) return false;
        char effect = Effect(kind);
        if (cell.Effect == effect) cell = cell.WithEffect('\0', 0);
        if (cell.Effect2 == effect) cell = cell.WithEffect2('\0', 0);
        if (kind == AutoKind.Volume) cell = cell.WithVolume(TrackerCell.NoVolume);
        p[row, channel] = cell;
        return true;
    }

    /// <summary>A line drawn from a row's value to another row's: every row from the first (not itself) to the last
    /// is given its value on the line, or with no value (−1) loses its own. The rows that were changed.</summary>
    public static int Draw(TrackerPattern p, int channel, AutoKind kind, int fromRow, int fromValue, int toRow, int toValue)
    {
        int changed = 0, step = toRow >= fromRow ? 1 : -1, span = Math.Abs(toRow - fromRow);
        for (int i = span == 0 ? 0 : 1; i <= span; i++)
        {
            int row = fromRow + i * step;
            if (row < 0 || row >= p.Rows) continue;
            if (toValue < 0)
            {
                if (Clear(p, channel, row, kind)) changed++;
                continue;
            }
            int value = span == 0 ? toValue : (int)Math.Round(fromValue + (toValue - fromValue) * (double)i / span);
            if (ValueOf(p[row, channel], kind) != value && Set(p, channel, row, kind, value)) changed++;
        }
        return changed;
    }

    /// <summary>A curve smoothed: where rows after each other each set a value, every value but the first and the last
    /// of such a run is drawn half way to the middle of its neighbours. Rows that set nothing are left so. How many
    /// values changed; done again, the curve is smoother.</summary>
    public static int Smooth(TrackerPattern p, int channel, int rows, AutoKind kind)
    {
        var was = new int?[Math.Min(rows, p.Rows)];
        for (int r = 0; r < was.Length; r++) was[r] = ValueOf(p[r, channel], kind);
        int changed = 0;
        for (int r = 1; r < was.Length - 1; r++)
            if (was[r - 1] is { } before && was[r] is { } here && was[r + 1] is { } after && (before + 2 * here + after + 2) / 4 is var value && value != here
                && Set(p, channel, r, kind, value))
                changed++;
        return changed;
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

/// <summary>
/// The arrangement's clips taken to other places. What a channel plays at a place of the order list is a pattern's
/// column (<see cref="TrackerSong.PatternAt"/>), so a clip put at another place on its own lane is that place
/// playing the same pattern: as a pattern that comes again in the order list, one changed is both changed, and
/// clips of one pattern have one colour. A clip put on another channel's lane is a new pattern with the column
/// copied to that channel's. A place a clip is taken from plays nothing on its channel: the place's own pattern
/// where that has nothing there, else a pattern whose empty column no other place plays (one there is, or a new
/// one), so that what is written there later is that place's alone.
/// </summary>
public static class Clips
{
    /// <summary>The patterns a song's file holds, and the places of its order list.</summary>
    public const int MaxPatterns = 256, MaxPlaces = 256;

    private static bool Is(TrackerSong song, int position, int channel) =>
        position >= 0 && position < song.Order.Count && channel >= 0 && channel < TrackerSong.MaxChannels;

    private static TrackerPattern Own(TrackerSong song, int position) =>
        song.Patterns[Math.Clamp(song.Order[position], 0, song.Patterns.Count - 1)];

    private static bool ColumnEmpty(TrackerPattern p, int channel, int rows)
    {
        for (int r = 0; r < rows && r < p.Rows; r++)
            if (!p[r, channel].IsEmpty) return false;
        return true;
    }

    /// <summary>Whether a channel plays nothing at a place: no cell of its column there holds anything.</summary>
    public static bool IsEmpty(TrackerSong song, int position, int channel) =>
        !Is(song, position, channel) || ColumnEmpty(song.Patterns[song.PatternAt(position, channel)], channel, Own(song, position).Rows);

    /// <summary>Whether the song has room for the patterns a clip moved may need (two).</summary>
    public static bool Room(TrackerSong song) => song.Patterns.Count + 2 <= MaxPatterns;

    /// <summary>The channel plays nothing at a place. False if that takes a new pattern and the song has no room.</summary>
    public static bool Empty(TrackerSong song, int position, int channel)
    {
        if (!Is(song, position, channel)) return false;
        int own = song.Order[position];
        if (ColumnEmpty(song.Patterns[own], channel, int.MaxValue))
        {
            song.SetPatternAt(position, channel, own);
            return true;
        }
        for (int q = 0; q < song.Patterns.Count; q++)
        {
            if (!ColumnEmpty(song.Patterns[q], channel, int.MaxValue)) continue;
            bool elsewhere = false;
            for (int pos = 0; pos < song.Order.Count && !elsewhere; pos++) elsewhere = pos != position && song.PatternAt(pos, channel) == q;
            if (elsewhere) continue;
            song.SetPatternAt(position, channel, q);
            return true;
        }
        if (song.Patterns.Count >= MaxPatterns) return false;
        song.Patterns.Add(new TrackerPattern(song.Patterns[own].Rows));
        song.SetPatternAt(position, channel, song.Patterns.Count - 1);
        return true;
    }

    /// <summary>A place and channel play what another place and channel play: on the same channel the same pattern,
    /// on another a new pattern with the column copied there (as many rows of it as the place has). False if it is
    /// the same clip, or the song has no room for the pattern.</summary>
    public static bool Copy(TrackerSong song, int from, int fromChannel, int to, int toChannel)
    {
        if (!Is(song, from, fromChannel) || !Is(song, to, toChannel) || (from == to && fromChannel == toChannel)) return false;
        int source = song.PatternAt(from, fromChannel);
        if (fromChannel == toChannel)
        {
            song.SetPatternAt(to, toChannel, source);
            return true;
        }
        if (song.Patterns.Count >= MaxPatterns) return false;
        var column = song.Patterns[source];
        int rows = Own(song, to).Rows, has = Math.Min(column.Rows, Own(song, from).Rows);
        var copy = new TrackerPattern(rows);
        for (int r = 0; r < rows && r < has; r++) copy[r, toChannel] = column[r, fromChannel];
        song.Patterns.Add(copy);
        song.SetPatternAt(to, toChannel, song.Patterns.Count - 1);
        return true;
    }

    /// <summary>A clip taken to another place or channel: copied there, and where it was the channel plays nothing.</summary>
    public static bool Move(TrackerSong song, int from, int fromChannel, int to, int toChannel) =>
        Room(song) && Copy(song, from, fromChannel, to, toChannel) && Empty(song, from, fromChannel);

    /// <summary>The places from one to another of a song (both included) as a song of their own, to play round: the
    /// song's own patterns and instruments, its order list and the channels' own orders cut to those places. Places
    /// outside the song are left out; none in it: the whole song.</summary>
    public static TrackerSong Places(TrackerSong song, int from, int to)
    {
        from = Math.Max(0, from);
        to = Math.Min(to, song.Order.Count - 1);
        if (from > to) (from, to) = (0, song.Order.Count - 1);
        var part = new TrackerSong
        {
            Title = song.Title, Speed = song.Speed, Tempo = song.Tempo, Channels = song.Channels, Mode = song.Mode, Ym = song.Ym,
            Instruments = song.Instruments, Patterns = song.Patterns, Order = song.Order.GetRange(from, to - from + 1),
        };
        for (int pos = from; pos <= to; pos++) part.ChannelOrder.Add(pos < song.ChannelOrder.Count ? song.ChannelOrder[pos] : null);
        return part;
    }

    /// <summary>How far clips can go together: the places and channels asked for, drawn in to what all of them have
    /// room for. Places after the song's last are room (<see cref="Take"/> makes them), as many as an order list holds.</summary>
    public static (int Places, int Channels) Fit(TrackerSong song, IReadOnlyCollection<(int Place, int Channel)> clips, int byPlaces, int byChannels)
    {
        foreach (var (place, channel) in clips)
        {
            byPlaces = Math.Clamp(byPlaces, -place, Math.Max(-place, MaxPlaces - 1 - place));
            byChannels = Math.Clamp(byChannels, -channel, Math.Max(-channel, song.Channels - 1 - channel));
        }
        return (byPlaces, byChannels);
    }

    /// <summary>Clips taken together as many places and channels away (<see cref="Fit"/>), or copied there, each as
    /// <see cref="Move"/> and <see cref="Copy"/> take one: they are lifted out first and then put, so one may land
    /// where another was, and clips of the same pattern are so on another lane too. A place past the song's end is
    /// made: an empty pattern as long as the place the clip comes from. Clips that play nothing are left out. Where
    /// they are then; null, and the song as it was, if nothing would go anywhere or it has no room.</summary>
    public static List<(int Place, int Channel)>? Take(TrackerSong song, IEnumerable<(int Place, int Channel)> clips, int byPlaces, int byChannels, bool copy)
    {
        var from = new List<(int Place, int Channel)>();
        foreach (var clip in clips)
            if (!IsEmpty(song, clip.Place, clip.Channel) && !from.Contains(clip)) from.Add(clip);
        from.Sort();
        (byPlaces, byChannels) = Fit(song, from, byPlaces, byChannels);
        if (from.Count == 0 || (byPlaces == 0 && byChannels == 0)) return null;

        int patterns = song.Patterns.Count;                         // (as it was: patterns are only added, and the lists changed)
        var order = new List<int>(song.Order);
        var own = song.ChannelOrder.ConvertAll(c => (int[]?)c?.Clone());
        bool Made(TrackerPattern p)
        {
            if (song.Patterns.Count >= MaxPatterns) return false;
            song.Patterns.Add(p);
            return true;
        }
        bool All()
        {
            var plays = from.ConvertAll(c => (Pattern: song.PatternAt(c.Place, c.Channel), Own(song, c.Place).Rows));
            int last = from[^1].Place + byPlaces, first = song.Order.Count;
            for (int place = first; place <= last; place++)
            {
                int like = Math.Clamp(place - byPlaces, 0, first - 1);
                if (!Made(new TrackerPattern(Own(song, like).Rows))) return false;
                song.InsertPosition(place, song.Patterns.Count - 1);
            }
            if (!copy)
                foreach (var (place, channel) in from)
                    if (!Empty(song, place, channel)) return false;
            var copies = new Dictionary<(int Pattern, int Channel, int Rows, int Has), int>();
            for (int i = 0; i < from.Count; i++)
            {
                int place = from[i].Place + byPlaces, channel = from[i].Channel + byChannels, pattern = plays[i].Pattern;
                if (byChannels != 0)
                {
                    var column = song.Patterns[pattern];
                    var key = (pattern, channel, Rows: Own(song, place).Rows, Has: Math.Min(column.Rows, plays[i].Rows));
                    if (!copies.TryGetValue(key, out pattern))
                    {
                        var made = new TrackerPattern(key.Rows);
                        for (int r = 0; r < key.Rows && r < key.Has; r++) made[r, channel] = column[r, from[i].Channel];
                        if (!Made(made)) return false;
                        copies[key] = pattern = song.Patterns.Count - 1;
                    }
                }
                song.SetPatternAt(place, channel, pattern);
            }
            return true;
        }
        if (All()) return from.ConvertAll(c => (c.Place + byPlaces, c.Channel + byChannels));
        song.Patterns.RemoveRange(patterns, song.Patterns.Count - patterns);
        song.Order.Clear();
        song.Order.AddRange(order);
        song.ChannelOrder.Clear();
        song.ChannelOrder.AddRange(own);
        return null;
    }

    /// <summary>Clips taken out together (<see cref="Empty"/> each). How many: fewer than there were where the song has
    /// no room for the empty patterns.</summary>
    public static int EmptyAll(TrackerSong song, IEnumerable<(int Place, int Channel)> clips)
    {
        int gone = 0;
        foreach (var (place, channel) in clips)
            if (!IsEmpty(song, place, channel) && Empty(song, place, channel)) gone++;
        return gone;
    }

    /// <summary>Some rows of a place (both included) as a song of their own, to play round: one place, whose pattern is
    /// those rows with every channel's column as the place plays it.</summary>
    public static TrackerSong Rows(TrackerSong song, int place, int from, int to)
    {
        var whole = song.Composed(place);
        from = Math.Clamp(from, 0, whole.Rows - 1);
        to = Math.Clamp(to, from, whole.Rows - 1);
        return new TrackerSong
        {
            Title = song.Title, Speed = song.Speed, Tempo = song.Tempo, Channels = song.Channels, Mode = song.Mode, Ym = song.Ym,
            Instruments = song.Instruments, Patterns = [Part(whole, from, to - from + 1)], Order = [0],
        };
    }

    /// <summary>The patterns no place of the order list plays, on any channel.</summary>
    public static List<int> Unplayed(TrackerSong song)
    {
        var played = new HashSet<int>();
        for (int pos = 0; pos < song.Order.Count; pos++)
        {
            played.Add(song.Order[pos]);                            // (a place's rows are its own pattern's, whatever its channels play)
            for (int c = 0; c < TrackerSong.MaxChannels; c++) played.Add(song.PatternAt(pos, c));
        }
        var unplayed = new List<int>();
        for (int i = 0; i < song.Patterns.Count; i++)
            if (!played.Contains(i)) unplayed.Add(i);
        return unplayed;
    }

    /// <summary>The patterns no place plays taken out of the song, those after them numbered anew, and the order list
    /// with them: the song sounds as it did. How many went.</summary>
    public static int RemoveUnplayed(TrackerSong song)
    {
        var unplayed = new HashSet<int>(Unplayed(song));
        if (unplayed.Count == 0) return 0;
        var number = new int[song.Patterns.Count];
        var kept = new List<TrackerPattern>();
        for (int i = 0; i < number.Length; i++)
        {
            number[i] = kept.Count;
            if (!unplayed.Contains(i)) kept.Add(song.Patterns[i]);
        }
        int Now(int pattern) => pattern >= 0 && pattern < number.Length ? number[pattern] : pattern;
        for (int pos = 0; pos < song.Order.Count; pos++) song.Order[pos] = Now(song.Order[pos]);
        foreach (var own in song.ChannelOrder)
            for (int c = 0; own != null && c < own.Length; c++) own[c] = Now(own[c]);
        song.Patterns = kept;
        return unplayed.Count;
    }

    // The first rows of a pattern, or those from a row on, as a pattern of their own
    private static TrackerPattern Part(TrackerPattern p, int from, int rows)
    {
        var part = new TrackerPattern(rows);
        for (int r = 0; r < rows; r++)
            for (int c = 0; c < TrackerSong.MaxChannels; c++) part[r, c] = p[from + r, c];
        return part;
    }

    // A place plays a pattern on all its channels: none of them another's column
    private static void PlayWhole(TrackerSong song, int position, int pattern)
    {
        song.Order[position] = pattern;
        for (int c = 0; c < TrackerSong.MaxChannels; c++) song.SetPatternAt(position, c, pattern);
    }

    /// <summary>A place of the order list split in two at a row, for all the channels (a place is the song's, not a
    /// channel's): the rows before it stay at the place, those from it on are a new place after it. Each part is a
    /// pattern of its own with every channel's column as the place played it, so the song sounds as it did; the
    /// patterns the place played are still in the song, and other places that play them are whole as before. False
    /// if the row is not inside the place, or the song has no room for two patterns and a place more.</summary>
    public static bool Split(TrackerSong song, int position, int row)
    {
        if (position < 0 || position >= song.Order.Count) return false;
        var whole = song.Composed(position);
        if (row <= 0 || row >= whole.Rows || song.Patterns.Count + 2 > MaxPatterns || song.Order.Count >= MaxPlaces) return false;
        song.Patterns.Add(Part(whole, 0, row));
        song.Patterns.Add(Part(whole, row, whole.Rows - row));
        PlayWhole(song, position, song.Patterns.Count - 2);
        song.InsertPosition(position + 1, song.Patterns.Count - 1);
        return true;
    }

    /// <summary>A place of the order list and the one after it joined to one place: a pattern of its own with the
    /// rows of both, every channel's column as the two places played it. False if there is no place after it, the
    /// two have more rows together than a pattern holds, or the song has no room for the pattern.</summary>
    public static bool Join(TrackerSong song, int position)
    {
        if (position < 0 || position + 1 >= song.Order.Count || song.Patterns.Count >= MaxPatterns) return false;
        TrackerPattern first = song.Composed(position), second = song.Composed(position + 1);
        if (first.Rows + second.Rows > TrackerSong.MaxRows) return false;
        var joined = new TrackerPattern(first.Rows + second.Rows);
        for (int c = 0; c < TrackerSong.MaxChannels; c++)
        {
            for (int r = 0; r < first.Rows; r++) joined[r, c] = first[r, c];
            for (int r = 0; r < second.Rows; r++) joined[first.Rows + r, c] = second[r, c];
        }
        song.Patterns.Add(joined);
        song.RemovePosition(position + 1);
        PlayWhole(song, position, song.Patterns.Count - 1);
        return true;
    }
}
