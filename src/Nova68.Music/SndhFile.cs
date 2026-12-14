using System.Text;

namespace Nova68.Music;

/// <summary>
/// An SNDH song: Atari ST music as its own 68000 code, with a header of tags. The code starts with three
/// jumps: to init (D0 = the tune, from 1), to exit and to play, which is called at the song's rate
/// (50 times a second, or as its TA, TB, TC, TD or !V tag says). Packed by ICE 2.4 or not, as the SNDH
/// archive has them.
/// </summary>
public sealed class SndhFile
{
    public string Title = "", Composer = "", Year = "", Ripper = "", Converter = "";
    public int Tunes = 1, StartTune = 1;
    /// <summary>How often play is called a second.</summary>
    public double Rate = 50;
    /// <summary>Each tune's length in seconds (TIME), 0 where it is not known.</summary>
    public int[] Seconds = [];
    /// <summary>The code, unpacked: to be put at an even address.</summary>
    public byte[] Code = [];

    public static bool IsSndh(byte[] b) =>
        b.Length > 16 && (Tag(b, 12) == "SNDH" || Tag(b, 0) == "ICE!");

    private static string Tag(byte[] b, int at) => at + 4 <= b.Length ? Encoding.ASCII.GetString(b, at, 4) : "";

    /// <exception cref="InvalidDataException">Not an SNDH song this reads.</exception>
    public static SndhFile Read(byte[] bytes)
    {
        var b = Tag(bytes, 0) == "ICE!" ? Ice.Unpack(bytes) : bytes;
        if (Tag(b, 12) != "SNDH") throw new InvalidDataException("not an SNDH song");
        var sndh = new SndhFile { Code = b };
        var end = Math.Min(b.Length, 4096);
        var p = 16;
        string Text()
        {
            var start = p;
            while (p < end && b[p] != 0) p++;
            var text = Encoding.Latin1.GetString(b, start, p - start).Trim();
            if (p < end) p++;
            return text;
        }
        int Number(string text) => int.TryParse(new string(text.TakeWhile(char.IsDigit).ToArray()), out var n) ? n : 0;
        while (p + 4 <= end)
        {
            var tag = Tag(b, p);
            if (tag == "HDNS") break;
            switch (tag)
            {
                case "TITL": p += 4; sndh.Title = Text(); continue;
                case "COMM": p += 4; sndh.Composer = Text(); continue;
                case "YEAR": p += 4; sndh.Year = Text(); continue;
                case "RIPP": p += 4; sndh.Ripper = Text(); continue;
                case "CONV": p += 4; sndh.Converter = Text(); continue;
                case "TIME":
                    p += 4;
                    sndh.Seconds = new int[sndh.Tunes];
                    for (var t = 0; t < sndh.Tunes && p + 2 <= end; t++, p += 2) sndh.Seconds[t] = b[p] << 8 | b[p + 1];
                    continue;
                case "FRMS":                                         // frames at its rate, a long each
                    p += 4 + 4 * sndh.Tunes;
                    continue;
                case "!#SN":                                         // offsets to the tunes' names
                    p += 4 + 2 * sndh.Tunes;
                    continue;
            }
            if (tag.StartsWith("##"))
            {
                p += 2;
                sndh.Tunes = Math.Max(1, Number(Text()));
                continue;
            }
            if (tag.StartsWith("!#"))
            {
                p += 2;
                sndh.StartTune = Math.Max(1, Number(Text()));
                continue;
            }
            if (tag[0] == 'T' && tag[1] is 'A' or 'B' or 'C' or 'D' && char.IsDigit(tag[2]) || tag.StartsWith("!V"))
            {
                p += 2;
                var hz = Number(Text());
                if (hz > 0) sndh.Rate = Math.Clamp(hz, 1, 1000);
                continue;
            }
            p++;
        }
        if (sndh.StartTune > sndh.Tunes) sndh.StartTune = 1;
        return sndh;
    }

    /// <summary>Tune <paramref name="tune"/>'s length in seconds, or <paramref name="otherwise"/> when it is not known.</summary>
    public double SecondsOf(int tune, double otherwise) =>
        tune >= 1 && tune <= Seconds.Length && Seconds[tune - 1] > 0 ? Seconds[tune - 1] : otherwise;
}

/// <summary>
/// ICE 2.4's unpacker (Axe of Delight's packer, "ICE!"), as its own 68000 code does it: the data read
/// backwards from its end, a bit at a time, into runs of bytes as they are and strings from what is
/// already unpacked; the output too is made from its end.
/// </summary>
public static class Ice
{
    private static readonly int[] DirectMax = [0x7FFF, 0xFF, 7, 3, 3];
    private static readonly int[] DirectBits = [15, 8, 3, 2, 2];
    private static readonly int[] DirectBase = [269, 14, 7, 4, 1];
    private static readonly sbyte[] LengthBits = [9, 1, 0, -1, -1];
    private static readonly int[] LengthBase = [8, 4, 2, 1, 0];
    private static readonly int[] OffsetBits = [11, 4, 7];
    private static readonly int[] OffsetBase = [0x11F, -1, 0x1F];

    /// <exception cref="InvalidDataException">Not ICE 2.4's, or it ends too soon.</exception>
    public static byte[] Unpack(byte[] src)
    {
        if (src.Length < 12 || Encoding.ASCII.GetString(src, 0, 4) != "ICE!") throw new InvalidDataException("not packed by ICE");
        var packed = src[4] << 24 | src[5] << 16 | src[6] << 8 | src[7];
        var size = src[8] << 24 | src[9] << 16 | src[10] << 8 | src[11];
        if (packed < 12 || packed > src.Length || size <= 0 || size > 64 << 20)
            throw new InvalidDataException("ICE: its lengths are wrong");
        var dst = new byte[size];
        var a5 = packed;                                   // (read backwards from here)
        var a6 = size;                                     // (written backwards from here)
        int d7;

        byte Next()
        {
            if (--a5 < 12) throw new InvalidDataException("ICE: it ends too soon");
            return src[a5];
        }
        // the bit buffer: a byte, its last 1 the marker that says it is used up
        int Bit()
        {
            var carry = d7 >> 7 & 1;
            d7 = d7 << 1 & 0xFF;
            if (d7 != 0) return carry;
            d7 = Next();
            var bit = d7 >> 7 & 1;
            d7 = (d7 << 1 | carry) & 0xFF;
            return bit;
        }
        int Bits(int count)                               // count + 1 bits, the first the highest
        {
            var v = 0;
            for (var i = 0; i <= count; i++) v = (v << 1 | Bit()) & 0xFFFF;
            return v;
        }

        d7 = Next();
        while (true)
        {
            // bytes as they are
            if (Bit() == 1)
            {
                var n = 0;
                if (Bit() == 1)
                {
                    var i = 4;
                    while (true)
                    {
                        n = Bits(DirectBits[i] - 1);
                        if (n != DirectMax[i] || i == 0) break;
                        i--;
                    }
                    n += DirectBase[i];
                }
                for (var k = 0; k <= n; k++)
                {
                    if (--a6 < 0) throw new InvalidDataException("ICE: more than it says");
                    dst[a6] = Next();
                }
            }
            if (a6 <= 0) break;

            // a string from what is already there
            var d2 = 3;
            while (d2 >= 0 && Bit() == 1) d2--;
            var lengthBits = LengthBits[1 + d2];
            var d1 = lengthBits >= 0 ? Bits(lengthBits) : 0;
            var d4 = LengthBase[1 + d2] + d1;
            int offset;
            if (d4 == 0)
            {
                // two bytes: 6 bits of offset, or 9 bits and 63 more
                var far = Bit() == 1;
                offset = (short)(Bits(far ? 8 : 5) + (far ? 0x3F : -1));
            }
            else
            {
                var o = 1;
                while (o >= 0 && Bit() == 1) o--;
                offset = Bits(OffsetBits[1 + o]) + OffsetBase[1 + o];
                offset = (short)offset;
                if (offset < 0) offset -= d4;
            }
            var from = a6 + 2 + d4 + offset;
            for (var k = 0; k < d4 + 2; k++)
            {
                if (--a6 < 0 || --from < 0 || from >= size) throw new InvalidDataException("ICE: a string out of place");
                dst[a6] = dst[from];
            }
        }
        return dst;
    }
}
