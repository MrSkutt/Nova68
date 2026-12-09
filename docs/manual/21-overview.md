# The machine at a glance

Nova 68 is one CPU and five chips, all reached through memory. There are no I/O instructions and no hidden state: everything a program can do, it does by reading and writing addresses.

## The parts

| Part | Address | Does |
|---|---|---|
| RAM | `$0000 0000`–`$07FF FFFF` | 128 MB, flat, for programs, graphics, sound and data |
| ROM | `$F000 0000` | The system ROM: start-up, text, files, program loader, tracker player |
| System | `$FF00 0000` | Interrupts, the frame counter and the timer |
| Video | `$FF01 0000` | Modes, bitmap, palette, two tile layers, 256 sprites, the line list |
| Blitter | `$FF02 0000` | Fills and copies rectangles, with scaling, mask and alpha |
| Sound | `$FF03 0000` | 32 synth voices, reverb, delay and a sound stream |
| Input | `$FF04 0000` | Keyboard, typed text, mouse and four game controllers |
| Files | `$FF05 0000` | The interface to the drive: a folder on the computer |

![The memory map: RAM from the bottom, the ROM and the chips at the top.](figures/memory-map.svg)

## The CPU

A Motorola 68040 with its FPU at 100 MHz, emulated by Musashi. Each frame (60 a second) the CPU gets about 1.67 million cycles, so a program runs at the same speed on every computer. All of the 68000–68040 instruction set works, and the FPU has the 68881's transcendental instructions (`FSIN`, `FETOX`, `FLOGN` …). Unaligned accesses are allowed, as on the 68040, and there is no MMU.

## Programs

A program is a `.n68` file, laid out as an Atari TOS PRG: a header, the text and data sections, the relocation table. The ROM loads it at `$0010 0000`, relocates it, clears its BSS and starts it in supervisor mode with:

- **A1:** the first free byte of RAM after the program
- **SP:** `$0800 0000`, the top of RAM

The program owns the machine: it may change the vectors, the interrupts and every chip. Returning to the ROM is done with `ROM_EXIT`.

## Interrupts

| Level | Vector | Source |
|---|---|---|
| 6 | `$78` | Vertical blank, 60 times a second |
| 5 | `$74` | The timer |
| 4 | `$70` | The sound stream: half its buffer has been played |
| 3 | `$6C` | The blitter is done |
| 2 | `$68` | Input: a key or a character |

An interrupt is on when its bit is set in `SYS_IRQ_ENABLE`; `SYS_IRQ_PENDING` shows which are waiting and is acknowledged by writing 1 to the bit. The ROM's own vblank routine counts frames and calls a hook (`ROM_SETVBLHOOK`), which is often all a program needs.

## Registers

All registers are big endian. Sizes: **B** = byte, **W** = word (16 bits), **L** = long (32 bits).
Registers can be read and written with any size. A byte or word access hits the corresponding part of the register.

### Start-up

The first two longs in ROM ($F000 0000) are the initial SSP and PC, like vectors 0 and 1 on an ordinary 68k.
On reset the emulator reads them, and the CPU starts in supervisor mode with SR = $2700 and VBR = 0.
The ROM (or the program) then fills the vector table in RAM from address 0.

Interrupts use autovectors: level *n* goes to vector 24 + *n*, i.e. address $60 + 4·*n*.
Vblank (level 6) therefore lands on **$78**.
