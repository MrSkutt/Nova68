using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class TimerTests
{
    private static uint Fixed(double x) => (uint)(int)Math.Round(x * 65536);

    private static Machine Boot(ushort[] code)
    {
        var rom = new byte[8 + code.Length * 2];
        BinaryPrimitives.WriteUInt32BigEndian(rom, 0x0001_0000);
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), MemoryMap.RomBase + 8);
        for (var i = 0; i < code.Length; i++)
            BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(8 + i * 2), code[i]);
        var m = new Machine();
        m.LoadRom(rom);
        m.Reset();
        return m;
    }

    [Theory]
    [InlineData(960.0, 50)]   // tempo 125: 50 ticks per second
    [InlineData(937.5, 51)]   // tempo 128: 51.2 ticks per second, tick k comes on sample ⌈937.5·k⌉ − 1
    public void Timer_ticks_follow_the_sample_clock(double period, uint expected)
    {
        using var m = Boot([0x60FE]); // bra.s *
        m.System.Write(SystemRegisters.TimerPeriod, Fixed(period), 4);
        m.System.Write(SystemRegisters.TimerCtrl, SystemTimer.CtrlRun, 4);
        for (var i = 0; i < 60; i++)
            m.RunFrame();

        Assert.Equal(expected, m.System.Read(SystemRegisters.TimerTicks, 4));
        Assert.Equal(1u << Machine.TimerLevel, m.System.Read(SystemRegisters.IrqPending, 4) & (1u << Machine.TimerLevel));
    }

    /// <summary>
    /// The interrupt routine first waits a while and then does key on on a triangle voice.
    /// Returns the first audible sample counted from the start of the sound.
    /// </summary>
    private static int Onset(bool sync)
    {
        using var m = Boot(
        [
            0x41FA, 0x0034,                         // lea     handler(pc),a0
            0x21C8, 0x0074,                         // move.l  a0,$74.w            level 5
            0x43F9, 0xFF03, 0x0000,                 // lea     $ff030000,a1        voice 0
            0x237C, 0x0000, 0x0001, 0x0010,         // move.l  #1,$10(a1)          triangle
            0x42A9, 0x002C,                         // clr.l   $2c(a1)             attack 0
            0x42A9, 0x0030,                         // clr.l   $30(a1)             decay 0
            0x237C, 0x0064, 0x0000, 0x0034,         // move.l  #100<<16,$34(a1)    sustain 100 %
            0x23FC, 0x0000, 0x0020, 0xFF00, 0x0014, // move.l  #$20,$ff000014      enable level 5
            0x46FC, 0x2000,                         // move.w  #$2000,sr
            0x60FE,                                 // bra.s   *
            0x303C, 0x0BB8,                         // handler: move.w #3000,d0
            0x51C8, 0xFFFE,                         // d: dbf  d0,d
            0x22BC, 0x0000, 0x0001,                 // move.l  #1,(a1)             key on
            0x23FC, 0x0000, 0x0020, 0xFF00, 0x0010, // move.l  #$20,$ff000010      acknowledge
            0x4E73,                                 // rte
        ]);
        m.RunFrame(); // the program sets up the voice and the interrupt

        // The timer starts at the frame boundary, sample 800: the first tick at 800 + ⌈1000.5⌉ − 1 = 1800
        m.System.Write(SystemRegisters.TimerPeriod, Fixed(1000.5), 4);
        m.System.Write(SystemRegisters.TimerCtrl, SystemTimer.CtrlRun | (sync ? SystemTimer.CtrlSync : 0), 4);

        for (var frame = 1; frame < 4; frame++)
        {
            m.RunFrame();
            var s = m.Audio.FrameSamples;
            for (var i = 0; i < m.Audio.SamplesPerFrame; i++)
                if (s[i * 2] != 0)
                    return frame * m.Audio.SamplesPerFrame + i;
        }
        return -1;
    }

    [Fact]
    public void The_idle_count_counts_the_cycles_the_CPU_waits_in_STOP_and_not_its_interrupts()
    {
        const uint second = Timing.CyclesPerFrame * 60u;
        uint IdleOver(Machine m, int frames)
        {
            var start = m.System.Read(SystemRegisters.IdleCount, 4);
            for (var i = 0; i < frames; i++) m.RunFrame();
            return m.System.Read(SystemRegisters.IdleCount, 4) - start;
        }
        using (var m = Boot([0x4E72, 0x2700, 0x60FE]))                     // stop #$2700: waiting, for ever
            Assert.InRange(IdleOver(m, 60), second - 100, second);
        using (var m = Boot([0x60FE]))                                     // bra.s *: never
            Assert.Equal(0u, IdleOver(m, 60));
        using (var w = Boot(
        [
            0x41FA, 0x001A,                         // lea     handler(pc),a0
            0x21C8, 0x0074,                         // move.l  a0,$74.w            level 5
            0x23FC, 0x0000, 0x0020, 0xFF00, 0x0014, // move.l  #$20,$ff000014      enable level 5
            0x46FC, 0x2000,                         // move.w  #$2000,sr
            0x4E72, 0x2000,                         // loop: stop #$2000
            0x60FA,                                 // bra.s   loop
            0x303C, 0x270F,                         // handler: move.w #9999,d0
            0x51C8, 0xFFFE,                         // d: dbf  d0,d
            0x23FC, 0x0000, 0x0020, 0xFF00, 0x0010, // move.l  #$20,$ff000010      acknowledge
            0x4E73,                                 // rte
        ]))
        {
            w.RunFrame();
            w.System.Write(SystemRegisters.TimerPeriod, Fixed(960), 4);        // 50 times a second
            w.System.Write(SystemRegisters.TimerCtrl, SystemTimer.CtrlRun, 4);
            var busy = second - IdleOver(w, 60);                               // the routine's 50 × 10 000 loops
            Assert.InRange(busy, 50u * 10_000, 50u * 10_000 * 20);
        }
    }

    [Fact]
    public void Audio_sync_puts_interrupt_writes_on_the_tick_sample()
    {
        Assert.Equal(1800, Onset(sync: true));
        Assert.InRange(Onset(sync: false), 1803, 1900);
    }
}
