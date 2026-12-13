using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Forms (.form), as the designers and tools/form.py write them.</summary>
public class FormFileTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    [Theory]
    [InlineData("HD/examples/apps/calculator/calculator.form")]
    [InlineData("HD/examples/apps/controls/controls.form")]
    [InlineData("HD/examples/apps/greeter/greeter.form")]
    [InlineData("HD/system/apps/player.form")]
    public void A_form_is_read_and_written_again_as_it_was_with_its_ids_as_tools_form_py_writes_them(string path)
    {
        var full = Path.Combine(Root(), path);
        var bytes = File.ReadAllBytes(full);
        var form = FormFile.Read(bytes);
        Assert.Equal(bytes, form.Write());
        Assert.Equal(File.ReadAllText(full[..^5] + "_form.i"), form.IdsText(Path.GetFileName(full)));
    }

    [Fact]
    public void Segments_keep_their_texts_and_a_control_its_place_and_flags()
    {
        var form = FormFile.Read(File.ReadAllBytes(Path.Combine(Root(), "HD/examples/apps/controls/controls.form")));
        var choice = form.Controls.Single(c => c.Name == "Choice");
        Assert.Equal((ControlKind.Segments, "One|Two|Three", 16, 66, 180, 22), (choice.Kind, choice.Text, choice.X, choice.Y, choice.W, choice.H));
        Assert.Equal(ControlFlags.Bold, form.Controls.Single(c => c.Name == "Press").Flags);
        Assert.Equal(("Controls", 240, 130), (form.Title, form.W, form.H));
    }

    [Fact]
    public void A_controls_code_is_its_PROC_in_the_program_whose_window_the_form_is_found_or_made()
    {
        var apps = Path.Combine(Root(), "HD", "examples", "apps");
        Assert.Equal(Path.Combine(apps, "greeter", "greeter.bas"), Nova68.Editor.Forms.FormCode.SourceOf(Path.Combine(apps, "greeter", "greeter.form")));
        Assert.Equal(Path.Combine(apps, "controls", "controls.s"), Nova68.Editor.Forms.FormCode.SourceOf(Path.Combine(apps, "controls", "controls.form")));

        var program = "APP \"greeter.form\"\n\nPROC Hello_Click\n  PRINT 1\nEND PROC\n";
        var hello = new FormControl { Kind = ControlKind.Button, Name = "Hello" };
        Assert.Equal((program, 4), Nova68.Editor.Forms.FormCode.BasicHandler(program, hello));     // there: inside it
        var name = new FormControl { Kind = ControlKind.Field, Name = "Name" };
        var (made, line) = Nova68.Editor.Forms.FormCode.BasicHandler(program, name);               // not there: made at the end
        Assert.Equal(program + "\nPROC Name_Change\n  \nEND PROC\n", made);
        Assert.Equal("  ", made.Split('\n')[line - 1]);

        Assert.Equal(["Change", "Enter", "Click"], Nova68.Editor.Forms.FormCode.Events(ControlKind.Field));     // the events
        Assert.Equal(["Click"], Nova68.Editor.Forms.FormCode.Events(ControlKind.Slider));
        Assert.True(Nova68.Editor.Forms.FormCode.HasProc(program, "hello_click"));                     // (any case)
        Assert.False(Nova68.Editor.Forms.FormCode.HasProc(program, "Hello_Change"));
        var (key, keyLine) = Nova68.Editor.Forms.FormCode.BasicHandler(program, "Key", Nova68.Editor.Forms.FormCode.Parameters(null, "Key"));
        Assert.EndsWith("\nPROC Key(C%, K%)\n  \nEND PROC\n", key);                                       // the form's own, with its values
        Assert.Equal("  ", key.Split('\n')[keyLine - 1]);

        var asm = File.ReadAllText(Path.Combine(apps, "controls", "controls.s"));
        var at = Nova68.Editor.Forms.FormCode.AssemblerLine(asm, new FormControl { Name = "Loud" });
        Assert.Contains("#ID_LOUD", asm.Split('\n')[at - 1]);
    }
}
