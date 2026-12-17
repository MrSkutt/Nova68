using System.Text;
using Nova68.Core;
using NLayer;

namespace Nova68.Music;

/// <summary>
/// Sounds the host decodes itself and the machine only plays (HOST_SONG gives an "N68P" header for
/// them): an MP3, decoded by NLayer, as 16-bit stereo at its own rate; an SNDH, its own code run on an
/// Atari ST of the host's (<see cref="SndhSound"/>).
/// </summary>
public static class SoundFiles
{
    /// <summary>The sound at <paramref name="path"/> (of an SNDH, tune <paramref name="tune"/>: 0 its own), or null if it is none of these.</summary>
    /// <exception cref="FormatException">It is one, but cannot be read.</exception>
    public static ISoundSource? Open(string path, int tune = 0)
    {
        if (!IsMp3(path))
        {
            // an SNDH, by its first bytes ("ICE!", or "SNDH" at 12): the rest read only then
            if (!File.Exists(path)) return null;
            var start = new byte[20];
            using (var f = File.OpenRead(path)) f.ReadAtLeast(start, start.Length, throwOnEndOfStream: false);
            if (!SndhFile.IsSndh(start)) return null;
            try { return new SndhSound(SndhFile.Read(File.ReadAllBytes(path)), tune); }
            catch (InvalidDataException e) { throw new FormatException(e.Message, e); }
        }
        MpegFile file;
        FileStream stream;
        try { (file, stream) = Mpeg(path); }
        catch (Exception e) when (e is InvalidDataException or IndexOutOfRangeException or ArgumentException) { throw new FormatException(e.Message, e); }
        if (file.SampleRate <= 0 || file.Channels is < 1 or > 2)
        {
            file.Dispose();
            stream.Dispose();
            throw new FormatException("Not an MP3 that can be played");
        }
        return new Mp3Sound(file, stream);
    }

    /// <summary>An MP3 read from its file, the file closed again when it is not one: NLayer opening it by
    /// its name leaves it open then, until the collector comes (on Windows a file that cannot be moved,
    /// renamed or deleted meanwhile).</summary>
    private static (MpegFile File, FileStream Stream) Mpeg(string path)
    {
        var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read);
        try { return (new MpegFile(stream), stream); }
        catch
        {
            stream.Dispose();
            throw;
        }
    }

    public static bool IsMp3(string path) => Path.GetExtension(path).Equals(".mp3", StringComparison.OrdinalIgnoreCase);

    /// <summary>What an MP3 says about itself, a line each, as <see cref="SongFiles.Info"/>'s lines.</summary>
    internal static void Info(string path, byte[] bytes, Action<string, string?> add, List<string> lines)
    {
        lines.Add("Kind: an MP3");
        var tags = Id3(bytes);
        add("Title", tags.GetValueOrDefault("TIT2"));
        add("Artist", tags.GetValueOrDefault("TPE1"));
        add("Album", tags.GetValueOrDefault("TALB"));
        add("Year", tags.GetValueOrDefault("TDRC") ?? tags.GetValueOrDefault("TYER"));
        add("Comment", tags.GetValueOrDefault("COMM"));
        try
        {
            var (file, stream) = Mpeg(path);
            using var _ = stream;
            using var __ = file;
            var length = file.Duration;
            add("Length", $"{(int)length.TotalMinutes}:{length.Seconds:00}");
            add("Sound", $"{file.SampleRate} Hz, {(file.Channels == 1 ? "mono" : "stereo")}");
        }
        catch (Exception e) when (e is InvalidDataException or IndexOutOfRangeException or ArgumentException) { }
    }

    /// <summary>Its ID3 tags: version 2's text frames (2.2, 2.3 and 2.4), else version 1's at the end.</summary>
    private static Dictionary<string, string> Id3(byte[] b)
    {
        var tags = new Dictionary<string, string>();
        if (b.Length >= 10 && b[0] == 'I' && b[1] == 'D' && b[2] == '3')
        {
            var version = b[3];
            var size = Syncsafe(b, 6);
            var end = Math.Min(b.Length, 10 + size);
            var at = 10;
            if ((b[5] & 0x40) != 0 && version >= 3 && at + 4 <= end)   // an extended header: past it
                at += version == 4 ? Syncsafe(b, at) : (b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]) + 4;
            var idLength = version == 2 ? 3 : 4;
            var headerLength = version == 2 ? 6 : 10;
            while (at + headerLength <= end && b[at] != 0)
            {
                var id = Encoding.ASCII.GetString(b, at, idLength);
                var length = version switch
                {
                    2 => b[at + 3] << 16 | b[at + 4] << 8 | b[at + 5],
                    4 => Syncsafe(b, at + 4),
                    _ => b[at + 4] << 24 | b[at + 5] << 16 | b[at + 6] << 8 | b[at + 7],
                };
                var data = at + headerLength;
                if (length <= 0 || data + length > end) break;
                if (version == 2) id = id switch { "TT2" => "TIT2", "TP1" => "TPE1", "TAL" => "TALB", "TYE" => "TYER", "COM" => "COMM", _ => id };
                if ((id[0] == 'T' || id == "COMM") && !tags.ContainsKey(id))
                {
                    var text = Text(b, data, length, comment: id == "COMM");
                    if (text.Length > 0) tags[id] = text;
                }
                at = data + length;
            }
        }
        if (tags.Count == 0 && b.Length >= 128 && b[^128] == 'T' && b[^127] == 'A' && b[^126] == 'G')
        {
            string Field(int from, int length) => Encoding.Latin1.GetString(b, b.Length - 128 + from, length).TrimEnd('\0', ' ');
            tags["TIT2"] = Field(3, 30);
            tags["TPE1"] = Field(33, 30);
            tags["TALB"] = Field(63, 30);
            tags["TYER"] = Field(93, 4);
        }
        return tags.Where(t => t.Value.Length > 0).ToDictionary(t => t.Key, t => t.Value);
    }

    private static int Syncsafe(byte[] b, int at) => b[at] << 21 | b[at + 1] << 14 | b[at + 2] << 7 | b[at + 3];

    /// <summary>A text frame's text: its encoding first (Latin-1, UTF-16 with its order mark, UTF-16BE, UTF-8).</summary>
    private static string Text(byte[] b, int at, int length, bool comment)
    {
        var encoding = b[at] switch
        {
            1 => Encoding.Unicode,
            2 => Encoding.BigEndianUnicode,
            3 => Encoding.UTF8,
            _ => Encoding.Latin1,
        };
        at++;
        length--;
        if (comment && length >= 3)                     // a comment: its language, and its description
        {
            at += 3;
            length -= 3;
        }
        if (b[at - 1 - (comment ? 3 : 0)] == 1 && length >= 2)  // UTF-16: its order mark says which
        {
            if (b[at] == 0xFE && b[at + 1] == 0xFF) encoding = Encoding.BigEndianUnicode;
            at += 2;
            length -= 2;
        }
        var text = encoding.GetString(b, at, Math.Max(0, length));
        if (comment)
        {
            var zero = text.IndexOf('\0');                 // after the description
            if (zero >= 0) text = text[(zero + 1)..];
            if (text.StartsWith('﻿') || text.StartsWith('￾')) text = text[1..];
        }
        return text.Replace("\0", " ").Trim();
    }

    private sealed class Mp3Sound(MpegFile file, FileStream stream) : ISoundSource
    {
        private float[] _samples = [];

        public int Rate => file.SampleRate;

        public long Frames => (long)(file.Duration.TotalSeconds * file.SampleRate);

        public int Read(short[] stereo, int frames)
        {
            var channels = file.Channels;
            var wanted = frames * channels;
            if (_samples.Length < wanted) _samples = new float[wanted];
            int got;
            try { got = file.ReadSamples(_samples, 0, wanted); }
            catch (Exception e) when (e is InvalidDataException or IndexOutOfRangeException or ArgumentException or EndOfStreamException) { got = 0; }
            var read = got / channels;
            for (var i = 0; i < read; i++)
            {
                var l = _samples[i * channels];
                var r = channels == 2 ? _samples[i * 2 + 1] : l;
                stereo[i * 2] = (short)Math.Clamp((int)MathF.Round(l * 32767f), short.MinValue, short.MaxValue);
                stereo[i * 2 + 1] = (short)Math.Clamp((int)MathF.Round(r * 32767f), short.MinValue, short.MaxValue);
            }
            return read;
        }

        public void Rewind()
        {
            if (file.CanSeek) file.Position = 0;
        }

        public void Dispose()
        {
            file.Dispose();
            stream.Dispose();
        }
    }
}
