using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Base, NovaOS's database (HD/system/apps/base.s, on HD/system/db.s): a table made with its fields of three
/// types, its rows typed in and saved as the text a .base is; a database read with its escapes and saved the same, its
/// rows sorted as numbers and as text, a row, a field and a table deleted.</summary>
[Collection(nameof(CpuCollection))]
public class BaseTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Esc = 0x29, Backspace = 0x2A, Tab = 0x2B, Down = 0x51, Left = 0x50,
        KeyO = 0x12, KeyS = 0x16, KeyF = 0x09;
    // Its bar, in its window's contents; its grid's columns (a Text 140 wide, a Number 80) from 121, its rows from 50
    private const int BarY = 16, NewTable = 40, NewField = 120, NewRow = 190, DeleteRow = 268, Number = 320 + 90, YesNo = 320 + 150;
    private const int HeadY = 32 + 9, Col0 = 121 + 30, Col1 = 121 + 140 + 30, Row0 = 50 + 8, RowH = 16;
    // Its menu's items on the screen (17 high from 21, 7 a line between)
    private const int DeleteTable = 21 + 5 * 17 + 7 + 8, DeleteField = 21 + 8 * 17 + 2 * 7 + 8, SortAZ = 21 + 11 * 17 + 4 * 7 + 8,
        SortZA = 21 + 12 * 17 + 4 * 7 + 8;

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-base-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "base.app"), Path.Combine(dir, "system", "apps", "base.app"));
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public readonly int X, Y;                       // its window's contents on the screen
        public Session(string dir)
        {
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.BootPath = "system/apps/base.app";
            M.Reset();
            Frames(120);
            var (top, left) = NovaOSTests.FrontOrigin(M);
            X = left; Y = top;
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public void ClickAt(int x, int y) { M.Input.MouseMove(x, y); Frames(40); M.Input.MouseButton(0, true); Frames(2); M.Input.MouseButton(0, false); Frames(10); }
        public void Click(int x, int y) => ClickAt(X + x, Y + y);
        public void Menu(int y) { ClickAt(309, 9); Frames(8); ClickAt(330, y); Frames(15); }
        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(4);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(4);
        }
        public void Type(string text) { foreach (var ch in text) { if (ch == '\t') Key(Tab); else if (ch == '\n') Key(Return); else { M.Input.Text(ch.ToString()); Frames(3); } } Frames(4); }
        /// <summary>A name typed over the one it was given (Cmd+Backspace: all before the cursor away).</summary>
        public void Name(string name) { Key(Backspace, Cmd); Type(name); Key(Return); }
        public void SaveAs(string name) { Key(KeyS, Cmd, Shift); Frames(10); Type(name); Key(Return); Frames(30); }
        public void Open(string name) { Key(KeyO, Cmd); Frames(10); Type(name); Key(Return); Frames(60); }
        public void Dispose() => M.Dispose();
    }

    private const string Shop =
        "NovaOS Base 1\n" +
        "table Stock\nfield text Thing\nfield number Price\nfield yes Sold\n" +
        "row\tbolt\t9,5\t\nrow\tAnvil\t120\t1\nrow\tchisel\t-3\t\nrow\ta\\\\b\\tc\t10.25\t1\n" +
        "table Notes\nfield text Note\n" +
        "row\tSmörgås\n";

    // A new table's and a new field's name ("Table", "Field") is all chosen: what is typed is its name
    // (it went after it: "TablePeople"); an arrow first, and the name is kept and added to
    [Fact]
    public void A_name_just_given_is_typed_over()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Click(NewTable, BarY); s.Type("People\n");
            s.Click(NewField, BarY); s.Type("Born\n");
            s.Click(NewField, BarY); s.Key(Left); s.Type("2\n");
            s.SaveAs("club");
            Assert.Equal("NovaOS Base 1\ntable People\nfield text Name\nfield text Born\nfield text Fiel2d\n",
                File.ReadAllText(Path.Combine(dir, "club.base"), Encoding.UTF8));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_table_is_made_with_its_fields_and_rows_and_saved_as_a_text()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Click(NewTable, BarY); s.Name("People");          // a table: a field (Name) with it, its name typed in
            s.Click(NewField, BarY); s.Name("Born"); s.Click(Number, BarY);
            s.Click(NewField, BarY); s.Name("Member"); s.Click(YesNo, BarY);
            s.Click(NewRow, BarY);
            s.Type("Anna Svensson\t1970\t \t");                 // Tab to the next cell, Space ticks a box; a new row after the last
            s.Type("Björn\t1958\n");                            // Return: the row below, a new one, in its first cell
            s.Type("Cecilia\t2001\t ");
            s.Key(Esc);
            s.SaveAs("club");
            Assert.Equal(
                "NovaOS Base 1\ntable People\nfield text Name\nfield number Born\nfield yes Member\n" +
                "row\tAnna Svensson\t1970\t1\nrow\tBjörn\t1958\t\nrow\tCecilia\t2001\t1\n",
                File.ReadAllText(Path.Combine(dir, "club.base"), Encoding.UTF8));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_database_is_read_and_saved_the_same_and_its_rows_sorted_as_numbers_and_as_text()
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "shop.base"), Shop);
            using var s = new Session(dir);
            s.Open("shop");
            s.SaveAs("same");
            Assert.Equal(Shop, File.ReadAllText(Path.Combine(dir, "same.base")));
            string[] Rows() { s.Key(KeyS, Cmd); s.Frames(30); return File.ReadAllText(Path.Combine(dir, "same.base")).Split('\n').Where(l => l.StartsWith("row\t")).Select(l => l.Split('\t')[1]).ToArray(); }
            s.Click(Col1, HeadY); s.Menu(SortAZ);               // by Price, as numbers: −3, 9,5, 10.25, 120
            Assert.Equal(new[] { "chisel", "bolt", "a\\\\b\\tc", "Anvil", "Smörgås" }, Rows());
            s.Menu(SortZA);
            Assert.Equal(new[] { "Anvil", "a\\\\b\\tc", "bolt", "chisel", "Smörgås" }, Rows());
            s.Click(Col0, HeadY); s.Menu(SortZA); s.Menu(SortAZ);   // by Thing, capitals and small letters alike
            Assert.Equal(new[] { "Anvil", "a\\\\b\\tc", "bolt", "chisel", "Smörgås" }, Rows());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("select * from Stock where Price > 9 order by Price", "Thing,Price,Sold", "bolt|9,5|;a\\\\b\\tc|10.25|1;Anvil|120|1")]
    [InlineData("SELECT thing FROM stock WHERE sold = yes AND price < 100", "Thing", "a\\\\b\\tc")]
    [InlineData("select Thing from Stock where Thing like 'AN' or Price <= -3 order by Thing desc", "Thing", "chisel;Anvil")]
    [InlineData("select Sold, Thing from Stock where Sold <> yes order by Price", "Sold,Thing", "|chisel;|bolt")]
    [InlineData("select Note from [Notes] where Note != \"x\"", "Note", "Smörgås")]
    public void A_question_is_answered_with_a_table_of_its_own(string question, string fields, string rows)
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "shop.base"), Shop);
            using var s = new Session(dir);
            s.Open("shop");
            s.Key(KeyF, Cmd); s.Type(question + "\n"); s.Frames(10);
            s.SaveAs("asked");
            var saved = File.ReadAllText(Path.Combine(dir, "asked.base"));
            Assert.StartsWith(Shop, saved);                         // its tables as they were, the answer after them
            var answer = saved[Shop.Length..].Split('\n', StringSplitOptions.RemoveEmptyEntries);
            Assert.Equal("table Result", answer[0]);
            Assert.Equal(fields, string.Join(",", answer.Where(l => l.StartsWith("field ")).Select(l => l.Split(' ', 3)[2])));
            Assert.Equal(rows, string.Join(";", answer.Where(l => l.StartsWith("row\t")).Select(l => string.Join("|", l.Split('\t').Skip(1)))));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_question_asked_again_replaces_its_answer_and_one_that_cannot_be_read_changes_nothing()
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "shop.base"), Shop);
            using var s = new Session(dir);
            s.Open("shop");
            s.Key(KeyF, Cmd); s.Type("select * from Stock\n");
            s.Key(KeyF, Cmd); s.Key(Backspace, Cmd); s.Type("select Thing from Stock where Price = 120\n");
            s.Key(KeyF, Cmd); s.Key(Backspace, Cmd); s.Type("select Colour from Stock\n");      // no such field
            s.Key(KeyF, Cmd); s.Key(Backspace, Cmd); s.Type("choose Thing\n");                  // not a question
            s.SaveAs("asked");
            Assert.Equal(Shop + "table Result\nfield text Thing\nrow\tAnvil\n", File.ReadAllText(Path.Combine(dir, "asked.base")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_row_a_field_and_a_table_are_deleted_and_a_cell_is_typed_in_where_it_is_clicked()
    {
        var dir = Drive();
        try
        {
            File.WriteAllText(Path.Combine(dir, "shop.base"), Shop);
            using var s = new Session(dir);
            s.Open("shop");
            s.Click(Col0, Row0 + RowH); s.Type("!");            // Anvil's name, pressed after it: typed at its end
            s.Click(Col1, Row0 + 2 * RowH);                     // the chisel's row …
            s.Click(DeleteRow, BarY);                           // … deleted
            s.Click(Col1, HeadY); s.Menu(DeleteField); s.Key(Return); s.Frames(20);   // Price, asked about: Delete
            s.Click(40, 32 + RowH + 8);                         // the second table …
            s.Menu(DeleteTable); s.Key(Return); s.Frames(20);   // … deleted
            s.SaveAs("less");
            Assert.Equal(
                "NovaOS Base 1\ntable Stock\nfield text Thing\nfield yes Sold\n" +
                "row\tbolt\t\nrow\tAnvil!\t1\nrow\ta\\\\b\\tc\t1\n",
                File.ReadAllText(Path.Combine(dir, "less.base")));
        }
        finally { Directory.Delete(dir, true); }
    }
}
