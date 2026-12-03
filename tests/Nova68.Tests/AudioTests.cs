using Nova68.Core;

namespace Nova68.Tests;

public class AudioTests
{
    private static uint Fixed(double x) => (uint)(int)Math.Round(x * 65536);

    private static void Set(Audio a, int voice, uint reg, double value) =>
        a.Write((uint)voice * Audio.VoiceStride + reg, Fixed(value), 4);

    private static void SetInt(Audio a, int voice, uint reg, uint value) =>
        a.Write((uint)voice * Audio.VoiceStride + reg, value, 4);

    /// <summary>Renderar en bildruta och returnerar (vänster, höger).</summary>
    private static (float[] L, float[] R) Frame(Audio a)
    {
        a.EndFrame();
        var s = a.FrameSamples;
        var l = new float[a.SamplesPerFrame];
        var r = new float[a.SamplesPerFrame];
        for (var i = 0; i < l.Length; i++)
        {
            l[i] = s[i * 2];
            r[i] = s[i * 2 + 1];
        }
        return (l, r);
    }

    /// <summary>En röst som når full nivå direkt och håller den: ingen attack, sustain 100 %.</summary>
    private static void Organ(Audio a, int voice, int wave, double pitch)
    {
        SetInt(a, voice, Audio.VWave, (uint)wave);
        Set(a, voice, Audio.VPitch, pitch);
        Set(a, voice, Audio.VAttack, 0);
        Set(a, voice, Audio.VDecay, 0);
        Set(a, voice, Audio.VSustain, 100);
    }

    [Fact]
    public void Registers_read_back_and_have_reset_values()
    {
        var a = new Audio(new byte[16]);
        Assert.Equal(Fixed(30), a.Read(Audio.VVolume, 4));
        Assert.Equal(Fixed(60), a.Read(Audio.VPitch, 4));
        Assert.Equal((uint)Audio.DefaultSampleRate, a.Read(Audio.GlobalBase + Audio.GRate, 4));
        Assert.Equal(Fixed(100), a.Read(Audio.GlobalBase + Audio.GMasterVolume, 4));

        Set(a, 31, Audio.VCutoff, 1234.5);
        Assert.Equal(Fixed(1234.5), a.Read(31 * Audio.VoiceStride + Audio.VCutoff, 4));
        a.Write(31 * Audio.VoiceStride + Audio.VCutoff + 2, 0x8000, 2); // nedre word
        Assert.Equal(0x04D2_8000u, a.Read(31 * Audio.VoiceStride + Audio.VCutoff, 4));
    }

    [Fact]
    public void Sine_voice_matches_the_formula()
    {
        var a = new Audio(new byte[16]);
        Organ(a, 0, (int)Audio.Wave.Sine, 69); // A4 = 440 Hz
        SetInt(a, 0, Audio.VCmd, Audio.CmdKeyOn);
        var (l, r) = Frame(a);

        for (var n = 0; n < l.Length; n++)
        {
            var expected = 0.3 * Math.Sin(2 * Math.PI * 440 * n / Audio.DefaultSampleRate);
            Assert.Equal(expected, l[n], 1e-6);
            Assert.Equal(expected, r[n], 1e-6);
        }
        Assert.Equal(1u, a.Read(Audio.VCmd, 4) & 1); // låter
    }

    [Fact]
    public void Key_off_releases_to_silence()
    {
        var a = new Audio(new byte[16]);
        Organ(a, 3, (int)Audio.Wave.Square, 60);
        Set(a, 3, Audio.VRelease, 10); // 10 ms
        SetInt(a, 3, Audio.VCmd, Audio.CmdKeyOn);
        Frame(a);

        SetInt(a, 3, Audio.VCmd, Audio.CmdKeyOff);
        var (l, _) = Frame(a);
        Assert.True(Math.Abs(l[0]) > 0.1);
        Assert.Equal(0f, l[^1]);
        Assert.Equal(0u, a.Read(3 * Audio.VoiceStride + Audio.VCmd, 4) & 1);
    }

    [Fact]
    public void Pan_moves_voice_to_one_side_and_master_volume_scales()
    {
        var a = new Audio(new byte[16]);
        Organ(a, 0, (int)Audio.Wave.Sine, 69);
        Set(a, 0, Audio.VPan, 100); // höger
        SetInt(a, 0, Audio.VCmd, Audio.CmdKeyOn);
        var (l, r) = Frame(a);
        Assert.All(l, x => Assert.Equal(0f, x));
        Assert.True(r.Max() > 0.29);

        Set(a, 0, Audio.GlobalBase + Audio.GMasterVolume, 50);
        (_, r) = Frame(a);
        Assert.InRange(r.Max(), 0.14, 0.151);
    }

    [Fact]
    public void Sample_plays_from_ram_and_stops_at_its_end()
    {
        var ram = new byte[0x2000];
        sbyte[] data = [0, 64, 127, 64, 0, -64, -128, -64];
        for (var i = 0; i < data.Length; i++) ram[0x1000 + i] = (byte)data[i];

        var a = new Audio(ram);
        Organ(a, 0, 0, 60);
        SetInt(a, 0, Audio.VSampleAddr, 0x1000);
        SetInt(a, 0, Audio.VSampleLength, (uint)data.Length);
        SetInt(a, 0, Audio.VSampleRate, Audio.DefaultSampleRate); // en ram per sampel
        Set(a, 0, Audio.VSampleNote, 60);
        Set(a, 0, Audio.VVolume, 100);
        SetInt(a, 0, Audio.VSampleFormat, 1);
        SetInt(a, 0, Audio.VCmd, Audio.CmdKeyOn);
        var (l, _) = Frame(a);

        for (var i = 0; i < data.Length; i++)
        {
            var x = data[i] / 128.0;
            var expected = Math.Abs(x) <= 0.75 ? x : Math.Sign(x) * (0.75 + 0.25 * Math.Tanh((Math.Abs(x) - 0.75) / 0.25));
            Assert.Equal(expected, l[i], 1e-5);
        }
        Assert.All(l[data.Length..], x => Assert.Equal(0f, x));
        Assert.Equal((uint)data.Length << 16, a.Read(Audio.VSamplePos, 4));
    }

    [Fact]
    public void Looping_sample_keeps_playing()
    {
        var ram = new byte[0x2000];
        for (var i = 0; i < 100; i++)
        {
            var v = (short)(i % 2 == 0 ? 16000 : -16000);
            ram[0x1000 + i * 2] = (byte)(v >> 8);
            ram[0x1001 + i * 2] = (byte)v;
        }
        var a = new Audio(ram);
        Organ(a, 0, 0, 72); // en oktav upp: två ramar per sampel
        SetInt(a, 0, Audio.VSampleAddr, 0x1000);
        SetInt(a, 0, Audio.VSampleLength, 100);
        SetInt(a, 0, Audio.VLoopStart, 20);
        SetInt(a, 0, Audio.VLoopEnd, 40);
        SetInt(a, 0, Audio.VSampleRate, Audio.DefaultSampleRate);
        SetInt(a, 0, Audio.VSampleFormat, 2);
        SetInt(a, 0, Audio.VCmd, Audio.CmdKeyOn);
        Frame(a);
        var (l, _) = Frame(a);

        Assert.True(l.All(x => Math.Abs(x) > 0.1));
        var pos = a.Read(Audio.VSamplePos, 4) / 65536.0;
        Assert.InRange(pos, 20, 40);
    }
}

[Collection(nameof(CpuCollection))]
public class AudioTimingTests
{
    /// <summary>
    /// Ett program väntar på vblank, räknar ner en fördröjningsloop och slår sedan på en
    /// röst. Tonen ska börja där i bildrutan som CPU:n var, inte vid bildrutans gräns.
    /// </summary>
    private static int OnsetSample(ushort delay)
    {
        using var m = new Machine();
        ushort[] code =
        [
            0x41F9, 0xFF03, 0x0000,         // lea     $ff030000,a0        röst 0
            0x217C, 0x0000, 0x0006, 0x0010, // move.l  #6,$10(a0)          sinus
            0x42A8, 0x002C,                 // clr.l   $2c(a0)             attack 0
            0x42A8, 0x0030,                 // clr.l   $30(a0)             decay 0
            0x217C, 0x0064, 0x0000, 0x0034, // move.l  #100<<16,$34(a0)    sustain 100 %
            0x217C, 0x0045, 0x0000, 0x0004, // move.l  #69<<16,4(a0)       A4
            0x2239, 0xFF00, 0x0018,         // move.l  $ff000018,d1        bildräknaren
            0xB2B9, 0xFF00, 0x0018,         // w: cmp.l $ff000018,d1       vänta på nästa bildruta
            0x67F8,                         //    beq.s w
            0x303C, delay,                  // move.w  #delay,d0
            0x51C8, 0xFFFE,                 // d: dbf  d0,d
            0x20BC, 0x0000, 0x0001,         // move.l  #1,(a0)             key on
            0x60FE,
        ];
        var rom = new byte[8 + code.Length * 2];
        System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(rom, 0x0001_0000);
        System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), MemoryMap.RomBase + 8);
        for (var i = 0; i < code.Length; i++)
            System.Buffers.Binary.BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(8 + i * 2), code[i]);
        m.LoadRom(rom);
        m.Reset();

        m.RunFrame(); // programmet ställer in rösten och väntar på bildräknaren
        m.RunFrame(); // fördröjningen och key on
        var s = m.Audio.FrameSamples;
        for (var i = 0; i < m.Audio.SamplesPerFrame; i++)
            if (s[i * 2] != 0)
                return i;
        return -1;
    }

    [Fact]
    public void Register_write_is_heard_at_the_cpu_position_in_the_frame()
    {
        var early = OnsetSample(5000);
        var late = OnsetSample(60000);

        Assert.InRange(early, 1, 100);
        Assert.InRange(late, early + 40, 799);
    }
}
