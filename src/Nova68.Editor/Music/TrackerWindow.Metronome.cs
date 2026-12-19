using Avalonia.Controls;
using Avalonia.Interactivity;

namespace Nova68.Editor.Music;

// The metronome (Song → Metronome, the toolbar's box): a sound on every beat while the song plays, played by the ROM's
// player beside the song (Metronome); in edit mode a bar of it first if Song → Count In a Bar When Recording.
public partial class TrackerWindow
{
    private Metronome _metronome = new("Click", false);
    private bool _countIn;

    private void StartMetronome()
    {
        var settings = Nova68.Editor.Settings.Load();
        var sound = Metronome.Sounds.Contains(settings.MetronomeSound) ? settings.MetronomeSound : Metronome.Sounds[0];
        _metronome = new Metronome(sound, settings.Metronome);
        _countIn = settings.CountIn;
        MenuMetronomeSound.ItemsSource = Metronome.Sounds.Select(name =>
        {
            var item = new MenuItem { Header = name, ToggleType = MenuItemToggleType.Radio, GroupName = "MetronomeSound" };
            item.Click += (_, _) => SetMetronome(_metronome with { Sound = name }, $"The metronome sounds as {name}");
            return item;
        }).ToList();
        ChiptuneSynth.SetMetronome(_metronome);
        ShowMetronome();
    }

    // Whether the song started now has a count-in: in edit mode, if it is wanted
    private bool CountInNow() => _countIn && Pattern.EditMode;

    private void SetMetronome(Metronome metronome, string status)
    {
        _metronome = metronome;
        ChiptuneSynth.SetMetronome(metronome);
        ShowMetronome();
        SaveMetronome();
        SetStatus(status);
    }

    private void ShowMetronome()
    {
        MetronomeCheck.IsChecked = _metronome.On;
        MenuMetronome.IsChecked = _metronome.On;
        MenuCountIn.IsChecked = _countIn;
        foreach (var item in MenuMetronomeSound.Items.OfType<MenuItem>()) item.IsChecked = (string)item.Header! == _metronome.Sound;
    }

    private void SaveMetronome()
    {
        var settings = Nova68.Editor.Settings.Load();
        settings.Metronome = _metronome.On;
        settings.MetronomeSound = _metronome.Sound;
        settings.CountIn = _countIn;
        settings.Save();
    }

    private void ToggleMetronome() =>
        SetMetronome(_metronome with { On = !_metronome.On },
            _metronome.On ? "The metronome is off" : $"The metronome sounds on every beat while the song plays ({_metronome.Sound})");

    private void MenuMetronome_OnClick(object? sender, RoutedEventArgs e) => ToggleMetronome();

    private void MetronomeCheck_OnClick(object? sender, RoutedEventArgs e)
    {
        ToggleMetronome();
        KeepTypingFocus();
    }

    private void MenuCountIn_OnClick(object? sender, RoutedEventArgs e)
    {
        _countIn = !_countIn;
        ShowMetronome();
        SaveMetronome();
        SetStatus(_countIn
            ? "In edit mode a bar of the metronome comes before the song (a key struck in its last row goes at the start)"
            : "No count-in: the song plays at once");
    }
}
