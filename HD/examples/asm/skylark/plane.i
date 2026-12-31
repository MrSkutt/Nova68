; plane.i – the aircraft: which one is flown, how it flies and how it sounds, and its propeller.
;
; Each is an object from Solid, read from its file, so that one changed there is flown here; if the file is gone, it is as it
; was made. Its nose is to be at the far end, away from you. A part whose name begins with Propeller turns, round the line
; through the middle of the grid, from us and away.
;
;       bsr     plane_load              ; the one cfg_plane says
;       bsr     plane_draw              ; at pos_x, pos_y, pos_z, turned as yaw, pitch and roll say

BIPLANE         equ     0                       ; cfg_plane
JET             equ     1
PLANES          equ     2

P_NAME          equ     0                       ; an aircraft: its file, …
P_OWN           equ     4                       ; … as it was made, and how many bytes that is
P_OWN_SIZE      equ     8
P_CRUISE        equ     12                      ; so far a frame, …
P_FAST          equ     14                      ; … with Z, …
P_SLOW          equ     16                      ; … and with X
P_NOTE          equ     18                      ; the engine: its note when it stands still, …
P_LOUD          equ     20                      ; … how loud it is, of a hundred, …
P_BRIGHT        equ     22                      ; … how bright …
P_BEATS         equ     24                      ; … and how fast its blades beat: 65536 a second, times the speed
P_SOUND         equ     26
P_SIZE          equ     30

        text
; Which one: A4 its line in planes (D0 lost)
plane_line:
        move.w  cfg_plane,d0
        mulu.w  #P_SIZE,d0
        lea     planes,a4
        add.w   d0,a4
        rts

plane_load:
        movem.l d0-d7/a0-a6,-(sp)
        bsr.s   plane_line
        move.l  ship_object,d0                  ; the one before it is no longer wanted
        beq.s   .none
        move.l  d0,a0
        bsr     so_close
.none:  move.l  blades_object,d0
        beq.s   .no_blades
        move.l  d0,a0
        bsr     so_close
.no_blades:
        clr.l   so_colours                      ; (nor its colours)
        move.l  P_NAME(a4),a0
        lea     file,a1
        move.l  #FILE_MOST,d1
        rom     ROM_LOAD
        lea     file,a0
        tst.l   d0
        ble.s   .own
        bsr.s   .open
        bne.s   .have
.own:   move.l  P_OWN(a4),a0
        move.l  P_OWN_SIZE(a4),d0
        bsr.s   .open
.have:  move.l  #SHIP_COLOURS,d0
        moveq   #SHIP_USED,d1
        bsr     so_palette
        lea     VID+VID_PALETTE+(SHIP_COLOURS*4),a0
        lea     ship_base,a1                    ; (the day gives them its light: day.i)
        moveq   #SHIP_USED-1,d0
.each:  move.l  (a0)+,(a1)+
        dbf     d0,.each
        bsr     plane_as_set
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The file at A0, D0 bytes: what stands still in it, and what turns → D0 = 0: it is not an object
.open:  move.l  d0,d7
        move.l  a0,a3
        moveq   #1,d1
        bsr.s   parts_of
        move.l  d0,blades_object
        move.l  a3,a0
        move.l  d7,d0
        moveq   #0,d1
        bsr.s   parts_of
        move.l  d0,ship_object
        rts

; Of the object file at A0, D0 bytes, only the parts named Propeller… (D1 = 1), or only the others (D1 = 0) → D0 the object, or 0
parts_of:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  d1,d6
        lea     (a0,d0.l),a6                    ; A6 its end
        cmp.l   #32,d0
        blo     .not
        cmp.l   #FILE_MOST,d0
        bhi     .not
        cmp.l   #"N68M",(a0)
        bne     .not
        lea     split,a5
        move.l  a5,a1                           ; A1 where to
        moveq   #0,d7
        move.w  8(a0),d7
        addq.l  #8,d7                           ; the head and its colours, in longs
        lea     (a0,d7.l*4),a2
        cmp.l   a6,a2
        bhi.s   .not
        move.w  6(a0),d5                        ; D5 the parts left
.head:  move.l  (a0)+,(a1)+
        subq.l  #1,d7
        bne.s   .head
        clr.w   6(a5)
        bra.s   .next
.part:  lea     24(a0),a2
        cmp.l   a6,a2
        bhi.s   .not
        moveq   #0,d0                           ; D0 its bytes
        move.w  16(a0),d0
        mulu.l  #6,d0
        moveq   #0,d1
        move.w  18(a0),d1
        lsl.l   #3,d1
        add.l   d1,d0
        add.l   #24,d0
        lea     (a0,d0.l),a2
        cmp.l   a6,a2
        bhi.s   .not
        moveq   #0,d2
        cmp.l   #"Prop",(a0)
        bne.s   .is
        cmp.l   #"elle",4(a0)
        bne.s   .is
        cmp.b   #"r",8(a0)
        bne.s   .is
        moveq   #1,d2
.is:    cmp.l   d6,d2
        bne.s   .skip
        addq.w  #1,6(a5)
        lsr.l   #1,d0
.copy:  move.w  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .copy
.skip:  move.l  a2,a0
.next:  dbf     d5,.part
        move.l  a5,a0
        move.l  a1,d0
        sub.l   a5,d0
        bsr     so_open
        bra.s   .done
.not:   moveq   #0,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        tst.l   d0
        rts

; Its speeds and its sound, as the notebook has set them (notebook.i)
plane_as_set:
        movem.l d0-d3/a0-a4,-(sp)
        bsr     plane_line
        lea     speed_parts,a0
        move.w  opt_speed,d1
        move.w  (a0,d1.w*2),d1                  ; D1 of 256
        move.w  P_CRUISE(a4),d0
        mulu.w  d1,d0
        move.l  d0,cruise                       ; (256 times: as speed is)
        move.w  P_FAST(a4),d0
        mulu.w  d1,d0
        move.l  d0,fast
        move.w  P_SLOW(a4),d0
        mulu.w  d1,d0
        move.l  d0,slow
        lea     behind_parts,a0                 ; the camera: further behind the faster it is
        move.w  opt_camera,d1
        moveq   #0,d2
        move.w  (a0,d1.w*2),d2
        move.l  cruise,d0
        lsr.l   #7,d0
        sub.l   d0,d2
        move.l  d2,behind
        lea     loud_parts,a0
        move.w  opt_engine,d1
        moveq   #0,d0
        move.w  P_LOUD(a4),d0
        mulu.w  (a0,d1.w*2),d0
        move.l  d0,engine_loud
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        move.l  P_SOUND(a4),a1
        cmp.l   engine_now,a1                   ; (only when it is another one)
        beq.s   .same
        move.l  a1,engine_now
        bsr     voice_set
        move.l  #CMD_KEYON,AUD+(V_ENGINE*AUD_VOICE)+AUD_CMD
.same:  movem.l (sp)+,d0-d3/a0-a4
        rts

; The engine a frame: higher and brighter the faster, and a little when it climbs
engine: bsr     plane_line
        move.l  speed,d0
        lsr.l   #8,d0
        move.l  d0,d1
        moveq   #10,d2
        lsl.l   d2,d1
        move.w  P_NOTE(a4),d2
        swap    d2
        clr.w   d2
        add.l   d2,d1
        move.l  pitch,d2
        moveq   #10,d3
        asr.l   d3,d2
        add.l   d2,d1
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        move.l  d1,AUD_PITCH(a0)
        move.l  d0,d1
        lsr.l   #1,d1
        add.w   P_BRIGHT(a4),d1
        swap    d1
        clr.w   d1
        move.l  d1,AUD_CUTOFF(a0)
        move.w  P_BEATS(a4),d1
        mulu.w  d0,d1
        move.l  d1,AUD_LFO1_RATE(a0)
        move.l  engine_loud,AUD_VOLUME(a0)
        rts

plane_draw:
        move.l  ship_object,a0
        moveq   #0,d6                           ; D6 how it is rolled
        move.w  roll,d6
        bsr.s   .one
        tst.l   blades_object
        beq.s   .none
        move.l  speed,d0                        ; the blades: 48 degrees a frame, and more the faster
        lsr.l   #8,d0
        add.w   #8700,d0
        add.w   d0,blades_at
        add.w   blades_at,d6
        and.l   #$FFFF,d6
        move.l  blades_object,a0
        bsr.s   .one
.none:  rts
.one:   movem.l pos_x,d0-d2
        moveq   #0,d3
        move.w  yaw,d3
        moveq   #0,d4
        move.w  pitch,d4
        move.l  d6,d5
        bra     object

        data
        even
planes:         dc.l    name_biplane,own_biplane,own_biplane_end-own_biplane
                dc.w    800,1400,430, 17,14,420, 1500
                dc.l    biplane_sound
                dc.l    name_jet,own_jet,own_jet_end-own_jet
                dc.w    950,1700,520, 33,11,260, 0
                dc.l    jet_sound
speed_parts:    dc.w    192,256,333,410         ; slower, as built, quicker, much quicker
behind_parts:   dc.w    9200,12000,16500        ; near, as built, far
loud_parts:     dc.w    0,32768,65535           ; off, soft, as built
; The biplane's: a deep buzz that its blades beat into pieces
biplane_sound:  dc.w    AUD_WAVE
                dc.l    WAVE_SAW
                dc.w    AUD_OSC2
                dc.l    WAVE_SQUARE+1
                dc.w    AUD_OSC2_PITCH
                dc.l    11<<16
                dc.w    AUD_OSC2_MIX
                dc.l    45<<16
                dc.w    AUD_FILTER
                dc.l    FILTER_LOW
                dc.w    AUD_RESONANCE
                dc.l    12<<16
                dc.w    AUD_ATTACK
                dc.l    400<<16
                dc.w    AUD_SUSTAIN
                dc.l    100<<16
                dc.w    AUD_RELEASE
                dc.l    200<<16
                dc.w    AUD_VIB_DEPTH
                dc.l    4<<16
                dc.w    AUD_VIB_RATE
                dc.l    3<<16
                dc.w    AUD_LFO1
                dc.l    LFO_SAWDOWN|(LFOT_VOLUME<<8)
                dc.w    AUD_LFO1_DEPTH
                dc.l    55<<16
                dc.w    -1
; The jet's: a soft hum
jet_sound:      dc.w    AUD_WAVE
                dc.l    WAVE_TRIANGLE
                dc.w    AUD_OSC2
                dc.l    WAVE_SAW+1
                dc.w    AUD_OSC2_PITCH
                dc.l    7<<16
                dc.w    AUD_OSC2_MIX
                dc.l    40<<16
                dc.w    AUD_FILTER
                dc.l    FILTER_LOW
                dc.w    AUD_RESONANCE
                dc.l    10<<16
                dc.w    AUD_ATTACK
                dc.l    400<<16
                dc.w    AUD_SUSTAIN
                dc.l    100<<16
                dc.w    AUD_RELEASE
                dc.l    200<<16
                dc.w    AUD_VIB_DEPTH
                dc.l    6<<16
                dc.w    AUD_VIB_RATE
                dc.l    5<<16
                dc.w    AUD_LFO1
                dc.l    0
                dc.w    AUD_LFO1_DEPTH
                dc.l    0
                dc.w    -1
name_biplane:   dc.b    "biplane.n68m",0
name_jet:       dc.b    "skylark.n68m",0
                even
own_biplane:    incbin  "biplane.n68m"
own_biplane_end:
                even
own_jet:        incbin  "skylark.n68m"
own_jet_end:

        bss
        even
ship_object:    ds.l    1                       ; what stands still of it, …
blades_object:  ds.l    1                       ; … and what turns, or 0
blades_at:      ds.w    1
cruise:         ds.l    1                       ; how fast it flies, 256 times: by itself, …
fast:           ds.l    1                       ; … with Z, …
slow:           ds.l    1                       ; … and with X
behind:         ds.l    1                       ; the camera: so far behind it, and twice its speed more
engine_loud:    ds.l    1
engine_now:     ds.l    1                       ; which sound the voice has
split:          ds.b    FILE_MOST
