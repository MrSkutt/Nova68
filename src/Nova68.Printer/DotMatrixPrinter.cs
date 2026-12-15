using Nova68.Core;

namespace Nova68.Printer;

/// <summary>NovaOS's printer: what a program sends it printed as a 9-pin dot matrix printer would, on green-bar paper, as a PDF.</summary>
public sealed class DotMatrixPrinter : IPrinter
{
    /// <summary>The PDF's pixels an inch.</summary>
    public const float Dpi = 200;

    public int Pages(ReadOnlySpan<byte> data) => PrintJob.Print(data).Pages;

    public IPrintout Open(ReadOnlySpan<byte> data) => new Printout(PrintJob.Print(data));

    public byte[] Pdf(ReadOnlySpan<byte> data)
    {
        var job = PrintJob.Print(data);
        int w = (int)(PrintJob.PaperWidth * Dpi), h = (int)(PrintJob.PageHeight * Dpi);
        var pages = new byte[job.Pages][];
        Parallel.For(0, job.Pages, p => pages[p] = Paper.Render(job, 0, p * PrintJob.PageHeight, w, h, Dpi, behind: (236, 236, 232)));
        return PdfWriter.Write(pages, w, h, PrintJob.PaperWidth, PrintJob.PageHeight);
    }
}
