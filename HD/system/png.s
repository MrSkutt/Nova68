;  PNG pictures read: the chunks, inflate, the filters, the pixels in NovaOS's colours. NovaOS
;  reads them with it (a picture's window, the desktop's picture), and so does Paint.
;
;  Included in a program's code, it needs from the program:
;    PNG_MAXW, PNG_MAXH, PNG_PIXELS   the largest picture it takes (its width, height, pixels)
;    PNG_RAW_MAX                      png_raw's room: (width × 8 + 1) × height bytes at most
;    PNG_TRUE                         0, or 1: its pixels are to be as they are, four bytes each (red,
;                                     green, blue, how much of it is there), not NovaOS's colours; or 2:
;                                     as png_true (a word) says each time, 0 or 1
;    png_raw                          (set to) where its pixels are unpacked
;    dither                           (PNG_TRUE 0) NovaOS's dither.bin: the colour cube's parts for each place
;                                     in a 4 × 4 Bayer matrix
;  and the screen's palette NovaOS's, whose colours a pixel keeps if it has one of them exactly.
;
;  png_decode: A0 = the file, D0 = its length, A1 = where its pixels go → D0 = width << 16 |
;  height, or −1

; A0 = a PNG file, D0 = its length, A1 = where its pixels go (a byte each: NovaOS's colour, 0
; see-through) → D0 = width << 16 | height, or −1. Any bit depth and colour type; not interlaced.
; The file's IDAT chunks are gathered in it, where the first one is (the file is not as it was)
png_decode:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a1,png_out
        lea     (a0,d0.l),a6                    ; its end
        addq.l  #8,a0                           ; after the signature
        sub.l   a2,a2                           ; the IDAT chunks' data: where it is gathered to
        lea     png_pal,a1                      ; the palette: opaque, until tRNS says
        move.w  #255,d1
.opaque:
        move.l  #$FF000000,(a1)+
        dbf     d1,.opaque
        clr.l   png_w
.chunk: lea     8(a0),a1
        cmp.l   a6,a1
        bhi     .fail
        move.l  (a0)+,d1                        ; its length
        move.l  (a0)+,d2                        ; its type
        move.l  a6,d3                           ; (past the file's end, or so long that it would
        sub.l   a0,d3                           ; wrap round: not a PNG)
        cmp.l   d3,d1
        bhi     .fail
        lea     (a0,d1.l),a1                    ; its end
        cmp.l   a6,a1
        bhi     .fail
        cmp.l   #"IHDR",d2
        bne.s   .notihdr
        move.l  (a0),png_w
        move.l  4(a0),png_h
        moveq   #0,d3
        move.b  8(a0),d3
        move.w  d3,png_depth
        move.b  9(a0),d3
        move.w  d3,png_ctype
        tst.b   12(a0)                          ; interlaced: not read
        bne     .fail
        bra     .nextchunk
.notihdr:
        cmp.l   #"PLTE",d2
        bne.s   .notplte
        cmp.l   #256*3,d1                       ; at most 256 colours
        bls.s   .pal
        move.l  #256*3,d1
.pal:   divu.w  #3,d1
        subq.w  #1,d1
        bmi     .nextchunk
        lea     png_pal,a3
        move.l  a0,a4
.plte:  moveq   #0,d3
        move.b  (a4)+,d3
        swap    d3
        move.b  (a4)+,d4
        lsl.w   #8,d4
        move.b  (a4)+,d4
        move.w  d4,d3
        or.l    #$FF000000,d3
        move.l  d3,(a3)+
        dbf     d1,.plte
        bra     .nextchunk
.notplte:
        cmp.l   #"tRNS",d2
        bne.s   .nottrns
        cmp.w   #3,png_ctype
        bne     .nextchunk
        cmp.l   #256,d1                         ; at most one for each colour
        bls.s   .alphas
        move.l  #256,d1
.alphas:
        subq.w  #1,d1
        bmi     .nextchunk
        lea     png_pal,a3
        move.l  a0,a4
.trns:  move.b  (a4)+,(a3)
        addq.l  #4,a3
        dbf     d1,.trns
        bra.s   .nextchunk
.nottrns:
        cmp.l   #"IDAT",d2
        bne.s   .notidat
        move.l  a2,d3                           ; the first: its data stays where it is
        bne.s   .after
        move.l  a0,a2
        move.l  a0,png_idat
.after: cmp.l   a0,a2
        bne.s   .down
        add.l   d1,a2
        bra.s   .nextchunk
.down:  move.l  a0,a4                           ; the others moved down after it, over the
        move.l  d1,d3                           ; chunks' lengths, kinds and CRCs: four bytes at a
        lsr.l   #2,d3                           ; time, then the last ones
        bra.s   .longgo
.long:  move.l  (a4)+,(a2)+
.longgo:
        subq.l  #1,d3
        bpl.s   .long
        and.w   #3,d1
        bra.s   .idatgo
.idat:  move.b  (a4)+,(a2)+
.idatgo:
        dbf     d1,.idat
        bra.s   .nextchunk
.notidat:
        cmp.l   #"IEND",d2
        beq.s   .data
.nextchunk:
        lea     4(a1),a0                        ; past its CRC
        bra     .chunk
        ; its pixels: unpacked (after zlib's two bytes), unfiltered, then into the cube
.data:  tst.l   png_w
        beq     .fail
        tst.l   png_h
        beq     .fail
        move.w  png_depth,d0                    ; 1, 2, 4, 8 or 16 bits
        beq     .fail
        cmp.w   #16,d0
        bhi     .fail
        move.w  d0,d1
        subq.w  #1,d1
        and.w   d0,d1
        bne     .fail
        move.w  png_ctype,d1                    ; a kind there is: grey (any depth), a palette's
        cmp.w   #6,d1                           ; (at most 8), with colour or alpha (8 or 16)
        bhi     .fail
        cmp.w   #3,d1
        bne.s   .notpal
        cmp.w   #8,d0
        bhi     .fail
        bra.s   .kind
.notpal:
        tst.w   d1
        beq.s   .kind
        cmp.w   #8,d0
        blo     .fail
.kind:
        move.l  a2,d0                           ; (no IDAT)
        beq     .fail
        move.l  png_w,d0                        ; at most what it has room for
        mulu.l  png_h,d0
        cmp.l   #PNG_PIXELS,d0
        bhi     .fail
        cmp.l   #PNG_MAXW,png_w
        bhi     .fail
        cmp.l   #PNG_MAXH,png_h
        bhi     .fail
        moveq   #0,d0                           ; bits a pixel: channels × depth
        move.w  png_ctype,d0
        lea     png_channels(pc),a0
        move.b  (a0,d0.w),d0
        beq     .fail
        mulu.w  png_depth,d0
        move.l  d0,d1                           ; bytes a whole pixel, at least 1
        addq.l  #7,d1
        lsr.l   #3,d1
        move.w  d1,png_bpp
        mulu.l  png_w,d0                        ; bytes a row
        addq.l  #7,d0
        lsr.l   #3,d0
        move.l  d0,png_row
        move.l  png_idat,a0
        addq.l  #2,a0
        move.l  a2,d0
        sub.l   a0,d0
        ble     .fail
        move.l  png_raw,a1
        move.l  #PNG_RAW_MAX,d1
        bsr     inflate
        tst.l   d0
        bmi     .fail
        move.l  png_row,d1                      ; all of it there?
        addq.l  #1,d1
        mulu.l  png_h,d1
        cmp.l   d1,d0
        blo     .fail
        bsr     png_unfilter
        bsr     png_pixels
        move.l  png_w,d0
        swap    d0
        move.w  png_h+2,d0
        bra.s   .done
.fail:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        rts

; the channels of each colour type: grey, –, RGB, palette, grey + alpha, –, RGBA
png_channels:
        dc.b    1,0,3,1,2,0,4,0

; The rows unfiltered in place: none, sub, up, average, Paeth, each with a loop of its own. The
; first row has a row of zeros above it. Average and Paeth take a row a byte of the pixel at a
; time (its reds, its greens …), so that the bytes to the left and above-left stay in registers
png_unfilter:
        movem.l d0-d7/a0-a6,-(sp)
        lea     png_zeros,a1                    ; the zeros above the first row
        move.l  png_row,d0
.zero:  clr.b   (a1)+
        subq.l  #1,d0
        bne.s   .zero
        lea     png_zeros,a1
        move.l  png_raw,a0                      ; the first row's filter byte
        moveq   #0,d3
        move.w  png_bpp,d3
        move.l  png_row,d0                      ; the pixels of a row (its bytes, if a byte holds more)
        divu.w  d3,d0
        subq.w  #1,d0
        move.w  d0,png_count
        move.l  png_h,png_rows
.row:   moveq   #0,d6
        move.b  (a0)+,d6                        ; its filter
        move.l  a1,a5                           ; from a byte to the one above it
        sub.l   a0,a5
        cmp.w   #1,d6
        beq.s   .sub
        cmp.w   #2,d6
        beq     .up
        cmp.w   #3,d6
        beq     .avg
        cmp.w   #4,d6
        beq     .paeth
        tst.w   d6
        bne     .done                           ; not a PNG filter
        bra     .next
        ; sub: the byte a pixel to the left added
.sub:   move.l  a0,a2
        move.w  png_count,d7
        moveq   #0,d0
        cmp.w   #4,d3
        beq.s   .sub4
        cmp.w   #3,d3
        beq.s   .sub3
        lea     (a0,d3.l),a2                    ; any pixel: a byte at a time
        move.l  a0,a3
        move.l  png_row,d7
        sub.l   d3,d7
        bra.s   .subgo
.subl:  move.b  (a3)+,d0
        add.b   d0,(a2)+
.subgo: subq.l  #1,d7
        bpl.s   .subl
        bra     .next
.sub3:  moveq   #0,d1                           ; three bytes: red, green and blue so far
        moveq   #0,d2
.sub3l: add.b   (a2),d0
        move.b  d0,(a2)+
        add.b   (a2),d1
        move.b  d1,(a2)+
        add.b   (a2),d2
        move.b  d2,(a2)+
        dbf     d7,.sub3l
        bra     .next
.sub4:  move.l  #$7F7F7F7F,d4                   ; four: added at once, no carry from one to the next
        move.l  #$80808080,d5
.sub4l: move.l  (a2),d1
        move.l  d0,d2
        eor.l   d1,d2
        and.l   d5,d2
        and.l   d4,d0
        and.l   d4,d1
        add.l   d1,d0
        eor.l   d2,d0
        move.l  d0,(a2)+
        dbf     d7,.sub4l
        bra     .next
        ; up: the byte above, four at once, then the last ones
.up:    move.l  a0,a2
        move.l  a1,a3
        move.l  #$7F7F7F7F,d4
        move.l  #$80808080,d5
        move.l  png_row,d7
        lsr.l   #2,d7
        bra.s   .upgo
.upl:   move.l  (a3)+,d0
        move.l  (a2),d1
        move.l  d0,d2
        eor.l   d1,d2
        and.l   d5,d2
        and.l   d4,d0
        and.l   d4,d1
        add.l   d1,d0
        eor.l   d2,d0
        move.l  d0,(a2)+
.upgo:  dbf     d7,.upl
        move.l  png_row,d7
        and.w   #3,d7
        bra.s   .uprest
.up1:   move.b  (a3)+,d0
        add.b   d0,(a2)+
.uprest:
        dbf     d7,.up1
        bra     .next
        ; average: half of left and above (nothing left of the first pixel)
.avg:   move.l  a0,a2                           ; its first byte
        move.w  d3,d4
        subq.w  #1,d4
.avgc:  move.l  a2,a4
        move.w  png_count,d7
        moveq   #0,d0
.avgl:  moveq   #0,d1
        move.b  (a4,a5.l),d1
        add.w   d1,d0
        lsr.w   #1,d0
        add.b   (a4),d0
        move.b  d0,(a4)
        add.l   d3,a4
        dbf     d7,.avgl
        addq.l  #1,a2
        dbf     d4,.avgc
        bra.s   .next
        ; Paeth: whichever of left (D0), above (D1) and above-left (D2) is nearest left + above −
        ; above-left (the first pixel: above, for the others are 0). With above-left under both of
        ; them that is the larger, over both the smaller; between them it is left if above is at
        ; least twice as near above-left as left is, above if the other way round, else above-left
.paeth: move.l  a0,a2
        move.w  d3,png_bytes
.pc:    move.l  a2,a4
        move.w  png_count,d7
        moveq   #0,d0
        moveq   #0,d2
.pl:    moveq   #0,d1
        move.b  (a4,a5.l),d1
        cmp.w   d2,d1
        blo.s   .below
        cmp.w   d2,d0
        blo.s   .rises
        cmp.w   d0,d1                           ; under both: the larger
        bls.s   .put
        move.w  d1,d0
        bra.s   .put
.below: cmp.w   d2,d0
        bhi.s   .falls
        cmp.w   d0,d1                           ; over both: the smaller
        bhs.s   .put
        move.w  d1,d0
        bra.s   .put
.rises: move.w  d1,d4                           ; left < above-left <= above
        sub.w   d2,d4
        move.w  d2,d5
        sub.w   d0,d5
        bra.s   .between
.falls: move.w  d2,d4                           ; above < above-left < left
        sub.w   d1,d4
        move.w  d0,d5
        sub.w   d2,d5
.between:
        move.w  d4,d6
        add.w   d6,d6
        cmp.w   d5,d6
        bls.s   .put
        add.w   d5,d5
        cmp.w   d4,d5
        bhi.s   .isC
        move.w  d1,d0
        bra.s   .put
.isC:   move.w  d2,d0
.put:   add.b   (a4),d0
        move.b  d0,(a4)
        move.w  d1,d2                           ; what is above this one is above-left of the next
        add.l   d3,a4
        dbf     d7,.pl
        addq.l  #1,a2
        subq.w  #1,png_bytes
        bne.s   .pc
.next:  move.l  a0,a1                           ; this row is above the next
        add.l   png_row,a0                      ; at the next one's filter byte
        subq.l  #1,png_rows
        bne     .row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The unfiltered rows → png_out: each pixel NovaOS's colour if it has it, else dithered in the
; cube; 0 if see-through. Each row as red, green, blue and alpha, a byte each: 8-bit RGBA is that
; already, any other is made so in png_zeros first
png_pixels:
        movem.l d0-d7/a0-a6,-(sp)
        bsr     png_nears
        bsr     png_values
        move.l  png_out,a1
        move.l  png_raw,a0
        addq.l  #1,a0                           ; the first row, after its filter byte
        clr.l   png_rows                        ; y
.row:   move.l  a0,a3
        cmp.w   #8,png_depth
        bne.s   .make
        cmp.w   #6,png_ctype
        beq.s   .ready
.make:  bsr     png_make
        lea     png_zeros,a3
.ready:
        if      PNG_TRUE
        if      PNG_TRUE-1
        tst.w   png_true
        beq.s   .cube
        endif
        move.l  png_w,d7
        subq.w  #1,d7
.true:  move.l  (a3)+,(a1)+
        dbf     d7,.true
        if      PNG_TRUE-1
        bra     .next
        endif
        endif
        if      PNG_TRUE-1
.cube:
        move.l  png_rows,d4                     ; the row's four places in the Bayer matrix, 256 bytes
        and.l   #3,d4                           ; each …
        lsl.l   #8,d4
        lsl.l   #2,d4
        lea     dither,a2                       ; … of the cube's parts: red (+ the cube's start),
        add.l   d4,a2                           ; green, blue
        lea     4096(a2),a5
        lea     8192(a2),a6
        moveq   #0,d4                           ; the place: x & 3, in the high byte
        lea     png_near,a4
        moveq   #12,d5
        move.w  #$FFF,d6
        move.l  png_w,d7
        subq.w  #1,d7
.px:    move.l  (a3)+,d0
        tst.b   d0                              ; its alpha: under 128 is see-through
        bpl.s   .clear
        lsr.l   #8,d0                           ; $00RRGGBB
        move.l  d0,d1                           ; its hash, as in png_nears
        lsr.l   d5,d1
        eor.l   d0,d1
        and.w   d6,d1
        moveq   #0,d3
        move.b  (a4,d1.w),d3
        bne.s   .near
.dither:
        move.w  d4,d2                           ; the parts of blue, green and red at its place
        move.b  d0,d2
        move.b  (a6,d2.w),d3
        lsr.w   #8,d0
        move.b  d0,d2
        add.b   (a5,d2.w),d3
        swap    d0
        move.b  d0,d2
        add.b   (a2,d2.w),d3
.put:   move.b  d3,(a1)+
        add.w   #$100,d4
        and.w   #$300,d4
        dbf     d7,.px
        bra.s   .next
.clear: clr.b   (a1)+
        add.w   #$100,d4
        and.w   #$300,d4
        dbf     d7,.px
        endif
.next:  add.l   png_row,a0
        addq.l  #1,a0
        addq.l  #1,png_rows
        move.l  png_rows,d0
        cmp.l   png_h,d0
        blo     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts
        if      PNG_TRUE-1
.near:  move.l  a0,-(sp)                        ; a colour of NovaOS's with this hash: the same?
        lea     png_pals,a0
.probe: cmp.l   (a0,d3.w*4),d0
        beq.s   .found
        addq.w  #1,d1
        and.w   d6,d1
        move.b  (a4,d1.w),d3
        bne.s   .probe
        move.l  (sp)+,a0
        bra.s   .dither
.found: move.l  (sp)+,a0
        bra.s   .put
        endif

; The colour of each value a pixel has, if it has a palette or is a grey of up to 8 bits:
; png_pal's, turned to red, green, blue, alpha (a grey's made there)
png_values:
        movem.l d0-d2/a0,-(sp)
        lea     png_pal,a0
        move.w  png_ctype,d0
        cmp.w   #3,d0
        beq.s   .palette
        tst.w   d0
        bne.s   .done
        cmp.w   #8,png_depth
        bhi.s   .done
        moveq   #1,d1                           ; the largest value
        move.w  png_depth,d0
        lsl.w   d0,d1
        subq.w  #1,d1
        moveq   #0,d2
.grey:  move.l  d2,d0                           ; 0 – 255, in red, green and blue
        mulu.w  #255,d0
        divu.w  d1,d0
        and.l   #$FF,d0
        mulu.l  #$01010100,d0
        st      d0
        move.l  d0,(a0)+
        addq.w  #1,d2
        cmp.w   d1,d2
        bls.s   .grey
        bra.s   .done
.palette:
        move.w  #255,d0
.turn:  move.l  (a0),d1
        rol.l   #8,d1
        move.l  d1,(a0)+
        dbf     d0,.turn
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The row A0 (not 8-bit RGBA) → png_zeros: red, green, blue, alpha of each pixel
png_make:
        movem.l d0-d7/a0-a3,-(sp)
        lea     png_zeros,a1
        move.l  png_w,d7
        subq.w  #1,d7
        move.w  png_ctype,d0
        move.w  png_depth,d1
        cmp.w   #3,d0
        beq.s   .values
        cmp.w   #8,d1
        bhi.s   .any
        tst.w   d0
        beq.s   .values
        cmp.w   #2,d0
        bne.s   .any
.rgb:   move.l  (a0),d0                         ; 8-bit RGB
        addq.l  #3,a0
        st      d0
        move.l  d0,(a1)+
        dbf     d7,.rgb
        bra.s   .done
.any:   moveq   #0,d6                           ; 16 bits, or grey and alpha: a pixel at a time
.one:   bsr     png_rgba
        lsl.w   #8,d0
        move.b  d1,d0
        swap    d0
        move.b  d2,d0
        lsl.w   #8,d0
        move.b  d3,d0
        move.l  d0,(a1)+
        addq.l  #1,d6
        dbf     d7,.one
        bra.s   .done
.values:
        lea     png_pal,a2                      ; a value of up to 8 bits: its colour
        cmp.w   #8,d1
        bne.s   .bits
.byte:  moveq   #0,d0
        move.b  (a0)+,d0
        move.l  (a2,d0.w*4),(a1)+
        dbf     d7,.byte
        bra.s   .done
.bits:  moveq   #1,d2                           ; several in a byte, the first in its highest bits
        lsl.w   d1,d2
        subq.w  #1,d2                           ; (a value's bits)
.more:  moveq   #0,d3
        move.b  (a0)+,d3
        moveq   #8,d4
.value: sub.w   d1,d4
        bmi.s   .more
        move.w  d3,d0
        lsr.w   d4,d0
        and.w   d2,d0
        move.l  (a2,d0.w*4),(a1)+
        dbf     d7,.value
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; NovaOS's colours (those that stay as they are: not 0–39, which the lines, the look and the
; accent change, but ink, 13, and from 40 on the icons' and the cube) found by their RGB: png_near,
; from the colour's hash, holds the first of them there, or the next free place's (each colour in
; png_pals)
png_nears:
        movem.l d0-d3/a0-a1,-(sp)
        lea     png_near,a0
        move.w  #(4096/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        lea     VID+VID_PALETTE,a0
        lea     png_pals,a1
        move.w  #255,d0
.pal:   move.l  (a0)+,d1
        and.l   #$FFFFFF,d1
        move.l  d1,(a1)+
        dbf     d0,.pal
        lea     png_near,a0
        lea     png_pals+8,a1
        moveq   #2,d3
.colour:
        move.l  (a1)+,d1
        cmp.w   #13,d3                          ; (ink: it stays)
        beq.s   .stays
        cmp.w   #40,d3
        blo.s   .next
.stays: move.l  d1,d0                           ; its hash: (rgb ^ rgb >> 12) & 4095
        lsr.l   #8,d0
        lsr.l   #4,d0
        eor.l   d1,d0
        and.w   #$FFF,d0
.free:  tst.b   (a0,d0.w)
        beq.s   .put
        addq.w  #1,d0
        and.w   #$FFF,d0
        bra.s   .free
.put:   move.b  d3,(a0,d0.w)
.next:  addq.w  #1,d3
        cmp.w   #256,d3
        blo.s   .colour
        movem.l (sp)+,d0-d3/a0-a1
        rts

; D0–D2 = red, green, blue → D3 = NovaOS's colour that is exactly it (Z clear), or Z set if none
png_exact:
        movem.l d4-d6/a4-a5,-(sp)
        moveq   #0,d4
        move.b  d0,d4
        lsl.w   #8,d4
        move.b  d1,d4
        lsl.l   #8,d4
        move.b  d2,d4                           ; $00RRGGBB
        move.l  d4,d5
        lsr.l   #8,d5
        lsr.l   #4,d5
        eor.l   d4,d5
        and.w   #$FFF,d5
        lea     png_near,a4
        lea     png_pals,a5
.probe: moveq   #0,d3
        move.b  (a4,d5.w),d3
        beq.s   .done                           ; (Z set: none)
        move.w  d3,d6
        lsl.w   #2,d6
        cmp.l   (a5,d6.w),d4
        beq.s   .found
        addq.w  #1,d5
        and.w   #$FFF,d5
        bra.s   .probe
.found: tst.w   d3                              ; (Z clear)
.done:  movem.l (sp)+,d4-d6/a4-a5
        rts

; Pixel D6 of the row A0 (8 or 16 bits a channel, no palette) → D0 = red, D1 = green, D2 = blue,
; D3 = alpha (0–255)
png_rgba:
        movem.l d4-d5/a3,-(sp)
        moveq   #0,d3
        move.b  #255,d3
        move.w  png_ctype,d4
        move.w  png_depth,d5
        lsr.w   #3,d5                           ; a channel's bytes: 1 or 2 (the first is the high one)
        moveq   #0,d0
        lea     png_channels(pc),a3
        move.b  (a3,d4.w),d0
        mulu.w  d5,d0
        mulu.w  d6,d0
        lea     (a0,d0.l),a3                    ; the pixel
        moveq   #0,d0
        move.b  (a3),d0
        add.w   d5,a3
        cmp.w   #0,d4                           ; grey
        beq.s   .grey
        cmp.w   #4,d4                           ; grey and alpha
        bne.s   .colour
        move.b  (a3),d3
.grey:  move.w  d0,d1
        move.w  d0,d2
        bra.s   .done
.colour:
        moveq   #0,d1
        move.b  (a3),d1
        add.w   d5,a3
        moveq   #0,d2
        move.b  (a3),d2
        add.w   d5,a3
        cmp.w   #6,d4                           ; RGBA
        bne.s   .done
        move.b  (a3),d3
.done:  movem.l (sp)+,d4-d5/a3
        rts

; ── Inflate (RFC 1951), after puff.c by Mark Adler: A0 = the packed data, D0 = its length,
; A1 = where it goes, D1 = room → D0 = its length unpacked, or −1. While it works: A5 the input,
; A6 its end, A4 the output, D7 the bits read and not used, D6 how many
inflate:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  sp,inf_sp
        move.l  a0,a5
        lea     (a0,d0.l),a6
        move.l  a1,a4
        move.l  a1,inf_start
        add.l   d1,a1
        move.l  a1,inf_end
        moveq   #0,d7
        moveq   #0,d6
.block: moveq   #1,d0
        bsr     inf_bits
        move.w  d0,-(sp)                        ; the last block?
        moveq   #2,d0
        bsr     inf_bits
        tst.w   d0
        bne.s   .packed
        bsr     inf_stored
        bra.s   .next
.packed:
        cmp.w   #1,d0
        bne.s   .dynamic
        bsr     inf_fixed
        bra.s   .next
.dynamic:
        cmp.w   #2,d0
        bne     inf_fail
        bsr     inf_dynamic
.next:  tst.w   (sp)+
        beq.s   .block
        move.l  a4,d0
        sub.l   inf_start,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts
inf_fail:
        move.l  inf_sp,sp
        moveq   #-1,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; D0 bits (0–16) → D0, the first read the lowest
inf_bits:
        move.l  d1,-(sp)
.fill:  cmp.w   d0,d6
        bge.s   .have
        cmp.l   a6,a5
        bhs     inf_fail
        moveq   #0,d1
        move.b  (a5)+,d1
        lsl.l   d6,d1
        or.l    d1,d7
        addq.w  #8,d6
        bra.s   .fill
.have:  moveq   #1,d1
        lsl.l   d0,d1
        subq.l  #1,d1
        and.l   d7,d1
        lsr.l   d0,d7
        sub.w   d0,d6
        move.l  d1,d0
        move.l  (sp)+,d1
        rts

; A stored block: its length, its complement, its bytes
inf_stored:
        movem.l d0-d1,-(sp)
.back:  cmp.w   #8,d6                           ; the whole bytes read ahead are given back, what is
        blo.s   .byte                           ; left of this one is dropped
        subq.l  #1,a5
        subq.w  #8,d6
        bra.s   .back
.byte:  moveq   #0,d7
        moveq   #0,d6
        move.l  a6,d0
        sub.l   a5,d0
        cmp.l   #4,d0
        blo     inf_fail
        moveq   #0,d0
        move.b  1(a5),d0
        lsl.w   #8,d0
        move.b  (a5),d0
        addq.l  #4,a5
        move.l  a6,d1
        sub.l   a5,d1
        cmp.l   d0,d1
        blo     inf_fail
        move.l  inf_end,d1
        sub.l   a4,d1
        cmp.l   d0,d1
        blo     inf_fail
        bra.s   .go
.copy:  move.b  (a5)+,(a4)+
.go:    subq.l  #1,d0
        bpl.s   .copy
        movem.l (sp)+,d0-d1
        rts

INF_FAST        equ     (2*(16+320))            ; in a table: the quick one, a long for each INF_QUICK bits:
INF_QUICK       equ     10                      ; $80 | the code's length | the symbol (a word), one under
INF_SIZE        equ     (1<<INF_QUICK)          ; 256; or its extra bits | the code's length | the shortest
                                                ; length or distance it is (a word, 0 at the block's
                                                ; end); 0 if the code is longer, or is none there is

; The Huffman table A0 (16 counts, then the symbols, words, then the quick table) from D0 code
; lengths at A1 (words), of literals and lengths; inf_condist: of distances
inf_condist:
        movem.l d0-d7/a2-a3,-(sp)
        lea     inf_dists(pc),a3
        bra.s   inf_table
inf_construct:
        movem.l d0-d7/a2-a3,-(sp)
        sub.l   a3,a3
inf_table:
        moveq   #15,d1
        move.l  a0,a2
.clear: clr.w   (a2)+
        dbf     d1,.clear
        move.w  d0,d1
        subq.w  #1,d1
        move.l  a1,a2
.count: move.w  (a2)+,d2
        add.w   d2,d2
        addq.w  #1,(a0,d2.w)
        dbf     d1,.count
        lea     inf_offs,a2                     ; where each length's symbols start
        clr.w   2(a2)
        moveq   #1,d1
.offs:  move.w  d1,d2
        add.w   d2,d2
        move.w  (a2,d2.w),d3
        add.w   (a0,d2.w),d3
        move.w  d3,2(a2,d2.w)
        addq.w  #1,d1
        cmp.w   #15,d1
        blo.s   .offs
        moveq   #0,d1                           ; the symbols, in order
.sym:   cmp.w   d0,d1
        bhs.s   .done
        move.w  d1,d2
        add.w   d2,d2
        move.w  (a1,d2.w),d2
        beq.s   .nosym
        add.w   d2,d2
        move.w  (a2,d2.w),d3
        addq.w  #1,(a2,d2.w)
        add.w   d3,d3
        move.w  d1,32(a0,d3.w)
.nosym: addq.w  #1,d1
        bra.s   .sym
        ; the quick table: each code of up to INF_QUICK bits, its bits reversed (they come lowest
        ; first), at every index that starts with them
.done:  lea     INF_FAST(a0),a2
        move.w  #INF_SIZE-1,d1
.clrf:  clr.l   (a2)+
        dbf     d1,.clrf
        lea     INF_FAST(a0),a2
        moveq   #0,d2                           ; the code
        moveq   #0,d3                           ; the next symbol in the list
        moveq   #1,d1                           ; the length
.flen:  move.w  d1,d4
        add.w   d4,d4
        move.w  (a0,d4.w),d4                    ; how many of this length
        bra.s   .fnext
.fsym:  move.w  d3,d5
        add.w   d5,d5
        move.w  32(a0,d5.w),d5                  ; the symbol
        addq.w  #1,d3
        cmp.w   #INF_QUICK,d1
        bhi.s   .fskip
        move.w  d2,d6                           ; its code reversed
        moveq   #0,d7
        move.w  d1,d0
        subq.w  #1,d0
.rev:   add.w   d7,d7
        lsr.w   #1,d6
        bcc.s   .zero
        addq.w  #1,d7
.zero:  dbf     d0,.rev
        move.l  a3,d0                           ; what it is: a distance …
        bne.s   .distance
        cmp.w   #256,d5                         ; … a literal …
        bhs.s   .length
        ext.l   d5
        bset    #31,d5
        bra.s   .entry
.length:
        sub.w   #256,d5                         ; … the end, or a length
        cmp.w   #29,d5
        bhi.s   .fskip                          ; (two are none)
        lea     inf_lens(pc),a2
        move.l  (a2,d5.w*4),d5
        bra.s   .listed
.distance:
        move.l  (a3,d5.w*4),d5
.listed:
        lea     INF_FAST(a0),a2
.entry: move.w  d1,d0                           ; and its code's length
        swap    d0
        clr.w   d0
        or.l    d0,d5
        moveq   #1,d0                           ; every 2^length from it
        lsl.w   d1,d0
.fill:  move.l  d5,(a2,d7.w*4)
        add.w   d0,d7
        cmp.w   #INF_SIZE,d7
        blo.s   .fill
.fskip: addq.w  #1,d2
.fnext: subq.w  #1,d4
        bpl.s   .fsym
        add.w   d2,d2
        addq.w  #1,d1
        cmp.w   #15,d1
        bls     .flen
        movem.l (sp)+,d0-d7/a2-a3
        rts

; A symbol by the table A0 → D0: a literal (or a code length) by the quick table, others a bit at
; a time
inf_decode:
        movem.l d1-d5/a1,-(sp)
.need:  cmp.w   #INF_QUICK,d6                   ; ten bits at hand: the quick table
        bhs.s   .quick
        cmp.l   a6,a5
        bhs.s   .slow                           ; at the end of the data: a bit at a time
        moveq   #0,d1
        move.b  (a5)+,d1
        lsl.l   d6,d1
        or.l    d1,d7
        addq.w  #8,d6
        bra.s   .need
.quick: move.w  d7,d1
        and.w   #INF_SIZE-1,d1
        lea     INF_FAST(a0),a1
        move.l  (a1,d1.w*4),d0
        bpl.s   .slow                           ; not a literal, or a longer code
        move.l  d0,d1
        swap    d1
        and.w   #15,d1
        lsr.l   d1,d7
        sub.w   d1,d6
        and.l   #$FF,d0
        movem.l (sp)+,d1-d5/a1
        rts
.slow:  moveq   #0,d1                           ; the code
        moveq   #0,d2                           ; the first code of this length
        moveq   #0,d3                           ; the index of its first symbol
        moveq   #1,d4                           ; the length
.len:   tst.w   d6
        bne.s   .bit
        cmp.l   a6,a5
        bhs     inf_fail
        moveq   #0,d7
        move.b  (a5)+,d7
        moveq   #8,d6
.bit:   moveq   #1,d5
        and.l   d7,d5
        lsr.l   #1,d7
        subq.w  #1,d6
        or.w    d5,d1
        move.w  d4,d5
        add.w   d5,d5
        move.w  (a0,d5.w),d5                    ; how many codes of this length
        move.w  d1,d0
        sub.w   d2,d0
        cmp.w   d5,d0
        blo.s   .found
        add.w   d5,d3
        add.w   d5,d2
        add.w   d2,d2
        add.w   d1,d1
        addq.w  #1,d4
        cmp.w   #15,d4
        bls.s   .len
        bra     inf_fail
.found: add.w   d3,d0
        add.w   d0,d0
        move.w  32(a0,d0.w),d0
        movem.l (sp)+,d1-d5/a1
        rts

; The symbols of a block, with the tables inf_lencode and inf_distcode, to its end: quickly
; (inf_quick) while there is plenty left of the data and of the room, then with every step looked at
inf_codes:
        movem.l d0-d4/a0-a1,-(sp)
        bsr     inf_quick
        bne     .done                           ; (the block's end came)
.sym:   lea     inf_lencode,a0
        bsr     inf_decode
        cmp.w   #256,d0
        blo     .literal
        beq     .done
        sub.w   #257,d0                         ; a length …
        cmp.w   #29,d0
        bhs     inf_fail
        move.w  d0,d2
        add.w   d0,d0
        lea     inf_lbase(pc),a1
        moveq   #0,d3                           ; (all of it: it is compared as a long)
        move.w  (a1,d0.w),d3
        lea     inf_lext(pc),a1
        moveq   #0,d0
        move.b  (a1,d2.w),d0
        beq.s   .nolx
        bsr     inf_bits
        add.w   d0,d3
.nolx:  lea     inf_distcode,a0                 ; … and a distance back
        bsr     inf_decode
        cmp.w   #30,d0
        bhs     inf_fail
        move.w  d0,d2
        add.w   d0,d0
        lea     inf_dbase(pc),a1
        moveq   #0,d4
        move.w  (a1,d0.w),d4
        lea     inf_dext(pc),a1
        moveq   #0,d0
        move.b  (a1,d2.w),d0
        beq.s   .nodx
        bsr     inf_bits
        add.l   d0,d4
.nodx:  move.l  a4,a1
        sub.l   d4,a1
        cmp.l   inf_start,a1
        blo     inf_fail
        move.l  inf_end,d0
        sub.l   a4,d0
        cmp.l   d3,d0
        blo     inf_fail
        subq.w  #1,d3
.copy:  move.b  (a1)+,(a4)+
        dbf     d3,.copy
        bra     .sym
.literal:
        cmp.l   inf_end,a4
        bhs     inf_fail
        move.b  d0,(a4)+
        bra     .sym
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; The same, quickly: until the block's end (→ Z clear), or until the data's end or the room's is
; near (→ Z set; what is read and written so far is as inf_codes has it). A2 and A3 are as far as the
; output and the input may be when they are looked at: when more bits are read for a symbol, and after
; each match. Between two looks come at most 31 literals or one match (258 bytes, and 3 more that its
; last long writes), and at most 10 bytes are read
inf_quick:
        movem.l d0-d5/a0-a3/a6,-(sp)
        move.l  inf_end,a2
        lea     -304(a2),a2
        lea     -16(a6),a3
        cmp.l   a3,a5                           ; near already?
        bhi     .far
        cmp.l   a2,a4
        bhi     .far
        lea     inf_lencode+INF_FAST,a0
        lea     inf_distcode+INF_FAST,a6
        move.l  inf_start,-(sp)
        moveq   #16,d4
        move.w  #INF_SIZE-1,d5
        moveq   #0,d3
.sym:   cmp.w   d4,d6                           ; 16 bits at hand (a code is at most 15)
        blo.s   .fill
.full:  move.w  d7,d1
        and.w   d5,d1
        move.l  (a0,d1.w*4),d0
        bpl.s   .length
        move.b  d0,(a4)+                        ; a literal
        swap    d0                              ; (its code's length: a shift takes the low 6 bits)
        lsr.l   d0,d7
        sub.b   d0,d6
        cmp.w   d4,d6
        bhs.s   .full
.fill:  cmp.l   a3,a5
        bhi     .near
        cmp.l   a2,a4
        bhi     .near
        moveq   #0,d0                           ; two more bytes, the first the lower
        move.w  (a5)+,d0
        ror.w   #8,d0
        lsl.l   d6,d0
        or.l    d0,d7
        add.w   d4,d6
        bra.s   .full
.length:
        move.w  d0,d3                           ; the shortest it is
        beq     .long                           ; (the end, or a longer code)
        swap    d0
        lsr.l   d0,d7
        sub.b   d0,d6
.lenext:
        lsr.w   #8,d0                           ; its extra bits
        beq.s   .lenok
        cmp.w   d0,d6                           ; (after a long code)
        bhs.s   .lenbits
        bsr     .more
.lenbits:
        moveq   #-1,d1
        lsl.l   d0,d1
        not.l   d1
        and.w   d7,d1
        add.w   d1,d3
        lsr.l   d0,d7
        sub.w   d0,d6
.lenok: cmp.w   d4,d6                           ; its distance
        bhs.s   .dist
        bsr     .more
.dist:  move.w  d7,d1
        and.w   d5,d1
        moveq   #0,d2
        move.l  (a6,d1.w*4),d0
        beq     .longdist
        move.w  d0,d2
        swap    d0
        lsr.l   d0,d7
        sub.b   d0,d6
.distext:
        lsr.w   #8,d0
        beq.s   .distok
        cmp.w   d0,d6
        bhs.s   .distbits
        bsr     .more
.distbits:
        moveq   #-1,d1
        lsl.l   d0,d1
        not.l   d1
        and.w   d7,d1
        add.w   d1,d2
        lsr.l   d0,d7
        sub.w   d0,d6
.distok:
        move.l  a4,a1                           ; from there
        sub.l   d2,a1
        cmp.l   (sp),a1
        blo     inf_fail
        subq.w  #4,d2
        blo.s   .close
        move.l  a4,d1                           ; four bytes at a time (a little too much is written
        add.l   d3,d1                           ; over by what comes next)
.four:  move.l  (a1)+,(a4)+
        subq.w  #4,d3
        bhi.s   .four
        move.l  d1,a4
.copied:
        moveq   #0,d3
        cmp.l   a3,a5
        bhi.s   .near
        cmp.l   a2,a4
        bls     .sym
        bra.s   .near
.close: move.l  a4,d1
        add.l   d3,d1
        addq.w  #3,d2                           ; nearer than that: one byte over and over …
        bne.s   .bytes
        moveq   #0,d0
        move.b  (a1),d0
        mulu.l  #$01010101,d0
.run:   move.l  d0,(a4)+
        subq.w  #4,d3
        bhi.s   .run
        move.l  d1,a4
        bra     .copied
.bytes: move.b  (a1)+,(a4)+                     ; … or two or three
        subq.w  #1,d3
        bne.s   .bytes
        bra     .copied
.near:  addq.l  #4,sp
.far:   moveq   #0,d0
        bra.s   .done
.end:   addq.l  #4,sp
        moveq   #1,d0
.done:  movem.l (sp)+,d0-d5/a0-a3/a6            ; (the flags stay)
        rts
        ; two more bytes, when fewer than 16 bits are left
.more:  move.l  d0,-(sp)
        moveq   #0,d0
        move.w  (a5)+,d0
        ror.w   #8,d0
        lsl.l   d6,d0
        or.l    d0,d7
        add.w   d4,d6
        move.l  (sp)+,d0
        rts
        ; no length in the quick table: the block's end, or a code that is longer than it has
.long:  swap    d0
        tst.w   d0
        beq.s   .longer
        lsr.l   d0,d7
        sub.w   d0,d6
        bra     .end
.longer:
        move.l  a0,-(sp)
        lea     inf_lencode,a0
        bsr     .slowly
        move.l  (sp)+,a0
        sub.w   #256,d0
        bhs.s   .longlen
        move.b  d0,(a4)+
        bra     .sym
.longlen:
        beq     .end
        cmp.w   #29,d0
        bhi     inf_fail
        lea     inf_lens(pc),a1
        move.l  (a1,d0.w*4),d0
        move.w  d0,d3
        swap    d0
        bra     .lenext
.longdist:
        move.l  a0,-(sp)
        lea     inf_distcode,a0
        bsr     .slowly
        move.l  (sp)+,a0
        cmp.w   #30,d0
        bhs     inf_fail
        lea     inf_dists(pc),a1
        move.l  (a1,d0.w*4),d0
        move.w  d0,d2
        swap    d0
        bra     .distext
.slowly:
        move.l  a6,-(sp)
        lea     16(a3),a6                       ; (the data's end)
        bsr     inf_decode
        move.l  (sp)+,a6
        rts

; A block with the fixed codes
inf_fixed:
        movem.l d0-d1/a0-a1,-(sp)
        lea     inf_lengths,a1
        move.w  #143,d1
.l8:    move.w  #8,(a1)+
        dbf     d1,.l8
        moveq   #111,d1
.l9:    move.w  #9,(a1)+
        dbf     d1,.l9
        moveq   #23,d1
.l7:    move.w  #7,(a1)+
        dbf     d1,.l7
        moveq   #7,d1
.l8b:   move.w  #8,(a1)+
        dbf     d1,.l8b
        lea     inf_lencode,a0
        lea     inf_lengths,a1
        move.w  #288,d0
        bsr     inf_construct
        lea     inf_lengths,a1
        moveq   #29,d1
.d5:    move.w  #5,(a1)+
        dbf     d1,.d5
        lea     inf_distcode,a0
        lea     inf_lengths,a1
        moveq   #30,d0
        bsr     inf_condist
        bsr     inf_codes
        movem.l (sp)+,d0-d1/a0-a1
        rts

; A block with its own codes: their lengths, themselves packed by a code of code lengths
inf_dynamic:
        movem.l d0-d5/a0-a2,-(sp)
        moveq   #5,d0
        bsr     inf_bits
        add.w   #257,d0
        move.w  d0,d3                           ; lengths and literals
        moveq   #5,d0
        bsr     inf_bits
        addq.w  #1,d0
        move.w  d0,d4                           ; distances
        moveq   #4,d0
        bsr     inf_bits
        addq.w  #4,d0
        move.w  d0,d5                           ; code length codes
        cmp.w   #286,d3
        bhi     inf_fail
        cmp.w   #30,d4
        bhi     inf_fail
        lea     inf_lengths,a1                  ; the code lengths' code
        moveq   #18,d1
.zero:  clr.w   (a1)+
        dbf     d1,.zero
        lea     inf_order(pc),a2
        lea     inf_lengths,a1
        moveq   #0,d2
.order: moveq   #3,d0
        bsr     inf_bits
        moveq   #0,d1
        move.b  (a2)+,d1
        add.w   d1,d1
        move.w  d0,(a1,d1.w)
        addq.w  #1,d2
        cmp.w   d5,d2
        blo.s   .order
        lea     inf_lencode,a0
        moveq   #19,d0
        bsr     inf_construct
        ; the lengths, with repeats
        move.w  d3,d5
        add.w   d4,d5                           ; all of them
        moveq   #0,d2                           ; how many so far
.len:   cmp.w   d5,d2
        bhs.s   .built
        lea     inf_lencode,a0
        bsr     inf_decode
        cmp.w   #16,d0
        bhs.s   .repeat
        move.w  d2,d1
        add.w   d1,d1
        move.w  d0,(a1,d1.w)
        addq.w  #1,d2
        bra.s   .len
.repeat:
        moveq   #0,d1                           ; the length repeated
        cmp.w   #16,d0
        bne.s   .zeros
        tst.w   d2
        beq     inf_fail
        move.w  d2,d1
        add.w   d1,d1
        move.w  -2(a1,d1.w),d1
        moveq   #2,d0
        bsr     inf_bits
        addq.w  #3,d0
        bra.s   .times
.zeros: cmp.w   #17,d0
        bne.s   .zeros18
        moveq   #3,d0
        bsr     inf_bits
        addq.w  #3,d0
        bra.s   .times
.zeros18:
        moveq   #7,d0
        bsr     inf_bits
        add.w   #11,d0
.times: move.w  d2,a2
        add.w   d0,a2
        cmp.w   d5,a2
        bhi     inf_fail
.put:   move.w  d2,a2
        add.w   a2,a2
        move.w  d1,(a1,a2.w)
        addq.w  #1,d2
        subq.w  #1,d0
        bne.s   .put
        bra.s   .len
.built: lea     inf_lencode,a0
        lea     inf_lengths,a1
        move.w  d3,d0
        bsr     inf_construct
        lea     inf_distcode,a0
        move.w  d3,d0
        add.w   d0,d0
        lea     (a1,d0.w),a1
        move.w  d4,d0
        bsr     inf_condist
        bsr     inf_codes
        movem.l (sp)+,d0-d5/a0-a2
        rts

inf_order:
        dc.b    16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15
        even
inf_lbase:
        dc.w    3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258
inf_lext:
        dc.b    0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0
        even
inf_dbase:
        dc.w    1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073
        dc.w    4097,6145,8193,12289,16385,24577
inf_dext:
        dc.b    0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13
        even
; the same for the quick tables, in one: the extra bits << 24 | the shortest
inf_lens:
        dc.l    0                               ; (the block's end)
        dc.l    $00000003,$00000004,$00000005,$00000006,$00000007,$00000008,$00000009,$0000000A,$0100000B,$0100000D
        dc.l    $0100000F,$01000011,$02000013,$02000017,$0200001B,$0200001F,$03000023,$0300002B,$03000033,$0300003B
        dc.l    $04000043,$04000053,$04000063,$04000073,$05000083,$050000A3,$050000C3,$050000E3,$00000102
inf_dists:
        dc.l    $00000001,$00000002,$00000003,$00000004,$01000005,$01000007,$02000009,$0200000D,$03000011,$03000019
        dc.l    $04000021,$04000031,$05000041,$05000061,$06000081,$060000C1,$07000101,$07000181,$08000201,$08000301
        dc.l    $09000401,$09000601,$0A000801,$0A000C01,$0B001001,$0B001801,$0C002001,$0C003001,$0D004001,$0D006001

        bss

png_raw:    ds.l    1                           ; (the program's: where it is unpacked)
png_idat:   ds.l    1
png_out:    ds.l    1
png_w:      ds.l    1
png_h:      ds.l    1
png_row:    ds.l    1
png_rows:   ds.l    1
png_bpp:    ds.w    1
png_count:  ds.w    1                           ; the pixels of a row − 1, as the filters go
png_bytes:  ds.w    1
png_depth:  ds.w    1
png_ctype:  ds.w    1
png_true:   ds.w    1                           ; (PNG_TRUE 2) 1: its pixels as they are
png_pal:    ds.l    256
png_pals:   ds.l    256                         ; NovaOS's colours, $00RRGGBB
png_near:   ds.b    4096
png_zeros:  ds.b    PNG_MAXW*8                  ; the row above the first, then a row's colours
inf_sp:     ds.l    1
inf_start:  ds.l    1
inf_end:    ds.l    1
inf_lencode:
            ds.w    16+320+(2*INF_SIZE)
inf_distcode:
            ds.w    16+320+(2*INF_SIZE)
inf_lengths:
            ds.w    320
inf_offs:   ds.w    17

        text
