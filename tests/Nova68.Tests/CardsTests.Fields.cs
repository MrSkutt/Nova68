using System.Text;

namespace Nova68.Tests;

/// <summary>Cards' other kinds of field (HD/system/apps/cards_field.i, cards_note.i, cards_photo.i): several lines, typed,
/// pasted, scrolled and undone, kept in the CSV with their line ends; and a picture on the card, a PNG, an .n68i or a
/// drawing, by its file's name.</summary>
public partial class CardsTests
{
    private const int KeyC = 0x06, KeyI = 0x0C, KeyV = 0x19, KeyX = 0x1B, KeyZ = 0x1D, Home = 0x4A, End = 0x4D, Left = 0x50, Right = 0x4F, Delete = 0x4C;
    private static readonly (int X, int Y) MenuLine = (BarField, 86), MenuLines = (BarField, 103), MenuPhoto = (BarField, 127),
        MenuCards = (BarCards, 137), MenuPaste = (BarField, 144), MenuNoPhoto = (BarField, 161);
    private const string Header = "Name,Address,Postcode,City,Phone,Email,Notes\n";

    private static void Open(Session s, string name) { s.Key(KeyO, Cmd); s.Frames(12); s.Type(name); s.Key(Return); s.Frames(60); }
    private static void Tabs(Session s, int n) { for (var i = 0; i < n; i++) s.Key(Tab); }
    private static string Saved(Session s, string dir, string name) { s.Key(KeyS, Cmd); s.Frames(30); return File.ReadAllText(Path.Combine(dir, name)); }
    private static void Click(Session s, int x, int y)
    {
        s.M.Input.MouseMove(x, y); s.Frames(20); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(8);
    }

    [Fact]
    public void Notes_have_several_lines_typed_gone_between_undone_and_saved_as_they_are()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Key(KeyN, Cmd); s.Type("Anna"); Tabs(s, 6);
            s.Type("First"); s.Key(Return); s.Type("Andra räkan"); s.Key(Return); s.Key(Return); s.Type("End");
            s.Key(Up); s.Key(Up);                                               // the empty line, then the second
            s.Key(Home); s.Type("> "); s.Key(End); s.Type("!");
            s.Key(Down); s.Key(Down); s.Key(Left); s.Key(Backspace);            // "End" without its n
            s.Key(Home); s.Key(Delete); s.Type("e");
            s.Key(Esc);
            s.SaveAs("notes");
            Assert.Equal(Header + "Anna,,,,,,\"First\n> Andra räkan!\n\ned\"\n", File.ReadAllText(Path.Combine(dir, "notes.cards")));
            s.Key(KeyZ, Cmd);                                                   // E deleted and e typed, one step
            Assert.EndsWith("\n\nEd\"\n", Saved(s, dir, "notes.cards"));
            s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
            Assert.EndsWith("\"First\n> Andra räkan\n\nEnd\"\n", Saved(s, dir, "notes.cards"));
            s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
            Assert.EndsWith("Anna,,,,,,\n", Saved(s, dir, "notes.cards"));      // (all that was typed first)
            for (var i = 0; i < 5; i++) s.Key(KeyZ, Cmd, Shift);
            Assert.EndsWith("\"First\n> Andra räkan!\n\ned\"\n", Saved(s, dir, "notes.cards"));
            // read again, and gone on with at its end; Tab goes to the first field
            Click(s, 440, 256); s.Key(End, Cmd); s.Key(Tab, Shift); s.Key(Tab); s.Type("."); s.Key(Tab); s.Type(" Ek"); s.Key(Esc);
            Assert.EndsWith("Anna Ek,,,,,,\"First\n> Andra räkan!\n\ned.\"\n", Saved(s, dir, "notes.cards"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Lines_are_pasted_copied_and_cut_and_a_note_is_no_longer_than_its_room()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Card("Anna"); s.Key(Return); Tabs(s, 6);
            s.M.Host.Clipboard = "Ägg\tsmör\r\nMjölk"u8.ToArray(); s.Key(KeyV, Cmd); s.Key(Left, Cmd); s.Type("* ");
            s.Key(KeyC, Cmd);
            Assert.Equal("Ägg smör\n* Mjölk", Encoding.UTF8.GetString(s.M.Host.Clipboard));
            s.Key(KeyX, Cmd); s.Key(KeyV, Cmd); s.Key(KeyV, Cmd);
            s.SaveAs("paste");
            Assert.Equal(Header + "Anna,,,,,,\"Ägg smör\n* MjölkÄgg smör\n* Mjölk\"\n", File.ReadAllText(Path.Combine(dir, "paste.cards")));
            s.M.Host.Clipboard = Encoding.UTF8.GetBytes(new string('å', 3000)); // (6,000 bytes: as many whole letters as there is room for)
            s.Key(KeyX, Cmd); s.M.Host.Clipboard = Encoding.UTF8.GetBytes(new string('å', 3000)); s.Key(KeyV, Cmd);
            s.Type("x"); s.Type("y");
            Assert.Equal(Header + "Anna,,,,,," + new string('å', 2047) + "x\n", Saved(s, dir, "paste.cards"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_field_is_made_one_of_several_lines_and_back_and_its_name_in_the_file_says_so()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Card("Anna", "Storgatan 1"); s.Card("Åsa", "Byvägen 2");
            s.Key(Return); s.Menu(MenuLines);                                   // the first field: the list shows it, so no
            s.Key(Tab); s.Menu(MenuLines); s.Type(""); s.Key(End); s.Key(Return); s.Type("222 22 Lund");
            s.SaveAs("kinds");
            Assert.Equal(Header.Replace("Address", "Address (lines)") + "Anna,Storgatan 1,,,,,\nÅsa,\"Byvägen 2\n222 22 Lund\",,,,,\n",
                File.ReadAllText(Path.Combine(dir, "kinds.cards")));
            s.Menu(MenuLine);                                                   // two lines there: it cannot
            Assert.Contains("Address (lines)", Saved(s, dir, "kinds.cards"));
            for (var i = 0; i < 12; i++) s.Key(Backspace);
            s.Menu(MenuLine); Tabs(s, 5); s.Menu(MenuLine);
            Assert.Equal(Header.Replace("Notes", "Notes (line)") + "Anna,Storgatan 1,,,,,\nÅsa,Byvägen 2,,,,,\n", Saved(s, dir, "kinds.cards"));
            s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
            Assert.StartsWith(Header.Replace("Address", "Address (lines)"), Saved(s, dir, "kinds.cards"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_CSV_s_long_texts_and_lines_are_read_whole_and_its_field_has_several_lines_from_then_on()
    {
        var dir = Drive();
        var longer = string.Join(" ", Enumerable.Range(1, 60).Select(i => "word" + i));
        File.WriteAllText(Path.Combine(dir, "list.csv"),
            "Thing;How;Where\r\n\"A\r\nB\";short;Lund\r\nC;\"one\r\ntwo \"\"2\"\"\";Umeå\r\nD;\"" + longer + "\";\r\n");
        try
        {
            using var s = new Session(dir);
            Open(s, "list"); s.SaveAs("list.cards");
            Assert.Equal($"Thing,How (lines),Where\nA B,short,Lund\nC,\"one\ntwo \"\"2\"\"\",Umeå\nD,{longer},\n",
                File.ReadAllText(Path.Combine(dir, "list.cards")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Long_notes_are_put_together_again_when_their_room_is_full()
    {
        var dir = Drive();
        static string Note(int i, char c) => $"{i}\n" + new string(c, 3990);
        File.WriteAllText(Path.Combine(dir, "big.cards"), "Name,Notes\n" + string.Concat(Enumerable.Range(0, 235).Select(i => $"{i:000},\"{Note(i, 'a')}\"\n")));
        try
        {
            using var s = new Session(dir);
            Open(s, "big");
            for (var i = 0; i < 36; i++)                                        // (each needs more than there is, and leaves its old room)
            {
                s.Key(Return); s.Key(Tab); s.Key(KeyX, Cmd);
                s.M.Host.Clipboard = Encoding.UTF8.GetBytes(Note(i, 'b')); s.Key(KeyV, Cmd); s.Key(Esc); s.Key(Down);
            }
            Assert.Equal("Name,Notes\n" + string.Concat(Enumerable.Range(0, 235).Select(i => $"{i:000},\"{Note(i, i < 36 ? 'b' : 'a')}\"\n")),
                Saved(s, dir, "big.cards"));
            s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
            Assert.Equal("Name,Notes\n" + string.Concat(Enumerable.Range(0, 235).Select(i => $"{i:000},\"{Note(i, i < 33 ? 'b' : 'a')}\"\n")),
                Saved(s, dir, "big.cards"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_picture_is_put_on_the_card_seen_there_and_known_by_its_name_beside_the_file()
    {
        var dir = Drive();
        Directory.CreateDirectory(Path.Combine(dir, "pics", "more"));
        File.WriteAllBytes(Path.Combine(dir, "pics", "red.png"), BasicTests.MakePng(200, 100, Enumerable.Repeat(0xFFFF0000u, 20000).ToArray()));
        File.WriteAllBytes(Path.Combine(dir, "pics", "more", "blue.png"), BasicTests.MakePng(20, 20, Enumerable.Repeat(0xFF0000FFu, 400).ToArray()));
        File.WriteAllText(Path.Combine(dir, "pics", "p.cards"), "Name,Face (picture),City\nAnna,more/blue.png,Lund\nÅsa,none.png,Umeå\nEva,,\n");
        try
        {
            using var s = new Session(dir);
            uint At(int x, int y) => s.M.Screen[y * s.M.Video.ScreenWidth + x] & 0xFFFFFF;
            Open(s, "pics"); s.Type("p.cards"); s.Key(Return); s.Frames(60);
            // its place: 120 × 120 at 491, 143; a small one as it is, in the middle
            Assert.Equal(0x0000FFu, At(551, 203)); Assert.Equal(0x0000FFu, At(543, 195)); Assert.Equal(0xFFFFFFu, At(536, 203) | 0x030303);
            s.Key(Down); s.Key(Down); s.Frames(20);                             // Eva has none: its place pressed asks for one
            Click(s, 551, 200); s.M.Input.MouseMove(20, 340); s.Frames(12); s.Type("red.png"); s.Key(Return); s.Frames(60);
            Assert.Equal(0xFF0000u, At(551, 203)); Assert.Equal(0xFF0000u, At(496, 203)); Assert.NotEqual(0xFF0000u, At(551, 165));
            s.Key(Esc); s.Key(Up); s.Key(Up); s.Frames(10);
            Assert.Equal(0x0000FFu, At(551, 203));
            const string head = "Name,Face (picture),City\nAnna,more/blue.png,Lund\nÅsa,none.png,Umeå\nEva,";
            Assert.Equal(head + "red.png,\n", Saved(s, dir, "pics/p.cards"));
            s.Key(KeyS, Cmd, Shift); s.Frames(12); s.M.Input.MouseMove(152, 167); s.Frames(5);          // in another folder: Up …
            s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(10);
            s.Type("q"); s.Key(Return); s.Frames(30);
            var there = Path.Combine(dir, "q.cards");
            Assert.Equal("Name,Face (picture),City\nAnna,pics/more/blue.png,Lund\nÅsa,pics/none.png,Umeå\nEva,pics/red.png,\n", File.ReadAllText(there));
            s.Key(Return); s.Key(Tab); s.Key(Backspace); s.Key(Esc); s.Frames(5);
            Assert.NotEqual(0x0000FFu, At(551, 203));
            s.Key(KeyZ, Cmd); s.Frames(5);
            Assert.Equal(0x0000FFu, At(551, 203));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Cards_without_a_picture_get_a_field_for_one_and_what_was_copied_is_saved_beside_them()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "red.png"), BasicTests.MakePng(40, 40, Enumerable.Repeat(0xFFFF0000u, 1600).ToArray()));
        try
        {
            using var s = new Session(dir);
            uint At(int x, int y) => s.M.Screen[y * s.M.Video.ScreenWidth + x] & 0xFFFFFF;
            s.Card("Anna"); s.Card("Eva");
            s.Key(KeyI, Cmd); s.Frames(12); s.Type("red.png"); s.Key(Return); s.Frames(60);
            Assert.Equal(0xFF0000u, At(551, 203));
            s.SaveAs("faces");
            Assert.Equal(Header.Replace("Notes", "Notes,Picture (picture)") + "Anna,,,,,,,\nEva,,,,,,,red.png\n", File.ReadAllText(Path.Combine(dir, "faces.cards")));
            // a picture copied in another program: a file of its own beside the cards
            var scrap = new List<byte>("N68I"u8.ToArray()) { 0, 1, 0, 8, 0, 8 };
            foreach (var c in new uint[256].Select((_, i) => i == 5 ? 0x0000FFu : 0u)) scrap.AddRange([(byte)(c >> 24), (byte)(c >> 16), (byte)(c >> 8), (byte)c]);
            scrap.AddRange(Enumerable.Repeat((byte)5, 64));
            s.Key(Esc); s.Key(Up); s.M.Host.Clipboard = [];
            File.WriteAllBytes(Path.Combine(dir, "system", "scrap.n68i"), [.. scrap]);
            s.Key(KeyV, Cmd); s.Frames(30);
            Assert.EndsWith("Anna,,,,,,,faces-1.n68i\nEva,,,,,,,red.png\n", Saved(s, dir, "faces.cards"));
            Assert.Equal(scrap, File.ReadAllBytes(Path.Combine(dir, "faces-1.n68i")));
            s.Menu(MenuNoPhoto);
            Assert.EndsWith("Anna,,,,,,,\nEva,,,,,,,red.png\n", Saved(s, dir, "faces.cards"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_picture_file_dropped_on_the_card_is_its_picture()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "photo.png"), BasicTests.MakePng(40, 40, Enumerable.Repeat(0xFFFF0000u, 1600).ToArray()));
        try
        {
            using var s = new Session(dir);
            s.Card("Anna"); s.SaveAs("one");
            Click(s, 250, 53);                                                  // the folder's window in front
            s.M.Input.MouseMove(305, 90); s.Frames(10); s.M.Input.MouseButton(0, true); s.Frames(3);
            for (var i = 1; i <= 20; i++) { s.M.Input.MouseMove(305 + (540 - 305) * i / 20, 90 + 160 * i / 20); s.Frames(1); }
            s.Frames(5); s.M.Input.MouseButton(0, false); s.Frames(60);
            Click(s, 560, 82);
            Assert.EndsWith("Anna,,,,,,,photo.png\n", Saved(s, dir, "one.cards"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_list_and_the_labels_have_a_note_s_first_line_and_a_letter_all_of_it()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "r.cards"),
            "Name,How (lines),Photo (picture),Serves\nApple pie,\"Peel them.\nBake them.\n\nEat.\",pie.png,6\nSoup,,,4\n");
        File.WriteAllText(Path.Combine(dir, "l.txt"), "{Name}:\n{How}{Photo}\nFor {Serves}.\n");
        try
        {
            string Printed(Action<Session> print)
            {
                var printouts = Path.Combine(dir, "Printouts");
                if (Directory.Exists(printouts)) Directory.Delete(printouts, true);
                File.Delete(Path.Combine(dir, "system", "novaos.cfg"));
                using var s = new Session(dir);
                Open(s, "r.cards"); print(s); s.Frames(120);
                return Printout(dir);
            }
            var list = Printed(s => { s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); }).Split("\r\n");
            Assert.Equal("\u001bE     Name       How         Serves", list[3]);
            Assert.Equal("\u001bF     " + new string('-', 9 + 2 + 10 + 2 + 6), list[4]);
            Assert.Equal("     Apple pie  Peel them.  6", list[5]);
            Assert.Equal("     Soup                   4", list[6]);
            var labels = Printed(s => { s.Menu(MenuLabels); s.Frames(10); s.Key(Return); }).Split("\r\n");
            Assert.Equal("     Apple pie                Soup", labels[4]);
            Assert.Equal("     Peel them.               4", labels[5]);
            Assert.Equal("     6", labels[6]);
            var letter = Printed(s => { s.Menu(MenuLetters); s.Frames(10); s.Type("l.txt"); s.Key(Return); s.Frames(30); s.Key(Return); });
            var m = new string(' ', 10);
            Assert.Contains($"{m}Apple pie:\r\n{m}Peel them.\r\n{m}Bake them.\r\n\r\n{m}Eat.\r\n{m}For 6.\r\n", letter);
            Assert.Contains($"{m}Soup:\r\n\r\n{m}For 4.\r\n", letter);
            var cards = Printed(s => { s.Menu(MenuCards); s.Frames(10); s.Key(Return); });
            Assert.Equal($"\u001b@\r\n\r\n\r\n\u001bE{m}Apple pie\r\n\u001bF{m}How:\r\n{m}Peel them.\r\n{m}Bake them.\r\n\r\n{m}Eat.\r\n{m}Serves: 6\r\n\r\n"
                + $"\u001bE{m}Soup\r\n\u001bF{m}Serves: 4\r\n\f", cards);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("recipes")]
    [InlineData("workshop")]
    public void The_examples_are_read_and_saved_as_they_are(string name)
    {
        var dir = Drive();
        try
        {
            var text = File.ReadAllText(Path.Combine(Root(), "HD", "examples", "cards", name + ".cards")).Replace("\r\n", "\n");
            var there = Directory.CreateDirectory(Path.Combine(dir, "examples", "cards")).FullName;
            File.WriteAllText(Path.Combine(there, name + ".cards"), text);
            using var s = new Session(dir);
            Open(s, "examples"); s.Type("cards"); s.Key(Return); s.Frames(20); s.Type(name); s.Key(Return); s.Frames(60);
            s.SaveAs("again");
            Assert.Equal(text, File.ReadAllText(Path.Combine(there, "again.cards")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_card_is_printed_whole_on_a_page_if_it_fits_on_one()
    {
        var dir = Drive();
        static string Lines(string word, int n) => string.Join("\n", Enumerable.Range(1, n).Select(i => $"{word} {i}"));
        File.WriteAllText(Path.Combine(dir, "r.cards"), $"Name,Notes\nA,\"{Lines("a", 30)}\"\nB,\"{Lines("b", 30)}\"\nC,\"{Lines("c", 70)}\"\nD,\n");
        try
        {
            using (var s = new Session(dir)) { Open(s, "r.cards"); s.Menu(MenuCards); s.Frames(10); s.Key(Return); s.Frames(120); }
            var pages = Printout(dir).Split('\f');
            Assert.Equal(5, pages.Length);                                      // A, B, C on two, and nothing after the last
            Assert.Contains("a 30\r\n", pages[0]); Assert.DoesNotContain("b 1\r\n", pages[0]);
            Assert.Contains("\u001bE          B\r\n", pages[1]); Assert.Contains("b 30\r\n", pages[1]); Assert.DoesNotContain("c 1\r\n", pages[1]);
            Assert.Contains("c 52\r\n", pages[2]); Assert.Contains("c 53\r\n", pages[3]); Assert.Contains("          D\r\n", pages[3]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_database_keeps_the_kinds_too_but_no_text_longer_than_its_cells()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "a.cards"), "Name,Notes,Photo (picture)\nAnna,Hello,a.png\n");
        try
        {
            using var s = new Session(dir);
            Open(s, "a.cards"); s.SaveAs("a.base");
            const string start = "NovaOS Base 1\ntable Cards\nfield text Name\nfield text Notes\nfield text Photo (picture)\nrow\tAnna\t";
            Assert.StartsWith(start + "Hello\ta.png\n", File.ReadAllText(Path.Combine(dir, "a.base")));
            s.Key(Return); s.Key(Tab); s.Key(Return); s.Type("two");            // two lines: a cell cannot have them
            Assert.StartsWith(start + "Hello\ta.png\n", Saved(s, dir, "a.base"));
            s.SaveAs("b.cards");
            Assert.Equal("Name,Notes,Photo (picture)\nAnna,\"Hello\ntwo\",a.png\n", File.ReadAllText(Path.Combine(dir, "b.cards")));
        }
        finally { Directory.Delete(dir, true); }
    }
}
