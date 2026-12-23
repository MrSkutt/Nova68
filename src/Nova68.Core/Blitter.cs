namespace Nova68.Core;

/// <summary>
/// The blitter at $FF02 0000: fills and copies rectangles in RAM, with scaling,
/// flipping, a mask colour and alpha blending. See docs/manual/23-blitter.md.
/// </summary>
/// <remarks>
/// The blitter works alongside the CPU. Writing <see cref="Command"/> takes a copy of
/// the registers and starts the operation; it takes <see cref="CyclesPerPixel"/> CPU
/// cycles per destination pixel. The result lands in RAM when it is done: then the busy
/// bit clears and interrupt level 3 is raised. A new command while the blitter is busy
/// first finishes the previous one at once, so no operation is lost.
/// </remarks>
public sealed class Blitter : IDevice
{
    public const uint Command = 0x00;     // L  W: BLT_FILL or BLT_COPY starts. R: bit 0 = busy
    public const uint Src = 0x04;         // L  source address (top left)
    public const uint SrcStride = 0x08;   // L  bytes per source row
    public const uint Dst = 0x0C;         // L  destination address (top left)
    public const uint DstStride = 0x10;   // L  bytes per destination row
    public const uint Width = 0x14;       // W  destination width in pixels
    public const uint Height = 0x16;      // W  destination height in pixels
    public const uint SrcWidth = 0x18;    // W  source width for scaling, 0 = the same as the destination
    public const uint SrcHeight = 0x1A;   // W  source height for scaling, 0 = the same
    public const uint Format = 0x1C;      // W  0 = 8 bits (palette index), 1 = 16 bits (RGB565), 2 = 24 bits (RGB888)
    public const uint Flags = 0x1E;       // W  FlagMask | FlagBlend | FlagFlipX | FlagFlipY
    public const uint MaskColour = 0x20;  // L  source pixels with this value are skipped (FlagMask)
    public const uint FillColour = 0x24;  // L  the colour BLT_FILL writes
    public const uint Alpha = 0x28;       // W  0–255, how much of the source (FlagBlend, RGB565 only)

    public const uint CmdFill = 1;
    public const uint CmdCopy = 2;

    public const ushort FlagMask = 1, FlagBlend = 2, FlagFlipX = 4, FlagFlipY = 8;
    public const ushort Format8 = 0, Format16 = 1, Format24 = 2;

    /// <summary>Bytes a pixel in the job's format.</summary>
    private int Bpp => Job16(Format) switch { Format16 => 2, Format24 => 3, _ => 1 };

    public const int CyclesPerPixel = 2;
    public const int SetupCycles = 16;
    public const int Level = 3;

    private readonly byte[] _ram;
    private readonly byte[] _regs = new byte[0x2C];
    private readonly byte[] _job = new byte[0x2C];
    private uint[] _source = [];                        // a copy's source, read (kept: as large as the largest yet)
    private uint _jobCommand;

    /// <summary>The CPU cycle counter, since reset (set by <see cref="Machine"/>).</summary>
    public Func<long>? Clock { get; set; }

    /// <summary>Called when an operation starts, so the machine can stop at its end.</summary>
    public event Action? Started;

    /// <summary>Called when an operation is done; the machine raises interrupt level 3.</summary>
    public event Action? Finished;

    public Blitter(byte[] ram) => _ram = ram;

    /// <summary>Where the pages it writes are marked (the machine's <see cref="Bus.Written"/>).</summary>
    public RamPages? Written { get; set; }

    public bool Busy { get; private set; }

    /// <summary>The CPU cycle at which the current operation is done.</summary>
    public long DoneAt { get; private set; }

    public void Reset()
    {
        Array.Clear(_regs);
        Busy = false;
    }

    public uint Read(uint offset, int size)
    {
        if (offset > _regs.Length - (uint)size) return 0;
        BigEndianMemory.Write(_regs, (int)Command, Busy ? 1u : 0u, 4);
        return BigEndianMemory.Read(_regs, (int)offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        if (offset > _regs.Length - (uint)size) return;
        if ((offset & ~3u) == Command)
        {
            var reg = new byte[4];
            BigEndianMemory.Write(reg, (int)(offset & 3), value, size);
            Start(BigEndianMemory.Read(reg, 0, 4));
            return;
        }
        BigEndianMemory.Write(_regs, (int)offset, value, size);
    }

    private void Start(uint command)
    {
        if (command is not (CmdFill or CmdCopy)) return;
        if (Busy) Finish();
        _regs.CopyTo(_job, 0);
        _jobCommand = command;
        var pixels = (long)Job16(Width) * Job16(Height);
        DoneAt = (Clock?.Invoke() ?? 0) + SetupCycles + pixels * CyclesPerPixel;
        Busy = true;
        Started?.Invoke();
    }

    /// <summary>Carries out the current operation and clears the busy bit.</summary>
    public void Finish()
    {
        if (!Busy) return;
        Busy = false;
        if (_jobCommand == CmdFill) Fill();
        else CopyRect();
        Finished?.Invoke();
    }

    private uint Job16(uint reg) => BigEndianMemory.Read(_job, (int)reg, 2);
    private uint Job32(uint reg) => BigEndianMemory.Read(_job, (int)reg, 4);

    private void Fill()
    {
        int w = (int)Job16(Width), h = (int)Job16(Height);
        var bpp = Bpp;
        var dst = (long)Job32(Dst);
        var stride = (long)(int)Job32(DstStride);
        var colour = Job32(FillColour);
        var blend = bpp >= 2 && (Job16(Flags) & FlagBlend) != 0;
        var alpha = (int)Math.Min(Job16(Alpha), 255u);

        for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++)
            Put(dst + y * stride + (long)x * bpp, bpp, colour, blend, alpha);
    }

    private void CopyRect()
    {
        int w = (int)Job16(Width), h = (int)Job16(Height);
        int sw = (int)Job16(SrcWidth), sh = (int)Job16(SrcHeight);
        if (sw == 0) sw = w;
        if (sh == 0) sh = h;
        var bpp = Bpp;
        var flags = Job16(Flags);
        var src = (long)Job32(Src);
        var srcStride = (long)(int)Job32(SrcStride);
        var dst = (long)Job32(Dst);
        var dstStride = (long)(int)Job32(DstStride);
        var mask = (flags & FlagMask) != 0;
        var maskColour = Job32(MaskColour) & bpp switch { 3 => 0xFF_FFFFu, 2 => 0xFFFFu, _ => 0xFFu };
        var blend = bpp >= 2 && (flags & FlagBlend) != 0;
        var alpha = (int)Math.Min(Job16(Alpha), 255u);

        // The source is read before anything is written, so source and destination may overlap
        if (_source.Length < sw * sh) _source = new uint[sw * sh];
        var source = _source;
        for (var y = 0; y < sh; y++)
        for (var x = 0; x < sw; x++)
            source[y * sw + x] = Get(src + y * srcStride + (long)x * bpp, bpp);

        for (var y = 0; y < h; y++)
        {
            var sy = (int)((long)y * sh / h);
            if ((flags & FlagFlipY) != 0) sy = sh - 1 - sy;
            for (var x = 0; x < w; x++)
            {
                var sx = (int)((long)x * sw / w);
                if ((flags & FlagFlipX) != 0) sx = sw - 1 - sx;
                var c = source[sy * sw + sx];
                if (mask && c == maskColour) continue;
                Put(dst + y * dstStride + (long)x * bpp, bpp, c, blend, alpha);
            }
        }
    }

    private uint Get(long address, int bpp)
    {
        if (address < 0 || address + bpp > _ram.Length) return 0;
        return bpp switch
        {
            1 => _ram[address],
            2 => (uint)(_ram[address] << 8 | _ram[address + 1]),
            _ => (uint)(_ram[address] << 16 | _ram[address + 1] << 8 | _ram[address + 2]),
        };
    }

    private void Put(long address, int bpp, uint colour, bool blend, int alpha)
    {
        if (address < 0 || address + bpp > _ram.Length) return;
        if (Written is { } written)
        {
            written.Map[address >> RamPages.Shift] = 1;
            written.Map[(address + bpp - 1) >> RamPages.Shift] = 1;
        }
        if (bpp == 1)
        {
            _ram[address] = (byte)colour;
            return;
        }
        if (bpp == 3)
        {
            var rgb = colour & 0xFF_FFFF;
            if (blend)
                rgb = Blend888(Get(address, 3), rgb, alpha);
            _ram[address] = (byte)(rgb >> 16);
            _ram[address + 1] = (byte)(rgb >> 8);
            _ram[address + 2] = (byte)rgb;
            return;
        }
        var c = colour & 0xFFFF;
        if (blend)
            c = Blend565(Get(address, 2), c, alpha);
        _ram[address] = (byte)(c >> 8);
        _ram[address + 1] = (byte)c;
    }

    /// <summary><paramref name="src"/> over <paramref name="dst"/> with alpha 0–255, channel by channel in RGB888.</summary>
    public static uint Blend888(uint dst, uint src, int alpha)
    {
        static uint Mix(uint d, uint s, int a) => (uint)((s * a + d * (255 - a) + 127) / 255);
        return Mix(dst >> 16 & 255, src >> 16 & 255, alpha) << 16 | Mix(dst >> 8 & 255, src >> 8 & 255, alpha) << 8 | Mix(dst & 255, src & 255, alpha);
    }

    /// <summary><paramref name="src"/> over <paramref name="dst"/> with alpha 0–255, channel by channel in RGB565.</summary>
    public static uint Blend565(uint dst, uint src, int alpha)
    {
        static uint Mix(uint d, uint s, int a) => (uint)((s * a + d * (255 - a) + 127) / 255);
        var r = Mix(dst >> 11 & 0x1F, src >> 11 & 0x1F, alpha);
        var g = Mix(dst >> 5 & 0x3F, src >> 5 & 0x3F, alpha);
        var b = Mix(dst & 0x1F, src & 0x1F, alpha);
        return r << 11 | g << 5 | b;
    }
}
