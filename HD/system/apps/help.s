; Help: the manual, read in NovaOS, an app (see the manual's Apps).
;
; Its chapters are on the drive, in /system/manual (the Markdown files of docs/manual, copied there
; by tools/build_manual.py). It opens on the contents; a chapter is laid out as it is read: its
; headings, its paragraphs (bold, italic, code and links in them) broken where the window ends, its
; lists, its tables (a paragraph a row, the first cell bold) and its code (each letter as wide as
; the others, on grey). A link goes to its chapter, at its heading; one to an example on the drive
; opens it (a source in the editor). Contents, Back, < and > (the chapter before and after) are
; at the top; the wheel, the arrows, Page Up and Down, Home, End and Space scroll; ← and → go to
; the chapter before and after, Backspace back. A Markdown file dropped on it is shown too.
;
; Build:  rmac -p -m68040 -i../../../sdk -o help.app help.s

        include "nova68.i"

W               equ     540                     ; its contents' size, at first
H               equ     300
BAR_H           equ     30                      ; its buttons
MARGIN          equ     14
SB_W            equ     8                       ; where it is: a thin bar at the right
LINE_H          equ     13                      ; a row of text …
CODE_H          equ     12                      ; … of code …
GAP_H           equ     6                       ; … between paragraphs …
H1_H            equ     28                      ; … and the headings'
H2_H            equ     22
H3_H            equ     18
FONT_H          equ     10
PATH            equ     128
FILE_MAX        equ     $20000                  ; a chapter's text, at most
ROWS_MEM        equ     $100000                 ; its rows, as they are laid out
ROWS_MAX        equ     16000
LINKS_MAX       equ     600
LINK_SIZE       equ     96                      ; a link's target
HEADS_MAX       equ     400
HEAD_SIZE       equ     64                      ; a heading: its row.l, its name as links have it
CH_MAX          equ     48                      ; the chapters …
CH_SIZE         equ     96                      ; … each its file's name (32) and its title
CH_TITLE        equ     32
HIST_N          equ     24                      ; the way back
HIST_SIZE       equ     (PATH+8)
PARA_MAX        equ     8192
LINE_MAX        equ     1024
WORD_MAX        equ     400
LRECTS_MAX      equ     160                     ; the links seen: where they are

; In a row: its height.b, flags.b, indent.w, then its text with these codes in it
K_LINK          equ     5                       ; a link from here: its number, two bytes (each + 1)
K_UNLINK        equ     6                       ; … to here
K_STYLE         equ     $10                     ; the style from here: K_STYLE | S_…
S_BOLD          equ     1                       ; (= STYLE_BOLD)
S_CODE          equ     2                       ; (= STYLE_FIXED)
S_EMPH          equ     4                       ; (italic: dim)
F_CODE          equ     1                       ; a row of code: on grey
F_BULLET        equ     2                       ; a list's item: a square before it
F_H1            equ     4
F_H2            equ     8
F_H3            equ     16
F_RULE          equ     32                      ; a line across

; Paragraphs' kinds
P_TEXT          equ     1
P_LIST          equ     2
P_QUOTE         equ     3
P_HEAD          equ     4
P_TABLE         equ     5

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16

KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (FILE_MAX+16)+ROWS_MEM+(ROWS_MAX*8)+(LINKS_MAX*LINK_SIZE)+(HEADS_MAX*HEAD_SIZE)
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_SIZE

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: its memory shared out, the chapters found, the contents shown
open:   lea     room,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX+16,a0
        move.l  a0,rows
        add.l   #ROWS_MEM,a0
        move.l  a0,row_off
        add.l   #ROWS_MAX*4,a0
        move.l  a0,row_y
        add.l   #ROWS_MAX*4,a0
        move.l  a0,links
        add.l   #LINKS_MAX*LINK_SIZE,a0
        move.l  a0,heads
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     read_chapters
        clr.w   hist_n
        bsr     show_contents
        bra     none

; A Markdown file dropped on it: shown
file:   move.l  d1,a0
        sub.l   a1,a1
        bsr     go
        bra     redraw

; ── The chapters ────────────────────────────────────────────────────────────

; The manual's chapters (their files, in order) and each one's title (its first line, "# …")
read_chapters:
        movem.l d0-d2/a0-a2,-(sp)
        clr.w   n_ch
        moveq   #0,d2
.entry: cmp.w   #CH_MAX,n_ch
        bhs     .done
        move.l  #txt_mandir,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  #ent_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .done
        addq.l  #1,d2
        tst.l   ent_buf                         ; (a folder: not one)
        bmi.s   .entry
        lea     ent_buf+8,a0                    ; a .md
        bsr     length
        cmp.l   #4,d0
        blo.s   .entry
        cmp.l   #31,d0
        bhs.s   .entry
        lea     -3(a0,d0.l),a1
        cmp.b   #'.',(a1)+
        bne.s   .entry
        cmp.b   #'m',(a1)+
        bne.s   .entry
        cmp.b   #'d',(a1)
        bne.s   .entry
        move.w  n_ch,d0                         ; its name
        mulu.w  #CH_SIZE,d0
        lea     chapters,a2
        add.l   d0,a2
        lea     ent_buf+8,a0
        move.l  a2,a1
        bsr     copy_str
        lea     path_buf,a1                     ; its first line: its title
        lea     txt_mandir,a0
        bsr     copy_str
        lea     ent_buf+8,a0
        bsr     copy_str
        lea     path_buf,a0
        lea     head_buf,a1
        move.l  #255,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     .entry
        lea     head_buf,a0
        clr.b   (a0,d0.l)
.hash:  cmp.b   #'#',(a0)
        bne.s   .sp
        addq.l  #1,a0
        bra.s   .hash
.sp:    cmp.b   #' ',(a0)
        bne.s   .title
        addq.l  #1,a0
        bra.s   .sp
.title: lea     CH_TITLE(a2),a1
        moveq   #CH_SIZE-CH_TITLE-2,d1
.cp:    move.b  (a0)+,d0
        beq.s   .cut
        cmp.b   #10,d0
        beq.s   .cut
        cmp.b   #13,d0
        beq.s   .cut
        move.b  d0,(a1)+
        dbf     d1,.cp
.cut:   clr.b   (a1)
        addq.w  #1,n_ch
        bra     .entry
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The contents, made as Markdown and laid out: each part a heading, each chapter a link to it
show_contents:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  fbuf,a1
        lea     txt_cont_head,a0
        bsr     copy_str
        moveq   #0,d1
.ch:    cmp.w   n_ch,d1
        bhs.s   .made
        move.w  d1,d0
        mulu.w  #CH_SIZE,d0
        lea     chapters,a2
        add.l   d0,a2
        lea     CH_TITLE(a2),a0
        cmp.b   #'P',(a0)                       ; "Part: Part 1 – …": a heading
        bne.s   .link
        cmp.b   #':',4(a0)
        bne.s   .link
        addq.l  #6,a0
        move.l  a0,-(sp)
        lea     txt_part,a0
        bsr     copy_str
        move.l  (sp)+,a0
        bsr     copy_str
        lea     txt_nl2,a0
        bsr     copy_str
        bra.s   .next
.link:  lea     txt_item,a0                     ; "- [title](name)"
        bsr     copy_str
        lea     CH_TITLE(a2),a0
        bsr     copy_str
        lea     txt_mid,a0
        bsr     copy_str
        move.l  a2,a0
        bsr     copy_str
        lea     txt_end,a0
        bsr     copy_str
.next:  addq.w  #1,d1
        bra.s   .ch
.made:  clr.b   (a1)
        clr.b   doc_path
        move.w  #-1,chap
        bsr     layout
        clr.l   scroll
        lea     txt_contents,a0
        bsr     set_title
        movem.l (sp)+,d0-d1/a0-a2
        rts

; ── Going about ─────────────────────────────────────────────────────────────

; To the document A0 (its path from the drive's top; 0: the contents), at the heading A1 (or 0):
; where it was kept to come back to
go:     movem.l d0/a0-a1,-(sp)
        bsr     hist_push
        movem.l (sp),d0/a0-a1
        cmp.l   #0,a0
        bne.s   .doc
        bsr     show_contents
        bra.s   .done
.doc:   bsr     open_doc
        beq.s   .done
        bsr     hist_drop                       ; (it could not be read: not gone)
        bsr     beep
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The document A0 read and laid out, at the heading A1 (or its top) → Z set if it was
open_doc:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  a0,a2
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .fail
        move.l  fbuf,a0
        clr.b   (a0,d0.l)
        move.l  a2,a0
        lea     doc_path,a1
        bsr     copy_str
        bsr     find_chapter
        bsr     layout
        clr.l   scroll
        movem.l (sp),d0-d1/a0-a1
        cmp.l   #0,a1
        beq.s   .titled
        move.l  a1,a0
        bsr     to_heading
.titled:
        bsr     doc_title
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; chap: the chapter doc_path is (−1 if it is no chapter)
find_chapter:
        movem.l d0-d1/a0-a1,-(sp)
        move.w  #-1,chap
        lea     doc_path,a0                     ; in the manual's folder?
        lea     txt_mandir,a1
.dir:   move.b  (a1)+,d0
        beq.s   .name
        cmp.b   (a0)+,d0
        bne.s   .done
        bra.s   .dir
.name:  moveq   #0,d1
.ch:    cmp.w   n_ch,d1
        bhs.s   .done
        move.w  d1,d0
        mulu.w  #CH_SIZE,d0
        lea     chapters,a1
        add.l   d0,a1
        bsr     same_text
        beq.s   .found
        addq.w  #1,d1
        bra.s   .ch
.found: move.w  d1,chap
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The window's title: the chapter's, or the file's name
doc_title:
        movem.l d0/a0,-(sp)
        move.w  chap,d0
        bmi.s   .file
        mulu.w  #CH_SIZE,d0
        lea     chapters+CH_TITLE,a0
        add.l   d0,a0
        bsr     set_title
        bra.s   .done
.file:  lea     doc_path,a0
        bsr     last_part
        bsr     set_title
.done:  movem.l (sp)+,d0/a0
        rts

; The way back: where it is now kept
hist_push:
        movem.l d0/a0-a1,-(sp)
        cmp.w   #HIST_N,hist_n
        blo.s   .room
        lea     hist,a1                         ; (full: the oldest forgotten)
        lea     HIST_SIZE(a1),a0
        move.w  #((HIST_N-1)*HIST_SIZE)/4-1,d0
.down:  move.l  (a0)+,(a1)+
        dbf     d0,.down
        subq.w  #1,hist_n
.room:  move.w  hist_n,d0
        mulu.w  #HIST_SIZE,d0
        lea     hist,a1
        add.l   d0,a1
        move.l  scroll,PATH(a1)
        lea     doc_path,a0
        bsr     copy_str
        addq.w  #1,hist_n
        movem.l (sp)+,d0/a0-a1
        rts

hist_drop:
        tst.w   hist_n
        beq.s   .done
        subq.w  #1,hist_n
.done:  rts

; Back: where it was before
back:   tst.w   hist_n
        beq     beep_none
        subq.w  #1,hist_n
        move.w  hist_n,d0
        mulu.w  #HIST_SIZE,d0
        lea     hist,a2
        add.l   d0,a2
        move.l  PATH(a2),-(sp)
        tst.b   (a2)
        bne.s   .doc
        bsr     show_contents
        bra.s   .there
.doc:   move.l  a2,a0
        lea     path_buf,a1                     ; (hist is not where it is read from)
        bsr     copy_str
        lea     path_buf,a0
        sub.l   a1,a1
        bsr     open_doc
.there: move.l  (sp)+,scroll
        bra     redraw

; The chapter before (D0 = −1) or after (1)
step:   move.w  chap,d1
        bpl.s   .from
        moveq   #-1,d1                          ; (the contents: from before the first)
        tst.w   d0
        bpl.s   .from
        move.w  n_ch,d1
.from:  add.w   d0,d1
        bmi     beep_none
        cmp.w   n_ch,d1
        bhs     beep_none
        move.w  d1,d0
        mulu.w  #CH_SIZE,d0
        lea     path_buf,a1
        lea     txt_mandir,a0
        bsr     copy_str
        lea     chapters,a0
        add.l   d0,a0
        bsr     copy_str
        lea     path_buf,a0
        sub.l   a1,a1
        bsr     go
        bra     redraw

; Link D0 followed: a heading here (#…), a chapter (x.md, x.md#…), or a file on the drive
; (../../HD/…: a text or a source in the editor, the rest as a double-click opens it)
follow: move.w  d0,d1
        mulu.w  #LINK_SIZE,d1
        move.l  links,a2
        add.l   d1,a2
        cmp.b   #'#',(a2)                       ; a heading here
        bne.s   .other
        lea     1(a2),a0
        bsr     to_heading
        bra     redraw
.other: lea     txt_hd,a1                       ; on the drive
        move.l  a2,a0
        bsr     starts
        bne.s   .doc
        lea     path_buf,a1
        move.b  #'/',(a1)+
        bsr     copy_str                        ; (A0 after ../../HD/)
        lea     path_buf,a0
        bsr     ext_of                          ; a text or a source: the editor; the rest opened
        lea     edit_exts,a1
        bsr     in_list
        beq.s   .edit
        lea     path_buf,a0
        move.l  #APP_OPEN|APP_REDRAW,d0
        rts
.edit:  lea     path_buf,a0
        move.l  #APP_EDIT|APP_REDRAW,d0
        rts
.doc:   move.l  a2,a0                           ; a chapter: beside this one
.slash: move.b  (a0)+,d0
        beq.s   .md
        cmp.b   #'/',d0                         ; (another folder: not one of these)
        beq     beep_none
        cmp.b   #'#',d0
        bne.s   .slash
.md:    lea     path_buf,a1                     ; its path: this document's folder, its name
        lea     doc_path,a0
        tst.b   (a0)
        bne.s   .dir
        lea     txt_mandir,a0
.dir:   bsr     copy_str
.back:  cmp.l   #path_buf,a1
        bls.s   .named
        cmp.b   #'/',-1(a1)
        beq.s   .named
        subq.l  #1,a1
        bra.s   .back
.named: move.l  a2,a0                           ; its name, and its heading after #
        clr.b   anchor
.name:  move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #'#',d0
        beq.s   .anchor
        move.b  d0,(a1)+
        bra.s   .name
.anchor:
        clr.b   (a1)
        lea     anchor,a1
        bsr     copy_str
        bra.s   .open
.ended: clr.b   (a1)
.open:  lea     path_buf,a0
        lea     anchor,a1
        tst.b   (a1)
        bne.s   .with
        sub.l   a1,a1
.with:  bsr     go
        bra     redraw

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
.notpic:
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
        bsr     flush_para                      ; ![caption](…): its caption, dim
        move.w  #P_TEXT,para_kind
        clr.w   para_indent
        move.w  #S_EMPH,para_style
        clr.w   para_flags
        move.w  #LINE_H,para_h
        move.l  a0,-(sp)
        lea     txt_picture,a0
        bsr     para_add
        move.l  (sp)+,a0
        addq.l  #2,a0
        lea     line_buf,a1                     ; (the caption: to its ])
.cap:   move.b  (a0)+,d0
        beq.s   .capped
        cmp.b   #']',d0
        beq.s   .capped
        move.b  d0,(a1)+
        bra.s   .cap
.capped:
        clr.b   (a1)
        lea     line_buf,a0
        bsr     para_add
        bsr     flush_para
        bra     .line
.end:   bsr     flush_para
        movem.l (sp)+,d0-d7/a0-a6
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
        bhs.s   .full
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
        moveq   #LINK_SIZE-2,d1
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

draw:   move.w  d1,win_w
        move.w  d2,win_h
        cmp.w   laid_w,d1                       ; another width: laid out again, at the same row
        beq.s   .laid
        bsr     top_row                         ; → D0
        move.l  d0,-(sp)
        bsr     layout
        move.l  (sp)+,d0
        cmp.w   nrows,d0
        bhs.s   .laid
        lsl.l   #2,d0
        move.l  row_y,a0
        move.l  (a0,d0.l),scroll
.laid:  bsr     clamp_scroll
        bsr     draw_bar
        bsr     draw_rows
        bsr     draw_place
        bra     none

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

; Its buttons: Contents, Back, < and >, the title after them, a line under them
draw_bar:
        moveq   #3,d7
.btn:   bsr     button_place                    ; → D1 … D4, A0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        dbf     d7,.btn
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        subq.l  #8,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        lea     title,a0
        move.l  #222,d1
        moveq   #10,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; Button D7 (0 Contents, 1 Back, 2 <, 3 >) → D1 … D4 its place, A0 its label
button_place:
        lea     buttons,a0
        move.w  d7,d0
        lsl.w   #3,d0
        moveq   #0,d1
        move.w  (a0,d0.w),d1
        moveq   #4,d2
        moveq   #0,d3
        move.w  2(a0,d0.w),d3
        moveq   #22,d4
        move.l  4(a0,d0.w),a0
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

; ── Pressed, typed, scrolled ───────────────────────────────────────────────

; Pressed at D1, D2: a button, or a link
press:  move.l  d1,d5
        move.l  d2,d6
        cmp.l   #BAR_H,d6
        bge.s   .link
        moveq   #3,d7
.btn:   bsr     button_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .button
        dbf     d7,.btn
        bra     none
.button:
        tst.w   d7
        bne.s   .back
        tst.b   doc_path                        ; Contents
        beq     none
        sub.l   a0,a0
        bsr     go
        bra     redraw
.back:  cmp.w   #1,d7
        beq     back
        moveq   #-1,d0                          ; < or >
        cmp.w   #2,d7
        beq     step
        moveq   #1,d0
        bra     step
.link:  lea     lrects,a0
        move.w  n_lrects,d0
        bra.s   .test
.each:  cmp.w   (a0),d5
        blt.s   .next
        cmp.w   4(a0),d5
        bge.s   .next
        cmp.w   2(a0),d6
        blt.s   .next
        cmp.w   6(a0),d6
        bge.s   .next
        move.w  8(a0),d0
        bra     follow
.next:  lea     12(a0),a0
.test:  dbf     d0,.each
        bra     none

; The wheel: three rows a step
wheel:  muls.w  #LINE_H*3,d1
        add.l   d1,scroll
        bra     redraw

; Keys: the arrows, Page Up and Down, Home, End and Space scroll; ← and → the chapter before and
; after; Backspace back
key:    tst.l   d1
        beq.s   .key
        cmp.l   #' ',d1
        bne     none
        bsr     body_h
        sub.l   #LINE_H*2,d1
        add.l   d1,scroll
        bra     redraw
.key:   cmp.w   #KEY_UP,d2
        bne.s   .notup
        sub.l   #LINE_H,scroll
        bra     redraw
.notup: cmp.w   #KEY_DOWN,d2
        bne.s   .notdown
        add.l   #LINE_H,scroll
        bra     redraw
.notdown:
        cmp.w   #KEY_PAGEUP,d2
        bne.s   .notpgup
        bsr     body_h
        sub.l   #LINE_H*2,d1
        sub.l   d1,scroll
        bra     redraw
.notpgup:
        cmp.w   #KEY_PAGEDOWN,d2
        bne.s   .notpgdn
        bsr     body_h
        sub.l   #LINE_H*2,d1
        add.l   d1,scroll
        bra     redraw
.notpgdn:
        cmp.w   #KEY_HOME,d2
        bne.s   .nothome
        clr.l   scroll
        bra     redraw
.nothome:
        cmp.w   #KEY_END,d2
        bne.s   .notend
        move.l  total_h,scroll
        bra     redraw
.notend:
        moveq   #-1,d0
        cmp.w   #KEY_LEFT,d2
        beq     step
        moveq   #1,d0
        cmp.w   #KEY_RIGHT,d2
        beq     step
        cmp.w   #KEY_BACKSPACE,d2
        beq     back
        bra     none

; ── Small things ────────────────────────────────────────────────────────────

; Z set if the text A0 starts with A1 → A0 after it if it does
starts: movem.l d0/a1-a2,-(sp)
        move.l  a0,a2
.cmp:   move.b  (a1)+,d0
        beq.s   .yes
        cmp.b   (a2)+,d0
        beq.s   .cmp
        bra.s   .done
.yes:   move.l  a2,a0
.done:  movem.l (sp)+,d0/a1-a2
        rts

; → A0 after the last . of the path A0 (its kind), or at its end
ext_of: movem.l d0/a1,-(sp)
        move.l  a0,a1
.end:   move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a0,a1
        bra.s   .end
.ended: subq.l  #1,a0
        cmp.l   a0,a1
        bhi.s   .done
        move.l  a1,a0
.done:  movem.l (sp)+,d0/a1
        rts

; Z set if the text A0 is one of the list A1 ("a",0,"b",0,0)
in_list:
        movem.l a1,-(sp)
.each:  tst.b   (a1)
        beq.s   .no
        bsr     same_text
        beq.s   .done
.past:  tst.b   (a1)+
        bne.s   .past
        bra.s   .each
.no:    moveq   #1,d0
.done:  movem.l (sp)+,a1
        rts

; The path A0 → A0: its last part
last_part:
        move.l  a1,-(sp)
        move.l  a0,a1
.scan:  tst.b   (a1)
        beq.s   .done
        cmp.b   #'/',(a1)+
        bne.s   .scan
        move.l  a1,a0
        bra.s   .scan
.done:  move.l  (sp)+,a1
        rts

; The window's title: A0, 60 bytes at most
set_title:
        movem.l d0/a0-a1,-(sp)
        lea     title,a1
        moveq   #59,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        movem.l (sp)+,d0/a0-a1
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

; The text A0 into A1, A1 left at its 0
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

; → D0: the bytes of the text A0
length: move.l  a0,-(sp)
        moveq   #-1,d0
.byte:  addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .byte
        move.l  (sp)+,a0
        rts

beep_none:
        bsr     beep
        bra     redraw

; A short sound: something cannot be done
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

        data

; Its buttons: x.w, width.w, label.l
buttons:
        dc.w    8,78
        dc.l    txt_b_contents
        dc.w    90,56
        dc.l    txt_b_back
        dc.w    150,30
        dc.l    txt_b_prev
        dc.w    184,30
        dc.l    txt_b_next

title:          dc.b    "Help",0
                ds.b    64
txt_contents:   dc.b    "Contents",0
txt_b_contents: dc.b    "Contents",0
txt_b_back:     dc.b    "Back",0
txt_b_prev:     dc.b    "<",0
txt_b_next:     dc.b    ">",0
txt_mandir:     dc.b    "/system/manual/",0
txt_hd:         dc.b    "../../HD/",0
txt_cont_head:  dc.b    "# Nova 68",10,10,"The manual, a chapter at a time: a link goes there, ",60,60
                dc.b    " and ",62,62," to the chapters before and after, Back to where it was.",10,10,0
txt_part:       dc.b    10,"## ",0
txt_nl2:        dc.b    10,10,0
txt_item:       dc.b    "- [",0
txt_mid:        dc.b    "](",0
txt_end:        dc.b    ")",10,0
txt_picture:    dc.b    "Picture:",0
txt_cellgap:    dc.b    $C2,$A0,$C2,$A0,0               ; (two spaces that stay: between a table's cells)
txt_space:      dc.b    " ",0
edit_exts:      dc.b    "s",0,"bas",0,"i",0,"md",0,"txt",0,"py",0,"inc",0,0
        even
icon_pic:       incbin  "help_icon.bin"

        bss

fbuf:           ds.l    1                       ; the document's text (in room) …
rows:           ds.l    1                       ; … its rows …
row_off:        ds.l    1                       ; … where each starts …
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
n_ch:           ds.w    1
chap:           ds.w    1                       ; the chapter shown, −1 none
hist_n:         ds.w    1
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
win_w:          ds.w    1
win_h:          ds.w    1
n_lrects:       ds.w    1
lrects:         ds.b    LRECTS_MAX*12
ent_buf:        ds.b    64
doc_path:       ds.b    PATH
path_buf:       ds.b    PATH*2
anchor:         ds.b    LINK_SIZE
head_buf:       ds.b    260
line_buf:       ds.b    LINE_MAX
cell_buf:       ds.b    LINE_MAX
para_text:      ds.b    PARA_MAX
wbuf:           ds.b    WORD_MAX
seg_buf:        ds.b    WORD_MAX+LINE_MAX
chapters:       ds.b    CH_MAX*CH_SIZE
hist:           ds.b    HIST_N*HIST_SIZE
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
