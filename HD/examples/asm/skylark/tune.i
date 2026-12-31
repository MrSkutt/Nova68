; tune.i – Skylark's music: slow chords, one after another, and now and then a note of them higher up, never the same twice.

V_CHORD         equ     0                       ; voices: two times four for the chords, and three for the notes
V_NOTE          equ     8
NOTES           equ     3
CHORD_TIME      equ     460                     ; frames a chord lasts
CHORDS          equ     8

        text
tune_init:
        lea     AUD+(V_CHORD*AUD_VOICE),a0
        moveq   #8-1,d1
.chord: lea     chord_sound,a1
        bsr     voice_set
        lea     AUD_VOICE(a0),a0
        dbf     d1,.chord
        moveq   #NOTES-1,d1
.note:  lea     note_sound,a1
        bsr     voice_set
        lea     AUD_VOICE(a0),a0
        dbf     d1,.note
        clr.w   chord_left
        move.w  #200,note_left
        rts

tune:   tst.w   cfg_quiet
        beq.s   .plays
        tst.w   chord_left                      ; turned off: what sounds fades
        beq.s   .done
        clr.w   chord_left
        lea     AUD+(V_CHORD*AUD_VOICE),a0
        moveq   #8-1,d1
.off:   move.l  #CMD_KEYOFF,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d1,.off
.done:  rts
.plays: subq.w  #1,chord_left
        bpl     .same
        move.w  #CHORD_TIME-1,chord_left
        move.w  chord_at,d0                     ; the old one fades while the new one comes
        and.w   #1,d0
        mulu.w  #4*AUD_VOICE,d0
        lea     AUD+(V_CHORD*AUD_VOICE),a0
        lea     (a0,d0.l),a1
        moveq   #4-1,d1
.old:   move.l  #CMD_KEYOFF,AUD_CMD(a1)
        lea     AUD_VOICE(a1),a1
        dbf     d1,.old
        addq.w  #1,chord_at
        cmp.w   #CHORDS,chord_at
        blo.s   .in
        clr.w   chord_at
.in:    moveq   #0,d0
        move.w  chord_at,d0
        lea     chords,a2
        lea     (a2,d0.w*4),a2
        and.w   #1,d0
        mulu.w  #4*AUD_VOICE,d0
        add.l   d0,a0
        moveq   #4-1,d1
.new:   moveq   #0,d2
        move.b  (a2)+,d2
        swap    d2
        move.l  d2,AUD_PITCH(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d1,.new
.same:  subq.w  #1,note_left                    ; a note of the chord, one or two octaves up
        bpl     .done
        bsr     random
        move.w  d0,d3
        and.w   #3,d0
        lea     note_times,a0
        move.w  (a0,d0.w*2),note_left
        tst.w   dark                            ; (fewer at night)
        beq.s   .day
        add.w   #70,note_left
.day:   moveq   #0,d0
        move.w  chord_at,d0
        lea     chords,a2
        lea     (a2,d0.w*4),a2
        lsr.w   #3,d3
        move.w  d3,d0
        and.w   #3,d0
        moveq   #0,d2
        move.b  (a2,d0.w),d2
        add.w   #12,d2
        cmp.w   #66,d2
        bhs.s   .high
        add.w   #12,d2
.high:  btst    #4,d3
        beq.s   .low
        add.w   #12,d2
.low:   cmp.w   last_note,d2                    ; (not the same again)
        bne.s   .other
        add.w   #12,d2
        cmp.w   #92,d2
        blo.s   .other
        sub.w   #24,d2
.other: move.w  d2,last_note
        addq.w  #1,note_voice
        cmp.w   #NOTES,note_voice
        blo.s   .which
        clr.w   note_voice
.which: moveq   #0,d0
        move.w  note_voice,d0
        mulu.w  #AUD_VOICE,d0
        lea     AUD+(V_NOTE*AUD_VOICE),a0
        add.l   d0,a0
        swap    d2
        clr.w   d2
        move.l  d2,AUD_PITCH(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        rts

; The voice A0 as the list A1 says: registers and values, −1 at its end
voice_set:
        move.l  #CMD_CUT,AUD_CMD(a0)
.each:  move.w  (a1)+,d0
        bmi.s   .done
        move.l  (a1)+,(a0,d0.w)
        bra.s   .each
.done:  rts

tune_off:
        lea     AUD+(V_CHORD*AUD_VOICE),a0
        moveq   #V_NOTE+NOTES-1,d1
.each:  move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d1,.each
        rts

        data
        even
chords:         dc.b    41,53,60,64             ; F, with a seventh, …
                dc.b    45,52,60,67             ; A minor
                dc.b    38,53,57,64             ; D minor, with a ninth
                dc.b    43,50,60,62             ; G
                dc.b    36,52,59,67             ; C
                dc.b    45,52,60,64             ; A minor
                dc.b    41,57,60,67             ; F, with a ninth
                dc.b    43,53,59,62             ; G, with a seventh
note_times:     dc.w    55,110,115,230
chord_sound:    dc.w    AUD_WAVE
                dc.l    WAVE_TRIANGLE
                dc.w    AUD_OSC2
                dc.l    WAVE_SAW+1
                dc.w    AUD_OSC2_PITCH
                dc.l    9<<16
                dc.w    AUD_OSC2_MIX
                dc.l    26<<16
                dc.w    AUD_FILTER
                dc.l    FILTER_LOW
                dc.w    AUD_CUTOFF
                dc.l    820<<16
                dc.w    AUD_RESONANCE
                dc.l    8<<16
                dc.w    AUD_ATTACK
                dc.l    2600<<16
                dc.w    AUD_DECAY
                dc.l    2000<<16
                dc.w    AUD_SUSTAIN
                dc.l    80<<16
                dc.w    AUD_RELEASE
                dc.l    3200<<16
                dc.w    AUD_REVERB_SEND
                dc.l    45<<16
                dc.w    AUD_VOLUME
                dc.l    11<<16
                dc.w    -1
note_sound:     dc.w    AUD_WAVE
                dc.l    WAVE_TRIANGLE
                dc.w    AUD_OSC2
                dc.l    WAVE_SINE+1
                dc.w    AUD_OSC2_PITCH
                dc.l    1200<<16
                dc.w    AUD_OSC2_MIX
                dc.l    20<<16
                dc.w    AUD_FILTER
                dc.l    FILTER_LOW
                dc.w    AUD_CUTOFF
                dc.l    2600<<16
                dc.w    AUD_ATTACK
                dc.l    12<<16
                dc.w    AUD_DECAY
                dc.l    1700<<16
                dc.w    AUD_SUSTAIN
                dc.l    0
                dc.w    AUD_RELEASE
                dc.l    900<<16
                dc.w    AUD_REVERB_SEND
                dc.l    60<<16
                dc.w    AUD_VOLUME
                dc.l    12<<16
                dc.w    -1

        bss
        even
chord_left:     ds.w    1
chord_at:       ds.w    1
note_left:      ds.w    1
note_voice:     ds.w    1
last_note:      ds.w    1
