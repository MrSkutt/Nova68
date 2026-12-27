using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Kits = Nova68.Music.Kits;

namespace Nova68.Editor.Music;

// Drum kits: an instrument of up to 16 sounds, note C-2 its first, C#2 its second … (Nova68.Music.Kits). On the
// instrument page a kit shows its sounds as a drum machine's pads, 4 × 4 with the first at the bottom left as a
// Maschine's; the pad chosen is the sound the page's knobs and boxes make (CurrentInstrument), its name, its short
// name (the pattern shows it for its notes), and the note it sounds at beside them.
public partial class TrackerWindow
{
    private int _kitSound;                                  // the kit's sound the page shows (from 0)
    private Border? _kitPanel;
    private readonly List<(Border Pad, TextBlock Short, TextBlock Name)> _kitPads = [];
    private TextBox? _kitName, _soundName, _soundShort;
    private TextBlock? _soundNote, _soundChoke, _kitHeading;
    private DispatcherTimer? _kitRelease;

    /// <summary>The song's instrument chosen: a kit itself, not the sound of it that the page shows.</summary>
    private TrackerInstrument? SongInstrument =>
        Pattern.Instrument >= 1 && Pattern.Instrument <= _song.Instruments.Count ? _song.Instruments[Pattern.Instrument - 1] : null;

    /// <summary>The instrument the page makes: the instrument chosen, or of a kit the sound chosen of it.</summary>
    private TrackerInstrument? CurrentInstrument =>
        SongInstrument is { IsKit: true } kit ? kit.Kit![Math.Clamp(_kitSound, 0, kit.Kit.Count - 1)].Sound : SongInstrument;

    private TrackerKitSound? CurrentKitSound =>
        SongInstrument is { IsKit: true } kit ? kit.Kit![Math.Clamp(_kitSound, 0, kit.Kit.Count - 1)] : null;

    // The pads, the kit's name and the sound's, at the top of the instrument page (seen for a kit only)
    private void BuildKitPanel(StackPanel front)
    {
        var row = new WrapPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 10, 0, 0) };
        _kitPanel = new Border { Child = row, IsVisible = false };
        front.Children.Add(_kitPanel);

        var padsCard = SynthLook.Section(row, "Kit", 372);
        var grid = new Grid { RowDefinitions = new RowDefinitions("*,*,*,*"), ColumnDefinitions = new ColumnDefinitions("*,*,*,*") };
        for (var i = 0; i < Kits.MaxSounds; i++)
        {
            var shortText = new TextBlock { FontFamily = SynthLook.Mono, FontSize = 15, FontWeight = FontWeight.Bold, HorizontalAlignment = HorizontalAlignment.Center };
            var nameText = new TextBlock { FontSize = 9, HorizontalAlignment = HorizontalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis };
            var pad = new Border
            {
                Height = 54, Margin = new Thickness(3), CornerRadius = new CornerRadius(4), BorderThickness = new Thickness(2),
                Child = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Children = { shortText, nameText } },
                Cursor = new Cursor(StandardCursorType.Hand),
            };
            var sound = i;
            pad.PointerPressed += (_, e) =>
            {
                e.Handled = true;
                ChooseKitSound(sound, play: true);
            };
            // WAV files dropped on a pad: one its sound, several each on the pad its name says
            DragDrop.SetAllowDrop(pad, true);
            pad.AddHandler(DragDrop.DragOverEvent, (_, e) =>
            {
                e.DragEffects = DroppedSamples(e).Count > 0 ? DragDropEffects.Copy : DragDropEffects.None;
                e.Handled = true;
            });
            pad.AddHandler(DragDrop.DropEvent, (_, e) =>
            {
                e.Handled = true;
                var files = DroppedSamples(e);
                if (files.Count > 0) PutSamples(files, sound);
            });
            Grid.SetRow(pad, 3 - i / 4);                    // (pad 1 at the bottom left, as a Maschine's)
            Grid.SetColumn(pad, i % 4);
            grid.Children.Add(pad);
            _kitPads.Add((pad, shortText, nameText));
        }
        padsCard.Children.Add(grid);
        padsCard.Children.Add(SynthLook.Printed("A note of the kit chooses its sound: C-2 the first pad, C#2 the second … " +
                                                "D#3 the 16th (with the octave at 2: Z–M and Q–R), as a Maschine's pads in MIDI mode. " +
                                                "Drop WAV files on a pad: one is its sound, several go each on the pad its name says.", 9.5, dim: true));

        var soundCard = SynthLook.Section(row, "Sound", 300);
        _kitHeading = new TextBlock { FontFamily = SynthLook.Mono, FontSize = 11, Foreground = new SolidColorBrush(SynthLook.Phosphor) };
        soundCard.Children.Add(_kitHeading);
        // (told of the text a moment after it is shown: not a change, then, nor a step to undo)
        TextBox Box(string label, Func<string?> now, Action<string> set, int max = 40)
        {
            soundCard.Children.Add(SynthLook.Printed(label, 9.5, dim: true));
            var box = new TextBox { FontFamily = SynthLook.Mono, MaxLength = max };
            box.TextChanged += (_, _) => { if (!_loading && (box.Text ?? "") != (now() ?? "")) set(box.Text ?? ""); };
            soundCard.Children.Add(box);
            return box;
        }
        _kitName = Box("KIT", () => SongInstrument?.Name, text => EditKit("kit name", (kit, _) => kit.Name = text, refreshList: true));
        _soundName = Box("SOUND", () => CurrentKitSound?.Name, text => EditKit("sound name", (_, s) => s.Name = s.Sound.Name = text));
        _soundShort = Box("SHORT NAME (THE PATTERN SHOWS IT)", () => CurrentKitSound?.Short, text => EditKit("short", (_, s) => s.Short = text.ToUpperInvariant()), max: 3);
        soundCard.Children.Add(SynthLook.Printed("NOTE IT SOUNDS AT", 9.5, dim: true));
        var noteRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4 };
        _soundNote = new TextBlock { FontFamily = SynthLook.Mono, FontSize = 15, Width = 46, VerticalAlignment = VerticalAlignment.Center };
        noteRow.Children.Add(_soundNote);
        foreach (var (text, by) in new[] { ("−12", -12), ("−1", -1), ("+1", 1), ("+12", 12) })
        {
            var b = new Button { Content = text, Classes = { "amos-button" }, Focusable = false, Padding = new Thickness(6, 2) };
            b.Click += (_, _) =>
            {
                EditKit("note", (_, s) => s.Note = Math.Clamp(s.Note + by, 1, 119));
                ChooseKitSound(_kitSound, play: true);
            };
            noteRow.Children.Add(b);
        }
        soundCard.Children.Add(noteRow);
        soundCard.Children.Add(SynthLook.Printed("CHOKE GROUP (A SOUND OF IT CUTS THE OTHERS)", 9.5, dim: true));
        var chokeRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4 };
        _soundChoke = new TextBlock { FontFamily = SynthLook.Mono, FontSize = 15, Width = 46, VerticalAlignment = VerticalAlignment.Center };
        ToolTip.SetTip(_soundChoke, "Sounds in the same group cut each other, as a drum machine's: the closed hi-hat cuts the open one");
        chokeRow.Children.Add(_soundChoke);
        foreach (var (text, by) in new[] { ("−", -1), ("+", 1) })
        {
            var b = new Button { Content = text, Classes = { "amos-button" }, Focusable = false, Padding = new Thickness(8, 2) };
            b.Click += (_, _) => EditKit("choke", (_, s) => s.Sound.Choke = Math.Clamp(s.Sound.Choke + by, 0, Kits.ChokeGroups));
            chokeRow.Children.Add(b);
        }
        soundCard.Children.Add(chokeRow);
        var more = new WrapPanel { Orientation = Orientation.Horizontal, ItemSpacing = 4, LineSpacing = 4, Margin = new Thickness(0, 6, 0, 0) };
        var add = new Button { Content = "+ SOUND", Classes = { "amos-button" }, Focusable = false };
        add.Click += (_, _) => AddKitSound();
        var remove = new Button { Content = "− SOUND", Classes = { "amos-button" }, Focusable = false };
        remove.Click += (_, _) => RemoveKitSound();
        var samples = new Button { Content = "SAMPLES…", Classes = { "amos-button" }, Focusable = false };
        ToolTip.SetTip(samples, "WAV files for the pads: one is the chosen pad's sound, several go each on the pad its name says (a kick on 1, a snare on 3, a closed hat on 7 …)");
        samples.Click += async (_, _) => await ChooseSamplesAsync();
        more.Children.Add(add);
        more.Children.Add(remove);
        more.Children.Add(samples);
        soundCard.Children.Add(more);
        soundCard.Children.Add(SynthLook.Printed("The knobs below make the sound chosen; the library's Replace puts an instrument in its place.", 9.5, dim: true));
        _instrumentRefresh.Add(RefreshKitPanel);
    }

    private void RefreshKitPanel()
    {
        if (_kitPanel is null) return;
        var kit = SongInstrument is { IsKit: true } k ? k : null;
        _kitPanel.IsVisible = kit is not null;
        if (kit is null) return;
        _kitSound = Math.Clamp(_kitSound, 0, kit.Kit!.Count - 1);
        var lit = new SolidColorBrush(SynthLook.Led);
        for (var i = 0; i < _kitPads.Count; i++)
        {
            var (pad, shortText, nameText) = _kitPads[i];
            var has = i < kit.Kit.Count;
            pad.Opacity = has ? 1 : 0.35;
            pad.Background = new SolidColorBrush(has ? Color.Parse("#30343A") : Color.Parse("#1E2024"));
            pad.BorderBrush = i == _kitSound ? lit : new SolidColorBrush(Color.Parse("#11131A"));
            shortText.Text = has ? (kit.Kit[i].Short is { Length: > 0 } s ? s : $"{i + 1}") : "";
            shortText.Foreground = i == _kitSound ? lit : new SolidColorBrush(SynthLook.Print);
            nameText.Text = has ? kit.Kit[i].Name : "";
            nameText.Foreground = new SolidColorBrush(SynthLook.PrintDim);
        }
        var sound = kit.Kit[_kitSound];
        _kitHeading!.Text = $"KIT {Pattern.Instrument:X2} · PAD {_kitSound + 1} · {TrackerCell.NoteName(Kits.FirstNote + _kitSound)} IN THE PATTERN";
        _kitName!.Text = kit.Name;
        _soundName!.Text = sound.Name;
        _soundShort!.Text = sound.Short;
        _soundNote!.Text = TrackerCell.NoteName(sound.Note);
        _soundChoke!.Text = sound.Sound.Choke > 0 ? $"{sound.Sound.Choke}" : "OFF";
    }

    // A pad clicked (or struck): its sound shown on the page, and heard
    private void ChooseKitSound(int sound, bool play)
    {
        if (SongInstrument is not { IsKit: true } kit || sound >= kit.Kit!.Count) return;
        _kitSound = sound;
        RefreshInstrumentPanel();
        if (!play) return;
        var channel = Pattern.CursorChannel + 1;
        TryEngine(() => ChiptuneSynth.TrackPreview(_song, Pattern.Instrument, Kits.FirstNote + sound, channel));
        _kitRelease?.Stop();
        _kitRelease = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(700) };
        _kitRelease.Tick += (_, _) =>
        {
            _kitRelease?.Stop();
            ChiptuneSynth.TrackPreviewRelease(channel);
        };
        _kitRelease.Start();
    }

    // A change to the kit or to its sound chosen, one step to undo (the same box typed in on: the same step)
    private void EditKit(string key, Action<TrackerInstrument, TrackerKitSound> change, bool refreshList = false)
    {
        if (_loading || SongInstrument is not { IsKit: true } kit || CurrentKitSound is not { } sound) return;
        PushUndo($"kit:{Pattern.Instrument}:{_kitSound}:{key}");
        change(kit, sound);
        TryEngine(() => ChiptuneSynth.TrackInstrumentChanged(Heard, Pattern.Instrument));
        if (refreshList) RefreshInstrumentList();
        RefreshKitPanel();
        SongChanged();
    }

    private void AddKitSound()
    {
        if (SongInstrument is not { IsKit: true } kit) return;
        if (kit.Kit!.Count >= Kits.MaxSounds)
        {
            SetStatus($"A kit has {Kits.MaxSounds} sounds at most");
            return;
        }
        PushUndo();
        var n = kit.Kit.Count + 1;
        kit.Kit.Add(NewKitSound(n));
        _kitSound = kit.Kit.Count - 1;
        RefreshInstrumentPanel();
        SongChanged();
    }

    private void RemoveKitSound()
    {
        if (SongInstrument is not { IsKit: true } kit || kit.Kit!.Count <= 1) return;
        PushUndo();
        kit.Kit.RemoveAt(_kitSound);
        _kitSound = Math.Min(_kitSound, kit.Kit.Count - 1);
        RefreshInstrumentPanel();
        SongChanged();
        SetStatus("The sounds after it are a pad down now: their notes in the pattern play the sound that took their place");
    }

    // A new sound for pad n: a short sine with its pitch falling (a tom), to be made into what it is to be
    private static TrackerKitSound NewKitSound(int n) => new()
    {
        Name = $"Sound {n}", Short = $"{n}", Note = 48,
        Sound = new TrackerInstrument
        {
            Name = $"Sound {n}", Wave = "Sine", Volume = 0.5, Attack = 0, Decay = 250, Sustain = 0, Release = 60,
            Table = ["+7", "+4", "+2", "+1", "0"],
        },
    };

    /// <summary>A new kit of one sound: the first pad's.</summary>
    private void InstNewKit_OnClick(object? sender, RoutedEventArgs e)
    {
        var first = NewKitSound(1);
        first.Name = first.Sound.Name = "Kick";
        first.Short = "BD";
        first.Note = 36;
        var kit = InstrumentLibrary.Copy(first.Sound);
        kit.Name = "Kit " + (_song.Instruments.Count + 1);
        kit.Kit = [first];
        _kitSound = 0;
        AddInstrument(kit);
        SetStatus("A kit of one sound: + SOUND adds the next pad's, the library (Kits) has ready-made ones");
    }

    // ── Samples as a kit's sounds ────────────────────────────────────

    private static List<string> DroppedSamples(DragEventArgs e) =>
        e.DataTransfer.TryGetFiles()?.Select(f => f.TryGetLocalPath()).OfType<string>()
            .Where(p => Path.GetExtension(p).Equals(KitSamples.Extension, StringComparison.OrdinalIgnoreCase)).ToList() ?? [];

    private async Task ChooseSamplesAsync()
    {
        if (SongInstrument is not { IsKit: true }) return;
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Samples for the Kit",
            AllowMultiple = true,
            SuggestedStartLocation = await Workspace.StartFolderAsync(StorageProvider, WorkspaceFolder.Sound, "Samples"),
            FileTypeFilter = [new FilePickerFileType("WAV files") { Patterns = ["*.wav"] }],
        });
        var paths = files.Select(f => f.TryGetLocalPath()).OfType<string>().ToList();
        if (paths.Count > 0) PutSamples(paths, _kitSound);
    }

    // Samples for the kit's pads: one on the pad given, several each on the pad its name says (KitSamples.Arrange); a
    // pad beyond its sounds makes them that many, those between silent
    private void PutSamples(List<string> files, int pad)
    {
        if (SongInstrument is not { IsKit: true } kit) return;
        List<(int Pad, string File, string Short)> placed;
        if (files.Count == 1)
        {
            // (the pad's short name kept, as it says what it is there for; a pad with none: the file's)
            var keep = pad < kit.Kit!.Count && kit.Kit[pad].Short is { Length: > 0 } had ? had : KitSamples.PadFor(files[0], new HashSet<int>()).Short;
            placed = [(pad, files[0], keep)];
        }
        else placed = KitSamples.Arrange(files);
        PushUndo();
        foreach (var (at, file, shortName) in placed)
        {
            while (kit.Kit!.Count <= at) kit.Kit.Add(SilentSound());
            kit.Kit[at] = KitSamples.Sound(file, shortName);
            SampleBank.Forget(file);
        }
        _kitSound = placed[0].Pad;
        TryEngine(() => ChiptuneSynth.TrackInstrumentChanged(Heard, Pattern.Instrument));
        RefreshInstrumentPanel();
        SongChanged();
        SetStatus(placed.Count == 1
            ? $"Pad {placed[0].Pad + 1}: {Path.GetFileName(placed[0].File)} (copied beside the song when it is saved)"
            : $"{placed.Count} samples on the pads their names say (copied beside the song when it is saved)" +
              (files.Count > placed.Count ? $"; {files.Count - placed.Count} more than the pads" : ""));
        ChooseKitSound(_kitSound, play: true);
    }

    // A pad of a kit with nothing on it yet
    private static TrackerKitSound SilentSound() => new()
    {
        Name = "", Short = "", Note = 60, Sound = new TrackerInstrument { Name = "", Wave = "Sine", Volume = 0 },
    };

    // Instrument → New Kit from a Folder of Samples…: its WAV files (and its folders', a library's kinds of drum) as a
    // kit, each on the pad its name says, 16 at the most
    private async void InstKitFromFolder_OnClick(object? sender, RoutedEventArgs e)
    {
        var folders = await StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = "A Folder of Samples for a Kit",
            SuggestedStartLocation = await Workspace.StartFolderAsync(StorageProvider, WorkspaceFolder.Sound, "Samples"),
        });
        if (folders.Count == 0 || folders[0].TryGetLocalPath() is not { } folder) return;
        var files = KitSamples.FilesIn(folder);
        if (files.Count == 0)
        {
            SetStatus($"No WAV files in {Path.GetFileName(folder)}");
            return;
        }
        var placed = KitSamples.Arrange(files);
        var sounds = new List<TrackerKitSound>();
        foreach (var (pad, file, shortName) in placed)
        {
            while (sounds.Count < pad) sounds.Add(SilentSound());
            sounds.Add(KitSamples.Sound(file, shortName));
        }
        var kit = InstrumentLibrary.Copy(sounds[placed[0].Pad].Sound);
        kit.Name = Path.GetFileName(folder.TrimEnd(Path.DirectorySeparatorChar));
        kit.Kit = sounds;
        _kitSound = placed[0].Pad;
        AddInstrument(kit);
        SetStatus($"The kit {kit.Name}: {placed.Count} of its {files.Count} samples on the pads their names say " +
                  "(copied beside the song when it is saved)");
    }

    // Instrument → New Kit from a Maschine Kit…: a Maschine kit's pads (.mxgrp, an expansion's Groups/Kits) as a kit,
    // in their order, each playing its sample from the expansion's Samples folder
    private async void InstKitFromMaschine_OnClick(object? sender, RoutedEventArgs e)
    {
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "A Maschine Kit",
            SuggestedStartLocation = await Workspace.StartFolderAsync(StorageProvider, WorkspaceFolder.Sound, "Samples"),
            FileTypeFilter = [new FilePickerFileType("Maschine kits") { Patterns = ["*" + MaschineKits.Extension] }],
        });
        if (files.Count > 0 && files[0].TryGetLocalPath() is { } path) MakeMaschineKit(path);
    }

    /// <summary>A kit of a Maschine kit's pads, added to the song (as Instrument → New Kit from a Maschine Kit…).</summary>
    public void MakeMaschineKit(string path)
    {
        List<MaschineKits.Pad> pads;
        bool whole;
        try
        {
            pads = MaschineKits.Read(path, out whole);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            SetStatus($"{Path.GetFileName(path)}: {ex.Message}");
            return;
        }
        if (!pads.Any(p => p.Sample is not null || p.Synth))
        {
            SetStatus($"{Path.GetFileName(path)}: no pads found in it (not a Maschine kit, or one of another kind)");
            return;
        }
        List<TrackerKitSound>? ready = null;
        try
        {
            ready = InstrumentLibrary.Load(Path.Combine(InstrumentLibrary.Folder, "Kits", "808 Style.amosinst")).Kit;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Text.Json.JsonException) { }
        var (sounds, standIns, silent) = MaschineKits.Sounds(pads, ready);
        var kit = InstrumentLibrary.Copy(sounds[0].Sound);
        kit.Name = Path.GetFileNameWithoutExtension(path);
        kit.Kit = sounds;
        _kitSound = 0;
        AddInstrument(kit);
        var said = whole ? $"The kit {kit.Name}: its pads as in Maschine" : $"The kit {kit.Name}: its samples in their order (its pads could not all be read)";
        if (standIns.Count > 0) said += $"; Maschine's drum synths played by the 808 kit's: {string.Join(", ", standIns)}";
        if (silent.Count > 0) said += $"; silent: {string.Join(", ", silent)}";
        SetStatus(said + " (the samples copied beside the song when it is saved)");
    }

    // A kit chosen: the octave 2, so that the note keys play its pads (Z the first, C-2)
    private void KitOctave()
    {
        if (SongInstrument is not { IsKit: true } || Pattern.Octave == 2) return;
        OctaveBox.Value = 2;                        // (the box sets the pattern's octave)
        SetStatus("A kit: Z–M and Q–R play its sounds (the octave set to 2)");
    }

    // What the pattern shows for a note of a kit: its sound's short name (?? beyond its sounds); null: the note
    private string? KitLabel(int instrument, int note)
    {
        if (note < 0 || instrument < 1 || instrument > _song.Instruments.Count || _song.Instruments[instrument - 1] is not { IsKit: true } kit)
            return null;
        var s = note - Kits.FirstNote;
        return s >= 0 && s < kit.Kit!.Count ? (kit.Kit[s].Short is { Length: > 0 } sh ? sh : $"{s + 1}").PadRight(3)[..3] : "?? ";
    }
}
