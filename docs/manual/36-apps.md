# Apps

An app is a program that NovaOS runs in a window of its own, beside its other windows, instead of a program that takes the machine over. Its file ends in `.app`, and a double-click opens it. NovaOS loads it into a room of its own, as large as it takes, moved there by the ROM (`ROM_LOADAT`), and calls it with what happens to its window: opened, to be drawn, pressed, a file given to it, a frame gone, closed. The app does its part and returns, so that NovaOS and the other windows go on. Each window has its own copy of the app, with its own variables.

`HD/examples/apps/controls` is an example: a button that counts, a box to tick, segments and a slider. NovaOS's music player is an app too, `HD/system/apps/player.s`: a larger one, with a list, files given to it, and a song that plays. So is its editor, `HD/system/apps/editor.s`: a menu of its own, a window for each file that can be sized, keys with Cmd and Alt, dragging, and programs it builds and runs.

## A new app

In NovaOS, *New → Basic App* or *New → Assembler App* (or the same with the right button in a folder) makes an app to start from: a folder of its own, `untitled app` (then `untitled app 2` …), in the folder in front, its files named as it, and its source opened in the editor. Each runs as it is: Alt+X builds it into an `.app` beside it and opens its window, a message and a button that counts its presses.

- **Basic App:** `untitled app.bas` and its form, `untitled app.form`. `APP` makes the program an app whose window is the form; a double-click on the form opens it in the form designer, which places the controls and names them. A button named `Hello` calls `PROC Hello_Click` when it is pressed, and `CONTROL TEXT ID_MESSAGE, …` changes the label named `Message` (see [Forms](#forms) and the Basic chapters).
- **Assembler App:** `untitled app.s`, the header NovaOS reads, an event routine that draws its window with the ROM (`ROM_GFXFILL`, `ROM_GFXTEXT`, `ROM_GUIBUTTON`), answers a press on its button (`ROM_GUIHIT`) with `APP_REDRAW`, and a menu of its own, *App → Start Again*. It assembles with rmac too, byte for byte the same: `rmac -p -m68040 -i<sdk> -o "untitled app.app" "untitled app.s"`.

Rename the folder and its files as you like (the Basic program names its form in its `APP` line).

The editor on the computer makes the same apps: *File → New Basic App…* or *New Assembler App…* asks for its name (its folder's, its files' and its window's title) and where its folder goes in one dialog (the folder the last app was made in, else the project's, else Documents; **Choose…** for another), and says there what is wrong before it is made (a name an app cannot have, a folder not there, an app of that name there already). It opens that folder as the project and the source in a tab; Run builds it and opens it in NovaOS.

Both make them from the templates in `system/templates`: `Basic App.bas`, `Basic App.form` and `Assembler App.s`, in which `{name}` is where the app's name goes. Change them, and the apps made after start from yours. The other things *New* makes come from there too: `Basic Program.bas`, `Assembler Source.s` and `Form.form` (and the editor's *File → New* and *New Basic Program*).

The rest of this chapter is what an app can do.

## In the editor

In the editor on the computer, Run (F5) builds an app's source, assembler or Basic, into an `.app` and starts the machine with NovaOS, which opens it; its folder is the drive, and when it has no `system` folder NovaOS comes from a copy of HD's, made for the run. NovaOS loads an app where it has room and tells the host where (`HOST_APPLOADED`): the machine stops there for a moment, the editor moves the app's lines to that address, sets its breakpoints, and goes on, so breakpoints, stepping and the variables work in the app as in any program. **F5 again** while the machine runs with the app on its drive builds it and opens it again in NovaOS as it runs, without starting the machine again: the app is told that NovaOS makes way (`EV_LEAVE`, what must be saved, saved), what it keeps (`APP_KEEP`) is kept, its windows close, and the new build opens where its window was, as NovaOS starting again opens it (`EV_OPEN` with D1 = 1, what it kept given back), so an app that keeps where it was carries on from there; the debugger's lines and breakpoints follow it. The host asks it of NovaOS with `HOST_APPRELOAD`.

The editor has a form designer of its own, as Visual Basic has: Graphics → Form Designer, or a `.form` opened from the project folder. The toolbox puts a control where the form is clicked; a control is moved by dragging, sized by its corner, stepped with the arrows (Shift sizes), duplicated with Cmd+D, taken out with Delete, and Cmd+Z undoes; its properties are typed at the right. Saving writes the form and its ids beside it (`x_form.i`). Under the properties are its events (a field's Change, Enter and Click, the others' Click; with no control chosen the form's Tick and Key), a ✓ by those that have code: a double-click on one, or Code, goes to it, made if it is not there. A double-click on a control goes to its first event's code: in the Basic program whose `APP` is the form, its `PROC Name_Click` (a field's `PROC Name_Change`), made at the end if it is not there yet; in an assembler source that takes the form in, the first line that uses its id. With no program for the form yet, a new Basic program is made beside it.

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
        dc.l    0               ; APP_MENU: its menu in the menu bar, or 0
        dc.l    0               ; APP_KEEP: what NovaOS keeps for it, or 0
        dc.l    0               ; APP_FLAGS: APPF_SIZE, APPF_DOCS, APPF_FILLS, APPF_RIGHT
```

The title is read each time the title bar is drawn, so an app may change it: the player shows the song that plays there. The Apps menu names an app in `system/apps` by it too (*To Do*, *Deep Field*), when the title is in its file; one that is made as it runs (in its BSS) leaves the menu its file's name, with a capital.

## Its icon

`APP_ICON` points to the app's icon: 32 × 32 pixels, a byte each, colours of NovaOS's palette (`HD/system/palette.bin`; `HD/system/assets.i` names the interface's, such as `C_RED` = 19), 0 see-through. NovaOS shows it for the app's file in folder windows, in the Dock and while it is dragged, and makes a small one of it for lists, each 2 × 2 of it a pixel. With 0 the app has NovaOS's icon for apps. NovaOS reads it from the file and keeps it, and reads it again when the folder is read again.

```asm
        dc.l    icon            ; APP_ICON
        …
        data
icon:   incbin  "myapp_icon.bin"   ; 1024 bytes
```

The player's is drawn by `tools/assets/system/make_assets.py`, as NovaOS's own icons are, into `HD/system/apps/player_icon.bin`.

## Its room

The room holds the app's text, data and BSS (cleared, as for any program), and after them as much memory as `APP_MEMORY` asks for, which is not cleared: a label at the end of its BSS is where that memory starts. It is for what is large and filled anyway, such as a file read into it; the player asks for 8 MB there for its song (the largest of a few hundred tried was 1.7 MB as an `.n68s`), so that opening it does not wait for them to be cleared. All the apps' rooms share the RAM NovaOS does not take itself, up to the stack's last megabyte: some 95 MB with the screen 640 × 360, 85 MB with 1280 × 720 (the activity monitor shows how much). An app that does not fit beside those open does not open.

```asm
        bss
count:  ds.l    1
song:   ds.l    1               ; the last: APP_MEMORY bytes from here are the app's
```

What it needs only now and then, or more of as it goes, an app asks for while it runs: `ROM_MEMALLOC` gives a block of the apps' memory (from its top down, where no app's room or other block is), `ROM_MEMFREE` gives it back, and NovaOS frees what is left of an app's when its window closes. With D1 = −1 it tells the most there is in one block. A block is not kept when NovaOS starts again after a program: the app asks again at `EV_OPEN`.

```asm
        move.l  #640*360,d1             ; a picture's bytes
        moveq   #MEM_CLEAR,d2           ; cleared (0: as it is)
        rom     ROM_MEMALLOC            ; → D0 = the block, 0 if there is not room
        tst.l   d0
        beq     no_room
        move.l  d0,picture
        …
        move.l  picture,a0              ; done with it
        rom     ROM_MEMFREE
```

## Events

NovaOS calls the event routine with D0 = what happened, D1, D2 and D3 its values. The routine may change any register but the stack pointer, and returns with `RTS`, its answer in D0.

| D0 | What happened | D1, D2 |
| --- | --- | --- |
| `EV_OPEN` (0) | Its window opened: the first event it is given, before its first `EV_DRAW` | D1 = 1 when NovaOS starts again with it, what it kept back in its `APP_KEEP`; D2 = NovaOS's information (below) |
| `EV_DRAW` (1) | Draw your contents | Their width, height |
| `EV_PRESS` (2) | Pressed in its contents | x, y in them; D3 = the keys held (`MOD_SHIFT`, `MOD_CTRL`, `MOD_ALT`, `MOD_CMD`) and `MOD_DOUBLE` for a double-click's second click; `MOD_RIGHT` for the right button or a Ctrl+click (with `APPF_RIGHT`) |
| `EV_KEY` (3) | With its window in front: a character typed, or a key pressed | D1 = the character (Unicode), or 0 and D2 = the key (`KEY_…`); D3 = the keys held. Cmd+W and Cmd+M stay NovaOS's |
| `EV_TICK` (4) | A frame has gone | D1 = 1 if its window is in front; D2, D3 = the pointer in its contents (perhaps outside them): Paint shows its brush there |
| `EV_CLOSE` (5) | Its window closes | – (answer `APP_STAY` to keep it open and ask first) |
| `EV_FILE` (6) | A file given to it | D1 = its path from the drive's top (`"/Music/song.mod"`), D2 = 0 opened with it, 1 dropped on its window (a folder's path ends with `/`); D3 = a line to show (from 1), or 0 |
| `EV_SCROLL` (7) | The wheel turned over its window | D1 = steps, more than 0 down; D2, D3 = the pointer in its contents |
| `EV_MENU` (8) | An item of its menu chosen | D1 = the item's id |
| `EV_DRAG` (9) | Each frame the button is held after a press in it | D1, D2 = the pointer (outside its contents too) |
| `EV_LEAVE` (10) | NovaOS makes way for a program, starts again, or is shut down | – (save what must be saved) |

The answer is bits: `APP_REDRAW` (1) to be drawn again (an `EV_DRAW` follows), `APP_CLOSE` (2) to close its window, `APP_STAY` (4) to keep it open when it closes, `APP_RUN` (8) to run the program A0 names (a source is built first, an app opened), `APP_RELOAD` (16) when it has saved or made a file, so that NovaOS's folder windows read their folders again and show it, `APP_OPEN` (32) to open the file or folder A0 names as a double-click would (a folder in a window of its own, `/` the drive's), `APP_EDIT` (64) to open the file A0 names as text, in the editor (a picture in Paint), `APP_QUIT` (128) to close window A0 (its number) as its close button does (an app is asked first, `EV_CLOSE`), `APP_FRONT` (256) to bring window A0 to the front, out of the Dock, `APP_LINE` (512) with `APP_EDIT` to show line A1 (from 1) of the text, or 0, `APP_REDRAWALL` (4096) for all its windows to be drawn again, `APP_POPUP` (2048) for a menu at the pointer (see below), `APP_RESIZE` (1024) for its window's contents to be the size A1 tells (its width in the upper word, its height in the lower; as large as the screen has room for, the window moved so that all of it is on the screen), drawn whole; this one an app may also answer to `EV_OPEN`, `APP_HIDE` (8192) for its window to be off the screen and not in the Dock, the one behind it in front, while the app goes on having its `EV_TICK`, and `APP_SHOW` (16384) for it to be there again, in front. The terminal (`system/apps/terminal.s`) answers so to its `run`, `open` and `edit`, the activity monitor to its Close and Show, Find to a line found in a text, and Snapshot hides itself while it takes its picture.

**NovaOS's information.** `EV_OPEN` gives in D2 the address of what NovaOS tells about itself (`NI_…` in `nova68.i`), which it keeps up to date: `"NOSI"` and its version (4), the CPU's share of each of the last 128 seconds (`NI_HISTORY`, a ring, `NI_HISTORY_AT` its newest, $FF for the seconds before NovaOS started) and of the last second (`NI_CPU`, in tenths of a percent: all the CPU did, interrupts too, from the cycles it waited in `STOP`, `SYS_IDLE_COUNT`), the RAM's size, NovaOS's memory and the apps' pool (`NI_SYSTEM`, `NI_SYSSIZE`, `NI_POOL`, `NI_POOLSIZE`), the frames it has drawn, and an entry for each window (`NI_LIST`, window *n* the *n*th, `WI_SIZE` each): its kind (`WK_FOLDER`, `WK_APP`, `WK_PICTURE`, `WK_OTHER`, 0 not open), whether it is in front or in the Dock (`WF_…`), an app's room and its size, the bytes of the blocks it asked for (`WI_BLOCKS`), its app's share of the CPU in the last second, and its title; the apps' blocks, where each is (`NI_BLOCKS`, `NI_BLOCKCOUNT` of them, `BI_ADDR` and `BI_LEN`); and, from version 4 on, the windows' pictures: `NI_PICTURES` is how far into it their table begins, `NP_SIZE` bytes a window, with its place and size on the screen, its frame too (`NP_X`, `NP_Y`, `NP_W`, `NP_H`), its pixels, a byte each, also where others cover it (`NP_PIXELS`), how far forward it is (`NP_ORDER`, 1 the rearmost, 0 not on the screen) and its folder's, file's or app's path (`NP_PATH`). An app's share NovaOS measures with the beam (`VID_BEAM`) and the frame counter, around each call of it. The activity monitor (`system/apps/monitor.s`) shows it all, Snapshot (`system/apps/snapshot.s`) takes a window's picture from it, and Keyboard Shortcuts begins at the app that was in front.

**A PNG of one's own.** `HD/system/pngmake.s`, included as source, makes a PNG file of pixels in memory, packed: `png_make_file` takes them a byte each with their palette, or three bytes each for sixteen million colours, and gives the bytes to save.

## Forms

An app's window can be laid out as a form: a file (`.form`) that holds its controls, each a kind (a label, a button, a box to tick, segments, a slider, a field, a stepper, a frame, options, a list, a popup, a bar), a place and size, a text, a name and an id. The form designer makes it (`HD/system/apps/designer.s`, an app): a double-click on a `.form` opens it, and File → New Form makes one in the folder in front. At its left the toolbox: pick a kind, then click on the form to put one there; Arrow chooses. A control is moved by dragging and sized by dragging its corner (the arrows step it, Shift with them sizes it, Delete takes it out, Cmd+D duplicates it); at the right its properties are typed (Name, Text, Id, X, Y, W, H; the items of segments, options, a list or a popup as `One|Two|Three`) and its flags ticked, and with nothing chosen the form's title and size. Cmd+Z undoes (or the Edit menu's Undo), as far back as 32 changes, and Shift+Cmd+Z does it again. Alt+S saves; the Form menu has Open (Cmd+O) and Save As (Shift+Alt+S), each in the file sheet ([Getting started](11-getting-started.md)), Save, Duplicate, Delete, Bring to Front and Send to Back; a form without a file asks for its name when it is saved. Saving `x.form` also writes `x_form.i` beside it, its controls' ids for assembler, a line for each control with a name and an id (`ID_PRESS        equ     1`), so a program takes them in with `include "x_form.i"` and keeps up with the form. `tools/form.py` shows any form (`python3 tools/form.py x.form`). The app takes it in with `incbin`, and the ROM draws it and says what was pressed, so assembler and Basic use the same form:

```asm
draw:   lea     form,a0
        lea     values,a1               ; a long for each id, from 1
        moveq   #0,d1                   ; (no field with the cursor)
        rom     ROM_FORMDRAW
        …
press:  lea     form,a0                 ; D1, D2 the point
        lea     values,a1               ; (for its lists and popups)
        rom     ROM_FORMHIT             ; → D0 = the id, its upper word the part
        cmp.w   #ID_PRESS,d0            ; (from controls_form.i)
        …
form:   incbin  "controls.form"
values: ds.l    5
```

A control's value is the long for its id, and `ROM_FORMHIT` gives the part of it pressed in D0's upper word. What a press does to the value is the app's to do:

| Kind | Its value | The part pressed |
| --- | --- | --- |
| label, button, field | a text in place of the form's (0: the form's) | – |
| box to tick | not 0: ticked | – |
| segments, options | the one chosen, from 0 | the one there |
| slider | 0–1000 | the value there (held, `EV_DRAG` goes on with it) |
| stepper | a text in place of the form's | $FFFF its <, 1 its > |
| list | the one chosen in its low word ($FFFF none), the first shown in its upper | the item there ($FFFF none); on its scroll bar $8000 + the first to show |
| popup | the one chosen in its low word, its menu open while its upper word is not 0 | itself $FFFF (open or close its menu); in its open menu the item there |
| bar | how far, 0–1000 | – |
| frame | – | – |

The items of segments, options, a list or a popup are the form's, or the program's: `ROM_FORMTEXT` points a control at a text of the program's (each item ending with 0, an empty one after the last), which is read where it is each time the form is drawn. An open popup's menu is drawn over the rest, under the popup or over it if the form has not room under it, and `ROM_FORMHIT` gives it first; a press elsewhere should close it. A list shows as many rows as fit, 16 high, and a scroll bar when there are more; the ROM keeps its first shown as far as it can go when it draws, and `EV_SCROLL` gives the pointer, so that the wheel can scroll the list under it. `ROM_FORMFIND` gives a control's record, for its place. The calculator, the player and the examples `controls` and `gallery` are laid out so: `HD/examples/apps/gallery` has one of each kind, the same app in assembler (`gallery_asm.s`) and in Basic (`gallery.bas`). In Basic, `APP "x.form"` makes a program an app whose window is its form, and its controls call its PROCs ([Basic: Apps](41-basic.md)); `HD/examples/apps/counter` is one.

**More than one form.** An app may have as many forms as it likes, each taken in with `incbin`, and show one or another in its window: it draws the one shown and asks `ROM_FORMHIT` of it, each with values of its own, and when it shows another it answers `APP_REDRAW | APP_RESIZE` with A1 = the form's size, so that its window fits it (a form's width and height are its words at `FORM_W` and `FORM_H`, so `move.l FORM_W(a0),a1` gives both). Its title may follow too: NovaOS reads `APP_TITLE` each time it draws the title bar.

```asm
show:   move.l  d0,shown                ; the form to show: settings, say
        move.l  d0,a0
        move.l  FORM_W(a0),a1           ; its width and height
        move.l  #APP_REDRAW|APP_RESIZE,d0
        rts
```

**Windows of its own.** An app may open more windows than its first, each of its own number (1–15): `ROM_APPWINDOW` opens one, its contents' size in D2 and D3 and its title in A0 (the app's text, which NovaOS reads each time it draws the title bar), in the middle of its first window and in front of it; asked for one that is open, it brings it to the front as it is asked now, and asked for number 0, the app's first window (to ask something there, when what was chosen in another needs it). With D4 = 1 it is a dialog: while it is open the app's other windows wait, and a press on one of them beeps and brings the dialog forward. Every event says in D4 which of the app's windows it happened in (0 its first), and the app draws and answers for that one: `APP_REDRAW` and `APP_RESIZE` are for it, and `APP_REDRAWALL` (4096) draws all of the app's windows again. `ROM_APPWINCLOSE` closes one (it is not asked, `EV_CLOSE`); with 0, all of them, and the app ends. Its close button asks the app (`EV_CLOSE`, D4 its number, `APP_STAY` keeps it open), and closing its first window closes the others. They are the app's: one room, one `EV_OPEN`, one `EV_TICK` a frame (in its first window), and NovaOS does not keep them when it starts again (the app opens them again at `EV_OPEN`, D1 = 1, if it wants).

```asm
        moveq   #1,d1                   ; its window 1: settings, a dialog
        move.l  #200,d2
        move.l  #120,d3
        lea     txt_settings(pc),a0
        moveq   #1,d4
        rom     ROM_APPWINDOW
        …
event:  tst.l   d4                      ; which window: 0 the first, 1 settings
        bne     settings
```

`HD/examples/apps/notes/notes_asm.s` is an app so: its first window a list of notes, New Note… a dialog in a window of its own (its field typed into by the app), About a window beside it, each window drawn and pressed with its own form, and the dialog's Add answering `APP_REDRAWALL`, as the list in the first window has changed; `notes.bas` is the same app in Basic.

The format, big-endian: `"NFRM"`, version (1), width, height, the controls' count (words), the title's place (a long, from the form's start); then each control in 20 bytes: kind and flags (bytes), id, x, y, width, height (words), the text's and the name's places (longs); then the texts, each ending with 0 (the items of segments, options, a list or a popup one after another, an empty one after the last). `nova68.i` names them: `FORM_…`, `CTL_…`, `FK_…` (the kinds), `FF_…` (the flags: bold or the default button, dim, at the right, in the middle, fixed letters).

## Its menu, its size, what is kept

`APP_MENU` points to a menu: its title, then its items as NovaOS's own are, an id word (1 on) and its text (a tab before its keys), a `0, 0` for a line, and `-1` after the last. An item with the id `MENU_SUB` is a submenu: its text points to another menu (its title, shown with an arrow after it, then its items), which opens beside it when the pointer is on it; its items are chosen as the others are. NovaOS shows it after its own menus while the app's window is in front, and gives a choice as `EV_MENU`. An app can have up to four menus in the bar: `MENU_MORE` after a menu's last item, where the `-1` would be, says another follows it at once (its title, its items), and the last of them ends with `-1`. The ids are the app's own across them all, and `EV_MENU` tells no menu apart. Where the bar has no room for them all before the speaker and the clock (a narrow screen, long names), NovaOS shows the first alone, with those after it as submenus under a line at its foot, so nothing is out of reach and the app need not know. NovaOS's Edit menu comes as keys: Cmd+Z, Shift+Cmd+Z, Cmd+X, C, V and A.

**A tick.** An item whose id has `MENU_CHECKED` ($4000) in it has a tick before it: an option that is on (a grid shown), or the one chosen of several (a tool). The app sets and clears it in its own menu as things change, and `EV_MENU` gives the id without it. Paint, the tracker and the Map Editor keep theirs so on each event, a few instructions:

```
ticks:  and.w   #$FFFF-MENU_CHECKED,mi_grid
        tst.w   grid
        beq.s   .done
        or.w    #MENU_CHECKED,mi_grid
.done:  rts
        …
mi_grid: dc.w   M_GRID                  ; (the id, in the menu)
        dc.l    txt_m_grid
```

With `APPF_SIZE` in `APP_FLAGS` its window can be sized and zoomed; `EV_DRAW` gives its size. With `APPF_DOCS` a file opened with it opens a window of its own, or brings forward the one that has it. With `APPF_FILLS` the app fills all its contents itself when it draws (the terminal's are dark), and NovaOS does not make them white first. `APPF_KIND` (bits 8–11) says where the Apps menu lists it: `APPK_DEVELOP`, `APPK_GRAPHICS`, `APPK_MUSIC`, `APPK_INTERNET`, `APPK_GAMES`, `APPK_TOOLS`, `APPK_SYSTEM` or `APPK_OFFICE` (listed after Games), each a submenu of its own; an app of no kind is listed under them.

**The right button.** With `APPF_RIGHT` the right button (and a Ctrl+click) in the app's contents is the app's own: it comes as `EV_PRESS` with `MOD_RIGHT` in D3 (without it, NovaOS shows its window menu, Close and Minimize). To any event an app may answer `APP_POPUP` with A0 = a menu's items, as `APP_MENU`'s are after its title (id, text …, `-1`): NovaOS opens it at the pointer, and an item chosen comes as `EV_MENU`, as from its menu in the bar. Opened from a right press, the item the button is let go on is chosen, as NovaOS's own menus are; let go where it was pressed, the menu stays to be clicked. The browser does so (a link's menu has Open, Download As… and Copy Address, the page's Back, Reload and Copy Page Address), and so do the editor, Paint, Archives, To Do, the Calendar and the terminal. A menu at the pointer shows no keys after its items, and may have submenus (`MENU_SUB`, as Paint's Tool). An app that changes what it shows before its menu opens (the row pressed chosen) answers `APP_POPUP|APP_REDRAW`: it is drawn again, then the menu opens over it.

```
press:  btst    #5,d3                   ; MOD_RIGHT
        beq.s   .left
        lea     my_popup,a0
        move.l  #APP_POPUP,d0
        rts
…
my_popup:
        dc.w    1
        dc.l    txt_copy
        dc.w    -1
```

`APP_KEEP` points to 256 bytes (`APP_KEEPSIZE`) that NovaOS keeps with its window in `novaos.cfg`, and puts back when it starts again, after a program, a reset or a new screen size (`EV_OPEN`, D1 = 1). They start with the file it shows (`"/notes/a.txt"`), so that NovaOS knows which window has a file.

The host keeps a clipboard for every program: `HOST_CLIPPUT` and `HOST_CLIPGET`.

**Work that takes time** needs nothing said: when an app has not returned from its event routine for a third of a second, NovaOS shows the busy pointer, which follows the mouse, until it does.

**Printing.** An app that prints asks first with `ROM_PRINTASK`, and NovaOS shows Print's sheet (the printer, the pages, the copies, the paper, and a preview) and waits for its answer:

```
print:  moveq   #0,d1                   ; its pages: not known
        moveq   #0,d2                   ; the page shown: none
        sub.l   a1,a1                   ; the printer prints the pages and copies chosen
        rom     ROM_PRINTASK
        tst.l   d0
        beq     none                    ; Cancel
        …                               ; HOST_PRNWRITE, HOST_PRNEND: as without it
```

The printer chosen is set by then, and it cuts the pages chosen out of what the app sends and prints them as many times as asked: the app prints as it always did. An app that draws its own pages, as Folio does, gives the pages it has in D1, the one shown in D2 (from 1), and six bytes at A1: it gets the first page, the last (0: to the end) and the copies there as words, and prints those itself. A **Preview** asked for in the sheet is NovaOS's and the host's to see to: the app gets the same answer, sends the same bytes, and the printout is shown and not printed. The path `HOST_PRNEND` gives it is then the preview's, and it is opened in the Printer (`APP_OPEN`) as a printout's is.

For an app that draws its pages as dots there is [printout.s](../../HD/system/printout.s), included as source: `po_ready` says how many dots an inch the printer chosen has, `po_begin` how large a page is, upright or lying, and `po_page` sends a page of a byte a dot, each byte an ink's number, to any of the four printers, in colour to the one that has it. Draft prints with it (`system/apps/draft_print.i`).

## Drawing

Before each call NovaOS makes its window's contents the ROM's canvas, 0, 0 their top left, filled with the window's colour (`C_WHITE`). At `APP_REDRAW` NovaOS draws only the contents again (that colour, then `EV_DRAW`); the window's frame and title bar stay as they are, unless the app's title changed. The app draws with the ROM's drawing calls and controls ([The system ROM](34-rom.md), calls 23–38), the very calls NovaOS draws its own windows, menus and Control Panel with: `ROM_GUIBUTTON`, `ROM_GUICHECKBOX`, `ROM_GUISEGMENTS`, `ROM_GUISLIDER`, `ROM_GUIFIELD`, `ROM_GUILISTROW`, `ROM_GUISTEPPER`, with text by `ROM_GFXTEXT`. `ROM_GUIHIT` tells whether a press was on one of them. The theme's colours (`ROM_GUITHEME` with A0 = 0 gives where they are) are NovaOS's palette's. An app may also draw on its contents itself: `ROM_GFXCANVASGET` (43) gives the canvas's address and its bytes a line, and the blitter draws there as anywhere in memory. Paint (`system/apps/paint.s`) draws its picture so, zoomed by the blitter, its see-through pixels left out with the mask colour, on a band of checks; wait for the blitter (`BLT_CMD` bit 0) before the CPU draws over what it drew.

**Colours and themes.** The person chooses NovaOS's theme in the Control Panel (Light, Dark, …, files in `system/themes`), and it changes the colours of the interface's roles in the palette, 2 to 37: `C_WHITE` (2) is a window's inside, white in Light and dark in Dark, `C_TEXT` (7) its text, light in Dark, and so `C_TITLE`, `C_BORDER`, `C_TEXTDIM`, `C_SEPARATOR`, `C_TRACK`, `C_THUMB`, `C_BUTTON`, `C_STRIPE` and the rest (`HD/system/assets.i`), and `C_ACCENTLIGHT` (10) from the accent and the window's colour. Draw an app's interface in those roles and it follows the theme at once, its window not even drawn again; the ROM's controls do. What must stay as it is whatever the theme is drawn in the colours that do not change: `C_ONACCENT` (255, white) for text and marks on the accent (a row chosen, a default button), `C_SNOW` (255) for white, `C_BLACK` (76), `C_INK` (13, a dark ground: a console's, a player's display) with `C_SILVER` (67, a light grey) on it, the icons' colours (40–75) and the colour cube (76–255). An icon (`APP_ICON`) and a picture are drawn in those only: Paint draws so, and a PNG's colours become NovaOS's only where they are among them. A dark display, such as IRC's, Term's or the player's, stays dark in every theme; text on it in `C_SNOW` or `C_SILVER`, not `C_WHITE`, which Dark makes dark.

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

## Alerts

An app asks with `ROM_ALERT` ([The system ROM](34-rom.md)), as a program does: a message, buttons, a title and an icon, and it waits for the answer. NovaOS shows it in a window of its own in the middle of the screen, its app's name its title, the ROM drawing its box; until it is answered (a click on a button, Return the default, Esc the last) the app waits, NovaOS only following the pointer and drawing, and the click that answers it is the alert's. The app's canvas is as it was after. Not from `EV_DRAW`.

```asm
        lea     ask(pc),a0              ; "Keep the picture?"
        lea     buttons(pc),a1          ; "Keep|Throw Away"
        sub.l   a2,a2                   ; no title
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT               ; → D0 = 1 Keep, 2 Throw Away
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

Without `APPF_SIZE` an app's window keeps its size; it has no zoom button.
