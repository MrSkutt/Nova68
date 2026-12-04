using System.Text;

namespace Nova68.Music;

/// <summary>Reads WAV files like SampleBank in AMOS Like Basic: all channels are mixed to mono.</summary>
public static class WavFile
{
    public static SampleData Read(byte[] bytes)
    {
        if (bytes.Length < 12 || Encoding.ASCII.GetString(bytes, 0, 4) != "RIFF" || Encoding.ASCII.GetString(bytes, 8, 4) != "WAVE")
            throw new InvalidDataException("not a WAV file");

        int format = 0, channels = 0, rate = 0, bits = 0;
        var pos = 12;
        while (pos + 8 <= bytes.Length)
        {
            var id = Encoding.ASCII.GetString(bytes, pos, 4);
            var size = BitConverter.ToInt32(bytes, pos + 4);
            var body = pos + 8;
            if (size < 0 || body + size > bytes.Length) size = bytes.Length - body;

            if (id == "fmt ")
            {
                format = BitConverter.ToUInt16(bytes, body);
                channels = BitConverter.ToUInt16(bytes, body + 2);
                rate = BitConverter.ToInt32(bytes, body + 4);
                bits = BitConverter.ToUInt16(bytes, body + 14);
                if (format == 0xFFFE && size >= 26) format = BitConverter.ToUInt16(bytes, body + 24); // extensible
            }
            else if (id == "data")
            {
                if (channels < 1 || rate < 1 || bits < 8) throw new InvalidDataException("the WAV file has no format");
                return Decode(bytes, body, size, format, channels, bits, rate);
            }
            pos = body + size + (size & 1);
        }
        throw new InvalidDataException("the WAV file has no sound");
    }

    private static SampleData Decode(byte[] b, int start, int size, int format, int channels, int bits, int rate)
    {
        int bytesPer = bits / 8, frameBytes = bytesPer * channels;
        var frames = size / frameBytes;
        var data = new float[frames];
        for (var f = 0; f < frames; f++)
        {
            double sum = 0;
            for (var c = 0; c < channels; c++)
            {
                var o = start + f * frameBytes + c * bytesPer;
                sum += (format, bits) switch
                {
                    (3, 32) => BitConverter.ToSingle(b, o),
                    (3, 64) => BitConverter.ToDouble(b, o),
                    (_, 8) => (b[o] - 128) / 128.0,
                    (_, 16) => BitConverter.ToInt16(b, o) / 32768.0,
                    (_, 24) => (b[o] | (b[o + 1] << 8) | ((sbyte)b[o + 2] << 16)) / 8388608.0,
                    (_, 32) => BitConverter.ToInt32(b, o) / 2147483648.0,
                    _ => throw new InvalidDataException($"{bits}-bit WAV files are not supported"),
                };
            }
            data[f] = (float)(sum / channels);
        }

        // 8-bit mono can be stored exactly as signed 8 bits
        sbyte[]? bytes8 = null;
        if (bits == 8 && channels == 1 && format != 3)
        {
            bytes8 = new sbyte[frames];
            for (var f = 0; f < frames; f++) bytes8[f] = (sbyte)(b[start + f] - 128);
        }
        return new SampleData(data, rate, bytes8);
    }
}
