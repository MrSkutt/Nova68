using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public sealed class ProgramLoadingTests : IDisposable
{
    private const uint Base = 0x0010_0000;
    private readonly string _dir = Directory.CreateTempSubdirectory("nova68-").FullName;

    public void Dispose() => Directory.Delete(_dir, recursive: true);

    /// <summary>Builds an .n68 program (TOS PRG layout) with relocation.</summary>
    private static byte[] BuildProgram(ushort[] text, byte[] data, uint bss, params uint[] relocations)
    {
        var textBytes = text.SelectMany(w => new[] { (byte)(w >> 8), (byte)w }).ToArray();
        if (data.Length % 2 != 0) data = [.. data, 0];

        var file = new List<byte>();
        void Long(uint v) => file.AddRange([(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v]);
        file.AddRange([0x60, 0x1A]);
        Long((uint)textBytes.Length);
        Long((uint)data.Length);
        Long(bss);
        Long(0); // symboler
        Long(0);
        Long(0);
        file.AddRange([0, 0]); // there is relocation
        file.AddRange(textBytes);
        file.AddRange(data);

        if (relocations.Length == 0)
            Long(0);
        else
        {
            Long(relocations[0]);
            for (var i = 1; i < relocations.Length; i++)
            {
                var step = relocations[i] - relocations[i - 1];
                for (; step > 254; step -= 254) file.Add(1);
                file.Add((byte)step);
            }
            file.Add(0);
        }
        return [.. file];
    }

    private Machine Boot(string? bootPath, int frames = 5, Action<Machine>? beforeReset = null)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(_dir);
        m.Host.BootPath = bootPath;
        beforeReset?.Invoke(m);
        m.Reset();
        for (var i = 0; i < frames; i++)
            m.RunFrame();
        return m;
    }

    [Fact]
    public void Program_is_loaded_relocated_and_started()
    {
        var message = Encoding.UTF8.GetBytes("Hello from the program!\0");
        ushort[] code =
        [
            0x2C08,                 // move.l  a0,d6
            0x2E09,                 // move.l  a1,d7
            0x280F,                 // move.l  sp,d4
            0x41F9, 0x0000, 26,     // lea     msg,a0       (relokeras, offset 8)
            0x7002, 0x4E41,         // Print
            0x43F9, 0x0000, 0x0000, // lea     buf,a1       (relokeras, offset 18)
            0x2A11,                 // move.l  (a1),d5
            0x60FE,                 // bra.s   *
        ];
        var dataLength = (uint)(message.Length + 1) & ~1u;
        var bssStart = 26 + dataLength;
        code[10] = (ushort)bssStart;
        File.WriteAllBytes(Path.Combine(_dir, "prog.n68"), BuildProgram(code, message, 16, 8, 18));

        // Junk where the BSS goes, so that we see the ROM clear it.
        using var m = Boot("prog.n68", beforeReset: m => m.Bus.Write32(Base + bssStart, 0xDEAD_BEEF));

        Assert.Equal(Base, m.Cpu[CpuRegister.D6]);
        Assert.Equal(Base + bssStart + 16, m.Cpu[CpuRegister.D7]);
        Assert.Equal(0x0800_0000u - 4, m.Cpu[CpuRegister.D4]); // the return address to the ROM
        Assert.Equal(0u, m.Cpu[CpuRegister.D5]);
        Assert.Equal(Base + 26, m.Bus.Read32(Base + 8));
        Assert.Equal("  Hello from the program!", TextScreen.Read(m)[7]);
    }

    [Fact]
    public void Returning_from_program_reports_exit_code()
    {
        File.WriteAllBytes(Path.Combine(_dir, "rts.n68"), BuildProgram([0x702A, 0x4E75], [], 0)); // moveq #42,d0; rts
        using var m = Boot("rts.n68");

        // The ROM goes back to its program list, which tells how the program ended
        Assert.Contains(TextScreen.Read(m), l => l.Trim() == "The program ended (code 42)");
        Assert.Equal(1u, m.Video.Read(Video.Mode, 2));
    }

    [Fact]
    public void Exit_function_returns_to_rom()
    {
        // The program changes the graphics mode and the vblank vector before ending with Exit;
        // the ROM should restore both.
        ushort[] code =
        [
            0x33FC, 0x0003, 0xFF01, 0x0000, // move.w  #3,$ff010000
            0x42B8, 0x0078,                 // clr.l   $78.w
            0x7207, 0x7010, 0x4E41,         // Exit 7
            0x60FE,
        ];
        File.WriteAllBytes(Path.Combine(_dir, "exit.n68"), BuildProgram(code, [], 0));
        using var m = Boot("exit.n68", frames: 8);

        Assert.Contains(TextScreen.Read(m), l => l.Trim() == "The program ended (code 7)");
        Assert.Equal(1u, m.Video.Read(Video.Mode, 2));
        Assert.Equal(MemoryMap.RomBase, m.Bus.Read32(0x78) & 0xFFF0_0000);
        Assert.True(m.System.Frame > 0 && m.Bus.Read32(0x400) > 3); // vblank is still running
    }

    [Theory]
    [InlineData("missing.n68", null, "file not found")]
    [InlineData("text.n68", "not a program", "not a Nova 68 program")]
    [InlineData("../outside.n68", null, "access denied")]
    public void Load_errors_are_shown(string path, string? content, string error)
    {
        if (content is not null)
            File.WriteAllText(Path.Combine(_dir, path), content);
        using var m = Boot(path);

        Assert.Contains(TextScreen.Read(m), l => l == $"  Could not start {path}: {error}");
    }

    [Fact]
    public void Without_boot_program_rom_lists_the_drive()
    {
        using var m = Boot(null);
        Assert.Equal("  The drive: /", TextScreen.Read(m)[6]);
    }

    [Fact]
    public void Without_a_drive_rom_stays_idle()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        Assert.Equal("  Ready.", TextScreen.Read(m)[6]);
    }
}

public sealed class HostInterfaceTests : IDisposable
{
    private readonly string _dir = Directory.CreateTempSubdirectory("nova68-").FullName;
    private readonly byte[] _ram = new byte[0x10000];
    private readonly HostInterface _host;

    public HostInterfaceTests()
    {
        _host = new HostInterface(_ram);
        _host.Mount(_dir);
    }

    public void Dispose()
    {
        _host.Dispose();
        Directory.Delete(_dir, recursive: true);
    }

    private int Call(uint command, uint a0 = 0, uint a1 = 0, uint a2 = 0)
    {
        _host.Write(HostInterface.Arg0, a0, 4);
        _host.Write(HostInterface.Arg1, a1, 4);
        _host.Write(HostInterface.Arg2, a2, 4);
        _host.Write(HostInterface.Command, command, 4);
        return (int)_host.Read(HostInterface.Result, 4);
    }

    private uint Str(uint address, string s)
    {
        var bytes = Encoding.UTF8.GetBytes(s + "\0");
        bytes.CopyTo(_ram, (int)address);
        return address;
    }

    [Fact]
    public void Write_then_read_back_with_seek()
    {
        var path = Str(0x100, "subfolder/../räksmörgås.txt");
        Encoding.ASCII.GetBytes("Nova 68").CopyTo(_ram, 0x200);

        var h = Call(HostInterface.CmdOpen, path, HostInterface.ModeWrite);
        Assert.InRange(h, 1, HostInterface.MaxFiles);
        Assert.Equal(7, Call(HostInterface.CmdWrite, (uint)h, 0x200, 7));
        Assert.Equal(0, Call(HostInterface.CmdClose, (uint)h));
        Assert.Equal("Nova 68", File.ReadAllText(Path.Combine(_dir, "räksmörgås.txt")));

        h = Call(HostInterface.CmdOpen, path, HostInterface.ModeRead);
        Assert.Equal(5, Call(HostInterface.CmdSeek, (uint)h, 5, 0));
        Assert.Equal(2, Call(HostInterface.CmdRead, (uint)h, 0x300, 100));
        Assert.Equal("68"u8.ToArray(), _ram[0x300..0x302]);
        Assert.Equal(0, Call(HostInterface.CmdRead, (uint)h, 0x300, 100)); // filslut
        Assert.Equal(HostInterface.ErrAccess, Call(HostInterface.CmdWrite, (uint)h, 0x200, 1));
        Call(HostInterface.CmdClose, (uint)h);
        Assert.Equal(HostInterface.ErrBadHandle, Call(HostInterface.CmdClose, (uint)h));
    }

    [Theory]
    [InlineData("../hemlig.txt")]
    [InlineData("a/../../hemlig.txt")]
    [InlineData("C:\\hemlig.txt")]
    [InlineData("")]
    public void Paths_cannot_leave_the_mounted_folder(string path)
    {
        Assert.Equal(HostInterface.ErrAccess, Call(HostInterface.CmdOpen, Str(0x100, path), HostInterface.ModeWrite));
    }

    [Fact]
    public void Leading_slash_means_the_drive_root()
    {
        File.WriteAllText(Path.Combine(_dir, "a.txt"), "x");
        Assert.True(Call(HostInterface.CmdOpen, Str(0x100, "/a.txt"), HostInterface.ModeRead) > 0);
    }

    [Fact]
    public void Errors_for_missing_file_and_bad_buffer()
    {
        Assert.Equal(HostInterface.ErrNotFound, Call(HostInterface.CmdOpen, Str(0x100, "missing/file.txt"), HostInterface.ModeRead));

        File.WriteAllText(Path.Combine(_dir, "a.txt"), "x");
        var h = (uint)Call(HostInterface.CmdOpen, Str(0x100, "a.txt"), HostInterface.ModeRead);
        Assert.Equal(HostInterface.ErrBadArgument, Call(HostInterface.CmdRead, h, 0xFFF0, 0x100)); // outside RAM
        Assert.Equal(HostInterface.ErrBadCommand, Call(99));
    }

    [Fact]
    public void What_changes_the_drive_is_counted_and_reading_is_not()
    {
        File.WriteAllText(Path.Combine(_dir, "a.txt"), "x");
        var h = (uint)Call(HostInterface.CmdOpen, Str(0x100, "a.txt"), HostInterface.ModeRead);
        Call(HostInterface.CmdRead, h, 0x200, 1);
        Call(HostInterface.CmdClose, h);
        Assert.Equal(0, _host.Changes);

        h = (uint)Call(HostInterface.CmdOpen, Str(0x100, "b.txt"), HostInterface.ModeWrite);
        var opened = _host.Changes;
        Assert.True(opened > 0);
        Call(HostInterface.CmdClose, h);                        // closed: what was written is in the file
        Assert.True(_host.Changes > opened);

        var closed = _host.Changes;
        Call(HostInterface.CmdMakeDir, Str(0x100, "folder"));
        Assert.True(_host.Changes > closed);
    }

    [Fact]
    public void A_file_still_open_is_flushed_and_closing_it_at_a_reset_is_a_change()
    {
        var h = (uint)Call(HostInterface.CmdOpen, Str(0x100, "save.dat"), HostInterface.ModeWrite);
        Encoding.ASCII.GetBytes("level 7").CopyTo(_ram, 0x200);
        Call(HostInterface.CmdWrite, h, 0x200, 7);
        _host.Flush();                                          // as the web page does before it keeps the drive
        using (var shared = new FileStream(Path.Combine(_dir, "save.dat"), FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
        using (var reader = new StreamReader(shared))                   // (it is still open for writing: Windows asks for sharing)
            Assert.Equal("level 7", reader.ReadToEnd());

        var before = _host.Changes;
        _host.Reset();                                          // the files closed: what was written is in them
        Assert.True(_host.Changes > before);

        before = _host.Changes;
        _host.Reset();                                          // nothing open: nothing changed
        Assert.Equal(before, _host.Changes);
    }

    [Fact]
    public void A_rename_of_only_the_case_onto_another_file_of_that_name_is_refused()
    {
        File.WriteAllText(Path.Combine(_dir, "Readme"), "one");
        File.WriteAllText(Path.Combine(_dir, "readme"), "two");
        var caseCounts = Directory.GetFiles(_dir).Length == 2;  // (on a Mac or Windows they are the same file)

        var result = Call(HostInterface.CmdRename, Str(0x100, "Readme"), Str(0x200, "readme"));
        if (caseCounts)
        {
            Assert.Equal(HostInterface.ErrExists, result);
            Assert.Equal(["Readme", "readme"], Directory.GetFiles(_dir).Select(Path.GetFileName).Order(StringComparer.Ordinal));
        }
        else
        {
            Assert.Equal(0, result);                            // the one file, its name's case changed
            Assert.Equal(["readme"], Directory.GetFiles(_dir).Select(Path.GetFileName));
        }
    }

    [Fact]
    public void Boot_path_and_unmounted_drive()
    {
        _host.BootPath = "spel/start.n68";
        Assert.Equal(14, Call(HostInterface.CmdBootPath, 0x100, 64));
        Assert.Equal("spel/start.n68\0"u8.ToArray(), _ram[0x100..0x10F]);

        _host.Mount(null);
        Assert.Equal(HostInterface.ErrNoDrive, Call(HostInterface.CmdOpen, Str(0x100, "a.txt"), 0));
    }
}
