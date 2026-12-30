; vector.s — a drawing as a picture: lines and filled shapes in up to fifteen colours, drawn as large as they are
; wanted, their edges smoothed. Draft puts one after the drawing in every .n68d it saves, so that Folio, Show and
; Write have a drawing as a picture without knowing what is in one.
;
;  Included in a program's code; it needs hardware.i and nova68.i, and has its variables in the BSS itself.
;
;    vec_find     A0 = a file's bytes, D0 how many: an .n68d, or such a picture alone → A0 the picture, D0 its bytes;
;                 Z set if there is none, or it is damaged (what vec_find has let through is safe to draw)
;    vec_draw     A0 = a picture, A1 = D0 × D1 bytes: drawn there, each byte 0 (nothing) or its colour's number and
;                 how much of the pixel is covered (VEC_COVER) → Z set if there was no memory for it
;    vec_colours  A0 = a picture, A1 = 256 longs: what each of those bytes is, $00RRGGBB, on the ground D0. D1 = -1,
;                 or on a dark ground what black is there: the other colours are lighter then too
;    vec_screen   A0 = a picture: vec_table then says for each of those bytes which of NovaOS's colours it is, on
;                 white (0: nothing there)
;    vec_print    A0 = a picture: vec_table as it is printed, a dot where half of it or more is covered: all of it
;                 black, or D0 ≠ 0, on a printer with colours, each as full as it can be. (vec_bold ≠ 0 before it is
;                 drawn for a printer: then no line is so thin that it has no dots)
;    vec_map      A1 = D1 of those bytes → what vec_table says
;    vec_cube     D0 = $00RRGGBB → D0 the nearest of NovaOS's colours for pictures (its cube's, 76–255)
;    vec_scrap    A0 = /system/scrap.n68i's bytes, D0 how many → D0 the number of the drawing that was copied with it
;                 (/system/scrap.n68d is it, if its picture's VH_STAMP is the same); Z set if it is another picture
;
; The picture, big-endian, on an even address:
VH_VERSION      equ     4                       ; W 1 (its first four bytes are "N68V")
VH_INKS         equ     6                       ; W how many colours, 1–15
VH_W            equ     8                       ; W its size: its points are 0 to that, from its top left
VH_H            equ     10
VH_UNIT         equ     12                      ; W one of those, in hundredths of a millimetre of paper
VH_BYTES        equ     16                      ; L all of it
VH_STAMP        equ     20                      ; L copied: a number of its own (else 0)
VEC_HEAD        equ     32                      ; its colours, a long each ($00RRGGBB); then what it is made of, each
VR_KIND         equ     0                       ;   W what, V_…
VR_INK          equ     2                       ;   W its colour's number
VR_WIDE         equ     4                       ;   W how wide its line is
VR_N            equ     6                       ;   W its points, that many follow it: x.w, y.w
VR_SIZE         equ     8
V_END           equ     0                       ; (this word alone: the end)
V_LINE          equ     1                       ; a line through its points
V_EDGE          equ     2                       ; one round of what is to be filled, back to its first point by itself
V_FILL          equ     3                       ; the rounds since the last one filled (no points)
V_CLEAR         equ     4                       ; from its first point to its second: nothing there again
VEC_INKS        equ     15
VEC_EDGES       equ     4000                    ; the edges filled at once, at most
VEC_COVER       equ     $0F                     ; a byte drawn: how much of it, 0–15 a sixteenth to all, and above it its
                                                ;   colour's number + 1

VE_SIZE         equ     40                      ; an edge: x, y at its top, y at its bottom, how far aside a row is, −1 or 1.l

        text

; ── Found, and looked through ────────────────────────────────────────────────

vec_find:
        movem.l d1-d7/a1-a3,-(sp)
        cmp.l   #VEC_HEAD,d0
        blo     .none
        cmp.l   #"N68D",(a0)
        bne.s   .here
        move.l  16(a0),d1                       ; a drawing: after its items, and what is after them
        cmp.l   #$100000,d1
        bhi     .none
        lsl.l   #5,d1
        add.l   #32,d1
        cmp.w   #2,4(a0)
        bne.s   .plain
        move.l  20(a0),d2
        cmp.l   #$1000000,d2
        bhi     .none
        add.l   d2,d1
.plain: addq.l  #1,d1
        and.b   #$FE,d1
        cmp.l   d0,d1
        bhs     .none
        add.l   d1,a0
        sub.l   d1,d0
.here:  cmp.l   #VEC_HEAD+4+2,d0
        blo     .none
        cmp.l   #"N68V",(a0)
        bne     .none
        cmp.w   #1,VH_VERSION(a0)
        bne     .none
        moveq   #0,d7                           ; D7 its colours
        move.w  VH_INKS(a0),d7
        beq     .none
        cmp.w   #VEC_INKS,d7
        bhi     .none
        move.w  VH_W(a0),d5                     ; D5 × D6
        beq     .none
        move.w  VH_H(a0),d6
        beq     .none
        tst.w   VH_UNIT(a0)
        beq     .none
        move.l  VH_BYTES(a0),d1
        cmp.l   d0,d1
        bhi     .none
        move.l  d1,d0
        lea     (a0,d0.l),a2                    ; A2 its end
        lea     VEC_HEAD(a0,d7.l*4),a1
        moveq   #0,d4                           ; D4 the edges of what is to be filled
.each:  lea     2(a1),a3
        cmp.l   a2,a3
        bhi     .none
        move.w  (a1),d1
        beq     .good
        cmp.w   #V_CLEAR,d1
        bhi     .none
        lea     VR_SIZE(a1),a3
        cmp.l   a2,a3
        bhi     .none
        moveq   #0,d2
        move.w  VR_N(a1),d2
        cmp.w   #V_FILL,d1
        beq.s   .fill
        cmp.w   #V_CLEAR,d1
        bne.s   .line
        cmp.w   #2,d2
        bne     .none
        bra.s   .points
.fill:  tst.w   d2
        bne     .none
        moveq   #0,d4
        cmp.w   VR_INK(a1),d7
        bls     .none
        bra.s   .next
.line:  cmp.w   #2,d2
        blo     .none
        cmp.w   #V_LINE,d1
        bne.s   .round
        cmp.w   VR_INK(a1),d7
        bls     .none
        bra.s   .points
.round: add.l   d2,d4
        cmp.l   #VEC_EDGES,d4
        bhi     .none
.points:
        lea     (a3,d2.l*4),a3
        cmp.l   a2,a3
        bhi     .none
        lea     VR_SIZE(a1),a3
.point: cmp.w   (a3)+,d5
        blo     .none
        cmp.w   (a3)+,d6
        blo     .none
        subq.l  #1,d2
        bne.s   .point
.next:  move.l  a3,a1
        bra     .each
.good:  moveq   #1,d1
        movem.l (sp)+,d1-d7/a1-a3
        move.w  #0,ccr
        rts
.none:  moveq   #0,d0
        movem.l (sp)+,d1-d7/a1-a3
        tst.l   d0
        rts

vec_scrap:
        cmp.l   #40,d0
        blo.s   .none
        cmp.l   #"N68I",(a0)
        bne.s   .none
        cmp.l   #"DRAF",32(a0)
        bne.s   .none
        move.l  36(a0),d0
        rts
.none:  moveq   #0,d0
        rts

; ── Its colours ──────────────────────────────────────────────────────────────

vec_colours:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  d1,vk_light
        move.w  VH_INKS(a0),vk_left
        lea     VEC_HEAD(a0),a2
        moveq   #16-1,d2                        ; nothing: the ground (as what no colour has: 1–15)
.first: move.l  d0,(a1)+
        dbf     d2,.first
        moveq   #VEC_INKS-1,d6
.ink:   move.l  d0,d2                           ; D2 the colour (one there is not: the ground)
        tst.w   vk_left
        beq.s   .have
        subq.w  #1,vk_left
        move.l  (a2)+,d2
        and.l   #$FFFFFF,d2
        move.l  vk_light,d1
        bmi.s   .have
        tst.l   d2
        bne.s   .light
        move.l  d1,d2
        bra.s   .have
.light: and.l   #$FEFEFE,d2                     ; half as it is, half the light one
        lsr.l   #1,d2
        and.l   #$FEFEFE,d1
        lsr.l   #1,d1
        add.l   d1,d2
.have:  moveq   #1,d5                           ; D5 sixteenths of it
.part:  moveq   #0,d4                           ; D4 red, green and blue, one after another
        moveq   #16,d3
.byte:  move.l  d0,d1
        lsr.l   d3,d1
        and.l   #$FF,d1
        move.l  d2,d7
        lsr.l   d3,d7
        and.l   #$FF,d7
        sub.l   d1,d7
        muls.w  d5,d7
        asr.l   #4,d7
        add.l   d7,d1
        lsl.l   #8,d4
        or.l    d1,d4
        subq.l  #8,d3
        bpl.s   .byte
        move.l  d4,(a1)+
        addq.w  #1,d5
        cmp.w   #16,d5
        bls.s   .part
        dbf     d6,.ink
        movem.l (sp)+,d0-d7/a0-a2
        rts

vec_screen:
        movem.l d0-d3/a0-a1,-(sp)
        lea     vk_rgb,a1
        move.l  #$FFFFFF,d0
        moveq   #-1,d1
        bsr     vec_colours
        lea     vk_rgb,a0
        lea     vec_table,a1
        move.w  #256-1,d3
.each:  move.l  (a0)+,d0
        bsr     vec_cube
        cmp.b   #255,d0                         ; (white: hardly anything there)
        bne.s   .shade
        moveq   #0,d0
.shade: move.b  d0,(a1)+
        dbf     d3,.each
        movem.l (sp)+,d0-d3/a0-a1
        rts

vec_print:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  d0,d7                           ; D7 in colours?
        lea     vec_table,a1
        moveq   #16-1,d0
.none:  clr.b   (a1)+
        dbf     d0,.none
        moveq   #0,d6
        move.w  VH_INKS(a0),d6                  ; D6 its colours left
        lea     VEC_HEAD(a0),a2
        moveq   #VEC_INKS-1,d5
.ink:   moveq   #76,d0                          ; black
        tst.w   d6
        beq.s   .have
        subq.w  #1,d6
        move.l  (a2)+,d1
        tst.l   d7
        beq.s   .have
        bsr.s   .pure
        bsr     vec_cube
.have:  moveq   #7-1,d1
.thin:  clr.b   (a1)+
        dbf     d1,.thin
        moveq   #9-1,d1
.full:  move.b  d0,(a1)+
        dbf     d1,.full
        dbf     d5,.ink
        movem.l (sp)+,d0-d7/a0-a2
        rts
; The colour D1 → D0 with all its toners, or half of one, or none: a thin line is not made of dots
.pure:  movem.l d1-d5,-(sp)
        moveq   #0,d2                           ; D2 the most of its three, D3 the least
        move.w  #255,d3
        moveq   #3-1,d4
.part:  moveq   #0,d0
        move.b  d1,d0
        cmp.w   d2,d0
        bls.s   .most
        move.w  d0,d2
.most:  cmp.w   d3,d0
        bhs.s   .least
        move.w  d0,d3
.least: ror.l   #8,d1
        dbf     d4,.part
        ror.l   #8,d1                           ; (as it was)
        moveq   #0,d5
        sub.w   d3,d2
        bne.s   .colour
        move.l  d1,d5                           ; a grey: as it is
        and.l   #$FFFFFF,d5
        bra.s   .done
.colour:
        rol.l   #8,d1
        moveq   #3-1,d4
.each:  rol.l   #8,d1
        moveq   #0,d0
        move.b  d1,d0
        sub.w   d3,d0
        lsl.w   #2,d0
        divu.w  d2,d0                           ; (0–4: how much of the way)
        lsl.l   #8,d5
        cmp.w   #1,d0
        blo.s   .next
        cmp.w   #3,d0
        bhs.s   .all
        move.b  #128,d5
        bra.s   .next
.all:   move.b  #255,d5
.next:  dbf     d4,.each
.done:  move.l  d5,d0
        movem.l (sp)+,d1-d5
        rts

vec_map:
        movem.l d0-d1/a0-a1,-(sp)
        lea     vec_table,a0
        moveq   #0,d0
        bra.s   .next
.px:    move.b  (a1),d0
        move.b  (a0,d0.l),(a1)+
.next:  subq.l  #1,d1
        bpl.s   .px
        movem.l (sp)+,d0-d1/a0-a1
        rts

vec_cube:
        movem.l d1-d2,-(sp)
        move.l  d0,d1
        and.l   #$FF,d1                         ; blue: five steps, the others six
        lsl.l   #2,d1
        add.l   #127,d1
        divu.w  #255,d1
        and.l   #$FFFF,d1
        move.l  d0,d2
        lsr.l   #8,d2
        and.l   #$FF,d2
        mulu.w  #5,d2
        add.l   #127,d2
        divu.w  #255,d2
        mulu.w  #5,d2
        add.l   d2,d1
        move.l  d0,d2
        swap    d2
        and.l   #$FF,d2
        mulu.w  #5,d2
        add.l   #127,d2
        divu.w  #255,d2
        mulu.w  #30,d2
        add.l   d2,d1
        moveq   #76,d0
        add.l   d1,d0
        movem.l (sp)+,d1-d2
        rts

; ── Drawn ────────────────────────────────────────────────────────────────────

vec_draw:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a1,vk_to
        clr.l   vk_clip                         ; left, right, top, bottom
        move.l  d0,vk_clip+4
        clr.l   vk_clip+8
        move.l  d1,vk_clip+12
        move.l  d0,d2
        mulu.l  d1,d2                           ; nothing there yet
        move.l  d2,d3
        lsr.l   #2,d2
        bra.s   .lnext
.long:  clr.l   (a1)+
.lnext: subq.l  #1,d2
        bpl.s   .long
        and.w   #3,d3
        bra.s   .bnext
.byte:  clr.b   (a1)+
.bnext: dbf     d3,.byte
        move.l  d0,d1
        addq.l  #2,d1
        lsl.l   #2,d1
        move.l  d1,d3
        add.l   #VEC_EDGES*VE_SIZE,d1
        move.l  a0,a5
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,vk_edges
        beq     .out
        move.l  d0,a1
        add.l   #VEC_EDGES*VE_SIZE,a1
        move.l  a1,vk_acc
        lsr.l   #2,d3
.acc:   clr.l   (a1)+
        subq.l  #1,d3
        bne.s   .acc
        fmove.l vk_clip+4,fp0                   ; so many pixels one of its units, along and down
        move.w  VH_UNIT(a5),vk_unit
        moveq   #0,d0
        move.w  VH_W(a5),d0
        fmove.l d0,fp2
        fdiv.x  fp2,fp0
        fmove.d fp0,vk_sx
        fmove.l vk_clip+12,fp1
        move.w  VH_H(a5),d0
        fmove.l d0,fp2
        fdiv.x  fp2,fp1
        fmove.d fp1,vk_sy
        fadd.x  fp1,fp0
        fmul.d  vk_quarter,fp0                  ; (half of a line's width, by the mean of the two)
        fmove.d fp0,vk_s
        lea     vk_dark,a1                      ; how dark each byte is: of two on a pixel the darker is kept, so
        moveq   #16-1,d0                        ;   that where lines meet no light dot is left
.no:    clr.w   (a1)+
        dbf     d0,.no
        moveq   #0,d7
        move.w  VH_INKS(a5),d7
        lea     VEC_HEAD(a5),a5                 ; A5 then what it is made of
        moveq   #VEC_INKS-1,d6
.ink:   moveq   #0,d5
        tst.w   d7
        beq.s   .dark
        subq.w  #1,d7
        move.l  (a5)+,d0                        ; 1 + 2040 − 2 red − 5 green − blue
        move.l  #2041,d5
        moveq   #0,d1
        move.b  d0,d1
        sub.l   d1,d5
        lsr.l   #8,d0
        move.b  d0,d1
        mulu.w  #5,d1
        sub.l   d1,d5
        lsr.l   #8,d0
        and.l   #$FF,d0
        add.l   d0,d0
        sub.l   d0,d5
.dark:  moveq   #1,d4
.part:  move.w  d5,d0
        mulu.w  d4,d0
        move.w  d0,(a1)+
        addq.w  #1,d4
        cmp.w   #16,d4
        bls.s   .part
        dbf     d6,.ink
        bsr     vk_none
.rec:   move.w  (a5),d0
        beq     .done
        moveq   #0,d1                           ; its colour, as it is in a byte
        move.w  VR_INK(a5),d1
        addq.l  #1,d1
        lsl.l   #4,d1
        move.l  d1,vk_ink
        moveq   #0,d6
        move.w  VR_N(a5),d6                     ; D6 its points
        lea     VR_SIZE(a5),a4                  ; A4 them
        lea     (a4,d6.l*4),a6
        subq.w  #V_EDGE,d0
        blt.s   .line
        beq.s   .round
        subq.w  #V_CLEAR-V_EDGE,d0
        beq.s   .clear
        bsr     vk_fill
        bsr     vk_none
.next:  move.l  a6,a5
        bra     .rec
.line:  bsr     vk_line
        bra.s   .next
.round: bsr     vk_round
        bra     .next
.clear: bsr     vk_clear
        bra     .next
.done:  move.l  vk_edges,a0
        rom     ROM_MEMFREE
        moveq   #1,d0
.out:   movem.l (sp)+,d0-d7/a0-a6               ; (the flags kept)
        rts

; The point at A4 (+) → FP0, FP1 in pixels
vk_point:
        moveq   #0,d0
        move.w  (a4)+,d0
        fmove.l d0,fp0
        fmul.d  vk_sx,fp0
        move.w  (a4)+,d0
        fmove.l d0,fp1
        fmul.d  vk_sy,fp1
        rts

; The line A5 through its D6 points at A4: as wide as it is, but to be seen
vk_line:
        moveq   #0,d0
        move.w  VR_WIDE(a5),d0
        fmove.l d0,fp0
        fmul.d  vk_s,fp0
        mulu.w  vk_unit,d0                      ; (in hundredths of a millimetre)
        lea     vk_least,a0                     ; (a hatched part's, a thin one, a thick one)
        cmp.l   #20,d0
        blo.s   .least
        addq.l  #8,a0
        cmp.l   #40,d0
        blo.s   .least
        addq.l  #8,a0
.least: tst.w   vec_bold
        beq.s   .asked
        lea     vk_05,a0
.asked: fcmp.d  (a0),fp0
        fbge    .wide
        fmove.d (a0),fp0
.wide:  fmove.d fp0,vk_half
        bsr     vk_point
        fmove.d fp0,vk_x
        fmove.d fp1,vk_y
        subq.l  #2,d6
.each:  move.l  vk_x,vk_ln
        move.l  vk_x+4,vk_ln+4
        move.l  vk_y,vk_ln+8
        move.l  vk_y+4,vk_ln+12
        bsr     vk_point
        fmove.d fp0,vk_x
        fmove.d fp1,vk_y
        fmove.d fp0,vk_ln+16
        fmove.d fp1,vk_ln+24
        fmove.d vk_half,fp4                     ; a wide one half its width longer at both ends: a corner is
        fcmp.d  vk_corner,fp4                   ;   filled
        fble    .thin
        fsub.d  vk_ln,fp0
        fsub.d  vk_ln+8,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fcmp.d  vk_tiny,fp2
        fble    .thin
        fdiv.x  fp2,fp4
        fmul.x  fp4,fp0
        fmul.x  fp4,fp1
        fmove.d vk_ln,fp2
        fsub.x  fp0,fp2
        fmove.d fp2,vk_ln
        fmove.d vk_ln+8,fp2
        fsub.x  fp1,fp2
        fmove.d fp2,vk_ln+8
        fadd.d  vk_ln+16,fp0
        fmove.d fp0,vk_ln+16
        fadd.d  vk_ln+24,fp1
        fmove.d fp1,vk_ln+24
.thin:  bsr.s   vk_seg
        dbf     d6,.each
        rts

; vk_ln (x0, y0, x1, y1) drawn, vk_half pixels to each side of it. Along x or y, whichever is longer, a pixel's
; middle at a time: two lines that follow each other share no column
vk_seg: movem.l d0-d7/a0-a6,-(sp)
        moveq   #0,d6                           ; D6 the way along in a point (0 x, 8 y), D7 aside
        moveq   #8,d7
        fmove.d vk_ln+16,fp0
        fsub.d  vk_ln,fp0
        fmove.d vk_ln+24,fp1
        fsub.d  vk_ln+8,fp1
        fabs.x  fp0,fp2
        fabs.x  fp1,fp3
        fcmp.x  fp3,fp2
        fbge    .along
        exg     d6,d7
        fmove.x fp0,fp4
        fmove.x fp1,fp0
        fmove.x fp4,fp1
        fmove.x fp3,fp2
.along: fcmp.d  vk_tiny,fp2
        fble    .out
        fdiv.x  fp0,fp1                         ; FP1 aside for each along
        lea     vk_ln,a0
        lea     vk_ln+16,a1
        ftst.x  fp0
        fbge    .right
        exg     a0,a1
.right: fmove.x fp1,fp4                         ; FP4 half its height in a column
        fmul.x  fp4,fp4
        fadd.d  vk_one,fp4
        fsqrt.x fp4,fp4
        fmul.d  vk_half,fp4
        lea     vk_clip,a2
        fmove.d (a0,d6.l),fp2                   ; D0 its first column, D1 its last
        fmove.l fp2,d0
        cmp.l   (a2,d6.l),d0
        bge.s   .from
        move.l  (a2,d6.l),d0
.from:  fmove.d (a1,d6.l),fp3
        fmove.l fp3,d1
        cmp.l   4(a2,d6.l),d1
        ble.s   .to
        move.l  4(a2,d6.l),d1
.to:    subq.l  #1,d1
        cmp.l   d0,d1
        blt     .out
        fmove.l d0,fp3                          ; FP3 its middle in the first
        fadd.d  vk_05,fp3
        fsub.d  (a0,d6.l),fp3
        fmul.x  fp1,fp3
        fadd.d  (a0,d7.l),fp3
        fsub.x  fp4,fp3                         ; in 65536ths: D4 its upper edge, D5 for each column, D6 its height
        fmul.d  vk_65536,fp3
        fmove.l fp3,d4
        fmul.d  vk_65536,fp1
        fmove.l fp1,d5
        fadd.x  fp4,fp4
        fmul.d  vk_65536,fp4
        move.l  d6,d2
        fmove.l fp4,d6
        move.l  d1,d7                           ; D7 the columns, less one
        sub.l   d0,d7
        move.l  d0,a0                           ; A0 the column
        lea     vk_dark,a2
        tst.l   d2
        bne.s   .down
        move.l  vk_clip+4,a3                    ; A3 a pixel aside is so many bytes, A4 a column, A6 this one
        move.l  #1,a4
        move.l  vk_to,a6
        add.l   a0,a6
        move.l  vk_clip+12,vk_most
        bra.s   .col
.down:  move.l  #1,a3
        move.l  vk_clip+4,a4
        move.l  a0,d0
        mulu.l  vk_clip+4,d0
        move.l  vk_to,a6
        add.l   d0,a6
        move.l  vk_clip+4,vk_most
.col:   move.l  d4,d3                           ; its pixels here: D2 the first, D1 the last
        add.l   d6,d3
        move.l  d4,d2
        swap    d2
        ext.l   d2
        move.l  d3,d1
        swap    d1
        ext.l   d1
        cmp.l   d1,d2
        bne.s   .more
        move.l  d6,d0
        bsr.s   .put
        bra.s   .next
.more:  moveq   #0,d0
        move.w  d4,d0
        neg.l   d0
        add.l   #65536,d0
        bsr.s   .put
.whole: addq.l  #1,d2
        cmp.l   d1,d2
        bge.s   .last
        move.l  #65536,d0
        bsr.s   .put
        bra.s   .whole
.last:  moveq   #0,d0
        move.w  d3,d0
        bsr.s   .put
.next:  add.l   d5,d4
        add.l   a4,a6
        subq.l  #1,d7
        bpl.s   .col
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts
; The pixel D2 aside in this column, D0 65536ths of it covered
.put:   tst.l   d2
        bmi.s   .no
        cmp.l   vk_most,d2
        bge.s   .no
        add.l   #2048,d0
        lsr.l   #8,d0
        lsr.l   #4,d0
        beq.s   .no
        move.l  d1,a5
        move.l  a3,d1
        mulu.l  d2,d1
        lea     (a6,d1.l),a1
        subq.l  #1,d0
        or.l    vk_ink,d0
        moveq   #0,d1
        move.b  (a1),d1
        move.w  (a2,d1.l*2),d1
        cmp.w   (a2,d0.l*2),d1
        bge.s   .keep
        move.b  d0,(a1)
.keep:  move.l  a5,d1
.no:    rts

; The round of D6 points at A4 among the edges
vk_round:
        bsr     vk_point
        fmove.d fp0,vk_x
        fmove.d fp1,vk_y
        fmove.d fp0,vk_x0
        fmove.d fp1,vk_y0
        subq.l  #2,d6
.each:  fmove.d vk_x,fp0
        fmove.d vk_y,fp1
        fmove.x fp0,fp2
        fmove.x fp1,fp3
        bsr     vk_point
        fmove.d fp0,vk_x
        fmove.d fp1,vk_y
        bsr.s   vk_edge
        dbf     d6,.each
        fmove.d vk_x,fp2                        ; back to where it began
        fmove.d vk_y,fp3
        fmove.d vk_x0,fp0
        fmove.d vk_y0,fp1
; … and the edge from FP2, FP3 to FP0, FP1
vk_edge:
        fcmp.x  fp1,fp3
        fbeq    .done                           ; (level: no edge)
        moveq   #-1,d0
        fbgt    .down
        moveq   #1,d0
        fmove.x fp0,fp4
        fmove.x fp2,fp0
        fmove.x fp4,fp2
        fmove.x fp1,fp4
        fmove.x fp3,fp1
        fmove.x fp4,fp3
.down:  move.l  vk_at,a0                        ; from FP0, FP1 down to FP2, FP3
        fmove.d fp0,(a0)+
        fmove.d fp1,(a0)+
        fmove.d fp3,(a0)+
        fmove.x fp2,fp4
        fsub.x  fp0,fp4
        fmove.x fp3,fp5
        fsub.x  fp1,fp5
        fdiv.x  fp5,fp4
        fmove.d fp4,(a0)+
        move.l  d0,(a0)+
        clr.l   (a0)+
        move.l  a0,vk_at
        addq.l  #1,vk_n
        fcmp.d  vk_top,fp1                      ; how far it goes each way
        fbge    .top
        fmove.d fp1,vk_top
.top:   fcmp.d  vk_bot,fp3
        fble    .bot
        fmove.d fp3,vk_bot
.bot:   fcmp.x  fp0,fp2
        fbge    .sides
        fmove.x fp0,fp4
        fmove.x fp2,fp0
        fmove.x fp4,fp2
.sides: fcmp.d  vk_l,fp0
        fbge    .left
        fmove.d fp0,vk_l
.left:  fcmp.d  vk_r,fp2
        fble    .done
        fmove.d fp2,vk_r
.done:  rts

; No edges
vk_none:
        clr.l   vk_n
        move.l  vk_edges,vk_at
        fmove.d vk_far,fp0
        fmove.d fp0,vk_l
        fmove.d fp0,vk_top
        fneg.x  fp0,fp0
        fmove.d fp0,vk_r
        fmove.d fp0,vk_bot
        rts

; What the edges go round filled: each row four times, each time how much of a pixel is to the right of each edge
; added up along it
vk_fill:
        movem.l d0-d7/a0-a6,-(sp)
        tst.l   vk_n
        beq     .out
        fmove.d vk_l,fp0                        ; D4 its first column, D5 after its last, D6, D7 its rows
        fmove.l fp0,d4
        subq.l  #1,d4
        bpl.s   .left
        moveq   #0,d4
.left:  fmove.d vk_r,fp0
        fmove.l fp0,d5
        addq.l  #2,d5
        cmp.l   vk_clip+4,d5
        ble.s   .right
        move.l  vk_clip+4,d5
.right: fmove.d vk_top,fp0
        fmove.l fp0,d6
        subq.l  #1,d6
        bpl.s   .top
        moveq   #0,d6
.top:   fmove.d vk_bot,fp0
        fmove.l fp0,d7
        addq.l  #2,d7
        cmp.l   vk_clip+12,d7
        ble.s   .bot
        move.l  vk_clip+12,d7
.bot:   move.l  d5,d3
        sub.l   d4,d3
        ble     .out
        move.l  d3,vk_wide
        lea     vk_dark,a5
        move.l  d6,d0
        mulu.l  vk_clip+4,d0
        move.l  vk_to,a4                        ; A4 the row, from its first column
        add.l   d0,a4
        add.l   d4,a4
.row:   cmp.l   d7,d6
        bge     .out
        fmove.l d6,fp7
        fadd.d  vk_eighth,fp7
        moveq   #4-1,d3
.sub:   move.l  vk_edges,a0
        move.l  vk_n,d2
.edge:  fcmp.d  8(a0),fp7
        fblt    .skip
        fcmp.d  16(a0),fp7
        fbge    .skip
        fmove.x fp7,fp0
        fsub.d  8(a0),fp0
        fmul.d  24(a0),fp0
        fadd.d  (a0),fp0
        fsub.l  d4,fp0                          ; where it is, from the first column
        moveq   #0,d0
        ftst.x  fp0
        fble    .at
        move.l  vk_wide,d0
        swap    d0
        fcmp.l  vk_wide,fp0
        fbge    .at
        fmul.d  vk_65536,fp0
        fmove.l fp0,d0
.at:    move.l  d0,d1
        clr.w   d1
        swap    d1
        move.l  vk_acc,a1
        lea     (a1,d1.l*4),a1
        and.l   #$FFFF,d0                       ; the pixel it is in: less by what is to its left
        lsr.l   #2,d0
        move.l  #16384,d1
        sub.l   d0,d1
        tst.l   32(a0)
        bpl.s   .plus
        neg.l   d0
        neg.l   d1
.plus:  add.l   d1,(a1)+
        add.l   d0,(a1)
.skip:  lea     VE_SIZE(a0),a0
        subq.l  #1,d2
        bne     .edge
        fadd.d  vk_quarter,fp7
        dbf     d3,.sub
        move.l  a4,a2                           ; the row, from what there is up to each pixel
        move.l  vk_acc,a1
        move.l  vk_wide,d2
        moveq   #0,d0
.px:    add.l   (a1),d0
        clr.l   (a1)+
        move.l  d0,d1
        beq.s   .next
        bpl.s   .pos
        neg.l   d1
.pos:   add.l   #2048,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        beq.s   .next
        cmp.l   #16,d1
        bls.s   .most
        moveq   #16,d1
.most:  subq.l  #1,d1
        or.l    vk_ink,d1
        moveq   #0,d3
        move.b  (a2),d3
        move.w  (a5,d3.l*2),d3
        cmp.w   (a5,d1.l*2),d3
        bge.s   .next
        move.b  d1,(a2)
.next:  addq.l  #1,a2
        subq.l  #1,d2
        bne.s   .px
        clr.l   (a1)+
        add.l   vk_clip+4,a4
        addq.l  #1,d6
        bra     .row
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts

; Nothing from the first point at A4 to the second
vk_clear:
        bsr     vk_point
        fmove.l fp0,d1                          ; D1, D2 to D3, D4
        fmove.l fp1,d2
        bsr     vk_point
        fmove.l fp0,d3
        fmove.l fp1,d4
        cmp.l   vk_clip+4,d3
        ble.s   .right
        move.l  vk_clip+4,d3
.right: cmp.l   vk_clip+12,d4
        ble.s   .row
        move.l  vk_clip+12,d4
.row:   cmp.l   d4,d2
        bge.s   .out
        move.l  d2,d0
        mulu.l  vk_clip+4,d0
        move.l  vk_to,a0
        add.l   d0,a0
        add.l   d1,a0
        move.l  d3,d0
        sub.l   d1,d0
        bra.s   .next
.px:    clr.b   (a0)+
.next:  subq.l  #1,d0
        bpl.s   .px
        addq.l  #1,d2
        bra.s   .row
.out:   rts

        data
        even
vk_tiny:        dc.d    0.000001                ; (for the FPU: whole ones with a point, for rmac)
vk_one:         dc.d    1.0
vk_05:          dc.d    0.5
vk_quarter:     dc.d    0.25
vk_eighth:      dc.d    0.125
vk_65536:       dc.d    65536.0
vk_far:         dc.d    1000000000.0
vk_corner:      dc.d    0.6
vk_least:       dc.d    0.3,0.45,0.65           ; half a line's width in pixels, at least

        bss
        even
vk_sx:          ds.l    2
vk_sy:          ds.l    2
vk_s:           ds.l    2
vk_half:        ds.l    2
vk_x:           ds.l    2
vk_y:           ds.l    2
vk_x0:          ds.l    2
vk_y0:          ds.l    2
vk_l:           ds.l    2
vk_r:           ds.l    2
vk_top:         ds.l    2
vk_bot:         ds.l    2
vk_ln:          ds.l    8
vk_clip:        ds.l    4
vk_to:          ds.l    1
vk_edges:       ds.l    1
vk_acc:         ds.l    1
vk_at:          ds.l    1
vk_n:           ds.l    1
vk_ink:         ds.l    1
vk_wide:        ds.l    1
vk_most:        ds.l    1
vk_light:       ds.l    1
vk_left:        ds.w    1
vk_unit:        ds.w    1
vec_bold:       ds.w    1
vk_rgb:         ds.l    256
vec_table:      ds.b    256
vk_dark:        ds.w    256
        text
