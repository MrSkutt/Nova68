using System;
using System.Linq;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Markup.Xaml;

namespace Nova68.Editor;

public partial class App : Application
{
    public override void Initialize()
    {
        AvaloniaXamlLoader.Load(this);
        // A Mac's application menu: About Nova 68 first (Avalonia adds Services, Hide and Quit under it). Here, before
        // Avalonia exports the menu bar the first time: it takes the application's menu then, and keeps it.
        if (OperatingSystem.IsMacOS())
        {
            MacWindow.LeaveOutEditExtras();
            var about = new NativeMenuItem("About Nova 68");
            about.Click += (_, _) => ((ApplicationLifetime as IClassicDesktopStyleApplicationLifetime)?.MainWindow as MainWindow)?.About();
            NativeMenu.SetMenu(this, new NativeMenu { about });
        }
    }

    public override void OnFrameworkInitializationCompleted()
    {
        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            var args = desktop.Args ?? [];
            if (args.Length > 0 && args[0] == "--tracker") desktop.MainWindow = TrackerAlone(args[1..]);
            else desktop.MainWindow = new MainWindow(args);
        }
        base.OnFrameworkInitializationCompleted();
    }

    /// <summary>The tracker without the editor (<c>--tracker</c>, and a song or a module to open): its window is the
    /// app's, in the editor's theme and with its project folder as the place songs are looked for; closing it ends the
    /// app. The message, and no window, if the sound cannot be started.</summary>
    private static Window? TrackerAlone(string[] args)
    {
        var settings = Settings.Load();
        Palette.Apply(Themes.ByName(settings.Theme));
        Music.Workspace.ProjectFolder = settings.ProjectFolder;
        try
        {
            var tracker = new Music.TrackerWindow();
            if (args.FirstOrDefault(System.IO.File.Exists) is { } song)
                tracker.Opened += (_, _) => _ = tracker.LoadFile(System.IO.Path.GetFullPath(song));
            return tracker;
        }
        catch (Exception e) when (e is InvalidOperationException or DllNotFoundException or System.IO.IOException)
        {
            Console.Error.WriteLine($"Cannot start the tracker: {e.Message}");
            Avalonia.Threading.Dispatcher.UIThread.Post(() => (Current?.ApplicationLifetime as IClassicDesktopStyleApplicationLifetime)?.Shutdown(1));
            return null;
        }
    }
}
