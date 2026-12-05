# Changelog

## Unreleased

- The demo and Overdrive use the classic demo font of the late 1980s again; the font drawn for Nova 68 is kept beside it as `nova_font.png`, and `make_data.py nova_font.png` puts it back.

- Nova 68 in the browser: the machine built to WebAssembly (Musashi with emscripten, the C# ahead of time), with the examples as its drive, the picture in a canvas, the sound in an AudioWorklet, and the keys, mouse and game pads. Own programs can be dropped on the page. Published on GitHub Pages: mrskutt.github.io/Nova68.

- Raster timing as on the Atari ST: the palette and the backdrop change on the line the beam is on when the CPU writes them, so a routine that changes colour 0 while it runs leaves a band as tall as its time. VID_BEAM reads the line. The example `raster` shows it.

- A profiler in the editor (Debug → Profiler…): the program's frame, the routines and the source lines it spends its cycles in, live, and the busy lines tinted in the code. The machine counts every instruction's cycles.

## 0.2.0 (preview)

The editor helps in the code, programs become apps, the ROM lists the drive, and there is a whole game, a demo that pushes the machine, and a manual.

### The editor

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
