namespace Nova68.Core;

/// <summary>
/// A voice HOST_SAY has beside its own of the 1980s (<see cref="Speech"/>): the block's SPK_VOICE
/// asks for it. Too large for the machine's own code, so a host brings it (Nova68.Voice); where it
/// cannot (in a browser), the old voice says the words.
/// </summary>
public interface IVoice
{
    /// <summary>Its samples in a second.</summary>
    int Rate { get; }

    /// <summary>Fetched in the background, so that its first words come at once.</summary>
    void Prepare();

    /// <summary>The words said (or phonemes in brackets, as <see cref="Speech"/>'s), 16-bit mono; null: it cannot speak on this computer.</summary>
    short[]? Say(string text, double speed);
}
