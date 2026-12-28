; The tracker's Arrange page (F9, its menu's Arrange), part of tracker.s: the song as the editor's tracker shows it on its page of
; that name. Above, a lane for each channel with a clip for each position of the order list (what the channel plays there), below
; it the clip chosen as a piano roll: its rows across, the keys down the left, a note a bar from its row to where it ends. It is
; the same song with the same cursor as the pattern page, so what is chosen or changed on one is so on the other. A clip is
; dragged to another position or channel (with Alt a copy of it): there its channel has a pattern of its own then.

AR_LX           equ     (ORD_W+1)               ; the channels' numbers and the piano's keys …
AR_X            equ     (AR_LX+26)              ; … and right of them the clips and the rows
AR_RULER        equ     11                      ; the positions' numbers
AR_LANE         equ     11                      ; a channel's lane
AR_PLACE        equ     40                      ; a clip
RL_RULER        equ     11                      ; the rows' numbers
RL_KEY          equ     6                       ; a key
VIEW_ARR        equ     2                       ; the page's number (view)
DR_MOVE         equ     4                       ; a note dragged (dragging) …
DR_LEN          equ     5                       ; … by its end
DR_CLIP         equ     6                       ; a clip dragged
C_DIM           equ     148                     ; the other channels' notes (the palette's cube: 2, 2, 2)
C_BEATLINE      equ     112                     ; (1, 1, 1)
C_BLACKKEY      equ     76                      ; black, in every look

; Arrange, or the pattern again
toggle_arr:
        bsr     name_commit
        clr.w   iblock_for
        clr.w   sel_on
        clr.w   col
        clr.l   rl_for
        cmp.w   #VIEW_ARR,view
        beq.s   .back
        move.w  #VIEW_ARR,view
        bra     redraw
.back:  clr.w   view
        bra     redraw

; What is shown: how many lanes and positions, how high the roll lies, how many keys, how wide a row is
arr_layout:
        movem.l d0-d3/a0-a2,-(sp)
        moveq   #0,d1                           ; the lanes: at most half of the page
        move.w  win_h,d1
        sub.w   #TOP_H+STATUS_H,d1
        lsr.w   #1,d1
        sub.w   #AR_RULER,d1
        bpl.s   .high
        moveq   #0,d1
.high:  divu.w  #AR_LANE,d1
        and.l   #$FFFF,d1
        bne.s   .some
        moveq   #1,d1
.some:  bsr     channels
        move.w  d0,d2                           ; (the song's channels)
        cmp.w   d2,d1
        bls.s   .lanes
        move.w  d2,d1
.lanes: move.w  d1,ar_lanes
        move.w  chan,d0                         ; the cursor's among them (or where a clip is dragged)
        cmp.w   #DR_CLIP,dragging
        bne.s   .lane
        move.w  dc_lane,d0
.lane:  cmp.w   ar_top,d0
        bhs.s   .below
        move.w  d0,ar_top
.below: move.w  ar_top,d3
        add.w   d1,d3
        cmp.w   d3,d0
        blo.s   .most
        sub.w   d1,d0
        addq.w  #1,d0
        move.w  d0,ar_top
.most:  sub.w   d1,d2
        cmp.w   ar_top,d2
        bhs.s   .top
        move.w  d2,ar_top
.top:   mulu.w  #AR_LANE,d1                     ; the roll under them
        add.w   #TOP_H+AR_RULER+3,d1
        move.w  d1,ar_ry
        moveq   #0,d0
        move.w  win_h,d0
        sub.w   #STATUS_H+RL_RULER,d0
        sub.w   d1,d0
        bpl.s   .keys
        moveq   #0,d0
.keys:  divu.w  #RL_KEY,d0
        and.l   #$FFFF,d0
        bne.s   .keys1
        moveq   #1,d0
.keys1: cmp.w   #NOTE_TOP,d0
        bls.s   .keys2
        move.w  #NOTE_TOP,d0
.keys2: move.w  d0,ar_keys
        moveq   #0,d0                           ; the positions, the cursor's among them
        move.w  win_w,d0
        sub.w   #AR_X,d0
        bpl.s   .wide
        moveq   #0,d0
.wide:  move.l  d0,d3
        divu.w  #AR_PLACE,d0
        and.l   #$FFFF,d0
        bne.s   .places
        moveq   #1,d0
.places:
        move.w  d0,ar_places
        move.w  pos,d1
        cmp.w   #DR_CLIP,dragging
        bne.s   .place
        move.w  dc_pos,d1
.place: cmp.w   ar_left,d1
        bhs.s   .after
        move.w  d1,ar_left
.after: move.w  ar_left,d2
        add.w   d0,d2
        cmp.w   d2,d1
        blo.s   .posok
        sub.w   d0,d1
        addq.w  #1,d1
        move.w  d1,ar_left
.posok: bsr     chan_pat                        ; its rows: the clip's, no more than the position has
        bsr     rows_of
        move.w  d0,ar_rows
        bsr     cur_rows
        cmp.w   ar_rows,d0
        bhs.s   .width
        move.w  d0,ar_rows
.width: divu.w  d0,d3                           ; a row's width: all of them fit
        and.l   #$FFFF,d3
        bne.s   .row1
        moveq   #1,d3
.row1:  cmp.w   #16,d3
        bls.s   .row2
        moveq   #16,d3
.row2:  move.w  d3,ar_rw
        bsr     roll_fit
        movem.l (sp)+,d0-d3/a0-a2
        rts

; Another clip chosen: the keys shown are those of its notes (the octave chosen's when it has none)
roll_fit:
        bsr     chan_pat
        lsl.w   #5,d0
        or.w    chan,d0
        addq.w  #1,d0
        and.l   #$FFFF,d0
        cmp.l   rl_for,d0
        beq.s   .range
        move.l  d0,rl_for
        bsr     col_base
        move.w  ar_rows,d0
        bsr     note_range                      ; → D1 lowest, D2 highest
        tst.w   d2
        bne.s   .notes
        move.w  octave,d1
        addq.w  #1,d1
        mulu.w  #12,d1
        move.w  d1,d2
        add.w   #12,d2
.notes: add.w   d2,d1
        lsr.w   #1,d1
        move.w  ar_keys,d0
        lsr.w   #1,d0
        add.w   d0,d1
        move.w  d1,rl_high
.range: move.w  rl_high,d0                      ; (within the keys there are)
        cmp.w   #NOTE_TOP,d0
        ble.s   .low
        move.w  #NOTE_TOP,d0
.low:   cmp.w   ar_keys,d0
        bge.s   .set
        move.w  ar_keys,d0
.set:   move.w  d0,rl_high
        rts

; The chosen clip's column: its first cell → A2
col_base:
        movem.l d0-d1/a1,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        move.w  chan,d1
        bsr     cell_at
        move.l  a1,a2
        movem.l (sp)+,d0-d1/a1
        rts

; The column A2 (D0 rows): its lowest note → D1, its highest → D2 (0: it has none)
note_range:
        movem.l d0/d3/a2,-(sp)
        moveq   #127,d1
        moveq   #0,d2
        subq.w  #1,d0
.each:  move.b  (a2),d3                         ; (0 none, $FF let go)
        ble.s   .next
        ext.w   d3
        cmp.w   d1,d3
        bge.s   .high
        move.w  d3,d1
.high:  cmp.w   d2,d3
        ble.s   .next
        move.w  d3,d2
.next:  lea     TRK_ROWSIZE(a2),a2
        dbf     d0,.each
        movem.l (sp)+,d0/d3/a2
        rts

; ── Its notes ───────────────────────────────────────────────────────────────

; Row D0 of the column A2 → A0
note_cell:
        move.l  d0,-(sp)
        and.l   #$FF,d0
        lsl.l   #8,d0
        lea     (a2,d0.l),a0
        move.l  (sp)+,d0
        rts

; Where the note at row D0 of the column A2 ends → D2: the row of the next note or note-off, or the pattern's end
note_end:
        movem.l d0/a0,-(sp)
.next:  addq.w  #1,d0
        cmp.w   ar_rows,d0
        bhs.s   .end
        bsr     note_cell
        tst.b   (a0)
        beq.s   .next
.end:   moveq   #0,d2
        move.w  d0,d2
        movem.l (sp)+,d0/a0
        rts

; The note sounding at row D0 of the column A2 → D0 the row it starts on (−1: none), D2 where it ends
note_at:
        move.l  a0,-(sp)
.back:  bsr     note_cell
        tst.b   (a0)
        bmi.s   .none
        bne.s   .found
        subq.w  #1,d0
        bpl.s   .back
.none:  moveq   #-1,d0
        bra.s   .done
.found: and.l   #$FFFF,d0
        bsr     note_end
.done:  move.l  (sp)+,a0
        tst.l   d0
        rts

; The note from row D0 to D2 taken out of the column A2 (its effects stay on their rows): what sounded before it ends where it did
note_lift:
        movem.l d0-d3/a0-a1,-(sp)
        bsr     note_cell
        move.l  a0,a1
        clr.w   (a1)                            ; its note and instrument …
        move.b  #$FF,2(a1)                      ; … and volume
        subq.w  #1,d0
        bmi.s   .off
        move.w  d2,d3
        bsr     note_at
        bmi.s   .was
        move.b  #$FF,(a1)                       ; (a note right before it: let go there)
.was:   move.w  d3,d2
.off:   cmp.w   ar_rows,d2                      ; its own note-off, no longer of any use
        bhs.s   .done
        move.w  d2,d0
        bsr     note_cell
        cmp.b   #$FF,(a0)
        bne.s   .done
        clr.b   (a0)
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; A note put in the column A2: at row D0, D1 rows long, note D2, instrument D3, volume D4 ($FF none). The notes it lies over go
note_put:
        movem.l d0-d2/d5/a0,-(sp)
        bsr     note_cell
        move.b  d2,(a0)
        move.b  d3,1(a0)
        move.b  d4,2(a0)
        move.w  d0,d5
        add.w   d1,d5                           ; where it ends
        cmp.w   ar_rows,d5
        bls.s   .over
        move.w  ar_rows,d5
.over:  addq.w  #1,d0
        cmp.w   d5,d0
        bhs.s   .end
        bsr     note_cell
        tst.b   (a0)
        beq.s   .over
        clr.w   (a0)
        move.b  #$FF,2(a0)
        bra.s   .over
.end:   cmp.w   ar_rows,d5
        bhs.s   .done
        move.w  d5,d0
        bsr     note_cell
        tst.b   (a0)
        bne.s   .done
        move.b  #$FF,(a0)                       ; (let go there, unless another note begins)
.after: addq.w  #1,d0                           ; (and the note-off of what it lies over is of no more use)
        cmp.w   ar_rows,d0
        bhs.s   .done
        bsr     note_cell
        tst.b   (a0)
        beq.s   .after
        cmp.b   #$FF,(a0)
        bne.s   .done
        clr.b   (a0)
.done:  movem.l (sp)+,d0-d2/d5/a0
        rts

; Before the clip's notes are changed: the pattern kept to be undone
roll_keep:
        movem.l d0-d7/a0-a6,-(sp)
        bsr     cur_pat
        bsr     keep_undo
        bsr     changed
        movem.l (sp)+,d0-d7/a0-a6
        rts

; Changed: heard, if it plays
roll_heard:
        tst.w   relive
        bne.s   .done
        move.w  #1,relive
.done:  rts

; ── Pressed ─────────────────────────────────────────────────────────────────

; A press on the page (D5, D6; D4 the keys held)
arr_press:
        bsr     arr_layout
        moveq   #0,d0
        move.w  ar_ry,d0
        cmp.l   d0,d6
        bge     roll_press
        btst    #5,d4                           ; (MOD_RIGHT)
        bne     none
        move.l  d6,d1                           ; which lane; −1 the ruler
        sub.l   #TOP_H+AR_RULER,d1
        bmi.s   .ruler
        divu.w  #AR_LANE,d1
        and.l   #$FFFF,d1
        cmp.w   ar_lanes,d1
        bhs     none
        add.w   ar_top,d1
        cmp.l   #AR_X,d5                        ; a channel's number: muted, or alone (Shift)
        blt     mute_chan
        bra.s   .place
.ruler: moveq   #-1,d1
.place: move.l  d5,d0
        sub.l   #AR_X,d0
        bmi     none
        divu.w  #AR_PLACE,d0
        and.l   #$FFFF,d0
        add.w   ar_left,d0
        move.l  image,a0
        cmp.w   TRK_NPOS(a0),d0
        bhs     none
        move.w  d0,pos
        tst.w   d1
        bmi.s   .chosen
        move.w  d1,chan
        btst    #4,d4                           ; a double-click: on the pattern page
        beq.s   .take
        clr.w   view
        bra.s   .chosen
.take:  tst.w   edit                            ; dragged on from here: the clip, if it has anything
        beq.s   .chosen
        move.l  d0,d2
        bsr     chan_pat
        bsr     column_empty
        beq.s   .chosen
        move.w  d2,dc_from
        move.w  d2,dc_pos
        move.w  d1,dc_chan
        move.w  d1,dc_lane
        move.w  d4,d0                           ; (Alt: a copy)
        and.w   #MOD_ALT,d0
        move.w  d0,dc_copy
        move.w  #2,dc_held
        clr.w   dc_wait
        move.w  #DR_CLIP,dragging
.chosen:
        clr.w   sel_on
        bsr     tidy
        bra     redraw

; Whether pattern D0 has nothing in channel D1 → Z set
column_empty:
        movem.l d0-d1/a1,-(sp)
        bsr     pat_addr
        and.w   #$1F,d1
        lea     (a1,d1.w*8),a1
        bsr     rows_of
        subq.w  #1,d0
.each:  cmp.l   #$0000FF00,(a1)
        bne.s   .done
        tst.l   4(a1)
        bne.s   .done
        lea     TRK_ROWSIZE(a1),a1
        dbf     d0,.each
        moveq   #0,d0
.done:  movem.l (sp)+,d0-d1/a1
        rts

; A clip dragged (D1, D2 where the pointer is): the position and the channel it is over; past the edge, the page goes on
clip_drag:
        move.w  #2,dc_held
        subq.w  #1,dc_wait
        bpl.s   .waits
        clr.w   dc_wait
.waits: move.l  d1,d0
        sub.l   #AR_X,d0
        moveq   #AR_PLACE,d3
        move.w  ar_places,d4
        move.w  ar_left,d5
        move.l  image,a0
        move.w  TRK_NPOS(a0),d6
        bsr.s   .over
        move.w  d0,d7                           ; the position
        move.l  d2,d0
        sub.l   #TOP_H+AR_RULER,d0
        moveq   #AR_LANE,d3
        move.w  ar_lanes,d4
        move.w  ar_top,d5
        move.w  TRK_CHANNELS(a0),d6
        bsr.s   .over
        cmp.w   dc_pos,d7
        bne.s   .moved
        cmp.w   dc_lane,d0
        beq     none
.moved: move.w  d7,dc_pos
        move.w  d0,dc_lane
        clr.l   msg
        cmp.w   dc_from,d7
        bne.s   .goes
        cmp.w   dc_chan,d0                      ; (back where it is)
        beq     redraw
.goes:  move.l  #txt_clip_moves,msg
        tst.w   dc_copy
        beq     redraw
        move.l  #txt_clip_copies,msg
        bra     redraw
; D0 along a side of D4 shown, each D3 wide, the first one D5 of D6 there are → D0 which (one beside those shown now and then)
.over:  tst.l   d0
        bpl.s   .far
        moveq   #-1,d0
        bra.s   .edge
.far:   divu.w  d3,d0
        cmp.w   d4,d0
        blo.s   .in
        move.w  d4,d0
.edge:  tst.w   dc_wait
        beq.s   .on
        tst.w   d0                              ; (not yet: the last one shown)
        bmi.s   .first
        subq.w  #1,d0
        bra.s   .in
.first: moveq   #0,d0
        bra.s   .in
.on:    move.w  #8,dc_wait
.in:    add.w   d5,d0
        bpl.s   .least
        moveq   #0,d0
.least: cmp.w   d6,d0
        blo.s   .there
        move.w  d6,d0
        subq.w  #1,d0
.there: rts

; A key while it is held
clip_key:
        cmp.w   #KEY_ESC,d0
        bne     none
        clr.w   dragging
        clr.l   msg
        bra     redraw

; Let go: it is taken there, or a copy of it. On its own channel it is the same pattern there (what is changed in one place is
; so in the other), on another a new one with its notes
clip_drop:
        clr.w   dragging
        clr.l   msg
        move.w  dc_from,d0
        move.w  dc_chan,d1
        cmp.w   dc_pos,d0
        bne.s   .goes
        cmp.w   dc_lane,d1
        beq     redraw
.goes:  move.l  image,a3
        cmp.w   #255,TRK_NPAT(a3)               ; (two patterns more at most)
        blo.s   .room
        move.l  #txt_clip_full,msg
        bra     redraw
.room:  move.w  d0,pos                          ; (the cursor may have gone with the song)
        move.w  d1,chan
        moveq   #0,d0
        bsr     keep_order
        bsr     chan_pat
        move.l  d0,d7                           ; what it plays
        moveq   #0,d1
        move.w  dc_lane,d1
        cmp.w   chan,d1
        beq.s   .same
        move.w  dc_pos,d0
        bsr     main_of
        bsr     rows_of
        bsr     copy_column
        move.l  d0,d7
.same:  tst.w   dc_copy
        bne.s   .put
        bsr.s   clip_empty
.put:   move.w  dc_pos,d0
        move.w  dc_lane,d1
        move.w  d0,pos
        move.w  d1,chan
        move.l  d7,d2
        bsr     own_set
        bsr     changed
        bsr     restructured
        bsr     tidy
        bra     redraw

; The cursor's channel plays nothing at the position: the position's pattern, if it has nothing for it, or one that no other
; position plays there, or a new one (there is room for it)
clip_empty:
        movem.l d0-d3/d6-d7/a3,-(sp)
        move.l  image,a3
        moveq   #0,d1
        move.w  chan,d1
        bsr     cur_rows
        move.w  d0,d3
        bsr     cur_pat
        move.l  d0,d6
        bsr     column_empty
        beq.s   .found
        moveq   #0,d6
.try:   move.l  d6,d0
        bsr     column_empty
        bne.s   .next
        bsr     rows_of                         ; (as long as the position, or there would be no room to write)
        cmp.w   d3,d0
        blo.s   .next
        moveq   #0,d7
.where: cmp.w   pos,d7
        beq.s   .here
        move.l  d7,d0
        bsr     pat_of
        cmp.w   d6,d0
        beq.s   .next
.here:  addq.w  #1,d7
        cmp.w   TRK_NPOS(a3),d7
        blo.s   .where
        bra.s   .found
.next:  addq.w  #1,d6
        cmp.w   TRK_NPAT(a3),d6
        blo.s   .try
        move.l  d3,d0
        bsr     new_empty
        move.l  d0,d6
.found: move.w  pos,d0
        move.l  d6,d2
        bsr     own_set
        movem.l (sp)+,d0-d3/d6-d7/a3
        rts

; In the piano roll (D0 its y)
roll_press:
        add.l   #RL_RULER,d0
        move.l  d6,d1
        sub.l   d0,d1
        bmi     .ruler
        divu.w  #RL_KEY,d1                      ; the key: the note → D3
        and.l   #$FFFF,d1
        cmp.w   ar_keys,d1
        bhs     none
        moveq   #0,d3
        move.w  rl_high,d3
        sub.w   d1,d3
        ble     none
        move.l  d5,d0
        sub.l   #AR_X,d0
        bmi     .key
        divu.w  ar_rw,d0                        ; the row
        and.l   #$FFFF,d0
        cmp.w   ar_rows,d0
        bhs     none
        bsr     col_base
        move.w  d0,rl_grab
        clr.w   rl_kept
        move.l  d0,d1
        bsr     note_at                         ; → D0 its first row, D2 where it ends
        bmi     .empty
        bsr     note_cell
        cmp.b   (a0),d3
        bne     .empty
        move.w  d0,row
        btst    #5,d4                           ; a note: the right button, or Alt, takes it away
        bne     .away
        btst    #2,d4
        bne     .away
        move.w  d0,rl_from
        move.w  d0,rl_start
        move.w  d2,rl_to
        move.w  d3,rl_note
        moveq   #0,d1
        move.b  1(a0),d1
        move.w  d1,rl_inst
        move.b  2(a0),d1
        move.w  d1,rl_vol
        move.w  #1,rl_lifts
        sub.w   d0,d2
        move.w  d2,rl_len
        bsr     roll_copy
        bsr     roll_hear
        tst.w   edit
        beq     redraw
        move.w  #DR_LEN,dragging
        btst    #0,d4                           ; Shift, or its end: its length
        bne     redraw
        move.w  rl_to,d1                        ; its last third, and four pixels at least
        mulu.w  ar_rw,d1
        add.l   #AR_X,d1
        sub.l   d5,d1                           ; how far from its end
        mulu.w  ar_rw,d2
        divu.w  #3,d2
        and.l   #$FFFF,d2
        cmp.w   #4,d2
        bhs.s   .third
        moveq   #4,d2
.third: cmp.l   d2,d1
        ble     redraw
        move.w  #DR_MOVE,dragging
        bra     redraw
.away:  tst.w   edit
        beq     redraw
        bsr     roll_keep
        bsr     note_lift
        bsr     roll_heard
        bra     redraw
; An empty place: a note there, as long as the last one (dragged on: another length)
.empty: btst    #5,d4
        bne     none
        btst    #2,d4
        bne     none
        move.w  d1,row
        move.w  d1,rl_from
        move.w  d3,rl_note
        move.w  inst,rl_inst
        move.w  #$FF,rl_vol
        clr.w   rl_lifts
        bsr     roll_hear
        tst.w   edit
        beq     redraw
        bsr     roll_copy
        tst.w   rl_len
        bne.s   .long
        move.w  #4,rl_len
.long:  bsr     roll_keep
        move.w  #1,rl_kept
        bsr     roll_put
        move.w  #DR_LEN,dragging
        bra     redraw
; A key: heard
.key:   btst    #5,d4
        bne     none
        move.l  d3,d0
        bsr     hear_note
        bra     none
; The ruler: the cursor's row
.ruler: btst    #5,d4
        bne     none
        move.l  d5,d0
        sub.l   #AR_X,d0
        bmi     none
        divu.w  ar_rw,d0
        cmp.w   ar_rows,d0
        bhs     none
        move.w  d0,row
        bra     redraw

; The note pressed heard, with its own instrument
roll_hear:
        movem.l d0/a0,-(sp)
        move.w  inst,-(sp)
        move.w  rl_inst,d0
        beq.s   .chosen
        move.l  image,a0
        cmp.w   TRK_NINST(a0),d0
        bhi.s   .chosen
        move.w  d0,inst
.chosen:
        moveq   #0,d0
        move.w  rl_note,d0
        bsr     hear_note
        move.w  (sp)+,inst
        movem.l (sp)+,d0/a0
        rts

; The column A2 kept as it is before a drag, and given back
roll_copy:
        movem.l d0/a0-a2,-(sp)
        lea     rl_was,a1
        move.w  #255,d0
.each:  move.l  (a2),(a1)+
        lea     TRK_ROWSIZE(a2),a2
        dbf     d0,.each
        movem.l (sp)+,d0/a0-a2
        rts
roll_back:
        movem.l d0/a0-a2,-(sp)
        lea     rl_was,a1
        move.w  #255,d0
.each:  move.l  (a1)+,(a2)                      ; (note, instrument, volume, effect)
        lea     TRK_ROWSIZE(a2),a2
        dbf     d0,.each
        movem.l (sp)+,d0/a0-a2
        rts

; The note as it is dragged (rl_from, rl_len, rl_note) put in the column A2
roll_put:
        movem.l d0-d4,-(sp)
        move.w  rl_from,d0
        move.w  d0,row
        move.w  rl_len,d1
        move.w  rl_note,d2
        move.w  rl_inst,d3
        move.w  rl_vol,d4
        bsr     note_put
        bsr     roll_heard
        movem.l (sp)+,d0-d4
        rts

; A note dragged (D1, D2 where the pointer is)
arr_drag:
        cmp.w   #DR_CLIP,dragging
        beq     clip_drag
        move.l  d1,d5
        move.l  d2,d6
        bsr     col_base
        move.l  d5,d0                           ; its row, the nearest there is
        sub.l   #AR_X,d0
        bpl.s   .right
        moveq   #0,d0
.right: divu.w  ar_rw,d0
        and.l   #$FFFF,d0
        cmp.w   ar_rows,d0
        blo.s   .row
        move.w  ar_rows,d0
        subq.w  #1,d0
.row:   cmp.w   #DR_LEN,dragging
        beq     .length
        moveq   #0,d2                           ; and its key: the note
        move.w  ar_ry,d2
        add.l   #RL_RULER,d2
        sub.l   d2,d6
        bpl.s   .down
        moveq   #0,d6
.down:  divu.w  #RL_KEY,d6
        cmp.w   ar_keys,d6
        blo.s   .shown
        move.w  ar_keys,d6
        subq.w  #1,d6
.shown: move.w  rl_high,d2
        sub.w   d6,d2
        bgt.s   .rows
        moveq   #1,d2
.rows:  sub.w   rl_grab,d0                      ; so many rows on from where it was
        add.w   rl_start,d0
        bpl.s   .first
        moveq   #0,d0
.first: cmp.w   ar_rows,d0
        blo.s   .last
        move.w  ar_rows,d0
        subq.w  #1,d0
.last:  cmp.w   rl_from,d0
        bne.s   .moves
        cmp.w   rl_note,d2
        beq     none
.moves: bsr     .begun
        move.w  d0,rl_from
        cmp.w   rl_note,d2
        beq.s   .put
        move.w  d2,rl_note
        bsr     roll_hear
.put:   bsr     roll_put
        bra     redraw
; Its end: as far on as the pointer; a new note's is where the pointer is, once that is on another row
.length:
        tst.w   rl_lifts
        beq.s   .new
        sub.w   rl_grab,d0
        add.w   rl_to,d0
        bra.s   .to
.new:   cmp.w   rl_grab,d0
        beq     none
        move.w  #-1,rl_grab
        addq.w  #1,d0
.to:    sub.w   rl_from,d0
        bgt.s   .long
        moveq   #1,d0
.long:  cmp.w   rl_len,d0
        beq     none
        bsr.s   .begun
        move.w  d0,rl_len
        bra.s   .put
; The first change of a drag kept to be undone; then the column as it was, without the note
.begun: movem.l d0-d2,-(sp)
        tst.w   rl_kept
        bne.s   .kept
        move.w  #1,rl_kept
        bsr     roll_keep
.kept:  bsr     roll_back
        tst.w   rl_lifts
        beq.s   .out
        moveq   #0,d0
        move.w  rl_start,d0
        moveq   #0,d2
        move.w  rl_to,d2
        bsr     note_lift
.out:   movem.l (sp)+,d0-d2
        rts

; The wheel (D1 steps; D3 the pointer's y): over the roll its keys, over the clips the position
arr_wheel:
        moveq   #0,d0
        move.w  ar_ry,d0
        cmp.l   d0,d3
        blt.s   .clips
        add.w   d1,d1
        sub.w   d1,rl_high
        bra     redraw                          ; (kept within the keys there are: roll_fit)
.clips: add.w   pos,d1
        bpl.s   .pos
        moveq   #0,d1
.pos:   move.w  d1,pos
        bsr     tidy
        bra     redraw

; A key of the page's own (D0; D4 the keys held): not back to its caller then
arr_key:
        cmp.w   #KEY_LEFT,d0
        bne.s   .right
        moveq   #-1,d1
        bra.s   .rows
.right: cmp.w   #KEY_RIGHT,d0
        bne.s   .up
        moveq   #1,d1
.rows:  addq.l  #4,sp
        btst    #0,d4                           ; (Shift: a beat)
        beq.s   .plain
        lsl.w   #2,d1
.plain: moveq   #0,d4
        bra     move_rows
.up:    moveq   #0,d1
        cmp.w   #KEY_UP,d0
        bne.s   .down
        addq.l  #4,sp
        moveq   #0,d4
        bra     chan_left
.down:  cmp.w   #KEY_DOWN,d0
        bne.s   .del
        addq.l  #4,sp
        moveq   #0,d4
        bra     chan_right
.del:   cmp.w   #KEY_DELETE,d0
        beq.s   .away
        cmp.w   #KEY_BACKSPACE,d0
        beq.s   .away
        rts
.away:  addq.l  #4,sp                           ; the note sounding at the cursor's row
        tst.w   edit
        beq     none
        bsr     arr_layout
        bsr     col_base
        moveq   #0,d0
        move.w  row,d0
        cmp.w   ar_rows,d0
        bhs     none
        bsr     note_at
        bmi     none
        bsr     roll_keep
        bsr     note_lift
        bsr     roll_heard
        move.w  d0,row
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

; A bar on the canvas: D1 = x, D2 = y, D3 = width, D4 = height, D5 = colour; what is outside it left out
bar:    movem.l d0-d4/d6/a0-a1,-(sp)
        tst.l   d1
        bpl.s   .left
        add.l   d1,d3
        moveq   #0,d1
.left:  move.l  cv_w,d0
        sub.l   d1,d0
        cmp.l   d0,d3
        ble.s   .wide
        move.l  d0,d3
.wide:  tst.l   d2
        bpl.s   .top
        add.l   d2,d4
        moveq   #0,d2
.top:   move.l  cv_h,d0
        sub.l   d2,d0
        cmp.l   d0,d4
        ble.s   .high
        move.l  d0,d4
.high:  subq.l  #1,d3
        bmi.s   .done
        subq.l  #1,d4
        bmi.s   .done
        move.l  d2,d0
        mulu.l  cv_stride,d0
        add.l   d1,d0
        move.l  cv_addr,a0
        add.l   d0,a0
.line:  move.l  a0,a1
        move.w  d3,d6
.dot:   move.b  d5,(a1)+
        dbf     d6,.dot
        add.l   cv_stride,a0
        dbf     d4,.line
.done:  movem.l (sp)+,d0-d4/d6/a0-a1
        rts

; The page
draw_arr:
        bsr     arr_layout
        moveq   #0,d1                           ; the canvas, to draw on it directly
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_addr
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_stride
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_w
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_h
        moveq   #AR_LX,d1
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   d1,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #TOP_H+STATUS_H,d4
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        bsr     draw_clips
        bra     draw_roll

; The positions' numbers, the channels' and their clips
draw_clips:
        move.l  image,a3
        moveq   #0,d7                           ; each position shown (one more, cut off by the edge)
.pos:   moveq   #0,d6
        move.w  ar_left,d6
        add.w   d7,d6
        cmp.w   TRK_NPOS(a3),d6
        bhs.s   .lanes
        cmp.w   ar_places,d7
        bhi.s   .lanes
        lea     lbl_buf,a1
        move.l  d6,d0
        moveq   #1,d1
        bsr     decimal
        clr.b   (a1)
        lea     lbl_buf,a0
        bsr     clip_x
        addq.l  #1,d1
        moveq   #TOP_H+1,d2
        moveq   #C_TEXTDIM,d3
        cmp.w   playpos,d6                      ; the one playing: green, the cursor's: white
        bne.s   .cur
        cmp.w   #PL_SONG,playing
        bne.s   .cur
        moveq   #C_VOL,d3
        bra.s   .num
.cur:   cmp.w   pos,d6
        bne.s   .num
        move.l  #C_SNOW,d3
.num:   moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        bra.s   .pos
.lanes: moveq   #0,d5                           ; each lane
.lane:  cmp.w   ar_lanes,d5
        bhs     .done
        move.w  d5,ac_lane
        move.w  d5,d2
        mulu.w  #AR_LANE,d2
        add.l   #TOP_H+AR_RULER,d2
        move.w  d2,ac_y
        moveq   #0,d0
        move.w  ar_top,d0
        add.w   d5,d0
        move.w  d0,ac_chan
        lea     lbl_buf,a1                      ; its number: muted red, the cursor's white
        addq.w  #1,d0
        moveq   #2,d1
        bsr     decimal
        clr.b   (a1)
        lea     lbl_buf,a0
        moveq   #AR_LX+6,d1
        addq.l  #1,d2
        moveq   #C_TEXTDIM,d3
        move.w  ac_chan,d0
        cmp.w   chan,d0
        bne.s   .muted
        move.l  #C_SNOW,d3
.muted: move.l  mute,d4
        btst    d0,d4
        beq.s   .label
        moveq   #C_RED,d3
.label: moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        moveq   #0,d7                           ; its clips
.clip:  moveq   #0,d6
        move.w  ar_left,d6
        add.w   d7,d6
        cmp.w   TRK_NPOS(a3),d6
        bhs.s   .next
        cmp.w   ar_places,d7
        bhi.s   .next
        bsr     draw_clip
        addq.w  #1,d7
        bra.s   .clip
.next:  moveq   #0,d5
        move.w  ac_lane,d5
        addq.w  #1,d5
        bra     .lane
.done:  cmp.w   #DR_CLIP,dragging               ; where a clip dragged would go
        bne.s   .nodrag
        move.w  dc_pos,d7
        move.w  dc_lane,d2
        cmp.w   dc_from,d7
        bne.s   .goes
        cmp.w   dc_chan,d2
        beq.s   .nodrag
.goes:  sub.w   ar_left,d7
        bsr.s   clip_x
        sub.w   ar_top,d2
        mulu.w  #AR_LANE,d2
        add.l   #TOP_H+AR_RULER,d2
        moveq   #AR_PLACE-1,d3
        moveq   #AR_LANE-1,d4
        moveq   #C_FX,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        rom     ROM_GFXFRAME
.nodrag:
        rts

; Position D6's (D7 of those shown) x → D1
clip_x: moveq   #0,d1
        move.w  d7,d1
        mulu.w  #AR_PLACE,d1
        add.l   #AR_X,d1
        rts

; The clip of position D6 (D7 of those shown) on the channel ac_chan: its pattern's colour, its notes small
draw_clip:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     clip_x
        move.w  d1,ac_x
        move.l  d6,d0                           ; as many rows as the position has …
        bsr     main_of
        bsr     rows_of
        move.w  d0,ac_rows
        move.l  d6,d0                           ; … and what the channel plays there
        move.w  ac_chan,d1
        bsr     pat_of
        move.l  d0,d4                           ; its pattern
        bsr     rows_of
        cmp.w   ac_rows,d0
        bls.s   .has
        move.w  ac_rows,d0
.has:   move.w  d0,ac_has
        move.l  d4,d0
        bsr     pat_addr
        moveq   #0,d0
        move.w  ac_chan,d0
        lsl.l   #3,d0
        lea     (a1,d0.l),a2
        move.w  ac_has,d0
        bsr     note_range
        move.w  d1,ac_low
        move.w  d2,d3
        sub.w   d1,d3
        cmp.w   #7,d3                           ; (a few keys are not spread out)
        bge.s   .span
        moveq   #7,d3
.span:  move.w  d3,ac_span
        lea     clip_colours,a0
        and.w   #7,d4
        moveq   #0,d5
        move.b  (a0,d4.w),d5
        tst.w   d2
        bne.s   .body
        moveq   #C_BEAT,d5                      ; (none: an empty one)
.body:  moveq   #0,d1
        move.w  ac_x,d1
        moveq   #0,d2
        move.w  ac_y,d2
        moveq   #AR_PLACE-1,d3
        moveq   #AR_LANE-1,d4
        bsr     bar
        move.l  #C_SNOW,d5
        moveq   #0,d0                           ; each row
        moveq   #-1,d6                          ; the note sounding: from this row …
        moveq   #0,d7                           ; … this one
.row:   cmp.w   ac_has,d0
        bhs.s   .last
        move.b  (a2),d3
        beq.s   .next
        bsr.s   .note
        moveq   #-1,d6
        tst.b   d3
        bmi.s   .next
        move.w  d0,d6
        moveq   #0,d7
        move.b  d3,d7
.next:  lea     TRK_ROWSIZE(a2),a2
        addq.w  #1,d0
        bra.s   .row
.last:  move.w  ac_rows,d0                      ; (the last one sounds on)
        bsr.s   .note
        move.w  ac_chan,d1                      ; the one chosen: a frame
        cmp.w   chan,d1
        bne.s   .done
        movem.l (sp),d0-d7                      ; (D6 its position again)
        cmp.w   pos,d6
        bne.s   .done
        moveq   #0,d1
        move.w  ac_x,d1
        moveq   #0,d2
        move.w  ac_y,d2
        moveq   #AR_PLACE-1,d3
        moveq   #AR_LANE-1,d4
        move.l  #C_SNOW,d5
        rom     ROM_GFXFRAME
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
; The note D7 from row D6 to row D0
.note:  tst.w   d6
        bmi.s   .out
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        move.w  d6,d1
        mulu.w  #AR_PLACE-3,d1
        divu.w  ac_rows,d1
        and.l   #$FFFF,d1
        mulu.w  #AR_PLACE-3,d0
        divu.w  ac_rows,d0
        and.l   #$FFFF,d0
        move.l  d0,d3
        sub.l   d1,d3
        cmp.l   #1,d3
        bgt.s   .gap
        moveq   #2,d3
.gap:   subq.l  #1,d3
        moveq   #0,d0
        move.w  ac_x,d0
        add.l   d0,d1
        addq.l  #1,d1
        move.w  d7,d4
        sub.w   ac_low,d4
        mulu.w  #7,d4
        divu.w  ac_span,d4
        and.l   #$FFFF,d4
        moveq   #0,d2
        move.w  ac_y,d2
        addq.l  #8,d2
        sub.l   d4,d2
        moveq   #1,d4
        bsr     bar
        movem.l (sp)+,d0-d4
.out:   rts

; The piano roll
draw_roll:
        moveq   #0,d2                           ; a line over it
        move.w  ar_ry,d2
        subq.l  #2,d2
        moveq   #AR_LX,d1
        move.l  cv_w,d3
        sub.l   d1,d3
        moveq   #1,d4
        moveq   #C_BORDERDARK,d5
        bsr     bar
        moveq   #0,d7                           ; each key: its stripe, and itself
.key:   cmp.w   ar_keys,d7
        bhs     .keyed
        moveq   #0,d6
        move.w  rl_high,d6
        sub.w   d7,d6                           ; its note
        ble     .keyed
        bsr     key_y
        move.l  d6,d0
        divu.w  #12,d0
        swap    d0
        moveq   #AR_X,d1
        moveq   #0,d3
        move.w  ar_rows,d3
        mulu.w  ar_rw,d3
        moveq   #RL_KEY-1,d4
        move.w  d0,d6                           ; (in its octave)
        move.l  #$54A,d0                        ; (the black ones)
        btst    d6,d0
        bne.s   .dark
        moveq   #C_BEAT,d5
        bsr     bar
.dark:  moveq   #AR_LX,d1                       ; the keys: ivory, and half as wide the black ones on it
        moveq   #AR_X-AR_LX-2,d3
        moveq   #RL_KEY,d4
        moveq   #C_SILVER,d5
        bsr     bar
        btst    d6,d0
        beq.s   .ivory
        moveq   #RL_KEY-1,d4
        moveq   #(AR_X-AR_LX-2)/2-1,d3
        moveq   #C_BLACKKEY,d5
        bsr     bar
.ivory: tst.w   d6                              ; (a line under C and F)
        beq.s   .under
        cmp.w   #5,d6
        bne.s   .nokey
.under: addq.l  #RL_KEY-1,d2
        moveq   #AR_X-AR_LX-2,d3
        moveq   #1,d4
        moveq   #C_BLACKKEY,d5
        bsr     bar
.nokey:
        addq.w  #1,d7
        bra     .key
.keyed: moveq   #0,d7                           ; the C's named
.name:  cmp.w   ar_keys,d7
        bhs.s   .named
        moveq   #0,d6
        move.w  rl_high,d6
        sub.w   d7,d6
        ble.s   .named
        move.l  d6,d0
        divu.w  #12,d0
        move.l  d0,d1
        swap    d1
        tst.w   d1
        bne.s   .nextc
        and.l   #$FFFF,d0
        subq.l  #1,d0
        bmi.s   .nextc
        lea     lbl_buf,a1
        move.b  #'C',(a1)+
        moveq   #1,d1
        bsr     decimal
        clr.b   (a1)
        lea     lbl_buf,a0
        bsr     key_y
        subq.l  #2,d2
        moveq   #AR_LX+12,d1
        moveq   #C_BLACKKEY,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
.nextc: addq.w  #1,d7
        bra.s   .name
.named: moveq   #0,d7                           ; a line at each beat, and the rows' numbers
        moveq   #4,d6                           ; (so many rows between them that they have room)
.apart: move.w  d6,d0
        mulu.w  ar_rw,d0
        cmp.l   #24,d0
        bge.s   .beat
        add.w   d6,d6
        bra.s   .apart
.beat:  cmp.w   ar_rows,d7
        bhs.s   .beats
        move.l  d7,d1
        mulu.w  ar_rw,d1
        add.l   #AR_X,d1
        moveq   #0,d2
        move.w  ar_ry,d2
        add.l   #RL_RULER,d2
        moveq   #0,d4
        move.w  ar_keys,d4
        mulu.w  #RL_KEY,d4
        moveq   #C_BEATLINE,d5
        moveq   #1,d3
        move.w  d7,d0
        and.w   #15,d0
        bne.s   .thin
        moveq   #C_EMPTY,d5                     ; (a bar's)
.thin:  bsr     bar
        moveq   #0,d0
        move.w  d7,d0
        divu.w  d6,d0
        swap    d0
        tst.w   d0
        bne.s   .nonum
        lea     lbl_buf,a1
        move.l  d7,d0
        move.l  d1,-(sp)
        moveq   #1,d1
        bsr     decimal
        clr.b   (a1)
        move.l  (sp)+,d1
        lea     lbl_buf,a0
        addq.l  #1,d1
        moveq   #0,d2
        move.w  ar_ry,d2
        addq.l  #1,d2
        moveq   #C_TEXTDIM,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
.nonum: addq.w  #4,d7
        bra.s   .beat
.beats: moveq   #0,d7                           ; the other channels' notes, dim behind
.other: bsr     channels
        cmp.w   d0,d7
        bhs.s   .own
        cmp.w   chan,d7
        beq.s   .skip
        move.w  pos,d0                          ; (of the pattern each plays there)
        move.w  d7,d1
        bsr     pat_of
        move.l  d0,d1
        bsr     rows_of
        move.w  d0,ac_has
        move.l  d1,d0
        bsr     pat_addr
        moveq   #0,d0
        move.w  d7,d0
        lsl.l   #3,d0
        lea     (a1,d0.l),a2
        move.l  #C_DIM,d5
        bsr     draw_notes
.skip:  addq.w  #1,d7
        bra.s   .other
.own:   bsr     col_base                        ; and its own, in its clip's colour
        move.w  ar_rows,ac_has
        bsr     chan_pat
        and.w   #7,d0
        lea     clip_colours,a0
        moveq   #0,d5
        move.b  (a0,d0.w),d5
        add.w   #71,d5                          ; (brighter: 2, 2 and 1 up in the palette's cube)
        bsr     draw_notes
        move.w  row,d7                          ; the cursor's row, and the one playing
        move.l  #C_SNOW,d5
        bsr.s   .rowline
        tst.w   playing
        beq.s   .done
        move.w  playrow,d4
        bsr     play_here
        tst.l   d0
        bne.s   .done
        move.w  playrow,d7
        moveq   #C_VOL,d5
.rowline:
        moveq   #0,d1
        move.w  d7,d1
        bmi.s   .done
        mulu.w  ar_rw,d1
        add.l   #AR_X,d1
        moveq   #0,d2
        move.w  ar_ry,d2
        add.l   #RL_RULER-1,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  ar_keys,d4
        mulu.w  #RL_KEY,d4
        addq.l  #1,d4
        bsr     bar
        moveq   #0,d3                           ; its width on the ruler
        move.w  ar_rw,d3
        moveq   #2,d4
        subq.l  #1,d2
        bsr     bar
.done:  rts

; Key D7's (of those shown) y → D2
key_y:  moveq   #0,d2
        move.w  d7,d2
        mulu.w  #RL_KEY,d2
        add.w   ar_ry,d2
        add.l   #RL_RULER,d2
        rts

; The notes of the column A2 (ac_has rows of it) in the roll, in colour D5
draw_notes:
        movem.l d0-d7/a2,-(sp)
        moveq   #0,d0
        moveq   #-1,d6
        moveq   #0,d7
.row:   cmp.w   ar_rows,d0
        bhs.s   .ended
        cmp.w   ac_has,d0
        bhs.s   .next
        move.b  (a2),d3
        beq.s   .next
        bsr.s   .note
        moveq   #-1,d6
        tst.b   d3
        bmi.s   .next
        move.w  d0,d6
        moveq   #0,d7
        move.b  d3,d7
.next:  lea     TRK_ROWSIZE(a2),a2
        addq.w  #1,d0
        bra.s   .row
.ended: bsr.s   .note
        movem.l (sp)+,d0-d7/a2
        rts
.note:  tst.w   d6                              ; the note D7 from row D6 to row D0
        bmi.s   .out
        movem.l d0-d4,-(sp)
        moveq   #0,d2
        move.w  rl_high,d2
        sub.w   d7,d2                           ; its key, if it is shown
        bmi.s   .hidden
        cmp.w   ar_keys,d2
        bhs.s   .hidden
        mulu.w  #RL_KEY,d2
        add.w   ar_ry,d2
        add.l   #RL_RULER,d2
        moveq   #0,d3
        move.w  d0,d3
        sub.w   d6,d3
        mulu.w  ar_rw,d3
        cmp.l   #2,d3
        blt.s   .narrow
        subq.l  #1,d3
.narrow:
        moveq   #0,d1
        move.w  d6,d1
        mulu.w  ar_rw,d1
        add.l   #AR_X,d1
        moveq   #RL_KEY-1,d4
        bsr     bar
.hidden:
        movem.l (sp)+,d0-d4
.out:   rts

; A clip's colour by its pattern (the palette's cube: the same in every look)
clip_colours:
        dc.b    119,92,144,172,176,88,173,151
txt_clip_moves:
        dc.b    "The clip goes here (Esc: not)",0
txt_clip_copies:
        dc.b    "A copy of the clip goes here (Esc: not)",0
txt_clip_full:
        dc.b    "The song has no room for more patterns",0
        even
