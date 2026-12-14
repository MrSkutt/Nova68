using System.Text;

namespace Nova68.Music;

/// <summary>
/// A SID song (.sid, PSID or RSID, as HVSC has them): a C64 program with its own player, where it
/// is loaded, the routines that start a tune and play a frame of it, how many tunes it has and how
/// often each is played.
/// </summary>
public sealed class SidFile
{
    public bool Rsid;
    public int Version;
    public int Load, Init, Play;
    public int Songs = 1, StartSong = 1;
    public uint Speed;
    public string Name = "", Author = "", Released = "";
    public bool Ntsc;
    /// <summary>Made for the later SID, the 8580 (its filter's cut-off goes up evenly), rather than the 6581.</summary>
    public bool Mos8580;
    /// <summary>Memory the song leaves free for its player's driver (PSID v2): its first page and how many (0: not said).</summary>
    public int FreePage, FreePages;
    /// <summary>The program, to be put at <see cref="Load"/>.</summary>
    public byte[] Data = [];

    public static bool IsSid(byte[] b) =>
        b.Length > 0x76 && (b[0] == 'P' || b[0] == 'R') && b[1] == 'S' && b[2] == 'I' && b[3] == 'D';

    /// <exception cref="InvalidDataException">Not a SID song this reads.</exception>
    public static SidFile Read(byte[] b)
    {
        if (!IsSid(b)) throw new InvalidDataException("not a SID song");
        var sid = new SidFile
        {
            Rsid = b[0] == 'R',
            Version = U16(b, 4),
            Load = U16(b, 8),
            Init = U16(b, 10),
            Play = U16(b, 12),
            Songs = Math.Max(1, U16(b, 14)),
            StartSong = Math.Max(1, U16(b, 16)),
            Speed = (uint)(b[18] << 24 | b[19] << 16 | b[20] << 8 | b[21]),
            Name = Text(b, 0x16),
            Author = Text(b, 0x36),
            Released = Text(b, 0x56),
        };
        var dataOffset = U16(b, 6);
        if (sid.Version >= 2 && b.Length > 0x77)
        {
            sid.Ntsc = (U16(b, 0x76) >> 2 & 3) == 2;
            sid.Mos8580 = (U16(b, 0x76) >> 4 & 3) == 2;
            if (b.Length > 0x79) (sid.FreePage, sid.FreePages) = (b[0x78], b[0x79]);
        }
        if (dataOffset >= b.Length) throw new InvalidDataException("the SID song has no program");
        var data = b.AsSpan(dataOffset);
        if (sid.Load == 0)
        {
            if (data.Length < 2) throw new InvalidDataException("the SID song has no program");
            sid.Load = data[0] | data[1] << 8;
            data = data[2..];
        }
        sid.Data = data.ToArray();
        if (sid.Init == 0) sid.Init = sid.Load;
        if (sid.StartSong > sid.Songs) sid.StartSong = 1;
        return sid;
    }

    /// <summary>Whether tune <paramref name="song"/> (from 1) is played by the CIA's timer (60 Hz, or as its program sets it) rather than once a frame.</summary>
    public bool ByTimer(int song) => (Speed >> Math.Min(song - 1, 31) & 1) != 0;

    private static int U16(byte[] b, int o) => b[o] << 8 | b[o + 1];

    private static string Text(byte[] b, int o)
    {
        var n = 0;
        while (n < 32 && b[o + n] != 0) n++;
        return Encoding.Latin1.GetString(b, o, n).Trim();
    }
}
