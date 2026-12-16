using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The ROM's text fields as they are typed in (ROM_GUIFIELDKEY, call 60).</summary>
[Collection(nameof(CpuCollection))]
public class FieldKeyTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    // Each key (D1 a character, D2 a key, D3 MOD_…) given to the field "abc" (12 bytes of room, the
    // cursor after its first letter) in turn → after each: D0, and the text
    private static List<(int D0, string Text)> Typed(byte[] clipboard, params (int Char, int Key, int Mods)[] keys)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-field").FullName;
        try
        {
            var steps = string.Join("\n", keys.Select(k => $"        dc.l    {k.Char},{k.Key},{k.Mods}"));
            var source = $$"""
                        include "nova68.i"
                        text
                start:  lea     $410000,a0
                        lea     init(pc),a1
                .cp:    move.b  (a1)+,(a0)+
                        bne.s   .cp
                        lea     $410000,a0
                        moveq   #12,d4
                        moveq   #1,d5
                        lea     steps(pc),a2
                        lea     $420000,a3
                        moveq   #{{keys.Length - 1}},d7
                .step:  move.l  (a2)+,d1
                        move.l  (a2)+,d2
                        move.l  (a2)+,d3
                        rom     ROM_GUIFIELDKEY
                        move.l  d0,(a3)+
                        tst.l   d0
                        bmi.s   .same
                        move.l  d0,d5
                        and.l   #$FFFF,d5
                .same:  move.l  a0,a4
                        moveq   #3,d6
                .text:  move.l  (a4)+,(a3)+
                        dbf     d6,.text
                        dbf     d7,.step
                        moveq   #0,d1
                        rom     ROM_EXIT
                init:   dc.b    "abc",0
                        even
                steps:
                {{steps}}
                """;
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var r = M68kAssembler.AssembleText(source, Path.Combine(dir, "test.s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Host.Clipboard = clipboard;
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            var after = new List<(int, string)>();
            for (var i = 0; i < keys.Length; i++)
            {
                var at = 0x420000 + i * 20;
                var d0 = (int)m.Bus.Read32((uint)at);
                var text = m.Bus.Ram.AsSpan(at + 4, 16).ToArray();
                after.Add((d0, Encoding.UTF8.GetString(text, 0, Math.Max(0, Array.IndexOf(text, (byte)0)))));
            }
            Assert.Equal("bcHelloHell", Encoding.UTF8.GetString(m.Host.Clipboard));     // (Cmd+C, Cmd+X)
            return after;
        }
        finally { Directory.Delete(dir, true); }
    }

    // A press at each x from 0 to 199 on a field at x 20, 120 wide, with the text and the cursor (as
    // GuiField was given it) → the letter each is before (ROM_GUIFIELDHIT, call 61)
    private static int[] Pressed(string text, int cursor)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-field").FullName;
        try
        {
            var bytes = string.Join(",", Encoding.UTF8.GetBytes(text).Select(b => b.ToString()));
            var source = $$"""
                        include "nova68.i"
                        text
                start:  lea     $420000,a1
                        moveq   #0,d2
                .press: lea     txt(pc),a0
                        moveq   #20,d1
                        moveq   #120,d3
                        move.l  #{{cursor.ToString(System.Globalization.CultureInfo.InvariantCulture)}},d5
                        rom     ROM_GUIFIELDHIT
                        move.l  d0,(a1)+
                        addq.l  #1,d2
                        cmp.l   #200,d2
                        bne.s   .press
                        moveq   #0,d1
                        rom     ROM_EXIT
                txt:    dc.b    {{bytes}},0
                        even
                """;
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var r = M68kAssembler.AssembleText(source, Path.Combine(dir, "test.s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            return [.. Enumerable.Range(0, 200).Select(i => (int)m.Bus.Read32((uint)(0x420000 + i * 4)))];
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_press_on_a_field_is_before_the_letter_nearer_it_as_the_field_is_drawn()
    {
        var short_ = Pressed("Hello world", -1);
        Assert.Equal(0, short_[0]);                             // before it: its start
        Assert.Equal(0, short_[24]);                            // on its first letter's left half
        Assert.Equal(11, short_[199]);                          // after it: its end
        for (var x = 1; x < 200; x++) Assert.True(short_[x] >= short_[x - 1], $"at {x}");
        Assert.Equal(12, short_.Distinct().Count());            // every place between its letters, once at least

        var text = string.Concat(Enumerable.Repeat("abcdefghij", 6));   // too long for the field: drawn with its end in sight
        var atEnd = Pressed(text, text.Length);
        var fromStart = Pressed(text, 0);
        Assert.True(atEnd[24] > 20, $"the first letter shown, at its end: {atEnd[24]}");
        Assert.Equal(text.Length, atEnd[199]);
        Assert.Equal(0, fromStart[24]);                         // the cursor at its start: drawn from it
        Assert.True(fromStart[199] < text.Length);
    }

    private const int Changed = 0x10000, Cmd = 8, Ctrl = 2;
    private const int Left = 0x50, Right = 0x4F, Home = 0x4A, End = 0x4D, Backspace = 0x2A, Delete = 0x4C, Return = 0x28;
    private const int V = 0x19, C = 0x06, X = 0x1B;

    [Fact]
    public void Letters_go_in_at_the_cursor_which_moves_and_takes_away_and_the_clipboards_first_line_is_pasted()
    {
        var after = Typed(Encoding.UTF8.GetBytes("Hello\nworld"),
            ('X', 0, 0), (0, Left, 0), (0, Backspace, 0), (0, Backspace, 0), (0, Delete, 0), (0, End, 0),
            ('å', 0, 0), (0, Left, 0), (0, Delete, 0), (0, V, Cmd), (0, V, Cmd), ('Z', 0, 0), (0, C, Cmd),
            (0, Return, 0), (0, X, Cmd), ('v', 0, Cmd), (0, Left, Cmd), (0, Right, 0), (0, Backspace, Cmd),
            ('q', 0, Ctrl), (0, Home, 0), (8, 0, 0));
        Assert.Equal([
            (2 | Changed, "aXbc"),          // in at the cursor
            (1, "aXbc"),                    // Left
            (0 | Changed, "Xbc"),           // Backspace: the one before it
            (0, "Xbc"),                     // (none before it)
            (0 | Changed, "bc"),            // Delete: the one after it
            (2, "bc"),                      // End
            (3 | Changed, "bcå"),           // a letter of two bytes
            (2, "bcå"),
            (2 | Changed, "bc"),            // Delete takes both its bytes
            (7 | Changed, "bcHello"),       // Cmd+V: the clipboard's first line
            (11 | Changed, "bcHelloHell"),  // as much as there is room for (12 bytes, its 0 too)
            (11, "bcHelloHell"),            // full: nothing more goes in
            (11, "bcHelloHell"),            // Cmd+C: it all copied
            (-1, "bcHelloHell"),            // Return: not the field's
            (0 | Changed, ""),              // Cmd+X: cut
            (11 | Changed, "bcHelloHell"),  // Cmd with the letter v, as a host may give it: pasted
            (0, "bcHelloHell"),             // Cmd+Left: to the start
            (1, "bcHelloHell"),
            (0 | Changed, "cHelloHell"),    // Cmd+Backspace: all before it
            (-1, "cHelloHell"),             // Ctrl with a letter: not the field's
            (0, "cHelloHell"),              // Home
            (-1, "cHelloHell"),             // a control character typed (Backspace's): the key does it
        ], after);
    }
}
