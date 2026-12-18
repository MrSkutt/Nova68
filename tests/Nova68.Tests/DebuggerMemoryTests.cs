using Nova68.Core;
using Nova68.Editor;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>The debugger's memory: bytes and text found in it (the find box, the machine's find), pointers followed.</summary>
[Collection(nameof(CpuCollection))]
public class DebuggerMemoryTests
{
    [Theory]
    [InlineData("Nova", new byte[] { 0x4E, 0x6F, 0x76, 0x61 })]
    [InlineData("\" a b \"", new byte[] { 0x20, 0x61, 0x20, 0x62, 0x20 })]
    [InlineData("$4E75", new byte[] { 0x4E, 0x75 })]
    [InlineData("$4E $75 $1", new byte[] { 0x4E, 0x75, 0x01 })]
    [InlineData("0x4E75", new byte[] { 0x4E, 0x75 })]
    [InlineData("4E 75 00", new byte[] { 0x4E, 0x75, 0x00 })]
    [InlineData("CAFE", new byte[] { 0x43, 0x41, 0x46, 0x45 })]          // (letters alone: text)
    [InlineData("1000.l", new byte[] { 0, 0, 0x03, 0xE8 })]
    [InlineData("-1.w", new byte[] { 0xFF, 0xFF })]
    [InlineData("$FF.b", new byte[] { 0xFF })]
    [InlineData("%101.b", new byte[] { 5 })]
    [InlineData("åäö", new byte[] { 0xE5, 0xE4, 0xF6 })]
    public void The_find_box_reads_text_hex_and_numbers_of_a_size(string text, byte[] bytes)
    {
        var (found, error) = DebugPanel.FindPattern(text);
        Assert.Null(error);
        Assert.Equal(bytes, found);
    }

    [Theory]
    [InlineData("", "Type what to find")]
    [InlineData("\"\"", "between the quotes")]
    [InlineData("300.b", "does not fit")]
    [InlineData("☃", "Latin-1")]
    public void A_find_it_cannot_do_says_why(string text, string says)
    {
        var (found, error) = DebugPanel.FindPattern(text);
        Assert.Null(found);
        Assert.Contains(says, error);
    }

    [Fact]
    public void The_machine_finds_bytes_in_its_RAM_and_ROM_from_where_it_is_asked_round_to_the_start()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        "NEEDLE"u8.CopyTo(m.Bus.Ram.AsSpan(0x200000));
        "NEEDLE"u8.CopyTo(m.Bus.Ram.AsSpan(0x300000));
        using var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        using var link = DebugLink.Connect($"127.0.0.1:{((System.Net.IPEndPoint)listener.LocalEndpoint).Port}");
        using var editor = listener.AcceptTcpClient();
        var debugger = new MachineDebugger(m, link);
        var needle = "NEEDLE"u8.ToArray();

        Assert.Equal(0x200000u, debugger.Find(needle, 0x100000));
        Assert.Equal(0x300000u, debugger.Find(needle, 0x200001));           // the next
        Assert.Equal(0x200000u, debugger.Find(needle, 0x300001));           // round to the start again
        Assert.Equal(MemoryMap.RomBase + 8, debugger.Find("N68R"u8.ToArray(), MemoryMap.RomBase));   // the ROM's magic
        Assert.Null(debugger.Find("NOWHERE-AT-ALL"u8.ToArray(), 0));

        // Over the connection, as the editor asks
        var reader = new StreamReader(editor.GetStream());
        var writer = new StreamWriter(editor.GetStream()) { AutoFlush = true, NewLine = "\n" };
        writer.WriteLine(DebugJson.Write(new DebugCommand("find", Address: 0x200001, Data: Convert.ToHexString(needle))));
        Thread.Sleep(50);
        debugger.Poll();
        var found = DebugJson.Read<DebugEvent>(reader.ReadLine()!)!;
        Assert.Equal(("found", (string?)null, 0x300000u), (found.Event, found.Reason, found.Address));
        writer.WriteLine(DebugJson.Write(new DebugCommand("find", Data: Convert.ToHexString("NOWHERE-AT-ALL"u8))));
        Thread.Sleep(50);
        debugger.Poll();
        Assert.Equal("none", DebugJson.Read<DebugEvent>(reader.ReadLine()!)!.Reason);
    }
}
