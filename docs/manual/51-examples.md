# The examples

The examples are in `HD/examples`, on the machine's drive (HD, next to the editor), and under **File → Open Example**. Each one is a small, complete program that shows one part of the machine or the language; the source is commented, so it is meant to be read.

## In assembler

In `HD/examples/asm`, each in a folder of its own with its data:

| Example | Shows |
| --- | --- |
| [hello](../../HD/examples/asm/hello/hello.s) | Text output through the ROM and counting frames |
| [synth](../../HD/examples/asm/synth/synth.s) | The sound chip driven directly: an acid bass and an arpeggio with echo |
| [music](../../HD/examples/asm/music/music.s) | Loading a converted tracker song and playing it with the ROM's player. Beside it "Neon Drive", an eighties synth song for the tracker (`neon_drive.amostrk`, made by `make_neon.py`, and its `.n68s`) |
| [sprites](../../HD/examples/asm/sprites/sprites.s) | Parallax tile layers, rotating and scaling sprites with alpha, and music |
| [copper](../../HD/examples/asm/copper/copper.s) | The line list: a sky gradient, raster bars and one tile layer split into two scrollers |
| [blitter](../../HD/examples/asm/blitter/blitter.s) | The blitter in RGB565 with double buffering: translucent rectangles and a scaled, masked ball |
| [input](../../HD/examples/asm/input/input.s) | Keyboard, typed text, the mouse with a sprite pointer, and four game controllers |
| [stream](../../HD/examples/asm/stream/stream.s) | Streaming sound: bytebeat at 8 kHz from a ring buffer filled in an interrupt |
| [effects](../../HD/examples/asm/effects/effects.s) | The sound chip's reverb and ping-pong delay on a synth arpeggio |
| [ym](../../HD/examples/asm/ym/ym.s) | The YM2149 as ST music used it: a lead with a SID voice, a buzzer bass made with the envelope, and a hi-hat of noise |
| [greenwood](../../HD/examples/asm/greenwood/greenwood.s) | A platform game in a forest drawn in many layers: a sky from the line list, mountains, pines and a far forest blitted into the bitmap at their own speeds, trees behind with shafts of light, the playfield, and ferns and leaves in front. Pip the gnome runs and jumps (higher the longer it is held), stomps beetles and bees, collects acorns and lights lanterns on the way to the elder's door, to its own tune: three levels from the morning through the dusk, where big mushrooms throw him high, to the night and its fireflies, each in its own light (the palette and the sky). All its graphics and levels are made by `make_assets.py` |
| [spectrum](../../HD/examples/asm/spectrum/spectrum.s) | Spectrum 512, the Atari ST trick: a 16-colour bitplane screen that shows over 13,000 colours, the CPU following the beam and giving every 32 pixels of every line their own 16 (Space: the same picture in 16 colours). The ray-traced picture is made by `make_picture.py` |
| [chunky](../../HD/examples/asm/chunky/chunky.s) | Copper chunky: no bitmap at all, the line list changes the backdrop every eight pixels along every line (COP_HPOS), a plasma of 40 × 45 cells in 24-bit colour |
| [planes](../../HD/examples/asm/planes/planes.s) | Bitplanes: mountains, hills and a forest, each in a plane of its own and scrolled at its own speed (VID_PLANESCROLL), over a sky from the line list. The planes are see-through: the line list works out all eight colours on every line, each overlap the planes' colours laid over the sky, so you see one plane through another as they scroll |
| [truecolour](../../HD/examples/asm/truecolour/truecolour.s) | 24-bit colour: a sunset in RGB888 with gradients no palette could hold, a picture twice the screen's width panned with VID_SCROLLX and VID_MODULO |
| [raster](../../HD/examples/asm/raster/raster.s) | Raster timing as on the Atari ST: three routines change the background colour while they run, and the bands show how long each takes, to the line. Up and Down make one longer; Space starts the music, whose interrupt makes the edges move |
| [asm/printer](../../HD/examples/asm/printer/printer.s) | A page sent to the machine's dot matrix printer (HOST_PRNWRITE, HOST_PRNEND): bold, italic, underlined, wide, condensed and elite text, a table, a curve as graphics (ESC K), printed as `/Printouts/Printer test.pdf` on green-bar paper |
| [system/novaos](../../HD/system/novaos.s) | NovaOS (its parts in [system/novaos/](../../HD/system/novaos), a file each: menus, windows, apps, mouse, keys, dock …), the desktop the machine starts when it has no program: a menu bar with a clock, the drive on the desktop, windows onto its folders (as icons, or as a list with sizes and dates) that are dragged, sized, zoomed, scrolled and closed, texts shown with their lines numbered, pictures (PNG, unpacked by its own inflate, and `.n68i`) dithered into a colour cube, songs in a little player, files and folders made, renamed, copied and moved by dragging, a Trash, a Control Panel (the desktop's colours and picture, the accent, the picture tube and monitor, the screen's size up to 1280 × 720), an editor with Devpac's keys (Alt+A assembles, Alt+X runs), cut, copy, paste and undo, and new programs from a template, and programs started with a double-click (Basic programs and assembler sources built first, their errors shown at their lines) (the ROM's Run call brings NovaOS back after them). Each window keeps its own picture; the blitter puts the screen together; the desktop's gradient and the windows' shadows are colours the line list sets on every line. Its pictures, font and icons are made by `make_assets.py` |
| [neondrive](../../HD/examples/asm/neondrive/neondrive.s) | A racing game in the spirit of the eighties' arcades, through a synthwave evening: the road drawn line by line by the line list, which points each line of the bitmap at a line of a road atlas (the road at one width), scrolls it to where the road is and sets its colours (the stripes, the grid lines, the haze far off). Hills hide what is behind them, curves bend the road and pull the car outwards; palms, lamps, signs and the traffic are sprites scaled to their distance, cut off by the line list where a hill hides their foot. Beat the clock from checkpoint to checkpoint, to "Neon Drive" from the tracker. All its graphics and the road are made by `make_assets.py` |
| [overdrive](../../HD/examples/asm/overdrive/overdrive.s) | Nova 68 at full speed, 60 frames a second: 4096 stars in 3D, a CPU plasma under all 256 sprites, a rotozoomer in calm colours, an FPU-turned, flat-shaded icosahedron over a copper sky with a sine scroller, and a raster tube with the scroller wrapped round it, to its own tune. Space or the left mouse button goes on to the next part |
| [demo](../../HD/examples/asm/demo/demo.s) | An oldskool Amiga-style demo in 320 × 240: a sine scroller with a rainbow through the font's red, raster bars, stars, a waving logo and a tracker tune |

The demo also shows how data is made: `make_data.py` turns the font into tables, and `make_song.py` writes its tune in the tracker's format. The font, `font.png`, is a classic from an Atari ST and Amiga demo of the late 1980s; `make_font.py` draws another one, `nova_font.png`, line by line (`python3 tools/assets/examples/asm/demo/make_data.py nova_font.png` puts it in the demos). The scripts that make the examples' and NovaOS's data are in `tools/assets`, in folders as theirs on the drive, and write beside it there.

## Apps

In `HD/examples/apps`: programs that NovaOS runs in a window of their own ([Apps](36-apps.md)). A double-click on one's source in NovaOS builds it and opens it.

| Example | Shows |
| --- | --- |
| [controls](../../HD/examples/apps/controls/controls.s) | The ROM's controls in an app's window: a button that counts, a box to tick, segments and a slider, each pressed |

NovaOS's own apps are in `HD/system/apps`, their sources beside them: [player](../../HD/system/apps/player.s), a list of songs from a folder, its browser or dropped on it, played one after the other, with the memory it asks for (`APP_MEMORY`) for the song, a scope and a spectrum (a 512-point FFT in fixed point) of what the sound chip says it plays (`AUD_TAP_…`); [calculator](../../HD/system/apps/calculator.s), a calculator to use: decimal numbers (the FPU's), + − × ÷ and = again, %, √, x², 1/x, +/−, a memory, C, CE and <-, pressed or typed (Return is =, Backspace takes a digit away, Esc clears), Cmd+C and Cmd+V for the number, its window its form; [editor](../../HD/system/apps/editor.s) and [designer](../../HD/system/apps/designer.s), the form designer; [help](../../HD/system/apps/help.s), the manual read in NovaOS: Markdown laid out by the app (headings, paragraphs broken at the window's edge with their bold, italic, code and links, lists, tables, code), its links followed; [browser](../../HD/system/apps/browser.s), Gemini and Gopher pages fetched by the host while the app goes on (HOST_NETGET, polled with HOST_NETDONE each tick), laid out by the same Markdown code as Help, [markdown.s](../../HD/system/markdown.s), which both include; [archives](../../HD/system/apps/archives.s), an archive listed and unpacked, files packed (HOST_ARCLIST, ARCEXTRACT, ARCCREATE), rows chosen with Cmd and Shift; [deepfield](../../HD/system/apps/deepfield.s), a game on the right button (`APPF_RIGHT`): a field of sectors scanned with an iterative flood fill, its holes placed at the first click from a xorshift, drawn with `ROM_GFXFILL` alone, its best times kept with the window (`APP_KEEP`); [stardust](../../HD/system/apps/stardust.s), a falling-block game that reads the keys held from the keyboard's own map (`INP_KEYS`) each frame for its moves that go on and on, a shuffled bag of pieces, rows cleared from the bottom up, all its drawing its own (`APPF_FILLS`); [find](../../HD/system/apps/find.s), files found by name or by what is in them, a few folder entries a frame (HOST_DIRINFO), a line found opened in the editor (`APP_EDIT` with `APP_LINE`); [mixer](../../HD/system/apps/mixer.s), the sound chip's mixer as a mixing desk, faders, mute and solo and LED meters read each frame (`AUD_MIX_…`); [monitor](../../HD/system/apps/monitor.s), the activity monitor, from NovaOS's information (`NI_…`) and its answers `APP_FRONT` and `APP_QUIT`; [paint](../../HD/system/apps/paint.s), a picture editor that draws with the blitter on its window (ROM_GFXCANVASGET), fills with a scanline flood fill, draws ovals with the FPU, undoes, writes `.n68i` and PNG (stored deflate blocks, CRC-32 and Adler-32 in assembler), and reads PNG with NovaOS's own reader, [png.s](../../HD/system/png.s), included as source; its Open, Save As and Export PNG are the file sheet, [files.s](../../HD/system/files.s), a folder browser drawn with the ROM's controls over the app's window, which the editor and the form designer include too; [terminal](../../HD/system/apps/terminal.s), a shell with `ls`, `cd`, `cp`, `mv`, `rm`, `grep` and the rest, `*` and `?`, `>` into a file, Tab completion and a history, on the host's file calls (HOST_DIRINFO, MKDIR, RENAME, COPY, DELETE).

## In Nova 68 Basic

In `HD/examples/basic`, with their pictures in `pictures` and sounds in `sounds`:

| Example | Shows |
| --- | --- |
| [tour](../../HD/examples/basic/tour.bas) | A tour of the language: variables, loops, texts, procedures and recursion, arrays, DATA and SELECT CASE |
| [guess](../../HD/examples/basic/guess.bas) | A guessing game with INPUT and RND |
| [stars](../../HD/examples/basic/stars.bas) | Stars falling on the text screen to a tracker song |
| [graphics](../../HD/examples/basic/graphics.bas) | The drawing commands: a sky, a sunset, a house and a pond filled with FILL |
| [sprites](../../HD/examples/basic/sprites.bas) | Sprites from PNG files: a rocket flying a figure of eight and catching bouncing stars |
| [steer](../../HD/examples/basic/steer.bas) | Steering the rocket with KEYSTATE, a gamepad's JOYSTATE and JOYAXIS, and the mouse |
| [bounce](../../HD/examples/basic/bounce.bas) | Bouncing balls in 320 × 180 with DOUBLE BUFFER: everything redrawn each frame without flicker |
| [tiles](../../HD/examples/basic/tiles.bas) | Two tile layers with parallax, a level of 32 × 32 tiles, and TILE() for collisions |
| [level](../../HD/examples/basic/level.bas) | A level from AMOS Like Basic's map editor with MAP LOAD, and MAP OBJECTS turning marker tiles into stars |
| [bobs](../../HD/examples/basic/bobs.bas) | 24 bobs moving over a drawn picture, a ball made with GET IMAGE, and PASTE IMAGE stamps |
| [sounds](../../HD/examples/basic/sounds.bas) | PLAY's sound effects, a drum loop from a WAV file with SAM LOOP, and a tracker sound bank with TRACK SFX |
| [files](../../HD/examples/basic/files.bas) | A high score list kept in a file, with OPEN, PRINT #, INPUT #, EOF and ON ERROR |
| [collide](../../HD/examples/basic/collide.bas) | Pixel-exact collisions with a rotating rocket, and sprite groups for planets and stars |
| [synth](../../HD/examples/basic/synth.bas) | A song on four synth channels with PLAY LOOP: PWM lead, filter bass, arpeggio and drums |

**Nova Blaster** (`HD/examples/basic/blaster`) is a whole game: a shoot'em up through a cave made by the program, with parallax, saucers and drones in waves, pixel-exact collisions, explosions, sound effects from the tracker's sound bank, the demo's song, and a high score list in a file. It uses most of Nova 68 Basic, and is a good one to export as an app.

A good order to read them in: `tour` for the language, then `graphics`, `sprites` and `steer`, then `tiles`, `level`, `collide` and `bobs` for games, and `sounds` and `synth` for sound.
