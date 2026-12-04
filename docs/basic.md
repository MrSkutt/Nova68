# Nova 68 Basic

Nova 68 Basic is the language of [AMOS Like Basic](https://github.com/MrSkutt/AmosLikeBasic), compiled to 68k code. A program is compiled to assembler, assembled with the built-in assembler together with a runtime library in 68k (`sdk/basic/runtime.s`), and runs on the machine like any other program. Every instruction is tied to its Basic line, so errors, breakpoints and steps in the debugger point at the Basic source.

```basic
INK 3 : PRINT "Hello from Nova 68 Basic!" : INK 14
FOR I = 1 TO 5
  PRINT I; " squared is "; I * I
NEXT
```

- **In the editor:** File → New Basic Program, or open a `.bas` file. F5 compiles and runs it, and breakpoints and stepping work on the Basic lines.
- **On the command line:** `dotnet run --project src/Nova68.Host -- prog.bas` compiles and runs, and `nova68-asm prog.bas` only compiles. `nova68-asm -S prog.bas` also writes the assembler that was made, as `prog.bas.s`.

The examples are in [examples/basic](../examples/basic): `tour.bas` goes through the language, `guess.bas` is a guessing game, `stars.bas` animates the text screen to music, `graphics.bas` draws a picture, `sprites.bas` flies a rocket among bouncing stars, in `steer.bas` you steer it yourself, `bounce.bas` bounces balls in 320 × 180 with double buffering, `tiles.bas` flies through a level of tiles with parallax, `level.bas` loads a level from a map file, `bobs.bas` moves bobs over a drawn picture, `sounds.bas` plays the sound effects and a drum loop, `files.bas` keeps a high score list in a file, `collide.bas` steers among planets with pixel-exact collisions and sprite groups, and `synth.bas` plays a song on four synth channels.

## The language

It follows AMOS Like Basic, so its manual applies; this is a summary.

- **Lines:** commands are separated by `:`. Upper and lower case make no difference.
- **Comments:** `;` at the start of a line or after a space, `'`, or `REM`.
- **Labels:** `Name:` at the start of a line, or a line number (`10 PRINT …`).
- **Variables:** `X` holds a decimal number (a 64-bit double in the FPU), `N%` a whole number (32 bits), `S$` a text. They need no declaring and start as 0 or `""`. `CONST SPEED = 4` makes a constant.
- **Values:** `42`, `3.14`, `1.5E20`, `$FF` or `&HFF`, `%1010`, `"text"`. Texts are UTF-8, and `LEN`, `MID$` and the like count characters, so å, ä and ö count as one each.
- **Operators,** from highest to lowest: `^` (from the right), `-` in front, `* / MOD DIV \`, `+ - &`, comparisons `= <> < > <= >=`, `NOT`, `AND`, `OR XOR`. `7 / 2` is 3.5; `DIV` divides whole numbers. A comparison gives 1 or 0. `&` joins texts and numbers, `+` joins two texts.
- **Arrays:** `DIM A(10)` has `A(0)` to `A(10)`. More dimensions: `DIM M%(3, 4)`. Starting values: `DIM T(2) = [10, 20, 30]`.

### Commands

| Command | Does |
|---|---|
| `PRINT a; b, c` | Prints. `;` goes straight on, `,` goes to the next tab stop (every 14 columns), and one at the end stays on the line. `PRINT AT row, column, …` prints at a place |
| `LOCATE row, column` | Moves the cursor; both count from 1. The text screen has 45 rows of 80 columns |
| `CLS`, `INK c`, `PAPER c` | Clears the screen; text and background colours (0–15) |
| `INPUT ["question",] var` | Reads a line typed on the keyboard |
| `IF … THEN … [ELSE …]` | On one line, or as a block with `ELSE IF` and `END IF` |
| `FOR v = a TO b [STEP s] … NEXT` | Counts; `STEP` can be negative or have decimals |
| `WHILE … WEND`, `REPEAT … UNTIL c`, `DO [WHILE/UNTIL c] … LOOP [WHILE/UNTIL c]` | Loops |
| `EXIT FOR / DO / WHILE / REPEAT / PROC` | Leaves the loop or procedure |
| `SELECT CASE v … CASE 1, 2 … CASE 3 TO 9 … CASE IS > 9 … CASE ELSE … END SELECT` | Chooses |
| `GOTO l`, `GOSUB l … RETURN`, `ON n GOTO/GOSUB l1, l2` | Jumps |
| `PROC Name(a, b$) … END PROC` | A procedure, called with `Name 1, "x"` |
| `FUNCTION Name(a) … RETURN v … END FUNCTION` | A function; `Name$` returns a text |
| `LOCAL v, w$` | Variables of the procedure's own |
| `DATA 1, "a"`, `READ v`, `RESTORE label` | Values in the program |
| `INC v`, `DEC v`, `SWAP a, b` | |
| `WAIT VBL`, `WAIT ms` | Waits for the next frame (and with `DOUBLE BUFFER` shows what has been drawn), or a time |
| `RANDOMIZE n` | Starts the random numbers from n |
| `TRACK LOAD "song.n68s"`, `TRACK PLAY`, `TRACK STOP`, `TRACK LOOP 0/1` | Plays a tracker song with the ROM's player (convert `.amostrk` songs with `nova68-convert`) |
| `PALETTE n, $RRGGBB`, `BACKDROP $RRGGBB` | Colours of the video chip |
| `POKE a, v`, `DOKE`, `LOKE` | Writes a byte, word or long to memory |
| `ASM` … `END ASM` | 68k assembler, as it is, in the middle of the program |
| `END` | Ends the program; the screen stays as it is |

### Sound effects and samples

| Command | Does |
|---|---|
| `PLAY LASER`, `PLAY EXPLOSION`, `PLAY JUMP`, `PLAY COIN`, `PLAY BLIP`, `PLAY HIT`, `PLAY POWERUP` | AMOS Like Basic's sound effects, made exactly as its ChiptuneSynth makes them |
| `SAM PLAY "sound.wav"` | Plays a WAV file once |
| `SAM LOOP "sound.wav"` | Plays it over and over |
| `SAM STOP ["sound.wav"]` | Stops that sound, or all the effects and samples |
| `TRACK SFX LOAD "sfx.amostrk"` | A sound bank: a tracker file whose instruments are the sounds |
| `TRACK SFX instrument, note [, ms]` | Plays an instrument of the bank (a name or a number from 1) at a note (`"C-4"`, `"C4"` or 60), held for ms if given |
| `TRACK SFX VOLUME 0–1`, `TRACK SFX STOP` | The volume of all the sound effects; silences them |

The effects, the WAV files and the bank's sounds are made into samples **when the program is compiled**, so the names and notes must be written out. A `TRACK SFX` sound is recorded by playing the note with the ROM's tracker player in a machine of its own, so it sounds exactly as in the tracker; how long it lasts is as in AMOS Like Basic (a sound with sustain 0 until it fades, one with a table until the table ends, otherwise a quarter of a second). A fourth value, the channel, is accepted and not needed. `examples/basic/sounds/sfx.amostrk` is AMOS Like Basic's bank of eleven sounds. WAV files can be 8 or 16 bits, mono or stereo (made mono), at any rate. Up to eight sounds play at once, on the sound chip's voices 24–31; a ninth takes the voice of the oldest. Songs use the voices from 0, so effects play over the music.

### Music with the synth

Eight channels play melodies written as notes in text, as in AMOS Like Basic. Channel n is the sound chip's voice 15 + n (16–23), beside songs (from voice 0) and sound effects (24–31).

```basic
PLAY BPM 132
PLAY WAVE 1, "Square" : PLAY WAVE 4, "Drums"
PLAY MUSIC 1, "C5:8 E5:8 G5:8 E5:8 F5:8 A5:8 G5:4"
PLAY LOOP 4, "BD:8 HH SD HH"
WAIT MUSIC 1
```

A note is a name (`C D E F G A B`, with `#` or `b`), an octave (4 is the middle, `A4` is 440 Hz) and a length after `:` (1, 2, 4, 8, 16, 32; a dot makes it half as long again). A note without an octave or length keeps the previous one's. `R` is a rest. On a `"Drums"` channel the notes are `BD SD HH OH CY TM`. The notes can be in a variable.

| Command | Does |
|---|---|
| `PLAY BPM tempo` | Beats a minute (120 to start with) |
| `PLAY WAVE ch, "wave"` | `"Square"`, `"Pulse"`, `"Triangle"`, `"Sawtooth"`, `"Sine"`, `"Noise"` or `"Drums"` |
| `PLAY MUSIC ch, notes$`, `PLAY LOOP ch, notes$` | Plays the notes once, or over and over |
| `PLAY STOP [ch]`, `WAIT MUSIC [ch]` | Stops a channel or all; waits until it (or all) has finished |
| `PLAYING(ch)`, `ANYPLAYING()` | 1 while it (or any) plays |
| `PLAY VOLUME ch, 0–1` | The channel's volume |
| `PLAY ADSR ch, attack, decay, sustain, release` | The envelope: ms, ms, percent, ms |
| `PLAY GATE ch, percent` | How much of each note's length it is held (90) |
| `PLAY PULSE ch, width [, depth, rate]` | The pulse width in percent, and how it swings |
| `PLAY FILTER ch, "LOW" / "HIGH" / "BAND" / "OFF", Hz, resonance` | The filter |
| `PLAY FILTERENV ch, depth [, attack, decay]` | The filter opens by depth Hz on each note |
| `PLAY VIBRATO ch, cents, Hz` | The pitch wobbles |
| `PLAY GLIDE ch, ms`, `PLAY BEND ch, semitones` | Glides from note to note; moves the pitch |
| `PLAY ARP ch, "0 4 7", steps a second` | Plays each note as a chord, step by step (`""` turns it off) |
| `PLAY RING ch, source`, `PLAY SYNC ch, source` | Ring modulation and sync from another channel (0 off) |
| `PLAY OSC2 ch, "wave", semitones, cents, mix` | A second oscillator (`"OFF"` turns it off) |
| `PLAY LFO ch, 1 or 2, "target", "shape", depth, rate` | An LFO on `PITCH`, `VOLUME`, `CUTOFF`, `RESONANCE`, `PULSE`, `OSC2`, `OSC2MIX` or `PAN`; shapes `SINE`, `TRIANGLE`, `SQUARE`, `SAWUP`, `SAWDOWN`, `RANDOM` |
| `PLAY ECHO ch, mix [, ms, feedback]`, `PLAY PAN ch, −100–100` | Echo and stereo |

The words in quotation marks are checked when the program is compiled.

#### Effects in the notes

The settings can also go inside the notes, in braces, where the melody reaches them; they take no time. Several are separated by `;`:

```basic
PLAY MUSIC 2, "{FILTER LOW, 300, 40} C3:8 C3 C4 C3 {CUT 3000} C3 C3 C4 C3 {SWEEP 300, 1000} C3 C3 C4 C3"
PLAY MUSIC 3, "{ARP 0 4 7} C4:2 {ARP 0 3 7} A3:2 {WAVE PULSE; PULSE 12; VIBRATO 30} F3:2 G3:2"
```

They are the commands without the channel and the quotation marks: `WAVE`, `VOLUME`, `ADSR`, `GATE`, `PULSE`, `FILTER`, `FILTERENV`, `VIBRATO`, `GLIDE`, `BEND`, `RING`, `SYNC`, `OSC2` (`{OSC2 SAW 0 10 50}`, `{OSC2 OFF}`), `LFO` (`{LFO 1 CUTOFF TRIANGLE 18 2}`, `{LFO 1 OFF}`), `ECHO` and `PAN`, and also:

| Effect | Does |
|---|---|
| `{FADE volume, ms}` | The volume glides there |
| `{CUT Hz}`, `{RES resonance}` | Only the filter's frequency or resonance |
| `{SWEEP Hz, ms}` | The filter's frequency glides there |
| `{ARP 0 4 7}`, `{ARP}` | An arpeggio, or none |
| `{ARPRATE steps}` | The arpeggio's steps a second |

What an effect sets stays after the melody, as with the command, so a looping melody best sets its sound at its start.

### Files

Files are on the machine's drive, which is the program's folder.

| Command | Does |
|---|---|
| `OPEN IN n, "name"` | Opens a file for reading on channel n (1–10) |
| `OPEN OUT n, "name"` | Makes a new file (or empties it) for writing |
| `OPEN APPEND n, "name"` | Writes at the end of a file, making it if it is missing |
| `PRINT #n, …` | Prints into the file, as `PRINT` does on the screen; `,` writes a tab |
| `INPUT #n, a$, b …` | Reads a line for each variable; for a number it is read as with `VAL` |
| `EOF(n)` | True at the end of a file being read |
| `CLOSE n`, `CLOSE` | Closes a channel, or all of them |

### Errors

Without `ON ERROR` an error stops the program with its line. With it the program can handle them:

| Command | Does |
|---|---|
| `ON ERROR GOTO label` | An error goes to the label; `ERR$` is the message and `ERL` its line |
| `RESUME` | Back to the statement with the error, to try again |
| `RESUME NEXT` | On with the statement after it |
| `RESUME label` | On at a label |
| `ON ERROR RESUME NEXT` | Errors are passed over: the program goes on with the next statement |
| `ON ERROR GOTO 0` | Errors stop the program again |

An error while handling one (before `RESUME`) stops the program. The handler goes on at the stack depth of the statement with the error, so an error in a procedure is best handled there, or with `RESUME`.

### Screens and double buffering

| Command | Does |
|---|---|
| `SCREEN width, height` | The resolution: `320, 180`, `640, 360` (the start) or `1280, 720` in 16:9, or `320, 240` or `640, 480` in 4:3 for the old feel, all with 256 colours. The screen is cleared |
| `SCREEN WIDTH`, `SCREEN HEIGHT` | Functions: the resolution |
| `DOUBLE BUFFER` | Draws in a hidden screen from now on; `WAIT VBL` shows it and drawing goes on in the other one, so nothing flickers. That one holds the picture from two frames ago, so redraw everything each frame, for example with `CLSG` or a background first |
| `DOUBLE BUFFER OFF` | Back to drawing in the screen that is shown |

Basic prints its text itself, with the ROM's 8 × 8 font, in the screen being drawn: 40 × 22 characters in 320 × 180, 80 × 45 in 640 × 360 and 160 × 90 in 1280 × 720. So `PRINT` works in every resolution and with double buffering. With double buffering, `INPUT` and the end of the program show what has been drawn.

### Graphics

The drawing commands of AMOS Like Basic draw on the 640 × 360 screen, the same one the text is printed on, in the colour chosen with `INKG`. Colours are palette numbers 0–255: 0–15 are the text colours, 16–127 are yours to set with `PALETTE n, $RRGGBB`, and 128–255 hold the colours of the pictures (sprites and tiles). Everything is clipped at the edges. Drawing always goes to the bitmap (layer 0); a `#layer,` in front is accepted and ignored.

| Command | Does |
|---|---|
| `INKG c` | The drawing colour |
| `PLOT x, y` | A dot |
| `LINE x1, y1, x2, y2` | A line |
| `BOX x1, y1, x2, y2`, `BAR x1, y1, x2, y2` | The edge of a rectangle; a filled one (drawn by the blitter) |
| `CIRCLE x, y, r`, `ELLIPSE x, y, rx, ry` | Edges |
| `CIRCLEF x, y, r` or `CIRCLEF x, y, rx, ry` | A filled circle or ellipse |
| `FILL x, y` | Fills the area of one colour around x, y, like a paint bucket |
| `TEXT x, y, value` | Text with the ROM's 8 × 8 font at a pixel position; the background shows through |
| `CLSG` | Clears the screen to the `PAPER` colour |
| `POINT(x, y)` | The colour of a pixel, −1 outside the screen |

### Bobs and images

Bobs are pictures the blitter draws into the screen, as on the Amiga: any size and any number of colours, but they are part of the bitmap, so they are behind the tile layers and the sprites. They are drawn at `WAIT VBL`, and what was under them is kept and put back before the next frame, so they move over a drawn picture without wiping it out. With `DOUBLE BUFFER` each screen keeps its own.

| Command | Does |
|---|---|
| `BOB n, x, y, image [, picture]` | Bob 0–63 at x, y (its top left corner), with a picture from an image bank (`IMAGE LOAD` or `GET IMAGE`), from 0. A higher number is drawn over a lower one |
| `BOB OFF [n]` | Takes a bob away, or all of them |
| `PASTE IMAGE x, y, image [, picture]` | Draws a picture into the screen for good. `PASTE BOB` is the same |
| `GET IMAGE image, x1, y1, x2, y2` | Makes the part of the screen from x1, y1 up to (not including) x2, y2 a picture in that image bank. `GET BOB` and AMOS's `x1, y1 TO x2, y2` work too |

Colour 0 is see-through. `CLS` and `CLSG` forget what was under the bobs, as the screen is cleared anyway. Every `GET IMAGE` takes new memory, so make pictures with it at the start, not in every frame.

### Tile layers

Levels are built from tiles in the video chip's two tile layers, which it draws by itself and which scroll without any drawing. The layers, from the back:

| Layer | Is |
|---|---|
| 0 | The bitmap: drawing and text |
| 1 | Tile layer, behind |
| 2 | Tile layer, in front |

Sprites are in front of them all (see `SPRITE PRIORITY` for other orders).

| Command | Does |
|---|---|
| `SCREEN SELECT layer` | The layer the `TILE` commands work on (1 or 2) |
| `TILE LOAD "tiles.png", size [, size]` | The tileset: square tiles of 8 to 128 pixels, numbered from 0, row by row. Read when the program is compiled |
| `TILE MAP width, height` | An empty map, in tiles |
| `TILE SET x, y, tile` | A tile in a cell; −1 empties it |
| `TILE DRAW x, y` | Shows the layer with the map's top left corner at x, y |
| `SCROLL layer, x, y` | Shows the point x, y of the layer at the screen's top left corner. The map repeats in every direction, so a level can scroll forever |
| `SCREEN ON layer`, `SCREEN OFF layer` | Shows or hides a layer, also the bitmap (0) |
| `MAP LOAD "level.amosmap"` | A map made in AMOS Like Basic's map editor, into the selected layer. Read when the program is compiled |
| `MAP OBJECTS tile, X(), Y() [, count [, KEEP]]` | Finds every cell with that tile: their places in pixels (top left corner) go into the arrays, which are made or made bigger, and how many into `count`. The cells are emptied, so marker tiles can become sprites; with `KEEP` they stay |
| `TILE(layer, x, y)` | The tile at the point x, y of the level, −1 if the cell is empty or outside the map: the basis of collisions |

The chip's tiles are 8 × 8 or 16 × 16 pixels; bigger tiles (32 × 32 is common) are made of several of them, which the compiler and the runtime look after. A map can be up to 256 of the chip's tiles in each direction: 256 tiles of 16, or 128 of 32.

### Sprites

Sprites are Nova 68's hardware sprites, numbered 0–255; a higher number is in front of a lower one. Their pictures are PNG files, read **when the program is compiled**, so the file name must be written in quotation marks. All the pictures (sprites and tiles) share one palette, colours 128–255 (128 colours; more are reduced with median cut), and see-through pixels stay see-through. A sprite picture is at most 64 × 64 pixels; `SPRITE ZOOM` makes it bigger.

| Command | Does |
|---|---|
| `SPRITE LOAD no, "file.png" [, width, height, count]` | The picture, or a sheet cut into pictures of width × height; a name like `hero_W32_H48_B8.png` gives the size and count |
| `IMAGE LOAD bank, "file.png" [, …]` | Loads into an image bank that many sprites can share |
| `SPRITE IMAGE no, bank [, picture]` | Takes a picture from a bank |
| `SPRITE no, x, y, bank` | The bank's first picture at x, y, and on |
| `SPRITE POS no, x, y`, `SPRITE MOVE no, dx, dy` | Places or moves it, and turns it on. Decimals move it smoothly |
| `SPRITE ON no`, `SPRITE OFF no` | Shows or hides it |
| `SPRITE FRAME no, picture` | The picture from the sheet, from 0 |
| `SPRITE ZOOM no, percent [, percentY]` | Size, 100 = normal; negative mirrors |
| `SPRITE ROTATE no, degrees` | Turns it clockwise around its centre |
| `SPRITE ALPHA no, value` | 0 invisible – 255 solid |
| `SPRITE HANDLE no, x, y` | The point of the picture that `SPRITE POS` puts at x, y |
| `SPRITE PRIORITY no, 0–3` | In front of or behind the layers: 3 (the default) is in front of everything, 1 in front of the text screen, 0 behind it |
| `SPRITE#X(no)`, `SPRITE#Y`, `SPRITE#WIDTH`, `SPRITE#HEIGHT`, `SPRITE#FRAME`, `SPRITE#VISIBLE` | Its values |
| `HITBOX(a, b)` | 1 if the rectangles of two sprites that are on overlap, with their zoom (the fastest) |
| `HITCIRCLE(a, b)` | 1 if their circles overlap: around the picture's middle, as wide as its shorter side (good for round things) |
| `HIT(a, b)` | 1 if visible pixels of them overlap on the screen (the most exact). The video chip tests it as it draws them, so zoom, rotation and mirroring count |
| `SPRITE GROUP no, "group"`, `SPRITE UNGROUP no, "group"` | Puts a sprite in a group, or takes it out (up to 32 groups) |
| `SPRITE CLEARGROUP "group"` | Empties the group |
| `HITGROUP(no, "group")`, `HITBOXGROUP`, `HITCIRCLEGROUP` | The first sprite in the group (by number) that sprite no touches, or 0. As 0 means none, give groups sprites from 1 |

### Keyboard, controllers and the mouse

| Function | Gives |
|---|---|
| `KEYSTATE("name")` | 1 while the key is held down, otherwise 0. The names are checked when the program is compiled, so a test costs one instruction. A key code (USB HID) also works: `KEYSTATE(44)` |
| `JOYSTATE(pad, "button")` | 1 while the button on controller 1–4 is held |
| `JOYAXIS(pad, "axis")` | How far a stick is pushed, −100 to 100; the triggers 0 to 100 |
| `INKEY$` | The character typed, or `""` (in Nova 68 the character itself, not a key name) |
| `MOUSEX`, `MOUSEY` | The mouse pointer in screen pixels |
| `MOUSEKEY` | The mouse buttons: 1 left, 2 right, 4 middle, added together |
| `MOUSEWHEEL` | Wheel steps since the last time it was read |

The keyboard also plays controller 1: the arrow keys are its d-pad, and Z, X, A, S, Return and Tab are A, B, X, Y, Start and Back. So `JOYSTATE(1, "Left")` follows both the left arrow and a gamepad.

| Keys | Names |
|---|---|
| arrows | `Left`, `Right`, `Up`, `Down` |
| letters and digits | `A` to `Z`, `D0` to `D9`, `NumPad0` to `NumPad9` |
| others | `Space`, `Return` (`Enter`), `Escape` (`Esc`), `Tab`, `Back` (`Backspace`), `Delete`, `Insert`, `Home`, `End`, `PageUp`, `PageDown`, `Minus`, `Equals`, `Comma`, `Period`, `Slash`, `CapsLock`, `F1` to `F12` |
| modifiers | `LeftShift`, `RightShift`, `LeftCtrl`, `RightCtrl`, `LeftAlt`, `RightAlt`, `LeftCmd`, `RightCmd` |
| controller buttons | `A`, `B`, `X`, `Y`, `LB`, `RB`, `Start`, `Select` (`Back`), `Up`, `Down`, `Left`, `Right`, `LeftStick`, `RightStick`, `Guide` |
| controller axes | `LeftX`, `LeftY`, `RightX`, `RightY`, `LT`, `RT` |

### Procedures

As in AMOS Like Basic, all variables are shared, but a procedure's parameters and `LOCAL` variables are its own: the procedure saves the variables with those names when it starts and gives them back at the end. Procedures called from inside see them too, and recursion works:

```basic
FUNCTION Fact(N)
  IF N <= 1 THEN RETURN 1
  RETURN N * Fact(N - 1)
END FUNCTION
PRINT Fact(10)
```

### Functions

| Kind | Functions |
|---|---|
| Numbers | `ABS INT SGN SQR SIN COS TAN ATN EXP LOG LOG10 LOG2 MIN MAX RND PI INC DEC` (angles in degrees) |
| Texts | `LEN LEFT$ RIGHT$ MID$ INSTR FIND FINDLAST UPPER$ LOWER$ TRIM$ SPACE$ STRING$ REPEAT$ REPLACE$ WORD$ CHR$ ASC STR$ VAL HEX` |
| Keyboard | `INKEY$`: the character typed, or `""` |
| Time and music | `MILLIS()` (also `TICKS`, `TIMER`), `TRACKPLAYING()`, `TRACKPOS()`, `TRACKROW()` |
| Memory | `PEEK DEEK LEEK` |

### Assembler inside Basic

`ASM … END ASM` puts 68k code straight into the program. The variables are labels: `X` is `V_X` (a double), `N%` is `V_N_I` (a long) and `S$` is `V_S_S` (a pointer to a string). The SDK's names (`VID`, `rom ROM_PRINT` …) can be used.

```basic
N% = 41
ASM
        addq.l  #1,V_N_I
END ASM
PRINT N%
```

## How it works

- **Values** are computed into D0 (whole numbers), FP0 (decimal numbers) or A0 (strings); a value waiting for the other side of an operator goes on the stack.
- **Strings** live in a 32 MB heap. Each string knows its owner, the variable that holds it, so the heap can be compacted between statements without any bookkeeping in the program: a string whose owner no longer points at it is garbage.
- **Errors at run time** (an index outside an array, division by zero, no more DATA …) print the message and the Basic line, and the program stops.
- **Memory:** the program at $0010 0000, arrays and loaded songs after it, the string heap at $0500 0000 – $0700 0000, the stack below $0800 0000.

## Not yet

Sprite effects (`SPRITE EFFECT`).
