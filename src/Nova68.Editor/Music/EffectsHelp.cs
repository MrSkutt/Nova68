using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;

namespace Nova68.Editor.Music;

/// <summary>
/// What every effect of the ROM's player does, in a few words each: the manual's tables (Getting started: The effects) made short,
/// for Help → Effects, a window to keep beside the pattern while one writes. A test holds the two to the same effects.
/// </summary>
public static class TrackerEffects
{
    public const string Lead =
        "An effect is a letter or a digit and two hex digits in a cell's last column: A04. Below xx is the whole parameter, x and y " +
        "its two digits. \"Each tick\" is every tick of the row but the first (at speed 6 five times a row). An effect lasts for its " +
        "row only: a slide or a vibrato that goes on is written on each row.";

    public static readonly (string Title, (string Code, string Does)[] Rows)[] Groups =
    [
        ("The pitch",
        [
            ("0xy", "Arpeggio: the note, x semitones up, y semitones up, a tick each. 047 a major chord, 037 a minor one"),
            ("1xx", "Slides the pitch up, xx sixteenths of a semitone each tick (110: a semitone a tick)"),
            ("2xx", "Slides it down as much"),
            ("3xx", "Slides to the row's note, which is not struck. 300 goes on at the speed before"),
            ("4xy", "Vibrato: x how fast, y how deep (eighths of a semitone). A 0 keeps what the channel had"),
            ("Jxy", "An arpeggio counted from where the note began. Jx0: the note and x up; Jxy: the note, x up, y up, an octave up"),
            ("E1y, E2y", "A fine slide up, or down: y sixteenths of a semitone, once"),
            ("E3y", "E31: the slides of 3 and 5 go in whole semitones. E30: smoothly again"),
            ("E4y", "The vibrato's wave: 0 a sine, 1 a ramp down, 2 a square (4–6: going on where it was at a new note)"),
            ("E5y", "Tunes the row's note: 1–7 so many eighths of a semitone up, 8–F down"),
        ]),
        ("The volume",
        [
            ("Cxx", "The volume, 00–40, as the volume column sets it"),
            ("Axy", "Slides the volume: up by x each tick, or (x a 0) down by y"),
            ("5xy", "Goes on with the slide of 3, and slides the volume as Axy"),
            ("6xy", "Goes on with the vibrato of 4, and slides the volume as Axy"),
            ("7xy", "Tremolo: the volume wavers, x how fast, y how deep"),
            ("E7y", "The tremolo's wave, as E4y"),
            ("EAy, EBy", "The volume up, or down, by y, once"),
            ("Txy", "Tremor: the note sounds for x + 1 ticks and is silent for y + 1, round and round"),
            ("Vxx", "The whole song's volume, 00–40"),
            ("Wxy", "Slides the whole song's volume: up by x each tick, or down by y"),
            ("Xxx", "Accents the row's note, louder and brighter. X00: as much as its instrument says; otherwise xx of FF"),
        ]),
        ("The sound",
        [
            ("Gxx", "The filter's cut-off, 00 (20 Hz) to FF (18 000 Hz). Without a filter the instrument gets a low-pass"),
            ("Hxx", "The filter's resonance, 00 (none) to FF (98 %)"),
            ("Ixx", "The pulse wave's width: 00 is 1 %, 80 a square wave, FF 99 %"),
            ("8xx", "The place between the speakers: 00 left, 80 the middle, FF right"),
            ("Pxy", "Slides the place: to the right by x each tick, or to the left by y"),
            ("9xx", "A sample starts xx · 256 samples in"),
            ("Lxx", "An envelope drawn in points goes on from its tick xx"),
            ("E0y", "E00 turns the Amiga's \"LED\" filter on (a low-pass at 3.3 kHz over every channel), E01 off"),
        ]),
        ("The notes",
        [
            ("Kxx", "Lets go of the note, as === does: K00 at the row, otherwise on tick xx of it"),
            ("ECy", "Cuts the note: silent from tick y"),
            ("EDy", "The row's note comes late, on tick y. ED1 and ED2 on every other row are a swing"),
            ("E9y", "Strikes the note again every y ticks"),
            ("Rxy", "Strikes it again every y ticks, its volume changed by x each time: 1–5 down by 1, 2, 4, 8, 16; 6 two thirds; 7 a half; " +
                    "9–D up by 1, 2, 4, 8, 16; E one and a half; F twice"),
            ("Zxx", "Holds the note into the next, which is slid to and not struck, as a 303 slides. Z00: in its instrument's time; otherwise xx ms"),
        ]),
        ("The song",
        [
            ("Fxx", "01–1F: the speed, the ticks a row. 20–FF: the tempo"),
            ("Bxx", "After this row the song goes on at position xx of the order list"),
            ("Dxx", "After this row the song goes on at the next position, from its row xx (in decimal: D16 is row 16)"),
            ("E6y", "E60 marks a row; E6y further down plays from that row again, y times more"),
            ("EEy", "The row is played y times more before the next"),
            ("Sxx", "A marker for a program to see pass (TRACKSYNC() in Basic, ROM_MUSICSYNC in assembler). Nothing is heard"),
        ]),
    ];
}

/// <summary>Help → Effects: the table, in a window that stays open beside the tracker's.</summary>
public sealed class EffectsWindow : Window
{
    public EffectsWindow()
    {
        Title = "Effects";
        Width = 660;
        Height = 640;
        MinWidth = 420;
        MinHeight = 240;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;

        var mono = new FontFamily("Menlo, Consolas, DejaVu Sans Mono, monospace");
        var rows = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*"), Margin = new Thickness(16, 12, 16, 16) };
        int at = 0;
        void Add(Control c, int column, int span = 1)
        {
            while (rows.RowDefinitions.Count <= at) rows.RowDefinitions.Add(new RowDefinition(GridLength.Auto));
            Grid.SetRow(c, at);
            Grid.SetColumn(c, column);
            Grid.SetColumnSpan(c, span);
            rows.Children.Add(c);
        }

        Add(new TextBlock { Text = TrackerEffects.Lead, TextWrapping = TextWrapping.Wrap, FontSize = 12.5, Opacity = 0.85 }, 0, 2);
        at++;
        foreach (var (title, effects) in TrackerEffects.Groups)
        {
            Add(new TextBlock { Text = title, FontWeight = FontWeight.Bold, FontSize = 14, Margin = new Thickness(0, 14, 0, 4) }, 0, 2);
            at++;
            foreach (var (code, does) in effects)
            {
                Add(new TextBlock
                {
                    Text = code, FontFamily = mono, FontWeight = FontWeight.Bold, FontSize = 13,
                    Margin = new Thickness(0, 2, 16, 2), VerticalAlignment = VerticalAlignment.Top,
                }, 0);
                Add(new TextBlock { Text = does, TextWrapping = TextWrapping.Wrap, FontSize = 13, Margin = new Thickness(0, 2, 0, 2) }, 1);
                at++;
            }
        }
        Content = new ScrollViewer { Content = rows, HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Disabled };
    }
}
