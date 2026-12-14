using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The YM2149 in the sound chip: its tones, levels, envelopes, noise and the effects it does itself.</summary>
public class YmChipTests
{
    private static uint Fixed(double x) => (uint)(int)Math.Round(x * 65536);

    private static void Reg(Audio a, int reg, uint value) => a.Write(Audio.YmBase + (uint)reg * 4, value, 4);

    private static void At(Audio a, uint reg, uint value) => a.Write(Audio.YmBase + reg, value, 4);

    /// <summary>The left side over <paramref name="frames"/> frames.</summary>
    private static float[] Play(Audio a, int frames)
    {
        var left = new List<float>();
        for (var f = 0; f < frames; f++)
        {
            a.EndFrame();
            var s = a.FrameSamples;
            for (var k = 0; k < s.Length; k += 2) left.Add(s[k]);
        }
        return [.. left];
    }

    private static double Hz(float[] s)
    {
        var ups = 0;
        for (var i = 1; i < s.Length; i++) if (s[i - 1] < 0 && s[i] >= 0) ups++;
        return ups * (double)Audio.DefaultSampleRate / s.Length;
    }

    [Fact]
    public void The_YM_is_silent_after_reset_and_its_registers_read_back()
    {
        var a = new Audio(new byte[16]);
        Assert.Equal(0x3Fu, a.Read(Audio.YmBase + 7 * 4, 4));                 // tone and noise off
        Assert.Equal((uint)Ym2149.DefaultClock, a.Read(Audio.YmBase + Ym2149.ClockReg, 4));
        Assert.Equal(Fixed(100), a.Read(Audio.YmBase + Ym2149.VolumeReg, 4));
        Reg(a, 0, 0x1234);                                                     // (8 bits a register)
        Assert.Equal(0x34u, a.Read(Audio.YmBase, 4));
        Assert.All(Play(a, 2), x => Assert.Equal(0f, x));
    }

    [Fact]
    public void A_YM_tone_plays_at_the_clock_over_16_times_its_period_and_its_levels_are_3_dB_apart()
    {
        var a = new Audio(new byte[16]);
        Reg(a, 0, 284 & 0xFF); Reg(a, 1, 284 >> 8);                            // 2 MHz / 16 / 284 = 440 Hz
        Reg(a, 7, 0x3E);                                                       // channel A's tone
        Reg(a, 8, 15);
        Play(a, 10);                                                           // (the capacitor settles)
        var loud = Play(a, 30);
        Assert.InRange(Hz(loud), 435, 445);
        Assert.InRange(loud.Max(), 0.23, 0.27);                                // ±0.25 at its loudest
        Reg(a, 8, 13);
        Play(a, 10);
        Assert.InRange(Play(a, 10).Max() / loud.Max(), 0.48, 0.52);            // two steps down: 6 dB

        At(a, Ym2149.ClockReg, 1_000_000);                                     // a CPC's clock: an octave down
        Reg(a, 8, 15);
        Play(a, 10);
        Assert.InRange(Hz(Play(a, 30)), 215, 225);
    }

    [Theory]
    [InlineData(0, new[] { 31, 15, 0, 0 })]                                    // \___
    [InlineData(4, new[] { 0, 16, 0, 0 })]                                     // /___
    [InlineData(8, new[] { 31, 15, 31, 15 })]                                  // \\\\
    [InlineData(10, new[] { 31, 15, 0, 16 })]                                  // \/\/
    [InlineData(11, new[] { 31, 15, 31, 31 })]                                 // \‾‾‾
    [InlineData(12, new[] { 0, 16, 0, 16 })]                                   // ////
    [InlineData(13, new[] { 0, 16, 31, 31 })]                                  // /‾‾‾
    [InlineData(14, new[] { 0, 16, 31, 15 })]                                  // /\/\
    public void The_YM_envelopes_shapes_go_as_the_chips(int shape, int[] want)
    {
        // a step every 60 ticks of 2 MHz / 8: a ramp of 32 steps in 7.68 ms, 368.6 samples
        var a = new Audio(new byte[16]);
        Reg(a, 8, 0x10);                                                       // channel A at the envelope's level
        Reg(a, 11, 60);
        Reg(a, 13, (uint)shape);
        var got = new List<int>();
        var done = 0;
        foreach (var at in new[] { 1, 185, 370, 555 })                         // its start, half way, the second ramp's start, half way
        {
            a.RenderTo(at);
            done = at;
            got.Add(a.Ym.EnvelopeLevel);
        }
        Assert.Equal(want, got);
        Assert.True(done < a.SamplesPerFrame);
    }

    [Fact]
    public void The_YMs_noise_is_no_tone()
    {
        var a = new Audio(new byte[16]);
        Reg(a, 6, 1);
        Reg(a, 7, 0x37);                                                       // channel A's noise only
        Reg(a, 8, 15);
        Play(a, 5);
        var s = Play(a, 10);
        Assert.True(s.Max() > 0.1 && s.Min() < -0.1, "it is heard");
        Assert.InRange(Hz(s), 5000, 40000);                                    // white: it crosses 0 all the time
    }

    [Fact]
    public void The_YMs_effects_a_SID_voice_and_a_digidrum_are_played_by_the_chip_at_their_rate()
    {
        // a SID voice: channel A's level on and off at 1000 Hz, its tone and noise off
        var a = new Audio(new byte[16]);
        Reg(a, 8, 15);
        At(a, Ym2149.FxReg + Ym2149.FxRate, Fixed(1000));
        At(a, Ym2149.FxReg, Ym2149.FxSid);
        Play(a, 5);
        Assert.InRange(Hz(Play(a, 30)), 990, 1010);

        // a digidrum: 4000 samples, 10 high and 10 low, at 10 kHz: 500 Hz for 0.4 s, then the channel's own level
        var ram = new byte[0x3000];
        for (var i = 0; i < 4000; i++) ram[0x1000 + i] = (byte)((i / 10) % 2 == 0 ? 100 : -100 & 0xFF);
        a = new Audio(ram);
        At(a, Ym2149.FxReg + 0x10 + Ym2149.FxAddr, 0x1000);                    // on channel B
        At(a, Ym2149.FxReg + 0x10 + Ym2149.FxLength, 4000);
        At(a, Ym2149.FxReg + 0x10 + Ym2149.FxRate, Fixed(10_000));
        At(a, Ym2149.FxReg + 0x10, Ym2149.FxDrum);
        var drum = Play(a, 12);
        Assert.InRange(Hz(drum[(48_000 / 20)..(48_000 / 20 * 3)]), 480, 520);  // (once the capacitor has settled)
        Play(a, 20);                                                           // (the capacitor's tail too)
        Assert.Equal((uint)Ym2149.FxNone, a.Read(Audio.YmBase + Ym2149.FxReg + 0x10, 4));
        Assert.True(Play(a, 30).Max(Math.Abs) < 0.01, "silent after it");
    }
}
