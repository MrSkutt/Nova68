using Avalonia;
using Avalonia.Media;
using AvaloniaEdit.Document;
using AvaloniaEdit.Rendering;

namespace Nova68.Editor;

/// <summary>Colours a line at a time: 68k assembler with <see cref="AsmSyntax"/>, or Basic with <see cref="BasicSyntax"/>.</summary>
public sealed class AsmColorizer(Func<string, List<Token>> tokenize) : DocumentColorizingTransformer
{
    public Func<string, List<Token>> Tokenize { get; set; } = tokenize;

    private static Dictionary<TokenKind, IBrush> Brushes = Make();

    static AsmColorizer() => Palette.Changed += () => Brushes = Make();

    private static Dictionary<TokenKind, IBrush> Make() =>
        Enum.GetValues<TokenKind>().ToDictionary(k => k, k => Palette.Brush(Palette.For(k)));

    protected override void ColorizeLine(DocumentLine line)
    {
        var text = CurrentContext.Document.GetText(line);
        foreach (var t in Tokenize(text))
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

/// <summary>The lines of the tested routines no test ran (Build → Run Tests), their text faded; they keep to their
/// lines as the text is edited.</summary>
public sealed class CoverageMarks : DocumentColorizingTransformer
{
    private readonly HashSet<DocumentLine> _lines = [];

    public int Count => _lines.Count(l => !l.IsDeleted);

    public void Set(TextDocument document, IEnumerable<int> lines)
    {
        _lines.Clear();
        foreach (var n in lines)
            if (n >= 1 && n <= document.LineCount) _lines.Add(document.GetLineByNumber(n));
    }

    public void Clear() => _lines.Clear();

    public bool Has(int line) => _lines.Any(l => !l.IsDeleted && l.LineNumber == line);

    protected override void ColorizeLine(DocumentLine line)
    {
        if (!_lines.Contains(line) || line.Length == 0) return;
        ChangeLinePart(line.Offset, line.EndOffset, e =>
        {
            if (e.TextRunProperties.ForegroundBrush is ISolidColorBrush s)
                e.TextRunProperties.SetForegroundBrush(new SolidColorBrush(s.Color, 0.38));
        });
    }
}

/// <summary>A red background and wavy underline on the lines the assembler complained about.</summary>
public sealed class ErrorMarkers(bool warning = false) : IBackgroundRenderer
{
    private readonly HashSet<int> _lines = [];
    private Color Colour => warning ? Palette.Highlight : Palette.Error;   // (a warning: the theme's highlight)
    private IBrush Fill => Palette.Brush(Color.FromArgb(warning ? (byte)36 : (byte)48, Colour.R, Colour.G, Colour.B));
    private Pen Wave => new(Palette.Brush(Colour), 1.2);

    public KnownLayer Layer => KnownLayer.Background;

    public void Set(IEnumerable<int> lines)
    {
        _lines.Clear();
        _lines.UnionWith(lines);
    }

    public void Add(IEnumerable<int> lines) => _lines.UnionWith(lines);

    public void Remove(IEnumerable<int> lines) => _lines.ExceptWith(lines);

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

/// <summary>
/// The line numbers, in the editor's font: dim, the caret's line in the text's colour, with room after
/// them before the code.
/// </summary>
public sealed class LineNumbers : AvaloniaEdit.Editing.AbstractMargin
{
    private const double Before = 6, After = 14;
    private int _caretLine = 1;
    private int _digits;

    public IBrush Dim { get; set; } = Avalonia.Media.Brushes.Gray;
    public IBrush Current { get; set; } = Avalonia.Media.Brushes.White;

    /// <summary>The caret's line, shown brighter.</summary>
    public int CaretLine
    {
        get => _caretLine;
        set
        {
            if (_caretLine == value) return;
            _caretLine = value;
            InvalidateVisual();
        }
    }

    private int Digits => Math.Max(3, (Document?.LineCount ?? 1).ToString().Length);

    private FormattedText Text(string text, IBrush brush) =>
        new(text, System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
            new Typeface(GetValue(Avalonia.Controls.Documents.TextElement.FontFamilyProperty)),
            GetValue(Avalonia.Controls.Documents.TextElement.FontSizeProperty) * 0.9, brush);

    protected override Size MeasureOverride(Size availableSize)
    {
        _digits = Digits;
        return new Size(Before + Text(new string('9', _digits), Dim).Width + After, 0);
    }

    protected override void OnTextViewChanged(TextView? oldTextView, TextView? newTextView)
    {
        if (oldTextView is not null) oldTextView.VisualLinesChanged -= OnLinesChanged;
        base.OnTextViewChanged(oldTextView, newTextView);
        if (newTextView is not null) newTextView.VisualLinesChanged += OnLinesChanged;
    }

    private void OnLinesChanged(object? sender, EventArgs e)
    {
        if (Digits != _digits) InvalidateMeasure();
        InvalidateVisual();
    }

    public override void Render(DrawingContext dc)
    {
        if (TextView is not { VisualLinesValid: true } view) return;
        foreach (var v in view.VisualLines)
        {
            var n = v.FirstDocumentLine.LineNumber;
            var text = Text(n.ToString(), n == _caretLine ? Current : Dim);
            var baseline = v.GetTextLineVisualYPosition(v.TextLines[0], VisualYPosition.Baseline) - view.VerticalOffset;
            dc.DrawText(text, new Point(Bounds.Width - After - text.Width, baseline - text.Baseline));
        }
    }
}
