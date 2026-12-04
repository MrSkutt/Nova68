; Nova 68 Basic: music with the synth (PLAY MUSIC, PLAY LOOP and the commands that shape
; the sound), as in AMOS Like Basic. Channels 1–8 are the sound chip's voices 16–23: songs
; take the voices from 0, and sound effects 24–31.
;
; A melody is read into a list of events when it is given; a routine on the vertical blank
; plays them. Time is counted in ticks, 96 to a quarter note, kept as 24.8 fixed point,
; and all channels share it, so they stay in step.

RT_MCH          equ     8
RT_MVOICE       equ     16              ; the first voice
RT_MEVENTS      equ     2048            ; events a channel holds
RT_WHOLE        equ     384             ; ticks in a whole note

; A channel
RT_M_BASE       equ     0               ; L  its events (0 = none yet)
RT_M_PTR        equ     4               ; L  the next event
RT_M_NEXT       equ     8               ; L  the tick it is due
RT_M_OFF        equ     12              ; L  the tick the note is let go, −1 none
RT_M_PLAY       equ     16              ; W  playing
RT_M_LOOP       equ     18              ; W  over and over
RT_M_GATE       equ     20              ; L  percent of the length a note is held
RT_M_BEND       equ     24              ; L  semitones 16.16
RT_M_NOTE       equ     28              ; L  the note's pitch 16.16 (where a glide goes)
RT_M_CUR        equ     32              ; L  the pitch now 16.16
RT_M_GLIDE      equ     36              ; L  glide time in ms, 0 = none
RT_M_GSTEP      equ     40              ; L  glide per frame 16.16
RT_M_DRUMS      equ     44              ; W  1 = a drum channel
RT_M_ARPN       equ     46              ; W  arpeggio steps, 0 = off
RT_M_ARP        equ     48              ; B × 8 the steps, semitones
RT_M_ARPRATE    equ     56              ; L  steps a frame 16.16
RT_M_ARPACC     equ     60              ; L
RT_M_ARPI       equ     64              ; W  the step now
RT_M_SOUNDED    equ     66              ; W  a note has been played (for glides)
RT_M_SIZE       equ     68

; Events: [kind.b][—.b][value.w][length in ticks.l]
EV_NOTE         equ     0
EV_REST         equ     1
EV_DRUM         equ     2
EV_END          equ     3

; D0 = a channel 1–8 → A1 = its voice's registers, A2 = its state, D0 = 0–7
rt_mch: subq.l  #1,d0
        cmp.l   #RT_MCH,d0
        bhs     rt_err_mchannel
        move.l  d0,d1
        add.l   #RT_MVOICE,d1
        lsl.l   #8,d1                   ; × AUD_VOICE
        lea     AUD,a1
        add.l   d1,a1
        move.l  d0,d1
        mulu.w  #RT_M_SIZE,d1
        lea     rt_mchans,a2
        add.l   d1,a2
        rts

; The player is started on the first use: the tempo, the gates and the hook
rt_mstart:
        tst.l   rt_mon
        bne.s   .done
        move.l  #1,rt_mon
        tst.l   rt_mstep
        bne.s   .tempo                  ; PLAY BPM came first
        move.l  #120,d0
        bsr     rt_mbpm
.tempo:
        lea     rt_mchans,a0
        moveq   #RT_MCH-1,d0
.ch:    move.l  #90,RT_M_GATE(a0)
        move.l  #-1,RT_M_OFF(a0)
        lea     RT_M_SIZE(a0),a0
        dbf     d0,.ch
        lea     rt_mtick,a0
        rom     ROM_SETVBLHOOK
.done:  rts

; PLAY BPM: D0 = beats a minute. Ticks a frame = BPM · 96 / 3600, in 24.8
rt_mbpm:
        tst.l   d0
        bgt.s   .ok
        moveq   #1,d0
.ok:    mulu.l  #96*256,d0
        divu.l  #3600,d0
        move.l  d0,rt_mstep
        rts

; PLAY MUSIC / PLAY LOOP: D0 = the channel, A0 = the notes (a string), D1 = 1 to loop
rt_mplay:
        movem.l d3-d7/a3-a5,-(sp)
        move.l  d1,d7
        move.l  a0,-(sp)
        move.l  d0,-(sp)
        bsr     rt_mstart
        move.l  (sp)+,d0
        bsr     rt_mch
        move.l  a1,a5
        move.l  a2,a3
        move.l  (sp)+,a0
        clr.w   RT_M_PLAY(a3)           ; the player leaves it alone while it is set up
        tst.l   RT_M_BASE(a3)
        bne.s   .have
        move.l  a0,-(sp)
        move.l  #RT_MEVENTS*8,d0
        bsr     rt_palloc
        move.l  a0,RT_M_BASE(a3)
        move.l  (sp)+,a0
.have:  bsr     rt_mparse
        move.l  RT_M_BASE(a3),RT_M_PTR(a3)
        move.l  rt_mtime,d0
        lsr.l   #8,d0
        move.l  d0,RT_M_NEXT(a3)        ; now
        move.l  #-1,RT_M_OFF(a3)
        move.w  d7,RT_M_LOOP(a3)
        move.w  #1,RT_M_PLAY(a3)
        movem.l (sp)+,d3-d7/a3-a5
        rts

; Reads the notes at A0 into the events of channel A3.
; "C5:8 E G C6:4. R:4 BD SD" — name, octave, length; R a rest; drums on a drum channel.
rt_mparse:
        bsr     rt_bytes                ; D0 bytes at A2
        move.l  a2,a4
        lea     (a4,d0.l),a2            ; the end
        move.l  RT_M_BASE(a3),a0
        lea     (RT_MEVENTS-1)*8(a0),a1 ; room for the end mark
        moveq   #4,d5                   ; the octave so far
        move.l  #RT_WHOLE/4,d6          ; the length so far
.token: cmp.l   a2,a4
        bhs     .end
        move.b  (a4),d0
        cmp.b   #' ',d0
        bls.s   .space
        cmp.b   #'{',d0
        beq     rt_err_mfx
        cmp.l   a1,a0
        bhs     rt_err_mlong
        bsr     .upper
        ; a drum?
        tst.w   RT_M_DRUMS(a3)
        beq.s   .notdrum
        lea     rt_drumnames,a5
        moveq   #0,d3
.dn:    move.b  (a5)+,d1
        beq.s   .notdrum
        move.b  (a5)+,d2
        cmp.b   d1,d0
        bne.s   .dnext
        move.l  a4,d4
        addq.l  #1,d4
        cmp.l   a2,d4
        bhs.s   .dnext
        move.b  1(a4),d4
        cmp.b   #'a',d4
        blo.s   .dup
        sub.b   #32,d4
.dup:   cmp.b   d2,d4
        bne.s   .dnext
        addq.l  #2,a4
        move.b  #EV_DRUM,(a0)
        move.w  d3,2(a0)
        bra.s   .length
.dnext: addq.w  #1,d3
        bra.s   .dn
.space: addq.l  #1,a4
        bra.s   .token
.notdrum:
        cmp.b   #'R',d0
        bne.s   .note
        addq.l  #1,a4
        move.b  #EV_REST,(a0)
        bra.s   .length
.note:  sub.b   #'A',d0
        cmp.b   #6,d0
        bhi     rt_err_mnote
        ext.w   d0
        lea     rt_mnames,a5
        move.b  (a5,d0.w),d3            ; the semitone of the name
        ext.w   d3
        addq.l  #1,a4
        cmp.l   a2,a4
        bhs.s   .oct
        cmp.b   #'#',(a4)
        bne.s   .flat
        addq.w  #1,d3
        addq.l  #1,a4
        bra.s   .oct
.flat:  cmp.b   #'b',(a4)
        bne.s   .oct
        subq.w  #1,d3
        addq.l  #1,a4
.oct:   bsr     .number                 ; an octave, if there is one
        bmi.s   .sameoct
        move.l  d1,d5
.sameoct:
        move.l  d5,d0
        addq.l  #1,d0
        mulu.w  #12,d0
        add.w   d3,d0                   ; MIDI: C4 = 60
        move.b  #EV_NOTE,(a0)
        move.w  d0,2(a0)
.length:
        cmp.l   a2,a4
        bhs.s   .put
        cmp.b   #':',(a4)
        bne.s   .put
        addq.l  #1,a4
        bsr     .number
        bmi     rt_err_mnote
        tst.l   d1
        beq     rt_err_mnote
        move.l  #RT_WHOLE,d6
        divu.l  d1,d6
        cmp.l   a2,a4
        bhs.s   .put
        cmp.b   #'.',(a4)
        bne.s   .put
        addq.l  #1,a4
        move.l  d6,d0                   ; dotted: half as long again
        lsr.l   #1,d0
        add.l   d0,d6
.put:   move.l  d6,4(a0)
        addq.l  #8,a0
        ; the next token must start with a space
        cmp.l   a2,a4
        bhs.s   .end
        cmp.b   #' ',(a4)
        bhi     rt_err_mnote
        bra     .token
.end:   move.b  #EV_END,(a0)
        clr.l   4(a0)
        rts

; D0 → upper case (a–z)
.upper: cmp.b   #'a',d0
        blo.s   .u
        cmp.b   #'z',d0
        bhi.s   .u
        sub.b   #32,d0
.u:     rts

; Digits at A4 → D1; N set if there are none
.number:
        moveq   #0,d1
        moveq   #-1,d2
.dig:   cmp.l   a2,a4
        bhs.s   .ndone
        moveq   #0,d0
        move.b  (a4),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bhi.s   .ndone
        mulu.l  #10,d1
        add.l   d0,d1
        moveq   #0,d2
        addq.l  #1,a4
        bra.s   .dig
.ndone: tst.l   d2
        rts

; PLAY STOP: D0 = the channel, or −1 for all of them
rt_mstop:
        tst.l   d0
        bmi.s   .all
        bsr     rt_mch
        clr.w   RT_M_PLAY(a2)
        move.l  #CMD_KEYOFF,AUD_CMD(a1)
        rts
.all:   moveq   #RT_MCH,d0
.lp:    move.l  d0,-(sp)
        bsr.s   rt_mstop
        move.l  (sp)+,d0
        subq.l  #1,d0
        bne.s   .lp
        rts

; PLAYING: D0 = the channel → D0 = 1 while it plays
rt_mplaying:
        bsr     rt_mch
        moveq   #0,d0
        move.w  RT_M_PLAY(a2),d0
        rts

; ANYPLAYING → D0 = 1 while any channel plays
rt_manyplaying:
        lea     rt_mchans,a2
        moveq   #RT_MCH-1,d1
.lp:    tst.w   RT_M_PLAY(a2)
        bne.s   .yes
        lea     RT_M_SIZE(a2),a2
        dbf     d1,.lp
        moveq   #0,d0
        rts
.yes:   moveq   #1,d0
        rts

; WAIT MUSIC: D0 = the channel, or −1 for all of them
rt_mwait:
        move.l  d0,-(sp)
.wt:    move.l  (sp),d0
        bmi.s   .any
        bsr.s   rt_mplaying
        bra.s   .test
.any:   bsr.s   rt_manyplaying
.test:  tst.l   d0
        beq.s   .done
        bsr     rt_waitvbl
        bra.s   .wt
.done:  addq.l  #4,sp
        rts

; PLAY WAVE: D0 = the channel, D1 = WAVE_*, or −1 for drums
rt_mwave:
        movem.l d0-d1,-(sp)
        bsr     rt_mstart
        movem.l (sp)+,d0-d1
        move.l  d1,-(sp)
        bsr     rt_mch
        move.l  (sp)+,d1
        bmi.s   .drums
        clr.w   RT_M_DRUMS(a2)
        clr.l   AUD_SMP_FORMAT(a1)
        move.l  d1,AUD_WAVE(a1)
        rts
.drums: move.w  #1,RT_M_DRUMS(a2)
        clr.l   AUD_ATTACK(a1)          ; the drums are heard as they are made
        clr.l   AUD_DECAY(a1)
        move.l  #100<<16,AUD_SUSTAIN(a1)
        move.l  #60<<16,AUD_RELEASE(a1)
        rts

; D0 = the channel → A1 = its voice; the player is started (for the commands that set registers)
rt_mvoice:
        move.l  d0,-(sp)
        bsr     rt_mstart
        move.l  (sp)+,d0
        bra     rt_mch

; PLAY GATE: D0 = the channel, D1 = percent
rt_mgate:
        move.l  d1,-(sp)
        bsr.s   rt_mvoice
        move.l  (sp)+,d1
        cmp.l   #5,d1
        bge.s   .lo
        moveq   #5,d1
.lo:    cmp.l   #100,d1
        ble.s   .hi
        moveq   #100,d1
.hi:    move.l  d1,RT_M_GATE(a2)
        rts

; PLAY BEND: D0 = the channel, D1 = semitones 16.16
rt_mbend:
        move.l  d1,-(sp)
        bsr.s   rt_mvoice
        move.l  (sp)+,RT_M_BEND(a2)
        rts

; PLAY GLIDE: D0 = the channel, D1 = milliseconds
rt_mglide:
        move.l  d1,-(sp)
        bsr.s   rt_mvoice
        move.l  (sp)+,RT_M_GLIDE(a2)
        rts

; PLAY ARP: D0 = the channel, A0 = [count.b][steps.b …] from the compiler, D1 = steps a second 16.16
rt_marp:
        movem.l d1/a0,-(sp)
        bsr.s   rt_mvoice
        movem.l (sp)+,d1/a0
        clr.w   RT_M_ARPN(a2)           ; off while it changes
        divu.l  #60,d1                  ; steps a frame
        move.l  d1,RT_M_ARPRATE(a2)
        moveq   #0,d0
        move.b  (a0)+,d0
        cmp.w   #8,d0
        bls.s   .n
        moveq   #8,d0
.n:     lea     RT_M_ARP(a2),a1
        move.w  d0,d1
        bra.s   .t
.c:     move.b  (a0)+,(a1)+
.t:     dbf     d1,.c
        clr.l   RT_M_ARPACC(a2)
        clr.w   RT_M_ARPI(a2)
        move.w  d0,RT_M_ARPN(a2)
        rts

; PLAY RING / PLAY SYNC: D0 = the channel, D1 = the source channel (0 = off), D2 = 0 ring, 8 sync
rt_mmod:
        movem.l d1-d2,-(sp)
        bsr     rt_mvoice
        movem.l (sp)+,d1-d2
        move.l  d3,-(sp)
        move.l  AUD_MOD_SOURCE(a1),d0
        move.l  #$FF,d3
        lsl.l   d2,d3
        not.l   d3
        and.l   d3,d0                   ; this kind off
        tst.l   d1
        beq.s   .set
        subq.l  #1,d1
        cmp.l   #RT_MCH,d1
        bhs     rt_err_mchannel
        add.l   #RT_MVOICE+1,d1         ; the source voice + 1
        lsl.l   d2,d1
        or.l    d1,d0
.set:   move.l  d0,AUD_MOD_SOURCE(a1)
        move.l  (sp)+,d3
        rts

; ── The player, on the vertical blank ─────────────────────────────

rt_mtick:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  rt_mstep,d0
        add.l   d0,rt_mtime
        move.l  rt_mtime,d7
        lsr.l   #8,d7                   ; the tick now
        lea     rt_mchans,a3
        lea     AUD+(RT_MVOICE*AUD_VOICE),a5
        moveq   #RT_MCH-1,d6
.chan:  tst.w   RT_M_PLAY(a3)
        beq     .glide
        ; let go of the note when its gate is over
        move.l  RT_M_OFF(a3),d0
        bmi.s   .events
        cmp.l   d0,d7
        blo.s   .events
        move.l  #CMD_KEYOFF,AUD_CMD(a5)
        move.l  #-1,RT_M_OFF(a3)
.events:
        cmp.l   RT_M_NEXT(a3),d7
        blo     .glide
        move.l  RT_M_PTR(a3),a4
        move.b  (a4),d0
        cmp.b   #EV_END,d0
        bne.s   .event
        tst.w   RT_M_LOOP(a3)
        beq.s   .over
        move.l  RT_M_BASE(a3),a4
        move.l  a4,RT_M_PTR(a3)
        cmp.b   #EV_END,(a4)
        bne.s   .events
.over:  clr.w   RT_M_PLAY(a3)           ; an empty loop would never end
        bra     .glide
.event: move.l  4(a4),d1                ; the length
        move.l  RT_M_NEXT(a3),d2        ; when it starts
        add.l   d1,RT_M_NEXT(a3)
        addq.l  #8,a4
        move.l  a4,RT_M_PTR(a3)
        cmp.b   #EV_REST,d0
        beq.s   .events
        ; held for the gate's part of the length
        mulu.l  RT_M_GATE(a3),d1
        divu.l  #100,d1
        add.l   d2,d1
        move.l  d1,RT_M_OFF(a3)
        moveq   #0,d1
        move.w  -6(a4),d1               ; the value
        cmp.b   #EV_DRUM,d0
        beq.s   .drum
        swap    d1                      ; the note, 16.16
        move.l  d1,RT_M_NOTE(a3)
        move.l  RT_M_GLIDE(a3),d0
        beq.s   .jump
        tst.w   RT_M_SOUNDED(a3)
        beq.s   .jump
        ; a glide: from where it is to the note in GLIDE ms (≥ one frame)
        mulu.l  #60,d0
        divu.l  #1000,d0
        tst.l   d0
        bne.s   .frames
        moveq   #1,d0
.frames:
        sub.l   RT_M_CUR(a3),d1
        divs.l  d0,d1
        move.l  d1,RT_M_GSTEP(a3)
        bra.s   .on
.jump:  move.l  d1,RT_M_CUR(a3)
        clr.l   RT_M_GSTEP(a3)
.on:    move.w  #1,RT_M_SOUNDED(a3)
        clr.w   RT_M_ARPI(a3)
        clr.l   RT_M_ARPACC(a3)
        bsr     .pitch
        move.l  #CMD_KEYON,AUD_CMD(a5)
        bra     .events
.drum:  move.l  #-1,RT_M_OFF(a3)        ; a drum sounds to its end
        lea     nb_drums,a0
        move.l  (a0,d1.l*4),d0
        beq     .events                 ; (no drums in the program)
        move.l  d0,a0
        move.l  #CMD_CUT,AUD_CMD(a5)
        move.l  #60<<16,AUD_PITCH(a5)
        move.l  #60<<16,AUD_SMP_NOTE(a5)
        move.l  #2,AUD_SMP_FORMAT(a5)
        move.l  4(a0),AUD_SMP_RATE(a5)
        move.l  (a0),AUD_SMP_LENGTH(a5)
        clr.l   AUD_LOOP_START(a5)
        clr.l   AUD_LOOP_END(a5)
        lea     8(a0),a0
        move.l  a0,AUD_SMP_ADDR(a5)
        move.l  #CMD_KEYON,AUD_CMD(a5)
        bra     .events

        ; Glide and arpeggio move the pitch every frame
.glide: tst.w   RT_M_DRUMS(a3)
        bne.s   .next
        tst.w   RT_M_SOUNDED(a3)
        beq.s   .next
        move.l  RT_M_GSTEP(a3),d0
        beq.s   .arp
        move.l  RT_M_CUR(a3),d1
        add.l   d0,d1
        move.l  RT_M_NOTE(a3),d2
        tst.l   d0
        bmi.s   .down
        cmp.l   d2,d1
        blt.s   .gset
        bra.s   .gend
.down:  cmp.l   d2,d1
        bgt.s   .gset
.gend:  move.l  d2,d1
        clr.l   RT_M_GSTEP(a3)
.gset:  move.l  d1,RT_M_CUR(a3)
.arp:   tst.w   RT_M_ARPN(a3)
        beq.s   .set
        move.l  RT_M_ARPACC(a3),d0
        add.l   RT_M_ARPRATE(a3),d0
        move.l  d0,d1
        swap    d1                      ; whole steps passed
        and.l   #$FFFF,d0
        move.l  d0,RT_M_ARPACC(a3)
        add.w   RT_M_ARPI(a3),d1
        ext.l   d1
        divu.w  RT_M_ARPN(a3),d1
        swap    d1                      ; mod the count
        move.w  d1,RT_M_ARPI(a3)
.set:   bsr.s   .pitch
.next:  lea     RT_M_SIZE(a3),a3
        lea     AUD_VOICE(a5),a5
        dbf     d6,.chan
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The voice's pitch: the note now + the bend + the arpeggio's step
.pitch: move.l  RT_M_CUR(a3),d0
        add.l   RT_M_BEND(a3),d0
        tst.w   RT_M_ARPN(a3)
        beq.s   .pset
        move.w  RT_M_ARPI(a3),d1
        move.b  RT_M_ARP(a3,d1.w),d1
        ext.w   d1
        ext.l   d1
        swap    d1
        add.l   d1,d0
.pset:  move.l  d0,AUD_PITCH(a5)
        rts

        data

rt_mnames:      dc.b    9,11,0,2,4,5,7          ; A B C D E F G
rt_drumnames:   dc.b    "BDSDHHOHCYTM",0
        even

        bss

rt_mon:         ds.l    1
rt_mstep:       ds.l    1
rt_mtime:       ds.l    1
rt_mchans:      ds.b    RT_MCH*RT_M_SIZE

        text
