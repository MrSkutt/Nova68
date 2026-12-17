# System ROM

68k source code for Nova 68's system ROM, described in [docs/manual/34-rom.md](../docs/manual/34-rom.md).

| File | Contents |
| --- | --- |
| `nova68.s` | The ROM: start-up, text screen, program loading, exceptions and the TRAP #1 API |
| `music.s` | The tracker player |
| `gui.s` | Drawing, controls as NovaOS's, and forms of them, for programs and apps (calls 23–38, 40–42) |
| `uifont.bin` | NovaOS's proportional font, which `tools/assets/system/make_assets.py` writes |
| `font8x8.s` | The system font, 8×8 Latin-1 (font8x8, public domain) |
| `cutoff.s` | The cut-off curve for the tracker's G effect (generated) |
| `nova68.rom` | The built ROM, committed |

The hardware definitions are shared with programs and live in `sdk/hardware.i`.

Built with rmac until Nova68.Assembler can do it. `dotnet build` rebuilds the ROM when the source files have changed:

```sh
rmac -fr -m68040 -i../sdk -o nova68.rom nova68.s
```

The source is kept in syntax that both rmac and vasm understand, so `dotnet build -p:RomAssembler=vasm` works too. That means:
- **Macros** are written as `macro name` … `endm`.
- **Sections** are given with `text`, `data` and `bss`.
- **Local labels** must not be named like size suffixes or short register names (`.b`, `.w`, `.l`, `.s`, `.r`, `.x` and the like).
- **`*`** is not used in expressions in the ROM, since rmac does not allow it in absolute mode.
- **Parentheses in expressions:** rmac evaluates expressions from left to right, so `A+B*4` becomes `(A+B)*4`. Put parentheses around what should be computed first. The built-in assembler warns where rmac would compute another value (`nova68-asm` prints it, the editor marks the line).
- **Single-operand FPU instructions** are written with two registers: `fsin.x fp1,fp1`.
