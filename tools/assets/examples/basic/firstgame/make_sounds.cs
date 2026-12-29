#:project ../../../../../src/Nova68.Editor/Nova68.Editor.csproj
#:property PublishAot=false
// Makes the sound bank and the song of the manual's chapter Make It Your Own (docs/manual/13-make-it-your-own.md) in
// HD/examples/basic/firstgame, with what the chapter has its reader use: the sound effect workshop's kinds, and in the
// tracker the drum groove Game, the 303 line Sunrise and a tune over them.
//   dotnet run tools/assets/examples/basic/firstgame/make_sounds.cs
using Nova68.Editor.Music;
using Nova68.Music;
using TrackerSong = Nova68.Editor.Music.TrackerSong;
using TrackerPattern = Nova68.Editor.Music.TrackerPattern;
using TrackerCell = Nova68.Editor.Music.TrackerCell;
using TrackerInstrument = Nova68.Editor.Music.TrackerInstrument;

var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", "..", "..", "..", "..", ".."));
if (!File.Exists(Path.Combine(root, "README.md"))) root = Directory.GetCurrentDirectory();
var folder = Path.Combine(root, "HD", "examples", "basic", "firstgame");

// ── The sound bank: five effects, each a kind of the workshop's ──────────────────
var bank = new TrackerSong { Title = "Sound effects", Speed = 6, Tempo = 125, Channels = 4 };
if (bank.Patterns.Count == 0) bank.Patterns.Add(new TrackerPattern());
void Effect(string name, SoundEffect e) { e.Clamp(); bank.Instruments.Add(e.ToInstrument(name)); }
Effect("Catch", new SoundEffect { Wave = "Pulse", PulseWidth = 30, Pitch = 16, Jump = 7, JumpAfter = 60, Length = 240, Release = 60, Volume = 0.42 });
Effect("Crash", new SoundEffect { Wave = "Noise", Pitch = -4, Slide = -0.15, Length = 900, Release = 200, Cutoff = 1400, Sweep = 5000, Resonance = 15, Volume = 0.65 });
Effect("Level", new SoundEffect { Wave = "Pulse", PulseWidth = 40, Pitch = 0, Slide = 0.55, Repeat = 120, Length = 600, Release = 80, Volume = 0.4 });
Effect("Start", new SoundEffect { Wave = "Triangle", Pitch = 12, Jump = 12, JumpAfter = 80, Length = 220, Release = 60, Volume = 0.5 });
Effect("Shot", new SoundEffect { Wave = "Sawtooth", Pitch = 24, Slide = -1.4, Curve = 0.03, Length = 140, Release = 20, Cutoff = 7000, Volume = 0.3 });
bank.Save(Path.Combine(folder, "mysounds.amostrk"));

// ── The song ─────────────────────────────────────────────────────────────────────
TrackerInstrument Library(string category, string name) => InstrumentLibrary.Load(Path.Combine(InstrumentLibrary.Folder, category, name + InstrumentLibrary.Extension));
var kit = Library("Kits", "Chip");
var bass = Library("Bass", "303 Style Saw");
var lead = Library("Lead", "Chip Lead");
bass.Volume *= 0.85;
lead.Volume *= 0.55;
const int Rows = 64, Drums = 0, Bass = 4, Tune = 5;
var song = new TrackerSong { Title = "My Song", Speed = 6, Tempo = 140, Channels = 6 };
song.Instruments.Clear();
song.Instruments.AddRange([kit, bass, lead]);
song.Patterns.Clear();
var groove = DrumPattern.Of(DrumGrooves.All.First(g => g.Name == "Game"));
var sunrise = NamedLine.All.First(l => l.Name == "Sunrise");

TrackerPattern Pattern(bool fill, Func<int, int> up, params (int Row, int Note)[] tune)
{
    var p = new TrackerPattern(Rows);
    foreach (var hit in DrumGrooves.Write(groove, Rows, [.. kit.Kit!.Select(s => s.Short)], 20, fill, 0, 68))
        p[hit.Row, Drums + hit.Lane] = new TrackerCell(Kits.FirstNote + hit.Pad, 1, '\0', 0, hit.Volume * 2 / 5);      // (softer than the tracker writes them: the game's own sounds are to be heard over it)
    var line = new AcidLine(1) { Root = sunrise.Root, Scale = sunrise.ScaleNumber };
    line.Restore(sunrise.Steps);
    for (var r = 0; r < Rows; r++)
    {
        var (note, effects) = line.Cell(r);
        var cell = note is { } n ? new TrackerCell(n + up(r), 2, '\0', 0) : TrackerCell.Empty;
        if (effects.Length > 0) cell = cell.WithEffect(effects[0], 0);
        if (effects.Length > 1) cell = cell.WithEffect2(effects[1], 0);
        p[r, Bass] = cell;
    }
    foreach (var (row, note) in tune) p[row, Tune] = note < 0 ? new TrackerCell(TrackerCell.NoteOff, 0, '\0', 0) : new TrackerCell(note, 3, '\0', 0);
    return p;
}
const int C = 60, D = 62, E = 64, F = 65, G = 67, A = 69, B = 71, C5 = 72, D5 = 74, E5 = 76, Off = -1;
song.Patterns.Add(Pattern(true, _ => 0));
song.Patterns.Add(Pattern(false, _ => 0, (0, E), (4, G), (6, A), (8, G), (12, E), (16, D), (20, E), (22, G), (24, E), (28, C),
    (32, E), (36, G), (38, A), (40, C5), (44, A), (48, G), (52, E), (54, D), (56, C), (62, Off)));
song.Patterns.Add(Pattern(true, r => r < 32 ? 5 : 7, (0, A), (4, C5), (6, D5), (8, C5), (12, A), (16, G), (20, A), (22, C5), (24, A), (28, F),
    (32, B), (36, D5), (38, E5), (40, D5), (44, B), (48, A), (50, B), (52, D5), (56, G), (62, Off)));
song.Order.Clear();
song.Order.AddRange([0, 1, 1, 2, 1, 2]);
var path = Path.Combine(folder, "mysong.amostrk");
song.Save(path);
File.WriteAllBytes(Path.ChangeExtension(path, ".n68s"), SongWriter.Write(Nova68.Music.TrackerSong.FromJson(song.ToJson()), _ => null));
foreach (var f in new[] { "mysounds.amostrk", "mysong.amostrk", "mysong.n68s" }) Console.WriteLine($"{f}: {new FileInfo(Path.Combine(folder, f)).Length} bytes");
return 0;
