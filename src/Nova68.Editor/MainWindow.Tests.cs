using System.Diagnostics;
using Avalonia.Controls;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Editor;

// The tests of a program's own routines: ; test: … above a routine's label (RoutineTests). Build → Run Tests
// runs them all in a machine of their own and tells each in the messages; Debug the Test starts the machine
// with the program and stops it at the routine, called as the test at the caret calls it.
public sealed partial class MainWindow
{
    private Process? _testing;

    // Debug the Test: the call made when the program stands at Start (its first instruction, or "; tests from:"),
    // then the test followed until the routine returns
    private (RoutineSetup Setup, uint Start, RoutineTest Test, RoutineCall Call)? _testCall;
    private (RoutineTest Test, RoutineCall Call)? _debugTest;
    private string? _testCopy;                          // an app's program, copied to be run as a program of its own

    // A message of the tests': under the Tests filter
    private MessageRow TestMessage(string text, Msg kind) => AddMessage(text, kind, test: true);

    private const string NoTests = "Write one as a comment above a routine's label: ; test: d0=7 d1=6 => d0=42 (the manual: Testing routines).";

    /// <summary>Build → Run Tests (Cmd+T): the program assembled, its tests run, each told in the messages; the
    /// lines of those that failed marked, and the lines of the tested routines no test ran faded.</summary>
    private async Task RunTests()
    {
        if (_testing is { HasExited: false } && !_testingQuietly)
        {
            TestMessage("The tests are still running.", Msg.Dim);
            return;
        }
        if (Active is not { } doc) return;
        if (doc.Basic)
        {
            TestMessage("The tests are for assembler routines: " + NoTests, Msg.Dim);
            return;
        }
        if (await Build(run: false) is null || _lastBuild is not { } built) return;
        StartTests(built.Source, quietly: false);
    }

    // ── The tests run as a file is saved, and what they ran ──

    private int _testRun;                               // (each run's number: a stopped one's lines not heeded)
    private bool _testingQuietly;
    private RoutineCoverage? _coverage;                 // what the last run ran of the routines it tested
    private (string Source, HashSet<string> Files)? _testedProgram;    // the last program with tests, and its files
    private readonly Dictionary<EditorDocument, List<int>> _failedLines = [];
    private readonly TextBlock _testsText = new() { FontSize = 12, VerticalAlignment = Avalonia.Layout.VerticalAlignment.Center };
    private readonly Avalonia.Controls.Border _testsPill = new()
    {
        CornerRadius = new Avalonia.CornerRadius(9), Padding = new Avalonia.Thickness(9, 1), IsVisible = false,
        VerticalAlignment = Avalonia.Layout.VerticalAlignment.Center, Cursor = new Avalonia.Input.Cursor(Avalonia.Input.StandardCursorType.Hand),
    };
    private MenuItem? _testsOnSaveItem, _coverageItem;

    /// <summary>
    /// A file saved (Build → Run the Tests on Save): the tests of the program it is part of run quietly, in their own
    /// process: the status bar says how they went, only those that failed are in the messages. The program is the
    /// one tested last, if the file is one of its; else, if the file has tests, a tab's that includes it, or itself.
    /// → whether they were started.
    /// </summary>
    private bool TestsOnSave(EditorDocument doc)
    {
        if (!_settings.TestsOnSave || doc.Basic || doc.Path is null) return false;
        if (_testing is { HasExited: false } && !_testingQuietly) return false;     // (Run Tests' own going on)
        var path = System.IO.Path.GetFullPath(doc.Path);
        string? source = null;
        if (_testedProgram is { } tested && tested.Files.Contains(path)) source = tested.Source;
        else if (RoutineTests.Find(path, doc.Editor.Document.Text.Split('\n').Select(l => l.TrimEnd('\r')).ToList()).Tests.Count > 0)
            source = ProgramIncluding(path) ?? path;
        if (source is null) return false;
        StartTests(source, quietly: true);
        return true;
    }

    // The program a file is part of: an open tab's that includes it, or the one built last
    private string? ProgramIncluding(string path)
    {
        foreach (var d in _docs.Where(d => !d.Basic && d.Path is not null))
        {
            var own = System.IO.Path.GetFullPath(d.Path!);
            if (own != path && Navigation.Includes(d.Editor.Document.Text, System.IO.Path.GetDirectoryName(own), [Builder.SdkPath]).Contains(path))
                return own;
        }
        return _lastBuild is { } built && built.Result.Assembly.Lines.Any(l => l.File == path) ? built.Source : null;
    }

    private async Task SaveAndTest(EditorDocument? doc, bool asked = false)
    {
        if (doc is not null && await (asked ? SaveAs(doc) : Save(doc))) TestsOnSave(doc);
    }

    private async Task SaveAllAndTest()
    {
        var saving = _docs.Where(d => d.Dirty || d.Path is null).ToList();
        if (!await SaveAll()) return;
        foreach (var d in saving)
            if (TestsOnSave(d)) break;
    }

    // The tests of a program run (one running stopped first), told as they come
    private void StartTests(string source, bool quietly)
    {
        if (_testing is { HasExited: false } running)
        {
            try { running.Kill(entireProcessTree: true); }
            catch (Exception e) when (e is InvalidOperationException or System.ComponentModel.Win32Exception) { }
        }
        var run = ++_testRun;
        _testingQuietly = quietly;
        var name = System.IO.Path.GetFileName(source);
        var clock = Stopwatch.StartNew();
        int count = -1, passed = 0, failed = 0;
        string[] files = [];
        var failures = new List<(string File, int Line, string Text)>();
        if (quietly) _messages.RemoveTests();
        else TestMessage($"Running the tests of {name}…", Msg.Dim);
        ShowTests("Testing…", Palette.StatusText, $"The tests of {name} are running.", dim: true);

        void Received(RoutineTestMessage message)
        {
            if (run != _testRun) return;
            if (message.Error is { } error) TestMessage($"The tests of {name} were not run: {error}.", Msg.Error);
            if (message.Files is { } made) files = made;
            if (message.Count is { } n && (count = n) == 0 && !quietly) TestMessage($"There are no tests in {name}. {NoTests}", Msg.Dim);
            if (message.Coverage is { } coverage) _coverage = coverage;
            if (message.Result is not { } r) return;
            var test = r.Test;
            var at = new Diagnostic(test.File, test.Line, "");
            var routine = test.Routine.Length > 0 ? test.Routine + ": " : "";
            if (r.Passed)
            {
                passed++;
                if (!quietly)
                    TestMessage($"{routine}{test.Text}   {r.Cycles} cycles, {r.Instructions} instruction{(r.Instructions == 1 ? "" : "s")}"
                        + (r.Changed.Length > 0 ? $"; changes {r.Changed}" : ""), Msg.Pass).Tag = at;
                return;
            }
            failed++;
            failures.Add((test.File, test.Line, r.Failures[0]));
            TestMessage($"{routine}{test.Text}", Msg.Fail).Tag = at;
            foreach (var f in r.Failures)
                TestMessage($"      {f}", Msg.Error).Tag = r.WhereFile is { } where ? new Diagnostic(where, r.WhereLine, f) : at;
        }

        void Ended(string error)
        {
            if (run != _testRun) return;
            _testing = null;
            var seconds = $"{clock.Elapsed.TotalSeconds:0.0} s";
            string? stopped = count > 0 && passed + failed < count
                ? $"The tests of {name} stopped after {passed + failed} of {count}" + (error.Length > 0 ? $": {error.Split('\n')[0]}" : ".")
                : count < 0 ? $"The tests of {name} were not run" + (error.Length > 0 ? $": {error.Split('\n')[0]}" : ".") : null;
            if (stopped is not null && (count > 0 || error.Length > 0)) TestMessage(stopped, Msg.Error);
            else if (count > 0 && (!quietly || failed > 0))
                TestMessage(failed == 0 ? $"{count} test{(count == 1 ? "" : "s")}, all passed ({seconds})."
                    : $"{count} test{(count == 1 ? "" : "s")} of {name}: {failed} failed, {passed} passed ({seconds}).", failed == 0 ? Msg.Ok : Msg.Dim);

            // The lines of those that failed marked (those of the run before not)
            foreach (var (d, lines) in _failedLines)
            {
                d.Errors.Remove(lines);
                foreach (var line in lines)
                    if (d.Notes.TryGetValue(line, out var note) && note.Text.StartsWith("the test failed", StringComparison.Ordinal)) d.Notes.Remove(line);
                d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
            }
            _failedLines.Clear();
            foreach (var d in _docs.Where(d => d.Path is not null))
            {
                var mine = failures.Where(f => f.File == System.IO.Path.GetFullPath(d.Path!)).ToList();
                if (mine.Count == 0) continue;
                foreach (var f in mine) d.Notes[f.Line] = ($"the test failed: {f.Text}", true);
                d.Errors.Add(mine.Select(f => f.Line));
                _failedLines[d] = [.. mine.Select(f => f.Line)];
                d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
            }

            // What they ran
            if (count <= 0 || stopped is not null) _coverage = null;
            _testedProgram = count > 0 ? (System.IO.Path.GetFullPath(source), [.. files]) : _testedProgram is { } had && had.Source == System.IO.Path.GetFullPath(source) ? null : _testedProgram;
            foreach (var d in _docs) ShowCoverage(d);
            var covered = _coverage is { Lines: > 0 } c
                ? $"Of the tested routines {c.Run} of {c.Lines} lines were run ({100 * c.Run / c.Lines} %)" + (c.Run < c.Lines ? $"; the {c.Lines - c.Run} no test ran are faded." : ".")
                : "";
            if (!quietly && covered.Length > 0 && count > 0) TestMessage(covered, Msg.Dim);

            if (count == 0 && error.Length == 0) ShowTests(null, default, "");
            else if (stopped is not null) ShowTests("✗ Tests not run", Palette.Error, stopped);
            else if (failed > 0) ShowTests($"✗ {failed} of {count} failed", Palette.Error, $"{failed} of the tests of {name} failed ({seconds}). {covered}");
            else ShowTests($"✓ {count} test{(count == 1 ? "" : "s")}", Palette.Ok, $"The tests of {name} passed ({seconds}). {covered}");
            UpdatePosition();
        }

        try
        {
            _testing = RoutineTestProcess.Start(source, Received, Ended);
        }
        catch (Exception e) when (e is InvalidOperationException or System.ComponentModel.Win32Exception)
        {
            TestMessage($"Cannot run the tests: {e.Message}", Msg.Error);
            ShowTests("✗ Tests not run", Palette.Error, e.Message);
        }
    }

    // The status bar's word on the tests (null: none shown), in its colour
    private string? _testsWord;
    private Avalonia.Media.Color _testsColour;
    private bool _testsDim;

    private void ShowTests(string? text, Avalonia.Media.Color colour, string tip, bool dim = false)
    {
        (_testsWord, _testsColour, _testsDim) = (text, colour, dim);
        _testsPill.IsVisible = text is not null;
        _testsText.Text = text ?? "";
        Avalonia.Controls.ToolTip.SetTip(_testsPill, tip.Trim() + " A click shows the tests' messages.");
        ThemeTests();
    }

    private void ThemeTests()
    {
        if (_testsWord is null) return;
        var bg = Palette.StatusBg;
        _testsPill.Background = Palette.Brush(_testsDim ? Palette.Mix(bg, Palette.StatusText, 0.12) : Palette.Mix(bg, _testsColour, 0.28));
        _testsText.Foreground = Palette.Brush(_testsDim ? Palette.Mix(Palette.StatusText, bg, 0.25) : Palette.Readable(bg, _testsColour, Palette.StatusText));
    }

    /// <summary>The lines of the tested routines no test ran, faded in the file (Build → Show Coverage).</summary>
    private void ShowCoverage(EditorDocument doc)
    {
        var file = _settings.ShowCoverage && doc.Path is { } p && _coverage is { } c
            ? c.Files.FirstOrDefault(f => f.File == System.IO.Path.GetFullPath(p)) : null;
        if (file is null) doc.Coverage.Clear();
        else doc.Coverage.Set(doc.Editor.Document, file.NotRun);
        doc.Editor.TextArea.TextView.Redraw();
    }

    private void ToggleTestsOnSave()
    {
        _settings.TestsOnSave = !_settings.TestsOnSave;
        Tick(_testsOnSaveItem, _settings.TestsOnSave);
    }

    private void ToggleCoverage()
    {
        _settings.ShowCoverage = !_settings.ShowCoverage;
        Tick(_coverageItem, _settings.ShowCoverage);
        foreach (var d in _docs) ShowCoverage(d);
    }

    private void Tick(MenuItem? item, bool on)
    {
        if (item is null) return;
        item.IsChecked = on;
        if (Mac) SyncNative(item);
    }

    /// <summary>
    /// Build → Debug the Test (Shift+Cmd+T): the test on the caret's line (or the nearest above it) followed in the
    /// debugger. The machine is started with the program and stopped where its tests start; the routine is set up
    /// there to be called as the test says, and the machine stops at its first instruction, and again when it
    /// returns (where what the test looks for in the registers is told).
    /// </summary>
    private async Task DebugTest()
    {
        if (Active is not { } doc || doc.Basic) return;
        var caret = doc.Editor.TextArea.Caret.Line;
        var lines = doc.Editor.Document.Text.Split('\n').Select(l => l.TrimEnd('\r')).ToList();
        var here = RoutineTests.Find(doc.Path ?? "", lines).Tests.LastOrDefault(t => t.Line <= caret);
        if (here is null)
        {
            TestMessage("Put the caret on a test (; test: … above a routine's label) to follow it in the debugger.", Msg.Dim);
            return;
        }
        if (await Build(run: false) is null || _lastBuild is not { } built) return;
        var asm = built.Result.Assembly;
        var set = RoutineTests.Find(asm);
        var test = set.Tests.FirstOrDefault(t => t.Line == here.Line && t.File == System.IO.Path.GetFullPath(built.Source)) ?? here;
        var call = RoutineTests.Plan(test, asm, RoutineRunner.LoadAddress, RoutineRunner.ScratchStart);
        if (call.Error is { } error)
        {
            TestMessage($"Line {test.Line}'s test cannot be run: {error}", Msg.Error).Tag = new Diagnostic(test.File, test.Line, error);
            return;
        }
        var start = RoutineRunner.LoadAddress;
        if (set.From is { } from)
        {
            if (!asm.Labels.Contains(from))
            {
                TestMessage($"; tests from: {from}: there is no label {from}.", Msg.Error);
                return;
            }
            start += (uint)asm.Symbols[from];
        }
        var result = built.Result;
        if (Builder.IsApp(asm.Output))
        {
            // An app: run as a program of its own (NovaOS would open it, and call it for its events)
            var folder = Directory.CreateTempSubdirectory("nova68-test").FullName;
            var copy = System.IO.Path.Combine(folder, System.IO.Path.GetFileNameWithoutExtension(built.Source) + ".n68");
            await File.WriteAllBytesAsync(copy, asm.Output);
            result = result with { ProgramPath = copy };
            StartProgram(result, built.Source);
            _testCopy = folder;
        }
        else StartProgram(result, built.Source);
        if (_session is null) return;
        _testCall = (RoutineSetup.Of(call), start, test, call);
        TestMessage($"The program runs to {set.From ?? "its start"}, where {test.Routine} is called as line {test.Line}'s test calls it.", Msg.Dim);
    }

    // Debug the Test's state forgotten (the machine stopped or started again), an app's copy with it
    private void EndTest()
    {
        _testCall = null;
        _debugTest = null;
        if (_testCopy is not { } folder) return;
        _testCopy = null;
        try { Directory.Delete(folder, true); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }

    // The program stands where the tests start: the routine called there
    private bool CallTest(DebugEvent e)
    {
        if (_testCall is not { } pending || e.Event != "stopped" || e.Reason != "breakpoint" || e.State?.Pc != pending.Start) return false;
        _testCall = null;
        _debugTest = (pending.Test, pending.Call);
        SendBreakpoints();
        _session?.Send(new Nova68.Host.DebugCommand("call", Data: DebugJson.Write(pending.Setup)));
        return true;
    }

    // Stopped at the routine as its test called it, or back from it: said in the messages
    private void TestStopped(string reason, CpuState state)
    {
        if (_debugTest is not { } t) return;
        if (reason == "call")
        {
            TestMessage($"{t.Test.Routine} called as line {t.Test.Line}'s test calls it (the interrupts held off). F11 steps, F5 runs it until it returns.", Msg.Dim)
                .Tag = new Diagnostic(t.Test.File, t.Test.Line, "");
            return;
        }
        if (reason != "returned") return;
        _debugTest = null;
        var parts = new List<string>();
        var ok = true;
        foreach (var check in t.Call.Checks)
        {
            switch (check)
            {
                case RegisterCheck c:
                {
                    var mask = c.Size == 4 ? uint.MaxValue : (1u << (c.Size * 8)) - 1;
                    var value = (c.Register < 8 ? state.D[c.Register] : state.A[c.Register - 8]) & mask;
                    var right = value == c.Value;
                    ok &= right;
                    parts.Add(right ? $"{c.Text} ✓" : $"{c.Text} ✗ (it is ${value.ToString(c.Size == 1 ? "X2" : c.Size == 2 ? "X4" : "X8")})");
                    break;
                }
                case FlagCheck f:
                {
                    var set = (state.Sr & (1u << f.Bit)) != 0;
                    ok &= set == f.Set;
                    parts.Add(set == f.Set ? $"{f.Text} ✓" : $"{f.Text} ✗");
                    break;
                }
            }
        }
        var rest = t.Call.Checks.Any(c => c is MemoryCheck or CyclesCheck) || t.Call.Keeps != 0 ? " Run Tests (Cmd+T) looks at the memory, the cycles and the registers kept." : "";
        TestMessage($"{t.Test.Routine} returned{(parts.Count > 0 ? ": " + string.Join(", ", parts) : "")}.{rest} Shift+F11 steps back into it.",
            ok ? Msg.Pass : Msg.Fail).Tag = new Diagnostic(t.Test.File, t.Test.Line, "");
    }
}
