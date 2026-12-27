using Nova68.Music;

namespace Nova68.Tests;

/// <summary>The samples a song asks for: found beside it and read once, while somebody has use for them.</summary>
public class SampleFinderTests
{
    private const int Rate = 44100;

    [Fact]
    public void A_sample_is_read_once_and_one_changed_on_the_disk_is_read_anew()
    {
        var dir = Directory.CreateTempSubdirectory("samples").FullName;
        try
        {
            var file = Path.Combine(dir, "a.wav");
            File.WriteAllBytes(file, WavFile.Write(new SampleData([.. Enumerable.Repeat(0.25f, 100)], Rate)));
            var first = new SampleFinder(Path.Combine(dir, "song.amostrk")).Load("a.wav")!;
            Assert.Same(first, new SampleFinder(Path.Combine(dir, "song.amostrk")).Load("a.wav"));
            File.WriteAllBytes(file, WavFile.Write(new SampleData([.. Enumerable.Repeat(0.5f, 200)], Rate)));
            Assert.Equal(200, new SampleFinder(Path.Combine(dir, "song.amostrk")).Load("a.wav")!.Frames.Length);
        }
        finally { Directory.Delete(dir, true); }
    }
}
