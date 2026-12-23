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
    public void The_calendar_keeps_events_shows_To_Dos_dated_tasks_and_adds_and_removes()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calendar.app"), Path.Combine(dir, "system", "apps", "calendar.app"));
        File.WriteAllText(Path.Combine(dir, "Calendar.cal"), "# Our days\n2026-12-24 Christmas Eve\n12-31 New Year's Eve\n");
        File.WriteAllText(Path.Combine(dir, "system", "To Do.todo"), "# Next\n- [ ] Pay rent 2027-01-01\n- [x] Done 2027-01-01\n- [ ] No date\n");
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
            uint At(string name) => app + (uint)sym[name];
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4); }
            var (top, left) = NovaOSTests.FrontOrigin(m);
            void Click(int x, int y) { m.Input.MouseMove(left + x, top + y); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            int Shown(int days) { m.Bus.Write32(At("chosen"), (uint)days); Key(0x4F); Key(0x50); return m.Bus.Read16(At("n_shown")); }
            const int panel = 326, list = 38 + 4, field = list + 8 * 18 + 6;

            Assert.Equal(4, m.Bus.Read16(At("n_events")));          // its 3 lines (the first kept as it is), To Do's dated task
            Assert.Equal(1, Shown(Days(2026, 12, 24)));
            Assert.Equal(0, Shown(Days(2027, 12, 24)));            // (that year only)
            Assert.Equal(1, Shown(Days(2031, 12, 31)));            // every year
            Assert.Equal(1, Shown(Days(2027, 1, 1)));              // To Do's, not its ticked one
            Assert.Equal(0, Shown(Days(2027, 1, 5)));
            Click(panel + 8 + 20, field + 11);                      // the field: typed in, Return adds it
            Assert.Equal(1, m.Bus.Read16(At("focus")));
            m.Input.Text("Dentis"); Frames(12); m.Input.Text("t"); Frames(12);
            Key(0x28);
            Assert.Equal(1, m.Bus.Read16(At("n_shown")));
            var cal = File.ReadAllText(Path.Combine(dir, "system", "Calendar.cal"));
            Assert.Equal("# Our days\n2026-12-24 Christmas Eve\n12-31 New Year's Eve\n2027-01-05 Dentist\n", cal);
            Key(0x29);                                              // Esc: out of the field
            Click(panel + 30, list + 9);                            // the event chosen, Backspace removes it
            Assert.Equal(0, m.Bus.Read16(At("sel")));
            Key(0x2A);
            Assert.Equal("# Our days\n2026-12-24 Christmas Eve\n12-31 New Year's Eve\n", File.ReadAllText(Path.Combine(dir, "system", "Calendar.cal")));
            Assert.Equal(1, Shown(Days(2027, 1, 1)));               // To Do's stays (ticked in To Do)
            Click(panel + 30, list + 9);
            Key(0x2A);
            Assert.Equal(1, m.Bus.Read16(At("n_shown")));
            Click(panel + 8 + 50 + 6 + 66 + 14 + 10, 8 + 11);     // Yearly, then Add with a name: every year
            Click(panel + 8 + 20, field + 11);
            m.Input.Text("Party"); Frames(12);
            Click(panel + 8 + 20, 8 + 11);
            Assert.EndsWith("01-01 Party\n", File.ReadAllText(Path.Combine(dir, "system", "Calendar.cal")));
            Assert.Equal(1, Shown(Days(2030, 1, 1)));               // (every year)
            Assert.Equal(2, Shown(Days(2027, 1, 1)));               // (with To Do's)

        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_calendar_keeps_long_and_many_events_and_what_was_typed_when_it_cannot_be_saved()
    {
        // An event was cut at 57 bytes, and those after the 256th were gone, as soon as one was added
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/calendar.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        var cal = Path.Combine(dir, "system", "Calendar.cal");
        var events = $"2026-12-24 {string.Concat(Enumerable.Repeat("Julafton hos åtta tomtar ", 12))}\n"
            + string.Concat(Enumerable.Range(0, 600).Select(i => $"2027-02-{i % 28 + 1:00} Event {i}\n"));
        File.WriteAllText(cal, events);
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
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4); }
            var (top, left) = NovaOSTests.FrontOrigin(m);
            void Click(int x, int y) { m.Input.MouseMove(left + x, top + y); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            void Type(string text) { m.Input.Text(text); Frames(12); }
            m.Bus.Write32(app + (uint)sym["chosen"], (uint)Days(2026, 12, 24));
            Key(0x4F); Key(0x50);
            const int panel = 326, list = 38 + 4, field = list + 8 * 18 + 6;
            Click(panel + 8 + 20, field + 11);
            Type("Paket"); Key(0x28);
            Assert.Equal(events + "2026-12-24 Paket\n", File.ReadAllText(cal));
            Key(0x29);
            Click(panel + 30, list + 9);                            // the long one, the file's first, taken away: the others stay
            Key(0x2A);
            Assert.Equal(events[(events.IndexOf('\n') + 1)..] + "2026-12-24 Paket\n", File.ReadAllText(cal));

            if (OperatingSystem.IsWindows()) return;
            var saved = File.ReadAllText(cal);
            File.SetUnixFileMode(cal, UnixFileMode.UserRead);
            Click(panel + 8 + 20, field + 11);
            Type("Gran"); Key(0x28);
            Assert.Equal(saved, File.ReadAllText(cal));
            Assert.Equal(1, m.Bus.Read16(app + (uint)sym["unsaved"]));
            File.SetUnixFileMode(cal, UnixFileMode.UserRead | UnixFileMode.UserWrite);
            Key(0x28);                                              // (what was typed is still there)
            Assert.Equal(saved + "2026-12-24 Gran\n", File.ReadAllText(cal));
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
