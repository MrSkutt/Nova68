; SILVER BOX – a desk at night, where a silver box plays by itself. As its filter opens, so does the light: a small round lamp
; beside it wakes, looks after the lights that run along the box, sings with it, and falls asleep again at the song's end.
;
; Nothing here is played back: the knobs turn, the keys go down and the lights are lit by what the sound chip's voices do right
; now. The box's cut-off, resonance and pitch are read from the registers of its voice (AUD_CUTOFF, AUD_RESONANCE, AUD_PITCH),
; which the ROM's player writes; whether a note is held from the voice's envelope (AUD_CMD), whether it slides and is accented
; from AUD_GLIDE and AUD_ACCENT; and the drums are heard by ROM_MUSICSYNC. So another song, or a knob turned in the tracker,
; would move the picture as well.
;
; The room is a picture of one byte a pixel, but not of colours: each of its 214 numbers is a kind of surface, and lights.bin
; says how red, green and blue that is by each of three lights, the moon, the lamp and the sign on the wall (all seen by
; rays, shadows and all, by make_graphics.cs). Each frame the three lights are given their strength, and the 214 colours are
; worked out from them: nine multiplications each, some 60,000 cycles, and 230,000 pixels are lit anew.
;
; What moves is drawn in the picture that is not shown, by the blitter: the lamp (one of 33 faces, squeezed and stretched as
; it bounces), the two knobs, the loudspeaker and the key that is held. The diodes, the light about the lamp, the steam and the snow outside
; are sprites, see-through ones.
;
; Left, right, left, right, up, up, down opens a menu with some of it to change (secret.i), kept in silverbox.cfg.
;
; Space or a mouse button goes on to the next part, Esc ends it. The song is Silver Box (../music/silver_box.n68s).
;
; Build:  rmac -p -m68040 -i../../../../sdk -o silverbox.n68 silverbox.s

        include "nova68.i"
        include "assets.i"

SECRET_BIG      equ     1                       ; the secret menu (secret.i)
SECRET_W        equ     40
SECRET_H        equ     23
SECRET_LAYER    equ     0
SECRET_BACK     equ     KINDS+1
SECRET_TEXT     equ     255
SECRET_LIT      equ     KINDS+31
SECRET_ITEMS    equ     6
C_GOTO          equ     0
C_LAMP          equ     1
C_SIGN          equ     2
C_MOON          equ     3
C_SNOW          equ     4
C_COFFEE        equ     5

SW              equ     640
SH              equ     360
ORIGIN_X        equ     (W-SW)/2                ; what is shown of the picture
ORIGIN_Y        equ     (H-SH)/2
PIC             equ     W*H

; the palette: the kinds of surface from 1, then what sprites are made of, each more and more of it
RED             equ     KINDS+1                 ; + 1 – 15: a diode's light
AMBER           equ     RED+15                  ; + 1 – 15: the lamp's
WHITE           equ     AMBER+15                ; + 1 – 10: steam and snow

; the song: its channels and instruments
SAW             equ     AUD                     ; the box's voice
SQUARE          equ     AUD+AUD_VOICE           ; the other one's, which sings in the middle
INS_SAW         equ     1
INS_SQUARE      equ     2
INS_VOICE       equ     7
PAD_KICK        equ     SYNC_PAD+1
PAD_SNARE       equ     SYNC_PAD+3
PAD_CLAP        equ     SYNC_PAD+4
PAD_BELL        equ     SYNC_PAD+5
PAD_HAT         equ     SYNC_PAD+7
PAD_OPEN        equ     SYNC_PAD+11
PAD_RIDE        equ     SYNC_PAD+16

LOG_LOW         equ     1938                    ; log2 of the cut-off, 8.8: 190 Hz, where the lamp sleeps …
LOG_SPAN        equ     1143                    ; … up to 4,200 Hz

FLAKES          equ     70                      ; as many as there may be
SPRITES         equ     46+FLAKES
S_LEDS          equ     0                       ; 16
S_PADS          equ     16                      ; 16
S_KEYS          equ     32                      ; 2
S_BUTTONS       equ     34                      ; 4
S_HALO          equ     38
S_STEAM         equ     39                      ; 7
S_SNOW          equ     46                      ; FLAKES
STEAMS          equ     7

        text

start:  lea     VID,a5
        move.w  #1,VID_MODE(a5)                 ; 640 × 360, a byte a pixel
        move.l  #W-SW,VID_MODULO(a5)
        clr.l   VID_SCROLLX(a5)
        move.w  #1,held
        lea     room,a0                         ; both pictures: the room
        lea     pictures,a1
        move.l  a1,a2
        add.l   #PIC,a2
        move.l  #PIC/4,d0
.copy:  move.l  (a0)+,d1
        move.l  d1,(a1)+
        move.l  d1,(a2)+
        subq.l  #1,d0
        bne.s   .copy
        bsr     make_glows
        bsr     make_snow
        bsr     secret_load
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)

frame:  rom     ROM_WAITVBL
        bsr     show                            ; the picture drawn last, its colours and its sprites
        bsr     secret                          ; the secret menu, if it is open
        tst.w   d0
        bne.s   .goes
        btst    #1,INP+INP_KEYS+5               ; Esc ($29)
        bne     quit
        bsr     skip
.goes:
        addq.l  #1,frames
        bsr     listen
        bsr     lights
        bsr     lamp_moves
        bsr     colours
        bsr     sprites
        bsr     draw
        bra.s   frame

quit:   rom     ROM_MUSICSTOP
        clr.l   VID+VID_MODULO
        moveq   #0,d1
        rom     ROM_EXIT

; ── What is shown ───────────────────────────────────────────────────────

show:   move.w  picture,d0
        bsr     picture_at
        add.l   #(ORIGIN_Y*W)+ORIGIN_X,a0
        move.l  a0,VID+VID_BITMAP
        eor.w   #1,picture
        lea     palette+4,a0
        lea     VID+VID_PALETTE+4,a1
        move.w  #KINDS-1,d0
.colour:
        move.l  (a0)+,(a1)+
        dbf     d0,.colour
        lea     sprite_table,a0
        lea     VID+VID_SPRITE,a1
        move.w  #((SPRITES*VID_SPRITE_SIZE)/4)-1,d0
.sprite:
        move.l  (a0)+,(a1)+
        dbf     d0,.sprite
        rts

; D0 = 0 or 1 → A0 = that picture
picture_at:
        lea     pictures,a0
        tst.w   d0
        beq.s   .first
        add.l   #PIC,a0
.first: rts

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
        rom     ROM_MUSICPOS
        swap    d0                              ; D0: where in the order it is
        lea     parts(pc),a1
.part:  move.w  (a1)+,d3
        beq.s   .this                           ; (past the last: the first)
        cmp.w   d3,d0
        bge.s   .part
.this:  bsr.s   go_to
.up:    move.w  d2,held
.done:  rts

; The song from its place D3
go_to:  lea     song,a0
        move.w  d3,$2C(a0)                      ; the song's own place to start at (docs/manual/35-songs.md)
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        clr.w   song+$2C                        ; (at its end it begins from the start)
        lea     heard,a0
        moveq   #HEARD_N-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        rts
parts:  dc.w    4,10,13,15,19,0                 ; the groove, alone, all of it, the other drums, the end

; ── The music ───────────────────────────────────────────────────────────

; D1 = what (as MusicSync's), A2 = how many there had been → Z clear if there is a new one; D3 = the answer's lower word
new_one:
        rom     ROM_MUSICSYNC
        move.w  d0,d3
        swap    d0
        cmp.w   (a2),d0
        beq.s   .same
        move.w  d0,(a2)                         ; (0: the song begun anew)
.same:  rts

; What the voices do now, and what has been struck since the last frame
listen: rom     ROM_MUSICPOS
        moveq   #15,d1
        and.w   d0,d1
        tst.l   d0
        bpl.s   .plays
        moveq   #-1,d1
.plays: move.w  d1,step                         ; which of the sixteen steps it is at, −1 none

        lea     pad_level,a0                    ; the lights go out by and by
        moveq   #32-1,d0                        ; (step_level after it)
.fade:  move.w  (a0),d1
        mulu.w  #205,d1
        lsr.l   #8,d1
        move.w  d1,(a0)+
        dbf     d0,.fade
        move.w  step,d4
        bmi.s   .nostep
        lea     step_level,a0
        move.w  #255,(a0,d4.w*2)
.nostep:
        ; the drums: the pad of the step they are struck at
        lea     drum_list(pc),a3
        lea     heard,a2
.drum:  move.w  (a3)+,d1
        beq.s   .drums
        move.w  (a3)+,d5                        ; how much light
        bsr     new_one
        beq.s   .nodrum
        tst.w   d4
        bmi.s   .nodrum
        lea     pad_level,a0
        cmp.w   (a0,d4.w*2),d5
        bls.s   .weaker
        move.w  d5,(a0,d4.w*2)
.weaker:
        cmp.w   #PAD_KICK,-4(a3)
        bne.s   .nodrum
        bsr     kick
.nodrum:
        addq.l  #2,a2
        bra.s   .drum
.drums:
        ; the boxes' notes
        lea     heard+(DRUMS*2),a2
        moveq   #INS_SAW,d1
        bsr     new_one
        beq.s   .nosaw
        move.w  #256,pulse
        move.w  #6,mouth_time
        move.w  #1,mouth
        move.l  SAW+AUD_ACCENT,d0
        sne     accented
        beq.s   .nosaw
        move.w  #320,pulse
        move.w  #9,mouth_time
        move.w  #2,mouth
.nosaw: addq.l  #2,a2
        moveq   #INS_VOICE,d1
        bsr     new_one
        beq.s   .novoice
        move.w  #200,pulse
        move.w  #26,mouth_time
        move.w  #2,mouth
.novoice:
        addq.l  #2,a2
        lea     SAW,a4
        lea     saw_note,a0
        bsr     voice_note
        lea     SQUARE,a4
        lea     square_note,a0
        bsr     voice_note

        ; which of them the lamp listens to: the first while it plays, else the other
        addq.w  #1,saw_quiet
        tst.w   saw_note
        bmi.s   .quiet
        clr.w   saw_quiet
.quiet: lea     SAW,a4
        cmp.w   #70,saw_quiet
        blo.s   .this
        tst.w   square_note
        bmi.s   .this
        lea     SQUARE,a4
.this:  move.l  AUD_CUTOFF(a4),d0
        bsr     how_open
        cmp.b   #1,chosen+C_LAMP                ; (the menu's: always awake, or asleep)
        blo.s   .listens
        bhi.s   .sleeps
        move.w  #210,d0
        bra.s   .listens
.sleeps:
        moveq   #0,d0
.listens:
        move.w  d0,open_to
        sub.w   open,d0                         ; (slowly: a sixteenth of the way a frame)
        move.w  d0,d1
        asr.w   #4,d0
        bne.s   .some
        tst.w   d1
        beq.s   .some
        moveq   #1,d0
        tst.w   d1
        bpl.s   .some
        moveq   #-1,d0
.some:  add.w   d0,open
        rts

drum_list:                                      ; what is struck, and how much it lights
        dc.w    PAD_KICK,255, PAD_SNARE,200, PAD_CLAP,210, PAD_BELL,150, PAD_HAT,90, PAD_OPEN,130, PAD_RIDE,110
        dc.w    0
DRUMS           equ     7
HEARD_N         equ     DRUMS+2

; A4 = a voice, A0 = where its note goes: the note it holds, or −1
voice_note:
        move.w  #-1,(a0)
        move.l  AUD_CMD(a4),d0                  ; its envelope: 1 attack, 2 decay, 3 sustain
        lsr.w   #8,d0
        and.w   #7,d0
        beq.s   .none
        cmp.w   #4,d0
        beq.s   .none
        move.l  AUD_PITCH(a4),d0
        add.l   #$8000,d0
        swap    d0
        move.w  d0,(a0)
.none:  rts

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

; The kick: the lamp is pressed together and springs up again, if it is awake, and the sign shines a little more
kick:   move.w  #256,sign_pulse
        move.w  #255,cone
        tst.w   sign_on
        bne.s   .lit
        move.w  #1,sign_on                      ; (the first one turns it on, and it flickers as such do)
        move.w  #40,flicker
.lit:   cmp.w   #40,open
        blo.s   .asleep
        sub.w   #900,spring_v
.asleep:
        rts

; ── The lights ──────────────────────────────────────────────────────────

; How strong the three are now, 256 as they were seen in
lights: move.w  begins,d0                       ; out of the dark, at first
        addq.w  #1,d0
        cmp.w   #256,d0
        bls.s   .begun
        move.w  #256,d0
.begun: move.w  d0,begins

        move.w  pulse,d1                        ; the lamp: as the filter is open, more at each note
        mulu.w  #232,d1
        lsr.l   #8,d1
        move.w  d1,pulse
        move.w  d1,d2
        mulu.w  #72,d2
        lsr.l   #8,d2
        add.w   #262,d2                         ; 1.02 – 1.30
        mulu.w  open,d2
        lsr.l   #8,d2
        move.l  frames,d3                       ; … and a little of its own, as it breathes
        lsl.l   #1,d3
        bsr     sine
        asr.w   #7,d3
        add.w   #11,d3
        add.w   d3,d2
        move.w  d2,lamp_level

        move.w  open,d3                         ; the moon: less to be seen when the lamp is lit
        mulu.w  #88,d3
        lsr.l   #8,d3
        neg.w   d3
        add.w   #172,d3
        mulu.w  d0,d3
        lsr.l   #8,d3
        lea     moons(pc),a0                    ; (the menu's: little, as it is, much)
        moveq   #0,d1
        move.b  chosen+C_MOON,d1
        mulu.w  (a0,d1.w*2),d3
        lsr.l   #8,d3
        move.w  d3,moon_level

        move.w  sign_pulse,d1                   ; the sign: more at each kick, and little when there have been none for long
        mulu.w  #236,d1
        lsr.l   #8,d1
        move.w  d1,sign_pulse
        tst.w   sign_on
        beq.s   .off
        cmp.w   #2,d1
        bhi.s   .kicks
        cmp.w   #26,sign_stays
        bls.s   .stays
        subq.w  #1,sign_stays
        bra.s   .stays
.kicks: move.w  sign_stays,d2
        addq.w  #3,d2
        cmp.w   #120,d2
        bls.s   .full
        move.w  #120,d2
.full:  move.w  d2,sign_stays
.stays: mulu.w  #110,d1
        lsr.l   #8,d1
        add.w   sign_stays,d1
        move.w  flicker,d2
        beq.s   .steady
        subq.w  #1,flicker
        lea     flickers(pc),a0
        tst.b   (a0,d2.w)
        bne.s   .steady
        moveq   #6,d1
.steady:
        bra.s   .sign
.off:   moveq   #0,d1
.sign:  cmp.b   #1,chosen+C_SIGN                ; (the menu's: always on, or off)
        blo.s   .kicked
        bhi.s   .dark
        move.w  sign_pulse,d1
        lsr.w   #3,d1
        add.w   #130,d1
        bra.s   .kicked
.dark:  moveq   #0,d1
.kicked:
        move.w  d1,sign_level
        rts
moons:  dc.w    90,256,440
flickers:                                       ; (from its end)
        dc.b    1,1,1,1,1,1,1,1,0,1,1,1,1,1,0,0,1,1,1,0,0,0,0,1,0,0,0,0,0,0,1,1,0,0,0,0,0,0,1,1,0,0
        even

; The palette by the three: each kind's red, green and blue
colours:
        lea     surface_lights,a0
        lea     palette+4,a1
        lea     curve,a2
        move.w  moon_level,d3
        move.w  lamp_level,d4
        move.w  sign_level,d5
        move.w  #2047,d6
        move.w  #KINDS-1,d7
.kind:  move.l  #$FF,d2
        rept    3
        move.w  (a0),d0
        mulu.w  d3,d0
        move.w  6(a0),d1
        mulu.w  d4,d1
        add.l   d1,d0
        move.w  12(a0),d1
        mulu.w  d5,d1
        add.l   d1,d0
        addq.l  #2,a0
        lsr.l   #8,d0
        lsr.l   #3,d0
        cmp.w   d6,d0
        bls.s   *+4
        move.w  d6,d0
        lsl.l   #8,d2
        move.b  (a2,d0.w),d2
        endr
        move.l  d2,(a1)+
        lea     12(a0),a0
        dbf     d7,.kind
        rts

; ── The lamp ────────────────────────────────────────────────────────────

; Its spring, where it looks, its eyes and its mouth → face, spring
lamp_moves:
        move.w  spring,d0                       ; pixels, 8.8: below 0 pressed together
        move.w  d0,d1
        muls.w  #40,d1                          ; pulled back, and slowed
        asr.l   #8,d1
        move.w  spring_v,d2
        move.w  d2,d3
        muls.w  #40,d3
        asr.l   #8,d3
        sub.w   d1,d2
        sub.w   d3,d2
        move.w  d2,spring_v
        add.w   d2,d0
        cmp.w   #-15<<8,d0
        bge.s   .low
        move.w  #-15<<8,d0
.low:   cmp.w   #12<<8,d0
        ble.s   .high
        move.w  #12<<8,d0
.high:  move.w  d0,spring

        moveq   #0,d4                           ; the eyes: shut, half open, open
        cmp.w   #34,open
        blo.s   .eyes
        moveq   #1,d4
        cmp.w   #92,open
        blo.s   .blink
        moveq   #2,d4
.blink: move.l  frames,d1                       ; … and they blink now and then
        divu.w  #223,d1
        swap    d1
        cmp.w   #5,d1
        blo.s   .shut
        cmp.w   #97,d1
        blo.s   .eyes
        cmp.w   #102,d1
        bhs.s   .eyes
.shut:  moveq   #0,d4
.eyes:
        moveq   #0,d5                           ; the mouth
        tst.w   mouth_time
        beq.s   .smiles
        subq.w  #1,mouth_time
        cmp.w   #34,open
        blo.s   .smiles
        move.w  mouth,d5
.smiles:
        moveq   #2,d6                           ; it looks at the step that is lit, 0 – 4
        move.w  step,d1
        bmi.s   .looks
        move.w  d1,d6
        mulu.w  #5,d6
        lsr.w   #4,d6
.looks: tst.w   d4
        bne.s   .awake
        move.w  d5,d0
        bra.s   .face
.awake: subq.w  #1,d4
        mulu.w  #15,d4
        mulu.w  #5,d5
        move.w  d4,d0
        add.w   d5,d0
        add.w   d6,d0
        addq.w  #3,d0
.face:  move.w  d0,face
        rts

; ── What is drawn ───────────────────────────────────────────────────────

blit_wait:
        btst    #0,BLT+BLT_CMD+3
        bne.s   blit_wait
        rts

; D0, D1 = x, y, D2, D3 = how wide and high: the room there again, in the picture A3
restore:
        bsr.s   blit_wait
        movem.l d0-d1/a0,-(sp)
        mulu.w  #W,d1
        and.l   #$FFFF,d0
        add.l   d0,d1
        move.l  d1,d0
        add.l   #room,d0
        move.l  d0,BLT+BLT_SRC
        add.l   a3,d1
        move.l  d1,BLT+BLT_DST
        move.l  #W,BLT+BLT_SRC_STRIDE
        move.l  #W,BLT+BLT_DST_STRIDE
        move.w  d2,BLT+BLT_W
        move.w  d3,BLT+BLT_H
        clr.l   BLT+BLT_SRC_W
        clr.w   BLT+BLT_FORMAT
        clr.w   BLT+BLT_FLAGS
        move.l  #BLT_COPY,BLT+BLT_CMD
        movem.l (sp)+,d0-d1/a0
        rts

; A0 = pixels, D0, D1 = where they go in the picture A3, D2, D3 = how wide and high they are
patch:  bsr.s   blit_wait
        mulu.w  #W,d1
        and.l   #$FFFF,d0
        add.l   d0,d1
        add.l   a3,d1
        move.l  a0,BLT+BLT_SRC
        move.l  d1,BLT+BLT_DST
        moveq   #0,d0
        move.w  d2,d0
        move.l  d0,BLT+BLT_SRC_STRIDE
        move.l  #W,BLT+BLT_DST_STRIDE
        move.w  d2,BLT+BLT_W
        move.w  d3,BLT+BLT_H
        clr.l   BLT+BLT_SRC_W
        clr.w   BLT+BLT_FORMAT
        clr.w   BLT+BLT_FLAGS
        move.l  #BLT_COPY,BLT+BLT_CMD
        rts

FACE_ROOM       equ     14                      ; how far beyond its place the lamp may reach

draw:   move.w  picture,d0
        bsr     picture_at
        move.l  a0,a3
        ; the lamp
        move.w  #FACE_X-8,d0
        move.w  #FACE_Y-FACE_ROOM,d1
        move.w  #FACE_W+16,d2
        move.w  #FACE_H+FACE_ROOM,d3
        bsr     restore
        move.w  spring,d4
        asr.w   #8,d4
        move.w  #FACE_H,d3                      ; higher as it is stretched, and narrower
        add.w   d4,d3
        move.w  d4,d2
        muls.w  #-3,d2
        asr.w   #2,d2
        add.w   #FACE_W,d2
        move.w  #FACE_W,d0
        sub.w   d2,d0
        asr.w   #1,d0
        add.w   #FACE_X,d0
        move.w  #119,d1                         ; what it stands on stays where it is
        mulu.w  d3,d1
        lsr.l   #7,d1
        neg.w   d1
        add.w   #FACE_Y+119,d1
        bsr     blit_wait
        mulu.w  #W,d1
        and.l   #$FFFF,d0
        add.l   d0,d1
        add.l   a3,d1
        move.l  d1,BLT+BLT_DST
        moveq   #0,d0
        move.w  face,d0
        lsl.l   #7,d0                           ; (128 × 128 each)
        lsl.l   #7,d0
        add.l   #faces,d0
        move.l  d0,BLT+BLT_SRC
        move.l  #FACE_W,BLT+BLT_SRC_STRIDE
        move.l  #W,BLT+BLT_DST_STRIDE
        move.w  d2,BLT+BLT_W
        move.w  d3,BLT+BLT_H
        move.l  #(FACE_W<<16)|FACE_H,BLT+BLT_SRC_W
        clr.w   BLT+BLT_FORMAT
        move.w  #BLT_MASK,BLT+BLT_FLAGS
        clr.l   BLT+BLT_MASK_COLOR
        move.l  #BLT_COPY,BLT+BLT_CMD

        ; the loudspeaker: its cone goes in at the kick, and comes back
        move.w  cone,d0
        mulu.w  #216,d0
        lsr.l   #8,d0
        move.w  d0,cone
        lsr.w   #6,d0
        mulu.w  #CONE_W*CONE_H,d0
        lea     knobs+CONE_AT,a0
        add.l   d0,a0
        move.w  #CONE_X,d0
        move.w  #CONE_Y,d1
        move.w  #CONE_W,d2
        move.w  #CONE_H,d3
        bsr     patch
        ; the knobs: the cut-off as the light, the resonance from 50 to 95 percent
        move.w  open_to,d0
        mulu.w  #(KNOB_N-1),d0
        lsr.l   #8,d0
        mulu.w  #CUTOFF_W*CUTOFF_H,d0
        lea     knobs+CUTOFF_AT,a0
        add.l   d0,a0
        move.w  #CUTOFF_X,d0
        move.w  #CUTOFF_Y,d1
        move.w  #CUTOFF_W,d2
        move.w  #CUTOFF_H,d3
        bsr     patch
        move.w  SAW+AUD_RESONANCE,d0
        sub.w   #50,d0
        bpl.s   .res
        moveq   #0,d0
.res:   mulu.w  #(KNOB_N-1),d0
        divu.w  #46,d0
        cmp.w   #KNOB_N-1,d0
        bls.s   .turned
        moveq   #KNOB_N-1,d0
.turned:
        mulu.w  #RESO_W*RESO_H,d0
        lea     knobs+RESO_AT,a0
        add.l   d0,a0
        move.w  #RESO_X,d0
        move.w  #RESO_Y,d1
        move.w  #RESO_W,d2
        move.w  #RESO_H,d3
        bsr     patch

        ; the key held in this picture the last time goes up, and the one held now goes down
        lea     key_shown,a1
        move.w  picture,d0
        lea     (a1,d0.w*2),a1
        move.w  (a1),d0
        bmi.s   .none
        bsr.s   key_at
        bsr     restore
.none:  move.w  saw_note,d0
        bmi.s   .free
        bsr     key_of
.free:  move.w  d0,(a1)
        bmi.s   .done
        bsr.s   key_at
        lea     keys,a0
        add.l   d4,a0
        bsr     patch
.done:  rts

; D0 = a key, 0 – 12 → D0 – D3 = where it is and how large, D4 = where in keys.bin
key_at: lea     key_table,a0
        mulu.w  #12,d0
        add.l   d0,a0
        movem.w (a0)+,d0-d3
        move.l  (a0),d4
        rts

; D0 = a note → D0 = its key: the C over the others when it has gone up to it
key_of: ext.l   d0
        divu.w  #12,d0
        swap    d0
        rts

; ── The sprites ─────────────────────────────────────────────────────────

; A0 = a sprite, D0, D1 = where its middle is on the picture (sixteenths of a pixel), D2 = how large (16.16, of 32 pixels), D3 = how
; strong (0 – 255), A1 = its image. A0 = the next one
glow:   cmp.w   #3,d3
        bhi.s   .on
        clr.w   SPR_CTRL(a0)
        bra.s   .next
.on:    ext.l   d0
        ext.l   d1
        moveq   #12,d4
        lsl.l   d4,d0                           ; 16.16
        lsl.l   d4,d1
        sub.l   #((ORIGIN_X+16)<<16)-$8000,d0   ; (its left edge, as if it were 32 pixels: it grows about its middle)
        sub.l   #((ORIGIN_Y+16)<<16)-$8000,d1
        move.l  d0,SPR_X(a0)
        move.l  d1,SPR_Y(a0)
        move.l  a1,SPR_IMAGE(a0)
        move.w  #32,SPR_W(a0)
        move.w  #32,SPR_H(a0)
        move.l  d2,SPR_SCALEX(a0)
        move.l  d2,SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        cmp.w   #255,d3
        bls.s   .most
        move.w  #255,d3
.most:  neg.w   d3
        add.w   #255,d3
        move.w  d3,SPR_ALPHA(a0)
        move.w  #SPR_ON|(1<<SPR_PRIO),SPR_CTRL(a0)
.next:  lea     VID_SPRITE_SIZE(a0),a0
        rts

sprites:
        lea     sprite_table,a0
        ; the sixteen diodes, and the drum machine's pads
        lea     red_glow,a1
        lea     led_places,a2
        lea     step_level,a4
        moveq   #16-1,d7
.led:   movem.w (a2)+,d0-d1
        move.w  (a4)+,d3
        move.l  #$B000,d2
        bsr     glow
        dbf     d7,.led
        lea     amber_glow,a1
        lea     pad_places,a2
        lea     pad_level,a4
        moveq   #16-1,d7
.pad:   movem.w (a2)+,d0-d1
        move.w  (a4)+,d3
        move.l  #$D000,d2
        bsr     glow
        dbf     d7,.pad
        ; the keys: red for the box, amber for the one that answers
        lea     red_glow,a1
        move.w  saw_note,d0
        bsr     key_glow
        lea     amber_glow,a1
        move.w  square_note,d0
        bsr     key_glow
        ; the buttons: down, up, accent, slide
        lea     red_glow,a1
        lea     button_places,a2
        lea     button_level,a4
        moveq   #0,d5
        move.w  saw_note,d0
        bmi.s   .buttons
        cmp.w   #40,d0
        bhs.s   .notdown
        bset    #0,d5
.notdown:
        cmp.w   #52,d0
        blo.s   .notup
        bset    #1,d5
.notup: tst.b   accented
        beq.s   .plain
        bset    #2,d5
.plain: tst.l   SAW+AUD_GLIDE
        beq.s   .buttons
        bset    #3,d5
.buttons:
        moveq   #0,d6
.button:
        move.w  (a4),d3
        mulu.w  #196,d3
        lsr.l   #8,d3
        btst    d6,d5
        beq.s   .dim
        move.w  #255,d3
.dim:   move.w  d3,(a4)+
        movem.w (a2)+,d0-d1
        move.l  #$8000,d2
        bsr     glow
        addq.w  #1,d6
        cmp.w   #4,d6
        blo.s   .button
        ; the light about the lamp
        move.w  #(FACE_X+64)*16,d0
        move.w  #(FACE_Y+64)*16,d1
        move.l  #$48000,d2
        move.w  lamp_level,d3
        mulu.w  #80,d3
        lsr.l   #8,d3
        lea     halo,a1
        bsr     glow
        move.w  #64,SPR_W-VID_SPRITE_SIZE(a0)   ; (twice as large as the others: its middle 16 pixels further)
        move.w  #64,SPR_H-VID_SPRITE_SIZE(a0)
        sub.l   #16<<16,SPR_X-VID_SPRITE_SIZE(a0)
        sub.l   #16<<16,SPR_Y-VID_SPRITE_SIZE(a0)
        bsr     steam
        bra     snow

; D0 = a note or −1: the light on its key
key_glow:
        moveq   #0,d3
        tst.w   d0
        bmi.s   .dark
        bsr     key_of
        lea     key_places,a2
        movem.w (a2,d0.w*4),d0-d1
        move.w  #170,d3
.dark:  move.l  #$18000,d2
        bra     glow

; Over the mug: puffs that rise, grow and are gone, each in its turn
steam:  lea     white_glow,a1
        moveq   #STEAMS-1,d7
.puff:  move.w  d7,d5                           ; how far it has come, 0 – 255
        mulu.w  #256*3/STEAMS,d5
        add.l   frames,d5
        divu.w  #256*3,d5
        swap    d5
        and.l   #$FFFF,d5
        divu.w  #3,d5
        and.l   #$FFFF,d5
        move.l  d5,d3                           ; it sways
        add.l   d5,d3
        move.w  d7,d0
        mulu.w  #77,d0
        add.l   d0,d3
        bsr     sine
        muls.w  d5,d3
        asr.l   #8,d3
        move.w  d3,d0
        asr.w   #1,d0
        add.w   #MUG_X*16,d0
        move.w  d5,d1
        mulu.w  #3,d1
        neg.w   d1
        add.w   #MUG_Y*16,d1
        move.l  d5,d2                           ; it grows
        lsl.l   #8,d2
        add.l   #$8000,d2
        move.w  d5,d3                           ; and is there most in the middle of its way
        neg.w   d3
        add.w   #256,d3
        mulu.w  d5,d3
        lsr.l   #8,d3
        mulu.w  #330,d3
        lsr.l   #8,d3
        tst.b   chosen+C_COFFEE
        beq.s   .hot
        moveq   #0,d3
.hot:   bsr     glow
        dbf     d7,.puff
        rts

; Outside the window: x, y (16.16) and how fast each falls
make_snow:
        lea     flakes,a0
        moveq   #FLAKES-1,d7
.flake: bsr.s   anywhere
        move.l  d0,(a0)+
        bsr     random
        and.l   #$7FFFFF,d0                     ; (0 – 127)
        move.l  d0,(a0)+
        bsr     random
        and.l   #$3FFF,d0
        add.l   #$3000,d0
        move.l  d0,(a0)+
        dbf     d7,.flake
        rts

; D0 = somewhere across the window, 16.16
anywhere:
        bsr     random
        and.l   #$FFFF,d0
        mulu.w  #PANE2_R-PANE1_L,d0
        add.l   #PANE1_L<<16,d0
        rts

snow:   lea     flakes,a4
        moveq   #FLAKES-1,d7
.flake: move.l  8(a4),d2
        add.l   d2,4(a4)
        cmp.l   #PANES_B<<16,4(a4)
        blt.s   .falls
        clr.l   4(a4)
        bsr.s   anywhere
        move.l  d0,(a4)
.falls: move.l  frames,d3                       ; the wind
        move.w  d7,d0
        mulu.w  #61,d0
        add.l   d0,d3
        bsr     sine
        ext.l   d3
        lsl.l   #5,d3
        add.l   (a4),d3
        move.l  d3,(a4)
        clr.w   SPR_CTRL(a0)
        lea     snows(pc),a1                    ; (as many as the menu says)
        moveq   #0,d0
        move.b  chosen+C_SNOW,d0
        cmp.w   (a1,d0.w*2),d7
        bhs     .hidden
        swap    d3                              ; behind the glass only, not over the frame
        cmp.w   #PANE1_L+7,d3
        blo     .hidden
        cmp.w   #PANE2_R-6,d3
        bhs     .hidden
        cmp.w   #PANE1_R-8,d3
        blo.s   .seen
        cmp.w   #PANE2_L+8,d3
        blo     .hidden
.seen:  move.l  (a4),d0
        sub.l   #ORIGIN_X<<16,d0
        move.l  d0,SPR_X(a0)
        move.l  4(a4),d0
        sub.l   #ORIGIN_Y<<16,d0
        move.l  d0,SPR_Y(a0)
        move.l  #flake_image,SPR_IMAGE(a0)
        move.w  #2,SPR_W(a0)
        move.w  #2,SPR_H(a0)
        move.l  8(a4),d0                        ; the faster, the nearer: larger
        lsl.l   #1,d0
        add.l   #$7000,d0
        move.l  d0,SPR_SCALEX(a0)
        move.l  d0,SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        move.w  #60,SPR_ALPHA(a0)
        move.w  #SPR_ON|(1<<SPR_PRIO),SPR_CTRL(a0)
.hidden:
        lea     VID_SPRITE_SIZE(a0),a0
        lea     12(a4),a4
        dbf     d7,.flake
        rts
snows:  dc.w    0,10,30,FLAKES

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
places: dc.w    0,4,10,13,15,19

        include "secret.i"

; ── What is made at the start ───────────────────────────────────────────

; The soft light in three colours, and their places in the palette, each more and more of it
make_glows:
        lea     glow_shape,a0
        lea     halo_shape,a0
        lea     halo,a1
        move.w  #(64*64)-1,d7
.halo:  move.b  (a0)+,d0
        beq.s   .nothing
        add.b   #AMBER,d0
.nothing:
        move.b  d0,(a1)+
        dbf     d7,.halo
        lea     glow_shape,a0
        lea     red_glow,a1
        lea     amber_glow,a2
        lea     white_glow,a3
        move.w  #(32*32)-1,d7
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        bne.s   .some
        clr.b   (a1)+
        clr.b   (a2)+
        clr.b   (a3)+
        bra.s   .next
.some:  move.w  d0,d1
        add.w   #RED,d1
        move.b  d1,(a1)+
        move.w  d0,d1
        add.w   #AMBER,d1
        move.b  d1,(a2)+
        lsr.w   #1,d0
        addq.w  #1,d0
        add.w   #WHITE,d0
        move.b  d0,(a3)+
.next:  dbf     d7,.pixel
        move.l  #$D8080A14,VID+VID_PALETTE+(SECRET_BACK*4)
        move.l  #$FFE8ECF4,VID+VID_PALETTE+(SECRET_TEXT*4)
        lea     VID+VID_PALETTE+(RED*4),a1
        lea     VID+VID_PALETTE+(AMBER*4),a2
        lea     VID+VID_PALETTE+(WHITE*4),a3
        moveq   #1,d7
.shade: move.w  d7,d0                           ; how much of it: 17 – 255
        mulu.w  #17,d0
        move.w  d7,d1                           ; the middle goes over to white
        subq.w  #8,d1
        bpl.s   .hot
        moveq   #0,d1
.hot:   mulu.w  #30,d1
        move.l  d0,d2                           ; red
        lsl.l   #8,d2
        or.w    #$FF,d2
        lsl.l   #8,d2
        move.w  d1,d3
        add.w   #22,d3
        move.b  d3,d2
        lsl.l   #8,d2
        move.b  d1,d2
        move.l  d2,(a1,d7.w*4)
        move.l  d0,d2                           ; amber
        lsl.l   #8,d2
        or.w    #$FF,d2
        lsl.l   #8,d2
        move.w  d1,d3
        lsr.w   #2,d3
        add.w   #176,d3
        move.b  d3,d2
        lsl.l   #8,d2
        move.w  d1,d3
        add.w   #40,d3
        cmp.w   #255,d3
        bls.s   .blue
        move.w  #255,d3
.blue:  move.b  d3,d2
        move.l  d2,(a2,d7.w*4)
        cmp.w   #9,d7                           ; (the last colour is the menu's)
        bhi.s   .nowhite
        move.w  d7,d0                           ; white
        mulu.w  #22,d0
        lsl.l   #8,d0
        lsl.l   #8,d0
        lsl.l   #8,d0
        or.l    #$E6ECFF,d0
        move.l  d0,(a3,d7.w*4)
.nowhite:
        addq.w  #1,d7
        cmp.w   #15,d7
        bls     .shade
        move.l  #$FFFFDC58,VID+VID_PALETTE+(SECRET_LIT*4)       ; (the last of the amber is the menu's line as well)
        rts

; D3 = an angle, 256 to a turn → D3 = its sine, −1024 – 1024 (two parabolas)
sine:   move.l  d0,-(sp)
        and.w   #255,d3
        moveq   #127,d0
        and.w   d3,d0
        neg.w   d0
        add.w   #128,d0
        btst    #7,d3
        sne     sine_sign
        and.w   #127,d3
        mulu.w  d0,d3
        lsr.w   #2,d3
        tst.b   sine_sign
        beq.s   .up
        neg.w   d3
.up:    move.l  (sp)+,d0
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
        dc.w    6,0
        dc.l    si_name1,si_words1
        dc.w    3,0
        dc.l    si_name2,si_words2
        dc.w    3,0
        dc.l    si_name3,si_words3
        dc.w    3,1
        dc.l    si_name4,si_words4
        dc.w    4,2
        dc.l    si_name5,si_words5
        dc.w    2,0
si_name0:       dc.b    "GO TO",0
si_words0:
        dc.b    "THE BEGINNING",0,"THE GROOVE",0,"ALONE",0,"ALL OF IT",0,"THE OTHER DRUMS",0,"THE END",0
si_name1:       dc.b    "THE LAMP",0
si_words1:
        dc.b    "AS THE FILTER",0,"ALWAYS AWAKE",0,"SLEEPS",0
si_name2:       dc.b    "THE SIGN",0
si_words2:
        dc.b    "AS THE KICK",0,"ON",0,"OFF",0
si_name3:       dc.b    "MOONLIGHT",0
si_words3:
        dc.b    "LITTLE",0,"AS IT IS",0,"MUCH",0
si_name4:       dc.b    "SNOW",0
si_words4:
        dc.b    "NONE",0,"A LITTLE",0,"AS IT IS",0,"MUCH",0
si_name5:       dc.b    "THE COFFEE",0
si_words5:
        dc.b    "HOT",0,"COLD",0
        even
secret_name:    dc.b    "THE NIGHT WATCHMAN'S MENU",0
secret_file:    dc.b    "silverbox.cfg",0
        even
surface_lights:
        incbin  "lights.bin"
curve:  incbin  "curve.bin"
glow_shape:
        incbin  "glow.bin"
halo_shape:
        incbin  "halo.bin"
        include "places.i"
seed:   dc.l    $1234567
key_shown:
        dc.w    -1,-1
sign_stays:
        dc.w    60
flake_image:
        dc.b    WHITE+9,WHITE+7,WHITE+7,WHITE+4
        even
song:   incbin  "../music/silver_box.n68s"
        even
room:   incbin  "room.bin"
knobs:  incbin  "knobs.bin"
keys:   incbin  "keys.bin"
faces:  incbin  "face.bin"
        even

        bss
        even
frames: ds.l    1
picture:        ds.w    1
held:   ds.w    1
begins: ds.w    1
step:   ds.w    1
pad_level:      ds.w    16
step_level:     ds.w    16
button_level:   ds.w    4
heard:  ds.w    HEARD_N
saw_note:       ds.w    1
square_note:    ds.w    1
saw_quiet:      ds.w    1
open:   ds.w    1                               ; how open the filter is, 0 – 256, slowly …
open_to:        ds.w    1                       ; … and at once
pulse:  ds.w    1
moon_level:     ds.w    1
lamp_level:     ds.w    1
sign_level:     ds.w    1
sign_on:        ds.w    1
sign_pulse:     ds.w    1
flicker:        ds.w    1
cone:   ds.w    1
spring: ds.w    1
spring_v:       ds.w    1
mouth:  ds.w    1
mouth_time:     ds.w    1
face:   ds.w    1
accented:       ds.b    1
sine_sign:      ds.b    1
        even
palette:        ds.l    256
sprite_table:   ds.b    SPRITES*VID_SPRITE_SIZE
flakes: ds.l    FLAKES*3
red_glow:       ds.b    32*32
amber_glow:     ds.b    32*32
white_glow:     ds.b    32*32
halo:   ds.b    64*64
pictures:       ds.b    PIC*2
