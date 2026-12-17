using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>The editor's Find All References and Rename: where a name is used as code.</summary>
public class ReferencesTests
{
    [Fact]
    public void A_name_is_found_as_a_whole_word_in_code_not_in_comments_nor_texts()
    {
        const string asm = """
            clear:  moveq   #0,d0                   ; clear the screen
                    bsr     clear
                    lea     clear.w,a0
                    bsr     clear2
                    lea     x.clear,a1
                    dc.b    "clear",0
            .clear: rts
            """;
        Assert.Equal([(1, 0), (2, 16), (3, 16)], References.InText(asm, "clear", basic: false));
        Assert.Equal([(7, 0)], References.InText(asm, ".clear", basic: false));

        const string basic = "N% = 1\nPRINT n% + N\nREM N% here\nPRINT \"N%\"\nN = N% ; N% too";
        Assert.Equal([(1, 0), (2, 6), (5, 4)], References.InText(basic, "N%", basic: true));
        Assert.Equal([(2, 11), (5, 0)], References.InText(basic, "N", basic: true));
    }

    [Fact]
    public void References_are_looked_for_in_the_projects_sources_and_open_files_text_a_local_label_under_its_own()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-refs-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "inc"));
        Directory.CreateDirectory(Path.Combine(dir, ".git"));
        try
        {
            File.WriteAllText(Path.Combine(dir, "inc", "sizes.i"), "WIDTH   equ     320\n");
            File.WriteAllText(Path.Combine(dir, "other.s"), "        include \"inc/sizes.i\"\n        move.w  #WIDTH,d0\n");
            File.WriteAllText(Path.Combine(dir, "unrelated.s"), "WIDTH   equ     8\n        moveq   #WIDTH,d0\n");   // (a WIDTH of its own)
            File.WriteAllText(Path.Combine(dir, "notes.txt"), "WIDTH\n");                   // (not a source)
            File.WriteAllText(Path.Combine(dir, ".git", "x.s"), "WIDTH\n");
            var main = Path.Combine(dir, "main.s");
            const string text = """
                        include "inc/sizes.i"
                start:  move.w  #WIDTH-1,d0         ; WIDTH wide
                .loop:  dbf     d0,.loop
                        rts
                fill:   moveq   #7,d1
                .loop:  dbf     d1,.loop
                        rts
                """;
            var places = References.Find("WIDTH", main, text, 2, basic: false, dir, _ => null);
            Assert.Equal([("main.s", 2), ("sizes.i", 1), ("other.s", 2)], places.Select(p => (Path.GetFileName(p.File), p.Line)));
            Assert.Equal([false, true, false], places.Select(p => p.Made));                // (◆ where it is made)

            var loop = References.Find(".loop", main, text, 3, basic: false, dir, _ => null);
            Assert.Equal([(3, 0), (3, 19)], loop.Select(p => (p.Line, p.Column)));          // (start's, not fill's)
            Assert.True(loop[0].Made);

            var other = Path.Combine(dir, "other.s");                                       // an open file: as it is now
            var open = References.Find("WIDTH", main, text, 2, false, dir, p => p == other ? "  include \"inc/sizes.i\"\n\n  move.w #WIDTH,d1\n  move.w #WIDTH,d2\n" : null);
            Assert.Equal([3, 4], open.Where(p => p.File == other).Select(p => p.Line));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_name_belongs_to_the_programs_whose_files_make_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-refs-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            // Two apps, each its own copy_str, both taking in sheet.s, which calls theirs and has a routine of its own
            File.WriteAllText(Path.Combine(dir, "sheet.s"), "sheet:  bsr     copy_str\n        rts\n");
            var todo = Path.Combine(dir, "todo.s");
            const string todoText = "        bsr     sheet\ncopy_str:\n        rts\n        include \"sheet.s\"\n";
            File.WriteAllText(todo, todoText);
            File.WriteAllText(Path.Combine(dir, "paint.s"), "        bsr     sheet\n        bsr     copy_str\ncopy_str:\n        rts\n        include \"sheet.s\"\n");

            var copy = References.Find("copy_str", todo, todoText, 1, false, dir, _ => null);
            Assert.Equal(["sheet.s", "todo.s"], copy.Select(p => Path.GetFileName(p.File)).Distinct().Order());   // not paint.s's
            var reach = References.ReachOf(todo, todo, todoText, dir, _ => null, []);
            Assert.Equal(["todo.s"], reach.Programs.Select(Path.GetFileName));
            Assert.Contains(reach.Parts, p => !reach.Programs.Contains(p.Key) && p.Value.Contains(Path.Combine(dir, "sheet.s")));   // (shared: Rename refuses)

            var sheet = References.Find("sheet", todo, todoText, 1, false, dir, _ => null);        // made in the file both take in
            Assert.Equal(["paint.s", "sheet.s", "todo.s"], sheet.Select(p => Path.GetFileName(p.File)).Distinct().Order());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_name_is_refused_when_it_cannot_be_a_new_one()
    {
        Assert.NotNull(References.Refuse("count", "d0", basic: false));                     // a register
        Assert.NotNull(References.Refuse("count", "moveq", basic: false));                  // an instruction
        Assert.NotNull(References.Refuse(".loop", "again", basic: false));                  // a local keeps its dot
        Assert.NotNull(References.Refuse("count", "2nd", basic: false));
        Assert.Null(References.Refuse("count", "total", basic: false));
        Assert.Null(References.Refuse(".loop", ".again", basic: false));
        Assert.NotNull(References.Refuse("N%", "M$", basic: true));                         // its kind kept
        Assert.NotNull(References.Refuse("Show", "PRINT", basic: true));
        Assert.Null(References.Refuse("N%", "Count%", basic: true));
    }
}
