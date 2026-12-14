using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>ROM_MEMALLOC and ROM_MEMFREE: a program's blocks from the ROM, an app's from NovaOS's pool.</summary>
[Collection(nameof(CpuCollection))]
public class MemoryTests
{
    private const uint Out = 0x48800;                       // (RAM the ROM does not use: where the answers go)

    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static byte[] Assemble(string source, string dir)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleText(source, Path.Combine(dir, "x.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Output;
    }

    private const string Program = """
                include "nova68.i"
                text
        start:  lea     $48800,a5
                moveq   #3-1,d7                 ; three of 4000 bytes: A, B, C
        .three: move.l  #4000,d1
                moveq   #0,d2
                rom     ROM_MEMALLOC
                move.l  d0,(a5)+
                dbf     d7,.three
                move.l  -8(a5),a0               ; B freed …
                rom     ROM_MEMFREE
                move.l  d0,(a5)+
                move.l  #4000,d1                ; … and its room given again
                moveq   #0,d2
                rom     ROM_MEMALLOC
                move.l  d0,(a5)+
                lea     start(pc),a0            ; not a block
                rom     ROM_MEMFREE
                move.l  d0,(a5)+
                moveq   #-1,d1                  ; the most there is
                rom     ROM_MEMALLOC
                move.l  d0,(a5)+
                move.l  #64,d1                  ; filled, freed, given again cleared
                moveq   #0,d2
                rom     ROM_MEMALLOC
                move.l  d0,a0
                moveq   #-1,d1
                move.l  d1,60(a0)
                rom     ROM_MEMFREE
                move.l  #64,d1
                moveq   #MEM_CLEAR,d2
                rom     ROM_MEMALLOC
                move.l  d0,(a5)+
                move.l  d0,a0
                move.l  60(a0),(a5)+
                move.l  #200*1024*1024,d1       ; more than there is
                moveq   #0,d2
                rom     ROM_MEMALLOC
                move.l  d0,(a5)+
        .wait:  rom     ROM_WAITVBL
                bra.s   .wait
        """;

    [Fact]
    public void A_programs_blocks_come_from_the_top_of_its_free_RAM_and_are_given_again_when_freed()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-mem").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "mem.n68"), Assemble(Program, dir));
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "mem.n68";
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            uint L(int n) => m.Bus.Read32(Out + (uint)n * 4);
            const uint Top = 0x0800_0000 - 0x0010_0000;                // under the stack's megabyte
            Assert.Equal(Top - 4000, L(0));                             // (4000: on 16 already)
            Assert.Equal(L(0) - 4000, L(1));
            Assert.Equal(L(1) - 4000, L(2));
            Assert.Equal(0u, L(3));                                     // B freed …
            Assert.Equal(L(1), L(4));                                   // … its room given again
            Assert.Equal(uint.MaxValue, L(5));                          // not a block
            Assert.InRange(L(6), 120u * 1024 * 1024, L(2) - 0x10_0000); // the most: under the three, above the program
            Assert.Equal(0u, L(8));                                     // cleared
            Assert.Equal(0u, L(9));                                     // more than there is
        }
        finally { Directory.Delete(dir, true); }
    }

    private const string App = """
                include "nova68.i"
                text
                dc.l    "NAPP"
                dc.l    event
                dc.w    200,100
                dc.l    title
                dc.l    0,0,0,0,0,0
        ; opened: a megabyte, cleared, and what is left then
        event:  cmp.l   #EV_OPEN,d0
                bne.s   .none
                move.l  #1024*1024,d1
                moveq   #MEM_CLEAR,d2
                rom     ROM_MEMALLOC
                lea     $48800,a1
                move.l  d0,(a1)+
                moveq   #-1,d1
                rom     ROM_MEMALLOC
                move.l  d0,(a1)+
                addq.l  #1,(a1)
        .none:  moveq   #0,d0
                rts
                data
        title:  dc.b    "Taker",0
        """;

    [Fact]
    public void An_apps_blocks_come_from_NovaOSs_pool_and_are_freed_when_its_window_closes()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-take-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.WriteAllBytes(Path.Combine(dir, "take.app"), Assemble(App, dir));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int key) { m.Input.KeyDown(key); Frames(2); m.Input.KeyUp(key); Frames(2); }
            void Open() { foreach (var key in new[] { 0x4F, 0x4F, 0x28 }) Key(key); Frames(10); }   // system/, take.app
            uint L(int n) => m.Bus.Read32(Out + (uint)n * 4);
            Frames(60);
            Open();
            Assert.Equal(1u, L(2));
            var (block, most) = (L(0), L(1));
            Assert.Equal(0u, block % 16);
            Assert.InRange(block, 0x10_0000u, 0x0800_0000u - 0x10_0000 - 1024 * 1024);
            Assert.True(most > 1024 * 1024, "room left");
            // NovaOS's information tells it: the block in its list, the app's window (1) its owner
            byte[] magic = [(byte)'N', (byte)'O', (byte)'S', (byte)'I', 0, 3, 0, 12];
            var info = (uint)Enumerable.Range(0x100000, 0x1000000).First(i => m.Bus.Ram[i] == 'N' && m.Bus.Ram.AsSpan(i, 8).SequenceEqual(magic));
            var list = m.Bus.Read32(info + 164);
            Assert.Equal((1, block, 1024u * 1024), (m.Bus.Read16(info + 168), m.Bus.Read32(list), m.Bus.Read32(list + 4)));
            Assert.Equal(1024u * 1024, m.Bus.Read32(info + 172 + 52 + 48));     // window 1's WI_BLOCKS

            m.Input.KeyDown(0xE3); Frames(1);                                   // Cmd+W: closed, its block freed
            m.Input.KeyDown(0x1A); Frames(2);
            m.Input.KeyUp(0x1A); m.Input.KeyUp(0xE3); Frames(10);
            Assert.Equal(0, m.Bus.Read16(info + 168));                          // none now
            Assert.Equal((0u, 0u), (m.Bus.Read32(info + 172 + 52 + 8), m.Bus.Read32(info + 172 + 52 + 48)));   // its window's room and blocks gone too
            Open();
            Assert.Equal(2u, L(2));
            Assert.Equal((block, most), (L(0), L(1)));                          // the same again: none left behind
        }
        finally { Directory.Delete(dir, true); }
    }
}
