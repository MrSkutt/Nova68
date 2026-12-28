# Input

The input chip collects the keyboard, typed text, the mouse and four game controllers. Key presses and typed characters come in two queues, so none is lost between frames, and the keys held down are also in a map that can be read at any time.

## Reading the keyboard

```asm
.next:  move.l  INP+INP_KEY,d0                  ; the next key event, 0 = none
        beq.s   .done
        bpl.s   .next                           ; released (INP_PRESSED is the top bit)
        and.l   #$FFFF,d0
        cmp.w   #$29,d0                         ; Esc
        beq     quit
        bra.s   .next
.done:
        ; held down now? The arrow keys: Right $4F, Left $50, Down $51, Up $52
        btst    #($4F&7),INP+INP_KEYS+($4F>>3)
        bne     right
```

Key codes are USB HID usage IDs: A is `$04`, Return `$28`, Esc `$29`, Space `$2C`. Typed text comes in `INP_CHAR` as Unicode, with the keyboard's layout and Shift already applied, which is what a text field wants.

## Controllers and the mouse

Controller *n* is at `INP + INP_PAD + n · INP_PAD_SIZE`: the buttons in `PAD_BUTTONS`, the sticks as signed words, the triggers 0–32767. After reset the keyboard also plays controller 0 (`INP_KEYPAD`), with the arrow keys and Z/X, so a game that reads controller 0 works without one. The mouse is in machine pixels, whatever the window's size.

```asm
        move.w  INP+INP_PAD+PAD_BUTTONS,d0      ; controller 0
        btst    #12,d0                          ; PAD_LEFT ($1000)
        bne     left
        move.w  INP+INP_MOUSE_X,d1
        move.w  INP+INP_MOUSE_Y,d2
```

### Input – $FF04 0000

Keyboard, mouse and up to four game controllers. Key codes are USB HID usage IDs, the same as SDL scancodes: A–Z = $04–$1D, 1–9, 0 = $1E–$27, Return $28, Esc $29, Backspace $2A, Tab $2B, Space $2C, F1–F12 $3A–$45, Right/Left/Down/Up $4F/$50/$51/$52, and the modifiers $E0–$E7.

| Offset | Name | Size | Description |
| --- | --- | --- | --- |
| $00 | INP_KEY | L | Next key event, read as a long (it pops the queue): the key code, with bit 31 set when pressed and clear when released. 0 = queue empty |
| $04 | INP_CHAR | L | Next typed character as Unicode (pops). Return = 10, Backspace = 8, Tab = 9, Esc = 27. 0 = queue empty |
| $08 | INP_MODS | W | Held modifiers: bit 0 Shift, 1 Ctrl, 2 Alt, 3 Cmd/Win |
| $0A | INP_CTRL | W | RW. Bit 0: the keyboard plays controller 0 (on after reset). Bit 1 (`INP_HIDEPOINTER`): the program draws its own pointer, so the computer's is hidden over the picture |
| $10 | INP_MOUSE_X | W | Mouse x in machine pixels, signed (can be outside the screen) |
| $12 | INP_MOUSE_Y | W | Mouse y. A long read at $10 gives x << 16 \| y |
| $14 | INP_MOUSE_BTN | W | Bit 0 left, 1 right, 2 middle |
| $16 | INP_MOUSE_WHEEL | W | Wheel steps since the last read, signed. Reading clears it |
| $18 | INP_MOUSE_CLICKS | W | Bit n: button n was pressed and let go again without `INP_MOUSE_BTN` being read while it was held, a click too short for a busy program to see. Reading clears it |
| $1A | INP_MOUSE_PRESSED | W | Bit n: button n has been pressed since this was last read, held still or not. A program that was busy, and finds a button held that it had seen held, can tell that it was let go and pressed again meanwhile: the second click of a quick double-click. Reading clears it |
| $40 + n·$10 | INP_PAD | 16 bytes | Controller n = 0–3, see below |
| $100 | INP_KEYS | 32 bytes | Held keys: bit k & 7 of byte k / 8 = key k is held |

Each controller:

| Offset | Name | Size | Description |
| --- | --- | --- | --- |
| $0 | PAD_BUTTONS | W | Bit 0 A, 1 B, 2 X, 3 Y, 4 LB, 5 RB, 6 Back, 7 Start, 8 left stick, 9 right stick, 10 up, 11 down, 12 left, 13 right, 14 Guide |
| $2 | PAD_CONNECTED | W | Bit 0 = connected |
| $4 | PAD_LX | W | Left stick x, −32768–32767 |
| $6 | PAD_LY | W | Left stick y (down is positive) |
| $8 | PAD_RX | W | Right stick x |
| $A | PAD_RY | W | Right stick y |
| $C | PAD_LT | W | Left trigger 0–32767 |
| $E | PAD_RT | W | Right trigger 0–32767 |

- **Queues:** both queues hold 64 entries; when one is full, the oldest entry goes. Each key event and each character raises interrupt level 2 (vector $68). Programs that poll can ignore the interrupt.
- **Key events or characters?** Use INP_KEY or INP_KEYS for games (which key, held or not), and INP_CHAR for typing text (the host's keyboard layout, dead keys and Shift are already applied).
- **A pointer of its own:** a program that draws the mouse pointer itself (a sprite, as NovaOS does) sets `INP_HIDEPOINTER`, and the machine's window and the web page hide the computer's pointer over the picture, so that only one shows. The ROM clears it before each program, and a reset does.
- **The keyboard as controller 0:** while INP_CTRL bit 0 is set, the arrows give the d-pad, Z = A, X = B, A = X, S = Y, Return = Start and Tab = Back, on top of a real controller 0. Clear the bit to stop it.
- **Whether a controller works** is seen in NovaOS's app *Controllers* (*Apps → System*), which calls them 1 – 4. While `INP_KEYPAD` is set, `PAD_CONNECTED` of controller 0 is 1 without one; clear the bit a moment to know, as the app does.
- **The host keeps** F12 (reset; Shift+F12 a hard reset) and Cmd+Q / Ctrl+Q (quit). All other keys, Esc included, go to the machine.

```asm
        lea     INP,a5
.keys:  move.l  INP_KEY(a5),d0          ; the next key event
        beq.s   .done
        cmp.l   #INP_PRESSED|$29,d0     ; Esc pressed?
        beq     quit
        bra.s   .keys
.done:  move.w  INP_PAD+PAD_BUTTONS(a5),d0
        btst    #10,d0                  ; up on controller 0 (or the arrow key)
```
