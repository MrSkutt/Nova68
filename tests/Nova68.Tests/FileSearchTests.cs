using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>The editor's Find in Files and Comment Lines.</summary>
public class FileSearchTests
{
    [Fact]
    public void Find_in_Files_finds_the_lines_in_the_folders_text_files_and_passes_over_the_rest()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-find-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "src"));
        Directory.CreateDirectory(Path.Combine(dir, ".git"));
        Directory.CreateDirectory(Path.Combine(dir, "bin"));
        try
        {
            File.WriteAllText(Path.Combine(dir, "game.s"), "start:  bsr     Clear\n        bra.s   start\nclear:  rts\n");
            File.WriteAllText(Path.Combine(dir, "src", "sizes.i"), "; the screen\nWIDTH equ 320 ; to clear\n");
            File.WriteAllText(Path.Combine(dir, "notes.md"), "Nothing here.\n");
            File.WriteAllBytes(Path.Combine(dir, "game.app"), "clear clear"u8.ToArray());       // not a text: passed over
            File.WriteAllText(Path.Combine(dir, ".git", "config"), "clear\n");
            File.WriteAllText(Path.Combine(dir, "bin", "out.s"), "clear\n");

            var hits = FileSearch.Search(dir, "clear", matchCase: false);
            Assert.Equal([("game.s", 1, 16), ("game.s", 3, 0), ("sizes.i", 2, 19)],
                hits.Select(h => (Path.GetFileName(h.File), h.Line, h.Column)));
            Assert.Equal("clear:  rts", hits[1].Text);

            var exact = FileSearch.Search(dir, "Clear", matchCase: true);
            Assert.Equal([1], exact.Select(h => h.Line));
            Assert.Single(FileSearch.Search(dir, "clear", matchCase: false, max: 1));
            Assert.Empty(FileSearch.Search(dir, "nowhere", matchCase: false));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Comment_Lines_makes_comments_where_the_least_indented_begins_and_takes_them_away_again()
    {
        const string code = "start:  moveq   #0,d0\n        rts\n\n  N% = 1";
        var commented = Comments.Toggle(code);
        Assert.Equal("; start:  moveq   #0,d0\n;         rts\n\n;   N% = 1", commented);
        Assert.Equal(code, Comments.Toggle(commented));

        Assert.Equal("  ; PRINT X\n  ; NEXT", Comments.Toggle("  PRINT X\n  NEXT"));              // (indented alike)
        Assert.Equal("  PRINT X\n  NEXT", Comments.Toggle("  ; PRINT X\n  ;NEXT"));
        Assert.Equal("; ; a note\n; moveq #1,d0", Comments.Toggle("; a note\nmoveq #1,d0"));      // not all comments: all made one
        Assert.Equal("\n  \n", Comments.Toggle("\n  \n"));                                         // only empty lines: as they were
    }
}
