using System.Text.Json.Nodes;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Platform;
using Avalonia.Platform.Storage;

namespace Nova68.Editor.Project;

/// <summary>
/// A look at a file without opening it as text: a picture, a Markdown document drawn, a PDF's
/// first page, a sound's wave, a program's sizes, a map's size, or the bytes of anything
/// else. One window, showing the file last chosen; buttons lead on to the right editor.
/// </summary>
public sealed class PreviewWindow : Window
{
    private readonly TextBlock _name = new() { FontSize = 15, FontWeight = FontWeight.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis };
    private readonly TextBlock _info = new() { FontSize = 12, TextWrapping = TextWrapping.Wrap };
    private readonly StackPanel _buttons = new() { Orientation = Orientation.Horizontal, Spacing = 6 };
    private readonly ContentControl _body = new();
    private readonly Border _head;
    private string? _path;

    /// <summary>Opens a file in the editor as text.</summary>
    public event Action<string>? EditText;
    public event Action<string>? EditPicture;
    public event Action<string>? EditMap;
    public event Action<string>? RunProgram;

    public PreviewWindow()
    {
        MacMenus.UseClose(this);                        // (the Mac's menu bar: File → Close)
        Title = "Preview – Nova 68";
        Width = 900;
        Height = 720;
        var head = new DockPanel { Margin = new Thickness(14, 10) };
        DockPanel.SetDock(_buttons, Dock.Right);
        head.Children.AddRange([_buttons, new StackPanel { Spacing = 2, Children = { _name, _info } }]);
        _head = new Border { Child = head, BorderThickness = new Thickness(0, 0, 0, 1) };
        var root = new DockPanel();
        DockPanel.SetDock(_head, Dock.Top);
        root.Children.AddRange([_head, _body]);
        Content = root;
        Palette.Changed += ApplyTheme;
        Closed += (_, _) => { Palette.Changed -= ApplyTheme; _playing?.Stop(); };
        KeyDown += (_, e) =>
        {
            if (_image is null || _body.Content is not ScrollViewer) return;
            if (e.Key is Avalonia.Input.Key.OemPlus or Avalonia.Input.Key.Add) Zoom(1.25);
            else if (e.Key is Avalonia.Input.Key.OemMinus or Avalonia.Input.Key.Subtract) Zoom(0.8);
            else if (e.Key is Avalonia.Input.Key.D0) FitPicture();
            else return;
            e.Handled = true;
        };
        ApplyTheme();
    }

    /// <summary>Shows a file.</summary>
    public void Show(string path)
    {
        _path = path;
        _image = null;
        _playing?.Stop();
        _name.Text = System.IO.Path.GetFileName(path);
        Title = $"{System.IO.Path.GetFileName(path)} – Preview – Nova 68";
        _buttons.Children.Clear();
        byte[] data;
        try
        {
            data = File.ReadAllBytes(path);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Say($"Cannot read it: {e.Message}");
            _body.Content = null;
            return;
        }
        var size = $"{data.Length:N0} bytes";
        var ext = System.IO.Path.GetExtension(path).ToLowerInvariant();
        try
        {
            if (FileKinds.IsPicture(path)) ShowPicture(path, size);
            else if (FileKinds.IsMarkdown(path)) ShowMarkdown(path, data, size);
            else if (ext == ".pdf") _ = ShowPdf(path, size);
            else if (ext == ".wav" && WavInfo.Read(data) is { } wav) ShowWave(wav, size);
            else if (ext == ".n68" && ProgramInfo.Read(data) is { } prg) ShowProgram(path, prg, size);
            else if (ext == ".amosmap") ShowMap(path, data, size);
            else if (Nova68.Core.TiledMap.IsTiled(path)) ShowTiled(path, size);
            else if (ext == ".n68i" && Nova68.Core.N68Image.IsN68Image(data)) ShowN68i(path, data, size);
            else if (Nova68.Core.AsepriteFile.IsAseprite(data) || ext == ".json" && Nova68.Core.AsepriteFile.IsSheet(data)) ShowAseprite(path, data, size);
            else if (Nova68.Core.OldPictures.Known(path)) ShowOldPicture(path, data, size);
            else ShowBytes(path, data, size);
        }
        catch (Exception e) when (e is IOException or ArgumentException or NotSupportedException or InvalidOperationException
            or System.Text.Json.JsonException or NullReferenceException or FormatException)
        {
            Say($"{size}. It cannot be shown: {e.Message}");
            ShowBytes(path, data, size);
        }
        AddButton("Open with the System", () => _ = TopLevel.GetTopLevel(this)!.Launcher.LaunchFileInfoAsync(new FileInfo(path)));
    }

    private Image? _image;
    private double _zoom = 1;
    private int _density = 1;       // pixels of the bitmap per unit of the picture (an SVG is drawn at twice its size)

    /// <summary>A .n68i: its frames side by side, and its format.</summary>
    private void ShowN68i(string path, byte[] data, string size)
    {
        var img = Nova68.Core.N68Image.Read(data);
        int w = img.Width * img.Frames.Length, h = img.Height;
        var bitmap = new WriteableBitmap(new PixelSize(w, h), new Vector(96, 96), PixelFormat.Bgra8888, AlphaFormat.Unpremul);
        using (var fb = bitmap.Lock())
        {
            unsafe
            {
                var dst = (uint*)fb.Address;
                for (var f = 0; f < img.Frames.Length; f++)
                {
                    var px = img.ToArgb(f);
                    for (var y = 0; y < h; y++)
                        for (var x = 0; x < img.Width; x++) dst[y * fb.RowBytes / 4 + f * img.Width + x] = px[y * img.Width + x];
                }
            }
        }
        ShowPicture(path, size, bitmap);
        var palette = img.Palette.Length > 0 ? $", {img.Palette.Length} colours from colour {img.First}" : "";
        Say($"A Nova 68 picture: {img.Frames.Length} frame{(img.Frames.Length == 1 ? "" : "s")} of {img.Width} × {img.Height}, " +
            $"{Nova68.Core.N68Image.FormatName(img.Format)}{(img.Format == Nova68.Core.N68Image.Bitplanes ? $" ({img.Planes})" : "")}{palette}, {size}.");
    }

    private Avalonia.Threading.DispatcherTimer? _playing;

    /// <summary>An Aseprite picture or a sprite sheet's JSON: its frames side by side, and its tags played as SPRITE ANIM plays them.</summary>
    private void ShowAseprite(string path, byte[] data, string size)
    {
        Nova68.Core.AsepriteFile ase;
        try
        {
            ase = Nova68.Core.AsepriteFile.IsAseprite(data) ? Nova68.Core.AsepriteFile.Read(data)
                : Nova68.Core.AsepriteFile.ReadSheet(path, b => Nova68.Basic.Png.Decode(b) is var p ? (p.Width, p.Height, p.Pixels) : default);
        }
        catch (InvalidDataException e) { throw new FormatException(e.Message, e); }
        WriteableBitmap Frames(IReadOnlyList<int> which)
        {
            var bitmap = new WriteableBitmap(new PixelSize(ase.Width * which.Count, ase.Height), new Vector(96, 96), PixelFormat.Bgra8888, AlphaFormat.Unpremul);
            using var fb = bitmap.Lock();
            unsafe
            {
                var dst = (uint*)fb.Address;
                for (var i = 0; i < which.Count; i++)
                {
                    var px = ase.Frames[which[i]].Pixels;
                    for (var y = 0; y < ase.Height; y++)
                        for (var x = 0; x < ase.Width; x++) dst[y * fb.RowBytes / 4 + i * ase.Width + x] = px[y * ase.Width + x];
                }
            }
            return bitmap;
        }
        var all = Enumerable.Range(0, ase.Frames.Count).ToList();
        ShowPicture(path, size, Frames(all));
        var kind = System.IO.Path.GetExtension(path).Equals(".json", StringComparison.OrdinalIgnoreCase) ? "A sprite sheet" : "An Aseprite picture";
        var tags = ase.Tags.Count == 0 ? "no tags" : $"the tags {string.Join(", ", ase.Tags.Select(t => $"{t.Name} ({t.From}–{t.To})"))}";
        var info = $"{kind}: {ase.Frames.Count} frame{(ase.Frames.Count == 1 ? "" : "s")} of {ase.Width} × {ase.Height}, {tags}, {size}.";
        Say(info);
        // Each tag played, each frame as long as it is shown (as SPRITE ANIM plays it); All shows the frames again
        var single = new Dictionary<int, WriteableBitmap>();
        foreach (var tag in ase.Tags)
        {
            var anim = Nova68.Basic.ImageSet.AnimOf(ase, tag);
            AddButton($"▶ {tag.Name}", () =>
            {
                _playing?.Stop();
                var step = 0;
                void Next()
                {
                    var (picture, frames) = anim.Steps[step];
                    if (_image is null) return;
                    _image.Source = single.TryGetValue(picture, out var b) ? b : single[picture] = Frames([picture]);
                    SetZoom(_zoom);
                    _playing!.Interval = TimeSpan.FromSeconds(frames / 60.0);
                    step = (step + 1) % anim.Steps.Length;
                }
                _playing = new Avalonia.Threading.DispatcherTimer();
                _playing.Tick += (_, _) => Next();
                Next();
                FitPicture();
                _playing.Start();
                Say($"{info} Playing {tag.Name}: SPRITE ANIM 1, \"{tag.Name}\".");
            });
        }
        if (ase.Tags.Count > 0)
            AddButton("All", () =>
            {
                _playing?.Stop();
                if (_image is null) return;
                _image.Source = Frames(all);
                FitPicture();
                Say(info);
            });
        AddButton("Open in the Sprite Editor", () => EditPicture?.Invoke(path));
    }

    private void ShowPicture(string path, string size, Bitmap? given = null)
    {
        var svg = given is null && SvgPicture.IsSvg(path);
        var bitmap = given ?? (svg ? SvgPicture.Load(path) ?? throw new InvalidOperationException("it is not a drawing Svg.Skia can read")
            : new Bitmap(path));
        _density = svg ? SvgPicture.Scale : 1;
        var w = bitmap.PixelSize.Width / _density;
        var h = bitmap.PixelSize.Height / _density;
        Say(svg ? $"An SVG drawing of {w} × {h}, {size}. Cmd/Ctrl and the wheel, or + and −, zoom."
                : $"A picture of {w} × {h} pixels, {size}. Cmd/Ctrl and the wheel, or + and −, zoom.");
        _image = new Image { Source = bitmap, Stretch = Stretch.Fill };
        var scroll = new ScrollViewer
        {
            HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto,
            Content = new Border { Background = Checker(), Margin = new Thickness(16), HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, Child = _image },
        };
        scroll.AddHandler(PointerWheelChangedEvent, (_, e) =>
        {
            if (!e.KeyModifiers.HasFlag(OperatingSystem.IsMacOS() ? Avalonia.Input.KeyModifiers.Meta : Avalonia.Input.KeyModifiers.Control)) return;
            Zoom(e.Delta.Y > 0 ? 1.25 : 0.8);
            e.Handled = true;
        }, Avalonia.Interactivity.RoutingStrategies.Tunnel);
        _body.Content = scroll;
        FitPicture();
        AddButton("−", () => Zoom(0.8));
        AddButton("+", () => Zoom(1.25));
        AddButton("Fit", FitPicture);
        AddButton("1:1", () => SetZoom(1));
        if (System.IO.Path.GetExtension(path).ToLowerInvariant() is ".png" or ".n68i" || Nova68.Core.OldPictures.Known(path))
            AddButton("Open in the Sprite Editor", () => EditPicture?.Invoke(path));
    }

    // An Atari ST or Amiga picture (DEGAS, NEOchrome, Spectrum 512, IFF), as NovaOS shows it
    private void ShowOldPicture(string path, byte[] data, string size)
    {
        Nova68.Core.OldPicture old;
        try { old = Nova68.Core.OldPictures.Read(data, path); }
        catch (InvalidDataException e) { throw new FormatException(e.Message, e); }
        using var png = new MemoryStream(Nova68.Core.OldPictures.Png(old));
        ShowPicture(path, size, new Bitmap(png));
        Say($"{old.Kind}, {old.Width} × {old.Height} pixels, {size}"
            + (old.Ranges.Any(r => r.Active) ? ", its colours cycling in NovaOS's Paint" : "") + ". Cmd/Ctrl and the wheel, or + and −, zoom.");
    }

    /// <summary>As large as the window holds; small pixel art in whole steps, to stay sharp.</summary>
    private void FitPicture()
    {
        if (_image?.Source is not Bitmap b) return;
        var box = _body.Bounds.Size;
        double boxW = box.Width > 50 ? box.Width - 40 : Width - 40, boxH = box.Height > 50 ? box.Height - 40 : Height - 120;
        var fit = Math.Min(boxW * _density / b.PixelSize.Width, boxH * _density / b.PixelSize.Height);
        SetZoom(fit >= 1 ? Math.Floor(fit) : fit);
    }

    private void Zoom(double factor) => SetZoom(_zoom * factor);

    private void SetZoom(double zoom)
    {
        if (_image?.Source is not Bitmap b) return;
        _zoom = Math.Clamp(zoom, 0.05, 64);
        _image.Width = b.PixelSize.Width * _zoom / _density;     // an SVG has more pixels than its size
        _image.Height = b.PixelSize.Height * _zoom / _density;
        // larger: sharp pixels (pixel art); smaller, or a drawing: smooth
        var pixelArt = _zoom >= 1 && _density == 1;
        RenderOptions.SetBitmapInterpolationMode(_image, pixelArt ? BitmapInterpolationMode.None : BitmapInterpolationMode.HighQuality);
    }

    private void ShowMarkdown(string path, byte[] data, string size)
    {
        var text = System.Text.Encoding.UTF8.GetString(data);
        Say($"Markdown, {size}.");
        var folder = System.IO.Path.GetDirectoryName(path)!;
        _body.Content = new ScrollViewer { Content = Markdown.Render(text, folder, target => OpenLink(folder, target)) };
        AddButton("Edit as Text", () => EditText?.Invoke(path));
    }

    /// <summary>A link in a document: a web page, another file of the project shown here, or the system's.</summary>
    private void OpenLink(string folder, string target)
    {
        var top = TopLevel.GetTopLevel(this)!;
        if (Uri.TryCreate(target, UriKind.Absolute, out var uri) && uri.Scheme is "http" or "https" or "mailto")
        {
            _ = top.Launcher.LaunchUriAsync(uri);
            return;
        }
        var file = System.IO.Path.GetFullPath(System.IO.Path.Combine(folder, Uri.UnescapeDataString(target.Split('#')[0])));
        if (File.Exists(file)) Show(file);
    }

    private async Task ShowPdf(string path, string size)
    {
        Say($"A PDF document, {size}. Its first page:");
        _body.Content = new TextBlock { Text = "Drawing the first page…", Margin = new Thickness(16) };
        var page = await PdfPage.RenderFirstAsync(path);
        if (_path != path) return;
        if (page is null)
        {
            _body.Content = new TextBlock
            {
                Margin = new Thickness(16), TextWrapping = TextWrapping.Wrap,
                Text = "No tool here draws PDF pages (macOS has Quick Look; elsewhere install Poppler's pdftoppm). Open it with the system.",
            };
            return;
        }
        _body.Content = new ScrollViewer { Content = new Image { Source = new Bitmap(page), Stretch = Stretch.Uniform, Margin = new Thickness(16), MaxWidth = 860 } };
    }

    private void ShowWave(WavInfo wav, string size)
    {
        Say($"A sound: {wav.Seconds:0.00} s, {wav.Rate:N0} Hz, {wav.Bits} bits, {(wav.Channels == 1 ? "mono" : $"{wav.Channels} channels")}, {size}.");
        // The wave: for each column the lowest and highest sample in it
        const int w = 860, h = 240;
        var pixels = new uint[w * h];
        Array.Fill(pixels, 0xFF161A22u);
        for (var x = 0; x < w; x++) pixels[h / 2 * w + x] = 0xFF2C3444u;
        var n = wav.Samples.Length;
        for (var x = 0; x < w && n > 0; x++)
        {
            int from = (int)((long)x * n / w), to = Math.Max(from + 1, (int)((long)(x + 1) * n / w));
            float lo = 1, hi = -1;
            for (var i = from; i < to && i < n; i++) { lo = Math.Min(lo, wav.Samples[i]); hi = Math.Max(hi, wav.Samples[i]); }
            int y0 = (int)((1 - hi) * (h - 1) / 2), y1 = (int)((1 - lo) * (h - 1) / 2);
            for (var y = Math.Max(0, y0); y <= Math.Min(h - 1, y1); y++) pixels[y * w + x] = 0xFF7FC8A0u;
        }
        var bitmap = new WriteableBitmap(new PixelSize(w, h), new Vector(96, 96), PixelFormat.Bgra8888, AlphaFormat.Opaque);
        using (var fb = bitmap.Lock())
            System.Runtime.InteropServices.Marshal.Copy((int[])(object)pixels, 0, fb.Address, pixels.Length);
        _body.Content = new Image { Source = bitmap, Width = w, Height = h, Margin = new Thickness(16), HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
    }

    private void ShowProgram(string path, ProgramInfo prg, string size)
    {
        Say($"A Nova 68 program, {size}.");
        _body.Content = new SelectableTextBlock
        {
            Margin = new Thickness(16), FontFamily = Palette.Mono, FontSize = 13,
            Text = $"code (text)   {prg.Text,10:N0} bytes\ndata          {prg.Data,10:N0} bytes\nbss (zeroed)  {prg.Bss,10:N0} bytes\n" +
                   $"symbols       {prg.Symbols,10:N0} bytes\n\nIt loads at $00100000 and needs {prg.Text + prg.Data + prg.Bss:N0} bytes of memory.",
        };
        AddButton("Run", () => RunProgram?.Invoke(path));
    }

    private void ShowMap(string path, byte[] data, string size)
    {
        var json = JsonNode.Parse(data)!.AsObject();
        int w = (int)json["Width"]!, h = (int)json["Height"]!;
        var cells = json["Data"]!.AsArray().Select(n => (int)n!).ToArray();
        var used = cells.Where(c => c >= 0).ToList();
        Say($"A map of {w} × {h} cells, {size}.");
        _body.Content = new SelectableTextBlock
        {
            Margin = new Thickness(16), FontFamily = Palette.Mono, FontSize = 13,
            Text = $"{used.Count:N0} cells with a tile, {used.Distinct().Count()} different tiles (the highest {(used.Count > 0 ? used.Max() : -1)}).\n\nMAP LOAD \"{System.IO.Path.GetFileName(path)}\" reads it.",
        };
        AddButton("Open in the Map Editor", () => EditMap?.Invoke(path));
    }

    private void ShowTiled(string path, string size)
    {
        var name = System.IO.Path.GetFileName(path);
        string text;
        try
        {
            var map = Nova68.Core.TiledMap.Read(path);
            Say($"A Tiled map of {map.Width} × {map.Height} cells of {map.TileWidth} × {map.TileHeight}, {size}.");
            var layers = string.Join("\n", map.Layers.Select(l =>
                $"  {l.Name}: {l.Gids.Count(g => (g & ~Nova68.Core.TiledMap.FlipBits) != 0):N0} tiles{(l.Visible ? "" : " (hidden)")}"));
            var sets = string.Join("\n", map.Tilesets.Select(t =>
                $"  {t.Name}: {t.TileWidth} × {t.TileHeight}, {(t.Image is null ? "a collection of pictures" : System.IO.Path.GetFileName(t.Image) + (File.Exists(t.Image) ? "" : " (not found)"))}"));
            var first = map.Layers.FirstOrDefault()?.Name ?? "";
            var things = map.Things.Count == 0 ? "" : "\n\nIts objects:\n" + string.Join("\n", map.Things.GroupBy(t => t.Layer).Select(g =>
                $"  {g.Key}: {g.Count()}, {string.Join(", ", g.Select(t => t.Name.Length > 0 ? t.Name : t.Type).Where(n => n.Length > 0).Distinct().Take(8))}"))
                + $"\nMAP OBJECTS \"{name}\", \"{(map.Things[0].Name.Length > 0 ? map.Things[0].Name : map.Things[0].Layer)}\", X(), Y(), N reads where they are.";
            text = $"Its tile layers:\n{layers}\n\nIts tilesets:\n{sets}{things}\n\nTILE LOAD \"{name}\" and MAP LOAD \"{name}\" read its first layer's tiles and cells;\nMAP LOAD \"{name}\", \"{first}\" names a layer (TILE LOAD too).";
        }
        catch (Exception e) when (e is IOException or InvalidDataException or System.Xml.XmlException or System.Text.Json.JsonException
            or FormatException or OverflowException or UnauthorizedAccessException)
        {
            Say($"{size}. It cannot be read as a Tiled map: {e.Message}");
            text = "";
        }
        _body.Content = new SelectableTextBlock { Margin = new Thickness(16), FontFamily = Palette.Mono, FontSize = 13, Text = text };
        AddButton("Open in the Map Editor", () => EditMap?.Invoke(path));
        AddButton("Edit as Text", () => EditText?.Invoke(path));
    }

    private void ShowBytes(string path, byte[] data, string size)
    {
        if (HexDump.LooksLikeText(data))
        {
            Say($"Text, {size}.");
            _body.Content = new ScrollViewer { Content = new SelectableTextBlock { Text = System.Text.Encoding.UTF8.GetString(data), FontFamily = Palette.Mono, FontSize = 12.5, Margin = new Thickness(16) } };
            AddButton("Edit as Text", () => EditText?.Invoke(path));
            return;
        }
        Say($"{size}, shown as bytes{(data.Length > 16384 ? " (the first 16 KB)" : "")}.");
        _body.Content = new ScrollViewer
        {
            HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto,
            Content = new SelectableTextBlock { Text = HexDump.Of(data), FontFamily = Palette.Mono, FontSize = 12.5, Margin = new Thickness(16) },
        };
    }

    private void Say(string text) => _info.Text = text;

    private void AddButton(string text, Action click)
    {
        var b = new Button { Content = text, FontSize = 12, Padding = new Thickness(10, 3), VerticalAlignment = VerticalAlignment.Center };
        b.Click += (_, _) => click();
        _buttons.Children.Add(b);
    }

    private static IBrush Checker() => new VisualBrush
    {
        TileMode = TileMode.Tile,
        SourceRect = new RelativeRect(0, 0, 16, 16, RelativeUnit.Absolute),
        DestinationRect = new RelativeRect(0, 0, 16, 16, RelativeUnit.Absolute),
        Visual = new Canvas
        {
            Width = 16, Height = 16, Background = new SolidColorBrush(Color.Parse("#3A3F46")),
            Children =
            {
                new Avalonia.Controls.Shapes.Rectangle { Width = 8, Height = 8, Fill = new SolidColorBrush(Color.Parse("#2C3036")) },
                new Border { Width = 8, Height = 8, Margin = new Thickness(8, 8, 0, 0), Background = new SolidColorBrush(Color.Parse("#2C3036")) },
            },
        },
    };

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        _info.Foreground = Palette.Brush(Palette.PanelDim);
        _head.BorderBrush = Palette.Brush(Palette.Border);
        if (_path is not null && IsVisible) Show(_path);
    }
}
