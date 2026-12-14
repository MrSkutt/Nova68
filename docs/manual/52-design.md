# Design notes

This chapter is the specification the machine was built from: the principles, the decisions and the ideas for later.

Dec 3, 2026 · Mattias Schütt

## Overview and design principles

Nova 68 is a made-up computer with a real 68040 processor, modern graphics and modern sound, and a built-in development environment. It should feel like programming an Atari ST or an Amiga, without their limits and hassle.

- **Real 68k:** all code runs as real 68040 machine code, so rmac, vasm, vbcc and gcc m68k work directly.
- **Simple over faithful:** no bitplanes, no chip/fast RAM split, no cycle-exact tricks. The hardware is predictable and well documented.
- **Just limited enough:** powerful enough for good-looking games and demos, but with fixed limits (resolution, channels, memory) so that it feels like a machine and not like a PC.
- **All in one box:** its own editor where you write, build and run. The virtual machine opens in its own window when you run a program.
- **Same behaviour everywhere:** the same program should look and sound the same on Windows, Linux, macOS and in the browser.

## CPU, clock and memory map

The machine has a 68040 with FPU at a nominal 100 MHz, 128 MB of RAM in a single flat address space, and all hardware as memory-mapped registers.

- **CPU:** the 68040 instruction set including the FPU, i.e. the 68000 plus the 020 additions (32-bit MUL/DIV, scaled index, bit fields, unaligned access). FPU instructions that a real 040 emulates in software (such as FSIN) are in "hardware". No MMU, so programs run in supervisor or user mode without virtual memory.
- **Time budget:** the emulator runs a fixed cycle budget per frame (about 1.67 million cycles at 60 Hz), so programs behave the same on fast and slow computers.
- **A single RAM:** graphics, sound and code share the same memory. The screen and the samples can live anywhere in RAM, and the registers point at them.

| Address | Size | Contents |
| --- | --- | --- |
| $0000 0000 – $07FF FFFF | 128 MB | RAM (interrupt vectors at the bottom) |
| $0800 0000 – $EFFF FFFF | – | Reserved for more RAM in the future |
| $F000 0000 – $F00F FFFF | 1 MB | System ROM (start-up, routines, font) |
| $FF00 0000 | 64 kB | System registers (version, interrupts, timer) |
| $FF01 0000 | 64 kB | Video registers and palette |
| $FF02 0000 | 64 kB | Blitter |
| $FF03 0000 | 64 kB | Sound |
| $FF04 0000 | 64 kB | Keyboard, mouse and game controllers |
| $FF05 0000 | 64 kB | File and host interface |

The registers are described in detail in Part 2 of this manual and the system ROM in [The system ROM](34-rom.md).

| Interrupt level | Source |
| --- | --- |
| 6 | Vertical blank (every frame) |
| 5 | Programmable timer |
| 4 | Sound buffer needs filling |
| 3 | Blitter done |
| 2 | Input event |

## Graphics

The picture is built from up to four layers on top of each other: a bitmap, two tile layers and a sprite layer. Everything is drawn at a fixed internal resolution that is scaled up sharply to the window.

| Mode | Resolution | Colours | Use |
| --- | --- | --- | --- |
| 0 | 320 × 180 | 256 from a palette | Retro, pixel art |
| 1 | 640 × 360 | 256 from a palette | Standard mode |
| 2 | 640 × 360 | 65 536 (RGB565) | Pictures, smooth gradients |
| 3 | 1280 × 720 | 256 from a palette | High-resolution text and tools |

- **Palette:** 256 entries with 24-bit colour plus 8-bit alpha.
- **Line list ("copper"):** a list in RAM that changes any video register on a given line: palette, backdrop colour, scroll, maps, bitmap pointer and sprites. That gives split screens, colour gradients, raster bars and sprites reused further down the screen.
- **Bitmap layer:** a pointer to a frame buffer in RAM. Double buffering is done by swapping the pointer in vblank.
- **Two tile layers:** 8×8 or 16×16 tiles, maps up to 256×256, smooth scrolling in both directions and optional parallax.
- **Sprites:** 256 hardware sprites, up to 64×64 pixels, with flipping, scaling, rotation, priority and transparency. No per-line limits.
- **Blitter:** copy, fill and blend rectangles, with a mask colour, alpha and simple scaling. It works in the background and interrupts when it is done.
- **Text mode in ROM:** a built-in font and print routines, so "Hello World" works without any graphics code.

## Sound

The sound chip has 32 identical voices with the same voice model as the synth in AMOS Like Basic (ChiptuneSynth), so that songs from its tracker sound exactly the same, and beside them a YM2149, the Atari ST's chip, so that ST music sounds as it did. They are mixed to 48 kHz 16-bit stereo.

- **Voices (32):** each voice is either a synth or a sample. The synth has two oscillators (square with pulse width, triangle, sawtooth, sine, noise and the SID's combined waveforms), ring modulation and sync, a filter (low-pass, high-pass, band-pass) with its own envelope, ADSR, two LFOs, vibrato, echo, panning and the Amiga's "LED" filter.
- **Samples:** 8 or 16 bits straight from RAM, at any pitch, volume and pan, with loop points. A sample replaces oscillator 1, so sampled instruments can still have filters, LFOs and echo.
- **Effects:** a global reverb and delay that the voices can send to.
- **Streaming sound:** a ring buffer where the program can write its own mixed sound, with an interrupt when the buffer needs filling.
- **Playback in ROM:** a tracker player in 68k assembler, as on the Amiga, drives the voice registers every tick: patterns, rows, the ProTracker effects and the tracker's own effects, wave tables and envelopes. Songs from AMOS Like Basic (.amostrk) are converted to a binary Nova format. The registers are open, so programs can also write their own players, for example for MOD.

## Input, files and system ROM

All contact with the outside world goes through simple registers and a small ROM API, so you never have to deal with disk formats or drivers.

- **Keyboard:** both raw key codes (USB HID) and typed characters (Unicode) in queues, so that characters like å, ä and ö just work, plus a map of held keys.
- **Mouse:** absolute position, wheel and three buttons.
- **Game controllers:** up to four, laid out like an Xbox controller. The keyboard can be mapped as a controller.
- **Files:** an ordinary folder on the host computer is mounted as a drive. The ROM routines are open, read, write, seek, close and list, and there are no disk images.
- **System ROM:** called with TRAP #1 and a function number in D0, like GEMDOS on the Atari ST. It has text output, file handling, memory allocation, loading pictures (PNG) and loading sounds (WAV).
- **Program format:** .n68 has the same layout as an Atari TOS PRG (code, data, BSS and relocation), so rmac, vasm, vlink, vbcc and gcc can produce it directly. The program is loaded at $0010 0000 and started by the ROM.

## Development environment

The development environment is its own window with an editor, assembler and debugger, much like AMOS or Devpac. When you run a program, the virtual machine opens in its own window next to it.

1. **Editor:** syntax colouring for 68k assembler and Basic, several files in tabs, search and replace. F5 assembles and starts the machine with the program.
2. **Assembler:** built in, with syntax compatible with rmac, vasm and Devpac, so that old source code examples can be used.
3. **Monitor and debugger:** shows registers, memory, disassembly and breakpoints. You can step one instruction or one frame at a time and watch the sprites and the palette live.
4. **Basic, step two:** a Basic clearly inspired by AMOS Like Basic but adapted to Nova 68, with commands such as `Sprite`, `Bob`, `Sam Play`, `Track Play` and `Screen`. It compiles to 68k code, so that Basic and assembler can be mixed, and plays tracker songs and sound effects through the ROM's player.
5. **External tools:** vbcc or gcc m68k for C. The emulator can watch a folder and restart the program automatically when the file changes.

## Technical implementation

The emulator is a .NET solution in C#, developed in JetBrains Rider. The finished program has two windows: the editor, built with Avalonia, and the virtual machine, built with SDL3, which the editor starts when you run.

| Project | Contents |
| --- | --- |
| Nova68.Core | CPU, memory bus, video, sound and blitter, with no dependencies on windows |
| Nova68.Host | Window, sound output and input through SDL3 |
| Nova68.Music | Reads tracker songs from AMOS Like Basic and converts them to .n68s |
| Nova68.Convert | The `nova68-convert` command-line tool |
| Nova68.Assembler | The built-in 68k assembler |
| Nova68.Basic | The Basic compiler: AMOS Like Basic to 68k assembler, with the runtime library sdk/basic/runtime.s |
| Nova68.Editor | The editor in Avalonia. Started with --machine it runs the machine instead, so the editor can start it in a process of its own |
| Nova68.Tests | Unit tests for CPU instructions and hardware registers |

- **CPU core:** Musashi (C), as a small native library called from C#. A C# core may be written later, with Musashi as the reference in the tests.
- **Drawing:** Core renders to a pixel buffer that Host shows as a texture. Scaling is by whole integer factors, and smoothing will be optional.
- **Sound:** Core fills a sound buffer per frame and Host sends it to the sound card.
- **Platforms:** Windows, Linux and macOS directly through .NET. The browser is a later step.

## Decisions and open questions

| Question | Decision |
| --- | --- |
| Name | Nova 68 |
| Basic | Clearly inspired by AMOS Like Basic, but adapted to Nova 68 |
| Editor | Its own window in Avalonia, the same framework as AMOS Like Basic |
| Machine window | SDL3 with its own game loop locked to the display's refresh, for smooth graphics |
| Memory and speed | 128 MB RAM, 100 MHz |
| RAM model | One shared RAM for everything, with no emulated memory contention |
| Web version | Not at first: Windows, Linux and macOS first |
| Blitter | Fill and copy rectangles with nearest-pixel scaling, flipping, mask colour and alpha (RGB565). Runs alongside the CPU at 2 cycles per pixel, result in RAM when done, interrupt level 3 |
| Tile layers and sprites | Two tile layers (8×8 or 16×16, wrapping maps up to 256×256) and 256 sprites up to 64×64 with scaling, rotation, flipping, priority 0–3 and alpha. 8 bits per pixel with a palette, index 0 transparent. No per-line limit |
| Sound chip | 32 voices with ChiptuneSynth's voice model (synth or sample), ported from AMOS Like Basic, and a YM2149 |
| Tracker playback | A 68k player in ROM (`rom/music.s`, MusicPlay) that drives the voice registers per tick, run by the timer with audio sync. .amostrk is converted to .n68s (see [Songs and the tracker player](35-songs.md)) with `nova68-convert`. Verified against AMOS Like Basic sample by sample |
| CPU | 68040 with FPU, emulated by Musashi. No made-up CPU: we keep rmac, vasm, vbcc, gcc and existing 68k knowledge |
| Start-up | The emulator sets SSP and PC from the ROM header on reset. The ROM sets VBR and fills the vector table in RAM |
| ROM build | Built with rmac by default; Nova68.Assembler and vasm give the same bytes. The built ROM is committed |
| Program format | The same layout as TOS PRG, with a fixed load address and relocation. The start-up program comes from the host through the file interface |

## Future ideas

Ideas that wait until the basic machine works, roughly in order of priority.

| Idea | What it means | Priority |
| --- | --- | --- |
| 4:3 retro mode | 320 × 240 or 640 × 480, shown with black borders at the sides. | Low |
| DSP56001 module | An optional sound processor as a tribute to the Atari Falcon, programmed in 56k assembler. Hatari's DSP emulation could be reused, but it is GPL licensed. | Low, wish list |
| Web version | Nova 68 in the browser through WebAssembly. | Low |
