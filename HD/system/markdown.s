;  Markdown laid out and drawn in an app's window, below its own bar: Help's and Browser's.
;
;  The app includes markdown.i at its top and this at its end, defines BAR_H (where the text
;  starts, from the window's top), and calls
;
;    md_init    A0 = MD_MEMORY bytes of its own (rows, links, headings) → A0 after them
;    fbuf       L, the text to lay out (zero-terminated): set by the app
;    layout     fbuf laid out, as wide as the window (win_w): its rows, links (links: LINK_SIZE
;               bytes each, n_links of them) and headings
;    md_size    D1, D2 = the window's size (EV_DRAW): laid out again if it is another width, at the
;               same row, and the scroll kept within what there is
;    md_draw    the rows seen, and where it is (a thin bar at the right)
;    md_link_at D5, D6 = a point → D0 = the link there, or −1
;    md_key     D1 = a character, D2 = a key (EV_KEY) → D0 = 1 if it scrolled (Space, the arrows
;               up and down, Page Up and Down, Home, End)
;    md_wheel   D1 = the wheel's steps
;    to_heading A0 = a heading's name, as links name them: scrolled there
;    md_again   laid out again, what is seen kept where it is (a picture has come)
;
;  A picture's line, ![what it shows](its address), alone or in a link, [![…](…)](where a press on it
;  goes), is what it shows, dim ("Picture: …"), unless the app has its picture: md_pictures (L) is the
;  app's routine that is asked at each such line (0, as it is at first: none is), A0 = its address,
;  A1 = where its line is in fbuf (the same each time the text is laid out), D1 = the most it may be
;  across → D0 = 0 none, else A1 = its pixels (a byte each, NovaOS's colours), D1 × D2. It is drawn
;  where it is as it was given, so the app keeps it until the text is laid out again without it.
;
;  It has scroll (L, from the top), total_h, win_w and win_h (W), and same_text (Z set if the texts
;  A0 and A1 are the same).

        text

; A0 = its memory → its parts there, A0 after them
md_init:
        move.l  a0,rows
        add.l   #ROWS_MEM,a0
        move.l  a0,row_off
        add.l   #ROWS_MAX*4,a0
        move.l  a0,row_y
        add.l   #ROWS_MAX*4,a0
        move.l  a0,row_src
        add.l   #ROWS_MAX*4,a0
        move.l  a0,links
        add.l   #LINKS_MAX*LINK_SIZE,a0
        move.l  a0,heads
        add.l   #HEADS_MAX*HEAD_SIZE,a0
        rts

; The window D1 wide, D2 high: another width laid out again, at the same row; and other letters
; (the look changed, or it was laid out before NovaOS had the look's font: Phosphor's are wider)
md_size:
        movem.l d0/a0,-(sp)
        move.w  d1,win_w
        move.w  d2,win_h
        bsr     md_letters                         ; → D0
        cmp.w   laid_font,d0
        bne.s   .again
        cmp.w   laid_w,d1
        beq.s   .laid
.again: bsr     top_row                         ; → D0
        move.l  d0,-(sp)
        bsr     layout
        move.l  (sp)+,d0
        cmp.w   nrows,d0
        bhs.s   .laid
        lsl.l   #2,d0
        move.l  row_y,a0
        move.l  (a0,d0.l),scroll
.laid:  bsr     clamp_scroll
        movem.l (sp)+,d0/a0
        rts

; The rows seen, and where it is
md_draw:
        bsr     draw_rows
        bra     draw_place

; → D0: the link at D5, D6, −1 none
md_link_at:
        movem.l d1/a0,-(sp)
        lea     lrects,a0
        move.w  n_lrects,d1
        bra.s   .test
.each:  cmp.w   (a0),d5
        blt.s   .next
        cmp.w   4(a0),d5
        bge.s   .next
        cmp.w   2(a0),d6
        blt.s   .next
        cmp.w   6(a0),d6
        bge.s   .next
        moveq   #0,d0
        move.w  8(a0),d0
        bra.s   .done
.next:  lea     12(a0),a0
.test:  dbf     d1,.each
        moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0
        rts

; The wheel: three rows a step
md_wheel:
        move.l  d1,-(sp)
        muls.w  #LINE_H*3,d1
        add.l   d1,scroll
        move.l  (sp)+,d1
        rts

; The character D1 or the key D2 → D0 = 1 if it scrolled
md_key: movem.l d1,-(sp)
        tst.l   d1
        beq.s   .key
        cmp.l   #' ',d1
        bne.s   .no
.page:  bsr     body_h
        sub.l   #LINE_H*2,d1
        add.l   d1,scroll
        bra.s   .yes
.key:   cmp.w   #KEY_UP,d2
        bne.s   .notup
        sub.l   #LINE_H,scroll
        bra.s   .yes
.notup: cmp.w   #KEY_DOWN,d2
        bne.s   .notdown
        add.l   #LINE_H,scroll
        bra.s   .yes
.notdown:
        cmp.w   #KEY_PAGEUP,d2
        bne.s   .notpgup
        bsr     body_h
        sub.l   #LINE_H*2,d1
        sub.l   d1,scroll
        bra.s   .yes
.notpgup:
        cmp.w   #KEY_PAGEDOWN,d2
        beq.s   .page
        cmp.w   #KEY_HOME,d2
        bne.s   .nothome
        clr.l   scroll
        bra.s   .yes
.nothome:
        cmp.w   #KEY_END,d2
        bne.s   .no
        move.l  total_h,scroll
.yes:   moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d1
        rts

; The scroll set to the heading named A0 (as links name them), if there is one
to_heading:
        movem.l d0-d1/a1-a2,-(sp)
        move.l  heads,a2
        moveq   #0,d1
.head:  cmp.w   n_heads,d1
        bhs.s   .done
        lea     4(a2),a1
        bsr     same_text
        beq.s   .found
        lea     HEAD_SIZE(a2),a2
        addq.w  #1,d1
        bra.s   .head
.found: move.l  (a2),d0                         ; its row's y
        lsl.l   #2,d0
        move.l  row_y,a1
        move.l  (a1,d0.l),d0
        move.l  d0,scroll
.done:  movem.l (sp)+,d0-d1/a1-a2
        rts

; ── Laid out ────────────────────────────────────────────────────────────────

; fbuf's Markdown made rows, as wide as the window is
layout: movem.l d0-d7/a0-a6,-(sp)
        bsr     md_letters
        move.w  d0,laid_font
        moveq   #0,d0
        move.w  win_w,d0
        move.w  d0,laid_w
        sub.l   #MARGIN+SB_W+4,d0
        move.w  d0,right
        move.l  rows,rp
        clr.w   nrows
        clr.l   total_h
        clr.w   n_links
        clr.w   n_heads
        clr.w   para_len
        clr.w   last_gap
        clr.w   in_code
        move.l  fbuf,a4                         ; the lines
.line:  tst.b   (a4)
        beq     .end
        move.l  a4,src_now
        lea     line_buf,a1                     ; the line, without its end (CR and LF)
        move.w  #LINE_MAX-2,d1
.cp:    move.b  (a4),d0
        beq.s   .eol
        addq.l  #1,a4
        cmp.b   #10,d0
        beq.s   .eol
        cmp.b   #13,d0
        beq.s   .cp
        tst.w   d1
        beq.s   .cp
        move.b  d0,(a1)+
        subq.w  #1,d1
        bra.s   .cp
.eol:   clr.b   (a1)
        lea     line_buf,a0
        tst.w   in_code                         ; in code: a row each, to ``` again
        beq.s   .notcode
        bsr     fence
        bne.s   .codeline
        clr.w   in_code
        bsr     gap_row
        bra.s   .line
.codeline:
        bsr     code_row
        bra.s   .line
.notcode:
        bsr     fence                           ; ``` : code from here
        bne.s   .block
        bsr     flush_para
        bsr     gap_row
        move.w  #1,in_code
        bra.s   .line
.block: moveq   #0,d7                           ; its spaces before it
.lead:  cmp.b   #' ',(a0)
        bne.s   .led
        addq.l  #1,a0
        addq.w  #1,d7
        bra.s   .lead
.led:   move.b  (a0),d0
        bne.s   .some
        bsr     flush_para                      ; an empty line: the paragraph ends
        bsr     gap_row
        bra     .line
.some:  cmp.b   #'#',d0
        beq     .heading
        cmp.b   #'|',d0
        beq     .table
        cmp.b   #'>',d0
        beq     .quote
        cmp.b   #'!',d0
        bne.s   .notpic
        cmp.b   #'[',1(a0)
        beq     .picture
        bra.s   .nolpic
.notpic:
        cmp.b   #'[',d0                         ; [![…](…)](…): a picture that is a link
        bne.s   .nolpic
        cmp.b   #'!',1(a0)
        bne.s   .nolpic
        cmp.b   #'[',2(a0)
        beq     .linkpic
.nolpic:
        cmp.b   #'-',d0                         ; - and * : a list's item (or ---: a line)
        beq.s   .dash
        cmp.b   #'*',d0
        beq.s   .dash
        cmp.b   #'0',d0                         ; 1. : a numbered one
        blo     .text
        cmp.b   #'9',d0
        bhi     .text
        move.l  a0,a1
.digits:
        move.b  (a1)+,d1
        cmp.b   #'0',d1
        blo.s   .dot
        cmp.b   #'9',d1
        bls.s   .digits
.dot:   cmp.b   #'.',d1
        bne.s   .text
        cmp.b   #' ',(a1)
        bne.s   .text
        moveq   #0,d6                           ; (no square: its number is in it)
        bra.s   .item
.dash:  cmp.b   #' ',1(a0)
        bne.s   .rule
        addq.l  #2,a0
        moveq   #F_BULLET,d6
.item:  bsr     flush_para
        move.w  #P_LIST,para_kind
        move.l  d7,d0                           ; its indent: deeper as its spaces are
        lsr.l   #1,d0
        mulu.w  #12,d0
        add.l   #16,d0
        move.w  d0,para_indent
        clr.w   para_style
        move.w  d6,para_flags
        move.w  #LINE_H,para_h
        bsr     para_add
        bra     .line
.rule:  cmp.b   #'-',d0                         ; --- : a line across
        bne.s   .text
        cmp.b   #'-',1(a0)
        bne.s   .text
        cmp.b   #'-',2(a0)
        bne.s   .text
        bsr     flush_para
        bsr     rule_row
        bra     .line
.text:  tst.w   para_len                        ; text: the paragraph goes on, or starts
        beq.s   .new
        cmp.w   #P_TABLE,para_kind
        beq.s   .new
        cmp.w   #P_HEAD,para_kind
        bne.s   .more
.new:   bsr     flush_para
        move.w  #P_TEXT,para_kind
        clr.w   para_indent
        clr.w   para_style
        clr.w   para_flags
        move.w  #LINE_H,para_h
.more:  bsr     para_add
        bra     .line
.heading:
        moveq   #0,d1                           ; #, ##, ### : its level
.hash:  cmp.b   #'#',(a0)
        bne.s   .level
        addq.l  #1,a0
        addq.w  #1,d1
        bra.s   .hash
.level: cmp.b   #' ',(a0)
        bne.s   .htext
        addq.l  #1,a0
.htext: bsr     flush_para
        bsr     gap_row
        move.w  #P_HEAD,para_kind
        clr.w   para_indent
        move.w  #S_BOLD,para_style
        move.w  #F_H1,para_flags
        move.w  #H1_H,para_h
        cmp.w   #1,d1
        beq.s   .add
        move.w  #F_H2,para_flags
        move.w  #H2_H,para_h
        cmp.w   #2,d1
        beq.s   .add
        move.w  #F_H3,para_flags
        move.w  #H3_H,para_h
.add:   bsr     para_add
        bsr     add_heading
        bsr     flush_para
        bra     .line
.table: bsr     table_row
        bra     .line
.quote: addq.l  #1,a0
        cmp.b   #' ',(a0)
        bne.s   .qtext
        addq.l  #1,a0
.qtext: tst.w   para_len
        beq.s   .qnew
        cmp.w   #P_QUOTE,para_kind
        beq.s   .qmore
.qnew:  bsr     flush_para
        move.w  #P_QUOTE,para_kind
        move.w  #12,para_indent
        move.w  #S_EMPH,para_style
        clr.w   para_flags
        move.w  #LINE_H,para_h
.qmore: bsr     para_add
        bra     .line
.picture:
        moveq   #0,d5                           ; ![what it shows](its address)
        bsr     picture_line
        bra     .line
.linkpic:
        addq.l  #1,a0                           ; the same in a link
        moveq   #1,d5
        bsr     picture_line
        bra     .line
.end:   bsr     flush_para
        movem.l (sp)+,d0-d7/a0-a6
        rts

; A picture's line, A0 at its ! (in line_buf), D5 = 1 in a link (where it goes after it: ](…)). The app's
; picture of it (md_pictures) in rows PIC_SLICE high, each where its pixels are; else what it shows, dim,
; a link if it has one; nothing if it says nothing
picture_line:
        movem.l d0-d7/a0-a6,-(sp)
        bsr     flush_para
        addq.l  #2,a0
        move.l  a0,a2                           ; A2 what it shows: to its ]
        sub.l   a3,a3                           ; A3 its address …
        moveq   #0,d4                           ; … D4 where its link goes (0: none)
.cap:   move.b  (a0)+,d0
        beq     .caption
        cmp.b   #']',d0
        bne.s   .cap
        clr.b   -1(a0)
        cmp.b   #'(',(a0)+
        bne     .caption
        move.l  a0,a3                           ; to its )
.adr:   move.b  (a0)+,d0
        beq.s   .ask
        cmp.b   #')',d0
        bne.s   .adr
        clr.b   -1(a0)
        tst.w   d5
        beq.s   .ask
        cmp.b   #']',(a0)+
        bne.s   .ask
        cmp.b   #'(',(a0)+
        bne.s   .ask
        move.l  a0,d4
.href:  move.b  (a0)+,d0
        beq.s   .ask
        cmp.b   #')',d0
        bne.s   .href
        clr.b   -1(a0)
.ask:   move.l  md_pictures,d0
        beq     .caption
        move.l  d0,a6
        move.l  a3,a0
        move.l  src_now,a1
        moveq   #0,d1
        move.w  right,d1
        sub.l   #MARGIN,d1
        jsr     (a6)
        tst.l   d0
        beq     .caption
        move.l  d1,d6                           ; D6 its width, D7 the rows of it left, A1 its pixels
        move.l  d2,d7
        moveq   #0,d3                           ; D3 its link + 1: where it goes kept as a link's is
        tst.l   d4
        beq.s   .rows
        cmp.w   #LINKS_MAX,n_links
        bhs.s   .rows
        move.l  d4,a0
        move.w  n_links,d0
        mulu.w  #LINK_SIZE,d0
        move.l  links,a2
        add.l   d0,a2
        move.w  #LINK_SIZE-2,d0
.keep:  move.b  (a0)+,(a2)+
        dbeq    d0,.keep
        clr.b   (a2)
        addq.w  #1,n_links
        move.w  n_links,d3
.rows:  tst.l   d7
        ble.s   .rowed
        move.l  d7,d5                           ; D5 this row's height
        cmp.l   #PIC_SLICE,d5
        bls.s   .high
        moveq   #PIC_SLICE,d5
.high:  sub.l   d5,d7
        move.l  d5,d0
        moveq   #F_PICTURE,d1
        moveq   #0,d2
        bsr     row_begin
        move.l  a1,d0                           ; where its pixels are, four bytes …
        rol.l   #8,d0
        bsr     emit
        rol.l   #8,d0
        bsr     emit
        rol.l   #8,d0
        bsr     emit
        rol.l   #8,d0
        bsr     emit
        move.w  d6,d0                           ; … its width, two …
        lsr.w   #8,d0
        bsr     emit
        move.b  d6,d0
        bsr     emit
        move.w  d3,d0                           ; … and its link
        lsr.w   #8,d0
        bsr     emit
        move.b  d3,d0
        bsr     emit
        bsr     row_end
        move.l  d5,d0
        mulu.w  d6,d0
        add.l   d0,a1
        bra.s   .rows
.rowed: clr.w   last_gap
        bra.s   .done
.caption:
        tst.b   (a2)
        beq.s   .done
        move.w  #P_TEXT,para_kind
        clr.w   para_indent
        move.w  #S_EMPH,para_style
        clr.w   para_flags
        move.w  #LINE_H,para_h
        tst.l   d4
        beq.s   .plain
        lea     cell_buf,a1                     ; [Picture: what it shows](where it goes)
        move.b  #'[',(a1)+
        lea     txt_picture,a0
        bsr.s   .put
        move.b  #' ',(a1)+
        move.l  a2,a0
        bsr.s   .put
        move.b  #']',(a1)+
        move.b  #'(',(a1)+
        move.l  d4,a0
        bsr.s   .put
        move.b  #')',(a1)+
        clr.b   (a1)
        lea     cell_buf,a0
        bsr     para_add
        bra.s   .said
.plain: lea     txt_picture,a0
        bsr     para_add
        move.l  a2,a0
        bsr     para_add
.said:  bsr     flush_para
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
.put:   move.b  (a0)+,(a1)+
        bne.s   .put
        subq.l  #1,a1
        rts

; Laid out again, what is seen kept where it is: a picture has come somewhere in the text, and the rows
; after it are further down. The row at the top is the one from the same place in the text as before
; (row_src); at its top the text stays at its top
md_again:
        movem.l d0-d4/a0,-(sp)
        tst.l   scroll
        beq     .plain
        tst.w   nrows
        beq     .plain
        bsr     top_row                         ; → D0: the first row at the top or below it
        cmp.w   nrows,d0
        blo.s   .in
        moveq   #0,d0
        move.w  nrows,d0
        subq.l  #1,d0
.in:    move.l  row_y,a0
        move.l  scroll,d3
        sub.l   (a0,d0.l*4),d3                  ; D3 how far from that row's top the scroll is
        move.l  row_src,a0
        move.l  (a0,d0.l*4),d2                  ; D2 where in the text that row is from …
        moveq   #0,d4                           ; … and D4 which of the rows from there it is
.same:  tst.l   d0
        beq.s   .counted
        subq.l  #1,d0
        cmp.l   (a0,d0.l*4),d2
        bne.s   .counted
        addq.l  #1,d4
        bra.s   .same
.counted:
        bsr     layout
        move.l  row_src,a0
        moveq   #0,d0
.find:  cmp.w   nrows,d0
        bhs.s   .clamp                          ; (none from there or after: as it is)
        cmp.l   (a0,d0.l*4),d2
        bls.s   .found
        addq.l  #1,d0
        bra.s   .find
.found: bne.s   .there                          ; (none from there: the first after it)
.more:  tst.l   d4
        beq.s   .there
        move.l  d0,d1
        addq.l  #1,d1
        cmp.w   nrows,d1
        bhs.s   .there
        cmp.l   (a0,d1.l*4),d2
        bne.s   .there
        move.l  d1,d0
        subq.l  #1,d4
        bra.s   .more
.there: move.l  row_y,a0
        move.l  (a0,d0.l*4),d0
        add.l   d3,d0
        move.l  d0,scroll
.clamp: bsr     clamp_scroll
        bra.s   .done
.plain: bsr     layout
        bsr     clamp_scroll
.done:  movem.l (sp)+,d0-d4/a0
        rts

; Z set if the line A0 is a fence (```)
fence:  cmp.b   #'`',(a0)
        bne.s   .no
        cmp.b   #'`',1(a0)
        bne.s   .no
        cmp.b   #'`',2(a0)
.no:    rts

; A table's row (A0 at its |): its cells a paragraph, the first bold (the heading's all), a line
; of - : between them left out
table_row:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a1                           ; only | - : and spaces: the line under the heading
.sep:   move.b  (a1)+,d0
        beq     .done
        cmp.b   #'|',d0
        beq.s   .sep
        cmp.b   #'-',d0
        beq.s   .sep
        cmp.b   #':',d0
        beq.s   .sep
        cmp.b   #' ',d0
        beq.s   .sep
        bsr     flush_para
        move.w  #P_TABLE,para_kind
        move.w  #8,para_indent
        clr.w   para_style
        clr.w   para_flags
        move.w  #LINE_H,para_h
        moveq   #0,d2                           ; the cell
        move.l  a4,a2                           ; the heading: the next line is | - … (all bold)
        moveq   #0,d1
        cmp.b   #'|',(a2)+
        bne.s   .cells
        cmp.b   #'-',(a2)
        beq.s   .head
        cmp.b   #' ',(a2)+
        bne.s   .cells
        cmp.b   #'-',(a2)
        bne.s   .cells
.head:  moveq   #1,d1
.cells: addq.l  #1,a0                           ; (after its |)
.cell:  cmp.b   #' ',(a0)
        bne.s   .start
        addq.l  #1,a0
        bra.s   .cell
.start: tst.b   (a0)
        beq     .end
        lea     cell_buf,a1
        tst.w   d1
        bne.s   .bold
        tst.w   d2
        bne.s   .copy
.bold:  move.b  #'*',(a1)+
        move.b  #'*',(a1)+
.copy:  move.b  (a0)+,d0                        ; to its | (not a \|)
        beq.s   .celled
        cmp.b   #92,d0
        bne.s   .bar
        move.b  (a0)+,d0
        beq.s   .celled
        move.b  d0,(a1)+
        bra.s   .copy
.bar:   cmp.b   #'|',d0
        beq.s   .celled
        move.b  d0,(a1)+
        bra.s   .copy
.celled:
        subq.l  #1,a0                           ; (on its | or 0)
.trim:  cmp.l   #cell_buf,a1
        bls.s   .trimmed
        cmp.b   #' ',-1(a1)
        bne.s   .trimmed
        subq.l  #1,a1
        bra.s   .trim
.trimmed:
        tst.w   d1
        bne.s   .unbold
        tst.w   d2
        bne.s   .plain
.unbold:
        move.b  #'*',(a1)+
        move.b  #'*',(a1)+
.plain: tst.w   d2                              ; two spaces between cells (an em space: wider)
        beq.s   .first
        move.l  a0,-(sp)
        lea     txt_cellgap,a0
        bsr     para_add
        move.l  (sp)+,a0
.first: clr.b   (a1)
        move.l  a0,-(sp)
        lea     cell_buf,a0
        bsr     para_add
        move.l  (sp)+,a0
        addq.w  #1,d2
        tst.b   (a0)
        beq.s   .end
        addq.l  #1,a0                           ; (past its |)
        tst.b   (a0)
        bne     .cell
.end:   bsr     flush_para
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The text A0 after the paragraph (a space before it, if it has some)
para_add:
        movem.l d0-d1/a0-a1,-(sp)
        lea     para_text,a1
        moveq   #0,d1
        move.w  para_len,d1
        add.l   d1,a1
        tst.w   d1
        beq.s   .cp
        cmp.b   #' ',-1(a1)
        beq.s   .cp
        move.b  #' ',(a1)+
        addq.w  #1,d1
.cp:    cmp.w   #PARA_MAX-4,d1
        bhs.s   .done
        move.b  (a0)+,d0
        beq.s   .done
        move.b  d0,(a1)+
        addq.w  #1,d1
        bra.s   .cp
.done:  clr.b   (a1)
        move.w  d1,para_len
        movem.l (sp)+,d0-d1/a0-a1
        rts

; The heading just added to the paragraph: its row (the next) and its name as links have it (small
; letters, its spaces -, its punctuation left out)
add_heading:
        movem.l d0/a0-a1,-(sp)
        cmp.w   #HEADS_MAX,n_heads
        bhs.s   .done
        move.w  n_heads,d0
        mulu.w  #HEAD_SIZE,d0
        move.l  heads,a1
        add.l   d0,a1
        moveq   #0,d0
        move.w  nrows,d0
        move.l  d0,(a1)+
        lea     para_text,a0
        moveq   #HEAD_SIZE-6,d1
.ch:    move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #' ',d0
        bne.s   .notsp
        moveq   #'-',d0
        bra.s   .put
.notsp: cmp.b   #'-',d0
        beq.s   .put
        cmp.b   #'_',d0
        beq.s   .put
        cmp.b   #$80,d0                         ; (beyond ASCII: kept)
        bhs.s   .put
        cmp.b   #'0',d0
        blo.s   .ch
        cmp.b   #'9',d0
        bls.s   .put
        cmp.b   #'A',d0
        blo.s   .ch
        cmp.b   #'Z',d0
        bhi.s   .small
        add.b   #32,d0
        bra.s   .put
.small: cmp.b   #'a',d0
        blo.s   .ch
        cmp.b   #'z',d0
        bhi.s   .ch
.put:   move.b  d0,(a1)+
        dbf     d1,.ch
.end:   clr.b   (a1)
        addq.w  #1,n_heads
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The paragraph laid out, if there is one
flush_para:
        tst.w   para_len
        beq.s   .done
        bsr     layout_text
        clr.w   para_len
        clr.w   last_gap
.done:  rts

; ── Rows ────────────────────────────────────────────────────────────────────

; A row from here: D0 its height, D1 its flags, D2 its indent
row_begin:
        movem.l d0-d3/a0,-(sp)
        cmp.w   #ROWS_MAX,nrows
        bhs     .full
        move.l  rp,a0
        move.l  rows,d3
        add.l   #ROWS_MEM-1024,d3
        cmp.l   d3,a0
        bhs.s   .full
        moveq   #0,d3
        move.w  nrows,d3
        lsl.l   #2,d3
        move.l  row_off,a0
        move.l  rp,(a0,d3.l)
        move.l  row_y,a0
        move.l  total_h,(a0,d3.l)
        move.l  row_src,a0
        move.l  src_now,(a0,d3.l)
        and.l   #$FF,d0
        add.l   d0,total_h
        move.l  rp,a0
        move.b  d0,(a0)+
        move.b  d1,(a0)+
        move.w  d2,(a0)+
        move.l  a0,rp
        add.w   #MARGIN,d2
        move.w  d2,cur_x
        move.w  #1,row_empty
        move.w  #1,row_open
        addq.w  #1,nrows
.full:  movem.l (sp)+,d0-d3/a0
        rts

; The row ended
row_end:
        tst.w   row_open
        beq.s   .done
        clr.w   row_open
        move.l  a0,-(sp)
        move.l  rp,a0
        clr.b   (a0)+
        move.l  a0,rp
        move.l  (sp)+,a0
.done:  rts

; The byte D0 into the row
emit:   tst.w   row_open
        beq.s   .done
        move.l  a0,-(sp)
        move.l  rp,a0
        move.b  d0,(a0)+
        move.l  a0,rp
        move.l  (sp)+,a0
.done:  rts

; A gap between paragraphs (one, not two)
gap_row:
        movem.l d0-d2,-(sp)
        tst.w   nrows
        beq.s   .done
        tst.w   last_gap
        bne.s   .done
        moveq   #GAP_H,d0
        moveq   #0,d1
        moveq   #0,d2
        bsr     row_begin
        bsr     row_end
        move.w  #1,last_gap
.done:  movem.l (sp)+,d0-d2
        rts

; A line across
rule_row:
        movem.l d0-d2,-(sp)
        moveq   #GAP_H*2,d0
        moveq   #F_RULE,d1
        moveq   #0,d2
        bsr     row_begin
        bsr     row_end
        movem.l (sp)+,d0-d2
        rts

; The line A0 of code: a row, each letter as wide, on grey, tabs to every fourth column
code_row:
        movem.l d0-d3/a0,-(sp)
        moveq   #CODE_H,d0
        moveq   #F_CODE,d1
        moveq   #8,d2
        bsr     row_begin
        moveq   #K_STYLE|S_CODE,d0
        bsr     emit
        moveq   #0,d3                           ; the column
.ch:    move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #9,d0
        bne.s   .put
.tab:   moveq   #' ',d0
        bsr     emit
        addq.w  #1,d3
        move.w  d3,d1
        and.w   #3,d1
        bne.s   .tab
        bra.s   .ch
.put:   cmp.b   #K_STYLE+7,d0                   ; (no codes from the text)
        bls.s   .ch
        bsr     emit
        addq.w  #1,d3
        cmp.w   #220,d3
        blo.s   .ch
.end:   bsr     row_end
        clr.w   last_gap
        movem.l (sp)+,d0-d3/a0
        rts

; The style D6 and the link D7 (−1 none) written into the row, as rows start with them
emit_state:
        move.l  d0,-(sp)
        tst.w   d7
        bmi.s   .style
        moveq   #K_LINK,d0
        bsr     emit
        move.w  d7,d0
        lsr.w   #7,d0
        addq.b  #1,d0
        bsr     emit
        move.w  d7,d0
        and.w   #127,d0
        addq.b  #1,d0
        bsr     emit
.style: moveq   #K_STYLE,d0
        or.b    d6,d0
        bsr     emit
        move.l  (sp)+,d0
        rts

; The paragraph (para_text) into rows: word by word, each on the row while it fits, its styles,
; links and codes from its Markdown
layout_text:
        movem.l d0-d7/a0-a3,-(sp)
        lea     para_text,a2
        move.w  para_style,d6
        moveq   #-1,d7
        clr.l   link_close
        move.w  para_h,d0
        move.w  para_flags,d1
        move.w  para_indent,d2
        bsr     row_begin
        bsr     emit_state
.next:  clr.w   pend_space
.sp:    cmp.b   #' ',(a2)
        bne.s   .word
        addq.l  #1,a2
        move.w  #1,pend_space
        bra.s   .sp
.word:  tst.b   (a2)
        beq     .end
        move.w  d6,s0                           ; the word, and the style it starts in
        move.w  d7,l0
        lea     wbuf,a3
        bsr     read_word                       ; → wend
        bsr     word_width                      ; → D5
        moveq   #0,d4                           ; the space before it
        tst.w   pend_space
        beq.s   .fits
        tst.w   row_empty
        bne.s   .fits
        bsr     space_width                     ; → D4
.fits:  moveq   #0,d0
        move.w  cur_x,d0
        add.l   d4,d0
        add.l   d5,d0
        cmp.w   right,d0
        ble.s   .put
        tst.w   row_empty
        bne.s   .put
        bsr     row_end                         ; on the next row, as it started
        move.w  para_h,d0
        move.w  para_flags,d1
        and.w   #~F_BULLET,d1
        move.w  para_indent,d2
        bsr     row_begin
        movem.l d6-d7,-(sp)
        move.w  s0,d6
        move.w  l0,d7
        bsr     emit_state
        movem.l (sp)+,d6-d7
        moveq   #0,d4
.put:   tst.l   d4
        beq.s   .copy
        moveq   #' ',d0
        bsr     emit
        add.w   d4,cur_x
.copy:  lea     wbuf,a0
.cp:    cmp.l   wend,a0
        bhs.s   .copied
        move.b  (a0)+,d0
        bsr     emit
        bra.s   .cp
.copied:
        add.w   d5,cur_x
        tst.l   d5
        beq     .next
        clr.w   row_empty
        bra     .next
.end:   bsr     row_end
        movem.l (sp)+,d0-d7/a0-a3
        rts

; A word from A2 into wbuf (A3): to a space (not in code), its Markdown made codes; D6, D7 the
; style and the link as they are after it → wend its end
read_word:
.loop:  move.l  link_close,d0                   ; a link's ]: it ends, its (target) passed over
        beq.s   .open
        cmp.l   d0,a2
        bne.s   .open
        move.b  #K_UNLINK,(a3)+
        moveq   #-1,d7
        move.l  link_after,a2
        clr.l   link_close
        bra.s   .loop
.open:  cmp.l   #wbuf+WORD_MAX-8,a3
        bhs     .done
        move.b  (a2),d0
        beq     .done
        cmp.b   #' ',d0
        bne.s   .notsp
        btst    #1,d6
        beq     .done
.notsp: cmp.b   #'`',d0                         ; ` : code
        bne.s   .notcode
        bchg    #1,d6
        bra.s   .style
.notcode:
        btst    #1,d6                           ; (in code: as it is)
        bne     .letter
        cmp.b   #'*',d0
        bne.s   .notstar
        cmp.b   #'*',1(a2)                      ; ** : bold
        bne.s   .one
        addq.l  #1,a2
        bchg    #0,d6
        bra.s   .style
.one:   btst    #2,d6                           ; * : italic, on before a letter, off again
        bne.s   .emph
        move.b  1(a2),d1
        beq     .letter
        cmp.b   #' ',d1
        beq     .letter
.emph:  bchg    #2,d6
.style: addq.l  #1,a2
        moveq   #K_STYLE,d0
        or.b    d6,d0
        move.b  d0,(a3)+
        bra     .loop
.notstar:
        cmp.b   #'[',d0                         ; [text](target): a link
        bne     .notlink
        tst.w   d7
        bpl     .letter
        cmp.w   #LINKS_MAX,n_links
        bhs     .letter
        move.l  a2,a0
.close: addq.l  #1,a0
        move.b  (a0),d1
        beq     .letter
        cmp.b   #']',d1
        bne.s   .close
        cmp.b   #'(',1(a0)
        bne     .letter
        move.l  a0,a1                           ; its target: to )
        addq.l  #2,a1
        move.l  a1,-(sp)
.paren: move.b  (a1)+,d1
        beq.s   .nolink
        cmp.b   #')',d1
        bne.s   .paren
        move.l  a1,link_after
        move.l  a0,link_close
        move.l  (sp)+,a0                        ; the target, kept
        move.w  n_links,d1
        mulu.w  #LINK_SIZE,d1
        move.l  links,a1
        add.l   d1,a1
        move.l  #LINK_SIZE-2,d1
.target:
        move.b  (a0)+,d0
        cmp.b   #')',d0
        beq.s   .kept
        move.b  d0,(a1)+
        dbf     d1,.target
.kept:  clr.b   (a1)
        move.w  n_links,d7
        addq.w  #1,n_links
        move.b  #K_LINK,(a3)+
        move.w  d7,d0
        lsr.w   #7,d0
        addq.b  #1,d0
        move.b  d0,(a3)+
        move.w  d7,d0
        and.w   #127,d0
        addq.b  #1,d0
        move.b  d0,(a3)+
        addq.l  #1,a2                           ; (past its [)
        bra     .loop
.nolink:
        addq.l  #4,sp
        bra.s   .letter
.notlink:
        cmp.b   #92,d0                          ; \x : x as it is
        bne.s   .letter
        move.b  1(a2),d1
        beq.s   .letter
        addq.l  #1,a2
        move.b  d1,d0
.letter:
        cmp.b   #K_STYLE+7,d0                   ; (no codes from the text)
        bls.s   .skip
        move.b  d0,(a3)+
.skip:  addq.l  #1,a2
        bra     .loop
.done:  move.l  a3,wend
        rts

; → D0: how wide the letters are now (a few of them measured): the font's mark, to see it change by
md_letters:
        movem.l d1/a0,-(sp)
        lea     txt_letters,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        movem.l (sp)+,d1/a0
        rts
txt_letters:    dc.b    "Mail now 0",0
        even

; → D5: the word in wbuf's width, from the style s0
word_width:
        movem.l d0-d3/a0-a1,-(sp)
        moveq   #0,d5
        move.w  s0,d3
        lea     wbuf,a0
.seg:   lea     seg_buf,a1
.byte:  cmp.l   wend,a0
        bhs.s   .flush
        move.b  (a0),d0
        cmp.b   #K_LINK,d0
        beq.s   .flush
        cmp.b   #K_UNLINK,d0
        beq.s   .flush
        cmp.b   #K_STYLE+7,d0
        bls.s   .flush
        move.b  d0,(a1)+
        addq.l  #1,a0
        bra.s   .byte
.flush: cmp.l   #seg_buf,a1                     ; the part in one style: measured
        beq.s   .code
        clr.b   (a1)
        movem.l a0,-(sp)
        lea     seg_buf,a0
        move.l  d3,d1
        and.l   #3,d1
        rom     ROM_GFXTEXTW
        add.l   d0,d5
        movem.l (sp)+,a0
.code:  cmp.l   wend,a0
        bhs.s   .done
        move.b  (a0)+,d0
        cmp.b   #K_LINK,d0
        bne.s   .unlink
        addq.l  #2,a0
        bra.s   .seg
.unlink:
        cmp.b   #K_UNLINK,d0
        beq.s   .seg
        and.w   #7,d0
        move.w  d0,d3
        bra.s   .seg
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; → D4: a space's width, in the style s0
space_width:
        movem.l d0-d1/a0,-(sp)
        lea     txt_space,a0
        moveq   #0,d1
        move.w  s0,d1
        and.l   #3,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d4
        movem.l (sp)+,d0-d1/a0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

; → D0: the first row seen
top_row:
        movem.l d1-d2/a0,-(sp)
        moveq   #0,d0
        move.l  row_y,a0
        move.l  scroll,d2
.row:   cmp.w   nrows,d0
        bhs.s   .done
        move.l  (a0)+,d1
        cmp.l   d2,d1
        bge.s   .done
        addq.l  #1,d0
        bra.s   .row
.done:  movem.l (sp)+,d1-d2/a0
        rts

; The scroll kept within what there is
clamp_scroll:
        movem.l d0-d1,-(sp)
        bsr     body_h                          ; → D1
        move.l  total_h,d0
        add.l   #MARGIN,d0
        sub.l   d1,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.l   scroll,d0
        bge.s   .least
        move.l  d0,scroll
.least: tst.l   scroll
        bpl.s   .done
        clr.l   scroll
.done:  movem.l (sp)+,d0-d1
        rts

; → D1: the text's height (the window less its buttons)
body_h: moveq   #0,d1
        move.w  win_h,d1
        sub.l   #BAR_H,d1
        rts

; Where it is in the text: a thin bar at the right, its thumb as large as what is seen
draw_place:
        bsr     body_h
        move.l  d1,d6
        move.l  total_h,d7
        add.l   #MARGIN,d7
        cmp.l   d6,d7
        ble.s   .done
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #SB_W,d1
        moveq   #BAR_H,d2
        moveq   #SB_W,d3
        move.l  d6,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        move.l  d6,d4                           ; its thumb: seen² / all, at scroll · seen / all
        mulu.l  d6,d4
        divu.l  d7,d4
        cmp.l   #16,d4
        bge.s   .big
        moveq   #16,d4
.big:   move.l  scroll,d2
        mulu.l  d6,d2
        divu.l  d7,d2
        add.l   #BAR_H,d2
        addq.l  #2,d1
        moveq   #SB_W-4,d3
        moveq   #C_THUMB,d5
        rom     ROM_GFXFILL
.done:  rts

; The rows seen, each with its codes: the styles, the links (each one's place kept, to be pressed)
draw_rows:
        moveq   #0,d1                           ; (cut to the text's place)
        moveq   #BAR_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #SB_W,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        clr.w   n_lrects
        bsr     top_row
        move.l  d0,d7
        tst.l   d7                              ; (the row before, if it is seen in part)
        beq.s   .row
        subq.l  #1,d7
.row:   cmp.w   nrows,d7
        bhs     .done
        move.l  d7,d0
        lsl.l   #2,d0
        move.l  row_y,a0
        move.l  (a0,d0.l),d6
        sub.l   scroll,d6
        add.l   #BAR_H,d6                       ; its top
        moveq   #0,d0
        move.w  win_h,d0
        cmp.l   d0,d6
        bge     .done
        move.l  d7,d0
        lsl.l   #2,d0
        move.l  row_off,a0
        move.l  (a0,d0.l),a4                    ; its bytes
        bsr     draw_row
        addq.l  #1,d7
        bra     .row
.done:  moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        rts

; The row A4 at D6: its ground (code, a line, a square), then its text a part at a time
draw_row:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d0
        move.b  (a4)+,d0                        ; its height …
        move.l  d0,row_h
        moveq   #0,d0
        move.b  (a4)+,d0                        ; … flags …
        move.w  d0,row_flags
        move.w  (a4)+,d0                        ; … indent
        ext.l   d0
        add.l   #MARGIN,d0
        move.l  d0,d7                           ; the letters' x
        btst    #6,row_flags+1                  ; a picture's rows: its pixels, and where its link is pressed
        beq.s   .notpic
        move.l  (a4)+,a0
        moveq   #0,d3
        move.w  (a4)+,d3
        move.w  (a4)+,d5
        move.l  d7,d1
        move.l  d6,d2
        move.l  row_h,d4
        rom     ROM_GFXPICTURE
        tst.w   d5
        beq     .done
        cmp.w   #LRECTS_MAX,n_lrects
        bhs     .done
        move.w  n_lrects,d0
        mulu.w  #12,d0
        lea     lrects,a0
        add.l   d0,a0
        move.w  d7,(a0)+                        ; x0, y0, x1, y1, the link
        move.w  d6,(a0)+
        add.w   d3,d7
        move.w  d7,(a0)+
        add.l   row_h,d6
        move.w  d6,(a0)+
        subq.w  #1,d5
        move.w  d5,(a0)+
        addq.w  #1,n_lrects
        bra     .done
.notpic:
        btst    #0,row_flags+1                  ; code: on grey
        beq.s   .notcode
        moveq   #MARGIN-4,d1
        move.l  d6,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #(MARGIN*2)+SB_W-8,d3
        move.l  row_h,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
.notcode:
        btst    #5,row_flags+1                  ; a line across
        beq.s   .notrule
        moveq   #MARGIN,d1
        move.l  d6,d2
        add.l   #GAP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #(MARGIN*2)+SB_W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
.notrule:
        btst    #1,row_flags+1                  ; a list's item: its square
        beq.s   .notbullet
        move.l  d7,d1
        sub.l   #9,d1
        move.l  d6,d2
        addq.l  #5,d2
        moveq   #4,d3
        moveq   #4,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
.notbullet:
        btst    #2,row_flags+1                  ; a chapter's heading: a line under it
        beq.s   .notone
        moveq   #MARGIN,d1
        move.l  d6,d2
        add.l   row_h,d2
        subq.l  #3,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #(MARGIN*2)+SB_W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
.notone:
        move.l  d6,d2                           ; the letters' top: low in a heading's row
        add.l   row_h,d2
        sub.l   #FONT_H+3,d2
        btst    #0,row_flags+1
        beq.s   .top
        addq.l  #1,d2
.top:   move.l  d2,text_y
        moveq   #0,d6                           ; the style …
        moveq   #-1,d5                          ; … the link
.seg:   lea     seg_buf,a1
.byte:  move.b  (a4),d0
        beq.s   .flush
        cmp.b   #K_STYLE+7,d0
        bls.s   .flush
        move.b  d0,(a1)+
        addq.l  #1,a4
        bra.s   .byte
.flush: cmp.l   #seg_buf,a1
        beq.s   .code
        clr.b   (a1)
        bsr     draw_seg
.code:  move.b  (a4)+,d0
        beq.s   .done
        cmp.b   #K_LINK,d0
        bne.s   .unlink
        moveq   #0,d5
        move.b  (a4)+,d5
        subq.b  #1,d5
        lsl.w   #7,d5
        moveq   #0,d0
        move.b  (a4)+,d0
        subq.b  #1,d0
        or.w    d0,d5
        bra.s   .seg
.unlink:
        cmp.b   #K_UNLINK,d0
        bne.s   .style
        moveq   #-1,d5
        bra.s   .seg
.style: and.w   #7,d0
        move.w  d0,d6
        bra.s   .seg
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; seg_buf drawn at D7 (moved on), its style D6, its link D5 (−1 none): code on grey, a link in the
; accent, underlined, and kept to be pressed
draw_seg:
        movem.l d0-d6/a0,-(sp)
        move.w  d5,seg_link
        moveq   #C_TEXT,d3                      ; its colour: the accent for a link and a section's
        tst.w   d5                              ; heading, dim in italic
        bpl.s   .accent
        btst    #2,d6
        beq.s   .heading
        moveq   #C_TEXTDIM,d3
        bra.s   .coloured
.heading:
        btst    #3,row_flags+1
        beq.s   .coloured
.accent:
        moveq   #C_ACCENT,d3
.coloured:
        move.l  d3,seg_colour
        moveq   #0,d4
        move.w  d6,d4
        and.w   #3,d4                           ; (bold, fixed)
        btst    #1,d6                           ; code in a paragraph: on grey
        beq.s   .text
        btst    #0,row_flags+1
        bne.s   .text
        lea     seg_buf,a0
        move.l  d4,d1
        rom     ROM_GFXTEXTW
        move.l  d7,d1
        subq.l  #1,d1
        move.l  text_y,d2
        subq.l  #1,d2
        move.l  d0,d3
        addq.l  #2,d3
        moveq   #FONT_H+2,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        move.l  seg_colour,d3
        moveq   #0,d4
        move.w  d6,d4
        and.w   #3,d4
.text:  lea     seg_buf,a0
        move.l  d7,d1
        move.l  text_y,d2
        rom     ROM_GFXTEXT                     ; → D0 after it
        move.l  d0,seg_x
        tst.w   seg_link                        ; a link: underlined, its place kept
        bmi.s   .moved
        move.l  d7,d1
        move.l  text_y,d2
        add.l   #FONT_H,d2
        move.l  seg_x,d3
        sub.l   d7,d3
        moveq   #1,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        cmp.w   #LRECTS_MAX,n_lrects
        bhs.s   .moved
        move.w  n_lrects,d0
        mulu.w  #12,d0
        lea     lrects,a0
        add.l   d0,a0
        move.w  d7,(a0)+                        ; x0, y0, x1, y1, the link
        move.l  text_y,d0
        subq.l  #2,d0
        move.w  d0,(a0)+
        move.l  seg_x,d0
        move.w  d0,(a0)+
        move.l  text_y,d0
        add.l   #FONT_H+2,d0
        move.w  d0,(a0)+
        move.w  seg_link,(a0)+
        addq.w  #1,n_lrects
.moved: move.l  seg_x,d7
        movem.l (sp)+,d0-d6/a0
        rts

; Z set if the texts A0 and A1 are the same
same_text:
        movem.l d0/a0-a1,-(sp)
.cmp:   move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .done
        tst.b   d0
        bne.s   .cmp
.done:  movem.l (sp)+,d0/a0-a1
        rts

        data

txt_picture:    dc.b    "Picture:",0
txt_cellgap:    dc.b    $C2,$A0,$C2,$A0,0               ; (two spaces that stay: between a table's cells)
txt_space:      dc.b    " ",0
        even

        bss

fbuf:           ds.l    1                       ; the text (the app's) …
rows:           ds.l    1                       ; … its rows …
row_off:        ds.l    1                       ; … where each starts …
row_src:        ds.l    1               ; … and where in the text each is from (the line being read then)
src_now:        ds.l    1               ; the line being read
md_pictures:    ds.l    1               ; the app's routine that has the pictures (0: none)
row_y:          ds.l    1                       ; … and its y …
links:          ds.l    1                       ; … the links' targets …
heads:          ds.l    1                       ; … and its headings
rp:             ds.l    1                       ; the rows: where the next goes …
total_h:        ds.l    1                       ; … and all their height
scroll:         ds.l    1
link_close:     ds.l    1                       ; a link being read: its ] …
link_after:     ds.l    1                       ; … and after its (target)
wend:           ds.l    1
row_h:          ds.l    1                       ; (a row being drawn …
seg_x:          ds.l    1                       ; … a part of it …
seg_colour:     ds.l    1
seg_link:       ds.w    1                       ; … its link)
text_y:         ds.l    1
nrows:          ds.w    1
n_links:        ds.w    1
n_heads:        ds.w    1
para_len:       ds.w    1
para_kind:      ds.w    1
para_indent:    ds.w    1
para_style:     ds.w    1
para_flags:     ds.w    1
para_h:         ds.w    1
last_gap:       ds.w    1
in_code:        ds.w    1
cur_x:          ds.w    1
right:          ds.w    1
row_empty:      ds.w    1
row_open:       ds.w    1
row_flags:      ds.w    1
pend_space:     ds.w    1
s0:             ds.w    1                       ; a word's style and link at its start
l0:             ds.w    1
laid_w:         ds.w    1
laid_font:      ds.w    1                       ; (md_letters' when it was laid out)
win_w:          ds.w    1
win_h:          ds.w    1
n_lrects:       ds.w    1
lrects:         ds.b    LRECTS_MAX*12
line_buf:       ds.b    LINE_MAX
cell_buf:       ds.b    LINE_MAX
para_text:      ds.b    PARA_MAX
wbuf:           ds.b    WORD_MAX
seg_buf:        ds.b    WORD_MAX+LINE_MAX
        even

        text
