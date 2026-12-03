using System.Text;

namespace Nova68.Core;

/// <summary>
/// Fil- och värd-gränssnittet på $FF05 0000. En mapp på värddatorn monteras
/// som enhet, och programmet når den med enkla kommandon. Sökvägar kan inte
/// peka ut ur mappen. Se docs/registers.md.
/// </summary>
/// <remarks>
/// Kommandot körs direkt när det skrivs till <see cref="Command"/>, och svaret
/// finns sedan i <see cref="Result"/>. Strängar och buffertar läses och skrivs
/// direkt i RAM.
/// </remarks>
public sealed class HostInterface : IDevice, IDisposable
{
    public const uint Command = 0x00; // L  W   kommandot som ska köras
    public const uint Arg0 = 0x04;    // L  RW
    public const uint Arg1 = 0x08;    // L  RW
    public const uint Arg2 = 0x0C;    // L  RW
    public const uint Result = 0x10;  // L  R   svar, negativt = fel

    public const uint CmdOpen = 1;     // Arg0 = sökväg, Arg1 = läge → handtag
    public const uint CmdClose = 2;    // Arg0 = handtag
    public const uint CmdRead = 3;     // Arg0 = handtag, Arg1 = buffert, Arg2 = längd → antal byte
    public const uint CmdWrite = 4;    // Arg0 = handtag, Arg1 = buffert, Arg2 = längd → antal byte
    public const uint CmdSeek = 5;     // Arg0 = handtag, Arg1 = position, Arg2 = varifrån → ny position
    public const uint CmdBootPath = 6; // Arg0 = buffert, Arg1 = buffertens storlek → längd, 0 = inget

    public const uint ModeRead = 0;
    public const uint ModeWrite = 1;     // skapa eller töm
    public const uint ModeReadWrite = 2; // befintlig fil
    public const uint ModeAppend = 3;    // skapa om den saknas, skriv i slutet

    public const int ErrNotFound = -1;
    public const int ErrBadHandle = -2;
    public const int ErrAccess = -3;
    public const int ErrTooManyFiles = -4;
    public const int ErrIo = -5;
    public const int ErrBadArgument = -6;
    public const int ErrNoDrive = -7;
    public const int ErrBadCommand = -8;

    public const int MaxFiles = 16;
    private const int MaxPath = 1024;

    private readonly byte[] _ram;
    private readonly FileStream?[] _files = new FileStream?[MaxFiles + 1]; // handtag 1–16
    private uint _arg0, _arg1, _arg2;
    private int _result;
    private string? _root;

    public HostInterface(byte[] ram) => _ram = ram;

    /// <summary>Mappen som är monterad som enhet, eller null.</summary>
    public string? Root => _root;

    /// <summary>Programmet som ROM:en startar vid uppstart, relativt <see cref="Root"/>.</summary>
    public string? BootPath { get; set; }

    public void Mount(string? folder)
    {
        CloseAll();
        _root = folder is null ? null : Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
    }

    public void Reset()
    {
        CloseAll();
        _arg0 = _arg1 = _arg2 = 0;
        _result = 0;
    }

    public uint Read(uint offset, int size)
    {
        uint reg = offset & ~3u;
        uint value = reg switch
        {
            Arg0 => _arg0,
            Arg1 => _arg1,
            Arg2 => _arg2,
            Result => (uint)_result,
            _ => 0,
        };
        return SubRegister(value, offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        uint reg = offset & ~3u;
        switch (reg)
        {
            case Arg0: _arg0 = Merge(_arg0, offset, value, size); break;
            case Arg1: _arg1 = Merge(_arg1, offset, value, size); break;
            case Arg2: _arg2 = Merge(_arg2, offset, value, size); break;
            case Command: _result = Execute(Merge(0, offset, value, size)); break;
        }
    }

    private int Execute(uint command)
    {
        try
        {
            return command switch
            {
                CmdOpen => Open(_arg0, _arg1),
                CmdClose => Close(_arg0),
                CmdRead => Transfer(_arg0, _arg1, _arg2, write: false),
                CmdWrite => Transfer(_arg0, _arg1, _arg2, write: true),
                CmdSeek => Seek(_arg0, (int)_arg1, _arg2),
                CmdBootPath => WriteString(BootPath ?? "", _arg0, _arg1),
                _ => ErrBadCommand,
            };
        }
        catch (FileNotFoundException) { return ErrNotFound; }
        catch (DirectoryNotFoundException) { return ErrNotFound; }
        catch (UnauthorizedAccessException) { return ErrAccess; }
        catch (IOException) { return ErrIo; }
    }

    private int Open(uint pathAddress, uint mode)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;

        var handle = Array.FindIndex(_files, 1, f => f is null);
        if (handle < 0) return ErrTooManyFiles;

        _files[handle] = mode switch
        {
            ModeRead => new FileStream(full, FileMode.Open, FileAccess.Read, FileShare.ReadWrite),
            ModeWrite => new FileStream(full, FileMode.Create, FileAccess.Write, FileShare.Read),
            ModeReadWrite => new FileStream(full, FileMode.Open, FileAccess.ReadWrite, FileShare.Read),
            ModeAppend => new FileStream(full, FileMode.Append, FileAccess.Write, FileShare.Read),
            _ => null,
        };
        return _files[handle] is null ? ErrBadArgument : handle;
    }

    private int Close(uint handle)
    {
        if (File(handle) is not { } f) return ErrBadHandle;
        f.Dispose();
        _files[handle] = null;
        return 0;
    }

    private int Transfer(uint handle, uint address, uint length, bool write)
    {
        if (File(handle) is not { } f) return ErrBadHandle;
        if (length > int.MaxValue || address > _ram.Length || length > _ram.Length - address) return ErrBadArgument;
        if (write ? !f.CanWrite : !f.CanRead) return ErrAccess;

        var span = _ram.AsSpan((int)address, (int)length);
        if (write)
        {
            f.Write(span);
            return span.Length;
        }

        var total = 0;
        while (total < span.Length && f.Read(span[total..]) is var n and > 0)
            total += n;
        return total;
    }

    private int Seek(uint handle, int offset, uint origin)
    {
        if (File(handle) is not { } f) return ErrBadHandle;
        if (origin > 2) return ErrBadArgument;
        var position = f.Seek(offset, (SeekOrigin)origin);
        return position > int.MaxValue ? ErrIo : (int)position;
    }

    private FileStream? File(uint handle) => handle is >= 1 and <= MaxFiles ? _files[handle] : null;

    /// <summary>
    /// Gör en sökväg på maskinen till en sökväg på värden. Både / och \ fungerar som
    /// avgränsare. Null om den hamnar utanför den monterade mappen.
    /// </summary>
    public string? Resolve(string path)
    {
        if (_root is null || path.Length == 0 || path.Contains(':') || path.Contains('\0')) return null;
        var parts = path.Split('/', '\\', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0) return null;
        var full = Path.GetFullPath(Path.Combine([_root, .. parts]));
        return full.StartsWith(_root + Path.DirectorySeparatorChar, StringComparison.Ordinal) ? full : null;
    }

    private string? ReadString(uint address)
    {
        if (address >= _ram.Length) return null;
        var span = _ram.AsSpan((int)address, (int)Math.Min(MaxPath, _ram.Length - address));
        var end = span.IndexOf((byte)0);
        return end < 0 ? null : Encoding.UTF8.GetString(span[..end]);
    }

    private int WriteString(string text, uint address, uint size)
    {
        var bytes = Encoding.UTF8.GetBytes(text);
        if (bytes.Length == 0) return 0;
        if (size < bytes.Length + 1 || address > _ram.Length || size > _ram.Length - address) return ErrBadArgument;
        bytes.CopyTo(_ram.AsSpan((int)address));
        _ram[address + bytes.Length] = 0;
        return bytes.Length;
    }

    private static uint SubRegister(uint value, uint offset, int size)
    {
        var shift = (4 - (int)(offset & 3) - size) * 8;
        return shift < 0 ? 0 : (value >> shift) & (size == 4 ? 0xFFFF_FFFF : (1u << (size * 8)) - 1);
    }

    private static uint Merge(uint current, uint offset, uint value, int size)
    {
        var shift = (4 - (int)(offset & 3) - size) * 8;
        if (shift < 0) return current;
        var mask = (size == 4 ? 0xFFFF_FFFF : (1u << (size * 8)) - 1) << shift;
        return (current & ~mask) | ((value << shift) & mask);
    }

    private void CloseAll()
    {
        for (var i = 0; i < _files.Length; i++)
        {
            _files[i]?.Dispose();
            _files[i] = null;
        }
    }

    public void Dispose() => CloseAll();
}
