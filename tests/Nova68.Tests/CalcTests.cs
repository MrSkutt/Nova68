using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Calc, NovaOS's spreadsheet (HD/system/apps/calc.s): cells typed, formulas worked out (the cells they need
/// first, in rounds when they need cells deep, #CIRC when they need themselves), copied with their cells moved, saved as
/// an .n68c or a CSV, CSVs read, and printed as the screen shows them.</summary>
[Collection(nameof(CpuCollection))]
public class CalcTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, Return = 0x28, Tab = 0x2B, Up = 0x52, Down = 0x51, Left = 0x50, Right = 0x4F;
    private const int KeyC = 0x06, KeyD = 0x07, KeyO = 0x12, KeyP = 0x13, KeyR = 0x15, KeyS = 0x16, KeyT = 0x17, KeyV = 0x19;

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-calc-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        foreach (var f in new[] { "calc.app", "printer.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", f), Path.Combine(dir, "system", "apps", f));
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public uint App;                                                // where it is loaded
        public Session(string dir)
        {
            M.Host.AppLoaded += (_, at) => { if (App == 0) App = at; };
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
            M.Host.BootPath = "system/apps/calc.app";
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
        // A row of cells typed from the cursor, Tab between them, Return after it: back to where it started, a row down
        public void Row(params string[] cells)
        {
            foreach (var c in cells) { Type(c); Key(Tab); }
            Key(Return);
            for (var i = 0; i < cells.Length; i++) Key(Left);
        }
        public void SaveAs(string name) { Key(KeyS, Cmd, Shift); Frames(10); Type(name); Key(Return); Frames(20); }
        public void Open(string start) { Key(KeyO, Cmd); Frames(10); Type(start); Key(Return); Frames(20); }
        public void Dispose() => M.Dispose();
    }

    [Fact]
    public void A_sheet_is_typed_summed_filled_saved_and_printed_its_errors_told()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("Item", "Price", "Count", "Total");
            s.Row("Candles", "2.5", "12", "=B2*C2");
            s.Row("Batteries", "4.75", "6");
            s.Row("Radio", "39", "1");
            s.Row("Bread", "1,2", "3");                                        // (not a number here: a text)
            s.Key(Up); s.Key(Right); s.Type("1.2"); s.Key(Return);             // B5 again
            for (var i = 0; i < 4; i++) s.Key(Up);                             // D2 to D5: filled down
            s.Key(Right); s.Key(Right);
            for (var i = 0; i < 3; i++) s.Key(Down, Shift);
            s.Key(KeyD, Cmd);
            s.Key(Down);                                                       // D6: AutoSum of those above it
            s.Key(KeyT, Cmd);
            s.Key(Down); s.Key(Left); s.Key(Left); s.Key(Left);
            s.Row("Mean", "=average(b2:b5)", "=MAX(C2:C5)-MIN(C2:C5)", "=IF(D6>100, D6*0.9, D6)");
            s.Row("More", "=2^10", "=ROUND(2/3,2)", "=-2^2", "=(1+2)*3-4/8", "=COUNT(A1:D5)", "=12%*50", "=3>2", "=SUM(B2:B3,10;C2)");
            s.Row("Errors", "=1/0", "=Z999", "=A1+1", "=SQRT(-1)", "=1+", "=FOO(1)", "=E8", "=AVG(E8:E9)");
            s.SaveAs("shop");
            Assert.Equal(
                "N68C 1\nA1\tItem\nB1\tPrice\nC1\tCount\nD1\tTotal\nA2\tCandles\nB2\t2.5\nC2\t12\nD2\t=B2*C2\n"
                + "A3\tBatteries\nB3\t4.75\nC3\t6\nD3\t=B3*C3\nA4\tRadio\nB4\t39\nC4\t1\nD4\t=B4*C4\nA5\tBread\nB5\t1.2\nC5\t3\nD5\t=B5*C5\n"
                + "D6\t=SUM(D2:D5)\n"
                + "A7\tMean\nB7\t=average(b2:b5)\nC7\t=MAX(C2:C5)-MIN(C2:C5)\nD7\t=IF(D6>100, D6*0.9, D6)\n"
                + "A8\tMore\nB8\t=2^10\nC8\t=ROUND(2/3,2)\nD8\t=-2^2\nE8\t=(1+2)*3-4/8\nF8\t=COUNT(A1:D5)\nG8\t=12%*50\nH8\t=3>2\nI8\t=SUM(B2:B3,10;C2)\n"
                + "A9\tErrors\nB9\t=1/0\nC9\t=Z999\nD9\t=A1+1\nE9\t=SQRT(-1)\nF9\t=1+\nG9\t=FOO(1)\nH9\t=E8\nI9\t=AVG(E8:E9)\n",
                File.ReadAllText(Path.Combine(dir, "shop.n68c")));
            s.SaveAs("shop.csv");                                              // the values, as they are shown
            Assert.Equal(
                "Item,Price,Count,Total,,,,,\nCandles,2.5,12,30,,,,,\nBatteries,4.75,6,28.5,,,,,\nRadio,39,1,39,,,,,\nBread,1.2,3,3.6,,,,,\n"
                + ",,,101.1,,,,,\nMean,11.8625,11,90.99,,,,,\nMore,1024,0.67,4,8.5,12,#ERR,1,29.25\n"
                + "Errors,#DIV/0,#REF,#VALUE,#NUM,#ERR,#ERR,8.5,#NUM\n",
                File.ReadAllText(Path.Combine(dir, "shop.csv")));
            s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);                                    // printed: the columns that fit
            var printed = File.ReadAllText(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single());
            var lines = printed.Split("\r\n");
            Assert.Equal("\u001b@", lines[0]);
            Assert.Equal(5 + 7 * 10, lines[3].Length);                      // (a margin, seven columns of 9 and a space)
            Assert.Equal("     Item      Price     Count     Total", lines[3].TrimEnd());
            Assert.Equal("     Candles         2.5        12        30", lines[4].TrimEnd());
            Assert.Equal("     More           1024      0.67         4       8.5        12      #ERR", lines[10].TrimEnd());
            Assert.EndsWith("- 1 -\f", printed);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Copied_cells_are_pasted_with_their_cells_moved_and_one_cell_pasted_on_a_range_fills_it()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("1", "=A1*2", "=$A$1+A1", "=A$1+$A1");
            s.Key(Up); s.Key(Right); s.Key(Right, Shift); s.Key(Right, Shift); // B1:D1 copied
            s.Key(KeyC, Cmd);
            s.Key(Left); s.Key(Down); s.Key(Down); s.Key(Down);                // pasted at C4
            s.Key(KeyV, Cmd);
            s.Key(Left); s.Key(Left); s.Key(Up); s.Key(Up); s.Key(Up);         // A1, then A2:A6 filled with A1 + 1
            s.Key(Down); s.Type("=A1+1"); s.Key(Return); s.Key(Up);
            s.Key(KeyC, Cmd);
            s.Key(Down); s.Key(Down, Shift); s.Key(Down, Shift); s.Key(Down, Shift);
            s.Key(KeyV, Cmd);
            s.Key(Up, Cmd); s.Key(Right); s.Key(Right, Shift); s.Key(Right, Shift); s.Key(Right, Shift);   // B1:E1: filled right
            s.Key(KeyR, Cmd);
            s.SaveAs("moved");
            Assert.Equal(
                "N68C 1\nA1\t1\nB1\t=A1*2\nC1\t=B1*2\nD1\t=C1*2\nE1\t=D1*2\nA2\t=A1+1\nA3\t=A2+1\nA4\t=A3+1\n"
                + "C4\t=B4*2\nD4\t=$A$1+B4\nE4\t=B$1+$A4\nA5\t=A4+1\nA6\t=A5+1\n",
                File.ReadAllText(Path.Combine(dir, "moved.n68c")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_CSV_is_read_with_its_separator_and_a_chain_deeper_than_a_round_is_worked_out_and_a_circle_told()
    {
        var dir = Drive();
        // semicolons (so 1,5 is a number), a field in quotes with a semicolon and a quote in it
        File.WriteAllText(Path.Combine(dir, "a.csv"), "Name;Value\r\n\"Bob; \"\"the\"\" builder\";1,5\r\nAnn;2\r\n;=SUM(B2:B3)\r\n");
        var chain = string.Concat(Enumerable.Range(1, 249).Select(i => $"A{i}\t=A{i + 1}+1\n"));
        File.WriteAllText(Path.Combine(dir, "b.n68c"), $"N68C 1\nW B 14\n{chain}A250\t1\nB1\t=C1\nC1\t=B1+1\nD1\t=B1*0+5\n");
        try
        {
            using (var s = new Session(dir))
            {
                s.Open("a");
                s.SaveAs("a2.csv");
            }
            Assert.Equal("Name,Value\n\"Bob; \"\"the\"\" builder\",1.5\nAnn,2\n,3.5\n", File.ReadAllText(Path.Combine(dir, "a2.csv")));
            File.Delete(Path.Combine(dir, "system", "novaos.cfg"));             // (NovaOS afresh: not the windows it had)
            using (var s = new Session(dir))
            {
                s.Open("b");
                s.SaveAs("b2.csv");
            }
            var rows = File.ReadAllLines(Path.Combine(dir, "b2.csv"));
            Assert.Equal("250,#CIRC,#CIRC,#CIRC", rows[0]);
            Assert.Equal("249,,,", rows[1]);
            Assert.Equal("1,,,", rows[249]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Rows_and_columns_are_put_in_and_taken_away_their_formulas_moved_and_every_change_undone_and_redone()
    {
        const int KeyZ = 0x1D, KeyMinus = 0x2D, KeyEqual = 0x2E;
        var dir = Drive();
        var path = Path.Combine(dir, "t.n68c");
        try
        {
            using var s = new Session(dir);
            s.Row("1", "", "=$A$3");
            s.Row("2");
            s.Row("3");
            s.Row("=SUM(A1:A3)", "=A2*10");
            s.Key(Up); s.Key(Up); s.Key(Up);                                   // A2: a row put in above it
            s.Key(KeyEqual, Cmd);
            s.SaveAs("t");
            Assert.Equal("N68C 1\nA1\t1\nC1\t=$A$4\nA3\t2\nA4\t3\nA5\t=SUM(A1:A4)\nB5\t=A3*10\n", File.ReadAllText(path));
            s.Key(KeyZ, Cmd);                                                  // undone …
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal("N68C 1\nA1\t1\nC1\t=$A$3\nA2\t2\nA3\t3\nA4\t=SUM(A1:A3)\nB4\t=A2*10\n", File.ReadAllText(path));
            s.Key(KeyZ, Shift, Cmd);                                           // … and done again
            s.Key(Down);                                                       // A3 taken away: a range shrinks, a cell is #REF
            s.Key(KeyMinus, Cmd);
            s.Key(KeyS, Cmd); s.Frames(10);
            var rowGone = "N68C 1\nA1\t1\nC1\t=$A$3\nA3\t3\nA4\t=SUM(A1:A3)\nB4\t=#REF*10\n";
            Assert.Equal(rowGone, File.ReadAllText(path));
            s.M.Input.MouseMove(150, 129); s.Frames(40);                       // column A's head: a column put in at its left
            s.M.Input.MouseButton(0, true); s.Frames(2); s.M.Input.MouseButton(0, false); s.Frames(10);
            s.Key(KeyEqual, Cmd);
            s.Key(KeyS, Cmd); s.Frames(10);
            var colIn = "N68C 1\nB1\t1\nD1\t=$B$3\nB3\t3\nB4\t=SUM(B1:B3)\nC4\t=#REF*10\n";
            Assert.Equal(colIn, File.ReadAllText(path));
            s.Key(Right); s.Type("7"); s.Key(Return);                          // B1 typed, undone
            s.Key(KeyZ, Cmd);
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal(colIn, File.ReadAllText(path));
            s.Key(KeyZ, Cmd);                                                  // the column undone
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal(rowGone, File.ReadAllText(path));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Rows_are_sorted_by_the_cursors_column_numbers_first_as_Swedish_sorts_empty_cells_last()
    {
        const int KeyZ = 0x1D;
        var dir = Drive();
        var path = Path.Combine(dir, "s.n68c");
        void Menu(Session s, int y) { s.M.Input.MouseMove(392, 8); s.Frames(30); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
                                      s.M.Input.MouseMove(420, y); s.Frames(20); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20); }
        try
        {
            using var s = new Session(dir);
            s.Row("Name", "Age", "Twice");
            s.Row("Eve", "31", "=B2*2");
            s.Row("adam", "7", "=B3*2");
            s.Row("Örjan", "12", "=B4*2");
            s.Row("Åsa", "", "=B5*2");
            s.Row("Ärla", "40", "=B6*2");
            for (var i = 0; i < 5; i++) s.Key(Up);                             // A2: from it to the last row, by names
            Menu(s, 144);                                                       // Sheet → Sort Ascending
            s.SaveAs("s");
            var byName = "N68C 1\nA1\tName\nB1\tAge\nC1\tTwice\nA2\tadam\nB2\t7\nC2\t=B2*2\nA3\tEve\nB3\t31\nC3\t=B3*2\n"
                + "A4\tÅsa\nC4\t=B4*2\nA5\tÄrla\nB5\t40\nC5\t=B5*2\nA6\tÖrjan\nB6\t12\nC6\t=B6*2\n";
            Assert.Equal(byName, File.ReadAllText(path));
            s.Key(Right);                                                      // B2: by age, the largest first, none last
            Menu(s, 161);                                                       // Sheet → Sort Descending
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal("N68C 1\nA1\tName\nB1\tAge\nC1\tTwice\nA2\tÄrla\nB2\t40\nC2\t=B2*2\nA3\tEve\nB3\t31\nC3\t=B3*2\n"
                + "A4\tÖrjan\nB4\t12\nC4\t=B4*2\nA5\tadam\nB5\t7\nC5\t=B5*2\nA6\tÅsa\nC6\t=B6*2\n", File.ReadAllText(path));
            s.Key(KeyZ, Cmd);
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal(byName, File.ReadAllText(path));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Numbers_are_shown_and_printed_in_their_formats_kept_in_the_file_and_read_again()
    {
        const int KeyZ = 0x1D, Key1 = 0x1E, RBracket = 0x30;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("1234.6", "1234.6", "1234.6", "0.125", "-1234.5", "-0.004");
            s.Key(Up);
            void Format(int times) { for (var i = 0; i < times; i++) s.Key(Key1, Cmd); }
            Format(1); s.Key(Right);                                            // 0.00
            Format(2); s.Key(Right);                                            // 1 234
            Format(3); s.Key(Right);                                            // 1 234.00
            Format(4); s.Key(Right);                                            // 12.5 %
            Format(5); for (var i = 0; i < 4; i++) s.Key(RBracket, Cmd);        // 1 234.00 kr, its column wider
            s.Key(Right); Format(1);                                            // (no minus for a 0 shown)
            s.SaveAs("f");
            var saved = "N68C 1\nW E 13\nA1\t1234.6\nF A1 1\nB1\t1234.6\nF B1 2\nC1\t1234.6\nF C1 3\nD1\t0.125\nF D1 4\n"
                + "E1\t-1234.5\nF E1 5\nF1\t-0.004\nF F1 1\n";
            Assert.Equal(saved, File.ReadAllText(Path.Combine(dir, "f.n68c")));
            s.Key(KeyZ, Cmd);                                                   // the last format undone
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.Equal(saved.Replace("F F1 1\n", ""), File.ReadAllText(Path.Combine(dir, "f.n68c")));
            s.Key(KeyZ, Shift, Cmd);
            s.Key(KeyS, Cmd); s.Frames(10);
            s.Open("f"); s.SaveAs("g");                                         // read again as it was
            Assert.Equal(saved, File.ReadAllText(Path.Combine(dir, "g.n68c")));
            s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);                                     // printed as shown
            var line = File.ReadAllText(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single()).Split("\r\n")[3];
            Assert.Equal("       1234.60     1 235  1 234.60    12.5 %  -1 234.50 kr      0.00", line.TrimEnd());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Remainders_rounding_up_and_down_random_numbers_and_dates_are_worked_out_and_a_date_shown()
    {
        const int Key1 = 0x1E, RBracket = 0x30;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("=MOD(17,5)", "=MOD(-7,3)", "=ROUNDUP(2.121,2)", "=ROUNDDOWN(-2.129,2)", "=DATE(2026,12,27)", "=YEAR(E1)", "=MONTH(E1)",
                "=DAY(E1)", "=WEEKDAY(E1)", "=DATE(1900,3,1)", "=DATE(1900,1,1)", "=ROUND(PI(),4)", "=RANDBETWEEN(5,5)", "=INT(RAND())",
                "=TODAY()-TODAY()", "=DATE(2024,2,30)", "=MOD(1,0)", "=DATE(2026,13,1)");
            s.SaveAs("d.csv");
            Assert.Equal("2,2,2.13,-2.12,46383,2026,12,27,1,61,1,3.1416,5,0,0,45352,#DIV/0,#NUM\n", File.ReadAllText(Path.Combine(dir, "d.csv")));
            s.Key(Up);
            for (var i = 0; i < 4; i++) s.Key(Right);                          // E1 as a date, its column wide enough
            for (var i = 0; i < 6; i++) s.Key(Key1, Cmd);
            s.Key(RBracket, Cmd);
            s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);
            var line = File.ReadAllText(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single()).Split("\r\n")[3];
            Assert.Contains(" 2026-12-27 ", line);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Cells_are_made_bold_coloured_and_grounded_kept_in_the_file_undone_and_printed_bold()
    {
        const int KeyB = 0x05, KeyK = 0x0E, KeyZ = 0x1D;
        var dir = Drive();
        try
        {
            using (var s = new Session(dir))
            {
                s.Row("Fruit", "Count");
                s.Row("Apples", "12");
                s.Key(Up); s.Key(Up);                                         // A1:B1 chosen: bold, on yellow
                s.Key(Right, Shift);
                s.Key(KeyB, Cmd);
                s.Key(KeyK, Cmd, Shift);
                s.Key(Down); s.Key(Left);                                     // A2: orange letters
                s.Key(KeyK, Cmd); s.Key(KeyK, Cmd);
                s.Key(Down); s.Key(Down);                                     // A4, empty: a blue ground
                s.Key(KeyK, Cmd, Shift); s.Key(KeyK, Cmd, Shift); s.Key(KeyK, Cmd, Shift);
                s.Key(Up); s.Key(Up);
                s.SaveAs("st.n68c");
                var text = File.ReadAllText(Path.Combine(dir, "st.n68c"));
                foreach (var line in new[] { "F A1 8", "G A1 1", "F B1 8", "G B1 1", "F A2 32", "G A4 3" }) Assert.Contains(line + "\n", text);
                Assert.DoesNotContain("A4\t", text);
                s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);         // the blue taken back
                s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);                           // the orange taken back, both steps
                s.Key(KeyS, Cmd); s.Frames(20);
                text = File.ReadAllText(Path.Combine(dir, "st.n68c"));
                Assert.DoesNotContain("F A2", text);
                Assert.Contains("F A1 8\n", text);
            }
            using (var s = new Session(dir))                                  // read again: printed with A1 and B1 bold
            {
                s.Open("st");
                s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return); s.Frames(60);
                var line = File.ReadAllText(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single()).Split("\r\n").First(l => l.Contains("Fruit"));
                Assert.Contains("\u001bEFruit\u001bF", line);
                Assert.Contains("\u001bECount\u001bF", line);
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Rows_frozen_at_the_top_stay_as_the_others_scroll_are_kept_in_the_file_and_pressed_as_themselves()
    {
        const int PageDown = 0x4E, KeyS = 0x16;
        var dir = Drive();
        try
        {
            var lines = new System.Text.StringBuilder("N68C 1\nR 2\nA1\tMonth\nB1\tSales\n");
            for (var r = 2; r <= 60; r++) lines.Append($"A{r}\tM{r - 1}\nB{r}\t{r * 10}\n");
            File.WriteAllText(Path.Combine(dir, "frozen.n68c"), lines.ToString());
            using (var s = new Session(dir))
            {
            s.Open("frozen");
            s.Key(PageDown); s.Key(PageDown);
            s.M.Input.MouseMove(210, 157); s.Frames(5);                         // the second line: still row 2
            s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(5);
            s.Type("X"); s.Key(Return);
            s.Key(KeyS, Cmd); s.Frames(10);
            var text = File.ReadAllText(Path.Combine(dir, "frozen.n68c"));
            Assert.StartsWith("N68C 1\nR 2\n", text);
            Assert.Contains("B2\tX\n", text);
            s.M.Input.MouseMove(392, 8); s.Frames(30);                          // Sheet → Freeze Rows Above again: none
            s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
            s.M.Input.MouseMove(420, 185); s.Frames(10);
            s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
            s.Key(KeyS, Cmd); s.Frames(10);
            Assert.DoesNotContain("R 2", File.ReadAllText(Path.Combine(dir, "frozen.n68c")));
            }
            File.WriteAllText(Path.Combine(dir, "printed.n68c"), lines.ToString());
            using var p = new Session(dir);
            p.Open("printed");
            p.Key(KeyP, Cmd); p.Frames(10); p.Key(Return); p.Frames(90);                                     // printed: the frozen rows atop each page
            var pages = File.ReadAllText(Directory.GetFiles(Path.Combine(dir, "Printouts"), "*.prn").Single()).Split('\f');
            Assert.True(pages[1].IndexOf("Month") >= 0 && pages[1].IndexOf("Month") < pages[1].IndexOf("M54"), pages[1]);
            Assert.Contains("- 2 -", pages[1]);
            Assert.Equal(1, pages[0].Split("Month").Length - 1);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Formulas_have_texts_compared_joined_with_and_chosen_by_IF_shown_and_kept_in_a_CSV()
    {
        const int KeyEqual = 0x2E;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("Apples", "120", "=IF(B1>100;\"many\";\"few\")", "=A1&\": \"&B1", "=A1=\"apples\"", "=A1+1");
            s.Row("Pears", "7", "=IF(B2>100;\"many\";\"few\")", "=\"Total \"&SUM(B1:B2)&\" kg\"", "=IF(E9=\"\";\"empty\";\"no\")", "=C1");
            s.Row("=C1&C2", "=COUNT(C1:C2)", "=\"b\">\"A\"", "=\"a,b\"", "=IF(1;\"x,y\";2)", "=\"no end");
            s.Key(Up); s.Key(Up); s.Key(Up); s.Key(KeyEqual, Cmd);              // a row put in: "A1" in a text kept
            s.SaveAs("tx.csv");
            Assert.Equal(",,,,,\nApples,120,many,Apples: 120,1,#VALUE\nPears,7,few,Total 127 kg,empty,many\nmanyfew,0,1,\"a,b\",\"x,y\",#ERR\n",
                File.ReadAllText(Path.Combine(dir, "tx.csv")));
            s.SaveAs("tx");
            Assert.Contains("D2\t=A2&\": \"&B2\n", File.ReadAllText(Path.Combine(dir, "tx.n68c")));
            Assert.Contains("E2\t=A2=\"apples\"\n", File.ReadAllText(Path.Combine(dir, "tx.n68c")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Texts_functions_count_letters_not_bytes_take_their_parts_and_change_their_case()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("Åsa Öberg", "=LEN(A1)", "=LEFT(A1;3)", "=RIGHT(A1;5)", "=MID(A1;5;2)", "=UPPER(A1)", "=LOWER(A1)");
            s.Row("=LEFT(A1)", "=LEN(12345)", "=LEFT(A1;99)", "=RIGHT(A1;0)", "=MID(A1;0;2)", "=UPPER(\"ä é z\")&\"|\"&LOWER(\"ÄÉZ\")", "=LEN(\"\")");
            s.SaveAs("tf.csv");
            Assert.Equal("Åsa Öberg,9,Åsa,Öberg,Öb,ÅSA ÖBERG,åsa öberg\nÅ,5,Åsa Öberg,,#VALUE,Ä É Z|äéz,0\n",
                File.ReadAllText(Path.Combine(dir, "tf.csv")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_formulas_text_is_sorted_among_the_texts()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("=\"pear\"");
            s.Row("apple");
            s.Row("=UPPER(\"banana\")");
            s.Row("3");
            s.Row("=\"Cherry\"&\"\"");
            for (var i = 0; i < 5; i++) s.Key(Up);                             // A1: from it to the last row
            s.M.Input.MouseMove(392, 8); s.Frames(30); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
            s.M.Input.MouseMove(420, 144); s.Frames(20); s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
            s.SaveAs("fs.csv");
            Assert.Equal("3\napple\nBANANA\nCherry\npear\n", File.ReadAllText(Path.Combine(dir, "fs.csv")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void TRIM_FIND_and_VALUE_tidy_a_text_find_in_one_letters_counted_and_read_a_number_from_one()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("  many   small  words ", "=TRIM(A1)&\"|\"", "=LEN(TRIM(A1))", "=FIND(\"small\";A1)", "=FIND(\"s\";A1;12)", "=FIND(\"x\";A1)");
            s.Row("Åsa Öberg", "=FIND(\"Ö\";A2)", "=VALUE(\" 12.5 \")", "=VALUE(\"-3,25\")*2", "=VALUE(\"12x\")", "=FIND(\"\";A2;3)");
            s.SaveAs("tv.csv");
            Assert.Equal("  many   small  words ,many small words|,16,10,21,#VALUE\nÅsa Öberg,5,12.5,-6.5,#VALUE,3\n",
                File.ReadAllText(Path.Combine(dir, "tv.csv")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void TEXT_shows_a_number_as_its_format_says_halves_rounded_up()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("1234.567", "=TEXT(A1;\"0.00\")", "=TEXT(A1;\"# ##0\")", "=TEXT(0.125;\"0.0 %\")", "=\"Sum: \"&TEXT(-A1*1000;\"#,##0.0\")", "=TEXT(2.5;\"0\")");
            s.SaveAs("tf.csv");
            Assert.Equal("1234.567,1234.57,1 235,12.5 %,Sum: -1 234 567.0,3\n", File.ReadAllText(Path.Combine(dir, "tf.csv")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_cells_chosen_are_charted_as_bars_lines_or_a_pie_their_names_over_them_and_at_their_left()
    {
        const int KeyG = 0x0A, KeyL = 0x0F, Esc = 0x29;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            uint Px(int x, int y) => s.M.Screen[y * s.M.Video.ScreenWidth + x] & 0xFFFFFF;
            s.Row("", "Rain", "Sun");
            s.Row("Jan", "48", "1.5");
            s.Row("Feb", "35", "3");
            s.Row("Mar", "30", "4.5");
            s.Row("Apr", "28", "6");
            s.Row("May", "-5", "8");
            for (var i = 0; i < 6; i++) s.Key(Up);
            for (var i = 0; i < 5; i++) s.Key(Down, Shift);                 // A1:C6
            for (var i = 0; i < 2; i++) s.Key(Right, Shift);
            s.Key(KeyG, Cmd); s.Frames(30);
            var rain = Px(122, 141);                                         // its key: Rain's colour
            Assert.NotEqual(0xFFFFFFu, rain);
            Assert.NotEqual(rain, Px(215, 141));                             // Sun's another
            Assert.Equal(rain, Px(193, 190));                                // Jan's bar, as high as 48
            Assert.Equal(rain, Px(193, 168));
            Assert.Equal(rain, Px(537, 220));                                // May's under 0
            s.Key(KeyL); s.Frames(30);                                       // as lines: no bar there
            Assert.NotEqual(rain, Px(193, 190));
            Assert.Equal(rain, Px(212, 166));                                // the point at Jan
            s.M.Input.Text("p"); s.Frames(60);                              // as a pie: Jan first, a third of it
            Assert.Equal(rain, Px(221, 179));                                // (from the top, as the clock goes)
            Assert.NotEqual(rain, Px(191, 179));
            s.Key(Esc); s.Frames(20);
            Assert.NotEqual(rain, Px(221, 179));                             // closed
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_chart_is_copied_as_the_scraps_picture_its_ground_see_through_for_Folio_to_paste()
    {
        const int KeyG = 0x0A, KeyC = 0x06;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            uint Px(int x, int y) => s.M.Screen[y * s.M.Video.ScreenWidth + x] & 0xFFFFFF;
            s.Row("", "Rain", "Sun");
            s.Row("Jan", "48", "1.5");
            s.Row("Feb", "35", "3");
            s.Row("Mar", "30", "4.5");
            for (var i = 0; i < 4; i++) s.Key(Up);
            for (var i = 0; i < 3; i++) s.Key(Down, Shift);                 // A1:C4
            for (var i = 0; i < 2; i++) s.Key(Right, Shift);
            s.Key(KeyG, Cmd); s.Frames(30);
            var rain = Px(122, 141);
            s.M.Host.Clipboard = "old words"u8.ToArray();
            s.Key(KeyC, Cmd); s.Frames(60);                                 // copied: the sheet closes
            Assert.Empty(s.M.Host.Clipboard);                               // (what is pasted now is the chart, not words copied before)
            Assert.NotEqual(rain, Px(122, 141));
            var b = File.ReadAllBytes(Path.Combine(dir, "system", "scrap.n68i"));
            Assert.Equal("N68I", System.Text.Encoding.ASCII.GetString(b, 0, 4));
            int Word(int o) => (b[o] << 8) | b[o + 1];
            Assert.Equal((1, 1, 540, 360, 1, 0), (Word(4), Word(6), Word(8), Word(10), Word(12), Word(18)));   // a byte a pixel, NovaOS's colours
            Assert.Equal(32 + 540 * 360, b.Length);
            var px = b[32..];
            Assert.Equal(0, px[0]);                                         // its ground see-through
            Assert.DoesNotContain(px, c => c is > 0 and < 40);              // none of the look's colours left
            Assert.InRange(px.Count(c => c == 76), 200, 20000);             // its texts and lines black
            Assert.InRange(px.Count(c => c == 76 + 3 * 5 + 4), 2000, 60000);   // Rain's bars in their colour
            Assert.InRange(px.Count(c => c == 0), 100000, 190000);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_chart_is_printed_dot_for_dot_its_colours_as_greys()
    {
        const int KeyG = 0x0A, KeyP = 0x13;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Row("", "Rain", "Sun");
            s.Row("Jan", "48", "1.5");
            s.Row("Feb", "35", "3");
            s.Row("Mar", "30", "4.5");
            for (var i = 0; i < 4; i++) s.Key(Up);
            for (var i = 0; i < 3; i++) s.Key(Down, Shift);                 // A1:C4
            for (var i = 0; i < 2; i++) s.Key(Right, Shift);
            s.Key(KeyG, Cmd); s.Frames(30);
            s.Key(KeyP, Cmd); s.Frames(10); s.Key(Return);
            var outs = Path.Combine(dir, "Printouts");
            for (var i = 0; i < 200 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "*.prn").Any()); i++) s.Frames(10);
            var prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "*.prn")));
            int bands = 0, dots = 0, dark = 0;
            for (var i = 0; i + 4 < prn.Length; i++)
                if (prn[i] == 27 && prn[i + 1] == '*')
                {
                    Assert.Equal(5, prn[i + 2]);                                // 72 an inch, as the pins are apart
                    var n = prn[i + 3] | (prn[i + 4] << 8);
                    Assert.Equal(18 + 540, n);                                  // its margin, then 7.5 inches
                    for (var c = 0; c < n; c++)
                    {
                        var b = prn[i + 5 + c];
                        dots += System.Numerics.BitOperations.PopCount(b);
                        if (b == 0xFF) dark++;
                    }
                    bands++; i += 4 + n;
                }
            Assert.Equal(45, bands);                                            // 360 rows, 8 a band
            Assert.InRange(dots, 3000, 60000);                                  // the bars as greys, the letters
            Assert.True(dark > 20, $"{dark} columns all dark");                // (the black frame and lines)
            Assert.EndsWith("\f", System.Text.Encoding.ASCII.GetString(prn));
        }
        finally { Directory.Delete(dir, true); }
    }

    // Cmd+F: what is typed in the field at the foot is found in what was typed in a cell or in what it shows, case aside
    // (å too), a row at a time and round again; Shift+Return the one before. Esc closes it: the keys are the sheet's again
    [Fact]
    public void Find_goes_to_the_next_cell_that_has_what_is_typed_in_it_or_in_what_it_shows()
    {
        const int KeyF = 0x09, Esc = 0x29, Backspace = 0x2A;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "calc.s"), options).Symbols;
            int Word(string name) => s.M.Bus.Read16(s.App + (uint)sym[name]);
            string At() => $"{(char)('A' + Word("cur_c"))}{Word("cur_r") + 1}";
            s.Row("Ål", "12", "=B1*3", "x");                            // (C1 shows 36)
            s.Row("salt", "36", "'=B1", "Blål");
            s.Row("=1/0");                                              // (#DIV/0)
            Assert.Equal("A4", At());
            string Found(string what, params int[] held)               // (typed over what is in the field, and Return)
            {
                if (what != "") { for (var i = 0; i < 12; i++) s.Key(Backspace); s.Type(what); }
                s.Key(Return, held);
                return At();
            }
            s.Key(KeyF, Cmd);
            Assert.Equal("A1", Found("åL"));                            // (round from the first)
            Assert.Equal("D2", Found(""));
            Assert.Equal("A1", Found(""));
            Assert.Equal("D2", Found("", Shift));                       // (back, round from the last)
            Assert.Equal("C1", Found("36"));                            // what it shows
            Assert.Equal("B2", Found(""));
            Assert.Equal("C2", Found("=b1"));                           // what was typed
            Assert.Equal("C1", Found(""));
            Assert.Equal("A3", Found("div"));
            Assert.Equal("A3", Found(""));                              // (the only one: itself)
            Assert.Equal(0u, s.M.Bus.Read32(s.App + (uint)sym["msg"]));
            Assert.Equal("A3", Found("nowhere"));
            Assert.NotEqual(0u, s.M.Bus.Read32(s.App + (uint)sym["msg"]));
            s.Key(Backspace); s.Key(0x4C);                              // (the field's, not the cell's)
            s.Key(Down);                                                // … but Down goes down in the sheet
            Assert.Equal("A4", At());
            s.Key(Esc);
            Assert.Equal(0, Word("finding"));
            s.Type("end"); s.Key(Return);
            s.SaveAs("found");
            Assert.Equal("N68C 1\nA1\tÅl\nB1\t12\nC1\t=B1*3\nD1\tx\nA2\tsalt\nB2\t36\nC2\t'=B1\nD2\tBlål\nA3\t=1/0\nA4\tend\n",
                File.ReadAllText(Path.Combine(dir, "found.n68c")));

            // Next, with Shift the one before, and a press in the sheet gives it the keys, the bar still there
            var (top, left) = NovaOSTests.FrontOrigin(s.M);
            void Press(int x, int y)
            {
                s.M.Input.MouseMove(left + x, top + y); s.Frames(3);
                s.M.Input.MouseButton(0, true); s.Frames(2); s.M.Input.MouseButton(0, false); s.Frames(40);
            }
            s.Key(KeyF, Cmd);
            Found("36");
            Assert.Equal("C1", At());
            var foot = Word("grid_y1") + 9;
            Press(290, foot);
            Assert.Equal("B2", At());
            s.M.Input.KeyDown(Shift); Press(290, foot); s.M.Input.KeyUp(Shift);
            Assert.Equal("C1", At());
            Press(60, 60);
            Assert.Equal(1, Word("finding"));
            Assert.Equal(0, Word("ffocus"));
            Press(100, foot);
            Assert.Equal(1, Word("ffocus"));
            Press(200, foot);
            Assert.Equal(2, Word("ffocus"));
        }
        finally { Directory.Delete(dir, true); }
    }

    // The Format menu: a format and the colours chosen in menus of their own, a tick at what the cursor's cell has
    [Fact]
    public void The_format_menu_has_every_format_and_colour_and_a_tick_at_the_cells_own()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "calc.s"), options).Symbols;
            string Ticked()                                             // the numbers ticked: format, colour, ground, and bold
            {
                bool On(string menu, int i) => (s.M.Bus.Read16(s.App + (uint)sym[menu] + (uint)(i * 6)) & 0x4000) != 0;
                string Of(string menu) => string.Join('+', Enumerable.Range(0, 7).Where(i => On(menu, i)));
                return $"{Of("mi_formats")} {Of("mi_inks")} {Of("mi_grounds")}{(On("mi_bold", 0) ? " bold" : "")}";
            }
            void Press(int x, int y)
            {
                s.M.Input.MouseMove(x, y); s.Frames(12);
                s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(12);
            }
            void Choose(int item, int top, int number)                  // item of Format, and the one in the menu beside it
            {
                Press(441, 8);
                s.M.Input.MouseMove(460, item); s.Frames(25);
                s.M.Input.MouseMove(400, item); s.Frames(4);
                Press(400, top + number * 17);
            }
            s.Row("1234.5", "x");
            s.Key(Return, Shift);                                       // A1
            Assert.Equal("0 0 0", Ticked());
            Choose(28, 28, 3);                                          // 1 234.00
            Assert.Equal("3 0 0", Ticked());
            Choose(70, 70, 1);                                          // red
            Choose(87, 87, 6);                                          // on orange
            s.Key(0x05, Cmd);
            Assert.Equal("3 1 6 bold", Ticked());
            s.Key(Right);
            Assert.Equal("0 0 0", Ticked());
            s.Key(Left);
            Choose(87, 87, 0);                                          // … and on none again
            Assert.Equal("3 1 0 bold", Ticked());
            s.Key(0x1D, Cmd);                                           // one step to undo
            Assert.Equal("3 1 6 bold", Ticked());
            s.SaveAs("ticks");
            Assert.Equal("N68C 1\nA1\t1234.5\nF A1 27\nG A1 6\nB1\tx\n", File.ReadAllText(Path.Combine(dir, "ticks.n68c")));
        }
        finally { Directory.Delete(dir, true); }
    }

    // Replaced: what was typed in the cells, one at a time by Return in the second field, or by All in all there are or those
    // chosen; what a cell has no room for is left as it was; one step undoes them all
    [Fact]
    public void Replace_puts_another_text_in_one_cell_after_the_other_or_in_all_of_them()
    {
        const int KeyF = 0x09, KeyZ = 0x1D, KeyA = 0x04, Esc = 0x29, Backspace = 0x2A, Tab = 0x2B, Home = 0x4A;
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var options = new Nova68.Assembler.AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var sym = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "calc.s"), options).Symbols;
            uint Sym(string name) => s.App + (uint)sym[name];
            int Word(string name) => s.M.Bus.Read16(Sym(name));
            string At() => $"{(char)('A' + Word("cur_c"))}{Word("cur_r") + 1}";
            string Text(uint at) { var b = new List<byte>(); for (byte c; (c = s.M.Bus.Read8(at++)) != 0;) b.Add(c); return System.Text.Encoding.UTF8.GetString([.. b]); }
            string Said() => s.M.Bus.Read32(Sym("msg")) is var m and not 0 ? Text(m) : "";
            string Cell(string name) => Text(s.M.Bus.Read32(Sym("cells")) + (uint)(((int.Parse(name[1..]) - 1) * 26 + name[0] - 'A') * 80 + 12));
            double Value(string name) => BitConverter.Int64BitsToDouble((long)((ulong)s.M.Bus.Read32(s.M.Bus.Read32(Sym("cells")) + (uint)(((int.Parse(name[1..]) - 1) * 26 + name[0] - 'A') * 80)) << 32));
            void Fields(string find, string replace)
            {
                s.Key(KeyF, Cmd);
                Assert.Equal(1, Word("ffocus"));
                for (var i = 0; i < 30; i++) s.Key(Backspace);
                s.Type(find); s.Key(Tab);
                Assert.Equal(2, Word("ffocus"));
                for (var i = 0; i < 30; i++) s.Key(Backspace);
                s.Type(replace);
            }
            var (top, left) = NovaOSTests.FrontOrigin(s.M);
            void Press(int x)
            {
                s.M.Input.MouseMove(left + x, top + Word("grid_y1") + 9); s.Frames(3);
                s.M.Input.MouseButton(0, true); s.Frames(2); s.M.Input.MouseButton(0, false); s.Frames(40);
            }

            s.Row("Åsa och åsa", "2024", "=B1+1", "x");
            s.Row("Kåsa", "12", "=B1*2", new string('å', 30));
            s.Key(Return, Shift); s.Key(Return, Shift);                 // A1
            Assert.Equal("A1", At());
            Fields("ÅSA", "Öl");
            s.Key(Return);                                              // both in the cell, and on to the next
            Assert.Equal(("Öl och Öl", "Kåsa", "A2"), (Cell("A1"), Cell("A2"), At()));
            s.Key(Return);
            Assert.Equal(("KÖl", "Not found"), (Cell("A2"), Said()));
            s.Key(Esc); s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
            Assert.Equal(("Åsa och åsa", "Kåsa"), (Cell("A1"), Cell("A2")));

            Fields("b1", "B2");                                         // in formulas, which are worked out again
            Press(385);
            Assert.Equal(("=B2+1", "=B2*2", "2 changed"), (Cell("C1"), Cell("C2"), Said()));
            Assert.Equal((13, 24), (Value("C1"), Value("C2")));
            s.Key(Esc); s.Key(KeyZ, Cmd);                               // (one step)
            Assert.Equal(("=B1+1", "=B1*2"), (Cell("C1"), Cell("C2")));
            Assert.Equal((2025, 4048), (Value("C1"), Value("C2")));

            Fields("å", "aa!");                                         // no room in D2: 90 letters
            Press(385);
            Assert.Equal(("aa!sa och aa!sa", "Kaa!sa", new string('å', 30), "2 changed, 1 too long"), (Cell("A1"), Cell("A2"), Cell("D2"), Said()));
            s.Key(Esc); s.Key(KeyZ, Cmd);

            Fields("2", "");                                            // only in those chosen: B1 and B2; the last nothing but a number
            s.M.Input.MouseMove(left + 100, top + 52); s.Frames(3);
            s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseMove(left + 100, top + 66); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
            Assert.Equal((1, 0, 1, 1), (Word("anc_c"), Word("anc_r"), Word("cur_c"), Word("cur_r")));
            Press(385);
            Assert.Equal(("04", "1", "=B1*2", "2 changed"), (Cell("B1"), Cell("B2"), Cell("C2"), Said()));
            Assert.Equal(1, Value("B2"));

            Fields("nothing like it", "x");
            Press(385);
            Assert.Equal("Not found", Said());
        }
        finally { Directory.Delete(dir, true); }
    }
}
