namespace Nova68.Core;

/// <summary>
/// An animation of True Paint's (.TPA, HiSoft's paint program for the Atari Falcon): its first frame as a
/// picture, or all its frames. Worked out from its files, which are laid out so, every number the high byte first:
/// <list type="bullet">
/// <item>128 bytes: "TPA" and a nought, a word $0100, a word of how many colours (0: all of them), the width
/// and the height, a word of how many planes (or 16: a word a pixel), a word 0, a long of a picture's bytes;
/// at 124 a word 25 (its speed, it seems) and a word of how many frames.</item>
/// <item>With planes: a palette, three words a colour (red, green and blue, each 0 to 1000), in the order the
/// screen numbers them.</item>
/// <item>A whole picture: the screen as the Atari has it (each 16 pixels a word a plane, or a word a pixel:
/// five bits of red, six of green, five of blue). It is not one of the frames.</item>
/// <item>For each frame, and once more (from the last frame to the first again, to go round): a long of how
/// many bytes follow, then runs: a word of how many lines further down, a word of how far into the line
/// (in words), a word of how many words less one, and the words, each to be exclusive-ored into the
/// picture before; $FFFF ends them. The first makes frame 1 of the whole picture.</item>
/// </list>
/// </summary>
public static class TpaPicture
{
    public static bool Is(byte[] b) => b.Length >= 128 && b[0] == 'T' && b[1] == 'P' && b[2] == 'A' && b[3] == 0;

    /// <summary>How many frames the file says it has.</summary>
    public static int Frames(byte[] b) => Is(b) ? b[126] << 8 | b[127] : 0;

    /// <param name="frame">Which frame, from 1; 0: the whole picture before them.</param>
    /// <exception cref="InvalidDataException">Damaged, or of a kind that is not read.</exception>
    public static OldPicture Read(byte[] b, int frame = 1)
    {
        var file = new File(b);
        for (var n = 1; n <= Math.Min(frame, Frames(b)) && file.Next(); n++) { }
        var pixels = new uint[file.Width * file.Height];
        var indices = file.Palette is null ? null : new byte[pixels.Length];
        file.Picture(pixels, indices);
        return new OldPicture(file.Width, file.Height, pixels, "True Paint animation") { Palette = file.Palette, Indices = indices };
    }

    /// <summary>
    /// All its frames, under each other (<see cref="OldPicture.Frames"/> of them, each of the picture's height):
    /// as many as the file says and has whole. One without frames is its whole picture.
    /// </summary>
    /// <exception cref="InvalidDataException">Damaged, or of a kind that is not read.</exception>
    public static OldPicture Animation(byte[] b)
    {
        var file = new File(b);
        var size = file.Width * file.Height;
        var said = Frames(b);
        var most = Math.Max(1, Math.Min(said, (64 << 20) / size));
        var pixels = new List<uint[]>();
        var indices = new List<byte[]>();
        for (var n = 1; n <= most; n++)
        {
            if (said > 0 && !file.Next() && n > 1) break;       // (no more of them whole; none at all: the picture before them)
            pixels.Add(new uint[size]);
            if (file.Palette is not null) indices.Add(new byte[size]);
            file.Picture(pixels[^1], file.Palette is null ? null : indices[^1]);
        }
        return new OldPicture(file.Width, file.Height, [.. pixels.SelectMany(f => f)], "True Paint animation")
        {
            Palette = file.Palette,
            Indices = file.Palette is null ? null : [.. indices.SelectMany(f => f)],
            Frames = pixels.Count,
        };
    }

    // The file being read: its picture as the Atari has it, and where its next frame's runs are
    private sealed class File
    {
        private readonly byte[] _b;
        private readonly ushort[] _words;
        private readonly int _planes, _inLine;
        private int _at;

        public int Width { get; }
        public int Height { get; }
        public uint[]? Palette { get; }

        private int U16(int at) => at + 2 <= _b.Length ? _b[at] << 8 | _b[at + 1] : throw new InvalidDataException("an animation cut short");

        public File(byte[] b)
        {
            if (!Is(b)) throw new InvalidDataException("not an animation of True Paint's");
            _b = b;
            (Width, Height, _planes) = (U16(8), U16(10), U16(12));
            var size = (long)U16(16) << 16 | (uint)U16(18);
            if (Width == 0 || Height == 0 || Width > 4096 || Height > 4096 || _planes is not (1 or 2 or 4 or 8 or 16))
                throw new InvalidDataException("an animation of a kind that is not read");
            _inLine = _planes == 16 ? Width : (Width + 15) / 16 * _planes;      // a line's words
            if (size != (long)_inLine * Height * 2) throw new InvalidDataException("an animation of a kind that is not read");
            _at = 128;
            if (_planes < 16)
            {
                Palette = new uint[1 << _planes];
                for (var i = 0; i < Palette.Length; i++, _at += 6)
                    Palette[i] = (uint)(Part(U16(_at)) << 16 | Part(U16(_at + 2)) << 8 | Part(U16(_at + 4)));
            }
            if (_at + size > b.Length) throw new InvalidDataException("an animation cut short");
            _words = new ushort[_inLine * Height];
            for (var i = 0; i < _words.Length; i++, _at += 2) _words[i] = (ushort)(b[_at] << 8 | b[_at + 1]);
        }

        /// <summary>The next frame made of the picture as it is: its runs' words exclusive-ored in. False: there is no more (or it is cut short).</summary>
        public bool Next()
        {
            if (_at + 4 > _b.Length) return false;
            var end = _at + 4 + ((long)U16(_at) << 16 | (uint)U16(_at + 2));
            if (end > _b.Length) return false;
            _at += 4;
            for (var line = 0; _at + 2 <= end;)
            {
                var down = U16(_at);
                if (down == 0xFFFF) break;
                if (_at + 6 > end) throw new InvalidDataException("a damaged animation");
                line += down;
                int along = U16(_at + 2), count = U16(_at + 4) + 1;
                _at += 6;
                if (line >= Height || along + count > _inLine || _at + count * 2 > end) throw new InvalidDataException("a damaged animation");
                for (var i = 0; i < count; i++, _at += 2) _words[line * _inLine + along + i] ^= (ushort)(_b[_at] << 8 | _b[_at + 1]);
            }
            _at = (int)end;
            return true;
        }

        /// <summary>The picture as it is now: its pixels' colours, and with a palette their numbers.</summary>
        public void Picture(uint[] pixels, byte[]? indices)
        {
            for (var y = 0; y < Height; y++)
                for (var x = 0; x < Width; x++)
                {
                    if (Palette is null || indices is null)     // a word a pixel: five bits of red, six of green, five of blue
                    {
                        var v = _words[y * _inLine + x];
                        int r = v >> 11, g = v >> 5 & 63, blue = v & 31;
                        pixels[y * Width + x] = (uint)((r << 3 | r >> 2) << 16 | (g << 2 | g >> 4) << 8 | blue << 3 | blue >> 2);
                        continue;
                    }
                    var group = y * _inLine + x / 16 * _planes;
                    var colour = 0;
                    for (var p = 0; p < _planes; p++) colour |= (_words[group + p] >> 15 - x % 16 & 1) << p;
                    indices[y * Width + x] = (byte)colour;
                    pixels[y * Width + x] = Palette[colour];
                }
        }
    }

    // A thousandth of a colour as one of 255
    private static int Part(int thousandths) => (Math.Min(thousandths, 1000) * 255 + 500) / 1000;
}
