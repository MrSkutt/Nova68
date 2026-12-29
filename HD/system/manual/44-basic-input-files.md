# Input, files and errors

## Keyboard, controllers and the mouse

| Function | Gives |
|---|---|
| `KEYSTATE("name")` | 1 while the key is held down, otherwise 0. The names are checked when the program is compiled, so a test costs one instruction. A key code (USB HID) also works: `KEYSTATE(44)` |
| `JOYSTATE(pad, "button")` | 1 while the button on controller 1–4 is held |
| `JOYAXIS(pad, "axis")` | How far a stick is pushed, −100 to 100; the triggers 0 to 100 |
| `INKEY$` | The character typed, or `""` (in Nova 68 the character itself, not a key name) |
| `MOUSEX`, `MOUSEY` | The mouse pointer in screen pixels |
| `MOUSEKEY` | The mouse buttons: 1 left, 2 right, 4 middle, added together |
| `MOUSEWHEEL` | Wheel steps since the last time it was read |
| `POINTER OFF`, `POINTER ON` | The computer's own pointer hidden over the picture, for a program that draws its own (a sprite at `MOUSEX`, `MOUSEY`), and shown again |

The keyboard also plays controller 1: the arrow keys are its d-pad, and Z, X, A, S, Return and Tab are A, B, X, Y, Start and Back. So `JOYSTATE(1, "Left")` follows both the left arrow and a gamepad.

| Keys | Names |
|---|---|
| arrows | `Left`, `Right`, `Up`, `Down` |
| letters and digits | `A` to `Z`, `D0` to `D9`, `NumPad0` to `NumPad9` |
| others | `Space`, `Return` (`Enter`), `Escape` (`Esc`), `Tab`, `Back` (`Backspace`), `Delete`, `Insert`, `Home`, `End`, `PageUp`, `PageDown`, `Minus`, `Equals`, `Comma`, `Period`, `Slash`, `CapsLock`, `F1` to `F12` |
| modifiers | `LeftShift`, `RightShift`, `LeftCtrl`, `RightCtrl`, `LeftAlt`, `RightAlt`, `LeftCmd`, `RightCmd` |
| controller buttons | `A`, `B`, `X`, `Y`, `LB`, `RB`, `Start`, `Select` (`Back`), `Up`, `Down`, `Left`, `Right`, `LeftStick`, `RightStick`, `Guide` |
| controller axes | `LeftX`, `LeftY`, `RightX`, `RightY`, `LT`, `RT` |

## Message boxes

`MSGBOX` shows a message box and waits, as Visual Basic's: the message (`CHR$(10)` starts a new line, a long line is wrapped), and if you like the buttons, a title and an icon. The buttons are given as `"Yes|No|Cancel"`; the first is the default (Return), Esc answers the last. As a function it gives the button pressed, 1 the first.

```basic
MSGBOX "Saved."
answer = MSGBOX("Save the changes?", "Save|Don't Save|Cancel", "Notes", 2)
IF answer = 1 THEN PROC Save
```

| Icon | |
|---|---|
| 0 | none |
| 1 | information |
| 2 | warning |
| 3 | question |
| 4 | error |

In a program it is drawn on the screen shown, what was under it put back after; in an app (`APP`) NovaOS shows it in a window of its own.

## Files

Files are on the machine's drive, which is the program's folder.

| Command | Does |
|---|---|
| `OPEN IN n, "name"` | Opens a file for reading on channel n (1–10) |
| `OPEN OUT n, "name"` | Makes a new file (or empties it) for writing |
| `OPEN APPEND n, "name"` | Writes at the end of a file, making it if it is missing |
| `PRINT #n, …` | Prints into the file, as `PRINT` does on the screen; `,` writes a tab |
| `INPUT #n, a$, b …` | Reads a line for each variable; for a number it is read as with `VAL` |
| `EOF(n)` | True at the end of a file being read |
| `LOC(n)` | Where in the file the next byte is read or written (from 0) |
| `CLOSE n`, `CLOSE` | Closes a channel, or all of them |

### Connections over the net

`OPEN NET` opens a channel to another computer instead of a file: `tcp://host:port`, or `tls://host:port` for an encrypted one (the machine's host does the encryption). The channel is both read and written, as the protocol has it: IRC, a telnet BBS, a Gemini page … `link://name` is the link cable to another Nova 68 on the same computer, the one that opens the same name ([System](26-system.md#the-link-cable)): what one prints the other reads, and until the other is there the channel waits. With a server before the name, `link://nova.example.org/name`, the other can be anywhere on the internet, and `link://name?4` is a room for up to four. `examples/basic/trails.bas` is a game for two on two machines over it.

| Command | Does |
|---|---|
| `OPEN NET n, "tls://host:port"` | Opens a connection on channel n; it is made while the program goes on, and what is printed waits until then |
| `PRINT #n, …` | Sends the text; the line ends with CR LF, as the net's protocols want (`;` at the end sends none) |
| `INPUT #n, a$ …` | The next line that comes, without its CR LF: it waits until a whole line has come (or the other end closes it) |
| `LOC(n)` | The bytes that have come and are not read yet: 0 when nothing has, so a program can go on with other things |
| `EOF(n)` | True once the other end has closed it and everything it sent is read |
| `CLOSE n` | Closes it; what is still to be sent goes first |

A connection that cannot be made, or breaks, is an error when it is next read or printed to (`ON ERROR` catches it). The first time a program connects to a place, Nova 68 asks whether it may ([System](26-system.md#connections-over-the-net)); until it is answered the connection is being made. In the web version it goes through the page's server, if that has the relay; without it `OPEN NET` is an error. In an app, ask `LOC(n)` before `INPUT #`, so that its window does not wait for the line.

A Gopher server's menu: the request is an empty line, the answer its lines, and then it closes.

```
OPEN NET 1, "tcp://gopher.floodgap.com:70"
PRINT #1, ""
DO
  IF LOC(1) > 0 THEN INPUT #1, L$ : PRINT L$
  WAIT VBL
LOOP UNTIL EOF(1)
CLOSE 1
```

## The printer

The machine has a 9-pin dot matrix printer (see System: HOST_PRNWRITE). Its printouts are PDFs in `/Printouts`, on green-bar fan-fold paper, and the Printer app shows them printed and heard.

| Statement | What it does |
|---|---|
| `LPRINT …` | Prints on the printer, as `PRINT` does on the screen; `,` a tab, `;` none after it. `CHR$(27)` sends the printer's codes: `LPRINT CHR$(27); "E"; "bold"; CHR$(27); "F"` |
| `LPRINT END ["name"]` | What `LPRINT` has sent printed now, as `/Printouts/name.pdf` (`Printout` without one; `name 2` … if it is there). The program's end does it too. In an app (`APP`) the printout is named as its window without a name, and opens in the Printer to be watched, as the editor's do |

```
LPRINT CHR$(27); "W1"; "SCORES"; CHR$(27); "W0"
FOR I = 1 TO 10
  LPRINT I; ". "; NAME$(I), SCORE(I)
NEXT
LPRINT END "Scores"
```

## Errors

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
