using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>The editor's tracker opens a ProTracker or FastTracker 2 module as NovaOS's does: a new song, its samples
/// kept (and played) until it is saved, then WAV files beside it; the module never written.</summary>
[Collection(nameof(CpuCollection))]
public class TrackerImportTests
{
    [Theory]
    [InlineData("tune.mod", "MOD")]
    [InlineData("tune.xm", "XM")]
    public void A_module_becomes_a_song_that_plays_and_is_saved_with_its_samples(string file, string mode)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-import").FullName;
        try
        {
            var module = Path.Combine(dir, file);
            var bytes = mode == "MOD" ? Modules.Mod() : Modules.Xm();
            File.WriteAllBytes(module, bytes);
            var (song, samples, _) = ModuleImport.Import(module);
            Assert.Equal(mode, song.Mode);
            var inst = Assert.Single(song.Instruments);
            Assert.StartsWith("Samples/tune/", inst.Sample);                     // ("01 square.wav": as NovaOS's names it)
            Assert.EndsWith("square.wav", inst.Sample);
            Assert.Equal(2000, samples[inst.Sample].Frames.Length);
            Assert.Equal(1, song.Patterns[0][0, 0].Instrument);                 // its first row's note

            // Played from what is kept, before anything is written
            TrackerEngine.Unsaved.Clear();
            foreach (var (k, v) in samples) TrackerEngine.Unsaved[k] = v;
            using (var engine = new TrackerEngine(realtime: false))
            {
                var stereo = engine.Render(song, null, tail: 0.1, most: 2);
                Assert.True(stereo.Max(Math.Abs) > 0.05f, "silent");
            }

            // Saved: the song, and its sample as a WAV file in Samples/tune/ beside it
            var saved = Path.Combine(dir, "tune.amostrk");
            song.Save(saved);
            Assert.Equal([inst.Sample], ModuleImport.WriteKept(saved));
            Assert.Empty(TrackerEngine.Unsaved);
            var wav = Nova68.Music.WavFile.Read(File.ReadAllBytes(Path.Combine(dir, inst.Sample)));
            Assert.Equal(2000, wav.Frames.Length);
            Assert.Equal(bytes, File.ReadAllBytes(module));                    // the module as it was

            // Opened again as a song: its sample found beside it, as any song's
            var again = TrackerSong.Load(saved);
            using var engine2 = new TrackerEngine(realtime: false);
            Assert.True(engine2.Render(again, saved, tail: 0.1, most: 2).Max(Math.Abs) > 0.05f, "silent after saving");
        }
        finally
        {
            TrackerEngine.Unsaved.Clear();
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Kept_samples_never_go_outside_the_songs_folder()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-import").FullName;
        try
        {
            TrackerEngine.Unsaved.Clear();
            TrackerEngine.Unsaved["../escape.wav"] = new Nova68.Music.SampleData(new float[10], 8000);
            Assert.Empty(ModuleImport.WriteKept(Path.Combine(dir, "song.amostrk")));
            Assert.False(File.Exists(Path.Combine(Path.GetDirectoryName(dir)!, "escape.wav")));
        }
        finally
        {
            TrackerEngine.Unsaved.Clear();
            Directory.Delete(dir, true);
        }
    }
}
