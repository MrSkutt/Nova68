# Apps

An app is a program that NovaOS runs in a window of its own, beside its other windows, instead of a program that takes the machine over. Its file ends in `.app`, and a double-click opens it. NovaOS loads it into a room of its own (1 MB), moved there by the ROM (`ROM_LOADAT`), and calls it with what happens to its window: opened, to be drawn, pressed, a frame gone, closed. The app does its part and returns, so that NovaOS and the other windows go on. Each window has its own copy of the app, with its own variables.

`HD/examples/apps/controls` is an example: a button that counts, a box to tick, segments and a slider.

## The header

An app is built as any program, and starts with this header. In NovaOS a double-click on its source builds it and opens it in its window (the program beside it is an app when it starts with `"NAPP"`); outside it, `rmac -p` or nova68-asm make it, and an app's file is named `.app` to be opened with a double-click.

```asm
        include "nova68.i"
        text
        dc.l    "NAPP"          ; APP_MAGIC
        dc.l    event           ; APP_EVENT: its event routine
        dc.w    240,130         ; APP_W, APP_H: its contents' size
        dc.l    title           ; APP_TITLE: its name, for the title bar
```

## Events

NovaOS calls the event routine with D0 = what happened, D1 and D2 its values. The routine may change any register but the stack pointer, and returns with `RTS`, its answer in D0.

| D0 | What happened | D1, D2 |
| --- | --- | --- |
| `EV_OPEN` (0) | Its window opened (also when NovaOS starts again with it) | – |
| `EV_DRAW` (1) | Draw your contents | Their width, height |
| `EV_PRESS` (2) | Pressed in its contents | x, y in them |
| `EV_KEY` (3) | With its window in front: a character typed, or a key pressed | D1 = the character (Unicode), or 0 and D2 = the key (`KEY_…`: Return, the arrows, Backspace, Esc …) |
| `EV_TICK` (4) | A frame has gone | – |
| `EV_CLOSE` (5) | Its window closes | – |

The answer is bits: `APP_REDRAW` (1) to be drawn again (an `EV_DRAW` follows), `APP_CLOSE` (2) to close its window, or 0.

## Drawing

Before each call NovaOS makes its window's contents the ROM's canvas, 0, 0 their top left, white. The app draws with the ROM's drawing calls and controls ([The system ROM](34-rom.md), calls 23–38), which draw as NovaOS draws its own: `ROM_GUIBUTTON`, `ROM_GUICHECKBOX`, `ROM_GUISEGMENTS`, `ROM_GUISLIDER`, `ROM_GUIFIELD`, `ROM_GUILISTROW`, `ROM_GUISTEPPER`, with text by `ROM_GFXTEXT`. `ROM_GUIHIT` tells whether a press was on one of them. The theme's colours (`ROM_GUITHEME` with A0 = 0 gives where they are) are NovaOS's palette's.

```asm
event:  cmp.l   #EV_DRAW,d0
        bne.s   .press
        lea     label,a0
        moveq   #16,d1          ; x
        moveq   #32,d2          ; y
        moveq   #90,d3          ; width
        moveq   #22,d4          ; height
        moveq   #1,d5           ; the default button
        rom     ROM_GUIBUTTON
        moveq   #0,d0
        rts
.press: cmp.l   #EV_PRESS,d0
        bne.s   .none
        move.l  d1,d5           ; the point
        move.l  d2,d6
        moveq   #16,d1
        moveq   #32,d2
        moveq   #90,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .none
        addq.l  #1,count
        moveq   #APP_REDRAW,d0  ; drawn again, the count new
        rts
.none:  moveq   #0,d0
        rts
```

A key typed comes as a character (D1) and as the key (D2) too, so an app takes characters for what is typed and keys for Return, the arrows, Backspace and Esc. Keys with Cmd or Ctrl are NovaOS's: Cmd+W closes the window.

An app's window keeps its size; it has no zoom button.
