; ACID BOX – as the demos on the Atari and the Amiga were, about 1990: a logo and a scroller distorted across and down, raster
; bars, balls, a pillar that twists, and a tune. The tune is Silver Box, a song for two TB-303s, and it leads all of it.
;
; The sixteen balls are the sixteen steps of the 303's line. When a step's note is struck its ball leaps, the higher the note
; the higher the ball: orange for a note, red for an accented one, green for one that slides into the next. How much the logo
; and the letters bend is the 303's cut-off and its resonance, the bars shine at the kick, and when the 303 sings alone, a
; string of balls draws what it sings, slides and all. The notes, the filter and the drums are read from the sound chip's
; registers and with ROM_MUSICSYNC.
;
; The line list does the old tricks. For each of the 240 lines it has
;   colour 0             the raster bars, painted into a table of 240 colours, the farthest first
;   the bitmap's address which line of the logo is shown there, and how far to one side: that is both the bend across and the
;                        one down, for two additions a line. In the pillar's part, at which of its 128 turns the line has it
;   the tiles' scroll    the same for the scroller, whose letters are tiles
;   a colour             of the letters, and of the logo: a rainbow through them
; so no pixel of the logo or the text is ever drawn again. The balls are sprites.
;
; Left, right, left, right, up, up, down opens a menu with how much it bends, how many bars, how heavy the balls are and so
; on (../silverbox/secret.i), kept in acidbox.cfg.
;
; Space or a mouse button goes on to the next part, Esc ends it.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o acidbox.n68 acidbox.s

        include "nova68.i"
        include "assets.i"

SECRET_BIG      equ     0                       ; the secret menu (secret.i)
SECRET_W        equ     40
SECRET_H        equ     30
SECRET_LAYER    equ     0
SECRET_BACK     equ     240
SECRET_TEXT     equ     241
SECRET_LIT      equ     242
SECRET_ITEMS    equ     7
C_GOTO          equ     0
C_BENDS         equ     1
C_BARS          equ     2
C_SHAPE         equ     3
C_GRAVITY       equ     4
C_SCROLL        equ     5
C_LETTERS       equ     6

TEXTS           equ     VID_TILE+VID_TILE_SIZE  ; the scroller's tile layer: behind the balls, and the menu before them
SW              equ     320
SH              equ     240
FLOOR           equ     152                     ; the line the balls bounce on
FLOOR_H         equ     26
TEXT_TOP        equ     178                     ; where the scroller may be, with its bends
TEXT_Y          equ     192
LOGO_Y          equ     12
SHAPE_Y         equ     72
LETTERS         equ     3                       ; the colours with one for each line: the letters'
METAL           equ     16                      ; … and the logo's

SAW             equ     AUD                     ; the 303's voice
SQUARE          equ     AUD+AUD_VOICE           ; the other one's, which sings in the middle
INS_SAW         equ     1
PAD_KICK        equ     SYNC_PAD+1
LOG_LOW         equ     1938                    ; log2 of the cut-off, 8.8: 190 Hz …
LOG_SPAN        equ     1143                    ; … up to 4,200

; what a part has
P_LOGO          equ     1
P_STEPS         equ     2
P_TEXT          equ     4
P_SHAPE         equ     8
P_SNAKE         equ     16
P_TWIST         equ     32
P_SEA           equ     64
P_FLASH         equ     128                     ; it begins with a white one

STEPS           equ     16
DOTS            equ     64                      ; the balls of a shape
STARS           equ     24
S_STARS         equ     0
S_MIRROR        equ     STARS
S_DOTS          equ     S_MIRROR+STEPS
S_STEPS         equ     S_DOTS+DOTS
SPRITES         equ     S_STEPS+STEPS
PRIO_LOW        equ     SPR_ON|(1<<SPR_PRIO)
PRIO_HIGH       equ     SPR_ON|(2<<SPR_PRIO)
GRAVITY         equ     56                      ; a frame, 8.8

        text

start:  lea     VID,a5
        move.w  #4,VID_MODE(a5)                 ; 320 × 240
        move.l  #STRIDE-SW,VID_MODULO(a5)
        clr.l   VID_SCROLLX(a5)
        move.w  #1,held
        lea     colours,a0
        lea     VID_PALETTE(a5),a1
        move.w  #256-1,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        lea     TEXTS(a5),a0                    ; the scroller: a map of 64 × 32 tiles, letters in two of its rows
        move.w  #64,TL_MAPW(a0)
        move.w  #32,TL_MAPH(a0)
        move.l  #map,TL_MAP(a0)
        move.l  #font,TL_TILES(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        move.l  #$E0080414,VID_PALETTE+(SECRET_BACK*4)(a5)
        move.l  #$FFC8D0E8,VID_PALETTE+(SECRET_TEXT*4)(a5)
        move.l  #$FFFFE030,VID_PALETTE+(SECRET_LIT*4)(a5)
        bsr     begin
        bsr     secret_load
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        bsr     build
        bsr     show
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID+VID_CTRL

frame:  rom     ROM_WAITVBL
        bsr     show
        bsr     secret                          ; the secret menu, if it is open
        tst.w   d0
        bne.s   .goes
        btst    #1,INP+INP_KEYS+5               ; Esc ($29)
        bne     quit
        bsr     skip
.goes:
        addq.l  #1,frames
        bsr     listen
        bsr     moves
        bsr     scroller
        bsr     rasters
        bsr     build
        bsr     stars
        bsr     steps
        bsr     dots
        bra     frame

quit:   rom     ROM_MUSICSTOP
        clr.w   VID+TEXTS+TL_CTRL
        clr.l   VID+VID_MODULO
        moveq   #0,d1
        rom     ROM_EXIT

; The list and the sprites made last are shown, and the other list is made next
show:   move.l  list_done,VID+VID_COPPER
        lea     sprite_table,a0
        lea     VID+VID_SPRITE,a1
        move.w  #((SPRITES*VID_SPRITE_SIZE)/4)-1,d0
.sprite:
        move.l  (a0)+,(a1)+
        dbf     d0,.sprite
        rts

; Where all is before anything has come
begin:  move.w  #-(LOGO_H+40)<<4,logo_y
        move.w  #(SH+40)<<4,text_y
        lea     step_balls,a0
        moveq   #0,d0
.ball:  move.w  d0,d1                           ; the balls: high up, each a little higher than the one before
        mulu.w  #26,d1
        add.w   #200,d1
        lsl.w   #7,d1
        move.w  d1,B_HIGH(a0)
        clr.w   B_SPEED(a0)
        clr.w   B_TIME(a0)
        lea     B_SIZE(a0),a0
        addq.w  #1,d0
        cmp.w   #STEPS,d0
        blo.s   .ball
        lea     star_table,a0
        moveq   #STARS-1,d7
.star:  bsr     random
        and.l   #$1FFFFFF,d0                    ; x 0 – 511, 16.16
        move.l  d0,(a0)+
        bsr     random
        and.w   #127,d0
        move.w  d0,(a0)+
        bsr     random
        and.w   #3,d0
        addq.w  #1,d0
        move.w  d0,(a0)+
        dbf     d7,.star
        lea     order,a0                        ; the shape's balls, in any order to begin with
        moveq   #0,d0
.dot:   move.w  d0,(a0)+
        addq.w  #1,d0
        cmp.w   #DOTS,d0
        blo.s   .dot
        rts

; Space or a mouse button: on to the next part. The song is started where that begins
skip:   moveq   #0,d2
        move.w  INP+INP_MOUSE_BTN,d2
        btst    #4,INP+INP_KEYS+5               ; Space ($2C)
        beq.s   .nospace
        moveq   #1,d2
.nospace:
        tst.w   d2
        beq     .up
        tst.w   held                            ; (once each time; the click that started the demo is none)
        bne     .done
        move.w  position,d0
        lea     stops(pc),a1
.part:  move.w  (a1)+,d3
        beq.s   .this                           ; (past the last: the first)
        cmp.w   d3,d0
        bge.s   .part
.this:  bsr.s   go_to
.up:    move.w  d2,held
.done:  rts

; The song, and the text, from the song's place D3
go_to:  lea     song,a0
        move.w  d3,$2C(a0)                      ; the song's own place to start at (docs/manual/35-songs.md)
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        clr.w   song+$2C                        ; (at its end it begins from the start)
        clr.l   heard
        lea     texts(pc),a1                    ; the text is that part's as well
.text:  move.w  (a1)+,d0
        beq.s   .none
        move.l  (a1)+,a0
        cmp.w   d0,d3
        bne.s   .text
        move.l  a0,text_next
.none:  rts
stops:  dc.w    3,6,10,13,15,17,19,0
texts:  dc.w    10
        dc.l    message10
        dc.w    13
        dc.l    message13
        dc.w    15
        dc.l    message15
        dc.w    17
        dc.l    message17
        dc.w    19
        dc.l    message19
        dc.w    0

; ── The song's parts ────────────────────────────────────────────────────

; For each place in the song: what there is, how many bars, and which shape the balls make
        even
parts:  dc.w    P_STEPS,0,0
        dc.w    P_STEPS|P_LOGO,1,0
        dc.w    P_STEPS|P_LOGO,3,0
        dc.w    P_STEPS|P_LOGO|P_TEXT,4,0
        dc.w    P_STEPS|P_LOGO|P_TEXT,6,0               ; 4: the groove
        dc.w    P_STEPS|P_LOGO|P_TEXT,6,0
        dc.w    P_STEPS|P_SHAPE|P_TEXT,4,0              ; 6: the two of them
        dc.w    P_STEPS|P_SHAPE|P_TEXT,5,1
        dc.w    P_STEPS|P_SHAPE|P_TEXT,6,3
        dc.w    P_STEPS|P_SHAPE|P_TEXT,7,2
        dc.w    P_SEA|P_SNAKE|P_LOGO|P_TEXT,0,0         ; 10: alone
        dc.w    P_SEA|P_SNAKE|P_LOGO|P_TEXT,0,0
        dc.w    P_STEPS|P_LOGO|P_TEXT,2,0               ; 12: it comes back
        dc.w    P_STEPS|P_LOGO|P_TEXT|P_FLASH,8,0       ; 13: all of it
        dc.w    P_STEPS|P_SHAPE|P_TEXT,8,5
        dc.w    P_TWIST|P_SHAPE|P_TEXT,3,2              ; 15: the other drums
        dc.w    P_TWIST|P_SHAPE|P_TEXT,3,2
        dc.w    P_STEPS|P_SHAPE|P_TEXT|P_FLASH,8,4      ; 17: the smile
        dc.w    P_STEPS|P_LOGO|P_TEXT,8,0
        dc.w    P_STEPS|P_LOGO|P_TEXT,5,0               ; 19: one after another goes
        dc.w    P_STEPS|P_LOGO|P_TEXT,2,0
        dc.w    P_STEPS,0,0
PARTS           equ     22

; ── The music ───────────────────────────────────────────────────────────

; D1 = what (as MusicSync's), A2 = how many there had been → Z clear if there is a new one
new_one:
        rom     ROM_MUSICSYNC
        swap    d0
        cmp.w   (a2),d0
        beq.s   .same
        move.w  d0,(a2)
.same:  rts

listen: rom     ROM_MUSICPOS
        tst.l   d0
        bmi     .done
        move.w  d0,row
        swap    d0
        cmp.w   #PARTS,d0
        blo.s   .known
        moveq   #0,d0
.known: cmp.w   position,d0
        beq.s   .same
        move.w  d0,position
        cmp.w   #3,d0                           ; (the text begins with its first part)
        bne.s   .on
        move.l  #message3,text_next
.on:    lea     parts,a0
        mulu.w  #6,d0
        add.l   d0,a0
        move.w  (a0)+,d1
        move.w  d1,has
        btst    #7,d1
        beq.s   .same
        move.w  #3,flash
.same:
        moveq   #0,d0                           ; the bars and the shape: the song's, unless the menu says others
        move.b  chosen+C_BARS,d0
        beq.s   .songs
        lea     bar_counts(pc),a0
        move.w  (a0,d0.w*2),bars
        bra.s   .barred
.songs: move.w  position,d0
        mulu.w  #6,d0
        lea     parts,a0
        move.w  2(a0,d0.w),bars
.barred:
        moveq   #0,d0
        move.b  chosen+C_SHAPE,d0
        subq.w  #1,d0
        bpl.s   .chosen
        move.w  position,d0
        mulu.w  #6,d0
        lea     parts,a0
        move.w  4(a0,d0.w),d0
.chosen:
        cmp.w   shape,d0
        beq.s   .shaped
        move.w  shape,shape_was
        move.w  d0,shape
        clr.w   shape_way                       ; (from the one shape to the other)
.shaped:
        clr.w   dark                            ; the last beat before all of it: nothing at all
        cmp.w   #12,position
        bne.s   .light
        cmp.w   #60,row
        blo.s   .light
        st      dark
.light:
        move.w  kick,d0
        mulu.w  #226,d0
        lsr.l   #8,d0
        move.w  d0,kick
        move.w  shake,d0
        mulu.w  #236,d0
        lsr.l   #8,d0
        move.w  d0,shake
        lea     heard,a2
        move.w  #PAD_KICK,d1
        bsr     new_one
        beq.s   .nokick
        move.w  #256,kick
        add.w   #900,turn_speed                 ; the pillar is given a push
.nokick:
        addq.l  #2,a2
        moveq   #INS_SAW,d1
        bsr     new_one
        beq.s   .nosaw
        bsr     leap
.nosaw:
        ; the filter: how open it is, 0 – 256, and the resonance likewise
        lea     SAW,a4
        btst    #4,has+1
        beq.s   .this
        lea     SQUARE,a4
.this:  move.l  AUD_CUTOFF(a4),d0
        bsr     how_open
        lea     open,a0
        bsr.s   ease
        move.w  AUD_RESONANCE(a4),d0
        sub.w   #58,d0
        bpl.s   .res
        moveq   #0,d0
.res:   mulu.w  #7,d0
        cmp.w   #256,d0
        bls.s   .high
        move.w  #256,d0
.high:  lea     squeal,a0
        bsr.s   ease
.done:  rts

; (A0) goes an eighth of its way to D0
ease:   sub.w   (a0),d0
        move.w  d0,d1
        asr.w   #3,d0
        bne.s   .some
        tst.w   d1
        beq.s   .some
        moveq   #1,d0
        tst.w   d1
        bpl.s   .some
        moveq   #-1,d0
.some:  add.w   d0,(a0)
        rts

; D0 = a cut-off in Hz, 16.16 → D0 = how open it is, 0 – 256: even steps are even octaves
how_open:
        clr.w   d0
        swap    d0
        beq.s   .shut
        moveq   #31,d2                          ; log2: which is the highest bit, and what follows it as a fraction
.bit:   add.l   d0,d0
        bcs.s   .found
        dbf     d2,.bit
.found:
        rol.l   #8,d0
        and.w   #255,d0
        lsl.w   #8,d2
        or.w    d2,d0
        sub.w   #LOG_LOW,d0
        bmi.s   .shut
        cmp.w   #LOG_SPAN,d0
        bls.s   .in
        move.w  #LOG_SPAN,d0
.in:    ext.l   d0
        lsl.l   #8,d0
        divu.w  #LOG_SPAN,d0
        and.l   #$FFFF,d0
        rts
.shut:  moveq   #0,d0
        rts

; A note of the 303's: the ball of its step leaps
B_HIGH          equ     0                       ; how high it is over the floor, 8.7 (up to 255)
B_SPEED         equ     2                       ; upwards, 8.8
B_TIME          equ     4                       ; how long its colour stays
B_HUE           equ     6
B_SIZE          equ     8

leap:   moveq   #15,d2
        and.w   row,d2
        lea     step_balls,a0
        lea     (a0,d2.w*8),a0
        move.l  SAW+AUD_PITCH,d0
        swap    d0
        sub.w   #33,d0                          ; from the lowest A
        bpl.s   .over
        moveq   #0,d0
.over:  mulu.w  #20,d0
        add.w   #860,d0
        moveq   #1,d1                           ; orange
        tst.l   SAW+AUD_ACCENT
        beq.s   .plain
        moveq   #0,d1                           ; red, and higher
        add.w   #170,d0
        move.w  #256,shake
.plain: tst.l   SAW+AUD_GLIDE
        beq.s   .struck
        moveq   #3,d1                           ; green
.struck:
        move.w  d0,B_SPEED(a0)
        move.w  d1,B_HUE(a0)
        move.w  #22,B_TIME(a0)
        rts

; ── What moves ──────────────────────────────────────────────────────────

moves:  ; the logo comes from above and falls into its place, the text from below (12.4)
        move.w  #-(LOGO_H+40)<<4,d0
        btst    #0,has+1
        beq.s   .away
        move.w  #LOGO_Y<<4,d0
.away:  lea     logo_y,a0
        lea     logo_v,a1
        bsr     .spring
        move.w  #(SH+40)<<4,d0
        btst    #2,has+1
        beq.s   .below
        move.w  #TEXT_Y<<4,d0
.below: lea     text_y,a0
        lea     text_v,a1
        bsr     .spring
        ; the sea's colours come and go
        moveq   #0,d0
        btst    #6,has+1
        beq.s   .club
        move.w  #240,d0
.club:  cmp.w   sea,d0
        beq.s   .there
        bhi.s   .in
        subq.w  #4,sea
        bra.s   .there
.in:    addq.w  #2,sea
.there: ; the shape: it grows out of its middle
        moveq   #0,d0
        btst    #3,has+1
        beq.s   .none
        move.w  #256,d0
.none:  lea     shape_size,a0
        bsr     ease
        move.w  shape_way,d0
        cmp.w   #256,d0
        bhs.s   .whole
        addq.w  #4,shape_way
.whole: ; the waves' angles go on, faster as the filter opens
        move.w  open,d0
        lsr.w   #1,d0
        add.w   #150,d0
        btst    #6,has+1
        beq.s   .fast
        move.w  #96,d0
.fast:  add.w   d0,wave1
        move.w  d0,d1
        lsr.w   #1,d1
        add.w   d0,d1
        sub.w   d1,wave2
        move.w  d0,d1
        lsr.w   #2,d1
        add.w   d0,d1
        add.w   d1,wave3
        ; the pillar turns
        move.w  turn_speed,d0
        add.w   d0,turn
        muls.w  #244,d0
        asr.l   #8,d0
        cmp.w   #110,d0
        bge.s   .turns
        move.w  #110,d0
.turns: move.w  d0,turn_speed
        rts

; (A0) goes to D0 as if on a spring, its speed (A1)
.spring:
        sub.w   (a0),d0
        muls.w  #14,d0
        asr.l   #8,d0
        move.w  (a1),d1
        muls.w  #218,d1
        asr.l   #8,d1
        add.w   d0,d1
        move.w  d1,(a1)
        add.w   d1,(a0)
        rts

; ── The scroller ────────────────────────────────────────────────────────

SCROLL_SPEED    equ     $30000                  ; pixels a frame, 16.16

scroller:
        btst    #2,has+1
        beq.s   .done
        move.l  scroll,d0
        lea     speeds(pc),a0                   ; (the menu's: slow, as it is, fast)
        moveq   #0,d1
        move.b  chosen+C_SCROLL,d1
        add.l   (a0,d1.w*4),d0
        move.l  d0,scroll
        swap    d0                              ; (the map is 1,024 pixels round: the letters that come are put in it ahead)
        ext.l   d0
        add.l   #SW+64,d0
        lsr.l   #5,d0
        and.w   #31,d0
        cmp.w   letter_at,d0
        beq.s   .done
        move.w  d0,letter_at
        move.l  text_next,a0
        moveq   #0,d1
        move.b  (a0)+,d1
        bne.s   .more
        lea     message3,a0                     ; from the start again
        move.b  (a0)+,d1
.more:  move.l  a0,text_next
        sub.w   #32,d1
        lsl.w   #2,d1                           ; four tiles each
        lea     map+(16*64*2),a1
        lsl.w   #2,d0
        lea     (a1,d0.w),a1
        move.w  d1,(a1)
        addq.w  #1,d1
        move.w  d1,2(a1)
        addq.w  #1,d1
        move.w  d1,64*2(a1)
        addq.w  #1,d1
        move.w  d1,130(a1)               ; (64 × 2 + 2)
.done:  rts

speeds: dc.l    $18000,SCROLL_SPEED,$50000

; The menu has been changed: D0 = its line. Where to go is gone to at once, the rest is seen as it is
secret_changed:
        tst.w   d0
        bne.s   .done
        moveq   #0,d0
        move.b  chosen+C_GOTO,d0
        lea     places(pc),a0
        move.w  (a0,d0.w*2),d3
        bsr     go_to
.done:  rts
places: dc.w    0,3,6,10,13,15,17,19

        include "../silverbox/secret.i"

; ── The raster bars ─────────────────────────────────────────────────────

; line_colours: what is behind all, line by line
rasters:
        lea     line_colours,a1
        tst.w   dark
        beq.s   .light
        move.w  #SH-1,d0
.black: move.l  #$FF000000,(a1)+
        dbf     d0,.black
        rts
.light: tst.w   flash
        beq.s   .plain
        subq.w  #1,flash
        move.w  #SH-1,d0
.white: move.l  #$FFFFF6D8,(a1)+
        dbf     d0,.white
        rts
.plain: moveq   #0,d0
        move.w  sea,d0
        lsr.w   #4,d0
        mulu.w  #SH*4,d0
        lea     ground,a0
        add.l   d0,a0
        move.w  #SH-1,d0
.ground:
        move.l  (a0)+,(a1)+
        dbf     d0,.ground

        lea     sine_table,a2
        moveq   #0,d5                           ; the far half of their round first, then the near one
.pass:  moveq   #0,d6
.bar:   cmp.w   bars,d6
        bhs     .passed
        move.w  wave1,d0                        ; where on it this one is
        lsr.w   #8,d0
        add.w   frames+2,d0
        move.w  d6,d1
        mulu.w  #23,d1
        add.w   d1,d0
        move.w  d0,d1
        add.w   #64,d1
        and.w   #255,d1
        move.w  (a2,d1.w*2),d1                  ; its cosine: how near
        bpl.s   .near
        tst.w   d5
        bne     .next
        moveq   #1,d3                           ; how strong: 1, and 3 when near …
        bra.s   .where
.near:  tst.w   d5
        beq     .next
        moveq   #3,d3
.where: move.w  kick,d2                         ; … and more at the kick
        lsr.w   #6,d2
        add.w   d2,d3
        cmp.w   #7,d3
        bls.s   .strong
        moveq   #7,d3
.strong:
        and.w   #255,d0
        move.w  (a2,d0.w*2),d0                  ; ±256
        move.w  open,d1
        lsr.w   #3,d1
        add.w   #30,d1                          ; how far they go: 30 – 62 lines
        muls.w  d1,d0
        asr.l   #8,d0
        add.w   #(FLOOR/2)-(BAR_H/2)-4,d0
        lea     line_colours,a1
        lea     (a1,d0.w*4),a1
        move.w  d6,d1                           ; (its colour, and how strong)
        lsl.w   #3,d1
        add.w   d3,d1
        mulu.w  #BAR_H*4,d1
        lea     bar_colours,a0
        add.l   d1,a0
        moveq   #BAR_H-1,d1
.line:  move.l  (a0)+,(a1)+
        dbf     d1,.line
.next:  addq.w  #1,d6
        bra     .bar
.passed:
        addq.w  #1,d5
        cmp.w   #2,d5
        blo     .pass

        ; the floor the balls stand on: a light at its edge that fades towards you
        btst    #1,has+1
        beq.s   .done
        lea     line_colours+(FLOOR*4),a1
        move.w  kick,d0
        lsr.w   #6,d0
        addq.w  #3,d0
        add.w   #5*8,d0                         ; blue
        mulu.w  #BAR_H*4,d0
        lea     bar_colours+(8*4),a0
        add.l   d0,a0
        moveq   #0,d1
.floor: move.w  d1,d2
        mulu.w  #10,d2
        divu.w  #FLOOR_H,d2
        cmp.w   #8,d2
        bhi.s   .done
        move.l  (a0,d2.w*4),(a1)+
        addq.w  #1,d1
        cmp.w   #FLOOR_H,d1
        blo.s   .floor
.done:  rts

; ── The line list ───────────────────────────────────────────────────────

; For each line: what is behind it, which line of the picture it shows, and the letters' place and colour
build:  move.l  list_next,a0
        move.l  a0,d0
        move.l  list_done,list_next
        move.l  d0,list_done
        lea     line_colours,a1
        lea     sine_table,a2
        lea     steel,a3
        lea     rainbow,a4
        ; how much the logo bends: across by the filter, more after an accent, and down
        move.w  open,d0
        lsr.w   #3,d0
        addq.w  #3,d0
        move.w  shake,d1
        lsr.w   #4,d1
        add.w   d1,d0
        move.w  d0,bend1                        ; 3 – 51
        move.w  squeal,d0
        lsr.w   #4,d0
        move.w  d0,bend2                        ; 0 – 16
        move.w  open,d0
        lsr.w   #5,d0
        addq.w  #2,d0
        move.w  d0,bend3                        ; 2 – 10
        move.w  open,d0                         ; … and the text
        lsr.w   #4,d0
        addq.w  #3,d0
        move.w  d0,bend4
        move.w  open,d0
        lsr.w   #5,d0
        addq.w  #3,d0
        move.w  d0,bend5
        lea     bend1,a5                        ; as much as the menu says, within what the picture has beside the logo
        lea     bend_most(pc),a6
        lea     bend_much(pc),a4
        moveq   #0,d1
        move.b  chosen+C_BENDS,d1
        move.w  (a4,d1.w*2),d1
        moveq   #5-1,d2
.bend:  move.w  (a5),d0
        mulu.w  d1,d0
        lsr.l   #8,d0
        cmp.w   (a6)+,d0
        bls.s   .bent
        move.w  -2(a6),d0
.bent:  move.w  d0,(a5)+
        dbf     d2,.bend
        lea     rainbow,a4
        tst.b   chosen+C_LETTERS
        beq.s   .rainbow
        lea     steel,a4
.rainbow:
        move.w  wave1,d0
        lsr.w   #8,d0
        move.w  d0,at1
        move.w  wave2,d0
        lsr.w   #8,d0
        move.w  d0,at2
        move.w  wave3,d0
        lsr.w   #8,d0
        move.w  d0,at3
        move.w  logo_y,d0
        asr.w   #4,d0
        move.w  d0,logo_at
        move.w  text_y,d0
        asr.w   #4,d0
        move.w  d0,text_at

        clr.w   (a0)+                           ; above the text's place there is none
        move.w  #TEXTS+TL_SCROLLY,(a0)+
        clr.l   (a0)+
        moveq   #0,d7
        moveq   #0,d6                           ; the line × STRIDE
.line:  move.w  d7,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  (a1)+,(a0)+

        ; the picture's line: none, the pillar's or the logo's
        move.l  #nothing,d5
        tst.w   dark
        bne     .picture
        btst    #5,has+1
        beq.s   .logo
        cmp.w   #TEXT_TOP-4,d7
        bhs     .picture
        move.w  d7,d0                           ; the pillar: how far it has turned at this line
        add.w   d7,d0
        add.w   at1,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d0
        move.w  open,d1
        lsr.w   #1,d1
        add.w   #30,d1
        muls.w  d1,d0
        asr.l   #8,d0
        move.w  turn,d1
        lsr.w   #8,d1
        add.w   d1,d0
        and.w   #TWISTS-1,d0
        mulu.w  #STRIDE,d0
        add.l   #twist+MARGIN,d0
        move.l  d0,d5
        move.w  d7,d0                           ; … and to which side it leans
        add.w   at2,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d0
        muls.w  #22,d0
        asr.l   #8,d0
        ext.l   d0
        add.l   d0,d5
        bra     .picture
.logo:  move.w  d7,d0                           ; the logo: the bend down says which of its lines it is …
        mulu.w  #3,d0
        add.w   at3,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d0
        muls.w  bend3,d0
        asr.l   #8,d0
        add.w   d7,d0
        sub.w   logo_at,d0
        bmi     .picture
        cmp.w   #LOGO_H,d0
        bhs     .picture
        mulu.w  #STRIDE,d0
        add.l   #logo+MARGIN,d0
        move.l  d0,d5
        move.w  d7,d0                           ; … and two waves how far to one side
        add.w   d7,d0
        add.w   at1,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d0
        muls.w  bend1,d0
        move.w  d7,d1
        mulu.w  #7,d1
        add.w   at2,d1
        and.w   #255,d1
        move.w  (a2,d1.w*2),d1
        muls.w  bend2,d1
        add.l   d1,d0
        asr.l   #8,d0
        add.l   d0,d5
        move.w  d7,(a0)+                        ; its metal
        move.w  #VID_PALETTE+(METAL*4),(a0)+
        move.w  d7,d0
        sub.w   logo_at,d0
        mulu.w  #3,d0
        add.w   #20,d0
        move.w  kick,d1
        lsr.w   #3,d1
        add.w   d1,d0
        and.w   #255,d0
        move.l  (a3,d0.w*4),(a0)+
.picture:
        sub.l   d6,d5                           ; (the chip adds the lines above)
        move.w  d7,(a0)+
        move.w  #VID_BITMAP,(a0)+
        move.l  d5,(a0)+

        ; the text
        cmp.w   #TEXT_TOP,d7
        blo     .nexttext
        tst.w   dark
        bne     .nexttext
        move.w  d7,(a0)+
        move.w  #TEXTS+TL_SCROLLX,(a0)+
        move.w  d7,d0
        mulu.w  #5,d0
        add.w   at1,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d0
        muls.w  bend4,d0
        asr.l   #8,d0
        ext.l   d0
        moveq   #0,d1
        move.w  scroll,d1
        add.l   d1,d0
        move.l  d0,(a0)+
        move.w  d7,(a0)+
        move.w  #TEXTS+TL_SCROLLY,(a0)+
        move.w  d7,d0
        lsl.w   #2,d0
        add.w   at3,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d0
        muls.w  bend5,d0
        asr.l   #8,d0
        sub.w   text_at,d0                      ; (a line outside the letters shows the empty rows round them)
        add.w   #256,d0
        ext.l   d0
        move.l  d0,(a0)+
        move.w  d7,(a0)+
        move.w  #VID_PALETTE+(LETTERS*4),(a0)+
        move.w  d7,d0
        lsl.w   #2,d0
        sub.w   frames+2,d0
        and.w   #255,d0
        move.l  (a4,d0.w*4),(a0)+
.nexttext:
        add.l   #STRIDE,d6
        addq.w  #1,d7
        cmp.w   #SH,d7
        blo     .line
        move.w  #COP_END,(a0)+
        rts

bend_much:
        dc.w    0,110,256,430,700
bend_most:
        dc.w    58,20,16,60,14
bar_counts:
        dc.w    0,0,2,4,6,8

; ── The balls ───────────────────────────────────────────────────────────

; The sixteen steps': each falls, bounces, and mirrors itself in the floor. When their part is over they float away
steps:  lea     gravities(pc),a0
        moveq   #0,d0
        move.b  chosen+C_GRAVITY,d0
        move.w  (a0,d0.w*2),gravity
        lea     step_balls,a0
        lea     sprite_table+(S_STEPS*VID_SPRITE_SIZE),a1
        lea     sprite_table+(S_MIRROR*VID_SPRITE_SIZE),a2
        moveq   #0,d7
.ball:  move.w  B_SPEED(a0),d1
        move.w  B_HIGH(a0),d0
        btst    #1,has+1
        bne.s   .falls
        add.w   #14,d1                          ; up, up and away
        cmp.w   #230<<7,d0
        blo.s   .moves
        clr.w   d1
        bra.s   .moves
.falls: sub.w   gravity,d1
.moves: move.w  d1,d2
        asr.w   #1,d2                           ; (8.8 to 8.7)
        add.w   d2,d0
        bpl.s   .over
        moveq   #0,d0                           ; on the floor: back up, not as fast
        neg.w   d1
        muls.w  #118,d1
        asr.l   #8,d1
        cmp.w   #GRAVITY*2,d1
        bhs.s   .over
        moveq   #0,d1
.over:  move.w  d0,B_HIGH(a0)
        move.w  d1,B_SPEED(a0)
        moveq   #7,d3                           ; silver, or the note's colour for a while
        tst.w   B_TIME(a0)
        beq.s   .silver
        subq.w  #1,B_TIME(a0)
        move.w  B_HUE(a0),d3
.silver:
        mulu.w  #BALL*BALL,d3
        add.l   #balls,d3
        lsr.w   #7,d0                           ; pixels
        move.w  d7,d4                           ; x
        mulu.w  #20,d4
        subq.w  #2,d4
        swap    d4
        clr.w   d4
        clr.w   SPR_CTRL(a1)
        clr.w   SPR_CTRL(a2)
        tst.w   dark
        bne     .next
        cmp.w   #FLOOR+10,d0
        bhs.s   .next
        move.l  d4,SPR_X(a1)
        move.l  d3,SPR_IMAGE(a1)
        move.w  #FLOOR-BALL,d5
        sub.w   d0,d5
        swap    d5
        clr.w   d5
        move.l  d5,SPR_Y(a1)
        move.l  #(BALL<<16)|BALL,SPR_W(a1)
        clr.l   SPR_SCALEX(a1)
        clr.l   SPR_SCALEY(a1)
        clr.w   SPR_ANGLE(a1)
        clr.w   SPR_ALPHA(a1)
        move.w  #PRIO_HIGH,SPR_CTRL(a1)
        cmp.w   #46,d0                          ; its mirror image, fainter the higher it is
        bhs.s   .next
        move.l  d4,SPR_X(a2)
        move.l  d3,SPR_IMAGE(a2)
        move.w  d0,d5
        lsr.w   #1,d5
        add.w   #FLOOR-5,d5
        swap    d5
        clr.w   d5
        move.l  d5,SPR_Y(a2)
        move.l  #(BALL<<16)|BALL,SPR_W(a2)
        clr.l   SPR_SCALEX(a2)
        move.l  #$9000,SPR_SCALEY(a2)
        clr.w   SPR_ANGLE(a2)
        move.w  d0,d5
        lsl.w   #1,d5
        add.w   #150,d5
        move.w  d5,SPR_ALPHA(a2)
        move.w  #PRIO_LOW|SPR_FLIPY,SPR_CTRL(a2)
.next:  lea     B_SIZE(a0),a0
        lea     VID_SPRITE_SIZE(a1),a1
        lea     VID_SPRITE_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #STEPS,d7
        blo     .ball
        rts

gravities:
        dc.w    22,GRAVITY,130                  ; the moon's, ours, Jupiter's

; The sixty-four: a shape that turns, or the string that draws what the 303 sings
dots:   btst    #4,has+1
        bne     snake
        cmp.w   #6,shape_size
        blo     none
        tst.w   dark
        bne     none
        move.w  #-1,snake_at                    ; (the string begins anew next time)
        ; how it is turned: sines and cosines, ±256
        lea     sine_table,a2
        move.l  frames,d0
        move.w  d0,d1
        and.w   #255,d0
        move.w  (a2,d0.w*2),d2                  ; round the upright axis
        add.w   #64,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),d3
        cmp.w   #4,shape                        ; (the smile only sways, or it would be seen from behind)
        bne.s   .round
        lsl.w   #1,d1
        and.w   #255,d1
        move.w  (a2,d1.w*2),d1
        asr.w   #3,d1
        and.w   #255,d1
        move.w  (a2,d1.w*2),d2
        add.w   #64,d1
        and.w   #255,d1
        move.w  (a2,d1.w*2),d3
.round: move.w  d2,turn_s1
        move.w  d3,turn_c1
        move.w  wave1,d0                        ; and it nods
        lsr.w   #8,d0
        move.w  (a2,d0.w*2),d0
        asr.w   #3,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),turn_s2
        add.w   #64,d0
        and.w   #255,d0
        move.w  (a2,d0.w*2),turn_c2
        move.w  kick,d0                         ; larger at the kick
        lsr.w   #2,d0
        add.w   #256,d0
        mulu.w  shape_size,d0
        lsr.l   #8,d0
        move.w  d0,size_now

        ; each point between the two shapes, turned, and seen from the front
        lea     shapes,a0
        move.w  shape_was,d0
        mulu.w  #DOTS*6,d0
        lea     (a0,d0.l),a3
        move.w  shape,d0
        mulu.w  #DOTS*6,d0
        lea     (a0,d0.l),a4
        lea     seen,a1
        move.w  #DOTS-1,d7
.point: move.w  shape_way,d6
        rept    3
        move.w  (a3)+,d0
        move.w  (a4)+,d1
        sub.w   d0,d1
        muls.w  d6,d1
        asr.l   #8,d1
        add.w   d0,d1
        muls.w  size_now,d1
        asr.l   #8,d1
        move.w  d1,-(sp)
        endr
        move.w  (sp)+,d2                        ; z, y, x
        move.w  (sp)+,d1
        move.w  (sp)+,d0
        move.w  d0,d3                           ; x' = x c + z s, z' = z c − x s
        muls.w  turn_c1,d3
        move.w  d2,d4
        muls.w  turn_s1,d4
        add.l   d4,d3
        asr.l   #8,d3
        muls.w  turn_c1,d2
        muls.w  turn_s1,d0
        sub.l   d0,d2
        asr.l   #8,d2
        move.w  d1,d4                           ; y' = y c − z s, z' = z c + y s
        muls.w  turn_c2,d4
        move.w  d2,d5
        muls.w  turn_s2,d5
        sub.l   d5,d4
        asr.l   #8,d4
        muls.w  turn_c2,d2
        muls.w  turn_s2,d1
        add.l   d1,d2
        asr.l   #8,d2
        move.w  d2,d0                           ; how near: 39,000 / (320 + z), 8.8
        add.w   #320,d0
        move.l  #39000,d1
        divu.w  d0,d1
        muls.w  d1,d3
        asr.l   #8,d3
        muls.w  d1,d4
        asr.l   #8,d4
        move.w  d3,(a1)+
        move.w  d4,(a1)+
        move.w  d2,(a1)+
        move.w  d1,(a1)+
        dbf     d7,.point

        ; the farthest first: the order they had in the last frame is nearly right
        lea     order,a0
        lea     seen,a1
        moveq   #1,d7
.sort:  move.w  (a0,d7.w*2),d0
        move.w  4(a1,d0.w*8),d1
        move.w  d7,d6
.down:  move.w  -2(a0,d6.w*2),d2
        cmp.w   4(a1,d2.w*8),d1
        ble.s   .place
        move.w  d2,(a0,d6.w*2)
        subq.w  #1,d6
        bne.s   .down
.place: move.w  d0,(a0,d6.w*2)
        addq.w  #1,d7
        cmp.w   #DOTS,d7
        blo.s   .sort

        lea     sprite_table+(S_DOTS*VID_SPRITE_SIZE),a2
        move.w  #DOTS-1,d7
.sprite:
        move.w  (a0)+,d6
        lea     (a1,d6.w*8),a3
        movem.w (a3),d0-d3                      ; x, y, z, how near
        clr.w   SPR_CTRL(a2)
        btst    #5,has+1                        ; behind the pillar
        beq.s   .free
        tst.w   d2
        bmi.s   .free
        cmp.w   #52,d0
        bgt.s   .free
        cmp.w   #-52,d0
        bgt     .hidden
.free:  add.w   #(SW/2)-(BALL/2),d0
        add.w   #SHAPE_Y-(BALL/2),d1
        btst    #5,has+1
        beq.s   .high
        add.w   #14,d1
.high:  swap    d0
        clr.w   d0
        swap    d1
        clr.w   d1
        move.l  d0,SPR_X(a2)
        move.l  d1,SPR_Y(a2)
        cmp.w   #4,shape                        ; its colour: the smile's yellow, else eight in turn
        beq.s   .smile
        lsr.w   #3,d6
        move.w  frames+2,d0
        lsr.w   #5,d0
        add.w   d0,d6
        and.w   #7,d6
        bra.s   .hue
.smile: moveq   #2,d6
.hue:   mulu.w  #BALL*BALL,d6
        add.l   #balls,d6
        move.l  d6,SPR_IMAGE(a2)
        move.l  #(BALL<<16)|BALL,SPR_W(a2)
        ext.l   d3
        mulu.w  #320,d3                         ; (122 in the middle: 0.6 of its size)
        move.l  d3,SPR_SCALEX(a2)
        move.l  d3,SPR_SCALEY(a2)
        clr.w   SPR_ANGLE(a2)
        clr.w   SPR_ALPHA(a2)
        move.w  #SPR_ON|(2<<SPR_PRIO),SPR_CTRL(a2)
.hidden:
        lea     VID_SPRITE_SIZE(a2),a2
        dbf     d7,.sprite
        rts

; None of them
none:   lea     sprite_table+(S_DOTS*VID_SPRITE_SIZE),a2
        moveq   #DOTS-1,d7
.off:   clr.w   SPR_CTRL(a2)
        lea     VID_SPRITE_SIZE(a2),a2
        dbf     d7,.off
        rts

; The string: its head is as high as the note, and what it was a while ago is farther to the left
SNAKE_N         equ     256                     ; as long back as is kept, frames
snake:  move.w  snake_at,d0
        bpl.s   .goes
        lea     snake_high,a0                   ; (at first: level)
        move.w  #SNAKE_N-1,d1
.level: move.w  #110<<4,(a0)+
        dbf     d1,.level
        move.w  #110<<4,snake_y
        moveq   #0,d0
.goes:  addq.w  #1,d0
        and.w   #SNAKE_N-1,d0
        move.w  d0,snake_at
        move.l  SQUARE+AUD_PITCH,d1             ; three lines to a semitone, 12.4
        asr.l   #8,d1
        sub.l   #$3400,d1                       ; from the E below the song's
        muls.w  #58,d1
        asr.l   #8,d1
        neg.w   d1
        add.w   #146<<4,d1
        sub.w   snake_y,d1                      ; (it slides as the voice does: most of the way in a tenth of a second)
        asr.w   #3,d1
        add.w   d1,snake_y
        lea     sine_table,a2
        move.w  frames+2,d1                     ; and swings a little
        lsl.w   #2,d1
        and.w   #255,d1
        move.w  (a2,d1.w*2),d1
        asr.w   #2,d1
        add.w   snake_y,d1
        lea     snake_high,a0
        move.w  d1,(a0,d0.w*2)
        lea     sprite_table+(S_DOTS*VID_SPRITE_SIZE),a2
        moveq   #0,d7
.dot:   move.w  #DOTS-1,d6                      ; the tail first, so that the head is in front
        sub.w   d7,d6
        move.w  d6,d1
        mulu.w  #3,d1                           ; three frames, and five pixels, between them
        move.w  snake_at,d2
        sub.w   d1,d2
        and.w   #SNAKE_N-1,d2
        move.w  (a0,d2.w*2),d2
        ext.l   d2
        lsl.l   #8,d2
        lsl.l   #4,d2
        sub.l   #(BALL/2)<<16,d2
        move.l  d2,SPR_Y(a2)
        move.w  d6,d1
        mulu.w  #5,d1
        neg.w   d1
        add.w   #268,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a2)
        moveq   #2,d3                           ; a yellow head
        move.l  #$14000,d4
        tst.w   d6
        beq.s   .head
        move.w  d6,d3                           ; and a tail of cyan, blue and purple, thinner and thinner
        lsr.w   #4,d3
        addq.w  #4,d3
        cmp.w   #6,d3
        bls.s   .tail
        moveq   #6,d3
.tail:  move.w  #DOTS+20,d4
        sub.w   d6,d4
        mulu.w  #700,d4
.head:  mulu.w  #BALL*BALL,d3
        add.l   #balls,d3
        move.l  d3,SPR_IMAGE(a2)
        move.l  d4,SPR_SCALEX(a2)
        move.l  d4,SPR_SCALEY(a2)
        move.l  #(BALL<<16)|BALL,SPR_W(a2)
        clr.w   SPR_ANGLE(a2)
        move.w  d6,d1
        lsl.w   #1,d1
        move.w  d1,SPR_ALPHA(a2)
        move.w  #SPR_ON|(2<<SPR_PRIO),SPR_CTRL(a2)
        lea     VID_SPRITE_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #DOTS,d7
        blo     .dot
        rts

; Stars over the sea, at four speeds
stars:  lea     star_table,a0
        lea     sprite_table+(S_STARS*VID_SPRITE_SIZE),a1
        moveq   #STARS-1,d7
.star:  move.w  6(a0),d1
        moveq   #0,d0
        move.w  d1,d0
        mulu.w  #$3800,d0
        sub.l   d0,(a0)
        bpl.s   .in
        add.l   #$1FF0000,(a0)
.in:    clr.w   SPR_CTRL(a1)
        cmp.w   #60,sea
        blo.s   .none
        move.l  (a0),SPR_X(a1)
        moveq   #0,d0
        move.w  4(a0),d0
        swap    d0
        move.l  d0,SPR_Y(a1)
        move.l  #star,SPR_IMAGE(a1)
        move.l  #(2<<16)|1,SPR_W(a1)
        clr.l   SPR_SCALEX(a1)
        clr.l   SPR_SCALEY(a1)
        clr.w   SPR_ANGLE(a1)
        move.w  #5,d0                           ; the slower, the fainter
        sub.w   d1,d0
        mulu.w  #46,d0
        move.w  d0,SPR_ALPHA(a1)
        move.w  #PRIO_LOW,SPR_CTRL(a1)
.none:  addq.l  #8,a0
        lea     VID_SPRITE_SIZE(a1),a1
        dbf     d7,.star
        rts

random: move.l  seed,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,seed
        swap    d0
        rts

        data
        even
secret_items:
        dc.l    si_name0,si_words0
        dc.w    8,0
        dc.l    si_name1,si_words1
        dc.w    5,2
        dc.l    si_name2,si_words2
        dc.w    6,0
        dc.l    si_name3,si_words3
        dc.w    7,0
        dc.l    si_name4,si_words4
        dc.w    3,1
        dc.l    si_name5,si_words5
        dc.w    3,1
        dc.l    si_name6,si_words6
        dc.w    2,0
si_name0:       dc.b    "GO TO",0
si_words0:
        dc.b    "THE BEGINNING",0,"THE TEXT",0,"THE SHAPES",0,"ALONE",0,"ALL OF IT",0,"THE PILLAR",0,"THE SMILE",0,"THE END",0
si_name1:       dc.b    "IT BENDS",0
si_words1:
        dc.b    "NOT AT ALL",0,"A LITTLE",0,"AS IT IS",0,"MUCH",0,"TOO MUCH",0
si_name2:       dc.b    "RASTER BARS",0
si_words2:
        dc.b    "AS THE SONG",0,"NONE",0,"TWO",0,"FOUR",0,"SIX",0,"EIGHT",0
si_name3:       dc.b    "THE BALLS MAKE",0
si_words3:
        dc.b    "AS THE SONG",0,"A CUBE",0,"A GLOBE",0,"TWO SPIRALS",0,"A RING",0,"A SMILE",0,"A WAVE",0
si_name4:       dc.b    "GRAVITY",0
si_words4:
        dc.b    "THE MOON'S",0,"OURS",0,"JUPITER'S",0
si_name5:       dc.b    "THE SCROLLER",0
si_words5:
        dc.b    "SLOW",0,"AS IT IS",0,"FAST",0
si_name6:       dc.b    "ITS LETTERS",0
si_words6:
        dc.b    "RAINBOW",0,"ACID",0
        even
secret_name:    dc.b    "THE DISK'S HIDDEN SCREEN",0
secret_file:    dc.b    "acidbox.cfg",0
        even
colours:        incbin  "palette.bin"
ground: incbin  "ground.bin"
bar_colours:    incbin  "bars.bin"
rainbow:        incbin  "rainbow.bin"
steel:  incbin  "steel.bin"
sine_table:     incbin  "sine.bin"
shapes: incbin  "shapes.bin"
seed:   dc.l    $2468ACE1
position:       dc.w    -1
letter_at:      dc.w    -1
snake_at:       dc.w    -1
        even
text_next:      dc.l    message3
list_done:      dc.l    list1
list_next:      dc.l    list2
star:   dc.b    2,2
; Its parts are the song's: each letter is 32 pixels, three a frame, and the spaces before a part bring it on time
message3:
        dc.b    "          HELLO!    THIS IS   ACID BOX   ON THE NOVA 68 ...   A 68040 AT 100 MHZ AND A SOUND CHIP TH"
        dc.b    "AT HAS LEARNED TO SQUEAL.     THE TUNE IS CALLED  SILVER BOX,  FOR TWO 303S.     THE SIXTEEN BALLS A"
        dc.b    "RE THE STEPS OF THE BASS LINE:   ORANGE A NOTE,   RED AN ACCENT,   GREEN A SLIDE ..."
message10:
        dc.b    "                  NOW SHE SINGS ALONE ...     THE BALLS DRAW HER VOICE,  SLIDES AND ALL."
message12:
        dc.b    "               DO YOU HEAR IT COMING?    HOLD ON ..."
message13:
        dc.b    "      HERE WE GO!!!     THE CUT-OFF KNOB IS WHAT BENDS THESE LETTERS.     EEEEOOOWWW!"
message15:
        dc.b    "       AND NOW THE OTHER DRUM MACHINE,  THE ONE WITH THE BIG BOOM.    MIND THE PILLAR!"
message17:
        dc.b    "       SMILE!   GREETINGS TO ALL WHO EVER COUNTED CYCLES OR SLEPT UNDER A TABLE."
message19:
        dc.b    "            THAT WAS ALL.    NOT ONE POLYGON WAS HURT.    TURN THE DISK OVER ...    GOOD NIGHT!"
        dc.b    "                      ",0
        even
song:   incbin  "../music/silver_box.n68s"
        even
font:   incbin  "font.bin"
logo:   incbin  "logo.bin"
twist:  incbin  "twist.bin"
balls:  incbin  "balls.bin"
        even

        bss
        even
frames: ds.l    1
scroll: ds.l    1
heard:  ds.w    2
held:   ds.w    1
row:    ds.w    1
has:    ds.w    1
bars:   ds.w    1
dark:   ds.w    1
flash:  ds.w    1
kick:   ds.w    1
shake:  ds.w    1
open:   ds.w    1
squeal: ds.w    1
sea:    ds.w    1
logo_y: ds.w    1
logo_v: ds.w    1
logo_at:        ds.w    1
text_y: ds.w    1
text_v: ds.w    1
text_at:        ds.w    1
wave1:  ds.w    1
wave2:  ds.w    1
wave3:  ds.w    1
at1:    ds.w    1
at2:    ds.w    1
at3:    ds.w    1
gravity:        ds.w    1
bend1:  ds.w    1
bend2:  ds.w    1
bend3:  ds.w    1
bend4:  ds.w    1
bend5:  ds.w    1
turn:   ds.w    1
turn_speed:     ds.w    1
shape:  ds.w    1
shape_was:      ds.w    1
shape_way:      ds.w    1
shape_size:     ds.w    1
size_now:       ds.w    1
turn_s1:        ds.w    1
turn_c1:        ds.w    1
turn_s2:        ds.w    1
turn_c2:        ds.w    1
snake_y:        ds.w    1
snake_high:     ds.w    SNAKE_N
step_balls:     ds.b    STEPS*B_SIZE
star_table:     ds.b    STARS*8
order:  ds.w    DOTS
seen:   ds.w    DOTS*4
        even
line_colours:   ds.l    SH+40
map:    ds.w    64*32
sprite_table:   ds.b    SPRITES*VID_SPRITE_SIZE
list1:  ds.b    (SH*7*8)+64
list2:  ds.b    (SH*7*8)+64
nothing:        ds.b    STRIDE
