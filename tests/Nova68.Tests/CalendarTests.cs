using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class CalendarTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static int Days(int y, int m, int d) => (int)(new DateTime(y, m, d) - new DateTime(1970, 1, 1)).TotalDays;

    [Fact]
    public void The_calendar_shows_today_and_goes_by_days_weeks_months_and_clicks()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calendar.app"), Path.Combine(dir, "system", "apps", "calendar.app"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/calendar.app";
            uint app = 0;
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "calendar.s"), options).Symbols;
            int Chosen() => (int)m.Bus.Read32(app + (uint)sym["chosen"]);
            void Choose(int days) { m.Bus.Write32(app + (uint)sym["chosen"], (uint)days); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4); }
            var (top, left) = NovaOSTests.FrontOrigin(m);
            void Click(int x, int y) { m.Input.MouseMove(left + x, top + y); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }

            var today = (int)(DateTime.Today - new DateTime(1970, 1, 1)).TotalDays;
            Assert.Equal(today, (int)m.Bus.Read32(app + (uint)sym["today"]));       // as the clock says
            Assert.Equal(today, Chosen());
            Key(0x4F); Assert.Equal(today + 1, Chosen());                          // Right: a day on
            Key(0x52); Assert.Equal(today - 6, Chosen());                          // Up: a week back
            Choose(Days(2027, 1, 31));
            Key(0x4E); Assert.Equal(Days(2027, 2, 28), Chosen());                  // Page Down: the month's last day
            Key(0x4B); Key(0x4B); Assert.Equal(Days(2026, 12, 28), Chosen());      // Page Up twice
            Choose(Days(2028, 1, 31));
            Key(0x4E); Assert.Equal(Days(2028, 2, 29), Chosen());                  // (a leap year)
            Click(326 - 8 - 30, 8 + 11);                                           // Today
            Assert.Equal(today, Chosen());
            Choose(Days(2027, 1, 15));
            Key(0x4F); Key(0x50);                                                  // (drawn again)
            Click(38 + 20, 56 + 14);                                               // the first day shown: Monday 28 December 2026
            Assert.Equal(Days(2026, 12, 28), Chosen());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_calendar_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "calendar.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "calendar.app")), r.Output);
    }
}
