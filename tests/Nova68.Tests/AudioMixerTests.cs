using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The sound chip's mixer: faders, mute and solo after what programs set, meters, the master.</summary>
public class AudioMixerTests
{
    private static uint Fixed(double x) => (uint)(int)Math.Round(x * 65536);
    private static double Percent(uint v) => (int)v / 65536.0;

    private static void Mix(Audio a, uint reg, uint value) => a.Write(Audio.GlobalBase + reg, value, 4);
    private static uint Read(Audio a, uint reg) => a.Read(Audio.GlobalBase + reg, 4);
    private static uint Strip(int n, uint field) => Audio.GMixStrip + (uint)n * Audio.MixStripSize + field;

    private static void Tone(Audio a, int voice, double pitch)
    {
        void Set(uint reg, double v) => a.Write((uint)voice * Audio.VoiceStride + reg, Fixed(v), 4);
        a.Write((uint)voice * Audio.VoiceStride + Audio.VWave, (uint)Audio.Wave.Square, 4);
        Set(Audio.VPitch, pitch);
        Set(Audio.VAttack, 0);
        Set(Audio.VDecay, 0);
        Set(Audio.VSustain, 100);
        Set(Audio.VVolume, 40);
        a.Write((uint)voice * Audio.VoiceStride + Audio.VCmd, Audio.CmdKeyOn, 4);
    }

    /// <summary>The loudest sample of a frame (after a frame for the voices to settle).</summary>
    private static double Loudest(Audio a)
    {
        a.EndFrame();
        a.EndFrame();
        var max = 0.0;
        foreach (var s in a.FrameSamples) max = Math.Max(max, Math.Abs(s));
        return max;
    }

    [Fact]
    public void Its_faders_start_at_all_and_stay_where_they_are_after_a_reset()
    {
        var a = new Audio(new byte[16]);
        Assert.Equal(Fixed(100), Read(a, Audio.GMixMaster));
        Assert.Equal(Fixed(100), Read(a, Strip(0, Audio.MixGain)));
        Assert.Equal(Fixed(100), Read(a, Strip(Audio.MixDelay, Audio.MixGain)));
        Mix(a, Strip(5, Audio.MixGain), Fixed(40));
        Mix(a, Strip(5, Audio.MixFlags), Audio.MixMuted | 0xF0);           // only its bits kept
        Mix(a, Audio.GMixMaster, Fixed(70));
        a.Reset();
        Assert.Equal(Fixed(40), Read(a, Strip(5, Audio.MixGain)));
        Assert.Equal(Audio.MixMuted, Read(a, Strip(5, Audio.MixFlags)));
        Assert.Equal(Fixed(70), Read(a, Audio.GMixMaster));
        Assert.Equal(Fixed(100), Read(a, Audio.GMasterVolume));          // the program's own: reset as before
    }

    [Fact]
    public void A_strips_fader_mute_and_solo_and_the_master_set_what_is_heard()
    {
        var a = new Audio(new byte[16]);
        Tone(a, 0, 57);
        var full = Loudest(a);
        Assert.True(full > 0.1);
        Mix(a, Strip(0, Audio.MixGain), Fixed(50));
        Assert.Equal(full / 2, Loudest(a), 2);
        Mix(a, Audio.GMixMaster, Fixed(50));
        Assert.Equal(full / 4, Loudest(a), 2);
        Mix(a, Audio.GMixMasterFlags, Audio.MixMuted);
        Assert.Equal(0, Loudest(a));
        Mix(a, Audio.GMixMasterFlags, 0);
        Mix(a, Audio.GMixMaster, Fixed(100));
        Mix(a, Strip(0, Audio.MixGain), Fixed(100));

        Tone(a, 1, 64);
        Mix(a, Strip(1, Audio.MixFlags), Audio.MixSolo);               // voice 1 alone: voice 0 not heard
        Read(a, Strip(0, Audio.MixLevel));
        Read(a, Strip(1, Audio.MixLevel));
        Loudest(a);
        Assert.Equal(0, Percent(Read(a, Strip(0, Audio.MixLevel))));
        Assert.True(Percent(Read(a, Strip(1, Audio.MixLevel))) > 10);
        Mix(a, Strip(1, Audio.MixFlags), Audio.MixSolo | Audio.MixMuted); // soloed and muted: neither
        Assert.Equal(0, Loudest(a));
        Mix(a, Strip(1, Audio.MixFlags), 0);
        Mix(a, Strip(0, Audio.MixFlags), Audio.MixMuted);
        Assert.True(Loudest(a) > 0.1);
        Assert.Equal(0, Percent(Read(a, Strip(0, Audio.MixLevel))));
    }

    [Fact]
    public void Its_meters_tell_the_loudest_since_they_were_read()
    {
        var a = new Audio(new byte[16]);
        Tone(a, 3, 60);
        var loudest = Loudest(a);
        var left = Percent(Read(a, Audio.GMixLevelL));
        Assert.Equal(loudest * 100, Math.Max(left, Percent(Read(a, Audio.GMixLevelR))), 0);
        Assert.True(Percent(Read(a, Strip(3, Audio.MixLevel))) > 10);
        Assert.Equal(0u, Read(a, Strip(3, Audio.MixLevel)));             // read: from nothing again
        Assert.Equal(0u, Read(a, Audio.GMixLevelL));
        Mix(a, Strip(3, Audio.MixGain), Fixed(25));                      // after the fader
        Loudest(a);
        var quarter = Percent(Read(a, Strip(3, Audio.MixLevel)));
        Mix(a, Strip(3, Audio.MixGain), Fixed(100));
        Loudest(a);
        Assert.Equal(quarter * 4, Percent(Read(a, Strip(3, Audio.MixLevel))), 0);
    }

    [Fact]
    public void The_YMs_channels_have_strips_of_their_own()
    {
        var a = new Audio(new byte[16]);
        void Ym(int reg, uint value) => a.Write(Audio.YmBase + (uint)reg * 4, value, 4);
        Ym(0, 200); Ym(1, 0);                                            // A: a tone, loud
        Ym(7, 0b111110);
        Ym(8, 15);
        var full = Loudest(a);
        Assert.True(full > 0.05);
        Assert.True(Percent(Read(a, Strip(Audio.MixYm, Audio.MixLevel))) > 5);
        Assert.Equal(0u, Read(a, Strip(Audio.MixYm + 1, Audio.MixLevel)));
        Mix(a, Strip(Audio.MixYm, Audio.MixFlags), Audio.MixMuted);
        for (var i = 0; i < 10; i++) a.EndFrame();                       // (the capacitor lets go)
        Assert.True(Loudest(a) < full / 10);
    }
}
