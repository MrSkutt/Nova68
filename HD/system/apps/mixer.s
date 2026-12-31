; Mixer: the sound chip's mixer as a mixing desk, an app (see the manual's Apps and the sound chip's
; mixer).
;
; A strip for each of the chip's sources: the voices sixteen at a time (1–16, 17–32, chosen at the
; top), the YM's A, B and C, the stream (DMA: sampled sound, the STE's), the reverb's and the
; delay's returns, and at the right the master (Main). Each has a fader, M to mute it and S to
; hear it alone (more than one may be solo), and LEDs beside its fader that light up as loud as
; what comes through it is, green, then yellow, red at full scale; the loudest of the last moment
; stays lit a little longer. The master has a meter for each side.
;
; A fader is dragged, the wheel moves the one under the pointer, a double-click puts it at the top
; (all of it). It moves as a real one does: its place squared is its gain, so the quiet end has
; room. Reset puts all at the top, none muted or solo. NovaOS keeps the mixer in novaos.cfg, and
; its speaker in the menu bar is the master's fader too.
;
; The chip measures (AUD_MIX_LEVEL…: the loudest since it was last read); the app reads each meter
; once a frame and draws again only when an LED or a fader changed.
;
; Build:  rmac -p -m68040 -i../../../sdk -o mixer.app mixer.s

        include "nova68.i"

PAD             equ     8
SW              equ     24                      ; a strip's width
GAP             equ     8                       ; between the groups
MW              equ     40                      ; the master's
BANK_X          equ     PAD                     ; the voices' sixteen
FX_X            equ     (PAD+(16*SW)+GAP)       ; the YM's, the stream's, the effects'
MAIN_X          equ     (FX_X+(6*SW)+GAP)       ; the master
W               equ     (MAIN_X+MW+PAD)
TOP             equ     8                       ; the segments and Reset
SEG_W           equ     56
SEG_H           equ     20
BAND_H          equ     (TOP+SEG_H+6)           ; the light band at the top
LABEL_Y         equ     (BAND_H+4)
BTN_Y           equ     (LABEL_Y+14)            ; M and S
BTN             equ     10
FY              equ     (BTN_Y+BTN+6)           ; the faders' tops …
FH              equ     150                     ; … and their travel
VAL_Y           equ     (FY+FH+5)
H               equ     (VAL_Y+10+PAD)
CAP_W           equ     12
CAP_H           equ     8
LEDS            equ     15
LED_STEP        equ     10
LED_H           equ     8
RESET_W         equ     60
SLOTS           equ     23                      ; 16 voices, 6 others, the master
MAIN            equ     38                      ; (the master's place in the meters; its right side 39)
HOLD            equ     40                      ; frames the loudest stays lit
FALL            equ     3                       ; frames for each LED to go out

; NovaOS's palette (system/assets.i), and its cube's colours: 76 + r·30 + g·5 + b
C_WHITE         equ     2
C_TITLE         equ     3
C_TEXT          equ     7
C_DIM           equ     45                      ; what is dim on its dark ground, whatever the look
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12
C_RED           equ     19
C_GREY          equ     21
C_GREYDARK      equ     22
C_GREEN         equ     24
C_YELLOW        equ     36
C_DESK          equ     (76+0+0+1)              ; the desk: almost black, a little blue
C_STRIP         equ     (76+30+5+1)             ; a strip
C_SLOT          equ     76                      ; a fader's slot
C_OFFGREEN      equ     (76+0+5+0)              ; LEDs out
C_OFFYELLOW     equ     (76+30+5+0)
C_OFFRED        equ     (76+30+0+0)
C_BTN           equ     (76+60+10+2)            ; M and S out
C_LABEL         equ     (76+120+20+4)           ; the strips' names
C_CAP           equ     67                      ; a fader's cap: silver, its edge and line (as they
C_CAPEDGE       equ     52                      ; stay whatever the look: an icon's grey, white)
C_CAPLINE       equ     255

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_FILLS|APPK_MUSIC

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   clr.w   bank
        move.w  #-1,held
        bra     none

; ── The meters, each frame ──────────────────────────────────────────────────

; Each strip's meter read (the loudest since the last frame) and its LEDs moved: up at once, down
; one at a time; the loudest held a moment. Drawn again if any changed, or a fader (here, or in
; NovaOS's menu, or by a program)
tick:   movem.l d2-d7/a2-a4,-(sp)
        addq.w  #1,frames
        moveq   #0,d6                           ; (anything changed?)
        lea     AUD+AUD_GLOBAL+AUD_MIX_STRIP+MIX_LEVEL,a2
        moveq   #0,d7
.strip: move.l  (a2),d0                         ; (reading it starts it again from 0)
        bsr     meter
        lea     MIX_STRIP_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #MIX_STRIPS,d7
        blo.s   .strip
        move.l  AUD+AUD_GLOBAL+AUD_MIX_LEVEL_L,d0
        bsr     meter                           ; (D7 = MAIN)
        addq.w  #1,d7
        move.l  AUD+AUD_GLOBAL+AUD_MIX_LEVEL_R,d0
        bsr     meter
        bsr     faders_sum                      ; the faders and buttons as they are
        cmp.l   seen_sum,d0
        beq.s   .same
        move.l  d0,seen_sum
        moveq   #1,d6
.same:  move.l  d6,d0
        movem.l (sp)+,d2-d7/a2-a4
        tst.l   d0
        bne     redraw
        bra     none

; Meter D7 heard level D0 (percent in 16.16): its LEDs lit (lit), the loudest held (hold); D6 = 1 if
; either changed
meter:  bsr     leds                            ; → D0 the LEDs it lights
        lea     lit,a3
        lea     hold,a4
        move.w  d7,d1
        add.w   d1,d1
        move.w  (a3,d1.w),d2                    ; lit now
        cmp.w   d2,d0
        blo.s   .lower
        move.w  d0,(a3,d1.w)                    ; up at once
        bra.s   .held
.lower: move.w  frames,d3                       ; down an LED every FALL frames
        ext.l   d3
        divu.w  #FALL,d3
        swap    d3
        tst.w   d3
        bne.s   .held
        subq.w  #1,(a3,d1.w)
.held:  cmp.w   (a3,d1.w),d2
        beq.s   .samelit
        moveq   #1,d6
.samelit:
        lea     hold_t,a3
        move.w  (a4,d1.w),d2
        cmp.w   d2,d0
        blo.s   .older
        move.w  d0,(a4,d1.w)                    ; the loudest now: held
        move.w  #HOLD,(a3,d1.w)
        bra.s   .hdone
.older: subq.w  #1,(a3,d1.w)                    ; held long enough: it goes where the LEDs are
        bgt.s   .hdone
        clr.w   (a3,d1.w)
        lea     lit,a3
        move.w  (a3,d1.w),(a4,d1.w)
.hdone: cmp.w   (a4,d1.w),d2
        beq.s   .done
        moveq   #1,d6
.done:  rts

; A level D0 (percent in 16.16) → D0 the LEDs it lights, 0–LEDS (from the bottom: each 3 dB, the
; lowest 6 dB apart)
leds:   movem.l d1/a0,-(sp)
        lea     thresholds,a0
        moveq   #LEDS,d1
.find:  cmp.l   (a0)+,d0
        bhs.s   .done
        subq.w  #1,d1
        bne.s   .find
.done:  move.l  d1,d0
        movem.l (sp)+,d1/a0
        rts

; → D0: all the faders and buttons added together (a change shows)
faders_sum:
        movem.l d1/a0,-(sp)
        lea     AUD+AUD_GLOBAL,a0
        move.l  AUD_MIX_MASTER(a0),d0
        add.l   AUD_MIX_MASTER_FLAGS(a0),d0
        rol.l   #3,d0
        lea     AUD_MIX_STRIP(a0),a0
        moveq   #MIX_STRIPS-1,d1
.strip: add.l   MIX_GAIN(a0),d0
        rol.l   #3,d0
        add.l   MIX_FLAGS(a0),d0
        rol.l   #3,d0
        lea     MIX_STRIP_SIZE(a0),a0
        dbf     d1,.strip
        add.w   bank,d0
        movem.l (sp)+,d1/a0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   movem.l d2-d7/a2-a4,-(sp)
        clr.w   tight                           ; a look's letters too wide for a strip (three digits
        lea     txt_widest,a0                   ; in its 24 pixels): the strips' names and numbers in
        moveq   #0,d1                           ; the ROM's, each as wide (STYLE_FIXED)
        rom     ROM_GFXTEXTW
        cmp.l   #SW-6,d0
        ble.s   .loose
        move.w  #STYLE_FIXED,tight
.loose: moveq   #0,d1                           ; the desk, a light band at the top
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        moveq   #C_DESK,d5
        rom     ROM_GFXFILL
        moveq   #BAND_H,d4
        moveq   #C_WHITE,d5                     ; (the window's colour, as every app's bar: the
        rom     ROM_GFXFILL                     ; buttons' corners are of it)
        move.l  #BAND_H,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     txt_banks,a0                    ; the voices shown
        moveq   #PAD,d1
        moveq   #TOP,d2
        moveq   #SEG_W,d3
        moveq   #SEG_H,d4
        moveq   #0,d5
        move.w  bank,d5
        rom     ROM_GUISEGMENTS
        lea     txt_reset,a0
        move.l  #W-PAD-RESET_W,d1
        moveq   #TOP,d2
        moveq   #RESET_W,d3
        moveq   #SEG_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        moveq   #0,d7
.slot:  bsr     draw_strip
        addq.w  #1,d7
        cmp.w   #SLOTS,d7
        blo.s   .slot
        movem.l (sp)+,d2-d7/a2-a4
        bra     none

; Slot D7 (0–15 the voices shown, 16–21 the others, 22 the master) → D1 its x, D2 its width,
; D6 its strip (MAIN for the master), A4 its registers (the master's: AUD_MIX_MASTER)
slot_place:
        cmp.w   #16,d7
        bhs.s   .fx
        moveq   #0,d1
        move.w  d7,d1
        mulu.w  #SW,d1
        add.l   #BANK_X,d1
        move.w  bank,d6
        lsl.w   #4,d6
        add.w   d7,d6
        bra.s   .strip
.fx:    cmp.w   #SLOTS-1,d7
        beq.s   .main
        moveq   #0,d1
        move.w  d7,d1
        sub.w   #16,d1
        mulu.w  #SW,d1
        add.l   #FX_X,d1
        move.w  d7,d6
        add.w   #MIX_YM-16,d6
.strip: ext.l   d6
        lea     AUD+AUD_GLOBAL+AUD_MIX_STRIP,a4
        move.l  d6,d2
        lsl.l   #4,d2                           ; (× MIX_STRIP_SIZE)
        add.l   d2,a4
        moveq   #SW,d2
        rts
.main:  move.l  #MAIN_X,d1
        moveq   #MAIN,d6
        lea     AUD+AUD_GLOBAL+AUD_MIX_MASTER,a4
        moveq   #MW,d2
        rts

; Slot D7's strip: its name, M (and S), its fader's slot and cap, its LEDs, its gain in percent
draw_strip:
        movem.l d1-d7/a0-a4,-(sp)
        bsr     slot_place
        move.l  d1,d3                           ; (x)
        move.l  d2,d4                           ; (width)
        move.l  d3,d1                           ; its panel
        addq.l  #1,d1
        move.l  #BAND_H+2,d2
        move.l  d4,-(sp)
        subq.l  #2,d4
        move.l  d4,d3
        move.l  #H-BAND_H-4,d4
        moveq   #C_STRIP,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d4
        move.l  d1,d3
        subq.l  #1,d3
        ; its name, in the middle
        bsr     strip_name                      ; → A0
        moveq   #0,d1
        move.w  tight,d1
        rom     ROM_GFXTEXTW
        move.l  d4,d1
        sub.l   d0,d1
        asr.l   #1,d1
        add.l   d3,d1
        moveq   #LABEL_Y,d2
        move.l  d3,-(sp)
        move.l  #C_LABEL,d3
        moveq   #0,d4
        move.w  tight,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,d3
        ; M and S
        move.l  MIX_FLAGS(a4),d5                ; (the master's: AUD_MIX_MASTER_FLAGS, right after)
        cmp.w   #MAIN,d6
        bne.s   .flags
        move.l  4(a4),d5
.flags: move.l  d3,d1
        addq.l  #1,d1
        btst    #0,d5
        sne     d0
        lea     txt_m,a0
        moveq   #C_RED,d2
        bsr     small_button
        cmp.w   #MAIN,d6
        beq.s   .nosolo
        move.l  d3,d1
        add.l   #12,d1
        btst    #1,d5
        sne     d0
        lea     txt_s,a0
        moveq   #C_YELLOW,d2
        bsr     small_button
.nosolo:
        ; the slot, and the cap where the fader is
        move.l  d3,d1
        addq.l  #7,d1
        moveq   #FY,d2
        moveq   #2,d3
        move.l  #FH,d4
        moveq   #C_SLOT,d5
        rom     ROM_GFXFILL
        move.l  d1,d3
        subq.l  #7,d3                           ; (x again)
        move.l  MIX_GAIN(a4),d0                 ; (the master's: AUD_MIX_MASTER itself)
        bsr     fader_pos                       ; → D0 0–1000
        move.l  #1000,d2
        sub.l   d0,d2
        mulu.l  #FH-CAP_H,d2
        divu.l  #1000,d2
        add.l   #FY,d2
        move.l  d3,d1
        addq.l  #2,d1
        moveq   #CAP_W,d3
        moveq   #CAP_H,d4
        moveq   #C_CAPEDGE,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        moveq   #C_CAP,d5
        rom     ROM_GFXFILL
        addq.l  #2,d2                           ; its line
        moveq   #1,d4
        move.l  #C_CAPLINE,d5
        rom     ROM_GFXFILL
        sub.l   #3,d1                           ; (x again)
        move.l  d1,d3
        ; its LEDs beside the fader (the master's: a column for each side)
        move.l  d3,d1
        add.l   #16,d1
        move.w  d6,d0
        cmp.w   #MAIN,d6
        bne.s   .one
        add.l   #MW-30,d1
        bsr     draw_leds
        addq.l  #7,d1
        moveq   #MAIN+1,d0
.one:   bsr     draw_leds
.gain:  ; its gain, in percent, under it
        move.l  MIX_GAIN(a4),d0
        add.l   #$8000,d0
        swap    d0
        and.l   #$FFFF,d0
        lea     num_buf,a0
        bsr     number
        lea     num_buf,a0
        moveq   #0,d1
        move.w  tight,d1
        rom     ROM_GFXTEXTW
        bsr     slot_place
        move.l  d1,d3
        move.l  d2,d1
        sub.l   d0,d1
        asr.l   #1,d1
        add.l   d3,d1
        move.l  #VAL_Y,d2
        moveq   #C_DIM,d3
        moveq   #0,d4
        move.w  tight,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d7/a0-a4
        rts

; A small button at D1, BTN_Y: its label A0, lit in colour D2 if D0 ≠ 0
small_button:
        movem.l d0-d5/d7,-(sp)
        move.l  #C_BTN,d5
        move.l  #C_CAPLINE,d7                   ; (its letter: white on it out, black on it lit,
        tst.b   d0                              ; whatever the look: the mixer is dark in all)
        beq.s   .off
        move.l  d2,d5
        move.l  #C_SLOT,d7
.off:   move.l  #BTN_Y,d2
        moveq   #BTN,d3
        cmp.w   #MAIN,d6                        ; (the master's M: wider)
        bne.s   .narrow
        moveq   #BTN+11,d3
.narrow:
        moveq   #BTN,d4
        rom     ROM_GFXFILL
        moveq   #0,d4                           ; its letter in the middle
        move.l  d1,-(sp)
        move.l  d3,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,d3
        move.l  (sp)+,d1
        sub.l   d0,d3
        asr.l   #1,d3
        add.l   d3,d1
        move.l  #BTN_Y,d2
        subq.l  #1,d2
        move.l  d7,d3
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d5/d7
        rts

; Meter D0's LEDs at x D1: those lit (lit) and the one held (hold) in their colours, the rest out
; (the LED's number in A1: a ROM call gives its answer in D0)
draw_leds:
        movem.l d0-d7/a0-a1,-(sp)
        add.w   d0,d0
        lea     lit,a0
        move.w  (a0,d0.w),d6
        lea     hold,a0
        move.w  (a0,d0.w),d7
        subq.w  #1,d7                           ; (the one held: its number)
        sub.l   a1,a1                           ; from the bottom
.led:   move.l  a1,d0
        move.l  #FY+FH-LED_STEP+1,d2
        move.l  d0,d3
        mulu.w  #LED_STEP,d3
        sub.l   d3,d2
        moveq   #C_GREEN,d5                     ; green, the top three yellow, the top one red
        cmp.w   #LEDS-3,d0
        blo.s   .lit
        moveq   #C_YELLOW,d5
        cmp.w   #LEDS-1,d0
        blo.s   .lit
        moveq   #C_RED,d5
.lit:   cmp.w   d6,d0                           ; lit: below those lit, or the one held
        blo.s   .on
        cmp.w   d7,d0
        beq.s   .on
        cmp.b   #C_GREEN,d5                     ; out: its colour dark
        bne.s   .notg
        moveq   #C_OFFGREEN,d5
        bra.s   .on
.notg:  cmp.b   #C_YELLOW,d5
        bne.s   .notyl
        moveq   #C_OFFYELLOW,d5
        bra.s   .on
.notyl: moveq   #C_OFFRED,d5
.on:    moveq   #5,d3
        moveq   #LED_H,d4
        rom     ROM_GFXFILL
        addq.l  #1,a1
        cmp.w   #LEDS,a1
        blo.s   .led
        movem.l (sp)+,d0-d7/a0-a1
        rts

; Strip D6's name → A0: a voice's number, A, B, C, DMA, Rev, Dly, Main
strip_name:
        cmp.w   #MIX_YM,d6
        bhs.s   .named
        move.l  d6,d0
        addq.l  #1,d0
        lea     name_buf,a0
        bsr     number
        lea     name_buf,a0
        rts
.named: move.w  d6,d0
        sub.w   #MIX_YM,d0
        mulu.w  #6,d0
        lea     names,a0
        add.l   d0,a0
        rts

; D0 (0–65535) as decimal text at A0, ending with 0
number: movem.l d0-d1/a1,-(sp)
        lea     num_tmp+6,a1
        clr.b   -(a1)
.digit: divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,-(a1)
        clr.w   d0
        swap    d0
        tst.w   d0
        bne.s   .digit
.copy:  move.b  (a1)+,(a0)+
        bne.s   .copy
        movem.l (sp)+,d0-d1/a1
        rts

; ── Pressed ────────────────────────────────────────────────────────────────

; D1, D2 = where, D3 = MOD_…: the voices shown, Reset, a strip's M or S, its fader
press:  movem.l d2-d7/a2-a4,-(sp)
        move.w  #-1,held
        move.l  d1,d4
        move.l  d2,d5
        cmp.l   #BAND_H,d5                      ; the band at the top
        bhs.s   .strips
        cmp.l   #W-PAD-RESET_W,d4
        bhs     .reset
        sub.l   #PAD,d4
        bmi     .done
        divu.w  #SEG_W,d4
        cmp.w   #2,d4
        bhs     .done
        move.w  d4,bank
        bra     .changed
.reset: bsr     reset_all
        bra     .changed
.strips:
        move.l  d4,d0
        bsr     slot_at                         ; → D7, or −1
        bmi     .done
        bsr     slot_place
        sub.l   d1,d4                           ; (x in it)
        cmp.l   #BTN_Y,d5                       ; M or S
        blo     .done
        cmp.l   #BTN_Y+BTN,d5
        bhs.s   .fader
        cmp.w   #MAIN,d6
        beq.s   .mute
        cmp.l   #12,d4
        bhs.s   .solo
.mute:  lea     MIX_FLAGS(a4),a0
        cmp.w   #MAIN,d6
        bne.s   .flip
        lea     AUD_MIX_MASTER_FLAGS-AUD_MIX_MASTER(a4),a0
.flip:  eor.l   #MIX_MUTED,(a0)
        bra.s   .changed
.solo:  eor.l   #MIX_SOLO,MIX_FLAGS(a4)
        bra.s   .changed
.fader: cmp.l   #FY-4,d5
        blo.s   .done
        btst    #4,d3                           ; (MOD_DOUBLE) a double-click: at the top
        beq.s   .set
        move.l  #100<<16,MIX_GAIN(a4)
        bra.s   .changed
.set:   move.w  d7,held                         ; held: it follows the pointer
        move.l  d5,d2
        bsr     fader_at
.changed:
        movem.l (sp)+,d2-d7/a2-a4
        bra     redraw
.done:  movem.l (sp)+,d2-d7/a2-a4
        bra     none

; Held after a press on a fader: D2 the pointer's y
drag:   tst.w   held
        bmi     none
        movem.l d2-d7/a2-a4,-(sp)
        move.l  d2,d5
        move.w  held,d7
        bsr     slot_place
        move.l  d5,d2
        bsr     fader_at
        movem.l (sp)+,d2-d7/a2-a4
        bra     redraw

; The wheel: D1 steps (> 0 down), D2, D3 the pointer: the fader under it moves
wheel:  movem.l d2-d7/a2-a4,-(sp)
        move.l  d1,d5
        move.l  d2,d0
        bsr     slot_at
        bmi.s   .done
        bsr     slot_place
        move.l  MIX_GAIN(a4),d0
        bsr     fader_pos
        muls.w  #25,d5
        sub.l   d5,d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.l   #1000,d0
        ble.s   .high
        move.l  #1000,d0
.high:  bsr     fader_gain
        move.l  d0,MIX_GAIN(a4)
        movem.l (sp)+,d2-d7/a2-a4
        bra     redraw
.done:  movem.l (sp)+,d2-d7/a2-a4
        bra     none

; The fader at A4 where y D2 puts its cap's middle
fader_at:
        move.l  d2,d0
        sub.l   #FY+(CAP_H/2),d0
        bpl.s   .top
        moveq   #0,d0
.top:   cmp.l   #FH-CAP_H,d0
        ble.s   .bottom
        move.l  #FH-CAP_H,d0
.bottom:
        mulu.w  #1000,d0
        divu.w  #FH-CAP_H,d0
        and.l   #$FFFF,d0
        neg.l   d0
        add.l   #1000,d0
        bsr     fader_gain
        move.l  d0,MIX_GAIN(a4)                 ; (the master's: AUD_MIX_MASTER itself)
        rts

; x D0 → D7 the slot there (N clear), or −1 (N set)
slot_at:
        moveq   #0,d7
.each:  move.l  d0,-(sp)
        bsr     slot_place
        move.l  (sp)+,d0
        cmp.l   d1,d0
        blt.s   .next
        add.l   d2,d1
        cmp.l   d1,d0
        blt.s   .found
.next:  addq.w  #1,d7
        cmp.w   #SLOTS,d7
        blo.s   .each
        moveq   #-1,d7
        rts
.found: tst.w   d7
        rts

; Reset: every fader at the top, none muted or solo
reset_all:
        movem.l d0/a0,-(sp)
        lea     AUD+AUD_GLOBAL,a0
        move.l  #100<<16,AUD_MIX_MASTER(a0)
        clr.l   AUD_MIX_MASTER_FLAGS(a0)
        lea     AUD_MIX_STRIP(a0),a0
        moveq   #MIX_STRIPS-1,d0
.strip: move.l  #100<<16,MIX_GAIN(a0)
        clr.l   MIX_FLAGS(a0)
        lea     MIX_STRIP_SIZE(a0),a0
        dbf     d0,.strip
        movem.l (sp)+,d0/a0
        rts

; A fader's place D0 (0–1000) → D0 its gain, percent in 16.16: the square of its place (as NovaOS's)
fader_gain:
        mulu.l  d0,d0
        lsl.l   #8,d0
        divu.l  #625,d0
        lsl.l   #4,d0
        rts

; A gain D0 (percent in 16.16) → D0 its fader's place, 0–1000
fader_pos:
        movem.l d1-d3,-(sp)
        cmp.l   #100<<16,d0
        bls.s   .in
        move.l  #100<<16,d0
.in:    lsr.l   #4,d0
        mulu.l  #625,d0
        lsr.l   #8,d0
        moveq   #0,d1
        move.l  #1<<30,d2
.bit:   cmp.l   d0,d2
        bls.s   .go
        lsr.l   #2,d2
        bne.s   .bit
        bra.s   .root
.go:    move.l  d1,d3
        add.l   d2,d3
        cmp.l   d3,d0
        blo.s   .no
        sub.l   d3,d0
        lsr.l   #1,d1
        add.l   d2,d1
        bra.s   .next
.no:    lsr.l   #1,d1
.next:  lsr.l   #2,d2
        bne.s   .go
.root:  move.l  d1,d0
        cmp.l   #1000,d0
        bls.s   .done
        move.l  #1000,d0
.done:  movem.l (sp)+,d1-d3
        rts

        data
title:          dc.b    "Mixer",0
txt_banks:      dc.b    "1-16",0,"17-32",0,0
txt_reset:      dc.b    "Reset",0
txt_widest:     dc.b    "100",0
txt_m:          dc.b    "M",0
txt_s:          dc.b    "S",0
names:          dc.b    "A",0,0,0,0,0
                dc.b    "B",0,0,0,0,0
                dc.b    "C",0,0,0,0,0
                dc.b    "DMA",0,0,0
                dc.b    "Rev",0,0,0
                dc.b    "Dly",0,0,0
                dc.b    "Main",0,0
        even
; Each LED's level, from the top: 0, −3, −6 … −30 dB, then −36 … −54 (percent in 16.16)
thresholds:     dc.l    6553600,4639593,3284581,2325305,1646190,1165413,825049,584090
                dc.l    413504,292739,207243,103868,52057,26090,13076
icon_pic:       incbin  "mixer_icon.bin"

        bss
bank:           ds.w    1                       ; the voices shown: 0 1–16, 1 17–32
held:           ds.w    1                       ; the slot whose fader is held, or −1
frames:         ds.w    1
lit:            ds.w    40                      ; each meter's LEDs lit (MAIN, MAIN+1 the master's sides)
hold:           ds.w    40                      ; … the one held
hold_t:         ds.w    40                      ; … for how many frames more
seen_sum:       ds.l    1
name_buf:       ds.b    8
num_buf:        ds.b    8
tight:          ds.w    1                       ; the strips' texts' style (draw's)
num_tmp:        ds.b    8
