; Nova 68 Basic – a program that is an app (APP "x.form"): NovaOS runs it in a window of its own.
;
; The compiler (src/Nova68.Basic) makes the app's header, its main program (nb_main, which runs
; when its window opens and returns), and from its form x.form: the form (nb_form), its values
; (nb_values, a long for each id), room for their texts (nb_texts), how many ids there are
; (nb_ctl_count), and for each id the PROC its click calls, or 0 (nb_clicks), a field's change and
; Return (nb_changes, nb_enters), PROC Tick's (nb_tick), PROC Key's (nb_keyproc).
; It includes this file after the runtime.
;
; NovaOS calls rt_app_event with what happens: the form is drawn as the ROM draws it, with its
; values; a press on a control sets its value (a box ticked, a segment or option, the slider's, a
; list's or a popup's item) and calls its PROC Name_Click (a stepper's Name_Down or Name_Up first);
; the slider held goes on so, and a list's scroll bar; the wheel scrolls the list under the pointer;
; a popup pressed opens its menu, a press elsewhere closes it; PROC Tick each frame. A field pressed has the
; cursor: what is typed goes into it (PROC Name_Change after each change, PROC Name_Enter at Return),
; other keys to PROC Key(C%, K%). Whatever the program changes (CONTROL TEXT, CONTROL VALUE) is drawn
; again.

RT_APP_PERM     equ     $100000                 ; arrays and loaded files: 1 MB …
RT_APP_HEAP     equ     $200000                 ; … and strings, 2 MB, in its room (APP_MEMORY)
RT_APP_MEMORY   equ     (RT_APP_PERM+RT_APP_HEAP)
RT_APP_TEXT     equ     64                      ; a control's text, with its 0

; D0 = what happened (EV_…), D1, D2, D3 its values → D0 = the answer
rt_app_event:
        move.l  sp,rt_app_sp                    ; (END and errors come back to here)
        clr.l   rt_app_dirty
        cmp.l   #EV_DRAW,d0
        beq    .draw
        cmp.l   #EV_OPEN,d0
        beq    .open
        tst.l   rt_app_dead
        bne     .none
        cmp.l   #EV_PRESS,d0
        beq    .press
        cmp.l   #EV_DRAG,d0
        beq     .drag
        cmp.l   #EV_TICK,d0
        beq     .tick
        cmp.l   #EV_KEY,d0
        beq     rt_app_key
        cmp.l   #EV_SCROLL,d0
        beq     .scroll
.none:  moveq   #0,d0
        rts
.draw:  lea     nb_form,a0                      ; its form, with its values, the field's cursor
        lea     nb_values,a1
        moveq   #0,d1
        move.w  rt_app_focus,d1
        rom     ROM_FORMDRAW
        bra    .none
.open:  bsr     rt_app_init                     ; its main program
        jsr     nb_main
        bra    .none
.press: lea     nb_form,a0                      ; the control pressed
        lea     nb_values,a1
        rom     ROM_FORMHIT
        move.w  d0,rt_app_held
        move.w  rt_app_popup,d1                 ; a popup's menu open: a press elsewhere closes it
        beq    .nopop
        cmp.w   d0,d1
        beq    .nopop
        bsr     rt_popup_close
        clr.w   rt_app_held                     ; (the press was the menu's)
        bra     rt_app_answer
.nopop: tst.w   d0                              ; (none: no field has the cursor)
        bne    .hit
        tst.w   rt_app_focus
        beq     .none
        clr.w   rt_app_focus
        move.l  #1,rt_app_dirty
.hit:
        bsr     rt_app_click
        bra    rt_app_answer
.drag:  lea     nb_form,a0                      ; the slider held: its value follows the pointer
        lea     nb_values,a1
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
        bne    .notlist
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
        bra    rt_app_answer
.scroll:                                        ; the wheel: the list under the pointer scrolls
        move.l  d1,d4
        move.l  d2,d1
        move.l  d3,d2
        lea     nb_form,a0
        lea     nb_values,a1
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
        bpl    .top
        moveq   #0,d0
.top:   move.w  d0,(a1)
        move.l  #1,rt_app_dirty
        bra     rt_app_answer
.tick:  move.l  nb_tick,d0
        beq     .none
        move.l  d0,a0
        jsr     (a0)
        ; (on)

; → D0: drawn again if anything changed
rt_app_answer:
        moveq   #0,d0
        tst.l   rt_app_dirty
        beq    .done
        moveq   #APP_REDRAW,d0
.done:  rts

; A press on the control D0 (its id, in the upper word the part pressed): its value as a box, segments
; or a slider have it, and its PROC called
rt_app_click:
        moveq   #0,d1
        move.w  d0,d1                           ; its id
        beq     .done
        cmp.l   #nb_ctl_count,d1
        bhi     .done
        move.l  d0,d2
        swap    d2
        and.l   #$FFFF,d2                       ; the part
        lea     nb_form,a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq     .done
        move.l  d0,a2
        move.l  d1,d0
        bsr     rt_app_value_at                 ; → A1
        moveq   #0,d0                           ; a field: it has the cursor; anything else: none has
        cmp.b   #FK_FIELD,CTL_KIND(a2)
        bne    .focus
        move.w  d1,d0
.focus: cmp.w   rt_app_focus,d0
        beq    .focused
        move.w  d0,rt_app_focus
        move.l  #1,rt_app_dirty
.focused:
        move.b  CTL_KIND(a2),d0
        cmp.b   #FK_CHECKBOX,d0
        bne    .notbox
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
        bne    .scrollto
        move.w  d2,2(a1)                        ; the one chosen (the first shown kept)
        bra     .changed
.scrollto:
        and.w   #$7FFF,d2                       ; its scroll bar: shown from there
        move.w  d2,(a1)
        move.l  #1,rt_app_dirty
        bra     .done
.popup: cmp.w   #$FFFF,d2                       ; a popup itself: its menu opened, or closed
        bne    .pick
        tst.w   (a1)
        bne    .shut
        bsr     rt_popup_close                  ; (another's closed)
        move.w  #1,(a1)
        move.w  d1,rt_app_popup
        move.l  #1,rt_app_dirty
        bra     .done
.shut:  bsr     rt_popup_close
        bra     .done
.pick:  move.w  d2,2(a1)                        ; an item in its menu: chosen, the menu closed
        clr.w   (a1)
        clr.w   rt_app_popup
        bra     .changed
.stepper:
        lea     nb_downs-4,a0                   ; a stepper: PROC Name_Down (<) or Name_Up (>) first
        cmp.w   #$FFFF,d2
        beq    .side
        lea     nb_ups-4,a0
.side:  move.l  d1,d0
        lsl.l   #2,d0
        move.l  (a0,d0.l),d0
        beq    .call
        move.l  d0,a0
        move.l  d1,-(sp)
        jsr     (a0)
        move.l  (sp)+,d1
        bra    .call
.changed:
        move.l  #1,rt_app_dirty
.call:  lea     nb_clicks-4,a0                  ; its PROC
        move.l  d1,d0
        lsl.l   #2,d0
        move.l  (a0,d0.l),d0
        beq     .done
        move.l  d0,a0
        jsr     (a0)
.done:  rts

; The popup whose menu is open: closed
rt_popup_close:
        movem.l d0/a1,-(sp)
        moveq   #0,d0
        move.w  rt_app_popup,d0
        beq    .done
        bsr     rt_app_value_at
        clr.w   (a1)
        clr.w   rt_app_popup
        move.l  #1,rt_app_dirty
.done:  movem.l (sp)+,d0/a1
        rts

; Control D0's kind (FK_…) → D0, 0 if there is none; the rest kept
rt_ctl_kind:
        movem.l d1/a0,-(sp)
        move.l  d0,d1
        lea     nb_form,a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq    .none
        move.l  d0,a0
        moveq   #0,d0
        move.b  CTL_KIND(a0),d0
.none:  movem.l (sp)+,d1/a0
        rts

RT_CHOICES      equ     (1<<FK_SEGMENTS)|(1<<FK_RADIO)|(1<<FK_LIST)|(1<<FK_POPUP)  ; items, one chosen
RT_CHOSEN_W     equ     (1<<FK_LIST)|(1<<FK_POPUP)      ; (the one chosen in the value's low word)

; Is control D0 one of RT_CHOICES (D1 = the mask)? → Z clear if so; the rest kept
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
        beq    .notctl
        cmp.l   #32,d5
        blo     .none
        cmp.l   #127,d5
        beq     .none
.notctl:
        moveq   #0,d0
        move.w  rt_app_focus,d0
        beq     .tokey
        btst    #3,d3                           ; (with Cmd, or Ctrl alone: not typed)
        bne     .tokey
        move.w  d3,d1
        and.w   #MOD_CTRL|MOD_ALT,d1
        cmp.w   #MOD_CTRL,d1
        beq     .tokey
        tst.l   d5
        beq    .fkey
        move.l  d5,d1                           ; a character: typed into the field
        bsr     rt_field_type
        bra    .changed
.fkey:  cmp.w   #KEY_BACKSPACE,d6
        bne    .notbs
        bsr     rt_field_back
.changed:
        move.w  rt_app_focus,d0                 ; PROC Name_Change
        lea     nb_changes,a0
        bra    .call
.notbs: cmp.w   #KEY_RETURN,d6
        beq    .enter
        cmp.w   #KEY_ENTER,d6
        bne    .tokey
.enter: move.w  rt_app_focus,d0                 ; PROC Name_Enter
        lea     nb_enters,a0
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

; Field D0's text in its own place (nb_texts), its value pointing there → A2 (its text there)
rt_field_own:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  d0,d1
        subq.l  #1,d1
        mulu.w  #RT_APP_TEXT,d1
        lea     nb_texts,a2
        add.l   d1,a2
        bsr     rt_app_value_at                 ; → A1 (D0 the id)
        cmp.l   (a1),a2
        beq    .done
        move.l  a1,-(sp)                        ; (its value's place)
        clr.b   (a2)
        move.l  (a1),d1                         ; its text as it was: its value's, or its form's
        bne    .copy
        move.l  d0,d1
        lea     nb_form,a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq    .own
        move.l  d0,a0
        move.l  CTL_TEXT(a0),d1
        beq    .own
        lea     nb_form,a0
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
        bne    .end
        subq.l  #1,a1
        move.l  a1,d2                           ; room for its bytes?
        sub.l   a2,d2
        lea     rt_app_utf,a0
        move.l  d1,d0
        bsr     rt_app_utf8                     ; → D1, its bytes
        add.l   d1,d2
        cmp.l   #RT_APP_TEXT-1,d2
        bhi    .done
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
        bne    .end
        subq.l  #1,a1
.back:  cmp.l   a2,a1
        beq    .done
        move.b  -(a1),d0
        clr.b   (a1)
        and.b   #$C0,d0
        cmp.b   #$80,d0                         ; (a later byte of a letter: further back)
        beq    .back
        move.l  #1,rt_app_dirty
.done:  rts

; The letter D0 (Unicode) as UTF-8 at A0 → D1, its bytes (A0 kept)
rt_app_utf8:
        movem.l d0/d2/a0,-(sp)
        cmp.l   #$80,d0
        bhs    .two
        move.b  d0,(a0)+
        bra    .made
.two:   cmp.l   #$800,d0
        bhs    .three
        move.l  d0,d2
        lsr.l   #6,d2
        or.b    #$C0,d2
        move.b  d2,(a0)+
        bra    .last1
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

; CONTROL$(id): control D0's text → A0, a string (its value's, or its form's)
rt_ctl_gets:
        cmp.l   #1,d0
        blt    .empty
        cmp.l   #nb_ctl_count,d0
        bhi    .empty
        move.l  d0,d1
        movem.l d1,-(sp)
        move.l  #RT_CHOICES,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        bne     rt_ctl_item
        bsr     rt_app_value_at
        move.l  (a1),d2
        bne    .text
        lea     nb_form,a0                      ; none: its form's
        rom     ROM_FORMFIND
        tst.l   d0
        beq    .empty
        move.l  d0,a0
        move.l  CTL_TEXT(a0),d2
        beq    .empty
        lea     nb_form,a0
        add.l   a0,d2
.text:  move.l  d2,a0                           ; its bytes, to its 0
        moveq   #0,d0
.len:   tst.b   (a0,d0.l)
        beq    .made
        addq.l  #1,d0
        bra    .len
.made:  bra     rt_snew
.empty: sub.l   a0,a0
        rts

; CONTROL$ of segments, options, a list or a popup (id D0 = D1): the one chosen's text → A0, a string
rt_ctl_item:
        bsr     rt_app_value_at
        move.w  2(a1),d2                        ; the one chosen
        ext.l   d2
        bmi    .empty
        lea     nb_form,a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq    .empty
        move.l  d0,a0
        move.l  CTL_TEXT(a0),d0
        beq    .empty
        lea     nb_form,a0
        add.l   d0,a0
        bra    .find
.skip:  tst.b   (a0)+
        bne    .skip
.find:  tst.b   (a0)
        beq    .empty
        dbf     d2,.skip
        moveq   #0,d0                           ; its bytes, to its 0
.len:   tst.b   (a0,d0.l)
        beq    .made
        addq.l  #1,d0
        bra    .len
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
        beq    .done                           ; (no room: as they were)
        move.l  d0,a1
        move.l  d3,d0                           ; the block it had before: freed
        subq.l  #1,d0
        mulu.w  #RT_APP_TEXT,d0
        lea     nb_texts,a2
        add.l   d0,a2
        move.l  (a2),d0
        move.l  a1,(a2)
        tst.l   d0
        beq    .copy
        move.l  a1,-(sp)
        move.l  d0,a0
        rom     ROM_MEMFREE
        move.l  (sp)+,a1
.copy:  move.l  a1,a2
        bra    .t
.c:     move.b  (a3)+,d0
        cmp.b   #'|',d0
        beq    .zero
        cmp.b   #10,d0
        bne    .put
.zero:  moveq   #0,d0
.put:   move.b  d0,(a1)+
.t:     subq.l  #1,d4
        bpl    .c
        clr.b   (a1)+
        clr.b   (a1)
        lea     nb_form,a0
        move.l  d3,d1
        move.l  a2,a1
        rom     ROM_FORMTEXT
        move.l  #1,rt_app_dirty
.done:  movem.l (sp)+,d1-d4/a0-a3
        rts

; Id D0 → A1: its value's place
rt_app_value_at:
        move.l  d1,-(sp)
        moveq   #0,d1
        move.w  d0,d1
        subq.l  #1,d1
        lsl.l   #2,d1
        lea     nb_values,a1
        add.l   d1,a1
        move.l  (sp)+,d1
        rts

; Its window opened: its memory, after its BSS, for arrays and strings; its title, its form's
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
        bne    .seed
        moveq   #1,d0
.seed:  move.l  d0,rt_seed
        move.l  #14,rt_fg
        move.l  #1,rt_loop
        lea     nb_form,a0                      ; its title: its form's
        move.l  FORM_TITLE(a0),d0
        beq    .done
        add.l   d0,a0
        lea     rt_app_title,a1
        moveq   #RT_APP_TITLE-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
.done:  rts

; CONTROL TEXT: control D0's text A0 (a string), in place of its form's
rt_ctl_text:
        cmp.l   #1,d0
        blt    .done
        cmp.l   #nb_ctl_count,d0
        bhi    .done
        move.l  d0,d1
        movem.l d1,-(sp)
        move.l  #RT_CHOICES,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        bne     rt_ctl_items
        subq.l  #1,d1
        mulu.w  #RT_APP_TEXT,d1
        lea     nb_texts,a2
        add.l   d1,a2
        bsr     rt_app_value_at                 ; → A1
        move.l  a2,(a1)
        moveq   #0,d1                           ; its bytes, as many as there is room for
        cmp.l   #0,a0
        beq    .copy
        move.l  4(a0),d1
        lea     8(a0),a0
        cmp.l   #RT_APP_TEXT-1,d1
        bls    .copy
        moveq   #RT_APP_TEXT-1,d1
        bra    .copy
.cp:    move.b  (a0)+,(a2)+
.copy:  dbf     d1,.cp
        clr.b   (a2)
        move.l  #1,rt_app_dirty
.done:  rts

; CONTROL VALUE: control D0's value D1 (ticked, the segment chosen, the slider's 0–1000)
rt_ctl_value:
        cmp.l   #1,d0
        blt    .done
        cmp.l   #nb_ctl_count,d0
        bhi    .done
        bsr     rt_app_value_at
        move.l  d1,-(sp)
        move.l  #RT_CHOSEN_W,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        beq    .long
        move.w  d1,2(a1)                        ; a list's, a popup's: the one chosen (the rest kept)
        bra    .put
.long:  move.l  d1,(a1)
.put:   move.l  #1,rt_app_dirty
.done:  rts

; CONTROL(id): control D0's value → D0 (0 if it has none)
rt_ctl_get:
        cmp.l   #1,d0
        blt    .none
        cmp.l   #nb_ctl_count,d0
        bhi    .none
        bsr     rt_app_value_at
        move.l  d1,-(sp)
        move.l  #RT_CHOSEN_W,d1
        bsr     rt_ctl_is
        movem.l (sp)+,d1
        bne    .word
        move.l  (a1),d0
        rts
.word:  move.w  2(a1),d0                        ; a list's, a popup's: the one chosen ($FFFF: −1)
        ext.l   d0
        rts
.none:  moveq   #0,d0
        rts

        bss
rt_app_dirty:   ds.l    1                       ; something changed: drawn again
rt_app_held:    ds.w    1                       ; the control pressed
rt_app_focus:   ds.w    1                       ; the field with the cursor, 0 none
rt_app_popup:   ds.w    1                       ; the popup whose menu is open, 0 none
rt_app_utf:     ds.b    4
        even
        text
