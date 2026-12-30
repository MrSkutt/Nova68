; ════════════════════════════════════════════════════════════════════════
; The CPU's time, and NovaOS's information for apps (NI_…, in nova68.i)
; ════════════════════════════════════════════════════════════════════════

; → D0: now, in the beam's pixels (the frames since the machine started × the screen's pixels,
; and where the beam is in this one): the difference of two is a time
beam_clock:
        movem.l d1-d2,-(sp)
.again: move.l  SYS+SYS_FRAME_COUNT,d2
        move.l  VID+VID_BEAM,d1                 ; its line << 16 | where on it
        moveq   #0,d0
        swap    d1
        move.w  d1,d0
        mulu.w  scr_w,d0
        swap    d1
        and.l   #$FFFF,d1
        add.l   d1,d0
        cmp.l   SYS+SYS_FRAME_COUNT,d2
        bne.s   .again
        mulu.l  scr_size,d2
        add.l   d2,d0
        movem.l (sp)+,d1-d2
        rts

; The information's lasting parts: what it is, the memory's
info_start:
        movem.l d0/a0-a1,-(sp)
        lea     nos_info,a0
        move.l  #"NOSI",NI_MAGIC(a0)
        move.w  #4,NI_VERSION(a0)
        move.w  #nos_pics-nos_info,NI_PICTURES(a0)
        move.l  #blks,NI_BLOCKS(a0)
        move.w  #MAX_WIN,NI_WINDOWS(a0)
        move.l  #RAM_SIZE,NI_RAM(a0)
        lea     start,a1
        move.l  a1,NI_SYSTEM(a0)
        move.l  app_mem,d0
        sub.l   a1,d0
        move.l  d0,NI_SYSSIZE(a0)
        move.l  app_mem,NI_POOL(a0)
        move.l  app_pool,NI_POOLSIZE(a0)
        lea     NI_HISTORY(a0),a1               ; the seconds before it started: none
        moveq   #128/4-1,d0
.none:  move.l  #-1,(a1)+
        dbf     d0,.none
        bsr     beam_clock
        move.l  d0,sec_start
        move.l  SYS+SYS_IDLE_COUNT,idle_start
        movem.l (sp)+,d0/a0-a1
        rts

; The frame's work done (NovaOS waits for the next). Each second: the CPU's share of it (all it did,
; interrupts too: what IDLE_COUNT did not count as waited) into the information and its history,
; and each app's (the time NovaOS measured around its calls); every frame the windows into it
cpu_sleep:
        movem.l d0-d4/a0-a1,-(sp)
        lea     nos_info,a0
        addq.l  #1,NI_FRAMES(a0)
        bsr     beam_clock
        move.l  d0,d3                           ; now
        sub.l   sec_start,d0                    ; a second gone?
        move.l  scr_size,d1
        mulu.l  #60,d1
        cmp.l   d1,d0
        blo     .windows
        move.l  d3,sec_start
        move.l  d0,d4                           ; (a thousandth of it, for the apps)
        divu.l  #1000,d4
        move.l  SYS+SYS_IDLE_COUNT,d1           ; the cycles waited in it …
        move.l  d1,d2
        sub.l   idle_start,d1
        move.l  d2,idle_start
        fmove.l d0,fp0                          ; … of all its cycles: its time, 100 000 000 cycles a
        fmul.l  #100000000,fp0                  ; second, 60 screens of pixels
        fdiv.l  #60,fp0
        fdiv.l  scr_size,fp0
        fmove.l d1,fp1
        fmul.l  #1000,fp1
        fdiv.x  fp0,fp1
        fmove.l fp1,d1
        move.l  #1000,d0                        ; what it did: the rest, in thousandths
        sub.l   d1,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.l   #1000,d0
        bls.s   .cpu
        move.l  #1000,d0
.cpu:   move.w  d0,NI_CPU(a0)
        addq.l  #5,d0                           ; the history: percent
        divu.w  #10,d0
        move.w  NI_HISTORY_AT(a0),d2
        addq.w  #1,d2
        and.w   #127,d2
        move.w  d2,NI_HISTORY_AT(a0)
        move.b  d0,NI_HISTORY(a0,d2.w)
        lea     wins,a1
        lea     NI_LIST(a0),a0
        moveq   #MAX_WIN-1,d2
.app:   move.l  W_CPU(a1),d1
        clr.l   W_CPU(a1)
        divu.l  d4,d1
        cmp.l   #1000,d1
        bls.s   .share
        move.l  #1000,d1
.share: move.w  d1,WI_CPU(a0)
        lea     W_SIZE(a1),a1
        lea     WI_SIZE(a0),a0
        dbf     d2,.app
.windows:
        bsr     publish_windows
        movem.l (sp)+,d0-d4/a0-a1
        rts

; The windows into the information: each one's kind, place, memory and title
publish_windows:
        movem.l d0-d3/a0-a3,-(sp)
        bsr     front                           ; → D0
        move.l  d0,d3
        lea     wins,a3
        lea     nos_info+NI_LIST,a2
        move.w  blk_count,nos_info+NI_BLOCKCOUNT
        moveq   #0,d2
.each:  clr.w   WI_KIND(a2)                     ; (a window closed: no memory either)
        clr.l   WI_ROOM(a2)
        clr.l   WI_ROOMSIZE(a2)
        clr.l   WI_BLOCKS(a2)
        tst.w   W_FLAGS(a3)
        beq     .next
        move.w  W_KIND(a3),d1
        moveq   #WK_FOLDER,d0
        cmp.w   #KIND_FOLDER,d1
        beq.s   .kind
        moveq   #WK_APP,d0
        cmp.w   #KIND_APP,d1
        beq.s   .kind
        moveq   #WK_PICTURE,d0
        cmp.w   #KIND_PICTURE,d1
        beq.s   .kind
        moveq   #WK_OTHER,d0
.kind:  move.w  d0,WI_KIND(a2)
        moveq   #0,d0
        cmp.w   d3,d2
        bne.s   .back
        moveq   #WF_FRONT,d0
.back:  tst.w   W_MINI(a3)
        beq.s   .shown
        moveq   #WF_DOCK,d0
.shown: move.w  d0,WI_FLAGS(a2)
        clr.l   WI_ROOM(a2)
        clr.l   WI_ROOMSIZE(a2)
        clr.b   WI_NAME(a2)
        cmp.w   #KIND_APP,d1
        bne.s   .title
        tst.w   W_SUB(a3)                       ; (an app's later window: no room of its own)
        bne.s   .title
        move.l  W_APPLEN(a3),d0                 ; an app: its room (none: no title either)
        beq.s   .next
        move.l  W_APP(a3),WI_ROOM(a2)
        move.l  d0,WI_ROOMSIZE(a2)
        bsr     blk_bytes                       ; and its blocks
        move.l  d0,WI_BLOCKS(a2)
.title: bsr     window_title                    ; → A0
        lea     WI_NAME(a2),a1
        moveq   #30,d1
.cp:    move.b  (a0)+,d0
        beq.s   .cut
        move.b  d0,(a1)+
        dbf     d1,.cp
        move.b  (a0),d0                         ; cut inside a letter: all of it out
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .cut
.lead:  move.b  -(a1),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .lead
.cut:   clr.b   (a1)
.next:  lea     W_SIZE(a3),a3
        lea     WI_SIZE(a2),a2
        addq.w  #1,d2
        cmp.w   #MAX_WIN,d2
        blo     .each
        lea     wins,a3                         ; their pictures: where they are, and what is in them
        lea     nos_pics,a2
        moveq   #MAX_WIN-1,d2
.pic:   clr.w   NP_ORDER(a2)
        move.l  W_X(a3),NP_X(a2)                ; (two words each)
        move.l  W_W(a3),NP_W(a2)
        move.l  W_BUF(a3),NP_PIXELS(a2)
        lea     W_PATH(a3),a0
        move.l  a0,NP_PATH(a2)
        lea     W_SIZE(a3),a3
        lea     NP_SIZE(a2),a2
        dbf     d2,.pic
        lea     zorder,a0                       ; those shown, from the back
        moveq   #0,d2
        bra.s   .shown2
.order: moveq   #0,d0
        move.b  (a0)+,d0
        mulu.w  #NP_SIZE,d0
        lea     nos_pics,a2
        addq.w  #1,d2
        move.w  d2,NP_ORDER(a2,d0.l)
.shown2:
        cmp.w   zcount,d2
        blo.s   .order
        movem.l (sp)+,d0-d3/a0-a3
        rts

; Window A3's app's flags (APP_FLAGS) → D0
app_flags:
        move.l  a0,-(sp)
        moveq   #0,d0
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .done
        tst.l   W_APPLEN(a3)
        beq.s   .done
        move.l  W_APP(a3),a0
        move.l  APP_FLAGS(a0),d0
.done:  move.l  (sp)+,a0
        rts

; Z set if window A3 is an app's that keeps its size (no APPF_SIZE)
fixed_app:
        movem.l d0,-(sp)
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .no
        bsr     app_flags
        btst    #0,d0                           ; (Z set if it is not sized)
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0
        rts

; App window A0's file, as what it keeps names it (APP_KEEP) → A0, from the drive's top (after its
; /), Z clear; Z set if it names none
app_doc:
        tst.l   W_APPLEN(a0)
        beq.s   .none
        move.l  W_APP(a0),a0
        move.l  APP_KEEP(a0),a0
        cmp.l   #0,a0
        beq.s   .none
        cmp.b   #'/',(a0)+
        bne.s   .none
        tst.b   (a0)                            ; (Z clear: a name)
        beq.s   .none
        rts
.none:  ori.b   #4,ccr
        rts

; What window A3's app kept (keep_tmp, from novaos.cfg) given back to it (APP_KEEP)
put_keep:
        movem.l d0/a0-a1,-(sp)
        move.l  W_APP(a3),a1
        move.l  APP_KEEP(a1),a1
        cmp.l   #0,a1
        beq.s   .done
        lea     keep_tmp,a0
        moveq   #APP_KEEPSIZE/4-1,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
.done:  movem.l (sp)+,d0/a0-a1
        rts

; App window A3's contents: the window's white (unless the app fills them: APPF_FILLS), then what
; the app draws (not before it is opened: an app is given EV_OPEN before it draws)
render_app:
        movem.l d0-d4,-(sp)
        moveq   #1,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        subq.w  #2,d2
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        cmp.l   unopened,a3
        bne.s   .opened
        moveq   #C_WHITE,d4                     ; (white until then)
        bsr     fill_rect
        movem.l (sp)+,d0-d4
        rts
.opened:
        move.l  d0,d4
        bsr     app_flags
        exg     d0,d4
        btst    #2,d4
        bne.s   .filled
        moveq   #C_WHITE,d4
        bsr     fill_rect
.filled:
        moveq   #EV_DRAW,d0
        moveq   #0,d1
        move.w  d2,d1
        moveq   #0,d2
        move.w  d3,d2
        moveq   #0,d3
        bsr     app_event
        move.l  a0,-(sp)                        ; NovaOS's canvas again, all the window: the ROM's was
        move.l  W_BUF(a3),a0                    ; the app's contents while it drew (its corner is
        move.w  W_W(a3),d0                      ; drawn after)
        move.w  W_W(a3),d1
        move.w  W_H(a3),d2
        bsr     use_canvas
        move.l  (sp)+,a0
        movem.l (sp)+,d0-d4
        rts

; A press in app window A3 (number D7; D0, D1 in it) → Z set if it was in its contents (the app's:
; EV_PRESS with the keys held and a double-click, then EV_DRAG while the button is held)
app_press:
        movem.l d0-d3,-(sp)
        cmp.w   #TITLE_H,d1
        blt.s   .no
        moveq   #15,d3                          ; the keys held (MOD_…)
        and.w   INP+INP_MODS,d3
        move.l  d0,-(sp)
        move.w  d7,d0                           ; the second click of a double-click?
        swap    d0
        move.w  #$7FFD,d0
        bsr     clicked
        bne.s   .single
        or.w    #MOD_DOUBLE,d3
.single:
        move.l  (sp)+,d0
        subq.w  #1,d0                           ; in its contents
        sub.w   #TITLE_H,d1
        ext.l   d0
        ext.l   d1
        move.l  d1,d2
        move.l  d0,d1
        moveq   #EV_PRESS,d0
        bsr     app_event
        move.w  #DRAG_APP,drag
        move.w  d7,drag_win
        bsr     app_answer
        cmp.w   d0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d3
        rts

; The button held after a press in an app's contents: the pointer given to it (EV_DRAG)
app_drag:
        movem.l d0-d3/a0/a3,-(sp)
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq.s   .done
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .done
        move.w  mouse_x,d1
        sub.w   W_X(a3),d1
        subq.w  #1,d1
        ext.l   d1
        move.w  mouse_y,d2
        sub.w   W_Y(a3),d2
        sub.w   #TITLE_H,d2
        ext.l   d2
        moveq   #15,d3
        and.w   INP+INP_MODS,d3
        moveq   #EV_DRAG,d0
        bsr     app_event
        bsr     app_answer
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; Window D0 closed; an app's asked first (EV_CLOSE), and kept open, in front, if it answers APP_STAY
ask_close:
        movem.l d0-d3/a0/a3,-(sp)
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .close
        move.l  d0,-(sp)
        moveq   #EV_CLOSE,d0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        bsr     app_event
        move.l  d0,d1
        move.l  (sp)+,d0
        btst    #2,d1
        beq.s   .told
        bsr     to_front                        ; (out of the Dock, too)
        move.l  d1,d0
        and.l   #APP_REDRAW,d0
        bsr     app_answer
        move.l  a3,a0                           ; (its title bar: in front)
        bsr     render_window
        st      dirty
        bra.s   .done
.told:  move.w  #1,app_told                     ; (told already: close_window tells it no more)
.close: bsr     close_window
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; Every app told that NovaOS makes way for a program, or starts again (EV_LEAVE): what it must
; save, saved
leave_apps:
        movem.l d0-d3/d7/a3,-(sp)
        lea     wins,a3
        moveq   #0,d7
.each:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        tst.l   W_APPLEN(a3)
        beq.s   .next
        tst.w   W_SUB(a3)
        bne.s   .next
        moveq   #EV_LEAVE,d0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        bsr     app_event
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d7
        cmp.w   #MAX_WIN,d7
        blo.s   .each
        movem.l (sp)+,d0-d3/d7/a3
        rts

; The Edit menu's action D0 (Undo … Select All) with an app in front: given to it as its keys
edit_to_app:
        movem.l d0-d3/a0/a3,-(sp)
        bsr     front_app
        bne.s   .cannot
        sub.w   #ACT_UNDO,d0
        add.w   d0,d0
        add.w   d0,d0
        lea     edit_key_table(pc),a0
        moveq   #0,d2
        move.w  (a0,d0.w),d2
        moveq   #0,d3
        move.w  2(a0,d0.w),d3
        moveq   #0,d1
        moveq   #EV_KEY,d0
        bsr     app_event
        bsr     app_answer
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; Undo, Redo, Cut, Copy, Paste, Select All: the key, the keys held
edit_key_table:
        dc.w    KEY_Z,MOD_CMD
        dc.w    KEY_Z,MOD_CMD|MOD_SHIFT
        dc.w    KEY_X,MOD_CMD
        dc.w    KEY_C,MOD_CMD
        dc.w    KEY_V,MOD_CMD
        dc.w    KEY_A,MOD_CMD

; Item D0 of the menu of the app in front chosen (EV_MENU)
app_menu_event:
        movem.l d0-d3/a0/a3,-(sp)
        bsr     front_app
        bne.s   .done
        moveq   #0,d1
        move.w  d0,d1
        and.w   #$FFFF-MENU_CHECKED,d1          ; (its id, without the tick)
        moveq   #EV_MENU,d0
        moveq   #0,d2
        moveq   #0,d3
        bsr     app_event
        bsr     app_answer
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; The menu bar as the window in front wants it: an app's menus (APP_MENU) after NovaOS's
check_bar:
        movem.l d0/a0/a3,-(sp)
        tst.w   menu_open
        bpl.s   .done
        moveq   #0,d0
        bsr     front_app
        bne.s   .have
        tst.l   W_APPLEN(a3)
        beq.s   .have
        move.l  W_APP(a3),a0
        move.l  APP_MENU(a0),d0
.have:  cmp.l   bar_app,d0
        bne.s   .anew
        move.w  scr_w,a0                        ; (the same app's: again if the screen is another width)
        cmp.w   bar_w,a0
        beq.s   .done
.anew:  move.l  d0,bar_app
        move.w  scr_w,bar_w
        move.w  #APP_SLOT,bar_menus
        clr.w   bar_folded
        tst.l   d0
        beq.s   .laid
        move.l  d0,a0
        bsr     app_menus
.laid:  bsr     layout_menus
        bsr     render_bar
        st      dirty
.done:  movem.l (sp)+,d0/a0/a3
        rts

; The menus of the app in front (A0: its APP_MENU) put in the bar after NovaOS's: its first, and
; those after it (a menu whose items end with MENU_MORE has another after it), APP_MENUS at most.
; Where the bar has no room for them all before the speaker, those after the first are folded into
; it as submenus (bar_folded, fold_build)
app_menus:
        movem.l d0-d3/a0-a2,-(sp)
        lea     menu_titles+(APP_SLOT*4),a1
        lea     menu_items+(APP_SLOT*4),a2
        moveq   #0,d2                           ; D2 how many
.menu:  move.l  (a0)+,(a1)+                     ; its title, its items
        move.l  a0,(a2)+
        addq.w  #1,d2
.item:  move.w  (a0)+,d0
        bmi.s   .ends
        addq.l  #4,a0
        bra.s   .item
.ends:  cmp.w   #MENU_MORE,d0
        bne.s   .all
        cmp.w   #APP_MENUS,d2
        blo.s   .menu
.all:   move.w  d2,app_nmenus
        move.l  menu_items+(APP_SLOT*4),app_first
        add.w   #APP_SLOT,d2
        move.w  d2,bar_menus
        cmp.w   #APP_SLOT+1,d2
        bls.s   .done
        bsr     layout_menus                    ; room for them all before the speaker?
        lea     clock_text,a0
        moveq   #0,d3
        bsr     text_width
        cmp.w   #60,d0                          ; (the clock not written yet: as wide as it gets)
        bhs.s   .clock
        moveq   #110,d0
.clock: add.w   #14+VOL_W+12+8,d0
        neg.w   d0
        add.w   scr_w,d0
        cmp.w   menu_end,d0
        bge.s   .done
        move.w  #1,bar_folded                   ; none: the others in the first
        move.w  #APP_SLOT+1,bar_menus
        bsr     fold_build
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; The app's first menu with those after it as submenus under a line → fold_items, what its place in
; the bar shows (made again each time it opens: its ticks as the app has them now)
fold_build:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  app_first,a0
        lea     fold_items,a1
        moveq   #FOLD_MAX-1,d1
.copy:  move.w  (a0)+,d0
        bmi.s   .rest
        move.w  d0,(a1)+
        move.l  (a0)+,(a1)+
        dbf     d1,.copy
.rest:  clr.w   (a1)+                           ; a line, then each of the others: its title, an arrow
        clr.l   (a1)+
        lea     menu_items+((APP_SLOT+1)*4),a2
        move.w  app_nmenus,d2
        subq.w  #2,d2
        bmi.s   .end
.sub:   move.w  #MENU_SUB,(a1)+
        move.l  (a2)+,d0
        subq.l  #4,d0                           ; (a menu: from its title)
        move.l  d0,(a1)+
        dbf     d2,.sub
.end:   move.w  #-1,(a1)
        move.l  #fold_items,menu_items+(APP_SLOT*4)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; → A3 the front window and Z set if it is an app's (and no menu is open); D0 kept
front_app:
        movem.l d0/a0,-(sp)
        tst.w   menu_open
        bpl.s   .no
        bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .no
        move.l  a0,a3
        movem.l (sp)+,d0/a0
        ori.b   #4,ccr                          ; (Z set)
        rts
.no:    movem.l (sp)+,d0/a0
        andi.b  #$FB,ccr                        ; (Z clear)
        rts

; The app A0 (its path from the drive's top) → D0 = the number of a window it is open in and A3
; that window (N clear), or −1 (N set)
find_app:
        move.l  a1,-(sp)
        lea     wins,a3
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        tst.w   W_SUB(a3)                       ; (its first window)
        bne.s   .next
        lea     W_PATH(a3),a1
        bsr     same_text
        beq.s   .found
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        moveq   #-1,d0
        bra.s   .done
.found: tst.l   d0
.done:  move.l  (sp)+,a1
        rts

; The app A0's window that shows the file doc_path (what it keeps names it) → D0 = its number and
; A3 it (N clear), or −1 (N set)
find_doc:
        movem.l a0-a2,-(sp)
        move.l  a0,a2
        lea     wins,a3
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        tst.l   W_APPLEN(a3)
        beq.s   .next
        tst.w   W_SUB(a3)
        bne.s   .next
        lea     W_PATH(a3),a1
        move.l  a2,a0
        bsr     same_text
        bne.s   .next
        move.l  W_APP(a3),a0
        move.l  APP_KEEP(a0),a0
        cmp.l   #0,a0
        beq.s   .next
        lea     doc_path,a1
        bsr     same_text
        beq.s   .found
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        moveq   #-1,d0
        bra.s   .done
.found: tst.l   d0
.done:  movem.l (sp)+,a0-a2
        rts

; The file A0 (from the drive's top) given to the app A1 (its path from the drive's top), in front,
; D3 a line to show (from 1) or 0: in the window that has it, or (an app with a window for each
; file, APPF_DOCS) a new one, or its window, or a new one (EV_FILE, D2 = 0)
open_in_app:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  a1,a2
        lea     doc_path,a1
        move.b  #'/',(a1)+
        bsr     copy_str
        move.l  a2,a0
        bsr     find_doc                        ; → D0, A3
        bpl.s   .there
        move.l  a2,a0
        bsr     find_app                        ; → D0, A3
        bmi.s   .new
        move.l  d0,d2
        bsr     app_flags
        btst    #1,d0
        bne.s   .new
        move.l  d2,d0
.there: bsr     to_front
        bra.s   .give
.new:   move.l  a2,a0
        bsr     open_app
        move.w  app_opened,d0
        bmi.s   .done                           ; (it could not be opened: a beep)
        ext.l   d0
        bsr     win_ptr
        move.l  a0,a3
.give:  lea     doc_path,a0
        move.l  a0,d1
        moveq   #0,d2
        moveq   #EV_FILE,d0
        bsr     app_event
        bsr     app_answer
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; The file or folder A0 (from the drive's top, a folder's ending with /) dropped on app window D0:
; given to it (EV_FILE, D2 = 1)
app_drop:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  a0,a2
        bsr     win_ptr
        move.l  a0,a3
        lea     doc_path,a1
        move.b  #'/',(a1)+
        move.l  a2,a0
        bsr     copy_str
        lea     doc_path,a0
        move.l  a0,d1
        moveq   #1,d2
        moveq   #0,d3
        moveq   #EV_FILE,d0
        bsr     app_event
        bsr     app_answer
        movem.l (sp)+,d0-d3/a0-a3
        rts

; → A1, the app that opens texts (the first in system/apps/ whose APP_TYPES has "txt"); Z set, or
; Z clear if there is none
text_app:
        movem.l a0,-(sp)
        lea     txt_textname,a0
        bsr     app_for
        movem.l (sp)+,a0                        ; (the flags kept)
        rts

; The file A0 (from the drive's top) opened in the app for texts, D3 a line to show (from 1) or 0
open_text:
        movem.l a1,-(sp)
        bsr     text_app
        bne.s   .none
        bsr     open_in_app
        bra.s   .done
.none:  bsr     beep
.done:  movem.l (sp)+,a1
        rts

; Window A3, a text (novaos.cfg from before the editor was an app), made the app for texts' window
; on it: what it keeps (keep_tmp) its path → Z set if there is such an app
text_window:
        movem.l a0-a1,-(sp)
        bsr     text_app                        ; → A1
        bne.s   .done
        move.l  a1,-(sp)
        lea     keep_tmp,a1
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
        bsr     copy_str
        move.l  (sp)+,a0
        lea     W_PATH(a3),a1
        bsr     copy_str
        move.w  #KIND_APP,W_KIND(a3)
        clr.l   W_SCROLL(a3)
        ori.b   #4,ccr                          ; (Z set)
.done:  movem.l (sp)+,a0-a1
        rts

; The app in system/apps/ that opens the file A0 (its name, or its path): the first whose header's
; APP_TYPES has its extension → A1 = its path from the drive's top, Z set; Z clear if none has it.
; The folder is read each time, so an app put there opens its files at once
app_for:
        movem.l d0/d4/a0/a2,-(sp)
        move.l  a0,a2
        moveq   #0,d4                           ; the entry
.entry: move.l  #apps_dir,HOST+HOST_ARG0
        move.l  d4,HOST+HOST_ARG1
        move.l  #types_info,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .none
        addq.l  #1,d4
        cmp.l   #-1,types_info                  ; a folder: not an app
        beq.s   .entry
        lea     types_info+8,a0
        lea     ext_app,a1
        bsr     has_ext
        bne.s   .entry
        lea     app_found,a1                    ; "/system/apps/" and its name
        move.b  #'/',(a1)+
        lea     apps_dir,a0
        bsr     copy_str
        lea     types_info+8,a0
        bsr     copy_str
        bsr     read_types                      ; → types_buf
        bne.s   .entry
        lea     types_buf,a1
.ext:   tst.b   (a1)
        beq.s   .entry
        move.l  a2,a0
        bsr     has_ext
        beq.s   .found
.skip:  tst.b   (a1)+
        bne.s   .skip
        bra.s   .ext
.found: lea     app_found+1,a1                  ; (from the drive's top, as windows have it)
        moveq   #0,d0                           ; (Z set)
        bra.s   .done
.none:  moveq   #1,d0
.done:  movem.l (sp)+,d0/d4/a0/a2               ; (the flags kept)
        rts

; The app app_found's kinds of file (APP_TYPES: extensions, each ending with 0, then an empty one)
; into types_buf → Z set if it has some
read_types:
        movem.l d0-d4/a0,-(sp)
        clr.w   types_buf
        lea     app_found,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d4
        move.l  d4,d1
        lea     app_peek,a0
        moveq   #28+APP_TYPES+4,d2              ; its header, and the app's
        rom     ROM_READ
        cmp.l   d2,d0
        bne.s   .close
        cmp.w   #$601A,app_peek
        bne.s   .close
        cmp.l   #"NAPP",app_peek+28
        bne.s   .close
        move.l  app_peek+28+APP_TYPES,d2        ; where the list is, from its text's start
        beq.s   .close
        move.l  app_peek+2,d0                   ; (in its text or data)
        add.l   app_peek+6,d0
        cmp.l   d0,d2
        bhs.s   .close
        add.l   #28,d2
        move.l  d4,d1
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  d4,d1
        lea     types_buf,a0
        move.l  #TYPES_MAX,d2
        rom     ROM_READ
        tst.l   d0
        bmi.s   .close
        clr.b   (a0,d0.l)                       ; (a list cut short still ends)
        clr.b   1(a0,d0.l)
.close: move.l  d4,d1
        rom     ROM_CLOSE
.no:    tst.b   types_buf
        seq     d0                              ; (Z set if there are some)
        tst.b   d0
        movem.l (sp)+,d0-d4/a0
        rts

; Each app told a frame has gone (EV_TICK)
tick_apps:
        movem.l d0-d3/d7/a3,-(sp)
        lea     wins,a3
        moveq   #0,d7
.each:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        tst.w   W_SUB(a3)                       ; (once for each app: its first window)
        bne.s   .next
        bsr     is_front                        ; (D1 = 1: its window in front)
        seq     d1
        and.l   #1,d1
        moveq   #EV_TICK,d0
        move.w  mouse_x,d2                      ; the pointer, in its contents (perhaps outside them)
        sub.w   W_X(a3),d2
        subq.w  #1,d2
        ext.l   d2
        move.w  mouse_y,d3
        sub.w   W_Y(a3),d3
        sub.w   #TITLE_H,d3
        ext.l   d3
        bsr     app_event
        bsr     app_answer
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d7
        cmp.w   #MAX_WIN,d7
        blo.s   .each
        movem.l (sp)+,d0-d3/d7/a3
        rts

; The icon of the file A0 (its name), in the folder A1 (its path from the drive's top, or 0 if A0
; is the path) → A0, 32 × 32: an app's own (APP_ICON), or its kind's
file_icon:
        move.l  a1,-(sp)
        bsr     file_icons
        move.l  (sp)+,a1
        rts

; The same → A0, 16 × 16
file_icon_small:
        move.l  a1,-(sp)
        bsr     file_icons
        move.l  a1,a0
        move.l  (sp)+,a1
        rts

; The same → A0, 32 × 32, and A1, 16 × 16
file_icons:
        movem.l d0-d1/a2-a3,-(sp)
        move.l  a0,a2                           ; the name
        move.l  a1,a3                           ; its folder
        bsr     icon_of                         ; → D0
        cmp.w   #I_APP,d0
        bne.s   .kind
        lea     ext_app,a1                      ; an app (.app): its own, if it has one
        bsr     has_ext
        bne.s   .kind
        lea     icon_path,a1
        move.b  #'/',(a1)+
        move.l  a3,d1
        beq.s   .name
        move.l  a3,a0
        bsr     copy_str
.name:  move.l  a2,a0
        bsr     copy_str
        bsr     app_icon                        ; → A0
        bmi.s   .kind
        lea     1024(a0),a1
        bra.s   .done
.kind:  and.l   #$FFFF,d0                       ; its kind's
        move.l  d0,d1
        lsl.l   #8,d1
        lea     icons+SMALL_ICONS,a1
        add.l   d1,a1
        lsl.l   #2,d1
        lea     icons,a0
        add.l   d1,a0
.done:  movem.l (sp)+,d0-d1/a2-a3
        rts

; The icon of the app icon_path, as its header has it (APP_ICON), kept after it is read → A0, 32 × 32
; and 16 × 16 after it (N clear), or N set if it has none
app_icon:
        movem.l d0-d4/a1-a2,-(sp)
        lea     ic_kind,a2
        lea     ic_paths,a1
        moveq   #0,d4
.look:  tst.b   (a2,d4.w)                       ; kept?
        beq.s   .other
        lea     icon_path,a0
        bsr     same_text
        beq.s   .kept
.other: lea     PATH_ROOM(a1),a1
        addq.w  #1,d4
        cmp.w   #ICONS_KEPT,d4
        blo.s   .look
        move.w  ic_next,d4                      ; not kept: read, in the next place
        move.w  d4,d0
        addq.w  #1,d0
        and.w   #ICONS_KEPT-1,d0
        move.w  d0,ic_next
        move.b  #1,(a2,d4.w)                    ; (an app without one, unless it is read)
        move.w  d4,d0
        mulu.w  #PATH_ROOM,d0
        lea     ic_paths,a1
        add.l   d0,a1
        lea     icon_path,a0
        bsr     copy_str
        bsr     read_icon
        bne.s   .kept
        move.b  #2,(a2,d4.w)
.kept:  cmp.b   #2,(a2,d4.w)
        bne.s   .none
        move.w  d4,d0
        mulu.w  #ICON_BYTES,d0
        lea     ic_pics,a0
        add.l   d0,a0
        moveq   #0,d0                           ; (N clear)
        bra.s   .done
.none:  moveq   #-1,d0                          ; (N set)
.done:  movem.l (sp)+,d0-d4/a1-a2               ; (the flags kept)
        rts

; The app icon_path's icon (APP_ICON) into place D4 of the icons kept, with a small one after it,
; each 2 × 2 of it as its lower right pixel, or another that is not see-through → Z set if it has one
read_icon:
        movem.l d0-d5/a0-a1,-(sp)
        moveq   #1,d5                           ; (none, until it is read)
        lea     icon_path,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .no
        move.l  d0,d3
        move.l  d3,d1
        lea     app_peek,a0
        moveq   #28+APP_ICON+4,d2               ; its header, and the app's
        rom     ROM_READ
        cmp.l   d2,d0
        bne     .close
        cmp.w   #$601A,app_peek
        bne     .close
        cmp.l   #"NAPP",app_peek+28
        bne     .close
        move.l  app_peek+28+APP_ICON,d2         ; where it is, from its text's start
        beq     .close
        move.l  app_peek+2,d0                   ; (all of it in its text or data)
        add.l   app_peek+6,d0
        sub.l   #1024,d0
        cmp.l   d0,d2
        bhi     .close
        add.l   #28,d2
        move.l  d3,-(sp)
        move.l  d3,d1
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  (sp)+,d3
        move.w  d4,d0
        mulu.w  #ICON_BYTES,d0
        lea     ic_pics,a0
        add.l   d0,a0
        move.l  d3,d1
        move.l  #1024,d2
        rom     ROM_READ
        cmp.l   d2,d0
        bne     .close
        lea     1024(a0),a1                     ; the small one
        moveq   #15,d1
.row:   moveq   #15,d2
.px:    move.b  33(a0),d0
        bne.s   .put
        move.b  1(a0),d0
        bne.s   .put
        move.b  32(a0),d0
        bne.s   .put
        move.b  (a0),d0
.put:   move.b  d0,(a1)+
        addq.l  #2,a0
        dbf     d2,.px
        lea     32(a0),a0                       ; (the row after it is in the block)
        dbf     d1,.row
        moveq   #0,d5
.close: move.l  d3,d1
        rom     ROM_CLOSE
.no:    tst.l   d5
        movem.l (sp)+,d0-d5/a0-a1
        rts

; → D7 = window A3's number
my_number:
        move.l  a3,d7
        sub.l   #wins,d7
        divu.w  #W_SIZE,d7
        and.l   #$FFFF,d7
        rts

; The About box: NovaOS's star, its name, the host's build and an OK button
render_about:
        movem.l d0-d4/a0,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        lea     pictures+P_BIGSTAR,a0
        move.w  W_W(a3),d0
        sub.w   #P_BIGSTAR_W,d0
        asr.w   #1,d0
        moveq   #TITLE_H+10,d1
        moveq   #P_BIGSTAR_W,d2
        moveq   #P_BIGSTAR_H,d3
        bsr     draw_pic
        lea     about_lines,a2
        move.w  #TITLE_H+64,d1
.line:  move.l  (a2)+,d0
        beq.s   .button
        move.l  d0,a0
        moveq   #0,d3
        move.w  (a2)+,d3                        ; bold?
        bsr     text_width
        neg.w   d0
        add.w   W_W(a3),d0
        asr.w   #1,d0
        moveq   #C_TEXT,d2
        tst.w   d3
        bne.s   .say
        moveq   #C_TEXTDIM,d2
.say:   bsr     draw_text
        add.w   #14,d1
        bra.s   .line
.button:
        bsr     ok_button                       ; → D0–D3
        lea     txt_ok,a0
        moveq   #1,d5                           ; (the default)
        bsr     draw_button
        movem.l (sp)+,d0-d4/a0
        rts

; The About box's OK button in window A3 → D0–D3
ok_button:
        move.w  W_W(a3),d0
        sub.w   #70,d0
        asr.w   #1,d0
        move.w  W_H(a3),d1
        sub.w   #34,d1
        moveq   #70,d2
        moveq   #22,d3
        rts

; Opens the About box, in the middle of the screen
open_about:
        movem.l d0-d1/a0-a1,-(sp)
        lea     wins,a1                         ; open already: forward
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   #KIND_ABOUT,W_KIND(a1)
        bne.s   .next
        bsr     to_front
        bra     .done
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window
        bmi     .done
        bsr     win_ptr
        move.w  #1,W_FLAGS(a0)
        move.w  #KIND_ABOUT,W_KIND(a0)
        clr.b   W_PATH(a0)
        clr.b   about_build                     ; the host's build, as it says (none: an older host)
        move.l  #about_build,HOST+HOST_ARG0
        moveq   #64,d1
        move.l  d1,HOST+HOST_ARG1
        move.l  #HOST_BUILDINFO,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bpl.s   .built
        clr.b   about_build
.built: move.w  #260,W_W(a0)
        move.w  #214,W_H(a0)
        move.w  scr_w,d1
        sub.w   #260,d1
        asr.w   #1,d1
        move.w  d1,W_X(a0)
        move.w  scr_h,d1
        sub.w   #214,d1
        asr.w   #1,d1
        move.w  d1,W_Y(a0)
        clr.w   W_PRESSED(a0)
        clr.w   W_ZPRESSED(a0)
        clr.w   W_BPRESSED(a0)
        clr.w   W_ZOOMED(a0)
        clr.w   W_COUNT(a0)
        bsr     push_front
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts
