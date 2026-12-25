; Nova 68 – the tracker player
;
; Plays songs in the .n68s format (docs/manual/35-songs.md), converted from the tracker in
; AMOS Like Basic, and register streams ("N68R"), the writes to the voices frame by frame that a
; chip's song becomes (YM songs, made by the host). The logic follows ChiptuneSynth.Tracker.cs in AMOS Like Basic
; function by function: StartTrack, TrackTick, ReadRow, TickEffects,
; UpdateTrackVoice, TriggerTrackNote, SetVoiceFromInstrument and AdvanceRow.
;
; The player is run by the timer (level 5) with audio sync, so everything it writes
; to the sound chip is heard on the tick's sample. Pitch, volume, envelopes and pan
; are computed in the FPU, as ChiptuneSynth does with doubles.
;
; Not yet: EFx (invert loop) and the GHOST mode's Q.

; --- The player's RAM ($1000–$253F) ------------------------------------------

MUS             equ     $1000
m_song          equ     MUS+$00         ; L  address of the song
m_playing       equ     MUS+$04         ; B  playing
m_loop          equ     MUS+$05         ; B  start again at the end
m_jump          equ     MUS+$06         ; B  jump at the next row (B, D, E6)
m_patloop       equ     MUS+$07         ; B  the jump is an E6 loop
m_repeatrow     equ     MUS+$08         ; B  the row is repeated by EE
m_led           equ     MUS+$09         ; B  the Amiga's filter (E0x)
m_jumpset       equ     MUS+$0A         ; B  (ReadRow) a jump was given
m_breakset      equ     MUS+$0B         ; B  (ReadRow) a row was given
m_patloopset    equ     MUS+$0C         ; B  (ReadRow) the jump is an E6 loop
m_channels      equ     MUS+$0E         ; W
m_order         equ     MUS+$10         ; W  position in the order list
m_row           equ     MUS+$12         ; W
m_tick          equ     MUS+$14         ; W
m_speed         equ     MUS+$16         ; W
m_tempo         equ     MUS+$18         ; W
m_rowdelay      equ     MUS+$1A         ; W  EE
m_jumporder     equ     MUS+$1C         ; W
m_breakrow      equ     MUS+$1E         ; W
m_global        equ     MUS+$20         ; W  the song's volume 0–64 (V, W)
m_posorder      equ     MUS+$22         ; W  the row playing right now
m_posrow        equ     MUS+$24         ; W
m_ordercount    equ     MUS+$26         ; W
m_instcount     equ     MUS+$28         ; W
m_rows          equ     MUS+$2A         ; W  rows in the current pattern
m_rowptr        equ     MUS+$2C         ; L  first cell of the current row
m_insts         equ     MUS+$30         ; L  the instruments
m_orderlist     equ     MUS+$34         ; L  the order list
m_pattab        equ     MUS+$38         ; L  the pattern table
m_stream        equ     MUS+$3C         ; B  the song is a register stream
m_sptr          equ     MUS+$40         ; L  the stream's next frame
m_frame         equ     MUS+$44         ; L  its number
m_sound         equ     MUS+$48         ; B  the song is a sound the host plays (N68P)
m_mute          equ     MUS+$4C         ; L  the channels not heard (bit n: channel n), MusicMute
m_refresh       equ     MUS+$50         ; B  the instruments were written anew, the voices get theirs at the next tick
                                        ;    (the editor's tracker sets it, TrackerEngine, as a knob turns)
m_fxnow         equ     MUS+$51         ; B  effects to apply at the next tick (m_fxnew): the editor's tracker, as a
                                        ;    knob turned is recorded (TrackerEngine.EffectNow)
m_fxcell        equ     MUS+$58         ; 8 bytes: the cell an effect applied now is read from
m_fxnew         equ     MUS+$60         ; 32 W: a channel's effect (high byte) and parameter to apply, 0 = none

m_sync          equ     MUS+$A0         ; L  the song's markers (Sxx): how many so far (W), the last one's value (W)

m_slide         equ     MUS+$A4         ; 32 B  a channel's note is held into its next, which is slid to (Zxx): 0 = no,
                                        ;    1 = in the instrument's time, otherwise in so many ms
m_gate          equ     MUS+$C4         ; 32 B  ticks until its note is let go by itself (I_GATE), 0 = never

MUS_CH          equ     MUS+$100        ; 32 channels of CH_SIZE bytes
MUS_HITS        equ     MUS+$1100       ; 256 L, an instrument each: how many notes of it so far (W), the last one's
                                        ;    note and volume (B, B); then 16 L, the same for a drum kit's pads
MUS_HITS_N      equ     256+16
CH_SIZE         equ     128

; A channel (TrackChannel in AMOS Like Basic)
CH_INST         equ     0               ; L  the instrument's record, 0 = none
CH_NOTE         equ     4               ; D  the note in semitones
CH_PTARGET      equ     12              ; D  the portamento's target
CH_FADE         equ     20              ; D  fade-out 1 – 0
CH_PAN          equ     28              ; D  pan from 8xx/Pxy (when OVR_PAN)
CH_VPAN         equ     36              ; D  the voice's pan as last written
CH_TOFFSET      equ     44              ; L  the table's pitch, 16.16
CH_CUTOFF       equ     48              ; L  Gxx, Hz 16.16 (when OVR_CUTOFF)
CH_RES          equ     52              ; L  Hxx, percent 16.16 (when OVR_RES)
CH_PW           equ     56              ; L  Ixx, percent 16.16 (when OVR_PW)
CH_VIBPHASE     equ     60              ; L
CH_TREMPHASE    equ     64              ; L
CH_NOTETICKS    equ     68              ; L  ticks since the note started (J)
CH_ENVTICK      equ     72              ; L
CH_PANENVTICK   equ     76              ; L
CH_TREMORPOS    equ     80              ; L
CH_VOICE        equ     84              ; L  the voice's registers
CH_INSTNUM      equ     88              ; W
CH_VOL          equ     90              ; W  0–64
CH_PSPEED       equ     92              ; W
CH_VIBSPEED     equ     94              ; W
CH_VIBDEPTH     equ     96              ; W
CH_TREMSPEED    equ     98              ; W
CH_TREMDEPTH    equ     100             ; W
CH_VIBWAVE      equ     102             ; W
CH_TREMWAVE     equ     104             ; W
CH_LOOPROW      equ     106             ; W
CH_LOOPCOUNT    equ     108             ; W
CH_TINDEX       equ     110             ; W
CH_DELAYNOTE    equ     112             ; W  EDx, −1 = none
CH_EFFECT       equ     114             ; B
CH_PARAM        equ     115             ; B
CH_ACTIVE       equ     116             ; B
CH_KEYOFF       equ     117             ; B
CH_GLISS        equ     118             ; B
CH_OVR          equ     119             ; B  OVR_*
CH_VFILTER      equ     120             ; B  the voice's filter mode
CH_GLIDE        equ     121             ; B  G, H, I gliding to the next row's (bits 0–2: glide_setup)
CH_GSTART       equ     122             ; 3 B  their parameters at the row …
CH_GTARGET      equ     125             ; 3 B  … and at the next

OVR_CUTOFF      equ     0
OVR_RES         equ     1
OVR_PW          equ     2
OVR_PAN         equ     3

; The song's header and instruments (docs/manual/35-songs.md)
H_CHANNELS      equ     $06
H_SPEED         equ     $08
H_TEMPO         equ     $0A
H_ORDERCOUNT    equ     $0C
H_INSTCOUNT     equ     $10
H_ORDER         equ     $14
H_PATTAB        equ     $18
H_INSTS         equ     $1C
H_START         equ     $2C             ; W  the position it starts at (0 the first) …
H_STARTROW      equ     $2E             ; W  … and its row

I_FLAGS         equ     $00             ; W
I_DEFVOL        equ     $02             ; W
I_VOLUME        equ     $04             ; D
I_PAN           equ     $0C             ; L  percent 16.16
I_FADE          equ     $10             ; L  ms 16.16
I_LFO1ROWS      equ     $14             ; W
I_LFO2ROWS      equ     $16             ; W
I_ECHOROWS      equ     $18             ; W
I_TABLELOOP     equ     $1A             ; W
I_TABLECOUNT    equ     $1C             ; W
I_TABLE         equ     $20             ; L
I_VOLENV        equ     $24             ; L
I_PANENV        equ     $28             ; L
I_CHOKE         equ     $2C             ; W  the choke group, 0 = none
I_PAD           equ     $2E             ; W  a drum kit's sound: its pad, 1–16, 0 = none
I_GATE          equ     $30             ; W  how much of its row a note is held, percent, 0 = until it is let go
I_ACCENT        equ     $32             ; W  what X00 accents a note, percent
I_GLIDE         equ     $34             ; L  how long Z00's slide takes, ms 16.16
CHOKE_MS        equ     6               ; how fast a note choked dies away
I_REGS          equ     $40             ; 40 × L for the voice registers $10–$AC
I_SIZE          equ     256

IF_SAMPLE       equ     0               ; bits in the flags' low byte
IF_VOLENV       equ     1
IF_PANENV       equ     2
IF_LFO1SYNC     equ     3
IF_LFO2SYNC     equ     4
IF_ECHOSYNC     equ     5

SONG_MAGIC      equ     $4E363853       ; "N68S"
STREAM_MAGIC    equ     $4E363852       ; "N68R": a register stream
SOUND_MAGIC     equ     $4E363850       ; "N68P": a sound the host decodes and plays into the stream

; A sound's header (HOST_SONG makes it: docs/manual/35-songs.md)
P_HANDLE        equ     $04             ; L  the host's
P_RATE          equ     $08             ; L  frames a second
P_FRAMES        equ     $0C             ; L  its length (0: not known)
P_RING          equ     $10             ; L  its ring's offset, the stream's buffer …
P_RINGFRAMES    equ     $14             ; L  … and its frames (16-bit stereo)

; A register stream's header (docs/manual/35-songs.md)
R_VOICES        equ     $06             ; W  the voices it writes to (as H_CHANNELS)
R_RATE          equ     $08             ; L  frames a second, 16.16
R_FRAMES        equ     $10             ; L
R_FIRST         equ     $14             ; L  the first frame's offset
R_LOOP          equ     $18             ; L  the offset of the frame it goes round to, 0 = none
R_LOOPFRAME     equ     $1C             ; L  that frame's number
R_TUNE          equ     $20             ; W  which of its file's tunes (a SID's), from 1; $22 W of how many
R_FLAGS         equ     $24             ; W  bit 0: it plays on the YM2149 (silenced when it stops)

; ============================================================================
; From TRAP #1
; ============================================================================

; Starts the song A0 from the beginning. D1 ≠ 0: start again when it ends.
; Out: D0 = 0 or ERR_NOT_SONG.
music_play:
        movem.l d1-d7/a0-a6,-(sp)
        cmp.l   #STREAM_MAGIC,(a0)
        beq     .stream
        cmp.l   #SOUND_MAGIC,(a0)
        beq     .sound
        cmp.l   #SONG_MAGIC,(a0)
        bne     .bad
        bsr     music_halt
        clr.b   (m_stream).w
        move.l  a0,a3
        move.l  a3,(m_song).w
        move.b  d1,(m_loop).w
        move.w  H_CHANNELS(a3),(m_channels).w
        move.w  H_SPEED(a3),(m_speed).w
        move.w  H_TEMPO(a3),(m_tempo).w
        move.w  H_ORDERCOUNT(a3),(m_ordercount).w
        move.w  H_INSTCOUNT(a3),(m_instcount).w
        move.l  H_ORDER(a3),d0
        add.l   a3,d0
        move.l  d0,(m_orderlist).w
        move.l  H_PATTAB(a3),d0
        add.l   a3,d0
        move.l  d0,(m_pattab).w
        move.l  H_INSTS(a3),d0
        add.l   a3,d0
        move.l  d0,(m_insts).w

        ; As StartTrack: the song's voices are released, the channels start over
        lea     MUS_CH,a5
        lea     AUD,a4
        moveq   #0,d7
.chan:  move.l  a5,a0
        moveq   #CH_SIZE/4-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.l  a4,CH_VOICE(a5)
        move.w  #64,CH_VOL(a5)
        move.w  #-1,CH_DELAYNOTE(a5)
        cmp.w   (m_channels).w,d7
        bhs.s   .nextch
        move.l  #CMD_KEYOFF,AUD_CMD(a4)
.nextch:
        lea     CH_SIZE(a5),a5
        lea     AUD_VOICE(a4),a4
        addq.w  #1,d7
        cmp.w   #AUD_VOICES,d7
        blo.s   .chan

        lea     MUS_HITS,a0                     ; nothing struck yet, no marker passed
        move.w  #MUS_HITS_N-1,d0
.nohit: clr.l   (a0)+
        dbf     d0,.nohit
        clr.l   (m_sync).w
        move.w  #64,(m_global).w
        clr.b   (m_led).w
        clr.b   (m_refresh).w
        clr.b   (m_fxnow).w
        lea     (m_fxnew).w,a0
        moveq   #32/2-1,d0
.nofx:  clr.l   (a0)+
        dbf     d0,.nofx
        lea     (m_slide).w,a0                  ; (and m_gate after it)
        moveq   #64/4-1,d0
.noslide:
        clr.l   (a0)+
        dbf     d0,.noslide
        clr.b   (m_jump).w
        clr.b   (m_repeatrow).w
        clr.w   (m_order).w                     ; from where the song says (the start, in most)
        clr.w   (m_row).w
        move.w  H_START(a3),d0
        cmp.w   (m_ordercount).w,d0
        bhs.s   .first
        move.w  d0,(m_order).w
        move.w  H_STARTROW(a3),(m_row).w
.first: clr.w   (m_tick).w
        clr.w   (m_rowdelay).w
        bsr     set_row
        move.w  (m_row).w,d0                    ; (a row the pattern has)
        cmp.w   (m_rows).w,d0
        blo.s   .rowok
        clr.w   (m_row).w
        bsr     set_row
.rowok: st      (m_playing).w

        ; The timer: tempo as in the song, the first tick at once, audio sync
        lea     music_irq(pc),a0
        move.l  a0,(VEC_LEVEL5).w
        or.l    #1<<IRQ_TIMER,SYS+SYS_IRQ_ENABLE
        moveq   #0,d0
        move.w  (m_tempo).w,d0
        move.l  d0,SYS+SYS_TIMER_TEMPO
        move.l  #TIMER_RUN|TIMER_SYNC|TIMER_NOW,SYS+SYS_TIMER_CTRL
        moveq   #0,d0
        bra.s   .out
.bad:   moveq   #ERR_NOT_SONG,d0
.out:   movem.l (sp)+,d1-d7/a0-a6
        rts

        ; A register stream: its voices silenced, its frames from the first, at its rate
.stream:
        bsr     music_halt
        move.l  a0,(m_song).w
        move.b  d1,(m_loop).w
        move.w  R_VOICES(a0),(m_channels).w
        st      (m_stream).w
        clr.l   (m_frame).w
        move.l  R_FIRST(a0),d0
        add.l   a0,d0
        move.l  d0,(m_sptr).w
        lea     AUD,a4
        moveq   #0,d7
.svoice:
        cmp.w   (m_channels).w,d7
        bhs.s   .silent
        move.l  #CMD_CUT,AUD_CMD(a4)
        lea     AUD_VOICE(a4),a4
        addq.w  #1,d7
        bra.s   .svoice
.silent:
        st      (m_playing).w
        lea     music_irq(pc),a1
        move.l  a1,(VEC_LEVEL5).w
        or.l    #1<<IRQ_TIMER,SYS+SYS_IRQ_ENABLE
        fmove.x fp0,-(sp)                       ; the timer's period: the audio's rate over the
        fmove.l AUD+AUD_GLOBAL+AUD_RATE,fp0     ; stream's, in samples, 16.16 (both rates are)
        fmul.l  #65536,fp0
        fmul.l  #65536,fp0
        fdiv.l  R_RATE(a0),fp0
        fmove.l fp0,SYS+SYS_TIMER_PERIOD
        fmove.x (sp)+,fp0
        move.l  #TIMER_RUN|TIMER_SYNC|TIMER_NOW,SYS+SYS_TIMER_CTRL
        moveq   #0,d0
        bra     .out

        ; A sound the host decodes: the stream on its ring, at its rate, the host filling it
.sound: bsr     music_halt
        move.l  a0,(m_song).w
        move.b  d1,(m_loop).w
        clr.w   (m_channels).w
        clr.b   (m_stream).w
        lea     AUD+AUD_GLOBAL,a1
        clr.l   AUD_STREAM_CTRL(a1)
        move.l  P_RING(a0),d0
        add.l   a0,d0
        move.l  d0,AUD_STREAM_ADDR(a1)
        move.l  P_RINGFRAMES(a0),AUD_STREAM_FRAMES(a1)
        move.l  P_RATE(a0),AUD_STREAM_RATE(a1)
        move.l  d1,d2                           ; (to start again at its end)
        and.l   #$FF,d2
        sne     d2
        and.l   #1,d2
        move.l  a0,d1
        moveq   #HOST_SOUNDPLAY,d0
        bsr     host_call
        tst.l   d0
        bmi     .bad
        move.l  #STREAM_ON|STREAM_STEREO16,AUD_STREAM_CTRL(a1)
        st      (m_sound).w
        st      (m_playing).w
        moveq   #0,d0
        bra     .out

; The song playing (a tracker's) at speed D1 (1–31) and tempo D2 (32–255) from the next tick, as
; Fxx sets them; 0 keeps one as it is. → D0 = 0
music_speed:
        tst.b   (m_playing).w
        beq.s   .done
        tst.b   (m_stream).w
        bne.s   .done
        tst.b   (m_sound).w
        bne.s   .done
        move.l  d1,d0
        subq.l  #1,d0
        cmp.l   #31,d0
        bhs.s   .tempo
        move.w  d1,(m_speed).w
.tempo: move.l  d2,d0
        sub.l   #32,d0
        cmp.l   #255-32+1,d0
        bhs.s   .done
        move.w  d2,(m_tempo).w
        move.l  d2,SYS+SYS_TIMER_TEMPO
.done:  moveq   #0,d0
        rts

; Stops the song and releases its voices (a sound: the stream stopped, the host told).
music_halt:
        clr.l   SYS+SYS_TIMER_CTRL
        tst.b   (m_playing).w
        beq     .done
        clr.b   (m_playing).w
        tst.b   (m_sound).w
        beq.s   .voices
        clr.b   (m_sound).w
        movem.l d0-d1/a0,-(sp)
        clr.l   AUD+AUD_GLOBAL+AUD_STREAM_CTRL
        move.l  (m_song).w,a0
        move.l  P_HANDLE(a0),d1
        moveq   #HOST_SOUNDSTOP,d0
        bsr     host_call
        movem.l (sp)+,d0-d1/a0
        rts
.voices:
        movem.l d0/d7/a4,-(sp)
        tst.b   (m_stream).w                    ; a stream on the YM: the YM silent, its levels 0,
        beq.s   .noym                           ; its tone and noise off, no effect
        move.l  (m_song).w,a4
        btst    #0,R_FLAGS+1(a4)
        beq.s   .noym
        lea     AUD+AUD_YM,a4
        clr.l   8*4(a4)
        clr.l   9*4(a4)
        clr.l   10*4(a4)
        move.l  #$3F,7*4(a4)
        clr.l   AUD_YM_FX-AUD_YM(a4)
        clr.l   AUD_YM_FX-AUD_YM+$10(a4)
        clr.l   AUD_YM_FX-AUD_YM+$20(a4)
.noym:  lea     AUD,a4
        moveq   #0,d7
.voice: cmp.w   (m_channels).w,d7
        bhs.s   .released
        move.l  #CMD_KEYOFF,AUD_CMD(a4)
        lea     AUD_VOICE(a4),a4
        addq.w  #1,d7
        bra.s   .voice
.released:
        movem.l (sp)+,d0/d7/a4
.done:  rts

; Out: D0 = −1 if no song is playing, otherwise position << 16 | row.
music_position:
        moveq   #-1,d0
        tst.b   (m_playing).w
        beq.s   .done
        tst.b   (m_sound).w
        bne.s   .sound
        tst.b   (m_stream).w
        bne.s   .stream
        move.w  (m_posorder).w,d0
        swap    d0
        move.w  (m_posrow).w,d0
.done:  rts
.stream:                                        ; a stream: the second, and the frame in it
        movem.l d1/a0,-(sp)
        move.l  (m_song).w,a0
        move.l  R_RATE(a0),d1
        swap    d1
        tst.w   d1
        bne.s   .rate
        moveq   #1,d1
.rate:  move.l  (m_frame).w,d0
        divu.w  d1,d0
        swap    d0
        movem.l (sp)+,d1/a0
        rts
.sound:                                         ; a sound: the second, and the frame in it, from the
        movem.l d1-d3/a0,-(sp)                  ; host (at its end: stopped, −1)
        move.l  (m_song).w,a0
        move.l  P_HANDLE(a0),d1
        moveq   #HOST_SOUNDPOS,d0
        bsr     host_call
        tst.l   d0
        bpl.s   .playing
        bsr     music_halt
        moveq   #-1,d0
        bra.s   .told
.playing:
        move.l  P_RATE(a0),d1
        bne.s   .hz
        moveq   #1,d1
.hz:    divul.l d1,d2:d0                        ; (rates over 65535 too)
        swap    d0
        move.w  d2,d0
.told:  movem.l (sp)+,d1-d3/a0
        rts

; ============================================================================
; The timer interrupt: one tick
; ============================================================================

music_irq:
        movem.l d0-d7/a0-a6,-(sp)
        ; fmove.x one by one: rmac encodes the register list of fmovem wrongly
        fmove.x fp0,-(sp)
        fmove.x fp1,-(sp)
        fmove.x fp2,-(sp)
        fmove.x fp3,-(sp)
        fmove.l fpcr,-(sp)
        fmove.l fpsr,-(sp)              ; the program's FPU flags, between an fcmp and its fbcc
        fmove.l #0,fpcr                 ; round to nearest, like C#
        tst.b   (m_playing).w
        beq.s   .ack
        bsr     music_tick
.ack:   move.l  #1<<IRQ_TIMER,SYS+SYS_IRQ_PENDING ; last: releases the audio sync
        fmove.l (sp)+,fpsr
        fmove.l (sp)+,fpcr
        fmove.x (sp)+,fp3
        fmove.x (sp)+,fp2
        fmove.x (sp)+,fp1
        fmove.x (sp)+,fp0
        movem.l (sp)+,d0-d7/a0-a6
        rte

; TrackTick. The subroutines may use D0–D6, A0–A2 and FP0–FP3, but
; preserve D7 (the channel), A3 (the song), A4 (the voice), A5 (the channel) and A6.
music_tick:
        tst.b   (m_stream).w
        bne     stream_tick
        move.l  (m_song).w,a3
        tst.w   (m_tick).w
        bne.s   .effects
        tst.b   (m_repeatrow).w
        bne.s   .effects
        bsr     read_row
        bra.s   .voices
.effects:
        lea     tick_effects(pc),a0
        bsr     each_channel
.voices:
        lea     gate_tick(pc),a0
        bsr     each_channel
        tst.b   (m_refresh).w
        beq.s   .update
        clr.b   (m_refresh).w
        lea     refresh_voice(pc),a0
        bsr     each_channel
.update:
        tst.b   (m_fxnow).w
        beq.s   .voice
        clr.b   (m_fxnow).w
        lea     effect_now(pc),a0
        bsr     each_channel
.voice:
        lea     update_voice(pc),a0
        bsr     each_channel

        move.w  (m_tick).w,d0
        addq.w  #1,d0
        cmp.w   (m_speed).w,d0
        bhs.s   .rowdone
        move.w  d0,(m_tick).w
        rts
.rowdone:
        clr.w   (m_tick).w
        tst.w   (m_rowdelay).w
        beq.s   .advance
        subq.w  #1,(m_rowdelay).w
        st      (m_repeatrow).w
        rts
.advance:
        clr.b   (m_repeatrow).w
        bra     advance_row

; A register stream's frame: its writes to the voices (voice.b, register / 4.b with bit 7 set when the
; value is an offset in the song, value.l), then the next frame's; at the end round to the loop's
; frame, or the song is over.
stream_tick:
        move.l  (m_song).w,a3
        move.l  (m_sptr).w,a0
        move.w  (a0)+,d0
        cmp.w   #$FFFF,d0
        bne.s   .frame
        tst.b   (m_loop).w
        beq     music_halt
        move.l  R_LOOP(a3),d1
        beq     music_halt
        lea     (a3,d1.l),a0
        move.l  R_LOOPFRAME(a3),(m_frame).w
        move.w  (a0)+,d0
        cmp.w   #$FFFF,d0
        beq     music_halt
.frame: lea     AUD,a1
        bra.s   .next
.write: moveq   #0,d1
        move.b  (a0)+,d1                        ; the voice
        lsl.w   #8,d1                           ; (AUD_VOICE apart)
        moveq   #0,d2
        move.b  (a0)+,d2                        ; the register
        move.l  (a0)+,d3
        bclr    #7,d2
        beq.s   .plain
        add.l   a3,d3                           ; an address in the song
.plain: lsl.w   #2,d2
        add.w   d2,d1
        move.l  d3,(a1,d1.w)
.next:  dbf     d0,.write
        move.l  a0,(m_sptr).w
        addq.l  #1,(m_frame).w
        rts

; Calls the routine A0 for each channel in the song.
each_channel:
        movem.l d7/a4-a6,-(sp)
        move.l  a0,a6
        moveq   #0,d7
        lea     MUS_CH,a5
.loop:  cmp.w   (m_channels).w,d7
        bhs.s   .done
        move.l  CH_VOICE(a5),a4
        jsr     (a6)
        lea     CH_SIZE(a5),a5
        addq.w  #1,d7
        bra.s   .loop
.done:  movem.l (sp)+,d7/a4-a6
        rts

; Sets m_rows and m_rowptr for m_order and m_row.
set_row:
        move.l  (m_orderlist).w,a0
        moveq   #0,d0
        move.w  (m_order).w,d0
        add.l   d0,d0
        moveq   #0,d1
        move.w  (a0,d0.l),d1            ; the pattern
        lsl.l   #2,d1
        move.l  (m_pattab).w,a0
        move.l  (a0,d1.l),d0
        move.l  (m_song).w,a0
        add.l   d0,a0
        move.w  (a0)+,(m_rows).w
        moveq   #0,d0
        move.w  (m_row).w,d0
        mulu.w  (m_channels).w,d0
        lsl.l   #3,d0
        add.l   d0,a0
        move.l  a0,(m_rowptr).w
        rts

; AdvanceRow
advance_row:
        tst.b   (m_jump).w
        beq.s   .next
        clr.b   (m_jump).w
        ; A jump backwards is how a song loops; without looping it ends there
        move.w  (m_jumporder).w,d0
        cmp.w   (m_order).w,d0
        blt.s   .back
        bne.s   .go
        tst.b   (m_patloop).w
        bne.s   .go
.back:  tst.b   (m_loop).w
        beq     music_halt
.go:    move.w  d0,(m_order).w
        move.w  (m_breakrow).w,(m_row).w
        bra.s   .check
.next:  move.w  (m_row).w,d0
        addq.w  #1,d0
        move.w  d0,(m_row).w
        cmp.w   (m_rows).w,d0
        blo.s   .check
        clr.w   (m_row).w
        addq.w  #1,(m_order).w
.check: move.w  (m_order).w,d0
        cmp.w   (m_ordercount).w,d0
        blo.s   .inrange
        tst.b   (m_loop).w
        beq     music_halt
        clr.w   (m_order).w
.inrange:
        bsr     set_row
        move.w  (m_row).w,d0
        cmp.w   (m_rows).w,d0
        blo.s   .done
        clr.w   (m_row).w
        bra     set_row
.done:  rts

; ============================================================================
; ReadRow
; ============================================================================

read_row:
        move.w  (m_order).w,(m_posorder).w
        move.w  (m_row).w,(m_posrow).w
        clr.b   (m_jumpset).w
        clr.b   (m_breakset).w
        clr.b   (m_patloopset).w
        move.l  (m_rowptr).w,a6
        moveq   #0,d7
        lea     MUS_CH,a5
.loop:  cmp.w   (m_channels).w,d7
        bhs.s   .after
        move.l  CH_VOICE(a5),a4
        clr.b   CH_GLIDE(a5)            ; (the row's G, H and I start theirs again)
        bsr     read_cell
        addq.l  #8,a6
        lea     CH_SIZE(a5),a5
        addq.w  #1,d7
        bra.s   .loop
.after: tst.b   (m_jumpset).w
        bne.s   .jump
        tst.b   (m_breakset).w
        beq.s   .done
.jump:  st      (m_jump).w
        tst.b   (m_jumpset).w
        bne.s   .haveorder
        move.w  (m_order).w,d0
        addq.w  #1,d0
        move.w  d0,(m_jumporder).w
.haveorder:
        tst.b   (m_breakset).w
        bne.s   .haverow
        clr.w   (m_breakrow).w
.haverow:
        move.b  (m_patloopset).w,(m_patloop).w
.done:  rts

; An effect the host gives a channel (m_fxnew), applied now as if read in a cell of its own with no note,
; instrument or volume: the editor's tracker, as a knob turned is recorded (Gxx, Hxx, Ixx). The row's own
; effect goes on, and a note delayed by EDx is still to come.
effect_now:
        move.w  d7,d0
        add.w   d0,d0
        lea     (m_fxnew).w,a0
        move.w  (a0,d0.w),d1
        beq.s   .none
        clr.w   (a0,d0.w)
        move.l  a6,-(sp)                ; (each_channel's routine)
        lea     (m_fxcell).w,a6
        clr.l   (a6)                    ; no note, no instrument
        clr.l   4(a6)
        st      2(a6)                   ; no volume
        move.b  d1,4(a6)                ; the parameter
        lsr.w   #8,d1
        move.b  d1,3(a6)                ; the effect
        move.b  CH_EFFECT(a5),-(sp)
        move.b  CH_PARAM(a5),-(sp)
        move.w  CH_DELAYNOTE(a5),-(sp)
        bsr     read_cell
        move.w  (sp)+,CH_DELAYNOTE(a5)
        move.b  (sp)+,CH_PARAM(a5)
        move.b  (sp)+,CH_EFFECT(a5)
        move.l  (sp)+,a6
.none:  rts

; One cell: A6 = the cell.
read_cell:
        move.b  3(a6),CH_EFFECT(a5)
        move.b  4(a6),CH_PARAM(a5)
        move.w  #-1,CH_DELAYNOTE(a5)

        moveq   #0,d1
        move.b  1(a6),d1                ; instrument
        beq.s   .noinst
        move.w  d1,d0
        bsr     inst_addr
        cmp.l   CH_INST(a5),a2
        beq.s   .sameinst
        clr.b   CH_OVR(a5)              ; G, H, I and 8 last until the instrument changes
.sameinst:
        move.l  a2,CH_INST(a5)
        move.w  d1,CH_INSTNUM(a5)
        move.w  I_DEFVOL(a2),CH_VOL(a5)
.noinst:
        moveq   #0,d0
        move.b  2(a6),d0                ; the volume column
        cmp.b   #$FF,d0
        beq.s   .novol
        move.w  d0,CH_VOL(a5)
.novol:
        moveq   #0,d0
        move.b  (a6),d0                 ; the note
        beq.s   .effect
        cmp.b   #$FF,d0
        bne.s   .note
        bsr     release
        bra.s   .effect
.note:  bsr     accent
        move.b  3(a6),d1
        cmp.b   #'3',d1
        beq.s   .porta
        cmp.b   #'5',d1
        bne.s   .notporta
.porta: tst.b   CH_ACTIVE(a5)
        beq.s   .strike
        fmove.w d0,fp0
        fmove.d fp0,CH_PTARGET(a5)
        bra.s   .effect
.notporta:
        cmp.b   #'E',d1
        bne.s   .strike
        move.b  4(a6),d1
        move.b  d1,d2
        lsr.b   #4,d1
        cmp.b   #$D,d1
        bne.s   .strike
        and.b   #15,d2
        beq.s   .strike
        move.w  d0,CH_DELAYNOTE(a5)     ; played on tick y
        lea     (m_slide).w,a0          ; (it is struck, not slid to)
        clr.b   (a0,d7.w)
        bra.s   .effect
.strike:
        bsr     slide_to
        beq.s   .effect
        bsr     trigger

.effect:
        moveq   #0,d0
        move.b  3(a6),d0
        beq.s   .second
        moveq   #0,d1
        move.b  4(a6),d1                ; the parameter
        move.l  a6,-(sp)
        bsr     row_effect
        move.l  (sp)+,a6
.second:
        moveq   #0,d0
        move.b  5(a6),d0                ; effect 2: what it does at its row (its ticks are the first's)
        beq.s   .done
        moveq   #0,d1
        move.b  6(a6),d1
        bra     row_effect
.done:  rts

; A cell's effect at its row: D0 the effect, D1 its parameter, A6 the cell (its note, for 9xx).
row_effect:
        move.w  d1,d2
        lsr.w   #4,d2                   ; x
        moveq   #15,d3
        and.w   d1,d3                   ; y

        cmp.b   #'S',d0                 ; a marker for the program (MusicSync): nothing is heard
        bne.s   .nots
        addq.w  #1,(m_sync).w
        move.w  d1,(m_sync+2).w
        rts
.nots:  cmp.b   #'X',d0                 ; the note is accented (accent, as it was struck)
        beq     .done
        cmp.b   #'Z',d0                 ; held into the next note, which is slid to
        bne.s   .notz
        lea     (m_slide).w,a0
        tst.w   d1
        bne.s   .slide
        moveq   #1,d1                   ; 00: the instrument's time
.slide: move.b  d1,(a0,d7.w)
        rts
.notz:  cmp.b   #'3',d0
        bne.s   .not3
        tst.w   d1
        beq     .done
        move.w  d1,CH_PSPEED(a5)
        rts
.not3:  cmp.b   #'4',d0
        bne.s   .not4
        tst.w   d2
        beq.s   .vib1
        move.w  d2,CH_VIBSPEED(a5)
.vib1:  tst.w   d3
        beq     .done
        move.w  d3,CH_VIBDEPTH(a5)
        rts
.not4:  cmp.b   #'7',d0
        bne.s   .not7
        tst.w   d2
        beq.s   .trem1
        move.w  d2,CH_TREMSPEED(a5)
.trem1: tst.w   d3
        beq     .done
        move.w  d3,CH_TREMDEPTH(a5)
        rts
.not7:  cmp.b   #'B',d0
        bne.s   .notb
        move.w  d1,(m_jumporder).w
        st      (m_jumpset).w
        rts
.notb:  cmp.b   #'C',d0
        bne.s   .notc
        cmp.w   #64,d1
        bls.s   .vol64
        moveq   #64,d1
.vol64: move.w  d1,CH_VOL(a5)
        rts
.notc:  cmp.b   #'D',d0
        bne.s   .notd
        mulu.w  #10,d2                  ; decimal, as in ProTracker
        add.w   d3,d2
        move.w  d2,(m_breakrow).w
        st      (m_breakset).w
        rts
.notd:  cmp.b   #'E',d0
        beq     .extended
        cmp.b   #'F',d0
        bne.s   .notf
        tst.w   d1
        beq     .done
        cmp.w   #$20,d1
        bhs.s   .tempo
        move.w  d1,(m_speed).w
        rts
.tempo: move.w  d1,(m_tempo).w
        move.l  d1,SYS+SYS_TIMER_TEMPO  ; applies from the next tick
        rts
.notf:  cmp.b   #'V',d0
        bne.s   .notv
        cmp.w   #64,d1
        bls.s   .glob64
        moveq   #64,d1
.glob64:
        move.w  d1,(m_global).w
        rts
.notv:  cmp.b   #'K',d0
        bne.s   .notk
        tst.w   d1
        bne     .done
        bra     release
.notk:  cmp.b   #'L',d0
        bne.s   .notl
        move.l  d1,CH_ENVTICK(a5)
        rts
.notl:  cmp.b   #'G',d0
        bne.s   .notg
        bsr     glide_setup
        bra     set_cutoff
.notg:  cmp.b   #'H',d0
        bne.s   .noth
        bsr     glide_setup
        bra     set_resonance
.noth:  cmp.b   #'I',d0
        bne.s   .noti
        bsr     glide_setup
        bra     set_pulsewidth
.noti:  cmp.b   #'9',d0
        bne.s   .not9
        ; Sample offset: the note starts xx · 256 frames in
        move.b  (a6),d0
        beq     .done
        cmp.b   #$FF,d0
        beq     .done
        lsl.l   #8,d1
        move.l  d1,AUD_SMP_POS(a4)
        rts
.not9:  cmp.b   #'8',d0
        bne     .done
        ; Pan: 00 left, 80 centre, FF right
        sub.w   #128,d1
        fmove.w d1,fp0
        fdiv.l  #127,fp0
        bsr     clamp_one
        fmove.d fp0,CH_PAN(a5)
        bset    #OVR_PAN,CH_OVR(a5)
        bra     write_pan

.extended:
        cmp.w   #$1,d2
        bne.s   .note1
        fmove.w d3,fp1                  ; fine slide up, once
        fdiv.l  #16,fp1
        fmove.d CH_NOTE(a5),fp0
        fadd.x  fp1,fp0
        bra.s   .setnote
.note1: cmp.w   #$2,d2
        bne.s   .note2
        fmove.w d3,fp1                  ; fine slide down
        fdiv.l  #16,fp1
        fmove.d CH_NOTE(a5),fp0
        fsub.x  fp1,fp0
.setnote:
        fmove.d fp0,CH_NOTE(a5)
        fmove.d fp0,CH_PTARGET(a5)
        rts
.note2: cmp.w   #$A,d2
        bne.s   .notea
        add.w   d3,CH_VOL(a5)           ; fine volume up
        cmp.w   #64,CH_VOL(a5)
        bls     .done
        move.w  #64,CH_VOL(a5)
        rts
.notea: cmp.w   #$B,d2
        bne.s   .noteb
        sub.w   d3,CH_VOL(a5)           ; fine volume down
        bpl     .done
        clr.w   CH_VOL(a5)
        rts
.noteb: cmp.w   #$C,d2
        bne.s   .notec
        tst.w   d3
        bne     .done
        clr.w   CH_VOL(a5)
        rts
.notec: cmp.w   #$3,d2
        bne.s   .note3
        tst.w   d3
        sne     CH_GLISS(a5)
        rts
.note3: cmp.w   #$0,d2
        bne.s   .note0
        tst.w   d3
        seq     (m_led).w
        rts
.note0: cmp.w   #$4,d2
        bne.s   .note4
        move.w  d3,CH_VIBWAVE(a5)
        rts
.note4: cmp.w   #$7,d2
        bne.s   .note7
        move.w  d3,CH_TREMWAVE(a5)
        rts
.note7: cmp.w   #$5,d2
        bne.s   .note5
        ; Finetune in eighths, −8 – 7, only with a note on the row
        move.b  (a6),d0
        beq     .done
        cmp.b   #$FF,d0
        beq     .done
        cmp.w   #8,d3
        blo.s   .fine
        sub.w   #16,d3
.fine:  fmove.w d3,fp1
        fdiv.l  #8,fp1
        fmove.d CH_NOTE(a5),fp0
        fadd.x  fp1,fp0
        bra     .setnote
.note5: cmp.w   #$6,d2
        bne.s   .note6
        ; Pattern loop: E60 marks the start, E6x plays from there x more times
        tst.w   d3
        bne.s   .loopcount
        move.w  (m_row).w,CH_LOOPROW(a5)
        rts
.loopcount:
        move.w  CH_LOOPCOUNT(a5),d0
        beq.s   .loopstart
        subq.w  #1,d0
        bra.s   .loopset
.loopstart:
        move.w  d3,d0
.loopset:
        move.w  d0,CH_LOOPCOUNT(a5)
        beq     .done
        move.w  (m_order).w,(m_jumporder).w
        move.w  CH_LOOPROW(a5),(m_breakrow).w
        st      (m_jumpset).w
        st      (m_breakset).w
        st      (m_patloopset).w
        rts
.note6: cmp.w   #$E,d2
        bne.s   .done
        tst.b   (m_repeatrow).w
        bne.s   .done
        move.w  d3,(m_rowdelay).w
.done:  rts

; Gxx: the filter's cut-off, 00 = 20 Hz, FF = 18 000 Hz (cutoff_table), a low-pass where the voice has no filter.
; D1 the parameter.
set_cutoff:
        tst.b   CH_VFILTER(a5)
        bne.s   .hasfilter
        move.b  #FILTER_LOW,CH_VFILTER(a5)
.hasfilter:
        lea     cutoff_table(pc),a0
        lsl.w   #2,d1
        move.l  (a0,d1.w),d0
        move.l  d0,CH_CUTOFF(a5)
        bset    #OVR_CUTOFF,CH_OVR(a5)
        move.l  d0,AUD_CUTOFF(a4)
        bra     write_filter

; Hxx: the resonance, xx/255 · 98 %. D1 the parameter.
set_resonance:
        fmove.w d1,fp0
        fdiv.l  #255,fp0
        fmul.l  #98,fp0
        bsr     to_fixed
        move.l  d0,CH_RES(a5)
        bset    #OVR_RES,CH_OVR(a5)
        move.l  d0,AUD_RESONANCE(a4)
        rts

; Ixx: the pulse width, xx/255, 1–99 %. D1 the parameter.
set_pulsewidth:
        fmove.w d1,fp0
        fdiv.l  #255,fp0
        fcmp.d  c_0_01(pc),fp0
        fbge.w  .pwlow
        fmove.d c_0_01(pc),fp0
.pwlow: fcmp.d  c_0_99(pc),fp0
        fble.w  .pwhigh
        fmove.d c_0_99(pc),fp0
.pwhigh:
        fmul.l  #100,fp0
        bsr     to_fixed
        move.l  d0,CH_PW(a5)
        bset    #OVR_PW,CH_OVR(a5)
        move.l  d0,AUD_PULSEWIDTH(a4)
        rts

; A G, H or I whose channel has the same effect on the next row of the pattern glides there over its row, instead
; of stepping at it: a knob recorded in the editor's tracker, a value a row, sweeps as it was turned. D0 the effect,
; D1 its parameter, A6 the cell (none for one given by the host, m_fxcell: that one stops the glide).
glide_setup:
        move.w  d0,d2
        sub.w   #'G',d2                 ; 0 G, 1 H, 2 I
        bclr    d2,CH_GLIDE(a5)
        cmpa.w  #m_fxcell,a6
        beq.s   .none
        move.w  (m_row).w,d3
        addq.w  #1,d3
        cmp.w   (m_rows).w,d3
        bhs.s   .none
        move.w  (m_channels).w,d3
        lsl.w   #3,d3
        lea     (a6,d3.w),a0            ; the cell below
        cmp.b   3(a0),d0
        beq.s   .first
        cmp.b   5(a0),d0
        bne.s   .none
        move.b  6(a0),CH_GTARGET(a5,d2.w)
        bra.s   .glide
.first: move.b  4(a0),CH_GTARGET(a5,d2.w)
.glide: move.b  d1,CH_GSTART(a5,d2.w)
        bset    d2,CH_GLIDE(a5)
.none:  rts

; On a row's ticks after its first, a G, H or I gliding (glide_setup): its parameter
; start + (next − start) · tick / speed.
glide_tick:
        move.b  CH_GLIDE(a5),d6
        beq.s   .none
        movem.l d5-d6/a6,-(sp)
        moveq   #2,d5
.each:  btst    d5,d6
        beq.s   .next
        moveq   #0,d0
        move.b  CH_GSTART(a5,d5.w),d0
        moveq   #0,d1
        move.b  CH_GTARGET(a5,d5.w),d1
        sub.w   d0,d1
        muls.w  (m_tick).w,d1
        divs.w  (m_speed).w,d1
        add.w   d0,d1
        and.w   #$FF,d1
        cmp.w   #1,d5
        blo.s   .cutoff
        beq.s   .res
        bsr     set_pulsewidth
        bra.s   .next
.cutoff:
        bsr     set_cutoff
        bra.s   .next
.res:   bsr     set_resonance
.next:  dbf     d5,.each
        movem.l (sp)+,d5-d6/a6
.none:  rts

; ============================================================================
; TickEffects
; ============================================================================

tick_effects:
        bsr     glide_tick
        move.b  CH_EFFECT(a5),d4
        beq     .done
        moveq   #0,d5
        move.b  CH_PARAM(a5),d5
        move.w  d5,d2
        lsr.w   #4,d2                   ; x
        moveq   #15,d3
        and.w   d5,d3                   ; y

        cmp.b   #'1',d4
        bne.s   .not1
        fmove.w d5,fp1
        fdiv.l  #16,fp1
        fmove.d CH_NOTE(a5),fp0
        fadd.x  fp1,fp0
        fmove.d fp0,CH_NOTE(a5)
        rts
.not1:  cmp.b   #'2',d4
        bne.s   .not2
        fmove.w d5,fp1
        fdiv.l  #16,fp1
        fmove.d CH_NOTE(a5),fp0
        fsub.x  fp1,fp0
        fmove.d fp0,CH_NOTE(a5)
        rts
.not2:  cmp.b   #'3',d4
        beq     porta
        cmp.b   #'4',d4
        bne.s   .not4
        move.w  CH_VIBSPEED(a5),d0
        ext.l   d0
        add.l   d0,CH_VIBPHASE(a5)
        rts
.not4:  cmp.b   #'5',d4
        bne.s   .not5
        bsr     porta
        bra     volume_slide
.not5:  cmp.b   #'6',d4
        bne.s   .not6
        move.w  CH_VIBSPEED(a5),d0
        ext.l   d0
        add.l   d0,CH_VIBPHASE(a5)
        bra     volume_slide
.not6:  cmp.b   #'A',d4
        beq     volume_slide
        cmp.b   #'7',d4
        bne.s   .not7
        move.w  CH_TREMSPEED(a5),d0
        ext.l   d0
        add.l   d0,CH_TREMPHASE(a5)
        rts
.not7:  cmp.b   #'W',d4
        bne.s   .notw
        move.w  (m_global).w,d0
        tst.w   d2
        beq.s   .wdown
        add.w   d2,d0
        bra.s   .wclamp
.wdown: sub.w   d3,d0
.wclamp:
        bsr     clamp_vol
        move.w  d0,(m_global).w
        rts
.notw:  cmp.b   #'P',d4
        bne.s   .notp
        ; Pan slide: x to the right, y to the left, in 1/127.5 per tick
        btst    #OVR_PAN,CH_OVR(a5)
        beq.s   .vpan
        fmove.d CH_PAN(a5),fp0
        bra.s   .pslide
.vpan:  fmove.d CH_VPAN(a5),fp0
.pslide:
        move.w  d2,d0
        sub.w   d3,d0
        fmove.w d0,fp1
        fdiv.d  c_127_5(pc),fp1
        fadd.x  fp1,fp0
        bsr     clamp_one
        fmove.d fp0,CH_PAN(a5)
        bset    #OVR_PAN,CH_OVR(a5)
        bra     write_pan
.notp:  cmp.b   #'K',d4
        bne.s   .notk
        cmp.w   (m_tick).w,d5
        bne     .done
        bra     release
.notk:  cmp.b   #'R',d4
        bne.s   .notr
        ; Strike again every y ticks and change the volume by x
        tst.w   d3
        beq     .done
        bsr     tick_mod_y
        bne     .done
        tst.b   CH_ACTIVE(a5)
        beq     .done
        move.w  CH_VOL(a5),d0
        add.w   d2,d2
        move.w  retrig_table(pc,d2.w),d1
        jsr     retrig_table(pc,d1.w)
        bsr     clamp_vol
        move.w  d0,CH_VOL(a5)
        bra     strike_again
.notr:  cmp.b   #'E',d4
        bne     .done
        cmp.w   #$C,d2
        bne.s   .note9
        cmp.w   (m_tick).w,d3           ; ECy: silent on tick y
        bne.s   .note9
        clr.w   CH_VOL(a5)
.note9: cmp.w   #$9,d2
        bne.s   .noted
        tst.w   d3                      ; E9y: strike again every y ticks
        beq.s   .noted
        bsr     tick_mod_y
        bne.s   .noted
        tst.b   CH_ACTIVE(a5)
        beq.s   .noted
        bsr     strike_again
.noted: cmp.w   #$D,d2
        bne.s   .done
        cmp.w   (m_tick).w,d3           ; EDy: the note comes on tick y
        bne.s   .done
        move.w  CH_DELAYNOTE(a5),d0
        bmi.s   .done
        move.w  #-1,CH_DELAYNOTE(a5)
        bra     trigger
.done:  rts

; R: the volume change for x (D0 = the volume, out D0)
retrig_table:
        dc.w    .same-retrig_table, .minus1-retrig_table, .minus2-retrig_table, .minus4-retrig_table
        dc.w    .minus8-retrig_table, .minus16-retrig_table, .twothirds-retrig_table, .half-retrig_table
        dc.w    .same-retrig_table, .plus1-retrig_table, .plus2-retrig_table, .plus4-retrig_table
        dc.w    .plus8-retrig_table, .plus16-retrig_table, .threehalves-retrig_table, .double-retrig_table
.minus1:
        subq.w  #1,d0
        rts
.minus2:
        subq.w  #2,d0
        rts
.minus4:
        subq.w  #4,d0
        rts
.minus8:
        subq.w  #8,d0
        rts
.minus16:
        sub.w   #16,d0
        rts
.twothirds:
        add.w   d0,d0
        ext.l   d0
        divs.w  #3,d0
        rts
.half:  asr.w   #1,d0
        rts
.plus1: addq.w  #1,d0
        rts
.plus2: addq.w  #2,d0
        rts
.plus4: addq.w  #4,d0
        rts
.plus8: addq.w  #8,d0
        rts
.plus16:
        add.w   #16,d0
        rts
.threehalves:
        mulu.w  #3,d0
        divu.w  #2,d0
        rts
.double:
        add.w   d0,d0
.same:  rts

; Z = 1 if tick % y == 0 (D3 = y)
tick_mod_y:
        moveq   #0,d0
        move.w  (m_tick).w,d0
        divu.w  d3,d0
        swap    d0
        tst.w   d0
        rts

; The note is struck again at its pitch rounded to a whole number (Math.Round: to even)
strike_again:
        fmove.d CH_NOTE(a5),fp0
        fmove.l fp0,d0
        bra     trigger

; Portamento by CH_PSPEED sixteenths of a semitone per tick
porta:
        fmove.w CH_PSPEED(a5),fp1
        fdiv.l  #16,fp1
        fmove.d CH_NOTE(a5),fp0
        fmove.d CH_PTARGET(a5),fp2
        fcmp.x  fp2,fp0
        fbge.w  .down
        fadd.x  fp1,fp0
        fcmp.x  fp2,fp0
        fble.w  .store
        fmove.x fp2,fp0
        bra.s   .store
.down:  fsub.x  fp1,fp0
        fcmp.x  fp2,fp0
        fbge.w  .store
        fmove.x fp2,fp0
.store: fmove.d fp0,CH_NOTE(a5)
        rts

; Volume slide: up by x, otherwise down by y (D2 = x, D3 = y)
volume_slide:
        move.w  CH_VOL(a5),d0
        tst.w   d2
        beq.s   .down
        add.w   d2,d0
        bra.s   .clamp
.down:  sub.w   d3,d0
.clamp: bsr     clamp_vol
        move.w  d0,CH_VOL(a5)
        rts

; D0.W is clamped to 0–64
clamp_vol:
        tst.w   d0
        bpl.s   .positive
        moveq   #0,d0
.positive:
        cmp.w   #64,d0
        ble.s   .done
        moveq   #64,d0
.done:  rts

; ============================================================================
; Notes
; ============================================================================

; ReleaseTrackVoice: with a point envelope the envelope carries on and the note
; fades out; otherwise the voice is released at once.
release:
        tst.b   CH_ACTIVE(a5)
        beq.s   .voice
        move.l  CH_INST(a5),d0
        beq.s   .voice
        move.l  d0,a0
        btst    #IF_VOLENV,I_FLAGS+1(a0)
        beq.s   .voice
        st      CH_KEYOFF(a5)
        rts
.voice: move.l  #CMD_KEYOFF,AUD_CMD(a4)
        rts

; A note's accent, for the voice to have when it is struck: the cell's (A6) Xxx, 00 as much as its instrument says; none
; without it. D0 is preserved.
accent: moveq   #0,d1
        cmp.b   #'X',3(a6)
        beq.s   .first
        cmp.b   #'X',5(a6)
        bne.s   .write
        move.b  6(a6),d1
        bra.s   .much
.first: move.b  4(a6),d1
.much:  tst.w   d1
        bne.s   .own
        moveq   #50,d1
        tst.l   CH_INST(a5)
        beq.s   .percent
        move.l  CH_INST(a5),a0
        move.w  I_ACCENT(a0),d1
.percent:
        swap    d1                      ; 16.16
        bra.s   .write
.own:   mulu.w  #100,d1
        swap    d1
        divu.l  #255,d1
.write: move.l  d1,AUD_ACCENT(a4)
        rts

; A note (D0) after one held into it (Zxx): the voice glides there by itself (AUD_GLIDE), nothing is struck. Out: Z = 1 if
; so, Z = 0 if it is to be struck (nothing was held, or it has been let go). D0 is preserved.
slide_to:
        lea     (m_slide).w,a0
        moveq   #0,d1
        move.b  (a0,d7.w),d1
        beq.s   .strike
        clr.b   (a0,d7.w)
        tst.b   CH_ACTIVE(a5)
        beq.s   .strike
        tst.b   CH_KEYOFF(a5)
        bne.s   .strike
        move.l  AUD_CMD(a4),d2          ; its envelope: 1 attack, 2 decay, 3 sustain
        lsr.w   #8,d2
        and.w   #7,d2
        beq.s   .strike
        cmp.w   #4,d2
        beq.s   .strike
        swap    d1                      ; ms, 16.16
        cmp.l   #1<<16,d1
        bne.s   .time
        move.l  CH_INST(a5),a0
        move.l  I_GLIDE(a0),d1
.time:  move.l  d1,AUD_GLIDE(a4)
        fmove.w d0,fp0
        fmove.d fp0,CH_NOTE(a5)
        fmove.d fp0,CH_PTARGET(a5)
        bsr     struck
        bsr     gate_start
        moveq   #0,d1
        rts
.strike:
        moveq   #1,d1
        rts

; The note is let go by itself after I_GATE percent of its row (at least a tick). D0 is preserved.
gate_start:
        move.l  CH_INST(a5),a0
        moveq   #0,d1
        move.w  I_GATE(a0),d1
        beq.s   .set
        mulu.w  (m_speed).w,d1
        add.l   #150,d1                 ; (rounded, and one for the tick it is struck on)
        divu.w  #100,d1
        cmp.w   #2,d1
        bhs.s   .set
        moveq   #2,d1
.set:   lea     (m_gate).w,a0
        move.b  d1,(a0,d7.w)
        rts

; Each tick, for a channel: is its note to be let go now? Not one held into the next (Zxx).
gate_tick:
        lea     (m_gate).w,a0
        tst.b   (a0,d7.w)
        beq.s   .done
        subq.b  #1,(a0,d7.w)
        bne.s   .done
        lea     (m_slide).w,a0
        tst.b   (a0,d7.w)
        beq     release
.done:  rts

; TriggerTrackNote: D0.W = the note.
trigger:
        tst.l   CH_INST(a5)
        bne.s   .hasinst
        move.w  (m_instcount).w,d1
        addq.w  #1,d1
        exg     d0,d1
        bsr     inst_addr               ; the default instrument
        exg     d0,d1
        move.l  a2,CH_INST(a5)
.hasinst:
        bsr     struck
        st      CH_ACTIVE(a5)
        fmove.w d0,fp0
        fmove.d fp0,CH_NOTE(a5)
        fmove.d fp0,CH_PTARGET(a5)
        clr.w   CH_TINDEX(a5)
        clr.l   CH_TOFFSET(a5)
        clr.l   CH_NOTETICKS(a5)
        btst    #2,CH_VIBWAVE+1(a5)     ; +4: the wave carries on at a new note
        bne.s   .keepvib
        clr.l   CH_VIBPHASE(a5)
.keepvib:
        btst    #2,CH_TREMWAVE+1(a5)
        bne.s   .keeptrem
        clr.l   CH_TREMPHASE(a5)
.keeptrem:
        clr.l   CH_ENVTICK(a5)
        clr.l   CH_PANENVTICK(a5)
        clr.b   CH_KEYOFF(a5)
        fmove.l #1,fp0
        fmove.d fp0,CH_FADE(a5)
        bsr     choke
        clr.l   AUD_GLIDE(a4)           ; (its pitch at once)
        bsr     gate_start
        bsr     set_voice
        move.l  #CMD_KEYON,AUD_CMD(a4)
        rts

; A note struck (D0), for the programs that go with the music (MusicSync): one more of its instrument, and of its pad if
; it is a drum kit's sound.
struck: movem.l d0-d1/a0-a1,-(sp)
        lsl.w   #8,d0                   ; the note and its volume
        move.b  CH_VOL+1(a5),d0
        lea     MUS_HITS,a0
        moveq   #0,d1
        move.b  CH_INSTNUM+1(a5),d1
        lea     (a0,d1.w*4),a1
        addq.w  #1,(a1)+
        move.w  d0,(a1)
        move.l  CH_INST(a5),a1
        move.w  I_PAD(a1),d1
        beq.s   .done
        subq.w  #1,d1
        and.w   #15,d1
        lea     256*4(a0),a0            ; (the pads after the instruments)
        lea     (a0,d1.w*4),a1
        addq.w  #1,(a1)+
        move.w  d0,(a1)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; D1 = what: 0 the song's markers (Sxx), 1–255 an instrument, $101–$110 a drum kit's pad 1–16 → D0 = how many so far
; (upper word), and the last marker's value, or the last note and its volume (a byte each); 0 = none yet
music_sync:
        movem.l d1/a0,-(sp)
        lea     (m_sync).w,a0
        and.l   #$FFFF,d1
        beq.s   .get
        moveq   #0,d0
        cmp.w   #$110,d1
        bhi.s   .done
        lea     MUS_HITS,a0
        cmp.w   #$100,d1
        blo.s   .hit
        subq.w  #1,d1                   ; (the pads after the instruments)
        cmp.w   #$100,d1
        blo.s   .done
.hit:   lsl.w   #2,d1
        add.w   d1,a0
.get:   move.l  (a0),d0
.done:  movem.l (sp)+,d1/a0
        rts

; Choke: a note of an instrument in a choke group cuts the notes of the group's
; instruments in the other channels (a closed hi-hat cuts an open one): their
; voices let go, dying away in CHOKE_MS (their next note has its own release).
choke:
        movem.l d0-d2/a0-a1/a4-a5,-(sp)
        move.l  CH_INST(a5),a0
        move.w  I_CHOKE(a0),d1
        beq.s   .done
        move.l  a5,a1                   ; (this channel)
        lea     MUS_CH,a5
        moveq   #0,d2
.chan:  cmp.w   (m_channels).w,d2
        bhs.s   .done
        cmp.l   a1,a5
        beq.s   .next
        tst.b   CH_ACTIVE(a5)
        beq.s   .next
        move.l  CH_INST(a5),d0
        beq.s   .next
        move.l  d0,a0
        cmp.w   I_CHOKE(a0),d1
        bne.s   .next
        move.l  CH_VOICE(a5),a4
        move.l  #CHOKE_MS<<16,AUD_RELEASE(a4)
        move.l  #CMD_KEYOFF,AUD_CMD(a4)
.next:  lea     CH_SIZE(a5),a5
        addq.w  #1,d2
        bra.s   .chan
.done:  movem.l (sp)+,d0-d2/a0-a1/a4-a5
        rts

; SetVoiceFromInstrument: the instrument's register image to the voice, with
; the channel's G, H, I and 8.
set_voice:
        move.l  CH_INST(a5),a2
        lea     I_REGS(a2),a0
        lea     AUD_WAVE(a4),a1
        moveq   #(AUD_LFO2_DELAY+4-AUD_WAVE)/4-1,d1
        moveq   #AUD_WAVE,d2
.copy:  move.l  (a0)+,d0
        cmp.w   #AUD_SMP_ADDR,d2
        bne.s   .notaddr
        btst    #IF_SAMPLE,I_FLAGS+1(a2)
        beq.s   .write
        add.l   a3,d0                   ; offset in the song
        bra.s   .write
.notaddr:
        cmp.w   #AUD_SMP_POS,d2
        beq.s   .skip
        cmp.w   #AUD_PULSEWIDTH,d2
        bne.s   .notpw
        btst    #OVR_PW,CH_OVR(a5)
        beq.s   .write
        move.l  CH_PW(a5),d0
        bra.s   .write
.notpw: cmp.w   #AUD_CUTOFF,d2
        bne.s   .notcut
        btst    #OVR_CUTOFF,CH_OVR(a5)
        beq.s   .write
        move.l  CH_CUTOFF(a5),d0
        bra.s   .write
.notcut:
        cmp.w   #AUD_RESONANCE,d2
        bne.s   .notres
        btst    #OVR_RES,CH_OVR(a5)
        beq.s   .write
        move.l  CH_RES(a5),d0
        bra.s   .write
.notres:
        cmp.w   #AUD_FILTER,d2
        bne.s   .write
        tst.l   d0                      ; no filter but Gxx: low-pass
        bne.s   .filter
        btst    #OVR_CUTOFF,CH_OVR(a5)
        beq.s   .filter
        moveq   #FILTER_LOW,d0
.filter:
        move.b  d0,CH_VFILTER(a5)
        tst.b   (m_led).w
        beq.s   .write
        or.w    #FILTER_LED,d0
.write: move.l  d0,(a1)
.skip:  addq.l  #4,a1
        addq.w  #4,d2
        dbf     d1,.copy

        btst    #OVR_PAN,CH_OVR(a5)
        beq.s   .instpan
        fmove.d CH_PAN(a5),fp0
        bra.s   .pan
.instpan:
        bsr     inst_pan
.pan:   bsr     write_pan
        bra     sync_rates

; The instruments written anew (m_refresh): a channel's note goes on with its instrument's registers as they
; are now, as SetVoiceFromInstrument gives them at a note, so that a knob turned is heard on a note held; the
; wave, pulse width and osc 2's pitch as the instrument's table last set them, where its steps set them
refresh_voice:
        tst.b   CH_ACTIVE(a5)
        beq.s   .done
        move.l  CH_INST(a5),a2
        moveq   #0,d3                   ; what the table sets: bit 0 the wave, 1 the pulse width, 2 osc 2's pitch
        move.w  I_TABLECOUNT(a2),d1
        beq.s   .set
        move.l  I_TABLE(a2),a0
        add.l   a3,a0
        subq.w  #1,d1
.steps: or.b    (a0),d3
        lea     16(a0),a0
        dbf     d1,.steps
.set:   move.l  AUD_WAVE(a4),-(sp)
        move.l  AUD_PULSEWIDTH(a4),-(sp)
        move.l  AUD_OSC2_PITCH(a4),-(sp)
        move.w  d3,-(sp)
        bsr     set_voice
        move.w  (sp)+,d3
        move.l  (sp)+,d0
        btst    #2,d3
        beq.s   .pw
        move.l  d0,AUD_OSC2_PITCH(a4)
.pw:    move.l  (sp)+,d0
        btst    #1,d3
        beq.s   .wave
        move.l  d0,AUD_PULSEWIDTH(a4)
.wave:  move.l  (sp)+,d0
        btst    #0,d3
        beq.s   .done
        move.l  d0,AUD_WAVE(a4)
.done:  rts

; FP0 = the instrument's pan, −1 – 1 (A2 = the instrument)
inst_pan:
        fmove.l I_PAN(a2),fp0
        fdiv.l  #65536,fp0
        fdiv.l  #100,fp0
        rts

; FP0 = pan −1 – 1 to the voice
write_pan:
        fmove.d fp0,CH_VPAN(a5)
        fmul.l  #100,fp0
        bsr     to_fixed
        move.l  d0,AUD_PAN(a4)
        rts

; The voice's filter mode and the LED filter
write_filter:
        moveq   #0,d0
        move.b  CH_VFILTER(a5),d0
        tst.b   (m_led).w
        beq.s   .write
        or.w    #FILTER_LED,d0
.write: move.l  d0,AUD_FILTER(a4)
        rts

; LFOs and echo in time with the song, from the current tempo and speed
sync_rates:
        move.l  CH_INST(a5),a2
        move.b  I_FLAGS+1(a2),d1
        btst    #IF_LFO1SYNC,d1
        beq.s   .lfo2
        move.w  I_LFO1ROWS(a2),d0
        bsr     lfo_rate
        move.l  d0,AUD_LFO1_RATE(a4)
.lfo2:  btst    #IF_LFO2SYNC,d1
        beq.s   .echo
        move.w  I_LFO2ROWS(a2),d0
        bsr     lfo_rate
        move.l  d0,AUD_LFO2_RATE(a4)
.echo:  btst    #IF_ECHOSYNC,d1
        beq.s   .done
        ; rows · speed / (tempo · 0.4) seconds
        fmove.w I_ECHOROWS(a2),fp0
        fmove.w (m_speed).w,fp1
        fmul.x  fp1,fp0
        bsr     tick_rate
        fdiv.x  fp3,fp0
        fmul.l  #1000,fp0
        bsr     to_fixed
        move.l  d0,AUD_ECHO_TIME(a4)
.done:  rts

; D0.W = rows per period. Out: D0 = the rate tempo · 0.4 / speed / rows, Hz 16.16
lfo_rate:
        move.l  d1,-(sp)
        move.w  d0,d1
        bsr     tick_rate
        fmove.x fp3,fp0
        fdiv.w  (m_speed).w,fp0
        fdiv.w  d1,fp0
        move.l  (sp)+,d1
        bra     to_fixed

; FP3 = tempo · 0.4 (ticks per second)
tick_rate:
        fmove.w (m_tempo).w,fp3
        fmul.d  c_0_4(pc),fp3
        rts

; The instrument record for number D0.W (1 and up). Unknown numbers give
; the default instrument after the song's own. Out: A2.
inst_addr:
        cmp.w   (m_instcount).w,d0
        bls.s   .known
        move.w  (m_instcount).w,d0
        addq.w  #1,d0
.known: subq.w  #1,d0
        and.l   #$FFFF,d0
        lsl.l   #8,d0
        move.l  (m_insts).w,a2
        add.l   d0,a2
        rts

; ============================================================================
; UpdateTrackVoice
; ============================================================================

update_voice:
        tst.b   CH_ACTIVE(a5)
        beq     .done
        move.l  CH_INST(a5),a2
        bsr     write_filter            ; the LED filter follows E0x
        bsr     sync_rates

        ; The table: one step per tick
        move.w  I_TABLECOUNT(a2),d1
        beq.s   .pitch
        move.w  CH_TINDEX(a5),d0
        cmp.w   d1,d0
        blo.s   .stepok
        move.w  I_TABLELOOP(a2),d0
        bmi.s   .laststep
        cmp.w   d1,d0
        blo.s   .stepok
.laststep:
        move.w  d1,d0
        subq.w  #1,d0
.stepok:
        move.l  I_TABLE(a2),a0
        add.l   a3,a0
        moveq   #0,d2
        move.w  d0,d2
        lsl.l   #4,d2
        add.l   d2,a0
        move.b  (a0),d2
        btst    #0,d2
        beq.s   .nowave
        moveq   #0,d3
        move.b  1(a0),d3
        move.l  d3,AUD_WAVE(a4)
.nowave:
        btst    #1,d2
        beq.s   .nopw
        move.l  8(a0),AUD_PULSEWIDTH(a4)
.nopw:  btst    #2,d2
        beq.s   .noosc2
        move.l  12(a0),AUD_OSC2_PITCH(a4)
.noosc2:
        move.l  4(a0),CH_TOFFSET(a5)
        addq.w  #1,d0
        cmp.w   d1,d0
        blo.s   .nextstep
        move.w  I_TABLELOOP(a2),d0
        bpl.s   .nextstep
        move.w  d1,d0
        subq.w  #1,d0
.nextstep:
        move.w  d0,CH_TINDEX(a5)

.pitch: move.b  CH_EFFECT(a5),d4
        moveq   #0,d5
        move.b  CH_PARAM(a5),d5
        fmove.d CH_NOTE(a5),fp0
        tst.b   CH_GLISS(a5)            ; glissando: the slide in whole semitones
        beq.s   .nogliss
        cmp.b   #'3',d4
        beq.s   .round
        cmp.b   #'5',d4
        bne.s   .nogliss
.round: fint.x  fp0
.nogliss:
        fmove.l CH_TOFFSET(a5),fp1
        fdiv.l  #65536,fp1
        fadd.x  fp1,fp0

        cmp.b   #'0',d4                 ; arpeggio
        bne.s   .noarp
        tst.w   d5
        beq.s   .noarp
        moveq   #0,d0
        move.w  (m_tick).w,d0
        divu.w  #3,d0
        swap    d0
        cmp.w   #1,d0
        bne.s   .arp2
        move.w  d5,d1
        lsr.w   #4,d1
        fadd.w  d1,fp0
        bra.s   .noarp
.arp2:  cmp.w   #2,d0
        bne.s   .noarp
        moveq   #15,d1
        and.w   d5,d1
        fadd.w  d1,fp0
.noarp:
        cmp.b   #'J',d4                 ; Jx0: two notes, Jxy: four, counted from the start of the note
        bne.s   .noj
        tst.w   d5
        beq.s   .noj
        move.l  CH_NOTETICKS(a5),d0
        moveq   #15,d1
        and.w   d5,d1
        bne.s   .jfour
        btst    #0,d0
        beq.s   .noj
        move.w  d5,d1
        lsr.w   #4,d1
        fadd.w  d1,fp0
        bra.s   .noj
.jfour: and.w   #3,d0
        cmp.w   #1,d0
        bne.s   .jtwo
        move.w  d5,d1
        lsr.w   #4,d1
        fadd.w  d1,fp0
        bra.s   .noj
.jtwo:  cmp.w   #2,d0
        bne.s   .jthree
        fadd.w  d1,fp0
        bra.s   .noj
.jthree:
        cmp.w   #3,d0
        bne.s   .noj
        fadd.l  #12,fp0
.noj:   addq.l  #1,CH_NOTETICKS(a5)

        cmp.b   #'4',d4                 ; vibrato
        beq.s   .vibrato
        cmp.b   #'6',d4
        bne.s   .novib
.vibrato:
        move.w  CH_VIBWAVE(a5),d0
        move.l  CH_VIBPHASE(a5),d1
        bsr     wave
        fmul.w  CH_VIBDEPTH(a5),fp1
        fdiv.l  #8,fp1
        fadd.x  fp1,fp0
.novib: bsr     to_fixed
        move.l  d0,AUD_PITCH(a4)

        ; The volume
        fmove.w CH_VOL(a5),fp0
        cmp.b   #'7',d4                 ; tremolo
        bne.s   .notrem
        move.w  CH_TREMWAVE(a5),d0
        move.l  CH_TREMPHASE(a5),d1
        bsr     wave
        fmul.w  CH_TREMDEPTH(a5),fp1
        fmul.l  #4,fp1
        fadd.x  fp1,fp0
        fcmp.l  #0,fp0
        fbge.w  .tremlow
        fmove.l #0,fp0
.tremlow:
        fcmp.l  #64,fp0
        fble.w  .notrem
        fmove.l #64,fp0
.notrem:
        cmp.b   #'T',d4                 ; tremor: on for x + 1 ticks, off for y + 1
        bne.s   .notremor
        move.w  d5,d0
        lsr.w   #4,d0
        addq.w  #1,d0
        ext.l   d0                      ; on
        moveq   #15,d1
        and.w   d5,d1
        addq.w  #1,d1
        add.w   d0,d1
        ext.l   d1                      ; on + off
        move.l  CH_TREMORPOS(a5),d2
        addq.l  #1,CH_TREMORPOS(a5)
        divul.l d1,d3:d2
        cmp.l   d0,d3
        blo.s   .volume
        fmove.l #0,fp0
        bra.s   .volume
.notremor:
        clr.l   CH_TREMORPOS(a5)
.volume:
        fmove.w (m_global).w,fp1
        fdiv.l  #64,fp1
        fmul.x  fp1,fp0
        btst    #IF_VOLENV,I_FLAGS+1(a2)
        beq.s   .noenv
        bsr     volume_envelope
        fmul.x  fp1,fp0
.noenv: btst    #IF_PANENV,I_FLAGS+1(a2)
        beq.s   .nopanenv
        bsr     pan_envelope
.nopanenv:
        fmul.d  I_VOLUME(a2),fp0        ; the instrument's volume · vol / 64
        fdiv.l  #64,fp0
        fmul.l  #100,fp0
        bsr     to_fixed
        move.l  a5,d1                           ; a channel muted: not heard
        sub.l   #MUS_CH,d1
        lsr.l   #7,d1
        move.l  (m_mute).w,d2
        btst    d1,d2
        beq.s   .heard
        moveq   #0,d0
.heard: move.l  d0,AUD_VOLUME(a4)
.done:  rts

; The vibrato's and tremolo's wave at phase D1.L (64 per turn), D0.W = kind:
; 0 sine, 1 saw down, 2 square. Out: FP1, −1 – 1.
wave:
        and.w   #3,d0
        cmp.w   #1,d0
        bne.s   .notramp
        moveq   #63,d0
        and.l   d1,d0
        fmove.l d0,fp1
        fdiv.l  #32,fp1
        fneg.x  fp1,fp1
        fadd.l  #1,fp1
        rts
.notramp:
        cmp.w   #2,d0
        bne.s   .sine
        moveq   #63,d0
        and.l   d1,d0
        cmp.w   #32,d0
        bhs.s   .low
        fmove.l #1,fp1
        rts
.low:   fmove.l #-1,fp1
        rts
.sine:  fmove.l d1,fp1                  ; sin(phase · 2π / 64)
        fmul.l  #2,fp1
        fmul.d  c_pi(pc),fp1            ; Math.PI
        fdiv.l  #64,fp1
        fsin.x  fp1,fp1
        rts

; ============================================================================
; Point envelopes
; ============================================================================

; The volume envelope and the fade-out. Out: FP1 = level · fade (0–1).
; Preserves FP0.
volume_envelope:
        move.l  I_VOLENV(a2),a0
        add.l   a3,a0
        move.l  CH_ENVTICK(a5),d0
        move.b  CH_KEYOFF(a5),d6
        bsr     envelope_step
        move.l  d0,CH_ENVTICK(a5)
        fdiv.l  #64,fp1
        tst.b   CH_KEYOFF(a5)
        beq     .scale

        ; Released: fade out. Without a fade-out, an envelope that ends silent
        ; goes on to its end, and one that would otherwise sound forever fades out in 50 ms.
        fmove.x fp1,-(sp)
        bsr     tick_rate
        fmove.l #1,fp2
        fdiv.x  fp3,fp2                 ; seconds per tick
        move.l  I_FADE(a2),d0
        beq.s   .nofadeout
        fmove.l d0,fp3
        fdiv.l  #65536,fp3
        fdiv.l  #1000,fp3
        bra.s   .fade
.nofadeout:
        bsr     ends_silent
        bne.s   .check
        fmove.d c_0_05(pc),fp3
.fade:  fdiv.x  fp3,fp2
        fmove.d CH_FADE(a5),fp3
        fsub.x  fp2,fp3
        fcmp.l  #0,fp3
        fbge.w  .fadeok
        fmove.l #0,fp3
.fadeok:
        fmove.d fp3,CH_FADE(a5)
.check: ; Done: faded out, or past the end of an envelope that ends silent
        fmove.d CH_FADE(a5),fp3
        fcmp.l  #0,fp3
        fble.w  .off
        bsr     ends_silent
        beq.s   .restore
        move.w  (a0),d1
        subq.w  #1,d1
        lsl.w   #2,d1
        moveq   #0,d2
        move.w  8(a0,d1.w),d2           ; the last point's tick
        cmp.l   CH_ENVTICK(a5),d2
        bhs.s   .restore
.off:   move.l  #CMD_KEYOFF,AUD_CMD(a4)
.restore:
        fmove.x (sp)+,fp1
.scale: fmul.d  CH_FADE(a5),fp1
        rts

; Z = 0 (ne) if the envelope A0 ends silent without a loop
ends_silent:
        tst.w   6(a0)
        bpl.s   .no
        move.w  (a0),d1
        subq.w  #1,d1
        lsl.w   #2,d1
        tst.w   10(a0,d1.w)
        bne.s   .no
        moveq   #1,d1
        rts
.no:    moveq   #0,d1
        rts

; The pan envelope moves the sound as far as there is room to that side of
; the instrument's (or 8xx's) pan. Preserves FP0.
pan_envelope:
        move.l  I_PANENV(a2),a0
        add.l   a3,a0
        move.l  CH_PANENVTICK(a5),d0
        move.b  CH_KEYOFF(a5),d6
        bsr     envelope_step
        move.l  d0,CH_PANENVTICK(a5)
        fsub.l  #32,fp1
        fdiv.l  #32,fp1                 ; −1 – 1
        fmove.x fp0,-(sp)
        btst    #OVR_PAN,CH_OVR(a5)
        beq.s   .instpan
        fmove.d CH_PAN(a5),fp0
        bra.s   .base
.instpan:
        bsr     inst_pan
.base:  fmove.x fp0,fp2
        fabs.x  fp2,fp2
        fneg.x  fp2,fp2
        fadd.l  #1,fp2
        fmul.x  fp1,fp2
        fadd.x  fp2,fp0
        bsr     clamp_one
        bsr     write_pan
        fmove.x (sp)+,fp0
        rts

; The envelope A0 at tick D0.L, D6.B ≠ 0 if the note is released.
; Out: FP1 = the level (0–64, interpolated), D0.L = the next tick. Uses FP2–FP3.
envelope_step:
        movem.l d1-d5/a1,-(sp)
        bsr     envelope_level
        ; The sustain point holds the note until it is released; the loop goes round anyway
        lea     8(a0),a1
        move.w  2(a0),d2
        bmi.s   .step
        tst.b   d6
        bne.s   .step
        lsl.w   #2,d2
        moveq   #0,d3
        move.w  (a1,d2.w),d3
        cmp.l   d3,d0
        beq.s   .out
.step:  addq.l  #1,d0
        move.w  6(a0),d2
        bmi.s   .limit
        lsl.w   #2,d2
        moveq   #0,d3
        move.w  (a1,d2.w),d3
        cmp.l   d3,d0
        bls.s   .limit
        move.w  4(a0),d2
        lsl.w   #2,d2
        moveq   #0,d0
        move.w  (a1,d2.w),d0
.limit: move.w  (a0),d2
        subq.w  #1,d2
        lsl.w   #2,d2
        moveq   #0,d3
        move.w  (a1,d2.w),d3
        addq.l  #1,d3
        cmp.l   d3,d0
        bls.s   .out
        move.l  d3,d0
.out:   movem.l (sp)+,d1-d5/a1
        rts

; The level of the envelope A0 at tick D0.L. Out: FP1 (0–64). Preserves D0.
envelope_level:
        movem.l d1-d5/a1,-(sp)
        lea     8(a0),a1
        move.w  (a0),d1                 ; number of points
        move.w  d1,d2
        subq.w  #1,d2
        lsl.w   #2,d2
        fmove.w 2(a1,d2.w),fp1          ; after the last point: the last level
        moveq   #0,d2                   ; k
.find:  move.w  d1,d3
        subq.w  #1,d3
        cmp.w   d3,d2
        bhs.s   .done
        move.w  d2,d3
        lsl.w   #2,d3
        moveq   #0,d4
        move.w  4(a1,d3.w),d4           ; point k + 1
        cmp.l   d4,d0
        blo.s   .between
        addq.w  #1,d2
        bra.s   .find
.between:
        moveq   #0,d5
        move.w  (a1,d3.w),d5            ; point k
        sub.l   d5,d4                   ; distance, at least 1
        bgt.s   .span
        moveq   #1,d4
.span:  fmove.l d0,fp2
        fsub.l  d5,fp2
        fdiv.l  d4,fp2
        fcmp.l  #0,fp2
        fbge.w  .low
        fmove.l #0,fp2
.low:   fcmp.l  #1,fp2
        fble.w  .high
        fmove.l #1,fp2
.high:  fmove.w 2(a1,d3.w),fp1
        fmove.w 6(a1,d3.w),fp3
        fsub.x  fp1,fp3
        fmul.x  fp2,fp3
        fadd.x  fp3,fp1
.done:  movem.l (sp)+,d1-d5/a1
        rts

; FP0 is clamped to −1 – 1
clamp_one:
        fcmp.l  #-1,fp0
        fbge.w  .low
        fmove.l #-1,fp0
.low:   fcmp.l  #1,fp0
        fble.w  .done
        fmove.l #1,fp0
.done:  rts

; FP0 to 16.16 in D0, rounded to nearest (like Math.Round). Destroys FP0.
to_fixed:
        fmul.l  #65536,fp0
        fmove.l fp0,d0
        rts

; ============================================================================
; Data
; ============================================================================

        even
c_0_4:  dc.l    $3FD99999,$9999999A     ; 0,4
c_0_05: dc.l    $3FA99999,$9999999A     ; 0,05
c_0_01: dc.l    $3F847AE1,$47AE147B     ; 0,01
c_0_99: dc.l    $3FEFAE14,$7AE147AE     ; 0,99
c_127_5:
        dc.l    $405FE000,$00000000     ; 127,5
c_pi:   dc.l    $400921FB,$54442D18     ; π

cutoff_table:
        include "cutoff.s"
