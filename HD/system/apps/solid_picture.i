; solid_picture.i — a picture of what Solid's camera sees, in full colour (Cmd+Return): round things smooth, the
; lamps with their colours and shadows, a shine, a floor that may mirror the object, something behind it. It is
; shown as it is made, saved as a PNG (24 bits a pixel, or 32 with nothing behind it), or copied for Paint and
; Folio in NovaOS's colours.
;
; How it is made: every pixel is 4 × 4 samples. A band of eight rows at a time the faces are drawn into them, each
; sample keeping which face is nearest. Then each pixel is looked at: the faces in it are lit where they are in it
; (the way from the eye through the middle of their samples, to the face's plane), and mixed by how many of the
; samples they have. A face's corners have the mean of the normals round them that turn less than CREASE from its
; own, so that the light goes evenly over what is round and breaks at an edge. What each lamp sees nearest it is
; drawn first, 1024 × 1024 (the shadows); sixteen places round the point are looked up there, so that a shadow's
; edge is soft. The floor's mirror is the object upside down under it, drawn before it, its faces lit where the
; way from the eye goes when the floor has turned it.
;
; It takes seconds, so it is made a frame or two at a time in EV_TICK, on a stack of its own: pr_go goes on where
; it was, pr_breathe (called all the way) goes back when the time is up.

PR_ROWS         equ     8                       ; a band's rows, and its samples'
PR_SROWS        equ     (4*PR_ROWS)
PR_FRAMES       equ     1                       ; so many frames gone, and most of another: the others' turn
PR_SHOWN        equ     8                       ; … and every eighth time what there is is shown
PR_STACK        equ     16384
MAP             equ     1024                    ; what a lamp sees: its side
PIC_MAX_W       equ     1280
PIC_MAX_H       equ     720
BACKS           equ     7                       ; what may be behind it (backs), and under it
BK_STARS        equ     1
BK_CLEAR        equ     6
FLOORS          equ     4
FL_SHADOW       equ     1
FL_MIRROR       equ     3
SHINES          equ     3
; what is worked out of a face once (singles)
PF_N            equ     0                       ; which way it looks, and n·p of its plane
PF_C            equ     12
PF_U            equ     16                      ; how much of its second corner a point has: U·p + u0 …
PF_V            equ     32                      ; … and of its third
PF_N0           equ     48                      ; its corners' normals: the first, from it to the others
PF_DU           equ     60
PF_DV           equ     72
PF_KIND         equ     84                      ; W  0 flat, 1 smooth, −1 nothing at all (a line, a point)
PF_COLOUR       equ     86                      ; W
PF_NEXT         equ     88                      ; the next in the same band (its number + 1) …
PF_NEXTM        equ     92                      ; … and mirrored
PF_SIZE         equ     96
; a lamp (doubles)
LP_WAY          equ     0                       ; from the object to it, 1 long
LP_GAIN         equ     24                      ; so many of the 32 shades
LP_RGB          equ     32
LP_X            equ     56                      ; where a point is in its map: x, y …
LP_Y            equ     88
LP_Z            equ     120                     ; … and how near it
LP_MAP          equ     152
LP_FLOOR        equ     160                     ; what the floor gets of it: red, green, blue (0: nothing)
LP_FAT          equ     184                     ; … where a row of the floor's pixels begins in its map: x, y, how
LP_FSTEP        equ     208                     ;   near, and a pixel's step
LP_FTAPS        equ     232                     ; … the places round one: 16 × (bytes away.l, so much nearer.l)
LP_FON          equ     360                     ; L  … it shines on it at all
LP_SIZE         equ     368
; its screen: the band's buttons
PC_DONE_X       equ     6
PC_DONE_W       equ     42
PC_SIZE_X       equ     53
PC_SIZE_W       equ     84
PC_BACK_X       equ     142
PC_BACK_W       equ     64
PC_FLOOR_X      equ     211
PC_FLOOR_W      equ     70
PC_SHINE_X      equ     286
PC_SHINE_W      equ     90
PC_SAVE_X       equ     381
PC_SAVE_W       equ     44
PC_COPY_X       equ     430
PC_COPY_W       equ     44

        text

; ── Its screen ───────────────────────────────────────────────────────────────

; Cmd+Return: a picture made, or away from it again
menu_picture:
        tst.w   pic_on
        bne     pic_done
        tst.l   ms_mem
        beq     .nothing
        clr.w   going
        clr.w   doing
        bsr     pic_prepare
        bne.s   .full
        move.w  #1,pic_on
        bsr     pic_new
        jmp     redraw
.nothing:
        move.l  #txt_nopicture,msg
        jsr     beep
        jmp     redraw
.full:  move.l  #txt_nomemory,msg
        jsr     beep
        jmp     redraw

pic_done:
        bsr     pic_leave
        jmp     redraw

; The views again, and its memory given back
pic_leave:
        tst.w   pic_on
        beq.s   .not
        movem.l d0/a0,-(sp)
        clr.w   pic_on
        clr.w   pr_going
        lea     pr_mem,a0
        bsr.s   give_back
        lea     pic_mem,a0
        bsr.s   give_back
        lea     pv_mem,a0
        bsr.s   give_back
        jsr     ticks
        movem.l (sp)+,d0/a0
.not:   rts
; The block whose address is at A0, if there is one
give_back:
        movem.l d0/a0,-(sp)
        move.l  (a0),d0
        beq.s   .none
        clr.l   (a0)
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  movem.l (sp)+,d0/a0
        rts

; What happens while it is shown (D0 the event; D1–D3 as they came)
pic_event:
        cmp.l   #EV_TICK,d0
        beq     pic_tick
        cmp.l   #EV_DRAW,d0
        beq     pic_draw
        cmp.l   #EV_PRESS,d0
        beq     pic_press
        cmp.l   #EV_KEY,d0
        beq     pic_key
        cmp.l   #EV_MENU,d0
        beq.s   .menu
        cmp.l   #EV_DRAG,d0
        beq.s   .none
        cmp.l   #EV_SCROLL,d0
        beq.s   .none
        bsr     pic_leave                       ; (a file, closed, NovaOS makes way: as without it)
        jmp     its_event
.menu:  cmp.w   #M_PICTURE,d1
        beq     pic_done
        cmp.w   #M_PIC_FIRST,d1
        blo.s   .other
        cmp.w   #M_PIC_LAST,d1
        bls     pic_menu
.other: bsr     pic_leave
        jsr     menu_chosen
        or.l    #APP_REDRAW,d0
        move.w  #P_ALL,todo
        rts
.none:  jmp     none

pic_tick:
        tst.w   pr_going
        beq.s   .none
        bsr     pr_go
        tst.w   pr_going
        beq.s   .show
        addq.w  #1,pr_turns
        moveq   #PR_SHOWN-1,d0
        and.w   pr_turns,d0
        bne.s   .none
.show:  bsr     pic_convert
        moveq   #APP_REDRAW,d0
        rts
.none:  jmp     none

pic_key:
        cmp.l   #$E0,d2
        bhs.s   .none
        clr.l   msg
        btst    #3,d3
        bne.s   .command
        cmp.w   #KEY_ESC,d2
        beq     pic_done
        cmp.l   #27,d1
        beq     pic_done
        cmp.l   #'f',d1
        beq     pic_whole
        cmp.l   #'F',d1
        beq     pic_whole
.none:  jmp     none
.command:
        cmp.w   #KEY_RETURN,d2
        beq     pic_done
        cmp.w   #KEY_S,d2
        beq     pic_save
        cmp.w   #KEY_C,d2
        beq     pic_copy
        bsr     pic_leave                       ; (another: as without it)
        jsr     key
        or.l    #APP_REDRAW,d0
        move.w  #P_ALL,todo
        rts

pic_press:
        clr.l   msg
        cmp.l   #BAND_H,d2
        bge     .none
        lea     pic_buttons,a1
.each:  move.w  (a1)+,d0                        ; its left, its width, what it does
        bmi.s   .none
        ext.l   d0
        cmp.l   d0,d1
        blt.s   .next
        add.w   (a1),d0
        cmp.l   d0,d1
        bge.s   .next
        move.l  2(a1),a0
        jmp     (a0)
.next:  addq.l  #6,a1
        bra.s   .each
.none:  jmp     redraw
pic_b_size:
        lea     menu_sizes,a0
        bra.s   pic_popup
pic_b_back:
        lea     menu_backs,a0
        bra.s   pic_popup
pic_b_floor:
        lea     menu_floors,a0
        bra.s   pic_popup
pic_b_shine:
        lea     menu_shines,a0
pic_popup:
        move.l  #APP_POPUP,d0
        rts

; One of its menus' items (D1)
pic_menu:
        clr.l   msg
        cmp.w   #M_WHOLE_SCREEN,d1
        beq     pic_whole
        lea     scene,a0
        cmp.w   #M_SHINE,d1
        bhs.s   .shine
        cmp.w   #M_FLOOR,d1
        bhs.s   .floor
        cmp.w   #M_BACK,d1
        bhs.s   .back
        sub.w   #M_SIZE,d1
        move.w  d1,pic_size
        bra.s   .again
.back:  sub.w   #M_BACK,d1
        move.b  d1,SC_BACK(a0)
        bra.s   .kept
.floor: sub.w   #M_FLOOR,d1
        move.b  d1,SC_FLOOR(a0)
        bra.s   .kept
.shine: sub.w   #M_SHINE,d1
        move.b  d1,SC_SHINE(a0)
.kept:  bsr     scene_keep
.again: jsr     ticks
        bsr     pic_new
        jmp     redraw

; Drawn: the band, the picture as far as it has come, what is to be said
pic_draw:
        movem.l d1-d7/a0-a4,-(sp)
        ext.l   d1
        ext.l   d2
        cmp.l   win_w,d1
        bne.s   .other
        cmp.l   win_h,d2
        beq.s   .same
.other: move.l  d1,win_w                        ; the window is another size: the picture too, if it is to be
        move.l  d2,win_h
        tst.w   pic_size
        bne.s   .fit
        bsr     pic_new
        bra.s   .same
.fit:   bsr     pic_fit
        clr.l   pv_done
        bsr     pic_convert
.same:  clr.w   todo
        moveq   #0,d1                           ; round it: dark
        moveq   #BAND_H,d2
        move.l  win_w,d3
        move.l  win_h,d4
        sub.l   #BAND_H+STATUS_H,d4
        ble.s   .bands
        moveq   #MS_CUBE,d5
        rom     ROM_GFXFILL
        tst.l   pv_mem
        beq.s   .bands
        move.l  pv_mem,a0
        move.l  pv_x,d1
        move.l  pv_y,d2
        move.l  pv_w,d3
        move.l  pv_h,d4
        rom     ROM_GFXPICTURE
.bands: moveq   #0,d1
        moveq   #0,d2
        move.l  win_w,d3
        moveq   #BAND_H-1,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #BAND_H-1,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #LOOK_Y,d2
        moveq   #LOOK_H,d4
        moveq   #0,d5
        lea     txt_done,a0
        moveq   #PC_DONE_X,d1
        moveq   #PC_DONE_W,d3
        rom     ROM_GUIBUTTON
        moveq   #0,d0
        move.w  pic_size,d0
        lea     size_names,a1
        move.l  (a1,d0.l*4),a0
        moveq   #PC_SIZE_X,d1
        moveq   #PC_SIZE_W,d3
        rom     ROM_GUIPOPUP
        moveq   #0,d0
        move.b  scene+SC_BACK,d0
        lea     back_names,a1
        move.l  (a1,d0.l*4),a0
        move.l  #PC_BACK_X,d1
        moveq   #PC_BACK_W,d3
        rom     ROM_GUIPOPUP
        moveq   #0,d0
        move.b  scene+SC_FLOOR,d0
        lea     floor_names,a1
        move.l  (a1,d0.l*4),a0
        move.l  #PC_FLOOR_X,d1
        moveq   #PC_FLOOR_W,d3
        rom     ROM_GUIPOPUP
        moveq   #0,d0
        move.b  scene+SC_SHINE,d0
        lea     shine_names,a1
        move.l  (a1,d0.l*4),a0
        move.l  #PC_SHINE_X,d1
        moveq   #PC_SHINE_W,d3
        rom     ROM_GUIPOPUP
        lea     txt_save,a0
        move.l  #PC_SAVE_X,d1
        moveq   #PC_SAVE_W,d3
        rom     ROM_GUIBUTTON
        lea     txt_copy,a0
        move.l  #PC_COPY_X,d1
        moveq   #PC_COPY_W,d3
        rom     ROM_GUIBUTTON
        ; the line at the bottom: how far it has come, then its size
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
        move.l  msg,d0
        bne.s   .say
        lea     line,a1
        tst.w   pr_going
        beq.s   .ready
        lea     txt_making,a0
        jsr     append
        moveq   #0,d0
        move.w  pr_far,d0
        jsr     put_num
        lea     txt_percent,a0
        jsr     append
        bra.s   .lined
.ready: move.l  pic_w,d0
        jsr     put_num
        lea     txt_by,a0
        jsr     append
        move.l  pic_h,d0
        jsr     put_num
        lea     txt_ready,a0
        jsr     append
.lined: clr.b   (a1)
        move.l  #line,d0
.say:   move.l  d0,a0
        moveq   #8,d1
        move.l  win_h,d2
        sub.l   #STATUS_H-4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d7/a0-a4
        jmp     none

; ── Begun ────────────────────────────────────────────────────────────────────

; The memory for what is worked out once, and the lamps as they are → Z set, or clear: no memory
pic_prepare:
        movem.l d0-d7/a0-a6,-(sp)
        clr.w   pr_ready
        move.l  ms_nf,d1                        ; a face: what is worked out, its corners' angles, its places
        mulu.l  #PF_SIZE+16+12,d1               ;   in the list of those round a point
        move.l  ms_nv,d0                        ; a point: where it is seen, twice; where its list begins
        mulu.l  #MS_PT+MS_PT+4,d0
        add.l   d0,d1
        moveq   #0,d0
        move.w  light_there+(9*8)+8,d0          ; a lamp: its map (and what clearing it may go past its end)
        moveq   #10+10+2-16,d2
        lsl.l   d2,d0
        swap    d0
        add.l   d0,d1
        add.l   #1024,d1
        move.l  d1,d6
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,pr_mem
        beq     .none
        add.l   #15,d0
        and.l   #-16,d0
        move.l  d0,pr_faces_at
        move.l  ms_nf,d1
        mulu.l  #PF_SIZE,d1
        add.l   d1,d0
        move.l  d0,pr_angles
        move.l  ms_nf,d1
        lsl.l   #4,d1
        add.l   d1,d0
        move.l  d0,pr_points
        move.l  ms_nv,d1
        lsl.l   #4,d1
        add.l   d1,d0
        move.l  d0,pr_pointsm
        add.l   d1,d0
        move.l  d0,pr_round
        move.l  ms_nf,d1
        mulu.l  #12,d1
        add.l   d1,d0
        move.l  d0,pr_first
        move.l  ms_nv,d1
        addq.l  #1,d1
        lsl.l   #2,d1
        add.l   d1,d0
        add.l   #127,d0
        and.l   #-128,d0
        move.l  d0,pr_maps
        ; where the objects are: their middle, how far they reach, the floor
        movem.l ms_mid,d0-d4                    ; (and ms_radius)
        movem.l d0-d4,-(sp)
        jsr     ms_measure
        movem.l ms_mid,d0-d2
        movem.l d0-d2,pr_mid
        fmove.d ms_radius,fp0
        fcmp.l  #1,fp0
        fbge    .wide
        fmove.l #1,fp0
.wide:  fmove.d fp0,pr_radius
        fmul.x  fp0,fp0                         ; (how the floor fades: 1 / 20 of its square)
        fmul.l  #20,fp0
        fmove.l #1,fp1
        fdiv.x  fp0,fp1
        fmove.d fp1,pr_fade
        movem.l (sp)+,d0-d4
        movem.l d0-d4,ms_mid
        move.w  ms_low+4,d0
        fmove.w d0,fp0
        fmove.d fp0,pr_floor
        ; a tile of its floor: 1, 2, 5, 10 … a third of that at least
        moveq   #100,d1
        fmove.d pr_radius,fp0
        fdiv.l  #3,fp0
        fmove.l fp0,d0
        moveq   #0,d2
.tile:  cmp.l   d0,d1
        bhs.s   .tiled
        add.l   d1,d1
        addq.l  #1,d2
        cmp.l   #2,d2                           ; (4 → 5, 10 → 10)
        bne.s   .third
        lsr.l   #2,d1
        mulu.l  #5,d1
.third: cmp.l   #3,d2
        bne.s   .tile
        moveq   #0,d2
        bra.s   .tile
.tiled: fmove.l #1,fp0
        fdiv.l  d1,fp0
        fmove.d fp0,pr_tile
        ; the colours
        move.l  doc,a0
        moveq   #0,d7
        move.w  8(a0),d7
        lea     32(a0),a0
        lea     pr_colours,a1
        bra.s   .cnext
.colour:
        move.l  (a0)+,d0
        lsl.l   #8,d0
        moveq   #2,d2
.gun:   rol.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        fmove.l d1,fp0
        fmove.s fp0,(a1)+
        dbf     d2,.gun
.cnext: dbf     d7,.colour
        bsr     pr_lamps_make
        moveq   #0,d0
        bra.s   .done
.none:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d7/a0-a6               ; (the flags kept)
        rts

; The lamps that are lit, as the object sees them, and how their maps lie
pr_lamps_make:
        jsr     camera_turn                     ; (ms_light: the scene's, turned)
        lea     pr_lamps,a4
        lea     ms_light,a3
        moveq   #0,d7
        fmove.l #MAP/2-12,fp7                   ; so many of a map's points a hundredth
        fdiv.d  pr_radius,fp7
        fmove.d fp7,pr_mapscale
        fmove.d nearest,fp6
        fdiv.d  pr_radius,fp6
        fdiv.x  fp7,fp6
        fdiv.x  fp7,fp6
        fneg.x  fp6,fp6
        fmove.d fp6,pr_mapslope
.lamp:  cmp.w   light_there+(9*8)+8,d7
        bhs     .done
        fmove.w (a3)+,fp0
        fmove.w (a3)+,fp1
        fmove.w (a3)+,fp2
        addq.l  #2,a3
        bsr     v3_unit
        fmove.d fp0,LP_WAY(a4)
        fmove.d fp1,LP_WAY+8(a4)
        fmove.d fp2,LP_WAY+16(a4)
        lea     lamp_of,a0
        move.w  (a0,d7.w*2),d0
        ext.l   d0
        lea     scene+SC_LAMPS,a0
        move.b  3(a0,d0.l*4),d1
        and.l   #$7F,d1
        fmove.l d1,fp3
        fmul.d  a_shade,fp3
        fmove.d fp3,LP_GAIN(a4)
        bsr     lamp_colour
        lea     lamp_rgb,a0
        move.l  (a0,d0.l*4),d0
        lsl.l   #8,d0
        lea     LP_RGB(a4),a0
        moveq   #2,d2
.gun:   rol.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        fmove.l d1,fp3
        fdiv.l  #255,fp3
        fmove.d fp3,(a0)+
        dbf     d2,.gun
        ; across it: x × the lamp's way (or, for one above, y ×), then what is across both
        lea     LP_WAY(a4),a1
        lea     v3_z,a0
        fmove.d LP_WAY+16(a4),fp3
        fabs.x  fp3,fp3
        fcmp.d  nearly,fp3
        fblt    .axis
        lea     v3_x,a0
.axis:  lea     v3_a,a2
        bsr     v3_cross
        fmove.d (a2),fp0
        fmove.d 8(a2),fp1
        fmove.d 16(a2),fp2
        bsr     v3_unit
        fmove.d fp0,(a2)
        fmove.d fp1,8(a2)
        fmove.d fp2,16(a2)
        move.l  a1,a0                           ; (the lamp's way × it)
        move.l  a2,a1
        lea     v3_b,a2
        bsr     v3_cross
        fmove.d pr_mapscale,fp7
        lea     v3_a,a0
        lea     LP_X(a4),a1
        fmove.l #MAP/2,fp6
        bsr.s   .way
        lea     v3_b,a0
        lea     LP_Y(a4),a1
        bsr.s   .way
        lea     LP_WAY(a4),a0
        lea     LP_Z(a4),a1
        fmove.d nearest,fp7
        fdiv.d  pr_radius,fp7
        fmove.d nearest,fp6
        fmul.d  middle_near,fp6
        bsr.s   .way
        moveq   #0,d0
        move.w  d7,d0
        moveq   #10+10+2-16,d1
        lsl.l   d1,d0
        swap    d0
        add.l   pr_maps,d0
        move.l  d0,LP_MAP(a4)
        lea     LP_SIZE(a4),a4
        addq.w  #1,d7
        bra     .lamp
.done:  move.w  d7,pr_lit
        moveq   #0,d0
        move.b  scene+SC_BASE,d0
        fmove.l d0,fp0
        fmul.d  a_base,fp0
        fmove.d fp0,pr_base
        rts
.way:   fmove.x fp6,fp5                         ; the axis A0, FP7 times as long, and what makes the middle FP6 → A1
        lea     pr_mid,a2
        moveq   #2,d1
.each:  fmove.d (a0)+,fp3
        fmul.x  fp7,fp3
        fmove.d fp3,(a1)+
        fmul.l  (a2)+,fp3
        fsub.x  fp3,fp5
        dbf     d1,.each
        fmove.d fp5,(a1)+
        rts

; A0 × A1 → A2 (three doubles each)
v3_cross:
        fmove.d 8(a0),fp0
        fmul.d  16(a1),fp0
        fmove.d 16(a0),fp1
        fmul.d  8(a1),fp1
        fsub.x  fp1,fp0
        fmove.d 16(a0),fp1
        fmul.d  (a1),fp1
        fmove.d (a0),fp2
        fmul.d  16(a1),fp2
        fsub.x  fp2,fp1
        fmove.d (a0),fp2
        fmul.d  8(a1),fp2
        fmove.d 8(a0),fp3
        fmul.d  (a1),fp3
        fsub.x  fp3,fp2
        fmove.d fp0,(a2)
        fmove.d fp1,8(a2)
        fmove.d fp2,16(a2)
        rts
; A0 · A1 → FP0 (FP1 lost)
v3_dot: fmove.d (a0),fp0
        fmul.d  (a1),fp0
        fmove.d 8(a0),fp1
        fmul.d  8(a1),fp1
        fadd.x  fp1,fp0
        fmove.d 16(a0),fp1
        fmul.d  16(a1),fp1
        fadd.x  fp1,fp0
        rts
; FP0, FP1, FP2 made 1 long (nothing stays nothing; FP3, FP4 lost)
v3_unit:
        fmove.x fp0,fp3
        fmul.x  fp3,fp3
        fmove.x fp1,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        ftst.x  fp3
        fbeq    .nothing
        fsqrt.x fp3,fp3
        fmove.l #1,fp4
        fdiv.x  fp3,fp4
        fmul.x  fp4,fp0
        fmul.x  fp4,fp1
        fmul.x  fp4,fp2
.nothing:
        rts

; The picture made from the beginning, in the size chosen
pic_new:
        movem.l d0-d7/a0-a6,-(sp)
        clr.w   pr_going
        lea     pic_mem,a0
        bsr     give_back
        moveq   #0,d0
        move.w  pic_size,d0
        lea     sizes,a0
        moveq   #0,d2
        move.w  (a0,d0.l*4),d2
        moveq   #0,d3
        move.w  2(a0,d0.l*4),d3
        tst.w   d2
        bne.s   .sized
        move.l  win_w,d2                        ; as large as there is room for it here
        move.l  win_h,d3
        sub.l   #BAND_H+STATUS_H,d3
        cmp.l   #PIC_MAX_W,d2
        ble.s   .wide
        move.l  #PIC_MAX_W,d2
.wide:  cmp.l   #PIC_MAX_H,d3
        ble.s   .high
        move.l  #PIC_MAX_H,d3
.high:  moveq   #16,d0
        cmp.l   d0,d2
        bge.s   .least
        move.l  d0,d2
.least: cmp.l   d0,d3
        bge.s   .sized
        move.l  d0,d3
.sized: move.l  d2,pic_w
        move.l  d3,pic_h
        clr.l   pr_rows
        clr.l   pv_done
        clr.w   pr_far
        move.l  d2,d1                           ; its pixels (red, green, blue, how much of it is there); a
        mulu.l  d3,d1                           ;   band's samples; where each band's faces begin, twice
        lsl.l   #2,d1
        move.l  d2,d0
        mulu.l  #4*8*PR_SROWS,d0
        add.l   d0,d1
        move.l  d3,d0
        add.l   #512+32,d0
        add.l   d0,d1
        moveq   #1,d2
        rom     ROM_MEMALLOC
        move.l  d0,pic_mem
        beq.s   .none
        add.l   #15,d0
        and.l   #-16,d0
        move.l  d0,pic_rgb
        move.l  pic_w,d1
        mulu.l  pic_h,d1
        lsl.l   #2,d1
        add.l   d1,d0
        move.l  d0,pr_heads
        move.l  pic_h,d1
        lsr.l   #3,d1
        addq.l  #2,d1
        lsl.l   #2,d1
        add.l   d1,d0
        move.l  d0,pr_headsm
        add.l   d1,d0
        add.l   #15,d0
        and.l   #-16,d0
        move.l  d0,pr_samples
        bsr     pic_fit
        bsr     pic_draft
        ; its stack: from pr_run on
        lea     pr_stack+PR_STACK,a0
        move.l  #pr_run,-(a0)
        moveq   #15+24-1,d0                     ; (the registers, FP0–FP7)
.zero:  clr.l   -(a0)
        dbf     d0,.zero
        move.l  a0,pr_sp
        move.w  #1,pr_going
        bra.s   .done
.none:  move.l  #txt_nomemory,msg
        jsr     beep
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; Where in the window it is shown, and how large: as it is, or if it is larger, all of it
pic_fit:
        movem.l d0-d4/a0,-(sp)
        lea     pv_mem,a0
        bsr     give_back
        move.l  win_w,d3
        move.l  win_h,d4
        sub.l   #BAND_H+STATUS_H,d4
        ble     .done
        move.l  pic_w,d1
        move.l  pic_h,d2
        cmp.l   d3,d1
        bgt.s   .less
        cmp.l   d4,d2
        ble.s   .sized
.less:  move.l  d3,d0                           ; as wide as there is room for, or as high
        mulu.l  pic_h,d0
        divu.l  pic_w,d0
        move.l  d3,d1
        move.l  d0,d2
        cmp.l   d4,d0
        ble.s   .sized
        move.l  d4,d1
        mulu.l  pic_w,d1
        divu.l  pic_h,d1
        move.l  d4,d2
.sized: tst.l   d1
        beq.s   .done
        tst.l   d2
        beq.s   .done
        move.l  d1,pv_w
        move.l  d2,pv_h
        sub.l   d1,d3
        asr.l   #1,d3
        move.l  d3,pv_x
        sub.l   d2,d4
        asr.l   #1,d4
        add.l   #BAND_H,d4
        move.l  d4,pv_y
        mulu.l  d2,d1
        addq.l  #4,d1
        moveq   #1,d2
        rom     ROM_MEMALLOC
        move.l  d0,pv_mem
        beq.s   .done
        move.l  d0,a0                           ; (dark, until something is there)
        lsr.l   #2,d1
.dark:  move.l  #MS_CUBE*$01010101,(a0)+
        subq.l  #1,d1
        bne.s   .dark
.done:  movem.l (sp)+,d0-d4/a0
        rts

; Until it is made: as the view shows it
pic_draft:
        movem.l d0-d7/a0-a6,-(sp)
        tst.l   pv_mem
        beq.s   .done
        bsr     pic_camera
        move.l  pv_w,d1
        move.l  pv_h,d2
        jsr     ms_size
        tst.l   d0
        bne.s   .out
        move.l  pv_w,d0
        move.l  pv_h,d1
        bsr     pic_pan
        move.l  pv_mem,a0
        move.l  pv_w,d1
        clr.l   ms_under
        move.w  #1,ms_unmarked
        move.w  #1,ms_whole
        jsr     ms_draw
        clr.w   ms_unmarked
.out:   jsr     pane_unset
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; mesh.s's numbers as the camera has them, until pane_unset; and D0 × D1 pixels of what its view shows: moved as
; far in them
pic_camera:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #P_CAMERA,d7
        jsr     pane_set
        movem.l (sp)+,d0-d7/a0-a6
        rts
pic_pan:
        movem.l d0-d3,-(sp)
        cmp.l   d1,d0
        ble.s   .less
        move.l  d1,d0
.less:  move.l  pn_w,d2
        cmp.l   pn_h,d2
        ble.s   .view
        move.l  pn_h,d2
.view:  tst.l   d2
        ble.s   .none
        fmove.l d0,fp0
        fdiv.l  d2,fp0
        fmove.x fp0,fp1
        fmul.l  ms_panx,fp0
        fmove.l fp0,ms_panx
        fmul.l  ms_pany,fp1
        fmove.l fp1,ms_pany
.none:  movem.l (sp)+,d0-d3
        rts

; ── A little at a time ───────────────────────────────────────────────────────

; Goes on with it
pr_go:  movem.l d0-d7/a0-a6,-(sp)
        move.w  VID+VID_BEAM,pr_beam
        move.w  #PR_FRAMES,pr_left
        move.w  VID+VID_HEIGHT,d0               ; (so that NovaOS is ready before the next frame)
        mulu.w  #3,d0
        lsr.l   #2,d0
        move.w  d0,pr_until
        move.l  sp,pr_main
        move.l  pr_sp,sp
        fmovem.x (sp)+,fp0-fp7
        movem.l (sp)+,d0-d7/a0-a6
        rts

; Called by it all the way: back when the time is up (all registers kept, not the flags)
pr_breathe:
        movem.l d0-d1,-(sp)
        move.w  pr_beam,d1
        move.w  VID+VID_BEAM,d0
        move.w  d0,pr_beam
        cmp.w   d1,d0
        bhs.s   .same
        subq.w  #1,pr_left
        bmi.s   .back
.same:  tst.w   pr_left
        bgt.s   .on
        cmp.w   pr_until,d0
        bhs.s   .back
.on:    movem.l (sp)+,d0-d1
        rts
.back:  movem.l (sp)+,d0-d1
        movem.l d0-d7/a0-a6,-(sp)
        fmovem.x fp0-fp7,-(sp)
        move.l  sp,pr_sp
        move.l  pr_main,sp
        movem.l (sp)+,d0-d7/a0-a6
        rts

; All of it, from the beginning to the end
pr_run: tst.w   pr_ready
        bne.s   .ready
        bsr     pr_planes
        bsr     pr_corners
        bsr     pr_shadows
        move.w  #1,pr_ready
.ready: bsr     pr_look
        bsr     pr_floor_make
        bsr     pr_bands
        clr.w   pr_going
        move.l  pr_main,sp
        movem.l (sp)+,d0-d7/a0-a6
        rts

; D0 of D1 done of a part that is D2 % of it all, from D3 % on
pr_percent:
        movem.l d0-d3,-(sp)
        mulu.l  d2,d0
        divu.l  d1,d0
        add.l   d3,d0
        move.w  d0,pr_far
        movem.l (sp)+,d0-d3
        rts

; ── Once: planes, corners, shadows ───────────────────────────────────────────

; Each face's plane, how a point's share of its corners is found, and its corners' angles
pr_planes:
        move.l  ms_faces,a4
        move.l  pr_faces_at,a5
        move.l  pr_angles,a6
        moveq   #0,d7
.face:  move.l  ms_verts,a3
        moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a0
        moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a1
        moveq   #0,d0
        move.w  (a4)+,d0
        mulu.l  #6,d0
        lea     (a3,d0.l),a2
        move.w  (a4)+,d0
        and.w   #255,d0
        move.w  d0,PF_COLOUR(a5)
        clr.w   PF_KIND(a5)
        lea     fc_1,a3                         ; from the first corner to the second, to the third, between them
        moveq   #2,d1
.axis:  fmove.w (a0)+,fp0
        fmove.d fp0,fc_p-fc_1(a3)
        fmove.w (a1)+,fp1
        fmove.w (a2)+,fp2
        fmove.x fp2,fp3
        fsub.x  fp1,fp3
        fmove.d fp3,fc_3-fc_1(a3)
        fsub.x  fp0,fp1
        fsub.x  fp0,fp2
        fmove.d fp2,fc_2-fc_1(a3)
        fmove.d fp1,(a3)+
        dbf     d1,.axis
        lea     fc_1,a0
        lea     fc_2,a1
        lea     fc_n,a2
        bsr     v3_cross
        move.l  a2,a0
        move.l  a2,a1
        bsr     v3_dot
        ftst.x  fp0
        fbgt    .some
        move.w  #-1,PF_KIND(a5)
        bra     .next
.some:  fmove.x fp0,fp7
        fmove.l #1,fp6
        fdiv.x  fp7,fp6                         ; FP6 1 / its square
        fsqrt.x fp7,fp7
        fmul.x  fp6,fp7                         ; FP7 1 / its length
        lea     fc_n,a0
        lea     fc_p,a1
        bsr     v3_dot
        fmul.x  fp7,fp0
        fmove.s fp0,PF_C(a5)
        fmove.x fp7,fp0
        fmul.d  fc_n,fp0
        fmove.s fp0,PF_N(a5)
        fmove.x fp7,fp0
        fmul.d  fc_n+8,fp0
        fmove.s fp0,PF_N+4(a5)
        fmove.x fp7,fp0
        fmul.d  fc_n+16,fp0
        fmove.s fp0,PF_N+8(a5)
        lea     fc_2,a0                         ; U = (e2 × N) / N²
        lea     fc_n,a1
        lea     PF_U(a5),a3
        bsr     .share
        lea     fc_n,a0                         ; V = (N × e1) / N²
        lea     fc_1,a1
        lea     PF_V(a5),a3
        bsr     .share
        lea     fc_1,a0                         ; the angles: at the first corner …
        move.l  a0,a1
        bsr     v3_dot
        fmove.x fp0,fp5
        lea     fc_2,a1
        move.l  a1,a0
        bsr     v3_dot
        fmul.x  fp5,fp0
        fmove.x fp0,fp6
        lea     fc_1,a0
        bsr     v3_dot
        bsr.s   .angle
        fmove.x fp0,fp7
        fmove.s fp0,(a6)
        lea     fc_3,a0                         ; … at the second …
        move.l  a0,a1
        bsr     v3_dot
        fmul.x  fp5,fp0
        fmove.x fp0,fp6
        lea     fc_1,a1
        bsr     v3_dot
        fneg.x  fp0,fp0
        bsr.s   .angle
        fmove.s fp0,4(a6)
        fadd.x  fp0,fp7                         ; … and what is left
        fmove.d half_turn,fp0
        fsub.x  fp7,fp0
        fmove.s fp0,8(a6)
.next:  lea     PF_SIZE(a5),a5
        lea     16(a6),a6
        bsr     pr_breathe
        addq.l  #1,d7
        cmp.l   ms_nf,d7
        blo     .face
        rts
.angle: fsqrt.x fp6,fp6                         ; FP0 / √FP6 → the angle with that cosine
        fdiv.x  fp6,fp0
        fcmp.l  #1,fp0
        fble    .least
        fmove.l #1,fp0
.least: fcmp.l  #-1,fp0
        fbge    .cosine
        fmove.l #-1,fp0
.cosine:
        facos.x fp0,fp0
        rts
.share: lea     v3_a,a2                         ; A0 × A1 · FP6 → A3, and what makes it 0 at the first corner
        bsr     v3_cross
        fmove.l #0,fp5
        lea     fc_p,a0
        moveq   #2,d1
.each:  fmove.d (a2)+,fp0
        fmul.x  fp6,fp0
        fmove.s fp0,(a3)+
        fmul.d  (a0)+,fp0
        fsub.x  fp0,fp5
        dbf     d1,.each
        fmove.s fp5,(a3)+
        rts

; Each corner's normal: that of the faces round its point that turn less than CREASE from its own face, each as
; much as its angle there
pr_corners:
        move.l  pr_first,a0                     ; how many there are at each point …
        move.l  ms_nv,d0
.zero:  clr.l   (a0)+
        subq.l  #1,d0
        bpl.s   .zero
        move.l  pr_first,a0
        move.l  ms_faces,a1
        move.l  ms_nf,d7
.count: moveq   #2,d1
.cnt:   moveq   #0,d0
        move.w  (a1)+,d0
        addq.l  #1,(a0,d0.l*4)
        dbf     d1,.cnt
        addq.l  #2,a1
        subq.l  #1,d7
        bne.s   .count
        moveq   #0,d0                           ; … where each one's end …
        move.l  ms_nv,d7
.sum:   add.l   (a0),d0
        move.l  d0,(a0)+
        subq.l  #1,d7
        bpl.s   .sum
        bsr     pr_breathe
        move.l  pr_first,a0                     ; … and, from the last to the first, which they are
        move.l  pr_round,a2
        move.l  ms_nf,d7
        subq.l  #1,d7
.place: move.l  ms_faces,a1
        lea     (a1,d7.l*8),a1
        moveq   #0,d1
.put:   moveq   #0,d0
        move.w  (a1)+,d0
        subq.l  #1,(a0,d0.l*4)
        move.l  (a0,d0.l*4),d2
        move.l  d7,d3
        lsl.l   #2,d3
        add.l   d1,d3
        move.l  d3,(a2,d2.l*4)
        addq.l  #1,d1
        cmp.l   #3,d1
        bne.s   .put
        subq.l  #1,d7
        bpl.s   .place
        bsr     pr_breathe
        ; each face's three
        move.l  ms_faces,a4
        move.l  pr_faces_at,a5
        moveq   #0,d7
.face:  tst.w   PF_KIND(a5)
        bmi     .next
        moveq   #0,d6                           ; D6 one of them is not its own
        lea     fc_1,a3
        moveq   #2,d5
.corner:
        moveq   #0,d0
        move.w  (a4)+,d0
        move.l  pr_first,a0
        lea     (a0,d0.l*4),a0
        move.l  (a0)+,d1
        move.l  (a0),d2
        sub.l   d1,d2                           ; D2 how many, A2 which
        move.l  pr_round,a2
        lea     (a2,d1.l*4),a2
        fmove.l #0,fp0
        fmove.x fp0,fp1
        fmove.x fp0,fp2
        moveq   #0,d4
.round: move.l  (a2)+,d0
        move.l  d0,d1
        lsr.l   #2,d1
        mulu.l  #PF_SIZE,d1
        add.l   pr_faces_at,d1
        move.l  d1,a0
        tst.w   PF_KIND(a0)
        bmi.s   .rnext
        fmove.s PF_N(a0),fp3
        fmove.s PF_N+4(a0),fp4
        fmove.s PF_N+8(a0),fp5
        fmove.s PF_N(a5),fp6
        fmul.x  fp3,fp6
        fmove.s PF_N+4(a5),fp7
        fmul.x  fp4,fp7
        fadd.x  fp7,fp6
        fmove.s PF_N+8(a5),fp7
        fmul.x  fp5,fp7
        fadd.x  fp7,fp6
        fcmp.d  crease,fp6
        fblt    .rnext
        fcmp.d  same_way,fp6
        fbgt    .same
        moveq   #1,d4
.same:  move.l  pr_angles,a0
        fmove.s (a0,d0.l*4),fp6
        fmul.x  fp6,fp3
        fmul.x  fp6,fp4
        fmul.x  fp6,fp5
        fadd.x  fp3,fp0
        fadd.x  fp4,fp1
        fadd.x  fp5,fp2
.rnext: subq.l  #1,d2
        bne     .round
        or.w    d4,d6
        tst.w   d4
        bne.s   .mean
        fmove.s PF_N(a5),fp0
        fmove.s PF_N+4(a5),fp1
        fmove.s PF_N+8(a5),fp2
        bra.s   .set
.mean:  bsr     v3_unit
.set:   fmove.d fp0,(a3)+
        fmove.d fp1,(a3)+
        fmove.d fp2,(a3)+
        dbf     d5,.corner
        addq.l  #2,a4
        tst.w   d6
        beq.s   .flat
        move.w  #1,PF_KIND(a5)
        lea     fc_1,a0
        lea     PF_N0(a5),a1
        moveq   #2,d1
.axis:  fmove.d (a0),fp0
        fmove.s fp0,(a1)
        fmove.d 24(a0),fp1
        fsub.x  fp0,fp1
        fmove.s fp1,PF_DU-PF_N0(a1)
        fmove.d 48(a0),fp1
        fsub.x  fp0,fp1
        fmove.s fp1,PF_DV-PF_N0(a1)
        addq.l  #8,a0
        addq.l  #4,a1
        dbf     d1,.axis
        bra.s   .flat
.next:  addq.l  #8,a4
.flat:  lea     PF_SIZE(a5),a5
        bsr     pr_breathe
        addq.l  #1,d7
        cmp.l   ms_nf,d7
        blo     .face
        rts

; What each lamp sees nearest it
pr_shadows:
        moveq   #0,d7
.lamp:  cmp.w   pr_lit,d7
        bhs     .done
        move.w  d7,d0
        mulu.w  #LP_SIZE,d0
        lea     pr_lamps,a4
        add.l   d0,a4
        move.l  LP_MAP(a4),a0                   ; nothing yet
        add.l   #MAP*MAP*4+64,a0
        move.l  #(MAP*MAP*4+64)/96+1,d0
        bsr     pr_clear
        move.l  ms_verts,a0                     ; the points as it sees them
        move.l  pr_points,a1
        move.l  ms_nv,d6
.point: fmove.w (a0)+,fp0
        fmove.w (a0)+,fp1
        fmove.w (a0)+,fp2
        lea     LP_X(a4),a2
        bsr     .where
        fmul.l  #16,fp3
        fmove.l fp3,(a1)+
        bsr     .where
        fmul.l  #16,fp3
        fmove.l fp3,(a1)+
        bsr     .where
        fmove.l fp3,(a1)+
        addq.l  #4,a1
        bsr     pr_breathe
        subq.l  #1,d6
        bne.s   .point
        move.l  LP_MAP(a4),pf_at
        move.l  #MAP*4,pf_line
        move.l  #MAP,pf_w
        clr.l   pf_r0
        move.l  #MAP,pf_r1
        move.w  #1,pf_near_only
        moveq   #0,d6
.face:  move.l  d6,d0
        move.l  pr_points,a3
        bsr     pr_face_points
        movem.l d6-d7,-(sp)
        bsr     pr_fill
        movem.l (sp)+,d6-d7
        bsr     pr_breathe
        addq.l  #1,d6
        cmp.l   ms_nf,d6
        blo.s   .face
        addq.w  #1,d7
        moveq   #0,d0
        move.w  d7,d0
        moveq   #0,d1
        move.w  pr_lit,d1
        moveq   #18,d2
        moveq   #2,d3
        bsr     pr_percent
        bra     .lamp
.done:  rts
.where: fmove.d (a2)+,fp3
        fmul.x  fp0,fp3
        fmove.d (a2)+,fp4
        fmul.x  fp1,fp4
        fadd.x  fp4,fp3
        fmove.d (a2)+,fp4
        fmul.x  fp2,fp4
        fadd.x  fp4,fp3
        fadd.d  (a2)+,fp3
        rts

; D0 × 96 bytes before A0 made 0, 24 longs at a time (A0 ends at their first)
pr_clear:
        fmove.l #0,fp0
        fmove.x fp0,fp1
        fmove.x fp0,fp2
        fmove.x fp0,fp3
        fmove.x fp0,fp4
        fmove.x fp0,fp5
        fmove.x fp0,fp6
        fmove.x fp0,fp7
.some:  move.l  #512,d1
        cmp.l   d0,d1
        bls.s   .each
        move.l  d0,d1
.each:  sub.l   d1,d0
.clear: fmovem.x fp0-fp7,-(a0)
        subq.l  #1,d1
        bne.s   .clear
        bsr     pr_breathe
        tst.l   d0
        bne.s   .some
        rts

; Face D0's corners among the points A3 → A0, A1, A2
pr_face_points:
        move.l  ms_faces,a2
        lea     (a2,d0.l*8),a2
        moveq   #0,d0
        move.w  (a2)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a0
        moveq   #0,d0
        move.w  (a2)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a1
        moveq   #0,d0
        move.w  (a2)+,d0
        lsl.l   #4,d0
        lea     (a3,d0.l),a2
        rts

; ── A face drawn into samples ────────────────────────────────────────────────

; The face of the corners A0, A1, A2 (x, y in sixteenths of a sample, how near) into the rows pf_r0 … pf_r1 at
; pf_at, pf_w wide: how near it is and D6, its number, where it is nearer than what is there; with pf_near_only
; how near alone, a long each. (Places are kept in 4096ths, so that something many times as large as the picture
; may be drawn.) D0–D7, A0–A2, A5, A6 and FP0–FP7 are lost
pr_fill:
        move.l  4(a0),d0                        ; from the top corner down
        move.l  4(a1),d1
        move.l  4(a2),d2
        cmp.l   d0,d1
        bge.s   .s1
        exg     a0,a1
        exg     d0,d1
.s1:    cmp.l   d1,d2
        bge.s   .s2
        exg     a1,a2
        exg     d1,d2
        cmp.l   d0,d1
        bge.s   .s2
        exg     a0,a1
        exg     d0,d1
.s2:    move.l  d0,d3                           ; its rows here: D3 the first, D4 past the last
        addq.l  #7,d3
        asr.l   #4,d3
        cmp.l   pf_r0,d3
        bge.s   .top
        move.l  pf_r0,d3
.top:   move.l  d2,d4
        addq.l  #7,d4
        asr.l   #4,d4
        cmp.l   pf_r1,d4
        ble.s   .bottom
        move.l  pf_r1,d4
.bottom:
        cmp.l   d3,d4
        ble     .none
        move.l  pf_w,d5                         ; all of it to one side: nothing
        lsl.l   #4,d5
        cmp.l   (a0),d5
        bgt.s   .right
        cmp.l   (a1),d5
        bgt.s   .right
        cmp.l   (a2),d5
        ble     .none
.right: tst.l   (a0)
        bpl.s   .left
        tst.l   (a1)
        bpl.s   .left
        tst.l   (a2)
        bmi     .none
.left:  move.l  d3,pf_row
        move.l  d4,pf_last
        move.l  d1,d5                           ; past the last above the middle corner
        addq.l  #7,d5
        asr.l   #4,d5
        cmp.l   d3,d5
        bge.s   .low
        move.l  d3,d5
.low:   cmp.l   d4,d5
        ble.s   .high
        move.l  d4,d5
.high:  move.l  d5,pf_split
        fmove.l (a1),fp0                        ; from the top corner to the others: FP0, FP1; FP2, FP3
        fsub.l  (a0),fp0
        sub.l   d0,d1
        fmove.l d1,fp1
        fmove.l (a2),fp2
        fsub.l  (a0),fp2
        sub.l   d0,d2
        fmove.l d2,fp3
        fmove.x fp0,fp4                         ; twice its area: more than 0, its long side is at the left
        fmul.x  fp3,fp4
        fmove.x fp1,fp5
        fmul.x  fp2,fp5
        fsub.x  fp5,fp4
        ftst.x  fp4
        fbeq    .none
        sf      pf_swap
        fbgt    .side
        st      pf_swap
.side:  fmove.d sixteen,fp7
        fdiv.x  fp4,fp7
        fmove.x fp2,fp4                         ; how x goes along the long side, and the upper short one
        fdiv.x  fp3,fp4
        fmove.x fp0,fp5
        tst.l   d1
        beq.s   .level
        fdiv.x  fp1,fp5
.level: fmove.d fp5,pf_slope
        ; the long side at the first row
        move.l  d3,d5
        lsl.l   #4,d5
        addq.l  #8,d5
        sub.l   d0,d5                           ; D5 from the top corner down to that row's middle
        fmove.x fp4,fp5
        fmul.l  d5,fp5
        fadd.l  (a0),fp5
        fmul.d  to_4096,fp5
        fmove.l fp5,d5
        move.l  d5,a5
        fmul.d  a_row,fp4
        fmove.l fp4,pf_long
        ; how much nearer a sample to the right is (D5), and one down
        fmove.l 8(a1),fp5
        fsub.l  8(a0),fp5
        fmove.l 8(a2),fp6
        fsub.l  8(a0),fp6
        fmul.x  fp5,fp3
        fmul.x  fp6,fp1
        fsub.x  fp1,fp3
        fmul.x  fp7,fp3
        fmul.x  fp6,fp0
        fmul.x  fp5,fp2
        fsub.x  fp2,fp0
        fmul.x  fp7,fp0
        fmove.l fp3,d5
        fmove.l fp0,d4
        move.l  d4,pf_down
        move.l  (a0),d1                         ; at the top corner's sample; from it to the left side at the first
        moveq   #15,d2                          ;   row (what goes past 32 bits comes back)
        and.l   d1,d2
        neg.l   d2
        addq.l  #8,d2
        fmul.l  d2,fp3
        asr.l   #4,d1
        moveq   #15,d2
        and.l   d0,d2
        neg.l   d2
        addq.l  #8,d2
        fmul.l  d2,fp0
        fadd.x  fp3,fp0
        fmul.d  a_sixteenth,fp0
        fadd.l  8(a0),fp0
        fmove.l fp0,d2
        muls.l  d5,d1
        sub.l   d1,d2
        move.l  d0,d1
        asr.l   #4,d1
        neg.l   d1
        add.l   d3,d1
        muls.l  d4,d1
        add.l   d1,d2
        move.l  d2,pf_near
        ; the first row's samples
        move.l  d3,d1
        sub.l   pf_r0,d1
        mulu.l  pf_line,d1
        add.l   pf_at,d1
        move.l  d1,pf_to
        ; above the middle corner, and below it
        move.l  pf_split,d7
        sub.l   d3,d7
        ble.s   .under
        movem.l a1-a2,-(sp)
        fmove.d pf_slope,fp4
        bsr.s   .short
        bsr.s   .rows
        movem.l (sp)+,a1-a2
.under: move.l  pf_split,d3
        move.l  pf_last,d7
        sub.l   d3,d7
        ble.s   .none
        move.l  a1,a0
        move.l  4(a0),d0
        move.l  4(a2),d1
        sub.l   d0,d1
        beq.s   .none
        fmove.l (a2),fp4
        fsub.l  (a0),fp4
        fdiv.l  d1,fp4
        bsr.s   .short
        bsr.s   .rows
.none:  rts
; the short side from A0 (y D0), its slope FP4, at row D3 → A6, pf_short
.short: move.l  d3,d1
        lsl.l   #4,d1
        addq.l  #8,d1
        sub.l   4(a0),d1
        fmove.x fp4,fp5
        fmul.l  d1,fp5
        fadd.l  (a0),fp5
        fmul.d  to_4096,fp5
        fmove.l fp5,d1
        move.l  d1,a6
        fmul.d  a_row,fp4
        fmove.l fp4,pf_short
        rts
; D7 rows, D5 nearer a sample
.rows:  move.l  pf_to,a2
        moveq   #12,d3
        tst.w   pf_near_only
        bne     .nears
.row:   move.l  a5,d0
        move.l  a6,d1
        tst.b   pf_swap
        beq.s   .order
        exg     d0,d1
.order: add.l   #2047,d0                        ; from the first sample whose middle is in it …
        asr.l   d3,d0
        bpl.s   .from
        moveq   #0,d0
.from:  add.l   #2047,d1                        ; … to the one whose is not
        asr.l   d3,d1
        cmp.l   pf_w,d1
        ble.s   .to
        move.l  pf_w,d1
.to:    sub.l   d0,d1
        ble.s   .rnext
        move.l  d5,d4
        muls.l  d0,d4
        add.l   pf_near,d4
        lea     (a2,d0.l*8),a1
        subq.w  #1,d1
.each:  cmp.l   (a1),d4
        ble.s   .behind
        move.l  d4,(a1)
        move.l  d6,4(a1)
.behind:
        addq.l  #8,a1
        add.l   d5,d4
        dbf     d1,.each
.rnext: add.l   pf_long,a5
        add.l   pf_short,a6
        move.l  pf_down,d0
        add.l   d0,pf_near
        add.l   pf_line,a2
        subq.l  #1,d7
        bne.s   .row
        move.l  a2,pf_to
        rts
.nears: move.l  a5,d0
        move.l  a6,d1
        tst.b   pf_swap
        beq.s   .norder
        exg     d0,d1
.norder:
        add.l   #2047,d0
        asr.l   d3,d0
        bpl.s   .nfrom
        moveq   #0,d0
.nfrom: add.l   #2047,d1
        asr.l   d3,d1
        cmp.l   pf_w,d1
        ble.s   .nto
        move.l  pf_w,d1
.nto:   sub.l   d0,d1
        ble.s   .nnext
        move.l  d5,d4
        muls.l  d0,d4
        add.l   pf_near,d4
        lea     (a2,d0.l*4),a1
        subq.w  #1,d1
.neach: cmp.l   (a1)+,d4
        ble.s   .nbehind
        move.l  d4,-4(a1)
.nbehind:
        add.l   d5,d4
        dbf     d1,.neach
.nnext: add.l   pf_long,a5
        add.l   pf_short,a6
        move.l  pf_down,d0
        add.l   d0,pf_near
        add.l   pf_line,a2
        subq.l  #1,d7
        bne.s   .nears
        move.l  a2,pf_to
        rts

; ── The picture ──────────────────────────────────────────────────────────────

; The points where the eye sees them, in samples; mirrored under the floor too; the way from the eye; and in which
; band each face begins
pr_look:
        bsr     pic_camera                      ; (nothing breathes until pane_unset)
        move.l  ms_vw,-(sp)
        move.l  ms_vh,-(sp)
        move.l  pic_w,d0
        lsl.l   #2,d0
        move.l  d0,ms_vw
        move.l  pic_h,d1
        lsl.l   #2,d1
        move.l  d1,ms_vh
        bsr     pic_pan
        jsr     ms_turn
        jsr     ms_place
        move.l  pr_points,a1
        bsr     .copy
        lea     ms_m,a0                         ; the eye: −Mᵀ · off, and its ways
        lea     pr_m,a1
        moveq   #8,d0
.ways:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        dbf     d0,.ways
        lea     pr_m,a0
        lea     pr_eye,a1
        moveq   #2,d0
.eye:   fmove.d (a0),fp0
        fmul.d  ms_off,fp0
        fmove.d 24(a0),fp1
        fmul.d  ms_off+8,fp1
        fadd.x  fp1,fp0
        fmove.d 48(a0),fp1
        fmul.d  ms_off+16,fp1
        fadd.x  fp1,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,(a1)+
        addq.l  #8,a0
        dbf     d0,.eye
        fmove.l #1,fp0
        fdiv.d  ms_scale,fp0
        fmove.d fp0,pr_scale
        move.l  ms_cx,pr_cx
        move.l  ms_cy,pr_cy
        move.w  ms_flat,pr_flat
        clr.w   pr_mirror
        cmp.b   #FL_MIRROR,scene+SC_FLOOR
        bne.s   .plain
        tst.w   ms_pitch                        ; (seen from under it: no floor)
        ble.s   .plain
        move.w  #1,pr_mirror
        lea     ms_m+16,a0                      ; z → 2 · floor − z
        lea     ms_off,a1
        moveq   #2,d0
.flip:  fmove.d (a0),fp0
        fmove.x fp0,fp1
        fmul.d  pr_floor,fp1
        fadd.x  fp1,fp1
        fadd.d  (a1),fp1
        fmove.d fp1,(a1)+
        fneg.x  fp0,fp0
        fmove.d fp0,(a0)
        lea     24(a0),a0
        dbf     d0,.flip
        jsr     ms_place
        move.l  pr_pointsm,a1
        bsr     .copy
.plain: move.l  (sp)+,ms_vh
        move.l  (sp)+,ms_vw
        jsr     pane_unset
        bsr     pr_breathe
        move.l  pr_heads,a0                     ; no band has any yet
        move.l  pr_samples,d0
        sub.l   a0,d0
        lsr.l   #2,d0
.zero:  clr.l   (a0)+
        subq.l  #1,d0
        bne.s   .zero
        moveq   #0,d6
.face:  move.l  d6,d0
        mulu.l  #PF_SIZE,d0
        move.l  pr_faces_at,a5
        add.l   d0,a5
        tst.w   PF_KIND(a5)
        bmi.s   .next
        move.l  pr_points,a3
        move.l  pr_heads,a4
        moveq   #0,d5
        bsr.s   .begins
        tst.w   pr_mirror
        beq.s   .next
        move.l  pr_pointsm,a3
        move.l  pr_headsm,a4
        moveq   #-1,d5
        addq.l  #PF_NEXTM-PF_NEXT,a5
        bsr.s   .begins
.next:  bsr     pr_breathe
        addq.l  #1,d6
        cmp.l   ms_nf,d6
        blo.s   .face
        rts
.copy:  move.l  ms_points,a0
        move.l  ms_nv,d0
.point: move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        addq.l  #4,a0
        addq.l  #4,a1
        subq.l  #1,d0
        bne.s   .point
        rts
; face D6: does it look at us (D5: from the mirror), and from which band on is it there?
.begins:
        move.l  d6,d0
        bsr     pr_face_points
        fmove.l (a1),fp0
        fsub.l  (a0),fp0
        fmove.l 4(a2),fp1
        fsub.l  4(a0),fp1
        fmul.x  fp1,fp0
        fmove.l 4(a1),fp1
        fsub.l  4(a0),fp1
        fmove.l (a2),fp2
        fsub.l  (a0),fp2
        fmul.x  fp2,fp1
        fsub.x  fp1,fp0
        ftst.x  fp0
        fbeq    .not
        fblt    .ours
        tst.w   d5
        beq.s   .not
        bra.s   .is_seen
.ours:  tst.w   d5
        bne.s   .not
.is_seen:
        move.l  4(a0),d0                        ; its first row and its last
        move.l  d0,d1
        cmp.l   4(a1),d0
        ble.s   .m1
        move.l  4(a1),d0
.m1:    cmp.l   4(a2),d0
        ble.s   .m2
        move.l  4(a2),d0
.m2:    cmp.l   4(a1),d1
        bge.s   .m3
        move.l  4(a1),d1
.m3:    cmp.l   4(a2),d1
        bge.s   .m4
        move.l  4(a2),d1
.m4:    addq.l  #7,d0
        asr.l   #4,d0
        bpl.s   .first
        moveq   #0,d0
.first: addq.l  #7,d1
        asr.l   #4,d1
        cmp.l   d0,d1
        ble.s   .not
        move.l  pic_h,d2
        lsl.l   #2,d2
        cmp.l   d2,d0
        bge.s   .not
        lsr.l   #5,d0                           ; (PR_SROWS)
        lea     (a4,d0.l*4),a4
        move.l  (a4),PF_NEXT(a5)
        move.l  d6,d0
        addq.l  #1,d0
        move.l  d0,(a4)
.not:   rts

; Band after band, from the top
pr_bands:
        moveq   #0,d7
.band:  move.l  d7,d0
        lsl.l   #3,d0
        cmp.l   pic_h,d0
        bhs     .done
        bsr     pr_behind                       ; what is behind it
        move.l  pic_w,d0                        ; no sample has anything
        mulu.l  #4*8*PR_SROWS,d0
        add.l   #95,d0
        divu.l  #96,d0
        move.l  d0,d1
        mulu.l  #96,d1
        move.l  pr_samples,a0
        add.l   d1,a0
        bsr     pr_clear
        move.l  pr_samples,pf_at
        move.l  pic_w,d0
        lsl.l   #2,d0
        move.l  d0,pf_w
        lsl.l   #3,d0
        move.l  d0,pf_line
        move.l  d7,d0
        lsl.l   #5,d0
        move.l  d0,pf_r0
        add.l   #PR_SROWS,d0
        move.l  pic_h,d1
        lsl.l   #2,d1
        cmp.l   d1,d0
        ble.s   .rows
        move.l  d1,d0
.rows:  move.l  d0,pf_r1
        clr.w   pf_near_only
        move.l  #PIC_MAX_W,pr_x0
        clr.l   pr_x1
        tst.w   pr_mirror
        beq.s   .object
        move.l  pr_pointsm,a3                   ; the mirror's first; then anything is nearer
        move.l  pr_headsm,a4
        move.l  #$80000000,d5
        moveq   #PF_NEXTM,d4
        bsr     pr_faces_in
        move.l  pr_samples,a0
        move.l  pf_line,d0
        lsl.l   #2,d0                           ; (PR_SROWS rows of 8 bytes a sample)
.nearer:
        clr.l   (a0)
        addq.l  #8,a0
        subq.l  #1,d0
        bne.s   .nearer
.object:
        move.l  pr_points,a3
        move.l  pr_heads,a4
        moveq   #0,d5
        moveq   #PF_NEXT,d4
        bsr     pr_faces_in
        bsr     pr_pixels
        addq.l  #1,d7
        move.l  d7,d0
        lsl.l   #3,d0
        cmp.l   pic_h,d0
        ble.s   .so_far
        move.l  pic_h,d0
.so_far:
        move.l  d0,pr_rows
        move.l  pic_h,d1
        moveq   #80,d2
        moveq   #20,d3
        bsr     pr_percent
        bsr     pr_breathe
        bra     .band
.done:  rts

; The faces in band D7 (their list in A4's, the way to the next at D4, their points A3, D5 with their numbers)
pr_faces_in:
        lea     (a4,d7.l*4),a4
        move.l  (a4),d3
        clr.l   (a4)
.each:  tst.l   d3
        beq     .done
        move.l  d3,d0
        subq.l  #1,d0
        mulu.l  #PF_SIZE,d0
        move.l  pr_faces_at,a6
        add.l   d0,a6
        add.l   d4,a6                           ; A6 where its next is
        move.l  d3,d0
        subq.l  #1,d0
        bsr     pr_face_points
        movem.l (a0),d0                         ; from its left to its right: something is there
        move.l  d0,d1
        cmp.l   (a1),d0
        ble.s   .l1
        move.l  (a1),d0
.l1:    cmp.l   (a2),d0
        ble.s   .l2
        move.l  (a2),d0
.l2:    cmp.l   (a1),d1
        bge.s   .r1
        move.l  (a1),d1
.r1:    cmp.l   (a2),d1
        bge.s   .r2
        move.l  (a2),d1
.r2:    asr.l   #6,d0
        asr.l   #6,d1
        addq.l  #1,d1
        cmp.l   pr_x0,d0
        bge.s   .x0
        move.l  d0,pr_x0
.x0:    cmp.l   pr_x1,d1
        ble.s   .x1
        move.l  d1,pr_x1
.x1:    move.l  (a6),d2                         ; D2 the next
        move.l  4(a0),d0                        ; is it in the next band too?
        cmp.l   4(a1),d0
        bge.s   .m1
        move.l  4(a1),d0
.m1:    cmp.l   4(a2),d0
        bge.s   .m2
        move.l  4(a2),d0
.m2:    addq.l  #7,d0
        asr.l   #4,d0
        cmp.l   pf_r1,d0
        ble.s   .ends
        move.l  4(a4),(a6)
        move.l  d3,4(a4)
.ends:  movem.l d2/d4-d5/d7/a3-a4,-(sp)
        move.l  d3,d6
        or.l    d5,d6
        bsr     pr_fill
        movem.l (sp)+,d2/d4-d5/d7/a3-a4
        bsr     pr_breathe
        move.l  d2,d3
        bra     .each
.done:  rts

; The band's pixels: each face in them lit, and mixed
pr_pixels:
        movem.l d4-d7/a2-a6,-(sp)
        move.l  d7,d6
        lsl.l   #3,d6                           ; D6 the row, D7 the pixel
        move.l  pr_samples,a2
.row:   cmp.l   pic_h,d6
        bhs     .done
        move.l  d6,d0
        lsl.l   #6,d0
        move.l  d0,pr_top                       ; (sixty-fourths: a sample is 16)
        move.l  d6,d0
        mulu.l  pic_w,d0
        lsl.l   #2,d0
        add.l   pic_rgb,d0
        move.l  d0,a6                           ; A6 where it goes
        move.l  pf_line,d0
        lea     (a2,d0.l),a3
        lea     (a3,d0.l),a4
        lea     (a4,d0.l),a5
        bsr     pr_floor_row
        moveq   #0,d7
.pixel: cmp.l   pr_x0,d7                        ; (nothing in this band as far to the side)
        blt     .empty
        cmp.l   pr_x1,d7
        bge     .empty
        move.l  4(a2),d5
        cmp.l   12(a2),d5
        bne     .mixed
        cmp.l   20(a2),d5
        bne     .mixed
        cmp.l   28(a2),d5
        bne     .mixed
        cmp.l   4(a3),d5
        bne     .mixed
        cmp.l   12(a3),d5
        bne     .mixed
        cmp.l   20(a3),d5
        bne     .mixed
        cmp.l   28(a3),d5
        bne     .mixed
        cmp.l   4(a4),d5
        bne     .mixed
        cmp.l   12(a4),d5
        bne     .mixed
        cmp.l   20(a4),d5
        bne     .mixed
        cmp.l   28(a4),d5
        bne     .mixed
        cmp.l   4(a5),d5
        bne     .mixed
        cmp.l   12(a5),d5
        bne     .mixed
        cmp.l   20(a5),d5
        bne     .mixed
        cmp.l   28(a5),d5
        bne     .mixed
        tst.l   d5
        bne.s   .lit
.empty: tst.w   pr_row_floor                    ; nothing there, and no floor: as it is
        beq     .next
        bsr     pr_floor_pixel
        bra     .next
.lit:   move.l  d7,d0
        lsl.l   #6,d0
        add.l   #32,d0
        move.l  pr_top,d1
        add.l   #32,d1
        bsr     pr_light                        ; → pr_out
        lea     pr_out,a0
        moveq   #3,d2
.whole: fmove.d (a0)+,fp0
        fmove.l fp0,d0
        tst.l   d0
        bpl.s   .least
        moveq   #0,d0
.least: cmp.l   #255,d0
        ble.s   .most
        move.w  #255,d0
.most:  move.b  d0,(a6)+
        dbf     d2,.whole
        subq.l  #4,a6
.next:  addq.l  #4,a6
        lea     32(a2),a2
        lea     32(a3),a3
        lea     32(a4),a4
        lea     32(a5),a5
        bsr     pr_breathe
        addq.l  #1,d7
        cmp.l   pic_w,d7
        blo     .pixel
        move.l  a5,a2
        addq.l  #1,d6
        move.l  d6,d0
        and.l   #PR_ROWS-1,d0
        bne     .row
.done:  movem.l (sp)+,d4-d7/a2-a6
        rts

.mixed: movem.l d6-d7/a2-a5,-(sp)               ; several: which, how many samples each has, and where those are
        lea     mx_n,a0
        moveq   #0,d4                           ; D4 how many there are
        moveq   #8,d3                           ; D3 how far down the sample is, D2 how far across
        moveq   #3,d7
.down:  move.l  a2,a1
        moveq   #8,d2
        moveq   #3,d6
.across:
        move.l  4(a1),d0
        addq.l  #8,a1
        moveq   #0,d1
        bra.s   .fnext
.find:  cmp.l   mx_ids-mx_n(a0,d1.l*4),d0
        beq.s   .found
        addq.l  #1,d1
.fnext: cmp.l   d4,d1
        blo.s   .find
        move.l  d0,mx_ids-mx_n(a0,d1.l*4)
        clr.w   (a0,d1.l*2)
        clr.w   mx_x-mx_n(a0,d1.l*2)
        clr.w   mx_y-mx_n(a0,d1.l*2)
        addq.l  #1,d4
.found: addq.w  #1,(a0,d1.l*2)
        add.w   d2,mx_x-mx_n(a0,d1.l*2)
        add.w   d3,mx_y-mx_n(a0,d1.l*2)
        add.w   #16,d2
        dbf     d6,.across
        add.w   #16,d3
        add.l   pf_line,a2
        dbf     d7,.down
        movem.l (sp)+,d6-d7/a2-a5
        fmove.l #0,fp0
        lea     pr_sum,a0
        fmove.d fp0,(a0)+
        fmove.d fp0,(a0)+
        fmove.d fp0,(a0)+
        fmove.d fp0,(a0)+
.entry: subq.l  #1,d4
        lea     mx_n,a0
        move.l  mx_ids-mx_n(a0,d4.l*4),d5
        moveq   #0,d2
        move.w  (a0,d4.l*2),d2
        moveq   #0,d0                           ; the middle of its samples
        move.w  mx_x-mx_n(a0,d4.l*2),d0
        divu.w  d2,d0
        ext.l   d0
        move.l  d7,d1
        lsl.l   #6,d1
        add.l   d1,d0
        moveq   #0,d1
        move.w  mx_y-mx_n(a0,d4.l*2),d1
        divu.w  d2,d1
        ext.l   d1
        add.l   pr_top,d1
        movem.l d2/d4,-(sp)
        bsr     pr_light
        movem.l (sp)+,d2/d4
        fmove.l d2,fp7
        fdiv.l  #16,fp7
        lea     pr_out,a0
        lea     pr_sum,a1
        fmove.d 24(a0),fp6                      ; (how much of it is there)
        fdiv.l  #255,fp6
        moveq   #2,d1
.gun:   fmove.d (a0)+,fp0
        fcmp.l  #255,fp0
        fble    .bright
        fmove.l #255,fp0
.bright:
        fmul.x  fp7,fp0
        fmul.x  fp6,fp0
        fadd.d  (a1),fp0
        fmove.d fp0,(a1)+
        dbf     d1,.gun
        fmove.d (a0),fp0
        fmul.x  fp7,fp0
        fadd.d  (a1),fp0
        fmove.d fp0,(a1)
        tst.l   d4
        bne     .entry
        lea     pr_sum,a0                       ; the whole of it: its colours by how much of it is there
        fmove.d 24(a0),fp6
        fdiv.l  #255,fp6
        ftst.x  fp6
        fbgt    .some
        fmove.l #1,fp6
.some:  moveq   #3,d2
.out:   fmove.d (a0)+,fp0
        tst.w   d2
        beq.s   .there
        fdiv.x  fp6,fp0
.there: fmove.l fp0,d0
        tst.l   d0
        bpl.s   .o1
        moveq   #0,d0
.o1:    cmp.l   #255,d0
        ble.s   .o2
        move.w  #255,d0
.o2:    move.b  d0,(a6)+
        dbf     d2,.out
        subq.l  #4,a6
        bra     .next

; ── The light somewhere ──────────────────────────────────────────────────────

; What is seen at D0, D1 (in sixty-fourths of a pixel) of D5: a face's number, with bit 31 in the floor's mirror, or
; 0, nothing → pr_out: red, green, blue and how much of it is there, 0–255 (doubles; A6 the pixel, as it is
; behind). D0–D5, A0, A1 and FP0–FP7 are lost
pr_light:
        movem.l d6-d7/a2-a5,-(sp)
        sub.l   pr_cx,d0
        fmove.l d0,fp0
        fmul.d  pr_scale,fp0                    ; FP0 to the right, FP1 up, of the way's 1 away
        sub.l   pr_cy,d1
        neg.l   d1
        fmove.l d1,fp1
        fmul.d  pr_scale,fp1
        lea     pr_m,a0
        lea     pr_way,a1
        lea     pr_from,a2
        lea     pr_eye,a3
        moveq   #2,d1
        tst.w   pr_flat
        bne.s   .flat
.axis:  fmove.d (a0),fp2                        ; from the eye through there
        fmul.x  fp0,fp2
        fmove.d 24(a0),fp3
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fadd.d  48(a0),fp2
        fmove.d fp2,(a1)+
        move.l  (a3)+,(a2)+
        move.l  (a3)+,(a2)+
        addq.l  #8,a0
        dbf     d1,.axis
        bra.s   .seen
.flat:  fmove.d (a0),fp2                        ; without perspective: from there, straight on
        fmul.x  fp0,fp2
        fmove.d 24(a0),fp3
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fadd.d  (a3)+,fp2
        fmove.d fp2,(a2)+
        move.l  48(a0),(a1)+
        move.l  52(a0),(a1)+
        addq.l  #8,a0
        dbf     d1,.flat
.seen:  tst.l   d5
        ble.s   .floor
        bsr     pr_lit_face
        fmove.l #255,fp0
        fmove.d fp0,pr_out+24
        bra     .done
        ; the floor, or what is behind everything
.floor: moveq   #3,d2
        lea     pr_out,a0
        move.l  a6,a1
.back:  moveq   #0,d0
        move.b  (a1)+,d0
        fmove.l d0,fp0
        fmove.d fp0,(a0)+
        dbf     d2,.back
        tst.w   pr_ground
        beq     .done
        fmove.d pr_way+16,fp0                   ; does it go down?
        fcmp.d  not_down,fp0
        fbgt    .done
        fmove.l #1,fp2
        fdiv.x  fp0,fp2
        fmove.d fp2,pr_down
        fmove.d pr_floor,fp1
        fsub.d  pr_from+16,fp1
        fmul.x  fp2,fp1                         ; FP1 how far along the way
        tst.w   pr_flat
        bne.s   .there
        ftst.x  fp1
        fble    .done
.there: fmove.d fp1,pr_along
        fmove.d pr_way,fp3
        fmul.x  fp1,fp3
        fadd.d  pr_from,fp3
        fmove.d fp3,pr_at
        fmove.d fp3,pr_lift
        fmove.d pr_way+8,fp4
        fmul.x  fp1,fp4
        fadd.d  pr_from+8,fp4
        fmove.d fp4,pr_at+8
        fmove.d fp4,pr_lift+8
        fmove.d pr_floor,fp5
        fmove.d fp5,pr_at+16
        fmove.d fp5,pr_lift+16
        fsub.l  pr_mid,fp3                      ; how much of it is there: less farther away
        fmul.x  fp3,fp3
        fsub.l  pr_mid+4,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmul.d  pr_fade,fp3
        fmul.x  fp3,fp3
        fadd.l  #1,fp3
        fmove.l #1,fp4
        fdiv.x  fp3,fp4
        fmove.d fp4,pr_much
        fcmp.d  hardly,fp4
        fblt    .done
        move.l  d5,-(sp)
        bsr     pr_floor_light
        move.l  (sp)+,d5
        cmp.b   #FL_SHADOW,scene+SC_FLOOR
        beq     .shadow
        bsr     pr_checks                       ; → FP0 0 a dark tile, 1 a light one
        fmove.d fp0,pr_check
        lea     pr_sums,a0
        lea     tile_dark,a1
        lea     pr_tiled,a2
        moveq   #2,d1
.gun:   fmove.d (a0)+,fp1                       ; its colour in that light
        fmul.d  a_step,fp1
        fadd.d  a_least,fp1
        fmove.s 12(a1),fp0
        fsub.s  (a1),fp0
        fmul.d  pr_check,fp0
        fadd.s  (a1)+,fp0
        fmul.x  fp1,fp0
        fcmp.l  #255,fp0
        fble    .bright
        fmove.l #255,fp0
.bright:
        fmove.d fp0,(a2)+
        dbf     d1,.gun
        cmp.b   #FL_MIRROR,scene+SC_FLOOR
        bne.s   .mix
        bsr     pr_mirrored
.mix:   lea     pr_tiled,a0                     ; over what is behind
        lea     pr_out,a1
        fmove.d pr_much,fp7
        moveq   #2,d1
        tst.w   pr_clear_back
        bne.s   .clear
.over:  fmove.d (a0)+,fp0
        fsub.d  (a1),fp0
        fmul.x  fp7,fp0
        fadd.d  (a1),fp0
        fmove.d fp0,(a1)+
        dbf     d1,.over
        bra     .done
.clear: move.l  (a0)+,(a1)+                     ; nothing is: so much of it
        move.l  (a0)+,(a1)+
        dbf     d1,.clear
        fmul.l  #255,fp7
        fmove.d fp7,(a1)
        bra     .done
.shadow:                                        ; only where less light comes than would
        fmove.d pr_sums,fp0
        fadd.d  pr_sums+8,fp0
        fadd.d  pr_sums+16,fp0
        fdiv.l  #3,fp0
        fmul.d  a_step,fp0
        fadd.d  a_least,fp0
        fmove.d pr_unshadowed,fp1
        fmul.d  a_step,fp1
        fadd.d  a_least,fp1
        fdiv.x  fp1,fp0
        fmove.l #1,fp1
        fsub.x  fp1,fp0                         ; (0: all of it, −1: none)
        fmul.d  pr_much,fp0
        tst.w   pr_clear_back
        bne.s   .dark
        fadd.x  fp1,fp0
        lea     pr_out,a1
        moveq   #2,d1
.darker:
        fmove.d (a1),fp1
        fmul.x  fp0,fp1
        fmove.d fp1,(a1)+
        dbf     d1,.darker
        bra.s   .done
.dark:  fneg.x  fp0,fp0                         ; (black, so much of it)
        fmul.l  #255,fp0
        fmove.d fp0,pr_out+24
.done:  movem.l (sp)+,d6-d7/a2-a5
        rts

; The floor at pr_at: what the lamps give it → pr_sums (shades, for each gun), pr_unshadowed what they would
pr_floor_light:
        fmove.d pr_base,fp0
        fmove.d fp0,pr_sums
        fmove.d fp0,pr_sums+8
        fmove.d fp0,pr_sums+16
        fmove.d fp0,pr_unshadowed
        fmove.l #0,fp0
        fmove.d fp0,pr_normal
        fmove.d fp0,pr_normal+8
        fmove.l #1,fp0
        fmove.d fp0,pr_normal+16
        lea     pr_lamps,a4
        move.w  pr_lit,d6
        bra.s   .next
.lamp:  fmove.d LP_WAY+16(a4),fp0
        fcmp.d  nearly_level,fp0
        fble    .under
        fmove.d fp0,pr_turned
        fmove.x fp0,fp1
        fmul.d  LP_GAIN(a4),fp1
        fadd.d  pr_unshadowed,fp1
        fmove.d fp1,pr_unshadowed
        bsr     pr_reaches                      ; → FP1
        fmul.d  pr_turned,fp1
        fmul.d  LP_GAIN(a4),fp1
        lea     LP_RGB(a4),a0
        lea     pr_sums,a1
        moveq   #2,d1
.gun:   fmove.d (a0)+,fp0
        fmul.x  fp1,fp0
        fadd.d  (a1),fp0
        fmove.d fp0,(a1)+
        dbf     d1,.gun
.under: lea     LP_SIZE(a4),a4
.next:  dbf     d6,.lamp
        rts

; The floor's checks at pr_at → FP0, 0 … 1, the mean over a pixel
pr_checks:
        fmove.d pr_way+8,fp0                    ; a pixel there: across, as wide as at the eye's distance …
        fmove.d pr_scale,fp7
        fmul.l  #64,fp7
        tst.w   pr_flat
        bne.s   .even
        fmul.d  pr_along,fp7
.even:  lea     pr_m,a0
        lea     pr_wide,a1
        lea     pr_at,a2
        lea     pr_mid,a3
        moveq   #1,d1
.axis:  fmove.d (a0),fp1                        ; along x (y): the most one to the right moves it …
        fmul.x  fp7,fp1
        fabs.x  fp1,fp1
        fmove.d pr_m+40,fp2                     ; … or one up: its way less what leaves the floor
        fmul.d  pr_down,fp2
        fmul.d  pr_way-pr_m(a0),fp2
        fneg.x  fp2,fp2
        fadd.d  24(a0),fp2
        fmul.x  fp7,fp2
        fabs.x  fp2,fp2
        fadd.x  fp2,fp1
        fmul.d  pr_tile,fp1
        fadd.d  a_little,fp1                    ; FP1 how many tiles
        fmove.d (a2),fp2                        ; the tiles before it: 1 light, 1 dark, their mean from one side
        fsub.l  (a3)+,fp2                       ;   of the pixel to the other
        fmul.d  pr_tile,fp2
        fmove.x fp1,fp3
        fmul.d  a_half,fp3
        fadd.x  fp2,fp3                         ; FP3 its far side, FP2 the near one
        fmove.x fp3,fp4
        fsub.x  fp1,fp4
        fmove.x fp3,fp5
        bsr.s   .wave
        fmove.x fp5,fp6
        fmove.x fp4,fp5
        bsr.s   .wave
        fsub.x  fp5,fp6
        fdiv.x  fp1,fp6
        fmove.d fp6,(a1)+
        addq.l  #8,a0
        addq.l  #8,a2
        dbf     d1,.axis
        fmove.d pr_wide,fp0
        fmul.d  pr_wide+8,fp0
        fmul.d  a_half,fp0
        fadd.d  a_half,fp0
        rts
.wave:  fmul.d  a_half,fp5                      ; up from 0 to 1 over a tile, down again over the next
        fmove.x fp5,fp0
        fsub.d  a_half,fp0
        fmove.l fp0,d0                          ; (the nearest whole: the one below it)
        fsub.l  d0,fp5
        fsub.d  a_half,fp5
        fabs.x  fp5,fp5
        fmul.l  #-2,fp5
        rts

; ── The floor where nothing else is ──────────────────────────────────────────

; Most of a picture may be floor, so where it alone is seen it goes faster than by pr_light, to the same end: along
; a row of pixels it goes on evenly, and so do its places in the lamps' maps; what a lamp gives it is the same
; everywhere it reaches.
;
; Once a picture: what is behind (pr_scenery), and what the lamps give the floor
pr_floor_make:
        bsr     pr_scenery
        lea     pr_full,a1
        fmove.d pr_base,fp0
        fmove.d fp0,(a1)+
        fmove.d fp0,(a1)+
        fmove.d fp0,(a1)+
        fmove.l #0,fp0
        fmove.d fp0,pr_normal
        fmove.d fp0,pr_normal+8
        fmove.l #1,fp0
        fmove.d fp0,pr_normal+16
        lea     pr_lamps,a4
        move.w  pr_lit,d6
        bra     .next
.lamp:  clr.l   LP_FON(a4)
        fmove.d LP_WAY+16(a4),fp0
        fcmp.d  nearly_level,fp0
        fble    .under
        move.l  #1,LP_FON(a4)
        fmove.d fp0,pr_turned
        fmul.d  LP_GAIN(a4),fp0
        lea     LP_RGB(a4),a0
        lea     LP_FLOOR(a4),a2
        lea     pr_full,a1
        moveq   #2,d1
.gun:   fmove.d (a0)+,fp1
        fmul.x  fp0,fp1
        fmove.d fp1,(a2)+
        fadd.d  (a1),fp1
        fmove.d fp1,(a1)+
        dbf     d1,.gun
        bsr     pr_slopes                       ; → D5, D6
        lea     round_it,a1
        lea     LP_FTAPS(a4),a2
        moveq   #15,d3
.tap:   move.w  (a1)+,d0
        move.w  (a1)+,d1
        ext.l   d0
        ext.l   d1
        move.l  d1,d2
        lsl.l   #8,d2
        lsl.l   #2,d2
        add.l   d0,d2
        lsl.l   #2,d2
        move.l  d2,(a2)+
        muls.l  d5,d0
        muls.l  d4,d1
        add.l   d1,d0
        move.l  d0,(a2)+
        dbf     d3,.tap
.under: lea     LP_SIZE(a4),a4
.next:  dbf     d6,.lamp
        lea     pr_full,a0                      ; the tiles' colours where all of them reach
        lea     tile_dark,a1
        lea     pr_dark,a2
        moveq   #2,d1
.colour:
        fmove.d (a0)+,fp0
        fmul.d  a_step,fp0
        fadd.d  a_least,fp0
        fmove.x fp0,fp1
        fmul.s  12(a1),fp1
        fmul.s  (a1)+,fp0
        fcmp.l  #255,fp1
        fble    .white
        fmove.l #255,fp1
.white: fmove.d fp0,(a2)+
        fsub.x  fp0,fp1
        fmove.d fp1,16(a2)
        dbf     d1,.colour
        fmove.d pr_fade,fp0                     ; (the fading, by tiles)
        fdiv.d  pr_tile,fp0
        fdiv.d  pr_tile,fp0
        fmove.d fp0,pr_fadet
        rts

; Row D6 of the picture: is there floor in it (pr_row_floor), and how it goes along it
pr_floor_row:
        movem.l d0-d6/a0-a4,-(sp)
        clr.w   pr_row_floor
        tst.w   pr_ground
        beq     .none
        cmp.b   #FL_SHADOW,scene+SC_FLOOR       ; (only a shadow: 2, and pr_light if there is one)
        seq     d5
        and.w   #1,d5
        addq.w  #1,d5
        move.l  d6,d1
        lsl.l   #6,d1
        add.l   #32,d1
        sub.l   pr_cy,d1
        neg.l   d1
        fmove.l d1,fp1
        fmul.d  pr_scale,fp1                    ; FP1 how far up
        lea     pr_m,a0
        lea     pr_eye,a1
        fmove.d pr_m+64,fp2                     ; FP2 how the way goes down, FP3 where it is from
        fmove.d pr_eye+16,fp3
        fmove.d pr_m+40,fp4
        fmul.x  fp1,fp4
        tst.w   pr_flat
        bne.s   .flat
        fadd.x  fp4,fp2
        bra.s   .down
.flat:  fadd.x  fp4,fp3
.down:  fcmp.d  not_down,fp2
        fbgt    .none
        fmove.l #1,fp5
        fdiv.x  fp2,fp5                         ; FP5 1 / that
        fmove.d pr_floor,fp6
        fsub.x  fp3,fp6
        fmul.x  fp5,fp6                         ; FP6 how far along it
        tst.w   pr_flat
        bne.s   .far
        ftst.x  fp6
        fble    .none
.far:   move.w  d5,pr_row_floor
        fmove.d pr_scale,fp7                    ; FP7 a pixel there
        fmul.l  #64,fp7
        tst.w   pr_flat
        bne.s   .even
        fmul.x  fp6,fp7
.even:  fmul.d  pr_m+40,fp5
        fmul.x  fp7,fp5                         ; FP5 how far one up moves it along the way
        fneg.x  fp5,fp5
        move.l  pr_cx,d0                        ; (the first pixel, so many from the middle)
        neg.l   d0
        add.l   #32,d0
        lea     fr_at,a2
        lea     fr_place,a3
        lea     pr_mid,a4
        moveq   #1,d1
.axis:  fmove.d 24(a0),fp2                      ; the way there at the middle: FP2
        fmul.x  fp1,fp2
        fmove.x fp2,fp4
        fmove.d 48(a0),fp0
        fmul.x  fp6,fp0
        tst.w   pr_flat
        bne.s   .fmid
        fmul.x  fp6,fp4
.fmid:  fadd.x  fp0,fp4
        fadd.d  (a1)+,fp4                       ; FP4 its place at the middle
        fadd.d  48(a0),fp2
        fmove.d (a0),fp3                        ; FP3 a pixel's step
        fmul.x  fp7,fp3
        fmove.l d0,fp0
        fdiv.l  #64,fp0
        fmul.x  fp3,fp0
        fadd.x  fp0,fp4
        fmove.d fp4,(a3)+                       ; the first pixel's place, and the step (the maps')
        fmove.d fp3,8(a3)
        fsub.l  (a4)+,fp4                       ; the same in tiles …
        fmul.d  pr_tile,fp4
        fmove.d fp4,(a2)+
        fmul.d  pr_tile,fp3
        fmove.d fp3,(a2)+
        fabs.x  fp3,fp3
        fadd.d  a_little,fp3
        fmove.d fp3,(a2)+
        ; … and how much one up is there, at the first pixel, and what a pixel changes that
        fmove.d (a0),fp3
        fmove.l d0,fp0
        fmul.d  pr_scale,fp0
        tst.w   pr_flat
        beq.s   .turns
        fmove.d 48(a0),fp2
        fmove.l #0,fp0
        fmove.x fp0,fp3
.turns: fmul.d  (a0),fp0
        fadd.x  fp0,fp2
        fmul.x  fp5,fp2
        fmove.d 24(a0),fp0
        fmul.x  fp7,fp0
        fadd.x  fp0,fp2
        fmul.d  pr_tile,fp2
        fmove.d fp2,(a2)+
        fmul.x  fp5,fp3
        fmul.d  pr_scale,fp3
        fmul.l  #64,fp3
        fmul.d  pr_tile,fp3
        fmove.d fp3,(a2)+
        addq.l  #8,a0
        dbf     d1,.axis
        ; the lamps' maps
        lea     pr_lamps,a4
        move.w  pr_lit,d6
        bra.s   .next
.lamp:  tst.l   LP_FON(a4)
        beq.s   .lnext
        lea     LP_X(a4),a0
        lea     LP_FAT(a4),a1
        moveq   #2,d1
.map:   fmove.d (a0)+,fp0
        fmove.x fp0,fp2
        fmul.d  fr_place,fp0
        fmul.d  fr_place+16,fp2
        fmove.d (a0)+,fp1
        fmove.x fp1,fp3
        fmul.d  fr_place+8,fp1
        fmul.d  fr_place+24,fp3
        fadd.x  fp1,fp0
        fadd.x  fp3,fp2
        fmove.d (a0)+,fp1
        fmul.d  pr_floor,fp1
        fadd.x  fp1,fp0
        fadd.d  (a0)+,fp0
        fmove.d fp0,(a1)+
        fmove.d fp2,LP_FSTEP-LP_FAT-8(a1)
        dbf     d1,.map
.lnext: lea     LP_SIZE(a4),a4
.next:  dbf     d6,.lamp
.none:  movem.l (sp)+,d0-d6/a0-a4
        rts

; Pixel D7 of the row, only floor in it → its three bytes at A6 (and how much is there); D0–D5, A0, A1 and FP0–FP7
; lost
pr_floor_pixel:
        movem.l d6/a2-a4,-(sp)
        moveq   #0,d5                           ; what reaches it: D5 a lamp does not, all of it
        lea     pr_lamps,a4
        lea     fr_reach,a3
        move.w  pr_lit,d6
        bra     .lnext
.lamp:  fmove.l #1,fp0
        tst.l   LP_FON(a4)
        beq     .reached
        fmove.d LP_FSTEP(a4),fp6
        fmul.l  d7,fp6
        fadd.d  LP_FAT(a4),fp6                  ; FP6, FP7 where it is in its map
        fmove.x fp6,fp1
        fsub.d  a_half,fp1
        fmove.l fp1,d2
        cmp.l   #8,d2
        blt     .reached
        cmp.l   #MAP-8,d2
        bge     .reached
        fmove.d LP_FSTEP+8(a4),fp7
        fmul.l  d7,fp7
        fadd.d  LP_FAT+8(a4),fp7
        fmove.x fp7,fp1
        fsub.d  a_half,fp1
        fmove.l fp1,d3
        cmp.l   #8,d3
        blt     .reached
        cmp.l   #MAP-8,d3
        bge     .reached
        fmove.d LP_FSTEP+16(a4),fp5             ; FP5 how near the lamp
        fmul.l  d7,fp5
        fadd.d  LP_FAT+16(a4),fp5
        fadd.d  a_bias,fp5
        fmove.l fp5,d4
        cmp.l   #-$40000000,d4
        bge.s   .far
        move.l  #-$40000000,d4
.far:   lsl.l   #8,d3
        lsl.l   #2,d3
        add.l   d3,d2
        move.l  LP_MAP(a4),a0
        lea     (a0,d2.l*4),a0
        lea     LP_FTAPS(a4),a1
        moveq   #0,d1
        moveq   #6,d3
        bsr     .look
        tst.w   d1
        beq.s   .reached
        cmp.w   #6,d1
        beq.s   .dark
        moveq   #10,d3
        bsr     .look
        moveq   #16,d0
        sub.w   d1,d0
        fmove.w d0,fp0
        fmul.d  a_sixteenth,fp0
        moveq   #1,d5
        bra.s   .reached
.dark:  fmove.l #0,fp0
        moveq   #1,d5
.reached:
        fmove.d fp0,(a3)+
        lea     LP_SIZE(a4),a4
.lnext: dbf     d6,.lamp
        cmp.w   #2,pr_row_floor                 ; only a shadow, and there is none
        bne.s   .tiles
        tst.w   d5
        beq     .out
        move.l  d7,d0
        lsl.l   #6,d0
        add.l   #32,d0
        move.l  pr_top,d1
        add.l   #32,d1
        moveq   #0,d5
        bsr     pr_light
        lea     pr_out,a0
        moveq   #3,d2
.whole: fmove.d (a0)+,fp0
        bsr     .byte
        dbf     d2,.whole
        subq.l  #4,a6
        bra     .out
        ; which tile it is, or how much of each
.tiles: lea     fr_at,a0
        lea     fr_u,a1
        bsr     .along
        fmove.x fp0,fp7
        bsr     .along
        fmul.x  fp0,fp7
        fmul.d  a_half,fp7
        fadd.d  a_half,fp7                      ; FP7 0 a dark one, 1 a light one
        fmove.d fr_u,fp0                        ; FP6 how much of the floor is there
        fmul.x  fp0,fp0
        fmove.d fr_u+8,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fmul.d  pr_fadet,fp0
        fmul.x  fp0,fp0
        fadd.l  #1,fp0
        fmove.l #1,fp6
        fdiv.x  fp0,fp6
        fcmp.d  hardly,fp6
        fblt    .out
        fmove.l #0,fp5                          ; FP5 so much of it mirrors what is behind
        cmp.b   #FL_MIRROR,scene+SC_FLOOR
        bne.s   .dull
        tst.w   pr_clear_back
        bne.s   .dull
        fmove.d a_mirror,fp5
.dull:  tst.w   d5
        bne     .shaded
        lea     pr_dark,a0
        moveq   #2,d2
.gun:   fmove.d 24(a0),fp1                      ; its colour
        fmul.x  fp7,fp1
        fadd.d  (a0)+,fp1
        bsr     .over
        dbf     d2,.gun
.there: tst.w   pr_clear_back
        beq.s   .solid
        fmove.x fp6,fp0
        fmul.l  #255,fp0
        bsr     .byte
        subq.l  #1,a6
.solid: subq.l  #3,a6
.out:   movem.l (sp)+,d6/a2-a4
        rts
.shaded:                                        ; a shadow on it: the light first
        lea     tile_dark,a0
        moveq   #0,d3
        moveq   #2,d2
.sgun:  fmove.d pr_base,fp2
        lea     pr_lamps,a4
        lea     fr_reach,a3
        move.w  pr_lit,d6
        bra.s   .snext
.slamp: fmove.d (a3)+,fp0
        tst.l   LP_FON(a4)
        beq.s   .sunder
        lea     LP_FLOOR(a4),a2
        fmul.d  (a2,d3.l),fp0
        fadd.x  fp0,fp2
.sunder:
        lea     LP_SIZE(a4),a4
.snext: dbf     d6,.slamp
        fmul.d  a_step,fp2
        fadd.d  a_least,fp2
        fmove.s 12(a0),fp1
        fsub.s  (a0),fp1
        fmul.x  fp7,fp1
        fadd.s  (a0)+,fp1
        fmul.x  fp2,fp1
        bsr.s   .over
        addq.l  #8,d3
        dbf     d2,.sgun
        bra     .there
; the gun FP1 over the one at A6, which it takes the place of
.over:  moveq   #0,d0
        move.b  (a6),d0
        fmove.l d0,fp3
        fmove.x fp3,fp0
        fsub.x  fp1,fp0
        fmul.x  fp5,fp0
        fadd.x  fp1,fp0                         ; (mirrored)
        tst.w   pr_clear_back
        bne.s   .byte
        fsub.x  fp3,fp0
        fmul.x  fp6,fp0
        fadd.x  fp3,fp0
.byte:  fmove.l fp0,d0
        tst.l   d0
        bpl.s   .least
        moveq   #0,d0
.least: cmp.l   #255,d0
        ble.s   .most
        move.w  #255,d0
.most:  move.b  d0,(a6)+
        rts
; D3 places of A1 looked up round A0: D1 more for each that is dark (D4 how near this is)
.look:  move.l  (a1)+,d0
        move.l  (a1)+,d2
        add.l   d4,d2
        bvs.s   .bright
        move.l  (a0,d0.l),d0
        beq.s   .bright
        cmp.l   d0,d2
        bge.s   .bright
        addq.w  #1,d1
.bright:
        subq.w  #1,d3
        bne.s   .look
        rts
; along one of the two ways: −1 all dark … 1 all light → FP0; where it is → (A1)+
.along: fmove.d 8(a0),fp0
        fmul.l  d7,fp0
        fadd.d  (a0),fp0
        fmove.d fp0,(a1)+
        fmove.d 32(a0),fp1                      ; FP1 how wide the pixel is, in tiles
        fmul.l  d7,fp1
        fadd.d  24(a0),fp1
        fabs.x  fp1,fp1
        fadd.d  16(a0),fp1
        lea     40(a0),a0
        fmove.x fp1,fp2
        fmul.d  a_half,fp2
        fmove.x fp0,fp3
        fadd.x  fp2,fp3                         ; FP3 its far side, FP0 the near one
        fsub.x  fp2,fp0
        fmove.x fp3,fp4
        fsub.d  a_half,fp4
        fmove.l fp4,d0
        fmove.x fp0,fp4
        fsub.d  a_half,fp4
        fmove.l fp4,d1
        cmp.l   d0,d1                           ; in the same tile: that
        bne.s   .several
        fmove.l #1,fp0
        btst    #0,d0
        beq.s   .light
        fmove.l #-1,fp0
.light: rts
.several:
        fmove.x fp3,fp4
        bsr.s   .wave
        fmove.x fp4,fp3
        fmove.x fp0,fp4
        bsr.s   .wave
        fsub.x  fp4,fp3
        fdiv.x  fp1,fp3
        fmove.x fp3,fp0
        rts
.wave:  fmul.d  a_half,fp4                      ; (as in pr_checks)
        fmove.x fp4,fp2
        fsub.d  a_half,fp2
        fmove.l fp2,d0
        fsub.l  d0,fp4
        fsub.d  a_half,fp4
        fabs.x  fp4,fp4
        fmul.l  #-2,fp4
        rts

; What the floor mirrors: the face D5 (bit 31), or what is behind everything → pr_tiled, that much of it
pr_mirrored:
        lea     pr_tiled,a0
        lea     pr_floor_rgb,a1
        moveq   #5,d1
.keep:  move.l  (a0)+,(a1)+
        dbf     d1,.keep
        lea     pr_out,a0
        lea     pr_behind_rgb,a1
        moveq   #7,d1
.behind:
        move.l  (a0)+,(a1)+
        dbf     d1,.behind
        tst.l   d5
        beq.s   .sky
        and.l   #$7FFFFFFF,d5
        fmove.d pr_floor,fp0                    ; the way the floor has turned: as if from under it
        fadd.x  fp0,fp0
        fsub.d  pr_from+16,fp0
        fmove.d fp0,pr_from+16
        fmove.d pr_way+16,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,pr_way+16
        bsr     pr_lit_face
        bra.s   .mix
.sky:   tst.w   pr_clear_back
        bne.s   .none
.mix:   lea     pr_tiled,a0
        lea     pr_floor_rgb,a1
        lea     pr_out,a2
        moveq   #2,d1
.gun:   fmove.d (a2)+,fp0
        fsub.d  (a1),fp0
        fmul.d  a_mirror,fp0
        fadd.d  (a1)+,fp0
        fmove.d fp0,(a0)+
        dbf     d1,.gun
.none:  lea     pr_behind_rgb,a0
        lea     pr_out,a1
        moveq   #7,d1
.back:  move.l  (a0)+,(a1)+
        dbf     d1,.back
        rts

; The face D5 where the way pr_from, pr_way meets it, lit → pr_out's three guns
pr_lit_face:
        move.l  d5,d0
        subq.l  #1,d0
        mulu.l  #PF_SIZE,d0
        move.l  pr_faces_at,a3
        add.l   d0,a3                           ; A3 what there is about it
        fmove.s PF_N(a3),fp0                    ; how far along the way it is
        fmul.d  pr_way,fp0
        fmove.s PF_N+4(a3),fp1
        fmul.d  pr_way+8,fp1
        fadd.x  fp1,fp0
        fmove.s PF_N+8(a3),fp1
        fmul.d  pr_way+16,fp1
        fadd.x  fp1,fp0
        fcmp.d  not_nothing,fp0                 ; (it looks at us: less than 0)
        fble    .slants
        fmove.d not_nothing,fp0
.slants:
        fmove.s PF_C(a3),fp2
        fmove.s PF_N(a3),fp1
        fmul.d  pr_from,fp1
        fsub.x  fp1,fp2
        fmove.s PF_N+4(a3),fp1
        fmul.d  pr_from+8,fp1
        fsub.x  fp1,fp2
        fmove.s PF_N+8(a3),fp1
        fmul.d  pr_from+16,fp1
        fsub.x  fp1,fp2
        fdiv.x  fp0,fp2
        fmove.d pr_way,fp3                      ; FP3, FP4, FP5 where it meets it
        fmul.x  fp2,fp3
        fadd.d  pr_from,fp3
        fmove.d pr_way+8,fp4
        fmul.x  fp2,fp4
        fadd.d  pr_from+8,fp4
        fmove.d pr_way+16,fp5
        fmul.x  fp2,fp5
        fadd.d  pr_from+16,fp5
        fmove.d fp3,pr_lift
        fmove.d fp4,pr_lift+8
        fmove.d fp5,pr_lift+16
        tst.w   PF_KIND(a3)
        bne.s   .smooth
        fmove.s PF_N(a3),fp0
        fmove.d fp0,pr_normal
        fmove.s PF_N+4(a3),fp0
        fmove.d fp0,pr_normal+8
        fmove.s PF_N+8(a3),fp0
        fmove.d fp0,pr_normal+16
        bra     .lamps
.smooth:
        lea     PF_U(a3),a0                     ; its share of the second corner (FP6) and the third (FP7), never
        bsr     .share                          ;   less than nothing, never more than all
        fmove.x fp0,fp6
        bsr     .share
        fmove.x fp0,fp7
        fmove.x fp6,fp0
        fadd.x  fp7,fp0
        fcmp.l  #1,fp0
        fble    .shared
        fdiv.x  fp0,fp6
        fdiv.x  fp0,fp7
.shared:
        fmove.s PF_DU(a3),fp0
        fmul.x  fp6,fp0
        fmove.s PF_DV(a3),fp1
        fmul.x  fp7,fp1
        fadd.x  fp1,fp0
        fadd.s  PF_N0(a3),fp0
        fmove.s PF_DU+4(a3),fp1
        fmul.x  fp6,fp1
        fmove.s PF_DV+4(a3),fp2
        fmul.x  fp7,fp2
        fadd.x  fp2,fp1
        fadd.s  PF_N0+4(a3),fp1
        fmove.s PF_DU+8(a3),fp2
        fmul.x  fp6,fp2
        fmove.s PF_DV+8(a3),fp3
        fmul.x  fp7,fp3
        fadd.x  fp3,fp2
        fadd.s  PF_N0+8(a3),fp2
        bsr     v3_unit
        fmove.d fp0,pr_normal
        fmove.d fp1,pr_normal+8
        fmove.d fp2,pr_normal+16
        bsr     pr_rounded
.lamps: fmove.d pr_base,fp0                     ; no lamp yet
        fmove.d fp0,pr_sums
        fmove.d fp0,pr_sums+8
        fmove.d fp0,pr_sums+16
        fmove.l #0,fp0
        fmove.d fp0,pr_shines
        fmove.d fp0,pr_shines+8
        fmove.d fp0,pr_shines+16
        tst.b   scene+SC_SHINE
        beq.s   .dull
        fmove.d pr_way,fp0                      ; the way to it, 1 long, and how the normal is to that
        fmove.d pr_way+8,fp1
        fmove.d pr_way+16,fp2
        bsr     v3_unit
        fmove.d fp0,pr_sight
        fmove.d fp1,pr_sight+8
        fmove.d fp2,pr_sight+16
        fmul.d  pr_normal,fp0
        fmul.d  pr_normal+8,fp1
        fadd.x  fp1,fp0
        fmul.d  pr_normal+16,fp2
        fadd.x  fp2,fp0
        fmove.d fp0,pr_facing
.dull:  lea     pr_lamps,a4
        move.w  pr_lit,d6
        moveq   #0,d7
        bra     .next
.lamp:  lea     pr_normal,a0
        lea     LP_WAY(a4),a1
        bsr     v3_dot
        ftst.x  fp0
        fbgt    .towards
        tst.w   d7                              ; away from the first: a little darker
        bne     .on
        fmul.d  LP_GAIN(a4),fp0
        fmul.d  a_quarter,fp0
        lea     pr_sums,a1
        moveq   #2,d1
.less:  fmove.d (a1),fp1
        fadd.x  fp0,fp1
        fmove.d fp1,(a1)+
        dbf     d1,.less
        bra     .on
.towards:
        fmove.d fp0,pr_turned
        bsr     pr_reaches                      ; → FP1 how much of it comes here
        ftst.x  fp1
        fbeq    .on
        fmove.d fp1,pr_comes
        fmul.d  pr_turned,fp1
        fmul.d  LP_GAIN(a4),fp1
        lea     LP_RGB(a4),a0
        lea     pr_sums,a1
        moveq   #2,d1
.gun:   fmove.d (a0)+,fp0
        fmul.x  fp1,fp0
        fadd.d  (a1),fp0
        fmove.d fp0,(a1)+
        dbf     d1,.gun
        moveq   #0,d0                           ; the shine: the normal between the way to the lamp and to us,
        move.b  scene+SC_SHINE,d0               ;   multiplied by itself again and again
        beq     .on
        lea     pr_sight,a0
        lea     LP_WAY(a4),a1
        bsr     v3_dot                          ; (N·L − N·S) / √(2 − 2 L·S)
        fmul.l  #-2,fp0
        fadd.l  #2,fp0
        fcmp.d  a_little,fp0
        fble    .on
        fsqrt.x fp0,fp0
        fmove.d pr_turned,fp1
        fsub.d  pr_facing,fp1
        fdiv.x  fp0,fp1
        ftst.x  fp1
        fble    .on
        moveq   #3,d1                           ; the 16th power, or the 64th
        cmp.w   #1,d0
        beq.s   .power
        moveq   #5,d1
.power: fmul.x  fp1,fp1
        dbf     d1,.power
        fmul.d  pr_comes,fp1
        fmul.d  LP_GAIN(a4),fp1
        lea     shine_much,a0
        fmul.s  -4(a0,d0.w*4),fp1
        lea     LP_RGB(a4),a0
        lea     pr_shines,a1
        moveq   #2,d1
.glint: fmove.d (a0)+,fp0
        fmul.x  fp1,fp0
        fadd.d  (a1),fp0
        fmove.d fp0,(a1)+
        dbf     d1,.glint
.on:    moveq   #1,d7
        lea     LP_SIZE(a4),a4
.next:  dbf     d6,.lamp
        move.w  PF_COLOUR(a3),d0                ; its colour in that light, and the shine on it
        mulu.w  #12,d0
        lea     pr_colours,a0
        add.l   d0,a0
        lea     pr_sums,a1
        lea     pr_out,a2
        moveq   #2,d1
.out:   fmove.d (a1),fp0
        fmul.d  a_step,fp0
        fadd.d  a_least,fp0
        ftst.x  fp0
        fbge    .black
        fmove.l #0,fp0
.black: fmul.s  (a0)+,fp0
        fadd.d  pr_shines-pr_sums(a1),fp0
        addq.l  #8,a1
        fcmp.l  #255,fp0
        fble    .white
        fmove.l #255,fp0
.white: fmove.d fp0,(a2)+
        dbf     d1,.out
        rts
.share: fmove.s (a0)+,fp0
        fmul.x  fp3,fp0
        fmove.s (a0)+,fp1
        fmul.x  fp4,fp1
        fadd.x  fp1,fp0
        fmove.s (a0)+,fp1
        fmul.x  fp5,fp1
        fadd.x  fp1,fp0
        fadd.s  (a0)+,fp0
        ftst.x  fp0
        fbge    .least
        fmove.l #0,fp0
.least: rts

; A face that is part of something round is flat all the same, and would have its own shadow on it: pr_lift goes out
; to where the round surface would be (above the planes through its corners that it is under). FP6, FP7 the shares
; of its second corner and its third
pr_rounded:
        tst.w   pr_lit
        beq     .none
        fmove.l #1,fp0
        fsub.x  fp6,fp0
        fsub.x  fp7,fp0
        fmove.d fp0,rd_share
        fmove.d fp6,rd_share+8
        fmove.d fp7,rd_share+16
        lea     pr_lift,a0
        lea     rd_at,a1
        moveq   #5,d1
.keep:  move.l  (a0)+,(a1)+
        dbf     d1,.keep
        move.l  d5,d0
        subq.l  #1,d0
        move.l  ms_faces,a5
        lea     (a5,d0.l*8),a5
        lea     rd_share,a2
        moveq   #0,d2
.corner:
        fmove.s PF_N0(a3),fp3                   ; the corner's normal
        fmove.s PF_N0+4(a3),fp4
        fmove.s PF_N0+8(a3),fp5
        tst.w   d2
        beq.s   .first
        lea     PF_DU(a3),a0
        cmp.w   #1,d2
        beq.s   .second
        lea     PF_DV(a3),a0
.second:
        fadd.s  (a0)+,fp3
        fadd.s  (a0)+,fp4
        fadd.s  (a0)+,fp5
.first: moveq   #0,d0
        move.w  (a5)+,d0
        mulu.l  #6,d0
        move.l  ms_verts,a0
        add.l   d0,a0
        fmove.d rd_at,fp0                       ; how far above its plane
        fsub.w  (a0)+,fp0
        fmul.x  fp3,fp0
        fmove.d rd_at+8,fp1
        fsub.w  (a0)+,fp1
        fmul.x  fp4,fp1
        fadd.x  fp1,fp0
        fmove.d rd_at+16,fp1
        fsub.w  (a0)+,fp1
        fmul.x  fp5,fp1
        fadd.x  fp1,fp0
        ftst.x  fp0
        fbge    .next
        fmul.d  (a2),fp0
        fmul.x  fp0,fp3
        fmul.x  fp0,fp4
        fmul.x  fp0,fp5
        lea     pr_lift,a0
        fmove.d (a0),fp1
        fsub.x  fp3,fp1
        fmove.d fp1,(a0)+
        fmove.d (a0),fp1
        fsub.x  fp4,fp1
        fmove.d fp1,(a0)+
        fmove.d (a0),fp1
        fsub.x  fp5,fp1
        fmove.d fp1,(a0)
.next:  addq.l  #8,a2
        addq.w  #1,d2
        cmp.w   #3,d2
        bne     .corner
.none:  rts

; What looks the way pr_normal (pr_turned towards the lamp A4) goes on evenly in the lamp's map: so much nearer it for
; each point across → D5, and down → D4 (A0, A1, FP0–FP4 lost)
pr_slopes:
        fmove.d pr_turned,fp4
        fcmp.d  least_slant,fp4
        fbge    .slants
        fmove.d least_slant,fp4
.slants:
        fmove.d pr_mapslope,fp3
        fdiv.x  fp4,fp3
        lea     pr_normal,a0
        lea     LP_X(a4),a1
        bsr     v3_dot
        fmul.x  fp3,fp0
        fmove.l fp0,d5
        lea     LP_Y(a4),a1
        bsr     v3_dot
        fmul.x  fp3,fp0
        fmove.l fp0,d4
        rts

; How much of the lamp A4's light comes to pr_lift, where pr_normal is the way out → FP1, 0–1
pr_reaches:
        movem.l d2-d7/a2,-(sp)
        lea     pr_lift,a0
        lea     LP_X(a4),a1
        bsr     v3_dot
        fadd.d  LP_X+24(a4),fp0
        fmove.x fp0,fp6                         ; FP6, FP7 where it is in its map
        fsub.d  a_half,fp0
        fmove.l fp0,d2                          ; D2, D3 the point there
        lea     LP_Y(a4),a1
        bsr     v3_dot
        fadd.d  LP_Y+24(a4),fp0
        fmove.x fp0,fp7
        fsub.d  a_half,fp0
        fmove.l fp0,d3
        fmove.l #1,fp1
        cmp.l   #8,d2                           ; (outside it: nothing is in the way)
        blt     .done
        cmp.l   #MAP-8,d2
        bge     .done
        cmp.l   #8,d3
        blt     .done
        cmp.l   #MAP-8,d3
        bge     .done
        lea     LP_Z(a4),a1
        bsr     v3_dot
        fadd.d  LP_Z+24(a4),fp0
        fmove.x fp0,fp5                         ; FP5 how near the lamp
        bsr     pr_slopes                       ; the surface goes on evenly round it: so much nearer for each
        move.l  d4,d6                           ;   point across, D5, and down, D6
        fmove.l d2,fp1
        fadd.d  a_half,fp1
        fsub.x  fp6,fp1
        fmul.l  d5,fp1
        fadd.x  fp1,fp5
        fmove.l d3,fp1
        fadd.d  a_half,fp1
        fsub.x  fp7,fp1
        fmul.l  d6,fp1
        fadd.x  fp1,fp5
        fadd.d  a_bias,fp5
        fmove.l fp5,d4                          ; D4 as near as anything there may be
        cmp.l   #-$40000000,d4
        bge.s   .far
        move.l  #-$40000000,d4
.far:
        lsl.l   #8,d3
        lsl.l   #2,d3
        add.l   d3,d2
        move.l  LP_MAP(a4),a0
        lea     (a0,d2.l*4),a0
        lea     round_it,a1                     ; six of the places first: if they are of one mind, that is it
        moveq   #0,d7                           ; D7 how many are in the dark
        moveq   #6,d3
        bsr.s   .look
        fmove.l #1,fp1
        tst.w   d7
        beq.s   .done
        fmove.l #0,fp1
        cmp.w   #6,d7
        beq.s   .done
        moveq   #10,d3
        bsr.s   .look
        moveq   #16,d0
        sub.w   d7,d0
        fmove.w d0,fp1
        fdiv.l  #16,fp1
.done:  movem.l (sp)+,d2-d7/a2
        rts
.look:  move.w  (a1)+,d0                        ; so far across and down
        move.w  (a1)+,d1
        ext.l   d0
        ext.l   d1
        move.l  d1,d2
        lsl.l   #8,d2
        lsl.l   #2,d2
        add.l   d0,d2
        muls.l  d5,d0
        muls.l  d6,d1
        add.l   d1,d0
        add.l   d4,d0
        bvs.s   .bright                         ; (nearer than anything)
        move.l  (a0,d2.l*4),d2
        beq.s   .bright                         ; (nothing there)
        cmp.l   d2,d0
        bge.s   .bright
        addq.w  #1,d7
.bright:
        subq.w  #1,d3
        bne.s   .look
        rts

; ── What is behind and under it ──────────────────────────────────────────────

; What the scene says of them
pr_scenery:
        moveq   #0,d0
        move.b  scene+SC_BACK,d0
        cmp.b   #BK_CLEAR,d0
        seq     d1
        ext.w   d1
        move.w  d1,pr_clear_back
        mulu.w  #24,d0
        lea     backs,a0
        add.l   d0,a0
        move.l  a0,pr_back
        clr.w   pr_ground
        tst.b   scene+SC_FLOOR
        beq.s   .none
        fmove.d pr_m+64,fp0                     ; (seen from above only: the way away goes down)
        ftst.x  fp0
        fbge    .maybe
        move.w  #1,pr_ground
.none:  rts
.maybe: tst.w   pr_flat                         ; (level, with perspective: the lower half of it)
        bne.s   .none
        fcmp.d  a_tilt,fp0
        fbge    .none
        move.w  #1,pr_ground
        rts

; Band D7 as it is behind everything: from one colour at the top to another at the bottom, and perhaps stars
pr_behind:
        movem.l d0-d7/a0-a3,-(sp)
        lsl.l   #3,d7
        moveq   #PR_ROWS-1,d6
.row:   cmp.l   pic_h,d7
        bhs     .done
        move.l  pr_back,a0
        moveq   #0,d5
        moveq   #2,d4
.gun:   fmove.s 12(a0),fp0
        fsub.s  (a0),fp0
        fmul.l  d7,fp0
        fdiv.l  pic_h,fp0
        fadd.s  (a0)+,fp0
        fmove.l fp0,d0
        lsl.l   #8,d5
        move.b  d0,d5
        dbf     d4,.gun
        lsl.l   #8,d5
        tst.w   pr_clear_back
        bne.s   .clear
        st      d5
.clear: move.l  d7,d0
        mulu.l  pic_w,d0
        lsl.l   #2,d0
        move.l  pic_rgb,a1
        add.l   d0,a1
        move.l  a1,a2
        move.l  pic_w,d0
.pixel: move.l  d5,(a2)+
        subq.l  #1,d0
        bne.s   .pixel
        cmp.b   #BK_STARS,scene+SC_BACK
        bne.s   .next
        move.l  d7,d0                           ; this row's: always the same
        addq.l  #1,d0
        mulu.l  #$9E3779B1,d0
        move.l  pic_w,d3
        lsr.l   #7,d3
.star:  mulu.l  #1664525,d0
        add.l   #1013904223,d0
        move.l  d0,d1
        rol.l   #8,d1
        and.l   #7,d1                           ; (one of eight)
        bne.s   .snext
        move.l  d0,d1
        lsr.l   #8,d1
        and.l   #$FFFF,d1
        mulu.l  pic_w,d1
        swap    d1
        and.l   #$FFFF,d1
        move.l  d0,d2                           ; how bright: most are dim
        rol.l   #5,d2
        and.l   #255,d2
        mulu.w  d2,d2
        lsr.l   #8,d2
        lea     (a1,d1.l*4),a2
        moveq   #2,d4
.sgun:  moveq   #0,d1
        move.b  (a2),d1
        add.w   d2,d1
        cmp.w   #255,d1
        bls.s   .sput
        move.w  #255,d1
.sput:  move.b  d1,(a2)+
        dbf     d4,.sgun
.snext: subq.l  #1,d3
        bpl.s   .star
.next:  addq.l  #1,d7
        dbf     d6,.row
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; ── In NovaOS's colours ──────────────────────────────────────────────────────

; What has been made since last → the pixels shown
pic_convert:
        movem.l d0-d7/a0-a6,-(sp)
        tst.l   pv_mem
        beq     .done
        move.l  pv_done,d7
.row:   cmp.l   pv_h,d7
        bhs     .done
        move.l  d7,d0                           ; the rows it is of: are they there?
        mulu.l  pic_h,d0
        divu.l  pv_h,d0
        move.l  d0,d6
        addq.l  #1,d0
        cmp.l   pic_h,d0
        blo.s   .inside
        move.l  pic_h,d0
        subq.l  #1,d0
.inside:
        cmp.l   pr_rows,d0
        bhs     .done
        move.l  pic_rgb,a0
        move.l  d6,d1
        mulu.l  pic_w,d1
        lsl.l   #2,d1
        add.l   d1,a0
        move.l  pic_rgb,a1
        mulu.l  pic_w,d0
        lsl.l   #2,d0
        add.l   d0,a1
        move.l  pv_mem,a3
        move.l  d7,d0
        mulu.l  pv_w,d0
        add.l   d0,a3
        lea     bayer8,a4
        move.l  d7,d0
        and.l   #7,d0
        lsl.l   #3,d0
        add.l   d0,a4
        move.l  pic_w,d0
        cmp.l   pv_w,d0
        bne.s   .smaller
        moveq   #0,d6
.pixel: move.l  (a0)+,d0
        bsr     pic_ink
        move.b  d0,(a3)+
        addq.l  #1,d6
        cmp.l   pv_w,d6
        blo.s   .pixel
        bra.s   .next
.smaller:                                       ; smaller: the mean of four of its pixels
        swap    d0
        clr.w   d0
        divu.l  pv_w,d0
        move.l  d0,a5                           ; A5 the step, 16.16
        moveq   #0,d5
        moveq   #0,d6
.one:   move.l  d5,d1
        swap    d1
        and.l   #$FFFF,d1
        move.l  (a0,d1.l*4),d0
        move.l  4(a0,d1.l*4),d2
        move.l  (a1,d1.l*4),d3
        move.l  4(a1,d1.l*4),d4
        addq.l  #1,d1
        cmp.l   pic_w,d1
        blo.s   .has_right
        move.l  d0,d2
        move.l  d3,d4
.has_right:
        bsr.s   .mean
        exg     d0,d3
        exg     d2,d4
        bsr.s   .mean
        move.l  d3,d2
        bsr.s   .mean
        bsr     pic_ink
        move.b  d0,(a3)+
        add.l   a5,d5
        addq.l  #1,d6
        cmp.l   pv_w,d6
        blo.s   .one
.next:  addq.l  #1,d7
        bra     .row
.done:  move.l  d7,pv_done
        movem.l (sp)+,d0-d7/a0-a6
        rts
.mean:  move.l  d0,d1                           ; D0, D2: each of their four bytes' mean → D0
        and.l   d2,d1
        eor.l   d2,d0
        and.l   #$FEFEFEFE,d0
        lsr.l   #1,d0
        add.l   d1,d0
        rts

; The pixel D0 (red, green, blue, how much of it is there), D6 across, in the row of A4 → D0 NovaOS's colour,
; what is not there over checks (D1–D4 lost)
pic_ink:
        cmp.b   #255,d0
        beq.s   .whole
        bsr.s   pic_on_checks
.whole: move.l  d6,d4
        and.l   #7,d4
        moveq   #0,d3
        move.b  (a4,d4.l),d3
        moveq   #0,d1
        lsr.l   #8,d0
        move.b  d0,d1                           ; blue: five steps …
        lsl.l   #2,d1
        add.l   d3,d1
        lsr.l   #8,d1
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2                           ; … green and red six
        mulu.w  #5,d2
        add.l   d3,d2
        lsr.l   #8,d2
        mulu.w  #5,d2
        add.l   d2,d1
        lsr.l   #8,d0
        and.l   #255,d0
        mulu.w  #5,d0
        add.l   d3,d0
        lsr.l   #8,d0
        mulu.w  #30,d0
        add.l   d1,d0
        add.l   #MS_CUBE,d0
        rts
pic_on_checks:
        movem.l d5/d7,-(sp)
        move.l  d6,d1                           ; light grey, or white
        eor.l   d7,d1
        move.w  #255,d5
        btst    #3,d1
        beq.s   .light
        move.w  #204,d5
.light: moveq   #0,d7
        move.b  d0,d7                           ; D7 how much of it is there
        moveq   #0,d2
        moveq   #2,d3
.gun:   rol.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        mulu.w  d7,d1
        move.w  #255,d4
        sub.w   d7,d4
        mulu.w  d5,d4
        add.l   d4,d1
        divu.w  #255,d1
        lsl.l   #8,d2
        move.b  d1,d2
        dbf     d3,.gun
        lsl.l   #8,d2
        move.l  d2,d0
        st      d0
        movem.l (sp)+,d5/d7
        rts

; Is there a whole picture to take? → Z clear if so (else it says so)
pic_whole_yet:
        tst.w   pr_going
        bne.s   .not
        tst.l   pic_mem
        beq.s   .not
        rts
.not:   move.l  #txt_notyet,msg
        jsr     beep
        cmp.w   d0,d0
        rts

; Copied: on the scrap, in NovaOS's colours; what is not there see-through
pic_copy:
        bsr.s   pic_whole_yet
        beq     .out
        movem.l d1-d7/a0-a6,-(sp)
        move.l  pic_w,d1
        mulu.l  pic_h,d1
        move.l  d1,d5
        add.l   #32+4,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,d4
        beq     .full
        move.l  d4,a3
        lea     pic_scrap_head,a0
        moveq   #7,d0
.head:  move.l  (a0)+,(a3)+
        dbf     d0,.head
        move.l  d4,a0
        move.w  pic_w+2,IMG_W(a0)
        move.w  pic_h+2,IMG_H(a0)
        move.l  d5,24(a0)
        move.l  d5,28(a0)
        move.l  d4,-(sp)
        move.l  pic_rgb,a0
        moveq   #0,d7
.row:   lea     bayer8,a4
        move.l  d7,d0
        and.l   #7,d0
        lsl.l   #3,d0
        add.l   d0,a4
        moveq   #0,d6
.pixel: move.l  (a0)+,d0
        tst.b   d0
        bmi.s   .there
        clr.b   (a3)+
        bra.s   .on
.there: st      d0
        bsr     pic_ink
        move.b  d0,(a3)+
.on:    addq.l  #1,d6
        cmp.l   pic_w,d6
        blo.s   .pixel
        addq.l  #1,d7
        cmp.l   pic_h,d7
        blo.s   .row
        move.l  (sp)+,d4
        lea     txt_scrap,a0
        move.l  d4,a1
        move.l  pic_w,d2
        mulu.l  pic_h,d2
        add.l   #32,d2
        bsr     write_bytes
        beq.s   .copied
        move.l  #txt_notcopied,msg
        jsr     beep
        bra.s   .free
.copied:
        move.l  #txt_copied,msg
.free:  move.l  d4,a0
        rom     ROM_MEMFREE
        bra.s   .done
.full:  move.l  #txt_nomemory,msg
        jsr     beep
.done:  movem.l (sp)+,d1-d7/a0-a6
.out:   jmp     redraw

; D2 bytes at A1 written in the file A0 → Z set if they were
write_bytes:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  d2,d4
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        move.l  d0,d3
        bmi.s   .fail
        move.l  d3,d1
        move.l  a1,a0
        move.l  d4,d2
        rom     ROM_WRITE
        move.l  d0,d2
        move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0
        bmi.s   .fail
        cmp.l   d4,d2
        bne.s   .fail
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d4/a0-a1               ; (the flags kept)
        rts

; ── Saved ────────────────────────────────────────────────────────────────────

; The file sheet, for a PNG named as the objects are
pic_save:
        bsr     pic_whole_yet
        beq.s   .out
        lea     txt_picture_png,a0
        tst.b   keep
        beq.s   .named
        lea     keep,a0
        lea     line2,a1
        jsr     append
.dot:   cmp.b   #'.',-(a1)
        bne.s   .dot
        lea     png_ext,a0
        jsr     append
        lea     line2,a0
.named: moveq   #FS_SAVE,d0
        moveq   #M_PICTURE,d1
        lea     png_ext,a1
        lea     txt_t_picture,a2
        jsr     fs_start
.out:   jmp     redraw

; The file chosen for it (A0): written as a PNG, its rows as they are, in blocks not packed
pic_write:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,a6
        moveq   #3,d7                           ; D7 bytes a pixel: 4, if there may be nothing behind it
        cmp.b   #BK_CLEAR,scene+SC_BACK
        bne.s   .solid
        moveq   #4,d7
.solid: move.l  pic_w,d6
        mulu.l  d7,d6
        addq.l  #1,d6
        mulu.l  pic_h,d6                        ; D6 all its rows, a byte before each
        move.l  d6,d0
        divu.l  #65535,d0
        addq.l  #1,d0
        mulu.l  #5,d0
        move.l  d6,d1
        add.l   d0,d1
        add.l   #256,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,png_mem
        beq     .full
        jsr     crc_make
        move.l  png_mem,a1
        lea     png_head,a0
        moveq   #7,d0
.sig:   move.b  (a0)+,(a1)+
        dbf     d0,.sig
        move.l  #"IHDR",d0
        bsr     chunk_start
        move.l  pic_w,(a1)+
        move.l  pic_h,(a1)+
        move.b  #8,(a1)+
        move.b  #2,(a1)+                        ; (red, green, blue …)
        cmp.w   #4,d7
        bne.s   .three
        move.b  #6,-1(a1)                       ; (… and how much of it)
.three: clr.b   (a1)+
        clr.b   (a1)+
        clr.b   (a1)+
        bsr     chunk_end
        move.l  #"IDAT",d0
        bsr     chunk_start
        move.b  #$78,(a1)+
        move.b  #$01,(a1)+
        moveq   #1,d4                           ; its two sums
        moveq   #0,d5
        moveq   #0,d3                           ; D3 left in this block
        move.l  pic_rgb,a0
        move.l  pic_h,a3
.row:   moveq   #0,d0
        bsr     .byte
        move.l  pic_w,a4
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        bsr     .byte
        moveq   #0,d0
        move.b  (a0)+,d0
        bsr     .byte
        moveq   #0,d0
        move.b  (a0)+,d0
        bsr     .byte
        moveq   #0,d0
        move.b  (a0)+,d0
        cmp.w   #4,d7
        bne.s   .pnext
        bsr.s   .byte
.pnext: subq.l  #1,a4
        move.l  a4,d0
        bne.s   .pixel
        subq.l  #1,a3
        move.l  a3,d0
        bne.s   .row
        swap    d5
        move.w  d4,d5
        moveq   #3,d0
.sums:  rol.l   #8,d5
        move.b  d5,(a1)+
        dbf     d0,.sums
        bsr     chunk_end
        move.l  #"IEND",d0
        bsr     chunk_start
        bsr     chunk_end
        move.l  a1,d2
        move.l  png_mem,a1
        sub.l   a1,d2
        move.l  a6,a0
        bsr     write_bytes
        beq.s   .written
        move.l  #txt_notsaved,msg
        jsr     beep
        bra.s   .free
.written:
        move.l  #txt_saved,msg
.free:  lea     png_mem,a0
        bsr     give_back
        bra.s   .done
.full:  move.l  #txt_nomemory,msg
        jsr     beep
.done:  movem.l (sp)+,d1-d7/a0-a6
        rts
.byte:  tst.l   d3                              ; a block is 65535 at most: how long, and that the other way
        bne.s   .room
        move.l  d6,d3
        cmp.l   #65535,d3
        bls.s   .last
        move.l  #65535,d3
        clr.b   (a1)+
        bra.s   .len
.last:  move.b  #1,(a1)+
.len:   move.w  d3,d1
        move.b  d1,(a1)+
        lsr.w   #8,d1
        move.b  d1,(a1)+
        move.w  d3,d1
        not.w   d1
        move.b  d1,(a1)+
        lsr.w   #8,d1
        move.b  d1,(a1)+
.room:  move.b  d0,(a1)+
        subq.l  #1,d3
        subq.l  #1,d6
        add.l   d0,d4
        cmp.l   #65521,d4
        blo.s   .s1
        sub.l   #65521,d4
.s1:    add.l   d4,d5
        cmp.l   #65521,d5
        blo.s   .s2
        sub.l   #65521,d5
.s2:    rts

; A PNG's chunk of the kind D0 begun at A1, and ended there: how long it is, and its sum
chunk_start:
        move.l  a1,chunk_at
        clr.l   (a1)+
        move.l  d0,(a1)+
        rts
chunk_end:
        movem.l d0-d3/a0/a2,-(sp)
        move.l  chunk_at,a0
        move.l  a1,d0
        sub.l   a0,d0
        subq.l  #8,d0
        move.l  d0,(a0)+
        addq.l  #4,d0
        moveq   #-1,d1
        lea     crc_table,a2
.byte:  move.b  (a0)+,d2
        eor.b   d1,d2
        and.w   #$FF,d2
        lsr.l   #8,d1
        move.l  (a2,d2.w*4),d3
        eor.l   d3,d1
        subq.l  #1,d0
        bne.s   .byte
        not.l   d1
        move.l  d1,(a1)+
        movem.l (sp)+,d0-d3/a0/a2
        rts
crc_make:
        movem.l d0-d2/a0,-(sp)
        lea     crc_table,a0
        moveq   #0,d0
.entry: move.l  d0,d1
        moveq   #7,d2
.bit:   lsr.l   #1,d1
        bcc.s   .even
        eor.l   #$EDB88320,d1
.even:  dbf     d2,.bit
        move.l  d1,(a0)+
        addq.l  #1,d0
        cmp.l   #256,d0
        blo.s   .entry
        movem.l (sp)+,d0-d2/a0
        rts

; ── The whole screen ─────────────────────────────────────────────────────────

; F: the picture alone on the screen in all its colours, until a key or a button is pressed
SCREEN_W        equ     640                     ; (mode 7: red, green, blue, a byte each)
SCREEN_H        equ     360
FULL_COLS       equ     SCREEN_W*SCREEN_H*3+4   ; (after it: for each column the two it is between, bytes away, and how
FULL_LINE       equ     FULL_COLS+(SCREEN_W*6)   ;   far, of 256, a word each; and a row of the picture)
pic_whole:
        bsr     pic_whole_yet
        beq     .out
        movem.l d1-d7/a0-a6,-(sp)
        move.l  #FULL_LINE+(PIC_MAX_W*4)+16,d1
        moveq   #MEM_CLEAR,d2
        rom     ROM_MEMALLOC
        move.l  d0,full_mem
        beq     .full
        move.l  #SCREEN_W,d2                    ; as large as there is room for: D2 × D3
        move.l  d2,d3
        mulu.l  pic_h,d3
        divu.l  pic_w,d3
        cmp.l   #SCREEN_H,d3
        ble.s   .sized
        move.l  #SCREEN_H,d3
        move.l  d3,d2
        mulu.l  pic_w,d2
        divu.l  pic_h,d2
.sized: tst.l   d2
        beq     .shut
        tst.l   d3
        beq     .shut
        movem.l d2-d3,full_w
        move.l  pic_w,d0
        swap    d0
        divu.l  d2,d0
        move.l  d0,full_dx
        move.l  pic_h,d0
        swap    d0
        divu.l  d3,d0
        move.l  d0,full_dy
        move.l  #SCREEN_H,d0
        sub.l   d3,d0
        lsr.l   #1,d0
        mulu.l  #SCREEN_W,d0
        move.l  #SCREEN_W,d1
        sub.l   d2,d1
        lsr.l   #1,d1
        add.l   d1,d0
        move.l  d0,a3
        add.l   d0,a3
        add.l   d0,a3
        add.l   full_mem,a3                     ; A3 where its first pixel goes
        move.l  full_mem,a2                     ; the columns, once
        add.l   #FULL_COLS,a2
        moveq   #0,d7
.column:
        move.l  full_dx,d0
        move.l  pic_w,d1
        bsr     .between
        lsl.l   #2,d0
        lsl.l   #2,d1
        move.w  d0,(a2)+
        move.w  d1,(a2)+
        move.w  d2,(a2)+
        addq.l  #1,d7
        cmp.l   full_w,d7
        blo.s   .column
        moveq   #0,d7
.row:   move.l  d7,-(sp)
        move.l  full_dy,d0                      ; the two rows it is between, and how far (D2 of 256)
        move.l  pic_h,d1
        bsr     .between
        move.l  pic_w,d3
        lsl.l   #2,d3
        mulu.l  d3,d0
        mulu.l  d3,d1
        move.l  pic_rgb,a0
        lea     (a0,d1.l),a1
        add.l   d0,a0
        move.l  #$00FF00FF,d7
        tst.w   d2
        beq.s   .one
        move.l  full_mem,a2                     ; … mixed
        add.l   #FULL_LINE,a2
        move.l  a2,a6
        move.l  pic_w,d3
        subq.w  #1,d3
.mixed: move.l  (a0)+,d0
        move.l  (a1)+,d1
        bsr     .mix
        move.l  d0,(a6)+
        dbf     d3,.mixed
        move.l  a2,a0
.one:   move.l  full_mem,a2
        add.l   #FULL_COLS,a2
        move.l  a3,a4
        move.l  full_w,d3
        subq.w  #1,d3
.pixel: moveq   #0,d0
        move.w  (a2)+,d0
        move.l  (a0,d0.l),d0
        moveq   #0,d1
        move.w  (a2)+,d1
        move.l  (a0,d1.l),d1
        move.w  (a2)+,d2
        bsr     .mix
        cmp.b   #255,d0                         ; (not all of it there: over black)
        beq.s   .there
        moveq   #0,d5
        move.b  d0,d5
        moveq   #2,d4
.less:  rol.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        mulu.w  d5,d1
        divu.w  #255,d1
        move.b  d1,(a4)+
        dbf     d4,.less
        bra.s   .pnext
.there: rol.l   #8,d0
        move.b  d0,(a4)+
        rol.l   #8,d0
        move.b  d0,(a4)+
        rol.l   #8,d0
        move.b  d0,(a4)+
.pnext: dbf     d3,.pixel
        lea     SCREEN_W*3(a3),a3
        move.l  (sp)+,d7
        addq.l  #1,d7
        cmp.l   full_h,d7
        blo     .row
        ; shown, without NovaOS's pointer
        lea     VID,a5
        move.w  VID_MODE(a5),-(sp)
        move.w  VID_CTRL(a5),-(sp)
        move.l  VID_BITMAP(a5),-(sp)
        move.l  VID_BACKDROP(a5),-(sp)
        rom     ROM_WAITVBL
        clr.l   VID_BACKDROP(a5)
        move.l  full_mem,VID_BITMAP(a5)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        move.w  #7,VID_MODE(a5)
        moveq   #1,d6                           ; the button let go first; a key, or the button: enough
        bsr     .drain
.wait:  bsr     .frame
        bsr     .drain
        bne.s   .enough
        move.w  INP+INP_MOUSE_CLICKS,d0
        and.w   #3,d0
        bne.s   .enough
        move.w  INP+INP_MOUSE_BTN,d0
        and.w   #3,d0
        beq.s   .up
        tst.w   d6
        bne.s   .wait
        bra.s   .enough
.up:    moveq   #0,d6
        bra.s   .wait
.enough:
        bsr     .frame                          ; (it is NovaOS's again when it is let go)
        move.w  INP+INP_MOUSE_BTN,d0
        and.w   #3,d0
        bne.s   .enough
        move.w  INP+INP_MOUSE_CLICKS,d0
        bsr     .drain
        move.l  (sp)+,VID_BACKDROP(a5)
        move.l  (sp)+,VID_BITMAP(a5)
        move.w  (sp)+,VID_CTRL(a5)
        move.w  (sp)+,VID_MODE(a5)
        rom     ROM_WAITVBL
.shut:  lea     full_mem,a0
        bsr     give_back
        bra.s   .done
.full:  move.l  #txt_nomemory,msg
        jsr     beep
.done:  movem.l (sp)+,d1-d7/a0-a6
.out:   jmp     redraw
.frame: rom     ROM_WAITVBL                     ; a frame, and no sprite in it
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        rts
.drain: moveq   #0,d1                           ; the keys pressed until now → Z clear if there were any
.chars: tst.l   INP+INP_CHAR
        bne.s   .chars
.key:   move.l  INP+INP_KEY,d0
        beq.s   .none
        bpl.s   .key
        and.l   #$FFFF,d0
        cmp.w   #$E0,d0                         ; (Shift, Cmd … by themselves: no)
        bhs.s   .key
        moveq   #1,d1
        bra.s   .key
.none:  tst.w   d1
        rts
; pixel D7 of steps D0 (16.16) among D1 → D0, D1 the two it is between, D2 how far, of 256
.between:
        move.l  d1,-(sp)
        move.l  d0,d2
        lsr.l   #1,d2
        mulu.l  d7,d0
        add.l   d2,d0
        sub.l   #$8000,d0
        bpl.s   .inside
        moveq   #0,d0
.inside:
        moveq   #0,d2
        move.w  d0,d2
        lsr.w   #8,d2
        clr.w   d0
        swap    d0
        move.l  d0,d1
        addq.l  #1,d1
        cmp.l   (sp),d1
        blo.s   .both
        move.l  (sp),d1
        subq.l  #1,d1
.both:  addq.l  #4,sp
        rts
; D0 and D1 mixed, D2 of 256 of D1 → D0 (D7 = $00FF00FF; D1, D4, D5 lost)
.mix:   tst.w   d2
        beq.s   .same
        ext.l   d2
        move.l  d0,d4                           ; (two of the four at a time: what one borrows of the other comes
        and.l   d7,d4                           ;   back when the first is added again)
        move.l  d1,d5
        and.l   d7,d5
        sub.l   d4,d5
        mulu.l  d2,d5
        lsr.l   #8,d5
        add.l   d5,d4
        and.l   d7,d4
        lsr.l   #8,d0
        and.l   d7,d0
        lsr.l   #8,d1
        and.l   d7,d1
        sub.l   d0,d1
        mulu.l  d2,d1
        lsr.l   #8,d1
        add.l   d1,d0
        and.l   d7,d0
        lsl.l   #8,d0
        or.l    d4,d0
.same:  rts

        data
        even
sixteen:        dc.d    16.0
to_4096:        dc.d    256.0                   ; sixteenths of a sample in 4096ths
a_row:          dc.d    4096.0                  ; … and what a slope is of them a row (16 · 256)
a_sixteenth:    dc.d    0.0625
a_half:         dc.d    0.5
a_quarter:      dc.d    0.25
a_little:       dc.d    0.000001
a_shade:        dc.d    0.32                    ; a percent of a lamp, in the 32 shades …
a_base:         dc.d    0.31                    ; … and of what there is without any
a_step:         dc.d    0.0333                  ; a shade, of a colour …
a_least:        dc.d    0.07                    ; … that is this much with none
a_mirror:       dc.d    0.35                    ; so much of what the floor mirrors is seen
a_bias:         dc.d    1500000.0               ; (nearly a point of a lamp's map)
a_tilt:         dc.d    0.5
half_turn:      dc.d    3.141592653589793
nearest:        dc.d    1000000000.0            ; how near a lamp what is a radius nearer than the middle is
middle_near:    dc.d    1.05
nearly:         dc.d    0.9
nearly_level:   dc.d    0.02
least_slant:    dc.d    0.08
crease:         dc.d    0.766                   ; the cosine of 40 degrees
same_way:       dc.d    0.99999
not_down:       dc.d    -0.0005
not_nothing:    dc.d    -0.000001
hardly:         dc.d    0.004
v3_x:           dc.d    1.0,0.0,0.0
v3_z:           dc.d    0.0,0.0,1.0
; What is behind: the colours at the top and at the bottom
backs:          dc.s    10.0,14.0,40.0,44.0,60.0,110.0
                dc.s    3.0,4.0,14.0,20.0,18.0,48.0
                dc.s    84.0,146.0,220.0,226.0,238.0,250.0
                dc.s    38.0,28.0,84.0,252.0,150.0,92.0
                dc.s    255.0,255.0,255.0,255.0,255.0,255.0
                dc.s    0.0,0.0,0.0,0.0,0.0,0.0
                dc.s    0.0,0.0,0.0,0.0,0.0,0.0
tile_dark:      dc.s    70.0,78.0,104.0         ; (in this order)
tile_light:     dc.s    226.0,228.0,236.0
shine_much:     dc.s    3.0,7.0                 ; a shade of a lamp's, in 255ths: some, much
; Sixteen places round one, no two in a row or a column: the outer four and two of the inner first
round_it:       dc.w    -5,-3,3,-5,5,3,-3,5,-1,1,1,-1
                dc.w    -3,-1,1,-4,4,-2,3,1,-1,4,-4,2,-1,-2,2,0,1,2,-2,0
bayer8:         dc.b    5,128,32,160,8,136,40,168,192,64,224,96,200,72,232,104
                dc.b    48,176,16,144,56,184,24,152,240,112,208,80,248,120,216,88
                dc.b    12,140,44,172,5,132,36,164,204,76,236,108,196,68,228,100
                dc.b    60,188,28,156,52,180,20,148,252,124,220,92,244,116,212,84
pic_scrap_head: dc.l    "N68I"                  ; the scrap's picture: a byte a pixel, NovaOS's colours
                dc.w    1,IMGF_INDEXED,0,0,1,0,0,0
                dc.l    32,0,0
sizes:          dc.w    0,0,320,180,640,360,1280,720
pic_buttons:    dc.w    PC_DONE_X,PC_DONE_W
                dc.l    pic_done
                dc.w    PC_SIZE_X,PC_SIZE_W
                dc.l    pic_b_size
                dc.w    PC_BACK_X,PC_BACK_W
                dc.l    pic_b_back
                dc.w    PC_FLOOR_X,PC_FLOOR_W
                dc.l    pic_b_floor
                dc.w    PC_SHINE_X,PC_SHINE_W
                dc.l    pic_b_shine
                dc.w    PC_SAVE_X,PC_SAVE_W
                dc.l    pic_save
                dc.w    PC_COPY_X,PC_COPY_W
                dc.l    pic_copy
                dc.w    -1
size_names:     dc.l    txt_z_window,txt_z_320,txt_z_640,txt_z_1280
back_names:     dc.l    txt_k_night,txt_k_stars,txt_k_day,txt_k_dusk,txt_k_white,txt_k_black,txt_k_clear
floor_names:    dc.l    txt_f_none,txt_f_shadow,txt_f_checks,txt_f_mirror
shine_names:    dc.l    txt_h_dull,txt_h_some,txt_h_much
menu_sizes:     dc.w    M_SIZE
                dc.l    txt_z_window
                dc.w    M_SIZE+1
                dc.l    txt_z_320
                dc.w    M_SIZE+2
                dc.l    txt_z_640
                dc.w    M_SIZE+3
                dc.l    txt_z_1280
                dc.w    -1
menu_backs:     dc.w    M_BACK
                dc.l    txt_k_night
                dc.w    M_BACK+1
                dc.l    txt_k_stars
                dc.w    M_BACK+2
                dc.l    txt_k_day
                dc.w    M_BACK+3
                dc.l    txt_k_dusk
                dc.w    M_BACK+4
                dc.l    txt_k_white
                dc.w    M_BACK+5
                dc.l    txt_k_black
                dc.w    M_BACK+6
                dc.l    txt_k_clear
                dc.w    -1
menu_floors:    dc.w    M_FLOOR
                dc.l    txt_f_none
                dc.w    M_FLOOR+1
                dc.l    txt_f_shadow
                dc.w    M_FLOOR+2
                dc.l    txt_f_checks
                dc.w    M_FLOOR+3
                dc.l    txt_f_mirror
                dc.w    -1
menu_shines:    dc.w    M_SHINE
                dc.l    txt_h_dull
                dc.w    M_SHINE+1
                dc.l    txt_h_some
                dc.w    M_SHINE+2
                dc.l    txt_h_much
                dc.w    -1
png_head:       dc.b    137,"PNG",13,10,26,10
png_ext:        dc.b    ".png",0,0
txt_scrap:      dc.b    "/system/scrap.n68i",0
txt_picture_png: dc.b   "/picture.png",0
txt_t_picture:  dc.b    "Save the Picture As",0
txt_m_picture:  dc.b    "Make a Picture",9,"Cmd+Return",0
txt_nopicture:  dc.b    "Nothing to make a picture of yet",0
txt_making:     dc.b    "Making the picture: ",0
txt_ready:      dc.b    " pixels in 16 million colours. F: the whole screen, Esc: back",0
txt_notyet:     dc.b    "When the picture is ready",0
txt_copied:     dc.b    "Copied: paste it in Paint, Folio or Show (Cmd+V)",0
txt_notcopied:  dc.b    "It could not be copied",0
txt_done:       dc.b    "Done",0
txt_save:       dc.b    "Save",0
txt_copy:       dc.b    "Copy",0
txt_z_window:   dc.b    "Window",0
txt_z_320:      dc.b    "320 × 180",0
txt_z_640:      dc.b    "640 × 360",0
txt_z_1280:     dc.b    "1280 × 720",0
txt_k_night:    dc.b    "Night",0
txt_k_stars:    dc.b    "Stars",0
txt_k_day:      dc.b    "Day",0
txt_k_dusk:     dc.b    "Dusk",0
txt_k_white:    dc.b    "White",0
txt_k_black:    dc.b    "Black",0
txt_k_clear:    dc.b    "Nothing",0
txt_f_none:     dc.b    "No Floor",0
txt_f_shadow:   dc.b    "Shadow",0
txt_f_checks:   dc.b    "Checks",0
txt_f_mirror:   dc.b    "Mirror",0
txt_h_dull:     dc.b    "Dull",0
txt_h_some:     dc.b    "Some Shine",0
txt_h_much:     dc.b    "Much Shine",0
        even

        bss
        even
pic_on:         ds.w    1                       ; the picture is shown, not the views
pic_size:       ds.w    1                       ; which of the sizes
pic_w:          ds.l    1
pic_h:          ds.l    1
pic_mem:        ds.l    1
pic_rgb:        ds.l    1                       ; its pixels: red, green, blue, how much of it is there
pv_mem:         ds.l    1                       ; … as shown in the window, where, and how many rows are
pv_x:           ds.l    1
pv_y:           ds.l    1
pv_w:           ds.l    1
pv_h:           ds.l    1
pv_done:        ds.l    1
pr_going:       ds.w    1                       ; it is being made …
pr_ready:       ds.w    1                       ; … what is worked out once has been
pr_far:         ds.w    1                       ; how much of it, percent
pr_rows:        ds.l    1                       ; the rows made
pr_main:        ds.l    1                       ; the app's stack, and its own
pr_sp:          ds.l    1
pr_beam:        ds.w    1
pr_left:        ds.w    1
pr_until:       ds.w    1
pr_turns:       ds.w    1
pr_mem:         ds.l    1
pr_faces_at:    ds.l    1
pr_angles:      ds.l    1
pr_points:      ds.l    1
pr_pointsm:     ds.l    1
pr_round:       ds.l    1
pr_first:       ds.l    1
pr_maps:        ds.l    1
pr_heads:       ds.l    1
pr_headsm:      ds.l    1
pr_samples:     ds.l    1
pr_back:        ds.l    1
pr_lit:         ds.w    1                       ; the lamps that are
pr_flat:        ds.w    1
pr_mirror:      ds.w    1
pr_ground:      ds.w    1                       ; there is a floor to be seen
pr_clear_back:  ds.w    1
                even
pr_cx:          ds.l    1
pr_cy:          ds.l    1
pr_top:         ds.l    1
pr_radius:      ds.l    2
pr_floor:       ds.l    2
pr_tile:        ds.l    2                       ; 1 / a tile's side
pr_mapscale:    ds.l    2
pr_scale:       ds.l    2
pr_base:        ds.l    2
pr_m:           ds.l    18                      ; the camera's ways: across, up, away
pr_way:         ds.l    6
pr_from:        ds.l    6
pr_eye:         ds.l    6
pr_at:          ds.l    6
pr_mid:         ds.l    4
pr_mapslope:    ds.l    2
pr_x0:          ds.l    1                       ; the pixels of a band with anything in them: from, to before
pr_x1:          ds.l    1
pr_row_floor:   ds.w    1                       ; there is floor in this row (2: only shadows of it)
                even
pr_full:        ds.l    6                       ; the light on it where all lamps reach …
pr_dark:        ds.l    6                       ; … and the tiles' colours there: a dark one, how much lighter a light
pr_light_on:    ds.l    6                       ;   one is (in this order)
pr_fadet:       ds.l    2
fr_at:          ds.l    20                      ; a row of it, for x, then y, in tiles: the first pixel, the step (and
                                                ;   without its sign); what one up is there, and that's step
fr_place:       ds.l    8                       ; … x, y of the first pixel, and the step
fr_u:           ds.l    4                       ; a pixel's place, in tiles
fr_reach:       ds.l    2*LAMPS                 ; … and how much of each lamp comes there
pr_along:       ds.l    2
pr_down:        ds.l    2                       ; 1 / how the way goes down
pr_fade:        ds.l    2
pr_much:        ds.l    2
pr_check:       ds.l    2
pr_wide:        ds.l    4
pr_lift:        ds.l    6
pr_normal:      ds.l    6
pr_sums:        ds.l    6                       ; (in this order)
pr_shines:      ds.l    6
pr_unshadowed:  ds.l    2
pr_sight:       ds.l    6
pr_facing:      ds.l    2
pr_turned:      ds.l    2
pr_comes:       ds.l    2
pr_tiled:       ds.l    6
pr_floor_rgb:   ds.l    6
pr_behind_rgb:  ds.l    8
pr_out:         ds.l    8
pr_sum:         ds.l    8
rd_share:       ds.l    6
rd_at:          ds.l    6
v3_a:           ds.l    6
v3_b:           ds.l    6
fc_1:           ds.l    6                       ; a face's sides and first corner (in this order)
fc_2:           ds.l    6
fc_3:           ds.l    6
fc_p:           ds.l    6
fc_n:           ds.l    6
pf_at:          ds.l    1
pf_line:        ds.l    1
pf_w:           ds.l    1
pf_r0:          ds.l    1
pf_r1:          ds.l    1
pf_row:         ds.l    1
pf_last:        ds.l    1
pf_split:       ds.l    1
pf_slope:       ds.l    2
pf_long:        ds.l    1
pf_short:       ds.l    1
pf_down:        ds.l    1
pf_near:        ds.l    1
pf_to:          ds.l    1
pf_near_only:   ds.w    1
pf_swap:        ds.w    1
mx_ids:         ds.l    16                      ; (in this order)
mx_n:           ds.w    16
mx_x:           ds.w    16
mx_y:           ds.w    16
pr_lamps:       ds.b    LP_SIZE*LAMPS
pr_colours:     ds.b    256*12
png_mem:        ds.l    1
full_mem:       ds.l    1                       ; the whole screen's pixels, the picture's size there (in this order)
full_w:         ds.l    1
full_h:         ds.l    1
full_dx:        ds.l    1
full_dy:        ds.l    1
chunk_at:       ds.l    1
crc_table:      ds.l    256
pr_stack:       ds.b    PR_STACK+16
        even

        text
