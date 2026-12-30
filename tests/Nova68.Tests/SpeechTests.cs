using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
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

    private static readonly string Root = FindRoot();

    private static string FindRoot()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private const uint Mailbox = 0x03F0_0000;

    /// <summary>A Basic program run for 20 frames → the machine (its mailbox 1 when it got there).</summary>
    private static Machine Run(string source, string dir)
    {
        File.WriteAllText(Path.Combine(dir, "test.bas"), source);
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root, "sdk"));
        var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "test.n68";
        m.Reset();
        for (var i = 0; i < 20; i++) m.RunFrame();
        return m;
    }

    private static uint Reg(Machine m, int voice, uint reg) => m.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4);

    [Fact]
    public void Say_in_basic_speaks_a_string_made_as_the_program_runs()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-say").FullName;
        try
        {
            using var m = Run($"""
                S = 68
                A$ = "Score " + STR$(S)
                SAY A$
                WAIT VBL : WAIT VBL
                LOKE {Mailbox}, 1
                DO : WAIT VBL : LOOP
                """, dir);
            Assert.Equal(1u, m.Bus.Read32(Mailbox));
            var voice = Enumerable.Range(24, 8).First(v => Reg(m, v, Audio.VSampleLength) > 0);
            Assert.Equal((uint)Speech.Say("Score 68").Length, Reg(m, voice, Audio.VSampleLength));
            Assert.Equal((uint)Speech.Rate, Reg(m, voice, Audio.VSampleRate));
            Assert.Equal(1u, Reg(m, voice, Audio.VCmd) & 1);
            m.RunFrame();
            Assert.True(m.Audio.FrameSamples.ToArray().Max(Math.Abs) > 0.05f);  // and it is heard
            Assert.True(new FileInfo(Path.Combine(dir, "test.n68")).Length < 100_000);   // no speech in the program
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Say_takes_turns_with_two_buffers_and_says_nothing_for_nothing()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-say").FullName;
        try
        {
            using var m = Run($"""
                SAY ""
                SAY "One"
                SAY "Two"
                SAY "Three"
                LOKE {Mailbox}, 1
                DO : WAIT VBL : LOOP
                """, dir);
            Assert.Equal(1u, m.Bus.Read32(Mailbox));
            var playing = Enumerable.Range(24, 8).Where(v => (Reg(m, v, Audio.VCmd) & 1) == 1).ToList();
            Assert.Equal(2, playing.Count);                                  // "One" stopped: its buffer said "Three"
            var addresses = playing.Select(v => Reg(m, v, Audio.VSampleAddr)).ToList();
            Assert.Equal(512 * 1024, (int)Math.Abs((long)addresses[0] - addresses[1]));
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void The_host_speaks_a_block_into_a_buffer()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        const uint text = 0x10_0000, block = 0x10_1000, buffer = 0x20_0000;
        var words = "Hello"u8.ToArray();
        for (var i = 0; i < words.Length; i++) m.Bus.Write8(text + (uint)i, words[i]);
        void Call(uint pitch, uint melody, uint size)
        {
            m.Bus.Write32(block, text);
            m.Bus.Write32(block + 4, (uint)words.Length);
            m.Bus.Write32(block + 8, pitch);
            m.Bus.Write32(block + 20, melody);
            m.Bus.Write32(MemoryMap.HostRegs + HostInterface.Arg0, block);
            m.Bus.Write32(MemoryMap.HostRegs + HostInterface.Arg1, buffer);
            m.Bus.Write32(MemoryMap.HostRegs + HostInterface.Arg2, size);
            m.Bus.Write32(MemoryMap.HostRegs + HostInterface.Command, HostInterface.CmdSay);
        }
        int Result() => (int)m.Bus.Read32(MemoryMap.HostRegs + HostInterface.Result);

        var hello = Speech.Say("Hello");
        Call(0, 0, 1024 * 1024);
        Assert.Equal(hello.Length, Result());
        Assert.Equal((uint)hello.Length, m.Bus.Read32(buffer));
        Assert.Equal((uint)Speech.Rate, m.Bus.Read32(buffer + 4));
        Assert.Equal(hello[1000], (short)m.Bus.Read16(buffer + 8 + 2000));

        Call(0, 0, 8 + 200);                                                 // only 100 frames fit
        Assert.Equal(hello.Length, Result());
        Assert.Equal(100u, m.Bus.Read32(buffer));

        Call(200 << 16, 0xFFFF_FFFF, 1024 * 1024);                           // a robot's high voice
        var robot = Speech.Say("Hello", new Speech.Voice(200, 1, 1, 0));
        Assert.Equal(robot.Length, Result());
        Assert.Equal(robot[1000], (short)m.Bus.Read16(buffer + 8 + 2000));

        Call(0, 0, 4);
        Assert.Equal(HostInterface.ErrBadArgument, Result());
    }

    [Fact]
    public void Say_voice_changes_the_voice_and_with_nothing_gives_the_default_back()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-say").FullName;
        try
        {
            using var m = Run($"""
                SAY VOICE 200, 1.5, 1.2, 0
                SAY "Hello there"
                SAY VOICE
                SAY "Hello there"
                LOKE {Mailbox}, 1
                DO : WAIT VBL : LOOP
                """, dir);
            Assert.Equal(1u, m.Bus.Read32(Mailbox));
            var lengths = Enumerable.Range(24, 8).Where(v => (Reg(m, v, Audio.VCmd) & 1) == 1)
                .Select(v => (int)Reg(m, v, Audio.VSampleLength)).Order().ToList();
            var robot = Speech.Say("Hello there", new Speech.Voice(200, 1.5, 1.2, 0));
            Assert.Equal([robot.Length, Speech.Say("Hello there").Length], lengths);
            var voice = Enumerable.Range(24, 8).First(v => Reg(m, v, Audio.VSampleLength) == robot.Length);
            var addr = Reg(m, voice, Audio.VSampleAddr);
            Assert.Equal(robot[2000], (short)m.Bus.Read16(addr + 4000));       // the very same voice
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}
