using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>Help → Effects in the tracker is the manual's tables made short: the two tell of the same effects, in the same
/// groups and the same order, so that one is not changed without the other.</summary>
public class TrackerEffectsTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (dir != null && !Directory.Exists(Path.Combine(dir, "docs", "manual"))) dir = Path.GetDirectoryName(dir);
        return dir ?? throw new InvalidOperationException("the repository's root was not found");
    }

    /// <summary>The manual's effects: each group's title and the codes of its rows, as written (without the backticks).</summary>
    private static List<(string Title, List<string> Codes)> Manual()
    {
        var groups = new List<(string, List<string>)>();
        var inside = false;
        foreach (var line in File.ReadLines(Path.Combine(Root(), "docs", "manual", "11-getting-started.md")))
        {
            if (line.StartsWith("#### ")) { if (inside) break; inside = line == "#### The effects"; continue; }
            if (!inside) continue;
            if (line.StartsWith("**") && line.EndsWith("**")) groups.Add((line.Trim('*'), []));
            else if (line.StartsWith("| `") && groups.Count > 0)
                groups[^1].Item2.Add(line.Split('|')[1].Replace("`", "").Trim());
        }
        return groups;
    }

    [Fact]
    public void The_window_tells_of_the_effects_the_manual_tells_of_group_by_group()
    {
        var manual = Manual();
        Assert.Equal(5, manual.Count);
        Assert.Equal(manual.Select(g => g.Title), TrackerEffects.Groups.Select(g => g.Title));
        foreach (var (title, codes) in manual)
        {
            var rows = TrackerEffects.Groups.Single(g => g.Title == title).Rows;
            Assert.Equal(codes, rows.Select(r => r.Code));
            Assert.All(rows, r => Assert.False(string.IsNullOrWhiteSpace(r.Does)));
        }
    }

    [Fact]
    public void An_effect_is_told_of_once()
    {
        var codes = TrackerEffects.Groups.SelectMany(g => g.Rows).SelectMany(r => r.Code.Split(", ")).ToList();
        Assert.Equal(codes.Count, codes.Distinct().Count());
        Assert.All(codes, c => Assert.Equal(3, c.Length));
    }
}
