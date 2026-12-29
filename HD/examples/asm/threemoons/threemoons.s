; Three Moons: a fight for three on a deck by the sea, in 68040 assembler.
;
; White, Red and Blue fight each other at the same time. A blow that lands gives one point or
; two, the first with six wins the round, and who comes last is out. One or two of them are
; played, the others play themselves.
;
; The picture is RGB565, drawn anew every frame by the blitter: the place, the sea line by line
; (each a little to the side: waves), the lanterns' posts, then each fighter's reflection and
; shadow, both blended, and the fighter. The letters and the points are sprites over it.
; The fighters are drawn from a skeleton by tools/assets/examples/asm/threemoons; a picture's
; pixels are a material and a shade, made into each fighter's own colours when the game starts.
;
;   Player 1    the arrow keys, Z or Space kicks, X punches (or controller 1: A and B)
;   Player 2    W A S D, F kicks, G punches (or controller 2)
;
;   kick        with a direction: forwards or none a kick, up and forwards a high one, up a flying
;               one, up and backwards one to both sides, backwards one behind, down a sweep
;   punch       a punch, with down a low one
;   M           the music off and on
;   up          a jump (a kick in it is a flying one), backwards a somersault; down ducks, down and backwards parries
;
; Two or three play each on a machine of their own, over the internet too: online.i. Left, right, left, right, up, up,
; down on the title opens the operator's menu: service.i. After every second round here there is a bonus round: bonus.i.
; A round won gives the next belt, and the best are kept with their names: scores.i.
;
; Build:  python3 tools/assets/examples/asm/threemoons/make_assets.py     (the data, already made)
;         python3 tools/assets/examples/asm/threemoons/make_song.py       (the music, too)
;         rmac -p -m68040 -i../../../../sdk -o threemoons.n68 threemoons.s

        include "nova68.i"

SW              equ     640
SH              equ     360
ROW             equ     SW*2                    ; bytes a line
PAGE_SIZE       equ     ROW*SH

WALL_L          equ     46                      ; where the feet may be
WALL_R          equ     594

; the input
IN_LEFT         equ     0
IN_RIGHT        equ     1
IN_UP           equ     2
IN_DOWN         equ     3
IN_KICK         equ     4
IN_PUNCH        equ     5

; a picture in frames_table
PC_AT           equ     0                       ; L  in fighter.bin
PC_W            equ     4
PC_H            equ     6
PC_LEFT         equ     8                       ; its left edge, its top, from the feet
PC_TOP          equ     10
PC_MID          equ     12                      ; the body: its middle, its lowest, its highest
PC_LOW          equ     14
PC_HIGH         equ     16
PC_SIZE         equ     18

; a line of a move
MV_PIC          equ     0
MV_TICKS        equ     2
MV_GIVES        equ     4                       ; points; 0: it does not hit
MV_X            equ     6
MV_Y            equ     8
MV_X2           equ     10
MV_Y2           equ     12                      ; 0: no second place
MV_SIZE         equ     14

; a fighter
FT_POS          equ     0                       ; L  16.16: where the feet are
FT_PUSH         equ     4                       ; L  16.16: thrown by a blow, slowing down
FT_LINE         equ     8                       ; L  the move's line now
FT_LOOK         equ     12                      ; L  the pictures in this one's colours
FT_FACE         equ     16                      ; W  1 right, −1 left
FT_MOVE         equ     18                      ; W  M_…
FT_TICKS        equ     20                      ; W  frames left of the line
FT_AGE          equ     22                      ; W  frames since the move began
FT_POINTS       equ     24                      ; W
FT_DONE         equ     26                      ; W  bit n: this move has hit n
FT_WANT         equ     28                      ; W  the move wanted, −1 none
FT_DIR          equ     30                      ; W  the way wanted: −1, 0, 1
FT_HOLD         equ     32                      ; W  M_DUCK or M_BLOCK held, 0 none
FT_DOWN         equ     34                      ; W  ≠ 0: fallen, not to be hit
FT_WHO          equ     36                      ; W  0 plays itself, 1–3 a player
FT_THINK        equ     38                      ; W  frames till it thinks again
FT_DODGE        equ     40                      ; W  frames till it gets out of the way …
FT_HOW          equ     42                      ; W  … with this
FT_SPEED        equ     44                      ; W  8.8 a frame, in the air (the way it faces)
FT_BUF          equ     46                      ; W  a press waits so many frames
FT_BUTTON       equ     48                      ; W  which: IN_KICK, IN_PUNCH or IN_UP
FT_OLD          equ     50                      ; W  the input last frame
FT_STRIDE       equ     52                      ; W  8.8: how far into its two steps
FT_AIR          equ     54                      ; W  pixels over the ground
FT_BIT          equ     56                      ; W  its number
FT_WINS         equ     58                      ; W  rounds won
FT_SIZE         equ     64
N_FIGHT         equ     3

; the states
ST_TITLE        equ     0
ST_BOW          equ     1
ST_FIGHT        equ     2
ST_OVER         equ     3
ST_FINAL        equ     4                       ; a match online is over
ST_FORM         equ     5                       ; these over the title's fight: which room, …
ST_ROOM         equ     6                       ; … who is in it, …
ST_MENU         equ     7                       ; … and the operator's menu
ST_BONUS        equ     8                       ; a bonus round
ST_NAME         equ     9                       ; one of the best writes a name (over the title's fight) …
ST_LIST         equ     10                      ; … and the list of them

; the numbers that rise from a blow
PP_LIFE         equ     0
PP_XP           equ     2
PP_YP           equ     4
PP_GIVES        equ     6
PP_SIZE         equ     8
N_POPS          equ     4

NEAR_NONE       equ     2000                    ; nobody there

        text
start:  move.w  #2,VID+VID_MODE                 ; 640 × 360 RGB565
        lea     letter_pal,a0
        lea     VID+VID_PALETTE,a1
        move.w  #112-1,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        lea     bonus_pal,a0
        lea     VID+VID_PALETTE+(MOON_PAL*4),a1
        moveq   #BONUS_COLOURS-1,d0
.more:  move.l  (a0)+,(a1)+
        dbf     d0,.more
        lea     belt_pal,a0
        lea     VID+VID_PALETTE+(BELT_PAL*4),a1
        moveq   #(BELTS*4)-1,d0
.belts: move.l  (a0)+,(a1)+
        dbf     d0,.belts
        bsr     make_letters
        bsr     make_fighters
        bsr     make_belts
        move.l  #page0,draw_page
        move.l  #page1,VID+VID_BITMAP
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL
        move.l  SYS+SYS_FRAME_COUNT,d0
        eor.l   #$5A17C3E9,d0
        move.l  d0,seed
        bsr     load_options
        bsr     net_load
        bsr     hs_load
        bsr     sea_sound
        bsr     to_title

main:   bsr     read_input
        bsr     music_key
        cmp.w   #1,net_run                      ; (online a frame is fought when everyone's keys for it are here)
        bne.s   .on
        bsr     net_frame
        beq.s   .draw
.on:    bsr     run_state
.draw:  bsr     belts
        bsr     update_belts
        bsr     draw
        bsr     update_sfx
        rom     ROM_WAITVBL
        move.l  draw_page,d0
        move.l  VID+VID_BITMAP,draw_page
        move.l  d0,VID+VID_BITMAP
        addq.w  #1,clock
        bra.s   main

; ════════════════════════════════════════════════════════════════════════
; The pictures made ready
; ════════════════════════════════════════════════════════════════════════

; The small letters in four colours: white, gold, red, blue (the light 2–9, 10–17 …)
make_letters:
        lea     letters4,a1
        moveq   #0,d2
.set:   lea     letters,a0
        move.w  #N_CHARS*18*18-1,d0
.pixel: move.b  (a0)+,d1
        cmp.b   #2,d1
        blo.s   .same
        add.b   d2,d1
.same:  move.b  d1,(a1)+
        dbf     d0,.pixel
        addq.w  #8,d2
        cmp.w   #32,d2
        bne.s   .set
        lea     letters4,a0                     ; and all of them as RGB565, for words on the page itself
        lea     letters565,a1
        lea     letter_pal,a2
        move.l  #N_CHARS*18*18*4,d0
.word:  moveq   #0,d1
        move.b  (a0)+,d1
        move.w  #KEY,d2
        tst.b   d1
        beq.s   .put
        move.l  (a2,d1.w*4),d1                  ; $AARRGGBB
        move.l  d1,d2
        lsr.l   #3,d1
        and.w   #$1F,d1                         ; blue
        lsr.l   #5,d2
        move.w  d2,d3
        and.w   #$07E0,d3                       ; green
        or.w    d3,d1
        lsr.l   #3,d2
        and.w   #$F800,d2                       ; red
        or.w    d1,d2
.put:   move.w  d2,(a1)+
        subq.l  #1,d0
        bne.s   .word
        rts

; Every picture in each fighter's colours, RGB565
make_fighters:
        lea     looks,a1
        lea     colours0,a2
        moveq   #N_FIGHT-1,d3
.one:   lea     fighter,a0
        move.l  #FIGHTER_SIZE,d0
        moveq   #0,d1
.pixel: move.b  (a0)+,d1
        move.w  (a2,d1.w*2),(a1)+
        subq.l  #1,d0
        bne.s   .pixel
        lea     48*2(a2),a2
        dbf     d3,.one
        rts

; ════════════════════════════════════════════════════════════════════════
; What goes on
; ════════════════════════════════════════════════════════════════════════

run_state:
        addq.w  #1,state_t
        move.w  state,d0
        lea     runs(pc),a0
        move.l  (a0,d0.w*4),a0
        jmp     (a0)
runs:   dc.l    run_title,run_bow,run_fight,run_over,run_final,run_form,run_room,run_menu,run_bonus,run_name,run_list

; The title: three that play themselves, till a button
run_title:
        tst.w   esc_new
        beq.s   .stay
        rom     ROM_MUSICSTOP
        moveq   #0,d1
        rom     ROM_EXIT
.stay:  cmp.w   #20,state_t                     ; (a button from the last fight is let go)
        blo     .demo
        move.w  new1,d0
        bsr     code_step                       ; the operator's code?
        bne     service_open
        move.w  title_mode,d1                   ; up and down choose: one, two, online
        btst    #IN_UP,d0
        beq.s   .noup
        subq.w  #1,d1
        bpl.s   .noup
        moveq   #3,d1
.noup:  btst    #IN_DOWN,d0
        beq.s   .nodown
        addq.w  #1,d1
        cmp.w   #4,d1
        blo.s   .nodown
        moveq   #0,d1
.nodown:
        tst.w   d0                              ; (somebody is here: the list waits)
        beq.s   .nobody
        move.w  #20,state_t
.nobody:
        cmp.w   title_mode,d1
        beq.s   .keys
        move.w  d1,title_mode
        moveq   #0,d0
        bsr     sfx
.keys:  addq.w  #1,d1
        tst.w   start_new                       ; the one chosen …
        bne.s   .begin
        moveq   #1,d1                           ; … or its number
        btst    #6,INP+INP_KEYS+3               ; 1 ($1E)
        bne.s   .begin
        moveq   #2,d1
        btst    #7,INP+INP_KEYS+3               ; 2 ($1F)
        bne.s   .begin
        moveq   #3,d1
        btst    #0,INP+INP_KEYS+4               ; 3 ($20)
        bne.s   .begin
        moveq   #4,d1
        btst    #1,INP+INP_KEYS+4               ; 4 ($21)
        bne.s   .begin
        cmp.w   #HS_WAIT,state_t                ; nobody for a while: the best
        bhs     list_open
.demo:  bra     fight_on
.begin: cmp.w   #3,d1
        beq     form_open
        bhi     list_open
        move.w  d1,players
        moveq   #1,d0
        add.b   opts+OPT_FIRST,d0
        move.w  d0,level
        clr.l   score
        clr.l   score2
        lea     fighters,a6
        clr.w   FT_WINS(a6)
        clr.w   FT_WINS+FT_SIZE(a6)
        clr.w   FT_WINS+(2*FT_SIZE)(a6)
        lea     song_fight,a0
        bsr     play
        ; (into new_round)

; All three to their places; they bow
new_round:
        movem.l d0-d3/a0/a6,-(sp)
        lea     fighters,a6
        move.l  #looks,d2
        moveq   #0,d3
.one:   move.w  d3,FT_BIT(a6)
        move.l  d2,FT_LOOK(a6)
        add.l   #FIGHTER_SIZE*2,d2
        move.w  d3,d0
        mulu.w  #210,d0
        add.w   #110,d0
        swap    d0
        clr.w   d0
        move.l  d0,FT_POS(a6)
        clr.l   FT_PUSH(a6)
        move.w  #1,FT_FACE(a6)
        cmp.w   #2,d3
        bne.s   .face
        move.w  #-1,FT_FACE(a6)
.face:  clr.w   FT_POINTS(a6)
        clr.w   FT_DOWN(a6)
        clr.w   FT_DODGE(a6)
        clr.w   FT_BUF(a6)
        clr.w   FT_DIR(a6)
        clr.w   FT_HOLD(a6)
        clr.w   FT_STRIDE(a6)
        move.w  #-1,FT_WANT(a6)
        move.w  #20,FT_THINK(a6)
        clr.w   FT_WHO(a6)
        moveq   #M_BOW,d0
        bsr     set_move
        lea     FT_SIZE(a6),a6
        addq.w  #1,d3
        cmp.w   #N_FIGHT,d3
        bne.s   .one
        tst.w   players                         ; White is player 1, Blue player 2
        beq.s   .who
        cmp.w   #1,net_run                      ; (online each has a fighter by their number)
        bne.s   .here
        bsr     net_whose
        bra.s   .who
.here:
        tst.w   out1
        bne.s   .second
        move.w  #1,fighters+FT_WHO
.second:
        cmp.w   #2,players
        bne.s   .who
        tst.w   out2
        bne.s   .who
        move.w  #2,fighters+(2*FT_SIZE)+FT_WHO
.who:   lea     pops,a0
        moveq   #N_POPS-1,d0
.pop:   clr.w   (a0)
        addq.l  #PP_SIZE,a0
        dbf     d0,.pop
        bsr     pace
        moveq   #3,d0
        add.b   opts+OPT_TIME,d0
        mulu.w  #10*60,d0
        move.w  d0,time
        clr.w   speed_n
        clr.w   stop
        clr.w   burst_t
        move.w  #ST_BOW,state
        clr.w   state_t
        movem.l (sp)+,d0-d3/a0/a6
        rts

run_bow:
        tst.w   esc_new
        bne     game_end
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.one:   bsr     advance
        lea     FT_SIZE(a6),a6
        dbf     d7,.one
        cmp.w   #130,state_t
        blo.s   .done
        move.w  #ST_FIGHT,state
        clr.w   state_t
        moveq   #5,d0                           ; the bell: begin
        bsr     sfx
.done:  rts

run_fight:
        tst.w   esc_new
        bne     game_end
        moveq   #3,d0                           ; as fast as the operator has it: quarters of a frame
        add.b   opts+OPT_SPEED,d0
        add.w   d0,speed_n
.step:  cmp.w   #4,speed_n
        blo.s   .stood
        subq.w  #4,speed_n
        bsr     fight_on
        bra.s   .step
.stood: tst.w   stop
        bne.s   .done
        subq.w  #1,time
        beq.s   .over
        lea     fighters,a6                     ; six points: it is over
        moveq   #N_FIGHT-1,d7
        move.w  max_points,d0
.one:   cmp.w   FT_POINTS(a6),d0
        bls.s   .over
        lea     FT_SIZE(a6),a6
        dbf     d7,.one
.done:  rts
.over:  bra     end_round

to_title:
        bsr.s   demo
        move.w  #ST_TITLE,state
        rts

; Three that play themselves, and the title's song: what goes on behind the title, the room …
demo:   clr.w   players
        clr.w   out1
        clr.w   out2
        move.w  #3,level
        bsr     new_round
        lea     song_title,a0
        bra     play

; One frame of the fight itself
fight_on:
        tst.w   stop                            ; a blow has landed: all stand still a moment
        beq.s   .go
        subq.w  #1,stop
        rts
.go:    tst.w   players                         ; (on the title it never ends)
        bne.s   .fight
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
        move.w  max_points,d0
.demo:  cmp.w   FT_POINTS(a6),d0
        bhi.s   .few
        clr.w   FT_POINTS(a6)
.few:   lea     FT_SIZE(a6),a6
        dbf     d7,.demo
.fight: lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.one:   bsr     advance
        bsr     turn
        tst.w   FT_WHO(a6)
        bne.s   .played
        bsr     think
        bra.s   .act
.played:
        bsr     played
.act:   bsr     act
        bsr     move_body
        lea     FT_SIZE(a6),a6
        dbf     d7,.one
        bsr     apart
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.hit:   bsr     blows
        lea     FT_SIZE(a6),a6
        dbf     d7,.hit
        rts

; The round is over: who won, who came last
end_round:
        movem.l d0-d7/a0-a1/a6,-(sp)
        moveq   #-1,d2                          ; the most points
        moveq   #0,d3                           ; how many have them
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.most:  move.w  FT_POINTS(a6),d0
        cmp.w   max_points,d0
        bls.s   .six
        move.w  max_points,d0
        move.w  d0,FT_POINTS(a6)
.six:   cmp.w   d2,d0
        blt.s   .next
        beq.s   .same
        move.w  d0,d2
        moveq   #0,d3
        move.w  FT_BIT(a6),winner
.same:  addq.w  #1,d3
.next:  lea     FT_SIZE(a6),a6
        dbf     d7,.most
        cmp.w   #1,d3
        beq.s   .won
        move.w  #-1,winner                      ; a draw
        bra.s   .last
.won:   move.w  winner,d0
        mulu.w  #FT_SIZE,d0
        lea     fighters,a6
        add.l   d0,a6
        addq.w  #1,FT_WINS(a6)
.last:  tst.w   net_run                         ; (online no score, and nobody is out)
        beq.s   .here
        bsr     net_count
        clr.w   gone
        moveq   #1,d1
        bra     .count
.here:  lea     fighters,a6
        lea     score,a1
        bsr     add_score
        lea     fighters+(2*FT_SIZE),a6
        lea     score2,a1
        bsr     add_score
        bsr     new_best
        ; a player with two in front of it is out
        clr.w   gone
        moveq   #1,d1
        tst.b   opts+OPT_HOME                   ; (unless the operator lets them stay)
        beq     .count
        lea     fighters,a6
        tst.w   FT_WHO(a6)
        beq.s   .blue
        bsr     place
        cmp.w   #3,d0
        bne.s   .blue
        move.w  #1,out1
        addq.w  #1,gone
.blue:  lea     fighters+(2*FT_SIZE),a6
        tst.w   FT_WHO(a6)
        beq.s   .left
        bsr     place
        cmp.w   #3,d0
        bne.s   .left
        move.w  #1,out2
        addq.w  #1,gone
.left:  moveq   #0,d1                           ; how many players are left
        tst.w   out1
        bne.s   .p2
        addq.w  #1,d1
.p2:    cmp.w   #2,players
        bne.s   .count
        tst.w   out2
        bne.s   .count
        addq.w  #1,d1
.count: move.w  d1,left
        move.w  #ST_OVER,state
        clr.w   state_t
        clr.w   stop
        moveq   #5,d0
        bsr     sfx
        movem.l (sp)+,d0-d7/a0-a1/a6
        rts

; → D0: which place A6 has (1–3; those with as many share the better one)
place:  movem.l d1-d2/a0,-(sp)
        moveq   #1,d0
        move.w  FT_POINTS(a6),d1
        lea     fighters,a0
        moveq   #N_FIGHT-1,d2
.one:   cmp.w   FT_POINTS(a0),d1
        bhs.s   .next
        addq.w  #1,d0
.next:  lea     FT_SIZE(a0),a0
        dbf     d2,.one
        movem.l (sp)+,d1-d2/a0
        rts

; After a round: the winner's arm goes up, then on
run_over:
        bsr.s   poses
        tst.w   net_run
        bne     net_over
        tst.w   esc_new
        bne     game_end
        cmp.w   #90,state_t
        blo.s   .done
        tst.w   start_new
        bne.s   .on
        cmp.w   #420,state_t
        blo.s   .done
.on:    tst.w   left
        beq     game_end
        addq.w  #1,level
        tst.b   opts+OPT_BONUS                  ; after every second round something else
        beq     new_round
        btst    #0,level+1
        beq     new_round
        bra     bonus_open
.done:  rts

; The winner's arm up, the others on their feet
poses:  lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.one:   bsr     advance
        bsr     move_body
        cmp.w   #M_STAND,FT_MOVE(a6)            ; (when it is on its feet again)
        beq.s   .free
        cmp.w   #M_WALK,FT_MOVE(a6)
        beq.s   .free
        cmp.w   #M_DUCK,FT_MOVE(a6)
        beq.s   .free
        cmp.w   #M_BLOCK,FT_MOVE(a6)
        bne.s   .next
.free:  move.w  winner,d0
        cmp.w   FT_BIT(a6),d0
        bne.s   .lost
        moveq   #M_WIN,d0
        bsr     set_move
        bra.s   .next
.lost:  cmp.w   #M_STAND,FT_MOVE(a6)
        beq.s   .next
        moveq   #M_STAND,d0
        bsr     set_move
.next:  lea     FT_SIZE(a6),a6
        dbf     d7,.one
        rts

; ════════════════════════════════════════════════════════════════════════
; The moves
; ════════════════════════════════════════════════════════════════════════

; D0 = a move: A6 begins it
set_move:
        movem.l d0-d1/a0,-(sp)
        move.w  d0,FT_MOVE(a6)
        lea     moves_table,a0
        move.l  (a0,d0.w*4),a0
        move.l  a0,FT_LINE(a6)
        move.w  MV_TICKS(a0),FT_TICKS(a6)
        clr.w   FT_AGE(a6)
        clr.w   FT_DONE(a6)
        lsl.w   #3,d0
        lea     air_table,a0
        move.w  6(a0,d0.w),FT_SPEED(a6)
        movem.l (sp)+,d0-d1/a0
        rts

; → Z set if A6 may begin something new (it stands, walks, ducks or parries)
is_free:
        cmp.w   #M_DUCK,FT_MOVE(a6)
        bls.s   .yes
        cmp.w   #M_BLOCK,FT_MOVE(a6)
        rts
.yes:   cmp.w   d0,d0
        rts

; A frame of the move: the next line when this one's time is up
advance:
        movem.l d0-d1/a0,-(sp)
        addq.w  #1,FT_AGE(a6)
        cmp.w   #M_WALK,FT_MOVE(a6)             ; (a walk's picture goes by the way it has come)
        beq.s   .done
        subq.w  #1,FT_TICKS(a6)
        bgt.s   .done
        move.l  FT_LINE(a6),a0
        lea     MV_SIZE(a0),a0
        tst.w   (a0)
        bpl.s   .line
        move.w  FT_MOVE(a6),d0
        cmp.w   #M_DUCK,d0                      ; the last picture of these stays
        beq.s   .stay
        cmp.w   #M_BLOCK,d0
        beq.s   .stay
        cmp.w   #M_WIN,d0
        beq.s   .stay
        clr.w   FT_DOWN(a6)
        moveq   #M_STAND,d0
        bsr     set_move
        bra.s   .done
.stay:  move.w  #1,FT_TICKS(a6)
        bra.s   .done
.line:  move.l  a0,FT_LINE(a6)
        move.w  MV_TICKS(a0),FT_TICKS(a6)
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Where A6 is: thrown by a blow, in the air, inside the deck
move_body:
        movem.l d0-d4/a0,-(sp)
        move.l  FT_PUSH(a6),d0
        beq.s   .still
        add.l   d0,FT_POS(a6)
        move.l  d0,d1
        asr.l   #4,d1
        sub.l   d1,d0
        move.l  d0,d1
        bpl.s   .pos
        neg.l   d1
.pos:   cmp.l   #$1800,d1
        bhi.s   .slow
        moveq   #0,d0
.slow:  move.l  d0,FT_PUSH(a6)
.still: clr.w   FT_AIR(a6)
        move.w  FT_MOVE(a6),d0
        lsl.w   #3,d0
        lea     air_table,a0
        lea     (a0,d0.w),a0
        move.w  2(a0),d1                        ; how long in the air
        beq.s   .walls
        move.w  FT_AGE(a6),d2
        sub.w   (a0),d2
        ble.s   .walls
        cmp.w   d1,d2
        bge.s   .landed
        move.w  d1,d3                           ; 4 · height · t · (len − t) / len²
        sub.w   d2,d3
        mulu.w  d2,d3
        mulu.w  4(a0),d3
        moveq   #4,d2                           ; (the 4, or as much more as the operator has the jumps)
        add.b   opts+OPT_JUMP,d2
        mulu.l  d2,d3
        mulu.w  d1,d1
        divu.w  d1,d3
        move.w  d3,FT_AIR(a6)
        move.w  FT_SPEED(a6),d0
        muls.w  FT_FACE(a6),d0
        lsl.l   #8,d0
        add.l   d0,FT_POS(a6)
        bra.s   .walls
.landed:
        bne.s   .walls
        moveq   #4,d0                           ; the feet on the deck
        bsr     sfx
.walls: move.l  FT_POS(a6),d0
        cmp.l   #WALL_L<<16,d0
        bge.s   .left
        move.l  #WALL_L<<16,d0
.left:  cmp.l   #WALL_R<<16,d0
        ble.s   .right
        move.l  #WALL_R<<16,d0
.right: move.l  d0,FT_POS(a6)
        movem.l (sp)+,d0-d4/a0
        rts

; Two that stand in each other: a little apart
apart:  movem.l d0-d7/a0-a1/a6,-(sp)
        lea     fighters,a0
        moveq   #N_FIGHT-2,d6
.one:   lea     FT_SIZE(a0),a1
        move.w  d6,d5
.two:   tst.w   FT_DOWN(a0)
        bne.s   .next
        tst.w   FT_DOWN(a1)
        bne.s   .next
        move.w  FT_AIR(a0),d0
        or.w    FT_AIR(a1),d0
        bne.s   .next
        move.w  FT_POS(a1),d0
        sub.w   FT_POS(a0),d0
        cmp.w   #26,d0
        bge.s   .next
        cmp.w   #-26,d0
        ble.s   .next
        move.l  #$8000,d1
        tst.w   d0
        bpl.s   .push
        neg.l   d1
.push:  add.l   d1,FT_POS(a1)
        sub.l   d1,FT_POS(a0)
.next:  lea     FT_SIZE(a1),a1
        dbf     d5,.two
        lea     FT_SIZE(a0),a0
        dbf     d6,.one
        movem.l (sp)+,d0-d7/a0-a1/a6
        rts

; → D5: how far to the nearest that stands in front of A6, D6: behind it (NEAR_NONE: nobody),
;   A0: who is in front, A1: who is behind
nearest:
        movem.l d0-d2/a2,-(sp)
        move.w  #NEAR_NONE,d5
        move.w  #NEAR_NONE,d6
        sub.l   a0,a0
        sub.l   a1,a1
        lea     fighters,a2
        moveq   #N_FIGHT-1,d2
.one:   cmp.l   a6,a2
        beq.s   .next
        tst.w   FT_DOWN(a2)
        bne.s   .next
        move.w  FT_POS(a2),d0
        sub.w   FT_POS(a6),d0
        muls.w  FT_FACE(a6),d0
        bmi.s   .behind
        cmp.w   d5,d0
        bge.s   .next
        move.w  d0,d5
        move.l  a2,a0
        bra.s   .next
.behind:
        neg.w   d0
        cmp.w   d6,d0
        bge.s   .next
        move.w  d0,d6
        move.l  a2,a1
.next:  lea     FT_SIZE(a2),a2
        dbf     d2,.one
        movem.l (sp)+,d0-d2/a2
        rts

; A6, if it is free, turns to the one that is clearly the nearest
turn:   movem.l d0-d6/a0-a1,-(sp)
        bsr     is_free
        bne.s   .done
        bsr     nearest
        add.w   #22,d6
        cmp.w   d6,d5
        blt.s   .done
        cmp.w   #NEAR_NONE,d6
        bge.s   .done
        neg.w   FT_FACE(a6)
.done:  movem.l (sp)+,d0-d6/a0-a1
        rts

; What is wanted of A6 is begun
act:    movem.l d0-d4/a0,-(sp)
        bsr     is_free
        bne     .done
        move.w  FT_WANT(a6),d0
        bmi.s   .hold
        move.w  #-1,FT_WANT(a6)
        bsr     set_move
        cmp.w   #M_JUMP,d0                      ; a jump goes the way that is held
        bne.s   .warn
        move.w  FT_DIR(a6),d1
        muls.w  FT_FACE(a6),d1
        muls.w  #560,d1
        move.w  d1,FT_SPEED(a6)
.warn:  bsr     alarm
        moveq   #1,d0                           ; the sleeve cuts the air
        bsr     sfx
        bra   .done
.hold:  move.w  FT_HOLD(a6),d0
        beq.s   .walk
        cmp.w   FT_MOVE(a6),d0
        beq.s   .done
        bsr     set_move
        bra.s   .done
.walk:  move.w  FT_DIR(a6),d1
        bne.s   .step
        cmp.w   #M_STAND,FT_MOVE(a6)
        beq.s   .done
        moveq   #M_STAND,d0
        bsr     set_move
        bra.s   .done
.step:  moveq   #M_WALK,d0
        cmp.w   FT_MOVE(a6),d0
        beq.s   .walks
        bsr     set_move
        clr.w   FT_STRIDE(a6)
.walks: move.w  #435,d2                         ; 1.7 pixels a frame forwards
        move.w  d1,d3
        muls.w  FT_FACE(a6),d3
        bpl.s   .fwd
        move.w  #360,d2                         ; a little slower backwards
.fwd:   muls.w  d2,d3                           ; the step in it, 8.8
        muls.w  d2,d1
        lsl.l   #8,d1
        add.l   d1,FT_POS(a6)
        add.w   FT_STRIDE(a6),d3
        bpl.s   .over
        add.w   #68*256,d3
.over:  cmp.w   #68*256,d3
        blo.s   .in
        sub.w   #68*256,d3
.in:    move.w  d3,FT_STRIDE(a6)
        mulu.w  #10,d3
        divu.w  #68*256,d3
        mulu.w  #MV_SIZE,d3
        lea     mv_walk,a0
        add.l   d3,a0
        move.l  a0,FT_LINE(a6)
.done:  movem.l (sp)+,d0-d4/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; The blows
; ════════════════════════════════════════════════════════════════════════

; Does A6 hit somebody now?
blows:  movem.l d0-d7/a0-a3,-(sp)
        move.l  FT_LINE(a6),a2
        tst.w   MV_GIVES(a2)
        beq     .done
        tst.w   FT_DOWN(a6)
        bne     .done
        move.w  MV_X(a2),d6
        move.w  MV_Y(a2),d7
        bsr     .place
        move.w  MV_X2(a2),d6
        move.w  MV_Y2(a2),d7
        beq     .done
        bsr     .place
        bra     .done
        ; D6, D7 = where the hand or the foot is, from A6's feet (as it faces)
.place: lea     fighters,a1
        moveq   #0,d5
.one:   cmp.l   a6,a1
        beq     .next
        tst.w   FT_DOWN(a1)
        bne     .next
        move.w  FT_DONE(a6),d0
        btst    d5,d0
        bne     .next
        move.l  FT_LINE(a1),a0                  ; its picture: where its body is
        move.w  MV_PIC(a0),d0
        mulu.w  #PC_SIZE,d0
        lea     frames_table,a3
        add.l   d0,a3
        move.w  PC_MID(a3),d0
        muls.w  FT_FACE(a1),d0
        add.w   FT_POS(a1),d0
        sub.w   FT_POS(a6),d0
        muls.w  FT_FACE(a6),d0                  ; how far in front
        move.w  d6,d1
        bpl.s   .ahead
        neg.w   d0
        neg.w   d1
.ahead: cmp.w   #4,d0                           ; between the body and a little past the hand
        blt     .next
        add.w   #14,d1
        cmp.w   d1,d0
        bgt     .next
        move.w  d7,d2                           ; the height: at the body?
        add.w   FT_AIR(a6),d2
        sub.w   FT_AIR(a1),d2
        move.w  PC_LOW(a3),d3
        subq.w  #3,d3
        cmp.w   d3,d2
        blt     .next
        cmp.w   PC_HIGH(a3),d2
        bgt     .next
        bset    d5,FT_DONE+1(a6)
        cmp.w   #M_BLOCK,FT_MOVE(a1)            ; parried, if it looks this way and it is not at the feet
        bne.s   .hits
        cmp.w   #24,d2
        blt.s   .hits
        move.w  FT_POS(a6),d0
        sub.w   FT_POS(a1),d0
        muls.w  FT_FACE(a1),d0
        bmi.s   .hits
        moveq   #3,d0
        bsr     sfx
        move.w  FT_FACE(a6),d0
        ext.l   d0
        swap    d0
        asr.l   #1,d0
        neg.l   d0
        lsl.l   #2,d0
        move.l  d0,FT_PUSH(a6)                  ; the one that struck is thrown back
        move.w  FT_AGE(a6),d0
        bra     .star
.hits:  move.w  MV_GIVES(a2),d0
        add.w   d0,FT_POINTS(a6)
        bsr     pop
        ; how it falls: from a high blow, or in the air, on its back; from one in the middle over
        ; itself; from a low one its feet go
        move.w  FT_AIR(a1),d3
        moveq   #M_FALL,d0
        tst.w   d3
        bne.s   .falls
        cmp.w   #68,d2
        bge.s   .falls
        moveq   #M_TRIP,d0
        cmp.w   #30,d2
        blt.s   .falls
        moveq   #M_FOLD,d0
.falls: move.w  FT_POS(a1),d1                   ; from behind it goes forwards
        sub.w   FT_POS(a6),d1
        muls.w  FT_FACE(a1),d1
        bmi.s   .front
        cmp.w   #M_FALL,d0
        bne.s   .front
        moveq   #M_FOLD,d0
.front: exg     a1,a6
        bsr     set_move
        clr.w   FT_DODGE(a6)
        move.w  #-1,FT_WANT(a6)
        clr.w   FT_HOLD(a6)
        clr.w   FT_DIR(a6)
        clr.w   FT_BUF(a6)
        move.w  #1,FT_DOWN(a6)
        exg     a1,a6
        move.w  FT_POS(a1),d1                   ; thrown away from the blow
        sub.w   FT_POS(a6),d1
        move.l  #$28000,d0
        tst.w   d1
        bpl.s   .away
        neg.l   d0
.away:  cmp.w   #1,MV_GIVES(a2)
        beq.s   .thrown
        move.l  d0,d1
        asr.l   #1,d1
        add.l   d1,d0
.thrown:
        asr.l   #1,d0                           ; as far as the operator has it: halves
        moveq   #1,d1
        add.b   opts+OPT_THROW,d1
        muls.l  d1,d0
        move.l  d0,FT_PUSH(a1)
        moveq   #0,d1
        move.b  opts+OPT_PAUSE,d1
        lea     pauses(pc),a0
        move.b  (a0,d1.w),d1
        move.w  d1,stop
        moveq   #2,d0
        bsr     sfx
        ; the star where it hit
.star:  move.w  d6,d0
        muls.w  FT_FACE(a6),d0
        add.w   FT_POS(a6),d0
        move.w  d0,burst_x
        move.w  #FLOOR_Y,d0
        sub.w   d7,d0
        sub.w   FT_AIR(a6),d0
        move.w  d0,burst_y
        move.w  #16,burst_t
.next:  lea     FT_SIZE(a1),a1
        addq.w  #1,d5
        cmp.w   #N_FIGHT,d5
        bne     .one
        rts
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

pauses: dc.b    0,4,10                          ; frames all stand still at a blow
        even

; A number rises: D0 = the points, over A1
pop:    movem.l d1-d2,-(sp)
        move.w  FT_POS(a1),d1
        move.w  #FLOOR_Y-136,d2
        sub.w   FT_AIR(a1),d2
        bsr.s   pop_at
        movem.l (sp)+,d1-d2
        rts

; … or at D1, D2 on the screen
pop_at: movem.l d1/d3/a0,-(sp)
        move.w  d1,d3
        lea     pops,a0
        moveq   #N_POPS-1,d1
.find:  tst.w   PP_LIFE(a0)
        beq.s   .this
        addq.l  #PP_SIZE,a0
        dbf     d1,.find
        lea     pops,a0
.this:  move.w  #50,PP_LIFE(a0)
        move.w  d3,PP_XP(a0)
        move.w  d2,PP_YP(a0)
        move.w  d0,PP_GIVES(a0)
        movem.l (sp)+,d1/d3/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; The players
; ════════════════════════════════════════════════════════════════════════

; The input of both: bits IN_… in input1 and input2; START_NEW and ESC_NEW: pressed now
read_input:
        movem.l d0-d3/a0-a1,-(sp)
        lea     INP,a0
        move.w  INP_PAD+PAD_BUTTONS(a0),d1      ; (the arrows, Z and X too)
        move.w  INP_PAD+PAD_LX(a0),d2
        move.w  INP_PAD+PAD_LY(a0),d3
        bsr     .pad
        btst    #4,INP_KEYS+5(a0)               ; Space kicks as well
        beq.s   .one
        bset    #IN_KICK,d0
.one:   move.w  d0,input1
        move.w  held1,d2                        ; (what is pressed now, for the title and the menus)
        move.w  d0,held1
        not.w   d2
        and.w   d0,d2
        move.w  d2,new1
        moveq   #0,d3                           ; a button on the title: a kick or Start
        btst    #IN_KICK,d0
        sne     d3
        btst    #0,INP_KEYS+5(a0)               ; Return
        beq.s   .pads
        moveq   #-1,d3
.pads:  and.w   #PAD_START,d1
        beq.s   .start
        moveq   #-1,d3
.start: ext.w   d3
        move.w  start_old,d2
        move.w  d3,start_old
        not.w   d2
        and.w   d3,d2
        move.w  d2,start_new
        btst    #1,INP_KEYS+5(a0)               ; Esc
        sne     d3
        ext.w   d3
        move.w  esc_old,d2
        move.w  d3,esc_old
        not.w   d2
        and.w   d3,d2
        move.w  d2,esc_new
        ; player 2: controller 2, or the letters
        move.w  INP_PAD+INP_PAD_SIZE+PAD_BUTTONS(a0),d1
        move.w  INP_PAD+INP_PAD_SIZE+PAD_LX(a0),d2
        move.w  INP_PAD+INP_PAD_SIZE+PAD_LY(a0),d3
        bsr     .pad
        btst    #4,INP_KEYS+0(a0)               ; A ($04)
        beq.s   .notl
        bset    #IN_LEFT,d0
.notl:  btst    #7,INP_KEYS+0(a0)               ; D ($07)
        beq.s   .notr
        bset    #IN_RIGHT,d0
.notr:  btst    #2,INP_KEYS+3(a0)               ; W ($1A)
        beq.s   .notu
        bset    #IN_UP,d0
.notu:  btst    #6,INP_KEYS+2(a0)               ; S ($16)
        beq.s   .notd
        bset    #IN_DOWN,d0
.notd:  btst    #1,INP_KEYS+1(a0)               ; F ($09)
        beq.s   .notk
        bset    #IN_KICK,d0
.notk:  btst    #2,INP_KEYS+1(a0)               ; G ($0A)
        beq.s   .notp
        bset    #IN_PUNCH,d0
.notp:  move.w  d0,input2
        movem.l (sp)+,d0-d3/a0-a1
        rts
        ; D1 = the buttons, D2, D3 = the stick → D0
.pad:   moveq   #0,d0
        btst    #12,d1
        bne.s   .left
        cmp.w   #-14000,d2
        bge.s   .nleft
.left:  bset    #IN_LEFT,d0
.nleft: btst    #13,d1
        bne.s   .right
        cmp.w   #14000,d2
        ble.s   .nright
.right: bset    #IN_RIGHT,d0
.nright:
        btst    #10,d1
        bne.s   .up
        cmp.w   #-16000,d3
        bge.s   .nup
.up:    bset    #IN_UP,d0
.nup:   btst    #11,d1
        bne.s   .down
        cmp.w   #16000,d3
        ble.s   .ndown
.down:  bset    #IN_DOWN,d0
.ndown: btst    #0,d1                           ; A: a kick
        beq.s   .nkick
        bset    #IN_KICK,d0
.nkick: move.w  d1,-(sp)                        ; B or X: a punch
        and.w   #PAD_B,(sp)+
        beq.s   .npunch
        bset    #IN_PUNCH,d0
.npunch:
        rts

; A6 is played: its input → what is wanted
played: movem.l d0-d4/a0,-(sp)
        move.w  FT_WHO(a6),d0
        lea     input1-2,a0
        move.w  (a0,d0.w*2),d0
        move.w  FT_OLD(a6),d1
        move.w  d0,FT_OLD(a6)
        not.w   d1
        and.w   d0,d1                           ; pressed now
        moveq   #IN_KICK,d2
        btst    d2,d1
        bne.s   .press
        moveq   #IN_PUNCH,d2
        btst    d2,d1
        bne.s   .press
        moveq   #IN_UP,d2
        btst    d2,d1
        beq.s   .keep
        tst.w   FT_BUF(a6)                      ; (a button waiting is not lost for it)
        bne.s   .keep
.press: move.w  d2,FT_BUTTON(a6)
        move.w  #9,FT_BUF(a6)
.keep:  moveq   #0,d3                           ; the way held
        btst    #IN_LEFT,d0
        beq.s   .nleft
        subq.w  #1,d3
.nleft: btst    #IN_RIGHT,d0
        beq.s   .nright
        addq.w  #1,d3
.nright:
        move.w  d3,FT_DIR(a6)
        clr.w   FT_HOLD(a6)
        muls.w  FT_FACE(a6),d3                  ; 1 forwards, −1 backwards
        tst.w   FT_BUF(a6)
        beq     .none
        subq.w  #1,FT_BUF(a6)
        bsr     is_free
        beq.s   .free
        cmp.w   #IN_KICK,FT_BUTTON(a6)          ; a kick just after up: one move of the two
        bne     .done
        cmp.w   #M_JUMP,FT_MOVE(a6)
        beq.s   .leaps
        cmp.w   #M_FLIP,FT_MOVE(a6)
        bne     .done
        cmp.w   #8,FT_AGE(a6)
        bhi     .done
        bra.s   .early
.leaps: cmp.w   #8,FT_AGE(a6)
        bls.s   .early
        cmp.w   #20,FT_AGE(a6)                  ; on its way up already: it goes on as a flying one
        bhi     .done
        bsr     in_air
        clr.w   FT_BUF(a6)
        bra     .done
.early: moveq   #M_STAND,d4
        exg     d0,d4
        bsr     set_move
        exg     d0,d4
        bset    #IN_UP,d0
.free:
        cmp.w   #IN_UP,FT_BUTTON(a6)
        bne.s   .button
        cmp.w   #6,FT_BUF(a6)                   ; (up waits a moment: a kick with it?)
        bhs     .done
        moveq   #M_JUMP,d4
        tst.w   d3
        bpl.s   .want
        moveq   #M_FLIP,d4
        bra.s   .want
.button:
        cmp.w   #IN_PUNCH,FT_BUTTON(a6)
        bne.s   .kick
        moveq   #M_PUNCH,d4
        btst    #IN_DOWN,d0
        beq.s   .want
        moveq   #M_LOW,d4
        bra.s   .want
.kick:  moveq   #M_SWEEP,d4
        btst    #IN_DOWN,d0
        bne.s   .want
        btst    #IN_UP,d0
        beq.s   .level
        moveq   #M_FLY,d4
        tst.w   d3
        beq.s   .want
        moveq   #M_HIGH,d4
        tst.w   d3
        bpl.s   .want
        moveq   #M_SPLIT,d4
        bra.s   .want
.level: moveq   #M_KICK,d4
        tst.w   d3
        bpl.s   .want
        moveq   #M_BACK,d4
.want:  move.w  d4,FT_WANT(a6)
        clr.w   FT_BUF(a6)
        bra.s   .done
.none:  btst    #IN_DOWN,d0
        beq.s   .done
        moveq   #M_DUCK,d4
        tst.w   d3
        bpl.s   .low
        moveq   #M_BLOCK,d4
.low:   move.w  d4,FT_HOLD(a6)
.done:  movem.l (sp)+,d0-d4/a0
        rts

; A6's jump goes on as a flying kick, from the same moment in it
in_air: movem.l d0-d1/a0,-(sp)
        move.w  FT_AGE(a6),d1
        moveq   #M_FLY,d0
        bsr     set_move
        move.w  d1,FT_AGE(a6)
        move.l  FT_LINE(a6),a0
.line:  sub.w   MV_TICKS(a0),d1
        bmi.s   .here
        lea     MV_SIZE(a0),a0
        bra.s   .line
.here:  neg.w   d1
        move.l  a0,FT_LINE(a6)
        move.w  d1,FT_TICKS(a6)
        bsr     alarm
        moveq   #1,d0
        bsr     sfx
        movem.l (sp)+,d0-d1/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Those that play themselves
; ════════════════════════════════════════════════════════════════════════

; → D0: chance, 0 – D0−1
chance: movem.l d1-d2,-(sp)
        move.w  d0,d2
        move.l  seed,d1
        move.l  d1,d0
        lsl.l   #8,d0
        lsl.l   #5,d0
        eor.l   d0,d1
        move.l  d1,d0
        lsr.l   #8,d0
        lsr.l   #8,d0
        lsr.l   #1,d0
        eor.l   d0,d1
        move.l  d1,d0
        lsl.l   #5,d0
        eor.l   d0,d1
        move.l  d1,seed
        moveq   #0,d0
        move.w  d1,d0
        divu.w  d2,d0
        clr.w   d0
        swap    d0
        movem.l (sp)+,d1-d2
        rts

; → D0: how good those that play themselves are: the round's number, as the operator has it
skill:  move.w  level,d0
        cmp.b   #1,opts+OPT_SKILL
        beq.s   .done
        bhi.s   .hard
        lsr.w   #1,d0                           ; easy
        rts
.hard:  addq.w  #3,d0
        cmp.b   #2,opts+OPT_SKILL
        beq.s   .done
        addq.w  #5,d0                           ; maniac
.done:  rts

; A6 has begun the move D0 (it is in FT_MOVE): those near that play themselves may see it coming
alarm:  movem.l d0-d4/a0-a1,-(sp)
        move.w  FT_MOVE(a6),d4
        cmp.w   #M_PUNCH,d4
        blo     .done
        cmp.w   #M_BACK,d4
        bhi     .done
        lea     fighters,a1
        moveq   #N_FIGHT-1,d3
.one:   cmp.l   a6,a1
        beq.s   .next
        tst.w   FT_WHO(a1)
        bne.s   .next
        tst.w   FT_DOWN(a1)
        bne.s   .next
        move.w  FT_POS(a1),d0
        sub.w   FT_POS(a6),d0
        cmp.w   #96,d0
        bgt.s   .next
        cmp.w   #-96,d0
        blt.s   .next
        bsr     skill
        move.w  d0,d1
        moveq   #100,d0                         ; the higher the level, the more often
        bsr     chance
        mulu.w  #6,d1
        addq.w  #2,d1
        cmp.w   #74,d1
        bls.s   .most
        moveq   #74,d1
.most:  cmp.w   d1,d0
        bhs.s   .next
        moveq   #M_DUCK,d2                      ; under a high one
        cmp.w   #M_HIGH,d4
        beq.s   .so
        cmp.w   #M_PUNCH,d4
        beq.s   .so
        moveq   #M_JUMP,d2                      ; over a low one
        cmp.w   #M_SWEEP,d4
        beq.s   .so
        moveq   #M_BLOCK,d2
        moveq   #4,d0
        bsr     chance
        tst.w   d0
        bne.s   .so
        moveq   #M_FLIP,d2
.so:    move.w  d2,FT_HOW(a1)
        moveq   #4,d0
        bsr     chance
        addq.w  #2,d0
        move.w  d0,FT_DODGE(a1)
.next:  lea     FT_SIZE(a1),a1
        dbf     d3,.one
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; A6 thinks: what to do next
think:  movem.l d0-d7/a0-a1,-(sp)
        tst.w   FT_DODGE(a6)
        beq.s   .calm
        subq.w  #1,FT_DODGE(a6)
        bne     .done
        bsr     is_free
        bne     .done
        clr.w   FT_DIR(a6)
        move.w  FT_HOW(a6),d0
        cmp.w   #M_DUCK,d0
        beq.s   .low
        cmp.w   #M_BLOCK,d0
        beq.s   .low
        move.w  d0,FT_WANT(a6)
        bra     .done
.low:   move.w  d0,FT_HOLD(a6)
        move.w  #26,FT_THINK(a6)
        bra     .done
.calm:  bsr     is_free
        bne     .done
        subq.w  #1,FT_THINK(a6)
        bgt     .done
        clr.w   FT_DIR(a6)
        clr.w   FT_HOLD(a6)
        moveq   #54,d1                          ; quicker the higher the level, up to the twelfth
        bsr     skill
        lsl.w   #2,d0
        sub.w   d0,d1
        cmp.w   #6,d1
        bge.s   .quick
        moveq   #6,d1
.quick: moveq   #14,d0
        bsr     chance
        add.w   d1,d0
        move.w  d0,FT_THINK(a6)
        bsr     nearest
        moveq   #100,d0
        bsr     chance
        move.w  d0,d7                           ; the lot: 0–99
        cmp.w   #64,d6                          ; one close behind
        bge.s   .ahead
        cmp.w   #60,d5
        bge.s   .behind
        cmp.w   #32,d7                          ; and one in front: both ways at once
        blo     .split
        cmp.w   #58,d7
        blo     .back
        bra.s   .ahead
.behind:
        cmp.w   #45,d7
        blo     .back
.ahead: cmp.w   #NEAR_NONE,d5
        beq     .wait
        cmp.w   #92,d5
        bge.s   .far
        cmp.w   #70,d5
        bge.s   .reach
        cmp.w   #28,d5
        blt.s   .close
        lea     near_moves(pc),a0
        bra     .lot
.reach: lea     reach_moves(pc),a0
        bra     .lot
.close: lea     close_moves(pc),a0
        bra     .lot
        ; far away: nearer, mostly
.far:   cmp.w   #14,d7
        blo.s   .wait
        move.w  FT_FACE(a6),FT_DIR(a6)
        move.w  d5,d0                           ; as long as it takes, at most half a second
        sub.w   #66,d0
        lsr.w   #1,d0
        cmp.w   #30,d0
        bls.s   .long
        moveq   #30,d0
.long:  addq.w  #4,d0
        move.w  d0,FT_THINK(a6)
        bra     .done
.wait:  bra     .done
.split: moveq   #M_SPLIT,d0
        bra.s   .want
.back:  moveq   #M_BACK,d0
        bra.s   .want
        ; A0 = pairs: up to this in the lot, this move (−1 a step back, −2 a step nearer, −3 wait)
.lot:   move.w  (a0)+,d1
        move.w  (a0)+,d0
        cmp.w   d1,d7
        bhs.s   .lot
        tst.w   d0
        bpl.s   .want
        cmp.w   #-3,d0
        beq     .done
        move.w  FT_FACE(a6),d1
        cmp.w   #-1,d0
        bne.s   .go
        neg.w   d1
.go:    move.w  d1,FT_DIR(a6)
        move.w  #14,FT_THINK(a6)
        bra.s   .done
.want:  move.w  d0,FT_WANT(a6)
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

near_moves:
        dc.w    24,M_KICK,42,M_PUNCH,56,M_HIGH,70,M_SWEEP,79,M_LOW,85,M_FLY,93,-1,100,-3
reach_moves:
        dc.w    22,M_FLY,34,M_KICK,74,-2,86,-1,100,-3
close_moves:
        dc.w    24,M_LOW,44,M_SWEEP,58,M_PUNCH,84,-1,94,M_FLIP,100,-3

; ════════════════════════════════════════════════════════════════════════
; The picture
; ════════════════════════════════════════════════════════════════════════

; A new blit ends the one before it, so nothing waits till the page is done
draw:   lea     BLT,a5
        move.w  #BLT_RGB565,BLT_FORMAT(a5)
        clr.w   BLT_SRC_W(a5)
        clr.w   BLT_SRC_H(a5)
        move.l  #KEY,BLT_MASK_COLOR(a5)
        move.l  #ROW,BLT_DST_STRIDE(a5)
        move.l  #back,BLT_SRC(a5)               ; the place
        move.l  #ROW,BLT_SRC_STRIDE(a5)
        move.l  draw_page,BLT_DST(a5)
        move.w  #SW,BLT_W(a5)
        move.w  #SH,BLT_H(a5)
        clr.w   BLT_FLAGS(a5)
        move.l  #BLT_COPY,BLT_CMD(a5)
        bsr     draw_sea
        lea     post0,a0
        moveq   #14,d0
        bsr     draw_post
        lea     post1,a0
        move.w  #594,d0
        bsr     draw_post
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.under: bsr     is_here
        beq.s   .shown
        bsr     draw_under
.shown: lea     FT_SIZE(a6),a6
        dbf     d7,.under
        cmp.w   #ST_BONUS,state
        bne.s   .fight
        bsr     bonus_under
.fight:
        lea     fighters,a6                     ; those that lie behind those that stand
        moveq   #N_FIGHT-1,d7
.lying: tst.w   FT_DOWN(a6)
        beq.s   .up
        bsr     is_here
        beq.s   .up
        bsr     draw_fighter
.up:    lea     FT_SIZE(a6),a6
        dbf     d7,.lying
        lea     fighters,a6
        moveq   #N_FIGHT-1,d7
.stand: tst.w   FT_DOWN(a6)
        bne.s   .down
        bsr     is_here
        beq.s   .down
        bsr     draw_fighter
.down:  lea     FT_SIZE(a6),a6
        dbf     d7,.stand
        bsr     draw_sprites
.busy:  btst    #0,BLT_CMD+3(a5)
        bne.s   .busy
        rts

; The sea: each of its lines a little to the side, more the nearer it is
draw_sea:
        movem.l d0-d6/a0-a2,-(sp)
        move.l  #sea+(SEA_PAD*2),d4
        move.l  draw_page,d5
        add.l   #HORIZON*ROW,d5
        move.w  #1,BLT_H(a5)
        lea     sine,a2
        moveq   #0,d6
.line:  move.w  clock,d0                        ; two waves, one each way
        move.w  d6,d1
        mulu.w  #11,d1
        add.w   d1,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d2
        move.w  clock,d0
        add.w   d0,d0
        move.w  d6,d1
        mulu.w  #23,d1
        sub.w   d1,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d1
        asr.w   #1,d1
        add.w   d1,d2
        move.w  d6,d0
        add.w   #14,d0
        muls.w  d0,d2                           ; ±384 · (14 – 93)
        asr.l   #8,d2
        asr.l   #5,d2
        add.l   d2,d2
        add.l   d4,d2
        move.l  d2,BLT_SRC(a5)
        move.l  d5,BLT_DST(a5)
        move.l  #BLT_COPY,BLT_CMD(a5)
        add.l   #(SW+(2*SEA_PAD))*2,d4
        add.l   #ROW,d5
        addq.w  #1,d6
        cmp.w   #SHORE-HORIZON,d6
        bne.s   .line
        movem.l (sp)+,d0-d6/a0-a2
        rts

; A0 = a post, D0 = its left edge
draw_post:
        movem.l d1-d6,-(sp)
        move.w  #HORIZON,d1
        moveq   #32,d2
        moveq   #SHORE-HORIZON,d3
        moveq   #64,d4
        moveq   #BLT_MASK,d5
        bsr     blit
        movem.l (sp)+,d1-d6
        rts

; A6's picture: → A0 its pixels, D0 = x, D1 = y, D2 = width, D3 = height, D4 = bytes a line, D5 = flags,
;   A3 = its line in frames_table
picture:
        move.l  FT_LINE(a6),a0
        move.w  MV_PIC(a0),d0
        mulu.w  #PC_SIZE,d0
        lea     frames_table,a3
        add.l   d0,a3
        move.l  PC_AT(a3),d0
        add.l   d0,d0
        move.l  FT_LOOK(a6),a0
        add.l   d0,a0
        moveq   #0,d2
        move.w  PC_W(a3),d2
        moveq   #0,d3
        move.w  PC_H(a3),d3
        move.l  d2,d4
        add.l   d4,d4
        moveq   #BLT_MASK,d5
        move.w  PC_LEFT(a3),d0
        tst.w   FT_FACE(a6)
        bpl.s   .right
        neg.w   d0
        sub.w   d2,d0
        moveq   #BLT_MASK|BLT_FLIPX,d5
.right: add.w   FT_POS(a6),d0
        move.w  #FLOOR_Y,d1
        sub.w   FT_AIR(a6),d1
        sub.w   PC_TOP(a3),d1
        rts

draw_fighter:
        movem.l d0-d6/a0/a3,-(sp)
        bsr     picture
        bsr     blit
        movem.l (sp)+,d0-d6/a0/a3
        rts

; What the deck shows of A6: its reflection in the polished planks, its shadow
draw_under:
        movem.l d0-d6/a0/a3,-(sp)
        bsr     picture
        move.w  #FLOOR_Y,d1
        add.w   FT_AIR(a6),d1
        add.w   PC_TOP(a3),d1
        sub.w   d3,d1
        or.w    #BLT_FLIPY|BLT_BLEND,d5
        moveq   #44,d6
        bsr     blit
        lea     shadow,a0
        move.w  PC_MID(a3),d0
        muls.w  FT_FACE(a6),d0
        add.w   FT_POS(a6),d0
        sub.w   #48,d0
        move.w  #FLOOR_Y-8,d1
        moveq   #96,d2
        moveq   #14,d3
        move.l  #192,d4
        moveq   #BLT_MASK|BLT_BLEND,d5
        move.w  #135,d6
        sub.w   FT_AIR(a6),d6
        bsr     blit
        movem.l (sp)+,d0-d6/a0/a3
        rts

; A0 = pixels (RGB565), D0, D1 = where on the page, D2 × D3, D4 = bytes a line, D5 = flags, D6 = alpha:
; cut at the page's sides and its foot
blit:   movem.l d0-d5/d7/a0,-(sp)
        ext.l   d0
        ext.l   d1
        tst.w   d0                              ; to the left of it
        bpl.s   .left
        add.w   d0,d2
        ble     .done
        btst    #2,d5                           ; (BLT_FLIPX: those are its last columns)
        bne.s   .lflip
        neg.l   d0
        add.l   d0,d0
        add.l   d0,a0
.lflip: moveq   #0,d0
.left:  move.w  d0,d7                           ; to the right
        add.w   d2,d7
        sub.w   #SW,d7
        ble.s   .right
        sub.w   d7,d2
        ble     .done
        btst    #2,d5
        beq.s   .right
        ext.l   d7
        add.l   d7,d7
        add.l   d7,a0
.right: move.w  d1,d7                           ; below it
        add.w   d3,d7
        sub.w   #SH,d7
        ble.s   .foot
        sub.w   d7,d3
        ble     .done
        btst    #3,d5                           ; (BLT_FLIPY: its first lines)
        beq.s   .foot
        mulu.w  d4,d7
        add.l   d7,a0
.foot:  move.l  a0,BLT_SRC(a5)
        move.l  d4,BLT_SRC_STRIDE(a5)
        mulu.w  #ROW,d1
        add.l   d0,d1
        add.l   d0,d1
        add.l   draw_page,d1
        move.l  d1,BLT_DST(a5)
        move.w  d2,BLT_W(a5)
        move.w  d3,BLT_H(a5)
        move.w  d5,BLT_FLAGS(a5)
        move.w  d6,BLT_ALPHA(a5)
        move.l  #BLT_COPY,BLT_CMD(a5)
.done:  movem.l (sp)+,d0-d5/d7/a0
        rts

; ── The sprites: words, points, numbers, the star ───────────────────────────

draw_sprites:
        movem.l d0-d7/a0-a3/a6,-(sp)
        move.l  #VID+VID_SPRITE,next_sprite
        cmp.w   #ST_BONUS,state
        beq.s   .fights
        cmp.w   #ST_FORM,state                  ; a form, a room, a menu: on the page, dark under it
        blo.s   .fights
        bsr     draw_page_words
        bra     .end
.fights:
        ; the star of a blow
        move.w  burst_t,d0
        beq.s   .nostar
        subq.w  #1,burst_t
        moveq   #16,d1
        sub.w   d0,d1
        lsr.w   #2,d1
        mulu.w  #32*32,d1
        lea     marks+(4*256),a0
        add.l   d1,a0
        move.w  burst_x,d1                      ; (it is scaled about its middle)
        sub.w   #16,d1
        move.w  burst_y,d2
        sub.w   #16,d2
        moveq   #32,d3
        move.l  #$18000,d4
        bsr     sprite
.nostar:
        ; the numbers that rise
        lea     pops,a2
        moveq   #N_POPS-1,d7
.pop:   tst.w   PP_LIFE(a2)
        beq.s   .nopop
        subq.w  #1,PP_LIFE(a2)
        btst    #0,PP_LIFE+1(a2)
        bne.s   .still
        subq.w  #1,PP_YP(a2)
.still: lea     txt_plus1(pc),a0
        cmp.w   #1,PP_GIVES(a2)
        beq.s   .one
        lea     txt_plus2(pc),a0
        cmp.w   #2,PP_GIVES(a2)
        beq.s   .one
        lea     txt_100(pc),a0
.one:   move.w  PP_XP(a2),d1
        sub.w   #16,d1
        move.w  PP_YP(a2),d2
        moveq   #1,d3
        bsr     text
.nopop: addq.l  #PP_SIZE,a2
        dbf     d7,.pop
        cmp.w   #ST_TITLE,state
        beq     .title
        cmp.w   #ST_BONUS,state
        bne.s   .round3
        bsr     draw_bonus
        bra     .end
.round3:

        ; the three: their names and points
        lea     fighters,a6
        moveq   #0,d7
.panel: move.w  d7,d6
        mulu.w  #245,d6
        add.w   #18,d6                          ; its left edge
        move.w  d7,d0
        bsr     name_of
        move.w  d6,d1
        moveq   #4,d2
        lea     name_sets(pc),a1
        move.w  (a1,d7.w*2),d3
        bsr     text
        lea     belt_want,a0                    ; the belt it wears, under the points
        move.w  (a0,d7.w*2),d0
        move.w  d6,d1
        add.w   #82,d1
        moveq   #44,d2
        bsr     belt_icon
        bsr     panel_score
        moveq   #114,d4                         ; six points or fewer 19 apart, more of them closer
        divu.w  max_points,d4
        cmp.w   #19,d4
        bls.s   .step
        moveq   #19,d4
.step:  move.w  d4,a2
        moveq   #0,d5
.pip:   lea     marks,a0
        cmp.w   FT_POINTS(a6),d5
        bhs.s   .empty
        move.w  d7,d0
        addq.w  #1,d0
        lsl.w   #8,d0
        add.w   d0,a0
.empty: move.w  d5,d1
        move.w  a2,d2
        mulu.w  d2,d1
        add.w   d6,d1
        moveq   #24,d2
        moveq   #16,d3
        moveq   #0,d4
        bsr     sprite
        addq.w  #1,d5
        cmp.w   max_points,d5
        bne.s   .pip
        tst.w   net_run                         ; online: the rounds won
        beq.s   .nowins
        lea     txt_won(pc),a0
        move.w  d6,d1
        moveq   #44,d2
        moveq   #0,d3
        bsr     text
        moveq   #0,d0
        move.w  FT_WINS(a6),d0
        bsr     number
        moveq   #1,d3
        bsr     text
.nowins:
        lea     FT_SIZE(a6),a6
        addq.w  #1,d7
        cmp.w   #N_FIGHT,d7
        bne     .panel

        ; the foot: the round, the time, the score
        lea     txt_round(pc),a0
        moveq   #14,d1
        move.w  #341,d2
        moveq   #0,d3
        bsr     text
        moveq   #0,d0
        move.w  level,d0
        bsr     number
        bsr     text
        moveq   #0,d0
        move.w  time,d0
        add.w   #59,d0
        divu.w  #60,d0
        ext.l   d0
        bsr     number
        moveq   #1,d3
        cmp.w   #10*60,time
        bhi.s   .time
        moveq   #2,d3
.time:  bsr     text_c
        tst.w   net_run
        beq.s   .score
        bsr     net_tags
        bra.s   .noscore
.score: bsr     foot_score
.noscore:
        move.w  state,d0
        cmp.w   #ST_BOW,d0
        beq     .bow
        cmp.w   #ST_FIGHT,d0
        beq     .fight
        ; the round is over
        move.w  #84,d2
        moveq   #1,d3
        move.w  winner,d0
        bpl.s   .won
        lea     txt_draw(pc),a0
        bra.s   .says
.won:   lea     line_buf,a1
        tst.w   net_run                         ; (WHITE WINS; online whoever is White)
        beq.s   .colour
        bsr     name_of
        bra.s   .winner
.colour:
        lea     names(pc),a0
        lea     (a0,d0.w*8),a0
.winner:
        bsr     copy
        lea     txt_wins(pc),a0
        cmp.w   #ST_FINAL,state
        bne.s   .round
        lea     txt_match(pc),a0
.round: bsr     copy
        lea     line_buf,a0
.says:  bsr     text_c
        cmp.w   #ST_FINAL,state
        bne.s   .after
        lea     txt_toroom(pc),a0
        move.w  #112,d2
        moveq   #0,d3
        bsr     text_c
        bra     .end
.after: bsr     belt_earned
        tst.w   net_done                        ; (the match is won: no next round)
        bne     .end
        cmp.w   #60,state_t
        blo     .end
        move.w  #112,d2
        moveq   #0,d3
        tst.w   left
        bne.s   .more
        lea     txt_over(pc),a0
        moveq   #2,d3
        bsr     text_c
        move.l  best,d0
        bsr     number
        move.l  a0,a2
        lea     txt_best(pc),a0
        moveq   #1,d3
        move.w  #238,d1
        move.w  #140,d2
        bsr     text
        move.l  a2,a0
        bsr     text
        bra     .end
.more:  tst.w   gone
        beq.s   .next
        lea     txt_gone(pc),a0
        bsr     text_c
        bra     .end
.next:  lea     txt_next(pc),a0
        bsr     text_c
        bra     .end
.bow:   lea     txt_bow(pc),a0
        cmp.w   #100,state_t
        blo.s   .ready
        lea     txt_ready(pc),a0
.ready: move.w  #100,d2
        moveq   #1,d3
        bsr     text_c
        bra     .end
.fight: cmp.w   #45,state_t
        bhs     .end
        lea     txt_fight(pc),a0
        move.w  #100,d2
        moveq   #1,d3
        bsr     text_c
        bra     .end

        ; the title: the big letters, on a wave
.title: lea     txt_title(pc),a2
        moveq   #0,d7
.big:   moveq   #0,d0
        move.b  (a2)+,d0
        cmp.b   #$FF,d0
        beq.s   .words
        cmp.b   #$FE,d0
        beq.s   .space
        mulu.w  #56*56,d0
        lea     title,a0
        add.l   d0,a0
        move.w  d7,d1
        mulu.w  #51,d1
        add.w   #36,d1
        move.w  d7,d0
        mulu.w  #18,d0
        move.w  clock,d2
        add.w   d2,d2
        sub.w   d0,d2
        and.w   #255,d2
        lea     sine,a1
        move.w  (a1,d2.w*2),d2
        asr.w   #6,d2
        add.w   #40,d2
        moveq   #56,d3
        moveq   #0,d4
        bsr     sprite
.space: addq.w  #1,d7
        bra.s   .big
.words: moveq   #0,d7                           ; one, two, online: the one chosen blinks in gold
        lea     txt_modes(pc),a2
.mode:  move.l  (a2)+,a0
        move.w  d7,d2
        mulu.w  #21,d2
        add.w   #108,d2
        moveq   #0,d3
        cmp.w   title_mode,d7
        bne.s   .dim
        btst    #5,clock+1                      ; (it asks for it)
        beq.s   .dim
        moveq   #1,d3
.dim:   bsr     text_c
        addq.w  #1,d7
        cmp.w   #4,d7
        bne.s   .mode
        moveq   #0,d3
        lea     txt_keys(pc),a0
        move.w  #322,d2
        bsr     text_c
        lea     txt_keys2(pc),a0
        move.w  #341,d2
        bsr     text_c
.end:   move.l  next_sprite,a1                  ; those of the last frame that are not used now: off
.off:   cmp.l   last_sprite,a1
        bhs.s   .done
        clr.w   SPR_CTRL(a1)
        lea     VID_SPRITE_SIZE(a1),a1
        bra.s   .off
.done:  move.l  next_sprite,last_sprite
        movem.l (sp)+,d0-d7/a0-a3/a6
        rts

; The words of a form, a room, a menu or the list of the best, on the page itself, darkened: there are more letters than sprites
draw_page_words:
        move.l  draw_page,BLT_DST(a5)
        move.w  #SW,BLT_W(a5)
        move.w  #SH,BLT_H(a5)
        move.l  #$0843,BLT_FILL_COLOR(a5)
        move.w  #BLT_BLEND,BLT_FLAGS(a5)
        move.w  #168,BLT_ALPHA(a5)
        move.l  #BLT_FILL,BLT_CMD(a5)
        move.w  #1,on_page
        move.w  state,d0
        sub.w   #ST_FORM,d0
        lea     .which(pc),a0
        move.l  (a0,d0.w*4),a0
        jsr     (a0)
        clr.w   on_page
        rts
.which: dc.l    draw_form,draw_room,draw_menu,0,draw_list,draw_list

; D0 = a fighter (0–2) → A0: whose it is: a player's name, or its colour
name_of:
        move.l  d1,-(sp)
        move.w  d0,d1
        mulu.w  #FT_SIZE,d1
        lea     fighters,a0
        move.w  FT_WHO(a0,d1.w),d1
        lea     names(pc),a0
        lea     (a0,d0.w*8),a0
        tst.w   d1
        beq.s   .done
        tst.w   net_run
        beq.s   .here
        bsr     net_name_of
        bra.s   .done
.here:  lea     txt_p1(pc),a0
        cmp.w   #1,d1
        beq.s   .done
        lea     txt_p2(pc),a0
.done:  move.l  (sp)+,d1
        rts

; A0 = words → A1: after them, on their 0
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

; The next sprite: A0 = its picture, D1, D2 = where, D3 = its size (square), D4 = its scale (0: 1)
sprite: move.l  a1,-(sp)
        move.l  next_sprite,a1
        cmp.l   #VID+VID_SPRITE+(VID_SPRITES*VID_SPRITE_SIZE),a1
        bhs.s   .done
        move.l  a0,SPR_IMAGE(a1)
        swap    d1                              ; (16.16, and the registers take whole longs)
        clr.w   d1
        move.l  d1,SPR_X(a1)
        swap    d1
        swap    d2
        clr.w   d2
        move.l  d2,SPR_Y(a1)
        swap    d2
        move.w  d3,SPR_W(a1)
        move.w  d3,SPR_H(a1)
        move.l  d4,SPR_SCALEX(a1)
        move.l  d4,SPR_SCALEY(a1)
        clr.w   SPR_ALPHA(a1)
        clr.w   SPR_ANGLE(a1)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a1)
        lea     VID_SPRITE_SIZE(a1),a1
        move.l  a1,next_sprite
.done:  move.l  (sp)+,a1
        rts

LETTER_STEP     equ     14                      ; from a letter to the next

; A0 = words, D1, D2 = where, D3 = the colour: 0 white, 1 gold, 2 red, 3 blue → D1 after them
text:   movem.l d0/d3-d6/a0/a2-a3,-(sp)
        move.l  a0,a2
        mulu.w  #N_CHARS*18*18,d3
        move.l  #letters4,d6
        add.l   d3,d6
.each:  moveq   #0,d0
        move.b  (a2)+,d0
        beq.s   .done
        lea     chars,a3                        ; which letter
        moveq   #0,d5
.find:  move.b  (a3)+,d4
        beq.s   .skip
        cmp.b   d0,d4
        beq.s   .this
        addq.w  #1,d5
        bra.s   .find
.this:  mulu.w  #18*18,d5
        add.l   d6,d5
        tst.w   on_page
        bne.s   .page
        move.l  d5,a0
        moveq   #18,d3
        moveq   #0,d4
        bsr     sprite
        bra.s   .skip
.page:  sub.l   #letters4,d5                    ; the same one as RGB565
        lea     letters565,a0
        add.l   d5,d5
        add.l   d5,a0
        movem.l d1-d2,-(sp)
        move.w  d1,d0
        move.w  d2,d1
        moveq   #18,d2
        moveq   #18,d3
        moveq   #36,d4
        moveq   #BLT_MASK,d5
        bsr     blit
        movem.l (sp)+,d1-d2
.skip:  add.w   #LETTER_STEP,d1
        bra.s   .each
.done:  movem.l (sp)+,d0/d3-d6/a0/a2-a3
        rts

; The same in the middle of the line, D1 kept (at the foot if it is the time: D2 as it is)
text_c: movem.l d0-d1,-(sp)
        bsr     length
        move.w  #SW-2,d1
        sub.w   d0,d1
        asr.w   #1,d1
        bsr     text
        movem.l (sp)+,d0-d1
        rts

; → D0: how wide the words at A0 are
length: move.l  a0,-(sp)
        moveq   #-LETTER_STEP,d0
.each:  add.w   #LETTER_STEP,d0
        tst.b   (a0)+
        bne.s   .each
        move.l  (sp)+,a0
        rts

; D0 = a number → A0: its digits
number: movem.l d0-d1,-(sp)
        lea     digits+12,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        movem.l (sp)+,d0-d1
        rts

; ════════════════════════════════════════════════════════════════════════
; The sounds
; ════════════════════════════════════════════════════════════════════════

FIGHT_TEMPO     equ     138                     ; the song's own
V_SEA           equ     31
V_SFX           equ     24                      ; six voices, taken in turn

; The music (the first eight voices): A0 = a song, from its start if it is not the one that plays
play:   cmp.l   song_now,a0
        beq.s   .same
        move.l  a0,song_now
        tst.w   music_off
        beq.s   again
.same:  rts
again:  movem.l d0-d2/a0-a1,-(sp)
        moveq   #1,d1                           ; (round and round)
        rom     ROM_MUSICPLAY
        movem.l (sp)+,d0-d2/a0-a1
        ; (into pace)

; A little quicker each round, up to the tenth
pace:   movem.l d0-d2/a0-a1,-(sp)
        tst.w   players
        beq.s   .done
        tst.w   music_off
        bne.s   .done
        move.w  level,d2
        cmp.w   #10,d2
        bls.s   .most
        moveq   #10,d2
.most:  add.w   d2,d2
        add.w   #FIGHT_TEMPO-2,d2
        ext.l   d2
        moveq   #0,d1
        rom     ROM_MUSICSPEED
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; M: the music off, or on from its start
music_key:
        cmp.w   #ST_FORM,state                  ; (it is a letter there)
        beq.s   .done
        cmp.w   #ST_NAME,state
        beq.s   .done
        btst    #0,INP+INP_KEYS+2               ; M ($10)
        sne     d0
        ext.w   d0
        move.w  m_old,d1
        move.w  d0,m_old
        not.w   d1
        and.w   d0,d1
        beq.s   .done
        not.w   music_off
        beq.s   .on
        rom     ROM_MUSICSTOP
.done:  rts
.on:    move.l  song_now,a0
        bra     again

; The sea, always: soft noise that swells
sea_sound:
        lea     AUD+(V_SEA*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        move.l  #58<<16,AUD_PITCH(a0)
        move.l  #7<<16,AUD_VOLUME(a0)
        move.l  #2000<<16,AUD_ATTACK(a0)
        clr.l   AUD_DECAY(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #620<<16,AUD_CUTOFF(a0)
        clr.l   AUD_RESONANCE(a0)
        move.l  #LFO_SINE|(LFOT_VOLUME<<8),AUD_LFO1(a0)
        move.l  #$2000,AUD_LFO1_RATE(a0)        ; a wave in eight seconds
        move.l  #60<<16,AUD_LFO1_DEPTH(a0)
        move.l  #20<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        rts

; D0 = which: 0 chosen, 1 a sleeve, 2 a blow, 3 parried, 4 feet on the deck, 5 the bell, 6 a moon struck, 7 a firework
sfx:    tst.w   players                         ; (the title's fight is a quiet one)
        bne.s   sfx_on
        tst.w   d0
        beq.s   sfx_on
        rts
sfx_on: movem.l d0-d3/a0-a2,-(sp)
        lea     sfx_list(pc),a2
        move.w  d0,d3
.find:  tst.w   (a2)
        bmi     .done
        cmp.w   (a2),d3
        bne   .next
        move.w  sfx_voice,d0
        addq.w  #1,d0
        cmp.w   #6,d0
        blo.s   .turn
        moveq   #0,d0
.turn:  move.w  d0,sfx_voice
        lea     sfx_state,a1
        move.w  d0,d1
        mulu.w  #12,d1
        add.l   d1,a1
        add.w   #V_SFX,d0
        mulu.w  #AUD_VOICE,d0
        lea     AUD,a0
        add.l   d0,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        moveq   #0,d1
        move.w  2(a2),d1
        move.l  d1,AUD_WAVE(a0)
        move.l  4(a2),AUD_PITCH(a0)
        move.l  12(a2),AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  16(a2),AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #60<<16,AUD_RELEASE(a0)
        clr.l   AUD_PAN(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #24<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        move.l  a0,(a1)
        move.l  8(a2),4(a1)
        move.w  20(a2),8(a1)
.next:  lea     SFX_SIZE(a2),a2
        bra     .find
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; The sounds' sweeps, a frame
update_sfx:
        movem.l d0-d1/a0-a1,-(sp)
        lea     sfx_state,a1
        moveq   #6-1,d0
.next:  tst.w   8(a1)
        beq.s   .skip
        move.l  (a1),a0
        subq.w  #1,8(a1)
        bne.s   .sweep
        move.l  #CMD_KEYOFF,AUD_CMD(a0)
        bra.s   .skip
.sweep: move.l  4(a1),d1
        add.l   d1,AUD_PITCH(a0)
.skip:  lea     12(a1),a1
        dbf     d0,.next
        movem.l (sp)+,d0-d1/a0-a1
        rts

; which.w, wave.w, pitch.l (semitones 16.16), sweep.l (a frame), volume.l, decay.l, frames.w, 0.w
SFX_SIZE        equ     24
sfx_list:
        dc.w    0,WAVE_TRIANGLE
        dc.l    76<<16,$8000,30<<16,300<<16
        dc.w    18,0
        dc.w    1,WAVE_NOISE                    ; a sleeve: air
        dc.l    70<<16,$18000,11<<16,130<<16
        dc.w    8,0
        dc.w    2,WAVE_NOISE                    ; a blow: a slap …
        dc.l    66<<16,-$30000,30<<16,110<<16
        dc.w    8,0
        dc.w    2,WAVE_TRIANGLE                 ; … and a thump
        dc.l    45<<16,-$20000,44<<16,190<<16
        dc.w    10,0
        dc.w    3,WAVE_PULSE                    ; parried: wood on wood
        dc.l    64<<16,-$8000,26<<16,70<<16
        dc.w    5,0
        dc.w    3,WAVE_NOISE
        dc.l    80<<16,-$10000,22<<16,50<<16
        dc.w    4,0
        dc.w    4,WAVE_TRIANGLE                 ; feet on planks
        dc.l    38<<16,-$10000,30<<16,120<<16
        dc.w    8,0
        dc.w    5,WAVE_TRIANGLE                 ; the bell: three tones that do not quite agree
        dc.l    57<<16,0,34<<16,2600<<16
        dc.w    170,0
        dc.w    5,WAVE_TRIANGLE
        dc.l    $458000,0,24<<16,1700<<16
        dc.w    120,0
        dc.w    5,WAVE_TRIANGLE
        dc.l    $4C4000,0,14<<16,900<<16
        dc.w    70,0
        dc.w    6,WAVE_TRIANGLE                 ; a moon struck: a small bell
        dc.l    86<<16,0,30<<16,420<<16
        dc.w    34,0
        dc.w    6,WAVE_TRIANGLE
        dc.l    $621000,0,14<<16,260<<16
        dc.w    22,0
        dc.w    7,WAVE_NOISE                    ; a firework: it cracks, and rumbles over the sea
        dc.l    58<<16,-$6000,40<<16,900<<16
        dc.w    60,0
        dc.w    7,WAVE_TRIANGLE
        dc.l    40<<16,-$9000,50<<16,420<<16
        dc.w    26,0
        dc.w    -1

; ════════════════════════════════════════════════════════════════════════
; The words
; ════════════════════════════════════════════════════════════════════════

name_sets:      dc.w    0,2,3                   ; the names' colours
names:          dc.b    "WHITE",0,0,0,"RED",0,0,0,0,0,"BLUE",0,0,0,0
txt_wins:       dc.b    " WINS",0
txt_p1:         dc.b    "PLAYER 1",0
txt_p2:         dc.b    "PLAYER 2",0
txt_draw:       dc.b    "A DRAW",0
txt_plus1:      dc.b    "+1",0
txt_plus2:      dc.b    "+2",0
txt_100:        dc.b    "100",0
txt_round:      dc.b    "ROUND ",0
txt_bow:        dc.b    "BOW TO EACH OTHER",0
txt_ready:      dc.b    "READY ...",0
txt_fight:      dc.b    "FIGHT!",0
txt_over:       dc.b    "THIRD OF THREE - GAME OVER",0
txt_gone:       dc.b    "THE THIRD GOES HOME",0
txt_next:       dc.b    "ON TO THE NEXT ROUND",0
txt_best:       dc.b    "BEST ",0
txt_one:        dc.b    "1: ONE PLAYER",0
txt_twop:       dc.b    "2: TWO PLAYERS",0
txt_three:      dc.b    "3: ONLINE, UP TO THREE",0
txt_four:       dc.b    "4: THE BEST",0
txt_keys:       dc.b    "ARROWS MOVE, Z KICKS, X PUNCHES",0
txt_keys2:      dc.b    "PLAYER 2: W A S D, F AND G.   MUSIC: M",0
txt_title:      dc.b    0,1,2,3,3,$FE,4,5,5,6,7,$FF
        even
txt_modes:      dc.l    txt_one,txt_twop,txt_three,txt_four

        include "service.i"
        include "online.i"
        include "bonus.i"
        include "assets.i"
        include "scores.i"

        data
        even
fighter:        incbin  "fighter.bin"
        even
back:           incbin  "back.bin"
sea:            incbin  "sea.bin"
post0:          incbin  "post0.bin"
post1:          incbin  "post1.bin"
shadow:         incbin  "shadow.bin"
letters:        incbin  "letters.bin"
title:          incbin  "title.bin"
marks:          incbin  "marks.bin"
        even
song_title:     incbin  "title.n68s"
        even
song_fight:     incbin  "fight.n68s"

        bss
        even
draw_page:      ds.l    1
next_sprite:    ds.l    1
last_sprite:    ds.l    1
seed:           ds.l    1
score:          ds.l    1                       ; player 1's
best:           ds.l    1
song_now:       ds.l    1
state:          ds.w    1
state_t:        ds.w    1
clock:          ds.w    1
level:          ds.w    1                       ; the round: how good the others are
players:        ds.w    1                       ; 0 the title, 1, 2
out1:           ds.w    1                       ; ≠ 0: player 1 is out
out2:           ds.w    1
left:           ds.w    1                       ; players left after the round
gone:           ds.w    1                       ; how many went out in it
winner:         ds.w    1                       ; −1 a draw
time:           ds.w    1                       ; frames left
stop:           ds.w    1                       ; frames all stand still
input1:         ds.w    1
input2:         ds.w    1
input3:         ds.w    1                       ; (online: the third one's)
held1:          ds.w    1
new1:           ds.w    1                       ; player 1's: pressed now
title_mode:     ds.w    1                       ; 0 one player, 1 two, 2 online, 3 the best
speed_n:        ds.w    1                       ; quarters of a frame to be fought
on_page:        ds.w    1                       ; 1: words go on the page, not in sprites
start_old:      ds.w    1
start_new:      ds.w    1
esc_old:        ds.w    1
esc_new:        ds.w    1
music_off:      ds.w    1                       ; −1: it is off
m_old:          ds.w    1
burst_x:        ds.w    1
burst_y:        ds.w    1
burst_t:        ds.w    1
sfx_voice:      ds.w    1
digits:         ds.b    16
line_buf:       ds.b    64
sfx_state:      ds.b    12*6
pops:           ds.b    PP_SIZE*N_POPS
fighters:       ds.b    FT_SIZE*N_FIGHT
letters4:       ds.b    N_CHARS*18*18*4
        even
letters565:     ds.w    N_CHARS*18*18*4
looks:          ds.b    FIGHTER_SIZE*2*N_FIGHT
page0:          ds.b    PAGE_SIZE
page1:          ds.b    PAGE_SIZE
