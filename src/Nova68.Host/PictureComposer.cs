using SkiaSharp;

namespace Nova68.Host;

/// <summary>
/// The picture as the window shows it, drawn into a picture of its own for a screenshot or a
/// recording: the machine's pixels made larger, through the picture tube look if one is on, in the
/// monitor's glass if there is one. Keeps the tube's tables and the monitor's layers between
/// pictures, so one is used by one thread at a time.
/// </summary>
public sealed class PictureComposer : IDisposable
{
    private readonly CrtFilter _crt = new();
    private MonitorFrame.Layers? _layers;
    private (MonitorFrame Frame, int W, int H, double Aspect)? _layersFor;
    private SKBitmap? _canvas;

    /// <summary>
    /// The size to save a picture of <paramref name="width"/> × <paramref name="height"/> at: whole times
    /// larger, to about <paramref name="rows"/> rows; in a monitor, a 16:9 picture of that many rows.
    /// </summary>
    public static (int W, int H) SizeFor(int width, int height, bool framed, int rows = 720)
    {
        if (framed) return ((rows * 16 / 9 + 1) & ~1, rows);
        var s = Math.Max(1, (int)Math.Round(rows / (double)height));
        return (width * s, height * s);
    }

    /// <summary>
    /// The picture (ARGB, a line = <paramref name="width"/>) drawn as shown into <paramref name="outW"/> ×
    /// <paramref name="outH"/>. The bitmap is the composer's own, until the next call.
    /// </summary>
    public unsafe SKBitmap Compose(uint[] pixels, int width, int height, CrtFilter.Look? look, MonitorFrame? frame, int outW, int outH)
    {
        if (_canvas is null || _canvas.Width != outW || _canvas.Height != outH)
        {
            _canvas?.Dispose();
            _canvas = new SKBitmap(new SKImageInfo(outW, outH, SKColorType.Bgra8888, SKAlphaType.Premul));
        }
        using var canvas = new SKCanvas(_canvas);
        canvas.Clear(SKColors.Black);

        // where the picture goes: the glass, or as large as it fits (whole times for sharp pixels)
        SKRect rect;
        if (frame is not null)
        {
            var layers = Layers(frame, outW, outH, width / (double)height);
            canvas.DrawBitmap(layers.Under, 0, 0);
            rect = layers.Glass;
        }
        else
        {
            var fit = Math.Min(outW / (double)width, outH / (double)height);
            if (look is null && fit >= 1) fit = Math.Floor(fit);
            float w = (float)(width * fit), h = (float)(height * fit);
            rect = SKRect.Create((outW - w) / 2, (outH - h) / 2, w, h);
        }

        // the picture: through the tube, or its pixels made sharply larger by whole times first
        uint[] source = pixels;
        int sw = width, sh = height;
        if (look is not null)
        {
            var scale = CrtFilter.ScaleFor(height, (int)rect.Height);
            source = _crt.Apply(pixels, width, height, scale, look);
            (sw, sh) = (width * scale, height * scale);
        }
        else if (Math.Abs(rect.Height - height * MathF.Round(rect.Height / height)) > 0.01f)
        {
            var times = (int)Math.Ceiling(rect.Height / height);
            source = Enlarge(pixels, width, height, times);
            (sw, sh) = (width * times, height * times);
        }
        var sharp = look is null && Math.Abs(rect.Height - sh * MathF.Round(rect.Height / sh)) < 0.01f;
        fixed (uint* p = source)
        {
            using var image = SKImage.FromPixels(new SKImageInfo(sw, sh, SKColorType.Bgra8888, SKAlphaType.Opaque), (IntPtr)p, sw * 4);
            var sampling = sharp ? new SKSamplingOptions(SKFilterMode.Nearest) : new SKSamplingOptions(SKCubicResampler.Mitchell);
            canvas.DrawImage(image, SKRect.Create(sw, sh), rect, sampling);
        }

        if (frame is not null) canvas.DrawBitmap(_layers!.Over, 0, 0);
        canvas.Flush();
        return _canvas;
    }

    private MonitorFrame.Layers Layers(MonitorFrame frame, int w, int h, double aspect)
    {
        if (_layers is null || _layersFor is not { } f || f.Frame != frame || f.W != w || f.H != h || Math.Abs(f.Aspect - aspect) > 1e-6)
        {
            _layers?.Dispose();
            _layers = frame.Render(w, h, aspect);
            _layersFor = (frame, w, h, aspect);
        }
        return _layers;
    }

    private static uint[] Enlarge(uint[] pixels, int width, int height, int times)
    {
        var w = width * times;
        var o = new uint[w * height * times];
        for (var y = 0; y < height; y++)
        {
            var row = y * times * w;
            for (var x = 0; x < width; x++)
                o.AsSpan(row + x * times, times).Fill(pixels[y * width + x]);
            for (var k = 1; k < times; k++)
                o.AsSpan(row, w).CopyTo(o.AsSpan(row + k * w, w));
        }
        return o;
    }

    /// <summary>A PNG of the picture.</summary>
    public static byte[] Png(SKBitmap bitmap)
    {
        using var data = bitmap.Encode(SKEncodedImageFormat.Png, 100);
        return data.ToArray();
    }

    /// <summary>A JPEG of the picture, its colours at full resolution (pixel art blurs at half).</summary>
    public static byte[] Jpeg(SKBitmap bitmap, int quality = 92)
    {
        using var pixmap = bitmap.PeekPixels();
        using var data = pixmap.Encode(new SKJpegEncoderOptions(quality, SKJpegEncoderDownsample.Downsample444, SKJpegEncoderAlphaOption.Ignore));
        return data.ToArray();
    }

    public void Dispose()
    {
        _layers?.Dispose();
        _canvas?.Dispose();
    }
}
