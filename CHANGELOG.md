# Changelog

## Unreleased

### In the browser

- The drive is kept in the browser (IndexedDB): files saved, folders made, moved or deleted, NovaOS's settings and desktop are there the next time. Only what differs from the drive Nova 68 comes with is kept, so a newer NovaOS still comes through. **Your drive** under the machine downloads the drive as a `.zip` or starts over. Nothing is sent anywhere; another browser has a drive of its own.
- At 1280 × 720 the page is as wide as the window, and the picture as large as fits in it (it was at most 1248 pixels wide).
- Docker: `Dockerfile` and `compose.yaml` serve Nova 68 for the browser with Caddy, on port 8068 (HTTPS by setting `NOVA68_ADDRESS`); GitHub builds the image `ghcr.io/mrskutt/nova68` (`latest` from main, a version's number when it is released).
- The kept drive holds more surely: a file a program still has open is kept as far as it is written, and one closed by a reset counts as a change; what is written when the page is left is committed at once; the drive is kept after the machine stopped on an error too; what IndexedDB could not write is tried again; a file that could not be read keeps its record; a record that is not as it should be is passed over, and the page still starts; a browser whose IndexedDB never answers starts without it after 8 seconds.
- The drive's times: a zip's times are its maker's clock, which west of it lay ahead of now, so a program looked newer than its source changed after it and the old one ran. They are moved back as much, the newest now.
- Renaming only the case of a name ("Readme" to "readme") where both are there, in the browser or on Linux, says the name is taken, instead of leaving the file as "readme.renaming-…".
- When the drive does not come as a zip (a firewall or web filter at work may answer for the server, or cut it short), the page says so, instead of `EOCDNotFound` when Start is pressed.
- Docker: Caddy asks the browser to check each file again (`Cache-Control: no-cache`), so an update never mixes an old `main.js` or `hd.zip` with the new WebAssembly.
- Cmd reaches the machine: Cmd+Z, X, C, V, A, O, D and Cmd+Backspace are NovaOS's (its Edit keys, Open, Duplicate, to the Trash), and a Cmd held changes a click or a drag as on the computer; the browser keeps its other Cmd keys. On a Mac, Ctrl with a letter is the machine's too (the editor's Ctrl+Y).

### NovaOS and its apps

- A tracker: *Apps → Tracker* writes music in the songs of the editor's tracker and AMOS Like Basic (`.amostrk`) in NovaOS, on the web too. The order list, the pattern's notes, instruments, volumes and effects; the editor's tracker's keys (the letters a piano, each note heard as it is typed); blocks cut, copied and pasted, transposed; rows in and out, positions and patterns made; undo; the song played from a position, the cursor or a pattern looped, its row lit. The host reads a song into an image the 68k code edits (HOST_TRACKREAD), writes it back with its instruments as they were and the `.n68s` beside it (HOST_TRACKWRITE), and makes what is to be heard an `.n68s` (HOST_TRACKSONG); the image is in the manual's Songs chapter, its parts `TRK_…` in `nova68.i`.
- The tracker: what is typed while the song or a pattern plays is heard at once (a pattern's notes put into the song playing); channels muted and heard alone (a click on a channel's number, Shift for alone); the instrument's page (F3) to change its wave, volume, pulse width, PWM, pan, vibrato, envelope, filter and second oscillator, the piano's keys trying it; New Instrument; and the Song menu's Take the Instruments From, so that a song made in NovaOS has its sounds. HOST_TRACKINSTS, HOST_TRACKINSTGET and HOST_TRACKINSTSET (`IP_…` in `nova68.i`).
- The tracker: an instrument changed while the song plays is heard from its next note, the song playing on (it started again from the next row, cutting the notes held): HOST_TRACKSONG makes the song again over the one playing when it is laid out the same (`TRK_PLAYFLAGS`).
- The tracker: Speed and Tempo are heard at once while the song plays (MusicSpeed, call 45), the song's channels are set with a stepper (3–32), and an instrument's name is typed in its field on its page. The instrument's page has its LFOs and echo too, on pages of their own (`IP_LFO1`, `IP_LFO2`, `IP_ECHO…`).
- The tracker: an instrument's envelopes and table. *Env* draws its volume envelope with points (made from its ADSR when turned on): a click puts a point in, a drag moves it, Alt+click or Backspace takes it away, its sustain point and loop beside it, and the fade-out; *Pan* the same for the pan; *Table* its steps in a list (wave, semitones, pulse width, osc 2), Insert and Backspace a step in and out, how many, and the step it loops from. Only the steps changed are written again; the rest as they were. The block grew (`IP_ENV`, `IP_PANENV`, `IPE_…`; `IP_TABLE`, `IP_TLOOP`, `IP_STEPS`, `IPS_…`; `IP_FADEOUT`), and the instrument's pages sit in a row beside its name.
- The tracker: an instrument's sample. *Sample* takes a WAV file from the drive (in the file sheet), draws its waves, sets the note it sounds at, and a drag in the waves moves its loop's ends. A song not saved yet finds its samples from the drive's top. The block is 2048 bytes (`IP_SAMPLE`, `IP_SNOTE`, `IP_SLOOP`, `IP_SLOOPEND`, `IP_SFRAMES`, `IP_SRATE`, `IP_SPEAKS`).
- An app's window too wide for where NovaOS would open it is moved left instead of made narrower (the tracker's lost its last controls at 640 × 360).
- ROM 0.7: MusicPlay starts where the song's header says (a position and a row, $2C and $2E); MusicMute (call 44) silences channels while the song plays on; MusicSpeed (call 45) sets its speed and tempo as Fxx does.
- NovaOS draws less and faster: when an app asks to be drawn again, only its contents are, not its window's frame and title bar too (unless its title changed), and they are made white once instead of twice; NovaOS and the ROM fill eight longs a round. A key typed in the editor costs a quarter of a frame instead of more than half, the terminal a third of what it did, and sizing a large window at 1280 × 720 half. `APPF_FILLS` tells NovaOS that an app fills all its contents itself (the terminal does), so they are not made white first.
- The editor's scroll bar shows (it was drawn outside the text's clip, so never), and a click above or below its thumb pages up or down without jumping back to the cursor, and the thumb drags (a click anywhere on it paged down).
- The editor: a line of four-byte letters (emoji), or a binary file's bytes, no longer writes over the text; a text over 1 MB, of which only the first is read, is not saved over its file; what would make more than 32,768 lines is refused, instead of the text being locked for good.
- Paint: Undo and Redo wait while a shape is being dragged.
- A window partly off the screen's left edge can no longer be sized wider than the screen (which wrote over its files' names).
- Folders moved together onto a folder in the same window all go into it (the second went to whatever came next in the window).
- A very tall or wide picture is shown smaller, instead of being drawn over memory, and a damaged PNG is refused instead of hanging NovaOS; Paint reads PNGs the same way.
- An app is told once that its window closes (`EV_CLOSE` came twice).
- The player: a SID song's other tunes. ↑ and ↓, or a click on *◀ Tune 2 of 19 ▶* in the display, play the one before or after (SONG's new fourth argument, `HOST_ARG3`; the register stream says its tune and how many at $20 and $22).

- `HD/examples/apps/notes/notes_asm.s`: the notes app in assembler, its forms in windows of their own as in Basic (ROM_APPWINDOW with a dialog's D4, ROM_APPWINCLOSE, each event's window in D4, APP_REDRAWALL).
- A folder's order turns the other way round: *Reverse Order* in View, or its header clicked again, an arrow beside the header saying which way. The folders are ordered too: by date among themselves (they stayed by name, so a folder of folders did not change).
- NovaOS orders a folder by name, size or date: View's *by Name*, *by Size* (the largest first) and *by Date Modified* (the newest first), or a click on a list's column header (the one it is ordered by drawn dark and bold); folders stay first, each window keeps its order, in `novaos.cfg` too.
- NovaOS's desktop has its logo at the bottom right: the star in its colours and "NOVAOS" in the line letters of Nova 68's icon, pressed into the desktop, light with a shadow, in the desktop's own colours a line at a time (two more of them in the line list), so it suits every theme; not over a picture of one's own.
- An app's menu in the menu bar stands apart from NovaOS's, a line between them.
- The Python scripts that make the examples' and NovaOS's data are out of the drive, in `tools/assets` (in folders as theirs on the drive; they write beside the data there, wherever they are run from).
- Basic apps draw in their windows: `PROC Draw` is called each time NovaOS draws the window, before its form's controls are drawn over it, and PLOT, LINE, BOX, BAR, CIRCLE, ELLIPSE, FILL, TEXT and CLSG there draw on the window's contents (0, 0 their top left, clipped to them; `SCREEN WIDTH` and `SCREEN HEIGHT` their size), in NovaOS's colours. `FORM REDRAW` has the app's windows drawn again when the PROC that asks is done, from a control's PROC or from PROC Tick for something that moves. Outside PROC Draw an app's drawing goes nowhere (it went to address 0). The runtime's drawing knows a bitmap's bytes a line apart from its width (`rt_gstride`). `HD/examples/apps/wave` draws a wave, its shape, grid and number of waves chosen with its controls, moving while Moving is ticked.
- Basic: `SELECT CASE` on a whole number kept its value as a decimal number's 8 bytes in a whole number's 4, over the variable after it (an array's place, a form's values: in an app the first control's value went to 0).
- Forms in windows of their own. An app in NovaOS opens more windows than its first (ROM 0.12: AppWindow, AppWinClose, AppWinHook, calls 57–59), each with its own number, which every event gives in D4; a dialog's (D4 = 1 to AppWindow) keeps the app's other windows waiting, a press on them beeping and bringing it forward. They share the app's room, its first window's close closes them, and NovaOS opens, closes and first draws them after the app's call, so the app is never called inside itself. `APP_REDRAWALL` (4096) draws all of an app's windows again. In Basic, `FORM OPEN "about.form"` and `FORM DIALOG "settings.form"` show a form in a window of its own, `FORM CLOSE` closes it, and END in any window ends the app; each form keeps its field's cursor and open popup of its own. `HD/examples/apps/notes` has a dialog and a window beside its first.
- The activity monitor's Free is what the apps' memory has left (it showed the stack's megabyte above it, drawn now in grey as the system's), and a window closed no longer counts: NovaOS's information kept a closed app's room, so Apps was more than the apps open had.
- More than one form in an app. In Basic, `FORM "settings.form"` shows another of the app's forms in its window, the window its size and its title the form's; each form keeps its controls' values, the names of all its forms' controls can be used whichever is shown, a name more than one form has (a Back on each) is the one shown and shares its PROCs, and `FORM$` is the form shown. `HD/examples/apps/pages` has three. NovaOS sizes an app's window as it answers `APP_RESIZE` (1024, A1 its contents' width and height), to `EV_OPEN` too, so an app in assembler shows its forms in turn as well. The Mac editor finds a form's program by its FORM as well as its APP.
- More controls for forms, ROM 0.11: options (radio buttons, one under another), a list (rows of items, one chosen, a scroll bar when there are more than fit, the wheel scrolls it), a popup (a button whose menu opens over the rest) and a bar (progress, 0–1000). `ROM_FORMHIT` takes the form's values and tells more parts: which side of a stepper, a list's item or place on its scroll bar, an item in an open popup's menu; `ROM_FORMTEXT` (53) gives a control the program's own items; GuiRadio, GuiPopup and GuiProgress (54–56) draw them outside forms. `EV_SCROLL` gives the pointer. Both form designers have the new kinds (NovaOS's toolbox two a row). In Basic a stepper calls `Name_Down` and `Name_Up`, and for segments, options, a list or a popup `Name.Value` is the one chosen, `Name.Text` its text, and `Name.Text = "a|b|c"` its items (`CONTROL$` gave a wrong text for segments before). `HD/examples/apps/gallery` has one of each kind, in Basic and in assembler. The start-up screen shows the ROM's true version (it said 0.3).
- Memory asked for while running. ROM 0.10's MemAlloc and MemFree (calls 50, 51): a block of any size, on 16 bytes, cleared if asked, or the most there is in one; a program's from the top of its free RAM down, under the stack's room, so that the RAM after its BSS stays its own. NovaOS gives its apps theirs from the apps' memory (MemHook, 52), where no app's room is, and frees them when the app's window closes; apps' rooms now keep clear of the blocks.
- The activity monitor counts an app's blocks in its memory, and shows them in the bar among the apps'. NovaOS's information is version 3: `WI_BLOCKS` (each window's blocks' bytes, `WI_SIZE` now 52), and `NI_BLOCKS`, `NI_BLOCKCOUNT` for the blocks themselves (`BI_ADDR`, `BI_LEN`); `NI_LIST` moved to 172.
- Message boxes. ROM 0.9's Alert (call 46): a message, wrapped to its box, a title, an icon (information, warning, question, error) and up to four buttons, `"Save|Don't Save|Cancel"`, the first the default (Return), Esc the last; it waits and answers the button. A program's is drawn on the canvas, what was under it put back. NovaOS shows an app's in a window of its own (AlertHook, AlertDraw, AlertHit: calls 47–49), the app waiting. Basic: `MSGBOX "text"`, and `answer = MSGBOX("text", "Yes|No", "Title", icon)`.

### Music and sound

- A YM2149 in the sound chip, the Atari ST's: three tones, a noise and the 32-step envelope at its own clock (2 MHz), its levels 1.5 dB apart and never below 0 (a level written fast is a sample), a capacitor taking the DC away, mixed with the voices; its registers at `AUD + AUD_YM` ($FF03 3000), with its clock, volume and each channel's pan. The timer effects of ST music, SID voices, digidrums and sync buzzers, the chip does itself (`AUD_YM_FX`). YM songs now play on it, the chip itself rather than Nova's voices (the register stream's flag at $24; ROM 0.8 silences the YM when such a song stops).
- SNDH: tried on 1450 of the archive's songs (5897 on the drive): of 600 picked at random, all but three play. Init runs with the ST's VBL and TOS's 200 Hz timer C going (a player measured them, and divided by zero); GEMDOS's Malloc gives memory (a player that got 0 built its tables over the vectors); TOS's memory variables, `_sysbase` and its OS header are there, the cookie jar low in memory (players read its pointer as a word); the host's routines are at the top of RAM (players clear from `_membot`, and use the vectors' unused places); the YM answers at odd addresses (Nexus 6's player writes $FF8801); the Microwire's mask turns while it shifts (MaxYMiser's STE players waited for it). Its level is lower (it peaked on a fifth of them).
- Basic: `YM register, value`, `YM(register)`, `YM VOLUME`, `YM CLOCK` and `YM OFF` play the YM2149; the `ym` example (assembler) is ST music on it: a SID voice lead, a buzzer bass and a hi-hat.
- SNDH songs play (`.sndh`, the Atari ST's, ICE-packed or not): the host runs each song's own 68000 code as the ST did, on a 68000 of its own (a second Musashi beside the machine's CPU, `native/st68`) with 4 MB of RAM, the YM2149 (the sound chip's), the MFP's timers and their interrupts (SID voices, digidrums), the STE's DMA sound and Microwire (frames of 8-bit samples, timer A counting their ends) and the TOS calls such music makes; init with the tune, play at its rate. Its YM's and DMA's sound goes into the stream as an MP3's does, for as long as its `TIME` tag says; ↑ and ↓ choose its tunes in the player, and Info shows its tags. NovaOS shows `.sndh` files as songs.
- SID songs run on a C64 that runs on as the real one does: both CIAs' timers (the first's interrupts an IRQ, the second's an NMI), the VIC's raster interrupt, init as the program (an RSID's may never return) and a PSID's play called when the C64 waits (its driver without code in the C64, a play that never returns running on as the program). RSID songs that stopped after a second, or were silent, play (of a few tried: Captain Rock's "A tune 3", Mr Mouse's "Digihack", "Stella 2600 by Starlight"); digitized sound through the volume register is kept write by write and played as a sample on a fourth voice.
- SID songs follow the chip's envelope bug: each voice's envelope is followed cycle by cycle as the chip makes it (`SidEnvelope`, its 15-bit rate counter and exponential counter as reSID has them), and Nova's notes start and are let go where it starts and lets them go: up to 33 ms late when the counter must wrap round first, not at all when let go before, a lowered release held as long, and a gate set and cleared before the attack wraps the level round to full (Goto80's drums). Against a cycle-exact model, compared in the middle of each frame, the envelopes' difference fell from 0.097 to 0.033 and notes missed from 2.9 % to 0.1 %; voice 3's envelope reads as the chip's ($D41C).
- SID songs sound more as they did. Decay and release fall as the SID's do, fast at first and then ever slower: a short note no longer rings on for most of its decay (`AUD_ENV_CURVE`, a voice's new register; against a cycle-exact model of the SID's envelope, the difference fell from 0.128 to 0.062, the rest the SID's own delay bug). The filter's cut-off follows the 6581's curve (slowly, then steeply) unless the song says it was made for the 8580; its outputs are added as the SID's mode bits name them (low and band, a notch …: the filter's new bits 4–6, `FILTER_LOWOUT`, `FILTER_BANDOUT`, `FILTER_HIGHOUT`), and its resonance is the SID's Q. A voice that syncs or rings another runs on while it is silent, as the SID's do (a sync from a voice never keyed on was lost), and noise with another wave is silent.

### The editor on the computer

- The debugger shows a Basic program's variables by their names, as AMOS Like Basic does: whole and decimal numbers, texts, and arrays with their sizes, followed twice a second while the program runs and read again when it stops, those changed marked, filtered by name or value; the pointer resting on a variable in the program shows its value. While paused, a number is changed by a double-click on it; an array's elements open in a window of their own (indices, filter, Refresh), where a number element is changed. The compiler tells the debugger where the variables are (`BasicResult.Variables`), and the machine reads them for it (`variables` and `array` in the debugger's protocol).
- NovaOS's editor's keys (Devpac's) work in the editor on the computer too: Alt+A builds, Alt+X runs, Alt+S saves (Shift: as), Alt+F finds, Alt+N the next (Shift: the one before), Alt+G goes to a line, Alt+T and Alt+B to the top and the end, and on a Mac Ctrl+Y takes the line out. Help → Keyboard Shortcuts lists them.
- Tab is a tab, as in NovaOS's editor, not eight spaces: a file is the same whichever of the two wrote it.

## 0.6.0 (preview)

NovaOS grows up: apps in windows of their own (the editor, the form designer, Paint, the terminal, Find, Help, the activity monitor, the calculator and the music player), the Dock, the Control Panel, a file sheet, files cut, copied and pasted; forms for assembler and Basic; MOD, XM, YM, SID and MP3 songs; a tracker in the editor; and Neon Drive.

### NovaOS and its apps

- The file sheet: Open and Save As in the editor, Paint and the form designer come down from the top of the app's window, a folder browser with NovaOS's icons, Up, where it is, and to save, a name (asked before a file is replaced). It is `HD/system/files.s`, which the apps include. The editor opens other texts with it (Cmd+O, new), and the form designer opens forms and saves as (new; a form without a file asks for its name). Paint's names typed in the status line are gone.
- NovaOS: *Find in Folder* in a folder's menu (the right button on its icon, or in a folder window where there is no icon) opens Find looking in that folder.
- The activity monitor's graph is of seconds: the CPU's share of each of the last 128 seconds, a line filled under it, drawn again once a second (it drew a bar a frame, four times a second). The share is all the CPU did, from `SYS_IDLE_COUNT`: the ROM's music player, which plays in the timer's interrupt mostly while NovaOS waits, did not show before. NovaOS's information is version 2: `NI_HISTORY` is of seconds, $FF before NovaOS started.
- Paint opens PNG files (Open, or one dropped on its window), up to 640 × 512, and saves a picture whose name ends in `.png` as a PNG again. A colour NovaOS has stays that colour, the others are dithered in its cube. NovaOS's PNG reader is now `HD/system/png.s`, which NovaOS and Paint both include; NovaOS's picture windows show NovaOS's own colours exactly too (the greys were dithered), and it gathers a PNG's IDAT chunks in the file itself, 2 MB less of NovaOS's memory.
- NovaOS has Help, an app (`HD/system/apps/help.s`, in Apps): this manual, read in NovaOS. Its chapters are on the drive in `system/manual` (`tools/build_manual.py` copies them there; a test keeps them the same). The app lays out the Markdown itself, as wide as its window: headings, paragraphs with their bold, italic, code and links, lists, tables and code. Links go to their chapters and headings, or open an example's source in the editor; Contents, Back, and the chapter before and after.
- NovaOS has Find, an app (`HD/system/apps/find.s`, in Apps): files found on the drive by their names (or parts of them, `*` and `?`), or by the words in the texts, a row for each line, looked for a little each frame and shown as they are found; a row opened as a double-click would, a line in the editor at that line, or with Alt the folder it is in; a folder dropped on it the one looked in.
- NovaOS has an activity monitor, an app (`HD/system/apps/monitor.s`, in Apps): the CPU's share of each of the last 128 frames as bars, and of the last second, NovaOS's and the apps'; NovaOS and its windows, each with its kind, its app's share of the CPU and its memory, one chosen shown (brought to the front) or closed as its close button closes it; the memory, NovaOS's, the apps' and what is free.
- NovaOS has Paint, an app (`HD/system/apps/paint.s`, in Apps): pictures in NovaOS's colours, a byte a pixel, drawn with a pencil, lines, rectangles and ovals (outlined or filled), filled where they are one colour, their colours picked up again; see-through, NovaOS's greys and its colour cube to choose from; zoomed up to 16 times and scrolled; twelve steps undone and done again. Pictures are saved and opened as `.n68i` (one made elsewhere gets the nearest of NovaOS's colours; frames under each other), and exported as PNG; a `.n68i` dropped on its window opens there. New Picture (320 × 180, 640 × 360) and New Sprite (64, 32, 16).
- NovaOS has a terminal, an app (`HD/system/apps/terminal.s`, in Apps): a shell as on Linux, on the drive's files. `ls` (`-l`), `cd` (`..`, `-`), `pwd`, `mkdir` (`-p`), `rmdir`, `rm` (`-r`, `-f`), `cp` (`-r`), `mv`, `touch`, `cat`, `head` and `tail` (`-n N`), `grep` (`-i`, `-n`, `-v`), `wc`, `echo`, `open`, `edit`, `run`, `date`, `history`, `clear`, `help` and `exit`; `*` and `?` in names, quotes and `\` for spaces, `>` and `>>` into a file; Tab completes a name, Up and Down bring back lines, Ctrl+C, Ctrl+L, Ctrl+U, Ctrl+K, Cmd+V, and the wheel scrolls back through a thousand lines. A program's name runs it (`name.app`, `.n68`, `.bas`, `.s`, or an app in `system/apps`), and the terminal is there again as it was when it ends (its folder kept with its window, what it showed in `system/.terminal`). `rm` never removes the drive's top or `/system`.
- NovaOS lost an app's window as it started again (after a program, a reset or a new screen size) unless it was its first window: the window was loaded and opened, but another took its place among those shown, and the windows after it in `novaos.cfg` were read wrongly.
- The editor saves a text without a file when NovaOS makes way for a program (or the program list, or starts again): into a new file at the drive's top, `untitled.txt` or the first of `untitled 2.txt` … that is free, which its window has when it comes back.
- NovaOS has a New menu after File: Folder, Basic Program, Assembler Source and Form, which File had (File is shorter). The editor without a file (opened from Apps) is typed in, and Alt+S asks for a name in the status line and saves it there; Shift+Alt+S (Save As) saves under another name, Return again when a file has it. An app can answer `APP_RELOAD` (16) when it has made a file, so the folders show it. The editor's Save in the question as it closes now closes it, and Alt+A with changes saves and assembles at once (save_text gave back the caller's D0, not its answer).
- The Apps menu shows each app's icon before its name. The File menu is whole again: it had grown taller than the 256 lines NovaOS drew menus into, and its bottom showed whatever came after them (512 now).
- NovaOS has an Apps menu: the apps in `system/apps`, read as it opens; one chosen opens, or its window comes to the front. A Dock icon dragged over another of its kind (a favourite, or a window put away) takes its place, kept in novaos.cfg.
- The calculator is one of NovaOS's apps, in `HD/system/apps` with an icon of its own (from `HD/examples/apps/calculator`).
- The calculator is one to use: decimal numbers (the FPU's, twelve digits shown, powers of ten for the very large and small), + − × ÷ and = again, %, √, x², 1/x, +/−, a memory (MC, MR, M+, M−), C, CE and <-, what waits shown above the number, typed or pressed, Cmd+C and Cmd+V. NovaOS opens an app's window above the Dock (as high as it goes).
- NovaOS's clock shows the date too: Sun 13 Dec  15:29.
- NovaOS's form designer undoes (Cmd+Z, or the Edit menu) and does again (Shift+Cmd+Z), 32 changes back; a drag is one change.
- NovaOS: a band dragged from where there is no icon chooses those it takes in; files cut (Cmd+X) show faded until they are pasted; Move to Trash takes all those chosen; files dropped on an app are each given to it (the player takes them all).
- The form designer writes `x_form.i` beside `x.form` as it saves it: the controls' ids for assembler (`ID_PRESS equ 1`); the calculator, the controls example and the player take theirs in. The player plays the song chosen while another plays (it played the first).
- The form designer, an app (`HD/system/apps/designer.s`): a toolbox of the kinds, the form as the ROM draws it, controls put, chosen, moved and sized with the mouse or the arrows, their properties typed and their flags ticked, saved as a `.form`. A double-click on a form opens it; File → New Form makes one.
- NovaOS's editor is an app, `HD/system/apps/editor.s`, a window for each text, and NovaOS has lost the Source menu: the editor's own Text menu (Save, Assemble, Run, Find, Find Next, Find Previous, Go to Line) is in the menu bar while it is in front. Finding is new: Alt+F opens a field in the status line, the text is found as it is typed, every place it is shows lit, Return finds the next, Shift+Return the one before. New Basic Program and New Assembler Source are in the File menu. Apps have more for it: their own menu (APP_MENU, EV_MENU), Cmd and Ctrl keys and the keys held (D3 = MOD_…), double-clicks and dragging (EV_DRAG), windows that are sized and zoomed (APPF_SIZE), a window for each file (APPF_DOCS), what NovaOS keeps for them in novaos.cfg (APP_KEEP, NOS8), being asked before closing (APP_STAY), saving before a program runs (EV_LEAVE) and programs run for them (APP_RUN). The clipboard is the host's (HOST_CLIPPUT, HOST_CLIPGET), shared by all windows.
- NovaOS: a click on the menu bar right of the last menu (Source) opens nothing; it opened Source, however far right it was.
- NovaOS: more than one file is chosen with Shift (from one to another) and Cmd (one more or one less) with a click, or Cmd+A; they are dragged, cut, copied and pasted together. A click on one of them keeps them chosen to be dragged; let go without dragging, it alone is.
- NovaOS: files and folders are cut, copied and pasted: Cmd+X, Cmd+C and Cmd+V (the Edit menu, and Cut, Copy and Paste in the menus at the pointer) with a folder window in front. Pasted, a copy keeps its name, or gets "copy" where the name is taken; a cut one is moved and then forgotten; a folder never goes into itself.
- NovaOS: folder windows have back and forward buttons (Cmd+[ and Cmd+], *File → Back* and *Forward*): each window keeps its way, eight folders long, and a new way forgets what was ahead. With nowhere to go back to, back goes up a folder as before.
- NovaOS: in the Control Panel, a click on the picture tube's or the monitor's name opens a list of all of them, the one chosen checked; let go on one, or click it. The arrows still step.
- NovaOS: rounded corners keep their edge, going round them instead of leaving a notch (windows, menus, buttons, the Dock), and a row of segments is rounded as one button, its chosen segment on the accent edge to edge.
- NovaOS: the Dock can hide (*Dock: Auto-hide* in the Control Panel), sliding out when the pointer reaches the bottom of the screen, and while a window goes into it or its menu is open. The Control Panel is tighter and opens above the Dock, so that all of it can be reached on 640 × 360. `novaos.cfg` is NOS7.
- NovaOS has a Dock, as on the Mac, at the bottom of the screen: the drive, favourites (drag a file or folder onto it; *Remove from Dock* in its menu), the windows put away and the Trash, which has moved there from the desktop. A window's new yellow button, Cmd+M or *File → Minimize* puts it away: it glides into the Dock, scaled by the blitter, and is shown there small; a click brings it back the same way. An icon's name shows above it when it is pointed at. Zoomed windows stop above the Dock. The favourites and the windows put away are kept in `novaos.cfg` (now NOS6; NOS5 is still read).
- NovaOS: an icon chosen on the desktop has a soft, rounded square behind it, a shade darker than the desktop there, instead of a near black one.
- NovaOS: the right button (or Ctrl+click) opens a menu at the pointer for what is under it: a file's (Open, Open as Text, Build and Run for a source, Use as Desktop Picture for a picture, Rename, Duplicate, Move to Trash), a folder's empty space (New Folder, new sources, the views), a text's (Cut, Copy, Paste, Select All, Assemble, Run, Save), a title bar's, the desktop's and the Trash's. Pressed, moved and let go on an item, or let go in place and clicked.
- NovaOS's editor chooses text (dragging, a double-click for a word, Shift with a click or the moving keys), cuts, copies and pastes it (Cmd+X, C, V, and Cmd+A for all), and undoes as far back as it goes (Cmd+Z; Shift+Cmd+Z again), what was typed in one go at once; finding chooses what it finds. A new Edit menu has the same, and Source → New Basic Program and New Assembler Source start a program that runs, beside its own program name. Shift with the arrows now chooses, as in other editors, instead of jumping.
- NovaOS's text windows are an editor, with Devpac's keys: Alt+A assembles (saved first, its errors shown and Show Line takes the cursor to the first), Alt+X runs, Alt+S saves, Alt+F and Alt+N find, Alt+G goes to a line, Alt+T and Alt+B to the top and the end, Ctrl+Y takes a line out, Shift with the arrows to a line's ends and by pages. Return keeps the indent. A status line tells the line and column, a star after the name tells of changes, closing asks to save them, and they are saved before a program runs. A new Source menu has the same, and the menus show their keys. Windows are drawn about four times as fast (a long at a time), so typing keeps up with every frame.
- NovaOS's Control Panel sets the screen's size: 640 × 360, 1280 × 720 or 640 × 480. NovaOS starts again in it, with everything made anew for the screen and its windows where they were; in the larger sizes there is more room, the letters and icons as they are.
- NovaOS has a Control Panel: six desktop colours, a desktop picture (a PNG or `.n68i` dragged onto its little desktop, or File → Use as Desktop Picture; large ones cover the screen, small ones are tiled), eight accent colours, the double-click's speed, the picture tube (the host's choice, off, or its five looks) and a monitor round the picture. The tube and the monitor stay for the programs it starts. The settings are kept in novaos.cfg.
- NovaOS builds and runs Basic programs and assembler sources: a double-click on a `.bas` or a `.s` builds it into the program beside it, when that is older, and starts it (with Cmd, Ctrl or Alt it is shown as text). Its errors are shown in a window, and Show Line opens the source at the first one, lit. File → Build and Run does the same, and File → Open as Text shows any file as text.
- NovaOS handles files: New Folder, Rename (F2, or a slower second click on a name, edited where it is), Duplicate, and icons dragged onto another folder are copied there (moved with Cmd or Ctrl). A Trash on the desktop takes what is dragged to it or sent with Move to Trash; Empty Trash erases it for good after asking. Windows go with a folder that is renamed or moved, and nothing is ever replaced.
- NovaOS's scroll bars take the mouse: the thumb is dragged, and a click above or below it moves a page, again and again while held until the thumb reaches the pointer. Before, only the wheel and the keys scrolled.
- NovaOS shows pictures and plays songs. A double-click on a PNG (any bit depth and colour type, unpacked by NovaOS's own inflate in 68040 assembler) or a `.n68i` (any of its four formats) shows it in a window, as large as fits and dithered into a cube of 180 colours, on a checked ground where it is see-through. A `.n68s` plays in a little player that shows its position and a light for each channel that sounds, with Stop and Play. The web version's drive has the examples' pictures and sources as well, for NovaOS to open.
- NovaOS opens a folder in the same window, with a back button in the title bar to go up again; **View → Folders in New Windows** opens each in a window of its own, as before, and Cmd, Ctrl or Alt with the double-click does the other. The setting is kept in novaos.cfg.
- NovaOS shows texts (sources, Basic, notes and other files that are not pictures or music) in windows with their lines numbered, each letter the same width, tabs every eighth column, scrolled with the wheel, the arrows, Page Up and Down, Home and End. The green button or a double-click on the title bar makes a window as large as the screen and back. View shows a folder as icons or as a list with each file's size and time. Its font reads UTF-8 and has å, ä, ö, Å, Ä, Ö, é and ü; dashes, quotes and the like become their nearest. The file interface's DIRINFO gives the local time.
- NovaOS (`examples/system`), a desktop for Nova 68 in 68040 assembler, started by the ROM when the machine starts without a program (Shift: the program list): a menu bar with menus and a clock, the drive on the desktop, and windows onto its folders with icons for each kind of file, dragged by their title bars, sized from their corner, scrolled with the wheel, brought forward with a click and closed with their red button; the arrows, Return and Backspace work in the front window. A double-click opens a folder in a window of its own or starts a program, and NovaOS comes back with its windows as they were when the program ends. Each window keeps its own picture and the blitter puts the screen together; the screen's size comes from the video chip.

### Music and sound

- MP3: the host decodes it (NLayer) and the sound chip plays it through its stream; the CPU does nothing. HOST_SONG gives an `N68P` header with a ring after it, the ROM's MusicPlay (ROM 0.6) asks the host to play it (HOST_SOUNDPLAY, SOUNDPOS, SOUNDSTOP), and the host fills each half of the ring as the chip finishes it. NovaOS's player plays MP3s (their ID3 title and artist in Info, "1:23 of 4:56" on its display), and so does anything that plays songs through the ROM. A program that starts now stops the song first.
- The player has a display (the song, where it is, how long it has played, its channels' lights), Add... (the drive's folders shown in it: a double-click on a song adds it, Add All the folder's songs) and four views: List, Info, Scope (the wave heard, held still where it rises) and Spectrum (32 bands, from a 512-point FFT of what is heard, as a stereo's display shows them). Tab goes to the next view. It asks for 8 MB for its song, not 32: the largest of the songs tried is 1.7 MB as an `.n68s`.
- The sound chip copies what is heard into a ring in RAM for a program that asks (AUD_TAP_ADDR, AUD_TAP_FRAMES, AUD_TAP_POS): 16-bit samples, both sides together, for a scope or a spectrum.
- The player shows what a song's file says about itself (List | Info): its kind, title, author, comment, year, the tracker it was made with, its instruments' or samples' names. The host reads it (HOST_SONGINFO, 21; Nova68.Music.SongFiles.Info).
- NovaOS's music player is an app now (`HD/system/apps/player.s`), no longer a part of NovaOS: a double-click on a song opens it, or brings it to the front, and gives it the song; songs and folders dropped on it are given to it the same way. It plays, lists and shows as before, and Space, ← and → play or stop, go back and go forward. For it, apps have more: `EV_FILE` (a file opened with the app, or dropped on its window), `EV_SCROLL` (the wheel), a title the app may change, and a room as large as the app takes, with `APP_MEMORY` in the header asking for memory after its BSS that is not cleared (the player's 32 MB for its song). The header has grown by that long: the example apps are built again.
- C64 SID songs play too (`.sid`, PSID and most RSID, as HVSC has them): the host runs each song's own player on a 6502 of its own in as much of a C64 as such players use, and puts the SID's three voices on Nova's, made after them (waves and their combinations, ring and sync, ADSR, filter). A song is as long as HVSC's `Songlengths.md5` says, when it is there.
- The sound comes back when its sound card goes away and another is there (a TV on an HDMI switch set to another input): a queue that has not been played for half a second is taken as a lost sound card, and the sound is opened again on the one there is then; without one, it is tried again each second. The tracker no longer hangs waiting for a queue that is never played.
- NovaOS has one music player with a list: a double-click on a song plays it and puts the songs of its folder on the list, the next playing when one ends; << and >> go back and forward, a click on a name plays it, the wheel scrolls the list, and songs or folders dropped on the player are added to it. Every song plays once now, so that the list goes on.
- YM songs from the Atari ST play too (`.ym`: YM2, YM3, YM5 and YM6, packed by LHA or not): the host makes each a register stream, the ROM player's new second kind of song, which writes Nova's voices frame by frame. The YM2149's channels become a square, a noise and a sample voice each; its envelope is followed, a buzzer becomes a saw or a triangle, and YM5/YM6's digidrums, SID voices and sync buzzers are played.
- MOD and XM files play as they are, and tracker songs (`.amostrk`) without converting them first: a double-click in NovaOS, or `TRACK LOAD "song.xm"` in Basic. The host makes each an `.n68s` as it is loaded, through a new host command, SONG (17), which any program can use; the MOD and XM readers are AMOS Like Basic's, with the samples kept in memory.
- NovaOS plays songs larger than 1 MB (samples from an XM, say): the song that plays is read whole into a buffer of its own, up to 32 MB. It read only the first megabyte, and such a song was silent.
- The tracker library's **808 Kick** is one: on C-3 a short, hard start at 156 Hz falling within a tenth of a second to a 49 Hz boom, gone after about a third of a second (it rang at 131 Hz for over half a second, from 523 Hz, and sounded like a cowbell). *Acid Sunrise* plays it on C-3 (it was C-4) and *Neon Drive* a little louder; both songs, their `.n68s` and the Neon Drive game are made again.
- A tracker in the editor (Music → Tracker…, the toolbar, or an `.amostrk` from the project folder): the tracker of AMOS Like Basic, with patterns, the order list and each channel's own order, instruments, undo, scopes and a library of 70 ready-made instruments. Songs go both ways between it and AMOS Like Basic.
- What the tracker plays is what a program plays: a Nova 68 of its own in the editor, without a picture, whose ROM plays the song with its 68k player. Changes while it plays are heard at once; a channel can be muted; notes are tried out exactly as the song would play them.
- Its instrument page is a synth's front panel: wooden cheeks, an LCD with the instrument's name, the scope, sections in the order the sound flows, knobs with a ring of LEDs, buttons with LEDs, faders for the envelope, green screens for the graphs, and a keyboard to play with the mouse.
- Save writes the song and beside it the `.n68s` that Basic's TRACK LOAD and the ROM's MusicPlay play.
- The sound chip keeps each voice's level and latest samples for meters and scopes (it changes nothing in the sound).
- The tracker saves a song as a WAV file (File → Save as WAV…), played once by the ROM as fast as the machine can.
- "Neon Drive" (`examples/asm/music/neon_drive.amostrk`, made by `make_neon.py`): an eighties synth song in A minor at 112 BPM, with a rolling bass in sixteenths, strings over a warm pad, a high arpeggio with a dotted echo, a supersaw chorus and a sync lead solo, all from the tracker's library.

### The machine, the ROM and the SDK

- The machine counts the cycles the CPU waits in `STOP` for an interrupt: `SYS_IDLE_COUNT` ($FF00 0034). What the CPU did in a time is the rest of that time's cycles, interrupt routines included, wherever they came.
- Apps can open a text at a line: `APP_LINE` (512) with `APP_EDIT`, A1 the line.
- The host keeps the folder last listed by HOST_DIRINFO for two seconds, while it does not change and nothing is written: a program asks for a folder's entries one at a time, and each was a new listing of the whole folder. Large folders open faster in NovaOS, and Find looks through some 5000 files a second.
- More apps fit at once: the apps' rooms share all the RAM NovaOS does not take, up to the stack's last megabyte (some 95 MB at 640 × 360, 85 MB at 1280 × 720), not 44 MB; the player's 32 MB for its song left only 12 MB for the rest.
- NovaOS tells apps about itself: `EV_OPEN` gives the address of its information (`NI_…` in `nova68.i`), kept up to date: the CPU's share of each frame and second, measured with the beam and the frame counter as NovaOS waits for a frame and around each app's call, its memory, the apps' pool, and each window's kind, title, room and share. Apps can bring a window to the front (`APP_FRONT`, 256) and close one as its close button does (`APP_QUIT`, 128).
- System ROM 0.5: GfxCanvasGet (43) gives the canvas's address, its bytes a line, its width and height, so that a program or an app draws on it itself, or with the blitter (Paint draws its picture so).
- Apps can ask NovaOS to open a file or folder as a double-click would (`APP_OPEN`, 32) or a file as text in the editor (`APP_EDIT`, 64).
- The quick reference in the manual has the SDK's names as they are now (forms, app menus and events, the host's clipboard calls).
- Basic apps: a control's text and value by its name, `Answer.Text = "Hello"`, `IF Loud.Value THEN …` (as CONTROL TEXT, CONTROL VALUE and CONTROL(id)).
- Basic apps are typed into: a field pressed has the cursor, PROC Name_Change after each change, PROC Name_Enter at Return, CONTROL$(id) its text; the other keys come to PROC Key(C%, K%), and KEYCODE("Esc") names a key. `HD/examples/apps/greeter` is one.
- Apps in Basic: `APP "x.form"` makes a program an app whose window is its form; its controls are constants (`ID_NAME`, read from the form), a press calls `PROC Name_Click`, `CONTROL TEXT`, `CONTROL VALUE` and `CONTROL(id)` change and read them, `PROC Tick` comes every frame, `END` closes the window. Its strings and arrays are in its own room, so several are open at once. `HD/examples/apps/counter` is one.
- An app's source builds into an `.app` (the host names it so when the program starts with "NAPP"), which NovaOS opens; an `.app` newer than its source is up to date. A `.n68` built before that is an app opens as one.
- Forms: a window's controls in a file (`.form`) that the ROM draws and says what was pressed in (ROM 0.4: FormDraw, FormHit, FormFind, calls 40–42), the same for assembler and Basic; the form designer will make them, and `tools/form.py` writes and shows them until then. The calculator, the controls example and the player are laid out by their forms.
- Apps have icons of their own: `APP_ICON` in the header (offset 24) points to 32 × 32 pixels in NovaOS's palette, which NovaOS shows for the app's file in folder windows (a small one made of it in lists), in the Dock and while it is dragged. The player has one, a white note on purple, drawn by `make_assets.py`. The header has grown again: the example apps are built again.
- Apps say which files they open: `APP_TYPES` in the header (offset 20) points to their extensions. A double-click on a file opens the first app in `system/apps/` that lists its extension, and gives it the file; the folder is read each time, so a new app there works at once. The player opens songs so, and NovaOS no longer knows of it. The header has grown again: the example apps are built again.
- Apps: programs (`.app`) that NovaOS runs in a window of their own, beside its other windows. NovaOS loads each into a room of its own (the ROM's new LoadAt moves it there) and calls it with what happens: opened, drawn, pressed, a frame gone, closed; it draws with the ROM's controls. Keys typed with an app's window in front are the app's (those with Cmd or Ctrl stay NovaOS's), and a double-click on an app's source builds it and opens it in its window. `HD/examples/apps` has two: controls, and a calculator to start your own from. The key codes (`KEY_…`) are in `nova68.i` now.
- System ROM 0.3: drawing and NovaOS's controls for programs (calls 23–38): a canvas and its clip, filled rectangles and frames, NovaOS's proportional text and its width, pictures, and its controls (buttons, segments, checkboxes, sliders, text fields, list rows, steppers, and a hit test), in a theme of colours. The first step towards apps that run in NovaOS's windows.
- The host interface has BUILD (15) and BUILT (16): a program asks for a source to be built, and the machine builds it between time slices, the CPU lent out (`Cpu.Lend`), since the Basic compiler may need a machine of its own for its TRACK SFX sounds. The machine carries on exactly as before. The desktop app and the web page give the host their compilers.
- The host interface has MKDIR (11), RENAME (12, which also moves), COPY (13, folders with all in them) and DELETE (14), and the error −9 for a name that is taken. None of them replaces anything, and none reaches outside the drive.
- A program that draws its own pointer sets `INP_HIDEPOINTER` in INP_CTRL (in Basic `POINTER OFF`, and `POINTER ON` again), and the machine's window and the web page hide the computer's pointer over the picture. NovaOS does, so only its pointer shows. The ROM clears it before each program.
- The ROM: Run (function 22) starts a program instead of the caller and starts the caller again when it ends, telling it how the other ended. The ROM boots NovaOS when the drive has it. Between programs it now also turns off sprites, tile layers, the line list and the scroll.
- The file interface: DIRINFO (9) lists every file of a folder with its size and time; TIME (10) gives the computer's clock and date.

### The editor and the machine's window

- The editor's form designer lists a control's events (a field's Change, Enter and Click; the form's Tick and Key), a ✓ by those with code; a double-click on one goes to its PROC, made if it is not there.
- The editor on the computer has a form designer, as Visual Basic's: Graphics → Form Designer (or a `.form` from the project folder); a double-click on a control goes to its code, `PROC Name_Click` made in the Basic program whose window the form is. Forms are read and written by `Nova68.Core.FormFile`.
- Apps in the editor on the computer: Run builds an app's source into an `.app` and starts NovaOS with it opened (the ROM starts NovaOS for an `.app`; NovaOS from a copy of HD's system folder when the app's folder has none); NovaOS tells the host where it loaded the app (HOST_APPLOADED, 20), and the debugger moves the app's lines and breakpoints there.
- The machine's window opens as it was last closed: its size, its place (when that is on a screen still) and its scaling, kept in `window.json` beside `crt.json`.
- The machine's window takes the picture's shape, 16:9 or 4:3, when the picture changes, and keeps it when it is sized by hand; pixel perfect, it becomes whole times the picture's size a moment after, so that no black is left round the picture. With a monitor round the picture, stretched, or in full screen, the window is free.
- F12 resets softly (the memory kept) and Shift+F12 hard, as when the machine is switched on (the memory cleared); the web page's Reset button with Shift too. `SYS_RESET` ($FF00 0030) tells which: 0 switched on or a hard reset, 1 a reset. NovaOS has **Save Desktop**, as on the Atari: the windows kept in `desktop.inf`, opened so when the machine is switched on or reset hard; after F12 or a program they are as they were last, now kept whenever they change.
- The web page has the monitors round the picture: the Monitor button goes through the C64's, the Atari's, the TV and the VGA monitor, a program's `VID_FRAME` (`SCREEN FRAME`) is followed as in the app, and `?frame=TV` chooses one. The browser draws them (monitor.js, from the app's drawing) at the page's size, under and over the picture, so they are as sharp in full screen.
- Saved states: F5 in the machine's window keeps the whole machine (the CPU and its FPU, the memory in use, the chips, the sprites and the line list, the sound's voices, envelopes, filters, echoes and reverb, the timer, the blitter and the open files' places), and F9 goes back to it; the program carries on exactly as it did, picture and sound alike. One state for each program is kept in a file, so it is there after a restart. The debugger's **Save state** and **Load state** do the same, also in the middle of a frame. A state is about 0.5–1 MB, packed, and takes a few hundredths of a second to save or load; one from another version is refused, and a damaged one leaves the machine as it was.
- Screenshots and recordings in the machine's window: Cmd+S saves the picture as shown (tube and monitor included) as a PNG in *Pictures/Nova 68*; Cmd+R records every frame with its sound until pressed again, and the recording becomes an MP4 in *Movies/Nova 68*, sharp pixels at 1280 × 720. It is written as a QuickTime movie (Photo-JPEG and 16-bit sound) on the other cores while the machine runs, then made into H.264 by ffmpeg or a Mac's avconvert; without either the `.mov` stays.
- Cmd+G records an animated GIF: 30 pictures a second of the machine's own pixels, larger by whole times to about 360 rows, looping. Each picture is only the box round what changed, the unchanged pixels see-through, and a picture like the one before only lasts longer; up to 255 colours come out exactly, more are reduced to 255 by median cut, the whole picture at once so that a still one stays still.
- The README shows Greenwood and the Overdrive demo moving, as GIFs recorded in the machine: `tools/readme_gifs.cs` makes them again (a bot plays Greenwood, finding the jumps that bring Pip through unhurt).
- A monitor round the picture, from AMOS Like Basic: a C64 monitor, an Atari monitor, a wooden TV or a VGA monitor, drawn at the window's size with its glass the shape of the picture; the picture tube effect falls on the glass only. Cmd+B in the machine's window goes through them, the CRT Settings choose one (or a PNG of your own with a see-through glass), and a program asks with `SCREEN FRAME "TV"` in Basic or `VID_FRAME` in assembler. Exported apps take Skia along to draw it.

### Examples and the drive

- The machine's drive is the folder `HD`: NovaOS in `HD/system`, the examples in `HD/examples` (`asm`, `basic`), and room beside them for anything of your own. The app looks for `HD` beside it, the editor's Open Example in `HD/examples`, the release packages carry `HD`, and the web page's drive is `hd.zip`; links with `?run=asm/…` still find their program. NovaOS leaves out a kept window whose folder is gone.
- The `planes` example's planes are see-through: its line list works out all eight colours on every line as the planes laid over the sky, each covering only part of what is behind, so the mountains show through the hills and both through the forest as they scroll. The manual's Bitplanes section says how the palette decides what an overlap looks like.
- "Neon Drive" (`examples/asm/neondrive`), a racing game through a synthwave evening: the road drawn line by line by the line list from an atlas of the road at 400 widths, with hills that hide what is behind them, curves that bend the road and pull the car outwards, stripes and a neon grid that fade into the haze, and palms, lamps, signs, pyramids and the traffic as sprites scaled to their distance, cut off by the line list where a hill hides their foot. A countdown, checkpoints that give more time, overtaking, crashes that spin the car, an engine whose note follows the speed, and the song "Neon Drive" from the tracker. All its graphics and the road come from `make_assets.py`; it uses about a fifth of a frame. In the README as a GIF, and on the web page.
- Greenwood has three levels: the morning (as before), the dusk and the night, each in its own light, the dusk and night palettes and skies worked out from the day's (the glows, the lamps, the hearts and the HUD keep theirs; Pip and the creatures change half as much as the forest). A door ends each level, with "ON INTO THE WOOD!" and the level's name shown as the next begins; the score and the hearts go on. In the dusk come big mushrooms that throw Pip about five tiles up, seven and a half with jump held, over thorns and pits and up walls; the night has more bees and harder leaps.

### Fixed

- Fixed: NovaOS's back and forward arrows lost their way. With nothing before (a window opened in a folder, or after NovaOS started again) back went up a folder but put it after, so back again came down again; now it goes before, and back goes on up. A folder renamed or moved is followed on the way too, and one that is gone is taken off it.
- Fixed: a PNG whose data was in several IDAT chunks did not always open: inflate compared a back-reference's length with the upper half of a register it had not cleared.
- Fixed: the web's NovaOS had no apps, icons, forms, manual or tracker songs: its drive took only programs, songs, pictures and sources. It takes all of `HD/system` and `HD/examples` now.

## 0.5.0 (preview)

Colours along the line and Spectrum 512, 24-bit colour and bitplanes, a picture format for assembler, a project folder and a toolbar in the editor, and the manual as a book to print.

### Video

- 24-bit colour: modes 7 (640 × 360) and 8 (640 × 480) in RGB888, three bytes a pixel; the blitter fills, copies, masks and blends in it (`BLT_RGB888`). The palette modes and RGB565 are as before.
- Bitplanes: with `VID_CTRL_PLANES` the bitmap of a palette mode is read as bitplanes one after the other in memory (plane k = bit k of the colour), 1–8 of them (`VID_PLANES`), each with its own scroll and address if wanted (`VID_PLANESCROLL`, `VID_PLANEADDR`), the scroll pixel by pixel within a byte. Without the bit, the bitmap is a byte a pixel as always.
- `VID_SCROLLX` and `VID_MODULO` for every bitmap mode: the screen a window on a larger picture, panned pixel by pixel; the line list can change them line by line.
- Colours that change along a line, as on the Atari ST: a palette or backdrop write lands where the beam is on its line, and `VID_BEAM_X` reads that place. The line list's `COP_HPOS` makes its next entries happen at a place on the line, at no cost to the CPU; any register can change there. Lines with such changes are drawn in pieces; the sprites on a line are found once a line, which makes every frame a little quicker. The line list may have 65,536 entries a frame.

### Examples

- `spectrum`: Spectrum 512, the Atari ST trick. A 16-colour bitplane picture shows over 13,000 colours: the CPU follows the beam and gives every 32 pixels of every line their own 16. Space shows the same picture in 16 colours. `make_picture.py` ray-traces the picture and picks the colours.
- `chunky`: copper chunky, a plasma in 24-bit colour with no bitmap, the backdrop changed every eight pixels along every line.
- `planes` (three silhouettes in bitplanes of their own, each scrolled at its own speed) and `truecolour` (a sunset in 24 bits, panned with the scroll and the modulo).
- Overdrive's fifth part, the raster tube: a lit tube of rasters across the screen and the scroller wrapped round it, rolling and sweeping in a slow, tall wave. Space or the left mouse button goes on to the next part. Its rotozoomer now runs along a loop of calm colours (`calm.i`, made by `make_palette.py`).

### Pictures for assembler

- The `.n68i` picture: a header (format, size, frames, the palette's first colour and count, where the pixels are), the palette, and the frames in the machine's own format: a byte a pixel, bitplanes, RGB565 or RGB888. `nova68.i` names its fields (`IMG_*`, `IMGF_*`), so `incbin` and a few lines show it.
- The sprite editor opens and saves it, the preview shows it, Basic's SPRITE/IMAGE/TILE LOAD read it, the sprite editor finds a program's `incbin "….n68i"`, and `nova68-convert picture.png --format 8|planes|16|24` makes one.

### The editor on the computer

- A toolbar: New, Open, Folder, Save; Run (Continue), Build, Stop; Pause, Step, Over, Frame, Break; the sprite and map editors, the palette and the profiler. The buttons that do nothing right now are greyed out.
- A project folder (File → Open Folder…): its files as a tree on the left, remembered. Source and text open in tabs; the rest in a preview: pictures (with zoom), Markdown drawn, a PDF's first page, a WAV's wave, a program's sizes with Run, a map with Open in the Map Editor, and other files as text or hex.
- A sprite editor (Graphics → Sprite Editor…): pictures drawn pixel by pixel with pencil, line, box, ellipse, fill and picker, mirrored if wanted; frames of a sheet, played as an animation, copied, flipped and moved; undo; up to 2048 pixels each way. It lists the pictures a program loads and opens them with their frame size, and saves PNG or `.n68i`.
- A map editor (Graphics → Map Editor…): levels drawn with a tileset's tiles, resized, saved as the `.amosmap` that MAP LOAD reads.
- Zoom in the preview and in both editors (−, +, Fit, 1:1, the keys, Cmd/Ctrl with the wheel).
- SVG drawings in the previews: the manual's figures in Markdown, and `.svg` files in the project folder, sharp at twice their size (with Svg.Skia, MIT).

### The assembler

- `move16 (Ax)+,(Ay)+`, the 68040's copy of 16 bytes at once, as rmac assembles it.

### The manual

- A book for A4, to print on both sides and bind: a cover and a back, contents with page numbers, part pages, chapters on right-hand pages, the page number with the part or chapter in the outer corner, a wider inner margin, and page references after the links inside it.
- 14 figures: the memory map, the modes to scale, how a pixel becomes a colour, bitplanes, the layers, scrolling, the beam, sprites, tiles, the blitter, the 68040's registers and more.
- More in the video and blitter chapters (the modes and which to choose, each pixel format with code, bitplanes; how the blitter works, waiting for it, clearing a screen as fast as possible, measured, bobs, scrolling, blending) and new chapters: The 68040 in brief, Recipes, a Quick reference made from the SDK, and a Glossary.

## 0.4.0 (preview)

A platform game in assembler, the picture tube effect, and Nova 68 for the web as a package of its own.

### Examples

- Greenwood, a platform game in assembler (`examples/asm/greenwood`): Pip the gnome in a forest of many layers (a sky from the line list, mountains, pines and a far forest blitted at their own speeds, trees behind with shafts of light, the playfield, ferns and leaves in front), beetles and bees to stomp, acorns, lanterns to start again from, and its own tune. Its graphics and level are drawn by `make_assets.py`, its tune by `make_song.py`. On the web: `?run=asm/greenwood/greenwood.n68`.

### The picture tube effect

- As AMOS Like Basic's `SCREEN CRT`: scanlines, a curved glass, the phosphor's stripes, darker corners and soft pixels, in its five looks (Standard, Subtle, Arcade monitor, Old TV, Sharp and flat).
- Cmd+T (Ctrl+T) in the machine's window goes through the looks and off, remembered. It is worked out on the CPU from tables, a couple of milliseconds a frame.
- View → CRT Settings… in the editor: a slider for each part and the looks; an open machine window follows at once. The look as a `SCREEN CRT` line to copy.
- Programs can ask for a look: `SCREEN CRT on [, scanlines, curvature, mask, vignette, brightness, softness]` in Basic, and the `VID_CRT` registers in assembler. The program's wish wins until Cmd+T; a reset gives the choice back.
- On the web page: the same, as a WebGL shader, with the CRT button, the CRT settings and `?crt=Old TV`.

### The web

- `Nova68-<version>-web.zip` in the release: the web version to put on any web server (`SERVING.txt` tells how). Sound needs HTTPS or localhost; the page says so when it has none.

### The rest

- The tests check that the demo, Overdrive and Greenwood are what rmac builds.

## 0.3.0 (preview)

Nova 68 runs in the browser, the editor shows where a program spends its frame, and the old raster trick works.

### In the browser

- Nova 68 at [mrskutt.github.io/Nova68](https://mrskutt.github.io/Nova68/): the machine built to WebAssembly (Musashi with emscripten, the C# ahead of time), with all the examples to choose from in the ROM's list, the picture in a canvas, the sound in an AudioWorklet, and the keys, the mouse and game pads.
- Own programs can be dropped on the page or opened: a `.n68`, or a `.s` or `.bas`, which is built in the browser first, with the files given with it.
- Links straight to an example: `?run=asm/overdrive/overdrive.n68`.
- `tools/serve_web.sh` builds it and serves it locally; a workflow publishes it on GitHub Pages.

### The editor on the computer

- A profiler (Debug → Profiler…, Shift+Cmd+R): the frame split between the program, the ROM and the time left to wait; the cycles per frame of each routine and each source line (Basic lines in Basic), live; and the busy lines tinted in the code. The machine counts the cycles of every instruction.

### The machine

- Raster timing as on the Atari ST: the palette and the backdrop change on the line the beam is on when the CPU writes them, so a routine that changes colour 0 while it runs leaves a band as tall as its time. The other registers are read once a frame, so double buffering does not tear. `VID_BEAM` reads the line.

### Examples

- `raster`: three routines change the background colour while they run, and the bands show how long each takes; the music's interrupt makes the edges move.
- The demo and Overdrive use the classic demo font of the late 1980s again; the font drawn for Nova 68 is kept as `nova_font.png` (`make_data.py nova_font.png` puts it back). Overdrive changes its colours just after the vertical blank.

### Fixes

- macOS: the whole `Nova68.app` is signed (ad hoc), so macOS no longer calls the downloaded app damaged.
- Nova 68 Basic: a `SAM PLAY` or `SAM LOOP` whose WAV file is missing is reported on its line instead of stopping the compiler.

## 0.2.0 (preview)

The editor helps in the code, programs become apps, the ROM lists the drive, and there is a whole game, a demo that pushes the machine, and a manual.

### The editor on the computer

- Completion: after two letters a list shows what fits, with what each does, in assembler and in Basic.
- Hover help: the word under the pointer described: an instruction with its syntax and 68040 cycles (as Nova 68 counts them), a register of the hardware or a ROM call, a Basic command or function, or the program's own name. F1 shows the same for the word at the caret.
- A Help menu: the manual, help on the word, the keyboard shortcuts, links to GitHub, the releases and reporting a problem, and About.
- The debugger changes registers and memory (also the chips' registers) while the program is stopped.
- File → Export as App…: a program as an app of its own for this computer; on macOS a Name.app.
- Build → Start the Machine: the machine with the ROM's program list.

### Nova 68 Basic

- Effects in braces in PLAY melodies, as in AMOS Like Basic: `{WAVE PULSE; VIBRATO 20, 6}`, `{ARP 0 4 7}`, `{SWEEP 4000, 1500}`, `{FADE 0, 2000}` and the rest.
- TRACK SFX: the instruments of a tracker sound bank as sound effects, recorded by the compiler with the ROM's player, so they sound exactly as in the tracker.
- Programs whose code is longer than 32 KB work: the compiler makes them with 32-bit branches by itself.

### The machine and the ROM

- The system ROM (0.2) lists the drive's folders and programs to choose from with the keys, and comes back to the list when a program ends. A program starts in its own folder.
- Started without a program the machine shows the examples; a program dropped on its window starts at once.
- The file interface: DIRENTRY lists a folder, SETDIR sets the current folder.
- The tracker player keeps the program's FPU flags (FPSR) over its interrupt.

### Examples and documentation

- Nova Blaster, a shoot'em up in Nova 68 Basic (`examples/basic/blaster`).
- Overdrive, a demo that pushes the machine: 4096 stars, a plasma computed by the CPU under all 256 sprites, a rotozoomer and a flat-shaded vector object, all at 60 frames a second, with its own tune (`examples/asm/overdrive`).
- The manual: one book about everything, as chapters in `docs/manual` and as `docs/Nova 68 - Manual.pdf`, built by `tools/build_manual.py`.
- The SDK and the manual list more quirks of rmac: `ds.d` reserves 16 bytes, FPU constants need a decimal point, and how `moveq` treats 128–255.

## 0.1.0 (preview)

The first release: the whole machine, its tools and Nova 68 Basic. Things may still change before 1.0.

### The machine

- A 68040 with FPU at 100 MHz (Musashi, with the 68881's transcendental instructions added), 128 MB of RAM and a system ROM with text, files, a program loader and a tracker player.
- Video: modes from 320 × 180 to 1280 × 720 in 16:9 and 320 × 240 and 640 × 480 in 4:3, a bitmap, two tile layers, 256 sprites with zoom, rotation and alpha, a line list ("copper") that changes any register on any line, and a pixel-exact sprite collision test.
- A blitter for fills and copies with scaling, flips, a mask colour and alpha.
- Sound: 32 voices with the synth of AMOS Like Basic (two oscillators, filter, envelopes, LFOs, echo, samples), a reverb, a delay and streamed sound; a timer clocked by the audio.
- Input: keyboard, typed text, the mouse and four game controllers.
- The window: full screen, three kinds of scaling, and F12 to reset.
- An icon, and on macOS a real app, Nova68.app.

### Tools

- A built-in 68k assembler that gives the same bytes as rmac (`nova68-asm`), and a converter for tracker songs from AMOS Like Basic (`nova68-convert`).
- An editor with themes, syntax colouring for assembler and Basic, errors in the code, and a debugger with breakpoints, steps, registers, disassembly, memory, and the sprites and the palette.

### Nova 68 Basic

The language of AMOS Like Basic, compiled to 68k code: procedures and recursion, texts, arrays, DATA, SELECT CASE and assembler inside Basic; drawing, screens and double buffering, sprites, bobs, tile layers and maps from the map editor, collisions and sprite groups; the keyboard, controllers and the mouse; sound effects, samples, synth music and tracker songs; files and ON ERROR.

Not yet: effects in braces in PLAY melodies, and TRACK SFX.

### Examples

Ten in assembler, among them an oldskool demo, and fourteen in Basic.
