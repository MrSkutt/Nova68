using System.Text.Json.Nodes;
using Nova68.Editor.Music;

namespace Nova68.Tests;

public class TrackerModelTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    [Theory]
    [InlineData("HD/examples/asm/music/acid_sunrise.amostrk")]
    [InlineData("HD/examples/asm/overdrive/overdrive.amostrk")]
    [InlineData("HD/examples/asm/greenwood/greenwood.amostrk")]
    [InlineData("HD/examples/asm/demo/demo.amostrk")]
    [InlineData("HD/examples/asm/music/silver_box.amostrk")]
    public void A_song_saved_by_the_tracker_plays_the_same(string file)
    {
        var path = Path.Combine(Root(), file);
        var finder = TrackerEngine.FindSamples(path);
        var original = Nova68.Music.SongWriter.Write(Nova68.Music.TrackerSong.Load(path), finder.Load);
        var saved = TrackerSong.Load(path).ToJson();
        var again = Nova68.Music.SongWriter.Write(Nova68.Music.TrackerSong.FromJson(saved), finder.Load);
        Assert.Equal(original, again);
        Assert.Equal(saved, TrackerSong.FromJson(saved).ToJson());          // and it reads back as it was written
    }

    [Fact]
    public void What_only_AMOS_Like_Basic_plays_is_kept()
    {
        var json = """
            { "Format": "AmosTracker", "Version": 1, "Title": "YM", "Speed": 6, "Tempo": 125, "Channels": 4,
              "Mode": "GHOST",
              "Instruments": [ { "Name": "Lead", "Ym": { "Speed": 2, "VolumeSeq": 3 } } ],
              "Order": [ 0 ],
              "Ym": { "Version": 1, "Rate": 50, "Sequences": [ { "Steps": [ 15, 14, 13 ], "Repeat": 1 } ], "Original": "AAAA" },
              "Patterns": [ [ "C-4 01 .. ..." ] ] }
            """;
        var song = TrackerSong.FromJson(json);
        var back = JsonNode.Parse(song.ToJson())!;
        Assert.Equal("GHOST", (string?)back["Mode"]);
        Assert.Equal(2, (int)back["Instruments"]![0]!["Ym"]!["Speed"]!);
        Assert.Equal(3, (int)back["Instruments"]![0]!["Ym"]!["VolumeSeq"]!);
        Assert.Equal(14, (int)back["Ym"]!["Sequences"]![0]!["Steps"]![1]!);
        Assert.Equal("AAAA", (string?)back["Ym"]!["Original"]);
    }
}
