; solid_edit.i — what is done with Solid's objects: chosen, moved, sized and turned with the mouse or by numbers,
; coloured, doubled, mirrored, put together.
;
; A move, a new size or a turn is one thing: nine numbers (lt_m, a row for each of x, y, z) about a middle (lt_c),
; and a way moved (lt_t). While the mouse is held only mesh.s's points are changed (live_show), then the bytes
; in hand (live_keep).

HANDLE_R        equ     5                       ; so near one is on it
TURN_UP         equ     16                      ; the round one is so far above
ASK_TYPED       equ     1                       ; asking
ASK_LETTERS     equ     2
ASK_NAME        equ     3
ASK_ROW         equ     4
ASK_ROUND       equ     5
ASK_DEPTH       equ     6
ASK_PULL        equ     7
ASK_MAX         equ     60
WORLD           equ     32000                   ; no point further out than this

; ── Chosen ───────────────────────────────────────────────────────────────────

; How many objects are chosen → D0, and Z set if none
how_many:
        movem.l d7/a2,-(sp)
        moveq   #0,d0
        tst.l   doc
        beq.s   .done
        bsr     first_object
        bra.s   .next
.each:  add.l   OB_CHOSEN(a2),d0
        bsr     im_skip
.next:  dbf     d7,.each
.done:  movem.l (sp)+,d7/a2
        tst.l   d0
        rts

; All of them chosen (D0 = 1) or none (0)
choose_all:
        tst.w   part
        beq.s   .objects
        jmp     part_all
.objects:
        movem.l d7/a2,-(sp)
        bsr     first_object
        bra.s   .next
.each:  move.l  d0,OB_CHOSEN(a2)
        bsr     im_skip
.next:  dbf     d7,.each
        movem.l (sp)+,d7/a2
        bra     mark_chosen

; Object number D0 → A2
object_at:
        movem.l d0/d7,-(sp)
        bsr     first_object
        bra.s   .next
.skip:  bsr     im_skip
.next:  dbf     d0,.skip
        movem.l (sp)+,d0/d7
        rts

; The object of the face D0 → D0
object_of:
        movem.l d1-d2/a0,-(sp)
        lea     ms_objs,a0
        moveq   #0,d1
.each:  move.l  MO_F(a0),d2
        add.l   MO_NF(a0),d2
        cmp.l   d2,d0
        blo.s   .found
        lea     MO_SIZE(a0),a0
        addq.l  #1,d1
        cmp.l   ms_nobj,d1
        blo.s   .each
        moveq   #0,d1
.found: move.l  d1,d0
        movem.l (sp)+,d1-d2/a0
        rts

; How far the chosen ones reach, as they are shown: bx_lo, bx_hi (x, y, z) → D0 how many, Z set if none
chosen_box:
        tst.w   part
        beq.s   .objects
        jmp     part_box
.objects:
        movem.l d1-d7/a0-a4,-(sp)
        moveq   #0,d4
        lea     bx_lo,a4
        move.l  #$7FFFFFFF,d0
        move.l  d0,(a4)
        move.l  d0,4(a4)
        move.l  d0,8(a4)
        not.l   d0
        move.l  d0,12(a4)
        move.l  d0,16(a4)
        move.l  d0,20(a4)
        tst.l   ms_mem
        beq     .done
        tst.w   making
        bne     .done
        bsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        tst.l   OB_CHOSEN(a2)
        beq.s   .on
        move.l  MO_NV(a3),d5
        beq.s   .on
        addq.l  #1,d4
        move.l  MO_V(a3),d0
        mulu.l  #6,d0
        move.l  ms_verts,a0
        add.l   d0,a0
.point: moveq   #0,d6
.axis:  move.w  (a0)+,d0
        ext.l   d0
        cmp.l   (a4,d6.l),d0
        bge.s   .low
        move.l  d0,(a4,d6.l)
.low:   cmp.l   12(a4,d6.l),d0
        ble.s   .high
        move.l  d0,12(a4,d6.l)
.high:  addq.l  #4,d6
        cmp.w   #12,d6
        bne.s   .axis
        subq.l  #1,d5
        bne.s   .point
.on:    lea     MO_SIZE(a3),a3
        bsr     im_skip
.next:  dbf     d7,.object
.done:  move.l  d4,d0
        movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; The object seen at D1, D2 of pane D7 → D0 its number, −1 none; one seen from its edge, or a thin one: in
; its box there, the smallest
pick:   movem.l d1-d6/a0-a4,-(sp)
        tst.l   ms_mem
        beq     .none
        bsr     pane_set
        bsr     ms_pick_at
        bsr     pane_unset
        tst.l   d0
        bmi.s   .box
        bsr     object_of
        bra     .done
.box:   cmp.w   #P_CAMERA,d7
        beq     .none
        moveq   #-1,d6                          ; D6 the best, D5 how large it is
        move.l  #$7FFFFFFF,d5
        lea     ms_objs,a3
        moveq   #0,d4
.object:
        move.l  MO_NV(a3),d3
        beq     .on
        move.l  MO_V(a3),d0
        lsl.l   #4,d0
        move.l  ms_points,a0
        add.l   d0,a0
        move.l  (a0),a1                         ; its least and most, in sixteenths
        move.l  a1,a2
        move.l  4(a0),d1
        move.l  d1,d2
.point: move.l  (a0)+,d0
        cmp.l   a1,d0
        bge.s   .left
        move.l  d0,a1
.left:  cmp.l   a2,d0
        ble.s   .right
        move.l  d0,a2
.right: move.l  (a0)+,d0
        cmp.l   d1,d0
        bge.s   .top
        move.l  d0,d1
.top:   cmp.l   d2,d0
        ble.s   .bottom
        move.l  d0,d2
.bottom:
        addq.l  #8,a0
        subq.l  #1,d3
        bne.s   .point
        move.l  (sp),d0                         ; (the place, saved first: D1)
        lsl.l   #4,d0
        addq.l  #8,d0
        move.l  d0,d3
        add.l   #48,d3
        cmp.l   a1,d3
        blt.s   .on
        sub.l   #96,d3
        cmp.l   a2,d3
        bgt.s   .on
        move.l  4(sp),d0
        lsl.l   #4,d0
        addq.l  #8,d0
        move.l  d0,d3
        add.l   #48,d3
        cmp.l   d1,d3
        blt.s   .on
        sub.l   #96,d3
        cmp.l   d2,d3
        bgt.s   .on
        move.l  a2,d0
        sub.l   a1,d0
        add.l   d2,d0
        sub.l   d1,d0
        cmp.l   d5,d0
        bge.s   .on
        move.l  d0,d5
        move.l  d4,d6
.on:    lea     MO_SIZE(a3),a3
        addq.l  #1,d4
        cmp.l   ms_nobj,d4
        blo     .object
        move.l  d6,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d6/a0-a4
        rts

; Object D0 (−1 none) pressed: it alone chosen, or with D3 (Shift) it too, or it no longer
press_object:
        movem.l d0-d1/a2,-(sp)
        move.l  d0,d1
        btst    #0,d3
        bne.s   .too
        moveq   #0,d0
        bsr     choose_all
        move.l  d1,d0
        bmi.s   .done
        bsr     object_at
        move.l  #1,OB_CHOSEN(a2)
        bra.s   .mark
.too:   tst.l   d0
        bmi.s   .done
        bsr     object_at
        eor.l   #1,OB_CHOSEN(a2)
.mark:  bsr     mark_chosen
.done:  movem.l (sp)+,d0-d1/a2
        rts

; Those wholly in the box from press_x, press_y to at_x, at_y of the pane cur_pane chosen too
choose_in_box:
        movem.l d0-d7/a0-a3,-(sp)
        tst.l   ms_mem
        beq     .done
        move.w  cur_pane,d7
        bsr     pane_set
        bsr     ms_turn
        bsr     ms_place
        bsr     pane_unset
        bsr     drawn_box                       ; → D1, D2, D3, D4 its left, top, right, bottom
        lsl.l   #4,d1
        lsl.l   #4,d2
        lsl.l   #4,d3
        lsl.l   #4,d4
        tst.w   part
        beq.s   .whole
        jsr     part_in_box
        bra     .done
.whole: bsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        move.l  MO_NV(a3),d5
        beq.s   .out
        move.l  MO_V(a3),d0
        lsl.l   #4,d0
        move.l  ms_points,a0
        add.l   d0,a0
.point: move.l  (a0)+,d0
        cmp.l   d1,d0
        blt.s   .out
        cmp.l   d3,d0
        bgt.s   .out
        move.l  (a0)+,d0
        cmp.l   d2,d0
        blt.s   .out
        cmp.l   d4,d0
        bgt.s   .out
        addq.l  #8,a0
        subq.l  #1,d5
        bne.s   .point
        move.l  #1,OB_CHOSEN(a2)
.out:   lea     MO_SIZE(a3),a3
        bsr     im_skip
.next:  dbf     d7,.object
        bsr     mark_chosen
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The box being drawn, in its pane: D1, D2 its top left, D3, D4 its bottom right
drawn_box:
        move.l  press_x,d1
        move.l  press_y,d2
        move.l  at_x,d3
        move.l  at_y,d4
        cmp.l   d1,d3
        bge.s   .across
        exg     d1,d3
.across:
        cmp.l   d2,d4
        bge.s   .down
        exg     d2,d4
.down:  rts

; ── Moved, sized, turned ─────────────────────────────────────────────────────

; Nothing done yet, about the middle of the box there is
lt_none:
        movem.l d0-d1/a0-a1,-(sp)
        lea     lt_m,a0
        moveq   #17,d0
.zero:  clr.l   (a0)+
        dbf     d0,.zero
        lea     lt_m,a0
        fmove.l #1,fp0
        fmove.d fp0,(a0)
        fmove.d fp0,32(a0)
        fmove.d fp0,64(a0)
        lea     sb_lo,a0
        lea     lt_c,a1
        moveq   #2,d1
.middle:
        fmove.l (a0),fp0
        fadd.l  12(a0),fp0
        fmul.d  half,fp0
        fmove.d fp0,(a1)+
        addq.l  #4,a0
        dbf     d1,.middle
        clr.l   lt_t
        clr.l   lt_t+4
        clr.l   lt_t+8
        clr.w   lt_flip
        movem.l (sp)+,d0-d1/a0-a1
        rts

; Begun with those chosen: their box as it is → Z set if there are none
lt_begin:
        bsr     chosen_box
        beq.s   .none
        movem.l d0/a0-a1,-(sp)
        lea     bx_lo,a0
        lea     sb_lo,a1
        moveq   #5,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        bsr     lt_none
        movem.l (sp)+,d0/a0-a1
        tst.l   d0
.none:  rts

; What is added after the nine: the middle, the way moved, less the middle turned → lt_o
lt_ready:
        movem.l d0/a0-a3,-(sp)
        lea     lt_m,a0
        lea     lt_c,a1
        lea     lt_t,a2
        lea     lt_o,a3
        moveq   #2,d0
.row:   fmove.d (a0)+,fp0
        fmul.d  lt_c,fp0
        fmove.d (a0)+,fp1
        fmul.d  lt_c+8,fp1
        fadd.x  fp1,fp0
        fmove.d (a0)+,fp1
        fmul.d  lt_c+16,fp1
        fadd.x  fp1,fp0
        fneg.x  fp0,fp0
        fadd.d  (a1)+,fp0
        fadd.l  (a2)+,fp0
        fmove.d fp0,(a3)+
        dbf     d0,.row
        movem.l (sp)+,d0/a0-a3
        rts

; D0 points from A0 to A1 (they may be the same)
lt_points:
        movem.l d0-d1/a0-a3,-(sp)
        tst.l   d0
        beq.s   .done
.point: fmove.w (a0)+,fp0
        fmove.w (a0)+,fp1
        fmove.w (a0)+,fp2
        lea     lt_m,a2
        lea     lt_o,a3
        moveq   #2,d1
.row:   fmove.d (a2)+,fp3
        fmul.x  fp0,fp3
        fmove.d (a2)+,fp4
        fmul.x  fp1,fp4
        fadd.x  fp4,fp3
        fmove.d (a2)+,fp4
        fmul.x  fp2,fp4
        fadd.x  fp4,fp3
        fadd.d  (a3)+,fp3
        fmove.w fp3,(a1)+
        dbf     d1,.row
        subq.l  #1,d0
        bne.s   .point
.done:  movem.l (sp)+,d0-d1/a0-a3
        rts

; Does the box sb stay in the world? → Z set if it does
lt_fits:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     lt_ready
        moveq   #7,d7                           ; each of its corners
.corner:
        lea     sb_lo,a0
        moveq   #0,d0
        btst    #0,d7
        beq.s   .x0
        moveq   #12,d0
.x0:    fmove.l (a0,d0.w),fp0
        moveq   #4,d0
        btst    #1,d7
        beq.s   .y0
        moveq   #16,d0
.y0:    fmove.l (a0,d0.w),fp1
        moveq   #8,d0
        btst    #2,d7
        beq.s   .z0
        moveq   #20,d0
.z0:    fmove.l (a0,d0.w),fp2
        lea     lt_m,a2
        lea     lt_o,a3
        moveq   #2,d1
.row:   fmove.d (a2)+,fp3
        fmul.x  fp0,fp3
        fmove.d (a2)+,fp4
        fmul.x  fp1,fp4
        fadd.x  fp4,fp3
        fmove.d (a2)+,fp4
        fmul.x  fp2,fp4
        fadd.x  fp4,fp3
        fadd.d  (a3)+,fp3
        fmove.l fp3,d0
        tst.l   d0
        bpl.s   .far
        neg.l   d0
.far:   cmp.l   #WORLD,d0
        bhi.s   .out
        dbf     d1,.row
        dbf     d7,.corner
        movem.l (sp)+,d0-d7/a0-a3
        cmp.w   d0,d0
        rts
.out:   movem.l (sp)+,d0-d7/a0-a3
        move.w  #0,ccr
        rts

; Those chosen shown as lt_… says, the bytes in hand as they were. Out of the world: as they are shown
live_show:
        bsr     lt_fits
        bne.s   .out
        movem.l d0/d7/a0-a3,-(sp)
        tst.w   part
        beq.s   .objects
        jsr     part_live
        bsr     ms_normals
        bra.s   .ways
.objects:
        bsr     first_object
        lea     ms_objs,a3
        bra.s   .next
.object:
        tst.l   OB_CHOSEN(a2)
        beq.s   .on
        move.l  MO_V(a3),d0
        mulu.l  #6,d0
        move.l  ms_verts,a1
        add.l   d0,a1
        lea     OB_HEAD(a2),a0
        move.l  MO_NV(a3),d0
        bsr     lt_points
.on:    lea     MO_SIZE(a3),a3
        bsr     im_skip
.next:  dbf     d7,.object
        cmp.w   #D_MOVE,doing                   ; (only moved: they look the same ways)
        beq.s   .ways
        bsr     ms_normals
.ways:  bsr     changed_points
        move.w  #1,live
        movem.l (sp)+,d0/d7/a0-a3
.out:   rts

; The object A3 (a copy, im_copy's) as lt_… says; mirrored, its faces are turned about
lt_object:
        movem.l d0-d3/a0-a1,-(sp)
        lea     OB_HEAD(a3),a0
        move.l  a0,a1
        moveq   #0,d0
        move.w  OB_NV(a3),d0
        bsr     lt_points
        tst.w   lt_flip
        beq.s   .done
        mulu.l  #6,d0
        add.l   d0,a0
        moveq   #0,d0
        move.w  OB_NF(a3),d0
        bsr     flip_faces
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; D0 faces from A0 turned about: their second and third corners changed over, and the edges with them
flip_faces:
        movem.l d0-d2/a0,-(sp)
        bra.s   .next
.face:  move.w  2(a0),d1
        move.w  4(a0),2(a0)
        move.w  d1,4(a0)
        move.b  6(a0),d1
        move.b  d1,d2
        and.b   #2,d2
        btst    #2,d1
        beq.s   .first
        or.b    #1,d2
.first: btst    #0,d1
        beq.s   .third
        or.b    #4,d2
.third: move.b  d2,6(a0)
        addq.l  #8,a0
.next:  subq.l  #1,d0
        bpl.s   .face
        movem.l (sp)+,d0-d2/a0
        rts

; What lt_… says done with those chosen, for good → Z set if it was
live_keep:
        movem.l d1-d3/d7/a1-a3,-(sp)
        clr.w   live
        bsr     lt_fits
        bne.s   .far
        moveq   #0,d1
        moveq   #-1,d2
        bsr     im_begin
        bne.s   .out
        bra.s   .next
.object:
        bsr     im_copy
        beq.s   .not
        tst.w   part
        bne.s   .part
        bsr     lt_object
        bra.s   .next
.not:   tst.w   part
        beq.s   .next
.part:  jsr     part_object
.next:  dbf     d7,.object
        bsr     im_end
.out:   movem.l (sp)+,d1-d3/d7/a1-a3
        rts
.far:   move.l  #txt_far,msg
        bsr     beep
        movem.l (sp)+,d1-d3/d7/a1-a3
        move.w  #0,ccr
        rts

; Turned by FP0 (radians) in the plane of the axes ax_u and ax_v: → lt_m, the rest of it as it is
lt_turned:
        movem.l d0-d2/a0-a1,-(sp)
        fsin.x  fp0,fp1
        fcos.x  fp0,fp0
        lea     lt_m,a0
        move.l  ax_u,d0
        move.l  ax_v,d1
        move.l  d0,d2
        mulu.w  #24,d2
        lea     (a0,d2.l),a1                    ; across: cos, −sin
        fmove.d fp0,(a1,d0.l*8)
        fneg.x  fp1,fp2
        fmove.d fp2,(a1,d1.l*8)
        move.l  d1,d2
        mulu.w  #24,d2
        lea     (a0,d2.l),a1                    ; up: sin, cos
        fmove.d fp1,(a1,d0.l*8)
        fmove.d fp0,(a1,d1.l*8)
        movem.l (sp)+,d0-d2/a0-a1
        rts

; D0 (hundredths of a degree) → FP0 radians
radians:
        fmove.l d0,fp0
        fmul.d  c_radian,fp0
        rts

; ── With the mouse ───────────────────────────────────────────────────────────

; The box of those chosen in the pane there is: hb_l, hb_t, hb_r, hb_b → Z set if there is none
handle_box:
        bsr     chosen_box
        beq.s   .none
        movem.l d0/a0,-(sp)
        lea     bx_lo,a0
        move.l  ax_u,d0
        move.l  (a0,d0.l*4),d0
        bsr     u_px
        subq.l  #2,d0
        move.l  d0,hb_l
        move.l  ax_u,d0
        move.l  12(a0,d0.l*4),d0
        bsr     u_px
        addq.l  #1,d0
        move.l  d0,hb_r
        move.l  ax_v,d0
        move.l  (a0,d0.l*4),d0
        bsr     v_px
        addq.l  #1,d0
        move.l  d0,hb_b
        move.l  ax_v,d0
        move.l  12(a0,d0.l*4),d0
        bsr     v_px
        subq.l  #2,d0
        move.l  d0,hb_t
        movem.l (sp)+,d0/a0
        tst.l   d0
.none:  rts

; Handle D0 (1–8 round the box, 9 the round one above it) → D1, D2 its middle; Z set: it is not there (the
; box is too small for those in the middle of its sides)
handle_place:
        tst.w   part
        beq.s   .objects
        jsr     part_handle                     ; (a corner has none)
        bne.s   .objects
        rts
.objects:
        movem.l d0/d3-d4/a0,-(sp)
        cmp.w   #9,d0
        beq.s   .turn
        lea     handle_ways,a0
        move.b  -2(a0,d0.w*2),d3
        move.b  -1(a0,d0.w*2),d4
        move.l  hb_l,d1
        tst.b   d3
        bmi.s   .across
        move.l  hb_r,d1
        tst.b   d3
        bne.s   .across
        sub.l   hb_l,d1
        cmp.l   #26,d1
        blt.s   .none
        lsr.l   #1,d1
        add.l   hb_l,d1
.across:
        move.l  hb_b,d2
        tst.b   d4
        bmi.s   .there
        move.l  hb_t,d2
        tst.b   d4
        bne.s   .there
        move.l  hb_b,d2
        sub.l   hb_t,d2
        cmp.l   #26,d2
        blt.s   .none
        lsr.l   #1,d2
        add.l   hb_t,d2
.there: moveq   #1,d3
        movem.l (sp)+,d0/d3-d4/a0
        rts
.turn:  move.l  hb_l,d1
        add.l   hb_r,d1
        asr.l   #1,d1
        move.l  hb_t,d2
        sub.l   #TURN_UP,d2
        cmp.l   #4,d2                           ; (above the pane: under the box)
        bge.s   .there
        move.l  hb_b,d2
        add.l   #TURN_UP,d2
        bra.s   .there
.none:  moveq   #0,d3
        movem.l (sp)+,d0/d3-d4/a0
        rts

; The handle at D1, D2 → D0, 0 none
handle_at:
        movem.l d1-d6,-(sp)
        move.l  d1,d5
        move.l  d2,d6
        bsr     handle_box
        beq.s   .none
        moveq   #9,d0
.each:  bsr     handle_place
        beq.s   .next
        sub.l   d5,d1
        bpl.s   .across
        neg.l   d1
.across:
        cmp.l   #HANDLE_R,d1
        bgt.s   .next
        sub.l   d6,d2
        bpl.s   .down
        neg.l   d2
.down:  cmp.l   #HANDLE_R,d2
        ble.s   .found
.next:  subq.w  #1,d0
        bne.s   .each
.none:  moveq   #0,d0
.found: movem.l (sp)+,d1-d6
        rts

; D0 on the grid, if there is one
snap:   tst.l   grid
        beq.s   .done
        movem.l d1-d2,-(sp)
        move.l  grid,d1
        move.l  d1,d2
        lsr.l   #1,d2
        add.l   d2,d0
        tst.l   d0
        bpl.s   .up
        sub.l   d1,d0                           ; (down, not towards nothing)
        addq.l  #1,d0
.up:    divs.l  d1,d0
        muls.l  d1,d0
        movem.l (sp)+,d1-d2
.done:  rts

; The mouse at at_x, at_y, from press_x, press_y, those chosen being moved (doing = D_MOVE)
do_move:
        bsr     lt_none
        move.l  at_x,d0
        sub.l   press_x,d0
        move.l  at_y,d1
        sub.l   press_y,d1
        neg.l   d1
        move.l  d0,d2                           ; Shift: along one of them only
        bpl.s   .dx
        neg.l   d2
.dx:    move.l  d1,d3
        bpl.s   .dy
        neg.l   d3
.dy:    move.w  INP+INP_MODS,d4
        btst    #0,d4
        beq.s   .free
        cmp.l   d3,d2
        blt.s   .upright
        moveq   #0,d1
        bra.s   .free
.upright:
        moveq   #0,d0
.free:  fmove.l d0,fp0
        fdiv.d  f_scale,fp0
        fmove.l fp0,d0
        bsr     snap
        lea     lt_t,a0
        move.l  ax_u,d2
        move.l  d0,(a0,d2.l*4)
        fmove.l d1,fp0
        fdiv.d  f_scale,fp0
        fmove.l fp0,d0
        bsr     snap
        move.l  ax_v,d2
        move.l  d0,(a0,d2.l*4)
        bra     live_show

; … being sized by the handle grabbed (D_SIZE): the side across from it stays; a corner keeps the form, with
; Shift each way by itself
do_size:
        bsr     lt_none
        move.w  grabbed,d0
        lea     handle_ways,a0
        move.b  -2(a0,d0.w*2),d5                ; D5, D6 which way it is: −1, 0, 1
        move.b  -1(a0,d0.w*2),d6
        move.l  at_x,d0
        bsr     px_u
        bsr     snap
        move.l  ax_u,d1
        move.b  d5,d2
        bsr     .factor                         ; → FP0
        fmove.x fp0,fp1
        move.l  at_y,d0
        bsr     px_v
        bsr     snap
        move.l  ax_v,d1
        move.b  d6,d2
        bsr     .factor
        tst.b   d5
        beq.s   .each
        tst.b   d6
        beq.s   .each
        move.w  INP+INP_MODS,d0
        btst    #0,d0
        bne.s   .each
        fcmp.x  fp0,fp1                         ; a corner: the larger of the two, for all three
        fbge    .larger
        fmove.x fp0,fp1
.larger:
        fmove.x fp1,fp0
        fmove.d fp0,lt_m
        fmove.d fp0,lt_m+32
        fmove.d fp0,lt_m+64
        bra     live_show
.each:  lea     lt_m,a0
        move.l  ax_u,d1
        lsl.l   #5,d1
        fmove.d fp1,(a0,d1.l)
        move.l  ax_v,d1
        lsl.l   #5,d1
        fmove.d fp0,(a0,d1.l)
        bra     live_show
; The side D2 of axis D1 now at D0 → FP0 how many times its size it is, and the side across the middle
.factor:
        movem.l d0-d4/a0-a1,-(sp)
        fmove.l #1,fp0
        lea     sb_lo,a0
        lea     lt_c,a1
        move.l  (a0,d1.l*4),d3                  ; D3 the side that stays, D4 the one that goes
        move.l  12(a0,d1.l*4),d4
        tst.b   d2
        beq.s   .same
        bpl.s   .most
        exg     d3,d4
.most:  fmove.l d3,fp2
        fmove.d fp2,(a1,d1.l*8)
        sub.l   d3,d4
        beq.s   .same                           ; (flat that way)
        sub.l   d3,d0
        fmove.l d0,fp0
        fdiv.l  d4,fp0
        tst.l   d4
        bpl.s   .size
        neg.l   d4
.size:  fmove.l #10,fp2                         ; (never less than a tenth across)
        fdiv.l  d4,fp2
        fcmp.x  fp2,fp0
        fbge    .same
        fmove.x fp2,fp0
.same:  movem.l (sp)+,d0-d4/a0-a1
        rts

; … being turned by the round handle (D_SPIN): whole degrees, and quarters hold it; with Shift every fifteenth
do_turn:
        bsr     lt_none
        lea     lt_c,a0
        move.l  at_x,d0
        bsr     px_u
        fmove.l d0,fp1
        move.l  ax_u,d1
        fsub.d  (a0,d1.l*8),fp1                 ; FP1 how far aside the pointer is, FP2 how far up
        move.l  at_y,d0
        bsr     px_v
        fmove.l d0,fp2
        move.l  ax_v,d1
        fsub.d  (a0,d1.l*8),fp2
        fneg.x  fp1,fp1
        tst.w   turn_under                      ; (the handle under the box)
        beq.s   .above
        fneg.x  fp1,fp1
        fneg.x  fp2,fp2
.above: bsr     angle                           ; → D0 whole degrees against the clock from straight up
        move.w  INP+INP_MODS,d2
        moveq   #15,d1
        btst    #0,d2
        bne.s   .steps
        moveq   #90,d1                          ; near a quarter: that
        move.l  d0,d2
        bsr     .nearest
        move.l  d0,d3
        sub.l   d2,d3
        bpl.s   .off
        neg.l   d3
.off:   cmp.l   #3,d3
        ble.s   .turn
        move.l  d2,d0
        bra.s   .turn
.steps: bsr     .nearest
.turn:  move.l  d0,turned
        muls.l  #100,d0
        bsr     radians
        bsr     lt_turned
        bra     live_show
.nearest:                                       ; D0 to the nearest of D1's
        move.l  d1,-(sp)
        lsr.l   #1,d1
        tst.l   d0
        bpl.s   .plus
        neg.l   d1
.plus:  add.l   d1,d0
        move.l  (sp)+,d1
        divs.l  d1,d0
        muls.l  d1,d0
        rts

; Where FP1 aside and FP2 up is: → D0 whole degrees, −180 … 180, from up towards FP1
angle:  fmove.l #0,fp3
        fcmp.x  fp3,fp2
        fbne    .slope
        moveq   #90,d0
        fcmp.x  fp3,fp1
        fbge    .done
        moveq   #-90,d0
.done:  rts
.slope: fmove.x fp1,fp0
        fdiv.x  fp2,fp0
        fatan.x fp0,fp0
        fdiv.d  c_radian,fp0
        fdiv.l  #100,fp0
        fmove.l fp0,d0
        fcmp.x  fp3,fp2
        fbgt    .done
        fcmp.x  fp3,fp1
        fblt    .left
        add.l   #180,d0
        rts
.left:  sub.l   #180,d0
        rts

; ── From the menus ───────────────────────────────────────────────────────────

; Mirrored along axis D0
mirror: move.l  d0,d4
        bsr     lt_begin
        beq     nothing
        move.l  d4,d0
        lsl.l   #5,d0
        lea     lt_m,a0
        fmove.l #-1,fp0
        fmove.d fp0,(a0,d0.l)
        move.w  #1,lt_flip
        bsr     live_keep
        bra     redraw

; Turned by turn_a (hundredths of a degree) as seen in the pane pressed last (the camera: from above)
turn_chosen:
        bsr     lt_begin
        beq     nothing
        bsr     work_axes
        move.l  turn_a,d0
        bsr     radians
        bsr     lt_turned
        bsr     live_keep
        bra     redraw
quarter:
        move.l  #9000,turn_a
        bra.s   turn_chosen

; The axes of the pane pressed last → ax_u, ax_v, ax_w; the camera's are those from above
work_axes:
        move.l  d7,-(sp)
        move.w  active,d7
        cmp.w   #P_CAMERA,d7
        bne.s   .flat
        moveq   #P_ABOVE,d7
.flat:  bsr     pane_axes
        move.l  (sp)+,d7
        rts

delete: tst.w   part
        beq.s   .objects
        jmp     part_delete
.objects:
        bsr     how_many
        beq     nothing
        moveq   #0,d1
        moveq   #-1,d2
        bsr     im_begin
        bne     redraw
        bra.s   .next
.each:  tst.l   OB_CHOSEN(a2)
        beq.s   .stays
        bsr     im_skip
        bra.s   .next
.stays: bsr     im_copy
.next:  dbf     d7,.each
        bsr     im_end
        bra     redraw

; The colour D0 (a number in pal) from now on, and of what is chosen
take_colour:
        lea     pal,a0
        and.l   #15,d0
        move.l  (a0,d0.l*4),cur_rgb
; … or cur_rgb is
colour_chosen:
        tst.w   part
        beq.s   .objects
        jsr     part_colour
        bra     redraw
.objects:
        bsr     how_many
        beq     redraw
        moveq   #0,d1
        move.l  cur_rgb,d2
        bsr     im_begin                        ; → D3 its number
        bne     redraw
        bra.s   .next
.each:  bsr     im_copy
        beq.s   .next
        lea     OB_HEAD(a3),a0
        moveq   #0,d0
        move.w  OB_NV(a3),d0
        mulu.l  #6,d0
        add.l   d0,a0
        move.w  OB_NF(a3),d0
        bra.s   .fnext
.face:  move.b  d3,7(a0)
        addq.l  #8,a0
.fnext: dbf     d0,.face
.next:  dbf     d7,.each
        jsr     colour_drop
        bsr     im_end
        bra     redraw

; Those chosen as often as rp_n says: rp_round = 0, each rp_by further on; else about the axis ax_w through
; the middle of the grid. rp_alone: only the new ones are chosen
repeat: bsr     lt_begin
        beq     nothing
        moveq   #0,d1                           ; the bytes of one time more
        bsr     first_object
        bra.s   .snext
.size:  tst.l   OB_CHOSEN(a2)
        beq.s   .skip
        bsr     object_size
        add.l   d0,d1
.skip:  bsr     im_skip
.snext: dbf     d7,.size
        move.l  rp_n,d0
        subq.l  #1,d0
        mulu.l  d0,d1
        cmp.l   #MS_MAXV*14,d1                  ; (more than there can be)
        bhi     .many
        moveq   #-1,d2
        bsr     im_begin
        bne     redraw
        bra.s   .next
.each:  bsr     im_copy
        beq.s   .next
        tst.w   rp_alone
        beq.s   .next
        clr.l   OB_CHOSEN(a3)
.next:  dbf     d7,.each
        moveq   #1,d5
.time:  bsr     lt_none
        tst.w   rp_round
        bne.s   .round
        lea     rp_by,a0
        lea     lt_t,a3
        moveq   #2,d1
.by:    move.l  (a0)+,d0
        muls.l  d5,d0
        move.l  d0,(a3)+
        dbf     d1,.by
        bra.s   .set
.round: clr.l   lt_c                            ; about 0, 0
        clr.l   lt_c+4
        clr.l   lt_c+8
        clr.l   lt_c+12
        clr.l   lt_c+16
        clr.l   lt_c+20
        fmove.l d5,fp0
        fmul.l  #36000,fp0
        fdiv.l  rp_n,fp0
        fmul.d  c_radian,fp0
        bsr     lt_turned
.set:   bsr     lt_fits
        bne.s   .far
        bsr     first_object
        bra.s   .cnext
.copy:  tst.l   OB_CHOSEN(a2)
        beq.s   .not
        bsr     im_copy
        bsr     lt_object
        bra.s   .cnext
.not:   bsr     im_skip
.cnext: dbf     d7,.copy
        addq.l  #1,d5
        cmp.l   rp_n,d5
        blo     .time
        bsr     im_end
        bra     redraw
.far:   bsr     im_drop
        move.l  #txt_far,msg
        bsr     beep
        bra     redraw
.many:  move.l  #txt_many,msg
        bsr     beep
        bra     redraw

; Once more, a step of the grid (or half their width) aside and down in the pane pressed last
double: bsr     lt_begin
        beq     nothing
        bsr     work_axes
        clr.l   rp_by
        clr.l   rp_by+4
        clr.l   rp_by+8
        lea     rp_by,a0
        move.l  grid,d0
        add.l   d0,d0
        bne.s   .step
        move.l  #200,d0
.step:  move.l  ax_u,d1
        move.l  d0,(a0,d1.l*4)
        move.l  ax_v,d1
        neg.l   d0
        move.l  d0,(a0,d1.l*4)
        move.l  #2,rp_n
        clr.w   rp_round
        move.w  #1,rp_alone
        bra     repeat

; Those chosen as one object, after the others, with the first one's name
together:
        tst.w   part
        beq.s   .objects
        jmp     part_together
.objects:
        bsr     how_many
        cmp.l   #2,d0
        blo     nothing
        moveq   #0,d4                           ; D4, D5 its points and faces
        moveq   #0,d5
        sub.l   a4,a4                           ; A4 the first of them
        bsr     first_object
        bra.s   .cnext
.count: tst.l   OB_CHOSEN(a2)
        beq.s   .cskip
        cmp.l   #0,a4
        bne.s   .named
        move.l  a2,a4
.named: moveq   #0,d0
        move.w  OB_NV(a2),d0
        add.l   d0,d4
        move.w  OB_NF(a2),d0
        add.l   d0,d5
.cskip: bsr     im_skip
.cnext: dbf     d7,.count
        cmp.l   #65535,d4
        bhi     .large
        cmp.l   #65535,d5
        bhi     .large
        moveq   #0,d1
        moveq   #-1,d2
        bsr     im_begin
        bne     redraw
        bra.s   .next
.each:  tst.l   OB_CHOSEN(a2)
        beq.s   .stays
        bsr     im_skip
        bra.s   .next
.stays: bsr     im_copy
.next:  dbf     d7,.each
        move.l  a4,a0
        moveq   #3,d0
.name:  move.l  (a0)+,(a1)+
        dbf     d0,.name
        move.w  d4,(a1)+
        move.w  d5,(a1)+
        move.l  #1,(a1)+
        addq.l  #1,im_objs
        bsr     first_object                    ; their points …
        bra.s   .pnext
.points:
        tst.l   OB_CHOSEN(a2)
        beq.s   .pskip
        lea     OB_HEAD(a2),a0
        move.w  OB_NV(a2),d0
        bra.s   .poin
.point: move.l  (a0)+,(a1)+
        move.w  (a0)+,(a1)+
.poin:  dbf     d0,.point
.pskip: bsr     im_skip
.pnext: dbf     d7,.points
        moveq   #0,d4                           ; … and their faces, D4 the points before
        bsr     first_object
        bra.s   .fnext
.faces: tst.l   OB_CHOSEN(a2)
        beq.s   .fskip
        lea     OB_HEAD(a2),a0
        moveq   #0,d1
        move.w  OB_NV(a2),d1
        move.l  d1,d0
        mulu.l  #6,d0
        add.l   d0,a0
        move.w  OB_NF(a2),d0
        bra.s   .facn
.face:  moveq   #2,d2
.corner:
        move.w  (a0)+,d3
        add.w   d4,d3
        move.w  d3,(a1)+
        dbf     d2,.corner
        move.w  (a0)+,(a1)+
.facn:  dbf     d0,.face
        add.w   d1,d4
.fskip: bsr     im_skip
.fnext: dbf     d7,.faces
        bsr     im_end
        bra     redraw
.large: moveq   #MSE_LARGE,d0
        bsr     say_error
        bra     redraw

; ── Asked for ────────────────────────────────────────────────────────────────

; D0 = ASK_…, A0 = what there is to begin with
ask:    movem.l a0-a1,-(sp)
        move.w  d0,asking
        lea     ask_buf,a1
        bsr     append
        move.w  #1,ask_fresh                    ; (the first letter typed is instead of it)
        clr.l   ask_wide
        clr.l   msg
        movem.l (sp)+,a0-a1
        rts

; The letter D1 begins numbers typed for what is chosen
begin_typed:
        clr.l   ask_wide
        move.w  #ASK_TYPED,asking
        clr.w   ask_fresh
        lea     ask_buf,a0
        move.b  d1,(a0)+
        clr.b   (a0)
        clr.l   msg
        bra     redraw

ask_letters:
        lea     txt_nova,a0
        moveq   #ASK_LETTERS,d0
        bsr     ask
        bra     redraw
ask_name:
        bsr     how_many
        beq     nothing
        bsr     first_object
.each:  tst.l   OB_CHOSEN(a2)
        bne.s   .found
        bsr     im_skip
        bra.s   .each
.found: move.l  a2,a0
        moveq   #ASK_NAME,d0
        bsr     ask
        bra     redraw
ask_row:
        bsr     how_many
        beq     nothing
        bsr     lt_begin                        ; "4,22,0,0": side by side, a tenth of their width between
        lea     line,a1
        move.b  #'4',(a1)+
        move.b  #',',(a1)+
        move.l  sb_hi,d0
        sub.l   sb_lo,d0
        move.l  d0,d1
        divu.l  #10,d1
        add.l   d1,d0
        bsr     put_hundredths
        lea     txt_00,a0
        bsr     append
        lea     line,a0
        moveq   #ASK_ROW,d0
        bsr     ask
        bra     redraw
ask_round:
        bsr     how_many
        beq     nothing
        lea     txt_eight,a0
        moveq   #ASK_ROUND,d0
        bsr     ask
        bra     redraw

; A key while it asks (D1 the letter, D2 the key, D3 those held)
ask_key:
        cmp.l   #$E0,d2                         ; (Cmd, Shift … by themselves)
        bhs     none
        btst    #3,d3
        bne     .drop
        cmp.l   #KEY_ESC,d2
        beq     .drop
        cmp.l   #27,d1
        beq     .drop
        cmp.l   #KEY_RETURN,d2
        beq     asked
        cmp.l   #KEY_ENTER,d2
        beq     asked
        cmp.l   #13,d1
        beq     asked
        lea     ask_buf,a0
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        cmp.l   #KEY_BACKSPACE,d2
        beq.s   .back
        cmp.l   #32,d1
        blo     none
        cmp.l   #127,d1
        beq     none
        cmp.l   #$800,d1
        bhs     none
        tst.w   ask_fresh
        beq.s   .on
        clr.w   ask_fresh
        move.l  a0,a1
.on:    move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #ASK_MAX-4,d0
        bhs     nothing
        cmp.l   #$80,d1                         ; (UTF-8)
        blo.s   .one
        move.l  d1,d0
        lsr.l   #6,d0
        or.b    #$C0,d0
        move.b  d0,(a1)+
        and.b   #$3F,d1
        or.b    #$80,d1
.one:   move.b  d1,(a1)+
        clr.b   (a1)
        bra     redraw_asking
.back:  clr.w   ask_fresh
        cmp.l   a0,a1
        beq     nothing
.cut:   move.b  -(a1),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .cut
        clr.b   (a1)
        bra     redraw_asking
.drop:  clr.w   asking
        bra     redraw

refused:
        bsr     beep
        bra     redraw

; Return: what is asked for is there
asked:  move.w  asking,d7
        clr.w   asking
        cmp.w   #ASK_LETTERS,d7
        beq     make_letters
        cmp.w   #ASK_NAME,d7
        beq     take_name
        lea     ask_buf,a0
        cmp.w   #ASK_TYPED,d7
        beq     typed
        bsr     read_numbers                    ; → D6 how many, nums
        bne     refused
        cmp.w   #ASK_DEPTH,d7
        beq     .depth
        cmp.w   #ASK_PULL,d7
        beq     .pull
        clr.w   rp_alone
        move.l  nums,d0
        divs.l  #100,d0
        cmp.l   #2,d0
        blt     refused
        cmp.l   #MS_MAXOBJ,d0
        bhi     .many
        move.l  d0,rp_n
        cmp.w   #ASK_ROUND,d7
        beq.s   .round
        clr.w   rp_round
        cmp.w   #4,d6
        bne     refused
        lea     nums+4,a0
        lea     rp_by,a1
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        bra     repeat
.round: move.w  #1,rp_round
        bsr     work_axes
        bra     repeat
.many:  move.l  #txt_many,msg
        bsr     beep
        bra     redraw
.pull:  cmp.w   #2,d6
        bhi     refused
        move.l  nums+4,d1
        cmp.w   #2,d6
        beq.s   .both
        moveq   #0,d1
.both:  move.l  nums,d0
        jmp     part_pull
.depth: move.l  nums,d0
        cmp.l   #1,d0
        blt     refused
        cmp.l   #WORLD,d0
        bhi     refused
        move.l  d0,depth
        bra     finish_making

; The name A0 in an object's sixteen bytes at A1 → A1 after them: fifteen at most, and no half letter
put_name:
        movem.l d0/a0/a2,-(sp)
        move.l  a1,a2
        moveq   #3,d0
.clear: clr.l   (a2)+
        dbf     d0,.clear
        moveq   #14,d0
.each:  move.b  (a0)+,(a1)+
        dbeq    d0,.each
        beq.s   .done
        move.b  (a0),d0                         ; does the letter there was room for last go on?
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .done
.half:  move.b  -(a1),d0
        clr.b   (a1)
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .half
.done:  move.l  a2,a1
        movem.l (sp)+,d0/a0/a2
        rts

take_name:
        tst.b   ask_buf
        beq     refused
        moveq   #0,d1
        moveq   #-1,d2
        bsr     im_begin
        bne     redraw
        bra.s   .next
.each:  bsr     im_copy
        beq.s   .next
        lea     ask_buf,a0
        exg     a1,a4                           ; (A1 where the next object goes)
        move.l  a3,a1
        bsr     put_name
        exg     a1,a4
.next:  dbf     d7,.each
        bsr     im_end
        bra     redraw

; Numbers for what is chosen: "10,5,0" moved so far to the right, away and up ("10,5": across and up as the
; pane pressed last sees it); "<30" turned; "*2", "*2,1,1" made larger; "=20,20,5" made so large
typed:  move.b  (a0),d5
        bsr     lt_begin
        beq     refused
        bsr     work_axes
        cmp.b   #'<',d5
        beq     .turn
        cmp.b   #'*',d5
        beq     .times
        cmp.b   #'=',d5
        beq     .size
        bsr     read_numbers
        bne     refused
        cmp.w   #3,d6
        beq.s   .three
        cmp.w   #2,d6
        bne     .what
        lea     lt_t,a1
        move.l  ax_u,d1
        move.l  nums,(a1,d1.l*4)
        move.l  ax_v,d1
        move.l  nums+4,(a1,d1.l*4)
        bra     .keep
.three: move.l  nums,lt_t
        move.l  nums+4,lt_t+4
        move.l  nums+8,lt_t+8
        bra     .keep
.turn:  addq.l  #1,a0
        bsr     read_numbers
        bne     refused
        cmp.w   #1,d6
        bne     .what
        move.l  nums,turn_a
        bra     turn_chosen
.times: addq.l  #1,a0
        bsr     read_numbers
        bne     refused
        bsr     .all
        bne     .what
        lea     lt_m,a1
        lea     nums,a0
        moveq   #2,d1
.factor:
        move.l  (a0)+,d0
        ble     .what
        fmove.l d0,fp0
        fdiv.l  #100,fp0
        fmove.d fp0,(a1)
        lea     32(a1),a1
        dbf     d1,.factor
        bra.s   .keep
.size:  addq.l  #1,a0
        bsr     read_numbers
        bne     refused
        bsr     .all
        bne     .what
        lea     lt_m,a1
        lea     nums,a0
        lea     sb_lo,a2
        moveq   #2,d1
.each:  move.l  (a0)+,d0
        ble     .what
        fmove.l d0,fp0
        move.l  12(a2),d2
        sub.l   (a2)+,d2
        beq.s   .flat
        fdiv.l  d2,fp0
        fmove.d fp0,(a1)
.flat:  lea     32(a1),a1
        dbf     d1,.each
.keep:  bsr     live_keep
        bra     redraw
.what:  move.l  #txt_h_typed,msg
        bra     refused
; One number: for all three → Z set if there are three now
.all:   cmp.w   #1,d6
        bne.s   .there
        move.l  nums,nums+4
        move.l  nums,nums+8
        moveq   #3,d6
.there: cmp.w   #3,d6
        rts

; "a,b,…" at A0, at most four → nums, D6 how many; Z clear if it is anything else
read_numbers:
        movem.l d0/a0-a1,-(sp)
        lea     nums,a1
        moveq   #0,d6
.each:  bsr     read_number
        bne.s   .out
        move.l  d0,(a1)+
        addq.w  #1,d6
        tst.b   (a0)
        beq.s   .out
        cmp.w   #4,d6
        beq.s   .wrong
        cmp.b   #',',(a0)+
        beq.s   .each
.wrong: moveq   #1,d0
        tst.l   d0
.out:   movem.l (sp)+,d0/a0-a1
        rts

; The number at A0 → D0 in hundredths, A0 after it, Z set if there was one
read_number:
        movem.l d1-d4,-(sp)
        moveq   #0,d0
        moveq   #0,d1                           ; its digits
        moveq   #0,d3                           ; − before it
        cmp.b   #'-',(a0)
        bne.s   .digit
        moveq   #1,d3
        addq.l  #1,a0
.digit: moveq   #0,d2
        move.b  (a0),d2
        sub.b   #'0',d2
        cmp.b   #9,d2
        bhi.s   .point
        addq.l  #1,a0
        addq.l  #1,d1
        cmp.l   #1000000,d0
        bhs.s   .wrong
        mulu.l  #10,d0
        add.l   d2,d0
        bra.s   .digit
.point: mulu.l  #100,d0
        cmp.b   #'.',(a0)
        bne.s   .whole
        addq.l  #1,a0
        moveq   #10,d4
.part:  moveq   #0,d2
        move.b  (a0),d2
        sub.b   #'0',d2
        cmp.b   #9,d2
        bhi.s   .whole
        addq.l  #1,a0
        addq.l  #1,d1
        mulu.l  d4,d2
        add.l   d2,d0
        cmp.l   #10,d4
        bne.s   .fine
        moveq   #1,d4
        bra.s   .part
.fine:  moveq   #0,d4
        bra.s   .part
.whole: tst.l   d3
        beq.s   .signed
        neg.l   d0
.signed:
        tst.l   d1
        beq.s   .wrong
        movem.l (sp)+,d1-d4
        cmp.w   d0,d0
        rts
.wrong: movem.l (sp)+,d1-d4
        move.w  #0,ccr
        rts

; What it asks, over the view's top left: never narrower than it has been, so that nothing under it has to
; be drawn for each letter
draw_ask:
        tst.w   asking
        beq     .not
        lea     line,a1
        moveq   #0,d0
        move.w  asking,d0
        lea     ask_texts,a0
        move.l  -4(a0,d0.l*4),a0
        bsr     append
        lea     ask_buf,a0
        bsr     append
        move.b  #'_',(a1)+
        clr.b   (a1)
        lea     line,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        moveq   #10,d1
        moveq   #BAND_H+20,d2
        move.l  ask_wide,d3
        cmp.l   d3,d0
        blo.s   .wide
        move.l  d0,d3
        move.l  d0,ask_wide
.wide:  add.l   #20,d3
        moveq   #20,d4
        move.w  #MS_MARK,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  #C_PAPER,d5
        rom     ROM_GFXFILL
        add.l   #9,d1
        addq.l  #5,d2
        lea     line,a0
        moveq   #C_BLACK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.not:   rts
