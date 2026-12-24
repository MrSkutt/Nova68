using System.Globalization;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Little Hours (HD/examples/asm/littlehours): a village that lives by the clock, and the drawer its clock can be set in.</summary>
[Collection(nameof(CpuCollection))]
public class LittleHoursTests
{
    private const int Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52, Space = 0x2C, Esc = 0x29, F = 0x09, One = 0x1E;
    private static readonly int[] Code = [Left, Right, Left, Right, Up, Up, Down];
    private const int Clock = 0, Year = 1, Month = 2, Day = 3, Hour = 4, Minute = 5, Pace = 6, Weather = 7, Shown = 8, Sound = 9, Everything = 10, Close = 11;

    [Fact]
    public void It_starts_by_the_computers_clock_and_comes_back_to_it()
    {
        using var v = new Village();
        v.IsNow();
        v.Keys(One + 3);                                        // noon, today
        Assert.Equal((0, 12 * 60), (v.Word("is_now"), v.Word("minute")));
        v.Keys(One + 8);                                        // the night
        Assert.Equal(2 * 60, v.Word("minute"));
        v.Keys(Space);
        v.IsNow();
        v.Keys(Esc);
        Assert.Equal(1, v.Word("quit"));
    }

    [Fact]
    public void F_lets_time_fly_until_it_is_pressed_again_and_no_frame_is_late()
    {
        using var v = new Village();
        v.Set(new DateTime(2027, 1, 12, 15, 0, 0));
        v.Frames(60);
        v.Keys(F);
        v.Late = 0;
        v.Frames(950);                                          // through the dusk, the evening and the night
        Assert.Equal(0, v.Late);
        Assert.Equal(1, v.Word("by_itself"));
        Assert.Equal(new DateTime(2027, 1, 13), v.Date);
        v.Keys(F);
        var minute = v.Word("minute");
        v.Frames(50);
        Assert.InRange(v.Word("minute") - minute, 0, 1);
        var before = v.Now;
        v.Hold(Left, 100);                                      // the arrow left: back, as long as it is held
        Assert.InRange((before - v.Now).TotalMinutes, 20, 100);
        Assert.Equal(0, v.Word("speed"));
    }

    [Fact]
    public void The_sun_the_moon_and_the_people_are_where_they_should_be()
    {
        using var v = new Village();
        v.Set(new DateTime(2026, 12, 24, 12, 0, 0));
        v.Frames(90);
        Assert.InRange(v.Single("sun_up"), 7.0, 8.0);           // 59 degrees north, two days after midwinter
        Assert.InRange(v.Single("moon_age"), 0.48, 0.52);       // a full moon that night
        v.Set(new DateTime(2026, 12, 24, 18, 0, 0));
        v.Frames(90);
        Assert.True(v.Single("sun_up") < -10 && v.Single("moon_up") > 0);
        Assert.InRange(v.Single("snowing"), 0.3, 0.8);          // on Christmas Eve it snows
        v.Set(new DateTime(2027, 1, 12, 15, 20, 0));
        v.Frames(90);
        Assert.Contains("the clockmaker", v.WhoIsAt("tree"));
        Assert.Contains("the teacher", v.WhoIsAt("tree"));      // quite by accident
        v.Set(new DateTime(2027, 1, 12, 3, 0, 0));
        v.Frames(90);
        Assert.DoesNotContain("the clockmaker", v.WhoIsAt("tree"));
    }

    [Fact]
    public void The_code_opens_the_clockmakers_drawer_where_the_day_the_pace_and_the_weather_are_set()
    {
        using var v = new Village();
        v.Keys(Code);
        Assert.Equal(1, v.Word("service"));
        v.IsNow();                                              // the code's arrows have not moved the time
        v.Set(new DateTime(2027, 12, 31, 23, 59, 30));
        v.Line(Clock);
        v.Line(Minute); v.Keys(Right);                          // over midnight, and into the next year
        Assert.Equal(new DateTime(2028, 1, 1), v.Date);
        Assert.Equal(0, v.Word("minute"));
        v.Line(Day); v.Keys(Left);
        Assert.Equal(new DateTime(2027, 12, 31), v.Date);
        v.Line(Month); v.Keys(Right, Right);                    // 31 January, 29 February
        Assert.Equal(new DateTime(2028, 2, 29), v.Date);
        v.Line(Year); v.Keys(Right);
        Assert.Equal(new DateTime(2029, 2, 28), v.Date);
        v.Line(Month); v.Keys(Left, Left);
        Assert.Equal(new DateTime(2028, 12, 28), v.Date);
        v.Line(Hour); v.Keys(Right, Right, Left);
        Assert.Equal((0, 60), (v.Word("is_now"), v.Word("minute")));
        v.Hold(Right, 80);                                      // held it goes on and on
        Assert.InRange(v.Word("minute"), 8 * 60, 20 * 60);
        v.Line(Weather); v.Keys(Right, Right, Right, Right, Right);
        v.Frames(20);
        Assert.Equal((1f, 1f), (v.Single("cloudy"), v.Single("snowing")));
        v.Line(Shown); v.Keys(Right);
        v.Line(Sound); v.Keys(Left);
        v.Line(Pace); v.Keys(Right, Right);                     // a minute a second
        var before = v.Now;
        v.Frames(120);
        Assert.InRange((v.Now - before).TotalSeconds, 110, 130);
        v.Keys(Esc);
        Assert.Equal((0, 0), (v.Word("service"), v.Word("quit")));
        Assert.Equal([.. "LHO1"u8, 3, 4, 1, 0], v.Settings);

        v.Start();                                              // the next time: from now on, at that pace
        Assert.Equal((0, 1), (v.Word("is_now"), v.Word("speed")));
        Assert.InRange(Math.Abs((v.Now - DateTime.Now).TotalMinutes), 0, 10);
        v.Keys(Space);                                          // it is now again, and goes as it does
        v.IsNow();
        Assert.Equal([.. "LHO1"u8, 1, 4, 1, 0], v.Settings);
        v.Keys(Code);
        v.Line(Everything); v.Keys(Space);
        v.Line(Close); v.Keys(Space);
        Assert.Equal(0, v.Word("service"));
        Assert.Equal([.. "LHO1"u8, 1, 0, 0, 1], v.Settings);
    }

    [Fact]
    public void Settings_that_are_not_are_not_used()
    {
        using var v = new Village([.. "LHO1"u8, 9, 0, 0, 1]);
        v.IsNow();
        v.Keys(Code);
        Assert.Equal((1, 1), (v.Word("service"), v.Byte("opts")));
    }

    /// <summary>The program started in a folder of its own.</summary>
    private sealed class Village : IDisposable
    {
        private readonly Machine _m = new();
        private readonly Dictionary<string, long> _symbols;
        private readonly string _dir = Directory.CreateTempSubdirectory("littlehours").FullName;
        private int _frame;
        public int Late;

        public Village(byte[]? settings = null)
        {
            var root = new DirectoryInfo(AppContext.BaseDirectory);
            while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
            var game = Path.Combine(root.FullName, "HD", "examples", "asm", "littlehours");
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
            _symbols = M68kAssembler.AssembleFile(Path.Combine(game, "littlehours.s"), options).Symbols.ToDictionary(s => s.Key, s => (long)s.Value);
            foreach (var file in (string[])["littlehours.n68", "village.scene", "people.bin", "village.txt"]) File.Copy(Path.Combine(game, file), Path.Combine(_dir, file));
            if (settings != null) File.WriteAllBytes(Path.Combine(_dir, "littlehours.cfg"), settings);
            _m.LoadRom(SystemRom.Load());
            _m.Host.Mount(_dir);
            _m.Host.BootPath = "littlehours.n68";
            Start();
        }

        public void Start()
        {
            SetWord("frame", 0);
            _m.Reset();
            for (var i = 0; i < 900 && (Word("frame") is < 3 or > 100); i++) _m.RunFrame();
            Assert.InRange(Word("frame"), 3, 100);
            Late = 0;
        }

        public void Dispose() { _m.Dispose(); Directory.Delete(_dir, true); }

        private uint At(string name, int offset = 0) => 0x100000 + (uint)_symbols[name] + (uint)offset;
        public int Word(string name) => (short)_m.Bus.Read16(At(name));
        public int Byte(string name) => _m.Bus.Read8(At(name));
        public float Single(string name) => BitConverter.Int32BitsToSingle((int)_m.Bus.Read32(At(name)));
        private void SetWord(string name, int value) => _m.Bus.Write16(At(name), (ushort)value);
        public byte[] Settings => File.ReadAllBytes(Path.Combine(_dir, "littlehours.cfg"));
        public DateTime Date => new(Word("year_is"), Word("month_is"), Word("day_is"));
        public DateTime Now => Date.AddSeconds(BitConverter.Int64BitsToDouble(((long)_m.Bus.Read32(At("now_sec")) << 32) | _m.Bus.Read32(At("now_sec", 4))));

        public void IsNow()
        {
            Frames(3);
            Assert.Equal(1, Word("is_now"));
            Assert.InRange(Math.Abs((Now - DateTime.Now).TotalSeconds), 0, 30);
        }

        /// <summary>Another day and hour, as if the drawer had been used for it.</summary>
        public void Set(DateTime when)
        {
            SetWord("is_now", 0);
            _m.Bus.Write32(At("today"), (uint)(when.Date - DateTime.UnixEpoch).TotalDays - 1);
            var bits = BitConverter.DoubleToInt64Bits(86400 + when.TimeOfDay.TotalSeconds);    // (after the midnight before: so the day is made)
            _m.Bus.Write32(At("now_sec"), (uint)(bits >> 32));
            _m.Bus.Write32(At("now_sec", 4), (uint)bits);
            Frames(2);
            Assert.Equal(when.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture), Now.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture));
        }

        public void Frames(int n)
        {
            for (; n > 0; n--)
            {
                _m.RunFrame();
                if (Word("frame") == _frame) Late++;
                _frame = Word("frame");
            }
        }

        public void Hold(int key, int frames) { _m.Input.KeyDown(key); Frames(frames); _m.Input.KeyUp(key); Frames(3); }
        public void Keys(params int[] keys) { foreach (var key in keys) Hold(key, 3); }
        public void Line(int line) { for (var i = 0; i < 20 && Word("menu_line") != line; i++) Keys(Down); Assert.Equal(line, Word("menu_line")); }

        /// <summary>The names of those who are at a place, and not on their way.</summary>
        public string WhoIsAt(string place)
        {
            string Text(uint at) { var s = ""; for (int c; (c = _m.Bus.Read8(at)) != 0; at++) s += (char)c; return s; }
            var scene = 0x02200000u;
            var places = scene + _m.Bus.Read32(scene + 68);
            var which = Enumerable.Range(0, _m.Bus.Read16(places)).Single(i => Text(places + 2 + (uint)(i * 18)) == place);
            var names = Enumerable.Range(0, 15).Select(i => At("persons", i * 580)).Where(p => _m.Bus.Read32(p) != 0 && (short)_m.Bus.Read16(p + 60) == which).Select(p => Text(_m.Bus.Read32(p)));
            return string.Join("; ", names);
        }
    }
}
