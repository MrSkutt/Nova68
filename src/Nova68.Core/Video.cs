namespace Nova68.Core;

/// <summary>
/// Videokretsen på $FF01 0000: bitmapplagret, två tile-lager och 256 sprites,
/// lagda ovanpå varandra, och radlistan ("copper") som kan ändra vilket register
/// som helst mitt i bilden. Se docs/registers.md.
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
/// <para>
/// Bilden ritas rad för rad. Före varje rad utförs radlistans poster för den raden.
/// De skriver i en arbetskopia av registren, så CPU:ns register ändras inte.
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
    public const uint Copper = 0x10;    // L  RW  radlistans adress i RAM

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
    public const ushort ControlCopperOn = 2;

    public const ushort CopperEnd = 0xFFFF;   // raden som avslutar listan
    public const ushort CopperWord = 0x4000;  // i registerordet: skriv värdet som word
    public const int CopperMaxEntries = 8192; // per bildruta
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
    private readonly byte[] _work = new byte[SpriteBase + Sprites * SpriteStride];
    private readonly uint[] _palette = new uint[256];
    private readonly SpriteState[] _sprites = new SpriteState[Sprites];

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

    // Under ritningen läses arbetskopian, som radlistan skriver i
    private uint U16(uint reg) => BigEndianMemory.Read(_work, (int)reg, 2);
    private uint U32(uint reg) => BigEndianMemory.Read(_work, (int)reg, 4);

    /// <summary>
    /// Ritar aktuell bild som ARGB8888 till <paramref name="output"/>
    /// (minst <see cref="ScreenWidth"/> × <see cref="ScreenHeight"/> pixlar, radlängd = bredd).
    /// </summary>
    public void Render(byte[] ram, Span<uint> output)
    {
        var (w, h, _) = Modes[CurrentMode];
        _regs.CopyTo(_work, 0);
        for (var i = 0; i < 256; i++)
            _palette[i] = U32(Palette + (uint)i * 4);
        for (var n = 0; n < Sprites; n++)
            _sprites[n].Update(this, n);

        var copper = (U16(Control) & ControlCopperOn) != 0 ? U32(Copper) : 0;
        var entries = copper != 0 ? 0 : CopperMaxEntries;

        for (var y = 0; y < h; y++)
        {
            // Radlistans poster för den här raden
            while (entries < CopperMaxEntries && copper + 8 <= ram.Length)
            {
                var line = ram[copper] << 8 | ram[copper + 1];
                if (line == CopperEnd || line > y) break;
                var reg = (uint)(ram[copper + 2] << 8 | ram[copper + 3]);
                var value = BigEndianMemory.Read(ram, (int)copper + 4, 4);
                CopperWrite(reg, value);
                copper += 8;
                entries++;
            }

            var row = output.Slice(y * w, w);
            row.Fill(0xFF00_0000 | (U32(Backdrop) & 0xFF_FFFF));
            DrawSprites(ram, row, w, h, y, 0);
            DrawBitmap(ram, row, w, h, y);
            DrawSprites(ram, row, w, h, y, 1);
            DrawTiles(ram, row, w, y, 1);
            DrawSprites(ram, row, w, h, y, 2);
            DrawTiles(ram, row, w, y, 0);
            DrawSprites(ram, row, w, h, y, 3);
        }
    }

    private void CopperWrite(uint reg, uint value)
    {
        var word = (reg & CopperWord) != 0;
        var offset = reg & 0x3FFF;
        var size = word ? 2 : 4;
        if (offset > _work.Length - size) return;
        // Grafikläget, storleken och listans egen adress byts inte mitt i bilden
        if (offset < Control || offset is >= Width and < Backdrop || offset is >= Copper and < Copper + 4) return;
        BigEndianMemory.Write(_work, (int)offset, word ? value & 0xFFFF : value, size);

        if (offset >= Palette && offset < Palette + 1024)
        {
            var first = (int)(offset - Palette) / 4;
            var last = (int)(offset + size - 1 - Palette) / 4;
            for (var i = first; i <= Math.Min(last, 255); i++)
                _palette[i] = U32(Palette + (uint)i * 4);
        }
        else if (offset >= SpriteBase)
        {
            var n = (int)((offset - SpriteBase) / SpriteStride);
            _sprites[n].Update(this, n);
        }
    }

    private void DrawBitmap(byte[] ram, Span<uint> row, int w, int h, int y)
    {
        var bpp = Modes[CurrentMode].Bpp;
        if ((U16(Control) & ControlBitmapOn) == 0) return;
        // Rad y i framebuffern som VID_BITMAP pekar på just nu
        var address = U32(Bitmap) + (long)y * w * bpp;
        if (U32(Bitmap) + (long)w * h * bpp > ram.Length || address + w * bpp > ram.Length) return;

        var src = ram.AsSpan((int)address, w * bpp);
        if (bpp == 1)
        {
            for (var x = 0; x < w; x++)
                row[x] = 0xFF00_0000 | _palette[src[x]];
        }
        else
        {
            for (var x = 0; x < w; x++)
            {
                var c = (src[x * 2] << 8) | src[x * 2 + 1]; // RGB565, big endian
                var r = (c >> 11) & 0x1F;
                var g = (c >> 5) & 0x3F;
                var b = c & 0x1F;
                row[x] = 0xFF00_0000
                         | (uint)((r << 3 | r >> 2) << 16)
                         | (uint)((g << 2 | g >> 4) << 8)
                         | (uint)(b << 3 | b >> 2);
            }
        }
    }

    private void DrawTiles(byte[] ram, Span<uint> line, int w, int y, int layer)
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
        var scrollX = (int)U32(regs + TScrollX);
        var my = Mod(y + (int)U32(regs + TScrollY), mapH * size);
        var rowAddr = map + (my >> shift) * mapW * 2;
        var ty = my & (size - 1);
        var tileBytes = size * size;

        for (var x = 0; x < w; x++)
        {
            var mx = Mod(x + scrollX, pixW);
            var at = rowAddr + (mx >> shift) * 2;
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

    private void DrawSprites(byte[] ram, Span<uint> line, int w, int h, int y, int priority)
    {
        for (var n = 0; n < Sprites; n++)
        {
            ref var s = ref _sprites[n];
            if (!s.On || s.Priority != priority || y < s.Y0 || y > s.Y1) continue;
            if (s.Image + (long)s.W * s.H > ram.Length) continue;

            var dy = y + 0.5 - s.Cy;
            for (var x = s.X0; x <= s.X1; x++)
            {
                var dx = x + 0.5 - s.Cx;
                var u = (dx * s.Cos + dy * s.Sin) / s.ScaleX + s.W / 2.0;
                var v = (dy * s.Cos - dx * s.Sin) / s.ScaleY + s.H / 2.0;
                if (u < 0 || v < 0 || u >= s.W || v >= s.H) continue;
                var iu = (int)u;
                var iv = (int)v;
                if (s.FlipX) iu = s.W - 1 - iu;
                if (s.FlipY) iv = s.H - 1 - iv;
                var index = ram[s.Image + iv * s.W + iu];
                if (index != 0)
                    line[x] = Blend(line[x], _palette[index], s.Opacity);
            }
        }
    }

    /// <summary>En sprites register omräknade, så att varje rad slipper göra det.</summary>
    private struct SpriteState
    {
        public bool On, FlipX, FlipY;
        public int Priority, W, H, Opacity, X0, X1, Y0, Y1;
        public uint Image;
        public double Cx, Cy, Cos, Sin, ScaleX, ScaleY;

        public void Update(Video v, int n)
        {
            var regs = SpriteBase + (uint)n * SpriteStride;
            var ctrl = v.U16(regs + SCtrl);
            Opacity = 255 - (int)Math.Min(v.U16(regs + SAlpha), 255u);
            On = (ctrl & SpriteOn) != 0 && Opacity > 0;
            if (!On) return;
            Priority = (int)(ctrl >> 4) & 3;
            FlipX = (ctrl & SpriteFlipX) != 0;
            FlipY = (ctrl & SpriteFlipY) != 0;
            W = (int)Math.Clamp(v.U16(regs + SWidth), 1, MaxSpriteSize);
            H = (int)Math.Clamp(v.U16(regs + SHeight), 1, MaxSpriteSize);
            Image = v.U32(regs + SImage);
            ScaleX = Scale(v.U32(regs + SScaleX));
            ScaleY = Scale(v.U32(regs + SScaleY));
            var angle = v.U16(regs + SAngle) * (2 * Math.PI / 65536);
            Cos = Math.Cos(angle);
            Sin = Math.Sin(angle);
            // Vrids och skalas runt mitten; X och Y är vänster- och överkanten utan skalning
            Cx = (int)v.U32(regs + SX) / 65536.0 + W / 2.0;
            Cy = (int)v.U32(regs + SY) / 65536.0 + H / 2.0;
            var radius = 0.5 * Math.Sqrt(W * ScaleX * W * ScaleX + H * ScaleY * H * ScaleY) + 1;
            var (sw, sh) = (v.ScreenWidth, v.ScreenHeight);
            X0 = Math.Max(0, (int)Math.Floor(Cx - radius));
            X1 = Math.Min(sw - 1, (int)Math.Ceiling(Cx + radius));
            Y0 = Math.Max(0, (int)Math.Floor(Cy - radius));
            Y1 = Math.Min(sh - 1, (int)Math.Ceiling(Cy + radius));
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
