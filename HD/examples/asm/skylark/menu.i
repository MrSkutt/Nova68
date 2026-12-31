; menu.i – Skylark's start: the ship flies about by itself over the villages, with the game's name and what one can choose.
; What is chosen is kept in skylark.cfg, with how many postcards have been delivered.

M_TITLE         equ     0                       ; mode
M_POST          equ     1
M_RINGS         equ     2

I_POST          equ     0                       ; the lines
I_RINGS         equ     1
I_PLANE         equ     2
I_TIME          equ     3
I_WEATHER       equ     4
I_UP            equ     5
I_MUSIC         equ     6
I_END           equ     7
ITEMS           equ     8
MENU_ROW        equ     13
MENU_COLUMN     equ     3

CFG_MAGIC       equ     $534B594C               ; "SKYL"
CFG_OLD         equ     24                      ; (so much of it there was at first)
CFG_SIZE        equ     52

        text
settings_load:
        move.l  #CFG_MAGIC,cfg
        lea     cfg_rules,a0
        bsr.s   rules_new
        lea     name_cfg,a0
        lea     cfg_read,a1
        moveq   #CFG_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #CFG_OLD,d0
        blt.s   .done
        lea     cfg_read,a0
        cmp.l   #CFG_MAGIC,(a0)
        bne.s   .done
        moveq   #(CFG_OLD/4)-1,d1
        cmp.l   #CFG_SIZE,d0
        blt.s   .old
        moveq   #(CFG_SIZE/4)-1,d1
.old:   lea     cfg,a1
.each:  move.l  (a0)+,(a1)+
        dbf     d1,.each
        lea     cfg_rules,a0                    ; any that cannot be is as new
.check: move.l  (a0)+,d0
        beq.s   .done
        move.l  d0,a1
        movem.w (a0)+,d1-d2
        cmp.w   (a1),d1
        bhi.s   .check
        move.w  d2,(a1)
        bra.s   .check
.done:  rts

; Those from A0 on in cfg_rules as they came
rules_new:
        move.l  (a0)+,d0
        beq.s   .done
        move.l  d0,a1
        movem.w (a0)+,d1-d2
        move.w  d2,(a1)
        bra.s   rules_new
.done:  rts

; Where the best time of the rings is, with the aircraft one flies: A0
best_time:
        lea     best,a0
        cmp.w   #BIPLANE,cfg_plane
        bne.s   .is
        addq.l  #4,a0
.is:    rts

settings_save:
        lea     name_cfg,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d1
        lea     cfg,a0
        moveq   #CFG_SIZE,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.no:    rts

; A line of words, A0, over the ground for a while
say:    move.l  a0,said
        move.w  #200,said_left
        rts

; ── What is pressed ────────────────────────────────────────────────────────────

; → stick_x, stick_y (−256 … 256; up is less than 0), buttons, and pressed: what was not held the last time
controls:
        lea     INP+INP_PAD,a0
        moveq   #0,d7
        move.w  PAD_BUTTONS(a0),d7
        btst    #4,INP+INP_KEYS+5               ; Space is X
        beq.s   .no_space
        or.w    #4,d7
.no_space:
        move.w  d7,buttons
        move.w  PAD_LX(a0),d0
        asr.w   #7,d0
        move.w  PAD_LY(a0),d1
        asr.w   #7,d1
        move.w  d0,d2                           ; (a stick is never quite still)
        bpl.s   .positive
        neg.w   d2
.positive:
        cmp.w   #40,d2
        bhs.s   .turns
        moveq   #0,d0
.turns: move.w  d1,d2
        bpl.s   .positive_2
        neg.w   d2
.positive_2:
        cmp.w   #40,d2
        bhs.s   .climbs
        moveq   #0,d1
.climbs:
        btst    #12,d7                          ; the arrow keys: PAD_LEFT, PAD_RIGHT, PAD_UP, PAD_DOWN
        beq.s   .not_left
        move.w  #-256,d0
.not_left:
        btst    #13,d7
        beq.s   .not_right
        move.w  #256,d0
.not_right:
        btst    #10,d7
        beq.s   .not_up
        move.w  #-256,d1
.not_up:
        btst    #11,d7
        beq.s   .not_down
        move.w  #256,d1
.not_down:
        cmp.w   #-160,d1                        ; a stick chooses in the menu too
        bge.s   .stick_up
        or.w    #$0400,d7
.stick_up:
        cmp.w   #160,d1
        ble.s   .stick_down
        or.w    #$0800,d7
.stick_down:
        cmp.w   #-160,d0
        bge.s   .stick_left
        or.w    #$1000,d7
.stick_left:
        cmp.w   #160,d0
        ble.s   .stick_right
        or.w    #$2000,d7
.stick_right:
        btst    #1,INP+INP_KEYS+5               ; Esc, and I
        beq.s   .no_esc
        bset    #16,d7
.no_esc:
        btst    #4,INP+INP_KEYS+1
        beq.s   .no_i
        bset    #17,d7
.no_i:  move.l  held,d6
        move.l  d7,held
        not.l   d6
        and.l   d7,d6
        move.w  d6,pressed
        btst    #17,d6                          ; I: up and down the other way round
        beq.s   .same_way
        eor.w   #1,cfg_swapped
        lea     txt_climbs,a0
        tst.w   cfg_swapped
        beq.s   .say
        lea     txt_dives,a0
.say:   bsr     say
.same_way:
        tst.w   cfg_swapped
        beq.s   .as_is
        neg.w   d1
.as_is: move.w  d0,stick_x
        move.w  d1,stick_y
        cmp.w   #M_TITLE,mode
        beq.s   menu
        btst    #16,d6                          ; Esc: back to the start
        beq.s   .on
        bsr     settings_save
        bsr     to_title
.on:    rts

; ── The start ──────────────────────────────────────────────────────────────────

; The ship flies on by itself
to_title:
        move.w  #M_TITLE,mode
        clr.w   sight_is
        clr.w   said_left
        bsr     put_rings
        bra     next_village

menu:   tst.w   book_open
        bne     book
        bsr     code_step
        beq.s   .no_code
        move.w  #1,book_open
        clr.w   book_line
        clr.w   chosen
        bsr     bell
        bra     by_itself
.no_code:
        btst    #16,d6
        beq.s   .no_esc
.end:   bsr     settings_save
        move.w  #1,leaving
        rts
.no_esc:
        moveq   #0,d5
        move.w  chosen,d5
        btst    #10,d6
        beq.s   .not_up
        subq.w  #1,d5
        bpl.s   .not_up
        moveq   #ITEMS-1,d5
.not_up:
        btst    #11,d6
        beq.s   .not_down
        addq.w  #1,d5
        cmp.w   #ITEMS,d5
        blo.s   .not_down
        moveq   #0,d5
.not_down:
        cmp.w   chosen,d5
        beq.s   .same
        move.w  d5,chosen
        bsr     tick
.same:  moveq   #0,d4                           ; D4 one on, or one back
        move.w  d6,d0
        and.w   #$2085,d0                       ; right, Return, Z or A, Space or X
        beq.s   .not_on
        moveq   #1,d4
.not_on:
        btst    #12,d6
        beq.s   .not_back
        moveq   #-1,d4
.not_back:
        tst.w   d4
        beq     by_itself
        move.w  d6,d0
        and.w   #$3000,d0                       ; (left and right only change things)
        beq.s   .enter
        cmp.w   #I_PLANE,d5
        blo     by_itself
        cmp.w   #I_END,d5
        beq     by_itself
.enter: move.w  d5,d0
        beq     to_post
        subq.w  #I_RINGS,d0
        beq     to_rings
        cmp.w   #I_END,d5
        beq     .end
        lea     menu_lines,a0
        bsr.s   change_line
        cmp.w   #I_PLANE,d5
        bne.s   .light
        bsr     plane_load
.light: bsr     day_now
        bra.s   by_itself

; Line D5 of the lines at A0: its next choice (D4 = 1), or the one before it (−1)
change_line:
        move.w  d5,d0
        mulu.w  #12,d0
        add.w   d0,a0
        move.l  4(a0),a1                        ; what it changes, and how many choices there are
        move.w  (a1),d0
        add.w   d4,d0
        bpl.s   .least
        move.w  8(a0),d0
        subq.w  #1,d0
.least: cmp.w   8(a0),d0
        blo.s   .most
        moveq   #0,d0
.most:  move.w  d0,(a1)
        bra     tick

; It flies by itself: towards a village, and over it
by_itself:
        movem.l goal,d0-d2
        sub.l   pos_x,d0
        sub.l   pos_y,d1
        moveq   #11,d3
        lsl.l   d3,d0
        asr.l   d3,d0
        lsl.l   d3,d1
        asr.l   d3,d1
        move.l  d2,d7
        move.l  d0,d5
        move.l  d1,d6
        move.l  yaw,d0
        bsr     way
        fmove.l d5,fp0                          ; to the right: x · cos + y · sin, and ahead: y · cos − x · sin
        fmul.d  way_cos,fp0
        fmove.l d6,fp1
        fmul.d  way_sin,fp1
        fadd.x  fp1,fp0
        fmove.l fp0,d0
        fmove.l d6,fp0
        fmul.d  way_cos,fp0
        fmove.l d5,fp1
        fmul.d  way_sin,fp1
        fsub.x  fp1,fp0
        fmove.l fp0,d1
        move.l  d0,d2
        bpl.s   .right
        neg.l   d2
.right: move.l  d1,d3
        bpl.s   .ahead
        neg.l   d3
.ahead: add.l   d2,d3
        cmp.l   #2*TILE,d3
        blo.s   .there
        muls.l  #300,d0
        asr.l   #8,d3
        addq.l  #1,d3
        divs.l  d3,d0
        asr.l   #8,d0
        tst.l   d1                              ; (behind it: as much as it can)
        bpl.s   .turn
        move.l  #150,d2
        tst.l   d0
        bpl.s   .round
        neg.l   d2
.round: move.l  d2,d0
.turn:  cmp.l   #150,d0
        ble.s   .not_much
        move.l  #150,d0
.not_much:
        cmp.l   #-150,d0
        bge.s   .not_less
        move.l  #-150,d0
.not_less:
        move.w  d0,stick_x
        sub.l   pos_z,d7                        ; up or down
        asr.l   #5,d7
        neg.l   d7
        cmp.l   #90,d7
        ble.s   .not_down_much
        moveq   #90,d7
.not_down_much:
        cmp.l   #-130,d7
        bge.s   .not_up_much
        move.l  #-130,d7
.not_up_much:
        move.w  d7,stick_y
        clr.w   buttons
        rts
.there: bsr     next_village
        clr.w   stick_x
        clr.w   stick_y
        clr.w   buttons
        rts

; Another village to fly over
next_village:
        bsr     random
        and.l   #$FFFF,d0
        divu.w  #VILLAGES-1,d0
        swap    d0
        addq.w  #1,d0
        add.w   auto_to,d0
        cmp.w   #VILLAGES,d0
        blo.s   .is
        sub.w   #VILLAGES,d0
.is:    move.w  d0,auto_to
        lsl.w   #4,d0
        lea     villages,a0
        movem.l (a0,d0.w),d0-d2
        add.l   #5200,d2
        movem.l d0-d2,goal
        rts

; The post: from where the ship is
to_post:
        move.w  #M_POST,mode
        clr.w   bag_is
        clr.w   sight_is
        clr.w   card_step
        move.l  clock,d0
        add.l   #900,d0
        move.l  d0,help_until
        bra     tick

; The rings: from behind the first one, always in the evening
to_rings:
        move.w  #M_RINGS,mode
        move.w  #FINE,weather
        clr.w   grey
        clr.w   rain_now
        move.l  #REACH,reach_most
        move.l  #REACH,reach_want
        move.l  clock,d0
        add.l   #600,d0
        move.l  d0,help_until
        bsr     begin
        bsr     day_now
        bra     tick

; ── The words ──────────────────────────────────────────────────────────────────

; Which letters: the ROM's, white; from 128 on the same in another colour. at: A1 = column D0 on row D1
; at_half: the same, D1 in half rows (there are two layers, and the other one is half a row further down)
at_half:
        lea     hud_map,a1
        lsr.w   #1,d1
        bcc.s   at_in
        lea     hud_map_2,a1
        bra.s   at_in
at:     lea     hud_map,a1
at_in:  mulu.w  #HUD_W,d1
        add.w   d1,d0
        lea     (a1,d0.w*2),a1
        rts

; The words A0 from A1 on; with D2 added to each letter; as capitals
write:  moveq   #0,d2
write_in:
        moveq   #0,d0
.each:  move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #"a",d0
        blo.s   .capital
        cmp.b   #"z",d0
        bhi.s   .capital
        sub.b   #$20,d0
.capital:
        add.w   d2,d0
        move.w  d0,(a1)+
        sub.w   d2,d0
        bra.s   .each
.end:   rts

; The words A0 in the middle of row D1 (in half rows)
write_middle:
        move.l  a0,a2
        moveq   #0,d0
.long:  tst.b   (a2)+
        beq.s   .end
        addq.w  #1,d0
        bra.s   .long
.end:   neg.w   d0
        add.w   #HUD_W,d0
        lsr.w   #1,d0
        bsr.s   at_half
        bra.s   write

; Two figures
write_two:
        divu.w  #10,d0
        add.w   #"0",d0
        move.w  d0,(a1)+
        swap    d0
        add.w   #"0",d0
        move.w  d0,(a1)+
        rts

; The number D0
write_number:
        lea     figures+12,a0
        clr.b   -(a0)
.each:  divul.l #10,d1:d0
        add.b   #"0",d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .each
        bra.s   write

; Frames, D0, as minutes, seconds and tenths
write_time:
        divul.l #60,d1:d0
        move.l  d1,-(sp)
        divul.l #60,d1:d0
        move.l  d1,-(sp)
        bsr.s   write_two
        move.w  #":",(a1)+
        move.l  (sp)+,d0
        bsr.s   write_two
        move.w  #".",(a1)+
        move.l  (sp)+,d0
        divu.w  #6,d0
        add.w   #"0",d0
        move.w  d0,(a1)+
        rts

words:  lea     hud_map,a0
        move.w  #(HUD_W*23)-1,d0                ; (both)
.clear: clr.l   (a0)+
        dbf     d0,.clear
        tst.w   said_left                       ; what is said for a while
        beq.s   .quiet
        subq.w  #1,said_left
        move.l  said,a0
        moveq   #36,d1
        bsr     write_middle
.quiet: move.w  mode,d0
        beq     .title
        cmp.w   #M_RINGS,d0
        beq     .rings
        ; the post: who it is to, what time it is and how far there
        moveq   #1,d0
        moveq   #0,d1
        bsr     at
        lea     txt_to,a0
        bsr     write
        move.l  a1,a4
        bsr     card_here
        move.l  a4,a1
        move.l  C_TO(a0),d0
        lea     village_names,a0
        move.l  (a0,d0.w*4),a0
        bsr     write
        moveq   #20,d0
        moveq   #0,d1
        bsr     at
        moveq   #0,d0
        move.w  day_time,d0
        mulu.l  #1440,d0
        clr.w   d0
        swap    d0
        divu.w  #60,d0
        move.l  d0,d3
        and.l   #$FFFF,d0
        bsr     write_two
        move.w  #":",(a1)+
        clr.w   d3
        swap    d3
        move.l  d3,d0
        bsr     write_two
        moveq   #32,d0
        moveq   #0,d1
        bsr     at
        move.l  goal_away,d0                    ; a tile is a hundred metres
        moveq   #14,d1
        lsr.l   d1,d0
        divu.w  #10,d0
        move.l  d0,d3
        and.l   #$FFFF,d0
        bsr     write_number
        move.w  #".",(a1)+
        clr.w   d3
        swap    d3
        move.l  d3,d0
        bsr     write_number
        lea     txt_km,a0
        bsr     write
        move.l  clock,d0
        cmp.l   help_until,d0
        bhs.s   .done
        tst.w   said_left
        bne.s   .done
        lea     txt_keys,a0
        moveq   #40,d1
        bsr     write_middle
        lea     txt_throw,a0
        moveq   #37,d1
        bra     write_middle
.done:  rts

.rings: moveq   #1,d0
        moveq   #0,d1
        bsr     at
        lea     txt_ring,a0
        bsr     write
        moveq   #0,d0
        move.w  next_ring,d0
        addq.w  #1,d0
        bsr     write_two
        lea     txt_of,a0
        bsr     write
        moveq   #17,d0
        moveq   #0,d1
        bsr     at
        move.l  taken,d0
        bsr     write_time
        bsr     best_time
        tst.l   (a0)
        beq.s   .no_best
        moveq   #27,d0
        moveq   #0,d1
        bsr     at
        lea     txt_best,a0
        bsr     write
        bsr     best_time
        move.l  (a0),d0
        bsr     write_time
.no_best:
        move.l  clock,d0
        cmp.l   help_until,d0
        bhs.s   .done
        tst.w   said_left
        bne.s   .done
        lea     txt_keys,a0
        moveq   #40,d1
        bra     write_middle

.title: tst.w   book_open
        bne     book_words
        lea     menu_lines,a3
        lea     menu_choices,a5
        moveq   #ITEMS,d6
        moveq   #MENU_ROW,d5
        moveq   #2*11,d4
        move.w  chosen,d3
        bsr.s   lines_out
        tst.l   delivered                       ; and what has been done
        beq.s   .no_cards
        moveq   #MENU_COLUMN,d0
        moveq   #37,d1
        bsr     at_half
        move.l  delivered,d0
        bsr     write_number
        lea     txt_postcards,a0
        bsr     write
        move.l  on_square,d0
        bsr     write_number
        lea     txt_on_square,a0
        bsr     write
.no_cards:
        bsr     best_time
        tst.l   (a0)
        beq.s   .no_rings
        moveq   #MENU_COLUMN,d0
        moveq   #40,d1
        bsr     at_half
        lea     txt_rings,a0
        bsr     write
        bsr     best_time
        move.l  (a0),d0
        bra     write_time
.no_rings:
        rts

; D6 lines at A3 from half row D5 on: line D3 in another colour, and D4 bytes on what each is set to, of the choices at A5
lines_out:
        moveq   #0,d7
.line:  moveq   #MENU_COLUMN,d0
        move.w  d7,d1                           ; (a row and a half each)
        add.w   d7,d1
        add.w   d7,d1
        add.w   d5,d1
        bsr     at_half
        moveq   #0,d2
        cmp.w   d3,d7
        bne.s   .white
        move.w  #128,d2
.white: move.l  (a3),a0
        move.l  a1,a4
        bsr     write_in
        tst.l   4(a3)
        beq.s   .none
        lea     (a4,d4.w),a1
        move.l  4(a3),a0
        move.w  (a0),d0
        moveq   #0,d1
        move.w  10(a3),d1
        add.w   d0,d1
        move.l  (a5,d1.w*4),a0
        bsr     write_in
.none:  lea     12(a3),a3
        addq.w  #1,d7
        cmp.w   d6,d7
        blo.s   .line
        rts

; The game's name: seven letters, each a sprite, that move a little
name_out:
        lea     VID+VID_SPRITE,a0
        lea     title,a1
        moveq   #0,d7
        cmp.w   #M_TITLE,mode
        bne.s   .off
        tst.w   book_open                       ; (the notebook lies over it)
        beq.s   .letter
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #7,d7
        blo.s   .off
        rts
.letter:
        move.w  d7,d0
        mulu.w  #54,d0
        add.w   #(SW-(7*54)-10)/2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.l  clock,d1
        mulu.w  #300,d1
        move.w  d7,d2
        mulu.w  #5200,d2
        add.w   d2,d1
        ext.l   d1
        fmove.l d1,fp0
        fmul.d  so_angle,fp0
        fsin.x  fp0,fp0
        fmul.l  #3*65536,fp0
        fmove.l fp0,d1
        add.l   #38<<16,d1
        move.l  d1,SPR_Y(a0)
        move.l  a1,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        lea     4096(a1),a1
        addq.w  #1,d7
        cmp.w   #7,d7
        blo     .letter
        rts

sprites_off:
        lea     VID+VID_SPRITE,a0
        moveq   #CARD_SPRITE+(CARD_W/32)-1,d0
.each:  clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.each
        rts

        data
        even
; each line: its words, what it changes (0: nothing), how many choices, and the first of them in menu_choices
menu_lines:     dc.l    txt_post,0
                dc.w    0,0
                dc.l    txt_rings_line,0
                dc.w    0,0
                dc.l    txt_plane,cfg_plane
                dc.w    2,12
                dc.l    txt_time,time_rule
                dc.w    6,0
                dc.l    txt_weather,weather_rule
                dc.w    2,6
                dc.l    txt_up,cfg_swapped
                dc.w    2,8
                dc.l    txt_music,cfg_quiet
                dc.w    2,10
                dc.l    txt_end,0
                dc.w    0,0
menu_choices:   dc.l    txt_goes,txt_clock,txt_morning,txt_day,txt_evening,txt_night
                dc.l    txt_changes,txt_fine, txt_up_climbs,txt_up_dives, txt_on,txt_off
                dc.l    txt_biplane,txt_jet
; each setting: how many choices it has, and which it is as new
cfg_rules:      dc.l    cfg_swapped
                dc.w    2,0
                dc.l    time_rule
                dc.w    6,0
                dc.l    weather_rule
                dc.w    2,0
                dc.l    cfg_quiet
                dc.w    2,0
                dc.l    cfg_plane
                dc.w    PLANES,0
opt_rules:      dc.l    opt_speed               ; (those in the notebook)
                dc.w    4,1
                dc.l    opt_turns
                dc.w    3,1
                dc.l    opt_camera
                dc.w    3,1
                dc.l    opt_engine
                dc.w    3,2
                dc.l    opt_day
                dc.w    4,1
                dc.l    opt_weather
                dc.w    3,1
                dc.l    opt_bag
                dc.w    2,0
                dc.l    opt_square
                dc.w    3,1
                dc.l    opt_ring
                dc.w    2,0
                dc.l    opt_arrow
                dc.w    2,0
                dc.l    opt_rings
                dc.w    2,0
                dc.l    0
txt_post:       dc.b    "FLY THE POST",0
txt_rings_line: dc.b    "THE TWELVE RINGS",0
txt_plane:      dc.b    "AIRCRAFT",0
txt_biplane:    dc.b    "BIPLANE",0
txt_jet:        dc.b    "JET",0
txt_time:       dc.b    "TIME",0
txt_weather:    dc.b    "WEATHER",0
txt_up:         dc.b    "ARROW UP",0
txt_music:      dc.b    "MUSIC",0
txt_end:        dc.b    "THE END",0
txt_goes:       dc.b    "GOES BY",0
txt_clock:      dc.b    "AS IT IS NOW",0
txt_morning:    dc.b    "MORNING",0
txt_day:        dc.b    "DAY",0
txt_evening:    dc.b    "EVENING",0
txt_night:      dc.b    "NIGHT",0
txt_changes:    dc.b    "CHANGES",0
txt_fine:       dc.b    "ALWAYS FINE",0
txt_up_climbs:  dc.b    "CLIMBS",0
txt_up_dives:   dc.b    "DIVES",0
txt_on:         dc.b    "ON",0
txt_off:        dc.b    "OFF",0
txt_climbs:     dc.b    "ARROW UP CLIMBS",0
txt_dives:      dc.b    "ARROW UP DIVES",0
txt_to:         dc.b    "TO ",0
txt_km:         dc.b    " KM",0
txt_throw:      dc.b    "SPACE THROWS THE POST DOWN",0
txt_postcards:  dc.b    " POSTCARDS, ",0
txt_on_square:  dc.b    " ON THE SQUARE",0
txt_rings:      dc.b    "THE RINGS IN ",0
name_cfg:       dc.b    "skylark.cfg",0
                even
title:          incbin  "title.bin"

        bss
        even
cfg:            ds.l    1                       ; what is kept: CFG_MAGIC, …
cfg_swapped:    ds.w    1                       ; … 1: the arrow up dives
time_rule:      ds.w    1                       ; … T_GOES …
weather_rule:   ds.w    1                       ; … 1: always fine
cfg_quiet:      ds.w    1                       ; … 1: no music
delivered:      ds.l    1
on_square:      ds.l    1
best:           ds.l    1                       ; the rings: with the jet, …
best_biplane:   ds.l    1                       ; … and with the biplane
cfg_plane:      ds.w    1                       ; BIPLANE, JET
opt_speed:      ds.w    1                       ; the notebook's: what they mean is in notebook.i
opt_turns:      ds.w    1
opt_camera:     ds.w    1
opt_engine:     ds.w    1
opt_day:        ds.w    1
opt_weather:    ds.w    1
opt_bag:        ds.w    1
opt_square:     ds.w    1
opt_ring:       ds.w    1
opt_arrow:      ds.w    1
opt_rings:      ds.w    1
cfg_read:       ds.b    CFG_SIZE
held:           ds.l    1
said:           ds.l    1
help_until:     ds.l    1
figures:        ds.b    12
mode:           ds.w    1
chosen:         ds.w    1
leaving:        ds.w    1
auto_to:        ds.w    1
pressed:        ds.w    1
buttons:        ds.w    1
stick_x:        ds.w    1
stick_y:        ds.w    1
said_left:      ds.w    1
