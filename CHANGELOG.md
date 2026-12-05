# Changelog

## Unreleased

- The system ROM (0.2) lists the drive's folders and programs to choose from with the keys, and comes back to the list when a program ends. A program starts in its own folder. The machine started without a program shows the examples; a program dropped on its window starts at once.
- The file interface: DIRENTRY lists a folder, SETDIR sets the current folder.

- Overdrive, a demo that pushes the machine: 4096 stars, a plasma computed by the CPU under all 256 sprites, a rotozoomer and a flat-shaded vector object, all at 60 frames a second, with its own tune (`examples/asm/overdrive`).
- The ROM's tracker player keeps the program's FPU flags (FPSR) over its interrupt, so an `fcmp` and its `fbcc` are not split by it.
- The SDK and the manual list two more quirks of rmac: `ds.d` reserves 16 bytes, and FPU constants need a decimal point.

- Nova Blaster, a shoot'em up in Nova 68 Basic (`examples/basic/blaster`).
- Nova 68 Basic: programs whose code is longer than 32 KB are made with 32-bit branches (the compiler tries again by itself).

- A Help menu in the editor: the manual (PDF, or online), help on the word at the caret (F1), the keyboard shortcuts, links to GitHub, the releases and reporting a problem, and About.

- The editor helps in the code: a list of what fits after two letters, for assembler and Basic, and a box describing the word under the pointer: instructions with their syntax and 68040 cycles (read from Musashi's tables by `tools/help/make_asm_help.py`), the hardware's registers and ROM calls from the SDK, Basic's commands from the manual, and the program's own names.
- The debugger can change registers and memory (also the chips' registers) while the program is stopped.

- File → Export as App… in the editor: a program as an app of its own for this computer, with the machine, the program and the files it reads; on macOS a Name.app.

- The manual: one book about everything, the machine and its registers with examples in assembler, the assembler, the ROM, the song format and Nova 68 Basic, as chapters in `docs/manual` and as `docs/Nova 68 - Manual.pdf`, built by `tools/build_manual.py`.

- Nova 68 Basic: TRACK SFX, the instruments of a tracker sound bank as sound effects, recorded by the compiler with the ROM's player so that they sound exactly as in the tracker.
- Nova 68 Basic: effects in braces in PLAY melodies, as in AMOS Like Basic: `{WAVE PULSE; VIBRATO 20, 6}`, `{ARP 0 4 7}`, `{SWEEP 4000, 1500}`, `{FADE 0, 2000}` and the rest.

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
