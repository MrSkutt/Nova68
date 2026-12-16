namespace Nova68.Core;

/// <summary>
/// A sound the host decodes itself (an MP3 …), 16-bit stereo frames at its own rate: the machine
/// only plays what the host hands it.
/// </summary>
public interface ISoundSource : IDisposable
{
    /// <summary>Its frames a second.</summary>
    int Rate { get; }

    /// <summary>Its length in frames, 0 if it is not known.</summary>
    long Frames { get; }

    /// <summary>Up to <paramref name="frames"/> frames into <paramref name="stereo"/> (left, right …) → those read, 0 at its end.</summary>
    int Read(short[] stereo, int frames);

    /// <summary>Back to its start.</summary>
    void Rewind();
}

/// <summary>A sound that is one of its file's tunes (an SNDH's): which, from 1, and how many (in its "N68P" header at $20 and $22).</summary>
public interface ISoundTunes
{
    int Tune { get; }
    int Tunes { get; }
}

/// <summary>
/// The sounds the host plays into the sound chip's stream (HOST_SONG gives a program an "N68P" header
/// with a ring after it; HOST_SOUNDPLAY, HOST_SOUNDPOS and HOST_SOUNDSTOP). Each time the chip has
/// played half of the ring, the host writes the next frames into that half, as big-endian 16-bit
/// stereo: no work for the CPU at all.
/// </summary>
public sealed class HostSounds
{
    public const uint Magic = 0x4E363850;      // "N68P"
    public const int HeaderSize = 64;
    public const int RingFrames = 8192;        // the ring: two halves of 4096 frames
    public const int MaxOpen = 4;              // sounds open at once (the oldest closed for another)
    // The header: magic, handle, rate, frames (0: not known), the ring's offset, its frames
    public const int PHandle = 4, PRate = 8, PFrames = 12, PRing = 16, PRingFrames = 20;
    /// <summary>The tune (a word) and how many there are (a word after it), as a register stream has them.</summary>
    public const int PTune = 0x20;

    private sealed class Sound(int handle, ISoundSource source)
    {
        public readonly int Handle = handle;
        public readonly ISoundSource Source = source;
        public uint Ring;
        public int RingLength;
        public bool Loop, Playing, Exhausted;
        public long Delivered;                 // real frames handed to the ring
        public long Played;                    // frames the ring has played, whole halves
        public readonly long[] HalfStart = new long[2];   // the frame of the sound each half starts with
    }

    private readonly byte[] _ram;
    private readonly List<Sound> _sounds = [];
    private int _next = 1;
    private short[] _buffer = [], _chunk = [];

    public HostSounds(byte[] ram) => _ram = ram;

    /// <summary>Where the pages it writes (a sound's ring) are marked (the machine's <see cref="Bus.Written"/>).</summary>
    public RamPages? Written { get; set; }

    /// <summary>The chip's stream: on as 16-bit stereo, where its ring is, its length and the frame it plays.</summary>
    public Func<(bool On, uint Address, int Length, double Position)>? Stream { get; set; }

    /// <summary>A sound opened → an "N68P" header for it into <paramref name="header"/> (its handle in it).</summary>
    public void Open(ISoundSource source, Span<byte> header)
    {
        if (_sounds.Count >= MaxOpen)
        {
            var old = _sounds.FirstOrDefault(s => !s.Playing) ?? _sounds[0];
            Close(old);
        }
        var sound = new Sound(_next++, source);
        _sounds.Add(sound);
        header.Clear();
        Put(header, 0, Magic);
        Put(header, PHandle, (uint)sound.Handle);
        Put(header, PRate, (uint)source.Rate);
        Put(header, PFrames, (uint)Math.Min(source.Frames, uint.MaxValue));
        Put(header, PRing, HeaderSize);
        Put(header, PRingFrames, RingFrames);
        if (source is ISoundTunes tunes)
            Put(header, PTune, (uint)(tunes.Tune << 16 | tunes.Tunes & 0xFFFF));
    }

    /// <summary>The sound whose header is at <paramref name="header"/> played into its ring (the chip's stream) → 0.</summary>
    public int Play(uint header, bool loop)
    {
        if (header > _ram.Length - HeaderSize) return HostInterface.ErrBadArgument;
        if (Get(header) != Magic) return HostInterface.ErrNotSong;
        var sound = Find((int)Get(header + PHandle));
        if (sound is null) return HostInterface.ErrBadHandle;
        var ring = header + Get(header + PRing);
        var length = (int)Get(header + PRingFrames) & ~1;
        if (length < 2 || ring > _ram.Length - length * 4L) return HostInterface.ErrBadArgument;
        foreach (var other in _sounds) other.Playing = false;
        sound.Source.Rewind();
        sound.Ring = ring;
        sound.RingLength = length;
        sound.Loop = loop;
        sound.Playing = true;
        sound.Exhausted = false;
        sound.Delivered = sound.Played = 0;
        Fill(sound, 0);
        Fill(sound, 1);
        return 0;
    }

    /// <summary>Where sound <paramref name="handle"/> is: the frame playing (from its start), −1 when it has ended.</summary>
    public int Position(int handle)
    {
        if (Find(handle) is not { } sound) return HostInterface.ErrBadHandle;
        if (!sound.Playing) return -1;
        var half = sound.RingLength / 2;
        var pos = Stream?.Invoke().Position ?? 0;
        var within = (long)pos % half;
        var played = sound.Played + within;
        if (sound.Exhausted && played >= sound.Delivered) return -1;
        var h = pos < half ? 0 : 1;
        var at = sound.HalfStart[h] + within;
        if (sound.Source.Frames > 0) at %= sound.Source.Frames;
        return (int)Math.Min(at, int.MaxValue);
    }

    /// <summary>Sound <paramref name="handle"/> no more: its ring no longer filled, its decoder closed.</summary>
    public int Stop(int handle)
    {
        if (Find(handle) is { } sound) Close(sound);
        return 0;
    }

    /// <summary>The chip has played half <paramref name="half"/> of its stream: the sound playing there fills it.</summary>
    public void HalfPlayed(int half)
    {
        var sound = _sounds.FirstOrDefault(s => s.Playing);
        if (sound is null) return;
        var stream = Stream?.Invoke();
        if (stream is not { On: true } s || s.Address != sound.Ring || s.Length != sound.RingLength)
        {
            sound.Playing = false;               // (the stream is another's now)
            return;
        }
        sound.Played += sound.RingLength / 2;
        Fill(sound, half);
    }

    /// <summary>All of them closed (a reset).</summary>
    public void Reset()
    {
        foreach (var sound in _sounds.ToList()) Close(sound);
        _next = 1;
    }

    private void Fill(Sound sound, int half)
    {
        var frames = sound.RingLength / 2;
        if (_buffer.Length < frames * 2) _buffer = new short[frames * 2];
        var got = 0;
        sound.HalfStart[half] = sound.Source.Frames > 0 && sound.Delivered > 0 ? sound.Delivered % sound.Source.Frames : sound.Delivered;
        while (got < frames && !sound.Exhausted)
        {
            var n = ReadInto(sound, got, frames - got);
            if (n > 0)
            {
                got += n;
                continue;
            }
            if (sound.Loop && sound.Delivered > 0)
                sound.Source.Rewind();
            else
                sound.Exhausted = true;
        }
        sound.Delivered += got;
        Array.Clear(_buffer, got * 2, (frames - got) * 2);
        var at = sound.Ring + (long)half * frames * 4;
        for (var i = 0; i < frames * 2; i++)
        {
            var v = _buffer[i];
            _ram[at + i * 2] = (byte)(v >> 8);
            _ram[at + i * 2 + 1] = (byte)v;
        }
        Written?.Touch(at, frames * 4L);
    }

    private int ReadInto(Sound sound, int offset, int frames)
    {
        if (_chunk.Length < frames * 2) _chunk = new short[frames * 2];
        var n = Math.Clamp(sound.Source.Read(_chunk, frames), 0, frames);
        Array.Copy(_chunk, 0, _buffer, offset * 2, n * 2);
        return n;
    }

    private Sound? Find(int handle) => _sounds.FirstOrDefault(s => s.Handle == handle);

    private void Close(Sound sound)
    {
        sound.Playing = false;
        sound.Source.Dispose();
        _sounds.Remove(sound);
    }

    private uint Get(uint at) => (uint)(_ram[at] << 24 | _ram[at + 1] << 16 | _ram[at + 2] << 8 | _ram[at + 3]);

    private static void Put(Span<byte> span, int at, uint v)
    {
        span[at] = (byte)(v >> 24);
        span[at + 1] = (byte)(v >> 16);
        span[at + 2] = (byte)(v >> 8);
        span[at + 3] = (byte)v;
    }
}
