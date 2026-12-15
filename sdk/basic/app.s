; Nova 68 Basic – a program that is an app (APP "x.form"): NovaOS runs it in a window of its own.
;
; The compiler (src/Nova68.Basic) makes the app's header, its main program (nb_main, which runs
; when its window opens and returns), and for each of its forms (APP's, then each FORM "y.form"
; names) a descriptor in nb_fds (FD_…): the form, its values (a long for each id), room for their
; texts, how many ids there are, for each id the PROC its click calls or 0, a field's change and
; Return, a stepper's > and <, the form's file name, and for each name more than one form has its id
; in this one. Then PROC Tick's (nb_tick), PROC Key's (nb_keyproc) and PROC Draw's (nb_drawproc). It includes this file after
; the runtime.
;
; NovaOS calls rt_app_event with what happens: the form shown (rt_fd) is drawn as the ROM draws it,
; with its values; a press on a control sets its value (a box ticked, a segment or option, the
; slider's, a list's or a popup's item) and calls its PROC Name_Click (a stepper's Name_Down or
; Name_Up first); the slider held goes on so, and a list's scroll bar; the wheel scrolls the list
; under the pointer; a popup pressed opens its menu, a press elsewhere closes it; PROC Tick each
; frame. PROC Draw draws on the window's contents before its form is drawn over them (FORM REDRAW
; asks for it again). A field pressed has the cursor: what is typed goes into it (PROC Name_Change after each
; change, PROC Name_Enter at Return), other keys to PROC Key(C%, K%). Whatever the program changes
; (CONTROL TEXT, CONTROL VALUE) is drawn again; FORM shows another form, the window its size.
;
; A control as the program has it (ID_NAME): its id, its form's number in the upper word (0 the
; first); $FFFF there for a name more than one form has, its number in the lower word: the control
; of that name in the form shown. rt_cfd is the form whose control is dealt with.
;
; Its windows: NovaOS's, its first, and those it opens (FORM OPEN, FORM DIALOG: ROM_APPWINDOW), each
; event's in D4 (rt_curwin); rt_win the form each shows (rt_fd the one whose event it is), each form
; in one window at most (FD_WIN).

RT_APP_PERM     equ     $100000                 ; arrays and loaded files: 1 MB …
RT_APP_HEAP     equ     $200000                 ; … and strings, 2 MB, in its room (APP_MEMORY)
RT_APP_MEMORY   equ     (RT_APP_PERM+RT_APP_HEAP)
RT_APP_TEXT     equ     64                      ; a control's text, with its 0
; a form's descriptor (nb_fds)
FD_FORM         equ     0                       ; L  the form
FD_VALUES       equ     4                       ; L  its values, a long for each id
FD_TEXTS        equ     8                       ; L  room for their texts, RT_APP_TEXT each
FD_COUNT        equ     12                      ; L  its ids
FD_CLICKS       equ     16                      ; L  for each id the PROC its press calls, or 0 …
FD_CHANGES      equ     20                      ; L  … a field's change …
FD_ENTERS       equ     24                      ; L  … a field's Return …
FD_UPS          equ     28                      ; L  … a stepper's > …
FD_DOWNS        equ     32                      ; L  … and its <
FD_NAME         equ     36                      ; L  its file's name ("settings.form")
FD_SHARED       equ     40                      ; L  for each name more than one form has, its id here (W), 0 none
FD_FOCUS        equ     44                      ; W  the field with the cursor, 0 none
FD_POPUP        equ     46                      ; W  the popup whose menu is open, 0 none
FD_WIN          equ     48                      ; W  the window it is shown in (0 the first), −1 none
FD_SIZE         equ     52
RT_WINS         equ     16                      ; the app's windows: its first, and 15 of its own
RT_WTITLE       equ     64                      ; a later window's title, with its 0
RT_MENU_MAX     equ     20                      ; POPUP's items and lines, at most …
RT_MENU_TEXT    equ     40                      ; … each one's text, with its 0

; D0 = what happened (EV_…), D1, D2, D3 its values → D0 = the answer
rt_app_event:
        move.l  sp,rt_app_sp                    ; (END and errors come back to here)
        clr.l   rt_app_dirty
        clr.w   rt_menu_n                       ; (POPUP's items: none yet)
        bsr     rt_app_nocanvas                 ; (drawing is for PROC Draw only)
        cmp.l   #EV_OPEN,d0
        beq     .open
        cmp.l   #RT_WINS,d4                     ; the window it happened in: the form it shows
        bhs     .none
        move.w  d4,rt_curwin
        lea     rt_win,a0
        move.l  d4,d5
        lsl.l   #2,d5
        move.l  (a0,d5.l),d5
        beq     .none                           ; (one closed: no more)
        move.l  d5,rt_fd
        move.l  d5,rt_cfd                       ; (its controls)
        cmp.l   #EV_DRAW,d0
        beq     .draw
        cmp.l   #EV_CLOSE,d0
        beq     .close
        tst.l   rt_app_dead
        bne     .none
        cmp.l   #EV_PRESS,d0
        beq     .press
        cmp.l   #EV_DRAG,d0
        beq     .drag
        cmp.l   #EV_MENU,d0
        beq     .menu
        cmp.l   #EV_TICK,d0
        beq     .tick
        cmp.l   #EV_KEY,d0
        beq     rt_app_key
        cmp.l   #EV_SCROLL,d0
        beq     .scroll
.none:  moveq   #0,d0
        rts
.draw:  tst.l   rt_app_dead                     ; PROC Draw: on the window's contents, under its form
        bne     .form
        move.l  nb_drawproc,d0
        beq     .form
        bsr     rt_app_canvas
        move.l  nb_drawproc,a0
        jsr     (a0)
        bsr     rt_app_nocanvas
        clr.l   rt_app_dirty                    ; (drawn now: what it changed is in this drawing)
.form:  bsr     rt_cform                        ; its form, with its values, the field's cursor
        moveq   #0,d1
        move.w  FD_FOCUS(a1),d1
        move.l  FD_VALUES(a1),a1
        rom     ROM_FORMDRAW
        bra     .none
.close: moveq   #0,d0                           ; one of its own closed (its close button): no form there
        move.w  rt_curwin,d0
        beq     .none
        bsr     rt_win_gone
        bra     .none
.open:  bsr     rt_app_init                     ; its main program
        jsr     nb_main
        bra     rt_app_answer
.press: clr.w   rt_app_free
        move.l  d1,rt_app_x                     ; (the point, for PROC Press)
        move.l  d2,rt_app_y
        btst    #5,d3                           ; the right button (or Ctrl+click): PROC Press, B% 2
        beq     .left
        clr.w   rt_app_held
        moveq   #2,d0
        bra     .pressproc
.left:  bsr     rt_cform                        ; the control pressed
        move.l  FD_VALUES(a1),a1
        rom     ROM_FORMHIT
        move.w  d0,rt_app_held
        move.l  rt_fd,a0
        move.w  FD_POPUP(a0),d1                 ; a popup's menu open: a press elsewhere closes it
        beq     .nopop
        cmp.w   d0,d1
        beq     .nopop
        bsr     rt_popup_close
        clr.w   rt_app_held                     ; (the press was the menu's)
        bra     rt_app_answer
.nopop: tst.w   d0                              ; (none: no field has the cursor)
        bne     .hit
        tst.w   FD_FOCUS(a0)
        beq     .free
        clr.w   FD_FOCUS(a0)
        move.l  #1,rt_app_dirty
.free:  move.w  #1,rt_app_free                  ; on no control: PROC Press, B% 1 (5 a double-click)
        moveq   #1,d0
        btst    #4,d3
        beq     .pressproc
        moveq   #5,d0
.pressproc:
        move.l  nb_pressproc,d4                 ; PROC Press(X%, Y%, B%)
        beq     rt_app_answer
        move.l  d4,a0
        move.l  rt_app_x,-(sp)
        move.l  rt_app_y,-(sp)
        move.l  d0,-(sp)
        jsr     (a0)
        lea     12(sp),sp
        bra     rt_app_answer
.hit:
        bsr     rt_app_click
        bra     rt_app_answer
.menu:  move.l  nb_menuproc,d0                  ; an item of POPUP's menu: PROC Menu(N%)
        beq     .none
        move.l  d0,a0
        and.l   #$FFFF,d1
        move.l  d1,-(sp)
        jsr     (a0)
        addq.l  #4,sp
        bra     rt_app_answer
.drag:  tst.w   rt_app_free                     ; pressed on no control: PROC Drag(X%, Y%) while held
        beq     .ctl
        move.l  nb_dragproc,d0
        beq     .none
        move.l  d0,a0
        move.l  d1,-(sp)
        move.l  d2,-(sp)
        jsr     (a0)
        addq.l  #8,sp
        bra     rt_app_answer
.ctl:   bsr     rt_cform                        ; the slider held: its value follows the pointer
        move.l  FD_VALUES(a1),a1
        rom     ROM_FORMHIT
        tst.w   d0
        beq     .none
        cmp.w   rt_app_held,d0
        bne     .none
        move.l  d0,d4
        moveq   #0,d1
        move.w  d0,d1
        rom     ROM_FORMFIND
        tst.l   d0
        beq     .none
        move.l  d0,a0
        cmp.b   #FK_LIST,CTL_KIND(a0)           ; a list's scroll bar held: it scrolls on
        bne     .notlist
        btst    #31,d4
        beq     .none
        move.l  d4,d0
        bsr     rt_app_click
        bra     rt_app_answer
.notlist:
        cmp.b   #FK_SLIDER,CTL_KIND(a0)
        bne     .none
        move.l  d4,d0                           ; (a value of its own: called)
        bsr     rt_app_value_at                 ; → A1
        move.l  d4,d2
        swap    d2
        and.l   #$FFFF,d2
        cmp.l   (a1),d2
        beq     .none
        move.l  d4,d0
        bsr     rt_app_click
        bra     rt_app_answer
.scroll:                                        ; the wheel: the list under the pointer scrolls
        move.l  d1,d4
        move.l  d2,d1
        move.l  d3,d2
        bsr     rt_cform
        move.l  FD_VALUES(a1),a1
        rom     ROM_FORMHIT
        tst.w   d0
        beq     .none
        moveq   #0,d1
        move.w  d0,d1
        move.l  d1,d0
        bsr     rt_ctl_kind
        cmp.l   #FK_LIST,d0
        bne     .none
        move.l  d1,d0
        bsr     rt_app_value_at
        move.w  (a1),d0                         ; its first shown (the ROM keeps it as far as it goes)
        add.w   d4,d0
        bpl     .top
        moveq   #0,d0
.top:   move.w  d0,(a1)
        move.l  #1,rt_app_dirty
        bra     rt_app_answer
.tick:  move.l  nb_tick,d0
        beq     .none
        move.l  d0,a0
        jsr     (a0)
        ; (on)

; → D0: drawn again if anything changed (all its windows: a control of another may have); the
; window the form's size if another is shown (APP_RESIZE, A1 its size: its width in the upper word,
; its height in the lower)
rt_app_answer:
        moveq   #0,d0
        tst.l   rt_lprn_open                    ; LPRINT END: the printout watched in the Printer
        beq     .menu
        clr.l   rt_lprn_open
        move.l  #APP_OPEN|APP_RELOAD,d0
        lea     rt_lprn_path,a0
.menu:  tst.w   rt_menu_n                       ; POPUP: its menu at the pointer
        beq     .dirty
        or.w    #APP_POPUP,d0
        lea     rt_menu,a0
.dirty: tst.l   rt_app_dirty
        beq     .size
        or.w    #APP_REDRAW|APP_REDRAWALL,d0
.size:  tst.l   rt_app_resize
        beq     .done
        clr.l   rt_app_resize
        or.w    #APP_RESIZE,d0
        move.l  rt_fd,a1
        move.l  FD_FORM(a1),a1
        move.l  FORM_W(a1),a1
.done:  rts

; PROC Draw's drawing (PLOT, LINE, BOX, BAR, CIRCLE, FILL, TEXT, CLSG …) goes to the window's contents,
; 0, 0 their top left, clipped to them; SCREEN WIDTH and SCREEN HEIGHT are their size
rt_app_canvas:
        movem.l d0-d1,-(sp)
        moveq   #0,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,rt_gscr
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,rt_gstride
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,rt_gw
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,rt_gh
        movem.l (sp)+,d0-d1
        rts

; Outside PROC Draw there is nothing to draw on: all of it is outside
rt_app_nocanvas:
        clr.l   rt_gw
        clr.l   rt_gh
        rts

; FORM REDRAW: its windows drawn again after this event (PROC Draw called), as for a control changed
rt_app_redraw:
        move.l  #1,rt_app_dirty
        rts

; → A0: the form of the form dealt with (rt_cfd), A1 its descriptor
rt_cform:
        move.l  rt_cfd,a1
        move.l  FD_FORM(a1),a0
        rts

; A press on the control D0 (its id, in the upper word the part pressed): its value as a box, segments
; or a slider have it, and its PROC called
rt_app_click:
        moveq   #0,d1
        move.w  d0,d1                           ; its id
        beq     .done
        move.l  rt_cfd,a0
        cmp.l   FD_COUNT(a0),d1
        bhi     .done
        move.l  d0,d2
        swap    d2
        and.l   #$FFFF,d2                       ; the part
        move.l  FD_FORM(a0),a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq     .done
        move.l  d0,a2
        move.l  d1,d0
        bsr     rt_app_value_at                 ; → A1
        moveq   #0,d0                           ; a field: it has the cursor; anything else: none has
        cmp.b   #FK_FIELD,CTL_KIND(a2)
        bne     .focus
        move.w  d1,d0
.focus: move.l  rt_cfd,a0
        cmp.w   FD_FOCUS(a0),d0
        beq     .focused
        move.w  d0,FD_FOCUS(a0)
        move.l  #1,rt_app_dirty
.focused:
        move.b  CTL_KIND(a2),d0
        cmp.b   #FK_CHECKBOX,d0
        bne     .notbox
        tst.l   (a1)                            ; ticked, or not
        seq     d0
        and.l   #1,d0
        move.l  d0,(a1)
        bra     .changed
.notbox:
        cmp.b   #FK_SEGMENTS,d0
        beq     .part
        cmp.b   #FK_RADIO,d0
        beq     .part
        cmp.b   #FK_LIST,d0
        beq     .list
        cmp.b   #FK_POPUP,d0
        beq     .popup
        cmp.b   #FK_STEPPER,d0
        beq     .stepper
        cmp.b   #FK_SLIDER,d0
        bne     .call
.part:  move.l  d2,(a1)
        bra     .changed
.list:  cmp.w   #$FFFF,d2                       ; a list: below its last, nothing
        beq     .done
        btst    #15,d2
        bne     .scrollto
        move.w  d2,2(a1)                        ; the one chosen (the first shown kept)
        bra     .changed
.scrollto:
        and.w   #$7FFF,d2                       ; its scroll bar: shown from there
        move.w  d2,(a1)
        move.l  #1,rt_app_dirty
        bra     .done
.popup: cmp.w   #$FFFF,d2                       ; a popup itself: its menu opened, or closed
        bne     .pick
        tst.w   (a1)
        bne     .shut
        bsr     rt_popup_close                  ; (another's closed)
        move.w  #1,(a1)
        move.l  rt_fd,a0
        move.w  d1,FD_POPUP(a0)
        move.l  #1,rt_app_dirty
        bra     .done
.shut:  bsr     rt_popup_close
        bra     .done
.pick:  move.w  d2,2(a1)                        ; an item in its menu: chosen, the menu closed
        clr.w   (a1)
        move.l  rt_fd,a0
        clr.w   FD_POPUP(a0)
        bra     .changed
.stepper:
        move.l  rt_cfd,a0                       ; a stepper: PROC Name_Down (<) or Name_Up (>) first
        move.l  FD_DOWNS(a0),a0
        cmp.w   #$FFFF,d2
        beq     .side
        move.l  rt_cfd,a0
        move.l  FD_UPS(a0),a0
.side:  move.l  d1,d0
        lsl.l   #2,d0
        move.l  -4(a0,d0.l),d0
        beq     .call
        move.l  d0,a0
        move.l  d1,-(sp)
        move.l  rt_cfd,-(sp)
        jsr     (a0)
        move.l  (sp)+,rt_cfd
        move.l  (sp)+,d1
        bra     .call
.changed:
        move.l  #1,rt_app_dirty
.call:  move.l  rt_cfd,a0                       ; its PROC
        move.l  FD_CLICKS(a0),a0
        move.l  d1,d0
        lsl.l   #2,d0
        move.l  -4(a0,d0.l),d0
        beq     .done
        move.l  d0,a0
        jsr     (a0)
.done:  rts

; The popup whose menu is open (in the form rt_fd): closed
rt_popup_close:
        movem.l d0/a1,-(sp)
        move.l  rt_cfd,-(sp)
        move.l  rt_fd,rt_cfd
        move.l  rt_fd,a1
        moveq   #0,d0
        move.w  FD_POPUP(a1),d0
        beq     .done
        clr.w   FD_POPUP(a1)
        bsr     rt_app_value_at
        clr.w   (a1)
        move.l  #1,rt_app_dirty
.done:  move.l  (sp)+,rt_cfd
        movem.l (sp)+,d0/a1
        rts

; Control D0's kind (FK_…) → D0, 0 if there is none; the rest kept
rt_ctl_kind:
        movem.l d1/a0-a1,-(sp)
        move.l  d0,d1
        bsr     rt_cform
        rom     ROM_FORMFIND
        tst.l   d0
        beq     .none
        move.l  d0,a0
        moveq   #0,d0
        move.b  CTL_KIND(a0),d0
.none:  movem.l (sp)+,d1/a0-a1
        rts

RT_CHOICES      equ     (1<<FK_SEGMENTS)|(1<<FK_RADIO)|(1<<FK_LIST)|(1<<FK_POPUP)  ; items, one chosen
RT_CHOSEN_W     equ     (1<<FK_LIST)|(1<<FK_POPUP)      ; (the one chosen in the value's low word)

; Is control D0 one of the kinds D1 (a mask)? → Z clear if so; the rest kept
rt_ctl_is:
        move.l  d0,-(sp)
        bsr     rt_ctl_kind
        btst    d0,d1
        movem.l (sp)+,d0                        ; (the flags kept)
        rts

; A key (D1 a character, or 0 and D2 a key; D3 the keys held): into the field with the cursor, or
; to PROC Key(C%, K%)
rt_app_key:
        move.l  d1,d5
        move.l  d2,d6
        and.l   #$FFFF,d6
        tst.l   d5                              ; (a control character: its key follows)
        beq     .notctl
        cmp.l   #32,d5
        blo     .none
        cmp.l   #127,d5
        beq     .none
.notctl:
        moveq   #0,d0
        move.l  rt_fd,a0
        move.w  FD_FOCUS(a0),d0
        beq     .tokey
        btst    #3,d3                           ; (with Cmd, or Ctrl alone: not typed)
        bne     .tokey
        move.w  d3,d1
        and.w   #MOD_CTRL|MOD_ALT,d1
        cmp.w   #MOD_CTRL,d1
        beq     .tokey
        tst.l   d5
        beq     .fkey
        move.l  d5,d1                           ; a character: typed into the field
        bsr     rt_field_type
        bra     .changed
.fkey:  cmp.w   #KEY_BACKSPACE,d6
        bne     .notbs
        bsr     rt_field_back
.changed:
        move.l  rt_cfd,a0                       ; PROC Name_Change
        move.w  FD_FOCUS(a0),d0
        move.l  FD_CHANGES(a0),a0
        bra     .call
.notbs: cmp.w   #KEY_RETURN,d6
        beq     .enter
        cmp.w   #KEY_ENTER,d6
        bne     .tokey
.enter: move.l  rt_cfd,a0                       ; PROC Name_Enter
        move.w  FD_FOCUS(a0),d0
        move.l  FD_ENTERS(a0),a0
.call:  and.l   #$FFFF,d0
        subq.l  #1,d0
        lsl.l   #2,d0
        move.l  (a0,d0.l),d0
        beq     rt_app_answer
        move.l  d0,a0
        jsr     (a0)
        bra     rt_app_answer
.tokey: move.l  nb_keyproc,d0                   ; PROC Key(C%, K%)
        beq     rt_app_answer
        move.l  d0,a0
        move.l  d5,-(sp)
        move.l  d6,-(sp)
        jsr     (a0)
        addq.l  #8,sp
        bra     rt_app_answer
.none:  moveq   #0,d0
        rts

; POPUP's item A0 (a string; "-" a line between): added to its menu, its number (from 1, the
; lines not counted) what PROC Menu(N%) is given
rt_menu_add:
        movem.l d0-d2/a1-a2,-(sp)
        moveq   #0,d0
        move.w  rt_menu_n,d0
        cmp.w   #RT_MENU_MAX,d0
        bhs     .done
        lea     rt_menu,a1                      ; its place: id.w, text.l
        move.l  d0,d1
        mulu.w  #6,d1
        add.l   d1,a1
        lea     rt_menu_text,a2                 ; its text's
        move.l  d0,d1
        mulu.w  #RT_MENU_TEXT,d1
        add.l   d1,a2
        moveq   #0,d1
        cmp.l   #0,a0
        beq     .empty
        move.l  4(a0),d1
        lea     8(a0),a0
.empty: cmp.l   #1,d1                           ; "-": a line
        bne     .item
        cmp.b   #'-',(a0)
        bne     .item
        clr.w   (a1)+
        clr.l   (a1)+
        bra     .end
.item:  addq.w  #1,rt_menu_id
        move.w  rt_menu_id,(a1)+
        move.l  a2,(a1)+
        cmp.l   #RT_MENU_TEXT-1,d1
        bls     .copy
        moveq   #RT_MENU_TEXT-1,d1
        bra     .copy
.cp:    move.b  (a0)+,(a2)+
.copy:  dbf     d1,.cp
        clr.b   (a2)
.end:   move.w  #-1,(a1)
        addq.w  #1,rt_menu_n
.done:  movem.l (sp)+,d0-d2/a1-a2
        rts

; POPUP begun: its items so far forgotten
rt_menu_new:
        clr.w   rt_menu_n
        clr.w   rt_menu_id
        rts

; Control D0's text place (its form's room for texts) → A2
rt_text_at:
        move.l  d1,-(sp)
        moveq   #0,d1
        move.w  d0,d1
        subq.l  #1,d1
        mulu.w  #RT_APP_TEXT,d1
        move.l  rt_cfd,a2
        move.l  FD_TEXTS(a2),a2
        add.l   d1,a2
        move.l  (sp)+,d1
        rts

; Field D0's text in its own place, its value pointing there → A2 (its text there)
rt_field_own:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     rt_text_at                      ; → A2
        bsr     rt_app_value_at                 ; → A1 (D0 the id)
        cmp.l   (a1),a2
        beq     .done
        move.l  a1,-(sp)                        ; (its value's place)
        clr.b   (a2)
        move.l  (a1),d1                         ; its text as it was: its value's, or its form's
        bne     .copy
        move.l  d0,d1
        bsr     rt_cform
        rom     ROM_FORMFIND
        tst.l   d0
        beq     .own
        move.l  d0,a1
        move.l  CTL_TEXT(a1),d1
        beq     .own
        add.l   a0,d1
.copy:  move.l  d1,a0
        move.l  a2,a1
        moveq   #RT_APP_TEXT-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
.own:   move.l  (sp)+,a1
        move.l  a2,(a1)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The letter D1 (Unicode) typed into field D0, if there is room
rt_field_type:
        bsr     rt_field_own                    ; → A2
        move.l  a2,a1
.end:   tst.b   (a1)+
        bne     .end
        subq.l  #1,a1
        move.l  a1,d2                           ; room for its bytes?
        sub.l   a2,d2
        lea     rt_app_utf,a0
        move.l  d1,d0
        bsr     rt_app_utf8                     ; → D1, its bytes
        add.l   d1,d2
        cmp.l   #RT_APP_TEXT-1,d2
        bhi     .done
        subq.w  #1,d1
.cp:    move.b  (a0)+,(a1)+
        dbf     d1,.cp
        clr.b   (a1)
        move.l  #1,rt_app_dirty
.done:  rts

; Field D0's last letter out
rt_field_back:
        bsr     rt_field_own
        move.l  a2,a1
.end:   tst.b   (a1)+
        bne     .end
        subq.l  #1,a1
.back:  cmp.l   a2,a1
        beq     .done
        move.b  -(a1),d0
        clr.b   (a1)
        and.b   #$C0,d0
        cmp.b   #$80,d0                         ; (a later byte of a letter: further back)
        beq     .back
        move.l  #1,rt_app_dirty
.done:  rts

; The letter D0 (Unicode) as UTF-8 at A0 → D1, its bytes (A0 kept)
rt_app_utf8:
        movem.l d0/d2/a0,-(sp)
        cmp.l   #$80,d0
        bhs     .two
        move.b  d0,(a0)+
        bra     .made
.two:   cmp.l   #$800,d0
        bhs     .three
        move.l  d0,d2
        lsr.l   #6,d2
        or.b    #$C0,d2
        move.b  d2,(a0)+
        bra     .last1
.three: move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #4,d2
        or.b    #$E0,d2
        move.b  d2,(a0)+
        move.l  d0,d2
        lsr.l   #6,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.last1: move.b  d0,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.made:  move.l  a0,d1
        movem.l (sp)+,d0/d2/a0
        sub.l   a0,d1
        rts

; The control D0 names, as the program has it (ID_NAME: its form's number in the upper word, 0 the
; first; $FFFF there for a name more than one form has, its number in the lower word: the one in
; the form shown) → rt_cfd its form, D0 its id there (0: none, or not one of its)
rt_ctl_at:
        movem.l d1/a0-a1,-(sp)
        move.l  d0,d1
        swap    d1
        cmp.w   #$FFFF,d1
        beq     .shared
        cmp.w   #nb_form_count,d1
        bhs     .none
        mulu.w  #FD_SIZE,d1
        lea     nb_fds,a0
        add.l   d1,a0
        and.l   #$FFFF,d0
        bra     .form
.shared:
        and.l   #$FFFF,d0
        cmp.l   #nb_shared_count,d0
        bhs     .none
        move.l  rt_fd,a0
        move.l  FD_SHARED(a0),a1
        add.l   d0,d0
        move.w  (a1,d0.l),d0
.form:  move.l  a0,rt_cfd
        tst.l   d0
        beq     .done
        cmp.l   FD_COUNT(a0),d0
        bls     .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d1/a0-a1
        rts

; CONTROL$(id): control D0's text → A0, a string (its value's, or its form's; for segments, options,
; a list or a popup the one chosen's)
rt_ctl_gets:
        move.l  rt_cfd,-(sp)
        bsr     rt_ctl_at
        bsr     .gets
        move.l  (sp)+,rt_cfd
        rts
.gets:  tst.l   d0
        beq     .empty
        move.l  d0,d1
        movem.l d1,-(sp)
        move.l  #RT_CHOICES,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        bne     rt_ctl_item
        bsr     rt_app_value_at
        move.l  (a1),d2
        bne     .text
        bsr     rt_cform                        ; none: its form's
        rom     ROM_FORMFIND
        tst.l   d0
        beq     .empty
        move.l  d0,a1
        move.l  CTL_TEXT(a1),d2
        beq     .empty
        add.l   a0,d2
.text:  move.l  d2,a0                           ; its bytes, to its 0
        moveq   #0,d0
.len:   tst.b   (a0,d0.l)
        beq     .made
        addq.l  #1,d0
        bra     .len
.made:  bra     rt_snew
.empty: sub.l   a0,a0
        rts

; CONTROL$ of segments, options, a list or a popup (id D0 = D1): the one chosen's text → A0, a string
rt_ctl_item:
        bsr     rt_app_value_at
        move.w  2(a1),d2                        ; the one chosen
        ext.l   d2
        bmi     .empty
        bsr     rt_cform
        rom     ROM_FORMFIND
        tst.l   d0
        beq     .empty
        move.l  d0,a1
        move.l  CTL_TEXT(a1),d0
        beq     .empty
        add.l   d0,a0
        bra     .find
.skip:  tst.b   (a0)+
        bne     .skip
.find:  tst.b   (a0)
        beq     .empty
        dbf     d2,.skip
        moveq   #0,d0                           ; its bytes, to its 0
.len:   tst.b   (a0,d0.l)
        beq     .made
        addq.l  #1,d0
        bra     .len
.made:  bra     rt_snew
.empty: sub.l   a0,a0
        rts

; CONTROL TEXT of segments, options, a list or a popup (id D1, the string A0): its items, "One|Two"
; (or a line each), in a block of their own (ROM_MEMALLOC, the one before freed), the form's control
; pointing at them (ROM_FORMTEXT)
rt_ctl_items:
        movem.l d1-d4/a0-a3,-(sp)
        move.l  d1,d3                           ; the id
        bsr     rt_bytes                        ; → D0 its bytes, at A2
        move.l  d0,d4
        move.l  a2,a3
        move.l  d4,d1                           ; a zero after each, and an empty one after the last
        addq.l  #2,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .done                           ; (no room: as they were)
        move.l  d0,a1
        move.l  d3,d0                           ; the block it had before: freed
        bsr     rt_text_at                      ; → A2
        move.l  (a2),d0
        move.l  a1,(a2)
        tst.l   d0
        beq     .copy
        move.l  a1,-(sp)
        move.l  d0,a0
        rom     ROM_MEMFREE
        move.l  (sp)+,a1
.copy:  move.l  a1,a2
        bra     .t
.c:     move.b  (a3)+,d0
        cmp.b   #'|',d0
        beq     .zero
        cmp.b   #10,d0
        bne     .put
.zero:  moveq   #0,d0
.put:   move.b  d0,(a1)+
.t:     subq.l  #1,d4
        bpl     .c
        clr.b   (a1)+
        clr.b   (a1)
        bsr     rt_cform
        move.l  d3,d1
        move.l  a2,a1
        rom     ROM_FORMTEXT
        move.l  #1,rt_app_dirty
.done:  movem.l (sp)+,d1-d4/a0-a3
        rts

; Id D0 (in rt_cfd's form) → A1: its value's place
rt_app_value_at:
        move.l  d1,-(sp)
        moveq   #0,d1
        move.w  d0,d1
        subq.l  #1,d1
        lsl.l   #2,d1
        move.l  rt_cfd,a1
        move.l  FD_VALUES(a1),a1
        add.l   d1,a1
        move.l  (sp)+,d1
        rts

; Its window opened: its memory, after its BSS, for arrays and strings; its first form shown, and
; its title
rt_app_init:
        move.l  #1,rt_app
        lea     nb_room,a0
        move.l  a0,d0
        addq.l  #3,d0
        and.b   #$FC,d0
        move.l  d0,rt_perm
        add.l   #RT_APP_PERM,d0
        move.l  d0,rt_heap_base
        move.l  d0,rt_heap
        add.l   #RT_APP_HEAP,d0
        move.l  d0,rt_heap_end
        move.l  SYS+SYS_FRAME_COUNT,d0
        move.l  d0,rt_frame0
        eor.l   #$2545F491,d0
        bne     .seed
        moveq   #1,d0
.seed:  move.l  d0,rt_seed
        move.l  #14,rt_fg
        move.l  #7,rt_inkg                      ; PROC Draw: NovaOS's text colour, on its white (CLSG)
        move.l  #2,rt_bg
        move.l  #1,rt_loop
        lea     nb_fds,a0
        move.l  a0,rt_fd
        move.l  a0,rt_cfd
        move.l  a0,rt_win                       ; its first window: its first form
        clr.w   FD_WIN(a0)
        clr.w   rt_curwin
        moveq   #0,d0
        ; (on)

; Window D0's title: the form it shows's (the first's the app's title, NovaOS reads it)
rt_app_titled:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #0,d2
        move.w  d0,d2                           ; the window
        lea     rt_app_title,a1
        moveq   #RT_APP_TITLE-2,d1
        tst.w   d2
        beq     .place
        lea     rt_wtitle,a1
        move.l  d2,d0
        mulu.w  #RT_WTITLE,d0
        add.l   d0,a1
        moveq   #RT_WTITLE-2,d1
.place: lea     rt_win,a0
        lsl.l   #2,d2
        move.l  (a0,d2.l),d0
        beq     .done
        move.l  d0,a0
        move.l  FD_FORM(a0),a0
        clr.b   (a1)
        move.l  FORM_TITLE(a0),d0
        beq     .done
        add.l   d0,a0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d1,.cp
        clr.b   (a1)
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; Form D0 (its number) → A0 its descriptor (Z set if there is none)
rt_form_at:
        move.l  d0,-(sp)
        sub.l   a0,a0
        cmp.l   #nb_form_count,d0
        bhs     .none
        mulu.w  #FD_SIZE,d0
        lea     nb_fds,a0
        add.l   d0,a0
.none:  move.l  (sp)+,d0
        cmp.w   #0,a0
        rts

; Window D0 closed: no form there (its form in none)
rt_win_gone:
        movem.l d0/a0-a1,-(sp)
        lea     rt_win,a0
        and.l   #$FFFF,d0
        lsl.l   #2,d0
        add.l   d0,a0
        move.l  (a0),d0
        beq     .done
        clr.l   (a0)
        move.l  d0,a1
        move.w  #-1,FD_WIN(a1)
        clr.w   FD_FOCUS(a1)
        clr.w   FD_POPUP(a1)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; FORM: form D0 (its number) shown in the window whose event it is, the window its size (APP_RESIZE),
; its title the form's; the one shown before keeps its values, its popup's menu closed. One shown in
; another window already stays there
rt_form_show:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     rt_form_at                      ; → A0
        beq     .done
        cmp.l   rt_fd,a0
        beq     .done
        tst.w   FD_WIN(a0)
        bpl     .done
        bsr     rt_popup_close
        clr.w   rt_app_held
        move.l  rt_fd,a1                        ; the one before: in no window
        move.w  #-1,FD_WIN(a1)
        clr.w   FD_FOCUS(a1)
        move.l  a0,rt_fd
        moveq   #0,d0
        move.w  rt_curwin,d0
        move.w  d0,FD_WIN(a0)
        lea     rt_win,a1
        lsl.l   #2,d0
        move.l  a0,(a1,d0.l)
        move.l  #1,rt_app_resize
        move.l  #1,rt_app_dirty
        move.w  rt_curwin,d0
        bsr     rt_app_titled
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; FORM OPEN (D1 = 0) or FORM DIALOG (D1 = 1): form D0 in a window of its own, in front (in front
; again, if it is shown in one already); a dialog's: the app's other windows wait while it is open
rt_form_open:
        movem.l d0-d5/a0-a2,-(sp)
        move.l  d1,d4
        bsr     rt_form_at                      ; → A0
        beq     .done
        move.l  a0,a2
        moveq   #0,d1
        move.w  FD_WIN(a2),d1
        bmi     .free
        beq     .done                           ; (in its first window: there already)
        bra     .window
.free:  moveq   #1,d1                           ; a window number free
        lea     rt_win+4,a1
.find:  tst.l   (a1)+
        beq     .found
        addq.l  #1,d1
        cmp.l   #RT_WINS,d1
        blo     .find
        bra     .done
.found: move.l  a2,-4(a1)
        move.w  d1,FD_WIN(a2)
        clr.w   FD_FOCUS(a2)
        clr.w   FD_POPUP(a2)
        move.l  d1,d0
        bsr     rt_app_titled
.window:
        move.l  d1,d5                           ; NovaOS's window: its size the form's, its title
        move.l  FD_FORM(a2),a0
        moveq   #0,d2
        moveq   #0,d3
        move.w  FORM_W(a0),d2
        move.w  FORM_H(a0),d3
        lea     rt_wtitle,a0
        move.l  d1,d0
        mulu.w  #RT_WTITLE,d0
        add.l   d0,a0
        rom     ROM_APPWINDOW
        tst.l   d0
        bpl     .done
        move.l  d5,d0                           ; (none: no window)
        bsr     rt_win_gone
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts

; FORM CLOSE: form D0's window closed (−1: the window whose event it is); the first: the app ends
rt_form_close:
        movem.l d0-d1/a0,-(sp)
        tst.l   d0
        bmi     .this
        bsr     rt_form_at
        beq     .done
        moveq   #0,d0
        move.w  FD_WIN(a0),d0
        bmi     .done
        bra     .shut
.this:  moveq   #0,d0
        move.w  rt_curwin,d0
.shut:  tst.l   d0
        beq     rt_app_end                      ; (its first: all of them, END)
        move.l  d0,d1
        rom     ROM_APPWINCLOSE
        move.l  d1,d0
        bsr     rt_win_gone
.done:  movem.l (sp)+,d0-d1/a0
        rts

; FORM$: the file name of the form shown → A0, a string
rt_form_name:
        move.l  rt_fd,a0
        move.l  FD_NAME(a0),a0
        moveq   #0,d0
.len:   tst.b   (a0,d0.l)
        beq     .made
        addq.l  #1,d0
        bra     .len
.made:  bra     rt_snew

; CONTROL TEXT: control D0's text A0 (a string), in place of its form's
rt_ctl_text:
        move.l  rt_cfd,-(sp)
        bsr     rt_ctl_at
        bsr     .text
        move.l  (sp)+,rt_cfd
        rts
.text:  tst.l   d0
        beq     .done
        move.l  d0,d1
        movem.l d1,-(sp)
        move.l  #RT_CHOICES,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        bne     rt_ctl_items
        bsr     rt_text_at                      ; → A2
        bsr     rt_app_value_at                 ; → A1
        move.l  a2,(a1)
        moveq   #0,d1                           ; its bytes, as many as there is room for
        cmp.l   #0,a0
        beq     .copy
        move.l  4(a0),d1
        lea     8(a0),a0
        cmp.l   #RT_APP_TEXT-1,d1
        bls     .copy
        moveq   #RT_APP_TEXT-1,d1
        bra     .copy
.cp:    move.b  (a0)+,(a2)+
.copy:  dbf     d1,.cp
        clr.b   (a2)
        move.l  #1,rt_app_dirty
.done:  rts

; CONTROL VALUE: control D0's value D1 (ticked, the one chosen, the slider's or a bar's 0–1000)
rt_ctl_value:
        move.l  rt_cfd,-(sp)
        bsr     rt_ctl_at
        bsr     .value
        move.l  (sp)+,rt_cfd
        rts
.value: tst.l   d0
        beq     .done
        bsr     rt_app_value_at
        move.l  d1,-(sp)
        move.l  #RT_CHOSEN_W,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        beq     .long
        move.w  d1,2(a1)                        ; a list's, a popup's: the one chosen (the rest kept)
        bra     .put
.long:  move.l  d1,(a1)
.put:   move.l  #1,rt_app_dirty
.done:  rts

; CONTROL(id): control D0's value → D0 (0 if it has none)
rt_ctl_get:
        move.l  rt_cfd,-(sp)
        bsr     rt_ctl_at
        bsr     .get
        move.l  (sp)+,rt_cfd
        rts
.get:   tst.l   d0
        beq     .none
        bsr     rt_app_value_at
        move.l  d1,-(sp)
        move.l  #RT_CHOSEN_W,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        bne     .word
        move.l  (a1),d0
        rts
.word:  move.w  2(a1),d0                        ; a list's, a popup's: the one chosen ($FFFF: −1)
        ext.l   d0
        rts
.none:  moveq   #0,d0
        rts

        data
rt_fd:          dc.l    nb_fds                  ; the form shown in the window whose event it is
rt_cfd:         dc.l    nb_fds                  ; the form whose control is dealt with
        bss
rt_win:         ds.l    RT_WINS                 ; the form each window shows, 0 none
rt_wtitle:      ds.b    RT_WINS*RT_WTITLE       ; its own windows' titles (its first's: rt_app_title)
rt_app_dirty:   ds.l    1                       ; something changed: drawn again
rt_app_resize:  ds.l    1                       ; another form shown: the window its size
rt_app_held:    ds.w    1                       ; the control pressed
rt_app_free:    ds.w    1                       ; pressed on no control: PROC Drag while held
rt_app_x:       ds.l    1                       ; where it was pressed
rt_app_y:       ds.l    1
rt_menu_n:      ds.w    1                       ; POPUP's menu: its items and lines …
rt_menu_id:     ds.w    1                       ; … the last item's number …
rt_menu:        ds.b    (RT_MENU_MAX*6)+2       ; … as NovaOS takes them (APP_POPUP) …
rt_menu_text:   ds.b    RT_MENU_MAX*RT_MENU_TEXT ; … and their texts
rt_app_utf:     ds.b    4
        even
        text
