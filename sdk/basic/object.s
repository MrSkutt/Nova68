; Nova 68 Basic's objects in three dimensions (OBJECT), drawn by solid.i: a part of the runtime that is there when
; the program uses them. A new frame begins with the first object after a WAIT VBL or CLSG (rt_obj_new).

RT_OBJECTS      equ     64

; OBJECT LOAD: D0 = its number, A0 = the file, D1 = its bytes
rt_obj_load:
        movem.l d2-d3/a2-a3,-(sp)
        cmp.l   #RT_OBJECTS,d0
        bhs     rt_err_noobject
        lea     rt_objects,a2
        lea     (a2,d0.l*4),a2
        move.l  #rt_obj_room,so_room            ; (its memory is Basic's: kept until the program ends)
        move.l  #rt_obj_unroom,so_unroom
        move.l  d1,d0
        jsr     so_open
        move.l  d0,(a2)
        beq     rt_err_memory
        bsr.s   rt_obj_colours
        movem.l (sp)+,d2-d3/a2-a3
        rts

; OBJECT PALETTE: D0 = the first, D1 = how many
rt_obj_palette:
        cmp.l   #255,d0
        bhi     rt_err_noobject
        move.l  #256,d2
        sub.l   d0,d2
        cmp.l   d2,d1
        bls.s   .fits
        move.l  d2,d1
.fits:  move.l  d0,rt_obj_first
        move.l  d1,rt_obj_count
rt_obj_colours:
        move.l  rt_obj_first,d0
        move.l  rt_obj_count,d1
        jmp     so_palette

; OBJECT MIDDLE: D0 = its number
rt_obj_middle:
        bsr.s   rt_obj_find
        jmp     so_middle

; Object D0 → A0
rt_obj_find:
        cmp.l   #RT_OBJECTS,d0
        bhs     rt_err_noobject
        lea     rt_objects,a0
        move.l  (a0,d0.l*4),d0
        beq     rt_err_noobject
        move.l  d0,a0
        rts

; OBJECT CAMERA: rt_obj_at x, y, z and the three angles
rt_obj_camera:
        movem.l d2-d5/a3,-(sp)
        bsr     rt_obj_place
        jsr     so_camera
        movem.l (sp)+,d2-d5/a3
        rts

; OBJECT: rt_obj_no its number, rt_obj_at x, y, z and the three angles; OBJECT SHOW: the angles
rt_obj_draw:
        lea     so_draw,a1
        bra.s   rt_obj_put
rt_obj_show:
        lea     so_show,a1
rt_obj_put:
        movem.l d2-d5/a2-a4,-(sp)
        move.l  a1,a4
        move.l  rt_obj_no,d0
        bsr.s   rt_obj_find
        move.l  a0,a2
        move.l  rt_gw,d0                        ; the screen, if it is another
        move.l  rt_gh,d1
        cmp.l   so_w,d0
        bne.s   .screen
        cmp.l   so_h,d1
        beq.s   .same
.screen:
        move.l  rt_gstride,d2
        jsr     so_window
        tst.l   d0
        bne     rt_err_memory
        st      rt_obj_new
.same:  move.l  rt_gscr,a0
        tst.b   rt_obj_new
        bne.s   .new
        cmp.l   so_page,a0
        beq.s   .on
.new:   sf      rt_obj_new
        jsr     so_frame
.on:    bsr.s   rt_obj_place
        move.l  a2,a0
        jsr     (a4)
        movem.l (sp)+,d2-d5/a2-a4
        rts

; rt_obj_at → D0–D2 where, D3–D5 the angles (A3 lost)
rt_obj_place:
        lea     rt_obj_at,a3
        fmove.d (a3)+,fp0                       ; steps of the grid → hundredths
        fmul.l  #100,fp0
        fmove.l fp0,d0
        fmove.d (a3)+,fp0
        fmul.l  #100,fp0
        fmove.l fp0,d1
        fmove.d (a3)+,fp0
        fmul.l  #100,fp0
        fmove.l fp0,d2
        fmove.d (a3)+,fp0                       ; degrees → 65536 once round
        fmul.d  rt_obj_degree,fp0
        fmove.l fp0,d3
        fmove.d (a3)+,fp0
        fmul.d  rt_obj_degree,fp0
        fmove.l fp0,d4
        fmove.d (a3)+,fp0
        fmul.d  rt_obj_degree,fp0
        fmove.l fp0,d5
        rts

; CLSG, when there are objects: the blitter does it in half the time, and is waited for as what follows may draw there
rt_obj_clear:
        st      rt_obj_new
        movem.l d2-d3,-(sp)
        move.l  rt_bg,d0
        move.l  rt_gw,d1
        move.l  rt_gh,d2
        move.l  rt_gstride,d3
        move.l  rt_gscr,a0
        jsr     so_blit
        lea     BLT,a1
.busy:  btst    #0,BLT_CMD+3(a1)
        bne.s   .busy
        movem.l (sp)+,d2-d3
        rts

; solid.i's memory: D1 bytes → D0
rt_obj_room:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  d1,d0
        bsr     rt_palloc
        move.l  a0,d0
        movem.l (sp)+,d1-d2/a0-a2
rt_obj_unroom:
        rts

rt_err_noobject:
        lea     rt_e_noobject,a0
        bra     rt_error

        data
        even
rt_obj_degree:  dc.d    182.04444444444445
rt_obj_first:   dc.l    16
rt_obj_count:   dc.l    240
rt_e_noobject:  dc.b    "no object has that number: OBJECT LOAD 0 to 63 first",0
        even
        bss
        even
rt_objects:     ds.l    RT_OBJECTS
rt_obj_at:      ds.l    12
rt_obj_no:      ds.l    1
rt_obj_new:     ds.w    1
        text
