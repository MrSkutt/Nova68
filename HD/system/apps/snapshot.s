; Snapshot: pictures of NovaOS's screen: all of it, one window, or a part of it, as a PNG.
;
; Whole Screen (Cmd+1) takes what is shown, without Snapshot's own window, which is away while it is taken.
; A Window (Cmd+2) and A Part (Cmd+3) stop the screen as it is and show it darker: the window under the
; pointer is light, all of it also where another is over it, and a click takes it; a part is dragged over,
; its size beside it, and taken when the button is let go. Space goes from the one to the other, Esc and the
; right button leave it. With Wait first there are some seconds before it is taken (or stopped), to open a menu or
; hold something; With the pointer has the pointer in it.
;
; What was taken is shown at the left, as large as there is room for. Save (Cmd+S) puts it in /Pictures at
; once, Snapshot 1.png, 2 and so on; Save As (Shift+Cmd+S) where it is wanted, a PNG or an .n68i; Copy
; (Cmd+C) for Paint, Folio, Write and Show; Open in Paint (Cmd+E) saves it and opens it there. A PNG has
; the colours the screen had, and round a window's corners it is see-through.
;
; The machine's own window takes a picture too, of whatever is shown, a game as well: Alt+Cmd+S.
;
; NovaOS changes some colours on each line (the desktop's gradient, its shadow, the logo: the line list). What they were
; on each line is kept with the picture: a PNG with any of them in it has all its colours, three bytes a pixel, and
; what is copied has them dithered.
;
; NovaOS tells where its windows are and what is in them (NI_PICTURES), and takes the app's window off the screen
; and puts it back (APP_HIDE, APP_SHOW). While something is chosen the app has the screen to itself, in NovaOS's own
; mode and colours, and NovaOS waits.
        include "nova68.i"

        include "snapshot_form.i"

W               equ     480                     ; its contents' size
H               equ     256
PATH            equ     256
BOX_X           equ     12                      ; the picture's place, its frame too
BOX_Y           equ     12
BOX_W           equ     304
BOX_H           equ     180
THUMB_W         equ     BOX_W-2
THUMB_H         equ     BOX_H-2
LARGER          equ     4                       ; a small one is shown so many times as large, at most
LINE1_Y         equ     198
LINE2_Y         equ     211

WHOLE           equ     1                       ; what is taken
WINDOW          equ     2
PART            equ     3
SETTLE          equ     4                       ; frames until its own window is away
FRAMES          equ     60
LEAST           equ     4                       ; a part so many pixels each way at least: less is a click
SPR_MINE        equ     255                     ; the sprite NovaOS's pointer is
CROSS           equ     15                      ; the cross that is the pointer meanwhile: its size
MOST_NAMES      equ     9999
SLOTS           equ     8                       ; colours that change down the screen, at most
SLOT_ROW        equ     SLOTS*4
MOST_LINES      equ     1080
NO_SLOT         equ     $FF

KEEP_DELAY      equ     0                       ; what NovaOS keeps with its window
KEEP_POINTER    equ     1

KEY_1           equ     $1E
KEY_2           equ     $1F
KEY_3           equ     $20
KEY_E           equ     $08

M_SAVE          equ     1
M_SAVEAS        equ     2
M_PAINT         equ     3
M_COPY          equ     4
M_WHOLE         equ     5
M_WINDOW        equ     6
M_PART          equ     7
M_POINTER       equ     8

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    0                               ; the kinds of file it opens: none
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep_block
        dc.l    APPK_TOOLS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  movem.l d2-d7/a2-a5,-(sp)
        bsr.s   .one
        movem.l (sp)+,d2-d7/a2-a5
        rts
.one:   tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Opened, closed ──────────────────────────────────────────────────────────

open:   move.l  d2,info
        clr.w   waiting
        clr.l   said
        clr.l   pic
        clr.w   unsaved
        clr.b   pic_path
        moveq   #0,d0
        moveq   #0,d2
        tst.l   d1                              ; (started again: how it was)
        beq.s   .new
        move.b  keep_block+KEEP_DELAY,d0
        cmp.b   #3,d0
        bls.s   .may
        moveq   #0,d0
.may:   move.b  keep_block+KEEP_POINTER,d2
.new:   move.l  d0,delay
        move.l  d2,with_pointer
        bsr     keep
        bra     none

; How it is, for NovaOS to keep
keep:   move.b  delay+3,keep_block+KEEP_DELAY
        move.b  with_pointer+3,keep_block+KEEP_POINTER
        rts

; Closing with a picture that is neither saved nor copied: asked about first
close:  tst.w   unsaved
        beq     none
        lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Save, 2 Don't Save, 3 Cancel
        cmp.l   #2,d0
        beq     none
        cmp.l   #1,d0
        bne.s   .stay
        bsr     save_next
        bne.s   .stay
        moveq   #APP_RELOAD,d0
        rts
.stay:  moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program, or is shut down: such a one is saved
leave:  tst.w   unsaved
        beq     none
        bsr     save_next
        bra     none

; ── Taken ───────────────────────────────────────────────────────────────────

; What D0 is (WHOLE, WINDOW or PART) to be taken: its own window away first, and the seconds asked for
take:   tst.w   waiting
        bne     none
        move.w  d0,mode
        move.l  delay,d1
        lea     delays,a0
        move.w  (a0,d1.l*2),d0
        add.w   #SETTLE,d0
        move.w  d0,waiting
        clr.l   said
        move.l  #APP_HIDE,d0
        rts

tick:   tst.w   waiting
        beq     none
        subq.w  #1,waiting
        bne     none
        movem.l d0-d7/a0-a6,-(sp)
        bsr.s   now
        movem.l (sp)+,d0-d7/a0-a6
        move.l  #APP_SHOW|APP_REDRAW,d0
        rts

; Now: the screen as it is kept, and of it what is wanted made the picture
now:    bsr     freeze                          ; → A3 the screen, a block of its own
        beq     .full
        cmp.w   #WHOLE,mode
        bne.s   .choose
        move.l  a3,d0                           ; all of it: that is the picture
        move.l  screen_w,d1
        move.l  screen_h,d2
        moveq   #0,d3
        clr.l   taken_top
        bra     taken
.choose:
        bsr     choose                          ; → D0 1 a part (chosen_x …), 2 a window (A2: NP_…), 0 neither, −1 no memory
        tst.l   d0
        bmi     .fullfree
        beq     .never
        cmp.l   #2,d0
        beq.s   .window
        move.l  chosen_w,d1
        mulu.l  chosen_h,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .fullfree
        move.l  d0,a1                           ; the part: its rows
        move.l  chosen_y,d1
        mulu.l  screen_w,d1
        add.l   chosen_x,d1
        lea     (a3,d1.l),a0
        move.l  chosen_h,d2
.row:   move.l  chosen_w,d1
        move.l  a0,a2
.pixel: move.b  (a2)+,(a1)+
        subq.l  #1,d1
        bne.s   .pixel
        add.l   screen_w,a0
        subq.l  #1,d2
        bne.s   .row
        move.l  chosen_w,d1
        move.l  chosen_h,d2
        moveq   #0,d3
        move.l  chosen_y,taken_top
        bra.s   .mine
.window:
        moveq   #0,d1
        move.w  NP_W(a2),d1
        moveq   #0,d2
        move.w  NP_H(a2),d2
        movem.l d1-d2,-(sp)
        mulu.l  d2,d1
        move.l  d1,d4
        moveq   #0,d2
        rom     ROM_MEMALLOC
        movem.l (sp)+,d1-d2
        tst.l   d0
        beq.s   .fullfree
        move.l  d0,a1
        move.l  NP_PIXELS(a2),a0
.byte:  move.b  (a0)+,(a1)+
        subq.l  #1,d4
        bne.s   .byte
        moveq   #1,d3                           ; (its corners: see-through)
.mine:  bsr.s   taken
        move.l  a3,a0
        rom     ROM_MEMFREE
        rts
.never: move.l  #txt_never,said
        move.l  a3,a0
        rom     ROM_MEMFREE
        rts
.fullfree:
        move.l  a3,a0
        rom     ROM_MEMFREE
.full:  move.l  #txt_nomemory,said
        rts

; The picture is the block D0, D1 × D2, D3 = 1 if it is a window (0 is see-through, and it has no colours that change
; down the screen; if not, its first line was taken_top); the one before it let go
taken:  movem.l d0-d3/a0,-(sp)
        move.l  pic,d4
        beq.s   .none
        move.l  d4,a0
        rom     ROM_MEMFREE
.none:  movem.l (sp)+,d0-d3/a0
        move.l  d0,pic
        move.l  d1,pic_w
        move.l  d2,pic_h
        move.w  d3,pic_see
        move.w  mode,pic_what
        lea     colours,a0                      ; (its colours are those the screen had then)
        lea     pic_pal,a1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        lea     pic_slots,a1                    ; and those that change, on its lines
        moveq   #(256/4)-1,d0
.no:    move.l  #-1,(a1)+
        dbf     d0,.no
        clr.w   pic_exact
        tst.w   pic_see
        bne.s   .unsaved
        lea     slot_of,a0
        lea     pic_slots,a1
        moveq   #(256/4)-1,d0
.slots: move.l  (a0)+,(a1)+
        dbf     d0,.slots
        move.l  taken_top,d0
        lsl.l   #5,d0                           ; (SLOT_ROW)
        lea     slot_rows,a0
        add.l   d0,a0
        lea     pic_rows,a1
        move.l  pic_h,d0
        lsl.l   #3,d0
.rows:  move.l  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .rows
        move.w  slots_n,pic_slots_n
        lea     pic_slots,a1                    ; (is any of them in it?)
        move.l  pic,a0
        move.l  pic_w,d1
        mulu.l  pic_h,d1
        moveq   #0,d0
.look:  move.b  (a0)+,d0
        tst.b   (a1,d0.l)                       ; (a slot, 0 up; $FF none)
        bpl.s   .exact
        subq.l  #1,d1
        bne.s   .look
        bra.s   .unsaved
.exact: move.w  #1,pic_exact
.unsaved:
        move.w  #1,unsaved
        clr.b   pic_path
        clr.l   said
        bra     make_thumb

; The screen copied, with its sprites (the pointer) if they are wanted, and its colours → A3 a block with it, Z set
; if there is no memory for it
freeze: moveq   #0,d0
        move.w  VID+VID_WIDTH,d0
        move.l  d0,screen_w
        move.w  VID+VID_HEIGHT,d0
        move.l  d0,screen_h
        move.l  screen_w,d1
        mulu.l  d0,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,a3
        tst.l   d0
        beq     .done
        move.l  VID+VID_BITMAP,a0
        move.l  a3,a1
        bsr     copy_screen
        lea     VID+VID_PALETTE,a0
        lea     colours,a1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        bsr     read_lines
        tst.l   with_pointer
        beq     .got
        lea     VID+VID_SPRITE,a2
        move.w  #VID_SPRITES-1,d7
.sprite:
        btst    #0,SPR_CTRL+1(a2)
        beq.s   .next
        move.l  SPR_IMAGE(a2),a0
        move.w  SPR_Y(a2),d5
        moveq   #0,d6                           ; its rows
        move.w  SPR_H(a2),d6
        bra.s   .rows
.row:   move.w  SPR_X(a2),d3
        move.w  SPR_W(a2),d4
        bra.s   .cols
.pixel: move.b  (a0)+,d0
        beq.s   .step                           ; (0 see-through)
        tst.w   d3
        bmi.s   .step
        cmp.w   screen_w+2,d3
        bge.s   .step
        tst.w   d5
        bmi.s   .step
        cmp.w   screen_h+2,d5
        bge.s   .step
        moveq   #0,d1
        move.w  d5,d1
        mulu.l  screen_w,d1
        moveq   #0,d2
        move.w  d3,d2
        add.l   d2,d1
        move.b  d0,(a3,d1.l)
.step:  addq.w  #1,d3
.cols:  dbf     d4,.pixel
        addq.w  #1,d5
.rows:  dbf     d6,.row
.next:  lea     VID_SPRITE_SIZE(a2),a2
        dbf     d7,.sprite
.got:   moveq   #1,d0
.done:  rts

; The colours the line list changes, and what they are on each line → slot_of (a colour's slot, or NO_SLOT), slots_n,
; slot_ids, slot_rows (SLOTS longs a line); in colours each as it is half way down
read_lines:
        movem.l d0-d7/a0-a4,-(sp)
        lea     slot_of,a1
        moveq   #(256/4)-1,d0
.none:  move.l  #-1,(a1)+
        dbf     d0,.none
        clr.w   slots_n
        btst    #1,VID+VID_CTRL+1
        beq     .done
        lea     slot_of,a1
        lea     colours,a2
        lea     slot_now,a3
        move.l  VID+VID_COPPER,a0               ; which they are
.which: move.w  (a0),d0
        cmp.w   #COP_END,d0
        beq.s   .all
        move.w  2(a0),d1
        addq.l  #8,a0
        sub.w   #VID_PALETTE,d1
        cmp.w   #256*4,d1
        bhs.s   .which
        lsr.w   #2,d1
        and.l   #$FF,d1
        cmp.b   #NO_SLOT,(a1,d1.l)
        bne.s   .which
        moveq   #0,d2
        move.w  slots_n,d2
        cmp.w   #SLOTS,d2
        bhs.s   .which
        move.b  d2,(a1,d1.l)
        lea     slot_ids,a4
        move.b  d1,(a4,d2.l)
        move.l  (a2,d1.l*4),(a3,d2.l*4)
        addq.w  #1,slots_n
        bra.s   .which
.all:   move.l  VID+VID_COPPER,a0               ; and what they are, line by line
        lea     slot_rows,a4
        moveq   #0,d7
.line:  move.w  (a0),d0                         ; (the list's end: a line below all others)
        cmp.w   d7,d0
        bhi.s   .row
        move.w  2(a0),d1
        move.l  4(a0),d2
        addq.l  #8,a0
        sub.w   #VID_PALETTE,d1
        cmp.w   #256*4,d1
        bhs.s   .line
        lsr.w   #2,d1
        and.l   #$FF,d1
        moveq   #0,d3
        move.b  (a1,d1.l),d3
        cmp.b   #NO_SLOT,d3
        beq.s   .line
        move.l  d2,(a3,d3.l*4)
        bra.s   .line
.row:   moveq   #SLOTS-1,d0
        move.l  a3,a2
.copy:  move.l  (a2)+,(a4)+
        dbf     d0,.copy
        addq.w  #1,d7
        cmp.w   screen_h+2,d7
        blo.s   .line
        move.l  screen_h,d0                     ; half way down
        lsr.l   #1,d0
        lsl.l   #5,d0
        lea     slot_rows,a4
        add.l   d0,a4
        lea     slot_ids,a3
        lea     colours,a2
        move.w  slots_n,d7
        bra.s   .next
.half:  moveq   #0,d1
        move.b  (a3)+,d1
        move.l  (a4)+,(a2,d1.l*4)
.next:  dbf     d7,.half
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The screen's bytes from A0 to A1
copy_screen:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  screen_w,d0
        mulu.l  screen_h,d0
        lsr.l   #5,d0                           ; (a screen's are a multiple of 32)
.copy:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .copy
        movem.l (sp)+,d0-d1/a0-a1
        rts

; ── Chosen ──────────────────────────────────────────────────────────────────

; The screen A3 shown darker, and on it a part dragged over or a window clicked → D0 = 1, chosen_x, _y, _w, _h;
; 2, A2 the window (NP_…); 0 neither; −1 no memory for it
choose: move.l  screen_w,d1                     ; the darker one, and two to draw on
        mulu.l  screen_h,d1
        move.l  d1,d5
        mulu.l  #3,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,rooms
        bne.s   .room
        moveq   #-1,d0
        rts
.room:  move.l  d0,dark
        add.l   d5,d0
        move.l  d0,pages
        add.l   d5,d0
        move.l  d0,pages+4
        bsr     darken
        move.l  VID+VID_BITMAP,was_shown
        suba.l  a0,a0
        rom     ROM_GUITHEME
        move.l  d0,theme
        bsr     drain
        clr.w   page
        clr.w   dragging
        clr.l   lit
        st      changed
        move.l  #-1,mouse                       ; (its place not known yet)
.frame: bsr     look                            ; where the pointer is, and what is under it
        tst.w   changed
        beq.s   .drawn
        clr.w   changed
        bsr     show
.drawn: rom     ROM_WAITVBL
        bsr     put_cross
        bsr     get_key                         ; → D0 a key pressed, or 0
        cmp.l   #KEY_ESC,d0
        beq     .leave
        cmp.l   #KEY_SPACE,d0
        bne.s   .same
        eor.w   #WINDOW^PART,mode               ; the other way of choosing
        clr.w   dragging
        clr.l   lit
        st      changed
.same:  move.w  INP+INP_MOUSE_PRESSED,d0
        btst    #1,d0
        bne     .leave
        cmp.w   #WINDOW,mode
        bne.s   .part
        btst    #0,d0                           ; a window: the one that is light
        beq.s   .frame
        tst.l   lit
        beq.s   .frame
        moveq   #2,d7
        bra.s   .done
.part:  btst    #0,d0                           ; a part: from where it is pressed …
        beq.s   .held
        move.w  #1,dragging
        move.l  mouse,anchor
        st      changed
.held:  tst.w   dragging
        beq     .frame
        move.w  INP+INP_MOUSE_BTN,d0
        btst    #0,d0
        bne     .frame
        bsr     look                            ; … to where it is let go
        clr.w   dragging
        st      changed
        bsr     rect
        cmp.l   #LEAST,chosen_w
        blo     .frame
        cmp.l   #LEAST,chosen_h
        blo     .frame
        moveq   #1,d7
        bra.s   .done
.leave: moveq   #0,d7
.done:  bsr     drain                           ; the button let go, and the screen NovaOS's again
        move.l  was_shown,VID+VID_BITMAP
        rom     ROM_WAITVBL
        move.l  rooms,a0
        rom     ROM_MEMFREE
        move.l  lit,a2
        move.l  d7,d0
        rts

; Where the pointer is now (mouse), and the window under it (lit); what is to be shown changed with it, or not
look:   movem.l d0-d5/a0,-(sp)
        move.w  INP+INP_MOUSE_X,d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.w   screen_w+2,d0
        blt.s   .x1
        move.w  screen_w+2,d0
        subq.w  #1,d0
.x1:    move.w  INP+INP_MOUSE_Y,d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    cmp.w   screen_h+2,d1
        blt.s   .y1
        move.w  screen_h+2,d1
        subq.w  #1,d1
.y1:    move.w  d0,d2
        swap    d2
        move.w  d1,d2
        cmp.l   mouse,d2
        beq.s   .done
        move.l  d2,mouse
        tst.w   dragging
        beq.s   .windows
        st      changed
.windows:
        cmp.w   #WINDOW,mode
        bne.s   .done
        move.l  info,a0                         ; the one in front of those it is in
        move.w  NI_WINDOWS(a0),d3
        moveq   #0,d2
        move.w  NI_PICTURES(a0),d2
        beq.s   .done                           ; (a NovaOS before 0.18.0)
        add.l   d2,a0
        moveq   #0,d4                           ; (how far in front, and which)
        moveq   #0,d5
        bra.s   .next
.window:
        cmp.w   NP_ORDER(a0),d4
        bhs.s   .not
        move.w  d0,d2
        sub.w   NP_X(a0),d2
        bmi.s   .not
        cmp.w   NP_W(a0),d2
        bge.s   .not
        move.w  d1,d2
        sub.w   NP_Y(a0),d2
        bmi.s   .not
        cmp.w   NP_H(a0),d2
        bge.s   .not
        move.w  NP_ORDER(a0),d4
        move.l  a0,d5
.not:   lea     NP_SIZE(a0),a0
.next:  dbf     d3,.window
        cmp.l   lit,d5
        beq.s   .done
        move.l  d5,lit
        st      changed
.done:  movem.l (sp)+,d0-d5/a0
        rts

; The part from where it was pressed to where the pointer is → chosen_x, chosen_y, chosen_w, chosen_h
rect:   movem.l d0-d3,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  anchor,d0
        move.w  mouse,d1
        cmp.l   d0,d1
        bhs.s   .across
        exg     d0,d1
.across:
        move.w  anchor+2,d2
        move.w  mouse+2,d3
        cmp.l   d2,d3
        bhs.s   .down
        exg     d2,d3
.down:  move.l  d0,chosen_x
        move.l  d2,chosen_y
        sub.l   d0,d1
        addq.l  #1,d1
        move.l  d1,chosen_w
        sub.l   d2,d3
        addq.l  #1,d3
        move.l  d3,chosen_h
        movem.l (sp)+,d0-d3
        rts

; What there is to see drawn on the page not shown, and shown: the darker screen, what is chosen light, its size
show:   movem.l d0-d7/a0-a5,-(sp)
        eor.w   #1,page
        moveq   #0,d0
        move.w  page,d0
        lea     pages,a0
        move.l  (a0,d0.l*4),a4                  ; A4 the page
        move.l  dark,a0
        move.l  a4,a1
        bsr     copy_screen
        move.l  a4,a0
        move.l  screen_w,d1
        move.l  screen_w,d2
        move.l  screen_h,d3
        rom     ROM_GFXCANVAS
        moveq   #0,d1
        moveq   #0,d2
        move.l  screen_w,d3
        move.l  screen_h,d4
        rom     ROM_GFXCLIP
        move.l  theme,a5
        cmp.w   #WINDOW,mode
        beq     .window
        tst.w   dragging
        beq     .hint
        bsr     rect
        move.l  chosen_y,d1                     ; the part as it is
        mulu.l  screen_w,d1
        add.l   chosen_x,d1
        lea     (a3,d1.l),a0
        lea     (a4,d1.l),a1
        move.l  chosen_h,d2
.row:   move.l  chosen_w,d1
        move.l  a0,a2
        move.l  a1,d0
.pixel: move.b  (a2)+,(a1)+
        subq.l  #1,d1
        bne.s   .pixel
        move.l  d0,a1
        add.l   screen_w,a0
        add.l   screen_w,a1
        subq.l  #1,d2
        bne.s   .row
        move.l  chosen_x,d1
        move.l  chosen_y,d2
        move.l  chosen_w,d3
        move.l  chosen_h,d4
        moveq   #0,d6                           ; (its label: the size alone)
        bra     .frame
.window:
        tst.l   lit
        beq     .hint
        move.l  lit,a2
        move.l  NP_PIXELS(a2),a0                ; the window, whole
        move.w  NP_X(a2),d1
        ext.l   d1
        move.w  NP_Y(a2),d2
        ext.l   d2
        moveq   #0,d3
        move.w  NP_W(a2),d3
        moveq   #0,d4
        move.w  NP_H(a2),d4
        rom     ROM_GFXPICTURE
        move.l  d3,chosen_w
        move.l  d4,chosen_h
        move.l  a2,d6
; (a frame round D1, D2, D3 × D4, two pixels thick, and what it is beside it)
.frame: movem.l d1-d4,-(sp)
        moveq   #0,d5
        move.b  TH_ACCENT(a5),d5
        moveq   #1,d7
.edge:  subq.l  #1,d1
        subq.l  #1,d2
        addq.l  #2,d3
        addq.l  #2,d4
        rom     ROM_GFXFRAME
        dbf     d7,.edge
        lea     line,a1
        tst.l   d6
        beq.s   .size
        move.l  d6,a0                           ; a window: its name first
        bsr     window_name
        bsr     copy
        lea     txt_comma,a0
        bsr     copy
.size:  move.l  chosen_w,d0
        move.l  chosen_h,d1
        bsr     put_size
        movem.l (sp)+,d1-d4
        lsr.l   #1,d3                           ; its label under it, in the middle; over its foot, if there is no room
        add.l   d3,d1
        add.l   d4,d2
        addq.l  #6,d2
        move.l  screen_h,d0
        sub.l   #18,d0
        cmp.l   d0,d2
        ble.s   .under
        sub.l   #26,d2
        cmp.l   d0,d2
        ble.s   .under
        move.l  d0,d2
.under: bsr     label
        bra.s   .shown
.hint:  lea     line,a1                         ; nothing yet: how it is done
        lea     txt_hint_part,a0
        cmp.w   #WINDOW,mode
        bne.s   .says
        lea     txt_hint_window,a0
.says:  bsr     copy
        move.l  screen_w,d1
        lsr.l   #1,d1
        move.l  screen_h,d2
        lsr.l   #1,d2
        bsr     label
.shown: move.l  a4,VID+VID_BITMAP
        movem.l (sp)+,d0-d7/a0-a5
        rts

; The words in line on a plate of the look's accent, their middle at D1, D2 its top, on the screen
label:  movem.l d0-d6/a0-a1,-(sp)
        move.l  d1,d6
        lea     line,a0
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d3
        add.l   #12,d3
        move.l  d3,d1                           ; (its left, on the screen)
        lsr.l   #1,d1
        sub.l   d1,d6
        move.l  d6,d1
        move.l  screen_w,d0
        sub.l   d3,d0
        subq.l  #2,d0
        cmp.l   d0,d1
        ble.s   .right
        move.l  d0,d1
.right: cmp.l   #2,d1
        bge.s   .left
        moveq   #2,d1
.left:  moveq   #14,d4
        moveq   #0,d5
        move.b  TH_ACCENT(a5),d5
        rom     ROM_GFXFILL
        addq.l  #6,d1
        addq.l  #3,d2
        moveq   #0,d3
        move.b  TH_ONACCENT(a5),d3
        moveq   #STYLE_BOLD,d4
        lea     line,a0
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d6/a0-a1
        rts

; The name of the window A0 (NP_…) → A0
window_name:
        movem.l d0/a1,-(sp)
        move.l  info,a1
        move.l  a0,d0
        sub.l   a1,d0
        moveq   #0,d1
        move.w  NI_PICTURES(a1),d1
        sub.l   d1,d0
        divu.l  #NP_SIZE,d0
        mulu.l  #WI_SIZE,d0
        lea     NI_LIST+WI_NAME(a1),a0
        add.l   d0,a0
        movem.l (sp)+,d0/a1
        rts

; The screen A3 in dark, each colour the one nearest to a good half of it; one that changes down the screen, the
; nearest of those that do
darken: movem.l d0-d7/a0-a2,-(sp)
        lea     colours,a0
        lea     slot_of,a1
        bsr     near_start
        lea     colours,a0
        lea     darker,a1
        move.w  #255,d7
.colour:
        moveq   #0,d4
        moveq   #0,d5
        moveq   #0,d6
        move.b  1(a0),d4
        move.b  2(a0),d5
        move.b  3(a0),d6
        mulu.w  #115,d4                         ; (45 of a hundred)
        lsr.l   #8,d4
        mulu.w  #115,d5
        lsr.l   #8,d5
        mulu.w  #115,d6
        lsr.l   #8,d6
        move.l  a1,d0
        sub.l   #darker,d0
        lea     slot_of,a2
        cmp.b   #NO_SLOT,(a2,d0.l)
        beq.s   .steady
        bsr.s   .slot
        bra.s   .is
.steady:
        bsr     nearest
.is:    move.b  d0,(a1)+
        addq.l  #4,a0
        dbf     d7,.colour
        lea     darker,a2
        move.l  a3,a0
        move.l  dark,a1
        move.l  screen_w,d1
        mulu.l  screen_h,d1
        moveq   #0,d0
.pixel: move.b  (a0)+,d0
        move.b  (a2,d0.l),(a1)+
        subq.l  #1,d1
        bne.s   .pixel
        movem.l (sp)+,d0-d7/a0-a2
        rts

; (the slot whose colour is nearest to D4, D5, D6 → D0 its colour's number)
.slot:  movem.l d1-d3/d7/a0-a2,-(sp)
        lea     slot_ids,a0
        lea     colours,a1
        move.l  #$7FFFFFFF,d7
        moveq   #0,d0
        moveq   #0,d1
.each:  moveq   #0,d2
        move.b  (a0,d1.l),d2
        lea     1(a1,d2.l*4),a2
        moveq   #0,d3
        moveq   #0,d2
        move.b  (a2)+,d2
        sub.l   d4,d2
        muls.w  d2,d2
        add.l   d2,d3
        moveq   #0,d2
        move.b  (a2)+,d2
        sub.l   d5,d2
        muls.w  d2,d2
        add.l   d2,d3
        moveq   #0,d2
        move.b  (a2)+,d2
        sub.l   d6,d2
        muls.w  d2,d2
        add.l   d2,d3
        cmp.l   d7,d3
        bhs.s   .far
        move.l  d3,d7
        moveq   #0,d0
        move.b  (a0,d1.l),d0
.far:   addq.w  #1,d1
        cmp.w   slots_n,d1
        blo.s   .each
        movem.l (sp)+,d1-d3/d7/a0-a2
        rts

; The pointer, a cross, where the mouse is
put_cross:
        movem.l d0-d1/a0,-(sp)
        lea     VID+VID_SPRITE+(SPR_MINE*VID_SPRITE_SIZE),a0
        move.l  #cross,SPR_IMAGE(a0)
        move.l  #(CROSS<<16)|CROSS,SPR_W(a0)
        move.w  mouse,d0
        subq.w  #CROSS/2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  mouse+2,d0
        subq.w  #CROSS/2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        movem.l (sp)+,d0-d1/a0
        rts

; A key pressed since the last time (its code) → D0, or 0
get_key:
        tst.l   INP+INP_CHAR                    ; (letters: not looked at)
        bne.s   get_key
.key:   move.l  INP+INP_KEY,d0
        beq.s   .done
        bpl.s   .key
        and.l   #$FFFF,d0
.done:  rts

; The button let go, and what was pressed until then gone
drain:  movem.l d0,-(sp)
.held:  rom     ROM_WAITVBL
        move.w  INP+INP_MOUSE_BTN,d0
        and.w   #3,d0
        bne.s   .held
        move.w  INP+INP_MOUSE_CLICKS,d0
        move.w  INP+INP_MOUSE_PRESSED,d0
        move.w  INP+INP_MOUSE_WHEEL,d0
.keys:  bsr.s   get_key
        tst.l   d0
        bne.s   .keys
        movem.l (sp)+,d0
        rts

; ── The nearest colour ──────────────────────────────────────────────────────

; The palette the nearest are looked for in: A0, 256 × $AARRGGBB, but those A1 has a slot for: they are not the same
; down the screen
near_start:
        movem.l d0-d1/a0-a2,-(sp)
        lea     near_pal,a2
        move.l  255*4(a0),d1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a2)
        cmp.b   #NO_SLOT,(a1)+
        beq.s   .next
        move.l  d1,(a2)                         ; (as the last is: of two alike the later one is found)
.next:  addq.l  #4,a2
        dbf     d0,.pal
        lea     nears,a0
        move.w  #(32768/2)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The colour D4, D5, D6 dithered at D2, D3 → D0, one of the colour cube's
dithered:
        movem.l d1-d6/a0,-(sp)
        and.l   #3,d2
        and.l   #3,d3
        lea     bayer,a0
        lea     (a0,d3.l*4),a0
        moveq   #0,d1
        move.b  (a0,d2.l),d1
        mulu.w  #80,d4                          ; red and green in 5 steps, blue in 4
        divu.w  #255,d4
        add.w   d1,d4
        lsr.w   #4,d4
        mulu.w  #30,d4
        mulu.w  #80,d5
        divu.w  #255,d5
        add.w   d1,d5
        lsr.w   #4,d5
        mulu.w  #5,d5
        mulu.w  #64,d6
        divu.w  #255,d6
        add.w   d1,d6
        lsr.w   #4,d6
        moveq   #CUBE,d0
        add.w   d4,d0
        add.w   d5,d0
        add.w   d6,d0
        and.l   #$FF,d0
        movem.l (sp)+,d1-d6/a0
        rts

; mixing: the picture's colours on its line D0 (mix_start: all of them, what is see-through as the window's own)
mix_start:
        movem.l d0-d1/a0-a1,-(sp)
        lea     pic_pal,a0
        lea     mixing,a1
        move.w  #255,d1
.pal:   move.l  (a0)+,(a1)+
        dbf     d1,.pal
        tst.w   pic_see
        beq.s   .done
        suba.l  a0,a0
        rom     ROM_GUITHEME
        move.l  d0,a0
        moveq   #0,d0
        move.b  TH_WINDOW(a0),d0
        lea     pic_pal,a0
        move.l  (a0,d0.l*4),mixing
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts
mix_line:
        tst.w   pic_exact
        beq.s   .no
        movem.l d0-d2/a0-a2,-(sp)
        lsl.l   #5,d0
        lea     pic_rows,a0
        add.l   d0,a0
        lea     slot_ids,a1
        lea     mixing,a2
        move.w  pic_slots_n,d2
        bra.s   .next
.slot:  moveq   #0,d1
        move.b  (a1)+,d1
        move.l  (a0)+,(a2,d1.l*4)
.next:  dbf     d2,.slot
        movem.l (sp)+,d0-d2/a0-a2
.no:    rts

; … and those that change down the screen dithered on line D1 of what is drawn: line_dither, four for each slot
; (for a place across with & 3)
dither_line:
        tst.w   pic_exact
        beq.s   .no
        movem.l d0-d7/a0-a2,-(sp)
        move.l  d1,d3
        lea     slot_ids,a1
        lea     line_dither,a2
        move.w  pic_slots_n,d7
        bra.s   .next
.slot:  moveq   #0,d0
        move.b  (a1)+,d0
        lea     mixing+1,a0
        lea     (a0,d0.l*4),a0
        moveq   #0,d4
        moveq   #0,d5
        moveq   #0,d6
        move.b  (a0)+,d4
        move.b  (a0)+,d5
        move.b  (a0),d6
        moveq   #0,d2
.four:  bsr     dithered
        move.b  d0,(a2)+
        addq.l  #1,d2
        cmp.l   #4,d2
        blo.s   .four
.next:  dbf     d7,.slot
        movem.l (sp)+,d0-d7/a0-a2
.no:    rts

; The colour nearest to D4, D5, D6 (red, green, blue), to five bits each → D0; each looked for once. How far a
; colour is from another: twice red's difference squared, four times green's, three times blue's; and three times how
; those differ from each other, so that a grey is a grey
nearest:
        movem.l d1-d7/a0-a3,-(sp)
        move.l  d4,d0
        lsr.l   #3,d0
        lsl.l   #5,d0
        move.l  d5,d1
        lsr.l   #3,d1
        or.l    d1,d0
        lsl.l   #5,d0
        move.l  d6,d1
        lsr.l   #3,d1
        or.l    d1,d0
        lea     nears,a1
        lea     (a1,d0.l*2),a1
        moveq   #0,d0
        move.w  (a1),d0
        bne.s   .known
        lea     near_pal+4,a0                   ; (not 0: see-through)
        move.l  a0,-(sp)
        add.l   #255*4,(sp)
        move.l  #$7FFFFFFF,d7                   ; how near the best is, and it (A2, after it)
        lea     4(a0),a2
.each:  addq.l  #1,a0
        moveq   #0,d2
        move.b  (a0)+,d2
        sub.l   d4,d2
        moveq   #0,d3
        move.b  (a0)+,d3
        sub.l   d5,d3
        moveq   #0,d0
        move.b  (a0)+,d0
        sub.l   d6,d0
        move.l  d2,d1
        sub.l   d3,d1
        muls.w  d1,d1
        move.l  d1,a3
        move.l  d3,d1
        sub.l   d0,d1
        muls.w  d1,d1
        add.l   d1,a3
        move.l  a3,d1
        add.l   d1,a3
        add.l   d1,a3
        muls.w  d2,d2
        lea     (a3,d2.l*2),a3
        muls.w  d3,d3
        lea     (a3,d3.l*4),a3
        muls.w  d0,d0
        lea     (a3,d0.l*2),a3
        add.l   d0,a3
        cmp.l   a3,d7                           ; (as near: the later one)
        blo.s   .not
        move.l  a3,d7
        move.l  a0,a2
.not:   cmp.l   (sp),a0
        blo.s   .each
        addq.l  #4,sp
        move.l  a2,d0
        sub.l   #near_pal,d0
        lsr.l   #2,d0
        subq.l  #1,d0
        or.w    #$100,d0
        move.w  d0,(a1)
.known: and.l   #$FF,d0
        movem.l (sp)+,d1-d7/a0-a3
        rts

; ── The picture shown ───────────────────────────────────────────────────────

; The picture as the window shows it (thumb, thumb_w × thumb_h): a small one whole times larger, a large one with
; each pixel what those it stands for are together
make_thumb:
        movem.l d0-d7/a0-a6,-(sp)
        bsr     mix_start
        lea     pic_pal,a0
        lea     pic_slots,a1
        bsr     near_start
        move.l  #THUMB_W,d0
        divu.l  pic_w,d0
        move.l  #THUMB_H,d1
        divu.l  pic_h,d1
        cmp.l   d0,d1
        bhs.s   .least
        move.l  d1,d0
.least: tst.l   d0
        beq.s   .smaller
        cmp.l   #LARGER,d0
        bls.s   .times
        moveq   #LARGER,d0
.times: move.l  pic_w,d1
        mulu.l  d0,d1
        move.l  d1,thumb_w
        move.l  pic_h,d1
        mulu.l  d0,d1
        move.l  d1,thumb_h
        bra.s   .sized
.smaller:
        move.l  #THUMB_W,d2                     ; as wide as there is room for, or as high
        move.l  d2,d3
        mulu.l  pic_h,d3
        divu.l  pic_w,d3
        cmp.l   #THUMB_H,d3
        bls.s   .wide
        move.l  #THUMB_H,d3
        move.l  d3,d2
        mulu.l  pic_w,d2
        divu.l  pic_h,d2
.wide:  tst.l   d2
        bne.s   .some
        moveq   #1,d2
.some:  tst.l   d3
        bne.s   .high
        moveq   #1,d3
.high:  move.l  d2,thumb_w
        move.l  d3,thumb_h
.sized: lea     thumb_cols,a0                   ; the picture's columns each of its columns is of: from, and how many
        moveq   #0,d6
.cols:  move.l  d6,d0
        mulu.l  pic_w,d0
        divu.l  thumb_w,d0
        addq.l  #1,d6
        move.l  d6,d1
        mulu.l  pic_w,d1
        divu.l  thumb_w,d1
        sub.l   d0,d1
        bne.s   .columns
        moveq   #1,d1
.columns:
        move.w  d0,(a0)+
        move.w  d1,(a0)+
        cmp.l   thumb_w,d6
        blo.s   .cols
        lea     thumb,a4
        moveq   #0,d7                           ; the row
.row:   move.l  d7,d0                           ; the picture's rows it is of: from, and how many
        mulu.l  pic_h,d0
        divu.l  thumb_h,d0
        bsr     mix_line
        move.l  d7,d1
        bsr     dither_line
        addq.l  #1,d1
        mulu.l  pic_h,d1
        divu.l  thumb_h,d1
        sub.l   d0,d1
        bne.s   .rows
        moveq   #1,d1
.rows:  move.l  d1,rows_of
        mulu.l  pic_w,d0
        add.l   pic,d0
        move.l  d0,from_row
        lea     thumb_cols,a5
        moveq   #0,d6                           ; the column
.column:
        move.l  from_row,a0
        moveq   #0,d0
        move.w  (a5)+,d0
        add.l   d0,a0                           ; A0 the first of them, D1 so many across
        moveq   #0,d1
        move.w  (a5)+,d1
        moveq   #0,d3
        move.b  (a0),d3                         ; all of them of one colour: it
        move.l  rows_of,d2
        move.l  a0,a2
.alike: move.l  a2,a3
        move.l  d1,d0
.same:  cmp.b   (a3)+,d3
        bne.s   .mixed
        subq.l  #1,d0
        bne.s   .same
        add.l   pic_w,a2
        subq.l  #1,d2
        bne.s   .alike
        lea     pic_slots,a2                    ; one that changes down the screen: dithered
        moveq   #0,d0
        move.b  (a2,d3.l),d0
        bmi.s   .put
        lsl.l   #2,d0
        move.l  d6,d2
        and.l   #3,d2
        add.l   d2,d0
        lea     line_dither,a2
        move.b  (a2,d0.l),d3
.put:   move.b  d3,(a4)+
        addq.l  #1,d6
        cmp.l   thumb_w,d6
        blo.s   .column
        addq.l  #1,d7
        cmp.l   thumb_h,d7
        blo     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts
; (what they are together)
.mixed: movem.l d6-d7,-(sp)
        moveq   #0,d4
        moveq   #0,d5
        moveq   #0,d6
        lea     mixing,a1
        move.l  rows_of,d2
.its:   move.l  a0,a2
        move.l  d1,d7
.each:  moveq   #0,d0
        move.b  (a2)+,d0
        lea     1(a1,d0.l*4),a3
        moveq   #0,d0
        move.b  (a3)+,d0
        add.l   d0,d4
        moveq   #0,d0
        move.b  (a3)+,d0
        add.l   d0,d5
        moveq   #0,d0
        move.b  (a3),d0
        add.l   d0,d6
        subq.l  #1,d7
        bne.s   .each
        add.l   pic_w,a0
        subq.l  #1,d2
        bne.s   .its
        mulu.l  rows_of,d1
        divu.l  d1,d4
        divu.l  d1,d5
        divu.l  d1,d6
        bsr     nearest
        move.b  d0,d3
        movem.l (sp)+,d6-d7
        bra.s   .put

draw:   suba.l  a0,a0                           ; the look's colours
        rom     ROM_GUITHEME
        move.l  d0,a5
        moveq   #BOX_X,d1                       ; the picture's place
        moveq   #BOX_Y,d2
        move.l  #BOX_W,d3
        move.l  #BOX_H,d4
        moveq   #0,d5
        move.b  TH_SHADE(a5),d5
        rom     ROM_GFXFRAME
        tst.l   pic
        beq.s   .none
        move.l  #THUMB_W,d1                     ; in its middle
        sub.l   thumb_w,d1
        lsr.l   #1,d1
        add.l   #BOX_X+1,d1
        move.l  #THUMB_H,d2
        sub.l   thumb_h,d2
        lsr.l   #1,d2
        add.l   #BOX_Y+1,d2
        move.l  thumb_w,d3
        move.l  thumb_h,d4
        lea     thumb,a0
        rom     ROM_GFXPICTURE
        bra.s   .words
.none:  lea     txt_none,a0
        moveq   #STYLE_BOLD,d4
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        move.l  #BOX_Y+(BOX_H/2)-12,d2
        bsr     middle
        lea     txt_none2,a0
        moveq   #0,d4
        move.l  #BOX_Y+(BOX_H/2)+2,d2
        bsr     middle
.words: tst.l   pic                             ; what it is …
        beq.s   .said
        lea     line,a1
        moveq   #0,d0
        move.w  pic_what,d0
        lea     whats,a0
        move.l  (a0,d0.l*4),a0
        bsr     copy
        move.l  pic_w,d0
        move.l  pic_h,d1
        bsr     put_size
        lea     line,a0
        moveq   #BOX_X,d1
        move.l  #LINE1_Y,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.said:  move.l  said,d0                         ; … and what was done with it
        bne.s   .tell
        move.l  #txt_unsaved,d0
        tst.w   unsaved
        bne.s   .tell
        move.l  #txt_hello,d0
        tst.l   pic
        bne.s   .form
.tell:  move.l  d0,a0
        moveq   #BOX_X,d1
        move.l  #LINE2_Y,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.form:  lea     form,a0
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        bra     none

; The text A0 at D2, in the middle of the picture's place (D3 its colour, D4 its style)
middle: movem.l d0-d1,-(sp)
        move.l  d4,d1
        rom     ROM_GFXTEXTW
        move.l  #BOX_W,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        add.l   #BOX_X,d1
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d1
        rts

; ── Pressed ─────────────────────────────────────────────────────────────────

press:  lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT                     ; → its id, and in the upper word the part
        move.l  d0,d3
        swap    d3
        and.l   #$FFFF,d3
        and.l   #$FFFF,d0
        cmp.w   #ID_WHOLE,d0
        beq     take_whole
        cmp.w   #ID_WINDOW,d0
        beq     take_window
        cmp.w   #ID_PART,d0
        beq     take_part
        cmp.w   #ID_SAVE,d0
        beq     save
        cmp.w   #ID_SAVEAS,d0
        beq     save_as
        cmp.w   #ID_COPY,d0
        beq     copied
        cmp.w   #ID_PAINT,d0
        beq     in_paint
        cmp.w   #ID_POINTER,d0
        beq     pointer
        cmp.w   #ID_DELAY,d0
        bne     none
        cmp.l   #3,d3
        bhi     none
        move.l  d3,delay
        bsr     keep
        bra     redraw

pointer:
        eor.l   #1,with_pointer
        bsr     keep
        bra     redraw

take_whole:
        moveq   #WHOLE,d0
        bra     take
take_window:
        moveq   #WINDOW,d0
        bra     take
take_part:
        moveq   #PART,d0
        bra     take

key:    btst    #3,d3
        beq     none
        cmp.l   #KEY_1,d2
        beq     take_whole
        cmp.l   #KEY_2,d2
        beq     take_window
        cmp.l   #KEY_3,d2
        beq     take_part
        cmp.l   #KEY_C,d2
        beq     copied
        cmp.l   #KEY_E,d2
        beq     in_paint
        cmp.l   #KEY_S,d2
        bne     none
        btst    #0,d3
        bne     save_as
        bra     save

menu_chosen:
        lea     menu_does,a0
.each:  move.w  (a0)+,d0
        beq     none
        move.l  (a0)+,a1
        cmp.w   d0,d1
        bne.s   .each
        jmp     (a1)

; ── Saved, copied ───────────────────────────────────────────────────────────

; Is there a picture? → Z set if not, and that is said
is_one: tst.l   pic
        bne.s   .done
        move.l  #txt_nothing,said
        cmp.w   d0,d0
.done:  rts

; Save: in /Pictures, under the next name there is
save:   bsr.s   is_one
        beq     redraw
        tst.b   pic_path                        ; (saved already)
        beq.s   .new
        lea     txt_already,a0
        bsr     say_path
        bra     redraw
.new:   bsr.s   save_next
        bne     redraw
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; … → Z set if it was
save_next:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  #txt_pictures,HOST+HOST_ARG0    ; (there already, as a rule)
        move.l  #HOST_MKDIR,HOST+HOST_CMD
        moveq   #1,d2
.name:  lea     new_path,a1
        lea     txt_name,a0
        bsr     copy
        move.l  d2,d0
        bsr     number
        lea     txt_png,a0
        bsr     copy
        lea     new_path,a0
        bsr     exists
        bne.s   .free
        addq.l  #1,d2
        cmp.l   #MOST_NAMES,d2
        bls.s   .name
.free:  lea     new_path,a0
        bsr     save_file
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Save As: the file sheet
save_as:
        bsr     is_one
        beq     redraw
        moveq   #FS_SAVE,d0
        moveq   #0,d1
        lea     pic_path,a0
        tst.b   (a0)
        bne.s   .from
        lea     txt_from,a0
.from:  lea     kinds,a1
        lea     txt_t_save,a2
        bsr     fs_start
        bra     redraw

fs_chosen:
        bsr.s   save_file
        bne     redraw
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; The picture in the file A0, a PNG or (its ending) an .n68i → Z set if it was; what became of it is said
save_file:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a4
        move.l  a0,a1                           ; its ending
.end:   tst.b   (a1)+
        bne.s   .end
        cmp.b   #'i',-2(a1)
        beq     .image
        cmp.b   #'I',-2(a1)
        beq     .image
        move.l  pic_w,d5                        ; a PNG: room for its file, and to make it in
        tst.w   pic_exact
        beq.s   .row
        mulu.l  #3,d5
.row:   move.l  d5,d3
        mulu.l  pic_h,d3                        ; (D3 its pixels, if they are three bytes each)
        addq.l  #1,d5
        mulu.l  pic_h,d5
        move.l  d5,d1
        lsr.l   #3,d1
        add.l   d5,d1
        add.l   #PNGF_ROOM+3,d1
        and.l   #-4,d1
        move.l  d1,d4
        add.l   #PNGF_WORK,d1
        add.l   d5,d1
        addq.l  #3,d1
        and.l   #-4,d1
        move.l  d1,d6                           ; (where those are made)
        tst.w   pic_exact
        beq.s   .room
        add.l   d3,d1
.room:  moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .full
        move.l  d0,a5
        move.l  pic,a0
        lea     pic_pal,a1
        tst.w   pic_exact
        beq.s   .make
        lea     (a5,d6.l),a1
        bsr     all_colours
        lea     (a5,d6.l),a0
        suba.l  a1,a1
.make:  move.l  a5,a2
        lea     (a5,d4.l),a3
        move.l  pic_w,d0
        move.l  pic_h,d1
        moveq   #0,d2
        move.w  pic_see,d2
        bsr     png_make_file
        move.l  d0,d2
        bra.s   .write
.image: bsr     make_image                      ; → A5, D2
        beq     .full
.write: move.l  a4,a0
        move.l  a5,a2
        bsr     write_file
        sne     d7
        move.l  a5,a0
        rom     ROM_MEMFREE
        tst.b   d7
        bne.s   .not
        lea     pic_path,a1                     ; there now
        move.l  a4,a0
        cmp.l   a0,a1
        beq.s   .kept
        bsr     copy
.kept:  clr.w   unsaved
        lea     txt_saved,a0
        bsr.s   say_path
        moveq   #0,d0
        bra.s   .done
.full:  move.l  #txt_nomemory,said
        moveq   #1,d0
        bra.s   .done
.not:   move.l  #txt_notsaved,said
        moveq   #1,d0
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The picture at A1, three bytes a pixel: red, green, blue
all_colours:
        movem.l d0-d3/a0-a3,-(sp)
        bsr     mix_start
        move.l  pic,a0
        lea     mixing,a2
        moveq   #0,d3
.row:   move.l  d3,d0
        bsr     mix_line
        move.l  pic_w,d2
        moveq   #0,d0
.pixel: move.b  (a0)+,d0
        lea     1(a2,d0.l*4),a3
        move.b  (a3)+,(a1)+
        move.b  (a3)+,(a1)+
        move.b  (a3),(a1)+
        subq.l  #1,d2
        bne.s   .pixel
        addq.l  #1,d3
        cmp.l   pic_h,d3
        blo.s   .row
        movem.l (sp)+,d0-d3/a0-a3
        rts

; "A0 its path" said
say_path:
        movem.l a0-a1,-(sp)
        lea     told,a1
        bsr     copy
        lea     pic_path,a0
        cmp.b   #'/',(a0)
        bne.s   .path
        addq.l  #1,a0
.path:  bsr     copy
        move.l  #told,said
        movem.l (sp)+,a0-a1
        rts

; The picture as an .n68i of NovaOS's colours → A5 a block with it, D2 its bytes; Z set if there is no memory
make_image:
        movem.l d0-d1/d5/a0-a1,-(sp)
        move.l  pic_w,d5
        mulu.l  pic_h,d5
        move.l  d5,d1
        add.l   #32,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,a5
        tst.l   d0
        beq     .done
        lea     image_head,a0
        move.l  a5,a1
        moveq   #7,d0
.head:  move.l  (a0)+,(a1)+
        dbf     d0,.head
        move.w  pic_w+2,IMG_W(a5)
        move.w  pic_h+2,IMG_H(a5)
        move.l  d5,IMG_SIZE(a5)
        move.l  d5,IMG_FRAMESIZE(a5)
        move.l  pic,a0
        move.l  d5,d2
        add.l   #32,d2
        tst.w   pic_exact
        bne.s   .dither
.byte:  move.b  (a0)+,(a1)+
        subq.l  #1,d5
        bne.s   .byte
        bra.s   .made
.dither:                                        ; those that change down the screen dithered, the others as they are
        movem.l d1-d4/a2-a3,-(sp)
        bsr     mix_start
        lea     pic_slots,a2
        lea     line_dither,a3
        moveq   #0,d3
.row:   move.l  d3,d0
        bsr     mix_line
        move.l  d3,d1
        bsr     dither_line
        moveq   #0,d2
        moveq   #0,d0
.pixel: move.b  (a0)+,d0
        moveq   #0,d1
        move.b  (a2,d0.l),d1
        bmi.s   .as
        lsl.l   #2,d1
        move.l  d2,d4
        and.l   #3,d4
        add.l   d4,d1
        move.b  (a3,d1.l),d0
.as:    move.b  d0,(a1)+
        addq.l  #1,d2
        cmp.l   pic_w,d2
        blo.s   .pixel
        addq.l  #1,d3
        cmp.l   pic_h,d3
        blo.s   .row
        movem.l (sp)+,d1-d4/a2-a3
.made:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/d5/a0-a1
        rts

; Copy: on the scrap, for Paint, Folio, Write and Show
copied: bsr     is_one
        beq     redraw
        bsr     make_image
        beq.s   .full
        lea     txt_scrap,a0
        move.l  a5,a2
        bsr.s   write_file
        sne     d7
        move.l  a5,a0
        rom     ROM_MEMFREE
        move.l  #txt_notcopied,said
        tst.b   d7
        bne     redraw
        clr.l   HOST+HOST_ARG0                  ; (the text copied before it is not what Cmd+V means now)
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        clr.w   unsaved
        move.l  #txt_copied,said
        bra     redraw
.full:  move.l  #txt_nomemory,said
        bra     redraw

; Open in Paint: saved first, if it is not
in_paint:
        bsr     is_one
        beq     redraw
        tst.b   pic_path
        bne.s   .there
        bsr     save_next
        bne     redraw
.there: lea     pic_path,a0
        moveq   #0,d0
        move.w  #APP_EDIT|APP_REDRAW|APP_RELOAD,d0
        rts

; D2 bytes from A2 in the file A0 → Z set if they were
write_file:
        movem.l d0-d4/a0,-(sp)
        move.l  d2,d4
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  a2,a0
        move.l  d4,d2
        rom     ROM_WRITE
        move.l  d0,d2
        move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   d4,d2
        beq.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d4/a0
        rts

; Is the file A0 there? → Z set if it is
exists: movem.l d0-d1,-(sp)
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d1
        rom     ROM_CLOSE
        moveq   #0,d0
.no:    tst.l   d0
        movem.l (sp)+,d0-d1
        rts

; ── Words ───────────────────────────────────────────────────────────────────

; The text A0 at A1 → A1 its end (its 0)
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

; "D0 × D1" at A1
put_size:
        bsr.s   number
        lea     txt_by,a0
        bsr.s   copy
        move.l  d1,d0

; The number D0 at A1 → A1 its end
number: movem.l d0-d1/a0,-(sp)
        lea     digits_end,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        bsr.s   copy
        movem.l (sp)+,d0-d1/a0
        rts

        include "../files.s"
        include "../pngmake.s"

        data
        even
form:           incbin  "snapshot.form"
        even
icon_pic:       incbin  "snapshot_icon.bin"
        even
menu:   dc.l    txt_m_file
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_PAINT
        dc.l    txt_m_paint
        dc.w    MENU_MORE
        dc.l    txt_m_edit
        dc.w    M_COPY
        dc.l    txt_m_copy
        dc.w    MENU_MORE
        dc.l    txt_m_take
        dc.w    M_WHOLE
        dc.l    txt_m_whole
        dc.w    M_WINDOW
        dc.l    txt_m_window
        dc.w    M_PART
        dc.l    txt_m_part
        dc.w    0
        dc.l    0
        dc.w    M_POINTER
        dc.l    txt_m_pointer
        dc.w    -1
menu_does:
        dc.w    M_SAVE
        dc.l    save
        dc.w    M_SAVEAS
        dc.l    save_as
        dc.w    M_PAINT
        dc.l    in_paint
        dc.w    M_COPY
        dc.l    copied
        dc.w    M_WHOLE
        dc.l    take_whole
        dc.w    M_WINDOW
        dc.l    take_window
        dc.w    M_PART
        dc.l    take_part
        dc.w    M_POINTER
        dc.l    pointer
        dc.w    0
whats:          dc.l    txt_none,txt_whole,txt_window,txt_part
delays:         dc.w    0,3*FRAMES,5*FRAMES,10*FRAMES
image_head:     dc.l    "N68I"                  ; a byte a pixel, NovaOS's colours
                dc.w    1,IMGF_INDEXED,0,0,1,0,0,0
                dc.l    32,0,0
CUBE            equ     76                      ; the colour cube: + 30 × red + 5 × green + blue
bayer:          dc.b    0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5
K               equ     CUBE                    ; (its black, and white)
O               equ     255
cross:                                          ; a cross, light in dark
                dc.b    0,0,0,0,0,0,K,K,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,K,K,0,0,0,0,0,0
                dc.b    K,K,K,K,K,K,0,0,0,K,K,K,K,K,K
                dc.b    K,O,O,O,O,K,0,0,0,K,O,O,O,O,K
                dc.b    K,K,K,K,K,K,0,0,0,K,K,K,K,K,K
                dc.b    0,0,0,0,0,0,K,K,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,O,K,0,0,0,0,0,0
                dc.b    0,0,0,0,0,0,K,K,K,0,0,0,0,0,0
kinds:          dc.b    ".png",0,".n68i",0,0
title:
txt_title:      dc.b    "Snapshot",0
txt_none:       dc.b    "Nothing taken yet",0
txt_none2:      dc.b    "The screen, a window, or a part of it",0
txt_whole:      dc.b    "The whole screen, ",0
txt_window:     dc.b    "A window, ",0
txt_part:       dc.b    "A part, ",0
txt_by:         dc.b    " × ",0
txt_comma:      dc.b    ", ",0
txt_unsaved:    dc.b    "Not saved yet",0
txt_hello:      dc.b    "This window is away while the picture is taken",0
txt_never:      dc.b    "Nothing was taken",0
txt_nothing:    dc.b    "There is no picture yet: take one first",0
txt_nomemory:   dc.b    "There is not memory enough for it",0
txt_saved:      dc.b    "Saved: ",0
txt_already:    dc.b    "Saved already: ",0
txt_notsaved:   dc.b    "It could not be saved: is the drive full, or locked?",0
txt_copied:     dc.b    "Copied: paste it in Paint, Folio, Write or Show",0
txt_notcopied:  dc.b    "It could not be copied: is the drive full, or locked?",0
txt_hint_part:  dc.b    "Drag over the part you want.  Space: a window instead.  Esc: never mind",0
txt_hint_window:
                dc.b    "Click the window you want.  Space: a part instead.  Esc: never mind",0
txt_ask:        dc.b    "This picture is not saved. Save it in Pictures?",0
txt_ask_buttons:
                dc.b    "Save|Don't Save|Cancel",0
txt_pictures:   dc.b    "/Pictures",0
txt_name:       dc.b    "/Pictures/Snapshot ",0
txt_from:       dc.b    "/Pictures/Snapshot.png",0
txt_png:        dc.b    ".png",0
txt_scrap:      dc.b    "/system/scrap.n68i",0
txt_t_save:     dc.b    "Save the picture as",0
txt_m_file:     dc.b    "File",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As...",9,"Shift+Cmd+S",0
txt_m_paint:    dc.b    "Open in Paint",9,"Cmd+E",0
txt_m_edit:     dc.b    "Edit",0
txt_m_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_m_take:     dc.b    "Take",0
txt_m_whole:    dc.b    "Whole Screen",9,"Cmd+1",0
txt_m_window:   dc.b    "A Window",9,"Cmd+2",0
txt_m_part:     dc.b    "A Part",9,"Cmd+3",0
txt_m_pointer:  dc.b    "With the Pointer",0
        even

        bss
        even
values:                                         ; a long for each id, as its form has them:
                ds.l    3                       ; 1–3 the buttons that take
delay:          ds.l    1                       ; 4 how long it waits: 0–3 (delays)
with_pointer:   ds.l    1                       ; 5 the pointer in it
                ds.l    4                       ; 6–9 what is done with it
info:           ds.l    1                       ; what NovaOS tells (NI_…)
said:           ds.l    1                       ; what was done last, or 0
pic:            ds.l    1                       ; the picture (a block), 0 none
pic_w:          ds.l    1
pic_h:          ds.l    1
thumb_w:        ds.l    1
thumb_h:        ds.l    1
from_row:       ds.l    1
rows_of:        ds.l    1
screen_w:       ds.l    1                       ; the screen's size
screen_h:       ds.l    1
rooms:          ds.l    1                       ; the block the three are in:
dark:           ds.l    1                       ; the darker screen
pages:          ds.l    2                       ; and two drawn on
was_shown:      ds.l    1                       ; NovaOS's screen
theme:          ds.l    1
lit:            ds.l    1                       ; the window under the pointer (NP_…), or 0
mouse:          ds.w    2                       ; where the pointer is: across, down
anchor:         ds.w    2                       ; where the button was pressed
chosen_x:       ds.l    1                       ; the part
chosen_y:       ds.l    1
chosen_w:       ds.l    1
chosen_h:       ds.l    1
mode:           ds.w    1                       ; what is to be taken: WHOLE, WINDOW or PART
waiting:        ds.w    1                       ; frames until it is, 0 nothing
page:           ds.w    1
dragging:       ds.w    1
changed:        ds.w    1                       ; what is chosen is to be drawn again
pic_what:       ds.w    1                       ; what the picture is of
pic_see:        ds.w    1                       ; its 0 is see-through
pic_exact:      ds.w    1                       ; it has colours in it that change down the screen
pic_slots_n:    ds.w    1
slots_n:        ds.w    1                       ; how many do
taken_top:      ds.l    1                       ; the picture's first line on the screen
unsaved:        ds.w    1                       ; it is neither saved nor copied
digits:         ds.b    12
digits_end:     ds.b    2
line:           ds.b    256
told:           ds.b    PATH+32
new_path:       ds.b    PATH
pic_path:       ds.b    FS_PATH+FS_NAME+4       ; its file, or ""
keep_block:     ds.b    APP_KEEPSIZE
darker:         ds.b    256
        even
colours:        ds.l    256                     ; the screen's colours when it was kept
pic_pal:        ds.l    256                     ; the picture's
mixing:         ds.l    256                     ; … with the window's own for what is see-through
near_pal:       ds.l    256                     ; the palette the nearest are looked for in
slot_now:       ds.l    SLOTS
slot_rows:      ds.l    SLOTS*MOST_LINES        ; those that change, on each line of the screen
pic_rows:       ds.l    SLOTS*MOST_LINES        ; … and on each of the picture's
slot_of:        ds.b    256                     ; a colour's slot, or NO_SLOT
pic_slots:      ds.b    256
slot_ids:       ds.b    SLOTS                   ; a slot's colour
line_dither:    ds.b    SLOTS*4                 ; what those that change are on a line, dithered
        even
thumb_cols:     ds.l    THUMB_W
nears:          ds.w    32768                   ; a colour's nearest: $100 + it, 0 not looked for yet
thumb:          ds.b    THUMB_W*THUMB_H
