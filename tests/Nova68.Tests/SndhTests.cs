using System.Text;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>SNDH songs made here (no song of unknown origin), played on the host's ST and through NovaOS.</summary>
[Collection(nameof(CpuCollection))]
public class SndhTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    /// <summary>
    /// Four tunes: 1 an A4 set by init on channel A; 2 play (100 times a second, TC100) turns channel
    /// B's level on and off: 50 Hz; 3 timer A (Xbtimer: 2 457 600 / 4 / 123 Hz) does it on channel C, its
    /// handler ending its interrupt in ISRA; 4 the STE's DMA loops a frame of 100 bytes (50 up, 50
    /// down: 250 Hz at 25 033 Hz), and timer A, counting the frames' ends, stops it after ten.
    /// </summary>
    internal static byte[] Song()
    {
        const string source = """
                    org     0
                    bra.w   init
                    bra.w   exit
                    bra.w   play
                    dc.b    "SNDH"
                    dc.b    "TITLTune test",0
                    dc.b    "COMMNova 68",0
                    dc.b    "YEAR2026",0
                    dc.b    "##04",0
                    dc.b    "TC100",0
                    dc.b    "TIME"
                    dc.w    7,8,9,10
                    dc.b    "HDNS"
                    even
            exit:   rts
            init:   lea     $ffff8800.w,a0
                    lea     tune(pc),a1
                    move.w  d0,(a1)
                    move.b  #7,(a0)
                    move.b  #$3f,2(a0)
                    cmp.w   #2,d0
                    beq.s   .done
                    cmp.w   #3,d0
                    beq.s   .three
                    cmp.w   #4,d0
                    beq     .four
                    move.b  #7,(a0)
                    move.b  #$3e,2(a0)
                    move.b  #0,(a0)
                    move.b  #284&255,2(a0)
                    move.b  #1,(a0)
                    move.b  #284>>8,2(a0)
                    move.b  #8,(a0)
                    move.b  #15,2(a0)
            .done:  rts
            .three: pea     timer_a(pc)
                    move.w  #123,-(sp)
                    move.w  #1,-(sp)
                    clr.w   -(sp)
                    move.w  #31,-(sp)
                    trap    #14
                    lea     12(sp),sp
                    rts
            .four:  lea     wave(pc),a1
                    moveq   #99,d1
            .fill:  move.b  #64,(a1)+
                    cmp.w   #50,d1
                    bgt.s   .up
                    move.b  #-64,-1(a1)
            .up:    dbf     d1,.fill
                    lea     $ffff8900.w,a0
                    lea     wave(pc),a1
                    move.l  a1,d1
                    move.b  d1,$07(a0)
                    lsr.l   #8,d1
                    move.b  d1,$05(a0)
                    lsr.l   #8,d1
                    move.b  d1,$03(a0)
                    lea     100(a1),a1
                    move.l  a1,d1
                    move.b  d1,$13(a0)
                    lsr.l   #8,d1
                    move.b  d1,$11(a0)
                    lsr.l   #8,d1
                    move.b  d1,$0f(a0)
                    move.b  #$82,$21(a0)
                    lea     dma_end(pc),a1
                    move.l  a1,$134.w
                    move.b  #10,$fffffa1f.w
                    move.b  #8,$fffffa19.w
                    bset    #5,$fffffa07.w
                    bset    #5,$fffffa13.w
                    move.b  #3,$01(a0)
                    rts
            dma_end:
                    clr.b   $ffff8901.w
                    bclr    #5,$fffffa0f.w
                    rte
            play:   move.w  tune(pc),d0
                    cmp.w   #2,d0
                    bne.s   .done
                    lea     $ffff8800.w,a0
                    lea     level(pc),a1
                    eor.b   #15,(a1)
                    move.b  #9,(a0)
                    move.b  (a1),2(a0)
            .done:  rts
            timer_a:
                    movem.l a0-a1,-(sp)
                    lea     $ffff8800.w,a0
                    lea     levelc(pc),a1
                    eor.b   #15,(a1)
                    move.b  #10,(a0)
                    move.b  (a1),2(a0)
                    bclr    #5,$fffffa0f.w
                    movem.l (sp)+,a0-a1
                    rte
            tune:   dc.w    0
            level:  dc.b    0
            levelc: dc.b    0
                    even
            wave:   ds.b    100
            """;
        var r = M68kAssembler.AssembleText(source, Path.Combine(Root(), "song.s"), new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Output;
    }

    private static double Hz(short[] stereo, int from = 0)
    {
        var ups = 0;
        var n = stereo.Length / 2;
        for (var i = from + 1; i < n; i++) if (stereo[(i - 1) * 2] < 0 && stereo[i * 2] >= 0) ups++;
        return ups * 48_000.0 / (n - from);
    }

    private static short[] Play(SndhSound sound, int frames)
    {
        var s = new short[frames * 2];
        var got = 0;
        while (got < frames)
        {
            var chunk = new short[4096 * 2];
            var n = sound.Read(chunk, Math.Min(4096, frames - got));
            if (n == 0) break;
            Array.Copy(chunk, 0, s, got * 2, n * 2);
            got += n;
        }
        return s;
    }

    [Fact]
    public void An_SNDHs_tags_say_its_title_composer_tunes_rate_and_lengths()
    {
        var sndh = SndhFile.Read(Song());
        Assert.Equal(("Tune test", "Nova 68", "2026"), (sndh.Title, sndh.Composer, sndh.Year));
        Assert.Equal((4, 1, 100.0), (sndh.Tunes, sndh.StartTune, sndh.Rate));
        Assert.Equal([7, 8, 9, 10], sndh.Seconds);
        Assert.Contains("Composer: Nova 68", SongFiles.Info(WriteTemp(Song())) ?? "");
    }

    private static string WriteTemp(byte[] song)
    {
        var path = Path.Combine(Path.GetTempPath(), $"nova68-{Guid.NewGuid():N}.sndh");
        File.WriteAllBytes(path, song);
        return path;
    }

    [Fact]
    public void An_SNDHs_tunes_play_on_the_hosts_ST_init_play_at_its_rate_and_the_MFPs_timer()
    {
        var sndh = SndhFile.Read(Song());
        using var one = new SndhSound(sndh, 1);
        Assert.Equal((1, 4, 7 * 48_000L), (one.Tune, one.Tunes, one.Frames));
        var a4 = Play(one, 24_000);
        Assert.InRange(Hz(a4, 4800), 435, 445);
        Assert.InRange(a4.Skip(9600).Max(x => (int)x), 5000, 6500); // ±0.175 at its loudest (70 %, the capacitor charged)

        using var two = new SndhSound(sndh, 2);                     // play, 100 times a second
        Assert.InRange(Hz(Play(two, 48_000), 4800), 48, 52);

        using var three = new SndhSound(sndh, 3);                   // timer A: 4995 interrupts a second
        Assert.InRange(Hz(Play(three, 24_000), 4800), 2450, 2550);

        using var four = new SndhSound(sndh, 4);                    // the DMA: 250 Hz for ten frames (40 ms) …
        var dma = Play(four, 9600);
        Assert.InRange(Hz(dma[..(1800 * 2)], 240), 200, 300);
        Assert.True(dma[(1800 * 2)..(1900 * 2)].Any(x => x != 0), "it plays");
        Assert.All(dma[(5000 * 2)..], x => Assert.Equal(0, x));      // … then timer A's tenth stopped it

        var after = Play(one, 1000);                                // (each its own ST: the first plays on)
        Assert.InRange(Hz(after), 400, 480);
        one.Rewind();                                               // from its start, as long as TIME says
        var total = 0;
        var buffer = new short[8192 * 2];
        for (int n; (n = one.Read(buffer, 8192)) > 0;) total += n;
        Assert.Equal(7 * 48_000, total);
    }

    [Fact]
    public void ICE_unpacks_its_runs_of_bytes_and_its_strings_from_the_end()
    {
        // "ABCDABCD": "ABCD" as it is (the last four), then a string of four from four on. Read from
        // its end: $80 (a bit byte with no bits), $EC (1 bytes, 1 more than one, 10: four; 110 0: a
        // string of 4), D C B A, $82 (10 00001: 4 on; 0: no bytes, the start reached)
        byte[] packed = [.. "ICE!"u8, 0, 0, 0, 19, 0, 0, 0, 8, 0x82, (byte)'A', (byte)'B', (byte)'C', (byte)'D', 0xEC, 0x80];
        Assert.Equal("ABCDABCD", Encoding.ASCII.GetString(Ice.Unpack(packed)));
        Assert.Throws<InvalidDataException>(() => Ice.Unpack([.. "ICE!"u8, 0, 0, 0, 19, 0, 0, 0, 9, 0x82, 65, 66, 67, 68, 0xEC, 0x80]));
    }

    [Fact]
    public void The_player_plays_an_SNDH_through_the_stream_and_its_tunes_with_the_arrows()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-sndh-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "player.app"), Path.Combine(dir, "system", "apps", "player.app"));
        File.WriteAllBytes(Path.Combine(dir, "tunes.sndh"), Song());
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.SongReader = (p, tune) => SongFiles.ToN68s(p, tune);
            m.Host.SoundReader = (p, tune) => SoundFiles.Open(p, tune);
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            void Key(int key)
            {
                m.Input.KeyDown(key); m.RunFrame(); m.RunFrame();
                m.Input.KeyUp(key); m.RunFrame(); m.RunFrame();
            }
            double Pitch()
            {
                for (var i = 0; i < 15; i++) m.RunFrame();
                var left = new List<float>();
                for (var i = 0; i < 30; i++)
                {
                    m.RunFrame();
                    var s = m.Audio.FrameSamples;
                    for (var k = 0; k < s.Length; k += 2) left.Add(s[k]);
                }
                var ups = 0;
                for (var i = 1; i < left.Count; i++) if (left[i - 1] < 0 && left[i] >= 0) ups++;
                return ups * (double)m.Audio.SampleRate / left.Count;
            }
            foreach (var key in new[] { 0x4F, 0x4F, 0x28 }) Key(key);
            Assert.InRange(Pitch(), 430, 450);
            Key(0x52); Key(0x52);                                       // ↑ ↑: before the first the last, then timer A's
            Assert.InRange(Pitch(), 2400, 2600);
        }
        finally { Directory.Delete(dir, true); }
    }
}
