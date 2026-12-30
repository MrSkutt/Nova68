using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Voice;

namespace Nova68.Tests;

/// <summary>SAY's modern voice: how she reads, what she makes, and how a program asks for her.</summary>
[Collection(nameof(CpuCollection))]
public class VoiceTests(VoiceTests.Eleanor eleanor) : IClassFixture<VoiceTests.Eleanor>
{
    public sealed class Eleanor : IDisposable
    {
        public ModernVoice Voice { get; } = new();
        public void Dispose() => Voice.Dispose();
    }

    private string Sounds(string text) => string.Join(" | ", eleanor.Voice.Sounds(text));

    [Theory]
    [InlineData("Hello. I am Nova sixty eight.", "həlˈO. ˌI ɐm nˈOvə sˈɪksti ˈAt.")]
    [InlineData("the gate and the engine", "ðə ɡˈAt ænd ði ˈɛnʤən")]               // "the" by what comes after it
    [InlineData("go to an exit, get in", "ɡˌO tʊ ɐn ˈɛɡzət, ɡɛt ˈɪn")]
    [InlineData("12,500", "twˈɛlv θˈWzᵊnd fˈIv hˈʌndɹəd")]
    [InlineData("3.5%", "θɹˈi pˈYnt fˈIv pəɹsˈɛnt")]
    [InlineData("HP", "ˌAʧpˈi")]                                                     // letter by letter
    [InlineData("you YOU", "ju jˈu")]                                                // large letters: with weight
    [InlineData("can I? I can", "kæn ˌI? ˌI kˈæn")]                                  // before a pause otherwise
    [InlineData("[HH EH L OW _ DH EH R]", "hˈɛlO ðˈɛɹ")]                             // the old voice's phonemes
    [InlineData("wexlings blorked", "wˈɛksəlɪŋz blˈɔɹkt")]                           // nobody's words: by the rules
    [InlineData("glorbax's", "ɡlˈɔɹbæksᵻz")]
    [InlineData("\"Yes,\" she said (quietly).", "jˈɛs, ʃi sˈɛd, kwˈIətli.")]
    [InlineData(" ... ", "")]
    [InlineData("", "")]
    public void She_reads_words_numbers_and_marks(string text, string sounds) => Assert.Equal(sounds, Sounds(text));

    [Fact]
    public void A_long_text_is_cut_between_its_sentences()
    {
        var pieces = eleanor.Voice.Sounds(string.Join(" ", Enumerable.Repeat("The quick brown fox jumps over the lazy dog, and then it sleeps.", 12)));
        Assert.InRange(pieces.Count, 2, 5);
        Assert.All(pieces, p => Assert.InRange(p.Length, 10, 350));
        Assert.All(pieces, p => Assert.EndsWith(".", p));
        var endless = eleanor.Voice.Sounds(string.Concat(Enumerable.Repeat("monkey ", 100)));
        Assert.All(endless, p => Assert.InRange(p.Length, 10, 350));
        Assert.Equal(100, endless.Sum(p => p.Split(' ').Length));
    }

    [Fact]
    public void She_speaks_at_once_and_loud_and_says_it_again_without_making_it_again()
    {
        var voice = eleanor.Voice;
        var said = voice.Say("The gate is open.", 1)!;
        Assert.InRange(said.Length / (double)voice.Rate, 0.6, 1.8);
        Assert.InRange(said.Max(s => Math.Abs((int)s)), 12_000, 32_200);
        Assert.InRange(Array.FindIndex(said, s => Math.Abs((int)s) > 500), 0, voice.Rate / 20);      // no silence first
        Assert.Same(said, voice.Say("The gate is open.", 1));
        var fast = voice.Say("The gate is open.", 1.6)!;
        Assert.InRange(fast.Length, said.Length * 0.45, said.Length * 0.85);
        Assert.Empty(voice.Say("...", 1)!);
        Assert.InRange(voice.Say("One. " + new string('a', 3) + " two.", double.NaN)!.Length, 1000, 200_000);
    }

    // ── From a program ───────────────────────────────────────────────

    private const uint Mailbox = 0x03F0_0000;

    private static string Root
    {
        get
        {
            var dir = AppContext.BaseDirectory;
            while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
            return dir;
        }
    }

    private static BuildResult Compile(string source, string dir)
    {
        File.WriteAllText(Path.Combine(dir, "test.bas"), source);
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root, "sdk"));
        var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
        return new BuildResult(r.Success, string.Join("\n", r.Errors), r.Success ? r.Assembly.Output : []);
    }

    private sealed record BuildResult(bool Success, string Errors, byte[] Program);

    /// <summary>A voice that only notes what it is asked.</summary>
    private sealed class Noted : IVoice
    {
        public List<string> Asked { get; } = [];
        public int Rate => 24_000;
        public void Prepare() => Asked.Add("prepare");
        public short[]? Say(string text, double speed)
        {
            Asked.Add($"{text} {speed:0.##}".Replace(',', '.'));
            return Mute ? null : [.. Enumerable.Repeat((short)1000, 2400)];
        }
        public bool Mute { get; init; }
    }

    private static (uint Rate, uint Length)[] Spoken(string source, IVoice? voice)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-voice").FullName;
        try
        {
            var built = Compile(source + $"\nLOKE {Mailbox}, 1\nDO : WAIT VBL : LOOP\n", dir);
            Assert.True(built.Success, built.Errors);
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), built.Program);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Voice = voice;
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();
            Assert.Equal(1u, m.Bus.Read32(Mailbox));
            uint Reg(int v, uint reg) => m.Audio.Read((uint)v * Audio.VoiceStride + reg, 4);
            return [.. Enumerable.Range(24, 8).Where(v => Reg(v, Audio.VSampleLength) > 0)
                .Select(v => (Reg(v, Audio.VSampleRate), Reg(v, Audio.VSampleLength)))];
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Say_voice_with_her_name_asks_for_her_and_without_one_for_the_old_voice()
    {
        var voice = new Noted();
        var spoken = Spoken("""
            SAY VOICE "Eleanor"
            SAY "One"
            """, voice);
        Assert.Equal(["prepare", "One 1"], voice.Asked);
        Assert.Equal([(24_000u, 2400u)], spoken);

        voice = new Noted();
        spoken = Spoken("""
            SAY VOICE "eleanor", 1.25
            SAY "Two"
            SAY VOICE
            SAY "Old"
            """, voice);
        Assert.Equal(["prepare", "Two 1.25"], voice.Asked);
        Assert.Contains(((uint)Speech.Rate, (uint)Speech.Say("Old").Length), spoken);
    }

    [Fact]
    public void Where_she_cannot_speak_the_old_voice_says_her_words()
    {
        const string program = """
            SAY VOICE "Eleanor"
            SAY "Hello"
            """;
        var old = ((uint)Speech.Rate, (uint)Speech.Say("Hello").Length);
        Assert.Equal([old], Spoken(program, null));
        Assert.Equal([old], Spoken(program, new Noted { Mute = true }));
    }

    [Fact]
    public void She_is_heard_from_a_program()
    {
        var spoken = Assert.Single(Spoken("""
            SAY VOICE "Eleanor"
            SAY "The gate is open."
            """, eleanor.Voice));
        Assert.Equal(24_000u, spoken.Rate);
        Assert.InRange(spoken.Length, 14_000u, 44_000u);
    }

    [Theory]
    [InlineData("SAY VOICE \"Bob\"", "Eleanor")]
    [InlineData("SAY VOICE \"Eleanor\", 1, 2", "one value more")]
    public void A_name_she_has_not_is_an_error(string source, string told)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-voice").FullName;
        try
        {
            var built = Compile(source, dir);
            Assert.False(built.Success);
            Assert.Contains(told, built.Errors);
        }
        finally { Directory.Delete(dir, true); }
    }
}
