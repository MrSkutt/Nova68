; The tracker's windows 303 Line and Drum Groove (its menu's items of those names), part of tracker.s: a bass line as a TB-303
; plays one, and a drum machine's pattern, made by chance, taken from a list or drawn by hand. Each is a block (TMB_… in
; nova68.i) that is drawn and changed here; the host makes them by chance and puts them in the song (HOST_TRACKMAKE), as the
; editor's tracker does. A line or a groove is heard with the song at once (TRK_TRYLINE, TRK_TRYDRUMS) but is not in the pattern
; until Write It puts it there.

MW              equ     584                     ; a window's contents
MH              equ     260
WIN_LINE        equ     1                       ; their numbers in the app
WIN_DRUMS       equ     2
ML_X            equ     8                       ; the list, at the left …
ML_W            equ     100
ML_Y            equ     30
ML_ROW          equ     12
ML_ROWS         equ     13
MF_Y            equ     192                     ; … the name under it …
MR_X            equ     116                     ; … and the rest at its right
MG_X            equ     (MR_X+24)               ; the steps: from here …
MG_Y            equ     32
LG_W            equ     432                     ; … a line's so wide, two octaves of ML_NOTE each …
ML_NOTE         equ     4
LG_H            equ     (25*ML_NOTE)
LAMP_A          equ     (MG_Y+LG_H+3)           ; (the accents' lights and the slides' under them)
LAMP_S          equ     (LAMP_A+12)
DG_W            equ     400                     ; … a groove's so wide, its drums so high
DG_ROW          equ     14
DG_ARROW        equ     (MG_X+DG_W+4)           ; the arrows that shift one drum
KNOB_W          equ     86
MS_Y            equ     248                     ; the line at the bottom
HIST_N          equ     24                      ; changes kept to be undone
HIST_SLOT       equ     (2*TMB_SIZE)
MK_ROOM         equ     ((HIST_N*HIST_SLOT)+(128*32)) ; each one's memory: them, and the list's names

; a window's own (mctx, A5)
MX_OPEN         equ     0                       ; W  it is open
MX_HEARD        equ     2                       ; W  heard in place of what the pattern has, while it is not written in it
MX_WRITTEN      equ     4                       ; W  the pattern has it as it is
MX_AT           equ     6                       ; W  the change kept last, of …
MX_COUNT        equ     8                       ; W  … so many
MX_TOP          equ     10                      ; W  the list's first row shown
MX_NAMES        equ     12                      ; W  its names …
MX_READY        equ     14                      ; W  … of which so many are ready-made
MX_KEY          equ     16                      ; L  what the last change goes together with to undo
MX_HAVE         equ     20                      ; W  there has been one (it is there again when the window is opened again)
MX_TYPING       equ     22                      ; W  a name being typed
MX_CUR          equ     24                      ; L  its cursor
MX_HIST         equ     28                      ; L  the changes kept
MX_LIST         equ     32                      ; L  the list's names
MX_MSG          equ     36                      ; L  a message, or 0
MX_SHOWN        equ     40                      ; W  the step drawn as the one playing, −1 none
MX_PIXELS       equ     42                      ; L  its contents' pixels, and …
MX_STRIDE       equ     46                      ; L  … their bytes a line (to draw a step in them at a tick)
MX_FIELD        equ     52                      ; 32 B: the name being typed
MX_BLOCK        equ     84                      ; the line or the groove (TMB_…, A4) …
MX_WAS          equ     (MX_BLOCK+TMB_SIZE)     ; … and as it came
MX_SIZE         equ     (MX_WAS+TMB_SIZE)

; a control (line_ctls, drum_ctls)
MC_KIND         equ     0                       ; W  MC_…
MC_X            equ     2
MC_Y            equ     4
MC_W            equ     6
MC_H            equ     8
MC_ARG          equ     10                      ; W  a switch: its word in the block; a knob: which
MC_LABEL        equ     12                      ; L  its text; a number: its entry (MN_…); MC_CALL: what writes it
MC_ACT          equ     16                      ; L  what it does (D0: a stepper's change); 0: only kept
MC_SIZE         equ     20
MC_BUTTON       equ     0
MC_TOGGLE       equ     1
MC_NUMBER       equ     2
MC_CALL         equ     3
MC_KNOB         equ     4
MN_AT           equ     0                       ; W  a number's word in the block, from, to, a press
MN_MIN          equ     2
MN_MAX          equ     4
MN_STEP         equ     6
MN_PRE          equ     8                       ; L  the texts round it
MN_SUF          equ     12

; what is dragged (mk_drags)
DR_NOTE         equ     1
DR_FLAG         equ     2
DR_KNOB         equ     3
DR_DRUM         equ     4

        text

; ── The windows ─────────────────────────────────────────────────────────────

; What happened in window D4 (1 the line's, 2 the drums')
mk_event:
        move.l  d4,d7
        bsr     mk_ctx
        cmp.l   #EV_DRAW,d0
        beq     mk_draw
        cmp.l   #EV_PRESS,d0
        beq     mk_press
        cmp.l   #EV_DRAG,d0
        beq     mk_drag
        cmp.l   #EV_KEY,d0
        beq     mk_key
        cmp.l   #EV_SCROLL,d0
        beq     mk_wheel
        cmp.l   #EV_CLOSE,d0
        beq     mk_close
        cmp.l   #EV_MENU,d0                     ; (the tracker's menu, and a file: its first window's)
        beq.s   .menu
        cmp.l   #EV_FILE,d0
        bne     mk_none
        jsr     file
        bra.s   mk_sheet
.menu:  bsr     menu_chosen
; The first window's file sheet or its question asked for in another: it comes to the front with it
mk_sheet:
        tst.w   fs_on
        bne.s   .front
        tst.w   asking
        beq.s   mk_all
.front: move.l  d0,-(sp)
        moveq   #0,d1
        rom     ROM_APPWINDOW
        move.l  (sp)+,d0
; An answer for the first window given in another, or in a tick: all of them drawn again
mk_all: btst    #0,d0
        beq.s   .done
        and.l   #$FFFFFFFF-APP_REDRAW,d0
        or.l    #APP_REDRAWALL,d0
.done:  rts

; Nothing to say, and: draw it again (the tracker's own are too far for a branch from here)
mk_none:
        moveq   #0,d0
        rts
mk_redraw:
        moveq   #APP_REDRAW,d0
        rts

; Window D7's own → A5, its block A4
mk_ctx: lea     mctx,a5
        cmp.w   #WIN_DRUMS,d7
        bne.s   .line
        lea     MX_SIZE(a5),a5
.line:  lea     MX_BLOCK(a5),a4
        rts

; The app opened: their memory (A0)
mk_open_app:
        movem.l d0/a0-a1,-(sp)
        lea     mctx,a1
        moveq   #1,d0
.each:  move.l  a0,MX_HIST(a1)
        add.l   #HIST_N*HIST_SLOT,a0
        move.l  a0,MX_LIST(a1)
        add.l   #128*32,a0
        lea     MX_SIZE(a1),a1
        dbf     d0,.each
        move.l  SYS+SYS_FRAME_COUNT,mk_seed
        clr.l   HOST+HOST_ARG0                  ; (the time only)
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        eor.l   d0,mk_seed
        or.l    #1,mk_seed
        movem.l (sp)+,d0/a0-a1
        rts

; 303 Line and Drum Groove chosen: its window opened, or in front again
open_line:
        moveq   #WIN_LINE,d7
        lea     txt_line,a0
        bra.s   mk_open
open_drums:
        moveq   #WIN_DRUMS,d7
        lea     txt_drums,a0
mk_open:
        move.l  d7,d1
        move.l  #MW,d2
        move.l  #MH,d3
        moveq   #0,d4
        rom     ROM_APPWINDOW
        tst.l   d0
        bmi     mk_none
        bsr     mk_ctx
        tst.w   MX_OPEN(a5)
        bne     mk_none
        move.w  #1,MX_OPEN(a5)
        bsr     mk_begin
        bra     mk_redraw

; It closes: the pattern is as it is
mk_close:
        clr.w   MX_OPEN(a5)
        clr.w   MX_TYPING(a5)
        bsr     mk_tries
        bra     mk_none

; What it begins with: what the pattern has, else what there was the last time it was open, else one by chance
mk_begin:
        tst.w   MX_HAVE(a5)
        bne.s   .had
        move.l  a4,a0
        move.w  #(TMB_SIZE/4)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        move.w  #16,TMB_LENGTH(a4)
        cmp.w   #WIN_DRUMS,d7
        beq.s   .drums
        move.w  #33,TML_ROOT(a4)
        move.w  #80,TML_NOTES(a4)
        move.w  #30,TML_SLIDES(a4)
        move.w  #35,TML_ACCENTS(a4)
        move.w  #35,TML_OCTAVES(a4)
        bra.s   .had
.drums: move.w  #1,TMB_KIND(a4)
        move.w  #24,TMG_LEAST(a4)
        move.w  #58,TMG_MOST(a4)
        move.w  #25,TMG_LIFE(a4)
        move.w  #1,TMG_SEED(a4)
.had:   move.w  chan,TMB_CHANNEL(a4)
        move.w  inst,TMB_INST(a4)
        bsr     mk_where
        moveq   #TMK_READ,d1
        moveq   #0,d2
        bsr     mk_do
        cmp.l   #1,d0
        beq.s   .there
        tst.w   MX_HAVE(a5)
        bne.s   .first
        moveq   #TMK_RANDOM,d1
        bsr     random28
        move.l  d0,d2
        cmp.w   #WIN_DRUMS,d7
        bne.s   .make
        moveq   #TMK_TAKE,d1
        moveq   #0,d2
.make:  bsr     mk_do
.came:  bsr     mk_came
.first: move.w  #1,MX_HAVE(a5)
        move.w  #1,MX_HEARD(a5)
        move.w  #-1,MX_AT(a5)
        clr.l   MX_MSG(a5)
        clr.w   MX_TYPING(a5)
        moveq   #0,d0
        bsr     mk_keep
        bsr     mk_names
        bsr     mk_show_pick
        bra     mk_state
; What the pattern has: it stays what is heard until something is done to it (a groove with a bar that differs is not quite
; what it is read as)
.there: bsr     mk_came
        bsr.s   .first
        move.w  #1,MX_WRITTEN(a5)
        bra     mk_tries

; It is another one: as it is now is as it came
mk_came:
        movem.l d0/a0-a1,-(sp)
        move.l  a4,a0
        lea     MX_WAS(a5),a1
        move.w  #(TMB_SIZE/4)-1,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
        movem.l (sp)+,d0/a0-a1
        rts

; Another song read: the windows open begin with what that has
mk_newsong:
        movem.l d0-d7/a0-a5,-(sp)
        moveq   #WIN_DRUMS,d7
.each:  bsr     mk_ctx
        clr.w   TMB_INST(a4)
        tst.w   MX_OPEN(a5)
        beq.s   .next
        bsr     mk_begin
.next:  subq.w  #1,d7
        bne.s   .each
        movem.l (sp)+,d0-d7/a0-a5
        rts

; ── The song, and what is tried in it ───────────────────────────────────────

; D1 (TMK_…, D2 its value) done to the block → D0, and its sign
mk_do:  move.l  image,HOST+HOST_ARG0
        move.l  a4,HOST+HOST_ARG1
        move.l  d1,HOST+HOST_ARG2
        move.l  d2,HOST+HOST_ARG3
        move.l  #HOST_TRACKMAKE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        rts

; The pattern it is for is the one shown; the other window's channels are not for it
mk_where:
        movem.l d0/a0,-(sp)
        jsr     cur_pat
        move.w  d0,TMB_PATTERN(a4)
        move.w  pos,TMB_PLACE(a4)               ; (each channel's own there)
        addq.w  #1,TMB_PLACE(a4)
        lea     mctx,a0
        cmp.l   a0,a5
        bne.s   .other
        lea     MX_SIZE(a0),a0
.other: move.w  #-1,TMB_OTHER(a4)
        tst.w   MX_OPEN(a0)
        beq.s   .done
        tst.w   MX_HAVE(a0)
        beq.s   .done
        move.w  MX_BLOCK+TMB_CHANNEL(a0),TMB_OTHER(a4)
.done:  movem.l (sp)+,d0/a0
        rts

; Whether the pattern has it as it is, and so whether it is tried
mk_state:
        movem.l d0-d2,-(sp)
        bsr     mk_where
        moveq   #TMK_ISIN,d1
        moveq   #0,d2
        bsr     mk_do
        cmp.l   #1,d0
        seq     d0
        and.w   #1,d0
        move.w  d0,MX_WRITTEN(a5)
        movem.l (sp)+,d0-d2
; What is tried told the host (HOST_TRACKSONG), and what plays made again with it
mk_tries:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  image,a2
        lea     TRK_TRYLINE(a2),a2
        lea     mctx,a1
        moveq   #0,d2
        moveq   #1,d1
.each:  moveq   #0,d0
        tst.w   MX_OPEN(a1)
        beq.s   .put
        tst.w   MX_HEARD(a1)
        beq.s   .put
        tst.w   MX_WRITTEN(a1)
        bne.s   .put
        move.l  a1,d0
        add.l   #MX_BLOCK,d0
.put:   or.l    (a2),d2
        or.l    d0,d2
        move.l  d0,(a2)+
        lea     MX_SIZE(a1),a1
        dbf     d1,.each
        tst.l   d2                              ; (nothing tried, before or now: nothing to make again)
        beq.s   .done
        cmp.w   #2,relive
        beq.s   .done
        move.w  #3,relive
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The song has changed, or another pattern is shown: what was written may not be there. It is not heard in place of what is,
; until something is done in its window again
mk_look:
        movem.l d0-d7/a0-a5,-(sp)
        clr.w   mk_stale
        bsr     mk_shown
        move.w  d0,mk_patt
        moveq   #WIN_DRUMS,d7
.each:  bsr     mk_ctx
        tst.w   MX_OPEN(a5)
        beq.s   .next
        move.w  MX_WRITTEN(a5),d6
        bsr     mk_state
        tst.w   d6
        beq.s   .next
        tst.w   MX_WRITTEN(a5)
        bne.s   .next
        clr.w   MX_HEARD(a5)
        bsr     mk_tries
.next:  subq.w  #1,d7
        bne.s   .each
        movem.l (sp)+,d0-d7/a0-a5
        rts

; What is shown → D0: the pattern, or, where channels have their own, the position (+ 256)
mk_shown:
        move.w  pos,d0
        jsr     place_own
        bne.s   .far380
        jmp     main_of
.far380:
        add.w   #256,d0
        rts

; Each frame, before the tracker's own. The step that plays is drawn in the windows by itself: all of them drawn again at each
; row takes longer than a frame
mk_tick:
        jsr     noted
        move.w  mctx+MX_OPEN,d0
        or.w    mctx+MX_SIZE+MX_OPEN,d0
        beq     tick
        bsr     mk_shown
        cmp.w   mk_patt,d0
        bne.s   .look
        tst.w   mk_stale
        beq.s   .same
.look:  bsr     mk_look
        bsr     tick
        or.l    #APP_REDRAW,d0
        bra     mk_all
.same:  move.w  playing,-(sp)
        bsr     tick
        move.w  (sp)+,d1
        cmp.w   playing,d1                      ; (it plays no more: their Play button)
        bne     mk_all
        btst    #0,d0
        beq.s   .done
        move.l  d0,-(sp)
        moveq   #0,d1                           ; (the first window's canvas)
        rom     ROM_GFXCANVASGET
        move.l  d0,-(sp)
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,-(sp)
        moveq   #WIN_DRUMS,d7
.each:  bsr     mk_ctx
        tst.w   MX_OPEN(a5)
        beq.s   .next
        bsr     mk_steps
.next:  subq.w  #1,d7
        bne.s   .each
        move.l  (sp)+,d1
        move.l  (sp)+,a0
        moveq   #0,d2
        move.w  win_w,d2
        moveq   #0,d3
        move.w  win_h,d3
        rom     ROM_GFXCANVAS
        move.l  (sp)+,d0
.done:  rts

; Window A5's step that played as the others again, the one that plays now lit
mk_steps:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     mk_playing
        move.w  MX_SHOWN(a5),d7
        cmp.w   d7,d0
        beq.s   .done
        tst.l   MX_PIXELS(a5)
        beq.s   .done
        move.w  d0,MX_SHOWN(a5)
        move.l  MX_PIXELS(a5),a0
        move.l  MX_STRIDE(a5),d1
        move.l  #MW,d2
        move.l  #MH,d3
        rom     ROM_GFXCANVAS
        bsr.s   .step
        move.w  MX_SHOWN(a5),d7
        bsr.s   .step
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
.step:  tst.w   d7
        bmi.s   .none
        cmp.w   TMB_LENGTH(a4),d7
        bhs.s   .none
        tst.w   TMB_KIND(a4)
        beq     ml_step
        lea     TMG_ROW(a4),a3
        moveq   #0,d6
        moveq   #MG_Y,d2
.row:   cmp.w   TMG_ROWS(a4),d6
        bhs.s   .none
        bsr     md_step
        lea     TMG_ROWSIZE(a3),a3
        add.l   #DG_ROW,d2
        addq.w  #1,d6
        bra.s   .row
.none:  rts

; ── Changed ─────────────────────────────────────────────────────────────────

; It has been changed (D0: what goes with the change before to undo, 0 nothing): kept, heard, drawn
mk_change:
        move.w  #1,MX_HEARD(a5)
        clr.l   MX_MSG(a5)
        bsr     mk_keep
        bsr     mk_state
        bra     mk_redraw

mk_keep:
        movem.l d0-d2/a0-a1,-(sp)
        tst.l   d0
        beq.s   .new
        cmp.l   MX_KEY(a5),d0
        beq.s   .store
.new:   move.l  d0,MX_KEY(a5)
        move.w  MX_AT(a5),d1
        addq.w  #1,d1
        cmp.w   #HIST_N,d1
        blo.s   .room
        move.l  MX_HIST(a5),a1                  ; full: the first of them goes
        move.l  a1,a0
        lea     HIST_SLOT(a0),a0
        move.w  #((HIST_N-1)*(HIST_SLOT/4))-1,d2
.down:  move.l  (a0)+,(a1)+
        dbf     d2,.down
        moveq   #HIST_N-1,d1
.room:  move.w  d1,MX_AT(a5)
        addq.w  #1,d1
        move.w  d1,MX_COUNT(a5)
.store: bsr     mk_slot                         ; it, and as it came, there
        move.l  a4,a1
        move.w  #(HIST_SLOT/4)-1,d2
.cp:    move.l  (a1)+,(a0)+
        dbf     d2,.cp
        movem.l (sp)+,d0-d2/a0-a1
        rts

; → A0: the change kept last
mk_slot:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  MX_AT(a5),d0
        mulu.w  #HIST_SLOT,d0
        move.l  MX_HIST(a5),a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

mk_undo:
        tst.w   MX_AT(a5)
        beq     mk_none
        subq.w  #1,MX_AT(a5)
        bra.s   mk_back
mk_redo:
        move.w  MX_AT(a5),d0
        addq.w  #1,d0
        cmp.w   MX_COUNT(a5),d0
        bhs     mk_none
        move.w  d0,MX_AT(a5)
; As the change kept says, but where it is in the song and the 303's knobs as they are
mk_back:
        bsr     mk_slot
        move.l  a4,a1
        bsr     mk_parts
        lea     TMB_SIZE(a0),a0
        lea     MX_WAS(a5),a1
        move.w  #(TMB_SIZE/4)-1,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
        clr.l   MX_KEY(a5)
        clr.l   MX_MSG(a5)
        clr.w   MX_TYPING(a5)
        move.w  #1,MX_HEARD(a5)
        bsr     mk_show_pick
        bsr     mk_state
        bra     mk_redraw

mk_was: lea     MX_WAS(a5),a0
        move.l  a4,a1
        bsr     mk_parts
        moveq   #0,d0
        bra     mk_change

; What makes it the line or the groove it is, from A0 to A1 (blocks)
mk_parts:
        movem.l d0-d2/a0-a3,-(sp)
        lea     line_parts,a2
        tst.w   TMB_KIND(a4)
        beq.s   .each
        lea     drum_parts,a2
.each:  move.w  (a2)+,d0
        bmi.s   .done
        move.w  (a2)+,d1
        lsr.w   #1,d1
        subq.w  #1,d1
.cp:    move.w  (a0,d0.w),(a1,d0.w)
        addq.w  #2,d0
        dbf     d1,.cp
        bra.s   .each
.done:  movem.l (sp)+,d0-d2/a0-a3
        rts

; → D0 not 0 (and Z clear) if it is changed from what it came as
mk_differs:
        movem.l d1-d3/a0-a2,-(sp)
        moveq   #1,d0
        lea     MX_WAS(a5),a0
        move.w  TMB_LENGTH(a4),d1
        cmp.w   TMB_LENGTH(a0),d1
        bne.s   .done
        tst.w   TMB_KIND(a4)
        bne.s   .drums
        move.l  TML_ROOT(a4),d1                 ; (its root and its scale)
        cmp.l   TML_ROOT(a0),d1
        bne.s   .done
        lea     TML_STEPS(a4),a1
        lea     TML_STEPS(a0),a2
        moveq   #31,d2
        bra.s   .longs
.drums: move.w  TMG_ROWS(a4),d3
        cmp.w   TMG_ROWS(a0),d3
        bne.s   .done
        lea     TMG_KIT(a4),a1
        lea     TMG_KIT(a0),a2
        moveq   #5,d2
.kit:   cmp.l   (a1)+,(a2)+
        bne.s   .done
        dbf     d2,.kit
        lea     TMG_ROW(a4),a1
        lea     TMG_ROW(a0),a2
.row:   subq.w  #1,d3
        bmi.s   .same
        move.l  TMR_VOICE(a1),d1
        cmp.l   TMR_VOICE(a2),d1
        bne.s   .done
        moveq   #7,d2
.vol:   move.l  TMR_VOLUMES(a1,d2.w*4),d1
        cmp.l   TMR_VOLUMES(a2,d2.w*4),d1
        bne.s   .done
        dbf     d2,.vol
        lea     TMG_ROWSIZE(a1),a1
        lea     TMG_ROWSIZE(a2),a2
        bra.s   .row
.longs: cmp.l   (a1)+,(a2)+
        bne.s   .done
        dbf     d2,.longs
.same:  moveq   #0,d0
.done:  movem.l (sp)+,d1-d3/a0-a2
        tst.l   d0
        rts

; → D0: a random number of 28 bits (xorshift)
random28:
        movem.l d1-d2,-(sp)
        move.l  mk_seed,d0
        move.l  d0,d1
        lsl.l   #8,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,d1
        moveq   #17,d2
        lsr.l   d2,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,mk_seed
        and.l   #$0FFFFFFF,d0
        movem.l (sp)+,d1-d2
        rts

; ── The list ────────────────────────────────────────────────────────────────

; Its names, the ready-made and one's own
mk_names:
        movem.l d0-d2,-(sp)
        moveq   #TMK_LIST,d1
        move.l  MX_LIST(a5),d2
        bsr     mk_do
        bmi.s   .done
        move.w  d0,MX_NAMES(a5)
        swap    d0
        move.w  d0,MX_READY(a5)
.done:  movem.l (sp)+,d0-d2
        rts

; Name D0's → A0
mk_name:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        lsl.l   #5,d0
        move.l  MX_LIST(a5),a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; → D0: the one it came from, or −1 (N set)
mk_pick:
        movem.l d1/a0-a1,-(sp)
        moveq   #0,d0
.each:  cmp.w   MX_NAMES(a5),d0
        bhs.s   .none
        bsr     mk_name
        lea     MX_WAS+TMB_NAME(a5),a1
.same:  move.b  (a0)+,d1
        cmp.b   (a1)+,d1
        bne.s   .next
        tst.b   d1
        bne.s   .same
        bra.s   .done
.next:  addq.w  #1,d0
        bra.s   .each
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0-a1
        tst.w   d0
        rts

; It is among the rows shown
mk_show_pick:
        movem.l d0-d1,-(sp)
        bsr     mk_pick
        bmi.s   .done
        cmp.w   MX_TOP(a5),d0
        bhs.s   .below
        move.w  d0,MX_TOP(a5)
.below: move.w  MX_TOP(a5),d1
        add.w   #ML_ROWS,d1
        cmp.w   d1,d0
        blo.s   .done
        sub.w   #ML_ROWS-1,d0
        move.w  d0,MX_TOP(a5)
.done:  movem.l (sp)+,d0-d1
        rts

; The one at place D0 taken
mk_take:
        moveq   #TMK_TAKE,d1
        moveq   #0,d2
        move.w  d0,d2
        bsr     mk_do
        bmi     mk_none
        clr.w   MX_TYPING(a5)
        bsr     mk_came
        bsr     mk_show_pick
        moveq   #0,d0
        bra     mk_change

; The wheel (D1 steps): the list, wherever the pointer is
mk_wheel:
        move.w  MX_TOP(a5),d0
        ext.l   d0
        add.l   d1,d0
        add.l   d1,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  MX_NAMES(a5),d2
        sub.w   #ML_ROWS,d2
        bpl.s   .most
        moveq   #0,d2
.most:  cmp.w   d2,d0
        bls.s   .set
        move.w  d2,d0
.set:   cmp.w   MX_TOP(a5),d0
        beq     mk_none
        move.w  d0,MX_TOP(a5)
        bra     mk_redraw

; Keep: it among one's own, under the name typed, or one of its own
mk_keepit:
        tst.w   MX_TYPING(a5)
        beq.s   .keep
        clr.w   MX_TYPING(a5)
        tst.b   MX_FIELD(a5)
        beq.s   .keep
        lea     MX_FIELD(a5),a0
        lea     TMB_NAME(a4),a1
        moveq   #7,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
.keep:  moveq   #TMK_KEEP,d1
        moveq   #0,d2
        bsr     mk_do
        bmi.s   .not
        bsr     mk_came
        bsr     mk_names
        bsr     mk_show_pick
        moveq   #0,d0
        bsr     mk_keep
        move.l  #txt_kept,MX_MSG(a5)
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.not:   move.l  #txt_notkept,MX_MSG(a5)
        bra     mk_redraw

; Forget: the one of one's own chosen out of the list
mk_forget:
        bsr     mk_pick
        bmi     mk_none
        cmp.w   MX_READY(a5),d0
        blo.s   .ready
        moveq   #TMK_FORGET,d1
        moveq   #0,d2
        move.w  d0,d2
        bsr     mk_do
        bmi     mk_none
        bsr     mk_names
        move.l  #txt_forgotten,MX_MSG(a5)
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.ready: move.l  #txt_isready,MX_MSG(a5)
        bra     mk_redraw

; ── What the controls do (D0: a stepper's change; D4 the keys held) ─────────

; Play: the pattern round and round with it, or stopped
mk_play:
        cmp.w   #PL_SONG,playing
        beq.s   .stop
        cmp.w   #PL_PATTERN,playing
        beq.s   .stop
        move.w  #1,MX_HEARD(a5)
        bsr     mk_state
        bsr     play_pattern
        bra     mk_all
.stop:  bsr     stop_now
        bra     mk_all

; Write It: into the pattern shown, one step to undo in the tracker
mk_commit:
        bsr     mk_where
        jsr     cur_pat
        bsr     keep_undo
        moveq   #TMK_WRITE,d1
        moveq   #0,d2
        bsr     mk_do
        bmi.s   .not
        clr.l   MX_MSG(a5)
        clr.w   iblock_for
        tst.w   TMB_KIND(a4)
        bne.s   .drums
        move.w  TMB_INST(a4),inst
.drums: jsr     changed
        bsr     mk_state
        bsr     restructured
        moveq   #APP_REDRAW,d0
        bra     mk_all
.not:   move.w  upos,d0                         ; (nothing to undo after all)
        bne.s   .back
        moveq   #UNDO_N,d0
.back:  subq.w  #1,d0
        move.w  d0,upos
        subq.w  #1,ucount
        move.l  #txt_takenby,MX_MSG(a5)
        bra     mk_redraw

; The next channel with room for it, or the one before
mk_channel:
        bsr     mk_where
        move.l  d0,d2
        moveq   #TMK_CHANNEL,d1
        bsr     mk_do
        bmi     mk_none
        moveq   #0,d0
        bra     mk_change

; By chance: a line, or a part of it; a groove's volumes
mk_random:
        moveq   #0,d3
        bra.s   mk_part
ml_notes:
        moveq   #1,d3
        bra.s   mk_part
ml_rests:
        moveq   #2,d3
        bra.s   mk_part
ml_slides:
        moveq   #3,d3
        bra.s   mk_part
ml_accents:
        moveq   #4,d3
mk_part:
        ror.l   #4,d3
        bsr     random28
        or.l    d3,d0
        move.l  d0,d2
        moveq   #TMK_RANDOM,d1
        bsr     mk_do
        tst.l   d3
        bne.s   .part
        tst.w   TMB_KIND(a4)
        bne.s   .part
        bsr     mk_came                         ; (another line)
.part:  clr.w   MX_TYPING(a5)
        moveq   #0,d0
        bra     mk_change

; Its root changed: its name; its scale: its notes put into it
ml_root:
        moveq   #0,d2
        bra.s   mk_fit
ml_scale:
        move.l  #$100,d2
mk_fit: moveq   #TMK_FIT,d1
        bsr     mk_do
        moveq   #0,d0
        bra     mk_change

; Its length: 8, 12, 16 or 32 steps; a groove's 16 or 32
ml_steps:
        lea     lengths,a0
        moveq   #0,d1
.find:  move.w  (a0,d1.w*2),d2
        cmp.w   TMB_LENGTH(a4),d2
        bhs.s   .at
        addq.w  #1,d1
        cmp.w   #3,d1
        blo.s   .find
.at:    tst.l   d0
        bmi.s   .less
        addq.w  #2,d1
.less:  subq.w  #1,d1
        bmi     mk_none
        cmp.w   #3,d1
        bhi     mk_none
        moveq   #0,d2
        move.w  (a0,d1.w*2),d2
        bra.s   mk_fit
md_steps:
        moveq   #16,d2
        tst.l   d0
        bmi.s   .set
        moveq   #32,d2
.set:   cmp.w   TMB_LENGTH(a4),d2
        beq     mk_none
        bra.s   mk_fit

; A line a step earlier or later
mk_earlier:
        moveq   #-1,d0
        bra.s   mk_shift
mk_later:
        moveq   #1,d0
mk_shift:
        tst.w   TMB_KIND(a4)
        bne     md_shift
        lea     TML_STEPS(a4),a0
        moveq   #0,d1
        move.w  TMB_LENGTH(a4),d1
        subq.w  #1,d1
        beq     mk_none
        tst.l   d0
        bmi.s   .earlier
        move.l  (a0,d1.w*4),d2                  ; the last first
.later: move.l  -4(a0,d1.w*4),(a0,d1.w*4)
        subq.w  #1,d1
        bne.s   .later
        move.l  d2,(a0)
        bra.s   .done
.earlier:
        move.l  (a0),d2                         ; the first last
.up:    move.l  4(a0),(a0)+
        subq.w  #1,d1
        bne.s   .up
        move.l  d2,(a0)
.done:  moveq   #0,d0
        bra     mk_change

; All the drums a step earlier or later (D0 its sign)
md_shift:
        lea     TMG_ROW(a4),a0
        move.w  TMG_ROWS(a4),d3
.each:  subq.w  #1,d3
        bmi.s   .done
        bsr     md_turn
        lea     TMG_ROWSIZE(a0),a0
        bra.s   .each
.done:  moveq   #0,d0
        bra     mk_change

; The drum A0 a step earlier or later (D0), round its end
md_turn:
        movem.l d1-d2/a1,-(sp)
        lea     TMR_VOLUMES(a0),a1
        moveq   #0,d1
        move.w  TMB_LENGTH(a4),d1
        subq.w  #1,d1
        tst.l   d0
        bmi.s   .earlier
        move.b  (a1,d1.w),d2
.later: move.b  -1(a1,d1.w),(a1,d1.w)
        subq.w  #1,d1
        bne.s   .later
        move.b  d2,(a1)
        addq.w  #1,TMR_SHIFTED(a0)
        bra.s   .count
.earlier:
        move.b  (a1),d2
.up:    move.b  1(a1),(a1)+
        subq.w  #1,d1
        bne.s   .up
        move.b  d2,(a1)
        subq.w  #1,TMR_SHIFTED(a0)
.count: move.w  TMR_SHIFTED(a0),d1              ; (0 – its length − 1)
        bpl.s   .most
        add.w   TMB_LENGTH(a4),d1
.most:  cmp.w   TMB_LENGTH(a4),d1
        blo.s   .set
        sub.w   TMB_LENGTH(a4),d1
.set:   move.w  d1,TMR_SHIFTED(a0)
        movem.l (sp)+,d1-d2/a1
        rts

; The groove's: a drum more, another kit, its life chosen anew, the volumes' ends in order
md_more:
        moveq   #99,d2
        moveq   #TMK_VOICE,d1
        bsr     mk_do
        bmi     mk_none
        moveq   #0,d0
        bra     mk_change
md_kit: move.l  d0,d2
        moveq   #TMK_KIT,d1
        bsr     mk_where
        bsr     mk_do
        moveq   #0,d0
        bra     mk_change
md_vary:
        addq.w  #1,TMG_SEED(a4)
        and.w   #$7FFF,TMG_SEED(a4)
        tst.w   TMG_LIFE(a4)
        bne.s   .some
        move.w  #25,TMG_LIFE(a4)
.some:  moveq   #0,d0
        bra     mk_change
md_least:
        move.w  TMG_LEAST(a4),d0
        cmp.w   TMG_MOST(a4),d0
        bls.s   md_volumes
        move.w  d0,TMG_MOST(a4)
        bra.s   md_volumes
md_most:
        move.w  TMG_MOST(a4),d0
        cmp.w   TMG_LEAST(a4),d0
        bhs.s   md_volumes
        move.w  d0,TMG_LEAST(a4)
md_volumes:
        moveq   #2,d0                           ; (one step to undo, all of them)
        bra     mk_change

; ── The controls' texts ─────────────────────────────────────────────────────

; Channel n (a groove's: n–n+3)
mt_channel:
        lea     mk_buf,a1
        lea     txt_k_ch,a0
        bsr     append
        moveq   #0,d0
        move.w  TMB_CHANNEL(a4),d0
        addq.w  #1,d0
        moveq   #1,d1
        bsr     decimal
        tst.w   TMB_KIND(a4)
        beq.s   mt_done
        move.b  #'-',(a1)+
        addq.w  #3,d0
        bsr     decimal
mt_done:
        clr.b   (a1)
        lea     mk_buf,a0
        rts
mt_kit: lea     TMG_KIT(a4),a0
        rts
mt_steps:
        lea     mk_buf,a1
        moveq   #0,d0
        move.w  TMB_LENGTH(a4),d0
        moveq   #1,d1
        bsr     decimal
        lea     txt_k_steps,a0
        bsr     append
        bra.s   mt_done
; "Shift all", or how far, when they are all as far
mt_shift:
        lea     TMG_ROW(a4),a0
        move.w  TMG_ROWS(a4),d1
        move.w  TMR_SHIFTED(a0),d0
        beq.s   .not
.each:  subq.w  #1,d1
        bmi.s   .far
        cmp.w   TMR_SHIFTED(a0),d0
        bne.s   .not
        lea     TMG_ROWSIZE(a0),a0
        bra.s   .each
.not:   lea     txt_k_shift,a0
        rts
.far:   lea     mk_buf,a1
        lea     txt_k_shifted,a0
        bsr     append
        moveq   #1,d1
        bsr     decimal
        bra.s   mt_done

; Control A2's text → A0
mk_label:
        movem.l d0-d1/a1-a2,-(sp)
        move.l  MC_LABEL(a2),a0
        cmp.w   #MC_CALL,(a2)
        bne.s   .number
        jsr     (a0)
        bra.s   .done
.number:
        cmp.w   #MC_NUMBER,(a2)
        bne.s   .done
        move.l  a0,a2
        lea     TML_ROOTNAME(a4),a0             ; (the root and the scale: by their names)
        cmp.w   #TML_ROOT,MN_AT(a2)
        beq.s   .named
        lea     TML_SCALENAME(a4),a0
        cmp.w   #TML_SCALE,MN_AT(a2)
        bne.s   .value
.named: tst.l   MN_PRE(a2)
        beq.s   .done
.value: lea     mk_buf,a1
        move.l  MN_PRE(a2),a0
        bsr     append
        move.w  MN_AT(a2),d1
        moveq   #0,d0
        move.w  (a4,d1.w),d0
        moveq   #1,d1
        bsr     decimal
        move.l  MN_SUF(a2),a0
        bsr     append
        clr.b   (a1)
        lea     mk_buf,a0
.done:  movem.l (sp)+,d0-d1/a1-a2
        rts

; Its controls → A2; control A2's place → D1 – D4
mk_ctls:
        lea     line_ctls,a2
        tst.w   TMB_KIND(a4)
        beq.s   .line
        lea     drum_ctls,a2
.line:  rts
mk_place:
        moveq   #0,d1
        move.w  MC_X(a2),d1
        moveq   #0,d2
        move.w  MC_Y(a2),d2
        moveq   #0,d3
        move.w  MC_W(a2),d3
        moveq   #0,d4
        move.w  MC_H(a2),d4
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

mk_draw:
        moveq   #0,d1
        moveq   #0,d2
        move.l  #MW,d3
        move.l  #MH,d4
        rom     ROM_GFXCLIP
        moveq   #C_PANEL,d5
        rom     ROM_GFXFILL
        moveq   #0,d1                           ; (where it is, for the steps at a tick)
        rom     ROM_GFXCANVASGET
        move.l  d0,MX_PIXELS(a5)
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,MX_STRIDE(a5)
        bsr     mk_playing
        move.w  d0,MX_SHOWN(a5)
        bsr     mk_ctls
.ctl:   move.w  (a2),d6
        bmi     .list
        bsr     mk_place
        cmp.w   #MC_KNOB,d6
        beq.s   .knob
        bsr     mk_label
        cmp.w   #MC_NUMBER,d6
        beq.s   .stepper
        cmp.w   #MC_CALL,d6
        beq.s   .stepper
        moveq   #0,d5
        cmp.w   #MC_TOGGLE,d6
        bne.s   .plain
        move.w  MC_ARG(a2),d0
        move.w  (a4,d0.w),d5
        bra.s   .button
.plain: move.l  MC_ACT(a2),d0                   ; (lit: Write It while it is not, Play while it plays)
        cmp.l   #mk_commit,d0
        bne.s   .notw
        move.w  MX_WRITTEN(a5),d5
        eor.w   #1,d5
        bra.s   .button
.notw:  cmp.l   #mk_play,d0
        bne.s   .button
        cmp.w   #PL_SONG,playing
        beq.s   .lit
        cmp.w   #PL_PATTERN,playing
        bne.s   .button
.lit:   moveq   #1,d5
.button:
        rom     ROM_GUIBUTTON
        bra     .next
.stepper:
        rom     ROM_GUISTEPPER
        bra     .next
.knob:  move.l  MC_LABEL(a2),a0                 ; its name, what it says at the right, its slider under them
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d6
        move.w  MC_ARG(a2),d6
        move.l  d6,d0
        mulu.w  #12,d0
        lea     TML_TEXTS(a4),a0
        add.l   d0,a0
        move.l  d1,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp),d1
        add.l   #KNOB_W,d1
        sub.l   d0,d1
        moveq   #C_TEXTDIM,d3
        rom     ROM_GFXTEXT
        move.l  (sp)+,d1
        add.l   #10,d2
        move.l  #KNOB_W,d3
        moveq   #0,d5
        move.w  TML_KNOBS(a4,d6.w*2),d5
        rom     ROM_GUISLIDER
.next:  lea     MC_SIZE(a2),a2
        bra     .ctl

.list:  moveq   #ML_X-1,d1                      ; the list
        moveq   #ML_Y-1,d2
        moveq   #ML_W+2,d3
        move.l  #(ML_ROWS*ML_ROW)+2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        bsr     mk_pick
        move.w  d0,d6
        moveq   #0,d7
.row:   move.w  MX_TOP(a5),d0
        add.w   d7,d0
        cmp.w   MX_NAMES(a5),d0
        bhs.s   .rows
        move.l  d7,d2
        mulu.w  #ML_ROW,d2
        add.l   #ML_Y,d2
        moveq   #ML_X,d1
        moveq   #ML_W,d3
        moveq   #ML_ROW,d4
        moveq   #0,d5
        cmp.w   d6,d0
        bne.s   .other
        moveq   #1,d5
.other: bsr     mk_name
        cmp.w   MX_READY(a5),d0                 ; (one's own: a star before it)
        blo.s   .ready
        lea     mk_buf,a1
        move.b  #'*',(a1)+
        move.b  #' ',(a1)+
        bsr     append
        clr.b   (a1)
        lea     mk_buf,a0
.ready: rom     ROM_GUILISTROW
        addq.w  #1,d7
        cmp.w   #ML_ROWS,d7
        blo.s   .row
.rows:  lea     TMB_NAME(a4),a0                 ; the name
        moveq   #-1,d5
        tst.w   MX_TYPING(a5)
        beq.s   .field
        lea     MX_FIELD(a5),a0
        bsr     mk_cursor
.field: moveq   #ML_X-1,d1
        move.l  #MF_Y,d2
        moveq   #ML_W+2,d3
        moveq   #17,d4
        rom     ROM_GUIFIELD

        tst.w   TMB_KIND(a4)
        bne.s   .drums
        bsr     ml_grid
        bra.s   .bottom
.drums: bsr     md_grid
.bottom:
        lea     mk_buf,a1                       ; "Pattern 00  Channel 1  Not written yet  Night Bus, changed"
        lea     txt_l_pattern,a0
        bsr     append
        moveq   #0,d0
        move.w  TMB_PATTERN(a4),d0
        moveq   #2,d1
        bsr     decimal
        clr.b   (a1)
        lea     mk_buf,a0
        moveq   #ML_X,d1
        move.l  #MS_Y,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_s_written,a0
        moveq   #C_TEXTDIM,d3
        tst.w   MX_WRITTEN(a5)
        bne.s   .said
        lea     txt_s_notyet,a0
        moveq   #C_RED,d3
        tst.w   MX_HEARD(a5)
        bne.s   .said
        lea     txt_s_notin,a0
        moveq   #C_TEXTDIM,d3
.said:  move.l  #MR_X,d1
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  d0,d1
        add.l   #14,d1
        lea     mk_buf,a1
        lea     TMB_NAME(a4),a0
        bsr     append
        bsr     mk_differs
        beq.s   .asis
        lea     txt_s_changed,a0
        bsr     append
.asis:  clr.b   (a1)
        lea     mk_buf,a0
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  MX_MSG(a5),d3
        beq     mk_none
        move.l  d3,a0
        move.l  d0,d1
        add.l   #14,d1
        moveq   #C_ACCENT,d3
        rom     ROM_GFXTEXT
        bra     mk_none

; The cursor in the name typed, no further than its end → D5
mk_cursor:
        movem.l d0/a1,-(sp)
        moveq   #0,d5
        lea     MX_FIELD(a5),a1
.count: move.b  (a1)+,d0
        beq.s   .done
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .count
        addq.l  #1,d5
        bra.s   .count
.done:  cmp.l   MX_CUR(a5),d5
        bls.s   .ok
        move.l  MX_CUR(a5),d5
.ok:    movem.l (sp)+,d0/a1
        rts

; The step that plays, if what its channel has here does → D0, else −1
mk_playing:
        movem.l d1-d2/a0,-(sp)
        moveq   #-1,d0
        move.w  playrow,d1
        bmi.s   .done
        cmp.w   #PL_PATTERN,playing
        beq.s   .which
        cmp.w   #PL_SONG,playing
        bne.s   .done
.which: move.w  TMB_CHANNEL(a4),d1
        move.w  playpos,d0
        jsr     pat_of
        move.w  d0,d2
        move.w  pos,d0
        jsr     pat_of
        cmp.w   d0,d2
        beq.s   .plays
        moveq   #-1,d0
        bra.s   .done
.plays: moveq   #0,d0
        move.w  playrow,d0
        divu.w  TMB_LENGTH(a4),d0
        swap    d0
        ext.l   d0
.done:  movem.l (sp)+,d1-d2/a0
        rts

; Step D0's place, in steps D6 wide altogether → D1 its x, D3 its width
mk_step:
        move.l  d0,-(sp)
        move.l  d0,d1
        mulu.w  d6,d1
        divu.w  TMB_LENGTH(a4),d1
        and.l   #$FFFF,d1
        addq.w  #1,d0
        moveq   #0,d3
        move.w  d0,d3
        mulu.w  d6,d3
        divu.w  TMB_LENGTH(a4),d3
        and.l   #$FFFF,d3
        sub.l   d1,d3
        add.l   #MG_X,d1
        move.l  (sp)+,d0
        rts

; The line: its notes over two octaves, its accents and its slides
ml_grid:
        moveq   #24,d7                          ; the root's lines named
.name:  moveq   #24,d2
        sub.l   d7,d2
        mulu.w  #ML_NOTE,d2
        add.l   #MG_Y+1,d2
        bsr     ml_name
        sub.w   #12,d7
        bpl.s   .name
        moveq   #0,d7
.step:  bsr     ml_step
        move.l  #LG_W,d6                        ; its lights: accented, slides
        move.l  d7,d0
        bsr     mk_step
        lsr.l   #1,d3
        add.l   d3,d1
        subq.l  #5,d1
        moveq   #10,d3
        moveq   #7,d4
        lea     TML_STEPS(a4),a2
        lea     (a2,d7.w*4),a2
        move.b  1(a2),d0
        move.l  #LAMP_A,d2
        moveq   #C_SEPARATOR,d5
        btst    #TMS_ACCENT,d0
        beq.s   .noacc
        moveq   #C_FX,d5
.noacc: move.l  d0,-(sp)
        rom     ROM_GFXFILL
        move.l  (sp)+,d0
        move.l  #LAMP_S,d2
        moveq   #C_SEPARATOR,d5
        btst    #TMS_SLIDE,d0
        beq.s   .nosl
        moveq   #C_VOL,d5
.nosl:  rom     ROM_GFXFILL
        addq.w  #1,d7
        cmp.w   TMB_LENGTH(a4),d7
        blo.s   .step
        lea     txt_k_a,a0                      ; and what they are
        move.l  #MG_X-10,d1
        move.l  #LAMP_A-1,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_k_s,a0
        move.l  #LAMP_S-1,d2
        rom     ROM_GFXTEXT
        rts

; Step D7 of the line: its ground (each beat lighter, the one that plays more), the scale's lines, its note
ml_step:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  #LG_W,d6
        moveq   #0,d0
        move.w  d7,d0
        bsr     mk_step
        moveq   #MG_Y,d2
        moveq   #LG_H,d4
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        moveq   #C_EMPTY,d5
        cmp.w   MX_SHOWN(a5),d7
        beq.s   .lit
        moveq   #C_BEAT,d5
        move.w  d7,d0
        and.w   #3,d0
        bne.s   .lines
.lit:   subq.l  #1,d3
        rom     ROM_GFXFILL
        addq.l  #1,d3
.lines: moveq   #1,d4
        moveq   #24,d6
        moveq   #MG_Y+1,d2
.line:  move.l  d6,d0
        divu.w  #12,d0
        swap    d0
        move.w  TML_MASK(a4),d5
        btst    d0,d5
        beq.s   .none
        moveq   #C_EMPTY,d5
        tst.w   d0
        bne.s   .fill
        moveq   #C_TEXTDIM,d5
.fill:  rom     ROM_GFXFILL
.none:  addq.l  #ML_NOTE,d2
        dbf     d6,.line
        lea     TML_STEPS(a4),a2
        lea     (a2,d7.w*4),a2
        bsr     ml_note_y                       ; → D2
        moveq   #C_EMPTY,d5
        moveq   #ML_NOTE,d4
        move.b  1(a2),d0
        btst    #TMS_ON,d0
        beq.s   .rests
        moveq   #C_VOL,d5
        btst    #TMS_ACCENT,d0
        beq.s   .soft
        moveq   #C_FX,d5
.soft:  btst    #TMS_SLIDE,d0
        bne.s   .slides
.rests: mulu.w  #5,d3                           ; (as long as it is held: half its step, all of it if it slides)
        lsr.w   #3,d3
        addq.l  #1,d1
        rom     ROM_GFXFILL
        bra.s   .done
.slides:
        rom     ROM_GFXFILL
        move.w  d7,d0                           ; … into the next: a line to it
        addq.w  #1,d0
        cmp.w   TMB_LENGTH(a4),d0
        bhs.s   .done
        add.l   d3,d1
        subq.l  #2,d1
        move.l  d2,d6
        addq.l  #4,a2
        btst    #TMS_ON,1(a2)
        beq.s   .done
        bsr.s   ml_note_y
        cmp.l   d6,d2
        ble.s   .up
        exg     d2,d6
.up:    move.l  d6,d4
        sub.l   d2,d4
        addq.l  #ML_NOTE,d4
        moveq   #2,d3
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Step A2's note's top → D2
ml_note_y:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.b  (a2),d0
        moveq   #24,d2
        sub.l   d0,d2
        mulu.w  #ML_NOTE,d2
        add.l   #MG_Y,d2
        move.l  (sp)+,d0
        rts

; Note D7 (24, 12 or 0) over the root named at the left of its line (D2)
ml_name:
        movem.l d0-d5/a0-a1,-(sp)
        lea     mk_buf,a1
        move.l  d7,d0
        add.w   TML_ROOT(a4),d0
        divu.w  #12,d0
        move.l  d0,d3
        swap    d0
        lea     note_names,a0
        move.b  (a0,d0.w*2),(a1)+
        cmp.b   #'#',1(a0,d0.w*2)
        bne.s   .plain
        move.b  #'#',(a1)+
.plain: subq.w  #1,d3
        add.b   #'0',d3
        move.b  d3,(a1)+
        clr.b   (a1)
        lea     mk_buf,a0
        move.l  #MR_X,d1
        subq.l  #4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d5/a0-a1
        rts

; The groove: a row for each drum, its steps as high as they are loud
md_grid:
        lea     TMG_ROW(a4),a3
        moveq   #0,d6
        moveq   #MG_Y,d2
.row:   cmp.w   TMG_ROWS(a4),d6
        bhs     .done
        move.l  #MR_X,d1                        ; its light: whether Random is for it
        addq.l  #3,d2
        moveq   #6,d3
        moveq   #6,d4
        moveq   #C_SEPARATOR,d5
        tst.w   TMR_CHOSEN(a3)
        beq.s   .dark
        moveq   #C_FX,d5
.dark:  rom     ROM_GFXFILL
        subq.l  #1,d2
        move.l  a3,a0
        move.l  #MR_X+9,d1
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        subq.l  #2,d2
        moveq   #0,d7
.step:  bsr.s   md_step
        addq.w  #1,d7
        cmp.w   TMB_LENGTH(a4),d7
        blo.s   .step
        lea     txt_k_left,a0                   ; and its arrows
        move.l  #DG_ARROW,d1
        moveq   #14,d3
        moveq   #DG_ROW-1,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_k_right,a0
        add.l   #16,d1
        rom     ROM_GUIBUTTON
        lea     TMG_ROWSIZE(a3),a3
        add.l   #DG_ROW,d2
        addq.w  #1,d6
        bra     .row
.done:  lea     txt_hint1,a0
        move.l  #MR_X,d1
        move.l  #224,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_hint2,a0
        move.l  #235,d2
        rom     ROM_GFXTEXT
        rts

; Step D7 of drum A3, its row's top D2
md_step:
        movem.l d0-d6,-(sp)
        move.l  #DG_W,d6
        moveq   #0,d0
        move.w  d7,d0
        bsr     mk_step
        subq.l  #1,d3
        moveq   #DG_ROW-1,d4
        moveq   #C_EMPTY,d5
        cmp.w   MX_SHOWN(a5),d7
        beq.s   .ground
        moveq   #C_GROUND,d5
        move.w  d7,d0
        and.w   #3,d0
        bne.s   .ground
        moveq   #C_BEAT,d5
.ground:
        rom     ROM_GFXFILL
        moveq   #0,d6
        move.b  TMR_VOLUMES(a3,d7.w),d6
        beq.s   .silent
        moveq   #C_INST,d5                      ; soft, as usual, strong
        cmp.w   #32,d6
        bls.s   .bar
        moveq   #C_VOL,d5
        cmp.w   #56,d6
        bls.s   .bar
        moveq   #C_FX,d5
.bar:   move.l  d6,d4                           ; 2 – 11 high, from the bottom
        mulu.w  #9,d4
        add.w   #63,d4
        lsr.w   #6,d4
        addq.w  #2,d4
        moveq   #DG_ROW-2,d0
        sub.l   d4,d0
        add.l   d0,d2
        addq.l  #1,d1
        subq.l  #2,d3
        rom     ROM_GFXFILL
.silent:
        movem.l (sp)+,d0-d6
        rts

; ── Pressed, dragged ────────────────────────────────────────────────────────

mk_press:
        move.l  d1,d5
        move.l  d2,d6
        move.l  d3,mk_mods
        clr.w   mk_drags
        addq.l  #1,mk_dragno
        move.l  #ML_X-1,d1                      ; the name: typed
        move.l  #MF_Y,d2
        moveq   #ML_W+2,d3
        moveq   #17,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .name
        bsr     mk_ctls                         ; the controls
.ctl:   move.w  (a2),d7
        bmi.s   .noctl
        bsr     mk_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .hit
        lea     MC_SIZE(a2),a2
        bra.s   .ctl
.noctl: clr.w   MX_TYPING(a5)
        moveq   #ML_X,d1                        ; the list
        moveq   #ML_Y,d2
        moveq   #ML_W,d3
        move.l  #ML_ROWS*ML_ROW,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .grid
        move.l  d6,d0
        sub.l   #ML_Y,d0
        divu.w  #ML_ROW,d0
        add.w   MX_TOP(a5),d0
        cmp.w   MX_NAMES(a5),d0
        bhs     mk_redraw
        bra     mk_take
.grid:  tst.w   TMB_KIND(a4)
        bne     md_press
        bra     ml_press

.name:  lea     MX_FIELD(a5),a0
        tst.w   MX_TYPING(a5)
        bne.s   .cursor
        clr.b   (a0)                            ; (a ready-made one's, or none of its own: a new name)
        bsr     mk_pick
        bmi.s   .typed
        cmp.w   MX_READY(a5),d0
        blo.s   .typed
        lea     TMB_NAME(a4),a1
        moveq   #7,d0
.cp:    move.l  (a1)+,(a0)+
        dbf     d0,.cp
.typed: move.w  #1,MX_TYPING(a5)
        move.l  #$7FFF,MX_CUR(a5)
        bra     mk_redraw
.cursor:
        move.l  d5,d2
        bsr     mk_cursor
        moveq   #ML_X-1,d1
        moveq   #ML_W+2,d3
        rom     ROM_GUIFIELDHIT
        move.l  d0,MX_CUR(a5)
        bra     mk_redraw

.hit:   move.l  MC_ACT(a2),d0
        cmp.l   #mk_keepit,d0                   ; (the name typed is for Keep)
        beq.s   .kept
        clr.w   MX_TYPING(a5)
.kept:  cmp.w   #MC_KNOB,d7
        bne.s   .notknob
        move.w  #DR_KNOB,mk_drags
        move.w  MC_ARG(a2),mk_from
        move.w  MC_X(a2),mk_val
        bra     mk_turned
.notknob:
        cmp.w   #MC_TOGGLE,d7
        bne.s   .notswitch
        move.w  MC_ARG(a2),d0
        eor.w   #1,(a4,d0.w)
        moveq   #0,d0
        bra     mk_change
.notswitch:
        moveq   #0,d0
        cmp.w   #MC_BUTTON,d7
        beq.s   .act
        move.l  d5,d0                           ; a stepper: its ends, as wide as it is high
        sub.l   d1,d0
        cmp.l   d4,d0
        blt.s   .less
        add.l   d3,d1
        sub.l   d4,d1
        cmp.l   d1,d5
        blt     mk_redraw
        moveq   #1,d0
        bra.s   .step
.less:  moveq   #-1,d0
.step:  cmp.w   #MC_NUMBER,d7
        beq     mk_number
.act:   move.l  MC_ACT(a2),a0
        move.l  mk_mods,d4
        jmp     (a0)

; The number of control A2 up or down (D0; with Shift five times as far)
mk_number:
        move.l  MC_LABEL(a2),a0
        muls.w  MN_STEP(a0),d0
        btst    #0,mk_mods+3
        beq.s   .one
        muls.w  #5,d0
.one:   move.w  MN_AT(a0),d1
        move.w  (a4,d1.w),d2
        ext.l   d2
        add.l   d0,d2
        move.w  MN_MIN(a0),d3
        ext.l   d3
        cmp.l   d3,d2
        bge.s   .low
        move.l  d3,d2
.low:   move.w  MN_MAX(a0),d3
        ext.l   d3
        cmp.l   d3,d2
        ble.s   .high
        move.l  d3,d2
.high:  move.w  d2,(a4,d1.w)
        move.l  MC_ACT(a2),d1
        beq.s   .plain
        move.l  d1,a0
        jmp     (a0)
.plain: move.l  a2,d0                           ; (the same number again: one step to undo)
        bra     mk_change

; The button held in the window: what was pressed goes on
mk_drag:
        move.l  d1,d5
        move.l  d2,d6
        move.w  mk_drags,d0
        beq     mk_none
        cmp.w   #DR_NOTE,d0
        beq     ml_drag
        cmp.w   #DR_FLAG,d0
        beq     ml_flags
        cmp.w   #DR_DRUM,d0
        beq     md_drag
; A knob of the 303's turned to where the pointer is (mk_from which, mk_val its x)
mk_turned:
        move.l  d5,d0
        moveq   #0,d1
        move.w  mk_val,d1
        sub.l   d1,d0
        subq.l  #5,d0
        bpl.s   .low
        moveq   #0,d0
.low:   mulu.w  #1000,d0
        divu.w  #KNOB_W-10,d0
        and.l   #$FFFF,d0
        cmp.l   #1000,d0
        bls.s   .high
        move.l  #1000,d0
.high:  moveq   #0,d1
        move.w  mk_from,d1
        lea     TML_KNOBS(a4,d1.w*2),a0
        cmp.w   (a0),d0
        beq     mk_none
        move.w  d0,(a0)
; The 303 as the knobs have it now: the song's at once, if it has one
ml_sound:
        bsr     mk_where
        moveq   #TMK_SOUND,d1
        moveq   #0,d2
        bsr     mk_do
        tst.l   d0
        ble.s   .own
        clr.w   iblock_for
        jsr     changed
.own:   tst.w   relive
        bne     mk_redraw
        move.w  #3,relive
        bra     mk_redraw
ml_wave:
        eor.w   #1,TML_WAVE(a4)
        bra.s   ml_sound
mt_wave:
        lea     txt_k_saw,a0
        tst.w   TML_WAVE(a4)
        beq.s   .saw
        lea     txt_k_square,a0
.saw:   rts

; The step at D5, in steps D3 wide altogether → D0, N set if there is none
mk_step_at:
        move.l  d5,d0
        sub.l   #MG_X,d0
        bmi.s   .no
        cmp.l   d3,d0
        bge.s   .no
        mulu.w  TMB_LENGTH(a4),d0
        divu.w  d3,d0
        and.l   #$FFFF,d0
        rts
.no:    moveq   #-1,d0
        rts

; A press in the line's grid: a note there, or a rest where its own is; a light on or off
ml_press:
        move.l  #LG_W,d3
        bsr     mk_step_at
        bmi     mk_redraw
        move.w  d0,mk_from
        lea     TML_STEPS(a4),a2
        lea     (a2,d0.w*4),a2
        move.l  d6,d1
        sub.l   #MG_Y,d1
        bmi     mk_redraw
        cmp.l   #LG_H+2,d1
        bge.s   .lights
        move.w  #DR_NOTE,mk_drags
        bsr     ml_note_at                      ; → D1 its note, D2 as it is in the scale
        moveq   #0,d0
        move.b  (a2),d0
        sub.l   d1,d0
        addq.l  #2,d0
        cmp.l   #4,d0
        bhi.s   .put
        btst    #TMS_ON,1(a2)
        beq.s   .put
        bclr    #TMS_ON,1(a2)
        bra     mk_dragged
.put:   move.b  d2,(a2)
        bset    #TMS_ON,1(a2)
        bra     mk_dragged
.lights:
        cmp.l   #MH,d6
        bge     mk_redraw
        moveq   #TMS_ACCENT,d1
        cmp.l   #LAMP_S-2,d6
        blt.s   .which
        moveq   #TMS_SLIDE,d1
        cmp.l   #LAMP_S+10,d6
        bge     mk_redraw
.which: move.w  #DR_FLAG,mk_drags
        move.w  d1,mk_bit
        bchg    d1,1(a2)
        seq     d0                              ; (it was off: on)
        and.w   #1,d0
        move.w  d0,mk_val
        ; (on)

; Changed by the button held since it was pressed: one step to undo
mk_dragged:
        move.l  mk_dragno,d0
        or.l    #$40000000,d0
        bra     mk_change

; The note at D6 → D1, and the scale's nearest → D2
ml_note_at:
        move.l  d6,d1
        sub.l   #MG_Y,d1
        bpl.s   .in
        moveq   #0,d1
.in:    divu.w  #ML_NOTE,d1
        and.l   #$FFFF,d1
        neg.l   d1
        add.l   #24,d1
        bpl.s   .low
        moveq   #0,d1
.low:   moveq   #0,d3                           ; as far down, as far up
.near:  move.l  d1,d2
        sub.l   d3,d2
        bmi.s   .up
        bsr.s   .has
        bne.s   .done
.up:    move.l  d1,d2
        add.l   d3,d2
        cmp.l   #24,d2
        bgt.s   .next
        bsr.s   .has
        bne.s   .done
.next:  addq.l  #1,d3
        cmp.l   #12,d3
        ble.s   .near
        moveq   #0,d2
.done:  rts
.has:   movem.l d0-d1,-(sp)                     ; (Z clear if note D2 is in the scale)
        move.l  d2,d0
        divu.w  #12,d0
        swap    d0
        move.w  TML_MASK(a4),d1
        btst    d0,d1
        movem.l (sp)+,d0-d1
        rts

ml_drag:
        move.l  #LG_W,d3
        bsr     mk_step_at
        bmi     mk_none
        lea     TML_STEPS(a4),a2
        lea     (a2,d0.w*4),a2
        bsr     ml_note_at
        cmp.b   (a2),d2
        bne.s   .put
        cmp.w   mk_from,d0                      ; (where it was pressed: as the press left it)
        beq     mk_none
        btst    #TMS_ON,1(a2)
        bne     mk_none
.put:   move.b  d2,(a2)
        bset    #TMS_ON,1(a2)
        move.w  #-1,mk_from
        bra     mk_dragged

ml_flags:
        move.l  #LG_W,d3
        bsr     mk_step_at
        bmi     mk_none
        lea     TML_STEPS(a4),a2
        lea     (a2,d0.w*4),a2
        move.w  mk_bit,d1
        btst    d1,1(a2)
        sne     d2
        and.w   #1,d2
        cmp.w   mk_val,d2
        beq     mk_none
        bchg    d1,1(a2)
        bra     mk_dragged

; A press among the drums: a step struck or let be, a drum's light, its sound, its arrows
md_press:
        move.l  d6,d1
        sub.l   #MG_Y,d1
        bmi     mk_redraw
        divu.w  #DG_ROW,d1
        cmp.w   TMG_ROWS(a4),d1
        bhs     mk_redraw
        move.w  d1,mk_row
        mulu.w  #TMG_ROWSIZE,d1
        lea     TMG_ROW(a4),a3
        add.l   d1,a3
        cmp.l   #MR_X,d5
        blt     mk_redraw
        cmp.l   #MR_X+8,d5
        blt.s   .light
        cmp.l   #MG_X,d5
        blt.s   .sound
        cmp.l   #DG_ARROW,d5
        bge     .arrows
        move.l  #DG_W,d3
        bsr     mk_step_at
        bmi     mk_redraw
        move.w  d0,mk_from
        move.w  d6,mk_y
        clr.w   mk_paints
        moveq   #0,d1
        move.b  TMR_VOLUMES(a3,d0.w),d1
        move.w  d1,mk_base                      ; (dragged up or down: from so loud)
        beq.s   .strike
        moveq   #0,d1
        bra.s   .set
.strike:
        move.w  mk_loud,d1
        bne.s   .some
        moveq   #48,d1
.some:  move.w  d1,mk_base
.set:   move.w  d1,mk_val
        move.b  d1,TMR_VOLUMES(a3,d0.w)
        move.w  #DR_DRUM,mk_drags
        bra     mk_dragged
.light: eor.w   #1,TMR_CHOSEN(a3)
        moveq   #0,d0
        bra     mk_change
.sound: moveq   #0,d2
        move.w  mk_row,d2
        btst    #0,mk_mods+3
        beq.s   .next
        or.w    #$100,d2
.next:  bsr     mk_where
        moveq   #TMK_VOICE,d1
        bsr     mk_do
        bmi     mk_redraw
        moveq   #0,d0
        bra     mk_change
.arrows:
        moveq   #-1,d0
        cmp.l   #DG_ARROW+15,d5
        blt.s   .turn
        moveq   #1,d0
        cmp.l   #DG_ARROW+30,d5
        bge     mk_redraw
.turn:  move.l  a3,a0
        bsr     md_turn
        moveq   #0,d0
        bra     mk_change

; The button held: along the row the same painted, up or down on the step how loud it is
md_drag:
        moveq   #0,d1
        move.w  mk_row,d1
        mulu.w  #TMG_ROWSIZE,d1
        lea     TMG_ROW(a4),a3
        add.l   d1,a3
        move.l  #DG_W,d3
        bsr     mk_step_at
        bmi.s   .loud
        cmp.w   mk_from,d0
        beq.s   .loud
        move.w  #1,mk_paints
        move.w  d0,mk_from
        move.w  mk_val,d1
        cmp.b   TMR_VOLUMES(a3,d0.w),d1
        beq     mk_none
        move.b  d1,TMR_VOLUMES(a3,d0.w)
        bra     mk_dragged
.loud:  tst.w   mk_paints
        bne     mk_none
        moveq   #0,d1
        move.w  mk_y,d1
        sub.l   d6,d1                           ; (up: louder)
        move.l  d1,d0
        bpl.s   .far
        neg.l   d0
.far:   cmp.l   #3,d0
        blt     mk_none
        move.w  mk_base,d0
        ext.l   d0
        add.l   d0,d1
        bgt.s   .least
        moveq   #1,d1
.least: cmp.l   #64,d1
        ble.s   .most
        moveq   #64,d1
.most:  moveq   #0,d0
        move.w  mk_from,d0
        cmp.b   TMR_VOLUMES(a3,d0.w),d1
        beq     mk_none
        move.b  d1,TMR_VOLUMES(a3,d0.w)
        move.w  d1,mk_val
        move.w  d1,mk_loud
        bra     mk_dragged

; ── Keys ────────────────────────────────────────────────────────────────────

mk_key: tst.w   MX_TYPING(a5)
        bne     .typed
        tst.l   d1
        bne     mk_none
        move.l  d3,d4
        move.l  d2,d0
        and.l   #$FFFF,d0
        move.w  d4,d1
        and.w   #MOD_CMD|MOD_CTRL,d1
        beq.s   .plain
        cmp.w   #KEY_Z,d0                       ; Cmd+Z: this window's; the rest the tracker's
        bne.s   .y
        btst    #0,d4
        bne     mk_redo
        bra     mk_undo
.y:     cmp.w   #KEY_Y,d0
        beq     mk_redo
        cmp.w   #KEY_O,d0
        bne     mk_none
        bsr.l   open_sheet
        bra     mk_sheet
.plain: btst    #2,d4
        beq.s   .noalt
        jsr     alt_keys
        bra     mk_sheet
.noalt: cmp.w   #KEY_SPACE,d0
        beq     mk_play
        cmp.w   #KEY_RETURN,d0
        beq     mk_commit
        cmp.w   #KEY_LEFT,d0
        beq     mk_earlier
        cmp.w   #KEY_RIGHT,d0
        beq     mk_later
        cmp.w   #KEY_R,d0
        beq     mk_random
        cmp.w   #KEY_UP,d0
        bne.s   .down
        moveq   #-1,d3
        bra.s   .list
.down:  cmp.w   #KEY_DOWN,d0
        bne.s   .f8
        moveq   #1,d3
.list:  bsr     mk_pick                         ; the one before, or after, in the list
        ext.l   d0
        add.l   d3,d0
        bpl.s   .top
        moveq   #0,d0
.top:   cmp.w   MX_NAMES(a5),d0
        bhs     mk_none
        bra     mk_take
.f8:    cmp.w   #KEY_F8,d0
        bne.s   .f6
        jsr     play_song
        bra     mk_all
.f6:    cmp.w   #KEY_F6,d0
        beq     mk_play
        cmp.w   #KEY_ESC,d0
        bne.s   .own
        move.l  d7,d1                           ; Esc: its window closed
        rom     ROM_APPWINCLOSE
        bra     mk_close
.own:   tst.w   TMB_KIND(a4)
        bne.s   .drums
        cmp.w   #KEY_N,d0
        beq     ml_notes
        cmp.w   #KEY_S,d0
        beq     ml_slides
        cmp.w   #KEY_A,d0
        beq     ml_accents
        bra     mk_none
.drums: cmp.w   #KEY_V,d0
        beq     md_vary
        bra     mk_none

.typed: tst.l   d1                              ; the name typed: Return keeps it, Esc leaves it
        bne.s   .field
        cmp.w   #KEY_RETURN,d2
        beq     mk_keepit
        cmp.w   #KEY_ESC,d2
        bne.s   .field
        clr.w   MX_TYPING(a5)
        bra     mk_redraw
.field: lea     MX_FIELD(a5),a0
        moveq   #32,d4
        move.l  MX_CUR(a5),d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     mk_none
        and.l   #$FFFF,d0
        move.l  d0,MX_CUR(a5)
        bra     mk_redraw

        data

; The controls: kind, x, y, width, height, word or number, text, what it does
line_ctls:
        dc.w    MC_BUTTON,ML_X-1,8,ML_W+2,18,0
        dc.l    txt_b_play,mk_play
        dc.w    MC_BUTTON,ML_X-1,212,48,18,0
        dc.l    txt_k_keep,mk_keepit
        dc.w    MC_BUTTON,ML_X+50,212,51,18,0
        dc.l    txt_k_forget,mk_forget
        dc.w    MC_BUTTON,116,8,60,18,0
        dc.l    txt_k_random,mk_random
        dc.w    MC_BUTTON,179,8,46,18,0
        dc.l    txt_k_notes,ml_notes
        dc.w    MC_BUTTON,228,8,46,18,0
        dc.l    txt_k_rests,ml_rests
        dc.w    MC_BUTTON,277,8,48,18,0
        dc.l    txt_k_slides,ml_slides
        dc.w    MC_BUTTON,328,8,58,18,0
        dc.l    txt_k_accents,ml_accents
        dc.w    MC_CALL,392,8,78,18,0
        dc.l    mt_channel,mk_channel
        dc.w    MC_BUTTON,474,8,102,18,0
        dc.l    txt_k_write,mk_commit
        dc.w    MC_KNOB,116,161,KNOB_W,24,0
        dc.l    txt_n_cutoff,0
        dc.w    MC_KNOB,208,161,KNOB_W,24,1
        dc.l    txt_n_reso,0
        dc.w    MC_KNOB,300,161,KNOB_W,24,2
        dc.l    txt_n_envmod,0
        dc.w    MC_KNOB,392,161,KNOB_W,24,3
        dc.l    txt_ip_decay,0
        dc.w    MC_KNOB,484,161,KNOB_W,24,4
        dc.l    txt_n_accent,0
        dc.w    MC_KNOB,116,185,KNOB_W,24,5
        dc.l    txt_n_slide,0
        dc.w    MC_KNOB,208,185,KNOB_W,24,6
        dc.l    txt_n_gate,0
        dc.w    MC_KNOB,300,185,KNOB_W,24,7
        dc.l    txt_n_echo,0
        dc.w    MC_KNOB,392,185,KNOB_W,24,8
        dc.l    txt_ip_volume,0
        dc.w    MC_CALL,484,190,92,16,0
        dc.l    mt_wave,ml_wave
        dc.w    MC_NUMBER,116,211,90,16,0
        dc.l    mn_root,ml_root
        dc.w    MC_NUMBER,209,211,160,16,0
        dc.l    mn_scale,ml_scale
        dc.w    MC_CALL,372,211,92,16,0
        dc.l    mt_steps,ml_steps
        dc.w    MC_BUTTON,467,210,22,18,0
        dc.l    txt_k_left,mk_earlier
        dc.w    MC_BUTTON,491,210,22,18,0
        dc.l    txt_k_right,mk_later
        dc.w    MC_BUTTON,516,210,60,18,0
        dc.l    txt_k_undo,mk_undo
        dc.w    MC_NUMBER,116,229,92,16,0
        dc.l    mn_notes,0
        dc.w    MC_NUMBER,211,229,92,16,0
        dc.l    mn_slides,0
        dc.w    MC_NUMBER,306,229,102,16,0
        dc.l    mn_accents,0
        dc.w    MC_NUMBER,411,229,102,16,0
        dc.l    mn_octaves,0
        dc.w    MC_BUTTON,516,228,60,18,0
        dc.l    txt_k_was,mk_was
        dc.w    -1

drum_ctls:
        dc.w    MC_BUTTON,ML_X-1,8,ML_W+2,18,0
        dc.l    txt_b_play,mk_play
        dc.w    MC_BUTTON,ML_X-1,212,48,18,0
        dc.l    txt_k_keep,mk_keepit
        dc.w    MC_BUTTON,ML_X+50,212,51,18,0
        dc.l    txt_k_forget,mk_forget
        dc.w    MC_BUTTON,116,8,60,18,0
        dc.l    txt_k_random,mk_random
        dc.w    MC_NUMBER,179,9,82,16,0
        dc.l    mn_least,md_least
        dc.w    MC_NUMBER,264,9,76,16,0
        dc.l    mn_most,md_most
        dc.w    MC_TOGGLE,343,8,72,18,TMG_EACH
        dc.l    txt_k_each,0
        dc.w    MC_BUTTON,418,8,52,18,0
        dc.l    txt_k_more,md_more
        dc.w    MC_BUTTON,474,8,102,18,0
        dc.l    txt_k_write,mk_commit
        dc.w    MC_CALL,116,179,90,16,0
        dc.l    mt_shift,mk_shift
        dc.w    MC_CALL,209,179,92,16,0
        dc.l    mt_steps,md_steps
        dc.w    MC_NUMBER,304,179,92,16,0
        dc.l    mn_life,0
        dc.w    MC_BUTTON,399,178,44,18,0
        dc.l    txt_k_vary,md_vary
        dc.w    MC_TOGGLE,446,178,64,18,TMG_FILL
        dc.l    txt_k_fill,0
        dc.w    MC_BUTTON,516,178,60,18,0
        dc.l    txt_k_undo,mk_undo
        dc.w    MC_CALL,116,201,130,16,0
        dc.l    mt_kit,md_kit
        dc.w    MC_NUMBER,249,201,84,16,0
        dc.l    mn_swing,0
        dc.w    MC_CALL,336,201,96,16,0
        dc.l    mt_channel,mk_channel
        dc.w    MC_TOGGLE,435,200,75,18,TMG_TEMPO
        dc.l    txt_k_tempo,0
        dc.w    MC_BUTTON,516,200,60,18,0
        dc.l    txt_k_was,mk_was
        dc.w    -1

; The numbers: a word in the block, from, to, a press; what is written before and after
mn_notes:       dc.w    TML_NOTES,0,100,5
        dc.l    txt_n_notes,empty
mn_slides:      dc.w    TML_SLIDES,0,100,5
        dc.l    txt_n_slides,empty
mn_accents:     dc.w    TML_ACCENTS,0,100,5
        dc.l    txt_n_accents,empty
mn_octaves:     dc.w    TML_OCTAVES,0,100,5
        dc.l    txt_n_octaves,empty
mn_least:       dc.w    TMG_LEAST,1,64,1
        dc.l    txt_n_least,empty
mn_most:        dc.w    TMG_MOST,1,64,1
        dc.l    txt_n_most,empty
mn_life:        dc.w    TMG_LIFE,0,100,5
        dc.l    txt_n_life,txt_k_pc
mn_swing:       dc.w    TMG_SWING,0,2,1
        dc.l    txt_n_swing,empty
mn_root:        dc.w    TML_ROOT,24,48,1
        dc.l    0,0
mn_scale:       dc.w    TML_SCALE,0,TML_SCALES-1,1
        dc.l    0,0

; What makes a line the one it is, and a groove: from, bytes … (not where it is in the song, nor the 303's knobs)
line_parts:     dc.w    TMB_NAME,34,TML_ROOT,12,TML_MASK,2,TML_ROOTNAME,(384-TML_ROOTNAME),-1
drum_parts:     dc.w    TMB_NAME,34,TMG_KIT,(576-TMG_KIT),-1
lengths:        dc.w    8,12,16,32

txt_line:       dc.b    "303 Line",0
txt_drums:      dc.b    "Drum Groove",0
txt_m_line:     dc.b    "303 Line...",0
txt_m_drums:    dc.b    "Drum Groove...",0
txt_k_keep:     dc.b    "Keep",0
txt_k_forget:   dc.b    "Forget",0
txt_k_random:   dc.b    "Random",0
txt_k_notes:    dc.b    "Notes",0
txt_k_rests:    dc.b    "Rests",0
txt_k_slides:   dc.b    "Slides",0
txt_k_accents:  dc.b    "Accents",0
txt_k_write:    dc.b    "Write It",0
txt_k_undo:     dc.b    "Undo",0
txt_k_was:      dc.b    "As It Was",0
txt_k_left:     dc.b    "<",0
txt_k_right:    dc.b    ">",0
txt_k_each:     dc.b    "Each Round",0
txt_k_more:     dc.b    "+ Drum",0
txt_k_vary:     dc.b    "Vary",0
txt_k_fill:     dc.b    "Fill",0
txt_k_tempo:    dc.b    "Its Tempo",0
txt_k_ch:       dc.b    "Ch ",0
txt_k_steps:    dc.b    " steps",0
txt_k_shift:    dc.b    "Shift all",0
txt_k_shifted:  dc.b    "Shifted ",0
txt_k_saw:      dc.b    "Saw",0
txt_k_square:   dc.b    "Square",0
txt_k_a:        dc.b    "A",0
txt_k_s:        dc.b    "S",0
txt_k_pc:       dc.b    " %",0
txt_n_cutoff:   dc.b    "Cut off",0
txt_n_reso:     dc.b    "Resonance",0
txt_n_envmod:   dc.b    "Env mod",0
txt_n_accent:   dc.b    "Accent",0
txt_n_slide:    dc.b    "Slide",0
txt_n_gate:     dc.b    "Gate",0
txt_n_echo:     dc.b    "Echo",0
txt_n_notes:    dc.b    "Notes ",0
txt_n_slides:   dc.b    "Slides ",0
txt_n_accents:  dc.b    "Accents ",0
txt_n_octaves:  dc.b    "Octaves ",0
txt_n_least:    dc.b    "From ",0
txt_n_most:     dc.b    "To ",0
txt_n_life:     dc.b    "Life ",0
txt_n_swing:    dc.b    "Swing ",0
txt_s_written:  dc.b    "Written",0
txt_s_notyet:   dc.b    "Not written yet",0
txt_s_notin:    dc.b    "Not in the pattern",0
txt_s_changed:  dc.b    ", changed",0
txt_kept:       dc.b    "Kept",0
txt_notkept:    dc.b    "Could not be kept",0
txt_forgotten:  dc.b    "Forgotten",0
txt_isready:    dc.b    "That one stays",0
txt_takenby:    dc.b    "That channel has other notes: choose another",0
txt_hint1:      dc.b    "Press a step: struck or not. Drag it up or down: how loud. Along: more of it.",0
txt_hint2:      dc.b    "Its name: another sound. Its light: whether Random is for it. < >: it alone shifted.",0
        even

        bss

mctx:       ds.b    2*MX_SIZE                   ; the windows' own: the line's, the groove's
mk_buf:     ds.b    160
        even
mk_seed:    ds.l    1                           ; what chance is made from
mk_mods:    ds.l    1                           ; the keys held at a press
mk_dragno:  ds.l    1                           ; which press it is (what is dragged is one step to undo)
mk_drags:   ds.w    1                           ; what is dragged (DR_…) …
mk_from:    ds.w    1                           ; … from which step (a knob: which) …
mk_row:     ds.w    1                           ; … in which row …
mk_val:     ds.w    1                           ; … with what (a knob: its x)
mk_bit:     ds.w    1
mk_y:       ds.w    1
mk_base:    ds.w    1
mk_paints:  ds.w    1
mk_loud:    ds.w    1                           ; how loud the last stroke was made
mk_patt:    ds.w    1                           ; the pattern shown when they looked last
mk_stale:   ds.w    1                           ; the song has changed since
