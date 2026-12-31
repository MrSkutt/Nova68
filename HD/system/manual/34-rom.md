# The system ROM

The system ROM is at $F000 0000 and is written in 68k assembler (`rom/nova68.s`).
It starts the machine, shows a text screen, loads and runs programs, plays tracker songs and offers a small API through `TRAP #1`.

## Start-up

1. The emulator reads the initial SSP and PC from the ROM header. The CPU starts in supervisor mode with SR = $2700.
2. The ROM sets VBR = 0, clears its variables and fills the vector table in RAM.
   All vectors from 2 upwards go to the error screen, except vblank (level 6, $78) and TRAP #1 ($84).
3. Video is set to mode 1 (640 × 360) with the text screen as the bitmap, and the palette is filled in.
4. Vblank is enabled, interrupts are let through (SR = $2000) and the start screen is shown.
5. The ROM asks the file interface for a start-up program (BOOTPATH). If there is one, it is loaded and run, see [Programs](#programs).
6. Otherwise, if the drive has `system/novaos.n68`, the ROM starts [NovaOS](11-getting-started.md#novaos), the desktop, unless Shift is held.
7. Otherwise, and when the program has finished, the ROM shows the [program list](#the-program-list). Without a drive it idles with a blinking cursor and prints what is typed.

## The program list

Without a start-up program the ROM lists the drive: its folders first, then its programs (`.n68`). Up and Down choose (also Page Up, Page Down, Home and End), Return starts a program or opens a folder, and Backspace or Esc goes back up. A program starts in its own folder (SETDIR), so it finds its files beside it, as when it is the start-up program. When it ends, or cannot be started, the list comes back and tells why.

The machine started without a program mounts `HD` as its drive: NovaOS in `system`, the examples in `examples`.

## ROM header

| Offset | Size | Contents |
| --- | --- | --- |
| $00 | L | Initial SSP ($0001 0000) |
| $04 | L | Initial PC |
| $08 | L | `N68R` |
| $0C | L | Version: upper word = major, lower = minor. 0.1 = `$00000001` |
| $10 | L | Address of the system font: 256 characters (Latin-1) × 8 bytes, bit 7 = leftmost pixel |
| $14 | L | First RAM address the ROM does not use ($0010 0000) |
| $18 | – | Reserved (zeros) up to $20 |

## RAM used by the ROM

| Address | Contents |
| --- | --- |
| $0000 0000 – $0000 03FF | The vector table |
| $0000 0400 – $0000 0FFF | The ROM's variables and buffers (internal, may change between versions) |
| $0000 1000 – $0000 20FF | The tracker player's state (internal) |
| $0000 2100 – $0000 FFFF | The supervisor stack, growing down from $0001 0000 |
| $0001 0000 – $0004 83FF | The text screen's frame buffer, 640 × 360 bytes |
| $0004 9000 – $0004 9FFF | The program's blocks from MemAlloc (internal) |
| $0005 0000 – $0009 1FFF | An alert's layout, and what was under a program's (internal) |
| $0010 0000 – | The program: text, data and BSS. Free after that |
| – $07FF FFFF | The program's stack, growing down from $0800 0000 |

## The text screen

80 × 45 characters of 8 × 8 pixels in mode 1. Colours are palette indices, and the default is text 14 on background 0.

- Text is written as UTF-8 and shown with the Latin-1 font, so characters like å, ä and ö just work. Characters outside Latin-1 become `?`.
- Line wrapping is delayed: after the 80th character the cursor stays in column 80 until the next character is written.
- When text goes past the last line, the screen scrolls up one line.
- Control characters: 8 backspace, 9 tab (every 8th column), 10 new line, 12 clear screen, 13 carriage return. Others are ignored.

## Palette

| Index | Contents |
| --- | --- |
| 0–15 | Standard colours: 0 black, 1 dark blue, 2 blue, 3 light blue, 4 cyan, 5 dark green, 6 green, 7 yellow, 8 orange, 9 red, 10 pink, 11 purple, 12 brown, 13 grey, 14 light grey, 15 white |
| 16–231 | A 6 × 6 × 6 colour cube: index = 16 + 36·r + 6·g + b, each step being 51 |
| 232–255 | Grey scale from 8 to 238 in steps of 10 |

## API – TRAP #1

The function number goes in D0 and the result comes back in D0. All other registers are preserved.
An unknown function number gives D0 = −1. Other functions give D0 = 0 unless stated otherwise.

```asm
        include "nova68.i"      ; from sdk/

        lea     hello(pc),a0
        rom     ROM_PRINT       ; moveq #ROM_PRINT,d0 + trap #1
        ...
hello:  dc.b    "Hello, world!",10,0
```

| D0 | Name | In | Out |
| --- | --- | --- | --- |
| 0 | Version | – | D0 = the ROM version |
| 1 | PutChar | D1.L = Unicode character | – |
| 2 | Print | A0 = zero-terminated UTF-8 string | – |
| 3 | Locate | D1.W = column 0–79, D2.W = row 0–44 (clamped) | – |
| 4 | Cls | – | The screen is cleared with the background colour and the cursor goes to 0, 0 |
| 5 | SetColor | D1.B = text colour, D2.B = background colour | – |
| 6 | WaitVbl | – | D0 = the vblank counter after the next vblank |
| 7 | PrintHex | D1.L = value, D2 = number of digits 1–8 | – |
| 8 | PrintDec | D1.L = signed number | – |
| 9 | GetCursor | – | D0 = column << 16 \| row |
| 10 | SetVblHook | A0 = routine or 0 | – |
| 11 | Open | A0 = path, D1 = mode | D0 = handle or error code |
| 12 | Close | D1 = handle | D0 = 0 or error code |
| 13 | Read | D1 = handle, A0 = buffer, D2 = length | D0 = bytes or error code |
| 14 | Write | D1 = handle, A0 = buffer, D2 = length | D0 = bytes or error code |
| 15 | Seek | D1 = handle, D2 = position, D3 = origin (0–2) | D0 = new position or error code |
| 16 | Exit | D1 = exit code | Does not return. D0 = −1 if no program is running |
| 17 | Load | A0 = path, A1 = buffer, D1 = at most this many bytes | D0 = bytes read or error code |
| 18 | MusicPlay | A0 = .n68s song in RAM (a tracker's, or a register stream), or an MP3's `N68P` header (the host plays it into the stream), D1 ≠ 0: start again at the end | D0 = 0, or −22 if it is not a song |
| 19 | MusicStop | – | The song's voices are released |
| 20 | MusicPos | – | D0 = position << 16 \| row, or −1 if no song is playing |
| 21 | GetChar | D1 = 0: return at once, ≠ 0: wait for a key | D0 = the next typed character (Unicode), 0 = none |
| 22 | Run | A0 = a program's path from the drive's top | The program starts instead of the caller; returns only if it is not there (D0 = the error) |
| 23 | GfxCanvas | A0 = the pixels (a byte each), D1 = bytes a line, D2 = width, D3 = height | What the drawing calls draw on; the clip all of it |
| 24 | GfxClip | D1, D2 = the top left, D3, D4 = the bottom right (not included) | Drawing is cut to it (within the canvas) |
| 25 | GfxFill | D1 = x, D2 = y, D3 = width, D4 = height, D5 = colour | A filled rectangle |
| 26 | GfxFrame | The same | A frame a pixel wide |
| 27 | GfxText | A0 = UTF-8 text, D1 = x, D2 = y (its letters' top), D3 = colour, D4 = style | D0 = x after it |
| 28 | GfxTextWidth | A0 = UTF-8 text, D1 = style | D0 = its width in pixels |
| 29 | GfxPicture | A0 = the pixels (a byte each, 0 see-through), D1 = x, D2 = y, D3 = width, D4 = height | The picture drawn |
| 30 | GuiButton | A0 = its label, D1 = x, D2 = y, D3 = width, D4 = height, D5 = 1 the default (or pressed), 0 not | NovaOS's button |
| 31 | GuiTheme | A0 = eight colours, or 0 | D0 = the theme's address |
| 32 | GuiSegments | A0 = the labels one after another (each ending with 0, an empty one after the last), D1 = x, D2 = y, D3 = each one's width, D4 = height, D5 = the one chosen (−1 none) | D0 = how many; the one at a point is (its x − x) / D3 |
| 33 | GuiCheckbox | A0 = its label, D1 = x, D2 = y, D5 ≠ 0 ticked | D0 = its width with the label (a box 12 × 12, then the label) |
| 34 | GuiSlider | D1 = x, D2 = y, D3 = width, D5 = its value 0–1000 | A track and a knob, 14 high; the value at a point is (its x − x − 5) × 1000 / (width − 10) |
| 35 | GuiField | A0 = its text, D1 = x, D2 = y, D3 = width, D4 = height, D5 = the cursor before that letter (−1 none) | A field to type in, its text cut to it, drawn from a letter far enough on that the cursor is in sight |
| 36 | GuiListRow | A0 = its text, D1 = x, D2 = y, D3 = width, D4 = height, D5 = 0 plain, 1 chosen, 2 a stripe | A list's row |
| 37 | GuiStepper | A0 = its text, D1 = x, D2 = y, D3 = width, D4 = height | The text between < and > (each end as wide as it is high, a line inside it, to press) |
| 38 | GuiHit | D1 = x, D2 = y, D3 = width, D4 = height, D5, D6 = a point | D0 = 1 if the point is in the rectangle, 0 if not |
| 39 | LoadAt | A0 = a program's path, A1 = where (even), D1 = the room there | D0 = how much of the room it takes (text, data and BSS), or an error; the program moved to run there, as a part of the caller ([Apps](36-apps.md)) |
| 40 | FormDraw | A0 = a form (`.form`), A1 = its values (a long for each control's id, from 1) or 0, D1 = the id of the field with the cursor, or 0 (its upper word: the cursor before letter n − 1, 0 after its last) | Its controls drawn on the canvas, with their values: a text (0: the form's), ticked, the segment or option chosen, the slider's 0–1000, a list's or a popup's (below); then the menus of the popups that are open, over the rest ([Apps](36-apps.md)) |
| 41 | FormHit | A0 = a form, A1 = its values (for its lists and popups), D1, D2 = a point | D0 = the id of the control there (the last, of those with an id; an open popup's menu first), 0 none; in its upper word the part: the segment or option, the slider's value there, a stepper's side ($FFFF its <, 1 its >), a list's item ($FFFF none there; $8000 + the first to show, on its scroll bar), a popup's item in its menu ($FFFF the popup itself) |
| 42 | FormFind | A0 = a form, D1 = an id | D0 = its control (its record: `CTL_X` …), or 0 |
| 43 | GfxCanvasGet | D1 = 0, 1, 2 or 3 | D0 = the canvas's pixels (its top left), its bytes a line, its width or its height, as GfxCanvas set them: to draw on it directly, or with the blitter (an app's window, say) |
| 44 | MusicMute | D1 = the channels not heard (bit *n*: channel *n*), 0 all | The song plays on, those channels silent (their volume 0) from the next tick; it lasts while songs are played, until a program starts. NovaOS's tracker mutes and solos so. D0 = 0 |
| 45 | MusicSpeed | D1 = speed 1–31, D2 = tempo 32–255 (0: as it is) | The song playing (a tracker's) goes on at them from the next tick, as the effect Fxx sets them. NovaOS's tracker's Speed and Tempo do it while it plays. D0 = 0 |
| 46 | Alert | A0 = the message, A1 = the buttons, A2 = a title or 0, D1 = the icon | A message box, waited on (below). D0 = the button pressed, 1 the first |
| 47 | AlertDraw | D1, D2 = where, D3 = the button pressed (0 none), D4 = 1 without its edge | The last alert's box drawn on the canvas, for what shows alerts instead (AlertHook). D0 = 0 |
| 48 | AlertHit | D1, D2 = a point in the last alert's box | D0 = its button there, 0 none |
| 49 | AlertHook | A0 = a routine, or 0 | Alerts shown by it instead of the ROM: it is called with A0 = the alert's layout (`AL_W`, `AL_H` its box, `AL_COUNT` its buttons) and answers D0 = the button. NovaOS's shows its apps' alerts in windows; a program started clears it |
| 50 | MemAlloc | D1 = bytes (−1: the most there is), D2 = `MEM_CLEAR` or 0 | A block of memory (below). D0 = its address, on 16 bytes, or 0 if there is not room; with D1 = −1 the most there is in one block |
| 51 | MemFree | A0 = a block MemAlloc gave | Its memory free again. D0 = 0, or −1 if it is not one |
| 52 | MemHook | A0 = a routine, or 0 | Memory given by it instead of the ROM: it is called with D0 = 0 for MemAlloc (D1, D2) and 1 for MemFree (A0), and answers as they do. NovaOS's gives its apps theirs; a program started clears it |
| 53 | FormText | A0 = a form, D1 = an id, A1 = a text | That control's text, in place of the form's: for segments, options, a list or a popup its items, each ending with 0, an empty one after the last. Not copied: it is read where it is, each time. D0 = 0, −1 if there is no control with that id |
| 54 | GuiRadio | A0 = its label, D1 = x, D2 = y, D5 ≠ 0 chosen | D0 = its width with the label (a round button 12 × 12, then the label) |
| 55 | GuiPopup | A0 = the text chosen, D1 = x, D2 = y, D3 = width, D4 = height | A popup: a button with the text at its left and ▾ at its right |
| 56 | GuiProgress | D1 = x, D2 = y, D3 = width, D4 = height, D5 = how far, 0–1000 | A bar, filled so far |
| 57 | AppWindow | D1 = a window's number of the app's own (1–15), D2 × D3 = its contents' size, A0 = its title (the app's text, read each time it is drawn) or 0, D4 = 1 the app's other windows wait while it is open | In NovaOS, for an app: a window of its own, in front (in front again, as it is asked now, if it is open). D0 = 0, −1 without NovaOS or a window free ([Apps](36-apps.md)) |
| 58 | AppWinClose | D1 = a window's number of the app's own, 0: all of them | That window closed (0: the app ends). D0 = 0, −1 if it has none so |
| 59 | AppWinHook | A0 = a routine, or 0 | An app's own windows opened by it: called with D0 = 0 for AppWindow (D1–D4, A0) and 1 for AppWinClose (D1). NovaOS's; a program started clears it |
| 60 | GuiFieldKey | A0 = a field's text (UTF-8), D4 = its room (bytes, its 0 too), D5 = its cursor (letters; −1 its end), D1–D3 a key as `EV_KEY` gives it | The key done to the field: a letter typed goes in at the cursor; Left and Right move it (Cmd: to the start, the end), Home and End too; Backspace and Delete take the letter before it, after it away (Cmd+Backspace: all before it); Cmd+V pastes the clipboard's first line at it, as much as there is room for; Cmd+C copies the whole text, Cmd+X cuts it. D0 = the cursor after it, bit 16 (`GFK_CHANGED`) set when the text changed; −1 when the key is not a field's (Return, Esc, Tab, Up, Down, Cmd with another …), for the program to do. NovaOS's apps' fields and Basic's forms use it |
| 61 | GuiFieldHit | A0 = a field's text, D1 = its x, D2 = a press's x, D3 = its width, D5 = its cursor as GuiField was given it (−1 none) | D0 = the letter the press is before (the nearer side of the one it is on; its letters' count past the last), the field taken as GuiField draws it: the cursor put where the field is pressed |
| 62 | FontText | A0 = UTF-8 text, A1 = a font (an `.n68f`), D1 = x, D2 = y (its letters' top), D3 = colour, D4 = style (`STYLE_BOLD`) | The text drawn with the font on the canvas, cut to its clip, each letter its own width (as the editor's Font Editor shows it); a letter the font lacks as its `?`. D0 = x after it |
| 63 | FontTextWidth | A0 = UTF-8 text, A1 = a font, D1 = style | D0 = its width, as FontText draws it |
| 64 | ConsoleFont | A0 = an 8 × 8 font (an `.n68f`: 8 rows, a byte each, every letter 8 wide), or 0 | PutChar, Print and the rest draw its letters from now on (those it lacks, and with 0 all, the ROM's). D0 = 0, −1 if it is not 8 × 8. A program started has the ROM's |
| 65 | MusicSync | D1 = 0: the song's markers (the effect `Sxx`), 1–255: the notes of that instrument, `SYNC_PAD` + 1–16: those of a drum kit's pad | D0 = how many so far in the upper word (a new one when it has changed), and in the lower the last marker's xx, or the last note × 256 + its volume (0–64); 0 when there has been none. For a picture that goes with the music: ask once a frame |
| 66 | GuiFont | A0 = a font (an `.n68f`) at most 10 rows high, or 0 | The text of the controls, GfxText and GfxTextW are its letters from now on, as FontText draws them (a lower font in the middle of the 10 rows); a letter it lacks as near as it has (– as -, … as three of its full stops), else its `?`. Code's text (style bit 1, each letter 6 wide) stays the ROM's, and so does a control's label too wide for its place in the font (a button's, a stepper's between its ends, and all of a row of segments if one of them is): a program laid out for the ROM's letters is whole in a look with wider ones. NovaOS gives it the font its look names. D0 = 0, −1 if it is no such font. A program started has the ROM's |
| 67 | PrintAsk | D1 = the printout's pages (0: not known), D2 = the page shown (0: none), A1 = 0, or six bytes for what is chosen | Print's sheet, asked before a printout is sent (ROM 0.21). In NovaOS it opens a sheet in the middle of the screen and waits: the printer (a list of the four, by the names on them), the pages (all, the one shown where D2 says which, or from one to another), the copies, the paper (for pins), which way the page lies (with A1 = 0; a program that draws its pages sees to that itself), and Preview beside Print: D0 is 1 then too, and what is sent next is shown and not printed (`PRN_PREVIEW`), with nothing for the program to do about it. D0 = 1: print (Print, Return), 0: do not (Cancel, Esc). The printer, the paper and the way chosen are set (HOST_PRNPAPER). With A1 = 0 the printer prints the pages and copies chosen of what is sent next (HOST_PRNPAGES): the program prints as it always did. With six bytes at A1 they are written there as words, the first page, the last (0: to the end) and the copies, and the program prints those itself (a program that draws its pages, as Folio does). Without NovaOS nothing is asked: 1, all of it once |
| 68 | PrintHook | A0 = what shows Print's sheet, or 0 | NovaOS's: it is called with PrintAsk's registers and answers D0. A program started has none |
| 69 | GuiShape | D1 = 0 round corners, 1 square ones, 2 square and raised, D2, D3 = the light and the dark colour of raised ones | The controls' boxes from now on (ROM 0.22): buttons, segments, steppers, popups, checkboxes, a slider's knob. Raised: inside the edge of what has a button's face a line in D2 along the top and the left, one in D3 along the foot and the right. NovaOS gives it as its theme has them (`controls`), for its apps too. Any other D1 changes nothing. D0 = the shape before. A program started has round ones |

- **Drawing and controls (23–38, 54–56)** draw as NovaOS does, with its proportional font (10 rows a letter, UTF-8, or the font GuiFont gave; style bit 0 bold, bit 1 each letter 6 wide), on a canvas: a picture in memory, a byte a pixel, which is the text screen until a program gives another. They are for programs and for NovaOS's apps, so that these look like NovaOS. The controls' colours are the theme's eight palette indices (`TH_TEXT`, `TH_TEXTDIM`, `TH_ACCENT`, `TH_ONACCENT`, `TH_BUTTON`, `TH_EDGE`, `TH_WINDOW`, `TH_SHADE` in `nova68.i`), NovaOS's by default: a program with its own palette gives its own with GuiTheme.
- **WaitVbl** uses `STOP` and sets the interrupt mask to 0 until the call returns. It must not be called from an interrupt routine, and vblank must be enabled in IRQ_ENABLE.
- **The file functions** go straight to the file interface. Modes and error codes are in [The system, the timer and files](26-system.md).
- **SetVblHook:** the routine is called with `JSR` from the ROM's vblank routine after the interrupt has been acknowledged, and ends with `RTS`. All registers are saved around the call.
- **Alert** is a message box, as NovaOS draws its own: the message (UTF-8; a line feed starts a new line, a line too wide for the box is wrapped at a space), a title in bold above it, an icon at the left (`ALERT_INFO`, `ALERT_WARNING`, `ALERT_QUESTION`, `ALERT_ERROR`, or `ALERT_NONE`), and up to four buttons at the bottom right, given as `"Save|Don't Save|Cancel"` (0 or `""`: OK). The first is the default, at the right, on the accent; Return answers it, Esc the last, a click any. The call waits until one is chosen. A program's is drawn in the middle of the canvas (the text screen, unless it gave another), what was under it put back after; with no theme of its own given, in the ROM's palette's colours. In NovaOS an app's is a window of NovaOS's, its app's name its title, while the app waits (see [Apps](36-apps.md)).
- **MemAlloc** gives a program memory while it runs, so that it need not lay out its free RAM itself: a block from the top of its free RAM down, under the stack's last megabyte, so that the RAM right after its BSS stays as free to use as before (a program that uses both keeps what it takes there below the blocks). Freed blocks are given again; up to 512 at once. Its blocks are gone when it ends, a program started has none. In NovaOS an app's come from the apps' memory, and are freed when its window closes (see [Apps](36-apps.md)).

## Programs

A program is an `.n68` file with the same layout as an Atari TOS PRG. So rmac (`-p`), vasm (`-Ftos`), vlink, vbcc and gcc for the Atari can build programs directly:

```sh
rmac -p -m68040 -i sdk -o hello.n68 hello.s
vasmm68k_mot -Ftos -m68040 -quiet -I sdk -o hello.n68 hello.s   # the same with vasm
```

| Offset | Size | Contents |
| --- | --- | --- |
| $00 | W | `$601A` |
| $02 | L | Size of the text |
| $06 | L | Size of the data |
| $0A | L | Size of the BSS |
| $0E | L | Size of the symbol table (skipped) |
| $12 | 2 × L | Reserved |
| $1A | W | 0 = there is a relocation table, otherwise the program runs without relocation |
| $1C | – | Text, data, symbols and finally the relocation table |

The relocation table starts with the offset of the first long to relocate (0 = none). Then there is one byte per long: the distance to the next one, where 1 means "move on 254 bytes" and 0 ends the table.

**Loading.** Text and data are read to $0010 0000, the BSS is cleared and the table's longs get the load address added.

**Start.** The program starts in supervisor mode with:

| Register | Value |
| --- | --- |
| SR | $2000, interrupts enabled |
| A0 | The load address, $0010 0000 |
| A1 | The first free address after the BSS (even) |
| SP | $0800 0000, the end of RAM |
| D0–D7 | 0 |

**End.** The program ends with `RTS` (exit code in D0) or with Exit (function 16). The ROM then restores the vectors, the video and the interrupts, clears the screen and prints "Program exited with code *n*."

**Load errors** are shown on the text screen, for example "Could not start prog.n68: file not found". Two error codes come from the ROM itself: −20 not a Nova 68 program and −21 the program does not fit in RAM.

**A program that starts another (Run).** Function 22 ends the program that calls it and starts the one at A0, in its own folder, as the program list would. The caller becomes the *shell*: when the other one ends, or cannot be started, the ROM loads the caller again and starts it with D0 = 1 and D1 = the other's exit code, or D0 = 2 and D1 = its load error. (Anything it wants to keep across must be in a file: it starts afresh.) This is how [NovaOS](11-getting-started.md#novaos) starts programs and comes back after them. The machine is reset between them, as after any program: no sprites, tile layers, line list or scroll are left over. If the shell itself ends, the ROM goes back to the program list.

## The tracker player

The ROM plays songs from the tracker in AMOS Like Basic, converted to `.n68s` (see [Songs and the tracker player](35-songs.md)). The song is read into RAM, for example with Load, and started with MusicPlay:

```asm
        lea     songfile,a0
        move.l  a5,a1                   ; free RAM
        move.l  #4*1024*1024,d1
        rom     ROM_LOAD
        move.l  a5,a0
        moveq   #1,d1                   ; loop
        rom     ROM_MUSICPLAY
```

**How it works.** The player is 68k code in `rom/music.s` and follows the tracker in AMOS Like Basic function by function:
- **Timer:** it is run by the timer on level 5 at the song's tempo (TIMER_TEMPO) with audio sync, so everything it writes to the sound chip is heard on the tick's sample.
- **Arithmetic:** pitch, volume, envelopes and pan are computed in the FPU, as AMOS Like Basic does with doubles.
- **Voices:** channel *c* plays on the sound chip's voice *c*. Voices above the song's channels are free for the program.
- **While the song plays** the player uses the timer, vector $74 and level 5 in IRQ_ENABLE. The program must not change them meanwhile.
- **Where it starts:** at the position and row the song's header says ($2C and $2E, 0 and 0 in a song as it is converted); NovaOS's tracker plays from its cursor so, the whole song in memory. The song is read as it plays, so a pattern's cells changed in memory are heard the next time the player reaches them.

**Effects.** All the tracker's effects work; what each does is under [The effects](11-getting-started.md#the-effects):
- **ProTracker:** 0–F, E0–EE.
- **The tracker's own:** G, H, I, J, K, L, P, R, T, V and W.
- **Also:** the volume column, wave tables, point envelopes for volume and pan, fade-out, and LFOs and echo in time with the song.

**Not yet:** EFx (ProTracker's "invert loop") and the GHOST mode's Q.

**Compared with AMOS Like Basic.** `tools/AlbCompare songs` plays all the songs from AMOS Like Basic in both and compares them sample by sample:
- **Bit for bit:** songs and channels whose instruments have values that fit 16.16 exactly match bit for bit.
- **The rest:** they differ by at most about 3·10⁻³. That comes from PWM and LFO rates such as 0.7 Hz being rounded in the registers.

## The error screen

An unhandled exception prints a line in white on red and stops the machine:

```
*** Exception 4 (illegal instruction) at $00100000 ***
```

Vectors 2–11 get names: bus error, address error, illegal instruction, zero divide, CHK, TRAPV, privilege violation, trace, line A and line F.

## Building

The ROM is built with rmac as part of `dotnet build` (Nova68.Core) when the source files have changed:

```sh
rmac -fr -m68040 -i../sdk -o nova68.rom nova68.s
```

- **Committed ROM:** the built `rom/nova68.rom` is committed, so an assembler is only needed when you change the ROM.
- **If rmac is missing** the build gives a warning and uses the committed file.
- **vasm:** the source also works with vasm, through `dotnet build -p:RomAssembler=vasm`.
