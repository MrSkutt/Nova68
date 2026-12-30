using System.Buffers.Binary;
using System.Text;
using Nova68.Host;

namespace Nova68.Tests;

public class RecordingTests
{
    // A picture of 4 × 2: red, green, blue, white over four greys
    private static readonly uint[] Tiny =
    [
        0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFFFF,
        0xFF101010, 0xFF404040, 0xFF808080, 0xFFC0C0C0,
    ];

    [Fact]
    public void A_picture_is_saved_larger_by_whole_times()
    {
        Assert.Equal((1280, 720), PictureComposer.SizeFor(640, 360, false));
        Assert.Equal((1280, 720), PictureComposer.SizeFor(320, 180, false));
        Assert.Equal((960, 720), PictureComposer.SizeFor(320, 240, false));
        Assert.Equal((1280, 720), PictureComposer.SizeFor(1280, 720, false));
        Assert.Equal((1920, 1080), PictureComposer.SizeFor(640, 480, true, 1080));

        using var composer = new PictureComposer();
        var shot = composer.Compose(Tiny, 4, 2, null, null, 16, 8);
        Assert.Equal(new SkiaSharp.SKColor(0xFF, 0, 0), shot.GetPixel(0, 0));
        Assert.Equal(new SkiaSharp.SKColor(0xFF, 0, 0), shot.GetPixel(3, 3));
        Assert.Equal(new SkiaSharp.SKColor(0, 0xFF, 0), shot.GetPixel(4, 0));
        Assert.Equal(new SkiaSharp.SKColor(0xC0, 0xC0, 0xC0), shot.GetPixel(15, 7));
    }

    [Fact]
    public void In_a_monitor_the_picture_is_in_its_glass()
    {
        using var composer = new PictureComposer();
        var frame = MonitorFrame.Find("TV")!;
        var picture = Enumerable.Repeat(0xFF20C020u, 64 * 36).ToArray();
        var shot = composer.Compose(picture, 64, 36, null, frame, 640, 360);
        using var layers = frame.Render(640, 360, 64 / 36.0);
        var c = shot.GetPixel((int)layers.Glass.MidX, (int)layers.Glass.MidY);
        Assert.InRange(c.Green, 0xA0, 0xFF);
        Assert.InRange(c.Red, 0, 0x60);
        Assert.NotEqual(c, shot.GetPixel(2, 2));                    // the monitor round it

        var tube = composer.Compose(picture, 64, 36, CrtFilter.Looks[0], null, 640, 360);
        Assert.InRange(tube.GetPixel(320, 180).Green, 0x60, 0xFF);
    }

    [Fact]
    public void A_movie_has_its_pictures_and_sound_in_order_and_an_index()
    {
        var path = Path.Combine(Path.GetTempPath(), $"nova68-movie-{Guid.NewGuid():N}.mov");
        try
        {
            using (var composer = new PictureComposer())
            using (var movie = new MovieWriter(path, 16, 8, 60, 48000))
            {
                var jpeg = PictureComposer.Jpeg(composer.Compose(Tiny, 4, 2, null, null, 16, 8));
                Assert.Equal(0xFF, jpeg[0]);
                Assert.Equal(0xD8, jpeg[1]);
                for (var i = 0; i < 3; i++)
                    movie.Add(jpeg, Enumerable.Repeat(0.5f, 800 * 2).ToArray());
                Assert.Equal(0.05, movie.Seconds, 3);
            }

            var file = File.ReadAllBytes(path);
            var top = Boxes(file, 0, file.Length).Select(b => b.Type).ToList();
            Assert.Equal(["ftyp", "mdat", "moov"], top);
            var mdat = Boxes(file, 0, file.Length).Single(b => b.Type == "mdat");
            Assert.Equal(file.Length - mdat.At - Find(file, "moov").Size, mdat.Size);

            // the index: three pictures, 2400 samples of sound, each picture where it says
            var tracks = Children(file, Find(file, "moov")).Where(b => b.Type == "trak").ToList();
            Assert.Equal(2, tracks.Count);
            var stsz = At(file, tracks[0], "mdia", "minf", "stbl", "stsz");
            Assert.Equal(3u, BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(stsz.Body + 8)));
            var co64 = At(file, tracks[0], "mdia", "minf", "stbl", "co64");
            var first = (long)BinaryPrimitives.ReadUInt64BigEndian(file.AsSpan(co64.Body + 8));
            Assert.Equal(0xFF, file[first]);
            Assert.Equal(0xD8, file[first + 1]);
            var sound = At(file, tracks[1], "mdia", "minf", "stbl", "stsz");
            Assert.Equal(2400u, BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(sound.Body + 8)));
            var soundAt = (long)BinaryPrimitives.ReadUInt64BigEndian(file.AsSpan(At(file, tracks[1], "mdia", "minf", "stbl", "co64").Body + 8));
            Assert.Equal(16384, BinaryPrimitives.ReadInt16LittleEndian(file.AsSpan((int)soundAt)));   // 0.5, little-endian
            Assert.Equal("jpeg", Encoding.ASCII.GetString(file, At(file, tracks[0], "mdia", "minf", "stbl", "stsd").Body + 12, 4));
        }
        finally { File.Delete(path); }
    }

    [Fact]
    public async Task A_recording_keeps_every_frame()
    {
        var path = Path.Combine(Path.GetTempPath(), $"nova68-rec-{Guid.NewGuid():N}.mov");
        try
        {
            var recorder = new Recorder(path, 16, 8, 48000);
            var sound = new float[800 * 2];
            for (var i = 0; i < 30; i++)
                recorder.Add(Tiny, 4, 2, sound, null, null);
            Assert.Equal(0.5, recorder.Length.TotalSeconds, 3);
            var file = await recorder.StopAsync(convert: false);
            Assert.Equal(path, file);
            Assert.Null(recorder.Error);
            var bytes = File.ReadAllBytes(path);
            var trak = Children(bytes, Find(bytes, "moov")).First(b => b.Type == "trak");
            Assert.Equal(30u, BinaryPrimitives.ReadUInt32BigEndian(bytes.AsSpan(At(bytes, trak, "mdia", "minf", "stbl", "stsz").Body + 8)));
        }
        finally { File.Delete(path); }
    }

    [Fact]
    public async Task A_recording_stops_itself_and_is_saved_when_the_disk_is_nearly_full()
    {
        var path = Path.Combine(Path.GetTempPath(), $"nova68-rec-{Guid.NewGuid():N}.mov");
        try
        {
            Assert.Throws<IOException>(() => new Recorder(path, 16, 8, 48000, () => Recorder.LeastFree - 1));
            Assert.False(File.Exists(path));
            var free = Recorder.LeastFree + (1 << 20);
            var recorder = new Recorder(path, 16, 8, 48000, () => Interlocked.Read(ref free));
            var sound = new float[800 * 2];
            for (var i = 0; i < 90; i++) recorder.Add(Tiny, 4, 2, sound, null, null);
            while (recorder.Written < 90) await Task.Delay(5);
            Assert.Null(recorder.Ended);
            Interlocked.Exchange(ref free, Recorder.LeastFree);                 // (less than the MP4 needs besides)
            for (var i = 0; i < 90; i++) recorder.Add(Tiny, 4, 2, sound, null, null);
            await recorder.StopAsync(convert: false);
            Assert.NotNull(recorder.Ended);
            Assert.Null(recorder.Error);
            var bytes = File.ReadAllBytes(path);
            var trak = Children(bytes, Find(bytes, "moov")).First(b => b.Type == "trak");       // whole, up to then
            Assert.Equal(120u, BinaryPrimitives.ReadUInt32BigEndian(bytes.AsSpan(At(bytes, trak, "mdia", "minf", "stbl", "stsz").Body + 8)));
        }
        finally { File.Delete(path); }
    }

    // Pictures still being made when it has ended by itself and is stopped: they are waited for (the program crashed)
    [Fact]
    public async Task A_recording_that_ended_itself_is_stopped_only_when_its_last_pictures_are_made()
    {
        var path = Path.Combine(Path.GetTempPath(), $"nova68-rec-{Guid.NewGuid():N}.mov");
        try
        {
            var free = Recorder.LeastFree;
            var recorder = new Recorder(path, 640, 360, 48000, () => Interlocked.Read(ref free));
            var (picture, sound) = (new uint[320 * 180], new float[800 * 2]);
            for (var i = 0; i < 59; i++) recorder.Add(picture, 320, 180, sound, null, null);
            while (recorder.Written < 59) await Task.Delay(5);
            free = 0;
            for (var i = 0; i < 200; i++) recorder.Add(picture, 320, 180, sound, null, null);
            await recorder.StopAsync(convert: false);
            Assert.NotNull(recorder.Ended);
            Assert.Null(recorder.Error);
            Assert.Equal(60, recorder.Written);
        }
        finally { File.Delete(path); }
    }

    // The window's own keys with Cmd (Ctrl elsewhere): the apps' while NovaOS runs, unless Alt is held too
    [Theory]
    [InlineData(true, SDL.SDL_Keymod.SDL_KMOD_LGUI, SDL.SDL_Keymod.SDL_KMOD_RALT)]
    [InlineData(false, SDL.SDL_Keymod.SDL_KMOD_LCTRL, SDL.SDL_Keymod.SDL_KMOD_LALT)]
    public void The_machines_window_leaves_NovaOS_the_keys_with_Cmd_and_has_its_own_with_Alt(bool mac, SDL.SDL_Keymod cmd, SDL.SDL_Keymod alt)
    {
        Assert.True(MachineWindow.IsOwn(cmd, runsApps: false, mac));
        Assert.False(MachineWindow.IsOwn(cmd, runsApps: true, mac));
        Assert.False(MachineWindow.IsOwn(cmd | SDL.SDL_Keymod.SDL_KMOD_LSHIFT, runsApps: true, mac));
        foreach (var apps in new[] { false, true })
        {
            Assert.True(MachineWindow.IsOwn(cmd | alt, apps, mac));
            Assert.False(MachineWindow.IsOwn(alt, apps, mac));
            Assert.False(MachineWindow.IsOwn(SDL.SDL_Keymod.SDL_KMOD_NONE, apps, mac));
        }
        if (!mac) Assert.False(MachineWindow.IsOwn(cmd | SDL.SDL_Keymod.SDL_KMOD_RALT, runsApps: true, mac));      // (AltGr types)
    }

    // ── GIF ──────────────────────────────────────────────────────────

    // Each picture of a GIF as it shows, and how long, read back by Skia
    private static List<(uint[] Pixels, int Ms)> ReadGif(byte[] gif)
    {
        using var codec = SkiaSharp.SKCodec.Create(new MemoryStream(gif));
        var info = new SkiaSharp.SKImageInfo(codec.Info.Width, codec.Info.Height, SkiaSharp.SKColorType.Bgra8888, SkiaSharp.SKAlphaType.Premul);
        using var bitmap = new SkiaSharp.SKBitmap(info);
        var pictures = new List<(uint[], int)>();
        for (var f = 0; f < codec.FrameCount; f++)
        {
            Assert.Equal(SkiaSharp.SKCodecResult.Success, codec.GetPixels(info, bitmap.GetPixels(), new SkiaSharp.SKCodecOptions(f, f - 1)));
            pictures.Add((System.Runtime.InteropServices.MemoryMarshal.Cast<byte, uint>(bitmap.GetPixelSpan()).ToArray(), codec.FrameInfo[f].Duration));
        }
        return pictures;
    }

    [Fact]
    public void A_gif_shows_each_picture_exactly_and_only_what_changed()
    {
        const int W = 96, H = 64;
        var random = new Random(7);
        var colours = Enumerable.Range(0, 200).Select(_ => 0xFF000000 | (uint)random.Next(0x1000000)).ToArray();
        var first = Enumerable.Range(0, W * H).Select(_ => colours[random.Next(colours.Length)]).ToArray();   // noise: the codes run out and start again
        var second = (uint[])first.Clone();
        for (var y = 10; y < 20; y++)
            for (var x = 30; x < 50; x++) second[y * W + x] = 0xFFFF00FF;      // a new colour in a small box
        var third = (uint[])second.Clone();
        third[5] = colours[3];

        var stream = new MemoryStream();
        using (var gif = new GifWriter(stream, W, H))
        {
            gif.Add(first, 1 / 30.0);
            gif.Add(second, 1 / 30.0);
            gif.Add(second, 1 / 30.0);           // the same: the second shows longer
            gif.Add(third, 1 / 30.0);
            Assert.Equal(3, gif.Pictures);
        }
        var bytes = stream.ToArray();
        Assert.Equal("GIF89a", Encoding.ASCII.GetString(bytes, 0, 6));
        Assert.Equal(0x3B, bytes[^1]);

        var shown = ReadGif(bytes);
        Assert.Equal(3, shown.Count);
        Assert.Equal(first, shown[0].Pixels);
        Assert.Equal(second, shown[1].Pixels);
        Assert.Equal(third, shown[2].Pixels);
        Assert.Equal([30, 70, 30], shown.Select(s => s.Ms));        // hundredths counted from the start: 3, 7, 10
    }

    [Fact]
    public void A_gif_of_many_colours_chooses_255_and_keeps_them_while_the_picture_stands_still()
    {
        const int W = 128, H = 64;
        var picture = new uint[W * H];
        for (var y = 0; y < H; y++)
            for (var x = 0; x < W; x++) picture[y * W + x] = 0xFF000000 | (uint)(x * 2 << 16 | y * 4 << 8 | (x + y) & 255);
        Assert.True(picture.Distinct().Count() > 255);

        var stream = new MemoryStream();
        using (var gif = new GifWriter(stream, W, H))
            for (var i = 0; i < 5; i++) gif.Add(picture, 1 / 30.0);
        var shown = ReadGif(stream.ToArray());
        Assert.Single(shown);
        Assert.InRange(shown[0].Pixels.Distinct().Count(), 100, 255);
        var worst = shown[0].Pixels.Zip(picture, (a, b) => new[] { 16, 8, 0 }.Max(s => Math.Abs((int)(a >> s & 255) - (int)(b >> s & 255)))).Max();
        Assert.InRange(worst, 0, 24);
    }

    [Fact]
    public async Task A_gif_recording_takes_every_other_frame_made_larger()
    {
        var path = System.IO.Path.Combine(System.IO.Path.GetTempPath(), $"nova68-gif-{Guid.NewGuid():N}.gif");
        try
        {
            var recorder = new GifRecorder(path, 8, 4);
            var picture = (uint[])Tiny.Clone();
            for (var i = 0; i < 12; i++)
            {
                picture[0] = 0xFF000000 | (uint)(i * 20);        // a new picture every frame
                recorder.Add(picture, 4, 2, [], null, null);
            }
            Assert.Equal(0.2, recorder.Length.TotalSeconds, 3);
            await recorder.StopAsync();
            var shown = ReadGif(File.ReadAllBytes(path));
            Assert.Equal(6, shown.Count);
            Assert.Equal(200, shown.Sum(s => s.Ms));
            Assert.Equal(0xFF000000u | 40, shown[1].Pixels[0]);
            Assert.Equal(0xFF000000u | 40, shown[1].Pixels[9]);      // 2 × 2
            Assert.Equal(0xFFC0C0C0u, shown[5].Pixels[31]);
        }
        finally { File.Delete(path); }
    }

    // ── Reading boxes back ───────────────────────────────────────────

    private record struct Box(string Type, long At, long Size, int Body);

    private static IEnumerable<Box> Boxes(byte[] f, long from, long to)
    {
        for (var at = from; at + 8 <= to;)
        {
            long size = BinaryPrimitives.ReadUInt32BigEndian(f.AsSpan((int)at));
            var type = Encoding.ASCII.GetString(f, (int)at + 4, 4);
            var body = 8;
            if (size == 1)
            {
                size = (long)BinaryPrimitives.ReadUInt64BigEndian(f.AsSpan((int)at + 8));
                body = 16;
            }
            yield return new Box(type, at, size, (int)at + body);
            at += size;
        }
    }

    private static Box Find(byte[] f, string type) => Boxes(f, 0, f.Length).Single(b => b.Type == type);

    private static IEnumerable<Box> Children(byte[] f, Box box) => Boxes(f, box.Body, box.At + box.Size);

    private static Box At(byte[] f, Box box, params string[] types)
    {
        foreach (var t in types) box = Children(f, box).Single(b => b.Type == t);
        return box;
    }
}
