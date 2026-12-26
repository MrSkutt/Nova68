using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

public class SpeechTests
{
    private static string Phonemes(string text) =>
        string.Join(" ", SpeechRules.ToPhonemes(text).Where(p => p != "_"));

    [Theory]
    [InlineData("hello", "HH EH L OW")]
    [InlineData("night", "N AY T")]
    [InlineData("knight", "N AY T")]
    [InlineData("phone", "F OW N")]
    [InlineData("nation", "N EY SH AX N")]
    [InlineData("green", "G R IY N")]
    [InlineData("battery", "B AE T ER IY")]
    [InlineData("the", "DH AX")]
    public void Letters_become_phonemes(string word, string expected) => Assert.Equal(expected, Phonemes(word));

    [Fact]
    public void Numbers_are_read_as_words()
    {
        Assert.Equal("nineteen hundred", SpeechRules.NumberWords("1900"));
        Assert.Equal("sixty eight", SpeechRules.NumberWords("68"));
        Assert.Equal("nineteen eighty six", SpeechRules.NumberWords("1986"));
        Assert.Equal("nineteen oh five", SpeechRules.NumberWords("1905"));
        Assert.Equal("two thousand five", SpeechRules.NumberWords("2005"));
        Assert.Equal("three thousand one hundred twelve", SpeechRules.NumberWords("3112"));
        Assert.Equal("zero zero seven", SpeechRules.NumberWords("007"));
        Assert.Equal(Phonemes("sixty eight"), Phonemes("68"));
    }

    [Fact]
    public void Phonemes_in_brackets_and_pauses()
    {
        Assert.Equal("HH AH L OW", Phonemes("[hh ah l ow]"));
        Assert.Equal("HH AH L OW", Phonemes("[HH AH XX L OW]"));          // an unknown one left out
        Assert.Equal("Y EH S , N OW .", Phonemes("Yes, no."));
        Assert.Equal("HH UW ?", Phonemes("who?"));
    }

    [Fact]
    public void Speech_is_sound_of_a_fitting_length()
    {
        var hello = Speech.Say("Hello");
        var seconds = hello.Length / (double)Speech.Rate;
        Assert.InRange(seconds, 0.3, 1.0);
        Assert.InRange(hello.Max(s => Math.Abs((int)s)), 25_000, 32_767);
        Assert.Equal(hello, Speech.Say("Hello"));                          // the same every time
        var sentence = Speech.Say("Welcome to the bunker. Is anybody there?");
        Assert.InRange(sentence.Length / (double)Speech.Rate, 2.0, 4.5);
        var slow = Speech.Say("Hello", Speech.Voice.Default with { Speed = 0.5 });
        Assert.InRange(slow.Length, hello.Length * 1.7, hello.Length * 2.3);
        Assert.Empty(Speech.Say("  ... "));
    }

    [Fact]
    public void A_vowel_is_louder_than_a_hiss_and_a_stop_is_silent_first()
    {
        double Rms(short[] s, double from, double to)
        {
            int a = (int)(from * Speech.Rate), b = (int)(to * Speech.Rate);
            return Math.Sqrt(s[a..b].Average(x => (double)x * x));
        }
        var s = Speech.Say("[AA S AA]");
        Assert.True(Rms(s, 0.02, 0.08) > 2 * Rms(s, 0.14, 0.18));
        Assert.True(Rms(s, 0.14, 0.18) > 1000);                            // the S is heard
        var t = Speech.Say("[AA T AA]");
        Assert.True(Rms(t, 0.14, 0.16) < Rms(t, 0.02, 0.08) / 5);          // the closure
    }

    [Fact]
    public void Say_in_basic_plays_the_words_on_a_voice()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-say").FullName;
        try
        {
            const uint mailbox = 0x03F0_0000;
            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                SAY "Hello"
                WAIT VBL : WAIT VBL
                LOKE {mailbox}, 1
                DO : WAIT VBL : LOOP
                """);
            var options = new AssemblerOptions();
            var root = AppContext.BaseDirectory;
            while (!File.Exists(Path.Combine(root, "Nova68.slnx"))) root = Path.GetDirectoryName(root)!;
            options.IncludePaths.Add(Path.Combine(root, "sdk"));
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();
            Assert.Equal(1u, m.Bus.Read32(mailbox));
            uint Reg(int voice, uint reg) => m.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4);
            var voice = Enumerable.Range(24, 8).First(v => Reg(v, Audio.VSampleLength) > 0);
            Assert.Equal((uint)Speech.Say("Hello").Length, Reg(voice, Audio.VSampleLength));
            Assert.Equal((uint)Speech.Rate, Reg(voice, Audio.VSampleRate));
            m.RunFrame();
            Assert.True(m.Audio.FrameSamples.ToArray().Max(Math.Abs) > 0.05f);  // and it is heard
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Say_needs_its_words_in_quotation_marks()
    {
        var r = BasicCompiler.CompileText("A$ = \"Hi\"\nSAY A$\n", Path.Combine(Path.GetTempPath(), "say.bas"), new AssemblerOptions());
        Assert.False(r.Success);
        Assert.Contains(r.Errors, e => e.Line == 2 && e.Message.Contains("SAY"));
    }
}
