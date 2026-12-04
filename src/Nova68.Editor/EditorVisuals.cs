using Avalonia;
using Avalonia.Media;
using AvaloniaEdit.Document;
using AvaloniaEdit.Rendering;

namespace Nova68.Editor;

/// <summary>The editor's colours.</summary>
public static class Palette
{
    public static readonly Color Background = Color.Parse("#141722");
    public static readonly Color Panel = Color.Parse("#0E1018");
    public static readonly Color Text = Color.Parse("#D6DEEB");
    public static readonly Color Dim = Color.Parse("#5A6378");
    public static readonly Color CurrentLine = Color.Parse("#1C2030");
    public static readonly Color Selection = Color.Parse("#2A3A5E");
    public static readonly Color Error = Color.Parse("#FF5370");
    public static readonly Color Ok = Color.Parse("#7FD962");

    public static readonly FontFamily Mono = new("Menlo, Consolas, DejaVu Sans Mono, Courier New, monospace");

    public static IBrush Brush(Color c) => new SolidColorBrush(c);

    public static Color For(TokenKind kind) => kind switch
    {
        TokenKind.Comment => Color.Parse("#637393"),
        TokenKind.Label => Color.Parse("#FFCB6B"),
        TokenKind.Mnemonic => Color.Parse("#82AAFF"),
        TokenKind.Directive => Color.Parse("#C792EA"),
        TokenKind.Register => Color.Parse("#F78C6C"),
        TokenKind.Number => Color.Parse("#B5E07A"),
        TokenKind.String => Color.Parse("#ECC48D"),
        TokenKind.MacroArg => Color.Parse("#FF8FA3"),
        _ => Text,
    };
}

/// <summary>Colours 68k assembler line by line with <see cref="AsmSyntax"/>.</summary>
public sealed class AsmColorizer : DocumentColorizingTransformer
{
    private static readonly Dictionary<TokenKind, IBrush> Brushes =
        Enum.GetValues<TokenKind>().ToDictionary(k => k, k => Palette.Brush(Palette.For(k)));

    protected override void ColorizeLine(DocumentLine line)
    {
        var text = CurrentContext.Document.GetText(line);
        foreach (var t in AsmSyntax.Tokenize(text))
        {
            if (t.Kind == TokenKind.Symbol || t.Length == 0) continue;
            var brush = Brushes[t.Kind];
            var italic = t.Kind == TokenKind.Comment;
            ChangeLinePart(line.Offset + t.Start, line.Offset + t.Start + t.Length, e =>
            {
                e.TextRunProperties.SetForegroundBrush(brush);
                if (italic)
                    e.TextRunProperties.SetTypeface(new Typeface(e.TextRunProperties.Typeface.FontFamily, FontStyle.Italic));
            });
        }
    }
}

/// <summary>A red background and wavy underline on the lines the assembler complained about.</summary>
public sealed class ErrorMarkers : IBackgroundRenderer
{
    private readonly HashSet<int> _lines = [];
    private static readonly IBrush Fill = Palette.Brush(Color.FromArgb(40, Palette.Error.R, Palette.Error.G, Palette.Error.B));
    private static readonly Pen Wave = new(Palette.Brush(Palette.Error), 1.2);

    public KnownLayer Layer => KnownLayer.Background;

    public void Set(IEnumerable<int> lines)
    {
        _lines.Clear();
        _lines.UnionWith(lines);
    }

    public bool Has(int line) => _lines.Contains(line);

    public void Draw(TextView textView, DrawingContext dc)
    {
        if (_lines.Count == 0 || !textView.VisualLinesValid) return;
        foreach (var v in textView.VisualLines)
        {
            var n = v.FirstDocumentLine.LineNumber;
            if (!_lines.Contains(n)) continue;
            var top = v.VisualTop - textView.VerticalOffset;
            var rect = new Rect(0, top, textView.Bounds.Width, v.Height);
            dc.FillRectangle(Fill, rect);

            // The wavy line under the text
            var line = v.FirstDocumentLine;
            var text = textView.Document.GetText(line);
            var first = text.Length - text.TrimStart().Length;
            var last = text.TrimEnd().Length;
            if (last <= first) continue;
            var x0 = v.GetVisualPosition(first, VisualYPosition.Baseline).X - textView.HorizontalOffset;
            var x1 = v.GetVisualPosition(last, VisualYPosition.Baseline).X - textView.HorizontalOffset;
            var y = v.GetVisualPosition(first, VisualYPosition.Baseline).Y - textView.VerticalOffset + 2;
            var geo = new StreamGeometry();
            using (var g = geo.Open())
            {
                g.BeginFigure(new Point(x0, y), false);
                var up = true;
                for (var x = x0 + 2; x <= x1; x += 2)
                {
                    g.LineTo(new Point(x, y + (up ? -1.5 : 1.5)));
                    up = !up;
                }
                g.EndFigure(false);
            }
            dc.DrawGeometry(null, Wave, geo);
        }
    }
}
