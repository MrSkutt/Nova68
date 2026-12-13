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
; values; a press on a control sets its value (a box ticked, a segment, the slider's) and calls
; its PROC Name_Click; the slider held goes on so; PROC Tick each frame. A field pressed has the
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
        beq.s   .draw
        cmp.l   #EV_OPEN,d0
        beq.s   .open
        tst.l   rt_app_dead
        bne     .none
        cmp.l   #EV_PRESS,d0
        beq.s   .press
        cmp.l   #EV_DRAG,d0
        beq     .drag
        cmp.l   #EV_TICK,d0
        beq     .tick
        cmp.l   #EV_KEY,d0
        beq     rt_app_key
.none:  moveq   #0,d0
        rts
.draw:  lea     nb_form,a0                      ; its form, with its values, the field's cursor
        lea     nb_values,a1
        moveq   #0,d1
        move.w  rt_app_focus,d1
        rom     ROM_FORMDRAW
        bra.s   .none
.open:  bsr     rt_app_init                     ; its main program
        jsr     nb_main
        bra.s   .none
.press: lea     nb_form,a0                      ; the control pressed
        rom     ROM_FORMHIT
        move.w  d0,rt_app_held
        tst.w   d0                              ; (none: no field has the cursor)
        bne.s   .hit
        tst.w   rt_app_focus
        beq     .none
        clr.w   rt_app_focus
        move.l  #1,rt_app_dirty
.hit:
        bsr     rt_app_click
        bra.s   rt_app_answer
.drag:  lea     nb_form,a0                      ; the slider held: its value follows the pointer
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
        bra.s   rt_app_answer
.tick:  move.l  nb_tick,d0
        beq     .none
        move.l  d0,a0
        jsr     (a0)
        ; (on)

; → D0: drawn again if anything changed
rt_app_answer:
        moveq   #0,d0
        tst.l   rt_app_dirty
        beq.s   .done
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
        bne.s   .focus
        move.w  d1,d0
.focus: cmp.w   rt_app_focus,d0
        beq.s   .focused
        move.w  d0,rt_app_focus
        move.l  #1,rt_app_dirty
.focused:
        move.b  CTL_KIND(a2),d0
        cmp.b   #FK_CHECKBOX,d0
        bne.s   .notbox
        tst.l   (a1)                            ; ticked, or not
        seq     d0
        and.l   #1,d0
        move.l  d0,(a1)
        bra.s   .changed
.notbox:
        cmp.b   #FK_SEGMENTS,d0
        beq.s   .part
        cmp.b   #FK_SLIDER,d0
        bne.s   .call
.part:  move.l  d2,(a1)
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

; A key (D1 a character, or 0 and D2 a key; D3 the keys held): into the field with the cursor, or
; to PROC Key(C%, K%)
rt_app_key:
        move.l  d1,d5
        move.l  d2,d6
        and.l   #$FFFF,d6
        tst.l   d5                              ; (a control character: its key follows)
        beq.s   .notctl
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
        beq.s   .fkey
        move.l  d5,d1                           ; a character: typed into the field
        bsr     rt_field_type
        bra.s   .changed
.fkey:  cmp.w   #KEY_BACKSPACE,d6
        bne.s   .notbs
        bsr     rt_field_back
.changed:
        move.w  rt_app_focus,d0                 ; PROC Name_Change
        lea     nb_changes,a0
        bra.s   .call
.notbs: cmp.w   #KEY_RETURN,d6
        beq.s   .enter
        cmp.w   #KEY_ENTER,d6
        bne.s   .tokey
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
        beq.s   .done
        move.l  a1,-(sp)                        ; (its value's place)
        clr.b   (a2)
        move.l  (a1),d1                         ; its text as it was: its value's, or its form's
        bne.s   .copy
        move.l  d0,d1
        lea     nb_form,a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq.s   .own
        move.l  d0,a0
        move.l  CTL_TEXT(a0),d1
        beq.s   .own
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
        bne.s   .end
        subq.l  #1,a1
        move.l  a1,d2                           ; room for its bytes?
        sub.l   a2,d2
        lea     rt_app_utf,a0
        move.l  d1,d0
        bsr     rt_app_utf8                     ; → D1, its bytes
        add.l   d1,d2
        cmp.l   #RT_APP_TEXT-1,d2
        bhi.s   .done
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
        bne.s   .end
        subq.l  #1,a1
.back:  cmp.l   a2,a1
        beq.s   .done
        move.b  -(a1),d0
        clr.b   (a1)
        and.b   #$C0,d0
        cmp.b   #$80,d0                         ; (a later byte of a letter: further back)
        beq.s   .back
        move.l  #1,rt_app_dirty
.done:  rts

; The letter D0 (Unicode) as UTF-8 at A0 → D1, its bytes (A0 kept)
rt_app_utf8:
        movem.l d0/d2/a0,-(sp)
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        bra.s   .made
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d2
        lsr.l   #6,d2
        or.b    #$C0,d2
        move.b  d2,(a0)+
        bra.s   .last1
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
        blt.s   .empty
        cmp.l   #nb_ctl_count,d0
        bhi.s   .empty
        move.l  d0,d1
        bsr     rt_app_value_at
        move.l  (a1),d2
        bne.s   .text
        lea     nb_form,a0                      ; none: its form's
        rom     ROM_FORMFIND
        tst.l   d0
        beq.s   .empty
        move.l  d0,a0
        move.l  CTL_TEXT(a0),d2
        beq.s   .empty
        lea     nb_form,a0
        add.l   a0,d2
.text:  move.l  d2,a0                           ; its bytes, to its 0
        moveq   #0,d0
.len:   tst.b   (a0,d0.l)
        beq.s   .made
        addq.l  #1,d0
        bra.s   .len
.made:  bra     rt_snew
.empty: sub.l   a0,a0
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
        bne.s   .seed
        moveq   #1,d0
.seed:  move.l  d0,rt_seed
        move.l  #14,rt_fg
        move.l  #1,rt_loop
        lea     nb_form,a0                      ; its title: its form's
        move.l  FORM_TITLE(a0),d0
        beq.s   .done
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
        blt.s   .done
        cmp.l   #nb_ctl_count,d0
        bhi.s   .done
        move.l  d0,d1
        subq.l  #1,d1
        mulu.w  #RT_APP_TEXT,d1
        lea     nb_texts,a2
        add.l   d1,a2
        bsr     rt_app_value_at                 ; → A1
        move.l  a2,(a1)
        moveq   #0,d1                           ; its bytes, as many as there is room for
        cmp.l   #0,a0
        beq.s   .copy
        move.l  4(a0),d1
        lea     8(a0),a0
        cmp.l   #RT_APP_TEXT-1,d1
        bls.s   .copy
        moveq   #RT_APP_TEXT-1,d1
        bra.s   .copy
.cp:    move.b  (a0)+,(a2)+
.copy:  dbf     d1,.cp
        clr.b   (a2)
        move.l  #1,rt_app_dirty
.done:  rts

; CONTROL VALUE: control D0's value D1 (ticked, the segment chosen, the slider's 0–1000)
rt_ctl_value:
        cmp.l   #1,d0
        blt.s   .done
        cmp.l   #nb_ctl_count,d0
        bhi.s   .done
        bsr     rt_app_value_at
        move.l  d1,(a1)
        move.l  #1,rt_app_dirty
.done:  rts

; CONTROL(id): control D0's value → D0 (0 if it has none)
rt_ctl_get:
        cmp.l   #1,d0
        blt.s   .none
        cmp.l   #nb_ctl_count,d0
        bhi.s   .none
        bsr     rt_app_value_at
        move.l  (a1),d0
        rts
.none:  moveq   #0,d0
        rts

        bss
rt_app_dirty:   ds.l    1                       ; something changed: drawn again
rt_app_held:    ds.w    1                       ; the control pressed
rt_app_focus:   ds.w    1                       ; the field with the cursor, 0 none
rt_app_utf:     ds.b    4
        even
        text
