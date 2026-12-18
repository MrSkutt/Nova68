using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>The editor's Go to Definition and Go to Label: where a program's names are made.</summary>
public class NavigationTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const string Asm = """
        include "nova68.i"
        include "sizes.i"

        text
start:  bsr     clear
.loop:  rom     ROM_WAITVBL
        bra.s   .loop

clear:  move.w  #WIDTH-1,d0
.loop:  dbf     d0,.loop
        rts

COUNT   equ     12
fade    macro
        endm
        data
name:   dc.b    "x",0
""";

    [Fact]
    public void An_assembler_texts_labels_locals_constants_and_macros_are_found()
    {
        var symbols = Navigation.Symbols(Asm, basic: false);
        Assert.Equal(
            [("start", "label", 5), (".loop", "local", 6), ("clear", "label", 9), (".loop", "local", 10),
             ("COUNT", "constant", 13), ("fade", "macro", 14), ("name", "label", 17)],
            symbols.Select(s => (s.Name, s.Kind, s.Line)));
    }

    [Fact]
    public void The_name_under_the_caret_keeps_a_local_labels_dot_but_not_a_size()
    {
        var at = Asm.IndexOf("bra.s   .loop", StringComparison.Ordinal);
        Assert.Equal(".loop", Navigation.WordAt(Asm, at + 10, basic: false));
        Assert.Equal("s", Navigation.WordAt(Asm, at + 4, basic: false));      // (bra.s: no label of that name)
        Assert.Equal("clear", Navigation.WordAt(Asm, Asm.IndexOf("bsr     clear", StringComparison.Ordinal) + 9, basic: false));
        Assert.Equal("N%", Navigation.WordAt("PRINT N% + 1", 7, basic: true));
        Assert.Null(Navigation.WordAt("X = 12", 5, basic: true));
    }

    [Fact]
    public void A_local_label_is_the_one_under_the_label_before_it()
    {
        var first = Navigation.Definition(".loop", Asm, basic: false, line: 7, path: null, []);
        var second = Navigation.Definition(".loop", Asm, basic: false, line: 10, path: null, []);
        Assert.Equal(6, first!.Symbol.Line);
        Assert.Equal(10, second!.Symbol.Line);
        Assert.Equal(9, Navigation.Definition("clear", Asm, false, 5, null, [])!.Symbol.Line);
        Assert.Null(Navigation.Definition("nowhere", Asm, false, 5, null, []));
    }

    [Fact]
    public void A_name_from_an_included_file_or_the_SDK_is_found_there()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-nav-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            File.WriteAllText(Path.Combine(dir, "sizes.i"), "; sizes\nWIDTH   equ     320\nHEIGHT  equ     200\n");
            var source = Path.Combine(dir, "game.s");
            var width = Navigation.Definition("WIDTH", Asm, false, 9, source, [Path.Combine(Root(), "sdk")]);
            Assert.Equal(Path.Combine(dir, "sizes.i"), width!.Path);
            Assert.Equal(2, width.Symbol.Line);
            var rom = Navigation.Definition("ROM_WAITVBL", Asm, false, 6, source, [Path.Combine(Root(), "sdk")]);
            Assert.EndsWith("nova68.i", rom!.Path);
            Assert.StartsWith("ROM_WAITVBL", File.ReadAllLines(rom.Path!)[rom.Symbol.Line - 1]);
            var hw = Navigation.Definition("HOST_MAPREAD", Asm, false, 6, source, [Path.Combine(Root(), "sdk")]);
            Assert.EndsWith("hardware.i", hw!.Path);                        // (nova68.i includes it)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_Basic_programs_procs_functions_and_labels_are_found_by_any_case()
    {
        const string basic = """
            APP "x.form"
            Again:
            PROC Hello_Click
              Show
            END PROC
            FUNCTION Twice%(N%)
            END FUNCTION
            PROC Show
            END PROC
            """;
        Assert.Equal([("Again", "label"), ("Hello_Click", "proc"), ("Twice%", "function"), ("Show", "proc")],
            Navigation.Symbols(basic, basic: true).Select(s => (s.Name, s.Kind)));
        Assert.Equal(8, Navigation.Definition("show", basic, true, 4, null, [])!.Symbol.Line);
        Assert.Equal(2, Navigation.Definition("AGAIN", basic, true, 4, null, [])!.Symbol.Line);
    }

    // ── The outline beside the code ──

    private const string Sectioned = """
        ; Game: a program
        ;
        WIDTH   equ     640

        ; ── Starting ──────────────────────
        start:  bsr     clear
        .loop:  bra.s   .loop

        ; ════════════════════════════════
        ; The screen
        ; ════════════════════════════════
        clear:  moveq   #0,d0
        .loop:  dbf     d0,.loop
        .done:  rts
        ; -- not a heading
        ;---------------------------------
        draw:   rts
        """;

    [Fact]
    public void The_outline_has_the_headings_and_the_names_under_them()
    {
        Assert.Equal([("Starting", 5), ("The screen", 10)], Navigation.Headings(Sectioned).Select(h => (h.Name, h.Line)));
        var outline = Navigation.Outline(Sectioned, basic: false, caretLine: 1);
        Assert.Equal(
            [("WIDTH", "constant", 0), ("Starting", "heading", 0), ("start", "label", 1), ("The screen", "heading", 0),
             ("clear", "label", 1), ("draw", "label", 1)],
            outline.Select(e => (e.Name, e.Kind, e.Depth)));
    }

    [Fact]
    public void The_routine_the_caret_is_in_shows_its_locals()
    {
        var outline = Navigation.Outline(Sectioned, basic: false, caretLine: 14);     // (in clear)
        Assert.Equal(["WIDTH", "Starting", "start", "The screen", "clear", ".loop", ".done", "draw"], outline.Select(e => e.Name));
        Assert.Equal(2, outline[5].Depth);
        Assert.Equal(".done", outline[Navigation.EntryAt(outline, 15)].Name);
        Assert.Equal("clear", outline[Navigation.EntryAt(outline, 12)].Name);
        Assert.Equal("The screen", outline[Navigation.EntryAt(outline, 11)].Name);
        Assert.Equal(-1, Navigation.EntryAt(outline, 2));
        Assert.Equal(".loop", Navigation.Outline(Sectioned, false, 7)[3].Name);   // (start's own)
    }

    [Fact]
    public void A_filter_finds_names_and_locals_with_their_routine()
    {
        var found = Navigation.Outline(Sectioned, basic: false, caretLine: 1, filter: " LOO ");
        Assert.Equal([(".loop", "start", 7), (".loop", "clear", 13)], found.Select(e => (e.Name, e.Owner, e.Line)));
        Assert.Equal(["The screen"], Navigation.Outline(Sectioned, false, 1, "screen").Select(e => e.Name));
    }

    [Fact]
    public void A_basic_programs_outline_has_its_procs_and_headings()
    {
        const string basic = """
            ; ── Setup ──
            CLS
            again:
            PROC show
            ENDPROC
            FUNCTION twice(x)
            END FUNCTION
            """;
        Assert.Equal([("Setup", 0), ("again", 1), ("show", 1), ("twice", 1)],
            Navigation.Outline(basic, basic: true, caretLine: 1).Select(e => (e.Name, e.Depth)));
    }
}
