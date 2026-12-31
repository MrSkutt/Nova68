; Solid: objects in three dimensions, an app (see the manual's Apps). It shows a mesh, Nova's own
; (.n68m) or one the Atari ST's CAD-3D 2.0 saved (.3D2), turns it, and makes new ones.
;
; A file is shown by the camera alone. Dragged, the object goes with the pointer, round and over; with
; Shift it is moved in the window. The wheel (or + and −) comes closer, a double-click (or 0) shows all
; of it again. The arrows turn it five degrees, Space lets it turn by itself. Camera chooses a side to
; see it from (1–7), which it turns to, and whether what is further away is smaller (Perspective).
;
; It is shown in one of four ways, as CAD-3D did: solid, solid with its edges, its edges with those
; behind it hidden, or all of them (those at its back dim). What is drawn, and how, is mesh.s's.
;
; Four Views has it from above, from the front and from the right too, and there objects are chosen, moved,
; sized and turned with the mouse, on a grid, or by numbers typed (solid_edit.i). Add has ready shapes,
; letters, and two that begin with a line drawn: a profile spun round, and an outline with depth
; (solid_make.i). F and C take hold of faces and corners instead of whole objects (solid_part.i). The objects, Undo and files are solid_doc.i's.
;
; Lamps has three of them to place round it, Lens how far away the camera is (solid_light.i); Make a Picture
; draws what the camera sees with shadows, a floor and all its colours (solid_picture.i).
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
TURN_W          equ     44
ADD_X           equ     (TURN_X+TURN_W+6)
ADD_W           equ     52
PAL_X           equ     (ADD_X+ADD_W+8)         ; sixteen colours, in two rows
PAL_STEP        equ     11
FOUR_X          equ     (PAL_X+(8*PAL_STEP)+8)
FOUR_W          equ     50
PART_X          equ     (FOUR_X+FOUR_W+6)       ; Objects, Faces, Corners, if the window has room for them
PART_W          equ     49
ZOOM_MIN        equ     32
ZOOM_MAX        equ     4096
TURN_STEP       equ     8                       ; tenths of a degree a frame, by itself
P_FRONT         equ     0                       ; the views (a bit each in todo)
P_RIGHT         equ     1
P_ABOVE         equ     2
P_CAMERA        equ     3
PANES           equ     4
P_CAMERA_BIT    equ     8
P_ALL           equ     15
P_NONE_BIT      equ     0                       ; … and in its high byte: none of them, what is over them only
PANE_GAP        equ     2
ROOM            equ     2000                    ; an empty one: so far from its middle to its sides
ROOM_CAMERA     equ     1500
D_TURN          equ     1                       ; doing, while the button is held: the camera's turned …
D_PAN           equ     2                       ; … or moved; one of the others moved …
D_MOVE_VIEW     equ     3
D_BOX           equ     4                       ; … a box drawn round what is chosen …
D_MOVE          equ     5                       ; … and that moved, sized, turned
D_SIZE          equ     6
D_SPIN          equ     7
D_LAMP          equ     8                       ; … or in the lamps' panel: one moved, how strong it is, the light
D_STRENGTH      equ     9                       ;   without them
D_BASE          equ     10
D_RED           equ     11                      ; … or a colour made: its red, green, blue
FONT_NAME       equ     48
SH_LINE         equ     0                       ; a shape's outline: points, spun …
SH_ARC          equ     1                       ; … part of a circle, spun …
SH_DEEP         equ     2                       ; … points, given depth

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TITLE         equ     3
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12
C_PAPER         equ     C_WHITE
C_BLACK         equ     C_TEXT
C_LIGHT         equ     C_WHITE
C_GRID          equ     113                     ; (of its 6 × 6 × 5 colours)
C_AXIS          equ     149

KEEP_VIEW       equ     200                     ; (what NovaOS keeps, after the path) yaw.w, pitch.w, zoom.l,
KEEP_FOUR       equ     222                     ;   the way moved.l.l, look.w, flat.w, turning.w, four.w,
KEEP_LEFT       equ     224                     ;   1.b if what had no file was put by

M_OPEN          equ     1                       ; its menus
M_VIEW          equ     2                       ; … to M_VIEW+6: from the front …
M_CLOSER        equ     9
M_FARTHER       equ     10
M_WHOLE         equ     11
M_PERSP         equ     12
M_TURN          equ     13
M_LOOK          equ     14                      ; … to M_LOOK+3
M_FOUR          equ     18
M_NEW           equ     19                      ; from here on in the order of menu_does
M_SAVE          equ     20
M_SAVEAS        equ     21
M_UNDO          equ     22
M_REDO          equ     23
M_DOUBLE        equ     24
M_DELETE        equ     25
M_ALL           equ     26
M_QUARTER       equ     27
M_ROW           equ     28
M_ROUND         equ     29
M_TOGETHER      equ     30
M_NAME          equ     31
M_LETTERS       equ     32
M_SPIN          equ     33
M_DEPTH         equ     34
M_LAST          equ     34
M_MIRROR        equ     40                      ; … +2
M_SHAPE         equ     50                      ; … +8
SHAPES          equ     9
M_SIDES         equ     60                      ; … +7
M_GRID          equ     70                      ; … +5
M_LENS          equ     80                      ; … +2
M_LAMPS         equ     84
M_PICTURE       equ     85
M_PART          equ     90                      ; … +2: objects, faces, corners
M_PULL          equ     93
M_MIDDLE        equ     94
M_OWN           equ     95
M_BASIC         equ     96                      ; a program that shows them, in Basic …
M_ASM           equ     97                      ; … and in assembler
M_FONT          equ     100
M_PIC_FIRST     equ     200                     ; the picture's own
M_SIZE          equ     200                     ; … +3
M_BACK          equ     210                     ; … +6
M_FLOOR         equ     220                     ; … +3
M_SHINE         equ     230                     ; … +2
M_WHOLE_SCREEN  equ     240
M_PIC_LAST      equ     240
KEY_L           equ     $0F
KEY_1           equ     $1E
KEY_PLUS        equ     $57
KEY_TAB         equ     $2B
KEY_R           equ     $15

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
        dc.l    APPF_SIZE|APPF_DOCS|APPF_FILLS|APPF_RIGHT|APPK_GRAPHICS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: tst.w   pic_on                          ; a picture shown: it (solid_picture.i)
        beq.s   its_event
        jmp     pic_event
its_event:
        cmp.l   #EV_TICK,d0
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
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
none:   moveq   #0,d0
        rts
redraw: move.w  #P_ALL,todo                     ; every view
        moveq   #APP_REDRAW,d0
        rts
redraw_asking:                                  ; no view: the band, the line at the bottom and what it asks
        bset    #P_NONE_BIT,todo
        moveq   #APP_REDRAW,d0
        rts
redraw_camera:                                  ; the camera's alone
        or.w    #P_CAMERA_BIT,todo
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a file, closed ─────────────────────────────────────────────

; Opened: the stone, or (D1 = 1, NovaOS started again) what it had, seen as it was
open:   move.l  d1,d7
        jsr     light_first
        move.l  #100,grid
        move.w  #16,sides
        move.l  #1000,depth
        move.w  #P_CAMERA,active
        move.l  std_colours+(10*4),cur_rgb
        fmove.l #ROOM,fp0                       ; (never nothing: it is divided by)
        fmove.d fp0,w_seen
        fmove.d fp0,cam_r
        move.l  #256,f_zoom
        bsr     list_fonts
        bsr     first_view
        tst.l   d7
        beq.s   .new
        bsr.s   .seen_as
        bsr     load_kept
        beq.s   .again
.new:   clr.b   keep
        lea     stone,a0
        move.l  #stone_end-stone,d0
        bsr     ms_open
        lea     stone,a0
        move.l  #stone_end-stone,d0
        bsr     take_doc
        tst.l   doc
        beq.s   .full
        move.w  #1,untouched
        bra.s   .ready
.again: bsr.s   .seen_as                        ; (reading it showed all of it)
.ready: clr.b   keep+KEEP_LEFT
        bsr     make_title
        bsr     ticks
        bra     none
.full:  bsr     beep
        moveq   #APP_CLOSE,d0
        rts
.seen_as:
        cmp.l   #ZOOM_MIN,keep+KEEP_VIEW+4      ; (kept by nobody: as at first)
        blo.s   .not
        move.w  keep+KEEP_VIEW,ms_yaw
        move.w  keep+KEEP_VIEW+2,ms_pitch
        move.l  keep+KEEP_VIEW+4,ms_zoom
        move.l  keep+KEEP_VIEW+8,ms_panx
        move.l  keep+KEEP_VIEW+12,ms_pany
        move.w  keep+KEEP_VIEW+16,ms_look
        move.w  keep+KEEP_VIEW+18,ms_flat
        move.w  keep+KEEP_VIEW+20,turning
        move.w  keep+KEEP_FOUR,four
.not:   rts

; What was put by, or the file it had → Z set if it is here again
load_kept:
        lea     kept_path,a0
        tst.b   keep+KEEP_LEFT
        bne.s   .left
        lea     keep,a0
        tst.b   (a0)
        beq.s   .none
        bra     load
.left:  bsr     load
        bne.s   .out
        clr.b   keep                            ; (it has no file of its own yet)
        move.w  #1,modified
        cmp.w   d0,d0
.out:   rts
.none:  move.w  #0,ccr
        rts

; A file given to it: shown, as at first
file:   move.l  d1,a0
        bsr     load
        bne.s   .no
        bsr     first_view
        bsr     ticks
.no:    bsr     make_title
        bra     redraw

; Its window closes: changes are asked about
close:  bsr     stop_making
        tst.w   modified
        beq     leave_view
        lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Save, 2 Don't Save, 3 Cancel
        cmp.l   #2,d0
        beq     leave_view
        cmp.l   #1,d0
        bne.s   .stay
        bsr     has_file
        beq.s   .sheet
        lea     keep,a0
        bsr     save_doc
        beq     leave_view
        bra.s   .stay
.sheet: move.w  #1,after_save
        bsr     ask_save_as
.stay:  move.w  #P_ALL,todo
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: changes saved in the file, or put by if it has none; how it is seen kept
leave:  bsr     stop_making
        tst.w   modified
        beq.s   leave_view
        bsr     has_file
        beq.s   .left
        lea     keep,a0
        bsr     save_doc
        bra.s   leave_view
.left:  lea     kept_path,a0
        bsr     write_doc
        bne.s   leave_view
        move.b  #1,keep+KEEP_LEFT
leave_view:
        lea     keep+KEEP_VIEW,a0
        move.w  ms_yaw,(a0)+
        move.w  ms_pitch,(a0)+
        move.l  ms_zoom,(a0)+
        move.l  ms_panx,(a0)+
        move.l  ms_pany,(a0)+
        move.w  ms_look,(a0)+
        move.w  ms_flat,(a0)+
        move.w  turning,(a0)+
        move.w  four,(a0)+
        bra     none

; ── How it is seen ───────────────────────────────────────────────────────────

; From a corner, a little above, all of it
first_view:
        move.w  #3250,ms_yaw
        move.w  #250,ms_pitch
        clr.w   going
; All of it in every view
whole:  movem.l d0-d1/d6-d7/a0-a2,-(sp)
        tst.l   ms_mem
        beq.s   .empty
        bsr     ms_measure
        bsr.s   fit_views
        bra.s   .done
.empty: bsr     empty_room
.done:  movem.l (sp)+,d0-d1/d6-d7/a0-a2
        rts

; The views show what ms_mid and ms_radius say
fit_views:
        movem.l d0/a0-a2,-(sp)
        lea     ms_mid,a0
        lea     wc,a1
        lea     cam_mid,a2
        moveq   #2,d0
.mid:   move.l  (a0),(a1)+
        move.l  (a0)+,(a2)+
        dbf     d0,.mid
        fmove.d ms_radius,fp0
        fmove.d fp0,cam_r
        fmove.l #50,fp1                         ; (something very small: not as if it were large)
        fcmp.x  fp1,fp0
        fbge    .size
        fmove.x fp1,fp0
.size:  fmove.d fp0,w_seen
as_first:
        move.l  #256,f_zoom
        move.l  #256,ms_zoom
        clr.l   ms_panx
        clr.l   ms_pany
        move.w  #1,far_stale
        movem.l (sp)+,d0/a0-a2
        rts
; … a room with nothing in it
empty_room:
        movem.l d0/a0-a2,-(sp)
        clr.l   wc
        clr.l   wc+4
        clr.l   wc+8
        clr.l   cam_mid
        clr.l   cam_mid+4
        clr.l   cam_mid+8
        fmove.l #ROOM,fp0
        fmove.d fp0,w_seen
        fmove.l #ROOM_CAMERA,fp0
        fmove.d fp0,cam_r
        bra.s   as_first

; How far away anything is, from the middle of the flat views and from the camera's: that one comes no nearer
; by itself, but goes back if something would be outside
look_far:
        tst.w   far_stale
        beq.s   .done
        clr.w   far_stale
        movem.l d0-d1/a0,-(sp)
        movem.l cam_mid,d0-d1/a0
        movem.l d0-d1/a0,ms_mid
        bsr     ms_far
        fmove.d ms_radius,fp0
        fcmp.d  cam_r,fp0
        fble    .near
        fmove.d fp0,cam_r
.near:  movem.l wc,d0-d1/a0
        movem.l d0-d1/a0,ms_mid
        bsr     ms_far
        fmove.d ms_radius,fp0
        fmove.d fp0,flat_r
        movem.l (sp)+,d0-d1/a0
.done:  rts

; Is view D7 there? → Z clear if it is
pane_shown:
        tst.w   four
        bne.s   .four
        cmp.w   #P_CAMERA,d7
        beq.s   .yes
.no:    cmp.w   d0,d0
        rts
.four:  tst.w   big
        beq.s   .yes
        move.l  d7,-(sp)
        addq.w  #1,d7
        cmp.w   big,d7
        movem.l (sp)+,d7                        ; (the flags kept)
        bne.s   .no
.yes:   move.w  #0,ccr
        rts

; Where view D7 is in the window: pn_x, pn_y, pn_w, pn_h
pane_where:
        movem.l d0-d3,-(sp)
        moveq   #0,d0
        moveq   #BAND_H,d1
        move.l  win_w,d2
        move.l  win_h,d3
        sub.l   #BAND_H+STATUS_H,d3
        tst.w   four
        beq.s   .set
        tst.w   big
        bne.s   .set
        subq.l  #PANE_GAP,d2
        asr.l   #1,d2
        subq.l  #PANE_GAP,d3
        asr.l   #1,d3
        btst    #0,d7                           ; (right, and the camera: at the right)
        beq.s   .left
        add.l   d2,d0
        addq.l  #PANE_GAP,d0
.left:  btst    #1,d7                           ; (above, and the camera: at the top)
        bne.s   .set
        add.l   d3,d1
        addq.l  #PANE_GAP,d1
.set:   movem.l d0-d3,pn_x
        movem.l (sp)+,d0-d3
        rts

; The view at D1, D2 → D7 which, D1, D2 in it, pn_… where it is; −1 none
pane_at:
        move.l  d3,-(sp)
        moveq   #PANES-1,d7
.each:  bsr     pane_shown
        beq.s   .next
        bsr.s   pane_where
        move.l  d1,d3
        sub.l   pn_x,d3
        bmi.s   .next
        cmp.l   pn_w,d3
        bge.s   .next
        move.l  d2,d3
        sub.l   pn_y,d3
        bmi.s   .next
        cmp.l   pn_h,d3
        bge.s   .next
        sub.l   pn_x,d1
        sub.l   pn_y,d2
        bra.s   .done
.next:  dbf     d7,.each
        moveq   #-1,d7
.done:  move.l  (sp)+,d3
        tst.l   d7
        rts

; View D7's axes: across, up and away
pane_axes:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d0
        move.w  d7,d0
        mulu.w  #12,d0
        lea     axes,a0
        movem.l (a0,d0.l),d0-d2
        movem.l d0-d2,ax_u
        movem.l (sp)+,d0-d2/a0
        rts

; mesh.s's numbers as view D7 has them, until pane_unset; f_scale: a flat one's pixels a hundredth
pane_set:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     look_far
        bsr     pane_where
        move.l  ms_yaw,sv_ways
        move.l  ms_zoom,sv_zoom
        move.l  ms_panx,sv_panx
        move.l  ms_pany,sv_pany
        move.w  ms_flat,sv_flat
        cmp.w   #P_CAMERA,d7
        beq.s   .camera
        bsr.s   pane_axes
        moveq   #0,d0
        move.w  d7,d0
        lea     pane_ways,a0
        move.l  (a0,d0.l*4),ms_yaw              ; (and ms_pitch)
        move.l  f_zoom,ms_zoom
        clr.l   ms_panx
        clr.l   ms_pany
        move.w  #-1,ms_flat
        lea     wc,a0
        fmove.d w_seen,fp0
        fmove.d fp0,ms_seen
        fmove.d flat_r,fp0
        fmove.d fp0,ms_radius
        move.l  a0,-(sp)
        lea     light_std,a0
        jsr     light_set
        move.l  (sp)+,a0
        bra.s   .mid
.camera:
        lea     light_there,a0
        jsr     light_set
        lea     cam_mid,a0
        fmove.d cam_r,fp0
        fmove.d fp0,ms_seen
        fmove.d fp0,ms_radius
.mid:   lea     ms_mid,a1
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        cmp.w   #P_CAMERA,d7
        beq.s   .done
        movem.l d0-d7/a0-a6,-(sp)
        bsr     ms_turn
        movem.l (sp)+,d0-d7/a0-a6
        fmove.d ms_scale,fp0
        fdiv.l  #16,fp0
        fmove.d fp0,f_scale
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts
pane_unset:
        move.l  sv_ways,ms_yaw
        move.l  sv_zoom,ms_zoom
        move.l  sv_panx,ms_panx
        move.l  sv_pany,ms_pany
        move.w  sv_flat,ms_flat
        rts

; D0, a place along ax_u or ax_v, in the view's pixels; and back (FP0 is lost)
u_px:   move.l  a0,-(sp)
        fmove.l d0,fp0
        lea     wc,a0
        move.l  ax_u,d0
        fsub.l  (a0,d0.l*4),fp0
        fmul.d  f_scale,fp0
        fmove.l fp0,d0
        move.l  pn_w,a0
        exg     d1,a0
        asr.l   #1,d1
        add.l   d1,d0
        exg     d1,a0
        move.l  (sp)+,a0
        rts
v_px:   move.l  a0,-(sp)
        fmove.l d0,fp0
        lea     wc,a0
        move.l  ax_v,d0
        fsub.l  (a0,d0.l*4),fp0
        fmul.d  f_scale,fp0
        fmove.l fp0,d0
        neg.l   d0
        move.l  pn_h,a0
        exg     d1,a0
        asr.l   #1,d1
        add.l   d1,d0
        exg     d1,a0
        move.l  (sp)+,a0
        rts
px_u:   movem.l d1/a0,-(sp)
        move.l  pn_w,d1
        asr.l   #1,d1
        sub.l   d1,d0
        fmove.l d0,fp0
        fdiv.d  f_scale,fp0
        lea     wc,a0
        move.l  ax_u,d1
        fadd.l  (a0,d1.l*4),fp0
        fmove.l fp0,d0
        movem.l (sp)+,d1/a0
        rts
px_v:   movem.l d1/a0,-(sp)
        move.l  pn_h,d1
        asr.l   #1,d1
        sub.l   d1,d0
        neg.l   d0
        fmove.l d0,fp0
        fdiv.d  f_scale,fp0
        lea     wc,a0
        move.l  ax_v,d1
        fadd.l  (a0,d1.l*4),fp0
        fmove.l fp0,d0
        movem.l (sp)+,d1/a0
        rts

; ── Drawn ────────────────────────────────────────────────────────────────────

; Drawn, D1 × D2: the views that have changed (todo), the band above them and the line under them. The
; camera's alone, drawn last too: only the ground where the object was is put back
draw:   movem.l d1-d7/a0-a4,-(sp)
        ext.l   d1
        ext.l   d2
        cmp.l   win_w,d1
        bne.s   .other
        cmp.l   win_h,d2
        beq.s   .size
.other: clr.w   todo
.size:  move.l  d1,win_w
        move.l  d2,win_h
        tst.w   todo                            ; (nobody said what: all of it)
        bne.s   .some
        move.w  #P_ALL,todo
.some:  bclr    #P_NONE_BIT,todo
        moveq   #0,d1                           ; the window's pixels
        rom     ROM_GFXCANVASGET
        move.l  d0,can_at
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,can_line
        moveq   #P_CAMERA,d7
        bsr     pane_where
        move.l  pn_w,d1
        move.l  pn_h,d2
        cmp.l   #16,d2
        blt     .bands
        cmp.l   #16,d1
        blt     .bands
        bsr     ms_size
        tst.l   d0
        beq.s   .views
        move.l  #txt_nomemory,msg
        moveq   #0,d1
        moveq   #BAND_H,d2
        move.l  win_w,d3
        move.l  win_h,d4
        moveq   #C_TEXT,d5
        rom     ROM_GFXFILL
        bra.s   .bands
.views: cmp.w   #P_ALL,todo
        bne.s   .each
        clr.w   drawn_last                      ; (all of each)
        tst.w   four
        beq.s   .each
        tst.w   big
        bne.s   .each
        moveq   #0,d1                           ; between them
        moveq   #BAND_H,d2
        move.l  win_w,d3
        move.l  win_h,d4
        sub.l   #BAND_H+STATUS_H,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
.each:  moveq   #0,d7
.view:  bsr     pane_shown
        beq.s   .next
        move.w  todo,d0
        btst    d7,d0
        beq.s   .next
        bsr.s   draw_pane
.next:  addq.w  #1,d7
        cmp.w   #PANES,d7
        bne.s   .view
.bands: clr.w   todo
        jsr     draw_panel
        bsr     draw_band
        jsr     draw_colour
        bsr     draw_status
        bsr     draw_ask
        movem.l (sp)+,d1-d7/a0-a4
        bra     none

; View D7
draw_pane:
        movem.l d0-d7/a0-a4,-(sp)
        bsr     pane_set
        move.l  can_line,d1
        move.l  pn_y,d0
        mulu.l  d1,d0
        add.l   pn_x,d0
        add.l   can_at,d0
        move.l  d0,a0
        clr.l   ms_under
        clr.w   ms_unmarked
        tst.w   live                            ; (many faces going with the pointer: without their edges, sooner)
        beq.s   .marked
        cmp.l   #1500,ms_nf
        blo.s   .marked
        move.w  #1,ms_unmarked
.marked:
        cmp.w   #P_CAMERA,d7
        bne.s   .flat
        cmp.w   #PART_CORNERS,part              ; (its own ground is as it left it, but for corners)
        beq.s   .ground
        cmp.w   #P_CAMERA+1,drawn_last
        beq.s   .draw
.ground:
        move.w  #1,ms_whole
.draw:  bsr     ms_draw
        jsr     part_draw
        bra.s   .over
.flat:  move.l  #draw_grid,ms_under
        move.w  #1,ms_whole
        bsr     ms_draw
        tst.w   making
        beq.s   .chosen
        cmp.w   mk_pane,d7
        bne.s   .over
        bsr     mk_draw
        bra.s   .over
.chosen:
        jsr     part_draw
        bsr     draw_handles
        cmp.w   #D_BOX,doing
        bne.s   .over
        cmp.w   cur_pane,d7
        bne.s   .over
        bsr     drawn_box
        bsr     draw_frame
.over:  tst.w   four
        beq.s   .done
        lea     pane_names,a0                   ; which it is
        moveq   #0,d0
        move.w  d7,d0
        move.l  (a0,d0.l*4),a0
        move.l  pn_x,d1
        addq.l  #6,d1
        move.l  pn_y,d2
        addq.l  #4,d2
        moveq   #C_LIGHT,d3
        cmp.w   active,d7
        beq.s   .this
        move.w  #C_AXIS,d3
.this:  moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  bsr     pane_unset
        addq.w  #1,d7
        move.w  d7,drawn_last
        movem.l (sp)+,d0-d7/a0-a4
        rts

; A flat view's ground: the grid's lines, never closer than eight pixels, and those through 0 (from ms_draw)
draw_grid:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  grid,d4                         ; D4 from one to the next: five times it, ten times …
        bne.s   .step
        moveq   #100,d4
.step:  moveq   #5,d3
.wider: fmove.l d4,fp0
        fmul.d  f_scale,fp0
        fmove.l fp0,d0
        cmp.l   #8,d0
        bge.s   .wide
        mulu.l  d3,d4
        eor.l   #7,d3                           ; (5, 2, 5 …)
        bra.s   .wider
.wide:  moveq   #0,d0                           ; upright ones
        bsr     px_u
        bsr.s   .first
.upright:
        move.l  d5,d0
        bsr     u_px
        cmp.l   pn_w,d0
        bge.s   .across
        tst.l   d0
        bmi.s   .unext
        move.l  ms_dst,a0
        add.l   d0,a0
        bsr.s   .colour
        move.l  pn_h,d1
.down:  move.b  d3,(a0)
        add.l   ms_line,a0
        subq.l  #1,d1
        bne.s   .down
.unext: add.l   d4,d5
        bra.s   .upright
.across:                                        ; and the others, from the bottom
        move.l  pn_h,d0
        bsr     px_v
        bsr.s   .first
.level: move.l  d5,d0
        bsr     v_px
        tst.l   d0
        bmi.s   .done
        cmp.l   pn_h,d0
        bge.s   .lnext
        mulu.l  ms_line,d0
        move.l  ms_dst,a0
        add.l   d0,a0
        bsr.s   .colour
        move.l  pn_w,d1
.along: move.b  d3,(a0)+
        subq.l  #1,d1
        bne.s   .along
.lnext: add.l   d4,d5
        bra.s   .level
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
.first: divs.l  d4,d0                           ; → D5 the last one before D0
        subq.l  #1,d0
        muls.l  d4,d0
        move.l  d0,d5
        rts
.colour:
        move.w  #C_GRID,d3
        tst.l   d5
        bne.s   .plain
        move.w  #C_AXIS,d3
.plain: rts

; What is chosen: a frame round it, and the nine handles (not while it is being changed)
draw_handles:
        movem.l d0-d7,-(sp)
        bsr     handle_box
        beq     .done
        movem.l hb_l,d1-d4
        bsr.s   draw_frame
        tst.w   live
        bne     .done
        moveq   #9,d7
.each:  move.w  d7,d0
        bsr     handle_place                    ; → D1, D2
        beq.s   .next
        subq.l  #3,d1
        subq.l  #3,d2
        cmp.w   #9,d7
        beq.s   .round
        moveq   #7,d3
        moveq   #7,d4
        moveq   #C_TEXT,d5
        bsr     pane_fill
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #5,d3
        moveq   #5,d4
        moveq   #C_WHITE,d5
        bsr     pane_fill
        bra.s   .next
.round: addq.l  #1,d1                           ; the round one
        moveq   #5,d3
        moveq   #7,d4
        move.w  #MS_MARK,d5
        bsr     pane_fill
        subq.l  #1,d1
        addq.l  #1,d2
        moveq   #7,d3
        moveq   #5,d4
        bsr     pane_fill
        addq.l  #2,d1
        addq.l  #1,d2
        moveq   #3,d3
        moveq   #3,d4
        moveq   #C_WHITE,d5
        bsr     pane_fill
.next:  subq.w  #1,d7
        bne     .each
.done:  movem.l (sp)+,d0-d7
        rts

; A frame, D1, D2 its top left, D3, D4 its bottom right
draw_frame:
        movem.l d1-d7,-(sp)
        move.w  #MS_MARKDIM,d5
        move.l  d3,d6
        move.l  d4,d7
        sub.l   d1,d3
        addq.l  #1,d3
        moveq   #1,d4
        bsr.s   pane_fill
        exg     d2,d7
        bsr.s   pane_fill
        exg     d2,d7
        move.l  d7,d4
        sub.l   d2,d4
        addq.l  #1,d4
        moveq   #1,d3
        bsr.s   pane_fill
        move.l  d6,d1
        bsr.s   pane_fill
        movem.l (sp)+,d1-d7
        rts

; D3 × D4 pixels at D1, D2 of the view there is, those inside it, in colour D5
pane_fill:
        movem.l d0-d5,-(sp)
        add.l   d1,d3                           ; (its right and bottom)
        add.l   d2,d4
        tst.l   d1
        bpl.s   .left
        moveq   #0,d1
.left:  tst.l   d2
        bpl.s   .top
        moveq   #0,d2
.top:   cmp.l   pn_w,d3
        ble.s   .right
        move.l  pn_w,d3
.right: cmp.l   pn_h,d4
        ble.s   .bottom
        move.l  pn_h,d4
.bottom:
        sub.l   d1,d3
        ble.s   .none
        sub.l   d2,d4
        ble.s   .none
        add.l   pn_x,d1
        add.l   pn_y,d2
        and.l   #$FF,d5
        rom     ROM_GFXFILL
.none:  movem.l (sp)+,d0-d5
        rts

; The line from D0, D1 to D2, D3 (along ax_u and ax_v), in colour D5, over everything (ms_look = MS_WIRE)
pane_line:
        movem.l d0-d7/a0-a4,-(sp)
        lea     ln_ends,a0
        bsr.s   .end
        move.l  d2,d0
        move.l  d3,d1
        lea     ln_ends+16,a0
        bsr.s   .end
        lea     ln_ends,a0
        lea     ln_ends+16,a1
        bsr     ms_edge
        movem.l (sp)+,d0-d7/a0-a4
        rts
.end:   lea     wc,a1
        move.l  ax_u,d4
        fmove.l d0,fp0
        fsub.l  (a1,d4.l*4),fp0
        fmul.d  ms_scale,fp0
        fadd.l  ms_cx,fp0
        fmove.l fp0,(a0)
        move.l  ax_v,d4
        fmove.l (a1,d4.l*4),fp0
        fsub.l  d1,fp0
        fmul.d  ms_scale,fp0
        fadd.l  ms_cy,fp0
        fmove.l fp0,4(a0)
        clr.l   8(a0)
        rts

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
        lea     txt_add,a0
        move.l  #ADD_X,d1
        moveq   #ADD_W,d3
        rom     ROM_GUIPOPUP
        lea     txt_four,a0
        move.l  #FOUR_X,d1
        moveq   #FOUR_W,d3
        moveq   #0,d5
        move.w  four,d5
        rom     ROM_GUIBUTTON
        move.l  #PAL_X,d1
        moveq   #4,d2
        moveq   #8*PAL_STEP,d3
        moveq   #2*PAL_STEP,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     pal,a1                          ; the colours, the one there is with a frame
        lea     pal_inks,a2
        moveq   #0,d7
.colour:
        move.l  d7,d1
        and.l   #7,d1
        mulu.w  #PAL_STEP,d1
        add.l   #PAL_X,d1
        move.l  d7,d2
        lsr.l   #3,d2
        mulu.w  #PAL_STEP,d2
        addq.l  #4,d2
        moveq   #PAL_STEP,d3
        moveq   #PAL_STEP,d4
        move.l  (a1)+,d0
        cmp.l   cur_rgb,d0
        bne.s   .other
        moveq   #C_TEXT,d5
        rom     ROM_GFXFILL
.other: addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        moveq   #0,d5
        move.b  (a2)+,d5
        rom     ROM_GFXFILL
        addq.l  #1,d7
        cmp.l   #PAL_N,d7
        bne.s   .colour
        cmp.l   #PART_X+(3*PART_W)+4,win_w      ; what is taken hold of
        blt.s   .narrow
        lea     part_names,a0
        move.l  #PART_X,d1
        moveq   #LOOK_Y,d2
        moveq   #PART_W,d3
        moveq   #LOOK_H,d4
        moveq   #0,d5
        move.w  part,d5
        rom     ROM_GUISEGMENTS
.narrow:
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
        bsr.s   say_what                        ; at the left what it is, or what went wrong
        moveq   #0,d1
        rom     ROM_GFXTEXTW                    ; (if there is room for both)
        add.l   #20,d0
        cmp.l   d7,d0
        bgt.s   .narrow
        moveq   #8,d1
        rom     ROM_GFXTEXT
.narrow:
        rts

; → A0 what the status line says now
say_what:
        movem.l d0-d3/a1-a2,-(sp)
        move.l  msg,d0
        bne     .this
        moveq   #0,d1
        move.w  asking,d1
        beq.s   .making
        lea     ask_hints,a0
        move.l  -4(a0,d1.l*4),d0
        bra     .this
.making:
        move.w  making,d1
        beq.s   .chosen
        move.l  #txt_h_spin,d0
        cmp.w   #MK_SPIN,d1
        beq     .this
        move.l  #txt_h_depth,d0
        bra     .this
.chosen:
        lea     said,a1
        cmp.w   #D_SPIN,doing
        bne.s   .moved
        tst.w   live
        beq.s   .moved
        lea     txt_turned,a0
        bsr     append
        move.l  turned,d0
        bsr     put_signed
        lea     txt_degree,a0
        bsr     append
        bra     .said
.moved: cmp.w   #D_MOVE,doing
        bne.s   .size
        tst.w   live
        beq.s   .size
        lea     txt_moved,a0
        bsr     append
        lea     lt_t,a2
        moveq   #2,d2
.by:    move.l  (a2)+,d0
        bsr     put_hundredths
        lea     txt_comma,a0
        dbf     d2,.bnext
        bra.s   .said
.bnext: bsr     append
        bra.s   .by
.size:  tst.w   part                            ; "Faces: 10 × 10 × 0"
        beq.s   .objects
        jsr     part_words
        bra     .said
.objects:
        bsr     chosen_box                      ; "Box: 10 × 10 × 10", "3 chosen: …"
        beq.s   .words
        cmp.l   #1,d0
        beq.s   .one
        bsr     put_num
        lea     txt_chosen,a0
        bsr     append
        bra.s   .large
.one:   move.l  d7,-(sp)
        bsr     first_object
.find:  tst.l   OB_CHOSEN(a2)
        bne.s   .found
        bsr     im_skip
        bra.s   .find
.found: move.l  (sp)+,d7
        move.l  a2,a0
        bsr     append
        lea     txt_colon,a0
        bsr     append
.large: lea     bx_lo,a2
        moveq   #2,d2
.each:  move.l  12(a2),d0
        sub.l   (a2)+,d0
        bsr     put_hundredths
        lea     txt_by,a0
        dbf     d2,.enext
        bra.s   .said
.enext: bsr     append
        bra.s   .each
.said:  clr.b   (a1)
        move.l  #said,d0
        bra.s   .this
.words: move.l  #words,d0
.this:  move.l  d0,a0
        movem.l (sp)+,d0-d3/a1-a2
        rts

; ── Every frame ──────────────────────────────────────────────────────────────

; The button seen let go, the pointer followed while a line is drawn; and the camera turning by itself, or on
; its way to a side chosen, a quarter of the way at a time
tick:   tst.w   doing
        beq.s   .free
        tst.w   held
        beq     let_go
        clr.w   held
.free:  tst.w   making
        beq.s   .going
        tst.w   asking
        bne.s   .going
        move.l  d2,d1
        move.l  d3,d2
        ext.l   d1
        ext.l   d2
        cmp.l   last_x,d1
        bne.s   .follow
        cmp.l   last_y,d2
        beq.s   .going
.follow:
        move.l  d1,last_x
        move.l  d2,last_y
        bsr     pane_at
        bmi.s   .going
        cmp.w   #P_CAMERA,d7
        beq.s   .going
        tst.w   mk_n                            ; (not begun: in whichever the pointer is)
        beq.s   .this
        cmp.w   mk_pane,d7
        bne.s   .going
.this:  move.w  mk_pane,d0
        bset    d0,todo+1
        move.w  d7,mk_pane
        move.w  d7,active
        move.l  d1,at_x
        move.l  d2,at_y
        bset    d7,todo+1
.going: tst.w   going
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
        bra     redraw_camera
.by_itself:
        tst.w   turning
        beq.s   .still
        moveq   #TURN_STEP,d0
        bsr     turn_by
        bra     redraw_camera
.still: tst.w   todo
        beq     none
        moveq   #APP_REDRAW,d0
        rts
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
go_to:  lea     sides_seen,a0
        move.l  (a0,d0.w*4),goal_yaw            ; (and goal_pitch)
        move.w  #1,going
        clr.w   turning
        bra     ticks

; Closer: the view pressed last, its zoom times D0 / 256. The flat ones go together
zoom_by:
        movem.l d0/a0,-(sp)
        lea     ms_zoom,a0
        tst.w   four
        beq.s   .zoom
        cmp.w   #P_CAMERA,active
        beq.s   .zoom
        lea     f_zoom,a0
.zoom:  mulu.l  (a0),d0
        lsr.l   #8,d0
        cmp.l   #ZOOM_MIN,d0
        bhs.s   .least
        moveq   #ZOOM_MIN,d0
.least: cmp.l   #ZOOM_MAX,d0
        bls.s   .most
        move.l  #ZOOM_MAX,d0
.most:  move.l  d0,(a0)
        movem.l (sp)+,d0/a0
        rts

; ── The mouse ────────────────────────────────────────────────────────────────

press:  clr.w   doing
        clr.w   dragged
        clr.l   msg
        tst.w   asking                          ; (asking: not after all)
        beq.s   .where
        clr.w   asking
        clr.w   mk_closed
        bra     redraw
.where: cmp.l   #BAND_H,d2
        blt     band_press
        btst    #5,d3                           ; the right button: what can be added
        beq.s   .left
        lea     menu_add,a0
        move.l  #APP_POPUP,d0
        rts
.left:  jsr     colour_press
        beq.s   .under
        rts
.under: jsr     panel_press
        beq.s   .view
        rts
.view:  bsr     pane_at
        bmi     none
        btst    #4,d3                           ; (twice, but in two places: only once more)
        beq.s   .single
        cmp.w   cur_pane,d7
        bne.s   .single
        move.l  d1,d0
        sub.l   press_x,d0
        bpl.s   .px
        neg.l   d0
.px:    move.l  d2,d4
        sub.l   press_y,d4
        bpl.s   .py
        neg.l   d4
.py:    add.l   d4,d0
        cmp.l   #5,d0
        bls.s   .place
.single:
        bclr    #4,d3
.place:
        move.w  d7,cur_pane
        move.l  d1,press_x
        move.l  d2,press_y
        move.l  d1,at_x
        move.l  d2,at_y
        tst.w   making                          ; a line being drawn: its next point
        beq.s   .twice
        cmp.w   #P_CAMERA,d7
        beq.s   .camera
        bsr     pane_set
        bsr     pane_unset
        move.w  d7,active
        bra     mk_press
.twice: btst    #4,d3                           ; twice: all of it again; with four views, that one alone or
        beq.s   .once                           ;   all four
        tst.w   four
        beq.s   .whole
        tst.w   big
        beq.s   .alone
        clr.w   big
        bra     redraw
.alone: addq.w  #1,d7
        move.w  d7,big
        bra     redraw
.whole: bsr     whole
        bra     redraw
.once:  move.w  d7,active
        move.w  #1,held
        cmp.w   #P_CAMERA,d7
        bne.s   .flat
.camera:
        moveq   #D_TURN,d0                      ; the camera: turned, or with Shift moved
        and.l   #MOD_SHIFT,d3
        move.w  d3,shift
        beq.s   .from
        moveq   #D_PAN,d0
.from:  move.w  d0,doing
        move.w  #1,held
        clr.w   going
        bra     redraw
.flat:  moveq   #D_MOVE_VIEW,d0                 ; Alt: the views moved
        btst    #2,d3
        bne.s   .from
        bsr     pane_set
        bsr     handle_at                       ; → D0
        bsr     pane_unset
        tst.w   d0
        beq.s   .object
        move.w  d0,grabbed
        bsr     lt_begin
        moveq   #D_SIZE,d0
        cmp.w   #9,grabbed
        bne.s   .from
        clr.w   turn_under                      ; (is it under the box?)
        bsr     pane_set
        bsr     handle_box
        moveq   #9,d0
        bsr     handle_place
        cmp.l   hb_b,d2
        ble.s   .above
        move.w  #1,turn_under
.above: bsr     pane_unset
        clr.l   turned
        moveq   #D_SPIN,d0
        bra.s   .from
.object:
        tst.w   part                            ; (a face, a corner)
        beq.s   .whole_one
        move.w  d3,shift
        jsr     part_press
        bra     .from
.whole_one:
        bsr     pick                            ; → D0 the object there
        move.w  d0,pressed
        move.w  d3,shift
        tst.l   d0
        bmi.s   .ground
        bsr     object_at
        clr.w   was_chosen
        tst.l   OB_CHOSEN(a2)                   ; one of those chosen: all of them go with it, also with Shift
        beq.s   .choose
        move.w  #1,was_chosen
        bra.s   .move
.choose:
        bsr     press_object
.move:  bsr     lt_begin
        moveq   #D_MOVE,d0
        bra     .from
.ground:
        btst    #0,d3
        bne.s   .box
        moveq   #0,d0
        bsr     choose_all
.box:   moveq   #D_BOX,d0
        bra     .from

; In the band: a way to show it, Turn, Add, a colour, Four
band_press:
        sub.l   #LOOK_X,d1
        bmi     none
        cmp.l   #LOOKS*LOOK_W,d1
        bhs.s   .turn
        divu.w  #LOOK_W,d1
        move.w  d1,ms_look
        bsr     ticks
        bra     redraw
.turn:  sub.l   #TURN_X-LOOK_X,d1
        bmi     none
        cmp.l   #TURN_W,d1
        blo     turn_on_off
        sub.l   #ADD_X-TURN_X,d1
        bmi     none
        cmp.l   #ADD_W,d1
        bhs.s   .colour
        lea     menu_add,a0
        move.l  #APP_POPUP,d0
        rts
.colour:
        sub.l   #PAL_X-ADD_X,d1
        bmi     none
        cmp.l   #8*PAL_STEP,d1
        bhs.s   .four
        divu.w  #PAL_STEP,d1
        moveq   #0,d0
        move.w  d1,d0
        subq.l  #4,d2
        bmi     none
        cmp.l   #PAL_STEP,d2
        blt.s   .take
        cmp.l   #2*PAL_STEP,d2
        bge     none
        addq.l  #8,d0
.take:  move.l  cp_cell,d4
        move.l  d0,cp_cell
        btst    #4,d3                           ; twice: one of one's own, from it
        beq     take_colour
        cmp.l   d0,d4
        bne     take_colour
        jmp     colour_open
.four:  sub.l   #FOUR_X-PAL_X,d1
        bmi     none
        cmp.l   #FOUR_W,d1
        blo.s   four_on_off
        sub.l   #PART_X-FOUR_X,d1               ; objects, faces, corners
        bmi     none
        cmp.l   #PART_X+(3*PART_W)+4,win_w
        blt     none
        cmp.l   #3*PART_W,d1
        bhs     none
        divu.w  #PART_W,d1
        moveq   #0,d0
        move.w  d1,d0
        jmp     part_on
; Four views, or the camera's alone
four_on_off:
        bsr     stop_making
        clr.w   big
        move.w  #P_CAMERA,active
        eor.w   #1,four
        beq.s   .one
        move.w  #P_FRONT,active
.one:   bsr     ticks
        bra     redraw

; Held, and perhaps moved
drag:   move.w  #1,held
        move.w  doing,d4
        beq     none
        cmp.w   #D_LAMP,d4
        blo.s   .views
        cmp.w   #D_RED,d4
        blo.s   .panel
        jmp     colour_drag
.panel: jmp     panel_drag
.views: move.w  cur_pane,d7
        bsr     pane_where
        sub.l   pn_x,d1
        sub.l   pn_y,d2
        cmp.l   at_x,d1
        bne.s   .moved
        cmp.l   at_y,d2
        bne.s   .moved
        move.w  INP+INP_MODS,d0                 ; (Shift pressed or let go: otherwise)
        and.w   #INP_SHIFT,d0
        cmp.w   last_shift,d0
        beq     catch_up
.moved: move.w  INP+INP_MODS,d0
        and.w   #INP_SHIFT,d0
        move.w  d0,last_shift
        tst.w   dragged                         ; a click trembles a little
        bne.s   .far
        tst.w   four
        beq.s   .now
        move.l  d1,d0
        sub.l   press_x,d0
        bpl.s   .dx
        neg.l   d0
.dx:    move.l  d2,d3
        sub.l   press_y,d3
        bpl.s   .dy
        neg.l   d3
.dy:    add.l   d3,d0
        cmp.l   #3,d0
        blt     none
.now:   move.w  #1,dragged
.far:   move.l  d1,d5
        sub.l   at_x,d5                         ; D5, D6 how far since last
        move.l  d2,d6
        sub.l   at_y,d6
        move.l  d1,at_x
        move.l  d2,at_y
        cmp.w   #D_TURN,d4
        beq.s   .turn
        cmp.w   #D_PAN,d4
        beq.s   .pan
        cmp.w   #D_BOX,d4
        beq     redraw_this
        bsr     pane_set                        ; (f_scale)
        bsr     pane_unset
        cmp.w   #D_MOVE_VIEW,d4
        beq.s   .view
        cmp.w   #D_MOVE,d4
        bne.s   .size
        bsr     do_move
        bra     redraw_live
.size:  cmp.w   #D_SIZE,d4
        bne.s   .spin
        bsr     do_size
        bra     redraw_live
.spin:  bsr     do_turn
        bra     redraw_live
.turn:  move.w  d5,d0                           ; half a degree a pixel
        muls.w  #5,d0
        bsr     turn_by
        move.w  d6,d0
        muls.w  #5,d0
        bsr     tilt_by
        bra     redraw_camera
.pan:   add.l   d5,ms_panx
        add.l   d6,ms_pany
        bra     redraw_camera
.view:  lea     wc,a0
        fmove.l d5,fp0
        fdiv.d  f_scale,fp0
        fmove.l fp0,d0
        move.l  ax_u,d1
        sub.l   d0,(a0,d1.l*4)
        fmove.l d6,fp0
        fdiv.d  f_scale,fp0
        fmove.l fp0,d0
        move.l  ax_v,d1
        add.l   d0,(a0,d1.l*4)
        move.w  #1,far_stale
        bra     redraw
; While it is changed: the view the button was pressed in each time, the others in turn, so that a large object
; goes with the pointer. Those behind catch up when it rests
redraw_live:
        move.w  #P_ALL,behind
catch_up:
        move.w  behind,d1
        beq     none
        move.w  cur_pane,d7
        bclr    d7,d1
        beq.s   .others
        bset    d7,todo+1
.others:
        move.w  next_pane,d7
        moveq   #PANES-1,d2
.each:  addq.w  #1,d7
        and.w   #PANES-1,d7
        bclr    d7,d1
        bne.s   .found
        dbf     d2,.each
        bra.s   .done
.found: bset    d7,todo+1
        move.w  d7,next_pane
.done:  move.w  d1,behind
        moveq   #APP_REDRAW,d0
        rts
; Only the view the button was pressed in
redraw_this:
        move.w  cur_pane,d7
        bset    d7,todo+1
        moveq   #APP_REDRAW,d0
        rts

; The button is let go (from tick)
let_go: clr.w   behind
        move.w  doing,d4
        clr.w   doing
        cmp.w   #D_LAMP,d4
        blo.s   .views
        cmp.w   #D_RED,d4
        blo.s   .panel
        jmp     colour_let_go
.panel: jmp     panel_let_go
.views:
        move.w  cur_pane,d7
        cmp.w   #D_MOVE,d4
        bhs.s   .change
        cmp.w   #D_BOX,d4
        beq.s   .box
        cmp.w   #D_MOVE_VIEW,d4
        beq     none
        tst.w   dragged                         ; a click in the camera's: the object there, with four views
        bne     none
        tst.w   four
        beq     none
        tst.w   making
        bne     none
        move.l  at_x,d1
        move.l  at_y,d2
        tst.w   part
        beq.s   .whole_one
        jsr     part_at
        move.w  shift,d3
        jsr     part_click
        bra     redraw
.whole_one:
        bsr     pick
.click: moveq   #0,d3
        move.w  shift,d3
        bsr     press_object
        bra     redraw
.box:   tst.w   dragged
        beq     redraw
        bsr     choose_in_box
        bra     redraw
.change:
        tst.w   live                            ; moved, sized, turned: so it is
        beq.s   .none
        bsr     live_keep
        beq     redraw
        bsr     show_doc
        bra     redraw
.none:  cmp.w   #D_MOVE,d4                      ; pressed only: it alone, or with Shift no longer
        bne     redraw
        tst.w   was_chosen
        beq     redraw
        move.w  shift,d3
        tst.w   part
        beq.s   .whole
        jsr     part_clicked
        bra     redraw
.whole: move.w  pressed,d0
        ext.l   d0
        bra.s   .click

; The wheel, over the pointer's view: the flat ones closer to the place the pointer is at
wheel:  move.l  d1,d5
        move.l  d2,d1
        move.l  d3,d2
        ext.l   d1
        ext.l   d2
        move.l  #290,d6
        tst.l   d5
        bmi.s   .closer
        move.l  #226,d6
.closer:
        bsr     pane_at
        bmi.s   .camera
        cmp.w   #P_CAMERA,d7
        beq.s   .camera
        bsr     pane_set
        bsr     pane_unset
        bsr.s   .there
        move.l  d0,d3
        move.l  d4,d5
        move.w  active,-(sp)
        move.w  d7,active
        move.l  d6,d0
        bsr     zoom_by
        move.w  (sp)+,active
        bsr     pane_set
        bsr     pane_unset
        bsr.s   .there
        lea     wc,a0
        sub.l   d0,d3
        move.l  ax_u,d0
        add.l   d3,(a0,d0.l*4)
        sub.l   d4,d5
        move.l  ax_v,d0
        add.l   d5,(a0,d0.l*4)
        move.w  #1,far_stale
        bra     redraw
.there: move.l  d2,d0                           ; → D0, D4 what is at D1, D2
        bsr     px_v
        move.l  d0,d4
        move.l  d1,d0
        bra     px_u
.camera:
        move.w  active,-(sp)
        move.w  #P_CAMERA,active
        move.l  d6,d0
        bsr     zoom_by
        move.w  (sp)+,active
        bra     redraw_camera

; ── The keys ─────────────────────────────────────────────────────────────────

key:    clr.l   msg
        cmp.l   #$E0,d2                         ; (Cmd, Shift … by themselves)
        bhs     none
        tst.w   asking
        bne     ask_key
        btst    #3,d3
        bne     .command
        tst.w   colour_on                       ; Esc: first the colours away
        beq.s   .none_on
        cmp.w   #KEY_ESC,d2
        bne.s   .none_on
        jmp     colour_shut
.none_on:
        tst.w   making
        beq.s   .free
        cmp.w   #KEY_ESC,d2
        beq     .stop
        cmp.l   #27,d1
        beq     .stop
        cmp.w   #KEY_BACKSPACE,d2
        beq     mk_back
        cmp.w   #KEY_RETURN,d2
        beq     making_done
        cmp.w   #KEY_ENTER,d2
        beq     making_done
        cmp.l   #13,d1
        beq     making_done
        bra.s   .letters
.free:  cmp.w   #KEY_BACKSPACE,d2
        beq     delete
        cmp.w   #KEY_DELETE,d2
        beq     delete
        cmp.w   #KEY_ESC,d2
        beq     .nobody
.letters:
        cmp.w   #KEY_TAB,d2
        beq     .tab
        tst.l   d1
        beq     .code
        cmp.l   #' ',d1
        beq     turn_on_off
        cmp.l   #'+',d1
        beq     .plus
        cmp.l   #'p',d1
        beq     persp
        cmp.l   #'P',d1
        beq     persp
        tst.w   making
        bne.s   .camera
        lea     part_keys,a0                    ; objects, faces, corners, and what is done with those
.part:  moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .numbers
        cmp.l   d0,d1
        beq.s   .item
        addq.l  #1,a0
        bra.s   .part
.item:  moveq   #0,d1
        move.b  (a0),d1
        bra     menu_chosen
.numbers:
        jsr     any_chosen                      ; something chosen: numbers for it
        beq.s   .camera
        lea     txt_typing,a0
.typing:
        move.b  (a0)+,d0
        beq.s   .camera
        cmp.b   d1,d0
        bne.s   .typing
        cmp.l   #$80,d1
        blo     begin_typed
.camera:
        cmp.l   #'=',d1
        beq     .plus
        cmp.l   #'-',d1
        beq     .minus
        cmp.l   #'0',d1
        beq     .all
        move.l  d1,d0
        sub.l   #'1',d0
        cmp.l   #7,d0
        bhs     none
        bsr     go_to
        bra     redraw_camera
.code:  cmp.w   #P_CAMERA,active                ; the arrows: what is chosen a step of the grid …
        beq.s   .turned
        tst.w   making
        bne.s   .turned
        jsr     any_chosen
        bne.s   .step
.turned:
        moveq   #50,d0                          ; … or the camera turned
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
        bra     redraw_camera
.over:  clr.w   going
        bsr     tilt_by
        bra     redraw_camera
.step:  bsr     work_axes
        move.l  grid,d4
        bne.s   .way
        moveq   #10,d4
.way:   move.l  ax_u,d5
        cmp.w   #KEY_RIGHT,d2
        beq.s   .go
        neg.l   d4
        cmp.w   #KEY_LEFT,d2
        beq.s   .go
        move.l  ax_v,d5
        cmp.w   #KEY_DOWN,d2
        beq.s   .go
        neg.l   d4
        cmp.w   #KEY_UP,d2
        bne     none
.go:    bsr     lt_begin
        lea     lt_t,a0
        move.l  d4,(a0,d5.l*4)
        bsr     live_keep
        bra     redraw
.plus:  move.l  #290,d0
        bra.s   .zoom
.minus: move.l  #226,d0
.zoom:  bsr     zoom_by
        bra     redraw
.all:   bsr     whole
        bra     redraw
.stop:  bsr     stop_making
        bra     redraw
.nobody:
        jsr     any_chosen
        bne.s   .some
        tst.w   part                            ; (no face, no corner: whole objects again)
        beq     none
        jsr     part_off
        bra     redraw
.some:
        moveq   #0,d0
        bsr     choose_all
        bra     redraw
.tab:   tst.w   four
        beq     none
        tst.w   big
        beq.s   .alone
        clr.w   big
        bra     redraw
.alone: move.w  active,d0
        addq.w  #1,d0
        move.w  d0,big
        bra     redraw
.command:
        cmp.l   #'A',d1                         ; Cmd and a letter: what the menus say
        blo.s   .small
        cmp.l   #'Z',d1
        bhi.s   .small
        add.l   #32,d1
.small: lea     commands,a0
.each:  moveq   #0,d0
        move.b  (a0)+,d0
        beq     none
        cmp.l   d0,d1
        beq.s   .found
        move.b  (a0),d0
        cmp.l   d0,d2
        beq.s   .found
        addq.l  #3,a0
        bra.s   .each
.found: moveq   #0,d1
        move.b  1(a0),d1
        btst    #0,d3
        beq     menu_chosen
        move.b  2(a0),d1                        ; (with Shift)
        bra     menu_chosen

; ── Its menus ────────────────────────────────────────────────────────────────

menu_chosen:
        clr.l   msg
        ext.l   d1
        cmp.w   #M_OPEN,d1
        beq     menu_open
        cmp.w   #M_TURN,d1
        beq     turn_on_off
        cmp.w   #M_PERSP,d1
        beq     persp
        cmp.w   #M_FOUR,d1
        beq     four_on_off
        cmp.w   #M_CLOSER,d1
        beq     .closer
        cmp.w   #M_FARTHER,d1
        beq     .farther
        cmp.w   #M_WHOLE,d1
        beq     .whole
        cmp.w   #M_FONT,d1
        bhs     .font
        cmp.w   #M_PART,d1
        bhs     .part
        cmp.w   #M_LENS,d1
        bhs     .light
        cmp.w   #M_GRID,d1
        bhs     .grid
        cmp.w   #M_SIDES,d1
        bhs     .sides
        cmp.w   #M_SHAPE,d1
        bhs     .shape
        cmp.w   #M_MIRROR,d1
        bhs     .mirror
        cmp.w   #M_NEW,d1
        bhs     .does
        move.w  d1,d0
        sub.w   #M_LOOK,d0
        cmp.w   #LOOKS,d0
        blo.s   .look
        move.w  d1,d0
        sub.w   #M_VIEW,d0
        cmp.w   #7,d0
        bhs     none
        bsr     go_to
        bra     redraw
.look:  move.w  d0,ms_look
        bsr     ticks
        bra     redraw
.closer:
        move.l  #290,d0
        bra.s   .zoom
.farther:
        move.l  #226,d0
.zoom:  bsr     zoom_by
        bra     redraw
.whole: bsr     whole
        bra     redraw
.does:  cmp.w   #M_LAST,d1
        bhi     none
        cmp.w   #M_UNDO,d1                      ; (while a line is drawn: its last point)
        bne.s   .not
        tst.w   making
        bne     mk_back
.not:   clr.w   asking
        bsr     stop_making
        lea     whole_only,a0                   ; (those that are for whole objects)
.only:  move.b  (a0)+,d0
        beq.s   .do
        cmp.b   d0,d1
        bne.s   .only
        jsr     part_off
.do:    lea     menu_does,a0
        move.l  -M_NEW*4(a0,d1.l*4),a0
        jmp     (a0)
.shape: move.l  d1,d0
        sub.l   #M_SHAPE,d0
        cmp.l   #SHAPES,d0
        bhs     none
        jsr     part_off
        clr.w   asking
        bsr     stop_making
        bra     make_shape
.mirror:
        move.l  d1,d0
        sub.l   #M_MIRROR,d0
        cmp.l   #3,d0
        bhs     none
        bsr     stop_making
        jsr     part_off
        bra     mirror
.part:  moveq   #0,d0
        move.w  d1,d0
        sub.w   #M_PART,d0
        cmp.w   #3,d0
        bhs.s   .parts
        jmp     part_on
.parts: cmp.w   #M_BASIC,d1
        blo.s   .own
        bsr     stop_making
        jmp     program_ask
.own:   cmp.w   #M_OWN,d1
        bne.s   .doing
        jmp     colour_open
.doing: bsr     stop_making
        cmp.w   #M_PULL,d1
        bne.s   .middle
        jmp     ask_pull
.middle:
        cmp.w   #M_MIDDLE,d1
        bne     none
        clr.w   asking
        jmp     part_middle
.sides: sub.l   #M_SIDES,d1
        cmp.l   #8,d1
        bhs     none
        lea     sides_many,a0
        move.w  (a0,d1.l*2),sides
        bsr     ticks
        tst.w   making
        beq     none
        bsr     mk_show
        bra     redraw
.grid:  sub.l   #M_GRID,d1
        cmp.l   #6,d1
        bhs     none
        lea     grids,a0
        move.l  (a0,d1.l*4),grid
        bsr     ticks
        bra     redraw
.light: cmp.w   #M_LAMPS,d1
        bne.s   .picture
        jmp     menu_lamps
.picture:
        cmp.w   #M_PICTURE,d1
        bne.s   .lens
        clr.w   asking
        bsr     stop_making
        jmp     menu_picture
.lens:  sub.l   #M_LENS,d1
        cmp.l   #3,d1
        bhs     none
        jmp     set_lens
.font:  sub.l   #M_FONT,d1
        cmp.w   n_fonts,d1
        bhs     none
        move.w  d1,font
        bsr     ticks
        bra     none

menu_all:
        moveq   #1,d0
        bsr     choose_all
        bra     redraw
menu_spin:
        moveq   #MK_SPIN,d0
        bra     start_making
menu_depth:
        moveq   #MK_DEPTH,d0
        bra     start_making

turn_on_off:
        clr.w   going
        not.w   turning
        bsr     ticks
        bra     redraw
persp:  not.w   ms_flat
        bsr     ticks
        bra     redraw

; The menus' ticks: how it is shown, perspective, turning, four views, the grid, the sides, the font
ticks:  movem.l d0-d3/a0-a1,-(sp)
        lea     menu_looks,a0
        moveq   #M_LOOK,d0
        moveq   #LOOKS,d1
        moveq   #0,d2
        move.w  ms_look,d2
        bsr     ticks_one_of
        move.w  #M_PERSP|MENU_CHECKED,menu_persp
        tst.w   ms_flat
        beq.s   .persp
        move.w  #M_PERSP,menu_persp
.persp: move.w  #M_TURN,menu_turn
        tst.w   turning
        beq.s   .still
        move.w  #M_TURN|MENU_CHECKED,menu_turn
.still: move.w  #M_FOUR,menu_four
        tst.w   four
        beq.s   .one
        move.w  #M_FOUR|MENU_CHECKED,menu_four
.one:   lea     grids,a1
        moveq   #-1,d2
.grid:  addq.l  #1,d2
        move.l  (a1)+,d0
        cmp.l   grid,d0
        bne.s   .grid
        lea     menu_grid+4,a0
        moveq   #M_GRID,d0
        moveq   #6,d1
        bsr     ticks_one_of
        lea     sides_many,a1
        moveq   #-1,d2
.sides: addq.l  #1,d2
        move.w  (a1)+,d0
        cmp.w   sides,d0
        bne.s   .sides
        lea     menu_sides+4,a0
        moveq   #M_SIDES,d0
        moveq   #8,d1
        bsr     ticks_one_of
        lea     lens_of,a1                      ; the lens, the lamps' panel
        lea     menu_lenses,a0
        moveq   #M_LENS,d0
        moveq   #3,d1
        moveq   #0,d2
        move.b  scene+SC_LENS,d2
        move.b  (a1,d2.l),d2
        bsr     ticks_one_of
        move.w  #M_LAMPS,item_lamps
        tst.w   panel
        beq.s   .away
        move.w  #M_LAMPS|MENU_CHECKED,item_lamps
.away:  lea     menu_sizes,a0                   ; the picture's
        move.w  #M_SIZE,d0
        moveq   #4,d1
        move.w  pic_size,d2
        bsr.s   ticks_one_of
        lea     menu_backs,a0
        move.w  #M_BACK,d0
        moveq   #BACKS,d1
        move.b  scene+SC_BACK,d2
        bsr.s   ticks_one_of
        lea     menu_floors,a0
        move.w  #M_FLOOR,d0
        moveq   #FLOORS,d1
        move.b  scene+SC_FLOOR,d2
        bsr.s   ticks_one_of
        lea     menu_shines,a0
        move.w  #M_SHINE,d0
        moveq   #SHINES,d1
        move.b  scene+SC_SHINE,d2
        bsr.s   ticks_one_of
        moveq   #0,d1
        move.w  n_fonts,d1
        beq.s   .done
        lea     menu_fonts+4,a0
        moveq   #M_FONT,d0
        moveq   #0,d2
        move.w  font,d2
        bsr.s   ticks_one_of
.done:  jsr     part_ticks
        movem.l (sp)+,d0-d3/a0-a1
        rts
ticks_one_of:                                        ; the items A0, D1 of them from the id D0: number D2 ticked
        moveq   #0,d3
.item:  move.w  d0,(a0)
        cmp.l   d3,d2
        bne.s   .not
        or.w    #MENU_CHECKED,(a0)
.not:   addq.l  #6,a0
        addq.w  #1,d0
        addq.l  #1,d3
        cmp.l   d1,d3
        blo.s   .item
        rts

; ── Small things ─────────────────────────────────────────────────────────────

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
; … that may be less than nothing
put_signed:
        move.l  d0,-(sp)
        bpl.s   .plus
        neg.l   d0
        move.b  #'-',(a1)+
.plus:  bsr.s   put_num
        move.l  (sp)+,d0
        rts
; … of hundredths: 12.5
put_hundredths:
        movem.l d0-d1,-(sp)
        tst.l   d0
        bpl.s   .pos
        neg.l   d0
        move.b  #'-',(a1)+
.pos:   divul.l #100,d1:d0
        bsr.s   put_num
        tst.l   d1
        beq.s   .done
        move.b  #'.',(a1)+
        divu.w  #10,d1
        add.b   #'0',d1
        move.b  d1,(a1)+
        swap    d1
        tst.w   d1
        beq.s   .done
        add.b   #'0',d1
        move.b  d1,(a1)+
.done:  movem.l (sp)+,d0-d1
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

        include "solid_doc.i"
        include "solid_edit.i"
        include "solid_make.i"
        include "../files.s"
        include "../mesh.s"
        include "solid_part.i"
        include "solid_colour.i"
        include "solid_light.i"                 ; (far from the first ones: called with jsr)
        include "solid_picture.i"
        include "solid_program.i"
        include "../whole.s"

        data
        even

menu:   dc.l    txt_menu
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    0
        dc.l    0
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    MENU_SUB
        dc.l    menu_program
        dc.w    MENU_MORE
        dc.l    txt_edit
        dc.w    M_UNDO
        dc.l    txt_m_undo
        dc.w    M_REDO
        dc.l    txt_m_redo
        dc.w    0
        dc.l    0
        dc.w    M_DOUBLE
        dc.l    txt_m_double
        dc.w    M_DELETE
        dc.l    txt_m_delete
        dc.w    M_ALL
        dc.l    txt_m_all
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    menu_mirror
        dc.w    M_QUARTER
        dc.l    txt_m_quarter
        dc.w    M_ROW
        dc.l    txt_m_row
        dc.w    M_ROUND
        dc.l    txt_m_round
        dc.w    0
        dc.l    0
        dc.w    M_TOGETHER
        dc.l    txt_m_together
        dc.w    M_NAME
        dc.l    txt_m_name
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    menu_part
        dc.w    M_PULL
        dc.l    txt_m_pull
        dc.w    M_MIDDLE
        dc.l    txt_m_middle
        dc.w    M_OWN
        dc.l    txt_m_own
        dc.w    MENU_MORE
        dc.l    txt_view
menu_four:
        dc.w    M_FOUR
        dc.l    txt_m_four
        dc.w    MENU_SUB
        dc.l    menu_camera
        dc.w    MENU_SUB
        dc.l    menu_show
        dc.w    MENU_SUB
        dc.l    menu_grid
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
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    menu_lens
item_lamps:
        dc.w    M_LAMPS
        dc.l    txt_m_lamps
        dc.w    M_PICTURE
        dc.l    txt_m_picture
        dc.w    MENU_MORE
        dc.l    txt_add
menu_add:
        dc.w    M_SHAPE
        dc.l    txt_n_box
        dc.w    M_SHAPE+1
        dc.l    txt_n_wedge
        dc.w    M_SHAPE+2
        dc.l    txt_n_pyramid
        dc.w    M_SHAPE+3
        dc.l    txt_n_ball
        dc.w    M_SHAPE+4
        dc.l    txt_n_cylinder
        dc.w    M_SHAPE+5
        dc.l    txt_n_cone
        dc.w    M_SHAPE+6
        dc.l    txt_n_tube
        dc.w    M_SHAPE+7
        dc.l    txt_n_ring
        dc.w    M_SHAPE+8
        dc.l    txt_n_star
        dc.w    0
        dc.l    0
        dc.w    M_LETTERS
        dc.l    txt_m_letters
        dc.w    MENU_SUB
        dc.l    menu_fonts
        dc.w    0
        dc.l    0
        dc.w    M_SPIN
        dc.l    txt_m_spin
        dc.w    M_DEPTH
        dc.l    txt_m_depth
        dc.w    MENU_SUB
        dc.l    menu_sides
        dc.w    -1
menu_mirror:
        dc.l    txt_m_mirror
        dc.w    M_MIRROR
        dc.l    txt_mi_x
        dc.w    M_MIRROR+1
        dc.l    txt_mi_y
        dc.w    M_MIRROR+2
        dc.l    txt_mi_z
        dc.w    -1
menu_program:
        dc.l    txt_program
        dc.w    M_BASIC
        dc.l    txt_m_basic
        dc.w    M_ASM
        dc.l    txt_m_asm
        dc.w    -1
menu_camera:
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
        dc.w    -1
menu_show:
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
menu_grid:
        dc.l    txt_m_grid
        dc.w    M_GRID
        dc.l    txt_g_none
        dc.w    M_GRID+1
        dc.l    txt_g_half
        dc.w    M_GRID+2
        dc.l    txt_g_1
        dc.w    M_GRID+3
        dc.l    txt_g_2
        dc.w    M_GRID+4
        dc.l    txt_g_5
        dc.w    M_GRID+5
        dc.l    txt_g_10
        dc.w    -1
menu_sides:
        dc.l    txt_m_sides
        dc.w    M_SIDES
        dc.l    txt_s_4
        dc.w    M_SIDES+1
        dc.l    txt_s_6
        dc.w    M_SIDES+2
        dc.l    txt_s_8
        dc.w    M_SIDES+3
        dc.l    txt_s_12
        dc.w    M_SIDES+4
        dc.l    txt_s_16
        dc.w    M_SIDES+5
        dc.l    txt_s_24
        dc.w    M_SIDES+6
        dc.l    txt_s_32
        dc.w    M_SIDES+7
        dc.l    txt_s_48
        dc.w    -1
menu_fonts:                                     ; (made by list_fonts)
        dc.l    txt_m_font
        dcb.w   (FONTS_MAX*3)+2,-1

menu_does:
        dc.l    menu_new,menu_save,menu_saveas,undo,redo,double,delete,menu_all,quarter,ask_row,ask_round
        dc.l    together,ask_name,ask_letters,menu_spin,menu_depth
commands:                                       ; Cmd and: its letter, its key, the item, with Shift
        dc.b    "n",KEY_N,M_NEW,M_NEW
        dc.b    "o",KEY_O,M_OPEN,M_OPEN
        dc.b    "s",KEY_S,M_SAVE,M_SAVEAS
        dc.b    "z",KEY_Z,M_UNDO,M_REDO
        dc.b    "d",KEY_D,M_DOUBLE,M_DOUBLE
        dc.b    "a",KEY_A,M_ALL,M_ALL
        dc.b    "r",KEY_R,M_QUARTER,M_QUARTER
        dc.b    "g",KEY_G,M_TOGETHER,M_TOGETHER
        dc.b    "l",KEY_L,M_LAMPS,M_LAMPS
        dc.b    13,KEY_RETURN,M_PICTURE,M_PICTURE
        dc.b    0,0
whole_only:                                     ; (from the menus)
        dc.b    M_DOUBLE,M_ROW,M_ROUND,M_NAME,M_LETTERS,M_SPIN,M_DEPTH,0

sides_seen:
        dc.w    0,0,1800,0,900,0,2700,0         ; front, back, left, right (yaw, pitch)
        dc.w    0,900,0,-900,3250,250           ; top, bottom, a corner
pane_ways:
        dc.w    0,0,2700,0,0,900                ; the flat views' (yaw, pitch)
axes:   dc.l    0,2,1                           ; … and which of x, y, z is across, up and away
        dc.l    1,2,0
        dc.l    0,1,2
        dc.l    0,1,2
pane_names:
        dc.l    txt_p_front,txt_p_right,txt_p_above,txt_camera
grids:  dc.l    0,50,100,200,500,1000
sides_many:
        dc.w    4,6,8,12,16,24,32,48
handle_ways:                                    ; the handles, which side each is on (across, up)
        dc.b    -1,1,0,1,1,1,1,0,1,-1,0,-1,-1,-1,-1,0
half:   dc.d    0.5
two_pi: dc.d    6.283185307179586
c_radian:                                       ; a hundredth of a degree
        dc.d    0.00017453292519943296

; The ready shapes: their outlines, SH_…, how many points, their depth or sides (0: as chosen), their names, and
; whether an outline spun is closed
shapes: dc.l    sh_box
        dc.w    SH_DEEP,4,1000
        dc.l    txt_n_box
        dc.w    0
        dc.l    sh_wedge
        dc.w    SH_DEEP,3,1000
        dc.l    txt_n_wedge
        dc.w    0
        dc.l    sh_pyramid
        dc.w    SH_LINE,2,4
        dc.l    txt_n_pyramid
        dc.w    0
        dc.l    sh_ball
        dc.w    SH_ARC,0,0
        dc.l    txt_n_ball
        dc.w    0
        dc.l    sh_cylinder
        dc.w    SH_LINE,2,0
        dc.l    txt_n_cylinder
        dc.w    0
        dc.l    sh_cone
        dc.w    SH_LINE,2,0
        dc.l    txt_n_cone
        dc.w    0
        dc.l    sh_tube
        dc.w    SH_LINE,4,0
        dc.l    txt_n_tube
        dc.w    1
        dc.l    sh_ring
        dc.w    SH_ARC,0,0
        dc.l    txt_n_ring
        dc.w    1
        dc.l    sh_star
        dc.w    SH_DEEP,10,300
        dc.l    txt_n_star
        dc.w    0
sh_box: dc.w    -500,-500,500,-500,500,500,-500,500
sh_wedge:
        dc.w    -500,-500,500,-500,500,500
sh_pyramid:
        dc.w    707,-500,0,500
sh_ball:
        dc.w    0,500,-90,180                   ; (an arc: its middle, its radius, from, how far)
sh_cylinder:
        dc.w    500,-500,500,500
sh_cone:
        dc.w    500,-500,0,500
sh_tube:
        dc.w    300,-500,500,-500,500,500,300,500
sh_ring:
        dc.w    500,200,0,360
sh_star:
        dc.w    0,500,-118,162,-476,155,-190,-62,-294,-405,0,-200,294,-405,190,-62,476,155,118,162

std_colours:
        dc.l    $F0F0F0,$A8A8B0,$606070,$202028,$D83030,$F08020,$F0D030,$90C040
        dc.l    $30A048,$30B8B0,$3878E0,$203898,$8048C0,$E070B0,$885030,$E8C898

errors: dc.l    txt_notread,txt_notmesh,txt_damaged,txt_toolarge,txt_nomemory
ask_texts:
        dc.l    txt_a_typed,txt_a_letters,txt_a_name,txt_a_row,txt_a_round,txt_a_depth,txt_a_pull
ask_hints:
        dc.l    txt_h_typed,txt_h_letters,txt_h_name,txt_h_row,txt_h_round,txt_h_deep,txt_h_pull

mesh_exts:      dc.b    "n68m",0,"3d2",0,0
mesh_exts_dot:  dc.b    ".n68m",0,".3d2",0,0
mesh_save:      dc.b    ".n68m",0,0
kept_path:      dc.b    "/system/solid.kept",0
fonts_folder:   dc.b    "/system/fonts",0
txt_n68o:       dc.b    ".n68o",0
txt_sans_bold:  dc.b    "sans_bold",0
txt_untitled:   dc.b    "/object.n68m",0
txt_title:      dc.b    "Solid",0
txt_menu:       dc.b    "Solid",0
txt_edit:       dc.b    "Edit",0
txt_view:       dc.b    "View",0
txt_add:        dc.b    "Add",0
txt_camera:     dc.b    "Camera",0
txt_show:       dc.b    "Show",0
txt_m_new:      dc.b    "New",9,"Cmd+N",0
txt_m_open:     dc.b    "Open...",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As...",9,"Shift+Cmd+S",0
txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_m_redo:     dc.b    "Redo",9,"Shift+Cmd+Z",0
txt_m_double:   dc.b    "Duplicate",9,"Cmd+D",0
txt_m_delete:   dc.b    "Delete",9,"Del",0
txt_m_all:      dc.b    "Choose All",9,"Cmd+A",0
txt_m_mirror:   dc.b    "Mirror",0
txt_mi_x:       dc.b    "Left and Right",0
txt_mi_y:       dc.b    "Front and Back",0
txt_mi_z:       dc.b    "Top and Bottom",0
txt_m_quarter:  dc.b    "Turn a Quarter",9,"Cmd+R",0
txt_m_row:      dc.b    "Copies in a Row...",0
txt_m_round:    dc.b    "Copies Round the Middle...",0
txt_m_together: dc.b    "Put Together",9,"Cmd+G",0
txt_m_name:     dc.b    "Name...",0
txt_m_four:     dc.b    "Four Views",0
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
txt_m_grid:     dc.b    "Grid",0
txt_g_none:     dc.b    "None",0
txt_g_half:     dc.b    "0.5",0
txt_g_1:        dc.b    "1",0
txt_g_2:        dc.b    "2",0
txt_g_5:        dc.b    "5",0
txt_g_10:       dc.b    "10",0
txt_n_box:      dc.b    "Box",0
txt_n_wedge:    dc.b    "Wedge",0
txt_n_pyramid:  dc.b    "Pyramid",0
txt_n_ball:     dc.b    "Ball",0
txt_n_cylinder: dc.b    "Cylinder",0
txt_n_cone:     dc.b    "Cone",0
txt_n_tube:     dc.b    "Tube",0
txt_n_ring:     dc.b    "Ring",0
txt_n_star:     dc.b    "Star",0
txt_n_spun:     dc.b    "Spun",0
txt_n_deep:     dc.b    "Outline",0
txt_m_letters:  dc.b    "Letters...",0
txt_m_font:     dc.b    "Font",0
txt_m_spin:     dc.b    "Spin a Profile",0
txt_m_depth:    dc.b    "Outline with Depth",0
txt_m_sides:    dc.b    "Sides of Round Ones",0
txt_s_4:        dc.b    "4",0
txt_s_6:        dc.b    "6",0
txt_s_8:        dc.b    "8",0
txt_s_12:       dc.b    "12",0
txt_s_16:       dc.b    "16",0
txt_s_24:       dc.b    "24",0
txt_s_32:       dc.b    "32",0
txt_s_48:       dc.b    "48",0
txt_p_front:    dc.b    "Front",0
txt_p_right:    dc.b    "Right",0
txt_p_above:    dc.b    "Above",0
txt_looks:      dc.b    "Solid",0,"Edges",0,"Lines",0,"Wire",0,0
txt_turn:       dc.b    "Turn",0
txt_four:       dc.b    "Four",0
txt_t_open:     dc.b    "Open an Object",0
txt_t_save:     dc.b    "Save the Object As",0
txt_models:     dc.b    "/examples/models/",0
txt_ask:        dc.b    "Save the changes to this object?",0
txt_ask_buttons: dc.b   "Save|Don't Save|Cancel",0
txt_asknew:     dc.b    "The changes to this object are not saved.",0
txt_asknew_buttons: dc.b "Throw Away|Cancel",0
txt_a_typed:    dc.b    "Typed: ",0
txt_a_letters:  dc.b    "Letters: ",0
txt_a_name:     dc.b    "Its name: ",0
txt_a_row:      dc.b    "How many, and from one to the next: ",0
txt_a_round:    dc.b    "How many, all the way round: ",0
txt_a_depth:    dc.b    "How deep: ",0
txt_h_typed:    dc.b    "10,5,0 moves   <30 turns   *2 larger   =20,10,5 its size",0
txt_h_letters:  dc.b    "Return makes them, Esc does not",0
txt_h_name:     dc.b    "Return names it, Esc does not",0
txt_h_row:      dc.b    "4,12,0,0: four of them, 12 to the right each",0
txt_h_round:    dc.b    "Round 0, as the view pressed last sees it",0
txt_h_deep:     dc.b    "Return makes it, Esc does not",0
txt_h_spin:     dc.b    "Press its points from top to bottom, Shift a round one; Return",0
txt_h_depth:    dc.b    "Press its points all the way round, Shift a round one; Return",0
txt_nova:       dc.b    "Nova",0
txt_00:         dc.b    ",0,0",0
txt_eight:      dc.b    "8",0
txt_typing:     dc.b    "0123456789-.<*=",0
txt_points:     dc.b    " points, ",0
txt_faces:      dc.b    " faces, ",0
txt_objects:    dc.b    " objects",0
txt_chosen:     dc.b    " chosen: ",0
txt_colon:      dc.b    ": ",0
txt_comma:      dc.b    ", ",0
txt_by:         dc.b    " × ",0
txt_moved:      dc.b    "Moved ",0
txt_turned:     dc.b    "Turned ",0
txt_degree:     dc.b    "°",0
txt_degrees:    dc.b    "°  ",0
txt_percent:    dc.b    "%",0
txt_empty:      dc.b    "Nothing yet: Add has shapes",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "It could not be saved",0
txt_many:       dc.b    "Too many: 80 objects are the most",0
txt_far:        dc.b    "Too far out: 320 from 0 is the furthest",0
txt_toomuch:    dc.b    "Too much, or nothing with an inside",0
txt_nofont:     dc.b    "No outline fonts in /system/fonts",0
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
can_at:         ds.l    1                       ; the window's pixels, and bytes a line
can_line:       ds.l    1
msg:            ds.l    1
goal_yaw:       ds.w    1
goal_pitch:     ds.w    1
going:          ds.w    1                       ; on its way to them
turning:        ds.w    1                       ; by itself
; the views
four:           ds.w    1                       ; four of them …
big:            ds.w    1                       ; … or of those only this (P_… + 1)
active:         ds.w    1                       ; the one pressed last
todo:           ds.w    1                       ; those to be drawn, a bit each
drawn_last:     ds.w    1                       ; the one drawn last (P_… + 1)
far_stale:      ds.w    1                       ; points have been moved: look_far
wc:             ds.l    3                       ; what is in the middle of the flat ones
f_zoom:         ds.l    1
cam_mid:        ds.l    3                       ; … and of the camera's
w_seen:         ds.l    2                       ; how far from there they show, when the zoom is 256
cam_r:          ds.l    2
flat_r:         ds.l    2
f_scale:        ds.l    2                       ; a flat one's pixels a hundredth
pn_x:           ds.l    1                       ; where it is in the window (in this order)
pn_y:           ds.l    1
pn_w:           ds.l    1
pn_h:           ds.l    1
ax_u:           ds.l    1                       ; which of x, y, z is across, up, away (in this order)
ax_v:           ds.l    1
ax_w:           ds.l    1
sv_ways:        ds.l    1
sv_zoom:        ds.l    1
sv_panx:        ds.l    1
sv_pany:        ds.l    1
sv_flat:        ds.w    1
; the mouse
doing:          ds.w    1                       ; D_…
held:           ds.w    1
dragged:        ds.w    1                       ; further than a click trembles
cur_pane:       ds.w    1                       ; the view it was pressed in
pressed:        ds.w    1                       ; the object it was pressed on
was_chosen:     ds.w    1                       ; it was that already
shift:          ds.w    1
last_shift:     ds.w    1
grabbed:        ds.w    1                       ; the handle
turn_under:     ds.w    1
behind:         ds.w    1                       ; the views that do not show what it has become, a bit each
next_pane:      ds.w    1
live:           ds.w    1                       ; what is chosen is shown otherwise than doc has it
press_x:        ds.l    1
press_y:        ds.l    1
at_x:           ds.l    1
at_y:           ds.l    1
last_x:         ds.l    1
last_y:         ds.l    1
turned:         ds.l    1
hb_l:           ds.l    1                       ; the box round what is chosen, in the view (in this order)
hb_t:           ds.l    1
hb_r:           ds.l    1
hb_b:           ds.l    1
; a move, a size, a turn
bx_lo:          ds.l    3                       ; (in this order)
bx_hi:          ds.l    3
sb_lo:          ds.l    3
sb_hi:          ds.l    3
lt_m:           ds.l    18
lt_c:           ds.l    6
lt_o:           ds.l    6
lt_t:           ds.l    3
lt_flip:        ds.w    1
turn_a:         ds.l    1
rp_n:           ds.l    1
rp_by:          ds.l    3
rp_round:       ds.w    1
rp_alone:       ds.w    1
nums:           ds.l    4
; the objects
doc:            ds.l    1
doc_len:        ds.l    1
hist_n:         ds.l    1
hist_i:         ds.l    1
hist_bytes:     ds.l    1
hist:           ds.l    (HIST_N+1)*2
im_mem:         ds.l    1
im_objs:        ds.l    1
modified:       ds.w    1
untouched:      ds.w    1                       ; the stone, only there to be looked at
foreign:        ds.w    1                       ; its file is one of CAD-3D's
after_save:     ds.w    1
cur_rgb:        ds.l    1
pal:            ds.l    PAL_N
pal_inks:       ds.b    PAL_N
grid:           ds.l    1
; asked for
asking:         ds.w    1
ask_wide:       ds.l    1                       ; … its box, the widest so far
ask_fresh:      ds.w    1
; what is made
making:         ds.w    1
mk_n:           ds.w    1
mk_closed:      ds.w    1
mk_pane:        ds.w    1
sides:          ds.w    1
font:           ds.w    1
n_fonts:        ds.w    1
font_read:      ds.w    1
gn_full:        ds.w    1
                even
depth:          ds.l    1
font_mem:       ds.l    1
gn_v:           ds.l    1
gn_f:           ds.l    1
gn_nv:          ds.l    1
gn_nf:          ds.l    1
pt_x:           ds.l    1
pt_next:        ds.l    1
pt_n:           ds.l    1
ct_at:          ds.l    1
ct_n:           ds.l    1
nd_n:           ds.l    1
lt_pen:         ds.l    1
cv_x:           ds.l    1
cv_y:           ds.l    1
cv_sx:          ds.l    1                       ; (each with its y after it)
cv_sy:          ds.l    1
cv_ex:          ds.l    1
cv_ey:          ds.l    1
ln_ends:        ds.l    8
mk_pts:         ds.l    MK_MAX*3
nd:             ds.w    ND_MAX*4
ring_at:        ds.l    PT_MAX/8
dir_ent:        ds.b    64
font_names:     ds.b    FONTS_MAX*FONT_NAME
font_labels:    ds.b    FONTS_MAX*FONT_NAME
title:          ds.b    64
words:          ds.b    96
said:           ds.b    128
line:           ds.b    160
line2:          ds.b    PATH+16
ask_buf:        ds.b    ASK_MAX+8
        even
