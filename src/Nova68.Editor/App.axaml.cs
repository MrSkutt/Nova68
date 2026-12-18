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
            desktop.MainWindow = new MainWindow(desktop.Args ?? []);
        base.OnFrameworkInitializationCompleted();
    }
}
