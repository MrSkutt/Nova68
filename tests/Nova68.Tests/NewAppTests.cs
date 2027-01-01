using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>NovaOS's New → Basic App and New → Assembler App: a folder of its own with a start that
/// runs as it is, opened in the editor, where Alt+X builds it into an app and opens its window.</summary>
[Collection(nameof(CpuCollection))]
public class NewAppTests
{
    private const int LeftAlt = 0xE2, KeyX = 0x1B;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    [Fact]
    public void New_App_makes_a_Basic_app_and_an_assembler_app_that_build_and_open()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-newapp-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "editor.app"), Path.Combine(dir, "system", "apps", "editor.app"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "templates"));
        foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "system", "templates")))
            File.Copy(f, Path.Combine(dir, "system", "templates", Path.GetFileName(f)));
        try
        {
            using var m = new Machine();
            var loaded = new List<string>();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Builder = (src, prg) => Nova68.Basic.ProgramBuilder.Build(src, prg, [Path.Combine(Root(), "sdk")]);
            m.Host.AppLoaded += (path, _) => loaded.Add(path);
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y)
            {
                m.Input.MouseMove(x, y); Frames(20);
                m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10);
            }
            void New(int item)                                          // New's items: Folder, File, Disk Image, a line,
            {                                                           // Basic Program, Assembler Source, a line,
                Click(137, 8);                                          // Basic App, Assembler App, Form
                Click(160, 18 + 3 + 17 * item + 7 * 2 + 8);
                Frames(60);
            }
            void Build()
            {
                m.Input.KeyDown(LeftAlt); Frames(2);
                m.Input.KeyDown(KeyX); Frames(3); m.Input.KeyUp(KeyX); Frames(2);
                m.Input.KeyUp(LeftAlt);
                Frames(240);
            }
            static void IsApp(string path)
            {
                Assert.True(File.Exists(path), path);
                var b = File.ReadAllBytes(path);
                Assert.Equal(0x601A, BinaryPrimitives.ReadUInt16BigEndian(b));
                Assert.Equal("NAPP", Encoding.ASCII.GetString(b, 28, 4));
            }
            Frames(90);

            New(5);                                                     // Basic App: a program and its form
            var basic = Path.Combine(dir, "untitled app");
            var bas = File.ReadAllText(Path.Combine(basic, "untitled app.bas"));
            Assert.Contains("APP \"untitled app.form\"", bas);
            Assert.Contains("PROC Hello_Click", bas);
            var form = File.ReadAllBytes(Path.Combine(basic, "untitled app.form"));
            Assert.Equal("NFRM", Encoding.ASCII.GetString(form, 0, 4));
            Assert.Equal(2, BinaryPrimitives.ReadUInt16BigEndian(form.AsSpan(10)));
            Assert.Contains(loaded, p => p.EndsWith("system/apps/editor.app"));     // opened in the editor
            Build();
            IsApp(Path.Combine(basic, "untitled app.app"));
            Assert.Contains(loaded, p => p.EndsWith("untitled app/untitled app.app"));

            New(6);                                                     // Assembler App: beside it (an app in front)
            var asm = Path.Combine(dir, "untitled app 2");
            var s = File.ReadAllText(Path.Combine(asm, "untitled app 2.s"));
            Assert.Contains("(untitled app 2.app, beside it)", s);
            Assert.Contains("dc.l    \"NAPP\"", s);
            Build();
            IsApp(Path.Combine(asm, "untitled app 2.app"));
            Assert.Contains(loaded, p => p.EndsWith("untitled app 2/untitled app 2.app"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_editors_New_App_makes_the_same_apps_named_and_titled_as_asked()
    {
        var templates = Path.Combine(Root(), "HD", "system", "templates");
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-newapp-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            var bas = AppTemplate.Make(templates, dir, " Snake ", basic: true);
            Assert.Equal(Path.Combine(dir, "Snake", "Snake.bas"), bas);
            var text = File.ReadAllText(bas);
            Assert.Contains("APP \"Snake.form\"", text);
            Assert.DoesNotContain("{name}", text);
            var form = FormFile.Read(File.ReadAllBytes(Path.Combine(dir, "Snake", "Snake.form")));
            Assert.Equal("Snake", form.Title);
            Assert.Equal(["Message", "Hello"], form.Controls.Select(c => c.Name));
            Assert.Null(Nova68.Basic.ProgramBuilder.Build(bas, Path.ChangeExtension(bas, ".app"), [Path.Combine(Root(), "sdk")]));
            Assert.Equal("NAPP", Encoding.ASCII.GetString(File.ReadAllBytes(Path.ChangeExtension(bas, ".app")), 28, 4));

            var asm = AppTemplate.Make(templates, dir, "Paddle Ball", basic: false);
            text = File.ReadAllText(asm);
            Assert.Contains("(Paddle Ball.app, beside it)", text);
            Assert.Contains("title:          dc.b    \"Paddle Ball\",0", text);
            Assert.Null(Nova68.Basic.ProgramBuilder.Build(asm, Path.ChangeExtension(asm, ".app"), [Path.Combine(Root(), "sdk")]));
            Assert.Equal("NAPP", Encoding.ASCII.GetString(File.ReadAllBytes(Path.ChangeExtension(asm, ".app")), 28, 4));

            Assert.Throws<IOException>(() => AppTemplate.Make(templates, dir, "Snake", basic: false));   // there already
            Assert.NotNull(AppTemplate.Refuse("a/b"));
            Assert.NotNull(AppTemplate.Refuse("say \"hi\""));
            Assert.NotNull(AppTemplate.Refuse(".hidden"));
            Assert.Null(AppTemplate.Refuse("Space Game 2"));
        }
        finally { Directory.Delete(dir, true); }
    }
}
