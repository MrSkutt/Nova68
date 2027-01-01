; ════════════════════════════════════════════════════════════════════════
; The desktop and the menu bar
; ════════════════════════════════════════════════════════════════════════

render_desktop:
        movem.l d0-d6/a0-a1,-(sp)
        bsr     blt_wait
        move.l  desk_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        move.w  scr_h,d2
        bsr     use_canvas
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        moveq   #C_DESK,d4
        bsr     fill_rect
        moveq   #0,d0                           ; its picture, if it has one
        moveq   #0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        jsr     draw_desk_pic
        tst.w   desk_has                        ; no picture: NovaOS's logo, at the bottom right
        bne.s   .pic
        lea     pictures+P_LOGO,a0
        move.w  scr_w,d0
        sub.w   #P_LOGO_W+22,d0
        move.w  scr_h,d1
        sub.w   #P_LOGO_H+18,d1
        move.w  #P_LOGO_W,d2
        moveq   #P_LOGO_H,d3
        bsr     draw_pic
.pic:   bsr     drive_place                     ; the drive, at the top right
        lea     icons+(I_DRIVE*1024),a0
        lea     txt_drive,a1
        moveq   #1,d6
        bsr     desk_icon
        jsr     disk_icon                       ; (and a disk in drive A, under it)
        movem.l (sp)+,d0-d6/a0-a1
        rts

; One of the desktop's icons: D0, D1 its column's top left, A0 its picture, A1 its name, D6 which
; (1 the drive, 2 the Trash), chosen when desk_sel or desk_hover is it.
; desk_icon_of: its picture is D2 × D3 (a disk's own: no larger than DICON_W × DICON_H), not 32 × 32
desk_icon:
        movem.l d2-d3,-(sp)
        moveq   #32,d2
        moveq   #32,d3
        bsr.s   desk_icon_of
        movem.l (sp)+,d2-d3
        rts
desk_icon_of:
        movem.l d0-d6/a0-a2,-(sp)
        move.w  d2,dicon_w
        move.w  d3,dicon_h
        move.l  a1,a2
        moveq   #0,d5
        cmp.w   desk_sel,d6
        beq.s   .lit
        cmp.w   desk_hover,d6
        bne.s   .icon
.lit:   moveq   #1,d5
        movem.w d0-d1,-(sp)                     ; chosen: a little darker behind it, rounded
        move.w  dicon_w,d2                      ; (four pixels wider than the picture on every side)
        addq.w  #8,d2
        move.w  #DRIVE_W,d3
        sub.w   d2,d3
        asr.w   #1,d3
        add.w   d3,d0
        subq.w  #4,d1
        move.w  dicon_h,d3
        addq.w  #8,d3
        moveq   #C_DESKSEL,d4
        bsr     fill_rect
        bsr     round_corners                   ; (the corners the desktop's colour 0)
        movem.w (sp)+,d0-d1
.icon:  movem.w d0-d1,-(sp)
        move.w  dicon_w,d2                      ; its picture, in the middle of its column
        move.w  #DRIVE_W,d3
        sub.w   d2,d3
        asr.w   #1,d3
        add.w   d3,d0
        move.w  dicon_h,d3
        bsr     draw_pic
        movem.w (sp)+,d0-d1
        move.l  a2,a0                           ; its name, centred, with a shadow
        moveq   #0,d3
        move.w  d0,d4
        bsr     text_width
        neg.w   d0
        add.w   #DRIVE_W,d0
        asr.w   #1,d0
        add.w   d4,d0
        add.w   dicon_h,d1                      ; (four pixels under the picture)
        addq.w  #4,d1
        tst.w   d5
        beq.s   .plain
        movem.w d0-d1,-(sp)                     ; chosen: on the accent
        subq.w  #3,d0
        subq.w  #1,d1
        move.w  d0,d2
        bsr     text_width
        exg     d0,d2
        addq.w  #6,d2
        moveq   #FONT_H+2,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
        bra.s   .white
.plain: jsr     light_desk                      ; (on a light desktop black, without a shadow)
        bne.s   .shaded
        moveq   #C_BLACK,d2
        bra.s   .name
.shaded:
        addq.w  #1,d0
        addq.w  #1,d1
        moveq   #C_DESKDARK,d2
        bsr     draw_text_keep
        subq.w  #1,d0
        subq.w  #1,d1
.white: move.l  #C_DESKTEXT,d2
.name:  bsr     draw_text_keep
        movem.l (sp)+,d0-d6/a0-a2
        rts

; The desktop's icon under the pointer → D0 = 0 none, 1 the drive, 2 the Trash, 3 the disk in A, 4 the CD,
; 5 the hard disk that is mounted
desk_at:
        movem.l d1-d3,-(sp)
        moveq   #1,d3
        bsr     drive_place
        bsr.s   .hit
        beq.s   .done
        jsr     disk_at                         ; (a disk, under it: D3 which)
        beq.s   .done
        moveq   #0,d3
.done:  move.l  d3,d0
        movem.l (sp)+,d1-d3
        rts
.hit:   move.w  mouse_x,d2                      ; Z set if the pointer is on the one at D0, D1
        sub.w   d0,d2
        bmi.s   .miss
        cmp.w   #DRIVE_W,d2
        bge.s   .miss
        move.w  mouse_y,d2
        sub.w   d1,d2
        bmi.s   .miss
        cmp.w   #50,d2
        bge.s   .miss
        cmp.w   d2,d2
        rts
.miss:  moveq   #1,d2
        rts

; The desktop's icon D0 opened: 1 the drive, 2 the Trash
open_desk:
        movem.l d0/a0,-(sp)
        cmp.w   #2,d0
        beq.s   .trash
        lea     empty,a0
        cmp.w   #DESK_DISK,d0
        blo.s   .open
        move.l  d4,-(sp)                        ; a disk: its drive's folder
        move.w  d0,d4
        sub.w   #DESK_DISK,d4
        jsr     disk_dir
        jsr     disk_read                       ; (the drive is heard)
        move.l  (sp)+,d4
.open:  bsr     open_window
        bra.s   .done
.trash: bsr     open_trash
.done:  movem.l (sp)+,d0/a0
        rts

; draw_text, keeping D0
draw_text_keep:
        move.w  d0,-(sp)
        bsr     draw_text
        move.w  (sp)+,d0
        rts

; → D0, D1: the drive's place on the desktop (the top left of its column)
drive_place:
        move.w  scr_w,d0
        sub.w   #DRIVE_W+14,d0
        moveq   #MENU_H+14,d1
        rts

; The menu bar: NovaOS's star, the menus' names, and the clock
render_bar:
        movem.l d0-d7/a0-a1,-(sp)
        bsr     blt_wait
        move.l  bar_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        moveq   #MENU_H,d2
        bsr     use_canvas
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #MENU_H-1,d3
        moveq   #C_MENUBAR,d4
        cmp.w   #2,look_bar                     ; (lined bars: this one too the other way round)
        bne.s   .ground
        moveq   #C_TEXT,d4
.ground:
        bsr     fill_rect
        moveq   #MENU_H-1,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        lea     pictures+P_STAR,a0
        moveq   #12,d0
        moveq   #(MENU_H-P_STAR_H)/2,d1
        moveq   #P_STAR_W,d2
        moveq   #P_STAR_H,d3
        bsr     draw_pic
        jsr     bar_titled                      ; (held with the right button: a title until then)
        bne.s   .names
        jsr     draw_title
        bra     .clock
.names: moveq   #0,d7                           ; the menus
.menu:  lea     menu_x,a1
        move.w  d7,d6
        add.w   d6,d6
        move.w  (a1,d6.w),d0
        lea     menu_titles,a1
        move.w  d7,d6
        lsl.w   #2,d6
        move.l  (a1,d6.w),a0
        moveq   #0,d3
        tst.w   d7
        bne.s   .notfirst
        moveq   #1,d3                           ; NovaOS in bold
.notfirst:
        jsr     bar_ink
        cmp.w   menu_open,d7
        bne.s   .title
        movem.w d0/d3,-(sp)                     ; open: on the accent
        subq.w  #8,d0
        move.w  d0,d5
        bsr     text_width
        move.w  d0,d2
        add.w   #16,d2
        move.w  d5,d0
        moveq   #0,d1
        moveq   #MENU_H-1,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0/d3
        move.l  #C_ONACCENT,d2
.title: moveq   #(MENU_H-FONT_H)/2,d1
        bsr     draw_text
        addq.w  #1,d7
        cmp.w   bar_menus,d7
        blo.s   .menu
        cmp.w   #APP_SLOT,bar_menus             ; an app's menu: a line before it
        bls.s   .clock
        move.w  menu_x+(APP_SLOT*2),d0
        sub.w   #APP_GAP/2+9,d0
        moveq   #5,d1
        moveq   #1,d2
        moveq   #MENU_H-11,d3
        moveq   #C_BORDER,d4
        cmp.w   #2,look_bar
        bne.s   .line
        moveq   #C_WHITE,d4
.line:  bsr     fill_rect
.clock:
        ; the clock
        lea     clock_text,a0
        moveq   #0,d3
        bsr     text_width
        neg.w   d0
        add.w   scr_w,d0
        sub.w   #14,d0
        move.w  d0,-(sp)
        moveq   #(MENU_H-FONT_H)/2,d1
        jsr     bar_ink
        bsr     draw_text
        move.w  (sp)+,d0                        ; the speaker before it
        sub.w   #VOL_W+12,d0
        move.w  d0,vol_x
        jsr     draw_speaker
        movem.l (sp)+,d0-d7/a0-a1
        rts

; Where each menu's name goes on the bar
layout_menus:
        movem.l d0-d3/a0-a2,-(sp)
        lea     menu_titles,a1
        lea     menu_x,a2
        moveq   #34,d1                          ; after the star
        moveq   #0,d2
.menu:  cmp.w   #APP_SLOT,d2                    ; (the app's: apart from NovaOS's, a line between)
        bne.s   .place
        add.w   #APP_GAP,d1
.place: move.w  d1,(a2)+
        move.l  (a1)+,a0
        moveq   #0,d3
        tst.w   d2
        bne.s   .plain
        moveq   #1,d3
.plain: bsr     text_width
        add.w   d0,d1
        add.w   #18,d1
        addq.w  #1,d2
        cmp.w   bar_menus,d2
        blo.s   .menu
        sub.w   #18-8,d1                        ; the last one's right edge, lit as it is when open
        move.w  d1,menu_end
        movem.l (sp)+,d0-d3/a0-a2
        rts

; The clock in the menu bar, when the minute changes
update_clock:
        movem.l d0-d3/a0,-(sp)
        move.l  frame,d0
        and.w   #31,d0
        bne     .done
        lea     HOST,a0
        move.l  #clock_date,HOST_ARG0(a0)       ; (and the date: year.w, month.b, day.b, weekday.b)
        move.l  #HOST_TIME,HOST_CMD(a0)
        move.l  HOST_RESULT(a0),d0
        move.w  d0,d1
        lsr.w   #8,d1                           ; the minute
        swap    d0                              ; the hour
        move.w  d0,d2
        lsl.w   #8,d2
        or.w    d1,d2
        cmp.w   clock,d2
        beq     .done
        move.w  d2,clock
        lea     clock_text,a0                   ; "Sat 13 Dec  15:27"
        moveq   #0,d3
        move.b  clock_date+4,d3                 ; the day of the week (0 Sunday)
        cmp.w   #6,d3
        bhi.s   .noday
        mulu.w  #3,d3
        lea     day_names,a1
        add.l   d3,a1
        move.b  (a1)+,(a0)+
        move.b  (a1)+,(a0)+
        move.b  (a1)+,(a0)+
        move.b  #' ',(a0)+
.noday: moveq   #0,d3                           ; the day of the month
        move.b  clock_date+3,d3
        divu.w  #10,d3
        tst.w   d3
        beq.s   .one
        add.b   #'0',d3
        move.b  d3,(a0)+
.one:   swap    d3
        add.b   #'0',d3
        move.b  d3,(a0)+
        move.b  #' ',(a0)+
        moveq   #0,d3                           ; the month
        move.b  clock_date+2,d3
        subq.w  #1,d3
        cmp.w   #11,d3
        bhi.s   .nomonth
        mulu.w  #3,d3
        lea     month_names,a1
        add.l   d3,a1
        move.b  (a1)+,(a0)+
        move.b  (a1)+,(a0)+
        move.b  (a1)+,(a0)+
.nomonth:
        move.b  #' ',(a0)+
        move.b  #' ',(a0)+
        and.l   #$FF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        move.b  #':',(a0)+
        and.l   #$FF,d1
        divu.w  #10,d1
        add.b   #'0',d1
        move.b  d1,(a0)+
        swap    d1
        add.b   #'0',d1
        move.b  d1,(a0)+
        clr.b   (a0)
        bsr     render_bar
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0
        rts
