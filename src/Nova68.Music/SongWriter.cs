using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Music;

/// <summary>Writes a song in Nova 68's song format (.n68s). See docs/manual/35-songs.md.</summary>
public static class SongWriter
{
    public const uint Magic = 0x4E36_3853; // "N68S"
    public const int Version = 1;
    public const int HeaderSize = 0x40;
    public const int InstrumentSize = 256;
    public const int CellSize = 8;
    public const int TableStepSize = 16;

    public const byte NoNote = 0, NoteOff = 0xFF, NoVolume = 0xFF;

    /// <summary>
    /// Converts a song. <paramref name="loadSample"/> fetches a sample from a path in an
    /// instrument and returns null if it is missing; <paramref name="warnings"/> gets what
    /// did not turn out as in AMOS Like Basic.
    /// </summary>
    public static byte[] Write(TrackerSong song, Func<string, SampleData?> loadSample, ICollection<string>? warnings = null)
    {
        if (song.IsYm)
            throw new NotSupportedException("YM songs are played by the Atari ST's YM2149 sound chip, which Nova 68 does not have.");
        var own = song.Instruments.Count;
        var pads = song.Instruments.Where(i => i.Kit is { Count: > 0 })
            .SelectMany(i => Enumerable.Range(1, Math.Min(i.Kit!.Count, Kits.MaxSounds))).ToList();
        song = Kits.Expand(song);                           // (a drum kit's sounds: instruments of their own)

        var missing = new HashSet<string>();
        var instruments = song.Instruments.Select((inst, i) => InstrumentCompiler.Compile(inst, i + 1, path =>
        {
            var s = loadSample(path);
            if (s == null && missing.Add(path))
                warnings?.Add($"The sample '{path}' was not found and will be silent.");
            return s;
        })).ToList();

        for (var i = 0; i < pads.Count; i++) instruments[own + i].Pad = pads[i];

        // After the song's instruments comes the default instrument, which is played for instrument numbers
        // that do not exist, like DefaultInstrument in AMOS Like Basic
        var count = instruments.Count;
        instruments.Add(InstrumentCompiler.Compile(new TrackerInstrument(), count + 1, _ => null));

        var (patterns, order) = Patterns(song);
        var channels = song.Channels;
        var w = new Writer();

        // The header is filled in last, when all offsets are known
        w.Skip(HeaderSize);

        var orderOffset = w.Position;
        foreach (var o in order) w.U16((ushort)o);
        w.Align();

        var patternTable = w.Position;
        w.Skip(patterns.Count * 4);
        for (var p = 0; p < patterns.Count; p++)
        {
            w.Patch32(patternTable + p * 4, (uint)w.Position);
            var rows = patterns[p].GetLength(0);
            w.U16((ushort)rows);
            for (var r = 0; r < rows; r++)
            for (var c = 0; c < channels; c++)
                WriteCell(w, patterns[p][r, c]);
        }

        // Tables and envelopes before the instruments, so that the instruments can point at them
        var tableOffsets = new int[instruments.Count];
        var volEnvOffsets = new int[instruments.Count];
        var panEnvOffsets = new int[instruments.Count];
        for (var i = 0; i < instruments.Count; i++)
        {
            var inst = instruments[i];
            if (inst.Table.Length > 0)
            {
                tableOffsets[i] = w.Position;
                foreach (var step in inst.Table) WriteStep(w, step);
            }
            if (inst.VolumeEnvelope is { } ve) { volEnvOffsets[i] = w.Position; WriteEnvelope(w, ve); }
            if (inst.PanEnvelope is { } pe) { panEnvOffsets[i] = w.Position; WriteEnvelope(w, pe); }
        }

        var titleOffset = w.Position;
        w.Bytes(Encoding.UTF8.GetBytes(song.Title));
        w.U8(0);
        w.Align();

        // The samples: each sample once, even if several instruments use it
        var instrumentOffset = w.Position;
        w.Skip(instruments.Count * InstrumentSize);
        var sampleOffset = w.Position;
        var placed = new Dictionary<SampleData, int>(ReferenceEqualityComparer.Instance);
        foreach (var inst in instruments)
        {
            if (inst.Sample is not { } s || placed.ContainsKey(s)) continue;
            placed[s] = w.Position;
            if (s.Bytes8 != null)
                foreach (var b in s.Bytes8) w.U8((byte)b);
            else
                foreach (var f in s.Frames) w.U16((ushort)(short)Math.Clamp(Math.Round(f * 32768.0), short.MinValue, short.MaxValue));
            w.Align();
        }
        var sampleSize = w.Position - sampleOffset;

        for (var i = 0; i < instruments.Count; i++)
        {
            var inst = instruments[i];
            if (inst.Sample is { } s) inst[Audio.VSampleAddr] = (uint)placed[s];
            WriteInstrument(w, instrumentOffset + i * InstrumentSize, inst, tableOffsets[i], volEnvOffsets[i], panEnvOffsets[i]);
        }

        w.Patch32(0x00, Magic);
        w.Patch16(0x04, Version);
        w.Patch16(0x06, (ushort)channels);
        w.Patch16(0x08, (ushort)song.Speed);
        w.Patch16(0x0A, (ushort)song.Tempo);
        w.Patch16(0x0C, (ushort)order.Length);
        w.Patch16(0x0E, (ushort)patterns.Count);
        w.Patch16(0x10, (ushort)count);
        w.Patch32(0x14, (uint)orderOffset);
        w.Patch32(0x18, (uint)patternTable);
        w.Patch32(0x1C, (uint)instrumentOffset);
        w.Patch32(0x20, (uint)sampleOffset);
        w.Patch32(0x24, (uint)sampleSize);
        w.Patch32(0x28, (uint)titleOffset);
        return w.ToArray();
    }

    /// <summary>
    /// The patterns and the order list as they are played. With per-channel orders a pattern is
    /// composed for each unique position, as AMOS Like Basic does before playing.
    /// </summary>
    public static (List<TrackerCell[,]> Patterns, int[] Order) Patterns(TrackerSong song)
    {
        if (!song.HasChannelOrder)
            return (song.Patterns, song.Order.Select(o => Math.Clamp(o, 0, song.Patterns.Count - 1)).ToArray());

        var patterns = new List<TrackerCell[,]>();
        var made = new Dictionary<string, int>();
        var order = new int[song.Order.Count];
        for (var i = 0; i < song.Order.Count; i++)
        {
            var key = string.Join(",", Enumerable.Range(0, song.Channels).Select(c => song.PatternAt(i, c)));
            if (!made.TryGetValue(key, out var p))
            {
                made[key] = p = patterns.Count;
                patterns.Add(song.Composed(i));
            }
            order[i] = p;
        }
        return (patterns, order);
    }

    private static void WriteCell(Writer w, TrackerCell cell)
    {
        Span<byte> bytes = stackalloc byte[CellSize];
        EncodeCell(cell, bytes);
        foreach (var b in bytes) w.U8(b);
    }

    /// <summary>A cell as a song holds it, <see cref="CellSize"/> bytes: its note, instrument, volume, effects.</summary>
    public static void EncodeCell(TrackerCell cell, Span<byte> to)
    {
        to[0] = cell.Note switch
        {
            TrackerCell.NoNote => NoNote,
            TrackerCell.NoteOff => NoteOff,
            _ => (byte)Math.Clamp(cell.Note, 1, 254),
        };
        to[1] = (byte)cell.Instrument;
        to[2] = cell.Volume < 0 ? NoVolume : (byte)cell.Volume;
        to[3] = (byte)cell.Effect;
        to[4] = (byte)cell.Param;
        to[5] = (byte)cell.Effect2;
        to[6] = (byte)cell.Param2;
        to[7] = 0;
    }

    private static void WriteStep(Writer w, TableStep step)
    {
        w.U8((byte)((step.Wave.HasValue ? 1 : 0) | (step.PulseWidth.HasValue ? 2 : 0) | (step.Osc2.HasValue ? 4 : 0)));
        w.U8((byte)(step.Wave ?? 0));
        w.U16(0);
        w.U32(InstrumentCompiler.Fixed(step.Offset));
        w.U32(InstrumentCompiler.Fixed(step.PulseWidth ?? 0));
        w.U32(InstrumentCompiler.Fixed((step.Osc2 ?? 0) * 100));
    }

    private static void WriteEnvelope(Writer w, Envelope e)
    {
        w.U16((ushort)e.Ticks.Length);
        w.U16((ushort)e.Sustain);
        w.U16((ushort)e.LoopStart);
        w.U16((ushort)e.LoopEnd);
        for (var k = 0; k < e.Ticks.Length; k++)
        {
            w.U16((ushort)e.Ticks[k]);
            w.U16((ushort)e.Levels[k]);
        }
    }

    private static void WriteInstrument(Writer w, int at, CompiledInstrument inst, int table, int volEnv, int panEnv)
    {
        w.Patch16(at + 0x00, (ushort)inst.Flags);
        w.Patch16(at + 0x02, (ushort)inst.DefaultVolume);
        w.Patch64(at + 0x04, BitConverter.DoubleToUInt64Bits(inst.Volume));
        w.Patch32(at + 0x0C, InstrumentCompiler.Fixed(inst.PanPercent));
        w.Patch32(at + 0x10, InstrumentCompiler.Fixed(inst.FadeOutMs));
        w.Patch16(at + 0x14, (ushort)inst.Lfo1SyncRows);
        w.Patch16(at + 0x16, (ushort)inst.Lfo2SyncRows);
        w.Patch16(at + 0x18, (ushort)inst.EchoSyncRows);
        w.Patch16(at + 0x1A, (ushort)inst.TableLoop);
        w.Patch16(at + 0x1C, (ushort)inst.Table.Length);
        w.Patch32(at + 0x20, (uint)table);
        w.Patch32(at + 0x24, (uint)volEnv);
        w.Patch32(at + 0x28, (uint)panEnv);
        w.Patch16(at + 0x2C, (ushort)inst.Choke);
        w.Patch16(at + 0x2E, (ushort)inst.Pad);
        w.Patch16(at + 0x30, (ushort)inst.GatePercent);
        w.Patch16(at + 0x32, (ushort)inst.AccentPercent);
        w.Patch32(at + 0x34, InstrumentCompiler.Fixed(inst.GlideMs));
        for (var r = 0; r < CompiledInstrument.RegisterCount; r++)
            w.Patch32(at + 0x40 + r * 4, inst.Registers[r]);
        var name = Encoding.UTF8.GetBytes(inst.Name);
        w.PatchBytes(at + 0xE0, name.AsSpan(0, Math.Min(name.Length, 31)));
    }

    /// <summary>A growing buffer with big endian writes.</summary>
    private sealed class Writer
    {
        private byte[] _data = new byte[4096];
        public int Position { get; private set; }

        private Span<byte> Take(int n)
        {
            if (Position + n > _data.Length) Array.Resize(ref _data, Math.Max(_data.Length * 2, Position + n));
            var s = _data.AsSpan(Position, n);
            Position += n;
            return s;
        }

        public void Skip(int n) => Take(n).Clear();
        public void U8(byte v) => Take(1)[0] = v;
        public void U16(ushort v) => BinaryPrimitives.WriteUInt16BigEndian(Take(2), v);
        public void U32(uint v) => BinaryPrimitives.WriteUInt32BigEndian(Take(4), v);
        public void Bytes(ReadOnlySpan<byte> b) => b.CopyTo(Take(b.Length));
        public void Align() { if ((Position & 1) != 0) U8(0); }

        public void Patch16(int at, int v) => BinaryPrimitives.WriteUInt16BigEndian(_data.AsSpan(at), (ushort)v);
        public void Patch32(int at, uint v) => BinaryPrimitives.WriteUInt32BigEndian(_data.AsSpan(at), v);
        public void Patch64(int at, ulong v) => BinaryPrimitives.WriteUInt64BigEndian(_data.AsSpan(at), v);
        public void PatchBytes(int at, ReadOnlySpan<byte> b) => b.CopyTo(_data.AsSpan(at));

        public byte[] ToArray() => _data[..Position];
    }
}
