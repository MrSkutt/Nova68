using System.Globalization;
using System.Text;
using Microsoft.ML.OnnxRuntime;
using Nova68.Core;

namespace Nova68.Voice;

/// <summary>
/// SAY's modern voice, Eleanor: Kitten TTS 2 Pico (Apache License 2.0), a network of seven million
/// weights that makes sounds into speech, faster than it is said on one thread of any processor.
/// Fetched when it is first asked for, some 50 MB of the computer's memory and none of the machine's.
/// </summary>
public sealed class ModernVoice : IVoice, IDisposable
{
    public int Rate => 24_000;

    private const int StyleSize = 256;
    private const long Edge = 0, End = 10;                  // the symbols around what is said
    private const float Gain = 1.35f, Loudest = 0.98f;
    private const float Heard = 0.01f;                      // quieter than this before and after the words is cut away …
    private const int Before = 480, After = 1920;           // … but for so many samples
    private const int Gap = 3600;                           // between two pieces of a long text
    private const int Kept = 4_000_000;                     // samples of what it has said last, said again at once

    private sealed record Parts(InferenceSession Network, float[] Styles, Dictionary<char, long> Symbols, Pronunciation Pronunciation);

    private readonly object _one = new();
    private Task<Parts?>? _parts;
    private bool _gone;
    private readonly LinkedList<(string Text, double Speed, short[] Samples)> _said = [];

    public void Prepare() => Fetched();

    private Task<Parts?> Fetched()
    {
        lock (_one) return _parts ??= Task.Run(Fetch);
    }

    private static Stream Data(string name) =>
        typeof(ModernVoice).Assembly.GetManifestResourceStream(name) ?? throw new FileNotFoundException(name);

    private static Parts? Fetch()
    {
        try
        {
            using var file = Data("voice.onnx");
            var model = new byte[file.Length];
            file.ReadExactly(model);
            using var options = new SessionOptions
            {
                IntraOpNumThreads = Math.Clamp(Environment.ProcessorCount / 2, 1, 4),
                InterOpNumThreads = 1,
                LogSeverityLevel = OrtLoggingLevel.ORT_LOGGING_LEVEL_ERROR,
            };
            options.AddSessionConfigEntry("session.intra_op.allow_spinning", "0");      // its threads sleep between two words
            var network = new InferenceSession(model, options);

            using var halves = new BinaryReader(Data("eleanor.bin"));
            var styles = new float[halves.BaseStream.Length / 2];
            for (var i = 0; i < styles.Length; i++) styles[i] = (float)halves.ReadHalf();

            using var list = new StreamReader(Data("symbols.txt"), Encoding.UTF8);
            var symbols = new Dictionary<char, long>();
            while (list.ReadLine() is { } line)
            {
                var tab = line.IndexOf('\t');
                symbols[line[tab + 1]] = long.Parse(line.AsSpan(0, tab), CultureInfo.InvariantCulture);
            }
            using var words = Data("words.txt.gz");
            return new Parts(network, styles, symbols, new Pronunciation(new WordList(words)));
        }
        catch (Exception e) when (e is OnnxRuntimeException or TypeInitializationException or DllNotFoundException or EntryPointNotFoundException
            or BadImageFormatException or IOException)
        {
            Console.Error.WriteLine("SAY's modern voice cannot speak on this computer: " + (e.InnerException ?? e).Message);
            return null;
        }
    }

    /// <summary>The text's sounds, as the network is given them.</summary>
    public IReadOnlyList<string> Sounds(string text) => Fetched().Result?.Pronunciation.Read(text) ?? [];

    public short[]? Say(string text, double speed)
    {
        speed = Math.Clamp(double.IsFinite(speed) ? speed : 1, 0.3, 3);
        lock (_said)
        {
            if (_gone) return null;
            for (var node = _said.First; node is not null; node = node.Next)
                if (node.Value.Speed == speed && node.Value.Text == text)
                {
                    _said.Remove(node);
                    _said.AddFirst(node);
                    return node.Value.Samples;
                }
            if (Fetched().Result is not { } parts) return null;
            short[] samples;
            try { samples = Speak(parts, text, (float)speed); }
            catch (OnnxRuntimeException e)
            {
                Console.Error.WriteLine("SAY's modern voice: " + e.Message);
                return null;
            }
            _said.AddFirst((text, speed, samples));
            while (_said.Count > 1 && _said.Sum(s => (long)s.Samples.Length) > Kept) _said.RemoveLast();
            return samples;
        }
    }

    private static short[] Speak(Parts parts, string text, float speed)
    {
        var result = new List<short>();
        foreach (var sounds in parts.Pronunciation.Read(text))
        {
            var symbols = new List<long> { Edge };
            foreach (var c in sounds)
                if (parts.Symbols.TryGetValue(c, out var number)) symbols.Add(number);
            symbols.Add(End);
            symbols.Add(Edge);
            var row = Math.Min(symbols.Count - 1, parts.Styles.Length / StyleSize - 1) * StyleSize;

            using var input = OrtValue.CreateTensorValueFromMemory(symbols.ToArray(), [1, symbols.Count]);
            using var style = OrtValue.CreateTensorValueFromMemory(parts.Styles.AsSpan(row, StyleSize).ToArray(), [1, StyleSize]);
            using var pace = OrtValue.CreateTensorValueFromMemory([speed], [1]);
            using var run = new RunOptions();
            using var output = parts.Network.Run(run, ["input_ids", "style", "speed"], [input, style, pace], ["waveform", "durations"]);
            var wave = output[0].GetTensorDataAsSpan<float>();
            var durations = output[1].GetTensorDataAsSpan<long>();

            // the last symbol's sound is no part of the words; nor is the silence around them
            long total = 0;
            foreach (var d in durations) total += d;
            if (total > 0 && durations[^1] > 1)
                wave = wave[..Math.Max(1, wave.Length - (int)((durations[^1] - 1) * (wave.Length / total)))];
            int from = 0, to = wave.Length;
            while (from < to && Math.Abs(wave[from]) < Heard) from++;
            while (to > from && Math.Abs(wave[to - 1]) < Heard) to--;
            if (from == to) continue;
            from = Math.Max(0, from - Before);
            to = Math.Min(wave.Length, to + After);
            wave = wave[from..to];

            var peak = 0f;
            foreach (var v in wave) peak = Math.Max(peak, Math.Abs(v));
            var gain = Math.Min(Gain, Loudest / peak) * 32767;
            if (result.Count > 0) result.AddRange(new short[Gap]);
            var fade = Math.Min(120, wave.Length / 8);
            for (var i = 0; i < wave.Length; i++)
            {
                var edge = Math.Min(i, wave.Length - 1 - i);
                result.Add((short)(wave[i] * gain * (edge < fade ? (float)edge / fade : 1)));
            }
        }
        return [.. result];
    }

    public void Dispose()
    {
        lock (_said)
        {
            _gone = true;
            _said.Clear();
        }
        lock (_one)
        {
            _parts?.ContinueWith(p => { if (p.Status == TaskStatus.RanToCompletion) p.Result?.Network.Dispose(); }, TaskScheduler.Default);
            _parts = null;
        }
    }
}
