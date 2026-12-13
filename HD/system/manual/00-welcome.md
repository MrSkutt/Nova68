# Welcome

Nova 68 is a home computer that never existed. It is built the way the Atari ST and the Amiga were: a Motorola 68000-family CPU, memory-mapped chips for graphics and sound, a small system ROM, and nothing between you and the hardware. But it is built without their limits. The CPU is a 68040 with an FPU at 100 MHz, there are 128 MB of flat RAM, the screen goes up to 1280 × 720, and the 256 sprites have no limits per line.

You program it in **68k assembler**, as on the old machines, or in **Nova 68 Basic**, the language of AMOS Like Basic compiled to 68k code. Both run on the same machine, use the same chips and can be mixed: Basic can contain assembler, and the debugger steps through either.

![The oldskool demo](../images/demo.png)

## What is in the box

- **The machine:** an emulator of the whole computer, in its own window, with sound, keyboard, mouse and up to four game controllers.
- **The editor:** files in tabs, syntax colouring for assembler and Basic, the errors in the code, a debugger, and themes from AMOS Like Basic.
- **The tools:** `nova68-asm`, an assembler that gives the same bytes as rmac, and `nova68-convert`, which converts songs from the tracker in AMOS Like Basic, and PNG pictures to `.n68i`.
- **Examples:** seventeen in assembler and fifteen in Basic, from "Hello, world!" to an oldskool demo, a platform game and Spectrum 512.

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
