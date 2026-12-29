using System.Buffers.Binary;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

public class TrackFilesTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static string Temp() => Path.Combine(Path.GetTempPath(), $"nova68-{Guid.NewGuid():N}.amostrk");

    public static IEnumerable<object[]> Songs() =>
        Directory.GetFiles(Path.Combine(Root(), "HD", "examples"), "*.amostrk", SearchOption.AllDirectories)
            .Select(f => new object[] { Path.GetRelativePath(Root(), f) });

    [Theory]
    [MemberData(nameof(Songs))]
    public void A_song_read_into_the_image_and_written_back_is_the_same_song(string song)
    {
        // The same song (the examples were written by scripts, some before the volume column), and
        // read and written again the same file, as the tracker in the editor writes it
        var path = Path.Combine(Root(), song);
        var tracks = new TrackFiles();
        var image = tracks.Read(path, "/x.amostrk")!;
        Assert.Equal(image.Length, tracks.Length(image));
        var (once, twice) = (Temp(), Temp());
        try
        {
            tracks.Write(image, once);
            tracks.Write(tracks.Read(once, "/x.amostrk")!, twice);
            Assert.Equal(File.ReadAllText(once), File.ReadAllText(twice));
            var (a, b) = (TrackerSong.Load(path), TrackerSong.Load(once));
            Assert.Equal((a.Title, a.Speed, a.Tempo, a.Channels, a.IsYm), (b.Title, b.Speed, b.Tempo, b.Channels, b.IsYm));
            Assert.Equal(a.Order, b.Order);
            Assert.Equal(a.Patterns.Count, b.Patterns.Count);
            for (var p = 0; p < a.Patterns.Count; p++)
            {
                Assert.Equal(a.Patterns[p].GetLength(0), b.Patterns[p].GetLength(0));
                for (var r = 0; r < a.Patterns[p].GetLength(0); r++)
                for (var c = 0; c < a.Channels; c++)
                    Assert.Equal(a.Patterns[p][r, c], b.Patterns[p][r, c]);
            }
            Assert.Equal(System.Text.Json.JsonSerializer.Serialize(a.Instruments), System.Text.Json.JsonSerializer.Serialize(b.Instruments));
            if (song.EndsWith("neon_drive.amostrk"))                    // (saved by the tracker in the editor)
                Assert.Equal(File.ReadAllText(path), File.ReadAllText(once));
        }
        finally
        {
            foreach (var f in new[] { once, twice }) { File.Delete(f); File.Delete(Path.ChangeExtension(f, ".n68s")); }
        }
    }

    [Theory]
    [InlineData("mod", "Samples/Test Song/01 square..wav")]   // (its name "square.", as a sample's name often is a line of text)
    [InlineData("XM", "Samples/Test Song/01-01 square.wav")]
    public void A_module_is_read_as_a_new_song_that_plays_as_it_does_and_saved_its_samples_go_beside_it(string kind, string sample)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-{Guid.NewGuid():N}");
        var music = Path.Combine(dir, "music");
        Directory.CreateDirectory(music);
        var module = Path.Combine(music, "Test Song." + kind);
        var bytes = kind == "mod" ? Modules.Mod() : Modules.Xm();
        if (kind == "mod") bytes[20 + 6] = (byte)'.';
        File.WriteAllBytes(module, bytes);
        try
        {
            var tracks = new TrackFiles();
            Assert.True(TrackFiles.IsModule(module));
            var image = tracks.Read(module, "/music/Test Song." + kind)!;
            var heard = SongFiles.ToN68s(module)!;
            Assert.Equal(heard, tracks.Compile(image, music));          // as the player plays the module
            var block = new byte[TrackFiles.InstBlock];
            tracks.GetInstrument(image, 1, block, music, dir);
            Assert.Equal(sample, System.Text.Encoding.UTF8.GetString(block, TrackFiles.SampleAt, sample.Length));
            Assert.Equal(2000, BinaryPrimitives.ReadInt32BigEndian(block.AsSpan(TrackFiles.FramesAt)));   // (its sound, kept)

            Assert.Throws<FormatException>(() => tracks.Write(image, module));   // never over the module
            var saved = Path.Combine(music, "Test Song.amostrk");
            tracks.Write(image, saved);
            Assert.True(File.Exists(Path.Combine(music, sample)));      // its sample beside it, as a WAV file
            Assert.Equal(heard, File.ReadAllBytes(Path.ChangeExtension(saved, ".n68s")));
            Assert.Equal(heard, SongFiles.ToN68s(saved));

            var other = new TrackFiles();                               // (another time: nothing kept)
            Assert.Equal(heard, other.Compile(other.Read(saved, "/music/Test Song.amostrk")!, music));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [MemberData(nameof(Songs))]
    public void The_image_plays_as_the_song_does(string song)
    {
        var path = Path.Combine(Root(), song);
        var tracks = new TrackFiles();
        var image = tracks.Read(path, "/x.amostrk")!;
        var whole = tracks.Compile(image, Path.GetDirectoryName(path));
        Assert.Equal(SongFiles.ToN68s(path), whole);
    }

    [Fact]
    public void Edited_cells_order_and_speed_reach_the_file_and_what_is_played_from_a_row()
    {
        var tracks = new TrackFiles();
        var image = tracks.Read(null, "")!;                             // a new song: 4 channels, a pattern of 64 rows
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(TrackFiles.HSpeed), 3);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(TrackFiles.HPositions), 2);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(TrackFiles.HPatterns), 2);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(TrackFiles.OrderAt + 2), 1);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(TrackFiles.RowsAt + 2), 32);
        var cell = TrackFiles.PatternsAt + 5 * TrackFiles.RowSize + 1 * TrackFiles.CellSize;   // pattern 0, row 5, channel 2
        new byte[] { 61, 1, 0x20, (byte)'A', 4, 0, 0, 0 }.CopyTo(image, cell);
        image[TrackFiles.PatternsAt + TrackFiles.PatternSize] = 0xFF;  // pattern 1, row 0: let go
        var file = Temp();
        try
        {
            tracks.Write(image, file);
            var song = TrackerSong.Load(file);
            Assert.Equal(3, song.Speed);
            Assert.Equal([0, 1], song.Order);
            Assert.Equal(32, song.Patterns[1].GetLength(0));
            Assert.Equal(new TrackerCell(61, 1, 'A', 4, 0x20, '\0', 0), song.Patterns[0][5, 1]);
            Assert.Equal(TrackerCell.NoteOff, song.Patterns[1][0, 0].Note);
            Assert.Contains("\"--- .. .. ...|C#4 01 20 A04|--- .. .. ...|--- .. .. ...\"", File.ReadAllText(file));

            // From position 0, row 5: all of it, the ROM's player starting there
            BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(TrackFiles.HPlayB), 5);
            var n68s = tracks.Compile(image, null)!;
            int R16(int at) => BinaryPrimitives.ReadUInt16BigEndian(n68s.AsSpan(at));
            Assert.Equal(2, R16(0x0C));                                                     // two positions
            Assert.Equal((0, 5), (R16(TrackFiles.StartAt), R16(TrackFiles.StartAt + 2)));
            var table = (int)BinaryPrimitives.ReadUInt32BigEndian(n68s.AsSpan(0x18));
            var first = (int)BinaryPrimitives.ReadUInt32BigEndian(n68s.AsSpan(table));     // pattern 0, as it is
            Assert.Equal(64, R16(first));
            Assert.Equal(61, n68s[first + 2 + (5 * 4 + 1) * 8]);                            // row 5, channel 2
        }
        finally { File.Delete(file); File.Delete(Path.ChangeExtension(file, ".n68s")); }
    }

    // Three positions of patterns 0, 1, 0; at the second the third channel plays pattern 2 (half as long), at the third the second one plays 1
    internal static string OwnSong()
    {
        static string Rows(int rows, params (int Row, int Channel, string Cell)[] cells) => "[" + string.Join(",", Enumerable.Range(0, rows).Select(r =>
            "\"" + string.Join("|", Enumerable.Range(0, 4).Select(c => cells.FirstOrDefault(x => x.Row == r && x.Channel == c).Cell ?? "--- .. .. ...")) + "\"")) + "]";
        return "{\"Format\":\"AmosTracker\",\"Version\":1,\"Title\":\"Own\",\"Speed\":6,\"Tempo\":125,\"Channels\":4,"
            + "\"Instruments\":[{\"Name\":\"Lead\",\"Wave\":\"Pulse\"}],\"Order\":[0,1,0],\"ChannelOrder\":[null,[-1,-1,2,-1],[-1,1,-1,-1]],\"Patterns\":["
            + Rows(16, (0, 0, "C-4 01 .. ..."), (0, 1, "D-4 01 .. ..."), (4, 2, "E-4 01 .. ...")) + ","
            + Rows(16, (0, 0, "F-4 01 .. ..."), (2, 1, "G-4 01 .. ..."), (4, 2, "A-4 01 .. ...")) + ","
            + Rows(8, (2, 2, "C-5 01 .. ..."), (6, 2, "D-5 01 .. ...")) + "]}";
    }

    [Fact]
    public void The_channels_own_patterns_are_a_table_in_the_image_and_go_back_into_the_file_as_it_has_them()
    {
        var (file, saved) = (Temp(), Temp());
        try
        {
            File.WriteAllText(file, OwnSong());
            var tracks = new TrackFiles();
            var image = tracks.Read(file, "/x.amostrk")!;
            Assert.Equal((0x1102800, TrackFiles.Size, TrackFiles.Size), (TrackFiles.Size, image.Length, tracks.Length(image)));
            int R16(int at) => BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(at));
            void W16(int at, int value) => BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(at), (ushort)value);
            static int Own(int position, int channel) => TrackFiles.OwnAt + (position * 32 + channel) * 2;
            Assert.Equal(TrackFiles.FlagChannelOrder, R16(TrackFiles.HFlags));
            Assert.Equal((0, 3, 2, 0), (R16(Own(1, 1)), R16(Own(1, 2)), R16(Own(2, 1)), R16(Own(2, 2))));
            Assert.Equal(SongFiles.ToN68s(file), tracks.Compile(image, null));       // (heard as the song is)
            tracks.Write(image, saved);
            Assert.Equal(TrackerSong.Load(file).ChannelOrder, TrackerSong.Load(saved).ChannelOrder);

            // Changed in the table, one of them to a pattern there is not: that one is the position's
            W16(Own(0, 3), 2);
            W16(Own(2, 1), 0);
            W16(Own(2, 0), 200);
            tracks.Write(image, saved);
            Assert.Equal([[-1, -1, -1, 1], [-1, -1, 2, -1]], TrackerSong.Load(saved).ChannelOrder);

            // A position alone: the pattern with the channels' own there, not only the pattern
            W16(TrackFiles.HPlay, TrackFiles.PlayPlace);
            W16(TrackFiles.HPlayA, 1);
            var alone = TrackerSong.Load(saved);
            alone.Order = [1];
            alone.ChannelOrder = [[-1, -1, 2, -1]];
            var place = tracks.Compile(image, null)!;
            var asked = SongWriter.Write(alone, _ => null!);
            Assert.Equal(asked, place);
            W16(TrackFiles.HPlay, TrackFiles.PlayPattern);
            Assert.NotEqual(asked, tracks.Compile(image, null));

            // None left, and the flag with them: the file has none
            W16(TrackFiles.HFlags, 0);
            Assert.True(tracks.Length(image) < TrackFiles.OwnAt);
            tracks.Write(image, saved);
            Assert.DoesNotContain("ChannelOrder", File.ReadAllText(saved));
        }
        finally { File.Delete(file); File.Delete(saved); File.Delete(Path.ChangeExtension(saved, ".n68s")); }
    }

    [Fact]
    public void A_loop_in_the_image_plays_some_positions_or_some_rows_of_one_and_the_file_has_none_of_it()
    {
        var (file, saved) = (Temp(), Temp());
        try
        {
            File.WriteAllText(file, OwnSong());
            var tracks = new TrackFiles();
            var image = tracks.Read(file, "/x.amostrk")!;
            void Ask(int from, int to, int row, int rows, int position, int startRow)
            {
                foreach (var (at, value) in new[] { (0x68, from), (0x6A, to), (0x6C, row), (0x6E, rows), (TrackFiles.HPlay, 0), (TrackFiles.HPlayA, position), (TrackFiles.HPlayB, startRow) })
                    BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(at), (ushort)value);
            }
            byte[] Song(Action<TrackerSong> change, int position, int row)
            {
                var song = TrackerSong.Load(file);
                change(song);
                var n68s = SongWriter.Write(song, _ => null!);
                BinaryPrimitives.WriteUInt16BigEndian(n68s.AsSpan(0x2C), (ushort)position);
                BinaryPrimitives.WriteUInt16BigEndian(n68s.AsSpan(0x2E), (ushort)row);
                return n68s;
            }
            var whole = tracks.Compile(image, null);

            // Two positions, the channels' own patterns with them: from inside it where it is, from outside at its beginning
            void Two(TrackerSong s) { s.Order = [1, 0]; s.ChannelOrder = [[-1, -1, 2, -1], [-1, 1, -1, -1]]; }
            Ask(2, 3, 0, 0, 2, 5);
            Assert.Equal(Song(Two, 1, 5), tracks.Compile(image, null));
            Ask(2, 3, 0, 0, 0, 5);
            Assert.Equal(Song(Two, 0, 0), tracks.Compile(image, null));
            Ask(2, 9, 0, 0, 0, 0);                                          // (past the last: to it)
            Assert.Equal(Song(Two, 0, 0), tracks.Compile(image, null));

            // Four rows of the second position, each channel its own pattern's
            void Rows(TrackerSong s)
            {
                s.ChannelOrder = [null, [-1, -1, 2, -1]];
                var (full, part) = (s.Composed(1), new TrackerCell[4, s.Composed(1).GetLength(1)]);
                for (var r = 0; r < 4; r++) for (var c = 0; c < part.GetLength(1); c++) part[r, c] = full[r + 4, c];
                (s.Patterns, s.Order, s.ChannelOrder) = ([part], [0], []);
            }
            Ask(2, 2, 4, 4, 1, 6);
            Assert.Equal(Song(Rows, 0, 2), tracks.Compile(image, null));
            Ask(2, 2, 4, 4, 1, 12);
            Assert.Equal(Song(Rows, 0, 0), tracks.Compile(image, null));
            Ask(2, 2, 40, 4, 1, 3);                                         // (rows it does not have: all of it)
            Assert.Equal(Song(s => { s.Order = [1]; s.ChannelOrder = [[-1, -1, 2, -1]]; }, 0, 3), tracks.Compile(image, null));

            // None, and the file never has it
            tracks.Write(image, saved);
            Assert.Equal(whole, SongFiles.ToN68s(saved));
            Ask(0, 0, 0, 0, 0, 0);
            Assert.Equal(whole, tracks.Compile(image, null));
        }
        finally { File.Delete(file); File.Delete(saved); File.Delete(Path.ChangeExtension(saved, ".n68s")); }
    }

    [Fact]
    public void A_new_song_takes_another_songs_instruments_and_one_is_changed_where_it_was_changed()
    {
        var tracks = new TrackFiles();
        var room = new byte[TrackFiles.RestAt + TrackFiles.RestMax];
        tracks.Read(null, "")!.CopyTo(room, 0);
        Assert.Equal(0, BinaryPrimitives.ReadUInt16BigEndian(room.AsSpan(TrackFiles.HInstruments)));
        var neon = Path.Combine(Root(), "HD", "examples", "asm", "music", "neon_drive.amostrk");
        var length = tracks.TakeInstruments(room, neon);
        Assert.Equal(length, tracks.Length(room));
        var theirs = TrackerSong.Load(neon).Instruments;
        Assert.Equal(theirs.Count, BinaryPrimitives.ReadUInt16BigEndian(room.AsSpan(TrackFiles.HInstruments)));
        Assert.Equal(theirs[0].Name, System.Text.Encoding.UTF8.GetString(room, TrackFiles.NamesAt, theirs[0].Name.Length));

        // Instrument 1's parameters, its volume and attack changed: only they, the rest as they were
        var block = new byte[TrackFiles.InstBlock];
        tracks.GetInstrument(room, 1, block);
        int Value(int at) => (short)BinaryPrimitives.ReadUInt16BigEndian(block.AsSpan(at));
        Assert.Equal((int)Math.Round(theirs[0].Volume * 100), Value(2));
        Assert.Equal((int)Math.Round(theirs[0].Attack), Value(10));
        BinaryPrimitives.WriteInt16BigEndian(block.AsSpan(2), 77);
        BinaryPrimitives.WriteInt16BigEndian(block.AsSpan(10), 250);
        BinaryPrimitives.WriteInt16BigEndian(block.AsSpan(0), 4);                       // a sine
        var lfo2 = theirs[0].Lfo2 ?? new TrackerLfo();
        Assert.Equal((int)Math.Round(lfo2.Rate * 100), Value(78 + 6));
        BinaryPrimitives.WriteInt16BigEndian(block.AsSpan(78), 2);                      // its LFO 2 moves the volume
        BinaryPrimitives.WriteInt16BigEndian(block.AsSpan(92), 35);                     // and its echo's mix 35 %
        Assert.Equal(1, tracks.SetInstrument(room, 1, block));
        tracks.GetInstrument(room, 2, block);                                            // a name shortened to its start
        var two = theirs[1].Name;
        System.Text.Encoding.UTF8.GetBytes(two[..2] + "\0").CopyTo(block, TrackFiles.NameAt);
        tracks.SetInstrument(room, 2, block);
        tracks.GetInstrument(room, 1, block);
        Assert.Equal(theirs.Count + 1, tracks.SetInstrument(room, 0, block));            // and a new one after them
        var file = Temp();
        try
        {
            tracks.Write(room, file);
            var mine = TrackerSong.Load(file).Instruments;
            Assert.Equal(theirs.Count + 1, mine.Count);
            Assert.Equal((0.77, 250.0, "Sine"), (mine[0].Volume, mine[0].Attack, mine[0].Wave));
            Assert.Equal(("Volume", lfo2.Rate, lfo2.Depth, 35.0), (mine[0].Lfo2!.Target, mine[0].Lfo2!.Rate, mine[0].Lfo2!.Depth, mine[0].EchoMix));
            mine[0].Lfo2!.Target = lfo2.Target; mine[0].EchoMix = theirs[0].EchoMix;
            mine[0].Volume = theirs[0].Volume; mine[0].Attack = theirs[0].Attack; mine[0].Wave = theirs[0].Wave;
            Assert.Equal(System.Text.Json.JsonSerializer.Serialize(theirs[0]), System.Text.Json.JsonSerializer.Serialize(mine[0]));
            Assert.Equal(two[..2], mine[1].Name);
            mine[1].Name = two;
            Assert.Equal(System.Text.Json.JsonSerializer.Serialize(theirs.Skip(1)), System.Text.Json.JsonSerializer.Serialize(mine.Skip(1).Take(theirs.Count - 1)));
        }
        finally { File.Delete(file); File.Delete(Path.ChangeExtension(file, ".n68s")); }
    }
    [Fact]
    public void An_instruments_table_and_envelopes_are_changed_in_its_block_and_only_where_they_changed()
    {
        var tracks = new TrackFiles();
        var room = new byte[TrackFiles.RestAt + TrackFiles.RestMax];
        tracks.Read(null, "")!.CopyTo(room, 0);
        var acid = Path.Combine(Root(), "HD", "examples", "asm", "music", "acid_sunrise.amostrk");
        tracks.TakeInstruments(room, acid);
        var theirs = TrackerSong.Load(acid).Instruments;
        var kick = theirs.FindIndex(i => i.Name == "808 Kick") + 1;
        Assert.True(kick > 0);
        var block = new byte[TrackFiles.InstBlock];
        int Get(int at) => BinaryPrimitives.ReadInt16BigEndian(block.AsSpan(at));
        void Set(int at, int value) => BinaryPrimitives.WriteInt16BigEndian(block.AsSpan(at), (short)value);
        int Step(int k, int part) => TrackFiles.StepsAt + k * TrackFiles.StepSize + part;

        // The kick's table: TRIANGLE +3, SINE -7, -12, -15, -16.5, -17
        tracks.GetInstrument(room, kick, block);
        Assert.Equal((6, -1), (Get(TrackFiles.TableAt), Get(TrackFiles.TableLoopAt)));
        Assert.Equal((3, 300, 0, TrackFiles.NoOsc2), (Get(Step(0, 0)), Get(Step(0, 2)), Get(Step(0, 4)), Get(Step(0, 6))));
        Assert.Equal((5, -700), (Get(Step(1, 0)), Get(Step(1, 2))));
        Assert.Equal((0, -1650), (Get(Step(4, 0)), Get(Step(4, 2))));
        Assert.Equal((0, 0, 0, TrackFiles.NoOsc2), (Get(Step(6, 0)), Get(Step(6, 2)), Get(Step(6, 4)), Get(Step(6, 6))));
        Set(Step(2, 2), -1100);                                 // a step changed, one added, the loop from 2
        Set(TrackFiles.TableAt, 8);
        Set(Step(6, 4), 30);
        Set(Step(7, 0), 6); Set(Step(7, 2), 25); Set(Step(7, 6), -1200);
        Set(TrackFiles.TableLoopAt, 2);
        // Its volume envelope drawn with points (made from its ADSR), its pan envelope too
        Assert.Equal(0, Get(TrackFiles.EnvAt));
        Set(TrackFiles.EnvAt, 1);
        Set(TrackFiles.PanEnvAt, 1);
        tracks.SetInstrument(room, kick, block);
        tracks.GetInstrument(room, kick, block);
        Assert.Equal((1, 4, 2, -1, -1), (Get(TrackFiles.EnvAt), Get(TrackFiles.EnvAt + 2), Get(TrackFiles.EnvAt + 4), Get(TrackFiles.EnvAt + 6), Get(TrackFiles.EnvAt + 8)));
        Assert.Equal((0, 0, 64), (Get(TrackFiles.EnvAt + 10), Get(TrackFiles.EnvAt + 12), Get(TrackFiles.EnvAt + 16)));
        Assert.Equal((1, 4, 0, 3), (Get(TrackFiles.PanEnvAt), Get(TrackFiles.PanEnvAt + 2), Get(TrackFiles.PanEnvAt + 6), Get(TrackFiles.PanEnvAt + 8)));
        // A point put in after the first, the loop from it (its end follows), the pan envelope off again
        var at = TrackFiles.EnvAt + 10;
        Array.Copy(block, at + 4, block, at + 8, 12);
        Set(at + 4, 1); Set(at + 6, 40);
        Set(TrackFiles.EnvAt + 2, 5);
        Set(TrackFiles.EnvAt + 4, 3);
        Set(TrackFiles.EnvAt + 6, 1);
        Set(TrackFiles.PanEnvAt, 0);
        tracks.SetInstrument(room, kick, block);

        var file = Temp();
        try
        {
            tracks.Write(room, file);
            var mine = TrackerSong.Load(file).Instruments;
            var k = mine[kick - 1];
            Assert.Equal(["TRIANGLE +3", "SINE -7", "-11", "-15", "-16.5", "-17", "P30", "NOISE +0.25 O-12"], k.Table);
            Assert.Equal(2, k.TableLoop);
            Assert.Equal(5, k.Envelope!.Count);
            Assert.Equal((1, 40), (k.Envelope[1].Tick, k.Envelope[1].Level));
            Assert.Equal((3, 1, 1), (k.EnvelopeSustain, k.EnvelopeLoopStart, k.EnvelopeLoopEnd));
            Assert.Empty(k.PanEnvelope!);
            Assert.Equal((-1, -1, -1), (k.PanEnvelopeSustain, k.PanEnvelopeLoopStart, k.PanEnvelopeLoopEnd));
            var compiled = InstrumentCompiler.Compile(k, kick, _ => null);
            Assert.Equal(8, compiled.Table.Length);
            Assert.NotNull(compiled.VolumeEnvelope);
            // The others, and the rest of the kick, as they were
            k.Table = theirs[kick - 1].Table; k.TableLoop = -1;
            k.Envelope = []; k.EnvelopeSustain = k.EnvelopeLoopStart = k.EnvelopeLoopEnd = -1;
            Assert.Equal(System.Text.Json.JsonSerializer.Serialize(theirs), System.Text.Json.JsonSerializer.Serialize(mine));
        }
        finally { File.Delete(file); File.Delete(Path.ChangeExtension(file, ".n68s")); }
    }

    // A WAV file: 16-bit mono, a ramp from silence to full and back
    public static void WriteWav(string path, int frames, int rate)
    {
        var data = new byte[frames * 2];
        for (var f = 0; f < frames; f++)
            BinaryPrimitives.WriteInt16LittleEndian(data.AsSpan(f * 2), (short)(32767 * (f < frames / 2 ? f : frames - f) / (frames / 2)));
        using var w = new BinaryWriter(File.Create(path));
        w.Write("RIFF"u8); w.Write(36 + data.Length); w.Write("WAVE"u8);
        w.Write("fmt "u8); w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate * 2); w.Write((short)2); w.Write((short)16);
        w.Write("data"u8); w.Write(data.Length); w.Write(data);
    }

    [Fact]
    public void An_instrument_is_given_a_sample_on_the_drive_and_its_loop()
    {
        var drive = Path.Combine(Path.GetTempPath(), $"nova68-drive-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(drive, "Sound"));
        Directory.CreateDirectory(Path.Combine(drive, "Music"));
        try
        {
            WriteWav(Path.Combine(drive, "Sound", "ramp.wav"), 1000, 22050);
            var tracks = new TrackFiles();
            var room = new byte[TrackFiles.RestAt + TrackFiles.RestMax];
            tracks.Read(null, "")!.CopyTo(room, 0);
            var block = new byte[TrackFiles.InstBlock];
            var music = Path.Combine(drive, "Music");
            Assert.Equal(1, tracks.SetInstrument(room, 0, block, music, drive));
            int Get(int at) => BinaryPrimitives.ReadInt16BigEndian(block.AsSpan(at));
            void Set(int at, int value) => BinaryPrimitives.WriteInt16BigEndian(block.AsSpan(at), (short)value);
            tracks.GetInstrument(room, 1, block, music, drive);
            Assert.Equal((0, 0), (block[TrackFiles.SampleAt], BinaryPrimitives.ReadInt32BigEndian(block.AsSpan(TrackFiles.FramesAt))));
            Assert.Equal(60, Get(TrackFiles.SampleNoteAt));

            // The sample chosen as NovaOS names it, its wave Sample
            System.Text.Encoding.UTF8.GetBytes("/Sound/ramp.wav\0").CopyTo(block, TrackFiles.SampleAt);
            Set(0, 6);
            tracks.SetInstrument(room, 1, block, music, drive);
            tracks.GetInstrument(room, 1, block, music, drive);
            Assert.Equal("/Sound/ramp.wav\0", System.Text.Encoding.UTF8.GetString(block, TrackFiles.SampleAt, 16));
            Assert.Equal((1000, 22050), (BinaryPrimitives.ReadInt32BigEndian(block.AsSpan(TrackFiles.FramesAt)),
                BinaryPrimitives.ReadInt32BigEndian(block.AsSpan(TrackFiles.RateAt))));
            Assert.InRange(block[TrackFiles.PeaksAt], 0, 5);                                   // silence, full, silence
            Assert.InRange(block[TrackFiles.PeaksAt + 255], 250, 255);
            Assert.InRange(block[TrackFiles.PeaksAt + 511], 0, 5);

            // Its loop from 25 % to 75 %, its note A-4
            Set(TrackFiles.LoopStartAt, 250);
            Set(TrackFiles.LoopEndAt, 750);
            Set(TrackFiles.SampleNoteAt, 69);
            tracks.SetInstrument(room, 1, block, music, drive);
            tracks.GetInstrument(room, 1, block, music, drive);
            Assert.Equal((250, 750), (Get(TrackFiles.LoopStartAt), Get(TrackFiles.LoopEndAt)));

            var file = Path.Combine(music, "song.amostrk");
            tracks.Write(room, file);
            var inst = TrackerSong.Load(file).Instruments[0];
            Assert.Equal(("Sample", "Sound/ramp.wav", 250, 750, 69), (inst.Wave, inst.Sample, inst.LoopStart, inst.LoopEnd, inst.SampleNote));
            var song = tracks.Compile(room, music);
            Assert.NotNull(song);
            Assert.True(song!.Length > 2000);                                                  // (its frames in it)
            Assert.True(tracks.Compile(room, drive)!.Length > 2000);                           // (a song not saved: from the drive's top)
        }
        finally { Directory.Delete(drive, true); }
    }
}
