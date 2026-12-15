; ════════════════════════════════════════════════════════════════════════
; The pointer, a sprite
; ════════════════════════════════════════════════════════════════════════

draw_pointer:
        movem.l d0/a0-a1,-(sp)
        lea     VID+VID_SPRITE+(SPR_POINTER*VID_SPRITE_SIZE),a1
        lea     pictures+P_POINTER,a0
        move.l  #(P_POINTER_W<<16)|P_POINTER_H,d0
        tst.w   busy
        beq.s   .arrow
        lea     pictures+P_BUSY,a0
        move.l  #(P_BUSY_W<<16)|P_BUSY_H,d0
.arrow: move.l  a0,SPR_IMAGE(a1)
        move.l  d0,SPR_W(a1)
        moveq   #0,d0
        move.w  mouse_x,d0
        tst.w   busy
        beq.s   .xx
        subq.w  #8,d0
.xx:     swap    d0
        move.l  d0,SPR_X(a1)
        moveq   #0,d0
        move.w  mouse_y,d0
        tst.w   busy
        beq.s   .yy
        subq.w  #8,d0
.yy:     swap    d0
        move.l  d0,SPR_Y(a1)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a1)
        movem.l (sp)+,d0/a0-a1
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
