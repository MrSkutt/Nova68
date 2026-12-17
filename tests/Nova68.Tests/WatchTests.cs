using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The debugger's watch: the machine stops after the CPU's first write into memory watched.</summary>
[Collection(nameof(CpuCollection))]
public class WatchTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(dir!.FullName, "sdk"))) dir = dir.Parent;
        return dir.FullName;
    }

    [Fact]
    public void A_write_into_watched_memory_stops_the_machine_after_the_instruction_that_wrote()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleText("""
                    include "nova68.i"
                    text
            start:  lea     buf,a0
                    moveq   #15,d0
            .fill:  move.l  #$11223344,(a0)+
                    dbf     d0,.fill
                    move.b  #7,buf+3
            .wait:  rom     ROM_WAITVBL
                    bra.s   .wait
                    bss
            buf:    ds.l    16
            after:  ds.l    1
            """, "watch.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-watch").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "watch.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "watch.n68";
            const uint Base = 0x100000;
            var buf = Base + (uint)program.Symbols["buf"];
            bool Ours(WatchHit w) => w.Pc - Base < (uint)program.TextSize;
            // The next write there, the program's own or any (the ROM clears the bss as it loads it: seen too)
            WatchHit? Next(bool ours)
            {
                for (var i = 0; i < 600; i++)
                {
                    if (!m.Run()) continue;
                    var w = m.LastWatch;
                    m.LastWatch = null;
                    if (w is { } hit && (!ours || Ours(hit))) return hit;
                }
                return null;
            }

            m.Cpu.Watch(buf + 20, buf + 24);                                   // the sixth long of the buffer
            m.Reset();
            var rom = Next(ours: false)!.Value;
            Assert.Equal(0u, rom.Value);                                       // (the ROM's: the bss cleared)
            Assert.False(Ours(rom));
            var hit = Next(ours: true)!.Value;
            Assert.Equal(buf + 20, hit.Address);
            Assert.Equal(4, hit.Size);
            Assert.Equal(0x11223344u, hit.Value);
            Assert.Equal(Base + (uint)program.Symbols["start.fill"], hit.Pc);   // the move that wrote it …
            Assert.Equal(buf + 24, m.Cpu[CpuRegister.A0]);                     // … run (its (a0)+ too), no more
            Assert.Equal(0u, m.Bus.Read32(buf + 24));
            Assert.Equal(10u, m.Cpu[CpuRegister.D0] & 0xFFFF);                 // (the loop's sixth round)

            m.Cpu.Watch(buf, buf + 4);                                         // the byte written later
            var later = Next(ours: true)!.Value;
            Assert.Equal((buf + 3, 1, 7u), (later.Address, later.Size, later.Value));

            m.Cpu.Watch(0, 0);                                                 // none: it runs on
            for (var i = 0; i < 10; i++) Assert.False(m.Run());
        }
        finally { Directory.Delete(dir, true); }
    }
}
