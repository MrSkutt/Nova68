using Avalonia;
using Avalonia.Media;
using Avalonia.Styling;

namespace Nova68.Editor;

/// <summary>
/// An editor theme. The themes and their colours are the ones from AMOS Like Basic,
/// plus Nova, the editor's own. Syntax colours are optional: without them the theme
/// gets a light or dark set, adjusted until every colour is readable on the editor.
/// </summary>
public sealed record EditorTheme(
    string Name,
    Color WindowBg, Color ToolbarBg, Color EditorBg, Color EditorFg, Color CursorLineBg,
    Color Accent, string Font,
    Color MenuBg, Color MenuFg, Color LogBg, Color SplitterColor, Color ButtonBg, Color ButtonFg, Color TopBarBg,
    IReadOnlyDictionary<TokenKind, Color>? Syntax = null);

public static class Themes
{
    private static Color C(string hex) => Color.Parse(hex);

    private static Dictionary<TokenKind, Color> S(string comment, string label, string mnemonic, string directive,
        string register, string number, string str, string macroArg) => new()
    {
        [TokenKind.Comment] = C(comment), [TokenKind.Label] = C(label), [TokenKind.Mnemonic] = C(mnemonic),
        [TokenKind.Directive] = C(directive), [TokenKind.Register] = C(register), [TokenKind.Number] = C(number),
        [TokenKind.String] = C(str), [TokenKind.MacroArg] = C(macroArg),
    };

    /// <summary>The syntax colours for dark editors.</summary>
    public static readonly Dictionary<TokenKind, Color> DarkSyntax =
        S("#637393", "#FFCB6B", "#82AAFF", "#C792EA", "#F78C6C", "#B5E07A", "#ECC48D", "#FF8FA3");

    /// <summary>The syntax colours for light editors.</summary>
    public static readonly Dictionary<TokenKind, Color> LightSyntax =
        S("#6A737D", "#A04A00", "#0033B3", "#871094", "#B0281A", "#067D17", "#8B4A1C", "#C2185B");

    /// <summary>JetBrains Mono, without its ligatures (=> and &lt;= stay two characters): it comes with the editor
    /// (Assets/Fonts, the SIL Open Font License), so that the code looks the same on every computer, and it is what a
    /// font that is not there falls back to (Avalonia has no "monospace" of its own: that gives a font of letters of
    /// different widths).</summary>
    public const string JetBrainsMono = "avares://Nova68/Assets/Fonts#JetBrains Mono NL";

    private const string Mono = JetBrainsMono;
    private const string Courier = "Courier New, " + JetBrainsMono;
    private const string Topaz = "avares://Nova68/Assets/Fonts#Topaz a600a1200a400";
    private const string C64Font = "avares://Nova68/Assets/Fonts#C64 Pro Mono";
    private const string AtariFont = "Atari ST 8x16 System Font, " + JetBrainsMono; // used if it is installed

    public static readonly EditorTheme Nova = new("Nova",
        C("#0E1018"), C("#1A2340"), C("#141722"), C("#D6DEEB"), C("#1C2030"), C("#82AAFF"), Mono,
        C("#0E1018"), C("#D6DEEB"), C("#0E1018"), C("#232842"), C("#232842"), C("#D6DEEB"), C("#1A2340"));

    public static readonly EditorTheme ClassicAmos = new("Classic AMOS",
        C("#00134D"), C("#0A2D8F"), C("#00134D"), C("#7FB2FF"), C("#06206F"), C("#7FB2FF"), Courier,
        C("#0A2D8F"), C("#FFD400"), C("#000A26"), C("#7FB2FF"), C("#0A2D8F"), Colors.White, C("#06206F"),
        S("#5F86C8", "#FFD400", "#FFFFFF", "#FF9F40", "#7FE0FF", "#9CFF8C", "#FFB3D9", "#FF8FA3"));

    public static readonly EditorTheme DarkPro = new("Dark Pro",
        C("#1E1E1E"), C("#252526"), C("#1E1E1E"), C("#D4D4D4"), C("#2D2D2D"), C("#007ACC"), Mono,
        C("#252526"), C("#CCCCCC"), C("#1A1A1A"), C("#3E3E42"), C("#3C3C3C"), C("#D4D4D4"), C("#2D2D2D"),
        S("#6A9955", "#DCDCAA", "#569CD6", "#C586C0", "#9CDCFE", "#B5CEA8", "#CE9178", "#D16969"));

    public static readonly EditorTheme LightClean = new("Light Clean",
        C("#F0F2F5"), C("#E0E4EC"), C("#FFFFFF"), C("#1A1A2E"), C("#E8ECF4"), C("#4A90D9"), Mono,
        C("#E0E4EC"), C("#1A1A2E"), C("#EAEDF2"), C("#B0B8CC"), C("#E0E4EC"), C("#1A1A2E"), C("#D0D4DE"));

    public static readonly EditorTheme Workbench = new("Workbench",
        C("#AAAAAA"), C("#777777"), C("#FFFFFF"), C("#000000"), C("#DDDDDD"), C("#0044AA"), Topaz,
        C("#888888"), Colors.White, C("#DDDDDD"), C("#0044AA"), C("#777777"), Colors.White, C("#888888"),
        S("#777777", "#0044AA", "#000000", "#AA4400", "#0055DD", "#006600", "#884400", "#AA0066"));

    public static readonly EditorTheme C64 = new("C64 Classic",
        C("#0A1A8F"), C("#0A1A8F"), C("#0A1A8F"), C("#A0A0FF"), C("#2A2AA8"), C("#5FCDE4"), C64Font,
        C("#0A1A8F"), C("#FFD800"), C("#050D4A"), C("#5FCDE4"), C("#0A1A8F"), C("#FFD800"), C("#4040A0"),
        S("#8888CC", "#EEEE77", "#FFFFFF", "#AAFFEE", "#FF7777", "#AAFF66", "#DD8855", "#FF77FF"));

    public static readonly EditorTheme StosClassic = new("STOS Atari ST",
        C("#BFBFBF"), C("#9FA6B2"), C("#FFFFFF"), C("#000000"), C("#DDE0FF"), C("#0000AA"), AtariFont,
        C("#BFBFBF"), C("#000000"), C("#EEEEEE"), C("#0000AA"), C("#9FA6B2"), Colors.White, C("#9FA6B2"),
        S("#666666", "#AA0000", "#0000AA", "#008800", "#880088", "#006666", "#884400", "#AA0066"));

    public static readonly EditorTheme StosEditor = new("STOS Editor",
        C("#BFBFBF"), C("#A0A0A0"), C("#000000"), C("#00FF00"), C("#003300"), C("#00FF00"), AtariFont,
        C("#A0A0A0"), C("#000000"), C("#000000"), C("#00FF00"), C("#A0A0A0"), C("#00FF00"), C("#003300"),
        S("#00A000", "#AAFFAA", "#00FF00", "#66FF66", "#CCFFCC", "#88FF88", "#44DD44", "#FFFFFF"));

    public static readonly EditorTheme Emerald = new("Emerald",
        C("#002200"), C("#004400"), C("#001100"), C("#00FF00"), C("#003300"), C("#00FF00"), Courier,
        C("#004400"), C("#00FF00"), C("#000A00"), C("#00AA00"), C("#004400"), C("#00FF00"), C("#003300"),
        S("#00A000", "#CCFF66", "#00FF00", "#66FFAA", "#AAFFAA", "#99FF99", "#55DD55", "#FFFFFF"));

    public static readonly EditorTheme NeonNight = new("Neon Night",
        C("#1A0033"), C("#2D0066"), C("#0D001A"), C("#FF00FF"), C("#2A0055"), C("#00FFFF"), Courier,
        C("#2D0066"), C("#00FFFF"), C("#0D001A"), C("#00FFFF"), C("#2D0066"), C("#00FFFF"), C("#3D0080"),
        S("#9966CC", "#FFFF00", "#00FFFF", "#FF66FF", "#FF9900", "#66FF66", "#FFCC66", "#FF3399"));

    public static readonly EditorTheme CatppuccinMocha = new("Catppuccin Mocha",
        C("#1E1E2E"), C("#181825"), C("#1E1E2E"), C("#CDD6F4"), C("#313244"), C("#89B4FA"), Mono,
        C("#181825"), C("#CDD6F4"), C("#11111B"), C("#45475A"), C("#313244"), C("#CDD6F4"), C("#313244"),
        S("#7F849C", "#F9E2AF", "#89B4FA", "#CBA6F7", "#FAB387", "#A6E3A1", "#F5C2E7", "#F38BA8"));

    public static readonly IReadOnlyList<EditorTheme> All =
        [Nova, ClassicAmos, DarkPro, LightClean, Workbench, C64, StosClassic, StosEditor, Emerald, NeonNight, CatppuccinMocha];

    public static EditorTheme ByName(string? name) => All.FirstOrDefault(t => t.Name == name) ?? Nova;
}

/// <summary>The current theme's colours, worked out so that text is readable everywhere.</summary>
public static class Palette
{
    // WCAG: 4.5 is the limit for readable normal text; syntax colours get a little less
    private const double ReadableContrast = 4.5;
    private const double SyntaxContrast = 3.5;

    private static readonly Dictionary<TokenKind, Color> SyntaxColors = [];

    public static EditorTheme Theme { get; private set; } = Themes.Nova;
    public static bool IsDark { get; private set; } = true;

    public static Color Background { get; private set; }
    public static Color Panel { get; private set; }
    public static Color Text { get; private set; }
    public static Color Dim { get; private set; }
    public static Color CurrentLine { get; private set; }
    public static Color Selection { get; private set; }
    public static Color Error { get; private set; }
    public static Color Ok { get; private set; }
    public static Color Highlight { get; private set; }  // the current instruction, changed registers
    public static Color PanelText { get; private set; }
    public static Color PanelDim { get; private set; }
    public static Color StatusBg { get; private set; }
    public static Color StatusText { get; private set; }
    public static Color Border { get; private set; }
    public static FontFamily Mono { get; private set; } = new(Themes.JetBrainsMono);

    /// <summary>After a new theme has been applied.</summary>
    public static event Action? Changed;

    static Palette() => Compute(Themes.Nova);

    public static IBrush Brush(Color c) => new SolidColorBrush(c);

    public static Color For(TokenKind kind) => kind == TokenKind.Symbol ? Text : SyntaxColors[kind];

    public static void Apply(EditorTheme theme)
    {
        Compute(theme);
        if (Application.Current is { } app)
        {
            var res = app.Resources;
            void Set(string key, Color c) => res[key] = new SolidColorBrush(c);
            var buttonFg = Readable(theme.ButtonBg, theme.ButtonFg, theme.MenuFg, theme.EditorFg);
            // The Fluent theme's own button colours, so that the buttons follow the theme
            Set("ButtonBackground", theme.ButtonBg);
            Set("ButtonBackgroundPointerOver", Mix(theme.ButtonBg, buttonFg, 0.15));
            Set("ButtonBackgroundPressed", Mix(theme.ButtonBg, buttonFg, 0.30));
            Set("ButtonForeground", buttonFg);
            Set("ButtonForegroundPointerOver", buttonFg);
            Set("ButtonForegroundPressed", buttonFg);
            Set("ButtonBorderBrush", Mix(theme.ButtonBg, buttonFg, 0.22));

            // The top bar's icons, and Run in the accent
            var barText = Readable(theme.MenuBg, theme.MenuFg, theme.EditorFg);
            Set("ToolHover", Mix(theme.MenuBg, barText, 0.14));
            Set("ToolPressed", Mix(theme.MenuBg, barText, 0.24));
            var onAccent = Readable(theme.Accent, Colors.White, C("#10131C"));
            Set("PrimaryBackground", theme.Accent);
            Set("PrimaryForeground", onAccent);
            Set("PrimaryHover", Mix(theme.Accent, onAccent, 0.14));
            Set("PrimaryPressed", Mix(theme.Accent, onAccent, 0.26));

            // Text boxes (the panels', the dialogs'): the panel's colours, the accent round the one typed in
            var field = Mix(Panel, PanelText, 0.06);
            foreach (var state in new[] { "", "PointerOver", "Focused" })
            {
                Set("TextControlBackground" + state, state == "PointerOver" ? Mix(Panel, PanelText, 0.09) : field);
                Set("TextControlForeground" + state, PanelText);
                Set("TextControlPlaceholderForeground" + state, PanelDim);
            }
            Set("TextControlBorderBrush", Mix(Panel, PanelText, 0.22));
            Set("TextControlBorderBrushPointerOver", Mix(Panel, PanelText, 0.34));
            Set("TextControlBorderBrushFocused", theme.Accent);
            res["TextControlSelectionHighlightColor"] = Palette.Brush(Mix(theme.Accent, Panel, 0.45));

            // The panels' small buttons
            Set("ChipBackground", Mix(Panel, PanelText, 0.09));
            Set("ChipHover", Mix(Panel, PanelText, 0.17));
            Set("ChipPressed", Mix(Panel, PanelText, 0.25));
            Set("ChipForeground", PanelText);

            // The start page: on the editor's colours
            Set("StartHover", Mix(theme.EditorBg, theme.EditorFg, 0.07));
            Set("StartPressed", Mix(theme.EditorBg, theme.EditorFg, 0.13));
            Set("StartChipBackground", Mix(theme.EditorBg, theme.EditorFg, 0.08));
            Set("StartChipHover", Mix(theme.EditorBg, theme.EditorFg, 0.16));
            Set("StartChipPressed", Mix(theme.EditorBg, theme.EditorFg, 0.24));
            Set("StartChipForeground", theme.EditorFg);

            // The menus: the bar's colours, in the bar and in what drops down from it
            var menuDim = Mix(barText, theme.MenuBg, 0.42);
            Set("MenuFlyoutPresenterBackground", Mix(theme.MenuBg, barText, 0.04));
            foreach (var state in new[] { "", "PointerOver", "Pressed" })
            {
                Set("MenuFlyoutItemForeground" + state, barText);
                Set("MenuFlyoutItemKeyboardAcceleratorTextForeground" + state, menuDim);
            }
            Set("MenuFlyoutItemForegroundDisabled", Mix(barText, theme.MenuBg, 0.6));
            Set("MenuFlyoutItemKeyboardAcceleratorTextForegroundDisabled", Mix(barText, theme.MenuBg, 0.6));
            Set("MenuFlyoutItemBackground", Colors.Transparent);
            Set("MenuFlyoutItemBackgroundPointerOver", Mix(theme.MenuBg, barText, 0.14));
            Set("MenuFlyoutItemBackgroundPressed", Mix(theme.MenuBg, barText, 0.24));

            // The project's files: the one chosen in the accent, softly
            var chosen = Mix(Panel, theme.Accent, 0.3);
            Set("TreeViewItemBackgroundPointerOver", Mix(Panel, PanelText, 0.07));
            Set("TreeViewItemBackgroundPressed", Mix(Panel, PanelText, 0.12));
            Set("TreeViewItemBackgroundSelected", chosen);
            Set("TreeViewItemBackgroundSelectedPointerOver", Mix(Panel, theme.Accent, 0.36));
            Set("TreeViewItemBackgroundSelectedPressed", Mix(Panel, theme.Accent, 0.42));
            foreach (var state in new[] { "", "PointerOver", "Pressed" }) Set("TreeViewItemForeground" + state, PanelText);
            foreach (var state in new[] { "", "PointerOver", "Pressed" })
                Set("TreeViewItemForegroundSelected" + state, Readable(chosen, PanelText, Colors.White, Colors.Black));

            // The accent of the controls (selections, focus, the tab chosen) is the theme's
            res["SystemAccentColor"] = theme.Accent;
            res["SystemAccentColorDark1"] = Mix(theme.Accent, Colors.Black, 0.15);
            res["SystemAccentColorDark2"] = Mix(theme.Accent, Colors.Black, 0.30);
            res["SystemAccentColorDark3"] = Mix(theme.Accent, Colors.Black, 0.45);
            res["SystemAccentColorLight1"] = Mix(theme.Accent, Colors.White, 0.15);
            res["SystemAccentColorLight2"] = Mix(theme.Accent, Colors.White, 0.30);
            res["SystemAccentColorLight3"] = Mix(theme.Accent, Colors.White, 0.45);

            // The files' tabs: the one chosen has the editor's colour, the others the window's
            var tabText = Readable(theme.WindowBg, theme.MenuFg, theme.EditorFg);
            Set("TabItemHeaderBackgroundSelected", theme.EditorBg);
            Set("TabItemHeaderBackgroundSelectedPointerOver", theme.EditorBg);
            Set("TabItemHeaderBackgroundSelectedPressed", theme.EditorBg);
            Set("TabItemHeaderBackgroundUnselected", theme.WindowBg);
            Set("TabItemHeaderBackgroundUnselectedPointerOver", Mix(theme.WindowBg, tabText, 0.08));
            Set("TabItemHeaderBackgroundUnselectedPressed", Mix(theme.WindowBg, tabText, 0.14));
            Set("TabItemHeaderForegroundSelected", Readable(theme.EditorBg, theme.EditorFg, tabText));
            Set("TabItemHeaderForegroundUnselected", Mix(tabText, theme.WindowBg, 0.35));
            app.RequestedThemeVariant = IsDark ? ThemeVariant.Dark : ThemeVariant.Light;
        }
        Changed?.Invoke();
    }

    private static void Compute(EditorTheme t)
    {
        Theme = t;
        IsDark = Luminance(t.WindowBg) < 0.25;
        var editorDark = Luminance(t.EditorBg) < 0.25;
        Background = t.EditorBg;
        Text = t.EditorFg;
        Dim = Mix(t.EditorFg, t.EditorBg, 0.45);
        CurrentLine = t.CursorLineBg;
        Selection = Mix(t.Accent, t.EditorBg, 0.6);
        Panel = t.LogBg;
        var panelDark = Luminance(t.LogBg) < 0.25;
        PanelText = Readable(t.LogBg, panelDark == editorDark ? t.EditorFg : t.MenuFg, t.MenuFg, t.ButtonFg);
        PanelDim = Mix(PanelText, t.LogBg, 0.4);
        Error = Readable(t.LogBg, C("#FF5370"), C("#E5484D"), C("#B00020"));
        Ok = Readable(t.LogBg, C("#7FD962"), C("#2E9E44"), C("#1B6E2D"));
        Highlight = Readable(t.LogBg, C("#FFD866"), C("#FFB454"), C("#B35900"), C("#8A4500"));
        StatusBg = t.TopBarBg;
        StatusText = Readable(t.TopBarBg, t.MenuFg, t.EditorFg, t.ButtonFg);
        Border = t.SplitterColor;
        Mono = new FontFamily(t.Font);

        var baseSet = t.Syntax ?? (editorDark ? Themes.DarkSyntax : Themes.LightSyntax);
        foreach (var (kind, color) in baseSet)
            SyntaxColors[kind] = Readable(t.EditorBg, SyntaxContrast, color, t.EditorFg);
    }

    private static Color C(string hex) => Color.Parse(hex);

    public static Color Readable(Color bg, params Color[] candidates) => Readable(bg, ReadableContrast, candidates);

    /// <summary>The first candidate readable against the background, otherwise black or white.</summary>
    public static Color Readable(Color bg, double contrast, params Color[] candidates)
    {
        foreach (var c in candidates)
            if (Contrast(bg, c) >= contrast)
                return c;
        return Contrast(bg, Colors.White) >= Contrast(bg, Colors.Black) ? Colors.White : Colors.Black;
    }

    public static double Contrast(Color a, Color b)
    {
        double la = Luminance(a), lb = Luminance(b);
        return (Math.Max(la, lb) + 0.05) / (Math.Min(la, lb) + 0.05);
    }

    private static double Luminance(Color c)
    {
        static double Channel(byte v)
        {
            var s = v / 255.0;
            return s <= 0.03928 ? s / 12.92 : Math.Pow((s + 0.055) / 1.055, 2.4);
        }
        return 0.2126 * Channel(c.R) + 0.7152 * Channel(c.G) + 0.0722 * Channel(c.B);
    }

    public static Color Mix(Color a, Color b, double t) => Color.FromRgb(
        (byte)Math.Round(a.R + (b.R - a.R) * t),
        (byte)Math.Round(a.G + (b.G - a.G) * t),
        (byte)Math.Round(a.B + (b.B - a.B) * t));
}
