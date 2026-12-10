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
