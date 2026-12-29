; Printer: a printout watched as the machine's dot matrix printer prints it, and heard, an app (see
; the manual's Apps).
;
; A printout (a .prn in /Printouts, which the editor's, To Do's and the terminal's printing open
; here) is printed again as it was: the paper comes up out of the printer as far as it is printed,
; the head printing text both ways (graphics left to right, the carriage brought back), and the printer heard (the host
; makes its sound from the same moments: HOST_PRNOPEN, HOST_PRNVIEW). The PDF is in /Printouts
; already; this is to watch. A printout opened waits for Print (the paper chosen first: its PDF
; written again on it); Finish shows it all at once (its last lines), Print prints it again,
; and once printed the wheel, the arrows, Page Up/Down, Home and End pull the paper back to read
; it all (HOST_PRNSCROLL), as does the platen's knob at the printer's side, dragged (it turns as
; the paper goes); Landscape prints the pages turned, sideways (with the paper: PRN_LANDSCAPE),
; Sound turns the sound off and on; Green bar, White and Sheets choose the paper printed on from now
; (HOST_PRNPAPER: kept on the drive), the printout shown on it at once. Which printer it is is chosen
; where an app prints, in Print's sheet (ROM_PRINTASK; with the paper: PRN_24PIN, PRN_LASER), and
; said in the bar: 9 pins print a draft, each dot seen, 24 letter quality, the letters' strokes
; whole, slower and not as loud; a laser printer prints 300 dots an inch, a sheet at a time (its
; sheets the paper: none to choose), letters and pictures smooth and black.
; A printout's pictures are the dots its program sent: where they were made for the other kind of
; printer (Folio's page for pins, shown by the laser printer; its page for the laser printer, on
; pins), the line under it says so, as printing it again from its program does it better.
;
; A preview (Print's sheet, Preview: a .prn in the hidden /system/.preview) is shown all printed at once, from its
; first sheet, to be read through; Print then prints it (HOST_PRNPRINT: a printout in /Printouts as any other).
;
; Build:  rmac -p -m68040 -i../../../sdk -o printer.app printer.s

        include "nova68.i"

PAD             equ     8
BAR_H           equ     32
STATUS_H        equ     18
VIEW_W          equ     600
VIEW_H          equ     228
W               equ     VIEW_W
H               equ     (BAR_H+VIEW_H+STATUS_H)
PATH            equ     200
SOUND_RATE      equ     44100
KEY_PAGEUP      equ     $4B
KEY_PAGEDOWN    equ     $4E
KEY_HOME        equ     $4A
KEY_END         equ     $4D
LINE            equ     12                      ; (1/72 inch: a line of text, the wheel's step)
PAGE            equ     144                     ; (… and Page Up/Down's, two inches)
SEG_X           equ     180                     ; the paper: Green bar, White, Sheets
SEG_W           equ     62
HEAD_X          equ     370                     ; which printer it is: 9 pins, 24 pins (a laser printer's name: in the paper's place)
LAND_X          equ     512                     ; Landscape (a box to tick: in the window in
LAND_W          equ     86                      ; Phosphor's letters too)
KNOB_X          equ     VIEW_W-56               ; the knob (pressed there and dragged: the paper turned)
KNOB_Y          equ     BAR_H+116                ; (Printout.KnobPlace: its top, at this size)

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    PRN_SOUND+16
        dc.l    types
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPK_TOOLS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_CLOSE,d0
        beq     quiet
        cmp.l   #EV_LEAVE,d0
        beq     quiet
        cmp.l   #EV_OPEN,d0
        beq     open
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_KEY,d0
        beq     key
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   bsr     setting
        move.w  #1,sound
        clr.b   path
        clr.w   printing
        clr.w   loaded
        bra     none

; A printout given to it (D1 its path): ready, its paper to choose, printed when Print is pressed
file:   move.l  d1,a0
        lea     path,a1
        bsr     copy_str
        bsr     setting                         ; (the printer: as Print's sheet chose it for this printout)
        bsr     load
        bra     redraw

; The printer as it is set (HOST_PRNPAPER): its paper, upright or sideways, and which it is (chosen in
; Print's sheet, where an app prints)
setting:
        movem.l d0-d1,-(sp)
        move.l  #-1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bpl.s   .paper
        moveq   #0,d0
.paper: move.w  d0,d1
        and.w   #15,d1
        move.w  d1,paper
        lsr.w   #4,d0
        move.w  d0,d1
        and.w   #1,d1
        move.w  d1,landscape
        lsr.w   #1,d0
        and.w   #3,d0
        move.w  d0,head
        movem.l (sp)+,d0-d1
        rts

; The printout (path) opened as the printer prints it now (its paper, upright or sideways), waiting
load:   move.l  d0,-(sp)
        bsr     stop_sound
        move.l  #path,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_PRNOPEN,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .fail
        move.l  d0,length
        move.w  #1,loaded
        move.w  #1,ready
        clr.w   printing
        clr.l   back
        clr.l   now
        bsr     is_preview
        beq.s   .done
        clr.w   ready                           ; a preview: all of it at once, its first sheet's top in sight
        move.l  length,now
        move.l  #$100000,HOST+HOST_ARG0
        move.l  #(VIEW_W<<16)|VIEW_H,HOST+HOST_ARG1
        move.l  now,HOST+HOST_ARG2
        move.l  #HOST_PRNSCROLL,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .done
        move.l  d0,back
.done:  move.l  (sp)+,d0
        rts
.fail:  clr.w   loaded
        clr.w   ready
        move.l  (sp)+,d0
        rts

; Is the printout (path) a preview, not printed yet? → Z clear if it is
is_preview:
        movem.l d0/a0-a1,-(sp)
        lea     path,a0
        lea     txt_previews,a1
.each:  move.b  (a1)+,d0
        beq.s   .is
        cmp.b   (a0)+,d0
        beq.s   .each
        moveq   #0,d0
        bra.s   .done
.is:    moveq   #1,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The window closed, or NovaOS making way: its sound stopped
quiet:  bsr     stop_sound
        bra     none

; ── Printing ────────────────────────────────────────────────────────────────

; The printout (path) from its start: its sound playing (if it is wanted), the clock from now
start:  movem.l d0-d1/a0,-(sp)
        bsr     stop_sound
        move.l  #path,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        tst.w   sound
        beq.s   .open
        lea     room,a0
        move.l  a0,HOST+HOST_ARG1
.open:  move.l  #HOST_PRNOPEN,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .fail
        move.l  d0,length
        move.w  #1,loaded
        move.w  #1,printing
        clr.w   ready
        clr.l   back
        clr.l   now
        move.l  SYS+SYS_FRAME_COUNT,started
        tst.w   sound
        beq.s   .done
        lea     room,a0                         ; its sound: the stream, as a song the host plays
        moveq   #0,d1
        rom     ROM_MUSICPLAY
        tst.l   d0
        bmi.s   .done
        move.w  #1,playing
        bra.s   .done
.fail:  clr.w   loaded
        clr.w   printing
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Its sound stopped, if it plays
stop_sound:
        tst.w   playing
        beq.s   .done
        clr.w   playing
        move.l  d0,-(sp)                        ; (the ROM's call takes D0: kept, the end's moment in it)
        rom     ROM_MUSICSTOP
        move.l  (sp)+,d0
.done:  rts

; Each frame while it prints: the moment (the sound's, or the frames since it started), drawn again
tick:   tst.w   turning                         ; the knob dragged: the paper with it
        beq.s   .print
        btst    #0,INP+INP_MOUSE_BTN+1
        bne.s   .turn
        clr.w   turning
        bra     none
.turn:  move.w  INP+INP_MOUSE_Y,d1
        move.w  d1,d0
        sub.w   turned_y,d0
        beq     none
        move.w  d1,turned_y
        ext.l   d0                              ; (its rim: some 2/72 inch a pixel)
        add.l   d0,d0
        add.l   back,d0
        bra     pull
.print: tst.w   printing
        beq     none
        tst.w   playing
        beq.s   .frames
        move.l  room+4,HOST+HOST_ARG0           ; (the sound's handle, in its header)
        move.l  #HOST_SOUNDPOS,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .end
        mulu.l  #1000,d0
        divu.l  #SOUND_RATE,d0
        bra.s   .at
.frames:
        move.l  SYS+SYS_FRAME_COUNT,d0
        sub.l   started,d0
        mulu.l  #1000,d0
        divu.l  #60,d0
.at:    cmp.l   length,d0
        blo.s   .set
.end:   move.l  length,d0                       ; the end: all of it, and quiet
        clr.w   printing
        bsr     stop_sound
.set:   move.l  d0,now
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   moveq   #0,d1                           ; the bar: Again, Finish, Sound; the sheet at the right
        moveq   #0,d2
        move.l  #W,d3
        moveq   #BAR_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #2,d7
.btn:   bsr     button_place                    ; → D1 … D4, A0
        moveq   #0,d5
        cmp.w   #2,d7
        beq.s   .check
        rom     ROM_GUIBUTTON
        bra.s   .next
.check: move.w  sound,d5
        addq.l  #5,d2                           ; (its box, 12 high, level with the buttons' middles)
        rom     ROM_GUICHECKBOX
.next:  dbf     d7,.btn
        move.l  #SEG_X,d1                       ; the paper (a laser printer has its sheets: none to choose)
        cmp.w   #2,head
        bhs.s   .pwhich
        lea     txt_papers,a0
        moveq   #5,d2
        moveq   #SEG_W,d3
        moveq   #22,d4
        moveq   #0,d5
        move.w  paper,d5
        rom     ROM_GUISEGMENTS
        move.l  #HEAD_X+4,d1
.pwhich:
        lea     txt_heads,a0                    ; which printer it is (chosen in Print's sheet): its name
        move.w  head,d0
        beq.s   .pnamed
.pskip: tst.b   (a0)+
        bne.s   .pskip
        subq.w  #1,d0
        bne.s   .pskip
.pnamed:
        moveq   #11,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  #LAND_X,d1                      ; Landscape
        moveq   #10,d2
        moveq   #LAND_W,d3
        moveq   #22,d4
        moveq   #0,d5
        move.w  landscape,d5
        lea     txt_landscape,a0
        rom     ROM_GUICHECKBOX
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        move.l  #W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        tst.w   loaded
        beq.s   .empty
        moveq   #0,d1                           ; the printer, drawn by the host into the canvas
        rom     ROM_GFXCANVASGET
        move.l  d0,a0
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,d6                           ; (its bytes a line)
        mulu.l  #BAR_H,d0
        add.l   d0,a0
        move.l  a0,HOST+HOST_ARG0
        move.l  #(VIEW_W<<16)|VIEW_H,HOST+HOST_ARG1
        move.l  now,HOST+HOST_ARG2
        move.l  d6,HOST+HOST_ARG3
        move.l  #HOST_PRNVIEW,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .status
        btst    #14,d0                          ; (its pictures made for another kind of printer)
        sne     other
        btst    #13,d0                          ; (… a colour laser printer's toners, on one with black alone)
        sne     other+1
        swap    d0
        and.l   #$7FFF,d0
        move.l  d0,sheet
        bra.s   .status
.empty: moveq   #0,d1                           ; nothing yet: how to print
        move.l  #BAR_H,d2
        move.l  #W,d3
        move.l  #VIEW_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        lea     txt_hint1,a0
        moveq   #PAD*2,d1
        move.l  #BAR_H+40,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        lea     txt_hint2,a0
        move.l  #BAR_H+60,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_hint3,a0
        move.l  #BAR_H+76,d2
        rom     ROM_GFXTEXT
.status:
        bsr     draw_status
        bra     none

; Button D7 (0 Again, 1 Finish, 2 Sound) → D1 … D4 its place, A0 its label
button_place:
        lea     buttons,a0
        move.w  d7,d0
        lsl.w   #3,d0
        moveq   #0,d1
        move.w  (a0,d0.w),d1
        moveq   #5,d2
        moveq   #0,d3
        move.w  2(a0,d0.w),d3
        moveq   #22,d4
        move.l  4(a0,d0.w),a0
        rts

; Under it: what it prints, and how far
draw_status:
        moveq   #0,d1
        move.l  #H-STATUS_H,d2
        move.l  #W,d3
        moveq   #STATUS_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        lea     line_buf,a1
        tst.w   loaded
        beq     .say
        lea     txt_printing,a0
        tst.w   printing
        bne.s   .what
        tst.b   other                           ; made for another kind of printer than the one chosen:
        beq.s   .ours                           ; said, as the program that printed it does it better
        lea     txt_forcolour,a0
        tst.b   other+1
        bne.s   .other
        lea     txt_forpins,a0
        cmp.w   #2,head
        bhs.s   .other
        lea     txt_forlaser,a0
.other: bsr     copy_str
        bra     .say
.ours:  bsr     is_preview                      ; a preview: its name alone
        beq.s   .made
        lea     txt_preview,a0
        bsr     copy_str
        lea     path+PREVIEWS,a0
        bra.s   .named
.made:  lea     txt_printed,a0
        tst.w   ready
        beq.s   .what
        lea     txt_ready,a0
        cmp.w   #2,head                         ; (a laser printer: no paper to choose)
        blo.s   .what
        lea     txt_readyl,a0
.what:  bsr     copy_str
        lea     path,a0
.named: bsr     copy_str
        lea     txt_sheet,a0
        bsr     copy_str
        move.l  sheet,d0
        bsr     put_num
.say:   clr.b   (a1)
        lea     line_buf,a0
        moveq   #PAD,d1
        move.l  #H-STATUS_H+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; ── Pressed ─────────────────────────────────────────────────────────────────

press:  move.l  d1,d5
        move.l  d2,d6
        moveq   #2,d7
.btn:   bsr     button_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .hit
        dbf     d7,.btn
        cmp.w   #2,head                         ; (a laser printer: its sheets)
        bhs.s   .noseg
        moveq   #2,d7                           ; the paper: chosen, the printout shown on it
.seg:   move.l  d7,d1
        mulu.w  #SEG_W,d1
        add.l   #SEG_X,d1
        moveq   #5,d2
        moveq   #SEG_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .paper
        dbf     d7,.seg
.noseg: move.l  #LAND_X,d1                      ; Landscape: turned, or upright again
        moveq   #5,d2
        moveq   #LAND_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .land
        cmp.l   #KNOB_X,d5                      ; the knob: dragged, once it is printed
        blo     none
        cmp.l   #KNOB_Y,d6
        blo     none
        tst.w   loaded
        beq     none
        tst.w   printing
        bne     none
        move.w  #1,turning
        move.w  INP+INP_MOUSE_Y,turned_y
        bra     none
.land:  eor.w   #1,landscape
        bra.s   .chosen
.paper: move.w  d7,paper
.chosen:
        moveq   #0,d0                           ; the paper, upright or sideways, and the head, for the printer …
        move.w  head,d0
        add.w   d0,d0
        or.w    landscape,d0
        lsl.w   #4,d0
        or.w    paper,d0
        move.l  d0,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        tst.b   path                            ; … and the printout opened again on it
        beq     redraw
        tst.w   loaded
        beq     redraw
        bsr     load
        bra     redraw
.hit:   tst.w   d7
        bne.s   .notagain
        tst.b   path                            ; Print: from its start
        beq     none
        bsr     is_preview                      ; (a preview: printed now, for the first time)
        beq.s   .again
        move.l  #path,HOST+HOST_ARG0
        move.l  #new_path,HOST+HOST_ARG1
        move.l  #HOST_PRNPRINT,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     none
        lea     new_path,a0
        lea     path,a1
        bsr     copy_str
.again:
        bsr     start
        bra     redraw
.notagain:
        cmp.w   #1,d7
        bne.s   .sound
        tst.w   loaded                          ; Finish: all of it at once
        beq     none
        clr.w   ready
        move.l  length,now
        clr.w   printing
        bsr     stop_sound
        bra     redraw
.sound: eor.w   #1,sound                        ; Sound: off (now quiet), or on from the next
        tst.w   sound
        bne     redraw
        tst.w   playing
        beq     redraw
        move.l  now,d0                          ; (the clock goes on from the frames)
        mulu.l  #60,d0
        divu.l  #1000,d0
        move.l  SYS+SYS_FRAME_COUNT,d1
        sub.l   d0,d1
        move.l  d1,started
        bsr     stop_sound
        bra     redraw

; ── The paper pulled back ───────────────────────────────────────────────────

; The wheel (D1 steps, down > 0): up pulls the paper back to what was printed before, down brings
; it on again
wheel:  muls.w  #LINE,d1
        move.l  back,d0
        sub.l   d1,d0
        bra.s   pull

; Up, Down, Page Up, Page Down, Home (its start), End (its end)
key:    tst.l   d1
        bne     none
        move.l  back,d0
        cmp.w   #KEY_UP,d2
        bne.s   .notup
        add.l   #LINE,d0
        bra.s   pull
.notup: cmp.w   #KEY_DOWN,d2
        bne.s   .notdown
        sub.l   #LINE,d0
        bra.s   pull
.notdown:
        cmp.w   #KEY_PAGEUP,d2
        bne.s   .notpgup
        add.l   #PAGE,d0
        bra.s   pull
.notpgup:
        cmp.w   #KEY_PAGEDOWN,d2
        bne.s   .notpgdn
        sub.l   #PAGE,d0
        bra.s   pull
.notpgdn:
        cmp.w   #KEY_HOME,d2
        bne.s   .nothome
        move.l  #$100000,d0
        bra.s   pull
.nothome:
        cmp.w   #KEY_END,d2
        bne     none
        moveq   #0,d0

; The paper pulled back D0 (1/72 inch; the host keeps it within the paper), once it is printed
pull:   tst.w   loaded
        beq     none
        tst.w   printing
        bne     none
        tst.l   d0
        bpl.s   .ok
        moveq   #0,d0
.ok:    move.l  d0,HOST+HOST_ARG0
        move.l  #(VIEW_W<<16)|VIEW_H,HOST+HOST_ARG1
        move.l  now,HOST+HOST_ARG2
        move.l  #HOST_PRNSCROLL,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     none
        cmp.l   back,d0
        beq     none
        move.l  d0,back
        bra     redraw

; ── Small things ────────────────────────────────────────────────────────────

; The number D0 (unsigned) at A1, A1 after it
put_num:
        movem.l d0-d2/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        tst.l   d0
        bne.s   .digit
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        movem.l (sp)+,d0-d2/a0
        rts

; The text A0 into A1, A1 left at its 0
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

        data

; Its buttons: x.w, width.w, label.l (Sound a box to tick)
buttons:
        dc.w    PAD,48
        dc.l    txt_again
        dc.w    PAD+52,52
        dc.l    txt_finish
        dc.w    PAD+110,62
        dc.l    txt_sound

title:          dc.b    "Printer",0
types:          dc.b    "prn",0,0
txt_again:      dc.b    "Print",0
txt_finish:     dc.b    "Finish",0
txt_sound:      dc.b    "Sound",0
txt_landscape:  dc.b    "Landscape",0
txt_papers:     dc.b    "Green bar",0,"White",0,"Sheets",0,0
txt_heads:      dc.b    "9 pins",0,"24 pins",0,"Laser printer",0,"Colour laser printer",0,0
txt_printing:   dc.b    "Printing ",0
txt_printed:    dc.b    "Printed ",0
txt_ready:      dc.b    "Ready (choose the paper, then Print): ",0
txt_readyl:     dc.b    "Ready (Print prints it): ",0
txt_preview:    dc.b    "Preview, not printed yet (Print prints it): ",0
txt_previews:   dc.b    "/system/.preview/",0
PREVIEWS        equ     17                      ; (that long)
txt_sheet:      dc.b    "  -  sheet ",0
txt_forpins:    dc.b    "Made for pins: print it again from its app to have the laser printer's dots",0
txt_forlaser:   dc.b    "Made for the laser printer: print it again from its app to have the pins' dots",0
txt_forcolour:  dc.b    "Made for the colour laser printer: its colours are greys on this one",0
txt_hint1:      dc.b    "Nothing printed yet",0
txt_hint2:      dc.b    "Print from the editor or To Do (File > Print), the terminal (lpr),",0
txt_hint3:      dc.b    "or open a printout (.prn) in /Printouts to watch it printed again.",0
        even
icon_pic:       incbin  "printer_icon.bin"

        bss

length:         ds.l    1                       ; how long it takes (ms)
now:            ds.l    1                       ; the moment shown (ms)
started:        ds.l    1                       ; (the frame it started at, without its sound)
sheet:          ds.l    1
sound:          ds.w    1                       ; heard (1) or not
ready:          ds.w    1                       ; opened, waiting for Print
back:           ds.l    1                       ; the paper pulled back (1/72 inch)
landscape:      ds.w    1                       ; printed sideways (1) or upright
head:           ds.w    1                       ; its head: 9 pins (0), 24 (1), a laser printer (2) or a colour laser printer (3)
turning:        ds.w    1                       ; the knob dragged …
turned_y:       ds.w    1                       ; … the pointer's y where it was
paper:          ds.w    1                       ; the paper (HOST_PRNPAPER's)
playing:        ds.w    1                       ; its sound playing now
printing:       ds.w    1
loaded:         ds.w    1
other:          ds.w    1                       ; its pictures were made for another kind of printer (HOST_PRNVIEW's $4000); its second
                                                ;   byte: a colour laser printer's toners, on one with black alone ($2000)
path:           ds.b    PATH
new_path:       ds.b    256                     ; … a preview's, once it is printed
num_buf:        ds.b    16
line_buf:       ds.b    PATH+64
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here (its sound's header and ring)
