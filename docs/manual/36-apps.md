# Apps

An app is a program that NovaOS runs in a window of its own, beside its other windows, instead of a program that takes the machine over. Its file ends in `.app`, and a double-click opens it. NovaOS loads it into a room of its own, as large as it takes, moved there by the ROM (`ROM_LOADAT`), and calls it with what happens to its window: opened, to be drawn, pressed, a file given to it, a frame gone, closed. The app does its part and returns, so that NovaOS and the other windows go on. Each window has its own copy of the app, with its own variables.

`HD/examples/apps/controls` is an example: a button that counts, a box to tick, segments and a slider. NovaOS's music player is an app too, `HD/system/apps/player.s`: a larger one, with a list, files given to it, and a song that plays.

## The header

An app is built as any program, and starts with this header. In NovaOS a double-click on its source builds it and opens it in its window (the program beside it is an app when it starts with `"NAPP"`); outside it, `rmac -p` or nova68-asm make it, and an app's file is named `.app` to be opened with a double-click.

```asm
        include "nova68.i"
        text
        dc.l    "NAPP"          ; APP_MAGIC
        dc.l    event           ; APP_EVENT: its event routine
        dc.w    240,130         ; APP_W, APP_H: its contents' size
        dc.l    title           ; APP_TITLE: its name, for the title bar
        dc.l    0               ; APP_MEMORY: memory it wants after its BSS
        dc.l    0               ; APP_TYPES: the kinds of file it opens, or 0
        dc.l    0               ; APP_ICON: its icon, or 0 for NovaOS's
```

The title is read each time the title bar is drawn, so an app may change it: the player shows the song that plays there.

## Its icon

`APP_ICON` points to the app's icon: 32 × 32 pixels, a byte each, colours of NovaOS's palette (`HD/system/palette.bin`; `HD/system/assets.i` names the interface's, such as `C_RED` = 19), 0 see-through. NovaOS shows it for the app's file in folder windows, in the Dock and while it is dragged, and makes a small one of it for lists, each 2 × 2 of it a pixel. With 0 the app has NovaOS's icon for apps. NovaOS reads it from the file and keeps it, and reads it again when the folder is read again.

```asm
        dc.l    icon            ; APP_ICON
        …
        data
icon:   incbin  "myapp_icon.bin"   ; 1024 bytes
```

The player's is drawn by `HD/system/make_assets.py`, as NovaOS's own icons are, into `HD/system/apps/player_icon.bin`.

## Its room

The room holds the app's text, data and BSS (cleared, as for any program), and after them as much memory as `APP_MEMORY` asks for, which is not cleared: a label at the end of its BSS is where that memory starts. It is for what is large and filled anyway, such as a file read into it; the player asks for 32 MB there for its song, so that opening it does not wait for 32 MB to be cleared. All the apps' rooms share 44 MB: an app that does not fit beside those open does not open.

```asm
        bss
count:  ds.l    1
song:   ds.l    1               ; the last: APP_MEMORY bytes from here are the app's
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
| `EV_FILE` (6) | A file given to it | D1 = its path from the drive's top (`"/Music/song.mod"`), D2 = 0 opened with it, 1 dropped on its window (a folder's path ends with `/`) |
| `EV_SCROLL` (7) | The wheel turned over its window | D1 = steps, more than 0 down |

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

## Files

A file or a folder dragged from a folder window and let go on an app's window is given to the app (`EV_FILE`, D2 = 1).

An app says which files it opens with `APP_TYPES`: their extensions, in small letters, each ending with 0 and an empty one after the last. When a file is double-clicked, NovaOS looks through the apps in `system/apps/` for the first whose list has its extension, opens that app (or brings its window to the front, if it is open) and gives it the file (`EV_FILE`, D2 = 0). The folder is read at each double-click, so an app put there opens its files at once. Only a file with no such app is opened as NovaOS itself opens it: a program run, a source built, a picture shown, the rest as text. The player opens songs that way:

```asm
        dc.l    song_exts       ; APP_TYPES
        …
        data
song_exts:
        dc.b    "n68s",0,"amostrk",0,"mod",0,"xm",0,"ym",0,"sid",0,0
```
 The app reads files with the ROM's calls (`ROM_OPEN`, `ROM_READ`, `ROM_LOAD`) and the host's (`HOST_DIRINFO` lists a folder, `HOST_SONG` makes a song an `.n68s`).

## Keys

A key typed comes as a character (D1) and as the key (D2) too, so an app takes characters for what is typed and keys for Return, the arrows, Backspace and Esc. Keys with Cmd or Ctrl are NovaOS's: Cmd+W closes the window.

An app's window keeps its size; it has no zoom button.
