using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>NovaOS gives an app EV_OPEN before anything else: it draws only once it has been opened
/// (its window was drawn first, its memory not yet shared out, and an app had to guard against it).</summary>
[Collection(nameof(CpuCollection))]
public class AppEventOrderTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    [Fact]
    public void An_app_is_opened_before_it_is_drawn()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-order-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.WriteAllText(Path.Combine(dir, "order.s"), """
                    include "nova68.i"
                    text
                    dc.l    "NAPP"
                    dc.l    event
                    dc.w    160,80
                    dc.l    title
                    dc.l    0,0,0,0,0,0
            ; the first eight events, in the order they came
            event:  cmp.w   #8,n
                    bhs.s   .done
                    lea     seen,a0
                    move.w  n,d1
                    move.b  d0,(a0,d1.w)
                    addq.w  #1,n
            .done:  moveq   #0,d0
                    rts
                    data
            title:  dc.b    "Order",0
                    bss
            n:      ds.w    1
            seen:   ds.b    8
            """);
        try
        {
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var built = M68kAssembler.AssembleFile(Path.Combine(dir, "order.s"), options);
            Assert.True(built.Success, string.Join("\n", built.Errors));
            File.WriteAllBytes(Path.Combine(dir, "system", "apps", "order.app"), built.Output);

            using var m = new Machine();
            uint app = 0;
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/order.app";
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            for (var i = 0; i < 90; i++) m.RunFrame();
            Assert.NotEqual(0u, app);
            var seen = Enumerable.Range(0, 8).Select(i => (int)m.Bus.Read8(app + (uint)built.Symbols["seen"] + (uint)i)).ToArray();
            Assert.Equal(0, seen[0]);                                   // EV_OPEN first …
            Assert.Contains(1, seen);                                   // … then EV_DRAW
        }
        finally { Directory.Delete(dir, true); }
    }
}
