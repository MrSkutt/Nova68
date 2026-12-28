; ════════════════════════════════════════════════════════════════════════
; The mouse
; ════════════════════════════════════════════════════════════════════════

handle_mouse:
        movem.l d0-d7/a0-a3,-(sp)
        lea     INP,a0
        bsr     mouse_place
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        move.w  INP_MOUSE_WHEEL(a0),d2
        beq.s   .nowheel
        bsr     wheel
.nowheel:
        move.w  INP_MOUSE_BTN(a0),d2            ; the right button: a menu of what is under it,
        lsr.w   #1,d2                           ; an item chosen as it is let go there
        and.w   #1,d2
        move.w  rbutton,d3
        move.w  d2,rbutton
        cmp.w   d2,d3
        beq.s   .rsame
        tst.w   d2
        beq.s   .rup
        tst.w   buttons                         ; (not while the left is held)
        bne.s   .rsame
        moveq   #2,d0
        bsr     context_press
        bra.s   .rsame
.rup:   cmp.w   #2,ctx_held
        bne.s   .rsame
        bsr     context_release
.rsame: move.w  mouse_x,d0
        move.w  mouse_y,d1
        move.w  INP_MOUSE_BTN(a0),d2
        and.w   #1,d2
        move.w  INP_MOUSE_PRESSED(a0),d4        ; (pressed since NovaOS last looked: read after the buttons)
        move.w  buttons,d3
        btst    #0,INP_MOUSE_CLICKS+1(a0)       ; a click too short to be seen (busy): pressed and
        beq.s   .seen                           ; let go again where the pointer is
        tst.w   d2
        bne.s   .seen
        tst.w   d3                              ; (the button held as far as NovaOS saw: let go first, so
        beq.s   .short                          ; that a quick double-click's second click is not lost
        clr.w   buttons                         ; while a large folder is drawn for the first)
        bsr     release
        move.w  mouse_x,d0
        move.w  mouse_y,d1
.short: move.w  #1,buttons
        bsr     press
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        clr.w   buttons
        bsr     release
        bra     .done
.seen:  move.w  d2,buttons
        ; held: dragging
        tst.w   d2
        beq.s   .up
        tst.w   d3
        beq.s   .fresh
        btst    #0,d4                           ; held, as it was, but pressed again since: let go in
        beq     .held                           ; between. A quick double-click's second click, pressed
        move.l  frame,d4                        ; while a large folder was drawn for the first (the turn
        subq.l  #1,d4                           ; before this one): let go, and pressed
        cmp.l   press_turn,d4
        bne     .held
        clr.w   buttons
        bsr     release
        move.w  #1,buttons
        move.w  mouse_x,d0
        move.w  mouse_y,d1
.fresh: btst    #1,INP_MODS+1(a0)               ; Ctrl+click: as the right button, as on the Mac
        beq.s   .left
        moveq   #1,d0
        bsr     context_press
        bra     .done
.left:  bsr     press
        bra     .done
.up:    tst.w   d3
        beq.s   .hover
        cmp.w   #1,ctx_held                     ; (a Ctrl+click's menu)
        bne.s   .lrel
        bsr     context_release
        bra.s   .hover
.lrel:  bsr     release
.hover: bsr     dock_hover_check                ; over the Dock: the name of the icon
        tst.w   menu_open                       ; a menu open: what is under the pointer
        bmi     .done
        bsr     sub_hover_check                 ; (in its submenu: that one's)
        beq     .done
        bsr     menu_item_at
        bsr     sub_follow                      ; (a submenu's item: it opens beside it)
        cmp.w   menu_hover,d0
        beq     .done
        move.w  d0,menu_hover
        bsr     render_menu
        st      dirty
        bra     .done
.held:  move.w  drag,d4
        cmp.w   #DRAG_VOLUME,d4
        bne.s   .notvolheld
        jsr     volume_at_pointer
        bra     .done
.notvolheld:
        cmp.w   #DRAG_DOCK,d4
        bne.s   .notdockheld
        bsr     dock_held
        bra     .done
.notdockheld:
        cmp.w   #DRAG_BAND,d4
        bne.s   .notband
        bsr     band_held
        bra     .done
.notband:
        cmp.w   #DRAG_APP,d4
        bne.s   .notapp
        bsr     app_drag
        bra     .done
.notapp:
        cmp.w   #DRAG_ICON,d4
        bne.s   .noticon
        bsr     icon_held
        bra     .done
.noticon:
        cmp.w   #DRAG_THUMB,d4
        beq.s   .bar
        cmp.w   #DRAG_PAGE,d4
        bne.s   .notbar
.bar:   bsr     bar_held
        bra     .done
.notbar:
        cmp.w   #DRAG_MOVE,d4
        bne.s   .notmove
        move.w  drag_win,d0
        bsr     win_ptr
        move.w  mouse_x,d1
        sub.w   drag_dx,d1
        move.w  mouse_y,d2
        sub.w   drag_dy,d2
        cmp.w   #MENU_H,d2                      ; the title bar stays on the screen
        bge.s   .ytop
        moveq   #MENU_H,d2
.ytop:  move.w  scr_h,d3
        sub.w   #TITLE_H,d3
        cmp.w   d3,d2
        ble.s   .ybot
        move.w  d3,d2
.ybot:  move.w  W_W(a0),d3
        neg.w   d3
        add.w   #60,d3
        cmp.w   d3,d1
        bge.s   .xl
        move.w  d3,d1
.xl:    move.w  scr_w,d3
        sub.w   #60,d3
        cmp.w   d3,d1
        ble.s   .xr
        move.w  d3,d1
.xr:    cmp.w   W_X(a0),d1
        bne.s   .moved
        cmp.w   W_Y(a0),d2
        beq     .done
.moved: move.w  d1,W_X(a0)
        move.w  d2,W_Y(a0)
        clr.w   W_ZOOMED(a0)
        st      dirty
        bra     .done
.notmove:
        cmp.w   #DRAG_SIZE,d4
        bne     .notsize
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  mouse_x,d1
        add.w   drag_dx,d1
        sub.w   W_X(a3),d1                      ; the new width
        cmp.w   #MIN_W,d1
        bge.s   .wmin
        move.w  #MIN_W,d1
.wmin:  move.w  scr_w,d2
        sub.w   W_X(a3),d2
        cmp.w   scr_w,d2                        ; (partly off the left: still no wider than the
        ble.s   .wscr                           ; screen, which its picture's memory holds)
        move.w  scr_w,d2
.wscr:  cmp.w   d2,d1
        ble.s   .wmax
        move.w  d2,d1
.wmax:  move.w  mouse_y,d2
        add.w   drag_dy,d2
        sub.w   W_Y(a3),d2
        cmp.w   #MIN_H,d2
        bge.s   .hmin
        move.w  #MIN_H,d2
.hmin:  move.w  scr_h,d3
        sub.w   W_Y(a3),d3
        cmp.w   d3,d2
        ble.s   .hmax
        move.w  d3,d2
.hmax:  cmp.w   W_W(a3),d1
        bne.s   .sized
        cmp.w   W_H(a3),d2
        beq     .done
.sized: move.w  d1,W_W(a3)
        move.w  d2,W_H(a3)
        clr.w   W_ZOOMED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notsize:
        cmp.w   #DRAG_ZOOM,d4
        bne.s   .notzoom
        move.w  drag_win,d0                     ; the zoom button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_zoom
        cmp.w   W_ZPRESSED(a3),d0
        beq     .done
        move.w  d0,W_ZPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notzoom:
        cmp.w   #DRAG_MIN,d4
        bne.s   .notminb
        move.w  drag_win,d0                     ; the minimize button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_min
        cmp.w   W_MPRESSED(a3),d0
        beq     .done
        move.w  d0,W_MPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notminb:
        cmp.w   #DRAG_BACK,d4
        bne.s   .notbackb
        move.w  drag_win,d0                     ; the back button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_back
        cmp.w   W_BPRESSED(a3),d0
        beq     .done
        move.w  d0,W_BPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notbackb:
        cmp.w   #DRAG_FWD,d4
        bne.s   .notfwdb
        move.w  drag_win,d0                     ; the forward button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_fwd
        cmp.w   W_FPRESSED(a3),d0
        beq     .done
        move.w  d0,W_FPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notfwdb:
        cmp.w   #DRAG_CLOSE,d4
        bne     .done
        move.w  drag_win,d0                     ; the button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_close
        cmp.w   W_PRESSED(a3),d0
        beq     .done
        move.w  d0,W_PRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

MIN_X           equ     27                      ; the minimize button
ZOOM_X          equ     45

; → D0 = 1 if the pointer is on window A3's minimize button, else 0
on_min: cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .no
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #MIN_X-2,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; → D0 = 1 if the pointer is on window A3's zoom button, else 0
on_zoom:
        cmp.w   #KIND_ABOUT,W_KIND(a3)          ; (the windows that have one: as it is drawn, windows.s)
        beq.s   .no
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq.s   .no
        cmp.w   #KIND_PANEL,W_KIND(a3)
        beq.s   .no
        bsr     fixed_app                       ; (an app's that keeps its size has none; one that is
        beq.s   .no                             ;   sized has)
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #ZOOM_X-2,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; Z set if window A3 is a folder below the drive's top (it has a back button)
has_back:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        tst.b   W_PATH(a3)
        beq.s   .no
        bsr     is_trash                        ; the Trash: nothing above it
        beq.s   .no
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    moveq   #1,d0
.done:  rts

; → D0 = 1 if the pointer is on window A3's back button, else 0
on_back:
        bsr     can_back
        bne.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #BACK_X,d0
        cmp.w   #P_BACK_W,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; → D0 = 1 if the pointer is on window A3's forward button (and it can go forward), else 0
on_fwd: bsr     can_fwd
        bne.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #BACK_X+18,d0
        cmp.w   #P_FWD_W,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; Z set if folder window A3 can go back: on its way, or up a folder
can_back:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done                           ; (not a folder: Z clear, no)
        tst.w   W_HN(a3)
        beq.s   .up
        tst.w   W_HI(a3)
        beq.s   .up
        cmp.w   d0,d0                           ; (Z set: yes)
.done:  rts
.up:    bra     has_back                        ; nothing before: up a folder, if there is one

; Z set if folder window A3 can go forward, where it went before going back
can_fwd:
        movem.l d0,-(sp)
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        move.w  W_HI(a3),d0
        addq.w  #1,d0
        cmp.w   W_HN(a3),d0
        blo.s   .yes
        moveq   #1,d0                           ; (Z clear)
        bra.s   .done
.yes:   cmp.w   d0,d0
.done:  movem.l (sp)+,d0
        rts

; Window A3's folder (W_PATH) where its way starts: back and forward forgotten
hist_start:
        movem.l d0/a0-a1,-(sp)
        move.w  #1,W_HN(a3)
        clr.w   W_HI(a3)
        lea     W_PATH(a3),a0
        lea     W_HIST(a3),a1
        moveq   #(PATH_MAX/4)-1,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
        movem.l (sp)+,d0/a0-a1
        rts

; Window A3 went to the folder it shows now (W_PATH): on its way after the one it was in, what was
; ahead of that forgotten (the oldest too, when the way is full)
hist_push:
        movem.l d0-d1/a0-a1,-(sp)
        move.w  W_HI(a3),d0
        addq.w  #1,d0
        cmp.w   #HIST_MAX,d0
        blo.s   .room
        lea     W_HIST(a3),a1                   ; full: each moved down one, the oldest gone
        lea     PATH_MAX(a1),a0
        move.w  #(((HIST_MAX-1)*PATH_MAX)/4)-1,d1
.down:  move.l  (a0)+,(a1)+
        dbf     d1,.down
        subq.w  #1,d0
.room:  move.w  d0,W_HI(a3)
        move.w  d0,d1
        addq.w  #1,d1
        move.w  d1,W_HN(a3)
        mulu.w  #PATH_MAX,d0
        lea     W_HIST(a3),a1
        add.l   d0,a1
        lea     W_PATH(a3),a0
        moveq   #(PATH_MAX/4)-1,d1
.cp:    move.l  (a0)+,(a1)+
        dbf     d1,.cp
        movem.l (sp)+,d0-d1/a0-a1
        rts

; Window A3 back where it was before; with nothing before, up a folder
go_back:
        movem.l d0,-(sp)
        tst.w   W_HN(a3)
        beq.s   .up
        move.w  W_HI(a3),d0
        beq.s   .up
        subq.w  #1,d0
        bsr     hist_show
        bra.s   .done
.up:    bsr     back_up
.done:  movem.l (sp)+,d0
        rts

; Window A3 back with nothing before it: up a folder, which goes before it on its way, so that back
; goes on up and forward comes down again (Enclosing Folder goes up as forward: after it)
back_up:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     has_back                        ; (the drive's top, the Trash: nothing above)
        bne.s   .done
        tst.w   W_HN(a3)
        bne.s   .onway
        bsr     hist_start
.onway: move.w  W_HN(a3),d0                     ; the way moved on one, its last gone if it is full
        cmp.w   #HIST_MAX,d0
        blo.s   .room
        moveq   #HIST_MAX-1,d0
.room:  move.w  d0,d1
        addq.w  #1,d1
        move.w  d1,W_HN(a3)
        clr.w   W_HI(a3)
        mulu.w  #PATH_MAX,d0
        lea     W_HIST(a3),a0
        add.l   d0,a0                           ; (from their end)
        lea     PATH_MAX(a0),a1
        lsr.l   #2,d0
        bra.s   .go
.move:  move.l  -(a0),-(a1)
.go:    dbf     d0,.move
        bsr     cut_path                        ; the folder above: first on it
        lea     W_PATH(a3),a0
        lea     W_HIST(a3),a1
        moveq   #(PATH_MAX/4)-1,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        st      cfg_dirty
        move.l  a3,a0
        bsr     load_folder
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Folder D0 of window A3's way taken off it (it is gone): those after it down one
hist_drop:
        movem.l d0-d1/a0-a1,-(sp)
        move.w  W_HN(a3),d1
        sub.w   d0,d1
        subq.w  #1,d1                           ; (those after it)
        bmi.s   .done
        cmp.w   W_HI(a3),d0                     ; before the one shown: that one down one too
        bhs.s   .after
        subq.w  #1,W_HI(a3)
.after: subq.w  #1,W_HN(a3)
        mulu.w  #PATH_MAX,d0
        lea     W_HIST(a3),a1
        add.l   d0,a1
        lea     PATH_MAX(a1),a0
        mulu.w  #PATH_MAX/4,d1
        bra.s   .go
.down:  move.l  (a0)+,(a1)+
.go:    dbf     d1,.down
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Window A3 forward again, where it went before it went back
go_fwd:
        movem.l d0,-(sp)
        move.w  W_HI(a3),d0
        addq.w  #1,d0
        cmp.w   W_HN(a3),d0
        bhs.s   .none
        bsr     hist_show
        bra.s   .done
.none:  bsr     beep
.done:  movem.l (sp)+,d0
        rts

; Window A3 shows the folder D0 on its way, and is there on it now; a folder that is gone: a beep
hist_show:
        movem.l d0-d1/a0-a1,-(sp)
        lea     W_PATH(a3),a0                   ; (where it is, should that one be gone)
        lea     hist_tmp,a1
        moveq   #(PATH_MAX/4)-1,d1
.keep:  move.l  (a0)+,(a1)+
        dbf     d1,.keep
        move.w  d0,d1
        mulu.w  #PATH_MAX,d1
        lea     W_HIST(a3),a0
        add.l   d1,a0
        lea     W_PATH(a3),a1
        moveq   #(PATH_MAX/4)-1,d1
.cp:    move.l  (a0)+,(a1)+
        dbf     d1,.cp
        move.l  a3,a0
        bsr     load_folder
        bpl.s   .there
        lea     hist_tmp,a0                     ; gone: where it was
        lea     W_PATH(a3),a1
        moveq   #(PATH_MAX/4)-1,d1
.back:  move.l  (a0)+,(a1)+
        dbf     d1,.back
        move.l  a3,a0
        bsr     load_folder
        bsr     beep
        bsr     hist_drop                       ; (off its way: the next press goes past it)
        bra.s   .shown
.there: move.w  d0,W_HI(a3)
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        st      cfg_dirty
.shown: move.l  a3,a0
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0-d1/a0-a1
        rts

; Window A3 shows the folder A0 instead (a path from the drive's top)
go_into:
        bsr     path_fits
        beq.s   .fits
        jmp     beep
.fits:  st      cfg_dirty
        movem.l d0/a0-a1,-(sp)
        tst.w   W_HN(a3)                        ; (on its way: where it was, if it has none yet)
        bne.s   .onway
        bsr     hist_start
.onway: lea     W_PATH(a3),a1
        moveq   #PATH_MAX-2,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        bsr     hist_push
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        move.l  a3,a0
        bsr     load_folder
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0/a0-a1
        rts

; Window A3 as large as the screen under the menu bar, or back to the size it had
toggle_zoom:
        st      cfg_dirty
        movem.l d0/a0,-(sp)
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq     .done
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq     .done
        cmp.w   #KIND_PANEL,W_KIND(a3)
        beq.s   .done
        bsr     fixed_app
        beq.s   .done
        tst.w   W_ZOOMED(a3)
        beq.s   .zoom
        move.w  W_SAVE(a3),W_X(a3)
        move.w  W_SAVE+2(a3),W_Y(a3)
        move.w  W_SAVE+4(a3),W_W(a3)
        move.w  W_SAVE+6(a3),W_H(a3)
        clr.w   W_ZOOMED(a3)
        bra.s   .shown
.zoom:  move.w  W_X(a3),W_SAVE(a3)
        move.w  W_Y(a3),W_SAVE+2(a3)
        move.w  W_W(a3),W_SAVE+4(a3)
        move.w  W_H(a3),W_SAVE+6(a3)
        clr.w   W_X(a3)
        move.w  #MENU_H,W_Y(a3)
        move.w  scr_w,W_W(a3)
        bsr     usable_bottom                   ; down to the Dock, unless it hides
        sub.w   #MENU_H,d0
        move.w  d0,W_H(a3)
        move.w  #1,W_ZOOMED(a3)
.shown: move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0
        rts

; → D0 = 1 if the pointer is on window A3's close button, else 0
on_close:
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #7,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; The button pressed at mouse_x, mouse_y
press:  movem.l d0-d7/a0-a3,-(sp)
        move.l  frame,press_turn                ; (the loop's turn it was pressed in)
        tst.w   edit_win                        ; a name being edited: a click on it goes on, any
        bmi.s   .noedit                         ; other ends it, the name kept
        bsr     in_edit_box
        beq     .done
        moveq   #1,d0
        bsr     stop_edit
.noedit:
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        ; a menu open: an item does its work, anywhere else closes it
        tst.w   menu_open
        bmi     .nomenu
        cmp.w   #MENU_H,d1
        bge.s   .inmenu
        bsr     menu_title_at
        cmp.w   menu_open,d0
        beq.s   .shut
        tst.w   d0
        bmi.s   .shut
        bsr     open_menu
        bra     .done
.inmenu:
        bsr     in_sub                          ; in the submenu: its item
        bne.s   .main
        bsr     sub_item_at
        bra.s   .notvolume
.main:  bsr     menu_item_at
        cmp.w   #MENU_SUB,d1                    ; a submenu's own item: it stays open
        beq     .done
        cmp.w   #ACT_VOLUME,d1                  ; the volume's slider: set, and held
        bne.s   .notvolume
        jsr     volume_at_pointer
        move.w  #DRAG_VOLUME,drag
        bra     .done
.notvolume:
        move.w  d1,d2
        move.w  menu_open,d3
        moveq   #-1,d0
        bsr     open_menu
        tst.w   d2
        beq     .done
        move.w  d2,d0
        cmp.w   #APP_SLOT,d3                    ; one of the app's menus: its item given to it
        blo.s   .action
        cmp.w   #MENUS,d3                       ; (and one it asked for at the pointer)
        blo.s   .appmenu
        tst.w   ctx_app
        bne.s   .appmenu
.action:
        bsr     do_action
        bra     .done
.appmenu:
        bsr     app_menu_event
        bra     .done
.shut:  moveq   #-1,d0
        bsr     open_menu
        bra     .done
.nomenu:
        cmp.w   #MENU_H,d1
        bge.s   .below
        jsr     speaker_at                      ; the speaker: the volume's menu
        bne.s   .notspeaker
        jsr     open_volume
        bra     .done
.notspeaker:
        bsr     menu_title_at
        tst.w   d0
        bmi     .done
        bsr     open_menu
        bra     .done
.below: bsr     dock_item_at                    ; the Dock: its icon pressed, opened when let go
        tst.w   d1
        beq.s   .notdock
        move.w  d0,dock_press
        clr.w   dock_moved
        move.w  #DRAG_DOCK,drag
        bsr     render_dock
        st      dirty
        bra     .done
.notdock:
        bsr     window_at                       ; → D0, the window, or −1
        bmi     .desktop
        move.w  d0,d7
        bsr     modal_for                       ; (another of its app's windows waited for: that one)
        bmi.s   .free
        bsr     to_front
        bsr     beep
        bra     .done
.free:  move.w  d7,d0
        bsr     to_front
        bsr     win_ptr
        move.l  a0,a3
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  mouse_y,d1
        sub.w   W_Y(a3),d1
        cmp.w   #TITLE_H,d1
        bge     .notitle
        bsr     on_close
        tst.w   d0
        beq.s   .notclose
        move.w  #DRAG_CLOSE,drag
        move.w  d7,drag_win
        move.w  #1,W_PRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notclose:
        bsr     on_min
        tst.w   d0
        beq.s   .notmin
        move.w  #DRAG_MIN,drag
        move.w  d7,drag_win
        move.w  #1,W_MPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notmin:
        bsr     on_zoom
        tst.w   d0
        beq.s   .title
        move.w  #DRAG_ZOOM,drag
        move.w  d7,drag_win
        move.w  #1,W_ZPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.title: bsr     on_back
        tst.w   d0
        beq.s   .notback
        move.w  #DRAG_BACK,drag
        move.w  d7,drag_win
        move.w  #1,W_BPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notback:
        bsr     on_fwd
        tst.w   d0
        beq.s   .notfwd
        move.w  #DRAG_FWD,drag
        move.w  d7,drag_win
        move.w  #1,W_FPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notfwd:
        move.w  d7,d0                           ; a double-click on the title: zoom
        swap    d0
        move.w  #$7FFF,d0
        bsr     clicked
        bne.s   .move
        bsr     toggle_zoom
        bra     .done
.move:  move.w  #DRAG_MOVE,drag
        move.w  d7,drag_win
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  d0,drag_dx
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        move.w  d0,drag_dy
        bra     .done
.notitle:
        cmp.w   #KIND_PANEL,W_KIND(a3)          ; the Control Panel: its settings
        bne.s   .notpanel
        bsr     panel_press
        bra     .done
.notpanel:
        cmp.w   #KIND_ALERT,W_KIND(a3)          ; Empty Trash: its two buttons
        bne.s   .notalert
        bsr     alert_press
        bra     .done
.notalert:
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        bne.s   .corner
        movem.w d0-d1,-(sp)                     ; the About box: OK closes it
        bsr     ok_button
        movem.w (sp)+,d4-d5
        sub.w   d0,d4
        bmi     .done
        cmp.w   d2,d4
        bge     .done
        sub.w   d1,d5
        bmi     .done
        cmp.w   d3,d5
        bge     .done
        move.w  d7,d0
        bsr     close_window
        bra     .done
.corner:
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: all of its contents its own, but the
        bne.s   .notappw                        ; corner of one that is sized
        bsr     fixed_app
        beq.s   .appin
        move.w  W_W(a3),d2
        sub.w   d0,d2
        cmp.w   #GRIP,d2
        bgt.s   .appin
        move.w  W_H(a3),d3
        sub.w   d1,d3
        cmp.w   #GRIP,d3
        ble.s   .notappw
.appin: bsr     app_press
        beq     .done
.notappw:
        move.w  W_W(a3),d2                      ; the sizing corner
        sub.w   d0,d2
        cmp.w   #GRIP,d2
        bgt.s   .content
        move.w  W_H(a3),d3
        sub.w   d1,d3
        cmp.w   #GRIP,d3
        bgt.s   .content
        move.w  #DRAG_SIZE,drag
        move.w  d7,drag_win
        move.w  d2,drag_dx
        move.w  d3,drag_dy
        bra     .done
.content:
        bsr     bar_press
        bne     .done
        bsr     head_press                      ; (a list's header: in that column's order)
        beq     .done
        bsr     entry_at
        move.w  d0,d6
        bmi.s   .plain
        move.w  INP+INP_MODS,d1                 ; Shift: from the one chosen to this; Cmd: this one too, or not
        btst    #0,d1
        bne     .range
        btst    #3,d1
        bne     .toggle
.plain: move.w  W_SEL(a3),d5                    ; (chosen before)
        move.w  d6,d7                           ; one of those chosen: they stay chosen (to be dragged),
        bsr     is_chosen                       ; this one W_SEL
        bne.s   .alone
        tst.w   d6
        bmi.s   .alone
        move.w  W_SEL(a3),d0
        bsr     set_mark
        move.w  d6,d0
        moveq   #0,d1
        bsr     put_mark
        bra.s   .picked
.alone:
        bsr     clear_marks
.picked:
        bsr     my_number                       ; (D7 the window's number again)
        cmp.w   W_SEL(a3),d6
        beq.s   .same
        move.w  d6,W_SEL(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.same:  tst.w   d6
        bpl.s   .onicon
        cmp.w   #KIND_FOLDER,W_KIND(a3)         ; no icon there: a band, to choose those it takes in
        bne     .nodouble
        move.w  #DRAG_BAND,drag
        move.w  d7,drag_win
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  d0,band_x
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        add.w   W_SCROLL+2(a3),d0
        move.w  d0,band_y
        move.l  #-1,band_last
        bra     .nodouble
.onicon:
        move.w  #DRAG_ICON,drag                 ; it may be dragged from here
        move.w  d7,drag_win
        move.w  d6,drag_entry
        move.w  mouse_x,press_x
        move.w  mouse_y,press_y
        clr.w   dragging
        move.w  d7,d0                           ; a double-click on it opens it
        swap    d0
        move.w  d6,d0
        bsr     clicked
        bne.s   .single
        clr.l   edit_pending
        clr.w   drag
        move.w  d6,d0
        bsr     open_entry
        bra     .nodouble
.single:
        cmp.w   d5,d6                           ; chosen already, and on its name: renamed in a moment
        bne     .nodouble
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .nodouble
        bsr     on_name
        bne     .nodouble
        move.l  frame,d0
        add.l   double_time,d0
        addq.l  #2,d0
        move.l  d0,edit_pending
        move.w  d7,edit_pend_win
        move.w  d6,edit_pend_entry
        bra.s   .nodouble
.range: move.w  W_SEL(a3),d0                    ; Shift: all from the one chosen to this one
        bpl.s   .from
        move.w  d6,W_SEL(a3)
        bra.s   .marked
.from:  move.w  d6,d1
        bsr     mark_range
        bra.s   .marked
.toggle:
        move.w  d6,d7                           ; Cmd: this one chosen too, or no longer
        bsr     is_chosen
        bne.s   .add
        cmp.w   W_SEL(a3),d6
        bne.s   .unmark
        bsr     first_mark                      ; (W_SEL no longer: another chosen one is, if any)
        move.w  d0,W_SEL(a3)
        bmi.s   .marked
        moveq   #0,d1
        bsr     put_mark
        bra.s   .marked
.unmark:
        move.w  d6,d0
        moveq   #0,d1
        bsr     put_mark
        bra.s   .marked
.add:   tst.w   W_SEL(a3)
        bpl.s   .more
        move.w  d6,W_SEL(a3)
        bra.s   .marked
.more:  move.w  d6,d0
        bsr     set_mark
.marked:
        bsr     my_number                       ; → D7
        move.l  a3,a0
        bsr     render_window
        st      dirty
.nodouble:
        tst.w   desk_sel
        beq     .done
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
        bra     .done
.desktop:
        bsr     desk_at                         ; the drive or the Trash?
        tst.w   d0
        beq.s   .nodrive
        move.w  d0,d2
        cmp.w   desk_sel,d0
        beq.s   .chosen
        move.w  d0,desk_sel
        bsr     render_desktop
        st      dirty
.chosen:
        move.l  #$FFFF0000,d0                   ; a double-click opens it
        add.w   d2,d0
        bsr     clicked
        bne     .done
        move.w  d2,d0
        bsr     open_desk
        bra     .done
.nodrive:
        tst.w   desk_sel
        beq     .done
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The right button (D0 = 2), or a Ctrl+click (1), pressed: what is under the pointer chosen, and a
; menu of what may be done with it opened there. Let go on an item, it is done; let go where it was
; pressed, the menu stays, an item clicked as in any menu.
context_press:
        movem.l d0-d7/a0-a3,-(sp)
        move.w  d0,d6
        clr.w   ctx_app
        tst.w   menu_open                       ; a menu open: shut first
        bmi.s   .nomenu
        moveq   #-1,d0
        bsr     open_menu
.nomenu:
        clr.w   ctx_held
        tst.w   edit_win                        ; a name being edited: kept
        bmi.s   .noedit
        moveq   #1,d0
        bsr     stop_edit
.noedit:
        cmp.w   #MENU_H,mouse_y                 ; on the bar: nothing
        blt     .done
        bsr     dock_item_at                    ; the Dock: its icon's menu
        tst.w   d1
        beq.s   .notdock
        tst.w   d0
        bmi     .done
        move.w  d0,dock_sel
        move.w  #1,dock_menu                    ; (out while its menu is open)
        lea     dock_kind,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        add.w   d1,d1
        add.w   d1,d1
        lea     ctx_dock,a1
        move.l  (a1,d1.w),a1
        bra     .show
.notdock:
        bsr     window_at                       ; → D0, the window, or −1
        bmi     .desktop
        move.w  d0,d7
        bsr     to_front
        bsr     win_ptr
        move.l  a0,a3
        tst.w   desk_sel                        ; nothing on the desktop chosen now
        beq.s   .nodesk
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
.nodesk:
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  mouse_y,d1
        sub.w   W_Y(a3),d1
        move.w  W_KIND(a3),d2
        lea     ctx_window,a1
        cmp.w   #KIND_ALERT,d2                  ; asked something: only its buttons
        beq     .done
        cmp.w   #KIND_ABOUT,d2
        beq     .done
        cmp.w   #TITLE_H,d1                     ; the title bar: Close
        blt     .show
        cmp.w   #KIND_APP,d2                    ; an app that takes the right button (APPF_RIGHT):
        bne.s   .notapp                         ; the press its own, a menu if it asks for one
        move.l  d0,d4
        bsr     app_flags
        exg     d0,d4
        btst    #3,d4
        beq     .show
        bsr     app_rpress
        bra     .done
.notapp:
        cmp.w   #KIND_FOLDER,d2
        bne     .show
        bsr     entry_at                        ; a folder: the icon under the pointer chosen
        move.w  d0,d5
        cmp.w   W_SEL(a3),d5
        beq.s   .same
        move.w  d5,W_SEL(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.same:  lea     ctx_space,a1                    ; nothing there: the folder's
        tst.w   d5
        bmi.s   .show
        move.w  d5,d0
        bsr     entry_path                      ; → D1, its icon: what may be done with it
        lea     ctx_icons,a1
        add.w   d1,d1
        add.w   d1,d1
        move.l  (a1,d1.w),a1
        bra.s   .show
.desktop:
        bsr     desk_at                         ; the drive (1), the Trash (2), or neither (0)
        cmp.w   desk_sel,d0
        beq.s   .dsame
        move.w  d0,desk_sel
        bsr     render_desktop
        st      dirty
.dsame: lea     ctx_desk,a1
        tst.w   d0
        beq.s   .show
        lea     ctx_drive,a1
.show:  move.l  a1,ctx_items
        move.w  d6,ctx_held
        move.w  mouse_x,ctx_px                  ; (where its button went down)
        move.w  mouse_y,ctx_py
        move.w  mouse_x,ctx_at_x                ; at the pointer, as narrow as it may be
        move.w  mouse_y,ctx_at_y
        clr.w   ctx_flip
        clr.w   ctx_minw
        moveq   #MENUS,d0
        bsr     open_menu
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The button that opened a menu at the pointer let go: on one of its items, that is done
context_release:
        movem.l d0-d2,-(sp)
        clr.w   ctx_held
        tst.w   menu_open
        bmi.s   .done
        move.w  mouse_x,d0                      ; let go where it went down (a click, not a drag to an
        sub.w   ctx_px,d0                       ;   item): the menu stays, though with no room under or
        bpl.s   .dx                             ;   over the pointer it has opened on top of it, and
        neg.w   d0                              ;   one of its items is there
.dx:    cmp.w   #3,d0
        bhs.s   .moved
        move.w  mouse_y,d0
        sub.w   ctx_py,d0
        bpl.s   .dy
        neg.w   d0
.dy:    cmp.w   #3,d0
        blo.s   .done
.moved: move.w  mouse_x,d0
        move.w  mouse_y,d1
        bsr     in_sub                          ; (in its submenu: that one's item)
        bne.s   .main
        bsr     sub_item_at
        bra.s   .item
.main:  bsr     menu_item_at                    ; → D0 the item, D1 its action
        cmp.w   #MENU_SUB,d1
        beq.s   .done
.item:  tst.w   d0
        bmi.s   .done
        move.w  d1,d2
        beq.s   .done
        moveq   #-1,d0
        bsr     open_menu
        move.w  d2,d0
        tst.w   ctx_app                         ; (an app's menu: its item given to it)
        bne.s   .app
        bsr     do_action
        bra.s   .done
.app:   bsr     app_menu_event
.done:  movem.l (sp)+,d0-d2
        rts

; ── More than one chosen: W_SEL, and the window's marks ─────────────────

; Z set if entry D7 of window A3 is chosen: W_SEL, or marked
is_chosen:
        cmp.w   W_SEL(a3),d7
        beq.s   .done
        movem.l d0-d1/a0,-(sp)
        move.w  d7,d0
        bmi.s   .no
        cmp.w   #MAX_ENTRIES,d0
        bhs.s   .no
        move.w  d0,d1
        lsr.w   #3,d1
        and.w   #7,d0
        lea     W_MARK(a3),a0
        btst    d0,(a0,d1.w)
        beq.s   .no
        cmp.w   d0,d0                           ; (Z set)
        bra.s   .out
.no:    moveq   #1,d0                           ; (Z clear)
.out:   movem.l (sp)+,d0-d1/a0
.done:  rts

; Entry D0 of window A3 marked (D1 = 1), or not (D1 = 0); set_mark marks it
set_mark:
        move.l  d1,-(sp)
        moveq   #1,d1
        bsr.s   put_mark
        move.l  (sp)+,d1
        rts
put_mark:
        movem.l d0/d2/a0,-(sp)
        tst.w   d0
        bmi.s   .done
        cmp.w   #MAX_ENTRIES,d0
        bhs.s   .done
        move.w  d0,d2
        lsr.w   #3,d2
        and.w   #7,d0
        lea     W_MARK(a3),a0
        bclr    d0,(a0,d2.w)
        tst.w   d1
        beq.s   .done
        bset    d0,(a0,d2.w)
.done:  movem.l (sp)+,d0/d2/a0
        rts

; Entries D0 to D1 (either first) of window A3 marked
mark_range:
        movem.l d0-d1,-(sp)
        cmp.w   d0,d1
        bge.s   .up
        exg     d0,d1
.up:    bsr.s   set_mark
        addq.w  #1,d0
        cmp.w   d1,d0
        ble.s   .up
        movem.l (sp)+,d0-d1
        rts

; Window A3's marks cleared: only W_SEL chosen
clear_marks:
        movem.l d0/a0,-(sp)
        lea     W_MARK(a3),a0
        moveq   #(MAX_ENTRIES/32)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        movem.l (sp)+,d0/a0
        rts

; → D0 = window A3's first marked entry, or −1 (N set)
first_mark:
        movem.l d1/a0,-(sp)
        lea     W_MARK(a3),a0
        moveq   #0,d0
.find:  cmp.w   W_COUNT(a3),d0
        bhs.s   .none
        move.w  d0,d1
        lsr.w   #3,d1
        btst    d0,(a0,d1.w)                    ; (btst on memory takes the bit number modulo 8)
        bne.s   .found
        addq.w  #1,d0
        bra.s   .find
.none:  moveq   #-1,d0
        bra.s   .done
.found: tst.w   d0
.done:  movem.l (sp)+,d1/a0
        rts

; The band held (DRAG_BAND): from where it was pressed to the pointer (within the contents), those
; icons or rows it takes in chosen, and it drawn over them
band_held:
        movem.l d0-d7/a0/a3,-(sp)
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq     .done
        bsr     content_box                     ; the pointer, within the contents
        move.w  mouse_x,d4
        sub.w   W_X(a3),d4
        cmp.w   d0,d4
        bge.s   .x0
        move.w  d0,d4
.x0:    move.w  d0,d6
        add.w   d2,d6
        subq.w  #1,d6
        cmp.w   d6,d4
        ble.s   .x1
        move.w  d6,d4
.x1:    move.w  mouse_y,d5
        sub.w   W_Y(a3),d5
        cmp.w   d1,d5
        bge.s   .y0
        move.w  d1,d5
.y0:    move.w  d1,d6
        add.w   d3,d6
        subq.w  #1,d6
        cmp.w   d6,d5
        ble.s   .y1
        move.w  d6,d5
.y1:    add.w   W_SCROLL+2(a3),d5               ; (in all the contents, as band_y)
        move.w  d4,d0                           ; as it was: nothing to do
        swap    d0
        move.w  d5,d0
        cmp.l   band_last,d0
        beq     .done
        move.l  d0,band_last
        move.w  band_x,d6                       ; the band: left, top, right, bottom
        cmp.w   d4,d6
        bge.s   .xs
        exg     d4,d6
.xs:    move.w  band_y,d7
        cmp.w   d5,d7
        bge.s   .ys
        exg     d5,d7
.ys:    movem.w d4-d7,band_box
        bsr     clear_marks                     ; those in it chosen, the first W_SEL
        move.w  #-1,W_SEL(a3)
        moveq   #0,d7
.entry: cmp.w   W_COUNT(a3),d7
        bhs     .marked
        bsr     cell_place                      ; → D0, D1
        add.w   W_SCROLL+2(a3),d1
        move.w  #CELL_W,d2
        move.w  #CELL_H-8,d3
        tst.w   W_VIEW(a3)
        beq.s   .size
        movem.l d0-d1,-(sp)                     ; a list: its row, the contents' width
        bsr     content_box
        move.w  d2,d4
        movem.l (sp)+,d0-d1
        move.w  d4,d2
        moveq   #LIST_ROW,d3
.size:  cmp.w   band_box+4,d0                   ; within the band?
        bgt.s   .next
        move.w  d0,d4
        add.w   d2,d4
        cmp.w   band_box,d4
        blt.s   .next
        cmp.w   band_box+6,d1
        bgt.s   .next
        move.w  d1,d4
        add.w   d3,d4
        cmp.w   band_box+2,d4
        blt.s   .next
        move.w  d7,d0
        bsr     set_mark
        tst.w   W_SEL(a3)
        bpl.s   .next
        move.w  d7,W_SEL(a3)
.next:  addq.w  #1,d7
        bra     .entry
.marked:
        move.l  a3,a0
        bsr     render_window
        bsr     content_box                     ; the band over it, cut to the contents
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        move.w  W_SCROLL+2(a3),d6
        move.w  band_box,d0
        move.w  band_box+2,d1
        sub.w   d6,d1
        move.w  band_box+4,d2
        sub.w   d0,d2
        addq.w  #1,d2
        moveq   #1,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect                       ; its top …
        move.w  band_box+6,d1
        sub.w   d6,d1
        bsr     fill_rect                       ; … its bottom …
        move.w  band_box+2,d1
        sub.w   d6,d1
        move.w  band_box+6,d3
        sub.w   band_box+2,d3
        addq.w  #1,d3
        moveq   #1,d2
        bsr     fill_rect                       ; … its left …
        move.w  band_box+4,d0
        bsr     fill_rect                       ; … and its right
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0/a3
        rts

; Z set if entry D7 of window A3 has been cut (Cmd+X) and not yet pasted
is_cut: movem.l d0-d1/a0-a1,-(sp)
        tst.w   fclip_has
        beq.s   .no
        tst.w   fclip_move
        beq.s   .no
        move.w  d7,d0                           ; its path, as the list of those cut has it
        bsr     entry_name
        move.l  a0,-(sp)
        lea     cut_buf,a1
        bsr     win_dir
        move.l  (sp)+,a0
        bsr     copy_str
        moveq   #0,d1
.each:  cmp.w   clip_list,d1
        bhs.s   .no
        move.w  d1,d0
        mulu.w  #FL_ITEM,d0
        lea     clip_list+2,a0
        add.l   d0,a0
        lea     cut_buf,a1
        bsr     same_text
        beq.s   .yes
        addq.w  #1,d1
        bra.s   .each
.no:    moveq   #1,d0                           ; (Z clear)
.yes:   movem.l (sp)+,d0-d1/a0-a1               ; (the flags kept)
        rts

; D0, D1, D2 × D3 on the canvas faded: every other pixel the window's white (a file cut)
fade_rect:
        movem.l d0-d7/a0,-(sp)
        move.w  d1,d5                           ; the row
        add.w   d1,d3                           ; (the bottom)
        add.w   d0,d2                           ; (the right)
.row:   cmp.w   d3,d5
        bge.s   .done
        cmp.w   clip_y0,d5
        blt.s   .nextrow
        cmp.w   clip_y1,d5
        bge.s   .done
        move.l  cv_buf,a0
        moveq   #0,d6
        move.w  d5,d6
        mulu.w  cv_stride,d6
        add.l   d6,a0
        move.w  d0,d4                           ; every other pixel, the next row the others
        move.w  d5,d6
        eor.w   d4,d6
        btst    #0,d6
        beq.s   .col
        addq.w  #1,d4
.col:   cmp.w   d2,d4
        bge.s   .nextrow
        cmp.w   clip_x0,d4
        blt.s   .skip
        cmp.w   clip_x1,d4
        bge.s   .nextrow
        move.b  #C_WHITE,(a0,d4.w)
.skip:  addq.w  #2,d4
        bra.s   .col
.nextrow:
        addq.w  #1,d5
        bra.s   .row
.done:  movem.l (sp)+,d0-d7/a0
        rts

; Into the list A1: window A3's entry D0 alone, or (D0 −1, or D0 one of them) all those chosen
gather:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  a1,a2
        clr.w   (a2)
        move.w  d0,d6
        bmi.s   .all
        move.w  d6,d7
        bsr     is_chosen
        beq.s   .all
        bsr.s   .one
        bra.s   .done
.all:   moveq   #0,d7
.next:  cmp.w   W_COUNT(a3),d7
        bhs.s   .done
        bsr     is_chosen
        bne.s   .skip
        move.w  d7,d6
        bsr.s   .one
.skip:  addq.w  #1,d7
        bra.s   .next
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts
.one:   move.w  (a2),d1                         ; entry D6 at the list's end, as entry_source makes it
        cmp.w   #FL_MAX,d1
        bhs.s   .full
        move.w  d6,d0
        bsr     entry_source                    ; → src_buf, name_buf, D3
        mulu.w  #FL_ITEM,d1
        lea     2(a2,d1.l),a1
        move.l  a1,-(sp)
        lea     src_buf,a0
        bsr     copy_str
        move.l  (sp),a1
        lea     FL_NAME(a1),a1
        lea     name_buf,a0
        bsr     copy_str
        move.l  (sp)+,a1
        move.w  d3,FL_DIR(a1)
        addq.w  #1,(a2)
.full:  rts

; The list A1's file D0 → src_buf, name_buf and D3 (1 a folder), as entry_source makes them
take:
        movem.l d0/a0-a2,-(sp)
        mulu.w  #FL_ITEM,d0
        lea     2(a1,d0.l),a2
        move.l  a2,a0
        lea     src_buf,a1
        bsr     copy_str
        lea     FL_NAME(a2),a0
        lea     name_buf,a1
        bsr     copy_str
        move.w  FL_DIR(a2),d3
        movem.l (sp)+,d0/a0-a2
        rts

; A click on D0 (what it hit) → Z set if it is the second of a double-click
clicked:
        movem.l d1,-(sp)
        move.l  frame,d1
        sub.l   click_time,d1
        cmp.l   click_target,d0
        bne.s   .first
        cmp.l   double_time,d1
        bhi.s   .first
        move.l  #-1,click_target                ; (a third click starts again)
        moveq   #0,d1
        bra.s   .done
.first: move.l  d0,click_target
        move.l  frame,click_time
        moveq   #1,d1
.done:  movem.l (sp)+,d1
        rts

; The button let go
release:
        movem.l d0-d1/a0/a3,-(sp)
        cmp.w   #DRAG_BAND,drag                 ; a band let go: those in it stay chosen, it goes
        bne.s   .notband
        move.w  drag_win,d0
        bsr     win_ptr
        tst.w   W_FLAGS(a0)
        beq     .end
        bsr     render_window
        st      dirty
        bra     .end
.notband:
        cmp.w   #DRAG_ICON,drag                 ; an icon let go: where it went
        bne.s   .noticon
        tst.w   dragging
        bne.s   .dropped
        move.w  drag_win,d0                     ; not dragged: the one pressed alone chosen
        bsr     win_ptr
        move.l  a0,a3
        bsr     first_mark
        bmi     .end
        bsr     clear_marks
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .end
.dropped:
        bsr     drop_icon
        bra     .end
.noticon:
        cmp.w   #DRAG_BACK,drag                 ; the back button let go on it: back
        bne.s   .notback
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_BPRESSED(a3)
        bsr     on_back
        tst.w   d0
        beq     .stay
        bsr     go_back
        bra     .end
.notback:
        cmp.w   #DRAG_FWD,drag                  ; the forward button: forward
        bne.s   .notfwd
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_FPRESSED(a3)
        bsr     on_fwd
        tst.w   d0
        beq     .stay
        bsr     go_fwd
        bra     .end
.notfwd:
        cmp.w   #DRAG_ZOOM,drag
        bne.s   .notzoom
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_ZPRESSED(a3)
        bsr     on_zoom
        tst.w   d0
        beq.s   .stay
        bsr     toggle_zoom
        bra     .end
.notzoom:
        cmp.w   #DRAG_MIN,drag                  ; the minimize button let go on it: into the Dock
        bne.s   .notmin
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_MPRESSED(a3)
        bsr     on_min
        tst.w   d0
        beq     .stay
        move.w  drag_win,d0
        bsr     minimize
        bra     .end
.notmin:
        cmp.w   #DRAG_DOCK,drag                 ; the Dock's icon let go on it: opened
        bne.s   .notdock
        bsr     dock_release
        bra     .end
.notdock:
        cmp.w   #DRAG_CLOSE,drag
        bne     .end
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_PRESSED(a3)
        bsr     on_close
        tst.w   d0
        beq.s   .stay
        move.w  drag_win,d0
        bsr     ask_close
        bra.s   .end
.stay:  move.l  a3,a0
        bsr     render_window
        st      dirty
.end:   tst.w   drag                            ; (a window moved or sized: kept)
        beq.s   .nodrag
        st      cfg_dirty
.nodrag:
        clr.w   drag
        movem.l (sp)+,d0-d1/a0/a3
        rts

; The window at mouse_x, mouse_y → D0 (N clear), or −1 (N set)
window_at:
        movem.l d1-d3/a0-a1,-(sp)
        lea     zorder,a1
        move.w  zcount,d3
        subq.w  #1,d3
        bmi.s   .none
.win:   moveq   #0,d0
        move.b  (a1,d3.w),d0
        bsr     win_ptr
        move.w  mouse_x,d1
        sub.w   W_X(a0),d1
        bmi.s   .next
        cmp.w   W_W(a0),d1
        bge.s   .next
        move.w  mouse_y,d1
        sub.w   W_Y(a0),d1
        bmi.s   .next
        cmp.w   W_H(a0),d1
        bge.s   .next
        tst.l   d0
        bra.s   .done
.next:  dbf     d3,.win
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        rts

; The wheel turned D2 steps over the pointer's window: its contents scroll
wheel:  movem.l d0-d3/a0/a3,-(sp)
        bsr     window_at
        bmi     .done
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: told (EV_SCROLL, D1 > 0 down, D2, D3 the
        bne.s   .notapp                         ; pointer in its contents)
        moveq   #0,d1
        sub.w   d2,d1
        ext.l   d1
        move.w  mouse_x,d2
        sub.w   W_X(a3),d2
        subq.w  #1,d2
        ext.l   d2
        moveq   #0,d3
        move.w  mouse_y,d3
        sub.w   W_Y(a3),d3
        sub.w   #TITLE_H,d3
        ext.l   d3
        moveq   #EV_SCROLL,d0
        bsr     app_event
        bsr     app_answer
        bra     .done
.notapp:
        moveq   #-24,d0                         ; a folder: 24 pixels a step
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        muls.w  d0,d2
        move.l  W_SCROLL(a3),d0
        ext.l   d2
        add.l   d2,W_SCROLL(a3)
        bsr     clamp_scroll
        cmp.l   W_SCROLL(a3),d0
        beq.s   .done
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts
