using Nova68.Editor;

namespace Nova68.Tests;

public class EditorTests
{
    private static string Kinds(string line) =>
        string.Join(" ", AsmSyntax.Tokenize(line).Select(t => $"{t.Kind}:{line.Substring(t.Start, t.Length)}"));

    [Theory]
    [InlineData("start:  move.l  #$10,d0        ; comment",
        "Label:start: Mnemonic:move.l Number:#$10 Register:d0 Comment:; comment")]
    [InlineData(".loop:  dbf     d7,.loop", "Label:.loop: Mnemonic:dbf Register:d7 Symbol:.loop")]
    [InlineData("COUNT   equ     3", "Label:COUNT Directive:equ Number:3")]
    [InlineData("        COUNT equ 3", "Label:COUNT Directive:equ Number:3")]
    [InlineData("        dc.b    \"Hi; there\",0", "Directive:dc.b String:\"Hi; there\" Number:0")]
    [InlineData("        move.l  (8,a0,d1.w*4),fp0", "Mnemonic:move.l Number:8 Register:a0 Register:d1.w Number:4 Register:fp0")]
    [InlineData("        movem.l d0-d3/a6,-(sp)", "Mnemonic:movem.l Register:d0 Register:d3 Register:a6 Register:sp")]
    [InlineData("        moveq   #\\1,d0", "Mnemonic:moveq Number:# MacroArg:\\1 Register:d0")]
    [InlineData("        lea     VID+VID_SPRITE,a0", "Mnemonic:lea Symbol:VID Symbol:VID_SPRITE Register:a0")]
    [InlineData("* a whole-line comment", "Comment:* a whole-line comment")]
    [InlineData("        rom     ROM_PRINT", "Mnemonic:rom Symbol:ROM_PRINT")]
    [InlineData("        move.l  \"unfinished", "Mnemonic:move.l String:\"unfinished")]
    public void Colours_the_parts_of_a_line(string line, string expected)
    {
        Assert.Equal(expected, Kinds(line));
    }

    [Fact]
    public void Builder_writes_the_program_next_to_the_source()
    {
        var root = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(root, "Nova68.slnx"))) root = Path.GetDirectoryName(root)!;
        var dir = Directory.CreateTempSubdirectory("nova68-editor").FullName;
        try
        {
            var src = Path.Combine(dir, "hello.s");
            File.Copy(Path.Combine(root, "examples", "hello", "hello.s"), src);
            var r = Builder.Build(src);
            Assert.True(r.Assembly.Success, string.Join("\n", r.Assembly.Errors));
            Assert.Equal(File.ReadAllBytes(Path.Combine(root, "examples", "hello", "hello.n68")), File.ReadAllBytes(r.ProgramPath!));

            File.AppendAllText(src, "        bogus\n");
            var bad = Builder.Build(src);
            Assert.False(bad.Assembly.Success);
            Assert.Null(bad.ProgramPath);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}
