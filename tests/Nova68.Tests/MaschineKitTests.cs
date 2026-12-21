using Nova68.Core;
using Nova68.Editor.Music;

namespace Nova68.Tests;

/// <summary>Maschine kits (.mxgrp) read for their pads: a file made here as Maschine's are laid out (a Boost archive's
/// numbers, each a byte of how many bytes and then those; a pad's name after its objects' numbers, one after another,
/// and six small numbers of its own), with samples in a library's Samples folder beside it.</summary>
[Collection(nameof(CpuCollection))]
public class MaschineKitTests
{
    private static byte[] Int(int n) => n == 0 ? [0] : n < 256 ? [1, (byte)n] : [2, (byte)n, (byte)(n >> 8)];

    private static byte[] Text(string s)
    {
        var bytes = System.Text.Encoding.UTF8.GetBytes(s);
        return [.. Int(bytes.Length), .. bytes];
    }

    // A kit file of 16 pads: each its name (null: an empty pad) and its sample (null: a drum synth's pad), the first
    // pad with its class's version among its numbers, as Maschine writes it; later: the later kind (five zeros)
    private static byte[] Kit(IReadOnlyList<(string? Name, string? Sample)> pads, bool later = false)
    {
        var bytes = new List<byte>();
        bytes.AddRange("hsin"u8.ToArray());
        bytes.AddRange(Text("serialization::archive"));
        bytes.AddRange(Text("Test Library"));
        var id = 300;
        for (var p = 0; p < pads.Count; p++)
        {
            bytes.AddRange(new byte[] { 0x33, 0x33, 0x33, 0x3F, 0, 0, 0 });       // (a float, and some of the last pad's)
            if (!later)
            {
                for (var i = 0; i < 4; i++) bytes.AddRange(Int(id++));
                if (p == 0) bytes.AddRange(new byte[] { 0, 0, 0, 0, 0, 0, 1, 1, 0 });
                else bytes.AddRange(new byte[] { 0, 1, 3, 1, 3, 1, 2, 0, 0 });       // (six small numbers: 0 3 3 2 0 0)
                bytes.AddRange(Int(id++));
                if (p == 0) bytes.AddRange(new byte[] { 0, 0 });
                bytes.AddRange(Int(id++));
                bytes.Add(0);
            }
            else
            {
                for (var i = 0; i < 3; i++) bytes.AddRange(Int(id++));
                bytes.AddRange(new byte[] { 0, 0, 0, 0, 0 });
                bytes.AddRange(Int(id++));
            }
            var (name, sample) = pads[p];
            bytes.AddRange(name is null ? [0] : Text(name));
            bytes.AddRange(new byte[] { 0x9A, 0x99, 0x19, 0x3E });
            if (sample is not null)
            {
                bytes.AddRange(Text("NI::MASCHINE::DATA::Sampler"));
                bytes.AddRange(new byte[] { 1, 1, 1, 1, 2, 0x39, 5, 0, 0 });
                bytes.AddRange(Text(sample));
                bytes.AddRange(Text("/Users/Shared/Test Library"));
            }
            else bytes.AddRange(Text("NI::MASCHINE::DATA::Kick"));
        }
        bytes.AddRange(Text("Test Kit"));                                       // (the group's own name)
        return [.. bytes];
    }

    private static readonly (string? Name, string? Sample)[] Pads =
    [
        ("Kick Test", "Samples/Drums/Kick/Kick Test.wav"),
        ("Snare Test", null),                                                   // one of Maschine's drum synths
        ("ClosedHH Test", "Samples/Drums/HiHat/ClosedHH Test.wav"),
        ("OpenHH Test", "Samples/Drums/HiHat/OpenHH Test.wav"),
        (null, null),                                                           // nothing on it
        ("ClosedHH Test 2", "Samples/Drums/HiHat/ClosedHH Test 2.wav"),
        ("Perc Test 1", "Samples/Drums/Percussion/Perc Test 1.wav"),
        ("Perc Test 2", "Samples/Drums/Percussion/Perc Test 2.wav"),
        ("Massive Test", null),                                                 // a plug-in
        ("Gone Test", "Samples/Drums/Kick/Gone Test.wav"),                      // a sample not there
        (null, null), (null, null), (null, null), (null, null), (null, null), (null, null),
    ];

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_maschine_kits_pads_are_read_in_their_order_with_their_samples_from_its_library(bool later)
    {
        var root = Directory.CreateTempSubdirectory("mxgrp").FullName;
        try
        {
            var library = Path.Combine(root, "Test Library");
            Directory.CreateDirectory(Path.Combine(library, "Groups", "Kits"));
            var wav = Nova68.Music.WavFile.Write(new Nova68.Music.SampleData(Enumerable.Range(0, 2000).Select(i => 0.5f * MathF.Sin(i * 0.2f)).ToArray(), 44100, null));
            foreach (var (_, sample) in Pads)
                if (sample is not null && !sample.Contains("Gone"))
                {
                    var file = Path.Combine(library, sample);
                    Directory.CreateDirectory(Path.GetDirectoryName(file)!);
                    File.WriteAllBytes(file, wav);
                }
            var kitFile = Path.Combine(library, "Groups", "Kits", "Test Kit.mxgrp");
            File.WriteAllBytes(kitFile, Kit(Pads, later));

            var pads = MaschineKits.Read(kitFile, out var whole);
            Assert.True(whole);
            Assert.Equal(16, pads.Count);
            Assert.Equal(Pads.Select(p => p.Name ?? ""), pads.Select(p => p.Name));
            Assert.Equal(Path.Combine(library, "Samples", "Drums", "Kick", "Kick Test.wav"), pads[0].Sample);
            Assert.True(pads[1].Synth);
            Assert.Equal(("", null, false), (pads[4].Name, pads[4].Sample, pads[4].Synth));
            Assert.Null(pads[9].Sample);                                        // not in the library

            var ready = InstrumentLibrary.Load(Path.Combine(InstrumentLibrary.Folder, "Kits", "808 Style.amosinst")).Kit;
            var (sounds, standIns, silent) = MaschineKits.Sounds(pads, ready);
            Assert.Equal(10, sounds.Count);                                     // (the empty pads after the last left off)
            Assert.Equal(["BD", "SD", "CH", "OH", "", "C2", "PT", "P2", "MT", "GT"], sounds.Select(s => s.Short));
            Assert.Equal("Sample", sounds[0].Sound.Wave);
            Assert.Equal(pads[0].Sample, sounds[0].Sound.Sample);
            Assert.Equal(["Snare Test"], standIns);                             // the drum synth: the 808's snare
            Assert.Equal(ready!.First(s => s.Short == "SD").Sound.Wave, sounds[1].Sound.Wave);
            Assert.Equal("Snare Test", sounds[1].Name);
            Assert.Equal(["Massive Test", "Gone Test"], silent);
            Assert.Equal([1, 1, 1], new[] { 2, 3, 5 }.Select(i => sounds[i].Sound.Choke));   // the hats choke each other
            Assert.All(new[] { 0, 1, 6, 7 }, i => Assert.Equal(0, sounds[i].Sound.Choke));
        }
        finally { Directory.Delete(root, true); }
    }

    [Fact]
    public void A_file_that_is_no_maschine_kit_gives_no_pads()
    {
        var file = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(file, [.. Enumerable.Range(0, 4000).Select(i => (byte)(i * 7))]);
            Assert.Empty(MaschineKits.Read(file, out var whole));
            Assert.False(whole);
        }
        finally { File.Delete(file); }
    }
}
