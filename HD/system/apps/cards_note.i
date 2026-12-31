; cards_note.i — a field of several lines: its text wrapped to its place on the card, drawn, scrolled and typed in.
;
; Typing in one is as in the others, but Return is a new line (Tab goes to the next field), Up and Down go between
; its lines, and Cmd+V pastes all the lines copied. Its cursor (fcur) is a place in its bytes, −1 its end.

        text

; ── Its lines ────────────────────────────────────────────────────────────────

; Field D1 of the card shown as it is on the card → A0 its text; note_x, note_y, note_w, note_h its place, note_rows
; where each of its lines begins (and after the last, its end), note_n how many they are, note_seen how many there is
; room for; its first line seen (notetops) no further than there are lines
note_lay:
        movem.l d0-d7/a1-a4,-(sp)
        moveq   #0,d7
        move.w  d1,d7
        bsr     shown_card                      ; (another card: from its first line)
        cmp.w   note_card,d0
        beq.s   .same
        move.w  d0,note_card
        lea     notetops,a1
        moveq   #NF-1,d0
.zero:  clr.w   (a1)+
        dbf     d0,.zero
.same:  bsr     field_ptr
        move.l  a0,a4
        bsr     field_high
        move.w  d0,note_h
        bsr     field_place
        move.w  d1,note_x
        move.w  d2,note_y
        move.w  d3,note_w
        subq.w  #4,d0
        and.l   #$FFFF,d0
        divu.w  #NOTE_LH,d0
        move.w  d0,note_seen
        ext.l   d3
        move.l  d3,d6                           ; D6 how wide a line may be
        sub.l   #11,d6
        cmp.l   #12,d6
        bge.s   .wide
        moveq   #12,d6
.wide:  lea     note_rows,a3
        moveq   #0,d5                           ; D5 where in the text, D4 the lines
        moveq   #0,d4
.row:   move.w  d5,(a3)+
        addq.w  #1,d4
        move.l  d5,d1                           ; D1 where it begins, D2 after its last space (0: none), D3 its width
        moveq   #0,d2
        moveq   #0,d3
.ch:    lea     (a4,d5.l),a0
        move.b  (a0),d0
        beq.s   .all
        cmp.b   #10,d0
        beq.s   .feed
        cmp.b   #' ',d0
        beq.s   .space
        bsr     letter_wide                     ; → D0, A0 after it
        add.l   d0,d3
        cmp.l   d6,d3
        bhi.s   .over
.on:    move.l  a0,d5
        sub.l   a4,d5
        bra.s   .ch
.space: bsr     letter_wide                     ; (a line's last space may stick out)
        add.l   d0,d3
        move.l  a0,d5
        sub.l   a4,d5
        move.l  d5,d2
        bra.s   .ch
.over:  tst.l   d2                              ; too wide: from its last space, or this letter, on the next
        bne.s   .word
        cmp.l   d1,d5
        beq.s   .on                             ; (a letter on each, at least)
        bra.s   .row
.word:  move.l  d2,d5
        bra.s   .row
.feed:  addq.l  #1,d5
        bra.s   .row
.all:   move.w  d5,(a3)
        move.w  d4,note_n
        sub.w   note_seen,d4
        bpl.s   .most
        moveq   #0,d4
.most:  lea     notetops,a1
        add.l   d7,a1
        add.l   d7,a1
        cmp.w   (a1),d4
        bge.s   .least
        move.w  d4,(a1)
.least: tst.w   (a1)
        bpl.s   .done
        clr.w   (a1)
.done:  move.l  a4,a0
        movem.l (sp)+,d0-d7/a1-a4
        rts

; The letter at A0 → D0 its width, A0 after it (each of Latin-1's measured once)
letter_wide:
        movem.l d1-d2/a1-a2,-(sp)
        lea     wide_buf,a1
        moveq   #0,d0
        move.b  (a0)+,d0
        move.b  d0,(a1)+
        moveq   #-1,d2                          ; D2 its number, −1 beyond Latin-1
        tst.b   d0
        bmi.s   .later
        move.l  d0,d2
        bra.s   .look
.later: move.b  (a0),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .which
        cmp.l   #wide_buf+6,a1
        bhs.s   .which
        move.b  (a0)+,(a1)+
        bra.s   .later
.which: cmp.b   #$C2,d0
        blo.s   .look
        cmp.b   #$C3,d0
        bhi.s   .look
        and.w   #3,d0
        lsl.w   #6,d0
        moveq   #0,d2
        move.b  wide_buf+1,d2
        and.w   #$3F,d2
        or.w    d0,d2
.look:  clr.b   (a1)
        lea     wides,a2
        tst.l   d2
        bmi.s   .measure
        moveq   #0,d0
        move.b  (a2,d2.l),d0
        beq.s   .measure
        subq.l  #1,d0
        bra.s   .done
.measure:
        move.l  a0,-(sp)
        lea     wide_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,a0
        tst.l   d2
        bmi.s   .done
        move.l  d0,d1
        addq.l  #1,d1
        move.b  d1,(a2,d2.l)
.done:  movem.l (sp)+,d1-d2/a1-a2
        rts

; The cursor in the text A0 → D5 (no further than its end, and not in the middle of a letter)
note_cursor:
        movem.l d0/a1,-(sp)
        move.l  a0,a1
.len:   tst.b   (a1)+
        bne.s   .len
        sub.l   a0,a1
        subq.l  #1,a1
        move.l  fcur,d5
        bmi.s   .end
        cmp.l   a1,d5
        bls.s   .in
.end:   move.l  a1,d5
.in:    tst.l   d5
        beq.s   .done
        move.b  (a0,d5.l),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .done
        subq.l  #1,d5
        bra.s   .in
.done:  movem.l (sp)+,d0/a1
        rts

; The line the place D5 is on (note_rows) → D0
note_row:
        movem.l d1/a0,-(sp)
        lea     note_rows+2,a0
        moveq   #0,d0
.each:  addq.w  #1,d0
        cmp.w   note_n,d0
        bhs.s   .this
        moveq   #0,d1
        move.w  (a0)+,d1
        cmp.l   d1,d5
        bhs.s   .each
.this:  subq.w  #1,d0
        movem.l (sp)+,d1/a0
        rts

; How far in on its line D0 the place D5 of the text A0 is → D1
note_in:
        movem.l d0/d2/a0-a2,-(sp)
        lea     (a0,d5.l),a2                    ; A2 where it is
        lea     note_rows,a1
        moveq   #0,d2
        move.w  d0,d2
        moveq   #0,d0
        move.w  (a1,d2.l*2),d0
        add.l   d0,a0
        moveq   #0,d1
.each:  cmp.l   a2,a0
        bhs.s   .done
        bsr     letter_wide
        add.l   d0,d1
        bra.s   .each
.done:  movem.l (sp)+,d0/d2/a0-a2
        rts

; The place on line D0 of the text A0 nearest to D1 in → D5
note_at:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  a0,a3
        lea     note_rows,a1
        moveq   #0,d2
        move.w  d0,d2
        moveq   #0,d5
        move.w  (a1,d2.l*2),d5
        moveq   #0,d4
        move.w  2(a1,d2.l*2),d4                 ; D4 where the next begins (its last letter's end, for the last line)
        addq.w  #1,d2
        cmp.w   note_n,d2
        blo.s   .each
        addq.l  #1,d4
.each:  lea     (a3,d5.l),a0
        move.b  (a0),d0
        beq.s   .done
        cmp.b   #10,d0
        beq.s   .done
        bsr     letter_wide
        move.l  a0,d3
        sub.l   a3,d3
        cmp.l   d4,d3
        bhs.s   .done
        move.l  d0,d2                           ; before this letter, if it is in its first half
        lsr.l   #1,d2
        cmp.l   d2,d1
        blt.s   .done
        sub.l   d0,d1
        move.l  d3,d5
        bra.s   .each
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; ── Drawn ────────────────────────────────────────────────────────────────────

; Field D1, one of several lines, on the card
note_draw:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     note_lay                        ; → A0
        move.l  a0,a2                           ; A2 its text, D7 the field
        moveq   #0,d7
        move.w  d1,d7
        bsr     note_box                        ; → D1–D4
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        move.l  #C_EDGE,d5
        rom     ROM_GFXFRAME
        add.l   d1,d3                           ; only in it, and not under the foot
        subq.l  #1,d3
        add.l   d2,d4
        subq.l  #1,d4
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #STATUS_H,d0
        cmp.l   d0,d4
        ble.s   .low
        move.l  d0,d4
.low:   rom     ROM_GFXCLIP
        moveq   #-1,d5                          ; D5 the cursor, if it is seen
        cmp.w   focus,d7
        bne.s   .lines
        tst.w   infront
        beq.s   .lines
        tst.w   blink
        bne.s   .lines
        move.l  a2,a0
        bsr     note_cursor
.lines: lea     notetops,a0
        moveq   #0,d6                           ; D6 the line
        move.w  (a0,d7.l*2),d6
        moveq   #0,d4                           ; D4 how far down
        move.w  note_y,d4
        addq.l  #3,d4
        moveq   #0,d7
        move.w  note_seen,d7                    ; D7 how many
.line:  cmp.w   note_n,d6
        bhs     .bar
        lea     note_rows,a3
        moveq   #0,d0
        move.w  (a3,d6.l*2),d0
        moveq   #0,d1
        move.w  2(a3,d6.l*2),d1
        lea     (a2,d0.l),a0
        sub.l   d0,d1
        lea     note_line,a1
        bra.s   .cn
.cp:    move.b  (a0)+,d0
        cmp.b   #10,d0
        beq.s   .cn
        move.b  d0,(a1)+
.cn:    subq.l  #1,d1
        bpl.s   .cp
        clr.b   (a1)
        lea     note_line,a0
        moveq   #0,d1
        move.w  note_x,d1
        addq.l  #4,d1
        move.l  d4,d2
        moveq   #C_BLACK,d3
        move.l  d4,-(sp)
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,d4
        tst.l   d5                              ; the cursor, on this line?
        bmi.s   .next
        move.l  a2,a0
        bsr     note_row
        cmp.w   d0,d6
        bne.s   .next
        bsr     note_in
        moveq   #0,d0
        move.w  note_x,d0
        add.l   d0,d1
        addq.l  #3,d1
        move.l  d4,d2
        subq.l  #1,d2
        movem.l d4-d5,-(sp)
        moveq   #1,d3
        moveq   #11,d4
        moveq   #C_BLACK,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d4-d5
.next:  add.l   #NOTE_LH,d4
        addq.w  #1,d6
        subq.w  #1,d7
        bne     .line
        ; more lines than there is room for: how far down it is, at its right
.bar:   move.w  note_n,d0
        cmp.w   note_seen,d0
        bls.s   .done
        moveq   #0,d1
        move.w  d0,d1                           ; D1 all of them, D6 the place's height
        moveq   #0,d6
        move.w  note_h,d6
        subq.l  #4,d6
        move.l  d6,d4
        mulu.w  note_seen,d4
        divu.l  d1,d4
        cmp.l   #8,d4
        bhs.s   .long
        moveq   #8,d4
.long:  sub.l   d4,d6
        movem.l (sp),d0/d2                      ; (D2: the field, its D1)
        and.l   #$FFFF,d2
        lea     notetops,a0
        moveq   #0,d3
        move.w  (a0,d2.l*2),d3
        mulu.l  d3,d6
        sub.w   note_seen,d1
        divu.l  d1,d6
        moveq   #0,d2
        move.w  note_y,d2
        addq.l  #2,d2
        add.l   d6,d2
        moveq   #0,d1
        move.w  note_x,d1
        add.w   note_w,d1
        subq.l  #5,d1
        moveq   #3,d3
        move.l  #C_RULE,d5
        rom     ROM_GFXFILL
.done:  bsr     clip_card
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The place of the field laid out last → D1–D4
note_box:
        moveq   #0,d1
        move.w  note_x,d1
        moveq   #0,d2
        move.w  note_y,d2
        moveq   #0,d3
        move.w  note_w,d3
        moveq   #0,d4
        move.w  note_h,d4
        rts

; ── Pressed, and the wheel ───────────────────────────────────────────────────

; Field D4 pressed at D5, D6: its cursor there
note_press:
        move.w  d4,focus
        move.l  d4,d1
        bsr     note_lay
        moveq   #0,d0
        move.w  note_y,d0
        addq.l  #3,d0
        ext.l   d5
        ext.l   d6
        sub.l   d0,d6
        bpl.s   .in
        moveq   #0,d6
.in:    divu.w  #NOTE_LH,d6
        and.l   #$FFFF,d6
        lea     notetops,a1
        add.w   (a1,d4.l*2),d6
        cmp.w   note_n,d6
        blo.s   .line
        move.w  note_n,d6
        subq.w  #1,d6
.line:  move.l  d5,d1
        moveq   #0,d0
        move.w  note_x,d0
        addq.l  #4,d0
        sub.l   d0,d1
        move.l  d6,d0
        bsr     note_at
        move.l  d5,fcur
        move.l  #-1,note_goal
        clr.w   u_kind
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only

; The wheel (D1 steps) with the pointer at D2, D3: over a field with more lines than it shows → D0 1, moved
note_wheel:
        movem.l d1-d6/a0-a1,-(sp)
        move.l  d1,d6
        move.l  d2,d4
        move.l  d3,d5
        bsr     shown_card
        tst.l   d0
        bmi.s   .no
        moveq   #0,d1
.each:  cmp.w   nfields,d1
        bhs.s   .no
        bsr     kind_of
        cmp.w   #K_LINES,d0
        bne.s   .next
        bsr     note_lay
        move.w  note_n,d0
        cmp.w   note_seen,d0
        bls.s   .next
        move.w  d4,d0
        sub.w   note_x,d0
        cmp.w   note_w,d0
        bhs.s   .next
        move.w  d5,d0
        sub.w   note_y,d0
        cmp.w   note_h,d0
        blo.s   .over
.next:  addq.w  #1,d1
        bra.s   .each
.over:  add.w   d6,d6
        lea     notetops,a0
        add.w   d6,(a0,d1.l*2)
        bsr     note_lay                        ; (no further than it goes)
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d1-d6/a0-a1
        tst.l   d0
        rts

; ── Typed in ─────────────────────────────────────────────────────────────────

; A key (D1 what it types, D2 it, D3 those held) with the field in use one of several lines
note_key:
        movem.l d1-d3,-(sp)
        move.l  d1,d4                           ; D4 the letter
        moveq   #0,d7
        move.w  focus,d7                        ; D7 the field
        move.l  d7,d1
        bsr     field_ptr
        cmp.l   #0,a0
        beq     .none
        bsr     note_lay
        lea     note_work,a1                    ; A2 its text, to be changed; D5 the cursor
        move.l  #NOTE_MAX,d0
        bsr     copy_n
        move.l  a1,a2
        move.l  a2,a0
        bsr     note_cursor
        btst    #3,d3
        bne     .cmd
        btst    #1,d3                           ; with Ctrl: not a letter
        bne     .not
        cmp.l   #32,d4
        blo.s   .keys
        cmp.l   #127,d4
        beq     .not
        lea     note_ins,a0
        bsr     put_utf8
        bra     .insert
.keys:  lea     txt_newline,a0
        cmp.w   #KEY_RETURN,d2
        beq     .insert
        cmp.w   #KEY_ENTER,d2
        beq     .insert
        cmp.w   #KEY_LEFT,d2
        beq     .left
        cmp.w   #KEY_RIGHT,d2
        beq     .right
        cmp.w   #KEY_HOME,d2
        beq     .home
        cmp.w   #KEY_END,d2
        beq     .end
        cmp.w   #KEY_BACKSPACE,d2
        beq     .back
        cmp.w   #KEY_DELETE,d2
        beq     .delete
        moveq   #-1,d6
        cmp.w   #KEY_UP,d2
        beq     .lines
        moveq   #1,d6
        cmp.w   #KEY_DOWN,d2
        beq     .lines
        moveq   #1,d6                           ; Page Up, Page Down: as many as are seen, less one
        cmp.w   #2,note_seen
        blo.s   .pages
        move.w  note_seen,d6
        subq.w  #1,d6
.pages: cmp.w   #KEY_PAGEDOWN,d2
        beq     .lines
        neg.l   d6
        cmp.w   #KEY_PAGEUP,d2
        beq     .lines
.not:   movem.l (sp)+,d1-d3
        bra     key_other
.none:  lea     12(sp),sp
        bra     none

        ; with Cmd: all of it copied or cut, all the lines copied put in, its line's start and end
.cmd:   cmp.w   #KEY_LEFT,d2
        beq     .home
        cmp.w   #KEY_RIGHT,d2
        beq     .end
        cmp.w   #KEY_V,d2
        beq     .paste
        tst.b   (a2)
        beq     .beep
        move.l  a2,a0
.clen:  tst.b   (a0)+
        bne.s   .clen
        sub.l   a2,a0
        subq.l  #1,a0
        move.l  a2,HOST+HOST_ARG0
        move.l  a0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        cmp.w   #KEY_X,d2
        bne     .stay
        clr.b   (a2)
        moveq   #0,d5
        bra     .changed
.paste: lea     note_clip,a1
        move.l  a1,HOST+HOST_ARG0
        move.l  #NOTE_MAX,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d1
        ble     .beep
        cmp.l   #NOTE_MAX,d1
        bls.s   .some
        move.l  #NOTE_MAX,d1
.some:  move.l  a1,a0                           ; only letters and line ends kept
        bra.s   .kn
.keep:  move.b  (a0)+,d0
        cmp.b   #10,d0
        beq.s   .put
        cmp.b   #9,d0
        bne.s   .low
        moveq   #' ',d0
.low:   cmp.b   #32,d0
        blo.s   .kn
.put:   move.b  d0,(a1)+
.kn:    subq.l  #1,d1
        bpl.s   .keep
        clr.b   (a1)
        lea     note_clip,a0
        bsr     cut_utf8

        ; the text A0 put in at the cursor, as much of it as there is room for
.insert:
        move.l  a2,a1                           ; D0 the room left
.ilen:  tst.b   (a1)+
        bne.s   .ilen
        move.l  #NOTE_MAX,d0
        sub.l   a1,d0
        add.l   a2,d0
        ble     .full
        move.l  a0,a3                           ; D1 its bytes
.nlen:  tst.b   (a3)+
        bne.s   .nlen
        subq.l  #1,a3
        move.l  a3,d1
        sub.l   a0,d1
        cmp.l   d0,d1
        bls.s   .fits
        cmp.l   #note_clip,a0                   ; (a letter there is no room for)
        bne     .full
        clr.b   (a0,d0.l)
        bsr     cut_utf8
        move.l  #txt_notefull,msg
        bsr     beep
        move.l  a0,a3
        bra.s   .nlen
.fits:  tst.l   d1
        beq     .stay
        lea     (a1,d1.l),a3                    ; what is after the cursor (its 0 too) D1 bytes on
        lea     (a2,d5.l),a4
.up:    move.b  -(a1),-(a3)
        cmp.l   a4,a1
        bhi.s   .up
        add.l   d1,d5
        subq.l  #1,d1
.in:    move.b  (a0)+,(a4)+
        dbf     d1,.in
        bra     .changed

.back:  tst.l   d5
        beq     .stay
        move.l  d5,d1                           ; the letter before it
        bsr     .before
        bra.s   .cut
.delete:
        tst.b   (a2,d5.l)
        beq     .stay
        move.l  d5,d1
        bsr     .after
        exg     d1,d5
.cut:   lea     (a2,d5.l),a1                    ; what is between D5 and D1 taken out
        lea     (a2,d1.l),a0
.down:  move.b  (a0)+,(a1)+
        bne.s   .down
        bra     .changed
.left:  tst.l   d5
        beq     .moved
        bsr     .before
        bra     .moved
.right: tst.b   (a2,d5.l)
        beq     .moved
        bsr     .after
        bra     .moved
.home:  move.l  a2,a0
        bsr     note_row
        moveq   #0,d1
        bsr     note_at
        bra     .moved
.end:   move.l  a2,a0
        bsr     note_row
        move.l  #$7FFF,d1
        bsr     note_at
        bra     .moved
        ; D6 lines on (back, if it is less than 0), as far in as it was
.lines: move.l  a2,a0
        bsr     note_row
        move.l  note_goal,d1
        bpl.s   .goal
        bsr     note_in
        move.l  d1,note_goal
.goal:  ext.l   d0
        add.l   d6,d0
        bpl.s   .least
        moveq   #0,d5                           ; (from the first line: to its start)
        bra.s   .went
.least: moveq   #0,d6
        move.w  note_n,d6
        cmp.l   d6,d0
        blt.s   .to
        move.l  #$7FFF,d1                       ; (from the last: to its end)
        move.l  d6,d0
        subq.l  #1,d0
.to:    bsr     note_at
        bra.s   .went

.moved: move.l  #-1,note_goal
.went:  move.l  d5,fcur
        clr.w   u_kind                          ; (what is typed after this is a step of its own)
        bsr     note_sight
.stay:  lea     12(sp),sp
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only
.full:  move.l  #txt_notefull,msg
.beep:  bsr     beep
        bra.s   .stay

        ; its text changed: a step, unless typing goes on in the same field of the same card
.changed:
        bsr     shown_card
        cmp.w   #1,u_kind
        bne.s   .step
        cmp.w   u_card,d0
        bne.s   .step
        cmp.w   u_focus,d7
        beq.s   .kept
.step:  bsr     remember
        move.w  d0,u_card
        move.w  d7,u_focus
        move.w  #1,u_kind
.kept:  move.l  a2,a0
        bsr     card_at
        move.l  d7,d1
        bsr     put_field
        beq.s   .there
        move.l  #txt_poolfull,msg
        bra.s   .beep
.there: move.l  d5,fcur
        move.l  #-1,note_goal
        clr.w   sure
        move.w  #1,modified
        bsr     make_title
        bsr.s   note_sight
        bra     .stay

.before:                                        ; D5 back a letter
        subq.l  #1,d5
        beq.s   .bdone
        move.b  (a2,d5.l),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .before
.bdone: rts
.after: addq.l  #1,d5                           ; … and on
        move.b  (a2,d5.l),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .after
        rts

; The line with the cursor in sight, in the field in use
note_sight:
        movem.l d0-d1/d5/a0-a1,-(sp)
        moveq   #0,d1
        move.w  focus,d1
        bsr     note_lay
        bsr     note_cursor
        bsr     note_row
        lea     notetops,a1
        cmp.w   (a1,d1.l*2),d0
        bhs.s   .low
        move.w  d0,(a1,d1.l*2)
.low:   sub.w   note_seen,d0
        addq.w  #1,d0
        cmp.w   (a1,d1.l*2),d0
        ble.s   .done
        move.w  d0,(a1,d1.l*2)
.done:  movem.l (sp)+,d0-d1/d5/a0-a1
        rts

; The letter D4 as UTF-8 at A0, a 0 after it
put_utf8:
        movem.l d0-d2/a0,-(sp)
        move.l  d4,d0
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        bra.s   .end
.two:   moveq   #6,d1                           ; D1 how much of it the bytes after the first have
        move.w  #$C0,d2
        cmp.l   #$800,d0
        blo.s   .first
        moveq   #12,d1
        move.w  #$E0,d2
        cmp.l   #$10000,d0
        blo.s   .first
        moveq   #18,d1
        move.w  #$F0,d2
.first: lsr.l   d1,d0
        or.b    d2,d0
        move.b  d0,(a0)+
.rest:  subq.l  #6,d1
        bmi.s   .end
        move.l  d4,d0
        lsr.l   d1,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a0)+
        bra.s   .rest
.end:   clr.b   (a0)
        movem.l (sp)+,d0-d2/a0
        rts

        data

txt_newline:    dc.b    10,0
txt_notefull:   dc.b    "That is all there is room for in a field",0
                even

        bss

note_goal:      ds.l    1                       ; how far in Up and Down go (−1: as the cursor is)
note_x:         ds.w    1
note_y:         ds.w    1
note_w:         ds.w    1
note_h:         ds.w    1
note_n:         ds.w    1
note_seen:      ds.w    1
note_card:      ds.w    1                       ; the card notetops is for
notetops:       ds.w    NF                      ; the first line seen of each field
note_rows:      ds.w    NOTE_MAX+4
wides:          ds.b    256                     ; how wide each letter is, and 1 (0: not known yet)
wide_buf:       ds.b    8
note_ins:       ds.b    8
note_line:      ds.b    NOTE_MAX+8
note_work:      ds.b    NOTE_MAX+8
note_clip:      ds.b    NOTE_MAX+8
                even

        text
