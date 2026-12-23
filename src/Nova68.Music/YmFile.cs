using System.Text;

using Nova68.Archives;

namespace Nova68.Music;

/// <summary>
/// A YM song: the Atari ST's (or another computer's) YM2149 sound chip recorded, its 14 registers (16 in
/// YM5 and YM6, with the effects) for each frame. Read from YM2!, YM3!, YM3b, YM5! and YM6! files,
/// packed by LHA or not, as Arnaud Carré's ST-Sound describes them.
/// </summary>
public sealed class YmFile
{
    public string Title = "", Author = "", Comment = "";
    /// <summary>The registers, 16 a frame (14 in the older files, the rest 0).</summary>
    public byte[][] Frames = [];
    /// <summary>The chip's clock in Hz (the Atari ST's 2 MHz), and the frames a second.</summary>
    public int Clock = 2_000_000, Rate = 50;
    /// <summary>The frame it goes round to at its end.</summary>
    public int LoopFrame;
    /// <summary>YM5 and YM6: their effects in registers 1, 3, 6, 8, 14 and 15; YM6 has four kinds.</summary>
    public int Version;
    /// <summary>The digidrums, as 8-bit signed samples.</summary>
    public List<sbyte[]> Drums = [];

    private const int AttrInterleaved = 1, AttrDrumSigned = 2, AttrDrum4Bits = 4;

    /// <summary>Whether the bytes are a YM song (packed by LHA, or not).</summary>
    public static bool IsYm(byte[] b) => b.Length > 4 && b[0] == 'Y' && b[1] == 'M' || Lha.IsLha(b) && b.Length > 30;

    /// <exception cref="InvalidDataException">Not a YM song this reads.</exception>
    public static YmFile Read(byte[] bytes, string name)
    {
        try { return Parse(Lha.IsLha(bytes) ? Lha.Unpack(bytes, MostUnpacked) : bytes, name); }
        catch (Exception e) when (e is IndexOutOfRangeException or ArgumentException or OverflowException)
        {
            throw new InvalidDataException("the YM song is damaged", e);
        }
    }

    private const int MostUnpacked = 32 << 20;          // (hours of music: one that says it is more is damaged)

    private static YmFile Parse(byte[] b, string name)
    {
        if (b.Length < 4) throw new InvalidDataException("not a YM song");
        var tag = Encoding.ASCII.GetString(b, 0, 4);
        var ym = new YmFile { Title = name };
        switch (tag)
        {
            case "YM2!":
            case "YM3!":
            case "YM3b":
            {
                var size = b.Length - 4 - (tag == "YM3b" ? 4 : 0);
                var count = size / 14;
                ym.Frames = Columns(b, 4, count, 14, interleaved: true);
                if (tag == "YM3b") ym.LoopFrame = Math.Clamp(I32Le(b, b.Length - 4), 0, Math.Max(0, count - 1));
                ym.Version = 3;
                return ym;
            }
            case "YM5!":
            case "YM6!":
            {
                if (b.Length < 34 || Encoding.ASCII.GetString(b, 4, 8) != "LeOnArD!") throw new InvalidDataException("not a YM song (no LeOnArD!)");
                var count = I32(b, 12);
                var attributes = I32(b, 16);
                var drums = U16(b, 20);
                ym.Clock = I32(b, 22);
                ym.Rate = Math.Max(1, U16(b, 26));
                ym.LoopFrame = I32(b, 28);
                var pos = 34 + U16(b, 32);
                for (var d = 0; d < drums; d++)
                {
                    var length = I32(b, pos);
                    pos += 4;
                    if (pos + length > b.Length) throw new InvalidDataException("the YM song ends inside a digidrum");
                    ym.Drums.Add(Drum(b.AsSpan(pos, length), attributes));
                    pos += length;
                }
                ym.Title = Text(b, ref pos) is { Length: > 0 } title ? title : name;
                ym.Author = Text(b, ref pos);
                ym.Comment = Text(b, ref pos);
                if (count < 0 || pos + count * 16L > b.Length) throw new InvalidDataException("the YM song ends inside its frames");
                ym.Frames = Columns(b, pos, count, 16, (attributes & AttrInterleaved) != 0);
                ym.LoopFrame = Math.Clamp(ym.LoopFrame, 0, Math.Max(0, count - 1));
                ym.Version = tag == "YM6!" ? 6 : 5;
                return ym;
            }
        }
        throw new InvalidDataException($"a YM song of the kind \"{tag}\" (YM3, YM5 and YM6 are read)");
    }

    /// <summary>The frames' registers: interleaved, all of register 0 first, then all of register 1 …</summary>
    private static byte[][] Columns(byte[] b, int pos, int count, int registers, bool interleaved)
    {
        var frames = new byte[count][];
        for (var f = 0; f < count; f++)
        {
            frames[f] = new byte[16];
            for (var r = 0; r < registers; r++)
                frames[f][r] = b[interleaved ? pos + r * count + f : pos + f * registers + r];
        }
        return frames;
    }

    /// <summary>A digidrum as 8-bit signed: 4-bit ones are the chip's levels, 8-bit ones its output (unsigned, or signed).</summary>
    private static sbyte[] Drum(ReadOnlySpan<byte> data, int attributes)
    {
        var s = new sbyte[data.Length];
        for (var i = 0; i < data.Length; i++)
        {
            if ((attributes & AttrDrum4Bits) != 0)
                s[i] = (sbyte)Math.Clamp((int)Math.Round(YmStream.Level(data[i] & 15) * 255) - 128, -128, 127);
            else if ((attributes & AttrDrumSigned) != 0)
                s[i] = (sbyte)data[i];
            else
                s[i] = (sbyte)(data[i] - 128);
        }
        return s;
    }

    private static string Text(byte[] b, ref int pos)
    {
        var start = pos;
        while (pos < b.Length && b[pos] != 0) pos++;
        var text = Encoding.Latin1.GetString(b, start, pos - start).Trim();
        if (pos < b.Length) pos++;
        return text;
    }

    private static int U16(byte[] b, int o) => b[o] << 8 | b[o + 1];
    private static int I32(byte[] b, int o) => b[o] << 24 | b[o + 1] << 16 | b[o + 2] << 8 | b[o + 3];
    private static int I32Le(byte[] b, int o) => b[o] | b[o + 1] << 8 | b[o + 2] << 16 | b[o + 3] << 24;
}
