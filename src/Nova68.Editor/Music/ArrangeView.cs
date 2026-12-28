using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Avalonia.Threading;

namespace Nova68.Editor.Music;

// The song as an arrangement, the tracker's DAW view: time across, a lane for each channel, and on a lane a
// clip for each place in the order list: the column of the pattern the channel plays there (its own, where
// it has one: TrackerSong.PatternAt), its notes drawn small. Clips of the same pattern have the same colour,
// so what comes again is seen. A click chooses a clip (the pattern view's place, channel and row), a
// double-click opens it in the pattern, a click on a channel's number mutes it (the right button, or Shift: alone).
// The wheel moves along the song (with Cmd: nearer and further away), a click on the corner's ALL shows all of it.
// The corner's wave shows the clips' values instead of their notes (Curves): what each sets of the volume, the
// cut-off, the resonance, the pulse's width and the place between the speakers, as curves in the piano roll's
// colours (ClipAutomation), so a filter opened through a whole song is seen as one line across its clips.
//
// A clip is dragged to another place or another channel's lane (Clips): there the channel plays it, and where it
// was the channel plays nothing; with Alt held it is a copy, and stays where it was too. Where it would land is
// outlined as it is dragged, and the ruler's right says it. On its own lane the place plays the same pattern (one
// colour: changed in one, changed in both), on another lane a pattern of its own with the column copied. The
// right button on a clip takes it out. Each is one step for the window's Undo. Dragged past the song's last place it
// makes a new one there, as long as the place it comes from.
//
// Several clips are chosen and then handled as one, as the piano roll's notes are: Cmd and a drag draws a band, and
// the clips it touches are the ones chosen (with Shift too they are added to those chosen already); Cmd and a click
// on a clip chooses it or lets it go, Esc none. One of them dragged takes the others with it, as many places and
// lanes; the right button on one takes them all out, as Delete does, and Cmd+D puts a copy of them after themselves.
//
// A drag along the ruler sets the loop: the places from where it began to where it is let go are the ones played
// round (Loop), marked on the ruler, and what is outside them is dimmed; the right button on the ruler ends it. A
// loop of some rows inside a place (LoopRows) is set on the piano roll's ruler, and shown here.
//
// A song wider than the view has a scroll bar along the bottom, lanes taller than it one at the right: the view's
// own, a thumb to drag and a press beside it for a view's width that way. A clip dragged near an edge of the lanes
// (or past it) scrolls the view under it, faster the further out, so it is taken to a place that was not in view.
public class ArrangeView : Control
{
    public TrackerSong? Song { get; set; }
    public int Position { get; set; }           // the clip chosen: its place in the order list …
    public int Channel { get; set; }            // … and its channel
    public int CursorRow { get; set; }          // the row of the cursor in it
    public int PlayPosition { get; set; } = -1; // where the song plays (−1: it does not)
    public int PlayRow { get; set; } = -1;
    public bool[]? Muted { get; set; }
    /// <summary>The clips show their values' curves, their notes faint under them.</summary>
    public bool Curves { get => _curves; set { _curves = value; InvalidateVisual(); } }

    public event Action<int, int, int>? Chosen;     // place, channel, row
    public event Action<int, int>? Opened;          // place, channel: a double-click
    public event Action<int, bool>? MuteToggled;    // channel, alone
    public event Action<ClipDrag>? ClipsDragged;    // clips let go somewhere else
    public event Action<IReadOnlyList<(int Place, int Channel)>>? ClipsEmptied;     // the right button on a clip, or Delete
    public event Action<int>? ClipsChosen;          // clips were chosen, or let go: how many there are now

    /// <summary>Clips dragged: the one held first, how many places and channels they go, and whether they are copied (Alt).</summary>
    public readonly record struct ClipDrag(IReadOnlyList<(int Place, int Channel)> Clips, int Places, int Channels, bool Copy);

    /// <summary>The places played round (both included), or none: the whole song.</summary>
    public (int From, int To)? Loop { get => _loop; set { if (_loop != value) { _loop = value; InvalidateVisual(); } } }
    public event Action<(int From, int To)?>? LoopChanged;      // a drag along the ruler, or the right button on it
    private (int From, int To)? _loop;
    /// <summary>With a loop of one place: the rows of it played round (both included), or none: all of them.</summary>
    public (int From, int To)? LoopRows { get; set; }
    private (int Place, double X)? _loopPress;  // the ruler pressed: a drag from there sets the loop
    private bool _loopDrawn;                    // … once the pointer has gone 6 pixels

    private const double HeadW = 44, RulerH = 20, MinLaneH = 16, MaxLaneH = 44;
    private const double CurvesX = 25;          // the corner: ALL before it, the wave from it on
    private bool _curves;
    private const double MinRowW = 0.4, MaxRowW = 16;
    private double _rowW = 3;                   // pixels a row
    private double _scrollX, _scrollY;
    private bool _fitted;                       // the first time it is shown: as much of the song as is still read easily
    private (int Position, int Channel, Point At)? _press;     // a clip pressed: dragged once the pointer has gone 6 pixels
    private (int Position, int Channel)? _dragTo;              // … and the place and lane it is over then
    private bool _dragCopy;                     // Alt held: a copy

    // The clips chosen; Cmd pressed on a clip or beside one, and the band drawn from there, in the lanes' own
    // coordinates (pixels from the song's start and the first lane's top), and what was chosen before it (Shift)
    private readonly HashSet<(int Place, int Channel)> _chosen = new();
    private (Point At, (int Place, int Channel)? Clip)? _choose;
    private (Point From, Point To)? _band;
    private HashSet<(int Place, int Channel)>? _bandBefore;
    private static readonly Cursor MoveCursor = new(StandardCursorType.DragMove), CopyCursor = new(StandardCursorType.DragCopy);

    // The scroll bars are the view's own: one along the bottom when the song is wider than the view, one at the right when
    // the lanes are taller. A thumb is dragged; a press beside it goes a view's width (or height) that way.
    private const double BarT = 11, EdgeW = 28;
    private enum Bar { None, Across, Down }
    private Bar _bar, _barOver;                 // the thumb held, and the one the pointer is over
    private double _barGrab;                    // where in the thumb it is held
    private Point _dragAt;                      // a clip dragged: where the pointer is …
    private readonly DispatcherTimer _edge;     // … and near an edge the view scrolls under it

    private readonly Typeface _typeface = new("Menlo, Consolas, Courier New, " + Themes.JetBrainsMono);
    private readonly Dictionary<(string, IBrush, double), FormattedText> _textCache = new();

    public ArrangeView()
    {
        ClipToBounds = true;
        ResourcesChanged += (_, _) => { _textCache.Clear(); InvalidateVisual(); };
        _edge = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(40) };
        _edge.Tick += (_, _) => EdgeScroll();
    }

    private int Channels => Song?.Channels ?? TrackerSong.DefaultChannels;
    private double LaneH => Math.Clamp(LanesH / Math.Max(1, Channels), MinLaneH, MaxLaneH);

    // The lanes' room: the view without the headings, the ruler and the bars shown
    private bool TallAnyway => Channels * MinLaneH > Bounds.Height - RulerH + 0.5;
    private double FitW => Bounds.Width - HeadW - (TallAnyway ? BarT : 0);
    private double ContentW => (Song is { } s ? Starts(s)[^1] : 0) * _rowW + 24;
    private bool BarAcross => ContentW > FitW + 0.5;
    private double LanesH => Bounds.Height - RulerH - (BarAcross ? BarT : 0);
    private bool BarDown => Channels * LaneH > LanesH + 0.5;
    private double LanesW => Bounds.Width - HeadW - (BarDown ? BarT : 0);

    private Rect? Thumb(Bar bar)
    {
        if (bar == Bar.Across && BarAcross)
        {
            var (at, len) = ScrollThumb.Of(LanesW, LanesW, ContentW, _scrollX);
            return new Rect(HeadW + at, Bounds.Height - BarT, len, BarT);
        }
        if (bar == Bar.Down && BarDown)
        {
            var (at, len) = ScrollThumb.Of(LanesH, LanesH, Channels * LaneH, _scrollY);
            return new Rect(Bounds.Width - BarT, RulerH + at, BarT, len);
        }
        return null;
    }

    private Bar BarAt(Point p) =>
        BarAcross && p.Y >= Bounds.Height - BarT && p.X >= HeadW ? Bar.Across :
        BarDown && p.X >= Bounds.Width - BarT && p.Y >= RulerH ? Bar.Down : Bar.None;

    // The clips chosen: one that plays nothing any more, or whose place is gone, is one no longer
    private HashSet<(int Place, int Channel)> ChosenIn(TrackerSong song)
    {
        _chosen.RemoveWhere(c => c.Place >= song.Order.Count || c.Channel >= song.Channels || Clips.IsEmpty(song, c.Place, c.Channel));
        return _chosen;
    }

    /// <summary>The clips chosen, the first place's first.</summary>
    public (int Place, int Channel)[] ChosenClips => Song is { } song ? [.. ChosenIn(song).Order()] : [];

    /// <summary>Clips chosen from outside (what they were made or moved to): these, and no others.</summary>
    public void Choose(IEnumerable<(int Place, int Channel)> clips)
    {
        _chosen.Clear();
        _chosen.UnionWith(clips);
        InvalidateVisual();
    }

    /// <summary>How far the view is scrolled, for a test: across in pixels and down.</summary>
    public (double X, double Y) Scrolled => (_scrollX, _scrollY);

    /// <summary>The row each place of the order list starts at, and after the last the song's rows in all.</summary>
    public static int[] Starts(TrackerSong song)
    {
        var starts = new int[song.Order.Count + 1];
        for (int i = 0; i < song.Order.Count; i++)
            starts[i + 1] = starts[i] + song.Patterns[Math.Clamp(song.Order[i], 0, song.Patterns.Count - 1)].Rows;
        return starts;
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

    /// <summary>A pattern's colour: the same pattern the same wherever it comes, its neighbours unlike it.</summary>
    public static Color PatternColor(int pattern, byte alpha = 255)
    {
        double h = (pattern * 137.5) % 360, s = 0.55, v = 0.80;
        double c = v * s, x = c * (1 - Math.Abs(h / 60 % 2 - 1)), m = v - c;
        var (r, g, b) = ((int)(h / 60)) switch
        {
            0 => (c, x, 0.0), 1 => (x, c, 0.0), 2 => (0.0, c, x), 3 => (0.0, x, c), 4 => (x, 0.0, c), _ => (c, 0.0, x)
        };
        return Color.FromArgb(alpha, (byte)((r + m) * 255), (byte)((g + m) * 255), (byte)((b + m) * 255));
    }

    public override void Render(DrawingContext ctx)
    {
        var bg = Res("AmosCanvasBg", Brushes.Black);
        var fg = Res("AmosInputFg", Brushes.White);
        var label = Res("AmosLabelFg", Brushes.LightBlue);
        var title = Res("AmosTitleFg", Brushes.Yellow);
        var panel = Res("AmosPanelBg", Brushes.DarkBlue);
        var border = Res("AmosPanelBorder", Brushes.LightBlue);
        ctx.FillRectangle(bg, new Rect(Bounds.Size));
        var song = Song;
        if (song == null) return;

        var fgColor = fg is ISolidColorBrush sb ? sb.Color : Colors.White;
        var faint = new SolidColorBrush(Color.FromArgb(18, fgColor.R, fgColor.G, fgColor.B));
        var line = new Pen(new SolidColorBrush(Color.FromArgb(50, fgColor.R, fgColor.G, fgColor.B)));
        var barLine = new Pen(new SolidColorBrush(Color.FromArgb(26, fgColor.R, fgColor.G, fgColor.B)));
        var starts = Starts(song);
        int channels = Channels;
        double laneH = LaneH, w = Bounds.Width, h = Bounds.Height;
        if (!_fitted && w > HeadW + 100)
        {
            _fitted = true;
            _rowW = Math.Clamp((FitW - 24) / Math.Max(1, starts[^1]), 1.5, 4);
        }
        ClampScroll(starts[^1], channels, laneH);
        var chosen = ChosenIn(song);

        // The lanes, and on each its clips
        using (ctx.PushClip(new Rect(HeadW, RulerH, Math.Max(0, w - HeadW), Math.Max(0, h - RulerH))))
        {
            for (int c = 0; c < channels; c++)
            {
                double y = RulerH + c * laneH - _scrollY;
                if (y + laneH < RulerH || y > h) continue;
                if (c % 2 == 1) ctx.FillRectangle(faint, new Rect(HeadW, y, w - HeadW, laneH));
                bool muted = Muted != null && c < Muted.Length && Muted[c];
                for (int pos = 0; pos < song.Order.Count; pos++)
                {
                    double x0 = HeadW + starts[pos] * _rowW - _scrollX, x1 = HeadW + starts[pos + 1] * _rowW - _scrollX;
                    if (x1 < HeadW || x0 > w) continue;
                    var r = new Rect(x0 + 1, y + 2, Math.Max(1, x1 - x0 - 2), laneH - 4);
                    DrawClip(ctx, song, pos, c, r, muted, title, fgColor);
                    if (chosen.Contains((pos, c)))      // a clip chosen: lit, with an edge in the text's colour
                        ctx.DrawRectangle(new SolidColorBrush(Color.FromArgb(60, 255, 255, 255)), new Pen(fg, 2), r, 3, 3);
                }
            }
            if (_press is { } from && _dragTo is { } to)
            {
                // The clips dragged: where they would land, in their own colours
                var (places, lanes) = Clips.Fit(song, Dragged(song, from), to.Position - from.Position, to.Channel - from.Channel);
                foreach (var (place, lane) in Dragged(song, from))
                {
                    var (gx0, gx1) = Across(song, starts, place + places, starts[place + 1] - starts[place]);
                    var ghost = new Rect(HeadW + gx0 - _scrollX + 1, RulerH + (lane + lanes) * laneH - _scrollY + 2, Math.Max(1, gx1 - gx0 - 2), laneH - 4);
                    ctx.DrawRectangle(new SolidColorBrush(PatternColor(song.PatternAt(place, lane), 110)), new Pen(title, 2, new DashStyle([3, 2], 0)), ghost, 3, 3);
                }
            }
            if (_band is { } band)                  // the band that chooses
                ctx.DrawRectangle(faint, new Pen(title, 1, new DashStyle([3, 3], 0)),
                    new Rect(new Point(HeadW + band.From.X - _scrollX, RulerH + band.From.Y - _scrollY), new Point(HeadW + band.To.X - _scrollX, RulerH + band.To.Y - _scrollY)));
            if (LoopAcross(song, starts) is var (lx0, lx1))
            {
                // The loop: what is outside it dimmed, its edges lines in the titles' colour
                var bgColor = bg is ISolidColorBrush solid ? solid.Color : Colors.Black;
                var dim = new SolidColorBrush(Color.FromArgb(120, bgColor.R, bgColor.G, bgColor.B));
                if (lx0 > HeadW) ctx.FillRectangle(dim, new Rect(HeadW, RulerH, lx0 - HeadW, h - RulerH));
                if (lx1 < w) ctx.FillRectangle(dim, new Rect(Math.Max(HeadW, lx1), RulerH, w - Math.Max(HeadW, lx1), h - RulerH));
                var edge = new Pen(title, 1.5);
                ctx.DrawLine(edge, new Point(lx0, RulerH), new Point(lx0, h));
                ctx.DrawLine(edge, new Point(lx1, RulerH), new Point(lx1, h));
            }
            // Bars (16 rows), and the places' edges
            for (int pos = 0; pos < song.Order.Count; pos++)
            {
                for (int r = 16; r < starts[pos + 1] - starts[pos]; r += 16)
                {
                    double bx = HeadW + (starts[pos] + r) * _rowW - _scrollX;
                    if (bx >= HeadW && bx <= w && _rowW * 16 >= 12) ctx.DrawLine(barLine, new Point(bx, RulerH), new Point(bx, h));
                }
                double x = HeadW + starts[pos] * _rowW - _scrollX;
                if (x >= HeadW && x <= w) ctx.DrawLine(line, new Point(x, RulerH), new Point(x, h));
            }
        }

        // The ruler: each place's number, and the cursor's and the playing row's marks
        ctx.FillRectangle(panel, new Rect(0, 0, w, RulerH));
        using (ctx.PushClip(new Rect(HeadW, 0, Math.Max(0, w - HeadW), h)))
        {
            for (int pos = 0; pos < song.Order.Count; pos++)
            {
                double x = HeadW + starts[pos] * _rowW - _scrollX;
                if (x + 40 < HeadW || x > w) continue;
                ctx.DrawLine(line, new Point(x, 0), new Point(x, RulerH));
                double room = (starts[pos + 1] - starts[pos]) * _rowW;
                if (room >= 20 || pos % 4 == 0 || pos == Position)
                    ctx.DrawText(Text(pos.ToString("D2", CultureInfo.InvariantCulture), pos == Position ? title : label, room >= 20 ? 11 : 9), new Point(x + 3, 3));
            }
            if (LoopAcross(song, starts) is var (lx0, lx1))
            {
                // The loop on the ruler: a bar under its places' numbers, a hook at each end
                ctx.FillRectangle(title, new Rect(lx0, RulerH - 4, Math.Max(2, lx1 - lx0), 3));
                ctx.FillRectangle(title, new Rect(lx0, RulerH - 9, 2, 8));
                ctx.FillRectangle(title, new Rect(lx1 - 2, RulerH - 9, 2, 8));
            }
            if (Position >= 0 && Position < song.Order.Count)
            {
                double cx = HeadW + (starts[Position] + Math.Max(0, CursorRow)) * _rowW - _scrollX;
                ctx.DrawLine(new Pen(new SolidColorBrush(Color.FromArgb(220, 90, 150, 255)), 1.5), new Point(cx, 0), new Point(cx, h));
            }
            if (PlayPosition >= 0 && PlayPosition < song.Order.Count && PlayRow >= 0)
            {
                double px = HeadW + (starts[PlayPosition] + PlayRow) * _rowW - _scrollX;
                ctx.DrawLine(new Pen(new SolidColorBrush(Color.FromRgb(60, 210, 100)), 2), new Point(px, 0), new Point(px, h));
            }
        }

        if (_loopPress != null && _loopDrawn && _loop is { } set)       // the loop as it is drawn, said at the ruler's right
        {
            var says = Text(set.From == set.To ? $"loop: place {set.From:D2}" : $"loop: places {set.From:D2} – {set.To:D2}", title, 10);
            ctx.FillRectangle(panel, new Rect(w - says.Width - 12, 0, says.Width + 12, RulerH - 1));
            ctx.DrawText(says, new Point(w - says.Width - 6, 4));
        }
        if (_press != null && _dragTo is { } at)        // what letting go would do, said at the ruler's right
        {
            string where = $"{(at.Position >= song.Order.Count ? "a new place" : "place")} {at.Position:D2}, channel {at.Channel + 1}";
            int count = Dragged(song, _press.Value).Count;
            string what = count > 1 ? $"{count} clips, this one " : "";
            var says = Text(_dragCopy ? $"{(count > 1 ? $"copies of {what}" : "a copy ")}at {where}" : $"move {what}to {where}  ·  Alt: a copy", title, 10);
            ctx.FillRectangle(panel, new Rect(w - says.Width - 12, 0, says.Width + 12, RulerH - 1));
            ctx.DrawText(says, new Point(w - says.Width - 6, 4));
        }

        else if (_band != null || ChosenIn(song).Count > 0)     // how many are chosen
        {
            int count = ChosenIn(song).Count;
            var says = Text(count == 0 ? "no clip chosen" : $"{(count == 1 ? "1 clip" : $"{count} clips")} chosen  ·  Esc: none", title, 10);
            ctx.FillRectangle(panel, new Rect(w - says.Width - 12, 0, says.Width + 12, RulerH - 1));
            ctx.DrawText(says, new Point(w - says.Width - 6, 4));
        }

        // The channels' numbers, at the left of their lanes
        ctx.FillRectangle(panel, new Rect(0, RulerH, HeadW, Math.Max(0, h - RulerH)));
        using (ctx.PushClip(new Rect(0, RulerH, HeadW, Math.Max(0, h - RulerH))))
        {
            for (int c = 0; c < channels; c++)
            {
                double y = RulerH + c * laneH - _scrollY;
                if (y + laneH < RulerH || y > h) continue;
                bool muted = Muted != null && c < Muted.Length && Muted[c];
                if (c == Channel) ctx.FillRectangle(new SolidColorBrush(Color.FromArgb(60, 90, 150, 255)), new Rect(0, y, HeadW, laneH));
                var t = Text((c + 1).ToString("D2", CultureInfo.InvariantCulture) + (muted ? " M" : ""), muted ? label : title, 11);
                ctx.DrawText(t, new Point(6, y + (laneH - t.Height) / 2));
                ctx.DrawLine(barLine, new Point(0, y + laneH), new Point(HeadW, y + laneH));
            }
        }
        ctx.FillRectangle(panel, new Rect(0, 0, HeadW, RulerH));
        ctx.DrawText(Text("ALL", label, 9), new Point(4, 4));
        // … and the wave: the clips' curves shown (lit) or their notes
        if (_curves) ctx.FillRectangle(new SolidColorBrush(Color.FromArgb(70, 90, 150, 255)), new Rect(CurvesX, 2, HeadW - CurvesX - 2, RulerH - 4), 3);
        var wave = new Pen(_curves ? title : label, 1.4);
        for (int i = 0; i < 12; i++)
            ctx.DrawLine(wave, new Point(CurvesX + 2 + i, RulerH / 2 - 4 * Math.Sin(i * Math.PI / 6)), new Point(CurvesX + 3 + i, RulerH / 2 - 4 * Math.Sin((i + 1) * Math.PI / 6)));
        // The scroll bars, over the lanes' edges
        foreach (var bar in new[] { Bar.Across, Bar.Down })
        {
            if (Thumb(bar) is not { } thumb) continue;
            var track = bar == Bar.Across ? new Rect(0, h - BarT, w, BarT) : new Rect(w - BarT, RulerH, BarT, Math.Max(0, h - RulerH));
            ctx.FillRectangle(panel, track);
            byte lit = (byte)(_bar == bar ? 190 : _barOver == bar ? 140 : 90);
            ctx.FillRectangle(new SolidColorBrush(Color.FromArgb(lit, fgColor.R, fgColor.G, fgColor.B)), thumb.Deflate(new Thickness(bar == Bar.Across ? 1 : 3, bar == Bar.Across ? 3 : 1)), 3);
        }
        ctx.DrawLine(new Pen(border), new Point(HeadW, 0), new Point(HeadW, h));
        ctx.DrawLine(new Pen(border), new Point(0, RulerH), new Point(w, RulerH));
    }

    private void DrawClip(DrawingContext ctx, TrackerSong song, int pos, int channel, Rect r, bool muted, IBrush title, Color fg)
    {
        int index = song.PatternAt(pos, channel);
        var pattern = song.Patterns[index];
        int rows = Math.Min(pattern.Rows, song.Patterns[Math.Clamp(song.Order[pos], 0, song.Patterns.Count - 1)].Rows);
        bool chosen = pos == Position && channel == Channel;

        var notes = ClipNotes.Of(pattern, channel);
        notes.RemoveAll(n => n.Row >= rows);
        var curves = _curves ? ClipAutomation.Kinds.Select(k => (Kind: k, Points: ClipAutomation.Points(pattern, channel, rows, k))).Where(c => c.Points.Count > 0).ToList() : null;
        if (curves != null && (notes.Count > 0 || curves.Count > 0))
        {
            // Its values: the clip dark, its notes faint, and each kind's curve as the player plays it (level while a
            // value lasts, a slope where it glides to the next row's)
            ctx.DrawRectangle(new SolidColorBrush(PatternColor(index, (byte)(muted ? 26 : 46))),
                chosen ? new Pen(title, 2) : new Pen(new SolidColorBrush(PatternColor(index, (byte)(muted ? 70 : 150)))), r, 3, 3);
            double inTop = r.Y + 3, inH = Math.Max(2, r.Height - 6);
            using (ctx.PushClip(r))
            {
                if (notes.Count > 0)
                {
                    int low = notes.Min(n => n.Note), high = notes.Max(n => n.Note);
                    var dim = new SolidColorBrush(PatternColor(index, (byte)(muted ? 50 : 90)));
                    foreach (var n in notes)
                    {
                        double x = r.X + n.Row * _rowW, len = Math.Max(2, Math.Min(n.Length, rows - n.Row) * _rowW - 1);
                        double y = high == low ? inTop + inH / 2 : inTop + inH - (n.Note - low) * inH / (high - low);
                        ctx.FillRectangle(dim, new Rect(x, Math.Min(y, r.Bottom - 4) - 1, len, 2));
                    }
                }
                foreach (var (kind, points) in curves)
                {
                    double Y(int value) => inTop + inH - inH * value / ClipAutomation.Max(kind);
                    double X(int row) => r.X + row * _rowW;
                    var pen = new Pen(new SolidColorBrush(PianoRollView.AutoColor(kind, (byte)(muted ? 120 : 255))), 1.4);
                    var step = new Pen(new SolidColorBrush(PianoRollView.AutoColor(kind, (byte)(muted ? 50 : 100))), 1);
                    for (int i = 0; i < points.Count; i++)
                    {
                        var pt = points[i];
                        bool next = i + 1 < points.Count && points[i + 1].Row == pt.Until;
                        if (pt.Glides && next) ctx.DrawLine(pen, new Point(X(pt.Row), Y(pt.Value)), new Point(X(pt.Until), Y(points[i + 1].Value)));
                        else
                        {
                            ctx.DrawLine(pen, new Point(X(pt.Row), Y(pt.Value)), new Point(X(pt.Until), Y(pt.Value)));
                            if (next) ctx.DrawLine(step, new Point(X(pt.Until), Y(pt.Value)), new Point(X(pt.Until), Y(points[i + 1].Value)));
                        }
                    }
                }
            }
            return;
        }
        if (notes.Count == 0)
        {
            // Nothing played there: its place only, so that the song's shape is still seen
            if (chosen) ctx.DrawRectangle(null, new Pen(title, 1.5), r, 3, 3);
            else ctx.DrawRectangle(null, new Pen(new SolidColorBrush(Color.FromArgb(22, fg.R, fg.G, fg.B))), r, 3, 3);
            return;
        }
        var color = PatternColor(index, (byte)(muted ? 70 : 200));
        ctx.DrawRectangle(new SolidColorBrush(color), chosen ? new Pen(title, 2) : new Pen(new SolidColorBrush(PatternColor(index, (byte)(muted ? 110 : 255)))), r, 3, 3);

        int lo = int.MaxValue, hi = int.MinValue;
        foreach (var n in notes) { lo = Math.Min(lo, n.Note); hi = Math.Max(hi, n.Note); }
        var ink = new SolidColorBrush(Color.FromArgb((byte)(muted ? 120 : 235), 20, 22, 32));
        bool numbered = r.Width >= 26 && r.Height >= 15;
        double top = r.Y + (numbered ? 11 : 3), span = Math.Max(2, r.Bottom - 3 - top);
        using (ctx.PushClip(r))
        {
            foreach (var n in notes)
            {
                double x = r.X + n.Row * _rowW, len = Math.Max(2, Math.Min(n.Length, rows - n.Row) * _rowW - 1);
                double y = hi == lo ? top + span / 2 : top + span - (n.Note - lo) * span / (hi - lo);
                ctx.FillRectangle(ink, new Rect(x, Math.Min(y, r.Bottom - 4) - 1, len, 2));
            }
            if (numbered) ctx.DrawText(Text(index.ToString("D2", CultureInfo.InvariantCulture), ink, 9), new Point(r.X + 3, r.Y));
        }
    }

    // The clips that go when one is dragged: it alone, or if it is one of those chosen all of them
    private List<(int Place, int Channel)> Dragged(TrackerSong song, (int Position, int Channel, Point At) held)
    {
        var clips = new List<(int Place, int Channel)> { (held.Position, held.Channel) };
        if (ChosenIn(song).Contains(clips[0]))
            foreach (var c in _chosen)
                if (c != clips[0]) clips.Add(c);
        return clips;
    }

    // Where a place is across the lanes, in pixels from the song's start: one past the last where it would be made, as
    // long as the place it is made from
    private (double From, double To) Across(TrackerSong song, int[] starts, int place, int rows)
    {
        int count = song.Order.Count;
        if (place < count) return (starts[place] * _rowW, starts[place + 1] * _rowW);
        int from = starts[count] + (place - count) * rows;
        return (from * _rowW, (from + rows) * _rowW);
    }

    // The loop's edges across the view: its places', or the rows' of one place
    private (double From, double To)? LoopAcross(TrackerSong song, int[] starts)
    {
        if (_loop is not { } loop || loop.From >= song.Order.Count) return null;
        int from = starts[loop.From], to = starts[Math.Min(loop.To, song.Order.Count - 1) + 1];
        if (LoopRows is { } rows && loop.From == loop.To) (from, to) = (Math.Min(from + rows.From, to), Math.Min(from + rows.To + 1, to));
        return (HeadW + from * _rowW - _scrollX, HeadW + to * _rowW - _scrollX);
    }

    // The room after the song's end while clips are dragged: a new place's
    private double DragRoom => _press is { } held && _dragTo != null && Song is { } song && held.Position < song.Order.Count
        ? (Starts(song)[held.Position + 1] - Starts(song)[held.Position]) * _rowW : 0;

    private void ClampScroll(int rows, int channels, double laneH)
    {
        _scrollX = Math.Clamp(_scrollX, 0, Math.Max(0, rows * _rowW + 24 + DragRoom - LanesW));
        _scrollY = Math.Clamp(_scrollY, 0, Math.Max(0, channels * laneH - LanesH));
    }

    /// <summary>The row of the song at a place across the view (0 at the song's start; not kept within the song).</summary>
    private double RowAt(double x) => (x - HeadW + _scrollX) / _rowW;

    private (int Position, int Row) PlaceAt(TrackerSong song, double x)
    {
        var starts = Starts(song);
        int row = (int)Math.Clamp(Math.Floor(RowAt(x)), 0, Math.Max(0, starts[^1] - 1));
        int pos = 0;
        while (pos < song.Order.Count - 1 && starts[pos + 1] <= row) pos++;
        return (pos, row - starts[pos]);
    }

    /// <summary>The song's row brought into view, if it is not: the cursor's when it moves, the playing row as it goes.</summary>
    public void Show(int position, int row)
    {
        if (Song is not { } song || position < 0 || position >= song.Order.Count || Bounds.Width <= HeadW) return;
        double x = (Starts(song)[position] + Math.Max(0, row)) * _rowW, view = LanesW;
        if (x < _scrollX) _scrollX = Math.Max(0, x - view * 0.1);
        else if (x > _scrollX + view - 8) _scrollX = x - view * 0.1;
    }

    /// <summary>The channel's lane brought into view.</summary>
    public void ShowLane(int channel)
    {
        double laneH = LaneH, y = channel * laneH, view = LanesH;
        if (view <= 0) return;
        if (y < _scrollY) _scrollY = y;
        else if (y + laneH > _scrollY + view) _scrollY = y + laneH - view;
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (Song is not { } song) return;
        var p = e.GetPosition(this);
        var point = e.GetCurrentPoint(this);
        int channel = (int)Math.Floor((p.Y - RulerH + _scrollY) / LaneH);
        // A channel's number: muted; with the right button (as on the pattern's headings) or Shift, heard alone
        bool right = point.Properties.IsRightButtonPressed;
        bool alone = right || e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        if (!point.Properties.IsLeftButtonPressed && !right) return;
        if (BarAt(p) is var bar && bar != Bar.None)
        {
            // A scroll bar: its thumb taken hold of, or beside it a view's width (or height) that way
            if (!right && Thumb(bar) is { } thumb)
            {
                double at = bar == Bar.Across ? p.X : p.Y, from = bar == Bar.Across ? thumb.X : thumb.Y, len = bar == Bar.Across ? thumb.Width : thumb.Height;
                if (at >= from && at <= from + len)
                {
                    _bar = bar;
                    _barGrab = at - from;
                    e.Pointer.Capture(this);
                }
                else if (bar == Bar.Across) _scrollX += (at < from ? -1 : 1) * LanesW * 0.9;
                else _scrollY += (at < from ? -1 : 1) * LanesH * 0.9;
                ClampScroll(Starts(song)[^1], Channels, LaneH);
                InvalidateVisual();
            }
            e.Handled = true;
            return;
        }
        if (p.X < HeadW)
        {
            if (p.Y >= RulerH && channel >= 0 && channel < Channels)
                MuteToggled?.Invoke(channel, alone);
            else if (p.Y < RulerH && p.X >= CurvesX)        // the corner's wave: the clips' curves, or their notes
                Curves = !Curves;
            else if (p.Y < RulerH)                          // the corner's ALL: the whole song in view
            {
                _rowW = Math.Clamp((FitW - 24) / Math.Max(1, Starts(song)[^1]), MinRowW, MaxRowW);
                _scrollX = 0;
                InvalidateVisual();
            }
            return;
        }
        var (pos, row) = PlaceAt(song, p.X);
        bool clip = p.Y >= RulerH && channel >= 0 && channel < Channels && RowAt(p.X) < Starts(song)[^1] && !Clips.IsEmpty(song, pos, channel);
        if (right && p.Y < RulerH)                          // the right button on the ruler: the loop ended
        {
            if (_loop != null)
            {
                Loop = null;
                LoopChanged?.Invoke(null);
            }
            e.Handled = true;
            return;
        }
        if (right)                                          // the right button on a clip: taken out (one chosen: all of them)
        {
            if (clip) ClipsEmptied?.Invoke(ChosenIn(song).Contains((pos, channel)) ? ChosenClips : [(pos, channel)]);
            e.Handled = clip;
            return;
        }
        if (p.Y >= RulerH && (e.KeyModifiers.HasFlag(KeyModifiers.Meta) || e.KeyModifiers.HasFlag(KeyModifiers.Control)))
        {
            // Cmd: clips are chosen. Let go where it was pressed it chooses the clip there, or lets it go; a drag draws a band
            _choose = (p, clip ? (pos, channel) : null);
            _bandBefore = e.KeyModifiers.HasFlag(KeyModifiers.Shift) ? new HashSet<(int, int)>(ChosenIn(song)) : null;
            e.Pointer.Capture(this);
            e.Handled = true;
            return;
        }
        if (p.Y < RulerH) channel = Channel;                // (the ruler: the cursor moved along the song)
        channel = Math.Clamp(channel, 0, Channels - 1);
        if (e.ClickCount >= 2 && p.Y >= RulerH) Opened?.Invoke(pos, channel);
        else
        {
            if (p.Y >= RulerH && _chosen.Count > 0 && !(clip && ChosenIn(song).Contains((pos, channel))))
            {
                _chosen.Clear();                            // another clip, or none: those chosen are let go
                ClipsChosen?.Invoke(0);
            }
            Chosen?.Invoke(pos, channel, row);
            if (p.Y < RulerH)                               // the ruler: a drag from here sets the loop
            {
                _loopPress = (pos, p.X);
                _loopDrawn = false;
                e.Pointer.Capture(this);
            }
            if (clip)                                       // … and it may be dragged from here
            {
                _press = (pos, channel, p);
                e.Pointer.Capture(this);
            }
        }
        e.Handled = true;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (Song is not { } song) return;
        var p = e.GetPosition(this);
        if (_loopPress is { } ruler)
        {
            // A drag along the ruler: the places from where it began to here are the loop
            if (!_loopDrawn && Math.Abs(p.X - ruler.X) < 6) return;
            _loopDrawn = true;
            int to = PlaceAt(song, Math.Clamp(p.X, HeadW, HeadW + Math.Max(1, LanesW) - 1)).Position;
            LoopRows = null;
            Loop = (Math.Min(ruler.Place, to), Math.Max(ruler.Place, to));
            InvalidateVisual();
            return;
        }
        if (_bar != Bar.None)
        {
            // The thumb follows the pointer, and the view the thumb
            if (_bar == Bar.Across) _scrollX = ScrollThumb.Scrolled(LanesW, LanesW, ContentW, p.X - _barGrab - HeadW);
            else _scrollY = ScrollThumb.Scrolled(LanesH, LanesH, Channels * LaneH, p.Y - _barGrab - RulerH);
            ClampScroll(Starts(song)[^1], Channels, LaneH);
            InvalidateVisual();
            return;
        }
        if (_choose is { } began)
        {
            if (_band == null && Math.Abs(p.X - began.At.X) + Math.Abs(p.Y - began.At.Y) < 6) return;
            _dragAt = p;
            _band ??= (Content(began.At), Content(began.At));
            BandTo(song);
            if (EdgeSpeed(p) != (0, 0)) _edge.Start(); else _edge.Stop();
            return;
        }
        if (_press is not { } press)
        {
            var over = BarAt(p);
            if (over != _barOver) { _barOver = over; InvalidateVisual(); }
            return;
        }
        if (_dragTo == null && Math.Abs(p.X - press.At.X) + Math.Abs(p.Y - press.At.Y) < 6) return;
        _dragAt = p;
        _dragCopy = e.KeyModifiers.HasFlag(KeyModifiers.Alt);
        DragOver(song, retold: true);
        // Near an edge of the lanes the view goes on scrolling under the pointer
        var (dx, dy) = EdgeSpeed(p);
        if (dx != 0 || dy != 0) _edge.Start(); else _edge.Stop();
    }

    // A point of the view in the lanes' own coordinates
    private Point Content(Point p) => new(p.X - HeadW + _scrollX, p.Y - RulerH + _scrollY);

    // The band goes to where the pointer is, and the clips it touches are the ones chosen
    private void BandTo(TrackerSong song)
    {
        if (_band is not { } band) return;
        var to = Content(new Point(Math.Clamp(_dragAt.X, HeadW, HeadW + LanesW), Math.Clamp(_dragAt.Y, RulerH, RulerH + LanesH)));
        _band = (band.From, to);
        double x0 = Math.Min(band.From.X, to.X), x1 = Math.Max(band.From.X, to.X), y0 = Math.Min(band.From.Y, to.Y), y1 = Math.Max(band.From.Y, to.Y);
        _chosen.Clear();
        if (_bandBefore != null) _chosen.UnionWith(_bandBefore);
        var starts = Starts(song);
        for (int pos = 0; pos < song.Order.Count; pos++)
        {
            if (starts[pos + 1] * _rowW <= x0 || starts[pos] * _rowW >= x1) continue;
            for (int c = 0; c < Channels; c++)
                if ((c + 1) * LaneH > y0 && c * LaneH < y1 && !Clips.IsEmpty(song, pos, c)) _chosen.Add((pos, c));
        }
        InvalidateVisual();
    }

    // The place and the lane a clip dragged is over, from where the pointer is
    private void DragOver(TrackerSong song, bool retold = false)
    {
        int channel = Math.Clamp((int)Math.Floor((Math.Clamp(_dragAt.Y, RulerH, RulerH + LanesH - 1) - RulerH + _scrollY) / LaneH), 0, Channels - 1);
        double x = Math.Clamp(_dragAt.X, HeadW, HeadW + LanesW - 1);
        // (past the song's last place: a new one after it)
        var to = (RowAt(x) >= Starts(song)[^1] ? song.Order.Count : PlaceAt(song, x).Position, channel);
        if (_dragTo == to && !retold) return;
        _dragTo = to;
        Cursor = _dragCopy ? CopyCursor : MoveCursor;
        InvalidateVisual();
    }

    // How fast the view scrolls with a clip held near an edge of the lanes (or past it): pixels a tick, faster further out
    private (double Dx, double Dy) EdgeSpeed(Point p)
    {
        static double Speed(double into) => Math.Clamp(into / EdgeW, 0.15, 2.5) * 16;
        double left = HeadW + EdgeW, right = HeadW + LanesW - EdgeW, top = RulerH + EdgeW / 2, bottom = RulerH + LanesH - EdgeW / 2;
        double dx = BarAcross || DragRoom > 0 ? p.X < left ? -Speed(left - p.X) : p.X > right ? Speed(p.X - right) : 0 : 0;
        double dy = BarDown ? p.Y < top ? -Speed(top - p.Y) : p.Y > bottom ? Speed(p.Y - bottom) : 0 : 0;
        return (dx, dy);
    }

    private void EdgeScroll()
    {
        if ((_press == null || _dragTo == null) && _band == null || Song is not { } song) { _edge.Stop(); return; }
        var (dx, dy) = EdgeSpeed(_dragAt);
        double x = _scrollX, y = _scrollY;
        _scrollX += dx;
        _scrollY += dy;
        ClampScroll(Starts(song)[^1], Channels, LaneH);
        if (_scrollX == x && _scrollY == y) { _edge.Stop(); return; }      // (at the song's end, or its start)
        if (_band != null) BandTo(song); else DragOver(song);
        InvalidateVisual();
    }

    /// <summary>A key that is the arrangement's own, with clips chosen: Esc (none of them), Delete (they are taken
    /// out). False: it is not.</summary>
    public bool OwnKey(Key key, KeyModifiers mods)
    {
        if (mods != KeyModifiers.None || ChosenClips is not { Length: > 0 } clips) return false;
        switch (key)
        {
            case Key.Escape:
                Choose([]);
                ClipsChosen?.Invoke(0);
                return true;
            case Key.Delete:
            case Key.Back:
                ClipsEmptied?.Invoke(clips);
                return true;
        }
        return false;
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        var press = _press;
        var to = _dragTo;
        bool copy = e.KeyModifiers.HasFlag(KeyModifiers.Alt);
        if (_bar != Bar.None) { _bar = Bar.None; InvalidateVisual(); }
        bool looped = _loopPress != null && _loopDrawn;
        _loopPress = null;
        _loopDrawn = false;
        var choose = _choose;
        bool banded = _band != null;
        var dragged = press is { } held && Song is { } now ? Dragged(now, held) : null;
        EndDrag();
        e.Pointer.Capture(null);
        if (choose is { } at)
        {
            // Cmd let go: the band's clips are chosen; without a drag the clip pressed, or it is let go
            if (!banded && at.Clip is { } one)
            {
                if (!_chosen.Remove(one)) _chosen.Add(one);
            }
            else if (!banded) _chosen.Clear();
            ClipsChosen?.Invoke(ChosenClips.Length);
            InvalidateVisual();
            return;
        }
        if (looped)
        {
            InvalidateVisual();
            LoopChanged?.Invoke(_loop);
        }
        if (press is { } from && to is { } t && (t.Position != from.Position || t.Channel != from.Channel))
            ClipsDragged?.Invoke(new ClipDrag(dragged!, t.Position - from.Position, t.Channel - from.Channel, copy));
    }

    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        if (_barOver != Bar.None) { _barOver = Bar.None; InvalidateVisual(); }
    }

    protected override void OnPointerCaptureLost(PointerCaptureLostEventArgs e)
    {
        base.OnPointerCaptureLost(e);
        if (_bar != Bar.None) { _bar = Bar.None; InvalidateVisual(); }
        _loopPress = null;
        _loopDrawn = false;
        EndDrag();
    }

    private void EndDrag()
    {
        _edge.Stop();
        _choose = null;
        _band = null;
        _bandBefore = null;
        if (_press == null && _dragTo == null) return;
        _press = null;
        _dragTo = null;
        Cursor = Cursor.Default;
        InvalidateVisual();
    }

    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        bool zoom = e.KeyModifiers.HasFlag(KeyModifiers.Control) || e.KeyModifiers.HasFlag(KeyModifiers.Meta);
        if (zoom)
        {
            // Zoomed about the pointer: the row under it stays under it
            double x = e.GetPosition(this).X, row = RowAt(x);
            _rowW = Math.Clamp(_rowW * (e.Delta.Y > 0 ? 1.25 : 0.8), MinRowW, MaxRowW);
            _scrollX = row * _rowW - (x - HeadW);
        }
        else
        {
            bool tall = BarDown;
            double dx = e.Delta.X, dy = e.Delta.Y;
            if (e.KeyModifiers.HasFlag(KeyModifiers.Shift) || !tall) { dx += dy; dy = 0; }
            _scrollX -= dx * 48;
            _scrollY -= dy * 32;
        }
        InvalidateVisual();
        e.Handled = true;
    }
}

/// <summary>A scroll bar's thumb, for the views that draw their own: where it is along its track and how long, from how
/// much of all there is is seen and how far it is scrolled; and the scroll that a place of the thumb stands for.</summary>
public static class ScrollThumb
{
    /// <summary>The thumb in a track so long: as large a part of it as what is seen is of all (not shorter than least),
    /// as far along the room left as the scroll is along its own (all − seen at the most).</summary>
    public static (double At, double Length) Of(double track, double seen, double all, double scrolled, double least = 28)
    {
        if (track <= 0) return (0, 0);
        if (all <= seen) return (0, track);
        double length = Math.Clamp(track * seen / all, Math.Min(least, track), track);
        return (Math.Clamp(scrolled / (all - seen), 0, 1) * (track - length), length);
    }

    /// <summary>The scroll for the thumb put so far along its track: 0 at its start, all − seen at its end.</summary>
    public static double Scrolled(double track, double seen, double all, double at, double least = 28)
    {
        double length = Of(track, seen, all, 0, least).Length;
        return all <= seen || track - length <= 0 ? 0 : Math.Clamp(at / (track - length), 0, 1) * (all - seen);
    }
}
