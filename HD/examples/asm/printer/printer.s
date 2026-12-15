; The printer: a page sent to the machine's 9-pin dot matrix printer, ESC/P as an Epson FX takes it,
; printed as a PDF on green-bar paper in /Printouts (see the manual's System: HOST_PRNWRITE and
; HOST_PRNEND).
;
; Build:  rmac -p -m68040 -i../../../../sdk -o printer.n68 printer.s

        include "nova68.i"

ESC             equ     27

        text

start:
        rom     ROM_CLS
        lea     txt_sending,a0
        rom     ROM_PRINT
        lea     page,a0                         ; the page's text and codes
        bsr     send
        lea     curve,a1                        ; a curve, as graphics: ESC K, a byte a column
        moveq   #0,d2
.col:   move.l  d2,d0
        and.w   #15,d0
        lea     wave,a0
        move.b  (a0,d0.w),(a1,d2.w)
        addq.w  #1,d2
        cmp.w   #COLUMNS,d2
        blo.s   .col
        lea     graphics,a0                     ; (ESC K and how many: as bytes, not a text)
        moveq   #4,d1
        bsr     send_bytes
        lea     curve,a0
        move.l  #COLUMNS,d1
        bsr     send_bytes
        lea     page_end,a0
        bsr     send
        move.l  #txt_name,HOST+HOST_ARG0        ; printed: /Printouts/Printer test.pdf
        move.l  #path,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d7
        bmi.s   .failed
        lea     txt_saved,a0
        rom     ROM_PRINT
        lea     path,a0
        rom     ROM_PRINT
        bra.s   .wait
.failed:
        lea     txt_failed,a0
        rom     ROM_PRINT
.wait:  move.w  #180,d7                         ; three seconds, then back
.frame: rom     ROM_WAITVBL
        dbf     d7,.frame
        moveq   #0,d0
        rts

; The text A0 (zero-terminated) to the printer
send:   move.l  a0,a1
.len:   tst.b   (a1)+
        bne.s   .len
        move.l  a1,d1
        sub.l   a0,d1
        subq.l  #1,d1
; D1 bytes at A0 to the printer
send_bytes:
        move.l  a0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        rts

COLUMNS         equ     480

        data

; (a 1 or 0 after ESC W and ESC - may be the digit: a text has no 0 in it before its end)
page:   dc.b    ESC,"@"                                         ; (as it starts)
        dc.b    ESC,"W1",ESC,"E","NOVA 68",ESC,"F",ESC,"W0",13,10
        dc.b    "A page from the machine's dot matrix printer.",13,10,13,10
        dc.b    "  ",ESC,"E","Bold",ESC,"F","        ESC E, ESC F",13,10
        dc.b    "  ",ESC,"4","Italic",ESC,"5","      ESC 4, ESC 5",13,10
        dc.b    "  ",ESC,"-1","Underlined",ESC,"-0","  ESC - 1, ESC - 0",13,10
        dc.b    "  ",ESC,"W1","Wide",ESC,"W0","    ESC W 1, ESC W 0",13,10
        dc.b    "  ",15,"Condensed: 17 characters an inch, 137 to a line",18,13,10
        dc.b    "  ",ESC,"M","Elite: 12 characters an inch",ESC,"P",13,10,13,10
        dc.b    "  Item              Qty     Price",13,10
        dc.b    "  ----------------  ---  --------",13,10
        dc.b    "  Floppy disks       10     49.90",13,10
        dc.b    "  Ribbon, black       2     89.00",13,10
        dc.b    "  Paper, 2000 sheets  1    249.00",13,10,13,10
        dc.b    "  ",0
graphics:
        dc.b    ESC,"K",COLUMNS&$FF,COLUMNS>>8
page_end:
        dc.b    13,10,13,10,"  ",ESC,"E","The end.",ESC,"F",13,10,12,0
wave:   dc.b    $10,$20,$40,$80,$80,$40,$20,$10,$08,$04,$02,$01,$01,$02,$04,$08
txt_name:       dc.b    "Printer test",0
txt_sending:    dc.b    10,"  Printing ...",10,0
txt_saved:      dc.b    10,"  Printed: ",0
txt_failed:     dc.b    10,"  The machine has no printer here.",10,0

        bss

path:   ds.b    256
curve:  ds.b    COLUMNS
