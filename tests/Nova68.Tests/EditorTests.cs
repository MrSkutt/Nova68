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
    [InlineData("""        dc.b    "\";",'\'',1 ; x""", """Directive:dc.b String:"\";" String:'\'' Number:1 Comment:; x""")]
    [InlineData("        move.l  \"unfinished", "Mnemonic:move.l String:\"unfinished")]
    public void Colours_the_parts_of_a_line(string line, string expected)
    {
        Assert.Equal(expected, Kinds(line));
    }

    private static string BasicKinds(string line) =>
        string.Join(" ", BasicSyntax.Tokenize(line).Select(t => $"{t.Kind}:{line.Substring(t.Start, t.Length)}"));

    [Theory]
    [InlineData("Start: PRINT \"Hi\"; X$ ; comment", "Label:Start: Mnemonic:PRINT String:\"Hi\" Symbol:X$ Comment:; comment")]
    [InlineData("FOR I = 1 TO 10 STEP $2", "Mnemonic:FOR Symbol:I Number:1 Mnemonic:TO Number:10 Mnemonic:STEP Number:$2")]
    [InlineData("A$ = LEFT$(B$, 2) ' rest", "Symbol:A$ Directive:LEFT$ Symbol:B$ Number:2 Comment:' rest")]
    [InlineData("REM all of it", "Comment:REM all of it")]
    public void Colours_basic(string line, string expected)
    {
        Assert.Equal(expected, BasicKinds(line));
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
            File.Copy(Path.Combine(root, "HD", "examples", "asm", "hello", "hello.s"), src);
            var r = Builder.Build(src);
            Assert.True(r.Assembly.Success, string.Join("\n", r.Assembly.Errors));
            var tour = Path.Combine(dir, "tour.bas");                          // (a copy: the build writes its .n68 beside it)
            File.Copy(Path.Combine(root, "HD", "examples", "basic", "tour.bas"), tour);
            Assert.True(Builder.Build(tour).Assembly.Success);
            Assert.Equal(File.ReadAllBytes(Path.Combine(root, "HD", "examples", "asm", "hello", "hello.n68")), File.ReadAllBytes(r.ProgramPath!));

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

public class CodeHelpTests
{
    [Fact]
    public void Instructions_have_their_syntax_and_cycles()
    {
        var move = Nova68.Editor.CodeHelp.Instruction("move.l");
        Assert.NotNull(move);
        Assert.Contains("move.s <ea>,<ea>", move.Syntax);
        Assert.Equal("2–8", move.Cycles);
        Assert.Equal("400", Nova68.Editor.CodeHelp.Instruction("fsin.x")!.Cycles);
        Assert.NotNull(Nova68.Editor.CodeHelp.Instruction("dbra"));
        Assert.Null(Nova68.Editor.CodeHelp.Instruction("nosuch"));
    }

    [Fact]
    public void The_sdk_names_have_their_values_and_comments()
    {
        var mode = Nova68.Editor.CodeHelp.Sdk["VID_MODE"];
        Assert.Equal("VID_MODE = $00", mode.Syntax);
        Assert.Contains("mode", mode.Text);
        Assert.Equal("ROM call", Nova68.Editor.CodeHelp.Sdk["ROM_PRINT"].Kind);
    }

    [Fact]
    public void Basic_words_come_from_the_manual()
    {
        var zoom = Nova68.Editor.CodeHelp.BasicWord("SPRITE", "ZOOM");
        Assert.NotNull(zoom);
        Assert.StartsWith("SPRITE ZOOM", zoom.Syntax);
        Assert.Contains("100 = normal", zoom.Text);
        Assert.Equal("function", Nova68.Editor.CodeHelp.BasicWord("HITCIRCLE", null)!.Kind);
        Assert.NotNull(Nova68.Editor.CodeHelp.BasicWord("PLAY", "MUSIC"));
        Assert.True(Nova68.Editor.CodeHelp.Basic.Count > 100, $"{Nova68.Editor.CodeHelp.Basic.Count} Basic words");
    }
}
