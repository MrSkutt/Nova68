using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

public class AudioEffectsTests
{
    private static uint Fixed(double x) => (uint)(int)Math.Round(x * 65536);
    private static void Set(Audio a, int voice, uint reg, double value) => a.Write((uint)voice * Audio.VoiceStride + reg, Fixed(value), 4);
    private static void SetInt(Audio a, int voice, uint reg, uint value) => a.Write((uint)voice * Audio.VoiceStride + reg, value, 4);
    private static void Global(Audio a, uint reg, double value) => a.Write(Audio.GlobalBase + reg, Fixed(value), 4);
    private static void GlobalInt(Audio a, uint reg, uint value) => a.Write(Audio.GlobalBase + reg, value, 4);

    private static float[] Frames(Audio a, int frames)
    {
        var all = new List<float>();
        for (var i = 0; i < frames; i++)
        {
            a.EndFrame();
            all.AddRange(a.FrameSamples.ToArray());
        }
        return all.ToArray();
    }

    private static double Energy(float[] s, int from, int to)
    {
        double e = 0;
        for (var i = from * 2; i < Math.Min(to * 2, s.Length); i++) e += s[i] * s[i];
        return e;
    }

    /// <summary>A short sine blip on voice 0: no attack, cut after <paramref name="frames"/> frames.</summary>
    private static void Blip(Audio a)
    {
        SetInt(a, 0, Audio.VWave, (uint)Audio.Wave.Sine);
        Set(a, 0, Audio.VPitch, 69);
        Set(a, 0, Audio.VAttack, 0);
        Set(a, 0, Audio.VDecay, 0);
        Set(a, 0, Audio.VSustain, 100);
        SetInt(a, 0, Audio.VCmd, Audio.CmdKeyOn);
    }

    [Fact]
    public void What_is_heard_is_copied_into_a_ring_in_RAM_sample_for_sample()
    {
        var ram = new byte[0x10000];
        var a = new Audio(ram);
        GlobalInt(a, Audio.GTapAddr, 0x1000);
        GlobalInt(a, Audio.GTapFrames, 1000);
        Blip(a);
        var heard = Frames(a, 2);                               // 2 × 800 samples: round the ring once
        Assert.Equal(600u, a.Read(Audio.GlobalBase + Audio.GTapPos, 4));
        for (var i = 0; i < 1000; i++)                          // the newest 1000: the ring, from 600 on
        {
            var at = 0x1000 + (600 + i) % 1000 * 2;
            var s = (short)(ram[at] << 8 | ram[at + 1]);
            var k = 600 + i;                                    // (sample k of the two frames)
            Assert.Equal((heard[k * 2] + heard[k * 2 + 1]) * 0.5 * 32767, s, 1.0);
        }
        Assert.Contains(Enumerable.Range(0, 1000), i => ram[0x1000 + i * 2] != 0);
        Assert.Equal(0, ram[0x1000 + 2000]);                    // nothing after it
        GlobalInt(a, Audio.GTapAddr, 0);                        // off: left as it is
        var before = ram.ToArray();
        Frames(a, 1);
        Assert.Equal(before, ram);
    }

    [Fact]
    public void Without_sends_the_effect_settings_change_nothing()
    {
        var plain = new Audio(new byte[16]);
        Blip(plain);
        var expected = Frames(plain, 10);

        var tuned = new Audio(new byte[16]);
        Global(tuned, Audio.GReverbSize, 90);
        Global(tuned, Audio.GDelayTime, 50);
        Global(tuned, Audio.GDelayFeedback, 80);
        GlobalInt(tuned, Audio.GDelayMode, 1);
        Blip(tuned);
        Assert.Equal(expected, Frames(tuned, 10));
    }

    [Fact]
    public void The_reverb_rings_on_after_the_voice_is_cut()
    {
        var a = new Audio(new byte[16]);
        Set(a, 0, Audio.VReverbSend, 100);
        Blip(a);
        Frames(a, 3);
        SetInt(a, 0, Audio.VCmd, Audio.CmdCut);
        Set(a, 0, Audio.VReverbSend, 0); // the tail still rings
        var tail = Frames(a, 30);
        Assert.True(Energy(tail, 0, 4800) > 0.01, "the reverb's tail");
        // Freeverb's two sides are spread, so left and right differ
        Assert.NotEqual(tail.Where((_, i) => i % 2 == 0).Take(2000), tail.Where((_, i) => i % 2 == 1).Take(2000));
    }

    [Fact]
    public void The_delay_repeats_after_its_time_and_ping_pongs()
    {
        var a = new Audio(new byte[16]);
        Global(a, Audio.GDelayTime, 100);     // 4800 samples
        Global(a, Audio.GDelayFeedback, 50);
        GlobalInt(a, Audio.GDelayMode, 1);
        Set(a, 0, Audio.VDelaySend, 100);
        Blip(a);
        var first = Frames(a, 1);              // 800 samples of sound
        SetInt(a, 0, Audio.VCmd, Audio.CmdCut);
        var rest = Frames(a, 29);              // from 800 to 24 000

        // Nothing between the note and the first repeat, then the repeat on the left only
        Assert.Equal(0, Energy(rest, 200, 3900));
        double left = 0, right = 0;
        for (var i = 4000; i < 4800; i++)
        {
            left += rest[i * 2] * rest[i * 2];
            right += rest[i * 2 + 1] * rest[i * 2 + 1];
        }
        Assert.True(left > 1, $"the first repeat on the left ({left})");
        Assert.Equal(0, right);
        // The second repeat is on the right
        double right2 = 0;
        for (var i = 8800; i < 9600; i++) right2 += rest[i * 2 + 1] * rest[i * 2 + 1];
        Assert.True(right2 > 0.1, $"the second repeat on the right ({right2})");
        Assert.True(Energy(first, 0, 800) > 1);
    }

    [Fact]
    public void The_stream_plays_from_ram_at_its_own_rate()
    {
        var ram = new byte[0x2000];
        // 16-bit mono: 0.25, 0.5, 0.25, 0.5 …
        for (var i = 0; i < 8; i++)
        {
            var v = (short)(i % 2 == 0 ? 8192 : 16384);
            ram[0x1000 + i * 2] = (byte)(v >> 8);
            ram[0x1001 + i * 2] = (byte)v;
        }
        var a = new Audio(ram);
        GlobalInt(a, Audio.GStreamAddr, 0x1000);
        GlobalInt(a, Audio.GStreamFrames, 8);
        GlobalInt(a, Audio.GStreamRate, 24_000); // half the chip's rate: each frame twice, with a linear step in between
        GlobalInt(a, Audio.GStreamCtrl, Audio.StreamOn | (uint)(Audio.StreamMono16 << 4));
        var s = Frames(a, 1);
        Assert.Equal(0.25f, s[0], 4);
        Assert.Equal(0.375f, s[2], 4);
        Assert.Equal(0.5f, s[4], 4);
        Assert.Equal(s[0], s[1]); // mono: the same on both sides
        // 800 samples at half speed = 400 frames = 50 times round the 8-frame buffer
        Assert.Equal(0u, a.Read(Audio.GlobalBase + Audio.GStreamPos, 4));
    }
}

[Collection(nameof(CpuCollection))]
public class AudioStreamMachineTests
{
    [Fact]
    public void The_stream_interrupts_at_each_half_of_its_buffer()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();

        var options = new AssemblerOptions { Format = OutputFormat.Raw };
        options.IncludePaths.Add(Path.Combine(FindRoot(), "sdk"));
        var r = M68kAssembler.AssembleText("""
                    include "hardware.i"
                    org     $100000
                    move.l  #irq,(VEC_LEVEL4).w
                    lea     AUD+AUD_GLOBAL,a0
                    move.l  #$200000,AUD_STREAM_ADDR(a0)
                    move.l  #1200,AUD_STREAM_FRAMES(a0)      ; halves of 600 samples
                    move.l  #STREAM_ON|STREAM_IRQ,AUD_STREAM_CTRL(a0)
                    or.l    #1<<IRQ_STREAM,SYS+SYS_IRQ_ENABLE
                    move.w  #$2000,sr
            wait:   bra.s   wait

            irq:    addq.l  #1,d7
                    move.l  AUD+AUD_GLOBAL+AUD_STREAM_CTRL,d6  ; bit 8: which half plays now
                    move.l  #1<<IRQ_STREAM,SYS+SYS_IRQ_PENDING
                    rte
            """, Path.Combine(FindRoot(), "stream.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        r.Output.CopyTo(m.Bus.Ram, 0x100000);
        m.Cpu[CpuRegister.PC] = 0x100000;
        m.Cpu[CpuRegister.D7] = 0;

        for (var i = 0; i < 30; i++) m.RunFrame();
        // 29 frames of 800 samples after the start = 23 200 samples ≈ 38.7 halves of 600
        var count = m.Cpu[CpuRegister.D7];
        Assert.InRange(count, 37u, 40u);
    }

    private static string FindRoot()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }
}
