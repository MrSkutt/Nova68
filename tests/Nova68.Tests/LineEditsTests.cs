using AvaloniaEdit.Document;
using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>The editor's Move Line Up and Down (Alt+Up, Alt+Down) and Duplicate (Cmd+D).</summary>
public class LineEditsTests
{
    [Fact]
    public void The_caret_line_moves_past_the_line_above_and_below_and_the_caret_with_it()
    {
        var doc = new TextDocument("one\ntwo\nthree");
        var at = doc.Text.IndexOf("two", StringComparison.Ordinal) + 1;            // the caret in "two"
        var up = LineEdits.Move(doc, at, 0, -1);
        Assert.Equal("two\none\nthree", doc.Text);
        Assert.Equal((1, 0), up);                                                 // (still after its t)
        Assert.Null(LineEdits.Move(doc, up!.Value.Start, 0, -1));                // the first line: no further up
        var down = LineEdits.Move(doc, up.Value.Start, 0, 1);
        down = LineEdits.Move(doc, down!.Value.Start, 0, 1);
        Assert.Equal("one\nthree\ntwo", doc.Text);
        Assert.Null(LineEdits.Move(doc, down!.Value.Start, 0, 1));               // the last: no further down
        doc.UndoStack.Undo();                                                     // each one step to undo
        Assert.Equal("one\ntwo\nthree", doc.Text);
    }

    [Fact]
    public void Lines_chosen_move_together_a_selection_ending_at_a_lines_start_leaving_that_line()
    {
        var doc = new TextDocument("a\nb\nc\nd");
        var start = doc.Text.IndexOf('b');
        var length = doc.Text.IndexOf('d') - start;                              // "b\nc\n": to d's start
        var moved = LineEdits.Move(doc, start, length, 1);
        Assert.Equal("a\nd\nb\nc", doc.Text);
        Assert.Equal("b\nc", doc.GetText(moved!.Value.Start, moved.Value.Length));       // (still chosen)
        moved = LineEdits.Move(doc, moved.Value.Start, moved.Value.Length, -1);
        Assert.Equal("a\nb\nc\nd", doc.Text);
        Assert.Equal("b\nc", doc.GetText(moved!.Value.Start, moved.Value.Length));
    }

    [Fact]
    public void Duplicate_copies_the_selection_after_itself_or_the_caret_line_under_itself()
    {
        var doc = new TextDocument("        moveq   #0,d0\n        rts");
        var (start, length) = LineEdits.Duplicate(doc, 12, 0);                  // the caret in the line
        Assert.Equal("        moveq   #0,d0\n        moveq   #0,d0\n        rts", doc.Text);
        Assert.Equal((22 + 12, 0), (start, length));                             // the caret on the copy, where it was
        var word = doc.Text.IndexOf("rts", StringComparison.Ordinal);
        (start, length) = LineEdits.Duplicate(doc, word, 3);
        Assert.EndsWith("rtsrts", doc.Text);
        Assert.Equal((word + 3, 3), (start, length));                            // the copy chosen
    }
}
