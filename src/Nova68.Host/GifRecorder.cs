using System.Collections.Concurrent;
using System.Runtime.InteropServices;

namespace Nova68.Host;

/// <summary>
/// Records the machine as an animated GIF: every other frame (30 pictures a second, as close as a
/// GIF's hundredths come), the machine's own pixels without the tube or a monitor, made larger by
/// whole times to the GIF's size. The pictures are packed on a thread of their own, in order.
/// </summary>
public sealed class GifRecorder : IRecording
{
    /// <summary>A picture every this many frames.</summary>
    public const int Every = 2;

    private readonly string _path;
    private readonly GifWriter _gif;
    private readonly BlockingCollection<(uint[] Pixels, int W, int H)> _queue = new(boundedCapacity: 60);
    private readonly Task _worker;
    private readonly PictureComposer _composer = new();
    private int _frames;
    private volatile string? _error;

    public GifRecorder(string path, int width, int height)
    {
        _path = path;
        _gif = new GifWriter(File.Create(path), width, height);
        _worker = Task.Factory.StartNew(Work, TaskCreationOptions.LongRunning);
    }

    public string Label => "GIF";
    public TimeSpan Length => TimeSpan.FromSeconds(_frames / 60.0);
    public string? Error => _error;
    public int Pictures => _gif.Pictures;

    public void Add(uint[] pixels, int width, int height, ReadOnlySpan<float> sound, CrtFilter.Look? look, MonitorFrame? frame)
    {
        if (_frames++ % Every != 0 || _error is not null) return;
        _queue.Add((pixels.AsSpan(0, width * height).ToArray(), width, height));
    }

    private void Work()
    {
        foreach (var (pixels, w, h) in _queue.GetConsumingEnumerable())
        {
            if (_error is not null) continue;
            try
            {
                if (w == _gif.Width && h == _gif.Height) _gif.Add(pixels, Every / 60.0);
                else
                {
                    var shown = _composer.Compose(pixels, w, h, null, null, _gif.Width, _gif.Height);
                    _gif.Add(MemoryMarshal.Cast<byte, uint>(shown.GetPixelSpan()), Every / 60.0);
                }
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                _error = e.Message;
            }
        }
    }

    public async Task<string> StopAsync(bool convert = true)
    {
        _queue.CompleteAdding();
        await _worker;
        try { _gif.Dispose(); }
        catch (IOException e) { _error ??= e.Message; }
        _composer.Dispose();
        if (_gif.Pictures == 0) File.Delete(_path);
        return _path;
    }
}
