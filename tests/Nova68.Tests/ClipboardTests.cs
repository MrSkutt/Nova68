using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The machine's clipboard (CLIPPUT, CLIPGET) and the computer's (HostInterface.HostClipboard).</summary>
public sealed class ClipboardTests : IDisposable
{
    // The computer's clipboard, as Windows keeps text (its lines ending with CR LF)
    private sealed class Computer : IClipboard
    {
        public string? Text;
        public int Asked;
        public string? GetText() { Asked++; return Text; }
        public void SetText(string text) => Text = text.Replace("\n", "\r\n");
    }

    private readonly byte[] _ram = new byte[0x10000];
    private readonly HostInterface _host;

    public ClipboardTests() => _host = new HostInterface(_ram);

    public void Dispose() => _host.Dispose();

    private int Call(uint command, uint a0 = 0, uint a1 = 0)
    {
        _host.Write(HostInterface.Arg0, a0, 4);
        _host.Write(HostInterface.Arg1, a1, 4);
        _host.Write(HostInterface.Command, command, 4);
        return (int)_host.Read(HostInterface.Result, 4);
    }

    private void Copy(byte[] bytes)
    {
        bytes.CopyTo(_ram, 0x100);
        Assert.Equal(0, Call(HostInterface.CmdClipPut, 0x100, (uint)bytes.Length));
    }

    private string Paste()
    {
        var length = Call(HostInterface.CmdClipGet, 0x1000, 0x1000);
        return Encoding.UTF8.GetString(_ram, 0x1000, length);
    }

    [Fact]
    public void Text_copied_in_the_machine_is_on_the_computers_clipboard_and_the_computers_is_pasted()
    {
        var computer = new Computer { Text = "from before" };
        _host.HostClipboard = computer;
        Copy(Encoding.UTF8.GetBytes("Hej då\nrad två\n"));
        Assert.Equal("Hej då\r\nrad två\r\n", computer.Text);           // as UTF-8 text, there
        Assert.Equal("Hej då\nrad två\n", Paste());                     // and back as it was put

        computer.Text = "from the computer\r\nline 2\rline 3";        // copied in another program
        Assert.Equal("from the computer\nline 2\nline 3", Paste());     // its lines ending with LF
        Assert.Equal("from the computer\nline 2\nline 3", Encoding.UTF8.GetString(_host.Clipboard));

        computer.Text = null;                                           // (a picture there: no text)
        Assert.Equal("from the computer\nline 2\nline 3", Paste());     // the machine's own
    }

    [Fact]
    public void Bytes_copied_that_are_not_text_come_back_as_they_were_from_the_computers_clipboard()
    {
        _host.HostClipboard = new Computer();
        Copy([0x41, 0xFF, 0x0A, 0x42]);                                 // (not UTF-8)
        var length = Call(HostInterface.CmdClipGet, 0x1000, 0x1000);
        Assert.Equal(new byte[] { 0x41, 0xFF, 0x0A, 0x42 }, _ram.AsSpan(0x1000, length).ToArray());
    }

    [Fact]
    public void Without_the_computers_the_machines_clipboard_is_its_own()
    {
        Copy(Encoding.UTF8.GetBytes("only here"));
        Assert.Equal("only here", Paste());
    }
}
