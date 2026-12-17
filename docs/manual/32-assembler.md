# The assembler

Nova 68 has its own 68k assembler, `Nova68.Assembler`. It handles the 68000–68040 instruction set and the 68881/68040 FPU in Motorola syntax, compatible with rmac, vasm and Devpac. It is used four ways:

- **Run a source file directly:** the machine assembles it to a `.n68` next to it and starts it.

  ```sh
  dotnet run --project src/Nova68.Host -- HD/examples/asm/hello/hello.s
  ```

- **In NovaOS:** a double-click on a `.s` builds it into the `.n68` beside it, when that is older, and runs it; its errors are shown with their lines. With Cmd, Ctrl or Alt held, it opens in NovaOS's editor, where Alt+A assembles and Alt+X runs, as in Devpac.

- **On the command line,** with the same flags as rmac:

  ```sh
  dotnet run --project src/Nova68.Asm -- hello.s              # → hello.n68
  dotnet run --project src/Nova68.Asm -- -f raw -o nova68.rom nova68.s
  ```

  | Flag | Meaning |
  | --- | --- |
  | `-o file` | Output file. Default: the source name with `.n68` (or `.bin` for raw) |
  | `-i<dir>` | Also search this folder for `include` and `incbin` |
  | `-d<sym>[=value]` | Define a symbol (default value 0) |
  | `-f prg` / `-p` | A program in the TOS PRG layout (the default) |
  | `-f raw` | The bytes as they are, from the address given by `org`, as for the ROM |

- **From C#** (the editor will use this): `M68kAssembler.AssembleFile(path, options)` or `AssembleText(source, path, options)`. The result has the bytes, the errors with file and line, every symbol, and the address of every source line (for the debugger).

The SDK (`nova68.i`, `hardware.i`) comes with the machine and the command-line tool, so `include "nova68.i"` works without `-i`. Files are looked up next to the including file first, then in the `-i` folders, then in the SDK.

## The include files

| File | Contents |
| --- | --- |
| `nova68.i` | The ROM API's function numbers, file modes and the `rom` macro. Includes `hardware.i` |
| `hardware.i` | Hardware registers, vectors and error codes. Shared with the system ROM |

`nova68.i` also has the `rom` macro, which calls a ROM function: `rom ROM_PRINT` is `moveq #ROM_PRINT,d0` and `trap #1`.

## Pictures: the .n68i file

A picture for a program is easiest as a `.n68i`: the sprite editor saves one (*Save As…*, then the format), and `nova68-convert` makes one from a PNG:

```
nova68-convert logo.png logo.n68i --format 8|planes|16|24 [--first 16] [--frame 32x32]
```

It holds everything needed to show it: its format, size, frames, the palette and the pixels in the machine's own format, so `incbin` takes it as it is. The header is big endian, and `nova68.i` names its fields:

| Offset | Name | Size | What |
|---|---|---|---|
| 0 | IMG_MAGIC | L | `"N68I"` |
| 6 | IMG_FORMAT | W | `IMGF_INDEXED` (a byte a pixel, palette), `IMGF_RGB565`, `IMGF_RGB888` or `IMGF_PLANES` (bitplanes) |
| 8, 10 | IMG_W, IMG_H | W | The size of a frame |
| 12 | IMG_FRAMES | W | Frames, one after the other |
| 14 | IMG_PLANES | W | Bitplanes: how many (1–8) |
| 16, 18 | IMG_FIRST, IMG_COLOURS | W | The palette: its first colour and how many |
| 20 | IMG_DATA | L | Where the pixels start, from the picture's start |
| 28 | IMG_FRAMESIZE | L | A frame's bytes |
| 32 | IMG_PALETTE | | The palette: IMG_COLOURS × `$AARRGGBB` |

In the palette formats colour 0 is see-through. Bitplanes are each frame's planes one after the other, `(width + 7) / 8` bytes a row, as the video's bitplane mode reads them. A picture centred on the screen, its colours put in place and its pixels copied by the blitter:

```asm
        lea     logo,a2
        lea     VID+VID_PALETTE,a1              ; the palette into place
        move.w  IMG_FIRST(a2),d0
        lea     (a1,d0.w*4),a1
        lea     IMG_PALETTE(a2),a0
        move.w  IMG_COLOURS(a2),d0
        bra.s   .next
.pal:   move.l  (a0)+,(a1)+
.next:  dbf     d0,.pal
        lea     BLT,a0                          ; the pixels
        move.l  a2,d0
        add.l   IMG_DATA(a2),d0
        move.l  d0,BLT_SRC(a0)
        moveq   #0,d0
        move.w  IMG_W(a2),d0
        move.l  d0,BLT_SRC_STRIDE(a0)
        move.w  d0,BLT_W(a0)
        move.w  IMG_H(a2),BLT_H(a0)
        move.l  #640,BLT_DST_STRIDE(a0)
        move.l  #screen+(145*640)+184,BLT_DST(a0)
        clr.l   BLT_SRC_W(a0)
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        ...
        even
logo:   incbin  "logo.n68i"
```

Basic's `SPRITE LOAD`, `IMAGE LOAD` and `TILE LOAD` read a `.n68i` as well as a PNG, with its frame size.

## The same bytes as rmac

The assembler makes the same choices as rmac with its default optimisations, so the ROM and all the examples come out byte for byte the same. The tests check this.

- **Branches** without a size are short when the target is already known (a backward branch) and close enough, otherwise word sized. Forward branches are always word sized, so write `bra.s` when you know a forward target is close.
- **Absolute addresses** that are already known and fit in a sign-extended word become `.w`: `lea $1000,a0`, `move.l $FFFF8000,d0`. Labels in a program are never known numbers (the program is relocated when it is loaded), so they stay `.l`.
- **`move.l #n,Dn`** becomes `moveq` when n is known and fits in −128…127.
- **`add`/`sub`/`and`/`or`/`cmp #n,Dn`** use the instruction with an immediate source, as rmac does, not `addi` and the like. To memory they become `addi`, `cmpi` and so on. With an address register they become `adda`, `suba` and `cmpa`.
- **A displacement** that does not fit (in 16 bits without an index register, 8 bits with one) gives the 68020 full extension word with a 32-bit base displacement.

"Known" means defined earlier in the source. Like rmac, the assembler decides each instruction's size on the way through the source, and fills in values from later in the source at the end.

Where rmac is wrong, the assembler follows the 68000 manual and vasm instead:

| Instruction | rmac | Nova 68 and vasm |
| --- | --- | --- |
| `fmovem.x fp0-fp3,-(sp)` | saves fp4–fp7 | saves fp0–fp3 |
| `fmovem.x fp2,(a1)` | predecrement mode | control mode |
| `chk.l d1,d2` | checks d0 | checks d2 |
| `move.l (d0.l*4),d1` | memory indirect | `(0,d0.l*4)` |

The ROM avoids those instructions so that it builds the same with all three assemblers.

## Syntax

```asm
        include "nova68.i"

COUNT   equ     10              ; a constant
        text
start:  moveq   #COUNT-1,d7     ; a label at column 0, with or without a colon
.loop:  bsr     work            ; .loop is local: it belongs to the label above
        dbf     d7,.loop
        rts
```

- **Labels** start at column 0, or anywhere when they end with `:`. A label starting with `.` is local to the nearest label above it without a dot.
- **Comments** start with `;`, or with `*` at column 0.
- **Numbers:** `123`, `$7F`, `0x7F`, `%1010`, `@17` (octal), `'A'` and `'ABCD'` (characters, big endian). Floating-point literals such as `1.5` and `-2e3` work in FPU immediates and in `dc.s`/`dc.d`/`dc.x`.
- **Expressions** use the usual precedence, from low to high: `||`, `&&`, `|` (also `!`), `^`, `&`, `= == != <>`, `< > <= >=`, `<< >>`, `+ -`, `* / % //`, and unary `- + ~ !`. A comparison gives −1 when true and 0 when false. `*` is the address of the current line.

  rmac is different: it computes from left to right without precedence, plain numbers too (`2+3*4` is 20 there). Where that gives another value, the assembler warns, saying how rmac reads the expression and how to write it so both compute the same: `VID_PALETTE+64*4` is read `(VID_PALETTE+64)*4` by rmac, and `VID_PALETTE+(64*4)` is the same in both. The editor marks the line as you type, and *Edit → Add rmac's Brackets* writes them in; `nova68-asm` prints the warnings.
- **Sizes:** `.b .w .l` and `.s .d .x .p` (FPU). Branches take `.s` (or `.b`), `.w` and `.l`. A forced absolute size is written `label.w`, `(label).w` or `$1234.l`.
- **Addressing modes:** `Dn`, `An`, `(An)`, `(An)+`, `-(An)`, `d(An)`, `d(An,Xn.s*scale)`, `(d,An,Xn)`, `([bd,An],Xn,od)`, `([bd,An,Xn],od)`, `abs`, `d(pc)`, `d(pc,Xn)`, `#value`. `sp` is `a7`. A plain number with PC is the displacement itself: `8(pc)`.
- **FPU:** `fmove`, `fmovem`, all arithmetic and transcendental instructions, the 68040's `fsadd`/`fdmul` and so on, `fbcc`, `fdbcc`, `fscc`, `ftst`, `fsave`/`frestore` and `fmovecr`. A one-operand instruction such as `fsin.x fp1` works on that register.

## Directives

| Directive | Meaning |
| --- | --- |
| `name equ value`, `name = value`, `name set value` | A constant. `set` (and `=`) can be redefined |
| `dc.b/w/l` | Values. `dc.b "text",0` gives the string's bytes (UTF-8 passes through unchanged) |
| `dc.s/d/x` | Floating-point values |
| `ds.b/w/l count` | Space, zero filled (only counted in bss) |
| `dcb.b/w/l count,value` | count copies of a value |
| `even`, `odd`, `cnop offset,alignment`, `align n` | Alignment (`align n` = 2ⁿ bytes) |
| `text` / `code`, `data`, `bss`, `section name` | Sections. A program is text, then data, then bss |
| `org address` | Raw output only: the section starts at this address |
| `include "file"`, `incbin "file"[,offset[,length]]`, `incdir "dir"` | Other files |
| `macro name` … `endm`, also `name macro` | A macro. `\1`–`\9` are the arguments, `\0` the size suffix (`push.l` → `l`), `\@` a unique text for labels, `\#` the number of arguments. `<a,b>` passes an argument with commas |
| `rept count` … `endr` | Repeat lines |
| `if expr`, `ifne`, `ifeq`, `ifgt`, `ifge`, `iflt`, `ifle`, `ifd sym`, `ifnd sym`, `else`, `elseif`, `endc`/`endif` | Conditional assembly |
| `rsreset`, `rsset n`, `name rs.b/w/l count` | Structure offsets, as in Devpac |
| `end` | Stop reading |
| `fail "text"` | An error |

`opt`, `xdef`, `xref`, `list`, `output` and the like are accepted and ignored.

## Not yet

Bit-field instructions (`bfextu` and friends), `cas`/`cas2`, `cmp2`/`chk2`, `pack`/`unpk`, packed decimal (`.p`) immediates, and MMU instructions.

## Writing for rmac and vasm too

The built-in assembler accepts what rmac and vasm accept, but those two have their own quirks. Source code that should work in all three:

- **Expressions:** rmac computes from left to right without operator precedence: `VID_PALETTE+64*4` becomes `(VID_PALETTE+64)*4`. Put parentheses around what should be computed first: `VID_PALETTE+(64*4)`, `SPR_ON|(2<<SPR_PRIO)`. The assembler warns where rmac would compute another value, and the editor's *Edit → Add rmac's Brackets* puts them in. A comparison gives 1 when true in rmac, −1 here: use it in `if` and the like, not in a sum.
- **FPU instructions with one operand:** write them with two registers, `fsin.x fp1,fp1`; rmac encodes `fsin.x fp1` as fp1 → fp0.
- **`fmovem.x` with data registers:** rmac gets the register list wrong. Use one `fmove.x` per register.
- **`ds.d`:** rmac reserves 16 bytes for each, not 8. Reserve doubles as `ds.l n*2`.
- **FPU constants:** write them with a decimal point. rmac encodes `fmul.d #27,fp0` wrongly and `fmul.d #27.0,fp0` right.
- **`moveq`:** takes −128 to 127. rmac (and the built-in assembler, like it) turns 128–255 into −128 to −1 without a warning, so `moveq #159,d6` is −97: use `move.w` or `move.l` for bigger counts.
- **Local labels:** not named like size suffixes or short register names (`.b`, `.w`, `.l`, `.s`, `.d`, `.p`, `.r`, `.x`).
- **Macros and sections:** `macro name` … `endm`, and the sections `text`, `data` and `bss`.

```text
rmac -p -m68040 -i sdk -o prog.n68 prog.s
vasmm68k_mot -Ftos -m68040 -quiet -I sdk -o prog.n68 prog.s
```
