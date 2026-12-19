using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>The editor's tracker's patterns.</summary>
public class TrackerPatternTests
{
    private static TrackerPattern Pattern(params int[] notes)
    {
        var p = new TrackerPattern(notes.Length);
        for (var r = 0; r < notes.Length; r++)
        {
            if (notes[r] >= 0) p[r, 1] = new TrackerCell(notes[r], 1, '\0', 0);
            p[r, 0] = new TrackerCell(36 + r, 2, '\0', 0);                     // the bass beside it
        }
        return p;
    }

    private static int[] Notes(TrackerPattern p, int channel) =>
        Enumerable.Range(0, p.Rows).Select(r => p[r, channel].Note).ToArray();

    [Fact]
    public void A_channels_rows_go_a_row_down_or_up_and_the_others_stay()
    {
        var p = Pattern(-1, 60, 64, -1, 67, 72);
        var bass = Notes(p, 0);
        p.ShiftRows(1, 1, 1);                                                   // a take a row later: a row in at it
        Assert.Equal([-1, -1, 60, 64, -1, 67], Notes(p, 1));                    // (the last falls off)
        Assert.Equal(bass, Notes(p, 0));
        p.ShiftRows(1, 0, -1);                                                  // and earlier again: the row above out
        Assert.Equal([-1, 60, 64, -1, 67, -1], Notes(p, 1));
        p.ShiftRows(1, 6, 1);                                                   // (past the end: nothing)
        Assert.Equal([-1, 60, 64, -1, 67, -1], Notes(p, 1));
        Assert.Equal(bass, Notes(p, 0));
    }
}
