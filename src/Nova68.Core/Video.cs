namespace Nova68.Core;

/// <summary>
/// The video chip at $FF01 0000: the bitmap layer, two tile layers and 256 sprites,
/// on top of each other, and the line list ("copper") that can change any register
/// in the middle of the picture. See docs/manual/22-video.md.
/// </summary>
/// <remarks>
/// <para>
/// The order from the back: the backdrop colour, sprites with priority 0, the bitmap layer,
/// priority 1, tile layer 1, priority 2, tile layer 0, priority 3. Within the same
/// priority a sprite with a higher number is in front of one with a lower number.
/// </para>
/// <para>
/// Tiles and sprites are 8 bits per pixel with palette indices. Index 0 is transparent,
/// and the palette's alpha blends the colour with what is behind. The bitmap layer is
/// always opaque.
/// </para>
/// <para>
/// The picture is drawn line by line. Before each line, the line list's entries for that line run.
/// They write to a working copy of the registers, so the CPU's registers do not change.
/// </para>
/// </remarks>
public sealed class Video : IDevice
{
    public const uint Mode = 0x00;      // W  RW  graphics mode 0–3
    public const uint Control = 0x02;   // W  RW  bit 0 = bitmap layer on
    public const uint Bitmap = 0x04;    // L  RW  address of the frame buffer in RAM
    public const uint Width = 0x08;     // W  R   width in the current mode
    public const uint Height = 0x0A;    // W  R   height in the current mode
    public const uint Backdrop = 0x0C;  // L  RW  backdrop colour $00RRGGBB
    public const uint Copper = 0x10;    // L  RW  address of the line list in RAM
    public const uint Hit = 0x14;       // L  RW  write a << 16 | b: reads 1 if the visible pixels of sprites a and b overlap
    public const uint Beam = 0x18;      // W  R   the line the picture is being drawn on now (0 at the frame's start)
    public const uint BeamX = 0x1A;     // W  R   where on that line, in pixels
    public const uint Crt = 0x20;       // W  RW  the picture tube: 0 = as the user chose, 1 = off, 2 = on with the six below
    public const uint ScrollX = 0x30;   // L  RW  the bitmap moved this many pixels to the left (signed)
    public const uint Modulo = 0x34;    // L  RW  bytes skipped after each line of the bitmap (of each plane), signed
    public const uint Planes = 0x38;    // W  RW  bitplanes: how many, 1–8 (0 = 8)
    public const uint PlaneStep = 0x3C; // L  RW  bitplanes: bytes from one plane to the next (0 = one plane's size)
    public const uint PlaneScroll = 0x40; // 8 × L  RW  each plane's own scroll, added to ScrollX (signed)
    public const uint PlaneAddress = 0x60; // 8 × L  RW  each plane's own address, 0 = Bitmap + k · PlaneStep
    public const uint CrtValues = 0x22; // 6 × W  percent: scanlines, curvature, mask, vignette, brightness (50–200), softness
    public const uint Frame = 0x2E;     // W  RW  a monitor round the picture: 0 = as the user chose, 1 = none, 2 C64, 3 Atari, 4 TV, 5 VGA

    // Tile layer n at TileBase + n · TileStride
    public const uint TileBase = 0x100;
    public const uint TileStride = 0x20;
    public const uint TCtrl = 0x00;     // W  bit 0 = on, bit 1 = 16×16 tiles (otherwise 8×8)
    public const uint TMapWidth = 0x02; // W  map width in tiles, 1–256
    public const uint TMapHeight = 0x04;// W  map height in tiles, 1–256
    public const uint TMap = 0x08;      // L  address of the map: one word per tile
    public const uint TTiles = 0x0C;    // L  address of the tile graphics
    public const uint TScrollX = 0x10;  // L  scroll in pixels (signed)
    public const uint TScrollY = 0x14;  // L

    public const uint Palette = 0x1000; // 256 × L  $AARRGGBB

    // Sprite n at SpriteBase + n · SpriteStride
    public const uint SpriteBase = 0x2000;
    public const uint SpriteStride = 0x20;
    public const uint SCtrl = 0x00;     // W  bit 0 = on, bit 1 = flip horizontally, bit 2 = vertically, bits 4–5 = priority
    public const uint SAlpha = 0x02;    // W  transparency 0 (opaque) – 255
    public const uint SX = 0x04;        // L  left edge, pixels 16.16
    public const uint SY = 0x08;        // L  top edge, pixels 16.16
    public const uint SImage = 0x0C;    // L  address of the image, 8 bits per pixel, row by row
    public const uint SWidth = 0x10;    // W  1–64
    public const uint SHeight = 0x12;   // W  1–64
    public const uint SScaleX = 0x14;   // L  16.16, 0 counts as 1.0
    public const uint SScaleY = 0x18;   // L  16.16, 0 counts as 1.0
    public const uint SAngle = 0x1C;    // W  clockwise rotation, 65536 = one turn

    public const int Sprites = 256;
    public const int TileLayers = 2;
    public const int MaxSpriteSize = 64;

    public const int MaxWidth = 1280;
    public const int MaxHeight = 720;

    public const ushort ControlBitmapOn = 1;
    public const ushort ControlCopperOn = 2;
    public const ushort ControlPlanes = 4;    // the bitmap is eight bitplanes, one after the other (palette modes)

    public const ushort CopperEnd = 0xFFFF;   // the line that ends the list
    public const ushort CopperWord = 0x4000;  // in the register word: write the value as a word
    public const ushort CopperHPos = 0x8000;  // the register word of a position: the entries after it on the line happen at x = its value
    public const int CopperMaxEntries = 65536; // per frame
    public const ushort TileOn = 1, TileSize16 = 2;
    public const ushort SpriteOn = 1, SpriteFlipX = 2, SpriteFlipY = 4;
    public const ushort MapFlipX = 0x1000, MapFlipY = 0x2000;

    private static readonly (int W, int H, int Bpp)[] Modes =
    [
        (320, 180, 1),
        (640, 360, 1),
        (640, 360, 2),
        (1280, 720, 1),
        (320, 240, 1),      // 4:3
        (640, 480, 1),
        (640, 480, 2),
        (640, 360, 3),      // 7: RGB888, 24 bits
        (640, 480, 3),      // 8
    ];

    private readonly byte[] _regs = new byte[SpriteBase + Sprites * SpriteStride];
    private readonly byte[] _work = new byte[SpriteBase + Sprites * SpriteStride];
    private readonly uint[] _palette = new uint[256];

    // The palette and the backdrop change on the line the beam is on when the CPU writes
    // them, as on the Atari ST: the writes of a frame are kept with their line and replayed
    // while the picture is drawn, from the colours the frame started with.
    private readonly List<(int Line, int X, uint Offset, uint Value, int Size)> _beamWrites = [];
    private readonly byte[] _startColours = new byte[4 + 1024];   // the backdrop, then the palette
    private const int MaxBeamWrites = 65536;

    /// <summary>How far into the frame the CPU is, 0–1 (the machine sets it); null: not timed.</summary>
    public Func<double>? BeamPosition { get; set; }

    /// <summary>The line the beam is on: the share of the frame run, of the picture's lines.</summary>
    public int BeamLine => BeamPosition is { } p ? Math.Clamp((int)(p() * ScreenHeight), 0, ScreenHeight - 1) : 0;

    /// <summary>Where on its line the beam is, in pixels: the line's share of the frame, across the picture.</summary>
    public int BeamColumn
    {
        get
        {
            if (BeamPosition is not { } p) return 0;
            var at = p() * ScreenHeight;
            return Math.Clamp((int)((at - Math.Floor(at)) * ScreenWidth), 0, ScreenWidth - 1);
        }
    }
    private readonly SpriteState[] _sprites = new SpriteState[Sprites];

    public int CurrentMode => BigEndianMemory.Read(_regs, (int)Mode, 2) is var m && m < Modes.Length ? (int)m : 0;
    public int ScreenWidth => Modes[CurrentMode].W;
    public int ScreenHeight => Modes[CurrentMode].H;

    public void Reset()
    {
        Array.Clear(_regs);
        CrtVersion++;
        Array.Clear(_startColours);
        _beamWrites.Clear();
    }

    /// <summary>Counts the program's writes to the picture tube registers (and resets), so the host sees a new wish.</summary>
    public int CrtVersion { get; private set; }

    /// <summary>The program's wish for the picture tube: 0 = none (the user's choice), 1 = off, 2 = on.</summary>
    public int CrtMode => (int)BigEndianMemory.Read(_regs, (int)Crt, 2);

    /// <summary>The program's picture tube, in percent: scanlines, curvature, mask, vignette, brightness, softness.</summary>
    public int FrameMode => (int)BigEndianMemory.Read(_regs, (int)Frame, 2);

    public int[] CrtPercent => [.. Enumerable.Range(0, 6).Select(i => (int)BigEndianMemory.Read(_regs, (int)CrtValues + i * 2, 2))];

    /// <summary>The registers as they are now (for the debugger): mode, tile layers, palette and sprites.</summary>
    public ReadOnlySpan<byte> Registers => _regs;

    /// <summary>The RAM, for the collision test (VID_HIT) between drawing.</summary>
    public byte[]? Ram { get; set; }

    public uint Read(uint offset, int size)
    {
        if (offset > _regs.Length - (uint)size) return 0;
        if (offset == Hit && size == 4)
        {
            var pair = BigEndianMemory.Read(_regs, (int)Hit, 4);
            return SpritesTouch((int)(pair >> 16) & 0xFF, (int)pair & 0xFF) ? 1u : 0u;
        }
        if (offset is >= Beam and < Beam + 4)
        {
            BigEndianMemory.Write(_regs, (int)Beam, (uint)BeamLine, 2);
            BigEndianMemory.Write(_regs, (int)BeamX, (uint)BeamColumn, 2);
        }
        BigEndianMemory.Write(_regs, (int)Width, (uint)ScreenWidth, 2);
        BigEndianMemory.Write(_regs, (int)Height, (uint)ScreenHeight, 2);
        return BigEndianMemory.Read(_regs, (int)offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        if (offset > _regs.Length - (uint)size) return;
        BigEndianMemory.Write(_regs, (int)offset, value, size);
        BigEndianMemory.Write(_regs, (int)Mode, (uint)CurrentMode, 2);
        if (offset < Frame + 2 && offset + size > Crt) CrtVersion++;
        var colour = offset is >= Backdrop and < Backdrop + 4 || offset is >= Palette and < Palette + 1024;
        if (colour && BeamPosition is not null && _beamWrites.Count < MaxBeamWrites)
            _beamWrites.Add((BeamLine, BeamColumn, offset, value, size));
    }

    // While drawing, the working copy is read, which the line list writes to
    private uint U16(uint reg) => BigEndianMemory.Read(_work, (int)reg, 2);
    private uint U32(uint reg) => BigEndianMemory.Read(_work, (int)reg, 4);

    /// <summary>
    /// Whether two sprites have visible (non-zero) pixels on the same screen pixel, as they
    /// would be drawn now: with their size, zoom, rotation and flips, on the screen.
    /// </summary>
    private bool SpritesTouch(int a, int b)
    {
        if (Ram is null || a == b) return false;
        var sa = new SpriteState();
        var sb = new SpriteState();
        sa.Update(this, a, _regs);
        sb.Update(this, b, _regs);
        if (!sa.On || !sb.On) return false;
        int x0 = Math.Max(sa.X0, sb.X0), x1 = Math.Min(sa.X1, sb.X1);
        int y0 = Math.Max(sa.Y0, sb.Y0), y1 = Math.Min(sa.Y1, sb.Y1);
        for (var y = y0; y <= y1; y++)
            for (var x = x0; x <= x1; x++)
                if (SpritePixel(Ram, sa, x, y) != 0 && SpritePixel(Ram, sb, x, y) != 0)
                    return true;
        return false;
    }

    /// <summary>The sprite's colour index at the screen pixel, 0 if it is outside or see-through.</summary>
    private static int SpritePixel(byte[] ram, in SpriteState s, int x, int y)
    {
        if (s.Image + (long)s.W * s.H > ram.Length) return 0;
        var dx = x + 0.5 - s.Cx;
        var dy = y + 0.5 - s.Cy;
        var u = (dx * s.Cos + dy * s.Sin) / s.ScaleX + s.W / 2.0;
        var v = (dy * s.Cos - dx * s.Sin) / s.ScaleY + s.H / 2.0;
        if (u < 0 || v < 0 || u >= s.W || v >= s.H) return 0;
        var iu = (int)u;
        var iv = (int)v;
        if (s.FlipX) iu = s.W - 1 - iu;
        if (s.FlipY) iv = s.H - 1 - iv;
        return ram[s.Image + iv * s.W + iu];
    }

    private readonly StillPicture _still = new();       // (not in a saved state: StateFields leaves it out)

    /// <summary>What the last picture was drawn from (<see cref="RenderIfChanged"/>).</summary>
    public StillPicture Still => _still;

    /// <summary>
    /// Draws the picture (<see cref="Render"/>) unless it would be the one drawn last again, which
    /// <paramref name="output"/> then still has. → whether it was drawn.
    /// </summary>
    public bool RenderIfChanged(byte[] ram, uint[] output)
    {
        var quiet = ColoursQuiet();
        if (quiet && _still.Same(ram, _regs))
        {
            _beamWrites.Clear();
            return false;
        }
        _still.Begin();
        Draw(ram, output);
        _still.End(ram, _regs, quiet);
        return true;
    }

    // Whether the CPU's colour writes in the frame (if any) changed nothing: each the colour that was there. (With a
    // line list, which may have changed it on the way down, they do.)
    private bool ColoursQuiet()
    {
        if (_beamWrites.Count == 0) return true;
        if ((BigEndianMemory.Read(_regs, (int)Control, 2) & ControlCopperOn) != 0) return false;
        foreach (var (_, _, offset, value, size) in _beamWrites)
        {
            // (the backdrop's four bytes, then the palette's)
            var at = offset >= Palette ? (int)(offset - Palette) + 4 : (int)(offset - Backdrop);
            if (at + size > (offset >= Palette ? _startColours.Length : 4)) return false;
            if (BigEndianMemory.Read(_startColours, at, size) != (size == 4 ? value : value & (1u << size * 8) - 1)) return false;
        }
        return true;
    }

    /// <summary>
    /// Draws the current picture as ARGB8888 to <paramref name="output"/>
    /// (at least <see cref="ScreenWidth"/> × <see cref="ScreenHeight"/> pixels, line length = width).
    /// </summary>
    public void Render(byte[] ram, Span<uint> output)
    {
        _still.Forget();                                // (it may not be the machine's own picture)
        Draw(ram, output);
    }

    private void Draw(byte[] ram, Span<uint> output)
    {
        var (w, h, _) = Modes[CurrentMode];
        _regs.CopyTo(_work, 0);
        if (_beamWrites.Count > 0)
        {
            // The colours as the frame started; the writes come back on their lines
            _startColours.AsSpan(0, 4).CopyTo(_work.AsSpan((int)Backdrop));
            _startColours.AsSpan(4).CopyTo(_work.AsSpan((int)Palette));
        }
        var beam = 0;
        for (var i = 0; i < 256; i++)
            _palette[i] = U32(Palette + (uint)i * 4);
        for (var n = 0; n < Sprites; n++)
            _sprites[n].Update(this, n);

        var copper = (U16(Control) & ControlCopperOn) != 0 ? U32(Copper) : 0;
        var entries = copper != 0 ? 0 : CopperMaxEntries;
        var list = copper;

        var midLine = new List<(int X, bool Copper, uint Reg, uint Value, int Size)>();
        for (var y = 0; y < h; y++)
        {
            // The CPU's colour writes made before this line, or at its very start
            while (beam < _beamWrites.Count && (_beamWrites[beam].Line < y || _beamWrites[beam].Line == y && _beamWrites[beam].X == 0))
            {
                var (_, _, offset, value, size) = _beamWrites[beam++];
                BigEndianMemory.Write(_work, (int)offset, value, size);
                RefreshPalette(offset, size);
            }

            // The line list's entries for this line: those after a position happen on the line
            midLine.Clear();
            var at = 0;
            while (entries < CopperMaxEntries && copper + 8 <= ram.Length)
            {
                var line = ram[copper] << 8 | ram[copper + 1];
                if (line == CopperEnd || line > y) break;
                var reg = (uint)(ram[copper + 2] << 8 | ram[copper + 3]);
                var value = BigEndianMemory.Read(ram, (int)copper + 4, 4);
                if ((reg & CopperHPos) != 0) at = line == y ? (int)Math.Min(value, (uint)w) : 0;
                else if (at == 0) CopperWrite(reg, value);
                else midLine.Add((at, true, reg, value, 0));
                copper += 8;
                entries++;
            }
            // and the CPU's writes made while the beam was on it
            while (beam < _beamWrites.Count && _beamWrites[beam].Line == y)
            {
                var (_, x, offset, value, size) = _beamWrites[beam++];
                midLine.Add((Math.Min(x, w), false, offset, value, size));    // (the mode may have changed since)
            }

            var row = output.Slice(y * w, w);
            FindLineSprites(y);
            if (midLine.Count == 0)
            {
                DrawLine(ram, row, w, h, y, 0, w);
                continue;
            }
            // Changes on the line: drawn in pieces, each with the registers as they are then
            midLine.Sort((a, b) => a.X.CompareTo(b.X));
            var from = 0;
            foreach (var (x, isCopper, reg, value, size) in midLine)
            {
                if (x > from)
                {
                    DrawLine(ram, row, w, h, y, from, x);
                    from = x;
                }
                if (isCopper)
                {
                    CopperWrite(reg, value);
                    if ((reg & 0x3FFF) >= SpriteBase) FindLineSprites(y);
                }
                else
                {
                    BigEndianMemory.Write(_work, (int)reg, value, size);
                    RefreshPalette(reg, size);
                }
            }
            if (from < w) DrawLine(ram, row, w, h, y, from, w);
        }

        if (_still.Noting && list != 0) _still.Read(list, copper + 8L - list);     // (the entry it stopped at too)

        // The next frame starts with the colours as they are now
        _regs.AsSpan((int)Backdrop, 4).CopyTo(_startColours);
        _regs.AsSpan((int)Palette, 1024).CopyTo(_startColours.AsSpan(4));
        _beamWrites.Clear();
    }

    // The piece of the line being drawn: [_x0, _x1)
    private int _x0, _x1;
    private readonly int[] _lineSprites = new int[Sprites];
    private int _lineSpriteCount;

    /// <summary>The sprites that are on and cross line y, in their order.</summary>
    private void FindLineSprites(int y)
    {
        _lineSpriteCount = 0;
        for (var n = 0; n < Sprites; n++)
        {
            ref var sp = ref _sprites[n];
            if (!sp.On || y < sp.Y0 || y > sp.Y1) continue;
            _lineSprites[_lineSpriteCount++] = n;
            if (_still.Noting) _still.Read(sp.Image, sp.W * sp.H);
        }
    }

    /// <summary>Line y from x0 to x1 (not included): the backdrop and the layers, back to front.</summary>
    private void DrawLine(byte[] ram, Span<uint> row, int w, int h, int y, int x0, int x1)
    {
        _x0 = x0;
        _x1 = x1;
        row[x0..x1].Fill(0xFF00_0000 | (U32(Backdrop) & 0xFF_FFFF));
        DrawSprites(ram, row, w, h, y, 0);
        DrawBitmap(ram, row, w, h, y);
        DrawSprites(ram, row, w, h, y, 1);
        DrawTiles(ram, row, w, y, 1);
        DrawSprites(ram, row, w, h, y, 2);
        DrawTiles(ram, row, w, y, 0);
        DrawSprites(ram, row, w, h, y, 3);
    }

    private void RefreshPalette(uint offset, int size)
    {
        if (offset < Palette || offset >= Palette + 1024) return;
        var first = (int)(offset - Palette) / 4;
        var last = (int)(offset + size - 1 - Palette) / 4;
        for (var i = first; i <= Math.Min(last, 255); i++)
            _palette[i] = U32(Palette + (uint)i * 4);
    }

    private void CopperWrite(uint reg, uint value)
    {
        var word = (reg & CopperWord) != 0;
        var offset = reg & 0x3FFF;
        var size = word ? 2 : 4;
        if (offset > _work.Length - size) return;
        // The mode, the size and the list's own address do not change mid-picture
        if (offset < Control || offset is >= Width and < Backdrop || offset is >= Copper and < Copper + 4) return;
        BigEndianMemory.Write(_work, (int)offset, word ? value & 0xFFFF : value, size);

        if (offset >= Palette && offset < Palette + 1024)
            RefreshPalette(offset, size);
        else if (offset >= SpriteBase)
        {
            var n = (int)((offset - SpriteBase) / SpriteStride);
            _sprites[n].Update(this, n);
        }
    }

    private void DrawBitmap(byte[] ram, Span<uint> row, int w, int h, int y)
    {
        var bpp = Modes[CurrentMode].Bpp;
        var ctrl = U16(Control);
        if ((ctrl & ControlBitmapOn) == 0) return;
        long scroll = (int)U32(ScrollX), modulo = (int)U32(Modulo);
        if ((ctrl & ControlPlanes) != 0 && bpp == 1)
        {
            DrawPlanes(ram, row, w, h, y, scroll, modulo);
            return;
        }
        // Line y of the frame buffer VID_BITMAP points at right now: each line is the
        // screen's width and the modulo after it, and the line starts the scroll further on
        var address = U32(Bitmap) + y * (w * bpp + modulo) + scroll * bpp;
        if (address < 0 || address + w * bpp > ram.Length) return;
        if (_still.Noting) _still.Read(address, w * bpp);

        var src = ram.AsSpan((int)address, w * bpp);
        switch (bpp)
        {
            case 1:
                for (var x = _x0; x < _x1; x++)
                    row[x] = 0xFF00_0000 | _palette[src[x]];
                break;
            case 2:
                for (var x = _x0; x < _x1; x++)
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
                break;
            default:
                for (var x = _x0; x < _x1; x++)                // RGB888: red, green, blue
                    row[x] = 0xFF00_0000 | (uint)src[x * 3] << 16 | (uint)src[x * 3 + 1] << 8 | src[x * 3 + 2];
                break;
        }
    }

    /// <summary>
    /// The bitmap as bitplanes: plane k (bit k of the colour) a picture of one bit a pixel,
    /// the leftmost pixel in bit 7, the planes one after the other in memory, or each where its
    /// own address says. The scroll moves them pixel by pixel, also within a byte, each plane
    /// with its own scroll on top.
    /// </summary>
    private void DrawPlanes(byte[] ram, Span<uint> row, int w, int h, int y, long scroll, long modulo)
    {
        var planes = (int)U16(Planes) is var n and >= 1 and <= 8 ? n : 8;
        var rowBytes = w / 8 + modulo;
        var step = (int)U32(PlaneStep) is var st and not 0 ? (long)st : rowBytes * h;
        Span<byte> index = stackalloc byte[w];
        index.Clear();
        for (var p = 0; p < planes; p++)
        {
            var own = U32(PlaneAddress + (uint)p * 4);
            var line = (own != 0 ? own : U32(Bitmap) + p * step) + y * rowBytes;
            var planeScroll = scroll + (int)U32(PlaneScroll + (uint)p * 4);
            var bit = (byte)(1 << p);
            if (_still.Noting) _still.Read(line + (_x0 + planeScroll >> 3), (_x1 - 1 + planeScroll >> 3) - (_x0 + planeScroll >> 3) + 1);
            for (var x = _x0; x < _x1; x++)
            {
                var sx = x + planeScroll;
                var at = line + (sx >> 3);
                if (at < 0 || at >= ram.Length) continue;
                if ((ram[at] >> (7 - (int)(sx & 7)) & 1) != 0) index[x] |= bit;
            }
        }
        for (var x = _x0; x < _x1; x++)
            row[x] = 0xFF00_0000 | _palette[index[x]];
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
        if (_still.Noting) _still.Read(rowAddr, mapW * 2);
        var noted = -1L;

        for (var x = _x0; x < _x1; x++)
        {
            var mx = Mod(x + scrollX, pixW);
            var at = rowAddr + (mx >> shift) * 2;
            var entry = ram[at] << 8 | ram[at + 1];
            if (_still.Noting && at != noted)
            {
                noted = at;
                _still.Read(tiles + (long)(entry & 0xFFF) * tileBytes, tileBytes);
            }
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
        for (var k = 0; k < _lineSpriteCount; k++)
        {
            ref var s = ref _sprites[_lineSprites[k]];
            if (s.Priority != priority) continue;
            if (s.Image + (long)s.W * s.H > ram.Length) continue;

            for (int x = Math.Max(s.X0, _x0), end = Math.Min(s.X1, _x1 - 1); x <= end; x++)
            {
                var index = SpritePixel(ram, s, x, y);
                if (index != 0)
                    line[x] = Blend(line[x], _palette[index], s.Opacity);
            }
        }
    }

    /// <summary>A sprite's registers worked out once, so that each line does not have to.</summary>
    private struct SpriteState
    {
        public bool On, FlipX, FlipY;
        public int Priority, W, H, Opacity, X0, X1, Y0, Y1;
        public uint Image;
        public double Cx, Cy, Cos, Sin, ScaleX, ScaleY;

        public void Update(Video v, int n) => Update(v, n, v._work);

        /// <summary>From the registers in <paramref name="from"/>: the working copy while drawing, else the registers.</summary>
        public void Update(Video v, int n, byte[] from)
        {
            var regs = SpriteBase + (uint)n * SpriteStride;
            uint U16(uint r) => BigEndianMemory.Read(from, (int)r, 2);
            uint U32(uint r) => BigEndianMemory.Read(from, (int)r, 4);
            var ctrl = U16(regs + SCtrl);
            Opacity = 255 - (int)Math.Min(U16(regs + SAlpha), 255u);
            On = (ctrl & SpriteOn) != 0 && Opacity > 0;
            if (!On) return;
            Priority = (int)(ctrl >> 4) & 3;
            FlipX = (ctrl & SpriteFlipX) != 0;
            FlipY = (ctrl & SpriteFlipY) != 0;
            W = (int)Math.Clamp(U16(regs + SWidth), 1, MaxSpriteSize);
            H = (int)Math.Clamp(U16(regs + SHeight), 1, MaxSpriteSize);
            Image = U32(regs + SImage);
            ScaleX = Scale(U32(regs + SScaleX));
            ScaleY = Scale(U32(regs + SScaleY));
            var angle = U16(regs + SAngle) * (2 * Math.PI / 65536);
            Cos = Math.Cos(angle);
            Sin = Math.Sin(angle);
            // Rotated and scaled around the centre; X and Y are the left and top edges without scaling
            Cx = (int)U32(regs + SX) / 65536.0 + W / 2.0;
            Cy = (int)U32(regs + SY) / 65536.0 + H / 2.0;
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

    /// <summary>The colour <paramref name="src"/> ($AARRGGBB) over <paramref name="dst"/>, with extra coverage 0–255.</summary>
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
