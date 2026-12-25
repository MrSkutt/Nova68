namespace Nova68.Core;

/// <summary>
/// Tracker songs (.amostrk) for NovaOS's tracker, which edits them as an image ("N68T", see
/// docs/manual/35-songs.md): the host has the JSON and the instruments' compiler, the machine
/// the patterns. Set on <see cref="HostInterface.Tracks"/> by the host (Nova68.Music.TrackFiles).
/// </summary>
public interface ITrackFiles
{
    /// <summary>The song at a full path (null: a new one) as an image, with its path on the drive
    /// written into it; null if it is not a tracker song.</summary>
    byte[]? Read(string? fullPath, string drivePath);

    /// <summary>The image's song saved as an .amostrk at a full path.</summary>
    void Write(ReadOnlySpan<byte> image, string fullPath);

    /// <summary>What the image asks to be played (its PLAY fields) as an .n68s; samples looked for
    /// from <paramref name="songFolder"/> (null: the song has no file yet). Null if it cannot be played.</summary>
    /// <param name="line">A 303's line tried in it (<see cref="Make"/>'s block), heard though it is not in the image; empty: none.</param>
    /// <param name="drums">A drum groove tried in it, the same.</param>
    byte[]? Compile(ReadOnlySpan<byte> image, string? songFolder, ReadOnlySpan<byte> line = default, ReadOnlySpan<byte> drums = default);

    /// <summary>A 303's line or a drum groove (its block: TMB_… in nova68.i) made, changed, put in the image or kept, as
    /// <paramref name="op"/> (TMK_…) says → what that gives.</summary>
    /// <param name="room">The image, with room for the largest.</param>
    /// <param name="names">Where the names of the list go (TMK_NAMES).</param>
    /// <param name="kept">The folder of those one has kept; null: there is none to keep them in.</param>
    int Make(Span<byte> room, Span<byte> block, int op, uint value, Span<byte> names, string? kept);

    /// <summary>The image's length, from its header (0 if it is not one).</summary>
    int Length(ReadOnlySpan<byte> header);

    /// <summary>The instruments of the song at a full path put in the image's (its room all an image
    /// can take) → the image's new length.</summary>
    int TakeInstruments(Span<byte> room, string fullPath);

    /// <summary>Instrument <paramref name="number"/>'s parameters (IP_… in nova68.i) into the block; its
    /// sample looked for from <paramref name="songFolder"/>, its path given as on the drive at
    /// <paramref name="driveRoot"/>.</summary>
    void GetInstrument(ReadOnlySpan<byte> image, int number, Span<byte> block, string? songFolder = null, string? driveRoot = null);

    /// <summary>Instrument <paramref name="number"/> given the block's parameters, those that differ from
    /// what it has (0: a new one after the last, as the editor's tracker makes it) → its number.</summary>
    int SetInstrument(Span<byte> room, int number, ReadOnlySpan<byte> block, string? songFolder = null, string? driveRoot = null);

    /// <summary>A sound bank (the sound effect workshop's .amostrk) at a full path as an image of its effects' numbers
    /// (null: a new one) for NovaOS's workshop (HOST_SFXREAD).</summary>
    byte[] ReadBank(string? fullPath);

    /// <summary>A bank's image's length, from its header (0 if it is not one).</summary>
    int BankLength(ReadOnlySpan<byte> header);

    /// <summary>The bank's image saved as an .amostrk at a full path, what else the file had kept.</summary>
    void WriteBank(ReadOnlySpan<byte> image, string fullPath);

    /// <summary>Effect <paramref name="effect"/> (from 0) of the bank's image played once, as an .n68s.</summary>
    byte[] BankSound(ReadOnlySpan<byte> image, int effect);

    /// <summary>An effect's block given new numbers: a new effect of a kind, or its own changed a little.</summary>
    void MakeEffect(Span<byte> block, int kind, int seed);

    /// <summary>An effect's block drawn, its volume and its pitch, in w × h pixels in the colours given → its ms.</summary>
    int EffectCurve(ReadOnlySpan<byte> block, Span<byte> pixels, int w, int h, uint colours);

    /// <summary>Effect <paramref name="effect"/> of the bank's image as an instrument file's text (.amosinst).</summary>
    string EffectInstrument(ReadOnlySpan<byte> image, int effect);
}
