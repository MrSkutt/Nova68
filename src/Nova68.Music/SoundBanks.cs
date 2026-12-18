using System.Buffers.Binary;
using System.Text;
using System.Text.Json.Nodes;

namespace Nova68.Music;

/// <summary>
/// The sound effect workshop's banks for NovaOS's workshop (HOST_SFXREAD …): a bank (a tracker song whose
/// instruments are the effects, as <c>TRACK SFX</c> reads it) as an image of the effects' numbers that a program
/// edits, written back with what else the file had; an effect's sound as an .n68s to play; a new effect of a kind.
/// The numbers are <see cref="SoundEffect"/>'s, so both workshops make the same instruments of them.
/// <code>
///  0  L  "N68X"            4  W  version (1)        6  W  effects (0–255)       8  L  the JSON's length
/// 32  the effects, Size bytes each:
///      0  W  the wave (as SoundEffect.Waves: 0 Square, Pulse, Triangle, Sawtooth, Sine, 5 Noise)
///      2  W  the bank's instrument it was read from (from 1; 0 a new one)
///      4  18 × L  its numbers in thousandths, as SoundEffect.Ranges has them
///     76  32 B  its name (UTF-8, ending with 0)
/// RestAt  the bank's JSON (ending with 0), all of it as the file had it
/// </code>
/// </summary>
public static class SoundBanks
{
    public const uint Magic = 0x4E36_3858;          // "N68X"
    public const int HCount = 6, HRestLength = 8, EffectsAt = 32, Size = 128, MaxEffects = 255;
    public const int WaveAt = 0, FromAt = 2, ValuesAt = 4, NameAt = 76, NameSize = 32;
    public const int RestAt = 0x8000, RestMax = 1024 * 1024;

    /// <summary>The kinds <see cref="Make"/> makes, by number; after them the number that changes one a little.</summary>
    public static readonly string[] Kinds = SoundEffect.Kinds;
    public static int Mutate => Kinds.Length;

    /// <summary>The bank at a full path as an image; null: a new one, a coin in it.</summary>
    public static byte[] Read(string? fullPath)
    {
        var root = fullPath is null ? NewBank() : JsonNode.Parse(File.ReadAllText(fullPath)) as JsonObject
                   ?? throw new FormatException("Not a sound bank (a tracker song)");
        var list = Instruments(root);
        var image = new byte[RestAt];
        BinaryPrimitives.WriteUInt32BigEndian(image, Magic);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(4), 1);
        var count = Math.Min(list.Count, MaxEffects);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(HCount), (ushort)count);
        for (var i = 0; i < count; i++)
        {
            var at = image.AsSpan(EffectsAt + i * Size, Size);
            Put(at, SoundEffect.Of(list[i]));
            BinaryPrimitives.WriteUInt16BigEndian(at[FromAt..], (ushort)(i + 1));
            Text(at.Slice(NameAt, NameSize), NameOf(list[i], i));
        }
        var rest = Encoding.UTF8.GetBytes(root.ToJsonString());
        if (rest.Length + 1 > RestMax) throw new FormatException("The bank is too large");
        BinaryPrimitives.WriteUInt32BigEndian(image.AsSpan(HRestLength), (uint)rest.Length + 1);
        return [.. image, .. rest, 0];
    }

    /// <summary>An image's length, from its header (0: not one).</summary>
    public static int Length(ReadOnlySpan<byte> header) =>
        header.Length >= 16 && BinaryPrimitives.ReadUInt32BigEndian(header) == Magic
            ? RestAt + (int)Math.Min(BinaryPrimitives.ReadUInt32BigEndian(header[HRestLength..]), RestMax) : 0;

    /// <summary>The image's bank as an .amostrk at a full path: its effects the instruments (one read and not changed
    /// kept as the file had it, renamed if it was), the rest of the song as it was.</summary>
    public static void Write(ReadOnlySpan<byte> image, string fullPath)
    {
        var (root, list) = Parts(image);
        var effects = new JsonArray();
        for (var i = 0; i < Count(image); i++) effects.Add(InstrumentOf(image, i, list));
        root["Instruments"] = effects;
        File.WriteAllText(fullPath, root.ToJsonString(new System.Text.Json.JsonSerializerOptions
        {
            WriteIndented = true, Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        }));
    }

    /// <summary>Effect <paramref name="index"/> (from 0) played once at C-4, as TRACK SFX plays it, as an .n68s.</summary>
    public static byte[] Sound(ReadOnlySpan<byte> image, int index)
    {
        if (index < 0 || index >= Count(image)) throw new ArgumentException("No such effect");
        var (_, list) = Parts(image);
        var inst = InstrumentOf(image, index, list);
        const string empty = "--- .. .. ...|--- .. .. ...|--- .. .. ...";
        var rows = new JsonArray();
        for (var r = 0; r < 256; r++) rows.Add(r == 0 ? "C-4 01 .. ...|--- .. .. ...|--- .. .. ..." : empty);
        if (inst["Sustain"]?.GetValue<double>() is not 0.0)       // (one that fades by itself is not let go)
            rows[12] = "=== .. .. ...|--- .. .. ...|--- .. .. ...";
        var song = new JsonObject
        {
            ["Format"] = "AmosTracker", ["Version"] = 1, ["Title"] = "sfx", ["Speed"] = 1, ["Tempo"] = 125, ["Channels"] = 3,
            ["Instruments"] = new JsonArray(inst.DeepClone()), ["Order"] = new JsonArray(0), ["Patterns"] = new JsonArray(rows),
        };
        return SongWriter.Write(TrackerSong.FromJson(song.ToJsonString()), _ => null);
    }

    /// <summary>A block (Size bytes, as an image's effects) given new numbers: a new effect of kind
    /// <paramref name="kind"/> (0 Coin … 7 Random), or <see cref="Mutate"/>: its own changed a little.</summary>
    public static void Make(Span<byte> block, int kind, int seed)
    {
        var random = new Random(seed);
        var e = kind == Mutate ? Get(block).Mutated(random) : SoundEffect.Make(Kinds[Math.Clamp(kind, 0, Kinds.Length - 1)], random);
        Put(block, e);
    }

    // ── The numbers in a block ──

    /// <summary>The effect in a block (its numbers from thousandths).</summary>
    public static SoundEffect Get(ReadOnlySpan<byte> block)
    {
        var e = new SoundEffect { Wave = SoundEffect.Waves[Math.Clamp((int)BinaryPrimitives.ReadUInt16BigEndian(block[WaveAt..]), 0, SoundEffect.Waves.Length - 1)] };
        for (var i = 0; i < SoundEffect.Ranges.Length; i++)
            e.Set(SoundEffect.Ranges[i].Name, BinaryPrimitives.ReadInt32BigEndian(block[(ValuesAt + i * 4)..]) / 1000.0);
        e.Clamp();
        return e;
    }

    /// <summary>The effect's wave and numbers (in thousandths) into a block; its name and where it was read from not.</summary>
    public static void Put(Span<byte> block, SoundEffect e)
    {
        BinaryPrimitives.WriteUInt16BigEndian(block[WaveAt..], (ushort)Math.Max(0, Array.IndexOf(SoundEffect.Waves, e.Wave)));
        for (var i = 0; i < SoundEffect.Ranges.Length; i++)
            BinaryPrimitives.WriteInt32BigEndian(block[(ValuesAt + i * 4)..], (int)Math.Round(e.Get(SoundEffect.Ranges[i].Name) * 1000));
    }

    // ── Inside ──

    private static int Count(ReadOnlySpan<byte> image) => Math.Min((int)BinaryPrimitives.ReadUInt16BigEndian(image[HCount..]), MaxEffects);

    private static (JsonObject Root, JsonArray Instruments) Parts(ReadOnlySpan<byte> image)
    {
        if (Length(image) is var length && length == 0 || image.Length < length) throw new FormatException("Not a sound bank's image");
        var rest = image[RestAt..length];
        var end = rest.IndexOf((byte)0);
        var root = JsonNode.Parse(Encoding.UTF8.GetString(end < 0 ? rest : rest[..end])) as JsonObject
                   ?? throw new FormatException("The image's bank is not a JSON object");
        return (root, Instruments(root));
    }

    // Effect i as an instrument: the one it was read from, as it was (its name as the effect's), if its numbers are
    // still those; else made of them
    private static JsonObject InstrumentOf(ReadOnlySpan<byte> image, int i, JsonArray original)
    {
        var block = image.Slice(EffectsAt + i * Size, Size);
        var name = TextAt(block.Slice(NameAt, NameSize));
        if (name.Length == 0) name = $"Effect {i + 1}";
        var from = BinaryPrimitives.ReadUInt16BigEndian(block[FromAt..]);
        if (from >= 1 && from <= original.Count && original[from - 1] is JsonObject had)
        {
            Span<byte> was = stackalloc byte[Size];
            Put(was, SoundEffect.Of(had));
            if (Same(was, block))
            {
                var kept = (JsonObject)had.DeepClone();
                if (NameOf(had, i) != name) kept["Name"] = name;
                return kept;
            }
        }
        return Get(block).ToInstrumentJson(name);
    }

    // The same wave and numbers (where they were read from aside)
    private static bool Same(ReadOnlySpan<byte> a, ReadOnlySpan<byte> b) =>
        a[..2].SequenceEqual(b[..2]) && a[ValuesAt..NameAt].SequenceEqual(b[ValuesAt..NameAt]);

    private static JsonArray Instruments(JsonObject root) =>
        root.FirstOrDefault(p => p.Key.Equals("Instruments", StringComparison.OrdinalIgnoreCase)).Value as JsonArray ?? [];

    private static string NameOf(JsonNode? inst, int i) =>
        inst is JsonObject o && o.FirstOrDefault(p => p.Key.Equals("Name", StringComparison.OrdinalIgnoreCase)).Value is JsonValue v
        && v.TryGetValue<string>(out var s) ? s : $"Effect {i + 1}";

    // A new bank, as the editor's workshop makes one: a coin in it, a tracker song of four channels round it
    private static JsonObject NewBank()
    {
        var rows = new JsonArray();
        for (var r = 0; r < 64; r++) rows.Add("--- .. .. ...|--- .. .. ...|--- .. .. ...|--- .. .. ...");
        return new JsonObject
        {
            ["Format"] = "AmosTracker", ["Version"] = 1, ["Title"] = "Sound effects", ["Speed"] = 6, ["Tempo"] = 125, ["Channels"] = 4,
            ["Instruments"] = new JsonArray(SoundEffect.Make("Coin", new Random(1)).ToInstrumentJson("Coin")),
            ["Order"] = new JsonArray(0), ["Patterns"] = new JsonArray(rows),
        };
    }

    // A text into a field (cut at a letter's start, ending with 0), and back
    private static void Text(Span<byte> field, string text)
    {
        field.Clear();
        var bytes = Encoding.UTF8.GetBytes(text);
        var n = Math.Min(bytes.Length, field.Length - 1);
        while (n > 0 && n < bytes.Length && (bytes[n] & 0xC0) == 0x80) n--;
        bytes.AsSpan(0, n).CopyTo(field);
    }

    private static string TextAt(ReadOnlySpan<byte> field)
    {
        var end = field.IndexOf((byte)0);
        return Encoding.UTF8.GetString(end < 0 ? field : field[..end]);
    }
}
