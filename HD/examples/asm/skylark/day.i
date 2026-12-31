; day.i – Skylark's day and weather: what the light does to every colour, the sun, the moon and the stars, and the rain.
;
; days.bin has the colours of six times of the day, each in fine weather and under a grey sky: DAY_LONGS longs each, the first
; 176 of the palette, the sky's 256 from the horizon up, the sea's 256 from near to far, and what the ship's colours are
; multiplied by. What is seen is between two times and between fine and grey. A few colours are worked out every frame,
; all of them in half a second: the light changes too slowly for that to be seen.
;
;       bsr     day_init                ; once
;       bsr     day_now                 ; all the colours at once
;       bsr     day                     ; a frame: the time, the weather and some of the colours

DAY_LAND        equ     176
DAY_LONGS       equ     DAY_LAND+512+1
DAY_ALL         equ     DAY_LONGS+SHIP_USED     ; … and after them the ship's own
DAY_STEP        equ     26                      ; colours a frame
HOUR            equ     2731                    ; of 65536 a day
A_DAY           equ     99421                   ; 2³² / a day of twelve minutes, a frame; at night it goes twice as fast
EVENING         equ     51883                   ; seven o'clock: the rings are always flown then

T_GOES          equ     0                       ; time_rule
T_CLOCK         equ     1
T_MORNING       equ     2
T_DAY           equ     3
T_EVENING       equ     4
T_NIGHT         equ     5

FINE            equ     0                       ; weather
CLOUDS          equ     1
RAIN            equ     2
MIST            equ     3
DROPS           equ     200

        text
day_init:
        move.l  #HOST,a0                        ; other weather each time
        clr.l   HOST_ARG0(a0)
        move.l  #HOST_TIME,HOST_CMD(a0)
        move.l  HOST_RESULT(a0),d0
        eor.l   #$2F6E2B1,d0
        move.l  d0,seed
        move.l  #REACH,reach_most
        move.w  #FINE,weather
        move.l  #1500,weather_left
        move.l  #8*HOUR,d0                      ; it begins in the morning
        swap    d0
        move.l  d0,day_time
        rts

; A number at random → D0, 0 … 65535
random: move.l  seed,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,seed
        clr.w   d0
        swap    d0
        rts

day_now:
        bsr     day_clock
        bsr     day_between
        clr.l   day_at
        move.l  #DAY_ALL,d5
        bra     day_mix

day:    bsr     day_clock
        bsr     sky_weather
        tst.l   day_at
        bne.s   .on
        bsr     day_between
.on:    move.l  #DAY_STEP,d5
        bra     day_mix

; What time it is
day_clock:
        cmp.w   #M_RINGS,mode
        bne.s   .rule
        tst.w   opt_rings
        beq.s   .evening
.rule:  move.w  time_rule,d0
        beq.s   .goes
        cmp.w   #T_CLOCK,d0
        beq.s   .clock
        lea     fixed_times,a0
        moveq   #0,d1
        move.w  (a0,d0.w*2),d1
.fixed: swap    d1
        move.l  d1,day_time
        bra.s   .known
.evening:
        move.l  #EVENING,d1
        bra.s   .fixed
.goes:  lea     days_long,a0
        move.w  opt_day,d1
        move.l  (a0,d1.w*4),d1
        tst.w   dark
        beq.s   .light
        add.l   d1,d1
.light: add.l   d1,day_time
        bra.s   .known
.clock: lea     HOST,a0                         ; the computer's own
        clr.l   HOST_ARG0(a0)
        move.l  #HOST_TIME,HOST_CMD(a0)
        move.l  HOST_RESULT(a0),d0
        moveq   #0,d1
        move.b  d0,d1                           ; seconds …
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2                           ; … minutes and hours
        mulu.w  #60,d2
        add.l   d2,d1
        lsr.l   #8,d0
        and.l   #$FF,d0
        mulu.l  #3600,d0
        add.l   d0,d1
        mulu.l  #49710,d1                       ; (2³² / 86400)
        move.l  d1,day_time
.known: moveq   #0,d0                           ; are the lamps lit?
        move.w  day_time,d0
        cmp.w   #(20*HOUR)+400,d0
        bhs.s   .dark
        cmp.w   #(5*HOUR)+800,d0
        bhs.s   .not_dark
.dark:  move.w  #1,dark
        rts
.not_dark:
        clr.w   dark
        rts

; Between which two times of the day it is: day_a, day_b and how much of the second, day_part (of 256)
day_between:
        lea     day_keys,a0
        moveq   #0,d0
        move.w  day_time,d0
.key:   moveq   #0,d1
        move.w  4(a0),d1
        beq.s   .this                           ; (the last: midnight again)
        cmp.l   d1,d0
        blo.s   .this
        addq.l  #4,a0
        bra.s   .key
.this:  tst.l   d1
        bne.s   .end
        move.l  #65536,d1
.end:   moveq   #0,d2
        move.w  (a0),d2
        sub.l   d2,d0
        sub.l   d2,d1
        lsl.l   #8,d0
        divu.l  d1,d0
        move.l  d0,day_part
        move.w  2(a0),d0
        mulu.l  #DAY_LONGS*8,d0
        add.l   #days,d0
        move.l  d0,day_a
        moveq   #0,d0
        move.w  6(a0),d0
        mulu.l  #DAY_LONGS*8,d0
        add.l   #days,d0
        move.l  d0,day_b
        moveq   #0,d0
        move.w  grey,d0
        move.l  d0,day_grey
        rts

; The next D5 colours
day_mix:
        move.l  day_at,d4
        move.l  day_a,a0
        move.l  day_b,a1
        lea     DAY_LONGS*4(a0),a4              ; (each under a grey sky)
        lea     DAY_LONGS*4(a1),a5
        lea     VID+VID_PALETTE,a2
        lea     sky-(DAY_LAND*4),a3
.each:  cmp.l   #DAY_LONGS,d4
        bhs.s   .ship
        move.l  (a4,d4.l*4),d1
        move.l  (a0,d4.l*4),d0
        move.l  day_grey,d2
        bsr     mix
        move.l  d0,d6
        move.l  (a5,d4.l*4),d1
        move.l  (a1,d4.l*4),d0
        bsr     mix
        move.l  d0,d1
        move.l  d6,d0
        move.l  day_part,d2
        bsr     mix
        cmp.l   #DAY_LAND,d4
        bhs.s   .sky
        or.l    #$FF000000,d0
        move.l  d0,(a2,d4.l*4)
        bra.s   .next
.sky:   or.l    #$FF000000,d0
        move.l  d0,(a3,d4.l*4)   ; (the last is the ship's light)
        bra.s   .next
.ship:  move.l  d4,d3
        sub.l   #DAY_LONGS,d3
        lea     ship_base,a6
        move.l  (a6,d3.l*4),d0
        move.l  ship_light,d1
        moveq   #3-1,d6
.gun:   moveq   #0,d2
        move.b  d0,d2
        moveq   #0,d7
        move.b  d1,d7
        mulu.w  d7,d2
        lsr.l   #7,d2
        cmp.w   #255,d2
        bls.s   .most
        move.w  #255,d2
.most:  move.b  d2,d0
        ror.l   #8,d0
        ror.l   #8,d1
        dbf     d6,.gun
        ror.l   #8,d0
        or.l    #$FF000000,d0
        lea     VID+VID_PALETTE+(SHIP_COLOURS*4),a6
        move.l  d0,(a6,d3.l*4)
.next:  addq.l  #1,d4
        cmp.l   #DAY_ALL,d4
        blo.s   .more
        moveq   #0,d4
        move.l  d4,day_at                       ; all of them: from the start the next frame
        rts
.more:  subq.l  #1,d5
        bne     .each
        move.l  d4,day_at
        rts

; D0 and D1, two colours → D0 with D2 / 256 of the second (D3, D7 lost)
mix:    move.l  d0,d3
        and.l   #$FF00FF,d3
        move.l  d1,d7
        and.l   #$FF00FF,d7
        sub.l   d3,d7
        muls.l  d2,d7
        lsl.l   #8,d3
        add.l   d7,d3
        lsr.l   #8,d3
        and.l   #$FF00FF,d3
        and.l   #$FF00,d0
        and.l   #$FF00,d1
        sub.l   d0,d1
        muls.l  d2,d1
        lsl.l   #8,d0
        add.l   d1,d0
        lsr.l   #8,d0
        and.l   #$FF00,d0
        or.l    d3,d0
        rts

; ── The weather ────────────────────────────────────────────────────────────────

sky_weather:
        move.w  weather,d0
        cmp.w   #M_RINGS,mode
        beq.s   .fine
        tst.w   weather_rule
        bne.s   .fine
        subq.l  #1,weather_left
        bpl.s   .same
        bsr     random                          ; another: after rain, clouds; else mostly fine
        and.w   #15,d0
        lea     weathers,a0
        cmp.w   #RAIN,weather
        bne.s   .any
        moveq   #11,d0
.any:   move.b  (a0,d0.w),d1
        ext.w   d1
        cmp.w   #MIST,d1                        ; (mist only in the morning and in the evening)
        bne.s   .so
        move.w  day_time,d2
        sub.w   #9*HOUR,d2
        cmp.w   #10*HOUR,d2
        bhs.s   .so
        moveq   #CLOUDS,d1
.so:    move.w  d1,weather
        bsr     random
        and.l   #$FFF,d0
        add.l   #2700,d0
        lea     weather_parts,a0
        move.w  opt_weather,d1
        mulu.w  (a0,d1.w*2),d0
        lsr.l   #2,d0
        move.l  d0,weather_left
.same:  move.w  weather,d0
        bra.s   .to
.fine:  moveq   #FINE,d0
        move.w  d0,weather
.to:    lsl.w   #3,d0                           ; it comes slowly
        lea     skies,a0
        lea     (a0,d0.w),a0
        movem.w (a0),d1-d3
        move.l  clock,d0
        and.l   #3,d0
        bne.s   .done
        ext.l   d3
        move.l  d3,reach_want
        move.w  grey,d0
        cmp.w   d1,d0
        beq.s   .grey
        blt.s   .greyer
        subq.w  #2,d0
.greyer:
        addq.w  #1,d0
        move.w  d0,grey
.grey:  cmp.w   #150,d0                         ; (no rain from a sky that is blue)
        bge.s   .may
        moveq   #0,d2
.may:   move.w  rain_now,d0
        cmp.w   d2,d0
        beq.s   .rain
        blt.s   .wetter
        subq.w  #2,d0
.wetter:
        addq.w  #1,d0
        move.w  d0,rain_now
.rain:  move.l  clock,d0
        and.l   #63,d0
        bne.s   .done
        move.l  reach_most,d0
        cmp.l   reach_want,d0
        beq.s   .done
        blt.s   .further
        subq.l  #2,d0
.further:
        addq.l  #1,d0
        move.l  d0,reach_most
.done:  rts

; The rain: short lines that fall across the picture
rain:   move.w  rain_now,d7
        mulu.w  #DROPS,d7
        lsr.l   #8,d7
        subq.w  #1,d7
        bmi     .none
        moveq   #0,d6                           ; D6 which
        move.l  clock,d5
        move.w  cam_yaw,d4                      ; (turn, and they go the other way)
        ext.l   d4
        asr.l   #4,d4
        move.b  #6,d3
.drop:  move.l  d6,d0
        mulu.w  #49471,d0                       ; (these two spread them evenly)
        move.l  d6,d1
        mulu.w  #37345,d1
        and.l   #$FFFF,d1
        lsr.l   #7,d1
        move.l  d5,d2                           ; how fast it falls
        mulu.w  #19,d2
        add.l   d2,d1
        btst    #0,d6
        beq.s   .slow
        lsr.l   #1,d2
        add.l   d2,d1
.slow:  and.l   #511,d1
        add.l   d4,d0
        and.l   #$FFFF,d0
        mulu.w  #SW-8,d0
        clr.w   d0
        swap    d0
        sub.l   #20,d1
        cmp.l   #SH-1,d1
        bge.s   .next
        muls.w  #SW,d1
        add.l   d0,d1
        move.l  page,a0
        add.l   d1,a0
        move.l  #(SW*2)-1,a1
        moveq   #5-1,d0
.line:  move.b  d3,(a0)
        move.b  d3,SW(a0)
        add.l   a1,a0
        dbf     d0,.line
.next:  addq.w  #1,d6
        dbf     d7,.drop
.none:  rts

; ── The sun, the moon and the stars ────────────────────────────────────────────

; → D1 = 1: D0 which way, D2 how many pixels above the horizon it is; D1 = 0: neither of them is up
sun_or_moon:
        moveq   #0,d3
        move.w  day_time,d3
        add.w   #$8000,d3                       ; from noon to noon
        lea     paths,a0
.path:  movem.w (a0)+,d0-d2/d4-d6               ; when, how high and which way, twice
        tst.w   d0
        beq.s   .none
        and.l   #$FFFF,d0
        and.l   #$FFFF,d4
        cmp.l   d0,d3
        blo.s   .none
        cmp.l   d4,d3
        bhs.s   .path
        sub.l   d0,d3
        sub.l   d0,d4                           ; D3 of D4 on the way
        sub.w   d1,d5
        muls.w  d3,d5
        divs.l  d4,d5
        add.w   d1,d5
        sub.w   d2,d6
        muls.w  d3,d6
        divs.l  d4,d6
        add.w   d2,d6
        move.w  d6,d0
        move.w  d5,d2
        ext.l   d2
        moveq   #1,d1
        rts
.none:  moveq   #0,d1
        rts

stars_out:
        move.w  day_time,d0
        cmp.w   #(20*HOUR)+1800,d0
        bhs.s   .out
        cmp.w   #(5*HOUR)+1400,d0
        bhs.s   .none
.out:   lea     stars,a2
.star:  move.w  (a2)+,d0
        beq.s   .none
        move.w  (a2)+,d4
        ext.l   d4
        move.w  d0,d6
        bsr     far_x
        beq.s   .star
        asr.l   #4,d0
        bmi.s   .star
        cmp.l   #SW-1,d0
        bge.s   .star
        move.l  horizon,d1
        sub.l   d4,d1
        bmi.s   .star
        muls.w  #SW,d1
        add.l   d0,d1
        move.l  page,a0
        add.l   d1,a0
        move.b  #3,(a0)
        and.w   #7,d6                           ; (some are larger)
        bne.s   .star
        move.b  #3,1(a0)
        move.b  #3,SW(a0)
        move.b  #3,SW+1(a0)
        bra.s   .star
.none:  rts

        data
        even
days_long:      dc.l    A_DAY*2,A_DAY,A_DAY/2,A_DAY/5
weather_parts:  dc.w    12,4,1                  ; seldom another, as usual, often (quarters, below)
fixed_times:    dc.w    0,0,8*HOUR,(13*HOUR),EVENING,23*HOUR
; when, and which of days.bin's
day_keys:       dc.w    0,0, (4*HOUR)+800,0, (5*HOUR)+1800,1, 8*HOUR,2, (11*HOUR)+1300,3, (15*HOUR)+1300,3
                dc.w    EVENING,4, (20*HOUR)+2300,5, (22*HOUR)+600,0, 0,0
weathers:       dc.b    FINE,FINE,FINE,FINE,FINE,FINE,FINE,CLOUDS,CLOUDS,CLOUDS,CLOUDS,CLOUDS,RAIN,RAIN,RAIN,MIST
                even
skies:          dc.w    0,0,REACH,0, 150,0,20,0, 235,256,15,0, 170,0,11,0       ; how grey, how much rain, how far one sees
; from noon: when, how high (pixels) and which way (to the left of north), and the same where it is next
paths:          dc.w    (4*HOUR)+1300,230,$1C00, EVENING-32768,SUN_UP,SUN_AT    ; the sun goes down …
                dc.w    EVENING-32768,SUN_UP,SUN_AT, (8*HOUR)+900,-28,$2600
                dc.w    (9*HOUR)+1300,-28,$0E00, 13*HOUR,96,$0400               ; … the moon comes and goes …
                dc.w    13*HOUR,96,$0400, (16*HOUR)+1300,-28,$F800
                dc.w    17*HOUR,-28,$ED00, 20*HOUR,230,$F600                    ; … and the sun comes up
                dc.w    0,0,0,0,0,0
days:           incbin  "days.bin"
stars:          incbin  "stars.bin"

        bss
        even
seed:           ds.l    1
day_time:       ds.l    1                       ; 2³² a day, from midnight
day_a:          ds.l    1
day_b:          ds.l    1
day_part:       ds.l    1
day_grey:       ds.l    1
day_at:         ds.l    1
weather_left:   ds.l    1
reach_most:     ds.l    1
reach_want:     ds.l    1
weather:        ds.w    1
grey:           ds.w    1                       ; 0 – 256
rain_now:       ds.w    1                       ; 0 – 256
dark:           ds.w    1
sky:            ds.l    512
ship_light:     ds.l    1                       ; (right after it: day_mix)
ship_base:      ds.l    64
