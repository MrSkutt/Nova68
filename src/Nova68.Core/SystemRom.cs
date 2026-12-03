using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// Den inbyggda system-ROM:en, byggd från rom/nova68.s med vasm.
/// Huvudets fält beskrivs i docs/rom.md.
/// </summary>
public static class SystemRom
{
    public const int SspOffset = 0x00;
    public const int PcOffset = 0x04;
    public const int MagicOffset = 0x08;
    public const int VersionOffset = 0x0C;
    public const int FontOffset = 0x10;
    public const int FreeRamOffset = 0x14;

    public const uint Magic = 0x4E36_3852; // "N68R"

    private const string ResourceName = "Nova68.SystemRom";

    public static byte[] Load()
    {
        using var stream = typeof(SystemRom).Assembly.GetManifestResourceStream(ResourceName)
                           ?? throw new InvalidOperationException("System-ROM:en saknas i Nova68.Core.");
        var image = new byte[stream.Length];
        stream.ReadExactly(image);

        if (image.Length < 0x20 || BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(MagicOffset)) != Magic)
            throw new InvalidDataException("System-ROM:en har inget giltigt huvud.");
        return image;
    }
}
