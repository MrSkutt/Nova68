; whole.s — a picture alone on the whole screen, in all its colours: the video chip's mode 7, 640 × 360 with three
; bytes a pixel, for as long as it is looked at; then the screen is NovaOS's again. NovaOS shows a picture's window
; so with F, Solid what it has made, Paint the file it has open and Show its slides.
;
;  Included in a program's code; it needs hardware.i and nova68.i, and has its variables in the BSS itself.
;
;    whole_show   A0 = the picture's pixels, four bytes each (red, green, blue, how much of it is there: what is not
;                 is black), row by row. D0 × D1 = its size, 4096 wide at most. A1 = WHOLE_ROOM + 4 × D0 bytes to
;                 work in, on an even address. D2 = 0: as large as there is room for, smoothly; 1: whole times
;                 larger, its pixels squares, if there is room for twice at least.
;                 One more than twice as large as it is shown is made half as large first, where it is, once
;                 or more: its pixels are not the same after it. (1280 × 720 is not.)
;                 Back when a key or the mouse's button has been pressed and let go; what was typed until then is gone.
;                 The program draws its window again after it.
;
;    whole_on, whole_off, whole_frame   for a program that has more than one to show (Show): the screen its own, given
;                 back, and the frame waited for.

WHOLE_W         equ     640
WHOLE_H         equ     360
WHOLE_COLS      equ     WHOLE_W*WHOLE_H*3+4     ; (after it: for each column the two it is between, bytes away, and how
WHOLE_LINE      equ     WHOLE_COLS+(WHOLE_W*6)  ;   far, of 256, a word each; and a row of the picture)
WHOLE_ROOM      equ     WHOLE_LINE+16

whole_show:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,whole_rgb
        move.l  a1,whole_mem
        movem.l d0-d1,whole_pw
        move.w  d2,whole_squares
        tst.l   d0
        beq     .out
        tst.l   d1
        beq     .out
        move.l  #WHOLE_COLS/4-1,d3              ; black where the picture is not
.clear: clr.l   (a1)+
        subq.l  #1,d3
        bpl.s   .clear
        tst.w   d2
        beq.s   .smooth
        move.l  #WHOLE_W,d2                     ; whole times larger, if it is small enough
        divu.l  d0,d2
        move.l  #WHOLE_H,d3
        divu.l  d1,d3
        cmp.l   d3,d2
        bls.s   .times
        move.l  d3,d2
.times: cmp.l   #2,d2                           ; (not twice: smoothly, as any other)
        blo.s   .large
        move.l  d2,d3
        mulu.l  d0,d2
        mulu.l  d1,d3
        bra.s   .sized
.large: clr.w   whole_squares
.smooth:
        move.l  #WHOLE_W,d2                     ; as large as there is room for: D2 × D3
        move.l  d2,d3
        mulu.l  d1,d3
        divu.l  d0,d3
        cmp.l   #WHOLE_H,d3
        bls.s   .sized
        move.l  #WHOLE_H,d3
        move.l  d3,d2
        mulu.l  d0,d2
        divu.l  d1,d2
.sized: tst.l   d2                              ; (a line's height, or width, at least)
        bne.s   .wide
        moveq   #1,d2
.wide:  tst.l   d3
        bne.s   .high
        moveq   #1,d3
.high:  movem.l d2-d3,whole_sw
        bsr     .halve
        movem.l whole_sw,d2-d3
        move.l  whole_pw,d0
        swap    d0
        divu.l  d2,d0
        move.l  d0,whole_dx
        move.l  whole_ph,d0
        swap    d0
        divu.l  d3,d0
        move.l  d0,whole_dy
        move.l  #WHOLE_H,d0
        sub.l   d3,d0
        lsr.l   #1,d0
        mulu.l  #WHOLE_W,d0
        move.l  #WHOLE_W,d1
        sub.l   d2,d1
        lsr.l   #1,d1
        add.l   d1,d0
        move.l  d0,a3
        add.l   d0,a3
        add.l   d0,a3
        add.l   whole_mem,a3                    ; A3 where its first pixel goes
        move.l  whole_mem,a2                    ; the columns, once
        add.l   #WHOLE_COLS,a2
        moveq   #0,d7
.column:
        move.l  whole_dx,d0
        move.l  whole_pw,d1
        bsr     .between
        lsl.l   #2,d0
        lsl.l   #2,d1
        move.w  d0,(a2)+
        move.w  d1,(a2)+
        move.w  d2,(a2)+
        addq.l  #1,d7
        cmp.l   whole_sw,d7
        blo.s   .column
        moveq   #0,d7
.row:   move.l  d7,-(sp)
        move.l  whole_dy,d0                     ; the two rows it is between, and how far (D2 of 256)
        move.l  whole_ph,d1
        bsr     .between
        move.l  whole_pw,d3
        lsl.l   #2,d3
        mulu.l  d3,d0
        mulu.l  d3,d1
        move.l  whole_rgb,a0
        lea     (a0,d1.l),a1
        add.l   d0,a0
        move.l  #$00FF00FF,d7
        tst.w   d2
        beq.s   .one
        move.l  whole_mem,a2                    ; … mixed
        add.l   #WHOLE_LINE,a2
        move.l  a2,a6
        move.l  whole_pw,d3
        subq.w  #1,d3
.mixed: move.l  (a0)+,d0
        move.l  (a1)+,d1
        bsr     .mix
        move.l  d0,(a6)+
        dbf     d3,.mixed
        move.l  a2,a0
.one:   move.l  whole_mem,a2
        add.l   #WHOLE_COLS,a2
        move.l  a3,a4
        move.l  whole_sw,d3
        subq.w  #1,d3
.pixel: moveq   #0,d0
        move.w  (a2)+,d0
        move.l  (a0,d0.l),d0
        moveq   #0,d1
        move.w  (a2)+,d1
        move.l  (a0,d1.l),d1
        move.w  (a2)+,d2
        bsr     .mix
        cmp.b   #255,d0                         ; (not all of it there: over black)
        beq.s   .there
        moveq   #0,d5
        move.b  d0,d5
        moveq   #2,d4
.less:  rol.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        mulu.w  d5,d1
        divu.w  #255,d1
        move.b  d1,(a4)+
        dbf     d4,.less
        bra.s   .pnext
.there: rol.l   #8,d0
        move.b  d0,(a4)+
        rol.l   #8,d0
        move.b  d0,(a4)+
        rol.l   #8,d0
        move.b  d0,(a4)+
.pnext: dbf     d3,.pixel
        lea     WHOLE_W*3(a3),a3
        move.l  (sp)+,d7
        addq.l  #1,d7
        cmp.l   whole_sh,d7
        blo     .row
        move.l  whole_mem,a0
        bsr     whole_on
        moveq   #1,d6                           ; the button let go first; a key, or the button: enough
.wait:  bsr     whole_frame
        bsr     whole_drain
        bne.s   .enough
        move.w  INP+INP_MOUSE_CLICKS,d0
        and.w   #3,d0
        bne.s   .enough
        move.w  INP+INP_MOUSE_BTN,d0
        and.w   #3,d0
        beq.s   .up
        tst.w   d6
        bne.s   .wait
        bra.s   .enough
.up:    moveq   #0,d6
        bra.s   .wait
.enough:
        bsr     whole_off
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts
; Half as large, four pixels to one, while it is more than twice as large as it is shown: none of it is passed over
.halve: move.l  whole_sw,d0
        add.l   d0,d0
        cmp.l   whole_pw,d0
        bhs     .halved
        move.l  whole_sh,d0
        add.l   d0,d0
        cmp.l   whole_ph,d0
        bhs     .halved
        move.l  #$00FF00FF,d7
        move.l  whole_rgb,a0                    ; from these two rows (A0, A1) …
        move.l  a0,a2                           ; … to here
        move.l  whole_ph,d6
        lsr.l   #1,d6
.hrow:  move.l  whole_pw,d0
        lsl.l   #2,d0
        lea     (a0,d0.l),a1
        lea     (a1,d0.l),a4                    ; the next two
        move.l  whole_pw,d5
        lsr.l   #1,d5
.hpixel:
        moveq   #0,d2                           ; two of the four at a time, sixteen bits each
        moveq   #0,d3
        move.l  (a0)+,d0
        bsr.s   .hadd
        move.l  (a0)+,d0
        bsr.s   .hadd
        move.l  (a1)+,d0
        bsr.s   .hadd
        move.l  (a1)+,d0
        bsr.s   .hadd
        add.l   #$00020002,d2
        lsr.l   #2,d2
        and.l   d7,d2
        add.l   #$00020002,d3
        lsl.l   #6,d3
        and.l   #$FF00FF00,d3
        or.l    d3,d2
        move.l  d2,(a2)+
        subq.l  #1,d5
        bne.s   .hpixel
        move.l  a4,a0
        subq.l  #1,d6
        bne.s   .hrow
        move.l  whole_pw,d0
        lsr.l   #1,d0
        move.l  d0,whole_pw
        move.l  whole_ph,d0
        lsr.l   #1,d0
        move.l  d0,whole_ph
        bra     .halve
.halved:
        rts
.hadd:  move.l  d0,d1
        and.l   d7,d0
        add.l   d0,d2
        lsr.l   #8,d1
        and.l   d7,d1
        add.l   d1,d3
        rts
; pixel D7 of steps D0 (16.16) among D1 → D0, D1 the two it is between, D2 how far, of 256
.between:
        move.l  d1,-(sp)
        move.l  d0,d2
        lsr.l   #1,d2
        mulu.l  d7,d0
        add.l   d2,d0
        tst.w   whole_squares
        beq.s   .halfway
        clr.w   d0                              ; (squares: the one it is in)
        swap    d0
        move.l  d0,d1
        moveq   #0,d2
        addq.l  #4,sp
        rts
.halfway:
        sub.l   #$8000,d0
        bpl.s   .inside
        moveq   #0,d0
.inside:
        moveq   #0,d2
        move.w  d0,d2
        lsr.w   #8,d2
        clr.w   d0
        swap    d0
        move.l  d0,d1
        addq.l  #1,d1
        cmp.l   (sp),d1
        blo.s   .both
        move.l  (sp),d1
        subq.l  #1,d1
.both:  addq.l  #4,sp
        rts
; D0 and D1 mixed, D2 of 256 of D1 → D0 (D7 = $00FF00FF; D1, D4, D5 lost)
.mix:   tst.w   d2
        beq.s   .same
        ext.l   d2
        move.l  d0,d4                           ; (two of the four at a time: what one borrows of the other comes
        and.l   d7,d4                           ;   back when the first is added again)
        move.l  d1,d5
        and.l   d7,d5
        sub.l   d4,d5
        mulu.l  d2,d5
        lsr.l   #8,d5
        add.l   d5,d4
        and.l   d7,d4
        lsr.l   #8,d0
        and.l   d7,d0
        lsr.l   #8,d1
        and.l   d7,d1
        sub.l   d0,d1
        mulu.l  d2,d1
        lsr.l   #8,d1
        add.l   d1,d0
        and.l   d7,d0
        lsl.l   #8,d0
        or.l    d4,d0
.same:  rts

; The whole screen is what is at A0 from the next frame on, 640 × 360 with three bytes a pixel; what was typed is gone
whole_on:
        movem.l d0/a5,-(sp)
        lea     VID,a5
        move.w  VID_MODE(a5),whole_was
        move.w  VID_CTRL(a5),whole_was+2
        move.l  VID_BITMAP(a5),whole_was+4
        move.l  VID_BACKDROP(a5),whole_was+8
        bsr     whole_frame
        clr.l   VID_BACKDROP(a5)
        move.l  a0,VID_BITMAP(a5)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        move.w  #7,VID_MODE(a5)
        bsr     whole_drain
        movem.l (sp)+,d0/a5
        rts

; … and NovaOS's again, when the mouse's button is let go
whole_off:
        movem.l d0/a5,-(sp)
.held:  bsr.s   whole_frame
        move.w  INP+INP_MOUSE_BTN,d0
        and.w   #3,d0
        bne.s   .held
        move.w  INP+INP_MOUSE_CLICKS,d0
        move.w  INP+INP_MOUSE_PRESSED,d0
        move.w  INP+INP_MOUSE_WHEEL,d0
        bsr.s   whole_drain
        lea     VID,a5
        move.w  whole_was,VID_MODE(a5)
        move.w  whole_was+2,VID_CTRL(a5)
        move.l  whole_was+4,VID_BITMAP(a5)
        move.l  whole_was+8,VID_BACKDROP(a5)
        rom     ROM_WAITVBL
        movem.l (sp)+,d0/a5
        rts

; A frame, and no sprite in it: NovaOS's pointer is one
whole_frame:
        movem.l d0/a0,-(sp)
        rom     ROM_WAITVBL
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        movem.l (sp)+,d0/a0
        rts

; The keys pressed until now, gone → Z clear if there were any
whole_drain:
        movem.l d0-d1,-(sp)
        moveq   #0,d1
.chars: tst.l   INP+INP_CHAR
        bne.s   .chars
.key:   move.l  INP+INP_KEY,d0
        beq.s   .none
        bpl.s   .key
        and.l   #$FFFF,d0
        cmp.w   #$E0,d0                         ; (Shift, Cmd … by themselves: no)
        bhs.s   .key
        moveq   #1,d1
        bra.s   .key
.none:  tst.w   d1
        movem.l (sp)+,d0-d1
        rts

        bss
        even
whole_was:      ds.l    3                       ; the screen as NovaOS had it
whole_rgb:      ds.l    1                       ; the picture's pixels
whole_mem:      ds.l    1                       ; the screen's, the columns and a row
whole_pw:       ds.l    1                       ; its size (these two together)
whole_ph:       ds.l    1
whole_sw:       ds.l    1                       ; and as it is shown (these two together)
whole_sh:       ds.l    1
whole_dx:       ds.l    1                       ; a pixel's step in it, 16.16
whole_dy:       ds.l    1
whole_squares:  ds.w    1
        text
