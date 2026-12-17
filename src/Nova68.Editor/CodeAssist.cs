using System.Text.RegularExpressions;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Media;
using Avalonia.Threading;
using AvaloniaEdit;
using AvaloniaEdit.CodeCompletion;
using AvaloniaEdit.Document;
using AvaloniaEdit.Editing;

namespace Nova68.Editor;

/// <summary>
/// Help in the code, for assembler and Basic (after AMOS Like Basic's editor): a list of what
/// fits after two letters of a word, with what each does, and a box describing the word the
/// pointer rests on: an instruction with its syntax and cycles, a register of the hardware or a
/// ROM call with its comment, a Basic command or function, or one of the program's own labels.
/// </summary>
public sealed class CodeAssist
{
    private readonly TextEditor _editor;
    private readonly Func<bool> _isBasic;
    private readonly DispatcherTimer _hoverTimer = new() { Interval = TimeSpan.FromMilliseconds(450) };
    private Point _hoverPoint;
    private CompletionWindow? _completion;

    public CodeAssist(TextEditor editor, Func<bool> isBasic)
    {
        _editor = editor;
        _isBasic = isBasic;
        editor.TextArea.TextEntered += OnTextEntered;

        // Hovering: wait until the pointer rests, then show what is under it
        editor.AddHandler(InputElement.PointerMovedEvent, (_, e) =>
        {
            var p = e.GetPosition(editor);
            if (Math.Abs(p.X - _hoverPoint.X) + Math.Abs(p.Y - _hoverPoint.Y) > 3) HideTip();
            _hoverPoint = p;
            _hoverTimer.Stop();
            _hoverTimer.Start();
        }, RoutingStrategies.Tunnel, handledEventsToo: true);
        editor.PointerExited += (_, _) => { _hoverTimer.Stop(); HideTip(); };
        editor.AddHandler(InputElement.KeyDownEvent, (_, _) => { _hoverTimer.Stop(); HideTip(); }, RoutingStrategies.Tunnel, handledEventsToo: true);
        _hoverTimer.Tick += (_, _) => { _hoverTimer.Stop(); ShowTip(); };
    }

    private bool Basic => _isBasic();

    /// <summary>A Basic variable's value while the program runs in the debugger (the name as written), or null.</summary>
    public Func<string, string?>? ValueOf { get; set; }

    // ── Words ────────────────────────────────────────────────────────

    private bool IsWordChar(char c) => char.IsLetterOrDigit(c) || c == '_' || (Basic ? c is '$' or '%' or '#' : c == '.');

    /// <summary>The word at an offset, where it starts, and the word after it on the line.</summary>
    private (string Word, int Start, string? Next) WordAt(int offset)
    {
        var doc = _editor.Document;
        if (offset < 0 || offset > doc.TextLength) return ("", offset, null);
        int start = offset, end = offset;
        while (start > 0 && IsWordChar(doc.GetCharAt(start - 1))) start--;
        while (end < doc.TextLength && IsWordChar(doc.GetCharAt(end))) end++;
        var line = doc.GetLineByOffset(Math.Min(offset, doc.TextLength));
        var rest = doc.GetText(end, line.EndOffset - end);
        var next = Regex.Match(rest, @"^\s+([A-Za-z][A-Za-z0-9]*)");
        return (doc.GetText(start, end - start), start, next.Success ? next.Groups[1].Value.ToUpperInvariant() : null);
    }

    /// <summary>Is the offset in a text in quotation marks or a comment?</summary>
    private bool InTextOrComment(int offset)
    {
        var doc = _editor.Document;
        var line = doc.GetLineByOffset(Math.Min(offset, doc.TextLength));
        var before = doc.GetText(line.Offset, offset - line.Offset);
        if (!Basic && before.TrimStart().StartsWith('*')) return true;
        var quote = '\0';
        for (var i = 0; i < before.Length; i++)
        {
            var c = before[i];
            if (quote != '\0') { if (c == quote) quote = '\0'; }
            else if (c == '"' || (!Basic && c == '\'')) quote = c;
            else if (c == ';' && (!Basic || i == 0 || char.IsWhiteSpace(before[i - 1]))) return true;
            else if (Basic && c == '\'') return true;
        }
        return quote != '\0';
    }

    /// <summary>In assembler: is the word where the instruction goes (after an optional label)?</summary>
    private bool AtInstruction(int start)
    {
        var doc = _editor.Document;
        var line = doc.GetLineByOffset(start);
        var before = doc.GetText(line.Offset, start - line.Offset);
        if (before.Length == 0) return false;                       // the first column is a label
        return Regex.IsMatch(before, @"^(\s+|[A-Za-z_.][\w.]*:?\s+)$");
    }

    // ── Hovering ─────────────────────────────────────────────────────

    private void ShowTip()
    {
        var pos = _editor.GetPositionFromPoint(_hoverPoint);
        if (pos is null) return;
        var offset = _editor.Document.GetOffset(pos.Value.Location);
        if (InTextOrComment(offset)) return;
        var (word, start, next) = WordAt(offset);
        if (word.Length == 0 || char.IsDigit(word[0])) return;

        var parts = new List<Control>();
        if (ValueOf?.Invoke(word) is { } value)                // (a Basic variable, or what is at a label, paused)
            parts.Add(TipText($"{word} = {value}", mono: true, bold: true));
        if (Describe(word, start, next) is { } help)
        {
            if (help.Syntax.Length > 0) parts.Add(TipText(help.Syntax, mono: true, bold: true));
            if (help.Text.Length > 0) parts.Add(TipText(help.Text));
            if (help.Cycles is { } cycles)
                parts.Add(TipText($"68040: {cycles} cycle{(cycles == "1" ? "" : "s")}, as Nova 68 counts them" +
                    (cycles.Contains('–') ? " (it depends on the size and the addressing mode)" : ""), small: true));
        }
        if (parts.Count == 0) return;

        var panel = new StackPanel { Spacing = 4, MaxWidth = 520 };
        foreach (var p in parts) panel.Children.Add(p);
        ToolTip.SetTip(_editor, panel);
        ToolTip.SetPlacement(_editor, PlacementMode.Pointer);
        ToolTip.SetIsOpen(_editor, true);
    }

    /// <summary>The help for the word at the caret (F1), and the word.</summary>
    public (CodeHelp.Entry? Help, string Word) HelpAtCaret()
    {
        var offset = _editor.CaretOffset;
        var (word, start, next) = WordAt(offset);
        if (word.Length == 0 && offset > 0) (word, start, next) = WordAt(offset - 1);
        if (word.Length == 0 || char.IsDigit(word[0]) || InTextOrComment(start)) return (null, word);
        return (Describe(word, start, next), word);
    }

    private CodeHelp.Entry? Describe(string word, int start, string? next)
    {
        if (Basic)
            return CodeHelp.BasicWord(word.ToUpperInvariant(), next) ?? OwnName(word);
        if (AtInstruction(start) && CodeHelp.Instruction(word) is { } instr) return instr;
        return CodeHelp.Sdk.GetValueOrDefault(word) ?? OwnName(word);
    }

    /// <summary>The program's own name: an equ with its value and comment, or a label with its line.</summary>
    private CodeHelp.Entry? OwnName(string word)
    {
        var text = _editor.Document.Text;
        if (Basic)
        {
            var m = Regex.Match(text, $@"^\s*(PROC|FUNCTION)\s+{Regex.Escape(word)}\b[^\n]*", RegexOptions.Multiline | RegexOptions.IgnoreCase);
            if (m.Success) return new CodeHelp.Entry(word, m.Value.Trim(), $"A {m.Groups[1].Value.ToLowerInvariant()} of this program, line {LineOf(m.Index)}", "own");
            m = Regex.Match(text, $@"^\s*{Regex.Escape(word)}:", RegexOptions.Multiline | RegexOptions.IgnoreCase);
            return m.Success ? new CodeHelp.Entry(word, word + ":", $"A label of this program, line {LineOf(m.Index)}", "own") : null;
        }
        var eq = Regex.Match(text, $@"^{Regex.Escape(word)}:?\s+(?:equ|set|=)\s+([^;\n]+?)\s*(?:;\s*([^\n]*))?$", RegexOptions.Multiline | RegexOptions.IgnoreCase);
        if (eq.Success) return new CodeHelp.Entry(word, $"{word} = {eq.Groups[1].Value}", eq.Groups[2].Value, "own");
        var label = Regex.Match(text, $@"^{Regex.Escape(word)}:?(?=\s|$)", RegexOptions.Multiline);
        return label.Success ? new CodeHelp.Entry(word, word, $"A label of this program, line {LineOf(label.Index)}", "own") : null;
    }

    private int LineOf(int offset) => _editor.Document.GetLineByOffset(offset).LineNumber;

    private void HideTip()
    {
        if (ToolTip.GetIsOpen(_editor)) ToolTip.SetIsOpen(_editor, false);
        ToolTip.SetTip(_editor, null);
    }

    private static TextBlock TipText(string text, bool bold = false, bool mono = false, bool small = false)
    {
        var t = new TextBlock
        {
            Text = text, TextWrapping = TextWrapping.Wrap, FontSize = small ? 11 : 13,
            FontWeight = bold ? FontWeight.Bold : FontWeight.Normal,
        };
        if (mono) t.FontFamily = Palette.Mono;
        if (small) t.Opacity = 0.75;
        return t;
    }

    // ── Completion ───────────────────────────────────────────────────

    private void OnTextEntered(object? sender, TextInputEventArgs e)
    {
        if (_completion is not null || string.IsNullOrEmpty(e.Text)) return;
        var caret = _editor.CaretOffset;
        if (!char.IsLetter(e.Text[^1]) || InTextOrComment(caret)) return;
        var (word, start, _) = WordAt(caret);
        // Two letters into a word
        if (word.Length != 2 || caret != start + word.Length) return;
        Open(start, Basic ? BasicItems() : AsmItems(AtInstruction(start)));
    }

    private List<Item> BasicItems()
    {
        var items = new List<Item>();
        foreach (var e in CodeHelp.Basic.Values)
            items.Add(new Item(e.Name, e.Kind, e, e.Kind == "function" ? 2.5 : 3));
        foreach (var k in BasicSyntax.Keywords) items.Add(new Item(k.ToUpperInvariant(), "word", CodeHelp.BasicWord(k.ToUpperInvariant(), null), 2.8));
        foreach (var f in BasicSyntax.FunctionNames) items.Add(new Item(f.ToUpperInvariant(), "function", CodeHelp.BasicWord(f.ToUpperInvariant(), null), 2.5));
        var text = _editor.Document.Text;
        foreach (Match m in Regex.Matches(text, @"^\s*(?:PROC|FUNCTION)\s+([A-Za-z_]\w*[$%]?)", RegexOptions.Multiline | RegexOptions.IgnoreCase))
            items.Add(new Item(m.Groups[1].Value, "procedure", null, 2));
        foreach (Match m in Regex.Matches(text, @"^\s*([A-Za-z_]\w*):", RegexOptions.Multiline))
            items.Add(new Item(m.Groups[1].Value, "label", null, 2));
        foreach (Match m in Regex.Matches(text, @"\b([A-Za-z_]\w*[$%]?)\s*(?:\(|=)", RegexOptions.IgnoreCase))
            if (!BasicSyntax.Keywords.Contains(m.Groups[1].Value) && !BasicSyntax.FunctionNames.Contains(m.Groups[1].Value))
                items.Add(new Item(m.Groups[1].Value, "variable", null, 1.5));
        return Distinct(items);
    }

    private List<Item> AsmItems(bool instruction)
    {
        var items = new List<Item>();
        if (instruction)
        {
            foreach (var e in CodeHelp.AsmInstructions.Values) items.Add(new Item(e.Name, "instruction", e, 3));
            foreach (var d in AsmSyntax.Directives.Where(d => d.Length > 1)) items.Add(new Item(d, "directive", null, 2.5));
            items.Add(new Item("rom", "macro", CodeHelp.Sdk.GetValueOrDefault("rom"), 3));
            return Distinct(items);
        }
        foreach (var e in CodeHelp.Sdk.Values) items.Add(new Item(e.Name, e.Kind, e, 2.5));
        foreach (Match m in Regex.Matches(_editor.Document.Text, @"^([A-Za-z_][\w]*):?(?=\s|$)", RegexOptions.Multiline))
            items.Add(new Item(m.Groups[1].Value, "label", null, 3));
        return Distinct(items);
    }

    private static List<Item> Distinct(List<Item> items) =>
        items.GroupBy(i => i.Text, StringComparer.OrdinalIgnoreCase)
            .Select(g => g.OrderByDescending(i => i.Help is not null).ThenByDescending(i => i.Priority).First())
            .OrderBy(i => i.Text, StringComparer.OrdinalIgnoreCase).ToList();

    private void Open(int startOffset, List<Item> items)
    {
        var typed = _editor.Document.GetText(startOffset, _editor.CaretOffset - startOffset);
        if (!items.Any(i => i.Text.StartsWith(typed, StringComparison.OrdinalIgnoreCase))) return;
        _completion = new CompletionWindow(_editor.TextArea) { StartOffset = startOffset, CloseWhenCaretAtBeginning = true, MinWidth = 300 };
        foreach (var i in items) _completion.CompletionList.CompletionData.Add(i);
        _completion.Closed += (_, _) => _completion = null;
        _completion.Show();
        _completion.CompletionList.SelectItem(typed);
    }

    private sealed class Item(string text, string kind, CodeHelp.Entry? help, double priority) : ICompletionData
    {
        public string Kind { get; } = kind;
        public CodeHelp.Entry? Help { get; } = help;
        public IImage? Image => null;
        public string Text { get; } = text;
        public object Content => $"{Text}   ({Kind})";
        // The syntax and what it does (and the cycles); nothing for the program's own names
        public object Description => Help is null ? null! :
            string.Join("\n\n", new[] { Help.Syntax, Help.Text, Help.Cycles is { } c ? $"68040: {c} cycles" : "" }.Where(s => s.Length > 0));
        public double Priority { get; } = priority;

        public void Complete(TextArea textArea, ISegment completionSegment, EventArgs insertionRequestEventArgs) =>
            textArea.Document.Replace(completionSegment, Text);
    }
}
