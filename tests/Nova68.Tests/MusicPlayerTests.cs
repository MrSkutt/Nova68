using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>
/// The ROM's tracker player. Tempo 150 gives 60 ticks per second: exactly one tick
/// per frame, so the registers can be read tick by tick. The sample-by-sample comparison with
/// AMOS Like Basic is done by tools/AlbCompare (songs).
/// </summary>
[Collection(nameof(CpuCollection))]
public class MusicPlayerTests
{
    private const uint SongAt = 0x0020_0000;

    private static double Fx(uint v) => (int)v / 65536.0;

    private static string Song(string rows, int speed = 6, string instrument = """{ "Wave": "Sine", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100 }""") => $$"""
        { "Speed": {{speed}}, "Tempo": 150, "Channels": 4,
          "Instruments": [ {{instrument}} ],
          "Patterns": [ [ {{rows}} ] ] }
        """;

    /// <summary>Starts the song with MusicPlay and then calls MusicPos over and over (the result in D6).</summary>
    private static Machine Play(string json, bool loop = false, byte[]? raw = null)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();

        (raw ?? SongWriter.Write(TrackerSong.FromJson(json), _ => null)).CopyTo(m.Bus.Ram, SongAt);
        ushort[] code =
        [
            0x41F9, 0x0020, 0x0000,      // lea     $200000,a0
            (ushort)(loop ? 0x7201 : 0x7200), // moveq #loop,d1
            0x7012, 0x4E41,              // MusicPlay
            0x2E00,                      // move.l  d0,d7
            0x7014, 0x4E41,              // loop: MusicPos
            0x2C00,                      // move.l  d0,d6
            0x60F8,                      // bra.s   loop
        ];
        for (var i = 0; i < code.Length; i++) m.Bus.Write16(0x0010_0000 + (uint)i * 2, code[i]);
        // The ROM waits in STOP. At the next vblank, at the start of the test's first frame,
        // it carries on in the program, which starts the song: tick 0 comes in that frame.
        m.Cpu[CpuRegister.PC] = 0x0010_0000;
        return m;
    }

    private static double Reg(Machine m, int voice, uint reg) => Fx(m.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4));

    [Fact]
    public void Arpeggio_steps_through_the_chord_each_tick()
    {
        using var m = Play(Song("\"C-4 01 .. 037\", \"--- .. .. 037\""));
        var pitches = new List<double>();
        for (var i = 0; i < 9; i++)
        {
            m.RunFrame();
            pitches.Add(Reg(m, 0, Audio.VPitch));
        }

        Assert.Equal(0u, m.Cpu[CpuRegister.D7]); // MusicPlay succeeded
        // Tick % 3 within the row: base note, +3, +7, and the same on the next row
        Assert.Equal([60.0, 63, 67, 60, 63, 67, 60, 63, 67], pitches);
        Assert.Equal(1u, m.Audio.Read(Audio.VCmd, 4) & 1);
    }

    [Fact]
    public void Volume_column_effects_and_song_volume()
    {
        // The instrument's volume 0.5: row 0 volume column 20, row 1 C10, row 2 V20 (half the song volume)
        using var m = Play(Song("\"C-4 01 20 ...\", \"--- .. .. C10\", \"--- .. .. V20\"", speed: 1));
        var volumes = new List<double>();
        for (var i = 0; i < 5; i++)
        {
            m.RunFrame();
            volumes.Add(Math.Round(Reg(m, 0, Audio.VVolume), 3));
        }

        Assert.Contains(0.5 * 0x20 / 64.0 * 100, volumes);
        Assert.Contains(0.5 * 0x10 / 64.0 * 100, volumes);
        Assert.Contains(0.5 * 0x10 / 64.0 * 0x20 / 64.0 * 100, volumes);
    }

    [Fact]
    public void Tone_portamento_glides_to_the_target()
    {
        // C-4, then E-4 with 310: one semitone per tick (16/16 per tick gives 1 semitone)
        using var m = Play(Song("\"C-4 01 .. ...\", \"E-4 .. .. 310\", \"--- .. .. 300\"", speed: 4));
        var pitches = new List<double>();
        for (var i = 0; i < 12; i++)
        {
            m.RunFrame();
            pitches.Add(Reg(m, 0, Audio.VPitch));
        }

        Assert.Contains(60.0, pitches);
        Assert.Contains(61.0, pitches);
        Assert.Contains(62.0, pitches);
        Assert.Contains(63.0, pitches);
        Assert.Equal(64.0, pitches[^1]);
        Assert.True(pitches.Zip(pitches.Skip(1)).All(p => p.Second >= p.First)); // only slides upwards
    }

    [Fact]
    public void Position_counts_rows_and_song_ends_without_loop()
    {
        var rows = string.Join(", ", Enumerable.Range(0, 4).Select(r => r == 0 ? "\"C-4 01 .. ...\"" : "\"--- .. .. ...\""));
        using var m = Play(Song(rows, speed: 2));

        m.RunFrame();
        m.RunFrame();
        m.RunFrame();
        Assert.Equal(0x0000_0001u, m.Cpu[CpuRegister.D6]); // position 0, row 1

        for (var i = 0; i < 20; i++) m.RunFrame(); // 8 ticks, then 100 ms release
        Assert.Equal(0xFFFF_FFFFu, m.Cpu[CpuRegister.D6]); // the song has ended
        Assert.Equal(0u, m.System.Read(SystemRegisters.TimerCtrl, 4));
        Assert.Equal(0u, m.Audio.Read(Audio.VCmd, 4) & 1); // the voice has been released and has faded out
    }

    [Fact]
    public void Looping_song_starts_again()
    {
        using var m = Play(Song("\"C-4 01 .. ...\", \"--- .. .. ...\"", speed: 1), loop: true);
        for (var i = 0; i < 10; i++) m.RunFrame();
        Assert.NotEqual(0xFFFF_FFFFu, m.Cpu[CpuRegister.D6]);
        Assert.Equal(1u, m.Audio.Read(Audio.VCmd, 4) & 1);
    }

    [Fact]
    public void Not_a_song_is_rejected()
    {
        using var m = Play("", raw: [1, 2, 3, 4]);
        m.RunFrame();
        Assert.Equal(unchecked((uint)-22), m.Cpu[CpuRegister.D7]);
        Assert.Equal(0xFFFF_FFFFu, m.Cpu[CpuRegister.D6]);
    }
}
