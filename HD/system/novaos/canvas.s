; ════════════════════════════════════════════════════════════════════════
; Drawing on a canvas: a picture in memory, a line of cv_stride bytes, cut to the clip
; ════════════════════════════════════════════════════════════════════════

; A0 = the picture, D0 = its line, D1, D2 = its width and height: the canvas, all of it the clip
use_canvas:
        move.l  a0,cv_buf
        move.w  d0,cv_stride
        clr.w   clip_x0
        clr.w   clip_y0
        move.w  d1,clip_x1
        move.w  d2,clip_y1
        rts

; D0, D1 → D2, D3: the clip (D2, D3 not included)
set_clip:
        move.w  d0,clip_x0
        move.w  d1,clip_y0
        move.w  d2,clip_x1
        move.w  d3,clip_y1
        rts

; D0 = x, D1 = y, D2 = w, D3 = h, D4 = colour
fill_rect:
        movem.l d0-d6/a0-a1,-(sp)
        move.w  d0,d5
        add.w   d2,d5                           ; the right edge
        cmp.w   clip_x0,d0
        bge.s   .cl
        move.w  clip_x0,d0
.cl:     cmp.w   clip_x1,d5
        ble.s   .cr
        move.w  clip_x1,d5
.cr:     sub.w   d0,d5                           ; the width
        ble     .done
        move.w  d1,d6
        add.w   d3,d6
        cmp.w   clip_y0,d1
        bge.s   .ct
        move.w  clip_y0,d1
.ct:     cmp.w   clip_y1,d6
        ble.s   .bot
        move.w  clip_y1,d6
.bot:   sub.w   d1,d6                           ; the height
        ble.s   .done
        move.l  cv_buf,a0
        mulu.w  cv_stride,d1
        add.l   d1,a0
        ext.l   d0
        add.l   d0,a0
        moveq   #0,d2
        move.w  cv_stride,d2
        sub.w   d5,d2                           ; to the next line
        subq.w  #1,d6
        and.l   #$FF,d4                         ; the colour in all four bytes of a long
        move.l  d4,d0
        lsl.l   #8,d0
        or.l    d0,d4
        move.l  d4,d0
        swap    d0
        or.l    d0,d4
        move.w  d5,d1                           ; the longs left after the rounds of eight: jumped
        lsr.w   #2,d1                           ; into the eight that far from their end
        and.w   #7,d1
        neg.w   d1
        add.w   d1,d1
        lea     .tail(pc,d1.w),a1
.row:   move.w  d5,d3                           ; eight longs at a time, then the longs and bytes left
        lsr.w   #5,d3
        bra.s   .go8
.lng8:  move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
.go8:   dbf     d3,.lng8
        jmp     (a1)
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
.tail:  move.w  d5,d3
        and.w   #3,d3
        bra.s   .bgo
.byt:   move.b  d4,(a0)+
.bgo:   dbf     d3,.byt
        add.l   d2,a0
        dbf     d6,.row
.done:  movem.l (sp)+,d0-d6/a0-a1
        rts

; A frame round D0, D1, D2 × D3 in colour D4, a pixel wide
frame_rect:
        movem.l d0-d3,-(sp)
        move.w  d3,-(sp)
        moveq   #1,d3
        bsr     fill_rect                       ; top
        add.w   (sp),d1
        subq.w  #1,d1
        bsr     fill_rect                       ; bottom
        sub.w   (sp),d1
        addq.w  #1,d1
        move.w  (sp)+,d3
        move.w  d2,-(sp)
        moveq   #1,d2
        bsr     fill_rect                       ; left
        add.w   (sp)+,d0
        subq.w  #1,d0
        bsr     fill_rect                       ; right
        movem.l (sp)+,d0-d3
        rts

; A picture A0 of D2 × D3 at D0, D1; colour 0 see-through
draw_pic:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d2,d6                           ; its line
        moveq   #0,d7
.yy:     move.w  d1,d4
        add.w   d7,d4
        cmp.w   clip_y0,d4
        blt.s   .nexty
        cmp.w   clip_y1,d4
        bge.s   .done
        move.l  cv_buf,a1
        mulu.w  cv_stride,d4
        add.l   d4,a1
        moveq   #0,d5                           ; x in the picture
.xx:     move.b  (a0,d5.w),d4
        beq.s   .nextx
        move.w  d0,d3
        add.w   d5,d3
        cmp.w   clip_x0,d3
        blt.s   .nextx
        cmp.w   clip_x1,d3
        bge.s   .nextx
        move.b  d4,(a1,d3.w)
.nextx: addq.w  #1,d5
        cmp.w   d6,d5
        blo.s   .xx
.nexty: add.w   d6,a0
        addq.w  #1,d7
        move.w  (sp),d4                         ; (the height was D3, saved third: at 12(sp))
        cmp.w   14(sp),d7
        blo.s   .yy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The text A0 (UTF-8) at D0, D1 (the top of its letters' cell) in colour D2 → D0 = after it.
; D3: bit 0 bold, bit 1 every letter MONO_W wide (for code)
MONO_W          equ     6
draw_text:
        movem.l d1-d7/a0-a3,-(sp)
        lea     font,a2
        move.w  d0,d7                           ; x
.char:  bsr     next_glyph
        tst.l   d4
        bmi     .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5                    ; its width
        mulu.w  #FONT_H,d4
        lea     FONT_ROWS(a2),a3
        add.w   d4,a3                           ; its rows
        move.w  d7,-(sp)
        btst    #1,d3                           ; the same width for all: in the middle of its cell
        beq.s   .left
        moveq   #MONO_W-1,d0
        sub.w   d5,d0
        asr.w   #1,d0
        add.w   d0,d7
.left:  moveq   #0,d6                           ; the row
.row:   move.b  (a3)+,d4
        beq.s   .nextrow
        move.w  d1,-(sp)
        add.w   d6,d1
        cmp.w   clip_y0,d1
        blt.s   .skiprow
        cmp.w   clip_y1,d1
        bge.s   .skiprow
        move.l  cv_buf,a1
        move.w  d1,d0
        mulu.w  cv_stride,d0
        add.l   d0,a1
        move.w  d7,d0
.bit:   lsl.b   #1,d4
        bcc.s   .clear
        bsr.s   .plot
        btst    #0,d3
        beq.s   .clear
        addq.w  #1,d0
        bsr.s   .plot
        subq.w  #1,d0
.clear: addq.w  #1,d0
        tst.b   d4
        bne.s   .bit
.skiprow:
        move.w  (sp)+,d1
.nextrow:
        addq.w  #1,d6
        cmp.w   #FONT_H,d6
        blo.s   .row
        move.w  (sp)+,d7
        bsr     advance
        add.w   d5,d7
        bra     .char
.done:  move.w  d7,d0
        movem.l (sp)+,d1-d7/a0-a3
        rts
.plot:  cmp.w   clip_x0,d0
        blt.s   .out
        cmp.w   clip_x1,d0
        bge.s   .out
        move.b  d2,(a1,d0.w)
.out:   rts

; D5 = a letter's width, D3 the text's kind → D5 = how far it moves the pen
advance:
        btst    #1,d3
        beq.s   .prop
        moveq   #MONO_W,d5
        rts
.prop:  addq.w  #1,d5
        btst    #0,d3
        beq.s   .done
        addq.w  #1,d5
.done:  rts

; The width of the text A0, as draw_text would draw it with D3 → D0
text_width:
        movem.l d4-d5/a0/a2,-(sp)
        lea     font,a2
        moveq   #0,d0
.char:  bsr     next_glyph
        tst.l   d4
        bmi.s   .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5
        bsr     advance
        add.w   d5,d0
        bra.s   .char
.done:  movem.l (sp)+,d4-d5/a0/a2
        rts

; A0 = UTF-8 text → D4 = its next letter's glyph (0 – FONT_GLYPHS − 1), −1 at its end; A0 moves on.
; Letters the font does not have are ?, or the nearest it has (– is -, ” is ")
next_glyph:
        movem.l d5/a1,-(sp)
.again: moveq   #0,d4
        move.b  (a0)+,d4
        beq     .end
        cmp.w   #$80,d4
        blo     .ascii
        cmp.w   #$C0,d4
        blo.s   .again                          ; a stray later byte
        cmp.w   #$E0,d4
        bhs.s   .three
        and.w   #$1F,d4                         ; two bytes
        bsr.s   .later
        bra.s   .map
.three: cmp.w   #$F0,d4
        bhs.s   .four
        and.w   #$0F,d4
        bsr.s   .later
        bsr.s   .later
        bra.s   .map
.four:  bsr.s   .later
        bsr.s   .later
        bsr.s   .later
        moveq   #'?'-32,d4
        bra.s   .done
.later: move.b  (a0),d5                         ; a later byte: 6 more bits (not if it is not one)
        and.b   #$C0,d5
        cmp.b   #$80,d5
        bne.s   .notlater
        move.b  (a0)+,d5
        and.l   #$3F,d5
        lsl.l   #6,d4
        or.l    d5,d4
.notlater:
        rts
.map:   lea     unicode(pc),a1                  ; the code point → the glyph
.find:  move.w  (a1)+,d5
        beq.s   .unknown
        cmp.w   d4,d5
        beq.s   .found
        addq.l  #2,a1
        bra.s   .find
.found: move.w  (a1),d4
        bra.s   .done
.unknown:
        moveq   #'?'-32,d4
        bra.s   .done
.ascii: sub.w   #32,d4
        bpl.s   .print
        moveq   #0,d4                           ; a control character: a space
.print: cmp.w   #95,d4
        blo.s   .done
        moveq   #'?'-32,d4
        bra.s   .done
.end:   moveq   #-1,d4
.done:  movem.l (sp)+,d5/a1
        rts

; Unicode code points → glyphs: the font's own letters, and stand-ins from ASCII
unicode:
        dc.w    $00E4,95,$00E5,96,$00F6,97,$00C4,98,$00C5,99,$00D6,100,$00E9,101,$00FC,102
        dc.w    $2013,'-'-32,$2014,'-'-32,$2212,'-'-32,$2018,39-32,$2019,39-32,$201C,'"'-32
        dc.w    $201D,'"'-32,$2026,'.'-32,$00D7,'x'-32,$2192,'>'-32,$2190,'<'-32,$00B7,'.'-32
        dc.w    $00A0,0,$2022,'*'-32,$00B0,'o'-32,$2264,'<'-32,$2265,'>'-32,$00E8,'e'-32
        dc.w    $00F8,97,$00E6,'a'-32,$00D8,100
        dc.w    0

; The text A0 into A1 (at most 63 bytes), shortened with .. to fit D0 pixels (bold if D3)
fit_text:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a1,a2
        moveq   #62,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        move.w  d0,d2
.try:   move.l  a2,a0
        bsr     text_width
        cmp.w   d2,d0
        ble.s   .done
        move.l  a2,a1                           ; too wide: one letter less, and ..
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; the zero
        cmp.l   a2,a1
        beq.s   .done
        cmp.b   #'.',-1(a1)                     ; the .. already there: before it
        bne.s   .cut
        cmp.b   #'.',-2(a1)
        bne.s   .cut
        subq.l  #2,a1
        cmp.l   a2,a1
        beq.s   .done
.cut:   subq.l  #1,a1
        move.b  #'.',(a1)
        move.b  #'.',1(a1)
        clr.b   2(a1)
        bra.s   .try
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts
