using System;
using System.Collections.Generic;
using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Avalonia.Threading;

namespace Nova68.Editor.Music;

// A clip as a piano roll, the tracker's DAW view: the rows of a channel's column across, the keys of a piano
// down the left, and each note a bar from its row to where it ends (the next note, a note-off, the pattern's
// end: ClipNotes). The other channels' notes at the same place lie behind, dim. The pattern is the song, so
// what is changed here is changed in the pattern view, and the other way round.
//
// A click on an empty place puts a note there, of the instrument chosen and the length the last one was given
// (drag on to make it longer); a note is dragged to another row and pitch, by its end to another length, and
// taken away with the right button (or Alt and a click). Which of the two a press would do is seen before it
// is made: the pointer is a cross of arrows over a note's body (move) and a pair of arrows over its end
// (length), the note under it is outlined, its end lit, and the ruler's right says "move" or "length". The end
// is the last third of the note (at most 8 pixels) and the 4 pixels after it; Shift makes a drag anywhere on a
// note its length. Cmd and the wheel make the rows wider and narrower, so that short notes have room for both.
// A click on a key plays it. The keys of the keyboard are the pattern view's: the window hands them on. A
// kit's sounds are hits, a row wide, with their names on them and on the keys: they are put and moved, and
// have no length.
//
// Several notes are chosen and then handled as one. Cmd and a drag from an empty place draws a band, and the
// notes it touches are the ones chosen (with Shift too they are added to those chosen already); Cmd and a click
// on a note chooses it or lets it go, Cmd+A chooses all the clip's, Esc none. A chosen note dragged takes the
// others with it, as many rows and keys, and by its end they all grow or shrink as many rows; the right button
// on one takes them all away, as Delete does. The arrows move them: Left and Right a row (with Shift a beat),
// Up and Down a key (with Shift an octave). Cmd+C copies them and Cmd+X cuts them; Cmd+V puts the notes copied
// at the cursor's row, in this clip or another, and they are the ones chosen then, to be put right. A note
// chosen is told by the row it starts at: a channel plays one note at a time. Cmd+D puts a copy of them after
// themselves (Duplicate), Cmd+U puts them on the grid last chosen (Quantise; with none chosen: all the clip's). A
// band drawn past the view's edge, or a note held there, scrolls the view under it.
//
// A note's volume is its row's volume column (none: its instrument's own, the full 40), and is seen on it: a
// quieter note is fainter, and the ruler's right says it of the note under the pointer. Alt and the wheel over a
// note turn it up and down, four steps a notch; over one of several chosen, all of them by as much. The turns of
// one go are one step of undo. With notes chosen Alt+Up and Alt+Down do the same (with Shift a step at a time).
// (The VOL curve under the notes shows the same values, and is drawn too.)
//
// A drag along the ruler sets a loop inside the place: the beats from where it began to where it is let go (with
// Shift: the very rows) are what PLAY SONG plays round, marked on the ruler, the rest of the clip dimmed. The right
// button on the ruler ends it.
//
// Under the notes lies the automation lane: the values the clip's column sets with its volume column and its
// effects (ClipAutomation: the volume, the filter's cut-off and resonance, the pulse width, the place between
// the speakers), each a curve in a colour of its own over the same rows; at its left their names, lit where
// the clip has such values. A click on a name shows that one alone, in a lane twice as tall, again all of them.
// The one shown alone is drawn with the mouse: a press gives the row under it the value at the pointer's height
// (the lane's top the largest, its bottom 0), a drag every row it passes, on a straight line between where the
// pointer was and is, so a fast hand leaves no row out; the right button (or Alt) takes the rows' values away.
// The values are the pattern's own: the volume in the cell's volume column, the others as the effect that sets
// them (Gxx, Hxx, Ixx, 8xx) in a free effect column of the cell's two; a row with both taken by other effects
// is left, and is seen beforehand: such rows are tinted red in the lane. What a press would set is said at the
// lane's right, and marked on the row. With Shift a press draws a straight line from the value set last to here, and
// a drag takes the line's end along; Smooth rounds the curve's steps.
public class PianoRollView : Control
{
    public TrackerSong? Song { get; set; }
    public int Position { get; set; }           // the clip shown: its place in the order list …
    public int Channel { get; set; }            // … and its channel
    public int CursorRow { get; set; }
    public int PlayRow { get; set; } = -1;      // the row playing in it, −1 none
    public int Instrument { get; set; } = 1;    // the instrument a new note gets
    public bool EditMode { get; set; }
    public Func<int, int, string?>? NoteLabel { get; set; }    // a kit's sound's name for a note of an instrument
    public Func<int, bool>? IsKit { get; set; }                 // whether an instrument is a kit: its notes are hits

    public event Action? BeforeEdit;            // before the pattern changes, for undo
    public event Action? Edited;
    public event Action<int, int, int>? NotePreview;    // channel (1 – the song's channels), note, instrument
    public event Action<int>? NoteRelease;
    public event Action<int>? RowChosen;        // a click: the cursor's row
    public event Action<string>? Said;          // a line for the status bar: what was chosen, copied, put
    public event Action? NotesChosen;           // notes were chosen here: nothing else is, then

    /// <summary>The rows of the clip played round (both included), or none.</summary>
    public (int From, int To)? Loop { get; set; }
    public event Action<(int From, int To)?>? LoopChanged;      // a drag along the ruler, or the right button on it
    private (int Row, double X)? _loopPress;    // the ruler pressed: a drag from there sets the loop
    private bool _loopDrawn;                    // … once the pointer has gone 6 pixels

    private const double KeysW = 48, RulerH = 18, NoteH = 11, MinRowW = 7, MaxRowW = 30, LaneH = 68, LegendRow = 12;
    private const double ZoomMin = 4, ZoomMax = 64;
    private double _scrollX;
    private double? _rowW;                      // a row's width as it was zoomed to (Cmd and the wheel); else what fits
    private int _only = -1;                     // the one kind the automation lane shows (its place in ClipAutomation.Kinds), −1 all
    private (int Row, bool End)? _hover;        // the note under the pointer, and whether its end is: a press would give it a length
    private static readonly Cursor MoveCursor = new(StandardCursorType.SizeAll), LengthCursor = new(StandardCursorType.SizeWestEast);
    private int _topNote = 84;                  // the note of the top line shown
    private (int Pattern, int Channel) _shown = (-1, -1);
    private int _length = 4;                    // the length a new note gets: the last one set

    private enum Drag { None, Move, Length, Key, Draw, Wipe, Band }
    private Drag _drag;
    private int _drawRow, _drawValue;           // a curve drawn in the lane: the row last given a value, and the value (−1 taken away)
    private Point? _lanePoint;                  // the pointer over the lane's rows
    private (int Pattern, int Channel, int Kind, int Row, int Value)? _drawnLast;  // the value a curve was given last: Shift draws a line from it
    private (int Row, int Value)? _line;        // a straight line drawn: where it starts
    private bool _lineHover;                    // Shift held over the lane: the line a press would draw is shown
    private static readonly Cursor DrawCursor = new(StandardCursorType.Cross);

    // The scroll bars are the view's own, as the arrangement's: the keys' at the notes' right (the notes go far above
    // and below what is seen), and one under the notes when the rows are wider than the view (Cmd and the wheel)
    private const double BarT = 11;
    private enum Bar { None, Across, Down }
    private Bar _bar, _barOver;                 // the thumb held, and the one the pointer is over
    private double _barGrab;                    // where in the thumb it is held
    private int _dragRow, _dragGrab;            // the note dragged: its row, and how far into it it was taken
    private int _dragFrom;                      // … the row it had when the drag began …
    private TrackerCell[]? _dragColumn;         // … and the column as it was then: each move is made from it
    private bool _dragOneShot;                  // a kit's hit
    private int _dragLength;                    // … and the length the drag last gave it
    private bool _dragChanged;
    private int _sounding = -1;                 // the note heard while the button is down

    // The notes chosen, by the rows they start at, and the clip they are in; the band that chooses them, in the
    // notes' own coordinates (pixels from the first row and the highest key: it stays on its notes when the view
    // scrolls), and what was chosen before it (Shift: the band adds)
    private readonly HashSet<int> _chosen = new();
    private (int Pattern, int Channel) _chosenIn = (-1, -1);
    private (Point From, Point To)? _band;
    private HashSet<int>? _bandBefore;
    private List<RollNote>? _dragNotes;         // the chosen notes dragged together, as they were when the drag began …
    private (int Rows, int Notes) _dragBy;      // … and how far the drag has taken them
    private int _dragNote, _dragSpan;           // the note taken hold of: its key and its length then
    private double _turn;                       // Alt and the wheel: what is turned of a volume step and not yet a whole one …
    private long _turnAt;                       // … when it was turned last, and on which note: a new go is a new step of undo
    private int _turnRow = -1;
    private readonly DispatcherTimer _edge;     // a band or a note held at the view's edge: the view scrolls under it …
    private Point _dragAt;                      // … where the pointer is
    private double _edgeKeys;                   // … and what is scrolled of a key and not yet a whole one
    private static readonly string CmdKey = OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl", AltKey = OperatingSystem.IsMacOS() ? "Option" : "Alt";

    private readonly Typeface _typeface = new("Menlo, Consolas, Courier New, " + Themes.JetBrainsMono);
    private readonly Dictionary<(string, IBrush, double), FormattedText> _textCache = new();

    public PianoRollView()
    {
        Focusable = true;
        ClipToBounds = true;
        ResourcesChanged += (_, _) => { _textCache.Clear(); InvalidateVisual(); };
        _edge = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(40) };
        _edge.Tick += (_, _) => EdgeScroll();
    }

    private IBrush Res(string key, IBrush fallback) =>
        this.TryFindResource(key, ActualThemeVariant, out var o) && o is IBrush b ? b : fallback;

    private FormattedText Text(string s, IBrush brush, double size)
    {
        if (!_textCache.TryGetValue((s, brush, size), out var ft))
        {
            if (_textCache.Count > 2000) _textCache.Clear();
            ft = new FormattedText(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _typeface, size, brush);
            _textCache[(s, brush, size)] = ft;
        }
        return ft;
    }

    /// <summary>The pattern whose column the clip is, and the rows of it that are played there (the place's own
    /// pattern's, if that is shorter).</summary>
    private (TrackerPattern Pattern, int Index, int Rows)? Clip
    {
        get
        {
            if (Song is not { } song || Position < 0 || Position >= song.Order.Count) return null;
            int index = song.PatternAt(Position, Channel);
            if (index < 0 || index >= song.Patterns.Count) return null;
            var main = song.Patterns[Math.Clamp(song.Order[Position], 0, song.Patterns.Count - 1)];
            return (song.Patterns[index], index, Math.Min(main.Rows, song.Patterns[index].Rows));
        }
    }

    private bool OneShot(int instrument) => IsKit?.Invoke(instrument) == true;

    // The rows a note is drawn over, and taken hold of by: a kit's hit one
    private int Span(RollNote n, int rows) => OneShot(n.Instrument) ? 1 : Math.Max(1, Math.Min(n.Length, rows - n.Row));

    private RollNote? NoteAt(TrackerPattern p, int rows, int row, int note)
    {
        foreach (var n in ClipNotes.Of(p, Channel))
            if (n.Note == note && row >= n.Row && row < n.Row + Span(n, rows)) return n;
        return null;
    }

    private double RowW(int rows) => _rowW ?? Math.Clamp(ViewW / Math.Max(1, rows), MinRowW, MaxRowW);

    // The notes chosen in the clip shown: another clip has none, and a row whose note is gone is one no longer
    private HashSet<int> ChosenIn((TrackerPattern Pattern, int Index, int Rows) clip)
    {
        if (_chosenIn != (clip.Index, Channel))
        {
            _chosen.Clear();
            _chosenIn = (clip.Index, Channel);
        }
        _chosen.RemoveWhere(r => r < 0 || r >= clip.Rows || clip.Pattern[r, Channel].Note < 0);
        return _chosen;
    }

    /// <summary>The rows of the notes chosen, the first first.</summary>
    public int[] ChosenRows
    {
        get
        {
            if (Clip is not { } clip) return [];
            var rows = new List<int>(ChosenIn(clip));
            rows.Sort();
            return rows.ToArray();
        }
    }

    /// <summary>None of the notes chosen any more.</summary>
    public void ChooseNone()
    {
        if (_chosen.Count == 0) return;
        _chosen.Clear();
        InvalidateVisual();
    }

    private static string Notes(int count) => count == 1 ? "1 note" : $"{count} notes";

    // What is said of the notes' own effects (NoteEffects) when some found no room where the notes went: how many they
    // had, and where they are now. Nothing if all of them did.
    private string LeftOut(int had, IEnumerable<int> rows)
    {
        if (Clip is not { } clip) return "";
        int left = had - Effects(ClipNotes.Chosen(clip.Pattern, Channel, rows));
        return left <= 0 ? "" : $" {left} of {(had == 1 ? "its" : "their")} effects had no room beside the row's own (Undo gives {(left == 1 ? "it" : "them")} back).";
    }

    private static int Effects(IEnumerable<RollNote> notes)
    {
        int count = 0;
        foreach (var n in notes) count += n.Own.Count;
        return count;
    }

    // A point of the view in the notes' own coordinates: pixels from the first row, and from the highest key's top
    private Point Content(Point p) => new(p.X - KeysW + _scrollX, (ClipNotes.HighestNote - _topNote) * NoteH + p.Y - RulerH);

    // The notes a band touches
    private IEnumerable<int> InBand(TrackerPattern pattern, int rows, Point from, Point to)
    {
        double rowW = RowW(rows);
        int row0 = (int)Math.Floor(Math.Min(from.X, to.X) / rowW), row1 = (int)Math.Floor(Math.Max(from.X, to.X) / rowW);
        int high = ClipNotes.HighestNote - (int)Math.Floor(Math.Min(from.Y, to.Y) / NoteH), low = ClipNotes.HighestNote - (int)Math.Floor(Math.Max(from.Y, to.Y) / NoteH);
        foreach (var n in ClipNotes.Of(pattern, Channel))
            if (n.Row < rows && n.Row <= row1 && n.Row + Span(n, rows) - 1 >= row0 && n.Note <= high && n.Note >= low) yield return n.Row;
    }

    /// <summary>A key that is the roll's own: with notes chosen Esc (none of them), Delete, the arrows (they move:
    /// a row or a key, with Shift a beat or an octave), Cmd+C and Cmd+X; Cmd+A (all the clip's notes), and Cmd+V
    /// while notes copied here are what was copied last. False: the key is the pattern's.</summary>
    public bool OwnKey(Key key, KeyModifiers mods)
    {
        if (Clip is not { } clip) return false;
        var chosen = ChosenIn(clip);
        bool shift = mods.HasFlag(KeyModifiers.Shift);
        if (mods.HasFlag(KeyModifiers.Alt))
        {
            // Alt and Up or Down: the volume of the notes chosen (none: the pattern's own keys)
            if (chosen.Count == 0 || key is not (Key.Up or Key.Down) || mods.HasFlag(KeyModifiers.Meta) || mods.HasFlag(KeyModifiers.Control)) return false;
            int by = (key == Key.Up ? 1 : -1) * (shift ? 1 : 4);
            var turned = ClipNotes.Chosen(clip.Pattern, Channel, chosen);
            if (!turned.Exists(n => Math.Clamp(ClipNotes.Loudness(n) + by, 0, 64) != ClipNotes.Loudness(n)))
            {
                Said?.Invoke(by > 0 ? "As loud as a note is: 40." : "As quiet as a note is: 00.");
                return true;
            }
            BeforeEdit?.Invoke();
            ClipNotes.Louder(clip.Pattern, Channel, chosen, by);
            Edited?.Invoke();
            Said?.Invoke(turned.Count == 1 ? $"The note's volume: {ClipNotes.Loudness(ClipNotes.Chosen(clip.Pattern, Channel, chosen)[0]):X2} (of 40)."
                : $"The volume of {turned.Count} notes {(by > 0 ? "up" : "down")} by {Math.Abs(by)}.");
            InvalidateVisual();
            return true;
        }
        if (mods.HasFlag(KeyModifiers.Meta) || mods.HasFlag(KeyModifiers.Control))
        {
            switch (key)
            {
                case Key.A when !shift:
                    chosen.Clear();
                    foreach (var n in ClipNotes.Of(clip.Pattern, Channel))
                        if (n.Row < clip.Rows) chosen.Add(n.Row);
                    Said?.Invoke(chosen.Count == 0 ? "The clip has no notes to choose." : ChosenSays(chosen.Count));
                    if (chosen.Count > 0) NotesChosen?.Invoke();
                    InvalidateVisual();
                    return true;
                case Key.C when !shift && chosen.Count > 0:
                case Key.X when !shift && chosen.Count > 0:
                    ClipNotes.Clipboard = ClipNotes.Copy(clip.Pattern, Channel, chosen, clip.Rows);
                    int copied = ClipNotes.Clipboard.Count;
                    if (key == Key.X)
                    {
                        BeforeEdit?.Invoke();
                        ClipNotes.EraseAll(clip.Pattern, Channel, chosen, OneShot);
                        chosen.Clear();
                        Edited?.Invoke();
                    }
                    Said?.Invoke($"{Notes(copied)} {(key == Key.X ? "cut" : "copied")}: {CmdKey}+V puts {(copied == 1 ? "it" : "them")} at the cursor's row, in this clip or another.");
                    InvalidateVisual();
                    return true;
                case Key.V when !shift && ClipNotes.Clipboard is { Count: > 0 } copy:
                    int row = Math.Clamp(CursorRow, 0, clip.Rows - 1);
                    BeforeEdit?.Invoke();
                    var put = ClipNotes.Paste(clip.Pattern, Channel, row, copy, OneShot, clip.Rows);
                    chosen.Clear();
                    chosen.UnionWith(put);
                    Edited?.Invoke();
                    Said?.Invoke(put.Count == copy.Count ? $"{Notes(put.Count)} put at row {row:D2}, and chosen: a drag or the arrows move them (Esc: let them go).{LeftOut(Effects(copy), put)}"
                        : $"{put.Count} of the {copy.Count} notes put at row {row:D2}: the others would start past the clip's end.");
                    InvalidateVisual();
                    return true;
            }
            return false;
        }
        if (chosen.Count == 0) return false;
        switch (key)
        {
            case Key.Escape:
                chosen.Clear();
                Said?.Invoke("No note chosen.");
                InvalidateVisual();
                return true;
            case Key.Delete:
            case Key.Back:
                BeforeEdit?.Invoke();
                int gone = ClipNotes.EraseAll(clip.Pattern, Channel, chosen, OneShot);
                chosen.Clear();
                Edited?.Invoke();
                Said?.Invoke($"{Notes(gone)} taken away (Undo gives {(gone == 1 ? "it" : "them")} back).");
                InvalidateVisual();
                return true;
            case Key.Left: Nudge(clip, shift ? -4 : -1, 0); return true;
            case Key.Right: Nudge(clip, shift ? 4 : 1, 0); return true;
            case Key.Up: Nudge(clip, 0, shift ? 12 : 1); return true;
            case Key.Down: Nudge(clip, 0, shift ? -12 : -1); return true;
        }
        return false;
    }

    private static string ChosenSays(int count) =>
        $"{Notes(count)} chosen: a drag or the arrows move {(count == 1 ? "it" : "them")}, Delete takes {(count == 1 ? "it" : "them")} away, {CmdKey}+C copies (Esc: none).";

    // The notes chosen go as many rows and keys, if all of them have room for all of it (an octave is not made less)
    private void Nudge((TrackerPattern Pattern, int Index, int Rows) clip, int byRows, int byNotes)
    {
        var notes = ClipNotes.Chosen(clip.Pattern, Channel, _chosen);
        if (notes.Count == 0 || ClipNotes.Fit(notes, clip.Rows, byRows, byNotes) != (byRows, byNotes))
        {
            Said?.Invoke(byRows != 0 ? "No room that way: a note chosen is at the clip's edge." : "No room that way: a note chosen is at the keys' end.");
            return;
        }
        BeforeEdit?.Invoke();
        var at = ClipNotes.MoveAll(clip.Pattern, Channel, _chosen, byRows, byNotes, OneShot, clip.Rows);
        _chosen.Clear();
        _chosen.UnionWith(at);
        Edited?.Invoke();
        if (LeftOut(Effects(notes), at) is { Length: > 0 } left) Said?.Invoke(left.TrimStart());
        InvalidateVisual();
    }

    /// <summary>The notes chosen copied to after themselves, in whole beats (ClipNotes.Duplicate): the copies are the
    /// ones chosen then, so that done again it goes on.</summary>
    public void Duplicate()
    {
        if (Clip is not { } clip) return;
        var chosen = ChosenIn(clip);
        var notes = ClipNotes.Chosen(clip.Pattern, Channel, chosen);
        if (notes.Count == 0) return;
        if (notes[0].Row + ClipNotes.Stride(notes, OneShot, clip.Rows) is var at && at >= clip.Rows)
        {
            Said?.Invoke($"No room for a copy after {(notes.Count == 1 ? "it" : "them")}: the clip has {clip.Rows} rows.");
            return;
        }
        BeforeEdit?.Invoke();
        var put = ClipNotes.Duplicate(clip.Pattern, Channel, chosen, OneShot, clip.Rows);
        chosen.Clear();
        chosen.UnionWith(put);
        Edited?.Invoke();
        if (put.Count > 0) Choose(put[0], clip.Rows);
        Said?.Invoke(put.Count == notes.Count ? $"{Notes(put.Count)} copied to row {at:D2}, and chosen: {CmdKey}+D goes on from there.{LeftOut(Effects(notes), put)}"
            : $"{put.Count} of the {notes.Count} notes copied to row {at:D2}: the others would start past the clip's end.");
        InvalidateVisual();
    }

    /// <summary>The notes chosen, or with none chosen all the clip's, put on the nearest row that is a multiple of a
    /// grid (ClipNotes.Quantise).</summary>
    public void Quantise(int grid)
    {
        if (Clip is not { } clip) return;
        var chosen = ChosenIn(clip);
        bool all = chosen.Count == 0;
        var rows = new List<int>();
        foreach (var n in ClipNotes.Of(clip.Pattern, Channel))
            if (n.Row < clip.Rows && (all || chosen.Contains(n.Row))) rows.Add(n.Row);
        if (rows.Count == 0)
        {
            Said?.Invoke("The clip has no notes to quantise.");
            return;
        }
        var was = ClipNotes.Column(clip.Pattern, Channel);
        int effects = Effects(ClipNotes.Chosen(clip.Pattern, Channel, rows));
        var (at, moved, left) = ClipNotes.Quantise(clip.Pattern, Channel, rows, grid, OneShot, clip.Rows);
        string stay = left == 0 ? "" : $" {Notes(left)} {(left == 1 ? "stays" : "stay")} where {(left == 1 ? "it is" : "they are")}: the nearest row has a note, or is past the clip's end.";
        if (moved == 0)
        {
            Said?.Invoke(left == 0 ? $"{(rows.Count == 1 ? "The note is" : "The notes are")} on every {Nth(grid)} row already." : stay.TrimStart());
            return;
        }
        var now = ClipNotes.Column(clip.Pattern, Channel);          // (the song as it was is what Undo keeps)
        ClipNotes.Restore(clip.Pattern, Channel, was);
        BeforeEdit?.Invoke();
        ClipNotes.Restore(clip.Pattern, Channel, now);
        if (!all)
        {
            chosen.Clear();
            chosen.UnionWith(at);
        }
        Edited?.Invoke();
        Said?.Invoke($"{Notes(moved)} moved to every {Nth(grid)} row.{stay}{LeftOut(effects, at)}");
        InvalidateVisual();
    }

    /// <summary>A number as a row is counted by it: 2nd, 3rd, 4th.</summary>
    public static string Nth(int n) => n + (n == 1 ? "st" : n == 2 ? "nd" : n == 3 ? "rd" : "th");

    /// <summary>The curve shown alone smoothed (ClipAutomation.Smooth); all of them shown: said how it is done.</summary>
    public void Smooth()
    {
        if (Clip is not { } clip) return;
        if (_only < 0)
        {
            Said?.Invoke("Show the curve to smooth alone first: a click on its name at the left of the curves.");
            return;
        }
        var kind = ClipAutomation.Kinds[_only];
        var was = ClipNotes.Column(clip.Pattern, Channel);
        int changed = ClipAutomation.Smooth(clip.Pattern, Channel, clip.Rows, kind);
        if (changed == 0)
        {
            Said?.Invoke($"Nothing to smooth: {ClipAutomation.Name(kind)} has no rows after each other whose values step.");
            return;
        }
        var now = ClipNotes.Column(clip.Pattern, Channel);
        ClipNotes.Restore(clip.Pattern, Channel, was);
        BeforeEdit?.Invoke();
        ClipNotes.Restore(clip.Pattern, Channel, now);
        Edited?.Invoke();
        Said?.Invoke($"{ClipAutomation.Name(kind)} smoothed: {changed} values changed (again: smoother).");
        InvalidateVisual();
    }

    // The rows' room: the view without the keys and the keys' scroll bar
    private double ViewW => Math.Max(0, Bounds.Width - KeysW - BarT);
    private bool BarAcross => Clip is { } c && c.Rows * RowW(c.Rows) > ViewW + 0.5;
    private double NotesBottom => Bottom - (BarAcross ? BarT : 0);
    private const int AllNotes = ClipNotes.HighestNote - ClipNotes.LowestNote + 1;

    private Rect? Thumb(Bar bar)
    {
        if (bar == Bar.Down)
        {
            double track = NotesBottom - RulerH;
            if (AllNotes <= VisibleNotes || track <= 0) return null;
            var (at, len) = ScrollThumb.Of(track, VisibleNotes, AllNotes, ClipNotes.HighestNote - _topNote, 24);
            return new Rect(Bounds.Width - BarT, RulerH + at, BarT, len);
        }
        if (bar == Bar.Across && BarAcross && Clip is { } c)
        {
            var (at, len) = ScrollThumb.Of(ViewW, ViewW, c.Rows * RowW(c.Rows), _scrollX);
            return new Rect(KeysW + at, Bottom - BarT, len, BarT);
        }
        return null;
    }

    private Bar BarAt(Point p) =>
        p.Y < RulerH || p.Y >= Bottom ? Bar.None :
        p.X >= Bounds.Width - BarT ? Bar.Down :
        BarAcross && p.Y >= Bottom - BarT && p.X >= KeysW ? Bar.Across : Bar.None;

    /// <summary>The top key shown and how far the rows are scrolled, for a test.</summary>
    public (int TopNote, double X) Scrolled => (_topNote, _scrollX);

    // The automation lane's height (none where the view is too low for it), and where the notes end above it
    // (twice as tall with one kind shown alone, which is drawn there: a pixel is then a smaller step)
    private double Lane => Bounds.Height < 190 ? 0 : _only >= 0 && Bounds.Height >= 300 ? Math.Min(LaneH * 2, Math.Floor(Bounds.Height * 0.42)) : LaneH;
    private double LegendTop => Bounds.Height - 4 - ClipAutomation.Kinds.Length * LegendRow;

    // The value of a kind at a height in the lane: its top the largest, its bottom 0
    private int LaneValue(double y, AutoKind kind)
    {
        double inTop = Bottom + 5, inH = Lane - 10;
        return (int)Math.Round(Math.Clamp((inTop + inH - y) / inH, 0, 1) * ClipAutomation.Max(kind));
    }
    private double Bottom => Bounds.Height - Lane;
    private int VisibleNotes => Math.Max(1, (int)((NotesBottom - RulerH) / NoteH));

    /// <summary>A curve's colour: the volume's, the cut-off's, the resonance's, the pulse width's, the pan's.</summary>
    public static Color AutoColor(AutoKind kind, byte alpha = 255) => kind switch
    {
        AutoKind.Volume => Color.FromArgb(alpha, 240, 196, 64),
        AutoKind.Cutoff => Color.FromArgb(alpha, 80, 200, 255),
        AutoKind.Resonance => Color.FromArgb(alpha, 255, 120, 170),
        AutoKind.Width => Color.FromArgb(alpha, 130, 230, 140),
        _ => Color.FromArgb(alpha, 190, 150, 255),
    };

    // What a press at a point would take hold of: the note there, and whether by its end (its length) or its body
    // (to move it). The end is the last third of it, at most 8 pixels, and the 4 pixels after it where no other
    // note is; a kit's hit has none.
    private (RollNote Note, bool End)? Grab(TrackerPattern p, int rows, Point at)
    {
        int row = RowAt(at.X, rows), note = NoteAt(at.Y);
        if (row < 0 || row >= rows) return null;
        double rowW = RowW(rows);
        double X(int r) => KeysW + r * rowW - _scrollX;
        if (NoteAt(p, rows, row, note) is { } n)
        {
            if (OneShot(n.Instrument)) return (n, false);
            double end = X(n.Row + Span(n, rows));
            return (n, end - at.X <= Math.Clamp((end - X(n.Row)) / 3, 3, 8));
        }
        if (row > 0 && at.X - X(row) <= 4 && NoteAt(p, rows, row - 1, note) is { } before && !OneShot(before.Instrument)
            && before.Row + Span(before, rows) == row)
            return (before, true);
        return null;
    }
    private static bool IsBlack(int note) => (note % 12) is 1 or 3 or 6 or 8 or 10;

    /// <summary>An instrument's colour: its notes the same wherever they are.</summary>
    public static Color InstrumentColor(int instrument, byte alpha = 255) => ArrangeView.PatternColor(instrument * 3 + 1, alpha);

    // A clip shown for the first time: the keys its notes are on in the middle (none: around C-4)
    private void Centre(TrackerPattern pattern, int index)
    {
        if (_shown == (index, Channel)) return;
        _shown = (index, Channel);
        int lo = int.MaxValue, hi = int.MinValue;
        foreach (var n in ClipNotes.Of(pattern, Channel)) { lo = Math.Min(lo, n.Note); hi = Math.Max(hi, n.Note); }
        int mid = lo > hi ? 66 : (lo + hi) / 2;
        _topNote = mid + VisibleNotes / 2;
        _scrollX = 0;
    }

    private void ClampScroll(int rows, double rowW)
    {
        _topNote = Math.Clamp(_topNote, Math.Min(ClipNotes.HighestNote, ClipNotes.LowestNote + VisibleNotes - 1), ClipNotes.HighestNote);
        _scrollX = Math.Clamp(_scrollX, 0, Math.Max(0, rows * rowW - ViewW));
    }

    private double NoteY(int note) => RulerH + (_topNote - note) * NoteH;
    private int NoteAt(double y) => _topNote - (int)Math.Floor((y - RulerH) / NoteH);

    public override void Render(DrawingContext ctx)
    {
        var bg = Res("AmosCanvasBg", Brushes.Black);
        var fg = Res("AmosInputFg", Brushes.White);
        var label = Res("AmosLabelFg", Brushes.LightBlue);
        var title = Res("AmosTitleFg", Brushes.Yellow);
        var panel = Res("AmosPanelBg", Brushes.DarkBlue);
        var border = Res("AmosPanelBorder", Brushes.LightBlue);
        double w = Bounds.Width, h = Bounds.Height;
        ctx.FillRectangle(bg, new Rect(Bounds.Size));
        if (Clip is not { } clip || Song is not { } song) return;
        Centre(clip.Pattern, clip.Index);
        double rowW = RowW(clip.Rows);
        ClampScroll(clip.Rows, rowW);
        double lane = Lane, full = h;
        h = Bottom;                                 // (the notes: above the automation lane)

        var fgColor = fg is ISolidColorBrush sb ? sb.Color : Colors.White;
        IBrush Faint(byte a) => new SolidColorBrush(Color.FromArgb(a, fgColor.R, fgColor.G, fgColor.B));
        var blackKey = Faint(14);
        var rowLine = new Pen(Faint(16));
        var beatLine = new Pen(Faint(40));
        var barLine = new Pen(Faint(80));
        var octaveLine = new Pen(Faint(46));
        double X(int row) => KeysW + row * rowW - _scrollX;

        using (ctx.PushClip(new Rect(KeysW, RulerH, Math.Max(0, w - KeysW), Math.Max(0, h - RulerH))))
        {
            // The keys' lines: the black keys' darker, a line under each C
            for (int n = _topNote; n >= ClipNotes.LowestNote && NoteY(n) < h; n--)
            {
                double y = NoteY(n);
                if (IsBlack(n)) ctx.FillRectangle(blackKey, new Rect(KeysW, y, w - KeysW, NoteH));
                if (n % 12 == 0) ctx.DrawLine(octaveLine, new Point(KeysW, y + NoteH), new Point(w, y + NoteH));
            }
            // The rows: every fourth a beat, every sixteenth a bar
            for (int r = 0; r <= clip.Rows; r++)
            {
                double x = X(r);
                if (x < KeysW - 1 || x > w) continue;
                ctx.DrawLine(r % 16 == 0 ? barLine : r % 4 == 0 ? beatLine : rowLine, new Point(x, RulerH), new Point(x, h));
            }
            if (X(clip.Rows) < w) ctx.FillRectangle(Faint(20), new Rect(X(clip.Rows), RulerH, w - X(clip.Rows), h - RulerH));
            if (CursorRow >= 0 && CursorRow < clip.Rows)
                ctx.FillRectangle(new SolidColorBrush(EditMode ? Color.FromArgb(70, 200, 40, 40) : Color.FromArgb(60, 60, 120, 255)),
                    new Rect(X(CursorRow), RulerH, rowW, h - RulerH));
            if (PlayRow >= 0 && PlayRow < clip.Rows)
                ctx.FillRectangle(new SolidColorBrush(Color.FromArgb(80, 40, 200, 80)), new Rect(X(PlayRow), RulerH, rowW, h - RulerH));

            // The other channels' notes there, behind
            var ghost = Faint(46);
            for (int c = 0; c < song.Channels; c++)
            {
                if (c == Channel) continue;
                var other = song.Patterns[song.PatternAt(Position, c)];
                foreach (var n in ClipNotes.Of(other, c))
                {
                    if (n.Row >= clip.Rows) break;
                    double y = NoteY(n.Note);
                    if (y + NoteH < RulerH || y > h) continue;
                    ctx.FillRectangle(ghost, new Rect(X(n.Row) + 1, y + 3, Math.Max(2, Span(n, clip.Rows) * rowW - 2), NoteH - 6));
                }
            }

            // Its own notes
            var chosen = ChosenIn(clip);
            foreach (var n in ClipNotes.Of(clip.Pattern, Channel))
            {
                if (n.Row >= clip.Rows) break;
                double y = NoteY(n.Note);
                if (y + NoteH < RulerH || y > h) continue;
                double x = X(n.Row), len = Math.Max(3, Span(n, clip.Rows) * rowW - 1);
                var r = new Rect(x + 0.5, y + 0.5, len, NoteH - 1);
                byte alpha = (byte)(n.Volume == TrackerCell.NoVolume ? 235 : 110 + Math.Clamp(n.Volume, 0, 64) * 125 / 64);
                ctx.DrawRectangle(new SolidColorBrush(InstrumentColor(n.Instrument, alpha)), new Pen(new SolidColorBrush(InstrumentColor(n.Instrument))), r, 2, 2);
                if (n.Ended && !OneShot(n.Instrument)) ctx.FillRectangle(new SolidColorBrush(Color.FromArgb(150, 20, 22, 32)), new Rect(r.Right - 2, r.Y + 1, 2, r.Height - 2));
                bool isChosen = chosen.Contains(n.Row);
                if (isChosen)                       // a note chosen: lit, with an edge in the titles' colour
                {
                    ctx.FillRectangle(Faint(70), r, 2);
                    ctx.DrawRectangle(null, new Pen(title, 2), r.Inflate(1), 3, 3);
                }
                if (_hover is { } hover && (hover.Row == n.Row || (isChosen && chosen.Contains(hover.Row))))
                {
                    // The note a press would take (the chosen ones go together): outlined, and its end lit where the
                    // press would give it its length
                    ctx.DrawRectangle(null, new Pen(fg, 1.5), r, 2, 2);
                    if (hover.End && !OneShot(n.Instrument))
                    {
                        double grip = Math.Clamp(len / 3, 3, 8);
                        ctx.FillRectangle(fg, new Rect(r.Right - grip, r.Y, grip, r.Height));
                    }
                }
                if (NoteLabel?.Invoke(n.Instrument, n.Note) is { } name && len >= 10)
                {
                    // A hit's name beside it, where the hit itself has no room for it
                    bool inside = len >= 22;
                    ctx.DrawText(Text(name.Trim(), inside ? new SolidColorBrush(Color.FromRgb(20, 22, 32)) : Faint(150), 8), new Point(inside ? x + 3 : x + len + 3, y));
                }
            }
            if (Loop is { } round)                  // the loop: the rows outside it dimmed, its edges lines
            {
                double lx0 = X(Math.Clamp(round.From, 0, clip.Rows)), lx1 = X(Math.Clamp(round.To + 1, 0, clip.Rows));
                var bgColor = bg is ISolidColorBrush solid ? solid.Color : Colors.Black;
                var dim = new SolidColorBrush(Color.FromArgb(120, bgColor.R, bgColor.G, bgColor.B));
                if (lx0 > KeysW) ctx.FillRectangle(dim, new Rect(KeysW, RulerH, lx0 - KeysW, h - RulerH));
                if (lx1 < w) ctx.FillRectangle(dim, new Rect(Math.Max(KeysW, lx1), RulerH, w - Math.Max(KeysW, lx1), h - RulerH));
                ctx.DrawLine(new Pen(title, 1.5), new Point(lx0, RulerH), new Point(lx0, h));
                ctx.DrawLine(new Pen(title, 1.5), new Point(lx1, RulerH), new Point(lx1, h));
            }
            if (_band is { } band)                  // the band that chooses
            {
                double top = RulerH - (ClipNotes.HighestNote - _topNote) * NoteH;
                var r = new Rect(new Point(KeysW + band.From.X - _scrollX, top + band.From.Y), new Point(KeysW + band.To.X - _scrollX, top + band.To.Y));
                ctx.DrawRectangle(Faint(26), new Pen(title, 1, new DashStyle([3, 3], 0)), r);
            }
        }

        // The ruler: the rows' numbers at the beats
        ctx.FillRectangle(panel, new Rect(0, 0, w, RulerH));
        using (ctx.PushClip(new Rect(KeysW, 0, Math.Max(0, w - KeysW), RulerH)))
        {
            for (int r = 0; r < clip.Rows; r += rowW >= 14 ? 4 : 16)
            {
                double x = X(r);
                if (x >= KeysW - 20 && x <= w)
                    ctx.DrawText(Text(r.ToString("D2", CultureInfo.InvariantCulture), r % 16 == 0 ? title : label, 10), new Point(x + 2, 3));
            }
            if (Loop is { } played)                 // the loop on the ruler: a bar under its rows' numbers, a hook at each end
            {
                double lx0 = X(Math.Clamp(played.From, 0, clip.Rows)), lx1 = X(Math.Clamp(played.To + 1, 0, clip.Rows));
                ctx.FillRectangle(title, new Rect(lx0, RulerH - 4, Math.Max(2, lx1 - lx0), 3));
                ctx.FillRectangle(title, new Rect(lx0, RulerH - 9, 2, 8));
                ctx.FillRectangle(title, new Rect(lx1 - 2, RulerH - 9, 2, 8));
            }
        }
        {
            // What a press would do, said at the ruler's right; else how many notes are chosen, or how they are
            int count = ChosenIn(clip).Count;
            bool all = _hover is { } on && count > 1 && _chosen.Contains(on.Row);
            string? line = _loopPress != null && _loopDrawn && Loop is { } set ? $"loop: rows {set.From:D2} – {set.To:D2}  ·  Shift: by the row"
                : _hover is { } over
                ? all ? over.End ? $"drag: the length of {count} notes" : $"drag: move {count} notes  ·  Shift: their length"
                    : over.End ? "drag: length" : "drag: move  ·  Shift: length"
                : _drag == Drag.Band ? $"{Notes(count)} chosen"
                : count > 0 ? $"{Notes(count)} chosen  ·  Esc: none"
                : w >= 520 ? $"{CmdKey}+drag: choose notes" : null;
            if (_hover is { } loud && _drag == Drag.None && w >= 640 && loud.Row < clip.Rows && clip.Pattern[loud.Row, Channel] is { Note: >= 0 } cell)
                line += $"  ·  {AltKey}+wheel: volume {(cell.Volume == TrackerCell.NoVolume ? 64 : cell.Volume):X2}";
            if (line != null)
            {
                var says = Text(line, _hover != null || count > 0 ? title : label, 10);
                ctx.FillRectangle(panel, new Rect(w - says.Width - 12, 0, says.Width + 12, RulerH));
                ctx.DrawText(says, new Point(w - says.Width - 6, 3));
            }
        }

        // The keys
        ctx.FillRectangle(panel, new Rect(0, RulerH, KeysW, Math.Max(0, h - RulerH)));
        using (ctx.PushClip(new Rect(0, RulerH, KeysW, Math.Max(0, h - RulerH))))
        {
            var white = new SolidColorBrush(Color.FromRgb(232, 232, 226));
            var black = new SolidColorBrush(Color.FromRgb(36, 38, 48));
            var edge = new Pen(new SolidColorBrush(Color.FromArgb(70, 0, 0, 0)));
            for (int n = _topNote; n >= ClipNotes.LowestNote && NoteY(n) < h; n--)
            {
                double y = NoteY(n);
                var key = new Rect(0, y, IsBlack(n) ? KeysW * 0.62 : KeysW - 1, NoteH);
                ctx.DrawRectangle(n == _sounding ? title : IsBlack(n) ? black : white, edge, key);
                string? name = NoteLabel?.Invoke(Instrument, n)?.Trim();
                if (name == "??") continue;                     // (a kit, and no sound of it on that key)
                if (name is { Length: > 0 } || n % 12 == 0)
                    ctx.DrawText(Text(name is { Length: > 0 } ? name : TrackerCell.NoteName(n), IsBlack(n) && n != _sounding ? white : black, 8),
                        new Point(KeysW - 26, y - 0.5));
            }
        }
        ctx.FillRectangle(panel, new Rect(0, 0, KeysW, RulerH));
        ctx.DrawText(Text($"{Position:D2}·{Channel + 1:D2}", title, 10), new Point(4, 3));
        // The scroll bars: the keys' at the right of the notes, the rows' under them
        ctx.FillRectangle(panel, new Rect(w - BarT, RulerH, BarT, Math.Max(0, h - RulerH)));
        if (BarAcross) ctx.FillRectangle(panel, new Rect(KeysW, h - BarT, Math.Max(0, w - KeysW), BarT));
        foreach (var bar in new[] { Bar.Down, Bar.Across })
            if (Thumb(bar) is { } thumb)
                ctx.FillRectangle(Faint((byte)(_bar == bar ? 190 : _barOver == bar ? 140 : 90)),
                    thumb.Deflate(new Thickness(bar == Bar.Across ? 1 : 3, bar == Bar.Across ? 3 : 1)), 3);
        if (lane > 0) DrawLane(ctx, clip.Pattern, clip.Rows, rowW, h, lane, Faint, panel, border, title);
        ctx.DrawLine(new Pen(border), new Point(KeysW, 0), new Point(KeysW, full));
        ctx.DrawLine(new Pen(border), new Point(0, RulerH), new Point(w, RulerH));
    }

    // The automation lane, from top down lane pixels: the kinds' names at the left, and across the rows each kind's
    // values as a curve: level while a value lasts, a slope where the player glides to the next row's, a dot at
    // each row that sets one
    private void DrawLane(DrawingContext ctx, TrackerPattern pattern, int rows, double rowW, double top, double lane,
        Func<byte, IBrush> faint, IBrush panel, IBrush border, IBrush title)
    {
        double w = Bounds.Width, x0 = KeysW;
        double X(int row) => KeysW + row * rowW - _scrollX;
        double inTop = top + 5, inH = lane - 10;
        ctx.FillRectangle(faint(10), new Rect(x0, top, Math.Max(0, w - x0), lane));
        using (ctx.PushClip(new Rect(x0, top, Math.Max(0, w - x0), lane)))
        {
            for (int r = 0; r <= rows; r += 4)
            {
                double x = X(r);
                if (x >= x0 - 1 && x <= w) ctx.DrawLine(new Pen(faint((byte)(r % 16 == 0 ? 70 : 30))), new Point(x, top), new Point(x, top + lane));
            }
            ctx.DrawLine(new Pen(faint(24)), new Point(x0, inTop + inH / 2), new Point(w, inTop + inH / 2));
            if (CursorRow >= 0 && CursorRow < rows)
                ctx.FillRectangle(new SolidColorBrush(EditMode ? Color.FromArgb(50, 200, 40, 40) : Color.FromArgb(44, 60, 120, 255)), new Rect(X(CursorRow), top, rowW, lane));
            if (PlayRow >= 0 && PlayRow < rows)
                ctx.FillRectangle(new SolidColorBrush(Color.FromArgb(60, 40, 200, 80)), new Rect(X(PlayRow), top, rowW, lane));
            for (int k = 0; k < ClipAutomation.Kinds.Length; k++)
            {
                if (_only >= 0 && _only != k) continue;
                var kind = ClipAutomation.Kinds[k];
                var points = ClipAutomation.Points(pattern, Channel, rows, kind);
                if (points.Count == 0) continue;
                double Y(int value) => inTop + inH - inH * value / ClipAutomation.Max(kind);
                var line = new Pen(new SolidColorBrush(AutoColor(kind)), 1.6);
                var step = new Pen(new SolidColorBrush(AutoColor(kind, 110)), 1);
                var dot = new SolidColorBrush(AutoColor(kind));
                for (int i = 0; i < points.Count; i++)
                {
                    var pt = points[i];
                    double x = X(pt.Row), y = Y(pt.Value);
                    bool next = i + 1 < points.Count && points[i + 1].Row == pt.Until;
                    if (pt.Glides && next) ctx.DrawLine(line, new Point(x, y), new Point(X(pt.Until), Y(points[i + 1].Value)));
                    else
                    {
                        ctx.DrawLine(line, new Point(x, y), new Point(X(pt.Until), y));
                        if (next) ctx.DrawLine(step, new Point(X(pt.Until), y), new Point(X(pt.Until), Y(points[i + 1].Value)));
                    }
                    if (rowW >= 6) ctx.FillRectangle(dot, new Rect(x - 1.5, y - 1.5, 3, 3));
                }
            }
            if (_only >= 0 && ClipAutomation.Kinds[_only] != AutoKind.Volume)
            {
                // The rows that have no room for the kind drawn: both effect columns another effect's
                var closed = new SolidColorBrush(Color.FromArgb(46, 255, 70, 70));
                for (int r = 0; r < rows; r++)
                    if (!ClipAutomation.Room(pattern[r, Channel], ClipAutomation.Kinds[_only]) && X(r) + rowW >= x0 && X(r) <= w)
                        ctx.FillRectangle(closed, new Rect(X(r), top, rowW, lane));
            }
            if (_only >= 0 && _lanePoint is { } on)
            {
                // The value a press would set, marked on its row (with Shift: the line to it from the one set last)
                var kind = ClipAutomation.Kinds[_only];
                int row = Math.Clamp(RowAt(on.X, rows), 0, rows - 1);
                double y = inTop + inH - inH * LaneValue(on.Y, kind) / ClipAutomation.Max(kind);
                if ((_line ?? (_lineHover && Clip is { } shown ? LineStart(shown.Index) : null)) is { } start)
                    ctx.DrawLine(new Pen(title, 1.2, new DashStyle([3, 3], 0)), new Point(X(start.Row), inTop + inH - inH * start.Value / ClipAutomation.Max(kind)), new Point(X(row), y));
                ctx.DrawLine(new Pen(new SolidColorBrush(AutoColor(kind, 70)), 1), new Point(x0, y), new Point(w, y));
                if (_drag != Drag.Wipe) ctx.DrawRectangle(null, new Pen(new SolidColorBrush(AutoColor(kind)), 1.5), new Rect(X(row) - 3, y - 3, 6, 6));
            }
        }
        if (_lanePoint is { } at)                   // what a press would do, said at the lane's right
        {
            string says = "a name at the left: its curve is drawn here";
            if (_only >= 0)
            {
                var kind = ClipAutomation.Kinds[_only];
                int row = Math.Clamp(RowAt(at.X, rows), 0, rows - 1);
                string where = $"{ClipAutomation.Name(kind)} {LaneValue(at.Y, kind):X2}  ·  row {row:D2}";
                says = _drag switch
                {
                    Drag.Wipe => $"{ClipAutomation.Name(kind)}  ·  row {row:D2}: taken away",
                    _ when !ClipAutomation.Room(pattern[row, Channel], kind) => $"{ClipAutomation.Name(kind)}  ·  row {row:D2}: both its effect columns are taken",
                    Drag.Draw => where,
                    _ when _lineHover && Clip is { } shown && LineStart(shown.Index) is { } start => $"{where}  ·  a line from row {start.Row:D2}",
                    _ => where + "  ·  drag: draw  ·  Shift: a line  ·  right button: take away",
                };
            }
            var text = Text(says, title, 10);
            ctx.FillRectangle(panel, new Rect(w - text.Width - 12, top + 1, text.Width + 12, 15));
            ctx.DrawText(text, new Point(w - text.Width - 6, top + 2));
        }
        // Their names: lit where the clip sets such values, the one shown alone marked
        ctx.FillRectangle(panel, new Rect(0, top, KeysW, lane));
        for (int k = 0; k < ClipAutomation.Kinds.Length; k++)
        {
            var kind = ClipAutomation.Kinds[k];
            bool has = ClipAutomation.Has(pattern, Channel, rows, kind);
            double y = LegendTop + k * LegendRow;      // (from the bottom: a name stays where it is when the lane grows)
            if (_only == k) ctx.FillRectangle(faint(40), new Rect(2, y, KeysW - 4, LegendRow));
            ctx.FillRectangle(new SolidColorBrush(AutoColor(kind, (byte)(has ? 255 : 70))), new Rect(5, y + 4, 6, 4));
            ctx.DrawText(Text(ClipAutomation.Name(kind), has ? new SolidColorBrush(AutoColor(kind)) : faint(90), 9), new Point(15, y));
        }
        ctx.DrawLine(new Pen(border), new Point(0, top), new Point(w, top));
    }

    private int RowAt(double x, int rows) => (int)Math.Floor((x - KeysW + _scrollX) / RowW(rows));

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        Focus();
        if (Clip is not { } clip) return;
        var p = e.GetPosition(this);
        var props = e.GetCurrentPoint(this).Properties;
        if (p.Y < RulerH)
        {
            if (p.X < KeysW) return;
            e.Handled = true;
            if (props.IsRightButtonPressed)         // the loop ended
            {
                if (Loop != null) LoopChanged?.Invoke(null);
                return;
            }
            if (!props.IsLeftButtonPressed) return;
            int ruled = RowAt(p.X, clip.Rows);
            Choose(ruled, clip.Rows);
            _loopPress = (Math.Clamp(ruled, 0, clip.Rows - 1), p.X);    // (a drag from here sets the loop)
            _loopDrawn = false;
            e.Pointer.Capture(this);
            return;
        }
        if (BarAt(p) is var bar && bar != Bar.None)
        {
            // A scroll bar: its thumb taken hold of, or beside it a view's height (or width) that way
            if (props.IsLeftButtonPressed)
            {
                if (Thumb(bar) is { } thumb)
                {
                    double held = bar == Bar.Across ? p.X : p.Y, from = bar == Bar.Across ? thumb.X : thumb.Y, len = bar == Bar.Across ? thumb.Width : thumb.Height;
                    if (held >= from && held <= from + len)
                    {
                        _bar = bar;
                        _barGrab = held - from;
                        e.Pointer.Capture(this);
                    }
                    else if (bar == Bar.Across) _scrollX += (held < from ? -1 : 1) * ViewW * 0.9;
                    else _topNote += (held < from ? 1 : -1) * Math.Max(1, VisibleNotes - 1);
                }
                InvalidateVisual();
            }
            e.Handled = true;
            return;
        }
        if (Lane > 0 && p.Y >= Bottom)              // the automation lane: a name shows it alone, and that one is drawn
        {
            e.Handled = true;
            if (p.X >= KeysW)
            {
                int laneRow = RowAt(p.X, clip.Rows);
                if (laneRow < 0 || laneRow >= clip.Rows) return;
                Choose(laneRow, clip.Rows);
                if (_only < 0) return;              // (all of them shown: the row is chosen, nothing drawn)
                var kind = ClipAutomation.Kinds[_only];
                bool wipe = props.IsRightButtonPressed || e.KeyModifiers.HasFlag(KeyModifiers.Alt);
                if (!wipe && !props.IsLeftButtonPressed) return;
                _drag = wipe ? Drag.Wipe : Drag.Draw;
                _dragChanged = false;
                _drawRow = laneRow;
                _lanePoint = p;
                _lineHover = false;
                e.Pointer.Capture(this);
                if (!wipe && e.KeyModifiers.HasFlag(KeyModifiers.Shift))
                {
                    // Shift: a straight line, from the value set last (none in this curve yet: from here)
                    _line = LineStart(clip.Index) ?? (laneRow, LaneValue(p.Y, kind));
                    _dragColumn = ClipNotes.Column(clip.Pattern, Channel);
                    LineTo(clip.Pattern, kind, laneRow, LaneValue(p.Y, kind));
                }
                else DrawTo(clip.Pattern, kind, laneRow, wipe ? -1 : LaneValue(p.Y, kind));
                InvalidateVisual();
                return;
            }
            int k = (int)Math.Floor((p.Y - LegendTop) / LegendRow);
            if (k < 0 || k >= ClipAutomation.Kinds.Length) return;
            _only = _only == k ? -1 : k;
            _lanePoint = null;
            Cursor = Cursor.Default;
            InvalidateVisual();
            return;
        }
        int note = NoteAt(p.Y);
        if (note < ClipNotes.LowestNote || note > ClipNotes.HighestNote) return;
        e.Handled = true;
        if (p.X < KeysW)                            // a key: heard
        {
            _drag = Drag.Key;
            Sound(note, Instrument);
            e.Pointer.Capture(this);
            return;
        }
        int row = RowAt(p.X, clip.Rows);
        var grab = row >= 0 && row < clip.Rows ? Grab(clip.Pattern, clip.Rows, p) : null;
        RollNote? at = grab?.Note;
        bool hit = at != null;
        bool erase = props.IsRightButtonPressed || e.KeyModifiers.HasFlag(KeyModifiers.Alt);
        var chosen = ChosenIn(clip);
        if (!erase && props.IsLeftButtonPressed && (e.KeyModifiers.HasFlag(KeyModifiers.Meta) || e.KeyModifiers.HasFlag(KeyModifiers.Control)))
        {
            // Cmd: notes are chosen. A note is chosen or let go; from an empty place a band is drawn, and the notes
            // it touches are the ones chosen (with Shift: added to those chosen already)
            if (hit)
            {
                if (!chosen.Remove(at!.Value.Row)) chosen.Add(at.Value.Row);
                if (chosen.Count > 0) NotesChosen?.Invoke();
                Said?.Invoke(chosen.Count == 0 ? "No note chosen." : ChosenSays(chosen.Count));
            }
            else
            {
                _bandBefore = e.KeyModifiers.HasFlag(KeyModifiers.Shift) ? new HashSet<int>(chosen) : null;
                if (_bandBefore == null) chosen.Clear();
                _band = (Content(p), Content(p));
                _drag = Drag.Band;
                Hover(null);
                Cursor = DrawCursor;
                e.Pointer.Capture(this);
            }
            InvalidateVisual();
            return;
        }
        if (row < 0 || row >= clip.Rows) return;
        if (erase)
        {
            if (!hit) return;
            BeforeEdit?.Invoke();
            if (chosen.Count > 1 && chosen.Contains(at!.Value.Row))
            {
                // One of the notes chosen: they all go
                int gone = ClipNotes.EraseAll(clip.Pattern, Channel, chosen, OneShot);
                Said?.Invoke($"{Notes(gone)} taken away (Undo gives them back).");
                chosen.Clear();
            }
            else ClipNotes.Erase(clip.Pattern, Channel, at!.Value.Row, OneShot(at.Value.Instrument));
            Edited?.Invoke();
            InvalidateVisual();
            return;
        }
        if (!props.IsLeftButtonPressed) return;
        e.Pointer.Capture(this);
        if (hit)
        {
            var n = at!.Value;
            // One of several chosen: they go together. Another note: it alone, and none is chosen
            if (!chosen.Contains(n.Row)) chosen.Clear();
            _dragNotes = chosen.Count > 1 ? ClipNotes.Chosen(clip.Pattern, Channel, chosen) : null;
            _dragBy = (0, 0);
            _dragNote = n.Note;
            _dragSpan = n.Length;
            _dragOneShot = OneShot(n.Instrument);
            _drag = !_dragOneShot && (grab!.Value.End || e.KeyModifiers.HasFlag(KeyModifiers.Shift)) ? Drag.Length : Drag.Move;
            _dragRow = _dragFrom = n.Row;
            _dragGrab = Math.Clamp(row - n.Row, 0, Math.Max(0, Span(n, clip.Rows) - 1));
            _hover = (n.Row, _drag == Drag.Length);
            Cursor = _drag == Drag.Length ? LengthCursor : MoveCursor;
            _dragLength = n.Ended ? n.Length : -1;
            _dragChanged = false;
            _dragColumn = ClipNotes.Column(clip.Pattern, Channel);
            Choose(n.Row, clip.Rows);
            if (_drag == Drag.Move) Sound(n.Note, n.Instrument);
            return;
        }
        // An empty place: a note there, and the drag goes on to give it its length (a kit's hit: to move it)
        chosen.Clear();
        _dragNotes = null;
        BeforeEdit?.Invoke();
        _dragOneShot = OneShot(Instrument);
        ClipNotes.Put(clip.Pattern, Channel, row, note, Instrument, _dragOneShot ? 0 : _length);
        _drag = _dragOneShot ? Drag.Move : Drag.Length;
        _dragRow = _dragFrom = row;
        _dragGrab = 0;
        _dragLength = _length;
        _dragChanged = true;
        _dragColumn = ClipNotes.Column(clip.Pattern, Channel);
        Choose(row, clip.Rows);
        Sound(note, Instrument);
        Edited?.Invoke();
        InvalidateVisual();
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (Clip is not { } clip) return;
        var p = e.GetPosition(this);
        if (_loopPress is { } ruler)                // along the ruler: the beats (Shift: the rows) from where it began to here
        {
            if (!_loopDrawn && Math.Abs(p.X - ruler.X) < 6) return;
            _loopDrawn = true;
            int here = Math.Clamp(RowAt(Math.Clamp(p.X, KeysW, KeysW + Math.Max(1, ViewW) - 1), clip.Rows), 0, clip.Rows - 1);
            int first = Math.Min(ruler.Row, here), last = Math.Max(ruler.Row, here);
            if (!e.KeyModifiers.HasFlag(KeyModifiers.Shift))
                (first, last) = (first / ClipNotes.Beat * ClipNotes.Beat, Math.Min(clip.Rows - 1, last / ClipNotes.Beat * ClipNotes.Beat + ClipNotes.Beat - 1));
            Loop = (first, last);
            InvalidateVisual();
            return;
        }
        if (_bar != Bar.None)
        {
            // The thumb follows the pointer, and the view the thumb
            if (_bar == Bar.Across) _scrollX = ScrollThumb.Scrolled(ViewW, ViewW, clip.Rows * RowW(clip.Rows), p.X - _barGrab - KeysW);
            else _topNote = ClipNotes.HighestNote - (int)Math.Round(ScrollThumb.Scrolled(NotesBottom - RulerH, VisibleNotes, AllNotes, p.Y - _barGrab - RulerH, 24));
            InvalidateVisual();
            return;
        }
        if (_drag == Drag.None)                     // over a note: what a press would do is shown
        {
            var onBar = BarAt(p);
            if (onBar != _barOver) { _barOver = onBar; InvalidateVisual(); }
            if (onBar != Bar.None)                  // (over a scroll bar: nothing of the notes')
            {
                Hover(null);
                LaneHover(null);
                return;
            }
            var over = p.X >= KeysW && p.Y >= RulerH && p.Y < Bottom ? Grab(clip.Pattern, clip.Rows, p) : null;
            bool length = over is { } o && !OneShot(o.Note.Instrument) && (o.End || e.KeyModifiers.HasFlag(KeyModifiers.Shift));
            Hover(over is { } g ? (g.Note.Row, length) : null);
            LaneHover(Lane > 0 && p.Y >= Bottom && p.X >= KeysW ? p : null, e.KeyModifiers.HasFlag(KeyModifiers.Shift));
            return;
        }
        _dragAt = p;
        DragTo(clip, p);
        // A band, or a note, held near an edge (or past it): the view goes on scrolling under it
        if (EdgeSpeed(p) != (0, 0)) _edge.Start(); else _edge.Stop();
    }

    // How fast the view scrolls with a band or a note held at its edge, or past it: pixels a tick across (a band's: a
    // note's row is the cursor's, which is brought into view anyway) and down
    private (double Dx, double Dy) EdgeSpeed(Point p)
    {
        const double edge = 14;
        if (_drag is not (Drag.Band or Drag.Move)) return (0, 0);
        static double Speed(double into) => Math.Clamp(into / edge, 0.15, 2.5) * 8;
        double left = KeysW + edge, right = KeysW + ViewW - edge, top = RulerH + edge, bottom = NotesBottom - edge;
        return (_drag == Drag.Band && BarAcross ? p.X < left ? -Speed(left - p.X) : p.X > right ? Speed(p.X - right) : 0 : 0,
            p.Y < top ? -Speed(top - p.Y) : p.Y > bottom ? Speed(p.Y - bottom) : 0);
    }

    private void EdgeScroll()
    {
        if (_drag is not (Drag.Band or Drag.Move) || Clip is not { } clip) { _edge.Stop(); return; }
        var (dx, dy) = EdgeSpeed(_dragAt);
        double x = _scrollX;
        int top = _topNote;
        _scrollX += dx;
        _edgeKeys += dy / NoteH;
        int keys = (int)Math.Truncate(_edgeKeys);
        _edgeKeys -= keys;
        _topNote -= keys;
        ClampScroll(clip.Rows, RowW(clip.Rows));
        if (dx == 0 && dy == 0) { _edge.Stop(); return; }
        if (_scrollX == x && _topNote == top) return;               // (not yet a whole key, or at the end)
        DragTo(clip, _dragAt);
        InvalidateVisual();
    }

    // What the drag under way does with the pointer at a point
    private void DragTo((TrackerPattern Pattern, int Index, int Rows) clip, Point p)
    {
        if (_drag is Drag.Draw or Drag.Wipe)        // a curve drawn in the lane: every row passed, on the line from the last
        {
            if (_only < 0) { _drag = Drag.None; return; }
            var kind = ClipAutomation.Kinds[_only];
            _lanePoint = new Point(Math.Max(KeysW, p.X), Math.Clamp(p.Y, Bottom, Bounds.Height));
            int drawn = Math.Clamp(RowAt(p.X, clip.Rows), 0, clip.Rows - 1);
            if (_line != null) LineTo(clip.Pattern, kind, drawn, LaneValue(p.Y, kind));
            else DrawTo(clip.Pattern, kind, drawn, _drag == Drag.Wipe ? -1 : LaneValue(p.Y, kind));
            InvalidateVisual();
            return;
        }
        if (_drag == Drag.Band)                     // the band: the notes it touches are the ones chosen
        {
            if (_band is not { } band) { _drag = Drag.None; return; }
            var to = Content(new Point(Math.Clamp(p.X, KeysW, Bounds.Width - BarT), Math.Clamp(p.Y, RulerH, NotesBottom)));
            _band = (band.From, to);
            var chosen = ChosenIn(clip);
            chosen.Clear();
            if (_bandBefore != null) chosen.UnionWith(_bandBefore);
            chosen.UnionWith(InBand(clip.Pattern, clip.Rows, band.From, to));
            InvalidateVisual();
            return;
        }
        // (a note moved stays in the view, which scrolls under it at its edge)
        int note = Math.Clamp(NoteAt(_drag == Drag.Move ? Math.Clamp(p.Y, RulerH, NotesBottom - 1) : p.Y), ClipNotes.LowestNote, ClipNotes.HighestNote);
        if (_drag == Drag.Key)
        {
            if (note != _sounding) Sound(note, Instrument);
            return;
        }
        int row = Math.Clamp(RowAt(p.X, clip.Rows), 0, clip.Rows - 1);
        var cell = clip.Pattern[_dragRow, Channel];
        if (cell.Note < 0 || _dragColumn == null || _dragColumn.Length != clip.Pattern.Rows) { _drag = Drag.None; return; }
        if (_dragNotes is { } together)
        {
            // The notes chosen go together, from where they were when the drag began: as many rows and keys as the
            // one held (as far as all of them have room), or by its end as many rows longer or shorter
            if (_drag == Drag.Length)
            {
                int length = Math.Max(1, row - _dragFrom + 1);
                if (length == _dragLength) return;
                _dragLength = length;
                Change();
                ClipNotes.Restore(clip.Pattern, Channel, _dragColumn);
                ClipNotes.Lengthen(clip.Pattern, Channel, _chosen, length - _dragSpan, OneShot);
            }
            else
            {
                var by = ClipNotes.Fit(together, clip.Rows, row - _dragGrab - _dragFrom, note - _dragNote);
                if (by == _dragBy) return;
                bool key = by.Notes != _dragBy.Notes;
                _dragBy = by;
                Change();
                ClipNotes.Restore(clip.Pattern, Channel, _dragColumn);
                var rows = new List<int>(together.Count);
                foreach (var n in together) rows.Add(n.Row);
                var at = ClipNotes.MoveAll(clip.Pattern, Channel, rows, by.Rows, by.Notes, OneShot, clip.Rows);
                _chosen.Clear();
                _chosen.UnionWith(at);
                _dragRow = _dragFrom + by.Rows;
                _hover = (_dragRow, false);
                Choose(_dragRow, clip.Rows);
                if (key) Sound(_dragNote + by.Notes, cell.Instrument);
            }
            Edited?.Invoke();
            InvalidateVisual();
            return;
        }
        if (_drag == Drag.Length)
        {
            int length = Math.Max(1, row - _dragRow + 1);
            if (length == _dragLength) return;
            _dragLength = length;
            Change();
            ClipNotes.Restore(clip.Pattern, Channel, _dragColumn);
            ClipNotes.SetLength(clip.Pattern, Channel, _dragRow, length);
            _length = length;
        }
        else
        {
            int to = Math.Clamp(row - _dragGrab, 0, clip.Rows - 1);
            if (to == _dragRow && note == cell.Note) return;
            Change();
            // Moved from where it was when the drag began: a note it is dragged across is as it was after it
            ClipNotes.Restore(clip.Pattern, Channel, _dragColumn);
            if (!ClipNotes.Move(clip.Pattern, Channel, _dragFrom, to, note, _dragOneShot)) return;
            _dragRow = to;
            _hover = (to, false);
            Choose(to, clip.Rows);
            if (note != _sounding) Sound(note, cell.Instrument);
        }
        Edited?.Invoke();
        InvalidateVisual();
    }

    // The lane's curve goes on to a row and a value (−1: the rows passed lose theirs). The first row of a drag
    // that changes is where the song as it was is kept: a press that changes nothing leaves nothing to undo.
    private void DrawTo(TrackerPattern pattern, AutoKind kind, int row, int value)
    {
        var was = _dragChanged ? null : ClipNotes.Column(pattern, Channel);
        int changed = ClipAutomation.Draw(pattern, Channel, kind, _drawRow, _drawValue, row, value);
        _drawRow = row;
        _drawValue = value;
        if (changed == 0) return;
        if (was != null)
        {
            var now = ClipNotes.Column(pattern, Channel);
            ClipNotes.Restore(pattern, Channel, was);
            Change();
            ClipNotes.Restore(pattern, Channel, now);
        }
        Edited?.Invoke();
    }

    // Where a line drawn with Shift starts: the value last set in the curve shown, if it is this clip's
    private (int Row, int Value)? LineStart(int pattern) =>
        _drawnLast is { } last && last.Pattern == pattern && last.Channel == Channel && last.Kind == _only ? (last.Row, last.Value) : null;

    // The line's end put at a row and a value: the column as it was before the line, and the line drawn on it
    private void LineTo(TrackerPattern pattern, AutoKind kind, int row, int value)
    {
        if (_line is not { } from || _dragColumn == null || _dragColumn.Length != pattern.Rows) return;
        ClipNotes.Restore(pattern, Channel, _dragColumn);
        int changed = ClipAutomation.Draw(pattern, Channel, kind, from.Row, from.Value, row, value);
        _drawRow = row;
        _drawValue = value;
        if (changed > 0 && !_dragChanged)
        {
            var now = ClipNotes.Column(pattern, Channel);
            ClipNotes.Restore(pattern, Channel, _dragColumn);
            Change();
            ClipNotes.Restore(pattern, Channel, now);
        }
        if (_dragChanged) Edited?.Invoke();
    }

    // The pointer over the lane's rows, or not: with one kind shown alone it is a cross there, and what a press
    // would set is shown (with Shift: the line it would draw)
    private void LaneHover(Point? at, bool line = false)
    {
        _lineHover = line && at != null && _only >= 0;
        if (at == null && _lanePoint == null) return;
        bool draws = at != null && _only >= 0;
        if (draws) Cursor = DrawCursor;
        else if (_lanePoint != null && _hover == null) Cursor = Cursor.Default;
        _lanePoint = at;
        InvalidateVisual();
    }

    // The first change of a drag: the song as it was is kept, to go back to
    private void Change()
    {
        if (_dragChanged) return;
        _dragChanged = true;
        BeforeEdit?.Invoke();
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (_drag is Drag.Draw or Drag.Wipe or Drag.Band || _bar != Bar.None) InvalidateVisual();
        if (_drag == Drag.Band)
        {
            Cursor = Cursor.Default;
            Said?.Invoke(_chosen.Count == 0 ? "No note chosen." : ChosenSays(_chosen.Count));
            if (_chosen.Count > 0) NotesChosen?.Invoke();
        }
        if (_drag == Drag.Move && _dragChanged && _dragColumn is { } from && _dragFrom < from.Length
            && LeftOut(_dragNotes is { } together ? Effects(together) : NoteEffects.Of(from[_dragFrom]).Count,
                       _dragNotes != null ? _chosen : [_dragRow]) is { Length: > 0 } left) Said?.Invoke(left.TrimStart());
        if (_drag == Drag.Draw && _only >= 0 && Clip is { } drawn) _drawnLast = (drawn.Index, Channel, _only, _drawRow, _drawValue);
        var looped = _loopPress != null && _loopDrawn ? Loop : null;
        _loopPress = null;
        _loopDrawn = false;
        _line = null;
        _edge.Stop();
        _bar = Bar.None;
        _drag = Drag.None;
        _dragColumn = null;
        _dragNotes = null;
        _band = null;
        _bandBefore = null;
        e.Pointer.Capture(null);
        Silence();
        Hover(null);
        if (looped != null) LoopChanged?.Invoke(looped);
    }

    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        if (_barOver != Bar.None) { _barOver = Bar.None; InvalidateVisual(); }
        if (_drag == Drag.None)
        {
            Hover(null);
            LaneHover(null);
        }
    }

    // The note under the pointer, and whether a press would give it its length: seen on it, and by the pointer
    private void Hover((int Row, bool End)? hover)
    {
        if (hover == _hover) return;
        _hover = hover;
        Cursor = hover is { } h ? h.End ? LengthCursor : MoveCursor : Cursor.Default;
        InvalidateVisual();
    }

    protected override void OnPointerCaptureLost(PointerCaptureLostEventArgs e)
    {
        base.OnPointerCaptureLost(e);
        _loopPress = null;
        _loopDrawn = false;
        _line = null;
        _edge.Stop();
        _bar = Bar.None;
        _drag = Drag.None;
        _dragColumn = null;
        _dragNotes = null;
        _band = null;
        _bandBefore = null;
        Silence();
    }

    private void Choose(int row, int rows)
    {
        if (row < 0 || row >= rows) return;
        RowChosen?.Invoke(row);
    }

    private void Sound(int note, int instrument)
    {
        if (_sounding >= 0) NoteRelease?.Invoke(Channel + 1);
        _sounding = note;
        NotePreview?.Invoke(Channel + 1, note, instrument > 0 ? instrument : Instrument);
        InvalidateVisual();
    }

    private void Silence()
    {
        if (_sounding < 0) return;
        _sounding = -1;
        NoteRelease?.Invoke(Channel + 1);
        InvalidateVisual();
    }

    /// <summary>The row brought into view, if the clip is wider than the view: the cursor's, the playing row.</summary>
    public void Show(int row)
    {
        if (Clip is not { } clip || Bounds.Width <= KeysW) return;
        double rowW = RowW(clip.Rows), x = row * rowW, view = ViewW;
        if (x < _scrollX) _scrollX = Math.Max(0, x - view * 0.1);
        else if (x + rowW > _scrollX + view) _scrollX = x - view * 0.1;
    }

    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        if (e.KeyModifiers.HasFlag(KeyModifiers.Alt))
        {
            // Alt and the wheel over a note: its volume, four steps a notch (over one of several chosen: all of them)
            var at = e.GetPosition(this);
            if (Clip is { } c && at.X >= KeysW && at.Y >= RulerH && at.Y < NotesBottom && Grab(c.Pattern, c.Rows, at) is { } g)
            {
                _turn += (e.Delta.Y + e.Delta.X) * 4;
                int by = (int)Math.Truncate(_turn);
                _turn -= by;
                var chosen = ChosenIn(c);
                IEnumerable<int> rows = chosen.Count > 1 && chosen.Contains(g.Note.Row) ? chosen : [g.Note.Row];
                var notes = ClipNotes.Chosen(c.Pattern, Channel, rows);
                if (by != 0 && notes.Exists(n => Math.Clamp(ClipNotes.Loudness(n) + by, 0, 64) != ClipNotes.Loudness(n)))
                {
                    long now = Environment.TickCount64;
                    if (now - _turnAt > 800 || _turnRow != g.Note.Row) BeforeEdit?.Invoke();
                    _turnAt = now;
                    _turnRow = g.Note.Row;
                    ClipNotes.Louder(c.Pattern, Channel, rows, by);
                    int volume = ClipNotes.Loudness(ClipNotes.Chosen(c.Pattern, Channel, [g.Note.Row])[0]);
                    Edited?.Invoke();
                    Said?.Invoke(notes.Count > 1 ? $"The volume of {notes.Count} notes {(by > 0 ? "up" : "down")} by {Math.Abs(by)}: this one's is {volume:X2}."
                        : $"The note's volume: {volume:X2} (of 40).");
                }
            }
            InvalidateVisual();
            e.Handled = true;
            return;
        }
        if (e.KeyModifiers.HasFlag(KeyModifiers.Meta) || e.KeyModifiers.HasFlag(KeyModifiers.Control))
        {
            // Cmd and the wheel: the rows wider or narrower, the row under the pointer staying where it is
            if (Clip is { } clip)
            {
                double was = RowW(clip.Rows), x = Math.Max(0, e.GetPosition(this).X - KeysW);
                double now = Math.Clamp(was * Math.Pow(1.15, e.Delta.Y), ZoomMin, ZoomMax);
                _rowW = now;
                _scrollX = (_scrollX + x) / was * now - x;
            }
        }
        else if (e.KeyModifiers.HasFlag(KeyModifiers.Shift)) _scrollX -= (e.Delta.Y + e.Delta.X) * 48;
        else
        {
            _topNote += (int)Math.Round(e.Delta.Y * 3);
            _scrollX -= e.Delta.X * 48;
        }
        InvalidateVisual();
        e.Handled = true;
    }
}
