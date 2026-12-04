using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Reads the ROM's text screen (80 × 45 characters in mode 1) as text.</summary>
public static class TextScreen
{
    private const int Cols = 80;
    private const int Rows = 45;

    /// <summary>
    /// Reads the text screen by comparing each 8×8 cell in the frame buffer with
    /// the ROM's font. Cells in a single colour become spaces.
    /// </summary>
    public static string[] Read(Machine m)
    {
        var rom = m.Bus.Rom;
        var font = BinaryPrimitives.ReadUInt32BigEndian(rom.AsSpan(SystemRom.FontOffset)) - MemoryMap.RomBase;
        var glyphs = new Dictionary<ulong, char>();
        foreach (var c in Enumerable.Range(0x20, 0xE0).Concat(Enumerable.Range(0, 0x20)))
            glyphs.TryAdd(BinaryPrimitives.ReadUInt64BigEndian(rom.AsSpan((int)font + c * 8)), (char)c);

        var screen = (int)m.Video.Read(Video.Bitmap, 4);
        var lines = new string[Rows];
        for (var row = 0; row < Rows; row++)
        {
            var sb = new StringBuilder();
            for (var col = 0; col < Cols; col++)
            {
                var cell = screen + row * 8 * 640 + col * 8;
                var inks = new HashSet<byte>();
                for (var y = 0; y < 8; y++)
                for (var x = 0; x < 8; x++)
                    inks.Add(m.Bus.Ram[cell + y * 640 + x]);

                var ch = inks.Count == 1 ? ' ' : '¤';
                if (inks.Count == 2)
                    foreach (var ink in inks)
                    {
                        ulong bits = 0;
                        for (var y = 0; y < 8; y++)
                        for (var x = 0; x < 8; x++)
                            bits = bits << 1 | (m.Bus.Ram[cell + y * 640 + x] == ink ? 1ul : 0);
                        if (glyphs.TryGetValue(bits, out var g))
                        {
                            ch = g;
                            break;
                        }
                    }
                sb.Append(ch);
            }
            lines[row] = sb.ToString().TrimEnd();
        }
        return lines;
    }
}
