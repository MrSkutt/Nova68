# Nova 68 Basic

Nova 68 Basic is the language of [AMOS Like Basic](https://github.com/MrSkutt/AmosLikeBasic), compiled to 68k code. A program is compiled to assembler, assembled with the built-in assembler together with a runtime library in 68k (`sdk/basic/runtime.s`), and runs on the machine like any other program. Every instruction is tied to its Basic line, so errors, breakpoints and steps in the debugger point at the Basic source.

```basic
INK 3 : PRINT "Hello from Nova 68 Basic!" : INK 14
FOR I = 1 TO 5
  PRINT I; " squared is "; I * I
NEXT
```

- **In the editor:** File → New Basic Program, or open a `.bas` file. F5 compiles and runs it, and breakpoints and stepping work on the Basic lines.
- **In NovaOS:** a double-click on a `.bas` builds it (when its program is older than it) and runs it; its errors are shown, with the line they are on. With Cmd, Ctrl or Alt it opens in NovaOS's editor: Alt+X runs it, Alt+A only builds it, Alt+S saves.
- **On the command line:** `dotnet run --project src/Nova68.Host -- prog.bas` compiles and runs, and `nova68-asm prog.bas` only compiles. `nova68-asm -S prog.bas` also writes the assembler that was made, as `prog.bas.s`.

The examples are in [HD/examples/basic](../../HD/examples/basic): `tour.bas` goes through the language, `guess.bas` is a guessing game, `stars.bas` animates the text screen to music, `graphics.bas` draws a picture, `sprites.bas` flies a rocket among bouncing stars, in `steer.bas` you steer it yourself, `bounce.bas` bounces balls in 320 × 180 with double buffering, `tiles.bas` flies through a level of tiles with parallax, `level.bas` loads a level from a map file, `bobs.bas` moves bobs over a drawn picture, `sounds.bas` plays the sound effects and a drum loop, `files.bas` keeps a high score list in a file, `collide.bas` steers among planets with pixel-exact collisions and sprite groups, and `synth.bas` plays a song on four synth channels.

## The language

It follows AMOS Like Basic, so its manual applies; this is a summary.

- **Lines:** commands are separated by `:`. Upper and lower case make no difference.
- **Comments:** `;` at the start of a line or after a space, `'`, or `REM`.
- **Labels:** `Name:` at the start of a line, or a line number (`10 PRINT …`).
- **Variables:** `X` holds a decimal number (a 64-bit double in the FPU), `N%` a whole number (32 bits), `S$` a text. They need no declaring and start as 0 or `""`. `CONST SPEED = 4` makes a constant.
- **Values:** `42`, `3.14`, `1.5E20`, `$FF` or `&HFF`, `%1010`, `"text"`. Texts are UTF-8, and `LEN`, `MID$` and the like count characters, so å, ä and ö count as one each.
- **Operators,** from highest to lowest: `^` (from the right), `-` in front, `* / MOD DIV \`, `+ - &`, comparisons `= <> < > <= >=`, `NOT`, `AND`, `OR XOR`. `7 / 2` is 3.5; `DIV` divides whole numbers. A comparison gives 1 or 0, and so do `NOT`, `AND`, `OR` and `XOR`: they work on truth, not bits (`X AND 15` is 1 when X is not 0; the place in a ring of 16 is `X MOD 16`). `&` joins texts and numbers, `+` joins two texts.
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
| `TRACK LOAD "song.n68s"`, `TRACK PLAY`, `TRACK STOP`, `TRACK LOOP 0/1` | Plays a song with the ROM's player: an `.n68s`, or a tracker song (`.amostrk`), a MOD, an XM, a YM or a SID, which the host makes one as it loads it |
| `PALETTE n, $RRGGBB`, `BACKDROP $RRGGBB` | Colours of the video chip |
| `POKE a, v`, `DOKE`, `LOKE` | Writes a byte, word or long to memory |
| `ASM` … `END ASM` | 68k assembler, as it is, in the middle of the program |
| `END` | Ends the program; the screen stays as it is |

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
| Time and music | `MILLIS()` (also `TICKS`, `TIMER`), `TRACKPLAYING()`, `TRACKPOS()`, `TRACKROW()`; for a picture that goes with the music `TRACKHIT(n)` (1 if the song has struck instrument n since it was last asked), `TRACKPAD(n)` (the same for pad 1–16 of a drum kit) and `TRACKSYNC()` (the xx of the marker `Sxx` it has passed since, or −1): `IF TRACKPAD(1) THEN Flash = 255` |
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

## Apps

`APP "window.form"` makes the program an app: NovaOS runs it in a window of its own, beside its other windows, and the window is its form, as the form designer lays it out (see [Apps](36-apps.md)). A double-click on the program in NovaOS builds it into an `.app` and opens it.

```basic
APP "counter.form"
N% = 0                         ' before the first PROC: runs when the window opens

PROC Plus_Click                ' a press on the control named Plus
  INC N%
  CONTROL TEXT ID_COUNT, "Count: " & N%
END PROC
```

- **Its controls:** each with a name in the form is a constant, `ID_` and its name in capitals (`ID_COUNT`), read from the form as the program is built, as the designer's `x_form.i` names them for assembler.
- **Presses:** `PROC Name_Click` is called when the control named Name is pressed. A box to tick has been ticked (or not), segments and options have their new choice, a slider its new value, a list or a popup the item chosen before it is called; a slider held calls it again as it moves. A stepper calls `PROC Name_Down` for its < and `PROC Name_Up` for its > first, then Name_Click.
- **Lists and popups:** a list shows as many items as fit, a scroll bar beside them when there are more; the wheel scrolls the list under the pointer. A popup pressed opens its menu, and an item chosen in it closes it; a press anywhere else closes it too.
- **Items:** for segments, options, a list or a popup, `Name.Value` is the one chosen (from 0; a list with none chosen −1) and `Name.Text` its text; `Name.Text = "Red|Green|Blue"` gives it items (a line each, with `CHR$(10)`, as well), in place of its form's.
- **`Name.Text` and `Name.Value`** are a control's text and value, by its name: `Answer.Text = "Hello, " & Name.Text`, `IF Loud.Value THEN …`, `Speed.Value = 500`. They are the same as the ways below.
- **`CONTROL TEXT id, text$`** changes a control's text (a label's, a button's, a field's, a stepper's; the items of segments, options, a list or a popup); **`CONTROL VALUE id, n`** its value (a box ticked, the one chosen, the slider's or a bar's 0–1000); **`CONTROL(id)`** is its value. The window is drawn again when they have changed.
- **Fields:** a field pressed has the cursor, where it is pressed, and what is typed goes into it at the cursor: Left and Right move it (Cmd: to the start, the end), Home and End too, Backspace and Delete take a letter away, Cmd+V pastes, Cmd+C copies the field's text and Cmd+X cuts it (the ROM's GuiFieldKey). `PROC Name_Change` is called after each change, `PROC Name_Enter` at Return; **`CONTROL$(id)`** is a control's text.
- **Keys:** those that do not go into a field come to **`PROC Key(C%, K%)`**: once for the character typed (C% it, K% 0) and once for the key (C% 0, K% its code). **`KEYCODE("Esc")`** is a key's code, by the names `KEYSTATE` knows.
- **More than one form:** `FORM "settings.form"` shows another form in the window in place of the one there, the window its size and its title the form's; `FORM "window.form"` the first again. Each form the program names so is read as it is compiled, and keeps its controls' values while another is shown. The names of all its forms' controls can be used whichever form is shown (`ID_NAME` has the form's number in its upper word, 0 the first). A name that more than one form has, such as a Back button on each, is the control in the form shown, and its PROCs (`PROC Back_Click`) are called by each of them. **`FORM$`** is the file of the form shown.
- **Windows of their own:** `FORM OPEN "about.form"` shows a form in a window of its own, in front of the app's (in front again if it is open), and the app goes on; `FORM DIALOG "settings.form"` the same, but the app's other windows wait while it is open (a press on one of them beeps and brings the dialog forward). `FORM CLOSE` closes the window whose control called the PROC, `FORM CLOSE "about.form"` the window that form is in; its close button closes it too. A form is in one window at a time, and keeps its values when its window closes. `FORM "x.form"` and `FORM$` are about the window whose control called, and `END` in any of them closes them all. PROC Tick is called once a frame, whichever windows are open.
- **`PROC Tick`**, if there is one, is called every frame.
- **Presses on no control:** **`PROC Press(X%, Y%, B%)`**, if there is one, is called for a press where there is no control (B% 1, 5 for a double-click's second) and for the right button (or a Ctrl+click) anywhere (B% 2: no control is pressed by it); X% and Y% are in the window's contents, 0, 0 their top left. After a press on no control **`PROC Drag(X%, Y%)`** is called each frame the button is held, the pointer where it is: a drawing app draws so. Without PROC Press the right button opens NovaOS's window menu, as for any app.
- **A menu at the pointer:** **`POPUP "Open", "-", "Delete"`** opens a menu of those items where the pointer is when the PROC that asks is done (`"-"` a line between them); usually from PROC Press when B% is 2. The item chosen comes to **`PROC Menu(N%)`**: N% its number, from 1, the lines not counted. Opened by the right button, the item it is let go on is chosen, as NovaOS's own menus are.
- **Drawing:** **`PROC Draw`**, if there is one, is called each time NovaOS draws the window (each of its windows: `FORM$` tells whose), before the form's controls are drawn over what it draws. `PLOT`, `LINE`, `BOX`, `BAR`, `CIRCLE`, `CIRCLEF`, `ELLIPSE`, `FILL`, `TEXT` and `CLSG` there draw on the window's contents, 0, 0 their top left, clipped to them; `SCREEN WIDTH` and `SCREEN HEIGHT` are their size, and `POINT` reads them. The colours are NovaOS's: 2 the window's inside, 7 its text (`INKG`'s at first), 8 dim text, 9 the accent, 19 red, 24 green, 36 yellow, as the theme chosen in the Control Panel has them (2 is white in Light, dark in Dark, and 7 the other way round); and 76 + R × 30 + G × 5 + B its others (R and G 0–5, B 0–4), which stay as they are in every theme: 255 white, 76 black. Draw what must stay so (a drawing's paper, text on a dark graph) in those, as Sketch and Wave do; `PALETTE` would change NovaOS's own. **`FORM REDRAW`** has the windows drawn again (and PROC Draw called) when the PROC that asks is done: from a control's PROC when what is drawn depends on it, from PROC Tick for something that moves. Outside PROC Draw there is nothing to draw on.
- **`END`** closes the window. An error shows in the window's title, with its line, and the app does no more.
- What runs must come back: a loop that waits (`DO … LOOP`, `WAIT`) holds NovaOS up. The text screen and sprites are not the window's; an app draws with its form and in PROC Draw.

The Apps menu's *Basic Apps* lists the app in each folder of `/examples/apps` that has the folder's name (`notes/notes.app`), so your own is there too once it is in a folder of its own there. `HD/examples/apps/counter` is one: `counter.bas` and its form; `HD/examples/apps/greeter` is typed into; `HD/examples/apps/gallery` has one of each kind of control (`gallery.bas`, and the same in assembler, `gallery_asm.s`); `HD/examples/apps/pages` has three forms, a menu and a tool on each of the others; `HD/examples/apps/notes` opens a dialog and a window beside its own (and `notes_asm.s` is the same app in assembler); `HD/examples/apps/wave` draws in its window with PROC Draw; `HD/examples/apps/sketch` is drawn on with the mouse (`PROC Press`, `PROC Drag`) and has a menu at the pointer (`POPUP`).

## How it works

- **Values** are computed into D0 (whole numbers), FP0 (decimal numbers) or A0 (strings); a value waiting for the other side of an operator goes on the stack.
- **Strings** live in a 32 MB heap. Each string knows its owner, the variable that holds it, so the heap can be compacted between statements without any bookkeeping in the program: a string whose owner no longer points at it is garbage.
- **Errors at run time** (an index outside an array, division by zero, no more DATA …) print the message and the Basic line, and the program stops.
- **Memory:** the program at $0010 0000, arrays and loaded songs after it, the string heap at $0500 0000 – $0700 0000, the stack below $0800 0000.

## Not yet

Sprite effects (`SPRITE EFFECT`).
