using System.Buffers.Binary;
using System.Text;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>NovaOS's tracker's 303 lines and drum grooves (HOST_TRACKMAKE), as the host makes them.</summary>
public class TrackMakeTests
{
    private const int Room = 0x1002800 + 0x100000;
    private readonly TrackFiles _tracks = new();
    private readonly byte[] _image = new byte[Room];
    private readonly byte[] _line = new byte[TrackFiles.MakeSize], _drums = new byte[TrackFiles.MakeSize];

    public TrackMakeTests()
    {
        _tracks.Read(null, "")!.CopyTo(_image, 0);
        W(_drums, 0, 1);
        foreach (var b in new[] { _line, _drums }) { W(b, 6, -1); W(b, 44, -1); W(b, 46, -1); W(b, 40, 16); }
        W(_line, 48, 33); W(_line, 52, 80); W(_line, 54, 30); W(_line, 56, 35); W(_line, 58, 35);
        W(_drums, 84, 20); W(_drums, 86, 50);
    }

    private static int W(byte[] b, int at, int value) { BinaryPrimitives.WriteInt16BigEndian(b.AsSpan(at), (short)value); return value; }
    private static int W(byte[] b, int at) => BinaryPrimitives.ReadInt16BigEndian(b.AsSpan(at));
    private static string T(byte[] b, int at, int size) => Encoding.UTF8.GetString(b.AsSpan(at, size)).Split('\0')[0];
    private int Do(byte[] block, int op, int value = 0, string? kept = null) => _tracks.Make(_image, block, op, (uint)value, default, kept);

    private TrackerSong Saved()
    {
        var path = Path.Combine(Path.GetTempPath(), $"nova68-{Guid.NewGuid():N}.amostrk");
        try { _tracks.Write(_image.AsSpan(0, _tracks.Length(_image)), path); return TrackerSong.Load(path); }
        finally { File.Delete(path); File.Delete(Path.ChangeExtension(path, ".n68s")); }
    }

    private byte[] Song(byte[]? line = null, byte[]? drums = null)
    {
        W(_image, 24, TrackFiles.PlayPattern);
        W(_image, 26, 0);
        return _tracks.Compile(_image.AsSpan(0, _tracks.Length(_image)), null, line, drums)!;
    }

    [Fact]
    public void A_line_is_heard_before_it_is_written_and_the_same_after()
    {
        Assert.Equal(0, Do(_line, TrackFiles.MakeRead));                            // nothing there: channel 1 for it, the library's 303
        Assert.Equal((0, 0), (W(_line, 4), W(_line, 42)));
        Assert.Equal(("420 Hz", "80 %"), (T(_line, 84, 12), T(_line, 96, 12)));
        Assert.Equal(0, Do(_line, TrackFiles.MakeRandom, 1234));
        Assert.Equal(("By chance", "A-1", "Minor Pentatonic"), (T(_line, 8, 32), T(_line, 192, 8), T(_line, 200, 24)));
        Assert.Equal(0b10010101001, W(_line, 62));
        var (without, tried) = (Song(), Song(_line));
        Assert.NotEqual(without, tried);
        Assert.Empty(Saved().Instruments);                                          // only heard: the image is as it was
        Assert.Equal(0, Do(_line, TrackFiles.MakeIsIn));
        Assert.Equal(0, Do(_line, TrackFiles.MakeWrite));
        Assert.Equal(1, Do(_line, TrackFiles.MakeIsIn));
        Assert.Equal(tried, Song());                                                // written: the same is heard
        Assert.Equal(tried, Song(_line));
        var song = Saved();
        Assert.Equal("303 Style Saw", Assert.Single(song.Instruments).Name);
        Assert.True(song.Instruments[0].Ladder);
        Assert.Contains(Enumerable.Range(0, 64), r => song.Patterns[0][r, 0].Effect == 'X');
        // Read again from the pattern, it is the same line
        var again = (byte[])_line.Clone();
        again.AsSpan(256, 128).Clear();
        Assert.Equal(1, Do(again, TrackFiles.MakeRead));
        Assert.Equal("In the pattern now", T(again, 8, 32));
        Assert.Equal(1, Do(again, TrackFiles.MakeIsIn));
    }

    [Fact]
    public void A_line_moved_leaves_its_channel_and_never_goes_over_other_notes()
    {
        Do(_line, TrackFiles.MakeRead);
        Do(_line, TrackFiles.MakeRandom, 5);
        Do(_line, TrackFiles.MakeWrite);
        _image[0x2800 + 256 * 3 + 8 + 0] = 60;                                      // somebody else's note in channel 2
        _image[0x2800 + 256 * 3 + 8 + 1] = 9;
        Assert.Equal(0, Do(_line, TrackFiles.MakeChannel, 1));
        Assert.Equal(2, W(_line, 4));                                               // past it, to channel 3
        Assert.Equal(0, Do(_line, TrackFiles.MakeWrite));
        var p = Saved().Patterns[0];
        Assert.All(Enumerable.Range(0, 64), r => Assert.Equal(TrackerCell.Empty, p[r, 0]));
        Assert.Equal((60, 9), (p[3, 1].Note, p[3, 1].Instrument));
        Assert.True(p[0, 2].Note > 0);
        W(_line, 4, 1);
        Assert.Equal(TrackFiles.MakeTaken, Do(_line, TrackFiles.MakeWrite));
        W(_line, 4, 2);
        for (var k = 0; k < 40; k++) Do(_line, TrackFiles.MakeChannel, 1);          // … at most one channel more than the song has
        Assert.Equal(4, W(_line, 4));
        Assert.Equal(0, Do(_line, TrackFiles.MakeWrite));
        Assert.Equal(5, Saved().Channels);
    }

    [Fact]
    public void For_a_position_a_line_goes_into_the_pattern_its_channel_has_of_its_own_there()
    {
        // A second pattern of 64 rows, which the first channel plays at the one position there is
        W(_image, 14, 2);
        W(_image, 0x400 + 2, 64);
        for (var at = 0x2800 + 0x10000; at < 0x2800 + 0x20000; at += 8) _image[at + 2] = 0xFF;
        W(_image, 18, TrackFiles.FlagChannelOrder);
        W(_image, TrackFiles.OwnAt, 2);
        W(_line, 600, 1);
        Do(_line, TrackFiles.MakeRead);
        Assert.Equal((0, 0), (W(_line, 2), W(_line, 4)));
        Do(_line, TrackFiles.MakeRandom, 1234);
        byte[] Place(byte[]? line)
        {
            W(_image, 24, TrackFiles.PlayPlace);
            W(_image, 26, 0);
            return _tracks.Compile(_image.AsSpan(0, _tracks.Length(_image)), null, line, null)!;
        }
        var tried = Place(_line);
        Assert.NotEqual(Place(null), tried);
        Assert.Equal(0, Do(_line, TrackFiles.MakeWrite));
        Assert.Equal(1, Do(_line, TrackFiles.MakeIsIn));
        Assert.Equal(tried, Place(null));                                           // written: the same is heard
        var song = Saved();
        Assert.Equal((0, 1), (song.PatternAt(0, 1), song.PatternAt(0, 0)));
        Assert.All(Enumerable.Range(0, 64), r => Assert.Equal(TrackerCell.Empty, song.Patterns[0][r, 0]));
        Assert.Contains(Enumerable.Range(0, 64), r => song.Patterns[1][r, 0].Note > 0);
        // For the pattern alone it is not there
        var alone = (byte[])_line.Clone();
        W(alone, 600, 0);
        Assert.Equal(0, Do(alone, TrackFiles.MakeIsIn));
    }

    [Fact]
    public void The_knobs_are_the_songs_303s_once_it_has_one()
    {
        Do(_line, TrackFiles.MakeRead);
        Do(_line, TrackFiles.MakeTake, 0);
        Assert.Equal("Silver Box", T(_line, 8, 32));
        W(_line, 64, 1000);
        W(_line, 60, 1);
        Assert.Equal(0, Do(_line, TrackFiles.MakeSound));                           // not in the song yet: only its own
        Assert.Equal("6000 Hz", T(_line, 84, 12));
        Do(_line, TrackFiles.MakeWrite);
        var inst = Saved().Instruments[0];
        Assert.Equal((6000, "Square", 80, 520), (inst.Cutoff, inst.Wave, inst.Resonance, inst.FilterEnvDecay));
        W(_line, 64 + 2, 0);
        W(_line, 64 + 14, 500);
        Assert.Equal(1, Do(_line, TrackFiles.MakeSound));                           // in it: at once
        inst = Saved().Instruments[0];
        Assert.Equal((0, 30, 3), (inst.Resonance, inst.EchoMix, inst.EchoSyncRows));
    }

    [Fact]
    public void A_groove_is_tried_written_read_and_kept_out_of_the_lines_channel()
    {
        Do(_line, TrackFiles.MakeRead);
        Do(_line, TrackFiles.MakeRandom, 5);
        W(_drums, 6, 0);                                                            // the line's window has channel 1
        Assert.Equal(0, Do(_drums, TrackFiles.MakeRead));
        Assert.Equal(1, W(_drums, 4));                                              // four from channel 2: one more than there are
        Assert.Equal(0, Do(_drums, TrackFiles.MakeTake, 4));
        Assert.Equal(("Techno", "909 Style", 134, 4), (T(_drums, 8, 32), T(_drums, 48, 24), W(_drums, 72), W(_drums, 90)));
        W(_drums, 88, 1);
        var tried = Song(_line, _drums);
        Assert.Equal(0, Do(_drums, TrackFiles.MakeWrite));
        W(_line, 6, 1);
        Assert.Equal(0, Do(_line, TrackFiles.MakeWrite));
        Assert.Equal(1, Do(_drums, TrackFiles.MakeIsIn));
        var song = Saved();
        Assert.Equal((5, 134), (song.Channels, song.Tempo));
        Assert.Equal(["909 Style", "303 Style Saw"], song.Instruments.Select(i => i.Name));
        // (tried, the line's 303 came first: the same but for the instruments' order)
        Assert.Equal(tried.Length, Song().Length);
        var again = new byte[TrackFiles.MakeSize];
        W(again, 0, 1); W(again, 6, 0);
        Assert.Equal(1, Do(again, TrackFiles.MakeRead));
        Assert.Equal((1, 16, "909 Style"), (W(again, 4), W(again, 40), T(again, 48, 24)));
        Assert.Equal(1, Do(again, TrackFiles.MakeIsIn));
        Assert.Equal(DrumGrooves.All[4].Voices.Select(v => v.Voice).Order(), Enumerable.Range(0, W(again, 90)).Select(r => T(again, 96 + r * 48, 4)).Order());
        // Another channel, another kit, another sound, volumes by chance
        Assert.Equal(TrackFiles.MakeBad, Do(again, TrackFiles.MakeChannel, -1));
        Assert.Equal(0, Do(again, TrackFiles.MakeKit, 1));
        Assert.Equal("808 Style", T(again, 48, 24));
        var first = T(again, 96, 4);
        Assert.Equal(0, Do(again, TrackFiles.MakeVoice, 0));
        Assert.NotEqual(first, T(again, 96, 4));
        Assert.Equal(0, Do(again, TrackFiles.MakeVoice, 0x100));
        Assert.Equal(first, T(again, 96, 4));
        Assert.Equal(0, Do(again, TrackFiles.MakeVoice, 99));                       // a drum more
        Assert.Equal(5, W(again, 90));
        W(again, 84, 10); W(again, 86, 12);
        Assert.Equal(0, Do(again, TrackFiles.MakeRandom, 77));
        Assert.All(again.AsSpan(96 + 8, 32).ToArray(), v => Assert.Contains((int)v, new[] { 0, 10, 11, 12 }));
        Assert.Equal(0, Do(again, TrackFiles.MakeFit, 32));
        Assert.Equal(32, W(again, 40));
        Assert.Equal(again.AsSpan(104, 16).ToArray(), again.AsSpan(120, 16).ToArray());
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Ones_own_are_kept_on_the_drive_and_the_ready_made_never_changed(bool drums)
    {
        var dir = Directory.CreateTempSubdirectory("make").FullName;
        try
        {
            var block = drums ? _drums : _line;
            var names = new byte[TrackFiles.MakeNames * TrackFiles.MakeName];
            int List() => _tracks.Make(_image, block, TrackFiles.MakeList, 0, names, dir);
            var ready = drums ? DrumGrooves.All.Length : NamedLine.All.Length;
            Assert.Equal(ready << 16 | ready, List());
            Assert.Equal(drums ? "House" : "Silver Box", T(names, 0, 32));
            Do(block, TrackFiles.MakeRead);
            Do(block, TrackFiles.MakeTake, 2, dir);
            var name = T(block, 8, 32);
            if (drums) block[96 + 8] = 33;
            else block[256 + 1] ^= 1;
            Assert.Equal(ready, Do(block, TrackFiles.MakeKeep, 0, dir));            // (never the name of a ready-made one)
            Assert.Equal("My " + name, T(block, 8, 32));
            Assert.Equal(ready << 16 | ready + 1, List());
            Assert.Equal("My " + name, T(names, ready * 32, 32));
            var kept = (byte[])block.Clone();
            Do(block, TrackFiles.MakeTake, 2, dir);
            Assert.Equal(name, T(block, 8, 32));
            Assert.NotEqual(kept, block);
            Assert.Equal(0, Do(block, TrackFiles.MakeTake, ready, dir));
            Assert.Equal(kept, block);
            Assert.Equal(TrackFiles.MakeBad, Do(block, TrackFiles.MakeForget, 2, dir));
            Assert.Equal(0, Do(block, TrackFiles.MakeForget, ready, dir));
            Assert.Equal(ready << 16 | ready, List());
            Assert.Equal(TrackFiles.MakeIo, Do(block, TrackFiles.MakeKeep));        // (no drive: nowhere)
        }
        finally { Directory.Delete(dir, true); }
    }
}
