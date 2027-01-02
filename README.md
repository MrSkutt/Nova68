# Nova 68

**A complete environment for making retro games and demos: a home computer that never existed, with a real 68040, and everything to write, draw, compose, debug and share what runs on it, in one place.**

Nova 68 is built the way the Atari ST and the Amiga were: a Motorola 68000-family CPU, memory-mapped chips for graphics and sound, a small system ROM, and nothing between you and the hardware. It is built without their limits and hassle: a 68040 with an FPU at 100 MHz, 128 MB of flat RAM, up to 1280 × 720, 256 hardware sprites with no limit on a line, a copper, a blitter, and a 32-voice synth with a YM2149 beside it. Everything is documented and predictable. Write a line of 68k assembler or of Basic, press F5, and see and hear it at once.

![Greenwood, a platform game in assembler: Pip the gnome runs through a forest of many layers, gathering acorns and jumping beetles and pits](docs/images/greenwood.gif)

**[Try it in your browser](https://mrskutt.github.io/Nova68/)**: the machine with all the examples, on NovaOS, its own desktop; what you change on its drive is kept in your browser. Straight to [the platform game Greenwood](https://mrskutt.github.io/Nova68/?run=examples/asm/greenwood/greenwood.n68), [the racing game Neon Drive](https://mrskutt.github.io/Nova68/?run=examples/asm/neondrive/neondrive.n68), [the racing game Grand Slide](https://mrskutt.github.io/Nova68/?run=examples/asm/grandslide/grandslide.n68), [the horror game Dark Corners](https://mrskutt.github.io/Nova68/?run=examples/asm/darkcorners/darkcorners.n68), [the shoot 'em up Updraft](https://mrskutt.github.io/Nova68/?run=examples/asm/updraft/updraft.n68), [the isometric game Wick](https://mrskutt.github.io/Nova68/?run=examples/asm/wick/wick.n68), [the small village Little Hours](https://mrskutt.github.io/Nova68/?run=examples/asm/littlehours/littlehours.n68), [the demo Overdrive](https://mrskutt.github.io/Nova68/?run=examples/asm/overdrive/overdrive.n68), [the demo Echo Valley](https://mrskutt.github.io/Nova68/?run=examples/asm/echovalley/echovalley.n68) or [the game Nova Blaster](https://mrskutt.github.io/Nova68/?run=examples/basic/blaster/blaster.n68).

## Everything a game or a demo needs

No toolchain to put together, no emulator to set up, no converters between them: every tool here is made for this machine and saves what its programs load.

- **Write** in 68k assembler, compatible with rmac, vasm and Devpac (the built-in assembler gives rmac's bytes), or in **Nova 68 Basic**, the language of AMOS Like Basic compiled to 68k code, with assembler inside it. The editor checks the code as you type, completes the instructions, registers, ROM calls and your own labels, shows an outline, goes to a definition and lines the columns up. *File → New Basic Game* or *New Assembler Game* makes a whole game that runs as it is, to make your own of.
- **Draw** sprites, bobs and tiles in the sprite editor, with Deluxe Paint's tools (polygons, curves, brushes, spray, text, mirroring, a grid, a spare page), frames and animation, a palette of the picture's own and colour cycling; it opens the Atari ST's and the Amiga's pictures (DEGAS, NEOchrome, Spectrum 512, IFF), and GIF, TIFF and JPEG. Levels in the map editor, bitmap fonts in the font editor, and apps' windows in the form designer.
- **Compose** in the tracker from AMOS Like Basic: up to 32 channels, a synth's front panel for each instrument, a library of 72 sounds, a TB-303 with slides and accents that makes up its own lines, thirty drum patterns ready for the 808 and the 909, the song as clips with a piano roll and the curves of its filter and volume under them, ProTracker and FastTracker 2 modules opened, and a MIDI keyboard to play it with, chords and all, its knobs linked to the synth's. Make a game's sounds in the sound effect workshop: a press makes a coin, a laser, an explosion or a jump, and Mutate changes it until it is right. What you hear is what the program plays, because the tools play it with the ROM's own player.
- **Debug** with a debugger that steps through assembler and Basic lines, and back: *Step Back* undoes the last instruction, and holding F8 rewinds the whole machine. Breakpoints can stop only when a condition holds, and *Stop When* stops the moment a register or a place in memory changes, tested in the CPU core at full speed. Memory can be followed as pointers, and the sprites and the palette are shown live. A profiler shows where the frame goes, line by line. Tests written beside the routines run each time you save, and the lines no test reached are faded.
- **Share** a program as a link that builds and runs it in the browser (*File → Share as a Link*), export it as an app of its own for someone without Nova 68, or record it as an animated GIF or a video with one key.
- **Play together:** two Nova 68s, or up to sixteen, are linked by a name they share, in windows on one computer or over the internet through a server of your own. Grand Slide races four, Three Moons has three fight, Trails and Eclipse are for two, and Trails shows how it is done in Basic.

And the machine has its own desktop, **NovaOS**, in 68040 assembler. Its editor, Paint, tracker, sound effects, fonts and map editor are apps on it, so a game can be written, drawn, scored and run without leaving the 68040; and it has an office of its own, from a word processor to page layout, that prints on the machine's four printers, one of them in colour.

![Overdrive, a demo in five parts: 4096 stars in 3D, a plasma under all 256 sprites, a rotozoomer, a shaded icosahedron with a sine scroller, and a scroller rolled round a tube of rasters](docs/images/overdrive.gif)

![Echo Valley, a demo led by its music: a flight along a river at dusk, a cave with gates shaped by the sound, a city at night whose windows the notes light, and drops of metal melting together over the sea at sunset](docs/images/echovalley.gif)

![Silver Box, a desk at night where a silver box plays by itself: a round lamp sleeps in the moonlight, wakes as the filter opens, and sings with it](docs/images/silverbox.gif)

![Acid Box, an old-school demo to the same song: a distorted logo and scroller, raster bars, balls that leap at the steps of the bass line, shapes of balls and a twisting pillar](docs/images/acidbox.gif)

![Dots, as many as a frame has room for, all of them new sixty times a second: two shapes of 171,392 whose light adds up, one of 300,304, and a planet of 58,964 with a place in space each, in colours that change down the screen](docs/images/dots.png)

## The machine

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

![Wick, an isometric game: a living candle walks a dark keep and lights its braziers, whose light spreads over the stones; rides a raft over a flooded kitchen; lights a library full of books; and stands in a storm on the top of the tower](docs/images/wick.gif)

![Neon Drive, a racing game: the road drawn line by line by the line list over hills and round curves, past palms, pyramids and signs scaled to their distance, through a checkpoint](docs/images/neondrive.gif)

![Grand Slide, a racing game seen from above: four cars off the line at the docks, sliding round a corner past a patch of oil, then up a big ramp and over the water to the road beyond](docs/images/grandslide.gif)

*Grand Slide* is for one, for two on a split screen, or for up to four over the internet, each on a machine of their own: *Online* on its title.

![Three Moons, a fighting game: White, Red and Blue in green belts kick, punch and fall on a deck by the sea under three moons; then a bonus round, where White knocks small moons out of the air](docs/images/threemoons.gif)

![Skylark, a flying game: a red and cream biplane over islands of fields and firs comes in over a village, throws down the post, and the postcard is read](docs/images/skylark.gif)

![Updraft, a shoot 'em up: a ship flies right through a mountain, shooting drones, until the tunnel bends and right becomes up; then the same in the deep ice](docs/images/updraft.gif)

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
| Editor | Texts, sources and Basic programs, a window for each, with Devpac's keys: Alt+A assembles, Alt+X runs, Alt+S saves, Alt+F finds as you type, Alt+L lines the columns up; choosing, cut, copy, paste and undo |
| Paint | Pictures and sprites: the tools of Deluxe Paint (polygons, curves, text, mirroring, a grid, brushes), zoom, frames and animation, a palette of the picture's own and colour cycling; `.n68i`, PNG and sprite sheets, the Atari ST's and the Amiga's pictures, GIF, TIFF and JPEG |
| Map Editor | Levels drawn with a tileset's tiles: lines, boxes and fills of tiles, undo; the `.amosmap` that Basic's `MAP LOAD` reads |
| Solid | Objects in three dimensions, made in four views: ready shapes, letters, spun profiles and outlines with depth, moved, sized and turned with the mouse or by numbers, whole or a face or a corner at a time, and faces pulled out; three lamps, and pictures of it in full colour with shadows, a floor and mirrors; a program that shows it, in Basic or assembler; Nova's own `.n68m`, and opens the `.3D2` of the Atari ST's CAD-3D 2.0 |
| Draft | Drawings to scale, in millimetres: lines, rectangles, circles, arcs, texts and measures of lengths, radii and angles, to the grid and to the points of what is drawn, or typed as numbers; lines trimmed where others cross them, made longer or drawn beside each other; flow charts, with arrows that stay on their boxes when those are moved, and texts in the middle of them; layers, hatching, groups, rounded corners, a box of 129 ready parts (furniture, doors, screws, signs for circuits and flow charts) and of one's own, printed in true size on as many sheets as it takes, and put in a letter, a page or a talk as lines (Write, Folio, Show); opens and saves DXF, as other CAD programs do |
| Fonts | A program's own bitmap font, a letter at a time: 8 × 8 for the console, or proportional, up to 16 × 32; the `.n68f` that Basic's `FONT LOAD` and the ROM draw with. A Calamus font of the Atari ST's (`.cfn`) opens as one, at the height wanted |
| Tracker | Music in the tracker's songs (`.amostrk`, the editor's and AMOS Like Basic's), MOD and XM too: notes from the letters as a piano, heard as they are typed, effects, blocks, transposing, undo; played from the song, the pattern or the cursor |
| Sound Effects | A game's sounds made with a press on their kind (coin, laser, explosion, jump …), mutated, shaped with sliders and their curve drawn; banks a Basic program plays with `TRACK SFX`, and instruments for the tracker |
| Curves | Tables of numbers for a program, made by eye: X, Y and Z, across, down and how large (waves, a bounce, soft starts and stops, a second wave on top, or drawn by hand), in one diagram, a ball that moves as they take it, and out as `dc.w` lines, `DATA` or a file for `incbin` |
| Form designer | Lays out an app's window as a form (labels, buttons, boxes to tick, segments, sliders, fields, steppers and frames), saved as a `.form` with its controls' ids for assembler |
| Write | A word processor: a page as 1st Word had it, printed as the screen shows it, or in fonts of 8 to 72 points; letters bold, italic and underlined, drawings and pictures among them, a header and a footer, find and replace, English and Swedish spelling, undo |
| Calc | A spreadsheet: numbers, texts and formulas (`SUM`, `IF`, `ROUND` …) worked out at each change, number formats, colours, sorting, find and replace, rows frozen, a chart of the cells chosen; CSV in and out |
| Cards | A card file: cards with up to 8 fields, notes and a picture among them, found as you type and sorted as Swedish sorts; printed as a list, as labels, whole, or as a letter to each card |
| Base | A database: tables with fields and rows typed in a grid, and questions asked as in SQL (`select Name from People where Born > 1960 order by Name`); `db.s` is the database itself, for any app to include |
| Show | Slides: a title, points and a picture on each, five themes, in outline fonts at any size; F5 shows them on the whole screen, pictures in sixteen million colours |
| Folio | Page layout as on the Atari ST: frames of text and pictures on a page, outline fonts from 4 to 200 points, a size and a font for each letter, columns, text flowing from frame to frame and round pictures, frames turned, a line along an arc; a Calamus document (`.cdk`) opens whole, and its fonts (`.cfn`) are used |
| Terminal | A shell as on Linux: `ls`, `cd`, `cp`, `mv`, `rm`, `grep`, `cat` and more, `*` and `?`, `>` into a file, Tab to complete and a history; a program's name runs it |
| Music player | A list of songs (MOD, XM, YM, SID, SNDH, MP3, the tracker's and `.n68s`), what each file says about itself, a scope and a spectrum |
| Mixer | The sound chip's mixer as a mixing desk: faders, mute and solo, and meters |
| Controllers | Tries your game controllers: the buttons light up on a picture of one as they are held, the sticks and triggers move, and what works is ticked off |
| Printer | A printout watched and heard as it is printed, line by line, kept as a PDF: on the Nova DMP-68 (9 pins), the LQ-68 (24 pins, letter quality) or the SLP-68 (a laser printer, sheet on sheet in its tray). Print in an app asks first: the printer, the pages, the copies |
| Archives | What is in an archive (zip, lha, lzx, 7z, rar, tar …, and the Amiga's and the Atari ST's disks), unpacked, and files packed into a zip |
| Browser, Term, IRC, Text TV | Web pages as their text and pictures, Gemini and Gopher pages, FTP and SFTP folders; a VT100 and ANSI terminal over telnet, TLS or SSH, for BBSes; chat on IRC; SVT Text, Sweden's teletext, page by page as it is now, fetched and drawn by an app in assembler |
| Find, Help, Keyboard Shortcuts | Files found by their names or by the words in them; the manual, read in NovaOS; what the keys do in every app, looked up by typing, and printed |
| Snapshot | Pictures of the screen, of a window or of a part of it, at once or after some seconds: saved as PNG, copied, or opened in Paint |
| To Do, Calendar, Calculator, Activity monitor | A task list kept as Markdown; a month in weeks with its events; decimal numbers on the FPU, and for who writes programs hex, decimal and binary at once with AND, OR and shifts; the CPU's share and each app's memory |
| Games | Deep Field, Stardust, Pulsar, Comet Trail, Constellations and Eclipse (suns and moons turned on a board, against the computer, for two, or for two over the internet), each an app in assembler with its source beside it |

![Folio in NovaOS: a page with a headline, a text in two columns whose first letter is large, a picture of Greenwood, a line of text along an arch and a frame turned](docs/images/folio.png)

*Folio, the office's page layout, at 1280 × 720: `dotnet run tools/readme_gifs.cs folio` lays the page out again, with the mouse and the keys.*

An app is a program like any other, in assembler or in Basic (`APP "x.form"`): NovaOS calls it with what happens to its window, and the ROM draws its form and says what was pressed. The manual's [Apps](docs/manual/36-apps.md) chapter tells how, and [HD/examples/apps](HD/examples/apps) has eight to start from.

## Download

Ready-built packages for macOS (Apple Silicon), Windows and Linux are on the [releases page](https://github.com/MrSkutt/Nova68/releases). They need nothing else installed. Unpack one and start:

- **macOS:** `Nova68.app`, the editor, which also runs the machine. The examples are under File → Open Example. The command-line tools are inside it: `Nova68.app/Contents/MacOS/nova68-asm` and `nova68-convert`.
- **Windows and Linux:** `app/Nova68` (`app\Nova68.exe`), the editor, and beside it `nova68-asm` and `nova68-convert`, the assembler and the song converter for the command line.

The packages are not signed. On macOS, remove the quarantine once after unpacking, giving the unpacked folder: `xattr -dr com.apple.quarantine ~/Downloads/Nova68-0.18.0-osx-arm64` (or type the command and drag the folder into the Terminal); keep the `HD` folder (the machine's drive, with NovaOS and the examples) beside the app. On Windows, choose *More info → Run anyway* the first time. On Linux the editor needs the usual desktop libraries (X11 or Wayland, fontconfig).

The web version is in the releases too, `Nova68-<version>-web.zip`: a folder to put on any web server, with nothing to run there. Sound needs HTTPS (or localhost); `SERVING.txt` in it shows how, with Caddy or nginx. Or run it in Docker on a server of your own: `docker compose up -d` with this repository's `compose.yaml` (the image `ghcr.io/mrskutt/nova68`), then `http://<the server>:8068`. Each visitor's drive is kept in their own browser. A folder of the server's own mounted at `/drive` (a line in `compose.yaml`) is NovaOS's **Server** folder for everyone: your music, programs, a whole HVSC, fetched as they are used. Read only, unless `NOVA68_DRIVE_WRITE` lets the page write there too (anyone, or those who give its password): files saved, folders made, moved and deleted on the server itself. The server is also where Nova 68s meet over the internet, those in browsers and those on desktops: a program opens `link://<the server>/<a name>` and is linked to the others that give the same name (Grand Slide's *Online*, for up to four; [the manual](docs/manual/26-system.md#the-link-cable)).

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

In the machine's window, F12 resets (Shift+F12: a hard reset, as switched on), Cmd+F (Ctrl+F; also F11 or Alt+Enter) switches to full screen, Cmd+P (Ctrl+P) changes the scaling (pixel perfect, fit to the window, or stretched over all of it), Cmd+T (Ctrl+T) shows the picture as on a picture tube (scanlines, a curved glass and the phosphor's stripes, in AMOS Like Basic's looks), Cmd+B (Ctrl+B) puts it in a monitor, Cmd+S (Ctrl+S) saves a screenshot, Cmd+R (Ctrl+R) starts and stops a recording with sound (an MP4), Cmd+G (Ctrl+G) an animated GIF, F5 saves the machine's whole state and F9 goes back to it, Shift+F5 records the input and Shift+F9 plays it again exactly as it went, and Cmd+Q (Ctrl+Q) quits. While NovaOS runs, its apps have the keys with Cmd (Cmd+S saves, Cmd+P prints) and the window's own need Alt too: Alt+Cmd+S for a screenshot. Esc goes to the program. A program dropped on the window starts at once. Without a program the machine starts NovaOS on its drive, `HD` (hold Shift for the ROM's program list, to choose from with the arrow keys).

## Examples

In assembler, in [HD/examples/asm](HD/examples/asm):

| Example | Shows |
| --- | --- |
| [hello](HD/examples/asm/hello/hello.s) | Text output through the ROM and counting frames |
| [testing](HD/examples/asm/testing/testing.s) | Routines with their tests beside them as comments: registers, text in memory, flags and cycles looked for. Saving runs the 16 tests, and the branch no test reaches is faded |
| [synth](HD/examples/asm/synth/synth.s) | The sound chip driven directly: an acid bass and an arpeggio with echo |
| [music](HD/examples/asm/music/music.s) | Loading a converted tracker song and playing it with the ROM's player. Beside it "Neon Drive", an eighties synth song for the tracker (`neon_drive.amostrk`, made by `make_neon.py`, and its `.n68s`), and "Silver Box", a song for two TB-303s (`silver_box.amostrk`, by `make_silver_box.py`) |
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
| [printer](HD/examples/asm/printer/printer.s) | A page sent to the machine's dot matrix printer: bold, italic, wide and condensed text, a table and a curve as graphics, printed as a PDF on green-bar paper |
| [neondrive](HD/examples/asm/neondrive/neondrive.s) | A racing game in the spirit of the eighties' arcades, through a synthwave evening: the road drawn line by line by the line list, which points each line of the bitmap at a line of a road atlas (the road at one width), scrolls it to where the road is and sets its colours (the stripes, the grid lines, the haze far off). Hills hide what is behind them, curves bend the road and pull the car outwards; palms, lamps, signs and the traffic are sprites scaled to their distance, cut off by the line list where a hill hides their foot. Beat the clock from checkpoint to checkpoint, to "Neon Drive" from the tracker. All its graphics and the road are made by `make_assets.py` |
| [grandslide](HD/examples/asm/grandslide/grandslide.s) | A racing game seen from above: four cars, three laps, on eight tracks several screens wide and high (the docks, a pine forest, a red desert, a figure eight that crosses itself on a bridge, a canyon with a tunnel, a gravel rally through fields, a snowy forest with ice on the road, a meadow with a river jumped four times), with jumps on each, and a big jump over water or a chasm on four of them (too slow or not straight and the car falls in, to come back before it). The ground is a tile layer scrolled with your car; the cars are sprites the video chip turns to the way they face, a shadow under each, their speed kept along and across that way so they slide out of the corners (and smoke), slower on grass and sand, sliding more on gravel and snow and more still on ice, spun round on oil and slowed in puddles, less held in the rain (falling over the screen, the road darker), bouncing off the walls and each other (in the FPU); the trees' crowns, a bridge, a tunnel's roof and the raised road are in the tile layer over them (the cars up on the raised road drawn over it and meeting its own walls, a car off a jump bigger in the air, its shadow further off). The computer's three drive round the track's way at the speed each corner allows, a little faster behind you. A minimap, the start's lights, laps, places, best laps and the results, points for a place spent in a garage between races on tyres, an engine and a gearbox (the computer's cars spend theirs too), a season of eight races with its standings and champion kept in `grandslide.sav`, each track's record lap and race kept in `grandslide.rec` and the record lap driven again beside you as a see-through ghost, to a tune of its own (`grandslide.amostrk`); a secret operator's menu as an arcade machine's (← → ← → ↑ ↑ ↓ on the title: the laps, your top speed and the rivals', their skill, how much they catch up, the grip, the jumps' length, bumps, the weather, oil, the tune, the cars' size, a sound test, clearing the records and the season) kept in `grandslide.cfg`; two players on a screen split in two by the line list (each half its own camera, the cars moved at the bar); its tracks are drawn by `make_assets.py` from a curve through a few points |
| [darkcorners](HD/examples/asm/darkcorners/darkcorners.s) | A horror game seen from above, and a shell to build one on: thirty years after the sky burned you wake in a cell in a bunker under a mountain, where something was dug up that should have been left there. Logs lie about and tell what happened, and who you are; what they dug up is there too, in the mine, and its heart still beats. The walls rise round you in 3D as the room turns round you (each wall's sides facing you drawn from the farthest to the nearest, its top its foot moved out from the screen's middle), and all is dark but where your torch shines and round the tanks and the consoles, which shine of themselves. 256 rays from you through the map give the walls' shadows, so what is round a corner stays black, the light is worked out on a grid of 4 × 4 cells and dithered soft between their corners, and the darkness is one addition for four pixels: the palette is 64 colours four times, each darker. The creatures move only in the dark, hunting you down the way round the walls, and stand still in your beam; your heart beats faster as they near. The three floors with stairs between them are each kept as you left them, their doors, their dead and their blood. On the deepest lives one that is blind: the light does not hold it, but it comes to what it hears, a step, a door or a shot, and does not notice you creep; a bottle thrown sends it where that smashes. Take the ship's splinter and it comes after you wherever you are, up the stairs and through shut doors, once it has knocked; how it ends is yours to choose. A tank shot to pieces goes dark and draws them there to drink, but what slept in it wakes. In a locker or under a bunk the creatures do not find you, unless one was near enough to see you hide. Every creature's steps are heard from the side it is on. Doors open as you walk into them and shut again with E, holding the creatures out. A gun shoots the way the torch points, two shots a creature, its flash lighting the room a moment; bullets are few, the torch's battery runs down, and boxes of the one and new ones of the other lie about. One fuse is somewhere, for one floor's lamps: in their light all the creatures stand still, until the power fails for a moment. A map in your hand draws itself from what you have seen, the torch on the paper while you look. A radio hisses, and now and then a voice from outside comes through it (the machine's speech, filtered as through a small speaker), which the listener hears too: turn it off when it is near. A creature that has lost your way scratches at the shut door you are behind. The fastest way out is kept, and shown on the title. Find the director's card and the hatch on level 3. A controller plays it twin-stick (the left stick walks any way, the right aims the torch). A secret operator's menu (← → ← → ↑ ↑ ↓ on the title) sets the creatures' speed, the shots, the bullets, the lives, the battery, the darkness and more, kept in `darkcorners.cfg`. The floor is drawn once and copied by the blitter while the CPU works out the light, you and the creatures are sprites as see-through as the light where they are; each floor is an ASCII map in the source, to change and build |
| [skylark](HD/examples/asm/skylark/skylark.s) | A calm flying game over islands: the post for nine villages, thrown down from a biplane with a parachute on the bag (a ring on the ground shows where it would land), and 36 postcards to read, which together tell what goes on there; write your own in `my postcards.txt`. A day takes twelve minutes, with sun, moon, stars and lit windows, and clouds, rain and mist come and go. Or twelve rings against the clock. Nothing is ever hit. The biplane and the jet are objects from Solid, read from their files, so that one changed there is flown, and a part named Propeller turns. The land is drawn by the CPU from the furthest tile to the nearest, 60 times a second at 640 × 360; how far one sees follows the time there is left in the frame, and the haze hides where it ends. The sky and the sea are not drawn at all: the line list gives them a colour on every line |
| [switchback](HD/examples/asm/switchback/switchback.s) | A race on a road up a mountain and down again, seen from above and behind, in three dimensions: the road climbs, falls and crosses crests, a car slows up the hills and runs away down them, and flies where the road drops away under it. Three laps against five others from the back of the grid, with a count, places, lap times, the best lap and the best race kept, and a little map of the road in the corner with a dot for every car. The others drive the road at the speed each bend allows, go round a car in their way, lift behind one they cannot pass, and wait a little for one far behind. An engine with gears, tyres, wind and the nearest other car in the sound chip. The land is 64 × 64 tiles of two flat triangles each, filled by the CPU from the furthest to the nearest, and the road is painted over it. The cars are pictures of an object from Solid (`car.n68m`: open it there and change it), made at the start by `solid.i` as it is seen from 128 sides, each car's in its own paint, and put on the page by the blitter as large as they are near; the words and the map are the blitter's too, the words written where they are not seen, a few a frame. 60 pictures a second at 320 × 180. Arrows or a controller steer, Up (or Z, A, the right trigger) is the gas, Down (or X, B) the brake |
| [threemoons](HD/examples/asm/threemoons/threemoons.s) | A fighting game for three at a time, on a deck by the sea under three moons: White, Red and Blue against each other, one or two of them played and the rest by themselves. Sixteen moves on a stick and two buttons (a kick with a direction is a high one, a flying one, a sweep, one behind or one to both sides), parries and somersaults; a blow gives a point or two, six win the round, and who comes last is out. After every second round a bonus round (`bonus.i`): moons to knock out of the air, each height with its own blow, or fireworks to sweep out over the sea before their fuses burn down. A round won gives the next belt, from white to black and its dans, coloured in the fighter's own pictures a part a frame, and the eight best are kept with their names (`scores.i`, `threemoons.hi`; 4 on the title). The fighters are drawn from a skeleton by a script, a material and a shade a pixel, made into each one's colours when it starts; the blitter draws the place anew every frame at 640 × 360 in RGB565, the sea line by line, with blended shadows and reflections. Two songs for the ROM's player. Arrows, Z kicks, X punches; player 2 W A S D, F and G; or controllers; M turns the music off. Online (3 on the title) up to three meet in a room, each on a machine of their own, in windows on one computer or over the internet through a server, and the computer takes the fighters nobody has; only what each holds down is sent, and every machine works out the same fight (`online.i`). A secret operator's menu (← → ← → ↑ ↑ ↓ on the title) sets the points, the time, the computer's skill, the speed, the jumps, how far a blow throws and more, kept in `threemoons.cfg` |
| [updraft](HD/examples/asm/updraft/updraft.s) | A shoot 'em up in a mountain, where the tunnel bends and right becomes up. You fly right through the rock until the tunnel turns, and then you fly and shoot straight up a shaft, to a boss in the cave at its top; the second level, the deep ice, goes every way: left, down, aslant, right, round in a circle and down across the tunnel you came through; the third, the circuits, is a circuit board with lights running along its traces, square corridors and chips standing in them, and its boss, a processor, comes from the side. The camera follows a path worked out beforehand, a place and a way forwards for each frame, and the ship, its shots and the enemies are kept by where they are along it and across it, so they all turn with it: the code knows no right or up, and a level is only another path. The arrows are always the screen's. Drones in swinging lines, hunters that go for you (from behind too) and cannons on the rock; a boss's core is shut while either of its guns is left. The last drone of some lines is gold and leaves a capsule when it is shot down: wide shots, rapid fire or a shield that takes one blow. The rock is a tile layer whose pixels stop you, the mountain far behind another at half the speed, and each level has a song that knows when its big turn comes. A secret operator's menu (← → ← → ↑ ↑ ↓ on the title) sets the ships, the powers, the enemies, the bosses, where a game starts and more, kept in `updraft.cfg`. Its graphics, paths and songs are made by `make_assets.py` and `make_song.py` |
| [wick](HD/examples/asm/wick/wick.s) | An isometric game in the spirit of the mid-eighties' castle mazes, in which you are the light: Wick, a small stub of a candle, in a keep gone dark, whose braziers are to be lit again. Everything on the screen is lit as it is drawn, for every 2 × 2 pixels, in 640 × 360 and RGB565: a room's pieces are not pictures but, for each pixel, its colour, its depth, which way it faces and which small cube of the room it is in, so they go together by their depth without sorting, and your flame's light falls on each stone as it should, with shadows of all that stands in its way (a ray to each cube there is something to see in, 60 times a second; the light itself is looked up in 11 MB of it, worked out while a match is struck). The darkness is a tile layer over the picture, and its palette the braziers' flicker. Your flame is your life, and how far you see: water drips on it, draughts tear at it unless something gives you shelter, shades creep up behind your back and shun your eyes, and bats want the strongest light there is. Three floors, each with a danger of its own: a hall and a chapel; a kitchen, a bath house and a cistern under water, that has the flames in it and rises and falls by 34 colours a frame; a library and an attic with a bell; a frozen floor, where he slides on the ice, a pushed crate goes on till something stops it, and a gust drives him before it; and then the top of the tower. When all of a floor's braziers burn, the waltz goes over into major and a gate opens. The floors are a list in the source, so another is only its rooms. A secret operator's menu (← → ← → ↑ ↑ ↓ on the title) sets how hard it is, each danger by itself, how dark the night is and where a game starts, kept in `wick.cfg`. The pieces are modelled as solids and seen by rays in `make_graphics.cs`, and `make_song.py` writes the waltz |
| [littlehours](HD/examples/asm/littlehours/littlehours.s) | Little Hours, a small village that lives by the clock and the year: by the computer's, and by its date. There is nothing to win, one looks in now and then. The sun goes up and down over it when it does so at 59 degrees north, the moon is the moon there is tonight, and rain, snow and clouds come and go. In March the snow melts in patches, in May the apple trees flower, there is a maypole and the nights are light, the rye turns golden and is cut, the leaves turn and fall, and one day in December there is snow again. Twelve people live there, with a dog, a cat, a fox, two cows and a duck: the baker lights her oven at twenty to four, children skate when the sun goes down, or swim, the clockmaker meets the teacher by the tree quite by accident, five trains come a day, the church strikes the hours (two seconds late), and there is a light in a house when somebody is in there and awake. Point at somebody, or at a house, to be told about it. All of it is written in text files: who they are in `village.txt`, and their days in `winter.txt`, `spring.txt`, `summer.txt` and `autumn.txt`, to change as you like. F lets time fly (a day in half a minute), 1 to 9 are hours of the day, S is the next season, Space is now again; the games' secret code (← → ← → ↑ ↑ ↓) opens the clockmaker's drawer, where the date, the time, how fast it goes and the weather are set. The village is not a picture but what one is made of, seen by rays in `make_village.cs`: for each of the 230,400 pixels its colour, how much of the sky it sees, how much of the sun at sixteen times of the day, and which two lamps light it most, so that three look-ups and two additions are all the light on it, long shadows, moonlight, lit windows and what is mirrored in the pond too. Its 1024 colours are mixed by the date from three days of the season, and that alone melts the snow and turns the leaves. There is a screen saver and a living desktop for the Mac, too, the same village lit by the graphics card: [mac/littlehours](mac/littlehours) |
| [echovalley](HD/examples/asm/echovalley/echovalley.s) | Four scenes in time with a tune, 60 frames a second in 320 × 180: a flight along a river between mountains, from dusk to night, drawn from a height map and a colour map and no polygons, as the helicopter games of the early nineties did; a cave, the same way of drawing rolled up, with gates of light whose holes slowly take the shape of the sound's wave; a city at night, 160 rays through a grid of blocks and their windows mirrored in the wet street, where each note lights one group of windows of sixteen; and six drops of metal that melt together over the sea as the sun goes down, with the end's texts in the water. The music leads it (`ROM_MUSICSYNC`): the kick sends waves through the ground, the arpeggio lights the villages, the gates and the windows, a bell makes a drop swell, and markers in the song (`Sxx`) change the scenes. Its landscape, facades, colours and song are made by scripts in `tools/assets/examples/asm/echovalley`. Space or a mouse button goes on to the next part |
| [christmas](HD/examples/asm/christmas/christmas.s) | Season's greetings to your friends: a red cottage in the snow in 24-bit colour, lights that go by the music, smoke from the chimney and a sleigh past the moon, and the greetings written by the snow itself. They are a text file, a line each: change `greetings.txt`, or write a `my-greetings.txt` beside it, which is taken instead. 5000 flakes fall, each a pixel that puts back what was under it; for a greeting flakes are called out of them, one for each two pixels of its letters, come in spirals to their places, stay a while and are blown away. Four old tunes that belong to everyone. Cmd+R records it as a film to send, and `dotnet run tools/record.cs` does so without a window. Space goes on to the next greeting |
| [overdrive](HD/examples/asm/overdrive/overdrive.s) | Nova 68 at full speed, 60 frames a second: 4096 stars in 3D, a CPU plasma under all 256 sprites, a rotozoomer in calm colours, an FPU-turned, flat-shaded icosahedron over a copper sky with a sine scroller, and a raster tube with the scroller wrapped round it, to its own tune. Space or the left mouse button goes on to the next part |
| [silverbox](HD/examples/asm/silverbox/silverbox.s) | Silver Box, the demo to the song of that name for two TB-303s: a desk at night, where a silver box plays by itself, and the light in the room is its filter. As the cut-off opens, a small round lamp wakes, looks after the lights that run along the box, bounces at the kick and sings with it, and it falls asleep again at the end. The knobs, the keys and the lights go by what the sound chip's voices do right now (their registers read, and `ROM_MUSICSYNC`). The room is a picture of 640 × 360 whose pixels are kinds of surface, each with its colour by the moon, the lamp and the sign on the wall (seen by rays in `make_graphics.cs`): 214 colours worked out each frame light all of it anew. Space goes to the next part; a secret menu (← → ← → ↑ ↑ ↓) has the lamp, the sign, the moon, the snow and the coffee |
| [acidbox](HD/examples/asm/acidbox/acidbox.s) | Acid Box, an old-school demo to the same song, 320 × 240: a logo and a scroller distorted across and down, raster bars, sixty-four balls in shapes, a pillar that twists. The sixteen balls on the floor are the sixteen steps of the 303's line: each leaps as its note is struck, orange, red for an accent, green for a slide, and when the 303 sings alone a string of balls draws its voice. How much it all bends is the cut-off knob. The line list does the distortion (an address of the bitmap and a scroll of the tiles for each line), so no pixel of the logo or the text is drawn twice. Space goes to the next part; the secret menu (← → ← → ↑ ↑ ↓) has the bends, the bars, the shapes and the gravity |
| [dots](HD/examples/asm/dots/dots.s) | Dots, after a contest on the Atari ST: how many dots can move on the screen at once? There 8,500 a frame is a number to beat; here the counter climbs until the frame is full, at 640 × 480 and 60 frames a second. Every dot is drawn by the CPU at a new place in every frame, while the blitter clears another screen: 171,392 whose light adds up where they meet, 300,304 plain ones, and a planet of 58,964 with a place in space each. Its first idea is that addresses can be added: a shape is every point of one curve plus every point of another, and the second one's points are written into the program as displacements. The dots' colours come from the line list, the tune is played by the YM2149. *Space* goes to the next shape, *Esc* ends it |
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
| [meadow](HD/examples/basic/meadow.bas) | A meadow made in Tiled (`maps/meadow.tmx`), for Bean to walk and jump in and pick up coins: two layers, one behind him and one before, and where he and the coins are read from the map's objects |
| [walk](HD/examples/basic/walk.bas) | Bean walks and jumps: an Aseprite picture (`pictures/bean.aseprite`) and its tags idle, walk and jump, played by SPRITE ANIM |
| [bounce](HD/examples/basic/bounce.bas) | Bouncing balls in 320 × 180 with DOUBLE BUFFER: everything redrawn each frame without flicker |
| [tiles](HD/examples/basic/tiles.bas) | Two tile layers with parallax, a level of 32 × 32 tiles, and TILE() for collisions |
| [level](HD/examples/basic/level.bas) | A level from AMOS Like Basic's map editor with MAP LOAD, and MAP OBJECTS turning marker tiles into stars |
| [bobs](HD/examples/basic/bobs.bas) | 24 bobs moving over a drawn picture, a ball made with GET IMAGE, and PASTE IMAGE stamps |
| [sounds](HD/examples/basic/sounds.bas) | PLAY's sound effects, a drum loop from a WAV file with SAM LOOP, and a tracker sound bank with TRACK SFX |
| [speech](HD/examples/basic/speech.bas) | SAY: English words spoken as by the speech programs of the 1980s, in five voices with SAY VOICE, in Eleanor's modern one, and what you type |
| [files](HD/examples/basic/files.bas) | A high score list kept in a file, with OPEN, PRINT #, INPUT #, EOF and ON ERROR |
| [collide](HD/examples/basic/collide.bas) | Pixel-exact collisions with a rotating rocket, and sprite groups for planets and stars |
| [synth](HD/examples/basic/synth.bas) | A song on four synth channels with PLAY LOOP: PWM lead, filter bass, arpeggio and drums |
| [fonts](HD/examples/basic/fonts.bas) | Fonts of your own from the font editor: a title put in the middle with TEXT WIDTH, a word waving a letter at a time, and PRINT in a bold 8 × 8 font |
| [firstgame](HD/examples/basic/firstgame) | The eight steps of the manual's [Your first game](docs/manual/12-first-game.md), from a ship on the screen to a whole game with levels and a best score, and the five of [Make it your own](docs/manual/13-make-it-your-own.md): a ship, sounds and a song of one's own, shots, and cliffs from the map editor |
| [blaster](HD/examples/basic/blaster/blaster.bas) | **Nova Blaster**, a whole shoot'em up: a cave with parallax, enemy waves, explosions, sound, music and a high score list |

Apps for NovaOS, in [HD/examples/apps](HD/examples/apps):

| Example | Shows |
| --- | --- |
| [controls](HD/examples/apps/controls/controls.s) | An app in assembler: its window a form (a button that counts, a box to tick, segments and a slider) that the ROM draws and says what was pressed in |
| [counter](HD/examples/apps/counter/counter.bas) | An app in Basic: `APP` makes its window its form, and a press on a control calls the PROC named after it |
| [greeter](HD/examples/apps/greeter/greeter.bas) | An app in Basic that is typed into: a field, a PROC after each change and at Return, and the other keys to `PROC Key` |
| [gallery](HD/examples/apps/gallery/gallery.bas) | One of each kind of control a form can have; the same app in assembler beside it |
| [pages](HD/examples/apps/pages/pages.bas) | Three forms in one window: a menu, and a tool on each of the others |
| [notes](HD/examples/apps/notes/notes.bas) | Forms in windows of their own, a dialog that waits and a window beside it, and the notes printed; the same app in assembler beside it |
| [wave](HD/examples/apps/wave/wave.bas) | An app that draws in its window with `PROC Draw` |
| [sketch](HD/examples/apps/sketch/sketch.bas) | An app drawn on with the mouse, with a menu at the pointer on the right button |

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

The editor writes both assembler and Basic (File → New Basic Program, and the examples of both under File → Open Example), with files in tabs, a project folder as a tree, a preview of pictures, Markdown, PDFs, sounds, programs and bytes, and the themes from AMOS Like Basic under View → Theme, with the Amiga's Topaz and the C64 font. F5 (or Cmd+R) saves, assembles and starts the machine in its own window; F7 (Cmd+B) only assembles. NovaOS's editor's keys work here too (Alt+A, Alt+X, Alt+S, Alt+F …), so the fingers are the same in both. File → Export as App… makes an app of a program, to give away, and File → Export for the Web… a page of its own for itch.io (a zip with the machine for the browser and the program's files).

![The editor](docs/images/editor.png)

The tracker is a window of the editor's (Music → Tracker…), or starts alone: `dotnet run --project src/Nova68.Editor -- --tracker song.amostrk`, or from a package `app/Nova68 --tracker` (on macOS `open Nova68.app --args --tracker`). Its ARRANGE page (F8) shows the song as a studio program does: a lane for each channel with the song's patterns as clips, the clip chosen as a piano roll where notes are put, moved and made longer with the mouse, and under it the curves of what the clip sets of the volume, the filter, the pulse's width and the pan, as the player plays them.

![The tracker's ARRANGE page with Silver Box: the song as clips on nine lanes with the curves of their filters, and the 303's line as a piano roll over the curves of its cut-off and resonance](docs/images/arrange.png)

*`dotnet run tools/tracker_shot.cs` makes it again, without a screen.*

The assembler also works on its own, with the same flags as rmac, and gives the same bytes as rmac:

```sh
dotnet run --project src/Nova68.Asm -- hello.s
rmac -p -m68040 -i sdk -o hello.n68 hello.s      # or rmac
```

The program's folder is mounted as a drive, so the program can read and write files next to it. [sdk/README.md](sdk/README.md) lists the include files and what keeps source code working in both rmac and vasm.

## Documentation

The manual describes everything: the editor and its tools, NovaOS and its apps, the machine and its registers with examples in assembler, the assembler, the system ROM and its API, the song format, and Nova 68 Basic. Read it as a book, [the manual as a PDF](https://mrskutt.github.io/Nova68/manual.pdf) (in each release too), or chapter by chapter in [docs/manual](docs/manual/README.md), or in NovaOS, whose Help app shows the copy on its drive (`HD/system/manual`). `python3 tools/build_manual.py` builds the PDF again from the chapters (it prints with Chrome) and copies them to the drive.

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
| `src/Nova68.Archives` | Archives for NovaOS: LHA, LZX and zoo read here, the Amiga's ADF and DMS disks and the Atari ST's, CD images (ISO), zip, 7z, rar and tar |
| `src/Nova68.Printer` | The dot matrix printer: what a program prints, as a 9-pin printer would, on green-bar paper, as a PDF |
| `src/Nova68.Ssh` | SSH and SFTP for NovaOS's terminal and browser |
| `src/Nova68.Relay` | `nova68-relay`, beside the web version in Docker: programs in the page connect to other computers through it, and write on the server's drive; machines anywhere meet in it (`link://`) |
| `native` | Musashi and a thin C layer, built with CMake as part of `dotnet build` |
| `rom` | The system ROM in 68k assembler, and the built `nova68.rom` |
| `sdk` | Include files for programs |
| `docs` | The manual: its chapters in `docs/manual`; the PDF is built from them ([here](https://mrskutt.github.io/Nova68/manual.pdf), and in each release), not kept in the repository |
| `HD` | The machine's drive: NovaOS and its apps in `HD/system`, the example programs and apps in `HD/examples` (source and built) |
| `tests` | Unit tests for the CPU, ROM, video, sound, timer, player, converter, assembler, editor and Basic, and NovaOS and its apps, driven with the mouse and the keys |
| `tools` | `build_manual.py`, which builds the manual (`make_figures.py` and `make_cover.py` its pictures); `help/make_asm_help.py`, the editor's help for the instructions; `form.py`, which shows a form; the icon; `make_app.sh` for the macOS app; `serve_web.sh`, which serves the web version; `readme_gifs.cs`; `pack.cs`, which packs a program (as Atomik and Pack-Ice did); `export_web.cs`, which puts a program on a web page of its own; `record.cs`, which films a program (an input recording too); and `AlbCompare`, which checks the sound against AMOS Like Basic |
| `docker` | The Caddyfile for the Docker image; `Dockerfile` and `compose.yaml` are at the top |

## Status

Done: the CPU, the system ROM with program loading, files, drawing, fonts and forms, graphics (bitmap, tile layers, sprites, line list, blitter), the sound chip with reverb, delay and streaming, the timer, songs of every kind, keyboard, mouse and game controller input, the assembler, the editor with its debugger, profiler and tests, the sprite, map and font editors, the tracker and the sound effect workshop, Nova 68 Basic, NovaOS with its apps and its office, the machine's four printers, the machine in the browser, and links between machines over the internet.

Still to come in Basic: sprite effects (SPRITE EFFECT).

## How it was made

Nova 68 is my design: a home computer in the spirit of the Atari ST and the Amiga, with the sound chip and the Basic of my [AMOS Like Basic](https://github.com/MrSkutt/AmosLikeBasic). I decide what it is and how it should work, and I try it all in use: games played, demos watched, songs made on the tracker with a Maschine and a keyboard. The code is written together with [Claude Code](https://claude.com/claude-code), Anthropic's AI coding agent, which is why every commit names it as co-author. What keeps it in shape is what keeps any project in shape: about 950 tests, run on macOS, Windows and Linux before every release; a manual that follows the code; and examples that the tests build from their sources byte for byte, so that the machine does what the manual says.

Bug reports and ideas are welcome as [issues](https://github.com/MrSkutt/Nova68/issues).

— Mattias Schütt

## Licence

MIT, see [LICENSE](LICENSE). The parts from others keep their own terms: Musashi (MIT), SoftFloat, the font8x8 font (public domain), the editor's fonts, the demo's font and the NuGet packages, see [THIRD_PARTY.md](THIRD_PARTY.md).
