using Nova68.Core;

namespace Nova68.Printer;

/// <summary>NovaOS's printer: what a program sends it printed as a 9-pin dot matrix printer would, on green-bar paper, as a PDF.</summary>
public sealed class DotMatrixPrinter : IPrinter
{
    /// <summary>The PDF's pixels an inch (a laser printer's: its own 300).</summary>
    public const float Dpi = 200, LaserDpi = 300;

    public int Pages(ReadOnlySpan<byte> data) => PrintJob.Print(data, Landscape, Pins).Pages;

    public byte[] Select(ReadOnlySpan<byte> data, int first, int last, int copies) => PrintJob.Select(data, first, last, copies, Landscape, Pins);

    /// <summary>Its head (PRNPAPER's 32 and 64): 9 pins, 24 (letter quality), or 300: a laser printer, which prints on sheets
    /// whatever the paper; 301 (both of PRNPAPER's): a colour laser printer.</summary>
    public int Pins { get; set; } = 9;

    /// <summary>Sideways (PRNPAPER's 16): each page laid out turned, its PDF shown turned too.</summary>
    public bool Landscape { get; set; }

    public IPrintout Open(ReadOnlySpan<byte> data) => new Printout(PrintJob.Print(data, Landscape, Pins)) { Paper = Pins >= 300 ? PaperKind.Laser : (PaperKind)Paper };

    /// <summary>The paper printed on (PRNPAPER): <see cref="PaperKind"/>'s number.</summary>
    public int Paper { get; set; }

    public byte[] Pdf(ReadOnlySpan<byte> data)
    {
        var job = PrintJob.Print(data, Landscape, Pins);
        var kind = job.Laser ? PaperKind.Laser : (PaperKind)Paper;
        var laser = kind == PaperKind.Laser;
        var Dpi = job.Laser ? LaserDpi : DotMatrixPrinter.Dpi;
        var width = laser ? Nova68.Printer.Paper.LaserWidth : PrintJob.PaperWidth;
        var left = laser ? Nova68.Printer.Paper.LaserLeft : 0;
        int w = (int)(width * Dpi), h = (int)(PrintJob.PageHeight * Dpi);
        var behind = laser ? (byte)252 : (byte)236;
        var pages = new byte[job.Pages][];
        Parallel.For(0, job.Pages, p => pages[p] = Nova68.Printer.Paper.Render(job, left, p * PrintJob.PageHeight, w, h, Dpi,
            behind: (behind, behind, laser ? (byte)246 : (byte)232), kind: kind));
        return PdfWriter.Write(pages, w, h, width, PrintJob.PageHeight, job.Landscape ? 90 : 0);
    }
}
