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
            m.Host.SongReader = path => SongFiles.ToN68s(path);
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
