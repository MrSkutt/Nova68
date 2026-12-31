#:project ../src/Nova68.Host/Nova68.Host.csproj
#:project ../src/Nova68.Music/Nova68.Music.csproj
#:project ../src/Nova68.Archives/Nova68.Archives.csproj
#:project ../src/Nova68.Printer/Nova68.Printer.csproj
#:property PublishAot=false
// Drives NovaOS from a script, without a window, and saves pictures of its screen: for looking over how the
// system and its apps look, in any look, and for seeing a change to them.
//   dotnet run tools/shots.cs script.txt [folder for the pictures] [drive]
// The pictures are PNGs in the folder (shots/ if none is given). The drive is HD if none is given, and is never
// written to: every boot runs on a copy of it (NovaOS saves its settings), thrown away after.
//
// The script, a line each (# begins a comment):
//   theme Name                 the look the boots after this have (Light, Dark, Bench Blue …, as in system/themes);
//                              without it, the drive's own
//   boot [system/apps/x.app]   starts the machine, with the app open if one is named; waits two seconds
//   frames n                   lets n frames pass (50 a second)
//   move x y                   the pointer there
//   click x y | dclick x y | rclick x y
//   down x y | up x y          the button pressed there, and let go there
//   rdown x y | rup x y        the right one
//   drag x0 y0 x1 y1
//   key 0x28 [0xE3 ...]        a key by its USB code (0x28 Return, 0x2B Tab, 0x29 Esc), held with those after it
//                              (0xE3 Cmd, 0xE1 Shift, 0xE2 Alt)
//   hold 0xE1 | release 0xE1   a key held while other things are done (the pointer moved, say), and let go
//   type some text
//   pad n [off]                controller n (0 to 3) connected, nothing pressed, or taken away
//   size                       prints the screen's size
//   shot name                  name.png of all the screen
//   shot name x y w h [zoom]   of that part of it, enlarged (twice, if no zoom is given)
//   keep                       remembers the screen as it is (the desktop, before an app is opened)
//   shot name changed [zoom]   of the part that is not as the screen kept (an app's window, opened since:
//                              boot, keep, then boot with the app), enlarged
//   fetch Printouts            a file of the drive's copy, or a folder's files, into the pictures' folder
//                              (a printout, a file an app saved: the copy is thrown away after)
//
//   boot system/apps/write.app
//   type Hello there
//   shot write
//   click 101 8
//   shot write-file-menu 0 0 400 300 3
using System.Diagnostics;
using Nova68.Core;
using Nova68.Host;

if (args.Length < 1 || !File.Exists(args[0]))
{
    Console.Error.WriteLine("dotnet run tools/shots.cs script.txt [folder for the pictures] [drive]");
    return 1;
}
var outDir = args.Length > 1 ? args[1] : "shots";
var baseDrive = args.Length > 2 ? args[2] : "HD";
if (!File.Exists(Path.Combine(baseDrive, "system", "novaos.n68")))
{
    Console.Error.WriteLine($"{baseDrive}: no drive with NovaOS (run from the repository's folder, or name the drive)");
    return 1;
}
Directory.CreateDirectory(outDir);
Machine? m = null; string? drive = null; string? theme = null; uint[]? kept = null;
void Frames(int n) { for (var i = 0; i < n; i++) m!.RunFrame(); }
void Mouse(int x, int y, bool? down = null, int button = 0) { m!.Input.MouseMove(x, y); if (down is { } d) m.Input.MouseButton(button, d); Frames(3); }
void End() { m?.Dispose(); m = null; if (drive != null) Directory.Delete(drive, true); drive = null; }

foreach (var raw in File.ReadAllLines(args[0]))
{
    var line = raw.Trim();
    if (line.Length == 0 || line[0] == '#') continue;
    var p = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
    int N(int i) => p[i].StartsWith("0x") ? Convert.ToInt32(p[i][2..], 16) : int.Parse(p[i]);
    if (m == null && p[0] is not ("theme" or "boot"))
    {
        Console.Error.WriteLine($"{line}: before the first boot");
        return 1;
    }
    switch (p[0])
    {
        case "theme": theme = string.Join(" ", p[1..]); break;
        case "boot":
            End();
            drive = Path.Combine(Path.GetTempPath(), $"nova68-shots-{Guid.NewGuid():N}");
            Process.Start("cp", [OperatingSystem.IsMacOS() ? "-Rc" : "-R", baseDrive, drive])!.WaitForExit();   // (a clone where the disk can: no room taken)
            if (theme != null && !File.Exists(Path.Combine(drive, "system", "novaos.cfg")))
                Console.Error.WriteLine("theme: the drive has no system/novaos.cfg (NovaOS writes it when a look is first chosen)");
            else if (theme != null)
            {
                var cfg = Path.Combine(drive, "system", "novaos.cfg");
                var b = File.ReadAllBytes(cfg);
                Array.Clear(b, 0x14, 24);
                System.Text.Encoding.ASCII.GetBytes(theme).CopyTo(b, 0x14);
                // the desktop in the look's own colours if it brings such (6), else in what there was …
                var lines = File.ReadAllLines(Path.Combine(drive, "system", "themes", theme + ".theme"));
                if (lines.Any(l => l.TrimStart().StartsWith("desktop"))) b[7] = 6;
                else if (b[7] == 6) b[7] = b[6];
                // … and its accent (one of its own is in the grey's place)
                string[] accents = ["blue", "purple", "pink", "red", "orange", "yellow", "green", "grey"];
                var accent = lines.Select(l => l.Split(' ', StringSplitOptions.RemoveEmptyEntries)).FirstOrDefault(w => w.Length > 1 && w[0] == "accent")?[1];
                if (accent != null) b[9] = (byte)(accent[0] == '#' ? 7 : Math.Max(0, Array.IndexOf(accents, accent)));
                File.WriteAllBytes(cfg, b);
            }
            m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(drive);
            m.Host.SongReader = (path, tune) => Nova68.Music.SongFiles.ToN68s(path, tune);
            m.Host.SoundReader = (path, tune) => Nova68.Music.SoundFiles.Open(path, tune);
            m.Host.SongInfoReader = Nova68.Music.SongFiles.Info;
            m.Host.Tracks = new Nova68.Music.TrackFiles();
            m.Host.Archives = new Nova68.Archives.Archives();
            m.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
            m.Host.BootPath = p.Length > 1 ? p[1] : null;
            m.Reset();
            Frames(120);
            break;
        case "frames": Frames(N(1)); break;
        case "move": Mouse(N(1), N(2)); Frames(10); break;
        case "click": Mouse(N(1), N(2)); Frames(20); Mouse(N(1), N(2), true); Mouse(N(1), N(2), false); Frames(8); break;
        case "dclick": Mouse(N(1), N(2)); Frames(20); Mouse(N(1), N(2), true); Mouse(N(1), N(2), false); Mouse(N(1), N(2), true); Mouse(N(1), N(2), false); Frames(30); break;
        case "rclick": Mouse(N(1), N(2)); Frames(20); Mouse(N(1), N(2), true, 1); Mouse(N(1), N(2), false, 1); Frames(8); break;
        case "down": Mouse(N(1), N(2)); Frames(20); Mouse(N(1), N(2), true); Frames(8); break;
        case "up": Mouse(N(1), N(2)); Mouse(N(1), N(2), false); Frames(8); break;
        case "rdown": Mouse(N(1), N(2)); Frames(20); Mouse(N(1), N(2), true, 1); Frames(8); break;
        case "rup": Mouse(N(1), N(2)); Mouse(N(1), N(2), false, 1); Frames(8); break;
        case "drag":
            Mouse(N(1), N(2)); Frames(20); Mouse(N(1), N(2), true);
            Mouse((N(1) + N(3)) / 2, (N(2) + N(4)) / 2); Mouse(N(3), N(4)); Mouse(N(3), N(4), false); Frames(8);
            break;
        case "key":
            for (var i = 2; i < p.Length; i++) { m!.Input.KeyDown(N(i)); Frames(1); }
            m!.Input.KeyDown(N(1)); Frames(2); m.Input.KeyUp(N(1)); Frames(2);
            for (var i = 2; i < p.Length; i++) { m.Input.KeyUp(N(i)); Frames(1); }
            Frames(6);
            break;
        case "hold": m!.Input.KeyDown(N(1)); Frames(3); break;
        case "release": m!.Input.KeyUp(N(1)); Frames(3); break;
        case "type":
            var text = line[5..];
            for (var i = 0; i < text.Length; i += 7) { m!.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); }
            break;
        case "pad": m!.Input.SetPad(N(1), p.Length < 3 || p[2] != "off"); Frames(10); break;
        case "keep": kept = m!.Screen.ToArray().Select(px => 0xFF00_0000 | (px & 0xFF_FFFF)).ToArray(); break;
        case "size": Console.WriteLine($"{m!.Video.ScreenWidth} x {m.Video.ScreenHeight}"); break;
        case "shot":
            int w = m!.Video.ScreenWidth, h = m.Video.ScreenHeight;
            var pixels = m.Screen.ToArray().Select(px => 0xFF00_0000 | (px & 0xFF_FFFF)).ToArray();
            int zoom = 1;
            if (p.Length >= 3 && p[2] == "changed")
            {
                if (kept == null || kept.Length != pixels.Length) { Console.Error.WriteLine($"{line}: no screen of this size kept"); return 1; }
                int x0 = w, y0 = h, x1 = -1, y1 = -1;       // (under the menu bar: its clock changes by itself)
                for (var y = 20; y < h; y++)
                    for (var x = 0; x < w; x++)
                        if (pixels[y * w + x] != kept[y * w + x]) { x0 = Math.Min(x0, x); x1 = Math.Max(x1, x); y0 = Math.Min(y0, y); y1 = Math.Max(y1, y); }
                if (x1 < 0) { Console.Error.WriteLine($"{line}: nothing changed"); break; }
                x0 = Math.Max(0, x0 - 4); y0 = Math.Max(0, y0 - 4); x1 = Math.Min(w - 1, x1 + 4); y1 = Math.Min(h - 1, y1 + 4);
                p = [p[0], p[1], $"{x0}", $"{y0}", $"{x1 - x0 + 1}", $"{y1 - y0 + 1}", p.Length > 3 ? p[3] : "2"];
            }
            if (p.Length >= 6)
            {
                int cx = N(2), cy = N(3), cw = Math.Min(N(4), w - N(2)), ch = Math.Min(N(5), h - N(3));
                var c = new uint[cw * ch];
                for (var y = 0; y < ch; y++) Array.Copy(pixels, (cy + y) * w + cx, c, y * cw, cw);
                pixels = c; w = cw; h = ch; zoom = p.Length > 6 ? N(6) : 2;
            }
            using (var composer = new PictureComposer())
                File.WriteAllBytes(Path.Combine(outDir, p[1] + ".png"), PictureComposer.Png(composer.Compose(pixels, w, h, null, null, w * zoom, h * zoom)));
            break;
        case "fetch":
            var from = Path.Combine(drive!, line[5..].Trim().TrimStart('/'));
            if (Directory.Exists(from)) foreach (var f in Directory.GetFiles(from)) File.Copy(f, Path.Combine(outDir, Path.GetFileName(f)), true);
            else if (File.Exists(from)) File.Copy(from, Path.Combine(outDir, Path.GetFileName(from)), true);
            else Console.Error.WriteLine($"{line}: not on the drive");
            break;
        default: Console.WriteLine("? " + line); break;
    }
}
End();
return 0;
