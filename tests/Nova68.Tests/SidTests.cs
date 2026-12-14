using System.Security.Cryptography;
using System.Text;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>The 6502, and SID songs made here (no song of unknown origin), played through NovaOS.</summary>
[Collection(nameof(CpuCollection))]
public class SidTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static Cpu6502 Run(params byte[] code)
    {
        var cpu = new Cpu6502();
        code.CopyTo(cpu.Ram, 0x1000);
        Assert.True(cpu.Call(0x1000, 0, 100_000), "it returns");
        return cpu;
    }

    [Fact]
    public void The_6502_loops_adds_in_binary_and_decimal_and_reads_through_pointers()
    {
        // LDA #0, LDX #10, loop: STX $10, CLC, ADC $10, DEX, BNE loop, RTS: 10 + 9 + … + 1
        Assert.Equal(55, Run(0xA9, 0x00, 0xA2, 0x0A, 0x86, 0x10, 0x18, 0x65, 0x10, 0xCA, 0xD0, 0xF8, 0x60).A);
        // SED, 19 + 28 = 47 and 42 − 15 = 27, in decimal
        var d = Run(0xF8, 0xA9, 0x19, 0x18, 0x69, 0x28, 0x85, 0x20, 0x38, 0xA9, 0x42, 0xE9, 0x15, 0x85, 0x21, 0xD8, 0x60);
        Assert.Equal((0x47, 0x27), (d.Ram[0x20], d.Ram[0x21]));
        // ($FB),Y with $FB = $1234, Y = 2: $1236
        var cpu = new Cpu6502();
        new byte[] { 0xA9, 0x34, 0x85, 0xFB, 0xA9, 0x12, 0x85, 0xFC, 0xA0, 0x02, 0xB1, 0xFB, 0x60 }.CopyTo(cpu.Ram, 0x1000);
        cpu.Ram[0x1236] = 0x77;
        Assert.True(cpu.Call(0x1000));
        Assert.Equal(0x77, cpu.A);
    }

    [Fact]
    public void The_6502s_undocumented_instructions_and_its_cycles_are_as_the_chips()
    {
        var cpu = new Cpu6502();
        // LAX $30; DCP $31 (A = $5A: equal, Z), the flags kept; ISC $32 (A − ($32 + 1))
        new byte[] { 0xA7, 0x30, 0xC7, 0x31, 0x08, 0x68, 0x85, 0x40, 0xA9, 0x5A, 0x38, 0xE7, 0x32, 0x60 }.CopyTo(cpu.Ram, 0x1000);
        cpu.Ram[0x30] = 0x5A; cpu.Ram[0x31] = 0x5B; cpu.Ram[0x32] = 0x00;
        Assert.True(cpu.Call(0x1000));
        Assert.Equal(0x5A, cpu.X);
        Assert.Equal(0x5A, cpu.Ram[0x31]);
        Assert.True((cpu.Ram[0x40] & 2) != 0, "DCP: equal");
        Assert.Equal((1, 0x59), (cpu.Ram[0x32], cpu.A));
        // NOP, NOP, NOP, RTS: 2 + 2 + 2 + 6; LDA $10FF,X across a page: 5
        Assert.Equal(12, Run(0xEA, 0xEA, 0xEA, 0x60).Cycles);
        Assert.Equal(2 + 5 + 6, Run(0xA2, 0x01, 0xBD, 0xFF, 0x10, 0x60).Cycles);
    }

    /// <summary>A PSID: its init sets the volume, an envelope and a saw at 440 Hz, gate on; play does nothing.</summary>
    internal static byte[] Psid()
    {
        var header = new byte[0x7C];
        "PSID"u8.CopyTo(header);
        header[5] = 2; header[7] = 0x7C;                       // version 2, the program at $7C
        header[8] = 0x10; header[9] = 0x00;                     // loaded at $1000
        header[10] = 0x10; header[11] = 0x00;                   // init $1000
        header[12] = 0x10; header[13] = 0x20;                   // play $1020
        header[15] = 1; header[17] = 1;                         // one tune, the first
        Encoding.ASCII.GetBytes("Saw test").CopyTo(header, 0x16);
        Encoding.ASCII.GetBytes("Nova 68").CopyTo(header, 0x36);
        header[0x77] = 1 << 2;                                  // PAL
        const int fn = 7493;                                    // 440 Hz × 2²⁴ / 985 248
        var init = new byte[]
        {
            0xA9, 0x0F, 0x8D, 0x18, 0xD4,                       // LDA #$0F, STA $D418: volume 15
            0xA9, 0x00, 0x8D, 0x05, 0xD4,                       // attack and decay 0
            0xA9, 0xF0, 0x8D, 0x06, 0xD4,                       // sustain 15
            0xA9, fn & 0xFF, 0x8D, 0x00, 0xD4,
            0xA9, fn >> 8, 0x8D, 0x01, 0xD4,
            0xA9, 0x21, 0x8D, 0x04, 0xD4,                       // a saw, gate on
            0x60,
        };
        var program = new byte[0x21];
        init.CopyTo(program, 0);
        program[0x20] = 0x60;                                   // play: RTS
        return [.. header, .. program];
    }

    [Fact]
    public void A_SID_songs_saw_plays_at_its_pitch_on_the_machine()
    {
        var sid = SidFile.Read(Psid());
        Assert.Equal(("Saw test", "Nova 68", 0x1000, 0x1020), (sid.Name, sid.Author, sid.Load, sid.Play));
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-sid-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));     // the player, an app
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "player.app"), Path.Combine(dir, "system", "apps", "player.app"));
        File.WriteAllBytes(Path.Combine(dir, "saw.sid"), Psid());
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SongReader = (path, tune) => SongFiles.ToN68s(path, tune);
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 })
            {
                m.Input.KeyDown(key); m.RunFrame(); m.RunFrame();
                m.Input.KeyUp(key); m.RunFrame(); m.RunFrame();
            }
            for (var i = 0; i < 10; i++) m.RunFrame();
            var left = new List<float>();
            for (var i = 0; i < 60; i++)
            {
                m.RunFrame();
                var s = m.Audio.FrameSamples;
                for (var k = 0; k < s.Length; k += 2) left.Add(s[k]);
            }
            var ups = 0;
            for (var i = 1; i < left.Count; i++) if (left[i - 1] < 0 && left[i] >= 0) ups++;
            Assert.InRange(ups * (double)m.Audio.SampleRate / left.Count, 430, 450);
            Assert.True(left.Max(Math.Abs) > 0.05f, "it is heard");
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>A PSID of three tunes: a saw at 220, 440 and 880 Hz, chosen by the tune's number its init is given.</summary>
    internal static byte[] Tunes()
    {
        var song = Psid();
        song[15] = 3;                                           // three tunes, the first plays
        song[13] = 0x40;                                        // play $1040 (after the init and its tables)
        Encoding.ASCII.GetBytes("Tunes test").CopyTo(song, 0x16);
        var init = new byte[]
        {
            0xAA,                                               // TAX: the tune, from 0
            0xA9, 0x0F, 0x8D, 0x18, 0xD4,                       // volume 15
            0xA9, 0x00, 0x8D, 0x05, 0xD4,                       // attack and decay 0
            0xA9, 0xF0, 0x8D, 0x06, 0xD4,                       // sustain 15
            0xBD, 0x30, 0x10, 0x8D, 0x00, 0xD4,                 // LDA lows,X
            0xBD, 0x33, 0x10, 0x8D, 0x01, 0xD4,                 // LDA highs,X
            0xA9, 0x21, 0x8D, 0x04, 0xD4,                       // a saw, gate on
            0x60,
        };
        var program = new byte[0x41];
        init.CopyTo(program, 0);
        program[0x40] = 0x60;                                   // play: RTS
        int[] fn = [3746, 7493, 14986];                         // 220, 440 and 880 Hz × 2²⁴ / 985 248
        for (var i = 0; i < 3; i++) { program[0x30 + i] = (byte)fn[i]; program[0x33 + i] = (byte)(fn[i] >> 8); }
        return [.. song.AsSpan(0, 0x7C), .. program];
    }

    [Fact]
    public void A_SIDs_tunes_are_chosen_with_SONGs_fourth_argument_and_the_players_arrows()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-tunes-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "player.app"), Path.Combine(dir, "system", "apps", "player.app"));
        var path = Path.Combine(dir, "saw.sid");
        File.WriteAllBytes(path, Tunes());
        try
        {
            // the stream says which tune it is, of how many; one it has not is its own first
            foreach (var (asked, played) in new[] { (0, 1), (2, 2), (3, 3), (9, 1) })
            {
                var n68r = SongFiles.ToN68s(path, asked)!;
                Assert.Equal((played, 3), (n68r[0x20] << 8 | n68r[0x21], n68r[0x22] << 8 | n68r[0x23]));
            }

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SongReader = (p, tune) => SongFiles.ToN68s(p, tune);
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            void Key(int key)
            {
                m.Input.KeyDown(key); m.RunFrame(); m.RunFrame();
                m.Input.KeyUp(key); m.RunFrame(); m.RunFrame();
            }
            double Pitch()
            {
                for (var i = 0; i < 10; i++) m.RunFrame();
                var left = new List<float>();
                for (var i = 0; i < 30; i++)
                {
                    m.RunFrame();
                    var s = m.Audio.FrameSamples;
                    for (var k = 0; k < s.Length; k += 2) left.Add(s[k]);
                }
                var ups = 0;
                for (var i = 1; i < left.Count; i++) if (left[i - 1] < 0 && left[i] >= 0) ups++;
                return ups * (double)m.Audio.SampleRate / left.Count;
            }
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 }) Key(key);   // the song opened: the player plays it
            Assert.InRange(Pitch(), 210, 230);
            Key(0x51);                                                  // ↓ the next tune
            Assert.InRange(Pitch(), 430, 450);
            Key(0x52); Key(0x52);                                       // ↑ ↑: before the first, the last
            Assert.InRange(Pitch(), 860, 900);

            // the fourth argument is 0 again after every command (the ROM's calls set only three)
            m.Host.Write(HostInterface.Arg3, 2, 4);
            Assert.Equal(2u, m.Host.Read(HostInterface.Arg3, 4));
            m.Host.Write(HostInterface.Command, 999, 4);
            Assert.Equal(0u, m.Host.Read(HostInterface.Arg3, 4));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_6581s_filter_opens_slowly_then_steeply_and_an_8580s_evenly()
    {
        Assert.Equal(220, SidStream.CutoffHz(0, false));
        Assert.InRange(SidStream.CutoffHz(512, false), 400, 440);   // the 8580's is 3 kHz there
        Assert.InRange(SidStream.CutoffHz(896, false), 3100, 3300);
        Assert.Equal(18000, SidStream.CutoffHz(2047, false));
        Assert.Equal(30 + 512 * 5.8, SidStream.CutoffHz(512, true), 6);

        // a voice routed to the filter, low and band: both outputs, its cut-off the 6581's; and every
        // voice's decay and release as the SID's
        // play: low and band, volume 15; voice 1 routed; cut-off $40 << 3
        byte[] play = [0xA9, 0x3F, 0x8D, 0x18, 0xD4, 0xA9, 0x01, 0x8D, 0x17, 0xD4, 0xA9, 0x40, 0x8D, 0x16, 0xD4, 0x60];
        byte[] sid = [.. Psid().AsSpan(0, 0x7C + 0x20), .. play];
        sid[0x77] |= 1 << 4;                                        // made for the 6581
        var file = SidFile.Read(sid);
        Assert.False(file.Mos8580);
        sid[0x77] ^= 3 << 4;
        Assert.True(SidFile.Read(sid).Mos8580);                     // (for the 8580)
        var stream = SidStream.From(file, 0, 1);
        var writes = stream.Frames.SelectMany(f => f).ToList();
        Assert.Contains(writes, w => w is { Voice: 0, Register: Audio.VFilter, Value: Audio.FilterLowOut | Audio.FilterBandOut });
        var cutoff = writes.Last(w => w is { Voice: 0, Register: Audio.VCutoff }).Value / 65536.0;
        Assert.InRange(cutoff, 410, 430);
        Assert.All(new[] { 0, 1, 2 }, v => Assert.Contains(writes, w => w.Voice == v && w.Register == Audio.VEnvCurve && w.Value == 1));
    }

    [Fact]
    public void The_SIDs_envelope_starts_a_note_late_when_its_counter_must_wrap_round_first()
    {
        // attack 0 (a step every 9 cycles) from a release at C (3907): with the counter below 9 the
        // note rises at once; with it past 9 it waits for the 15-bit counter to wrap round (≈ 32 768 cycles)
        long Rise(long gateAt)
        {
            var e = new SidEnvelope();
            e.Write(6, 0xFC, 0);                                    // sustain F, release C
            e.Write(4, 0x00, 0);
            e.Write(4, 0x01, gateAt);                               // the gate set
            e.ClockTo(gateAt + 40_000);
            Assert.True(e.Level > 0);
            return e.RoseAt - gateAt;
        }
        Assert.InRange(Rise(3907 * 10 + 3), 1, 9);                  // the counter at 3 when it is set: 6 cycles on
        Assert.InRange(Rise(3907 * 10 + 2000), 30_000, 32_768);     // at 2000: on to 0x8000, then up to 9

        // a gate cleared before the attack's first step: the release wraps the level round to 255
        var drum = new SidEnvelope();
        drum.Write(6, 0x09, 0);
        drum.Write(4, 0x01, 5000);
        drum.Write(4, 0x00, 5050);                                  // (the attack still waiting for the wrap)
        drum.ClockTo(60_000);
        Assert.True(drum.RoseLetGo && drum.Level > 150, $"level {drum.Level}");   // (and falling at release 9)

        // a long stretch in one step is the same as many small ones
        var whole = new SidEnvelope();
        var steps = new SidEnvelope();
        foreach (var e in new[] { whole, steps })
        {
            e.Write(5, 0x29, 0);                                    // attack 2, decay 9
            e.Write(6, 0x8A, 0);                                    // sustain 8, release A
            e.Write(4, 0x01, 100);
        }
        whole.ClockTo(1_000_000);
        for (long t = 100; t <= 1_000_000; t += 997) steps.ClockTo(t);
        steps.ClockTo(1_000_000);
        Assert.Equal(0x88, whole.Level);
        Assert.Equal(whole.Level, steps.Level);
        whole.Write(4, 0x00, 1_000_000);
        steps.Write(4, 0x00, 1_000_000);
        whole.ClockTo(1_400_000);
        for (long t = 1_000_000; t <= 1_400_000; t += 333) steps.ClockTo(t);
        steps.ClockTo(1_400_000);
        Assert.Equal(whole.Level, steps.Level);
        Assert.InRange(whole.Level, 1, 0x87);                       // (falling, not yet silent)
    }

    /// <summary>A SID song (PSID, or RSID with its load address in its data) of a program loaded at $1000, init there, no play routine.</summary>
    private static byte[] Program(bool rsid, params byte[] program)
    {
        var header = new byte[0x7C];
        (rsid ? "RSID"u8 : "PSID"u8).CopyTo(header);
        header[5] = 2; header[7] = 0x7C;
        if (!rsid) header[8] = 0x10;                             // (an RSID says where in its data)
        header[10] = 0x10;                                      // init $1000, play 0: its own interrupts
        header[15] = 1; header[17] = 1;
        header[0x77] = 1 << 2;
        return rsid ? [.. header, 0x00, 0x10, .. program] : [.. header, .. program];
    }

    [Fact]
    public void A_SID_song_whose_init_sets_its_own_interrupt_plays_from_CIA_1s_timer()
    {
        // init: a saw on voice 1, then CIA 1's timer at 50 Hz (19 704 + 1 cycles) and the kernal's IRQ
        // vector to a handler that sets and clears the gate in turn: a note every second interrupt
        byte[] code =
        [
            0x78,                                               // SEI
            0xA9, 0x0F, 0x8D, 0x18, 0xD4,                       // volume 15
            0xA9, 0x00, 0x8D, 0x05, 0xD4, 0xA9, 0xF0, 0x8D, 0x06, 0xD4,
            0xA9, 0x45, 0x8D, 0x00, 0xD4, 0xA9, 0x1D, 0x8D, 0x01, 0xD4,
            0xA9, 0x40, 0x8D, 0x14, 0x03, 0xA9, 0x10, 0x8D, 0x15, 0x03,   // $0314 → $1040
            0xA9, 0xF8, 0x8D, 0x04, 0xDC, 0xA9, 0x4C, 0x8D, 0x05, 0xDC,   // CIA 1's latch $4CF8
            0xA9, 0x11, 0x8D, 0x0E, 0xDC,                       // started, loaded
            0x58, 0x60,                                         // CLI, RTS
        ];
        var handler = new byte[]
        {
            0xAD, 0x0D, 0xDC,                                   // LDA $DC0D: acknowledged
            0xAD, 0x60, 0x10, 0x49, 0x01, 0x8D, 0x60, 0x10,     // the gate in turn
            0x09, 0x20, 0x8D, 0x04, 0xD4,                       // a saw
            0x4C, 0x81, 0xEA,                                   // JMP $EA81: the kernal's end
        };
        var program = new byte[0x61];
        code.CopyTo(program, 0);
        handler.CopyTo(program, 0x40);
        var stream = SidStream.From(SidFile.Read(Program(false, program)), 0, 4);
        Assert.InRange(stream.Rate, 49.9, 50.1);
        var notes = stream.Frames.Sum(f => f.Count(w => w is { Voice: 0, Register: Audio.VCmd, Value: Audio.CmdKeyOn }));
        Assert.InRange(notes, 95, 101);                         // 4 s, a note every 40 ms
    }

    [Fact]
    public void An_RSIDs_digitized_sound_from_CIA_2s_NMIs_plays_as_a_sample_on_a_fourth_voice()
    {
        // init: the NMI vector ($0318, through the kernal's) to a handler that flips the volume between
        // 0 and 15, CIA 2's timer A at 125 cycles: 7882 NMIs a second, a square at 3941 Hz
        byte[] code =
        [
            0x78,
            0xA9, 0x30, 0x8D, 0x18, 0x03, 0xA9, 0x10, 0x8D, 0x19, 0x03,   // $0318 → $1030
            0xA9, 0x7C, 0x8D, 0x04, 0xDD, 0xA9, 0x00, 0x8D, 0x05, 0xDD,
            0xA9, 0x81, 0x8D, 0x0D, 0xDD,                       // timer A's NMI
            0xA9, 0x11, 0x8D, 0x0E, 0xDD,                       // started
            0x58, 0x60,
        ];
        var handler = new byte[]
        {
            0x48, 0xAD, 0x0D, 0xDD,                             // PHA, LDA $DD0D: acknowledged
            0xAD, 0x50, 0x10, 0x49, 0x0F, 0x8D, 0x50, 0x10,     // the level flipped
            0x8D, 0x18, 0xD4, 0x68, 0x40,                       // into the volume; PLA, RTI
        };
        var program = new byte[0x51];
        code.CopyTo(program, 0);
        handler.CopyTo(program, 0x30);
        var sid = SidFile.Read(Program(true, program));
        Assert.True(sid.Rsid);
        var stream = SidStream.From(sid, 0, 3);
        Assert.Equal(4, stream.Voices);
        var digi = Assert.Single(stream.Samples);
        var second = digi.AsSpan(16_000, 16_000);
        var crossings = 0;
        for (var i = 1; i < second.Length; i++) if ((second[i - 1] < 0) != (second[i] < 0)) crossings++;
        Assert.InRange(crossings, 7500, 8300);                  // twice a turn of 3941 Hz
        Assert.Contains(stream.Frames[0], w => w is { Voice: 3, Register: Audio.VCmd, Value: Audio.CmdKeyOn });
    }

    [Fact]
    public void HVSCs_song_lengths_are_found_by_the_songs_MD5_in_a_DOCUMENTS_folder_above_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-hvsc-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "DOCUMENTS"));
        Directory.CreateDirectory(Path.Combine(dir, "MUSICIANS", "N"));
        var song = Psid();
        var md5 = Convert.ToHexString(MD5.HashData(song)).ToLowerInvariant();
        File.WriteAllText(Path.Combine(dir, "DOCUMENTS", "Songlengths.md5"),
            $"[Database]\n; /MUSICIANS/N/saw.sid\n{md5}=1:23 0:04.500\n");
        var path = Path.Combine(dir, "MUSICIANS", "N", "saw.sid");
        File.WriteAllBytes(path, song);
        try
        {
            Assert.Equal([83, 4.5], SidStream.SongLengths(path, song));
            var stream = SidStream.From(SidFile.Read(song), 0, 83);
            Assert.InRange(stream.Frames.Count, 4160, 4162);      // 83 s at 50.125 frames a second
            Assert.Null(SidStream.SongLengths(path, [.. song, 0]));
        }
        finally { Directory.Delete(dir, true); }
    }
}
