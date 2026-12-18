; Testing: routines with their tests beside them, as comments above their labels (the manual's Testing
; routines). The assembler reads them as comments; the editor runs them.
;
;   Cmd+T (Build → Run Tests)   runs them all, each told in the messages, with its cycles
;   Cmd+S                       runs them too, quietly: the status bar turns green, or red
;   Shift+Cmd+T                 follows the test at the caret in the debugger
;
; Things to try:
;   - Change #'a'-'A' in upper to #'a'-'B' and save: the status bar turns red, and the messages say
;     what upper made instead ("NPWB 68!", not "NOVA 68!"); a click goes to the test.
;   - clamp's .high is faded: no test gives clamp more than 100, so no test has run it (the program
;     does, when it runs). Add  ; test: d0=250 => d0=100  above clamp, save, and it lights up.
;   - Give upper ds.b(8) instead of ds.b(9): the test says it wrote past the end of the memory given.
;   - Make strlen slower (a nop in its loop): its cycles<=… fails.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o testing.n68 testing.s
; Tests:  dotnet run --project ../../../../src/Nova68.Asm -- --test testing.s

        include "nova68.i"

; Each test asks this of its routine: d2–d7 and a2–a6 given back as they were (d0, d1, a0 and a1 are
; for the routines to use)
; tests keep: d2-d7/a2-a6

; The program is run to ready before the tests: square reads a table that make_squares makes first
; tests from: ready

        text

start:  bsr     make_squares
ready:  rom     ROM_CLS
        lea     t_title,a0
        rom     ROM_PRINT

        lea     t_strlen,a0             ; strlen("Nova 68 tests itself") = 20
        rom     ROM_PRINT
        lea     sample,a0
        bsr     strlen
        bsr     print_d0

        lea     t_upper,a0              ; upper: NOVA 68 TESTS ITSELF
        rom     ROM_PRINT
        lea     sample,a0
        lea     buffer,a1
        bsr     upper
        lea     buffer,a0
        rom     ROM_PRINT
        bsr     newline

        lea     t_clamp,a0              ; clamp(250) = 100
        rom     ROM_PRINT
        move.l  #250,d0
        bsr     clamp
        bsr     print_d0

        lea     t_square,a0             ; square(12) = 144
        rom     ROM_PRINT
        moveq   #12,d0
        bsr     square
        bsr     print_d0

        lea     t_todec,a0              ; todec(31415) = "31415"
        rom     ROM_PRINT
        move.l  #31415,d0
        lea     buffer,a0
        bsr     todec
        lea     buffer,a0
        rom     ROM_PRINT
        lea     t_quote,a0
        rom     ROM_PRINT

        lea     t_isdigit,a0            ; isdigit('7'): yes
        rom     ROM_PRINT
        moveq   #'7',d0
        bsr     isdigit
        lea     t_yes,a0
        bcs.s   .said
        lea     t_no,a0
.said:  rom     ROM_PRINT

        lea     t_end,a0
        rom     ROM_PRINT
        lea     INP,a5
.wait:  rom     ROM_WAITVBL             ; until Esc is pressed
        move.l  INP_KEY(a5),d0
        cmp.l   #INP_PRESSED|$29,d0
        bne.s   .wait
        moveq   #0,d0
        rts

print_d0:
        move.l  d0,d1
        rom     ROM_PRINTDEC
newline:
        lea     t_newline,a0
        rom     ROM_PRINT
        rts

; ── The routines and their tests ─────────────────────────────────────────────

; The length of a text: A0 = it (ending with 0) → D0 = its letters, A0 as it was
; test: a0="hello" => d0=5
; test: a0="" => d0=0
; test: a0="Nova 68" => d0=7 a0=a0 cycles<=120
strlen: move.l  a0,a1
.next:  tst.b   (a1)+
        bne.s   .next
        move.l  a1,d0
        sub.l   a0,d0
        subq.l  #1,d0                   ; (not its 0)
        rts

; A text in capitals: A0 = it, A1 = where it goes (as long, its 0 too); only a–z change
; test: a0="Nova 68!" a1=ds.b(9) => (a1)="NOVA 68!"
; test: a0="" a1=ds.b(1) => (a1)=""
upper:  move.b  (a0)+,d0
        cmp.b   #'a',d0
        blo.s   .put
        cmp.b   #'z',d0
        bhi.s   .put
        sub.b   #'a'-'A',d0
.put:   move.b  d0,(a1)+
        bne.s   upper                   ; (until its 0 is put)
        rts

; A number kept to 0–100: D0 = it → D0
; test: d0=50 => d0=50
; test: d0=-7 => d0=0
; test: d0=100 => d0=100
clamp:  tst.l   d0
        bpl.s   .positive
        moveq   #0,d0
        rts
.positive:
        cmp.l   #100,d0
        ble.s   .done
.high:  moveq   #100,d0                 ; (no test gives it more than 100: faded in the editor)
.done:  rts

; A number squared, from the table make_squares made: D0 = 0–255 → D0
; test: d0=12 => d0=144
; test: d0=255 => d0=65025
square: and.l   #255,d0
        lsl.w   #2,d0
        lea     squares,a0
        move.l  (a0,d0.w),d0
        rts

; A number as decimal text: D0 = 0–65535, A0 = where (6 bytes) → the text there, ending with 0
; test: d0=31415 a0=ds.b(6) => (a0)="31415" a0=a0
; test: d0=0 a0=ds.b(6) => (a0)="0"
; test: d0=65535 a0=ds.b(6) => (a0)="65535"
todec:  and.l   #$FFFF,d0
        moveq   #0,d1                   ; (the digits, on the stack)
.split: divu.w  #10,d0
        swap    d0                      ; the remainder: the last digit
        add.w   #'0',d0
        move.w  d0,-(sp)
        addq.w  #1,d1
        clr.w   d0
        swap    d0                      ; the rest of the number, 0 when it is done
        bne.s   .split
        move.l  a0,a1
.put:   move.w  (sp)+,d0
        move.b  d0,(a1)+
        subq.w  #1,d1
        bne.s   .put
        clr.b   (a1)
        rts

; Whether a letter is a digit: D0 = it → C set if it is 0–9
; test: d0='7' => c=1
; test: d0='x' => c=0
; test: d0='/' => c=0
isdigit:
        cmp.b   #'0',d0
        blo.s   .not
        cmp.b   #'9'+1,d0               ; (C set if it is below ':', after '9')
        rts
.not:   andi.b  #%11111110,ccr
        rts

; The table of squares square reads (no test: it is run before them, as the program starts)
make_squares:
        lea     squares,a0
        moveq   #0,d0
.next:  move.l  d0,d1
        mulu.w  d1,d1
        move.l  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #256,d0
        bne.s   .next
        rts

        data

t_title:        dc.b    10,"  Routines with their tests beside them (Cmd+T runs them)",10,10,0
t_strlen:       dc.b    "  strlen(",34,"Nova 68 tests itself",34,") = ",0
t_upper:        dc.b    "  upper: ",0
t_clamp:        dc.b    "  clamp(250) = ",0
t_square:       dc.b    "  square(12) = ",0
t_todec:        dc.b    "  todec(31415) = ",34,0
t_quote:        dc.b    34,10,0
t_isdigit:      dc.b    "  isdigit('7'): ",0
t_yes:          dc.b    "yes",10,0
t_no:           dc.b    "no",10,0
t_end:          dc.b    10,"  Esc ends it.",10,0
t_newline:      dc.b    10,0
sample:         dc.b    "Nova 68 tests itself",0

        bss

buffer:         ds.b    32
        even
squares:        ds.l    256
