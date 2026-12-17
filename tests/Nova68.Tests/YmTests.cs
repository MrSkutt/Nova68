using System.Text;
using Nova68.Core;
using Nova68.Music;
using Nova68.Archives;

namespace Nova68.Tests;

/// <summary>YM songs made here (no song of unknown origin), played on the machine through NovaOS.</summary>
[Collection(nameof(CpuCollection))]
public class YmTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    /// <summary>A YM3 song: 14 registers a frame, stored register by register.</summary>
    internal static byte[] Ym3(params byte[][] frames)
    {
        var b = new List<byte>("YM3!"u8.ToArray());
        for (var r = 0; r < 14; r++)
            foreach (var f in frames) b.Add(f[r]);
        return [.. b];
    }

    /// <summary>A frame: channel A's tone at a period, at a volume, its mixer, the envelope's shape not written.</summary>
    private static byte[] Frame(int period, int volume, int mixer = 0x3E)
    {
        var r = new byte[16];
        r[0] = (byte)period; r[1] = (byte)(period >> 8);
        r[7] = (byte)mixer;
        r[8] = (byte)volume;
        r[13] = 0xFF;
        return r;
    }

    /// <summary>A YM5 song with one digidrum (8-bit, unsigned), its frames interleaved.</summary>
    private static byte[] Ym5(byte[] drum, params byte[][] frames)
    {
        var b = new List<byte>();
        void U16(int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }
        void U32(int v) { U16(v >> 16 & 0xFFFF); U16(v & 0xFFFF); }
        b.AddRange("YM5!LeOnArD!"u8.ToArray());
        U32(frames.Length); U32(1); U16(1); U32(2_000_000); U16(50); U32(0); U16(0);
        U32(drum.Length); b.AddRange(drum);
        b.AddRange("Drum test\0Nova 68\0\0"u8.ToArray());
        for (var r = 0; r < 16; r++)
            foreach (var f in frames) b.Add(f[r]);
        b.AddRange("End!"u8.ToArray());
        return [.. b];
    }

    /// <summary>The left channel's sound over <paramref name="frames"/> frames of the song played in NovaOS.</summary>
    private static (float[] Left, int Rate) Play(string name, byte[] song, int frames)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-ym-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));     // the player, an app
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "player.app"), Path.Combine(dir, "system", "apps", "player.app"));
        File.WriteAllBytes(Path.Combine(dir, name), song);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SongReader = (path, tune) => SongFiles.ToN68s(path, tune);
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 })    // the second icon, opened
            {
                m.Input.KeyDown(key);
                m.RunFrame(); m.RunFrame();
                m.Input.KeyUp(key);
                m.RunFrame(); m.RunFrame();
            }
            for (var i = 0; i < 5; i++) m.RunFrame();
            var left = new List<float>();
            for (var i = 0; i < frames; i++)
            {
                m.RunFrame();
                var s = m.Audio.FrameSamples;
                for (var k = 0; k < s.Length; k += 2) left.Add(s[k]);
            }
            return ([.. left], m.Audio.SampleRate);
        }
        finally { Directory.Delete(dir, true); }
    }

    private static double Hz(float[] s, int rate)
    {
        var ups = 0;
        for (var i = 1; i < s.Length; i++) if (s[i - 1] < 0 && s[i] >= 0) ups++;
        return ups * (double)rate / s.Length;
    }

    [Fact]
    public void A_YM_tone_plays_at_its_pitch_on_the_machine()
    {
        // channel A: period 284 at 2 MHz = 440 Hz, full volume, the tone only
        var frames = Enumerable.Repeat(Frame(284, 15), 150).ToArray();
        var (left, rate) = Play("song.ym", Ym3(frames), 60);
        Assert.InRange(Hz(left, rate), 430, 450);
        Assert.True(left.Max(Math.Abs) > 0.05f, "it is heard");
    }

    [Fact]
    public void A_YM_song_plays_on_the_YM2149_and_stopped_leaves_it_silent()
    {
        var ym = Ym3(Enumerable.Repeat(Frame(284, 15), 500).ToArray());
        var n68r = YmStream.From(YmFile.Read(ym, "t")).ToBytes();
        Assert.Equal((0, 1), (n68r[6] << 8 | n68r[7], n68r[0x24] << 8 | n68r[0x25]));   // no voices: the YM's flag

        var dir = Path.Combine(Path.GetTempPath(), $"nova68-ym-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "player.app"), Path.Combine(dir, "system", "apps", "player.app"));
        File.WriteAllBytes(Path.Combine(dir, "tone.ym"), ym);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SongReader = (path, tune) => SongFiles.ToN68s(path, tune);
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            void Key(int key)
            {
                m.Input.KeyDown(key); m.RunFrame(); m.RunFrame();
                m.Input.KeyUp(key); m.RunFrame(); m.RunFrame();
            }
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 }) Key(key);
            for (var i = 0; i < 10; i++) m.RunFrame();
            uint YmReg(int r) => m.Audio.Read(Audio.YmBase + (uint)r * 4, 4);
            Assert.Equal((15u, 0x3Eu, 284u & 0xFF), (YmReg(8), YmReg(7), YmReg(0)));
            m.Input.Text(" ");                                          // Space: stopped
            for (var i = 0; i < 4; i++) m.RunFrame();
            Assert.Equal((0u, 0x3Fu), (YmReg(8), YmReg(7)));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void A_song_the_player_cannot_play_is_passed_over_and_none_tried_twice(bool secondPlays)
    {
        var ym = Ym3(Enumerable.Repeat(Frame(284, 15), 500).ToArray());
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-ym-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "player.app"), Path.Combine(dir, "system", "apps", "player.app"));
        File.WriteAllBytes(Path.Combine(dir, "x1.ym"), ym);
        File.WriteAllBytes(Path.Combine(dir, "x2.ym"), ym);
        var tried = new List<string>();
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SongReader = (path, tune) =>
            {
                tried.Add(Path.GetFileName(path));
                return secondPlays && path.EndsWith("x2.ym", StringComparison.Ordinal) ? SongFiles.ToN68s(path, tune)
                    : throw new InvalidDataException("not a song it knows");
            };
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 })    // the second icon (x1.ym), opened
            {
                m.Input.KeyDown(key); m.RunFrame(); m.RunFrame();
                m.Input.KeyUp(key); m.RunFrame(); m.RunFrame();
            }
            for (var i = 0; i < 60; i++) m.RunFrame();
            Assert.Equal(["x1.ym", "x2.ym"], tried);
            uint YmReg(int r) => m.Audio.Read(Audio.YmBase + (uint)r * 4, 4);
            Assert.Equal(secondPlays ? 15u : 0u, YmReg(8));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_YM_packed_by_LHA_plays_too_its_CRC_checked()
    {
        var ym = Ym3(Enumerable.Repeat(Frame(284, 15), 50).ToArray());
        var name = "song.ym"u8.ToArray();
        var header = new List<byte> { 0, 0 };
        header.AddRange("-lh0-"u8.ToArray());
        void U32(int v) { for (var k = 0; k < 4; k++) header.Add((byte)(v >> 8 * k)); }
        U32(ym.Length); U32(ym.Length); U32(0);
        header.Add(0x20); header.Add(0);                       // attribute, level 0
        header.Add((byte)name.Length); header.AddRange(name);
        var crc = Lha.Crc16(ym);
        header.Add((byte)crc); header.Add((byte)(crc >> 8));
        header[0] = (byte)(header.Count - 2);
        var lha = header.Concat(ym).ToArray();
        Assert.True(Lha.IsLha(lha));
        Assert.Equal(ym, Lha.Unpack(lha));
        lha[^1] ^= 1;                                          // damaged: its CRC says so
        Assert.Throws<InvalidDataException>(() => Lha.Unpack(lha));
        Assert.Equal(0xBB3D, Lha.Crc16("123456789"u8.ToArray()));   // CRC-16/ARC's check value
    }

    [Fact]
    public void A_YM5_digidrum_plays_as_a_sample_at_the_timers_rate()
    {
        var drum = Enumerable.Range(0, 8000).Select(i => (byte)((i / 10) % 2 == 0 ? 0xF0 : 0x10)).ToArray();
        var start = Frame(1, 0, mixer: 0x3F);                  // tone and noise off: only the drum
        start[3] = 0x10;                                        // the digidrum on channel A …
        start[8] = 1 << 5;                                      // … number 0, the timer's pre-divider 4 …
        start[15] = 61;                                         // … and count: 2 457 600 / 4 / 61 = 10 072 Hz
        var frames = new[] { start }.Concat(Enumerable.Repeat(Frame(1, 0, mixer: 0x3F), 49)).ToArray();
        var song = YmFile.Read(Ym5(drum, frames), "t");
        Assert.Equal(("Drum test", "Nova 68"), (song.Title, song.Author));
        Assert.Single(song.Drums);
        var (left, rate) = Play("drum.ym", Ym5(drum, frames), 10);
        Assert.True(left.Max(Math.Abs) > 0.05f, "the drum is heard");
        // the sample: 10 bytes high, 10 low, at 10 072 Hz: about 504 Hz
        Assert.InRange(Hz(left[..(rate / 10)], rate), 450, 560);
    }
}
