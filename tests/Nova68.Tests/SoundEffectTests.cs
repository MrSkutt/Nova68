using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Editor.Music;
using SoundEffect = Nova68.Music.SoundEffect;

namespace Nova68.Tests;

/// <summary>The sound effect workshop's effects: each kind made, as an instrument the ROM plays, heard as it should
/// (a laser falling, a coin jumping up), kept in a sound bank with its numbers, and played by Basic's TRACK SFX.</summary>
[Collection(nameof(CpuCollection))]
public class SoundEffectTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    // A bank: the effects as its instruments (a pattern, empty)
    private static TrackerSong Bank(params (string Name, SoundEffect Effect)[] effects)
    {
        var bank = new TrackerSong { Title = "Sound effects", Speed = 6, Tempo = 125, Channels = 4 };
        foreach (var (name, e) in effects) bank.Instruments.Add(e.ToInstrument(name));
        return bank;
    }

    [Fact]
    public void Every_kind_makes_instruments_the_ROMs_player_takes()
    {
        foreach (var kind in SoundEffect.Kinds)
            for (var seed = 0; seed < 25; seed++)
            {
                var e = SoundEffect.Make(kind, new Random(seed));
                var inst = e.ToInstrument(kind);
                Assert.Equal(0, inst.Sustain);                              // it dies away by itself
                Assert.True(inst.Table.Count == e.Ticks || inst.Table.Count == 1, $"{kind} {seed}: {inst.Table.Count} of {e.Ticks}");
                Assert.InRange(e.Ticks, 1, 250);
                var music = Nova68.Music.TrackerSong.FromJson(Bank((kind, e)).ToJson());   // as the converter reads the bank
                var compiled = Nova68.Music.InstrumentCompiler.Compile(music.Instruments[0], 1, _ => null);
                Assert.Equal(inst.Table.Count, compiled.Table.Length);
                var m = e.Mutated(new Random(seed + 100));
                m.ToInstrument("x");                                        // (still in its ranges)
                foreach (var (name, _, min, max, _) in SoundEffect.Ranges) Assert.InRange(m.Get(name), min, max);
            }
    }

    [Fact]
    public void A_bank_keeps_each_effects_numbers()
    {
        var coin = SoundEffect.Make("Coin", new Random(1));
        var boom = SoundEffect.Make("Explosion", new Random(2));
        var path = Path.Combine(Path.GetTempPath(), $"nova68-sfx-{Guid.NewGuid():N}.amostrk");
        try
        {
            Bank(("Coin", coin), ("Boom", boom)).Save(path);
            var back = TrackerSong.Load(path);
            Assert.Equal(["Coin", "Boom"], back.Instruments.Select(i => i.Name));
            foreach (var (name, _, _, _, _) in SoundEffect.Ranges)
            {
                Assert.Equal(coin.Get(name), SoundEffects.Of(back.Instruments[0]).Get(name));
                Assert.Equal(boom.Get(name), SoundEffects.Of(back.Instruments[1]).Get(name));
            }
            Assert.Equal("Noise", SoundEffects.Of(back.Instruments[1]).Wave);
            Assert.DoesNotContain("\"Ticks\"", File.ReadAllText(path));

            // One made in the tracker: as near as it comes
            var plain = new TrackerInstrument { Name = "Plain", Wave = "Triangle", Decay = 300, Sustain = 0, Table = ["+12", "+11.5", "+11"] };
            var near = SoundEffects.Of(plain);
            Assert.Equal("Triangle", near.Wave);
            Assert.Equal(12, near.Pitch);
            Assert.Equal(-0.5, near.Slide);
            Assert.Equal(300, near.Length);
        }
        finally { File.Delete(path); }
    }

    // The frequency at a time in the sound, from its zero crossings (rising) over 10 ms
    private static double HzAt(float[] left, int rate, double ms)
    {
        var from = (int)(ms / 1000 * rate);
        var to = Math.Min(left.Length - 1, from + rate / 100);
        var ups = 0;
        for (var i = from + 1; i <= to; i++) if (left[i - 1] < 0 && left[i] >= 0) ups++;
        return ups * 100.0;
    }

    private static (float[] Left, int Rate) Play(SoundEffect e)
    {
        var bank = Bank(("Test", e));
        bank.Patterns[0][0, 0] = new TrackerCell(SoundEffect.Note, 1, '\0', 0);
        using var engine = new TrackerEngine(realtime: false);
        var stereo = engine.Render(bank, null, tail: 0.3, most: 4);
        var left = Enumerable.Range(0, stereo.Length / 2).Select(i => stereo[i * 2]).ToArray();
        var start = Array.FindIndex(left, x => Math.Abs(x) > 1e-4);
        Assert.True(start >= 0, "silent");
        return (left[start..], engine.SampleRate);
    }

    [Fact]
    public void A_laser_falls_and_a_coin_jumps_up_as_the_ROM_plays_them()
    {
        var laser = new SoundEffect { Wave = "Square", Pitch = 24, Slide = -1, Length = 300, Release = 20, Volume = 0.5 };
        var (left, rate) = Play(laser);
        var early = HzAt(left, rate, 10);
        var later = HzAt(left, rate, 200);
        Assert.InRange(early, 800, 1200);                                   // C-6 (1047 Hz), as it starts …
        Assert.InRange(later, 500, 700);                                    // … ten semitones lower 200 ms on (588 Hz)

        var coin = new SoundEffect { Wave = "Square", Pitch = 12, Jump = 12, JumpAfter = 80, Length = 300, Volume = 0.5 };
        (left, rate) = Play(coin);
        var first = HzAt(left, rate, 20);
        var second = HzAt(left, rate, 150);
        Assert.InRange(first, 450, 600);                                    // C-5 (523 Hz) …
        Assert.InRange(second, 950, 1150);                                  // … then C-6

        var peak = left.Max(Math.Abs);
        Assert.True(peak > 0.05f, $"peak {peak}");
        var tail = left[(int)(0.5 * rate)..];                               // gone after its length and release
        Assert.True(tail.Length == 0 || tail.Max(Math.Abs) < peak * 0.05f, $"still {tail.Max(Math.Abs)} of {peak}");
    }

    [Fact]
    public void Basic_plays_a_bank_of_them_with_TRACK_SFX()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-sfxbank").FullName;
        try
        {
            Bank(("Coin", SoundEffect.Make("Coin", new Random(3))), ("Laser", SoundEffect.Make("Laser", new Random(4)))).Save(Path.Combine(dir, "sfx.amostrk"));
            File.WriteAllText(Path.Combine(dir, "test.bas"), """
                TRACK SFX LOAD "sfx.amostrk"
                TRACK SFX "Coin", "C-4"
                WAIT 10
                TRACK SFX "Laser", "C-4"
                DO : WAIT VBL : LOOP
                """);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            var peak = 0f;
            for (var i = 0; i < 40; i++)
            {
                m.RunFrame();
                peak = Math.Max(peak, m.Audio.FrameSamples.ToArray().Max(Math.Abs));
            }
            var recorded = Enumerable.Range(24, 8).Count(v => m.Audio.Read((uint)v * Audio.VoiceStride + Audio.VSampleLength, 4) > 0);
            Assert.True(recorded >= 2, $"{recorded} recorded");                 // each made a recording …
            Assert.True(peak > 0.03f, $"peak {peak}");                          // … and was heard
        }
        finally { Directory.Delete(dir, true); }
    }
}
