; ════════════════════════════════════════════════════════════════════════
; Putting the screen together, with the blitter
; ════════════════════════════════════════════════════════════════════════

compose:
        movem.l d0-d7/a0-a3,-(sp)
        move.w  back,d0
        lsl.w   #2,d0
        lea     screens,a0
        move.l  (a0,d0.w),a3                    ; the screen not shown
        move.l  a3,cv_screen
        ; the desktop
        move.l  desk_buf,a0
        moveq   #0,d0
        move.w  scr_w,d0
        move.l  a3,a1
        move.l  d0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        moveq   #0,d4
        bsr     blt_copy
        ; the windows, from the back, each over its shadow
        lea     zorder,a2
        move.w  zcount,d7
        bra.s   .next
.win:   moveq   #0,d0
        move.b  (a2)+,d0
        bsr     win_ptr
        move.w  W_X(a0),d0
        addq.w  #3,d0
        move.w  W_Y(a0),d1
        addq.w  #4,d1
        move.w  W_W(a0),d2
        subq.w  #2,d2
        move.w  W_H(a0),d3
        subq.w  #2,d3
        cmp.w   #2,look_shadow                  ; (a line: as long as the window is)
        bne.s   .soft
        addq.w  #2,d2
        addq.w  #2,d3
.soft:  bsr     screen_shadow
        move.l  W_BUF(a0),a1
        move.w  W_X(a0),d0
        move.w  W_Y(a0),d1
        move.w  W_W(a0),d2
        move.w  W_H(a0),d3
        move.w  W_W(a0),d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.next:  dbf     d7,.win
        ; the Dock over them (unless it is away), and a window on its way into it or out of it
        cmp.w   #DOCK_HIDDEN,dock_off
        bhs.s   .nodock
        jsr     dock_top
        move.w  d0,d1
        sub.w   #DOCK_LABEL,d1
        add.w   dock_off,d1
        move.l  dock_buf,a1
        moveq   #0,d0
        move.w  scr_w,d2
        moveq   #DOCK_BUF_H,d3
        move.w  scr_w,d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.nodock:
        tst.w   anim_win
        bmi.s   .noanim
        jsr     draw_anim
.noanim:
        ; the menu bar, and the menu open under it
        move.l  bar_buf,a1
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #MENU_H,d3
        move.w  scr_w,d5
        moveq   #0,d4
        bsr     screen_blit
        tst.w   menu_open
        bmi     .flip
        move.w  menu_left,d0
        addq.w  #3,d0
        move.w  menu_top,d1
        addq.w  #4,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        bsr     screen_shadow
        move.l  menu_buf,a1
        move.w  menu_left,d0
        move.w  menu_top,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        move.w  #MENU_BUF_W,d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
        tst.w   sub_open                        ; its submenu beside it
        bmi.s   .flip
        move.w  sub_left,d0
        addq.w  #3,d0
        move.w  sub_top,d1
        addq.w  #4,d1
        move.w  sub_mw,d2
        move.w  sub_mh,d3
        bsr     screen_shadow
        move.l  sub_buf,a1
        move.w  sub_left,d0
        move.w  sub_top,d1
        move.w  sub_mw,d2
        move.w  sub_mh,d3
        move.w  #MENU_BUF_W,d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.flip:  bsr     blt_wait
        move.l  a3,VID+VID_BITMAP               ; shown from the next frame
        eor.w   #1,back
        movem.l (sp)+,d0-d7/a0-a3
        rts

; A shadow at D0, D1 (D2 × D3), if the look has them
screen_shadow:
        moveq   #C_DESKSHADOW,d4
        tst.w   look_shadow
        beq.s   screen_fill
        cmp.w   #2,look_shadow
        bne.s   shadow_none
        subq.w  #2,d0                           ; a line along the right and the foot
        subq.w  #3,d1
        moveq   #C_BORDER,d4
; A rectangle of colour D4 at D0, D1 (D2 × D3) on the screen being put together, cut to it
screen_fill:
        movem.l d0-d5/a1,-(sp)
        bsr     clip_screen
        tst.w   d2
        ble.s   .done
        tst.w   d3
        ble.s   .done
        move.l  cv_screen,a1
        moveq   #0,d5
        move.w  d1,d5
        mulu.w  scr_w,d5
        add.l   d5,a1
        ext.l   d0
        add.l   d0,a1
        moveq   #0,d1
        move.w  scr_w,d1
        bsr     blt_fill
.done:  movem.l (sp)+,d0-d5/a1
shadow_none:
        rts

; A picture A1 (lines of D5 bytes) at D0, D1 (D2 × D3) on the screen being put together, cut to
; it; D4 = BLT_MASK for colour 0 see-through
screen_blit:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d0,d6                           ; where it should start
        move.w  d1,d7
        bsr     clip_screen
        tst.w   d2
        ble.s   .done
        tst.w   d3
        ble.s   .done
        move.w  d0,a0                           ; skip what was cut at the left and the top
        sub.w   d6,d0
        ext.l   d0
        add.l   d0,a1
        move.w  d1,d0
        sub.w   d7,d0
        mulu.w  d5,d0
        add.l   d0,a1
        move.w  a0,d0
        move.l  a1,a0                           ; the source
        move.l  cv_screen,a1
        moveq   #0,d6
        move.w  d1,d6
        mulu.w  scr_w,d6
        add.l   d6,a1
        ext.l   d0
        add.l   d0,a1
        moveq   #0,d0
        move.w  d5,d0                           ; the source's stride
        moveq   #0,d1
        move.w  scr_w,d1
        bsr     blt_copy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; D0, D1, D2, D3 (x, y, w, h) cut to the screen
clip_screen:
        move.l  d4,-(sp)
        tst.w   d0
        bpl.s   .left
        add.w   d0,d2
        moveq   #0,d0
.left:  tst.w   d1
        bpl.s   .top
        add.w   d1,d3
        moveq   #0,d1
.top:   move.w  d0,d4
        add.w   d2,d4
        sub.w   scr_w,d4
        ble.s   .right
        sub.w   d4,d2
.right: move.w  d1,d4
        add.w   d3,d4
        sub.w   scr_h,d4
        ble.s   .bottom
        sub.w   d4,d3
.bottom:
        move.l  (sp)+,d4
        rts

; The blitter: A0 (stride D0) → A1 (stride D1), D2 × D3, flags D4
blt_copy:
        movem.l d0-d1/a2,-(sp)
        lea     BLT,a2
        move.l  a0,BLT_SRC(a2)
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.l  a1,BLT_DST(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.l   BLT_SRC_W(a2)
        clr.w   BLT_FORMAT(a2)
        move.w  d4,BLT_FLAGS(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        movem.l (sp)+,d0-d1/a2
        rts

; A1 (stride D1), D2 × D3, filled with D4
blt_fill:
        move.l  a2,-(sp)
        lea     BLT,a2
        move.l  a1,BLT_DST(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.w   BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  d4,BLT_FILL_COLOR(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)
        move.l  (sp)+,a2
        rts

; Before the CPU draws into what the blitter may still be reading
blt_wait:
.busy:  btst    #0,BLT+BLT_CMD+3
        bne.s   .busy
        rts
