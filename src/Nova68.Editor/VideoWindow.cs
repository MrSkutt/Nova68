using System.Buffers.Binary;
using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Shapes;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Editor;

/// <summary>
/// The sprite and palette view: the 256 colours and every sprite that is on, with its
/// image drawn in the current palette. It follows the machine live while it runs.
/// </summary>
public sealed class VideoWindow : Window
{
    private const int Swatch = 18;

    private readonly Canvas _palette = new() { Width = 16 * Swatch, Height = 16 * Swatch };
    private readonly Border[] _swatches = new Border[256];
    private readonly TextBlock _paletteInfo = new() { FontSize = 12, Margin = new Thickness(0, 6, 0, 0) };
    private readonly TextBlock _summary = new() { FontSize = 12, Margin = new Thickness(0, 0, 0, 6) };
    private readonly WrapPanel _cards = new() { Orientation = Orientation.Horizontal };
    private readonly CheckBox _onlyOn = new() { Content = "Only sprites that are on", IsChecked = true, FontSize = 12 };
    private readonly Dictionary<int, SpriteCard> _cardsByIndex = [];
    private readonly List<TextBlock> _headings = [];
    private VideoState? _last;

    public VideoWindow()
    {
        MacMenus.UseClose(this);                        // (the Mac's menu bar: File → Close)
        Title = "Sprites and Palette – Nova 68";
        Width = 900;
        Height = 640;

        for (var i = 0; i < 256; i++)
        {
            var index = i;
            var b = new Border { Width = Swatch - 2, Height = Swatch - 2, BorderThickness = new Thickness(1) };
            Canvas.SetLeft(b, i % 16 * Swatch + 1);
            Canvas.SetTop(b, i / 16 * Swatch + 1);
            b.PointerEntered += (_, _) => ShowColour(index);
            _swatches[i] = b;
            _palette.Children.Add(b);
        }
        _onlyOn.IsCheckedChanged += (_, _) => { if (_last is not null) Show(_last); };

        var left = new StackPanel
        {
            Margin = new Thickness(12), Width = 16 * Swatch + 4,
            Children = { Heading("Palette"), Checker(_palette), _paletteInfo },
        };
        var right = new DockPanel { Margin = new Thickness(0, 12, 12, 12) };
        var top = new StackPanel { Children = { Heading("Sprites"), _summary, _onlyOn } };
        DockPanel.SetDock(top, Dock.Top);
        right.Children.Add(top);
        right.Children.Add(new ScrollViewer { Content = _cards, Margin = new Thickness(0, 8, 0, 0) });
        var root = new DockPanel();
        DockPanel.SetDock(left, Dock.Left);
        root.Children.AddRange([left, right]);
        Content = root;

        Palette.Changed += ApplyTheme;
        Closed += (_, _) => Palette.Changed -= ApplyTheme;
        ApplyTheme();
        _summary.Text = "Run a program to see its sprites.";
    }

    private TextBlock Heading(string text)
    {
        var h = new TextBlock { Text = text, FontSize = 13, FontWeight = FontWeight.SemiBold, Margin = new Thickness(0, 0, 0, 6) };
        _headings.Add(h);
        return h;
    }

    /// <summary>A checkerboard behind, so that transparent colours show as such.</summary>
    private static Control Checker(Control content) => new Border
    {
        Background = CheckerBrush(),
        Width = content.Width, Height = content.Height,
        HorizontalAlignment = HorizontalAlignment.Left,
        Child = content,
    };

    private static IBrush CheckerBrush() => new VisualBrush
    {
        TileMode = TileMode.Tile,
        SourceRect = new RelativeRect(0, 0, 8, 8, RelativeUnit.Absolute),
        DestinationRect = new RelativeRect(0, 0, 8, 8, RelativeUnit.Absolute),
        Visual = new Canvas
        {
            Width = 8, Height = 8, Background = new SolidColorBrush(Color.Parse("#9A9A9A")),
            Children =
            {
                new Rectangle { Width = 4, Height = 4, Fill = new SolidColorBrush(Color.Parse("#6A6A6A")) },
                Positioned(new Rectangle { Width = 4, Height = 4, Fill = new SolidColorBrush(Color.Parse("#6A6A6A")) }, 4, 4),
            },
        },
    };

    private static Control Positioned(Control c, double x, double y)
    {
        Canvas.SetLeft(c, x);
        Canvas.SetTop(c, y);
        return c;
    }

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        foreach (var h in _headings) h.Foreground = Palette.Brush(Palette.PanelText);
        _summary.Foreground = _paletteInfo.Foreground = Palette.Brush(Palette.PanelDim);
        foreach (var c in _cardsByIndex.Values) c.ApplyTheme();
    }

    private uint[] _colours = new uint[256];

    private void ShowColour(int i)
    {
        var c = _colours[i];
        _paletteInfo.Text = $"Colour {i} (${i:X2}): ${c:X8}  alpha {c >> 24}, red {(c >> 16) & 255}, green {(c >> 8) & 255}, blue {c & 255}";
    }

    public void Show(VideoState v)
    {
        _last = v;
        var pal = Convert.FromHexString(v.Palette);
        for (var i = 0; i < 256; i++)
        {
            var c = BinaryPrimitives.ReadUInt32BigEndian(pal.AsSpan(i * 4));
            _colours[i] = c;
            _swatches[i].Background = new SolidColorBrush(Color.FromUInt32(c));
            _swatches[i].BorderBrush = new SolidColorBrush(Color.FromArgb(60, 0, 0, 0));
        }

        var regs = Convert.FromHexString(v.Sprites);
        var images = v.Images.ToDictionary(kv => kv.Key, kv => Convert.FromHexString(kv.Value));
        var shown = new HashSet<int>();
        var on = 0;
        for (var n = 0; n < Video.Sprites; n++)
        {
            var s = SpriteInfo.Read(regs, n);
            if (s.On) on++;
            if (!s.On && _onlyOn.IsChecked == true) continue;
            shown.Add(n);
            if (!_cardsByIndex.TryGetValue(n, out var card))
                _cardsByIndex[n] = card = new SpriteCard(n);
            card.Update(s, images.GetValueOrDefault(s.ImageKey), _colours, v.Backdrop);
        }
        foreach (var n in _cardsByIndex.Keys.Where(k => !shown.Contains(k)).ToList())
            _cardsByIndex.Remove(n);

        // Keep the cards in sprite order without rebuilding them each time
        var ordered = _cardsByIndex.OrderBy(kv => kv.Key).Select(kv => (Control)kv.Value).ToList();
        if (!_cards.Children.SequenceEqual(ordered))
        {
            _cards.Children.Clear();
            _cards.Children.AddRange(ordered);
        }
        _summary.Text = $"Frame {v.Frame} · mode {v.Mode} · {on} of {Video.Sprites} sprites on · backdrop ${v.Backdrop & 0xFFFFFF:X6}";
    }
}

/// <summary>One sprite's registers.</summary>
public readonly record struct SpriteInfo(
    bool On, bool FlipX, bool FlipY, int Priority, int Alpha, double X, double Y, uint Image, int W, int H,
    double ScaleX, double ScaleY, double Angle)
{
    public string ImageKey => $"{Image:X}:{W}:{H}";

    public static SpriteInfo Read(byte[] regs, int n)
    {
        var at = n * (int)Video.SpriteStride;
        uint W16(uint o) => BinaryPrimitives.ReadUInt16BigEndian(regs.AsSpan(at + (int)o));
        uint L(uint o) => BinaryPrimitives.ReadUInt32BigEndian(regs.AsSpan(at + (int)o));
        static double Fix(uint v) => (int)v / 65536.0;
        var ctrl = W16(Video.SCtrl);
        var sx = L(Video.SScaleX);
        var sy = L(Video.SScaleY);
        return new SpriteInfo(
            (ctrl & Video.SpriteOn) != 0, (ctrl & Video.SpriteFlipX) != 0, (ctrl & Video.SpriteFlipY) != 0,
            (int)(ctrl >> 4) & 3, (int)W16(Video.SAlpha) & 255,
            Fix(L(Video.SX)), Fix(L(Video.SY)), L(Video.SImage),
            (int)Math.Clamp(W16(Video.SWidth), 1, Video.MaxSpriteSize), (int)Math.Clamp(W16(Video.SHeight), 1, Video.MaxSpriteSize),
            sx == 0 ? 1 : Fix(sx), sy == 0 ? 1 : Fix(sy), W16(Video.SAngle) * 360.0 / 65536);
    }
}

/// <summary>A sprite's picture and registers.</summary>
public sealed class SpriteCard : Border
{
    private readonly int _index;
    private readonly Image _image = new() { Width = 64, Height = 64, Stretch = Stretch.Uniform };
    private readonly Border _picture;
    private readonly TextBlock _text = new() { FontSize = 11, Margin = new Thickness(8, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
    private WriteableBitmap? _bitmap;

    public SpriteCard(int index)
    {
        _index = index;
        Width = 270;
        Margin = new Thickness(0, 0, 8, 8);
        Padding = new Thickness(6);
        CornerRadius = new CornerRadius(4);
        BorderThickness = new Thickness(1);
        RenderOptions.SetBitmapInterpolationMode(_image, BitmapInterpolationMode.None);
        _picture = new Border
        {
            Width = 64, Height = 64, VerticalAlignment = VerticalAlignment.Top,
            Child = _image,
        };
        Child = new StackPanel { Orientation = Orientation.Horizontal, Children = { _picture, _text } };
        ApplyTheme();
    }

    public void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Mix(Palette.Panel, Palette.PanelText, 0.06));
        BorderBrush = Palette.Brush(Palette.Border);
        _text.Foreground = Palette.Brush(Palette.PanelText);
        _text.FontFamily = Palette.Mono;
    }

    /// <param name="backdrop">The screen's backdrop colour ($00RRGGBB): the picture is drawn on it, as on the screen.</param>
    public void Update(SpriteInfo s, byte[]? pixels, uint[] colours, uint backdrop)
    {
        _picture.Background = new SolidColorBrush(Color.FromUInt32(0xFF000000 | backdrop));
        var inv = CultureInfo.InvariantCulture;
        var flags = (s.FlipX ? " flipX" : "") + (s.FlipY ? " flipY" : "");
        _text.Text =
            $"#{_index}{(s.On ? "" : "  (off)")}\n" +
            $"x {s.X.ToString("F1", inv)}  y {s.Y.ToString("F1", inv)}\n" +
            $"{s.W}×{s.H}  prio {s.Priority}  alpha {s.Alpha}\n" +
            $"scale {s.ScaleX.ToString("0.##", inv)}×{s.ScaleY.ToString("0.##", inv)}  {s.Angle.ToString("0.#", inv)}°{flags}\n" +
            $"image ${s.Image:X8}";
        Opacity = s.On ? 1 : 0.5;

        if (pixels is null)
        {
            _image.Source = null;
            return;
        }
        if (_bitmap is null || _bitmap.PixelSize.Width != s.W || _bitmap.PixelSize.Height != s.H)
            _bitmap = new WriteableBitmap(new PixelSize(s.W, s.H), new Vector(96, 96), PixelFormat.Bgra8888, AlphaFormat.Unpremul);
        using (var fb = _bitmap.Lock())
        {
            unsafe
            {
                var dst = (uint*)fb.Address;
                for (var y = 0; y < s.H; y++)
                    for (var x = 0; x < s.W; x++)
                    {
                        var i = y * s.W + x;
                        var index = i < pixels.Length ? pixels[i] : 0;
                        // Colour 0 is transparent in sprites
                        dst[y * fb.RowBytes / 4 + x] = index == 0 ? 0 : colours[index];
                    }
            }
        }
        // The same bitmap object: set the source again so that the image is redrawn
        _image.Source = null;
        _image.Source = _bitmap;
        _image.Width = s.W <= 32 ? s.W * 2 : s.W;
        _image.Height = s.H <= 32 ? s.H * 2 : s.H;
    }
}
