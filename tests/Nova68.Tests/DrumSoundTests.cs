using Nova68.Editor.Music;
using Xunit;

namespace Nova68.Tests;

/// <summary>The library's drums as the ROM plays them, measured from the sound.</summary>
[Collection(nameof(CpuCollection))]
public class DrumSoundTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx")) && !Directory.Exists(Path.Combine(dir, "HD"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    /// <summary>One note of the library's instrument, on its own: the left channel from where it starts.</summary>
    private static (float[] Left, int Rate) Play(string instrument, string note)
    {
        var inst = File.ReadAllText(Path.Combine(Root(), "src", "Nova68.Editor", "Assets", "Instruments", instrument + ".amosinst"));
        var rows = new List<string> { note + " 01 ..." };
        rows.AddRange(Enumerable.Repeat("--- .. ...", 63));
        var json = "{\"Format\":\"AmosTracker\",\"Version\":1,\"Title\":\"t\",\"Speed\":6,\"Tempo\":125,\"Channels\":1,\"Instruments\":["
            + inst + "],\"Order\":[0],\"Patterns\":[[" + string.Join(",", rows.Select(r => "\"" + r + "\"")) + "]]}";
        using var engine = new TrackerEngine(realtime: false);
        var stereo = engine.Render(TrackerSong.FromJson(json), null, tail: 0.2);
        var left = Enumerable.Range(0, stereo.Length / 2).Select(i => stereo[i * 2]).ToArray();
        var start = Array.FindIndex(left, x => Math.Abs(x) > 1e-4);
        return (left[start..], engine.SampleRate);
    }

    [Fact]
    public void The_808_kick_on_C3_falls_quickly_to_about_49_Hz_and_is_gone_within_400_ms()
    {
        var (left, rate) = Play("Drums/808 Kick", "C-3");
        // the frequency from one rising zero crossing to the next
        var ups = new List<double>();
        for (var i = 1; i < left.Length; i++)
            if (left[i - 1] < 0 && left[i] >= 0) ups.Add(i - 1 + left[i - 1] / (left[i - 1] - left[i]));
        double HzAt(double ms)
        {
            var k = ups.FindIndex(u => u * 1000 / rate >= ms);
            return rate / (ups[k + 1] - ups[k]);
        }
        Assert.InRange(HzAt(5), 120, 200);                      // the attack: higher, a little hard
        Assert.InRange(HzAt(30), 60, 130);                      // falling fast …
        Assert.InRange(HzAt(150), 46, 52);                      // … to the 808's boom
        double Rms(int fromMs, int toMs)
        {
            int a = fromMs * rate / 1000, b = Math.Min(left.Length, toMs * rate / 1000);
            return Math.Sqrt(left[a..b].Sum(x => (double)x * x) / Math.Max(1, b - a));
        }
        var loud = Rms(0, 50);
        Assert.True(Rms(400, 450) < loud / 100);                // −40 dB: gone
    }
}
