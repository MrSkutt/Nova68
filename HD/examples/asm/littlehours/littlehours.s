; LITTLE HOURS. A small village that lives by the clock: by the computer's, and by its date. The sun goes up and down over it
; when it does so outside (some 59 degrees north: village.txt), the moon is the moon there is tonight, and who lives there gets
; up, goes to work, meets somebody by the tree and puts out the light. The year goes, too: the snow melts, the leaves come, the
; rye is cut, and one day there is snow again. There is nothing to win. One looks in now and then.
;
; The mouse points at somebody, or at a house. F lets time fly until it is pressed again, the arrow right as long as it is
; held, the arrow left lets it fly back; 1 to 9 are hours of the day, from the morning to the night, and S is the next season.
; Space, or Return: it is now again. Esc leaves.
;
; Left, right, left, right, up, up, down opens the clockmaker's drawer: another day and hour, how fast time goes, the weather.
; How fast it goes and the rest is kept in littlehours.cfg, but not the day: when one looks in the next time it is now.
;
; How it is drawn. The village is not a picture but what one is made of (make_village.cs models it and sees it by rays): each
; pixel's colour, how much of the sky it sees, how much of the sun at sixteen times of the day, and which two lamps or windows
; light it most, and how much. There is one of these for each season.
;
;   the light     what the sun, the sky and each lamp give just now lies ready in `lights`, red, green and blue in one long, ten
;                 bits each: so three look-ups and two additions are all the light on a pixel. What its colour makes of that is
;                 looked up once for each of the three. All of the village is gone through again and again, piece by piece
;   the year      a season has its 1024 colours three times, at its beginning, in its middle and at its end, and those of today
;                 are mixed from two of them: leaves and grass and snow go through the season by that alone. A tree without its
;                 leaves has, where they will be, the colour of what is behind it. Another season (or another hour, far from this
;                 one) comes from the square and out over the village
;   water         the pond is a mirror: its pixels have the colour and the light of what is seen in it, or a line of the sky
;   people        where they are comes from the time alone: village.txt says who they are, and the season's own file where they
;                 go and when, and they walk there along the ways. They are drawn over the village by how far away they are, in
;                 the light where they stand
;   sprites       snow, rain, leaves, smoke, birds, stars, the moon, the small lamps in the tree, the lamps' own shine, the words
;
; Build:  dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs     (.scene, .people: already made)
;         rmac -p -m68040 -i../../../../sdk -o littlehours.n68 littlehours.s

        include "nova68.i"

DAYS_MOST       equ     24                      ; days of their own in the files ([girl on 12-13])
SW              equ     640
SH              equ     360
PIXELS          equ     (SW*SH)

; High up in the memory: the files, and what is made of them
scene           equ     $02200000               ; the season's village: winter.scene …
folk            equ     $02800000               ; … and who lives there, as they are dressed: winter.people …
cells           equ     $02C00000               ; for each pixel ten bytes: CE_…
base            equ     $03000000               ; the village as it is lit now, without people
pic             equ     $03100000               ; … and with them: what is shown
tone_b          equ     $03200000               ; what a colour makes of light: blue, green, red (tones)
tone_g          equ     $03210000
tone_r          equ     $03220000

; A scene: longs, where in it each part is
VI_COLOURS      equ     0                       ; 1024 colours: red, green, blue 0 – 63, 0; the first is the sky. All of them at the
                                                ; season's beginning, in its middle and at its end
VI_PIXELS       equ     4                       ; a word a pixel: which colour; the rest a byte each
VI_SKY          equ     8                       ; how much of the sky, 0 – 31; or 128 and which line of the sky is seen in it: water
VI_SUN          equ     12                      ; (eight) how much of the sun, 0 – 15, two times of the day in each
VI_LAMP1        equ     44                      ; which light, how much of it 0 – 63; and the other one
VI_MUCH1        equ     48
VI_LAMP2        equ     52
VI_MUCH2        equ     56
VI_FAR          equ     60                      ; how far: FAR0 and 5 units each
VI_NAMES        equ     64                      ; which thing, 4 x 4 pixels each
VI_PLACES       equ     68                      ; W how many; then 12 letters, W x, y, z
VI_NEXT         equ     72                      ; from each place to each: which is next, B
VI_LONG         equ     76                      ; … and how far it is, W
VI_LIGHTS       equ     80                      ; W how many; then 12 letters
VI_POSTS        equ     84                      ; the street's lamps: W how many; then W which light, x, y, size
VI_SMOKE        equ     88                      ; the chimneys, the same
VI_BULBS        equ     92                      ; the tree's lamps: W how many; then W x, y, colour
VI_CLOCK        equ     96
VI_CALLED       equ     100                     ; W how many things have names; then 12 letters
FAR0            equ     380
PL_SIZE         equ     18

; … .people
FO_COLOURS      equ     4                       ; 64 colours, as above; the last is what shines
FO_NAMES        equ     260                     ; 12 letters each; then L where each picture is: somebody, size, way, frame
SIZES           equ     5
WAYS            equ     8
FRAMES          equ     7

; A pixel of the village
CE_COLOUR       equ     0                       ; W  which colour, x 12
CE_SUN          equ     2                       ; W  in `lights`: the sun, two times of the day (x 16)
CE_SKY          equ     4                       ; W  … the sky
CE_LAMPS        equ     6                       ; W  … two lamps, or 0
CE_SIZE         equ     10
; `lights`: a long each, red, green and blue, ten bits each and one between (30 – 21, 19 – 10, 9 – 0)
LI_SUN          equ     0                       ; 256
LI_SKY          equ     256                     ; 32
LI_AIR          equ     288                     ; 64: the sky itself, a line each
LI_LAMPS        equ     512                     ; 64 lights of 64: how much; from the 32nd on what shines itself
LI_ALL          equ     (512+4096)

; Somebody
PE_NAME         equ     0                       ; L  what they are called (in the text), 0 nobody
PE_IS           equ     4                       ; L  what is said when there is nothing else
PE_FIRST        equ     8                       ; L  their first line (EN_…), …
PE_LINES        equ     12                      ; W  … and how many
PE_FOLLOWS      equ     14                      ; W  who they follow, + 1, 0 nobody
PE_LINE         equ     16                      ; L  the line they are at
PE_HERE         equ     20                      ; W  to be seen
PE_WAY          equ     22                      ; W  which eighth they look, 0 right, 2 away, 4 left, 6 to us
PE_FRAME        equ     24                      ; W  0 stands, 1 – 4 walks, 5 – 6 does something
PE_X            equ     28                      ; singles: where
PE_Y            equ     32
PE_Z            equ     36
PE_FAR          equ     40                      ; W  … as VI_FAR has it
PE_SX           equ     42                      ; W  … on the screen: their feet
PE_SY           equ     44
PE_SIZE         equ     46                      ; W  which of the sizes
PE_BOX          equ     48                      ; 4 W  what is drawn on: from, to; nothing if the last is 0
PE_TONED        equ     56                      ; W  when their colours were last made for the light there
PE_INSIDE       equ     58                      ; W  1 at home, or somewhere: indoors, and awake
PE_PLACE        equ     60                      ; W  at which place they are, -1 on their way
PE_SUNK         equ     62                      ; W  1 in the water, up to the chest; 2 the dog
PE_PIECE        equ     64                      ; L  their picture
PE_TONES        equ     68                      ; 256 W  their colours in the light where they are
PE_BYTES        equ     (68+512)
PEOPLE          equ     20                      ; (the last two are the engine and the carriage)
TRAIN           equ     4                       ; the engine and three carriages
ENGINE          equ     18
DUCK            equ     17
ACTORS          equ     (ENGINE+TRAIN)
; A line of somebody's day
EN_TIME         equ     0                       ; W  minutes
EN_PLACE        equ     2                       ; W
EN_HOW          equ     4                       ; W
EN_TEXT         equ     6                       ; L
EN_LIGHT        equ     10                      ; W  what they carry: 0 nothing, 1 candles, 2 a star, 3 a lantern
EN_SIZE         equ     12
HOW_IN          equ     0
HOW_SLEEP       equ     1
HOW_STANDS      equ     2
HOW_WORKS       equ     3
HOW_STROLLS     equ     4
HOW_PLAYS       equ     5
HOW_SKATES      equ     6
HOW_GONE        equ     7
HOW_SWIMS       equ     8

; Sprites
SPR_STARS       equ     0
STARS           equ     36
SPR_MOON        equ     (SPR_STARS+STARS)
SPR_SMOKE       equ     (SPR_MOON+2)            ; (and the shine round it)
PUFFS           equ     4                       ; a chimney
CHIMNEYS        equ     12
SPR_STEAM       equ     (SPR_SMOKE+(PUFFS*CHIMNEYS))
STEAMS          equ     8                       ; (the train's)
SPR_BULBS       equ     (SPR_STEAM+STEAMS)
BULBS           equ     30
SPR_SHINE       equ     (SPR_BULBS+BULBS)       ; round the street's lamps
SHINES          equ     13
SPR_CARRY       equ     (SPR_SHINE+SHINES)      ; a light somebody carries: its shine, its flame
CARRIES         equ     6
SPR_SNOW        equ     (SPR_CARRY+CARRIES)
SNOW            equ     84
SPR_WORDS       equ     (SPR_SNOW+SNOW)
WORDS_N         equ     26
SPR_POINTER     equ     (SPR_WORDS+WORDS_N)
SPRITES         equ     (SPR_POINTER+1)

; Colours for them
C_SMOKE         equ     1                       ; 15 of smoke, each covers more
C_WARM          equ     17                      ; 15 of a lamp's light
C_BULB          equ     33                      ; five
C_SNOW2         equ     39                      ; (its edge)
C_SNOW          equ     40
C_STAR          equ     41
C_MOON          equ     42                      ; lit; and the rest of it
C_MOON2         equ     43
C_INK           equ     44
C_WORD          equ     45
C_NAME          equ     46
C_POINT         equ     47
C_PANEL         equ     48                      ; the drawer: its bottom, the line one is at, words less important
C_BAR           equ     49
C_DIM           equ     50
REST_N          equ     15
C_FLY           equ     51                      ; three: leaves that fall, or butterflies
C_BIRD          equ     54
C_SPARK         equ     56                      ; the fireworks: six colours, each a core and two glows round it

; The turn of the year: the rockets and their sparks (they borrow the snow's sprites, from the last one down)
SPARKS          equ     SNOW
FW_X            equ     0                       ; L  16.16
FW_Y            equ     4
FW_VX           equ     8                       ; L  16.16 a frame
FW_VY           equ     12
FW_LIFE         equ     16                      ; W  frames left, 0 = free
FW_KIND         equ     18                      ; W  KIND_SPARK, KIND_ROCKET, KIND_EMBER
FW_COLOUR       equ     20                      ; W  0 – 5
FW_SIZE         equ     24
KIND_SPARK      equ     0
KIND_ROCKET     equ     1
KIND_EMBER      equ     2                       ; (what a rocket leaves behind it)
BOOMS           equ     8                       ; bangs on their way here

WINTER          equ     0                       ; the seasons
SPRING          equ     1
SUMMER          equ     2
AUTUMN          equ     3
COLOURS         equ     1024

        text
start:  lea     VID,a6
        move.w  #2,VID_MODE(a6)                 ; 640 x 360, RGB565
        move.l  #pic,VID_BITMAP(a6)
        clr.w   VID_CTRL(a6)
        clr.l   VID_BACKDROP(a6)
        lea     VID_SPRITE(a6),a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        or.w    #INP_HIDEPOINTER,INP+INP_CTRL
        move.l  #$1D872B41,seed
        lea     name_text,a0
        lea     village,a1
        move.l  #TEXT_MOST-2,d1
        rom     ROM_LOAD
        tst.l   d0
        bpl.s   .read
        moveq   #0,d0
.read:  lea     village,a0
        clr.b   (a0,d0.l)
        bsr     load_options
        move.w  #1,is_now
        move.w  #-1,held                        ; (what is held when it starts is not for us)
        move.w  #-1,digits_held
        move.w  #-1,rung
        move.w  #-1,moon_drawn
        move.w  #-1,season
        bsr     make_tones
        bsr     make_colours
        bsr     what_time
        bsr     take_season                     ; the village as it is at this time of the year
        beq     bye
        bsr     make_cells
        bsr     make_order
        bsr     make_images
        cmp.b   #PACE_REAL,opts+OPT_PACE        ; (from now on, but at another pace)
        beq.s   .real
        clr.w   is_now
.real:  bsr     people
        bsr     heavens
        bsr     all_lights
        moveq   #0,d7                           ; all of it once
.first: move.w  d7,-(sp)
        move.w  d7,d0
        bsr     relight
        move.w  (sp)+,d7
        addq.w  #1,d7
        cmp.w   #SH,d7
        bne.s   .first
        moveq   #0,d0
        moveq   #0,d1
        move.w  #SW,d2
        move.w  #SH,d3
        bsr     put_back
        bsr     hint_shown
        move.w  #1,snaps
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL

loop:   rom     ROM_WAITVBL
        bsr     read_input
        tst.w   quit
        bne     bye
        bsr     what_time
        move.w  season_wanted,d0                ; another season? (when the last one is there, all of it)
        cmp.w   season,d0
        beq.s   .season
        tst.w   two_seasons
        bne.s   .season
        bsr     take_season
.season: tst.w  has_days                        ; another day: read again if it, or the one before, has lines of its own
        beq.s   .days
        move.l  today,d0
        cmp.l   read_today,d0
        beq.s   .days
        move.l  d0,read_today
        tst.w   day_hit
        bne.s   .again
        bsr     today_listed
        tst.w   d0
        beq.s   .days
.again: bsr     read_village
.days:  bsr     mix_some
        tst.w   anew                            ; (at once, when it is another time altogether)
        beq.s   .slowly
        subq.w  #1,anew
        move.w  #1,snaps
        bra.s   .light
.slowly: move.w frame,d0                        ; what the sky gives, a few times a second
        and.w   #7,d0
        bne.s   .same
.light:
        bsr     heavens
        bsr     who_lights
.same:  bsr     fade_lights
        bsr     clear_people
        bsr     some_pieces
        bsr     spread
        bsr     people
        bsr     train
        bsr     draw_people
        bsr     sky_sprites
        bsr     smoke
        bsr     bulbs
        bsr     carried
        bsr     birds
        bsr     snow
        bsr     fireworks
        tst.w   service                         ; (the drawer is where the words are)
        bne.s   .drawer
        bsr     point
        bra.s   .pointed
.drawer: bsr    menu_shown
.pointed: bsr   words_shown
        bsr     pointer
        bsr     sounds
        addq.w  #1,frame
        clr.w   snaps
        bra     loop

bye:    lea     AUD+(VOICE*AUD_VOICE),a0
        moveq   #VOICES-1,d0
.quiet: move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.quiet
        lea     VID+VID_SPRITE,a0
        move.w  #SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        and.w   #$FFFF-INP_HIDEPOINTER,INP+INP_CTRL
        moveq   #0,d1
        rom     ROM_EXIT

; --- The mouse and the keys -------------------------------------------------------------------------------

read_input:
        lea     INP,a0
        move.w  INP_MOUSE_X(a0),d0
        move.w  INP_MOUSE_Y(a0),d1
        cmp.w   ptr_x,d0
        bne.s   .moved
        cmp.w   ptr_y,d1
        beq.s   .still
.moved: move.w  d0,ptr_x
        move.w  d1,ptr_y
        move.w  #200,ptr_seen
.still: moveq   #0,d2                           ; D2: what is held, KE_…
        lea     INP_KEYS(a0),a1
        lea     key_list,a2
.key:   moveq   #0,d0
        move.b  (a2)+,d0
        beq.s   .keyed
        moveq   #0,d1
        move.b  (a2)+,d1
        move.w  d0,d3
        lsr.w   #3,d3
        btst    d0,(a1,d3.w)
        beq.s   .key
        bset    d1,d2
        bra.s   .key
.keyed: move.w  INP_PAD+PAD_BUTTONS(a0),d3      ; … and the same on a controller
        lea     button_list,a2
.button: move.w (a2)+,d0
        beq.s   .buttons
        move.w  (a2)+,d1
        and.w   d3,d0
        beq.s   .button
        bset    d1,d2
        bra.s   .button
.buttons: move.w INP_PAD+PAD_LX(a0),d0
        moveq   #KE_LEFT,d1
        bsr     .stick
        move.w  INP_PAD+PAD_LY(a0),d0
        moveq   #KE_UP,d1
        bsr     .stick
        move.w  held,d1
        move.w  d2,held
        not.w   d1
        and.w   d2,d1
        move.w  d1,fresh                        ; what has been pressed just now
        moveq   #0,d0                           ; 1 – 9: an hour of the day
        moveq   #8,d3
.digit: move.w  d3,d1
        add.w   #$1E,d1
        move.w  d1,d2
        lsr.w   #3,d2
        btst    d1,(a1,d2.w)
        beq.s   .up
        bset    d3,d0
.up:    dbf     d3,.digit
        move.w  digits_held,d1
        move.w  d0,digits_held
        not.w   d1
        and.w   d1,d0
        beq.s   .nodigit
        moveq   #-1,d3
.which: addq.w  #1,d3
        btst    d3,d0
        beq.s   .which
        lea     hours_of_day,a0
        move.w  (a0,d3.w*2),d0
        mulu.w  #60,d0
        fmove.l d0,fp0
        fmove.d fp0,now_sec
        clr.w   is_now
        clr.w   by_itself
        move.w  #200,told
        bsr     ring
.nodigit: clr.w flies
        tst.w   service
        bne     menu_keys
        move.w  fresh,d0
        bsr     code_step
        bne     menu_open
        move.w  fresh,d0
        btst    #KE_ESC,d0
        beq.s   .stays
        move.w  #1,quit
.stays: btst    #KE_FAST,d0
        beq.s   .slow
        eor.w   #1,by_itself
        move.w  #-1,told_now
.slow:  btst    #KE_SEASON,d0
        beq.s   .thesame
        moveq   #1,d1
        bsr     change_season
        move.w  #200,told
        move.w  fresh,d0
.thesame: move.w held,d1                         ; which way time flies
        moveq   #1,d2
        btst    #KE_RIGHT,d1
        bne.s   .flies
        moveq   #-1,d2
        btst    #KE_LEFT,d1
        bne.s   .flies
        move.w  by_itself,flies
        bra.s   .now
.flies: move.w  d2,flies
        clr.w   by_itself
.now:   btst    #KE_NOW,d0
        beq     .rts
        bsr     real_day                        ; (is that far from what is seen?)
        cmp.l   today,d0
        bne.s   .far
        fmove.d now_sec,fp0
        fsub.l  real_sec,fp0
        fabs.x  fp0,fp0
        fcmp.s  #1500.0,fp0
        fble    .near
.far:   bsr     ring
.near:
        move.w  #1,is_now
        clr.w   by_itself
        clr.w   flies
        move.w  #-1,told_now
        move.w  #120,told
        cmp.b   #PACE_REAL,opts+OPT_PACE        ; and it goes as it does
        beq.s   .rts
        move.b  #PACE_REAL,opts+OPT_PACE
        bra     save_options
.rts:   rts
; (a stick's way D0: the bit D1 or the one after it)
.stick: cmp.w   #-16000,d0
        ble.s   .is
        addq.w  #1,d1
        cmp.w   #16000,d0
        blt.s   .rts
.is:    bset    d1,d2
        rts

; --- The time ------------------------------------------------------------------------------------------------

; now_sec (a single: seconds since midnight) and today (days since 1 January 1970): the computer's, or what has been flown to.
; Between two seconds of the computer's it goes on by itself
DAY             equ     86400
what_time:
        lea     HOST,a0
        move.l  #date_is,HOST_ARG0(a0)
        move.l  #HOST_TIME,HOST_CMD(a0)
        move.l  HOST_RESULT(a0),d0
        moveq   #0,d1                           ; → D1 = seconds
        move.b  d0,d1
        moveq   #0,d2
        lsr.l   #8,d0
        move.b  d0,d2
        mulu.w  #60,d2
        add.l   d2,d1
        lsr.l   #8,d0
        and.l   #$FF,d0
        mulu.l  #3600,d0
        add.l   d0,d1
        cmp.l   real_sec,d1
        beq.s   .part
        move.l  d1,real_sec
        clr.w   part
        bra.s   .got
.part:  addq.w  #1,part
.got:   tst.w   flies
        bne.s   .flown
        tst.w   is_now
        beq     .on
        ; as it is
        fmove.w part,fp0
        fmul.s  #0.0166,fp0
        fcmp.s  #0.99,fp0
        fble    .less
        fmove.s #0.99,fp0
.less:  fadd.l  real_sec,fp0
        fmove.d fp0,now_sec
        bsr     real_day
        cmp.l   today,d0
        beq.s   .slow
        move.l  d0,today
        bsr     new_day
.slow:  clr.w   speed
        rts
.flown: clr.w   is_now                          ; it flies: faster and faster, up to a minute a frame: a day in half a minute
        move.w  #150,told
        bsr     fastest
        move.w  speed,d0
        cmp.w   d2,d0
        beq.s   .most
        blt.s   .faster
        subq.w  #2,d0
.faster: addq.w #1,d0
        move.w  d0,speed
.most:  move.w  flies,d1
        muls.w  d1,d0
        fmove.d now_sec,fp0
        fadd.l  d0,fp0
        bra.s   .days
.on:    moveq   #0,d0                           ; on from there, at the pace it goes
        move.b  opts+OPT_PACE,d0
        lea     paces,a0
        fmove.s (a0,d0.w*4),fp1
        lea     pace_speeds,a0
        move.w  (a0,d0.w*2),d0
        bsr     fastest
        cmp.w   d2,d0
        bls.s   .step
        move.w  d2,d0
        fmove.w d0,fp1
.step:  move.w  d0,speed
        fmove.d now_sec,fp0
        fadd.x  fp1,fp0
.days:  bra.s   to_time

; → D2 = how many seconds a frame it may go: fewer when the sun goes up and down, one wants to see that. Changes FP2
fastest:
        moveq   #60,d2
        fmove.s sun_up,fp2
        fcmp.s  #7.0,fp2
        fbge    .rts
        fcmp.s  #-9.0,fp2
        fble    .rts
        moveq   #18,d2
.rts:   rts

; It is FP0 seconds after midnight, or some before it, or after the next one
to_time:
        fcmp.l  #DAY,fp0
        fblt    .notover
        fsub.l  #DAY,fp0
        addq.l  #1,today
        bra.s   .other
.notover: ftst.x fp0
        fbge    .same
        fadd.l  #DAY,fp0
        subq.l  #1,today
.other: fmove.d fp0,now_sec
        bra     new_day
.same:  fmove.d fp0,now_sec
        rts

; → D0 = the computer's date as days since 1 January 1970
real_day:
        moveq   #0,d0
        move.w  date_is,d0
        moveq   #0,d1
        move.b  date_is+2,d1
        moveq   #0,d2
        move.b  date_is+3,d2
; … the year D0, the month D1, the day D2
days:   cmp.w   #2,d1                           ; (the year begins in March: then leap days come last)
        bhi.s   .after
        subq.l  #1,d0
        add.w   #12,d1
.after: subq.w  #3,d1
        mulu.w  #153,d1
        addq.l  #2,d1
        divu.w  #5,d1
        and.l   #$FFFF,d1
        add.l   d2,d1
        subq.l  #1,d1                           ; the day of that year
        move.l  d0,d2
        mulu.l  #1461,d2
        lsr.l   #2,d2
        add.l   d2,d1                           ; years of 365 1/4
        divu.w  #100,d0
        and.l   #$FFFF,d0
        sub.l   d0,d1
        lsr.l   #2,d0
        add.l   d0,d1
        sub.l   #719468,d1
        move.l  d1,d0
        rts

; The year D0, the month D1 and the day D2 from now on; the last of the month if it has not that many. Changes D0 – D3
set_date:
        cmp.w   #YEAR_FROM,d0
        blo.s   .rts
        cmp.w   #YEAR_TO,d0
        bhi.s   .rts
        movem.l d0-d2,-(sp)
        moveq   #1,d2
        bsr     days
        move.l  d0,d3                           ; D3: the first of it
        movem.l (sp),d0-d1
        addq.l  #1,d1
        cmp.w   #12,d1
        bls.s   .next
        moveq   #1,d1
        addq.l  #1,d0
.next:  moveq   #1,d2
        bsr     days
        sub.l   d3,d0                           ; D0: how many days it has
        movem.l (sp)+,d1-d2                     ; (the year and the month: not needed)
        move.l  (sp)+,d2
        cmp.l   d0,d2
        bls.s   .there
        move.l  d0,d2
.there: add.l   d3,d2
        subq.l  #1,d2
        move.l  d2,today
        bra.s   new_day
.rts:   rts

; Another day: its date
YEAR_FROM       equ     1970
YEAR_TO         equ     2099
LAST_DAY        equ     47481                   ; (31 December 2099)
new_day:
        move.w  #-1,told_now
        tst.l   today
        bpl.s   .notbefore
        clr.l   today
.notbefore: cmp.l #LAST_DAY,today
        bls.s   .notafter
        move.l  #LAST_DAY,today
.notafter: move.l today,d0                      ; the year, month and day of it: the other way round
        add.l   #719468,d0
        move.l  d0,d1
        divu.l  #146097,d1                      ; 400 years
        move.l  d1,d2
        mulu.l  #146097,d2
        sub.l   d2,d0                           ; the day of them
        move.l  d0,d2                           ; the year of them: (day - day / 1460 + day / 36524 - day / 146096) / 365
        move.l  d0,d3
        divu.l  #1460,d3
        sub.l   d3,d2
        move.l  d0,d3
        divu.l  #36524,d3
        add.l   d3,d2
        move.l  d0,d3
        divu.l  #146096,d3
        sub.l   d3,d2
        divu.l  #365,d2
        mulu.l  #400,d1
        add.l   d2,d1                           ; D1: the year
        move.l  d2,d3
        mulu.l  #365,d3
        sub.l   d3,d0
        move.l  d2,d3
        lsr.l   #2,d3
        sub.l   d3,d0
        divu.l  #100,d2
        add.l   d2,d0                           ; the day of the year, from 1 March
        move.l  d0,d2
        mulu.w  #5,d2
        addq.l  #2,d2
        divu.w  #153,d2
        and.l   #$FFFF,d2                       ; the month, from March
        move.l  d2,d3
        mulu.w  #153,d3
        addq.l  #2,d3
        divu.w  #5,d3
        and.l   #$FFFF,d3
        sub.l   d3,d0
        addq.l  #1,d0
        move.w  d0,day_is
        addq.w  #3,d2
        cmp.w   #12,d2
        bls.s   .month
        sub.w   #12,d2
        addq.l  #1,d1
.month: move.w  d2,month_is
        move.w  d1,year_is
        move.l  today,d0                        ; (1 January 1970 was a Thursday)
        addq.l  #4,d0
        divu.w  #7,d0
        swap    d0
        move.w  d0,week_is

; Which season that is, and how far it has gone: between which two of its three days, and how far from the one to the other
which_season:
        move.w  month_is,d0
        lsl.w   #5,d0
        add.w   day_is,d0
        lea     season_begins,a0
        moveq   #AUTUMN+1,d3                    ; (from December on it is winter again)
.find:  cmp.w   (a0)+,d0
        bhs.s   .is
        subq.w  #1,d3
        bne.s   .find
.is:    and.w   #3,d3
        move.w  d3,season_wanted
        moveq   #0,d0
        move.w  year_is,d0                      ; the day it began
        tst.w   d3
        bne.s   .year
        cmp.w   #12,month_is
        beq.s   .year
        subq.w  #1,d0
.year:  lea     season_first,a0
        moveq   #0,d1
        move.w  (a0,d3.w*4),d1
        moveq   #0,d2
        move.w  2(a0,d3.w*4),d2
        bsr     days
        move.l  today,d1
        sub.l   d0,d1                           ; D1: how many days ago that was
        lea     season_days,a0
        lsl.w   #2,d3
        add.w   d3,a0
        moveq   #0,d2                           ; D2: from its beginning, or from its middle
        move.w  (a0)+,d0
        cmp.w   d0,d1
        blo.s   .part
        moveq   #1,d2
        sub.w   d0,d1
        move.w  (a0),d3
        sub.w   d0,d3
        move.w  d3,d0
        cmp.w   d0,d1
        blo.s   .part
        move.w  d0,d1
.part:  lsl.l   #8,d1
        divu.w  d0,d1
        move.w  d2,mix_from
        move.w  d1,mix_part
        move.w  #COLOURS,mix_left               ; its colours are others, a little
        rts

; The season that is wanted: its village, its people's clothes and their days, from their files → Z clear, or set if they are not
; there. The picture does not change at once: the season comes from the square, and out over the village (`spread`)
take_season:
        move.w  season_wanted,d0
        lea     part_scene,a1
        bsr     .file
        lea     scene,a1
        move.l  #$00600000,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     .not
        lea     part_people,a1
        bsr     .file
        lea     folk,a1
        move.l  #$00400000,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     .not
        lea     part_text,a1
        bsr     .file
        lea     season_text,a1
        move.l  #TEXT_MOST-2,d1
        rom     ROM_LOAD
        tst.l   d0
        bpl.s   .read
        moveq   #0,d0
.read:  lea     season_text,a0
        clr.b   (a0,d0.l)
        eor.w   #COLOURS*12,half                ; (its colours beside those that are still seen)
        clr.w   mix_at
        bsr     find_parts
        bsr     read_village
        move.w  #COLOURS,d7
        bsr     mix_many
        bsr     ring
        lea     persons,a5                      ; all of them have other colours
        moveq   #ACTORS-1,d0
.toned: move.w  frame,d1
        sub.w   #1000,d1
        move.w  d1,PE_TONED(a5)
        lea     PE_BYTES(a5),a5
        dbf     d0,.toned
        move.w  #ACTORS,tones_more
        clr.w   train_here
        tst.w   season
        bpl.s   .not_first
        clr.w   season_left
        bra.s   .first
.not_first: move.w #1,two_seasons
        tst.w   service
        bne.s   .first
        clr.w   pointed
        clr.l   says
        clr.w   hint
        bsr     no_words
.first: move.w  season_wanted,season
        moveq   #1,d0
        rts
.not:   move.w  season_wanted,season
        moveq   #0,d0
        rts
; (the season's name and the end A1 → A0 = file_name)
.file:  lea     file_name,a0
        move.w  season_wanted,d0
        lea     tn_season,a2
        move.l  (a2,d0.w*4),a2
.name:  move.b  (a2)+,(a0)+
        bne.s   .name
        subq.l  #1,a0
.end:   move.b  (a1)+,(a0)+
        bne.s   .end
        lea     file_name,a0
        rts

; Every piece of the picture is what it was, till the ring comes from the square with what is new: a season, or another hour
ring:   lea     piece_sun,a0
        move.w  #(ALL_PIECES/4)-1,d0
.old:   move.l  #$80808080,(a0)+
        dbf     d0,.old
        move.w  #ALL_PIECES,season_left
        clr.w   season_age
        move.w  #2,anew
        rts

; The colours of today: so many of the 1024, D7 of them (mix_some: a few a frame, till all have been)
mix_some:
        tst.w   mix_left
        bne.s   .some
        rts
.some:  sub.w   #64,mix_left
        moveq   #64,d7
mix_many:
        move.w  mix_at,d6
        move.l  scene+VI_COLOURS,a0
        add.l   #scene,a0
        move.w  mix_from,d0
        beq.s   .from
        lea     COLOURS*4(a0),a0
.from:  lea     (a0,d6.w*4),a0
        lea     COLOURS*4(a0),a2                ; A0, A2: at the one day, at the other
        lea     colours_at,a1
        add.w   half,a1
        move.w  d6,d0
        mulu.w  #12,d0
        add.l   d0,a1
        lea     tone_blocks,a3
        move.w  mix_part,d5
        add.w   d7,mix_at                       ; (round and round: they may change every frame)
        and.w   #COLOURS-1,mix_at
        subq.w  #1,d7
        tst.w   d6
        bne.s   .each
        move.l  #tone_b+(3*8192)+30,(a1)+       ; (the first is the sky: white, for the air's own light)
        move.l  #tone_g+(3*8192)+30,(a1)+
        move.l  #tone_r+126,(a1)+
        addq.l  #4,a0
        addq.l  #4,a2
        subq.w  #1,d7
.each:  bsr.s   .one                            ; red, green, blue
        add.l   d0,d0
        add.l   #tone_r,d0
        move.l  d0,8(a1)
        bsr.s   .one
        move.l  (a3,d0.w*4),d0
        add.l   #tone_g,d0
        move.l  d0,4(a1)
        bsr.s   .one
        move.l  (a3,d0.w*4),d0
        add.l   #tone_b,d0
        move.l  d0,(a1)
        addq.l  #1,a0
        addq.l  #1,a2
        lea     12(a1),a1
        dbf     d7,.each
        rts
.one:   moveq   #0,d0
        move.b  (a0)+,d0
        moveq   #0,d1
        move.b  (a2)+,d1
        sub.w   d0,d1
        muls.w  d5,d1
        add.l   #128,d1
        asr.l   #8,d1
        add.w   d1,d0
        rts

; --- The sun, the moon and the sky ------------------------------------------------------------------------------

; Where they are at now_sec of today, and what light that gives: the first part of `lights`
heavens:
        ; the sun: how far it has come round the year, and so how far north it stands
        fmove.l today,fp0
        fsub.s  #10957.5,fp0                    ; (days since noon, 1 January 2000)
        fmove.d now_sec,fp1
        fdiv.s  #86400.0,fp1
        fadd.x  fp1,fp0
        fmove.x fp0,fp7                         ; FP7: those days
        fmul.s  #0.98560028,fp0
        fadd.s  #357.528,fp0
        fmul.s  #0.01745329,fp0
        fsin.x  fp0,fp1
        fmul.s  #1.915,fp1
        fmove.x fp7,fp0
        fmul.s  #0.9856474,fp0
        fadd.s  #280.46,fp0
        fadd.x  fp1,fp0                         ; its longitude, degrees
        fmove.s fp0,sun_long
        bsr     .north                          ; → FP1, FP2 = the sine and cosine of how far north
        fmove.d now_sec,fp0                     ; the hour: 0 at noon
        fdiv.s  #13750.987,fp0
        fsub.s  #3.14159265,fp0
        bsr     .stands                         ; → sun_up, sun_part
        fmove.s fp3,sun_up
        fmove.s fp4,sun_part
        ; the moon: 29.53 days from new to new
        fmove.x fp7,fp0
        fsub.s  #5.597,fp0                      ; (new on 6 January 2000, 18.14)
        fdiv.s  #29.530589,fp0
        fintrz.x fp0,fp1
        fsub.x  fp1,fp0
        ftst.x  fp0
        fbge    .age
        fadd.s  #1.0,fp0
.age:   fmove.s fp0,moon_age                    ; 0 new, 0.5 full
        fmul.s  #360.0,fp0
        fadd.s  sun_long,fp0
        bsr     .north
        fmove.s moon_age,fp3
        fmul.s  #-6.2831853,fp3
        fmove.d now_sec,fp0
        fdiv.s  #13750.987,fp0
        fsub.s  #3.14159265,fp0
        fadd.x  fp3,fp0
        fcmp.s  #-3.14159265,fp0
        fbge    .round
        fadd.s  #6.2831853,fp0
.round: bsr     .stands
        fmove.s fp3,moon_up
        fmove.s fp4,moon_part
        bsr     weather
        ; what the sky is like when the sun stands so high: between two of `skies`
        lea     skies,a0
        fmove.s sun_up,fp0
        cmp.w   #SUMMER,season                  ; (the nights are light in the summer)
        bne.s   .find
        fcmp.s  #1.0,fp0
        fbge    .find
        fsub.s  #1.0,fp0
        fmul.s  #0.62,fp0
        fadd.s  #1.0,fp0
.find:  fcmp.s  SK_SIZE(a0),fp0
        fblt    .between
        lea     SK_SIZE(a0),a0
        fcmp.s  #90.0,fp0
        fbge    .between
        bra.s   .find
.between: fmove.s SK_SIZE(a0),fp1
        fsub.s  (a0),fp1
        fsub.s  (a0),fp0
        fdiv.x  fp1,fp0                         ; FP0: how far from one to the next
        ftst.x  fp0
        fbge    .above
        fmove.s #0.0,fp0
.above: addq.l  #4,a0
        lea     sky_now,a1
        moveq   #11,d0
.mix:   fmove.s SK_SIZE(a0),fp1
        fsub.s  (a0),fp1
        fmul.x  fp0,fp1
        fadd.s  (a0)+,fp1
        fmove.s fp1,(a1)+
        dbf     d0,.mix
        tst.w   season                          ; without snow it is darker: more light at night, as one gets used to it
        beq.s   .snowy
        fmove.s sun_up,fp0
        fmul.s  #-0.14,fp0
        ftst.x  fp0
        fbge    .eyes
        fmove.s #0.0,fp0
.eyes:  fcmp.s  #0.85,fp0
        fble    .used
        fmove.s #0.85,fp0
.used:  fadd.s  #1.0,fp0
        lea     sky_now+12,a1
        moveq   #2,d0
.night: fmove.s (a1),fp1
        fmul.x  fp0,fp1
        fmove.s fp1,(a1)+
        dbf     d0,.night
.snowy: ; clouds: less sun, and grey
        fmove.s cloudy,fp2
        fmove.x fp2,fp3                         ; (what does not come from the sun comes from everywhere)
        fmul.s  #0.36,fp3
        lea     sky_now,a1
        moveq   #2,d0
.wide:  fmove.s (a1),fp1
        fmul.x  fp3,fp1
        fadd.s  12(a1),fp1
        fmove.s fp1,12(a1)
        addq.l  #4,a1
        dbf     d0,.wide
        lea     sky_now,a1
        fmove.x fp2,fp3
        fmul.s  #-0.94,fp3
        fadd.s  #1.0,fp3
        moveq   #2,d0
.dim:   fmove.s (a1),fp1
        fmul.x  fp3,fp1
        fmove.s fp1,(a1)+
        dbf     d0,.dim
        fmove.s #0.72,fp3                       ; how grey: at night it stays blue
        moveq   #2,d1
        fmove.s sun_up,fp5
        fcmp.s  #-4.0,fp5
        fbge    .grey
        fmove.s #0.30,fp3
.grey:  fmove.s (a1),fp1                        ; (the sky's light, its top, its foot: towards their middle)
        fadd.s  4(a1),fp1
        fadd.s  8(a1),fp1
        fmul.s  #0.3333333,fp1
        moveq   #2,d0
.each:  fmove.s (a1),fp4
        fmove.x fp1,fp5
        fsub.x  fp4,fp5
        fmul.x  fp3,fp5
        fmul.x  fp2,fp5
        fadd.x  fp5,fp4
        fmove.s fp4,(a1)+
        dbf     d0,.each
        dbf     d1,.grey
        ; whose light it is: the sun's, or at night the moon's, by how full it is and how high
        fmove.s sun_part,fp4
        fmove.s sun_up,fp0
        fcmp.s  #-3.0,fp0
        fbge    .days
        fmove.s moon_part,fp4
        fmove.s moon_up,fp1
        fcmp.s  #0.0,fp1
        fble    .days
        fmul.s  #0.06,fp1
        fcmp.s  #1.0,fp1
        fble    .low
        fmove.s #1.0,fp1
.low:   fadd.s  #3.0,fp0                        ; (slowly, as it gets dark)
        fmul.s  #-0.2,fp0
        fcmp.s  #1.0,fp0
        fble    .dusk
        fmove.s #1.0,fp0
.dusk:  fmul.x  fp0,fp1
        fmove.s moon_age,fp0                    ; how much of it is lit
        fmul.s  #6.2831853,fp0
        fcos.x  fp0,fp0
        fmul.s  #-0.5,fp0
        fadd.s  #0.5,fp0
        fmul.x  fp0,fp1
        fmove.s cloudy,fp0
        fmul.s  #-0.9,fp0
        fadd.s  #1.0,fp0
        fmul.x  fp0,fp1
        tst.w   season
        beq.s   .onsnow
        fmul.s  #1.8,fp1
.onsnow: lea    moonlight,a0
        lea     sky_now,a1
        moveq   #2,d0
.moon:  fmove.s (a0)+,fp0
        fmul.x  fp1,fp0
        fmove.s fp0,(a1)+
        dbf     d0,.moon
.days:  ; which two of the sixteen, and how far from one to the other
        fmul.s  #16.0,fp4
        fsub.s  #0.5,fp4
        ftst.x  fp4
        fbge    .begun
        fmove.s #0.0,fp4
.begun: fcmp.s  #14.98,fp4
        fble    .ends
        fmove.s #14.98,fp4
.ends:  fintrz.x fp4,fp5
        fmove.l fp5,d0
        move.w  d0,sun_at
        fsub.x  fp5,fp4                         ; FP4: how far
        ; the sun's: 256, for what a pixel has of the one and of the other
        lea     lights,a0
        fmove.s sky_now,fp0
        fmove.s sky_now+4,fp1
        fmove.s sky_now+8,fp2
        fmul.s  #22.7333,fp0                    ; (341 / 15: ten bits are light 3.0)
        fmul.s  #22.7333,fp1
        fmul.s  #22.7333,fp2
        moveq   #0,d5                           ; of the one
.one:   moveq   #0,d6                           ; … of the other
.other: fmove.w d6,fp5
        fmove.w d5,fp6
        fsub.x  fp6,fp5
        fmul.x  fp4,fp5
        fadd.x  fp6,fp5
        bsr     .pack
        move.l  d0,(a0)+
        addq.w  #1,d6
        cmp.w   #16,d6
        bne.s   .other
        addq.w  #1,d5
        cmp.w   #16,d5
        bne.s   .one
        ; the sky's: 32
        fmove.s sky_now+12,fp0
        fmove.s sky_now+16,fp1
        fmove.s sky_now+20,fp2
        fmul.s  #11.0,fp0                       ; (341 / 31)
        fmul.s  #11.0,fp1
        fmul.s  #11.0,fp2
        moveq   #0,d6
.much:  fmove.w d6,fp5
        bsr     .pack
        move.l  d0,(a0)+
        addq.w  #1,d6
        cmp.w   #32,d6
        bne.s   .much
        ; the air: 64 lines, from its top to its foot
        moveq   #0,d6
.line:  fmove.w d6,fp3
        fmul.s  #0.0204,fp3
        fcmp.s  #1.0,fp3
        fble    .foot
        fmove.s #1.0,fp3
.foot:  fmove.s sky_now+36,fp0
        fsub.s  sky_now+24,fp0
        fmul.x  fp3,fp0
        fadd.s  sky_now+24,fp0
        fmove.s sky_now+40,fp1
        fsub.s  sky_now+28,fp1
        fmul.x  fp3,fp1
        fadd.s  sky_now+28,fp1
        fmove.s sky_now+44,fp2
        fsub.s  sky_now+32,fp2
        fmul.x  fp3,fp2
        fadd.s  sky_now+32,fp2
        fmove.s #341.0,fp5
        bsr     .pack
        move.l  d0,(a0)+
        addq.w  #1,d6
        cmp.w   #64,d6
        bne     .line
        bra     air_colours
; FP0, FP1, FP2 x FP5: a long
.pack:  fmove.x fp0,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d0
        cmp.l   #1000,d0
        ble.s   .red
        move.l  #1000,d0
.red:   moveq   #11,d2
        lsl.l   d2,d0
        fmove.x fp1,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d1
        cmp.l   #1000,d1
        ble.s   .green
        move.l  #1000,d1
.green: or.l    d1,d0
        moveq   #10,d2
        lsl.l   d2,d0
        fmove.x fp2,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d1
        cmp.l   #1000,d1
        ble.s   .blue
        move.l  #1000,d1
.blue:  or.l    d1,d0
        rts
; Longitude FP0, degrees → FP1, FP2 = the sine and cosine of how far north of the equator that is
.north: fmul.s  #0.01745329,fp0
        fsin.x  fp0,fp1
        fmul.s  #0.397777,fp1
        fmove.x fp1,fp2
        fmul.x  fp1,fp2
        fneg.x  fp2,fp2
        fadd.s  #1.0,fp2
        fsqrt.x fp2,fp2
        rts
; The hour FP0 (radians from when it stands highest), so far north → FP3 = how high it stands, degrees; FP4 = how far of its day
; is gone, 0 it rises, 1 it sets (less, more: it is down)
.stands: fcos.x fp0,fp3
        fmul.x  fp2,fp3
        fmul.s  lat_cos,fp3
        fmove.x fp1,fp4
        fmul.s  lat_sin,fp4
        fadd.x  fp4,fp3                         ; the sine of that
        fmove.x fp3,fp5                         ; … as an angle: atan (s / sqrt (1 - s s))
        fmul.x  fp3,fp5
        fneg.x  fp5,fp5
        fadd.s  #1.00001,fp5
        fsqrt.x fp5,fp5
        fdiv.x  fp5,fp3
        fatan.x fp3,fp3
        fmul.s  #57.29578,fp3
        fdiv.x  fp2,fp1                         ; half its day: acos (- tan lat x tan north)
        fmul.s  lat_tan,fp1
        fcmp.s  #-0.985,fp1                     ; (never quite none, never quite all day)
        fbge    .rises
        fmove.s #-0.985,fp1
.rises: fcmp.s  #0.985,fp1
        fble    .sets
        fmove.s #0.985,fp1
.sets:  fmove.x fp1,fp4                         ; acos (-x) = pi / 2 + asin x
        fmul.x  fp1,fp4
        fneg.x  fp4,fp4
        fadd.s  #1.0,fp4
        fsqrt.x fp4,fp4
        fdiv.x  fp4,fp1
        fatan.x fp1,fp1
        fadd.s  #1.5707963,fp1
        fmove.x fp0,fp4
        fadd.x  fp1,fp4
        fdiv.x  fp1,fp4
        fmul.s  #0.5,fp4
        rts

; How cloudy it is, and how much it snows: 0 – 1. Every other hour has its own weather, and it goes slowly from one to the next
weather:
        fmove.d now_sec,fp0
        fdiv.s  #7200.0,fp0
        fintrz.x fp0,fp1
        fsub.x  fp1,fp0
        fmove.l fp1,d0
        move.l  today,d1
        mulu.w  #12,d1
        add.l   d1,d0
        move.l  d0,-(sp)
        bsr     .hour
        fmove.x fp2,fp4
        fmove.x fp3,fp5
        move.l  (sp)+,d0
        addq.l  #1,d0
        bsr     .hour
        fsub.x  fp4,fp2
        fmul.x  fp0,fp2
        fadd.x  fp4,fp2
        fmove.s fp2,cloudy
        fsub.x  fp5,fp3
        fmul.x  fp0,fp3
        fadd.x  fp5,fp3
        fmove.s fp3,snowing
        bsr     fw_clear                        ; (at the turn of the year it clears up, for the fireworks)
        moveq   #0,d0                           ; or as the drawer has it
        move.b  opts+OPT_WEATHER,d0
        beq.s   .asis
        lea     weathers,a0
        move.l  (a0,d0.w*8),cloudy
        move.l  4(a0,d0.w*8),snowing
.asis:  rts
; (hour D0 → FP2 clouds, FP3 snow)
.hour:  move.l  d0,d2
        mulu.l  #$9E3779B1,d0
        move.l  d0,d1
        moveq   #15,d3
        lsr.l   d3,d1
        eor.l   d1,d0
        mulu.l  #$85EBCA77,d0
        swap    d0
        and.l   #255,d0
        fmove.w d0,fp2                          ; clouds: often none, often much
        fmul.s  #0.0082,fp2
        fsub.s  #0.62,fp2
        divu.w  #12,d2                          ; (on Christmas Eve it always snows, from three o'clock)
        swap    d2
        cmp.w   #7,d2
        blo.s   .any
        cmp.w   #12,month_is
        bne.s   .any
        cmp.w   #24,day_is
        bne.s   .any
        fmove.s #0.72,fp2
.any:   ftst.x  fp2
        fbge    .some
        fmove.s #0.0,fp2
.some:  fcmp.s  #1.0,fp2
        fble    .most
        fmove.s #1.0,fp2
.most:  fmove.x fp2,fp3                         ; it snows, or rains, when there are enough of them
        move.w  season,d3
        lea     falls_from,a0
        fsub.s  (a0,d3.w*4),fp3
        fmul.s  #1.9,fp3
        ftst.x  fp3
        fbge    .snows
        fmove.s #0.0,fp3
.snows: rts

; --- The lights in the village -----------------------------------------------------------------------------------

; Which are to be on: the street's one after the other as it gets dark, the tree's till late, a house's when somebody is in
; there and awake
who_lights:
        lea     fires,a0                        ; (and in which there is somebody who keeps the fire)
        moveq   #31,d0
.cold:  clr.b   (a0)+
        dbf     d0,.cold
        lea     fires,a0
        lea     persons,a5
        lea     house_of,a1
        moveq   #ENGINE-1,d7
.warm:  tst.w   PE_INSIDE(a5)
        beq.s   .out
        move.w  PE_PLACE(a5),d0
        bmi.s   .out
        moveq   #0,d1
        move.b  (a1,d0.w),d1
        move.b  #1,(a0,d1.w)
.out:   lea     PE_BYTES(a5),a5
        dbf     d7,.warm
        clr.b   (a0)
        lea     goals,a0
        moveq   #31,d0
.none:  clr.b   (a0)+
        dbf     d0,.none
        lea     goals,a2
        fmove.s sun_up,fp0
        lea     scene,a0
        add.l   scene+VI_POSTS,a0
        move.w  (a0)+,d7
        subq.w  #1,d7
        moveq   #0,d6
.post:  move.w  (a0),d0
        addq.l  #8,a0
        fmove.w d6,fp1
        fmul.s  #-0.13,fp1
        fadd.s  #1.6,fp1
        fcmp.x  fp1,fp0
        fbge    .day
        move.b  #LAMP_FULL,(a2,d0.w)
.day:   addq.w  #1,d6
        dbf     d7,.post
        move.w  minute,d1
        fcmp.s  #2.5,fp0
        fbge    .tree
        cmp.w   #390,d1
        blo.s   .tree
        cmp.w   #1415,d1
        bhs.s   .tree
        move.w  season,d0                       ; the Christmas tree till the 13th of January; the pumpkins from October on
        beq.s   .winter
        cmp.w   #AUTUMN,d0
        bne.s   .tree
        cmp.w   #10,month_is
        blo.s   .tree
        bra.s   .lit
.winter: cmp.w  #12,month_is
        beq.s   .lit
        cmp.w   #1,month_is
        bne.s   .tree
        cmp.w   #13,day_is
        bhi.s   .tree
.lit:
        move.w  light_tree,d0
        move.b  #LAMP_FULL,(a2,d0.w)
.tree:  fcmp.s  #4.5,fp0
        fbge    .light
        lea     fires,a0
        moveq   #31,d7
.each:  tst.b   (a0,d7.w)
        beq.s   .next
        move.b  #LAMP_FULL,(a2,d7.w)
.next:  dbf     d7,.each
.light: rts

; Each frame: those that are not yet as they are to be, a step nearer
LAMP_FULL       equ     8
all_lights:                                     ; (at once, and all of them)
        lea     goals,a0
        lea     light_is,a1
        moveq   #31,d0
.same:  move.b  #-1,(a1)+
        dbf     d0,.same
        move.w  #1,snaps
        bsr     who_lights
fade_lights:
        move.w  frame,d0
        and.w   #3,d0
        beq.s   .turn
        tst.w   snaps
        beq.s   .rts
.turn:  lea     goals,a2
        lea     light_is,a3
        moveq   #1,d7
.each:  move.b  (a2,d7.w),d0
        move.b  (a3,d7.w),d1
        cmp.b   d0,d1
        beq.s   .next
        tst.w   snaps
        bne.s   .set
        cmp.w   #10,speed                       ; (time flies: so do they)
        bhi.s   .set
        cmp.b   d0,d1
        bgt.s   .less
        addq.b  #1,d1
        move.b  d1,d0
        bra.s   .set
.less:  subq.b  #1,d1
        move.b  d1,d0
.set:   move.b  d0,(a3,d7.w)
        bsr     set_light
.next:  addq.w  #1,d7
        cmp.w   #32,d7
        bne.s   .each
.rts:   rts

; Light D7 is D0 of 8 on: what it gives, 64 times how much; and what shines itself in it
set_light:
        movem.l d0-d3/a0-a1,-(sp)
        and.w   #15,d0
        lea     lamp_steps,a0                   ; (made once: 9 times 64)
        lsl.w   #8,d0
        add.w   d0,a0
        moveq   #0,d1
        move.w  d7,d1
        lsl.l   #8,d1
        lea     lights+(LI_LAMPS*4),a1
        add.l   d1,a1
        moveq   #63,d2
.much:  move.l  (a0)+,(a1)+
        dbf     d2,.much
        lea     lights+((LI_LAMPS+2048+63)*4),a1 ; (what shines itself is there with all of it)
        add.l   d1,a1
        move.w  2(sp),d0
        and.w   #15,d0
        lea     pane_steps,a0
        move.l  (a0,d0.w*4),(a1)
        movem.l (sp)+,d0-d3/a0-a1
        rts

; --- The village in that light ------------------------------------------------------------------------------------

; Sixteen pixels of each line a frame, here in one, there in the next: in forty frames all of it has had its turn, and no edge
; is seen between what is new and what is not
PIECES          equ     (SW/16)
ALL_PIECES      equ     (SH*PIECES)
SPREAD_MOST     equ     90                      ; so many of them become another season's in one frame
SUNS_MOST       equ     150                     ; so many of them get the sun of another hour in one frame
some_pieces:
        move.w  turn,d0
        addq.w  #1,d0
        cmp.w   #PIECES,d0
        blo.s   .in
        moveq   #0,d0
        addq.w  #1,turns
.in:    move.w  d0,turn
        mulu.w  #17,d0
        divu.w  #PIECES,d0
        swap    d0
        move.w  d0,turn_piece
        move.w  #SUNS_MOST,suns_left
        clr.w   line_now
        move.l  #cells,cell_line
        move.l  #base,base_line
        move.l  #piece_sun,sun_line
.line:  move.w  line_now,d7
        tst.w   season_left                     ; (while another season comes: every other line, there is much to do)
        beq.s   .all
        move.w  turns,d0
        eor.w   d7,d0
        btst    #0,d0
        bne     .past
.all:   lea     line_order,a0                   ; which piece of this line
        moveq   #0,d6
        move.b  (a0,d7.w),d6
        add.w   turn_piece,d6
        cmp.w   #PIECES,d6
        blo.s   .piece
        sub.w   #PIECES,d6
.piece: move.l  sun_line,a0                     ; is the sun where it was for it?
        move.b  sun_at+1,d1
        move.b  (a0,d6.w),d2
        bmi     .past                           ; (it is the last season's still: it stays as it was)
        cmp.b   d2,d1
        beq.s   .same
        tst.w   suns_left                       ; (not all at once: the others have it the next time round)
        beq.s   .same
        subq.w  #1,suns_left
        move.b  d1,(a0,d6.w)
        bsr     resun
.same:  move.w  d6,d0
        mulu.w  #16*CE_SIZE,d0
        move.l  cell_line,a0
        add.l   d0,a0
        lsl.w   #5,d6
        move.l  base_line,a1
        add.w   d6,a1
        move.l  a1,-(sp)
        moveq   #7,d5
        bsr     paint
        move.l  (sp)+,a0                        ; and it is shown
        move.l  a0,a1
        add.l   #pic-base,a1
        move16  (a0)+,(a1)+
        move16  (a0)+,(a1)+
.past:  add.l   #SW*CE_SIZE,cell_line
        add.l   #SW*2,base_line
        add.l   #PIECES,sun_line
        addq.w  #1,line_now
        cmp.w   #SH,line_now
        bne     .line
        rts

; Another season comes, or another hour: from the square and out over the village, more and more of the pieces each frame
spread: tst.w   season_left
        bne.s   .comes
        rts
.comes: cmp.w   #SPREAD_MOST,season_left        ; (the last of them: no colours of another season are seen any more)
        bhi.s   .more
        clr.w   two_seasons
.more:  move.w  season_age,d5
        addq.w  #1,season_age
        lsr.w   #1,d5
        add.w   #30,d5
        cmp.w   #SPREAD_MOST,d5
        bls.s   .many
        moveq   #SPREAD_MOST,d5
.many:  cmp.w   season_left,d5
        bls.s   .there
        move.w  season_left,d5
.there: move.w  #ALL_PIECES,d0
        sub.w   season_left,d0
        sub.w   d5,season_left
        lea     piece_order,a4
        lea     (a4,d0.w*2),a4
        subq.w  #1,d5
.each:  moveq   #0,d7
        move.w  (a4)+,d7
        lea     piece_sun,a0
        move.b  sun_at+1,(a0,d7.l)
        divu.w  #PIECES,d7
        move.l  d7,d6
        swap    d6                              ; D6, D7: the piece, the line
        bsr     recell
        bsr     resun
        movem.l d5/a4,-(sp)
        move.w  d7,line_now
        mulu.w  #SW,d7
        lsl.w   #4,d6
        ext.l   d6
        add.l   d6,d7
        lea     base,a1
        add.l   d7,a1
        add.l   d7,a1
        mulu.l  #CE_SIZE,d7
        lea     cells,a0
        add.l   d7,a0
        move.l  a1,-(sp)
        moveq   #7,d5
        bsr     paint
        move.l  (sp)+,a0
        move.l  a0,a1
        add.l   #pic-base,a1
        move16  (a0)+,(a1)+
        move16  (a0)+,(a1)+
        movem.l (sp)+,d5/a4
        dbf     d5,.each
        rts

; In which order the pieces do that: by how far they are from the square, with an edge that is not quite even
FARTHEST        equ     1024
make_order:
        lea     piece_far,a0
        lea     far_counts,a1
        lea     sines,a2
        moveq   #0,d7
.line:  moveq   #0,d6
.piece: move.w  d6,d0
        lsl.w   #4,d0
        sub.w   #SW/2-8,d0
        muls.w  d0,d0
        move.w  d7,d1
        sub.w   #212,d1
        add.w   d1,d1
        muls.w  d1,d1
        add.l   d1,d0
        fmove.l d0,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d2
        move.w  d7,d0
        mulu.w  #3,d0
        move.w  d6,d1
        mulu.w  #7,d1
        add.w   d1,d0
        and.w   #63,d0
        move.b  (a2,d0.w),d0
        ext.w   d0
        asr.w   #3,d0
        add.w   d0,d2
        bsr     random
        and.w   #15,d0
        add.w   d0,d2
        bpl.s   .near
        moveq   #0,d2
.near:  cmp.w   #FARTHEST-1,d2
        bls.s   .far
        move.w  #FARTHEST-1,d2
.far:   move.w  d2,(a0)+
        addq.w  #1,(a1,d2.w*2)
        addq.w  #1,d6
        cmp.w   #PIECES,d6
        bne.s   .piece
        addq.w  #1,d7
        cmp.w   #SH,d7
        bne.s   .line
        moveq   #0,d1                           ; where those of each distance begin
        move.w  #FARTHEST-1,d0
.sum:   move.w  (a1),d2
        move.w  d1,(a1)+
        add.w   d2,d1
        dbf     d0,.sum
        lea     piece_far,a0
        lea     far_counts,a1
        lea     piece_order,a2
        moveq   #0,d0
.put:   move.w  (a0)+,d1
        move.w  (a1,d1.w*2),d2
        addq.w  #1,(a1,d1.w*2)
        move.w  d0,(a2,d2.w*2)
        addq.w  #1,d0
        cmp.w   #ALL_PIECES,d0
        bne.s   .put
        rts

; Line D0 of the village, all of it
relight:
        move.w  d0,d7
        move.w  d0,line_now
        mulu.w  #PIECES,d0
        lea     piece_sun,a0
        add.l   d0,a0
        moveq   #0,d6
.piece: move.b  sun_at+1,(a0)+
        bsr     resun
        addq.w  #1,d6
        cmp.w   #PIECES,d6
        bne.s   .piece
        move.w  d7,d0
        mulu.w  #SW*CE_SIZE,d0
        lea     cells,a0
        add.l   d0,a0
        move.w  d7,d0
        mulu.w  #SW*2,d0
        lea     base,a1
        add.l   d0,a1
        move.w  #(SW/2)-1,d5
; From cell A0 to A1, D5 + 1 times two pixels, in line `line_now`
paint:  move.w  line_now,d0
        and.w   #3,d0
        lea     scatter,a2
        move.l  (a2,d0.w*8),d3                  ; (a little more light on some pixels than on others: no edges in the dark)
        move.l  4(a2,d0.w*8),d4
        lea     lights,a2
        lea     colours_at,a3
        swap    d5
        move.w  #$03FC,d5
        move.w  #$0FF0,d6
        move.w  #$7F80,d7
.px:    move.w  (a0)+,d2                        ; its colour; the sun, the sky
        move.w  (a0)+,d0
        move.l  (a2,d0.w*4),d1
        move.w  (a0)+,d0
        add.l   (a2,d0.w*4),d1
        move.l  (a0)+,d0                        ; the lamps
        beq.s   .dark
        add.l   (a2,d0.w*4),d1
        swap    d0
        add.l   (a2,d0.w*4),d1
.dark:  add.l   d3,d1
        move.l  a3,a4                           ; what its blue, its green and its red make of it
        add.w   d2,a4
        move.l  (a4)+,a5
        move.l  (a4)+,a6
        move.l  (a4),a4
        move.w  d1,d0
        and.w   d5,d0
        move.w  (a5,d0.w*8),d2
        move.l  d1,d0
        lsr.l   #8,d0
        and.w   d6,d0
        or.w    (a6,d0.w*2),d2
        swap    d1
        and.w   d7,d1
        or.w    (a4,d1.w),d2
        move.w  d2,(a1)+
        move.w  (a0)+,d2                        ; and the next
        move.w  (a0)+,d0
        move.l  (a2,d0.w*4),d1
        move.w  (a0)+,d0
        add.l   (a2,d0.w*4),d1
        move.l  (a0)+,d0
        beq.s   .dark2
        add.l   (a2,d0.w*4),d1
        swap    d0
        add.l   (a2,d0.w*4),d1
.dark2: add.l   d4,d1
        move.l  a3,a4
        add.w   d2,a4
        move.l  (a4)+,a5
        move.l  (a4)+,a6
        move.l  (a4),a4
        move.w  d1,d0
        and.w   d5,d0
        move.w  (a5,d0.w*8),d2
        move.l  d1,d0
        lsr.l   #8,d0
        and.w   d6,d0
        or.w    (a6,d0.w*2),d2
        swap    d1
        and.w   d7,d1
        or.w    (a4,d1.w),d2
        move.w  d2,(a1)+
        swap    d5
        subq.w  #1,d5
        bmi.s   .end
        swap    d5
        bra     .px
.end:   rts

; Piece D6 of line D7: what it has of the sun at time sun_at of the sixteen, and at the next
resun:  movem.l d0-d3/a0-a3,-(sp)
        move.w  d7,d2
        mulu.w  #SW,d2
        move.w  d6,d0
        lsl.w   #4,d0
        ext.l   d0
        add.l   d0,d2                           ; D2: its first pixel
        move.w  sun_at,d1
        lsr.w   #1,d1
        lea     scene+VI_SUN,a0
        move.l  (a0,d1.w*4),a1
        add.l   #scene,a1
        add.l   d2,a1
        move.l  d2,d0
        mulu.l  #CE_SIZE,d0
        lea     cells+CE_SUN,a3
        add.l   d0,a3
        moveq   #15,d3
        moveq   #0,d0
        btst    #0,sun_at+1
        bne.s   .two
.one:   move.b  (a1)+,d0                        ; both in the one byte
        move.w  d0,(a3)
        lea     CE_SIZE(a3),a3
        dbf     d3,.one
        bra.s   .done
.two:   move.l  4(a0,d1.w*4),a2                 ; or the end of one and the beginning of the next
        add.l   #scene,a2
        add.l   d2,a2
        moveq   #0,d1
.px:    move.b  (a1)+,d0
        lsl.b   #4,d0
        move.b  (a2)+,d1
        lsr.b   #4,d1
        or.b    d1,d0
        move.w  d0,(a3)
        lea     CE_SIZE(a3),a3
        dbf     d3,.px
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; What of base is shown again: from D0, D1, D2 wide, D3 high
put_back:
        lea     BLT,a2
.busy:  btst    #0,BLT_CMD+3(a2)
        bne.s   .busy
        and.l   #$FFFF,d0
        mulu.w  #SW,d1
        add.l   d0,d1
        add.l   d1,d1
        move.l  d1,d0
        add.l   #base,d0
        move.l  d0,BLT_SRC(a2)
        add.l   #pic,d1
        move.l  d1,BLT_DST(a2)
        move.l  #SW*2,BLT_SRC_STRIDE(a2)
        move.l  #SW*2,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.l   BLT_SRC_W(a2)
        move.w  #BLT_RGB565,BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        rts

; --- Who lives there ----------------------------------------------------------------------------------------------

; Where everybody is at now_sec, from their lines
people: fmove.d now_sec,fp0                     ; the minute
        fdiv.s  #60.0,fp0
        fintrz.x fp0,fp0
        fmove.l fp0,d0
        move.w  d0,minute
        lea     persons,a5
        moveq   #0,d7
.each:  move.w  d7,-(sp)
        clr.w   PE_HERE(a5)
        clr.w   PE_INSIDE(a5)
        clr.w   PE_SUNK(a5)
        move.w  #-1,PE_PLACE(a5)
        tst.w   PE_FOLLOWS(a5)
        bne.s   .next                           ; (they come after the others)
        tst.w   PE_LINES(a5)
        beq.s   .next
        bsr     whereabouts
.next:  move.w  (sp)+,d7
        lea     PE_BYTES(a5),a5
        addq.w  #1,d7
        cmp.w   #ENGINE,d7
        bne.s   .each
        lea     persons,a5
        moveq   #0,d7
.after: move.w  PE_FOLLOWS(a5),d0
        beq.s   .not
        move.w  d7,-(sp)
        bsr     follow
        move.w  (sp)+,d7
.not:   lea     PE_BYTES(a5),a5
        addq.w  #1,d7
        cmp.w   #ENGINE,d7
        bne.s   .after
        rts

PACE            equ     17                      ; units a second: a little faster than one really goes

; Somebody (A5): which line they are at, and where that is
whereabouts:
        move.l  PE_FIRST(a5),a0
        move.w  PE_LINES(a5),d6
        move.w  minute,d5
        move.w  d6,d0                           ; the last line that has begun; before the first of them: yesterday's last
        subq.w  #1,d0
        moveq   #0,d1
        move.l  a0,a1
.look:  cmp.w   EN_TIME(a1),d5
        blo.s   .found
        move.w  d1,d0
        lea     EN_SIZE(a1),a1
        addq.w  #1,d1
        cmp.w   d6,d1
        bne.s   .look
        move.w  d6,d0
        subq.w  #1,d0
.found: move.w  d0,d2
        mulu.w  #EN_SIZE,d2
        lea     (a0,d2.l),a1                    ; A1: that line
        move.l  a1,PE_LINE(a5)
        subq.w  #1,d0                           ; and the one before it: from where they come
        bpl.s   .before
        move.w  d6,d0
        subq.w  #1,d0
.before: mulu.w #EN_SIZE,d0
        lea     (a0,d0.l),a2
        fmove.w EN_TIME(a1),fp1                 ; FP1: seconds since it began
        fmul.s  #-60.0,fp1
        fadd.d  now_sec,fp1
        ftst.x  fp1
        fbge    .today
        fadd.s  #86400.0,fp1
.today: move.w  EN_PLACE(a2),d1                 ; are they still on their way?
        move.w  EN_PLACE(a1),d2
        cmp.w   d1,d2
        beq     .there
        move.w  places,d3
        move.w  d1,d4
        mulu.w  d3,d4
        add.w   d2,d4
        ext.l   d4
        move.l  scene+VI_LONG,a3
        add.l   #scene,a3
        move.w  (a3,d4.l*2),d0
        fmove.w d0,fp2
        fdiv.s  #17.0,fp2                       ; FP2: how long that takes them
        fcmp.x  fp2,fp1
        fbge    .came
        fmul.s  #17.0,fp1                       ; FP1: how far they have come
        ; from place to place, till it is between two of them
.leg:   move.w  d1,d4
        mulu.w  d3,d4
        add.w   d2,d4
        ext.l   d4
        move.l  scene+VI_NEXT,a4
        add.l   #scene,a4
        moveq   #0,d5
        move.b  (a4,d4.l),d5                    ; D5: the next
        move.w  d1,d4
        mulu.w  d3,d4
        add.w   d5,d4
        ext.l   d4
        fmove.w (a3,d4.l*2),fp2                 ; how far that is
        fcmp.x  fp2,fp1
        fblt    .on
        fsub.x  fp2,fp1
        move.w  d5,d1
        cmp.w   d2,d1
        bne.s   .leg
        bra     .there
.on:    fmove.x fp1,fp3                         ; (which step it is)
        fmul.s  #0.42,fp3
        fmove.l fp3,d0
        and.w   #3,d0
        addq.w  #1,d0
        move.w  d0,PE_FRAME(a5)
        fdiv.x  fp2,fp1
        move.w  d1,d0
        bsr     place_at                        ; → FP4, FP5, FP6
        fmove.x fp4,fp0
        fmove.x fp5,fp2
        fmove.x fp6,fp3
        move.w  d5,d0
        bsr     place_at
        fsub.x  fp0,fp4
        fsub.x  fp2,fp5
        fsub.x  fp3,fp6
        fmove.w fp4,d0
        fmove.w fp5,d1
        bsr     eighth
        move.w  d0,PE_WAY(a5)
        fmul.x  fp1,fp4
        fmul.x  fp1,fp5
        fmul.x  fp1,fp6
        fadd.x  fp0,fp4
        fadd.x  fp2,fp5
        fadd.x  fp3,fp6
        move.w  #1,PE_HERE(a5)
        cmp.w   #HOW_GONE,EN_HOW(a2)            ; (out of nowhere, into nowhere: they walk there all the same)
        bra     stand_at
.came:  fsub.x  fp2,fp1
.there: ; they are there, FP1 seconds: what do they do?
        move.w  EN_PLACE(a1),d0
        move.w  d0,PE_PLACE(a5)
        clr.w   PE_FRAME(a5)
        move.w  EN_HOW(a1),d1
        cmp.w   #HOW_IN,d1
        beq     .inside
        cmp.w   #HOW_SLEEP,d1
        beq     .gone
        cmp.w   #HOW_GONE,d1
        beq     .gone
        move.w  #1,PE_HERE(a5)
        move.w  d1,-(sp)
        bsr     place_at
        move.w  (sp)+,d1
        moveq   #0,d0                           ; (each a little beside the others)
        move.w  4(sp),d0                        ; who it is
        lea     beside,a3
        fadd.w  (a3,d0.w*4),fp4
        fadd.w  2(a3,d0.w*4),fp5
        fmove.w d0,fp7
        fmul.s  #1.7,fp7                        ; FP7: their own beat
        cmp.w   #HOW_SKATES,d1
        beq     .skates
        cmp.w   #HOW_SWIMS,d1
        beq     .swims
        cmp.w   #HOW_STROLLS,d1
        beq.s   .strolls
        cmp.w   #HOW_PLAYS,d1
        beq     .plays
        moveq   #6,d2                           ; they stand, looking at us, or now and then elsewhere
        fmove.x fp1,fp0
        fmul.s  #0.11,fp0
        fadd.x  fp7,fp0
        fmove.l fp0,d0
        and.w   #7,d0
        lea     glances,a3
        move.b  (a3,d0.w),d2
        move.w  d2,PE_WAY(a5)
        cmp.w   #HOW_WORKS,d1
        bne     stand_at
        fmul.s  #1.7,fp1
        fmove.l fp1,d0
        and.w   #1,d0
        addq.w  #5,d0
        move.w  d0,PE_FRAME(a5)
        bra     stand_at
.inside: move.w #1,PE_INSIDE(a5)
.gone:  rts
.strolls: ; to and fro and round about, slowly
        fmove.s #0.050,fp2
        fmove.s #30.0,fp3
        bra.s   .round
.plays: fmove.s #0.21,fp2
        fmove.s #26.0,fp3
.round: fmul.x  fp2,fp1
        fadd.x  fp7,fp1
        fsin.x  fp1,fp0
        fmul.x  fp3,fp0
        fcos.x  fp1,fp2                         ; (which way they go: how it changes)
        fmul.x  fp3,fp2
        fadd.x  fp0,fp4
        fmul.s  #0.7,fp1
        fadd.s  #1.1,fp1
        fcos.x  fp1,fp0
        fmul.x  fp3,fp0
        fmul.s  #0.6,fp0
        fadd.x  fp0,fp5
        fsin.x  fp1,fp0
        fmul.x  fp3,fp0
        fmul.s  #-0.42,fp0
        fmul.s  #64.0,fp2
        fmul.s  #64.0,fp0
        fmove.w fp2,d0
        fmove.w fp0,d1
        bsr     eighth
        move.w  d0,PE_WAY(a5)
        fmul.x  fp3,fp1
        fmul.s  #0.62,fp1
        fmove.l fp1,d0
        and.w   #3,d0
        addq.w  #1,d0
        move.w  d0,PE_FRAME(a5)
        bra     stand_at
.swims: fmul.s  #0.045,fp1                      ; the same in the water, but slowly; the duck on it, the others in it
        cmp.w   #DUCK,d0
        beq.s   .eight
        move.w  #1,PE_SUNK(a5)
        bra.s   .eight
.skates: ; an eight on the ice, each their own
        fmul.s  #0.17,fp1
.eight:
        fadd.x  fp7,fp1
        fmove.s #96.0,fp5
        fmove.s #-178.0,fp4
        cmp.w   #HOW_SWIMS,EN_HOW(a1)           ; (there is a boat then)
        bne.s   .wide
        fmove.s #72.0,fp5
        fmove.s #-186.0,fp4
.wide:  fsin.x  fp1,fp0
        fmul.x  fp5,fp0
        fcos.x  fp1,fp2
        fmul.x  fp5,fp2
        fadd.x  fp0,fp4
        fadd.x  fp1,fp1
        fsin.x  fp1,fp0
        fmul.s  #26.0,fp0
        fcos.x  fp1,fp3
        fmul.s  #52.0,fp3
        fmove.s #-48.0,fp5
        fadd.x  fp0,fp5
        fmove.s #-6.0,fp6
        fmul.s  #32.0,fp2
        fmul.s  #32.0,fp3
        fmove.w fp2,d0
        fmove.w fp3,d1
        bsr     eighth
        move.w  d0,PE_WAY(a5)
        fmul.s  #1.6,fp1                        ; (long steps)
        fmove.l fp1,d0
        and.w   #1,d0
        add.w   d0,d0
        addq.w  #1,d0
        move.w  d0,PE_FRAME(a5)
        bra     stand_at

; The dog: a little behind the one it follows, and beside; when they are indoors so is it
follow: subq.w  #1,d0
        mulu.w  #PE_BYTES,d0
        lea     persons,a4
        add.l   d0,a4
        move.l  PE_LINE(a4),PE_LINE(a5)
        move.w  PE_SUNK(a4),d0
        add.w   d0,d0
        move.w  d0,PE_SUNK(a5)
        move.w  PE_HERE(a4),PE_HERE(a5)
        bne.s   .here
        rts
.here:  move.w  PE_WAY(a4),d0
        move.w  d0,PE_WAY(a5)
        lea     behind,a3
        fmove.s PE_X(a4),fp4
        fadd.w  (a3,d0.w*4),fp4
        fmove.s PE_Y(a4),fp5
        fadd.w  2(a3,d0.w*4),fp5
        fmove.s PE_Z(a4),fp6
        move.w  PE_FRAME(a4),d0
        cmp.w   #1,d0
        blo.s   .sits
        cmp.w   #4,d0
        bls.s   .walks
.sits:  move.w  frame,d0                        ; (it wags its tail)
        lsr.w   #4,d0
        and.w   #1,d0
        addq.w  #5,d0
.walks: move.w  d0,PE_FRAME(a5)

; Somebody at FP4, FP5, FP6: there, and where that is on the screen
stand_at:
        fmove.s fp4,PE_X(a5)
        fmove.s fp5,PE_Y(a5)
        fmove.s fp6,PE_Z(a5)
seen_at:
        fadd.s  #700.0,fp5
        fsub.s  #232.0,fp6
        fmove.x fp5,fp0
        fmul.s  #0.990766,fp0
        fmove.x fp6,fp1
        fmul.s  #0.135581,fp1
        fsub.x  fp1,fp0                         ; FP0: how far
        fmul.s  #0.135581,fp5
        fmul.s  #0.990766,fp6
        fadd.x  fp6,fp5                         ; FP5: how high
        fmove.s #640.0,fp1
        fdiv.x  fp0,fp1                         ; FP1: pixels a unit
        fmul.x  fp1,fp4
        fadd.s  #320.0,fp4
        fmove.l fp4,d0
        move.w  d0,PE_SX(a5)
        fmul.x  fp1,fp5
        fneg.x  fp5,fp5
        fadd.s  #180.0,fp5
        fmove.l fp5,d0
        move.w  d0,PE_SY(a5)
        fsub.s  #380.0,fp0
        fmul.s  #0.2,fp0
        fmove.l fp0,d0
        move.w  d0,PE_FAR(a5)
        moveq   #0,d0
        fcmp.s  #0.92,fp1
        fbge    .sized
        moveq   #1,d0
        fcmp.s  #0.77,fp1
        fbge    .sized
        moveq   #2,d0
        fcmp.s  #0.64,fp1
        fbge    .sized
        moveq   #3,d0
        fcmp.s  #0.53,fp1
        fbge    .sized
        moveq   #4,d0
.sized: move.w  d0,PE_SIZE(a5)
        rts

; Place D0 → FP4, FP5, FP6 = where it is. Changes A4, D4
place_at:
        move.w  d0,d4
        mulu.w  #PL_SIZE,d4
        move.l  scene+VI_PLACES,a4
        add.l   #scene+2+12,a4
        add.l   d4,a4
        fmove.w (a4)+,fp4
        fmove.w (a4)+,fp5
        fmove.w (a4),fp6
        rts

; D0, D1 = a way along x and into the picture → D0 = which eighth: 0 right, 2 away, 4 left, 6 to us
eighth: moveq   #0,d3
        tst.w   d1
        bpl.s   .up
        neg.w   d1
        moveq   #1,d3
.up:    move.w  d0,d4
        bpl.s   .right
        neg.w   d4
.right: ext.l   d1
        ext.l   d4
        move.l  d1,-(sp)
        lsl.l   #2,d1
        add.l   (sp),d1
        lsr.l   #1,d1
        cmp.l   d4,d1
        blt.s   .side
        move.l  (sp),d1
        move.l  d4,-(sp)
        lsl.l   #2,d4
        add.l   (sp)+,d4
        lsr.l   #1,d4
        cmp.l   d1,d4
        blt.s   .ahead
        addq.l  #4,sp
        moveq   #1,d1
        tst.w   d0
        bpl.s   .turned
        moveq   #3,d1
        bra.s   .turned
.side:  addq.l  #4,sp
        moveq   #0,d1
        tst.w   d0
        bpl.s   .turned
        moveq   #4,d1
        bra.s   .turned
.ahead: addq.l  #4,sp
        moveq   #2,d1
.turned: tst.w  d3
        beq.s   .away
        neg.w   d1
        and.w   #7,d1
.away:  move.w  d1,d0
        rts

; --- The train ---------------------------------------------------------------------------------------------------

; It comes, slows down, stands 45 seconds by the platform, and goes on: where it is from the time since it came
STOP_X          equ     -160
train:  lea     persons+(ENGINE*PE_BYTES),a5
        moveq   #TRAIN-1,d0
        move.l  a5,a0
.none:  clr.w   PE_HERE(a0)
        lea     PE_BYTES(a0),a0
        dbf     d0,.none
        clr.w   train_here
        lea     trains,a1
        move.w  trains_n,d7
        beq     .rts
        subq.w  #1,d7
.look:  fmove.w EN_TIME(a1),fp1
        fmul.s  #-60.0,fp1
        fadd.d  now_sec,fp1
        fcmp.s  #0.0,fp1
        fblt    .not
        fcmp.s  #110.0,fp1
        fblt    .comes
.not:   lea     EN_SIZE(a1),a1
        dbf     d7,.look
.rts:   rts
.comes: move.l  a1,PE_LINE(a5)
        move.w  #1,train_here
        ; FP1 seconds → FP2 = how far from where it stops: 85 units a second; it slows down over 602
        fmove.s fp1,train_time
        fcmp.s  #7.0,fp1
        fbge    .slows
        fmove.x fp1,fp2
        fmul.s  #85.0,fp2
        fsub.s  #1197.5,fp2                     ; (7 x 85 + 602.5)
        bra     .is
.slows: fsub.s  #7.0,fp1
        fcmp.s  #14.1667,fp1
        fbge    .stands
        fsub.s  #14.1667,fp1                    ; - 3 t t, t to go
        fmove.x fp1,fp2
        fmul.x  fp1,fp2
        fmul.s  #-3.0,fp2
        bra.s   .is
.stands: fsub.s #59.1667,fp1
        fmove.s #0.0,fp2
        ftst.x  fp1
        fblt    .is
        fcmp.s  #14.1667,fp1
        fbge    .off
        fmove.x fp1,fp2
        fmul.x  fp1,fp2
        fmul.s  #3.0,fp2
        bra.s   .is
.off:   fsub.s  #14.1667,fp1
        fmove.x fp1,fp2
        fmul.s  #85.0,fp2
        fadd.s  #602.1,fp2
.is:    moveq   #0,d6                           ; east, or west
        cmp.w   #1,EN_PLACE(a1)
        bne.s   .east
        moveq   #4,d6
        fneg.x  fp2,fp2
.east:  fadd.s  #-160.0,fp2                     ; (STOP_X)
        moveq   #TRAIN-1,d7
        fmove.s #63.0,fp3
        tst.w   d6
        bne.s   .cars
        fneg.x  fp3,fp3
.cars:  fmove.x fp2,fp4
        fmove.s #660.0,fp5
        fmove.s #152.5,fp6
        fcmp.s  #1050.0,fp4
        fbgt    .gone
        fcmp.s  #-1050.0,fp4
        fblt    .gone
        move.w  #1,PE_HERE(a5)
        move.w  d6,PE_WAY(a5)
        clr.w   PE_FRAME(a5)
        bsr     stand_at
        move.w  #4,PE_SIZE(a5)
.gone:  fadd.x  fp3,fp2
        lea     PE_BYTES(a5),a5
        dbf     d7,.cars
        rts

; --- People drawn ------------------------------------------------------------------------------------------------------

; The village again where they were
clear_people:
        lea     persons,a5
        moveq   #ACTORS-1,d7
.each:  movem.w PE_BOX(a5),d0-d3
        tst.w   d3
        beq.s   .next
        clr.w   PE_BOX+6(a5)
        sub.w   d0,d2
        sub.w   d1,d3
        bsr     put_back
.next:  lea     PE_BYTES(a5),a5
        dbf     d7,.each
wait_blitter:
        btst    #0,BLT+BLT_CMD+3
        bne.s   wait_blitter
        rts

; Those that are to be seen, the farthest first
draw_people:
        move.w  tones_more,toned
        clr.w   tones_more
        addq.w  #2,toned
        bsr     wait_blitter
        lea     order,a0
        moveq   #0,d6                           ; how many
        lea     persons,a5
        moveq   #ACTORS-1,d7
.in:    tst.w   PE_HERE(a5)
        beq.s   .not
        move.w  PE_FAR(a5),d0
        move.w  d6,d1                           ; its place among them
        lea     order,a1
        lea     (a1,d1.w*4),a1
.place: tst.w   d1
        beq.s   .here
        move.l  -4(a1),a2
        cmp.w   PE_FAR(a2),d0
        ble.s   .here
        move.l  a2,(a1)
        subq.l  #4,a1
        subq.w  #1,d1
        bra.s   .place
.here:  move.l  a5,(a1)
        addq.w  #1,d6
.not:   lea     PE_BYTES(a5),a5
        dbf     d7,.in
        move.w  d6,shown
        beq.s   .rts
        lea     order,a4
        subq.w  #1,d6
.draw:  move.l  (a4)+,a5
        movem.l d6/a4,-(sp)
        bsr     draw_one
        movem.l (sp)+,d6/a4
        dbf     d6,.draw
.rts:   rts

draw_one:
        ; the light where their feet are: now and then
        move.w  PE_SX(a5),d0
        cmp.w   #2,d0
        blt.s   .drawn
        cmp.w   #SW-2,d0
        bge.s   .drawn
        move.w  frame,d0
        sub.w   PE_TONED(a5),d0
        cmp.w   #12,d0
        blo.s   .drawn
        tst.w   toned                           ; (not more than two each frame, but all of them in a new season)
        beq.s   .drawn
        subq.w  #1,toned
        move.w  frame,PE_TONED(a5)
        bsr     tone_one
.drawn: ; its picture
        move.l  a5,d0
        sub.l   #persons,d0
        divu.w  #PE_BYTES,d0                    ; who
        cmp.w   #ENGINE,d0
        bls.s   .who
        moveq   #ENGINE+1,d0                    ; (all the carriages are the same)
.who:   mulu.w  #SIZES*WAYS*FRAMES,d0
        move.w  PE_SIZE(a5),d1
        mulu.w  #WAYS*FRAMES,d1
        add.l   d1,d0
        move.w  PE_WAY(a5),d1
        mulu.w  #FRAMES,d1
        add.l   d1,d0
        moveq   #0,d1
        move.w  PE_FRAME(a5),d1
        add.l   d1,d0
        lea     folk+FO_NAMES+(PEOPLE*12),a0
        move.l  (a0,d0.l*4),a0
        add.l   #folk,a0
        move.l  a0,PE_PIECE(a5)
        movem.w (a0)+,d2-d5                     ; wide, high, the feet in it
        tst.w   PE_SUNK(a5)                     ; in the water: lower, and what is under it is not seen
        beq.s   .dry
        move.w  PE_SIZE(a5),d0
        lea     sunk_by,a1
        moveq   #0,d1
        move.b  (a1,d0.w),d1
        cmp.w   #2,PE_SUNK(a5)
        bne.s   .deep
        lsr.w   #1,d1
.deep:  sub.w   d1,d5
        move.w  d5,d3
        addq.w  #1,d3
.dry:
        move.w  PE_SX(a5),d0
        sub.w   d4,d0
        move.w  PE_SY(a5),d1
        sub.w   d5,d1
        move.w  d0,d4                           ; D0 – D3: from, to, inside the screen
        move.w  d1,d5
        add.w   d0,d2
        add.w   d1,d3
        tst.w   d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.w   #SW,d2
        ble.s   .x1
        move.w  #SW,d2
.x1:    tst.w   d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    cmp.w   #SH,d3
        ble.s   .y1
        move.w  #SH,d3
.y1:    cmp.w   d0,d2
        ble     .none
        cmp.w   d1,d3
        ble     .none
        movem.w d0-d3,PE_BOX(a5)
        move.l  PE_PIECE(a5),a1
        moveq   #0,d6
        move.w  (a1),d6                         ; D6: a row of the picture
        move.w  d1,d7                           ; A0: its first pixel that is seen
        sub.w   d5,d7
        mulu.w  d6,d7
        add.l   d7,a0
        move.w  d0,d7
        sub.w   d4,d7
        ext.l   d7
        add.l   d7,a0
        sub.w   d0,d2                           ; D2, D3: how many across, down
        sub.w   d1,d3
        sub.w   d2,d6                           ; (from the end of a row to the next)
        mulu.w  #SW,d1
        ext.l   d0
        add.l   d0,d1
        lea     pic,a1
        add.l   d1,a1
        add.l   d1,a1
        move.l  scene+VI_FAR,a2
        add.l   #scene,a2
        add.l   d1,a2
        lea     PE_TONES(a5),a3
        move.w  PE_FAR(a5),d5
        subq.w  #1,d5                           ; (the snow just before their feet is not over them)
        moveq   #0,d4
        subq.w  #1,d3
.row:   move.w  d2,d7
        subq.w  #1,d7
.px:    move.b  (a0)+,d4
        beq.s   .skip
        cmp.b   (a2),d5
        bhi.s   .skip
        move.w  (a3,d4.w*2),(a1)
.skip:  addq.l  #2,a1
        addq.l  #1,a2
        dbf     d7,.px
        add.l   d6,a0
        move.w  #SW,d7
        sub.w   d2,d7
        ext.l   d7
        add.l   d7,a2
        add.l   d7,a1
        add.l   d7,a1
        dbf     d3,.row
.none:  rts

; Somebody's 256 colours in the light at their feet: 64, each four times as lit
tone_one:
        movem.l d0-d7/a0-a4,-(sp)
        move.w  PE_SY(a5),d1
        subq.w  #1,d1
        bpl.s   .top
        moveq   #0,d1
.top:   cmp.w   #SH-1,d1
        bls.s   .foot
        move.w  #SH-1,d1
.foot:  mulu.w  #SW,d1
        moveq   #0,d0
        move.w  PE_SX(a5),d0
        add.l   d0,d1
        mulu.l  #CE_SIZE,d1
        lea     cells,a0
        add.l   d1,a0
        lea     lights,a2
        move.w  CE_SUN(a0),d0
        move.l  (a2,d0.w*4),d1
        add.l   ((LI_SKY+27)*4)(a2),d1
        move.w  CE_LAMPS(a0),d0
        add.l   (a2,d0.w*4),d1
        move.w  CE_LAMPS+2(a0),d0
        add.l   (a2,d0.w*4),d1                  ; D1: the light, as everywhere
        lea     folk+FO_COLOURS+4,a0
        lea     PE_TONES+8(a5),a1
        moveq   #61,d7
.colour: moveq  #0,d2
        move.b  (a0)+,d2                        ; its red, green, blue
        moveq   #0,d3
        move.b  (a0)+,d3
        moveq   #0,d4
        move.b  (a0)+,d4
        addq.l  #1,a0
        lea     how_lit,a3
        moveq   #3,d6
.lit:   move.l  d1,d0                           ; red
        moveq   #21,d5
        lsr.l   d5,d0
        mulu.w  (a3),d0
        lsr.l   #8,d0
        and.w   #$03FC,d0
        lsl.w   #5,d0
        lea     tone_r,a4
        add.w   d0,a4
        move.w  (a4,d2.w*2),d5
        move.l  d1,d0                           ; green
        lsr.l   #8,d0
        lsr.l   #2,d0
        and.w   #$03FF,d0
        mulu.w  (a3),d0
        lsr.l   #8,d0
        and.w   #$03FC,d0
        lsl.w   #3,d0
        move.w  d3,-(sp)
        and.w   #15,d3
        add.w   d3,d3
        add.w   d3,d0
        move.w  (sp),d3
        lsr.w   #4,d3
        lsl.w   #8,d3
        lsl.w   #5,d3
        add.w   d3,d0
        lea     tone_g,a4
        or.w    (a4,d0.w),d5
        move.w  (sp)+,d3
        move.w  d1,d0                           ; blue
        and.w   #$03FF,d0
        mulu.w  (a3)+,d0
        lsr.l   #8,d0
        and.w   #$03FC,d0
        lsl.w   #3,d0
        move.w  d4,-(sp)
        and.w   #15,d4
        add.w   d4,d4
        add.w   d4,d0
        move.w  (sp),d4
        lsr.w   #4,d4
        lsl.w   #8,d4
        lsl.w   #5,d4
        add.w   d4,d0
        lea     tone_b,a4
        or.w    (a4,d0.w),d5
        move.w  (sp)+,d4
        move.w  d5,(a1)+
        dbf     d6,.lit
        dbf     d7,.colour
        moveq   #3,d6                           ; what shines: always
.shine: move.w  #$FF14,(a1)+
        dbf     d6,.shine
        movem.l (sp)+,d0-d7/a0-a4
        rts

; --- The files -------------------------------------------------------------------------------------------------------

; Where things are in them that are looked for by name
find_parts:
        move.l  scene+VI_PLACES,a0
        add.l   #scene,a0
        move.w  (a0)+,places
        ; which light is in which place's house
        lea     house_of,a2
        move.w  places,d7
        subq.w  #1,d7
.place: move.l  a0,a1
        move.l  scene+VI_LIGHTS,a3
        add.l   #scene+2,a3
        bsr     find_name                       ; → D0
        move.b  d0,(a2)+
        lea     PL_SIZE(a0),a0
        dbf     d7,.place
        lea     word_tree,a1
        move.l  scene+VI_LIGHTS,a3
        add.l   #scene+2,a3
        bsr     find_name
        move.w  d0,light_tree
        rts
; The name [A1] among those from A3 on, twelve letters each, their number before them → D0 = which, or 0
find_name:
        movem.l d1-d3/a1-a4,-(sp)
        move.w  -2(a3),d1
        moveq   #0,d0
.each:  move.l  a1,a2
        move.l  a3,a4
        moveq   #11,d2
.letter: move.b (a2)+,d3
        cmp.b   (a4)+,d3
        bne.s   .not
        tst.b   d3
        beq.s   .is
        dbf     d2,.letter
.is:    movem.l (sp)+,d1-d3/a1-a4
        rts
.not:   lea     12(a3),a3
        addq.w  #1,d0
        cmp.w   d1,d0
        blo.s   .each
        moveq   #0,d0
        bra.s   .is

; village.txt: everybody's names, and how far north it all is; then the season's: their days, the trains, the houses
read_village:
        move.l  today,read_today                ; (read for this day: its own days in the files, if any)
        clr.w   has_days
        clr.w   day_hit
        clr.w   days_n
        lea     persons,a5                      ; nobody does anything yet
        moveq   #ENGINE-1,d0
.nobody: clr.l  PE_NAME(a5)
        clr.l   PE_IS(a5)
        clr.w   PE_LINES(a5)
        clr.w   PE_FOLLOWS(a5)
        move.l  #entries,PE_LINE(a5)
        lea     PE_BYTES(a5),a5
        dbf     d0,.nobody
        lea     houses,a0
        moveq   #127,d0
.empties: clr.l (a0)+
        dbf     d0,.empties
        clr.w   trains_n
        fmove.s #59.0,fp0
        lea     entries,a6                      ; A6: where the next line goes
        lea     village,a0
        bsr.s   .text0
        lea     season_text,a0
        bsr.s   .text0
        fmul.s  #0.01745329,fp0
        fsin.x  fp0,fp1
        fmove.s fp1,lat_sin
        fcos.x  fp0,fp2
        fmove.s fp2,lat_cos
        fdiv.x  fp2,fp1
        fmove.s fp1,lat_tan
        rts
.text0: sub.l   a5,a5                           ; A5: who it is about; D7: what (0 nothing, 1 somebody, 2 the train, 3 the village, 4 a house)
        moveq   #0,d7
.line:  bsr     .to_text
        move.b  (a0),d0
        beq     .done
        cmp.b   #'#',d0
        beq     .past
        cmp.b   #'[',d0
        bne     .what
        addq.l  #1,a0                           ; [whom]
        bsr     .word                           ; → word_now, up to ]
        bsr     .on_day                         ; [whom on a day]: day_ok, whether it is today
        lea     word_now,a1
        moveq   #2,d7
        lea     word_train,a2
        bsr     same_word
        beq     .past
        moveq   #3,d7
        lea     word_village,a2
        bsr     same_word
        beq     .past
        lea     folk+FO_NAMES,a3
        moveq   #0,d0
.who:   move.l  a3,a2
        bsr     same_word
        beq.s   .somebody
        lea     12(a3),a3
        addq.w  #1,d0
        cmp.w   #ENGINE,d0
        bne.s   .who
        moveq   #4,d7                           ; a house: which of the things that have names
        tst.w   day_ok
        beq     .notday
        move.l  scene+VI_CALLED,a3
        add.l   #scene+2,a3
        bsr     find_name
        lea     houses,a5
        lsl.w   #3,d0
        add.w   d0,a5
        bra     .past
.somebody: moveq #1,d7
        tst.w   day_ok
        beq     .notday
        mulu.w  #PE_BYTES,d0
        lea     persons,a5
        add.l   d0,a5
        move.l  a6,PE_FIRST(a5)
        clr.w   PE_LINES(a5)
        bra     .past
.what:  cmp.b   #'0',d0
        blo     .key
        cmp.b   #'9',d0
        bhi     .key
        ; hh.mm where how : what is said
        bsr     .number
        mulu.w  #60,d1
        move.w  d1,d2
        addq.l  #1,a0
        bsr     .number
        add.w   d1,d2
        move.w  d2,EN_TIME(a6)
        bsr     .word
        cmp.w   #2,d7
        beq     .rails
        cmp.w   #1,d7
        bne     .past
        lea     word_now,a1
        move.l  scene+VI_PLACES,a3              ; (the places: 18 apart, not 12)
        add.l   #scene+2,a3
        moveq   #0,d0
.where: move.l  a3,a2
        bsr     same_word
        beq.s   .there
        lea     PL_SIZE(a3),a3
        addq.w  #1,d0
        cmp.w   places,d0
        bne.s   .where
        moveq   #0,d0
.there: move.w  d0,EN_PLACE(a6)
        bsr     .word
        lea     word_now,a1
        lea     hows,a3
        moveq   #0,d0
.how:   move.l  a3,a2
        bsr     same_word
        beq.s   .done1
        addq.l  #8,a3
        addq.w  #1,d0
        cmp.w   #9,d0
        bne.s   .how
        moveq   #HOW_STANDS,d0
.done1: move.w  d0,EN_HOW(a6)
        clr.w   EN_LIGHT(a6)                    ; a word after it: what they carry (stands candles)
        move.l  a0,-(sp)
.lspace: cmp.b  #' ',(a0)
        bne.s   .lpeek
        addq.l  #1,a0
        bra.s   .lspace
.lpeek: cmp.b   #':',(a0)
        beq.s   .unlit
        bsr     .word
        lea     word_now,a1
        lea     carry_words,a3
        moveq   #1,d0
.lword: tst.b   (a3)
        beq.s   .unlit
        move.l  a3,a2
        bsr     same_word
        beq.s   .carries
        addq.l  #8,a3
        addq.w  #1,d0
        bra.s   .lword
.carries:
        move.w  d0,EN_LIGHT(a6)
.unlit: move.l  (sp)+,a0
        bsr     .colon
        move.l  a0,EN_TEXT(a6)
        lea     EN_SIZE(a6),a6
        addq.w  #1,PE_LINES(a5)
        bra     .past
.rails: lea     word_now,a1                     ; the train: when, and which way
        lea     word_west,a2
        bsr     same_word
        seq     d0
        and.w   #1,d0
        move.w  trains_n,d1
        cmp.w   #TRAINS,d1
        bhs     .past
        addq.w  #1,trains_n
        mulu.w  #EN_SIZE,d1
        lea     trains,a1
        add.w   d1,a1
        move.w  EN_TIME(a6),EN_TIME(a1)
        move.w  d0,EN_PLACE(a1)
        bsr     .colon
        move.l  a0,EN_TEXT(a1)
        bra     .past
.key:   bsr     .word                           ; something = something
        bsr     .colon
        lea     word_now,a1
        lea     word_name,a2
        bsr     same_word
        bne.s   .is
        cmp.w   #1,d7
        bne.s   .house
        move.l  a0,PE_NAME(a5)
        bra     .past
.house: cmp.w   #4,d7
        bne     .past
        move.l  a0,(a5)
        bra     .past
.is:    lea     word_is,a2
        bsr     same_word
        bne.s   .follows
        cmp.w   #1,d7
        bne.s   .house2
        move.l  a0,PE_IS(a5)
        bra     .past
.house2: cmp.w  #4,d7
        bne     .past
        move.l  a0,4(a5)
        bra     .past
.follows: lea   word_follows,a2
        bsr     same_word
        bne.s   .north
        cmp.w   #1,d7
        bne     .past
        bsr     .word
        lea     word_now,a1
        lea     folk+FO_NAMES,a3
        moveq   #0,d0
.whom:  move.l  a3,a2
        bsr     same_word
        beq.s   .him
        lea     12(a3),a3
        addq.w  #1,d0
        cmp.w   #ENGINE,d0
        bne.s   .whom
        bra     .past
.him:   addq.w  #1,d0
        move.w  d0,PE_FOLLOWS(a5)
        bra     .past
.north: lea     word_latitude,a2
        bsr     same_word
        bne     .past
        bsr     .number
        cmp.w   #66,d1                          ; (farther north there are days without a sun: not here)
        bls.s   .far
        moveq   #66,d1
.far:   fmove.w d1,fp0
.past:  move.b  (a0),d0                         ; the next line
        beq     .done
        addq.l  #1,a0
        cmp.b   #10,d0
        bne.s   .past
        bra     .line
.done:  rts
.notday: moveq  #0,d7                           ; another day's: its lines passed over
        bra     .past
; (" on 06-20", " on 2027-07-10" or " on midsummer" after a name in [ ]: whether that is today → day_ok; none: 1)
.on_day: move.w #1,day_ok
        bsr     .spaces
        cmp.b   #'o',(a0)
        bne.s   .any_day
        cmp.b   #'n',1(a0)
        bne.s   .any_day
        cmp.b   #' ',2(a0)
        bne.s   .any_day
        addq.l  #3,a0
        move.w  #1,has_days
        clr.w   day_ok
        bsr     .spaces
        move.b  (a0),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bls.s   .dated
        lea     word_midsummer,a1
.mid:   move.b  (a1)+,d0
        beq.s   .is_mid
        cmp.b   (a0)+,d0
        beq.s   .mid
.any_day: rts
.is_mid: moveq  #-1,d4                          ; (Midsummer Eve: month 0)
        moveq   #0,d2
        moveq   #0,d1
        bra.s   .spec
.dated: bsr     .number                         ; month-day, or year-month-day
        move.w  d1,d2
        moveq   #-1,d4
        cmp.b   #'-',(a0)+
        bne.s   .any_day
        bsr     .number
        cmp.b   #'-',(a0)
        bne.s   .spec
        addq.l  #1,a0
        move.w  d2,d4                           ; D4 the year
        move.w  d1,d2
        bsr     .number
.spec:  bsr     keep_day
        bsr     day_is_today
        tst.w   d0
        beq.s   .any_day
        move.w  #1,day_ok
        move.w  #1,day_hit
        rts
; (A0 past what is empty; to after the : or the =; a number → D1; a word → word_now)
.to_text: cmp.b #' ',(a0)
        beq.s   .empty
        cmp.b   #9,(a0)
        beq.s   .empty
        cmp.b   #10,(a0)
        beq.s   .empty
        cmp.b   #13,(a0)
        bne.s   .text
.empty: addq.l  #1,a0
        bra.s   .to_text
.text:  rts
.colon: move.b  (a0),d1
        beq.s   .text
        cmp.b   #10,d1
        beq.s   .text
        addq.l  #1,a0
        cmp.b   #':',d1
        beq.s   .spaces
        cmp.b   #'=',d1
        bne.s   .colon
.spaces: cmp.b  #' ',(a0)
        bne.s   .text
        addq.l  #1,a0
        bra.s   .spaces
.number: moveq  #0,d1
.digit: moveq   #0,d3
        move.b  (a0),d3
        sub.b   #'0',d3
        cmp.b   #9,d3
        bhi.s   .text
        mulu.w  #10,d1
        add.w   d3,d1
        addq.l  #1,a0
        bra.s   .digit
.word:  bsr     .spaces
        lea     word_now,a1
        moveq   #11,d3
.letter: move.b (a0),d1
        cmp.b   #32,d1
        bls.s   .maybe
.takes: cmp.b   #']',d1
        beq.s   .worded
        cmp.b   #':',d1
        beq.s   .worded
        cmp.b   #'=',d1
        beq.s   .worded
        move.b  d1,(a1)+
        addq.l  #1,a0
        dbf     d3,.letter
.worded: clr.b  (a1)
        rts
.maybe: cmp.b   #' ',d1                         ; (the houses' names may have a space in them: [the tree])
        bne.s   .worded
        cmp.b   #'t',word_now
        bne.s   .worded
        cmp.b   #'e',-1(a1)
        bne.s   .worded
        cmp.b   #'h',-2(a1)
        beq.s   .takes
        bra.s   .worded

; A day of its own (D4 its year or −1, D2 its month or 0 for Midsummer Eve, D1 its day) kept among those the files have
keep_day:
        movem.l d0/d3/a1,-(sp)
        lea     day_list,a1
        move.w  days_n,d0
        move.w  d0,d3
        bra.s   .test
.each:  cmp.w   (a1),d4
        bne.s   .next
        cmp.w   2(a1),d2
        bne.s   .next
        cmp.w   4(a1),d1
        beq.s   .done
.next:  addq.l  #6,a1
.test:  dbf     d0,.each
        cmp.w   #DAYS_MOST,d3
        bhs.s   .done
        move.w  d4,(a1)
        move.w  d2,2(a1)
        move.w  d1,4(a1)
        addq.w  #1,days_n
.done:  movem.l (sp)+,d0/d3/a1
        rts

; Is that day (D4, D2, D1 as for keep_day) today? → D0 1 if it is, 0 if not
day_is_today:
        moveq   #0,d0
        tst.w   d2
        bne.s   .date
        cmp.w   #6,month_is                     ; Midsummer Eve: the Friday from the 19th to the 25th of June
        bne.s   .no
        cmp.w   #19,day_is
        blo.s   .no
        cmp.w   #25,day_is
        bhi.s   .no
        cmp.w   #5,week_is
        bne.s   .no
        bra.s   .yes
.date:  cmp.w   month_is,d2
        bne.s   .no
        cmp.w   day_is,d1
        bne.s   .no
        tst.w   d4
        bmi.s   .yes
        cmp.w   year_is,d4
        bne.s   .no
.yes:   moveq   #1,d0
.no:    rts

; Has today a day of its own in the files? → D0 1 if it has
today_listed:
        movem.l d1-d4/a1,-(sp)
        lea     day_list,a1
        move.w  days_n,d3
        bra.s   .test
.each:  move.w  (a1)+,d4
        move.w  (a1)+,d2
        move.w  (a1)+,d1
        bsr     day_is_today
        tst.w   d0
        bne.s   .done
.test:  dbf     d3,.each
        moveq   #0,d0
.done:  movem.l (sp)+,d1-d4/a1
        rts

; Are the words at A1 and A2 (at most twelve letters) the same? Z set if they are
same_word:
        movem.l d0-d1/a1-a2,-(sp)
        moveq   #11,d1
.each:  move.b  (a1)+,d0
        cmp.b   (a2)+,d0
        bne.s   .rts
        tst.b   d0
        beq.s   .rts
        dbf     d1,.each
        moveq   #0,d0
.rts:   movem.l (sp)+,d0-d1/a1-a2
        rts

; What each of 64 lots of a colour makes of 256 lots of light: 1 - exp (- light x colour x 1.55), as bits of the picture's
; three parts, each in the order its look-up wants
make_tones:
        moveq   #0,d7                           ; the light
.light: moveq   #0,d6                           ; the colour
.colour: fmove.w d7,fp0
        fmul.w  d6,fp0
        fmul.s  #-0.000289157,fp0               ; (1.55 x 3 / 255.25 / 63)
        fetox.x fp0,fp0
        fneg.x  fp0,fp0
        fadd.s  #1.0,fp0
        fmove.x fp0,fp1
        fmul.s  #31.9,fp1
        fintrz.x fp1,fp1
        fmove.l fp1,d5                          ; 0 – 31
        fmul.s  #63.9,fp0
        fintrz.x fp0,fp0
        fmove.l fp0,d4                          ; 0 – 63
        lsl.w   #5,d4
        move.w  d7,d0                           ; red: by light, 64 colours in each
        lsl.l   #7,d0
        and.l   #$7F80,d0
        lea     tone_r,a0
        add.l   d0,a0
        move.w  d5,d1
        moveq   #11,d2
        lsl.w   d2,d1
        move.w  d1,(a0,d6.w*2)
        move.w  d6,d0                           ; green, blue: sixteen colours at a time, by light, then colour
        lsr.w   #4,d0
        lsl.w   #8,d0
        add.w   d7,d0
        and.l   #$FFFF,d0
        lsl.l   #4,d0
        move.w  d6,d1
        and.w   #15,d1
        add.w   d1,d0
        add.l   d0,d0
        lea     tone_g,a0
        move.w  d4,(a0,d0.l)
        lea     tone_b,a0
        move.w  d5,(a0,d0.l)
        addq.w  #1,d6
        cmp.w   #64,d6
        bne     .colour
        addq.w  #1,d7
        cmp.w   #256,d7
        bne     .light
        ; where in those of green and of blue each of the 64 is
        lea     tone_blocks,a1
        moveq   #0,d7
.each:  move.w  d7,d1
        bsr     .block
        move.l  d0,(a1)+
        addq.w  #1,d7
        cmp.w   #64,d7
        bne.s   .each
        ; the lamps, 0 – 8 of 8 on, 64 times how much; and what shines itself
        lea     lamp_steps,a0
        lea     pane_steps,a1
        moveq   #0,d7
.on:    moveq   #0,d6
.much:  fmove.w d6,fp0
        fmul.w  d7,fp0
        fmul.s  #1.08,fp0                       ; (1.6 x 341 / 63 / 8)
        fmove.l fp0,d0
        fmul.s  #0.68,fp0
        fmove.l fp0,d1
        fmul.s  #0.52,fp0
        fmove.l fp0,d2
        bsr.s   .pack
        move.l  d0,(a0)+
        addq.w  #1,d6
        cmp.w   #64,d6
        bne.s   .much
        move.w  d7,d0
        mulu.w  #74,d0
        move.w  d7,d1
        mulu.w  #68,d1
        move.w  d7,d2
        mulu.w  #58,d2
        bsr.s   .pack
        move.l  d0,(a1)+
        addq.w  #1,d7
        cmp.w   #9,d7
        bne.s   .on
        rts
.block: and.w   #63,d1
        move.w  d1,d0
        and.w   #15,d0
        add.w   d0,d0
        lsr.w   #4,d1
        moveq   #13,d2
        lsl.w   d2,d1
        add.w   d1,d0
        and.l   #$FFFF,d0
        moveq   #0,d1
        rts
.pack:  moveq   #11,d3
        lsl.l   d3,d0
        or.l    d1,d0
        moveq   #10,d3
        lsl.l   d3,d0
        or.l    d2,d0
        rts

; The village's pixels, all that is known of each together (CE_…): all of them
make_cells:
        moveq   #0,d7
.line:  moveq   #0,d6
.piece: bsr.s   recell
        addq.w  #1,d6
        cmp.w   #PIECES,d6
        bne.s   .piece
        addq.w  #1,d7
        cmp.w   #SH,d7
        bne.s   .line
        lea     line_order,a0                   ; (where in the line each begins)
        move.w  #SH-1,d2
.order: bsr     random
        and.l   #$FFFF,d0
        divu.w  #PIECES,d0
        swap    d0
        move.b  d0,(a0)+
        dbf     d2,.order
        rts

; Piece D6 of line D7, sixteen pixels, from the season's scene (all but the sun: `resun`)
recell: movem.l d0-d5/a0-a6,-(sp)
        move.w  d7,d2
        mulu.w  #SW,d2
        move.w  d6,d0
        lsl.w   #4,d0
        ext.l   d0
        add.l   d0,d2                           ; D2: its first pixel
        lea     scene,a0
        move.l  a0,d3
        add.l   d2,d3
        move.l  VI_SKY(a0),a1
        add.l   d3,a1
        move.l  VI_LAMP1(a0),a2
        add.l   d3,a2
        move.l  VI_MUCH1(a0),a3
        add.l   d3,a3
        move.l  VI_LAMP2(a0),a4
        add.l   d3,a4
        move.l  VI_MUCH2(a0),a5
        add.l   d3,a5
        move.l  VI_PIXELS(a0),a0
        add.l   d3,a0
        add.l   d2,a0
        mulu.l  #CE_SIZE,d2
        lea     cells,a6
        add.l   d2,a6
        moveq   #15,d5
.px:    moveq   #0,d1
        move.b  (a1)+,d1
        bmi.s   .water
        add.w   #LI_SKY,d1
        move.w  (a0)+,d0
        bne.s   .there
        move.w  d7,d1                           ; the sky: the air of that line
        cmp.w   #63,d1
        bls.s   .air
        moveq   #63,d1
        bra.s   .air
.water: move.w  (a0)+,d0
        and.w   #63,d1
.air:   add.w   #LI_AIR,d1
.there: mulu.w  #12,d0
        add.w   half,d0
        move.w  d0,(a6)+
        clr.w   (a6)+
        move.w  d1,(a6)+
        moveq   #0,d0
        move.b  (a2)+,d0
        move.b  (a3)+,d1
        bsr.s   .lamp
        move.b  (a4)+,d0
        move.b  (a5)+,d1
        bsr.s   .lamp
        dbf     d5,.px
        movem.l (sp)+,d0-d5/a0-a6
        rts
.lamp:  tst.w   d0
        beq.s   .dark
        and.w   #63,d1
        lsl.w   #6,d0
        or.w    d1,d0
        add.w   #LI_LAMPS,d0
.dark:  move.w  d0,(a6)+
        moveq   #0,d0
        moveq   #0,d1
        rts

; --- Small pictures and colours ----------------------------------------------------------------------------------------------

make_images:
        lea     persons,a5                      ; (nobody has colours yet)
        moveq   #ACTORS-1,d7
.toned: move.w  #-1000,PE_TONED(a5)
        lea     PE_BYTES(a5),a5
        dbf     d7,.toned
        lea     soft64,a0                       ; a soft round light, 15 steps
        moveq   #64,d5
        move.w  #C_WARM,d4
        bsr     .soft
        lea     soft16,a0                       ; and a puff of smoke
        moveq   #16,d5
        move.w  #C_SMOKE,d4
        bsr     .soft
        ; the stars: where there is sky
        lea     stars,a1
        move.l  scene+VI_PIXELS,a2
        add.l   #scene,a2
        moveq   #STARS-1,d7
.star:  bsr     random
        move.l  d0,d1
        and.l   #$FFFF,d0
        divu.w  #SW,d0
        swap    d0                              ; across
        swap    d1
        and.l   #$FFFF,d1
        divu.w  #40,d1
        swap    d1                              ; down
        move.w  d1,d2
        addq.w  #2,d2
        mulu.w  #SW,d2
        moveq   #0,d3
        move.w  d0,d3
        add.l   d3,d2
        tst.w   (a2,d2.l*2)
        bne.s   .star
        move.w  d0,(a1)+
        move.w  d1,(a1)+
        dbf     d7,.star
        ; the snow, anywhere
        lea     flakes,a1
        moveq   #SNOW-1,d7
.flake: bsr     random
        move.l  d0,d1
        and.l   #$FFFF,d0
        divu.w  #SW,d0
        move.w  #0,d0
        move.l  d0,(a1)+                        ; (16.16)
        swap    d1
        and.l   #$FFFF,d1
        divu.w  #SH,d1
        move.w  #0,d1
        move.l  d1,(a1)+
        dbf     d7,.flake
        rts
; (D5 wide and high to A0, from colour D4 on)
.soft:  moveq   #0,d7
.row:   moveq   #0,d6
.px:    fmove.w d6,fp0
        fadd.s  #0.5,fp0
        fmove.w d5,fp2
        fmul.s  #0.5,fp2
        fsub.x  fp2,fp0
        fmul.x  fp0,fp0
        fmove.w d7,fp1
        fadd.s  #0.5,fp1
        fsub.x  fp2,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fdiv.x  fp2,fp0
        fneg.x  fp0,fp0
        fadd.s  #1.0,fp0                        ; 1 in the middle, 0 at the edge
        moveq   #0,d0
        ftst.x  fp0
        fble    .out
        fmul.x  fp0,fp0
        fmul.s  #15.0,fp0
        bsr     random
        and.l   #255,d0
        fmove.l d0,fp1
        fmul.s  #0.0039,fp1
        fadd.x  fp1,fp0
        fintrz.x fp0,fp0
        fmove.l fp0,d0
        tst.w   d0
        beq.s   .out
        cmp.w   #15,d0
        bls.s   .fits
        moveq   #15,d0
.fits:  subq.w  #1,d0
        add.w   d4,d0
.out:   move.b  d0,(a0)+
        addq.w  #1,d6
        cmp.w   d5,d6
        bne     .px
        addq.w  #1,d7
        cmp.w   d5,d7
        bne     .row
        rts

make_colours:
        lea     VID+VID_PALETTE,a0
        move.w  #255,d0
.none:  clr.l   (a0)+
        dbf     d0,.none
        lea     VID+VID_PALETTE+(C_WARM*4),a0
        moveq   #1,d0
.warm:  move.w  d0,d1
        mulu.w  #6,d1
        swap    d1
        lsl.l   #8,d1
        or.l    #$00FFC478,d1
        move.l  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #16,d0
        bne.s   .warm
        lea     VID+VID_PALETTE+(C_BULB*4),a0
        lea     bulb_colours,a1
        moveq   #4,d0
.bulb:  move.l  (a1)+,(a0)+
        dbf     d0,.bulb
        lea     VID+VID_PALETTE+(C_SNOW*4),a0
        lea     rest_colours,a1
        moveq   #REST_N-1,d0
.rest:  move.l  (a1)+,(a0)+
        dbf     d0,.rest
        lea     VID+VID_PALETTE+(C_SPARK*4),a0  ; the fireworks shine by their own light
        lea     spark_colours,a1
        moveq   #6*3-1,d0
.spark: move.l  (a1)+,(a0)+
        dbf     d0,.spark
        rts

; What the sprites look like in this light: smoke and snow
air_colours:
        lea     sky_now,a0
        lea     air_is,a1
        moveq   #2,d7
.part:  fmove.s (a0),fp0                        ; the sun's and the sky's light, red, green, blue
        fmul.s  #0.45,fp0
        fmove.s 12(a0),fp1
        fadd.x  fp1,fp0
        fadd.s  #0.02,fp0
        addq.l  #4,a0
        fmul.s  #-1.55,fp0
        fetox.x fp0,fp0
        fneg.x  fp0,fp0
        fadd.s  #1.0,fp0
        fmul.s  #255.0,fp0
        fmove.l fp0,d0
        move.b  d0,(a1)+
        dbf     d7,.part
        move.l  air_is,d0
        lsr.l   #8,d0                           ; (00RRGGBB)
        lea     VID+VID_PALETTE+(C_SMOKE*4),a0
        moveq   #1,d1
.smoke: move.w  d1,d2
        mulu.w  #9,d2
        swap    d2
        lsl.l   #8,d2
        or.l    d0,d2
        move.l  d2,(a0)+
        addq.w  #1,d1
        cmp.w   #16,d1
        bne.s   .smoke
        lsr.l   #1,d0                           ; snow: half way to white
        and.l   #$007F7F7F,d0
        add.l   #$E0606468,d0
        move.l  d0,VID+VID_PALETTE+(C_SNOW*4)
        and.l   #$00FFFFFF,d0
        or.l    #$68000000,d0
        move.l  d0,VID+VID_PALETTE+(C_SNOW2*4)
        move.w  season,d0                       ; the leaves or the butterflies
        mulu.w  #9,d0
        lea     fly_colours,a0
        add.w   d0,a0
        lea     VID+VID_PALETTE+(C_FLY*4),a1
        moveq   #2,d3
.fly:   moveq   #-1,d2
        lea     air_is,a2
        moveq   #2,d1
.third: moveq   #0,d0
        move.b  (a0)+,d0
        moveq   #0,d4
        move.b  (a2)+,d4
        mulu.w  d4,d0
        lsr.w   #8,d0
        lsl.l   #8,d2
        move.b  d0,d2
        dbf     d1,.third
        move.l  d2,(a1)+
        dbf     d3,.fly
        rts

; --- The sky's sprites ----------------------------------------------------------------------------------------------------------

sky_sprites:
        ; how dark it is up there: 0 – 255
        fmove.s sun_up,fp0
        fadd.s  #4.0,fp0
        fmul.s  #-0.12,fp0
        ftst.x  fp0
        fbge    .dusk
        fmove.s #0.0,fp0
.dusk:  fcmp.s  #1.0,fp0
        fble    .night
        fmove.s #1.0,fp0
.night: fmove.s cloudy,fp1
        fmul.s  #-1.0,fp1
        fadd.s  #1.0,fp1
        fmul.x  fp1,fp0
        fmul.s  #255.0,fp0
        fmove.l fp0,d6                          ; D6
        lea     VID+VID_SPRITE+(SPR_STARS*VID_SPRITE_SIZE),a0
        lea     stars,a1
        moveq   #0,d7
.star:  move.w  (a1)+,d0
        move.w  (a1)+,d1
        clr.w   SPR_CTRL(a0)
        cmp.w   #12,d6
        blo.s   .next
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a0)
        move.l  #dot_star,SPR_IMAGE(a0)
        move.w  #1,SPR_W(a0)
        move.w  #1,SPR_H(a0)
        move.w  d7,d0                           ; each twinkles in its own time
        mulu.w  #37,d0
        move.w  d0,d2
        and.w   #127,d2
        move.w  frame,d1
        lsr.w   #1,d1
        add.w   d1,d0
        and.w   #63,d0
        lea     sines,a2
        move.b  (a2,d0.w),d0
        ext.w   d0
        asr.w   #2,d0
        add.w   #220,d0
        sub.w   d2,d0                           ; (and some are faint)
        mulu.w  d6,d0
        lsr.l   #8,d0
        move.w  #255,d1
        sub.w   d0,d1
        bpl.s   .seen
        moveq   #0,d1
.seen:  move.w  d1,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.next:  lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #STARS,d7
        bne     .star
        ; the moon: over the hills from the right to the left, as it goes
        clr.w   SPR_CTRL(a0)
        fmove.s moon_up,fp0
        fcmp.s  #0.0,fp0
        fble    .nomoon
        fmove.s moon_part,fp0
        fmove.x fp0,fp1
        fmul.s  #-560.0,fp0
        fadd.s  #594.0,fp0
        fmove.l fp0,d0
        fmul.s  #3.14159265,fp1
        fsin.x  fp1,fp1
        fmul.s  #-40.0,fp1
        fadd.s  #46.0,fp1
        fmove.l fp1,d1
        move.w  d1,d2                           ; (not when it is behind a hill)
        add.w   #11,d2
        cmp.w   #SH-1,d2
        bhi     .nomoon
        mulu.w  #SW,d2
        moveq   #0,d3
        move.w  d0,d3
        addq.w  #6,d3
        add.l   d3,d2
        move.l  scene+VI_PIXELS,a2
        add.l   #scene,a2
        tst.w   (a2,d2.l*2)
        bne     .nomoon
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a0)
        move.l  #moon,SPR_IMAGE(a0)
        move.w  #13,SPR_W(a0)
        move.w  #13,SPR_H(a0)
        fmove.s cloudy,fp1
        fmul.s  #210.0,fp1
        fmove.s sun_up,fp0                      ; (pale by day)
        fcmp.s  #-4.0,fp0
        fblt    .clear
        fadd.s  #110.0,fp1
.clear: fmove.l fp1,d0
        cmp.w   #255,d0
        bls.s   .pale
        move.w  #255,d0
.pale:  move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        fmove.s moon_age,fp0                    ; its picture: when it is another phase
        fmul.s  #30.0,fp0
        fmove.l fp0,d0
        cmp.w   moon_drawn,d0
        beq     .nomoon
        move.w  d0,moon_drawn
        ; each pixel: lit, if it is on that side of the line between day and night on it
        fmove.s moon_age,fp2
        fmul.s  #6.2831853,fp2
        fcos.x  fp2,fp3                         ; FP3: where that line is, 1 – -1 of its half
        lea     moon,a1
        moveq   #-6,d1
.mrow:  moveq   #-6,d0
.mpx:   move.w  d0,d2
        muls.w  d2,d2
        move.w  d1,d3
        muls.w  d3,d3
        add.w   d3,d2
        moveq   #0,d4
        cmp.w   #40,d2
        bgt.s   .mset
        move.w  #42,d2                          ; how wide it is in this row
        sub.w   d3,d2
        fmove.w d2,fp0
        fsqrt.x fp0,fp0
        fmul.x  fp3,fp0
        fmove.w d0,fp1
        move.w  #C_MOON,d4
        fmove.s moon_age,fp4                    ; waxing: its right side; waning: its left
        fcmp.s  #0.5,fp4
        fblt    .wax
        fneg.x  fp1,fp1
.wax:   fcmp.x  fp0,fp1
        fbge    .mset
        move.w  #C_MOON2,d4
.mset:  move.b  d4,(a1)+
        addq.w  #1,d0
        cmp.w   #7,d0
        bne.s   .mpx
        addq.w  #1,d1
        cmp.w   #7,d1
        bne.s   .mrow
.nomoon: lea    VID_SPRITE_SIZE(a0),a1          ; the shine round it, more of it in thin clouds
        clr.w   SPR_CTRL(a1)
        tst.w   SPR_CTRL(a0)
        beq.s   .ringless
        move.l  SPR_X(a0),d0
        sub.l   #(26<<16),d0
        move.l  d0,SPR_X(a1)
        move.l  SPR_Y(a0),d0
        sub.l   #(26<<16),d0
        move.l  d0,SPR_Y(a1)
        move.l  #soft64,SPR_IMAGE(a1)
        move.w  #64,SPR_W(a1)
        move.w  #64,SPR_H(a1)
        move.w  SPR_ALPHA(a0),d0
        lsr.w   #2,d0
        add.w   #130,d0
        move.w  d0,SPR_ALPHA(a1)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a1)
.ringless: rts

; From the chimneys, where somebody is at home; and from the train
smoke:  lea     VID+VID_SPRITE+(SPR_SMOKE*VID_SPRITE_SIZE),a0
        move.l  scene+VI_SMOKE,a1
        add.l   #scene,a1
        move.w  (a1)+,d5
        lea     fires,a2
        moveq   #0,d7                           ; which chimney
.each:  moveq   #0,d6                           ; which puff
.puff:  clr.w   SPR_CTRL(a0)
        cmp.w   d5,d7
        bhs     .none
        move.w  (a1),d0
        tst.b   (a2,d0.w)
        beq     .none
        cmp.w   #SUMMER,season                  ; (in the summer only the bakery's, and the sauna's)
        bne.s   .smokes
        cmp.w   #1,d0
        beq.s   .smokes
        cmp.w   #10,d0
        bne     .none
.smokes:
        move.w  frame,d0
        move.w  d6,d1
        lsl.w   #6,d1
        add.w   d1,d0
        move.w  d7,d1
        mulu.w  #37,d1
        add.w   d1,d0
        and.w   #255,d0                         ; D0: how old it is
        move.w  d0,d1                           ; up, and with the wind
        mulu.w  6(a1),d1
        lsr.l   #8,d1
        move.w  d1,d2
        lsr.w   #3,d1
        neg.w   d1
        add.w   4(a1),d1                        ; (y)
        add.w   d0,d2
        lsr.w   #4,d2
        add.w   2(a1),d2                        ; (x)
        move.w  d0,d3                           ; larger
        add.w   #70,d3
        mulu.w  6(a1),d3
        bsr     .place
        move.w  #255,d1                         ; and thinner, from almost nothing
        cmp.w   #40,d0
        bhs.s   .old
        move.w  d0,d2
        mulu.w  #6,d2
        bra.s   .thin
.old:   move.w  #255,d2
        sub.w   d0,d2
.thin:  mulu.w  #200,d2
        lsr.l   #8,d2
        sub.w   d2,d1
        move.w  d1,SPR_ALPHA(a0)
.none:  lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d6
        cmp.w   #PUFFS,d6
        bne     .puff
        addq.l  #8,a1
        addq.w  #1,d7
        cmp.w   #CHIMNEYS,d7
        bne     .each
        ; the train's: one now and then, that stays where it was
        lea     VID+VID_SPRITE+(SPR_STEAM*VID_SPRITE_SIZE),a0
        lea     steam,a1
        moveq   #STEAMS-1,d7
        move.w  frame,d6
        and.w   #15,d6
        bne.s   .steam
        tst.w   train_here
        beq.s   .steam
        move.w  steam_at,d0
        addq.w  #1,d0
        and.w   #STEAMS-1,d0
        move.w  d0,steam_at
        lsl.w   #3,d0
        lea     persons+(ENGINE*PE_BYTES),a5
        tst.w   PE_HERE(a5)
        beq.s   .steam
        move.w  PE_SX(a5),d1
        move.w  PE_WAY(a5),d2                   ; (its chimney is in front)
        bne.s   .left
        add.w   #18,d1
.left:  sub.w   #9,d1
        move.w  d1,(a1,d0.w)
        move.w  PE_SY(a5),d1
        sub.w   #15,d1
        move.w  d1,2(a1,d0.w)
        move.w  #1,4(a1,d0.w)
.steam: clr.w   SPR_CTRL(a0)
        move.w  4(a1),d0
        beq.s   .nosteam
        addq.w  #2,d0
        cmp.w   #250,d0
        blo.s   .young
        moveq   #0,d0
.young: move.w  d0,4(a1)
        beq.s   .nosteam
        move.w  (a1),d2
        move.w  d0,d1
        lsr.w   #4,d1
        add.w   d1,d2
        neg.w   d1
        add.w   2(a1),d1
        move.w  d0,d3
        add.w   #90,d3
        mulu.w  #150,d3
        bsr.s   .place
        move.w  d0,SPR_ALPHA(a0)
.nosteam: addq.l #8,a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.steam
        rts
; (a puff with its middle at D2, D1, D3 / 65536 of 1.3 times 16 pixels wide)
.place: move.l  d3,d4
        lsl.l   #1,d3
        add.l   d4,d3
        lsr.l   #1,d3
        move.l  d3,SPR_SCALEX(a0)
        move.l  d3,SPR_SCALEY(a0)
        subq.w  #8,d2
        swap    d2
        clr.w   d2
        move.l  d2,SPR_X(a0)
        subq.w  #8,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a0)
        move.l  #soft16,SPR_IMAGE(a0)
        move.w  #16,SPR_W(a0)
        move.w  #16,SPR_H(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        rts

; The small lamps in the tree, and the shine round the street's
bulbs:  lea     VID+VID_SPRITE+(SPR_BULBS*VID_SPRITE_SIZE),a0
        move.l  scene+VI_BULBS,a1
        add.l   #scene,a1
        move.w  (a1)+,d5
        lea     light_is,a2
        move.w  light_tree,d0
        moveq   #0,d6
        move.b  (a2,d0.w),d6                    ; D6: how much, 0 – 8
        moveq   #0,d7
.each:  clr.w   SPR_CTRL(a0)
        cmp.w   d5,d7
        bhs.s   .none
        tst.w   d6
        beq.s   .none
        move.w  (a1),d0
        subq.w  #1,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  2(a1),d0
        subq.w  #1,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  4(a1),d0
        mulu.w  #9,d0
        add.l   #dots_bulb,d0
        move.l  d0,SPR_IMAGE(a0)
        move.w  #3,SPR_W(a0)
        move.w  #3,SPR_H(a0)
        move.w  d7,d0
        mulu.w  #29,d0
        move.w  frame,d1
        lsr.w   #2,d1
        add.w   d1,d0
        and.w   #63,d0
        lea     sines,a3
        move.b  (a3,d0.w),d0
        ext.w   d0
        asr.w   #1,d0
        add.w   #190,d0
        mulu.w  d6,d0
        lsr.l   #3,d0
        move.w  #255,d1
        sub.w   d0,d1
        bpl.s   .fits
        moveq   #0,d1
.fits:  move.w  d1,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.none:  addq.l  #6,a1
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #BULBS,d7
        bne     .each
        move.l  scene+VI_POSTS,a1
        add.l   #scene,a1
        move.w  (a1)+,d5
        moveq   #0,d7
.shine: clr.w   SPR_CTRL(a0)
        cmp.w   d5,d7
        bhs.s   .dark
        move.w  (a1),d0
        moveq   #0,d6
        move.b  (a2,d0.w),d6
        beq.s   .dark
        move.w  2(a1),d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  4(a1),d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.l  #soft64,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        moveq   #0,d0
        move.w  6(a1),d0
        mulu.w  #250,d0
        move.l  d0,SPR_SCALEX(a0)
        move.l  d0,SPR_SCALEY(a0)
        mulu.w  #24,d6
        move.w  #255,d0
        sub.w   d6,d0
        move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.dark:  addq.l  #8,a1
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #SHINES,d7
        bne     .shine
        rts

; Lights people carry in the dark: Lucia's candles, the star boy's star, a lantern; a soft shine round each, and its flame
carried:
        lea     VID+VID_SPRITE+(SPR_CARRY*VID_SPRITE_SIZE),a0
        moveq   #CARRIES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        fmove.s sun_up,fp0                      ; (by day they are not seen)
        fcmp.s  #2.5,fp0
        fbge    .rts
        lea     VID+VID_SPRITE+(SPR_CARRY*VID_SPRITE_SIZE),a0
        moveq   #0,d6                           ; D6: the sprites used
        lea     persons,a5
        moveq   #ENGINE-1,d7
.each:  tst.w   PE_HERE(a5)
        beq     .next
        tst.w   PE_INSIDE(a5)
        bne     .next
        move.l  PE_LINE(a5),d0
        beq     .next
        move.l  d0,a1
        move.w  EN_LIGHT(a1),d5
        beq     .next
        tst.w   PE_BOX+6(a5)
        beq     .next
        cmp.w   #CARRIES,d6
        bhs     .rts
        move.w  PE_SX(a5),d1                    ; D1, D2: the flame, at the top of their head (a star above it)
        move.w  PE_BOX+6(a5),d2                 ; (seven sixteenths down what is drawn of them)
        sub.w   PE_BOX+2(a5),d2
        mulu.w  #7,d2
        lsr.w   #4,d2
        add.w   PE_BOX+2(a5),d2
        subq.w  #1,d2
        cmp.w   #2,d5
        bne.s   .shine
        subq.w  #4,d2
        addq.w  #3,d1
.shine: move.w  d1,d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  d2,d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.l  #soft64,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        move.w  d7,d0                           ; (the flames flicker, each its own way: the shine grows and shrinks)
        mulu.w  #23,d0
        add.w   frame,d0
        and.w   #63,d0
        lea     sines,a3
        move.b  (a3,d0.w),d0
        ext.w   d0
        asl.w   #5,d0
        ext.l   d0
        add.l   #$C000,d0
        move.l  d0,SPR_SCALEX(a0)
        move.l  d0,SPR_SCALEY(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        move.w  d1,d0
        subq.w  #1,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  d2,d0
        subq.w  #1,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  #3,SPR_W(a0)
        move.w  #3,SPR_H(a0)
        move.l  #dots_light,SPR_IMAGE(a0)       ; a lantern
        cmp.w   #2,d5
        bne.s   .crown
        move.l  #dots_bulb+9,SPR_IMAGE(a0)      ; a star
        bra.s   .flame
.crown: cmp.w   #1,d5
        bne.s   .flame
        move.l  #dots_crown,SPR_IMAGE(a0)       ; three candles in a crown
        move.w  #5,SPR_W(a0)
        move.w  #2,SPR_H(a0)
        sub.l   #$10000,SPR_X(a0)
.flame:
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #2,d6
.next:  lea     PE_BYTES(a5),a5
        dbf     d7,.each
.rts:   rts

; ── The turn of the year ─────────────────────────────────────────
; Fireworks from a quarter to twelve on New Year's Eve till a quarter to one: now and then a rocket before twelve, at twelve
; three at once and then many, fewer after a while. Each goes up, leaves embers behind it and bursts into a ball or a ring
; of sparks, one colour or two; the bang comes a few seconds after the light, from where it burst.

; → D0 = seconds from the turn of the year (less than 0 before it), or $7FFFFFFF on other days
fw_when:
        fmove.d now_sec,fp0
        fmove.l fp0,d0
        cmp.w   #1,month_is
        bne.s   .dec
        cmp.w   #1,day_is
        bne.s   .far
        rts
.dec:   cmp.w   #12,month_is
        bne.s   .far
        cmp.w   #31,day_is
        bne.s   .far
        sub.l   #86400,d0
        rts
.far:   move.l  #$7FFFFFFF,d0
        rts

; Within two hours of twelve the snow and the clouds go: all of them within one hour
fw_clear:
        bsr     fw_when
        tst.l   d0
        bpl.s   .after
        neg.l   d0
.after: cmp.l   #7200,d0
        bhs.s   .rts
        sub.l   #7200,d0
        neg.l   d0                              ; 1 – 7200: how near
        fmove.l d0,fp0
        fdiv.s  #3600.0,fp0
        fcmp.s  #1.0,fp0
        fble    .some
        fmove.s #1.0,fp0
.some:  fmove.s #1.0,fp1
        fsub.x  fp0,fp1                         ; how much of the weather is left
        fmove.s snowing,fp2
        fmul.x  fp1,fp2
        fmove.s fp2,snowing
        fmove.s cloudy,fp2
        fmul.x  fp1,fp2
        fmul.s  #0.12,fp0                       ; (a few clouds stay)
        fadd.x  fp0,fp2
        fmove.s fp2,cloudy
.rts:   rts

fireworks:
        bsr     fw_when
        cmp.l   #-900,d0
        blt     .move
        cmp.l   #2700,d0
        bge     .move
        tst.l   d0                              ; twelve: three at once
        bpl.s   .twelve
        clr.w   fw_volley
        bra.s   .wait
.twelve: tst.w  fw_volley
        bne.s   .wait
        move.w  #1,fw_volley
        move.w  #40,fw_wait                     ; (and then the rest come soon)
        move.l  d0,-(sp)
        bsr     fw_launch
        bsr     fw_launch
        bsr     fw_launch
        move.l  (sp)+,d0
.wait:  subq.w  #1,fw_wait
        bgt.s   .move
        lea     fw_paces,a0                     ; the next one: how soon, by the time
.pace:  cmp.l   (a0),d0
        blt.s   .this
        addq.l  #8,a0
        bra.s   .pace
.this:  bsr     random
        and.l   #$FFFF,d0
        mulu.w  6(a0),d0
        swap    d0
        add.w   4(a0),d0
        move.w  d0,fw_wait
        bsr     fw_launch
.move:  bsr     fw_bangs
        lea     sparks,a1
        lea     VID+VID_SPRITE+((SPR_SNOW+SNOW-1)*VID_SPRITE_SIZE),a0
        moveq   #SPARKS-1,d7
.each:  move.w  FW_LIFE(a1),d6
        beq     .next
        subq.w  #1,d6
        move.w  d6,FW_LIFE(a1)
        move.w  FW_KIND(a1),d5
        cmp.w   #KIND_ROCKET,d5
        beq     .rocket
        ; a spark or an ember: slowed by the air, pulled down
        move.l  FW_VX(a1),d1
        move.l  d1,d2
        asr.l   #6,d2
        sub.l   d2,d1
        move.l  d1,FW_VX(a1)
        add.l   d1,FW_X(a1)
        move.l  FW_VY(a1),d1
        move.l  d1,d2
        asr.l   #6,d2
        sub.l   d2,d1
        add.l   #$0600,d1
        move.l  d1,FW_VY(a1)
        add.l   d1,FW_Y(a1)
        tst.w   d6
        beq     .out
        ; large while it is young, smaller as it dies; clearer and clearer at the end, and it twinkles
        move.w  FW_COLOUR(a1),d0
        mulu.w  #83,d0
        lea     dots_spark,a2
        add.l   d0,a2
        moveq   #7,d1
        cmp.w   #KIND_EMBER,d5
        beq.s   .small
        cmp.w   #70,d6
        bhs.s   .big
        lea     49(a2),a2
        moveq   #5,d1
        cmp.w   #30,d6
        bhs.s   .big
.small: lea     83-9-49(a2),a2
        cmp.w   #KIND_EMBER,d5
        bne.s   .three
        lea     49+25(a2),a2
.three: moveq   #3,d1
.big:   move.l  a2,SPR_IMAGE(a0)
        move.w  d1,SPR_W(a0)
        move.w  d1,SPR_H(a0)
        swap    d1
        clr.w   d1
        lsr.l   #1,d1                           ; (where it is: its middle)
        move.l  FW_X(a1),d0
        sub.l   d1,d0
        move.l  d0,SPR_X(a0)
        move.l  FW_Y(a1),d0
        sub.l   d1,d0
        move.l  d0,SPR_Y(a0)
        move.w  d6,d0
        lsl.w   #3,d0
        cmp.w   #KIND_EMBER,d5
        bne.s   .seen
        move.w  d6,d0
        lsl.w   #4,d0
.seen:  cmp.w   #255,d0
        bls.s   .much
        move.w  #255,d0
.much:  eor.w   #255,d0                         ; (how clear: 0 is not at all)
        cmp.w   #28,d6
        bhs.s   .steady
        move.w  frame,d1
        add.w   d7,d1
        and.w   #3,d1
        bne.s   .steady
        move.w  #210,d0
.steady: move.w d0,SPR_ALPHA(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        bra.s   .next
.rocket: move.l FW_VX(a1),d1                     ; a rocket: up, ever slower
        add.l   d1,FW_X(a1)
        move.l  FW_VY(a1),d1
        add.l   #$0A00,d1
        move.l  d1,FW_VY(a1)
        add.l   d1,FW_Y(a1)
        tst.w   d6
        beq.s   .burst
        move.w  d6,d0
        and.w   #3,d0
        bne.s   .trail
        bsr     fw_ember
.trail: move.l  #dots_rocket,SPR_IMAGE(a0)
        move.w  #1,SPR_W(a0)
        move.w  #3,SPR_H(a0)
        move.l  FW_X(a1),SPR_X(a0)
        move.l  FW_Y(a1),SPR_Y(a0)
        move.w  #40,SPR_ALPHA(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        bra.s   .next
.burst: move.w  #-1,FW_LIFE(a1)                 ; (not free while its sparks are given out)
        bsr     fw_burst
.out:   clr.w   FW_LIFE(a1)
        clr.w   SPR_CTRL(a0)
.next:  lea     FW_SIZE(a1),a1
        lea     -VID_SPRITE_SIZE(a0),a0
        dbf     d7,.each
        rts

; → A2 = a free spark, and NE; EQ when there is none. Changes D0
fw_free:
        lea     sparks,a2
        moveq   #SPARKS-1,d0
.look:  tst.w   FW_LIFE(a2)
        beq.s   .found
        lea     FW_SIZE(a2),a2
        dbf     d0,.look
        moveq   #0,d0
        rts
.found: moveq   #1,d0
        rts

; A rocket goes up, from somewhere over the roofs
fw_launch:
        movem.l d0-d2/a2,-(sp)
        bsr     fw_free
        beq     .none
        bsr     random
        and.l   #$FFFF,d0
        mulu.l  #520,d0
        add.l   #60<<16,d0
        move.l  d0,FW_X(a2)
        move.l  #212<<16,FW_Y(a2)
        bsr     random
        and.l   #$7FFF,d0                       ; a little aslant: -0.25 – 0.25 pixels a frame
        sub.l   #$4000,d0
        asr.l   #1,d0
        move.l  d0,FW_VX(a2)
        bsr     random
        and.l   #$FFFF,d0
        mulu.w  #3,d0
        lsr.l   #2,d0
        add.l   #$36666,d0                      ; 3.4 – 4.15 up
        neg.l   d0
        move.l  d0,FW_VY(a2)
        bsr     random
        and.w   #15,d0
        add.w   #44,d0
        move.w  d0,FW_LIFE(a2)
        move.w  #KIND_ROCKET,FW_KIND(a2)
        bsr     random
        and.l   #$FFFF,d0
        mulu.w  #6,d0
        swap    d0
        move.w  d0,FW_COLOUR(a2)
.none:  movem.l (sp)+,d0-d2/a2
        rts

; A1 = a rocket: an ember where it is
fw_ember:
        movem.l d0/a2,-(sp)
        bsr     fw_free
        beq.s   .none
        move.l  FW_X(a1),FW_X(a2)
        move.l  FW_Y(a1),d0
        add.l   #2<<16,d0
        move.l  d0,FW_Y(a2)
        clr.l   FW_VX(a2)
        clr.l   FW_VY(a2)
        move.w  #14,FW_LIFE(a2)
        move.w  #KIND_EMBER,FW_KIND(a2)
        move.w  #1,FW_COLOUR(a2)
.none:  movem.l (sp)+,d0/a2
        rts

; A1 = a rocket that bursts: 30 sparks round it, a ball (each as fast as it happens to be) or a ring (all alike)
fw_burst:
        movem.l d0-d7/a2-a3,-(sp)
        move.l  FW_X(a1),d3
        move.l  FW_Y(a1),d4
        move.w  FW_COLOUR(a1),d5
        bsr     random
        move.l  d0,d6                           ; bit 8: a second colour; bit 9: a ring
        lea     sines,a3
        moveq   #29,d7
.each:  bsr     fw_free
        beq     .done
        move.l  d3,FW_X(a2)
        move.l  d4,FW_Y(a2)
        move.w  #KIND_SPARK,FW_KIND(a2)
        move.w  d5,d0
        btst    #8,d6
        beq.s   .one
        btst    #0,d7
        beq.s   .one
        addq.w  #2,d0
        cmp.w   #6,d0
        blo.s   .one
        subq.w  #6,d0
.one:   move.w  d0,FW_COLOUR(a2)
        bsr     random
        move.l  d0,d2
        and.l   #$FFFF,d2
        btst    #9,d6
        beq.s   .ball
        lsr.l   #4,d2
        add.l   #$12000,d2                      ; a ring: 1.12 – 1.19
        bra.s   .fast
.ball:  lsr.l   #1,d2
        add.l   #$A000,d2                       ; a ball: 0.62 – 1.12
.fast:  move.w  d7,d1                           ; which way: round in 30, a little off each
        mulu.w  #32,d1
        divu.w  #15,d1
        swap    d0
        and.w   #1,d0
        add.w   d0,d1
        and.w   #63,d1
        move.b  (a3,d1.w),d0
        ext.w   d0
        ext.l   d0
        muls.l  d2,d0
        asr.l   #7,d0
        move.l  d0,FW_VY(a2)
        add.w   #16,d1
        and.w   #63,d1
        move.b  (a3,d1.w),d0
        ext.w   d0
        ext.l   d0
        muls.l  d2,d0
        asr.l   #7,d0
        move.l  d0,FW_VX(a2)
        bsr     random
        and.w   #31,d0
        add.w   #92,d0
        move.w  d0,FW_LIFE(a2)
        dbf     d7,.each
.done:  swap    d3                              ; the bang, on its way
        move.w  d3,d0
        bsr     fw_bang
        movem.l (sp)+,d0-d7/a2-a3
        rts

; D0 = where it burst (x): its bang comes a second or two later
fw_bang:
        movem.l d0-d1/a2,-(sp)
        sub.w   #320,d0
        muls.w  #5,d0
        asr.w   #4,d0                           ; -100 – 100
        lea     fw_booms,a2
        moveq   #BOOMS-1,d1
.find:  tst.w   (a2)
        beq.s   .free
        addq.l  #4,a2
        dbf     d1,.find
        bra.s   .rts
.free:  move.w  d0,2(a2)
        bsr     random
        and.w   #63,d0
        add.w   #50,d0
        move.w  d0,(a2)
.rts:   movem.l (sp)+,d0-d1/a2
        rts

; The bangs that come now
fw_bangs:
        lea     fw_booms,a2
        moveq   #BOOMS-1,d1
.each:  tst.w   (a2)
        beq     .next
        subq.w  #1,(a2)
        bne     .next
        tst.b   opts+OPT_SOUND
        beq     .next
        lea     AUD+((VOICE+V_BANG)*AUD_VOICE),a0
        bchg    #0,fw_voice+1
        beq.s   .this
        lea     AUD_VOICE(a0),a0
.this:  move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        move.l  #62<<16,AUD_PITCH(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #420<<16,AUD_CUTOFF(a0)
        clr.l   AUD_RESONANCE(a0)
        move.l  #24<<16,AUD_VOLUME(a0)
        move.l  #2<<16,AUD_ATTACK(a0)
        move.l  #620<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #300<<16,AUD_RELEASE(a0)
        move.w  2(a2),d0
        ext.l   d0
        swap    d0
        clr.w   d0
        move.l  d0,AUD_PAN(a0)
        move.l  #60<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
.next:  addq.l  #4,a2
        dbf     d1,.each
        rts

; What falls: snow in the winter, rain in the rest of the year; and when it does not, what flies there
snow:   tst.w   season
        bne     rain
; as many flakes as it snows; the near ones larger and faster
        lea     VID+VID_SPRITE+(SPR_SNOW*VID_SPRITE_SIZE),a0
        lea     flakes,a1
        fmove.s snowing,fp0
        fmul.s  #84.0,fp0
        fmove.l fp0,d6
        move.w  frame,d0                        ; the wind: it comes and goes
        lsr.w   #3,d0
        and.w   #63,d0
        lea     sines,a2
        move.b  (a2,d0.w),d5
        ext.w   d5
        ext.l   d5
        lsl.l   #7,d5
        moveq   #0,d7
.each:  move.w  d7,d4
        and.w   #3,d4                           ; 0 near, 1 – 2, 3 far away
        lea     falls,a3
        move.l  (a3,d4.w*4),d1
        move.l  4(a1),d0
        add.l   d1,d0
        cmp.l   #(SH<<16),d0
        blt.s   .falls
        sub.l   #(SH<<16),d0
.falls: move.l  d0,4(a1)
        move.l  d0,SPR_Y(a0)
        move.l  (a1),d0
        move.w  d7,d2                           ; (each sways a little, too)
        mulu.w  #11,d2
        move.w  frame,d3
        lsr.w   #1,d3
        add.w   d3,d2
        and.w   #63,d2
        move.b  (a2,d2.w),d2
        ext.w   d2
        ext.l   d2
        lsl.l   #7,d2
        add.l   d5,d2
        add.l   d5,d2
        lsr.w   #1,d4
        tst.w   d4
        beq.s   .near
        asr.l   #1,d2
.near:  add.l   d2,d0
        bpl.s   .in
        add.l   #(SW<<16),d0
.in:    cmp.l   #(SW<<16),d0
        blt.s   .inside
        sub.l   #(SW<<16),d0
.inside: move.l d0,(a1)
        move.l  d0,SPR_X(a0)
        clr.w   SPR_CTRL(a0)
        cmp.w   d6,d7
        bhs.s   .none
        move.w  d7,d4
        and.w   #3,d4
        lea     flake_kinds,a3
        lsl.w   #3,d4
        add.w   d4,a3
        move.l  (a3)+,SPR_IMAGE(a0)
        move.w  (a3),SPR_W(a0)
        move.w  (a3)+,SPR_H(a0)
        move.w  (a3),SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.none:  addq.l  #8,a1
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #SNOW,d7
        bne     .each
        rts

rain:   lea     VID+VID_SPRITE+(SPR_SNOW*VID_SPRITE_SIZE),a0
        lea     flakes,a1
        fmove.s snowing,fp0
        fmul.s  #84.0,fp0
        fmove.l fp0,d6
        tst.w   d6
        beq     flies_about
        moveq   #0,d7
.each:  clr.w   SPR_CTRL(a0)
        cmp.w   d6,d7
        bhs     .none
        move.w  d7,d4
        and.w   #3,d4
        lea     drops,a3
        move.l  (a3,d4.w*4),d1
        move.l  4(a1),d0
        add.l   d1,d0
        cmp.l   #(SH<<16),d0
        blt.s   .falls
        sub.l   #((SH+10)<<16),d0
.falls: move.l  d0,4(a1)
        move.l  d0,SPR_Y(a0)
        move.l  (a1),d0
        lsr.l   #3,d1                           ; (aslant)
        sub.l   d1,d0
        bpl.s   .in
        add.l   #(SW<<16),d0
.in:    move.l  d0,(a1)
        move.l  d0,SPR_X(a0)
        cmp.w   #2,d4
        bhs.s   .far
        move.l  #dots_rain,SPR_IMAGE(a0)
        move.w  #2,SPR_W(a0)
        move.w  #11,SPR_H(a0)
        move.w  #120,SPR_ALPHA(a0)
        bra.s   .drawn
.far:   move.l  #dots_rain+22,SPR_IMAGE(a0)
        move.w  #1,SPR_W(a0)
        move.w  #6,SPR_H(a0)
        move.w  #150,SPR_ALPHA(a0)
.drawn: move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.none:  addq.l  #8,a1
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #SNOW,d7
        bne     .each
        rts

; Leaves that fall from the end of September on; butterflies from May on, by day; and in the summer's nights small lights in the grass
FLIERS          equ     14
flies_about:
        moveq   #0,d6                           ; D6: how many
        moveq   #0,d5                           ; D5: 0 leaves, 1 butterflies, 2 lights
        move.w  month_is,d0
        cmp.w   #AUTUMN,season
        bne.s   .notleaves
        moveq   #FLIERS,d6
        cmp.w   #9,d0
        bne.s   .many
        moveq   #3,d6
.many:  cmp.w   #11,d0
        bne.s   .how
        moveq   #5,d6
        bra.s   .how
.notleaves: cmp.w #5,d0
        blo.s   .how
        fmove.s sun_up,fp0
        moveq   #1,d5
        fcmp.s  #6.0,fp0
        fblt    .notday
        moveq   #6,d6
        bra.s   .how
.notday: moveq  #2,d5
        fcmp.s  #-1.5,fp0
        fbge    .how
        cmp.w   #SUMMER,season
        bne.s   .how
        moveq   #FLIERS,d6
.how:   moveq   #0,d7
.each:  clr.w   SPR_CTRL(a0)
        cmp.w   d6,d7
        bhs     .none
        tst.w   d5
        bne     .wander
        ; a leaf: down and to and fro, each time from another place
        moveq   #0,d0
        move.w  frame,d0
        move.w  d7,d1
        mulu.w  #97,d1
        add.l   d1,d0
        divu.w  #420,d0
        move.l  d0,d1
        swap    d1                              ; D1: how old it is
        mulu.w  #173,d0                         ; D0: which one
        move.w  d7,d2
        mulu.w  #271,d2
        add.w   d2,d0
        and.l   #$FFFF,d0
        move.l  d0,d2
        divu.w  #SW,d0
        swap    d0                              ; from where: across, down
        divu.w  #150,d2
        swap    d2
        add.w   #96,d2
        move.w  d1,d3
        mulu.w  #22,d3
        lsr.l   #6,d3
        add.w   d3,d2
        move.w  d1,d3
        lsr.w   #1,d3
        and.w   #63,d3
        lea     sines,a2
        move.b  (a2,d3.w),d3
        ext.w   d3
        asr.w   #3,d3
        add.w   d3,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        swap    d2
        clr.w   d2
        move.l  d2,SPR_Y(a0)
        moveq   #0,d4                           ; it is there little by little, and goes so too
        cmp.w   #60,d1
        bhs.s   .grown
        moveq   #60,d4
        sub.w   d1,d4
.grown: cmp.w   #360,d1
        bls.s   .fresh
        move.w  d1,d4
        sub.w   #360,d4
.fresh: lsl.w   #2,d4
        move.w  d4,SPR_ALPHA(a0)
        move.w  d1,d2                           ; it turns over as it falls
        lsr.w   #3,d2
        and.w   #1,d2
        bra     .picture
.wander: ; round about a place of its own
        lea     haunts,a2
        fmove.w frame,fp0
        fmove.w d7,fp1
        fmul.s  #1.9,fp1
        fmove.s #0.013,fp2
        cmp.w   #1,d5
        beq.s   .quick
        fmove.s #0.0045,fp2
.quick: fmul.x  fp2,fp0
        fadd.x  fp1,fp0                         ; FP0: its own time
        fsin.x  fp0,fp2
        fmul.s  #44.0,fp2
        fmove.x fp0,fp3
        fmul.s  #4.3,fp3
        fsin.x  fp3,fp3
        fmul.s  #15.0,fp3
        fadd.x  fp3,fp2
        fadd.w  (a2,d7.w*4),fp2
        fmul.s  #65536.0,fp2
        fmove.l fp2,d0
        move.l  d0,SPR_X(a0)
        fmove.x fp0,fp2
        fmul.s  #1.7,fp2
        fsin.x  fp2,fp2
        fmul.s  #11.0,fp2
        fmove.x fp0,fp3
        fmul.s  #7.1,fp3
        fsin.x  fp3,fp3
        fmul.s  #6.0,fp3
        fadd.x  fp3,fp2
        fadd.w  2(a2,d7.w*4),fp2
        fmul.s  #65536.0,fp2
        fmove.l fp2,d0
        move.l  d0,SPR_Y(a0)
        clr.w   SPR_ALPHA(a0)
        cmp.w   #1,d5
        bne.s   .light
        move.w  frame,d2                        ; it flaps
        lsr.w   #2,d2
        add.w   d7,d2
        and.w   #1,d2
.picture: move.w d7,d0
        divu.w  #3,d0
        swap    d0
        mulu.w  #18,d0
        mulu.w  #9,d2
        add.w   d2,d0
        add.l   #dots_fly,d0
        move.l  d0,SPR_IMAGE(a0)
        bra.s   .three
.light: fmul.s  #5.7,fp0                        ; it shines now and then
        fsin.x  fp0,fp0
        fmul.s  #-300.0,fp0
        fadd.s  #270.0,fp0
        fmove.l fp0,d0
        tst.w   d0
        bpl.s   .shines
        moveq   #0,d0
.shines: cmp.w  #255,d0
        bhs.s   .none
        move.w  d0,SPR_ALPHA(a0)
        move.l  #dots_light,SPR_IMAGE(a0)
.three: move.w  #3,SPR_W(a0)
        move.w  #3,SPR_H(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.none:  lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #SNOW,d7
        bne     .each
        rts

; Swallows from May to August; geese in a V, away in the autumn and back in the spring. With the sprites of the Christmas tree
SWALLOWS        equ     6
GEESE           equ     11
GOOSE_TIME      equ     5400                    ; so many frames between them, and so many till they are out of sight
GOOSE_LONG      equ     1500
birds:  tst.w   season
        bne.s   .there
        rts
.there: fmove.s sun_up,fp0                      ; (they sleep at night)
        fcmp.s  #-1.0,fp0
        fbge    .awake
        rts
.awake: lea     VID+VID_SPRITE+(SPR_BULBS*VID_SPRITE_SIZE),a0
        move.w  month_is,d0
        cmp.w   #5,d0
        blo     .geese
        cmp.w   #8,d0
        bhi     .geese
        moveq   #0,d7
.swallow: fmove.w frame,fp0
        fmul.s  #0.021,fp0
        fmove.w d7,fp1
        fmul.s  #2.3,fp1
        fadd.x  fp1,fp0
        fsin.x  fp0,fp2                         ; wide rounds over the roofs
        fmul.s  #210.0,fp2
        fmove.x fp0,fp3
        fmul.s  #2.7,fp3
        fsin.x  fp3,fp3
        fmul.s  #90.0,fp3
        fadd.x  fp3,fp2
        fadd.s  #318.0,fp2
        fmul.s  #65536.0,fp2
        fmove.l fp2,d0
        move.l  d0,SPR_X(a0)
        fmul.s  #1.31,fp0
        fcos.x  fp0,fp2
        fmul.s  #38.0,fp2
        fmul.s  #3.1,fp0
        fsin.x  fp0,fp3
        fmul.s  #15.0,fp3
        fadd.x  fp3,fp2
        fadd.s  #74.0,fp2
        fmul.s  #65536.0,fp2
        fmove.l fp2,d0
        move.l  d0,SPR_Y(a0)
        move.w  frame,d0
        lsr.w   #2,d0
        add.w   d7,d0
        bsr     .bird
        addq.w  #1,d7
        cmp.w   #SWALLOWS,d7
        bne     .swallow
        rts
.geese: moveq   #0,d6                           ; D6: how far they have come
        move.w  frame,d6
        divu.w  #GOOSE_TIME,d6
        swap    d6
        cmp.w   #GOOSE_LONG,d6
        bhs     .rts
        moveq   #0,d7
.goose: move.w  d7,d0                           ; its place: every other to the left, every other to the right
        addq.w  #1,d0
        lsr.w   #1,d0
        move.w  d0,d2                           ; D2: how far behind the first
        mulu.w  #9,d2
        move.w  d0,d1
        mulu.w  #3,d1
        btst    #0,d7
        beq.s   .side
        neg.w   d1
.side:  moveq   #0,d3
        move.w  d6,d3
        lsr.w   #1,d3
        cmp.w   #AUTUMN,season
        bne.s   .home
        neg.w   d3
        add.w   #SW+8,d3
        add.w   d2,d3
        bra.s   .across
.home:  subq.w  #8,d3
        sub.w   d2,d3
.across: move.w d3,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  d6,d0
        lsr.w   #6,d0
        neg.w   d0
        add.w   #40,d0
        add.w   d1,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  frame,d0
        lsr.w   #4,d0
        add.w   d7,d0
        bsr.s   .bird
        addq.w  #1,d7
        cmp.w   #GEESE,d7
        bne.s   .goose
.rts:   rts
.bird:  and.w   #1,d0
        mulu.w  #15,d0
        add.l   #dots_bird,d0
        move.l  d0,SPR_IMAGE(a0)
        move.w  #5,SPR_W(a0)
        move.w  #3,SPR_H(a0)
        move.w  #40,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        rts

; --- What is pointed at, and the words ---------------------------------------------------------------------------------------------

; pointed: 0 nothing, 1 and on somebody, 100 and on a house
point:  tst.w   hint                            ; what the keys do, for a while
        beq.s   .nohint
        subq.w  #1,hint
        bne.s   .nohint
        bsr     no_words
.nohint: moveq  #0,d5
        tst.w   ptr_seen                        ; (not if the mouse has been still for long)
        beq     .is
        subq.w  #1,ptr_seen
        move.w  ptr_x,d0
        move.w  ptr_y,d1
        lea     order,a0                        ; the nearest of them
        move.w  shown,d7
        beq.s   .house
        move.w  d7,d2
        lsl.w   #2,d2
        add.w   d2,a0
        subq.w  #1,d7
.each:  move.l  -(a0),a5
        movem.w PE_BOX(a5),d2-d4/d6
        tst.w   d6
        beq.s   .not
        subq.w  #3,d2
        addq.w  #3,d4
        subq.w  #2,d3
        addq.w  #3,d6
        cmp.w   d2,d0
        blt.s   .not
        cmp.w   d4,d0
        bgt.s   .not
        cmp.w   d3,d1
        blt.s   .not
        cmp.w   d6,d1
        bgt.s   .not
        move.l  a5,d5
        sub.l   #persons,d5
        divu.w  #PE_BYTES,d5
        and.l   #$FFFF,d5
        cmp.w   #ENGINE,d5
        bls.s   .one
        moveq   #ENGINE,d5
.one:   addq.w  #1,d5
        bra.s   .is
.not:   dbf     d7,.each
.house: lsr.w   #2,d0
        lsr.w   #2,d1
        mulu.w  #SW/4,d1
        add.w   d0,d1
        move.l  scene+VI_NAMES,a0
        add.l   #scene,a0
        moveq   #0,d5
        move.b  (a0,d1.w),d5
        beq.s   .is
        add.w   #100,d5
.is:    ; has it changed, or what is said of it?
        sub.l   a1,a1                           ; A1: what is said
        cmp.w   #100,d5
        bhs.s   .words
        move.w  d5,d0
        beq.s   .words
        subq.w  #1,d0
        mulu.w  #PE_BYTES,d0
        lea     persons,a5
        add.l   d0,a5
        move.l  PE_LINE(a5),a1
        tst.w   PE_FOLLOWS(a5)
        bne.s   .words
        move.l  EN_TEXT(a1),a1
.words: cmp.w   pointed,d5
        bne.s   .new
        cmp.l   says,a1
        bne.s   .new
        rts
.new:   clr.w   hint
        move.w  d5,pointed
        move.l  a1,says
        ; the words anew: a name, and up to three rows
        bsr     no_words
        tst.w   d5
        beq     .rts
        cmp.w   #100,d5
        bhs.s   .ahouse
        move.w  d5,d0
        subq.w  #1,d0
        mulu.w  #PE_BYTES,d0
        lea     persons,a5
        add.l   d0,a5
        move.l  PE_NAME(a5),a0
        move.l  says,a4
        tst.w   PE_FOLLOWS(a5)
        beq.s   .tell
        move.l  PE_IS(a5),a4
        bra.s   .tell
.ahouse: sub.w  #100,d5
        lsl.w   #3,d5
        lea     houses,a5
        add.w   d5,a5
        move.l  (a5),a0
        move.l  4(a5),a4
.tell:  move.w  #316,row_y
        cmp.l   #0,a4
        beq.s   .name
        movem.l a0/a4,-(sp)
        bsr     rows_of                         ; → how many rows that is
        movem.l (sp)+,a0/a4
        mulu.w  #20,d0
        neg.w   d0
        add.w   #334,d0
        move.w  d0,row_y
.name:  cmp.l   #0,a0
        beq.s   .noname
        move.w  #C_NAME,d3
        bsr     one_row
        add.w   #20,row_y
.noname: move.l a4,d0
        beq.s   .rts
.row:   move.l  a4,a0
        move.w  #C_WORD,d3
        bsr     one_row                         ; → A0 = the rest, or 0
        add.w   #20,row_y
        move.l  a0,a4
        move.l  a0,d0
        bne.s   .row
.rts:   rts

no_words:
        lea     VID+VID_SPRITE+(SPR_WORDS*VID_SPRITE_SIZE),a0
        move.l  a0,word_next
        move.l  #word_images,word_image
        moveq   #WORDS_N-1-TIME_N,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        rts

; When it starts: the day, and what the keys do
hint_shown:
        move.w  #540,hint
        move.w  #400,told
        bsr.s   no_words
        move.w  #294,row_y
        lea     hint_name,a0
        move.w  #C_NAME,d3
        bsr     one_row
        add.w   #20,row_y
        lea     hint_keys,a0
        move.w  #C_WORD,d3
        bsr     one_row
        add.w   #20,row_y
        lea     hint_now,a0
        move.w  #C_WORD,d3
        bra     one_row

; The text at A4, to the end of its line → D0 = how many rows it takes
rows_of:
        move.l  a4,a0
        moveq   #0,d0
.row:   addq.w  #1,d0
        move.w  d0,-(sp)
        bsr     cut_row
        move.w  (sp)+,d0
        move.l  a0,d1
        bne.s   .row
        rts

; The next row of the text at A0 to `row`, broken at a space → A0 = the rest, or 0. Changes D0 – D4, A1 – A3
ROW_MOST        equ     41
cut_row:
        lea     row,a1
        sub.l   a2,a2                           ; the last space: in the row, in the text
        moveq   #0,d4
.spaces: cmp.b  #' ',(a0)
        bne.s   .letter
        addq.l  #1,a0
        bra.s   .spaces
.letter: move.b (a0),d0
        beq.s   .last
        cmp.b   #10,d0
        beq.s   .last
        cmp.b   #13,d0
        beq.s   .last
        cmp.b   #' ',d0
        bne.s   .in
        move.l  a1,a2
        move.l  a0,a3
.in:    move.b  d0,(a1)+
        addq.l  #1,a0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .letter
        addq.w  #1,d4
        cmp.w   #ROW_MOST,d4
        bls.s   .letter
        move.l  a2,d0
        beq.s   .ends
        clr.b   (a2)
        move.l  a3,a0
        rts
.last:  sub.l   a0,a0
.ends:  clr.b   (a1)
        rts

; A row of the text at A0, colour D3, in the middle at row_y → A0 = the rest, or 0
one_row:
        move.l  a4,-(sp)
        bsr.s   .row
        move.l  (sp)+,a4
        rts
.row:   move.w  d3,-(sp)
        bsr     cut_row
        move.w  (sp)+,d3
        move.l  a0,-(sp)
        lea     row,a0
        move.l  word_next,a4
        cmp.l   #VID+VID_SPRITE+((SPR_WORDS+WORDS_N-TIME_N-4)*VID_SPRITE_SIZE),a4
        bhi.s   .full
        move.l  a4,-(sp)
        bsr     words
        move.l  (sp)+,a4
        move.w  d0,d2
        lsr.w   #1,d0
        neg.w   d0
        add.w   #SW/2,d0
        move.w  row_y,d5
        bsr     place_words
.full:  move.l  (sp)+,a0
        rts

; The sprites from A4 on, for words D2 pixels wide, put at D0, D5
place_words:
        move.w  d2,d3
        add.w   #32,d0                          ; (twice the size, from their middle)
.one:   move.w  d0,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a4)
        move.w  d5,d1
        addq.w  #7,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a4)
        lea     VID_SPRITE_SIZE(a4),a4
        add.w   #128,d0
        sub.w   #128,d3
        bgt.s   .one
        rts

; Text A0 in colour D3 with a dark edge, twice the size of the ROM's letters, as sprites from word_next on (64 pixels
; each), not yet placed → D0 = how wide it is on the screen
words:  movem.l d1-d7/a0-a4,-(sp)
        move.w  d3,-(sp)
        move.l  a0,-(sp)
        lea     canvas,a0
        move.w  #(256*14/4)-1,d1
.clear: clr.l   (a0)+
        dbf     d1,.clear
        lea     canvas,a0
        move.l  #256,d1
        move.l  #256,d2
        moveq   #14,d3
        rom     ROM_GFXCANVAS
        lea     edge,a3
.edge:  move.w  (a3)+,d1
        bmi.s   .inked
        move.w  (a3)+,d2
        ext.l   d1
        ext.l   d2
        move.l  (sp),a0
        moveq   #C_INK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra.s   .edge
.inked: move.l  (sp)+,a0
        moveq   #0,d3
        move.w  (sp)+,d3
        moveq   #1,d1
        moveq   #2,d2
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.w  #255,d6
.column: lea    canvas,a0
        add.w   d6,a0
        moveq   #13,d0
.look:  tst.b   (a0)
        bne.s   .wide
        lea     256(a0),a0
        dbf     d0,.look
        dbf     d6,.column
.wide:  addq.w  #1,d6
        move.w  d6,d5
        lea     canvas,a2
.piece: move.l  word_next,a0
        move.l  word_image,a1
        move.l  a1,SPR_IMAGE(a0)
        move.l  a2,a3
        moveq   #13,d0
.row:   moveq   #15,d7
.four:  move.l  (a3)+,(a1)+
        dbf     d7,.four
        lea     256-64(a3),a3
        dbf     d0,.row
        move.l  a1,word_image
        clr.w   SPR_ALPHA(a0)
        move.w  #64,SPR_W(a0)
        move.w  #14,SPR_H(a0)
        move.l  #$20000,SPR_SCALEX(a0)
        move.l  #$20000,SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        move.l  #(-200<<16),SPR_Y(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        move.l  a0,word_next
        lea     64(a2),a2
        sub.w   #64,d6
        bgt.s   .piece
        moveq   #0,d0
        move.w  d5,d0
        add.w   d0,d0
        movem.l (sp)+,d1-d7/a0-a4
        rts

; The day and the time, above, when time flies or has just come back, and when the mouse has moved: "Thursday 24 December 19.42".
; The day is made only when it is another one: letters with an edge take a while
TIME_N          equ     5
DAY_N           equ     3                       ; its sprites; the rest are the clock's
CLOCK_W         equ     54                      ; as wide as that is most often
words_shown:
        tst.w   ptr_seen
        beq.s   .still
        cmp.w   #150,ptr_seen
        blo.s   .still
        move.w  #100,told
.still: tst.b   opts+OPT_SHOWN                  ; (or always)
        beq.s   .seldom
        move.w  #2,told
.seldom: lea    VID+VID_SPRITE+((SPR_WORDS+WORDS_N-TIME_N)*VID_SPRITE_SIZE),a4
        tst.w   told
        bne.s   .tells
        tst.w   told_now
        beq.s   .rts
        clr.w   told_now
        move.l  #-1,told_day
        moveq   #TIME_N-1,d0
.off:   clr.w   SPR_CTRL(a4)
        lea     VID_SPRITE_SIZE(a4),a4
        dbf     d0,.off
.rts:   rts
.tells: subq.w  #1,told
        move.w  minute,d0                       ; (only when it is another one)
        addq.w  #1,d0
        cmp.w   told_now,d0
        beq.s   .rts
        tst.w   speed                           ; (when time flies it is always another one: now and then will do)
        beq.s   .anew
        moveq   #3,d1                           ; (not in the same frame as `heavens`)
        and.w   frame,d1
        subq.w  #2,d1
        bne.s   .rts
.anew:  move.l  today,d1
        cmp.l   told_day,d1
        beq     .clock
        move.l  d1,told_day
        lea     row,a1
        move.w  week_is,d0
        lea     week_names,a0
        bsr     .name
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  day_is,d0
        bsr     .number
        move.b  #' ',(a1)+
        move.w  month_is,d0
        subq.w  #1,d0
        lea     month_names,a0
        bsr     .name
        clr.b   (a1)
        move.l  #time_images,d1
        lea     DAY_N*VID_SPRITE_SIZE(a4),a3
        bsr     .print
        move.w  d0,day_wide
        move.w  d0,d2
        bsr.s   .left
        move.w  #-1,told_now                    ; (the clock in the next frame)
        moveq   #8,d5
        bra     place_words
.left:  move.w  #SW-16-CLOCK_W,d0               ; where the two begin
        sub.w   day_wide,d0
        asr.w   #1,d0
        rts
.clock: move.w  d0,told_now
        lea     row,a1
        moveq   #0,d0
        move.w  minute,d0
        divu.w  #60,d0
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        bsr     .number
        move.b  #'.',(a1)+
        move.l  (sp)+,d0
        swap    d0
        and.l   #$FFFF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        tst.w   by_itself                       ; (it flies till F is pressed again)
        beq.s   .walks
        move.b  #' ',(a1)+
        move.b  #'>',(a1)+
        move.b  #'>',(a1)+
.walks: clr.b   (a1)
        lea     TIME_N*VID_SPRITE_SIZE(a4),a3
        lea     DAY_N*VID_SPRITE_SIZE(a4),a4
        move.l  #time_images+(DAY_N*64*14),d1
        bsr.s   .print
        move.w  d0,d2
        bsr.s   .left
        add.w   day_wide,d0
        add.w   #16,d0
        moveq   #8,d5
        bra     place_words
; (`row` in the sprites from A4 to A3, their pictures at D1 → D0 = how wide it is)
.print: move.l  word_next,-(sp)
        move.l  word_image,-(sp)
        move.l  a4,word_next
        move.l  d1,word_image
        lea     row,a0
        move.w  #C_WORD,d3
        bsr     words
        move.l  word_next,a0                    ; (what is left of a longer one)
.clear: cmp.l   a3,a0
        bhs.s   .cleared
        clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        bra.s   .clear
.cleared:
        move.l  (sp)+,word_image
        move.l  (sp)+,word_next
        rts
; (name D0 of those at A0; number D0, one or two digits)
.name:  tst.w   d0
        beq.s   .copy
.skip:  tst.b   (a0)+
        bne.s   .skip
        subq.w  #1,d0
        bne.s   .skip
.copy:  move.b  (a0)+,d1
        beq.s   .end
        move.b  d1,(a1)+
        bra.s   .copy
.end:   rts
.number: divu.w #10,d0
        tst.w   d0
        beq.s   .one
        add.b   #'0',d0
        move.b  d0,(a1)+
.one:   swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        rts

pointer:
        lea     VID+VID_SPRITE+(SPR_POINTER*VID_SPRITE_SIZE),a0
        clr.w   SPR_CTRL(a0)
        move.w  ptr_seen,d2
        beq.s   .rts
        move.w  ptr_x,d0
        subq.w  #2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  ptr_y,d0
        subq.w  #2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.l  #dot_point,SPR_IMAGE(a0)
        move.w  #5,SPR_W(a0)
        move.w  #5,SPR_H(a0)
        moveq   #0,d0                           ; (it fades when it is not used)
        cmp.w   #50,d2
        bhs.s   .all
        move.w  #250,d0
        mulu.w  #5,d2
        sub.w   d2,d0
.all:   move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.rts:   rts

; --- The clockmaker's drawer ------------------------------------------------------------------------------------------------------------
;
; Left, right, left, right, up, up, down, as in the games. The village goes on beside it, in the time and the weather it gets:
; up and down choose a line, left and right change it (and go on as long as they are held), Space does what it says, Esc is out
; of it again.

OPT_PACE        equ     0                       ; how fast time goes, when it is not the computer's: `paces`
OPT_WEATHER     equ     1                       ; 0 as it comes, or `weathers`
OPT_SHOWN       equ     2                       ; 1: the day and the time are always to be seen
OPT_SOUND       equ     3                       ; 1: heard
OPTS            equ     4
PACE_REAL       equ     1                       ; as it goes
OPTS_MAGIC      equ     $4C484F31               ; "LHO1"

KE_LEFT         equ     0                       ; `held` and `fresh`: bits
KE_RIGHT        equ     1
KE_UP           equ     2
KE_DOWN         equ     3
KE_NOW          equ     4
KE_ESC          equ     5
KE_FAST         equ     6
KE_SEASON       equ     8
KE_BACK         equ     7                       ; (a controller's B: out of the drawer, but not out of the village)

MI_LABEL        equ     0                       ; a line of it: its words, …
MI_CHANGE       equ     4                       ; … what changes it (D1 = 1 or -1, A2 = the line), …
MI_VALUE        equ     8                       ; … what tells how it is (→ A0; 0: it is something to do, with Space), …
MI_OPT          equ     12                      ; … for a setting which one, how many values, their names
MI_COUNT        equ     14
MI_NAMES        equ     16
MI_SIZE         equ     20

MENU_W          equ     170                     ; (twice that on the screen)
MENU_H          equ     152
MENU_X          equ     10
MENU_Y          equ     42
MENU_ACROSS     equ     3                       ; its sprites, 64 x 64 each
MENU_DOWN       equ     3
MENU_LINE       equ     (MENU_ACROSS*64)
CODE_LEN        equ     7

; D0 = fresh → Z clear: the code has just been keyed. Changes D0 – D2, A0, A1
code_step:
        moveq   #KE_LEFT,d1
.which: btst    d1,d0
        bne.s   .key
        addq.w  #1,d1
        cmp.w   #KE_DOWN,d1
        bls.s   .which
        moveq   #0,d1
        rts
.key:   lea     code_keys,a0                    ; the last ones, the newest last
        moveq   #CODE_LEN-2,d2
.shift: move.b  1(a0),(a0)+
        dbf     d2,.shift
        addq.b  #1,d1
        move.b  d1,(a0)
        lea     code_keys,a0
        lea     the_code,a1
        moveq   #CODE_LEN-1,d2
.same:  cmpm.b  (a0)+,(a1)+
        bne.s   .no
        dbf     d2,.same
        moveq   #1,d1
        rts
.no:    moveq   #0,d1
        rts

menu_open:
        clr.b   code_keys+CODE_LEN-1            ; (next time from its start)
        clr.w   by_itself
        clr.w   hint
        clr.w   pointed
        clr.l   says
        clr.w   menu_line
        clr.w   menu_held
        move.w  #2,menu_dirty
        move.w  #1,service
        bsr     no_words
        tst.w   is_now                          ; (the code's arrows have moved the time a little: it was now, so it is)
        bne.s   .now
        cmp.b   #PACE_REAL,opts+OPT_PACE
        bne.s   .now
        bsr     real_day
        cmp.l   today,d0
        bne.s   .now
        fmove.d now_sec,fp0
        fsub.l  real_sec,fp0
        fabs.x  fp0,fp0
        fcmp.s  #300.0,fp0
        fbgt    .now
        move.w  #1,is_now
.now:   bra     tick

menu_close:
        clr.w   service
        bsr     no_words
        bsr     tick
        bra     save_options

; Every frame it is open, before the time is told: what is pressed
menu_keys:
        move.w  fresh,d5
        move.w  held,d0                         ; left or right held: on and on
        and.w   #(1<<KE_LEFT)|(1<<KE_RIGHT),d0
        bne.s   .held
        clr.w   menu_held
        bra.s   .once
.held:  addq.w  #1,menu_held
        cmp.w   #24,menu_held
        blo.s   .once
        subq.w  #4,menu_held
        or.w    d0,d5
.once:  tst.w   d5
        bne.s   .some
        rts
.some:  btst    #KE_ESC,d5
        bne.s   menu_close
        btst    #KE_BACK,d5
        bne.s   menu_close
        move.w  menu_line,d6
        btst    #KE_UP,d5
        beq.s   .noup
        subq.w  #1,d6
        bpl.s   .noup
        moveq   #MENU_ITEMS-1,d6                ; round to the last
.noup:  btst    #KE_DOWN,d5
        beq.s   .nodown
        addq.w  #1,d6
        cmp.w   #MENU_ITEMS,d6
        blo.s   .nodown
        moveq   #0,d6
.nodown: cmp.w  menu_line,d6
        beq.s   .same
        move.w  d6,menu_line
        move.w  #1,menu_dirty
        bsr     tick
.same:  mulu.w  #MI_SIZE,d6
        lea     menu_items,a2
        add.l   d6,a2
        moveq   #1,d1
        tst.l   MI_VALUE(a2)
        beq.s   .todo
        btst    #KE_RIGHT,d5
        bne.s   .change
        btst    #KE_NOW,d5
        bne.s   .change
        moveq   #-1,d1
        btst    #KE_LEFT,d5
        bne.s   .change
        rts
.todo:  btst    #KE_NOW,d5
        bne.s   .change
        rts
.change: move.w #1,menu_dirty
        move.l  MI_CHANGE(a2),a0
        jsr     (a0)
; Otto's clocks, one of them
tick:   tst.b   opts+OPT_SOUND
        beq.s   .rts
        lea     AUD+((VOICE+V_TICK)*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        move.l  #98<<16,AUD_PITCH(a0)
        move.l  #6<<16,AUD_VOLUME(a0)
        move.l  #1<<16,AUD_ATTACK(a0)
        move.l  #28<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #20<<16,AUD_RELEASE(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        clr.l   AUD_PAN(a0)
        move.l  #(20<<16),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
.rts:   rts

; What changes a line: D1 = 1 or -1, A2 = the line
change_clock:
        eor.w   #1,is_now
        beq.s   .rts
        move.b  #PACE_REAL,opts+OPT_PACE
.rts:   rts

; … the next season, or the one before: to a day in the middle of it
change_season:
        moveq   #0,d0
        move.w  year_is,d0
        move.w  season_wanted,d3
        add.w   d1,d3
        and.w   #3,d3
        tst.w   d1
        bmi.s   .before
        cmp.w   #SPRING,d3                      ; (from December on to the next year's spring)
        bne.s   .there
        cmp.w   #12,month_is
        bne.s   .there
        addq.w  #1,d0
        bra.s   .there
.before: tst.w  d3
        beq.s   .last
        cmp.w   #AUTUMN,d3
        bne.s   .there
        cmp.w   #12,month_is
        beq.s   .there
.last:  subq.w  #1,d0
.there: clr.w   is_now
        lea     season_visits,a0
        moveq   #0,d1
        move.w  (a0,d3.w*4),d1
        moveq   #0,d2
        move.w  2(a0,d3.w*4),d2
        bra     set_date

change_year:
        moveq   #0,d0
        move.w  year_is,d0
        add.w   d1,d0
        moveq   #0,d1
        move.w  month_is,d1
        bra.s   change_date

change_month:
        moveq   #0,d0
        move.w  year_is,d0
        add.w   month_is,d1
        bne.s   .notbefore
        moveq   #12,d1
        subq.w  #1,d0
.notbefore: cmp.w #12,d1
        bls.s   .in
        moveq   #1,d1
        addq.w  #1,d0
.in:    ext.l   d1
change_date:
        clr.w   is_now
        moveq   #0,d2
        move.w  day_is,d2
        bra     set_date

change_day:
        clr.w   is_now
        ext.l   d1
        add.l   d1,today
        bra     new_day

change_hour:
        muls.w  #3600,d1
        bra.s   change_time
change_minute:
        muls.w  #60,d1
change_time:
        clr.w   is_now
        fmove.d now_sec,fp0
        fadd.l  d1,fp0
        bra     to_time

change_pace:
        bsr.s   change_opt
        cmp.b   #PACE_REAL,opts+OPT_PACE        ; (the computer's clock goes at one pace only)
        beq.s   .rts
        clr.w   is_now
.rts:   rts

change_opt:
        lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d0
        move.b  (a0),d0
        add.w   d1,d0
        cmp.w   MI_COUNT(a2),d0                 ; (-1 is too large as well)
        bhs.s   .rts
        move.b  d0,(a0)
.rts:   rts

; Everything as it came
default_options:
        lea     opts_default,a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy
        move.w  #1,is_now
        rts

; How a line is → A0. Changes D0 – D2, A1
value_clock:
        lea     txt_computers,a0
        tst.w   is_now
        bne.s   .rts
        lea     txt_own,a0
.rts:   rts
value_season:
        move.w  season_wanted,d0
        lea     tn_season,a0
        move.l  (a0,d0.w*4),a0
        rts
value_year:
        move.w  year_is,d0
        moveq   #1,d1
        bra.s   digits
value_month:
        move.w  month_is,d0
        subq.w  #1,d0
        lea     month_names,a0
.name:  tst.w   d0
        beq.s   .rts
.skip:  tst.b   (a0)+
        bne.s   .skip
        subq.w  #1,d0
        bra.s   .name
.rts:   rts
value_day:
        move.w  day_is,d0
        moveq   #1,d1
        bra.s   digits
value_hour:
        moveq   #0,d0
        move.w  minute,d0
        divu.w  #60,d0
        moveq   #1,d1
        bra.s   digits
value_minute:
        moveq   #0,d0
        move.w  minute,d0
        divu.w  #60,d0
        swap    d0
        moveq   #2,d1
; D0, at least D1 digits of it → A0
digits: lea     word_now+15,a0
        clr.b   (a0)
.digit: and.l   #$FFFF,d0
        divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,-(a0)
        swap    d0
        subq.w  #1,d1
        tst.w   d0
        bne.s   .digit
        tst.w   d1
        bgt.s   .digit
        rts
value_opt:
        lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d0
        move.b  (a0),d0
        move.l  MI_NAMES(a2),a0
        move.l  (a0,d0.w*4),a0
        rts

; Every frame it is open: its words, when they are others
menu_shown:
        move.w  #60,told
        tst.w   menu_dirty
        bne.s   .draw
        move.w  minute,d0
        cmp.w   menu_minute,d0
        beq.s   .rts
        moveq   #3,d1                           ; (when time flies: now and then)
        and.w   frame,d1
        subq.w  #3,d1
        beq.s   .draw
.rts:   rts
.draw:  move.w  minute,menu_minute
        lea     menu_canvas,a0
        move.l  #MENU_LINE,d1
        move.l  #MENU_W,d2
        move.l  #MENU_H,d3
        rom     ROM_GFXCANVAS
        cmp.w   #2,menu_dirty                   ; just opened: all of it
        bne.s   .lines
        moveq   #0,d1
        moveq   #0,d2
        move.l  #MENU_W,d3
        move.l  #MENU_H,d4
        moveq   #C_PANEL,d5
        rom     ROM_GFXFILL
        lea     menu_canvas,a0                  ; (its corners are a little round)
        clr.w   (a0)
        clr.w   MENU_W-2(a0)
        clr.b   MENU_LINE(a0)
        clr.b   MENU_LINE+MENU_W-1(a0)
        add.l   #(MENU_H-1)*MENU_LINE,a0
        clr.w   (a0)
        clr.w   MENU_W-2(a0)
        clr.b   -MENU_LINE(a0)
        clr.b   -MENU_LINE+MENU_W-1(a0)
        lea     txt_menu,a0
        moveq   #3,d6
        moveq   #C_NAME,d3
        moveq   #1,d5
        bsr     menu_text
        lea     txt_menu_keys,a0
        move.w  #MENU_H-14,d6
        moveq   #C_DIM,d3
        moveq   #1,d5
        bsr     menu_text
        lea     menu_sums,a0
        moveq   #MENU_ITEMS-1,d0
.forget: clr.w  (a0)+
        dbf     d0,.forget
.lines: clr.w   menu_dirty
        lea     menu_items,a2
        moveq   #0,d7
.item:  sub.l   a4,a4                           ; A4: how it is, or 0
        move.l  MI_VALUE(a2),d0
        beq.s   .valued
        move.l  d0,a0
        jsr     (a0)
        move.l  a0,a4
.valued: moveq  #1,d4                           ; is it another line than it was? (a sum of its letters tells)
        cmp.w   menu_line,d7
        bne.s   .sum
        moveq   #2,d4
.sum:   move.l  a4,d0
        beq.s   .summed
        move.l  a4,a0
        moveq   #0,d0
.letter: move.b (a0)+,d0
        beq.s   .summed
        rol.w   #5,d4
        add.w   d0,d4
        bra.s   .letter
.summed: lea    menu_sums,a0
        cmp.w   (a0,d7.w*2),d4
        beq.s   .next
        move.w  d4,(a0,d7.w*2)
        move.w  d7,d6
        mulu.w  #10,d6
        add.w   #18,d6
        moveq   #C_PANEL,d5
        cmp.w   menu_line,d7
        bne.s   .plain
        moveq   #C_BAR,d5
.plain: moveq   #5,d1
        moveq   #0,d2
        move.w  d6,d2
        move.l  #MENU_W-10,d3
        moveq   #10,d4
        rom     ROM_GFXFILL
        subq.w  #1,d6
        moveq   #C_WORD,d3
        cmp.w   menu_line,d7
        bne.s   .ink
        moveq   #C_NAME,d3
.ink:   move.l  MI_LABEL(a2),a0
        moveq   #0,d5
        bsr     menu_text
        move.l  a4,d0
        beq.s   .next
        move.l  a4,a0
        moveq   #2,d5
        bsr     menu_text
.next:  lea     MI_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #MENU_ITEMS,d7
        blo     .item
        lea     menu_images,a1                  ; into its sprites
        lea     VID+VID_SPRITE+(SPR_WORDS*VID_SPRITE_SIZE),a0
        moveq   #0,d7
.down:  moveq   #0,d6
.across: move.l a1,SPR_IMAGE(a0)
        move.w  d7,d0
        mulu.w  #64*MENU_LINE,d0
        lea     menu_canvas,a3
        add.l   d0,a3
        move.w  d6,d0
        lsl.w   #6,d0
        add.w   d0,a3
        moveq   #63,d1
.row:   moveq   #3,d2
.four:  move.l  (a3)+,(a1)+
        move.l  (a3)+,(a1)+
        move.l  (a3)+,(a1)+
        move.l  (a3)+,(a1)+
        dbf     d2,.four
        lea     MENU_LINE-64(a3),a3
        dbf     d1,.row
        move.w  d6,d0
        lsl.w   #7,d0
        add.w   #MENU_X+32,d0                   ; (twice the size, from the middle)
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  d7,d0
        lsl.w   #7,d0
        add.w   #MENU_Y+32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        clr.w   SPR_ALPHA(a0)
        clr.w   SPR_ANGLE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        move.l  #$20000,SPR_SCALEX(a0)
        move.l  #$20000,SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d6
        cmp.w   #MENU_ACROSS,d6
        bne     .across
        addq.w  #1,d7
        cmp.w   #MENU_DOWN,d7
        bne     .down
        rts

; Text A0 in the drawer at line D6, colour D3; D5: 0 from the left, 1 in the middle, 2 to the right. Changes D0, D1, D2, D4
menu_text:
        moveq   #10,d2
        tst.w   d5
        beq.s   .there
        move.l  a0,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,a0
        move.l  #MENU_W-10,d2
        cmp.w   #2,d5
        beq.s   .right
        move.l  #MENU_W,d2
        sub.l   d0,d2
        lsr.l   #1,d2
        bra.s   .there
.right: sub.l   d0,d2
.there: move.l  d2,d1
        moveq   #0,d2
        move.w  d6,d2
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; The settings from littlehours.cfg; none there, or not settings: as they come
load_options:
        lea     name_cfg,a0
        lea     opts_file,a1
        moveq   #4+OPTS,d1
        rom     ROM_LOAD
        cmp.l   #4+OPTS,d0
        bne     default_options
        cmp.l   #OPTS_MAGIC,opts_file
        bne     default_options
        lea     opts,a0                         ; each one of its values?
        lea     opts_most,a1
        moveq   #OPTS-1,d1
.opt:   move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bhi     default_options
        dbf     d1,.opt
        rts

save_options:
        move.l  #OPTS_MAGIC,opts_file
        lea     name_cfg,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .rts
        move.l  d0,d1
        lea     opts_file,a0
        moveq   #4+OPTS,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.rts:   rts

random: move.l  seed,d0
        movem.l d1-d2,-(sp)
        move.l  d0,d1
        moveq   #13,d2
        lsl.l   d2,d1
        eor.l   d1,d0
        move.l  d0,d1
        moveq   #17,d2
        lsr.l   d2,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,seed
        movem.l (sp)+,d1-d2
        rts

; --- Sounds ---------------------------------------------------------------------------------------------------------------------------

VOICE           equ     0
VOICES          equ     14
V_WIND          equ     0
V_BELL          equ     1                       ; three
V_CHUFF         equ     4
V_WHISTLE       equ     5                       ; two
V_TICK          equ     7                       ; (the drawer's)
V_RAIN          equ     8
V_BIRD          equ     9                       ; two
V_BANG          equ     11                      ; two: the fireworks
V_FIDDLE        equ     13                      ; the wedding's fiddle

sounds: tst.b   opts+OPT_SOUND
        bne.s   .heard
        tst.w   blows                           ; not a sound
        beq     .rts
        clr.w   blows
        clr.w   strikes
        lea     AUD+(VOICE*AUD_VOICE),a0
        moveq   #VOICES-1,d0
.hush:  move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.hush
        rts
.heard: ; the wind: always a little
        lea     AUD+((VOICE+V_WIND)*AUD_VOICE),a0
        tst.w   blows
        bne     .blows
        move.w  #1,blows
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        move.l  #106<<16,AUD_PITCH(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #900<<16,AUD_ATTACK(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #900<<16,AUD_RELEASE(a0)
        clr.l   AUD_VOLUME(a0)
        move.l  #300<<16,AUD_CUTOFF(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD+((VOICE+V_RAIN)*AUD_VOICE),a1
        move.l  #WAVE_NOISE,AUD_WAVE(a1)
        move.l  #106<<16,AUD_PITCH(a1)
        move.l  #FILTER_BAND,AUD_FILTER(a1)
        move.l  #900<<16,AUD_ATTACK(a1)
        move.l  #100<<16,AUD_SUSTAIN(a1)
        move.l  #900<<16,AUD_RELEASE(a1)
        clr.l   AUD_VOLUME(a1)
        move.l  #2600<<16,AUD_CUTOFF(a1)
        move.l  #CMD_KEYON,AUD_CMD(a1)
.blows: move.w  frame,d0
        lsr.w   #3,d0
        and.w   #63,d0
        lea     sines,a1
        move.b  (a1,d0.w),d1
        ext.w   d1
        move.w  frame,d0
        mulu.w  #5,d0
        lsr.l   #6,d0
        and.w   #63,d0
        move.b  (a1,d0.w),d2
        ext.w   d2
        add.w   d2,d1                           ; -254 – 254
        add.w   #300,d1
        fmove.s cloudy,fp0
        fmul.s  #5.0,fp0
        fadd.s  #3.0,fp0
        fmove.w d1,fp1
        fmul.x  fp1,fp0
        fmul.s  #220.0,fp0
        fmove.l fp0,d0
        move.l  d0,AUD_VOLUME(a0)
        ext.l   d1
        add.l   #160,d1
        swap    d1
        clr.w   d1
        move.l  d1,AUD_CUTOFF(a0)
        fmove.s snowing,fp0                     ; the rain (the snow makes no sound)
        tst.w   season
        bne.s   .rains
        fmove.s #0.0,fp0
.rains: fmul.s  #560000.0,fp0
        fmove.l fp0,d0
        move.l  d0,AUD+((VOICE+V_RAIN)*AUD_VOICE)+AUD_VOLUME
        bsr     calls
        ; the church: the hours, and once at half past; not while time flies
        move.w  minute,d0
        cmp.w   rung,d0
        beq.s   .rung
        move.w  rung,d2
        move.w  d0,rung
        tst.w   speed
        bne.s   .rung
        cmp.w   #-1,d2                          ; (not at once when it starts)
        beq.s   .rung
        ext.l   d0
        divu.w  #60,d0
        move.l  d0,d1
        swap    d1
        cmp.w   #30,d1
        beq.s   .half
        tst.w   d1
        bne.s   .rung
        move.w  d0,d1                           ; as many as the clock shows
        cmp.w   #12,d1
        bls.s   .twelve
        sub.w   #12,d1
.twelve: tst.w  d1
        bne.s   .strikes
        moveq   #12,d1
.strikes: move.w d1,strikes
        move.w  #120,strike_in                  ; (two seconds late)
        bra.s   .rung
.half:  move.w  #1,strikes
        move.w  #120,strike_in
.rung:  tst.w   strikes
        beq.s   .quiet
        subq.w  #1,strike_in
        bgt.s   .quiet
        move.w  #135,strike_in
        subq.w  #1,strikes
        lea     AUD+((VOICE+V_BELL)*AUD_VOICE),a0
        lea     bell,a1
        moveq   #2,d7
.part:  move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_SINE,AUD_WAVE(a0)
        move.l  (a1)+,AUD_PITCH(a0)
        move.l  (a1)+,AUD_VOLUME(a0)
        move.l  #2<<16,AUD_ATTACK(a0)
        move.l  (a1)+,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #400<<16,AUD_RELEASE(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #(24<<16),AUD_PAN(a0)
        move.l  #(60<<16),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d7,.part
.quiet: bsr     wedding
        ; the train: it puffs by how fast it goes, and whistles when it is near
        tst.w   train_here
        beq     .notrain
        tst.w   speed
        bne     .notrain
        fmove.s train_time,fp0
        lea     persons+(ENGINE*PE_BYTES),a5
        fmove.s PE_X(a5),fp1                    ; how far it has gone since the last frame
        fmove.x fp1,fp2
        fsub.s  train_was,fp1
        fmove.s fp2,train_was
        fabs.x  fp1,fp1
        fcmp.s  #6.0,fp1
        fbgt    .whistle
        fadd.s  puffed,fp1
        fcmp.s  #11.0,fp1
        fblt    .notyet
        fmove.s #0.0,fp1
        lea     AUD+((VOICE+V_CHUFF)*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        move.l  #106<<16,AUD_PITCH(a0)
        move.l  #5<<16,AUD_VOLUME(a0)
        move.l  #12<<16,AUD_ATTACK(a0)
        move.l  #150<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #100<<16,AUD_RELEASE(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #900<<16,AUD_CUTOFF(a0)
        move.w  PE_SX(a5),d0
        sub.w   #SW/2,d0
        muls.w  #9000,d0
        move.l  d0,AUD_PAN(a0)
        move.l  #(40<<16),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
.notyet: fmove.s fp1,puffed
.whistle: fcmp.s #5.0,fp0
        fblt    .notrain
        fcmp.s  #6.0,fp0
        fbgt    .blown
        tst.w   whistled
        bne.s   .rts
        move.w  #60,whistled
        lea     AUD+((VOICE+V_WHISTLE)*AUD_VOICE),a0
        lea     whistle,a1
        moveq   #1,d7
.pipe:  move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        move.l  (a1)+,AUD_PITCH(a0)
        move.l  #3<<16,AUD_VOLUME(a0)
        move.l  #90<<16,AUD_ATTACK(a0)
        move.l  #1100<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #300<<16,AUD_RELEASE(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #2200<<16,AUD_CUTOFF(a0)
        move.l  #(80<<16),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d7,.pipe
        bra.s   .rts
.blown: clr.w   whistled
.notrain:
.rts:   rts

; Birds, and what else can be heard: one call at a time (its notes: pitch, how loud, how long, frames till the next), and then
; it is quiet for a while. Which it can be: eight for each season's day and night, 0 none
calls:  tst.w   call_in
        beq.s   .now
        subq.w  #1,call_in
        rts
.now:   move.l  call_at,d0
        bne     .note
        bsr     random                          ; how long till the next
        and.w   #255,d0
        add.w   #70,d0
        move.w  d0,call_in
        tst.w   speed                           ; (not while time flies, and not in the rain)
        bne     .rts
        fmove.s snowing,fp0
        fcmp.s  #0.12,fp0
        fbgt    .rts
        move.w  season,d1
        lsl.w   #6,d1
        fmove.s sun_up,fp0
        fcmp.s  #-5.0,fp0
        fbge    .day
        add.w   #32,d1
.day:   bsr     random
        and.w   #7,d0
        lsl.w   #2,d0
        add.w   d1,d0
        lea     who_calls,a0
        move.l  (a0,d0.w),d0
        beq.s   .rts
        cmp.l   #call_cuckoo,d0                 ; (that one comes in May, and is quiet from July on)
        bne.s   .calls
        cmp.w   #5,month_is
        beq.s   .calls
        cmp.w   #6,month_is
        bne.s   .rts
.calls: move.l  d0,call_at
        bsr     random                          ; from where
        and.l   #127,d0
        sub.l   #64,d0
        swap    d0
        clr.w   d0
        move.l  d0,call_pan
        clr.w   call_in
.rts:   rts
.note:  move.l  d0,a1
        eor.w   #1,call_voice
        move.w  call_voice,d0
        add.w   #VOICE+V_BIRD,d0
        mulu.w  #AUD_VOICE,d0
        lea     AUD,a0
        add.l   d0,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_SINE,AUD_WAVE(a0)
        moveq   #0,d1
        move.b  (a1)+,d1
        cmp.w   #106,d1                         ; (crickets and frogs are not as soft)
        bhs.s   .rough
        cmp.w   #50,d1
        bhi.s   .soft
.rough: move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
.soft:  swap    d1
        move.l  d1,AUD_PITCH(a0)
        moveq   #0,d1
        move.b  (a1)+,d1
        moveq   #15,d0
        lsl.l   d0,d1
        move.l  d1,AUD_VOLUME(a0)
        move.l  #5<<16,AUD_ATTACK(a0)
        moveq   #0,d1
        move.b  (a1)+,d1
        mulu.w  #10,d1
        swap    d1
        move.l  d1,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_RELEASE(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  call_pan,AUD_PAN(a0)
        move.l  #(90<<16),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        moveq   #0,d0
        move.b  (a1)+,d0                        ; frames till the next, 0: that was all
        move.w  d0,call_in
        move.l  a1,call_at
        tst.w   d0
        bne     .rts
        clr.l   call_at
        move.w  #40,call_in
        rts

        data

who_calls:  dc.l    0,0,0,0,0,0,call_tit,0
            dc.l    0,0,0,0,call_owl,0,0,0
            dc.l    call_chirp,call_tit,call_trill,call_blackbird,call_chirp,call_cuckoo,call_tit,call_blackbird
            dc.l    0,call_owl,0,call_frog,call_frog,0,0,call_frog
            dc.l    call_chirp,call_swallow,call_trill,call_blackbird,call_swallow,call_cuckoo,0,call_chirp
            dc.l    call_cricket,call_cricket,call_cricket,call_cricket,call_blackbird,call_cricket,call_cricket,0
            dc.l    0,call_tit,0,call_chirp,0,call_tit,0,0
            dc.l    0,call_owl,0,0,call_owl,0,0,0
; (a note: its pitch, how loud – 6 is as loud as the whistle –, how long in hundredths of a second, frames till the next)
call_chirp: dc.b    98,6,5,6, 101,7,5,6, 98,6,5,6, 103,8,9,0
call_trill: dc.b    96,5,4,4, 99,6,4,4, 96,6,4,4, 99,7,4,4, 96,7,4,4, 99,7,4,4, 96,6,4,4, 99,5,4,4, 94,6,12,0
call_tit:   dc.b    100,7,8,9, 96,7,10,13, 100,7,8,9, 96,7,10,13, 100,6,8,9, 96,6,10,0
call_blackbird: dc.b 84,7,18,13, 88,7,12,9, 86,7,12,9, 91,8,24,17, 89,6,9,7, 98,4,5,5, 101,4,5,5, 97,4,6,0
call_swallow: dc.b  97,4,4,3, 100,5,4,3, 95,5,4,3, 102,5,4,4, 98,5,4,3, 94,4,4,3, 99,5,4,3, 103,5,4,3, 96,4,4,3, 92,5,14,0
call_cuckoo: dc.b   76,8,22,24, 72,8,34,52, 76,8,22,24, 72,8,34,52, 76,7,22,24, 72,7,34,0
call_owl:   dc.b    57,9,70,75, 57,6,14,13, 57,6,14,16, 57,10,90,0
call_frog:  dc.b    47,7,7,7, 47,8,7,7, 47,8,7,7, 46,7,9,34, 47,7,7,7, 47,8,7,7, 46,7,9,0
call_cricket: dc.b  110,3,3,4, 110,4,3,4, 110,4,3,15, 110,4,3,4, 110,4,3,4, 110,4,3,15, 110,4,3,4, 110,4,3,4, 110,4,3,15, 110,4,3,4, 110,4,3,4, 110,3,3,0
            even

; The keys and the controller's buttons, and what they are; hours of the day for 1 – 9, in minutes
key_list:   dc.b    $4F,KE_RIGHT, $50,KE_LEFT, $51,KE_DOWN, $52,KE_UP, $2C,KE_NOW, $28,KE_NOW, $29,KE_ESC, $09,KE_FAST, $16,KE_SEASON, 0
            even
button_list: dc.w   PAD_LEFT,KE_LEFT, PAD_RIGHT,KE_RIGHT, PAD_UP,KE_UP, PAD_DOWN,KE_DOWN, PAD_A,KE_NOW, PAD_B,KE_BACK, PAD_RB,KE_FAST, PAD_Y,KE_SEASON, 0
hours_of_day: dc.w  (6*60)+30, (8*60)+45, 10*60, 12*60, (15*60)+20, 17*60, 19*60, 22*60, 2*60

; How fast time goes: seconds a frame, and the whole ones of them
paces:      dc.s    0.0,0.0166667,0.1666667,1.0,5.0,15.0,60.0
pace_speeds: dc.w   0,0,0,1,5,15,60
; The drawer's weathers: clouds, snow
weathers:   dc.s    0.0,0.0, 0.0,0.0, 0.7,0.0, 0.6,0.3, 1.0,1.0

; The drawer: its lines (MI_…)
MENU_ITEMS      equ     12
menu_items: dc.l    tl_clock,change_clock,value_clock,0,0
            dc.l    tl_season,change_season,value_season,0,0
            dc.l    tl_year,change_year,value_year,0,0
            dc.l    tl_month,change_month,value_month,0,0
            dc.l    tl_day,change_day,value_day,0,0
            dc.l    tl_hour,change_hour,value_hour,0,0
            dc.l    tl_minute,change_minute,value_minute,0,0
            dc.l    tl_pace,change_pace,value_opt
            dc.w    OPT_PACE,7
            dc.l    tn_pace
            dc.l    tl_weather,change_opt,value_opt
            dc.w    OPT_WEATHER,5
            dc.l    tn_weather
            dc.l    tl_shown,change_opt,value_opt
            dc.w    OPT_SHOWN,2
            dc.l    tn_shown
            dc.l    tl_sound,change_opt,value_opt
            dc.w    OPT_SOUND,2
            dc.l    tn_sound
            dc.l    tl_default,default_options,0,0,0
tn_pace:    dc.l    tp_still,tp_real,tp_ten,tp_minute,tp_five,tp_quarter,tp_hour
tn_weather: dc.l    tw_comes,tw_clear,tw_clouds,tw_snow,tw_much
tn_shown:   dc.l    ts_seldom,ts_always
tn_sound:   dc.l    ts_off,ts_on
the_code:   dc.b    1,2,1,2,3,3,4
opts_default: dc.b  PACE_REAL,0,0,1
opts_most:  dc.b    6,4,1,1
txt_menu:   dc.b    "The clockmaker's drawer",0
txt_menu_keys: dc.b "Arrows: change. Esc: back.",0
txt_computers: dc.b "the computer's",0
txt_own:    dc.b    "its own",0
tl_clock:   dc.b    "Clock",0
tl_year:    dc.b    "Year",0
tl_month:   dc.b    "Month",0
tl_day:     dc.b    "Day",0
tl_hour:    dc.b    "Hour",0
tl_minute:  dc.b    "Minute",0
tl_pace:    dc.b    "Time goes",0
tl_weather: dc.b    "Weather",0
tl_shown:   dc.b    "Time shown",0
tl_sound:   dc.b    "Sound",0
tl_default: dc.b    "Everything as it was",0
tl_season:  dc.b    "Season",0
tp_still:   dc.b    "not at all",0
tp_real:    dc.b    "as it does",0
tp_ten:     dc.b    "ten times as fast",0
tp_minute:  dc.b    "a minute a second",0
tp_five:    dc.b    "5 minutes a second",0
tp_quarter: dc.b    "15 minutes a second",0
tp_hour:    dc.b    "an hour a second",0
tw_comes:   dc.b    "as it comes",0
tw_clear:   dc.b    "clear",0
tw_clouds:  dc.b    "cloudy",0
tw_snow:    dc.b    "a little snow",0
tw_much:    dc.b    "much snow",0
ts_seldom:  dc.b    "now and then",0
ts_always:  dc.b    "always",0
ts_off:     dc.b    "off",0
ts_on:      dc.b    "on",0
hint_name:  dc.b    "Little Hours",0
hint_keys:  dc.b    "1 to 9: hours of the day. S: the seasons.",0
hint_now:   dc.b    "F: time flies. Space: it is now again.",0
name_cfg:   dc.b    "littlehours.cfg",0
            even

; What the sky is like by how high the sun stands, degrees: the sun's light, the sky's (red, green, blue: 1 is a clear
; day's), and the sky itself at its top and over the hills
SK_SIZE         equ     52
skies:
            dc.s    -90.0,0.0,0.0,0.0,0.064,0.088,0.17,0.0098,0.0144,0.0399,0.0297,0.0468,0.1049
            dc.s    -18.0,0.0,0.0,0.0,0.064,0.088,0.17,0.0098,0.0144,0.0399,0.0297,0.0468,0.1049
            dc.s    -10.0,0.0,0.0,0.0,0.075,0.1,0.19,0.0197,0.0331,0.0973,0.0825,0.1125,0.2301
            dc.s    -6.0,0.0,0.0,0.0,0.13,0.15,0.27,0.0468,0.068,0.1943,0.3514,0.2681,0.3514
            dc.s    -3.0,0.0,0.0,0.0,0.21,0.21,0.35,0.0973,0.128,0.3084,0.9769,0.4472,0.3741
            dc.s    0.0,0.26,0.09,0.05,0.29,0.29,0.43,0.1771,0.2488,0.5152,1.7157,0.6242,0.3975
            dc.s    2.0,0.74,0.38,0.2,0.31,0.34,0.48,0.2301,0.3741,0.7351,1.9327,0.8691,0.5597
            dc.s    5.0,1.2,0.84,0.52,0.33,0.4,0.56,0.2681,0.4735,0.9769,1.3679,1.1063,0.9769
            dc.s    9.0,1.45,1.2,0.9,0.34,0.44,0.62,0.2879,0.5297,1.1063,1.0383,1.2685,1.4855
            dc.s    30.0,1.7,1.55,1.32,0.38,0.47,0.64,0.2301,0.4735,1.1823,0.7768,1.1063,1.6295
            dc.s    100.0,1.7,1.55,1.32,0.38,0.47,0.64,0.2301,0.4735,1.1823,0.7768,1.1063,1.6295
moonlight:  dc.s    0.075,0.10,0.165
sines:      dc.b    0,12,25,37,49,60,71,81,90,98,106,112,117,122,125,126,127,126,125,122,117,112,106,98,90,81,71,60,49,37,25,12
            dc.b    0,-12,-25,-37,-49,-60,-71,-81,-90,-98,-106,-112,-117,-122,-125,-126,-127,-126,-125,-122,-117,-112,-106,-98,-90,-81,-71,-60,-49,-37,-25,-12
; A little more light here than there: two pixels, four lines
scatter:    dc.l    $00000000,$00E01007, $00800804,$00600803, $00C00C06,$00200401, $00400402,$00A00C05
how_lit:    dc.w    150,196,236,256             ; people: four times as lit
beside:     dc.w    0,0, 9,3, -10,2, 6,-8, 14,-4, -14,-5, -8,8, 10,9, 2,-12, -16,3, 17,4, -4,13, 6,-7, 12,-11, 0,0, -22,-6, 26,8, 0,0
sunk_by:    dc.b    9,8,6,5,4,0
behind:     dc.w    -15,-5, -11,-13, 6,-15, 12,-12, 15,-5, 12,10, 6,14, -12,10
glances:    dc.b    6,6,7,6,5,6,6,0
; Falling: 16.16 a frame, by how near; and what they look like: L picture, W wide and high, W how clear
falls:      dc.l    $E000,$9000,$8000,$5000
falls_from: dc.s    0.45,0.56,0.68,0.50             ; how cloudy it must be in each season
flake_kinds: dc.l   dots_snow
            dc.w    4,20
            dc.l    dots_snow+16
            dc.w    3,40
            dc.l    dots_snow+25
            dc.w    2,60
            dc.l    dots_snow+29
            dc.w    1,60
dots_snow:  dc.b    0,C_SNOW2,C_SNOW2,0, C_SNOW2,C_SNOW,C_SNOW,C_SNOW2, C_SNOW2,C_SNOW,C_SNOW,C_SNOW2, 0,C_SNOW2,C_SNOW2,0
            dc.b    C_SNOW2,C_SNOW2,0, C_SNOW2,C_SNOW,C_SNOW2, 0,C_SNOW2,C_SNOW2
            dc.b    C_SNOW,C_SNOW2,C_SNOW2,C_SNOW2
            dc.b    C_SNOW
dot_star:   dc.b    C_STAR
dots_rain:  dc.b    0,C_SNOW, 0,C_SNOW, 0,C_SNOW, 0,C_SNOW, 0,C_SNOW, 0,C_SNOW, C_SNOW,0, C_SNOW,0, C_SNOW,0, C_SNOW,0, C_SNOW,0
            dc.b    C_SNOW,C_SNOW,C_SNOW,C_SNOW,C_SNOW,C_SNOW
dots_fly:   dc.b    C_FLY,0,C_FLY, C_FLY,C_FLY,C_FLY, 0,C_FLY,0,  0,C_FLY,0, 0,C_FLY,0, 0,C_FLY,0
            dc.b    C_FLY+1,0,C_FLY+1, C_FLY+1,C_FLY+1,C_FLY+1, 0,C_FLY+1,0,  0,C_FLY+1,0, 0,C_FLY+1,0, 0,C_FLY+1,0
            dc.b    C_FLY+2,0,C_FLY+2, C_FLY+2,C_FLY+2,C_FLY+2, 0,C_FLY+2,0,  0,C_FLY+2,0, 0,C_FLY+2,0, 0,C_FLY+2,0
dots_light: dc.b    C_WARM+3,C_WARM+7,C_WARM+3, C_WARM+7,C_MOON,C_WARM+7, C_WARM+3,C_WARM+7,C_WARM+3
dots_bird:  dc.b    C_BIRD,0,0,0,C_BIRD, 0,C_BIRD,C_BIRD,C_BIRD,0, 0,0,0,0,0
            dc.b    0,0,0,0,0, 0,C_BIRD,C_BIRD,C_BIRD,0, C_BIRD,0,0,0,C_BIRD
dots_bulb:  dc.b    0,C_BULB,0, C_BULB,C_BULB,C_BULB, 0,C_BULB,0
            dc.b    0,C_BULB+1,0, C_BULB+1,C_BULB+1,C_BULB+1, 0,C_BULB+1,0
            dc.b    0,C_BULB+2,0, C_BULB+2,C_BULB+2,C_BULB+2, 0,C_BULB+2,0
            dc.b    0,C_BULB+3,0, C_BULB+3,C_BULB+3,C_BULB+3, 0,C_BULB+3,0
            dc.b    0,C_BULB+4,0, C_BULB+4,C_BULB+4,C_BULB+4, 0,C_BULB+4,0
dots_crown: dc.b    C_BULB+1,0,C_BULB+1,0,C_BULB+1, C_MOON,C_MOON,C_MOON,C_MOON,C_MOON
dot_point:  dc.b    0,C_INK,C_INK,C_INK,0, C_INK,C_POINT,C_POINT,C_POINT,C_INK, C_INK,C_POINT,C_POINT,C_POINT,C_INK, C_INK,C_POINT,C_POINT,C_POINT,C_INK, 0,C_INK,C_INK,C_INK,0
            even
drops:      dc.l    $90000,$80000,$68000,$58000
haunts:     dc.w    392,322, 486,300, 262,236, 96,274, 566,322, 334,252, 158,246, 452,264, 214,292, 420,240, 530,276, 60,262, 300,330, 376,292
; What the leaves, or the butterflies, are like in each season
fly_colours: dc.b   0,0,0, 0,0,0, 0,0,0
            dc.b    255,240,150, 250,250,250, 255,190,90
            dc.b    250,250,250, 255,226,96, 130,160,250
            dc.b    236,180,44, 214,108,38, 190,80,40
            even
; The seasons: from which day on (32 for each month and the day), the last one first; the same days; and how many days it is
; from there to its middle and to its end, as its scene has them
season_begins: dc.w (12*32)+1,(9*32)+1,(6*32)+1,(3*32)+21,0
season_first: dc.w  12,1, 3,21, 6,1, 9,1
season_days: dc.w   55,109, 40,65, 39,91, 39,70
; A day in the middle of each, where one lands
season_visits: dc.w 12,24, 5,20, 6,23, 10,12
tn_season:  dc.l    ts_winter,ts_spring,ts_summer,ts_autumn
ts_winter:  dc.b    "winter",0
ts_spring:  dc.b    "spring",0
ts_summer:  dc.b    "summer",0
ts_autumn:  dc.b    "autumn",0
part_scene: dc.b    ".scene",0
part_people: dc.b   ".people",0
part_text:  dc.b    ".txt",0
            even
; The fireworks: the colours (a core, a glow, a fainter glow), how they look young (7 x 7), then 5 x 5 and 3 x 3, a rocket
spark_colours: dc.l $FFFFB090,$E8FF4830,$70E82010,  $FFFFF0A0,$E8FFC040,$70F09010,  $FFC8FFC0,$E850F060,$7020C040
            dc.l    $FFC8D8FF,$E86890FF,$703858F8,  $FFF8C0FF,$E8D060FF,$70A030F0,  $FFFFFFFF,$E8FFF0C8,$70FFD890
dots_spark:
            dc.b    0,0,C_SPARK+2,C_SPARK+2,C_SPARK+2,0,0,0,C_SPARK+2,C_SPARK+1,C_SPARK+1,C_SPARK+1,C_SPARK+2,0,C_SPARK+2,C_SPARK+1,C_SPARK+0,C_SPARK+0,C_SPARK+0,C_SPARK+1,C_SPARK+2,C_SPARK+2,C_SPARK+1,C_SPARK+0,C_SPARK+0,C_SPARK+0,C_SPARK+1,C_SPARK+2,C_SPARK+2,C_SPARK+1,C_SPARK+0,C_SPARK+0,C_SPARK+0,C_SPARK+1,C_SPARK+2,0,C_SPARK+2,C_SPARK+1,C_SPARK+1,C_SPARK+1,C_SPARK+2,0,0,0,C_SPARK+2,C_SPARK+2,C_SPARK+2,0,0
            dc.b    0,C_SPARK+2,C_SPARK+1,C_SPARK+2,0,C_SPARK+2,C_SPARK+1,C_SPARK+0,C_SPARK+1,C_SPARK+2,C_SPARK+1,C_SPARK+0,C_SPARK+0,C_SPARK+0,C_SPARK+1,C_SPARK+2,C_SPARK+1,C_SPARK+0,C_SPARK+1,C_SPARK+2,0,C_SPARK+2,C_SPARK+1,C_SPARK+2,0
            dc.b    0,C_SPARK+1,0,C_SPARK+1,C_SPARK+0,C_SPARK+1,0,C_SPARK+1,0
            dc.b    0,0,C_SPARK+5,C_SPARK+5,C_SPARK+5,0,0,0,C_SPARK+5,C_SPARK+4,C_SPARK+4,C_SPARK+4,C_SPARK+5,0,C_SPARK+5,C_SPARK+4,C_SPARK+3,C_SPARK+3,C_SPARK+3,C_SPARK+4,C_SPARK+5,C_SPARK+5,C_SPARK+4,C_SPARK+3,C_SPARK+3,C_SPARK+3,C_SPARK+4,C_SPARK+5,C_SPARK+5,C_SPARK+4,C_SPARK+3,C_SPARK+3,C_SPARK+3,C_SPARK+4,C_SPARK+5,0,C_SPARK+5,C_SPARK+4,C_SPARK+4,C_SPARK+4,C_SPARK+5,0,0,0,C_SPARK+5,C_SPARK+5,C_SPARK+5,0,0
            dc.b    0,C_SPARK+5,C_SPARK+4,C_SPARK+5,0,C_SPARK+5,C_SPARK+4,C_SPARK+3,C_SPARK+4,C_SPARK+5,C_SPARK+4,C_SPARK+3,C_SPARK+3,C_SPARK+3,C_SPARK+4,C_SPARK+5,C_SPARK+4,C_SPARK+3,C_SPARK+4,C_SPARK+5,0,C_SPARK+5,C_SPARK+4,C_SPARK+5,0
            dc.b    0,C_SPARK+4,0,C_SPARK+4,C_SPARK+3,C_SPARK+4,0,C_SPARK+4,0
            dc.b    0,0,C_SPARK+8,C_SPARK+8,C_SPARK+8,0,0,0,C_SPARK+8,C_SPARK+7,C_SPARK+7,C_SPARK+7,C_SPARK+8,0,C_SPARK+8,C_SPARK+7,C_SPARK+6,C_SPARK+6,C_SPARK+6,C_SPARK+7,C_SPARK+8,C_SPARK+8,C_SPARK+7,C_SPARK+6,C_SPARK+6,C_SPARK+6,C_SPARK+7,C_SPARK+8,C_SPARK+8,C_SPARK+7,C_SPARK+6,C_SPARK+6,C_SPARK+6,C_SPARK+7,C_SPARK+8,0,C_SPARK+8,C_SPARK+7,C_SPARK+7,C_SPARK+7,C_SPARK+8,0,0,0,C_SPARK+8,C_SPARK+8,C_SPARK+8,0,0
            dc.b    0,C_SPARK+8,C_SPARK+7,C_SPARK+8,0,C_SPARK+8,C_SPARK+7,C_SPARK+6,C_SPARK+7,C_SPARK+8,C_SPARK+7,C_SPARK+6,C_SPARK+6,C_SPARK+6,C_SPARK+7,C_SPARK+8,C_SPARK+7,C_SPARK+6,C_SPARK+7,C_SPARK+8,0,C_SPARK+8,C_SPARK+7,C_SPARK+8,0
            dc.b    0,C_SPARK+7,0,C_SPARK+7,C_SPARK+6,C_SPARK+7,0,C_SPARK+7,0
            dc.b    0,0,C_SPARK+11,C_SPARK+11,C_SPARK+11,0,0,0,C_SPARK+11,C_SPARK+10,C_SPARK+10,C_SPARK+10,C_SPARK+11,0,C_SPARK+11,C_SPARK+10,C_SPARK+9,C_SPARK+9,C_SPARK+9,C_SPARK+10,C_SPARK+11,C_SPARK+11,C_SPARK+10,C_SPARK+9,C_SPARK+9,C_SPARK+9,C_SPARK+10,C_SPARK+11,C_SPARK+11,C_SPARK+10,C_SPARK+9,C_SPARK+9,C_SPARK+9,C_SPARK+10,C_SPARK+11,0,C_SPARK+11,C_SPARK+10,C_SPARK+10,C_SPARK+10,C_SPARK+11,0,0,0,C_SPARK+11,C_SPARK+11,C_SPARK+11,0,0
            dc.b    0,C_SPARK+11,C_SPARK+10,C_SPARK+11,0,C_SPARK+11,C_SPARK+10,C_SPARK+9,C_SPARK+10,C_SPARK+11,C_SPARK+10,C_SPARK+9,C_SPARK+9,C_SPARK+9,C_SPARK+10,C_SPARK+11,C_SPARK+10,C_SPARK+9,C_SPARK+10,C_SPARK+11,0,C_SPARK+11,C_SPARK+10,C_SPARK+11,0
            dc.b    0,C_SPARK+10,0,C_SPARK+10,C_SPARK+9,C_SPARK+10,0,C_SPARK+10,0
            dc.b    0,0,C_SPARK+14,C_SPARK+14,C_SPARK+14,0,0,0,C_SPARK+14,C_SPARK+13,C_SPARK+13,C_SPARK+13,C_SPARK+14,0,C_SPARK+14,C_SPARK+13,C_SPARK+12,C_SPARK+12,C_SPARK+12,C_SPARK+13,C_SPARK+14,C_SPARK+14,C_SPARK+13,C_SPARK+12,C_SPARK+12,C_SPARK+12,C_SPARK+13,C_SPARK+14,C_SPARK+14,C_SPARK+13,C_SPARK+12,C_SPARK+12,C_SPARK+12,C_SPARK+13,C_SPARK+14,0,C_SPARK+14,C_SPARK+13,C_SPARK+13,C_SPARK+13,C_SPARK+14,0,0,0,C_SPARK+14,C_SPARK+14,C_SPARK+14,0,0
            dc.b    0,C_SPARK+14,C_SPARK+13,C_SPARK+14,0,C_SPARK+14,C_SPARK+13,C_SPARK+12,C_SPARK+13,C_SPARK+14,C_SPARK+13,C_SPARK+12,C_SPARK+12,C_SPARK+12,C_SPARK+13,C_SPARK+14,C_SPARK+13,C_SPARK+12,C_SPARK+13,C_SPARK+14,0,C_SPARK+14,C_SPARK+13,C_SPARK+14,0
            dc.b    0,C_SPARK+13,0,C_SPARK+13,C_SPARK+12,C_SPARK+13,0,C_SPARK+13,0
            dc.b    0,0,C_SPARK+17,C_SPARK+17,C_SPARK+17,0,0,0,C_SPARK+17,C_SPARK+16,C_SPARK+16,C_SPARK+16,C_SPARK+17,0,C_SPARK+17,C_SPARK+16,C_SPARK+15,C_SPARK+15,C_SPARK+15,C_SPARK+16,C_SPARK+17,C_SPARK+17,C_SPARK+16,C_SPARK+15,C_SPARK+15,C_SPARK+15,C_SPARK+16,C_SPARK+17,C_SPARK+17,C_SPARK+16,C_SPARK+15,C_SPARK+15,C_SPARK+15,C_SPARK+16,C_SPARK+17,0,C_SPARK+17,C_SPARK+16,C_SPARK+16,C_SPARK+16,C_SPARK+17,0,0,0,C_SPARK+17,C_SPARK+17,C_SPARK+17,0,0
            dc.b    0,C_SPARK+17,C_SPARK+16,C_SPARK+17,0,C_SPARK+17,C_SPARK+16,C_SPARK+15,C_SPARK+16,C_SPARK+17,C_SPARK+16,C_SPARK+15,C_SPARK+15,C_SPARK+15,C_SPARK+16,C_SPARK+17,C_SPARK+16,C_SPARK+15,C_SPARK+16,C_SPARK+17,0,C_SPARK+17,C_SPARK+16,C_SPARK+17,0
            dc.b    0,C_SPARK+16,0,C_SPARK+16,C_SPARK+15,C_SPARK+16,0,C_SPARK+16,0
dots_rocket: dc.b   C_SPARK+15,C_SPARK+4,C_SPARK+5
            even
; How soon the next rocket: up to which second from twelve, then frames at least and frames more by chance
fw_paces:   dc.l    -120
            dc.w    600,900
            dc.l    0
            dc.w    150,300
            dc.l    600
            dc.w    24,66
            dc.l    1500
            dc.w    100,280
            dc.l    $7FFFFFFF
            dc.w    500,1300
bulb_colours: dc.l  $FFFF6050,$FFFFD060,$FF70E880,$FF78B0FF,$FFFF98CC
rest_colours: dc.l  $E0FFFFFF,$FFFFF4DC,$F0FFF6DC,$38C8D4F0,$D8080A14,$FFF4F0E4,$FFFFD884,$F0FFFFFF
            dc.l    $CC10121E,$F05A4628,$FFA8A498
            dc.l    0,0,0,$FF1C222A
edge:       dc.w    0,1, 0,2, 0,3, 1,1, 1,3, 2,1, 2,2, 2,3, -1
; The wedding day (2027-07-10), as the people's files have it: after noon's strokes and at a quarter to
; three the six bells pealed in rounds (the bell's three voices, a bell each 18 frames, a beat's rest
; after the sixth); from three to five a fiddle's waltz under the tree, twice through, eight seconds'
; rest. Not while time flies
wedding:
        movem.l d0-d3/a0-a1,-(sp)
        tst.w   speed
        bne     .off
        cmp.w   #2027,year_is
        bne     .off
        cmp.w   #7,month_is
        bne     .off
        cmp.w   #10,day_is
        bne     .off
        move.w  minute,d0
        cmp.w   #12*60+1,d0                     ; the peal: 12.01–12.02, 14.45–14.46
        blo     .nopeal
        cmp.w   #12*60+3,d0
        blo.s   .peal
        cmp.w   #14*60+45,d0
        blo     .nopeal
        cmp.w   #14*60+47,d0
        bhs     .nopeal
.peal:  subq.w  #1,peal_in
        bgt     .nopeal
        move.w  #18,peal_in
        move.w  peal_at,d1
        addq.w  #1,d1
        cmp.w   #7,d1
        blo.s   .bell
        moveq   #0,d1
.bell:  move.w  d1,peal_at
        cmp.w   #6,d1                           ; (the beat's rest)
        beq.s   .nopeal
        lea     peal_notes,a1
        moveq   #0,d2
        move.b  (a1,d1.w),d2
        swap    d2
        clr.w   d2                              ; D2 its note
        lea     AUD+((VOICE+V_BELL)*AUD_VOICE),a0
        lea     peal_parts,a1
        moveq   #2,d3
.part:  move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_SINE,AUD_WAVE(a0)
        move.l  (a1)+,d0
        add.l   d2,d0
        move.l  d0,AUD_PITCH(a0)
        move.l  (a1)+,AUD_VOLUME(a0)
        move.l  #2<<16,AUD_ATTACK(a0)
        move.l  (a1)+,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #300<<16,AUD_RELEASE(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #(24<<16),AUD_PAN(a0)
        move.l  #(60<<16),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d3,.part
.nopeal: move.w minute,d0                       ; the fiddle: 15.00–16.59
        cmp.w   #15*60,d0
        blo     .off
        cmp.w   #17*60,d0
        bhs     .off
        subq.w  #1,tune_in
        bgt     .done
        lea     AUD+((VOICE+V_FIDDLE)*AUD_VOICE),a0
        move.w  tune_at,d1
        cmp.w   #160,d1                         ; twice through: a rest
        blo.s   .note
        clr.w   tune_at
        move.w  #480,tune_in
        move.l  #CMD_KEYOFF,AUD_CMD(a0)
        bra     .done
.note:  move.w  d1,d0
        cmp.w   #80,d0
        blo.s   .first
        sub.w   #80,d0
.first: add.w   d0,d0
        lea     waltz,a1
        moveq   #0,d2
        move.b  (a1,d0.w),d2                    ; its note …
        moveq   #0,d3
        move.b  1(a1,d0.w),d3                   ; … its beats
        mulu.w  #20,d3
        move.w  d3,tune_in
        addq.w  #1,tune_at
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_SAW,AUD_WAVE(a0)
        swap    d2
        clr.w   d2
        move.l  d2,AUD_PITCH(a0)
        move.l  #4<<16,AUD_VOLUME(a0)
        move.l  #40<<16,AUD_ATTACK(a0)
        move.l  #200<<16,AUD_DECAY(a0)
        move.l  #70<<16,AUD_SUSTAIN(a0)
        move.l  #120<<16,AUD_RELEASE(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #2400<<16,AUD_CUTOFF(a0)
        move.l  #18<<16,AUD_VIB_DEPTH(a0)
        move.l  #(5<<16)+$9999,AUD_VIB_RATE(a0)
        move.l  #(-30<<16),AUD_PAN(a0)
        move.l  #(30<<16),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        subq.w  #4,tune_in                      ; (let go a little before the next)
        bra.s   .done
.off:   tst.w   tune_at                         ; (its last note let go)
        beq.s   .offed
        clr.w   tune_at
        move.l  #CMD_KEYOFF,AUD+((VOICE+V_FIDDLE)*AUD_VOICE)+AUD_CMD
.offed: clr.w   tune_in
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; The bell: three parts of it, each its pitch (semitones), how loud, how long
peal_parts: dc.l    0,5<<16,1800<<16                ; (the peal's bells: lighter, shorter)
            dc.l    12<<16,3<<16,1100<<16
            dc.l    (15<<16)+$9000,2<<16,650<<16
bell:       dc.l    (62<<16)+$4000,9<<16,3600<<16
            dc.l    (74<<16)+$5000,5<<16,2200<<16
            dc.l    (77<<16)+$9000,3<<16,1300<<16
whistle:    dc.l    76<<16,(80<<16)+$2000
; The wedding's peal: six bells (their notes) rung in rounds, high to low; the fiddle's waltz in D, each
; note and its beats: A twice, B twice (played twice, then a rest)
peal_notes: dc.b    74,71,69,66,64,62
waltz:
            dc.b    69,1,74,1,78,1,76,2,74,1,73,1,76,1,81,1,79,2,78,1
            dc.b    76,1,78,1,79,1,81,1,78,1,74,1,76,1,73,1,69,1,74,3
            dc.b    69,1,74,1,78,1,76,2,74,1,73,1,76,1,81,1,79,2,78,1
            dc.b    76,1,78,1,79,1,81,1,78,1,74,1,76,1,73,1,69,1,74,3
            dc.b    78,1,81,1,78,1,79,1,83,1,79,1,78,1,74,1,78,1,76,3
            dc.b    79,1,78,1,76,1,78,1,76,1,74,1,73,1,76,1,73,1,74,3
            dc.b    78,1,81,1,78,1,79,1,83,1,79,1,78,1,74,1,78,1,76,3
            dc.b    79,1,78,1,76,1,78,1,76,1,74,1,73,1,76,1,73,1,74,3
            dc.b    0,0
            even
name_text:  dc.b    "village.txt",0
word_tree:  dc.b    "tree",0
word_train: dc.b    "train",0
word_village: dc.b  "village",0
word_midsummer: dc.b "midsummer",0
word_west:  dc.b    "west",0
word_name:  dc.b    "name",0
word_is:    dc.b    "is",0
word_follows: dc.b  "follows",0
word_latitude: dc.b "latitude",0
carry_words: dc.b   "candles",0,"star",0,0,0,0,"lantern",0,0
            even
hows:       dc.b    "in",0,0,0,0,0,0
            dc.b    "sleep",0,0,0
            dc.b    "stands",0,0
            dc.b    "works",0,0,0
            dc.b    "strolls",0
            dc.b    "plays",0,0,0
            dc.b    "skates",0,0
            dc.b    "gone",0,0,0,0
            dc.b    "swims",0,0,0
week_names: dc.b    "Sunday",0,"Monday",0,"Tuesday",0,"Wednesday",0,"Thursday",0,"Friday",0,"Saturday",0
month_names: dc.b   "January",0,"February",0,"March",0,"April",0,"May",0,"June",0,"July",0,"August",0
            dc.b    "September",0,"October",0,"November",0,"December",0
            even

        bss

seed:       ds.l    1
frame:      ds.w    1
quit:       ds.w    1
ptr_x:      ds.w    1
ptr_y:      ds.w    1
ptr_seen:   ds.w    1                           ; frames till it goes away
flies:      ds.w    1                           ; -1 back, 1 on
by_itself:  ds.w    1                           ; 1: it flies till F is pressed again
speed:      ds.w    1                           ; seconds a frame
held:       ds.w    1                           ; KE_…: which are held, and which were pressed just now
fresh:      ds.w    1
digits_held: ds.w   1
hint:       ds.w    1                           ; frames the keys are still told
service:    ds.w    1                           ; the clockmaker's drawer is open: the line one is at, …
menu_line:  ds.w    1
menu_held:  ds.w    1                           ; … how long left or right has been held, …
menu_dirty: ds.w    1                           ; … its words are others, …
menu_minute: ds.w   1                           ; … or were these
menu_sums:  ds.w    MENU_ITEMS
opts_file:  ds.l    1                           ; littlehours.cfg: OPTS_MAGIC, and the settings
opts:       ds.b    OPTS
code_keys:  ds.b    CODE_LEN
            even
is_now:     ds.w    1                           ; it is what the computer says
snaps:      ds.w    1                           ; the lights are at once as they are to be
now_sec:    ds.l    2                           ; (a double) seconds since midnight
real_sec:   ds.l    1
part:       ds.w    1                           ; frames since the computer's last second
today:      ds.l    1                           ; days since 1 January 1970
minute:     ds.w    1
date_is:    ds.w    3
year_is:    ds.w    1
month_is:   ds.w    1
day_is:     ds.w    1
week_is:    ds.w    1                           ; 0 Sunday
read_today: ds.l    1                           ; the day the files were read for …
has_days:   ds.w    1                           ; … and whether they have days of their own ([girl on 12-13])
day_ok:     ds.w    1
day_hit:    ds.w    1                           ; the files were read for a day of their own
days_n:     ds.w    1                           ; the days of their own the files have …
day_list:   ds.w    3*DAYS_MOST                 ; … year (−1 any), month (0: Midsummer Eve), day
lat_sin:    ds.l    1
lat_cos:    ds.l    1
lat_tan:    ds.l    1
sun_long:   ds.l    1
sun_up:     ds.l    1                           ; degrees over the horizon
sun_part:   ds.l    1                           ; 0 it rises, 1 it sets
moon_up:    ds.l    1
moon_part:  ds.l    1
moon_age:   ds.l    1                           ; 0 new, 0.5 full
moon_drawn: ds.w    1
cloudy:     ds.l    1
snowing:    ds.l    1
sky_now:    ds.l    12                          ; the light just now, as `skies` has it
sun_at:     ds.w    1                           ; which of the sixteen
season:     ds.w    1                           ; which the village is, and which it is to be
season_wanted: ds.w 1
season_left: ds.w   1                           ; how many pieces are the last season's (or hour's) still
anew:       ds.w    1                           ; frames in which all the light is made at once
two_seasons: ds.w   1                           ; there are colours of the last season still
season_age: ds.w    1                           ; for how many frames the new one has come
turns:      ds.w    1
half:       ds.w    1                           ; where in colours_at its colours are
mix_from:   ds.w    1                           ; its colours: from its beginning or its middle, how much of the next, …
mix_part:   ds.w    1
mix_at:     ds.w    1                           ; … which is next, and how many of them still are yesterday's
mix_left:   ds.w    1
tones_more: ds.w    1
file_name:  ds.b    16
air_is:     ds.l    1
turn:       ds.w    1
places:     ds.w    1
light_tree: ds.w    1
house_of:   ds.b    64                          ; which light is in each place's house
goals:      ds.b    32
light_is:   ds.b    32
fires:      ds.b    32
line_order: ds.b    SH
piece_sun:  ds.b    SH*PIECES                   ; which of the sixteen each has now
            even
piece_order: ds.w   ALL_PIECES
piece_far:  ds.w    ALL_PIECES
far_counts: ds.w    FARTHEST
turn_piece: ds.w    1
suns_left:  ds.w    1
line_now:   ds.w    1
cell_line:  ds.l    1
base_line:  ds.l    1
sun_line:   ds.l    1
shown:      ds.w    1
toned:      ds.w    1
order:      ds.l    ACTORS+1
persons:    ds.b    ACTORS*PE_BYTES
TRAINS          equ     16
trains_n:   ds.w    1
trains:     ds.b    TRAINS*EN_SIZE
train_here: ds.w    1
train_time: ds.l    1
train_was:  ds.l    1
puffed:     ds.l    1
whistled:   ds.w    1
steam_at:   ds.w    1
steam:      ds.w    STEAMS*4
houses:     ds.l    64*2                        ; what the things are called, and what is said of them
pointed:    ds.w    1
says:       ds.l    1
row_y:      ds.w    1
row:        ds.b    64
word_now:   ds.b    16
word_next:  ds.l    1
word_image: ds.l    1
told:       ds.w    1                           ; frames the time is still shown
told_now:   ds.w    1
told_day:   ds.l    1                           ; which day it says, and how wide that is
day_wide:   ds.w    1
blows:      ds.w    1
rung:       ds.w    1
peal_in:    ds.w    1                           ; frames to the peal's next bell …
peal_at:    ds.w    1                           ; … the last rung (6: the rest)
tune_in:    ds.w    1                           ; frames to the fiddle's next note …
tune_at:    ds.w    1                           ; … which
strikes:    ds.w    1
call_in:    ds.w    1                           ; frames till the next note, or the next call
call_at:    ds.l    1                           ; its next note
call_pan:   ds.l    1
call_voice: ds.w    1
strike_in:  ds.w    1
stars:      ds.w    STARS*2
flakes:     ds.l    SNOW*2
sparks:     ds.b    SPARKS*FW_SIZE
fw_booms:   ds.w    BOOMS*2                     ; frames till it is heard, and from where
fw_wait:    ds.w    1                           ; frames till the next rocket
fw_volley:  ds.w    1                           ; (twelve has been greeted)
fw_voice:   ds.w    1
moon:       ds.b    13*13+1
soft16:     ds.b    16*16
soft64:     ds.b    64*64
canvas:     ds.b    256*14
menu_canvas: ds.b   MENU_LINE*MENU_DOWN*64
menu_images: ds.b   MENU_LINE*MENU_DOWN*64
word_images: ds.b   (WORDS_N-TIME_N)*64*14
time_images: ds.b   TIME_N*64*14
            even
lamp_steps: ds.l    9*64
pane_steps: ds.l    9
colours_at: ds.l    COLOURS*3*2
tone_blocks: ds.l   64
lights:     ds.l    LI_ALL
entries:    ds.b    900*EN_SIZE
TEXT_MOST       equ     65536
village:    ds.b    TEXT_MOST
season_text: ds.b   TEXT_MOST
            even
