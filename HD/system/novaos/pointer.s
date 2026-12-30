; ════════════════════════════════════════════════════════════════════════
; The pointer, a sprite
; ════════════════════════════════════════════════════════════════════════

; Drawn each frame by the main loop, and by an alert's and Print's sheet's while they wait for an
; answer. When none of them has for WAIT_FRAMES frames, an app or NovaOS itself is at something that
; takes a while (a page printed, a large picture opened): the busy pointer then shows, and follows
; the mouse, until it is drawn again (pointer_vbl, each vertical blank)
WAIT_FRAMES     equ     18                      ; 0.3 seconds

draw_pointer:
        movem.l d0-d2/a0-a1,-(sp)
        clr.w   waited
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        move.w  busy,d2
        bsr     put_pointer
        movem.l (sp)+,d0-d2/a0-a1
        rts

; The busy pointer in the four ways it is turned → spin_pics (clockwise, the lighter end behind)
spin_make:
        movem.l d0-d2/a0-a2,-(sp)
        lea     pictures+P_BUSY,a0
        lea     spin_pics,a1
        moveq   #P_BUSY_H-1,d1                  ; the first: its picture the other way round
.row:   lea     P_BUSY_W(a0),a0
        moveq   #P_BUSY_W-1,d0
.px:    move.b  -(a0),(a1)+
        dbf     d0,.px
        lea     P_BUSY_W(a0),a0
        dbf     d1,.row
        lea     spin_pics,a0                    ; each of the others: the one before, its left column
        moveq   #3-1,d2                         ; from the bottom up its top row, and so on
.turn:  moveq   #0,d1
.trow:  lea     (a0,d1.w),a2
        add.w   #(P_BUSY_H-1)*P_BUSY_W,a2
        moveq   #P_BUSY_W-1,d0
.tpx:   move.b  (a2),(a1)+
        lea     -P_BUSY_W(a2),a2
        dbf     d0,.tpx
        addq.w  #1,d1
        cmp.w   #P_BUSY_H,d1
        blo.s   .trow
        lea     P_BUSY_W*P_BUSY_H(a0),a0
        dbf     d2,.turn
        movem.l (sp)+,d0-d2/a0-a2
        rts

; From now on the busy pointer, without the wait for it: something long begins
soon_busy:
        move.w  #WAIT_FRAMES,waited
        rts

; The ROM's vblank hook (ROM_SETVBLHOOK; it has kept the registers). mouse_x and mouse_y stay as the
; code it interrupts knows them
pointer_vbl:
        cmp.w   #WAIT_FRAMES,waited
        bhs.s   .busy
        addq.w  #1,waited
.none:  rts
.busy:  cmp.w   #7,VID+VID_MODE                 ; (a picture alone on the screen: no pointer over it, whole.s;
        beq.s   .none                           ; nor over what an app shows there instead of NovaOS's: Snapshot)
        move.l  VID+VID_BITMAP,d0
        cmp.l   screens,d0
        beq.s   .ours
        cmp.l   screens+4,d0
        bne.s   .none
.ours:
        addq.w  #1,spin
        move.w  INP+INP_MOUSE_X,d0              ; the mouse's place, on the screen
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.w   scr_w,d0
        blt.s   .x1
        move.w  scr_w,d0
        subq.w  #1,d0
.x1:    move.w  INP+INP_MOUSE_Y,d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    cmp.w   scr_h,d1
        blt.s   .y1
        move.w  scr_h,d1
        subq.w  #1,d1
.y1:    moveq   #1,d2

; The pointer at D0, D1: the arrow, or (D2) the busy one, its middle there (D0–D2, A0 and A1 used)
put_pointer:
        lea     VID+VID_SPRITE+(SPR_POINTER*VID_SPRITE_SIZE),a1
        lea     pictures+P_POINTER,a0
        tst.w   d2
        beq.s   .arrow
        move.w  spin,d2                         ; a quarter of a turn every eight frames
        lsl.w   #8-3,d2
        and.w   #$300,d2
        lea     spin_pics,a0
        add.w   d2,a0
        subq.w  #8,d0
        subq.w  #8,d1
        move.l  #(P_BUSY_W<<16)|P_BUSY_H,d2
        bra.s   .size
.arrow: move.l  #(P_POINTER_W<<16)|P_POINTER_H,d2
.size:  move.l  a0,SPR_IMAGE(a1)
        move.l  d2,SPR_W(a1)
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a1)
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a1)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a1)
        rts

clear_sprites:
        movem.l d0/a0,-(sp)
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.w   SPR_ALPHA(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        movem.l (sp)+,d0/a0
        rts

; Z set if the texts A0 and A1 are the same
same_text:
        movem.l a0-a1,-(sp)
.cmp:   cmpm.b  (a0)+,(a1)+
        bne.s   .done
        tst.b   -1(a0)
        bne.s   .cmp
.done:  movem.l (sp)+,a0-a1
        rts
