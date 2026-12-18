using System.Runtime.InteropServices;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Chrome;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Nova68.Editor;

// On a Mac: the menus in the Mac's own menu bar at the top of the screen (a NativeMenu made from the same menus,
// kept in step with them), and the window's title bar one with the editor's top bar: the window's buttons at its
// left, the file's name in its middle, its empty part dragging the window (a double-click zooms it). The menus'
// keys are the menu bar's own then, none bound in the window as well (else they would act twice); but a key that
// is a punctuation mark (/ [ + -) the menu bar would show and take as another on a keyboard laid out otherwise
// (a Swedish one's Cmd+/ as ⌘´), so those stay the window's, written after the item's name.
public sealed partial class MainWindow
{
    private static readonly bool Mac = OperatingSystem.IsMacOS();
    private readonly Dictionary<MenuItem, NativeMenuItem> _nativeItems = [];
    private readonly TextBlock _barTitle = new()
    {
        FontSize = 12.5, VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis, IsHitTestVisible = false, Margin = new Thickness(12, 0),
    };
    private Control? _barContent;

    private const double MacButtons = 78;               // room for the close, minimise and zoom buttons

    /// <summary>The menus in the menu bar, the title bar the top bar.</summary>
    private void UseMacMenuBar()
    {
        NativeMenu.SetMenu(this, ToNative(_menu.Items));
        ExtendClientAreaToDecorationsHint = true;
        ExtendClientAreaTitleBarHeightHint = 40;
        WindowDecorationProperties.SetElementRole(_toolbar, WindowDecorationsElementRole.TitleBar);
        Opened += (_, _) => MacWindow.CompactToolbar(this);
        PlaceMacButtons();
        PropertyChanged += (_, e) =>
        {
            if (e.Property == WindowStateProperty) PlaceMacButtons();
            else if (e.Property == TitleProperty) _barTitle.Text = Title;
        };
        _barTitle.Text = Title;
    }

    // The window's buttons are not there in full screen
    private void PlaceMacButtons()
    {
        if (_barContent is not null)
            _barContent.Margin = new Thickness(WindowState == WindowState.FullScreen ? 4 : MacButtons, 0, 0, 0);
    }

    /// <summary>The Mac's About Nova 68 (in the application's menu).</summary>
    public void About() => _ = ShowAbout();

    private NativeMenu ToNative(IEnumerable<object?> items)
    {
        var menu = new NativeMenu();
        foreach (var o in items)
        {
            if (o is Separator) menu.Add(new NativeMenuItemSeparator());
            else if (o is MenuItem item) menu.Add(ToNative(item));
        }
        return menu;
    }

    private NativeMenuItem ToNative(MenuItem item)
    {
        var punctuation = item.InputGesture is { } g && WindowsKey(g.Key);
        var native = new NativeMenuItem(Plain(item.Header) + (punctuation ? $"  ({Say(item.InputGesture!)})" : ""))
        {
            Gesture = punctuation ? null : item.InputGesture,
            Command = item.Command,
            IsEnabled = item.IsEnabled,
            ToggleType = item.ToggleType,
            IsChecked = item.IsChecked,
        };
        if (item.Items.Count > 0) native.Menu = ToNative(item.Items);
        _nativeItems[item] = native;
        return native;
    }

    /// <summary>The menu bar's item made as <paramref name="item"/> is now: ticked, enabled, its submenu.</summary>
    private void SyncNative(MenuItem item)
    {
        if (!_nativeItems.TryGetValue(item, out var native)) return;
        native.IsChecked = item.IsChecked;
        native.IsEnabled = item.IsEnabled;
        if (item.Items.Count > 0 || native.Menu is not null) native.Menu = ToNative(item.Items);
    }

    /// <summary>Whether a menu's key stays the window's on a Mac: a punctuation mark's, whose character depends
    /// on how the keyboard is laid out.</summary>
    private static bool WindowsKey(Key key) => key.ToString().StartsWith("Oem", StringComparison.Ordinal);

    // ⌘/ as a Mac writes it
    private static string Say(KeyGesture g) =>
        (g.KeyModifiers.HasFlag(KeyModifiers.Control) ? "⌃" : "") + (g.KeyModifiers.HasFlag(KeyModifiers.Alt) ? "⌥" : "")
        + (g.KeyModifiers.HasFlag(KeyModifiers.Shift) ? "⇧" : "") + (g.KeyModifiers.HasFlag(KeyModifiers.Meta) ? "⌘" : "")
        + g.Key switch
        {
            Key.Oem2 => "/", Key.OemOpenBrackets => "[", Key.OemCloseBrackets => "]", Key.OemPlus => "+", Key.OemMinus => "−",
            Key.OemPeriod => ".", Key.OemComma => ",", Key.OemSemicolon => ";", Key.OemQuotes => "'",
            var k => k.ToString(),
        };

    // A menu's header without its keys' marks (_File), a __ a _ again
    private static string Plain(object? header) =>
        ((header as string) ?? "").Replace("__", "\u0001").Replace("_", "").Replace('\u0001', '_');

    // Undo and Redo, which the menu bar takes before the text does: in the field typed in, else in the file
    private void Undo()
    {
        if (FocusManager?.GetFocusedElement() is TextBox box) box.Undo();
        else Active?.Editor.Undo();
    }

    private void Redo()
    {
        if (FocusManager?.GetFocusedElement() is TextBox box) box.Redo();
        else Active?.Editor.Redo();
    }
}

/// <summary>What Avalonia does not do for a Mac's window and menus, asked of AppKit itself.</summary>
internal static class MacWindow
{
    private const string ObjC = "/usr/lib/libobjc.A.dylib";
    [DllImport(ObjC)] private static extern IntPtr objc_getClass(string name);
    [DllImport(ObjC)] private static extern IntPtr sel_registerName(string name);
    [DllImport(ObjC, EntryPoint = "objc_msgSend")] private static extern IntPtr Send(IntPtr receiver, IntPtr selector);
    [DllImport(ObjC, EntryPoint = "objc_msgSend")] private static extern IntPtr Send(IntPtr receiver, IntPtr selector, IntPtr a);
    [DllImport(ObjC, EntryPoint = "objc_msgSend")] private static extern IntPtr Send(IntPtr receiver, IntPtr selector, long a);
    [DllImport(ObjC, EntryPoint = "objc_msgSend")] private static extern IntPtr Send(IntPtr receiver, IntPtr selector, IntPtr a, IntPtr b);
    [DllImport(ObjC, EntryPoint = "objc_msgSend")] private static extern void SendBool(IntPtr receiver, IntPtr selector, [MarshalAs(UnmanagedType.I1)] bool a);

    private static IntPtr Sel(string name) => sel_registerName(name);
    private static IntPtr Str(string s) => Send(objc_getClass("NSString"), Sel("stringWithUTF8String:"), Marshal.StringToCoTaskMemUTF8(s));

    /// <summary>
    /// An empty toolbar, unified and compact, on the window: its title bar as high as the top bar (38 points), the
    /// close, minimise and zoom buttons in its middle, not at its top (Avalonia's own title bar is 28).
    /// </summary>
    public static void CompactToolbar(Window window)
    {
        try
        {
            if (window.TryGetPlatformHandle() is not { HandleDescriptor: "NSWindow", Handle: var ns } || ns == IntPtr.Zero) return;
            var toolbar = Send(Send(objc_getClass("NSToolbar"), Sel("alloc")), Sel("initWithIdentifier:"), Str("Nova68"));
            SendBool(toolbar, Sel("setShowsBaselineSeparator:"), false);
            Send(ns, Sel("setToolbar:"), toolbar);
            Send(ns, Sel("setToolbarStyle:"), 4L);      // NSWindowToolbarStyleUnifiedCompact
        }
        catch (Exception e) when (e is EntryPointNotFoundException or DllNotFoundException) { }
    }

    /// <summary>
    /// The Mac's Dictation and Emoji &amp; Symbols left out of the Edit menu: AppKit adds them each time Avalonia
    /// makes the menu bar again (an Open Recent changed, a theme), twice and three times over. Only registered for
    /// this run (NSRegistrationDomain), nothing written to the preferences. Before the menu bar is made.
    /// </summary>
    public static void LeaveOutEditExtras()
    {
        try
        {
            var defaults = Send(objc_getClass("NSUserDefaults"), Sel("standardUserDefaults"));
            var yes = Send(objc_getClass("NSNumber"), Sel("numberWithBool:"), 1L);
            foreach (var key in new[] { "NSDisabledDictationMenuItem", "NSDisabledCharacterPaletteMenuItem" })
                Send(defaults, Sel("registerDefaults:"), Send(objc_getClass("NSDictionary"), Sel("dictionaryWithObject:forKey:"), yes, Str(key)));
        }
        catch (Exception e) when (e is EntryPointNotFoundException or DllNotFoundException) { }
    }
}
