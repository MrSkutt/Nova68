using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>Pictures in time with the music: what a program is told of the song playing (ROM_MUSICSYNC, and Basic's TRACKHIT,
/// TRACKPAD and TRACKSYNC): the notes of an instrument, a drum kit's pads, and the song's markers (the effect Sxx).</summary>
[Collection(nameof(CpuCollection))]
public class MusicSyncTests
{
    // Speed 6 at tempo 150: a row is 6 frames. Instrument 1 a bass, 2 a kit of a kick and a snare. Row 0 the bass (C-3, its
    // volume 20) and the kick, 2 the snare and S11, 4 the kick and S2A as effect 2, 6 the bass
    private const string Song = """
        { "Speed": 6, "Tempo": 150, "Channels": 4,
          "Instruments": [
            { "Name": "Bass", "Wave": "Square", "Volume": 0.2, "Sustain": 100 },
            { "Name": "Kit", "Wave": "Noise", "Kit": [
                { "Name": "Kick", "Short": "BD", "Note": 40, "Sound": { "Wave": "Sine", "Volume": 0.3 } },
                { "Name": "Rim", "Short": "RS", "Note": 60, "Sound": { "Wave": "Noise", "Volume": 0.3 } },
                { "Name": "Snare", "Short": "SD", "Note": 60, "Sound": { "Wave": "Noise", "Volume": 0.3 } } ] } ],
          "Patterns": [ [ "C-3 01 20 ...|C-2 02 .. ...", "--- .. .. ...", "--- .. .. S11|D-2 02 .. ...", "--- .. .. ...",
                          "--- .. .. V40 S2A|C-2 02 .. ...", "--- .. .. ...", "C-3 01 .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ...",
                          "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ...", "--- .. .. ..." ] ] }
        """;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static AssemblerOptions Options()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return options;
    }

    [Fact]
    public void A_program_is_told_of_the_notes_struck_the_pads_and_the_markers()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-sync").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "song.n68s"), SongWriter.Write(TrackerSong.FromJson(Song), _ => null));
            var r = M68kAssembler.AssembleText("""
                        include "nova68.i"
                        text
                start:  lea     song,a0
                        moveq   #0,d1
                        rom     ROM_MUSICPLAY
                .loop:  rom     ROM_WAITVBL
                        lea     asked(pc),a1
                        lea     told,a2
                .next:  move.w  (a1)+,d1
                        bmi.s   .loop
                        ext.l   d1
                        rom     ROM_MUSICSYNC
                        move.l  d0,(a2)+
                        bra.s   .next
                asked:  dc.w    0,1,2,SYNC_PAD+1,SYNC_PAD+3,SYNC_PAD+2,SYNC_PAD+17,SYNC_PAD,-1
                song:   incbin  "song.n68s"
                        bss
                told:   ds.l    8
                """, Path.Combine(dir, "sync.s"), Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "sync.n68"), r.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "sync.n68";
            m.Reset();
            var told = 0x100000 + (uint)r.Symbols["told"];
            uint[] Told() => [.. Enumerable.Range(0, 8).Select(i => m.Bus.Read32(told + (uint)i * 4))];
            const uint bass = 48 << 8, kick = 40 << 8 | 64, snare = 60 << 8 | 64;
            for (var i = 0; i < 60 && Told()[1] == 0; i++) m.RunFrame();
            Assert.Equal([0u, 1 << 16 | bass | 0x20, 0, 1 << 16 | kick, 0, 0, 0, 0], Told());          // row 0
            for (var i = 0; i < 14; i++) m.RunFrame();
            Assert.Equal([1u << 16 | 0x11, 1 << 16 | bass | 0x20, 0, 1 << 16 | kick, 1 << 16 | snare, 0, 0, 0], Told());    // 2
            for (var i = 0; i < 12; i++) m.RunFrame();
            Assert.Equal([2u << 16 | 0x2A, 1 << 16 | bass | 0x20, 0, 2 << 16 | kick, 1 << 16 | snare, 0, 0, 0], Told());    // 4
            for (var i = 0; i < 12; i++) m.RunFrame();
            Assert.Equal(2u << 16 | bass | 64, Told()[1]);                                                                     // 6
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Basic_asks_if_an_instrument_or_a_pad_has_been_struck_or_a_marker_passed_since_it_last_asked()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-sync").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "song.n68s"), SongWriter.Write(TrackerSong.FromJson(Song), _ => null));
            var path = Path.Combine(dir, "sync.bas");
            File.WriteAllText(path, """
                TRACK LOAD "song.n68s"
                TRACK LOOP 0
                TRACK PLAY
                FOR I = 1 TO 70
                  WAIT VBL
                  Bass = Bass + TRACKHIT(1)
                  Kick = Kick + TRACKPAD(1)
                  Snare = Snare + TRACKPAD(3)
                  Never = Never + TRACKHIT(0) + TRACKHIT(300) + TRACKPAD(17) + TRACKPAD(2)
                  S = TRACKSYNC()
                  IF S >= 0 THEN A$ = A$ + HEX$(S) + " "
                NEXT I
                OPEN OUT 1, "told.txt"
                PRINT #1, Bass; " "; Kick; " "; Snare; " "; Never; " "; A$
                CLOSE 1
                """);
            var r = BasicCompiler.CompileFile(path, Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "sync.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "sync.n68";
            m.Reset();
            for (var i = 0; i < 120; i++) m.RunFrame();
            Assert.Equal("2 2 1 0 11 2A", File.ReadAllText(Path.Combine(dir, "told.txt")).Trim());
        }
        finally { Directory.Delete(dir, true); }
    }
}
