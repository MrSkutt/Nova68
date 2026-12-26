using System.IO.Compression;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Tiled's maps (<see cref="TiledMap"/>): .tmx and .tmj, their encodings and tilesets, and TILE LOAD and MAP LOAD reading them.</summary>
[Collection(nameof(CpuCollection))]
public class TiledTests
{
    private static string Dir() => Directory.CreateTempSubdirectory("tiled").FullName;

    private static string Base64(uint[] gids, string? compression)
    {
        var bytes = gids.SelectMany(BitConverter.GetBytes).ToArray();
        if (compression is null) return Convert.ToBase64String(bytes);
        var m = new MemoryStream();
        using (Stream z = compression == "zlib" ? new ZLibStream(m, CompressionLevel.Optimal, true) : new GZipStream(m, CompressionLevel.Optimal, true))
            z.Write(bytes);
        return Convert.ToBase64String(m.ToArray());
    }

    [Fact]
    public void A_tmx_with_its_tileset_beside_in_CSV_Base64_and_tiles()
    {
        var dir = Dir();
        try
        {
            File.WriteAllText(Path.Combine(dir, "blocks.tsx"), """
                <?xml version="1.0" encoding="UTF-8"?>
                <tileset version="1.10" name="blocks" tilewidth="16" tileheight="16" tilecount="6" columns="3">
                 <image source="pictures/blocks.png" width="48" height="32"/>
                </tileset>
                """);
            uint h = 0x80000000;
            File.WriteAllText(Path.Combine(dir, "level.tmx"), $"""
                <?xml version="1.0" encoding="UTF-8"?>
                <map version="1.10" orientation="orthogonal" width="3" height="2" tilewidth="16" tileheight="16" infinite="0">
                 <tileset firstgid="1" source="blocks.tsx"/>
                 <layer id="1" name="Back" width="3" height="2">
                  <data encoding="csv">
                1,2,3,
                0,{h | 5},6
                </data>
                 </layer>
                 <group name="Things">
                  <layer id="2" name="Front" width="3" height="2" visible="0">
                   <data encoding="base64" compression="zlib">{Base64([0, 4, 0, 1, 0, 0], "zlib")}</data>
                  </layer>
                  <objectgroup name="Spawns"/>
                  <layer id="3" name="Old" width="3" height="2">
                   <data><tile gid="2"/><tile/><tile gid="2"/><tile/><tile gid="3"/><tile/></data>
                  </layer>
                 </group>
                 <layer id="4" name="Packed" width="3" height="2">
                  <data encoding="base64" compression="gzip">{Base64([6, 5, 4, 3, 2, 1], "gzip")}</data>
                 </layer>
                 <layer id="5" name="Plain" width="3" height="2">
                  <data encoding="base64">{Base64([1, 1, 1, 0, 0, 0], null)}</data>
                 </layer>
                </map>
                """);
            var map = TiledMap.Read(Path.Combine(dir, "level.tmx"));
            Assert.Equal((3, 2, 16, 16), (map.Width, map.Height, map.TileWidth, map.TileHeight));
            Assert.Equal(["Back", "Front", "Old", "Packed", "Plain"], map.Layers.Select(l => l.Name));
            Assert.False(map.Layers[1].Visible);
            var set = Assert.Single(map.Tilesets);
            Assert.Equal((1, "blocks", 3, 6), (set.FirstGid, set.Name, set.Columns, set.TileCount));
            Assert.Equal(Path.Combine(dir, "pictures", "blocks.png"), set.Image);                // from the tileset's folder

            var back = map.Cells(map.Layers[0]);
            Assert.Equal([0, 1, 2, -1, 4 | TiledMap.CellFlipX, 5], back.Cells);                   // a flipped tile is its tile, turned over
            Assert.Equal(1, back.Flipped);
            Assert.Same(set, back.Tileset);
            Assert.Equal([-1, 3, -1, 0, -1, -1], map.Cells(map.Find("front")!).Cells);           // (the name's case ignored)
            Assert.Equal([1, -1, 1, -1, 2, -1], map.Cells(map.Find("Old")!).Cells);
            Assert.Equal([5, 4, 3, 2, 1, 0], map.Cells(map.Find("Packed")!).Cells);
            Assert.Equal([0, 0, 0, -1, -1, -1], map.Cells(map.Find("Plain")!).Cells);
            Assert.Equal("Back", map.Find(null)!.Name);
            Assert.Null(map.Find("Spawns"));                                                      // objects are not tiles
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_tmj_with_two_tilesets_an_infinite_map_and_what_cannot_be_read()
    {
        var dir = Dir();
        try
        {
            File.WriteAllText(Path.Combine(dir, "level.tmj"), """
                {"type":"map","orientation":"orthogonal","width":2,"height":2,"tilewidth":8,"tileheight":8,"infinite":false,
                 "tilesets":[{"firstgid":1,"name":"ground","tilewidth":8,"tileheight":8,"tilecount":4,"columns":2,"margin":1,"spacing":2,
                              "image":"ground.png","imagewidth":20,"imageheight":20,"transparentcolor":"#ff00ff"},
                             {"firstgid":5,"source":"sky.tsj"}],
                 "layers":[{"type":"tilelayer","name":"Ground","width":2,"height":2,"data":[1,2,0,4]},
                           {"type":"group","name":"G","layers":[{"type":"tilelayer","name":"Sky","width":2,"height":2,"data":[5,6,7,0]}]},
                           {"type":"tilelayer","name":"Both","width":2,"height":2,"data":[1,5,0,0]}]}
                """);
            File.WriteAllText(Path.Combine(dir, "sky.tsj"), """
                {"name":"sky","tilewidth":8,"tileheight":8,"tilecount":4,"columns":4,"image":"sky.png","imagewidth":32,"imageheight":8}
                """);
            var map = TiledMap.Read(Path.Combine(dir, "level.tmj"));
            Assert.Equal(["Ground", "Sky", "Both"], map.Layers.Select(l => l.Name));
            Assert.Equal((1, 2, 0xFF00FFu), (map.Tilesets[0].Margin, map.Tilesets[0].Spacing, map.Tilesets[0].Transparent!.Value));
            Assert.Equal([0, 1, -1, 3], map.Cells(map.Layers[0]).Cells);
            var sky = map.Cells(map.Layers[1]);
            Assert.Equal([0, 1, 2, -1], sky.Cells);                                                // from the second tileset's first
            Assert.Equal("sky", sky.Tileset!.Name);
            var both = Assert.Throws<InvalidDataException>(() => map.Cells(map.Layers[2]));
            Assert.Contains("two tilesets, ground and sky", both.Message);

            // An infinite map: its chunks, wherever they are, make one map
            File.WriteAllText(Path.Combine(dir, "wide.tmj"), """
                {"orientation":"orthogonal","width":0,"height":0,"tilewidth":8,"tileheight":8,"infinite":true,
                 "tilesets":[{"firstgid":1,"name":"t","tilewidth":8,"tileheight":8,"tilecount":4,"columns":2,"image":"t.png"}],
                 "layers":[{"type":"tilelayer","name":"L","chunks":[{"x":-2,"y":0,"width":2,"height":1,"data":[1,2]},
                                                                  {"x":2,"y":1,"width":2,"height":1,"data":[3,4]}]}]}
                """);
            var wide = TiledMap.Read(Path.Combine(dir, "wide.tmj"));
            Assert.Equal((6, 2), (wide.Width, wide.Height));
            Assert.Equal([0, 1, -1, -1, -1, -1, -1, -1, -1, -1, 2, 3], wide.Cells(wide.Layers[0]).Cells);

            File.WriteAllText(Path.Combine(dir, "iso.tmx"), """<map orientation="isometric" width="1" height="1" tilewidth="32" tileheight="16"/>""");
            Assert.Contains("only orthogonal", Assert.Throws<InvalidDataException>(() => TiledMap.Read(Path.Combine(dir, "iso.tmx"))).Message);
            File.WriteAllText(Path.Combine(dir, "zstd.tmx"), """
                <map orientation="orthogonal" width="1" height="1" tilewidth="8" tileheight="8">
                 <layer name="L" width="1" height="1"><data encoding="base64" compression="zstd">AAAAAA==</data></layer>
                </map>
                """);
            Assert.Contains("zlib or gzip", Assert.Throws<InvalidDataException>(() => TiledMap.Read(Path.Combine(dir, "zstd.tmx"))).Message);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Objects_are_read_from_tmx_and_tmj_and_MAP_OBJECTS_puts_their_places_in_arrays()
    {
        const uint Mailbox = 0x03F0_0000;
        var dir = Dir();
        try
        {
            File.WriteAllText(Path.Combine(dir, "level.tmx"), """
                <map orientation="orthogonal" width="4" height="2" tilewidth="16" tileheight="16" infinite="0">
                 <layer name="Ground" width="4" height="2"><data encoding="csv">0,0,0,0,0,0,0,0</data></layer>
                 <objectgroup name="Things">
                  <object id="1" name="coin" x="16" y="8"/>
                  <object id="2" name="coin" x="40.4" y="20.6" width="8" height="8"/>
                  <object id="3" name="door" class="exit" gid="5" x="48" y="32" width="16" height="16"/>
                 </objectgroup>
                 <group name="G"><objectgroup name="Enemies"><object id="4" type="bat" x="1" y="2"/></objectgroup></group>
                </map>
                """);
            var map = TiledMap.Read(Path.Combine(dir, "level.tmx"));
            Assert.Equal(4, map.Things.Count);
            Assert.Equal(new TiledMap.Thing("Things", "door", "exit", 48, 16, 16, 16), map.Things[2]);     // a tile object: its top
            Assert.Equal(2, map.ThingsCalled("COIN").Count);
            Assert.Equal("door", Assert.Single(map.ThingsCalled("exit")).Name);
            Assert.Equal("bat", Assert.Single(map.ThingsCalled("Enemies")).Type);

            File.WriteAllText(Path.Combine(dir, "wide.tmj"), """
                {"orientation":"orthogonal","tilewidth":8,"tileheight":8,"infinite":true,"tilesets":[],
                 "layers":[{"type":"tilelayer","name":"L","chunks":[{"x":-2,"y":-1,"width":2,"height":1,"data":[0,0]},{"x":0,"y":0,"width":2,"height":1,"data":[0,0]}]},
                           {"type":"objectgroup","name":"O","objects":[{"name":"start","type":"","x":0,"y":0},{"name":"key","class":"pick","gid":3,"x":8,"y":16,"width":8,"height":8}]}]}
                """);
            var wide = TiledMap.Read(Path.Combine(dir, "wide.tmj"));
            Assert.Equal((16.0, 8.0), (wide.Things[0].X, wide.Things[0].Y));                     // from the chunks' corner, (−2, −1) cells
            Assert.Equal(("pick", 24.0, 16.0), (wide.Things[1].Type, wide.Things[1].X, wide.Things[1].Y));

            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                MAP OBJECTS "level.tmx", "coin", CX(), CY(), N
                MAP OBJECTS "level.tmx", "exit", EX#(), EY#()
                POKE {Mailbox}, N
                FOR I = 0 TO N - 1 : POKE {Mailbox} + 1 + I * 2, CX(I) : POKE {Mailbox} + 2 + I * 2, CY(I) : NEXT
                POKE {Mailbox} + 8, EX#(0) / 2 : POKE {Mailbox} + 9, EY#(0)
                POKE {Mailbox} + 16, 1
                DO : WAIT VBL : LOOP
                """);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(AppContext.BaseDirectory[..AppContext.BaseDirectory.IndexOf("tests", StringComparison.Ordinal)], "sdk"));
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 300 && m.Bus.Read8(Mailbox + 16) == 0; i++) m.RunFrame();
            Assert.Equal([2, 16, 8, 40, 21], Enumerable.Range(0, 5).Select(i => (int)m.Bus.Read8(Mailbox + (uint)i)));
            Assert.Equal([24, 16], new[] { (int)m.Bus.Read8(Mailbox + 8), m.Bus.Read8(Mailbox + 9) });

            File.WriteAllText(Path.Combine(dir, "test.bas"), "MAP OBJECTS \"level.tmx\", \"gem\", X(), Y()\n");
            var bad = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.Contains("has no object called \"gem\" (its objects' names: coin, door; types: exit, bat; layers: Things, Enemies)", string.Join("\n", bad.Errors));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_tileset_with_a_margin_spacing_and_a_colour_to_see_through_is_cut_as_Tiled_cuts_it()
    {
        var dir = Dir();
        try
        {
            // 2 × 2 tiles of 8, a margin of 1 and 2 between: tile k is filled with colour k + 1, the rest magenta
            const uint Magenta = 0xFFFF00FF;
            var px = Enumerable.Repeat(Magenta, 20 * 20).ToArray();
            for (var t = 0; t < 4; t++)
                for (var y = 0; y < 8; y++)
                    for (var x = 0; x < 8; x++)
                        px[(1 + t / 2 * 10 + y) * 20 + 1 + t % 2 * 10 + x] = 0xFF000000 | (uint)(t + 1) * 0x101010;
            px[1 * 20 + 1] = Magenta;                                                              // a see-through pixel in tile 0
            File.WriteAllBytes(Path.Combine(dir, "ground.png"), BasicTests.MakePng(20, 20, px));
            var set = new ImageSet();
            set.AddTileset(Path.Combine(dir, "ground.png"), 8, 1, new ImageSet.Cut(1, 2, 2, 4, 0xFF00FF));
            var e = Assert.Single(set.Entries);
            Assert.Equal(4, e.Count);
            for (var t = 0; t < 4; t++)
                Assert.All(e.Frames[t].Skip(t == 0 ? 1 : 0), c => Assert.Equal(0xFF000000 | (uint)(t + 1) * 0x101010, c));
            Assert.Equal(0u, e.Frames[0][0] >> 24);                                                // see-through
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_meadow_example_walks_Bean_over_a_Tiled_map_and_picks_up_its_coins()
    {
        var root = AppContext.BaseDirectory[..AppContext.BaseDirectory.IndexOf("tests", StringComparison.Ordinal)];
        var basic = Path.Combine(root, "HD", "examples", "basic");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(root, "sdk"));
        var r = BasicCompiler.CompileFile(Path.Combine(basic, "meadow.bas"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(basic, "meadow.n68")), r.Assembly.Output);      // (the one on HD is its build)

        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(basic);
        m.Host.BootPath = "meadow.n68";
        m.Reset();
        for (var i = 0; i < 90; i++) m.RunFrame();
        const uint Sprites = 0xFF01_0000 + 0x2000;
        int CoinsShown() => Enumerable.Range(10, 32).Count(n => (m.Bus.Read16(Sprites + (uint)n * 0x20) & 1) != 0);
        Assert.Equal(32, CoinsShown());                                                    // the map's 32 coins
        var standing = m.Bus.Read32(Sprites + 0x20 + 8);
        m.Input.KeyDown(79);                                                               // Right
        for (var i = 0; i < 150; i++) m.RunFrame();
        m.Input.KeyUp(79);
        Assert.Equal(standing, m.Bus.Read32(Sprites + 0x20 + 8));                          // on the same ground
        Assert.InRange(CoinsShown(), 26, 29);                                              // the coins on the ground taken

        // The trees' crowns are a tile and the same turned over
        const uint Back = 0xFF01_0000 + 0x100 + 0x20;
        var map = m.Bus.Read32(Back + 8);
        var cells = Enumerable.Range(0, 80 * 23).Select(i => (int)m.Bus.Read16(map + (uint)i * 2)).ToArray();
        Assert.Contains(cells, c => (c & 0x1000) != 0 && (c & 0xFFF) == 12);
    }

    [Fact]
    public void Tiles_turned_over_in_Tiled_are_turned_over_on_the_screen()
    {
        var dir = Dir();
        try
        {
            // Two tiles of 32: the first red at its left and blue at its right, the second green at its top and white below
            uint Pixel(int x, int y) => x < 32 ? (x < 16 ? 0xFFFF0000u : 0xFF0000FFu) : (y < 16 ? 0xFF00FF00u : 0xFFFFFFFFu);
            File.WriteAllBytes(Path.Combine(dir, "tiles.png"), BasicTests.MakePng(64, 32, Enumerable.Range(0, 64 * 32).Select(i => Pixel(i % 64, i / 64)).ToArray()));
            File.WriteAllText(Path.Combine(dir, "flip.tmx"), $"""
                <map orientation="orthogonal" width="3" height="1" tilewidth="32" tileheight="32" infinite="0">
                 <tileset firstgid="1" name="tiles" tilewidth="32" tileheight="32" tilecount="2" columns="2">
                  <image source="tiles.png" width="64" height="32"/>
                 </tileset>
                 <layer name="Back" width="3" height="1"><data encoding="csv">{0x80000001u},{0x40000002u},1</data></layer>
                </map>
                """);
            File.WriteAllText(Path.Combine(dir, "test.bas"), """
                SCREEN SELECT 1
                TILE LOAD "flip.tmx"
                MAP LOAD "flip.tmx"
                TILE DRAW 0, 0
                DO : WAIT VBL : LOOP
                """);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(AppContext.BaseDirectory[..AppContext.BaseDirectory.IndexOf("tests", StringComparison.Ordinal)], "sdk"));
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            Assert.Contains("NB_FLIPS equ 1", r.Asm);
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();

            // The video chip's map: each tile of 32 is 2 x 2 of its 16, turned over and the other way round
            const uint Layer = 0xFF01_0000 + 0x100 + 0x20;
            Assert.Equal(6, m.Bus.Read16(Layer + 2));
            var map = m.Bus.Read32(Layer + 8);
            int Entry(int x, int y) => m.Bus.Read16(map + (uint)(y * 6 + x) * 2);
            const int X = 0x1000, Y = 0x2000;
            Assert.Equal([2 | X, 1 | X, 7 | Y, 8 | Y, 1, 2], Enumerable.Range(0, 6).Select(x => Entry(x, 0)));
            Assert.Equal([4 | X, 3 | X, 5 | Y, 6 | Y, 3, 4], Enumerable.Range(0, 6).Select(x => Entry(x, 1)));

            // and on the screen: blue then red; white over green; red then blue as it was
            uint At(int x, int y) => m.Screen[y * m.Video.ScreenWidth + x] & 0xFFFFFF;
            Assert.Equal((0x0000FFu, 0xFF0000u), (At(4, 8), At(20, 8)));
            Assert.Equal((0xFFFFFFu, 0x00FF00u), (At(40, 4), At(40, 24)));
            Assert.Equal((0xFF0000u, 0x0000FFu), (At(68, 8), At(84, 8)));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void TILE_LOAD_and_MAP_LOAD_read_a_layer_of_a_Tiled_map()
    {
        const uint Mailbox = 0x03F0_0000;
        var dir = Dir();
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "tiles.png"), BasicTests.MakePng(48, 16, Enumerable.Range(0, 48 * 16).Select(i => 0xFF000000 | (uint)(i % 48 / 16 + 1) * 0x402010).ToArray()));
            File.WriteAllText(Path.Combine(dir, "level.tmx"), """
                <map orientation="orthogonal" width="4" height="2" tilewidth="16" tileheight="16" infinite="0">
                 <tileset firstgid="1" name="tiles" tilewidth="16" tileheight="16" tilecount="3" columns="3">
                  <image source="tiles.png" width="48" height="16"/>
                 </tileset>
                 <layer name="Back" width="4" height="2"><data encoding="csv">1,1,1,1,2,2,2,2</data></layer>
                 <layer name="Front" width="4" height="2"><data encoding="csv">0,3,0,0,0,0,2,0</data></layer>
                </map>
                """);
            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                SCREEN SELECT 1
                TILE LOAD "level.tmx"
                MAP LOAD "level.tmx"
                SCREEN SELECT 2
                TILE LOAD "level.tmx", "Front"
                MAP LOAD "level.tmx", "Front"
                FOR Y = 0 TO 1 : FOR X = 0 TO 3
                  POKE {Mailbox} + Y * 4 + X, TILE(1, X * 16, Y * 16) + 1
                  POKE {Mailbox} + 8 + Y * 4 + X, TILE(2, X * 16, Y * 16) + 1
                NEXT : NEXT
                POKE {Mailbox} + 16, 1
                DO : WAIT VBL : LOOP
                """);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(AppContext.BaseDirectory[..AppContext.BaseDirectory.IndexOf("tests", StringComparison.Ordinal)], "sdk"));
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 300 && m.Bus.Read8(Mailbox + 16) == 0; i++) m.RunFrame();
            var got = Enumerable.Range(0, 16).Select(i => (int)m.Bus.Read8(Mailbox + (uint)i) - 1).ToArray();
            Assert.Equal([0, 0, 0, 0, 1, 1, 1, 1], got[..8]);
            Assert.Equal([-1, 2, -1, -1, -1, -1, 1, -1], got[8..].Select(v => v == 254 ? -1 : v));

            // A layer it does not have: the error names those it has
            File.WriteAllText(Path.Combine(dir, "test.bas"), "MAP LOAD \"level.tmx\", \"Middle\"\n");
            var bad = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.False(bad.Success);
            Assert.Contains("has no layer \"Middle\" (its tile layers are Back, Front)", string.Join("\n", bad.Errors));

            // Files that cannot be read are errors, not a compiler that stops (as it once did)
            File.WriteAllText(Path.Combine(dir, "test.bas"), "SPRITE LOAD 1, \"gone.png\"\nTILE LOAD \"gone.tmx\"\nMAP LOAD \"gone.amosmap\"\nIMAGE LOAD 2, \"gone.png\"\n");
            var gone = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.False(gone.Success);
            Assert.Equal(4, gone.Errors.Count);
        }
        finally { Directory.Delete(dir, true); }
    }
}
