using Nova68.Core;
using Nova68.Editor.Music;
using Nova68.Music;
using MusicSong = Nova68.Music.TrackerSong;
using MusicCell = Nova68.Music.TrackerCell;

namespace Nova68.Tests;

/// <summary>What the TB-303 brought: the chip's ladder filter, glide and accent, the player's X, Z and gate, and the lines and
/// drum grooves the tracker writes.</summary>
[Collection(nameof(CpuCollection))]
public class AcidTests
{
    private static uint Fixed(double x) => (uint)(int)Math.Round(x * 65536);
    private static void Set(Audio a, uint reg, double value) => a.Write(reg, Fixed(value), 4);

    // ── The chip ─────────────────────────────────────────────────────

    private static Audio Voice(int wave, double pitch, uint filter, double cutoff, double resonance)
    {
        var a = new Audio(new byte[16]);
        a.Write(Audio.VWave, (uint)wave, 4);
        a.Write(Audio.VFilter, filter, 4);
        foreach (var (reg, v) in new[] { (Audio.VPitch, pitch), (Audio.VAttack, 0.0), (Audio.VDecay, 0), (Audio.VSustain, 100), (Audio.VCutoff, cutoff), (Audio.VResonance, resonance) }) Set(a, reg, v);
        return a;
    }

    private static float[] Sound(Audio a, int frames)
    {
        var all = new List<float>();
        for (var f = 0; f < frames; f++)
        {
            a.EndFrame();
            for (var i = 0; i < a.SamplesPerFrame; i++) all.Add(a.FrameSamples[i * 2]);
        }
        return [.. all];
    }

    private static double Loud(float[] s) => Math.Sqrt(s.Skip(s.Length / 2).Average(x => (double)x * x));

    private static double Tone(double hz, double cutoff, double resonance, uint filter = 1 | Audio.FilterLadder)
    {
        var a = Voice((int)Audio.Wave.Sine, 69 + 12 * Math.Log2(hz / 440), filter, cutoff, resonance);
        a.Write(Audio.VCmd, Audio.CmdKeyOn, 4);
        return Loud(Sound(a, 20));
    }

    [Fact]
    public void The_ladder_is_steeper_than_the_low_pass_and_rings_at_its_cutoff()
    {
        // With no resonance: what is well below the cut-off passes (its poles are apart, so it begins to fall early), and
        // above it falls by 24 dB an octave (12 the other)
        Assert.InRange(Tone(60, 3000, 0) / Tone(60, 3000, 0, 0), 0.9, 1.1);
        Assert.InRange(20 * Math.Log10(Tone(4000, 1000, 0) / Tone(8000, 1000, 0)), 20, 25);
        Assert.InRange(20 * Math.Log10(Tone(4000, 1000, 0, 1) / Tone(8000, 1000, 0, 1)), 11, 13.5);
        // With much, the tones at the cut-off stand far over those below it
        var over = new[] { 700.0, 1000, 3000 }.Select(hz => Tone(hz, hz, 85) / Tone(hz / 3, hz, 85)).ToArray();
        Assert.True(over.All(x => x > 2), string.Join(" ", over));
    }

    [Fact]
    public void The_ladder_never_runs_away_however_it_is_turned()
    {
        var a = Voice((int)Audio.Wave.Sawtooth, 33, 1 | Audio.FilterLadder, 300, 98);
        Set(a, Audio.VVolume, 100);
        Set(a, Audio.VFenvDepth, 18000);
        var random = new Random(3);
        for (var f = 0; f < 240; f++)
        {
            if (f % 7 == 0) a.Write(Audio.VCmd, Audio.CmdKeyOn, 4);
            Set(a, Audio.VCutoff, 20 + random.NextDouble() * 17980);
            Set(a, Audio.VResonance, random.Next(3) == 0 ? 98 : random.NextDouble() * 98);
            Set(a, Audio.VAccent, random.Next(101));
            Set(a, Audio.VPitch, random.Next(20, 100));
            Assert.All(Sound(a, 1), s => Assert.InRange(s, -1.0f, 1.0f));
        }
    }

    [Fact]
    public void A_glide_goes_to_the_new_pitch_and_without_one_it_is_there_at_once()
    {
        // (how high it sounds: the zero crossings up, in the frame)
        static int Rises(Audio a) { a.EndFrame(); var n = 0; for (var i = 1; i < a.SamplesPerFrame; i++) if (a.FrameSamples[i * 2 - 2] < 0 && a.FrameSamples[i * 2] >= 0) n++; return n; }
        var a = Voice((int)Audio.Wave.Sine, 81, 0, 1000, 0);                     // 880 Hz: 14–15 a frame
        a.Write(Audio.VCmd, Audio.CmdKeyOn, 4);
        Assert.InRange(Rises(a), 14, 15);
        Set(a, Audio.VPitch, 93);
        Assert.InRange(Rises(a), 28, 31);
        Set(a, Audio.VGlide, 100);
        Set(a, Audio.VPitch, 81);
        var way = Enumerable.Range(0, 8).Select(_ => Rises(a)).ToArray();
        Assert.InRange(way[0], 17, 26);                                         // on its way …
        Assert.True(way[0] > way[2], string.Join(" ", way));
        Assert.InRange(way[7], 14, 15);                                         // … and there
        Set(a, Audio.VGlide, 0);
        Set(a, Audio.VPitch, 93);
        Assert.InRange(Rises(a), 28, 31);
    }

    [Fact]
    public void An_accent_is_louder_and_brighter_and_only_the_note_it_was_given()
    {
        static float[] Note(double accent)
        {
            var a = Voice((int)Audio.Wave.Sawtooth, 45, 1 | Audio.FilterLadder, 500, 50);
            Set(a, Audio.VAccent, accent);
            a.Write(Audio.VCmd, Audio.CmdKeyOn, 4);
            Set(a, Audio.VAccent, 0);                                          // (the next one's: this keeps its own)
            return Sound(a, 6);
        }
        static double Bright(float[] s) => Math.Sqrt(s.Zip(s.Skip(1), (a, b) => (double)(b - a) * (b - a)).Average()) / Loud(s);
        float[] plain = Note(0), strong = Note(100);
        Assert.InRange(Loud(strong) / Loud(plain), 1.2, 3);
        Assert.True(Bright(strong) > 1.15 * Bright(plain));
    }

    // ── The player ───────────────────────────────────────────────────

    private const uint SongAt = 0x0020_0000;

    // A song of one channel at a tick a frame, played; what the voice does each frame
    private static List<(double Pitch, uint Stage, double Glide, double Accent)> Play(string rows, int frames, string more = "", int speed = 6)
    {
        var json = $$"""
            { "Speed": {{speed}}, "Tempo": 150, "Channels": 4,
              "Instruments": [ { "Wave": "Sine", "Volume": 0.5, "Attack": 0, "Decay": 0, "Sustain": 100, "Release": 1 {{more}} } ],
              "Patterns": [ [ {{rows}} ] ] }
            """;
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        SongWriter.Write(MusicSong.FromJson(json), _ => null).CopyTo(m.Bus.Ram, SongAt);
        ushort[] code = [0x41F9, 0x0020, 0x0000, 0x7200, 0x7012, 0x4E41, 0x60FE];         // lea song,a0; moveq #0,d1; MusicPlay; bra *
        for (var i = 0; i < code.Length; i++) m.Bus.Write16(0x0010_0000 + (uint)i * 2, code[i]);
        m.Cpu[CpuRegister.PC] = 0x0010_0000;
        var seen = new List<(double, uint, double, double)>();
        for (var f = 0; f < frames; f++)
        {
            m.RunFrame();
            double Reg(uint r) => (int)m.Audio.Read(r, 4) / 65536.0;
            seen.Add((Reg(Audio.VPitch), m.Audio.Read(Audio.VCmd, 4) >> 8, Reg(Audio.VGlide), Reg(Audio.VAccent)));
        }
        return seen;
    }

    [Fact]
    public void A_note_with_a_gate_is_let_go_by_itself()
    {
        var seen = Play("\"C-4 01 .. ...\", \"--- .. .. ...\", \"E-4 01 .. ...\"", 18, ", \"Gate\": 50");
        Assert.All(seen[..3], s => Assert.True(s.Stage is 1 or 2 or 3));
        Assert.All(seen[4..12], s => Assert.Equal(0u, s.Stage));                // half a row, and then silence through the empty one
        Assert.True(seen[12].Stage is 1 or 2 or 3);
        // Without a gate it is held until something else
        Assert.All(Play("\"C-4 01 .. ...\", \"--- .. .. ...\"", 11), s => Assert.True(s.Stage is 1 or 2 or 3));
    }

    [Fact]
    public void Z_holds_the_note_and_slides_into_the_next_without_striking_it()
    {
        // The second note at the first's Z: held past the gate, slid to in the instrument's time; the third is struck again
        var seen = Play("\"C-4 01 .. Z00\", \"G-4 01 .. ...\", \"C-5 01 .. ...\"", 18, ", \"Gate\": 50, \"Glide\": 80");
        Assert.All(seen[..9], s => Assert.True(s.Stage is 2 or 3 or 1));
        Assert.Equal((60, 0), (seen[5].Pitch, seen[5].Glide));
        Assert.Equal((67, 80), (seen[6].Pitch, seen[6].Glide));
        Assert.Equal(0u, seen[11].Stage);                                       // its own gate
        Assert.Equal((72, 0), (seen[12].Pitch, seen[12].Glide));
        // Zxx in so many ms; held over an empty row too
        seen = Play("\"C-4 01 .. Z20\", \"--- .. .. ...\", \"G-4 01 .. ...\"", 18, ", \"Gate\": 50");
        Assert.All(seen[..13], s => Assert.True(s.Stage is 1 or 2 or 3));
        Assert.Equal((67, 32), (seen[12].Pitch, seen[12].Glide));
        // After a note let go there is nothing to slide from: struck
        seen = Play("\"C-4 01 .. Z00\", \"=== .. .. ...\", \"G-4 01 .. ...\"", 18);
        Assert.Equal((67, 0), (seen[12].Pitch, seen[12].Glide));
        Assert.True(seen[13].Stage is 1 or 2 or 3);
    }

    [Fact]
    public void X_accents_the_note_as_much_as_the_instrument_says_or_it_does()
    {
        var seen = Play("\"C-4 01 .. X00\", \"C-4 01 .. ...\", \"C-4 01 .. XFF\", \"C-4 01 .. Z00 X00\"", 24, ", \"Accent\": 70");
        Assert.Equal([70.0, 0, 100, 70], new[] { 1, 7, 13, 19 }.Select(f => seen[f].Accent));
        Assert.Equal(50, Play("\"C-4 01 .. X00\"", 3)[1].Accent);
    }

    [Fact]
    public void A_song_without_any_of_it_reads_and_writes_as_before()
    {
        var inst = new Editor.Music.TrackerInstrument { Name = "Plain" };
        var json = System.Text.Json.JsonSerializer.Serialize(inst);
        foreach (var name in new[] { "Ladder", "Gate", "Accent", "Glide" }) Assert.DoesNotContain($"\"{name}\"", json);
    }

    // ── The lines ────────────────────────────────────────────────────

    [Fact]
    public void A_line_by_chance_is_in_its_scale_and_does_what_is_asked()
    {
        for (var seed = 0; seed < 60; seed++)
        {
            var line = new AcidLine(seed) { Scale = seed % AcidLine.Scales.Length };
            line.New();
            Assert.True(line[0].On);
            Assert.All(line.Steps, s => Assert.InRange(s.Note, 0, AcidLine.MostOver));
            Assert.All(line.Steps, s => Assert.Contains(s.Note % 12, AcidLine.Scales[line.Scale].Notes));
            Assert.All(line.Steps, s => Assert.True(s.On || !s.Slide && !s.Accent));
            // One part anew leaves the others as they were
            var was = line.Copy();
            line.NewSlides();
            Assert.Equal(was.Select(s => s with { Slide = false }), line.Steps.Select(s => s with { Slide = false }));
            line.NewAccents();
            Assert.Equal(was.Select(s => (s.Note, s.On)), line.Steps.Select(s => (s.Note, s.On)));
            line.NewNotes();
            Assert.Equal(was.Select(s => s.On), line.Steps.Select(s => s.On));
        }
        // None and all
        var none = new AcidLine(1) { Slides = 0, Accents = 0, Octaves = 0, Notes = 100 };
        none.New();
        Assert.All(none.Steps, s => Assert.True(s is { On: true, Slide: false, Accent: false, Note: < 12 }));
    }

    [Fact]
    public void A_line_is_read_back_from_the_pattern_it_was_written_in()
    {
        for (var seed = 0; seed < 40; seed++)
        {
            var line = new AcidLine(seed) { Length = 16 };
            line.New();
            var rows = Enumerable.Range(0, 64).Select(r => line.Cell(r)).Select(c => (c.Note, c.Effects.Contains('X'), c.Effects.Contains('Z'))).ToList();
            var read = new AcidLine(0);
            Assert.True(read.Read(rows));
            Assert.Equal(rows, Enumerable.Range(0, 64).Select(r => read.Cell(r)).Select(c => (c.Note, c.Effects.Contains('X'), c.Effects.Contains('Z'))));
        }
        Assert.False(new AcidLine().Read([(null, false, false)]));
        Assert.False(new AcidLine().Read([(20, false, false), (90, false, false)]));
    }

    [Fact]
    public void A_line_shifts_round_grows_and_goes_into_another_scale()
    {
        var line = new AcidLine(5);
        line.New();
        var was = line.Copy();
        line.Shift(3);
        Assert.Equal(was[0], line[3]);
        line.Shift(-3);
        Assert.Equal(was, line.Steps);
        line.Length = 32;
        Assert.Equal([.. was, .. was], line.Steps);
        line.Length = 8;
        Assert.Equal(was[..8], line.Steps);
        line.Scale = Array.FindIndex(AcidLine.Scales, s => s.Name == "Octaves");
        line.Fit();
        Assert.All(line.Steps, s => Assert.Equal(0, s.Note % 12));
    }

    // ── The grooves ──────────────────────────────────────────────────

    private static List<string> Kit(string name) => [.. InstrumentLibrary.Load(Path.Combine(InstrumentLibrary.Folder, "Kits", name + ".amosinst")).Kit!.Select(s => s.Short)];

    public static TheoryData<string> Grooves => [.. DrumGrooves.All.Select(g => g.Name)];

    [Theory, MemberData(nameof(Grooves))]
    public void Every_groove_plays_on_every_kit(string name)
    {
        var g = DrumGrooves.All.Single(x => x.Name == name);
        Assert.True(g.Steps is 16 or 32);
        Assert.All(g.Voices, v => Assert.True(v.Steps.Length == g.Steps && v.Steps.All("Xxo.".Contains), $"{v.Voice}: {v.Steps.Length} steps"));
        Assert.InRange(g.Bpm, 60, 180);
        foreach (var kit in new[] { "808 Style", "909 Style", "Analog", "Chip" })
        {
            var sounds = Kit(kit);
            Assert.All(g.Voices, v => Assert.True(DrumGrooves.Pad(sounds, v.Voice) >= 0, $"{kit} has nothing for {v.Voice}"));
            foreach (var (life, fill, swing) in new[] { (0, false, 0), (100, true, 2) })
            {
                var hits = DrumGrooves.Write(g, 64, sounds, life, fill, swing, 7);
                Assert.NotEmpty(hits);
                Assert.All(hits, h => Assert.True(h.Row is >= 0 and < 64 && h.Lane is >= 0 and < DrumGrooves.Lanes && h.Pad < sounds.Count && h.Volume is > 0 and <= 64));
                Assert.Equal(hits.Count, hits.Select(h => (h.Row, h.Lane)).Distinct().Count());     // one in each place
                Assert.All(hits, h => Assert.Equal(h.Row % 2 == 1 ? swing : 0, h.Late));
            }
        }
        // At home, by itself: its first bar as it is written, and each bar the same
        var own = Kit(g.Kit);
        var plain = DrumGrooves.Write(g, 64, own, 0, false, 0, 1);
        var kick = DrumGrooves.Pad(own, "BD");
        Assert.Equal(Enumerable.Range(0, 64).Where(r => g.Voices[0].Steps[r % g.Steps] != '.'), plain.Where(h => h.Pad == kick).Select(h => h.Row));
    }

    [Fact]
    public void Life_leaves_the_first_bar_and_the_same_seed_is_the_same()
    {
        var g = DrumGrooves.All.Single(x => x.Name == "House");
        var kit = Kit("909 Style");
        var plain = DrumGrooves.Write(g, 64, kit, 0, false, 0, 1);
        var alive = DrumGrooves.Write(g, 64, kit, 100, false, 0, 1);
        Assert.Equal(plain.Where(h => h.Row < 16), alive.Where(h => h.Row < 16));
        Assert.NotEqual(plain, alive);
        Assert.Equal(alive, DrumGrooves.Write(g, 64, kit, 100, false, 0, 1));
        Assert.NotEqual(alive, DrumGrooves.Write(g, 64, kit, 100, false, 0, 2));
        // The kick goes on through a fill
        var filled = DrumGrooves.Write(g, 64, kit, 0, true, 0, 1);
        Assert.Contains(filled, h => h is { Row: 60, Pad: 0 });
    }

    [Fact]
    public void The_librarys_303s_are_the_ladder_and_compile_so()
    {
        foreach (var name in new[] { "303 Style Saw", "303 Style Square" })
        {
            var file = Path.Combine(InstrumentLibrary.Folder, "Bass", name + ".amosinst");
            var inst = System.Text.Json.JsonSerializer.Deserialize<Nova68.Music.TrackerInstrument>(File.ReadAllText(file))!;
            var c = InstrumentCompiler.Compile(inst, 1, _ => null);
            Assert.Equal(1 | Audio.FilterLadder, c[Audio.VFilter]);
            Assert.Equal((55, 70, 60), (c.GatePercent, c.AccentPercent, c.GlideMs));
        }
        Assert.Equal(MusicCell.NoNote, MusicCell.Parse("--- .. .. Z00 X00").Note);
    }
}
