using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform;

namespace Nova68.Editor.Graphics;

/// <summary>
/// A picture drawn large, a block of screen pixels for each of its pixels, over a checkerboard
/// where it is see-through, with a grid. The mouse is reported in the picture's pixels.
/// </summary>
public sealed class PixelCanvas : Control
{
    private WriteableBitmap? _bitmap;
    private int _w = 1, _h = 1;
    private int _zoom = 8;
    private bool _dragging;
    private MouseButton _button;

    /// <summary>Lines every so many pixels (1 = round each pixel when the zoom allows; a tile size for a map).</summary>
    public int GridStep { get; set; } = 1;
    public bool ShowGrid { get; set; } = true;

    /// <summary>A second grid, every so many pixels (the frames of a sheet, the tiles of a tileset), 0 = none.</summary>
    public int MajorStepX { get; set; }
    public int MajorStepY { get; set; }

    /// <summary>A rectangle to outline (the chosen tile), in the picture's pixels; empty = none.</summary>
    public PixelRect Highlight
    {
        get => _highlight;
        set
        {
            _highlight = value;
            InvalidateVisual();
        }
    }
    private PixelRect _highlight;

    /// <summary>The zoom changed (by the wheel, a key or a button).</summary>
    public event Action? ZoomChanged;

    /// <summary>Screen pixels a picture pixel.</summary>
    public int Zoom
    {
        get => _zoom;
        set
        {
            var zoom = Math.Clamp(value, 1, 64);
            if (zoom == _zoom) return;
            _zoom = zoom;
            InvalidateMeasure();
            InvalidateVisual();
            ZoomChanged?.Invoke();
        }
    }

    /// <summary>Pressed, dragged or let go at a pixel: x, y, which button, and the phase.</summary>
    public event Action<int, int, MouseButton, PaintPhase>? Paint;

    /// <summary>The pointer is over a pixel (−1, −1 when it leaves).</summary>
    public event Action<int, int>? Hover;

    public PixelCanvas()
    {
        ClipToBounds = true;
        Focusable = true;
    }

    /// <summary>Shows a picture ($AARRGGBB, <paramref name="w"/> × <paramref name="h"/>).</summary>
    public void SetPixels(uint[] argb, int w, int h)
    {
        if (_bitmap is null || w != _w || h != _h)
        {
            _w = Math.Max(1, w);
            _h = Math.Max(1, h);
            _bitmap = new WriteableBitmap(new PixelSize(_w, _h), new Vector(96, 96), PixelFormat.Bgra8888, AlphaFormat.Unpremul);
            InvalidateMeasure();
        }
        using (var fb = _bitmap.Lock())
        {
            unsafe
            {
                var dst = (uint*)fb.Address;
                var stride = fb.RowBytes / 4;
                for (var y = 0; y < h; y++)
                    for (var x = 0; x < w; x++)
                    {
                        var p = argb[y * w + x];
                        var a = p >> 24;
                        // over a checkerboard where it is see-through
                        uint check = ((x >> 2) + (y >> 2)) % 2 == 0 ? 0xFF3A3F46u : 0xFF2C3036u;
                        if (a == 255) dst[y * stride + x] = p;
                        else if (a == 0) dst[y * stride + x] = check;
                        else
                        {
                            uint Mix(int s) => ((p >> s & 255) * a + (check >> s & 255) * (255 - a)) / 255 << s;
                            dst[y * stride + x] = 0xFF000000 | Mix(16) | Mix(8) | Mix(0);
                        }
                    }
            }
        }
        InvalidateVisual();
    }

    /// <summary>The largest zoom at which the picture fits in a box.</summary>
    public static int FitZoom(int w, int h, double boxW, double boxH) =>
        Math.Clamp((int)Math.Floor(Math.Min(boxW / Math.Max(1, w), boxH / Math.Max(1, h))), 1, 64);

    protected override Size MeasureOverride(Size availableSize) => new(_w * _zoom, _h * _zoom);

    public override void Render(DrawingContext dc)
    {
        if (_bitmap is null) return;
        var dest = new Rect(0, 0, _w * _zoom, _h * _zoom);
        using (dc.PushRenderOptions(new RenderOptions { BitmapInterpolationMode = BitmapInterpolationMode.None }))
            dc.DrawImage(_bitmap, new Rect(0, 0, _w, _h), dest);
        if (ShowGrid && GridStep * _zoom >= 6)
        {
            var pen = new Pen(new SolidColorBrush(Color.FromArgb(40, 255, 255, 255)), 1);
            for (var x = GridStep; x < _w; x += GridStep) dc.DrawLine(pen, new Point(x * _zoom + 0.5, 0), new Point(x * _zoom + 0.5, dest.Height));
            for (var y = GridStep; y < _h; y += GridStep) dc.DrawLine(pen, new Point(0, y * _zoom + 0.5), new Point(dest.Width, y * _zoom + 0.5));
        }
        if (MajorStepX > 0 && MajorStepY > 0)
        {
            var pen = new Pen(new SolidColorBrush(Color.FromArgb(150, 120, 190, 255)), 1);
            for (var x = MajorStepX; x < _w; x += MajorStepX) dc.DrawLine(pen, new Point(x * _zoom + 0.5, 0), new Point(x * _zoom + 0.5, dest.Height));
            for (var y = MajorStepY; y < _h; y += MajorStepY) dc.DrawLine(pen, new Point(0, y * _zoom + 0.5), new Point(dest.Width, y * _zoom + 0.5));
        }
        if (Highlight.Width > 0)
        {
            var r = new Rect(Highlight.X * _zoom + 0.5, Highlight.Y * _zoom + 0.5, Highlight.Width * _zoom - 1, Highlight.Height * _zoom - 1);
            dc.DrawRectangle(null, new Pen(Brushes.White, 2), r);
            dc.DrawRectangle(null, new Pen(Brushes.Black, 1), r.Inflate(-2));
        }
    }

    private (int X, int Y) PixelAt(PointerEventArgs e)
    {
        var p = e.GetPosition(this);
        return ((int)Math.Floor(p.X / _zoom), (int)Math.Floor(p.Y / _zoom));
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        var props = e.GetCurrentPoint(this).Properties;
        _button = props.IsRightButtonPressed ? MouseButton.Right : MouseButton.Left;
        _dragging = true;
        e.Pointer.Capture(this);
        Focus();
        var (x, y) = PixelAt(e);
        Paint?.Invoke(x, y, _button, PaintPhase.Down);
        e.Handled = true;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        var (x, y) = PixelAt(e);
        Hover?.Invoke(x < _w && y < _h ? x : -1, x < _w && y < _h ? y : -1);
        if (_dragging) Paint?.Invoke(x, y, _button, PaintPhase.Move);
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (!_dragging) return;
        _dragging = false;
        var (x, y) = PixelAt(e);
        Paint?.Invoke(x, y, _button, PaintPhase.Up);
        e.Pointer.Capture(null);
    }

    /// <summary>Cmd (Ctrl) and the wheel: larger or smaller. The wheel alone scrolls.</summary>
    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        if (!e.KeyModifiers.HasFlag(OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control))
        {
            base.OnPointerWheelChanged(e);
            return;
        }
        Zoom += e.Delta.Y > 0 ? 1 : -1;
        e.Handled = true;
    }

    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        Hover?.Invoke(-1, -1);
    }
}

public enum PaintPhase { Down, Move, Up }

/// <summary>The drawing tools both editors share: where a line, a box, an ellipse or a fill lands.</summary>
public static partial class Shapes
{
    public static IEnumerable<(int X, int Y)> Line(int x0, int y0, int x1, int y1)
    {
        int dx = Math.Abs(x1 - x0), sx = x0 < x1 ? 1 : -1, dy = -Math.Abs(y1 - y0), sy = y0 < y1 ? 1 : -1, err = dx + dy;
        while (true)
        {
            yield return (x0, y0);
            if (x0 == x1 && y0 == y1) yield break;
            var e2 = 2 * err;
            if (e2 >= dy) { err += dy; x0 += sx; }
            if (e2 <= dx) { err += dx; y0 += sy; }
        }
    }

    public static IEnumerable<(int X, int Y)> Box(int x0, int y0, int x1, int y1, bool fill)
    {
        (x0, x1) = (Math.Min(x0, x1), Math.Max(x0, x1));
        (y0, y1) = (Math.Min(y0, y1), Math.Max(y0, y1));
        for (var y = y0; y <= y1; y++)
            for (var x = x0; x <= x1; x++)
                if (fill || y == y0 || y == y1 || x == x0 || x == x1)
                    yield return (x, y);
    }

    public static IEnumerable<(int X, int Y)> Ellipse(int x0, int y0, int x1, int y1, bool fill)
    {
        (x0, x1) = (Math.Min(x0, x1), Math.Max(x0, x1));
        (y0, y1) = (Math.Min(y0, y1), Math.Max(y0, y1));
        double cx = (x0 + x1) / 2.0, cy = (y0 + y1) / 2.0, rx = (x1 - x0) / 2.0 + 0.5, ry = (y1 - y0) / 2.0 + 0.5;
        bool Inside(int x, int y) => (x - cx) * (x - cx) / (rx * rx) + (y - cy) * (y - cy) / (ry * ry) <= 1.0;
        for (var y = y0; y <= y1; y++)
            for (var x = x0; x <= x1; x++)
            {
                if (!Inside(x, y)) continue;
                // the edge: a pixel inside with a neighbour outside
                if (fill || !Inside(x - 1, y) || !Inside(x + 1, y) || !Inside(x, y - 1) || !Inside(x, y + 1))
                    yield return (x, y);
            }
    }

    /// <summary>The area of the same value as at x, y, four ways.</summary>
    public static List<(int X, int Y)> Flood<T>(T[] cells, int w, int h, int x, int y) where T : IEquatable<T>
    {
        var result = new List<(int, int)>();
        if (x < 0 || y < 0 || x >= w || y >= h) return result;
        var target = cells[y * w + x];
        var seen = new bool[w * h];
        var stack = new Stack<(int, int)>();
        stack.Push((x, y));
        while (stack.Count > 0)
        {
            var (px, py) = stack.Pop();
            if (px < 0 || py < 0 || px >= w || py >= h || seen[py * w + px] || !cells[py * w + px].Equals(target)) continue;
            seen[py * w + px] = true;
            result.Add((px, py));
            stack.Push((px + 1, py));
            stack.Push((px - 1, py));
            stack.Push((px, py + 1));
            stack.Push((px, py - 1));
        }
        return result;
    }
}
