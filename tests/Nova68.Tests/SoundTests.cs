using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

public class SoundTests
{
    /// <summary>
    /// An MP3 of silence made here (there is no encoder at hand): MPEG-1 Layer III frames, 128 kbit/s at
    /// 44.1 kHz, stereo, whose side information and main data are all zeros, after an ID3v2.3 tag.
    /// </summary>
    internal static byte[] SilentMp3(int frames, bool tag = true)
    {
        var file = new List<byte>();
        if (tag)
        {
            byte[] Frame(string id, string text)
            {
                var data = new[] { (byte)0 }.Concat(System.Text.Encoding.Latin1.GetBytes(text)).ToArray();
                return System.Text.Encoding.ASCII.GetBytes(id).Concat(new byte[] { 0, 0, 0, (byte)data.Length, 0, 0 }).Concat(data).ToArray();
            }
            var body = Frame("TIT2", "Silence").Concat(Frame("TPE1", "Nobody")).ToArray();
            file.AddRange("ID3"u8.ToArray());
            file.AddRange(new byte[] { 3, 0, 0, 0, 0, 0, (byte)body.Length });
            file.AddRange(body);
        }
        for (var i = 0; i < frames; i++)
        {
            var frame = new byte[417];
            frame[0] = 0xFF;
            frame[1] = 0xFB;                        // MPEG-1, Layer III, no CRC
            frame[2] = 0x90;                        // 128 kbit/s, 44.1 kHz, no padding
            frame[3] = 0x00;                        // stereo
            file.AddRange(frame);
        }
        return file.ToArray();
    }

    [Fact]
    public void An_MP3_is_decoded_by_the_host_into_16_bit_stereo_at_its_rate()
    {
        var path = Path.Combine(Path.GetTempPath(), $"nova68-{Guid.NewGuid():N}.mp3");
        File.WriteAllBytes(path, SilentMp3(40));
        try
        {
            using var sound = SoundFiles.Open(path)!;
            Assert.Equal(44100, sound.Rate);
            Assert.InRange(sound.Frames, 40 * 1152 - 2304, 40 * 1152);
            var buffer = new short[4096 * 2];
            long total = 0;
            int n;
            while ((n = sound.Read(buffer, 4096)) > 0)
            {
                Assert.All(buffer.Take(n * 2), s => Assert.Equal(0, s));
                total += n;
            }
            Assert.InRange(total, 40 * 1152 - 2304, 40 * 1152);
            sound.Rewind();
            Assert.True(sound.Read(buffer, 100) > 0);
            Assert.Null(SoundFiles.Open(Path.ChangeExtension(path, ".wav")));
            var info = SongFiles.Info(path)!;
            Assert.Contains("Kind: an MP3", info);
            Assert.Contains("Title: Silence", info);
            Assert.Contains("Artist: Nobody", info);
            Assert.Contains("Sound: 44100 Hz, stereo", info);
        }
        finally { File.Delete(path); }
    }
}
