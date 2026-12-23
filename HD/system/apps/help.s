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

        include "../markdown.i"

W               equ     540                     ; its contents' size, at first
H               equ     300
BAR_H           equ     30                      ; its buttons
PATH            equ     192
FILE_MAX        equ     $20000                  ; a chapter's text, at most
CH_MAX          equ     48                      ; the chapters …
CH_SIZE         equ     96                      ; … each its file's name (32) and its title
CH_TITLE        equ     32
HIST_N          equ     24                      ; the way back
HIST_SIZE       equ     (PATH+8)

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (FILE_MAX+16)+MD_MEMORY
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_SIZE|APPK_SYSTEM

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
        bsr     md_init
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

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   bsr     md_size                         ; (another width: laid out again, at the same row)
        bsr     draw_bar
        bsr     md_draw
        bra     none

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
.link:  bsr     md_link_at
        tst.l   d0
        bpl     follow
        bra     none

; The wheel: three rows a step
wheel:  bsr     md_wheel
        bra     redraw

; Keys: the arrows, Page Up and Down, Home, End and Space scroll; ← and → the chapter before and
; after; Backspace back
key:    bsr     md_key
        tst.l   d0
        bne     redraw
        tst.l   d1
        bne     none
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

        include "../markdown.s"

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
edit_exts:      dc.b    "s",0,"bas",0,"i",0,"md",0,"txt",0,"py",0,"inc",0,0
        even
icon_pic:       incbin  "help_icon.bin"

        bss

n_ch:           ds.w    1
chap:           ds.w    1                       ; the chapter shown, −1 none
hist_n:         ds.w    1
ent_buf:        ds.b    64
doc_path:       ds.b    PATH
path_buf:       ds.b    PATH*2
anchor:         ds.b    LINK_SIZE
head_buf:       ds.b    260
chapters:       ds.b    CH_MAX*CH_SIZE
hist:           ds.b    HIST_N*HIST_SIZE
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
