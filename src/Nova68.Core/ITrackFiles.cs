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
    byte[]? Compile(ReadOnlySpan<byte> image, string? songFolder);

    /// <summary>The image's length, from its header (0 if it is not one).</summary>
    int Length(ReadOnlySpan<byte> header);
}
