; {name}
;
; Catch the falling stars and keep away from the rocks. The arrows (or a controller's d-pad or left
; stick) fly the ship; Space (or the A button) starts. Every 100 points everything falls faster.
; Esc on the title leaves.
;
; Made from Nova 68's game template, to be made your own:
;   - The pictures are the .n68i files beside this one. Open one in the sprite editor (Graphics →
;     Sprite Editor) or in NovaOS's Paint, draw your own, save, and build again: incbin takes them
;     as they are. Each has its colours in a place of its own in the palette (the ship from 16, the
;     star 32, the rock 48, the explosion 64), which the sprite editor keeps when it saves.
;   - The numbers under SETTINGS change how it plays.
;   - Each part below says what it does. The manual (Help → The Manual) has the rest: the video
;     chip's sprites and layers, the sound chip, the controllers, the ROM's calls.
;
; Build and run: F5 in the editor, Alt+X in NovaOS's, or rmac -p -m68040 -i<the sdk> "{name}.s"

        include "nova68.i"

; ── SETTINGS ──────────────────────────────────────────────────────────
START_LIVES     equ     3               ; ships at the start
STARS           equ     4               ; stars falling at once (up to 10)
ROCKS           equ     4               ; rocks falling at once (up to 10)
SHIP_SPEED      equ     $28000          ; how fast the ship flies: 2.5 pixels a frame (16.16)
FALL_SPEED      equ     $CCCC           ; how fast things fall at the start: 0.8 (16.16)
FASTER          equ     $4000           ; how much faster at each new level: 0.25
LEVEL_POINTS    equ     100             ; points for each new level
STAR_POINTS     equ     10              ; points for a star

; Sprites: 0 the ship, 10–19 the stars, 20–29 the rocks, 30 the explosion
SP_SHIP         equ     0
SP_STAR         equ     10
SP_ROCK         equ     20
SP_BOOM         equ     30

SKY             equ     50              ; dots in the sky
W               equ     320             ; the screen: mode 0, a byte a pixel
H               equ     180

; Keys held: INP_KEYS has a bit for each, bit n & 7 of byte n / 8
K_SPACE         equ     INP_KEYS+(KEY_SPACE>>3)
K_RETURN        equ     INP_KEYS+(KEY_RETURN>>3)
K_ESC           equ     INP_KEYS+(KEY_ESC>>3)

; The colours of the sky and the text: 1–7 (the pictures have 16 and on)
C_SKY           equ     1
C_FAR           equ     2
C_NEAR          equ     3
C_WHITE         equ     4
C_GOLD          equ     5
C_CYAN          equ     6
C_RED           equ     7

        text

start:
        lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180, a byte a pixel
        move.l  #screen1,VID_BITMAP(a5)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        move.l  #screen2,back                   ; drawn in the one not shown
        bsr     set_colours
        bsr     all_off
        bsr     sky_start
        bsr     load_best
        lea     title_text,a0                   ; the title in capitals
        bsr     upper

; ── THE GAME: the title, a game, game over, and again ─────────────────
main:   bsr     title_screen
        bsr     play_game
        bsr     game_over
        bra.s   main

; ── The title screen ──────────────────────────────────────────────────
title_screen:
        bsr     all_off
        move.l  #FALL_SPEED,speed
        bsr     wait_let_go
        clr.l   clock
.frame: bsr     draw_sky
        ; the ship bobbing in the middle
        move.l  clock,d0
        lsr.l   #1,d0                           ; (a turn in 128 frames)
        and.w   #63,d0
        lea     bob,a0
        move.b  (a0,d0.w),d2
        ext.w   d2
        ext.l   d2
        add.l   #118,d2
        swap    d2
        move.l  #160<<16,d1
        moveq   #SP_SHIP,d0
        bsr     sprite_at
        move.l  clock,d1
        lsr.l   #2,d1
        and.l   #1,d1
        lea     ship,a1
        bsr     sprite_frame
        ; the texts
        lea     title_text,a0
        moveq   #40,d2
        moveq   #C_GOLD,d3
        moveq   #STYLE_BOLD,d4
        bsr     centred
        lea     txt_catch,a0
        moveq   #66,d2
        moveq   #C_NEAR,d3
        moveq   #0,d4
        bsr     centred
        lea     txt_keep,a0
        moveq   #78,d2
        bsr     centred
        btst    #5,clock+3                      ; (on and off every 32 frames)
        bne.s   .nopress
        lea     txt_press,a0
        move.l  #146,d2
        moveq   #C_CYAN,d3
        bsr     centred
.nopress:
        lea     txt_best,a0                     ; "BEST 120"
        move.l  best,d0
        bsr     with_number
        move.l  #164,d2
        moveq   #C_WHITE,d3
        bsr     centred
        bsr     next_frame
        bsr     controls
        lea     INP,a0
        btst    #KEY_ESC&7,K_ESC(a0)
        bne.s   .leave
        btst    #0,d0                           ; (PAD_A: Space, Return, A or Start)
        beq     .frame
        lea     sfx_start,a0
        bra     sfx
.leave: moveq   #0,d1                           ; Esc: back to NovaOS (or the ROM)
        rom     ROM_EXIT

; ── A game ────────────────────────────────────────────────────────────
play_game:
        clr.l   score
        move.l  #START_LIVES,lives
        move.l  #1,level
        move.l  #FALL_SPEED,speed
        move.l  #60,safe                        ; frames the ship cannot be hit (it blinks)
        clr.l   boom
        move.l  #160<<16,ship_x
        move.l  #150<<16,ship_y
        moveq   #STARS-1,d7
.stars: move.l  d7,d0
        bsr     new_star
        dbf     d7,.stars
        moveq   #ROCKS-1,d7
.rocks: move.l  d7,d0
        bsr     new_rock
        dbf     d7,.rocks

.frame: bsr     draw_sky
        ; The ship: flown with the arrows, the d-pad or the stick, kept on the screen
        bsr     controls
        move.l  ship_x,d1
        move.l  ship_y,d2
        btst    #12,d0                          ; PAD_LEFT
        beq.s   .nol
        sub.l   #SHIP_SPEED,d1
.nol:   btst    #13,d0                          ; PAD_RIGHT
        beq.s   .nor
        add.l   #SHIP_SPEED,d1
.nor:   btst    #10,d0                          ; PAD_UP
        beq.s   .nou
        sub.l   #SHIP_SPEED,d2
.nou:   btst    #11,d0                          ; PAD_DOWN
        beq.s   .nod
        add.l   #SHIP_SPEED,d2
.nod:   move.l  #8<<16,d3                       ; on the screen
        move.l  #(W-8)<<16,d4
        bsr     clamp
        move.l  d1,d5
        move.l  d2,d1
        move.l  #24<<16,d3
        move.l  #(H-8)<<16,d4
        bsr     clamp
        move.l  d1,d2
        move.l  d5,d1
        move.l  d1,ship_x
        move.l  d2,ship_y
        moveq   #SP_SHIP,d0
        bsr     sprite_at
        move.l  clock,d1
        lsr.l   #2,d1
        and.l   #1,d1
        lea     ship,a1
        bsr     sprite_frame
        tst.l   safe                            ; blinking while it cannot be hit
        beq.s   .sure
        subq.l  #1,safe
        move.l  safe,d1
        lsr.l   #2,d1
        and.l   #1,d1
        moveq   #SP_SHIP,d0
        bsr     sprite_onoff
.sure:
        ; The stars and the rocks fall; one that has fallen out comes again from the top
        moveq   #STARS-1,d7
.fall:  move.l  d7,d0
        lea     star_y,a0
        lea     star_v,a1
        bsr     fall
        cmp.l   #196<<16,(a0,d7.w*4)
        blt.s   .in
        move.l  d7,d0
        bsr     new_star
.in:    move.l  d7,d0
        add.w   #SP_STAR,d0
        lea     star_x,a0
        move.l  (a0,d7.w*4),d1
        lea     star_y,a0
        move.l  (a0,d7.w*4),d2
        bsr     sprite_at
        move.l  clock,d1                        ; its sparkle going round
        divul.l #6,d2:d1
        add.l   d7,d1
        and.l   #3,d1
        lea     star,a1
        bsr     sprite_frame
        dbf     d7,.fall

        moveq   #ROCKS-1,d7
.rfall: move.l  d7,d0
        lea     rock_y,a0
        lea     rock_v,a1
        bsr     fall
        cmp.l   #196<<16,(a0,d7.w*4)
        blt.s   .rin
        move.l  d7,d0
        bsr     new_rock
.rin:   move.l  d7,d0
        add.w   #SP_ROCK,d0
        lea     rock_x,a0
        move.l  (a0,d7.w*4),d1
        lea     rock_y,a0
        move.l  (a0,d7.w*4),d2
        bsr     sprite_at
        moveq   #0,d1
        lea     rock,a1
        bsr     sprite_frame
        lea     rock_s,a0                       ; turning as it falls
        move.w  (a0,d7.w*2),d1
        lea     VID+VID_SPRITE,a1
        lsl.w   #5,d0
        add.w   d1,SPR_ANGLE(a1,d0.w)
        dbf     d7,.rfall

        ; A star caught: points, and a new level now and then
        moveq   #STARS-1,d7
.catch: move.l  d7,d1
        add.w   #SP_STAR,d1
        bsr     ship_touches
        beq.s   .nocatch
        add.l   #STAR_POINTS,score
        lea     sfx_coin,a0
        bsr     sfx
        move.l  d7,d0
        bsr     new_star
        move.l  level,d0                        ; the next level at level × LEVEL_POINTS
        mulu.w  #LEVEL_POINTS,d0
        cmp.l   score,d0
        bgt.s   .nocatch
        addq.l  #1,level
        add.l   #FASTER,speed
        lea     sfx_level,a0
        bsr     sfx
.nocatch:
        dbf     d7,.catch

        ; A rock hit: a ship lost, and a moment's safety
        tst.l   safe
        bne.s   .nohit
        moveq   #ROCKS-1,d7
.hit:   move.l  d7,d1
        add.w   #SP_ROCK,d1
        bsr     ship_touches
        beq.s   .nexthit
        subq.l  #1,lives
        lea     sfx_boom,a0
        bsr     sfx
        move.l  #1,boom
        moveq   #SP_BOOM,d0
        move.l  ship_x,d1
        move.l  ship_y,d2
        bsr     sprite_at
        move.l  d7,d0
        bsr     new_rock
        move.l  #120,safe
        bra.s   .nohit
.nexthit:
        dbf     d7,.hit
.nohit:
        bsr     explosion
        bsr     draw_score
        bsr     next_frame
        tst.l   lives
        bne     .frame
        moveq   #SP_SHIP,d0
        bra     sprite_off

; ── Game over ─────────────────────────────────────────────────────────
game_over:
        moveq   #9,d7                           ; the stars and the rocks away (the explosion plays on)
.off:   moveq   #SP_STAR,d0
        add.w   d7,d0
        bsr     sprite_off
        moveq   #SP_ROCK,d0
        add.w   d7,d0
        bsr     sprite_off
        dbf     d7,.off
        clr.b   new_best
        move.l  score,d0
        cmp.l   best,d0
        ble.s   .notbest
        move.l  d0,best
        st      new_best
        bsr     save_best
.notbest:
        clr.l   shown
.frame: bsr     draw_sky
        bsr     explosion
        lea     txt_over,a0
        moveq   #62,d2
        moveq   #C_RED,d3
        moveq   #STYLE_BOLD,d4
        bsr     centred
        lea     txt_score,a0
        move.l  score,d0
        bsr     with_number
        moveq   #82,d2
        moveq   #C_WHITE,d3
        moveq   #0,d4
        bsr     centred
        tst.b   new_best
        beq.s   .press
        btst    #4,clock+3
        bne.s   .press
        lea     txt_newbest,a0
        moveq   #98,d2
        moveq   #C_GOLD,d3
        bsr     centred
.press: cmp.l   #90,shown
        ble.s   .wait
        lea     txt_press,a0
        move.l  #146,d2
        moveq   #C_CYAN,d3
        bsr     centred
.wait:  bsr     next_frame
        addq.l  #1,shown
        cmp.l   #90,shown
        ble     .frame
        bsr     controls
        btst    #0,d0                           ; (PAD_A)
        beq     .frame
        rts

; ── The parts ─────────────────────────────────────────────────────────

; The sky: dots falling at different speeds, the far ones slower and darker
sky_start:
        moveq   #SKY-1,d7
        lea     sky_x,a2
        lea     sky_y,a3
        lea     sky_v,a4
.dot:   move.l  #W,d0
        bsr     random
        move.w  d0,(a2)+
        move.l  #H,d0
        bsr     random
        swap    d0
        clr.w   d0
        move.l  d0,(a3)+
        move.l  #256,d0
        bsr     random
        add.w   #51,d0                          ; 0.2–1.2, as 8.8
        move.w  d0,(a4)+
        dbf     d7,.dot
        rts

draw_sky:
        moveq   #0,d1                           ; cleared to the sky's colour
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        moveq   #C_SKY,d5
        rom     ROM_GFXFILL
        move.l  speed,d6                        ; the sky falls by (0.5 + speed) × its speed
        lsr.l   #8,d6
        add.w   #128,d6
        move.l  back,a1
        lea     sky_x,a2
        lea     sky_y,a3
        lea     sky_v,a4
        moveq   #SKY-1,d7
.dot:   move.w  (a4)+,d0
        move.w  d0,d5
        mulu.w  d6,d0
        add.l   (a3),d0
        cmp.l   #H<<16,d0
        blo.s   .on
        moveq   #0,d0                           ; out at the bottom: in again at the top
        move.l  d0,-(sp)
        move.l  #W,d0
        bsr     random
        move.w  d0,(a2)
        move.l  (sp)+,d0
.on:    move.l  d0,(a3)+
        swap    d0
        mulu.w  #W,d0
        add.w   (a2)+,d0
        moveq   #C_NEAR,d1
        cmp.w   #154,d5                         ; slower than 0.6: far
        bhs.s   .near
        moveq   #C_FAR,d1
.near:  cmp.w   #282,d5                         ; faster than 1.1: white
        blo.s   .put
        moveq   #C_WHITE,d1
.put:   move.b  d1,(a1,d0.l)
        dbf     d7,.dot
        rts

; The score, the level and the ships left, at the top
draw_score:
        lea     txt_score,a0
        move.l  score,d0
        bsr     with_number
        moveq   #4,d1
        moveq   #3,d2
        moveq   #C_WHITE,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_level,a0
        move.l  level,d0
        bsr     with_number
        moveq   #3,d2
        moveq   #C_CYAN,d3
        bsr     centred
        lea     txt_ships,a0
        move.l  lives,d0
        bsr     with_number
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  #W-4,d1
        sub.l   d0,d1
        moveq   #3,d2
        moveq   #C_GOLD,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; Star D0: somewhere above the screen, to fall in at 0.8–1.4 × the speed
new_star:
        movem.l d0-d2/a0,-(sp)
        move.l  d0,d2
        lea     star_x,a0
        lea     star_y,a1
        lea     star_v,a2
        bra.s   new_thing
; Rock D0: the same, at 1.0–1.8, turning as it falls
new_rock:
        movem.l d0-d2/a0,-(sp)
        move.l  d0,d2
        move.l  #7,d0                           ; its turn: −3 to 3 degrees a frame
        bsr     random
        subq.w  #3,d0
        muls.w  #182,d0
        lea     rock_s,a0
        move.w  d0,(a0,d2.w*2)
        lea     rock_x,a0
        lea     rock_y,a1
        lea     rock_v,a2
new_thing:
        move.l  #W-24,d0                        ; 12–308 across
        bsr     random
        add.w   #12,d0
        swap    d0
        clr.w   d0
        move.l  d0,(a0,d2.w*4)
        move.l  #120,d0                         ; 16–136 above the top
        bsr     random
        add.w   #16,d0
        neg.l   d0
        swap    d0
        clr.w   d0
        move.l  d0,(a1,d2.w*4)
        move.l  #154,d0                         ; its speed, 8.8
        cmp.l   #rock_x,a0
        bne.s   .star
        move.l  #205,d0
.star:  bsr     random
        add.w   #205,d0
        cmp.l   #rock_x,a0
        bne.s   .v
        add.w   #51,d0
.v:     move.w  d0,(a2,d2.w*2)
        movem.l (sp)+,d0-d2/a0
        rts

; Thing D0 (its y in A0, its speed in A1) falls a frame: by speed × its own
fall:   move.l  speed,d1
        lsr.l   #8,d1
        mulu.w  (a1,d0.w*2),d1
        add.l   d1,(a0,d0.w*4)
        rts

; Whether the ship touches sprite D1: their visible pixels, as the video chip drew them → Z clear
ship_touches:
        move.l  d1,d0
        add.l   #SP_SHIP<<16,d0
        lea     VID,a0
        move.l  d0,VID_HIT(a0)
        tst.l   VID_HIT(a0)
        rts

; The explosion's four pictures, then gone
explosion:
        move.l  boom,d1
        beq.s   .none
        lea     boomp,a1
        moveq   #SP_BOOM,d0
        divu.w  #6,d1
        bsr     sprite_frame
        lea     VID+VID_SPRITE+(SP_BOOM*VID_SPRITE_SIZE),a0
        move.l  #$20000,SPR_SCALEX(a0)          ; twice the size
        move.l  #$20000,SPR_SCALEY(a0)
        addq.l  #1,boom
        cmp.l   #24,boom
        blo.s   .none
        clr.l   boom
        moveq   #SP_BOOM,d0
        bra     sprite_off
.none:  rts

; ── The machine: sprites, the screen, the controls, sound, the file ───

; Sprite D0 shows frame D1 of the picture A1 (a .n68i), on, in front of everything
sprite_frame:
        movem.l d0-d1/a0,-(sp)
        lea     VID+VID_SPRITE,a0
        lsl.w   #5,d0                           ; (× VID_SPRITE_SIZE)
        lea     (a0,d0.w),a0
        move.w  IMG_W(a1),SPR_W(a0)
        move.w  IMG_H(a1),SPR_H(a0)
        mulu.w  IMG_FRAMESIZE+2(a1),d1
        add.l   IMG_DATA(a1),d1
        add.l   a1,d1
        move.l  d1,SPR_IMAGE(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        movem.l (sp)+,d0-d1/a0
        rts

; Sprite D0 with its middle at D1, D2 (16.16)
sprite_at:
        movem.l d0-d2/a0,-(sp)
        lea     VID+VID_SPRITE,a0
        lsl.w   #5,d0
        sub.l   #8<<16,d1                       ; (a 16 × 16 picture's middle)
        sub.l   #8<<16,d2
        move.l  d1,SPR_X(a0,d0.w)
        move.l  d2,SPR_Y(a0,d0.w)
        movem.l (sp)+,d0-d2/a0
        rts

; Sprite D0 off, or on (D1 = 0: on, 1: off)
sprite_onoff:
        tst.l   d1
        beq.s   sprite_on
sprite_off:
        move.l  a0,-(sp)
        lea     VID+VID_SPRITE,a0
        lsl.w   #5,d0
        clr.w   SPR_CTRL(a0,d0.w)
        move.l  (sp)+,a0
        rts
sprite_on:
        move.l  a0,-(sp)
        lea     VID+VID_SPRITE,a0
        lsl.w   #5,d0
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0,d0.w)
        move.l  (sp)+,a0
        rts

; Every sprite off but the ship
all_off:
        moveq   #SP_BOOM,d0
.off:   bsr.s   sprite_off
        lsr.w   #5,d0
        subq.w  #1,d0
        bne.s   .off
        clr.l   boom
        rts

; The frame drawn is shown: the sounds go on, the frame waited for, the screens swapped, and the
; ROM's drawing calls draw in the next one
next_frame:
        bsr     sfx_tick
        rom     ROM_WAITVBL
        move.l  back,d0
        lea     VID,a0
        move.l  VID_BITMAP(a0),back
        move.l  d0,VID_BITMAP(a0)
        move.l  back,a0
        move.l  #W,d1
        move.l  #W,d2
        move.l  #H,d3
        rom     ROM_GFXCANVAS
        addq.l  #1,clock
        rts

; The colours: the sky's and the text's, and each picture's own
set_colours:
        lea     VID+VID_PALETTE+(C_SKY*4),a0
        lea     colours,a1
        moveq   #7-1,d0
.c:     move.l  (a1)+,(a0)+
        dbf     d0,.c
        move.l  back,a0                         ; (the drawing calls draw in the screen not shown)
        move.l  #W,d1
        move.l  #W,d2
        move.l  #H,d3
        rom     ROM_GFXCANVAS
        lea     ship,a1
        bsr.s   .picture
        lea     star,a1
        bsr.s   .picture
        lea     rock,a1
        bsr.s   .picture
        lea     boomp,a1
.picture:
        lea     VID+VID_PALETTE,a0
        move.w  IMG_FIRST(a1),d0
        lea     (a0,d0.w*4),a0
        move.w  IMG_COLOURS(a1),d0
        lea     IMG_PALETTE(a1),a1
        bra.s   .next
.copy:  move.l  (a1)+,(a0)+
.next:  dbf     d0,.copy
        rts

; The controls → D0: PAD_LEFT, PAD_RIGHT, PAD_UP, PAD_DOWN, and PAD_A for Space, Return, A or Start.
; Controller 0 is the keyboard's arrows too (and a controller's d-pad); its left stick counts.
controls:
        movem.l d1/a0,-(sp)
        lea     INP,a0
        move.w  INP_PAD+PAD_BUTTONS(a0),d0
        move.w  INP_PAD+PAD_LX(a0),d1
        cmp.w   #-16000,d1
        bgt.s   .notl
        or.w    #PAD_LEFT,d0
.notl:  cmp.w   #16000,d1
        blt.s   .notr
        or.w    #PAD_RIGHT,d0
.notr:  move.w  INP_PAD+PAD_LY(a0),d1
        cmp.w   #-16000,d1
        bgt.s   .notu
        or.w    #PAD_UP,d0
.notu:  cmp.w   #16000,d1
        blt.s   .notd
        or.w    #PAD_DOWN,d0
.notd:  btst    #KEY_SPACE&7,K_SPACE(a0)
        bne.s   .fire
        btst    #KEY_RETURN&7,K_RETURN(a0)
        bne.s   .fire
        btst    #7,d0                           ; (PAD_START)
        beq.s   .done
.fire:  or.w    #PAD_A,d0
.done:  movem.l (sp)+,d1/a0
        rts

; Until Space or the button is let go (so that one press does not start and skip at once)
wait_let_go:
        bsr     next_frame
        bsr     controls
        btst    #0,d0
        bne.s   wait_let_go
        rts

; D1 kept between D3 and D4
clamp:  cmp.l   d3,d1
        bge.s   .lo
        move.l  d3,d1
.lo:    cmp.l   d4,d1
        ble.s   .hi
        move.l  d4,d1
.hi:    rts

; The text A0 with its middle at the screen's, its top at D2, in colour D3, style D4
centred:
        movem.l d0-d1,-(sp)
        move.l  d4,d1
        rom     ROM_GFXTEXTW
        move.l  #W,d1
        sub.l   d0,d1
        asr.l   #1,d1
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d1
        rts

; The text A0 and the number D0 after it, in text_buf → A0 = text_buf
with_number:
        movem.l d0-d2/a1,-(sp)
        lea     text_buf,a1
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        lea     digits_end,a0                   ; the digits, from the last
        clr.b   -(a0)
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        tst.l   d0
        bne.s   .digit
.put:   move.b  (a0)+,(a1)+
        bne.s   .put
        lea     text_buf,a0
        movem.l (sp)+,d0-d2/a1
        rts

; The text A0 in capitals (a–z)
upper:  move.b  (a0)+,d0
        beq.s   .done
        cmp.b   #'a',d0
        blo.s   upper
        cmp.b   #'z',d0
        bhi.s   upper
        sub.b   #'a'-'A',-1(a0)
        bra.s   upper
.done:  rts

; D0 → a number from 0 to D0 − 1 (D0 up to 65536), from a xorshift
random:
        movem.l d1-d2,-(sp)
        move.l  seed,d1
        move.l  d1,d2                           ; x ^= x << 13
        lsl.l   #8,d2
        lsl.l   #5,d2
        eor.l   d2,d1
        move.l  d1,d2                           ; x ^= x >> 17
        swap    d2
        and.l   #$FFFF,d2
        lsr.l   #1,d2
        eor.l   d2,d1
        move.l  d1,d2                           ; x ^= x << 5
        lsl.l   #5,d2
        eor.l   d2,d1
        move.l  d1,seed
        and.l   #$FFFF,d1                       ; its low 16 bits × D0, the top 16 kept
        mulu.l  d1,d0
        clr.w   d0
        swap    d0
        movem.l (sp)+,d1-d2
        rts

; ── Sound effects: each a voice of the sound chip, its sound, then its notes ──
; An effect: dc.w its voice, its wave, its volume, attack, decay, release (ms), 1 to strike each note
; again (0: one note, its pitch moved); then a pitch and its frames for each note, 0 at the end.
sfx_coin:       dc.w    0,WAVE_SQUARE,28,1,140,40,1
                dc.b    83,3,88,8,0
                even
sfx_boom:       dc.w    1,WAVE_NOISE,60,1,700,300,0
                dc.b    56,4,50,4,44,4,38,4,32,12,0
                even
sfx_level:      dc.w    2,WAVE_PULSE,22,1,120,60,1
                dc.b    72,4,76,4,79,4,84,10,0
                even
sfx_start:      dc.w    2,WAVE_TRIANGLE,30,1,300,100,0
                dc.b    60,2,64,2,68,2,72,2,76,2,80,8,0
                even

; The effect A0 starts
sfx:    movem.l d0-d1/a0-a2,-(sp)
        move.w  (a0)+,d0                        ; its voice
        lea     AUD,a1
        move.w  d0,d1
        lsl.w   #8,d1                           ; (× AUD_VOICE)
        lea     (a1,d1.w),a1
        moveq   #0,d1
        move.w  (a0)+,d1
        move.l  d1,AUD_WAVE(a1)
        move.w  (a0)+,d1
        swap    d1
        move.l  d1,AUD_VOLUME(a1)
        moveq   #0,d1
        move.w  (a0)+,d1
        swap    d1
        move.l  d1,AUD_ATTACK(a1)
        moveq   #0,d1
        move.w  (a0)+,d1
        swap    d1
        move.l  d1,AUD_DECAY(a1)
        moveq   #0,d1
        move.w  (a0)+,d1
        swap    d1
        move.l  d1,AUD_RELEASE(a1)
        clr.l   AUD_SUSTAIN(a1)
        clr.l   AUD_FILTER(a1)
        lea     sfx_strike,a2
        move.w  (a0)+,(a2,d0.w*2)
        lea     sfx_at,a2
        move.l  a0,(a2,d0.w*4)                  ; its first note
        lea     sfx_left,a2
        clr.w   (a2,d0.w*2)
        bsr.s   sfx_note                        ; its first note's pitch …
        move.l  #CMD_KEYON,AUD_CMD(a1)          ; … struck
        movem.l (sp)+,d0-d1/a0-a2
        rts

; Voice D0's next note (A1 its registers): its pitch, struck again if the effect does that
sfx_note:
        lea     sfx_at,a2
        move.l  (a2,d0.w*4),a0
        moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   .end
        swap    d1
        move.l  d1,AUD_PITCH(a1)
        moveq   #0,d1
        move.b  (a0)+,d1
        move.l  a0,(a2,d0.w*4)
        lea     sfx_left,a2
        move.w  d1,(a2,d0.w*2)
        lea     sfx_strike,a2
        tst.w   (a2,d0.w*2)
        beq.s   .on
        move.l  #CMD_KEYON,AUD_CMD(a1)
.on:    rts
.end:   move.l  #CMD_KEYOFF,AUD_CMD(a1)
        clr.l   (a2,d0.w*4)
        rts

; Each frame: each voice's note goes on, or the next one comes
sfx_tick:
        movem.l d0-d1/a0-a2,-(sp)
        moveq   #2,d0
.voice: lea     sfx_at,a2
        tst.l   (a2,d0.w*4)
        beq.s   .next
        lea     sfx_left,a2
        subq.w  #1,(a2,d0.w*2)
        bgt.s   .next
        lea     AUD,a1
        move.w  d0,d1
        lsl.w   #8,d1
        lea     (a1,d1.w),a1
        bsr.s   sfx_note
.next:  dbf     d0,.voice
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The best score, kept in a file beside the game
load_best:
        lea     best_name,a0
        lea     text_buf,a1
        moveq   #15,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .none
        clr.b   (a1,d0.l)
        moveq   #0,d0
.digit: moveq   #0,d1
        move.b  (a1)+,d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .done
        mulu.l  #10,d0
        add.l   d1,d0
        bra.s   .digit
.done:  move.l  d0,best
.none:  rts

save_best:
        lea     best_name,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d3                           ; (the file)
        lea     txt_empty,a0
        move.l  best,d0
        bsr     with_number
        move.l  a0,a1                           ; its length, and a new line after it
.len:   tst.b   (a1)+
        bne.s   .len
        move.b  #10,-1(a1)
        move.l  a1,d2
        sub.l   a0,d2
        move.l  d3,d1
        rom     ROM_WRITE
        move.l  d3,d1
        rom     ROM_CLOSE
.no:    rts

; ── Data ──────────────────────────────────────────────────────────────
        data

colours:        dc.l    $FF0A0C22               ; the night sky
                dc.l    $FF3A4270               ; far stars
                dc.l    $FF8890C0               ; nearer stars
                dc.l    $FFFFFFFF               ; white
                dc.l    $FFFFD23F               ; gold
                dc.l    $FF5FE3FF               ; cyan
                dc.l    $FFFF5A5A               ; red

; the ship's bobbing on the title: a sine, 64 steps, ±3 pixels
bob:            dc.b    0,0,1,1,1,1,2,2,2,2,2,3,3,3,3,3,3,3,3,3,3,3,2,2,2,2,2,1,1,1,1,0
                dc.b    0,0,-1,-1,-1,-1,-2,-2,-2,-2,-2,-3,-3,-3,-3,-3,-3,-3,-3,-3,-3,-3,-2,-2,-2,-2,-2,-1,-1,-1,-1,0

title_text:     dc.b    "{name}",0
txt_catch:      dc.b    "CATCH THE STARS",0
txt_keep:       dc.b    "KEEP AWAY FROM THE ROCKS",0
txt_press:      dc.b    "PRESS SPACE OR FIRE",0
txt_best:       dc.b    "BEST ",0
txt_score:      dc.b    "SCORE ",0
txt_level:      dc.b    "LEVEL ",0
txt_ships:      dc.b    "SHIPS ",0
txt_over:       dc.b    "GAME OVER",0
txt_newbest:    dc.b    "A NEW BEST!",0
txt_empty:      dc.b    0
best_name:      dc.b    "best.txt",0
                even
seed:           dc.l    $2545F491

; The pictures (made with the sprite editor, or nova68-convert ship.png ship.n68i --frame 16x16)
                even
ship:           incbin  "ship.n68i"
                even
star:           incbin  "star.n68i"
                even
rock:           incbin  "rock.n68i"
                even
boomp:          incbin  "boom.n68i"
                even

        bss

back:           ds.l    1                       ; the screen being drawn
clock:          ds.l    1                       ; frames
score:          ds.l    1
best:           ds.l    1
lives:          ds.l    1
level:          ds.l    1
speed:          ds.l    1                       ; how fast things fall, 16.16
safe:           ds.l    1                       ; frames the ship cannot be hit
boom:           ds.l    1                       ; the explosion's frame, 0 none
shown:          ds.l    1
ship_x:         ds.l    1                       ; the ship's middle, 16.16
ship_y:         ds.l    1
star_x:         ds.l    10                      ; the stars: their middles, 16.16 …
star_y:         ds.l    10
star_v:         ds.w    10                      ; … and how fast each falls, 8.8
rock_x:         ds.l    10
rock_y:         ds.l    10
rock_v:         ds.w    10
rock_s:         ds.w    10                      ; each rock's turn a frame (65536 a turn)
sky_x:          ds.w    SKY
sky_y:          ds.l    SKY
sky_v:          ds.w    SKY
sfx_at:         ds.l    3                       ; each effect voice's next note, 0 none
sfx_left:       ds.w    3                       ; frames left of its note
sfx_strike:     ds.w    3
new_best:       ds.b    1
                even
text_buf:       ds.b    64
digits:         ds.b    11
digits_end:
                even
screen1:        ds.b    W*H
screen2:        ds.b    W*H
