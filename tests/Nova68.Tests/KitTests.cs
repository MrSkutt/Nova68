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
        var plain = SongWriter.Write(TrackerSong.FromJson(PlainSong), _ => null);
        var kit = SongWriter.Write(TrackerSong.FromJson(KitSong), _ => null);
        // but that the kit's sounds say which pad they are ($2E of an instrument), for the programs that go with the music
        var instruments = kit[0x1C] << 24 | kit[0x1D] << 16 | kit[0x1E] << 8 | kit[0x1F];
        var pads = Enumerable.Range(0, 4).Select(i => instruments + i * 256 + 0x2F).ToArray();
        Assert.Equal([0, 0, 1, 2], pads.Select(at => (int)kit[at]));
        foreach (var at in pads) kit[at] = 0;
        Assert.Equal(plain, kit);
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

    // A kit of a closed hat and an open one, both held as long as they sound, in a choke group (or none): the open
    // one struck in channel 1, the closed one four rows later in channel 2
    private static string HatSong(int choke) => $$"""
        { "Speed": 6, "Tempo": 125, "Channels": 4,
          "Instruments": [
            { "Name": "Hats", "Wave": "Noise", "Kit": [
                { "Name": "Closed", "Short": "CH", "Note": 84, "Sound": { "Wave": "Noise", "Volume": 0.3, "Sustain": 100, "Release": 2000, "Choke": {{choke}} } },
                { "Name": "Open", "Short": "OH", "Note": 84, "Sound": { "Wave": "Noise", "Volume": 0.3, "Sustain": 100, "Release": 2000, "Choke": {{choke}} } } ] } ],
          "Patterns": [ [ "C#2 01 .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ...|C-2 01 .. ...",
                          "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ..." ] ] }
        """;

    // The stage of a voice's envelope (0 idle … 3 sustain, 4 release) after so many frames of a song played by the ROM
    private static int[] Stages(byte[] song, int frames)
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        song.CopyTo(m.Bus.Ram, 0x0020_0000);
        ushort[] code = [0x41F9, 0x0020, 0x0000, 0x7200, 0x7012, 0x4E41, 0x60FE];
        for (var i = 0; i < code.Length; i++) m.Bus.Write16(0x0010_0000 + (uint)i * 2, code[i]);
        m.Cpu[Nova68.Core.CpuRegister.PC] = 0x0010_0000;
        for (var f = 0; f < frames; f++) m.RunFrame();
        return Enumerable.Range(0, 2).Select(v => (int)(m.Audio.Read((uint)v * Audio.VoiceStride + Audio.VCmd, 4) >> 8)).ToArray();
    }

    [Fact]
    public void A_closed_hat_chokes_the_open_one_in_another_channel_when_they_share_a_choke_group()
    {
        const int Sustain = 3, Idle = 0;
        var choked = SongWriter.Write(TrackerSong.FromJson(HatSong(1)), _ => null);
        var free = SongWriter.Write(TrackerSong.FromJson(HatSong(0)), _ => null);
        var instruments = (int)System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(choked.AsSpan(0x1C));
        Assert.Equal(1, System.Buffers.Binary.BinaryPrimitives.ReadUInt16BigEndian(choked.AsSpan(instruments + 2 * SongWriter.InstrumentSize + 0x2C)));   // the open hat's group
        Assert.Equal([Sustain, Idle], Stages(choked, 20));          // the open hat rings (the closed one not yet struck)
        Assert.Equal([Idle, Sustain], Stages(choked, 45));          // struck: the open one cut at once
        Assert.Equal([Sustain, Sustain], Stages(free, 45));         // no group: both ring
    }

    [Fact]
    public void A_folder_of_samples_goes_on_the_pads_their_names_say_as_general_midi_lays_the_drums_out()
    {
        string[] names = ["Kick A", "Kick B", "Snare A", "HiHat Closed A", "Hat Open A", "Clap A", "Tom Mid", "Tom Low", "Crash A",
                          "Ride A", "Rim A", "Shaker A", "Cowbell A", "Perc X", "Snare B"];
        var placed = Nova68.Editor.Music.KitSamples.Arrange(names.Select(n => $"/lib/Drums/{n}.wav"));
        string At(int pad) => Path.GetFileNameWithoutExtension(placed.Single(p => p.Pad == pad).File) + " " + placed.Single(p => p.Pad == pad).Short;
        Assert.Equal("Kick A BD", At(0));
        Assert.Equal("Rim A RS", At(1));
        Assert.Equal("Snare A SD", At(2));
        Assert.Equal("Clap A CP", At(3));
        Assert.Equal("Snare B S2", At(4));                                          // a second snare where GM has one
        Assert.Equal("Tom Low T1", At(5));
        Assert.Equal("HiHat Closed A CH", At(6));
        Assert.Equal("Tom Mid T2", At(7));
        Assert.Equal("Hat Open A OH", At(10));
        Assert.Equal("Crash A CY", At(13));
        Assert.Equal("Ride A RD", At(15));
        Assert.Equal(["Kick B KB", "Shaker A SA", "Cowbell A CA", "Perc X PX"], new[] { 8, 9, 11, 12 }.Select(At));   // the rest: the pads left
        // a library's kinds of drum by folder: the folder's name says it
        Assert.Equal(0, Nova68.Editor.Music.KitSamples.PadFor("/lib/Drums/Kick/Boom 1.wav", new HashSet<int>()).Pad);
    }

    [Fact]
    public void A_songs_samples_from_elsewhere_are_copied_beside_it_as_it_is_saved()
    {
        var root = Directory.CreateTempSubdirectory("kits").FullName;
        try
        {
            Directory.CreateDirectory(Path.Combine(root, "lib", "a"));
            Directory.CreateDirectory(Path.Combine(root, "lib", "b"));
            Directory.CreateDirectory(Path.Combine(root, "songs", "mine"));
            var wav = WavFile.Write(new SampleData(Enumerable.Range(0, 4410).Select(i => 0.8f * MathF.Sin(i * 0.06f)).ToArray(), 44100, null));
            string kickA = Path.Combine(root, "lib", "a", "Kick.wav"), kickB = Path.Combine(root, "lib", "b", "Kick.wav"), here = Path.Combine(root, "songs", "mine", "Hat.wav");
            File.WriteAllBytes(kickA, wav);
            File.WriteAllBytes(kickB, WavFile.Write(new SampleData([0.1f, 0.2f], 22050, null)));
            File.WriteAllBytes(here, wav);
            var song = new Nova68.Editor.Music.TrackerSong();
            var kit = new Nova68.Editor.Music.TrackerInstrument
            {
                Name = "My Kit",
                Kit = [Nova68.Editor.Music.KitSamples.Sound(kickA, "BD"), Nova68.Editor.Music.KitSamples.Sound(kickB, "B2"),
                       Nova68.Editor.Music.KitSamples.Sound(here, "CH")],
            };
            song.Instruments.Add(kit);
            var songPath = Path.Combine(root, "songs", "song.amostrk");
            Assert.Equal(2, Nova68.Editor.Music.KitSamples.Collect(song, songPath));   // (the two from elsewhere)
            Assert.Equal("Samples/My Kit/Kick.wav", kit.Kit[0].Sound.Sample);
            Assert.Equal("Samples/My Kit/Kick 2.wav", kit.Kit[1].Sound.Sample);         // another file of the same name
            Assert.Equal("mine/Hat.wav", kit.Kit[2].Sound.Sample);                      // in its folder already: named so
            Assert.Equal(wav, File.ReadAllBytes(Path.Combine(root, "songs", "Samples", "My Kit", "Kick.wav")));
            Assert.Equal(0, Nova68.Editor.Music.KitSamples.Collect(song, songPath));    // (again: nothing more)
            // and the song plays them from there, converted as it is saved
            var plain = TrackerSong.FromJson(song.ToJson());
            plain.Patterns[0][0, 0] = new TrackerCell(36, 1, '\0', 0, TrackerCell.NoVolume, '\0', 0);
            var finder = new SampleFinder(songPath);
            var bytes = SongWriter.Write(plain, finder.Load);
            Assert.True(Loudest(bytes, 8) > 0.05, "the kit's sample heard");
        }
        finally { Directory.Delete(root, true); }
    }
}
