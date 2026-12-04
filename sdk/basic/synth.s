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
RT_M_VTGT       equ     68              ; L  FADE: the volume it goes to (16.16)
RT_M_VSTEP      equ     72              ; L  per frame, 0 = none
RT_M_CTGT       equ     76              ; L  SWEEP: the cut-off it goes to
RT_M_CSTEP      equ     80              ; L
RT_M_SIZE       equ     84

; Events: [kind.b][—.b][value.w][length in ticks.l]
EV_NOTE         equ     0
EV_REST         equ     1
EV_DRUM         equ     2
EV_END          equ     3
EV_REG          equ     4               ; an effect from { }: [4][op][register.w][value.l], no time

; The ops of EV_REG
OP_VOICE        equ     0               ; the voice's register = value
OP_LONG         equ     1               ; the channel's field = value
OP_TARGET       equ     2               ; FADE / SWEEP: where to (register AUD_VOLUME or AUD_CUTOFF)
OP_RAMP         equ     3               ; ... and over value ms
OP_ARPSTEP      equ     4               ; arpeggio step (register = which) = value
OP_ARPN         equ     5               ; arpeggio steps = value
OP_WAVE         equ     6               ; the wave, −1 drums
OP_MOD          equ     7               ; ring (register 0) or sync (8) from channel value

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
        bne.s   .nofx
        bsr     rt_meffects
        bra.s   .token
.nofx:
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

; ── Effects in the notes: {VIBRATO 20, 6; WAVE PULSE} ──────────────
; A4 is at "{", A0 the next event, A1 the last place for one, A2 the end of the text.
; Each effect becomes events that take no time. D5 / D6 are kept (the octave and length).

rt_meffects:
        addq.l  #1,a4
.next:  bsr     rt_mskip
        cmp.l   a2,a4
        bhs     rt_err_mfx
        cmp.b   #';',(a4)
        bne.s   .close
        addq.l  #1,a4
        bra.s   .next
.close: cmp.b   #'}',(a4)
        bne.s   .name
        addq.l  #1,a4
        rts
.name:  bsr     rt_mword
        beq     rt_err_mfx
        lea     rt_fxnames,a5
        bsr     rt_mlookup
        tst.l   d0
        bmi     rt_err_mfx
        lea     rt_fxjump,a5
        move.l  (a5,d1.l*4),a5
        jsr     (a5)
        bra.s   .next

; Skips spaces and commas
rt_mskip:
        cmp.l   a2,a4
        bhs.s   .done
        cmp.b   #' ',(a4)
        bls.s   .skip
        cmp.b   #',',(a4)
        bne.s   .done
.skip:  addq.l  #1,a4
        bra.s   rt_mskip
.done:  rts

; A word at A4 into rt_mwordbuf, in upper case. D0 = its length (Z if none)
rt_mword:
        bsr.s   rt_mskip
        move.l  a6,-(sp)                ; (a procedure's frame; A5 may hold a table)
        lea     rt_mwordbuf,a6
        moveq   #0,d0
.ch:    cmp.l   a2,a4
        bhs.s   .end
        move.b  (a4),d1
        cmp.b   #'a',d1
        blo.s   .up
        cmp.b   #'z',d1
        bhi.s   .end
        sub.b   #32,d1
.up:    cmp.b   #'0',d1
        blo.s   .end
        cmp.b   #'9',d1
        bls.s   .take
        cmp.b   #'A',d1
        blo.s   .end
        cmp.b   #'Z',d1
        bhi.s   .end
.take:  addq.l  #1,a4
        cmp.w   #15,d0
        bhs.s   .ch                     ; longer words: the rest is left out
        move.b  d1,(a6)+
        addq.w  #1,d0
        bra.s   .ch
.end:   clr.b   (a6)
        move.l  (sp)+,a6
        tst.w   d0
        rts

; rt_mwordbuf in the table at A5 ([name, 0, value.b] …, 0) → D1 = the value, D0 = 0; −1 if missing
rt_mlookup:
        move.l  a6,-(sp)                ; (a procedure's frame)
.entry: tst.b   (a5)
        beq.s   .none
        lea     rt_mwordbuf,a6
.cmp:   move.b  (a5)+,d0
        cmp.b   (a6)+,d0
        bne.s   .skip
        tst.b   d0
        bne.s   .cmp
        move.b  (a5),d1                 ; found
        ext.w   d1
        ext.l   d1
        moveq   #0,d0
        move.l  (sp)+,a6
        rts
.skip:  tst.b   d0                      ; to the end of this name, past its value
        beq.s   .val
.rest:  tst.b   (a5)+
        bne.s   .rest
.val:   addq.l  #1,a5
        bra.s   .entry
.none:  moveq   #-1,d0
        move.l  (sp)+,a6
        rts

; A word that must be in the table at A5 → D1
rt_mwordarg:
        bsr     rt_mword
        beq     rt_err_mfx
        bsr.s   rt_mlookup
        tst.l   d0
        bmi     rt_err_mfx
        rts

; A number at A4 (−12, 0.3, 2000) → D1 in 16.16; N set if there is none
rt_mnum:
        bsr     rt_mskip
        cmp.l   a2,a4
        bhs.s   .none
        moveq   #0,d4                   ; negative?
        cmp.b   #'-',(a4)
        bne.s   .int
        moveq   #1,d4
        addq.l  #1,a4
.int:   moveq   #0,d1
        moveq   #0,d3                   ; digits read
.id:    cmp.l   a2,a4
        bhs.s   .frac
        moveq   #0,d0
        move.b  (a4),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bhi.s   .frac
        mulu.l  #10,d1
        add.l   d0,d1
        addq.l  #1,a4
        addq.l  #1,d3
        bra.s   .id
.frac:  swap    d1
        clr.w   d1                      ; the whole part, 16.16
        cmp.l   a2,a4
        bhs.s   .sign
        cmp.b   #'.',(a4)
        bne.s   .sign
        addq.l  #1,a4
        move.l  #65536,d2               ; the weight of the next digit, × 10
.fd:    cmp.l   a2,a4
        bhs.s   .sign
        moveq   #0,d0
        move.b  (a4),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bhi.s   .sign
        divu.l  #10,d2
        mulu.l  d2,d0
        add.l   d0,d1
        addq.l  #1,a4
        addq.l  #1,d3
        bra.s   .fd
.sign:  tst.l   d3
        beq.s   .none
        tst.l   d4
        beq.s   .pos
        neg.l   d1
.pos:   moveq   #0,d0                   ; N clear
        rts
.none:  moveq   #-1,d0
        rts

; An event: D0 = the op, D2 = the register or field, D1 = the value
rt_memit:
        cmp.l   a1,a0
        bhs     rt_err_mlong
        move.b  #EV_REG,(a0)
        move.b  d0,1(a0)
        move.w  d2,2(a0)
        move.l  d1,4(a0)
        addq.l  #8,a0
        rts

; Numbers into the voice's registers in the table at A5 (dc.w …, −1): the first is
; needed, the rest may be left out
rt_mregs:
        bsr     rt_mnum
        bmi     rt_err_mfx
rt_mregs_more:                          ; (with the first number in D1)
        move.w  (a5)+,d2
        ext.l   d2
        moveq   #OP_VOICE,d0
        bsr.s   rt_memit
        tst.w   (a5)
        bmi.s   .done
        bsr     rt_mnum
        bpl.s   rt_mregs_more
.done:  rts

; A whole number for a field of the channel: D2 = the field
rt_mfield:
        bsr     rt_mnum
        bmi     rt_err_mfx
        swap    d1
        ext.l   d1
        moveq   #OP_LONG,d0
        bra.s   rt_memit

; The effects
rt_fx_wave:
        lea     rt_mwaves,a5
        bsr     rt_mwordarg
        moveq   #OP_WAVE,d0
        moveq   #0,d2
        bra     rt_memit
rt_fx_volume:
        bsr     rt_mnum
        bmi     rt_err_mfx
        muls.l  #100,d1
        move.w  #AUD_VOLUME,d2
        moveq   #OP_VOICE,d0
        bra     rt_memit
rt_fx_fade:
        bsr     rt_mnum
        bmi     rt_err_mfx
        muls.l  #100,d1
        move.w  #AUD_VOLUME,d2
        bra.s   rt_fx_ramp
rt_fx_sweep:
        bsr     rt_mnum
        bmi     rt_err_mfx
        move.w  #AUD_CUTOFF,d2
rt_fx_ramp:
        ext.l   d2
        moveq   #OP_TARGET,d0
        bsr     rt_memit
        bsr     rt_mnum
        bmi     rt_err_mfx
        swap    d1
        ext.l   d1                      ; whole ms
        moveq   #OP_RAMP,d0
        bra     rt_memit
rt_fx_adsr:
        lea     rt_mr_adsr,a5
        bra     rt_mregs
rt_fx_gate:
        move.w  #RT_M_GATE,d2
        bra     rt_mfield
rt_fx_glide:
        move.w  #RT_M_GLIDE,d2
        bra     rt_mfield
rt_fx_pulse:
        lea     rt_mr_pulse,a5
        bra     rt_mregs
rt_fx_filter:
        lea     rt_mfilters,a5
        bsr     rt_mwordarg
        move.w  #AUD_FILTER,d2
        ext.l   d2
        moveq   #OP_VOICE,d0
        bsr     rt_memit
        bsr     rt_mnum                 ; the frequency and resonance may follow
        bmi.s   .done
        lea     rt_mr_cutres,a5
        bra     rt_mregs_more
.done:  rts
rt_fx_cut:
        lea     rt_mr_cut,a5
        bra     rt_mregs
rt_fx_res:
        lea     rt_mr_res,a5
        bra     rt_mregs
rt_fx_filterenv:
        lea     rt_mr_fenv,a5
        bra     rt_mregs
rt_fx_vibrato:
        lea     rt_mr_vib,a5
        bra     rt_mregs
rt_fx_echo:
        lea     rt_mr_echo,a5
        bra     rt_mregs
rt_fx_pan:
        lea     rt_mr_pan,a5
        bra     rt_mregs
rt_fx_bend:
        bsr     rt_mnum
        bmi     rt_err_mfx
        move.w  #RT_M_BEND,d2
        ext.l   d2
        moveq   #OP_LONG,d0
        bra     rt_memit
rt_fx_arprate:
        bsr     rt_mnum
        bmi     rt_err_mfx
        divu.l  #60,d1                  ; steps a frame
        move.w  #RT_M_ARPRATE,d2
        ext.l   d2
        moveq   #OP_LONG,d0
        bra     rt_memit
rt_fx_arp:                              ; the steps; none turns it off
        moveq   #0,d2
.step:  bsr     rt_mnum
        bmi.s   .count
        cmp.w   #8,d2
        bhs.s   .step                   ; more than 8: left out
        swap    d1                      ; whole semitones
        moveq   #OP_ARPSTEP,d0
        move.l  d2,-(sp)
        bsr     rt_memit
        move.l  (sp)+,d2
        addq.w  #1,d2
        bra.s   .step
.count: move.l  d2,d1
        moveq   #OP_ARPN,d0
        bra     rt_memit
rt_fx_ring:
        moveq   #0,d2
        bra.s   rt_fx_mod
rt_fx_sync:
        moveq   #8,d2
rt_fx_mod:
        move.l  d2,-(sp)
        bsr     rt_mnum
        bmi     rt_err_mfx
        swap    d1
        ext.l   d1
        move.l  (sp)+,d2
        moveq   #OP_MOD,d0
        bra     rt_memit
rt_fx_osc2:
        bsr     rt_mword
        beq     rt_err_mfx
        lea     rt_mwaves,a5
        bsr     rt_mlookup
        tst.l   d0
        bmi     rt_err_mfx
        addq.l  #1,d1                   ; the wave + 1; OFF (−2 in the table) gives off
        bpl.s   .on
        moveq   #0,d1
.on:    move.w  #AUD_OSC2,d2
        ext.l   d2
        moveq   #OP_VOICE,d0
        bsr     rt_memit
        tst.l   d1
        beq.s   .done
        ; semitones · 100 + cents
        bsr     rt_mnum
        bmi.s   .done
        muls.l  #100,d1
        move.l  d1,-(sp)
        bsr     rt_mnum
        bpl.s   .cents
        moveq   #0,d1
.cents: add.l   (sp)+,d1
        move.w  #AUD_OSC2_PITCH,d2
        ext.l   d2
        moveq   #OP_VOICE,d0
        bsr     rt_memit
        bsr     rt_mnum                 ; the mix
        bmi.s   .done
        move.w  #AUD_OSC2_MIX,d2
        ext.l   d2
        moveq   #OP_VOICE,d0
        bra     rt_memit
.done:  rts
rt_fx_lfo:
        bsr     rt_mnum                 ; 1 or 2
        bmi     rt_err_mfx
        swap    d1
        move.l  #AUD_LFO1,d2
        cmp.w   #2,d1
        bne.s   .one
        move.l  #AUD_LFO2,d2
.one:   move.l  d2,-(sp)
        lea     rt_mtargets,a5
        bsr     rt_mwordarg
        move.l  (sp),d2
        tst.l   d1
        bne.s   .on
        moveq   #OP_VOICE,d0            ; OFF
        bsr     rt_memit
        addq.l  #4,sp
        rts
.on:    lsl.l   #8,d1
        move.l  d1,-(sp)
        lea     rt_mshapes,a5
        bsr     rt_mwordarg
        or.l    (sp)+,d1
        or.l    #LFO_RETRIGGER,d1
        move.l  (sp),d2
        moveq   #OP_VOICE,d0
        bsr     rt_memit
        move.l  (sp)+,d2                ; depth, rate and delay follow the register
        lea     rt_mr_lfo1,a5
        cmp.l   #AUD_LFO1,d2
        beq.s   .regs
        lea     rt_mr_lfo2,a5
.regs:  bsr     rt_mnum
        bmi.s   .done
        bra     rt_mregs_more
.done:  rts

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
.event: cmp.b   #EV_REG,d0
        bne.s   .timed
        bsr     .effect                 ; takes no time
        addq.l  #8,a4
        move.l  a4,RT_M_PTR(a3)
        bra     .events
.timed: move.l  4(a4),d1                ; the length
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

        ; FADE and SWEEP move the volume and the cut-off every frame
.glide: move.l  RT_M_VSTEP(a3),d0
        beq.s   .nofade
        lea     RT_M_VTGT(a3),a0
        lea     AUD_VOLUME(a5),a1
        bsr     .ramp
        move.l  d0,RT_M_VSTEP(a3)
.nofade:
        move.l  RT_M_CSTEP(a3),d0
        beq.s   .nosweep
        lea     RT_M_CTGT(a3),a0
        lea     AUD_CUTOFF(a5),a1
        bsr     .ramp
        move.l  d0,RT_M_CSTEP(a3)
.nosweep:
        ; Glide and arpeggio move the pitch every frame
        tst.w   RT_M_DRUMS(a3)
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
.set:   bsr     .pitch
.next:  lea     RT_M_SIZE(a3),a3
        lea     AUD_VOICE(a5),a5
        dbf     d6,.chan
        movem.l (sp)+,d0-d7/a0-a6
        rts

; One frame of a ramp: D0 = the step, (A0) = the target, (A1) = the register.
; Out: D0 = the step, 0 when it has got there.
.ramp:  move.l  (a1),d1
        add.l   d0,d1
        tst.l   d0
        bmi.s   .rdown
        cmp.l   (a0),d1
        blt.s   .rset
        bra.s   .rend
.rdown: cmp.l   (a0),d1
        bgt.s   .rset
.rend:  move.l  (a0),d1
        moveq   #0,d0
.rset:  move.l  d1,(a1)
        rts

; An effect event at A4, for channel A3 and voice A5
.effect:
        moveq   #0,d0
        move.b  1(a4),d0                ; the op
        move.w  2(a4),d2                ; the register or field
        ext.l   d2
        move.l  4(a4),d1                ; the value
        cmp.b   #OP_VOICE,d0
        bne.s   .e1
        move.l  d1,(a5,d2.l)
        rts
.e1:    cmp.b   #OP_LONG,d0
        bne.s   .e2
        move.l  d1,(a3,d2.l)
        rts
.e2:    cmp.b   #OP_TARGET,d0
        bne.s   .e3
        cmp.w   #AUD_VOLUME,d2
        bne.s   .ec
        move.l  d1,RT_M_VTGT(a3)
        rts
.ec:    move.l  d1,RT_M_CTGT(a3)
        rts
.e3:    cmp.b   #OP_RAMP,d0
        bne.s   .e4
        mulu.l  #60,d1                  ; ms → frames, at least one
        divu.l  #1000,d1
        tst.l   d1
        bne.s   .fr
        moveq   #1,d1
.fr:    lea     RT_M_VTGT(a3),a0
        lea     RT_M_VSTEP(a3),a1
        cmp.w   #AUD_VOLUME,d2
        beq.s   .rv
        lea     RT_M_CTGT(a3),a0
        lea     RT_M_CSTEP(a3),a1
.rv:    move.l  (a0),d0
        sub.l   (a5,d2.l),d0            ; how far, from where the register is
        divs.l  d1,d0
        bne.s   .rs
        move.l  (a0),(a5,d2.l)          ; too close to move: there at once
.rs:    move.l  d0,(a1)
        rts
.e4:    cmp.b   #OP_ARPSTEP,d0
        bne.s   .e5
        and.w   #7,d2
        move.b  d1,RT_M_ARP(a3,d2.w)
        rts
.e5:    cmp.b   #OP_ARPN,d0
        bne.s   .e6
        clr.w   RT_M_ARPI(a3)
        clr.l   RT_M_ARPACC(a3)
        move.w  d1,RT_M_ARPN(a3)
        tst.l   RT_M_ARPRATE(a3)
        bne.s   .arpok
        move.l  #(50<<16)/60,RT_M_ARPRATE(a3)   ; 50 steps a second if no rate was given
.arpok: rts
.e6:    cmp.b   #OP_WAVE,d0
        bne.s   .e7
        tst.l   d1
        bmi.s   .edrum
        clr.w   RT_M_DRUMS(a3)
        clr.l   AUD_SMP_FORMAT(a5)
        move.l  d1,AUD_WAVE(a5)
        rts
.edrum: move.w  #1,RT_M_DRUMS(a3)
        clr.l   AUD_ATTACK(a5)
        clr.l   AUD_DECAY(a5)
        move.l  #100<<16,AUD_SUSTAIN(a5)
        move.l  #60<<16,AUD_RELEASE(a5)
        rts
.e7:    move.l  AUD_MOD_SOURCE(a5),d0   ; OP_MOD
        move.l  #$FF,d3
        lsl.l   d2,d3
        not.l   d3
        and.l   d3,d0
        subq.l  #1,d1
        cmp.l   #RT_MCH,d1
        bhs.s   .moff                   ; 0 (or out of range): off
        add.l   #RT_MVOICE+1,d1
        lsl.l   d2,d1
        or.l    d1,d0
.moff:  move.l  d0,AUD_MOD_SOURCE(a5)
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

; The effects' names, numbered for rt_fxjump
rt_fxnames:
        dc.b    "WAVE",0,0,"VOLUME",0,1,"FADE",0,2,"ADSR",0,3,"GATE",0,4,"PULSE",0,5
        dc.b    "FILTER",0,6,"CUT",0,7,"RES",0,8,"SWEEP",0,9,"FILTERENV",0,10,"VIBRATO",0,11
        dc.b    "ARP",0,12,"ARPRATE",0,13,"GLIDE",0,14,"BEND",0,15,"RING",0,16,"SYNC",0,17
        dc.b    "OSC2",0,18,"LFO",0,19,"ECHO",0,20,"PAN",0,21,0
rt_mwaves:
        dc.b    "SQUARE",0,0,"TRIANGLE",0,1,"SAWTOOTH",0,2,"SAW",0,2,"NOISE",0,3,"PULSE",0,4
        dc.b    "SINE",0,6,"DRUMS",0,-1,"OFF",0,-2,0
rt_mfilters:
        dc.b    "OFF",0,0,"LOW",0,1,"HIGH",0,2,"BAND",0,3,0
rt_mtargets:
        dc.b    "OFF",0,0,"PITCH",0,1,"VOLUME",0,2,"CUTOFF",0,3,"RESONANCE",0,4,"PULSE",0,5
        dc.b    "PULSEWIDTH",0,5,"OSC2",0,6,"OSC2PITCH",0,6,"OSC2MIX",0,7,"PAN",0,8,0
rt_mshapes:
        dc.b    "SINE",0,0,"TRIANGLE",0,1,"SQUARE",0,2,"SAWUP",0,3,"SAW",0,3,"SAWDOWN",0,4
        dc.b    "RANDOM",0,5,0
        even
rt_fxjump:
        dc.l    rt_fx_wave,rt_fx_volume,rt_fx_fade,rt_fx_adsr,rt_fx_gate,rt_fx_pulse
        dc.l    rt_fx_filter,rt_fx_cut,rt_fx_res,rt_fx_sweep,rt_fx_filterenv,rt_fx_vibrato
        dc.l    rt_fx_arp,rt_fx_arprate,rt_fx_glide,rt_fx_bend,rt_fx_ring,rt_fx_sync
        dc.l    rt_fx_osc2,rt_fx_lfo,rt_fx_echo,rt_fx_pan
; The registers the numbers of an effect go to
rt_mr_adsr:     dc.w    AUD_ATTACK,AUD_DECAY,AUD_SUSTAIN,AUD_RELEASE,-1
rt_mr_pulse:    dc.w    AUD_PULSEWIDTH,AUD_PWM_DEPTH,AUD_PWM_RATE,-1
rt_mr_cutres:   dc.w    AUD_CUTOFF,AUD_RESONANCE,-1
rt_mr_cut:      dc.w    AUD_CUTOFF,-1
rt_mr_res:      dc.w    AUD_RESONANCE,-1
rt_mr_fenv:     dc.w    AUD_FENV_DEPTH,AUD_FENV_ATTACK,AUD_FENV_DECAY,-1
rt_mr_vib:      dc.w    AUD_VIB_DEPTH,AUD_VIB_RATE,-1
rt_mr_echo:     dc.w    AUD_ECHO_MIX,AUD_ECHO_TIME,AUD_ECHO_FB,-1
rt_mr_pan:      dc.w    AUD_PAN,-1
rt_mr_lfo1:     dc.w    AUD_LFO1_DEPTH,AUD_LFO1_RATE,AUD_LFO1_DELAY,-1
rt_mr_lfo2:     dc.w    AUD_LFO2_DEPTH,AUD_LFO2_RATE,AUD_LFO2_DELAY,-1
        even

        bss

rt_mon:         ds.l    1
rt_mstep:       ds.l    1
rt_mtime:       ds.l    1
rt_mchans:      ds.b    RT_MCH*RT_M_SIZE
rt_mwordbuf:    ds.b    16

        text
