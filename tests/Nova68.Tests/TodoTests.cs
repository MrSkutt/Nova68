using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class TodoTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    [Fact]
    public void Its_field_is_edited_where_the_cursor_is_and_Cmd_V_pastes_the_clipboard_there()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "todo.app"), Path.Combine(dir, "system", "apps", "todo.app"));
        var list = Path.Combine(dir, "system", "To Do.todo");
        File.WriteAllText(list, "# Today\n");
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/todo.app";
            m.Host.Clipboard = System.Text.Encoding.UTF8.GetBytes("the address\nand more");
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            void Key(int code, int mod = 0)
            {
                if (mod != 0) m.Input.KeyDown(mod);
                m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4);
                if (mod != 0) m.Input.KeyUp(mod);
                Frames(2);
            }
            const int Left = 0x50, End = 0x4D, Backspace = 0x2A, Delete = 0x4C, Cmd = 0xE3, V = 0x19;
            m.Input.Text("Pay bils"); Frames(4);
            Key(Left); Key(Left);                               // back two letters: "Pay bi|ls"
            m.Input.Text("l"); Frames(4);                       // "Pay bil|ls"
            Key(Left); Key(Left); Key(Left);                    // "Pay |bills"
            Key(Backspace); Key(Delete);                        // "Pay|ills": the space before, the b after
            m.Input.Text(" b"); Frames(4);                      // "Pay b|ills"
            Key(End);
            m.Input.Text(": "); Frames(4);
            Key(V, Cmd);                                        // Cmd+V (a key, as the window gives it): its first line
            var (top, left) = NovaOSTests.FrontOrigin(m);       // a press before its first letter: the cursor there
            m.Input.MouseMove(left + 8 + 2, top + 7 + 11); Frames(20);
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6);
            m.Input.Text("To "); Frames(4);
            Key(0x28);
            Assert.Equal("# Today\n- [ ] To Pay bills: the address\n", File.ReadAllText(list));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_list_keeps_every_line_as_it_is_but_the_one_changed()
    {
        // Lines were cut at 240 bytes, those after the 400th were gone, and so were the spaces and the empty lines
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "todo.app"), Path.Combine(dir, "system", "apps", "todo.app"));
        var list = Path.Combine(dir, "system", "To Do.todo");
        var longText = new string('x', 239) + string.Concat(Enumerable.Repeat("åäö ", 30)) + "och MAP LOAD";   // (byte 240 inside the å)
        var rest = $"- [x] {longText}\n\n\n  - [ ] under it\n* [X] star\n- no box\n  a note, moved in\n## Later\n- [ ] after\n"
            + string.Concat(Enumerable.Range(0, 900).Select(i => $"- [ ] task {i}\n")) + "\n\n";
        File.WriteAllText(list, $"\n# NovaOS och appar\n- [ ] short\n{rest}");
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/todo.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            var (top, left) = NovaOSTests.FrontOrigin(m);
            m.Input.MouseMove(left + 19, top + 36 + 2 + 18 + 9); Frames(20);     // short's box: ticked, saved
            m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
            var saved = File.ReadAllBytes(list);
            var text = new System.Text.UTF8Encoding(false, throwOnInvalidBytes: true).GetString(saved);   // (no half letters)
            Assert.Equal($"# NovaOS och appar\n- [x] short\n{rest}", text);

            // one without a box, ticked: given one; the long one edited in the field, whole
            void Click(int row, int x) { m.Input.MouseMove(left + x, top + 36 + 2 + row * 18 + 9); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            Click(5, 19);
            rest = rest.Replace("- no box", "- [x] no box");
            Assert.Equal($"# NovaOS och appar\n- [x] short\n{rest}", File.ReadAllText(list));
            Click(2, 100);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(6);
            m.Input.Text("!"); Frames(4);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(10);
            rest = rest.Replace("MAP LOAD", "MAP LOAD!");
            Assert.Equal($"# NovaOS och appar\n- [x] short\n{rest}", File.ReadAllText(list));

            // CR LF stays CR LF
            File.WriteAllText(list, "# A\r\n- [ ] b\r\n");
            Frames(70);
            Click(1, 19);
            Assert.Equal("# A\r\n- [x] b\r\n", File.ReadAllText(list));

            // too long to be read whole: shown, never written
            var huge = string.Concat(Enumerable.Range(0, 9000).Select(i => $"- [ ] task {i}\n"));
            File.WriteAllText(list, huge);
            Frames(90);
            Click(1, 19);
            Assert.Equal(huge, File.ReadAllText(list));

            // it cannot be saved: said, kept, and saved when it can be
            if (OperatingSystem.IsWindows()) return;
            File.WriteAllText(list, "- [ ] a\n- [ ] b\n");
            Frames(90);
            File.SetUnixFileMode(list, UnixFileMode.UserRead);
            Click(0, 19);
            Assert.Equal("- [ ] a\n- [ ] b\n", File.ReadAllText(list));
            File.SetUnixFileMode(list, UnixFileMode.UserRead | UnixFileMode.UserWrite);
            Frames(130);
            Assert.Equal("- [x] a\n- [ ] b\n", File.ReadAllText(list));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void To_Do_reads_its_list_ticks_adds_moves_takes_away_and_clears_what_is_done_saving_each_change()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "todo.app"), Path.Combine(dir, "system", "apps", "todo.app"));
        var list = Path.Combine(dir, "system", "To Do.todo");
        File.WriteAllText(Path.Combine(dir, "To Do.todo"), "# Nova 68\n- [ ] A calendar\n- [x] The browser\n\n# Games\n* [ ] Pulsar\nA note\n");   // (where it was before 0.8: moved into /system)
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/todo.app";
            uint app = 0;
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            void Key(int code, int mod = 0)
            {
                if (mod != 0) m.Input.KeyDown(mod);
                m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4);
                if (mod != 0) m.Input.KeyUp(mod);
                Frames(2);
            }
            void Type(string text) { foreach (var part in text.Chunk(6)) { m.Input.Text(new string(part)); Frames(4); } }
            var (top, left) = NovaOSTests.FrontOrigin(m);
            void ClickRow(int row, int x) { m.Input.MouseMove(left + x, top + 36 + 2 + row * 18 + 9); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            string Saved() => File.ReadAllText(list);

            ClickRow(1, 19);                                    // A calendar's box: ticked, saved as Markdown
            Assert.Equal("# Nova 68\n- [x] A calendar\n- [x] The browser\n\n# Games\n* [ ] Pulsar\nA note\n", Saved());
            ClickRow(4, 100);                                   // Pulsar chosen; a task typed: after it
            Type("Comet Trail");
            Key(0x28);
            Assert.Contains("* [ ] Pulsar\n- [ ] Comet Trail\nA note\n", Saved());
            Type("# Later");                                    // a heading
            Key(0x28);
            Assert.Contains("- [ ] Comet Trail\n\n# Later\nA note\n", Saved());
            Key(0x51, 0xE3);                                    // Cmd+Down: the heading below the note
            Assert.EndsWith("A note\n\n# Later\n", Saved());
            Key(0x2A);                                          // Backspace: it taken away
            Assert.EndsWith("- [ ] Comet Trail\nA note\n", Saved());
            var options = new AssemblerOptions();                // Clear Done (where the window's size puts it): the tasks done gone
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "todo.s"), options).Symbols;
            int w = m.Bus.Read16(app + (uint)sym["win_w"]), h = m.Bus.Read16(app + (uint)sym["win_h"]);
            var all = Saved();
            void Clear() { m.Input.MouseMove(left + w - 8 - 48, top + h - 32 + 5 + 11); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
            Clear();                                            // it asks first; not answered, it is not done
            Assert.Equal(all, Saved());
            Frames(260);
            Clear();
            Assert.Equal(all, Saved());
            Clear();                                            // sure
            Assert.Equal("# Nova 68\n\n# Games\n* [ ] Pulsar\n- [ ] Comet Trail\nA note\n", Saved());

            File.WriteAllText(list, "# Next\n- [ ] Release\n\n# Done today\n- [x] Printer\n");   // written by someone else
            Frames(70);                                         // (in front: seen within a second)
            Assert.Equal(4, m.Bus.Read16(app + (uint)sym["n_items"]));
            m.Bus.Write16(app + (uint)sym["sel"], 0xFFFF);      // none chosen: a new task at the end of the first part
            Type("Calendar");
            Key(0x28);
            Assert.Equal("# Next\n- [ ] Release\n- [ ] Calendar\n\n# Done today\n- [x] Printer\n", Saved());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Hide_Done_hides_those_done_and_Show_Done_shows_them_again_and_the_file_has_them_all()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/todo.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        var list = Path.Combine(dir, "system", "To Do.todo");
        const string text = "# Game\n- [x] a\n- [ ] b\n- [x] c\n- [ ] d\n\n# All done\n- [x] e\n- [x] f\n\n# Empty\n\n# Notes\n- [x] g\na note\n";
        File.WriteAllText(list, text);
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var sym = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "todo.s"), options).Symbols;
        try
        {
            for (var run = 0; run < 2; run++)
            {
                using var m = new Machine();
                m.LoadRom(SystemRom.Load());
                m.Host.Mount(dir);
                m.Host.BootPath = "system/apps/todo.app";
                uint app = 0;
                m.Host.AppLoaded += (_, at) => app = at;
                m.Reset();
                void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
                Frames(90);
                var (top, left) = NovaOSTests.FrontOrigin(m);
                int Word(string name) => (short)m.Bus.Read16(app + (uint)sym[name]);
                int w = Word("win_w"), h = Word("win_h");
                void Click(int x, int y) { m.Input.MouseMove(left + x, top + y); Frames(20); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(6); }
                void Row(int row, int x) => Click(x, 36 + 2 + row * 18 + 9);
                void Hide() => Click(w - 8 - 96 - 6 - 48, h - 32 + 5 + 11);
                void Key(int code, int mod = 0)
                {
                    if (mod != 0) m.Input.KeyDown(mod);
                    m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(4);
                    if (mod != 0) m.Input.KeyUp(mod);
                    Frames(2);
                }
                string Rows() => string.Concat(Enumerable.Range(0, Word("n_rows")).Select(r =>
                {
                    var item = app + (uint)sym["items"] + m.Bus.Read16(app + (uint)sym["rows"] + (uint)r * 2) * 16u;
                    return (char)m.Bus.Read8(m.Bus.Read32(item + 8));
                }));
                if (run == 1)
                {
                    Assert.Equal("Eb", Rows()[..2]);            // still hidden, in a machine started anew
                    break;
                }
                Assert.Equal("GabcdAefENga", Rows());
                Hide();
                Assert.Equal("GbdENa", Rows());                 // ("All done" gone too, its tasks all being so)
                Assert.Equal(text, File.ReadAllText(list));
                Row(2, 19);                                     // d ticked: there a moment, then gone
                Assert.Equal("GbdENa", Rows());
                Assert.Contains("- [x] d\n", File.ReadAllText(list));
                Frames(90);
                Assert.Equal("GbENa", Rows());
                Row(1, 100);                                    // b chosen, and with the arrows past those hidden
                Assert.Equal(2, Word("sel"));
                Key(0x51);
                Assert.Equal(8, Word("sel"));
                Key(0x52);
                Assert.Equal(2, Word("sel"));
                Key(0x51, 0xE3);                                // moved down past "Empty", and what is hidden between
                Assert.Equal("EbNa", Rows());                   // ("Game" gone too: what is left under it is done)
                Assert.EndsWith("# Empty\n- [ ] b\n\n# Notes\n- [x] g\na note\n", File.ReadAllText(list));
                m.Input.Text("h"); Frames(4);                   // one more, after b
                Key(0x28);
                Assert.Contains("- [ ] b\n- [ ] h\n", File.ReadAllText(list));
                Key(0x2A);                                      // and away again: the row after it chosen
                Assert.DoesNotContain("- [ ] h\n", File.ReadAllText(list));
                Assert.Equal('N', Rows()[Array.FindIndex(Enumerable.Range(0, Word("n_rows")).Select(r => (int)m.Bus.Read16(app + (uint)sym["rows"] + (uint)r * 2)).ToArray(), i => i == Word("sel"))]);
                Hide();                                         // Show Done
                Assert.Equal(12, Word("n_rows"));
                Hide();
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void To_Do_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "todo.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "todo.app")), r.Output);
    }
}
