using System.Runtime.InteropServices;
using Avalonia;
using Avalonia.Media.Imaging;
using Avalonia.Platform;
using SkiaSharp;
using Svg.Skia;

namespace Nova68.Editor.Project;

/// <summary>SVG drawings (the manual's figures, for one) as bitmaps: drawn by Svg.Skia on white,
/// at twice their size so that they stay sharp on a high-resolution screen.</summary>
public static class SvgPicture
{
    /// <summary>How many times its own size a drawing is drawn: its bitmap has this many pixels a unit.</summary>
    public const int Scale = 2;

    public static bool IsSvg(string path) => Path.GetExtension(path).Equals(".svg", StringComparison.OrdinalIgnoreCase);

    /// <summary>The drawing at <paramref name="scale"/> times its own size, on white; null if it cannot be read.</summary>
    public static SKBitmap? Render(string path, float scale = Scale)
    {
        using var svg = new SKSvg();
        SKPicture? picture;
        try
        {
            picture = svg.Load(path);
        }
        catch (Exception e) when (e is System.Xml.XmlException or IOException or UnauthorizedAccessException or FormatException
                                      or ArgumentException or InvalidOperationException)
        {
            return null;                                        // not a drawing it can read
        }
        if (picture is null) return null;
        var bounds = picture.CullRect;
        int w = (int)Math.Ceiling(bounds.Width * scale), h = (int)Math.Ceiling(bounds.Height * scale);
        if (w < 1 || h < 1 || w > 8192 || h > 8192) return null;
        var bitmap = new SKBitmap(new SKImageInfo(w, h, SKColorType.Bgra8888, SKAlphaType.Premul));
        using var canvas = new SKCanvas(bitmap);
        canvas.Clear(SKColors.White);
        canvas.Scale(scale);
        canvas.Translate(-bounds.Left, -bounds.Top);
        canvas.DrawPicture(picture);
        return bitmap;
    }

    /// <summary>The drawing as a bitmap of <see cref="Scale"/> times its size: show it at its size
    /// (the pixels ÷ Scale). Its DPI stays 96, as Avalonia draws a bitmap of another DPI wrongly.</summary>
    public static Bitmap? Load(string path)
    {
        using var drawn = Render(path);
        if (drawn is null) return null;
        var result = new WriteableBitmap(new PixelSize(drawn.Width, drawn.Height), new Vector(96, 96),
            PixelFormat.Bgra8888, AlphaFormat.Premul);
        using var fb = result.Lock();
        var row = new byte[drawn.Width * 4];
        for (var y = 0; y < drawn.Height; y++)
        {
            Marshal.Copy(drawn.GetPixels() + y * drawn.RowBytes, row, 0, row.Length);
            Marshal.Copy(row, 0, fb.Address + y * fb.RowBytes, row.Length);
        }
        return result;
    }
}
