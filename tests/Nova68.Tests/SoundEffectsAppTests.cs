using System.Text;
using Nova68.Core;
using Nova68.Editor.Music;
using EditorSong = Nova68.Editor.Music.TrackerSong;
using EditorInstrument = Nova68.Editor.Music.TrackerInstrument;
using SoundEffect = Nova68.Music.SoundEffect;

namespace Nova68.Tests;

/// <summary>NovaOS's sound effect workshop (HD/system/apps/sfx.s): a bank the editor's workshop made opened, its
/// effects made of a kind, slid, undone, added, copied, deleted, renamed, heard and saved, read again by the editor.</summary>
[Collection(nameof(CpuCollection))]
public class SoundEffectsAppTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new Nova68.Assembler.AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "sfx.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Symbols;
    });

    // The app's layout, as sfx.s has it
    private const int AreaX = 136, KindStep = 60, LabelW = 76, ColW = 240, SliderW = 84, SlY = 66, SlStep = 19;
    private const int BtnY = 242, NewX = AreaX + 64 + 6, CopyX = NewX + 52 + 6, DelX = CopyX + 52 + 6, FieldX = DelX + 60 + 14 + 40;

    [Fact]
    public void Its_tables_are_the_editors_workshops()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "sfx.app"), Path.Combine(dir, "system", "apps", "sfx.app"));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.Host.Tracks = new Nova68.Music.TrackFiles();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/sfx.app";
            m.Reset();
            for (var i = 0; i < 90; i++) m.RunFrame();
            var sym = Symbols.Value;
            uint At(string n) => app + (uint)sym[n];
            string Text(uint at) { var e = at; while (m.Bus.Read8(e) != 0) e++; return Encoding.UTF8.GetString(m.Bus.Ram, (int)at, (int)(e - at)); }
            for (var i = 0; i < SoundEffect.Ranges.Length; i++)
            {
                var (_, label, min, max, _) = SoundEffect.Ranges[i];
                Assert.Equal((int)Math.Round(min * 1000), (int)m.Bus.Read32(At("ranges") + (uint)(i * 8)));
                Assert.Equal((int)Math.Round(max * 1000), (int)m.Bus.Read32(At("ranges") + (uint)(i * 8 + 4)));
                Assert.Equal(label, Text(m.Bus.Read32(At("labels") + (uint)(i * 4))));
            }
            Assert.Equal(SoundEffect.Kinds, Enumerable.Range(0, 8).Select(i => Text(m.Bus.Read32(At("kind_names") + (uint)(i * 4)))));
            var waves = new List<string>();
            for (var at = At("wave_labels"); m.Bus.Read8(at) != 0; at += (uint)Encoding.UTF8.GetByteCount(waves[^1]) + 1) waves.Add(Text(at));
            Assert.Equal(SoundEffect.Waves, waves);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_chosen_effects_curve_is_under_the_list_as_the_editors_workshop_draws_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "sfx.app"), Path.Combine(dir, "system", "apps", "sfx.app"));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.Host.Tracks = new Nova68.Music.TrackFiles();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/sfx.app";
            m.Reset();
            for (var i = 0; i < 90; i++) m.RunFrame();
            uint At(string n) => app + (uint)Symbols.Value[n];
            var block = m.Bus.Ram.AsSpan((int)m.Bus.Read32(At("bank")) + 32, 128).ToArray();    // the coin, chosen
            const int W = 122, H = 70;
            var expected = new byte[W * H];
            Nova68.Music.SoundBanks.Curve(block, expected, W, H, 2 | 10 << 8 | 9 << 16 | 8 << 24);
            Assert.Equal(expected, m.Bus.Ram.AsSpan((int)At("curve_px"), W * H).ToArray());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_bank_is_opened_changed_heard_and_saved_as_the_editor_reads_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "sfx.app"), Path.Combine(dir, "system", "apps", "sfx.app"));
        var made = new EditorSong { Title = "Sound effects", Speed = 6, Tempo = 125, Channels = 4 };
        made.Instruments.Add(SoundEffect.Make("Coin", new Random(5)).ToInstrument("Coin"));
        made.Instruments.Add(SoundEffect.Make("Laser", new Random(6)).ToInstrument("Laser"));
        made.Instruments.Add(new EditorInstrument { Name = "Bell", Wave = "Sine", Decay = 700, Sustain = 0, Ring = 1 });
        made.Save(Path.Combine(dir, "sfx.amostrk"));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.Host.Tracks = new Nova68.Music.TrackFiles();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/sfx.app";
            m.Reset();
            var peak = 0f;
            void Frames(int n)
            {
                for (var i = 0; i < n; i++)
                {
                    m.RunFrame();
                    peak = Math.Max(peak, m.Audio.FrameSamples.ToArray().Max(Math.Abs));
                }
            }
            Frames(90);
            uint At(string n) => app + (uint)Symbols.Value[n];
            int Word(string n) => (short)m.Bus.Read16(At(n));
            uint Bank() => m.Bus.Read32(At("bank"));
            int Count() => m.Bus.Read16(Bank() + 6);
            uint Fx(int i) => Bank() + 32 + (uint)(i * 128);
            string Name(int i) => Encoding.UTF8.GetString(m.Bus.Ram, (int)Fx(i) + 76, 32).Split('\0')[0];
            int Number(int i, int p) => (int)m.Bus.Read32(Fx(i) + 4 + (uint)(p * 4));
            void Keys(params int[] keys)
            {
                foreach (var k in keys) { m.Input.KeyDown(k); Frames(2); }
                foreach (var k in keys.Reverse()) m.Input.KeyUp(k);
                Frames(20);
            }
            var (top, left) = NovaOSTests.FrontOrigin(m);
            void Click(int x, int y) { m.Input.MouseMove(left + x, top + y); Frames(10); m.Input.MouseButton(0, true); Frames(3); m.Input.MouseButton(0, false); Frames(20); }

            Assert.Equal((1, "Coin", 0), (Count(), Name(0), Word("chosen")));     // a new bank: a coin
            Keys(0xE3, 0x12);                                                       // Cmd+O, "sfx", Return
            m.Input.Text("sfx"); Frames(10);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(30);
            Assert.Equal((3, "Coin", "Laser", "Bell"), (Count(), Name(0), Name(1), Name(2)));

            peak = 0;
            Click(AreaX + 2 * KindStep + 29, 6 + 11);                             // Explosion: the coin made anew, renamed
            Assert.Equal((5, "Explosion"), (m.Bus.Read16(Fx(0)), Name(0)));
            Frames(30);
            Assert.True(peak > 0.03f, $"not heard: {peak}");

            // Its length's slider (the second column's second) to its end, let go: 2000 ms, heard; Cmd+Z: as it was
            var length = Number(0, 11);
            int sx = AreaX + LabelW + ColW, sy = SlY + SlStep + 7;
            m.Input.MouseMove(left + sx + 20, top + sy); Frames(10);
            m.Input.MouseButton(0, true); Frames(3);
            m.Input.MouseMove(left + sx + SliderW - 5, top + sy); Frames(5);
            m.Input.MouseButton(0, false); Frames(20);
            Assert.Equal(2_000_000, Number(0, 11));
            Assert.Equal(1, Word("modified"));
            Keys(0xE3, 0x1D);
            Assert.Equal(length, Number(0, 11));

            Click(NewX + 20, BtnY + 11);                                           // New: a blip after them
            Assert.Equal((4, "Blip", 3), (Count(), Name(3), Word("chosen")));
            Click(CopyX + 20, BtnY + 11);                                          // Copy: Blip 2, after it
            Assert.Equal((5, "Blip 2", 4), (Count(), Name(4), Word("chosen")));
            Assert.Equal(0, m.Bus.Read16(Fx(4) + 2));                              // (a new one)
            Click(DelX + 20, BtnY + 11);                                           // Delete: gone
            Assert.Equal((4, 3), (Count(), Word("chosen")));

            m.Input.KeyDown(0x52); Frames(2); m.Input.KeyUp(0x52); Frames(10);     // Up, Up, Up: the explosion
            m.Input.KeyDown(0x52); Frames(2); m.Input.KeyUp(0x52); Frames(10);
            m.Input.KeyDown(0x52); Frames(2); m.Input.KeyUp(0x52); Frames(10);
            Assert.Equal(0, Word("chosen"));
            Click(FieldX + 100, BtnY + 11);                                        // its name: Boom
            Assert.Equal(1, Word("field_on"));
            for (var i = 0; i < 12; i++) { m.Input.KeyDown(0x2A); Frames(2); m.Input.KeyUp(0x2A); Frames(2); }
            m.Input.Text("Boom"); Frames(10);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(10);
            Assert.Equal("Boom", Name(0));
            peak = 0;
            m.Input.Text(" "); Frames(30);                                         // Space: heard
            Assert.True(peak > 0.03f, $"not heard: {peak}");

            Keys(0xE3, 0x16);                                                       // Cmd+S
            Frames(30);
            Assert.Equal(0, Word("modified"));
            var saved = EditorSong.Load(Path.Combine(dir, "sfx.amostrk"));
            Assert.Equal(["Boom", "Laser", "Bell", "Blip"], saved.Instruments.Select(i => i.Name));
            Assert.Equal("Noise", SoundEffects.Of(saved.Instruments[0]).Wave);
            Assert.Equal(1, saved.Instruments[2].Ring);                             // (the bell as the file had it)
            Assert.Equal(SoundEffect.Make("Laser", new Random(6)).Pitch, SoundEffects.Of(saved.Instruments[1]).Pitch, 3);
        }
        finally { Directory.Delete(dir, true); }
    }
}
