; Archives: what is in an archive, unpacked, and files packed into a zip, an app (see the manual's
; Apps).
;
; The host reads and makes the archives (HOST_ARCLIST, ARCEXTRACT, ARCCREATE): zip, lha, lzx, zoo,
; tar, tgz, gz, 7z, rar, bz2, xz, arc, arj …, and the old computers' disks: the Amiga's ADF (and
; .adz) and DMS, the Atari ST's .ST and .MSA (a packed disk's files, and the whole disk beside them).
; An archive opened (a double-click on one, or dropped on the
; window) is listed: each file's path, size and date. Extract All unpacks it beside the archive,
; in a folder of its own named as it (unless all in it is in one folder already), Extract only the
; rows chosen; the folder is opened when it is done. A click chooses a row, Cmd+click one more,
; Shift+click all between; Up and Down move, Cmd+A chooses all, Return extracts what is chosen, a
; double-click too. The right button (or Ctrl+click) on a row chooses it (unless it is chosen
; already) and has a menu: Extract, Extract All and Select All; with files gathered, Make Zip and
; Clear.
;
; Files and folders dropped on a window with no archive in it are gathered to be packed: Make Zip
; makes Archive.zip of them (named as the one, if it is one) in the folder of the first, and shows
; it; Clear forgets them.
;
; Build:  rmac -p -m68040 -i../../../sdk -o archives.app archives.s

        include "nova68.i"

W               equ     520                     ; its contents' size, at first
H               equ     300
PAD             equ     8
BAR_H           equ     34                      ; its buttons
BTN_Y           equ     6
BTN_H           equ     22
HEAD_H          equ     18                      ; the list's heading: Name, Size, Date
ROW_H           equ     16
STATUS_H        equ     18
SB_W            equ     8
SIZE_W          equ     80                      ; the columns at the right
DATE_W          equ     108
LIST_Y          equ     (BAR_H+HEAD_H)
PATH            equ     256
ENT_MAX         equ     16384                   ; an archive's entries, at most
NAMES_MAX       equ     ENT_MAX*ARC_ENTRY       ; the paths of those chosen, one after the other
PACK_MAX        equ     200                     ; files and folders gathered to be packed

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_ONACCENT      equ     255                     ; text on the accent: white in every look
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
        dc.l    (ENT_MAX*ARC_ENTRY)+NAMES_MAX+ENT_MAX
        dc.l    types
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_SIZE|APPF_DOCS|APPF_RIGHT|APPK_TOOLS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer (A0 a path)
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
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: its memory shared out, nothing in it yet
open:   lea     room,a0
        move.l  a0,ents
        add.l   #ENT_MAX*ARC_ENTRY,a0
        move.l  a0,names
        add.l   #NAMES_MAX,a0
        move.l  a0,chosen
        move.w  #W,win_w
        move.w  #H,win_h
        clr.b   arc_path
        clr.w   n_ents
        clr.w   n_pack
        clr.b   status
        bra     none

; A file given to it (D1 its path): an archive listed; a file or folder dropped that is not one
; (or dropped while files are gathered) gathered to be packed
file:   move.l  d1,a0
        tst.w   n_pack
        bne.s   .gather
        bsr     list_archive
        beq     redraw
        tst.l   d2                              ; (opened, not dropped: it is no archive)
        beq     redraw
        move.l  d1,a0
.gather:
        cmp.w   #PACK_MAX,n_pack
        bhs     beep_none
        clr.b   arc_path                        ; (gathering: no archive shown)
        clr.w   n_ents
        move.w  n_pack,d0
        mulu.w  #PATH,d0
        lea     pack,a1
        add.l   d0,a1
        bsr     copy_str
        addq.w  #1,n_pack
        lea     txt_title,a0
        bsr     set_title
        clr.b   status
        bra     redraw

; ── An archive ──────────────────────────────────────────────────────────────

; The archive A0 listed → Z set if it is one (Z clear: what went wrong in status)
list_archive:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  a0,a2
        move.l  a0,HOST+HOST_ARG0
        move.l  ents,HOST+HOST_ARG1
        move.l  #ENT_MAX*ARC_ENTRY,HOST+HOST_ARG2
        move.l  #HOST_ARCLIST,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .fail
        cmp.l   #ENT_MAX,d0
        bls.s   .count
        move.l  #ENT_MAX,d0
.count: move.w  d0,n_ents
        move.l  a2,a0
        lea     arc_path,a1
        bsr     copy_str
        lea     arc_path,a0
        bsr     last_part
        bsr     set_title
        clr.w   top
        clr.w   anchor
        bsr     choose_none
        clr.b   status
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     error_text                      ; → A0
        lea     status,a1
        bsr     copy_str
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d2/a0-a2
        rts

; → A0: what the host's error D0 means
error_text:
        lea     txt_e_notarc,a0
        cmp.l   #ERR_NOT_ARCHIVE,d0
        beq.s   .done
        lea     txt_e_damaged,a0
        cmp.l   #ERR_DAMAGED,d0
        beq.s   .done
        lea     txt_e_access,a0
        cmp.l   #ERR_ACCESS,d0
        beq.s   .done
        lea     txt_e_exists,a0
        cmp.l   #ERR_EXISTS,d0
        beq.s   .done
        lea     txt_e_nofile,a0
        cmp.l   #ERR_NOT_FOUND,d0
        beq.s   .done
        lea     txt_e_io,a0
.done:  rts

choose_none:
        movem.l d0/a0,-(sp)
        move.l  chosen,a0
        move.w  #ENT_MAX/4-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        movem.l (sp)+,d0/a0
        rts

; → D0: how many rows are chosen
n_chosen:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        move.l  chosen,a0
        move.w  n_ents,d1
        bra.s   .test
.row:   tst.b   (a0)+
        beq.s   .test
        addq.l  #1,d0
.test:  dbf     d1,.row
        movem.l (sp)+,d1/a0
        rts

; Unpacked (D7 = 0: all; 1: the rows chosen) beside the archive, in a folder of its own unless all
; in it is in one: the folder opened
extract:
        tst.b   arc_path
        beq     beep_none
        lea     arc_path,a0                     ; the archive's folder
        lea     dest,a1
        bsr     copy_str
.back:  cmp.l   #dest,a1
        bls.s   .top
        cmp.b   #'/',-(a1)
        bne.s   .back
.top:   clr.b   1(a1)                           ; ("/x.zip": "/")
        cmp.l   #dest,a1
        beq.s   .names
        clr.b   (a1)
.names: moveq   #0,d6                           ; the paths of those chosen
        tst.w   d7
        beq.s   .go
        bsr     n_chosen
        tst.l   d0
        beq     beep_none
        move.l  names,a1
        move.l  ents,a2
        move.l  chosen,a3
        move.w  n_ents,d1
        bra.s   .test
.each:  tst.b   (a3)+
        beq.s   .skip
        lea     ARC_NAME(a2),a0
        bsr     copy_str
        addq.l  #1,a1
.skip:  lea     ARC_ENTRY(a2),a2
.test:  dbf     d1,.each
        clr.b   (a1)
        move.l  names,d6
.go:    move.l  #arc_path,HOST+HOST_ARG0
        move.l  #dest,HOST+HOST_ARG1
        move.l  d6,HOST+HOST_ARG2
        move.l  #2,HOST+HOST_ARG3
        move.l  #HOST_ARCEXTRACT,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .fail
        lea     status,a1                       ; "9 files unpacked into /Music/4mat_4"
        bsr     put_num
        lea     txt_unpacked,a0
        bsr     copy_str
        lea     dest,a0
        bsr     copy_str
        lea     dest,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts
.fail:  bsr     error_text
        lea     status,a1
        bsr     copy_str
        bra     beep_none

; ── Packing ─────────────────────────────────────────────────────────────────

; Make Zip: those gathered packed into Archive.zip (the one's name .zip, if it is one) in the
; folder of the first, Archive 2.zip … if it is there; then it is shown
make_zip:
        tst.w   n_pack
        beq     beep_none
        move.l  names,a1                        ; their paths, one after the other
        moveq   #0,d1
.list:  move.l  d1,d0
        mulu.w  #PATH,d0
        lea     pack,a0
        add.l   d0,a0
        bsr     copy_str
        addq.l  #1,a1
        addq.w  #1,d1
        cmp.w   n_pack,d1
        blo.s   .list
        clr.b   (a1)
        moveq   #1,d7                           ; the number after its name: none, then 2 …
.try:   lea     pack,a0                         ; the first one's folder
        lea     dest,a1
        bsr     copy_str
.back:  cmp.l   #dest,a1
        bls.s   .named
        cmp.b   #'/',-(a1)
        bne.s   .back
        addq.l  #1,a1
.named: lea     txt_archive,a0
        cmp.w   #1,n_pack
        bne.s   .stem
        lea     pack,a0                         ; (one: its own name)
        bsr     last_part
.stem:  bsr     copy_str
        cmp.w   #1,d7
        beq.s   .ext
        move.b  #' ',(a1)+
        move.l  d7,d0
        bsr     put_num
.ext:   lea     txt_zip,a0
        bsr     copy_str
        move.l  #dest,HOST+HOST_ARG0
        move.l  names,HOST+HOST_ARG1
        move.l  #HOST_ARCCREATE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bpl.s   .made
        cmp.l   #ERR_EXISTS,d0
        bne.s   .fail
        addq.l  #1,d7
        cmp.l   #100,d7
        blo     .try
.fail:  bsr     error_text
        lea     status,a1
        bsr     copy_str
        bra     beep_none
.made:  move.l  d0,d7
        clr.w   n_pack
        lea     dest,a0
        bsr     list_archive
        lea     status,a1                       ; "3 files packed into /x/Archive.zip"
        move.l  d7,d0
        bsr     put_num
        lea     txt_packed,a0
        bsr     copy_str
        lea     arc_path,a0
        bsr     copy_str
        move.l  #APP_RELOAD|APP_REDRAW,d0
        rts

clear_pack:
        clr.w   n_pack
        clr.b   status
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     fit_top
        bsr     draw_bar
        tst.b   arc_path
        bne.s   .list
        tst.w   n_pack
        bne.s   .list
        lea     txt_hint1,a0                    ; nothing yet: what it is for
        moveq   #PAD*2,d1
        moveq   #BAR_H-10,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        lea     txt_hint2,a0
        moveq   #BAR_H+10,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_hint3,a0
        moveq   #BAR_H+26,d2
        rom     ROM_GFXTEXT
        bra.s   .status
.list:  bsr     draw_head
        bsr     draw_rows
        bsr     draw_place
.status:
        bsr     draw_status
        bra     none

; Its buttons: Extract All and Extract (an archive), Make Zip and Clear (files gathered); what is in
; it at the right
draw_bar:
        moveq   #1,d7
.btn:   bsr     button_place                    ; → D1 … D4, A0
        cmp.l   #0,a0
        beq.s   .next
        moveq   #0,d5                           ; (the first the default)
        tst.w   d7
        bne.s   .draw
        moveq   #1,d5
.draw:  rom     ROM_GUIBUTTON
.next:  dbf     d7,.btn
        lea     line_buf,a1                     ; "9 files, 401 KB" or "3 to pack"
        clr.b   (a1)
        tst.b   arc_path
        beq.s   .pack
        bsr     totals                          ; → D0 files, D1 bytes
        bsr     put_num
        lea     txt_files,a0
        bsr     copy_str
        move.l  d1,d0
        bsr     put_size
        bra.s   .info
.pack:  move.w  n_pack,d0
        beq.s   .none                           ; (nothing open, nothing gathered: no bar, empty)
        ext.l   d0
        bsr     put_num
        lea     txt_topack,a0
        bsr     copy_str
.info:  lea     line_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   d0,d1
        sub.l   #PAD,d1
        moveq   #BTN_Y+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.line:  moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
.none:  rts

; Button D7 (0 Extract All / Make Zip, 1 Extract / Clear) → D1 … D4 its place, A0 its label (0 none)
button_place:
        moveq   #0,d1
        moveq   #BTN_Y,d2
        moveq   #BTN_H,d4
        lea     txt_b_all,a0
        move.l  #PAD,d1
        moveq   #96,d3
        tst.b   arc_path
        bne.s   .which
        lea     txt_b_zip,a0
        tst.w   n_pack
        bne.s   .which
        sub.l   a0,a0
        rts
.which: tst.w   d7
        beq.s   .done
        add.l   #96+8,d1
        moveq   #80,d3
        lea     txt_b_one,a0
        tst.b   arc_path
        bne.s   .done
        lea     txt_b_clear,a0
.done:  rts

; → D0: the files, D1: their bytes
totals: movem.l d2/a0,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        move.l  ents,a0
        move.w  n_ents,d2
        bra.s   .test
.each:  tst.l   ARC_SIZE(a0)
        bmi.s   .next
        addq.l  #1,d0
        add.l   ARC_SIZE(a0),d1
.next:  lea     ARC_ENTRY(a0),a0
.test:  dbf     d2,.each
        movem.l (sp)+,d2/a0
        rts

; The list's heading: Name, Size, Date (an archive's), Name (files gathered)
draw_head:
        moveq   #0,d1
        moveq   #BAR_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #HEAD_H,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        lea     txt_h_name,a0
        moveq   #PAD+2,d1
        moveq   #BAR_H+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        tst.b   arc_path
        beq.s   .done
        lea     txt_h_size,a0
        bsr     size_x                          ; → D1
        rom     ROM_GFXTEXT
        lea     txt_h_date,a0
        bsr     date_x
        rom     ROM_GFXTEXT
.done:  rts

; → D1: the Size column's x, D1: the Date column's
size_x: bsr     date_x
        sub.l   #SIZE_W,d1
        rts
date_x: moveq   #0,d1
        move.w  win_w,d1
        sub.l   #DATE_W+SB_W+PAD,d1
        rts

; → D0: the rows there is room for
room_rows:
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #LIST_Y+STATUS_H,d0
        divu.w  #ROW_H,d0
        ext.l   d0
        rts

; → D0: the rows there are
rows_n: moveq   #0,d0
        move.w  n_ents,d0
        tst.b   arc_path
        bne.s   .done
        move.w  n_pack,d0
.done:  rts

; The first row shown kept within what there is
fit_top:
        movem.l d0-d1,-(sp)
        bsr     rows_n
        move.l  d0,d1
        bsr     room_rows
        sub.l   d0,d1
        bpl.s   .most
        moveq   #0,d1
.most:  cmp.w   top,d1
        bge.s   .least
        move.w  d1,top
.least: tst.w   top
        bpl.s   .done
        clr.w   top
.done:  movem.l (sp)+,d0-d1
        rts

; The rows shown: an archive's entries (each its path, size and date, the chosen lit), or the
; paths gathered
draw_rows:
        moveq   #0,d1
        moveq   #LIST_Y,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.l   #STATUS_H,d4
        rom     ROM_GFXCLIP
        bsr     room_rows
        move.l  d0,d6
        moveq   #0,d7
        move.w  top,d7
.row:   tst.l   d6
        beq     .done
        bsr     rows_n
        cmp.l   d0,d7
        bhs     .done
        move.l  d7,d2                           ; its top
        sub.w   top,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y,d2
        moveq   #0,d5                           ; its ground: chosen, or every other one striped
        btst    #0,d7
        beq.s   .plain
        moveq   #2,d5
.plain: tst.b   arc_path
        beq.s   .ground
        move.l  chosen,a0
        tst.b   (a0,d7.l)
        beq.s   .ground
        moveq   #1,d5
.ground:
        moveq   #0,d1
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #SB_W,d3
        moveq   #ROW_H,d4
        lea     txt_none,a0
        rom     ROM_GUILISTROW
        moveq   #C_TEXT,d3                      ; its text: white on the chosen
        cmp.w   #1,d5
        bne.s   .colour
        move.l  #C_ONACCENT,d3
.colour:
        addq.l  #3,d2
        tst.b   arc_path
        bne.s   .entry
        move.l  d7,d0                           ; a path gathered
        mulu.w  #PATH,d0
        lea     pack,a0
        add.l   d0,a0
        moveq   #PAD+2,d1
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra     .next
.entry: move.l  d7,d0
        lsl.l   #7,d0                           ; (ARC_ENTRY)
        move.l  ents,a2
        add.l   d0,a2
        movem.l d2-d3,-(sp)                     ; its path, cut at the Size column
        moveq   #0,d1
        bsr     size_x
        move.l  d1,d3
        subq.l  #4,d3
        moveq   #0,d1
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d2-d3
        lea     ARC_NAME(a2),a0
        moveq   #PAD+2,d1
        moveq   #0,d4
        tst.l   ARC_SIZE(a2)
        bpl.s   .file
        moveq   #STYLE_BOLD,d4                  ; (a folder: bold, a / after it)
.file:  rom     ROM_GFXTEXT
        tst.l   ARC_SIZE(a2)
        bpl.s   .cols
        move.l  d0,d1
        lea     txt_slash,a0
        rom     ROM_GFXTEXT
.cols:  movem.l d2-d3,-(sp)
        moveq   #0,d1
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.l   #STATUS_H,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d2-d3
        lea     line_buf,a1                     ; its size, at the right of its column
        move.l  ARC_SIZE(a2),d0
        bmi.s   .date
        bsr     put_size
        lea     line_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d4
        bsr     date_x
        sub.l   #12,d1
        sub.l   d4,d1
        moveq   #0,d4
        rom     ROM_GFXTEXT
.date:  move.l  ARC_TIME(a2),d0                 ; its date
        beq.s   .next
        lea     line_buf,a1
        bsr     put_date
        lea     line_buf,a0
        bsr     date_x
        moveq   #0,d4
        rom     ROM_GFXTEXT
.next:  addq.l  #1,d7
        subq.l  #1,d6
        bra     .row
.done:  moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        rts

; Where it is in the list: a thin bar at the right, its thumb as large as what is seen
draw_place:
        bsr     rows_n
        move.l  d0,d7
        bsr     room_rows
        move.l  d0,d6
        cmp.l   d6,d7
        ble.s   .done
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #SB_W,d1
        moveq   #LIST_Y,d2
        moveq   #SB_W,d3
        move.l  d6,d4
        mulu.w  #ROW_H,d4                       ; (its height: D4 stays as it is through the call,
        moveq   #C_TRACK,d5                     ; D0 does not)
        rom     ROM_GFXFILL
        mulu.l  d6,d4                           ; its thumb: height · seen / all, at top · height / all
        divu.l  d7,d4
        cmp.l   #12,d4
        bge.s   .big
        moveq   #12,d4
.big:   moveq   #0,d2
        move.w  top,d2
        mulu.l  d0,d2
        divu.l  d7,d2
        add.l   #LIST_Y,d2
        addq.l  #2,d1
        moveq   #SB_W-4,d3
        moveq   #C_THUMB,d5
        rom     ROM_GFXFILL
.done:  rts

; The status line: what was done, or what went wrong
draw_status:
        moveq   #0,d7
        move.w  win_h,d7
        sub.l   #STATUS_H,d7
        moveq   #0,d1
        move.l  d7,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     status,a0
        tst.b   (a0)
        bne.s   .say
        lea     arc_path,a0                     ; (nothing to say: where the archive is)
.say:   moveq   #PAD,d1
        move.l  d7,d2
        addq.l  #4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; ── Pressed, typed, scrolled ───────────────────────────────────────────────

; Pressed at D1, D2 (D3 the keys held): a button, or a row
press:  move.l  d1,d5
        move.l  d2,d6
        move.w  d3,mods
        btst    #5,d3                           ; the right button (MOD_RIGHT): its menu
        bne     right_press
        cmp.l   #BAR_H,d6
        bge.s   .row
        moveq   #1,d7
.btn:   movem.l d5-d6,-(sp)
        bsr     button_place
        movem.l (sp)+,d5-d6
        cmp.l   #0,a0
        beq.s   .nextb
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .button
.nextb: dbf     d7,.btn
        bra     none
.button:
        tst.b   arc_path
        beq.s   .packing
        bra     extract                         ; (D7: 0 all, 1 those chosen)
.packing:
        tst.w   d7
        beq     make_zip
        bra     clear_pack
.row:   tst.b   arc_path
        beq     none
        sub.l   #LIST_Y,d6
        bmi     none
        divu.w  #ROW_H,d6
        ext.l   d6
        add.w   top,d6
        cmp.w   n_ents,d6
        bhs     none
        move.l  chosen,a0
        btst    #4,mods+1                       ; a double-click: those chosen extracted
        beq.s   .click
        tst.b   (a0,d6.l)
        beq.s   .click
        moveq   #1,d7
        bra     extract
.click: btst    #3,mods+1                       ; Cmd: one more (or one less)
        beq.s   .shift
        not.b   (a0,d6.l)
        move.w  d6,anchor
        bra     redraw
.shift: btst    #0,mods+1                       ; Shift: all from the last one pressed
        beq.s   .one
        bsr     choose_none
        move.w  anchor,d0
        move.w  d6,d1
        cmp.w   d0,d1
        bhs.s   .range
        exg     d0,d1
.range: st      (a0,d0.w)
        addq.w  #1,d0
        cmp.w   d1,d0
        bls.s   .range
        bra     redraw
.one:   bsr     choose_none
        st      (a0,d6.l)
        move.w  d6,anchor
        bra     redraw

; The right button (or Ctrl+click): on a row not chosen, it alone chosen; the menu Extract,
; Extract All, Select All (files gathered to pack: Make Zip, Clear)
right_press:
        tst.b   arc_path
        bne.s   .arc
        lea     popup_pack,a0
        tst.w   n_pack
        bne.s   .popup
        bra     none
.arc:   sub.l   #LIST_Y,d6
        bmi.s   .menu
        divu.w  #ROW_H,d6
        ext.l   d6
        add.w   top,d6
        cmp.w   n_ents,d6
        bhs.s   .menu
        move.l  chosen,a0
        tst.b   (a0,d6.l)
        bne.s   .menu
        bsr     choose_none
        st      (a0,d6.l)
        move.w  d6,anchor
.menu:  lea     popup_arc,a0
.popup: move.l  #APP_POPUP|APP_REDRAW,d0
        rts

; An item of its menu chosen (D1)
menu_chosen:
        moveq   #1,d7
        cmp.w   #M_EXTRACT,d1
        beq     extract
        moveq   #0,d7
        cmp.w   #M_ALL,d1
        beq     extract
        cmp.w   #M_ZIP,d1
        beq     make_zip
        cmp.w   #M_CLEAR,d1
        beq     clear_pack
        cmp.w   #M_CHOOSE,d1
        bne     none
        move.l  chosen,a0                       ; Select All
        move.w  n_ents,d0
        bra.s   .test
.all:   st      (a0)+
.test:  dbf     d0,.all
        bra     redraw

; The wheel: three rows a step
wheel:  muls.w  #3,d1
        add.w   d1,top
        bra     redraw

; Keys: Up and Down choose, Return extracts those chosen, Cmd+A all, Page Up and Down, Home, End
key:    tst.l   d1
        beq.s   .key
        btst    #3,d3                           ; Cmd+A
        beq     none
        or.b    #$20,d1
        cmp.b   #'a',d1
        bne     none
        tst.b   arc_path
        beq     none
        move.l  chosen,a0
        move.w  n_ents,d0
        bra.s   .alltest
.all:   st      (a0)+
.alltest:
        dbf     d0,.all
        bra     redraw
.key:   cmp.w   #KEY_RETURN,d2
        beq.s   .return
        cmp.w   #KEY_ENTER,d2
        bne.s   .notret
.return:
        moveq   #1,d7
        bra     extract
.notret:
        moveq   #-1,d0
        cmp.w   #KEY_UP,d2
        beq.s   .move
        moveq   #1,d0
        cmp.w   #KEY_DOWN,d2
        beq.s   .move
        bsr     room_rows
        cmp.w   #KEY_PAGEDOWN,d2
        beq.s   .page
        neg.l   d0
        cmp.w   #KEY_PAGEUP,d2
        beq.s   .page
        cmp.w   #KEY_HOME,d2
        bne.s   .nothome
        clr.w   top
        bra     redraw
.nothome:
        cmp.w   #KEY_END,d2
        bne     none
        move.w  #ENT_MAX,top
        bra     redraw
.page:  add.w   d0,top
        bra     redraw
.move:  tst.w   n_ents                          ; the one after the last pressed
        beq     none
        move.w  anchor,d1
        add.w   d0,d1
        bmi     none
        cmp.w   n_ents,d1
        bhs     none
        move.w  d1,anchor
        bsr     choose_none
        move.l  chosen,a0
        st      (a0,d1.w)
        cmp.w   top,d1                          ; (and seen)
        bhs.s   .below
        move.w  d1,top
.below: bsr     room_rows
        move.w  d1,d2
        sub.w   d0,d2
        addq.w  #1,d2
        cmp.w   top,d2
        ble     redraw
        move.w  d2,top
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

; The size D0 at A1: 983 bytes, 12.4 KB, 3.1 MB
put_size:
        movem.l d0-d2/a0,-(sp)
        cmp.l   #1024,d0
        bhs.s   .kb
        bsr     put_num
        lea     txt_bytes,a0
        cmp.l   #1,d0
        bne.s   .unit
        lea     txt_byte,a0
        bra.s   .unit
.kb:    lea     txt_kb,a0
        cmp.l   #1024*1024,d0
        blo.s   .tenths
        lsr.l   #8,d0                           ; (MB: in KB, then as KB are)
        lsr.l   #2,d0
        lea     txt_mb,a0
.tenths:
        mulu.l  #10,d0                          ; tenths of a K (of an M)
        lsr.l   #8,d0
        lsr.l   #2,d0
        divul.l #10,d1:d0
        bsr     put_num
        move.b  #'.',(a1)+
        move.l  d1,d0
        bsr     put_num
.unit:  bsr     copy_str
        movem.l (sp)+,d0-d2/a0
        rts

; The time D0 (seconds since 1970, the clock's) at A1 as 2026-12-13 15:29
put_date:
        movem.l d0-d7,-(sp)
        move.l  d0,d7
        divul.l #86400,d6:d7                    ; the days, and the seconds in the last
        add.l   #719468,d7                      ; the date from the days (H. Hinnant's way)
        move.l  d7,d5
        divu.l  #146097,d5                      ; 400 years
        move.l  d5,d4
        mulu.l  #146097,d4
        sub.l   d4,d7
        move.l  d7,d4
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
        move.l  d4,d3
        mulu.l  #365,d3
        move.l  d4,d2
        lsr.l   #2,d2
        add.l   d2,d3
        move.l  d4,d2
        divu.l  #100,d2
        sub.l   d2,d3
        sub.l   d3,d7
        move.l  d7,d3
        mulu.l  #5,d3
        addq.l  #2,d3
        divu.l  #153,d3
        move.l  d3,d2
        mulu.l  #153,d2
        addq.l  #2,d2
        divu.l  #5,d2
        sub.l   d2,d7
        addq.l  #1,d7
        cmp.l   #10,d3
        bhs.s   .late
        addq.l  #3,d3
        bra.s   .month
.late:  sub.l   #9,d3
.month: mulu.l  #400,d5
        add.l   d4,d5
        cmp.l   #2,d3
        bhi.s   .year
        addq.l  #1,d5
.year:  move.l  d5,d0
        moveq   #4,d1
        bsr     put_digits
        move.b  #'-',(a1)+
        move.l  d3,d0
        moveq   #2,d1
        bsr     put_digits
        move.b  #'-',(a1)+
        move.l  d7,d0
        bsr     put_digits
        move.b  #' ',(a1)+
        move.l  d6,d0
        divul.l #3600,d2:d0
        bsr     put_digits
        move.b  #':',(a1)+
        move.l  d2,d0
        divu.l  #60,d0
        bsr     put_digits
        clr.b   (a1)
        movem.l (sp)+,d0-d7
        rts

; The number D0 as D1 digits, zeros before it, at A1 (A1 after them)
put_digits:
        movem.l d0-d2,-(sp)
        add.l   d1,a1
        move.l  a1,-(sp)
        subq.l  #1,d1
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a1)
        dbf     d1,.digit
        move.l  (sp)+,a1
        movem.l (sp)+,d0-d2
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

title:          dc.b    "Archives",0
                ds.b    64
; Its menus at the pointer (APP_POPUP)
M_EXTRACT       equ     1
M_ALL           equ     2
M_CHOOSE        equ     3
M_ZIP           equ     4
M_CLEAR         equ     5
        even
popup_arc:
        dc.w    M_EXTRACT
        dc.l    txt_b_one
        dc.w    M_ALL
        dc.l    txt_b_all
        dc.w    0
        dc.l    0
        dc.w    M_CHOOSE
        dc.l    txt_m_choose
        dc.w    -1
popup_pack:
        dc.w    M_ZIP
        dc.l    txt_b_zip
        dc.w    M_CLEAR
        dc.l    txt_b_clear
        dc.w    -1
txt_m_choose:   dc.b    "Select All",0
txt_title:      dc.b    "Archives",0
types:          dc.b    "zip",0,"lha",0,"lzh",0,"tar",0,"tgz",0,"gz",0,"bz2",0,"tbz",0,"tbz2",0
                dc.b    "xz",0,"txz",0,"7z",0,"rar",0,"arc",0,"arj",0,"ace",0,"lz",0,"zst",0,"z",0
                dc.b    "lzx",0,"zoo",0,"adf",0,"adz",0,"dms",0,"st",0,"msa",0,"iso",0
                dc.b    "hdf",0,"hda",0,"img",0,"ima",0,"hd",0,"vhd",0,0
txt_b_all:      dc.b    "Extract All",0
txt_b_one:      dc.b    "Extract",0
txt_b_zip:      dc.b    "Make Zip",0
txt_b_clear:    dc.b    "Clear",0
txt_h_name:     dc.b    "Name",0
txt_h_size:     dc.b    "Size",0
txt_h_date:     dc.b    "Date",0
txt_hint1:      dc.b    "Open an archive, or drop one here",0
txt_hint2:      dc.b    "zip, lha, lzx, zoo, 7z, rar, tar, gz ..., Amiga and ST disks (adf, dms, st, msa).",0
txt_hint3:      dc.b    "Files and folders dropped here are gathered, and Make Zip packs them.",0
txt_files:      dc.b    " files, ",0
txt_topack:     dc.b    " to pack",0
txt_bytes:      dc.b    " bytes",0
txt_byte:       dc.b    " byte",0
txt_kb:         dc.b    " KB",0
txt_mb:         dc.b    " MB",0
txt_slash:      dc.b    "/",0
txt_none:       dc.b    0
txt_archive:    dc.b    "Archive",0
txt_zip:        dc.b    ".zip",0
txt_unpacked:   dc.b    " files unpacked into ",0
txt_packed:     dc.b    " files packed into ",0
txt_e_notarc:   dc.b    "Not an archive that can be read",0
txt_e_damaged:  dc.b    "Damaged, or packed in a way that cannot be read",0
txt_e_access:   dc.b    "Cannot be written there",0
txt_e_exists:   dc.b    "There is one of that name already",0
txt_e_nofile:   dc.b    "Not there",0
txt_e_io:       dc.b    "Could not be done",0
        even
icon_pic:       incbin  "archives_icon.bin"

        bss

ents:           ds.l    1                       ; the archive's entries (ARC_ENTRY each) …
names:          ds.l    1                       ; … the paths of those chosen …
chosen:         ds.l    1                       ; … and a byte for each: chosen
n_ents:         ds.w    1
n_pack:         ds.w    1
top:            ds.w    1                       ; the first row shown
anchor:         ds.w    1                       ; the row last pressed
mods:           ds.w    1
win_w:          ds.w    1
win_h:          ds.w    1
arc_path:       ds.b    PATH                    ; the archive shown ("": none)
dest:           ds.b    PATH+8                  ; where it is unpacked (HOST_ARCEXTRACT writes 256)
status:         ds.b    PATH+64
line_buf:       ds.b    64
num_buf:        ds.b    16
pack:           ds.b    PACK_MAX*PATH           ; the files and folders gathered
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
