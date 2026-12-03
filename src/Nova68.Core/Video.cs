namespace Nova68.Core;

/// <summary>
/// Videokretsen på $FF01 0000: bitmapplagret, två tile-lager och 256 sprites,
/// lagda ovanpå varandra. Radlistan ("copper") kommer senare. Se docs/registers.md.
/// </summary>
/// <remarks>
/// <para>
/// Ordningen bakifrån: bakgrundsfärgen, sprites med prioritet 0, bitmapplagret,
/// prioritet 1, tile-lager 1, prioritet 2, tile-lager 0, prioritet 3. Inom samma
/// prioritet hamnar en sprite med högre nummer framför en med lägre.
/// </para>
/// <para>
/// Tiles och sprites är 8 bitar per pixel med palettindex. Index 0 är genomskinligt,
/// och palettens alfa blandar färgen med det som ligger bakom. Bitmapplagret är
/// alltid ogenomskinligt.
/// </para>
/// </remarks>
public sealed class Video : IDevice
{
    public const uint Mode = 0x00;      // W  RW  grafikläge 0–3
    public const uint Control = 0x02;   // W  RW  bit 0 = bitmapplagret på
    public const uint Bitmap = 0x04;    // L  RW  framebufferns adress i RAM
    public const uint Width = 0x08;     // W  R   bredd i aktuellt läge
    public const uint Height = 0x0A;    // W  R   höjd i aktuellt läge
    public const uint Backdrop = 0x0C;  // L  RW  bakgrundsfärg $00RRGGBB

    // Tile-lager n på TileBase + n · TileStride
    public const uint TileBase = 0x100;
    public const uint TileStride = 0x20;
    public const uint TCtrl = 0x00;     // W  bit 0 = på, bit 1 = tiles 16×16 (annars 8×8)
    public const uint TMapWidth = 0x02; // W  kartans bredd i tiles, 1–256
    public const uint TMapHeight = 0x04;// W  kartans höjd i tiles, 1–256
    public const uint TMap = 0x08;      // L  kartans adress: ett word per tile
    public const uint TTiles = 0x0C;    // L  tilegrafikens adress
    public const uint TScrollX = 0x10;  // L  scroll i pixlar (med tecken)
    public const uint TScrollY = 0x14;  // L

    public const uint Palette = 0x1000; // 256 × L  $AARRGGBB

    // Sprite n på SpriteBase + n · SpriteStride
    public const uint SpriteBase = 0x2000;
    public const uint SpriteStride = 0x20;
    public const uint SCtrl = 0x00;     // W  bit 0 = på, bit 1 = spegla vågrätt, bit 2 = lodrätt, bit 4–5 = prioritet
    public const uint SAlpha = 0x02;    // W  genomskinlighet 0 (ogenomskinlig) – 255
    public const uint SX = 0x04;        // L  vänsterkant, pixlar 16.16
    public const uint SY = 0x08;        // L  överkant, pixlar 16.16
    public const uint SImage = 0x0C;    // L  bildens adress, 8 bitar per pixel, rad för rad
    public const uint SWidth = 0x10;    // W  1–64
    public const uint SHeight = 0x12;   // W  1–64
    public const uint SScaleX = 0x14;   // L  16.16, 0 räknas som 1,0
    public const uint SScaleY = 0x18;   // L  16.16, 0 räknas som 1,0
    public const uint SAngle = 0x1C;    // W  vridning medurs, 65536 = ett varv

    public const int Sprites = 256;
    public const int TileLayers = 2;
    public const int MaxSpriteSize = 64;

    public const int MaxWidth = 1280;
    public const int MaxHeight = 720;

    public const ushort ControlBitmapOn = 1;
    public const ushort TileOn = 1, TileSize16 = 2;
    public const ushort SpriteOn = 1, SpriteFlipX = 2, SpriteFlipY = 4;
    public const ushort MapFlipX = 0x1000, MapFlipY = 0x2000;

    private static readonly (int W, int H, int Bpp)[] Modes =
    [
        (320, 180, 1),
        (640, 360, 1),
        (640, 360, 2),
        (1280, 720, 1),
    ];

    private readonly byte[] _regs = new byte[SpriteBase + Sprites * SpriteStride];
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

    private uint U16(uint reg) => BigEndianMemory.Read(_regs, (int)reg, 2);
    private uint U32(uint reg) => BigEndianMemory.Read(_regs, (int)reg, 4);

    /// <summary>
    /// Ritar aktuell bild som ARGB8888 till <paramref name="output"/>
    /// (minst <see cref="ScreenWidth"/> × <see cref="ScreenHeight"/> pixlar, radlängd = bredd).
    /// </summary>
    public void Render(byte[] ram, Span<uint> output)
    {
        var (w, h, _) = Modes[CurrentMode];
        var pixels = output[..(w * h)];
        for (var i = 0; i < 256; i++)
            _palette[i] = U32(Palette + (uint)i * 4);

        pixels.Fill(0xFF00_0000 | (U32(Backdrop) & 0xFF_FFFF));
        DrawSprites(ram, pixels, w, h, 0);
        DrawBitmap(ram, pixels, w, h);
        DrawSprites(ram, pixels, w, h, 1);
        DrawTiles(ram, pixels, w, h, 1);
        DrawSprites(ram, pixels, w, h, 2);
        DrawTiles(ram, pixels, w, h, 0);
        DrawSprites(ram, pixels, w, h, 3);
    }

    private void DrawBitmap(byte[] ram, Span<uint> pixels, int w, int h)
    {
        var bpp = Modes[CurrentMode].Bpp;
        var on = (U16(Control) & ControlBitmapOn) != 0;
        var address = U32(Bitmap);
        var bytes = (long)w * h * bpp;
        if (!on || address + bytes > ram.Length) return;

        var src = ram.AsSpan((int)address, (int)bytes);
        if (bpp == 1)
        {
            for (var i = 0; i < pixels.Length; i++)
                pixels[i] = 0xFF00_0000 | _palette[src[i]];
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

    private void DrawTiles(byte[] ram, Span<uint> pixels, int w, int h, int layer)
    {
        var regs = TileBase + (uint)layer * TileStride;
        var ctrl = U16(regs + TCtrl);
        if ((ctrl & TileOn) == 0) return;

        var size = (ctrl & TileSize16) != 0 ? 16 : 8;
        var shift = size == 16 ? 4 : 3;
        var mapW = (int)Math.Clamp(U16(regs + TMapWidth), 1, 256);
        var mapH = (int)Math.Clamp(U16(regs + TMapHeight), 1, 256);
        var map = U32(regs + TMap);
        var tiles = U32(regs + TTiles);
        if (map + (long)mapW * mapH * 2 > ram.Length) return;

        var pixW = mapW * size;
        var pixH = mapH * size;
        var scrollX = (int)U32(regs + TScrollX);
        var scrollY = (int)U32(regs + TScrollY);
        var tileBytes = size * size;

        for (var y = 0; y < h; y++)
        {
            var my = Mod(y + scrollY, pixH);
            var row = map + (my >> shift) * mapW * 2;
            var ty = my & (size - 1);
            var line = pixels.Slice(y * w, w);
            for (var x = 0; x < w; x++)
            {
                var mx = Mod(x + scrollX, pixW);
                var at = row + (mx >> shift) * 2;
                var entry = ram[at] << 8 | ram[at + 1];
                var tx = mx & (size - 1);
                var py = ty;
                if ((entry & MapFlipX) != 0) tx = size - 1 - tx;
                if ((entry & MapFlipY) != 0) py = size - 1 - py;
                var src = tiles + (long)(entry & 0xFFF) * tileBytes + py * size + tx;
                if (src >= ram.Length) continue;
                var index = ram[src];
                if (index != 0)
                    line[x] = Blend(line[x], _palette[index], 255);
            }
        }
    }

    private void DrawSprites(byte[] ram, Span<uint> pixels, int w, int h, int priority)
    {
        for (var n = 0; n < Sprites; n++)
        {
            var regs = SpriteBase + (uint)n * SpriteStride;
            var ctrl = U16(regs + SCtrl);
            if ((ctrl & SpriteOn) == 0 || ((ctrl >> 4) & 3) != priority) continue;

            var sw = (int)Math.Clamp(U16(regs + SWidth), 1, MaxSpriteSize);
            var sh = (int)Math.Clamp(U16(regs + SHeight), 1, MaxSpriteSize);
            var image = U32(regs + SImage);
            if (image + (long)sw * sh > ram.Length) continue;
            var opacity = 255 - (int)Math.Min(U16(regs + SAlpha), 255u);
            if (opacity == 0) continue;

            var scaleX = Scale(U32(regs + SScaleX));
            var scaleY = Scale(U32(regs + SScaleY));
            var angle = U16(regs + SAngle) * (2 * Math.PI / 65536);
            var cos = Math.Cos(angle);
            var sin = Math.Sin(angle);
            var flipX = (ctrl & SpriteFlipX) != 0;
            var flipY = (ctrl & SpriteFlipY) != 0;

            // Vrids och skalas runt mitten; X och Y är vänster- och överkanten utan skalning
            var cx = (int)U32(regs + SX) / 65536.0 + sw / 2.0;
            var cy = (int)U32(regs + SY) / 65536.0 + sh / 2.0;
            var radius = 0.5 * Math.Sqrt(sw * scaleX * sw * scaleX + sh * scaleY * sh * scaleY) + 1;
            var x0 = Math.Max(0, (int)Math.Floor(cx - radius));
            var x1 = Math.Min(w - 1, (int)Math.Ceiling(cx + radius));
            var y0 = Math.Max(0, (int)Math.Floor(cy - radius));
            var y1 = Math.Min(h - 1, (int)Math.Ceiling(cy + radius));

            for (var y = y0; y <= y1; y++)
            {
                var dy = y + 0.5 - cy;
                var line = pixels.Slice(y * w, w);
                for (var x = x0; x <= x1; x++)
                {
                    var dx = x + 0.5 - cx;
                    var u = (dx * cos + dy * sin) / scaleX + sw / 2.0;
                    var v = (dy * cos - dx * sin) / scaleY + sh / 2.0;
                    if (u < 0 || v < 0 || u >= sw || v >= sh) continue;
                    var iu = (int)u;
                    var iv = (int)v;
                    if (flipX) iu = sw - 1 - iu;
                    if (flipY) iv = sh - 1 - iv;
                    var index = ram[image + iv * sw + iu];
                    if (index != 0)
                        line[x] = Blend(line[x], _palette[index], opacity);
                }
            }
        }
    }

    private static double Scale(uint reg) => reg == 0 ? 1.0 : Math.Max(1.0 / 256, (int)reg / 65536.0);

    private static int Mod(int a, int n) => (a % n + n) % n;

    /// <summary>Färgen <paramref name="src"/> ($AARRGGBB) över <paramref name="dst"/>, med extra täckning 0–255.</summary>
    private static uint Blend(uint dst, uint src, int opacity)
    {
        var a = (int)(src >> 24) * opacity / 255;
        if (a == 0) return dst;
        if (a == 255) return 0xFF00_0000 | src;
        var r = Mix((int)(dst >> 16) & 0xFF, (int)(src >> 16) & 0xFF, a);
        var g = Mix((int)(dst >> 8) & 0xFF, (int)(src >> 8) & 0xFF, a);
        var b = Mix((int)dst & 0xFF, (int)src & 0xFF, a);
        return 0xFF00_0000 | (uint)(r << 16 | g << 8 | b);
    }

    private static int Mix(int d, int s, int a) => (s * a + d * (255 - a) + 127) / 255;
}
