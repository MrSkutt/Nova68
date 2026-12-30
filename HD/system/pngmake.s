; pngmake.s — a PNG made of a picture, of a byte a pixel with its palette or of all colours, and packed: deflate with the codes it has
; ready ("fixed") and each place's last likeness looked up, which makes a picture of windows and menus some
; tenth of its size.
;
;  Included in a program's code; it has its variables in the BSS itself.
;
;    png_make_file   A0 = the pixels, row by row. D0 × D1 = its size. A1 = its palette, 256 × $AARRGGBB (AA is not looked
;                    at), or 0: three bytes a pixel, red, green, blue. D2 = 1 if a palette's colour 0 is see-through,
;                    or 0. A2 = where the file goes: PNGF_ROOM + 9/8 of (a row's bytes + 1) × D1. A3 = PNGF_WORK +
;                    (a row's bytes + 1) × D1 bytes to work in, on an even address → D0 = the file's bytes

PNGF_WORK       equ     32768*4                 ; (where each three bytes were seen last)
PNGF_ROOM       equ     2048
PNGF_FAR        equ     32768                   ; how far back a likeness may be, and how long
PNGF_LONG       equ     258

png_make_file:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,pngf_from
        move.l  a1,pngf_pal
        move.l  a2,pngf_to
        move.l  a3,pngf_seen
        movem.l d0-d1,pngf_w
        move.w  d2,pngf_see
        move.l  a1,d1
        bne.s   .bytes
        clr.w   pngf_see
        mulu.l  #3,d0
.bytes: move.l  d0,pngf_row
        tst.w   pngf_ready
        bne.s   .ready
        move.w  #1,pngf_ready
        bsr     pngf_codes
.ready: move.l  pngf_to,a1
        move.l  #$89504E47,(a1)+
        move.l  #$0D0A1A0A,(a1)+
        move.l  #"IHDR",d0                      ; its size, 8 bits, a palette or not
        bsr     pngf_begin
        move.l  pngf_w,(a1)+
        move.l  pngf_h,(a1)+
        move.b  #8,(a1)+
        moveq   #3,d0
        tst.l   pngf_pal
        bne.s   .kind
        moveq   #2,d0
.kind:  move.b  d0,(a1)+
        clr.b   (a1)+
        clr.b   (a1)+
        clr.b   (a1)+
        bsr     pngf_end
        tst.l   pngf_pal
        beq.s   .solid
        move.l  #"PLTE",d0
        bsr     pngf_begin
        move.l  pngf_pal,a0
        move.w  #255,d1
.colour:
        addq.l  #1,a0
        move.b  (a0)+,(a1)+
        move.b  (a0)+,(a1)+
        move.b  (a0)+,(a1)+
        dbf     d1,.colour
        bsr     pngf_end
        tst.w   pngf_see
        beq.s   .solid
        move.l  #"tRNS",d0
        bsr     pngf_begin
        clr.b   (a1)+
        bsr     pngf_end
.solid: move.l  #"IDAT",d0
        bsr     pngf_begin
        move.b  #$78,(a1)+
        move.b  #$9C,(a1)+
        bsr     pngf_rows                       ; → A0 the rows, A5 their end
        move.l  d0,-(sp)
        bsr     pngf_pack
        move.l  (sp)+,d0                        ; their sum (Adler-32)
        moveq   #3,d1
.sum:   rol.l   #8,d0
        move.b  d0,(a1)+
        dbf     d1,.sum
        bsr     pngf_end
        move.l  #"IEND",d0
        bsr     pngf_begin
        bsr     pngf_end
        move.l  a1,d0
        sub.l   pngf_to,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; The rows, each after a 0 (no filter), put after the table of what was seen → A0, A5 their end, D0 Adler-32's sum
pngf_rows:
        movem.l d1-d6/a1-a2,-(sp)
        move.l  pngf_from,a1
        move.l  pngf_seen,a2
        add.l   #PNGF_WORK,a2
        move.l  a2,-(sp)
        moveq   #1,d4                           ; (its two sums)
        moveq   #0,d5
        move.l  #65521,d6
        move.l  pngf_h,d3
.row:   clr.b   (a2)+
        add.l   d4,d5
        move.l  pngf_row,d2
        moveq   #0,d0
.pixel: move.b  (a1)+,d0                        ; (a row of up to 5551 bytes: the sums have room for it)
        move.b  d0,(a2)+
        add.l   d0,d4
        add.l   d4,d5
        subq.l  #1,d2
        bne.s   .pixel
        divul.l d6,d1:d4                        ; what is over 65521
        move.l  d1,d4
        divul.l d6,d1:d5
        move.l  d1,d5
        subq.l  #1,d3
        bne.s   .row
        move.l  a2,a5
        move.l  d5,d0
        swap    d0
        move.w  d4,d0
        move.l  (sp)+,a0
        movem.l (sp)+,d1-d6/a1-a2
        rts

; The bytes from A0 to A5 packed at A1 (→ after them): one block of deflate's, with its fixed codes
pngf_pack:
        movem.l d0-d7/a0/a2-a4/a6,-(sp)
        move.l  pngf_seen,a6
        move.l  a6,a2
        move.w  #32767,d0
.clear: clr.l   (a2)+
        dbf     d0,.clear
        moveq   #0,d6                           ; the bits not yet a byte, and how many
        moveq   #0,d7
        moveq   #3,d0                           ; the last block, fixed codes
        moveq   #3,d1
        bsr     .put
.next:  cmp.l   a5,a0
        bhs     .end
        move.l  a5,d5                           ; (what is left, as long as a likeness may be)
        sub.l   a0,d5
        cmp.l   #3,d5
        blo     .literal
        bsr     .place                          ; where these three were last → A2, now here
        move.l  a2,d0
        beq     .literal
        move.l  a0,d2
        sub.l   a2,d2
        cmp.l   #PNGF_FAR,d2
        bhi     .literal
        cmp.l   #PNGF_LONG,d5
        bls.s   .most
        move.l  #PNGF_LONG,d5
.most:  move.l  a0,a3                           ; as far as they are alike, four at a time and then one
        lea     (a0,d5.l),a4
        move.l  a4,d4
        subq.l  #4,a4
.four:  cmp.l   a4,a3
        bhi.s   .same
        cmpm.l  (a2)+,(a3)+
        beq.s   .four
        subq.l  #4,a2
        subq.l  #4,a3
.same:  cmp.l   d4,a3
        bhs.s   .differ
        cmpm.b  (a2)+,(a3)+
        beq.s   .same
        subq.l  #1,a3
.differ:
        move.l  a3,d3
        sub.l   a0,d3
        cmp.l   #3,d3
        blo     .literal
        lea     pngf_lengths,a3                 ; how long …
        move.l  (a3,d3.l*4),d0
        move.l  d0,d1
        and.l   #$FFFF,d0
        swap    d1
        ext.l   d1
        bsr     .put
        subq.l  #1,d2                           ; … and how far back: a code of five bits, and the rest of it
        move.l  d2,d0
        moveq   #0,d4
        cmp.l   #4,d2
        blo.s   .near
        moveq   #0,d1                           ; (its highest bit, D1)
.high:  lsr.l   #1,d0
        addq.l  #1,d1
        cmp.l   #1,d0
        bne.s   .high
        move.l  d1,d4
        subq.l  #1,d4                           ; (D4 the bits after the two highest)
        move.l  d2,d0
        lsr.l   d4,d0
        and.l   #1,d0
        add.l   d1,d0
        add.l   d1,d0
.near:  lea     pngf_fives,a3
        moveq   #0,d1
        move.b  (a3,d0.l),d1
        move.l  d1,d0
        moveq   #5,d1
        bsr.s   .put
        tst.l   d4
        beq.s   .skip
        moveq   #1,d0
        lsl.l   d4,d0
        subq.l  #1,d0
        and.l   d2,d0
        move.l  d4,d1
        bsr.s   .put
.skip:  cmp.l   #32,d3                          ; past it, the last places of it seen
        blo.s   .past
        sub.l   #16,d3
        add.l   d3,a0
        moveq   #16,d3
.past:  addq.l  #1,a0
        subq.l  #1,d3
        beq     .next
        move.l  a5,d0
        sub.l   a0,d0
        cmp.l   #3,d0
        blo.s   .past
        bsr.s   .place
        bra.s   .past
.literal:
        moveq   #0,d0
        move.b  (a0)+,d0
        lea     pngf_literals,a3
        move.l  (a3,d0.l*4),d0
        move.l  d0,d1
        and.l   #$FFFF,d0
        swap    d1
        ext.l   d1
        bsr.s   .put
        bra     .next
.end:   moveq   #0,d0                           ; the block's end, and the last byte filled
        moveq   #7+7,d1
        bsr.s   .put
        movem.l (sp)+,d0-d7/a0/a2-a4/a6
        rts
; (D1 bits of D0 after those there are)
.put:   lsl.l   d7,d0
        or.l    d0,d6
        add.l   d1,d7
.byte:  cmp.l   #8,d7
        blo.s   .held
        move.b  d6,(a1)+
        lsr.l   #8,d6
        subq.l  #8,d7
        bra.s   .byte
.held:  rts
; (the three bytes at A0: where they were seen last → A2, or 0; now they are seen here. D0, D1 lost)
.place: moveq   #0,d0
        move.b  (a0),d0
        lsl.l   #5,d0
        move.b  1(a0),d1
        eor.b   d1,d0
        lsl.l   #5,d0
        move.b  2(a0),d1
        eor.b   d1,d0
        and.l   #$7FFF,d0
        move.l  (a6,d0.l*4),a2
        move.l  a0,(a6,d0.l*4)
        rts

; The fixed codes, once: each byte's and each length's as its bits go out (the lowest first), with how many
; there are in the upper word; the distances' five bits; and the CRC's table
pngf_codes:
        movem.l d0-d5/a0-a2,-(sp)
        lea     pngf_literals,a0
        moveq   #0,d5
.literal:
        move.l  d5,d0                           ; 0–143: eight bits from $30, the rest nine from $190
        add.l   #$30,d0
        moveq   #8,d1
        cmp.l   #144,d5
        blo.s   .code
        add.l   #$190-144-$30,d0
        moveq   #9,d1
.code:  bsr     .turned
        swap    d1
        or.l    d1,d0
        move.l  d0,(a0)+
        addq.l  #1,d5
        cmp.l   #256,d5
        blo.s   .literal
        lea     pngf_fives,a0
        moveq   #0,d5
.five:  move.l  d5,d0
        moveq   #5,d1
        bsr     .turned
        move.b  d0,(a0)+
        addq.l  #1,d5
        cmp.l   #32,d5
        blo.s   .five
        lea     pngf_lengths+(3*4),a0           ; a length: its code, 257 on, and so many bits after it
        lea     pngf_after,a1
        move.l  #257,d5
.length:
        moveq   #0,d4                           ; (the bits after it)
        move.b  (a1)+,d4
        moveq   #0,d3
.each:  move.l  d5,d0
        sub.l   #256,d0
        moveq   #7,d1
        cmp.l   #280,d5
        blo.s   .seven
        add.l   #$C0-24,d0
        moveq   #8,d1
.seven: bsr     .turned
        move.l  d3,d2
        lsl.l   d1,d2
        or.l    d2,d0
        add.l   d4,d1
        swap    d1
        or.l    d1,d0
        move.l  d0,(a0)+
        cmp.l   #pngf_lengths+((PNGF_LONG+1)*4),a0
        bhs.s   .crc
        addq.l  #1,d3
        moveq   #1,d0
        lsl.l   d4,d0
        cmp.l   d0,d3
        blo.s   .each
        addq.l  #1,d5
        cmp.l   #285,d5
        blo.s   .length
.crc:   move.l  #285-256+$C0-24,d0              ; (258 has a code of its own)
        moveq   #8,d1
        bsr     .turned
        swap    d1
        or.l    d1,d0
        move.l  d0,pngf_lengths+(PNGF_LONG*4)
        lea     pngf_crcs,a0
        moveq   #0,d0
.entry: move.l  d0,d1
        moveq   #7,d2
.bit:   lsr.l   #1,d1
        bcc.s   .even
        eor.l   #$EDB88320,d1
.even:  dbf     d2,.bit
        move.l  d1,(a0)+
        addq.l  #1,d0
        cmp.l   #256,d0
        blo.s   .entry
        movem.l (sp)+,d0-d5/a0-a2
        rts
; (D0, D1 bits of it, the other way round → D0)
.turned:
        movem.l d1-d2,-(sp)
        moveq   #0,d2
.turn:  lsr.l   #1,d0
        addx.l  d2,d2
        subq.l  #1,d1
        bne.s   .turn
        move.l  d2,d0
        movem.l (sp)+,d1-d2
        rts

; A chunk begun at A1, its kind D0 → A1 where its data goes; and ended at A1: its length, and its CRC after it
pngf_begin:
        move.l  a1,pngf_at
        clr.l   (a1)+
        move.l  d0,(a1)+
        rts
pngf_end:
        movem.l d0-d3/a0/a2,-(sp)
        move.l  pngf_at,a0
        move.l  a1,d0
        sub.l   a0,d0
        subq.l  #8,d0
        move.l  d0,(a0)+
        addq.l  #4,d0
        moveq   #-1,d1
        lea     pngf_crcs,a2
.byte:  move.b  (a0)+,d2
        eor.b   d1,d2
        and.l   #$FF,d2
        lsr.l   #8,d1
        move.l  (a2,d2.l*4),d3
        eor.l   d3,d1
        subq.l  #1,d0
        bne.s   .byte
        not.l   d1
        move.l  d1,(a1)+
        movem.l (sp)+,d0-d3/a0/a2
        rts

pngf_after:     dc.b    0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5     ; the bits after each length's code
        even

        bss
        even
pngf_from:      ds.l    1
pngf_pal:       ds.l    1
pngf_to:        ds.l    1
pngf_seen:      ds.l    1
pngf_w:         ds.l    1                       ; (these two together)
pngf_h:         ds.l    1
pngf_row:       ds.l    1                       ; a row's bytes
pngf_at:        ds.l    1                       ; the chunk being made
pngf_see:       ds.w    1
pngf_ready:     ds.w    1                       ; the codes are there
pngf_literals:  ds.l    256
pngf_lengths:   ds.l    PNGF_LONG+2             ; (from 3 on)
pngf_crcs:      ds.l    256
pngf_fives:     ds.b    32
        text
