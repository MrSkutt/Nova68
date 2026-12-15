; ════════════════════════════════════════════════════════════════════════
; Drawing on a canvas: a picture in memory, a line of cv_stride bytes, cut to the clip
; ════════════════════════════════════════════════════════════════════════

; The drawing is the ROM's (ROM_GFX…, rom/gui.s, the same font): NovaOS keeps the canvas and the
; clip itself too (cv_buf, cv_stride, clip_…), for what it draws pixel by pixel. The ROM's canvas is
; an app's while its event routine runs (app_canvas): NovaOS draws before and after, not then.

; A0 = the picture, D0 = its line, D1, D2 = its width and height: the canvas, all of it the clip
use_canvas:
        movem.l d0-d3,-(sp)
        move.l  a0,cv_buf
        move.w  d0,cv_stride
        clr.w   clip_x0
        clr.w   clip_y0
        move.w  d1,clip_x1
        move.w  d2,clip_y1
        move.w  d2,d3
        move.w  d1,d2
        move.w  d0,d1
        rom     ROM_GFXCANVAS
        movem.l (sp)+,d0-d3
        rts

; D0, D1 → D2, D3: the clip (D2, D3 not included)
set_clip:
        movem.l d0-d4,-(sp)
        move.w  d0,clip_x0
        move.w  d1,clip_y0
        move.w  d2,clip_x1
        move.w  d3,clip_y1
        bsr.s   rom_args
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; D0–D4 → D1–D5, as the ROM's drawing takes them
rom_args:
        move.l  d4,d5
        move.w  d3,d4
        move.w  d2,d3
        move.w  d1,d2
        move.w  d0,d1
        rts

; D0 = x, D1 = y, D2 = w, D3 = h, D4 = colour
fill_rect:
        movem.l d0-d5,-(sp)
        bsr.s   rom_args
        rom     ROM_GFXFILL
        movem.l (sp)+,d0-d5
        rts

; A frame round D0, D1, D2 × D3 in colour D4, a pixel wide
frame_rect:
        movem.l d0-d5,-(sp)
        bsr.s   rom_args
        rom     ROM_GFXFRAME
        movem.l (sp)+,d0-d5
        rts

; A picture A0 of D2 × D3 at D0, D1; colour 0 see-through
draw_pic:
        movem.l d0-d5,-(sp)
        bsr.s   rom_args
        rom     ROM_GFXPICTURE
        movem.l (sp)+,d0-d5
        rts

; The text A0 (UTF-8) at D0, D1 (the top of its letters' cell) in colour D2 → D0 = after it.
; D3: bit 0 bold, bit 1 every letter 6 wide (for code)
draw_text:
        movem.l d1-d5,-(sp)
        bsr.s   rom_args
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d5
        rts

; A button: its label A0 in the middle of D0, D1, D2 × D3; D5 = 1 the default (on the accent)
draw_button:
        movem.l d0-d5,-(sp)
        and.l   #1,d5
        move.w  d3,d4
        move.w  d2,d3
        move.w  d1,d2
        move.w  d0,d1
        rom     ROM_GUIBUTTON
        movem.l (sp)+,d0-d5
        rts

; The width of the text A0, as draw_text would draw it with D3 → D0
text_width:
        move.l  d1,-(sp)
        move.w  d3,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,d1
        rts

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
