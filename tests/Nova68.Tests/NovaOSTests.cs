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
                Assert.True(m.Input.HidePointer);                           // its own pointer: the computer's hidden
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
                        or.w    #INP_HIDEPOINTER,INP+INP_CTRL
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
                        move.w  INP+INP_CTRL,$200014    ; the input as after reset
                        lea     VID+VID_SPRITE,a0       ; a sprite left on, for the ROM to clear
                        move.w  #SPR_ON,SPR_CTRL(a0)
                        moveq   #7,d1
                        rom     ROM_EXIT
                """);
            using var m = Boot(dir, "shell.n68", frames: 20);
            Assert.Equal(-1, (int)m.Bus.Read32(0x200008));              // not found
            Assert.Equal(0x12345678u, m.Bus.Read32(0x200010));
            Assert.Equal(1, m.Bus.Read16(0x200014));                    // the keyboard pad, the pointer shown
            Assert.Equal(1u, m.Bus.Read32(0x200000));                   // it ended …
            Assert.Equal(7u, m.Bus.Read32(0x200004));                   // … with 7
            Assert.Equal(0u, m.Video.Read(Video.SpriteBase + Video.SCtrl, 2));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void DirInfo_lists_every_file_with_its_size_and_time_and_Time_tells_the_clock()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-dir-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "sub"));
        Directory.CreateDirectory(Path.Combine(dir, "bin"));            // build folders are left out
        File.WriteAllText(Path.Combine(dir, "b.txt"), "hello");
        File.WriteAllBytes(Path.Combine(dir, "a.n68"), new byte[1234]);
        File.WriteAllText(Path.Combine(dir, ".hidden"), "");
        var changed = new DateTime(2026, 12, 10, 14, 32, 0, DateTimeKind.Local);
        File.SetLastWriteTime(Path.Combine(dir, "b.txt"), changed);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            (int Size, uint Time, string Name)? Entry(int i)
            {
                m.Bus.Ram[0x200000] = 0;                                    // the folder: the top
                m.Bus.Write32(0xFF05_0004, 0x200000);
                m.Bus.Write32(0xFF05_0008, (uint)i);
                m.Bus.Write32(0xFF05_000C, 0x200100);
                m.Bus.Write32(0xFF05_0000, 9);
                if ((int)m.Bus.Read32(0xFF05_0010) <= 0) return null;
                var name = System.Text.Encoding.UTF8.GetString(m.Bus.Ram, 0x200108, 56).Split('\0')[0];
                return ((int)m.Bus.Read32(0x200100), m.Bus.Read32(0x200104), name);
            }
            Assert.Equal("sub/", Entry(0)!.Value.Name);
            Assert.Equal(-1, Entry(0)!.Value.Size);
            Assert.Equal(("a.n68", 1234), (Entry(1)!.Value.Name, Entry(1)!.Value.Size));
            Assert.Equal("b.txt", Entry(2)!.Value.Name);
            Assert.Equal((uint)(changed - DateTime.UnixEpoch).TotalSeconds, Entry(2)!.Value.Time);   // the wall clock's time
            Assert.Null(Entry(3));

            m.Bus.Write32(0xFF05_0004, 0x200200);
            m.Bus.Write32(0xFF05_0000, 10);
            var now = DateTime.Now;
            var time = m.Bus.Read32(0xFF05_0010);
            Assert.InRange((int)(time >> 16), 0, 23);
            Assert.Equal(now.Year, m.Bus.Read16(0x200200));
            Assert.Equal(now.Month, m.Bus.Read8(0x200202));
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
