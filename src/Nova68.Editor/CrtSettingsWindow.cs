using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input.Platform;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Nova68.Host;

namespace Nova68.Editor;

/// <summary>
/// View → CRT Settings: the picture tube effect's sliders and ready-made looks, as in AMOS Like
/// Basic. Every change is saved at once, and a running machine window shows it straight away.
/// At the bottom is the same as a SCREEN CRT line, for a program that should always look so.
/// </summary>
public sealed class CrtSettingsWindow : Window
{
    // Name, lowest, highest and what it does, in the order of SCREEN CRT (percent)
    private static readonly (string Name, int Min, int Max, string Tip)[] Settings =
    [
        ("Scanlines", 0, 100, "Dark lines between the rows of the picture"),
        ("Curvature", 0, 100, "How curved the glass is"),
        ("Phosphor mask", 0, 100, "The red, green and blue stripes of the tube"),
        ("Vignette", 0, 100, "Darker towards the edges and corners"),
        ("Brightness", 50, 200, "100 is the picture as it is; the standard 122 makes up for the lines and stripes"),
        ("Softness", 0, 100, "0 gives sharp pixels, 100 soft ones as on a TV"),
    ];

    private readonly CheckBox _on = new() { Content = "The picture tube effect on (Cmd+T in the machine)", FontWeight = FontWeight.SemiBold };
    private readonly ComboBox _looks = new() { MinWidth = 180 };
    private readonly ComboBox _frames = new() { MinWidth = 180 };
    private readonly Slider[] _sliders = new Slider[6];
    private readonly TextBlock[] _values = new TextBlock[6];
    private readonly TextBox _line = new() { IsReadOnly = true, FontFamily = Palette.Mono, FontSize = 12 };
    private readonly List<TextBlock> _dim = [];
    private bool _updating;

    public CrtSettingsWindow()
    {
        MacMenus.UseClose(this);                        // (the Mac's menu bar: File → Close)
        Title = "CRT Settings – Nova 68";
        Width = 470;
        SizeToContent = SizeToContent.Height;
        CanResize = false;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;

        var panel = new StackPanel { Margin = new Thickness(16), Spacing = 10 };
        panel.Children.Add(_on);

        _looks.ItemsSource = CrtFilter.Looks.Select(l => l.Name).Append("Your own").ToList();
        var looks = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 10, Children = { Dim("Look"), _looks } };
        looks.Children[0].VerticalAlignment = VerticalAlignment.Center;
        panel.Children.Add(looks);

        var grid = new Grid { ColumnDefinitions = new ColumnDefinitions("120,*,44"), RowSpacing = 2 };
        for (var i = 0; i < Settings.Length; i++)
        {
            var (name, min, max, tip) = Settings[i];
            grid.RowDefinitions.Add(new RowDefinition(GridLength.Auto));
            var label = new TextBlock { Text = name, VerticalAlignment = VerticalAlignment.Center };
            ToolTip.SetTip(label, tip);
            var slider = new Slider { Minimum = min, Maximum = max, SmallChange = 1, LargeChange = 10, IsSnapToTickEnabled = true, TickFrequency = 1 };
            ToolTip.SetTip(slider, tip);
            var value = new TextBlock { VerticalAlignment = VerticalAlignment.Center, TextAlignment = TextAlignment.Right, FontFamily = Palette.Mono };
            Grid.SetRow(label, i); Grid.SetRow(slider, i); Grid.SetRow(value, i);
            Grid.SetColumn(slider, 1); Grid.SetColumn(value, 2);
            grid.Children.AddRange([label, slider, value]);
            _sliders[i] = slider;
            _values[i] = value;
            slider.PropertyChanged += (_, e) => { if (e.Property == RangeBase.ValueProperty) Changed(); };
        }
        panel.Children.Add(grid);

        // A monitor round the picture (Cmd+B in the machine): none, the built-in ones, or a picture of one
        _frames.ItemsSource = new[] { "None" }.Concat(MonitorFrame.BuiltIn.Select(b => b.Title)).Append("A picture of your own…").ToList();
        var frames = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 10, Children = { Dim("Monitor"), _frames } };
        frames.Children[0].VerticalAlignment = VerticalAlignment.Center;
        ToolTip.SetTip(_frames, "A monitor round the picture, drawn at the window's size; the effect falls on its glass. " +
                                "Your own: a PNG of a monitor with its glass see-through.");
        panel.Children.Add(frames);
        ShowFrame(CrtSettings.LoadFrame());
        _frames.SelectionChanged += async (_, _) =>
        {
            if (_updating || _frames.SelectedIndex < 0) return;
            string? frame;
            if (_frames.SelectedIndex == 0) frame = null;
            else if (_frames.SelectedIndex <= MonitorFrame.BuiltIn.Length) frame = MonitorFrame.BuiltIn[_frames.SelectedIndex - 1].Name;
            else
            {
                var files = await StorageProvider.OpenFilePickerAsync(new Avalonia.Platform.Storage.FilePickerOpenOptions
                {
                    Title = "A picture of a monitor, its glass see-through",
                    FileTypeFilter = [new Avalonia.Platform.Storage.FilePickerFileType("PNG") { Patterns = ["*.png"] }],
                });
                frame = files.Count > 0 ? files[0].TryGetLocalPath() : null;
                if (frame is null || MonitorFrame.Find(frame) is null)
                {
                    ShowFrame(CrtSettings.LoadFrame());
                    return;
                }
            }
            CrtSettings.SaveFrame(frame);
            ShowFrame(frame);
        };

        var copy = new Button { Content = "Copy", Padding = new Thickness(12, 4) };
        copy.Click += async (_, _) =>
        {
            if (Clipboard is { } clipboard) await clipboard.SetTextAsync(_line.Text ?? "");
        };
        var lineRow = new DockPanel();
        DockPanel.SetDock(copy, Dock.Right);
        copy.Margin = new Thickness(8, 0, 0, 0);
        lineRow.Children.AddRange([copy, _line]);
        panel.Children.Add(Dim("For a program that should always look like this (Basic; in assembler the VID_CRT registers):"));
        panel.Children.Add(lineRow);
        Content = panel;

        _on.IsCheckedChanged += (_, _) => Changed();
        _looks.SelectionChanged += (_, _) =>
        {
            if (_updating || _looks.SelectedIndex is < 0 || _looks.SelectedIndex >= CrtFilter.Looks.Length) return;
            Show(true, CrtFilter.Looks[_looks.SelectedIndex].Percent);
            Changed();
        };

        var (look, values) = CrtSettings.Load();
        Show(look is not null, values);
        Changed(save: false);

        Palette.Changed += ApplyTheme;
        Closed += (_, _) => Palette.Changed -= ApplyTheme;
        ApplyTheme();
    }

    private void ShowFrame(string? frame)
    {
        _updating = true;
        var builtIn = Array.FindIndex(MonitorFrame.BuiltIn, b => b.Name == frame);
        _frames.SelectedIndex = frame is null ? 0 : builtIn >= 0 ? builtIn + 1 : MonitorFrame.BuiltIn.Length + 1;
        _updating = false;
    }

    private TextBlock Dim(string text)
    {
        var t = new TextBlock { Text = text, FontSize = 12, TextWrapping = TextWrapping.Wrap };
        _dim.Add(t);
        return t;
    }

    private void Show(bool on, int[] values)
    {
        _updating = true;
        _on.IsChecked = on;
        for (var i = 0; i < 6; i++) _sliders[i].Value = values[i];
        _updating = false;
    }

    /// <summary>A slider, the look or the switch moved: saved, and the machine window follows.</summary>
    private void Changed(bool save = true)
    {
        if (_updating) return;
        var values = _sliders.Select(s => (int)Math.Round(s.Value)).ToArray();
        for (var i = 0; i < 6; i++) _values[i].Text = values[i].ToString();
        var on = _on.IsChecked == true;
        _updating = true;
        var match = Array.FindIndex(CrtFilter.Looks, l => l.Percent.SequenceEqual(values));
        _looks.SelectedIndex = match >= 0 ? match : CrtFilter.Looks.Length;
        _updating = false;
        foreach (var s in _sliders) s.IsEnabled = on;
        _looks.IsEnabled = on;
        _line.Text = CrtSettings.BasicLine(on, values);
        if (save) CrtSettings.Save(on, values);
    }

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        foreach (var t in _dim) t.Foreground = Palette.Brush(Palette.PanelDim);
    }
}
