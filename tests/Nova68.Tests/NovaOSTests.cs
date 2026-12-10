using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class NovaOSTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static Machine Boot(string drive, string? program = null, int frames = 60, bool shift = false)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(drive);
        m.Host.BootPath = program;
        m.Reset();
        if (shift) m.Input.KeyDown(0xE1);
        for (var i = 0; i < frames; i++) m.RunFrame();
        return m;
    }

    private static uint Pixel(Machine m, int x, int y) => m.Screen[y * m.Video.ScreenWidth + x] & 0xFF_FFFF;

    [Fact]
    public void The_machine_without_a_program_starts_NovaOS_unless_Shift_is_held()
    {
        var examples = Path.Combine(Root(), "examples");
        var cfg = Path.Combine(examples, "system", "novaos.cfg");
        var kept = File.Exists(cfg) ? File.ReadAllBytes(cfg) : null;
        File.Delete(cfg);
        try
        {
            using (var m = Boot(examples))
            {
                Assert.Equal(0xF8F8FBu, Pixel(m, 300, 2));                  // the menu bar
                Assert.NotEqual(0u, m.Video.Read(Video.Copper, 4));         // the desktop's gradient
                Assert.NotEqual(Pixel(m, 600, 40), Pixel(m, 600, 340));     // dark at the top, light below
                Assert.Equal(0xFFFFFFu, Pixel(m, 250, 200));                // the drive's window, white inside
            }
            using (var m = Boot(examples, shift: true))
                Assert.Contains(TextScreen.Read(m), l => l.Contains("The drive: /"));
        }
        finally
        {
            File.Delete(cfg);
            if (kept is not null) File.WriteAllBytes(cfg, kept);
        }
    }

    [Fact]
    public void Run_starts_a_program_instead_and_then_the_caller_again_told_how_it_ended()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-run-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "games"));
        try
        {
            // the shell: started afresh, it runs the game; told how it ended, it keeps that and waits
            Build(Path.Combine(dir, "shell.s"), """
                        include "nova68.i"
                        text
                start:  tst.l   d0
                        bne.s   .back
                        lea     missing(pc),a0          ; not there: Run returns the error
                        rom     ROM_RUN
                        move.l  d0,$200008
                        lea     game(pc),a0
                        rom     ROM_RUN
                        bra.s   *
                .back:  move.l  d0,$200000
                        move.l  d1,$200004
                .wait:  rom     ROM_WAITVBL
                        bra.s   .wait
                missing:
                        dc.b    "/games/missing.n68",0
                game:   dc.b    "games/quit.n68",0
                """);
            Build(Path.Combine(dir, "games", "quit.s"), """
                        include "nova68.i"
                        text
                start:  move.l  #$12345678,$200010      ; it ran
                        lea     VID+VID_SPRITE,a0       ; a sprite left on, for the ROM to clear
                        move.w  #SPR_ON,SPR_CTRL(a0)
                        moveq   #7,d1
                        rom     ROM_EXIT
                """);
            using var m = Boot(dir, "shell.n68", frames: 20);
            Assert.Equal(-1, (int)m.Bus.Read32(0x200008));              // not found
            Assert.Equal(0x12345678u, m.Bus.Read32(0x200010));
            Assert.Equal(1u, m.Bus.Read32(0x200000));                   // it ended …
            Assert.Equal(7u, m.Bus.Read32(0x200004));                   // … with 7
            Assert.Equal(0u, m.Video.Read(Video.SpriteBase + Video.SCtrl, 2));
        }
        finally { Directory.Delete(dir, true); }
    }

    private static void Build(string source, string text)
    {
        File.WriteAllText(source, text);
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleFile(source, options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        File.WriteAllBytes(Path.ChangeExtension(source, ".n68"), r.Output);
    }

    [Fact]
    public void NovaOS_is_byte_for_byte_the_program_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "examples", "system");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "novaos.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "novaos.n68")), r.Output);
    }
}
