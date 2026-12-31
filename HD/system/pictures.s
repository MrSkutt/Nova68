; pictures.s — pictures shown by the names of their files: a PNG, an .n68i, or a drawing of Draft's (an .n68d). Each is
; read once, as red, green, blue and how much of it is there (a drawing as the picture of lines Draft has put in its
; file: vector.s), and made as large as it is to be seen from that. Show has its slides' pictures with it, and Cards
; its cards'.
;
;  Included in a program's code, with png.s and vector.s; it has its variables in the BSS itself. It needs PICS (how
;  many are kept: the one not seen for longest is let go for another), hardware.i, nova68.i, and keep: the path of the
;  program's own file, which the pictures' may be told from.
;
;    pic_kept     A0 = a path from the drive's top → A3 its place among those kept, read now if it is not there:
;                 PI_STATE 1 a picture, 2 a drawing, −1 it could not be read (pic_bad: why, a text); PI_W, PI_H its size
;    pic_sized    A3 = that, D3 × D4 → A0 its pixels so large; Z set if there was no memory
;    pic_changed  A0 = a path: the file is another now
;    pics_forget  all their memory given back
;    pic_whole_path, pic_beside   a path as the program's file has it, and from the drive's top
;    pic_scrapped what was copied in Paint, Draft, Solid, Folio or Calc as a file of its own beside the program's →
;                 pic_new its path; Z set if there was none, and D0 a text that says why
;    file_whole   A0 = a path → pic_file its bytes (ROM_MEMFREE them), D7 how many; Z set if it could not be read

PIC_FILE_MAX    equ     $1000000
PNG_MAXW        equ     1920
PNG_MAXH        equ     1200
PNG_PIXELS      equ     (PNG_MAXW*PNG_MAXH)
PNG_RAW_MAX     equ     ((PNG_MAXW*8)+1)*PNG_MAXH
PNG_TRUE        equ     1
PI_STATE        equ     0                       ; W  0 none, 1 read, 2 a drawing, −1 it could not be read
PI_W            equ     4                       ; L
PI_H            equ     8                       ; L
PI_RGB          equ     12                      ; L  its pixels, or the drawing's picture of lines
PI_USED         equ     16                      ; L  when it was last seen
PI_SIZES        equ     20                      ; three × as it is seen (pic_place): PV_…
PV_W            equ     0                       ; W
PV_H            equ     2                       ; W
PV_GROUND       equ     4                       ; L  (what is half there: the ground through it)
PV_PTR          equ     8                       ; L
PV_SIZE         equ     12
PI_NAME         equ     56
PIC_PATH        equ     384                     ; its path's bytes, at most
PI_SIZE         equ     (PI_NAME+PIC_PATH)

        text

; ── Kept ─────────────────────────────────────────────────────────────────────

; The picture whose path from the drive's top is A0 → A3 its place among those kept, read now if it is not there
pic_kept:
        movem.l d0-d2/a0-a1,-(sp)
        addq.l  #1,pic_clock
        lea     pics,a3
        moveq   #PICS-1,d2
.each:  tst.w   PI_STATE(a3)
        beq.s   .next
        lea     PI_NAME(a3),a1
        bsr     pic_same
        beq.s   .there
.next:  lea     PI_SIZE(a3),a3
        dbf     d2,.each
        bsr     pic_oldest
        bsr     pic_forget
        lea     PI_NAME(a3),a1
        move.w  #PIC_PATH-2,d0
.name:  move.b  (a0)+,(a1)+
        dbeq    d0,.name
        clr.b   (a1)
        bsr     pic_read
.there: move.l  pic_clock,PI_USED(a3)
        movem.l (sp)+,d0-d2/a0-a1
        rts

; The file A0 has changed: read again when it is seen next
pic_changed:
        movem.l d2/a1/a3,-(sp)
        lea     pics,a3
        moveq   #PICS-1,d2
.each:  tst.w   PI_STATE(a3)
        beq.s   .next
        lea     PI_NAME(a3),a1
        bsr.s   pic_same
        bne.s   .next
        bsr     pic_forget
.next:  lea     PI_SIZE(a3),a3
        dbf     d2,.each
        movem.l (sp)+,d2/a1/a3
        rts

; The texts A0 and A1 the same → Z set
pic_same:
        movem.l d0/a0-a1,-(sp)
.char:  move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .done
        tst.b   d0
        bne.s   .char
.done:  movem.l (sp)+,d0/a0-a1
        rts

; An empty place, or the one not seen for longest → A3
pic_oldest:
        movem.l d0-d1/a0,-(sp)
        lea     pics,a0
        move.l  a0,a3
        moveq   #-1,d1
        moveq   #PICS-1,d0
.each:  tst.w   PI_STATE(a0)
        beq.s   .this
        cmp.l   PI_USED(a0),d1
        bls.s   .next
        move.l  PI_USED(a0),d1
        move.l  a0,a3
.next:  lea     PI_SIZE(a0),a0
        dbf     d0,.each
        bra.s   .done
.this:  move.l  a0,a3
.done:  movem.l (sp)+,d0-d1/a0
        rts

; A3's memory given back, and it is none
pic_forget:
        movem.l d0-d1/a0-a1,-(sp)
        lea     PI_RGB(a3),a1
        bsr.s   .free
        lea     PI_SIZES+PV_PTR(a3),a1
        moveq   #2,d1
.size:  bsr.s   .free
        lea     PV_SIZE(a1),a1
        dbf     d1,.size
        clr.w   PI_STATE(a3)
        movem.l (sp)+,d0-d1/a0-a1
        rts
.free:  move.l  (a1),d0
        beq.s   .none
        clr.l   (a1)
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  rts

; All of them
pics_forget:
        movem.l d0/a3,-(sp)
        lea     pics,a3
        moveq   #PICS-1,d0
.each:  bsr     pic_forget
        lea     PI_SIZE(a3),a3
        dbf     d0,.each
        movem.l (sp)+,d0/a3
        rts

; D1 bytes → D0 where, or 0; those not seen for longest let go for it, but not A3's
pic_memory:
        movem.l d1-d3/a0-a1,-(sp)
.again: moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        bne.s   .done
        lea     pics,a0
        sub.l   a1,a1
        moveq   #-1,d2
        moveq   #PICS-1,d3
.each:  tst.w   PI_STATE(a0)
        ble.s   .next
        cmp.l   a3,a0
        beq.s   .next
        cmp.l   PI_USED(a0),d2
        bls.s   .next
        move.l  PI_USED(a0),d2
        move.l  a0,a1
.next:  lea     PI_SIZE(a0),a0
        dbf     d3,.each
        move.l  a1,d2
        beq.s   .done
        exg     a1,a3
        bsr     pic_forget
        exg     a1,a3
        bra.s   .again
.done:  movem.l (sp)+,d1-d3/a0-a1
        tst.l   d0
        rts

; ── Read ─────────────────────────────────────────────────────────────────────

; The file A3 names read → PI_STATE says whether it could be
pic_read:
        movem.l d0-d7/a0-a6,-(sp)
        move.w  #-1,PI_STATE(a3)
        clr.l   pic_file
        move.l  #txt_badpic,pic_bad
        lea     PI_NAME(a3),a0
        bsr     file_whole                      ; → pic_file, D7 its length
        beq     .done
        move.l  pic_file,a2
        cmp.l   #32,d7
        blo     .done
        cmp.l   #"N68D",(a2)
        beq     .drawing
        cmp.l   #40,d7
        blo     .done
        cmp.l   #"N68I",(a2)
        beq     .n68i
        cmp.l   #$89504E47,(a2)                 ; a PNG: its size first
        bne     .done
        move.l  16(a2),d1
        move.l  20(a2),d2
        move.l  #PNG_MAXW,d3
        move.l  #PNG_MAXH,d4
        bsr     .room
        beq     .done
        move.l  #PNG_RAW_MAX,d1
        bsr     pic_memory
        beq     .done
        move.l  d0,png_raw
        move.l  a2,a0
        move.l  d7,d0
        move.l  PI_RGB(a3),a1
        bsr     png_decode
        move.l  d0,d5
        move.l  png_raw,a0
        rom     ROM_MEMFREE
        tst.l   d5
        bmi     .done
        bra     .read
        ; an .n68i: a byte a pixel, its first frame
.n68i:  cmp.w   #IMGF_INDEXED,IMG_FORMAT(a2)
        bne     .done
        moveq   #0,d1
        move.w  IMG_W(a2),d1
        moveq   #0,d2
        move.w  IMG_H(a2),d2
        moveq   #0,d0                           ; its palette and its pixels: all in the file?
        move.w  IMG_COLOURS(a2),d0
        cmp.l   #256,d0
        bhi     .done
        lsl.l   #2,d0
        add.l   #IMG_PALETTE,d0
        cmp.l   d7,d0
        bhi     .done
        move.l  d1,d0
        mulu.l  d2,d0
        add.l   IMG_DATA(a2),d0
        bcs     .done
        cmp.l   d7,d0
        bhi     .done
        move.l  #PNG_MAXW,d3
        move.l  #PNG_MAXH,d4
        bsr     .room
        beq     .done
        lea     VID+VID_PALETTE,a0              ; each colour: NovaOS's own …
        lea     pic_pal,a1
        move.w  #255,d0
.own:   move.l  (a0)+,d3
        lsl.l   #8,d3
        st      d3
        move.l  d3,(a1)+
        dbf     d0,.own
        lea     pic_pal,a1
        moveq   #0,d0                           ; … but the picture's where it has its own
        move.w  IMG_FIRST(a2),d0
        move.w  IMG_COLOURS(a2),d4
        lea     IMG_PALETTE(a2),a0
.pal:   tst.w   d4
        beq.s   .pald
        cmp.l   #256,d0
        bhs.s   .pald
        move.l  (a0)+,d3
        rol.l   #8,d3
        move.l  d3,(a1,d0.l*4)
        addq.l  #1,d0
        subq.w  #1,d4
        bra.s   .pal
.pald:  clr.l   (a1)                            ; (0: see-through)
        move.l  a2,a0
        add.l   IMG_DATA(a2),a0
        move.l  PI_RGB(a3),a2
        mulu.l  d1,d2
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        move.l  (a1,d0.l*4),(a2)+
        subq.l  #1,d2
        bne.s   .pixel
.read:  move.w  #1,PI_STATE(a3)
.done:  move.l  pic_file,d0
        beq.s   .none
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  tst.w   PI_STATE(a3)                    ; (what there was room for: given back)
        bgt.s   .out
        bsr     pic_forget
        move.w  #-1,PI_STATE(a3)
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts
.drawing:
        move.l  #txt_nodrawing,pic_bad
        move.l  a2,a0
        move.l  d7,d0
        jsr     vec_find                        ; → A0, D0 its picture
        beq.s   .done
        move.l  d0,d5
        move.l  d0,d1
        addq.l  #1,d1
        bsr     pic_memory
        beq.s   .done
        move.l  d0,PI_RGB(a3)
        move.l  d0,a1
        moveq   #0,d0
        move.w  VH_W(a0),d0
        move.l  d0,PI_W(a3)
        move.w  VH_H(a0),d0
        move.l  d0,PI_H(a3)
        addq.l  #1,d5
        lsr.l   #1,d5
.line:  move.w  (a0)+,(a1)+
        subq.l  #1,d5
        bne.s   .line
        move.w  #2,PI_STATE(a3)
        bra.s   .done
; Room for D1 × D2 pixels, at most D3 × D4 → Z set if they are none, too many, or there is none
.room:  tst.l   d1
        beq.s   .no
        tst.l   d2
        beq.s   .no
        cmp.l   d3,d1
        bhi.s   .no
        cmp.l   d4,d2
        bhi.s   .no
        movem.l d1-d2,PI_W(a3)
        move.l  d1,-(sp)
        mulu.l  d2,d1
        lsl.l   #2,d1
        bsr     pic_memory
        move.l  (sp)+,d1
        move.l  d0,PI_RGB(a3)
        rts
.no:    cmp.w   d0,d0
        rts

; The file A0 in memory of its own → pic_file, D7 its length; Z set if it could not be
file_whole:
        movem.l d0-d6/a0,-(sp)
        clr.l   pic_file
        moveq   #0,d7
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .none
        move.l  d0,d6
        move.l  d6,d1
        moveq   #0,d2
        moveq   #SEEK_END,d3
        rom     ROM_SEEK
        move.l  d0,d5
        ble.s   .close
        cmp.l   #PIC_FILE_MAX,d5
        bhi.s   .close
        move.l  d6,d1
        moveq   #0,d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  d5,d1
        addq.l  #8,d1
        bsr     pic_memory
        beq.s   .close
        move.l  d0,pic_file
        move.l  d0,a0
        move.l  d6,d1
        move.l  d5,d2
        rom     ROM_READ
        cmp.l   d5,d0
        bne.s   .close
        move.l  d5,d7
.close: move.l  d6,d1
        rom     ROM_CLOSE
.none:  movem.l (sp)+,d0-d6/a0
        tst.l   d7
        rts

; ── As large as it is seen ───────────────────────────────────────────────────

; A3's picture, D3 × D4 → A0 its pixels, Z set if there is no memory for them. pic_use_as says which of the three
; sizes kept it is (0–2), pic_full whether its pixels are NovaOS's colours (0) or red, green and blue, pic_ground what
; is behind it and pic_ink what black in a drawing is on a dark one ($00RRGGBB)
pic_sized:
        movem.l d0-d7/a1-a6,-(sp)
        lea     PI_SIZES(a3),a2                 ; the place it is for
        moveq   #PV_SIZE,d0
        mulu.w  pic_use_as,d0
        add.l   d0,a2
        tst.l   PV_PTR(a2)
        beq.s   .make
        cmp.w   PV_W(a2),d3
        bne.s   .other
        cmp.w   PV_H(a2),d4
        bne.s   .other
        move.l  pic_ground,d0
        cmp.l   PV_GROUND(a2),d0
        beq     .done
.other: move.l  PV_PTR(a2),a0
        clr.l   PV_PTR(a2)
        rom     ROM_MEMFREE
.make:  cmp.l   #PNG_MAXW,d3
        bhi     .done
        move.l  d3,d1
        mulu.l  d4,d1
        tst.w   pic_full
        beq.s   .bytes
        move.l  d1,d0                           ; (red, green and blue)
        add.l   d0,d1
        add.l   d0,d1
.bytes: bsr     pic_memory
        beq     .done
        move.l  d0,PV_PTR(a2)
        move.w  d3,PV_W(a2)
        move.w  d4,PV_H(a2)
        move.l  pic_ground,PV_GROUND(a2)
        movem.l d3-d4/a2,-(sp)
        move.l  d0,a6                           ; A6 where they go
        movem.l d3-d4,pic_w
        cmp.w   #2,PI_STATE(a3)
        beq     .lines
        ; every pixel: 2 × 2 places in the picture, or 4 × 4 where it is much smaller
        moveq   #2,d5
        moveq   #2,d6
        move.l  d3,d0
        add.l   d0,d0
        add.l   d3,d0
        cmp.l   PI_W(a3),d0
        bhs.s   .places
        moveq   #4,d5
        moveq   #4,d6
.places:
        move.w  d6,pic_shift
        move.w  d5,d0
        subq.w  #1,d0
        move.w  d0,pic_n
        move.w  d5,d0
        mulu.w  d5,d0
        mulu.w  #255,d0
        move.w  d0,pic_all
        lea     pic_cols,a1                     ; where the columns are, once
        move.l  d3,d1
        mulu.l  d5,d1                           ; D1 how many
        move.l  PI_W(a3),d2
        moveq   #1,d4
.col:   move.l  d4,d0                           ; ((2 i + 1) · its width) / (2 · how many)
        mulu.l  d2,d0
        divu.l  d1,d0
        lsr.l   #1,d0
        lsl.l   #2,d0
        move.l  d0,(a1)+
        addq.l  #2,d4
        move.l  d1,d0
        add.l   d0,d0
        cmp.l   d0,d4
        blo.s   .col
        clr.l   pic_y
.row:   lea     pic_rows,a4                     ; the rows its places are in
        moveq   #0,d4
        move.w  pic_n,d4
        addq.l  #1,d4
        move.l  pic_h,d1
        mulu.l  d4,d1
        move.l  pic_y,d2
        mulu.l  d4,d2
        add.l   d2,d2
        addq.l  #1,d2
        move.w  pic_n,d3
.rows:  move.l  d2,d0
        mulu.l  PI_H(a3),d0
        divu.l  d1,d0
        lsr.l   #1,d0
        mulu.l  PI_W(a3),d0
        lsl.l   #2,d0
        add.l   PI_RGB(a3),d0
        move.l  d0,(a4)+
        addq.l  #2,d2
        dbf     d3,.rows
        lea     pic_cols,a2
        move.l  #$00FF00FF,d7
        clr.l   pic_x
        cmp.w   #1,pic_n
        beq     .quick
.pixel: bsr.s   .one
        moveq   #0,d0
        move.w  pic_n,d0
        lea     4(a2,d0.l*4),a2
        addq.l  #1,pic_x
        move.l  pic_x,d0
        cmp.l   pic_w,d0
        blo.s   .pixel
.rowed: addq.l  #1,pic_y
        move.l  pic_y,d0
        cmp.l   pic_h,d0
        blo     .row
        movem.l (sp)+,d3-d4/a2
.done:  move.l  PV_PTR(a2),a0
        movem.l (sp)+,d0-d7/a1-a6
        cmp.l   #0,a0
        rts
.lines: bsr     pic_lines
        movem.l (sp)+,d3-d4/a2
        beq.s   .done
        move.l  PV_PTR(a2),a0                   ; (there was no memory to draw them)
        clr.l   PV_PTR(a2)
        rom     ROM_MEMFREE
        bra.s   .done
        ; a pixel, its columns at A2, pic_x across
.one:   moveq   #0,d5                           ; green, and how much of it is there; red, blue
        moveq   #0,d6
        lea     pic_rows,a4
        move.w  pic_n,d2
.r:     move.l  (a4)+,a0
        move.l  a2,a5
        move.w  pic_n,d3
.c:     move.l  (a5)+,d1
        move.l  (a0,d1.l),d0
        move.l  d0,d1
        and.l   d7,d0
        add.l   d0,d5
        lsr.l   #8,d1
        and.l   d7,d1
        add.l   d1,d6
        dbf     d3,.c
        dbf     d2,.r
        cmp.w   pic_all,d5
        bne     .thin
        move.w  pic_shift,d0
        moveq   #0,d1
        move.w  d6,d1                           ; D1 blue, D2 green, D3 red
        lsr.l   d0,d1
        clr.w   d5
        swap    d5
        move.l  d5,d2
        lsr.l   d0,d2
        clr.w   d6
        swap    d6
        move.l  d6,d3
        lsr.l   d0,d3
.ink:   tst.w   pic_full
        beq.s   .cube
        move.b  d3,(a6)+
        move.b  d2,(a6)+
        move.b  d1,(a6)+
        rts
.cube:  move.l  pic_y,d0                        ; NovaOS's colour: which of the two steps it is between, by its
        and.l   #7,d0                           ;   place
        lsl.l   #3,d0
        move.l  pic_x,d4
        and.l   #7,d4
        or.l    d4,d0
        lea     pic_bayer,a0
        moveq   #0,d4
        move.b  (a0,d0.l),d4
        mulu.w  #5,d3
        add.l   d4,d3
        lsr.l   #8,d3
        mulu.w  #30,d3
        mulu.w  #5,d2
        add.l   d4,d2
        lsr.l   #8,d2
        mulu.w  #5,d2
        add.l   d2,d3
        lsl.l   #2,d1
        add.l   d4,d1
        lsr.l   #8,d1
        add.l   d1,d3
        add.w   #76,d3
        move.b  d3,(a6)+
        rts
        ; the same with 2 × 2 places and all of it there, as most are: A1 across, A0 and A5 its two rows, A4 the
        ; row of the dither
.quick: movem.l pic_rows,a0/a5
        sub.l   a1,a1
        move.l  pic_y,d0
        and.l   #7,d0
        lea     pic_bayer,a4
        lea     (a4,d0.l*8),a4
.four:  move.l  (a2)+,d1
        move.l  (a2)+,d2
        move.l  (a0,d1.l),d0
        move.l  (a5,d1.l),d3
        move.l  (a0,d2.l),d1
        move.l  (a5,d2.l),d4
        move.l  d0,d5                           ; green, and how much of it is there
        and.l   d7,d5
        lsr.l   #8,d0
        and.l   d7,d0
        move.l  d0,d6                           ; red, blue
        move.l  d3,d0
        and.l   d7,d0
        add.l   d0,d5
        lsr.l   #8,d3
        and.l   d7,d3
        add.l   d3,d6
        move.l  d1,d0
        and.l   d7,d0
        add.l   d0,d5
        lsr.l   #8,d1
        and.l   d7,d1
        add.l   d1,d6
        move.l  d4,d0
        and.l   d7,d0
        add.l   d0,d5
        lsr.l   #8,d4
        and.l   d7,d4
        add.l   d4,d6
        cmp.w   #4*255,d5
        bne     .slow
        tst.w   pic_full
        bne.s   .colours
        move.w  a1,d0
        and.w   #7,d0
        moveq   #0,d4
        move.b  (a4,d0.w),d4
        swap    d5                              ; (the sums are four times what it is: blue has four steps, and
        move.w  d5,d2                           ;   green and red five)
        lsr.w   #2,d2
        add.w   d5,d2
        add.w   d4,d2
        lsr.w   #8,d2
        move.w  d6,d1
        add.w   d4,d1
        lsr.w   #8,d1
        swap    d6
        move.w  d6,d3
        lsr.w   #2,d3
        add.w   d6,d3
        add.w   d4,d3
        lsr.w   #8,d3
        add.w   d3,d3                           ; 76 + 5 · (6 · red + green) + blue
        add.w   d3,d2
        add.w   d3,d3
        add.w   d3,d2
        move.w  d2,d3
        lsl.w   #2,d3
        add.w   d3,d2
        add.w   d1,d2
        add.w   #76,d2
        move.b  d2,(a6)+
.qnext: addq.l  #1,a1
        cmp.l   pic_w,a1
        blo     .four
        bra     .rowed
.colours:
        swap    d6
        lsr.w   #2,d6
        move.b  d6,(a6)+
        swap    d5
        lsr.w   #2,d5
        move.b  d5,(a6)+
        swap    d6
        lsr.w   #2,d6
        move.b  d6,(a6)+
        bra.s   .qnext
.slow:  subq.l  #8,a2                           ; (not all there)
        move.l  a1,pic_x
        movem.l a0-a1/a4-a5,-(sp)
        bsr     .one
        movem.l (sp)+,a0-a1/a4-a5
        addq.l  #8,a2
        bra.s   .qnext
        ; not all of it there: nothing, or the ground through it
.thin:  tst.w   d5
        bne.s   .some
        tst.w   pic_full
        bne.s   .some
        clr.b   (a6)+
        rts
.some:  moveq   #0,d4
        move.w  pic_all,d4
        sub.w   d5,d4                           ; D4 so much ground
        clr.l   pic_sum
        clr.l   pic_sum+4
        clr.l   pic_sum+8
        lea     pic_rows,a4
        move.w  pic_n,d2
.tr:    move.l  (a4)+,a0
        move.l  a2,a5
        move.w  pic_n,d3
.tc:    move.l  (a5)+,d1
        move.l  (a0,d1.l),d0
        moveq   #0,d5
        move.b  d0,d5
        lea     pic_sum+12,a1
        lsr.l   #8,d0
        bsr.s   .weigh
        lsr.l   #8,d0
        bsr.s   .weigh
        lsr.l   #8,d0
        bsr.s   .weigh
        dbf     d3,.tc
        dbf     d2,.tr
        move.l  pic_ground,d0
        move.l  d4,d5
        lea     pic_sum+12,a1
        bsr.s   .weigh
        lsr.l   #8,d0
        bsr.s   .weigh
        lsr.l   #8,d0
        bsr.s   .weigh
        moveq   #0,d0
        move.w  pic_all,d0
        movem.l pic_sum,d1-d3
        divu.l  d0,d1
        divu.l  d0,d2
        divu.l  d0,d3
        exg     d1,d3
        bra     .ink
.weigh: moveq   #0,d1
        move.b  d0,d1
        mulu.w  d5,d1
        add.l   d1,-(a1)
        rts

; The drawing A3 at A6, pic_w × pic_h, on pic_ground → Z set if it was
pic_lines:
        move.l  pic_ground,d0
        moveq   #-1,d1
        move.l  d0,d2                           ; is it dark? (more green than red, and little blue, make it light)
        and.l   #$FF,d2
        move.l  d0,d3
        lsr.l   #8,d3
        and.l   #$FF,d3
        mulu.w  #5,d3
        add.l   d3,d2
        move.l  d0,d3
        swap    d3
        and.l   #$FF,d3
        add.l   d3,d3
        add.l   d3,d2
        cmp.l   #4*255,d2
        bhs.s   .light
        move.l  pic_ink,d1                      ; … then black is pic_ink
.light: move.l  PI_RGB(a3),a0
        lea     pic_pal,a1
        jsr     vec_colours
        movem.l pic_w,d0-d1
        move.l  d0,d5
        mulu.l  d1,d5                           ; D5 its pixels
        move.l  a6,a1
        tst.w   pic_full
        bne.s   .play
        jsr     vec_draw
        beq     .no
        lea     pic_pal,a0
        lea     vec_table,a1
        move.w  #256-1,d3
.each:  move.l  (a0)+,d0
        jsr     vec_cube
        move.b  d0,(a1)+
        dbf     d3,.each
        clr.b   vec_table                       ; (nothing there: see-through)
        move.l  a6,a1
        move.l  d5,d1
        jsr     vec_map
        cmp.w   d0,d0
        rts
.play:  move.l  d1,d4                           ; each of those bytes is red, green and blue
        move.l  d0,d3
        move.l  d5,d1
        bsr     pic_memory
        beq.s   .no
        move.l  d0,a5
        move.l  a5,a1
        move.l  d3,d0
        move.l  d4,d1
        jsr     vec_draw
        beq.s   .free
        move.l  a5,a0
        lea     pic_pal,a2
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        move.l  (a2,d0.l*4),d1
        swap    d1
        move.b  d1,(a6)+
        rol.l   #8,d1
        move.b  d1,(a6)+
        rol.l   #8,d1
        move.b  d1,(a6)+
        subq.l  #1,d5
        bne.s   .pixel
        move.l  a5,a0
        rom     ROM_MEMFREE
        cmp.w   d0,d0
        rts
.free:  move.l  a5,a0
        rom     ROM_MEMFREE
.no:    moveq   #1,d0
        rts

; ── Which it is ──────────────────────────────────────────────────────────────

; The path A0 as a file has it (beside itself, or from the drive's top) → A1 from the drive's top
pic_whole_path:
        movem.l d0/a0-a2,-(sp)
        cmp.b   #'/',(a0)
        beq.s   .rest
        move.l  a1,-(sp)
        lea     keep,a2                         ; beside the file: its folder first
        move.l  a1,d0
.folder:
        move.b  (a2)+,(a1)+
        beq.s   .foldered
        cmp.b   #'/',-1(a2)
        bne.s   .folder
        move.l  a1,d0
        bra.s   .folder
.foldered:
        move.l  d0,a1
        cmp.l   (sp)+,a1
        bne.s   .rest
        move.b  #'/',(a1)+
.rest:  move.b  (a0)+,(a1)+
        bne.s   .rest
        movem.l (sp)+,d0/a0-a2
        rts

; The path A0 from the drive's top as the file is to have it, at A1: from the file's folder if it is there, or in a
; folder in it
pic_beside:
        movem.l d0/a0-a3,-(sp)
        lea     keep,a2                         ; A3 after the file's last folder
        move.l  a2,a3
.last:  move.b  (a2)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a2,a3
        bra.s   .last
.found: lea     keep,a2
.same:  cmp.l   a3,a2                           ; the same as far as that?
        bhs.s   .copy
        move.b  (a0)+,d0
        cmp.b   (a2)+,d0
        beq.s   .same
        move.l  4(sp),a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        movem.l (sp)+,d0/a0-a3
        rts

; ── What was copied ──────────────────────────────────────────────────────────

pic_scrapped:
        movem.l d1-d7/a0-a3,-(sp)
        lea     txt_pscrap,a0
        bsr     file_whole                      ; → pic_file, D7
        beq     .empty
        move.l  pic_file,a0
        cmp.l   #"N68I",(a0)
        bne     .drop
        move.l  #txt_dotn68i,pic_ext
        move.l  d7,d0
        jsr     vec_scrap                       ; (it says that a drawing was copied, and which)
        beq.s   .which
        bsr     .drawn
.which: ; a name there is none of yet: the show's, and a number
        moveq   #1,d5
.name:  lea     keep,a0
        lea     pic_new,a1
        bsr     .append
        move.l  a1,a0                           ; (without its extension)
.ext:   cmp.l   #pic_new,a0
        beq.s   .number
        move.b  -(a0),d0
        cmp.b   #'/',d0
        beq.s   .number
        cmp.b   #'.',d0
        bne.s   .ext
        move.l  a0,a1
.number:
        move.b  #'-',(a1)+
        move.l  d5,d0
        bsr     .digits
        move.l  pic_ext,a0
        bsr     .append
        lea     pic_new,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .free
        move.l  d0,d1
        rom     ROM_CLOSE
        addq.l  #1,d5
        cmp.l   #999,d5
        bls.s   .name
        bra.s   .fail
.free:  lea     pic_new,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d6
        move.l  d6,d1
        move.l  pic_file,a0
        move.l  d7,d2
        rom     ROM_WRITE
        move.l  d0,d4
        move.l  d6,d1
        rom     ROM_CLOSE
        tst.l   d0
        bmi.s   .fail
        cmp.l   d7,d4
        bne.s   .fail
        bsr.s   .give
        moveq   #1,d0
        movem.l (sp)+,d1-d7/a0-a3
        rts
.drop:  bsr.s   .give
.empty: move.l  #txt_pnoscrap,d0
        bra.s   .no
.fail:  bsr.s   .give
        move.l  #txt_pnotsaved,d0
.no:    movem.l (sp)+,d1-d7/a0-a3
        cmp.w   d0,d0                           ; (Z set)
        rts
.append:
        move.b  (a0)+,(a1)+                     ; the text A0 at A1, A1 left at its end
        bne.s   .append
        subq.l  #1,a1
        rts
.digits:
        divu.w  #10,d0                          ; the number D0 (999 at most)
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        beq.s   .last
        bsr.s   .digits
.last:  move.l  (sp)+,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        rts
.give:  move.l  pic_file,a0
        rom     ROM_MEMFREE
        rts
; The drawing copied with the picture in pic_file, D0 its number, there instead (pic_file, D7), if it is that one
; still
.drawn: move.l  d0,d6
        move.l  pic_file,-(sp)
        move.l  d7,-(sp)
        lea     txt_pscrapdoc,a0
        bsr     file_whole
        beq.s   .pixels
        move.l  pic_file,a0
        move.l  d7,d0
        jsr     vec_find
        beq.s   .other
        cmp.l   VH_STAMP(a0),d6
        bne.s   .other
        move.l  #txt_dotn68d,pic_ext
        addq.l  #4,sp
        move.l  (sp)+,a0
        rom     ROM_MEMFREE
        rts
.other: bsr.s   .give
.pixels:
        move.l  (sp)+,d7
        move.l  (sp)+,pic_file
        rts

        data

txt_badpic:     dc.b    "That picture could not be read",0
txt_nodrawing:  dc.b    "There is no picture in that drawing yet: open it in Draft, and save it",0
txt_pnoscrap:   dc.b    "There is no picture to paste: copy one in Paint, Draft, Solid or Folio",0
txt_pnotsaved:  dc.b    "The picture could not be saved",0
txt_pscrap:     dc.b    "/system/scrap.n68i",0
txt_pscrapdoc:  dc.b    "/system/scrap.n68d",0
txt_dotn68i:    dc.b    ".n68i",0
txt_dotn68d:    dc.b    ".n68d",0
pic_kinds:      dc.b    ".png",0,".n68i",0,".n68d",0,0
pic_bayer:      dc.b    5,128,32,160,8,136,40,168,192,64,224,96,200,72,232,104
                dc.b    48,176,16,144,56,184,24,152,240,112,208,80,248,120,216,88
                dc.b    12,140,44,172,5,132,36,164,204,76,236,108,196,68,228,100
                dc.b    60,188,28,156,52,180,20,148,252,124,220,92,244,116,212,84
                even

        bss

pic_clock:      ds.l    1
pic_file:       ds.l    1
pic_bad:        ds.l    1                       ; why the last one could not be read
pic_ext:        ds.l    1
pic_w:          ds.l    1                       ; (these two together)
pic_h:          ds.l    1
pic_x:          ds.l    1
pic_y:          ds.l    1
pic_ground:     ds.l    1                       ; what is behind it, $00RRGGBB
pic_sum:        ds.l    3
pic_rows:       ds.l    4
pic_pal:        ds.l    256
pic_cols:       ds.l    4*PNG_MAXW
pics:           ds.b    PICS*PI_SIZE
pic_shift:      ds.w    1
pic_n:          ds.w    1
pic_all:        ds.w    1
pic_use_as:     ds.w    1                       ; which of the three sizes kept, 0–2
pic_full:       ds.w    1                       ; its pixels red, green and blue
pic_ink:        ds.l    1                       ; what black in a drawing is on a dark ground
pic_new:        ds.b    PIC_PATH
                even

        text
