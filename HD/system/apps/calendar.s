; Calendar: a month at a time, today marked, an app (see the manual's Apps).
;
; The month's days in weeks from Monday, each week's number (ISO 8601) at its left, today on the
; accent, the day chosen framed, Saturdays and Sundays a little dimmer, the days of the months
; before and after dim. < and > go a month back and on, Today back to today; a click chooses a
; day (one of another month goes there). Left and Right a day, Up and Down a week, Page Up and
; Page Down a month, T today. At the foot the day chosen: its weekday, date and week. At
; midnight today moves on by itself.
;
; Build:  rmac -p -m68040 -i../../../sdk -o calendar.app calendar.s

        include "nova68.i"

PAD             equ     8
BAR_H           equ     38
WEEK_W          equ     30                      ; the weeks' numbers
CELL_W          equ     40
CELL_H          equ     28
NAMES_H         equ     18                      ; Mon … Sun
GRID_X          equ     (PAD+WEEK_W)
GRID_Y          equ     (BAR_H+NAMES_H)
FOOT_H          equ     24
W               equ     (GRID_X+(7*CELL_W)+PAD)
H               equ     (GRID_Y+(6*CELL_H)+FOOT_H+4)
NAV_W           equ     28
TODAY_W         equ     60

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_ACCENTLIGHT   equ     10
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_RED           equ     19

KEY_PAGEUP      equ     $4B
KEY_PAGEDOWN    equ     $4E
KEY_HOME        equ     $4A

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
        dc.l    APPK_TOOLS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: today, chosen
open:   bsr     read_today
        move.l  today,chosen
        bra     none

; Each frame: a minute on, today asked again (at midnight it moves on)
tick:   addq.w  #1,ticks
        cmp.w   #3600,ticks
        blo     none
        clr.w   ticks
        move.l  today,d7
        bsr     read_today
        cmp.l   today,d7
        beq     none
        cmp.l   chosen,d7                       ; (yesterday chosen: today now)
        bne     redraw
        move.l  today,chosen
        bra     redraw

; today: the day the clock says (days since 1970)
read_today:
        movem.l d0-d2,-(sp)
        move.l  #date_buf,HOST+HOST_ARG0
        move.l  #HOST_TIME,HOST+HOST_CMD
        moveq   #0,d0
        move.w  date_buf,d0
        moveq   #0,d1
        move.b  date_buf+2,d1
        moveq   #0,d2
        move.b  date_buf+3,d2
        bsr     days_from
        move.l  d0,today
        movem.l (sp)+,d0-d2
        rts

; ── Dates: days since 1970-01-01 (H. Hinnant's way) ────────────────────────

; Year D0, month D1 (1–12), day D2 → D0: days since 1970-01-01
days_from:
        movem.l d1-d5,-(sp)
        cmp.l   #2,d1                           ; January and February: of the year before
        bhi.s   .late
        subq.l  #1,d0
        add.l   #9,d1
        bra.s   .doy
.late:  subq.l  #3,d1
.doy:   mulu.l  #153,d1                         ; the day of the year from 1 March
        addq.l  #2,d1
        divu.l  #5,d1
        add.l   d2,d1
        subq.l  #1,d1
        move.l  d0,d3                           ; its 400 years, and the year in them
        divu.l  #400,d3
        move.l  d3,d4
        mulu.l  #400,d4
        sub.l   d4,d0                           ; (D0: the year of them)
        move.l  d0,d5                           ; its day in them: y·365 + y/4 − y/100 + doy
        mulu.l  #365,d5
        move.l  d0,d4
        lsr.l   #2,d4
        add.l   d4,d5
        divu.l  #100,d0
        sub.l   d0,d5
        add.l   d1,d5
        mulu.l  #146097,d3
        add.l   d5,d3
        sub.l   #719468,d3
        move.l  d3,d0
        movem.l (sp)+,d1-d5
        rts

; D0 = days since 1970-01-01 → D0 year, D1 month (1–12), D2 day
date_of:
        movem.l d3-d7,-(sp)
        move.l  d0,d7
        add.l   #719468,d7                      ; days since 1 March of the year 0
        move.l  d7,d5
        divu.l  #146097,d5                      ; 400 years
        move.l  d5,d4
        mulu.l  #146097,d4
        sub.l   d4,d7                           ; the day of the 400 years
        move.l  d7,d4                           ; its year: (d − d/1460 + d/36524 − d/146096) / 365
        move.l  d7,d3
        divu.l  #1460,d3
        sub.l   d3,d4
        move.l  d7,d3
        divu.l  #36524,d3
        add.l   d3,d4
        move.l  d7,d3
        divu.l  #146096,d3
        sub.l   d3,d4
        divu.l  #365,d4
        move.l  d4,d3                           ; the day of its year (from 1 March)
        mulu.l  #365,d3
        move.l  d4,d6
        lsr.l   #2,d6
        add.l   d6,d3
        move.l  d4,d6
        divu.l  #100,d6
        sub.l   d6,d3
        sub.l   d3,d7
        move.l  d7,d3                           ; its month from March: (5d + 2) / 153
        mulu.l  #5,d3
        addq.l  #2,d3
        divu.l  #153,d3
        move.l  d3,d6                           ; the day: d − (153m + 2) / 5 + 1
        mulu.l  #153,d6
        addq.l  #2,d6
        divu.l  #5,d6
        sub.l   d6,d7
        addq.l  #1,d7
        cmp.l   #10,d3                          ; the month from January
        bhs.s   .late
        addq.l  #3,d3
        bra.s   .month
.late:  sub.l   #9,d3
.month: mulu.l  #400,d5                         ; the year: January and February in the next
        add.l   d4,d5
        cmp.l   #2,d3
        bhi.s   .year
        addq.l  #1,d5
.year:  move.l  d5,d0
        move.l  d3,d1
        move.l  d7,d2
        movem.l (sp)+,d3-d7
        rts

; D0 = days → D0: its weekday, Monday 0 … Sunday 6 (1970-01-01 was a Thursday)
weekday:
        move.l  d1,-(sp)
        addq.l  #3,d0
        divul.l #7,d1:d0
        move.l  d1,d0
        move.l  (sp)+,d1
        rts

; D0 = days → D0: its week's number (ISO 8601: the week its Thursday is in, from the first with one)
week_of:
        movem.l d1-d3,-(sp)
        move.l  d0,d3
        bsr     weekday
        sub.l   d0,d3                           ; (its Monday …
        addq.l  #3,d3                           ; … its Thursday)
        move.l  d3,d0
        bsr     date_of                         ; → D0 its year
        moveq   #1,d1
        moveq   #1,d2
        bsr     days_from                       ; (its 1 January)
        sub.l   d0,d3
        divu.l  #7,d3
        addq.l  #1,d3
        move.l  d3,d0
        movem.l (sp)+,d1-d3
        rts

; → D0: the first day shown (the Monday of the week the chosen month's first is in)
first_shown:
        movem.l d1-d2,-(sp)
        move.l  chosen,d0
        bsr     date_of
        moveq   #1,d2
        bsr     days_from
        move.l  d0,d1
        bsr     weekday
        sub.l   d0,d1
        move.l  d1,d0
        movem.l (sp)+,d1-d2
        rts

; chosen moved by D0 months (its day kept, or its month's last)
add_months:
        movem.l d0-d5,-(sp)
        move.l  d0,d5
        move.l  chosen,d0
        bsr     date_of                         ; → D0 y, D1 m, D2 d
        add.l   d5,d1
.under: cmp.l   #1,d1
        bge.s   .over
        add.l   #12,d1
        subq.l  #1,d0
        bra.s   .under
.over:  cmp.l   #12,d1
        ble.s   .ok
        sub.l   #12,d1
        addq.l  #1,d0
        bra.s   .over
.ok:    cmp.l   #1970,d0                        ; (from 1970 to 2399)
        blt.s   .done
        cmp.l   #2399,d0
        bgt.s   .done
        movem.l d0-d1,-(sp)                     ; its days: the next month's first, less one
        addq.l  #1,d1
        cmp.l   #12,d1
        ble.s   .next
        moveq   #1,d1
        addq.l  #1,d0
.next:  move.l  d2,d4
        moveq   #1,d2
        bsr     days_from
        move.l  d0,d3
        movem.l (sp)+,d0-d1
        moveq   #1,d2
        move.l  d0,-(sp)
        bsr     days_from
        sub.l   d0,d3                           ; (D3 its days)
        move.l  (sp)+,d0
        move.l  d4,d2
        cmp.l   d3,d2
        ble.s   .day
        move.l  d3,d2
.day:   bsr     days_from
        move.l  d0,chosen
.done:  movem.l (sp)+,d0-d5
        rts

; chosen moved by D0 days (within 1970–2399)
add_days:
        move.l  d1,-(sp)
        move.l  chosen,d1
        add.l   d0,d1
        bmi.s   .done
        cmp.l   #156400,d1
        bhs.s   .done
        move.l  d1,chosen
.done:  move.l  (sp)+,d1
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   bsr     draw_bar
        bsr     draw_names
        bsr     draw_days
        bsr     draw_foot
        bra     none

; < and >, the month and year between them, Today at the right; a line under them
draw_bar:
        moveq   #PAD,d1                         ; <
        moveq   #8,d2
        moveq   #NAV_W,d3
        moveq   #22,d4
        moveq   #0,d5
        lea     txt_prev,a0
        rom     ROM_GUIBUTTON
        move.l  #PAD+NAV_W+4,d1                 ; >
        lea     txt_next,a0
        rom     ROM_GUIBUTTON
        move.l  #W-PAD-TODAY_W,d1               ; Today
        moveq   #TODAY_W,d3
        lea     txt_today,a0
        rom     ROM_GUIBUTTON
        move.l  chosen,d0                       ; "December 2026"
        bsr     date_of
        lea     line_buf,a1
        lea     months,a0
        subq.l  #1,d1
        lsl.l   #2,d1
        move.l  (a0,d1.l),a0
        bsr     copy_str
        move.b  #' ',(a1)+
        bsr     put_num
        lea     line_buf,a0
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  #W,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        moveq   #14,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        move.l  #W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; Mon … Sun over the columns, "Wk" over the weeks' numbers
draw_names:
        lea     txt_wk,a0
        moveq   #PAD,d1
        moveq   #BAR_H+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d7
.name:  lea     days_short,a0
        move.l  d7,d0
        lsl.l   #2,d0
        add.l   d0,a0
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  d7,d1
        mulu.w  #CELL_W,d1
        add.l   #GRID_X+(CELL_W/2),d1
        lsr.l   #1,d0
        sub.l   d0,d1
        moveq   #BAR_H+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        addq.l  #1,d7
        cmp.l   #7,d7
        blo.s   .name
        rts

; Six weeks of days: the month's dark, the others dim, today on the accent, the one chosen framed
draw_days:
        bsr     first_shown
        move.l  d0,d6                           ; the day drawn
        move.l  chosen,d0
        bsr     date_of
        move.l  d1,month                        ; (the month shown)
        moveq   #0,d7                           ; its cell, 0–41
.cell:  move.l  d7,d0                           ; its place: D4 x, D5 y
        divu.w  #7,d0
        moveq   #0,d5
        move.w  d0,d5
        swap    d0
        moveq   #0,d4
        move.w  d0,d4
        mulu.w  #CELL_W,d4
        add.l   #GRID_X,d4
        mulu.w  #CELL_H,d5
        add.l   #GRID_Y,d5
        tst.w   d0                              ; a Monday: the week's number at the left
        bne.s   .day
        move.l  d6,d0
        bsr     week_of
        lea     line_buf,a1
        bsr     put_num
        lea     line_buf,a0
        moveq   #PAD+4,d1
        move.l  d5,d2
        add.l   #(CELL_H/2)-5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        movem.l d4,-(sp)
        rom     ROM_GFXTEXT
        movem.l (sp)+,d4
        move.l  d7,d0                           ; (its x again)
        divu.w  #7,d0
        swap    d0
        moveq   #0,d4
        move.w  d0,d4
        mulu.w  #CELL_W,d4
        add.l   #GRID_X,d4
.day:   cmp.l   today,d6                        ; today: on the accent
        bne.s   .nottoday
        move.l  d4,d1
        addq.l  #2,d1
        move.l  d5,d2
        addq.l  #2,d2
        moveq   #CELL_W-4,d3
        moveq   #CELL_H-4,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        subq.l  #2,d1
        subq.l  #2,d2
        move.l  d1,d4
        move.l  d2,d5
.nottoday:
        cmp.l   chosen,d6                       ; the one chosen: framed
        bne.s   .notchosen
        movem.l d4-d5,-(sp)
        move.l  d4,d1
        move.l  d5,d2
        moveq   #CELL_W,d3
        moveq   #CELL_H,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        rom     ROM_GFXFRAME
        movem.l (sp)+,d4-d5
.notchosen:
        move.l  d6,d0                           ; its number, in the middle
        bsr     date_of
        move.l  d1,d3                           ; (its month)
        move.l  d2,d0
        lea     line_buf,a1
        bsr     put_num
        moveq   #C_TEXT,d2                      ; its colour: the month's dark, Saturday and Sunday
        move.l  d7,d0                           ; dimmer, the others dim, today white
        divu.w  #7,d0
        swap    d0
        cmp.w   #5,d0
        blo.s   .weekday
        moveq   #C_TEXTDIM,d2
.weekday:
        cmp.l   month,d3
        beq.s   .ours
        moveq   #C_SEPARATOR,d2
.ours:  cmp.l   today,d6
        bne.s   .coloured
        moveq   #C_WHITE,d2
.coloured:
        move.l  d2,d3
        lea     line_buf,a0
        movem.l d3-d5,-(sp)
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        movem.l (sp)+,d3-d5
        move.l  d4,d1
        add.l   #CELL_W/2,d1
        lsr.l   #1,d0
        sub.l   d0,d1
        move.l  d5,d2
        add.l   #(CELL_H/2)-5,d2
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        addq.l  #1,d6
        addq.l  #1,d7
        cmp.l   #42,d7
        blo     .cell
        rts

; At the foot: the day chosen, "Tuesday 15 December 2026 · week 51"
draw_foot:
        move.l  #H-FOOT_H,d2
        moveq   #0,d1
        move.l  #W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     line_buf,a1
        move.l  chosen,d0
        bsr     weekday
        lea     days_long,a0
        lsl.l   #2,d0
        move.l  (a0,d0.l),a0
        bsr     copy_str
        move.b  #' ',(a1)+
        move.l  chosen,d0
        bsr     date_of
        move.l  d0,-(sp)
        move.l  d2,d0
        bsr     put_num
        move.b  #' ',(a1)+
        lea     months,a0
        subq.l  #1,d1
        lsl.l   #2,d1
        move.l  (a0,d1.l),a0
        bsr     copy_str
        move.b  #' ',(a1)+
        move.l  (sp)+,d0
        bsr     put_num
        lea     txt_week,a0
        bsr     copy_str
        move.l  chosen,d0
        bsr     week_of
        bsr     put_num
        lea     line_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  #W,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        move.l  #H-FOOT_H+7,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; ── Pressed, typed, turned ──────────────────────────────────────────────────

; Pressed at D1, D2: <, >, Today, or a day
press:  move.l  d1,d5
        move.l  d2,d6
        cmp.l   #BAR_H,d6
        bge.s   .grid
        moveq   #PAD,d1
        moveq   #8,d2
        moveq   #NAV_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notprev
        moveq   #-1,d0
        bsr     add_months
        bra     redraw
.notprev:
        move.l  #PAD+NAV_W+4,d1
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notnext
        moveq   #1,d0
        bsr     add_months
        bra     redraw
.notnext:
        move.l  #W-PAD-TODAY_W,d1
        moveq   #TODAY_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        bsr     read_today
        move.l  today,chosen
        bra     redraw
.grid:  sub.l   #GRID_X,d5                      ; a day
        bmi     none
        sub.l   #GRID_Y,d6
        bmi     none
        divu.w  #CELL_W,d5
        cmp.w   #7,d5
        bhs     none
        divu.w  #CELL_H,d6
        cmp.w   #6,d6
        bhs     none
        bsr     first_shown
        mulu.w  #7,d6
        add.w   d5,d6
        ext.l   d6
        add.l   d6,d0
        move.l  d0,chosen
        bra     redraw

; The wheel: a month a step
wheel:  move.l  d1,d0
        ext.l   d0
        bsr     add_months
        bra     redraw

; Keys: the arrows a day or a week, Page Up and Down a month, T or Home today
key:    tst.l   d1
        beq.s   .key
        or.b    #$20,d1
        cmp.b   #'t',d1
        bne     none
.today: bsr     read_today
        move.l  today,chosen
        bra     redraw
.key:   cmp.w   #KEY_HOME,d2
        beq.s   .today
        moveq   #-1,d0
        cmp.w   #KEY_LEFT,d2
        beq.s   .days
        moveq   #1,d0
        cmp.w   #KEY_RIGHT,d2
        beq.s   .days
        moveq   #-7,d0
        cmp.w   #KEY_UP,d2
        beq.s   .days
        moveq   #7,d0
        cmp.w   #KEY_DOWN,d2
        beq.s   .days
        moveq   #-1,d0
        cmp.w   #KEY_PAGEUP,d2
        beq.s   .months
        moveq   #1,d0
        cmp.w   #KEY_PAGEDOWN,d2
        bne     none
.months:
        bsr     add_months
        bra     redraw
.days:  bsr     add_days
        bra     redraw

; ── Small things ────────────────────────────────────────────────────────────

; The number D0 (unsigned) at A1, A1 after it
put_num:
        movem.l d0-d2/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        tst.l   d0
        bne.s   .digit
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        movem.l (sp)+,d0-d2/a0
        rts

; The text A0 into A1, A1 left at its 0
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

        data

months: dc.l    mon1,mon2,mon3,mon4,mon5,mon6,mon7,mon8,mon9,mon10,mon11,mon12
days_long:
        dc.l    wd1,wd2,wd3,wd4,wd5,wd6,wd7
mon1:   dc.b    "January",0
mon2:   dc.b    "February",0
mon3:   dc.b    "March",0
mon4:   dc.b    "April",0
mon5:   dc.b    "May",0
mon6:   dc.b    "June",0
mon7:   dc.b    "July",0
mon8:   dc.b    "August",0
mon9:   dc.b    "September",0
mon10:  dc.b    "October",0
mon11:  dc.b    "November",0
mon12:  dc.b    "December",0
wd1:    dc.b    "Monday",0
wd2:    dc.b    "Tuesday",0
wd3:    dc.b    "Wednesday",0
wd4:    dc.b    "Thursday",0
wd5:    dc.b    "Friday",0
wd6:    dc.b    "Saturday",0
wd7:    dc.b    "Sunday",0
        even
days_short:                                     ; four bytes each
        dc.b    "Mon",0,"Tue",0,"Wed",0,"Thu",0,"Fri",0,"Sat",0,"Sun",0
title:          dc.b    "Calendar",0
txt_prev:       dc.b    "<",0
txt_next:       dc.b    ">",0
txt_today:      dc.b    "Today",0
txt_wk:         dc.b    "Wk",0
txt_week:       dc.b    "  -  week ",0
        even
icon_pic:       incbin  "calendar_icon.bin"

        bss

today:          ds.l    1                       ; days since 1970-01-01
chosen:         ds.l    1
month:          ds.l    1                       ; (the month shown, while it is drawn)
ticks:          ds.w    1
date_buf:       ds.b    8
num_buf:        ds.b    16
line_buf:       ds.b    64
        even
