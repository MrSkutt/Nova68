; ════════════════════════════════════════════════════════════════════════
; The menus held out with the right button: the bar has a title until it is pressed, anywhere; then
; the menus' names, each menu opening as the pointer comes to its name, and the item it is let go on
; is done. Pressed and let go at once, the button gives the menu of what is under the pointer, as it
; always does; an app that takes the button itself has it too. The look says it (menus held), or the
; Control Panel (menu_way)
; ════════════════════════════════════════════════════════════════════════

; Z clear if the menus are the right button's
menus_held:
        move.l  d0,-(sp)
        move.w  menu_way,d0                     ; 1 always shown, 2 held; 0 as the look has it
        subq.w  #1,d0
        bpl.s   .said
        move.w  look_menus,d0
.said:  tst.w   d0
        movem.l (sp)+,d0                        ; (the flags as they are)
        rts

; Z set if the bar has its title and not the menus' names
bar_titled:
        bsr.s   menus_held
        beq.s   .no
        tst.w   rmenu                           ; (the button held)
        bne.s   .out
        tst.w   menu_open                       ; (one opened with the left)
        bmi.s   .yes
        cmp.w   #MENUS,menu_open
        blo.s   .no
.yes:   cmp.w   d0,d0
        rts
.no:    move.w  #1,-(sp)                        ; (Z clear)
        addq.l  #2,sp
.out:   rts

; The bar's title, on the canvas
draw_title:
        movem.l d0-d4/a0,-(sp)
        lea     txt_m_novaos,a0
        moveq   #34,d0
        moveq   #(MENU_H-FONT_H)/2,d1
        jsr     bar_ink                         ; → D2
        moveq   #1,d3
        jsr     draw_text
        lea     txt_holdright,a0
        add.w   #18,d0
        moveq   #0,d3
        jsr     draw_text
        movem.l (sp)+,d0-d4/a0
        rts

; The right button (D0 = 2), or a Ctrl+click (1), pressed
right_press:
        bsr     menus_held
        bne.s   .held
        jmp     context_press
.held:  movem.l d0-d1/a0/a3,-(sp)
        tst.w   menu_open                       ; a menu open: shut first
        bmi.s   .shut
        moveq   #-1,d0
        jsr     open_menu
.shut:  move.l  (sp),d0
        move.w  d0,rmenu
        clr.w   ctx_held
        clr.w   rgone
        move.w  mouse_x,rpress_x
        move.w  mouse_y,rpress_y
        tst.w   edit_win                        ; a name being edited: kept
        bmi.s   .noedit
        moveq   #1,d0
        jsr     stop_edit
.noedit:
        bsr     app_has_it                      ; an app that takes the button: its as well
        bne.s   .notapp
        move.w  #1,rgone
        move.l  (sp),d0
        jsr     context_press
.notapp:
        jsr     render_bar
        st      dirty
        movem.l (sp)+,d0-d1/a0/a3
        rts

; Z set if the pointer is in the contents of an app that takes the right button
app_has_it:
        movem.l d0-d2/a0/a3,-(sp)
        cmp.w   #MENU_H,mouse_y
        blt.s   .no
        jsr     dock_item_at
        tst.w   d1
        bne.s   .no
        jsr     window_at
        bmi.s   .no
        jsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .no
        move.w  mouse_y,d1
        sub.w   W_Y(a3),d1
        cmp.w   #TITLE_H,d1
        blt.s   .no
        jsr     app_flags                       ; → D0
        btst    #3,d0
        beq.s   .no
        cmp.w   d0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d2/a0/a3
        rts

; The button held (every turn): the menu whose name the pointer is on opened
right_follow:
        tst.w   rmenu
        beq.s   .none
        movem.l d0-d1,-(sp)
        move.w  mouse_x,d0                      ; moved from where it was pressed: no click
        sub.w   rpress_x,d0
        addq.w  #2,d0
        cmp.w   #4,d0
        bhi.s   .moved
        move.w  mouse_y,d0
        sub.w   rpress_y,d0
        addq.w  #2,d0
        cmp.w   #4,d0
        bls.s   .still
.moved: move.w  #1,rgone
.still: cmp.w   #MENU_H,mouse_y
        bge.s   .done
        move.w  #1,rgone
        move.w  mouse_x,d0
        jsr     menu_title_at
        tst.w   d0
        bmi.s   .done
        cmp.w   menu_open,d0
        beq.s   .done
        clr.w   ctx_held                        ; (one at the pointer, an app's: left)
        clr.w   ctx_app
        jsr     open_menu
.done:  movem.l (sp)+,d0-d1
.none:  rts

; The button D0 (as in right_press) let go
right_release:
        cmp.w   rmenu,d0
        beq.s   .held
        cmp.w   ctx_held,d0
        bne.s   .none
        jmp     context_release
.none:  rts
.held:  movem.l d0-d3,-(sp)
        clr.w   rmenu
        move.w  menu_open,d3
        bpl.s   .open
        tst.w   rgone                           ; pressed and let go: the menu of what is there, which
        bne     .bar                            ; stays
        jsr     context_press
        jsr     context_release
        bra.s   .bar
.open:  cmp.w   #MENUS,d3                       ; one an app has opened at the pointer
        blo.s   .menu
        cmp.w   ctx_held,d0
        bne.s   .bar
        jsr     context_release
        bra.s   .bar
.menu:  moveq   #0,d2                           ; one of the bar's: its item under the pointer
        cmp.w   #MENU_H,mouse_y
        blt.s   .shut
        jsr     in_sub
        bne.s   .main
        jsr     sub_item_at
        bra.s   .item
.main:  move.w  mouse_x,d0
        move.w  mouse_y,d1
        jsr     menu_item_at
.item:  tst.w   d0
        bmi.s   .shut
        cmp.w   #MENU_SUB,d1
        beq.s   .shut
        move.w  d1,d2
.shut:  moveq   #-1,d0
        jsr     open_menu
        move.w  d2,d0
        beq.s   .done
        cmp.w   #APP_SLOT,d3                    ; (an app's: given to it)
        bhs.s   .app
        jsr     do_action
        bra.s   .done
.app:   jsr     app_menu_event
        bra.s   .done
.bar:   jsr     render_bar
        st      dirty
.done:  movem.l (sp)+,d0-d3
        rts

txt_holdright:
        dc.b    "Hold the right button for the menus",0
        even
