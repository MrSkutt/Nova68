using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Shapes;
using Path = Avalonia.Controls.Shapes.Path;
using Avalonia.Media;

namespace Nova68.Editor;

/// <summary>
/// The editor's own icons: simple lines on a 24 × 24 grid, drawn in the colour given (filled where the
/// shape is solid: run, stop, a breakpoint), so they follow the theme.
/// </summary>
public static class Icons
{
    // name → (path, filled)
    private static readonly Dictionary<string, (string Data, bool Filled)> Shapes = new()
    {
        ["new"] = ("M6 3h8l4 4v14H6z M14 3v4h4 M12 11v6 M9 14h6", false),
        ["open"] = ("M3 19V6h6l2 2h8v3 M3 19l3-8h16l-3 8z", false),
        ["folder"] = ("M3 6h6l2 2h10v11H3z M3 11h18", false),
        ["save"] = ("M5 4h11l3 3v13H5z M8 4v5h7V4 M8 20v-6h8v6", false),
        ["run"] = ("M7 4.5l12.5 7.5-12.5 7.5z", true),
        ["build"] = ("M12 3l8 4.5v9L12 21l-8-4.5v-9z M4 7.5l8 4.5 8-4.5 M12 12v9", false),
        ["tests"] = ("M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18z M8 12.5l3 3 5-6", false),
        ["stop"] = ("M6.5 6.5h11v11h-11z", true),
        ["pause"] = ("M8.5 5.5v13 M15.5 5.5v13", false),
        ["step"] = ("M12 4v11 M7.5 10.5l4.5 4.5 4.5-4.5 M9 20h6", false),
        ["over"] = ("M5 14a7 7 0 0 1 13.5-3.5 M19 5v6h-6 M11 19h2", false),
        ["frame"] = ("M6 5.5l9 6.5-9 6.5z M18.5 5.5v13", false),
        ["back"] = ("M18 5.5l-9 6.5 9 6.5z M5.5 5.5v13", false),
        ["break"] = ("M12 6a6 6 0 1 0 0 12a6 6 0 1 0 0-12z", true),
        ["sprites"] = ("M4 5h16v14H4z M4 16l5-5 4 4 2.5-2.5 4.5 4.5 M15.5 8a1.5 1.5 0 1 0 0 3a1.5 1.5 0 1 0 0-3z", false),
        ["maps"] = ("M4 4h16v16H4z M4 9.33h16 M4 14.67h16 M9.33 4v16 M14.67 4v16", false),
        ["fonts"] = ("M4 19L10 5l6 14 M6.6 13.5h6.8 M15 19v-6.5 M15 15.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0", false),
        ["palette"] = ("M12 3a9 9 0 1 0 0 18c1.4 0 2-0.9 2-1.8 0-1.4-1.2-1.6-1.2-2.8 0-1 0.8-1.6 1.8-1.6H17a4 4 0 0 0 4-4c0-4.3-4-7.8-9-7.8z M7.5 11.5h0.01 M10 7.5h0.01 M14.5 7.5h0.01", false),
        ["tracker"] = ("M9 17V5l11-2v12 M9 17a2.5 2.5 0 1 1-5 0a2.5 2.5 0 1 1 5 0z M20 15a2.5 2.5 0 1 1-5 0a2.5 2.5 0 1 1 5 0z M9 9l11-2", false),
        ["sound"] = ("M4 9.5h3.5L12 5.5v13l-4.5-4H4z M15.5 9a4 4 0 0 1 0 6 M18 6.5a7.5 7.5 0 0 1 0 11", false),
        ["profiler"] = ("M5 20v-8 M10 20V5 M15 20v-11 M20 20v-5", false),
        ["close"] = ("M7 7l10 10 M17 7L7 17", false),
        ["refresh"] = ("M19 12a7 7 0 1 1-2.05-4.95 M19 4v4h-4", false),
        ["clear"] = ("M5 7h14 M10 7V4.5h4V7 M7 7l1 13h8l1-13 M10.5 11v5 M13.5 11v5", false),
        // the messages
        ["error"] = ("M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18z M9.2 9.2l5.6 5.6 M14.8 9.2l-5.6 5.6", false),
        ["warning"] = ("M12 3.8L21.2 19.5H2.8z M12 10v4.2 M12 16.9h0.01", false),
        ["ok"] = ("M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18z M8 12.5l3 3 5-6", false),
        ["info"] = ("M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18z M12 11v5.5 M12 7.9h0.01", false),
        ["output"] = ("M5 7l5 5-5 5 M12.5 17h6.5", false),
        ["hit"] = ("M7 5v8.5h11 M14.5 10l3.5 3.5-3.5 3.5", false),
        // the start page's
        ["home"] = ("M4 11l8-7 8 7 M6.5 9v11h11V9 M10 20v-5h4v5", false),
        ["file"] = ("M6 3h8l4 4v14H6z M14 3v4h4 M10.5 11.5l-2 2.5 2 2.5 M13.5 11.5l2 2.5-2 2.5", false),
        ["basic"] = ("M6 3h8l4 4v14H6z M14 3v4h4 M9 12h6 M9 15h6 M9 18h4", false),
        ["game"] = ("M7 8h10a5 5 0 0 1 5 5v1a3 3 0 0 1-5.3 1.9L15 14H9l-1.7 1.9A3 3 0 0 1 2 14v-1a5 5 0 0 1 5-5z M7 10v4 M5 12h4 M15.5 11h0.01 M17.5 13h0.01", false),
        ["app"] = ("M3 5h18v14H3z M3 9h18 M6 7h0.01 M8.5 7h0.01", false),
        ["machine"] = ("M3 4h18v12H3z M8 20h8 M12 16v4", false),
        ["book"] = ("M5 4.5A1.5 1.5 0 0 1 6.5 3H19v15H6.5A1.5 1.5 0 0 0 5 19.5z M5 19.5A1.5 1.5 0 0 0 6.5 21H19v-3", false),
        ["keyboard"] = ("M3 6h18v12H3z M7 10h0.01 M10.33 10h0.01 M13.67 10h0.01 M17 10h0.01 M8 14h8", false),
        ["link"] = ("M14 4h6v6 M20 4l-9 9 M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5", false),
    };

    /// <summary>The icon <paramref name="name"/>, <paramref name="size"/> pixels, in <paramref name="brush"/> (null: in
    /// the text colour where it stands, as a button's or a tab's, following it).</summary>
    public static Control Make(string name, IBrush? brush, double size = 16)
    {
        var (data, filled) = Shapes[name];
        var path = new Path
        {
            Data = Geometry.Parse(data),
            StrokeThickness = name == "pause" ? 3 : 1.8,
            StrokeLineCap = PenLineCap.Round,
            StrokeJoin = PenLineJoin.Round,
        };
        if (brush is not null)
        {
            path.Stroke = brush;
            if (filled) path.Fill = brush;
        }
        else
        {
            path.Bind(Shape.StrokeProperty, path.GetObservable(Avalonia.Controls.Documents.TextElement.ForegroundProperty));
            if (filled) path.Bind(Shape.FillProperty, path.GetObservable(Avalonia.Controls.Documents.TextElement.ForegroundProperty));
        }
        return new Viewbox
        {
            Width = size, Height = size,
            Child = new Canvas { Width = 24, Height = 24, Children = { path } },
        };
    }

    /// <summary>Gives an icon made by <see cref="Make"/> another colour (a theme changed).</summary>
    public static void Recolour(Control icon, IBrush brush)
    {
        if (icon is Viewbox { Child: Canvas { Children: [Path path] } })
        {
            path.Stroke = brush;
            if (path.Fill is not null) path.Fill = brush;
        }
    }
}
