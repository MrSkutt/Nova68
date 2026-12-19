using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>The editor's settings file, which its window and the tracker both write (NOVA68_SETTINGS: one of the test's).</summary>
[Collection(nameof(CpuCollection))]
public class EditorSettingsTests
{
    [Fact]
    public void The_editors_window_saving_keeps_what_the_tracker_saved_since_it_started()
    {
        var path = Path.Combine(Path.GetTempPath(), "nova68-editor-" + Guid.NewGuid() + ".json");
        var was = Environment.GetEnvironmentVariable("NOVA68_SETTINGS");
        Environment.SetEnvironmentVariable("NOVA68_SETTINGS", path);
        try
        {
            var editor = Settings.Load();                                   // the editor's window, as it starts
            var tracker = Settings.Load();                                  // the tracker: a knob linked, a song opened
            tracker.MidiLinks.Add(new MidiLink("Keys", 0, 14, "cutoff"));
            tracker.RecentSongs.Add("song.amostrk");
            tracker.MidiVelocity = false;
            tracker.MidiChordChannels = 3;
            tracker.MidiNoteOffs = false;
            tracker.Save();
            editor.Width = 1234;                                            // a file opened, the editor closed
            editor.SaveKeepingTheTrackers();
            var now = Settings.Load();
            Assert.Equal(1234, now.Width);
            Assert.Equal([new MidiLink("Keys", 0, 14, "cutoff")], now.MidiLinks);
            Assert.Equal(["song.amostrk"], now.RecentSongs);
            Assert.False(now.MidiVelocity);
            Assert.Equal(3, now.MidiChordChannels);
            Assert.False(now.MidiNoteOffs);
        }
        finally
        {
            Environment.SetEnvironmentVariable("NOVA68_SETTINGS", was);
            File.Delete(path);
        }
    }
}
