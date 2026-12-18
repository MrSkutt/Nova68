# Nova 68

**A made-up home computer with a real 68040, for writing assembler the way it felt on the Atari ST and the Amiga, without their limits and hassle.**

Nova 68 is an emulator for a computer that never existed. It has a real 68040 CPU with an FPU, 128 MB of flat RAM, tile layers, 256 hardware sprites, a "copper" line list, a 32-voice synth sound chip with a YM2149 beside it, and a small system ROM. Everything is memory-mapped, documented and predictable, so you write 68k code with the built-in assembler (or rmac or vasm), run it, and see and hear the result straight away. Without a program it starts NovaOS, its own desktop in 68040 assembler, with windows, a Dock and apps: an editor, Paint, a terminal, a tracker, a form designer, a music player and more.

![Greenwood, a platform game in assembler: Pip the gnome runs through a forest of many layers, gathering acorns and jumping beetles and pits](docs/images/greenwood.gif)

**[Try it in your browser](https://mrskutt.github.io/Nova68/)**: the machine with all the examples, on NovaOS, its own desktop; what you change on its drive is kept in your browser. Straight to [the platform game Greenwood](https://mrskutt.github.io/Nova68/?run=examples/asm/greenwood/greenwood.n68), [the racing game Neon Drive](https://mrskutt.github.io/Nova68/?run=examples/asm/neondrive/neondrive.n68), [the demo Overdrive](https://mrskutt.github.io/Nova68/?run=examples/asm/overdrive/overdrive.n68) or [the game Nova Blaster](https://mrskutt.github.io/Nova68/?run=examples/basic/blaster/blaster.n68). A program of your own goes to someone as a link (the editor's *File → Share as a Link*): the program is in the link itself, and the page builds it and runs it.

## What it has

- **CPU:** a 68040 with FPU at 100 MHz, emulated by [Musashi](https://github.com/kstenerud/Musashi). Real 68k machine code, so rmac, vasm, vbcc and gcc m68k all work.
- **Graphics:**
  - Modes from 320 × 180 to 1280 × 720 in 16:9, and 320 × 240 and 640 × 480 in 4:3, with a 256-colour palette with alpha, RGB565 or 24-bit RGB888.
  - The bitmap as a byte a pixel or as eight bitplanes (each with its own address and scroll), scrolled pixel by pixel, with a modulo for pictures larger than the screen.
  - A bitmap layer.
  - Two tile layers with wrapping maps and smooth scrolling.
  - 256 sprites up to 64 × 64 with scaling, rotation, flipping, priority and transparency, with no per-line limits, and a pixel-exact collision test in the chip.
- **Input:** key events and typed Unicode text in queues, a held-key map, the mouse in machine pixels, and four game controllers; the keyboard can play controller 0.
- **Blitter:** fills and copies rectangles alongside the CPU, with scaling, flipping, a mask colour and alpha blending.
- **Line list ("copper"):** changes any video register on any line. Split screens with parts that scroll on their own, re-pointed graphics, colour gradients, raster bars and reused sprites.
- **Sound:** 32 voices with the voice model of the synth in [AMOS Like Basic](https://github.com/MrSkutt/AmosLikeBasic). Each voice has:
  - two oscillators with the SID's combined waveforms, ring modulation and sync
  - a resonant filter with its own envelope, ADSR, two LFOs, vibrato and echo
  - optional sample playback from RAM in place of oscillator 1

  Beside them a YM2149, the Atari ST's chip, with the timer effects of ST music (SID voices, digidrums, sync buzzers) done by the chip itself. The voices are mixed to 48 kHz stereo, with a global reverb and delay that each voice can send to, and a ring buffer in RAM for the program's own streamed sound. A programmable timer clocked by the audio keeps music sample-exact.
- **System ROM** (in 68k assembler), with an API through `TRAP #1`:
  - text output with UTF-8
  - file access to a folder on the host
  - a loader for `.n68` programs, which have the same layout as an Atari TOS PRG, and a way to run one and come back
  - a music player
  - drawing and controls for apps: text, fills, frames and pictures on a canvas, buttons, boxes to tick, segments, sliders, fields, steppers and list rows, and whole forms laid out by the form designer, drawn and hit-tested by the ROM
- **Nova 68 Basic:** the language of AMOS Like Basic, compiled to 68k code. It has:
  - procedures and functions with recursion, texts with garbage collection, arrays, DATA, SELECT CASE and assembler inside Basic
  - drawing, screens in every mode with double buffering, sprites and bobs from PNG files, and pixel-exact collisions with sprite groups
  - tile layers with parallax, and levels from the map editor in AMOS Like Basic
  - the keyboard, game controllers and the mouse
  - sound effects, WAV samples, synth music written as notes, and tracker songs
  - files, and ON ERROR
  - apps in NovaOS's windows, laid out as forms with the form designer (`APP`)

  The debugger steps through the Basic lines.
- **Music:** the ROM's 68k player plays `.n68s` songs, and the host makes them as songs are loaded: from the tracker in AMOS Like Basic (and the editor's own tracker), and from MOD and XM files. Atari ST YM songs are played register by register on the YM2149; C64 SID tunes run their own player on a 6502 of their own, their three voices played on Nova's; Atari ST SNDH tunes run their own 68000 code on an ST of the host's (a second 68000, its YM2149 and the MFP's timers); MP3s are decoded by the host into the sound chip's stream. `nova68-convert` converts songs on the command line, and a comparison tool plays every bundled tracker song both here and in AMOS Like Basic, sample by sample: some match bit for bit and the rest differ by at most about −50 dB.

![Overdrive, a demo in five parts: 4096 stars in 3D, a plasma under all 256 sprites, a rotozoomer, a shaded icosahedron with a sine scroller, and a scroller rolled round a tube of rasters](docs/images/overdrive.gif)

![Neon Drive, a racing game: the road drawn line by line by the line list over hills and round curves, past palms, pyramids and signs scaled to their distance, through a checkpoint](docs/images/neondrive.gif)

*Recorded in the machine with Cmd+G; `tools/readme_gifs.cs` makes them again.*

## NovaOS

Started without a program, the machine runs NovaOS, a desktop of its own in 68040 assembler ([HD/system](HD/system)); hold Shift for the ROM's program list instead.

![NovaOS: Greenwood's source in the editor, the Basic examples listed in the terminal, the calculator, and the drive's window and the music player put away in the Dock](docs/images/novaos.png)

*`dotnet run tools/readme_gifs.cs novaos` makes it again, with the mouse and the keys.*

- **The desktop:** a menu bar with a clock, windows onto the drive's folders (as icons, or as a list with sizes and dates) that are dragged, sized, zoomed and scrolled and go back and forward, a Dock with favourites and the windows put away, and a Trash. Files and folders are made, renamed, duplicated, copied, moved, cut and pasted, chosen together and dragged; the right button opens a menu for what is under it.
- **A double-click** opens a folder, shows a picture (a PNG, unpacked by NovaOS's own inflate, or a `.n68i`), plays a song, opens a text in the editor, or starts a program. A Basic program or an assembler source is built first, and its errors are shown at their lines. When a program ends, NovaOS comes back with its windows as they were.
- **The Control Panel:** the desktop's colours and picture, the accent colour, the double-click's speed, the picture tube and the monitor round the picture, whether the Dock hides, and the screen's size: 640 × 360, 1280 × 720 or 640 × 480.

Its apps, each in windows of its own beside the others ([HD/system/apps](HD/system/apps)):

| App | Does |
| --- | --- |
| Editor | Texts, sources and Basic programs, a window for each, with Devpac's keys: Alt+A assembles, Alt+X runs, Alt+S saves, Alt+F finds as you type; choosing, cut, copy, paste and undo |
| Form designer | Lays out an app's window as a form (labels, buttons, boxes to tick, segments, sliders, fields, steppers and frames), saved as a `.form` with its controls' ids for assembler |
| Paint | Pictures and sprites in NovaOS's colours: a pencil, lines, rectangles, ovals and fill, zoomed up to 16 times, with undo; `.n68i` and PNG |
| Terminal | A shell as on Linux: `ls`, `cd`, `cp`, `mv`, `rm`, `grep`, `cat` and more, `*` and `?`, `>` into a file, Tab to complete and a history; a program's name runs it |
| Find | Files found by their names, or by the words in the texts, shown as they are found |
| Help | The manual, read in NovaOS, with its links |
| Tracker | Music in the tracker's songs (`.amostrk`, the editor's and AMOS Like Basic's): notes from the letters as a piano, heard as they are typed, effects, blocks, transposing, undo; played from the song, the pattern or the cursor; instruments with LFOs, echo, envelopes drawn with points and tables |
| Music player | A list of songs (MOD, XM, YM, SID, MP3, the tracker's and `.n68s`), what each file says about itself, a scope and a spectrum |
| Activity monitor | The CPU's share over the last 128 seconds, and each window's app with its share and memory |
| Calculator | Decimal numbers on the FPU, with a memory, typed or pressed |

An app is a program like any other, in assembler or in Basic (`APP "x.form"`): NovaOS calls it with what happens to its window, and the ROM draws its form and says what was pressed. The manual's [Apps](docs/manual/36-apps.md) chapter tells how, and [HD/examples/apps](HD/examples/apps) has three to start from.

## Download

Ready-built packages for macOS (Apple Silicon), Windows and Linux are on the [releases page](https://github.com/MrSkutt/Nova68/releases). They need nothing else installed. Unpack one and start:

- **macOS:** `Nova68.app`, the editor, which also runs the machine. The examples are under File → Open Example. The command-line tools are inside it: `Nova68.app/Contents/MacOS/nova68-asm` and `nova68-convert`.
- **Windows and Linux:** `app/Nova68` (`app\Nova68.exe`), the editor, and beside it `nova68-asm` and `nova68-convert`, the assembler and the song converter for the command line.

The packages are not signed. On macOS, remove the quarantine once after unpacking, giving the unpacked folder: `xattr -dr com.apple.quarantine ~/Downloads/Nova68-0.9.0-osx-arm64` (or type the command and drag the folder into the Terminal); keep the `HD` folder (the machine's drive, with NovaOS and the examples) beside the app. On Windows, choose *More info → Run anyway* the first time. On Linux the editor needs the usual desktop libraries (X11 or Wayland, fontconfig).

The web version is in the releases too, `Nova68-<version>-web.zip`: a folder to put on any web server, with nothing to run there. Sound needs HTTPS (or localhost); `SERVING.txt` in it shows how, with Caddy or nginx. Or run it in Docker on a server of your own: `docker compose up -d` with this repository's `compose.yaml` (the image `ghcr.io/mrskutt/nova68`), then `http://<the server>:8068`. Each visitor's drive is kept in their own browser. A folder of the server's own mounted at `/drive` (a line in `compose.yaml`) is NovaOS's **Server** folder for everyone: your music, programs, a whole HVSC, fetched as they are used. Read only, unless `NOVA68_DRIVE_WRITE` lets the page write there too (anyone, or those who give its password): files saved, folders made, moved and deleted on the server itself.

What is new in each version is in [CHANGELOG.md](CHANGELOG.md).

## Building it yourself

You need:

- the [.NET 11 SDK](https://dotnet.microsoft.com/)
- CMake and a C compiler, to build the Musashi CPU core
- nothing else: the machine has its own assembler. [rmac](https://rmac.is-slick.com/) builds the ROM by default when you change it, and [vasm](http://sun.hasenbraten.de/vasm/) works too.

Build and test:

```sh
dotnet build
dotnet test
```

Run an example:

```sh
dotnet run --project src/Nova68.Host -- HD/examples/asm/sprites/sprites.n68
```

Nova 68 in the browser (`src/Nova68.Web`, WebAssembly) needs the wasm-tools workload (`sudo dotnet workload install wasm-tools`); `tools/serve_web.sh` builds it and serves it at `http://localhost:8068`. It is not part of `Nova68.slnx`, so the rest builds without the workload.

In the machine's window, F12 resets (Shift+F12: a hard reset, as switched on), Cmd+F (Ctrl+F; also F11 or Alt+Enter) switches to full screen, Cmd+P (Ctrl+P) changes the scaling (pixel perfect, fit to the window, or stretched over all of it), Cmd+T (Ctrl+T) shows the picture as on a picture tube (scanlines, a curved glass and the phosphor's stripes, in AMOS Like Basic's looks), Cmd+B (Ctrl+B) puts it in a monitor, Cmd+S (Ctrl+S) saves a screenshot, Cmd+R (Ctrl+R) starts and stops a recording with sound (an MP4), Cmd+G (Ctrl+G) an animated GIF, F5 saves the machine's whole state and F9 goes back to it, and Cmd+Q (Ctrl+Q) quits. Esc goes to the program. A program dropped on the window starts at once. Without a program the machine starts NovaOS on its drive, `HD` (hold Shift for the ROM's program list, to choose from with the arrow keys).

## Examples

In assembler, in [HD/examples/asm](HD/examples/asm):

| Example | Shows |
| --- | --- |
| [hello](HD/examples/asm/hello/hello.s) | Text output through the ROM and counting frames |
| [synth](HD/examples/asm/synth/synth.s) | The sound chip driven directly: an acid bass and an arpeggio with echo |
| [music](HD/examples/asm/music/music.s) | Loading a converted tracker song and playing it with the ROM's player. Beside it "Neon Drive", an eighties synth song for the tracker (`neon_drive.amostrk`, made by `make_neon.py`, and its `.n68s`) |
| [sprites](HD/examples/asm/sprites/sprites.s) | Parallax tile layers, rotating and scaling sprites with alpha, and music |
| [copper](HD/examples/asm/copper/copper.s) | The line list: a sky gradient, raster bars and one tile layer split into two scrollers |
| [blitter](HD/examples/asm/blitter/blitter.s) | The blitter in RGB565 with double buffering: translucent rectangles and a scaled, masked ball |
| [input](HD/examples/asm/input/input.s) | Keyboard, typed text, the mouse with a sprite pointer, and four game controllers |
| [stream](HD/examples/asm/stream/stream.s) | Streaming sound: bytebeat at 8 kHz from a ring buffer filled in an interrupt |
| [effects](HD/examples/asm/effects/effects.s) | The sound chip's reverb and ping-pong delay on a synth arpeggio |
| [ym](HD/examples/asm/ym/ym.s) | The YM2149 as ST music used it: a lead with a SID voice, a buzzer bass made with the envelope, and a hi-hat of noise |
| [greenwood](HD/examples/asm/greenwood/greenwood.s) | A platform game in a forest drawn in many layers: a sky from the line list, mountains, pines and a far forest blitted into the bitmap at their own speeds, trees behind with shafts of light, the playfield, and ferns and leaves in front. Pip the gnome runs and jumps (higher the longer it is held), stomps beetles and bees, collects acorns and lights lanterns on the way to the elder's door, to its own tune: three levels from the morning through the dusk, where big mushrooms throw him high, to the night and its fireflies, each in its own light (the palette and the sky). All its graphics and levels are made by `make_assets.py` |
| [spectrum](HD/examples/asm/spectrum/spectrum.s) | Spectrum 512, the Atari ST trick: a 16-colour bitplane screen that shows over 13,000 colours, the CPU following the beam and giving every 32 pixels of every line their own 16 (Space: the same picture in 16 colours). The ray-traced picture is made by `make_picture.py` |
| [chunky](HD/examples/asm/chunky/chunky.s) | Copper chunky: no bitmap at all, the line list changes the backdrop every eight pixels along every line (COP_HPOS), a plasma of 40 × 45 cells in 24-bit colour |
| [planes](HD/examples/asm/planes/planes.s) | Bitplanes: mountains, hills and a forest, each in a plane of its own and scrolled at its own speed (VID_PLANESCROLL), over a sky from the line list. The planes are see-through: the line list works out all eight colours on every line, each overlap the planes' colours laid over the sky, so you see one plane through another as they scroll |
| [truecolour](HD/examples/asm/truecolour/truecolour.s) | 24-bit colour: a sunset in RGB888 with gradients no palette could hold, a picture twice the screen's width panned with VID_SCROLLX and VID_MODULO |
| [raster](HD/examples/asm/raster/raster.s) | Raster timing as on the Atari ST: routines change the background colour while they run, and the bands show how long each takes |
| [neondrive](HD/examples/asm/neondrive/neondrive.s) | A racing game in the spirit of the eighties' arcades, through a synthwave evening: the road drawn line by line by the line list, which points each line of the bitmap at a line of a road atlas (the road at one width), scrolls it to where the road is and sets its colours (the stripes, the grid lines, the haze far off). Hills hide what is behind them, curves bend the road and pull the car outwards; palms, lamps, signs and the traffic are sprites scaled to their distance, cut off by the line list where a hill hides their foot. Beat the clock from checkpoint to checkpoint, to "Neon Drive" from the tracker. All its graphics and the road are made by `make_assets.py` |
| [overdrive](HD/examples/asm/overdrive/overdrive.s) | Nova 68 at full speed, 60 frames a second: 4096 stars in 3D, a CPU plasma under all 256 sprites, a rotozoomer in calm colours, an FPU-turned, flat-shaded icosahedron over a copper sky with a sine scroller, and a raster tube with the scroller wrapped round it, to its own tune. Space or the left mouse button goes on to the next part |
| [demo](HD/examples/asm/demo/demo.s) | An oldskool Amiga-style demo in 320 × 240: a sine scroller with a rainbow through the font's red, raster bars, stars, a waving logo and a tracker tune |

In Nova 68 Basic, in [HD/examples/basic](HD/examples/basic):

| Example | Shows |
| --- | --- |
| [tour](HD/examples/basic/tour.bas) | A tour of the language: variables, loops, texts, procedures and recursion, arrays, DATA and SELECT CASE |
| [guess](HD/examples/basic/guess.bas) | A guessing game with INPUT and RND |
| [stars](HD/examples/basic/stars.bas) | Stars falling on the text screen to a tracker song |
| [graphics](HD/examples/basic/graphics.bas) | The drawing commands: a sky, a sunset, a house and a pond filled with FILL |
| [sprites](HD/examples/basic/sprites.bas) | Sprites from PNG files: a rocket flying a figure of eight and catching bouncing stars |
| [steer](HD/examples/basic/steer.bas) | Steering the rocket with KEYSTATE, a gamepad's JOYSTATE and JOYAXIS, and the mouse |
| [bounce](HD/examples/basic/bounce.bas) | Bouncing balls in 320 × 180 with DOUBLE BUFFER: everything redrawn each frame without flicker |
| [tiles](HD/examples/basic/tiles.bas) | Two tile layers with parallax, a level of 32 × 32 tiles, and TILE() for collisions |
| [level](HD/examples/basic/level.bas) | A level from AMOS Like Basic's map editor with MAP LOAD, and MAP OBJECTS turning marker tiles into stars |
| [bobs](HD/examples/basic/bobs.bas) | 24 bobs moving over a drawn picture, a ball made with GET IMAGE, and PASTE IMAGE stamps |
| [sounds](HD/examples/basic/sounds.bas) | PLAY's sound effects, a drum loop from a WAV file with SAM LOOP, and a tracker sound bank with TRACK SFX |
| [files](HD/examples/basic/files.bas) | A high score list kept in a file, with OPEN, PRINT #, INPUT #, EOF and ON ERROR |
| [collide](HD/examples/basic/collide.bas) | Pixel-exact collisions with a rotating rocket, and sprite groups for planets and stars |
| [synth](HD/examples/basic/synth.bas) | A song on four synth channels with PLAY LOOP: PWM lead, filter bass, arpeggio and drums |
| [blaster](HD/examples/basic/blaster/blaster.bas) | **Nova Blaster**, a whole shoot'em up: a cave with parallax, enemy waves, explosions, sound, music and a high score list |

Apps for NovaOS, in [HD/examples/apps](HD/examples/apps):

| Example | Shows |
| --- | --- |
| [controls](HD/examples/apps/controls/controls.s) | An app in assembler: its window a form (a button that counts, a box to tick, segments and a slider) that the ROM draws and says what was pressed in |
| [counter](HD/examples/apps/counter/counter.bas) | An app in Basic: `APP` makes its window its form, and a press on a control calls the PROC named after it |
| [greeter](HD/examples/apps/greeter/greeter.bas) | An app in Basic that is typed into: a field, a PROC after each change and at Return, and the other keys to `PROC Key` |

## Writing your own program

```asm
        include "nova68.i"

        text
start:  lea     hello,a0
        rom     ROM_PRINT               ; moveq #ROM_PRINT,d0 + trap #1
.wait:  rom     ROM_WAITVBL             ; stay here; Cmd+Q quits the machine
        bra.s   .wait

        data
hello:  dc.b    "Hello, world!",10,0
```

```sh
dotnet run --project src/Nova68.Host -- hello.s
```

The machine assembles `hello.s` to `hello.n68` and runs it. Or write and run code in the editor:

```sh
dotnet run --project src/Nova68.Editor
```

File → Export as App… makes an app of a program, to give away. It writes both assembler and Basic (File → New Basic Program, and the examples of both under File → Open Example). It has files in tabs, syntax colouring, search and replace, the assembler's errors marked in the code, a debugger (breakpoints, steps, registers, disassembly, memory, and a live view of the sprites and the palette), a profiler that shows the routines and lines the frame goes to, with the busy lines tinted in the code, a sprite editor (pixel by pixel, frames and animation, the program's own pictures, an export for assembler), a map editor for the `.amosmap` levels, a form designer for apps' windows, the tracker from AMOS Like Basic with a synth's front panel for its instruments (played by the ROM's own player, saved as the `.n68s` programs play), and a project folder as a tree, with a preview of pictures, Markdown, PDFs, sounds, programs and bytes, and the themes from AMOS Like Basic under View → Theme, with the Amiga's Topaz and the C64 font. F5 (or Cmd+R) saves, assembles and starts the machine in its own window; F7 (Cmd+B) only assembles. NovaOS's editor's keys work here too (Alt+A, Alt+X, Alt+S, Alt+F …), so the fingers are the same in both.

![The editor](docs/images/editor.png)

 The assembler also works on its own, with the same flags as rmac, and gives the same bytes as rmac:

```sh
dotnet run --project src/Nova68.Asm -- hello.s
rmac -p -m68040 -i sdk -o hello.n68 hello.s      # or rmac
```

The program's folder is mounted as a drive, so the program can read and write files next to it. [sdk/README.md](sdk/README.md) lists the include files and what keeps source code working in both rmac and vasm.

## Documentation

The manual describes everything: the machine and its registers with examples in assembler, the assembler, the system ROM and its API, the song format, and Nova 68 Basic. Read it as a book, [Nova 68 - Manual.pdf](docs/Nova%2068%20-%20Manual.pdf), or chapter by chapter in [docs/manual](docs/manual/README.md), or in NovaOS, whose Help app shows the copy on its drive (`HD/system/manual`). `python3 tools/build_manual.py` builds the PDF again from the chapters (it prints with Chrome) and copies them to the drive.

## Project layout

| Folder | Contents |
| --- | --- |
| `src/Nova68.Core` | The machine: CPU binding, bus, video, sound, timer and file interface. No window dependencies |
| `src/Nova68.Editor` | The editor in Avalonia; it also runs the machine (`Nova68 --machine prog.n68`) |
| `src/Nova68.Host` | The machine window, sound output and input through SDL3 |
| `src/Nova68.Web` | The machine in the browser: WebAssembly, a canvas, an AudioWorklet; published to GitHub Pages |
| `src/Nova68.Music` | Reads songs: AMOS Like Basic's tracker songs, MOD and XM (written as `.n68s`), YM and SID (played as register streams), MP3 and WAV |
| `src/Nova68.Assembler` | The 68k assembler (68000–68040 and FPU), compatible with rmac, vasm and Devpac |
| `src/Nova68.Basic` | The Basic compiler; its runtime library is `sdk/basic/runtime.s` |
| `src/Nova68.Asm` | The `nova68-asm` command-line tool |
| `src/Nova68.Convert` | The `nova68-convert` command-line tool |
| `native` | Musashi and a thin C layer, built with CMake as part of `dotnet build` |
| `rom` | The system ROM in 68k assembler, and the built `nova68.rom` |
| `sdk` | Include files for programs |
| `docs` | The manual: its chapters in `docs/manual`, and the PDF |
| `HD` | The machine's drive: NovaOS and its apps in `HD/system`, the example programs and apps in `HD/examples` (source and built) |
| `tests` | Unit tests for the CPU, ROM, video, sound, timer, player, converter, assembler, editor and Basic, and NovaOS and its apps, driven with the mouse and the keys |
| `tools` | `build_manual.py`, which builds the manual (`make_figures.py` and `make_cover.py` its pictures); `help/make_asm_help.py`, the editor's help for the instructions; `form.py`, which shows a form; the icon; `make_app.sh` for the macOS app; `serve_web.sh`, which serves the web version; `readme_gifs.cs`; and `AlbCompare`, which checks the sound against AMOS Like Basic |
| `docker` | The Caddyfile for the Docker image; `Dockerfile` and `compose.yaml` are at the top |

## Status

Done: the CPU, the system ROM with program loading, files, drawing and forms, graphics (bitmap, tile layers, sprites, line list, blitter), the sound chip with reverb, delay and streaming, the timer, songs of every kind, keyboard, mouse and game controller input, the assembler, the editor with its debugger, Nova 68 Basic, NovaOS with its apps, and the machine in the browser.

Still to come in Basic: sprite effects (SPRITE EFFECT).

## Licence

MIT, see [LICENSE](LICENSE). Musashi (MIT), SoftFloat and the font8x8 font (public domain) keep their own terms, see [THIRD_PARTY.md](THIRD_PARTY.md).
