namespace Nova68.Core;

/// <summary>
/// Videokretsen på $FF01 0000. Hittills bara bitmapplagret; tile-lager,
/// sprites och radlistan kommer senare. Se docs/registers.md.
/// </summary>
public sealed class Video : IDevice
{
    public const uint Mode = 0x00;      // W  RW  grafikläge 0–3
    public const uint Control = 0x02;   // W  RW  bit 0 = bitmapplagret på
    public const uint Bitmap = 0x04;    // L  RW  framebufferns adress i RAM
    public const uint Width = 0x08;     // W  R   bredd i aktuellt läge
    public const uint Height = 0x0A;    // W  R   höjd i aktuellt läge
    public const uint Backdrop = 0x0C;  // L  RW  bakgrundsfärg $00RRGGBB
    public const uint Palette = 0x1000; // 256 × L  $AARRGGBB

    public const int MaxWidth = 1280;
    public const int MaxHeight = 720;

    public const ushort ControlBitmapOn = 1;

    private static readonly (int W, int H, int Bpp)[] Modes =
    [
        (320, 180, 1),
        (640, 360, 1),
        (640, 360, 2),
        (1280, 720, 1),
    ];

    private readonly byte[] _regs = new byte[Palette + 256 * 4];
    private readonly uint[] _palette = new uint[256];

    public int CurrentMode => BigEndianMemory.Read(_regs, (int)Mode, 2) is var m and <= 3 ? (int)m : 0;
    public int ScreenWidth => Modes[CurrentMode].W;
    public int ScreenHeight => Modes[CurrentMode].H;

    public void Reset() => Array.Clear(_regs);

    public uint Read(uint offset, int size)
    {
        if (offset > _regs.Length - (uint)size) return 0;
        BigEndianMemory.Write(_regs, (int)Width, (uint)ScreenWidth, 2);
        BigEndianMemory.Write(_regs, (int)Height, (uint)ScreenHeight, 2);
        return BigEndianMemory.Read(_regs, (int)offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        if (offset > _regs.Length - (uint)size) return;
        BigEndianMemory.Write(_regs, (int)offset, value, size);
        BigEndianMemory.Write(_regs, (int)Mode, (uint)CurrentMode & 3, 2);
    }

    /// <summary>
    /// Ritar aktuell bild som ARGB8888 till <paramref name="output"/>
    /// (minst <see cref="ScreenWidth"/> × <see cref="ScreenHeight"/> pixlar, radlängd = bredd).
    /// </summary>
    public void Render(byte[] ram, Span<uint> output)
    {
        var (w, h, bpp) = Modes[CurrentMode];
        var pixels = output[..(w * h)];
        var backdrop = 0xFF00_0000 | BigEndianMemory.Read(_regs, (int)Backdrop, 4);

        var on = (BigEndianMemory.Read(_regs, (int)Control, 2) & ControlBitmapOn) != 0;
        var address = BigEndianMemory.Read(_regs, (int)Bitmap, 4);
        var bytes = (long)w * h * bpp;

        if (!on || address + bytes > ram.Length)
        {
            pixels.Fill(backdrop);
            return;
        }

        var src = ram.AsSpan((int)address, (int)bytes);
        if (bpp == 1)
        {
            for (var i = 0; i < 256; i++)
                _palette[i] = 0xFF00_0000 | BigEndianMemory.Read(_regs, (int)Palette + i * 4, 4);
            for (var i = 0; i < pixels.Length; i++)
                pixels[i] = _palette[src[i]];
        }
        else
        {
            for (var i = 0; i < pixels.Length; i++)
            {
                var c = (src[i * 2] << 8) | src[i * 2 + 1]; // RGB565, big endian
                var r = (c >> 11) & 0x1F;
                var g = (c >> 5) & 0x3F;
                var b = c & 0x1F;
                pixels[i] = 0xFF00_0000
                            | (uint)((r << 3 | r >> 2) << 16)
                            | (uint)((g << 2 | g >> 4) << 8)
                            | (uint)(b << 3 | b >> 2);
            }
        }
    }
}
