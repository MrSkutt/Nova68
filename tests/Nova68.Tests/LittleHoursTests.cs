using System.Globalization;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Little Hours (HD/examples/asm/littlehours): a village that lives by the clock and the year, and the drawer its clock can be set in.</summary>
[Collection(nameof(CpuCollection))]
public class LittleHoursTests
{
    private const int Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52, Space = 0x2C, Esc = 0x29, F = 0x09, S = 0x16, One = 0x1E;
    private static readonly int[] Code = [Left, Right, Left, Right, Up, Up, Down];
    private const int Clock = 0, Season = 1, Year = 2, Month = 3, Day = 4, Hour = 5, Minute = 6, Pace = 7, Weather = 8, Shown = 9, Sound = 10, Everything = 11;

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
    public void Days_of_their_own_midsummer_lucia_and_a_wedding_come_on_their_days_only()
    {
        using var v = new Village();
        v.Set(new DateTime(2027, 6, 24, 15, 30, 0)); v.Frames(200);        // the day before: an ordinary day
        Assert.DoesNotContain("Alma, the baker", v.WhoIsAt("tree"));
        v.Set(new DateTime(2027, 6, 25, 15, 30, 0)); v.Frames(200);        // Midsummer Eve: round the maypole
        var round = v.WhoIsAt("tree");
        foreach (var who in new[] { "Alma, the baker", "Otto, the clockmaker", "Ellen, the teacher", "Tilda, who is seven", "Gustav, from the farm", "the vicar" })
            Assert.Contains(who, round);
        Assert.Equal(1, v.Word("has_days"));
        v.Set(new DateTime(2026, 6, 25, 15, 30, 0)); v.Frames(200);        // the 25th, but a Thursday: not then
        Assert.DoesNotContain("Alma, the baker", v.WhoIsAt("tree"));
        v.Set(new DateTime(2027, 7, 10, 14, 30, 0)); v.Frames(200);        // the wedding, in the church
        Assert.Contains("Otto, the clockmaker", v.WhoIsAt("church"));
        Assert.Contains("Ellen, the teacher", v.WhoIsAt("church"));
        v.Set(new DateTime(2028, 7, 10, 14, 30, 0)); v.Frames(200);        // only in 2027
        Assert.DoesNotContain("Otto, the clockmaker", v.WhoIsAt("church"));
        v.Set(new DateTime(2027, 12, 13, 6, 40, 0)); v.Frames(200);        // Lucia: singing at the clockmaker's
        Assert.Contains("Tilda, who is seven", v.WhoIsAt("clock"));
        v.Set(new DateTime(2027, 12, 14, 6, 40, 0)); v.Frames(200);
        Assert.DoesNotContain("Tilda, who is seven", v.WhoIsAt("clock"));
    }

    [Fact]
    public void On_the_wedding_day_the_bells_peal_after_noon_and_a_fiddle_plays_from_three()
    {
        using var v = new Village();
        v.Set(new DateTime(2027, 7, 10, 12, 1, 10)); v.Frames(130);        // the peal: the bells one after another
        var notes = new HashSet<int>();
        for (var i = 0; i < 130; i++) { v.Frames(1); notes.Add(v.VoicePitch(1) >> 16); }
        Assert.Superset(new HashSet<int> { 74, 71, 69, 66, 64, 62 }, notes);
        v.Set(new DateTime(2027, 7, 10, 15, 10, 0)); v.Frames(200);        // the fiddle under the tree
        Assert.True(v.Sounding(13), "the fiddle");
        Assert.InRange(v.VoicePitch(13) >> 16, 69, 83);
        v.Set(new DateTime(2027, 7, 11, 15, 10, 0)); v.Frames(200);        // the day after: neither
        Assert.False(v.Sounding(13), "no fiddle the day after");
    }

    [Fact]
    public void Lucia_carries_her_crown_of_candles_and_the_star_boy_his_star_in_the_dark_morning_only()
    {
        using var v = new Village();
        var first = (int)v.Symbol("SPR_CARRY");
        int Lit() { var n = 0; for (var k = 0; k < 6; k++) if (v.SpriteCtrl(first + k) != 0) n++; return n; }
        v.Set(new DateTime(2027, 12, 13, 6, 45, 0)); v.Frames(200);         // singing at the clockmaker's, in the dark
        Assert.Equal(4, Lit());                                              // two shines, two flames
        var images = Enumerable.Range(0, 6).Select(k => v.SpriteImage(first + k)).ToList();
        Assert.Contains(v.Symbol("dots_crown"), images);
        Assert.Contains(v.Symbol("dots_bulb") + 9, images);
        v.Set(new DateTime(2027, 12, 13, 11, 40, 0)); v.Frames(200);         // still Lucia, at noon: no light to be seen
        Assert.Equal(0, Lit());
        v.Set(new DateTime(2027, 12, 14, 6, 45, 0)); v.Frames(200);          // the day after: nobody carries one
        Assert.Equal(0, Lit());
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
        v.Keys(Esc);
        Assert.Equal(0, v.Word("service"));
        Assert.Equal([.. "LHO1"u8, 1, 0, 0, 1], v.Settings);
    }

    [Theory]
    [InlineData("2027-03-20", 0)] [InlineData("2027-03-21", 1)] [InlineData("2027-05-31", 1)] [InlineData("2027-06-01", 2)] [InlineData("2027-08-31", 2)] [InlineData("2027-09-01", 3)] [InlineData("2027-11-30", 3)] [InlineData("2027-12-01", 0)] [InlineData("2028-02-29", 0)]
    public void Each_day_has_its_season(string day, int season)
    {
        using var v = new Village();
        v.Set(DateTime.Parse(day, CultureInfo.InvariantCulture).AddHours(10));
        Assert.Equal((season, season), (v.Word("season_wanted"), v.Word("season")));
    }

    [Fact]
    public void S_goes_through_the_year_and_the_village_changes_piece_by_piece()
    {
        using var v = new Village();
        v.Set(new DateTime(2026, 12, 24, 18, 45, 0)); v.Frames(320);
        Assert.Equal("Nils, who is eight, nearly nine", v.Name(5));
        foreach (var (day, season, nils) in new[] { (new DateTime(2027, 5, 20), 1, "Nils, who is nine, at last"), (new DateTime(2027, 6, 23), 2, "Nils, who is nine"), (new DateTime(2027, 10, 12), 3, "Nils, who is nine and a half"), (new DateTime(2027, 12, 24), 0, "Nils, who is eight, nearly nine") })
        {
            v.Keys(S);
            Assert.Equal((day, season), (v.Date, v.Word("season")));
            Assert.True(v.Word("season_left") > 0);                                      // not all of it at once …
            v.Late = 0;
            v.Frames(320);
            Assert.Equal((0, 0), (v.Word("season_left"), v.Late));                       // … but soon, and no frame is late
            Assert.Equal(nils, v.Name(5));
            Assert.Equal(season == 2, v.Swims(10));                                      // the station master, one can tell by the cap
        }
        v.Keys(Code);                                                                    // and in the drawer, back too
        v.Line(Season); v.Keys(Left); v.Frames(320);
        Assert.Equal((new DateTime(2027, 10, 12), 3), (v.Date, v.Word("season")));
        v.Line(Season); v.Keys(Left);                                                    // (the next one waits till this one is there)
        Assert.Equal(new DateTime(2027, 6, 23), v.Date);
        v.Keys(Left);
        Assert.Equal((new DateTime(2027, 5, 20), 1), (v.Date, v.Word("season_wanted")));
        v.Frames(700);
        Assert.Equal((1, 0), (v.Word("season"), v.Word("season_left")));
    }

    [Fact]
    public void Its_colours_go_with_the_days_of_the_season()
    {
        using var v = new Village();
        (int, int) Mix(DateTime day) { v.Set(day); return (v.Word("mix_from"), v.Word("mix_part")); }
        Assert.Equal((0, 0), Mix(new DateTime(2027, 9, 1)));
        Assert.Equal((0, 20 * 256 / 39), Mix(new DateTime(2027, 9, 21)));
        Assert.Equal((1, 0), Mix(new DateTime(2027, 10, 10)));                           // the leaves are at their most beautiful
        Assert.Equal((1, 256), Mix(new DateTime(2027, 11, 20)));                         // and have fallen
        Assert.Equal((0, 0), Mix(new DateTime(2027, 12, 1)));
        Assert.Equal((0, 31 * 256 / 55), Mix(new DateTime(2028, 1, 1)));                 // (that winter began last year)
    }

    [Fact]
    public void At_the_turn_of_the_year_it_clears_up_and_there_are_fireworks()
    {
        using var v = new Village();
        int Alive() => Enumerable.Range(0, 84).Count(k => v.Word("sparks", k * 24 + 16) != 0);
        v.Set(new DateTime(2027, 12, 30, 23, 59, 30)); v.Frames(600);
        Assert.Equal(0, Alive());                                                       // another night: none
        v.Set(new DateTime(2027, 12, 31, 23, 59, 57)); v.Late = 0; v.Frames(400);
        Assert.InRange(Alive(), 20, 84);                                                // twelve: three at once, and soon more
        Assert.Equal(0f, v.Single("snowing"));                                          // (it has cleared up)
        Assert.Equal(0, v.Late);
        v.Set(new DateTime(2028, 1, 1, 1, 30, 0)); v.Frames(400);
        Assert.Equal(0, Alive());                                                       // over
    }

    [Fact]
    public void Without_a_seasons_files_it_stays_as_it_is()
    {
        using var v = new Village();
        v.Set(new DateTime(2027, 5, 20, 12, 0, 0)); v.Frames(320);
        File.Delete(Path.Combine(v.Folder, "summer.scene"));
        v.Keys(S);
        var frame = v.Word("frame");
        v.Frames(60);
        Assert.Equal((new DateTime(2027, 6, 23), 60, "Nils, who is nine, at last"), (v.Date, v.Word("frame") - frame, v.Name(5)));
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
            foreach (var file in (string[])["littlehours.n68", "village.txt", .. new[] { "winter", "spring", "summer", "autumn" }.SelectMany(q => new[] { q + ".scene", q + ".people", q + ".txt" })]) File.Copy(Path.Combine(game, file), Path.Combine(_dir, file));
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
        public int Word(string name, int offset) => (short)_m.Bus.Read16(At(name, offset));
        public int Byte(string name) => _m.Bus.Read8(At(name));
        // Sprite n's control word (0: not shown) and its image
        public int SpriteCtrl(int n) => _m.Bus.Read16(0xFF012000u + (uint)n * 32);
        public long SpriteImage(int n) => _m.Bus.Read32(0xFF012000u + (uint)n * 32 + 12) - 0x100000;
        public long Symbol(string name) => _symbols[name];
        public float Single(string name) => BitConverter.Int32BitsToSingle((int)_m.Bus.Read32(At(name)));
        private void SetWord(string name, int value) => _m.Bus.Write16(At(name), (ushort)value);
        public string Folder => _dir;
        public string Name(int who) => Text(_m.Bus.Read32(At("persons", who * 580)));
        public bool Swims(int who) => _m.Bus.Read16(At("persons", who * 580 + 62)) != 0;
        private string Text(uint at) { var s = ""; for (int c; (c = _m.Bus.Read8(at)) is not (0 or 10); at++) s += (char)c; return s; }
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

        public int VoicePitch(int voice) => (int)_m.Bus.Read32(0xFF030000u + (uint)voice * 0x100 + 4);
        public bool Sounding(int voice) => (_m.Bus.Read32(0xFF030000u + (uint)voice * 0x100) & 1) != 0;
        public void Hold(int key, int frames) { _m.Input.KeyDown(key); Frames(frames); _m.Input.KeyUp(key); Frames(3); }
        public void Keys(params int[] keys) { foreach (var key in keys) Hold(key, 3); }
        public void Line(int line) { for (var i = 0; i < 20 && Word("menu_line") != line; i++) Keys(Down); Assert.Equal(line, Word("menu_line")); }

        /// <summary>The names of those who are at a place, and not on their way.</summary>
        public string WhoIsAt(string place)
        {
            var scene = 0x02200000u;
            var places = scene + _m.Bus.Read32(scene + 68);
            var which = Enumerable.Range(0, _m.Bus.Read16(places)).Single(i => Text(places + 2 + (uint)(i * 18)) == place);
            var names = Enumerable.Range(0, 18).Select(i => At("persons", i * 580)).Where(p => _m.Bus.Read32(p) != 0 && (short)_m.Bus.Read16(p + 60) == which).Select(p => Text(_m.Bus.Read32(p)));
            return string.Join("; ", names);
        }
    }
}
