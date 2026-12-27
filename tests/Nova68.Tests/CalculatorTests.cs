using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The Calculator's programmer's side (HD/system/apps/calculator.s, its menu's Programmer): whole numbers of
/// 8, 16 or 32 bits in hex, decimal or binary, with AND, OR, XOR, NOT, shifts and rotations.</summary>
[Collection(nameof(CpuCollection))]
public class CalculatorTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Esc = 0x29, Backspace = 0x2A, Key1 = 0x1E, Key2 = 0x1F, KeyC = 0x06, KeyV = 0x19;

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-calculator-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "calculator.app"), Path.Combine(dir, "system", "apps", "calculator.app"));
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        private readonly int _size;                             // the app's text and data: its BSS after them
        public Session(string dir)
        {
            var program = File.ReadAllBytes(Path.Combine(dir, "system", "apps", "calculator.app"));
            _size = BinaryPrimitives.ReadInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadInt32BigEndian(program.AsSpan(6));
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.BootPath = "system/apps/calculator.app";
            M.Reset();
            Frames(90);
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            Frames(1);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(4);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(2); } Frames(3); }
        public void Click(int x, int y)
        {
            M.Input.MouseMove(x, y); Frames(2);
            M.Input.MouseButton(0, true); Frames(2);
            M.Input.MouseButton(0, false); Frames(6);
        }
        // Pressed in its window's contents
        public void Press(int x, int y)
        {
            var (top, left) = NovaOSTests.FrontOrigin(M);
            Click(left + x, top + y);
        }
        // The number it shows, as text: the first of its BSS, the app found in its room ("NAPP", then its
        // event routine there)
        public string Shown()
        {
            var ram = M.Bus.Ram;
            var at = Enumerable.Range(0, ram.Length / 2 - 4).Select(i => i * 2).First(i =>
                ram[i] == 'N' && ram[i + 1] == 'A' && ram[i + 2] == 'P' && ram[i + 3] == 'P'
                && BinaryPrimitives.ReadUInt32BigEndian(ram.AsSpan(i + 4)) - (uint)i is >= 16 and var d && d < (uint)_size);
            return System.Text.Encoding.ASCII.GetString(ram, at + _size, 48).Split('\0')[0];
        }
        public void Dispose() => M.Dispose();
    }

    // Its window's places: the lines HEX, DEC, BIN (pressed: the one typed in), 8, 16, 32 at their right; six rows
    // of six keys
    private static (int X, int Y) Base(int n) => (12 + 60, 56 + n * 12 + 5);
    private static (int X, int Y) Bits(int n) => (306 - 12 - 3 * 30 + n * 30 + 15, 54 + 10);
    private static (int X, int Y) KeyAt(int row, int column) => (12 + column * 48 + 21, 96 + row * 27 + 12);

    [Fact]
    public void The_programmers_side_works_on_whole_numbers_in_hex_with_AND_OR_XOR_NOT_and_shifts()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type("12*3=");
            Assert.Equal("36", s.Shown());                      // the basic one, as it opens
            s.Key(Key2, Cmd);                                   // Programmer: the number goes with it, in hex
            Assert.Equal("24", s.Shown());
            s.Key(Esc);
            s.Type("ff&3c=");
            Assert.Equal("3C", s.Shown());
            s.Type("f0|f=");
            Assert.Equal("FF", s.Shown());
            s.Type("ff^f=");
            Assert.Equal("F0", s.Shown());
            s.Type("~");                                        // NOT: all its 32 bits, in fours
            Assert.Equal("FFFF FF0F", s.Shown());
            s.Type("1<1f=");                                    // 1 << 31
            Assert.Equal("8000 0000", s.Shown());
            s.Type(">4=");                                      // >> 4: no sign comes with it
            Assert.Equal("800 0000", s.Shown());
            s.Type("dead<10=");
            Assert.Equal("DEAD 0000", s.Shown());
            s.Type("1<20=");                                    // 32 bits or more: none left
            Assert.Equal("0", s.Shown());
            s.Type("123456789");                                // no more digits than its size holds
            Assert.Equal("1234 5678", s.Shown());
            s.Key(Backspace);
            Assert.Equal("123 4567", s.Shown());
            s.Type("g.");                                       // (not its keys)
            Assert.Equal("123 4567", s.Shown());
            s.Key(Esc);
            Assert.Equal("0", s.Shown());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_programmers_side_shows_decimal_and_binary_and_cuts_a_number_to_8_or_16_bits()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Key(Key2, Cmd);
            var (x, y) = Base(1);                               // Dec
            s.Press(x, y);
            s.Type("100/7=");
            Assert.Equal("14", s.Shown());
            s.Type("100%7=");                                   // MOD
            Assert.Equal("2", s.Shown());
            s.Type("1234*99999=");
            Assert.Equal("123398766", s.Shown());
            s.Type("abc");                                      // (hex's digits: not decimal's)
            Assert.Equal("123398766", s.Shown());
            s.Type("5-6=");                                     // less than 0: round, with no sign
            Assert.Equal("4294967295", s.Shown());
            s.Type("4294967296");                               // (one more than 32 bits hold: its last digit not taken)
            Assert.Equal("429496729", s.Shown());
            s.Key(Esc);
            s.Type("0-1=");
            (x, y) = Bits(1);                                   // 16 bits: cut to them
            s.Press(x, y);
            Assert.Equal("65535", s.Shown());
            s.Type("+1=");                                      // round to 0
            Assert.Equal("0", s.Shown());
            s.Type("300");
            (x, y) = Bits(0);                                   // 8 bits
            s.Press(x, y);
            Assert.Equal("44", s.Shown());
            (x, y) = Base(2);                                   // Bin
            s.Press(x, y);
            Assert.Equal("10 1100", s.Shown());
            s.Key(Esc);
            s.Type("10000001");
            s.Type("23");                                       // (not binary's digits; and it is full)
            Assert.Equal("1000 0001", s.Shown());
            (x, y) = KeyAt(4, 0);                               // ROL: its top bit round to the bottom, in 8 bits
            s.Press(x, y);
            Assert.Equal("11", s.Shown());
            (x, y) = KeyAt(4, 1);                               // ROR: back
            s.Press(x, y);
            Assert.Equal("1000 0001", s.Shown());
            s.Type("~");
            Assert.Equal("111 1110", s.Shown());
            (x, y) = KeyAt(3, 1);                               // +/-: its two's complement
            s.Press(x, y);
            Assert.Equal("1000 0010", s.Shown());
            (x, y) = KeyAt(5, 4);                               // FF: hex's, nothing here
            s.Press(x, y);
            Assert.Equal("1000 0010", s.Shown());
            (x, y) = KeyAt(0, 5);                               // AC
            s.Press(x, y);
            Assert.Equal("0", s.Shown());
            (x, y) = KeyAt(4, 2);                               // 1, 0, 00, x, 1, 1, =: 1000 × 11
            s.Press(x, y);
            (x, y) = KeyAt(5, 2);
            s.Press(x, y);
            (x, y) = KeyAt(5, 3);
            s.Press(x, y);
            Assert.Equal("1000", s.Shown());
            (x, y) = KeyAt(2, 5);
            s.Press(x, y);
            (x, y) = KeyAt(4, 2);
            s.Press(x, y);
            Assert.Equal("1", s.Shown());
            s.Press(x, y);
            Assert.Equal("11", s.Shown());
            (x, y) = KeyAt(5, 5);
            s.Press(x, y);
            Assert.Equal("1 1000", s.Shown());
            s.Type("1/0=");
            Assert.Equal("Error", s.Shown());
            s.Type("1");                                        // the next key clears it
            Assert.Equal("1", s.Shown());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_programmers_number_is_copied_as_an_assembler_reads_it_and_goes_with_it_to_the_basic_side()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Key(Key2, Cmd);
            s.Type("dead");
            s.Key(KeyC, Cmd);
            Assert.Equal("$DEAD", System.Text.Encoding.ASCII.GetString(s.M.Host.Clipboard));
            s.M.Host.Clipboard = "%1010 0101"u8.ToArray();      // pasted: binary by its %, whatever the base
            s.Key(KeyV, Cmd);
            Assert.Equal("A5", s.Shown());
            s.M.Host.Clipboard = "0x1F"u8.ToArray();
            s.Key(KeyV, Cmd);
            Assert.Equal("1F", s.Shown());
            s.M.Host.Clipboard = "  beef, and more"u8.ToArray(); // in the base chosen, as far as its digits go
            s.Key(KeyV, Cmd);
            Assert.Equal("BEEF", s.Shown());
            var (x, y) = Base(2);                               // Bin
            s.Press(x, y);
            s.Key(KeyC, Cmd);
            Assert.Equal("%1011111011101111", System.Text.Encoding.ASCII.GetString(s.M.Host.Clipboard));
            (x, y) = Base(1);                                   // Dec
            s.Press(x, y);
            s.Key(KeyC, Cmd);
            Assert.Equal("48879", System.Text.Encoding.ASCII.GetString(s.M.Host.Clipboard));
            s.Key(Key1, Cmd);                                   // Basic: the number goes with it …
            Assert.Equal("48879", s.Shown());
            s.Type("/2=");
            Assert.Equal("24439.5", s.Shown());
            s.Key(Key2, Cmd);                                   // … and back, whole
            Assert.Equal("24439", s.Shown());
            s.Click(322, 8);                                    // its menu: Basic
            s.Click(316, 28);
            Assert.Equal("24439", s.Shown());
            s.Type(".5+1=");                                    // (the basic one's point)
            Assert.Equal("1.5", s.Shown());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_calculator_opens_again_as_it_was_left_the_programmers_side_its_base_and_its_size()
    {
        var dir = Drive();
        var cfg = Path.Combine(dir, "system", "calculator.cfg");
        try
        {
            using (var s = new Session(dir))
            {
                s.Key(Key2, Cmd);
                var (x, y) = Base(2);                           // Bin
                s.Press(x, y);
                (x, y) = Bits(1);                               // 16 bits
                s.Press(x, y);
            }
            Assert.Equal("121", File.ReadAllText(cfg));         // the programmer's, binary, 16 bits
            using (var s = new Session(dir))
            {
                s.Type("101~");
                Assert.Equal("1111 1111 1111 1010", s.Shown());
                s.Key(Key1, Cmd);
            }
            Assert.Equal("021", File.ReadAllText(cfg));
            using (var s = new Session(dir))
            {
                s.Type("1.5+1=");                               // the basic one
                Assert.Equal("2.5", s.Shown());
            }
            File.WriteAllText(cfg, "191");                      // not as it writes it: the basic one
            using (var s = new Session(dir))
            {
                s.Type("1.5+1=");
                Assert.Equal("2.5", s.Shown());
            }
        }
        finally { Directory.Delete(dir, true); }
    }
}
