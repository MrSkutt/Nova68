using System.Collections;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// A saved state: the whole machine at one moment, to go back to. The CPU's registers, the
/// RAM that is in use, and everything the chips keep (their registers, the sound's voices,
/// envelopes, filters and echoes, the timer, the blitter, the open files' places), packed.
/// Loading it puts the machine back exactly where it was, so the program carries on as if
/// nothing had happened, also between two instructions where the debugger stopped.
/// </summary>
public sealed partial class Machine
{
    private static ReadOnlySpan<byte> Magic => "N68STATE"u8;
    private const int StateVersion = 1;
    private const int Page = 4096;
    private const int EndMark = 0x21444E45;   // "END!": the state was read to its end

    /// <summary>The machine as it is now, as bytes for <see cref="LoadState"/> (or a file).</summary>
    public byte[] SaveState()
    {
        var output = new MemoryStream();
        output.Write(Magic);
        using (var head = new BinaryWriter(output, Encoding.UTF8, leaveOpen: true))
        {
            head.Write(StateVersion);
            head.Write(StateLayout);
            head.Write(Audio.SampleRate);
            head.Write(Bus.Ram.Length);
        }
        var body = new MemoryStream();
        using (var w = new BinaryWriter(body, Encoding.UTF8, leaveOpen: true))
        {
            var cpu = Cpu.SaveState();
            w.Write(cpu.Length);
            w.Write(cpu);
            w.Write(_inFrame);
            w.Write(_stopped);
            w.Write(_frameCycles);
            w.Write(_carry);
            w.Write(_sampleBase);
            w.Write(_cycleBase);
            var shared = new object[] { Bus.Ram, Bus.Rom };
            foreach (var part in Parts) StateFields.Write(w, part, shared);
            Host.SaveFiles(w);
            // the RAM, the pages of it that are not all zero
            var ram = Bus.Ram;
            var used = new List<int>();
            for (var p = 0; p < ram.Length / Page; p++)
                if (ram.AsSpan(p * Page, Page).IndexOfAnyExcept((byte)0) >= 0) used.Add(p);
            w.Write(used.Count);
            foreach (var p in used)
            {
                w.Write(p);
                w.Write(ram, p * Page, Page);
            }
            w.Write(EndMark);
        }
        using (var zip = new ZLibStream(output, CompressionLevel.Fastest, leaveOpen: true))
            zip.Write(body.GetBuffer(), 0, (int)body.Length);  // (packed at once: a write at a time is slow)
        return output.ToArray();
    }

    /// <summary>
    /// Puts the machine back as <paramref name="state"/> has it. Throws <see cref="InvalidDataException"/>
    /// if it is not a saved state of this kind of machine (another version of Nova 68, another
    /// sound rate); the machine is then as it was.
    /// </summary>
    public void LoadState(ReadOnlySpan<byte> state)
    {
        if (state.Length < Magic.Length + 16 || !state[..Magic.Length].SequenceEqual(Magic))
            throw new InvalidDataException("Not a saved state of Nova 68.");
        using var input = new MemoryStream(state[Magic.Length..].ToArray());
        using (var head = new BinaryReader(input, Encoding.UTF8, leaveOpen: true))
        {
            if (head.ReadInt32() != StateVersion || head.ReadInt64() != StateLayout)
                throw new InvalidDataException("The state was saved by another version of Nova 68.");
            if (head.ReadInt32() != Audio.SampleRate || head.ReadInt32() != Bus.Ram.Length)
                throw new InvalidDataException("The state was saved by a machine with another sound rate or memory.");
        }
        byte[] body;
        try
        {
            using var zip = new ZLibStream(input, CompressionMode.Decompress);
            using var all = new MemoryStream();
            zip.CopyTo(all);
            body = all.ToArray();
        }
        catch (InvalidDataException e)
        {
            throw new InvalidDataException("The saved state is damaged.", e);
        }
        // If anything in it is wrong, the machine goes back to how it was
        var before = SaveState();
        try
        {
            Apply(body);
        }
        catch (Exception e) when (e is EndOfStreamException or InvalidDataException or ArgumentException or IndexOutOfRangeException)
        {
            Apply(Unpack(before));
            throw new InvalidDataException("The saved state is damaged.", e);
        }
    }

    // The packed part of a state of this machine, unpacked
    private static byte[] Unpack(byte[] state)
    {
        using var input = new MemoryStream(state, Magic.Length + 20, state.Length - Magic.Length - 20);
        using var zip = new ZLibStream(input, CompressionMode.Decompress);
        using var all = new MemoryStream();
        zip.CopyTo(all);
        return all.ToArray();
    }

    private void Apply(byte[] state)
    {
        using var body = new BinaryReader(new MemoryStream(state));
        Cpu.LoadState(body.ReadBytes(body.ReadInt32()));
        _inFrame = body.ReadBoolean();
        _stopped = body.ReadBoolean();
        _frameCycles = body.ReadInt32();
        _carry = body.ReadInt32();
        _sampleBase = body.ReadInt64();
        _cycleBase = body.ReadInt64();
        var shared = new object[] { Bus.Ram, Bus.Rom };
        foreach (var part in Parts) StateFields.Read(body, part, shared);
        Host.LoadFiles(body);
        var ram = Bus.Ram;
        Array.Clear(ram);
        Bus.Written.All = true;
        for (var n = body.ReadInt32(); n > 0; n--)
        {
            var p = body.ReadInt32();
            if ((uint)p >= ram.Length / Page) throw new InvalidDataException("A page outside the RAM.");
            body.BaseStream.ReadExactly(ram, p * Page, Page);
        }
        if (body.ReadInt32() != EndMark) throw new InvalidDataException("The state does not end where it should.");
        Video.Render(Bus.Ram, Screen);                           // the picture as it was
        Pictures++;
    }

    /// <summary>
    /// The machine without its RAM, packed, for rewinding (<see cref="Rewind"/>): the CPU, the chips and
    /// the open files; the large arrays of numbers (the sound's echoes) are not in it but added to
    /// <paramref name="big"/>, in their order, for the rewinding to keep itself.
    /// </summary>
    internal byte[] SaveChips(List<Array> big)
    {
        var raw = _chipsRaw ??= new MemoryStream();
        raw.SetLength(0);
        using (var w = new BinaryWriter(raw, Encoding.UTF8, leaveOpen: true))
        {
            var cpu = Cpu.SaveState();
            w.Write(cpu.Length);
            w.Write(cpu);
            w.Write(_inFrame);
            w.Write(_stopped);
            w.Write(_frameCycles);
            w.Write(_carry);
            w.Write(_sampleBase);
            w.Write(_cycleBase);
            var shared = new object[] { Bus.Ram, Bus.Rom };
            foreach (var part in Parts) StateFields.Write(w, part, shared, big);
            Host.SaveFiles(w);
            w.Write(EndMark);
        }
        var output = new MemoryStream();
        using (var zip = new ZLibStream(output, CompressionLevel.Fastest, leaveOpen: true))
            zip.Write(raw.GetBuffer(), 0, (int)raw.Length);     // (packed at once: a write at a time is slow)
        return output.ToArray();
    }

    private MemoryStream? _chipsRaw;

    /// <summary>
    /// The chips as <see cref="SaveChips"/> kept them; the large arrays are <paramref name="big"/>'s, in
    /// their order, as the rewinding put them back (each in its place again, should another have taken it since).
    /// </summary>
    internal void LoadChips(byte[] packed, IEnumerable<Array> big)
    {
        var raw = new MemoryStream();
        using (var zip = new ZLibStream(new MemoryStream(packed), CompressionMode.Decompress))
            zip.CopyTo(raw);
        raw.Position = 0;
        using var r = new BinaryReader(raw);
        Cpu.LoadState(r.ReadBytes(r.ReadInt32()));
        _inFrame = r.ReadBoolean();
        _stopped = r.ReadBoolean();
        _frameCycles = r.ReadInt32();
        _carry = r.ReadInt32();
        _sampleBase = r.ReadInt64();
        _cycleBase = r.ReadInt64();
        var shared = new object[] { Bus.Ram, Bus.Rom };
        var arrays = new Queue<Array>(big);
        foreach (var part in Parts) StateFields.Read(r, part, shared, arrays);
        if (arrays.Count != 0) throw new InvalidDataException("A large part kept is not in the machine.");
        Host.LoadFiles(r);
        if (r.ReadInt32() != EndMark) throw new InvalidDataException("The kept point does not end where it should.");
        Video.Render(Bus.Ram, Screen);
        Pictures++;
    }

    // The chips whose state is saved field by field (the input is not: the keys held now count)
    private object[] Parts => [System, Video, Audio, Blitter, Host];

    /// <summary>A fingerprint of what a state holds: the fields of every part, so a state from another version is refused.</summary>
    private static readonly long StateLayout = ComputeLayout();

    private static long ComputeLayout()
    {
        var text = new StringBuilder();
        foreach (var t in new[] { typeof(SystemRegisters), typeof(Video), typeof(Audio), typeof(Blitter), typeof(HostInterface) })
            StateFields.Describe(t, text, []);
        return BitConverter.ToInt64(SHA256.HashData(Encoding.UTF8.GetBytes(text.ToString())));
    }
}

/// <summary>
/// Writes and reads every field of an object, and of the objects and arrays it holds, in the
/// order they are declared: numbers, enums, strings, arrays, lists, records and structs.
/// Delegates are left out (they are the machine's wiring, not its state), and so are the
/// arrays shared by all (the RAM and the ROM), the open files (see HostInterface), the sounds the
/// host decodes (HostSounds: a state loaded plays none), and what the computer does for the
/// machine: a page being fetched (a task, its cancelling), what is behind an interface (a
/// connection, a printout watched), a real disk shown (ShownDisk). Those are the framework's own, not the machine's, and a walk
/// through them would not end.
/// </summary>
internal static class StateFields
{
    private const BindingFlags Instance = BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;

    private static readonly System.Collections.Concurrent.ConcurrentDictionary<Type, FieldInfo[]> s_fields = new();

    // A type's fields as they are kept, in the order they are declared (looked up once a type)
    private static FieldInfo[] Fields(Type t) =>
        s_fields.GetOrAdd(t, static t => [.. t.GetFields(Instance).Where(f => !Skipped(f.FieldType)).OrderBy(f => f.MetadataToken)]);

    private static bool Skipped(Type t)
    {
        while (t.IsArray) t = t.GetElementType()!;
        return typeof(Delegate).IsAssignableFrom(t) || t.IsInterface || t == typeof(FileStream)
            || t.Namespace?.StartsWith("System.Threading", StringComparison.Ordinal) == true   // (tasks, their cancelling, locks)
            || t == typeof(object) || t == typeof(HostSounds) || t == typeof(RamPages) || t == typeof(StillPicture) || t == typeof(ShownDisk)
            || t == typeof(FetchedPictures) || t == typeof(ShownPage);
    }

    // How deep a state's objects go, at most: deeper, it is a ring of objects (a type that should have been left out)
    private const int MaxDepth = 64;

    /// <summary>An array of numbers this large (bytes) or more is left to <c>big</c> when one is given (rewinding, which compares it in pieces).</summary>
    public const int BigArray = 1 << 10;

    public static void Write(BinaryWriter w, object o, object[] shared, List<Array>? big = null)
    {
        foreach (var f in Fields(o.GetType()))
            WriteValue(w, f.FieldType, f.GetValue(o), shared, big, 0);
    }

    /// <param name="big">For rewinding: the large arrays, in the order they were written, put in their places.</param>
    public static void Read(BinaryReader r, object o, object[] shared, Queue<Array>? big = null)
    {
        foreach (var f in Fields(o.GetType()))
        {
            var old = f.GetValue(o);
            if (old is not null && shared.Any(s => ReferenceEquals(s, old))) continue;
            var value = ReadValue(r, f.FieldType, old, shared, big);
            if (!ReferenceEquals(value, old) || f.FieldType.IsValueType) f.SetValue(o, value);
        }
    }

    private static bool IsBig(int length, Type element) => IsBlittable(element) && (long)length * Marshal.SizeOf(element) >= BigArray;

    private static void WriteValue(BinaryWriter w, Type t, object? v, object[] shared, List<Array>? big, int depth)
    {
        if (v is not null && shared.Any(s => ReferenceEquals(s, v))) return;
        if (depth > MaxDepth) throw new InvalidOperationException($"A state's objects go round: {t} holds itself.");
        if (Nullable.GetUnderlyingType(t) is { } inner)
        {
            w.Write(v is not null);
            if (v is not null) WriteValue(w, inner, v, shared, big, depth + 1);
            return;
        }
        if (t.IsEnum)
        {
            w.Write(Convert.ToInt64(v));
            return;
        }
        switch (v)
        {
            case bool b: w.Write(b); return;
            case byte b: w.Write(b); return;
            case sbyte b: w.Write(b); return;
            case short s: w.Write(s); return;
            case ushort s: w.Write(s); return;
            case int i: w.Write(i); return;
            case uint i: w.Write(i); return;
            case long l: w.Write(l); return;
            case ulong l: w.Write(l); return;
            case float f: w.Write(f); return;
            case double d: w.Write(d); return;
        }
        if (!t.IsValueType)
        {
            w.Write(v is not null);
            if (v is null) return;
        }
        if (t == typeof(string))
        {
            w.Write((string)v!);
            return;
        }
        if (t.IsArray)
        {
            var array = (Array)v!;
            w.Write(array.Length);
            var element = t.GetElementType()!;
            if (big is not null && IsBig(array.Length, element))
                big.Add(array);                                 // (kept by the rewinding itself)
            else if (IsBlittable(element))
                w.Write(MemoryMarshal.AsBytes(AsSpan(array)));
            else
                foreach (var item in array) WriteValue(w, element, item, shared, big, depth + 1);
            return;
        }
        if (t.IsGenericType && t.GetGenericTypeDefinition() == typeof(List<>))
        {
            var list = (IList)v!;
            w.Write(list.Count);
            foreach (var item in list) WriteValue(w, t.GetGenericArguments()[0], item, shared, big, depth + 1);
            return;
        }
        foreach (var f in Fields(t))
            WriteValue(w, f.FieldType, f.GetValue(v), shared, big, depth + 1);
    }

    private static object? ReadValue(BinaryReader r, Type t, object? old, object[] shared, Queue<Array>? big)
    {
        if (Nullable.GetUnderlyingType(t) is { } inner)
            return r.ReadBoolean() ? ReadValue(r, inner, null, shared, big) : null;
        if (t.IsEnum) return Enum.ToObject(t, r.ReadInt64());
        if (t == typeof(bool)) return r.ReadBoolean();
        if (t == typeof(byte)) return r.ReadByte();
        if (t == typeof(sbyte)) return r.ReadSByte();
        if (t == typeof(short)) return r.ReadInt16();
        if (t == typeof(ushort)) return r.ReadUInt16();
        if (t == typeof(int)) return r.ReadInt32();
        if (t == typeof(uint)) return r.ReadUInt32();
        if (t == typeof(long)) return r.ReadInt64();
        if (t == typeof(ulong)) return r.ReadUInt64();
        if (t == typeof(float)) return r.ReadSingle();
        if (t == typeof(double)) return r.ReadDouble();
        if (!t.IsValueType && !r.ReadBoolean()) return null;
        if (t == typeof(string)) return r.ReadString();
        if (t.IsArray)
        {
            var length = r.ReadInt32();
            var element = t.GetElementType()!;
            if (big is not null && IsBig(length, element))
            {
                // the one the rewinding kept, as it put it back (in its place again if another took it since)
                if (!big.TryDequeue(out var kept) || kept.GetType() != t || kept.Length != length)
                    throw new InvalidDataException("A large part is not the one that was kept.");
                return kept;
            }
            var array = old is Array a && a.Length == length ? a : Array.CreateInstance(element, length);
            if (IsBlittable(element))
                r.BaseStream.ReadExactly(MemoryMarshal.AsBytes(AsSpan(array)));
            else
                for (var i = 0; i < length; i++) array.SetValue(ReadValue(r, element, array.GetValue(i), shared, big), i);
            return array;
        }
        if (t.IsGenericType && t.GetGenericTypeDefinition() == typeof(List<>))
        {
            var list = (IList)(old ?? Activator.CreateInstance(t)!);
            list.Clear();
            var element = t.GetGenericArguments()[0];
            for (var n = r.ReadInt32(); n > 0; n--) list.Add(ReadValue(r, element, null, shared, big));
            return list;
        }
        // a struct, a record or an object: into the one there is, or a new one (what it shares, such as
        // the RAM a chip of a chip reads, as it was: not written either)
        var target = old ?? RuntimeHelpers.GetUninitializedObject(t);
        foreach (var f in Fields(t))
        {
            var before = f.GetValue(target);
            if (before is not null && shared.Any(s => ReferenceEquals(s, before))) continue;
            var value = ReadValue(r, f.FieldType, before, shared, big);
            if (!ReferenceEquals(value, before) || f.FieldType.IsValueType) f.SetValue(target, value);
        }
        return target;
    }

    private static bool IsBlittable(Type t) =>
        t.IsPrimitive && t != typeof(bool) && t != typeof(char) && t != typeof(nint) && t != typeof(nuint);

    // An array of numbers as the span of its elements
    private static Span<byte> AsSpan(Array array) =>
        MemoryMarshal.CreateSpan(ref MemoryMarshal.GetArrayDataReference(array), array.Length * Marshal.SizeOf(array.GetType().GetElementType()!));

    /// <summary>The fields a type's state is made of, as text, for the fingerprint.</summary>
    public static void Describe(Type t, StringBuilder text, HashSet<Type> seen)
    {
        if (!seen.Add(t)) return;
        text.Append(t.FullName).Append('{');
        foreach (var f in Fields(t))
        {
            text.Append(f.Name).Append(':').Append(f.FieldType.FullName).Append(';');
            var inner = f.FieldType.IsArray ? f.FieldType.GetElementType()! : f.FieldType;
            if (Nullable.GetUnderlyingType(inner) is { } u) inner = u;
            if (inner.IsGenericType && inner.GetGenericTypeDefinition() == typeof(List<>)) inner = inner.GetGenericArguments()[0];
            if (!inner.IsPrimitive && !inner.IsEnum && inner != typeof(string)) Describe(inner, text, seen);
        }
        text.Append('}');
    }
}
