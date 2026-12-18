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

    // What a Mac's save panel gives for a type it does not know: the extension twice, or none
    [Theory]
    [InlineData("/work/program.bas.bas", ".bas", "/work/program.bas")]
    [InlineData("/work/level.amosmap.amosmap", ".amosmap", "/work/level.amosmap")]
    [InlineData("/work/program", ".bas", "/work/program.bas")]
    [InlineData("/work/My Song", ".amostrk", "/work/My Song.amostrk")]
    [InlineData("/work/program.bas", ".bas", "/work/program.bas")]
    [InlineData("/work/sprite.png", ".png", "/work/sprite.png")]
    [InlineData("/work/game v1.2", ".bas", "/work/game v1.2.bas")]     // a dot in the name, not the type's
    [InlineData("/work/program", null, "/work/program")]
    [InlineData("/work/.bas.bas", ".bas", "/work/.bas.bas")]
    public void ThePanelsNameMadeRight(string given, string? extension, string expected) =>
        Assert.Equal(expected, SavePanel.Fix(given, extension));

    // A Basic program's panel offers assembler too: a name the assembler's stays one
    [Theory]
    [InlineData("/work/program.s", "/work/program.s")]
    [InlineData("/work/program.bas", "/work/program.bas")]
    [InlineData("/work/program", "/work/program.bas")]
    [InlineData("/work/game v1.2", "/work/game v1.2.bas")]
    public void AnotherOfThePanelsTypesStays(string given, string expected) =>
        Assert.Equal(expected, SavePanel.Fix(given, ".bas", [".bas", ".s", ".i", ".asm"]));
}
