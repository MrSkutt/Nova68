# The system, the timer and files

## Interrupts and the frame counter

The system registers turn interrupts on and off and count frames. A program that wants its own vblank routine puts it at vector `$78` and sets bit 6 of `SYS_IRQ_ENABLE`; one that is happy with the ROM's gives it a hook instead:

```asm
        lea     every_frame,a0
        rom     ROM_SETVBLHOOK                  ; called on each vertical blank
        ; …
every_frame:
        addq.l  #1,ticks                        ; keep every register it uses
        rts
```

## The timer

The timer interrupts on level 5 with a period counted in audio samples, so music driven by it stays exactly in time with the sound. With `TIMER_SYNC` the sound waits at the tick's sample until the interrupt is acknowledged, so what the routine writes to the sound chip is heard right on the tick. `SYS_TIMER_TEMPO` sets the period from a ProTracker tempo. The tracker player uses it; while a song plays, it is the player's.

## Files

The drive is the program's folder on the computer. The ROM's file calls (`ROM_OPEN`, `ROM_READ`, `ROM_WRITE`, `ROM_SEEK`, `ROM_CLOSE`, `ROM_LOAD`) are the easy way to it; they use the host interface underneath.

A file written over (`MODE_WRITE`) is the old one until it is closed: what is written goes beside it, and takes its place at `ROM_CLOSE`. So look at what both calls answer: on a full drive `ROM_WRITE` may say that all was written, and `ROM_CLOSE` then gives a negative number (−5) and leaves the old file as it was. A program that ends without closing its files has them closed by the machine.

```asm
        lea     name,a0
        lea     buffer,a1
        move.l  #65536,d1                       ; at most
        rom     ROM_LOAD                        ; → D0 = bytes, or a negative error
        tst.l   d0
        bmi     not_found
        ; …
name:   dc.b    "level1.dat",0
```

### System registers – $FF00 0000

| Offset | Name | Size | Access | Description |
| --- | --- | --- | --- | --- |
| $00 | SYS_ID | L | R | `$4E363801`: "N68" + version 1 |
| $10 | IRQ_PENDING | L | R / W1C | Bit *n* = an interrupt on level *n* is pending. Write 1 to a bit to acknowledge it |
| $14 | IRQ_ENABLE | L | RW | Bit *n* = level *n* may reach the CPU. Bit 0 is unused |
| $18 | FRAME_COUNT | L | R | Frames since reset |
| $20 | TIMER_CTRL | L | RW | Bit 0 = timer running, bit 1 = audio sync, bit 2 = first tick at once on start. When bit 0 goes from 0 to 1 the counter restarts |
| $24 | TIMER_PERIOD | L | RW | The period in audio samples (48 kHz), 16.16 fixed point, at least 1. Applies from the next tick. 960 after reset |
| $28 | TIMER_TICKS | L | R | Ticks since the timer was started |
| $2C | TIMER_TEMPO | L | RW | ProTracker tempo (integer). Sets the period to the sample rate / (tempo · 0.4), computed exactly as AMOS Like Basic does. Reads as 0 when the period was written directly |
| $30 | RESET | L | R | How the machine last started: 0 switched on, or a hard reset (Shift+F12, the memory cleared); 1 a reset (F12, the memory as it was). NovaOS opens its saved desktop at 0, and the windows as they were at 1 |
| $34 | IDLE_COUNT | L | R | The CPU's cycles spent waiting in `STOP` for an interrupt since reset, counting on (it wraps after 43 seconds of waiting). The CPU runs 100 million cycles a second, so what it did in a time is that time's cycles less what this counted in it: interrupt routines included, wherever they came |

#### The timer

The timer interrupts on level 5 (vector $74). It counts in audio samples rather than CPU cycles, so music played from the timer stays exactly in time with the sound.

- **The tick counter** works like the tracker in AMOS Like Basic: for each sample a counter goes down by 1, and when it reaches 0 or below there is a tick and the period is added.
- **The first tick** therefore comes ⌈period⌉ − 1 samples after the start, and tick *k* comes ⌈*k* · period⌉ − 1 samples after the start.
- **Fractional periods** keep time without drifting. ProTracker tempo *T* gives *T* · 0.4 ticks per second, i.e. a period of 120 000 / *T* samples. Tempo 125 gives 960 and tempo 128 gives 937.5.
- **Audio sync (bit 1):** when the timer ticks, audio rendering stops at the tick's sample until level 5 is acknowledged in IRQ_PENDING. Everything the interrupt routine writes to the sound chip before the acknowledgement is heard exactly on the tick's sample, however long the routine takes. So acknowledge last in the routine.

Interrupts are level triggered. An interrupt stays pending until it is acknowledged in IRQ_PENDING, so an interrupt routine must acknowledge before `rte`:

```asm
vbl:    move.l  #$40,$ff000010      ; acknowledge level 6
        rte
```

### File and host interface – $FF05 0000

A folder on the host computer is mounted as a drive. The program writes the arguments and then the command, and the result is in HOST_RESULT straight away. Negative results are error codes.

| Offset | Name | Size | Access | Description |
| --- | --- | --- | --- | --- |
| $00 | HOST_CMD | L | W | The command. It runs when the register is written |
| $04 | HOST_ARG0 | L | RW | Argument 0 |
| $08 | HOST_ARG1 | L | RW | Argument 1 |
| $0C | HOST_ARG2 | L | RW | Argument 2 |
| $10 | HOST_RESULT | L | R | Result of the last command |
| $14 | HOST_ARG3 | L | RW | Argument 3, for the commands that take one (SONG's tune). 0 again after every command, so the ROM's calls, which set the first three, never pass one by mistake |

| Command | Name | ARG0 | ARG1 | ARG2 | Result |
| --- | --- | --- | --- | --- | --- |
| 1 | OPEN | Path (UTF-8, zero-terminated), or `tcp://host:port`, `tls://host:port`, `link://name`, `link://server/name?4` | Mode | – | Handle 1–16 (a file, or a connection: see [Connections over the net](#connections-over-the-net) and [The link cable](#the-link-cable)) |
| 2 | CLOSE | Handle | – | – | 0, or an error: what was written could not be kept (the drive is full), and a file written over is as it was |
| 3 | READ | Handle | Buffer | Length | Bytes read, 0 at end of file |
| 4 | WRITE | Handle | Buffer | Length | Bytes written |
| 5 | SEEK | Handle | Position (signed) | 0 start, 1 current, 2 end | New position |
| 6 | BOOTPATH | Buffer | Buffer size | – | Length of the start-up program's path, 0 = none |
| 7 | DIRENTRY | Folder ("" = the top) | Index | Buffer (64 bytes) | Entry n of a folder on the drive: the folders first (`name/`), then the `.n68` programs, each in alphabetical order; hidden entries and `bin`/`obj` are left out. The length, 0 when there are no more |
| 8 | SETDIR | Folder ("" = the top) | – | – | The current folder: relative paths start there, paths starting with `/` at the top. 0, or an error if it is not a folder. The ROM sets it to a program's folder before starting it, so a program finds its files beside it |
| 9 | DIRINFO | Folder ("" = the top) | Index | Buffer (64 bytes) | Entry n of a folder, every file in it, for a file manager: the folders first (`name/`), then the files, each in alphabetical order; hidden entries and `bin`/`obj` left out. The buffer: the size (long, −1 for a folder), the time it was last changed (long, local time as seconds since 1970), then the name, UTF-8 and zero-terminated, at most 55 bytes: a longer one is given as its start, a mark and its extension (`A_very_long_na~3f0c.sid`), and the file is opened, moved and copied by that. The name's length, 0 when there are no more |
| 10 | TIME | 0, or a buffer (5 bytes) | – | – | The computer's clock, the local time: hours << 16 \| minutes << 8 \| seconds. With a buffer, the date in it: the year (word), the month, the day and the day of the week (0 = Sunday) |
| 11 | MKDIR | Path | – | – | A new folder, in a folder that is there. 0 |
| 12 | RENAME | Path | New path | – | A file or a folder renamed, or moved when the new path is in another folder. Nothing is replaced: a new path that is taken gives −9. 0 |
| 13 | COPY | Path | The copy's path | – | A file copied, or a folder with everything in it. Nothing is replaced (−9), and a folder cannot be copied into itself (−6). 0 |
| 14 | DELETE | Path | – | – | A file, or a folder with everything in it, deleted for good (NovaOS moves things to its Trash, the hidden folder `.trash` at the top, and only deletes when it is emptied). 0 |
| 15 | BUILD | A source (`.bas` or `.s`) | Buffer (256 bytes) | – | The program beside it (the same name, `.n68`) built from it, unless it is newer than the source: 0 when it is ready, 1 while it is being built. The build happens as the frame goes on, so a program waits a frame (`ROM_WAITVBL`) and asks BUILT |
| 16 | BUILT | – | – | – | The last BUILD: 1 while it is being built, 0 when it is built, −10 when the source has errors. Then the buffer holds the first error's line (long, 0 if it is not in the source itself) and the errors as text, a line each (`Line 12: …`), zero-terminated |
| 17 | SONG | A song | Buffer | Its size | The song as an `.n68s`, the ROM player's format, into the buffer: an `.n68s` as it is, and a tracker song (`.amostrk`, its samples found beside it or in the folders above), a ProTracker module (`.mod`) or a FastTracker 2 module (`.xm`) made one, or a YM or SID song (`.ym`, `.sid`) made a register stream (ARG3: the tune of a SID with several, from 1; 0 its own first); an MP3 (`.mp3`) the host decodes itself, and an SNDH (`.sndh`) it plays on an Atari ST of its own (ARG3 its tune), and gives an `N68P` header with room for its ring after it (32 832 bytes; with a smaller buffer only its length, and nothing opened). As much as fits is copied; the answer is the whole length, so more than the size means it did not all fit. −22 if it is not a song that can be read. NovaOS's player and Basic's `TRACK LOAD` use it |
| 18 | CLIPPUT | Text | Its length | – | Onto the clipboard, which the host keeps for every program (and through a reset): NovaOS's editor cuts and copies there. The computer's clipboard gets it too, as UTF-8 text |
| 19 | CLIPGET | Buffer | Its size | – | The clipboard into the buffer, as much as fits; the answer is its whole length. It is the computer's text, if it has some (its lines ending with LF), unless that is what the machine put there: then the bytes as they were put |
| 20 | APPLOADED | An app's path | Where it was loaded | – | NovaOS tells the host where it has loaded an app, so that the editor's debugger finds the app's lines there (it may stop the machine just after, before the app runs). 0 |
| 21 | SONGINFO | A song | Buffer | Its size | What the song's file says about itself, a line each (UTF-8): its kind, and its title, author, comment, year, the tracker it was made with, its instruments' or samples' names (an MP3's ID3 tags, its length and its rate), as the file has them. The answer is its whole length; −22 if it is not a song. NovaOS's player shows it |
| 22 | SOUNDPLAY | A sound's `N68P` header | 1: start again at its end | – | The host plays the sound into the sound chip's stream, which the program has set up on its ring first (16-bit stereo, at its rate): it fills the ring now, and each half again as soon as the chip has played it, with no work for the CPU. 0. The ROM's MusicPlay does it all |
| 23 | SOUNDPOS | Its handle | – | – | The frame playing, from its start; −1 once it has ended (not to start again) |
| 24 | SOUNDSTOP | Its handle | – | – | Its ring no longer filled, its decoder closed. 0. MusicStop, and a program started, do it |
| 25 | TRACKREAD | A tracker song (`.amostrk`), a module (`.mod`, `.xm`), or "" for a new one | Buffer | Its size | The song as the image NovaOS's tracker edits (`N68T`, see [Songs](35-songs.md#novaoss-tracker-the-image)), as much as fits; the answer is its whole length (about 17 MB at most: `TRK_SIZE`), −22 if it is not a song the tracker can read. A module is read as the editor's tracker reads one, a new song: its samples are its instruments, named `Samples/module/01 name.wav`, and the host keeps them until the song is saved |
| 26 | TRACKWRITE | A path (`.amostrk`; another, −6) | An image | – | The image's song saved there as an `.amostrk`: its title, speed, tempo, channels, order list and patterns from the image, all the rest (its instruments …) as the song had it; a module's samples, read with it, beside it as WAV files where the song names them (one there already is left); beside it the `.n68s` for programs, as the editor's tracker writes it. 0 |
| 27 | TRACKSONG | An image | Buffer | Its size | What the image asks to be heard (`TRK_PLAY`: the song from a position and a row, a pattern from a row, a position alone from a row, or a note) as an `.n68s` for MusicPlay, its samples found beside the image's file; the whole song, its header saying where to start, so that its patterns are the image's, a pattern for a pattern. With bit 0 of `TRK_PLAYFLAGS` it goes over the song in the buffer, playing, only if that is laid out the same (its header the same up to where it starts), so that the player reads on: an instrument changed is heard from its next note; −11 if it is not. The answer is its whole length, −22 if it cannot be played here (a song for the YM chip) |
| 28 | TRACKINSTS | An image (room for `TRK_SIZE`) | A tracker song | – | That song's instruments the image's (in its JSON, their names at `TRK_NAMES`); the answer is the image's new length, −22 if it is not a tracker song |
| 29 | TRACKINSTGET | An image | An instrument (from 1) | A block (`IP_SIZE`) | The instrument's parameters into the block, as `IP_…` in `nova68.i` has them (words: its wave, volume, pulse width, envelope, filter, vibrato, pan, second oscillator, its two LFOs, its echo and its fade-out; its volume and pan envelopes drawn with points, `IPE_…`; its table, `IPS_…` a step; its sample: its file as a path on the drive, its note and loop, and as found its length, rate and loudness, `IP_S…`), and its name; its sample looked for from the song's folder (or the drive's top for a song not saved yet). 0 |
| 30 | TRACKINSTSET | An image (room for `TRK_SIZE`) | An instrument (0: a new one) | A block | Those of the block's parameters that differ from the instrument's given it, the rest of it kept as it was (a sample chosen is kept as its path from the drive's top, its loop from its start), and a table's steps that did not change as they were written; an envelope turned on is made as the editor's tracker makes one (the volume's from the ADSR); 0 makes a new one after the last, as the editor's tracker does (the block not looked at). The answer is its number |
| 58 | TRACKMAKE | An image (room for `TRK_SIZE`) | A 303's line or a drum groove, a block of `TMB_SIZE` bytes (`TMB_…`, `TML_…`, `TMG_…` in `nova68.i`) | What to do (`TMK_…`); ARG3 its value | What NovaOS's tracker's 303 Line and Drum Groove ask of the host: a line by chance or a part of it, a groove's volumes, the ready-made ones and one's own by their place in the list, what a pattern of the image has, whether it has the block as it is, the block put in it (its instrument the library's if the song has none; −9 if other notes are there), kept on the drive (`/system/Tracker Lines.json`, `Tracker Grooves.json`) or forgotten. The answer is what `nova68.i` says at each |
| 59 | SAY | A speech block (`SPK_SIZE`): the words (`SPK_TEXT`, UTF-8, and `SPK_LENGTH`), and the voice as 16.16, 0 for the default: `SPK_PITCH` (Hz, 110), `SPK_SPEED` (1), `SPK_THROAT` (1), `SPK_MELODY` (1, below 0 none); `SPK_VOICE` `SPK_ELEANOR` (1) is a modern voice, with only a speed: asked with `SPK_LENGTH` 0 she is fetched meanwhile, and 0 answered | Buffer | Its size | The words spoken, as Basic's `SAY` speaks them ([Speech](43-basic-sound.md#speech)), into the buffer as a sound: `[frames.l][rate.l]` and 16-bit mono samples, big endian, at 22 050 Hz, as many frames as fit, ready for a voice (`AUD_SMP_FORMAT` 2). The answer is the speech's whole length in frames (0: nothing to say), −6 if the buffer has no room for its 8 bytes |
| 60 | PACK | A program on the drive (`.n68`) | | | It packed beside it as `name-packed.n68`, as the editor's *Build → Pack the Program* and `tools/pack.cs` pack it ([Packing a program](32-assembler.md#packing-a-program)). The answer is its size, 0 if it would not get smaller (nothing is written), or an error |
| 31 | NETGET | An address (`gemini://…`, `gopher://…`, `ftp://…`; `NET_URL` bytes of room) | Buffer | Its size | The host fetches the page while the program goes on (ARG3: a search's text to send with it, or 0); a new NETGET forgets one still coming. 1, or −12 where there is no net to reach (a web page without the relay: with it the pages come through the server, see below) |
| 37 | PRNWRITE | Bytes for the printer | How many | – | They go to the machine's printer, a 9-pin dot matrix printer as an Epson FX takes it (ESC/P): text (Latin-1, or UTF-8 for it), CR, LF, FF, TAB, BS; SI and DC2 condensed (17 an inch) and not; SO and DC4 wide to the line's end; ESC @ as it starts, ESC E/F bold, ESC 4/5 italic, ESC - n underlined, ESC W n wide, ESC P pica (10 an inch), ESC M elite (12), ESC 0, ESC 2, ESC 3 n and ESC A n the line spacing, ESC J n a feed; ESC K, L, Y, Z and ESC * m graphics (n1 n2 columns, a byte each, bit 7 the top pin; m 5 is 72 an inch, as the pins are apart, m 7 144; graphics of 144 columns an inch or more are struck by a 24-pin head's thinner pins, sharper than 9 pins' and their greys lighter; m 30 a laser printer's own, 300 columns an inch and the byte's 8 rows 1/300 inch apart, each bit one of its dots, with ESC + n the paper on n/300 inch, so 8 after a band: for a page drawn at 300 dots an inch when HOST_PRNPAPER answers `PRN_LASER`; pins strike them where they are, too close to be more than black); ESC r n a colour ribbon's ink (0 black, 1 magenta, 2 cyan, 3 violet, 4 yellow, 5 orange, 6 green; a line printed in each, its colours laid over each other; on a colour laser printer, `PRN_COLOUR`, the ink is a toner, whole dots of it, and ESC < takes the sheet back to its top for the next toner over what is on it: a page is sent a toner at a time, black, cyan, magenta and yellow); ESC ~ n as a printout's very first bytes says its pages are its own: 1 laid out lying (10 inches of line, 8 of page, printed sideways), 0 upright, whatever PRNPAPER's `PRN_LANDSCAPE` is (a page layout program's pages: Folio's; pins then print a lying page's dots a 216th of an inch apart down the paper too). Every page is laid out as the first is: a line that would begin under the 10 inches is the next page's first. The answer is how many it took (16 MB at most a printout) |
| 38 | PRNEND | The printout's name, or 0 ("Printout") | A buffer (256) or 0 | – | What was sent since the last printed: `/Printouts/name.pdf` (name 2 … if it is there), 9.5 × 11 inches a sheet of green-bar fan-fold paper with its tractor holes, each dot round, as the ribbon leaves it; beside it `name.prn`, the bytes, to be printed again. Its path is written into the buffer; the answer is its pages (0: nothing was sent) |
| 39 | PRNOPEN | A printout's `.prn` | A buffer for its sound (`PRN_SOUND` bytes: an `N68P` header and its ring, as SONG gives one, for MusicPlay), or 0 | – | The printout opened to be watched as it prints again (PRNVIEW) and its sound — the pins striking (some 700 blows a second: a rasp, with the case's body under it), the carriage's motor run up and slowed as it is brought back, a knock where it stops, the paper's motor a click a step with its clunk and the paper's rustle; the head heard where it is, left to right — made from the same moments, as it plays. The answer is how long it takes, in milliseconds |
| 40 | PRNVIEW | Pixels (a byte each, NovaOS's colours) | Width << 16 \| height | The moment (ms); ARG3 a line's bytes (0: the width; an app's canvas: GfxCanvasGet's) | The printer then: the paper coming up out of it as far as it is printed, green-bar, its dots as struck by then, the head on its line. The answer is the sheet (from 1) << 16, and $8000 once it is all printed; $4000 with it if its pictures were made for another kind of printer than it is shown on (pins' dots printed close, on a laser printer; a laser printer's own, on pins), and $2000 too where they are a colour laser printer's toners on a laser printer with black alone |
| 41 | PRNPAPER | The paper: 0 green-bar fan-fold, 1 white fan-fold, 2 a laser printer's sheets (8.5 × 11 inches, no holes); + 16 (`PRN_LANDSCAPE`) its pages turned, landscape (laid out 10 × 8 inches, printed sideways, the PDF's pages shown turned); + 32 (`PRN_24PIN`) a 24-pin head: letter quality, in letters of its own (a typewriter's, with serifs) where 9 pins print the ROM's font a dot at a time, printed slower and not as loud; or + 64 (`PRN_LASER`) a laser printer: 300 dots an inch, a sheet at a time (on sheets, whatever the paper), its letters the 24 pins' drawn smooth, a picture's dots whole squares and a colour ribbon's inks greys; or + 96 (`PRN_COLOUR`: both of them) a colour laser printer: the laser printer with four toners, an ink (ESC r n) printed as its toner, the Printer's picture and the PDF in colour; or −1 to ask | – | – | The paper and the head printouts are printed with from now (PRNEND's PDF) and the one watched is shown on, its PDF written again on it; kept in `/system/printer.cfg`. The answer is the paper |
| 42 | PRNSCROLL | How far the paper is pulled back, in 1/72 inch (0: as PRNVIEW shows it) | The view's width << 16 \| height | The moment (ms) | The paper watched pulled back to show what was printed before, kept within the paper (its start at the view's top at most). The answer is as far as it went; PRNVIEW then says the sheet in the middle of the view |
| 63 | PRNPAGES | The first page, from 1 | The last (0: to the end) | The copies, 1 to 99 | Of the printout ended next (PRNEND) the printer prints those pages, that many times: its bytes are cut where it begins its pages as it lays them out (its paper upright or sideways), what set it before them (bold, the pitch, the line spacing, the ribbon) sent first, each copy from a page's top; with no such pages nothing is printed. After that printout all of one is printed once again. It is what NovaOS's Print sheet asks for (PrintAsk in [The system ROM](34-rom.md)); the `.prn` kept is what was printed. With `PRN_PREVIEW` ($100) added to the copies that printout is only looked at: nothing comes in `/Printouts`, its `.prn` is kept in the hidden folder `/system/.preview` (one at a time), and PRNEND gives its path there |
| 66 | PRNPRINT | A preview's `.prn` | A buffer (256 bytes) or 0 | – | The preview printed after all, as any printout: its PDF and its `.prn` in `/Printouts`, the path of the `.prn` there written into the buffer. The answer is its pages; negative if it is not a preview |
| 67 | DIRSTAMP | A folder ("" = the top) | 1: looked at anew, 0: its files' own sizes and times may be up to three seconds old | – | A number, 0 or more, for what DIRINFO tells of the folder now: another one when a file or a folder in it is new, gone, or has another name, size or time. A program that shows a folder asks now and then, and reads it again when the number is not the one it had. Negative if the folder is not there |
| 68 | DRIVEFREE | A buffer (8 bytes) | – | – | The room on the disk the drive is kept on, as two longs: what is free of it, and all of it, in kilobytes (2 TB − 1 KB if there is more). The answer is 0; negative where the computer does not tell, as in a browser |
| 69 | ICONREAD | An Amiga's icon (a `.info` file; a disk's own is `Disk.info`) | A buffer | The most it may be: width << 16 \| height (each 1–128) | The icon's picture, made smaller if it has to be to fit: its width and height, a word each, then its pixels row by row, a long each, `$AARRGGBB` (A 0: see-through). The colours are those of the Amiga's desktop, which an icon has none of its own but: by the icon's revision the first Amigas' (blue, white, black, orange) or the later ones' (grey, black, white, blue); what is around the picture is see-through, and each row is two, as it was seen. The answer is the bytes written; `ERR_NOT_PICTURE` if it is not an icon |
| 70 | COPYSTART | Path | The copy's path, or 0: only counted | A buffer (16 bytes) or 0 | A copy as COPY makes, begun and not yet made: for a program that shows how far a copy is. The buffer gets what there is to copy, as DIRSIZE tells it: the files, the folders, their bytes and their kilobytes (here every file, those DIRINFO leaves out too). The answer is 0, or COPY's errors (`ERR_EXISTS` if the name is taken). One copy at a time: one begun before and not ended is stopped |
| 71 | COPYSTEP | The most bytes to copy now | A buffer (16 bytes) or 0 | A buffer (64 bytes) or 0 | The copy begun goes on, so many bytes of it. The first buffer gets four longs: the files done, the files in all, the bytes done, the bytes in all; the second the name of the file at hand. The answer is 1 if there is more, 0 when all of it is copied, or an error (and the copy is stopped, as by COPYSTOP). A program calls it each frame, and draws its bar between |
| 72 | COPYSTOP | – | – | – | The copy begun is ended, and what was made of it (the file, or the folder with all in it) removed |
| 73 | FLOPPYINFO | A buffer | Its size | – | What the host's real disk drive is on ("Greaseweazle F1, firmware 1.6"), and its length. `ERR_NOT_FOUND`: none is plugged in; `ERR_BAD_CMD`: this host has none (a browser) |
| 74 | FLOPPYREAD | A folder | 0: for the disk's image; 1: the disk is shown there | – | The disk in the real drive begins to be read, in the background: a PC's of 720 KB or 1.44 MB, an Atari ST's, an Amiga's. All of it, into an image in the folder; or only what tells of its files, which are then made in the folder (made anew) with their sizes and times but without their bytes: a file is read from the disk when it is first used (`OPEN`, `COPY`, `COPYSTEP` …). Nothing is written to the disk. 0, or an error |
| 75 | FLOPPYSTEP | A buffer (20 bytes) | A buffer (256 bytes) | – | How far the reading is. The first buffer gets five longs: the track at hand (both sides counted; a disk shown: the tracks read), the tracks in all, the sectors that could not be read, whose disk it is (1 Amiga, 2 Atari ST, 3 PC), and why it could not be read. 1: it is being read. 0: it is read; an image is written in the folder (`.adf`, `.st` or `.img`, named as the disk is) and its path is in the second buffer. `ERR_FLOPPY` (−29): it could not be read; why: 1 no device, 2 it has no drive, 3 no disk is in it, 4 no files are found on it, 5 the device gave up. A program calls it each frame |
| 76 | FLOPPYSTOP | – | – | – | The reading is stopped, and the drive's motor |
| 77 | FLOPPYWATCH | 1: the drive is watched; 0: not any more | – | – | Watched, it is looked every few seconds whether a disk is in the drive (its motor is heard for a moment). 1: a disk has been put in since this was asked last; 2: the disk has been taken out (told of a disk shown when the drive is not watched too, if a file could not be read for that); 0: neither |
| 65 | DIRSIZE | A folder ("" = the top), or a file: itself | A buffer (16 bytes) | – | How much is in a folder and in the folders in it, of the files DIRINFO tells of, as four longs: the files, the folders, their bytes (2 GB − 1 if there are more) and their kilobytes. The answer is 0, or 1 if there is more than was counted (it stops at 200 000 of them) |
| 64 | POWER | `POWER_BUTTON` (0), `POWER_STAY` (1), `POWER_OFF` (2) or `POWER_LEAVE` (3) | – | – | The machine's power button, which is closing its window (or Cmd+Q). `POWER_BUTTON`: 1 if it was pressed since this was last asked, once; else 0. A program that asks each frame sees to the button itself: the window then stays when it is closed and the press is the program's to answer, with `POWER_STAY` (the machine stays on) or `POWER_OFF` (it is switched off: its window closes; in a browser the machine starts again). A program that has not asked for a second, or has a press unanswered, is closed at once, as one that never asks. NovaOS asks, and shows its question (*NovaOS → Shut Down...*). While a program sees to the button, the machine's window leaves it the keys with Cmd (Ctrl on Windows and Linux), and its own need Alt too; with `POWER_LEAVE`, before another program is started in its place, both are the window's again |
| 33 | ARCLIST | An archive | Buffer | Its size | What is in it, an entry of `ARC_ENTRY` (128) bytes each, as many as fit: its size (−1 a folder), its time (as DIRINFO's), its packed size, 0, then its path from byte 16 (UTF-8, `/` between its folders). zip, lha/lzh, tar, tgz, gz, 7z, rar, bz2, xz, lz, zst, arc, arj, ace and .Z are read; a Mac's own files (`__MACOSX`, `._…`) are left out. The answer is how many there are; −23 if it is not an archive that can be read |
| 34 | ARCEXTRACT | An archive | A folder (made if it is not there) | The entries to take (paths one after the other, "" after the last; a folder's whole), or 0 all | ARG3: 1 replaces files there (else they are kept), 2 unpacks into a folder of its own in the one given, named as the archive (Archive 2 … if it is there), unless all in it is in one folder or it is one file, and writes the folder used back over ARG1's (256 bytes). Nothing is written outside the folder. The answer is the files written; −23 not an archive, −24 damaged or packed in a way that cannot be read |
| 35 | ARCCREATE | A new archive: `.zip`, `.tar`, `.tar.gz` or `.tgz`, `.gz` (one file) | The files and folders (paths one after the other, "" after the last), each under its own name | – | The files packed; −9 if the archive is there, −6 another kind |
| 32 | NETDONE | – | – | – | 1 while the page is still coming; 0 when it is there: the page as Markdown in the buffer (Gemtext's lines, a Gopher menu's items and an FTP folder's files made Markdown, each link a whole address, the letters the font lacks made look-alikes, cut to the buffer), its own address (after redirects) written over ARG0's. What went wrong is a page too. 2: the page asks for a text (a Gemini 1x, a Gopher search), what for in the buffer: NETGET it again with the text; 4 the same, a text not to be shown as it is typed (a password: Gemini's 11, SFTP's). 3: a file that is no page, kept by the host for NETSAVE; its page (its name, its size, and the links `nova:download`, `nova:saveas`, `nova:cancel`) in the buffer |
| 36 | NETSAVE | A path from the drive's top (a folder's, ending in `/`: the file's own name there), or 0 | Buffer | Its size | The file NETDONE kept saved there (ARG3: 1 over a file there, 2 under a name of its own, `name 2` …, 4 only the path it would take), the path used written back (256 bytes), the page after it in the buffer (Open, Unpack for an archive, Show in Folder); 0 forgets it. 0, −9 a file is there, −1 no file kept |
| 45 | NETPUT | An FTP folder's address (`NET_URL` bytes of room) | Buffer | Its size | ARG3: a file of the drive. The host sends it into the folder (under its own name) while the program goes on; NETDONE then gives the folder's page, the file named at its top, or what went wrong as a page. 1, −1 no such file, −12 no net to reach |
| 46 | NETSIZE | A connection's handle | Columns | Rows | An SSH session told the terminal's new size (others take no notice). 0 |
| 44 | NETSTATE | A connection's handle | – | – | Its state << 24 \| the bytes that have come and are not read yet: 0 (`NET_CONNECTING`) still being made, 1 (`NET_OPEN`) made, 2 (`NET_CLOSED`) closed at the other end, what it sent still to be read. An error if it could not be made or broke: −1 no such computer or none answering on that port, −3 its certificate is not to be trusted, −5 it took too long or broke |

- **Modes:** 0 read, 1 write (creates or empties), 2 read and write (existing file), 3 append (creates the file if it is missing).
- **Paths** are relative to the mounted folder. Both `/` and `\` work as separators, and a leading `/` means the drive's root. Paths that point out of the folder give an access error.
- **Buffers** must lie entirely in RAM.
- **Error codes:** −1 not found, −2 bad handle, −3 access denied, −4 too many open files, −5 I/O error, −6 bad argument, −7 no drive mounted, −8 unknown command, −9 the name is taken, −10 the source has errors, −11 laid out otherwise (TRACKSONG in place), −12 no net to reach (NETGET, OPEN of a connection), −13 the connection is closed (READ, WRITE), −23 not an archive that can be read, −24 damaged (ARCEXTRACT), −22 not a song (SONG).

### Connections over the net

OPEN of `tcp://host:port` makes a connection to that port of another computer, and `tls://host:port` an encrypted one: the host does the encryption (TLS), so the program reads and writes the text itself, as the protocol has it (IRC, a telnet BBS, Gemini, SMTP …). The host is a name, an IPv4 address, or an IPv6 one in `[ ]`. The handle is one of the 16, as a file's, and CLOSE closes it.

- **Nothing waits.** OPEN gives the handle at once, and the connection is made while the program goes on. WRITE takes the bytes and the host sends them (as soon as it is made); its answer is how many it took, fewer when 64 KB are still waiting to go. READ gives what has come (64 KB are kept), and 0 when nothing has: a program asks again a frame later, or asks NETSTATE first.
- **The end.** When the other end closes it, READ gives what it sent, then −13 (`ERR_CLOSED`); WRITE gives −13 at once. If it could not be made or broke, READ and WRITE give NETSTATE's error.
- **SSH.** `ssh://user@host` (or `ssh://user@host:port`, 22 when it says none) is an SSH session, a terminal's: D3 (ARG2) at OPEN its size, columns << 16 \| rows (anything else: 80 × 24), NETSIZE a new one. The host does SSH and logs in; what it must ask it asks through the connection itself, as text to show and lines typed (Return ends one, Backspace takes out, Ctrl+C gives up): a host key it does not know yet (its fingerprint shown; `yes` trusts it, kept in `known_hosts` beside `net.json`; one that changed is refused, with a warning), and the password (not shown as it is typed). It logs in with the person's own keys first, as ssh does (`~/.ssh/id_ed25519`, `id_ecdsa`, `id_rsa`; the passphrase of one that has it asked for, Return without it). Then the bytes are the shell's (its terminal `xterm-256color`). What went wrong is said there too, and the connection closed. On the web there is no SSH.
- **Mode:** 0, or 1 (`NET_ANYCERT`) for `tls://`: any certificate trusted, also one signed by itself (as Gemini's are). With 0 it must be one the computer trusts.
- **CLOSE** sends what is still waiting to go first (for a few seconds at most), so a QUIT written just before it still goes.
- **Asked first.** The first time a program connects to a place (a host and its port), Nova 68 asks: **Allow** (until Nova 68 quits), **Always Allow** (kept), or **Don't Allow** (READ and NETSTATE give −3, and it is not asked again until Nova 68 quits). Meanwhile the connection is being made, as far as the program can tell, and what it writes is kept, to be sent once it is allowed. A program that connects can reach any computer the one it runs on can, the net's and those at home: the drive keeps programs to their folder, and this keeps them from the network unasked. The places always allowed are kept in `net.json`, in the folder of Nova 68's settings (beside `window.json`): `{ "ask": true, "allowed": ["irc.libera.chat:6697"] }`; `"ask": false` lets every program connect anywhere, nobody asked.
- **In a web browser** the page can make no connections itself: it makes them through the server it came from, if that has the relay (the Docker image does: `NOVA68_RELAY_PORTS` says to which ports, and it does not connect into the server's own network). The page asks as above, in a box of its own, and keeps the places always allowed in the browser. The relay does the encryption (so the server sees what goes through it). Without a relay OPEN gives −12. A saved state does not keep connections: they are closed when it is loaded.

```asm
        lea     address(pc),a0          ; "tls://irc.libera.chat:6697"
        moveq   #0,d1
        rom     ROM_OPEN                ; → D0 = the handle
        ...
.poll:  move.l  d5,HOST+HOST_ARG0
        move.l  #HOST_NETSTATE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0     ; bmi: it failed; the low 24 bits: bytes to read
```

### The link cable

OPEN of `link://name` joins two machines, as a null-modem cable between two STs did: the two that open the same name are linked, and what one writes the other reads. The name is 1–64 letters, digits, `-`, `_` and `.`; a game uses its own, so that two games do not meet.

- **The first waits.** The first to open the name gets its handle at once, and the connection is being made (NETSTATE's `NET_CONNECTING`) until the second opens it; what it writes meanwhile is kept, and goes when the other is there. Then both are `NET_OPEN`, and it is read, written and closed as a connection over the net is.
- **Two by two.** A third machine that opens the same name waits for a fourth.
- **The end.** When one of them closes it, or quits, the other's READ gives what was sent and then −13 (`ERR_CLOSED`).
- **On one computer.** `link://name` is between the machines on one computer: start Nova 68 twice (two windows), or an app and Nova 68. They meet at a switchboard on the computer's own address (127.0.0.1, port 6868), which the first Nova 68 to need it starts and keeps while it runs: if that one quits, the links through it are closed too. It is not asked about, as it reaches no other computer. In the web version it is between the pages of the same server, through its relay (without one OPEN gives −12).
- **Over the internet.** `link://nova.example.org/name` links two machines anywhere, through a server that has Nova 68's relay (the Docker image does; [the server](#a-server-for-links) below): the desktop's and the web version's alike. It is encrypted on the way (port 443); with a port of its own, `link://nova.home:8068/name`, it is not. The first time a program links through a server, Nova 68 asks whether it may, as for any place on the net.
- **Who is who.** The link does not tell which end came first; the two programs agree on it themselves, for example each sends a number of its own and the larger one starts.

#### A room for more than two

`link://name?4` (or `link://nova.example.org/name?4`) is a room for up to so many machines, 2–16. It is open at once, whoever comes comes, and what one writes all the others read, everyone's words in the same order. In a room the machines write messages, not bytes as they please:

| Bytes | Is |
|---|---|
| Written: length (1–255), the bytes | A message to all the others |
| Written: 0, a number | Asks the room to put that one out; done only if nothing has come from it for 8 seconds |
| Read: from (1–16), length, the bytes | A message, with the sender's number |
| Read: 0, 2, 1, n | Your own number is n: the first thing that comes |
| Read: 0, 2, 2, n | Number n is there, or has just come |
| Read: 0, 2, 3, n | Number n has gone; nothing of theirs comes after this |

A number is the lowest that is free, and when somebody has gone the next to come has it. When a room is full, the next machine opens another room of the same name: `?4` and `?2` are different rooms too. A message can come in pieces, so keep what READ gives until a whole one is there. A program that says nothing for a long time stays, but one whose computer has gone away is taken out within a minute.

#### A server for links

`nova68-relay`, which is in the Docker image beside the page, is where the machines on the internet meet. It needs nothing set: `docker compose up -d`, and `link://<the server>/name` works. A name alone is reached as a web page is, encrypted on port 443; a server at home, with no proxy before it, by its address and the container's port: `link://192.168.1.10:8068/name` (not encrypted). A proxy in front of it must let WebSockets through ([SERVING.txt](https://github.com/MrSkutt/Nova68/blob/main/src/Nova68.Web/SERVING.txt) says how with nginx). It keeps nothing, only passes on what is written, to the machines that gave the same name; whoever knows the name can come in, so a name that is hard to guess is a room of one's own. `NOVA68_LINK: "off"` turns it off, and `NOVA68_LINK_MAX` is how many machines there may be at once (400; 16 from one address).

#### The same game on every machine

A game for two on two machines can send its keys rather than what happens: each machine works out the whole game from both players' keys, and since the machine does the same with the same keys every time, the two screens stay the same. `HD/examples/basic/trails.bas` does it so: the two meet in a room, on one computer or through a server, measure how long a line is on its way, and send their keys that many frames ahead (three at least), so that the other's have come by the time they are used. *Grand Slide* (`HD/examples/asm/grandslide/online.i`) does it for four, and *Three Moons* (`HD/examples/asm/threemoons/online.i`) for three: a machine that lacks somebody's keys waits for them.

A game of turns has it easier: only the moves are sent. *Eclipse* (`system/apps/eclipse_net.i`) sends each with how many discs were on the board, so that a word lost is noticed, and the whole board to one who comes back to the room.
