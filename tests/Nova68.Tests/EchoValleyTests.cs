using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Echo Valley (HD/examples/asm/echovalley): the ground flown over drawn point by point each frame, sixty a second,
/// the cave whose gates are the shape of what is heard, and the picture led by the song.</summary>
[Collection(nameof(CpuCollection))]
public class EchoValleyTests
{
    [Fact]
    public void The_valley_is_flown_sixty_frames_a_second_and_the_song_leads_the_picture()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var source = Path.Combine(root.FullName, "HD", "examples", "asm", "echovalley");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
        var symbols = M68kAssembler.AssembleFile(Path.Combine(source, "echovalley.s"), options).Symbols;
        var dir = Directory.CreateTempSubdirectory("echovalley").FullName;
        try
        {
            File.Copy(Path.Combine(source, "echovalley.n68"), Path.Combine(dir, "echovalley.n68"));
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "echovalley.n68";
            m.Reset();
            uint At(string name) => 0x100000 + (uint)symbols[name];
            int W(string name, uint n = 0) => (short)m.Bus.Read16(At(name) + n * 2);
            int Drawn() => (int)m.Bus.Read32(At("frames"));
            var loudest = 0f;
            void Frames(int n)
            {
                for (var i = 0; i < n; i++)
                {
                    m.RunFrame();
                    foreach (var x in m.Audio.FrameSamples) loudest = Math.Max(loudest, Math.Abs(x));
                }
            }
            void Until(Func<bool> so, int most) { for (var i = 0; i < most && !so(); i++) Frames(1); Assert.True(so()); }

            Until(() => Drawn() > 0, 60);
            Frames(60);
            // the ground: under the horizon there is no sky (colour 0) left, above it there is, and the colours are many
            var shown = (int)m.Bus.Read32(0xFF010004);
            var ground = m.Bus.Ram.AsSpan(shown + 130 * 320, 50 * 320).ToArray();
            Assert.DoesNotContain((byte)0, ground);
            Assert.True(ground.Distinct().Count() > 30, $"{ground.Distinct().Count()} colours");
            Assert.Contains((byte)0, m.Bus.Ram.AsSpan(shown, 10 * 320).ToArray());

            Assert.Equal(0, W("letter_light"));                      // the title: when its marker comes (S10)
            Until(() => W("title_on") == 1, 300);
            Frames(80);
            Assert.Equal(255, W("letter_light"));
            Assert.Equal(0, W("heard_kick"));                        // no drums yet, no waves in the ground
            Assert.Equal(0, W("waves", 1) + W("waves", 3) + W("waves", 5));
            Assert.True(Enumerable.Range(0, 4).Any(i => W("glow", (uint)i) > 100), "the arpeggio lights the villages");

            Until(() => W("heard_kick") == 1, 1000);                 // a stroke of the kick: a wave, going outwards
            var slot = (uint)W("wave_next");
            int out0 = W("waves", slot * 2), high = W("waves", slot * 2 + 1);
            Assert.InRange(high, 150, 180);
            Frames(20);
            Assert.True(W("waves", slot * 2) > out0 + 1000 && W("waves", slot * 2 + 1) < high);
            Until(() => W("heard_snare") == 1, 200);
            Assert.True(W("shake") > 150);

            var f = Drawn();                                         // all of it going at once: no frame lost
            Frames(600);
            Assert.InRange(Drawn() - f, 599, 601);

            Assert.Equal(0, W("mood"));                              // night at S02, day again at S01
            Until(() => W("mood_to") == 256, 2500);
            Frames(140);
            Assert.Equal(256, W("mood"));

            // the cave (S03), out of the dark: rock everywhere, and the lights of its gates
            Until(() => W("veil") == 256, 2500);
            Assert.Equal(0, W("scene"));
            Until(() => W("scene") == 1, 200);
            Frames(90);
            Assert.Equal(0, W("veil") + W("mood"));
            f = Drawn();
            var lights = 0;
            for (var i = 0; i < 40; i++)
            {
                Frames(15);
                var cave = m.Bus.Ram.AsSpan((int)m.Bus.Read32(0xFF010004), 180 * 320).ToArray();
                Assert.DoesNotContain((byte)0, cave);
                Assert.True(cave.Distinct().Count() > 60, $"{cave.Distinct().Count()} colours in the cave");
                if (cave.Any(c => (c - 1) % 30 >= 26)) lights++;
            }
            Assert.InRange(Drawn() - f, 599, 601);
            Assert.True(lights > 35, $"gates in {lights} pictures of 40");
            // … whose holes are what is heard: the same both ways from the top, and not still
            var sound = m.Bus.Ram.AsSpan((int)At("sounds") + (Drawn() - 1 & 63) * 160, 160).ToArray();
            Assert.True(sound.Max() - sound.Min() > 3 && sound.Max() <= 54);
            for (var i = 0; i < 80; i++) Assert.Equal(sound[(120 + i) % 160], sound[119 - i]);

            Until(() => W("mood_to") == 256, 2500);                  // light at its end (S04), and out in the valley, with its sky
            Until(() => W("scene") == 0, 1500);
            Frames(120);
            Assert.Equal(0, W("veil") + W("mood"));
            Assert.Contains((byte)0, m.Bus.Ram.AsSpan((int)m.Bus.Read32(0xFF010004), 10 * 320).ToArray());
            Assert.InRange(loudest, 0.1f, 0.999f);                   // (heard, and not too loud)
            m.Input.KeyDown(0x29);                                   // Esc
            Frames(5);
            m.Input.KeyUp(0x29);
            f = Drawn();
            Frames(20);
            Assert.InRange(Drawn(), 0, f);
        }
        finally { Directory.Delete(dir, true); }
    }
}
