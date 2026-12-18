using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;

namespace Nova68.Editor;

/// <summary>
/// A window's menus in the Mac's menu bar, which shows those of the window in front: made from MenuItems as a window
/// would have them, each submenu made again from them as it opens, so that what is ticked, what can be chosen and
/// what a submenu holds (Open Recent) are as they are then (<paramref name="update"/> of <see cref="Use"/> first, to
/// set them). An item acts by its Command, or else as if it were clicked (its Click). Its key: one with Cmd is the
/// menu bar's (the window does not take it as well); another (a letter for a tool, F5) stays the window's, written
/// after the item's name, as is one of punctuation, whose character depends on the keyboard's layout.
/// </summary>
public static class MacMenus
{
    public static bool Mac => OperatingSystem.IsMacOS();

    /// <summary>On a Mac, <paramref name="items"/> as the window's menus in the menu bar (elsewhere nothing).</summary>
    public static void Use(Window window, IEnumerable<object?> items, Action? update = null)
    {
        if (!Mac) return;
        update?.Invoke();
        var bar = new NativeMenu();
        foreach (var item in items.OfType<MenuItem>())
            bar.Add(new NativeMenuItem(Plain(item.Header)) { Menu = Submenu(item, update) });
        NativeMenu.SetMenu(window, bar);
    }

    /// <summary>On a Mac, a window with no menus of its own: File → Close (⌘W) in the menu bar while it is in front
    /// (else the bar would have the application's menu only).</summary>
    public static void UseClose(Window window) =>
        Use(window, [new MenuItem { Header = "_File", Items = { Item("Close", window.Close, Key.W, KeyModifiers.Meta) } }]);

    /// <summary>A menu's item that runs <paramref name="run"/>, its key shown (and the menu bar's, with Cmd).</summary>
    public static MenuItem Item(string header, Action run, Key key = Key.None, KeyModifiers mods = KeyModifiers.None) =>
        new() { Header = header, Command = new Command(run), InputGesture = key == Key.None ? null : new KeyGesture(key, mods) };

    /// <summary>Whether the menu bar takes a key of <paramref name="e"/>'s (Cmd and a key that is not punctuation),
    /// so that a window with its menus there leaves it alone: a menu's key is not to act twice.</summary>
    public static bool TakesKey(KeyEventArgs e) => Mac && e.KeyModifiers.HasFlag(KeyModifiers.Meta) && !WindowsKey(e.Key);

    // A MenuItem's submenu, made again from its items each time it opens
    private static NativeMenu Submenu(MenuItem item, Action? update)
    {
        var menu = new NativeMenu();
        Fill(menu, item, update);
        menu.NeedsUpdate += (_, _) =>
        {
            update?.Invoke();
            Fill(menu, item, update);
        };
        return menu;
    }

    private static void Fill(NativeMenu menu, MenuItem from, Action? update)
    {
        menu.Items.Clear();
        foreach (var o in from.Items)
        {
            if (o is Separator) menu.Add(new NativeMenuItemSeparator());
            else if (o is MenuItem { IsVisible: true } item) menu.Add(Native(item, update));
        }
    }

    private static NativeMenuItem Native(MenuItem item, Action? update)
    {
        var gesture = item.InputGesture;
        var own = gesture is { } g && g.KeyModifiers.HasFlag(KeyModifiers.Meta) && !WindowsKey(g.Key);
        var native = new NativeMenuItem(Plain(item.Header) + (gesture is not null && !own ? $"  ({Say(gesture)})" : ""))
        {
            Gesture = own ? gesture : null,
            IsEnabled = item.IsEnabled,
            ToggleType = item.ToggleType,
            IsChecked = item.IsChecked,
        };
        if (item.Items.Count > 0) native.Menu = Submenu(item, update);
        else if (!item.IsEnabled) { }                   // (a command would make it enabled again)
        else if (item.Command is not null) native.Command = item.Command;
        else native.Click += (_, _) => item.RaiseEvent(new RoutedEventArgs(MenuItem.ClickEvent));
        return native;
    }

    /// <summary>A key that is punctuation, whose character depends on how the keyboard is laid out: a Mac's menu bar
    /// would show and take it as another (a Swedish one's Cmd+/ as ⌘´), so it stays the window's.</summary>
    public static bool WindowsKey(Key key) => key.ToString().StartsWith("Oem", StringComparison.Ordinal);

    /// <summary>A key as a Mac writes it: ⌘/, ⇧⌘S, F5.</summary>
    public static string Say(KeyGesture g) =>
        (g.KeyModifiers.HasFlag(KeyModifiers.Control) ? "⌃" : "") + (g.KeyModifiers.HasFlag(KeyModifiers.Alt) ? "⌥" : "")
        + (g.KeyModifiers.HasFlag(KeyModifiers.Shift) ? "⇧" : "") + (g.KeyModifiers.HasFlag(KeyModifiers.Meta) ? "⌘" : "")
        + g.Key switch
        {
            Key.Oem2 => "/", Key.OemOpenBrackets => "[", Key.OemCloseBrackets => "]", Key.OemPlus => "+", Key.OemMinus => "−",
            Key.OemPeriod => ".", Key.OemComma => ",", Key.OemSemicolon => ";", Key.OemQuotes => "'",
            Key.D0 => "0", Key.Escape => "Esc", Key.Space => "Space", Key.Enter => "Return",
            var k => k.ToString(),
        };

    /// <summary>A menu's header without its keys' marks (_File), a __ a _ again.</summary>
    public static string Plain(object? header) =>
        ((header as string) ?? "").Replace("__", "\u0001").Replace("_", "").Replace('\u0001', '_');
}
