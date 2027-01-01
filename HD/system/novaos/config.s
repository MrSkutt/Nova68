; ════════════════════════════════════════════════════════════════════════
; The windows kept between programs: novaos.cfg beside NovaOS
; ════════════════════════════════════════════════════════════════════════

CFG_WIN         equ     (16+PATH_MAX)            ; kind, x, y, w, h, scroll.l, view; the path (an app's:
                                                ; APP_KEEPSIZE bytes after it, what it keeps)

save_cfg:
        move.l  a0,-(sp)
        lea     txt_cfg,a0
        bsr     write_cfg
        move.l  (sp)+,a0
        rts

; Save Desktop: the windows kept in desktop.inf, for when NovaOS is switched on
save_desktop:
        move.l  a0,-(sp)
        bsr     save_cfg                        ; (and as they are now)
        lea     txt_desktop,a0
        bsr     write_cfg
        move.l  (sp)+,a0
        rts

; The settings and the windows written to the file A0 (in NovaOS's folder)
write_cfg:
        movem.l d0-d3/a0-a4,-(sp)
        move.l  a0,a4
        lea     cfg_buf,a1
        move.l  #"NOSA",(a1)+
        move.w  new_windows,(a1)+
        move.b  theme_was+1,(a1)+               ; the Control Panel's settings
        move.b  theme+1,(a1)+
        move.b  accent_was+1,(a1)+
        move.b  accent+1,(a1)+
        move.b  menu_way+1,(a1)+                ; (the menus' way in the double-click's high byte)
        move.b  dclick+1,(a1)+
        move.w  tube,(a1)+
        move.w  monitor,(a1)+
        move.w  screen,(a1)+
        move.b  disk_set,(a1)+                  ; (the drives' settings in the Dock's high byte)
        move.b  dock_hide+1,(a1)+
        lea     look_name,a0                    ; NOSA: the look
        moveq   #LOOK_NAME-1,d0
.look:  move.b  (a0)+,(a1)+
        dbf     d0,.look
        jsr     mix_save                        ; NOS9: the mixer
        lea     desk_pic,a0
        moveq   #PATH_MAX/4-1,d0
.pic:   move.l  (a0)+,(a1)+
        dbf     d0,.pic
        move.w  dock_favs,(a1)+                 ; the Dock's favourites
        lea     dock_paths,a0
        move.w  dock_favs,d0
        mulu.w  #PATH_MAX/4,d0
        bra.s   .fnext
.fav:   move.l  (a0)+,(a1)+
.fnext: dbf     d0,.fav
        move.w  zcount,d0                       ; the windows: those shown, then those in the Dock
        add.w   mini_count,d0
        bsr     later_windows                   ; (not an app's later ones: it opens them again)
        sub.w   d1,d0
        move.w  d0,(a1)+
        lea     zorder,a2
        move.w  zcount,d3
        moveq   #0,d1
        bsr.s   .list
        lea     mini_order,a2
        move.w  mini_count,d3
        moveq   #1,d1
        bsr.s   .list
        move.l  a4,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d3
        move.l  d3,d1
        lea     cfg_buf,a0
        move.l  a1,d2
        sub.l   a0,d2
        rom     ROM_WRITE
        move.l  d3,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d3/a0-a4
        rts
; The D3 windows listed at A2 written at A1, D1 = 1 if they are in the Dock
.list:  bra.s   .next
.win:   moveq   #0,d0
        move.b  (a2)+,d0
        jsr     win_ptr
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .kept
        tst.w   W_SUB(a0)
        bne     .next
.kept:  move.w  W_KIND(a0),(a1)+
        move.w  W_X(a0),(a1)+
        move.w  W_Y(a0),(a1)+
        move.w  W_W(a0),(a1)+
        move.w  W_H(a0),(a1)+
        move.l  W_SCROLL(a0),(a1)+
        move.b  W_SORT+1(a0),(a1)+              ; (a folder's order, in its view's upper byte)
        move.b  W_VIEW+1(a0),(a1)+
        move.w  d1,(a1)+
        move.l  a0,-(sp)
        lea     W_PATH(a0),a0
        moveq   #PATH_MAX/4-1,d0
.path:  move.l  (a0)+,(a1)+
        dbf     d0,.path
        move.l  (sp)+,a0
        cmp.w   #KIND_APP,W_KIND(a0)            ; an app: what it keeps (APP_KEEP), or nothing
        bne.s   .next
        move.l  W_APP(a0),a0
        move.l  APP_KEEP(a0),a0
        moveq   #APP_KEEPSIZE/4-1,d0
        cmp.l   #0,a0
        beq.s   .nokeep
.keep:  move.l  (a0)+,(a1)+
        dbf     d0,.keep
        bra.s   .next
.nokeep:
        clr.l   (a1)+
        dbf     d0,.nokeep
.next:  dbf     d3,.win
        rts

; Window D0 an app's while another of its windows is modal → D0 = that one's number (N clear), or
; −1 (N set)
modal_for:
        movem.l d1/a0-a2,-(sp)
        move.l  d0,d1
        jsr     win_ptr
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .none
        move.l  W_MAIN(a0),a1
        lea     wins,a2
        moveq   #0,d0
.each:  tst.w   W_FLAGS(a2)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a2)
        bne.s   .next
        tst.w   W_MODAL(a2)
        beq.s   .next
        tst.w   W_SHUT(a2)
        bne.s   .next
        cmp.l   W_MAIN(a2),a1
        bne.s   .next
        cmp.w   d1,d0
        beq.s   .next
        tst.l   d0                              ; (N clear)
        bra.s   .done
.next:  lea     W_SIZE(a2),a2
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .each
.none:  moveq   #-1,d0                          ; (N set)
.done:  movem.l (sp)+,d1/a0-a2
        rts

; Window A3 an app's first: its later windows closed, the app not asked
close_later:
        movem.l d0-d1/a0,-(sp)
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .done
        tst.w   W_SUB(a3)
        bne.s   .done
        lea     wins,a0
        moveq   #0,d1
.each:  tst.w   W_FLAGS(a0)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .next
        tst.w   W_SUB(a0)
        beq.s   .next
        cmp.l   W_MAIN(a0),a3
        bne.s   .next
        move.w  #1,app_told
        move.l  d1,d0
        jsr     close_window
.next:  lea     W_SIZE(a0),a0
        addq.w  #1,d1
        cmp.w   #MAX_WIN,d1
        blo.s   .each
.done:  movem.l (sp)+,d0-d1/a0
        rts

; → D1: the apps' later windows open (W_SUB)
later_windows:
        movem.l d0/a0,-(sp)
        moveq   #0,d1
        lea     wins,a0
        moveq   #MAX_WIN-1,d0
.each:  tst.w   W_FLAGS(a0)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .next
        tst.w   W_SUB(a0)
        beq.s   .next
        addq.w  #1,d1
.next:  lea     W_SIZE(a0),a0
        dbf     d0,.each
        movem.l (sp)+,d0/a0
        rts

; The file A0 (novaos.cfg, desktop.inf) read: D0 bit 0 its settings, bit 1 its windows (each folder
; read again) → Z clear if it was there
load_cfg:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  d0,d4
        lea     cfg_buf,a1
        move.l  #CFG_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #6,d0
        blt     .none
        lea     cfg_buf,a1
        moveq   #6,d2                           ; NOSA: with the look
        cmp.l   #"NOSA",(a1)
        beq.s   .four
        moveq   #5,d2                           ; NOS9: with the mixer
        cmp.l   #"NOS9",(a1)
        beq.s   .four
        moveq   #4,d2                           ; NOS8: with what apps keep
        cmp.l   #"NOS8",(a1)
        beq.s   .four
        moveq   #3,d2                           ; NOS7: with the Dock hiding or not
        cmp.l   #"NOS7",(a1)
        beq.s   .four
        moveq   #2,d2                           ; NOS6: with the Dock's favourites and windows
        cmp.l   #"NOS6",(a1)
        beq.s   .four
        moveq   #0,d2                           ; NOS5: with the screen's size
        cmp.l   #"NOS5",(a1)
        beq.s   .five
        cmp.l   #"NOS4",(a1)
        beq.s   .four
        cmp.l   #"NOS3",(a1)+                   ; (before the Control Panel)
        bne     .none
        move.w  (a1)+,d0
        btst    #0,d4
        beq     .wins
        move.w  d0,new_windows
        bra     .wins
.five:  moveq   #1,d2
.four:  addq.l  #4,a1
        move.w  (a1)+,d0
        btst    #0,d4
        beq.s   .nonew
        move.w  d0,new_windows
.nonew:
        ; the settings, each within its choices. The desktop's colours and the accent have, in their
        ; high bytes, those there were before the look brought its own
        btst    #0,d4
        beq.s   .nowas
        move.b  (a1),d0
        cmp.b   #THEMES,d0
        bhs.s   .waswrong
        move.b  d0,theme_was+1
.waswrong:
        move.b  2(a1),d0
        cmp.b   #8,d0
        bhs.s   .nowas
        move.b  d0,accent_was+1
.nowas: btst    #0,d4
        beq.s   .noway
        move.b  4(a1),d0                        ; (and in the double-click's how the menus are opened)
        cmp.b   #MENU_WAYS,d0
        bhs.s   .noway
        move.b  d0,menu_way+1
.noway: lea     theme,a0
        moveq   #THEMES+1,d1                    ; (the look's own the last)
        bsr     .setting
        lea     accent,a0
        moveq   #8,d1
        bsr     .setting
        lea     dclick,a0
        moveq   #3,d1
        bsr     .setting
        lea     tube,a0
        moveq   #TUBES,d1
        bsr     .setting
        lea     monitor,a0
        moveq   #MONITORS,d1
        bsr     .setting
        tst.w   d2
        beq.s   .noscreen
        addq.l  #2,a1                           ; (the screen's size: read at the start)
.noscreen:
        cmp.w   #3,d2                           ; NOS7: the Dock always there, or hiding
        blo.s   .nohide
        move.w  (a1)+,d0
        btst    #0,d4
        beq.s   .nohide
        move.w  d0,d1                           ; (and in its high byte the drives' settings)
        lsr.w   #8,d1
        and.b   #15,d1
        move.b  d1,disk_set
        and.w   #1,d0
        move.w  d0,dock_hide
.nohide:
        cmp.w   #6,d2                           ; NOSA: the look, a setting
        blo.s   .nolook
        btst    #0,d4
        bne.s   .takelook
        lea     LOOK_NAME(a1),a1
        bra.s   .nolook
.takelook:
        lea     look_name,a0
        moveq   #LOOK_NAME-1,d1
.look:  move.b  (a1)+,(a0)+
        dbf     d1,.look
        clr.b   look_name+LOOK_NAME-1
.nolook:
        cmp.w   #5,d2                           ; NOS9: the mixer, a setting
        blo.s   .nomix
        btst    #0,d4
        beq.s   .skipmix
        jsr     mix_load
        bra.s   .nomix
.skipmix:
        lea     MIX_CFG(a1),a1
.nomix:
        btst    #0,d4                           ; (the desktop's picture: a setting too)
        bne.s   .takepic
        lea     PATH_MAX(a1),a1
        bra.s   .dock
.takepic:
        lea     desk_pic,a0
        moveq   #PATH_MAX/4-1,d1
.pic:   move.l  (a1)+,(a0)+
        dbf     d1,.pic
        clr.b   desk_pic+PATH_MAX-1
.dock:  cmp.w   #2,d2                           ; NOS6 on: the Dock's favourites, a setting too
        blo.s   .wins
        moveq   #0,d0
        move.w  (a1)+,d0
        cmp.w   #DOCK_FAVS-1,d0
        bhi     .done
        btst    #0,d4
        bne.s   .takefavs
        mulu.w  #PATH_MAX,d0
        add.l   d0,a1
        bra.s   .wins
.takefavs:
        move.w  d0,dock_favs
        lea     dock_paths,a0
        mulu.w  #PATH_MAX/4,d0
        bra.s   .fnext
.fav:   move.l  (a1)+,(a0)+
.fnext: dbf     d0,.fav
.wins:  btst    #1,d4                           ; the windows, if wanted
        beq     .read
        move.w  (a1)+,d3
        cmp.w   #MAX_WIN,d3
        bhi     .done
        bra     .next
.win:   jsr     free_window
        bmi     .done
        jsr     win_ptr
        move.l  a0,a3
        move.w  #1,W_FLAGS(a3)
        move.w  (a1)+,W_KIND(a3)
        move.w  (a1)+,W_X(a3)
        move.w  (a1)+,W_Y(a3)
        move.w  (a1)+,W_W(a3)
        move.w  (a1)+,W_H(a3)
        move.l  (a1)+,W_SCROLL(a3)
        clr.b   W_SORT(a3)                      ; (a folder's order, in its view's upper byte)
        move.b  (a1)+,W_SORT+1(a3)
        clr.b   W_VIEW(a3)
        move.b  (a1)+,W_VIEW+1(a3)
        cmp.w   #2,d2                           ; NOS6 on: whether it is in the Dock
        blo.s   .shownwin
        move.w  (a1)+,W_MINI(a3)
.shownwin:
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_COUNT(a3)
        lea     W_PATH(a3),a0
        moveq   #PATH_MAX/4-1,d1
.path:  move.l  (a1)+,(a0)+
        dbf     d1,.path
        clr.b   W_PATH+PATH_MAX-1(a3)
        lea     keep_tmp,a0                     ; (nothing kept, unless it is there)
        moveq   #APP_KEEPSIZE/4-1,d1
.clear: clr.l   (a0)+
        dbf     d1,.clear
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: what it keeps (NOS8 on)
        bne.s   .nokeep
        cmp.w   #4,d2
        blo.s   .nokeep
        lea     keep_tmp,a0
        moveq   #APP_KEEPSIZE/4-1,d1
.keep:  move.l  (a1)+,(a0)+
        dbf     d1,.keep
.nokeep:
        cmp.w   #KIND_TEXT,W_KIND(a3)           ; a text (before the editor was an app): in the
        bne.s   .nottext                        ; app for texts, which keeps its path
        bsr     text_window
        bne     .gone
.nottext:
        cmp.w   #KIND_PANEL,W_KIND(a3)          ; the Control Panel: its size, whatever was kept
        bne.s   .notpanel
        move.w  #PANEL_W,W_W(a3)
        move.w  #PANEL_H,W_H(a3)
.notpanel:
        bsr     fit_window
        bra.s   .notgone
.gone:  clr.w   W_FLAGS(a3)
        bra     .next
.notgone:
        cmp.w   #KIND_PICTURE,W_KIND(a3)
        bne.s   .notpic
        jsr     load_picture
        beq     .front
        bra.s   .gone
.notpic:
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: loaded again, given what it kept, and
        bne.s   .notapp                         ; opened (EV_OPEN, D1 = 1)
        movem.l d0-d2,-(sp)                     ; (the window's number, and the file's version)
        move.l  W_W(a3),-(sp)                   ; (its size, as it was: one that is sized keeps it)
        bsr     load_app
        bne     .appgone
        bsr     app_flags
        btst    #0,d0
        beq.s   .fixed
        move.l  (sp),W_W(a3)
        bsr     fit_window
.fixed: addq.l  #4,sp
        bsr     put_keep
        moveq   #EV_OPEN,d0
        moveq   #1,d1
        move.l  #nos_info,d2
        bsr     app_event
        btst    #10,d0                          ; (another size asked for: APP_RESIZE)
        beq.s   .kept
        bsr     app_resize
.kept:  movem.l (sp)+,d0-d2
        bra     .front
.appgone:
        lea     16(sp),sp
        bra     .gone
.notapp:
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq     .gone
        cmp.w   #KIND_INFO,W_KIND(a3)           ; (Info: what it said is not kept)
        beq     .gone
        cmp.w   #KIND_MUSIC,W_KIND(a3)          ; (the player before it was an app)
        beq     .gone
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .front
        move.l  a3,a0
        jsr     load_folder                     ; a folder that is gone: no window
        bmi     .gone
        bsr     hist_start
.front: tst.w   W_MINI(a3)                      ; in the Dock: there, with its picture made small
        beq.s   .shownw
        move.w  #1,W_MINI(a3)
        lea     mini_order,a0
        move.w  mini_count,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,mini_count
        move.l  a3,a0
        jsr     render_window
        bsr     make_thumb
        bra.s   .next
.shownw:
        lea     zorder,a0
        move.w  zcount,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,zcount
.next:  dbf     d3,.win
.read:  moveq   #1,d0                           ; (Z clear: it was there)
        bra.s   .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; A setting from A1 into A0 if it is below D1 (and the settings are wanted)
.setting:
        move.w  (a1)+,d0
        and.w   #$FF,d0
        btst    #0,d4
        beq.s   .wrong
        cmp.w   d1,d0
        bhs.s   .wrong
        move.w  d0,(a0)
.wrong: rts

; Window A3 kept on the screen, whatever size the screen now is
fit_window:
        movem.l d0,-(sp)
        cmp.w   #MIN_W,W_W(a3)
        bge.s   .w0
        move.w  #MIN_W,W_W(a3)
.w0:    move.w  scr_w,d0
        cmp.w   W_W(a3),d0
        bge.s   .w1
        move.w  d0,W_W(a3)
.w1:    cmp.w   #MIN_H,W_H(a3)
        bge.s   .h0
        move.w  #MIN_H,W_H(a3)
.h0:    move.w  scr_h,d0
        sub.w   #MENU_H,d0
        cmp.w   W_H(a3),d0
        bge.s   .h1
        move.w  d0,W_H(a3)
.h1:    move.w  scr_w,d0
        sub.w   #60,d0
        cmp.w   W_X(a3),d0
        bge.s   .xx
        move.w  d0,W_X(a3)
.xx:     cmp.w   #MENU_H,W_Y(a3)
        bge.s   .y0
        move.w  #MENU_H,W_Y(a3)
.y0:    move.w  scr_h,d0
        sub.w   #TITLE_H,d0
        cmp.w   W_Y(a3),d0
        bge.s   .y1
        move.w  d0,W_Y(a3)
.y1:    movem.l (sp)+,d0
        rts
