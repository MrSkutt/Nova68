# Welcome

Nova 68 is a home computer that never existed. It is built the way the Atari ST and the Amiga were: a Motorola 68000-family CPU, memory-mapped chips for graphics and sound, a small system ROM, and nothing between you and the hardware. But it is built without their limits. The CPU is a 68040 with an FPU at 100 MHz, there are 128 MB of flat RAM, the screen goes up to 1280 × 720, and the 256 sprites have no limits per line.

You program it in **68k assembler**, as on the old machines, or in **Nova 68 Basic**, the language of AMOS Like Basic compiled to 68k code. Both run on the same machine, use the same chips and can be mixed: Basic can contain assembler, and the debugger steps through either.

![The oldskool demo](../images/demo.png)

## What is in the box

Everything a game or a demo needs is made here, from the first line to the version you give away:

- **The machine:** an emulator of the whole computer, in its own window, with sound, keyboard, mouse and up to four game controllers; screenshots, animated GIFs and videos of it with a key.
- **The editor:** files in tabs, syntax colouring for assembler and Basic, the errors in the code, an outline, and themes from AMOS Like Basic. A debugger that steps through either language, with breakpoints that stop only when a condition holds, *Stop When* a value changes, the memory followed as pointers, and going back a step; a profiler that shows where the frame goes; tests beside the routines, run each time you save.
- **The workshop:** the tools for a game's parts, each saving what the programs load. A sprite editor with Deluxe Paint's tools, frames and animation, a palette of its own and colour cycling, which opens the Atari ST's and the Amiga's pictures; a map editor for levels; a font editor; the tracker from AMOS Like Basic with a synth's front panel, which opens MOD and XM; a sound effect workshop where a press makes a coin, a laser or an explosion; and a form designer for apps' windows.
- **NovaOS:** the machine's own desktop, in 68040 assembler, with windows, a Dock and its own apps: an editor with Devpac's keys, Paint, a tracker, the sound effects and fonts, a terminal, a music player and more. Programs are written, built and run in the machine itself.
- **In the browser:** the same machine on a web page, with every example; a program goes to someone as a link that builds it and runs it.
- **The tools:** `nova68-asm`, an assembler that gives the same bytes as rmac, and `nova68-convert`, which converts songs from the tracker to `.n68s` and PNG pictures to `.n68i`. *File → Export as App* makes a program an app of its own, to give to someone who has no Nova 68, and *Export for the Web* a web page of its own, for itch.io.
- **Examples:** twenty-one in assembler, fifteen in Basic and eight apps, from "Hello, world!" to an oldskool demo, a racing game, a platform game and Spectrum 512; and *New Game* makes a whole game to start from. [Your first game](12-first-game.md) makes one from an empty file, in eight small steps, and [Make it your own](13-make-it-your-own.md) goes on with your own pictures, sounds and music.

## How this book works

The book has five parts:

- **Part 1: Getting started** installs Nova 68 and runs the first programs in both languages.
- **Part 2: The machine** goes through the hardware chip by chip: what it does, how it is used from assembler, with pictures and examples, and all its registers.
- **Part 3: Assembler** is a short course in the 68040's language, then the assembler, recipes for the things every program needs, the system ROM and its calls, and the tracker player's song format.
- **Part 4: Nova 68 Basic** describes the language and everything it can do: graphics, sprites, tiles, sound, input, files.
- **Part 5: Reference** lists the examples, the design decisions behind the machine, every name of the SDK on a few pages, and a glossary.

New to assembler? Read Part 1, then [The 68040 in brief](31-68040.md) and the recipes, with Part 2 beside you. Coming from the Atari ST or the Amiga? Part 2 is where Nova 68 differs from what you know.

Code in assembler looks like this:

```asm
        lea     hello,a0
        rom     ROM_PRINT               ; the ROM prints the text
```

and in Basic like this:

```basic
PRINT "Hello from Nova 68 Basic!"
```

> **Good to know:** All numbers in the hardware chapters are hexadecimal when they start with `$`, as in 68k assembler: `$FF010000` is the video chip.
