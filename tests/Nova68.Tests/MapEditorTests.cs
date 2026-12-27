using System.Text.Json;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The Map Editor app (HD/system/apps/mapedit.s) in NovaOS: its tools drawn with the mouse,
/// undone, saved as an .amosmap; a map opened with its tileset through the file sheet, changed and
/// saved again with what else its file had.</summary>
[Collection(nameof(CpuCollection))]
public class MapEditorTests
{
    private const int KeyS = 0x16, KeyO = 0x12, KeyZ = 0x1D, KeyReturn = 0x28, LeftShift = 0xE1, LeftCmd = 0xE3;
    private const int ViewX = 6, ViewY = 34;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "mapedit.s"), options).Symbols;
    });

    /// <summary>NovaOS with the Map Editor open, on a drive of its own.</summary>
    private sealed class Editor : IDisposable
    {
        public readonly string Dir = Path.Combine(Path.GetTempPath(), $"nova68-map-{Guid.NewGuid():N}");
        private uint _app;
        private int _x0, _y0;                           // the screen's point of the view's top left
        public Machine M { get; } = new();

        public Editor(Action<string>? drive = null)
        {
            Directory.CreateDirectory(Path.Combine(Dir, "system", "apps"));
            foreach (var f in new[] { "novaos.n68", "icons.bin" })
                File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(Dir, "system", f));
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", "mapedit.app"), Path.Combine(Dir, "system", "apps", "mapedit.app"));
            drive?.Invoke(Dir);
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(Dir);
            M.Host.BootPath = "system/apps/mapedit.app";
            M.Host.AppLoaded += (_, at) => _app = at;
            M.Reset();
            Frames(90);
        }

        public void Dispose()
        {
            M.Dispose();
            Directory.Delete(Dir, true);
        }

        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        private uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        public long Long(string name) => M.Bus.Read32(At(name));
        public string Text(string name)
        {
            var b = new List<byte>();
            for (var a = At(name); M.Bus.Read8(a) != 0; a++) b.Add(M.Bus.Read8(a));
            return System.Text.Encoding.Latin1.GetString(b.ToArray());
        }

        public void SetText(string name, string text)
        {
            var a = At(name);
            foreach (var c in text) M.Bus.Write8(a++, (byte)c);
            M.Bus.Write8(a, 0);
        }

        /// <summary>The map's cell, as the app has it (−1 empty).</summary>
        public int Cell(int x, int y)
        {
            var img = (uint)Long("map_img");
            return (short)M.Bus.Read16(img + HostInterface.MapHeader + (uint)((y * Word("mw") + x) * 2));
        }

        public void Type(string s) { foreach (var c in s) { M.Input.Text(c.ToString()); Frames(3); } }

        public void Key(int code, bool cmd = false, bool shift = false)
        {
            if (cmd) M.Input.KeyDown(LeftCmd);
            if (shift) M.Input.KeyDown(LeftShift);
            Frames(2);
            M.Input.KeyDown(code); Frames(3); M.Input.KeyUp(code); Frames(2);
            if (shift) M.Input.KeyUp(LeftShift);
            if (cmd) M.Input.KeyUp(LeftCmd);
            Frames(5);
        }

        /// <summary>Where the view's top left is on the screen: the pointer over the map, then moved
        /// left and up until it leaves its cell (its edges).</summary>
        public void Find()
        {
            int px = 0, py = 0, hx = -1, hy = -1, size = Word("dsz");
            for (var t = 0; t < 60 && hx < 0; t++)
            {
                (px, py) = (40 + t * 6, 100 + t * 4);
                M.Input.MouseMove(px, py); Frames(2);
                (hx, hy) = (Word("hover_x"), Word("hover_y"));
            }
            Assert.True(hx >= 0 && hy >= 0, "the pointer is over the map");
            var x = px;
            while (true) { M.Input.MouseMove(x - 1, py); Frames(2); if (Word("hover_x") != hx) break; x--; }
            var y = py;
            while (true) { M.Input.MouseMove(px, y - 1); Frames(2); if (Word("hover_y") != hy) break; y--; }
            _x0 = x - (hx - Word("scroll_x")) * size;
            _y0 = y - (hy - Word("scroll_y")) * size;
        }

        private (int, int) Screen((int X, int Y) c)
        {
            var size = Word("dsz");
            return (_x0 + (c.X - Word("scroll_x")) * size + size / 2, _y0 + (c.Y - Word("scroll_y")) * size + size / 2);
        }

        /// <summary>A point of the window's contents on the screen.</summary>
        public (int, int) Contents(int x, int y) => (_x0 - ViewX + x, _y0 - ViewY + y);

        public void Drag((int, int) from, (int, int) to, int button = 0, bool shift = false)
        {
            if (shift) { M.Input.KeyDown(LeftShift); Frames(2); }
            var (ax, ay) = Screen(from);
            M.Input.MouseMove(ax, ay); Frames(3);
            M.Input.MouseButton(button, true); Frames(3);
            var (bx, by) = Screen(to);
            M.Input.MouseMove(bx, by); Frames(3);
            M.Input.MouseButton(button, false); Frames(3);
            if (shift) { M.Input.KeyUp(LeftShift); Frames(2); }
        }

        public void Click((int, int) cell, int button = 0) => Drag(cell, cell, button);

        public void ClickAt((int X, int Y) p, bool shift = false)
        {
            if (shift) { M.Input.KeyDown(LeftShift); Frames(2); }
            M.Input.MouseMove(p.X, p.Y); Frames(3);
            M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(5);
            if (shift) { M.Input.KeyUp(LeftShift); Frames(2); }
        }
    }

    private static int[] Data(string path)
    {
        using var doc = JsonDocument.Parse(File.ReadAllText(path));
        return doc.RootElement.GetProperty("Data").EnumerateArray().Select(e => e.GetInt32()).ToArray();
    }

    [Fact]
    public void The_tools_draw_undo_and_the_map_is_saved()
    {
        using var e = new Editor();
        Assert.Equal(40, e.Word("mw"));
        Assert.Equal(12, e.Word("mh"));
        e.Type("--");                                   // the zoom: cells of 16 pixels
        Assert.Equal(16, e.Word("dsz"));
        e.Find();

        const int w = 40, h = 12;
        var want = Enumerable.Repeat(-1, w * h).ToArray();
        void Set(int x, int y, int v) => want[y * w + x] = v;

        e.Type("]]]");                                  // the Pencil with tile 3, dragged along a row
        Assert.Equal(3, e.Word("chosen"));
        e.Drag((1, 1), (5, 1));
        for (var x = 1; x <= 5; x++) Set(x, 1, 3);

        e.Type("l]]]]");                                // a Line with tile 7, slanting
        Assert.Equal(1, e.Word("tool"));
        e.Drag((0, 3), (4, 7));
        for (var i = 0; i <= 4; i++) Set(i, 3 + i, 7);

        e.Type("b[[[[[");                               // a Box's edge with tile 2 (Shift)
        Assert.Equal(2, e.Word("chosen"));
        e.Drag((14, 5), (10, 2), shift: true);
        for (var y = 2; y <= 5; y++)
            for (var x = 10; x <= 14; x++)
                if (x == 10 || x == 14 || y == 2 || y == 5) Set(x, y, 2);

        e.Type("f]]]]]]]");                             // Fill with tile 9: all empty but the box's inside
        e.Click((20, 8));
        var seen = new Queue<int>([8 * w + 20]);
        while (seen.Count > 0)
        {
            var c = seen.Dequeue();
            if (want[c] != -1) continue;
            want[c] = 9;
            int cx = c % w, cy = c / w;
            if (cx > 0) seen.Enqueue(c - 1);
            if (cx < w - 1) seen.Enqueue(c + 1);
            if (cy > 0) seen.Enqueue(c - w);
            if (cy < h - 1) seen.Enqueue(c + w);
        }
        Assert.Equal(-1, e.Cell(12, 3));

        e.Type("p");                                    // the right button empties
        e.Click((3, 1), button: 1);
        Assert.Equal(-1, e.Cell(3, 1));
        e.Key(KeyZ, cmd: true);                         // undone …
        Assert.Equal(3, e.Cell(3, 1));
        e.Key(KeyZ, cmd: true, shift: true);            // … done again
        Assert.Equal(-1, e.Cell(3, 1));
        Set(3, 1, -1);

        e.Type("i");                                    // the Pick tool chooses what is there
        e.Click((0, 3));
        Assert.Equal(7, e.Word("chosen"));

        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
                Assert.True(want[y * w + x] == e.Cell(x, y), $"cell {x}, {y}: {e.Cell(x, y)}, not {want[y * w + x]}");
        Assert.Equal(1, e.Word("modified"));

        e.SetText("map_path", "/t.amosmap");            // saved where it has a file
        e.Key(KeyS, cmd: true);
        Assert.Equal(0, e.Word("modified"));
        var file = Path.Combine(e.Dir, "t.amosmap");
        Assert.True(File.Exists(file));
        using (var doc = JsonDocument.Parse(File.ReadAllText(file)))
        {
            Assert.Equal(40, doc.RootElement.GetProperty("Width").GetInt32());
            Assert.Equal(12, doc.RootElement.GetProperty("Height").GetInt32());
            Assert.False(doc.RootElement.TryGetProperty("Tileset", out _));
        }
        Assert.Equal(want, Data(file));
    }

    [Fact]
    public void Its_menu_ticks_the_grid_and_the_ticked_item_still_turns_it_off()
    {
        using var e = new Editor();
        void Click(int x, int y)
        {
            e.M.Input.MouseMove(x, y); e.Frames(15);
            e.M.Input.MouseButton(0, true); e.Frames(2); e.M.Input.MouseButton(0, false); e.Frames(8);
        }
        Assert.Equal(0, e.Word("mi_grid") & 0x4000);
        e.Type("g");                                    // the grid on: Grid ticked (MENU_CHECKED)
        Assert.Equal(1, e.Word("grid"));
        Assert.Equal(0x4000 | 8, e.Word("mi_grid") & 0x7FFF);
        Click(306, 8);                                  // Map → Grid (after New, Open, Save, Save As, a line,
        Click(330, 18 + 3 + (17 * 7) + (7 * 2) + 8);   // Tileset, a line, Undo, Redo): given as M_GRID, off
        Assert.Equal(0, e.Word("grid"));
        Assert.Equal(0, e.Word("mi_grid") & 0x4000);
    }

    [Fact]
    public void A_Tiled_map_opens_with_its_tileset_and_is_saved_beside_it_never_over_it()
    {
        const string tmx = """
            <?xml version="1.0" encoding="UTF-8"?>
            <map version="1.10" orientation="orthogonal" width="4" height="2" tilewidth="32" tileheight="32" infinite="0">
             <tileset firstgid="1" name="ground" tilewidth="32" tileheight="32" tilecount="4" columns="4">
              <image source="tiles.png" width="128" height="32"/>
             </tileset>
             <layer id="1" name="Ground" width="4" height="2">
              <data encoding="csv">
            1,2,0,3,
            4,4,4,4
            </data>
             </layer>
            </map>
            """;
        using var e = new Editor(dir =>
        {
            Directory.CreateDirectory(Path.Combine(dir, "maps"));
            File.Copy(Path.Combine(Root(), "HD", "examples", "basic", "pictures", "ground_tiles.png"), Path.Combine(dir, "maps", "tiles.png"));
            File.WriteAllText(Path.Combine(dir, "maps", "level.tmx"), tmx);
        });
        e.Key(KeyO, cmd: true);
        e.Type("ma");
        e.Key(KeyReturn);
        e.Type("le");
        e.Key(KeyReturn);
        Assert.Equal("/maps/level.amosmap", e.Text("map_path"));      // (to be saved beside it)
        Assert.Equal((4, 2), (e.Word("mw"), e.Word("mh")));
        Assert.Equal(1, e.Word("has_sheet"));
        Assert.Equal("/maps/tiles.png", e.Text("tileset_abs"));
        Assert.Equal(32, e.Word("tile_sz"));
        int[] cells = [0, 1, -1, 2, 3, 3, 3, 3];
        for (var i = 0; i < cells.Length; i++) Assert.Equal(cells[i], e.Cell(i % 4, i / 4));
        e.Key(KeyS, cmd: true);
        Assert.Equal(tmx, File.ReadAllText(Path.Combine(e.Dir, "maps", "level.tmx")));
        var saved = JsonDocument.Parse(File.ReadAllText(Path.Combine(e.Dir, "maps", "level.amosmap"))).RootElement;
        Assert.Equal(cells, saved.GetProperty("Data").EnumerateArray().Select(c => c.GetInt32()));
        Assert.Equal("tiles.png", saved.GetProperty("Tileset").GetString());
    }

    [Fact]
    public void A_map_opens_with_its_tileset_changes_and_keeps_what_its_file_had()
    {
        var cells = new[] { 0, 1, -1, -1, 2, 3, -1, 0, 0, 1, -1, -1, 3, 3, 3, 3, 3, 3 };
        using var e = new Editor(dir =>
        {
            Directory.CreateDirectory(Path.Combine(dir, "maps"));
            File.Copy(Path.Combine(Root(), "HD", "examples", "basic", "pictures", "ground_tiles.png"), Path.Combine(dir, "maps", "tiles.png"));
            File.WriteAllText(Path.Combine(dir, "maps", "level.amosmap"),
                JsonSerializer.Serialize(new { Width = 6, Height = 3, Data = cells, Tileset = "tiles.png", TileSize = 32, Author = "Test" }));
        });

        e.Key(KeyO, cmd: true);                         // Open: into maps, the level chosen by its letters
        Assert.NotEqual(0, e.Word("fs_on"));
        e.Type("ma");
        e.Key(KeyReturn);
        e.Type("le");
        e.Key(KeyReturn);
        Assert.Equal(0, e.Word("fs_on"));
        Assert.Equal("/maps/level.amosmap", e.Text("map_path"));
        Assert.Equal(6, e.Word("mw"));
        Assert.Equal(3, e.Word("mh"));
        Assert.Equal(1, e.Word("has_sheet"));           // its tileset, from its folder: 4 tiles of 32
        Assert.Equal("/maps/tiles.png", e.Text("tileset_abs"));
        Assert.Equal(32, e.Word("tile_sz"));
        Assert.Equal(128, e.Word("sheet_w"));
        Assert.Equal(4, e.Word("tile_count"));
        Assert.Equal(32, e.Word("dsz"));                // (the zoom: its tiles' own size, all its rows shown)
        for (var i = 0; i < cells.Length; i++) Assert.Equal(cells[i], e.Cell(i % 6, i / 6));

        e.Type("--");                                   // drawn on with its third tile
        e.Find();
        e.Type("]]");
        e.Click((2, 0));
        Assert.Equal(2, e.Cell(2, 0));

        var (sx, sy) = e.Contents(222 + 76 - 8, 4 + 11);    // the width's stepper, with Shift: ten more
        e.ClickAt((sx, sy), shift: true);
        Assert.Equal(16, e.Word("mw"));
        Assert.Equal(2, e.Cell(2, 0));                  // (what it had kept, the rest empty)
        Assert.Equal(3, e.Cell(5, 2));
        Assert.Equal(-1, e.Cell(15, 2));
        e.Key(KeyZ, cmd: true);                         // undone: as it was
        Assert.Equal(6, e.Word("mw"));
        Assert.Equal(3, e.Cell(5, 2));

        e.Key(KeyS, cmd: true);
        Assert.Equal(0, e.Word("modified"));
        var file = Path.Combine(e.Dir, "maps", "level.amosmap");
        using (var doc = JsonDocument.Parse(File.ReadAllText(file)))
        {
            Assert.Equal("Test", doc.RootElement.GetProperty("Author").GetString());
            Assert.Equal("tiles.png", doc.RootElement.GetProperty("Tileset").GetString());
            Assert.Equal(32, doc.RootElement.GetProperty("TileSize").GetInt32());
            Assert.Equal(6, doc.RootElement.GetProperty("Width").GetInt32());
        }
        var want = (int[])cells.Clone();
        want[2] = 2;
        Assert.Equal(want, Data(file));

        e.Key(KeyS, cmd: true, shift: true);            // Save As: a new name in its folder
        Assert.NotEqual(0, e.Word("fs_on"));
        e.Type("copy");
        e.Key(KeyReturn);
        Assert.Equal(0, e.Word("fs_on"));
        Assert.Equal("/maps/copy.amosmap", e.Text("map_path"));
        Assert.Equal(want, Data(Path.Combine(e.Dir, "maps", "copy.amosmap")));
    }
}
