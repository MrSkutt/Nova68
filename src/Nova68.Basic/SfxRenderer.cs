using System.Text.Json.Nodes;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Basic;

/// <summary>
/// TRACK SFX: a tracker instrument played as a sound effect. The compiler plays one note of
/// it with the ROM's tracker player in a machine of its own and records the sound, so it is
/// exactly as in the tracker (tables, filter, echo); the program plays the recording.
/// </summary>
public static class SfxRenderer
{
    public const int Rate = 22_050;
    private const int RowMs = 20;           // speed 1, tempo 125: 50 rows a second
    private const int MaxSeconds = 5;

    /// <summary>The instrument (a name or a number from 1) of the bank, playing the note (MIDI, 60 = C-4).</summary>
    public static short[] Render(string bankPath, string instrument, int note, int? ms, AssemblerOptions options, int line)
    {
        JsonObject bank;
        try
        {
            bank = JsonNode.Parse(File.ReadAllText(bankPath))!.AsObject();
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Text.Json.JsonException)
        {
            throw new BasicError(line, $"Cannot read the sound bank {Path.GetFileName(bankPath)}: {e.Message}");
        }
        var instruments = bank["Instruments"]?.AsArray() ?? throw new BasicError(line, "The sound bank has no instruments");
        var index = int.TryParse(instrument, out var n) ? n - 1
            : instruments.Select((i, k) => (i, k)).FirstOrDefault(p => string.Equals((string?)p.i?["Name"], instrument, StringComparison.OrdinalIgnoreCase), (null, -1)).Item2;
        if (index < 0 || index >= instruments.Count)
            throw new BasicError(line, $"The sound bank has no instrument {instrument}; it has {string.Join(", ", instruments.Select(i => (string?)i?["Name"]))}");
        var ins = instruments[index]!;

        // When the note is let go: as long as asked, else as AMOS Like Basic does: a sound
        // that fades by itself (sustain 0) is not let go, one with a table when it ends, the
        // rest after a quarter of a second
        var table = ins["Table"]?.AsArray().Count ?? 0;
        var sustain = (double?)ins["Sustain"] ?? 100;
        int? offMs = ms ?? (sustain == 0 ? null : table > 0 ? table * RowMs : 250);

        var rows = new List<string>();
        var total = MaxSeconds * 1000 / RowMs;
        const string empty = "--- .. .. ...|--- .. .. ...|--- .. .. ...";
        for (var r = 0; r < Math.Min(total, 256); r++) rows.Add(empty);
        rows[0] = $"{NoteText(note)} {index + 1:X2} .. ...|--- .. .. ...|--- .. .. ...";
        if (offMs is { } off)
        {
            var at = Math.Clamp(off / RowMs, 1, rows.Count - 1);
            rows[at] = "=== .. .. ...|--- .. .. ...|--- .. .. ...";
        }
        var song = new JsonObject
        {
            ["Format"] = "AmosTracker", ["Version"] = 1, ["Title"] = "sfx", ["Speed"] = 1, ["Tempo"] = 125, ["Channels"] = 3,
            ["Instruments"] = JsonNode.Parse(instruments.ToJsonString()), ["Order"] = new JsonArray(0),
            ["Patterns"] = new JsonArray(new JsonArray(rows.Select(r => (JsonNode?)JsonValue.Create(r)).ToArray())),
        };

        byte[] songBytes;
        try
        {
            var tracker = TrackerSong.FromJson(song.ToJsonString());
            songBytes = SongWriter.Write(tracker, new SampleFinder(bankPath).Load);
        }
        catch (Exception e) when (e is FormatException or NotSupportedException or IOException)
        {
            throw new BasicError(line, $"The sound bank {Path.GetFileName(bankPath)}: {e.Message}");
        }
        return Record(songBytes, options, line);
    }

    private static string NoteText(int midi)
    {
        string[] names = ["C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-"];
        midi = Math.Clamp(midi, 12, 119);
        return names[midi % 12] + (midi / 12 - 1);
    }

    /// <summary>"C-4", "C4", "C#4", "Bb3" or a number → MIDI (60 = C-4)</summary>
    public static int ParseNote(string text, int line)
    {
        var t = text.Trim();
        if (int.TryParse(t, out var number)) return number;
        if (t.Length is 2 or 3)
        {
            var semi = "C D EF G A B".IndexOf(char.ToUpperInvariant(t[0]));
            var rest = t[1..];
            if (rest.Length == 2 && rest[0] is '#' or 'b' or '-')
            {
                semi += rest[0] == '#' ? 1 : rest[0] == 'b' ? -1 : 0;
                rest = rest[1..];
            }
            if (semi >= 0 && rest.Length == 1 && char.IsAsciiDigit(rest[0]))
                return (rest[0] - '0' + 1) * 12 + semi;
        }
        throw new BasicError(line, $"\"{text}\" is not a note: write it like \"C-4\", \"C4\", \"F#3\" or 60");
    }

    /// <summary>Plays the song once in a machine of its own and records it, mono, from the first sound to the last.</summary>
    private static short[] Record(byte[] songBytes, AssemblerOptions options, int line)
    {
        var source = """
                    include "nova68.i"
                    text
            start:  lea     song,a0
                    moveq   #0,d1
                    rom     ROM_MUSICPLAY
            .wait:  rom     ROM_WAITVBL
                    bra.s   .wait
                    data
                    even
            song:   incbin  "__nova68_sfx.n68s"
            """;
        var asmOptions = new AssemblerOptions
        {
            ReadFile = p => Path.GetFileName(p) == "__nova68_sfx.n68s" ? songBytes
                : options.ReadFile?.Invoke(p) ?? (File.Exists(p) ? File.ReadAllBytes(p) : null),
        };
        asmOptions.IncludePaths.AddRange(options.IncludePaths);
        var program = M68kAssembler.AssembleText(source, "sfx.s", asmOptions);
        if (!program.Success) throw new BasicError(line, "TRACK SFX: " + string.Join("; ", program.Errors));

        var dir = Directory.CreateTempSubdirectory("nova68-sfx").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "sfx.n68"), program.Output);
            using var m = new Machine(Rate);
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "sfx.n68";
            m.Reset();
            var sound = new List<float>();
            const float quiet = 2f / 32768;
            var lastLoud = -1;
            for (var f = 0; f < MaxSeconds * Timing.FrameRate; f++)
            {
                m.RunFrame();
                var s = m.Audio.FrameSamples;
                for (var i = 0; i + 1 < s.Length; i += 2)
                {
                    var v = (s[i] + s[i + 1]) / 2;
                    if (Math.Abs(v) > quiet) lastLoud = sound.Count;
                    sound.Add(v);
                }
                if (lastLoud >= 0 && sound.Count - lastLoud > Rate / 5) break;   // 0.2 s of silence after it
            }
            var first = sound.FindIndex(v => Math.Abs(v) > quiet);
            if (first < 0) return [];
            return sound.Skip(first).Take(lastLoud - first + 1)
                .Select(v => (short)Math.Clamp(Math.Round(v * 32767), -32768, 32767)).ToArray();
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}
