using System.Buffers.Binary;
using System.Text;
using System.Text.Json.Nodes;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>HOST_MAPREAD and HOST_MAPWRITE: the map editors' .amosmap as an image a program edits.</summary>
[Collection(nameof(CpuCollection))]
public class MapFileTests
{
    private const uint HostBase = 0xFF05_0000;

    private static int Command(Machine m, uint command, params object[] args)
    {
        var at = 0x200000u;
        for (var i = 0; i < args.Length; i++)
        {
            uint value;
            if (args[i] is string s)
            {
                Encoding.UTF8.GetBytes(s + "\0").CopyTo(m.Bus.Ram, at);
                value = at;
                at += 0x400;
            }
            else value = (uint)(int)args[i];
            m.Bus.Write32(HostBase + 4 + (uint)i * 4, value);
        }
        m.Bus.Write32(HostBase, command);
        return (int)m.Bus.Read32(HostBase + 0x10);
    }

    [Fact]
    public void A_map_is_read_as_an_image_and_written_back_its_other_fields_kept()
    {
        var drive = Path.Combine(Path.GetTempPath(), $"nova68-maps-{Guid.NewGuid():N}");
        Directory.CreateDirectory(drive);
        File.WriteAllText(Path.Combine(drive, "level.amosmap"), """{"Width": 3, "Height": 2, "Data": [-1, 0, 5, 7, -1, 2], "Author": "me"}""");
        File.WriteAllText(Path.Combine(drive, "broken.amosmap"), """{"Width": 3, "Height": 2, "Data": [1]}""");
        try
        {
            using var m = new Machine();
            m.Host.Mount(drive);
            const int buffer = 0x300000;
            var length = Command(m, HostInterface.CmdMapRead, "/level.amosmap", buffer, 0x10000);
            Assert.Equal(HostInterface.MapHeader + 12, length);
            Assert.Equal("N68M", Encoding.ASCII.GetString(m.Bus.Ram, buffer, 4));
            Assert.Equal((3, 2, 0), (m.Bus.Read16(buffer + 4), m.Bus.Read16(buffer + 6), m.Bus.Read16(buffer + 8)));
            Assert.Equal(0, m.Bus.Ram[buffer + 12]);                                    // (no tileset said)
            short Cell(int i) => (short)m.Bus.Read16((uint)(buffer + HostInterface.MapHeader + i * 2));
            Assert.Equal(new short[] { -1, 0, 5, 7, -1, 2 }, Enumerable.Range(0, 6).Select(Cell));

            m.Bus.Write16((uint)(buffer + HostInterface.MapHeader + 2), 9);              // a cell changed, its tileset said
            m.Bus.Write16(buffer + 8, 16);
            Encoding.UTF8.GetBytes("tiles/forest.png\0").CopyTo(m.Bus.Ram, buffer + 12);
            Assert.Equal(0, Command(m, HostInterface.CmdMapWrite, "/level.amosmap", buffer));
            var json = JsonNode.Parse(File.ReadAllText(Path.Combine(drive, "level.amosmap")))!.AsObject();
            Assert.Equal("me", (string?)json["Author"]);
            Assert.Equal([-1, 9, 5, 7, -1, 2], json["Data"]!.AsArray().Select(n => (int)n!).ToArray());
            Assert.Equal(("tiles/forest.png", 16), ((string?)json["Tileset"], (int)json["TileSize"]!));

            Assert.Equal(0, Command(m, HostInterface.CmdMapWrite, "/new.amosmap", buffer));   // a new one
            Assert.Equal(HostInterface.MapHeader + 12, Command(m, HostInterface.CmdMapRead, "/new.amosmap", 0x340000, 0x10000));
            Assert.Equal("tiles/forest.png", Encoding.UTF8.GetString(m.Bus.Ram, 0x340000 + 12, 16));
            Assert.Equal(16, m.Bus.Read16(0x340000 + 8));

            Assert.Equal(HostInterface.ErrDamaged, Command(m, HostInterface.CmdMapRead, "/broken.amosmap", buffer, 0x10000));
            Assert.Equal(HostInterface.ErrNotFound, Command(m, HostInterface.CmdMapRead, "/none.amosmap", buffer, 0x10000));
            m.Bus.Write32(buffer, 0);                                                    // not an image
            Assert.Equal(HostInterface.ErrBadArgument, Command(m, HostInterface.CmdMapWrite, "/level.amosmap", buffer));
        }
        finally { Directory.Delete(drive, true); }
    }

    [Fact]
    public void A_Tiled_map_is_read_as_its_first_layer_its_tileset_from_its_folder()
    {
        var drive = Path.Combine(Path.GetTempPath(), $"nova68-maps-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(drive, "levels", "art"));
        File.WriteAllText(Path.Combine(drive, "levels", "one.tmx"), """
            <?xml version="1.0" encoding="UTF-8"?>
            <map version="1.10" orientation="orthogonal" width="3" height="2" tilewidth="16" tileheight="16" infinite="0">
             <tileset firstgid="1" name="blocks" tilewidth="16" tileheight="16" tilecount="6" columns="3">
              <image source="art/blocks.png" width="48" height="32"/>
             </tileset>
             <layer id="1" name="Back" width="3" height="2">
              <data encoding="csv">
            1,2,3,
            0,2147483653,6
            </data>
             </layer>
            </map>
            """);
        try
        {
            using var m = new Machine();
            m.Host.Mount(drive);
            const int buffer = 0x300000;
            Assert.Equal(HostInterface.MapHeader + 12, Command(m, HostInterface.CmdMapRead, "/levels/one.tmx", buffer, 0x10000));
            Assert.Equal((3, 2, 16), (m.Bus.Read16(buffer + 4), m.Bus.Read16(buffer + 6), m.Bus.Read16(buffer + 8)));
            Assert.Equal("art/blocks.png\0", Encoding.UTF8.GetString(m.Bus.Ram, buffer + 12, 15));
            short Cell(int i) => (short)m.Bus.Read16((uint)(buffer + HostInterface.MapHeader + i * 2));
            Assert.Equal(new short[] { 0, 1, 2, -1, 4, 5 }, Enumerable.Range(0, 6).Select(Cell));   // (the one turned over as it is)
            File.WriteAllText(Path.Combine(drive, "levels", "bad.tmx"), "<map");
            Assert.Equal(HostInterface.ErrDamaged, Command(m, HostInterface.CmdMapRead, "/levels/bad.tmx", buffer, 0x10000));
        }
        finally { Directory.Delete(drive, true); }
    }
}
