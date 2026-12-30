using System.Text;
using System.Text.RegularExpressions;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Keyboard Shortcuts (HD/system/apps/shortcuts.s): the app, its row in NovaOS's menu, and its list
/// (HD/system/shortcuts.txt, made by tools/shortcuts.py), which is to say what the menus say.</summary>
[Collection(nameof(CpuCollection))]
public class ShortcutsTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static string System(params string[] path) => Path.Combine([Root(), "HD", "system", .. path]);

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Esc = 0x29, Down = 0x51, Up = 0x52, PageDown = 0x4E, KeyP = 0x13, KeyW = 0x1A;

    /// <summary>The list: each program with its file and its lines (the keys, and what they do; null: a heading).</summary>
    private static List<(string Name, string Path, List<(string Keys, string? What)> Lines)> List()
    {
        var all = new List<(string, string, List<(string, string?)>)>();
        foreach (var line in File.ReadAllLines(System("shortcuts.txt")))
        {
            if (line.Length == 0) continue;
            if (line.Split('\t') is [var keys, var what]) all[^1].Item3.Add((keys, what));
            else if (Regex.Match(line, @"^\[(.+)\]=(.*)$") is { Success: true } m) all.Add((m.Groups[1].Value, m.Groups[2].Value, []));
            else all[^1].Item3.Add((line, null));
        }
        return all;
    }

    [Fact]
    public void The_list_says_what_the_menus_of_the_apps_say()
    {
        var list = List();
        Assert.Equal("NovaOS", list[0].Name);
        var wrong = new List<string>();
        foreach (var app in Directory.GetFiles(System("apps"), "*.app").Select(a => Path.GetFileNameWithoutExtension(a)!))
        {
            var source = File.ReadAllText(System("apps", app + ".s"));
            var menus = Regex.Matches(source, @"^\w+:\s+dc\.b\s+""([^""]+)"",9,""([^""]+)""", RegexOptions.Multiline)
                .Select(m => (What: m.Groups[1].Value, Keys: m.Groups[2].Value)).ToList();
            var own = list.Where(p => p.Path == $"system/apps/{app}.app").ToList();
            if (own.Count == 0)
            {
                if (menus.Count != 0 && app != "shortcuts") wrong.Add($"{app}: not in the list");
                continue;
            }
            foreach (var (what, keys) in menus)
                if (!own[0].Lines.Any(l => l.Keys == keys && l.What == what) && what != "Copy All") // (Curves' Copy Both, with Z)
                    wrong.Add($"{app}: {keys} {what}");
        }
        // NovaOS's own menus: the keys at least (what they do is said more fully)
        var texts = File.ReadAllText(System("novaos", "texts.s"));
        foreach (Match m in Regex.Matches(texts, @"""([^""]+)"",9,""([^""]+)"""))
            if (!list[0].Lines.Any(l => Same(l.Keys, m.Groups[2].Value))) wrong.Add($"NovaOS: {m.Groups[2].Value} {m.Groups[1].Value}");
        Assert.True(wrong.Count == 0, "run python3 tools/shortcuts.py:\n" + string.Join("\n", wrong));

        static bool Same(string a, string b) => a.Split('+').Order().SequenceEqual(b.Split('+').Order());
    }

    [Fact]
    public void The_list_is_in_order_and_fits_its_window()
    {
        var list = List();
        Assert.All(list, p => Assert.NotEmpty(p.Lines));
        Assert.All(list.Where(p => p.Path != ""), p => Assert.True(File.Exists(Path.Combine(Root(), "HD", p.Path)), p.Path));
        Assert.Equal(list.Count, list.Select(p => p.Name).Distinct().Count());
        var apps = list.Skip(2).Select(p => p.Name).ToList();
        Assert.Equal(apps.Order(StringComparer.OrdinalIgnoreCase), apps);
        Assert.True(list.Count <= 100 && list.Sum(p => p.Lines.Count) <= 1600, "more than the app has room for");
        foreach (var (name, _, lines) in list)
        {
            Assert.True(lines[0].What == null, $"{name}: a heading first");
            Assert.All(lines, l => Assert.True(l.What is not "" && (l.What ?? "").Length <= 43, $"{name}: {l}"));
            Assert.DoesNotContain(lines.Zip(lines.Skip(1)), z => z.First.What == null && z.Second.What == null);
        }
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleFile(System("apps", "shortcuts.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Symbols;
    });

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public readonly string Dir = Path.Combine(Path.GetTempPath(), $"nova68-shortcuts-{Guid.NewGuid():N}");
        private uint _app;
        public Session(string boot, params string[] more)
        {
            Directory.CreateDirectory(Path.Combine(Dir, "system", "apps"));
            foreach (var f in new[] { "novaos.n68", "icons.bin", "shortcuts.txt" }) File.Copy(System(f), Path.Combine(Dir, "system", f));
            foreach (var f in new[] { "shortcuts.app", "printer.app" }.Concat(more)) File.Copy(System("apps", f), Path.Combine(Dir, "system", "apps", f));
            M.Host.AppLoaded += (path, a) => { if (path.Contains("shortcuts")) _app = a; };
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(Dir);
            M.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
            M.Host.BootPath = "system/apps/" + boot;
            M.Reset();
            Frames(90);
        }
        public bool Open => _app != 0;
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        private uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        private string Text(uint at)
        {
            if (at == 0) return "";
            var e = at; while (M.Bus.Read8(e) != 0) e++;
            return Encoding.UTF8.GetString(M.Bus.Ram, (int)at, (int)(e - at));
        }
        public string Program => Text(M.Bus.Read32(At("progs") + (uint)Word("k_sel") * 12));
        /// <summary>The rows at the right: 0 empty, 1 a program's name, 2 a heading, 3 keys and what they do.</summary>
        public (int Type, string Keys, string What)[] Rows() => Enumerable.Range(0, Word("n_rows")).Select(i =>
        {
            var at = At("rows") + (uint)i * 10;
            var type = M.Bus.Read16(at);
            return ((int)type, type == 0 ? "" : Text(M.Bus.Read32(at + 2)), type == 3 ? Text(M.Bus.Read32(at + 6)) : "");
        }).ToArray();
        public void Key(int code, params int[] held)
        {
            foreach (var h in held) { M.Input.KeyDown(h); Frames(1); }
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var h in held) M.Input.KeyUp(h);
            Frames(4);
        }
        public void Type(string text) { foreach (var c in text) { M.Input.Text(c.ToString()); Frames(1); } Frames(3); }
        public void Click(int x, int y)
        {
            M.Input.MouseMove(x, y); Frames(4);
            M.Input.MouseButton(0, true); Frames(3);
            M.Input.MouseButton(0, false); Frames(8);
        }
        /// <summary>NovaOS → Keyboard Shortcuts...</summary>
        public void Menu() { Click(40, 8); Click(60, 62); Frames(40); }
        public void Dispose() { M.Dispose(); try { Directory.Delete(Dir, true); } catch (IOException) { } }
    }

    private static IEnumerable<(int, string, string)> Of(string program)
    {
        yield return (1, program, "");
        var first = true;
        foreach (var (keys, what) in List().Single(p => p.Name == program).Lines)
        {
            if (what == null && !first) yield return (0, "", "");
            first = false;
            yield return what == null ? (2, keys, "") : (3, keys, what);
        }
    }

    [Fact]
    public void NovaOSs_menu_opens_it_at_the_program_in_front()
    {
        using var s = new Session("paint.app", "paint.app");
        Assert.False(s.Open);
        s.Menu();
        Assert.True(s.Open);
        Assert.Equal("Paint", s.Program);
        Assert.Equal(Of("Paint"), s.Rows());
        Assert.Contains((3, "Cmd+S", "Save"), s.Rows());

        // chosen from again with it open: the same window, in front, and what was chosen there stays
        s.Key(Down);
        Assert.Equal("Player", s.Program);
        s.Menu();
        Assert.Equal("Player", s.Program);
        // Esc closes it, and at its next opening Paint is in front once more
        s.Key(Esc);
        s.Menu();
        Assert.Equal("Paint", s.Program);
        // Paint closed, only NovaOS's folder is behind it
        s.Key(Esc);
        s.Key(KeyW, Cmd);
        s.Menu();
        Assert.Equal("NovaOS", s.Program);
        Assert.Equal(Of("NovaOS"), s.Rows());
    }

    [Fact]
    public void What_is_typed_is_looked_for_in_every_program()
    {
        using var s = new Session("shortcuts.app");
        Assert.Equal("NovaOS", s.Program);
        s.Type("SAVE as");
        var found = s.Rows();
        var there = List().SelectMany(p => p.Lines.Where(l => l.What is { } w && (w + "\n" + l.Keys).Contains("save as", StringComparison.OrdinalIgnoreCase))
            .Select(l => (l.Keys, l.What!))).ToList();
        Assert.Equal(there, found.Where(r => r.Type == 3).Select(r => (r.Keys, r.What)));
        Assert.Equal(there.Count, s.Word("n_found"));
        Assert.DoesNotContain(found, r => r.Type == 2);
        Assert.Contains(found, r => r is (1, "Write", _));
        // the keys themselves
        s.Key(Esc);
        Assert.Equal(Of("NovaOS"), s.Rows());
        s.Type("shift+cmd+z");
        Assert.All(s.Rows().Where(r => r.Type == 3), r => Assert.Equal("Shift+Cmd+Z", r.Keys));
        // a program's name: all of its keys
        s.Key(Esc);
        s.Type("calendar");
        Assert.Equal(Of("Calendar"), s.Rows());
        s.Key(Esc);
        s.Type("zzz");
        Assert.Empty(s.Rows());
        // another program pressed: its keys, and nothing looked for
        s.Key(Esc);
        s.Key(Down); s.Key(Down);
        Assert.Equal(List()[2].Name, s.Program);
        s.Key(Up);
        Assert.Equal("The Machine's Window", s.Program);
        s.Key(PageDown);
        Assert.True(s.Word("k_top") > 0);
    }

    [Fact]
    public void The_keys_shown_are_printed()
    {
        using var s = new Session("shortcuts.app");
        s.Key(Down);
        s.Key(KeyP, Cmd);
        s.Frames(20);
        s.Key(Return);                                  // Print's sheet
        s.Frames(60);
        var one = File.ReadAllText(Directory.GetFiles(Path.Combine(s.Dir, "Printouts"), "*.prn").Single());
        Assert.Contains("The Machine's Window", one);
        Assert.Matches(@"\r\n  Alt\+Cmd\+S {19}Screenshot, on the computer\r\n", one);
        Assert.DoesNotContain("Paint", one);
    }

    [Fact]
    public void Every_programs_keys_are_printed()
    {
        using var all = new Session("shortcuts.app");
        all.Key(KeyP, Cmd, Shift);
        all.Frames(20);
        all.Key(Return);
        all.Frames(60);
        var text = File.ReadAllText(Directory.GetFiles(Path.Combine(all.Dir, "Printouts"), "*.prn").Single());
        foreach (var p in List())
        {
            Assert.Contains("\u001bW1\u001bE" + p.Name + "\u001bF\u001bW0\r\n", text);
            foreach (var l in p.Lines) Assert.Contains(l.What ?? l.Keys, text);
        }
        Assert.Equal(Of("NovaOS"), all.Rows());         // and the window as it was
    }
}
