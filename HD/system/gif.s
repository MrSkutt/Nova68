;  GIF pictures read: the first picture of a GIF (87a or 89a), its colours and its pixels, packed
;  by LZW, its rows one after another or interlaced. The machine reads it itself: Text TV shows
;  SVT Text's pages with it.
;
;  Included in a program's code; its tables are in the program's BSS (17 KB).
;
;  gif_decode: A0 = the file, D0 = its length, A1 = where its pixels go (a byte each: its colour's
;  number), D1 = the room there → D0 = width << 16 | height, or −1 (not a GIF, damaged, or more
;  pixels than the room). gif_pal: its 256 colours, a long each ($00RRGGBB); gif_clear: the number
;  of its see-through colour, or −1. One cut short is read as far as it goes, the rest colour 0.
;  The picture's data is gathered where its first block is (the file is not as it was).

gif_decode:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  sp,gif_sp
        move.l  a1,gif_out
        move.l  d1,gif_room
        lea     (a0,d0.l),a6                    ; its end
        cmp.l   #13,d0
        blo     .fail
        cmp.l   #"GIF8",(a0)
        bne     .fail
        move.w  #-1,gif_clear
        lea     gif_pal,a1                      ; no colours yet: black
        move.w  #255,d1
.black: clr.l   (a1)+
        dbf     d1,.black
        moveq   #0,d2
        move.b  10(a0),d2                       ; the screen's: has it colours of its own?
        lea     13(a0),a0
        btst    #7,d2
        beq.s   .blocks
        bsr     .table
        bne     .fail
.blocks:
        cmp.l   a6,a0                           ; a block: a picture, or something about it
        bhs     .fail
        move.b  (a0)+,d0
        cmp.b   #$2C,d0
        beq.s   .image
        cmp.b   #$21,d0
        bne     .fail
        lea     8(a0),a1
        cmp.l   a6,a1
        bhi     .fail
        cmp.b   #$F9,(a0)+                      ; how it is shown: a see-through colour, if it says
        bne.s   .skip
        btst    #0,1(a0)
        beq.s   .skip
        moveq   #0,d0
        move.b  4(a0),d0
        move.w  d0,gif_clear
.skip:  cmp.l   a6,a0                           ; its blocks, as far as an empty one
        bhs     .fail
        moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .blocks
        add.l   d0,a0
        bra.s   .skip
.image: lea     10(a0),a1                       ; where it is (not used), its size, its own colours
        cmp.l   a6,a1
        bhi     .fail
        moveq   #0,d4
        move.b  5(a0),d4
        lsl.w   #8,d4
        move.b  4(a0),d4                        ; its width …
        moveq   #0,d5
        move.b  7(a0),d5
        lsl.w   #8,d5
        move.b  6(a0),d5                        ; … and height
        moveq   #0,d2
        move.b  8(a0),d2
        lea     9(a0),a0
        tst.w   d4
        beq     .fail
        tst.w   d5
        beq     .fail
        move.l  d4,d0
        mulu.w  d5,d0                           ; its pixels
        cmp.l   gif_room,d0
        bhi     .fail
        move.l  d0,gif_left
        move.w  d4,gif_w
        move.w  d5,gif_h
        clr.w   gif_lace
        btst    #6,d2
        beq.s   .plain
        move.w  #1,gif_lace
.plain: btst    #7,d2
        beq.s   .coded
        bsr     .table
        bne     .fail
.coded: cmp.l   a6,a0
        bhs     .fail
        moveq   #0,d6
        move.b  (a0)+,d6                        ; the least bits of a code: 2 to 8
        cmp.b   #2,d6
        blo     .fail
        cmp.b   #8,d6
        bhi     .fail
        move.l  a0,a3                           ; its blocks' bytes gathered, one after another
        move.l  a0,a2
.gather:
        cmp.l   a6,a0
        bhs.s   .gathered
        moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .gathered
        lea     (a0,d0.l),a1
        cmp.l   a6,a1
        bls.s   .whole
        move.l  a6,d0                           ; (cut short: what there is of it)
        sub.l   a0,d0
        beq.s   .gathered
.whole: subq.w  #1,d0
.copy:  move.b  (a0)+,(a2)+
        dbf     d0,.copy
        bra.s   .gather
.gathered:
        move.l  gif_out,a4                      ; all of it colour 0 first
        move.l  gif_left,d0
.zero:  clr.b   (a4)+
        subq.l  #1,d0
        bne.s   .zero
        move.l  gif_out,a4
        clr.w   gif_row
        clr.w   gif_pass
        move.w  gif_w,gif_xleft
        lea     gif_prefix,a5
        lea     gif_suffix,a6
        moveq   #1,d5
        lsl.w   d6,d5                           ; the code that clears the table; the next one ends it
        move.w  d5,d0
        addq.w  #1,d0
        move.w  d0,gif_end
        moveq   #0,d7                           ; the bits read and not used yet, and how many
        moveq   #0,d3
        bsr     .reset

; A3 the packed bytes (as far as A2), D7 bits of them (D3 how many), D2 a code's bits, D5 the
; clearing code, D4 the next code free, D1 the code before (−1: none), A5 each code's code before
; it, A6 its last pixel, A4 where the next pixel goes
.next:  cmp.w   d2,d3                           ; a code: its bits, the lowest first
        bhs.s   .have
        cmp.l   a2,a3
        bhs     .done
        moveq   #0,d0
        move.b  (a3)+,d0
        lsl.l   d3,d0
        or.l    d0,d7
        addq.w  #8,d3
        bra.s   .next
.have:  move.l  d7,d0
        and.l   gif_mask,d0
        lsr.l   d2,d7
        sub.w   d2,d3
        cmp.w   d5,d0
        bne.s   .notclear
        bsr     .reset
        bra.s   .next
.notclear:
        cmp.w   gif_end,d0
        beq     .done
        tst.w   d1
        bpl.s   .string
        cmp.w   d5,d0                           ; the first after a clearing: a pixel as it is
        bhs     .done
        move.w  d0,d1
        move.b  d0,gif_first
        bsr     .put
        bra.s   .next
.string:
        move.w  d0,-(sp)                        ; (the code before, after this)
        lea     gif_stack,a1
        cmp.w   d4,d0
        blo.s   .walk
        bhi     .done                           ; (one not made yet: damaged)
        move.b  gif_first,(a1)+                 ; the one being made: the one before and its first pixel again
        move.w  d1,d0
.walk:  cmp.w   d5,d0                           ; its pixels, the last first
        blo.s   .first
        move.b  (a6,d0.w),(a1)+
        move.w  (a5,d0.w*2),d0
        cmp.l   #gif_stack+4096,a1
        blo.s   .walk
        bra     .done                           ; (codes that go round: damaged)
.first: move.b  d0,gif_first
        move.b  d0,(a1)+
.pop:   move.b  -(a1),d0
        bsr     .put
        cmp.l   #gif_stack,a1
        bhi.s   .pop
        cmp.w   #4096,d4                        ; a new code: the one before and this one's first pixel
        bhs.s   .full
        move.w  d1,(a5,d4.w*2)
        move.b  gif_first,(a6,d4.w)
        addq.w  #1,d4
        move.l  gif_mask,d0                     ; (all the codes of so many bits made: a bit more)
        addq.l  #1,d0
        cmp.w   d0,d4
        bne.s   .full
        cmp.w   #12,d2
        bhs.s   .full
        addq.w  #1,d2
        add.l   d0,d0
        subq.l  #1,d0
        move.l  d0,gif_mask
.full:  move.w  (sp)+,d1
        bra     .next

.done:  move.l  gif_sp,sp
        moveq   #0,d0
        move.w  gif_w,d0
        swap    d0
        move.w  gif_h,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts
.fail:  move.l  gif_sp,sp
        moveq   #-1,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; The table cleared: codes of the least bits and one more, the next free after the two of its own
.reset: move.w  d6,d2
        addq.w  #1,d2
        moveq   #1,d0
        lsl.l   d2,d0
        subq.l  #1,d0
        move.l  d0,gif_mask
        move.w  d5,d4
        addq.w  #2,d4
        moveq   #-1,d1
        rts

; The pixel D0 put, and on to the next one's place: along its row, then the next row (interlaced:
; every eighth from 0, every eighth from 4, every fourth from 2, every second from 1). The last
; one put: done
.put:   move.b  d0,(a4)+
        subq.l  #1,gif_left
        beq     .done
        subq.w  #1,gif_xleft
        bne.s   .putted
        move.w  gif_w,gif_xleft
        tst.w   gif_lace
        beq.s   .putted
        movem.l d0-d1,-(sp)
        move.w  gif_pass,d1
        moveq   #8,d0
        cmp.w   #2,d1
        blo.s   .step
        bne.s   .second
        moveq   #4,d0
        bra.s   .step
.second:
        moveq   #2,d0
.step:  add.w   gif_row,d0
.fits:  cmp.w   gif_h,d0
        blo.s   .row
        addq.w  #1,d1                           ; the next pass: where it starts
        moveq   #4,d0
        cmp.w   #1,d1
        beq.s   .fits
        moveq   #2,d0
        cmp.w   #2,d1
        beq.s   .fits
        moveq   #1,d0
        cmp.w   #3,d1
        beq.s   .fits
        moveq   #0,d0                           ; (more than it has rows for: from the top again)
        moveq   #0,d1
.row:   move.w  d1,gif_pass
        move.w  d0,gif_row
        mulu.w  gif_w,d0
        move.l  gif_out,a4
        add.l   d0,a4
        movem.l (sp)+,d0-d1
.putted:
        rts

; Colours read at A0, 2 << (D2's lowest three bits) of them, into gif_pal → Z set if they were there
.table: and.w   #7,d2
        moveq   #2,d0
        lsl.w   d2,d0
        move.w  d0,d1
        mulu.w  #3,d1
        lea     (a0,d1.l),a1
        cmp.l   a6,a1
        bhi.s   .short
        lea     gif_pal,a1
        subq.w  #1,d0
.colour:
        moveq   #0,d1
        move.b  (a0)+,d1
        lsl.l   #8,d1
        move.b  (a0)+,d1
        lsl.l   #8,d1
        move.b  (a0)+,d1
        move.l  d1,(a1)+
        dbf     d0,.colour
        moveq   #0,d0
        rts
.short: moveq   #1,d0
        rts

        bss

gif_pal:    ds.l    256                         ; its colours, $00RRGGBB
gif_sp:     ds.l    1
gif_out:    ds.l    1
gif_room:   ds.l    1
gif_left:   ds.l    1                           ; pixels still to come
gif_mask:   ds.l    1                           ; a code's bits, all set
gif_w:      ds.w    1
gif_h:      ds.w    1
gif_clear:  ds.w    1                           ; its see-through colour's number, or −1
gif_lace:   ds.w    1                           ; its rows are interlaced
gif_row:    ds.w    1
gif_pass:   ds.w    1
gif_xleft:  ds.w    1                           ; pixels left of the row
gif_end:    ds.w    1                           ; the code that ends it
gif_first:  ds.w    1                           ; the first pixel of the code before (a byte)
gif_prefix: ds.w    4096                        ; each code's code before it …
gif_suffix: ds.b    4096                        ; … and its last pixel
gif_stack:  ds.b    4100                        ; a code's pixels, the last first

        text
