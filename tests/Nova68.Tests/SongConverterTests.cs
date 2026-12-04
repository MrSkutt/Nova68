using System.Buffers.Binary;
using System.Text;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

public sealed class SongConverterTests : IDisposable
{
    private readonly string _dir = Directory.CreateTempSubdirectory("nova68-song-").FullName;

    public void Dispose() => Directory.Delete(_dir, recursive: true);

    private static ushort W(byte[] f, int at) => BinaryPrimitives.ReadUInt16BigEndian(f.AsSpan(at));
    private static uint L(byte[] f, int at) => BinaryPrimitives.ReadUInt32BigEndian(f.AsSpan(at));
    private static double Fx(uint v) => (int)v / 65536.0;

    private static int Instrument(byte[] f, int index) => (int)L(f, 0x1C) + index * SongWriter.InstrumentSize;

    private static uint Register(byte[] f, int instrument, uint reg) =>
        L(f, Instrument(f, instrument) + 0x40 + (int)(reg - CompiledInstrument.FirstRegister));

    private static byte[] Cell(byte[] f, int pattern, int row, int channel)
    {
        var p = (int)L(f, (int)L(f, 0x18) + pattern * 4);
        var at = p + 2 + (row * W(f, 0x06) + channel) * SongWriter.CellSize;
        return f[at..(at + SongWriter.CellSize)];
    }

    private const string Song = """
        {
          "Format": "AmosTracker", "Version": 1, "Title": "Räksmörgås", "Speed": 5, "Tempo": 128, "Channels": 4,
          "Instruments": [
            { "Name": "Bas", "Wave": "Sawtooth", "Volume": 0.25, "Attack": 1, "Decay": 0, "Sustain": 100, "Release": 40,
              "Filter": "Low", "Cutoff": 260, "Resonance": 78, "Osc2Wave": "Square", "Osc2Semitones": -12, "Osc2Detune": 7,
              "Osc2Mode": "Sync", "Lfo1": { "Target": "Pitch", "Shape": "Triangle", "Depth": 30, "Rate": 5, "Delay": 100 },
              "Lfo2": { "Target": "Cutoff", "Depth": 12, "SyncRows": 4 }, "EchoMix": 20, "EchoSyncRows": 3, "Pan": -50 },
            { "Name": "Kuvert", "Wave": "Drums", "Attack": 200, "Envelope": [ { "Tick": 0, "Level": 64 }, { "Tick": 10, "Level": 32 }, { "Tick": 20, "Level": 0 } ],
              "EnvelopeSustain": 1, "FadeOut": 250, "Table": [ "NOISE +24", "PULSE P30", "-12 O7", "+0.25" ], "TableLoop": 2 }
          ],
          "Order": [ 0, 1, 0 ],
          "Patterns": [
            [ "C-4 01 40 A04|--- .. .. ...|=== .. .. ...|E-3 02 .. C20 F06", "--- .. .. ...|--- .. .. ...|--- .. .. ...|--- .. .. ..." ],
            [ "C#2 02 A04" ]
          ]
        }
        """;

    [Fact]
    public void Cells_parse_like_amos_like_basic()
    {
        Assert.Equal(new TrackerCell(60, 1, 'A', 4, 0x40, '\0', 0), TrackerCell.Parse("C-4 01 40 A04"));
        Assert.Equal(new TrackerCell(37, 2, 'A', 4, TrackerCell.NoVolume, '\0', 0), TrackerCell.Parse("C#2 02 A04"));
        Assert.Equal(TrackerCell.NoteOff, TrackerCell.Parse("=== .. .. ...").Note);
        Assert.Equal(TrackerCell.NoteOff, TrackerCell.Parse("OFF").Note);
        Assert.Equal(new TrackerCell(52, 2, 'C', 0x20, TrackerCell.NoVolume, 'F', 6), TrackerCell.Parse("E-3 02 .. C20 F06"));
        Assert.Equal('\0', TrackerCell.Parse("C-4 01 .. 000").Effect); // 000 is no effect
        Assert.Throws<FormatException>(() => TrackerCell.Parse("H-4 01"));
    }

    [Fact]
    public void Header_order_and_patterns()
    {
        var f = SongWriter.Write(TrackerSong.FromJson(Song), _ => null);

        Assert.Equal(SongWriter.Magic, L(f, 0x00));
        Assert.Equal(1, W(f, 0x04));
        Assert.Equal(4, W(f, 0x06));
        Assert.Equal(5, W(f, 0x08));
        Assert.Equal(128, W(f, 0x0A));
        Assert.Equal(3, W(f, 0x0C));
        Assert.Equal(2, W(f, 0x0E));
        Assert.Equal(2, W(f, 0x10));
        Assert.Equal([0, 1, 0], Enumerable.Range(0, 3).Select(i => (int)W(f, (int)L(f, 0x14) + i * 2)));
        Assert.Equal("Räksmörgås\0", Encoding.UTF8.GetString(f, (int)L(f, 0x28), Encoding.UTF8.GetByteCount("Räksmörgås") + 1));

        Assert.Equal(2, W(f, (int)L(f, (int)L(f, 0x18)))); // pattern 0 has two rows
        Assert.Equal([60, 1, 0x40, (byte)'A', 4, 0, 0, 0], Cell(f, 0, 0, 0));
        Assert.Equal([0, 0, 0xFF, 0, 0, 0, 0, 0], Cell(f, 0, 0, 1));
        Assert.Equal([0xFF, 0, 0xFF, 0, 0, 0, 0, 0], Cell(f, 0, 0, 2));
        Assert.Equal([52, 2, 0xFF, (byte)'C', 0x20, (byte)'F', 6, 0], Cell(f, 0, 0, 3));
        Assert.Equal([37, 2, 0xFF, (byte)'A', 4, 0, 0, 0], Cell(f, 1, 0, 0));
    }

    [Fact]
    public void Instrument_registers_and_tracker_fields()
    {
        var f = SongWriter.Write(TrackerSong.FromJson(Song), _ => null);
        var bass = Instrument(f, 0);

        Assert.Equal(CompiledInstrument.FlagLfo2Sync | CompiledInstrument.FlagEchoSync, W(f, bass));
        Assert.Equal(64, W(f, bass + 0x02));
        Assert.Equal(0.25, BitConverter.UInt64BitsToDouble(BinaryPrimitives.ReadUInt64BigEndian(f.AsSpan(bass + 0x04))));
        Assert.Equal(-50, Fx(L(f, bass + 0x0C)));
        Assert.Equal(4, W(f, bass + 0x16));
        Assert.Equal(3, W(f, bass + 0x18));
        Assert.Equal("Bas", Encoding.UTF8.GetString(f, bass + 0xE0, 3));

        Assert.Equal((uint)Audio.Wave.Sawtooth, Register(f, 0, Audio.VWave));
        Assert.Equal(((uint)Audio.Wave.Square + 1) | 2u << 8, Register(f, 0, Audio.VOsc2));
        Assert.Equal(-1193, Fx(Register(f, 0, Audio.VOsc2Pitch)));
        Assert.Equal(1.5, Fx(Register(f, 0, Audio.VAttack))); // as in ALB: at least 1.5 ms
        Assert.Equal(1u, Register(f, 0, Audio.VFilter));
        Assert.Equal(260, Fx(Register(f, 0, Audio.VCutoff)));
        Assert.Equal(78, Fx(Register(f, 0, Audio.VResonance)));
        Assert.Equal(0u, Register(f, 0, Audio.VEchoTime)); // in time with the song: the player works it out
        Assert.Equal(20, Fx(Register(f, 0, Audio.VEchoMix)));
        Assert.Equal((uint)Audio.LfoShape.Triangle | (uint)Audio.LfoTarget.Pitch << 8 | 0x1_0000u, Register(f, 0, Audio.VLfo1));
        Assert.Equal(5, Fx(Register(f, 0, Audio.VLfo1Rate)));
        Assert.Equal(30, Fx(Register(f, 0, Audio.VLfo1Depth)));
        Assert.Equal(100, Fx(Register(f, 0, Audio.VLfo1Delay)));
        Assert.Equal(0u, Register(f, 0, Audio.VLfo2Rate));
    }

    [Fact]
    public void Envelope_and_table()
    {
        var f = SongWriter.Write(TrackerSong.FromJson(Song), _ => null);
        var inst = Instrument(f, 1);

        Assert.Equal(CompiledInstrument.FlagVolumeEnvelope, W(f, inst));
        Assert.Equal((uint)Audio.Wave.Noise, Register(f, 1, Audio.VWave)); // drums become noise
        // With a point envelope: attack 1.5 ms, decay 0, sustain 100 %, release 5 ms
        Assert.Equal([1.5, 0, 100, 5], new[] { Audio.VAttack, Audio.VDecay, Audio.VSustain, Audio.VRelease }.Select(r => Fx(Register(f, 1, r))));
        Assert.Equal(250, Fx(L(f, inst + 0x10)));

        var env = (int)L(f, inst + 0x24);
        Assert.Equal([3, 1, 0xFFFF, 0xFFFF, 0, 64, 10, 32, 20, 0], Enumerable.Range(0, 10).Select(i => (int)W(f, env + i * 2)));

        Assert.Equal(4, W(f, inst + 0x1C));
        Assert.Equal(2, W(f, inst + 0x1A));
        var table = (int)L(f, inst + 0x20);
        // NOISE +24
        Assert.Equal(1, f[table]);
        Assert.Equal((byte)Audio.Wave.Noise, f[table + 1]);
        Assert.Equal(24, Fx(L(f, table + 4)));
        // PULSE P30
        Assert.Equal(3, f[table + 16]);
        Assert.Equal(30, Fx(L(f, table + 16 + 8)));
        // -12 O7
        Assert.Equal(4, f[table + 32]);
        Assert.Equal(-12, Fx(L(f, table + 32 + 4)));
        Assert.Equal(700, Fx(L(f, table + 32 + 12)));
        // +0.25
        Assert.Equal(0, f[table + 48]);
        Assert.Equal(0.25, Fx(L(f, table + 48 + 4)));
    }

    [Fact]
    public void Channel_order_is_composed_into_patterns()
    {
        var song = TrackerSong.FromJson("""
            { "Channels": 3, "Order": [ 0, 0, 1 ], "ChannelOrder": [ null, [ -1, 1, -1 ] ],
              "Patterns": [ [ "C-4 01 ...|D-4 01 ...|E-4 01 ..." ], [ "F-4 01 ...|G-4 01 ...|A-4 01 ..." ] ] }
            """);
        var f = SongWriter.Write(song, _ => null);

        Assert.Equal(3, W(f, 0x0E)); // position 0, position 1 (channel 2 from pattern 1) and position 2
        Assert.Equal([0, 1, 2], Enumerable.Range(0, 3).Select(i => (int)W(f, (int)L(f, 0x14) + i * 2)));
        Assert.Equal([60, 67, 64], Enumerable.Range(0, 3).Select(c => (int)Cell(f, 1, 0, c)[0]));
    }

    private string WriteWav(string name, int bits, int channels, int rate, byte[] data)
    {
        var path = Path.Combine(_dir, name);
        using var w = new BinaryWriter(File.Create(path));
        w.Write("RIFF"u8); w.Write(36 + data.Length); w.Write("WAVE"u8);
        w.Write("fmt "u8); w.Write(16); w.Write((short)1); w.Write((short)channels); w.Write(rate);
        w.Write(rate * channels * bits / 8); w.Write((short)(channels * bits / 8)); w.Write((short)bits);
        w.Write("data"u8); w.Write(data.Length); w.Write(data);
        return path;
    }

    [Fact]
    public void Samples_are_found_converted_and_shared()
    {
        Directory.CreateDirectory(Path.Combine(_dir, "Sound", "Samples"));
        WriteWav(Path.Combine("Sound", "Samples", "a8.wav"), 8, 1, 16000, [128, 255, 0, 192]);
        // 16-bit stereo: (1000 + 3000) / 2 = 2000 and (−400 + 0) / 2 = −200
        var stereo = new byte[8];
        BinaryPrimitives.WriteInt16LittleEndian(stereo.AsSpan(0), 1000);
        BinaryPrimitives.WriteInt16LittleEndian(stereo.AsSpan(2), 3000);
        BinaryPrimitives.WriteInt16LittleEndian(stereo.AsSpan(4), -400);
        var b = WriteWav("b16.wav", 16, 2, 22050, stereo);

        var songDir = Path.Combine(_dir, "Sound", "Tracker");
        Directory.CreateDirectory(songDir);
        var songPath = Path.Combine(songDir, "s.amostrk");
        var json = $$"""
            { "Instruments": [
                { "Wave": "Sample", "Sample": "Sound/Samples/a8.wav", "SampleNote": 57, "LoopStart": 1, "LoopEnd": 9 },
                { "Wave": "Sample", "Sample": "{{b.Replace("\\", "\\\\")}}" },
                { "Wave": "Sample", "Sample": "Sound/Samples/a8.wav" },
                { "Wave": "Sample", "Sample": "missing.wav" } ],
              "Patterns": [ [ "C-4 01 ..." ] ] }
            """;
        File.WriteAllText(songPath, json);

        var warnings = new List<string>();
        var f = SongWriter.Write(TrackerSong.Load(songPath), new SampleFinder(songPath).Load, warnings);

        Assert.Equal(1u, Register(f, 0, Audio.VSampleFormat));
        Assert.Equal(4u, Register(f, 0, Audio.VSampleLength));
        Assert.Equal(16000u, Register(f, 0, Audio.VSampleRate));
        Assert.Equal(57, Fx(Register(f, 0, Audio.VSampleNote)));
        Assert.Equal([1u, 4u], new[] { Register(f, 0, Audio.VLoopStart), Register(f, 0, Audio.VLoopEnd) }); // the loop is clamped
        var a8 = (int)Register(f, 0, Audio.VSampleAddr);
        Assert.Equal(new sbyte[] { 0, 127, -128, 64 }, f[a8..(a8 + 4)].Select(x => (sbyte)x));
        Assert.Equal(a8, (int)Register(f, 2, Audio.VSampleAddr)); // the same file once
        Assert.Equal(L(f, 0x20), (uint)a8);

        Assert.Equal(2u, Register(f, 1, Audio.VSampleFormat));
        Assert.Equal(2u, Register(f, 1, Audio.VSampleLength));
        var b16 = (int)Register(f, 1, Audio.VSampleAddr);
        Assert.Equal([2000, -200], new[] { (short)W(f, b16), (short)W(f, b16 + 2) });

        Assert.Equal(0u, Register(f, 3, Audio.VSampleLength)); // missing file: silent
        Assert.Contains(warnings, w => w.Contains("missing.wav"));
    }

    [Fact]
    public void Ym_songs_are_rejected()
    {
        var song = TrackerSong.FromJson("""{ "Ym": { "Rate": 50 }, "Patterns": [ [ "" ] ] }""");
        Assert.Throws<NotSupportedException>(() => SongWriter.Write(song, _ => null));
    }
}
