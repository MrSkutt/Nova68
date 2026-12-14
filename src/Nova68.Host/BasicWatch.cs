using System.Buffers.Binary;
using System.Globalization;
using System.Text;
using Nova68.Basic;

namespace Nova68.Host;

/// <summary>A Basic variable's value as the debugger shows it. <paramref name="At"/> is where a whole or
/// decimal number is kept (to change it), an array's elements start, or 0; <paramref name="Sizes"/> an
/// array's counts per dimension (null: not an array, or not yet DIMmed).</summary>
public sealed record WatchValue(string Name, string Value, int Type, uint At, int[]? Sizes = null);

/// <summary>An array's elements, as the debugger shows them: the first <paramref name="Values"/>
/// (the last index counting fastest), each of <paramref name="ElementSize"/> bytes from <paramref name="At"/>.</summary>
public sealed record WatchArray(string Name, int Type, int[] Sizes, uint At, int ElementSize, int Count, string[] Values);

/// <summary>
/// Reads a Basic program's variables out of the machine's memory, as the compiler lays them out
/// (<see cref="BasicVariable"/>): its debugger shows them by their names instead of as memory.
/// </summary>
public static class BasicWatch
{
    /// <summary>A text longer than this is shown cut, with "…".</summary>
    public const int TextShown = 200;

    /// <param name="peek">Reads bytes from the machine's memory.</param>
    /// <param name="variables">The variables, their addresses where the program is loaded.</param>
    public static List<WatchValue> Read(Func<uint, int, byte[]> peek, IEnumerable<BasicVariable> variables)
    {
        var values = new List<WatchValue>();
        foreach (var v in variables)
        {
            if (v.Dims > 0)
            {
                var array = Long(peek, v.Address);
                if (Header(peek, array) is not { } h)
                {
                    values.Add(new WatchValue(v.Name, "not DIMmed yet", (int)v.Type, 0));
                    continue;
                }
                values.Add(new WatchValue(v.Name, $"DIM ({string.Join(", ", h.Sizes.Select(n => n - 1))})", (int)v.Type, h.At, h.Sizes));
                continue;
            }
            values.Add(new WatchValue(v.Name, Show(peek, v.Address, v.Type), (int)v.Type, v.Type == BType.Str ? 0 : v.Address));
        }
        return values;
    }

    /// <summary>The elements of array <paramref name="v"/>, the first <paramref name="most"/> of them; null before DIM.</summary>
    public static WatchArray? ReadArray(Func<uint, int, byte[]> peek, BasicVariable v, int most = 65536)
    {
        if (v.Dims == 0 || Header(peek, Long(peek, v.Address)) is not { } h) return null;
        var size = v.Type == BType.Float ? 8 : 4;
        var count = h.Sizes.Aggregate(1L, (a, n) => a * n);
        var shown = (int)Math.Min(count, most);
        var values = new string[shown];
        // Numbers in one read; texts each by their pointer
        var bytes = peek(h.At, shown * size);
        for (var i = 0; i < shown; i++)
        {
            values[i] = v.Type switch
            {
                BType.Int => BinaryPrimitives.ReadInt32BigEndian(bytes.AsSpan(i * 4)).ToString(CultureInfo.InvariantCulture),
                BType.Float => Number(BinaryPrimitives.ReadDoubleBigEndian(bytes.AsSpan(i * 8))),
                _ => Text(peek, BinaryPrimitives.ReadUInt32BigEndian(bytes.AsSpan(i * 4))),
            };
        }
        return new WatchArray(v.Name, (int)v.Type, h.Sizes, h.At, size, (int)Math.Min(count, int.MaxValue), values);
    }

    /// <summary>The indices of element <paramref name="flat"/> of an array with these counts ("2, 3").</summary>
    public static string Indices(int[] sizes, int flat)
    {
        var at = new int[sizes.Length];
        for (var d = sizes.Length - 1; d >= 0; d--)
        {
            at[d] = flat % sizes[d];
            flat /= sizes[d];
        }
        return string.Join(", ", at);
    }

    /// <summary>A decimal number as Basic prints it, more or less: 3.5, 0.1, 1.5E+20.</summary>
    public static string Number(double d) => d.ToString("G15", CultureInfo.InvariantCulture);

    private static string Show(Func<uint, int, byte[]> peek, uint address, BType type) => type switch
    {
        BType.Int => ((int)Long(peek, address)).ToString(CultureInfo.InvariantCulture),
        BType.Float => Number(BinaryPrimitives.ReadDoubleBigEndian(peek(address, 8))),
        _ => Text(peek, Long(peek, address)),
    };

    /// <summary>A text at a string block ([owner.l][bytes.l][UTF-8]), in quotes; 0 is "".</summary>
    private static string Text(Func<uint, int, byte[]> peek, uint block)
    {
        if (block == 0) return "\"\"";
        var length = (int)Math.Min(Long(peek, block + 4), 1 << 20);
        var bytes = peek(block + 8, Math.Min(length, TextShown * 4));
        var text = Encoding.UTF8.GetString(bytes);
        if (text.Length > TextShown || bytes.Length < length) return "\"" + text[..Math.Min(text.Length, TextShown)] + "\"…";
        return "\"" + text + "\"";
    }

    /// <summary>An array's header: its counts per dimension and where its elements start; null if none.</summary>
    private static (int[] Sizes, uint At)? Header(Func<uint, int, byte[]> peek, uint array)
    {
        if (array == 0) return null;
        var dims = Long(peek, array);
        if (dims is 0 or > 8) return null;
        var counts = peek(array + 8, (int)dims * 4);
        var sizes = new int[dims];
        for (var i = 0; i < dims; i++) sizes[i] = (int)BinaryPrimitives.ReadUInt32BigEndian(counts.AsSpan(i * 4));
        return (sizes, array + 8 + dims * 4);
    }

    private static uint Long(Func<uint, int, byte[]> peek, uint address) =>
        BinaryPrimitives.ReadUInt32BigEndian(peek(address, 4));
}
