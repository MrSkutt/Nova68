using System.Text.RegularExpressions;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Documents;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;

namespace Nova68.Editor.Project;

/// <summary>
/// A small Markdown reader: headings, paragraphs, lists, quotes, code blocks, tables, rules and
/// pictures, with bold, italic, code and links in the text. Enough for READMEs and the manual.
/// </summary>
public static partial class Markdown
{
    public abstract record Block;
    public sealed record Heading(int Level, string Text) : Block;
    public sealed record Paragraph(string Text) : Block;
    public sealed record ListItem(int Indent, string Marker, string Text) : Block;
    public sealed record Quote(string Text) : Block;
    public sealed record Code(string Language, string Text) : Block;
    public sealed record Table(List<string[]> Rows) : Block;
    public sealed record Rule : Block;
    public sealed record Picture(string Alt, string Source) : Block;

    [GeneratedRegex(@"^\s*([-*+]|\d+[.)])\s+(.*)$")]
    private static partial Regex ListLine();

    [GeneratedRegex(@"^!\[([^\]]*)\]\(([^)\s]+)(?:\s+""[^""]*"")?\)\s*$")]
    private static partial Regex PictureLine();

    public static List<Block> Parse(string text)
    {
        var blocks = new List<Block>();
        var lines = text.Replace("\r\n", "\n").Split('\n');
        var paragraph = new List<string>();
        void EndParagraph()
        {
            if (paragraph.Count > 0) blocks.Add(new Paragraph(string.Join(" ", paragraph.Select(l => l.Trim()))));
            paragraph.Clear();
        }
        for (var i = 0; i < lines.Length; i++)
        {
            var line = lines[i];
            var t = line.Trim();
            if (t.StartsWith("```", StringComparison.Ordinal))
            {
                EndParagraph();
                var code = new List<string>();
                for (i++; i < lines.Length && !lines[i].Trim().StartsWith("```", StringComparison.Ordinal); i++) code.Add(lines[i]);
                blocks.Add(new Code(t[3..].Trim(), string.Join("\n", code)));
                continue;
            }
            if (t.Length == 0)
            {
                EndParagraph();
                continue;
            }
            if (t.StartsWith('#') && t.TrimStart('#').StartsWith(' '))
            {
                EndParagraph();
                var level = t.Length - t.TrimStart('#').Length;
                blocks.Add(new Heading(Math.Min(level, 6), t.TrimStart('#').Trim()));
                continue;
            }
            if (t is "---" or "***" or "___")
            {
                EndParagraph();
                blocks.Add(new Rule());
                continue;
            }
            if (PictureLine().Match(t) is { Success: true } pic)
            {
                EndParagraph();
                blocks.Add(new Picture(pic.Groups[1].Value, pic.Groups[2].Value));
                continue;
            }
            if (t.StartsWith('|'))
            {
                EndParagraph();
                var rows = new List<string[]>();
                for (; i < lines.Length && lines[i].Trim().StartsWith('|'); i++)
                {
                    var cells = SplitRow(lines[i].Trim());
                    if (cells.All(c => Regex.IsMatch(c, @"^:?-{2,}:?$"))) continue;     // the line under the heads
                    rows.Add(cells);
                }
                i--;
                blocks.Add(new Table(rows));
                continue;
            }
            if (t.StartsWith('>'))
            {
                EndParagraph();
                var quote = new List<string>();
                for (; i < lines.Length && lines[i].Trim().StartsWith('>'); i++) quote.Add(lines[i].Trim().TrimStart('>').Trim());
                i--;
                blocks.Add(new Quote(string.Join(" ", quote)));
                continue;
            }
            if (ListLine().Match(line) is { Success: true } item)
            {
                EndParagraph();
                var indent = (line.Length - line.TrimStart().Length) / 2;
                var marker = char.IsDigit(item.Groups[1].Value[0]) ? item.Groups[1].Value : "•";
                var body = item.Groups[2].Value;
                // continuation lines of the item
                while (i + 1 < lines.Length && lines[i + 1].StartsWith("  ", StringComparison.Ordinal) && lines[i + 1].Trim().Length > 0
                       && !ListLine().IsMatch(lines[i + 1]))
                    body += " " + lines[++i].Trim();
                blocks.Add(new ListItem(indent, marker, body));
                continue;
            }
            paragraph.Add(line);
        }
        EndParagraph();
        return blocks;
    }

    private static string[] SplitRow(string row)
    {
        var cells = new List<string>();
        var cell = new System.Text.StringBuilder();
        var code = false;
        for (var i = 1; i < row.Length; i++)
        {
            var c = row[i];
            if (c == '`') code = !code;
            if (c == '\\' && i + 1 < row.Length && row[i + 1] == '|') { cell.Append('|'); i++; continue; }
            if (c == '|' && !code)
            {
                cells.Add(cell.ToString().Trim());
                cell.Clear();
                continue;
            }
            cell.Append(c);
        }
        if (cell.ToString().Trim().Length > 0) cells.Add(cell.ToString().Trim());
        return [.. cells];
    }

    // ── Drawing ───────────────────────────────────────────────────────

    /// <summary>The document as controls; pictures are found from <paramref name="folder"/>, links opened by <paramref name="open"/>.</summary>
    public static Control Render(string text, string folder, Action<string> open)
    {
        var panel = new StackPanel { Spacing = 8, Margin = new Thickness(24, 16), MaxWidth = 900, HorizontalAlignment = HorizontalAlignment.Left };
        foreach (var block in Parse(text))
            panel.Children.Add(Draw(block, folder, open));
        return panel;
    }

    private static Control Draw(Block block, string folder, Action<string> open)
    {
        switch (block)
        {
            case Heading h:
                return Text(h.Text, open, h.Level switch { 1 => 26, 2 => 21, 3 => 17, _ => 15 }, FontWeight.SemiBold,
                    new Thickness(0, h.Level <= 2 ? 14 : 8, 0, h.Level == 1 ? 6 : 2));
            case Paragraph p:
                return Text(p.Text, open);
            case ListItem l:
            {
                var row = new DockPanel { Margin = new Thickness(l.Indent * 18 + 6, 0, 0, 0) };
                var marker = new TextBlock { Text = l.Marker, Width = 22, Foreground = Palette.Brush(Palette.PanelDim) };
                DockPanel.SetDock(marker, Dock.Left);
                row.Children.AddRange([marker, Text(l.Text, open)]);
                return row;
            }
            case Quote q:
                return new Border
                {
                    BorderThickness = new Thickness(3, 0, 0, 0), BorderBrush = Palette.Brush(Palette.Border),
                    Padding = new Thickness(12, 4), Child = Text(q.Text, open, italic: true),
                };
            case Code c:
                return new Border
                {
                    Background = Palette.Brush(Palette.Mix(Palette.Panel, Colors.Black, 0.25)), CornerRadius = new CornerRadius(4),
                    Padding = new Thickness(12, 8),
                    Child = new SelectableTextBlock { Text = c.Text, FontFamily = Palette.Mono, FontSize = 12.5 },
                };
            case Table t:
            {
                var columns = t.Rows.Count == 0 ? 0 : t.Rows.Max(r => r.Length);
                var grid = new Grid();
                for (var i = 0; i < columns; i++) grid.ColumnDefinitions.Add(new ColumnDefinition(GridLength.Auto));
                for (var r = 0; r < t.Rows.Count; r++)
                {
                    grid.RowDefinitions.Add(new RowDefinition(GridLength.Auto));
                    for (var i = 0; i < t.Rows[r].Length; i++)
                    {
                        var cell = new Border
                        {
                            BorderThickness = new Thickness(0, 0, 0, 1), BorderBrush = Palette.Brush(Palette.Border),
                            Padding = new Thickness(0, 3, 18, 3),
                            Child = Text(t.Rows[r][i], open, weight: r == 0 ? FontWeight.SemiBold : FontWeight.Normal),
                        };
                        Grid.SetRow(cell, r);
                        Grid.SetColumn(cell, i);
                        grid.Children.Add(cell);
                    }
                }
                return grid;
            }
            case Picture pic:
            {
                var path = Path.GetFullPath(Path.Combine(folder, Uri.UnescapeDataString(pic.Source)));
                try
                {
                    if (File.Exists(path) && (SvgPicture.IsSvg(path) ? SvgPicture.Load(path) : new Bitmap(path)) is { } bitmap)
                    {
                        // a drawing at its own size (its bitmap has more pixels), a picture as it is
                        var width = SvgPicture.IsSvg(path) ? bitmap.PixelSize.Width / SvgPicture.Scale : bitmap.Size.Width;
                        return new Image
                        {
                            Source = bitmap, MaxWidth = Math.Min(860, width), Stretch = Stretch.Uniform,
                            HorizontalAlignment = HorizontalAlignment.Left,
                        };
                    }
                }
                catch (Exception e) when (e is IOException or ArgumentException or NotSupportedException)
                {
                }
                return Text($"[{pic.Alt}]", open, italic: true);
            }
            default:
                return new Border { Height = 1, Background = Palette.Brush(Palette.Border), Margin = new Thickness(0, 6) };
        }
    }

    [GeneratedRegex(@"(\*\*.+?\*\*|`[^`]+`|\[[^\]]+\]\([^)]+\)|\*[^*\s][^*]*\*|(?<![A-Za-z0-9])_[^_\s][^_]*_(?![A-Za-z0-9]))")]
    private static partial Regex InlinePart();

    /// <summary>A line of text with its bold, italic, code and links.</summary>
    private static Control Text(string text, Action<string> open, double size = 14, FontWeight weight = default,
        Thickness margin = default, bool italic = false)
    {
        var block = new SelectableTextBlock
        {
            TextWrapping = TextWrapping.Wrap, FontSize = size, Margin = margin,
            FontWeight = weight == default ? FontWeight.Normal : weight,
            FontStyle = italic ? FontStyle.Italic : FontStyle.Normal,
        };
        AddInlines(block.Inlines!, text, open, size, false, false);
        return block;
    }

    /// <summary>The text's parts as inlines; bold and italic may hold links and code themselves.</summary>
    private static void AddInlines(InlineCollection inlines, string text, Action<string> open, double size, bool bold, bool italic)
    {
        Run Plain(string t) => new(t)
        {
            FontWeight = bold ? FontWeight.Bold : FontWeight.Normal, FontStyle = italic ? FontStyle.Italic : FontStyle.Normal,
        };
        var at = 0;
        foreach (Match m in InlinePart().Matches(text))
        {
            if (m.Index > at) inlines.Add(Plain(text[at..m.Index]));
            var part = m.Value;
            if (part.StartsWith("**", StringComparison.Ordinal)) AddInlines(inlines, part[2..^2], open, size, true, italic);
            else if (part.StartsWith('`'))
                inlines.Add(new Run(part[1..^1]) { FontFamily = Palette.Mono, Background = Palette.Brush(Palette.Mix(Palette.Panel, Colors.Black, 0.25)) });
            else if (part.StartsWith('['))
            {
                var close = part.IndexOf("](", StringComparison.Ordinal);
                var label = part[1..close];
                var target = part[(close + 2)..^1];
                var link = new TextBlock
                {
                    Text = label, FontSize = size, Foreground = Palette.Brush(Palette.Highlight),
                    FontWeight = bold ? FontWeight.Bold : FontWeight.Normal,
                    TextDecorations = TextDecorations.Underline, Cursor = new Cursor(StandardCursorType.Hand),
                };
                ToolTip.SetTip(link, target);
                link.PointerPressed += (_, _) => open(target);
                inlines.Add(new InlineUIContainer(link) { BaselineAlignment = BaselineAlignment.TextBottom });
            }
            else AddInlines(inlines, part[1..^1], open, size, bold, true);
            at = m.Index + m.Length;
        }
        if (at < text.Length) inlines.Add(Plain(text[at..]));
    }
}
