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
  | `--test` | Run the tests of the program's routines instead (see [Testing routines](#testing-routines)); the exit code is 1 if one fails |

- **From C#** (the editor will use this): `M68kAssembler.AssembleFile(path, options)` or `AssembleText(source, path, options)`. The result has the bytes, the errors with file and line, every symbol, and the address of every source line (for the debugger).

The SDK (`nova68.i`, `hardware.i`) comes with the machine and the command-line tool, so `include "nova68.i"` works without `-i`. Files are looked up next to the including file first, then in the `-i` folders, then in the SDK.

## The include files

| File | Contents |
| --- | --- |
| `nova68.i` | The ROM API's function numbers, file modes and the `rom` macro. Includes `hardware.i` |
| `hardware.i` | Hardware registers, vectors and error codes. Shared with the system ROM |
| `solid.i` | Draws objects from Solid in a program of your own (see [Objects in a program of your own](#objects-in-a-program-of-your-own)). Included last, after the program |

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

In the palette formats colour 0 is see-through. A picture of its own palette may say which of its colours **cycle**, as Deluxe Paint's pictures do: after the palette, before `IMG_DATA`, `"CRNG"`, a word how many ranges, and for each a byte its lowest colour, a byte its highest, a word its rate (16384 is 60 steps a second) and a word of flags (bit 0 on, bit 1 the other way). NovaOS's Paint and the sprite editor write it and read it; a program that does not cycle needs to do nothing, since `IMG_DATA` is past it. Bitplanes are each frame's planes one after the other, `(width + 7) / 8` bytes a row, as the video's bitplane mode reads them. A picture centred on the screen, its colours put in place and its pixels copied by the blitter:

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

Basic's `SPRITE LOAD`, `IMAGE LOAD` and `TILE LOAD` read a `.n68i` as well as a PNG (and an Aseprite picture), with its frame size.

## Objects in three dimensions: the .n68m file

NovaOS's Solid shows objects from `.n68m` files. The numbers are big endian:

| What | Size | |
|---|---|---|
| The header | 32 bytes | `"N68M"`, a word 1 (the version), a word how many objects (at most 80), a word how many colours (at most 256), 22 bytes about its light and its picture (below), or all 0 |
| The colours | a long each | `$00RRGGBB` |
| For each object | 24 bytes | its name (16 bytes, ending with 0), a word how many points, a word how many faces, a long 0 |
| its points | 6 bytes each | x to the right, y away and z up, a word each, in hundredths |
| its faces | 8 bytes each | the numbers of its three points in the object (from 0), against the clock as seen from outside, a word each; a byte with the edges that are lines (4 from the first point to the second, 2 to the third, 1 back to the first); a byte with its colour's number |

The 22 bytes, if the first of them is 1 (else Solid begins with its own): a byte 1; a byte for the lens (0 as usual, 1 wide, 2 long); a byte for the light there is without lamps, in percent; a byte, 1 if the lamps stay with the object; a byte each for what is behind it in a picture (0 night, stars, day, dusk, white, black, 6 nothing), under it (0 no floor, its shadow, checks, 3 a mirror) and how it shines (0 to 2), and a byte 0; for each of three lamps a word with how far round it is, in degrees, a byte with how high up, in degrees (below: negative), and a byte with its strength in percent, 128 more if it is out; and a word with the lamps' colours, 0 to 7, four bits each, the first lamp's the lowest.

A flat face with more corners is several of three, whose edges in between are not lines. `system/mesh.s` reads, turns and draws them, and says which face is under a pixel, for an app that includes it: its beginning says how. `tools/assets/examples/models/make_models.py` makes the examples in `/examples/models`, and shows how a program of your own can write one.

### Objects in a program of your own

`solid.i` in the SDK draws `.n68m` objects, turned, lit and with the nearest in front pixel by pixel, on a screen of a byte a pixel. *Solid → Make a Program → In Assembler* writes a program that shows one, to go on from. It is included last, and the program calls:

| Routine | Does |
|---|---|
| `so_open` | A0 = an `.n68m` file in memory, D0 = its bytes → D0 the object, 0 if it is not one or there is no memory. `so_close` (A0) gives its memory back |
| `so_middle` | A0: the object turns round its own middle |
| `so_window` | D0, D1 = the screen's width and height, D2 = the bytes from one row to the next → D0 = 0, or −1 if there is no memory (it takes four bytes a pixel) |
| `so_palette` | D0 = the first of the palette's colours that are the objects', D1 = how many. After all objects have been opened |
| `so_clear` | A0 = a page, D0 = the colour it is filled with, by the blitter, which goes on with it: `so_draw` waits for it, a program that draws there itself has to |
| `so_frame` | A0 = the page: a new picture begins |
| `so_camera` | D0, D1, D2 = x, y, z, D3, D4, D5 = the angles: where one sees from |
| `so_draw` | A0 = the object, D0–D2 where it is and D3–D5 how it is turned |
| `so_show` | A0 = the object, D3–D5 the angles: alone, as large as fits, as on a turntable |

Places are in hundredths of a step of Solid's grid, and an angle is a word, 65536 once round. What they mean is as in Basic's [OBJECT](42-basic-graphics.md#objects-in-three-dimensions). Every routine keeps D1–D7 and A0–A6, but not FP0–FP7. `so_lens` (how large things are, set by `so_window`), `so_lamp` (where the light comes from) and `so_gain` and `so_base` (how strong it is) can be changed. The memory is NovaOS's, or the program's own by the routines in `so_room` and `so_unroom`.

## Drawings: the .n68d file

NovaOS's Draft keeps its drawings in `.n68d` files. The numbers are big endian, and every length and place is in hundredths of a millimetre, as large as in reality, x to the right and y up from the sheet's bottom left:

| What | Size | |
|---|---|---|
| The header | 32 bytes | `"N68D"`, a word for the version (1; 2 with a tail; 3 with a tail, and arrows or texts round their places), a word for the sheet (0 A4 on its side, 1 A4 upright, 2 A3 on its side, 3 A3 upright), a word n for the scale 1:n, a word 1 for a part that is as large on the paper in every scale (a sign), else 0, a long for the grid's step, a long how many items (at most 4000), a long how many bytes the tail has (0 in version 1), two longs for the place where a part is held, x and y (0, 0: the lower left corner of what is drawn) |
| For each item | 32 bytes | a byte for its kind, a byte for its line (0 thick, 1 thin, 2 dashed, 3 centre line; a text 0, or 4 if x, y is its middle), a word 0, six longs, a byte for its layer (0–7), a byte for the hatched part it goes round (1–255, else 0), a byte for that part's pattern (0 none, 1 rising, 2 falling, 3 crossed, 4 rising and close), a byte for the group it is in (1–255, those with the same number are chosen as one; else 0) |
| The tail, version 2 and 3 | | for each of the eight layers a word (1 hidden, 2 locked, 3 both) and its name, 18 bytes with a 0 at its end; a word for the layer drawn on; a word for how many fonts the texts use; each font's name in `/system/fonts` without `.n68o`, 24 bytes with a 0 at its end; the texts, UTF-8, a 0 after each |
| The picture | | from the next even address, if it is there: the drawing as a picture (below) |

| Kind | The six longs |
|---|---|
| 1, a line | its ends: x1, y1, x2, y2, 0, 0 |
| 2, a rectangle | two corners across from each other: x1, y1, x2, y2, 0, 0 |
| 3, a circle | its centre and its radius: x, y, r, 0, 0, 0 |
| 4, an arc | its two ends, and a point it goes through |
| 5, a measure | the two points it is between, and one that its line goes through |
| 6, a text | x, y where its first line begins, its size in tenths of a point (on paper), its angle in hundredths of a degree, where its letters begin among the tail's texts, a word for its looks (1 bold, 2 italic, 3 both) and a word for its font in the tail (from 0) |
| 7, a radius | the circle's centre x, y; x + r, y for one that says the radius, or x, y + r for the diameter; where its number is |
| 8, an angle | where its two lines meet, and where its arc meets each of them |
| 9, an arrow | where it comes from and where it goes: x1, y1, x2, y2; how far its middle part is moved aside from where it would be; its looks: bits 0–1 which way it leaves its first end (0 to the right, 1 up, 2 left, 3 down) if bit 2 is set (else as it suits), bits 3–5 the same of its other end, bit 6 straight, without corners, bit 7 a head at both ends, bit 8 none |

Nothing says which boxes an arrow is between: an end is on whatever goes through its place, and goes along with it.

Draft writes version 1 when a drawing has no texts, radii or angles, no hatching, no groups and nothing on another layer than the first, and version 3 only when there is something in it that version 2 does not have (0.18.0 does not open those). `tools/assets/examples/drawings/make_drawings.py` makes the examples in `/examples/drawings`; `pictures.txt` beside it has Draft save them, which gives them their pictures.

**The picture** is how Folio, Show and Write have a drawing without knowing what a measure or a hatching is: only lines and filled shapes, of what is drawn and not hidden. A file without it is a drawing all the same, so a program that writes one can leave it out; Draft puts it there when the drawing is saved. (The Draft of 0.17.1 and earlier does not open a file that has one.) It begins `"N68V"`, a word 1 (its version), a word for how many colours (1–15), its width and height, a word each, a word for how large one of those units is, in hundredths of a millimetre of paper, a word 0, a long with all its bytes, a long that is 0 but on the scrap, and two longs 0; then its colours, a long each (`$00RRGGBB`). Then what it is made of, each with a word for what it is, a word for its colour's number (from 0), a word for how wide its line is, a word for how many points, and the points, x and y, a word each, from the top left and y down:

| What | |
|---|---|
| 1, a line | through its points, its ends and its bends round |
| 2, an edge | once round what is to be filled, back to its first point by itself |
| 3, filled | what the edges since the last one filled go round, a hole where one is inside another; no points |
| 4, emptied | the rectangle from its first point to its second: nothing there again (under a measure's number) |
| 0, the end | that word alone |

`system/vector.s` draws one at any size with its edges smoothed, for an app that includes it: its beginning says how.

**The scrap** is what is copied from one program and pasted in another. A picture is `/system/scrap.n68i`, an `.n68i` in NovaOS's colours; the program that puts one there empties the text clipboard (`HOST_CLIPPUT` with 0 bytes), so that what is pasted is what was copied last. A drawing is there twice, for the programs that only know pixels and for those that know lines: the pixels begin 40 bytes into `scrap.n68i`, after a head whose last two longs are `"DRAF"` and a number, and the drawing is `/system/scrap.n68d`. They belong together if the picture in it has the same number in the long that is else 0.

The parts in Draft's box are such drawings too, one in each file: the folders in `/system/parts` are the kinds it lists (up to 16), and the drawings in them their parts (up to 100 in each), by the files' names. All that is drawn in the file is the part, whatever layer it is on. `tools/assets/system/make_parts.py` makes those that come with Nova 68, and shows how a program can make a set of its own.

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

## Packing a program

A program can be packed, as Atomik and Pack-Ice packed them on the Atari ST:

```
dotnet run tools/pack.cs HD/examples/asm/neondrive/neondrive.n68
```

writes `neondrive-packed.n68` beside it (as the editor's *Build → Pack the Program* does with the program in front, telling the sizes, and NovaOS's *Pack* in a program's menu at the pointer): 342,795 bytes become 23,720. It is a program as any other, and runs as the first did. A small unpacker (some 240 bytes of 68k, in `src/Nova68.Assembler/ProgramPacker.cs`) is in front of what is packed: as it starts it moves itself and what is packed up out of the way, unpacks the text, the data and the relocation table where the program was loaded, relocates it as the ROM's loader would have, clears its BSS and jumps into it with the registers as the ROM gave them (A1, the end of the program, its own). It is packed two ways and the smaller kept (a program over a megabyte only the first): an LZ of its own in the manner of LZ4, of bytes, the quickest to unpack (Neon Drive in 6 frames, to 32,672 bytes); and one of bits in the manner of ZX0, its lengths and distances Elias gamma codes among the bytes, a match as far back as the last nearly free, and the way through the program chosen for the fewest bits (Neon Drive in 8 frames, to 23,720; Dark Corners 34,116 against 39,236): best for a 4k intro. `--fast` packs only the first way, `--tight` only the second. Both are best with pictures, maps and tables. A program that would not get smaller (one of a few hundred bytes) is not written, unless `--force` is given.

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
| `dc.b/w/l` | Values. `dc.b "text",0` gives the string's bytes (UTF-8 passes through unchanged). In quotes `\n` is a line feed, `\r` a carriage return, `\t` a tab, `\b` a backspace, `\f` a form feed, `\e` an escape, `\"` and `\'` a quote, `\\` a backslash, as in rmac |
| `dc.s/d/x` | Floating-point values |
| `ds.b/w/l count` | Space, zero filled (only counted in bss) |
| `dcb.b/w/l count,value` | count copies of a value |
| `even`, `odd`, `cnop offset,alignment`, `align n` | Alignment (`align n` = 2ⁿ bytes) |
| `text` / `code`, `data`, `bss`, `section name` | Sections. A program is text, then data, then bss |
| `org address` | Raw output only: the section starts at this address |
| `include "file"`, `incbin "file"[,offset[,length]]`, `incdir "dir"` | Other files |
| `macro name` … `endm`, also `name macro` | A macro. `\1`–`\9` are the arguments, `\0` the size suffix (`push.l` → `l`), `\@` a unique text for labels, `\#` the number of arguments, `\\` a backslash (so a line feed in a macro's string is `\\n`). `<a,b>` passes an argument with commas |
| `rept count` … `endr` | Repeat lines |
| `if expr`, `ifne`, `ifeq`, `ifgt`, `ifge`, `iflt`, `ifle`, `ifd sym`, `ifnd sym`, `else`, `elseif`, `endc`/`endif` | Conditional assembly |
| `rsreset`, `rsset n`, `name rs.b/w/l count` | Structure offsets, as in Devpac |
| `end` | Stop reading |
| `fail "text"` | An error |

`opt`, `xdef`, `xref`, `list`, `output` and the like are accepted and ignored.

## Testing routines

A routine can be tested where it is written: a comment above its label says what it is given and what it is to give back.

```asm
; test: d0=7 d1=6 => d0=42
; test: d0=-3 d1=5 => d0=-15
mul16:  muls.w  d1,d0
        rts

; test: a0="hello" => d0=5
; test: a0="" => d0=0
strlen: move.l  a0,a1
.loop:  tst.b   (a1)+
        bne.s   .loop
        move.l  a1,d0
        sub.l   a0,d0
        subq.l  #1,d0
        rts

; test: a0="abc" a1=ds.b(4) => (a1)="ABC"
upper:  ...
```

rmac, vasm and Devpac read them as comments, so the source is the same to them. In the editor *Build → Run Tests* (Cmd+T) runs every test of the program, in the files it includes too; on the command line `nova68-asm --test prog.s` does. [HD/examples/asm/testing](../../HD/examples/asm/testing/testing.s) (*File → Open Example → Assembler*) is a small program with tests of every kind, and says what to change to see one fail.

Each test is run in a machine of its own: the ROM loads the program, which is stopped before its first instruction, and there the routine is called as the test says, from the same machine each time, so that one test does not change what the next one finds: the registers and the memory given, the flags, and on the stack where it returns to. It runs with the interrupts held off, so its cycles are its own (`ROM_WAITVBL` waits for the frame all the same: its `STOP` lets them in). When it is back, what the test looks for is looked at, and the messages say how it went; a click on one goes to its test:

```text
✓ mul16: d0=7 d1=6 => d0=42   37 cycles, 2 instructions; changes d0
✗ strlen: a0="hello" => d0=4
      d0 is $00000005 (5), not $00000004 (4)
```

**What it is given**, before `=>`, apart with spaces or commas:

| Written | Gives |
| --- | --- |
| `d0=7`, `a0=table+4`, `d1=$FF`, `d2='AB'` | A register: a value as the assembler writes one, the program's labels and constants in it |
| `d0.w=-1`, `d0.b=5` | Only its low word or byte; the rest as a register not given |
| `a0="hello"` | Text with a zero after it, put in memory for the register to point at |
| `a0=dc.b(1,2,"hi")`, `dc.w(…)`, `dc.l(…)` | Bytes, words or longs, put in memory for it to point at |
| `a1=ds.b(16)`, `ds.w(…)`, `ds.l(…)` | That many cleared, for it to point at |
| `(score).w=5`, `(buf)="hi"`, `(table+2)=dc.w(1,2)` | Memory at an address: a number in its size, or text or `dc` as above |
| `x=1` (`x n z v c`) | A flag |

A register not given holds `$DEADBEEF`, so a routine that reads one it was not given shows it. The memory given for a register to point at has 16 bytes on each side that are to stay as they are: a routine that writes past its end (or before its start) is told so.

**What is looked for**, after `=>`:

| Written | Means |
| --- | --- |
| `d0=42`, `d0.w=5`, `a0=a0+5` | A register, or its low word or byte. A register in the value is as it was given: `a0=a0+5` is five past where it pointed |
| `(a1)="ABC"`, `(a1)=dc.w(1,2)`, `(count).w=3` | Memory. A register in the address is as it was given: `(a1)` is where it pointed when the routine was called |
| `z=1`, `c=0` | A flag |
| `cycles<=200`, `cycles<200`, `cycles=58` | Its cycles, from its first instruction to its `rts` (with it; the `bsr` that calls it is the caller's) |
| `keeps=d2-d7/a2-a6` | Registers it must give back as they were |

Text looked for has its zero after it too, as given. With nothing after `=>` a test still says something: that the routine returns, its stack as it was, without an error.

- **Which routine:** a test above a label is that routine's, other comments and blank lines between them. `; test strlen: a0="hi" => d0=2` names it, and stands anywhere (a local label as `strlen.loop`).
- **The same for every test:** `; tests keep: d2-d7/a2-a6` asks it of each test after it in its file.
- **Set up first:** `; tests from: ready` runs the program from its start to the label `ready` first, so that what it sets up (its tables, a pointer to its memory) is there; each test then starts from that moment. Without it nothing of the program has run. An app is tested the same way: loaded as a program, not opened in NovaOS.
- **Errors:** an error in the routine (a division by zero, an illegal instruction, an address error) is told with the line it happened on, and one that has not returned after 2 seconds of the machine's time with the line it was at; a click goes there. A test written wrong says what is wrong with it (`(a1)="x": a1 is not given, so it points nowhere`).
- **What it spoils:** each test that passes lists the registers the routine changed.
- **As you save:** saving a file (Cmd+S, Save All, Alt+S) runs the tests of the program it is part of, quietly, in the background: the status bar says how they went, `✓ 12 tests` in green or `✗ 2 of 12 failed` in red (a click on it shows the tests' messages), and only the tests that failed are in the messages, their lines marked. The program is the one whose tests ran last, if the file is one of its; else, if the file has tests itself, the program in a tab that includes it, or the file. A file of a program without tests runs none. *Build → Run the Tests on Save* turns it off.
- **What the tests ran:** the lines of the tested routines (from a routine's label to the next one that is not a local label) that no test ran are faded in the editor, so a branch none of them goes down shows: `.too_big:` under a test that only gives small numbers. Data in a routine (`dc`, `ds`, `even`) is not counted, nor are the routines no test calls. Run Tests says how much of them the tests ran (`8 of 12 lines were run (66 %)`), and so does the status bar's word, the pointer resting on it. The faded lines keep to their lines as you type, until the tests run again; *Build → Show the Tests' Coverage* hides them.
- **Following one in the debugger:** *Build → Debug the Test* (Shift+Cmd+T), with the caret on a test (or below it, in its routine), starts the machine with the program in the debugger, runs it to where the tests start, and stops at the routine's first instruction, called as the test calls it. F11 steps, F5 runs it to its `rts`, where it stops again and the messages say whether the registers and flags are as the test looks for; Shift+F11 steps back into it.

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
