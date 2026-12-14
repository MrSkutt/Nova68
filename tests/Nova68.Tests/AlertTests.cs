using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>ROM_ALERT: a message box a program waits on, drawn by the ROM, or by NovaOS for an app.</summary>
[Collection(nameof(CpuCollection))]
public class AlertTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private const string Program = """
                include "nova68.i"
                text
        start:  lea     before(pc),a0
                rom     ROM_PRINT
                lea     message(pc),a0
                lea     buttons(pc),a1
                lea     title(pc),a2
                moveq   #ALERT_WARNING,d1
                rom     ROM_ALERT
                move.l  d0,d1
                rom     ROM_PRINTDEC
        .wait:  rom     ROM_WAITVBL
                bra.s   .wait
                data
        before: dc.b    "Before",10,0
        message:
                dc.b    "Do you want to save the changes you made to this document before you close it? "
                dc.b    "Your changes are lost if you do not.",10,"Its name: notes.txt",0
        buttons:
                dc.b    "Save|Don't Save|Cancel",0
        title:  dc.b    "Save the changes?",0
        """;

    /// <summary>The program run until its alert waits → the machine, and the alert's box (its place, its layout at $50000).</summary>
    private static Machine Start(string dir)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleText(Program, Path.Combine(dir, "alert.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        File.WriteAllBytes(Path.Combine(dir, "alert.n68"), r.Output);
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "alert.n68";
        m.Reset();
        for (var i = 0; i < 20; i++) m.RunFrame();
        return m;
    }

    private static int W(Machine m, int at) => m.Bus.Ram[at] << 8 | m.Bus.Ram[at + 1];

    [Fact]
    public void A_programs_alert_waits_wraps_its_message_and_answers_the_button_or_key()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-alert").FullName;
        try
        {
            var m = Start(dir);
            const int rec = 0x50000;
            var (w, h, icon, count, lines) = (W(m, rec), W(m, rec + 2), W(m, rec + 4), W(m, rec + 6), W(m, rec + 8));
            Assert.Equal((2, 3), (icon, count));
            Assert.InRange(lines, 3, 5);                                        // wrapped, and its own line
            Assert.InRange(w, 300, 520);
            var (x, y) = ((640 - w) / 2, (360 - h) / 2);
            var screen = m.Bus.Ram.AsSpan(0x10000);
            Assert.Equal(15, screen[(y + h / 2) * 640 + x + w - 4]);            // its face: white, in the ROM's palette
            var row = Array.FindIndex(TextScreen.Read(m), l => l.Contains("Before"));   // (not under it)
            Assert.True(row >= 0);
            Assert.DoesNotContain(TextScreen.Read(m), l => l.Trim() == "3");    // it waits

            m.Input.KeyDown(0x29); m.RunFrame(); m.Input.KeyUp(0x29);         // Esc: the last, Cancel
            for (var i = 0; i < 5; i++) m.RunFrame();
            var text = TextScreen.Read(m);
            Assert.Equal("3", text[row + 1].Trim());
            Assert.Equal(0, screen[(y + h / 2) * 640 + x + w - 4]);             // what was under it, back

            m.Dispose();

            // the default, the rightmost: pressed and let go over it
            using var again = Start(dir);
            int Btn(int i, int f) => W(again, rec + 16 + (i - 1) * 8 + f * 2);
            var (bx, by) = (x + Btn(1, 0) + Btn(1, 2) / 2, y + Btn(1, 1) + Btn(1, 3) / 2);
            Assert.True(Btn(1, 0) > Btn(2, 0), "the default is at the right");
            again.Input.MouseMove(bx, by); again.RunFrame();
            again.Input.MouseButton(0, true); again.RunFrame(); again.RunFrame();
            again.Input.MouseButton(0, false);
            for (var i = 0; i < 5; i++) again.RunFrame();
            Assert.Equal("1", TextScreen.Read(again)[row + 1].Trim());
        }
        finally { Directory.Delete(dir, true); }
    }

    private const string App = """
                include "nova68.i"
                text
                dc.l    "NAPP"
                dc.l    event
                dc.w    240,130
                dc.l    title
                dc.l    0,0,0,0,0,0
        ; pressed: it asks, and keeps the answer where the test reads it
        event:  cmp.l   #EV_PRESS,d0
                bne.s   .none
                lea     message(pc),a0
                lea     buttons(pc),a1
                sub.l   a2,a2
                moveq   #ALERT_QUESTION,d1
                rom     ROM_ALERT
                move.l  d0,$f00.w
        .none:  moveq   #0,d0
                rts
                data
        title:  dc.b    "Asker",0
        message:
                dc.b    "Keep the picture?",0
        buttons:
                dc.b    "Keep|Throw Away",0
        """;

    [Fact]
    public void An_apps_alert_is_a_window_of_NovaOSs_the_app_waiting_for_its_answer()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-ask-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleText(App, Path.Combine(dir, "ask.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        File.WriteAllBytes(Path.Combine(dir, "ask.app"), r.Output);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int key) { m.Input.KeyDown(key); Frames(2); m.Input.KeyUp(key); Frames(2); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(30);
                m.Input.MouseButton(0, true); Frames(3);
                m.Input.MouseButton(0, false); Frames(5);
            }
            uint Answer() => (uint)(m.Bus.Ram[0xF00] << 24 | m.Bus.Ram[0xF01] << 16 | m.Bus.Ram[0xF02] << 8 | m.Bus.Ram[0xF03]);
            Frames(60);
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 }) Key(key);   // the drive's window: system/, ask.app
            Frames(10);
            Click(320, 190);                                            // in its window: it asks
            var (w, h) = (W(m, 0x50000) + 2, W(m, 0x50002) + 22 + 1);   // the alert's window: the box, a title bar
            var (x, y) = ((640 - w) / 2 + 1, (360 - h) / 2 + 22);       // its box on the screen
            Assert.Equal(0u, Answer());                                 // waiting
            Key(0x29);                                                  // Esc: the last, Throw Away
            Frames(5);
            Assert.Equal(2u, Answer());

            Click(320, 190);                                            // asked again; the default clicked
            int Btn(int f) => W(m, 0x50000 + 16 + f * 2);
            Click(x + Btn(0) + Btn(2) / 2, y + Btn(1) + Btn(3) / 2);
            Assert.Equal(1u, Answer());
        }
        finally { Directory.Delete(dir, true); }
    }
}
