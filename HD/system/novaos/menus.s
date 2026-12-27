; ════════════════════════════════════════════════════════════════════════
; Menus
; ════════════════════════════════════════════════════════════════════════

; Opens menu D0 (or closes the one open, with −1)
open_menu:
        movem.l d0-d7/a0-a2,-(sp)
        clr.w   vol_open
        move.w  #-1,sub_open                    ; (its submenu shut)
        cmp.w   #APPS_MENU,d0                   ; Apps: those there now
        bne.s   .notapps
        bsr     read_apps
.notapps:
        cmp.w   #APP_SLOT,d0                    ; the app's first, the others folded into it: as its
        bne.s   .whole                          ; ticks are now
        tst.w   bar_folded
        beq.s   .whole
        jsr     fold_build
.whole: move.w  d0,menu_open
        move.w  #-1,menu_hover
        tst.w   d0
        bmi     .shut
        cmp.w   #MENUS,d0
        bhs.s   .popup
        add.w   d0,d0                           ; a menu of the bar: under its name
        lea     menu_x,a0
        move.w  (a0,d0.w),d0
        subq.w  #8,d0
        move.w  d0,menu_left
        move.w  #MENU_H-1,menu_top
        bsr     measure_menu
        bra.s   .placed
.popup: bsr     measure_menu                    ; one at the pointer (MENUS): below and right of
        move.w  ctx_at_x,d0                     ; it, or above or left where there is no room
        move.w  d0,d1
        add.w   menu_mw,d1
        addq.w  #3,d1
        cmp.w   scr_w,d1
        ble.s   .xok
        sub.w   menu_mw,d0
        bpl.s   .xok
        moveq   #0,d0
.xok:   move.w  d0,menu_left
        move.w  ctx_at_y,d0
        move.w  d0,d1
        add.w   menu_mh,d1
        addq.w  #4,d1
        cmp.w   scr_h,d1
        ble.s   .yok
        sub.w   menu_mh,d0
        sub.w   ctx_flip,d0                     ; (a list: above its box)
        cmp.w   #MENU_H,d0
        bge.s   .yok
        moveq   #MENU_H,d0
.yok:   move.w  d0,menu_top
.placed:
        bsr     render_menu
.shut:  bsr     render_bar
        st      dirty
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The open menu's items → A2; its size into menu_mw, menu_mh
measure_menu:
        movem.l d0-d3/a0,-(sp)
        move.l  menu_list,a2                    ; a submenu's items (sub_measure …)
        tst.l   a2
        bne.s   .popup
        move.l  ctx_items,a2                    ; a menu at the pointer: its items
        move.w  menu_open,d0
        cmp.w   #MENUS,d0
        bhs.s   .popup
        lsl.w   #2,d0
        lea     menu_items,a2
        move.l  (a2,d0.w),a2
.popup: move.l  a2,a1
        moveq   #120,d2                         ; the widest, at least 120 …
        cmp.w   #MENUS,menu_open                ; … or, at the pointer, as wide as asked
        blo.s   .wide
        cmp.w   ctx_minw,d2
        bhs.s   .wide
        move.w  ctx_minw,d2
.wide:
        moveq   #6,d1                           ; the height
.item:  move.w  (a1)+,d0
        bmi.s   .done
        move.l  (a1)+,a0
        tst.w   d0
        bne.s   .text
        addq.w  #SEP_H,d1
        bra.s   .item
.text:  add.w   #ITEM_H,d1
        moveq   #0,d3
        cmp.w   #MENU_SUB,d0                    ; (a submenu: its title, an arrow after it)
        bne.s   .label
        move.l  (a0),a0
        moveq   #16,d3
.label: movem.l a0-a1,-(sp)                     ; its name, and its keys after a gap
        jsr     menu_label
        lea     line_buf,a0
        bsr     text_width
        add.w   #32,d0
        add.w   d3,d0
        cmp.w   #APPS_MENU,menu_open            ; (Apps: an icon before it)
        bne.s   .wider
        add.w   #14,d0
.wider:
        cmp.l   #0,a1
        beq.s   .nokeys
        move.w  d0,-(sp)
        move.l  a1,a0
        bsr     text_width
        add.w   (sp)+,d0
        add.w   #24,d0
.nokeys:
        movem.l (sp)+,a0-a1
        cmp.w   d2,d0
        ble.s   .item
        move.w  d0,d2
        bra.s   .item
.done:  move.w  d2,menu_mw
        move.w  d1,menu_mh
        movem.l (sp)+,d0-d3/a0
        rts

render_menu:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     blt_wait
        move.l  menu_buf,a0
        move.w  #MENU_BUF_W,d0
        move.w  #MENU_BUF_W,d1
        move.w  #MENU_BUF_H,d2
        bsr     use_canvas
        bsr     measure_menu
        moveq   #0,d0
        moveq   #0,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        moveq   #C_BORDER,d4
        bsr     fill_rect
        moveq   #1,d0
        moveq   #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        moveq   #0,d0                           ; (its frame's corners, not its inside's)
        moveq   #0,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        bsr     round_corners
        moveq   #3,d6                           ; the line
        moveq   #0,d7                           ; the item
.item:  move.w  (a2)+,d5
        bmi     .done
        move.l  (a2)+,a0
        tst.w   d5
        bne.s   .text
        moveq   #8,d0                           ; a line between
        move.w  d6,d1
        addq.w  #SEP_H/2,d1
        move.w  menu_mw,d2
        sub.w   #16,d2
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        addq.w  #SEP_H,d6
        addq.w  #1,d7
        bra.s   .item
.text:  cmp.w   #ACT_VOLUME,d5                  ; the volume's slider: drawn as one
        bne.s   .notslider
        jsr     draw_vol_slider
        add.w   #ITEM_H,d6
        addq.w  #1,d7
        bra     .item
.notslider:
        moveq   #C_TEXTDIM,d2                   ; what cannot be chosen now: dim
        jsr     item_enabled
        bne.s   .plain
        moveq   #C_TEXT,d2
        cmp.w   menu_hover,d7
        bne.s   .plain
        moveq   #4,d0                           ; under the pointer: on the accent
        move.w  d6,d1
        move.w  menu_mw,d2
        subq.w  #8,d2
        moveq   #ITEM_H,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        move.l  #C_ONACCENT,d2
.plain: cmp.w   #MENU_SUB,d5                    ; a submenu: its title, an arrow at the right
        bne.s   .notsub
        move.l  (a0),a0
        movem.l d2/a0,-(sp)
        lea     txt_subarrow,a0
        move.w  menu_mw,d0
        sub.w   #18,d0
        move.w  d6,d1
        addq.w  #(ITEM_H-FONT_H)/2,d1
        moveq   #0,d3
        bsr     draw_text
        movem.l (sp)+,d2/a0
        bra.s   .unchecked
.notsub:
        cmp.w   #APP_SLOT,menu_open             ; an app's items (its menus, a menu at the pointer it
        blo.s   .os                             ; asked for): a tick where it set MENU_CHECKED
        cmp.w   #MENUS,menu_open
        blo.s   .appitem
        tst.w   ctx_app
        beq.s   .os
.appitem:
        btst    #14,d5
        beq.s   .unchecked
        bra.s   .tick0
.os:    bsr     checked                         ; NovaOS's: the view the front window has, a check by it
        bne.s   .unchecked
.tick0:
        movem.l d2/a0,-(sp)
        lea     pictures+P_CHECK,a0
        moveq   #4,d0
        move.w  d6,d1
        addq.w  #(ITEM_H-P_CHECK_H)/2,d1
        moveq   #P_CHECK_W,d2
        moveq   #P_CHECK_H,d3
        cmp.w   menu_hover,d7
        bne.s   .tick
        lea     pictures+P_CHECKWHITE,a0
.tick:  bsr     draw_pic
        movem.l (sp)+,d2/a0
.unchecked:
        moveq   #16,d4                          ; (its name's x: clear of a tick before it)
        cmp.w   #APPS_MENU,menu_open            ; Apps: each app's small icon before its name
        bne.s   .noicon
        cmp.w   #ACT_APP0,d5
        blo.s   .noicon
        cmp.w   #ACT_APP0+APPS_MAX,d5           ; (a submenu of them: none)
        bhs.s   .noicon
        movem.l d0-d3/a0-a1,-(sp)
        move.w  d5,d0
        sub.w   #ACT_APP0,d0
        move.w  d0,d1
        mulu.w  #64,d1
        lea     apps_dirs,a1                    ; (its folder)
        add.l   d1,a1
        mulu.w  #32,d0
        lea     apps_files,a0
        add.l   d0,a0
        bsr     file_icon_small                 ; → A0
        moveq   #6,d0
        move.w  d6,d1
        moveq   #16,d2
        moveq   #16,d3
        bsr     draw_pic
        movem.l (sp)+,d0-d3/a0-a1
        moveq   #28,d4
.noicon:
        move.l  a1,-(sp)
        jsr     menu_label                      ; its name, and its keys at the right
        lea     line_buf,a0
        move.w  d4,d0
        move.w  d6,d1
        addq.w  #(ITEM_H-FONT_H)/2,d1
        moveq   #0,d3
        bsr     draw_text
        cmp.l   #0,a1
        beq.s   .nokeys
        move.l  a1,a0
        bsr     text_width
        neg.w   d0
        add.w   menu_mw,d0
        sub.w   #12,d0
        cmp.w   #C_ONACCENT,d2
        beq.s   .keycol
        moveq   #C_TEXTDIM,d2
.keycol:
        bsr     draw_text
.nokeys:
        move.l  (sp)+,a1
        add.w   #ITEM_H,d6
        addq.w  #1,d7
        bra     .item
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; ── Submenus: an item MENU_SUB, its text a menu (its title, its items), opens one beside it ──

; The open menu's item D0 (D1 its action, from menu_item_at): a submenu's opens it beside it, another
; shuts the one open (none: kept, the pointer on its way to it)
sub_follow:
        movem.l d0-d7/a0-a2,-(sp)
        tst.w   d0
        bmi     .done
        cmp.w   #MENU_SUB,d1
        beq.s   .open
        tst.w   sub_open
        bmi     .done
        move.w  #-1,sub_open
        st      dirty
        bra     .done
.open:  cmp.w   sub_open,d0
        beq     .done
        move.w  d0,d7
        bsr     measure_menu                    ; → A2: the item's place, its menu
        moveq   #3,d6
        moveq   #0,d5
.walk:  move.w  (a2)+,d1
        move.l  (a2)+,a0
        cmp.w   d7,d5
        beq.s   .found
        moveq   #SEP_H,d2
        tst.w   d1
        beq.s   .next
        moveq   #ITEM_H,d2
.next:  add.w   d2,d6
        addq.w  #1,d5
        bra.s   .walk
.found: addq.l  #4,a0                           ; (after its title)
        move.l  a0,sub_items
        move.w  d7,sub_open
        move.w  #-1,sub_hover
        bsr     sub_render                      ; (its size too)
        move.w  menu_left,d0                    ; at the menu's right, or its left where there is
        add.w   menu_mw,d0                      ; no room
        subq.w  #4,d0
        move.w  d0,d1
        add.w   sub_mw,d1
        addq.w  #3,d1
        cmp.w   scr_w,d1
        ble.s   .xok
        move.w  menu_left,d0
        sub.w   sub_mw,d0
        addq.w  #4,d0
        bpl.s   .xok
        moveq   #0,d0
.xok:   move.w  d0,sub_left
        move.w  menu_top,d0                     ; level with its item
        add.w   d6,d0
        subq.w  #3,d0
        move.w  d0,d1
        add.w   sub_mh,d1
        addq.w  #4,d1
        cmp.w   scr_h,d1
        ble.s   .yok
        move.w  scr_h,d0
        sub.w   sub_mh,d0
        subq.w  #4,d0
        cmp.w   #MENU_H,d0
        bge.s   .yok
        moveq   #MENU_H,d0
.yok:   move.w  d0,sub_top
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Z set if the pointer (mouse_x, mouse_y) is on the open submenu
in_sub: movem.l d0-d1,-(sp)
        tst.w   sub_open
        bmi.s   .no
        move.w  mouse_x,d0
        sub.w   sub_left,d0
        bmi.s   .no
        cmp.w   sub_mw,d0
        bhs.s   .no
        move.w  mouse_y,d1
        sub.w   sub_top,d1
        bmi.s   .no
        cmp.w   sub_mh,d1
        bhs.s   .no
        cmp.w   d0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1
        rts

; The pointer on the submenu: its item under it lit (and its own in the menu) → Z set; Z clear if
; it is not on it
sub_hover_check:
        bsr     in_sub
        bne.s   .out
        movem.l d0-d1,-(sp)
        bsr     sub_item_at
        cmp.w   sub_hover,d0
        beq.s   .lit
        move.w  d0,sub_hover
        bsr     sub_render
        st      dirty
.lit:   move.w  sub_open,d0                     ; (its item in the menu kept lit)
        cmp.w   menu_hover,d0
        beq.s   .same
        move.w  d0,menu_hover
        bsr     render_menu
        st      dirty
.same:  movem.l (sp)+,d0-d1
        cmp.w   d0,d0                           ; (Z set)
.out:   rts

; The submenu's item at the pointer → D0 its index (−1 none), D1 its action
sub_item_at:
        movem.l d2-d3,-(sp)
        bsr     sub_swap
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        bsr     menu_item_at
        bsr     sub_swap
        movem.l (sp)+,d2-d3
        rts

; The submenu drawn into sub_buf (its size into sub_mw, sub_mh)
sub_render:
        bsr     sub_swap
        bsr     render_menu
        bra     sub_swap

; The menu's place, size, buffer and item lit swapped with the submenu's, its items made those
; measure_menu reads (and back again)
sub_swap:
        movem.l d0,-(sp)
        move.l  menu_buf,d0
        move.l  sub_buf,menu_buf
        move.l  d0,sub_buf
        move.w  menu_left,d0
        move.w  sub_left,menu_left
        move.w  d0,sub_left
        move.w  menu_top,d0
        move.w  sub_top,menu_top
        move.w  d0,sub_top
        move.w  menu_mw,d0
        move.w  sub_mw,menu_mw
        move.w  d0,sub_mw
        move.w  menu_mh,d0
        move.w  sub_mh,menu_mh
        move.w  d0,sub_mh
        move.w  menu_hover,d0
        move.w  sub_hover,menu_hover
        move.w  d0,sub_hover
        tst.l   menu_list
        bne.s   .back
        move.l  sub_items,menu_list
        bra.s   .done
.back:  clr.l   menu_list
.done:  movem.l (sp)+,d0
        rts

; The item of the open menu at the mouse (D0, D1 on the screen) → D0 = its index, or −1; D1 = its action
menu_item_at:
        movem.l d2-d6/a0/a2,-(sp)
        move.w  d0,d4
        move.w  d1,d5
        bsr     measure_menu
        sub.w   menu_left,d4
        bmi.s   .none
        cmp.w   menu_mw,d4
        bhs.s   .none
        sub.w   menu_top,d5
        subq.w  #3,d5
        bmi.s   .none
        moveq   #0,d6                           ; the item
.item:  move.w  (a2)+,d1
        bmi.s   .none
        move.l  (a2)+,a0
        moveq   #SEP_H,d2
        tst.w   d1
        beq.s   .size
        moveq   #ITEM_H,d2
.size:  cmp.w   d2,d5
        blt.s   .here
        sub.w   d2,d5
        addq.w  #1,d6
        bra.s   .item
.here:  tst.w   d1
        beq.s   .none                           ; a line
        move.w  d1,d5                           ; (one that cannot be chosen now: as nothing there)
        jsr     item_enabled
        bne.s   .none
        move.w  d6,d0
        bra.s   .done
.none:  moveq   #-1,d0
        moveq   #0,d1
.done:  movem.l (sp)+,d2-d6/a0/a2
        rts

; The menu whose name is at x D0 on the bar → D0, or −1
menu_title_at:
        movem.l d1-d3/a0-a1,-(sp)
        cmp.w   menu_end,d0                     ; right of the last: none
        bge.s   .none
        lea     menu_x,a1
        move.w  bar_menus,d1
        subq.w  #1,d1
.menu:  move.w  d1,d2
        add.w   d2,d2
        move.w  (a1,d2.w),d3
        subq.w  #8,d3
        cmp.w   d3,d0
        bge.s   .found
        dbf     d1,.menu
.none:  moveq   #-1,d0
        bra.s   .done
.found: tst.w   d1
        bne.s   .ok
        cmp.w   #8,d0                           ; left of the first: the star
        bge.s   .ok
        moveq   #-1,d0
        bra.s   .done
.ok:    move.w  d1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        rts
