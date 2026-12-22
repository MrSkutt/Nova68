using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Echo Valley (HD/examples/asm/echovalley): the ground flown over drawn point by point each frame, sixty a second,
/// the cave whose gates are the shape of what is heard, the city whose windows the notes light, the metal over the sea, and the picture led by the song.</summary>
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

            var start = 0; for (; Drawn() == 0 && start < 300; start++) Frames(1);
            Assert.True(start < 90, $"first picture after {start} frames");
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

            Assert.Equal(0, W("mood"));                              // night at S02
            Until(() => W("mood_to") == 256, 2500);
            Frames(140);
            Assert.Equal(256, W("mood"));

            // Space or a mouse button: on to the next part, one each time however long it is held; the picture out of the dark
            void Press(Action down, Action up, int scene, int mood)
            {
                down();
                Frames(8);
                Assert.Equal((scene, mood), (W("scene"), W("mood")));
                Assert.InRange(W("veil"), 150, 250);
                Frames(60);
                Assert.Equal(scene, W("scene"));
                Assert.Equal(0, W("veil"));
                up();
                Frames(3);
            }
            void Space(int scene, int mood) => Press(() => m.Input.KeyDown(0x2C), () => m.Input.KeyUp(0x2C), scene, mood);
            void Click(int scene, int mood) => Press(() => m.Input.MouseButton(0, true), () => m.Input.MouseButton(0, false), scene, mood);
            byte[] Shown(int line, int lines) => m.Bus.Ram.AsSpan((int)m.Bus.Read32(0xFF010004) + line * 320, lines * 320).ToArray();

            Click(1, 0);                                             // the cave: rock everywhere, and the lights of its gates
            f = Drawn();
            var lights = 0;
            for (var i = 0; i < 40; i++)
            {
                Frames(15);
                var cave = Shown(0, 180);
                Assert.DoesNotContain((byte)0, cave);
                Assert.True(cave.Distinct().Count() > 40, $"{cave.Distinct().Count()} colours in the cave");
                if (cave.Any(c => (c - 1) % 30 >= 26)) lights++;
            }
            Assert.InRange(Drawn() - f, 599, 601);
            Assert.True(lights > 35, $"gates in {lights} pictures of 40");
            for (var gate = 0; gate < 4; gate++)                     // … whose holes have the shape of what is heard, the same both ways from the top
            {
                var hole = m.Bus.Ram.AsSpan((int)At("shapes") + gate * 160, 160).ToArray();
                Assert.True(hole.Max() - hole.Min() > 1 && hole.Max() <= 48, $"gate {gate}: {hole.Min()}–{hole.Max()}");
                for (var i = 0; i < 80; i++) Assert.Equal(hole[(120 + i) % 160], hole[119 - i]);
            }

            Space(2, 0);                                             // the city: dark but for its shops, and a note lights a group of windows
            int Lit() => Enumerable.Range(0, 16).Count(i => W("windows", (uint)i) > 0);
            var few = Lit();
            Assert.InRange(few, 1, 3);
            Assert.Contains((byte)0, Shown(0, 60));                  // (the sky, over the houses)
            Assert.DoesNotContain((byte)0, Shown(110, 70));
            Assert.Contains(Shown(60, 60), c => (c - 1) % 30 is 4 or 5);
            f = Drawn();
            Frames(360);
            Assert.InRange(Lit(), few + 4, 12);
            Frames(360);
            Assert.Equal(16, Lit());
            Assert.Equal(0, W("sky_down"));                          // down in the street, and then up over the roofs
            Frames(760);
            Assert.InRange(W("sky_down"), 30, 40);
            Assert.True(W("city_h") > 2 * 256);
            Assert.Equal(256, W("mood_to"));                         // dawn (S06)
            Assert.InRange(Drawn() - f, 1479, 1481);

            Click(3, 0);                                             // the sea: drops of metal over it, mirrored in it, and the end's texts
            f = Drawn();
            int swells = 0, texts = 0;
            for (var i = 0; i < 90; i++)
            {
                Frames(15);
                var over = Shown(0, 128);
                Assert.True(over.Where(c => c is > 0 and <= 96).Distinct().Count() > 25, "metal over the sea");
                Assert.DoesNotContain(over, c => c is > 96 and <= 240);
                var water = Shown(128, 52);
                Assert.Contains(water, c => c is > 96 and <= 192);
                Assert.DoesNotContain(water, c => c is > 0 and <= 96 or > 240);
                if (Enumerable.Range(0, 6).Any(d => W("swell", (uint)d) > 0)) swells++;
                if (W("card_light") == 255) texts++;
            }
            Assert.InRange(Drawn() - f, 1349, 1351);
            Assert.InRange(swells, 10, 90);
            Assert.InRange(texts, 40, 80);
            Assert.Equal(4, W("card_to"));
            Assert.Equal(256, W("mood_to"));                         // night (S08), and the sun goes down
            Assert.InRange(W("sun_y"), 100, 115);
            Frames(700);
            Assert.True(W("sun_y") >= 128);
            Assert.DoesNotContain((byte)241, Shown(0, 180));

            Click(0, 0);                                             // and from the last to the first, and to the night
            Space(0, 256);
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
