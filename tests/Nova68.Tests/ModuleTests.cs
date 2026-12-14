using System.Text;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>Small modules made here, so that no module of unknown origin is needed.</summary>
internal static class Modules
{
    /// <summary>A square wave, 2000 bytes of 8-bit samples.</summary>
    private static sbyte Square(int i) => (sbyte)((i / 16) % 2 == 0 ? 100 : -100);

    /// <summary>A 4-channel ProTracker module: one pattern, C-2 on the first row with the square and C20.</summary>
    public static byte[] Mod()
    {
        var b = new byte[1084 + 1024 + 2000];
        Encoding.ASCII.GetBytes("test mod").CopyTo(b, 0);
        Encoding.ASCII.GetBytes("square").CopyTo(b, 20);
        b[20 + 22] = 1000 >> 8; b[20 + 23] = 1000 & 255;   // its length in words
        b[20 + 25] = 64;                                    // its volume
        b[20 + 29] = 1;                                     // a loop of one word: none
        b[950] = 1; b[951] = 127;                           // the song: one position, pattern 0
        Encoding.ASCII.GetBytes("M.K.").CopyTo(b, 1080);
        b[1084] = 428 >> 8; b[1085] = 428 & 255;            // sample 1, period 428, C20 (volume 32)
        b[1086] = 0x1C; b[1087] = 0x20;
        for (var i = 0; i < 2000; i++) b[1084 + 1024 + i] = (byte)Square(i);
        return b;
    }

    /// <summary>A 2-channel FastTracker 2 module: one pattern, C-4 at volume 64 on the first row, one sampled instrument.</summary>
    public static byte[] Xm()
    {
        var w = new List<byte>();
        void Str(string s, int n) { var a = new byte[n]; Encoding.ASCII.GetBytes(s).CopyTo(a, 0); w.AddRange(a); }
        void U16(int v) { w.Add((byte)v); w.Add((byte)(v >> 8)); }
        void U32(int v) { U16(v & 0xFFFF); U16(v >> 16); }
        Str("Extended Module: ", 17); Str("test xm", 20); w.Add(0x1A); Str("Nova 68 test", 20); U16(0x0104);
        U32(276);                                           // the header from here: 276 bytes
        U16(1); U16(0); U16(2); U16(1); U16(1); U16(1); U16(6); U16(125);   // length, restart, channels, patterns, instruments, linear, speed, BPM
        w.AddRange(new byte[256]);                          // the order: pattern 0
        var packed = new List<byte> { 0x87, 49, 1, 0x50 };  // C-4, instrument 1, volume 64
        for (var i = 1; i < 64 * 2; i++) packed.Add(0x80);
        U32(9); w.Add(0); U16(64); U16(packed.Count); w.AddRange(packed);
        var start = w.Count;                                // the instrument: one sample on every key
        U32(243); Str("square", 22); w.Add(0); U16(1); U32(40);
        while (w.Count < start + 243) w.Add(0);
        const int frames = 2000;                            // the sample: 8-bit, delta-coded
        U32(frames); U32(0); U32(0); w.Add(64); w.Add(0); w.Add(0); w.Add(128); w.Add(0); w.Add(0); Str("square", 22);
        sbyte last = 0;
        for (var i = 0; i < frames; i++) { var v = Square(i); w.Add((byte)(sbyte)(v - last)); last = v; }
        return w.ToArray();
    }

    /// <summary>A tracker song with a synth (no samples): C-4 on the first row.</summary>
    public static string Amostrk() =>
        "{\"Format\":\"AmosTracker\",\"Version\":1,\"Title\":\"Beep\",\"Speed\":6,\"Tempo\":125,\"Channels\":4,"
        + "\"Instruments\":[{\"Name\":\"Beep\",\"Wave\":\"Square\",\"Volume\":0.4,\"Sustain\":100}],"
        + "\"Order\":[0],\"Patterns\":[[\"C-4 01 ...\"" + string.Concat(Enumerable.Repeat(",\"--- .. ...\"", 63)) + "]]}";
}

[Collection(nameof(CpuCollection))]
public class ModuleTests
{
    private static readonly string Root = FindRoot();

    private static string FindRoot()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    [Fact]
    public void A_MOD_is_read_into_a_tracker_song_its_period_a_note_its_sample_kept_in_8_bits()
    {
        var imported = ModImport.Import(Modules.Mod(), "t");
        var song = imported.Song;
        Assert.Equal("test mod", song.Title);
        Assert.Equal(4, song.Channels);
        var inst = Assert.Single(song.Instruments);
        Assert.Equal("Sample", inst.Wave);
        Assert.Equal(64, inst.DefaultVolume);
        Assert.Equal(2000, imported.Sample(inst.Sample)!.Bytes8!.Length);
        var cell = song.Patterns[0][0, 0];
        Assert.Equal((60, 1, 'C', 0x20), (cell.Note, cell.Instrument, cell.Effect, cell.Param));
    }

    [Fact]
    public void An_XM_is_read_into_a_tracker_song_its_notes_volume_column_and_sample_kept()
    {
        var imported = XmImport.Import(Modules.Xm(), "t");
        var song = imported.Song;
        Assert.Equal("test xm", song.Title);
        var inst = Assert.Single(song.Instruments);
        var sample = imported.Sample(inst.Sample)!;
        Assert.Equal(2000, sample.Bytes8!.Length);
        Assert.Equal(-100, sample.Bytes8[16]);                // the deltas undone
        var cell = song.Patterns[0][0, 0];
        Assert.Equal((60, 1, 64), (cell.Note, cell.Instrument, cell.Volume));
    }

    [Theory]
    [InlineData("song.mod")]
    [InlineData("song.xm")]
    [InlineData("song.amostrk")]
    [InlineData("song.n68s")]
    public void Every_kind_of_song_becomes_an_n68s_and_something_else_is_none(string name)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-song").FullName;
        try
        {
            var path = Path.Combine(dir, name);
            WriteSong(path);
            var n68s = SongFiles.ToN68s(path);
            Assert.NotNull(n68s);
            Assert.Equal("N68S"u8.ToArray(), n68s[..4]);
            File.WriteAllText(Path.Combine(dir, "notes.txt"), "not a song");
            Assert.Null(SongFiles.ToN68s(Path.Combine(dir, "notes.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>The song by its file's kind: a MOD, an XM, a tracker song, or the tracker song made an .n68s.</summary>
    internal static void WriteSong(string path)
    {
        switch (Path.GetExtension(path))
        {
            case ".mod": File.WriteAllBytes(path, Modules.Mod()); break;
            case ".xm": File.WriteAllBytes(path, Modules.Xm()); break;
            case ".amostrk": File.WriteAllText(path, Modules.Amostrk()); break;
            default: File.WriteAllBytes(path, SongWriter.Write(TrackerSong.FromJson(Modules.Amostrk()), _ => null)); break;
        }
    }

    [Fact]
    public void The_hosts_SONG_gives_as_much_as_fits_and_the_whole_length_and_a_file_that_is_no_song_is_refused()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-song").FullName;
        try
        {
            WriteSong(Path.Combine(dir, "song.xm"));
            File.WriteAllText(Path.Combine(dir, "notes.txt"), "not a song");
            using var m = new Machine();
            m.Host.Mount(dir);
            m.Host.SongReader = (path, tune) => SongFiles.ToN68s(path, tune);
            "song.xm\0"u8.CopyTo(m.Bus.Ram.AsSpan(0x1000));
            "notes.txt\0"u8.CopyTo(m.Bus.Ram.AsSpan(0x1100));
            int Song(uint path, uint size)
            {
                m.Bus.Write32(0xFF05_0000 + HostInterface.Arg0, path);
                m.Bus.Write32(0xFF05_0000 + HostInterface.Arg1, 0x10000);
                m.Bus.Write32(0xFF05_0000 + HostInterface.Arg2, size);
                m.Bus.Write32(0xFF05_0000 + HostInterface.Command, HostInterface.CmdSong);
                return (int)m.Bus.Read32(0xFF05_0000 + HostInterface.Result);
            }
            var length = Song(0x1000, 0x100000);
            Assert.True(length > 2000, $"the whole song ({length})");
            Assert.Equal("N68S"u8.ToArray(), m.Bus.Ram[0x10000..0x10004]);
            m.Bus.Ram[0x10000 + 8] = 0xEE;
            Assert.Equal(length, Song(0x1000, 8));               // only its first 8 bytes copied
            Assert.Equal(0xEE, m.Bus.Ram[0x10000 + 8]);
            Assert.Equal(HostInterface.ErrNotSong, Song(0x1100, 0x100000));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("song.xm")]
    [InlineData("song.mod")]
    public void Basics_TRACK_LOAD_plays_a_module_as_it_is(string name)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-song").FullName;
        try
        {
            WriteSong(Path.Combine(dir, name));
            var path = Path.Combine(dir, "play.bas");
            File.WriteAllText(path, $"TRACK LOAD \"{name}\"\nTRACK PLAY\nDO\n  WAIT VBL\nLOOP\n");
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root, "sdk"));
            var r = BasicCompiler.CompileFile(path, options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "play.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SongReader = (p, tune) => SongFiles.ToN68s(p, tune);
            m.Host.BootPath = "play.n68";
            m.Reset();
            double sum = 0;
            for (var i = 0; i < 60; i++)
            {
                m.RunFrame();
                foreach (var v in m.Audio.FrameSamples) sum += v * v;
            }
            Assert.True(sum > 1, $"the module is heard ({sum:0.0})");
        }
        finally { Directory.Delete(dir, true); }
    }
}
