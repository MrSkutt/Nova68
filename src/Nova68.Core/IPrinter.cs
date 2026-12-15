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
}
