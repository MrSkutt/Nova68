using System.Runtime.InteropServices;

namespace Nova68.Host;

/// <summary>
/// An animated GIF written picture by picture, as small as it can be made: each picture after the
/// first is only the box round what changed, with the unchanged pixels inside it see-through; a
/// picture like the one before only makes that one last longer. A picture of at most 255 colours
/// keeps them exactly, so the machine's own pixels come out as they were; with more, 255 are chosen
/// by median cut. The pictures loop for ever.
/// </summary>
public sealed class GifWriter : IDisposable
{
    private readonly Stream _out;
    private readonly int _width, _height;
    private readonly uint[] _shown;              // what the GIF shows so far (RGB)
    private readonly uint[] _target;             // the new picture as the GIF can show it
    private uint[]? _global;                      // the first picture's colours, shared by the rest that fit
    private Dictionary<uint, byte>? _globalIndex;
    private byte[]? _pending;                     // the last picture, written when its time is known
    private bool _pendingSeeThrough;
    private double _pendingStart, _end;           // seconds
    private bool _finished;

    public GifWriter(Stream output, int width, int height)
    {
        (_out, _width, _height) = (output, width, height);
        _shown = new uint[width * height];
        _target = new uint[width * height];
    }

    public int Width => _width;
    public int Height => _height;

    /// <summary>The pictures written so far (pictures like the one before are not counted).</summary>
    public int Pictures { get; private set; }

    /// <summary>A picture (ARGB, a line = the GIF's width), shown for <paramref name="seconds"/>.</summary>
    public void Add(ReadOnlySpan<uint> argb, double seconds)
    {
        // the picture as the GIF can show it: exactly with at most 255 colours, else in 255 chosen for it
        var counts = new Dictionary<uint, int>();
        foreach (var p in argb) CollectionsMarshal.GetValueRefOrAddDefault(counts, p & 0xFFFFFF, out _)++;
        uint[]? chosen = null;
        Dictionary<uint, byte>? chosenMap = null;
        if (counts.Count > 255) (chosen, chosenMap) = Palette(counts);
        var target = _target;
        for (var i = 0; i < target.Length; i++)
            target[i] = chosen is null ? argb[i] & 0xFFFFFF : chosen[chosenMap![argb[i] & 0xFFFFFF]];

        if (Pictures == 0)
        {
            First(argb, counts, chosen, chosenMap);
            _end = seconds;
            return;
        }

        // the box round what changed
        int x0 = _width, y0 = _height, x1 = -1, y1 = -1;
        for (var y = 0; y < _height; y++)
        {
            var shown = _shown.AsSpan(y * _width, _width);
            var now = target.AsSpan(y * _width, _width);
            if (shown.SequenceEqual(now)) continue;
            var l = 0;
            while (shown[l] == now[l]) l++;
            var r = _width - 1;
            while (shown[r] == now[r]) r--;
            x0 = Math.Min(x0, l);
            x1 = Math.Max(x1, r);
            y0 = Math.Min(y0, y);
            y1 = y;
        }
        if (x1 < 0)
        {
            _end += seconds;         // as before: the last one lasts longer
            return;
        }

        // the colours: the first picture's if they all are among them, else a table of the picture's own
        int w = x1 - x0 + 1, h = y1 - y0 + 1;
        uint[]? local = chosen;
        Dictionary<uint, byte> map;
        if (chosen is not null) map = chosenMap!;
        else
        {
            var changed = new Dictionary<uint, int>();
            for (var y = y0; y <= y1; y++)
                for (var x = x0; x <= x1; x++)
                {
                    var at = y * _width + x;
                    if (target[at] != _shown[at]) changed[target[at]] = 1;
                }
            if (_globalIndex is { } g && changed.Keys.All(g.ContainsKey)) map = g;
            else (local, map) = Palette(changed);
        }

        var pixels = new byte[w * h];
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
            {
                var at = (y0 + y) * _width + x0 + x;
                if (target[at] == _shown[at])
                {
                    pixels[y * w + x] = Transparent;
                    continue;
                }
                pixels[y * w + x] = map[argb[at] & 0xFFFFFF];
                _shown[at] = target[at];
            }

        Flush();
        _pending = Image(x0, y0, w, h, local, pixels);
        _pendingSeeThrough = true;
        _pendingStart = _end;
        _end += seconds;
        Pictures++;
    }

    private const byte Transparent = 255;

    // The first picture: its colours become the GIF's own table, index 255 kept for see-through
    private void First(ReadOnlySpan<uint> argb, Dictionary<uint, int> counts, uint[]? chosen, Dictionary<uint, byte>? chosenMap)
    {
        var (palette, map) = chosen is not null ? (chosen, chosenMap!) : Palette(counts);
        _global = palette;
        _globalIndex = chosen is null ? map : null;     // only an exact table is shared
        var pixels = new byte[argb.Length];
        for (var i = 0; i < argb.Length; i++)
        {
            pixels[i] = map[argb[i] & 0xFFFFFF];
            _shown[i] = palette[pixels[i]];
        }

        var head = new List<byte>();
        head.AddRange("GIF89a"u8.ToArray());
        Le16(head, _width);
        Le16(head, _height);
        head.Add(0xF7);                    // a global table of 256 colours
        head.Add(0);                       // background
        head.Add(0);                       // aspect
        AddTable(head, palette);
        head.AddRange([0x21, 0xFF, 11, .. "NETSCAPE2.0"u8.ToArray(), 3, 1, 0, 0, 0]);    // loop for ever
        _out.Write(head.ToArray());

        _pending = Image(0, 0, _width, _height, null, pixels);
        _pendingSeeThrough = false;
        _pendingStart = 0;
        Pictures = 1;
    }

    /// <summary>Up to 255 colours for these (exactly if there are no more), and which each becomes.</summary>
    private static (uint[] Palette, Dictionary<uint, byte> Map) Palette(Dictionary<uint, int> counts)
    {
        var palette = new uint[256];
        var map = new Dictionary<uint, byte>(counts.Count);
        if (counts.Count <= 255)
        {
            byte i = 0;
            foreach (var c in counts.Keys)
            {
                palette[i] = c;
                map[c] = i++;
            }
            return (palette, map);
        }

        // median cut: the box with the widest side for its pixels is split at its median along that side
        var colours = counts.Select(kv => (C: kv.Key, N: kv.Value)).ToArray();
        var boxes = new List<Box> { Measure(colours, 0, colours.Length) };
        while (boxes.Count < 255)
        {
            var best = -1;
            double bestScore = 0;
            for (var b = 0; b < boxes.Count; b++)
                if (boxes[b].To - boxes[b].From > 1 && boxes[b].Score > bestScore) (best, bestScore) = (b, boxes[b].Score);
            if (best < 0) break;
            var (f, t, shift) = (boxes[best].From, boxes[best].To, boxes[best].Shift);
            Array.Sort(colours, f, t - f, Comparer<(uint C, int N)>.Create((a, b) => ((a.C >> shift) & 255).CompareTo((b.C >> shift) & 255)));
            long half = 0;
            var cut = f + 1;
            for (var k = f; k < t - 1; k++)
            {
                half += colours[k].N;
                cut = k + 1;
                if (half * 2 >= boxes[best].N) break;
            }
            boxes[best] = Measure(colours, f, cut);
            boxes.Add(Measure(colours, cut, t));
        }
        for (var b = 0; b < boxes.Count; b++)
        {
            long r = 0, g = 0, bl = 0, n = 0;
            for (var k = boxes[b].From; k < boxes[b].To; k++)
            {
                var (c, count) = colours[k];
                r += (c >> 16 & 255) * count;
                g += (c >> 8 & 255) * count;
                bl += (c & 255) * count;
                n += count;
                map[c] = (byte)b;
            }
            palette[b] = (uint)((r / n) << 16 | (g / n) << 8 | bl / n);
        }
        return (palette, map);
    }

    private readonly record struct Box(int From, int To, long N, int Shift, double Score);

    // A box's pixels, its widest side and how much splitting it is worth
    private static Box Measure((uint C, int N)[] colours, int from, int to)
    {
        int bestRange = -1, bestShift = 0;
        long n = 0;
        for (var k = from; k < to; k++) n += colours[k].N;
        foreach (var shift in (int[])[16, 8, 0])
        {
            int lo = 255, hi = 0;
            for (var k = from; k < to; k++)
            {
                var v = (int)(colours[k].C >> shift & 255);
                lo = Math.Min(lo, v);
                hi = Math.Max(hi, v);
            }
            if (hi - lo > bestRange) (bestRange, bestShift) = (hi - lo, shift);
        }
        return new Box(from, to, n, bestShift, bestRange * Math.Sqrt(n));
    }

    // An image descriptor, its own colour table if any, and the pixels packed
    private static byte[] Image(int x, int y, int w, int h, uint[]? local, byte[] pixels)
    {
        var o = new List<byte>(pixels.Length / 2) { 0x2C };
        Le16(o, x);
        Le16(o, y);
        Le16(o, w);
        Le16(o, h);
        o.Add(local is null ? (byte)0 : (byte)0x87);
        if (local is not null) AddTable(o, local);
        Lzw.Encode(pixels, o);
        return [.. o];
    }

    // The last picture, with how long it shows (in hundredths, counted from the start so they add up)
    private void Flush()
    {
        if (_pending is null) return;
        var delay = (int)Math.Round(_end * 100) - (int)Math.Round(_pendingStart * 100);
        byte packed = (byte)(1 << 2 | (_pendingSeeThrough ? 1 : 0));           // leave it in place
        _out.Write([0x21, 0xF9, 4, packed, (byte)delay, (byte)(delay >> 8), Transparent, 0]);
        _out.Write(_pending);
        _pending = null;
    }

    /// <summary>Writes the last picture and the end.</summary>
    public void Finish()
    {
        if (_finished) return;
        _finished = true;
        if (Pictures == 0) return;
        Flush();
        _out.WriteByte(0x3B);
        _out.Flush();
    }

    public void Dispose()
    {
        Finish();
        _out.Dispose();
    }

    private static void AddTable(List<byte> o, uint[] palette)
    {
        for (var i = 0; i < 256; i++)
        {
            var c = i < palette.Length ? palette[i] : 0;
            o.Add((byte)(c >> 16));
            o.Add((byte)(c >> 8));
            o.Add((byte)c);
        }
    }

    private static void Le16(List<byte> o, int v)
    {
        o.Add((byte)v);
        o.Add((byte)(v >> 8));
    }

    /// <summary>GIF's LZW for 8-bit pixels, in blocks of at most 255 bytes.</summary>
    internal static class Lzw
    {
        public static void Encode(ReadOnlySpan<byte> pixels, List<byte> o)
        {
            const int MinBits = 8, Clear = 256, End = 257, MaxCode = 4095, HashSize = 5003 * 2;
            o.Add(MinBits);
            var keys = new int[HashSize];
            var codes = new short[HashSize];
            var block = new byte[255];
            int filled = 0, bits = MinBits + 1, next = End + 1;
            uint acc = 0;
            var accBits = 0;

            void Put(int code)
            {
                acc |= (uint)code << accBits;
                accBits += bits;
                while (accBits >= 8)
                {
                    block[filled++] = (byte)acc;
                    acc >>= 8;
                    accBits -= 8;
                    if (filled == 255) Out();
                }
            }
            void Out()
            {
                o.Add((byte)filled);
                for (var i = 0; i < filled; i++) o.Add(block[i]);
                filled = 0;
            }
            void Reset()
            {
                Array.Fill(keys, -1);
                next = End + 1;
            }

            Reset();
            Put(Clear);
            if (pixels.Length == 0)
            {
                Put(End);
            }
            else
            {
                int prefix = pixels[0];
                for (var i = 1; i < pixels.Length; i++)
                {
                    int c = pixels[i], key = prefix << 8 | c;
                    var h = (int)((uint)(key * 2654435761u) % HashSize);
                    while (keys[h] != -1 && keys[h] != key) h = h + 1 == HashSize ? 0 : h + 1;
                    if (keys[h] == key)
                    {
                        prefix = codes[h];
                        continue;
                    }
                    Put(prefix);
                    if (next <= MaxCode)
                    {
                        keys[h] = key;
                        codes[h] = (short)next;
                        // the decoder widens when its next code needs more bits
                        if (next == 1 << bits && bits < 12) bits++;
                        next++;
                    }
                    else
                    {
                        Put(Clear);
                        Reset();
                        bits = MinBits + 1;
                    }
                    prefix = c;
                }
                Put(prefix);
                Put(End);
            }
            if (accBits > 0) block[filled++] = (byte)acc;
            if (filled > 0) Out();
            o.Add(0);
        }
    }
}
