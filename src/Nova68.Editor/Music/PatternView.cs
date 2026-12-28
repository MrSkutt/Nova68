using System;
using System.Collections.Generic;
using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;

namespace Nova68.Editor.Music;

// The pattern in the tracker: four to eight channels with note, instrument, volume and effect per row.
// The cursor row stays still in the middle of the view and the pattern scrolls past, as in ProTracker.
public class PatternView : Control
{
    // Columns in a channel: note, instrument (two digits), volume (two digits), effect, parameter (two
    // digits), and in a maxYMiser song a second effect and its parameter
    private const int ColNote = 0, ColInstHi = 1, ColInstLo = 2, ColVolHi = 3, ColVolLo = 4, ColEffect = 5, ColParamHi = 6, ColParamLo = 7;
    private const int ColEffect2 = 8, ColParam2Hi = 9, ColParam2Lo = 10;

    // Two effects a line in a song in YM mode, as maxYMiser has them
    private bool TwoEffects => Song?.Ym != null;
    private int ColumnsPerChannel => TwoEffects ? 11 : 8;

    // Character position of each column within the cell "C-4 01 40 A04" ("C-4 01 40 A04 X37")
    private static readonly int[] ColumnChar = { 0, 4, 5, 7, 8, 10, 11, 12, 14, 15, 16 };
    private static readonly int[] ColumnWidth = { 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 };
    private int CellChars => TwoEffects ? 17 : 13;
    private const int ChannelGapChars = 2;
    private const int RowNumberChars = 4;

    public TrackerSong? Song { get; set; }
    public int PatternIndex { get; set; }
    // The place in the order list shown (-1: none): with it, each channel shows and edits the pattern
    // it plays there, which may be another than the place's own
    public int Position { get; set; } = -1;
    public int CursorRow { get; private set; }
    public int CursorChannel { get; private set; }
    public int CursorColumn { get; private set; }
    public int Octave { get; set; } = 4;
    public int EditStep { get; set; } = 1;
    public int Instrument { get; set; } = 1;   // the instrument new notes get

    /// <summary>What a cell's note shows instead of its name (a drum kit's: its sound's short name), or null.</summary>
    public Func<int, int, string?>? NoteLabel { get; set; }
    public bool EditMode { get; set; }   // off when the tracker opens: the keys play without writing
    public int PlayRow { get; set; } = -1;     // the row being played, -1 = none
    public bool[] Muted { get; } = new bool[TrackerSong.MaxChannels];

    // How many channels the song has (4 – 32)
    public int ChannelCount => Song?.Channels ?? TrackerSong.DefaultChannels;

    // When the channels do not all fit, the view shows VisibleChannels of them from FirstChannel and
    // follows the cursor sideways
    public int FirstChannel { get; private set; }
    public int VisibleChannels => Math.Max(1, Math.Min(_fits, ChannelCount));
    private int _fits = TrackerSong.MaxChannels;
    public bool IsChannelVisible(int c) => c >= FirstChannel && c < FirstChannel + VisibleChannels;

    // Events to the window
    public event Action? BeforeEdit;                 // before the pattern changes, for undo
    public event Action? Edited;                     // after a change
    public event Action<int, int>? NotePreview;      // channel (1 – the song's channels), note
    public event Action<int>? NoteRelease;           // channel (1 – the song's channels)
    public event Action<string>? Command;            // "play-song", "play-pattern", "play-cursor", "stop", "toggle-edit", "octave", "undo", "redo", "save"
    public event Action? MuteChanged;
    public event Action? CursorMoved;

    // Selection: a block of whole cells, from the anchor to the cursor
    private int _anchorRow = -1, _anchorChannel;
    private bool _dragging;

    // The clipboard is shared between all patterns
    private static TrackerCell[,]? _clipboard;

    private readonly Dictionary<Key, int> _heldNotes = new();   // key → channel that is previewing

    private Typeface _typeface = new("Menlo, Consolas, Courier New, " + Themes.JetBrainsMono);
    // The text shrinks (down to MinFontSize) when all the channels would not fit otherwise
    private const double MaxFontSize = 15, MinFontSize = 10;
    private double FontSize = MaxFontSize;
    private double _charW, _rowH;
    private readonly Dictionary<(string, IBrush), FormattedText> _textCache = new();

    public PatternView()
    {
        Focusable = true;
        ClipToBounds = true;
        MeasureFont();
        // Redraw with new colours when the theme changes
        ResourcesChanged += (_, _) =>
        {
            _textCache.Clear();
            InvalidateVisual();
        };
    }

    private void MeasureFont()
    {
        var ft = new FormattedText("0000000000", CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _typeface, FontSize, Brushes.White);
        _charW = ft.Width / 10;
        _rowH = Math.Ceiling(ft.Height + 3);
    }

    private TrackerPattern? Pattern =>
        Song != null && PatternIndex >= 0 && PatternIndex < Song.Patterns.Count ? Song.Patterns[PatternIndex] : null;

    // The pattern a channel shows: its own at this place in the order list, or the place's
    public int PatternIndexOf(int channel) =>
        Song != null && Position >= 0 && Position < Song.Order.Count ? Song.PatternAt(Position, channel) : PatternIndex;

    private TrackerPattern? PatternOf(int channel)
    {
        int p = PatternIndexOf(channel);
        return Song != null && p >= 0 && p < Song.Patterns.Count ? Song.Patterns[p] : null;
    }

    private TrackerCell CellAt(int r, int c) => PatternOf(c) is { } p && r < p.Rows ? p[r, c] : TrackerCell.Empty;

    private void SetCellAt(int r, int c, TrackerCell value)
    {
        if (PatternOf(c) is { } p && r < p.Rows) p[r, c] = value;
    }

    private int Rows => Pattern?.Rows ?? TrackerSong.DefaultRows;

    public double PreferredWidth => (RowNumberChars + VisibleChannels * (CellChars + ChannelGapChars)) * _charW + 16;

    protected override Size MeasureOverride(Size availableSize)
    {
        FitFont(availableSize.Width);
        return new(PreferredWidth, double.IsInfinity(availableSize.Height) ? 400 : availableSize.Height);
    }

    protected override Size ArrangeOverride(Size finalSize)
    {
        FitFont(finalSize.Width);
        return base.ArrangeOverride(finalSize);
    }

    // The largest font size from MinFontSize to MaxFontSize at which every channel fits in the width
    private void FitFont(double width)
    {
        double size = MaxFontSize;
        int fits = TrackerSong.MaxChannels;
        if (!double.IsInfinity(width) && width > 0)
        {
            double charsWide = RowNumberChars + ChannelCount * (CellChars + ChannelGapChars);
            double charAtMax = MeasureCharWidth(MaxFontSize);
            size = Math.Clamp(Math.Floor((width - 16) / charsWide / charAtMax * MaxFontSize * 2) / 2, MinFontSize, MaxFontSize);
            // At the smallest size, as many as fit
            fits = Math.Max(1, (int)(((width - 16) / MeasureCharWidth(size) - RowNumberChars) / (CellChars + ChannelGapChars)));
        }
        bool changed = size != FontSize || fits != _fits;
        _fits = fits;
        if (size != FontSize)
        {
            FontSize = size;
            _textCache.Clear();
            MeasureFont();
        }
        if (KeepCursorChannelInView() || changed)
        {
            InvalidateVisual();
            ChannelsMoved?.Invoke();
        }
    }

    // Scrolls sideways so that the cursor's channel shows; true if the view moved
    private bool KeepCursorChannelInView()
    {
        int first = FirstChannel;
        if (CursorChannel < first) first = CursorChannel;
        else if (CursorChannel >= first + VisibleChannels) first = CursorChannel - VisibleChannels + 1;
        first = Math.Clamp(first, 0, Math.Max(0, ChannelCount - VisibleChannels));
        if (first == FirstChannel) return false;
        FirstChannel = first;
        return true;
    }

    private double MeasureCharWidth(double size) =>
        new FormattedText("0000000000", CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _typeface, size, Brushes.White).Width / 10;

    // The channel columns changed place or width (new font size or number of channels)
    public event Action? ChannelsMoved;

    // After the number of channels changes
    public void ChannelsChanged()
    {
        CursorChannel = Math.Min(CursorChannel, ChannelCount - 1);
        if (_anchorRow >= 0) _anchorChannel = Math.Min(_anchorChannel, ChannelCount - 1);
        FitFont(Bounds.Width);
        KeepCursorChannelInView();
        InvalidateMeasure();
        InvalidateVisual();
        ChannelsMoved?.Invoke();
    }

    // ════════════════════════════════════════════════════════════════
    //  The cursor
    // ════════════════════════════════════════════════════════════════

    public void SetCursor(int row, int channel, int column, bool extendSelection = false)
    {
        if (extendSelection && _anchorRow < 0)
        {
            _anchorRow = CursorRow;
            _anchorChannel = CursorChannel;
        }
        else if (!extendSelection)
            _anchorRow = -1;

        int rows = Rows;
        CursorRow = ((row % rows) + rows) % rows;
        CursorChannel = Math.Clamp(channel, 0, ChannelCount - 1);
        CursorColumn = Math.Clamp(column, 0, ColumnsPerChannel - 1);
        if (KeepCursorChannelInView()) ChannelsMoved?.Invoke();
        InvalidateVisual();
        CursorMoved?.Invoke();
    }

    // Follows the playback without touching the selection
    public void FollowRow(int row)
    {
        CursorRow = Math.Clamp(row, 0, Rows - 1);
        InvalidateVisual();
    }

    public void ClearSelection()
    {
        _anchorRow = -1;
        InvalidateVisual();
    }

    private bool HasSelection => _anchorRow >= 0 && (_anchorRow != CursorRow || _anchorChannel != CursorChannel);

    private (int r0, int r1, int c0, int c1) SelectionOrCursor()
    {
        if (!HasSelection) return (CursorRow, CursorRow, CursorChannel, CursorChannel);
        return (Math.Min(_anchorRow, CursorRow), Math.Max(_anchorRow, CursorRow),
                Math.Min(_anchorChannel, CursorChannel), Math.Max(_anchorChannel, CursorChannel));
    }

    // ════════════════════════════════════════════════════════════════
    //  Ritning
    // ════════════════════════════════════════════════════════════════

    private IBrush Res(string key, IBrush fallback) =>
        this.TryFindResource(key, ActualThemeVariant, out var o) && o is IBrush b ? b : fallback;

    private FormattedText Text(string s, IBrush brush)
    {
        if (!_textCache.TryGetValue((s, brush), out var ft))
        {
            if (_textCache.Count > 4000) _textCache.Clear();
            ft = new FormattedText(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _typeface, FontSize, brush);
            _textCache[(s, brush)] = ft;
        }
        return ft;
    }

    private double ChannelX(int c) => 8 + (RowNumberChars + (c - FirstChannel) * (CellChars + ChannelGapChars)) * _charW;

    // Where channel c's column starts (at the line before it) and how wide it is, for ChannelScopes
    public double ChannelLeft(int c) => ChannelX(c) - _charW;
    public double ChannelSpan => (CellChars + ChannelGapChars) * _charW;

    private double HeaderH => _rowH + 6;

    public override void Render(DrawingContext ctx)
    {
        var bg = Res("AmosCanvasBg", Brushes.Black);
        var fg = Res("AmosInputFg", Brushes.White);
        var label = Res("AmosLabelFg", Brushes.LightBlue);
        var title = Res("AmosTitleFg", Brushes.Yellow);
        var panel = Res("AmosPanelBg", Brushes.DarkBlue);
        var border = Res("AmosPanelBorder", Brushes.LightBlue);

        ctx.FillRectangle(bg, new Rect(Bounds.Size));
        var pattern = Pattern;
        if (pattern == null) return;

        double w = Bounds.Width;
        double headerH = HeaderH;
        int visible = Math.Max(1, (int)((Bounds.Height - headerH) / _rowH));
        int center = visible / 2;
        int top = CursorRow - center;

        // Beat markers in the text colour, so that they show in both light and dark themes
        var fgColor = fg is ISolidColorBrush sb ? sb.Color : Colors.White;
        var beatBrush = new SolidColorBrush(Color.FromArgb(24, fgColor.R, fgColor.G, fgColor.B));
        var barBrush = new SolidColorBrush(Color.FromArgb(44, fgColor.R, fgColor.G, fgColor.B));
        var cursorRowBrush = new SolidColorBrush(EditMode ? Color.FromArgb(90, 200, 40, 40) : Color.FromArgb(80, 60, 120, 255));
        var playBrush = new SolidColorBrush(Color.FromArgb(90, 40, 200, 80));
        var selBrush = new SolidColorBrush(Color.FromArgb(80, 255, 220, 0));
        var dim = new SolidColorBrush(Color.FromArgb(110, 160, 160, 160));
        var instBrush = title;
        var effBrush = label;
        var volBrush = new SolidColorBrush(Color.FromRgb(70, 190, 110));
        // A GHOST song's queued samples (Q on channel 4): they follow the one before, not start at the row
        var chainBrush = new SolidColorBrush(Color.FromRgb(70, 170, 230));
        const bool ghost = false;               // (AMOS Like Basic's GHOST songs; Nova 68 has no YM)

        var (s0, s1, sc0, sc1) = HasSelection ? SelectionOrCursor() : (-1, -1, -1, -1);

        for (int i = 0; i < visible; i++)
        {
            int r = top + i;
            if (r < 0 || r >= pattern.Rows) continue;
            double y = headerH + i * _rowH;
            var rowRect = new Rect(0, y, w, _rowH);

            if (r % 16 == 0) ctx.FillRectangle(barBrush, rowRect);
            else if (r % 4 == 0) ctx.FillRectangle(beatBrush, rowRect);
            if (r == PlayRow) ctx.FillRectangle(playBrush, rowRect);
            if (r == CursorRow) ctx.FillRectangle(cursorRowBrush, rowRect);

            ctx.DrawText(Text(r.ToString("D2", CultureInfo.InvariantCulture), r % 4 == 0 ? title : label), new Point(8, y + 1));

            for (int c = FirstChannel; c < FirstChannel + VisibleChannels; c++)
            {
                double x = ChannelX(c);
                if (r >= s0 && r <= s1 && c >= sc0 && c <= sc1)
                    ctx.FillRectangle(selBrush, new Rect(x - _charW * 0.5, y, (CellChars + 1) * _charW, _rowH));

                var cell = CellAt(r, c);
                bool muted = Muted[c];
                string note = NoteLabel?.Invoke(cell.Instrument, cell.Note) ?? TrackerCell.NoteName(cell.Note);   // (a kit's: its sound's)
                string inst = cell.Instrument == 0 ? ".." : cell.Instrument.ToString("X2", CultureInfo.InvariantCulture);
                string eff = cell.Effect == '\0' ? "..." : cell.Effect + cell.Param.ToString("X2", CultureInfo.InvariantCulture);
                bool chained = ghost && c == 3 && cell.Note >= 0 && (cell.Effect == 'Q' || cell.Effect2 == 'Q');
                if (chained)
                {
                    // A line down the note's side: the sound goes on into it without a new start
                    var line = new Pen(chainBrush, 2);
                    ctx.DrawLine(line, new Point(x - _charW * 0.35, y - _rowH * 0.5), new Point(x - _charW * 0.35, y + _rowH));
                }
                ctx.DrawText(Text(note, muted || cell.Note == TrackerCell.NoNote ? dim : chained ? chainBrush : fg), new Point(x, y + 1));
                ctx.DrawText(Text(inst, muted || cell.Instrument == 0 ? dim : chained ? chainBrush : instBrush), new Point(x + 4 * _charW, y + 1));
                ctx.DrawText(Text(cell.VolumeText, muted || cell.Volume < 0 ? dim : volBrush), new Point(x + 7 * _charW, y + 1));
                ctx.DrawText(Text(eff, muted || cell.Effect == '\0' ? dim : effBrush), new Point(x + 10 * _charW, y + 1));
                if (TwoEffects)
                {
                    string eff2 = cell.Effect2 == '\0' ? "..." : cell.Effect2 + cell.Param2.ToString("X2", CultureInfo.InvariantCulture);
                    ctx.DrawText(Text(eff2, muted || cell.Effect2 == '\0' ? dim : effBrush), new Point(x + 14 * _charW, y + 1));
                }
            }
        }

        // The cursor
        {
            double y = headerH + center * _rowH;
            double x = ChannelX(CursorChannel) + ColumnChar[CursorColumn] * _charW;
            var pen = new Pen(IsFocused ? title : label, 2);
            ctx.DrawRectangle(pen, new Rect(x - 1, y, ColumnWidth[CursorColumn] * _charW + 2, _rowH));
        }

        // Kanalrubriker
        ctx.FillRectangle(panel, new Rect(0, 0, w, headerH));
        ctx.DrawLine(new Pen(border, 1), new Point(0, headerH - 1), new Point(w, headerH - 1));
        for (int c = FirstChannel; c < FirstChannel + VisibleChannels; c++)
        {
            // A channel playing another pattern than the place's own shows which
            int own = PatternIndexOf(c);
            string h = (Muted[c] ? $"CH{c + 1} MUTE" : $"CH{c + 1}") + (own != PatternIndex ? $" P{own:D2}" : "");
            ctx.DrawText(Text(h, Muted[c] ? dim : title), new Point(ChannelX(c), 3));
        }
        // More channels to the side: an arrow where they are
        if (FirstChannel > 0) ctx.DrawText(Text("<", title), new Point(ChannelX(FirstChannel) - 1.8 * _charW, 3));
        if (FirstChannel + VisibleChannels < ChannelCount)
            ctx.DrawText(Text(">", title), new Point(ChannelX(FirstChannel + VisibleChannels) - 1.8 * _charW, 3));
        ctx.DrawText(Text(PatternIndex.ToString("D2", CultureInfo.InvariantCulture), label), new Point(8, 3));

        // Lines between the channels
        var linePen = new Pen(new SolidColorBrush(Color.FromArgb(70, 128, 160, 255)), 1);
        for (int c = FirstChannel; c < FirstChannel + VisibleChannels; c++)
        {
            double x = ChannelX(c) - _charW;
            ctx.DrawLine(linePen, new Point(x, 0), new Point(x, Bounds.Height));
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Mus
    // ════════════════════════════════════════════════════════════════

    private (int row, int channel, int column) HitTest(Point p)
    {
        int visible = Math.Max(1, (int)((Bounds.Height - HeaderH) / _rowH));
        int row = CursorRow - visible / 2 + (int)Math.Floor((p.Y - HeaderH) / _rowH);
        int channel = FirstChannel;
        for (int c = FirstChannel + VisibleChannels - 1; c >= FirstChannel; c--)
            if (p.X >= ChannelX(c) - _charW) { channel = c; break; }
        double local = (p.X - ChannelX(channel)) / _charW;
        int column = 0;
        for (int col = ColumnsPerChannel - 1; col >= 0; col--)
            if (local >= ColumnChar[col] - 0.5) { column = col; break; }
        return (Math.Clamp(row, 0, Rows - 1), channel, column);
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        Focus();
        var p = e.GetPosition(this);
        var props = e.GetCurrentPoint(this).Properties;
        var (row, channel, column) = HitTest(p);

        if (p.Y < HeaderH)
        {
            ToggleMute(channel, solo: props.IsRightButtonPressed);
            return;
        }

        bool shift = e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        SetCursor(row, channel, column, shift);
        if (!shift)
        {
            _anchorRow = CursorRow;
            _anchorChannel = CursorChannel;
        }
        _dragging = true;
        e.Pointer.Capture(this);
    }

    // Mute: turns the channel off and on. Solo: plays only that channel; when it already is alone,
    // all are heard again. (Clicking a channel's heading, or its oscilloscope.)
    public void ToggleMute(int channel, bool solo)
    {
        if (channel < 0 || channel >= Muted.Length) return;
        if (solo)
        {
            bool alreadySolo = !Muted[channel] && CountUnmuted() == 1;
            for (int c = 0; c < Muted.Length; c++) Muted[c] = !alreadySolo && c != channel;
        }
        else
            Muted[channel] = !Muted[channel];
        MuteChanged?.Invoke();
        InvalidateVisual();
        ChannelsMoved?.Invoke();   // the scopes show it too
    }

    private int CountUnmuted()
    {
        int n = 0;
        foreach (var m in Muted) if (!m) n++;
        return n;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (!_dragging) return;
        var (row, channel, _) = HitTest(e.GetPosition(this));
        if (row != CursorRow || channel != CursorChannel)
        {
            CursorRow = row;
            CursorChannel = channel;
            InvalidateVisual();
            CursorMoved?.Invoke();
        }
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        _dragging = false;
        if (!HasSelection) _anchorRow = -1;
        e.Pointer.Capture(null);
    }

    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        // Sideways (or Shift and the wheel): to the next channel
        if (Math.Abs(e.Delta.X) > Math.Abs(e.Delta.Y) || e.KeyModifiers.HasFlag(KeyModifiers.Shift))
        {
            double d = Math.Abs(e.Delta.X) > Math.Abs(e.Delta.Y) ? e.Delta.X : e.Delta.Y;
            SetCursor(CursorRow, CursorChannel + (d > 0 ? -1 : 1), CursorColumn);
            e.Handled = true;
            return;
        }
        int steps = (int)Math.Round(-e.Delta.Y * 3);
        if (steps == 0) steps = e.Delta.Y > 0 ? -1 : 1;
        SetCursor(Math.Clamp(CursorRow + steps, 0, Rows - 1), CursorChannel, CursorColumn, HasSelection);
        e.Handled = true;
    }

    protected override void OnGotFocus(FocusChangedEventArgs e)
    {
        base.OnGotFocus(e);
        InvalidateVisual();
    }

    protected override void OnLostFocus(FocusChangedEventArgs e)
    {
        base.OnLostFocus(e);
        ReleaseHeldNotes();
        InvalidateVisual();
    }

    // ════════════════════════════════════════════════════════════════
    //  Tangentbord
    // ════════════════════════════════════════════════════════════════

    // Piano keys as in ProTracker: the bottom row is one octave, the top row the next
    private static readonly Dictionary<Key, int> PianoKeys = new()
    {
        [Key.Z] = 0, [Key.S] = 1, [Key.X] = 2, [Key.D] = 3, [Key.C] = 4, [Key.V] = 5, [Key.G] = 6,
        [Key.B] = 7, [Key.H] = 8, [Key.N] = 9, [Key.J] = 10, [Key.M] = 11, [Key.OemComma] = 12,
        [Key.L] = 13, [Key.OemPeriod] = 14,
        [Key.Q] = 12, [Key.D2] = 13, [Key.W] = 14, [Key.D3] = 15, [Key.E] = 16, [Key.R] = 17,
        [Key.D5] = 18, [Key.T] = 19, [Key.D6] = 20, [Key.Y] = 21, [Key.D7] = 22, [Key.U] = 23,
        [Key.I] = 24, [Key.D9] = 25, [Key.O] = 26, [Key.D0] = 27, [Key.P] = 28,
    };

    // The note a piano key plays in an octave (-1 if the key is not a note), for the instrument page
    public static int NoteForKey(Key key, int octave)
    {
        if (!PianoKeys.TryGetValue(key, out int semi)) return -1;
        int note = (octave + 1) * 12 + semi;
        return note > 119 ? -1 : note;
    }

    private static int HexDigit(Key key) => key switch
    {
        >= Key.D0 and <= Key.D9 => key - Key.D0,
        >= Key.NumPad0 and <= Key.NumPad9 => key - Key.NumPad0,
        >= Key.A and <= Key.F => 10 + (key - Key.A),
        _ => -1
    };

    // The effect column also takes letters after F (G, H, I ...)
    private static char EffectChar(Key key) => key switch
    {
        >= Key.D0 and <= Key.D9 => (char)('0' + (key - Key.D0)),
        >= Key.NumPad0 and <= Key.NumPad9 => (char)('0' + (key - Key.NumPad0)),
        >= Key.A and <= Key.Z => (char)('A' + (key - Key.A)),
        _ => '\0'
    };

    protected override void OnKeyDown(KeyEventArgs e)
    {
        base.OnKeyDown(e);
        if (Pattern == null) return;
        bool shift = e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        bool cmd = e.KeyModifiers.HasFlag(KeyModifiers.Control) || e.KeyModifiers.HasFlag(KeyModifiers.Meta);
        e.Handled = true;

        // Alt (Option) with the arrows: the channel plays another pattern at this place in the order
        // list; Alt+N: a new pattern of its own here, a copy of what it plays
        if (e.KeyModifiers.HasFlag(KeyModifiers.Alt) && !cmd)
        {
            switch (e.Key)
            {
                case Key.Up: Command?.Invoke("channel-pattern-up"); return;
                case Key.Down: Command?.Invoke("channel-pattern-down"); return;
                case Key.N: Command?.Invoke("channel-pattern-new"); return;
            }
        }

        if (cmd)
        {
            switch (e.Key)
            {
                case Key.C: Copy(); return;
                case Key.X: Copy(); ClearBlock(); return;
                case Key.V: Paste(); return;
                case Key.A: SelectAll(); return;
                case Key.Z: Command?.Invoke(shift ? "redo" : "undo"); return;
                case Key.Y: Command?.Invoke("redo"); return;
                case Key.S: Command?.Invoke(shift ? "save-as" : "save"); return;
                case Key.Up: Transpose(shift ? 12 : 1); return;
                case Key.Down: Transpose(shift ? -12 : -1); return;
                // Mac keyboards have no Insert, and their delete key is Backspace
                case Key.I: if (EditMode) InsertRow(shift); return;
                case Key.Back: if (EditMode) DeleteRow(shift); return;
            }
            e.Handled = false;
            return;
        }

        switch (e.Key)
        {
            case Key.Up: SetCursor(CursorRow - 1, CursorChannel, CursorColumn, shift); return;
            case Key.Down: SetCursor(CursorRow + 1, CursorChannel, CursorColumn, shift); return;
            case Key.PageUp: SetCursor(Math.Max(0, CursorRow - 16), CursorChannel, CursorColumn, shift); return;
            case Key.PageDown: SetCursor(Math.Min(Rows - 1, CursorRow + 16), CursorChannel, CursorColumn, shift); return;
            case Key.Home: SetCursor(0, CursorChannel, CursorColumn, shift); return;
            case Key.End: SetCursor(Rows - 1, CursorChannel, CursorColumn, shift); return;
            case Key.Left:
                if (shift) SetCursor(CursorRow, CursorChannel - 1, CursorColumn, true);
                else if (CursorColumn > 0) SetCursor(CursorRow, CursorChannel, CursorColumn - 1);
                else SetCursor(CursorRow, (CursorChannel + ChannelCount - 1) % ChannelCount, ColumnsPerChannel - 1);
                return;
            case Key.Right:
                if (shift) SetCursor(CursorRow, CursorChannel + 1, CursorColumn, true);
                else if (CursorColumn < ColumnsPerChannel - 1) SetCursor(CursorRow, CursorChannel, CursorColumn + 1);
                else SetCursor(CursorRow, (CursorChannel + 1) % ChannelCount, 0);
                return;
            case Key.Tab:
                SetCursor(CursorRow, (CursorChannel + (shift ? ChannelCount - 1 : 1)) % ChannelCount, 0);
                return;
            case Key.F1: Octave = Math.Max(0, Octave - 1); Command?.Invoke("octave"); return;
            case Key.F2: Octave = Math.Min(8, Octave + 1); Command?.Invoke("octave"); return;
            case Key.F5: Command?.Invoke("play-song"); return;
            case Key.F6: Command?.Invoke("play-pattern"); return;
            case Key.F7: Command?.Invoke("play-cursor"); return;
            case Key.Escape: Command?.Invoke("stop"); return;
            case Key.Space: Command?.Invoke("toggle-edit"); return;
            case Key.Delete:
            case Key.Back:
                if (HasSelection) ClearBlock();
                else if (EditMode) { ClearField(); Advance(); }
                return;
            case Key.Insert:
                if (EditMode) InsertRow(shift);
                return;
        }

        if (CursorColumn == ColNote)
        {
            if (e.Key == Key.D1 || e.Key == Key.OemPlus)
            {
                if (EditMode) { SetNote(TrackerCell.NoteOff); Advance(); }
                return;
            }
            if (PianoKeys.TryGetValue(e.Key, out int semi))
            {
                int note = (Octave + 1) * 12 + semi;
                if (note > 119) return;
                if (!_heldNotes.ContainsKey(e.Key))
                {
                    _heldNotes[e.Key] = CursorChannel + 1;
                    NotePreview?.Invoke(CursorChannel + 1, note);
                }
                if (EditMode) { SetNote(note); Advance(); }
                return;
            }
        }
        else if (EditMode)
        {
            if (CursorColumn is ColEffect or ColEffect2)
            {
                char ch = EffectChar(e.Key);
                if (ch != '\0') { SetEffectChar(ch); Advance(); return; }
            }
            else
            {
                int digit = HexDigit(e.Key);
                if (digit >= 0) { SetHexDigit(digit); Advance(); return; }
            }
        }
        e.Handled = false;
    }

    protected override void OnKeyUp(KeyEventArgs e)
    {
        base.OnKeyUp(e);
        if (_heldNotes.Remove(e.Key, out int channel))
            NoteRelease?.Invoke(channel);
    }

    /// <summary>A key pressed or let go elsewhere, handed on: the DAW view's piano roll has the pattern's keys.</summary>
    public void HandKey(KeyEventArgs e, bool down)
    {
        if (down) OnKeyDown(e);
        else OnKeyUp(e);
    }

    private void ReleaseHeldNotes()
    {
        foreach (var ch in _heldNotes.Values) NoteRelease?.Invoke(ch);
        _heldNotes.Clear();
    }

    private void Advance() => SetCursor(Math.Min(Rows - 1, CursorRow + EditStep), CursorChannel, CursorColumn);

    /// <summary>A note written as a MIDI key plays it, with the instrument chosen, in any column's channel: at
    /// <paramref name="row"/> of <paramref name="channel"/>, its volume <paramref name="volume"/> (0–64, or −1 as it
    /// was); the cursor then a step on if <paramref name="advance"/>.</summary>
    public void WriteNote(int row, int channel, int note, int volume, bool advance, bool undo = true, int instrument = 0)
    {
        if (row < 0 || row >= Rows || channel < 0 || channel >= ChannelCount) return;
        var with = instrument > 0 ? instrument : Instrument;   // (a drum pad's own, or the instrument chosen)
        Change(() =>
        {
            var c = CellAt(row, channel);
            SetCellAt(row, channel, new TrackerCell(note, with, c.Effect, c.Param, volume >= 0 ? volume : c.Volume, c.Effect2, c.Param2));
        }, undo);
        if (advance) Advance();
    }

    /// <summary>A note-off written at <paramref name="row"/> of <paramref name="channel"/>, its effects kept (MIDI: a
    /// note of the chord before that the chord played there does not have).</summary>
    public void WriteNoteOff(int row, int channel, bool undo = true)
    {
        if (row < 0 || row >= Rows || channel < 0 || channel >= ChannelCount) return;
        Change(() =>
        {
            var c = CellAt(row, channel);
            var volume = c.Note == TrackerCell.NoNote ? c.Volume : TrackerCell.NoVolume;   // (a volume change on its own kept)
            SetCellAt(row, channel, new TrackerCell(TrackerCell.NoteOff, 0, c.Effect, c.Param, volume, c.Effect2, c.Param2));
        }, undo);
    }

    /// <summary>A MIDI key let go while the song plays: a note-off at <paramref name="row"/> of <paramref name="channel"/>
    /// if no note is there (none is written over), with the undo step of the notes before it.</summary>
    public void WriteLetGo(int row, int channel)
    {
        if (row < 0 || row >= Rows || channel < 0 || channel >= ChannelCount || CellAt(row, channel).Note != TrackerCell.NoNote) return;
        WriteNoteOff(row, channel, undo: false);
    }

    /// <summary>The channels in which instrument <paramref name="instrument"/> sounds at <paramref name="row"/> of the
    /// pattern shown: the last note at or above it is one of it (a note with no instrument number: the one before).</summary>
    public List<int> ChannelsSounding(int row, int instrument)
    {
        var channels = new List<int>();
        for (var c = 0; c < ChannelCount; c++)
        {
            var sounding = false;
            for (var r = Math.Min(row, Rows - 1); r >= 0; r--)
            {
                var cell = CellAt(r, c);
                if (cell.Note == TrackerCell.NoteOff) break;
                if (cell.Instrument > 0)
                {
                    sounding = cell.Instrument == instrument && SoundsAt(row, c);
                    break;
                }
            }
            if (sounding) channels.Add(c);
        }
        return channels;
    }

    /// <summary>The parameter of effect <paramref name="effect"/> at <paramref name="row"/> of <paramref name="channel"/>
    /// (in either effect column), or null.</summary>
    public int? ParamOf(int row, int channel, char effect)
    {
        if (row < 0 || row >= Rows || channel < 0 || channel >= ChannelCount) return null;
        var c = CellAt(row, channel);
        return c.Effect == effect ? c.Param : c.Effect2 == effect ? c.Param2 : null;
    }

    /// <summary>An effect written at <paramref name="row"/> of <paramref name="channel"/>: over the same letter's, else in
    /// the first effect column that is empty; false where both have other effects.</summary>
    public bool WriteEffect(int row, int channel, char effect, int param, bool undo = true)
    {
        if (row < 0 || row >= Rows || channel < 0 || channel >= ChannelCount) return false;
        var was = CellAt(row, channel);
        TrackerCell now;
        if (was.Effect == effect || (was.Effect == '\0' && was.Effect2 != effect)) now = was.WithEffect(effect, param);
        else if (was.Effect2 == effect || was.Effect2 == '\0') now = was.WithEffect2(effect, param);
        else return false;
        if (!now.Equals(was)) Change(() => SetCellAt(row, channel, now), undo);
        return true;
    }

    /// <summary>The arpeggio 0xy at <paramref name="row"/> of <paramref name="channel"/>, in the first effect column (the
    /// one whose ticks play): an effect there of another kind goes to the second if that is free, else gives way.</summary>
    public void WriteArpeggio(int row, int channel, int param, bool undo = false)
    {
        if (row < 0 || row >= Rows || channel < 0 || channel >= ChannelCount) return;
        var was = CellAt(row, channel);
        var now = was.Effect is '\0' or '0' || was.Effect2 != '\0'
            ? was.WithEffect('0', param)
            : was.WithEffect2(was.Effect, was.Param).WithEffect('0', param);
        if (!now.Equals(was)) Change(() => SetCellAt(row, channel, now), undo);
    }

    /// <summary>Whether a chord of instrument <paramref name="instrument"/> may have channel <paramref name="channel"/>:
    /// in the pattern shown it has no notes of another instrument (it is empty, or it has the instrument's own).</summary>
    public bool ChannelFreeFor(int channel, int instrument)
    {
        if (channel < 0 || channel >= ChannelCount || PatternOf(channel) is not { } p) return false;
        for (var r = 0; r < p.Rows; r++)
            if (p[r, channel].Instrument is var i && i > 0 && i != instrument) return false;
        return true;
    }

    /// <summary>Whether <paramref name="channel"/> is a drum kit's sound's: in the pattern shown its notes are all
    /// instrument <paramref name="instrument"/>'s <paramref name="note"/> (a pad of a kit goes to its sound's channel).</summary>
    public bool ChannelOf(int channel, int instrument, int note)
    {
        if (channel < 0 || channel >= ChannelCount || PatternOf(channel) is not { } p) return false;
        var some = false;
        for (var r = 0; r < p.Rows; r++)
            if (p[r, channel] is { Instrument: > 0 } cell)
            {
                if (cell.Instrument != instrument || cell.Note >= 0 && cell.Note != note) return false;
                some |= cell.Note == note;
            }
        return some;
    }

    /// <summary>Whether <paramref name="channel"/> has nothing of any instrument in the pattern shown.</summary>
    public bool ChannelEmpty(int channel)
    {
        if (channel < 0 || channel >= ChannelCount || PatternOf(channel) is not { } p) return false;
        for (var r = 0; r < p.Rows; r++)
            if (p[r, channel].Instrument > 0) return false;
        return true;
    }

    /// <summary>Whether <paramref name="channel"/> is instrument <paramref name="instrument"/>'s: in the pattern shown it
    /// has notes of it and of no other (a drum pad's notes go to its instrument's channel).</summary>
    public bool ChannelOf(int channel, int instrument)
    {
        if (!ChannelFreeFor(channel, instrument) || PatternOf(channel) is not { } p) return false;
        for (var r = 0; r < p.Rows; r++)
            if (p[r, channel].Instrument == instrument) return true;
        return false;
    }

    /// <summary>Whether a note sounds in <paramref name="channel"/> at <paramref name="row"/>: the last note at or above
    /// it in the pattern shown is not a note-off.</summary>
    public bool SoundsAt(int row, int channel)
    {
        for (var r = Math.Min(row, Rows - 1); r >= 0; r--)
        {
            var note = CellAt(r, channel).Note;
            if (note == TrackerCell.NoteOff) return false;
            if (note >= 0) return true;
        }
        return false;
    }

    // ════════════════════════════════════════════════════════════════
    //  Changes
    // ════════════════════════════════════════════════════════════════

    private void Change(Action action, bool undo = true)
    {
        if (undo) BeforeEdit?.Invoke();
        action();
        InvalidateVisual();
        Edited?.Invoke();
    }

    private TrackerCell Cell
    {
        get => CellAt(CursorRow, CursorChannel);
        set => SetCellAt(CursorRow, CursorChannel, value);
    }

    private void SetNote(int note) => Change(() =>
    {
        var c = Cell;
        int inst = note >= 0 ? Instrument : c.Instrument;
        Cell = c.WithNote(note, inst);
    });

    private void SetHexDigit(int digit) => Change(() =>
    {
        var c = Cell;
        switch (CursorColumn)
        {
            case ColInstHi: Cell = c.WithNote(c.Note, digit * 16 + c.Instrument % 16); break;
            case ColInstLo: Cell = c.WithNote(c.Note, c.Instrument / 16 * 16 + digit); break;
            // The volume goes up to 40 (hex): a first digit above 4 is taken as 4
            case ColVolHi: Cell = c.WithVolume(Math.Min(64, Math.Min(digit, 4) * 16 + (c.Volume < 0 || digit >= 4 ? 0 : c.Volume % 16))); break;
            case ColVolLo: Cell = c.WithVolume(Math.Min(64, (c.Volume < 0 ? 0 : c.Volume / 16 * 16) + digit)); break;
            case ColParamHi: Cell = c.WithEffect(c.Effect == '\0' ? '0' : c.Effect, digit * 16 + c.Param % 16); break;
            case ColParamLo: Cell = c.WithEffect(c.Effect == '\0' ? '0' : c.Effect, c.Param / 16 * 16 + digit); break;
            case ColParam2Hi: Cell = c.WithEffect2(c.Effect2 == '\0' ? '0' : c.Effect2, digit * 16 + c.Param2 % 16); break;
            case ColParam2Lo: Cell = c.WithEffect2(c.Effect2 == '\0' ? '0' : c.Effect2, c.Param2 / 16 * 16 + digit); break;
        }
    });

    private void SetEffectChar(char ch) => Change(() =>
    {
        var c = Cell;
        Cell = CursorColumn == ColEffect2 ? c.WithEffect2(ch, c.Param2) : c.WithEffect(ch, c.Param);
    });

    private void ClearField() => Change(() =>
    {
        var c = Cell;
        Cell = CursorColumn switch
        {
            ColNote => c.WithNote(TrackerCell.NoNote, 0).WithVolume(TrackerCell.NoVolume),     // the note with its volume
            ColInstHi or ColInstLo => c.WithNote(c.Note, 0),
            ColVolHi or ColVolLo => c.WithVolume(TrackerCell.NoVolume),
            ColEffect2 or ColParam2Hi or ColParam2Lo => c.WithEffect2('\0', 0),
            _ => c.WithEffect('\0', 0)
        };
    });

    private void ClearBlock()
    {
        var (r0, r1, c0, c1) = SelectionOrCursor();
        Change(() =>
        {
            for (int r = r0; r <= r1; r++)
            for (int c = c0; c <= c1; c++)
                SetCellAt(r, c, TrackerCell.Empty);
        });
    }

    private void Copy()
    {
        var (r0, r1, c0, c1) = SelectionOrCursor();
        ClipNotes.Clipboard = null;                 // (the piano roll's copied notes: Cmd+V is this block's now)
        _clipboard = new TrackerCell[r1 - r0 + 1, c1 - c0 + 1];
        for (int r = r0; r <= r1; r++)
        for (int c = c0; c <= c1; c++)
            _clipboard[r - r0, c - c0] = CellAt(r, c);
    }

    private void Paste()
    {
        var clip = _clipboard;
        if (clip == null) return;
        Change(() =>
        {
            for (int r = 0; r < clip.GetLength(0); r++)
            for (int c = 0; c < clip.GetLength(1); c++)
            {
                int row = CursorRow + r, ch = CursorChannel + c;
                if (row < Rows && ch < ChannelCount) SetCellAt(row, ch, clip[r, c]);
            }
        });
        ClearSelection();
    }

    private void SelectAll()
    {
        _anchorRow = 0;
        _anchorChannel = 0;
        CursorRow = Rows - 1;
        CursorChannel = ChannelCount - 1;
        InvalidateVisual();
    }

    private void Transpose(int semis)
    {
        var (r0, r1, c0, c1) = SelectionOrCursor();
        Change(() =>
        {
            for (int r = r0; r <= r1; r++)
            for (int c = c0; c <= c1; c++)
            {
                var cell = CellAt(r, c);
                if (cell.Note < 0) continue;
                int n = Math.Clamp(cell.Note + semis, 0, 119);
                SetCellAt(r, c, cell.WithNote(n, cell.Instrument));
            }
        });
    }

    // Cmd+I: an empty row in at the cursor, the rows below pushed down (Shift: in every channel). With a block chosen it
    // moves the block a row down: a row in at its top in its channels (Shift: in every one), the block chosen going with it
    private void InsertRow(bool allChannels)
    {
        if (!HasSelection)
        {
            ShiftRows(CursorRow, CursorChannel, CursorChannel, allChannels, 1);
            return;
        }
        var (r0, _, c0, c1) = SelectionOrCursor();
        ShiftRows(r0, c0, c1, allChannels, 1);
        MoveSelection(1);
    }

    // Cmd+Backspace: the row at the cursor taken out, the rows below pulled up (Shift: in every channel). With a block
    // chosen it moves the block a row up: the row above it taken out in its channels (Shift: in every one)
    private void DeleteRow(bool allChannels)
    {
        if (!HasSelection)
        {
            ShiftRows(CursorRow, CursorChannel, CursorChannel, allChannels, -1);
            return;
        }
        var (r0, _, c0, c1) = SelectionOrCursor();
        if (r0 == 0) return;                                    // (at the top already)
        ShiftRows(r0 - 1, c0, c1, allChannels, -1);
        MoveSelection(-1);
    }

    private void ShiftRows(int at, int c0, int c1, bool allChannels, int by) => Change(() =>
    {
        for (int c = allChannels ? 0 : c0; c <= (allChannels ? ChannelCount - 1 : c1); c++)
            PatternOf(c)?.ShiftRows(c, at, by);
    });

    // The block chosen a row down or up, with what it holds
    private void MoveSelection(int by)
    {
        _anchorRow = Math.Clamp(_anchorRow + by, 0, Rows - 1);
        CursorRow = Math.Clamp(CursorRow + by, 0, Rows - 1);
        InvalidateVisual();
        CursorMoved?.Invoke();
    }
}
