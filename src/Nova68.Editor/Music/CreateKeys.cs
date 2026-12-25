using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.LogicalTree;

namespace Nova68.Editor.Music;

/// <summary>The keys of the tracker's Create windows: a key does the same whatever was clicked last (a list would take Space and Return for
/// itself), but for where a name is written and in a menu that is open.</summary>
internal static class CreateKeys
{
    /// <param name="list">What has the keys when nothing else needs them.</param>
    /// <param name="name">Where a name is written: Return there is <paramref name="keep"/>.</param>
    /// <param name="press">What a key does; false if nothing.</param>
    public static void Attach(Window window, Control list, TextBox name, Action keep, Func<KeyEventArgs, bool> press)
    {
        list.Focusable = true;
        window.AddHandler(InputElement.KeyDownEvent, (_, e) =>
        {
            if (e.Handled) return;
            if (e.Source is TextBox)
            {
                if (e.Source != name || e.Key is not (Key.Enter or Key.Escape)) return;
                if (e.Key == Key.Enter) keep();
                list.Focus();
                e.Handled = true;
            }
            else if ((e.Source as ILogical)?.FindLogicalAncestorOfType<ComboBox>(true) is not { IsDropDownOpen: true }) e.Handled = press(e);
        }, RoutingStrategies.Tunnel);
        window.AddHandler(InputElement.PointerPressedEvent, (_, e) =>
        {
            if (name.IsFocused && (e.Source as ILogical)?.FindLogicalAncestorOfType<TextBox>(true) is null) list.Focus();
        }, RoutingStrategies.Tunnel);
    }
}
