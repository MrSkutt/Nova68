; The tracker's window Effects (its menu's Effects...), part of tracker.s: what each effect of the ROM's player does, as the
; editor's tracker shows it with Help: Effects, to keep open beside the pattern. The texts are the editor's (EffectsHelp.cs);
; a test holds the two to the same ones.

WIN_FX          equ     3                       ; its number in the app
FX_W            equ     560
FX_H            equ     300
FX_LINE         equ     12
FX_BAR          equ     12                      ; the scroll bar

; Effects chosen: its window opened, or in front again
open_fx:
        moveq   #WIN_FX,d1
        move.l  #FX_W,d2
        move.l  #FX_H,d3
        moveq   #0,d4
        lea     txt_fx,a0
        rom     ROM_APPWINDOW
        bra     fx_redraw

; (none and redraw, near enough to branch to)
fx_none:
        moveq   #0,d0
        rts
fx_redraw:
        moveq   #APP_REDRAW,d0
        rts

; What happens in it
fx_event:
        cmp.l   #EV_DRAW,d0
        beq     fx_draw
        cmp.l   #EV_SCROLL,d0
        beq     fx_wheel
        cmp.l   #EV_KEY,d0
        beq     fx_key
        cmp.l   #EV_PRESS,d0
        beq     fx_press
        cmp.l   #EV_DRAG,d0
        beq     fx_drag
        cmp.l   #EV_MENU,d0                     ; (the tracker's menu, and a file: its first window's)
        beq.s   .menu
        cmp.l   #EV_FILE,d0
        bne     fx_none
        jsr     file
        bra     mk_sheet
.menu:  bsr     menu_chosen
        bra     mk_sheet

fx_wheel:
        muls.w  #3,d1
fx_by:  add.w   fx_top,d1
; Line D1 at the top, as far as there are lines
fx_to:  bsr     fx_sizes
        cmp.w   d4,d1
        ble.s   .most
        move.w  d4,d1
.most:  tst.w   d1
        bpl.s   .set
        moveq   #0,d1
.set:   cmp.w   fx_top,d1
        beq     fx_none
        move.w  d1,fx_top
        bra     fx_redraw

; As the window is now: D3 the lines shown, D4 the last that can be at the top, D5 the thumb's height, D0 its top
fx_sizes:
        moveq   #0,d3
        move.w  fx_h,d3
        subq.w  #8,d3
        divu.w  #FX_LINE,d3
        and.l   #$FFFF,d3
        bne.s   .lines
        moveq   #1,d3
.lines: cmp.w   #FX_LINES,d3
        bls.s   .rest
        moveq   #FX_LINES,d3
.rest:  moveq   #FX_LINES,d4
        sub.w   d3,d4
        move.w  fx_h,d5
        mulu.w  d3,d5
        divu.w  #FX_LINES,d5
        and.l   #$FFFF,d5
        moveq   #0,d0
        tst.w   d4                              ; (all of them shown: it does not move)
        beq.s   .done
        move.w  fx_h,d0
        sub.w   d5,d0
        mulu.w  fx_top,d0
        divu.w  d4,d0
        and.l   #$FFFF,d0
.done:  rts

fx_key: tst.l   d1
        bne     fx_none
        move.w  d2,d0
        moveq   #-1,d1
        cmp.w   #KEY_UP,d0
        beq     fx_by
        moveq   #1,d1
        cmp.w   #KEY_DOWN,d0
        beq     fx_by
        move.w  d0,-(sp)
        bsr     fx_sizes                        ; (a page: a line less than are shown)
        move.w  (sp)+,d0
        move.w  d3,d1
        subq.w  #1,d1
        cmp.w   #KEY_PAGEDOWN,d0
        beq     fx_by
        neg.w   d1
        cmp.w   #KEY_PAGEUP,d0
        beq     fx_by
        moveq   #0,d1
        cmp.w   #KEY_HOME,d0
        beq     fx_to
        move.w  d4,d1
        cmp.w   #KEY_END,d0
        beq     fx_to
        cmp.w   #KEY_ESC,d0                     ; Esc: closed
        bne     fx_none
        moveq   #WIN_FX,d1
        rom     ROM_APPWINCLOSE
        bra     fx_none

; The scroll bar: the thumb dragged, or a page up or down beside it
fx_press:
        move.w  #-1,fx_grab
        bsr     fx_sizes
        moveq   #0,d6
        move.w  fx_w,d6
        sub.w   #FX_BAR,d6
        cmp.l   d6,d1
        blt     fx_none
        move.w  d3,d1
        subq.w  #1,d1
        sub.l   d0,d2
        bmi.s   .up
        cmp.l   d5,d2
        bge     fx_by
        move.w  d2,fx_grab
        bra     fx_none
.up:    neg.w   d1
        bra     fx_by
fx_drag:
        tst.w   fx_grab
        bmi     fx_none
        move.l  d2,d1
        sub.w   fx_grab,d1
        bpl.s   .in
        moveq   #0,d1
.in:    bsr     fx_sizes
        moveq   #0,d0
        move.w  fx_h,d0
        sub.w   d5,d0
        beq     fx_none
        mulu.w  d4,d1
        move.l  d0,d2                           ; (to the nearest line)
        lsr.l   #1,d2
        add.l   d2,d1
        divu.w  d0,d1
        bra     fx_to

fx_draw:
        move.w  d1,fx_w
        move.w  d2,fx_h
        bsr     fx_sizes
        cmp.w   fx_top,d4                       ; (made higher: no more left out than need be)
        bhs.s   .top
        move.w  d4,fx_top
        bsr     fx_sizes
.top:   move.w  d3,d6                           ; the lines shown
        move.l  d0,a1                           ; the thumb: its top and height
        move.l  d5,a3
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  fx_w,d3
        sub.w   #FX_BAR,d3
        moveq   #0,d4
        move.w  fx_h,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        move.l  d3,d1
        moveq   #FX_BAR,d3
        moveq   #C_FXTRACK,d5
        rom     ROM_GFXFILL
        move.l  a1,d2
        addq.l  #2,d1
        moveq   #FX_BAR-4,d3
        move.l  a3,d4
        moveq   #C_FXTHUMB,d5
        rom     ROM_GFXFILL
        move.w  d6,fx_lines_now
        lea     fx_lines,a2
        moveq   #0,d0
        move.w  fx_top,d0
        lsl.l   #3,d0
        add.l   d0,a2
        moveq   #0,d7
.line:  move.l  d7,d2
        mulu.w  #FX_LINE,d2
        addq.l  #5,d2
        move.l  (a2)+,d6                        ; the effect, 0 none, −1 a heading
        move.l  (a2)+,d5                        ; its text
        beq.s   .next
        moveq   #10,d1
        moveq   #C_ACCENT,d3
        moveq   #STYLE_BOLD,d4
        tst.l   d6
        beq.s   .text
        bmi.s   .head
        move.l  d6,a0
        moveq   #C_TEXT,d3
        rom     ROM_GFXTEXT
.text:  moveq   #72,d1
        moveq   #C_TEXT,d3
        moveq   #0,d4
.head:  move.l  d5,a0
        rom     ROM_GFXTEXT
.next:  addq.w  #1,d7
        cmp.w   fx_lines_now,d7
        blo.s   .line
        bra     fx_none

C_FXTRACK       equ     15                      ; (C_TRACK and C_THUMB)
C_FXTHUMB       equ     16

; Its lines: an effect and its text, no effect and more of the text before it, −1 and a heading, or neither
fx_lines:
        dc.l    -1,fxt0
        dc.l    fxt1,fxt2
        dc.l    0,fxt3
        dc.l    fxt4,fxt5
        dc.l    fxt6,fxt7
        dc.l    fxt8,fxt9
        dc.l    fxt10,fxt11
        dc.l    fxt12,fxt13
        dc.l    0,fxt14
        dc.l    fxt15,fxt16
        dc.l    fxt17,fxt18
        dc.l    fxt19,fxt20
        dc.l    0,fxt21
        dc.l    fxt22,fxt23
        dc.l    0,0
        dc.l    -1,fxt24
        dc.l    fxt25,fxt26
        dc.l    fxt27,fxt28
        dc.l    fxt29,fxt30
        dc.l    fxt31,fxt32
        dc.l    fxt33,fxt34
        dc.l    fxt35,fxt36
        dc.l    fxt37,fxt38
        dc.l    fxt39,fxt40
        dc.l    fxt41,fxt42
        dc.l    fxt43,fxt44
        dc.l    fxt45,fxt46
        dc.l    0,fxt47
        dc.l    0,0
        dc.l    -1,fxt48
        dc.l    fxt49,fxt50
        dc.l    0,fxt51
        dc.l    fxt52,fxt53
        dc.l    fxt54,fxt55
        dc.l    fxt56,fxt57
        dc.l    fxt58,fxt59
        dc.l    fxt60,fxt61
        dc.l    fxt62,fxt63
        dc.l    fxt64,fxt65
        dc.l    0,fxt66
        dc.l    0,0
        dc.l    -1,fxt67
        dc.l    fxt68,fxt69
        dc.l    fxt70,fxt71
        dc.l    fxt72,fxt73
        dc.l    fxt74,fxt75
        dc.l    fxt76,fxt77
        dc.l    0,fxt78
        dc.l    fxt79,fxt80
        dc.l    0,fxt81
        dc.l    0,0
        dc.l    -1,fxt82
        dc.l    fxt83,fxt84
        dc.l    fxt85,fxt86
        dc.l    fxt87,fxt88
        dc.l    0,fxt89
        dc.l    fxt90,fxt91
        dc.l    fxt92,fxt93
        dc.l    fxt94,fxt95
        dc.l    0,fxt96
FX_LINES        equ     60
txt_fx: dc.b    "Effects",0
fxt0:   dc.b    "The pitch",0
fxt1:   dc.b    "0xy",0
fxt2:   dc.b    "Arpeggio: the note, x semitones up, y semitones up, a tick each. 047 a major chord, 037",0
fxt3:   dc.b    "a minor one",0
fxt4:   dc.b    "1xx",0
fxt5:   dc.b    "Slides the pitch up, xx sixteenths of a semitone each tick (110: a semitone a tick)",0
fxt6:   dc.b    "2xx",0
fxt7:   dc.b    "Slides it down as much",0
fxt8:   dc.b    "3xx",0
fxt9:   dc.b    "Slides to the row's note, which is not struck. 300 goes on at the speed before",0
fxt10:  dc.b    "4xy",0
fxt11:  dc.b    "Vibrato: x how fast, y how deep (eighths of a semitone). A 0 keeps what the channel had",0
fxt12:  dc.b    "Jxy",0
fxt13:  dc.b    "An arpeggio counted from where the note began. Jx0: the note and x up; Jxy: the note, x",0
fxt14:  dc.b    "up, y up, an octave up",0
fxt15:  dc.b    "E1y, E2y",0
fxt16:  dc.b    "A fine slide up, or down: y sixteenths of a semitone, once",0
fxt17:  dc.b    "E3y",0
fxt18:  dc.b    "E31: the slides of 3 and 5 go in whole semitones. E30: smoothly again",0
fxt19:  dc.b    "E4y",0
fxt20:  dc.b    "The vibrato's wave: 0 a sine, 1 a ramp down, 2 a square (4–6: going on where it was at a",0
fxt21:  dc.b    "new note)",0
fxt22:  dc.b    "E5y",0
fxt23:  dc.b    "Tunes the row's note: 1–7 so many eighths of a semitone up, 8–F down",0
fxt24:  dc.b    "The volume",0
fxt25:  dc.b    "Cxx",0
fxt26:  dc.b    "The volume, 00–40, as the volume column sets it",0
fxt27:  dc.b    "Axy",0
fxt28:  dc.b    "Slides the volume: up by x each tick, or (x a 0) down by y",0
fxt29:  dc.b    "5xy",0
fxt30:  dc.b    "Goes on with the slide of 3, and slides the volume as Axy",0
fxt31:  dc.b    "6xy",0
fxt32:  dc.b    "Goes on with the vibrato of 4, and slides the volume as Axy",0
fxt33:  dc.b    "7xy",0
fxt34:  dc.b    "Tremolo: the volume wavers, x how fast, y how deep",0
fxt35:  dc.b    "E7y",0
fxt36:  dc.b    "The tremolo's wave, as E4y",0
fxt37:  dc.b    "EAy, EBy",0
fxt38:  dc.b    "The volume up, or down, by y, once",0
fxt39:  dc.b    "Txy",0
fxt40:  dc.b    "Tremor: the note sounds for x + 1 ticks and is silent for y + 1, round and round",0
fxt41:  dc.b    "Vxx",0
fxt42:  dc.b    "The whole song's volume, 00–40",0
fxt43:  dc.b    "Wxy",0
fxt44:  dc.b    "Slides the whole song's volume: up by x each tick, or down by y",0
fxt45:  dc.b    "Xxx",0
fxt46:  dc.b    "Accents the row's note, louder and brighter. X00: as much as its instrument says;",0
fxt47:  dc.b    "otherwise xx of FF",0
fxt48:  dc.b    "The sound",0
fxt49:  dc.b    "Gxx",0
fxt50:  dc.b    "The filter's cut-off, 00 (20 Hz) to FF (18 000 Hz). Without a filter the instrument gets",0
fxt51:  dc.b    "a low-pass",0
fxt52:  dc.b    "Hxx",0
fxt53:  dc.b    "The filter's resonance, 00 (none) to FF (98 %)",0
fxt54:  dc.b    "Ixx",0
fxt55:  dc.b    "The pulse wave's width: 00 is 1 %, 80 a square wave, FF 99 %",0
fxt56:  dc.b    "8xx",0
fxt57:  dc.b    "The place between the speakers: 00 left, 80 the middle, FF right",0
fxt58:  dc.b    "Pxy",0
fxt59:  dc.b    "Slides the place: to the right by x each tick, or to the left by y",0
fxt60:  dc.b    "9xx",0
fxt61:  dc.b    "A sample starts xx times 256 samples in",0
fxt62:  dc.b    "Lxx",0
fxt63:  dc.b    "An envelope drawn in points goes on from its tick xx",0
fxt64:  dc.b    "E0y",0
fxt65:  dc.b    "E00 turns the Amiga's 'LED' filter on (a low-pass at 3.3 kHz over every channel), E01",0
fxt66:  dc.b    "off",0
fxt67:  dc.b    "The notes",0
fxt68:  dc.b    "Kxx",0
fxt69:  dc.b    "Lets go of the note, as === does: K00 at the row, otherwise on tick xx of it",0
fxt70:  dc.b    "ECy",0
fxt71:  dc.b    "Cuts the note: silent from tick y",0
fxt72:  dc.b    "EDy",0
fxt73:  dc.b    "The row's note comes late, on tick y. ED1 and ED2 on every other row are a swing",0
fxt74:  dc.b    "E9y",0
fxt75:  dc.b    "Strikes the note again every y ticks",0
fxt76:  dc.b    "Rxy",0
fxt77:  dc.b    "Strikes it again every y ticks, its volume changed by x each time: 1–5 down by 1, 2, 4,",0
fxt78:  dc.b    "8, 16; 6 two thirds; 7 a half; 9–D up by 1, 2, 4, 8, 16; E one and a half; F twice",0
fxt79:  dc.b    "Zxx",0
fxt80:  dc.b    "Holds the note into the next, which is slid to and not struck, as a 303 slides. Z00: in",0
fxt81:  dc.b    "its instrument's time; otherwise xx ms",0
fxt82:  dc.b    "The song",0
fxt83:  dc.b    "Fxx",0
fxt84:  dc.b    "01–1F: the speed, the ticks a row. 20–FF: the tempo",0
fxt85:  dc.b    "Bxx",0
fxt86:  dc.b    "After this row the song goes on at position xx of the order list",0
fxt87:  dc.b    "Dxx",0
fxt88:  dc.b    "After this row the song goes on at the next position, from its row xx (in decimal: D16",0
fxt89:  dc.b    "is row 16)",0
fxt90:  dc.b    "E6y",0
fxt91:  dc.b    "E60 marks a row; E6y further down plays from that row again, y times more",0
fxt92:  dc.b    "EEy",0
fxt93:  dc.b    "The row is played y times more before the next",0
fxt94:  dc.b    "Sxx",0
fxt95:  dc.b    "A marker for a program to see pass (TRACKSYNC() in Basic, ROM_MUSICSYNC in assembler).",0
fxt96:  dc.b    "Nothing is heard",0
        even
