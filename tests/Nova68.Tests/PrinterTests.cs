using System.Text;
using Nova68.Core;
using Nova68.Printer;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class PrinterTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static PrintJob Print(string text) => PrintJob.Print(Encoding.Latin1.GetBytes(text));

    [Fact]
    public void The_printer_strikes_letters_line_by_line_both_ways_at_its_speed_and_feeds_its_pages()
    {
        var job = Print("HELLO\r\nWORLD\r\n");
        Assert.Equal(2, job.Passes.Count);
        Assert.True(job.Passes[0].X1 > job.Passes[0].X0);                      // left to right …
        Assert.True(job.Passes[1].X1 < job.Passes[1].X0);                      // … and back
        Assert.All(job.Dots, d => Assert.InRange(d.X, PrintJob.LeftMargin - 0.01f, PrintJob.LeftMargin + 0.5f));
        var line = job.Passes[0];                                               // 80 characters a second
        Assert.InRange(line.T1 - line.T0, 0.4f / PrintJob.HeadSpeed, 0.5f / PrintJob.HeadSpeed);
        Assert.Equal(1, job.Pages);
        var lines = string.Concat(Enumerable.Range(0, 70).Select(i => $"line {i}\r\n"));
        Assert.Equal(2, Print(lines).Pages);                                    // 60 lines to a sheet
        Assert.Equal(2, Print("one\fTWO\r\n").Pages);                           // a form feed: the next
        Assert.Equal(1, Print("one\r\n\f").Pages);                              // (but not an empty one)
        var plain = Print("B").Dots.Count;
        Assert.Equal(plain * 2, Print("\u001bEB").Dots.Count);                   // bold: each dot twice
        Assert.True(Print("\u001b-\u0001B").Dots.Count > plain);                    // underlined: a line under it
        Assert.Equal(Print("\u00e5").Dots.Count, PrintJob.Print([0xC3, 0xA5]).Dots.Count);   // UTF-8 as Latin-1 (å)
    }

    [Fact]
    public void A_printout_is_a_PDF_a_sheet_a_page()
    {
        var pdf = new DotMatrixPrinter().Pdf(PrintJob.FromText("Page one\fPage two"));
        var text = Encoding.Latin1.GetString(pdf);
        Assert.StartsWith("%PDF-1.4", text);
        Assert.Contains("/Count 2", text);
        Assert.EndsWith("%%EOF\n", text);
    }

    [Fact]
    public void The_printer_example_prints_a_page_into_Printouts()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-prn-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        File.Copy(Path.Combine(Root(), "HD", "examples", "asm", "printer", "printer.n68"), Path.Combine(dir, "printer.n68"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Printer = new DotMatrixPrinter();
            m.Host.BootPath = "printer.n68";
            m.Reset();
            for (var i = 0; i < 30; i++) m.RunFrame();
            var pdf = Path.Combine(dir, "Printouts", "Printer test.pdf");
            Assert.True(File.Exists(pdf));
            Assert.StartsWith("%PDF", Encoding.ASCII.GetString(File.ReadAllBytes(pdf), 0, 4));
            var prn = File.ReadAllBytes(Path.Combine(dir, "Printouts", "Printer test.prn"));
            Assert.Equal(1, PrintJob.Print(prn).Pages);
        }
        finally { Directory.Delete(dir, true); }
    }
}
