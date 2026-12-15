; ════════════════════════════════════════════════════════════════════════
; Memory, the screens and the line list
; ════════════════════════════════════════════════════════════════════════

; From the heap: two screens, the desktop, the menu bar, an open menu, and each window's
; picture (as large as the screen) and entries
allocate:
        movem.l d0-d2/a0,-(sp)
        move.l  heap,d0
        add.l   #15,d0
        and.b   #$F0,d0
        move.l  d0,screens
        add.l   scr_size,d0
        move.l  d0,screens+4
        add.l   scr_size,d0
        move.l  d0,desk_buf
        add.l   scr_size,d0
        move.l  d0,bar_buf
        moveq   #0,d1
        move.w  scr_w,d1
        mulu.w  #MENU_H,d1
        add.l   d1,d0
        move.l  d0,menu_buf
        add.l   #MENU_BUF_W*MENU_BUF_H,d0
        move.l  d0,sub_buf                      ; (a submenu beside it)
        add.l   #MENU_BUF_W*MENU_BUF_H,d0
        move.l  d0,dock_buf                     ; the Dock, and the name over it
        moveq   #0,d1
        move.w  scr_w,d1
        mulu.w  #DOCK_BUF_H,d1
        add.l   d1,d0
        lea     wins,a0
        moveq   #MAX_WIN-1,d2
.win:   clr.w   W_FLAGS(a0)
        move.l  d0,W_BUF(a0)
        add.l   scr_size,d0
        move.l  d0,W_ENT(a0)
        add.l   #MAX_ENTRIES*ENTRY,d0
        move.l  d0,W_TEXT(a0)
        add.l   #TEXT_MAX,d0
        lea     W_SIZE(a0),a0
        dbf     d2,.win
        move.l  d0,png_file
        add.l   #PIC_FILE_MAX,d0
        move.l  d0,png_raw
        add.l   #PIC_RAW_MAX,d0
        move.l  d0,desk_pic_buf
        add.l   #TEXT_MAX,d0
        move.l  d0,app_mem                      ; the apps' rooms: all the RAM left, but the stack's
        move.l  #RAM_SIZE-STACK_ROOM,d1
        sub.l   d0,d1
        and.b   #$F0,d1
        move.l  d1,app_pool
        add.l   d1,d0
        move.l  d0,heap
        movem.l (sp)+,d0-d2/a0
        rts

; The line list: on every line colour 0, the desktop, 1 its shadow, the square behind an icon
; chosen on it, and the logo's light and its edge: a gradient down the screen, the theme's
build_list:
        movem.l d0-d7/a0-a1,-(sp)
        lea     themes,a1
        move.w  theme,d0
        mulu.w  #6,d0
        add.l   d0,a1                           ; its top's red, green, blue, then its bottom's
        lea     list,a0
        moveq   #0,d7
.line:  moveq   #0,d6                           ; how far down: 0 – 256
        move.w  d7,d6
        lsl.l   #8,d6
        divu.w  scr_h,d6
        moveq   #0,d0
        bsr     .part
        move.l  d1,d3
        moveq   #1,d0
        bsr     .part
        move.l  d1,d4
        moveq   #2,d0
        bsr     .part
        move.l  d1,d5
        move.l  d3,d0                           ; the desktop: $FF, red, green, blue
        swap    d0
        lsl.l   #8,d4
        or.l    d4,d0
        or.l    d5,d0
        or.l    #$FF000000,d0
        lsr.l   #8,d4
        move.w  d7,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  d0,(a0)+
        moveq   #5,d0                           ; its shadow: 5/8 of it
        moveq   #C_DESKSHADOW,d1
        bsr.s   .shade
        moveq   #6,d0                           ; a chosen icon's square: 3/4, a little darker
        moveq   #C_DESKSEL,d1
        bsr.s   .shade
        moveq   #3,d0                           ; the logo: 3/8 of the way to white, its edge 1/8
        moveq   #C_DESKLIGHT,d1
        bsr     .tint
        moveq   #1,d0
        moveq   #C_DESKGLOW,d1
        bsr     .tint
        addq.w  #1,d7
        cmp.w   scr_h,d7
        blo.s   .line
        move.w  #COP_END,(a0)+
        movem.l (sp)+,d0-d7/a0-a1
        rts
; Colour D1 on this line (D7): D0 eighths of the desktop's D3, D4, D5 (red, green, blue)
.shade: movem.l d1-d5,-(sp)
        mulu.w  d0,d3
        lsr.l   #3,d3
        mulu.w  d0,d4
        lsr.l   #3,d4
        mulu.w  d0,d5
        lsr.l   #3,d5
        move.l  d3,d2
        swap    d2
        lsl.l   #8,d4
        or.l    d4,d2
        or.l    d5,d2
        or.l    #$FF000000,d2
        move.w  d7,(a0)+
        lsl.w   #2,d1
        add.w   #VID_PALETTE,d1
        move.w  d1,(a0)+
        move.l  d2,(a0)+
        movem.l (sp)+,d1-d5
        rts
; Colour D1 on this line (D7): the desktop's D3, D4, D5 (red, green, blue) D0 eighths of the way
; to white
.tint:  movem.l d1-d6,-(sp)
        move.l  #255,d6
        sub.l   d3,d6
        mulu.w  d0,d6
        lsr.l   #3,d6
        add.l   d6,d3
        move.l  #255,d6
        sub.l   d4,d6
        mulu.w  d0,d6
        lsr.l   #3,d6
        add.l   d6,d4
        move.l  #255,d6
        sub.l   d5,d6
        mulu.w  d0,d6
        lsr.l   #3,d6
        add.l   d6,d5
        move.l  d3,d2
        swap    d2
        lsl.l   #8,d4
        or.l    d4,d2
        or.l    d5,d2
        or.l    #$FF000000,d2
        move.w  d7,(a0)+
        lsl.w   #2,d1
        add.w   #VID_PALETTE,d1
        move.w  d1,(a0)+
        move.l  d2,(a0)+
        movem.l (sp)+,d1-d6
        rts
; Part D0 (red, green, blue) of the theme at D6 / 256 down → D1
.part:  moveq   #0,d1
        move.b  3(a1,d0.w),d1
        move.b  (a1,d0.w),d0
        and.w   #$FF,d0
        sub.w   d0,d1
; D0 = the top's, D1 = the change down → D1 = D0 + D1 · D6 / 256
.mix:   muls.w  d6,d1
        asr.l   #8,d1
        add.l   d0,d1
        and.l   #$FF,d1
        rts
