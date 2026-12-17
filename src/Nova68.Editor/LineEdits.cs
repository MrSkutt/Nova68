using AvaloniaEdit.Document;

namespace Nova68.Editor;

/// <summary>
/// Lines moved and duplicated: Alt+Up and Alt+Down move the lines of the selection (or the caret's)
/// past the line above or below; Cmd+D duplicates the selection after itself, or the caret's line
/// under it. Each is one step to undo; the selection goes with the lines.
/// </summary>
public static class LineEdits
{
    /// <summary>The lines from <paramref name="start"/> for <paramref name="length"/> moved one up
    /// (<paramref name="direction"/> −1) or down (1) → the selection after, or null if they cannot go.</summary>
    public static (int Start, int Length)? Move(TextDocument document, int start, int length, int direction)
    {
        var first = document.GetLineByOffset(start);
        var last = document.GetLineByOffset(start + length);
        if (length > 0 && last.LineNumber > first.LineNumber && start + length == last.Offset) last = last.PreviousLine;
        if (direction < 0 ? first.PreviousLine is null : last.NextLine is null) return null;
        var block = document.GetText(first.Offset, last.EndOffset - first.Offset);
        int moved;
        document.BeginUpdate();
        if (direction < 0)
        {
            var above = first.PreviousLine;
            var aboveText = document.GetText(above);
            moved = above.Offset - first.Offset;
            document.Replace(above.Offset, last.EndOffset - above.Offset, block + "\n" + aboveText);
        }
        else
        {
            var below = last.NextLine;
            var belowText = document.GetText(below);
            moved = belowText.Length + 1;
            document.Replace(first.Offset, below.EndOffset - first.Offset, belowText + "\n" + block);
        }
        document.EndUpdate();
        var from = start + moved;                           // (a selection to a line's start, moved to the
        return (from, Math.Min(length, document.TextLength - from));   // end: no line break after it there)
    }

    /// <summary>The selection duplicated after itself (chosen, the copy), or with none the line of
    /// <paramref name="start"/> under itself (the caret on the copy, where it was) → the selection after.</summary>
    public static (int Start, int Length) Duplicate(TextDocument document, int start, int length)
    {
        if (length > 0)
        {
            var text = document.GetText(start, length);
            document.Insert(start + length, text);
            return (start + length, length);
        }
        var line = document.GetLineByOffset(start);
        var copy = document.GetText(line);
        var column = start - line.Offset;
        var end = line.EndOffset;
        document.Insert(end, "\n" + copy);
        return (end + 1 + column, 0);
    }
}
