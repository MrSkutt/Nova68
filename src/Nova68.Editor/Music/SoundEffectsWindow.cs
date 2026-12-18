using SoundEffect = Nova68.Music.SoundEffect;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Shapes;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Path = System.IO.Path;

namespace Nova68.Editor.Music;

/// <summary>
/// Music → Sound Effects: the sound effect workshop. A sound bank (a tracker file whose instruments are the sounds,
/// which Basic's <c>TRACK SFX LOAD</c> reads and both trackers open), each effect made with a press on its kind (Coin,
/// Laser, Explosion …; again for another), changed a little (Mutate) or with its numbers' sliders, heard as the ROM
/// plays it (Space, and at each change), its pitch and volume drawn. Saved as the bank, or an effect as an instrument.
/// </summary>
public sealed class SoundEffectsWindow : Window
{
    private TrackerSong _bank = NewBank();
    private string? _path;
    private bool _dirty;
    private readonly Random _random = new();
    private readonly Stack<(int Index, SoundEffect Effect, string Name)> _undo = new();
    private DateTime _lastUndo;

    private readonly ListBox _list = new() { MinHeight = 120, Background = Brushes.Transparent };
    private readonly TextBox _name = new() { FontSize = 16, FontWeight = FontWeight.SemiBold, MinWidth = 220 };
    private readonly CheckBox _playOnChange = new() { Content = "Play at each change", IsChecked = true };
    private readonly StackPanel _waves = new() { Orientation = Orientation.Horizontal, Spacing = 2 };
    private readonly EffectGraph _graph = new() { Height = 120 };
    private readonly Dictionary<string, (Slider Slider, TextBlock Value)> _sliders = [];
    private readonly TextBlock _basic = new() { FontFamily = Palette.Mono, FontSize = 12.5, VerticalAlignment = VerticalAlignment.Center, TextWrapping = TextWrapping.Wrap };
    private readonly TextBlock _status = new() { FontSize = 12, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis };
    private readonly DispatcherTimer _playSoon = new() { Interval = TimeSpan.FromMilliseconds(120) };
    private bool _showing;                              // (the controls being set: not a change of the user's)

    public SoundEffectsWindow()
    {
        Title = "Sound Effects";
        Width = 1000;
        Height = 720;
        MinWidth = 820;
        MinHeight = 560;
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        Content = Layout();
        _playSoon.Tick += (_, _) => { _playSoon.Stop(); Play(); };
        KeyDown += OnKey;
        Closing += OnClosing;
        MacMenus.Use(this, Menus());
        _bank.Instruments.Add(SoundEffect.Make("Coin", _random).ToInstrument("Coin"));
        Refill(0);
        _dirty = false;
        UpdateTitle();
    }

    private static TrackerSong NewBank()
    {
        var bank = new TrackerSong { Title = "Sound effects", Speed = 6, Tempo = 125, Channels = 4 };
        if (bank.Patterns.Count == 0) bank.Patterns.Add(new TrackerPattern());
        return bank;
    }

    private int Index => _list.SelectedIndex;
    private SoundEffect? Current => Index >= 0 && Index < _bank.Instruments.Count ? SoundEffects.Of(_bank.Instruments[Index]) : null;

    // ── The window ───────────────────────────────────────────────────

    private Control Layout()
    {
        TextBlock Head(string text, double top = 14) => new()
        {
            Text = text, FontSize = 11, FontWeight = FontWeight.SemiBold, LetterSpacing = 0.6, Margin = new Thickness(0, top, 0, 6),
            Foreground = Palette.Brush(Palette.PanelDim),
        };
        Button Chip(string text, Action click, string? tip = null)
        {
            var b = new Button { Content = text, Margin = new Thickness(0, 0, 4, 4) };
            b.Classes.Add("chip");
            if (tip is not null) ToolTip.SetTip(b, tip);
            b.Click += (_, _) => click();
            return b;
        }

        // ── Left: the bank ──
        _list.SelectionChanged += (_, _) => Show();
        var left = new DockPanel { Margin = new Thickness(14, 10, 12, 14) };
        var top = new StackPanel { Children = { Head("SOUND BANK", 0) } };
        DockPanel.SetDock(top, Dock.Top);
        var bottom = new StackPanel
        {
            Margin = new Thickness(0, 8, 0, 0),
            Children =
            {
                new WrapPanel
                {
                    Children =
                    {
                        Chip("New", () => Add(SoundEffect.Make("Blip", _random), "Blip"), "A new effect (a blip, to make into what you like)"),
                        Chip("Duplicate", Duplicate, "A copy of this one, to change"),
                        Chip("Delete", Delete),
                    },
                },
                Head("FILE", 10),
                new WrapPanel
                {
                    Children =
                    {
                        Chip("New Bank", () => _ = NewBankAsked()),
                        Chip("Open…", () => _ = OpenBank(), "A sound bank, or any tracker song: its instruments as effects"),
                        Chip("Save", () => _ = Save(false), "Cmd+S"),
                        Chip("Save As…", () => _ = Save(true)),
                    },
                },
                Chip("Save as Instrument…", () => _ = SaveInstrument(), "This effect as an instrument file (.amosinst), for a song"),
                Chip("Add to the Library", AddToLibrary, "This effect in your instrument library, under Effects: the tracker's library has it"),
            },
        };
        DockPanel.SetDock(bottom, Dock.Bottom);
        left.Children.AddRange([top, bottom, _list]);

        // ── Right: the effect ──
        var play = new Button { Content = "▶  Play", Margin = new Thickness(10, 0, 8, 0), VerticalAlignment = VerticalAlignment.Center };
        play.Classes.Add("primary");
        ToolTip.SetTip(play, "Space");
        play.Click += (_, _) => Play();
        _name.LostFocus += (_, _) => Rename();
        _name.KeyDown += (_, e) => { if (e.Key == Key.Enter) { Rename(); _list.Focus(); e.Handled = true; } };
        var nameRow = new StackPanel { Orientation = Orientation.Horizontal, Children = { _name, play, _playOnChange } };
        _playOnChange.VerticalAlignment = VerticalAlignment.Center;

        var kinds = new WrapPanel();
        foreach (var kind in SoundEffect.Kinds)
        {
            var k = kind;
            kinds.Children.Add(Chip(k, () => Generate(k), $"A new {k.ToLowerInvariant()} sound in place of this one (again for another)"));
        }
        kinds.Children.Add(Chip("Mutate", Mutate, "This one changed a little, by chance"));
        kinds.Children.Add(Chip("Undo", Undo, "Back to the sound before (Cmd+Z)"));

        foreach (var wave in SoundEffect.Waves)
        {
            var w = wave;
            var b = new Button { Content = w, Tag = w };
            b.Classes.Add("msgfilter");
            b.Click += (_, _) => Change(e => e.Wave = w, undoable: true);
            _waves.Children.Add(b);
        }

        Control Group(string title, params string[] names)
        {
            var panel = new StackPanel { Children = { Head(title) } };
            foreach (var n in names)
            {
                var (_, label, min, max, unit) = SoundEffect.Ranges.First(r => r.Name == n);
                var slider = new Slider { Minimum = min, Maximum = max, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, -6, 8, -6) };
                var value = new TextBlock { VerticalAlignment = VerticalAlignment.Center, FontSize = 12, Width = 130, Foreground = Palette.Brush(Palette.PanelDim) };
                var name = n;
                slider.ValueChanged += (_, e) => { if (!_showing) Change(x => x.Set(name, e.NewValue), undoable: false); };
                _sliders[n] = (slider, value);
                var row = new DockPanel { Children = { new TextBlock { Text = label, Width = 100, VerticalAlignment = VerticalAlignment.Center, FontSize = 12.5 }, value, slider } };
                DockPanel.SetDock(row.Children[0], Dock.Left);
                DockPanel.SetDock(value, Dock.Right);
                panel.Children.Add(row);
            }
            return panel;
        }
        var columns = new Grid { ColumnDefinitions = new ColumnDefinitions("*,24,*") };
        var one = new StackPanel
        {
            Children =
            {
                Group("PITCH", nameof(SoundEffect.Pitch), nameof(SoundEffect.Slide), nameof(SoundEffect.Curve), nameof(SoundEffect.Jump),
                    nameof(SoundEffect.JumpAfter), nameof(SoundEffect.Repeat), nameof(SoundEffect.Vibrato), nameof(SoundEffect.VibratoRate)),
            },
        };
        var two = new StackPanel
        {
            Children =
            {
                Group("LENGTH", nameof(SoundEffect.Attack), nameof(SoundEffect.Length), nameof(SoundEffect.Release)),
                Group("FILTER", nameof(SoundEffect.Cutoff), nameof(SoundEffect.Sweep), nameof(SoundEffect.Resonance)),
                Group("SOUND", nameof(SoundEffect.Volume), nameof(SoundEffect.PulseWidth), nameof(SoundEffect.Echo), nameof(SoundEffect.EchoTime)),
            },
        };
        Grid.SetColumn(one, 0);
        Grid.SetColumn(two, 2);
        columns.Children.AddRange([one, two]);

        var copy = Chip("Copy", () => _ = CopyBasic(), "The lines, for a Basic program beside the bank");
        var basicRow = new DockPanel { Margin = new Thickness(0, 14, 0, 0), Children = { copy, _basic } };
        DockPanel.SetDock(copy, Dock.Right);

        var right = new StackPanel
        {
            Margin = new Thickness(16, 10, 18, 14),
            Children =
            {
                nameRow,
                Head("MAKE ONE"),
                kinds,
                Head("WAVE", 8),
                _waves,
                new Border { Margin = new Thickness(0, 12, 0, 0), CornerRadius = new CornerRadius(6), ClipToBounds = true, Child = _graph },
                columns,
                Head("IN BASIC"),
                basicRow,
            },
        };
        var status = new Border { Padding = new Thickness(14, 4), Background = Palette.Brush(Palette.StatusBg), Child = _status };
        _status.Foreground = Palette.Brush(Palette.StatusText);

        var leftBorder = new Border
        {
            Width = 240, BorderThickness = new Thickness(0, 0, 1, 0), BorderBrush = Palette.Brush(Palette.Border),
            Background = Palette.Brush(Palette.Mix(Palette.Panel, Palette.PanelText, 0.03)), Child = left,
        };
        var root = new DockPanel { Children = { status, leftBorder, new ScrollViewer { Content = right } } };
        DockPanel.SetDock(status, Dock.Bottom);
        DockPanel.SetDock(leftBorder, Dock.Left);
        return root;
    }

    // ── Showing ──────────────────────────────────────────────────────

    // The bank's list made again, the effect at index chosen
    private void Refill(int index)
    {
        _list.Items.Clear();
        foreach (var inst in _bank.Instruments)
            _list.Items.Add(new TextBlock { Text = inst.Name.Length > 0 ? inst.Name : "(no name)", FontSize = 13 });
        _list.SelectedIndex = Math.Clamp(index, -1, _bank.Instruments.Count - 1);
        Show();
    }

    // The chosen effect in the controls
    private void Show()
    {
        if (Current is not { } e)
        {
            _graph.Effect = null;
            _basic.Text = "";
            return;
        }
        _showing = true;
        _name.Text = _bank.Instruments[Index].Name;
        foreach (var (name, (slider, value)) in _sliders)
        {
            slider.Value = e.Get(name);
            value.Text = Say(name, e.Get(name));
        }
        foreach (var b in _waves.Children.OfType<Button>()) b.Classes.Set("chosen", (string?)b.Tag == e.Wave);
        _sliders[nameof(SoundEffect.PulseWidth)].Slider.IsEnabled = e.Wave == "Pulse";
        _graph.Effect = e;
        _showing = false;
        var bank = _path is null ? "sfx.amostrk" : Path.GetFileName(_path);
        _basic.Text = $"TRACK SFX LOAD \"{bank}\"\nTRACK SFX \"{_bank.Instruments[Index].Name}\", \"C-4\"";
    }

    private static string Say(string name, double v)
    {
        var unit = SoundEffect.Ranges.First(r => r.Name == name).Unit;
        if (name == nameof(SoundEffect.Cutoff) && v >= 17999) return "none";
        if (name == nameof(SoundEffect.Volume)) return $"{v * 100:0} %";
        if (name is nameof(SoundEffect.Repeat) && v < 1) return "once";
        var text = Math.Abs(v) < 10 && v != Math.Round(v) ? v.ToString("0.00", System.Globalization.CultureInfo.InvariantCulture)
            : v.ToString("0", System.Globalization.CultureInfo.InvariantCulture);
        return unit.Length > 0 ? $"{text} {unit}" : text;
    }

    private void UpdateTitle() =>
        Title = $"Sound Effects – {(_path is null ? "a new bank" : Path.GetFileName(_path))}{(_dirty ? " •" : "")}";

    private void Say(string text) => _status.Text = text;

    // ── Changing ─────────────────────────────────────────────────────

    // The chosen effect changed by change: its instrument made again, shown, and heard
    private void Change(Action<SoundEffect> change, bool undoable)
    {
        if (Current is not { } e) return;
        if (undoable || DateTime.UtcNow - _lastUndo > TimeSpan.FromSeconds(1)) Remember();
        change(e);
        e.Clamp();
        Put(e);
    }

    private void Put(SoundEffect e)
    {
        var name = _bank.Instruments[Index].Name;
        _bank.Instruments[Index] = e.ToInstrument(name);
        _dirty = true;
        UpdateTitle();
        Show();
        if (_playOnChange.IsChecked == true)
        {
            _playSoon.Stop();
            _playSoon.Start();
        }
    }

    private void Remember()
    {
        if (Current is { } e) _undo.Push((Index, e, _bank.Instruments[Index].Name));
        _lastUndo = DateTime.UtcNow;
    }

    private void Generate(string kind)
    {
        if (Current is null) { Add(SoundEffect.Make(kind, _random), kind); return; }
        Remember();
        var made = SoundEffect.Make(kind, _random);
        // A name that was a kind's (or none) becomes this kind's
        var name = _bank.Instruments[Index].Name;
        if (name.Length == 0 || SoundEffect.Kinds.Any(k => name == k || name.StartsWith(k + " ", StringComparison.Ordinal)) || name == "Blip")
            _bank.Instruments[Index].Name = Unique(kind, Index);
        Put(made);
        Refill(Index);
        Say($"A new {kind.ToLowerInvariant()} sound: press {kind} again for another, Mutate to change it a little, Undo for the one before.");
    }

    private void Mutate()
    {
        if (Current is not { } e) return;
        Remember();
        Put(e.Mutated(_random));
    }

    private void Undo()
    {
        if (_undo.Count == 0) { Say("Nothing to undo."); return; }
        var (index, e, name) = _undo.Pop();
        if (index >= _bank.Instruments.Count) return;
        _list.SelectedIndex = index;
        _bank.Instruments[index].Name = Unique(name, index);      // (a new kind renamed it)
        Put(e);
        Refill(index);
    }

    private void Add(SoundEffect e, string kind)
    {
        _bank.Instruments.Add(e.ToInstrument(Unique(kind, -1)));
        _dirty = true;
        UpdateTitle();
        Refill(_bank.Instruments.Count - 1);
        Play();
    }

    private void Duplicate()
    {
        if (Current is not { } e) return;
        var copy = e.ToInstrument(Unique(_bank.Instruments[Index].Name, -1));
        _bank.Instruments.Insert(Index + 1, copy);
        _dirty = true;
        UpdateTitle();
        Refill(Index + 1);
    }

    private void Delete()
    {
        if (Index < 0) return;
        var at = Index;
        _bank.Instruments.RemoveAt(at);
        _undo.Clear();
        _dirty = true;
        UpdateTitle();
        Refill(Math.Min(at, _bank.Instruments.Count - 1));
    }

    private void Rename()
    {
        if (Index < 0) return;
        var name = (_name.Text ?? "").Trim();
        if (name.Length == 0 || name == _bank.Instruments[Index].Name) { _name.Text = _bank.Instruments[Index].Name; return; }
        _bank.Instruments[Index].Name = Unique(name, Index);
        _dirty = true;
        UpdateTitle();
        Refill(Index);
    }

    // A name no other effect in the bank has: name, or name 2, 3 …
    private string Unique(string name, int except)
    {
        bool Taken(string n) => _bank.Instruments.Where((_, i) => i != except).Any(i => i.Name.Equals(n, StringComparison.OrdinalIgnoreCase));
        if (!Taken(name)) return name;
        var stem = System.Text.RegularExpressions.Regex.Replace(name, @" \d+$", "");
        for (var n = 2; ; n++)
            if (!Taken($"{stem} {n}")) return $"{stem} {n}";
    }

    // ── Hearing ──────────────────────────────────────────────────────

    private void Play()
    {
        if (Index < 0) return;
        try
        {
            var engine = TrackerEngine.Shared;
            engine.Preview(_bank, _path, Index + 1, SoundEffect.Note);
            if (!engine.HasSound) Say("No sound card was found: it plays, unheard.");
        }
        catch (Exception e) when (e is InvalidOperationException or DllNotFoundException)
        {
            Say($"It cannot be played: {e.Message}");
        }
    }

    // Its buttons and keys as menus, for the Mac's menu bar (MacMenus)
    private List<object> Menus()
    {
        const KeyModifiers Cmd = KeyModifiers.Meta, Shift = KeyModifiers.Shift;
        var item = MacMenus.Item;
        return
        [
            new MenuItem
            {
                Header = "_File",
                Items =
                {
                    item("New Bank", () => _ = NewBankAsked(), Key.N, Cmd), item("Open…", () => _ = OpenBank(), Key.O, Cmd),
                    item("Save", () => _ = Save(false), Key.S, Cmd), item("Save As…", () => _ = Save(true), Key.S, Cmd | Shift),
                    new Separator(),
                    item("Save as Instrument…", () => _ = SaveInstrument(), Key.None), item("Add to the Library", AddToLibrary, Key.None),
                    new Separator(),
                    item("Close", Close, Key.W, Cmd),
                },
            },
            new MenuItem
            {
                Header = "_Edit",
                Items =
                {
                    item("Undo", () => { if (FocusManager?.GetFocusedElement() is TextBox box) box.Undo(); else Undo(); }, Key.Z, Cmd),
                    item("Copy the Basic Lines", () => _ = CopyBasic(), Key.None),
                },
            },
            new MenuItem
            {
                Header = "Effe_ct",
                Items =
                {
                    item("Play", Play, Key.Space), item("Mutate", Mutate, Key.None), new Separator(),
                    item("New", () => Add(SoundEffect.Make("Blip", _random), "Blip"), Key.None), item("Duplicate", Duplicate, Key.None),
                    item("Delete", Delete, Key.None),
                },
            },
        ];
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        var cmd = OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control;
        if (e.Key == Key.Space && FocusManager?.GetFocusedElement() is not TextBox) { Play(); e.Handled = true; }
        else if (e.Key == Key.S && e.KeyModifiers == cmd) { _ = Save(false); e.Handled = true; }
        else if (e.Key == Key.Z && e.KeyModifiers == cmd && FocusManager?.GetFocusedElement() is not TextBox) { Undo(); e.Handled = true; }
    }

    // ── Files ────────────────────────────────────────────────────────

    private static readonly FilePickerFileType Banks = new("Sound bank (a tracker file)") { Patterns = ["*.amostrk"] };

    private async Task<bool> Save(bool asNew)
    {
        var path = _path;
        if (asNew || path is null)
        {
            path = await SavePanel.Ask(this, new FilePickerSaveOptions
            {
                Title = "Save the Sound Bank", SuggestedFileName = _path is null ? "sfx.amostrk" : Path.GetFileName(_path),
                FileTypeChoices = [Banks], DefaultExtension = "amostrk",
                SuggestedStartLocation = Workspace.ProjectFolder is { } p ? await StorageProvider.TryGetFolderFromPathAsync(p) : null,
            });
            if (path is null) return false;
        }
        try
        {
            _bank.Save(path);
            _path = path;
            _dirty = false;
            UpdateTitle();
            Show();
            Say($"Saved {Path.GetFileName(path)}: {_bank.Instruments.Count} effect{(_bank.Instruments.Count == 1 ? "" : "s")}. A Basic program beside it plays them with TRACK SFX.");
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Say($"Could not save it: {e.Message}");
            return false;
        }
    }

    private async Task OpenBank()
    {
        if (!await Leave()) return;
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open a Sound Bank", FileTypeFilter = [Banks],
        });
        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) return;
        Load(path);
    }

    /// <summary>A sound bank (or a song: its instruments the effects), opened in the workshop.</summary>
    public void Load(string path)
    {
        try
        {
            _bank = TrackerSong.Load(path);
            _path = path;
            _dirty = false;
            _undo.Clear();
            UpdateTitle();
            Refill(0);
            var made = _bank.Instruments.Count(i => i.Effect is null);
            Say(made == 0 ? $"{Path.GetFileName(path)}: {_bank.Instruments.Count} effects."
                : $"{Path.GetFileName(path)}: {made} of its instruments were made otherwise; the sliders show them as near as they come, and a change makes them so.");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or FormatException)
        {
            Say($"Could not open it: {e.Message}");
        }
    }

    private async Task NewBankAsked()
    {
        if (!await Leave()) return;
        _bank = NewBank();
        _path = null;
        _undo.Clear();
        _bank.Instruments.Add(SoundEffect.Make("Coin", _random).ToInstrument("Coin"));
        _dirty = false;
        UpdateTitle();
        Refill(0);
    }

    private async Task SaveInstrument()
    {
        if (Index < 0) return;
        var inst = _bank.Instruments[Index];
        var path = await SavePanel.Ask(this, new FilePickerSaveOptions
        {
            Title = "Save the Effect as an Instrument", SuggestedFileName = inst.Name + InstrumentLibrary.Extension,
            FileTypeChoices = [new FilePickerFileType("Instrument") { Patterns = ["*" + InstrumentLibrary.Extension] }],
        });
        if (path is null) return;
        try
        {
            InstrumentLibrary.Save(inst, path);
            Say($"Saved {Path.GetFileName(path)}: the tracker loads it as an instrument.");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { Say($"Could not save it: {e.Message}"); }
    }

    private void AddToLibrary()
    {
        if (Index < 0) return;
        try
        {
            InstrumentLibrary.SaveToLibrary(_bank.Instruments[Index], "Effects");
            Say($"{_bank.Instruments[Index].Name} is in your instrument library, under Effects.");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { Say($"Could not add it: {e.Message}"); }
    }

    private async Task CopyBasic()
    {
        if (Clipboard is { } clipboard && _basic.Text is { Length: > 0 } text)
        {
            await Avalonia.Input.Platform.ClipboardExtensions.SetTextAsync(clipboard, text);
            Say(_path is null ? "Copied. Save the bank (as sfx.amostrk) beside the program." : "Copied: the bank beside the program, as it is now.");
        }
    }

    // Whether the bank may be left: saved, or its changes let go
    private async Task<bool> Leave()
    {
        if (!_dirty) return true;
        var answer = await Dialogs.Ask(this, "Sound Effects", "Save the changes to the sound bank?", "Save", "Don't Save", "Cancel");
        return answer == 1 || (answer == 0 && await Save(false));
    }

    private bool _closing;

    private async void OnClosing(object? sender, WindowClosingEventArgs e)
    {
        if (_closing || !_dirty) return;
        e.Cancel = true;
        if (!await Leave()) return;
        _closing = true;
        Close();
    }
}

/// <summary>An effect drawn: its pitch over its time (the line) and its volume (the shape under it).</summary>
public sealed class EffectGraph : Control
{
    private SoundEffect? _effect;

    public SoundEffect? Effect
    {
        get => _effect;
        set { _effect = value; InvalidateVisual(); }
    }

    public override void Render(DrawingContext g)
    {
        var w = Bounds.Width;
        var h = Bounds.Height;
        g.FillRectangle(Palette.Brush(Palette.Mix(Palette.Panel, Palette.PanelText, 0.06)), new Rect(0, 0, w, h));
        if (_effect is not { } e || w < 10) return;
        var ticks = e.Ticks;
        var total = ticks * 20.0;
        double X(double ms) => 6 + ms / total * (w - 12);

        // The volume: up in its attack, down over its length, as the synth's envelope (sustain 0)
        var volume = new StreamGeometry();
        using (var c = volume.Open())
        {
            c.BeginFigure(new Point(X(0), h), true);
            c.LineTo(new Point(X(Math.Min(e.Attack, total)), h - 6 - (h - 12) * e.Volume * 0.9));
            c.LineTo(new Point(X(Math.Min(e.Attack + e.Length, total)), h));
            c.EndFigure(true);
        }
        g.DrawGeometry(Palette.Brush(Palette.Mix(Palette.Panel, Palette.Theme.Accent, 0.25)), null, volume);

        // The pitch: its table, a step a tick
        var pitches = Enumerable.Range(0, ticks).Select(e.PitchAt).ToArray();
        var low = Math.Min(pitches.Min(), 0) - 3;
        var high = Math.Max(pitches.Max(), 0) + 3;
        double Y(double p) => h - 8 - (p - low) / (high - low) * (h - 16);
        var line = new Pen(Palette.Brush(Palette.Readable(Palette.Panel, Palette.Theme.Accent, Palette.PanelText)), 2);
        for (var t = 1; t < ticks; t++)
            g.DrawLine(line, new Point(X((t - 1) * 20), Y(pitches[t - 1])), new Point(X(t * 20), Y(pitches[t])));
        g.DrawLine(line, new Point(X((ticks - 1) * 20), Y(pitches[^1])), new Point(X(total), Y(pitches[^1])));   // (its last tick)
        // C-4, the note it is played at, faintly
        g.DrawLine(new Pen(Palette.Brush(Palette.Mix(Palette.Panel, Palette.PanelText, 0.2)), 1, new DashStyle([4, 4], 0)), new Point(0, Y(0)), new Point(w, Y(0)));

        var label = new FormattedText($"{total:0} ms   pitch {pitches[0]:+0;-0;0} → {pitches[^1]:+0;-0;0} semitones",
            System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, Typeface.Default, 11, Palette.Brush(Palette.PanelDim));
        g.DrawText(label, new Point(8, 5));
    }
}
