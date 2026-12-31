; ════════════════════════════════════════════════════════════════════════
; The keys
; ════════════════════════════════════════════════════════════════════════

; (their codes, KEY_…, are in nova68.i)

handle_keys:
        movem.l d0-d3/a0/a3,-(sp)
        bsr     key_repeat_tick                 ; (a key held: again, now and then)
        tst.w   edit_win                        ; a name being edited: the keys are its
        bmi.s   .noname
        bsr     edit_keys
        bra     .done
.noname:
.drain: bsr     front_app                       ; an app in front: typed text is its
        bne.s   .nochars
        move.l  INP+INP_CHAR,d1
        beq.s   .next
        moveq   #EV_KEY,d0
        moveq   #0,d2
        moveq   #15,d3                          ; (the keys held: MOD_…)
        and.w   INP+INP_MODS,d3
        bsr     app_event
        bsr     app_answer
        bra.s   .drain
.nochars:
        move.l  INP+INP_CHAR,d1                 ; otherwise a folder's: its first entry with that
        beq.s   .next                           ; name's start chosen
        bsr     type_select
        bra.s   .nochars
.next:  bsr     next_key
        beq     .done
        bpl.s   .next                           ; let go of
        and.l   #$FFFF,d0
        move.w  key_mods,d1                     ; (held when it was pressed, also if that was a while ago)
        and.w   #INP_CTRL_KEY|INP_GUI,d1
        bsr     front_app                       ; an app in front: its keys, but Cmd+W and Cmd+M
        bne.s   .notapp
        tst.w   d1
        beq.s   .appkey
        cmp.w   #KEY_W,d0
        beq.s   .notapp
        cmp.w   #KEY_M,d0
        beq.s   .notapp
.appkey:
        move.l  d0,d2
        moveq   #0,d1
        move.w  key_mods,d3
        ext.l   d3
        moveq   #EV_KEY,d0
        bsr     app_event
        bsr     app_answer
        bra     .next
.notapp:
        tst.w   d1
        beq     .plain
        moveq   #ACT_DUPLICATE,d2               ; Cmd+D, Cmd+Shift+N, Cmd+Backspace (with Shift: empty it)
        cmp.w   #KEY_D,d0
        beq.s   .act
        moveq   #ACT_INFO,d2                    ; Cmd+I: what the file or folder chosen is
        cmp.w   #KEY_I,d0
        beq.s   .act
        moveq   #ACT_REFRESH,d2                 ; Cmd+U: the folders read again
        cmp.w   #KEY_U,d0
        beq.s   .act
        moveq   #ACT_NEWFOLDER,d2
        cmp.w   #KEY_N,d0
        bne.s   .notn
        btst    #0,key_mods+1                   ; (Shift)
        bne.s   .act
        bra     .next
.notn:  cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notbs
        moveq   #ACT_TRASH,d2
        btst    #0,key_mods+1
        beq.s   .act
        moveq   #ACT_EMPTY,d2
.act:   move.l  d2,d0
        bsr     do_action
        bra     .next
.notbs: cmp.w   #KEY_W,d0
        bne.s   .notw
        moveq   #ACT_CLOSE,d0
        bsr     do_action
        bra     .next
.notw:  cmp.w   #KEY_M,d0                       ; Cmd+M: into the Dock
        bne.s   .notm
        moveq   #ACT_MINIMIZE,d0
        bsr     do_action
        bra     .next
.notm:  cmp.w   #KEY_LBRACKET,d0                ; Cmd+[ back, Cmd+] forward
        bne.s   .notlb
        moveq   #ACT_BACK,d0
        bsr     do_action
        bra     .next
.notlb: cmp.w   #KEY_RBRACKET,d0
        bne.s   .notrb
        moveq   #ACT_FWD,d0
        bsr     do_action
        bra     .next
.notrb: moveq   #ACT_CUT,d2                     ; Cmd+X, C, V: the files' Cut, Copy and Paste
        cmp.w   #KEY_X,d0
        beq.s   .clip
        moveq   #ACT_COPY,d2
        cmp.w   #KEY_C,d0
        beq.s   .clip
        moveq   #ACT_PASTE,d2
        cmp.w   #KEY_V,d0
        beq.s   .clip
        moveq   #ACT_SELALL,d2
        cmp.w   #KEY_A,d0
        bne.s   .notclip
.clip:  move.l  d2,d0
        bsr     do_action
        bra     .next
.notclip:
        cmp.w   #KEY_O,d0
        bne     .next
        moveq   #ACT_OPEN,d0
        bsr     do_action
        bra     .next
.plain: bsr     alert_keys                      ; Empty Trash asking: Return empties, Esc does not
        beq     .next
        cmp.w   #KEY_F2,d0
        bne.s   .notf2
        moveq   #ACT_RENAME,d0
        bsr     do_action
        bra     .next
.notf2: cmp.w   #KEY_F,d0                       ; a picture in front: on the whole screen
        bne.s   .notf
        bsr     front
        bmi     .next
        bsr     win_ptr
        cmp.w   #KIND_PICTURE,W_KIND(a0)
        bne     .next
        moveq   #ACT_WHOLE,d0
        bsr     do_action
        bra     .next
.notf:  cmp.w   #KEY_ESC,d0
        bne.s   .notesc
        tst.w   menu_open
        bmi     .next
        moveq   #-1,d0
        bsr     open_menu
        bra     .next
.notesc:
        cmp.w   #KEY_RETURN,d0
        beq.s   .open
        cmp.w   #KEY_ENTER,d0
        bne.s   .notret
.open:  moveq   #ACT_OPEN,d0
        bsr     do_action
        bra     .next
.notret:
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notback
        moveq   #ACT_UP,d0
        bsr     do_action
        bra     .next
.notback:
        moveq   #-1,d2                          ; the arrows: the choice moves
        cmp.w   #KEY_LEFT,d0
        beq.s   .arrow
        moveq   #1,d2
        cmp.w   #KEY_RIGHT,d0
        beq.s   .arrow
        cmp.w   #KEY_UP,d0
        beq.s   .rowup
        cmp.w   #KEY_DOWN,d0
        bne     .next
        moveq   #0,d2
        bra.s   .rows
.rowup: moveq   #-1,d2
.rows:  bsr     front
        bmi     .next
        bsr     win_ptr
        move.l  a0,a3
        move.w  W_COLS(a3),d3
        tst.w   d2
        beq.s   .down
        neg.w   d3
.down:  move.w  d3,d2
.arrow: bsr     front
        bmi     .next
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .next
        move.w  W_SEL(a3),d0
        bpl.s   .move
        moveq   #0,d0
        bra.s   .chosen
.move:  add.w   d2,d0
        bmi     .next
        cmp.w   W_COUNT(a3),d0
        bhs     .next
.chosen:
        jsr     keep_marks
        bsr     clear_marks
        move.w  d0,W_SEL(a3)
        bsr     show_entry
        jsr     render_chosen
        st      dirty
        bra     .next
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; A character D1 typed in the folder window in front: added to those typed in the last second
; (else they start again with it), and the first entry whose name starts with them chosen, as
; the arrows choose one (capitals and small letters alike)
type_select:
        movem.l d0-d3/a0-a3,-(sp)
        cmp.l   #' ',d1
        bls     .done
        move.w  INP+INP_MODS,d0                 ; (with Cmd or Ctrl: not typed)
        and.w   #INP_CTRL_KEY|INP_GUI,d0
        bne     .done
        bsr     front
        bmi     .done
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .done
        move.l  SYS+SYS_FRAME_COUNT,d0          ; a second since the last: from the start
        move.l  d0,d2
        sub.l   type_time,d2
        move.l  d0,type_time
        cmp.l   #60,d2
        bls.s   .more
        clr.w   type_len
.more:  move.w  type_len,d0
        cmp.w   #TYPE_MAX-4,d0
        bhs     .done
        lea     type_buf,a1                     ; the character, UTF-8
        add.w   d0,a1
        move.l  d1,d0
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a1)+
        bra.s   .typed
.two:   cmp.l   #$800,d0
        bhs.s   .three
        lsr.l   #6,d0
        or.b    #$C0,d0
        move.b  d0,(a1)+
        bra.s   .last
.three: lsr.l   #8,d0
        lsr.l   #4,d0
        or.b    #$E0,d0
        move.b  d0,(a1)+
        move.l  d1,d0
        lsr.l   #6,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
.last:  move.l  d1,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
.typed: clr.b   (a1)
        sub.l   #type_buf,a1
        move.w  a1,type_len
        move.l  W_ENT(a3),a2                    ; the first that starts so
        moveq   #0,d3
.each:  cmp.w   W_COUNT(a3),d3
        bhs.s   .done
        lea     8(a2),a0
        lea     type_buf,a1
.cmp:   move.b  (a1)+,d1
        beq.s   .found
        move.b  (a0)+,d2
        cmp.b   #'A',d1                         ; (capitals as small letters)
        blo.s   .lc1
        cmp.b   #'Z',d1
        bhi.s   .lc1
        add.b   #32,d1
.lc1:   cmp.b   #'A',d2
        blo.s   .lc2
        cmp.b   #'Z',d2
        bhi.s   .lc2
        add.b   #32,d2
.lc2:   cmp.b   d1,d2
        beq.s   .cmp
        lea     ENTRY(a2),a2
        addq.w  #1,d3
        bra.s   .each
.found: jsr     keep_marks
        bsr     clear_marks
        move.w  d3,W_SEL(a3)
        bsr     show_entry
        jsr     render_chosen
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; ── A key held: pressed again and again, as the OS does it (the keyboard tells each press once) ──

; → D0: the next key (as INP_KEY gives it: its code, INP_PRESSED when pressed), or the key held
; pressed again when it is time (key_repeat_tick), 0 none; N and Z as D0. key_mods: MOD_… held then. The keys
; come in the order they were pressed, Shift and Cmd too, so an app that was busy takes a quick Cmd+Z for that
next_key:
        move.l  INP+INP_KEY,d0
        bsr.s   mods_then
        beq.s   .again
        movem.l d1,-(sp)
        move.l  d0,d1
        and.l   #$FFFF,d1
        tst.l   d0
        bpl.s   .up
        clr.w   rep_key                         ; pressed: it repeats if it is one that does
        bsr     repeats
        bne.s   .out
        move.w  d1,rep_key
        clr.w   rep_t
        clr.w   rep_due
        bra.s   .out
.up:    cmp.w   rep_key,d1                      ; let go of: no more
        bne.s   .out
        clr.w   rep_key
.out:   movem.l (sp)+,d1
        tst.l   d0
        rts
.again: tst.w   rep_due
        beq.s   .none
        clr.w   rep_due
        moveq   #0,d0
        move.w  rep_key,d0
        or.l    #INP_PRESSED,d0
        rts
.none:  moveq   #0,d0
        rts

; key_held, key_mods: after D0 from INP_KEY; 0, nothing waits: as they are now → Z as D0
mods_then:
        movem.l d0-d2/a0,-(sp)
        tst.l   d0
        bne.s   .one
        move.b  INP+INP_KEYS+($E0/8),key_held
        bra.s   .mods
.one:   move.w  d0,d1
        sub.w   #$E0,d1                         ; $E0–$E7: Ctrl, Shift, Alt, Cmd at the left, and at the right
        cmp.w   #7,d1
        bhi.s   .done
        lea     key_held,a0
        bset    d1,(a0)
        tst.l   d0
        bmi.s   .mods
        bclr    d1,(a0)
.mods:  move.b  key_held,d0
        move.b  d0,d1
        lsr.b   #4,d1
        or.b    d1,d0
        moveq   #INP_ALT|INP_GUI,d2
        and.b   d0,d2
        lsr.b   #1,d0                           ; (Shift is bit 0 there, Ctrl bit 1)
        bcc.s   .noctrl
        addq.w  #INP_CTRL_KEY,d2
.noctrl:
        and.w   #INP_SHIFT,d0
        or.w    d0,d2
        move.w  d2,key_mods
.done:  movem.l (sp)+,d0-d2/a0
        tst.l   d0
        rts

; Z set if key D1 repeats when held: the arrows, Backspace, Delete, Tab, Page Up and Down
repeats:
        movem.l d0/a0,-(sp)
        lea     repeat_keys,a0
.each:  move.b  (a0)+,d0
        beq.s   .no
        cmp.b   d1,d0
        bne.s   .each
        cmp.w   d0,d0                           ; (Z set)
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0/a0
        rts

; Each frame: the key that repeats, still held, due again after REP_DELAY frames, then every REP_EVERY
key_repeat_tick:
        movem.l d0-d1/a0,-(sp)
        move.w  rep_key,d0
        beq.s   .done
        lea     INP+INP_KEYS,a0                 ; (no longer held: done)
        move.w  d0,d1
        lsr.w   #3,d1
        and.w   #7,d0
        btst    d0,(a0,d1.w)
        bne.s   .held
        clr.w   rep_key
        bra.s   .done
.held:  addq.w  #1,rep_t
        move.w  rep_t,d0
        sub.w   #REP_DELAY,d0
        bmi.s   .done
        divu.w  #REP_EVERY,d0
        swap    d0
        tst.w   d0
        bne.s   .done
        move.w  #1,rep_due
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Scrolls window A3 so that its chosen entry shows
show_entry:
        movem.l d0-d7,-(sp)
        move.w  W_SEL(a3),d7
        bmi.s   .done
        bsr     cell_place                      ; D1 = its top, now
        move.w  d1,d4
        bsr     content_box
        moveq   #CELL_H,d5
        tst.w   W_VIEW(a3)
        beq.s   .seen
        add.w   #LIST_HEAD,d1                   ; a list: below its header, a row high
        sub.w   #LIST_HEAD,d3
        moveq   #LIST_ROW,d5
.seen:  cmp.w   d1,d4
        bge.s   .below
        sub.w   d4,d1
        ext.l   d1
        sub.l   d1,W_SCROLL(a3)
        bra.s   .clamp
.below: add.w   d3,d1                           ; the box's bottom
        add.w   d5,d4
        sub.w   d1,d4
        ble.s   .done
        ext.l   d4
        add.l   d4,W_SCROLL(a3)
.clamp: bsr     clamp_scroll
.done:  movem.l (sp)+,d0-d7
        rts
