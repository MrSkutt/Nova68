using System.Text;

namespace Nova68.Music;

/// <summary>
/// A register stream, the ROM player's second kind of song ("N68R", docs/manual/35-songs.md): for each
/// frame, the values written to the sound chip's voices, at the stream's frames a second. Songs that
/// are a chip's registers rather than notes become one: YM songs (and SID songs).
/// </summary>
public sealed class RegisterStream
{
    /// <summary>A write: a voice's register (its offset, as Audio.VPitch), its value; or a sample's address in the song.</summary>
    public readonly record struct Write(int Voice, uint Register, uint Value, int Sample = -1);

    public string Title = "";
    public int Voices;
    public double Rate = 50;
    /// <summary>The frame it goes round to when it plays round and round.</summary>
    public int LoopFrame;
    /// <summary>Which of its file's tunes it is (from 1), and how many there are: a SID's (0, 0: a file of one).</summary>
    public int Tune, Tunes;
    /// <summary>It plays on the YM2149 (its writes to voice $30's place): its flag at $24.</summary>
    public bool Ym;
    public readonly List<List<Write>> Frames = [];
    /// <summary>8-bit signed samples the writes may name (Write.Sample), put in the song.</summary>
    public readonly List<sbyte[]> Samples = [];

    public const int HeaderSize = 0x30;

    public byte[] ToBytes()
    {
        var w = new List<byte>();
        void U8(int v) => w.Add((byte)v);
        void U16(int v) { w.Add((byte)(v >> 8)); w.Add((byte)v); }
        void U32(long v) { U16((int)(v >> 16) & 0xFFFF); U16((int)v & 0xFFFF); }
        void Patch32(int at, long v) { w[at] = (byte)(v >> 24); w[at + 1] = (byte)(v >> 16); w[at + 2] = (byte)(v >> 8); w[at + 3] = (byte)v; }
        void Even() { if ((w.Count & 1) != 0) w.Add(0); }

        w.AddRange("N68R"u8.ToArray());
        U16(1);                                                    // the format's version
        U16(Voices);
        U32((long)Math.Round(Rate * 65536));                       // frames a second, 16.16
        U16((int)Math.Min(65535, Math.Ceiling(Frames.Count / Rate)));   // its length in seconds
        U16(0);
        U32(Frames.Count);
        U32(0);                                                    // $14 the first frame's offset (later)
        U32(0);                                                    // $18 the loop frame's (later)
        U32(Math.Clamp(LoopFrame, 0, Math.Max(0, Frames.Count - 1)));
        U16(Tune);                                                 // $20 the tune, of $22 its file's
        U16(Tunes);
        U16(Ym ? 1 : 0);                                           // $24 flags: bit 0 the YM
        while (w.Count < 0x28) w.Add(0);
        U32(HeaderSize);                                           // $28 the title
        while (w.Count < HeaderSize) w.Add(0);
        w.AddRange(Encoding.Latin1.GetBytes(Title.Replace('\0', ' ')));
        U8(0);
        Even();
        var placed = new long[Samples.Count];
        for (var i = 0; i < Samples.Count; i++)
        {
            placed[i] = w.Count;
            foreach (var x in Samples[i]) U8(x);
            Even();
        }
        Patch32(0x14, w.Count);
        for (var f = 0; f < Frames.Count; f++)
        {
            if (f == LoopFrame) Patch32(0x18, w.Count);
            var frame = Frames[f];
            U16(frame.Count);
            foreach (var x in frame)
            {
                U8(x.Voice);
                U8((int)(x.Register >> 2) | (x.Sample >= 0 ? 0x80 : 0));
                U32(x.Sample >= 0 ? placed[x.Sample] : x.Value);
            }
        }
        U16(0xFFFF);                                               // the end
        return [.. w];
    }
}
