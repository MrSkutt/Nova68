; CHRISTMAS – a red cottage in the snow, for sending greetings to your friends. The greetings are in greetings.txt, a line
; each: change them, or write a file of your own beside it, my-greetings.txt, which is taken instead.
;
; The snow writes them. 5000 flakes fall over the picture, each a pixel of its own that puts back what was under it before
; it moves. For a greeting flakes are called, one for each two pixels of its letters, a letter at a time; each comes in a
; spiral to its place, stays there a while, and is then taken by the wind and is snow again.
;
;   the picture   640 × 360 in 24-bit colour, painted by make_picture.cs. The title is drawn into it as the demo starts
;   the lights    sprites of light, blended by the palette's alpha; the lamps of four strings go by the song's beats
;                 (ROM_MUSICSYNC: the marker S01 on each, S02 on a bar's first)
;   the smoke     twelve puffs that grow, drift and thin out
;   the sleigh    passes the moon now and then, with a trail of gold
;
; Space goes on to the next greeting, Esc ends it. The picture, the letters, the sprites and the song are made by the
; scripts in tools/assets/examples/asm/christmas.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o christmas.n68 christmas.s

        include "nova68.i"
        include "sheet.i"
        include "places.i"

SW              equ     640
SH              equ     360
LINE            equ     SW*3                    ; bytes, three a pixel
FLAKES          equ     5000
TEXT_MAX        equ     16384                   ; the greetings' file, at most
LINES_MAX       equ     1000
WRITTEN_MAX     equ     FLAKES-400              ; flakes a greeting may have

TITLE_TOP       equ     0                       ; where the lines of text are
UNDER_TOP       equ     81
GREETING_TOP    equ     118
GREETING_UP     equ     8                       ; how much higher the first is if it has two lines, …
GREETING_H      equ     36                      ; … and from that to the next
WIDEST          equ     590

; a flake
F_X             equ     0                       ; L  16.16
F_Y             equ     4                       ; L
F_FALL          equ     8                       ; L  how fast it falls, 16.16 a frame
F_AT            equ     12                      ; L  where it is drawn, 0 nowhere
F_UNDER         equ     16                      ; 3 bytes: what was there
F_TO_X          equ     20                      ; W  its place in a letter …
F_TO_Y          equ     22                      ; W
F_STATE         equ     24                      ; W  0 falls, > 0 called: comes in so many frames, or one of these:
F_SHADE         equ     26                      ; W  how bright · 4, 0 the farthest off
F_BLOWN         equ     28                      ; L  how fast the wind takes it to the right
F_HOME          equ     32                      ; L  its place in the picture, two pixels, …
F_PAIR          equ     36                      ; 6 bytes: … and what they are when it is there
F_SIZE          equ     44
COMES           equ     -1
THERE           equ     -2
LEAVES          equ     -200                    ; and less: leaves when it is LEAVES again
LETTER_EVERY    equ     2                       ; frames from one letter to the next

; the sprites
S_WARM          equ     0                       ; the windows and lanterns
N_WARM          equ     6
S_LAMPS         equ     S_WARM+N_WARM
S_STAR          equ     S_LAMPS+BULBS
S_SMOKE         equ     S_STAR+2
N_SMOKE         equ     12
S_SLEIGH        equ     S_SMOKE+N_SMOKE
S_TRAIL         equ     S_SLEIGH+2
N_TRAIL         equ     30
S_NEAR          equ     S_TRAIL+N_TRAIL         ; the flakes near us
N_NEAR          equ     44
SPRITES         equ     S_NEAR+N_NEAR
ON              equ     SPR_ON|(1<<SPR_PRIO)

        text

start:  move.l  #$4E6F7661,seed
        bsr     make_palette
        lea     mine(pc),a0                     ; the greetings: our own, if there are any
        bsr     load
        bpl.s   .loaded
        lea     theirs(pc),a0
        bsr     load
.loaded:
        bsr     find_lines
        bsr     draw_titles
        lea     picture,a0                      ; the picture as it is without snow
        lea     clean,a1
        move.l  #(SH*LINE)/4,d0
.keep:  move.l  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .keep
        bsr     make_flakes
        bsr     place_lights
        lea     VID,a5
        move.w  #7,VID_MODE(a5)                 ; 640 × 360, 24-bit colour
        move.l  #picture,VID_BITMAP(a5)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY

frame:  rom     ROM_WAITVBL
        bsr     show
        btst    #1,INP+INP_KEYS+5               ; Esc ($29)
        bne.s   quit
        addq.l  #1,frames
        bsr     listen
        bsr     greet
        bsr     snow
        bsr     lights
        bsr     smoke
        bsr     sleigh
        bsr     near_flakes
        bra.s   frame

quit:   rom     ROM_MUSICSTOP
        lea     VID+VID_SPRITE,a0
        move.w  #256-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        moveq   #0,d1
        rom     ROM_EXIT

mine:   dc.b    "my-greetings.txt",0
theirs: dc.b    "greetings.txt",0
        even

show:   lea     sprites,a0
        lea     VID+VID_SPRITE,a1
        move.w  #((SPRITES*VID_SPRITE_SIZE)/4)-1,d0
.sprite:
        move.l  (a0)+,(a1)+
        dbf     d0,.sprite
        lea     palette,a0
        lea     VID+VID_PALETTE,a1
        moveq   #127,d0
.colour:
        move.l  (a0)+,(a1)+
        dbf     d0,.colour
        rts

; → D0 = a number by chance, 32 bits
chance: move.l  seed,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,seed
        swap    d0                              ; (the upper ones are the better)
        rts
; D1 = how many → D0 = one of 0 – D1 − 1
choose: bsr.s   chance
        and.l   #$FFFF,d0
        mulu.w  d1,d0
        clr.w   d0
        swap    d0
        rts

; ── The greetings ───────────────────────────────────────────────────────

; A0 = a file's name → text, D0 its length (N set if there is none)
load:   lea     text,a1
        move.l  #TEXT_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .none
        lea     text,a1
        clr.b   (a1,d0.l)
.none:  rts

; lines: where each line of the text begins that is one, a 0 at each's end; lines_n how many
find_lines:
        lea     text,a0
        lea     lines,a1
        moveq   #0,d1
        cmp.b   #$EF,(a0)                       ; (some editors begin a file with these three)
        bne.s   .line
        addq.l  #3,a0
.line:  tst.b   (a0)
        beq.s   .done
        cmp.b   #' ',(a0)                       ; spaces first are nothing
        bne.s   .begins
        addq.l  #1,a0
        bra.s   .line
.begins:
        move.l  a0,a2                           ; A2: its start
.next:  move.b  (a0)+,d0
        beq.s   .last
        cmp.b   #13,d0
        beq.s   .cut
        cmp.b   #10,d0
        bne.s   .next
.cut:   clr.b   -1(a0)
        bsr.s   .keep
        bra.s   .line
.last:  subq.l  #1,a0
        bsr.s   .keep
.done:  move.w  d1,lines_n
        rts
.keep:  tst.b   (a2)
        beq.s   .no
        cmp.b   #'#',(a2)
        beq.s   .no
        cmp.w   #LINES_MAX,d1
        bhs.s   .no
        move.l  a2,(a1)+
        addq.w  #1,d1
.no:    rts

; A0 = a text → D0 = its next letter's number, 0 at its end; A0 after it (UTF-8)
letter: moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .end
        bpl.s   .got
        movem.l d1-d2,-(sp)
        moveq   #1,d2                           ; how many more bytes, and what is the number's of the first
        moveq   #$1F,d1
        cmp.b   #$E0,d0
        blo.s   .first
        moveq   #2,d2
        moveq   #$0F,d1
        cmp.b   #$F0,d0
        blo.s   .first
        moveq   #3,d2
        moveq   #$07,d1
.first: and.l   d1,d0
.more:  moveq   #0,d1
        move.b  (a0),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .cut
        move.b  (a0)+,d1
        and.w   #$3F,d1
        lsl.l   #6,d0
        or.l    d1,d0
        subq.w  #1,d2
        bne.s   .more
.cut:   movem.l (sp)+,d1-d2
.got:   rts
.end:   subq.l  #1,a0
        rts

; D0 = a letter's number, A2 = the letters → A1 = its place in their table, Z set if it has none
glyph:  lea     2(a2),a1
.look:  tst.w   (a1)
        bmi.s   .none
        cmp.w   (a1),d0
        beq.s   .found
        lea     16(a1),a1
        bra.s   .look
.none:  moveq   #0,d0
        rts
.found: moveq   #1,d0
        rts

; A0 = a text, A2 = the letters, A3 = where it ends (0: at its 0) → D2 = how wide it is
width:  movem.l d0/a0-a1,-(sp)
        moveq   #0,d2
.next:  cmp.l   a3,a0
        beq.s   .done
        bsr     letter
        tst.l   d0
        beq.s   .done
        bsr.s   glyph
        beq.s   .next
        add.w   10(a1),d2
        bra.s   .next
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The first line in gold and the second in white, each with a shadow, drawn into the picture
draw_titles:
        lea     title_letters,a2
        lea     lines,a4
        cmp.w   #1,lines_n
        blo.s   .none
        move.l  (a4)+,a0
        moveq   #TITLE_TOP,d3
        lea     gold(pc),a5
        bsr.s   .line
        cmp.w   #2,lines_n
        blo.s   .none
        lea     small_letters,a2
        move.l  (a4)+,a0
        moveq   #UNDER_TOP,d3
        lea     white(pc),a5
        bsr.s   .line
.none:  rts
.line:  sub.l   a3,a3
        bsr     width
        move.w  #SW,d1
        sub.w   d2,d1
        asr.w   #1,d1                           ; D1: its left, D3: its top
        move.l  a0,-(sp)
        movem.w d1/d3,-(sp)
        addq.w  #2,d1
        addq.w  #3,d3
        move.l  a5,-(sp)
        lea     shadow(pc),a5
        bsr.s   .draw
        move.l  (sp)+,a5
        movem.w (sp)+,d1/d3
        move.l  (sp)+,a0
.draw:  bsr     letter
        tst.l   d0
        beq.s   .none
        bsr     glyph
        beq.s   .draw
        movem.l d1/d3/a0,-(sp)
        move.w  2(a1),d4                        ; its width and height
        beq.s   .space
        add.w   6(a1),d1
        add.w   8(a1),d3
        move.w  4(a1),d5
        move.l  12(a1),d0
        lea     (a2,d0.l),a0                    ; A0: its pixels
        moveq   #0,d6                           ; D6: the line of it
.row:   move.w  d1,d2
        move.w  d4,d7
        subq.w  #1,d7
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .clear
        cmp.w   #SW,d2
        bhs.s   .clear
        cmp.w   #SH,d3
        bhs.s   .clear
        bsr.s   .blend
.clear: addq.w  #1,d2
        dbf     d7,.pixel
        addq.w  #1,d3
        addq.w  #1,d6
        cmp.w   d5,d6
        blo.s   .row
.space: movem.l (sp)+,d1/d3/a0
        add.w   10(a1),d1
        bra.s   .draw
; the pixel at D2, D3: D0 / 255 of the way to the colour A5 has for that line
.blend: movem.l d1-d6/a0-a1,-(sp)
        mulu.w  (a5),d0                         ; how much of it at most
        lsr.l   #8,d0
        move.w  d3,d4
        sub.w   2(a5),d4                        ; between its two colours, by the line
        bpl.s   .under
        moveq   #0,d4
.under: mulu.w  4(a5),d4
        lsr.l   #4,d4
        cmp.w   #256,d4
        bls.s   .way
        move.w  #256,d4
.way:   mulu.w  #LINE,d3
        lea     picture,a1
        add.l   d3,a1
        add.w   d2,a1
        add.w   d2,a1
        add.w   d2,a1
        lea     6(a5),a0
        moveq   #2,d5
.part:  moveq   #0,d1
        move.b  (a0)+,d1                        ; the upper colour's …
        moveq   #0,d2
        move.b  2(a0),d2                        ; … and the lower's
        sub.w   d1,d2
        muls.w  d4,d2
        asr.l   #8,d2
        add.w   d2,d1
        moveq   #0,d2
        move.b  (a1),d2
        sub.w   d2,d1
        muls.w  d0,d1
        asr.l   #8,d1
        add.w   d1,d2
        move.b  d2,(a1)+
        dbf     d5,.part
        movem.l (sp)+,d1-d6/a0-a1
        rts
; how much (256: all), from which line, how fast to the second colour (4096 / lines), and the two
gold:   dc.w    256,12,60
        dc.b    255,252,226,240,164,58
white:  dc.w    256,84,90
        dc.b    255,255,255,196,212,250
shadow: dc.w    170,0,0
        dc.b    4,6,24,4,6,24
        even

; Which greeting, and when: one is written, a letter at a time, stays, and leaves, and then the next
greet:  movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d0                           ; Space ($2C): on, once each time
        btst    #4,INP+INP_KEYS+5
        beq.s   .up
        moveq   #1,d0
.up:    move.w  held,d1
        move.w  d0,held
        beq.s   .waits
        tst.w   d1
        bne.s   .waits
        cmp.w   #STAYS,greet_state
        bne.s   .waits
        move.w  #1,greet_time
.waits: subq.w  #1,greet_time
        bgt     .done
        move.w  greet_state,d0
        beq.s   .choose
        cmp.w   #WRITES,d0
        beq     .letter
        cmp.w   #STAYS,d0
        beq     .leave
        clr.w   greet_state                     ; (they have left)
        clr.w   called
        bra     .done

.choose:
        move.w  lines_n,d0                      ; the next one
        subq.w  #2,d0
        ble     .done
        move.w  greeting,d1
        cmp.w   d0,d1
        blo.s   .this
        moveq   #0,d1
.this:  move.w  d1,d2
        addq.w  #1,d2
        move.w  d2,greeting
        lea     lines+8,a0
        move.l  (a0,d1.w*4),a0                  ; A0: its text
        lea     small_letters,a2
        clr.w   called
        clr.w   frozen
        clr.l   write_cut
        sub.l   a3,a3
        bsr     width
        move.w  #GREETING_TOP,d3
        cmp.w   #WIDEST,d2
        bls.s   .one
        move.l  a0,a1                           ; too wide: two lines, cut at the space nearest its middle
        lsr.w   #1,d2
        move.w  d2,d6                           ; D6: half its width
        sub.l   a4,a4                           ; A4: the best cut so far, D5: how far from the middle
        move.w  #30000,d5
.space: move.b  (a1)+,d0
        beq.s   .cut
        cmp.b   #' ',d0
        bne.s   .space
        lea     -1(a1),a3
        bsr     width
        sub.w   d6,d2
        bpl.s   .far
        neg.w   d2
.far:   cmp.w   d5,d2
        bhs.s   .space
        move.w  d2,d5
        move.l  a3,a4
        bra.s   .space
.cut:   move.l  a4,write_cut
        beq.s   .one
        sub.w   #GREETING_UP,d3
.one:   move.l  a0,write_at
        move.w  d3,write_y
        move.l  write_cut,a3
        bsr     .middle
        move.w  #WRITES,greet_state
        move.w  #LETTER_EVERY,greet_time
        bra     .done

.letter:
        move.w  #LETTER_EVERY,greet_time        ; the next letter
        move.l  write_at,a0
        lea     small_letters,a2
        move.l  write_cut,d0
        beq.s   .read
        cmp.l   d0,a0
        bne.s   .read
        clr.l   write_cut                       ; at the cut: the second line
        addq.l  #1,a0
        add.w   #GREETING_H,write_y
        sub.l   a3,a3
        bsr     .middle
.read:  bsr     letter
        move.l  a0,write_at
        tst.l   d0
        beq.s   .written
        bsr     glyph
        beq.s   .read
        bsr     call_flakes
        bra     .done
.written:
        move.w  #STAYS,greet_state              ; it stays until all are there, and as long as it takes to read
        moveq   #0,d0
        move.w  called,d0
        lsr.w   #5,d0
        add.w   #290,d0
        move.w  d0,greet_time
        bra     .done

.leave: move.w  called,d7                       ; and they leave, from the left to the right
        beq.s   .left
        subq.w  #1,d7
        lea     flakes,a0
.flake: move.w  F_TO_X(a0),d0
        lsr.w   #3,d0
        neg.w   d0
        add.w   #LEAVES-1,d0
        cmp.w   #THERE,F_STATE(a0)
        beq.s   .goes
        moveq   #0,d0                           ; (not come yet: snow at once)
.goes:  move.w  d0,F_STATE(a0)
        lea     F_SIZE(a0),a0
        dbf     d7,.flake
.left:  move.w  #LEFT,greet_state
        move.w  #130,greet_time
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
; the line A0 (to A3): where it starts, for its middle to be the screen's
.middle:
        bsr     width
        move.w  #SW,d1
        sub.w   d2,d1
        asr.w   #1,d1
        move.w  d1,write_x
        rts
WRITES          equ     1                       ; greet_state: 0 none
STAYS           equ     2
LEFT            equ     3

; A flake called for each two pixels of a letter (A1: its place in the letters' table, A2)
call_flakes:
        move.w  write_x,d1
        move.w  10(a1),d0
        add.w   d0,write_x
        move.w  2(a1),d4                        ; its width
        beq     .none
        add.w   6(a1),d1
        move.w  write_y,d3
        add.w   8(a1),d3
        move.w  4(a1),d5
        move.l  12(a1),d0
        lea     (a2,d0.l),a0                    ; A0: its pixels
        move.w  called,d0
        mulu.w  #F_SIZE,d0
        lea     flakes,a4
        add.l   d0,a4                           ; A4: the next flake to call
.row:   move.w  d1,d2
        move.w  d4,d7
.pair:  moveq   #0,d6                           ; D6: how much of the first pixel, D0: of the second
        move.b  (a0)+,d6
        moveq   #0,d0
        subq.w  #1,d7
        beq.s   .both
        move.b  (a0)+,d0
        subq.w  #1,d7
.both:  cmp.b   #56,d6
        bhi.s   .some
        cmp.b   #56,d0
        bls.s   .clear
.some:  cmp.w   #SW-1,d2
        bhs.s   .clear
        cmp.w   #SH,d3
        bhs.s   .clear
        cmp.w   #WRITTEN_MAX,called
        bhs.s   .clear
        addq.w  #1,called
        move.w  d2,F_TO_X(a4)
        move.w  d3,F_TO_Y(a4)
        lea     line_at,a1
        move.l  (a1,d3.w*4),a1
        add.w   d2,a1
        add.w   d2,a1
        add.w   d2,a1
        move.l  a1,F_HOME(a4)
        sub.l   #picture,a1
        add.l   #clean,a1
        lea     F_PAIR(a4),a3
        exg     d0,d6
        bsr.s   .white
        move.w  d6,d0
        bsr.s   .white
        bsr     chance
        and.w   #15,d0
        addq.w  #1,d0
        move.w  d0,F_STATE(a4)
        lea     F_SIZE(a4),a4
.clear: addq.w  #2,d2
        tst.w   d7
        bne     .pair
        addq.w  #1,d3
        subq.w  #1,d5
        bne     .row
.none:  rts
; the pixel at (A1)+ as white as D0 says, a quarter at a time, to (A3)+
.white: cmp.b   #208,d0
        bhi.s   .all
        cmp.b   #140,d0
        bhi.s   .three
        cmp.b   #56,d0
        bhi.s   .half
        move.b  (a1)+,(a3)+
        move.b  (a1)+,(a3)+
        move.b  (a1)+,(a3)+
        rts
.all:   addq.l  #3,a1
        move.b  #$FF,(a3)+
        move.b  #$FF,(a3)+
        move.b  #$FF,(a3)+
        rts
.three: rept    3
        move.b  (a1)+,d0
        lsr.b   #2,d0
        add.b   #$BF,d0
        move.b  d0,(a3)+
        endr
        rts
.half:  rept    3
        move.b  (a1)+,d0
        lsr.b   #1,d0
        add.b   #$7F,d0
        move.b  d0,(a3)+
        endr
        rts

; ── The snow ────────────────────────────────────────────────────────────

make_flakes:
        lea     line_at,a0                      ; each line's address
        move.l  #picture,d0
        move.w  #SH-1,d7
.line:  move.l  d0,(a0)+
        add.l   #LINE,d0
        dbf     d7,.line
        lea     flakes,a0
        move.w  #FLAKES-1,d7
.flake: move.l  #SW,d1
        bsr     choose
        swap    d0
        move.l  d0,F_X(a0)
        move.l  #SH,d1
        bsr     choose
        swap    d0
        move.l  d0,F_Y(a0)
        bsr     new_flake
        clr.l   F_AT(a0)
        clr.w   F_STATE(a0)
        lea     F_SIZE(a0),a0
        dbf     d7,.flake
        rts

; The flake A0: how far off it is by chance, and so how bright and how fast
new_flake:
        moveq   #8,d1                           ; most are far off
        bsr     choose
        lea     how_near(pc),a1
        move.b  (a1,d0.w),d1
        ext.w   d1
        lsl.w   #2,d1
        move.w  d1,F_SHADE(a0)
        bsr     chance
        and.l   #$3FFF,d0
        lea     how_fast(pc),a1
        add.l   (a1,d1.w),d0
        move.l  d0,F_FALL(a0)
        clr.l   F_BLOWN(a0)
        rts
how_near:       dc.b    0,0,0,0,1,1,1,2
how_fast:       dc.l    $5000,$8800,$D000,$D000

; All of them: first what was under them is put back, the last drawn first, and then each moves and is drawn. Those in a
; letter put theirs in the picture and are left alone when all have come, until they leave: then what is under them is
; taken from the picture without snow. (The called ones are the first of all, so the others are drawn over the letters)
snow:   movem.l d0-d7/a0-a6,-(sp)
        lea     flakes+(FLAKES*F_SIZE),a0
        move.w  #FLAKES-1,d7
.back:  lea     -F_SIZE(a0),a0
        move.l  F_AT(a0),d0
        beq.s   .nowhere
        move.l  d0,a1
        move.w  F_UNDER(a0),(a1)+
        move.b  F_UNDER+2(a0),(a1)
.nowhere:
        dbf     d7,.back
        cmp.w   #LEFT,greet_state
        bne.s   .nobody
        move.w  called,d7
        beq.s   .nobody
        subq.w  #1,d7
        lea     flakes,a0
.leaves:
        cmp.w   #LEAVES,F_STATE(a0)
        bge.s   .stays_on
        addq.w  #1,F_STATE(a0)
        cmp.w   #LEAVES,F_STATE(a0)
        bne.s   .stays_on
        move.l  F_HOME(a0),a1                   ; now: the wind takes it
        lea     clean,a2
        sub.l   #picture,a2
        add.l   a1,a2
        move.w  (a2)+,(a1)+
        move.l  (a2),(a1)
        clr.w   F_STATE(a0)
        bsr     new_flake
        bsr     chance
        and.l   #$1FFFF,d0
        add.l   #$A000,d0
        move.l  d0,F_BLOWN(a0)
.stays_on:
        lea     F_SIZE(a0),a0
        dbf     d7,.leaves
.nobody:

        fmove.l frames,fp0                      ; the wind: to and fro, slowly; the near ones more
        fmove.x fp0,fp1
        fmul.s  #0.0071,fp0
        fsin.x  fp0
        fmul.s  #0.0173,fp1
        fsin.x  fp1,fp1
        fmul.s  #0.4,fp1
        fadd.x  fp1,fp0
        fadd.s  #0.35,fp0
        fmul.s  #9000.0,fp0
        fmove.l fp0,d0
        lea     wind,a2
        move.l  d0,(a2)
        move.l  d0,d1
        add.l   d0,d1
        move.l  d1,4(a2)
        add.l   d0,d1
        add.l   d0,d1
        move.l  d1,8(a2)
        move.l  d1,12(a2)

        lea     flakes,a0
        move.w  #FLAKES,d7
        clr.w   on_way
        tst.w   frozen                          ; all there: only the others move
        beq.s   .some
        cmp.w   #STAYS,greet_state
        bne.s   .some
        move.w  called,d0
        sub.w   d0,d7
        mulu.w  #F_SIZE,d0
        add.l   d0,a0
.some:  subq.w  #1,d7
        lea     line_at,a3
        lea     shades(pc),a4
        move.l  #SW<<16,d5
        move.l  #SH<<16,d6
.flake: movem.l (a0),d0-d2                      ; D0, D1: where it is, D2: how fast it falls
        move.w  F_SHADE(a0),d4
        move.w  F_STATE(a0),d3
        bne     .called
.falls: add.l   d2,d1
        add.l   (a2,d4.w),d0
        move.l  F_BLOWN(a0),d2
        beq.s   .calm
        add.l   d2,d0                           ; (still blown by the wind that took it from its letter)
        asr.l   #6,d2
        sub.l   d2,F_BLOWN(a0)
.calm:  cmp.l   d6,d1
        blt.s   .notdown
        sub.l   d6,d1
.notdown:
        cmp.l   d5,d0
        blt.s   .notright
        sub.l   d5,d0
.notright:
        tst.l   d0
        bpl.s   .notleft
        add.l   d5,d0
.notleft:
        tst.l   d1
        bmi     .unseen
.draw:  movem.l d0-d1,(a0)
        swap    d0
        swap    d1
        move.l  (a3,d1.w*4),a1
        add.w   d0,a1
        add.w   d0,a1
        add.w   d0,a1
        move.l  a1,F_AT(a0)
        move.w  (a1),d2                         ; what is there, kept
        move.w  d2,F_UNDER(a0)
        move.b  2(a1),F_UNDER+2(a0)
        move.l  (a4,d4.w),d3
        cmp.b   d2,d3                           ; (no darker than that: over the snow it is not seen)
        bls.s   .next
        move.w  d3,(a1)+
        swap    d3
        move.b  d3,(a1)
.next:  lea     F_SIZE(a0),a0
        dbf     d7,.flake
        cmp.w   #STAYS,greet_state
        bne.s   .notall
        tst.w   on_way
        bne.s   .notall
        move.w  #1,frozen
.notall:
        movem.l (sp)+,d0-d7/a0-a6
        rts
.unseen:
        movem.l d0-d1,(a0)
        clr.l   F_AT(a0)
        bra.s   .next

.called:
        bmi.s   .comes
        addq.w  #1,on_way
        subq.w  #1,d3                           ; called, but not on its way yet
        bne.s   .soon
        moveq   #COMES,d3
.soon:  move.w  d3,F_STATE(a0)
        bra     .falls
.comes: cmp.w   #COMES,d3
        bne.s   .there
        addq.w  #1,on_way
        move.w  F_TO_X(a0),d2                   ; it comes: a sixteenth of the way a frame, and half as much to the side
        swap    d2
        clr.w   d2
        sub.l   d0,d2
        move.w  F_TO_Y(a0),d3
        swap    d3
        clr.w   d3
        sub.l   d1,d3
        asr.l   #4,d2
        asr.l   #4,d3
        add.l   d2,d0
        add.l   d3,d1
        cmp.l   #-$C00,d2                       ; (near enough: there)
        blt.s   .turns
        cmp.l   #$C00,d2
        bgt.s   .turns
        cmp.l   #-$C00,d3
        blt.s   .turns
        cmp.l   #$C00,d3
        ble.s   .arrives
.turns: asr.l   #1,d2
        asr.l   #1,d3
        sub.l   d3,d0
        add.l   d2,d1
        moveq   #2*4,d4
        cmp.l   d5,d0                           ; (over the edge of the picture: not drawn)
        bhs.s   .unseen
        cmp.l   d6,d1
        bhs     .unseen
        bra     .draw
.arrives:
        move.w  #THERE,F_STATE(a0)
        move.w  F_TO_X(a0),d0
        swap    d0
        move.w  F_TO_Y(a0),d1
        swap    d1
        movem.l d0-d1,(a0)
        clr.l   F_AT(a0)
.there: cmp.w   #LEFT,greet_state               ; its two pixels, until all have come
        beq     .next
        move.l  F_HOME(a0),a1
        move.w  F_PAIR(a0),(a1)+
        move.l  F_PAIR+2(a0),(a1)
        bra     .next
; each shade: blue in the upper word, red and green in the lower
shades: dc.l    $00A06474,$00D298AA,$00FFD8E4,$00FFFFFF

; ── What is made of sprites ─────────────────────────────────────────────

; Eight kinds of light, 15 shades each: the more, the less see-through
make_palette:
        lea     palette,a0
        lea     kinds(pc),a1
        moveq   #7,d7
.kind:  move.l  (a1)+,d2
        moveq   #0,d1
.shade: move.l  d1,d0
        mulu.w  #17,d0
        ror.l   #8,d0
        or.l    d2,d0
        cmp.w   #13,d1                          ; (the lamps' middles are nearly white)
        blo.s   .set
        cmp.w   #3,d7
        blo.s   .set
        cmp.w   #7,d7
        beq.s   .set
        or.l    #$00C0C0C0,d0
.set:   move.l  d0,(a0)+
        addq.w  #1,d1
        cmp.w   #16,d1
        blo.s   .shade
        dbf     d7,.kind
        lea     palette,a0
        lea     palette_full,a1
        moveq   #127,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        rts
kinds:  dc.l    $F0F4FF,$FF4030,$FFB428,$38D868,$4090FF,$FFAA48,$060818,$FFE8A0

; Those that stand still: the windows' and the lanterns' light, the lamps, the tree's star
place_lights:
        lea     sprites,a0
        lea     warm(pc),a1
        moveq   #N_WARM-1,d7
.warm:  move.w  (a1)+,d0
        move.w  (a1)+,d1
        moveq   #0,d2
        move.w  (a1)+,d2                        ; its size, 256: 64 pixels
        move.w  d2,d3
        lsr.w   #3,d3
        sub.w   d3,d0
        sub.w   d3,d1
        move.w  d0,SPR_X(a0)
        move.w  d1,SPR_Y(a0)
        move.l  #sheet+IMG_WARM,SPR_IMAGE(a0)
        move.l  #(64<<16)|64,SPR_W(a0)
        lsl.l   #8,d2
        move.l  d2,SPR_SCALEX(a0)
        move.l  d2,SPR_SCALEY(a0)
        move.w  #ON,SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.warm
        lea     bulbs,a1
        move.w  #BULBS-1,d7
.bulb:  move.w  (a1)+,d0
        sub.w   #12,d0
        move.w  d0,SPR_X(a0)
        move.w  (a1)+,d0
        sub.w   #12,d0
        move.w  d0,SPR_Y(a0)
        move.l  #$18000,SPR_SCALEX(a0)
        move.l  #$18000,SPR_SCALEY(a0)
        addq.l  #2,a1
        moveq   #0,d0
        move.w  (a1)+,d0
        lsl.l   #8,d0
        add.l   #sheet+IMG_LAMP1,d0
        move.l  d0,SPR_IMAGE(a0)
        move.l  #(16<<16)|16,SPR_W(a0)
        move.w  #ON,SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.bulb
        lea     sprites+(S_NEAR*VID_SPRITE_SIZE),a0 ; and the flakes near us, anywhere
        lea     near,a1
        moveq   #N_NEAR-1,d7
.near:  move.l  #SW,d1
        bsr     choose
        swap    d0
        move.l  d0,(a1)+
        move.l  #SH,d1
        bsr     choose
        swap    d0
        move.l  d0,(a1)+
        bsr     chance
        and.l   #$FFFF,d0
        move.l  d0,d1                           ; how near: how large, how fast and how see-through
        add.l   #$6000,d0
        move.l  d0,SPR_SCALEX(a0)
        move.l  d0,SPR_SCALEY(a0)
        lsr.l   #1,d0
        add.l   d1,d0
        add.l   #$C000,d0
        move.l  d0,(a1)+
        lsr.l   #8,d1
        lsr.l   #2,d1
        add.w   #96,d1
        move.w  d1,SPR_ALPHA(a0)
        move.l  #sheet+IMG_FLAKE,SPR_IMAGE(a0)
        move.l  #(16<<16)|16,SPR_W(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.near
        rts
warm:   dc.w    431,243+LAND_DOWN,230, 534,238+LAND_DOWN,230, 361,243+LAND_DOWN,210, 500,240+LAND_DOWN,130, 457,305+LAND_DOWN,170, STAR_X,STAR_Y,200

; What the song has just done: on each beat the next string of lamps is lit, on a bar's first two
listen: moveq   #0,d1
        rom     ROM_MUSICSYNC
        move.l  d0,d1
        swap    d1
        cmp.w   beats,d1
        beq.s   .same
        move.w  d1,beats
        and.w   #3,d1
        lea     strings,a0
        move.w  #256,(a0,d1.w*2)
        cmp.b   #2,d0
        bne.s   .same
        eor.w   #2,d1
        move.w  #256,(a0,d1.w*2)
        move.w  #256,star
.same:  rts

lights: movem.l d0-d7/a0-a2,-(sp)
        lea     strings,a0                      ; the four strings: they fade until it is their turn
        lea     palette_full+(16*4),a1
        lea     palette+(16*4),a2
        moveq   #3,d7
.string:
        moveq   #0,d0
        move.w  (a0),d0
        cmp.w   #96,d0
        bls.s   .low
        move.w  d0,d1
        lsr.w   #5,d1
        sub.w   d1,d0
        move.w  d0,(a0)
.low:   addq.l  #2,a0
        moveq   #15,d6
.shade: move.l  (a1)+,d1
        move.l  d1,d2
        rol.l   #8,d2
        and.l   #$FF,d2
        mulu.w  d0,d2
        lsr.l   #8,d2
        ror.l   #8,d2
        and.l   #$FFFFFF,d1
        or.l    d2,d1
        move.l  d1,(a2)+
        dbf     d6,.shade
        dbf     d7,.string
        lea     sprites,a0                      ; the windows and lanterns: candles are never still
        lea     flicker,a1
        moveq   #N_WARM-1,d7
.flame: bsr     chance
        and.w   #63,d0
        add.w   #120,d0
        move.w  (a1),d1
        sub.w   d1,d0
        asr.w   #3,d0
        add.w   d0,d1
        move.w  d1,(a1)+
        move.w  d1,SPR_ALPHA(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.flame
        move.w  star,d0                         ; the tree's star: it shines on a bar's first beat
        move.w  d0,d1
        lsr.w   #5,d1
        sub.w   d1,d0
        move.w  d0,star
        lea     sprites+(S_STAR*VID_SPRITE_SIZE),a0
        moveq   #0,d1
        move.w  d0,d1
        lsl.l   #8,d1
        lsr.l   #1,d1
        add.l   #$10000,d1
        move.l  d1,SPR_SCALEX(a0)
        move.l  d1,SPR_SCALEY(a0)
        lsl.l   #3,d1
        move.l  #STAR_X<<16,d2
        sub.l   d1,d2
        move.l  d2,SPR_X(a0)
        move.l  #STAR_Y<<16,d2
        sub.l   d1,d2
        move.l  d2,SPR_Y(a0)
        move.w  #210,d1
        lsr.w   #1,d0
        sub.w   d0,d1
        move.w  d1,SPR_ALPHA(a0)
        move.l  #sheet+IMG_SPARK,SPR_IMAGE(a0)
        move.l  #(16<<16)|16,SPR_W(a0)
        move.w  #ON,SPR_CTRL(a0)
        movem.l (sp)+,d0-d7/a0-a2
        rts

; Twelve puffs, one after another: each rises, grows, drifts with the wind and thins out
smoke:  movem.l d0-d7/a0,-(sp)
        lea     sprites+(S_SMOKE*VID_SPRITE_SIZE),a0
        moveq   #0,d7
.puff:  move.l  d7,d0
        mulu.w  #36,d0
        add.l   frames,d0
        divu.w  #N_SMOKE*36,d0
        clr.w   d0
        swap    d0                              ; D0: how old it is, 0 – 431 frames
        move.l  d0,d1                           ; its size: a tenth, to one and a half
        mulu.w  #210,d1
        add.l   #$1C00,d1
        move.l  d1,SPR_SCALEX(a0)
        move.l  d1,SPR_SCALEY(a0)
        lsl.l   #5,d1                           ; (half of it in pixels)
        move.l  d0,d2                           ; to the right, the faster the higher up
        mulu.w  d2,d2
        mulu.l  #38,d2
        add.l   #CHIMNEY_X<<16,d2
        move.l  d0,d3
        add.w   d7,d3
        mulu.w  #5,d3
        and.w   #$FF,d3
        lea     sine,a1
        move.b  (a1,d3.w),d3
        ext.w   d3
        muls.w  d0,d3
        lsl.l   #3,d3
        add.l   d3,d2
        sub.l   d1,d2
        move.l  d2,SPR_X(a0)
        move.l  d0,d2
        mulu.l  #17500,d2
        neg.l   d2
        add.l   #CHIMNEY_Y<<16,d2
        sub.l   d1,d2
        move.l  d2,SPR_Y(a0)
        move.w  d0,d1                           ; how thin
        lsr.w   #2,d1
        add.w   d0,d1
        lsr.w   #2,d1
        add.w   #148,d1
        cmp.w   #255,d1
        bls.s   .thin
        move.w  #255,d1
.thin:  cmp.w   #16,d0                          ; (it comes softly too)
        bhs.s   .out
        move.w  #16,d2
        sub.w   d0,d2
        lsl.w   #3,d2
        add.w   d2,d1
.out:   move.w  d1,SPR_ALPHA(a0)
        move.l  #sheet+IMG_PUFF,SPR_IMAGE(a0)
        move.l  #(64<<16)|64,SPR_W(a0)
        move.w  #ON,SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #N_SMOKE,d7
        blo     .puff
        movem.l (sp)+,d0-d7/a0
        rts

; The sleigh, past the moon and away over the title, a while after the last time; behind it a trail of gold
SLEIGH_WAIT     equ     2300
SLEIGH_FIRST    equ     700
SLEIGH_SCALE    equ     $A000
SLEIGH_HALF     equ     40                      ; (64 · that)
sleigh: movem.l d0-d7/a0-a2,-(sp)
        addq.w  #1,sleigh_t
        move.w  sleigh_t,d7
        sub.w   #SLEIGH_WAIT,d7
        lea     sprites+(S_SLEIGH*VID_SPRITE_SIZE),a0
        clr.w   SPR_CTRL(a0)
        clr.w   SPR_CTRL+VID_SPRITE_SIZE(a0)
        tst.w   d7
        bmi     .trail
        cmp.w   #560,d7
        blo.s   .flies
        clr.w   sleigh_t
        bra     .trail
.flies: move.l  d7,d0                           ; 1.4 pixels a frame, from the left to over the right edge
        and.l   #$FFFF,d0
        mulu.l  #91750,d0
        sub.l   #90<<16,d0
        move.l  d0,d1
        asr.l   #8,d1
        muls.l  #-41,d1
        add.l   #57<<16,d1
        move.w  d7,d2                           ; up and down a little
        lsl.w   #2,d2
        and.w   #$FF,d2
        lea     sine,a1
        move.b  (a1,d2.w),d2
        ext.w   d2
        ext.l   d2
        asl.l   #8,d2
        asl.l   #2,d2
        add.l   d2,d1
        moveq   #1,d6
        move.l  #sheet+IMG_SLEIGH1,d5
        move.l  d0,d4
.half:  move.l  d4,SPR_X(a0)
        move.l  d1,SPR_Y(a0)
        move.l  d5,SPR_IMAGE(a0)
        move.l  #(64<<16)|40,SPR_W(a0)
        move.l  #SLEIGH_SCALE,SPR_SCALEX(a0)
        move.l  #SLEIGH_SCALE,SPR_SCALEY(a0)
        move.w  #ON,SPR_CTRL(a0)
        add.l   #SLEIGH_HALF<<16,d4
        add.l   #64*40,d5
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d6,.half
        and.w   #3,d7                           ; each fourth frame one more spark behind it
        bne.s   .trail
        move.w  spark,d2
        addq.w  #1,d2
        cmp.w   #N_TRAIL,d2
        blo.s   .room
        moveq   #0,d2
.room:  move.w  d2,spark
        lea     trail,a1
        mulu.w  #12,d2
        add.l   d2,a1
        move.l  d0,(a1)+
        bsr     chance
        and.l   #$7FFFF,d0
        add.l   #10<<16,d1
        add.l   d0,d1
        move.l  d1,(a1)+
        move.w  #120,(a1)
.trail: lea     sprites+(S_TRAIL*VID_SPRITE_SIZE),a0
        lea     trail,a1
        moveq   #N_TRAIL-1,d7
.spark: clr.w   SPR_CTRL(a0)
        move.w  8(a1),d0
        beq.s   .out
        subq.w  #1,d0
        move.w  d0,8(a1)
        add.l   #$4000,4(a1)
        move.l  (a1),SPR_X(a0)
        move.l  4(a1),SPR_Y(a0)
        moveq   #0,d1
        move.w  d0,d1
        lsl.l   #8,d1
        add.l   #$2000,d1
        move.l  d1,SPR_SCALEX(a0)
        move.l  d1,SPR_SCALEY(a0)
        bsr     chance                          ; (it glitters)
        and.w   #127,d0
        move.w  d0,SPR_ALPHA(a0)
        move.l  #sheet+IMG_SPARK,SPR_IMAGE(a0)
        move.l  #(16<<16)|16,SPR_W(a0)
        move.w  #ON,SPR_CTRL(a0)
.out:   lea     VID_SPRITE_SIZE(a0),a0
        lea     12(a1),a1
        dbf     d7,.spark
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The flakes near us, large and soft
near_flakes:
        movem.l d0-d3/d7/a0-a1,-(sp)
        lea     sprites+(S_NEAR*VID_SPRITE_SIZE),a0
        lea     near,a1
        move.l  wind+8,d3
        moveq   #N_NEAR-1,d7
.flake: movem.l (a1),d0-d2
        add.l   d2,d1
        add.l   d3,d0
        cmp.l   #SH<<16,d1
        blt.s   .in
        sub.l   #(SH+32)<<16,d1
.in:    cmp.l   #SW<<16,d0
        blt.s   .left
        sub.l   #(SW+32)<<16,d0
.left:  cmp.l   #-32<<16,d0
        bge.s   .right
        add.l   #(SW+32)<<16,d0
.right: movem.l d0-d1,(a1)
        lea     12(a1),a1
        move.l  d0,SPR_X(a0)
        move.l  d1,SPR_Y(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.flake
        movem.l (sp)+,d0-d3/d7/a0-a1
        rts

        data
        even
song:           incbin  "christmas.n68s"
                even
picture:        incbin  "picture.bin"
                even
title_letters:  incbin  "title.bin"
                even
small_letters:  incbin  "letters.bin"
                even
sheet:          incbin  "sprites.bin"
bulbs:          incbin  "bulbs.bin"
sine:           incbin  "sine.bin"
                even
sleigh_t:       dc.w    SLEIGH_WAIT-SLEIGH_FIRST
greet_time:     dc.w    240                     ; until the first greeting

        bss
        even
frames:         ds.l    1
seed:           ds.l    1
wind:           ds.l    4                       ; to the right, for each shade
lines:          ds.l    LINES_MAX
line_at:        ds.l    SH
lines_n:        ds.w    1
held:           ds.w    1                       ; Space is down
greeting:       ds.w    1                       ; the next one
greet_state:    ds.w    1                       ; 1: one is written or there
called:         ds.w    1                       ; how many flakes it has: the first of them all
frozen:         ds.w    1                       ; 1: all are there
on_way:         ds.w    1                       ; how many are not
write_x:        ds.w    1                       ; where the next letter is written
write_y:        ds.w    1
write_at:       ds.l    1                       ; it, in the text …
write_cut:      ds.l    1                       ; … and where the second line begins, 0 none
beats:          ds.w    1                       ; how many there have been
strings:        ds.w    4                       ; how lit each string of lamps is, 0–256
star:           ds.w    1
flicker:        ds.w    N_WARM
spark:          ds.w    1
trail:          ds.w    N_TRAIL*6               ; x, y, 16.16, how long it has left
near:           ds.l    N_NEAR*3                ; x, y, how fast it falls
palette:        ds.l    128
palette_full:   ds.l    128
sprites:        ds.b    SPRITES*VID_SPRITE_SIZE
flakes:         ds.b    FLAKES*F_SIZE
clean:          ds.b    SH*LINE
text:           ds.b    TEXT_MAX+4
