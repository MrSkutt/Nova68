using System.Text.Json;
using SoundEffect = Nova68.Music.SoundEffect;

namespace Nova68.Editor.Music;

/// <summary>The sound effect workshop's effects (<see cref="Nova68.Music.SoundEffect"/>, shared with the host's sound
/// banks for NovaOS's workshop) as the editor's tracker has its instruments.</summary>
public static class SoundEffects
{
    private static readonly JsonSerializerOptions Options = new() { PropertyNameCaseInsensitive = true };

    /// <summary>The instrument the synth plays it with, named <paramref name="name"/>, keeping its numbers.</summary>
    public static TrackerInstrument ToInstrument(this SoundEffect e, string name) =>
        e.ToInstrumentJson(name).Deserialize<TrackerInstrument>(Options)!;

    /// <summary>The effect an instrument is: its numbers if the workshop made it, else as near as it comes.</summary>
    public static SoundEffect Of(TrackerInstrument inst) =>
        inst.Effect is { } kept ? kept.Copy() : SoundEffect.Of(JsonSerializer.SerializeToNode(inst));
}
