using Avalonia;
using Nova68.Host;

namespace Nova68.Editor;

internal static class Program
{
    // Nova68 [files…]                  the editor
    // Nova68 --machine program.n68     the machine on its own (the editor starts this when you run)
    // Nova68 --tests source.s          the tests of its routines, a line of JSON each (Build → Run Tests)
    [STAThread]
    public static int Main(string[] args)
    {
        if (args.Length > 0 && args[0] == "--machine")
            return MachineRunner.Run(args[1..]);
        if (args.Length > 1 && args[0] == "--tests")
            return RoutineTestProcess.Run(args[1]);

        BuildAvaloniaApp().StartWithClassicDesktopLifetime(args);
        return 0;
    }

    public static AppBuilder BuildAvaloniaApp() =>
        AppBuilder.Configure<App>()
            .UsePlatformDetect()
            .WithInterFont()
            .LogToTrace();
}
