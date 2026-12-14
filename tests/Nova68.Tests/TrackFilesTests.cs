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

            // From position 0, row 5: the first pattern from its sixth row, then pattern 1
            BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(TrackFiles.HPlayB), 5);
            var n68s = tracks.Compile(image, null)!;
            Assert.Equal(2, BinaryPrimitives.ReadUInt16BigEndian(n68s.AsSpan(0x0C)));          // two positions
            var first = (int)BinaryPrimitives.ReadUInt32BigEndian(n68s.AsSpan((int)BinaryPrimitives.ReadUInt32BigEndian(n68s.AsSpan(0x18))
                + 4 * BinaryPrimitives.ReadUInt16BigEndian(n68s.AsSpan((int)BinaryPrimitives.ReadUInt32BigEndian(n68s.AsSpan(0x14))))));
            Assert.Equal(59, BinaryPrimitives.ReadUInt16BigEndian(n68s.AsSpan(first)));      // 64 − 5 rows
            Assert.Equal(61, n68s[first + 2 + 1 * 8]);                                        // its first row: the note
        }
        finally { File.Delete(file); File.Delete(Path.ChangeExtension(file, ".n68s")); }
    }
}
