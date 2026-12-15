using System.IO.Compression;
using System.Text;

namespace Nova68.Printer;

/// <summary>A PDF of pictures, a page each (RGB, deflated): as little of PDF as a printout needs.</summary>
public static class PdfWriter
{
    /// <summary>The pages (each its pixels, RGB, w × h) as a PDF, each page <paramref name="widthInches"/> × <paramref name="heightInches"/>.</summary>
    public static byte[] Write(IReadOnlyList<byte[]> pages, int w, int h, float widthInches, float heightInches, int rotate = 0)
    {
        var o = new MemoryStream();
        var offsets = new List<long>();
        void Text(string s) { var b = Encoding.ASCII.GetBytes(s); o.Write(b); }
        void Obj(Action body) { offsets.Add(o.Position); Text($"{offsets.Count} 0 obj\n"); body(); Text("\nendobj\n"); }
        var pw = widthInches * 72;
        var ph = heightInches * 72;
        var inv = System.Globalization.CultureInfo.InvariantCulture;
        Text("%PDF-1.4\n%âã\n");
        // 1 the catalog, 2 the pages, then each page: its page, its content, its picture
        Obj(() => Text("<< /Type /Catalog /Pages 2 0 R >>"));
        var kids = string.Join(" ", Enumerable.Range(0, pages.Count).Select(i => $"{3 + i * 3} 0 R"));
        Obj(() => Text($"<< /Type /Pages /Kids [{kids}] /Count {pages.Count} >>"));
        for (var i = 0; i < pages.Count; i++)
        {
            var page = 3 + i * 3;
            Obj(() => Text(string.Format(inv, "<< /Type /Page /Parent 2 0 R" + (rotate != 0 ? " /Rotate " + rotate : "") + " /MediaBox [0 0 {0:0.##} {1:0.##}] /Contents {2} 0 R /Resources << /XObject << /P {3} 0 R >> >> >>",
                pw, ph, page + 1, page + 2)));
            var content = string.Format(inv, "q {0:0.##} 0 0 {1:0.##} 0 0 cm /P Do Q", pw, ph);
            Obj(() => { Text($"<< /Length {content.Length} >>\nstream\n{content}\nendstream"); });
            var packed = new MemoryStream();
            using (var z = new ZLibStream(packed, CompressionLevel.Optimal, leaveOpen: true)) z.Write(pages[i]);
            Obj(() =>
            {
                Text($"<< /Type /XObject /Subtype /Image /Width {w} /Height {h} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length {packed.Length} >>\nstream\n");
                packed.Position = 0;
                packed.CopyTo(o);
                Text("\nendstream");
            });
        }
        var xref = o.Position;
        Text($"xref\n0 {offsets.Count + 1}\n0000000000 65535 f \n");
        foreach (var at in offsets) Text($"{at:D10} 00000 n \n");
        Text($"trailer\n<< /Size {offsets.Count + 1} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n");
        return o.ToArray();
    }
}
