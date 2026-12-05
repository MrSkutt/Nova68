; Nova 68 – definitions for programs.
;
;       include "nova68.i"
;
; Build a program with:  nova68-asm prog.s  (the built-in assembler, see docs/manual/31-assembler.md)
;   or rmac -p -m68040 -i<sdk> -o prog.n68 prog.s
;   or vasmm68k_mot -Ftos -m68040 -quiet -I<sdk> -o prog.n68 prog.s
;
; Source code should work in both rmac and vasm: macros as "macro name" … "endm",
; sections with text, data and bss, and no local labels named like size
; suffixes (.b, .w, .l, .s, .d, .p) or short register names (.r, .x).
; See docs/manual/32-rom.md for the API and Part 2 of the manual for the hardware.

        include "hardware.i"

; --- The system ROM's API: function number in D0, then TRAP #1 --------------

ROM_VERSION     equ     0               ; → D0 = version
ROM_PUTCHAR     equ     1               ; D1 = Unicode character
ROM_PRINT       equ     2               ; A0 = UTF-8 string, zero-terminated
ROM_LOCATE      equ     3               ; D1 = column, D2 = row
ROM_CLS         equ     4
ROM_SETCOLOR    equ     5               ; D1 = text colour, D2 = background colour
ROM_WAITVBL     equ     6               ; → D0 = the vblank counter
ROM_PRINTHEX    equ     7               ; D1 = value, D2 = number of digits 1–8
ROM_PRINTDEC    equ     8               ; D1 = signed number
ROM_GETCURSOR   equ     9               ; → D0 = column << 16 | row
ROM_SETVBLHOOK  equ     10              ; A0 = routine (ending with RTS) or 0
ROM_OPEN        equ     11              ; A0 = path, D1 = mode → D0 = handle or error
ROM_CLOSE       equ     12              ; D1 = handle
ROM_READ        equ     13              ; D1 = handle, A0 = buffer, D2 = length → D0 = bytes
ROM_WRITE       equ     14              ; D1 = handle, A0 = buffer, D2 = length → D0 = bytes
ROM_SEEK        equ     15              ; D1 = handle, D2 = position, D3 = origin → D0 = position
ROM_EXIT        equ     16              ; D1 = exit code
ROM_LOAD        equ     17              ; A0 = path, A1 = buffer, D1 = at most this many bytes → D0 = bytes or error
ROM_MUSICPLAY   equ     18              ; A0 = .n68s song in RAM, D1 ≠ 0: start again at the end → D0 = 0 or error
ROM_MUSICSTOP   equ     19
ROM_MUSICPOS    equ     20              ; → D0 = −1 if no song is playing, otherwise position << 16 | row
ROM_GETCHAR     equ     21              ; D1 = 0: at once, ≠ 0: wait → D0 = typed character (Unicode), 0 = none

; Modes for ROM_OPEN
MODE_READ       equ     0
MODE_WRITE      equ     1               ; create or empty
MODE_READWRITE  equ     2               ; existing file
MODE_APPEND     equ     3               ; create if missing, write at the end

; Origins for ROM_SEEK
SEEK_SET        equ     0
SEEK_CUR        equ     1
SEEK_END        equ     2

; Calls a ROM function:  rom ROM_PRINT
        macro   rom
        moveq   #\1,d0
        trap    #1
        endm

; Note (rmac):
; - Expressions with symbols are evaluated from left to right, without operator
;   precedence: VID_PALETTE+64*4 becomes (VID_PALETTE+64)*4. Put parentheses
;   around what should be computed first: VID_PALETTE+(64*4), SPR_ON|(2<<SPR_PRIO).
;   tools/rmac-precedence.py finds such expressions.
; - Write single-operand FPU instructions with two registers, e.g.
;   "fsin.x fp1,fp1". rmac encodes "fsin.x fp1" as fp1 → fp0.
; - Avoid fmovem.x with data registers: rmac gets the register list wrong
;   (fp0-fp3,-(sp) saves fp4–fp7). Use one fmove.x per register instead.
;   nova68-asm and vasm encode it correctly.
; - ds.d reserves 16 bytes in rmac, not 8: reserve doubles as ds.l n*2.
; - Write FPU constants with a decimal point: rmac encodes fmul.d #27 wrongly, #27.0 right.
; - moveq takes −128…127; rmac (and nova68-asm, like it) turn 128…255 into −128…−1
;   without a word.
