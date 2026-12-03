; Nova 68 – definitioner för program.
;
;       include "nova68.i"
;
; Bygg ett program med:  rmac -p -m68040 -i<sdk> -o prog.n68 prog.s
;   (eller vasmm68k_mot -Ftos -m68040 -quiet -I<sdk> -o prog.n68 prog.s)
;
; Källkoden ska fungera i både rmac och vasm: makron som "macro namn" … "endm",
; sektioner med text, data och bss, och inga lokala etiketter som heter som
; storleksändelser (.b, .w, .l, .s) eller korta registernamn (.r, .x).
; Se docs/rom.md för API:t och docs/registers.md för hårdvaran.

        include "hardware.i"

; --- System-ROM:ens API: funktionsnummer i D0, sedan TRAP #1 ----------------

ROM_VERSION     equ     0               ; → D0 = version
ROM_PUTCHAR     equ     1               ; D1 = Unicode-tecken
ROM_PRINT       equ     2               ; A0 = UTF-8-sträng, nollavslutad
ROM_LOCATE      equ     3               ; D1 = kolumn, D2 = rad
ROM_CLS         equ     4
ROM_SETCOLOR    equ     5               ; D1 = textfärg, D2 = bakgrundsfärg
ROM_WAITVBL     equ     6               ; → D0 = vblank-räknaren
ROM_PRINTHEX    equ     7               ; D1 = värde, D2 = antal siffror 1–8
ROM_PRINTDEC    equ     8               ; D1 = tal med tecken
ROM_GETCURSOR   equ     9               ; → D0 = kolumn << 16 | rad
ROM_SETVBLHOOK  equ     10              ; A0 = rutin (avslutas med RTS) eller 0
ROM_OPEN        equ     11              ; A0 = sökväg, D1 = läge → D0 = handtag eller fel
ROM_CLOSE       equ     12              ; D1 = handtag
ROM_READ        equ     13              ; D1 = handtag, A0 = buffert, D2 = längd → D0 = antal byte
ROM_WRITE       equ     14              ; D1 = handtag, A0 = buffert, D2 = längd → D0 = antal byte
ROM_SEEK        equ     15              ; D1 = handtag, D2 = position, D3 = varifrån → D0 = position
ROM_EXIT        equ     16              ; D1 = slutkod
ROM_LOAD        equ     17              ; A0 = sökväg, A1 = buffert, D1 = högst så många byte → D0 = antal eller fel
ROM_MUSICPLAY   equ     18              ; A0 = .n68s-låt i RAM, D1 ≠ 0: börja om vid slutet → D0 = 0 eller fel
ROM_MUSICSTOP   equ     19
ROM_MUSICPOS    equ     20              ; → D0 = −1 om ingen låt spelar, annars plats << 16 | rad

; Lägen för ROM_OPEN
MODE_READ       equ     0
MODE_WRITE      equ     1               ; skapa eller töm
MODE_READWRITE  equ     2               ; befintlig fil
MODE_APPEND     equ     3               ; skapa om den saknas, skriv i slutet

; Varifrån för ROM_SEEK
SEEK_SET        equ     0
SEEK_CUR        equ     1
SEEK_END        equ     2

; Anropar en ROM-funktion:  rom ROM_PRINT
        macro   rom
        moveq   #\1,d0
        trap    #1
        endm

; Obs (rmac):
; - Uttryck med symboler räknas från vänster till höger, utan operatorprioritet:
;   VID_PALETTE+64*4 blir (VID_PALETTE+64)*4. Sätt parenteser runt det som ska
;   räknas först: VID_PALETTE+(64*4), SPR_ON|(2<<SPR_PRIO). tools/rmac-precedence.py
;   hittar sådana uttryck.
; - Skriv FPU-instruktioner med en operand med två register, t.ex.
;   "fsin.x fp1,fp1". rmac kodar "fsin.x fp1" som fp1 → fp0.
