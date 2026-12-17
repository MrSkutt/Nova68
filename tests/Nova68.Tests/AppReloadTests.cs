using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>An app opened again as NovaOS runs (HOST_APPRELOAD, the editor's F5 on an app): told it
/// makes way, what it keeps given to the new build, which opens where the window was.</summary>
[Collection(nameof(CpuCollection))]
public class AppReloadTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    // An app of a version: EV_LEAVE writes "kept by N" in what it keeps; EV_OPEN notes its D1
    private static string App(int version) => $$"""
                include "nova68.i"
                text
                dc.l    "NAPP"
                dc.l    event
                dc.w    200,90
                dc.l    title
                dc.l    0,0,0,0
                dc.l    keep
                dc.l    APPF_SIZE
        event:  cmp.l   #EV_OPEN,d0
                bne.s   .notopen
                move.l  d1,opened
                addq.w  #1,opens
                bra.s   .none
        .notopen:
                cmp.l   #EV_LEAVE,d0
                bne.s   .none
                lea     said,a0
                lea     keep,a1
        .copy:  move.b  (a0)+,(a1)+
                bne.s   .copy
        .none:  moveq   #0,d0
                rts
                data
        version: dc.w   {{version}}
        title:  dc.b    "Reloaded",0
        said:   dc.b    "kept by {{version}}",0
                bss
        opened: ds.l    1
        opens:  ds.w    1
        keep:   ds.b    APP_KEEPSIZE
        """;

    [Fact]
    public void An_app_is_opened_again_rebuilt_where_it_was_with_what_it_kept()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-reload-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        Directory.CreateDirectory(Path.Combine(dir, "work"));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        AssemblyResult Build(int version)
        {
            var r = M68kAssembler.AssembleText(App(version), Path.Combine(dir, "work", "reload.s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "work", "reload.app"), r.Output);
            return r;
        }
        try
        {
            var one = Build(1);
            using var m = new Machine();
            var loaded = new List<uint>();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "work/reload.app";
            m.Host.AppLoaded += (_, at) => loaded.Add(at);
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            Assert.Single(loaded);
            int Word(AssemblyResult r, string name) => (short)m.Bus.Read16(loaded[^1] + (uint)r.Symbols[name]);
            Assert.Equal(1, Word(one, "version"));
            Assert.Equal(0, (int)m.Bus.Read32(loaded[^1] + (uint)one.Symbols["opened"]));     // first: D1 = 0
            var where = NovaOSTests.FrontOrigin(m);

            var two = Build(2);                                                                 // rebuilt, asked for again
            m.Host.AppToReload = "/work/reload.app";
            Frames(30);
            Assert.Null(m.Host.AppToReload);                                                    // (asked once)
            Assert.Equal(2, loaded.Count);
            Assert.Equal(2, Word(two, "version"));                                              // the new build …
            Assert.Equal(1, (int)m.Bus.Read32(loaded[^1] + (uint)two.Symbols["opened"]));     // … opened as NovaOS
            var kept = Enumerable.Range(0, 9).Select(i => (byte)m.Bus.Read8(loaded[^1] + (uint)two.Symbols["keep"] + (uint)i)).ToArray();
            Assert.Equal("kept by 1", Encoding.ASCII.GetString(kept));                          //    starting again: what it kept
            Assert.Equal(where, NovaOSTests.FrontOrigin(m));                                    // where it was
            Assert.Equal(1, Word(two, "opens"));

            m.Host.AppToReload = "/work/reload.app";                                            // again: still one window
            Frames(30);
            Assert.Equal(3, loaded.Count);
            Assert.Equal(where, NovaOSTests.FrontOrigin(m));
            Assert.Equal("kept by 2", Encoding.ASCII.GetString(Enumerable.Range(0, 9).Select(i => (byte)m.Bus.Read8(loaded[^1] + (uint)two.Symbols["keep"] + (uint)i)).ToArray()));
        }
        finally { Directory.Delete(dir, true); }
    }
}
