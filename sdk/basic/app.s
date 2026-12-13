; Nova 68 Basic – a program that is an app (APP "x.form"): NovaOS runs it in a window of its own.
;
; The compiler (src/Nova68.Basic) makes the app's header, its main program (nb_main, which runs
; when its window opens and returns), and from its form x.form: the form (nb_form), its values
; (nb_values, a long for each id), room for their texts (nb_texts), how many ids there are
; (nb_ctl_count), and for each id the PROC its click calls, or 0 (nb_clicks), PROC Tick's (nb_tick).
; It includes this file after the runtime.
;
; NovaOS calls rt_app_event with what happens: the form is drawn as the ROM draws it, with its
; values; a press on a control sets its value (a box ticked, a segment, the slider's) and calls
; its PROC Name_Click; the slider held goes on so; PROC Tick each frame. Whatever the program
; changes (CONTROL TEXT, CONTROL VALUE) is drawn again.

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
.none:  moveq   #0,d0
        rts
.draw:  lea     nb_form,a0                      ; its form, with its values
        lea     nb_values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        bra.s   .none
.open:  bsr     rt_app_init                     ; its main program
        jsr     nb_main
        bra.s   .none
.press: lea     nb_form,a0                      ; the control pressed
        rom     ROM_FORMHIT
        move.w  d0,rt_app_held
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
        beq.s   .done
        cmp.l   #nb_ctl_count,d1
        bhi.s   .done
        move.l  d0,d2
        swap    d2
        and.l   #$FFFF,d2                       ; the part
        lea     nb_form,a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq.s   .done
        move.l  d0,a2
        move.l  d1,d0
        bsr     rt_app_value_at                 ; → A1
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
        beq.s   .done
        move.l  d0,a0
        jsr     (a0)
.done:  rts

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
        even
        text
