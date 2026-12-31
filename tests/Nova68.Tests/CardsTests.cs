using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Cards, NovaOS's card file (HD/system/apps/cards.s): cards typed, found by what is in them, sorted as Swedish
/// sorts (å ä ö after z), their fields added, renamed and removed, saved and read as CSV (a comma, a semicolon or a tab
/// between fields, quotes) and printed as a list or as labels.</summary>
[Collection(nameof(CpuCollection))]
public partial class CardsTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Tab = 0x2B, Esc = 0x29, Up = 0x52, Down = 0x51, Backspace = 0x2A;
    private const int KeyN = 0x11, KeyO = 0x12, KeyP = 0x13, KeyS = 0x16;
    // Its menu's items, as they are on the screen
    // Its menus in the bar (Cards, Card, Field) and their items: where the title is across, the item down
    private const int BarCards = 310, BarCard = 357, BarField = 396;
    private static readonly (int X, int Y) MenuLabels = (BarCards, 103), MenuLetters = (BarCards, 120), MenuSort = (BarCard, 69),
        MenuAdd = (BarField, 45), MenuRemove = (BarField, 62);

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-cards-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        foreach (var f in new[] { "cards.app", "printer.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", f), Path.Combine(dir, "system", "apps", f));
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public Session(string dir)
        {
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
            M.Host.BootPath = "system/apps/cards.app";
            M.Reset();
            Frames(90);
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(2);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(1); } Frames(3); }
        public void Card(params string[] fields)
        {
            Key(KeyN, Cmd);
            foreach (var f in fields) { Type(f); Key(Tab); }
            Key(Esc);
        }
        public void Menu((int X, int Y) item)
        {
            M.Input.MouseMove(item.X, 9); Frames(5); M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(8);
            M.Input.MouseMove(item.X + 20, item.Y); Frames(5); M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(15);
        }
        public void SaveAs(string name) { Key(KeyS, Cmd, Shift); Frames(10); Type(name); Key(Return); Frames(20); }
        public void Dispose() => M.Dispose();
    }

    private static string Printout(string dir) => File.ReadAllText(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single());

    [Fact]
    public void Cards_are_typed_sorted_as_Swedish_sorts_found_saved_and_printed_as_a_list()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Card("Örjan Berg", "Storgatan 3", "123 45", "Umeå", "090-12 34 56");
            s.Card("Anna Lind", "Ekvägen 12", "411 01", "Göteborg", "031-11 22 33", "anna@example.com");
            s.Card("Åsa Ek", "Byvägen 1", "752 20", "Uppsala");
            s.Card("Ärla Holm", "Kyrkogatan 8, \"Gula huset\"", "222 22", "Lund", "", "", "Likes the radio");
            s.Card("bertil Strand", "Havsvägen 5", "981 31", "Kiruna");
            s.Card();                                                           // (an empty one: last when sorted)
            s.Menu(MenuSort);
            s.SaveAs("people");
            Assert.Equal(
                "Name,Address,Postcode,City,Phone,Email,Notes\n"
                + "Anna Lind,Ekvägen 12,411 01,Göteborg,031-11 22 33,anna@example.com,\n"
                + "bertil Strand,Havsvägen 5,981 31,Kiruna,,,\n"
                + "Åsa Ek,Byvägen 1,752 20,Uppsala,,,\n"
                + "Ärla Holm,\"Kyrkogatan 8, \"\"Gula huset\"\"\",222 22,Lund,,,Likes the radio\n"
                + "Örjan Berg,Storgatan 3,123 45,Umeå,090-12 34 56,,\n"
                + ",,,,,,\n",
                File.ReadAllText(Path.Combine(dir, "people.cards")));
            s.Type("GÖTEBORG");                                                 // found, as capitals or not
            s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);                                     // the cards found, printed
            var lines = Printout(dir).Split("\r\n");
            Assert.Equal("\u001b@", lines[0]);
            // each column as wide as its widest (of those found), as many as fit in 75 letters: Notes does not
            static string Row(params string[] cells) =>
                "     " + string.Join("  ", cells.Select((c, i) => c.PadRight(new[] { 9, 10, 8, 8, 12, 16 }[i]))).TrimEnd();
            Assert.Equal("\u001bE" + Row("Name", "Address", "Postcode", "City", "Phone", "Email"), lines[3]);
            Assert.Equal("\u001bF     " + new string('-', 73), lines[4]);
            Assert.Equal(Row("Anna Lind", "Ekvägen 12", "411 01", "Göteborg", "031-11 22 33", "anna@example.com"), lines[5]);
            Assert.Equal("", lines[6]);
            Assert.EndsWith("- 1 -\f", Printout(dir));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_CSV_with_semicolons_is_read_its_fields_changed_a_card_deleted_and_labels_printed()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "club.csv"),
            "Name;Phone;City\r\n\"Holm; Ärla\";040-1;Lund\r\nBerg, Örjan;090-2;Umeå\r\n\r\nEk, Åsa;018-3;Uppsala\r\nLind, Anna;031-4;Göteborg\r\n");
        try
        {
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(10); s.Type("club"); s.Key(Return); s.Frames(20);
            s.Key(Return); s.Key(Tab); s.Key(Tab);                              // sorted by City
            s.Menu(MenuSort);
            s.Key(Esc);
            s.Key(Down);                                                        // Umeå: deleted, Sure? first
            s.Key(Backspace, Cmd);
            s.Key(Backspace, Cmd);
            s.Menu(MenuAdd); s.Type("Born"); s.Key(Return);                     // a field added, its name typed
            s.Key(Return); s.Key(Tab);                                          // Phone: removed when asked again
            s.Menu(MenuRemove); s.Menu(MenuRemove);
            s.Key(Esc); s.Key(Up); s.Key(Return); s.Key(Tab); s.Key(Tab); s.Type("1970"); s.Key(Esc);
            s.SaveAs("club2.csv");
            Assert.Equal(
                "Name,City,Born\n\"Lind, Anna\",Göteborg,\nHolm; Ärla,Lund,1970\n\"Ek, Åsa\",Uppsala,\n",
                File.ReadAllText(Path.Combine(dir, "club2.csv")));
            s.Menu(MenuLabels); s.Frames(10); s.Key(Return); s.Frames(60);
            var lines = Printout(dir).Split("\r\n");
            static string Labels(params string[] texts) => ("     " + string.Concat(texts.Select(t => t.PadRight(25)))).TrimEnd();
            Assert.Equal("", lines[3]);                                         // (a label's top)
            Assert.Equal(Labels("Lind, Anna", "Holm; Ärla", "Ek, Åsa"), lines[4]);
            Assert.Equal(Labels("Göteborg", "Lund", "Uppsala"), lines[5]);
            Assert.Equal(Labels("", "1970"), lines[6]);
            Assert.Equal("", lines[7]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Every_change_to_the_cards_is_undone_and_redone_typing_in_a_field_one_step()
    {
        const int KeyZ = 0x1D;
        var dir = Drive();
        var path = Path.Combine(dir, "u.cards");
        const string Head = "Name,Address,Postcode,City,Phone,Email,Notes\n";
        try
        {
            using var s = new Session(dir);
            s.Card("Anna", "Ekvägen");
            s.Card("Bo");
            s.SaveAs("u");
            Assert.Equal(Head + "Anna,Ekvägen,,,,,\nBo,,,,,,\n", File.ReadAllText(path));
            string Saved() { s.Key(KeyS, Cmd); s.Frames(10); return File.ReadAllText(path); }
            s.Key(KeyZ, Cmd);                                                   // "Bo" typed: one step
            Assert.Equal(Head + "Anna,Ekvägen,,,,,\n,,,,,,\n", Saved());
            s.Key(KeyZ, Cmd);                                                   // the new card
            Assert.Equal(Head + "Anna,Ekvägen,,,,,\n", Saved());
            s.Key(KeyZ, Shift, Cmd); s.Key(KeyZ, Shift, Cmd);                   // both again
            Assert.Equal(Head + "Anna,Ekvägen,,,,,\nBo,,,,,,\n", Saved());
            s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);               // and back past "Ekvägen"
            Assert.Equal(Head + "Anna,,,,,,\n", Saved());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_letter_from_Write_is_printed_to_each_card_found_its_fields_put_in()
    {
        var dir = Drive();
        var text = "Dear {name},\n\nThe {CITY} meeting is on Friday. We would be glad to see you there, and it would be good if you could bring something warm to drink, as the hall is cold.\n\u0001\n{Nobody} knows, {Name}.\n"u8.ToArray();
        // (\u0001: a picture in Write's text, left out here)
        var n68w = new List<byte>("N68W"u8.ToArray()) { 0, 1, 0, 65 };
        n68w.AddRange(BitConverter.GetBytes(text.Length).Reverse());
        n68w.AddRange(text);
        n68w.AddRange(new byte[text.Length]);
        File.WriteAllBytes(Path.Combine(dir, "meeting.n68w"), [.. n68w]);
        try
        {
            using (var s = new Session(dir))
            {
                s.Card("Anna Lind", "Storgatan 1", "222 22", "Lund");
                s.Card("Åsa Ek", "Byvägen 2", "752 31", "Uppsala");
                s.Menu(MenuLetters); s.Frames(10);
                s.Type("meeting.n68w"); s.Key(Return); s.Frames(30);
                s.Key(Return); s.Frames(120);                                       // (Print's sheet: as it is)
            }
            var pages = Printout(dir).Split('\f');
            Assert.Equal(3, pages.Length);                                   // two letters, a page each
            var m = new string(' ', 10);
            Assert.Equal("\u001b@\r\n\r\n\r\n"
                + m + "Dear Anna Lind,\r\n"
                + "\r\n"
                + m + "The Lund meeting is on Friday. We would be glad to see you there,\r\n"
                + m + "and it would be good if you could bring something warm to drink,\r\n"
                + m + "as the hall is cold.\r\n"
                + "\r\n"
                + m + "{Nobody} knows, Anna Lind.\r\n", pages[0]);
            Assert.Contains(m + "Dear Åsa Ek,\r\n", pages[1]);
            Assert.Contains(m + "The Uppsala meeting", pages[1]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void On_a_label_the_postcode_and_the_city_are_on_one_line()
    {
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                s.Card("Anna Lind", "Storgatan 1", "222 22", "Lund");
                s.Card("Åsa Ek", "Byvägen 2", "", "Uppsala");                   // (no postcode: the city alone)
                s.Menu(MenuLabels); s.Frames(10); s.Key(Return); s.Frames(60);
            }
            var lines = Printout(dir).Split("\r\n");
            static string Labels(params string[] texts) => ("     " + string.Concat(texts.Select(t => t.PadRight(25)))).TrimEnd();
            Assert.Equal(Labels("Anna Lind", "Åsa Ek"), lines[4]);
            Assert.Equal(Labels("Storgatan 1", "Byvägen 2"), lines[5]);
            Assert.Equal(Labels("222 22 Lund", "Uppsala"), lines[6]);
            Assert.Equal("", lines[7]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_field_named_before_a_colon_is_the_only_one_searched()
    {
        var dir = Drive();
        try
        {
            string Found(string search)                                       // (a session each: the printer's window comes in front)
            {
                var printouts = Path.Combine(dir, "Printouts");
                if (Directory.Exists(printouts)) Directory.Delete(printouts, true);
                File.Delete(Path.Combine(dir, "system", "novaos.cfg"));
                using var s = new Session(dir);
                s.Card("Lund Berg", "Byvägen 1", "111 11", "Umeå");
                s.Card("Anna Lind", "Storgatan 1", "222 22", "Lund");
                s.Key(Esc);
                s.Type(search);
                s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);
                if (!Directory.Exists(printouts)) return "";                   // (none found: nothing printed)
                var text = Printout(dir);
                return string.Join(",", new[] { "Lund Berg", "Anna Lind" }.Where(text.Contains));
            }
            Assert.Equal("Lund Berg,Anna Lind", Found("lund"));               // every field
            Assert.Equal("Anna Lind", Found("city: lund"));                   // City only
            Assert.Equal("Lund Berg", Found("Name:lund"));
            Assert.Equal("Anna Lind", Found("post: 22"));                     // (Postcode: its name begun)
            Assert.Equal("", Found("phone: lund"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Cmd_C_with_no_field_in_use_copies_the_card_as_an_address()
    {
        const int KeyC = 0x06;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Card("Anna Lind", "Storgatan 1", "222 22", "Lund", "", "anna@example.com");
            s.Key(Esc);
            s.Key(KeyC, Cmd);
            Assert.Equal("Anna Lind\nStorgatan 1\n222 22 Lund\nanna@example.com\n", System.Text.Encoding.UTF8.GetString(s.M.Host.Clipboard));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_table_of_a_database_is_opened_and_saved_with_its_other_tables_kept()
    {
        var dir = Drive();
        try
        {
            const string other = "table Stock\nfield text Thing\nfield number Price\nrow\tbolt\t9\n";
            File.WriteAllText(Path.Combine(dir, "club.base"),
                "NovaOS Base 1\n" + other + "table Cards\nfield text Name\nfield number Born\nfield yes Member\nrow\tAnna\t1970\t1\nrow\tBjörn\t1958\t\n");
            using var s = new Session(dir);
            s.Key(KeyO, Cmd); s.Frames(12);
            s.Type("club.base"); s.Key(Return); s.Frames(60);
            s.Card("Cecilia", "2001", "1");                     // a card more: a row more of its table
            s.Key(KeyS, Cmd); s.Frames(30);
            Assert.Equal(
                "NovaOS Base 1\n" + other + "table Cards\nfield text Name\nfield number Born\nfield yes Member\n" +
                "row\tAnna\t1970\t1\nrow\tBjörn\t1958\t\nrow\tCecilia\t2001\t1\n",
                File.ReadAllText(Path.Combine(dir, "club.base")));
            s.SaveAs("new.base");                               // a new database: the table alone
            Assert.StartsWith("NovaOS Base 1\ntable Cards\nfield text Name\nfield number Born\nfield yes Member\nrow\tAnna\t1970\t1\n",
                File.ReadAllText(Path.Combine(dir, "new.base")));
        }
        finally { Directory.Delete(dir, true); }
    }
}
