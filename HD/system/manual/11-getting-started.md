# Getting started

## In the browser

Nova 68 runs in the browser at `mrskutt.github.io/Nova68`, with NovaOS and all the examples: start it, and double-click your way in (the examples are in `examples` on its drive). Your own programs (`.n68`, with the files they read) can be dropped on the page or opened with **Open program…**. The editor, the assembler and the debugger are in the downloaded Nova 68.

What you change on its drive, files saved, folders made, moved or deleted, NovaOS's settings and desktop, is kept in the browser and is there the next time. It stays in that browser on that computer: nothing is sent anywhere, and another browser has a drive of its own. **Your drive** under the machine downloads the drive as a `.zip`, or starts over with the drive Nova 68 comes with.

## Installing

Ready-built packages for macOS (Apple Silicon), Windows and Linux are on the releases page, `github.com/MrSkutt/Nova68/releases`. They need nothing else installed.

- **macOS:** unpack the `.tar.gz` and keep `Nova68.app` and the `examples` folder together. The app is not signed, so remove the quarantine once: `xattr -dr com.apple.quarantine` followed by the unpacked folder (type the command, a space, and drag the folder into the Terminal). Then start `Nova68.app`.
- **Windows:** unpack the `.zip` and start `app\Nova68.exe`. Windows asks the first time; choose *More info → Run anyway*.
- **Linux:** unpack the `.tar.gz` and start `app/Nova68`. The usual desktop libraries are needed (X11 or Wayland, fontconfig).

The command-line tools are beside the editor: `nova68-asm` and `nova68-convert` (on macOS inside the app, in `Nova68.app/Contents/MacOS`).

### Building it yourself

With the .NET 11 SDK, CMake and a C compiler:

```text
git clone https://github.com/MrSkutt/Nova68
cd Nova68
dotnet build
dotnet test
dotnet run --project src/Nova68.Editor
```

## The editor

The editor is where you write and run programs. **File → New** starts an assembler program, **File → New Basic Program** a Basic program, and **File → Open Example** opens the examples.

| Key | Does |
|---|---|
| F5 (Cmd+R) | Saves, builds and runs the program in the machine's own window; continues when it has stopped |
| Shift+F5 | Stops the machine |
| F7 (Cmd+B) | Only builds; the errors are marked in the code |
| Cmd+F (Ctrl+F) | Find; Cmd+Alt+F (Ctrl+H) replaces |
| Cmd+L (Ctrl+L) | Go to a line |

NovaOS's editor's keys, which are Devpac's, work here too, so the fingers are the same in both: **Alt+A** builds, **Alt+X** builds and runs, **Alt+S** saves (**Shift+Alt+S** as), **Alt+F** finds, **Alt+N** the next (**Shift+Alt+N** the one before), **Alt+G** goes to a line, **Alt+T** and **Alt+B** to the top and the end, and on a Mac **Ctrl+Y** takes the line out. Tab is a tab, as in NovaOS's editor, shown eight columns wide.

**View → Theme** chooses between the themes of AMOS Like Basic, among them the Amiga's Workbench with the Topaz font and the C64.

### Help in the code

- **Completion:** after two letters of a word a list shows what fits, with what each does: in assembler the instructions (where an instruction goes), the hardware's registers and the ROM's calls, and the program's own labels; in Basic the commands, the functions and the program's variables, procedures and labels. Enter or Tab takes the choice, Esc closes the list.
- **F1** shows the same for the word at the caret, with a button to this manual.
- **Hovering:** rest the pointer on a word and a box describes it: an instruction with its syntax and how many cycles it takes on the 68040 (as Nova 68 counts them), a register of the hardware or a ROM call with its value and comment from the SDK, a Basic command or function with its syntax from this manual, or the program's own constant or label.

### The Help menu

**Help** has this manual (the PDF beside Nova 68, or the one on GitHub), the manual online chapter by chapter, help on the word at the caret (F1), all the keyboard shortcuts, links to Nova 68 on GitHub, to the releases and to reporting a problem, and **About Nova 68**.

### The debugger

The program always runs with the debugger beside it, so it can be stopped at any time:

| Key | Does |
|---|---|
| F9 | A breakpoint on the line, or away |
| F6 | Pause |
| F11 | Step one instruction (in Basic one line) |
| F10 | Step over a call |
| F8 | Run one frame |
| Shift+Cmd+P (Shift+Ctrl+P) | The sprites and the palette, live |
| Shift+Cmd+R (Shift+Ctrl+R) | The profiler |

When the program has stopped, the debugger shows the registers, the code disassembled and memory. In Basic the steps and breakpoints are on the Basic lines.

A Basic program's variables are at the top of the debugger, by their names, as AMOS Like Basic shows them: whole and decimal numbers, texts, and arrays with their sizes (`DIM (10, 4)`). They follow the program twice a second while it runs, and are read again each time it stops; those changed since are in another colour, and the field above them filters by name or value. The pointer resting on a variable in the program shows its value too. While the program is paused, a double-click on a number puts it in the change row below the registers: type the new value and press Return (texts are shown, not changed). A double-click on an array opens its elements in a window of their own, with their indices, filtered by index or value, read again when the program stops or with Refresh; an element chosen there can be changed while the program is paused.

**Save state** and **Load state** (also in the Debug menu) keep the whole machine as it is, and go back to it: the CPU, the memory, the chips and the sound exactly as they were, also between two instructions where the debugger stopped. Save before the part that goes wrong, and you can go back and step through it again, as many times as you like. See [Saved states](#saved-states).

Registers and memory can be changed while the program is stopped: write what to change and the new value in the row under the registers, and press Enter or **Set**. What is a register (`D0`–`D7`, `A0`–`A7`, `SP`, `PC`, `SR`, `USP`, `SSP`), or an address or symbol with `.b`, `.w` or `.l` (`$FF010000.w`, `score.l`); memory is written through the bus, so the chips' registers can be changed too. The value can be `$1F`, `%101`, `42` or `-1`. Double-clicking a register, or a row's address in the memory view, fills the row in.

### The toolbar

Under the menus are buttons for the usual things: **New**, **Open**, **Folder** and **Save**; **▶ Run** (Continue when paused), **Build** and **■ Stop**; **❚❚ Pause**, **↓ Step**, **↷ Over** and **⇥ Frame** while debugging, and **● Break**; and the tools: **Sprites**, **Maps**, **Palette**, **Tracker** and **Profiler**. The buttons that do nothing right now are greyed out. A tooltip tells each one's key.

### The project folder and the preview

**File → Open Folder…** (Shift+Cmd+O) shows a project's folder on the left as a tree: its folders first, then its files, without hidden files and build output (`bin`, `obj`). Nova 68 remembers it until next time; **Close Folder** or ✕ takes it away, ⟳ reads it again. A double-click or Return opens a file:

- Source and text (`.s`, `.i`, `.bas`, `.txt`, `.json` and the like) in a tab, as File → Open.
- Everything else in the **preview**, a window of its own that shows the file last chosen:
  - pictures (PNG, JPG, GIF, BMP), as large as the window holds, with sharp pixels when larger than they are; −, +, **Fit** and **1:1**, the + and − keys or Cmd/Ctrl and the wheel zoom; **Open in the Sprite Editor** for a PNG;
  - Markdown drawn as a document, with its headings, lists, tables, code and pictures, and links that open web pages or the project's other files;
  - a PDF's first page (with macOS's Quick Look, elsewhere Poppler's `pdftoppm` if it is there);
  - a WAV's wave, length, rate and channels;
  - a program's (`.n68`) sizes, and **Run**;
  - a map's (`.amosmap`) size and tiles, and **Open in the Map Editor**;
  - a `.n68i` picture's frames, format and palette, and **Open in the Sprite Editor**;
  - anything else as text, or as bytes in hex.

**Open with the System** opens the file in the program the computer uses for it.

### The sprite editor

**Graphics → Sprite Editor…** (Shift+Cmd+E) draws pictures pixel by pixel, a frame at a time, as `SPRITE LOAD`, `IMAGE LOAD` and `TILE LOAD` read them.

- **Pictures in the program** lists every picture the Basic program in the active tab loads, with the frame size it asks for. Choose one and it opens ready to change; **Save** writes it back to the same file, in the same layout. A picture the program names that does not exist yet opens as a new one, and is saved where the program looks for it.
- **New…** makes a picture of frames of a size, **Open…** any PNG or `.n68i`. **Save As…** writes a PNG, or a `.n68i` for assembler in the format you choose: a byte a pixel or bitplanes (with the palette), RGB565 or RGB888 (see [Pictures: the .n68i file](32-assembler.md#pictures-the-n68i-file)). A name like `hero_W32_H48_B8.png` gives the frame size and count, as for `SPRITE LOAD`; **Frame** and **Cut** cut the picture again into frames of another size.
- The tools: ✎ pencil (P), ╱ line (L), ▭ box (R) and ◯ ellipse (E), filled or not, ▧ fill (F) and ⌖ picker (I). The right button picks a colour with any tool. **Mirror draw** draws everything mirrored left to right too.
- The colours: the palette, *T* for see-through, the colours the picture already uses, and any colour typed as `#RRGGBB` (or `#AARRGGBB`).
- The frames: the animation plays at the top right; `,` and `.` step between the frames; **Copy Frame** copies one to change into the next step; the arrows move a frame a pixel (round the edge), ⇋ and ⇵ flip it. Cmd+Z undoes, Shift+Cmd+Z redoes. −, + and **Fit** (or the + and − keys, 0, and Cmd/Ctrl with the wheel) zoom the picture, **Preview −/+** the animation.
- **Export for Assembler…** writes `name.bin`, the frames one after the other as palette indices (0 is see-through), `name_pal.bin`, their colours as `$AARRGGBB` longs from a palette colour you choose, and `name.i` with the size, the number of frames and the colours, for `incbin` and `include`.

### The map editor

**Graphics → Map Editor…** (Shift+Cmd+M) draws a level with the tiles of a tileset and saves it as the `.amosmap` that `MAP LOAD` reads (the same file as AMOS Like Basic's map editor).

- **From the program** lists each `MAP LOAD` with the `TILE LOAD` before it, so the map opens with the tiles the game draws it with.
- Choose a tile on the left and draw: ✎ pencil, ╱ line, ▭ box (filled or not), ▧ fill and ⌖ picker. The right button erases; Cmd+Z undoes.
- **Tile** is the tileset's tile size, **Map** and **Resize** the level's size in tiles. −, + and **Fit** (or the + and − keys, 0, and Cmd/Ctrl with the wheel) zoom the map; the − and + by the tiles zoom them.

### The tracker

**Music → Tracker…** (Shift+Cmd+K), the **Tracker** button, or an `.amostrk` opened from the project folder starts the tracker from AMOS Like Basic: songs of up to 32 channels in patterns, as in ProTracker, for the synth's voices. A song made here plays in AMOS Like Basic and the other way round.

- **What you hear is what a program plays.** The tracker runs a Nova 68 of its own, without a picture, whose ROM plays the song with the same 68k player as a program does. Changes while it plays are heard at once, without starting again.
- **Writing music:** **EDIT** (Space) turns typing on; Z–M and Q–P are the notes of two octaves (F1/F2 the octave), 1 lets a note go. F5 plays the song, F6 the pattern, F7 from the cursor's row, Esc stops; Help → Keys lists the rest (selecting, copying, transposing, rows in and out).
- **ORDER** on the left is the order the patterns play in; a channel can have its own order, so a bass line repeats while the melody changes. **INSTRUMENTS** on the right, with **LIBRARY…** for 70 ready-made sounds by category and your own saved among them.
- **The instrument page** (F4, or **EDIT INSTRUMENT**) is a synth's front panel. The sound goes from left to right: two oscillators (with the SID's combined waves, ring modulation and sync), the filter with its own envelope, the amp envelope (ADSR on faders, or points drawn as in FastTracker 2), pan and echo; under them the vibrato, two LFOs, a sample instead of oscillator 1, and the table, a step a tick. Every choice is a button with an LED, every value a knob (drag up or down, Shift for small steps, the wheel, or a double-click to type it). Play it with the note keys or the keyboard at the bottom; the scope shows the sound.
- **Save as WAV…** writes the song as a sound file, played once by the ROM as fast as the machine can (muted channels left out). `HD/examples/asm/music/neon_drive.amostrk`, an eighties synth song made with it, shows what the synth can do.
- **Save** writes the song (`.amostrk`) and beside it the `.n68s` that programs play: `TRACK LOAD "song.n68s"` in Basic, or `incbin` and `ROM_MUSICPLAY` in assembler (see [The tracker player](34-rom.md#the-tracker-player)).

![The instrument page: a synth's front panel.](../images/synth.jpg)

### The profiler

**Debug → Profiler…** shows where the program spends its frame. The machine counts the cycles of every instruction the CPU runs, and the profiler sums them while the program runs:

- **Now:** the last half second's frame, as a bar: the program, the system ROM (its calls and the music player), code elsewhere in memory, and the time left over, waiting for the vertical blank. With no time left to wait, the frame is full and the program will start to drop frames.
- **Routines:** the cycles per frame of each routine (from a label without a dot to the next), and their share of the frame's 1,666,666 cycles.
- **Lines:** the busiest source lines. In Basic these are the Basic lines.
- **Heat in the code:** the busy lines tinted in the editor, with their cycles per frame at the right.

Clicking a routine or a line goes to it. The sums start over with **Clear** and when the program is run again. An interrupt is counted with the instruction it came after; the cycles a routine spends in the calls it makes are counted in those routines, not in it.

## Exporting a program as an app

**File → Export as App…** makes an app of the program, to give to someone who has no Nova 68: it starts the program at once in the machine's window, with no editor and no start screen, and the window has the app's name.

- **What goes in:** the machine (without the editor), the program, and the files beside it that it reads while it runs, such as songs (`.n68s`) and data files. Pictures and sounds that the compiler has put into the program, and the source, stay behind.
- **macOS:** `Name.app`, with the Nova 68 icon. It is not signed, so whoever gets it opens it the first time with right-click → Open.
- **Windows and Linux:** a folder with `Name.exe` (or `Name`) and a folder `game` with the program.

The app is made for the computer the editor runs on. Exported from a downloaded Nova 68 it carries .NET with it and needs nothing installed, about 40–60 MB. The program's files are its drive, so what it writes ends up in the app's `game` folder.

## The machine's window

| Key | Does |
|---|---|
| F12 | Reset: the program starts again from the ROM, the memory as it was (`SYS_RESET` = 1) |
| Shift+F12 | Hard reset: the memory cleared, as when the machine is switched on |
| Cmd+F / Ctrl+F, F11 or Alt+Enter | Full screen |
| Cmd+P / Ctrl+P | Scaling: pixel perfect, fit to the window, or stretched over all of it. The window takes the picture's shape (16:9 or 4:3) and keeps it when it is sized; pixel perfect, it becomes whole times the picture's size, so that no black is round it. With a monitor, stretched or in full screen it is free. The window opens next time as it was closed: its size, place and scaling |
| Cmd+T / Ctrl+T | The picture tube effect: its looks in turn, then off |
| Cmd+B / Ctrl+B | A monitor round the picture: the C64's, the Atari's, a TV, a VGA monitor, then none |
| Cmd+S / Ctrl+S | A screenshot: a PNG in *Pictures/Nova 68* |
| Cmd+R / Ctrl+R | Starts a recording with sound, and stops it: an MP4 in *Movies/Nova 68* (*Videos* on Windows and Linux) |
| Cmd+G / Ctrl+G | Starts a GIF, and stops it: an animated GIF in *Pictures/Nova 68* |
| F5 | Saves the machine's state |
| F9 | Goes back to the saved state |
| Cmd+Q / Ctrl+Q | Quit |

Everything else, Esc included, goes to the program. The program's folder is the machine's drive: a program reads and writes files next to itself.

### The picture tube effect

Cmd+T (Ctrl+T) shows the picture as on a television or a monitor of the time: scanlines between the rows, the phosphor's red, green and blue stripes, a curved glass, darker corners and soft pixels. It has the looks of AMOS Like Basic's `SCREEN CRT`: *Standard*, *Subtle*, *Arcade monitor*, *Old TV* and *Sharp and flat*; one more press turns it off. The look is remembered until the next time.

**View → CRT Settings…** in the editor has a slider for each part (scanlines, curvature, phosphor mask, vignette, brightness and softness) and the ready-made looks; a machine window that is open follows the sliders at once. At the bottom is the look as a `SCREEN CRT` line with **Copy**, for a program that should always look like that: a program can ask for its look itself, in Basic with `SCREEN CRT` and in assembler with the `VID_CRT` registers (see [Video](22-video.md#the-picture-tube)). Its wish wins until Cmd+T. It is drawn as the picture is shown, so the machine and its programs do not see it, and it costs no machine time. On the web page the **CRT** button does the same, and `?crt=Old TV` in the address chooses a look.

Cmd+B (Ctrl+B) puts the picture in a monitor of the time, from AMOS Like Basic: a *C64 monitor*, an *Atari monitor*, a wooden *TV* or a *VGA monitor*, then none again. It is drawn at the window's size, so it is as sharp in full screen as in a small window; its glass has the shape of the picture, and the picture tube effect falls on the glass only. **Monitor** in the CRT Settings chooses the same, or a picture of a monitor of your own: a PNG with its glass made see-through. A program asks for one with `SCREEN FRAME "TV"` in Basic or `VID_FRAME` in assembler. On the web page the **Monitor** button does the same (the built-in four), the monitor drawn by the browser at the page's size, and `?frame=TV` in the address chooses one.

![The machine in the TV.](../images/monitor.jpg)

### Screenshots and recordings

Cmd+S (Ctrl+S) saves the picture as the window shows it, as a PNG, with a short flash. Cmd+R (Ctrl+R) starts a recording, with a blinking red dot in the corner and the time in the title; Cmd+R again stops it. The files are named after the program and the time, such as `greenwood 2026-12-10 14.30.05.png`, in a folder *Nova 68* among your pictures and films, and the title says which was saved.

What is saved is what you see: the picture tube look and the monitor are in it if they are on (the dot and the flash are not). The pixels are made larger by whole times, so they stay sharp on video sites: a 640 × 360 picture becomes 1280 × 720, and a screenshot with the tube or a monitor 1920 × 1080.

A recording keeps every frame the machine runs, 60 a second, with its sound exactly as it was made, so picture and sound never drift apart. If the computer cannot keep up, the machine slows rather than drop a frame. It is written as a QuickTime movie while it runs; when it stops it is made into an MP4 (H.264 and AAC), with ffmpeg if it is installed and otherwise with the Mac's own avconvert. Without either, the `.mov` stays: VLC plays it, and the video sites take it. Quitting while recording saves what was recorded first.

Cmd+G (Ctrl+G) records an animated GIF instead, for a web page or a README: no sound, 30 pictures a second (every other frame), looping. A GIF has 256 colours, so it takes the machine's own pixels without the tube or the monitor, made larger by whole times to about 360 rows (a 320 × 180 picture becomes 640 × 360), which a web page shows as it is. A picture of at most 255 colours comes out exactly; with more (raster colours, 24-bit modes, Spectrum 512) the 255 that suit it best are chosen. Each picture holds only what changed, so a still title screen costs almost nothing, while a game that scrolls the whole screen takes about 0.8 MB a second: keep GIFs short.

A program (`.n68`, `.s` or `.bas`) dropped on the window starts at once, with its folder as the drive. Started without a program (in the editor: **Build → Start the Machine**), the machine starts NovaOS on its drive, the folder `HD` beside Nova 68 (see [NovaOS](#novaos)); with Shift held, the system ROM's program list: choose with Up and Down and start with Return.

The machine can also be started on its own with a program, without the editor:

```text
dotnet run --project src/Nova68.Host -- HD/examples/asm/demo/demo.n68
```

A `.s` or `.bas` file given there is built first.

### Saved states

F5 saves the machine's state: everything in it at that moment, the CPU's registers and its FPU, the memory in use, the chips' registers, the sprites and the line list, the sound's voices with their envelopes, filters and echoes, the reverb, the timer, the blitter and where the open files were. F9 goes back to it, and the program carries on exactly as it did from there, picture and sound alike: a hard bit of a game tried again, or a bug come at once more. A state is about 0.5–1 MB and takes a few hundredths of a second either way.

The state is also kept in a file for the program (in `States` beside Nova 68's settings), so F9 goes back to it after the machine has been closed and started again. One state is kept for each program; F5 replaces it. In the editor the debugger's **Save state** and **Load state** do the same, also while the program is stopped in the middle of a frame.

What is not in a state: the keys held now (they are as you hold them), and the files themselves (a file the program wrote after the state stays written; it is opened again where it was). A state saved by another version of Nova 68 is refused. On the web page F5 reloads the page, so states are for the machine on the computer.

## NovaOS

Started without a program (the app on its own, or **Build → Start the Machine** in the editor), the machine starts NovaOS: a desktop over its drive, the folder `HD` beside Nova 68 (NovaOS itself in `HD/system`, the examples in `HD/examples`, and room for anything of your own), with a menu bar and a clock at the top, the drive *Nova HD* at the top right, the Dock at the bottom, and a window onto the drive. Hold Shift while it starts for the ROM's program list instead.

- **Windows:** drag one by its title bar, size it from its bottom right corner, scroll it with the wheel or its scroll bar (drag the thumb, or click above or below it for a page, held for more), and close it with the red button (or Cmd/Ctrl+W). The yellow button (or Cmd+M) puts it away into the Dock. The green button, or a double-click on the title bar, makes it as large as the screen above the Dock, and again back. A click brings it to the front; the one in front has the darker title bar.
- **Opening:** a double-click on a folder shows it in the same window. The back and forward buttons at the left of the title bar (Cmd+[ and Cmd+]) go back where the window was, and forward again, as in a web browser; with nowhere to go back to, back goes up a folder. Backspace (*File → Enclosing Folder*) goes up. With **View → Folders in New Windows** checked, each folder opens in a window of its own instead (one already open comes forward); Cmd, Ctrl or Alt held while double-clicking does the other of the two. The setting is kept. A double-click on a program (`.n68`) starts it, and one on a Basic program (`.bas`) or an assembler source (`.s`) builds it first, into the program beside it, when that is older than the source; with Cmd, Ctrl or Alt held, the source is shown as text instead. If it has errors, a window tells them, and *Show Line* opens the source at the first one, lit. *File → Build and Run* does the same for the one chosen. When the program ends, NovaOS comes back with its windows where they were. A game that never ends: F12 resets the machine, and NovaOS starts again.
- **Texts:** a double-click on an include file (`.i`), notes (`.md`, `.txt`) or another file that is not a program, a source, a picture or music shows it (*File → Open as Text*, or a double-click with Cmd, Ctrl or Alt on a source, shows any file so) in a window, its lines numbered, each letter the same width so that code lines up, tabs every eighth column. UTF-8 is read: å, ä, ö, é and ü are in the font, and dashes and quotes become their nearest.
- **The editor:** texts open in the editor, an app (`system/apps/editor.s`), a window for each file that can be sized and zoomed. Click to put the cursor, type, and Return starts a new line as far in as the one before. The arrows, Home, End, Page Up and Page Down move, Cmd with the arrows to the ends of the line and the text, Backspace and Delete take out, Tab is a tab. The status line under the text tells the line and the column, and a star after the window's name that it has changed. The keys are Devpac's: **Alt+A** assembles (the text saved first; its errors shown, and the first error's line lit and the error in the status line), **Alt+X** runs, **Alt+S** saves, **Shift+Alt+S** saves as and **Cmd+O** opens another text (in a window of its own), each in the file sheet (see below), **Alt+F** finds (a field in the status line, any case: found as it is typed, every place lit, Return the next, Shift+Return the one before, Esc done), **Alt+N** finds the next and **Shift+Alt+N** the one before, **Alt+G** goes to a line, **Alt+T** and **Alt+B** to the top and the end, **Ctrl+Y** takes the line out. Text is chosen by dragging over it, with a double-click (a word), or Shift with a click or with the moving keys; **Cmd+X**, **Cmd+C** and **Cmd+V** cut, copy and paste, **Cmd+A** chooses all, typing replaces what is chosen. **Cmd+Z** undoes, as far back as it goes (what was typed in one go at once), and **Shift+Cmd+Z** does it again. The **Edit** menu and the editor's own **Text** menu (in the menu bar while it is in front) have the same, and *New → Basic Program* and *Assembler Source* make `untitled.bas` or `untitled.s` in the folder in front, a start that runs, open in the editor. Opened from *Apps* it has no file: type, and Alt+S asks for a name in the file sheet (`untitled.txt` to start with) and saves it there. A window with changes asks *Save*, *Don't Save* or *Cancel* when it closes (Save without a file asks for its name first), the clipboard is shared by every window, and NovaOS saves the changes before it starts a program or makes way for the program list (a text without a file into a new one at the drive's top, `untitled.txt`, `untitled 2.txt` …, which its window has when it comes back). On a Mac, Alt (Option) with a letter is a command, not a letter; with a digit it still types `$`, `@`, `[` and the rest.
- **The terminal:** *Apps → Terminal* (`system/apps/terminal.s`) is a shell, as on Linux: type a command and Return. `ls` lists a folder (`-l` with sizes and dates; folders blue, programs green, sources yellow), `cd` goes into one (`cd ..` up, `cd -` back, `cd` alone to the top), `pwd` says where it is, `mkdir` (`-p`), `rmdir`, `rm` (`-r` for folders, `-f`), `cp` (`-r`), `mv` and `touch` make, remove, copy, move and rename, `cat`, `head` and `tail` (`-n 20`), `grep` (`-i`, `-n`, `-v`, what is found in red) and `wc` read texts, `echo` writes, and `> file` puts what a command writes into a file (`>>` after its end). `open` opens a file or folder as a double-click would (`open .` this folder in a window), `edit` opens a file in the editor (made if it is not there), and a program's name runs it: `game` finds `game.app`, `game.n68`, `game.bas` or `game.s` in the folder, or an app in `system/apps` (`calculator`, `editor`). `date`, `history`, `clear` and `exit` are there too, and `help` lists them all. A path starts in the folder the prompt shows, or at the drive's top with `/`. `*` and `?` in a name match the names in its folder (`rm *.bak`), and `"..."` or `\` keeps a space in a name. Tab completes a name (twice the same: those it could be are shown), Up and Down bring back lines typed before, Ctrl+C drops the line, Ctrl+L (*Shell → Clear*) clears the window, Cmd+V pastes, the wheel and Page Up scroll back, and a file dropped on the window is typed as its name. `rm` removes for good (not to the Trash), and never the drive's top or `/system`. When a program it ran ends, the terminal is there again as it was, in the same folder.
- **Paint:** *Apps → Paint* (`system/apps/paint.s`) draws pictures in NovaOS's colours, a byte a pixel. The tools are at the left: the pencil, a line, a rectangle and a filled one, an oval and a filled one, the fill (the part of one colour that is pressed, to its edges) and the picker (Alt with a click picks up a colour with any tool too); their keys are P, L, R, Shift+R, O, Shift+O, F and I. The colours are under the picture: see-through (shown as checks), NovaOS's greys, and its colour cube, 180 colours. **+** and **−** zoom (or Cmd with the wheel), up to 16 times; the wheel and the arrows scroll (Shift: across). Cmd+Z undoes, twelve steps back, and Shift+Cmd+Z does it again. Its *Picture* menu has Save (Cmd+S), Save As, Open (Cmd+O) and Export PNG, each in the file sheet (see below); New Picture (320 × 180 or 640 × 360, white) and New Sprite (64, 32 or 16 square, see-through); Zoom In, Zoom Out and Clear. A picture is a `.n68i` (a byte a pixel, its palette NovaOS's) that programs and the desktop use as it is, its frames under each other; one made elsewhere gets the nearest of NovaOS's colours. Open reads a PNG too, of up to 640 × 512: a colour NovaOS has stays that colour, the others are dithered in its cube, and a pixel more than half see-through is see-through; Save writes it back as a PNG (a picture whose name ends in `.png` is saved as one). Drop a `.n68i` or a PNG on Paint's window to open it there. Export PNG writes a PNG that any computer opens. Changes are asked about when the window closes, and saved when NovaOS makes way for a program (an untitled picture into `untitled.n68i` at the drive's top).
- **Help:** *Apps → Help* (`system/apps/help.s`) is this manual, in NovaOS: the chapters are on the drive in `system/manual`. It opens on the contents; a link goes to its chapter (and its heading), and one to an example's source opens it in the editor. **Contents**, **Back**, **<** and **>** (the chapter before and after, ← and → too) are at the top; the wheel, the arrows, Page Up and Down, Space, Home and End scroll, and Backspace goes back. The headings, paragraphs, lists, tables and code are laid out by the app itself as wide as its window, which can be sized; a Markdown file dropped on it is shown the same way.
- **Archives:** *Apps → Archives* (`system/apps/archives.s`), or a double-click on an archive — zip, lha, tar, tgz, gz, 7z, rar, bz2, xz, arc, arj … — lists what is in it: each file's path, size and date. **Extract All** unpacks it beside the archive, in a folder of its own named as it (unless all in it is in one folder already), **Extract** only the rows chosen (a click, Cmd+click one more, Shift+click all between, Cmd+A all; Return or a double-click extracts them); the folder opens when it is done. Files and folders dropped on a window with no archive in it are gathered, and **Make Zip** packs them into `Archive.zip` beside the first. The host reads and makes the archives, so it is the same on the web. The terminal has them too: `unpack` (and `unzip`, `unlha`, `gunzip`), `pack` (`zip`), `gzip` and `tar -t|-x|-c`.
- **Deep Field:** *Apps → Deep Field* (`system/apps/deepfield.s`), a game: black holes hide in a field of stars. A click scans a sector, and its number tells how many holes lie in the eight around it (an empty one scans its neighbours by itself); the right button (or Ctrl+click) sets a beacon where a hole must be. A click on a number whose holes all have beacons scans the rest around it. The first scan is never a hole. Small, Medium and Large, each one's best time kept; Space or N a new field, 1, 2 and 3 the sizes.
- **Browser:** *Apps → Browser* (`system/apps/browser.s`) reads **Gemini** and **Gopher**, the small webs of text, and **FTP** folders: the computer Nova 68 runs on fetches the pages, and the app lays them out as Help does (Gemtext's headings, paragraphs, lists, quotes and preformatted text; a Gopher menu's texts as they are, each of its items a link; an FTP folder's folders and files as links, with their sizes — anonymous, or `ftp://name:password@server/` — a text file shown, another fetched). **Home** (its own page of places to start), **Back**, **Reload** and the address are at the top: a press on the address, Cmd+L or a letter typed edits it, Return goes there, Esc leaves it (an address without `gemini://`, `gopher://` or `ftp://` is taken as Gemini's; Cmd+V pastes one). A page that asks for a text — a search — has the address field ask for it. A link to a file that is no page (a picture, a zip …) asks first: **Download** (into `/Downloads`, under a name of its own), **Download As…** (the file sheet: any folder, any name) or **Cancel**; then **Open**, **Unpack** (an archive, beside it in a folder of its own) and **Show in Folder**. The right button (or Ctrl+click) on a link has Open, Download As… and Copy Address, elsewhere Back, Reload and Copy Page Address. Backspace and Cmd+[ go back, Cmd+R fetches the page again; the window goes on while a page comes, and keeps its address when NovaOS starts again. In a web browser there is no net to reach: the app says so.
- **The tracker:** *Apps → Tracker* (`system/apps/tracker.s`) writes music in the songs of the editor's tracker and AMOS Like Basic (`.amostrk`), in NovaOS, on the web too. At the top Play (the song from the position in the order list), Pattern (the pattern, again and again), Stop, Edit (whether notes typed go in), the song's speed and tempo (heard at once while it plays), the octave the keys play, its channels (3–32), the instrument a note gets (its number and name), the pattern at the position (**<** and **>** choose another), Ins (a position after it, playing the same pattern), Del (the position out), New (a new pattern, empty, at the position), the pattern's rows and the step the cursor moves after a note; Shift with **<** or **>** goes ten at a time. At the left the order list (a click chooses a position), at the right the pattern: each row's notes, instruments, volumes and effects, a channel to a column, `C-4 01 40 A04`. The keys are the editor's tracker's: the letters are a piano (Z S X D C V G B H N J M the octave chosen, Q 2 W 3 E R 5 T 6 Y 7 U I 9 O 0 P the one above; F1 and F2 an octave down and up), and each note is heard as it is typed; 1 lets go of a note; in the instrument, volume and effect columns hex digits (and the effect's letter). The arrows move (Shift with them chooses a block), Tab goes to the next channel, Space turns Edit on and off, Delete or Backspace clears, Return plays the song, Shift+Return or F6 the pattern, F7 from the cursor, Esc stops; while it plays its row is green, and with Edit off the cursor follows it. Cmd+Z and Shift+Cmd+Z undo and redo (24 edits), Cmd+X, C, V and A cut, copy, paste and choose all of a pattern, Cmd+Up and Cmd+Down transpose a block or a note (Shift: an octave), Cmd+I puts a row in, Cmd+Backspace takes one out (Shift: in every channel), Cmd+Left and Cmd+Right go to the position before and after. Alt+S saves (the `.n68s` for programs beside it too, as the editor's tracker does), Shift+Alt+S saves as, Cmd+O opens, in the file sheet; drop a song on its window to open it; its *Song* menu has these and Copy the Pattern as New. While the song or a pattern plays, what is typed is heard at once: a pattern's notes are put into the song playing, an instrument changed is heard from its next note as the song plays on, and the rest (its rows, the order list, the speed, a new instrument) makes it play again from the next row. A click on a channel's number mutes it (its number red), again hears it; Shift with a click hears it alone, again all. **The instrument** (F3, or a click on the instrument's name; F3 again goes back to the pattern) shows its parameters to change with **<** and **>**, or Up and Down to choose one and Left and Right to change it (Shift: more): its wave, volume, pulse width and its PWM, pan, vibrato, the envelope (attack, decay, sustain, release), the filter, its cutoff and resonance, and the second oscillator (its wave, semitones, detune, mix); the piano's keys try it. Its other pages (the segments at its top, or Tab) have its two LFOs (what each moves: the pitch, the volume, the cutoff, the resonance, the pulse width, oscillator 2's pitch or mix, or the pan; its wave; its depth, in cents for the pitch, semitones for the cutoff, percent for the rest; its rate in Hz, or a turn in so many of the song's rows; a delay; whether it starts again with each note) and its echo (how much, its time or its rows, its feedback). *Env* draws its volume envelope with points instead of the ADSR, as in FastTracker 2 (*Envelope: Points* makes one from the ADSR): a click in the graph puts a point there, a drag moves it (between its neighbours; the first stays at tick 0), Alt+click or Backspace takes the one chosen away; beside it the point a held note stays at (*Sustain*), the loop's first and last points, and the fade-out after a note is let go. *Pan* draws the pan the same way (right at the top, left at the bottom). *Table* has its table, a step a tick, in a list: each step's wave (*Same*: as it was), semitones from the note, pulse width and oscillator 2's semitones; a click or Page Up and Down chooses a step, Insert puts a new one in before it, Backspace takes it out, *Steps* says how many and *Loop from* the step it goes on again from (*Stay*: it stays at the last). *Sample* plays a WAV file instead of the oscillator: *Choose…* takes one from the drive (in the file sheet; the wave becomes Sample), its waves are drawn, *Note* is the note it sounds at as it was recorded, and a drag in the waves moves the nearer end of its loop (*Loop to* at *Once*: it is played once, no loop). A click on its name lets it be typed (Return gives it the name, Esc leaves it). *New* makes an instrument, and the *Song* menu's *Take the Instruments From* takes another song's, for a new song. The song's channels' own orders are made in the editor's tracker, and kept as they were. Changes are asked about when the window closes, and saved when NovaOS makes way for a program (a song without a file into `untitled.amostrk` at the drive's top). A double-click on a song still plays it in the player.
- **The file sheet:** Open and Save As in the editor, Paint, the tracker and the form designer come down from the top of the app's own window as a sheet: the drive's folders a folder at a time (folders first, then the files of the kinds the app opens, with NovaOS's icons), **Up** and where it is (*Nova HD / Music / Mods*), and to save, the name, which the first letter typed replaces. Up and Down choose (Home, End, Page Up and Down too), Return or a double-click opens a folder or chooses a file, Cmd+Up goes up (Backspace too, to open), letters typed choose the first name they start, the wheel scrolls, Esc or **Cancel** closes it. A name typed without a kind gets the app's (`.n68i`, `.form`); saved over a file of that name it asks first, and Save again replaces it. A folder dropped on the window goes there. The sheet is `HD/system/files.s`, which the apps include as source; another app can too.
- **Find:** *Apps → Find* (`system/apps/find.s`) finds files on the drive. Type a name, or a part of one (`*` and `?` as in the terminal), and Return: every folder is looked through, a little each frame so that NovaOS goes on as before, and what is found shows as it is found, with the folder it is in. With **Contents** (or Tab) it looks for the words in the texts instead (`.txt`, `.md`, `.s`, `.i`, `.bas` and others up to 512 KB), small and capital letters alike: a row for each line they are on, with the line. A double-click on a row, or Return once it is chosen with the arrows, opens it as a double-click in a folder would; a line in a text opens in the editor at that line; with Alt, the folder it is in. Esc stops, and again empties the field. Drop a folder on its window to look only in it, or choose *Find in Folder* in a folder's menu (the right button on it, or in a folder window where there is no icon, for that window's folder): Find opens, or comes to the front, looking there (Esc with nothing typed: the whole drive again).
- **The volume and the mixer:** the speaker in the menu bar, left of the clock, shows how loud all is (its waves) or that it is muted (a cross). Clicked, its menu has a slider, the master's fader of the sound chip's mixer, dragged or clicked, **Mute**, and **Mixer…**: *Apps → Mixer* (`system/apps/mixer.s`) shows the chip's mixer as a mixing desk, a strip for each source: the voices sixteen at a time (*1–16*, *17–32*), the YM's A, B and C, the stream (*DMA*: sampled sound), the reverb's and the delay's returns, and the master (*Main*). Each has a fader (dragged, the wheel, a double-click puts it at the top), **M** to mute it and **S** to hear it alone, and LEDs beside its fader that light up as loud as what comes through it is, green, yellow, red at full scale, the loudest held a moment; the master has a column for each side. **Reset** puts all at the top, none muted or solo. A fader's place squared is its gain, as on a real desk, so the quiet end has room. The mixer sits after what programs set, so a game's or a song's own volumes stay as they are, and NovaOS keeps it in `novaos.cfg`: the next time it starts, and after a program, it is as it was (see [the sound chip's mixer](24-sound.md#the-mixer)).
- **Activity Monitor:** *Apps → Activity Monitor* (`system/apps/monitor.s`) shows what NovaOS and its apps are doing. At the top the CPU: a graph of how much of it was used in each of the last 128 seconds, drawn again each second, and its share of the last second, the system's (NovaOS and the interrupts, such as the ROM's music player) and the apps'. It counts all the CPU does: the machine counts the cycles it waits in `STOP` (`SYS_IDLE_COUNT`), and the rest is used. Under it NovaOS and each window, its kind, its app's share of the CPU and the memory its app has (the wheel scrolls them); choose one, and **Show** (or a double-click, or Return) brings it to the front, **Close** (or Delete) closes it as its close button does, an app with changes asking first. At the bottom the memory: NovaOS's (its program, screens and buffers), the apps' (each one's room in their pool: all the RAM NovaOS does not take, but the stack's last megabyte) and what is free. An app's share is measured with the beam around NovaOS's calls of it; the monitor's own drawing, once a second, shows too: each time a window is drawn, NovaOS puts the whole screen together with the blitter.
- **Pictures:** a double-click on a PNG (any bit depth and colour type, not interlaced) or a `.n68i` shows it in a window with its size in the title, as large as fits: a small one whole times larger (up to eight), a large one smaller. Where it is see-through, a light checked ground shows through. Sizing the window or the green button shows it larger or smaller. NovaOS keeps 180 colours of its palette for pictures, a cube of six reds, six greens and five blues, and dithers each picture's colours into them.
- **Music:** a double-click on a song plays it in the player: an `.n68s`, a tracker song (`.amostrk`, its samples beside it or in a folder above, as the tracker finds them), a ProTracker module (`.mod`), a FastTracker 2 module (`.xm`) an Atari ST YM song (`.ym`) or a C64 SID song (`.sid`), which the host makes an `.n68s` as it is opened, or an MP3 (`.mp3`) or an Atari ST SNDH song (`.sndh`), which the host decodes (an SNDH on an ST of its own) and the sound chip only plays ([Songs](35-songs.md)). The player's list is the songs in that folder, and when one ends the next plays; **<<** and **>>** go back and forward through it, a click on a name plays that one, and the wheel scrolls it. Its display shows the song's name, where it is (position and row; a YM, a SID or an MP3: the time, of its length), how long it has played and a light for each channel that sounds; **Play** and **Stop** (Space too, and ← and → go back and forward). A SID or SNDH song with several tunes plays its own first; ↑ and ↓, or a click on *◀ Tune 2 of 19 ▶* in the display, play the one before or after. **Add...** shows the drive's folders in the player: a double-click goes into a folder (or `..` up), a double-click on a song adds it to the list, **Add All** adds the folder's songs, and **Done** (or Esc) shows the list again; songs or a folder dragged onto the player are added too. Its views (Tab goes to the next): **List**; **Info**, what the song's file says about itself; **Scope**, the wave as it is heard, held still where it rises through 0; and **Spectrum**, 32 bands from 94 Hz to 18 kHz as a stereo's display shows them, its highest of late falling slowly. Closing the player stops it. The player is an app, `system/apps/player.app` ([Apps](36-apps.md)), its source beside it.
- **Files:** *New → Folder* (Cmd+Shift+N) makes a folder in the front window, its name ready to be typed. *Rename* (F2, or a second, slower click on a chosen name) edits a name where it is: type, move with the arrows, Home and End, Return keeps it and Esc forgets it. *Duplicate* (Cmd+D) makes a copy beside it, "… copy". Dragged onto another folder's window, onto a folder or onto the drive, an icon is copied there; with Cmd (Ctrl) held it is moved instead. **Choosing more than one:** Shift with a click chooses all from the one chosen to that one, Cmd with a click chooses one more (or one less), and **Cmd+A** (*Edit → Select All*) all in the folder; they are dragged, cut, copied and pasted together. **Cmd+C** and **Cmd+X** (*Edit → Copy* and *Cut*) keep the chosen files and folders in mind, and **Cmd+V** (*Paste*) puts it in the folder in front: copied, or after Cut moved (and then forgotten). A folder is never pasted into itself. A window on a folder that is renamed or moved goes with it. Nothing is ever replaced: a name that is taken gets "copy" or a number.
- **The Dock**, at the bottom of the screen as on the Mac: the drive, your favourites, a line, the windows put away and the Trash. Pointed at, an icon's name shows above it; a click opens it, and a window put away glides back to where it was. Drag a file or a folder onto the Dock to keep it there (seven at most); a click on it opens it as a double-click would, and its menu (the right button) has *Remove from Dock*. Drag an icon along the Dock, over another favourite (or another window put away), to change their order. A window put away has *Close Window* in its menu. The favourites and the windows put away are kept in `novaos.cfg`, so they are there again after a reset. With *Dock: Auto-hide* in the Control Panel it slides away, and out again when the pointer reaches the bottom of the screen; zoomed windows then take the whole height.
- **Trash:** drag an icon to the Trash in the Dock, or *File → Move to Trash* (Cmd+Backspace). A click on the Trash shows what is in it, and what is dragged out of it moves out. *NovaOS → Empty Trash* (Cmd+Shift+Backspace) asks first, then erases what is in it for good. The Trash is the hidden folder `.trash` at the top of the drive.
- **Control Panel** (in the NovaOS menu): the desktop's colours, six of them, and a picture on it: drag a PNG or a `.n68i` onto its little desktop, or choose one and *File → Use as Desktop Picture*. A large picture covers the screen, a small one is tiled, and where it is see-through the colours show; *None* takes it away, and without one NovaOS's logo is at the desktop's bottom right, in its colours. Then the accent colour, how quick a double-click must be, the picture tube (*Default* is the host's own choice, Cmd+T; *Off*, or one of five looks) and a monitor round the picture (*Default*, Cmd+B; *None*, the C64's, the Atari's, a TV or a VGA monitor): the arrows step through them, and a click on the name shows them all in a list. The tube and the monitor stay for the programs NovaOS starts, unless they ask for their own. *Screen*: 640 × 360, 1280 × 720 or 640 × 480 (4:3); in a larger one the letters and icons stay as they are, and there is more room for windows. NovaOS starts again in the new size, its windows where they were. *Dock*: *Always* there, or *Auto-hide*. All is kept in `novaos.cfg`.
- **Save Desktop** (in the NovaOS menu) keeps the windows as they are, in `desktop.inf` beside NovaOS, as on the Atari: when the machine is switched on, or after a hard reset (Shift+F12), NovaOS opens them so. After a reset (F12) or a program, the windows are as they were last; the settings are always kept.
- **View:** *as Icons* or *as List* for the front folder; the list shows each file's size and when it was changed. *by Name*, *by Size* (the largest first; the folders by name) or *by Date Modified* (the newest first) orders it, folders first, and *Reverse Order* turns it the other way round; in a list a click on a column's header does the same, a second click the other way round, and the header it is ordered by is dark, an arrow beside it up when the least (A, the smallest, the oldest) is at the top. Each window keeps its order, in `novaos.cfg` too. *Folders in New Windows*: see Opening.
- **Keys:** the arrows choose in the front window, Return opens, Backspace shows the folder above, Esc closes a menu.
- **The right button** (or Ctrl+click) opens a menu at the pointer of what can be done with what is under it, the icon chosen first: on a file Open, Open as Text, Rename, Duplicate, Move to Trash, Cut and Copy, on a folder Find in Folder, on a source Build and Run, on a picture Use as Desktop Picture; in a folder where there is no icon New Folder, New Basic Program, New Assembler Source, the views, Enclosing Folder, Find in Folder and Paste; on a title bar Close Window and Minimize; on the desktop Control Panel, Save Desktop and Nova HD; in the Dock Open, with Remove from Dock on a favourite, Close Window on a window and Empty Trash on the Trash. Let go on an item and it is done; let go where it was pressed and the menu stays for a click.
- **Menus:** *NovaOS* has About NovaOS, Control Panel, Save Desktop, Empty Trash and Program List (the ROM's list); *File* has Open, Open as Text, Build and Run, Close Window, Minimize, Rename, Duplicate, Move to Trash, Use as Desktop Picture, Back, Forward, Enclosing Folder and Nova HD; *New* makes one in the folder in front: a Folder, a Basic Program, an Assembler Source or a Form (opened in the form designer, see [Apps](36-apps.md)); *View* as Icons, as List, by Name, by Size, by Date Modified, Reverse Order and Folders in New Windows; *Apps* the apps in `system/apps` (the activity monitor, Archives, the browser, the calculator, Deep Field, the editor, Find, the form designer, Help, the mixer, Paint, the player, the terminal, the tracker …), one chosen opened, or its window brought to the front; *Edit* Undo, Redo, Cut, Copy, Paste and Select All (Cut, Copy and Paste on files with a folder in front); with the editor in front, its *Text* menu has Save, Save As, Assemble, Run, Find, Find Next, Find Previous and Go to Line; with the terminal, its *Shell* menu has Clear and Commands; with Paint, its *Picture* menu (see Paint); with the tracker, its *Song* menu (see the tracker). An app's menu comes after NovaOS's, a line between them.

NovaOS is a program on the drive (`HD/system/novaos.s`), in 68040 assembler. Each window keeps its own picture, drawn by the CPU when its contents change; the blitter puts the screen together from the desktop, the windows with their shadows, the Dock and the menu bar whenever something moves (and makes a window small for the Dock, and scales it on its way there), and the pointer is a sprite. It reads the screen's size from the video chip, so another mode is a change of one line. It starts programs with the ROM's Run call, which starts NovaOS again when they end; its windows are kept in `novaos.cfg` beside it. It unpacks PNG files itself, with an inflate in 68040 assembler after Mark Adler's *puff* (`HD/system/png.s`, which Paint includes too), and the ROM's music player plays its songs.

## The first program in assembler

```asm
        include "nova68.i"

        text
start:  lea     hello,a0
        rom     ROM_PRINT               ; moveq #ROM_PRINT,d0 + trap #1
.wait:  rom     ROM_WAITVBL             ; wait for the next frame, for ever
        bra.s   .wait

        data
hello:  dc.b    "Hello, world!",10,0
```

`include "nova68.i"` brings in the names of the hardware registers and the ROM's functions. `rom` is a macro that calls the ROM: the function's number in D0 and `TRAP #1`. The program is a `.n68` file, laid out as an Atari TOS PRG: the machine loads it at `$0010 0000` and starts it in supervisor mode.

## The first program in Basic

```basic
INK 3 : PRINT "Hello from Nova 68 Basic!" : INK 14
FOR I = 1 TO 5
  PRINT I; " squared is "; I * I
NEXT
```

A Basic program is compiled to 68k code and runs on the machine like any other program. Part 4 describes the language.
