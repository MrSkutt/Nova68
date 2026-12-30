;  Meshes: objects in three dimensions, their points and three-cornered faces read from a file,
;  turned, lit and drawn in NovaOS's colours. Solid includes it.
;
;  It reads two kinds of file:
;
;    .n68m   Nova's own: "N68M", version.w (1), objects.w, colours.w, 22 bytes that are Solid's (its
;            lamps, solid_light.i) or 0; the colours, a long each ($00RRGGBB); then the objects: name (16 bytes, ending with 0), points.w, faces.w,
;            a long 0; its points; its faces
;    .3D2    the Atari ST's CAD-3D 2.0: $3D02, objects.w, lamps, 16 colours (3 bits a gun) and to
;            which group each belongs, 256 bytes in all; then the objects: name (9 bytes), points.w,
;            its points, faces.w, its faces, nothing to make an address even
;
;  A point is x, y, z, a word each in hundredths: x to the right, y away, z up. A face is its three
;  points' numbers in the object, against the clock seen from outside, and a word: its colour in the
;  low byte, in the high one the edges that are drawn as lines (4 the first, 2 the second, 1 the
;  third).
;
;  What an app calls:
;
;    ms_open    A0 = a file's bytes, D0 = how many → D0 = 0, or MSE_… (the one there before is kept)
;    ms_size    D1 × D2 = the view's size in pixels → D0 = 0, −1 no memory
;    ms_draw    A0 = the view's top left pixel, D1 = bytes a line: drawn as ms_yaw, ms_pitch, ms_zoom,
;               ms_panx, ms_pany, ms_look and ms_flat say; ms_whole ≠ 0: the ground everywhere (else
;               only where the object was and is)
;    ms_none    no object: only the ground is drawn
;    ms_far     ms_radius from ms_mid, wherever that is
;    ms_normals each face's light, when ms_verts has been changed
;    ms_shade   how light something is that looks a certain way (see there); ms_shades a colour in every light
;    ms_pick_at D1, D2 = a pixel of the view, seen as it would be drawn → D0 = the face there, −1 none
;
;  An app may show it in a room of its own: ms_mid is what is in the view's middle, ms_seen how far from
;  there it shows without perspective, ms_radius how far the furthest point is (ms_open sets all three
;  to what the object is). ms_under ≠ 0: a routine called when the ground is there and nothing else
;  yet. A face whose word has bit 15 set (MS_CHOSEN) has its edges in MS_MARK, whatever ms_look is, unless
;  ms_unmarked ≠ 0.
;
;  How it draws: every point is turned and put in perspective, x and y in sixteenths of a pixel, so
;  that a slow turn is smooth, and with how near it is (31 bits, the nearest the largest). That is
;  even across a face on the screen, so each pixel's is an addition from the one before, and a
;  pixel is drawn only if it is nearer than what is there (ms_z): faces come in any order and may go
;  through each other. A face has one light, by how it turns to the lamps; its colour in that light is
;  a tile of 4 × 4 pixels, made once, of NovaOS's 180 colours.
;
;  Its lamps: one over the viewer's left shoulder, until the app says otherwise: ms_nlamp of them (at
;  most 3), each a direction in ms_lamp (to the right, up, away: three doubles, 16384 long together) and
;  in ms_gain how many of the 32 shades it gives what faces it; ms_base is what there is without any.
;  ms_fixed ≠ 0: they stay with the object (x, y, z) when it is turned. ms_eye is how many times ms_radius
;  the eye is away, ms_lens √(ms_eye² − 1).

MSE_NOT         equ     1                       ; not a mesh
MSE_DAMAGED     equ     2                       ; ends too soon, or a face of points it has not
MSE_LARGE       equ     3                       ; more than MS_MAXV points
MSE_MEMORY      equ     4
MS_MAXV         equ     65535
MS_MAXOBJ       equ     80
MS_PT           equ     16                      ; a point turned: x.l, y.l (1/16 pixel), how near.l, a long
MS_SHADES       equ     32
MS_TILE         equ     16                      ; bytes: 4 rows of 4 pixels
MS_SOLID        equ     0                       ; ms_look
MS_EDGES        equ     1
MS_HIDDEN       equ     2
MS_WIRE         equ     3
MS_CUBE         equ     76                      ; NovaOS's 6 × 6 × 5 colours
MS_BIAS         equ     $00600000               ; an edge is so much nearer than its face
MS_CHOSEN       equ     $8000                   ; (in a face's last word)
MS_LAMPS        equ     3
MS_MARK         equ     (MS_CUBE+(5*30)+(3*5))  ; what is chosen: orange, and at its back
MS_MARKDIM      equ     (MS_CUBE+(3*30)+(1*5))
MO_NAME         equ     0                       ; an object in ms_objs: its name …
MO_V            equ     16                      ; … its first point and how many …
MO_NV           equ     20
MO_F            equ     24                      ; … its first face and how many
MO_NF           equ     28
MO_SIZE         equ     32

        text

; ── A file read ──────────────────────────────────────────────────────────────

ms_open:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,ms_file
        lea     (a0,d0.l),a1
        move.l  a1,ms_end
        moveq   #MSE_NOT,d7
        cmp.l   #32,d0
        blt     .out
        clr.w   ms_kind
        cmp.l   #"N68M",(a0)
        beq.s   .ours
        cmp.w   #$3D02,(a0)
        bne     .out
        move.w  #1,ms_kind
        moveq   #MSE_DAMAGED,d7
        cmp.l   #256,d0
        blt     .out
        moveq   #0,d1
        move.w  2(a0),d1
        move.l  d1,ms_nobj1
        move.l  #16,ms_ncol1
        lea     256(a0),a2
        bra.s   .counted
.ours:  moveq   #MSE_NOT,d7
        cmp.w   #1,4(a0)
        bne     .out
        moveq   #0,d1
        move.w  6(a0),d1
        move.l  d1,ms_nobj1
        moveq   #0,d1
        move.w  8(a0),d1
        move.l  d1,ms_ncol1
        moveq   #MSE_DAMAGED,d7
        beq     .out
        cmp.l   #256,d1
        bhi     .out
        lea     32(a0),a2
        lea     (a2,d1.l*4),a2
.counted:
        moveq   #MSE_DAMAGED,d7
        move.l  ms_nobj1,d1
        beq     .out
        cmp.l   #MS_MAXOBJ,d1
        bhi     .out
        move.l  a2,ms_first
        ; once through: how many points and faces, and that every face's are there
        moveq   #0,d5
        moveq   #0,d6
        move.l  ms_nobj1,d4
.count: bsr     ms_next
        bne     .out                            ; (D7 damaged)
        add.l   d1,d5
        add.l   d2,d6
        tst.l   d2
        beq.s   .fine
.face:  cmp.w   (a1)+,d1                        ; (word against word, unsigned)
        bls     .out
        cmp.w   (a1)+,d1
        bls     .out
        cmp.w   (a1)+,d1
        bls     .out
        moveq   #0,d0
        move.b  1(a1),d0
        tst.w   ms_kind
        beq.s   .colour
        and.w   #15,d0
.colour:
        cmp.l   ms_ncol1,d0
        bhs     .out
        addq.l  #2,a1
        subq.l  #1,d2
        bne.s   .face
.fine:  subq.l  #1,d4
        bne.s   .count
        tst.l   d6
        beq     .out
        moveq   #MSE_LARGE,d7
        cmp.l   #MS_MAXV,d5
        bhi     .out
        ; its memory: points, faces, normals, the points turned, the colours' tiles and inks
        moveq   #MSE_MEMORY,d7
        move.l  d5,d1
        mulu.l  #6+MS_PT,d1
        move.l  d6,d2
        lsl.l   #4,d2
        add.l   d2,d1
        move.l  ms_ncol1,d2
        mulu.l  #(MS_SHADES*MS_TILE)+4,d2
        add.l   d2,d1
        add.l   #64,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .out
        move.l  ms_mem,-(sp)
        move.l  d0,ms_mem
        move.l  (sp)+,d0
        beq.s   .shared
        move.l  d0,a0
        rom     ROM_MEMFREE
.shared:
        move.l  d5,ms_nv
        move.l  d6,ms_nf
        move.l  ms_nobj1,ms_nobj
        move.l  ms_ncol1,ms_ncol
        move.l  ms_mem,a0
        move.l  a0,ms_points                    ; (on 16 bytes)
        move.l  d5,d0
        lsl.l   #4,d0
        add.l   d0,a0
        move.l  a0,ms_faces
        lea     (a0,d6.l*8),a0
        move.l  a0,ms_norms
        lea     (a0,d6.l*8),a0
        move.l  a0,ms_tiles
        move.l  ms_ncol,d0
        mulu.l  #MS_SHADES*MS_TILE,d0
        add.l   d0,a0
        move.l  a0,ms_inks
        move.l  ms_ncol,d0
        lea     (a0,d0.l*4),a0
        move.l  a0,ms_verts
        bsr     ms_fill
        bsr     ms_measure
        bsr     ms_normals
        bsr     ms_colours
        moveq   #0,d7
.out:   move.l  d7,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; Its objects put together: points one after another, faces with their numbers among them all
ms_fill:
        move.l  ms_first,a2
        move.l  ms_verts,a4
        move.l  ms_faces,a5
        lea     ms_objs,a6
        moveq   #0,d5                           ; (points and faces so far)
        moveq   #0,d6
        move.l  ms_nobj,d4
.object:
        bsr     ms_next
        moveq   #14,d0                          ; its name: 8 letters, or 15
        tst.w   ms_kind
        beq.s   .name
        moveq   #7,d0
.name:  move.b  (a3)+,(a6)+
        dbeq    d0,.name
        beq.s   .ended
        clr.b   (a6)+
.ended: move.l  a6,d3
        lea     ms_objs,a6
        sub.l   a6,d3
        add.l   #MO_SIZE-1,d3
        and.l   #-MO_SIZE,d3                    ; the next one's place …
        lea     -MO_SIZE(a6,d3.l),a6            ; … and this one's
        move.l  d5,MO_V(a6)
        move.l  d1,MO_NV(a6)
        move.l  d6,MO_F(a6)
        move.l  d2,MO_NF(a6)
        lea     MO_SIZE(a6),a6
        move.l  d1,d3
        beq.s   .points
.point: move.w  (a0)+,(a4)+
        move.w  (a0)+,(a4)+
        move.w  (a0)+,(a4)+
        subq.l  #1,d3
        bne.s   .point
.points:
        move.l  d2,d3
        beq.s   .faces
.face:  move.w  (a1)+,d0
        add.w   d5,d0
        move.w  d0,(a5)+
        move.w  (a1)+,d0
        add.w   d5,d0
        move.w  d0,(a5)+
        move.w  (a1)+,d0
        add.w   d5,d0
        move.w  d0,(a5)+
        move.w  (a1)+,d0
        and.w   #$7FF,d0
        tst.w   ms_kind
        beq.s   .look
        and.w   #$70F,d0
.look:  move.w  d0,(a5)+
        subq.l  #1,d3
        bne.s   .face
.faces: add.l   d1,d5
        add.l   d2,d6
        subq.l  #1,d4
        bne     .object
        rts

; The object at A2 → Z set, A0 its points, D1 how many, A1 its faces, D2 how many, A3 its name, A2 the
; next; or Z clear: the file ends in it
ms_next:
        movem.l d3-d4,-(sp)
        move.l  ms_end,d4
        move.l  a2,a3
        moveq   #0,d1
        moveq   #0,d2
        tst.w   ms_kind
        bne.s   .theirs
        move.l  d4,d0
        sub.l   a2,d0
        cmp.l   #24,d0
        blt.s   .short
        move.w  16(a2),d1
        move.w  18(a2),d2
        lea     24(a2),a0
        move.l  d1,d3
        mulu.l  #6,d3
        lea     (a0,d3.l),a1
        lea     (a1,d2.l*8),a2
        cmp.l   d4,a2
        bhi.s   .short
        bra.s   .good
.theirs:
        move.l  d4,d0
        sub.l   a2,d0
        cmp.l   #13,d0
        blt.s   .short
        move.w  9(a2),d1
        lea     11(a2),a0
        move.l  d1,d3
        mulu.l  #6,d3
        lea     (a0,d3.l),a1
        move.l  d4,d0
        sub.l   a1,d0
        cmp.l   #2,d0
        blt.s   .short
        move.w  (a1)+,d2
        lea     (a1,d2.l*8),a2
        cmp.l   d4,a2
        bhi.s   .short
.good:  movem.l (sp)+,d3-d4
        cmp.w   d0,d0
        rts
.short: movem.l (sp)+,d3-d4
        move.w  #0,ccr
        rts

; Its middle (ms_mid, a long each) and how far its furthest point is from it (ms_radius, a double)
ms_measure:
        move.l  ms_verts,a0
        move.l  ms_nv,d7
        lea     ms_low,a1
        move.l  #$7FFF7FFF,(a1)
        move.l  #$7FFF8000,4(a1)                ; (the least of x, y, z, then the most)
        move.l  #$80008000,8(a1)
.point: moveq   #0,d6
.axis:  move.w  (a0)+,d0
        cmp.w   (a1,d6.l),d0
        bge.s   .low
        move.w  d0,(a1,d6.l)
.low:   cmp.w   6(a1,d6.l),d0
        ble.s   .high
        move.w  d0,6(a1,d6.l)
.high:  addq.l  #2,d6
        cmp.w   #6,d6
        bne.s   .axis
        subq.l  #1,d7
        bne.s   .point
        lea     ms_mid,a2
        moveq   #2,d6
.mid:   move.w  6(a1),d0
        ext.l   d0
        move.w  (a1)+,d1
        ext.l   d1
        add.l   d1,d0
        asr.l   #1,d0
        move.l  d0,(a2)+
        dbf     d6,.mid
        bsr.s   ms_far
        move.l  ms_radius,ms_seen
        move.l  ms_radius+4,ms_seen+4
        rts

; How far from ms_mid the furthest point is → ms_radius
ms_far: movem.l d0/d7/a0,-(sp)
        fmove.l #1,fp7                          ; (the square of the furthest)
        move.l  ms_nv,d7
        beq     .none
        move.l  ms_verts,a0
.far:   move.w  (a0)+,d0
        ext.l   d0
        sub.l   ms_mid,d0
        fmove.l d0,fp0
        fmul.x  fp0,fp0
        move.w  (a0)+,d0
        ext.l   d0
        sub.l   ms_mid+4,d0
        fmove.l d0,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        move.w  (a0)+,d0
        ext.l   d0
        sub.l   ms_mid+8,d0
        fmove.l d0,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fcmp.x  fp7,fp0
        fble    .nearer
        fmove.x fp0,fp7
.nearer:
        subq.l  #1,d7
        bne.s   .far
.none:  fsqrt.x fp7,fp7
        fmove.d fp7,ms_radius
        movem.l (sp)+,d0/d7/a0
        rts

; No object any more
ms_none:
        movem.l d0/a0,-(sp)
        move.l  ms_mem,d0
        beq.s   .none
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  clr.l   ms_mem
        clr.l   ms_nv
        clr.l   ms_nf
        clr.l   ms_nobj
        movem.l (sp)+,d0/a0
        rts

; Which way each face looks: a word an axis, 16384 long
ms_normals:
        movem.l d0/d7/a0-a5,-(sp)
        move.l  ms_faces,a4
        move.l  ms_norms,a5
        move.l  ms_verts,a3
        move.l  ms_nf,d7
.face:  moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a0
        moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a1
        moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a2
        addq.l  #2,a4
        fmove.w (a1)+,fp0                       ; one side …
        fsub.w  (a0),fp0
        fmove.w (a1)+,fp1
        fsub.w  2(a0),fp1
        fmove.w (a1)+,fp2
        fsub.w  4(a0),fp2
        fmove.w (a2)+,fp3                       ; … and another
        fsub.w  (a0)+,fp3
        fmove.w (a2)+,fp4
        fsub.w  (a0)+,fp4
        fmove.w (a2)+,fp5
        fsub.w  (a0)+,fp5
        fmove.x fp1,fp6                         ; x = y1 z2 − z1 y2
        fmul.x  fp5,fp6
        fmove.x fp2,fp7
        fmul.x  fp4,fp7
        fsub.x  fp7,fp6
        fmul.x  fp3,fp2                         ; y = z1 x2 − x1 z2
        fmul.x  fp0,fp5
        fsub.x  fp5,fp2
        fmul.x  fp4,fp0                         ; z = x1 y2 − y1 x2
        fmul.x  fp3,fp1
        fsub.x  fp1,fp0
        fmove.x fp6,fp3                         ; its length
        fmul.x  fp3,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmove.x fp0,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmove.l #0,fp5
        fcmp.x  fp5,fp3
        fbgt    .some
        clr.l   (a5)+                           ; (no face at all: a line or a point)
        clr.l   (a5)+
        bra.s   .next
.some:  fsqrt.x fp3,fp3
        fmove.l #16384,fp4
        fdiv.x  fp3,fp4
        fmul.x  fp4,fp6
        fmul.x  fp4,fp2
        fmul.x  fp4,fp0
        fmove.w fp6,(a5)+
        fmove.w fp2,(a5)+
        fmove.w fp0,(a5)+
        clr.w   (a5)+
.next:  subq.l  #1,d7
        bne     .face
        movem.l (sp)+,d0/d7/a0-a5
        rts

; ── Colours ──────────────────────────────────────────────────────────────────

; Each colour in every light, and as a line: bright, dim
ms_colours:
        moveq   #0,d7
.colour:
        bsr     ms_rgb                          ; → ms_r, ms_g, ms_b
        move.l  ms_tiles,a0
        move.l  d7,d0
        mulu.l  #MS_SHADES*MS_TILE,d0
        add.l   d0,a0
        bsr.s   ms_shades
        move.l  ms_inks,a2
        lea     (a2,d7.l*4),a2
        move.w  #256,d5
        moveq   #0,d4
        bsr     ms_lit
        bsr     ms_nearest
        move.b  d0,(a2)+
        move.w  #110,d5
        moveq   #0,d4
        bsr     ms_lit
        bsr     ms_nearest
        move.b  d0,(a2)+
        addq.l  #1,d7
        cmp.l   ms_ncol,d7
        blo.s   .colour
        rts

; ms_r, ms_g, ms_b in every light, a tile each, at A0 (D0–D6, A0 and A1 lost)
ms_shades:
        lea     ms_gains,a1
        moveq   #MS_SHADES-1,d6
.shade: move.w  (a1)+,d5                        ; so much of it (of 256) …
        move.w  (a1)+,d4                        ; … and so much white on it
        bsr     ms_lit
        bsr     ms_make_tile
        dbf     d6,.shade
        rts

; Colour D7 of the file → ms_r, ms_g, ms_b (0–255). CAD-3D's: the brightest of its group, whose
; others are the same in less light
ms_rgb: movem.l d0-d5/a0-a1,-(sp)
        move.l  ms_file,a0
        tst.w   ms_kind
        bne.s   .theirs
        move.l  32(a0,d7.l*4),d0
        move.l  d0,d1
        and.l   #255,d1
        move.w  d1,ms_b
        lsr.l   #8,d0
        move.l  d0,d1
        and.l   #255,d1
        move.w  d1,ms_g
        lsr.l   #8,d0
        and.l   #255,d0
        move.w  d0,ms_r
        bra     .done
.theirs:
        lea     36(a0),a1                       ; the colours; their groups after them
        lea     68(a0),a0
        move.w  (a0,d7.l*2),d5
        moveq   #-1,d4                          ; (the brightest so far)
        moveq   #0,d3
.each:  cmp.w   (a0,d3.l*2),d5
        bne.s   .other
        move.w  (a1,d3.l*2),d0
        move.w  d0,d1                           ; its three guns added
        and.w   #7,d1
        move.w  d0,d2
        lsr.w   #4,d2
        and.w   #7,d2
        add.w   d2,d1
        move.w  d0,d2
        lsr.w   #8,d2
        and.w   #7,d2
        add.w   d2,d1
        cmp.w   d4,d1
        ble.s   .other
        move.w  d1,d4
        move.w  d0,ms_r
.other: addq.l  #1,d3
        cmp.w   #16,d3
        bne.s   .each
        move.w  ms_r,d0
        move.w  d0,d1
        and.l   #7,d1
        mulu.w  #255,d1
        divu.w  #7,d1
        move.w  d1,ms_b
        lsr.w   #4,d0
        move.w  d0,d1
        and.l   #7,d1
        mulu.w  #255,d1
        divu.w  #7,d1
        move.w  d1,ms_g
        lsr.w   #4,d0
        and.l   #7,d0
        mulu.w  #255,d0
        divu.w  #7,d0
        move.w  d0,ms_r
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; ms_r … in the light D5 (of 256), D4 (of 256) of the way to white → D1, D2, D3
ms_lit: move.w  ms_r,d1
        bsr.s   .one
        move.w  d1,-(sp)
        move.w  ms_g,d1
        bsr.s   .one
        move.w  d1,d2
        move.w  ms_b,d1
        bsr.s   .one
        move.w  d1,d3
        move.w  (sp)+,d1
        rts
.one:   mulu.w  d5,d1
        lsr.l   #8,d1
        move.w  #255,d0
        sub.w   d1,d0
        mulu.w  d4,d0
        lsr.l   #8,d0
        add.w   d0,d1
        rts

; D1, D2, D3 (red, green, blue, 0–255) → D0 the nearest of the 180
ms_nearest:
        movem.l d1-d3,-(sp)
        moveq   #127,d0
        bsr.s   ms_pick
        movem.l (sp)+,d1-d3
        rts

; … with D0 (0–255) added to each before it is cut to a step → D0 the colour (D1–D3 lost)
ms_pick:
        mulu.w  #5,d1
        add.w   d0,d1
        lsr.w   #8,d1
        mulu.w  #30,d1
        mulu.w  #5,d2
        add.w   d0,d2
        lsr.w   #8,d2
        mulu.w  #5,d2
        lsl.w   #2,d3
        add.w   d0,d3
        lsr.w   #8,d3
        moveq   #MS_CUBE,d0
        add.w   d1,d0
        add.w   d2,d0
        add.w   d3,d0
        rts

; D1, D2, D3 as a tile at A0 (moved on): 4 × 4 pixels that are that colour together
ms_make_tile:
        movem.l d5/a1,-(sp)
        lea     ms_bayer,a1
        moveq   #15,d5
.pixel: movem.w d1-d3,-(sp)
        moveq   #0,d0
        move.b  (a1)+,d0
        bsr.s   ms_pick
        move.b  d0,(a0)+
        movem.w (sp)+,d1-d3
        dbf     d5,.pixel
        movem.l (sp)+,d5/a1
        rts

; ── The view ─────────────────────────────────────────────────────────────────

ms_size:
        movem.l d1-d7/a0-a2,-(sp)
        and.l   #$FFFF,d1
        and.l   #$FFFF,d2
        tst.l   ms_z
        beq.s   .new
        cmp.l   ms_vw,d1
        bne.s   .new
        cmp.l   ms_vh,d2
        beq     .ok
.new:   move.l  d1,ms_vw
        move.l  d2,ms_vh
        move.l  ms_z,d0
        beq.s   .free
        move.l  d0,a0
        rom     ROM_MEMFREE
        clr.l   ms_z
.free:  move.l  d1,d3
        lsl.l   #2,d3
        move.l  d3,ms_zline
        mulu.l  d2,d1                           ; how near, a long a pixel (and what clearing it may
        move.l  d1,d4                           ;   go past its end); the ground, a byte
        move.l  d1,d3
        lsl.l   #2,d3
        add.l   d3,d1
        add.l   #256,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .none
        move.l  d0,ms_z
        add.l   d3,d0
        add.l   #128,d0
        move.l  d0,ms_ground
        ; the ground: night above, a little lighter below
        move.l  d0,a2
        moveq   #0,d7
.row:   move.l  d7,d6
        lsl.l   #8,d6
        divu.l  ms_vh,d6                        ; how far down, of 256
        moveq   #51,d1                          ; (the three together: only two colours a row)
        mulu.w  d6,d1
        lsr.l   #8,d1
        move.w  d1,d2
        move.w  d6,d3
        lsr.w   #2,d3
        add.w   #64,d3
        lea     ms_row,a0
        bsr     ms_make_tile
        move.l  d7,d0
        and.w   #3,d0
        lea     ms_row,a0
        move.l  (a0,d0.w*4),d0
        move.l  ms_vw,d1
.pixel: rol.l   #8,d0
        move.b  d0,(a2)+
        subq.l  #1,d1
        bne.s   .pixel
        addq.l  #1,d7
        cmp.l   ms_vh,d7
        blo     .row
        move.w  #1,ms_whole
.ok:    movem.l (sp)+,d1-d7/a0-a2
        moveq   #0,d0
        rts
.none:  movem.l (sp)+,d1-d7/a0-a2
        moveq   #-1,d0
        rts

ms_draw:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,ms_dst
        move.l  d1,ms_line
        tst.l   ms_z
        beq.s   .done
        clr.l   ms_x0                           ; (no object: nowhere)
        clr.l   ms_y0
        clr.l   ms_x1
        clr.l   ms_y1
        bsr     ms_turn
        tst.l   ms_mem
        beq.s   .ground
        bsr     ms_place
.ground:
        bsr     ms_erase
        move.l  ms_under,d0
        beq.s   .faces
        move.l  d0,a0
        jsr     (a0)
.faces: tst.l   ms_mem
        beq.s   .done
        bsr     ms_all_faces
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The view's numbers: ms_m, how x, y and z make across, up and away (the middle taken off), and the
; lamp's place seen from the object
ms_turn:
        fmove.d ms_degree,fp1                   ; (a tenth of one)
        fmove.x fp1,fp0
        fmul.w  ms_yaw,fp0
        fmul.w  ms_pitch,fp1
        fmove.x fp0,fp2
        fsin.x  fp0,fp0                         ; FP0, FP2 the yaw's sine and cosine
        fcos.x  fp2,fp2
        fmove.x fp1,fp3
        fsin.x  fp1,fp1                         ; FP1, FP3 the pitch's
        fcos.x  fp3,fp3
        lea     ms_m,a0
        fmove.d fp2,(a0)                        ; across: cy, −sy, 0
        fmove.x fp0,fp4
        fneg.x  fp4,fp4
        fmove.d fp4,8(a0)
        clr.l   16(a0)
        clr.l   20(a0)
        fmove.x fp0,fp4                         ; up: sy sp, cy sp, cp
        fmul.x  fp1,fp4
        fmove.d fp4,24(a0)
        fmove.x fp2,fp4
        fmul.x  fp1,fp4
        fmove.d fp4,32(a0)
        fmove.d fp3,40(a0)
        fmul.x  fp3,fp0                         ; away: sy cp, cy cp, −sp
        fmove.d fp0,48(a0)
        fmul.x  fp3,fp2
        fmove.d fp2,56(a0)
        fneg.x  fp1,fp1
        fmove.d fp1,64(a0)
        ; the lamps: each axis's share of them, 16384 long, and their gain
        lea     ms_lamp,a1
        lea     ms_light,a2
        lea     ms_gain,a3
        moveq   #MS_LAMPS-1,d2
.lamp:  lea     ms_m,a0
        moveq   #2,d1
        tst.w   ms_fixed
        beq.s   .axis
.stays: fmove.d (a1)+,fp0
        fmove.w fp0,(a2)+
        dbf     d1,.stays
        bra.s   .gain
.axis:  fmove.d (a0),fp0
        fmul.d  (a1),fp0
        fmove.d 24(a0),fp1
        fmul.d  8(a1),fp1
        fadd.x  fp1,fp0
        fmove.d 48(a0),fp1
        fmul.d  16(a1),fp1
        fadd.x  fp1,fp0
        fmove.w fp0,(a2)+
        addq.l  #8,a0
        dbf     d1,.axis
        lea     24(a1),a1
.gain:  move.w  (a3)+,(a2)+
        dbf     d2,.lamp
        ; the middle taken off
        lea     ms_m,a0
        lea     ms_off,a1
        moveq   #2,d1
.off:   fmove.d (a0)+,fp0
        fmul.l  ms_mid,fp0
        fmove.d (a0)+,fp1
        fmul.l  ms_mid+4,fp1
        fadd.x  fp1,fp0
        fmove.d (a0)+,fp1
        fmul.l  ms_mid+8,fp1
        fadd.x  fp1,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,(a1)+
        dbf     d1,.off
        ; so large that it fits as it turns, times the zoom: the view's smaller side, 1/16 pixels
        move.l  ms_vh,d0
        cmp.l   ms_vw,d0
        ble.s   .least
        move.l  ms_vw,d0
.least: fmove.l d0,fp0
        fmul.d  ms_fit,fp0                      ; (0.5 · 16 / 256)
        fmul.l  ms_zoom,fp0
        tst.w   ms_flat
        bne.s   .flat
        fmul.d  ms_lens,fp0                     ; the eye is 3.4 times its radius away: √(3.4² − 1)
        fmove.d fp0,ms_scale
        fmove.d ms_radius,fp1
        fmul.d  ms_eye,fp1
        fmove.x fp1,fp2
        fadd.d  ms_off+16,fp2
        fmove.d fp2,ms_off+16
        fsub.d  ms_radius,fp1                   ; the nearest it can be is almost 2³¹
        fmul.d  ms_most,fp1
        fmove.d fp1,ms_near
        bra.s   .middle
.flat:  fdiv.d  ms_seen,fp0
        fmove.d fp0,ms_scale
        fmove.d ms_most,fp1                     ; (half of it a radius)
        fmul.d  ms_half_of,fp1
        fdiv.d  ms_radius,fp1
        fmove.d fp1,ms_near
.middle:
        move.l  ms_vw,d0
        lsl.l   #3,d0
        move.l  ms_panx,d1
        lsl.l   #4,d1
        add.l   d1,d0
        move.l  d0,ms_cx
        move.l  ms_vh,d0
        lsl.l   #3,d0
        move.l  ms_pany,d1
        lsl.l   #4,d1
        add.l   d1,d0
        move.l  d0,ms_cy
        rts

; Every point turned and put on the screen (ms_points), and the part of the view they take: ms_x0 …
ms_place:
        move.l  ms_verts,a0
        move.l  ms_points,a1
        lea     ms_m,a2
        lea     ms_off,a3
        move.l  ms_nv,d7
        move.l  #$7FFFFFFF,d2                   ; the least x, y …
        move.l  d2,d3
        move.l  #$80000000,d4                   ; … and the most
        move.l  d4,d5
        fmove.d ms_scale,fp7
.point: fmove.w (a0)+,fp0
        fmove.w (a0)+,fp1
        fmove.w (a0)+,fp2
        fmove.x fp0,fp3                         ; across
        fmul.d  (a2),fp3
        fmove.x fp1,fp4
        fmul.d  8(a2),fp4
        fadd.x  fp4,fp3
        fadd.d  (a3),fp3
        fmove.x fp0,fp5                         ; up
        fmul.d  24(a2),fp5
        fmove.x fp1,fp4
        fmul.d  32(a2),fp4
        fadd.x  fp4,fp5
        fmove.x fp2,fp4
        fmul.d  40(a2),fp4
        fadd.x  fp4,fp5
        fadd.d  8(a3),fp5
        fmul.d  48(a2),fp0                      ; away
        fmul.d  56(a2),fp1
        fadd.x  fp1,fp0
        fmul.d  64(a2),fp2
        fadd.x  fp2,fp0
        fadd.d  16(a3),fp0
        tst.w   ms_flat
        bne.s   .flat
        fmove.l #1,fp6
        fdiv.x  fp0,fp6
        fmul.x  fp6,fp3
        fmul.x  fp6,fp5
        fmul.d  ms_near,fp6
        bra.s   .screen
.flat:  fmove.d ms_radius,fp6                   ; (nearer: larger, evenly)
        fsub.x  fp0,fp6
        fmul.d  ms_near,fp6
.screen:
        fmul.x  fp7,fp3
        fmul.x  fp7,fp5
        fmove.l fp3,d0
        add.l   ms_cx,d0
        fmove.l fp5,d1
        neg.l   d1
        add.l   ms_cy,d1
        move.l  d0,(a1)+
        move.l  d1,(a1)+
        fmove.l fp6,(a1)+
        addq.l  #4,a1
        cmp.l   d2,d0
        bge.s   .left
        move.l  d0,d2
.left:  cmp.l   d4,d0
        ble.s   .right
        move.l  d0,d4
.right: cmp.l   d3,d1
        bge.s   .top
        move.l  d1,d3
.top:   cmp.l   d5,d1
        ble.s   .bottom
        move.l  d1,d5
.bottom:
        subq.l  #1,d7
        bne     .point
        asr.l   #4,d2                           ; in pixels, one more all round, inside the view
        subq.l  #1,d2
        bpl.s   .x0
        moveq   #0,d2
.x0:    asr.l   #4,d3
        subq.l  #1,d3
        bpl.s   .y0
        moveq   #0,d3
.y0:    asr.l   #4,d4
        addq.l  #2,d4
        cmp.l   ms_vw,d4
        ble.s   .x1
        move.l  ms_vw,d4
.x1:    asr.l   #4,d5
        addq.l  #2,d5
        cmp.l   ms_vh,d5
        ble.s   .y1
        move.l  ms_vh,d5
.y1:    cmp.l   d2,d4                           ; (all of it outside: nowhere)
        ble.s   .none
        cmp.l   d3,d5
        bgt.s   .some
.none:  moveq   #0,d2
        moveq   #0,d3
        moveq   #0,d4
        moveq   #0,d5
.some:  movem.l d2-d5,ms_x0
        rts

; The ground put back where the object was and where it will be, and nothing near there yet
ms_erase:
        movem.l ms_x0,d2-d5
        tst.w   ms_whole
        beq.s   .part
        clr.w   ms_whole
        moveq   #0,d0
        moveq   #0,d1
        move.l  ms_vw,d6
        move.l  ms_vh,d7
        bra.s   .copy
.part:  movem.l ms_was,d0-d1/d6-d7              ; both: the least and the most of each
        cmp.l   d0,d6
        ble.s   .new                            ; (it was nowhere)
        cmp.l   d2,d4
        ble.s   .copy                           ; (it is nowhere)
        cmp.l   d2,d0
        ble.s   .a
        move.l  d2,d0
.a:     cmp.l   d3,d1
        ble.s   .c
        move.l  d3,d1
.c:     cmp.l   d4,d6
        bge.s   .e
        move.l  d4,d6
.e:     cmp.l   d5,d7
        bge.s   .copy
        move.l  d5,d7
        bra.s   .copy
.new:   movem.l d2-d5,-(sp)
        movem.l (sp)+,d0-d1/d6-d7
.copy:  movem.l d2-d5,ms_was
        sub.l   d0,d6
        ble.s   .near
        sub.l   d1,d7
        ble.s   .near
        lea     BLT,a0
        move.l  ms_vw,BLT_SRC_STRIDE(a0)
        move.l  ms_line,BLT_DST_STRIDE(a0)
        move.l  d1,d4
        mulu.l  ms_vw,d4
        add.l   d0,d4
        add.l   ms_ground,d4
        move.l  d4,BLT_SRC(a0)
        mulu.l  ms_line,d1
        add.l   d0,d1
        add.l   ms_dst,d1
        move.l  d1,BLT_DST(a0)
        move.w  d6,BLT_W(a0)
        move.w  d7,BLT_H(a0)
        clr.w   BLT_SRC_W(a0)
        clr.w   BLT_SRC_H(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.near:  movem.l ms_x0,d2-d5                     ; meanwhile what is near: 24 pixels at a time (past the
        sub.l   d2,d4                           ;   right is the next row's left, not drawn yet either)
        ble.s   .wait
        sub.l   d3,d5
        ble.s   .wait
        fmove.l #0,fp0
        fmove.x fp0,fp1
        fmove.x fp0,fp2
        fmove.x fp0,fp3
        fmove.x fp0,fp4
        fmove.x fp0,fp5
        fmove.x fp0,fp6
        fmove.x fp0,fp7
        mulu.l  ms_zline,d3
        add.l   ms_z,d3
        move.l  d3,a1
        lea     (a1,d2.l*4),a1
        add.l   #23,d4
        divu.l  #24,d4
        move.l  d4,d0
        mulu.l  #96,d0
        add.l   d0,a1                           ; (from its end: all of FP0–FP7 at once goes down only)
.row:   move.l  a1,a0
        move.l  d4,d0
.clear: fmovem.x fp0-fp7,-(a0)
        subq.l  #1,d0
        bne.s   .clear
        add.l   ms_zline,a1
        subq.l  #1,d5
        bne.s   .row
.wait:  btst    #0,BLT+BLT_CMD+3
        bne.s   .wait
        rts

; ── Faces ────────────────────────────────────────────────────────────────────

ms_all_faces:
        move.l  ms_faces,ms_face
        move.l  ms_norms,ms_norm
        move.l  ms_nf,ms_left
.face:  move.l  ms_face,a4
        move.l  ms_points,a3
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a0
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a1
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a2
        move.w  (a4)+,d6                        ; its colour and edges
        move.l  a4,ms_face
        fmove.l (a1),fp0                        ; from its first corner to the others …
        fsub.l  (a0),fp0
        fmove.l 4(a1),fp1
        fsub.l  4(a0),fp1
        fmove.l (a2),fp2
        fsub.l  (a0),fp2
        fmove.l 4(a2),fp3
        fsub.l  4(a0),fp3
        fmove.x fp0,fp4
        fmul.x  fp3,fp4
        fmove.x fp1,fp5
        fmul.x  fp2,fp5
        fsub.x  fp5,fp4                         ; … twice its area: less than 0, it looks at us
        fmove.l #0,fp6
        cmp.w   #MS_WIRE,ms_look
        beq     .wire
        fcmp.x  fp6,fp4
        fbge    .next
        movem.l a0-a2,ms_corners
        move.w  d6,-(sp)
        cmp.w   #MS_HIDDEN,ms_look
        beq.s   .tile
        move.l  ms_norm,a3                      ; its light
        movem.w (a3),d1-d3
        lea     ms_light,a4
        bsr     ms_shade
        and.l   #255,d6
        lsl.l   #5,d6                           ; (MS_SHADES)
        add.l   d6,d0
        lsl.l   #4,d0
        add.l   ms_tiles,d0
        move.l  d0,ms_tile
.tile:  bsr     ms_fill_face
        move.w  (sp)+,d6
        bmi.s   .chosen
.usual: cmp.w   #MS_SOLID,ms_look
        beq     .next
        moveq   #0,d0
        move.b  d6,d0
        move.l  ms_inks,a3
        move.b  (a3,d0.l*4),d5                  ; hidden lines: its colour
        cmp.w   #MS_HIDDEN,ms_look
        beq.s   .ink
        moveq   #MS_CUBE,d5                     ; on a solid one: black
.ink:   move.l  #MS_BIAS,ms_lift
        movem.l ms_corners,a0-a2
        bsr     .edges
        bra.s   .next
.chosen:
        tst.w   ms_unmarked
        bne.s   .usual
        move.w  #MS_MARK,d5
        bra.s   .ink
.wire:  movem.l a0-a2,ms_corners                ; lines alone: those at its back dim, under the rest
        moveq   #0,d0
        move.b  d6,d0
        move.l  ms_inks,a3
        lea     (a3,d0.l*4),a3
        move.l  #2,ms_lift
        fcmp.x  fp6,fp4
        fblt    .front
        addq.l  #1,a3
        move.l  #1,ms_lift
.front: move.b  (a3),d5
        tst.w   d6
        bpl.s   .plain
        tst.w   ms_unmarked
        bne.s   .plain
        move.w  #MS_MARK,d5
        cmp.l   #1,ms_lift
        bne.s   .plain
        move.w  #MS_MARKDIM,d5
.plain:
        bsr     .edges
.next:  addq.l  #8,ms_norm
        subq.l  #1,ms_left
        bne     .face
        rts

; Those of its edges that are lines (D6), in colour D5
.edges: btst    #10,d6
        beq.s   .second
        movem.l a0-a2,-(sp)
        bsr     ms_edge
        movem.l (sp)+,a0-a2
.second:
        btst    #9,d6
        beq.s   .third
        movem.l a0-a2,-(sp)
        move.l  a2,a0
        bsr     ms_edge
        movem.l (sp)+,a0-a2
.third: btst    #8,d6
        beq.s   .drawn
        movem.l a0-a2,-(sp)
        move.l  a2,a1
        bsr     ms_edge
        movem.l (sp)+,a0-a2
.drawn: rts

; How light a face is that looks along D1, D2, D3 (16384 long), under the lamps A4 (as ms_light has them) → D0
; 0–31 (D4, D5, D7 and A4 lost)
ms_shade:
        move.l  d6,-(sp)
        moveq   #0,d0
        moveq   #0,d6
        move.w  ms_nlamp,d4
        bra.s   .next
.lamp:  move.w  (a4)+,d5                        ; how it turns to it, −2²⁸ … 2²⁸
        muls.w  d1,d5
        move.w  (a4)+,d7
        muls.w  d2,d7
        add.l   d7,d5
        move.w  (a4)+,d7
        muls.w  d3,d7
        add.l   d7,d5
        asr.l   #8,d5
        asr.l   #6,d5
        move.w  (a4)+,d7
        tst.l   d5                              ; towards it: lighter; away from the first: darker, by a
        bpl.s   .lit                            ;   quarter of it
        tst.w   d6
        bne.s   .next
        lsr.w   #2,d7
.lit:   muls.w  d7,d5
        add.l   d5,d0
        moveq   #1,d6
.next:  dbf     d4,.lamp
        asr.l   #8,d0
        asr.l   #6,d0
        move.w  ms_base,d5
        ext.l   d5
        add.l   d5,d0
        bpl.s   .least
        moveq   #0,d0
.least: moveq   #MS_SHADES-1,d5
        cmp.l   d5,d0
        ble.s   .most
        move.l  d5,d0
.most:  move.l  (sp)+,d6
        rts

; The face seen at D1, D2 (a pixel of the view) → D0 its number, −1 if there is none
ms_pick_at:
        movem.l d1-d7/a0-a5,-(sp)
        move.l  #-1,ms_found
        tst.l   ms_mem
        beq     .done
        lsl.l   #4,d1
        addq.l  #8,d1
        lsl.l   #4,d2
        addq.l  #8,d2
        move.l  d1,ms_pickx
        move.l  d2,ms_picky
        bsr     ms_turn
        bsr     ms_place
        fmove.l #-1,fp7                         ; (the nearest so far)
        move.l  ms_faces,a4
        move.l  ms_points,a3
        moveq   #0,d7
.face:  moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a0
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a1
        moveq   #0,d0
        move.w  (a4)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a2
        addq.l  #2,a4
        move.l  (a0),d1                         ; its corners from there: all on one side, it is not here
        sub.l   ms_pickx,d1
        move.l  (a1),d2
        sub.l   ms_pickx,d2
        move.l  (a2),d3
        sub.l   ms_pickx,d3
        move.l  d1,d0
        or.l    d2,d0
        or.l    d3,d0
        bpl     .next
        move.l  d1,d0
        and.l   d2,d0
        and.l   d3,d0
        bmi     .next
        move.l  4(a0),d4
        sub.l   ms_picky,d4
        move.l  4(a1),d5
        sub.l   ms_picky,d5
        move.l  4(a2),d6
        sub.l   ms_picky,d6
        move.l  d4,d0
        or.l    d5,d0
        or.l    d6,d0
        bpl     .next
        move.l  d4,d0
        and.l   d5,d0
        and.l   d6,d0
        bmi     .next
        fmove.l #0,fp6
        fmove.l d2,fp0                          ; what each corner has of it: none more than 0, it is in it
        fmul.l  d6,fp0
        fmove.l d3,fp3
        fmul.l  d5,fp3
        fsub.x  fp3,fp0
        fcmp.x  fp6,fp0
        fbgt    .next
        fmove.l d3,fp1
        fmul.l  d4,fp1
        fmove.l d1,fp3
        fmul.l  d6,fp3
        fsub.x  fp3,fp1
        fcmp.x  fp6,fp1
        fbgt    .next
        fmove.l d1,fp2
        fmul.l  d5,fp2
        fmove.l d2,fp3
        fmul.l  d4,fp3
        fsub.x  fp3,fp2
        fcmp.x  fp6,fp2
        fbgt    .next
        fmove.x fp0,fp4
        fadd.x  fp1,fp4
        fadd.x  fp2,fp4
        fcmp.x  fp6,fp4
        fbeq    .next
        fmul.l  8(a0),fp0                       ; how near it is there
        fmul.l  8(a1),fp1
        fmul.l  8(a2),fp2
        fadd.x  fp1,fp0
        fadd.x  fp2,fp0
        fdiv.x  fp4,fp0
        fcmp.x  fp7,fp0
        fble    .next
        fmove.x fp0,fp7
        move.l  d7,ms_found
.next:  addq.l  #1,d7
        cmp.l   ms_nf,d7
        blo     .face
.done:  movem.l (sp)+,d1-d7/a0-a5
        move.l  ms_found,d0
        rts

; The face of corners A0, A1, A2 filled with ms_tile (hidden lines: only how near it is). FP0, FP1 the
; way from the first corner to the second, FP2, FP3 to the third, FP4 twice its area
ms_fill_face:
        ; how much nearer a pixel to the right is, and one down
        fmove.l 8(a1),fp5
        fsub.l  8(a0),fp5
        fmove.l 8(a2),fp6
        fsub.l  8(a0),fp6
        fmove.l #16,fp7
        fdiv.x  fp4,fp7
        fmul.x  fp5,fp3                         ; (Δ1 · y2 − Δ2 · y1) · 16 / area
        fmul.x  fp6,fp1
        fsub.x  fp1,fp3
        fmul.x  fp7,fp3
        fmul.x  fp6,fp0                         ; (Δ2 · x1 − Δ1 · x2) · 16 / area
        fmul.x  fp5,fp2
        fsub.x  fp2,fp0
        fmul.x  fp7,fp0
        fmove.l fp3,d5
        fmove.l fp0,d4
        move.l  d4,ms_down
        ; the first corner's pixel: its middle's, and from it the view's left at row 0 (what goes round
        ; past 32 bits comes back)
        move.l  (a0),d0
        moveq   #15,d1
        and.l   d0,d1
        neg.l   d1
        addq.l  #8,d1
        fmul.l  d1,fp3
        asr.l   #4,d0
        move.l  4(a0),d2
        moveq   #15,d1
        and.l   d2,d1
        neg.l   d1
        addq.l  #8,d1
        fmul.l  d1,fp0
        asr.l   #4,d2
        fadd.x  fp3,fp0
        fmul.d  ms_sixteenth,fp0
        fadd.l  8(a0),fp0
        fmove.l fp0,d3
        muls.l  d5,d0
        sub.l   d0,d3
        muls.l  d4,d2
        sub.l   d2,d3
        move.l  d3,ms_wrow
        ; its corners from the top
        move.l  4(a0),d0
        cmp.l   4(a1),d0
        ble.s   .s1
        exg     a0,a1
.s1:    move.l  4(a1),d0
        cmp.l   4(a2),d0
        ble.s   .s2
        exg     a1,a2
.s2:    move.l  4(a0),d0
        cmp.l   4(a1),d0
        ble.s   .s3
        exg     a0,a1
.s3:    move.l  4(a0),d0                        ; the rows whose middles are in it: D0 the first …
        addq.l  #7,d0
        asr.l   #4,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.l  4(a2),d2                        ; … D2 past the last …
        addq.l  #7,d2
        asr.l   #4,d2
        cmp.l   ms_vh,d2
        ble.s   .bottom
        move.l  ms_vh,d2
.bottom:
        cmp.l   d0,d2
        ble     .none
        move.l  4(a1),d1                        ; … D1 past the last above the middle corner
        addq.l  #7,d1
        asr.l   #4,d1
        cmp.l   d0,d1
        bge.s   .low
        move.l  d0,d1
.low:   cmp.l   d2,d1
        ble.s   .high
        move.l  d2,d1
.high:  move.l  d1,ms_split
        move.l  d2,ms_last
        ; its long side, from the top corner to the bottom one
        movem.l a1-a2,-(sp)
        move.l  a2,a1
        bsr     ms_side                         ; → D3, D4 where it is at row D0 and its step, FP2 its slope
        movem.l (sp)+,a1-a2
        move.l  d3,a5
        move.l  d4,ms_long
        move.l  4(a1),d3                        ; is it left of the middle corner?
        sub.l   4(a0),d3
        fmul.l  d3,fp2
        fadd.l  (a0),fp2
        fmove.l (a1),fp3
        sf      ms_swap
        fcmp.x  fp3,fp2
        fble    .long_left
        st      ms_swap
.long_left:
        ; the first row's places
        move.l  d0,d3
        muls.l  ms_down,d3
        add.l   d3,ms_wrow
        move.l  d0,d3
        and.l   #3,d3
        lsl.l   #2,d3
        move.l  d3,ms_tilerow
        move.l  d0,d3
        mulu.l  ms_zline,d3
        add.l   ms_z,d3
        move.l  d0,d4
        mulu.l  ms_line,d4
        add.l   ms_dst,d4
        ; above the middle corner, then below it
        move.l  ms_split,d7
        sub.l   d0,d7
        ble.s   .under
        movem.l d3-d4/a1-a2,-(sp)
        bsr     ms_side
        move.l  d3,a6
        move.l  d4,ms_short
        movem.l (sp),d3-d4/a1-a2
        move.l  d3,a2
        move.l  d4,a3
        bsr     ms_rows
        move.l  a2,(sp)
        move.l  a3,4(sp)
        movem.l (sp)+,d3-d4/a1-a2
.under: move.l  ms_split,d0
        move.l  ms_last,d7
        sub.l   d0,d7
        ble.s   .none
        movem.l d3-d4,-(sp)
        move.l  a1,a0
        move.l  a2,a1
        bsr     ms_side
        move.l  d3,a6
        move.l  d4,ms_short
        movem.l (sp)+,a2-a3
        bsr     ms_rows
.none:  rts

; Where the side from A0 down to A1 is at the middle of row D0 → D3 (16.16 pixels), D4 its step a row,
; FP2 its slope
ms_side:
        fmove.l (a1),fp0
        fsub.l  (a0),fp0
        fmove.l 4(a1),fp1
        fsub.l  4(a0),fp1
        fdiv.x  fp1,fp0
        fmove.x fp0,fp2
        move.l  d0,d3
        lsl.l   #4,d3
        addq.l  #8,d3
        sub.l   4(a0),d3
        fmove.x fp0,fp1
        fmul.l  d3,fp1
        fadd.l  (a0),fp1
        fmul.l  #4096,fp1
        fmove.l fp1,d3
        fmul.l  #65536,fp0
        fmove.l fp0,d4
        rts

; D7 rows from A2 (how near) and A3 (pixels), between A5 and A6, D5 nearer a pixel; all moved on
ms_rows:
        move.l  ms_tile,a4
        cmp.w   #MS_HIDDEN,ms_look
        beq     ms_rows_near
.row:   move.l  a5,d0
        move.l  a6,d1
        tst.b   ms_swap
        beq.s   .order
        exg     d0,d1
.order: add.l   #$7FFF,d0                       ; from the first pixel whose middle is in it …
        swap    d0
        ext.l   d0
        bpl.s   .left
        moveq   #0,d0
.left:  add.l   #$7FFF,d1                       ; … to the one whose is not
        swap    d1
        ext.l   d1
        cmp.l   ms_vw,d1
        ble.s   .right
        move.l  ms_vw,d1
.right: move.l  d1,d6
        sub.l   d0,d6
        ble     .next
        move.l  d5,d4                           ; how near the first is
        muls.l  d0,d4
        add.l   ms_wrow,d4
        lea     (a2,d0.l*4),a1
        lea     (a3,d0.l),a0
        move.l  ms_tilerow,d1                   ; the tile's row, from this pixel's column on: D0–D3
        move.l  (a4,d1.l),d3
        and.w   #3,d0
        lsl.w   #3,d0
        rol.l   d0,d3
        rol.l   #8,d3
        move.l  d3,d0
        rol.l   #8,d3
        move.l  d3,d1
        rol.l   #8,d3
        move.l  d3,d2
        rol.l   #8,d3
        move.w  d6,ms_rest
        lsr.w   #2,d6
        beq.s   .rest
        subq.w  #1,d6
.four:  cmp.l   (a1)+,d4
        ble.s   .n0
        move.l  d4,-4(a1)
        move.b  d0,(a0)
.n0:    add.l   d5,d4
        cmp.l   (a1)+,d4
        ble.s   .n1
        move.l  d4,-4(a1)
        move.b  d1,1(a0)
.n1:    add.l   d5,d4
        cmp.l   (a1)+,d4
        ble.s   .n2
        move.l  d4,-4(a1)
        move.b  d2,2(a0)
.n2:    add.l   d5,d4
        cmp.l   (a1)+,d4
        ble.s   .n3
        move.l  d4,-4(a1)
        move.b  d3,3(a0)
.n3:    add.l   d5,d4
        addq.l  #4,a0
        dbf     d6,.four
.rest:  move.w  ms_rest,d6
        and.w   #3,d6
        beq.s   .next
        cmp.l   (a1)+,d4
        ble.s   .r0
        move.l  d4,-4(a1)
        move.b  d0,(a0)
.r0:    add.l   d5,d4
        subq.w  #1,d6
        beq.s   .next
        cmp.l   (a1)+,d4
        ble.s   .r1
        move.l  d4,-4(a1)
        move.b  d1,1(a0)
.r1:    add.l   d5,d4
        subq.w  #1,d6
        beq.s   .next
        cmp.l   (a1)+,d4
        ble.s   .next
        move.l  d4,-4(a1)
        move.b  d2,2(a0)
.next:  add.l   ms_long,a5
        add.l   ms_short,a6
        move.l  ms_down,d0
        add.l   d0,ms_wrow
        add.l   ms_zline,a2
        add.l   ms_line,a3
        move.l  ms_tilerow,d0
        addq.l  #4,d0
        and.l   #12,d0
        move.l  d0,ms_tilerow
        subq.l  #1,d7
        bne     .row
        rts

; The same without its pixels: what is behind it is hidden, the ground still seen
ms_rows_near:
.row:   move.l  a5,d0
        move.l  a6,d1
        tst.b   ms_swap
        beq.s   .order
        exg     d0,d1
.order: add.l   #$7FFF,d0
        swap    d0
        ext.l   d0
        bpl.s   .left
        moveq   #0,d0
.left:  add.l   #$7FFF,d1
        swap    d1
        ext.l   d1
        cmp.l   ms_vw,d1
        ble.s   .right
        move.l  ms_vw,d1
.right: move.l  d1,d6
        sub.l   d0,d6
        ble.s   .next
        move.l  d5,d4
        muls.l  d0,d4
        add.l   ms_wrow,d4
        lea     (a2,d0.l*4),a1
        lea     (a3,d0.l),a0
        subq.w  #1,d6
.pixel: cmp.l   (a1)+,d4
        ble.s   .behind
        move.l  d4,-4(a1)
.behind:
        add.l   d5,d4
        dbf     d6,.pixel
.next:  add.l   ms_long,a5
        add.l   ms_short,a6
        move.l  ms_down,d0
        add.l   d0,ms_wrow
        add.l   ms_zline,a2
        add.l   ms_line,a3
        subq.l  #1,d7
        bne     .row
        rts

; ── Edges ────────────────────────────────────────────────────────────────────

; The line between the points A0 and A1 in colour D5, ms_lift nearer than they are (lines alone:
; that near)
ms_edge:
        movem.l d5-d7/a2-a6,-(sp)
        cmp.l   a0,a1                           ; (drawn the same way from either of its two faces)
        bhs.s   .same
        exg     a0,a1
.same:  lea     ms_p,a2                         ; both ends, x, y and how near
        move.l  (a0)+,(a2)+
        move.l  (a0)+,(a2)+
        move.l  (a0)+,(a2)+
        move.l  (a1)+,(a2)+
        move.l  (a1)+,(a2)+
        move.l  (a1)+,(a2)+
        lea     ms_p,a2
        moveq   #8,d0                           ; cut to the view, half a pixel in
        move.l  ms_vw,d1
        lsl.l   #4,d1
        sub.l   #9,d1
        moveq   #0,d2
        bsr     ms_cut
        bne     .done
        moveq   #8,d0
        move.l  ms_vh,d1
        lsl.l   #4,d1
        sub.l   #9,d1
        moveq   #4,d2
        bsr     ms_cut
        bne     .done
        ; along x or along y, whichever is longer, from the lesser end
        move.l  12(a2),d0
        sub.l   (a2),d0
        bpl.s   .dx
        neg.l   d0
.dx:    move.l  16(a2),d1
        sub.l   4(a2),d1
        bpl.s   .dy
        neg.l   d1
.dy:    move.l  #1,a3                           ; a step along: pixels …
        move.l  #4,a4                           ; … and longs
        move.l  ms_line,a5                      ; a step aside
        move.l  ms_zline,a6
        moveq   #0,d6                           ; (D6 the way along in a point, D7 aside)
        moveq   #4,d7
        cmp.l   d1,d0
        bge.s   .along
        exg     d6,d7
        exg     a3,a5
        exg     a4,a6
.along: move.l  (a2,d6.l),d0
        cmp.l   12(a2,d6.l),d0
        ble.s   .forward
        movem.l (a2),d0-d2                      ; the ends changed over
        move.l  12(a2),(a2)
        move.l  16(a2),4(a2)
        move.l  20(a2),8(a2)
        movem.l d0-d2,12(a2)
.forward:
        move.l  12(a2,d6.l),d0
        asr.l   #4,d0
        move.l  (a2,d6.l),d1
        asr.l   #4,d1
        sub.l   d1,d0                           ; D0 the pixels after the first
        move.l  d0,ms_count
        fmove.l 12(a2,d6.l),fp0
        fsub.l  (a2,d6.l),fp0
        fmove.l #1,fp1
        fcmp.x  fp1,fp0
        fbge    .long
        fmove.x fp1,fp0                         ; (a dot)
.long:  fdiv.x  fp0,fp1
        fmove.l 12(a2,d7.l),fp2                 ; FP2 aside for each along, FP3 nearer
        fsub.l  (a2,d7.l),fp2
        fmul.x  fp1,fp2
        fmove.l 20(a2),fp3
        fsub.l  8(a2),fp3
        fmul.x  fp1,fp3
        lsl.l   #4,d1                           ; from its end to the first pixel's middle
        addq.l  #8,d1
        sub.l   (a2,d6.l),d1
        fmove.x fp2,fp4
        fmul.l  d1,fp4
        fadd.l  (a2,d7.l),fp4
        fmul.l  #4096,fp4
        fmove.l fp4,d2                          ; D2 where it is aside, 16.16
        fmove.x fp3,fp4
        fmul.l  d1,fp4
        fadd.l  8(a2),fp4
        fmove.l fp4,d4                          ; D4 how near
        fmul.l  #16,fp3
        fmove.l fp3,d1                          ; D1 its step
        add.l   ms_lift,d4
        bvc.s   .lifted
        move.l  #$7FFFFFFF,d4
.lifted:
        cmp.w   #MS_WIRE,ms_look
        bne.s   .depth
        move.l  ms_lift,d4
        moveq   #0,d1
.depth: ; the first pixel's places
        move.l  (a2,d6.l),d0
        asr.l   #4,d0
        move.l  d2,d3
        swap    d3
        ext.l   d3
        tst.l   d6
        beq.s   .across
        exg     d0,d3
.across:                                        ; D0 its x, D3 its y
        move.l  d3,d6
        mulu.l  ms_line,d6
        add.l   d0,d6
        add.l   ms_dst,d6
        move.l  d6,a0
        mulu.l  ms_zline,d3
        add.l   ms_z,d3
        move.l  d3,a1
        lea     (a1,d0.l*4),a1
        fmul.l  #65536,fp2                      ; aside in 1/65536, and which way
        fmove.l fp2,d3
        tst.l   d3                              ; (the FPU leaves these flags alone)
        bpl.s   .aside
        neg.l   d3
        not.w   d2
        move.l  a5,d0
        neg.l   d0
        move.l  d0,a5
        move.l  a6,d0
        neg.l   d0
        move.l  d0,a6
.aside: cmp.l   #65535,d3
        ble.s   .slope
        move.l  #65535,d3
.slope: move.l  ms_count,d0
.pixel: cmp.l   (a1),d4
        blt.s   .hidden
        move.l  d4,(a1)
        move.b  d5,(a0)
.hidden:
        add.l   d1,d4
        add.l   a3,a0
        add.l   a4,a1
        add.w   d3,d2
        bcc.s   .straight
        add.l   a5,a0
        add.l   a6,a1
.straight:
        dbf     d0,.pixel
.done:  movem.l (sp)+,d5-d7/a2-a6
        rts

; The line at A2 cut to D0 … D1 along x (D2 = 0) or y (4) → Z set, or clear: none of it is there
ms_cut: move.l  (a2,d2.l),d3
        move.l  12(a2,d2.l),d4
        cmp.l   d0,d3                           ; before the least
        bge.s   .a
        cmp.l   d0,d4
        blt.s   .none
        move.l  d0,d3
        lea     (a2),a0
        bsr.s   .meet
        bra.s   .c
.a:     cmp.l   d0,d4
        bge.s   .c
        move.l  d0,d3
        lea     12(a2),a0
        bsr.s   .meet
.c:     move.l  (a2,d2.l),d3                    ; past the most
        move.l  12(a2,d2.l),d4
        cmp.l   d1,d3
        ble.s   .e
        cmp.l   d1,d4
        bgt.s   .none
        move.l  d1,d3
        lea     (a2),a0
        bsr.s   .meet
        bra.s   .in
.e:     cmp.l   d1,d4
        ble.s   .in
        move.l  d1,d3
        lea     12(a2),a0
        bsr.s   .meet
.in:    cmp.w   d0,d0
        rts
.none:  move.w  #0,ccr
        rts
; the end A0 moved along the line to where x (or y) is D3
.meet:  fmove.l d3,fp0
        fsub.l  (a2,d2.l),fp0
        fmove.l 12(a2,d2.l),fp1
        fsub.l  (a2,d2.l),fp1
        fdiv.x  fp1,fp0
        moveq   #4,d4
        sub.l   d2,d4                           ; (the other of the two)
        fmove.l 12(a2,d4.l),fp1
        fsub.l  (a2,d4.l),fp1
        fmul.x  fp0,fp1
        fadd.l  (a2,d4.l),fp1
        fmove.l 20(a2),fp2
        fsub.l  8(a2),fp2
        fmul.x  fp0,fp2
        fadd.l  8(a2),fp2
        move.l  d3,(a0,d2.l)
        fmove.l fp1,(a0,d4.l)
        fmove.l fp2,8(a0)
        rts

        data

ms_degree:      dc.d    0.0017453292519943296
ms_fit:         dc.d    0.031                   ; 0.5 · 16 / 256
ms_eye:         dc.d    3.4
ms_lens:        dc.d    3.2496153618543843
ms_most:        dc.d    2130000000.0
ms_half_of:     dc.d    0.5
ms_sixteenth:   dc.d    0.0625
ms_lamp:        dc.d    -7200.0,8900.0,-11700.0 ; to the left, up, towards the viewer: 16384 long
                dc.d    0.0,0.0,0.0
                dc.d    0.0,0.0,0.0
ms_gain:        dc.w    24,0,0
ms_base:        dc.w    7
ms_nlamp:       dc.w    1
ms_fixed:       dc.w    0
; Each light: how much of the colour (of 256), and how much white on it
ms_gains:
        dc.w    18,0,26,0,34,0,42,0,50,0,58,0,66,0,74,0
        dc.w    84,0,94,0,104,0,114,0,124,0,134,0,144,0,154,0
        dc.w    163,0,172,0,181,0,190,0,199,0,208,0,216,0,224,0
        dc.w    232,0,240,0,248,0,256,0,256,16,256,34,256,54,256,76
ms_bayer:                                       ; which pixels of a tile take the next step first
        dc.b    8,136,40,168,200,72,232,104,56,184,24,152,248,120,216,88
        even

        bss
        even
ms_mem:         ds.l    1                       ; the object's memory, 0 none
ms_nv:          ds.l    1                       ; its points and faces …
ms_nf:          ds.l    1
ms_nobj:        ds.l    1                       ; … objects and colours
ms_ncol:        ds.l    1
ms_verts:       ds.l    1
ms_faces:       ds.l    1
ms_norms:       ds.l    1
ms_points:      ds.l    1
ms_tiles:       ds.l    1
ms_inks:        ds.l    1
ms_file:        ds.l    1                       ; (while it is read)
ms_end:         ds.l    1
ms_first:       ds.l    1
ms_nobj1:       ds.l    1
ms_ncol1:       ds.l    1
ms_kind:        ds.w    1
ms_r:           ds.w    1
ms_g:           ds.w    1
ms_b:           ds.w    1
ms_low:         ds.w    6
ms_mid:         ds.l    3
ms_radius:      ds.l    2
ms_seen:        ds.l    2
ms_under:       ds.l    1
ms_unmarked:    ds.w    1
ms_found:       ds.l    1
ms_pickx:       ds.l    1
ms_picky:       ds.l    1
ms_yaw:         ds.w    1                       ; how it is seen: turned round, and from above, in tenths of
ms_pitch:       ds.w    1                       ;   a degree
ms_zoom:        ds.l    1                       ; 256: all of it
ms_panx:        ds.l    1                       ; moved so many pixels
ms_pany:        ds.l    1
ms_look:        ds.w    1                       ; MS_…
ms_flat:        ds.w    1                       ; ≠ 0: no perspective
ms_whole:       ds.w    1
ms_vw:          ds.l    1
ms_vh:          ds.l    1
ms_z:           ds.l    1
ms_zline:       ds.l    1
ms_ground:      ds.l    1
ms_dst:         ds.l    1
ms_line:        ds.l    1
ms_x0:          ds.l    1                       ; where it is in the view (in this order)
ms_y0:          ds.l    1
ms_x1:          ds.l    1
ms_y1:          ds.l    1
ms_was:         ds.l    4                       ; … and was
ms_m:           ds.l    18
ms_off:         ds.l    6
ms_scale:       ds.l    2
ms_near:        ds.l    2
ms_cx:          ds.l    1
ms_cy:          ds.l    1
ms_light:       ds.w    4*MS_LAMPS              ; each lamp as the object sees it (x, y, z), its gain
ms_face:        ds.l    1
ms_norm:        ds.l    1
ms_left:        ds.l    1
ms_corners:     ds.l    3
ms_tile:        ds.l    1
ms_down:        ds.l    1
ms_wrow:        ds.l    1
ms_split:       ds.l    1
ms_last:        ds.l    1
ms_long:        ds.l    1
ms_short:       ds.l    1
ms_tilerow:     ds.l    1
ms_rest:        ds.w    1
ms_swap:        ds.b    1
                even
ms_lift:        ds.l    1
ms_count:       ds.l    1
ms_p:           ds.l    6
ms_row:         ds.b    16
ms_objs:        ds.b    MS_MAXOBJ*MO_SIZE
