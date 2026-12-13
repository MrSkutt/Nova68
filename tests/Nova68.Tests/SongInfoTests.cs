namespace Nova68.Tests;

/// <summary>What a song file says about itself (the host's SONGINFO, the player's Info).</summary>
public class SongInfoTests
{
    private static string Info(string name, byte[] bytes)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-info").FullName;
        try
        {
            var path = Path.Combine(dir, name);
            File.WriteAllBytes(path, bytes);
            return Nova68.Music.SongFiles.Info(path) ?? "(none)";
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_module_tells_its_kind_its_title_and_its_samples_names()
    {
        var mod = Info("a.mod", Modules.Mod());
        Assert.Contains("Kind: a ProTracker module (MOD)", mod);
        Assert.Contains("Title: test mod", mod);
        Assert.Contains("Samples:\n  square", mod);
        var xm = Info("a.xm", Modules.Xm());
        Assert.Contains("Title: test xm", xm);
        Assert.Contains("Made with: Nova 68 test", xm);
        Assert.Contains("Instruments:\n  square", xm);
        var trk = Info("a.amostrk", System.Text.Encoding.UTF8.GetBytes(Modules.Amostrk()));
        Assert.Contains("Title: Beep", trk);
        Assert.Equal("(none)", Info("a.txt", "hello"u8.ToArray()));
    }
}
