using System.Buffers.Binary;
using System.Text;

namespace Nova68.Core;

/// <summary>The kinds of control in a form (FK_ in sdk/nova68.i).</summary>
public enum ControlKind : byte { Label = 1, Button, Checkbox, Segments, Slider, Field, Stepper, Box, Radio, List, Popup, Progress }

/// <summary>A control's flags (FF_ in sdk/nova68.i).</summary>
[Flags]
public enum ControlFlags : byte { None = 0, Bold = 1, Dim = 2, Right = 4, Centre = 8, Fixed = 16 }

/// <summary>A control of a form: its kind, flags, id (0: not pressed), place and size, text and name.</summary>
public sealed class FormControl
{
    public ControlKind Kind { get; set; } = ControlKind.Button;
    public ControlFlags Flags { get; set; }
    public int Id { get; set; }
    public int X { get; set; }
    public int Y { get; set; }
    public int W { get; set; } = 80;
    public int H { get; set; } = 22;
    /// <summary>Its text; segments', options', a list's and a popup's items as "One|Two|Three".</summary>
    public string Text { get; set; } = "";
    public string Name { get; set; } = "";

    public FormControl Copy() => (FormControl)MemberwiseClone();

    /// <summary>Whether a kind's text is items, one after another in the file (segments, options, a list, a popup).</summary>
    public static bool HasItems(ControlKind kind) =>
        kind is ControlKind.Segments or ControlKind.Radio or ControlKind.List or ControlKind.Popup;
}

/// <summary>
/// A form (.form): a window's controls, as the form designers lay them out (NovaOS's, and the
/// editor's), which the ROM draws and says what was pressed in (ROM_FORMDRAW, ROM_FORMHIT). Big-endian:
/// "NFRM", version.w (1), width.w, height.w, count.w, title.l; then each control in 20 bytes: kind.b,
/// flags.b, id.w, x.w, y.w, w.w, h.w, text.l, name.l (from the form's start, 0 none); then the texts,
/// each ending with 0 (items one after another, an empty one after the last).
/// </summary>
public sealed class FormFile
{
    private const int Head = 16, Control = 20;

    public string Title { get; set; } = "Untitled";
    public int W { get; set; } = 240;
    public int H { get; set; } = 160;
    public List<FormControl> Controls { get; } = [];

    public static FormFile Read(byte[] f)
    {
        if (f.Length < Head || f[0] != 'N' || f[1] != 'F' || f[2] != 'R' || f[3] != 'M')
            throw new InvalidDataException("Not a form");
        int W16(int at) => BinaryPrimitives.ReadUInt16BigEndian(f.AsSpan(at));
        string Text(int at, bool many)
        {
            if (at <= 0 || at >= f.Length) return "";
            var parts = new List<string>();
            do
            {
                var end = Array.IndexOf(f, (byte)0, at);
                if (end < 0) end = f.Length;
                parts.Add(Encoding.UTF8.GetString(f, at, end - at));
                at = end + 1;
            } while (many && at < f.Length && f[at] != 0);
            return string.Join("|", parts);
        }
        var form = new FormFile { W = W16(6), H = W16(8), Title = Text((int)BinaryPrimitives.ReadUInt32BigEndian(f.AsSpan(12)), false) };
        for (var i = 0; i < W16(10) && Head + (i + 1) * Control <= f.Length; i++)
        {
            var at = Head + i * Control;
            var kind = (ControlKind)f[at];
            form.Controls.Add(new FormControl
            {
                Kind = kind, Flags = (ControlFlags)f[at + 1], Id = W16(at + 2),
                X = (short)W16(at + 4), Y = (short)W16(at + 6), W = W16(at + 8), H = W16(at + 10),
                Text = Text((int)BinaryPrimitives.ReadUInt32BigEndian(f.AsSpan(at + 12)), FormControl.HasItems(kind)),
                Name = Text((int)BinaryPrimitives.ReadUInt32BigEndian(f.AsSpan(at + 16)), false),
            });
        }
        return form;
    }

    /// <summary>The form as a file, its texts each once (as tools/form.py writes it).</summary>
    public byte[] Write()
    {
        var texts = new List<byte>();
        var places = new Dictionary<string, int>();
        var textsAt = Head + Control * Controls.Count;
        int Place(string text, bool many)
        {
            if (text.Length == 0) return 0;
            var raw = many
                ? Encoding.UTF8.GetBytes(string.Concat(text.Split('|').Select(p => p + "\0")) + "\0")
                : Encoding.UTF8.GetBytes(text + "\0");
            var key = Convert.ToHexString(raw);
            if (!places.TryGetValue(key, out var at))
            {
                places[key] = at = textsAt + texts.Count;
                texts.AddRange(raw);
            }
            return at;
        }
        var out_ = new byte[textsAt];
        "NFRM"u8.CopyTo(out_);
        BinaryPrimitives.WriteUInt16BigEndian(out_.AsSpan(4), 1);
        BinaryPrimitives.WriteUInt16BigEndian(out_.AsSpan(6), (ushort)W);
        BinaryPrimitives.WriteUInt16BigEndian(out_.AsSpan(8), (ushort)H);
        BinaryPrimitives.WriteUInt16BigEndian(out_.AsSpan(10), (ushort)Controls.Count);
        for (var i = 0; i < Controls.Count; i++)
        {
            var c = Controls[i];
            var at = Head + i * Control;
            out_[at] = (byte)c.Kind;
            out_[at + 1] = (byte)c.Flags;
            BinaryPrimitives.WriteUInt16BigEndian(out_.AsSpan(at + 2), (ushort)c.Id);
            BinaryPrimitives.WriteInt16BigEndian(out_.AsSpan(at + 4), (short)c.X);
            BinaryPrimitives.WriteInt16BigEndian(out_.AsSpan(at + 6), (short)c.Y);
            BinaryPrimitives.WriteUInt16BigEndian(out_.AsSpan(at + 8), (ushort)c.W);
            BinaryPrimitives.WriteUInt16BigEndian(out_.AsSpan(at + 10), (ushort)c.H);
            BinaryPrimitives.WriteUInt32BigEndian(out_.AsSpan(at + 12), (uint)Place(c.Text, FormControl.HasItems(c.Kind)));
            BinaryPrimitives.WriteUInt32BigEndian(out_.AsSpan(at + 16), (uint)Place(c.Name, false));
        }
        BinaryPrimitives.WriteUInt32BigEndian(out_.AsSpan(12), (uint)Place(Title, false));
        return [.. out_, .. texts];
    }

    /// <summary>A control's name as its constant has it: capitals, _ for what is not a letter or a digit.</summary>
    public static string IdName(string name) =>
        string.Concat(name.ToUpperInvariant().Select(ch => char.IsAsciiLetterOrDigit(ch) ? ch : '_'));

    /// <summary>x_form.i beside x.form: its controls' ids for assembler, as the designers write it.</summary>
    public string IdsText(string formName)
    {
        var sb = new StringBuilder($"; {formName}: its controls' ids (the form designer writes this when it saves the form)\n\n");
        foreach (var c in Controls.Where(c => c.Id != 0 && c.Name.Length > 0))
        {
            var name = "ID_" + IdName(c.Name);
            sb.Append(name.Length < 16 ? name.PadRight(16) : name + " ").Append("equ     ").Append(c.Id).Append('\n');
        }
        return sb.ToString();
    }

    /// <summary>The form saved, and its ids beside it (x.form → x_form.i).</summary>
    public void Save(string path)
    {
        SafeFile.WriteAllBytes(path, Write());
        var ids = path.EndsWith(".form", StringComparison.OrdinalIgnoreCase) ? path[..^5] + "_form.i" : path + ".i";
        SafeFile.WriteAllText(ids, IdsText(Path.GetFileName(path)));
    }

    /// <summary>What a press on a control of this kind calls first in Basic: Name_Click, a field's Name_Change.</summary>
    public static string DefaultEvent(ControlKind kind) => kind == ControlKind.Field ? "Change" : "Click";
}
