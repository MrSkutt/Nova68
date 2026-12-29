namespace Nova68.Core;

/// <summary>
/// NovaOS's printer (PRNWRITE, PRNEND): what a program sends it, as a 9-pin dot matrix printer takes it
/// (ESC/P), printed. Set on <see cref="HostInterface.Printer"/> by the host (Nova68.Printer.DotMatrixPrinter).
/// </summary>
public interface IPrinter
{
    /// <summary>What the printer was sent, printed: a PDF, a page for each of its sheets.</summary>
    byte[] Pdf(ReadOnlySpan<byte> data);

    /// <summary>The sheets it takes.</summary>
    int Pages(ReadOnlySpan<byte> data);

    /// <summary>Its pages <paramref name="first"/> to <paramref name="last"/> (from 1; 0: to the end) of what it was sent,
    /// <paramref name="copies"/> times over, as bytes for it (PRNPAGES); nothing if it has no such pages.</summary>
    byte[] Select(ReadOnlySpan<byte> data, int first, int last, int copies);

    /// <summary>The paper it prints on: 0 green-bar fan-fold, 1 white fan-fold, 2 a laser printer's sheets.</summary>
    int Paper { get; set; }

    /// <summary>Sideways: each page laid out turned a quarter (landscape) and printed so.</summary>
    bool Landscape { get; set; }

    /// <summary>Its head: 9 pins (draft, each dot seen), 24 (letter quality: the letters' strokes whole, printed slower), or 300: a laser printer (300 dots an inch, a sheet at a time), 301 a colour laser printer.</summary>
    int Pins { get; set; }

    /// <summary>What the printer was sent, to be watched as it prints (PRNOPEN, PRNVIEW) and heard.</summary>
    IPrintout Open(ReadOnlySpan<byte> data);
}

/// <summary>A printout watched as it prints: its paper, head and sound at each moment.</summary>
public interface IPrintout
{
    /// <summary>How long it takes to print, in seconds.</summary>
    double Duration { get; }

    /// <summary>Its sheets.</summary>
    int Pages { get; }

    /// <summary>Its pictures were made for another kind of printer than it is printed with (pins' dots printed close,
    /// on a laser printer; a laser printer's own, on pins): the program that printed it prints it better for this one.</summary>
    bool OtherHead { get; }

    /// <summary>… of them: a colour laser printer's toners, on a laser printer with black alone (its colours greys).</summary>
    bool Toners { get; }

    /// <summary>The paper it is shown on (as <see cref="IPrinter.Paper"/>).</summary>
    int Paper { get; set; }

    /// <summary>The sheet the head is on at <paramref name="seconds"/> (from 1).</summary>
    int PageAt(double seconds);

    /// <summary>The printer's sound as it prints: the pins striking, the head's motor, the paper fed.</summary>
    ISoundSource Sound();

    /// <summary>The printer seen at <paramref name="seconds"/>: the paper as far as it is printed coming up out of it,
    /// the head on its line; into <paramref name="pixels"/> (a byte a pixel, NovaOS's colours), w × h.</summary>
    void View(Span<byte> pixels, int w, int h, double seconds);

    /// <summary>How far the paper is pulled back to look at what was printed before (inches).</summary>
    double Scroll { get; set; }

    /// <summary>A preview: its paper alone is seen, all the view's height, without the printer.</summary>
    bool PaperOnly { get; set; }

    /// <summary>As far as it can be pulled back in a view W × H at a moment.</summary>
    double ScrollLimit(int w, int h, double seconds);

    /// <summary>The sheet in the middle of such a view, pulled back as it is.</summary>
    int SheetInView(int w, int h, double seconds);
}
