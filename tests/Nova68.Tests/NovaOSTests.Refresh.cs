using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The folders NovaOS shows read again (novaos/refresh.s): by themselves when what is in them changes, on the
/// computer the drive is on or by a program, and with View → Refresh and Cmd+U.</summary>
public partial class NovaOSTests
{
    private sealed class Folders : IDisposable
    {
        public readonly string Dir;
        public readonly Machine M;

        public Folders(params string[] names)
        {
            Dir = DriveWith(names[0], "x"u8.ToArray());
            foreach (var name in names[1..]) Make(name);
            M = Boot(Dir);
        }

        public void Dispose() { M.Dispose(); if (Directory.Exists(Dir)) Directory.Delete(Dir, true); }
        public string At(string name) => Path.Combine(Dir, name);
        public void Make(string name) { Directory.CreateDirectory(Path.GetDirectoryName(At(name))!); File.WriteAllText(At(name), "x"); }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(2);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(2);
        }

        private uint Front => 0x100000 + (uint)NovaSymbols.Value["wins"]
            + M.Bus.Read8(0x100000 + (uint)NovaSymbols.Value["zorder"] + (uint)NovaWord(M, "zcount") - 1) * (uint)NovaSymbols.Value["W_SIZE"];
        private uint Field(string name) => Front + (uint)NovaSymbols.Value[name];
        public int Windows => NovaWord(M, "zcount");
        public int Scroll { get => (int)M.Bus.Read32(Field("W_SCROLL")); }
        public string[] Names
        {
            get
            {
                var (at, n) = (M.Bus.Read32(Field("W_ENT")), M.Bus.Read16(Field("W_COUNT")));
                return Enumerable.Range(0, n).Select(i =>
                {
                    var from = (int)at + i * 64 + 8;
                    return System.Text.Encoding.UTF8.GetString(M.Bus.Ram, from, Array.IndexOf(M.Bus.Ram, (byte)0, from) - from);
                }).ToArray();
            }
        }
        public uint Size(string name) => M.Bus.Read32(M.Bus.Read32(Field("W_ENT")) + (uint)Array.IndexOf(Names, name) * 64);
        public string? Chosen => (short)M.Bus.Read16(Field("W_SEL")) is var i and >= 0 ? Names[i] : null;
        public string[] Marked => Names.Where((_, i) => (M.Bus.Read8(Field("W_MARK") + (uint)i / 8) >> i % 8 & 1) != 0).ToArray();
    }

    [Fact]
    public void A_folder_shown_is_read_again_when_its_files_change()
    {
        using var f = new Folders("b.txt", "c.txt");
        Assert.Equal(["system/", "b.txt", "c.txt"], f.Names);
        f.Key(0x4F); f.Key(0x4F); f.Key(0x4F);
        Assert.Equal("c.txt", f.Chosen);
        var before = f.M.Screen.AsSpan().ToArray();
        f.Make("a.txt"); f.Frames(40);                          // put there on the computer: shown, what was chosen so still
        Assert.Equal(["system/", "a.txt", "b.txt", "c.txt"], f.Names);
        Assert.Equal("c.txt", f.Chosen);
        Assert.NotEqual(before, f.M.Screen.AsSpan().ToArray());
        File.Delete(f.At("c.txt")); f.Frames(40);
        Assert.Equal(["system/", "a.txt", "b.txt"], f.Names);
        Assert.Null(f.Chosen);
        f.M.Host.DirStampKept = 0;
        File.WriteAllText(f.At("b.txt"), new string('x', 5000)); f.Frames(40);
        Assert.Equal(5000u, f.Size("b.txt"));
    }

    [Fact]
    public void Those_chosen_in_a_folder_are_so_when_it_is_read_again_and_it_is_where_it_was()
    {
        using var f = new Folders(Enumerable.Range(10, 60).Select(i => $"n{i}.txt").ToArray());
        f.Key(0x04, 0xE3);                                      // Cmd+A
        var all = f.Marked;
        Assert.Equal(61, all.Length);
        f.M.Input.MouseMove(200, 150); f.Frames(2); f.M.Input.Wheel(-3); f.Frames(10);
        var scroll = f.Scroll;
        Assert.True(scroll > 0);
        f.Make("a new one.txt"); f.Frames(40);
        Assert.Equal(62, f.Names.Length);
        Assert.Equal(all.Order(), f.Marked.Order());            // (the new one is not)
        Assert.Equal(scroll, f.Scroll);
        File.Delete(f.At("n30.txt")); f.Frames(40);
        Assert.Equal(all.Where(n => n != "n30.txt").Order(), f.Marked.Order());
    }

    [Fact]
    public void A_folder_is_left_alone_while_a_name_is_typed_or_a_menu_is_open_and_closed_when_it_is_gone()
    {
        using var f = new Folders("z.txt", "letters/one.txt");
        f.Key(0x4F); f.Key(0x4F); f.Key(0x4F);
        Assert.Equal("z.txt", f.Chosen);
        f.Key(0x3B); f.Frames(4);                               // F2: its name
        Assert.True(NovaWord(f.M, "edit_win") >= 0);
        f.Make("a.txt"); f.Frames(60);
        Assert.DoesNotContain("a.txt", f.Names);
        f.Key(0x29); f.Frames(40);
        Assert.Contains("a.txt", f.Names);
        f.M.Input.MouseMove(110, 8); f.Frames(3); f.M.Input.MouseButton(0, true); f.Frames(3); f.M.Input.MouseButton(0, false); f.Frames(3);
        Assert.True(NovaWord(f.M, "menu_open") >= 0);
        f.Make("b.txt"); f.Frames(60);
        Assert.DoesNotContain("b.txt", f.Names);
        f.Key(0x29); f.Frames(40);
        Assert.Contains("b.txt", f.Names);

        while (f.Chosen != "letters/") f.Key(0x50);             // into it, and it goes
        f.Key(0x28); f.Frames(30);
        Assert.Equal(["one.txt"], f.Names);
        var windows = f.Windows;
        Directory.Delete(f.At("letters"), true); f.Frames(60);
        Assert.Equal(windows - 1, f.Windows);
    }

    [Fact]
    public void Refresh_reads_the_folders_at_once()
    {
        using var f = new Folders("b.txt");
        f.M.Host.DirStampKept = 1_000_000;
        File.WriteAllText(f.At("b.txt"), "larger now"); f.Frames(60);
        Assert.Equal(1u, f.Size("b.txt"));
        f.Key(0x18, 0xE3); f.Frames(4);                         // Cmd+U
        Assert.Equal(10u, f.Size("b.txt"));
        File.WriteAllText(f.At("b.txt"), "larger once more");
        // View → Refresh: under as Icons, as List | by Name, by Size, by Date Modified, Reverse Order |
        var x = NovaMenuX(f.M, 4) + 20;
        f.M.Input.MouseMove(x, 8); f.Frames(3); f.M.Input.MouseButton(0, true); f.Frames(3); f.M.Input.MouseButton(0, false); f.Frames(6);
        f.M.Input.MouseMove(x, 19 + 3 + 6 * 17 + 2 * 7 + 8); f.Frames(4);
        f.M.Input.MouseButton(0, true); f.Frames(3); f.M.Input.MouseButton(0, false); f.Frames(10);
        Assert.Equal(16u, f.Size("b.txt"));
    }

    private static int NovaMenuX(Machine m, int menu) => (short)m.Bus.Read16(0x100000 + (uint)NovaSymbols.Value["menu_x"] + (uint)menu * 2);
}
