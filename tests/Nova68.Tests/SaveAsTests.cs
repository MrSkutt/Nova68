using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>
/// Save As: a Mac's save panel adds the extension of the type chosen in it after the one typed, so a Basic
/// program saved with Assembler chosen became program.bas.s (and was assembled as assembler). The name as it
/// was typed is kept.
/// </summary>
public class SaveAsTests
{
    [Theory]
    [InlineData("/work/program.bas.s", "/work/program.bas")]
    [InlineData("/work/program.s.bas", "/work/program.s")]
    [InlineData("/work/My Game.BAS.asm", "/work/My Game.BAS")]
    [InlineData("/work/macros.i.s", "/work/macros.i")]
    public void TheNameTypedIsKept(string given, string typed) =>
        Assert.Equal(typed, Builder.AsTyped(given));

    [Theory]
    [InlineData("/work/program.bas")]           // one extension: as it is
    [InlineData("/work/program.s")]
    [InlineData("/work/program.s.s")]           // the same twice: typed so
    [InlineData("/work/v1.2.s")]                // a dot in the name, not a source's extension
    [InlineData("/work/notes.txt.s")]
    [InlineData("/work/.bas.s")]                // nothing before the extension typed
    public void OtherNamesStay(string given) =>
        Assert.Null(Builder.AsTyped(given));
}
