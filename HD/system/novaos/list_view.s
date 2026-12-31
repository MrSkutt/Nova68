; ════════════════════════════════════════════════════════════════════════
; A folder as a list: a small icon, the name, the size and when it changed
; ════════════════════════════════════════════════════════════════════════

; A list's columns for window A3, whose contents' box is at D0 and D2 wide: the date from the right (as wide
; as a date is in the look's letters: a look with wider ones had its end cut off), the size before it
list_columns:
        movem.l d0/d3-d4/a0,-(sp)
        move.w  d0,list_x
        move.w  d2,list_w
        lea     txt_date_room,a0
        moveq   #0,d3
        bsr     text_width
        move.w  d0,d4
        lea     txt_size_room,a0
        bsr     text_width
        add.w   #18,d0
        move.w  d0,list_room
        neg.w   d4
        add.w   list_x,d4
        add.w   list_w,d4
        subq.w  #8,d4
        move.w  d4,list_date
        sub.w   #14,d4
        move.w  d4,list_size
        movem.l (sp)+,d0/d3-d4/a0
        rts

; Row D7 of window A3's list drawn with its top at D1 (cell_place's), in the columns list_columns set
draw_row:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  W_ENT(a3),a2
        move.w  d7,d2
        mulu.w  #ENTRY,d2
        add.l   d2,a2
        move.w  d1,d6                           ; the row's top
        ; its background: chosen on the accent, every other a little grey
        moveq   #-1,d4
        bsr     is_chosen                       
        bne.s   .stripe
        moveq   #C_ACCENT,d4
        bra.s   .fill
.stripe:
        bsr     is_drop                         ; where a dragged icon would go: lit
        bne.s   .stripe2
        moveq   #C_ACCENTLIGHT,d4
        bra.s   .fill
.stripe2:
        btst    #0,d7
        beq.s   .bg
        moveq   #C_STRIPE,d4
.fill:  move.w  list_x,d0
        move.w  list_w,d2
        move.w  d6,d1
        moveq   #LIST_ROW,d3
        bsr     fill_rect
.bg:    move.w  list_x,d0
        addq.w  #6,d0                           ; its icon, small
        move.w  d6,d1
        addq.w  #1,d1
        movem.l d0-d1,-(sp)
        lea     8(a2),a0
        lea     W_PATH(a3),a1
        bsr     file_icon_small
        movem.l (sp)+,d0-d1
        moveq   #16,d2
        moveq   #16,d3
        bsr     draw_pic
        moveq   #C_TEXT,d5                      ; the colours: white on the accent
        moveq   #C_TEXTDIM,d4
        bsr     is_cut                          ; cut, not yet pasted: faded, dim
        bne.s   .uncut
        bsr     fade_rect
        moveq   #C_TEXTDIM,d5
.uncut: bsr     is_chosen
        bne.s   .colours
        move.l  #C_ONACCENT,d5
        move.l  #C_ONACCENT,d4
.colours:
        bsr     editing                         ; its name being edited: in a box instead
        bne.s   .plainname
        move.w  list_x,d0
        add.w   #28,d0
        move.w  d6,d1
        addq.w  #4,d1
        moveq   #0,d2
        bsr     draw_edit
        bra.s   .sizecol
.plainname:
        lea     8(a2),a0                        ; the name, without a folder's /
        lea     title_buf,a1
.nm:    move.b  (a0)+,(a1)+
        bne.s   .nm
        cmp.b   #'/',-2(a1)
        bne.s   .slash
        clr.b   -2(a1)
.slash: lea     title_buf,a0
        lea     line_buf,a1
        move.w  list_size,d0
        move.w  list_x,d1
        sub.w   d1,d0
        sub.w   #28,d0                          ; (after its icon, up to the sizes)
        sub.w   list_room,d0
        moveq   #0,d3
        bsr     fit_text
        lea     line_buf,a0
        move.w  list_x,d0
        add.w   #28,d0
        move.w  d6,d1
        addq.w  #4,d1
        move.w  d5,d2
        bsr     draw_text
.sizecol:
        lea     line_buf,a1                     ; the size, right-aligned
        move.l  (a2),d0
        bsr     format_size
        lea     line_buf,a0
        bsr     text_width
        neg.w   d0
        add.w   list_size,d0
        move.w  d6,d1
        addq.w  #4,d1
        move.w  d4,d2
        bsr     draw_text
        lea     line_buf,a1                     ; when it changed
        move.l  4(a2),d0
        bsr     format_date
        lea     line_buf,a0
        move.w  list_date,d0
        move.w  d6,d1
        addq.w  #4,d1
        bsr     draw_text
        movem.l (sp)+,d0-d7/a0-a2
        rts


render_list:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     content_box
        movem.w d0-d3,-(sp)
        move.w  #1,W_COLS(a3)
        moveq   #0,d6
        move.w  W_COUNT(a3),d6
        mulu.w  #LIST_ROW,d6
        add.w   #LIST_HEAD+4,d6
        move.l  d6,W_CONTENT(a3)
        bsr     clamp_scroll
        bsr     list_columns
        ; the rows, under the header
        move.w  d1,d4
        add.w   #LIST_HEAD,d4
        add.w   d0,d2
        add.w   d1,d3
        move.w  d4,d1
        bsr     set_clip
        moveq   #0,d7
.row:   cmp.w   W_COUNT(a3),d7
        bhs     .header
        bsr     cell_place                      ; → D0, D1
        cmp.w   clip_y1,d1
        bge     .header
        move.w  d1,d5
        add.w   #LIST_ROW,d5
        cmp.w   clip_y0,d5
        ble     .nextr
        bsr     draw_row
.nextr: addq.w  #1,d7
        bra     .row
        ; the header, over the rows
.header:
        movem.w (sp),d0-d3
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        movem.w (sp),d0-d2
        moveq   #LIST_HEAD-1,d3
        moveq   #C_TITLEOFF,d4
        bsr     fill_rect
        add.w   d3,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        movem.w (sp),d0-d1
        addq.w  #4,d1
        add.w   #28,d0
        lea     txt_h_name,a0
        moveq   #SORT_NAME,d3
        bsr     .head
        bsr     draw_text
        bsr     .arrow
        lea     txt_h_size,a0
        moveq   #SORT_SIZE,d3
        bsr     .head
        bsr     text_width
        neg.w   d0
        add.w   list_size,d0
        bsr     draw_text
        bsr     .arrow
        lea     txt_h_date,a0
        move.w  list_date,d0
        moveq   #SORT_DATE,d3
        bsr     .head
        bsr     draw_text
        bsr     .arrow
        addq.l  #8,sp
        bsr     scroll_bar
        movem.l (sp)+,d0-d7/a0-a2
        rts
; The header's column D3 (SORT_…): dark and bold when the folder is in its order → D2 its colour,
; D3 its style
.head:  move.w  d3,d2
        moveq   #3,d3
        and.w   W_SORT(a3),d3
        cmp.w   d3,d2
        bne.s   .dim
        moveq   #C_TEXT,d2
        moveq   #1,d3
        rts
.dim:   moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        rts
; After the header's text (D0, D1, D3 its style): if it is the column, an arrow: up when the least
; (A, the smallest, the oldest) is at the top, down when the most is
.arrow: tst.w   d3
        beq.s   .noarrow
        movem.l d0-d5,-(sp)
        moveq   #0,d5                           ; down: by size, by date …
        move.w  W_SORT(a3),d2
        and.w   #3,d2
        bne.s   .way
        moveq   #1,d5                           ; … up: by name
.way:   btst    #2,W_SORT+1(a3)                 ; (the other way round)
        beq.s   .rows
        eor.w   #1,d5
.rows:  addq.w  #5,d0
        addq.w  #3,d1
        moveq   #7,d2                           ; its rows: 7, 5, 3, 1 wide (down), or 1, 3, 5, 7 (up)
        moveq   #1,d3
        moveq   #C_TEXT,d4
        tst.w   d5
        beq.s   .tri
        addq.w  #3,d0                           ; (up: its point at the top)
        moveq   #1,d2
.tri:   bsr     fill_rect
        addq.w  #1,d1
        tst.w   d5
        bne.s   .wider
        addq.w  #1,d0
        subq.w  #2,d2
        bgt.s   .tri
        bra.s   .drawn
.wider: subq.w  #1,d0
        addq.w  #2,d2
        cmp.w   #7,d2
        ble.s   .tri
.drawn: movem.l (sp)+,d0-d5
.noarrow:
        rts

; The size D0 (−1 a folder) as text into A1: "--", "512 B", "12 KB", "1.4 MB"
format_size:
        movem.l d0-d2/a0-a1,-(sp)
        tst.l   d0
        bpl.s   .file
        lea     txt_dashes,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        bra.s   .done
.file:  cmp.l   #1024,d0
        bhs.s   .kb
        bsr     put_number
        move.b  #' ',(a1)+
        move.b  #'B',(a1)+
        bra.s   .end
.kb:    cmp.l   #1024*1024,d0
        bhs.s   .mb
        add.l   #1023,d0
        moveq   #10,d1
        lsr.l   d1,d0
        bsr     put_number
        move.b  #' ',(a1)+
        move.b  #'K',(a1)+
        move.b  #'B',(a1)+
        bra.s   .end
.mb:    move.l  d0,d2                           ; whole megabytes, and a tenth
        moveq   #20,d1
        lsr.l   d1,d0
        bsr     put_number
        and.l   #$FFFFF,d2
        mulu.l  #10,d2
        moveq   #20,d1
        lsr.l   d1,d2
        move.b  #'.',(a1)+
        add.b   #'0',d2
        move.b  d2,(a1)+
        move.b  #' ',(a1)+
        move.b  #'M',(a1)+
        move.b  #'B',(a1)+
.end:   clr.b   (a1)
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; D0 = a number, D1 = how many digits: written to A1, which moves on
digits: movem.l d0-d3,-(sp)
        add.l   d1,a1
        move.l  a1,d3
        subq.w  #1,d1
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a1)
        dbf     d1,.digit
        move.l  d3,a1
        movem.l (sp)+,d0-d3
        rts

; D0 as a number into A1, which moves on
put_number:
        movem.l d0-d2/a0,-(sp)
        lea     -12(sp),sp
        move.l  sp,a0
        moveq   #0,d2
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,(a0)+
        addq.w  #1,d2
        tst.l   d0
        bne.s   .digit
.out:   move.b  -(a0),(a1)+
        subq.w  #1,d2
        bne.s   .out
        lea     12(sp),sp
        movem.l (sp)+,d0-d2/a0
        rts

; A time (local, seconds since 1970) as "2026-12-10 14:32" into A1. The day becomes a date as in
; Howard Hinnant's days_from_civil, backwards: from the year 0000-03-01, in 400-year eras
format_date:
        movem.l d0-d7/a1,-(sp)
        move.l  d0,d7
        divul.l #86400,d6:d7                    ; D7 = days, D6 = the second of the day
        add.l   #719468,d7
        move.l  d7,d0
        divul.l #146097,d0                      ; the era
        move.l  d0,d1
        mulu.l  #146097,d1
        move.l  d7,d2
        sub.l   d1,d2                           ; the day of the era
        move.l  d2,d3                           ; the year of the era
        divul.l #1460,d3
        move.l  d2,d4
        sub.l   d3,d4
        move.l  d2,d3
        divul.l #36524,d3
        add.l   d3,d4
        move.l  d2,d3
        divul.l #146096,d3
        sub.l   d3,d4
        divul.l #365,d4
        move.l  d0,d5                           ; the year
        mulu.l  #400,d5
        add.l   d4,d5
        move.l  d4,d3                           ; the day of the year (from March)
        mulu.l  #365,d3
        move.l  d4,d1
        lsr.l   #2,d1
        add.l   d1,d3
        move.l  d4,d1
        divul.l #100,d1
        sub.l   d1,d3
        move.l  d2,d1
        sub.l   d3,d1
        move.l  d1,d3                           ; the month (from March)
        mulu.l  #5,d3
        addq.l  #2,d3
        divul.l #153,d3
        move.l  d3,d4                           ; the day
        mulu.l  #153,d4
        addq.l  #2,d4
        divul.l #5,d4
        sub.l   d4,d1
        addq.l  #1,d1
        move.l  d3,d4                           ; the month, 1–12
        addq.l  #3,d4
        cmp.l   #12,d4
        ble.s   .month
        sub.l   #12,d4
.month: cmp.l   #2,d4                           ; January and February: the next year
        bhi.s   .year
        addq.l  #1,d5
.year:  move.l  d5,d0
        bsr     put_number
        move.b  #'-',(a1)+
        move.l  d4,d0
        bsr     two_digits
        move.b  #'-',(a1)+
        move.l  d1,d0
        bsr     two_digits
        move.b  #' ',(a1)+
        move.l  d6,d0
        divul.l #3600,d0
        bsr     two_digits
        move.b  #':',(a1)+
        move.l  d6,d0
        divul.l #3600,d1:d0
        move.l  d1,d0
        divul.l #60,d0
        bsr     two_digits
        clr.b   (a1)
        movem.l (sp)+,d0-d7/a1
        rts

; D0 (0–99) as two digits into A1, which moves on
two_digits:
        movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        movem.l (sp)+,d0-d1
        rts

; D7 = a menu item: Z set if it is the View that the front window has
checked:
        movem.l d0/a0,-(sp)
        cmp.w   #ACT_MUTE,d5                    ; the volume's Mute: all of it muted
        bne.s   .notmute
        move.l  AUD+AUD_GLOBAL+AUD_MIX_MASTER_FLAGS,d0
        btst    #0,d0
        beq     .no
        cmp.w   d0,d0
        bra     .done
.notmute:
        cmp.w   #ACT_TUBE0,d5                   ; the Control Panel's lists: the one chosen
        blo.s   .notlist
        cmp.w   #ACT_MON0+MONITORS,d5
        bhs.s   .notlist
        move.w  tube,d0
        add.w   #ACT_TUBE0,d0
        cmp.w   #ACT_MON0,d5
        blo     .cmp
        move.w  monitor,d0
        add.w   #ACT_MON0,d0
        bra     .cmp
.notlist:
        cmp.w   #ACT_LOOK0,d5                   ; the looks: the one chosen
        blo.s   .notlook
        cmp.w   #ACT_LOOK0+LOOKS_MAX,d5
        bhs.s   .notlook
        jsr     look_number
        bmi     .no
        add.w   #ACT_LOOK0,d0
        bra.s   .cmp
.notlook:
        cmp.w   #ACT_NEWWIN,d5                  ; folders in new windows
        bne.s   .notnew
        tst.w   new_windows
        beq.s   .no
        cmp.w   d0,d0
        bra.s   .done
.notnew:
        cmp.w   #ACT_SORTNAME,d5                ; the order the folder in front is in, and whether it
        blo.s   .notsort                        ; is the other way round
        cmp.w   #ACT_SORTREV,d5
        bhi.s   .notsort
        bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .no
        move.w  W_SORT(a0),d0
        cmp.w   #ACT_SORTREV,d5
        bne.s   .order
        and.w   #SORT_REVERSE,d0
        beq.s   .no
        cmp.w   d0,d0
        bra.s   .done
.order: and.w   #SORT_REVERSE-1,d0
        add.w   #ACT_SORTNAME,d0
        bra.s   .cmp
.notsort:
        cmp.w   #ACT_ICONS,d5
        beq.s   .view
        cmp.w   #ACT_LISTV,d5
        bne.s   .no
.view:  bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .no
        moveq   #ACT_ICONS,d0
        tst.w   W_VIEW(a0)
        beq.s   .cmp
        moveq   #ACT_LISTV,d0
.cmp:   cmp.w   d0,d5
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0/a0
        rts
