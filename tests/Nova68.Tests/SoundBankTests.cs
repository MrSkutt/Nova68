using System.Buffers.Binary;
using System.Text.Json.Nodes;
using Nova68.Core;
using Nova68.Editor.Music;
using Nova68.Music;
using EditorSong = Nova68.Editor.Music.TrackerSong;
using EditorInstrument = Nova68.Editor.Music.TrackerInstrument;
using SoundEffect = Nova68.Music.SoundEffect;

namespace Nova68.Tests;

/// <summary>The sound effect workshop's banks as NovaOS's workshop edits them (the host's SoundBanks): read as the
/// effects' numbers, written back with an effect not changed as the file had it, made of a kind as the editor's
/// workshop makes them, and played.</summary>
[Collection(nameof(CpuCollection))]
public class SoundBankTests
{
    private static int Count(byte[] image) => BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(SoundBanks.HCount));
    private static Span<byte> Effect(byte[] image, int i) => image.AsSpan(SoundBanks.EffectsAt + i * SoundBanks.Size, SoundBanks.Size);
    private static string Name(byte[] image, int i) =>
        System.Text.Encoding.UTF8.GetString(Effect(image, i).Slice(SoundBanks.NameAt, SoundBanks.NameSize)).TrimEnd('\0');

    // A bank as the editor's workshop saves one: a coin, a laser, and an instrument made in the tracker
    private static string EditorBank(string dir)
    {
        var bank = new EditorSong { Title = "Sound effects", Speed = 6, Tempo = 125, Channels = 4 };
        bank.Instruments.Add(SoundEffect.Make("Coin", new Random(5)).ToInstrument("Coin"));
        bank.Instruments.Add(SoundEffect.Make("Laser", new Random(6)).ToInstrument("Laser"));
        bank.Instruments.Add(new EditorInstrument { Name = "Bell", Wave = "Sine", Decay = 700, Sustain = 0, Ring = 1, Table = ["+0", "+12"] });
        var path = Path.Combine(dir, "sfx.amostrk");
        bank.Save(path);
        return path;
    }

    [Fact]
    public void A_bank_reads_as_its_effects_numbers_and_writes_back_as_it_was()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-bank").FullName;
        try
        {
            var path = EditorBank(dir);
            var before = JsonNode.Parse(File.ReadAllText(path))!;
            var image = SoundBanks.Read(path);
            Assert.Equal(image.Length, SoundBanks.Length(image));
            Assert.Equal(3, Count(image));
            Assert.Equal(["Coin", "Laser", "Bell"], Enumerable.Range(0, 3).Select(i => Name(image, i)));
            var coin = SoundEffect.Make("Coin", new Random(5));
            var read = SoundBanks.Get(Effect(image, 0));
            foreach (var (name, _, _, _, _) in SoundEffect.Ranges) Assert.Equal(coin.Get(name), read.Get(name), 3);
            Assert.Equal(Array.IndexOf(SoundEffect.Waves, coin.Wave), BinaryPrimitives.ReadUInt16BigEndian(Effect(image, 0)));
            Assert.Equal("Sine", SoundBanks.Get(Effect(image, 2)).Wave);   // (the tracker's: as near as it comes)

            // Written back as it is: every instrument as the file had it, the song round them too
            SoundBanks.Write(image, path);
            var after = JsonNode.Parse(File.ReadAllText(path))!;
            Assert.True(JsonNode.DeepEquals(before["Instruments"], after["Instruments"]));
            Assert.Equal((string?)before["Title"], (string?)after["Title"]);
            Assert.Equal(before["Patterns"]!.ToJsonString(), after["Patterns"]!.ToJsonString());

            // The laser changed, the bell renamed, a new one after them: the laser made anew, the bell kept
            image = SoundBanks.Read(path);
            BinaryPrimitives.WriteInt32BigEndian(Effect(image, 1)[(SoundBanks.ValuesAt + 11 * 4)..], 900_000);   // its length 900 ms
            "Chime\0"u8.CopyTo(Effect(image, 2)[SoundBanks.NameAt..]);
            var grown = new byte[image.Length];
            image.CopyTo(grown, 0);
            SoundBanks.Make(Effect(grown, 3), 2, 7);                    // an explosion
            "Boom\0"u8.CopyTo(Effect(grown, 3)[SoundBanks.NameAt..]);
            BinaryPrimitives.WriteUInt16BigEndian(grown.AsSpan(SoundBanks.HCount), 4);
            SoundBanks.Write(grown, path);
            var song = EditorSong.Load(path);
            Assert.Equal(["Coin", "Laser", "Chime", "Boom"], song.Instruments.Select(i => i.Name));
            Assert.Equal(900, SoundEffects.Of(song.Instruments[1]).Length);
            Assert.Equal(900, song.Instruments[1].Decay);
            Assert.Equal(1, song.Instruments[2].Ring);                  // (kept as it was: what the workshop cannot show too)
            Assert.Equal("Noise", SoundEffects.Of(song.Instruments[3]).Wave);
            Assert.True(JsonNode.DeepEquals(before["Instruments"]![0], JsonNode.Parse(File.ReadAllText(path))!["Instruments"]![0]));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_new_bank_has_a_coin_and_each_kind_is_made_as_the_editors_workshop_makes_it()
    {
        var image = SoundBanks.Read(null);
        Assert.Equal(1, Count(image));
        Assert.Equal("Coin", Name(image, 0));
        Span<byte> block = stackalloc byte[SoundBanks.Size];
        for (var kind = 0; kind < SoundEffect.Kinds.Length; kind++)
        {
            SoundBanks.Make(block, kind, 42);
            var made = SoundBanks.Get(block);
            var editors = SoundEffect.Make(SoundEffect.Kinds[kind], new Random(42));
            Assert.Equal(editors.Wave, made.Wave);
            foreach (var (name, _, min, max, _) in SoundEffect.Ranges)
            {
                Assert.Equal(editors.Get(name), made.Get(name), 3);
                Assert.InRange(made.Get(name), min, max);
            }
        }
        var was = block.ToArray();
        SoundBanks.Make(block, SoundBanks.Mutate, 1);                   // its own, changed a little
        Assert.False(was.AsSpan().SequenceEqual(block));
        Assert.Equal(was[..2], block[..2].ToArray());                   // (its wave as it was)
    }

    [Fact]
    public void An_effects_sound_plays_in_the_ROMs_player()
    {
        var n68s = SoundBanks.Sound(SoundBanks.Read(null), 0);
        var root = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(root, "Nova68.slnx"))) root = Path.GetDirectoryName(root)!;
        var options = new Nova68.Assembler.AssemblerOptions
        {
            ReadFile = p => Path.GetFileName(p) == "fx.n68s" ? n68s : File.Exists(p) ? File.ReadAllBytes(p) : null,
        };
        options.IncludePaths.Add(Path.Combine(root, "sdk"));
        var program = Nova68.Assembler.M68kAssembler.AssembleText("""
                    include "nova68.i"
                    text
            start:  lea     song,a0
                    moveq   #0,d1
                    rom     ROM_MUSICPLAY
            .wait:  rom     ROM_WAITVBL
                    bra.s   .wait
                    data
                    even
            song:   incbin  "fx.n68s"
            """, "fx.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-fx").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "fx.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "fx.n68";
            m.Reset();
            var peak = 0f;
            for (var i = 0; i < 40; i++)
            {
                m.RunFrame();
                peak = Math.Max(peak, m.Audio.FrameSamples.ToArray().Max(Math.Abs));
            }
            Assert.True(peak > 0.03f, $"peak {peak}");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_host_draws_an_effects_curve_and_saves_it_as_an_instrument_the_tracker_loads()
    {
        var root = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(root, "Nova68.slnx"))) root = Path.GetDirectoryName(root)!;
        var dir = Directory.CreateTempSubdirectory("nova68-fxinst").FullName;
        try
        {
            EditorBank(dir);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(root, "sdk"));
            var program = Nova68.Assembler.M68kAssembler.AssembleText("""
                        include "nova68.i"
                        text
                start:  lea     HOST,a5
                        move.l  #bankname,HOST_ARG0(a5)         ; the bank, at $200000
                        move.l  #$200000,HOST_ARG1(a5)
                        move.l  #$100000,HOST_ARG2(a5)
                        move.l  #HOST_SFXREAD,HOST_CMD(a5)
                        move.l  #instname,HOST_ARG0(a5)         ; its laser and its bell as instruments
                        move.l  #$200000,HOST_ARG1(a5)
                        move.l  #1,HOST_ARG2(a5)
                        move.l  #HOST_SFXINST,HOST_CMD(a5)
                        move.l  HOST_RESULT(a5),$3FFF00
                        move.l  #bellname,HOST_ARG0(a5)
                        move.l  #2,HOST_ARG2(a5)
                        move.l  #HOST_SFXINST,HOST_CMD(a5)
                        move.l  #$200000+BNK_EFFECTS+EFX_SIZE,HOST_ARG0(a5)   ; the laser's curve, 100 × 40
                        move.l  #$300000,HOST_ARG1(a5)
                        move.l  #100|(40<<16),HOST_ARG2(a5)
                        move.l  #$04030201,HOST_ARG3(a5)
                        move.l  #HOST_SFXCURVE,HOST_CMD(a5)
                        move.l  HOST_RESULT(a5),$3FFF04
                .wait:  rom     ROM_WAITVBL
                        bra.s   .wait
                bankname: dc.b  "/sfx.amostrk",0
                instname: dc.b  "/laser.amosinst",0
                bellname: dc.b  "/bell.amosinst",0
                """, Path.Combine(dir, "t.s"), options);
            Assert.True(program.Success, string.Join("\n", program.Errors));
            File.WriteAllBytes(Path.Combine(dir, "t.n68"), program.Output);
            using var m = new Machine();
            m.Host.Tracks = new TrackFiles();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "t.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();

            Assert.Equal(0u, m.Bus.Read32(0x3FFF00));
            var laser = InstrumentLibrary.Load(Path.Combine(dir, "laser.amosinst"));
            Assert.Equal("Laser", laser.Name);
            var made = SoundEffect.Make("Laser", new Random(6));
            Assert.Equal(made.ToInstrument("Laser").Table, laser.Table);
            var bell = InstrumentLibrary.Load(Path.Combine(dir, "bell.amosinst"));      // made in the tracker: as it was
            Assert.Equal(("Bell", "Sine"), (bell.Name, bell.Wave));
            Assert.Equal(["+0", "+12"], bell.Table);

            // The curve: as SoundBanks draws it, how long it sounds
            var image = SoundBanks.Read(Path.Combine(dir, "sfx.amostrk"));
            var expected = new byte[100 * 40];
            var ms = SoundBanks.Curve(Effect(image, 1), expected, 100, 40, 0x04030201);
            Assert.Equal((uint)ms, m.Bus.Read32(0x3FFF04));
            Assert.Equal(SoundBanks.Get(Effect(image, 1)).Ticks * 20, ms);
            Assert.Equal(expected, m.Bus.Ram.AsSpan(0x300000, 100 * 40).ToArray());
            Assert.Contains((byte)3, expected);                         // its pitch …
            Assert.Contains((byte)2, expected);                         // … its volume …
            Assert.Contains((byte)4, expected);                         // … C-4
        }
        finally { Directory.Delete(dir, true); }
    }
}
