; ════════════════════════════════════════════════════════════════════════
; Pictures: PNG (read by png.s: the chunks, inflate, the filters) and .n68i, in NovaOS's colours
; ════════════════════════════════════════════════════════════════════════

; Opens a window on the picture A0 (from the drive's top), or brings its window forward
open_picture:
        movem.l d0-d3/a0-a3,-(sp)
        moveq   #KIND_PICTURE,d1
        bsr     find_window
        bmi.s   .new
        bsr     to_front
        bra.s   .done
.new:   move.l  a0,a2
        bsr     new_window
        bmi.s   .done
        bsr     load_picture
        bne.s   .cannot
        bsr     size_for_picture
        move.w  #1,W_FLAGS(a3)
        bsr     push_front
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; Reads window A3's picture into its pixels: the cube's colours, 0 see-through → Z set if it could
load_picture:
        movem.l d0-d2/a0-a2,-(sp)
        bsr     read_file                       ; → D0 = its length, into png_file
        ble.s   .fail
        move.l  png_file,a0
        move.l  W_TEXT(a3),a1
        cmp.l   #$89504E47,(a0)                 ; \x89 P N G
        bne.s   .n68i
        jsr     png_decode
        bra.s   .decoded
.n68i:  cmp.l   #"N68I",(a0)
        bne.s   .fail
        bsr     n68i_decode
.decoded:
        tst.l   d0
        bmi.s   .fail
        move.l  d0,W_TEXTLEN(a3)                ; width << 16 | height
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; Window A3's file into png_file → D0 = its length, or an error (the flags as D0's)
read_file:
        movem.l d1/a0-a1,-(sp)
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
.path:  move.b  (a0)+,(a1)+
        bne.s   .path
        lea     file_buf,a0
        move.l  png_file,a1
        move.l  #PIC_FILE_MAX,d1
        bsr     picture_load
        movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; The picture A0 (a path) into A1, D1 bytes at most → D0 = its length, or an error: one of the
; Atari ST's or the Amiga's (DEGAS, NEOchrome, Spectrum 512, IFF, GEM, Calamus), a GIF, a TIFF or a JPEG as a
; PNG the host makes of it (HOST_PICREAD; one larger than PIC_FIT made smaller, so that it is not more than
; there is room for), any other as it is
picture_load:
        move.l  a0,HOST+HOST_ARG0
        move.l  a1,HOST+HOST_ARG1
        move.l  d1,HOST+HOST_ARG2
        move.l  #PIC_FIT,HOST+HOST_ARG3         ; (a PNG, of so many pixels across and down at most)
        move.l  #HOST_PICREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #ERR_NOT_PICTURE,d0
        bne.s   .done
        rom     ROM_LOAD
.done:  rts

; Z set if the file A0 (its name or its path) is a picture NovaOS shows: PNG, .n68i, or one of the
; old computers' the host reads (its kinds in old_pics)
is_picture:
        movem.l d0/a1,-(sp)
        lea     ext_png,a1
        bsr     has_ext
        beq.s   .done
        lea     ext_n68i,a1
        bsr     has_ext
        beq.s   .done
        lea     old_pics,a1
.old:   tst.b   (a1)
        beq.s   .no
        bsr     has_ext
        beq.s   .done
.skip:  tst.b   (a1)+
        bne.s   .skip
        bra.s   .old
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0/a1
        rts

; Window A3 sized for its picture: as many times larger as fit, up to 4, or smaller to fit; kept on the screen
size_for_picture:
        movem.l d0-d5,-(sp)
        moveq   #0,d4
        move.w  W_TEXTLEN(a3),d4                ; the picture's width
        moveq   #0,d5
        move.w  W_TEXTLEN+2(a3),d5              ; and height
        move.w  scr_w,d2                        ; the room for it
        sub.w   #80,d2
        move.w  scr_h,d3
        sub.w   #MENU_H+70,d3
        bsr     fit_size                        ; → D0, D1
        addq.w  #2,d0
        cmp.w   #MIN_W,d0
        bge.s   .wide
        move.w  #MIN_W,d0
.wide:  move.w  d0,W_W(a3)
        add.w   #TITLE_H+1,d1
        cmp.w   #MIN_H,d1
        bge.s   .high
        move.w  #MIN_H,d1
.high:  move.w  d1,W_H(a3)
        move.w  scr_w,d0                        ; on the screen
        sub.w   W_W(a3),d0
        cmp.w   W_X(a3),d0
        bge.s   .inx
        move.w  d0,W_X(a3)
.inx:   move.w  scr_h,d0
        sub.w   W_H(a3),d0
        cmp.w   W_Y(a3),d0
        bge.s   .iny
        move.w  d0,W_Y(a3)
.iny:   movem.l (sp)+,d0-d5
        rts

; A picture D4 × D5 in a room D2 × D3 → D0 × D1: whole times larger (up to 8) if it fits, else smaller
fit_size:
        movem.l d2-d7,-(sp)
        and.l   #$FFFF,d2                       ; (the room as longs: a picture's size times
        and.l   #$FFFF,d3                       ; eight may be more than a word holds)
        moveq   #8,d6
.zoom:  move.l  d4,d0
        mulu.w  d6,d0
        move.l  d5,d1
        mulu.w  d6,d1
        cmp.l   d2,d0
        bhi.s   .less
        cmp.l   d3,d1
        bls.s   .done
.less:  subq.w  #1,d6
        bne.s   .zoom
        move.l  d4,d0                           ; too large: smaller, its shape kept
        mulu.w  d3,d0                           ; w · room h against h · room w
        move.l  d5,d1
        mulu.w  d2,d1
        cmp.l   d1,d0
        blo.s   .byh
        moveq   #0,d0                           ; as wide as the room
        move.w  d2,d0
        move.l  d5,d1
        mulu.w  d2,d1
        divu.w  d4,d1
        bra.s   .min
.byh:   moveq   #0,d1                           ; as high as the room
        move.w  d3,d1
        move.l  d4,d0
        mulu.w  d3,d0
        divu.w  d5,d0
.min:   tst.w   d0
        bne.s   .w1
        moveq   #1,d0
.w1:    tst.w   d1
        bne.s   .done
        moveq   #1,d1
.done:  movem.l (sp)+,d2-d7
        rts

; Window A3's picture in the middle of it, as large as fits, on a checked ground where it is see-through
render_picture:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #1,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        subq.w  #2,d2
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        movem.w d0-d3,-(sp)
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        movem.w (sp),d0-d3
        moveq   #C_TRACK,d4
        bsr     fill_rect
        moveq   #0,d4
        move.w  W_TEXTLEN(a3),d4                ; the picture
        moveq   #0,d5
        move.w  W_TEXTLEN+2(a3),d5
        bsr     fit_size                        ; → D0 × D1 shown
        move.w  d0,d6
        move.w  d1,d7
        movem.w (sp),d0-d3                      ; its top left: in the middle
        sub.w   d6,d2
        asr.w   #1,d2
        add.w   d2,d0
        sub.w   d7,d3
        asr.w   #1,d3
        add.w   d3,d1
        ; which column of the picture each column shown is
        lea     pic_cols,a0
        moveq   #0,d2
.col:   move.l  d2,d3
        mulu.w  d4,d3
        divu.w  d6,d3
        move.w  d3,(a0)+
        addq.w  #1,d2
        cmp.w   d6,d2
        blo.s   .col
        ; the rows
        move.l  cv_buf,a1
        move.w  d1,d3
        mulu.w  cv_stride,d3
        add.l   d3,a1
        ext.l   d0
        add.l   d0,a1                           ; the top left on the canvas
        moveq   #0,d2                           ; the row shown
.row:   move.l  d2,d3                           ; its row of the picture
        mulu.w  d5,d3
        divu.w  d7,d3
        mulu.w  d4,d3
        move.l  W_TEXT(a3),a2
        add.l   d3,a2
        lea     pic_cols,a0
        move.l  a1,-(sp)
        moveq   #0,d1                           ; the column shown
.px:    move.w  (a0)+,d3
        move.b  (a2,d3.w),d0
        bne.s   .put
        move.w  d1,d0                           ; see-through: a light checked ground
        eor.w   d2,d0
        and.w   #8,d0
        sne     d0
        and.b   #C_WHITE-C_SEPARATOR,d0
        add.b   #C_SEPARATOR,d0
.put:   move.b  d0,(a1)+
        addq.w  #1,d1
        cmp.w   d6,d1
        blo.s   .px
        move.l  (sp)+,a1
        add.w   cv_stride,a1
        addq.w  #1,d2
        cmp.w   d7,d2
        blo.s   .row
        addq.l  #8,sp
        movem.l (sp)+,d0-d7/a0-a2
        rts

; PNG: png_decode (and inflate) in png.s, which Paint uses too
PNG_MAXW        equ     4096
PNG_MAXH        equ     TEXT_MAX
PNG_PIXELS      equ     TEXT_MAX
PNG_RAW_MAX     equ     PIC_RAW_MAX
PNG_TRUE        equ     2                       ; (as png_true says: a window's in NovaOS's colours, the whole screen's in all)
