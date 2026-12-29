; Solid: objects in three dimensions, an app (see the manual's Apps). It opens a mesh, Nova's own
; (.n68m) or one the Atari ST's CAD-3D 2.0 saved (.3D2), and turns it.
;
; Dragged, the object goes with the pointer, round and over; with Shift it is
; moved in the window. The wheel (or + and −) comes closer, a double-click (or 0) shows all of it
; again. The arrows turn it five degrees, Space lets it turn by itself. Camera chooses a side to
; see it from (1–7), which it turns to, and whether what is further away is smaller (Perspective).
;
; It is shown in one of four ways, as CAD-3D did: solid, solid with its edges, its edges with those
; behind it hidden, or all of them (those at its back dim). What is drawn, and how, is mesh.s's.
;
; Its window keeps the file and how it was seen; a file opened with it has a window of its own.
; Without a file it shows a stone cut like Nova's sign.
;
; Build:  rmac -p -m68040 -i../../../sdk -i.. -o solid.app solid.s

        include "nova68.i"

W               equ     480                     ; its contents' size at first
H               equ     300
BAND_H          equ     30                      ; the buttons above the view …
STATUS_H        equ     16                      ; … and the line under it
PATH            equ     192
FILE_MAX        equ     $800000
LOOK_X          equ     8                       ; Solid, Edges, Lines, Wire
LOOK_Y          equ     5
LOOK_W          equ     50
LOOK_H          equ     20
LOOKS           equ     4
TURN_X          equ     (LOOK_X+(LOOKS*LOOK_W)+10)
TURN_W          equ     50
ZOOM_MIN        equ     32
ZOOM_MAX        equ     4096
TURN_STEP       equ     8                       ; tenths of a degree a frame, by itself

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TITLE         equ     3
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12

KEEP_VIEW       equ     200                     ; (what NovaOS keeps, after the path) yaw.w, pitch.w, zoom.l,
KEEP_SIZE       equ     22                      ;   the way moved.l.l, look.w, flat.w, turning.w

M_OPEN          equ     1                       ; its menus
M_VIEW          equ     2                       ; … to M_VIEW+6: from the front …
M_CLOSER        equ     9
M_FARTHER       equ     10
M_WHOLE         equ     11
M_PERSP         equ     12
M_TURN          equ     13
M_LOOK          equ     14                      ; … to M_LOOK+3
S_OPEN          equ     1
KEY_1           equ     $1E
KEY_PLUS        equ     $57

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
        dc.l    mesh_exts                       ; the files it opens
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_DOCS|APPF_FILLS|APPK_GRAPHICS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_OPEN,d0
        beq     open
        cmp.l   #EV_CLOSE,d0
        beq     leave
        cmp.l   #EV_LEAVE,d0
        beq     leave
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a file, closed ─────────────────────────────────────────────

; Opened: the stone, or (D1 = 1, NovaOS started again) the file it had, seen as it was
open:   move.l  d1,d7
        bsr     first_view
        tst.l   d7
        beq.s   .new
        move.w  keep+KEEP_VIEW,ms_yaw
        move.w  keep+KEEP_VIEW+2,ms_pitch
        move.l  keep+KEEP_VIEW+4,ms_zoom
        move.l  keep+KEEP_VIEW+8,ms_panx
        move.l  keep+KEEP_VIEW+12,ms_pany
        move.w  keep+KEEP_VIEW+16,ms_look
        move.w  keep+KEEP_VIEW+18,ms_flat
        move.w  keep+KEEP_VIEW+20,turning
        cmp.l   #ZOOM_MIN,ms_zoom               ; (kept by nobody: as at first)
        bhs.s   .kept
        bsr     first_view
.kept:  tst.b   keep
        beq.s   .new
        lea     keep,a0
        bsr     load
        beq.s   .read
.new:   clr.b   keep
        lea     stone,a0
        move.l  #stone_end-stone,d0
        bsr     ms_open
        bsr     read_words
.read:  bsr     make_title
        bsr     ticks
        bra     none

; A file given to it: shown, as at first
file:   move.l  d1,a0
        bsr     load
        bne.s   .no
        bsr     first_view
        bsr     ticks
.no:    bsr     make_title
        bra     redraw

; Its window closes, or NovaOS makes way for a program: how it is seen kept
leave:  lea     keep+KEEP_VIEW,a0
        move.w  ms_yaw,(a0)+
        move.w  ms_pitch,(a0)+
        move.l  ms_zoom,(a0)+
        move.l  ms_panx,(a0)+
        move.l  ms_pany,(a0)+
        move.w  ms_look,(a0)+
        move.w  ms_flat,(a0)+
        move.w  turning,(a0)+
        bra     none

; From a corner, a little above, all of it
first_view:
        move.w  #3250,ms_yaw
        move.w  #250,ms_pitch
        clr.w   going
whole:  move.l  #256,ms_zoom
        clr.l   ms_panx
        clr.l   ms_pany
        rts

; The file A0 (a path from the drive's top) read → Z set; else what is there kept, msg says why
load:   movem.l d1-d5/a0-a3,-(sp)
        move.l  a0,a3
        moveq   #0,d4                           ; (its bytes' memory)
        moveq   #0,d1                           ; (to read)
        rom     ROM_OPEN
        move.l  d0,d5
        bmi     .unread
        move.l  d5,d1
        moveq   #0,d2
        moveq   #2,d3                           ; (from its end: how long)
        rom     ROM_SEEK
        move.l  d0,d3
        ble     .shut
        cmp.l   #FILE_MAX,d3
        bhi     .shut
        move.l  d3,-(sp)
        moveq   #0,d2
        moveq   #0,d3
        rom     ROM_SEEK
        move.l  (sp)+,d3
        move.l  d3,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,d4
        beq.s   .full
        move.l  d5,d1
        move.l  d4,a0
        move.l  d3,d2
        rom     ROM_READ
        cmp.l   d0,d3
        bne.s   .shut
        move.l  d5,d1
        rom     ROM_CLOSE
        move.l  d4,a0
        move.l  d3,d0
        bsr     ms_open
        move.l  d0,d3
        move.l  d4,a0
        rom     ROM_MEMFREE
        move.l  d3,d0
        bne.s   .say
        lea     keep,a1                         ; (another's path, or its own: the same)
        cmp.l   a1,a3
        beq.s   .path
        move.l  a3,a0
        moveq   #0,d1
        move.b  #PATH-2,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
.path:  bsr     read_words
        clr.l   msg
        moveq   #0,d0
        bra.s   .done
.full:  move.l  d5,d1
        rom     ROM_CLOSE
        moveq   #MSE_MEMORY,d0
        bra.s   .say
.shut:  move.l  d5,d1
        rom     ROM_CLOSE
        tst.l   d4
        beq.s   .unread
        move.l  d4,a0
        rom     ROM_MEMFREE
.unread:
        moveq   #0,d0
.say:   lea     errors,a0
        move.l  (a0,d0.l*4),msg
        bsr     beep
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d5/a0-a3
        rts

; What the status line says of it: its points, faces and objects
read_words:
        movem.l d0/a0-a1,-(sp)
        lea     words,a1
        move.l  ms_nv,d0
        lea     txt_points,a0
        bsr.s   .part
        move.l  ms_nf,d0
        lea     txt_faces,a0
        bsr.s   .part
        move.l  ms_nobj,d0
        cmp.l   #1,d0
        bne.s   .many
        lea     ms_objs,a0                      ; (one: its name)
        bsr     append
        bra.s   .said
.many:  lea     txt_objects,a0
        bsr.s   .part
.said:  clr.b   (a1)
        movem.l (sp)+,d0/a0-a1
        rts
.part:  bsr     put_num
        bra     append

; ── Drawn ────────────────────────────────────────────────────────────────────

; Drawn, D1 × D2: the view, the band above it and the line under it. Between two frames of a turn
; (moved) only the ground where the object was is put back, else everywhere
draw:   movem.l d1-d7/a0-a4,-(sp)
        ext.l   d1
        ext.l   d2
        move.l  d1,win_w
        move.l  d2,win_h
        tst.w   moved
        bne.s   .part
        move.w  #1,ms_whole
.part:  clr.w   moved
        moveq   #0,d1                           ; the window's pixels
        rom     ROM_GFXCANVASGET
        move.l  d0,a4
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,d6
        move.l  win_w,d1
        move.l  win_h,d2
        sub.l   #BAND_H+STATUS_H,d2
        cmp.l   #16,d2
        blt.s   .bands
        cmp.l   #16,d1
        blt.s   .bands
        bsr     ms_size
        tst.l   d0
        beq.s   .view
        move.l  #txt_nomemory,msg
        moveq   #0,d1
        moveq   #BAND_H,d2
        move.l  win_w,d3
        move.l  win_h,d4
        moveq   #C_TEXT,d5
        rom     ROM_GFXFILL
        bra.s   .bands
.view:  move.l  d6,d1
        move.l  d6,d0
        mulu.l  #BAND_H,d0
        lea     (a4,d0.l),a0
        bsr     ms_draw
.bands: bsr     draw_band
        bsr     draw_status
        movem.l (sp)+,d1-d7/a0-a4
        bra     none

draw_band:
        moveq   #0,d1
        moveq   #0,d2
        move.l  win_w,d3
        moveq   #BAND_H-1,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #BAND_H-1,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     txt_looks,a0
        moveq   #LOOK_X,d1
        moveq   #LOOK_Y,d2
        moveq   #LOOK_W,d3
        moveq   #LOOK_H,d4
        moveq   #0,d5
        move.w  ms_look,d5
        rom     ROM_GUISEGMENTS
        lea     txt_turn,a0
        move.l  #TURN_X,d1
        moveq   #TURN_W,d3
        moveq   #0,d5
        tst.w   turning
        beq.s   .still
        moveq   #1,d5
.still: rom     ROM_GUIBUTTON
        rts

draw_status:
        moveq   #0,d1
        move.l  win_h,d2
        sub.l   #STATUS_H,d2
        move.l  win_w,d3
        moveq   #STATUS_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     line,a1                         ; at the right how it is seen: 325° 25° 100%
        moveq   #0,d0
        move.w  ms_yaw,d0
        divu.w  #10,d0
        ext.l   d0
        bsr     put_num
        lea     txt_degrees,a0
        bsr     append
        move.w  ms_pitch,d0
        ext.l   d0
        divs.w  #10,d0
        ext.l   d0
        bpl.s   .above
        move.b  #'-',(a1)+
        neg.l   d0
.above: bsr     put_num
        lea     txt_degrees,a0
        bsr     append
        move.l  ms_zoom,d0
        mulu.l  #100,d0
        lsr.l   #8,d0
        bsr     put_num
        lea     txt_percent,a0
        bsr     append
        clr.b   (a1)
        lea     line,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  win_w,d1
        sub.l   d0,d1
        subq.l  #8,d1
        move.l  d1,d7
        move.l  win_h,d2
        sub.l   #STATUS_H-4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     words,a0                        ; at the left what it is, or what went wrong
        moveq   #0,d1
        move.l  msg,d0
        beq.s   .words
        move.l  d0,a0
.words: rom     ROM_GFXTEXTW                    ; (if there is room for both)
        add.l   #20,d0
        cmp.l   d7,d0
        bgt.s   .narrow
        moveq   #8,d1
        rom     ROM_GFXTEXT
.narrow:
        rts

; ── Turned ───────────────────────────────────────────────────────────────────

; Every frame: turning by itself, or on its way to a side chosen, a quarter of the way at a time
tick:   tst.w   going
        beq.s   .by_itself
        move.w  goal_yaw,d0                     ; (the shorter way round)
        sub.w   ms_yaw,d0
        cmp.w   #1800,d0
        ble.s   .right
        sub.w   #3600,d0
.right: cmp.w   #-1800,d0
        bge.s   .left
        add.w   #3600,d0
.left:  move.w  goal_pitch,d1
        sub.w   ms_pitch,d1
        move.w  d0,d2
        or.w    d1,d2
        bne.s   .on
        clr.w   going
        bra.s   .by_itself
.on:    bsr.s   .quarter
        exg     d0,d1
        bsr.s   .quarter
        exg     d0,d1
        add.w   d1,ms_pitch
        bsr     turn_by
        bra.s   .drawn
.by_itself:
        tst.w   turning
        beq     none
        moveq   #TURN_STEP,d0
        bsr     turn_by
.drawn: move.w  #1,moved
        bra     redraw
.quarter:                                       ; D0: a quarter of it, never nothing
        tst.w   d0
        beq.s   .there
        bmi.s   .back
        addq.w  #3,d0
        asr.w   #2,d0
        rts
.back:  asr.w   #2,d0
.there: rts

; Turned round by D0 tenths of a degree
turn_by:
        add.w   ms_yaw,d0
        bpl.s   .more
        add.w   #3600,d0
.more:  cmp.w   #3600,d0
        blo.s   .less
        sub.w   #3600,d0
.less:  move.w  d0,ms_yaw
        rts

; Seen from D0 more tenths of a degree above
tilt_by:
        add.w   ms_pitch,d0
        cmp.w   #900,d0
        ble.s   .top
        move.w  #900,d0
.top:   cmp.w   #-900,d0
        bge.s   .bottom
        move.w  #-900,d0
.bottom:
        move.w  d0,ms_pitch
        rts

; Side D0 (0 the front …) chosen: on its way there
go_to:  lea     sides,a0
        move.l  (a0,d0.w*4),goal_yaw            ; (and goal_pitch)
        move.w  #1,going
        clr.w   turning
        bra     ticks

; Closer: the zoom times D0 / 256
zoom_by:
        mulu.l  ms_zoom,d0
        lsr.l   #8,d0
        cmp.l   #ZOOM_MIN,d0
        bhs.s   .least
        moveq   #ZOOM_MIN,d0
.least: cmp.l   #ZOOM_MAX,d0
        bls.s   .most
        move.l  #ZOOM_MAX,d0
.most:  move.l  d0,ms_zoom
        rts

; ── The mouse and the keys ───────────────────────────────────────────────────

press:  clr.w   dragging
        clr.l   msg
        cmp.l   #BAND_H,d2
        bge.s   .view
        sub.l   #LOOK_Y,d2                      ; in the band: a way to show it, or Turn
        cmp.l   #LOOK_H,d2
        bhs     none
        sub.l   #LOOK_X,d1
        bmi     none
        cmp.l   #LOOKS*LOOK_W,d1
        bhs.s   .turn
        divu.w  #LOOK_W,d1
        move.w  d1,ms_look
        bsr     ticks
        bra     redraw
.turn:  sub.l   #TURN_X-LOOK_X,d1
        cmp.l   #TURN_W,d1
        bhs     none
        bra     turn_on_off
.view:  move.l  win_h,d0
        sub.l   #STATUS_H,d0
        cmp.l   d0,d2
        bge     none
        btst    #4,d3                           ; twice: all of it again
        beq.s   .hold
        bsr     whole
        bra     redraw
.hold:  move.w  #1,dragging                     ; held: turned, or with Shift moved
        and.l   #MOD_SHIFT,d3
        beq.s   .from
        move.w  #2,dragging
.from:  move.l  d1,drag_x
        move.l  d2,drag_y
        clr.w   going
        bra     redraw

drag:   tst.w   dragging
        beq     none
        move.l  d1,d4
        sub.l   drag_x,d4
        move.l  d2,d5
        sub.l   drag_y,d5
        move.l  d4,d0
        or.l    d5,d0
        beq     none
        move.l  d1,drag_x
        move.l  d2,drag_y
        move.w  #1,moved
        cmp.w   #2,dragging
        beq.s   .move
        move.w  d4,d0                           ; half a degree a pixel
        muls.w  #5,d0
        bsr     turn_by
        move.w  d5,d0
        muls.w  #5,d0
        bsr     tilt_by
        bra     redraw
.move:  add.l   d4,ms_panx
        add.l   d5,ms_pany
        bra     redraw

wheel:  moveq   #0,d0
        move.w  #290,d0
        tst.l   d1
        bmi.s   .closer
        move.w  #226,d0
.closer:
        bsr     zoom_by
        move.w  #1,moved
        bra     redraw

key:    btst    #3,d3
        bne.s   .command
        tst.l   d1
        beq.s   .code
        cmp.l   #' ',d1
        beq     turn_on_off
        cmp.l   #'+',d1
        beq     .plus
        cmp.l   #'=',d1
        beq     .plus
        cmp.l   #'-',d1
        beq     .minus
        cmp.l   #'0',d1
        beq     .all
        cmp.l   #'p',d1
        beq     persp
        cmp.l   #'P',d1
        beq     persp
        move.l  d1,d0
        sub.l   #'1',d0
        cmp.l   #7,d0
        bhs     none
        bsr     go_to
        bra     redraw
.command:
        cmp.l   #'o',d1
        beq     ask_open
        cmp.l   #KEY_O,d2
        beq     ask_open
        bra     none
.code:  moveq   #50,d0
        cmp.w   #KEY_RIGHT,d2
        beq.s   .round
        cmp.w   #KEY_DOWN,d2
        beq.s   .over
        moveq   #-50,d0
        cmp.w   #KEY_LEFT,d2
        beq.s   .round
        cmp.w   #KEY_UP,d2
        beq.s   .over
        bra     none
.round: clr.w   going
        bsr     turn_by
        bra.s   .moved
.over:  clr.w   going
        bsr     tilt_by
.moved: move.w  #1,moved
        bra     redraw
.plus:  move.l  #290,d0
        bsr     zoom_by
        bra     redraw
.minus: move.l  #226,d0
        bsr     zoom_by
        bra     redraw
.all:   bsr     whole
        bra     redraw

; ── Its menus ────────────────────────────────────────────────────────────────

menu_chosen:
        clr.l   msg
        cmp.w   #M_OPEN,d1
        beq     ask_open
        cmp.w   #M_TURN,d1
        beq     turn_on_off
        cmp.w   #M_PERSP,d1
        beq     persp
        move.l  #290,d0
        cmp.w   #M_CLOSER,d1
        beq.s   .zoom
        move.l  #226,d0
        cmp.w   #M_FARTHER,d1
        beq.s   .zoom
        cmp.w   #M_WHOLE,d1
        bne.s   .look
        bsr     whole
        bra     redraw
.zoom:  bsr     zoom_by
        bra     redraw
.look:  move.w  d1,d0
        sub.w   #M_LOOK,d0
        cmp.w   #LOOKS,d0
        bhs.s   .side
        move.w  d0,ms_look
        bsr     ticks
        bra     redraw
.side:  move.w  d1,d0
        sub.w   #M_VIEW,d0
        cmp.w   #7,d0
        bhs     none
        bsr     go_to
        bra     redraw

turn_on_off:
        clr.w   going
        not.w   turning
        bsr     ticks
        bra     redraw
persp:  not.w   ms_flat
        bsr     ticks
        bra     redraw

ask_open:
        moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     keep,a0
        tst.b   (a0)
        bne.s   .from
        lea     txt_models,a0
.from:  lea     mesh_exts_dot,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

; The file sheet's file chosen (A0)
fs_chosen:
        bsr     load
        bne.s   .no
        bsr     first_view
        bsr     ticks
        bsr     make_title
.no:    bra     redraw

; The menus' ticks: how it is shown, perspective, turning
ticks:  movem.l d0-d1/a0,-(sp)
        lea     menu_looks,a0
        moveq   #0,d0
.look:  move.w  d0,d1
        add.w   #M_LOOK,d1
        cmp.w   ms_look,d0
        bne.s   .not
        or.w    #MENU_CHECKED,d1
.not:   move.w  d1,(a0)
        addq.l  #6,a0
        addq.w  #1,d0
        cmp.w   #LOOKS,d0
        bne.s   .look
        move.w  #M_PERSP|MENU_CHECKED,menu_persp
        tst.w   ms_flat
        beq.s   .persp
        move.w  #M_PERSP,menu_persp
.persp: move.w  #M_TURN,menu_turn
        tst.w   turning
        beq.s   .still
        move.w  #M_TURN|MENU_CHECKED,menu_turn
.still: movem.l (sp)+,d0-d1/a0
        rts

; ── Small things ─────────────────────────────────────────────────────────────

; Its window's title: its file's name
make_title:
        movem.l d0/a0-a2,-(sp)
        lea     keep,a0
        move.l  a0,a2
.last:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.found: move.l  a2,a0
        tst.b   (a0)
        bne.s   .name
        lea     txt_title,a0
.name:  lea     title,a1
        moveq   #62,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        movem.l (sp)+,d0/a0-a2
        rts

; The text A0 after A1, which is left at its end
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; The number D0 at A1
put_num:
        movem.l d0-d2,-(sp)
        moveq   #0,d2
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(sp)
        addq.w  #1,d2
        tst.l   d0
        bne.s   .digit
.put:   move.b  (sp)+,(a1)+
        subq.w  #1,d2
        bne.s   .put
        movem.l (sp)+,d0-d2
        rts

beep:   movem.l d0/a0,-(sp)
        lea     AUD+(31*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  #64<<16,AUD_PITCH(a0)
        move.l  #30<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #180<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        clr.l   AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

        include "../files.s"
        include "../mesh.s"

        data
        even

menu:   dc.l    txt_menu
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    MENU_MORE
        dc.l    txt_camera
        dc.w    M_VIEW
        dc.l    txt_m_front
        dc.w    M_VIEW+1
        dc.l    txt_m_back
        dc.w    M_VIEW+2
        dc.l    txt_m_left
        dc.w    M_VIEW+3
        dc.l    txt_m_right
        dc.w    M_VIEW+4
        dc.l    txt_m_top
        dc.w    M_VIEW+5
        dc.l    txt_m_bottom
        dc.w    M_VIEW+6
        dc.l    txt_m_corner
        dc.w    0
        dc.l    0
        dc.w    M_CLOSER
        dc.l    txt_m_closer
        dc.w    M_FARTHER
        dc.l    txt_m_farther
        dc.w    M_WHOLE
        dc.l    txt_m_whole
        dc.w    0
        dc.l    0
menu_persp:
        dc.w    M_PERSP
        dc.l    txt_m_persp
menu_turn:
        dc.w    M_TURN
        dc.l    txt_m_turn
        dc.w    MENU_MORE
        dc.l    txt_show
menu_looks:
        dc.w    M_LOOK
        dc.l    txt_m_solid
        dc.w    M_LOOK+1
        dc.l    txt_m_edges
        dc.w    M_LOOK+2
        dc.l    txt_m_hidden
        dc.w    M_LOOK+3
        dc.l    txt_m_wire
        dc.w    -1

sides:  dc.w    0,0,1800,0,900,0,2700,0         ; front, back, left, right (yaw, pitch)
        dc.w    0,900,0,-900,3250,250           ; top, bottom, a corner
errors: dc.l    txt_notread,txt_notmesh,txt_damaged,txt_toolarge,txt_nomemory

mesh_exts:      dc.b    "n68m",0,"3d2",0,0
mesh_exts_dot:  dc.b    ".n68m",0,".3d2",0,0
txt_title:      dc.b    "Solid",0
txt_menu:       dc.b    "Solid",0
txt_camera:     dc.b    "Camera",0
txt_show:       dc.b    "Show",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_front:    dc.b    "From the Front",9,"1",0
txt_m_back:     dc.b    "From Behind",9,"2",0
txt_m_left:     dc.b    "From the Left",9,"3",0
txt_m_right:    dc.b    "From the Right",9,"4",0
txt_m_top:      dc.b    "From Above",9,"5",0
txt_m_bottom:   dc.b    "From Below",9,"6",0
txt_m_corner:   dc.b    "From a Corner",9,"7",0
txt_m_closer:   dc.b    "Closer",9,"+",0
txt_m_farther:  dc.b    "Farther Away",9,"-",0
txt_m_whole:    dc.b    "All of It",9,"0",0
txt_m_persp:    dc.b    "Perspective",9,"P",0
txt_m_turn:     dc.b    "Turn by Itself",9,"Space",0
txt_m_solid:    dc.b    "Solid",0
txt_m_edges:    dc.b    "Solid with Edges",0
txt_m_hidden:   dc.b    "Edges, Those Behind Hidden",0
txt_m_wire:     dc.b    "Wireframe",0
txt_looks:      dc.b    "Solid",0,"Edges",0,"Lines",0,"Wire",0,0
txt_turn:       dc.b    "Turn",0
txt_t_open:     dc.b    "Open an Object",0
txt_models:     dc.b    "/examples/models/",0
txt_points:     dc.b    " points, ",0
txt_faces:      dc.b    " faces, ",0
txt_objects:    dc.b    " objects",0
txt_degrees:    dc.b    "°  ",0
txt_percent:    dc.b    "%",0
txt_notread:    dc.b    "That file could not be read",0
txt_notmesh:    dc.b    "Not an object: neither a .n68m nor a .3D2",0
txt_damaged:    dc.b    "Damaged: it ends too soon, or its faces are wrong",0
txt_toolarge:   dc.b    "Too large: more than 65535 points",0
txt_nomemory:   dc.b    "Not enough memory",0
        even
icon_pic:       incbin  "solid_icon.bin"
        even
stone:          incbin  "solid_stone.n68m"
stone_end:
        even

        bss
        even
keep:           ds.b    APP_KEEPSIZE            ; its file's path, and how it is seen
win_w:          ds.l    1
win_h:          ds.l    1
drag_x:         ds.l    1
drag_y:         ds.l    1
msg:            ds.l    1
goal_yaw:       ds.w    1
goal_pitch:     ds.w    1
going:          ds.w    1                       ; on its way to them
turning:        ds.w    1                       ; by itself
moved:          ds.w    1                       ; only the object is drawn anew
dragging:       ds.w    1                       ; 1 turned, 2 moved
title:          ds.b    64
words:          ds.b    96
line:           ds.b    64
        even
