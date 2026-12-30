
; An .n68i picture: A0 = it, D0 = its length, A1 = where its pixels go → D0 = width << 16 | height, or −1.
; Its first frame; a byte a pixel (with its palette), RGB565 or RGB888. png_true 1: four bytes a pixel, as png.s has them
n68i_decode:
        movem.l d1-d7/a0-a6,-(sp)
        moveq   #0,d4
        move.w  IMG_W(a0),d4
        moveq   #0,d5
        move.w  IMG_H(a0),d5
        move.l  d4,d0
        mulu.l  d5,d0
        beq     .fail
        cmp.l   #TEXT_MAX,d0
        bhi     .fail
        move.l  a0,a3
        add.l   IMG_DATA(a0),a3                 ; the pixels
        lea     dither,a2
        lea     4096(a2),a5
        lea     8192(a2),a6
        moveq   #0,d7                           ; y
.row:   moveq   #0,d6                           ; x
.px:    move.w  IMG_FORMAT(a0),d3
        cmp.w   #IMGF_PLANES,d3
        bne.s   .notpl
        bsr     plane_pixel
        bra.s   .index
.notpl: cmp.w   #IMGF_INDEXED,d3
        bne.s   .notidx
        moveq   #0,d3
        move.b  (a3)+,d3
.index: tst.w   d3
        beq     .clear
        sub.w   IMG_FIRST(a0),d3                ; its colour in the picture's palette
        bmi.s   .black
        cmp.w   IMG_COLOURS(a0),d3
        bhs.s   .black
        lsl.w   #2,d3
        move.l  IMG_PALETTE(a0,d3.w),d3
        moveq   #0,d2
        move.b  d3,d2                           ; blue
        lsr.l   #8,d3
        moveq   #0,d1
        move.b  d3,d1                           ; green
        lsr.l   #8,d3
        moveq   #0,d0
        move.b  d3,d0                           ; red
        bra.s   .cube
.black: moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        bra.s   .cube
.notidx:
        cmp.w   #IMGF_RGB565,d3
        bne.s   .notword
        move.w  (a3)+,d3
        move.w  d3,d0
        lsr.w   #8,d0
        and.w   #$F8,d0
        move.w  d3,d1
        lsr.w   #3,d1
        and.w   #$FC,d1
        move.w  d3,d2
        lsl.w   #3,d2
        and.w   #$F8,d2
        move.w  d0,d3                           ; (all of a colour is all of it: $F8 $FF)
        lsr.w   #5,d3
        or.w    d3,d0
        move.w  d1,d3
        lsr.w   #6,d3
        or.w    d3,d1
        move.w  d2,d3
        lsr.w   #5,d3
        or.w    d3,d2
        bra.s   .cube
.notword:
        cmp.w   #IMGF_RGB888,d3
        bne.s   .fail
        moveq   #0,d0
        move.b  (a3)+,d0
        moveq   #0,d1
        move.b  (a3)+,d1
        moveq   #0,d2
        move.b  (a3)+,d2
.cube:  tst.w   png_true
        beq.s   .dither
        lsl.w   #8,d0                           ; all its colours: red, green, blue, and all of it there
        move.b  d1,d0
        swap    d0
        move.b  d2,d0
        lsl.w   #8,d0
        st      d0
        move.l  d0,(a1)+
        bra.s   .nextpx
.dither:
        move.w  d7,d3                           ; dithered into the cube, as a PNG's
        and.w   #3,d3
        lsl.w   #2,d3
        move.w  d6,-(sp)
        and.w   #3,(sp)
        or.w    (sp)+,d3
        lsl.w   #8,d3
        move.w  d3,-(sp)
        add.w   d0,d3
        move.b  (a2,d3.w),d0
        move.w  (sp),d3
        add.w   d1,d3
        add.b   (a5,d3.w),d0
        move.w  (sp)+,d3
        add.w   d2,d3
        add.b   (a6,d3.w),d0
        move.b  d0,(a1)+
        bra.s   .nextpx
.clear: tst.w   png_true
        beq.s   .none
        clr.l   (a1)+
        bra.s   .nextpx
.none:  clr.b   (a1)+
.nextpx:
        addq.w  #1,d6
        cmp.w   d4,d6
        blo     .px
        addq.w  #1,d7
        cmp.w   d5,d7
        blo     .row
        move.l  d4,d0
        swap    d0
        move.w  d5,d0
        bra.s   .done
.fail:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        rts

; D6 = x, D7 = y, A0 = a .n68i of bitplanes → D3 = the pixel's colour, a bit from each plane
plane_pixel:
        movem.l d0-d2/d4/a4,-(sp)
        moveq   #0,d0
        move.w  IMG_W(a0),d0
        addq.l  #7,d0
        lsr.l   #3,d0                           ; a row's bytes
        moveq   #0,d1
        move.w  d7,d1
        mulu.l  d0,d1
        moveq   #0,d2
        move.w  d6,d2
        lsr.l   #3,d2
        add.l   d2,d1
        move.l  a0,a4
        add.l   IMG_DATA(a0),a4
        add.l   d1,a4                           ; its byte in the first plane
        mulu.w  IMG_H(a0),d0                    ; a plane's bytes
        move.w  d6,d2
        not.w   d2
        and.w   #7,d2                           ; its bit: the leftmost pixel in bit 7
        moveq   #0,d3
        moveq   #0,d1                           ; the plane
        move.w  IMG_PLANES(a0),d4
        bra.s   .next
.plane: btst    d2,(a4)
        beq.s   .zero
        bset    d1,d3
.zero:  add.l   d0,a4
        addq.w  #1,d1
.next:  dbf     d4,.plane
        movem.l (sp)+,d0-d2/d4/a4
        rts
