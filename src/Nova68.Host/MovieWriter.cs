using System.Text;

namespace Nova68.Host;

/// <summary>
/// A QuickTime movie written while it is recorded: each picture a JPEG ("Photo - JPEG"), the sound
/// 16-bit stereo, each picture and its frame of sound side by side in the file. QuickTime Player,
/// VLC, ffmpeg and the video sites read it. <see cref="Finish"/> writes the index at the end.
/// </summary>
public sealed class MovieWriter : IDisposable
{
    private readonly FileStream _file;
    private readonly int _width, _height, _fps, _rate;
    private readonly long _mdat;
    private readonly List<(long At, int Size)> _pictures = [];
    private readonly List<(long At, int Samples)> _sounds = [];
    private long _samples;
    private bool _finished;

    public MovieWriter(string path, int width, int height, int fps, int sampleRate)
    {
        (_width, _height, _fps, _rate) = (width, height, fps, sampleRate);
        _file = File.Create(path);
        _file.Write(Box("ftyp", new Be().Tag("qt  ").U32(0x20050300).Tag("qt  ").Done()));
        _mdat = _file.Position;
        _file.Write(new Be().U32(1).Tag("mdat").U64(0).Done());     // its size, 64 bits, when it is done
    }

    public int Frames => _pictures.Count;
    public long Length => _file.Length;
    public double Seconds => _pictures.Count / (double)_fps;

    /// <summary>A picture (a JPEG) and the sound that goes with it: stereo pairs, −1…1.</summary>
    public void Add(ReadOnlySpan<byte> jpeg, ReadOnlySpan<float> stereo)
    {
        _pictures.Add((_file.Position, jpeg.Length));
        _file.Write(jpeg);
        var pairs = stereo.Length / 2;
        if (pairs == 0) return;
        var pcm = new byte[pairs * 4];
        for (var i = 0; i < pairs * 2; i++)
        {
            var v = (short)Math.Clamp(MathF.Round(stereo[i] * 32767), -32768, 32767);
            pcm[i * 2] = (byte)v;              // little-endian ('sowt')
            pcm[i * 2 + 1] = (byte)(v >> 8);
        }
        _sounds.Add((_file.Position, pairs));
        _file.Write(pcm);
        _samples += pairs;
    }

    /// <summary>Writes the index; the movie can then be played.</summary>
    public void Finish()
    {
        if (_finished) return;
        _finished = true;
        var end = _file.Position;
        _file.Position = _mdat + 8;
        _file.Write(new Be().U64(end - _mdat).Done());
        _file.Position = end;
        _file.Write(Movie());
        _file.Flush();
    }

    public void Dispose()
    {
        Finish();
        _file.Dispose();
    }

    // ── The index ('moov') ───────────────────────────────────────────

    private const int MovieScale = 600;     // a movie's time in 1/600 s, QuickTime's habit

    private byte[] Movie()
    {
        var now = (long)(DateTime.UtcNow - new DateTime(1904, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds;
        var duration = (long)_pictures.Count * MovieScale / _fps;
        var tracks = new List<byte[]> { Box("mvhd", new Be().U32(0).U32(now).U32(now).U32(MovieScale).U32(duration)
            .U32(0x10000).U16(0x100).Zeros(10).Matrix().Zeros(24).U32(_sounds.Count > 0 ? 3 : 2).Done()) };
        tracks.Add(PictureTrack(now, duration));
        if (_sounds.Count > 0) tracks.Add(SoundTrack(now));
        return Box("moov", [.. tracks]);
    }

    private byte[] PictureTrack(long now, long duration)
    {
        var entry = Box("jpeg", new Be().Zeros(6).U16(1)                 // reserved, data reference 1
            .U16(0).U16(0).U32(0)                                           // version, revision, vendor
            .U32(0).U32(0x200)                                              // temporal and spatial quality
            .U16(_width).U16(_height).U32(0x480000).U32(0x480000)           // 72 dpi
            .U32(0).U16(1).Pascal("Photo - JPEG", 32).U16(24).U16(0xFFFF).Done());
        var sizes = new Be().U32(0).U32(0).U32(_pictures.Count);
        var offsets = new Be().U32(0).U32(_pictures.Count);
        foreach (var (at, size) in _pictures)
        {
            sizes.U32(size);
            offsets.U64(at);
        }
        var table = Box("stbl",
            Box("stsd", new Be().U32(0).U32(1).Done(), entry),
            Box("stts", new Be().U32(0).U32(1).U32(_pictures.Count).U32(1).Done()),
            Box("stsc", new Be().U32(0).U32(1).U32(1).U32(1).U32(1).Done()),
            Box("stsz", sizes.Done()),
            Box("co64", offsets.Done()));
        return Box("trak",
            Box("tkhd", new Be().U32(0xF).U32(now).U32(now).U32(1).U32(0).U32(duration).Zeros(8)
                .U16(0).U16(0).U16(0).U16(0).Matrix().U32((long)_width << 16).U32((long)_height << 16).Done()),
            Box("mdia",
                Box("mdhd", new Be().U32(0).U32(now).U32(now).U32(_fps).U32(_pictures.Count).U16(0).U16(0).Done()),
                Handler("mhlr", "vide", "VideoHandler"),
                Box("minf",
                    Box("vmhd", new Be().U32(1).U16(0x40).U16(0x8000).U16(0x8000).U16(0x8000).Done()),
                    Handler("dhlr", "alis", "DataHandler"),
                    DataReference(),
                    table)));
    }

    private byte[] SoundTrack(long now)
    {
        var entry = Box("sowt", new Be().Zeros(6).U16(1)
            .U16(0).U16(0).U32(0)                                           // version 0, revision, vendor
            .U16(2).U16(16).U16(0).U16(0).U32((long)_rate << 16).Done());   // stereo, 16 bits, the rate 16.16
        // the chunks of sound, run by run of the same length
        var runs = new Be();
        var count = 0;
        for (var i = 0; i < _sounds.Count; i++)
            if (i == 0 || _sounds[i].Samples != _sounds[i - 1].Samples)
            {
                runs.U32(i + 1).U32(_sounds[i].Samples).U32(1);
                count++;
            }
        var offsets = new Be().U32(0).U32(_sounds.Count);
        foreach (var (at, _) in _sounds) offsets.U64(at);
        var table = Box("stbl",
            Box("stsd", new Be().U32(0).U32(1).Done(), entry),
            Box("stts", new Be().U32(0).U32(1).U32(_samples).U32(1).Done()),
            Box("stsc", new Be().U32(0).U32(count).Done(), runs.Done()),
            Box("stsz", new Be().U32(0).U32(4).U32(_samples).Done()),
            Box("co64", offsets.Done()));
        return Box("trak",
            Box("tkhd", new Be().U32(0xF).U32(now).U32(now).U32(2).U32(0).U32(_samples * MovieScale / _rate).Zeros(8)
                .U16(0).U16(0).U16(0x100).U16(0).Matrix().U32(0).U32(0).Done()),
            Box("mdia",
                Box("mdhd", new Be().U32(0).U32(now).U32(now).U32(_rate).U32(_samples).U16(0).U16(0).Done()),
                Handler("mhlr", "soun", "SoundHandler"),
                Box("minf",
                    Box("smhd", new Be().U32(0).U16(0).U16(0).Done()),
                    Handler("dhlr", "alis", "DataHandler"),
                    DataReference(),
                    table)));
    }

    private static byte[] Handler(string kind, string type, string name) =>
        Box("hdlr", new Be().U32(0).Tag(kind).Tag(type).U32(0).U32(0).U32(0).Pascal(name).Done());

    // the samples are in this file
    private static byte[] DataReference() =>
        Box("dinf", Box("dref", new Be().U32(0).U32(1).Done(), Box("alis", new Be().U32(1).Done())));

    private static byte[] Box(string type, params byte[][] body)
    {
        var size = 8 + body.Sum(b => b.Length);
        var box = new byte[size];
        box[0] = (byte)(size >> 24);
        box[1] = (byte)(size >> 16);
        box[2] = (byte)(size >> 8);
        box[3] = (byte)size;
        Encoding.ASCII.GetBytes(type, box.AsSpan(4, 4));
        var at = 8;
        foreach (var b in body)
        {
            b.CopyTo(box, at);
            at += b.Length;
        }
        return box;
    }

    /// <summary>Big-endian fields, one after the other.</summary>
    private sealed class Be
    {
        private readonly List<byte> _b = [];

        public Be U16(int v)
        {
            _b.Add((byte)(v >> 8));
            _b.Add((byte)v);
            return this;
        }

        public Be U32(long v)
        {
            for (var s = 24; s >= 0; s -= 8) _b.Add((byte)(v >> s));
            return this;
        }

        public Be U64(long v)
        {
            for (var s = 56; s >= 0; s -= 8) _b.Add((byte)(v >> s));
            return this;
        }

        public Be Tag(string fourcc)
        {
            _b.AddRange(Encoding.ASCII.GetBytes(fourcc));
            return this;
        }

        public Be Zeros(int n)
        {
            for (var i = 0; i < n; i++) _b.Add(0);
            return this;
        }

        /// <summary>A length byte and the text; padded to <paramref name="field"/> bytes if given.</summary>
        public Be Pascal(string text, int field = 0)
        {
            var bytes = Encoding.ASCII.GetBytes(text);
            _b.Add((byte)bytes.Length);
            _b.AddRange(bytes);
            return Zeros(Math.Max(0, field - 1 - bytes.Length));
        }

        // the identity: 16.16, 16.16, 2.30
        public Be Matrix() => U32(0x10000).U32(0).U32(0).U32(0).U32(0x10000).U32(0).U32(0).U32(0).U32(0x40000000);

        public byte[] Done() => [.. _b];
    }
}
