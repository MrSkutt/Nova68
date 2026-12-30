using System.Collections.Concurrent;
using System.Diagnostics;

namespace Nova68.Host;

/// <summary>A recording that runs: a movie (<see cref="Recorder"/>) or a GIF (<see cref="GifRecorder"/>).</summary>
public interface IRecording
{
    /// <summary>A frame the machine ran: its picture, its sound, and how the window shows it.</summary>
    void Add(uint[] pixels, int width, int height, ReadOnlySpan<float> sound, CrtFilter.Look? look, MonitorFrame? frame);

    /// <summary>The time recorded.</summary>
    TimeSpan Length { get; }

    /// <summary>Why it could not be written (a full disk, say), or null.</summary>
    string? Error { get; }

    /// <summary>Why it takes no more (what it has is whole, and saved when it is stopped), or null.</summary>
    string? Ended => null;

    /// <summary>What the title shows while it runs.</summary>
    string Label { get; }

    /// <summary>Ends it and finishes the file; returns the file to show.</summary>
    Task<string> StopAsync(bool convert = true);
}

/// <summary>
/// Records the machine: every frame it runs, as the window shows it, and its sound. The pictures
/// are drawn and made into JPEGs on the other cores and written in order into a QuickTime movie, so
/// the recording keeps every frame even if the computer falls behind (the machine then waits).
/// When it stops, the movie is made into an MP4 if the computer can (ffmpeg, or a Mac's avconvert).
/// </summary>
public sealed class Recorder : IRecording
{
    public const int Fps = 60;

    /// <summary>What a recording leaves free on the disk, besides room for the MP4 made of it: a film is some 400 MB a
    /// minute until then, and one left running would fill it.</summary>
    public const long LeastFree = 1L << 30;
    private const string DiskFull = "the disk is nearly full";

    private readonly MovieWriter _movie;
    private readonly string _path;
    private readonly int _width, _height;
    private readonly SemaphoreSlim _room;
    private readonly BlockingCollection<(Task<byte[]> Picture, float[] Sound)> _queue = new();
    private readonly ConcurrentBag<PictureComposer> _composers = [];
    private readonly Task _writer;
    private int _added;
    private volatile string? _error, _ended;
    private readonly Func<long> _free;

    /// <param name="path">The movie (.mov); the MP4 is made beside it.</param>
    /// <param name="free">What is free on its disk, in bytes (null: asked of the computer).</param>
    /// <exception cref="IOException">The disk is nearly full.</exception>
    public Recorder(string path, int width, int height, int sampleRate, Func<long>? free = null)
    {
        _free = free ?? (() => FreeOn(path));
        if (_free() < LeastFree) throw new IOException(DiskFull);
        _path = path;
        (_width, _height) = (width, height);
        _movie = new MovieWriter(path, width, height, Fps, sampleRate);
        _room = new SemaphoreSlim(Math.Max(4, Environment.ProcessorCount * 2));
        _writer = Task.Factory.StartNew(Write, TaskCreationOptions.LongRunning);
    }

    public string Label => "REC";

    public int Width => _width;
    public int Height => _height;

    /// <summary>The time recorded.</summary>
    public TimeSpan Length => TimeSpan.FromSeconds(_added / (double)Fps);

    /// <summary>Why the movie could not be written (a full disk, say), or null.</summary>
    public string? Error => _error;

    public string? Ended => _ended;

    /// <summary>The frames in the movie so far.</summary>
    public int Written => _movie.Frames;

    private static long FreeOn(string path)
    {
        try
        {
            var folder = Path.GetDirectoryName(Path.GetFullPath(path))!;
            return new DriveInfo(OperatingSystem.IsWindows() ? Path.GetPathRoot(folder)! : folder).AvailableFreeSpace;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException) { return long.MaxValue; }
    }

    /// <summary>A frame: its picture (copied) as shown with the look and the monitor, and its sound.</summary>
    public void Add(uint[] pixels, int width, int height, ReadOnlySpan<float> sound, CrtFilter.Look? look, MonitorFrame? frame)
    {
        _room.Wait();
        var copy = pixels.AsSpan(0, width * height).ToArray();
        var picture = Task.Run(() =>
        {
            if (!_composers.TryTake(out var composer)) composer = new PictureComposer();
            try { return PictureComposer.Jpeg(composer.Compose(copy, width, height, look, frame, _width, _height)); }
            finally { _composers.Add(composer); }
        });
        _queue.Add((picture, sound.ToArray()));
        _added++;
    }

    private void Write()
    {
        foreach (var (picture, sound) in _queue.GetConsumingEnumerable())
        {
            try
            {
                var jpeg = picture.Result;              // (also when it is not kept: what made it is not in use when StopAsync lets it go)
                if (_error is not null || _ended is not null) continue;
                // (looked at once a second)
                if (_movie.Frames % Fps == Fps - 1 && _free() < LeastFree + _movie.Length / 5) _ended = DiskFull;
                _movie.Add(jpeg, sound);
            }
            catch (Exception e)
            {
                if (_ended is null) _error ??= (e as AggregateException)?.InnerException?.Message ?? e.Message;
            }
            finally { _room.Release(); }
        }
    }

    /// <summary>Ends the recording: the movie, and the MP4 made from it if possible (and asked for). Returns the file to show.</summary>
    public async Task<string> StopAsync(bool convert = true)
    {
        _queue.CompleteAdding();
        await _writer;
        try { _movie.Dispose(); }
        catch (IOException e) { _error ??= e.Message; }
        while (_composers.TryTake(out var composer)) composer.Dispose();
        if (_movie.Frames == 0)
        {
            File.Delete(_path);
            return _path;
        }
        var mp4 = Path.ChangeExtension(_path, ".mp4");
        if (convert && await ConvertAsync(_path, mp4))
        {
            File.Delete(_path);
            return mp4;
        }
        return _path;
    }

    /// <summary>The movie as an MP4 (H.264 and AAC), with ffmpeg if it is there, else a Mac's own avconvert.</summary>
    public static async Task<bool> ConvertAsync(string movie, string mp4)
    {
        string? tool = null;
        string[] args = [];
        if (FindOnPath(OperatingSystem.IsWindows() ? "ffmpeg.exe" : "ffmpeg") is { } ffmpeg)
            (tool, args) = (ffmpeg, ["-y", "-loglevel", "error", "-i", movie, "-c:v", "libx264", "-crf", "16", "-preset", "slow",
                "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", mp4]);
        else if (OperatingSystem.IsMacOS() && File.Exists("/usr/bin/avconvert"))
            (tool, args) = ("/usr/bin/avconvert", ["--source", movie, "--output", mp4, "--preset", "PresetHighestQuality", "--replace"]);
        if (tool is null) return false;
        try
        {
            var start = new ProcessStartInfo(tool) { RedirectStandardOutput = true, RedirectStandardError = true };
            foreach (var a in args) start.ArgumentList.Add(a);
            using var process = Process.Start(start)!;
            var output = process.StandardOutput.ReadToEndAsync();
            var errors = process.StandardError.ReadToEndAsync();
            await process.WaitForExitAsync();
            await Task.WhenAll(output, errors);
            if (process.ExitCode == 0 && File.Exists(mp4) && new FileInfo(mp4).Length > 0) return true;
            Console.Error.WriteLine($"Could not make the MP4: {errors.Result.Trim()}");
        }
        catch (Exception e) when (e is System.ComponentModel.Win32Exception or IOException)
        {
            Console.Error.WriteLine($"Could not make the MP4: {e.Message}");
        }
        try { File.Delete(mp4); } catch (IOException) { }
        return false;
    }

    private static string? FindOnPath(string name) =>
        (Environment.GetEnvironmentVariable("PATH") ?? "").Split(Path.PathSeparator, StringSplitOptions.RemoveEmptyEntries)
            .Concat(OperatingSystem.IsMacOS() ? ["/opt/homebrew/bin", "/usr/local/bin"] : [])
            .Select(dir => Path.Combine(dir, name)).FirstOrDefault(File.Exists);
}
