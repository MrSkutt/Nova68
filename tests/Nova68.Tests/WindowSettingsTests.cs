using Nova68.Host;
using Xunit;

namespace Nova68.Tests;

public class WindowSettingsTests
{
    [Fact]
    public void The_machine_windows_size_place_and_scaling_are_kept_and_a_size_no_window_can_have_is_not()
    {
        var path = Path.Combine(Path.GetTempPath(), "nova68-window-" + Guid.NewGuid() + ".json");
        try
        {
            Assert.Null(WindowSettings.Load(path));
            WindowSettings.Save(new WindowSettings.Stored(960, 720, 120, 80, "Fit"), path);
            Assert.Equal(new WindowSettings.Stored(960, 720, 120, 80, "Fit"), WindowSettings.Load(path));
            WindowSettings.Save(new WindowSettings.Stored(0, 720), path);
            Assert.Null(WindowSettings.Load(path));
            File.WriteAllText(path, "not json");
            Assert.Null(WindowSettings.Load(path));
        }
        finally { File.Delete(path); }
    }
}
