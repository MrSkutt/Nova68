;  PNG pictures read: the chunks, inflate, the filters, the pixels in NovaOS's colours. NovaOS
;  reads them with it (a picture's window, the desktop's picture), and so does Paint.
;
;  Included in a program's code, it needs from the program:
;    PNG_MAXW, PNG_MAXH, PNG_PIXELS   the largest picture it takes (its width, height, pixels)
;    PNG_RAW_MAX                      png_raw's room: (width × 8 + 1) × height bytes at most
;    png_raw                          (set to) where its pixels are unpacked
;    dither                           NovaOS's dither.bin: the colour cube's parts for each place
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
        bra.s   .idatgo                         ; chunks' lengths, kinds and CRCs
.idat:  move.b  (a4)+,(a2)+
.idatgo:
        subq.l  #1,d1
        bpl.s   .idat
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
; first row has a row of zeros above it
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
        move.l  png_h,png_rows
.row:   moveq   #0,d6
        move.b  (a0)+,d6                        ; its filter
        move.l  png_row,d5                      ; its bytes
        move.l  d5,d7
        sub.l   d3,d7                           ; those after the first pixel
        cmp.w   #1,d6
        beq.s   .sub
        cmp.w   #2,d6
        beq.s   .up
        cmp.w   #3,d6
        beq     .avg
        cmp.w   #4,d6
        beq     .paeth
        tst.w   d6
        bne     .done                           ; not a PNG filter
        bra     .next
        ; sub: the byte a pixel to the left added
.sub:   lea     (a0,d3.l),a2
        move.l  a0,a3
        bra.s   .subgo
.subl:  move.b  (a3)+,d0
        add.b   d0,(a2)+
.subgo: subq.l  #1,d7
        bpl.s   .subl
        bra     .next
        ; up: the byte above
.up:    move.l  a0,a2
        move.l  a1,a3
        move.l  d5,d7
        bra.s   .upgo
.upl:   move.b  (a3)+,d0
        add.b   d0,(a2)+
.upgo:  subq.l  #1,d7
        bpl.s   .upl
        bra     .next
        ; average: half of left and above (the first pixel: half of above)
.avg:   move.l  a0,a2
        move.l  a1,a4
        move.w  d3,d4
        bra.s   .avg1go
.avg1:  move.b  (a4)+,d0
        lsr.b   #1,d0
        add.b   d0,(a2)+
.avg1go:
        dbf     d4,.avg1
        move.l  a0,a3
        bra.s   .avggo
.avgl:  moveq   #0,d0
        move.b  (a3)+,d0
        moveq   #0,d1
        move.b  (a4)+,d1
        add.w   d1,d0
        lsr.w   #1,d0
        add.b   d0,(a2)+
.avggo: subq.l  #1,d7
        bpl.s   .avgl
        bra     .next
        ; Paeth: whichever of left, above and above-left is nearest left + above − above-left
.paeth: move.l  a0,a2
        move.l  a1,a4
        move.w  d3,d4                           ; the first pixel: above (left and above-left are 0)
        bra.s   .p1go
.p1:    move.b  (a4)+,d0
        add.b   d0,(a2)+
.p1go:  dbf     d4,.p1
        move.l  a0,a3                           ; left
        move.l  a1,a5                           ; above-left
        bra.s   .pgo
.pl:    moveq   #0,d0
        move.b  (a3)+,d0                        ; a
        moveq   #0,d1
        move.b  (a4)+,d1                        ; b
        moveq   #0,d2
        move.b  (a5)+,d2                        ; c
        move.w  d1,d4                           ; pa = |b − c|
        sub.w   d2,d4
        bpl.s   .pa
        neg.w   d4
.pa:    move.w  d0,d5                           ; pb = |a − c|
        sub.w   d2,d5
        bpl.s   .pb
        neg.w   d5
.pb:    move.w  d0,d6                           ; pc = |a + b − 2c|
        add.w   d1,d6
        sub.w   d2,d6
        sub.w   d2,d6
        bpl.s   .pc
        neg.w   d6
.pc:    cmp.w   d5,d4
        bhi.s   .notA
        cmp.w   d6,d4
        bhi.s   .notA
        add.b   d0,(a2)+
        bra.s   .pgo
.notA:  cmp.w   d6,d5
        bhi.s   .isC
        add.b   d1,(a2)+
        bra.s   .pgo
.isC:   add.b   d2,(a2)+
.pgo:   subq.l  #1,d7
        bpl.s   .pl
.next:  move.l  a0,a1                           ; this row is above the next
        add.l   png_row,a0                      ; at the next one's filter byte
        subq.l  #1,png_rows
        bne     .row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The unfiltered rows → png_out: each pixel NovaOS's colour if it has it, else dithered in the
; cube; 0 if see-through
png_pixels:
        movem.l d0-d7/a0-a6,-(sp)
        bsr     png_nears
        move.l  png_out,a1
        lea     dither,a2                       ; the cube's parts: red (+ the cube's start), green, blue
        lea     4096(a2),a5
        lea     8192(a2),a6
        move.l  png_raw,a0
        addq.l  #1,a0                           ; the first row, after its filter byte
        moveq   #0,d7                           ; y
        cmp.w   #8,png_depth                    ; 8-bit RGB and RGBA, the most of them: quicker
        bne.s   .row
        cmp.w   #6,png_ctype
        beq     .quick
        cmp.w   #2,png_ctype
        beq     .quick
.row:   moveq   #0,d6                           ; x
.px:    bsr     png_rgba                        ; → D0–D3 = r, g, b, a
        cmp.w   #128,d3
        blo.s   .clear
        bsr     png_exact                       ; NovaOS's own colour: itself
        bne.s   .put
        move.w  d7,d4                           ; the place in the Bayer matrix
        and.w   #3,d4
        lsl.w   #2,d4
        move.w  d6,d5
        and.w   #3,d5
        or.w    d5,d4
        lsl.w   #8,d4
        move.w  d4,d5
        add.w   d0,d5
        move.b  (a2,d5.w),d3
        move.w  d4,d5
        add.w   d1,d5
        add.b   (a5,d5.w),d3
        add.w   d2,d4
        add.b   (a6,d4.w),d3
.put:   move.b  d3,(a1)+
        bra.s   .nextpx
.clear: clr.b   (a1)+
.nextpx:
        addq.l  #1,d6
        cmp.l   png_w,d6
        blo.s   .px
        add.l   png_row,a0
        addq.l  #1,a0
        addq.l  #1,d7
        cmp.l   png_h,d7
        blo.s   .row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
.quick: move.l  a0,a3                           ; the row
        move.w  d7,d5                           ; its place in the Bayer matrix, × 256
        and.w   #3,d5
        lsl.w   #8,d5
        lsl.w   #2,d5
        moveq   #0,d6
.qpx:   moveq   #0,d0
        move.b  (a3)+,d0
        moveq   #0,d1
        move.b  (a3)+,d1
        moveq   #0,d2
        move.b  (a3)+,d2
        cmp.w   #6,png_ctype
        bne.s   .opaque
        cmp.b   #128,(a3)+
        blo.s   .qclear
.opaque:
        bsr     png_exact
        bne.s   .qput
        move.w  d6,d4
        and.w   #3,d4
        lsl.w   #8,d4
        or.w    d5,d4
        add.w   d4,d0
        add.w   d4,d1
        add.w   d4,d2
        move.b  (a2,d0.w),d3
        add.b   (a5,d1.w),d3
        add.b   (a6,d2.w),d3
.qput:  move.b  d3,(a1)+
        bra.s   .qnext
.qclear:
        clr.b   (a1)+
.qnext: addq.l  #1,d6
        cmp.l   png_w,d6
        blo.s   .qpx
        add.l   png_row,a0
        addq.l  #1,a0
        addq.l  #1,d7
        cmp.l   png_h,d7
        blo.s   .quick
        bra.s   .done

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

; Pixel D6 of the row A0 → D0 = red, D1 = green, D2 = blue, D3 = alpha (0–255)
png_rgba:
        movem.l d4-d5/a3,-(sp)
        moveq   #0,d3
        move.b  #255,d3
        move.w  png_ctype,d4
        move.w  png_depth,d5
        cmp.w   #8,d5
        blo.s   .bits
        cmp.w   #3,d4
        beq.s   .bits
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
        bra.s   .done
        ; under 8 bits, or a palette: the value from its bits
.bits:  move.l  d6,d0
        mulu.w  d5,d0                           ; the bit where it starts
        move.l  d0,d1
        lsr.l   #3,d1
        moveq   #0,d2
        move.b  (a0,d1.l),d2
        and.w   #7,d0
        add.w   d5,d0
        neg.w   d0
        addq.w  #8,d0                           ; shifted down by 8 − depth − its bit
        lsr.w   d0,d2
        moveq   #1,d0
        lsl.w   d5,d0
        subq.w  #1,d0
        and.w   d0,d2                           ; the value
        cmp.w   #3,d4
        beq.s   .palette
        mulu.w  #255,d2                         ; grey: 0 – 255
        divu.w  d0,d2
        move.w  d2,d0
        move.w  d2,d1
        bra.s   .done
.palette:
        lsl.w   #2,d2
        lea     png_pal,a3
        move.l  (a3,d2.w),d0
        moveq   #0,d3
        rol.l   #8,d0
        move.b  d0,d3                           ; alpha
        rol.l   #8,d0
        moveq   #0,d1
        moveq   #0,d2
        move.b  d0,d1                           ; (red, for now)
        rol.l   #8,d0
        move.b  d0,d2                           ; (green)
        rol.l   #8,d0
        and.l   #$FF,d0                         ; blue
        exg     d0,d1                           ; red, green, blue in order
        exg     d1,d2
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
        moveq   #0,d7                           ; what is left of this byte is dropped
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

INF_FAST        equ     (2*(16+320))            ; in a table: the quick one, 512 words: symbol | length << 12

; The Huffman table A0 (16 counts, then the symbols, words, then the quick table) from D0 code
; lengths at A1 (words)
inf_construct:
        movem.l d0-d7/a2,-(sp)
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
        ; the quick table: each code of up to 9 bits, its bits reversed (they come lowest first),
        ; at every index that starts with them
.done:  lea     INF_FAST(a0),a2
        move.w  #511,d1
.clrf:  clr.w   (a2)+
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
        cmp.w   #9,d1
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
        move.w  d1,d0                           ; the entry
        lsl.w   #8,d0
        lsl.w   #4,d0
        or.w    d0,d5
        moveq   #1,d0                           ; every 2^length from it
        lsl.w   d1,d0
.fill:  move.w  d7,d6
        add.w   d6,d6
        move.w  d5,(a2,d6.w)
        add.w   d0,d7
        cmp.w   #512,d7
        blo.s   .fill
.fskip: addq.w  #1,d2
.fnext: subq.w  #1,d4
        bpl.s   .fsym
        add.w   d2,d2
        addq.w  #1,d1
        cmp.w   #15,d1
        bls.s   .flen
        movem.l (sp)+,d0-d7/a2
        rts

; A symbol by the table A0 → D0, a bit at a time
inf_decode:
        movem.l d1-d5/a1,-(sp)
.need:  cmp.w   #9,d6                           ; nine bits at hand: the quick table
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
        and.w   #511,d1
        add.w   d1,d1
        lea     INF_FAST(a0),a1
        move.w  (a1,d1.w),d0
        beq.s   .slow                           ; a longer code
        move.w  d0,d1
        lsr.w   #8,d1
        lsr.w   #4,d1
        lsr.l   d1,d7
        sub.w   d1,d6
        and.w   #$1FF,d0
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

; The symbols of a block, with the tables inf_lencode and inf_distcode, to its end
inf_codes:
        movem.l d0-d4/a0-a1,-(sp)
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
        bsr     inf_construct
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
        bsr     inf_construct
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

        bss

png_raw:    ds.l    1                           ; (the program's: where it is unpacked)
png_idat:   ds.l    1
png_out:    ds.l    1
png_w:      ds.l    1
png_h:      ds.l    1
png_row:    ds.l    1
png_rows:   ds.l    1
png_bpp:    ds.w    1
png_depth:  ds.w    1
png_ctype:  ds.w    1
png_pal:    ds.l    256
png_pals:   ds.l    256                         ; NovaOS's colours, $00RRGGBB
png_near:   ds.b    4096
png_zeros:  ds.b    PNG_MAXW*8
inf_sp:     ds.l    1
inf_start:  ds.l    1
inf_end:    ds.l    1
inf_lencode:
            ds.w    16+320+512
inf_distcode:
            ds.w    16+320+512
inf_lengths:
            ds.w    320
inf_offs:   ds.w    17

        text
