using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>The dots demo (HD/examples/asm/dots): its counter is what is on the screen, and no frame is missed.</summary>
[Collection(nameof(CpuCollection))]
public class DotsTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static readonly string Folder = Path.Combine(Root(), "HD", "examples", "asm", "dots");

    private static AssemblyResult Build()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleFile(Path.Combine(Folder, "dots.s"), options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        return program;
    }

    [Theory]
    [InlineData(0, 170_000)]        // each adds to those under it: the bytes of the screen add up to the counter
    [InlineData(1, 170_000)]
    [InlineData(2, 300_000)]        // these do not add, so only the places can be seen
    [InlineData(3, 58_000)]         // each with a place in space of its own
    public void So_many_dots_are_drawn_anew_every_frame(int scene, int least)
    {
        var program = Build();
        var dir = Directory.CreateTempSubdirectory("nova68-dots").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "dots.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "dots.n68";
            m.Reset();
            uint At(string label) => 0x0010_0000 + (uint)program.Symbols[label];
            uint Long(string label) => m.Bus.Read32(At(label));
            int Word(string label) => m.Bus.Read16(At(label));
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            for (var i = 0; i < 600 && Long("last_vbl") == 0; i++) m.RunFrame();
            Frames(10);
            for (var i = 0; i < scene; i++)
            {
                m.Input.KeyDown(0x2C); Frames(3);
                m.Input.KeyUp(0x2C); Frames(3);
            }
            Assert.Equal(scene, Word("scene"));
            for (var i = 0; i < 900 && Word("full") == 0; i++) m.RunFrame();
            Assert.Equal(1, Word("full"));
            byte[]? before = null;
            for (var i = 0; i < 20; i++)
            {
                Frames(3);
                var at = m.Bus.Read32(At("screen") + 4);        // the one that was drawn last
                var screen = new byte[640 * 480];
                for (var k = 0; k < screen.Length; k++) screen[k] = m.Bus.Read8(at + (uint)k);
                if (scene != 2) Assert.Equal(Long("dots"), (uint)screen.Sum(v => v));
                if (before != null) Assert.NotEqual(before, screen);
                before = screen;
            }
            Assert.InRange((int)Long("dots"), least, 640 * 480);
            Assert.Equal(0u, Long("missed"));
        }
        finally { Directory.Delete(dir, true); }
    }
}
