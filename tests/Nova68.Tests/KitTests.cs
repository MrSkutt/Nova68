using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>Drum kits: an instrument whose notes each play a sound of its own (Nova68.Music.Kits), made plain as a song
/// is written, so the ROM's player plays them as instruments of their own.</summary>
[Collection(nameof(CpuCollection))]
public class KitTests
{
    private const string Kick = """{ "Name": "Kick", "Wave": "Sine", "Volume": 0.6, "Attack": 0, "Decay": 300, "Sustain": 0 }""";
    private const string Hat = """{ "Name": "Hat", "Wave": "Noise", "Volume": 0.2, "Attack": 0, "Decay": 40, "Sustain": 0, "Filter": "High", "Cutoff": 7000 }""";
    private const string Bass = """{ "Name": "Bass", "Wave": "Saw", "Volume": 0.3 }""";

    // A song of a kit (the kick at A-1, the hat at C-7) and a bass: the kick, the hat, a note above them, the bass
    private static readonly string KitSong = $$"""
        { "Speed": 6, "Tempo": 125, "Channels": 4,
          "Instruments": [
            { "Name": "Kit", "Wave": "Sine", "Kit": [
                { "Name": "Kick", "Short": "BD", "Note": 33, "Sound": {{Kick}} },
                { "Name": "Hat", "Short": "CH", "Note": 96, "Sound": {{Hat}} } ] },
            {{Bass}} ],
          "Patterns": [ [ "C-2 01 .. ...|C-3 02 .. ...", "C#2 01 30 ...", "D-2 01 .. C20", "--- 01 .. ..." ] ] }
        """;

    // The same song made plain by hand: the kick and the hat instruments 3 and 4
    private static readonly string PlainSong = $$"""
        { "Speed": 6, "Tempo": 125, "Channels": 4,
          "Instruments": [ { "Name": "Kit", "Wave": "Sine" }, {{Bass}}, {{Kick}}, {{Hat}} ],
          "Patterns": [ [ "A-1 03 .. ...|C-3 02 .. ...", "C-7 04 30 ...", "--- .. .. C20", "--- 01 .. ..." ] ] }
        """;

    [Fact]
    public void A_kits_notes_are_its_sounds_at_their_own_notes_and_a_note_beyond_them_is_none()
    {
        var song = TrackerSong.FromJson(KitSong);
        var plain = Kits.Expand(song);
        Assert.Equal(["Kit", "Bass", "Kick", "Hat"], plain.Instruments.Select(i => i.Name));
        var p = plain.Patterns[0];
        Assert.Equal((33, 3), (p[0, 0].Note, p[0, 0].Instrument));                   // C-2: the kick, at A-1
        Assert.Equal((48, 2), (p[0, 1].Note, p[0, 1].Instrument));                   // the bass as it was (C-3)
        Assert.Equal((96, 4, 0x30), (p[1, 0].Note, p[1, 0].Instrument, p[1, 0].Volume)); // C#2: the hat, its volume kept
        Assert.Equal((TrackerCell.NoNote, 0, 'C'), (p[2, 0].Note, p[2, 0].Instrument, p[2, 0].Effect)); // beyond: none
        Assert.Equal((TrackerCell.NoNote, 1), (p[3, 0].Note, p[3, 0].Instrument));   // no note: as it was
        Assert.Equal(48, song.Patterns[0][0, 1].Note);                               // (the song itself not changed)
        Assert.Equal(36, song.Patterns[0][0, 0].Note);
        var none = TrackerSong.FromJson(PlainSong);
        Assert.Same(none, Kits.Expand(none));                                        // a song without kits as it is
        Assert.Null(Kits.Sound(song, 1, 38));
        Assert.Equal(("Hat", 96), Kits.Sound(song, 1, 37) is var (i, n) ? (i.Name, n) : default);
        Assert.Equal(("Bass", 50), Kits.Sound(song, 2, 50) is var (b, m) ? (b.Name, m) : default);
    }

    [Fact]
    public void A_song_with_a_kit_is_written_as_the_same_song_made_plain_by_hand()
    {
        Assert.Equal(SongWriter.Write(TrackerSong.FromJson(PlainSong), _ => null),
                     SongWriter.Write(TrackerSong.FromJson(KitSong), _ => null));
    }

    // The kits beside the editor, as the library has them
    private static IEnumerable<string> KitFiles()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return Directory.GetFiles(Path.Combine(root.FullName, "src", "Nova68.Editor", "Assets", "Instruments", "Kits"), "*.amosinst");
    }

    [Fact]
    public void The_ready_made_kits_have_sixteen_sounds_each_heard_and_a_kick_first()
    {
        var files = KitFiles().ToList();
        Assert.Equal(["808 Style", "909 Style", "Analog", "Chip"], files.Select(Path.GetFileNameWithoutExtension).Order());
        foreach (var file in files)
        {
            var json = File.ReadAllText(file);
            var song = TrackerSong.FromJson($$"""{ "Speed": 6, "Tempo": 150, "Channels": 4, "Instruments": [ {{json}} ], "Patterns": [ [ "--- .. .. ..." ] ] }""");
            var kit = song.Instruments[0];
            Assert.Equal(16, kit.Kit!.Count);
            Assert.Equal(kit.Kit[0].Sound.Wave, kit.Wave);                           // its own settings: its kick's
            Assert.Equal(16, kit.Kit.Select(s => s.Short).Distinct().Count());
            for (var s = 0; s < 16; s++)
            {
                var cells = $"\"{TrackerCellName(Kits.FirstNote + s)} 01 .. ...\"";
                var one = TrackerSong.FromJson($$"""{ "Speed": 6, "Tempo": 150, "Channels": 4, "Instruments": [ {{json}} ], "Patterns": [ [ {{cells}}, "--- .. .. ...", "--- .. .. ..." ] ] }""");
                Assert.True(Loudest(SongWriter.Write(one, _ => null), 12) > 0.01, $"{Path.GetFileNameWithoutExtension(file)}: {kit.Kit[s].Name} heard");
            }
        }
    }

    private static string TrackerCellName(int note) =>
        new[] { "C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-" }[note % 12] + (note / 12 - 1);

    // The loudest sample of a song played by the ROM's player for so many frames
    private static float Loudest(byte[] song, int frames)
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        song.CopyTo(m.Bus.Ram, 0x0020_0000);
        ushort[] code = [0x41F9, 0x0020, 0x0000, 0x7200, 0x7012, 0x4E41, 0x60FE];    // lea song,a0; moveq #0,d1; MusicPlay; bra *
        for (var i = 0; i < code.Length; i++) m.Bus.Write16(0x0010_0000 + (uint)i * 2, code[i]);
        m.Cpu[Nova68.Core.CpuRegister.PC] = 0x0010_0000;
        var loudest = 0f;
        for (var f = 0; f < frames; f++)
        {
            m.RunFrame();
            foreach (var x in m.Audio.FrameSamples) loudest = Math.Max(loudest, Math.Abs(x));
        }
        return loudest;
    }
}
