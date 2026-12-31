; ════════════════════════════════════════════════════════════════════════
; The Dock: the drive and the favourites, the windows put away, and the Trash
; ════════════════════════════════════════════════════════════════════════

; → D0 = the Dock's top on the screen
dock_top:
        move.w  scr_h,d0
        sub.w   #DOCK_GAP+DOCK_H,d0
        rts

; → D0 = the bottom of the room for windows: above the Dock, or the screen's if the Dock hides
usable_bottom:
        tst.w   dock_hide
        beq.s   .dock
        move.w  scr_h,d0
        rts
.dock:  bsr     dock_top
        subq.w  #2,d0
        rts

; Each frame, if the Dock hides: out when the pointer reaches the screen's bottom (or a window is on
; its way into it or out of it, or it is pressed, or its menu is open), away again once the pointer
; is above it; a few lines a frame
dock_auto:
        movem.l d0-d2,-(sp)
        moveq   #0,d2                           ; where it should be: 0 out
        tst.w   dock_hide
        beq.s   .go
        tst.w   anim_win
        bpl.s   .go
        cmp.w   #DRAG_DOCK,drag
        beq.s   .go
        tst.w   dock_menu
        beq.s   .nomenu
        tst.w   menu_open
        bpl.s   .go
        clr.w   dock_menu
.nomenu:
        bsr     dock_top                        ; out: while the pointer is on it …
        tst.w   dock_off
        beq.s   .on
        move.w  scr_h,d0                        ; … away: once it is at the screen's bottom
        subq.w  #2,d0
.on:    cmp.w   mouse_y,d0
        ble.s   .go
        moveq   #DOCK_HIDDEN,d2
.go:    move.w  dock_off,d0
        cmp.w   d2,d0
        beq.s   .done
        blt.s   .down
        sub.w   #DOCK_STEP,d0
        cmp.w   d2,d0
        bge.s   .moved
        move.w  d2,d0
        bra.s   .moved
.down:  add.w   #DOCK_STEP,d0
        cmp.w   d2,d0
        ble.s   .moved
        move.w  d2,d0
.moved: move.w  d0,dock_off
        st      dirty
.done:  movem.l (sp)+,d0-d2
        rts

; Its icons laid out: what each is (dock_kind, dock_ref) and where (dock_ix), centred on the screen
dock_layout:
        movem.l d0-d3/a0-a2,-(sp)
        lea     dock_kind,a0
        lea     dock_ref,a1
        clr.b   (a0)+                           ; the drive
        clr.b   (a1)+
        moveq   #1,d0
        moveq   #0,d1
        bra.s   .fnext
.fav:   move.b  #1,(a0)+                        ; the favourites
        move.b  d1,(a1)+
        addq.w  #1,d0
        addq.w  #1,d1
.fnext: cmp.w   dock_favs,d1
        blo.s   .fav
        move.w  d0,dock_nfav
        lea     mini_order,a2                   ; the windows put away
        moveq   #0,d1
        bra.s   .mnext
.mini:  move.b  #2,(a0)+
        move.b  (a2)+,(a1)+
        addq.w  #1,d0
        addq.w  #1,d1
.mnext: cmp.w   mini_count,d1
        blo.s   .mini
        move.b  #3,(a0)+                        ; the Trash
        clr.b   (a1)+
        addq.w  #1,d0
        move.w  d0,dock_n
        moveq   #DOCK_SLOT,d1                   ; each icon's room: less if they would not fit
        move.w  d0,d2
        mulu.w  #DOCK_SLOT,d2
        add.w   #DOCK_SEP+8+16,d2
        cmp.w   scr_w,d2
        bls.s   .room
        moveq   #0,d1
        move.w  scr_w,d1
        sub.w   #DOCK_SEP+8+16,d1
        divu.w  d0,d1
.room:  move.w  d1,dock_slot
        move.w  d0,d2                           ; its width, and its left
        mulu.w  d1,d2
        add.w   #DOCK_SEP+8,d2
        move.w  d2,dock_w
        move.w  scr_w,d3
        sub.w   d2,d3
        asr.w   #1,d3
        move.w  d3,dock_x
        lea     dock_ix,a0                      ; each icon's room's left
        addq.w  #4,d3
        moveq   #0,d2
.pos:   cmp.w   dock_nfav,d2
        bne.s   .noline
        add.w   #DOCK_SEP,d3
.noline:
        move.w  d3,(a0)+
        add.w   d1,d3
        addq.w  #1,d2
        cmp.w   d0,d2
        blo.s   .pos
        movem.l (sp)+,d0-d3/a0-a2
        rts

; → D0 = the Dock's icon under the pointer, or −1 (N set); D1 = 1 if the pointer is on the Dock
dock_item_at:
        movem.l d2-d3/a0,-(sp)
        moveq   #-1,d0                          ; (not while it is away, or on its way)
        moveq   #0,d1
        tst.w   dock_off
        bne.s   .done
        bsr     dock_top
        move.w  mouse_y,d2
        sub.w   d0,d2
        moveq   #-1,d0
        moveq   #0,d1
        tst.w   d2
        bmi.s   .done
        cmp.w   #DOCK_H,d2
        bge.s   .done
        move.w  mouse_x,d2
        sub.w   dock_x,d2
        bmi.s   .done
        cmp.w   dock_w,d2
        bge.s   .done
        moveq   #1,d1
        lea     dock_ix,a0
        moveq   #0,d3
.item:  cmp.w   dock_n,d3
        bhs.s   .done
        move.w  mouse_x,d2
        sub.w   (a0)+,d2
        bmi.s   .other
        cmp.w   dock_slot,d2
        bge.s   .other
        move.l  d3,d0
        bra.s   .done
.other: addq.w  #1,d3
        bra.s   .item
.done:  tst.w   d0
        movem.l (sp)+,d2-d3/a0
        rts

; The Dock drawn into dock_buf: its panel, its icons (one pressed, or the Trash with an icon over
; it, a little darker), and over it the name of the one pointed at
render_dock:
        movem.l d0-d7/a0-a3,-(sp)
        jsr     blt_wait
        bsr     dock_layout
        move.l  dock_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        moveq   #DOCK_BUF_H,d2
        jsr     use_canvas
        moveq   #0,d0                           ; see-through, but for what is drawn
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #DOCK_BUF_H,d3
        moveq   #0,d4
        jsr     fill_rect
        move.w  dock_x,d0                       ; the panel, its edge lit while an icon would
        moveq   #DOCK_LABEL,d1                  ; be kept there
        move.w  dock_w,d2
        moveq   #DOCK_H,d3
        moveq   #C_BORDER,d4
        cmp.w   #2,dock_lit
        bne.s   .edge
        moveq   #C_ACCENT,d4
.edge:  jsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        jsr     dock_ground                     ; → D4
        jsr     fill_rect
        subq.w  #1,d0
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        jsr     round_corners
        lea     dock_ix,a0                      ; the line after the favourites
        move.w  dock_nfav,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        subq.w  #(DOCK_SEP/2)+1,d0
        moveq   #DOCK_LABEL+6,d1
        moveq   #1,d2
        moveq   #DOCK_H-12,d3
        moveq   #C_BORDER,d4
        jsr     fill_rect
        moveq   #0,d7                           ; the icons
.item:  cmp.w   dock_n,d7
        bhs     .items
        lea     dock_ix,a0
        move.w  d7,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d5                    ; its room's left
        lea     dock_ref,a0
        moveq   #0,d6
        move.b  (a0,d7.w),d6
        lea     dock_kind,a0
        moveq   #0,d4
        move.b  (a0,d7.w),d4
        cmp.w   dock_press,d7
        beq.s   .lit
        cmp.w   #3,d4
        bne.s   .unlit
        cmp.w   #1,dock_lit
        bne.s   .unlit
.lit:   move.w  d4,-(sp)
        move.w  d5,d0
        addq.w  #1,d0
        moveq   #DOCK_LABEL+2,d1
        move.w  dock_slot,d2
        subq.w  #2,d2
        moveq   #DOCK_H-4,d3
        moveq   #C_GREY,d4
        jsr     fill_rect
        jsr     dock_ground                     ; → D4
        jsr     round_corners_c
        move.w  (sp)+,d4
.unlit: move.w  dock_slot,d0                    ; its picture, in the middle of its room
        sub.w   #DOCK_ICON,d0
        asr.w   #1,d0
        add.w   d5,d0
        moveq   #DOCK_LABEL+((DOCK_H-DOCK_ICON)/2),d1
        tst.w   d4
        bne.s   .notdrive
        lea     icons+(I_DRIVE*1024),a0
        bra     .draw
.notdrive:
        cmp.w   #1,d4
        bne.s   .notfav
        move.w  d6,d2
        mulu.w  #PATH_MAX,d2
        lea     dock_paths,a0
        add.l   d2,a0
        move.l  a1,-(sp)
        sub.l   a1,a1                           ; (a path from the drive's top)
        jsr     file_icon
        move.l  (sp)+,a1
        bra.s   .draw
.notfav:
        cmp.w   #2,d4
        bne.s   .trash
        cmp.w   anim_win,d6                     ; a window on its way in: there once it is
        bne.s   .thumb
        tst.w   anim_out
        beq.s   .next
.thumb: movem.l d0-d4/a0/a3,-(sp)               ; a thin edge round its small picture
        move.l  d0,d4
        move.l  d6,d0
        jsr     win_ptr
        move.l  a0,a3
        bsr     thumb_size                      ; → D2, D3
        moveq   #DOCK_ICON,d0
        sub.w   d2,d0
        asr.w   #1,d0
        add.w   d4,d0
        subq.w  #1,d0
        moveq   #DOCK_ICON,d4
        sub.w   d3,d4
        asr.w   #1,d4
        add.w   d4,d1
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        moveq   #C_BORDERDARK,d4
        jsr     fill_rect
        movem.l (sp)+,d0-d4/a0/a3
        move.w  d6,d2
        mulu.w  #(DOCK_ICON*DOCK_ICON),d2
        lea     thumbs,a0
        add.l   d2,a0
        bra.s   .draw
.trash: lea     icons+(I_TRASH*1024),a0
        tst.w   trash_full
        beq.s   .draw
        lea     icons+(I_TRASHFULL*1024),a0
.draw:  moveq   #DOCK_ICON,d2
        moveq   #DOCK_ICON,d3
        jsr     draw_pic
.next:  addq.w  #1,d7
        bra     .item
.items: move.w  dock_hover,d0                   ; the name of the one pointed at, above it
        bmi     .done
        cmp.w   dock_n,d0
        bhs     .done
        lea     dock_ix,a0
        move.w  d0,d5
        add.w   d5,d5
        move.w  (a0,d5.w),d5
        move.w  dock_slot,d1
        lsr.w   #1,d1
        add.w   d1,d5                           ; its middle
        bsr     dock_name                       ; → A0
        lea     line_buf,a1
        move.w  #240,d0
        moveq   #0,d3
        jsr     fit_text
        lea     line_buf,a0
        jsr     text_width
        add.w   #12,d0
        move.w  d0,d2                           ; the label's width, its left
        move.w  d5,d0
        move.w  d2,d1
        lsr.w   #1,d1
        sub.w   d1,d0
        bpl.s   .l0
        moveq   #0,d0
.l0:    move.w  scr_w,d1
        sub.w   d2,d1
        cmp.w   d1,d0
        ble.s   .l1
        move.w  d1,d0
.l1:    moveq   #1,d1
        moveq   #FONT_H+6,d3
        moveq   #C_BORDER,d4
        jsr     fill_rect
        movem.w d0-d3,-(sp)
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_MENUBAR,d4
        jsr     fill_rect
        movem.w (sp)+,d0-d3
        jsr     round_corners
        addq.w  #6,d0
        addq.w  #3,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        lea     line_buf,a0
        jsr     draw_text
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The name of the Dock's icon D0 → A0
dock_name:
        movem.l d0-d1/a1/a3,-(sp)
        and.l   #$FFFF,d0
        lea     dock_ref,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        lea     dock_kind,a0
        move.b  (a0,d0.w),d0
        lea     txt_drive,a0
        beq.s   .done
        lea     txt_trash,a0
        cmp.b   #3,d0
        beq.s   .done
        cmp.b   #2,d0
        bne.s   .fav
        move.l  d1,d0                           ; a window: its title
        jsr     win_ptr
        move.l  a0,a3
        jsr     window_title
        bra.s   .done
.fav:   move.w  d1,d0                           ; a favourite: the last part of its path
        mulu.w  #PATH_MAX,d0
        lea     dock_paths,a0
        add.l   d0,a0
        bsr     last_part
.done:  movem.l (sp)+,d0-d1/a1/a3
        rts

; The last part of the path A0, without a / at its end → A0 (dock_namebuf)
last_part:
        movem.l d0/a1-a2,-(sp)
        move.l  a0,a2
        move.l  a0,a1
.scan:  move.b  (a1)+,d0
        beq.s   .end
        cmp.b   #'/',d0
        bne.s   .scan
        tst.b   (a1)                            ; a / not at the end: the part after it
        beq.s   .scan
        move.l  a1,a2
        bra.s   .scan
.end:   lea     dock_namebuf,a1
        moveq   #62,d0
.copy:  move.b  (a2)+,(a1)
        beq.s   .copied
        cmp.b   #'/',(a1)
        beq.s   .copied
        addq.l  #1,a1
        dbf     d0,.copy
.copied:
        clr.b   (a1)
        lea     dock_namebuf,a0
        movem.l (sp)+,d0/a1-a2
        rts

; The pointer moved: the name over the Dock's icon under it (none while a menu is open)
dock_hover_check:
        movem.l d0-d1,-(sp)
        moveq   #-1,d0
        tst.w   menu_open
        bpl.s   .set
        bsr     dock_item_at
.set:   cmp.w   dock_hover,d0
        beq.s   .same
        move.w  d0,dock_hover
        bsr     render_dock
        st      dirty
.same:  movem.l (sp)+,d0-d1
        rts

; The button let go after a press on the Dock: on the icon pressed, it is opened
dock_release:
        movem.l d0-d2,-(sp)
        move.w  dock_press,d2                   ; (D1 is dock_item_at's)
        move.w  #-1,dock_press
        bsr     render_dock
        st      dirty
        tst.w   dock_moved                      ; moved to another place: not opened
        bne.s   .done
        bsr     dock_item_at
        bmi.s   .done
        cmp.w   d2,d0
        bne.s   .done
        bsr     dock_open
.done:  movem.l (sp)+,d0-d2
        rts

; The button held on a Dock's icon: over another of its kind (a favourite, the drive not, or a window
; put away), it goes to that one's place, the others between moving over
dock_held:
        movem.l d0-d3/a0,-(sp)
        move.w  dock_press,d2
        bmi.s   .done
        bsr     dock_item_at                    ; → D0
        bmi.s   .done
        cmp.w   d2,d0
        beq.s   .done
        lea     dock_kind,a0
        move.b  (a0,d2.w),d3
        cmp.b   (a0,d0.w),d3                    ; (of its kind)
        bne.s   .done
        move.w  d0,d1                           ; D2 from, D1 to
        cmp.b   #1,d3
        bne.s   .notfav
        move.w  d2,d0                           ; a favourite: among the favourites (from 1, the drive 0)
        subq.w  #1,d0
        subq.w  #1,d1
        bsr     fav_move
        addq.w  #1,d1
        bra.s   .moved
.notfav:
        cmp.b   #2,d3
        bne.s   .done
        move.w  d2,d0                           ; a window put away: among them
        sub.w   dock_nfav,d0
        sub.w   dock_nfav,d1
        bsr     mini_move
        add.w   dock_nfav,d1
.moved: move.w  d1,dock_press
        move.w  #1,dock_moved
        bsr     dock_layout
        bsr     render_dock
        st      dirty
        st      cfg_dirty
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Favourite D0 to D1's place in dock_paths, those between moving over by one
fav_move:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  d0,d2
        bsr.s   .at
        lea     fav_tmp,a1
        bsr.s   .copy                           ; (it, kept)
.step:  cmp.w   d1,d2
        beq.s   .put
        move.w  d2,d3                           ; the next one towards D1 into its place
        cmp.w   d1,d2
        blo.s   .up
        subq.w  #1,d3
        bra.s   .next
.up:    addq.w  #1,d3
.next:  move.w  d3,d0
        bsr.s   .at
        move.l  a0,-(sp)
        move.w  d2,d0
        bsr.s   .at
        move.l  a0,a1
        move.l  (sp)+,a0
        bsr.s   .copy
        move.w  d3,d2
        bra.s   .step
.put:   move.w  d1,d0
        bsr.s   .at
        move.l  a0,a1
        lea     fav_tmp,a0
        bsr.s   .copy
        movem.l (sp)+,d0-d3/a0-a1
        rts
.at:    mulu.w  #PATH_MAX,d0                    ; (favourite D0's path → A0)
        lea     dock_paths,a0
        add.l   d0,a0
        rts
.copy:  movem.l d0/a0-a1,-(sp)                  ; (PATH_MAX bytes from A0 to A1)
        moveq   #(PATH_MAX/4)-1,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
        movem.l (sp)+,d0/a0-a1
        rts

; The window put away D0 to D1's place in mini_order, those between moving over by one
mini_move:
        movem.l d0-d3/a0,-(sp)
        lea     mini_order,a0
        move.b  (a0,d0.w),d3                    ; (it)
.step:  cmp.w   d1,d0
        beq.s   .put
        move.w  d0,d2
        cmp.w   d1,d0
        blo.s   .up
        subq.w  #1,d2
        bra.s   .next
.up:    addq.w  #1,d2
.next:  move.b  (a0,d2.w),(a0,d0.w)
        move.w  d2,d0
        bra.s   .step
.put:   move.b  d3,(a0,d1.w)
        movem.l (sp)+,d0-d3/a0
        rts

; The Dock's icon D0 opened: the drive, a favourite, a window put away (shown again), the Trash
dock_open:
        movem.l d0-d1/a0,-(sp)
        and.l   #$FFFF,d0
        cmp.w   dock_n,d0
        bhs.s   .done
        lea     dock_ref,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        lea     dock_kind,a0
        move.b  (a0,d0.w),d0
        bne.s   .notdrive
        lea     empty,a0
        jsr     open_window
        bra.s   .done
.notdrive:
        cmp.b   #1,d0
        bne.s   .notfav
        move.w  d1,d0
        mulu.w  #PATH_MAX,d0
        lea     dock_paths,a0
        add.l   d0,a0
        bsr     open_path
        bra.s   .done
.notfav:
        cmp.b   #2,d0
        bne.s   .trash
        move.l  d1,d0
        bsr     restore
        bra.s   .done
.trash: bsr     open_trash
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The file or folder A0 (from the drive's top) kept in the Dock, after the favourites there
dock_add:
        movem.l d0-d1/a0-a1,-(sp)
        lea     dock_paths,a1                   ; there already: nothing
        moveq   #0,d0
.find:  cmp.w   dock_favs,d0
        bhs.s   .new
        bsr     same_text
        beq.s   .done
        lea     PATH_MAX(a1),a1
        addq.w  #1,d0
        bra.s   .find
.new:   cmp.w   #DOCK_FAVS-1,d0
        bhs.s   .full
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        addq.w  #1,dock_favs
        bsr     render_dock
        st      cfg_dirty
        st      dirty
        bra.s   .done
.full:  bsr     beep
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The favourite the Dock's menu was for (dock_sel) taken out of it
dock_remove:
        movem.l d0-d1/a0-a2,-(sp)
        move.w  dock_sel,d1
        bmi.s   .done
        cmp.w   dock_n,d1
        bhs.s   .done
        lea     dock_kind,a0
        cmp.b   #1,(a0,d1.w)
        bne.s   .done
        lea     dock_ref,a0
        moveq   #0,d0
        move.b  (a0,d1.w),d0
        mulu.w  #PATH_MAX,d0
        lea     dock_paths,a1                   ; those after it moved down
        add.l   d0,a1
        lea     PATH_MAX(a1),a0
        lea     dock_paths+((DOCK_FAVS-1)*PATH_MAX),a2
.move:  cmp.l   a2,a0
        bhs.s   .moved
        move.b  (a0)+,(a1)+
        bra.s   .move
.moved: subq.w  #1,dock_favs
        bsr     render_dock
        st      cfg_dirty
        st      dirty
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; Window D0 put away into the Dock (not an alert or the About box): made small there, and on its
; way into it
minimize:
        movem.l d0-d2/a0-a1/a3,-(sp)
        and.l   #$FF,d0
        bsr     anim_end
        jsr     win_ptr
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq     .done
        tst.w   W_MINI(a3)
        bne     .done
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq     .cannot
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq     .cannot
        cmp.w   edit_win,d0                     ; a name edited in it: kept
        bne.s   .noedit
        move.l  d0,-(sp)
        moveq   #1,d0
        bsr     stop_edit
        move.l  (sp)+,d0
.noedit:
        clr.w   W_MPRESSED(a3)
        move.l  a3,a0
        jsr     render_window
        bsr     make_thumb
        bsr     unlist                          ; no longer shown …
        move.w  #1,W_MINI(a3)                   ; … but in the Dock
        lea     mini_order,a0
        move.w  mini_count,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,mini_count
        move.w  d0,anim_win                     ; on its way there, from where it was
        clr.w   anim_frame
        clr.w   anim_out
        lea     anim_from,a1
        bsr     win_rect
        bsr     render_dock                     ; (its place laid out: the last before the Trash)
        move.w  dock_n,d0
        subq.w  #2,d0
        lea     anim_to,a1
        bsr     slot_rect
        jsr     front                           ; the one now in front, drawn as such
        bmi.s   .nofront
        jsr     win_ptr
        jsr     render_window
.nofront:
        st      cfg_dirty
        st      dirty
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d2/a0-a1/a3
        rts

; Window D0 taken out of the Dock and on its way back to where it was, then in front
restore:
        movem.l d0-d2/a0-a1/a3,-(sp)
        and.l   #$FF,d0
        bsr     anim_end
        jsr     win_ptr
        move.l  a0,a3
        tst.w   W_MINI(a3)
        beq.s   .done
        lea     mini_order,a0                   ; where it is in the Dock: where it comes from
        moveq   #0,d1
.find:  cmp.w   mini_count,d1
        bhs.s   .done
        cmp.b   (a0,d1.w),d0
        beq.s   .found
        addq.w  #1,d1
        bra.s   .find
.found: move.l  d0,d2
        move.w  dock_nfav,d0
        add.w   d1,d0
        lea     anim_from,a1
        bsr     slot_rect
        move.l  d2,d0
        bsr     unmini                          ; (the Dock drawn without it)
        lea     anim_to,a1
        bsr     win_rect
        move.w  d0,anim_win
        clr.w   anim_frame
        move.w  #1,anim_out
        st      dirty
.done:  movem.l (sp)+,d0-d2/a0-a1/a3
        rts

; Window D0 no longer in the Dock
unmini:
        movem.l d1/a0,-(sp)
        lea     mini_order,a0
        move.w  mini_count,d1
        subq.w  #1,d1
        bmi.s   .done
.find:  cmp.b   (a0),d0
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .gone
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.gone:  subq.w  #1,mini_count
.done:  jsr     win_ptr
        clr.w   W_MINI(a0)
        bsr     render_dock
        movem.l (sp)+,d1/a0
        rts

; Window D0 taken out of the windows shown (zorder), if it is there
unlist:
        movem.l d1-d2/a0,-(sp)
        move.l  d0,d2
        lea     zorder,a0
        move.w  zcount,d1
        subq.w  #1,d1
        bmi.s   .done
.find:  cmp.b   (a0),d2
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .gone
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.gone:  subq.w  #1,zcount
.done:  movem.l (sp)+,d1-d2/a0
        rts

; Window A3's picture made small, as the Dock shows it: its size → D2, D3 (32 its longer side)
thumb_size:
        movem.l d0-d1,-(sp)
        moveq   #DOCK_ICON,d2
        moveq   #DOCK_ICON,d3
        move.w  W_W(a3),d0
        move.w  W_H(a3),d1
        cmp.w   d1,d0
        blo.s   .tall
        mulu.w  d1,d3
        divu.w  d0,d3
        bra.s   .sized
.tall:  mulu.w  d0,d2
        divu.w  d1,d2
.sized: and.l   #$FFFF,d2
        and.l   #$FFFF,d3
        cmp.w   #2,d2
        bhs.s   .wok
        moveq   #2,d2
.wok:   cmp.w   #2,d3
        bhs.s   .hok
        moveq   #2,d3
.hok:   movem.l (sp)+,d0-d1
        rts

; Window D0's picture made small (by the blitter) into its square in thumbs, in the middle of it
make_thumb:
        movem.l d0-d3/a0-a3,-(sp)
        jsr     win_ptr
        move.l  a0,a3
        lea     thumbs,a1
        and.l   #$FF,d0
        mulu.w  #(DOCK_ICON*DOCK_ICON),d0
        add.l   d0,a1
        move.l  a1,a0
        move.w  #((DOCK_ICON*DOCK_ICON)/4)-1,d1
.clr:   clr.l   (a0)+
        dbf     d1,.clr
        bsr     thumb_size                      ; → D2, D3
        moveq   #DOCK_ICON,d0
        sub.w   d2,d0
        asr.w   #1,d0
        ext.l   d0
        add.l   d0,a1
        moveq   #DOCK_ICON,d0
        sub.w   d3,d0
        asr.w   #1,d0
        mulu.w  #DOCK_ICON,d0
        add.l   d0,a1
        jsr     blt_wait
        lea     BLT,a2
        move.l  W_BUF(a3),BLT_SRC(a2)
        moveq   #0,d0
        move.w  W_W(a3),d0
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.l  a1,BLT_DST(a2)
        move.l  #DOCK_ICON,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        move.w  W_W(a3),BLT_SRC_W(a2)
        move.w  W_H(a3),BLT_SRC_H(a2)
        clr.w   BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)                   ; (its corners' 0s stay see-through)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        jsr     blt_wait
        movem.l (sp)+,d0-d3/a0-a3
        rts

; Window A3's place, cut to the screen → at A1: x, y, w, h
win_rect:
        movem.l d0-d3,-(sp)
        move.w  W_X(a3),d0
        move.w  W_Y(a3),d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        jsr     clip_screen
        tst.w   d2
        bgt.s   .wok
        moveq   #1,d2
.wok:   tst.w   d3
        bgt.s   .hok
        moveq   #1,d3
.hok:   movem.w d0-d3,(a1)
        movem.l (sp)+,d0-d3
        rts

; Where window A3's small picture is in the Dock as its icon D0 → at A1: x, y, w, h
slot_rect:
        movem.l d0-d4/a0,-(sp)
        lea     dock_ix,a0
        add.w   d0,d0
        move.w  (a0,d0.w),d4
        move.w  dock_slot,d0
        sub.w   #DOCK_ICON,d0
        asr.w   #1,d0
        add.w   d0,d4                           ; its square's left
        bsr     thumb_size                      ; → D2, D3
        moveq   #DOCK_ICON,d0
        sub.w   d2,d0
        asr.w   #1,d0
        add.w   d4,d0
        move.w  d0,(a1)
        bsr     dock_top
        addq.w  #(DOCK_H-DOCK_ICON)/2,d0
        moveq   #DOCK_ICON,d1
        sub.w   d3,d1
        asr.w   #1,d1
        add.w   d1,d0
        move.w  d0,2(a1)
        move.w  d2,4(a1)
        move.w  d3,6(a1)
        movem.l (sp)+,d0-d4/a0
        rts

; The window on its way into the Dock or out of it there at once: out of it, in front
anim_end:
        movem.l d0/a0,-(sp)
        moveq   #0,d0
        move.w  anim_win,d0
        bmi.s   .done
        move.w  #-1,anim_win
        tst.w   anim_out
        beq.s   .in
        jsr     push_front
        bra.s   .shown
.in:    bsr     render_dock                     ; its small picture there now
.shown: st      dirty
.done:  movem.l (sp)+,d0/a0
        rts

; The window on its way, scaled from anim_from to anim_to as far as it has come (anim_frame):
; faster and faster into the Dock, slower and slower out of it
draw_anim:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d6
        move.w  anim_frame,d6
        lsl.l   #8,d6
        divu.w  #ANIM_FRAMES,d6                 ; 0 – 256
        and.l   #$FFFF,d6
        tst.w   anim_out
        bne.s   .out
        mulu.w  d6,d6
        lsr.l   #8,d6
        bra.s   .eased
.out:   move.w  #256,d5
        sub.w   d6,d5
        mulu.w  d5,d5
        lsr.l   #8,d5
        move.w  #256,d6
        sub.w   d5,d6
.eased: lea     anim_from,a0
        lea     anim_to,a1
        lea     anim_now,a2
        moveq   #3,d7
.part:  move.w  (a0)+,d0
        move.w  (a1)+,d1
        sub.w   d0,d1
        muls.w  d6,d1
        asr.l   #8,d1
        add.w   d0,d1
        move.w  d1,(a2)+
        dbf     d7,.part
        moveq   #0,d0
        move.w  anim_win,d0
        jsr     win_ptr
        move.l  W_BUF(a0),a1
        move.w  W_W(a0),d5
        move.w  W_W(a0),d6
        move.w  W_H(a0),d7
        lea     anim_now,a2
        move.w  (a2)+,d0
        move.w  (a2)+,d1
        move.w  (a2)+,d2
        move.w  (a2)+,d3
        tst.w   d2
        bgt.s   .wok
        moveq   #1,d2
.wok:   tst.w   d3
        bgt.s   .hok
        moveq   #1,d3
.hok:   bsr     screen_blit_scaled
        movem.l (sp)+,d0-d7/a0-a3
        rts

; Picture A1 (D5 a line, D6 × D7) scaled into D0, D1, D2 × D3 on the screen being put together, its
; 0s left out (all of it on the screen)
screen_blit_scaled:
        movem.l d0-d1/a0/a2,-(sp)
        lea     BLT,a2
        jsr     blt_wait
        move.l  a1,BLT_SRC(a2)
        move.l  cv_screen,a0
        mulu.w  scr_w,d1
        add.l   d1,a0
        ext.l   d0
        add.l   d0,a0
        move.l  a0,BLT_DST(a2)
        moveq   #0,d0
        move.w  scr_w,d0
        move.l  d0,BLT_DST_STRIDE(a2)
        moveq   #0,d0
        move.w  d5,d0
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        move.w  d6,BLT_SRC_W(a2)
        move.w  d7,BLT_SRC_H(a2)
        clr.w   BLT_FORMAT(a2)
        move.w  #BLT_MASK,BLT_FLAGS(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        movem.l (sp)+,d0-d1/a0/a2
        rts
