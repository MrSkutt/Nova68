; Calendar: a month at a time, today marked, an app (see the manual's Apps).
;
; The month's days in weeks from Monday, each week's number (ISO 8601) at its left, today on the
; accent, the day chosen framed, Saturdays and Sundays a little dimmer, the days of the months
; before and after dim. < and > go a month back and on, Today back to today; a click chooses a
; day (one of another month goes there). Left and Right a day, Up and Down a week, Page Up and
; Page Down a month, T today. At the foot the day chosen: its weekday, date and week. At
; midnight today moves on by itself.
;
; Events: /system/Calendar.cal, a line each, "2026-12-24 Christmas Eve", or "12-24 Christmas Eve" for
; every year (other lines kept as they are). A day with events has a dot; at the right the day
; chosen's, with To Do's unticked tasks that have a date in them ("- [ ] Pay rent 2027-01-01").
; Add (or Return in the field) adds what is typed on the day chosen (Yearly: every year), Remove
; or Backspace the event chosen (To Do's are ticked in To Do). The file is read again each minute.
; The right button (or Ctrl+click) on a day chooses it and has a menu: New Event (the field, to
; type it in) and Go to Today; on an event, Remove.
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
CAL_W           equ     (GRID_X+(7*CELL_W)+PAD)  ; the month …
PANEL_W         equ     232                     ; … and the day's events beside it
PANEL_X         equ     CAL_W
W               equ     (CAL_W+PANEL_W)
ROW_H           equ     18
ROWS            equ     8
LIST_Y          equ     (BAR_H+4)
FIELD_Y         equ     (LIST_Y+(ROWS*ROW_H)+6)
ADD_W           equ     50
REMOVE_W        equ     66
E_MAX           equ     1024                    ; the events: each …
E_SIZE          equ     512
E_YEAR          equ     0                       ; W  its year, 0 every year
E_MONTH         equ     2                       ; B
E_DAY           equ     3                       ; B
E_KIND          equ     4                       ; B  0 an event, 1 To Do's, 2 a line kept as it is
E_TEXT          equ     6                       ; its text (UTF-8, ending with 0)
TEXT_MAX        equ     (E_SIZE-E_TEXT-1)
FBUF_MAX        equ     $40000                  ; a file read: less than 256 KB
H               equ     (GRID_Y+(6*CELL_H)+FOOT_H+4)
NAV_W           equ     28
TODAY_W         equ     60

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_ONACCENT      equ     255                     ; text on the accent: white in every look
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
        dc.l    types                           ; (Calendar.cal opens it)
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_RIGHT|APPK_TOOLS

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
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: today, chosen
open:   bsr     move_old
        bsr     read_today
        move.l  today,chosen
        move.w  #-1,sel
        clr.w   focus
        clr.b   field
        bsr     load_events
        bra     none

; The lists that were at the drive's top before 0.8 moved into /system (there, they are not
; thrown away by mistake); one already there kept as it is
move_old:
        movem.l d0,-(sp)
        move.l  #txt_oldtodo,HOST+HOST_ARG0
        move.l  #txt_todofile,HOST+HOST_ARG1
        move.l  #HOST_RENAME,HOST+HOST_CMD
        move.l  #txt_oldcal,HOST+HOST_ARG0
        move.l  #txt_calfile,HOST+HOST_ARG1
        move.l  #HOST_RENAME,HOST+HOST_CMD
        movem.l (sp)+,d0
        rts

; Calendar.cal given to it: read again
file:   bsr     load_events
        bra     redraw

; Each frame: a minute on, today asked again (at midnight it moves on)
tick:   addq.w  #1,ticks
        cmp.w   #3600,ticks
        blo     none
        clr.w   ticks
        bsr     load_events                     ; (To Do's changes too)
        move.l  today,d7
        bsr     read_today
        cmp.l   today,d7
        beq     redraw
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
        bsr     draw_panel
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
        move.l  #CAL_W-PAD-TODAY_W,d1           ; Today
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
        move.l  #CAL_W,d1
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
        move.l  #C_ONACCENT,d2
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
        move.l  d6,d0                           ; events: a dot under its number
        bsr     day_events
        tst.w   n_shown
        beq.s   .nodot
        move.l  d7,d0
        divu.w  #7,d0
        moveq   #0,d1
        move.w  d0,d1
        swap    d0
        and.l   #$FFFF,d0
        mulu.w  #CELL_W,d0
        add.l   #GRID_X+(CELL_W/2)-2,d0
        mulu.w  #CELL_H,d1
        add.l   #GRID_Y+CELL_H-8,d1
        exg     d0,d1
        exg     d1,d2
        move.l  d2,d1
        move.l  d0,d2
        moveq   #4,d3
        moveq   #3,d4
        moveq   #C_ACCENT,d5
        cmp.l   today,d6
        bne.s   .dot
        move.l  #C_ONACCENT,d5
.dot:   rom     ROM_GFXFILL
.nodot: addq.l  #1,d6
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

; Pressed at D1, D2 (D5, D6 too): <, >, Today, or a day
press:  move.l  d1,d5
        move.l  d2,d6
        btst    #5,d3                           ; the right button (MOD_RIGHT): its menu
        bne     right_press
        cmp.l   #PANEL_X,d5
        bhs     press_panel
        clr.w   focus                           ; (the field's cursor gone)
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
        move.l  #CAL_W-PAD-TODAY_W,d1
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

; The right button (or Ctrl+click): on a day, it chosen and its menu (New Event, Today); on an
; event, it chosen and Remove
right_press:
        cmp.l   #PANEL_X,d5
        bhs.s   .panel
        lea     popup_day,a0
        cmp.l   #GRID_Y,d6                      ; (above the days: the menu as it is)
        blt.s   .popup
        bclr    #5,d3
        bsr     press                           ; (as a click: the day chosen)
        lea     popup_day,a0
        bra.s   .popup
.panel: move.l  d6,d0                           ; an event's row
        sub.l   #LIST_Y,d0
        bmi     none
        divu.w  #ROW_H,d0
        cmp.w   #ROWS,d0
        bhs     none
        move.w  d0,d7
        move.l  chosen,d0
        bsr     day_events
        cmp.w   n_shown,d7
        bhs     none
        move.w  d7,sel
        lea     popup_event,a0
.popup: move.l  #APP_POPUP|APP_REDRAW,d0
        rts

; An item of its menu chosen (D1)
menu_chosen:
        cmp.w   #M_REMOVE,d1
        beq     remove_event
        cmp.w   #M_TODAY,d1
        bne.s   .nottoday
        bsr     read_today
        move.l  today,chosen
        bra     redraw
.nottoday:
        cmp.w   #M_NEW,d1                       ; New Event: the field, empty, to type in
        bne     none
        clr.b   field
        move.w  #1,focus
        bra     redraw

; The wheel: a month a step
wheel:  move.l  d1,d0
        ext.l   d0
        bsr     add_months
        bra     redraw

; Keys: the arrows a day or a week, Page Up and Down a month, T or Home today
key:    tst.w   focus                           ; typing in the field: its keys (Up and Down, Page Up
        beq.s   .normal                         ; and Down still the days')
        tst.l   d1
        bne     key_field
        cmp.w   #KEY_UP,d2
        beq.s   .key
        cmp.w   #KEY_DOWN,d2
        beq.s   .key
        cmp.w   #KEY_PAGEUP,d2
        beq.s   .key
        cmp.w   #KEY_PAGEDOWN,d2
        beq.s   .key
        bra     key_field
.normal:
        tst.l   d1
        bne.s   .char
        cmp.w   #KEY_BACKSPACE,d2               ; Backspace, Delete: the event chosen removed
        beq     remove_event
        cmp.w   #KEY_DELETE,d2
        beq     remove_event
        bra.s   .key
.char:  btst    #3,d3                           ; (Cmd: not typed)
        bne     none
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

; ── Events ──────────────────────────────────────────────────────────────────

; Read: /system/Calendar.cal's lines, then /system/To Do.todo's unticked tasks with a date in them
load_events:
        movem.l d0-d7/a0-a4,-(sp)
        clr.w   n_events
        clr.w   cut
        lea     txt_calfile,a0
        lea     fbuf,a1
        move.l  #FBUF_MAX-1,d1
        rom     ROM_LOAD
        cmp.l   #FBUF_MAX-1,d0                  ; (as much as there is room for: perhaps more)
        blt.s   .whole
        move.w  #1,cut
.whole: tst.l   d0
        bpl.s   .read
        cmp.l   #-1,d0                          ; (none yet; one that cannot be read is not written over)
        beq.s   .todo
        move.w  #1,cut
        bra.s   .todo
.read:  lea     fbuf,a2
        clr.b   (a2,d0.l)
        moveq   #0,d7                           ; (Calendar.cal's)
        bsr     read_lines
.todo:  lea     txt_todofile,a0
        lea     fbuf,a1
        move.l  #FBUF_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .done
        lea     fbuf,a2
        clr.b   (a2,d0.l)
        moveq   #1,d7                           ; (To Do's)
        bsr     read_lines
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The text at A2 a line at a time (D7: 0 Calendar.cal's, 1 To Do's) into the events
read_lines:
.line:  tst.b   (a2)
        beq.s   .done
        move.l  a2,a3                           ; the line: A3 …
.end:   move.b  (a2),d0
        beq.s   .ends
        cmp.b   #10,d0
        beq.s   .ends
        addq.l  #1,a2
        bra.s   .end
.ends:  move.b  (a2),d6                         ; … ending at A2 (a 0 there for now)
        clr.b   (a2)
        cmp.l   a3,a2                           ; (a CR before it gone)
        beq.s   .one
        cmp.b   #13,-1(a2)
        bne.s   .one
        clr.b   -1(a2)
.one:   movem.l d6-d7/a2,-(sp)
        tst.w   d7
        bne.s   .task
        bsr     cal_line
        bra.s   .next
.task:  bsr     todo_line
.next:  movem.l (sp)+,d6-d7/a2
        move.b  d6,(a2)
        beq.s   .done
        addq.l  #1,a2
        bra.s   .line
.done:  rts

; Calendar.cal's line A3: a date and its text, or a line kept as it is
cal_line:
        tst.b   (a3)
        beq.s   .done                           ; (an empty one: not kept)
        bsr     new_event                       ; → A4
        beq.s   .full
        move.l  a3,a0
        bsr     parse_date
        bmi.s   .other
        move.w  d0,E_YEAR(a4)
        move.b  d1,E_MONTH(a4)
        move.b  d2,E_DAY(a4)
        clr.b   E_KIND(a4)
.space: cmp.b   #' ',(a0)
        beq.s   .skip
        cmp.b   #9,(a0)
        bne.s   .text
.skip:  addq.l  #1,a0
        bra.s   .space
.other: move.l  a3,a0
        move.b  #2,E_KIND(a4)
.text:  lea     E_TEXT(a4),a1
        bsr     copy_text
        tst.w   d0                              ; (cut: more in the file than here)
        beq.s   .whole
        move.w  #1,cut
.whole: addq.w  #1,n_events
.done:  rts
.full:  move.w  #1,cut
        rts

; To Do's line A3: an unticked task ("- [ ] …") with a date (YYYY-MM-DD) in it
todo_line:
        move.l  a3,a0
.lead:  cmp.b   #' ',(a0)
        bne.s   .dash
        addq.l  #1,a0
        bra.s   .lead
.dash:  lea     txt_task,a1
.match: move.b  (a1)+,d0
        beq.s   .task
        cmp.b   (a0)+,d0
        bne.s   .done
        bra.s   .match
.task:  move.l  a0,a3                           ; (its text)
.find:  tst.b   (a0)
        beq.s   .done
        move.l  a0,-(sp)
        bsr     parse_date
        move.l  (sp)+,a1
        bmi.s   .on
        tst.w   d0                              ; (a year in it)
        beq.s   .on
        cmp.l   a3,a1                           ; (not after a digit)
        beq.s   .found
        move.b  -1(a1),d3
        cmp.b   #'0',d3
        blo.s   .found
        cmp.b   #'9',d3
        bls.s   .on
.found: bsr     new_event
        beq.s   .done
        move.w  d0,E_YEAR(a4)
        move.b  d1,E_MONTH(a4)
        move.b  d2,E_DAY(a4)
        move.b  #1,E_KIND(a4)
        move.l  a3,a0
        lea     E_TEXT(a4),a1
        bsr     copy_text
        addq.w  #1,n_events
        rts
.on:    lea     1(a1),a0
        bra.s   .find
.done:  rts

; → A4: the next event's room, Z set when they are all used
new_event:
        move.l  d3,-(sp)                        ; (D0–D2 kept: a date in them)
        moveq   #0,d3
        move.w  n_events,d3
        cmp.w   #E_MAX,d3
        bhs.s   .full
        mulu.w  #E_SIZE,d3
        lea     events,a4
        add.l   d3,a4
        movem.l (sp)+,d3
        andi.b  #$FB,ccr                        ; (Z clear)
        rts
.full:  movem.l (sp)+,d3
        ori.b   #4,ccr                          ; (Z set)
        rts

; A date at A0: "YYYY-MM-DD" (D0 its year) or "MM-DD" (D0 0: every year) → D1 month, D2 day,
; A0 after it, N set when there is none (a space, a tab or the end must follow it)
parse_date:
        movem.l d3-d4/a1,-(sp)
        move.l  a0,a1
        bsr     digits                          ; → D0, D3 how many
        cmp.b   #'-',(a0)
        bne.s   .none
        addq.l  #1,a0
        moveq   #0,d4                           ; (the year)
        cmp.w   #4,d3
        bne.s   .md
        move.l  d0,d4
        bsr     digits
        cmp.w   #2,d3
        bne.s   .none
        cmp.b   #'-',(a0)
        bne.s   .none
        addq.l  #1,a0
        bra.s   .month
.md:    cmp.w   #2,d3
        bne.s   .none
.month: move.l  d0,d1
        bsr     digits
        cmp.w   #2,d3
        bne.s   .none
        move.l  d0,d2
        move.b  (a0),d0                         ; (what follows it)
        beq.s   .ok
        cmp.b   #' ',d0
        beq.s   .ok
        cmp.b   #9,d0
        bne.s   .none
.ok:    tst.l   d1
        beq.s   .none
        cmp.l   #12,d1
        bhi.s   .none
        tst.l   d2
        beq.s   .none
        cmp.l   #31,d2
        bhi.s   .none
        move.l  d4,d0
        movem.l (sp)+,d3-d4/a1
        tst.l   d0                              ; (N clear)
        rts
.none:  move.l  a1,a0
        moveq   #-1,d0
        movem.l (sp)+,d3-d4/a1
        rts

; The digits at A0 → D0 their number, D3 how many, A0 after them (D2 taken)
digits: moveq   #0,d0                           ; (D2 used: the year is in D4)
        moveq   #0,d3
.digit: moveq   #0,d2
        move.b  (a0),d2
        sub.b   #'0',d2
        cmp.b   #9,d2
        bhi.s   .done
        mulu.w  #10,d0
        add.l   d2,d0
        addq.l  #1,a0
        addq.w  #1,d3
        cmp.w   #4,d3
        bls.s   .digit
.done:  rts

; The text A0 into A1, TEXT_MAX bytes at most (not a character cut), ending with 0 → D0.w ≠ 0 if it
; was cut
copy_text:
        move.w  #TEXT_MAX,d0
.byte:  move.b  (a0)+,(a1)+
        dbeq    d0,.byte
        beq.s   .whole
.cut:   move.b  -(a1),d0                        ; (full: back to a character's start, it left out)
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .cut
        clr.b   (a1)
        moveq   #1,d0
        rts
.whole: moveq   #0,d0
        rts

; Written: Calendar.cal's events and lines, as they are now
save_events:
        movem.l d0-d3/a0-a4,-(sp)
        tst.w   cut                             ; (not all of the file here: it stays as it is)
        bne     .fail
        lea     fbuf,a1
        lea     events,a4
        move.w  n_events,d3
        bra.s   .next
.each:  cmp.b   #1,E_KIND(a4)                   ; (To Do's: To Do's own)
        beq.s   .on
        cmp.b   #2,E_KIND(a4)
        beq.s   .text
        moveq   #0,d0
        move.w  E_YEAR(a4),d0
        beq.s   .md
        bsr     put_num
        move.b  #'-',(a1)+
.md:    moveq   #0,d0
        move.b  E_MONTH(a4),d0
        bsr     put_two
        move.b  #'-',(a1)+
        move.b  E_DAY(a4),d0
        bsr     put_two
        move.b  #' ',(a1)+
.text:  lea     E_TEXT(a4),a0
        bsr     copy_str
        move.b  #10,(a1)+
.on:    lea     E_SIZE(a4),a4
.next:  dbf     d3,.each
        move.l  a1,d2
        sub.l   #fbuf,d2
        lea     txt_calfile,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        lea     fbuf,a0
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d1
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   d2,d1
        bne.s   .fail
        clr.w   unsaved
        bra.s   .done
.fail:  move.w  #1,unsaved
        bsr     beep
        bsr     load_events                     ; (what is on the drive: what was changed is not)
.done:  movem.l (sp)+,d0-d3/a0-a4
        rts

; A low, soft tone: not done
beep:   movem.l d0/a0,-(sp)
        lea     AUD+(31*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  #64<<16,AUD_PITCH(a0)
        move.l  #30<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #180<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #60<<16,AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

; D0 (0–99) as two digits at A1
put_two:
        and.l   #$FF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        rts

; Day D0's events → shown (their numbers), n_shown
day_events:
        movem.l d0-d7/a0-a1/a4,-(sp)
        bsr     date_of                         ; → D0 year, D1 month, D2 day
        clr.w   n_shown
        lea     events,a4
        lea     shown,a1
        moveq   #0,d7
.each:  cmp.w   n_events,d7
        bhs.s   .done
        cmp.b   #2,E_KIND(a4)
        beq.s   .on
        cmp.b   E_MONTH(a4),d1
        bne.s   .on
        cmp.b   E_DAY(a4),d2
        bne.s   .on
        move.w  E_YEAR(a4),d3
        beq.s   .yes
        cmp.w   d0,d3
        bne.s   .on
.yes:   move.w  d7,(a1)+
        addq.w  #1,n_shown
.on:    lea     E_SIZE(a4),a4
        addq.w  #1,d7
        bra.s   .each
.done:  movem.l (sp)+,d0-d7/a0-a1/a4
        rts

; → A4: event D0
event_ptr:
        and.l   #$FFFF,d0
        mulu.w  #E_SIZE,d0
        lea     events,a4
        add.l   d0,a4
        rts

; What is typed: on the day chosen (Yearly: every year), saved
add_event:
        tst.b   field
        beq.s   .focus
        bsr     new_event
        beq     none
        move.l  chosen,d0
        bsr     date_of
        tst.w   yearly
        beq.s   .year
        moveq   #0,d0
.year:  move.w  d0,E_YEAR(a4)
        move.b  d1,E_MONTH(a4)
        move.b  d2,E_DAY(a4)
        clr.b   E_KIND(a4)
        lea     field,a0
        lea     E_TEXT(a4),a1
        bsr     copy_text
        addq.w  #1,n_events
        bsr     save_events
        tst.w   unsaved                         ; (what was typed is kept, to be tried again)
        bne     redraw
        clr.b   field
        move.w  #1,focus
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.focus: move.w  #1,focus
        bra     redraw

; The event chosen removed, saved (To Do's are To Do's)
remove_event:
        move.w  sel,d0
        bmi     none
        move.l  chosen,d0
        bsr     day_events
        move.w  sel,d0
        cmp.w   n_shown,d0
        bhs     none
        lea     shown,a0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        move.w  d0,d7
        bsr     event_ptr
        cmp.b   #1,E_KIND(a4)
        beq     none
        move.w  n_events,d6                     ; those after it down one
        subq.w  #1,d6
        sub.w   d7,d6
        mulu.w  #E_SIZE/4,d6                    ; (more than a word holds)
        bra.s   .next
.move:  move.l  E_SIZE(a4),(a4)+
.next:  subq.l  #1,d6
        bpl.s   .move
        subq.w  #1,n_events
        move.w  #-1,sel
        bsr     save_events
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; The day's events at the right: Add, Remove, Yearly over them, the field under them
draw_panel:
        move.l  #PANEL_X,d1                     ; a line between
        moveq   #0,d2
        moveq   #1,d3
        move.l  #H-FOOT_H,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        move.l  #PANEL_X+PAD,d1
        moveq   #8,d2
        moveq   #ADD_W,d3
        moveq   #22,d4
        moveq   #0,d5
        lea     txt_add,a0
        rom     ROM_GUIBUTTON
        move.l  #PANEL_X+PAD+ADD_W+6,d1
        moveq   #REMOVE_W,d3
        lea     txt_remove,a0
        rom     ROM_GUIBUTTON
        move.l  #PANEL_X+PAD+ADD_W+REMOVE_W+14,d1
        moveq   #13,d2                          ; (its box, 12 high, level with the buttons' middles)
        moveq   #0,d5
        move.w  yearly,d5
        lea     txt_yearly,a0
        rom     ROM_GUICHECKBOX
        move.l  chosen,d0                       ; (another day: none chosen)
        cmp.l   sel_day,d0
        beq.s   .same
        move.l  d0,sel_day
        move.w  #-1,sel
        clr.w   unsaved
.same:  bsr     day_events
        tst.w   n_shown
        bne.s   .rows
        lea     txt_nothing,a0
        move.l  #PANEL_X+PAD+4,d1
        moveq   #LIST_Y+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra     .field
.rows:  moveq   #0,d7
.row:   cmp.w   n_shown,d7
        bhs     .field
        cmp.w   #ROWS,d7
        bhs     .field
        lea     shown,a0
        move.w  d7,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        bsr     event_ptr
        lea     line_buf,a1
        cmp.b   #1,E_KIND(a4)
        bne.s   .own
        lea     txt_todo,a0
        bsr     copy_str
.own:   tst.w   E_YEAR(a4)
        bne.s   .once
        lea     txt_every,a0
        bsr     copy_str
.once:  lea     E_TEXT(a4),a0
        bsr     copy_str
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #PANEL_X+PAD,d1
        move.l  d7,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y,d2
        move.l  #PANEL_W-(2*PAD),d3
        moveq   #ROW_H,d4
        moveq   #0,d5
        cmp.w   sel,d7
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUILISTROW
        addq.w  #1,d7
        bra     .row
.field: lea     field,a0
        bsr     letters                         ; (the cursor no further than its end)
        move.l  fcur,d5
        cmp.l   d0,d5
        bls.s   .infield
        move.l  d0,d5
.infield:
        tst.w   focus
        bne.s   .cursor
        moveq   #-1,d5
.cursor:
        move.l  #PANEL_X+PAD,d1
        move.l  #FIELD_Y,d2
        move.l  #PANEL_W-(2*PAD),d3
        moveq   #22,d4
        rom     ROM_GUIFIELD
        tst.w   unsaved                         ; what is wrong, under it
        beq.s   .saved
        lea     txt_unsaved,a0
        tst.w   cut
        beq.s   .wrong
        lea     txt_cut,a0
.wrong: move.l  #PANEL_X+PAD+2,d1
        move.l  #FIELD_Y+26,d2
        moveq   #C_RED,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.saved: tst.w   focus
        bne.s   .done
        tst.b   field
        bne.s   .done
        lea     txt_hint,a0                     ; (empty: what it is for)
        move.l  #PANEL_X+PAD+6,d1
        move.l  #FIELD_Y+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; Pressed at the right: Add, Remove, Yearly, an event, the field
press_panel:
        move.l  #PANEL_X+PAD,d1
        moveq   #8,d2
        moveq   #ADD_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     add_event
        move.l  #PANEL_X+PAD+ADD_W+6,d1
        moveq   #REMOVE_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     remove_event
        move.l  #PANEL_X+PAD+ADD_W+REMOVE_W+14,d1
        moveq   #80,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notyearly
        eor.w   #1,yearly
        bra     redraw
.notyearly:
        move.l  #PANEL_X+PAD,d1
        move.l  #FIELD_Y,d2
        move.l  #PANEL_W-(2*PAD),d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notfield
        lea     field,a0                        ; its cursor where it is pressed
        move.l  d5,d2
        move.l  fcur,d5
        tst.w   focus
        bne.s   .shown
        moveq   #-1,d5                          ; (drawn without it: from its start)
.shown: rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        move.w  #1,focus
        bra     redraw
.notfield:
        clr.w   focus
        move.l  d6,d0                           ; an event's row
        sub.l   #LIST_Y,d0
        bmi     redraw
        divu.w  #ROW_H,d0
        cmp.w   #ROWS,d0
        bhs     redraw
        move.w  d0,d7
        move.l  chosen,d0
        bsr     day_events
        cmp.w   n_shown,d7
        bhs     redraw
        move.w  d7,sel
        bra     redraw

; Typed in the field: a character, Backspace, Return adds, Esc leaves it
key_field:
        tst.l   d1                              ; Return adds it, Esc leaves it
        bne.s   .field
        cmp.w   #KEY_RETURN,d2
        beq     add_event
        cmp.w   #KEY_ENTER,d2
        beq     add_event
        cmp.w   #KEY_ESC,d2
        bne.s   .field
        clr.b   field
        clr.w   focus
        bra     redraw
.field: lea     field,a0                        ; the rest the field's (the ROM's): letters at the
        move.l  #TEXT_MAX,d4                    ; cursor, the arrows, Backspace, Delete, Cmd+C, X, V
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        and.l   #$FFFF,d0
        move.l  d0,fcur
        bra     redraw

; → D0: the bytes of the text A0
length: moveq   #-1,d0
.byte:  addq.l  #1,d0
        tst.b   (a0,d0.l)
        bne.s   .byte
        rts

; → D0: the letters (not bytes) of the UTF-8 text A0
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .byte
        addq.l  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; The character D0 as UTF-8 at A1, A1 after it
utf8:   cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a1)+
        rts
.two:   movem.l d0-d1,-(sp)
        cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a1)+
        bra.s   .last
.three: move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        or.b    #$E0,d1
        move.b  d1,(a1)+
        move.l  d0,d1
        lsr.l   #6,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a1)+
.last:  and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
        movem.l (sp)+,d0-d1
        rts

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
; Its menus at the pointer (APP_POPUP)
M_NEW           equ     1
M_TODAY         equ     2
M_REMOVE        equ     3
        even
popup_day:
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    0
        dc.l    0
        dc.w    M_TODAY
        dc.l    txt_m_today
        dc.w    -1
popup_event:
        dc.w    M_REMOVE
        dc.l    txt_m_remove
        dc.w    -1
txt_m_new:      dc.b    "New Event",0
txt_m_today:    dc.b    "Go to Today",0
txt_m_remove:   dc.b    "Remove",0
title:          dc.b    "Calendar",0
types:          dc.b    "cal",0,0
txt_calfile:    dc.b    "/system/Calendar.cal",0
txt_todofile:   dc.b    "/system/To Do.todo",0
txt_oldcal:     dc.b    "/Calendar.cal",0
txt_oldtodo:    dc.b    "/To Do.todo",0
txt_task:       dc.b    "- [ ] ",0
txt_unsaved:    dc.b    "Not saved: is the drive full?",0
txt_cut:        dc.b    "Calendar.cal is too long",0
txt_add:        dc.b    "Add",0
txt_remove:     dc.b    "Remove",0
txt_yearly:     dc.b    "Yearly",0
txt_nothing:    dc.b    "Nothing on this day",0
txt_hint:       dc.b    "A new event ...",0
txt_todo:       dc.b    "To Do: ",0
txt_every:      dc.b    "Every year: ",0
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
line_buf:       ds.b    E_SIZE+64
n_events:       ds.w    1                       ; the events …
n_shown:        ds.w    1                       ; … the day's (their numbers in shown) …
sel:            ds.w    1                       ; … the one chosen of them (−1 none) …
sel_day:        ds.l    1                       ; … on this day
focus:          ds.w    1                       ; typing in the field
yearly:         ds.w    1                       ; Add: every year
field:          ds.b    TEXT_MAX+8
        even
fcur:           ds.l    1                       ; its cursor: before its letter fcur
        even
shown:          ds.w    E_MAX
cut:            ds.w    1                       ; Calendar.cal is not all here: not to be saved
unsaved:        ds.w    1                       ; what was changed last could not be
events:         ds.b    E_MAX*E_SIZE
fbuf:           ds.b    (E_MAX*E_SIZE)+(E_MAX*16)       ; (as much as is read, or written)
        even
