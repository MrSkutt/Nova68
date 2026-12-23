; Find: files found on the drive, by their names or by what is in them, an app (see the manual's
; Apps).
;
; Type a name (or a part of one; * and ? as in the terminal) and Return: every folder is looked
; through, a few entries a frame so that NovaOS goes on as before, and what is found shows as it
; is found. With Contents, the texts (.txt, .md, .s, .i, .bas …, up to 512 KB) are looked through
; for the words typed instead, small and capital letters alike: a row for each line they are on,
; with the line. A double-click on a row, or Return once it is chosen, opens it: as a double-click
; in a folder opens it, and a line found in a text in the editor, at that line (APP_EDIT with
; APP_LINE); with Alt, the folder it is in. Tab changes between Names and Contents, Esc stops (and
; again empties the field), Up and Down choose, the wheel scrolls. A folder dropped on its window
; is the one looked in, as is one NovaOS gives it (Find in Folder, in a folder's menu) (Esc with
; nothing typed: the whole drive again).
;
; Build:  rmac -p -m68040 -i../../../sdk -o find.app find.s

        include "nova68.i"

W               equ     500                     ; its contents' size, at first
H               equ     300
PAD             equ     8
FIELD_W         equ     240
FIELD_H         equ     20
SEG_X           equ     (PAD+FIELD_W+8)         ; Names | Contents
SEG_W           equ     76
BTN_X           equ     (SEG_X+(2*SEG_W)+8)     ; Find / Stop
BTN_W           equ     76
SCOPE_Y         equ     (PAD+FIELD_H+8)         ; "In: …"
LIST_Y          equ     (SCOPE_Y+18)
ROW_H           equ     16
NAME_W          equ     176                     ; a row: its name, then its folder or its line
STATUS_H        equ     16
FONT_H          equ     10
PATH            equ     192                     ; a path's bytes, at most (with its 0)
QUERY_MAX       equ     60
DEPTH_MAX       equ     24                      ; folders in folders, at most
RES_MAX         equ     500                     ; rows found, at most
RES_SIZE        equ     256
R_PATH          equ     0                       ; its path (a folder's ends with /)
R_LINE          equ     PATH                    ; L  the line the words are on, from 1 (0: by its name)
R_TEXT          equ     (PATH+4)                ; that line, the start of it
SNIP_MAX        equ     56
FILE_MAX        equ     $80000                  ; a text looked through: 512 KB at most
STEP_ENTRIES    equ     128                     ; a folder's entries looked at a frame, at most
HITS_MAX        equ     50                      ; rows for one text, at most
REFRESH         equ     10                      ; frames between two drawings while it looks

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_ONACCENT      equ     255                     ; text on the accent: white in every look
C_TITLEOFF      equ     4
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (RES_MAX*RES_SIZE)+FILE_MAX     ; memory after its BSS: what is found, a text
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_SIZE|APPK_TOOLS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer (A0 a path, A1 a line)
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: its memory shared out; the whole drive to look in
open:   lea     room,a0
        move.l  a0,results
        add.l   #RES_MAX*RES_SIZE,a0
        move.l  a0,fbuf
        move.w  #W,win_w
        move.w  #H,win_h
        move.b  #'/',scope
        clr.b   scope+1
        move.w  #-1,sel
        lea     lc_table,a0                     ; each byte as a small letter
        moveq   #0,d0
.lc:    move.b  d0,d1
        cmp.b   #'A',d1
        blo.s   .put
        cmp.b   #'Z',d1
        bhi.s   .put
        add.b   #32,d1
.put:   move.b  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .lc
        bra     none

; A folder dropped on it (D1 its path): looked in from now on; a file: the folder it is in
file:   move.l  d1,a0
        lea     scope,a1
        bsr     copy_str
        lea     scope,a0                        ; (a file: its name off)
.end:   tst.b   (a0)+
        bne.s   .end
        subq.l  #1,a0
.back:  cmp.b   #'/',-1(a0)
        beq.s   .cut
        subq.l  #1,a0
        bra.s   .back
.cut:   clr.b   (a0)
        bra     redraw

; Each frame: on with looking, and drawn again now and then
tick:   move.w  d1,infront
        tst.w   searching
        beq     none
        bsr     search_step
        addq.w  #1,since
        tst.w   changed
        bne.s   .draw
        cmp.w   #REFRESH,since
        blo     none
.draw:  clr.w   changed
        clr.w   since
        bra     redraw

; ── Looking ─────────────────────────────────────────────────────────────────

; From the start: the words typed looked for in scope
start:  movem.l d0/a0-a2,-(sp)
        tst.b   field
        beq     .done
        lea     field,a0                        ; what is looked for, in small letters
        lea     query,a1
        lea     lc_table,a2
        moveq   #0,d0
        clr.w   wild
.cp:    move.b  (a0)+,d0
        cmp.b   #'*',d0
        beq.s   .wild
        cmp.b   #'?',d0
        bne.s   .low
.wild:  move.w  #1,wild
.low:   move.b  (a2,d0.w),(a1)+
        tst.b   d0
        bne.s   .cp
        lea     scope,a0                        ; the first folder: scope
        lea     lv_path,a1
        bsr     copy_str
        clr.l   lv_index
        clr.w   depth
        clr.w   n_results
        clr.w   overflow
        clr.l   n_files
        clr.l   n_folders
        clr.w   top
        move.w  #-1,sel
        clr.w   edited
        move.w  #1,searching
        move.w  #1,changed
.done:  movem.l (sp)+,d0/a0-a2
        rts

; A frame's looking: the next entries of the folders being looked through, a text at most
search_step:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #STEP_ENTRIES-1,d7
.entry: move.w  depth,d6
        bmi     .finished
        move.w  d6,d0                           ; this folder: its path, and its next entry
        mulu.w  #PATH,d0
        lea     lv_path,a2
        add.l   d0,a2
        lea     lv_index,a3
        move.w  d6,d0
        lsl.w   #2,d0
        lea     (a3,d0.w),a3
        move.l  a2,HOST+HOST_ARG0
        move.l  (a3),HOST+HOST_ARG1
        move.l  #ent_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bgt.s   .got
        subq.w  #1,depth                        ; all of it (or gone): back up
        bra     .next
.got:   addq.l  #1,(a3)
        move.l  a2,a0                           ; its whole path
        bsr     length
        cmp.l   #PATH-60,d0
        bhs     .next                           ; (too deep a path: passed over)
        lea     cur_path,a1
        bsr     copy_str
        lea     ent_buf+8,a0
        bsr     copy_str
        tst.l   ent_buf                         ; its size: −1 a folder
        bpl.s   .file
        addq.l  #1,n_folders
        tst.w   mode                            ; a folder: its name, and then what is in it
        bne.s   .deeper
        lea     ent_buf+8,a0
        bsr     name_match
        bne.s   .deeper
        lea     cur_path,a0
        moveq   #0,d0
        sub.l   a1,a1
        bsr     add_result
.deeper:
        cmp.w   #DEPTH_MAX-1,depth
        bhs     .next
        addq.w  #1,depth
        move.w  depth,d0
        mulu.w  #PATH,d0
        lea     lv_path,a1
        add.l   d0,a1
        lea     cur_path,a0
        bsr     copy_str
        move.w  depth,d0
        lsl.w   #2,d0
        lea     lv_index,a1
        clr.l   (a1,d0.w)
        bra.s   .next
.file:  addq.l  #1,n_files
        tst.w   mode
        bne.s   .contents
        lea     ent_buf+8,a0                    ; by its name
        bsr     name_match
        bne.s   .next
        lea     cur_path,a0
        moveq   #0,d0
        sub.l   a1,a1
        bsr     add_result
        bra.s   .next
.contents:
        lea     ent_buf+8,a0                    ; a text: looked through (one a frame)
        bsr     is_text
        bne.s   .next
        cmp.l   #FILE_MAX,ent_buf
        bhi.s   .next
        lea     cur_path,a0
        bsr     search_file
        bra.s   .done
.next:  dbf     d7,.entry
        bra.s   .done
.finished:
        clr.w   searching
        move.w  #1,changed
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Z set if the name A0 (to its 0 or its /) is what is looked for: matched by * and ?, or with
; the words in it; small and capital letters alike
name_match:
        movem.l d0-d1/a0-a3,-(sp)
        lea     lc_table,a3
        tst.w   wild
        bne.s   .wild
        move.l  a0,a2                           ; the words somewhere in it
.from:  move.l  a2,a0
        lea     query,a1
.cmp:   move.b  (a1)+,d1
        beq.s   .yes
        moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .no
        cmp.b   #'/',d0
        beq.s   .no
        cmp.b   (a3,d0.w),d1
        beq.s   .cmp
        move.b  (a2)+,d0
        beq.s   .no
        cmp.b   #'/',d0
        bne.s   .from
.no:    moveq   #1,d0                           ; (Z clear)
        bra.s   .done
.yes:   moveq   #0,d0
        bra.s   .done
.wild:  move.l  a0,a1
        lea     query,a0
        bsr     match
.done:  movem.l (sp)+,d0-d1/a0-a3
        rts

; Z set if the name A1 (to its 0 or its /) matches the pattern A0 (in small letters): * any
; letters, ? one
match:  movem.l d0-d1/a0-a4,-(sp)
        lea     lc_table,a4
        sub.l   a2,a2                           ; after the last *: the pattern …
        sub.l   a3,a3                           ; … and the name
.loop:  moveq   #0,d1
        move.b  (a1),d1
        beq.s   .end
        cmp.b   #'/',d1
        beq.s   .end
        move.b  (a0),d0
        cmp.b   #'*',d0
        bne.s   .notstar
        addq.l  #1,a0
        move.l  a0,a2
        move.l  a1,a3
        bra.s   .loop
.notstar:
        cmp.b   #'?',d0
        beq.s   .one
        cmp.b   (a4,d1.w),d0
        bne.s   .back
.one:   addq.l  #1,a0
        addq.l  #1,a1
        bra.s   .loop
.back:  move.l  a2,d0
        beq.s   .no
        move.l  a2,a0
        addq.l  #1,a3
        move.l  a3,a1
        bra.s   .loop
.end:   move.b  (a0)+,d0
        cmp.b   #'*',d0
        beq.s   .end
        tst.b   d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a4
        rts

; Z set if the name A0 is a text's: its kind among text_kinds
is_text:
        movem.l d0-d1/a0-a3,-(sp)
        lea     lc_table,a3
        sub.l   a1,a1                           ; after its last .
.end:   move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a0,a1
        bra.s   .end
.ended: move.l  a1,d0
        beq.s   .no
        lea     text_kinds,a2
.kind:  tst.b   (a2)
        beq.s   .no
        move.l  a1,a0
.cmp:   moveq   #0,d0
        move.b  (a0)+,d0
        move.b  (a3,d0.w),d0
        cmp.b   (a2)+,d0
        bne.s   .skip
        tst.b   d0
        bne.s   .cmp
        bra.s   .done                           ; (Z set)
.skip:  tst.b   -1(a2)
        beq.s   .kind
.past:  tst.b   (a2)+
        bne.s   .past
        bra.s   .kind
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a3
        rts

; The text A0 looked through for the words: a row for each line they are on (HITS_MAX at most)
search_file:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a5                           ; its path
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     .done
        move.l  d0,d7
        move.l  fbuf,a0                         ; not a text (a 0 in its first 4 KB): passed over
        move.l  d7,d1
        cmp.l   #4096,d1
        bls.s   .look
        move.l  #4096,d1
.look:  subq.l  #1,d1
.zero:  tst.b   (a0)+
        beq     .done
        dbf     d1,.zero
        lea     lc_table,a6
        move.l  fbuf,a0
        lea     (a0,d7.l),a4                    ; its end
        move.l  a0,a2                           ; the line's start …
        moveq   #1,d6                           ; … and its number
        moveq   #0,d5                           ; rows for it
        move.b  query,d4                        ; the first letter looked for
        moveq   #0,d0
.scan:  cmp.l   a4,a0
        bhs     .done
        move.b  (a0)+,d0
        cmp.b   #10,d0
        bne.s   .letter
        addq.l  #1,d6
        move.l  a0,a2
        bra.s   .scan
.letter:
        cmp.b   (a6,d0.w),d4
        bne.s   .scan
        lea     -1(a0),a1                       ; the rest of the words
        lea     query,a3
        moveq   #0,d1
.cmp:   move.b  (a3)+,d2
        beq.s   .hit
        cmp.l   a4,a1
        bhs.s   .scan
        move.b  (a1)+,d1
        cmp.b   (a6,d1.w),d2
        beq.s   .cmp
        bra.s   .scan
.hit:   bsr     snippet                         ; its line: a row
        move.l  a0,-(sp)
        move.l  a5,a0
        move.l  d6,d0
        lea     snip_buf,a1
        bsr     add_result
        move.l  (sp)+,a0
        moveq   #0,d0
        addq.w  #1,d5
        cmp.w   #HITS_MAX,d5
        bhs.s   .done
.eol:   cmp.l   a4,a0                           ; on to the line's end
        bhs.s   .done
        cmp.b   #10,(a0)
        beq.s   .scan
        addq.l  #1,a0
        bra.s   .eol
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The line at A2 (to A4 at most) into snip_buf: without the spaces before it, its tabs and runs
; of spaces one space, SNIP_MAX bytes at most (not in the middle of a letter)
snippet:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  a2,a0
.lead:  cmp.l   a4,a0
        bhs.s   .start
        cmp.b   #' ',(a0)
        beq.s   .skip
        cmp.b   #9,(a0)
        bne.s   .start
.skip:  addq.l  #1,a0
        bra.s   .lead
.start: lea     snip_buf,a1
        moveq   #SNIP_MAX-1,d1
        moveq   #0,d2                           ; (the last letter put)
.cp:    cmp.l   a4,a0
        bhs.s   .cut
        move.b  (a0)+,d0
        cmp.b   #10,d0
        beq.s   .cut
        cmp.b   #13,d0
        beq.s   .cut
        cmp.b   #9,d0
        bne.s   .space
        moveq   #' ',d0
.space: cmp.b   #' ',d0
        bne.s   .put
        cmp.b   d0,d2                           ; (a space after a space: left out)
        beq.s   .cp
.put:   move.b  d0,(a1)+
        move.b  d0,d2
        dbf     d1,.cp
        move.b  (a0),d0                         ; cut in a letter: all of it out
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .cut
.back:  move.b  -(a1),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .back
.cut:   clr.b   (a1)
        movem.l (sp)+,d0-d2/a0-a1
        rts

; A row found: the path A0, the line D0 (0: by its name) and its text A1 (or 0)
add_result:
        movem.l d0-d1/a0-a2,-(sp)
        move.w  n_results,d1
        cmp.w   #RES_MAX,d1
        blo.s   .room
        move.w  #1,overflow
        bra.s   .done
.room:  mulu.w  #RES_SIZE,d1
        move.l  results,a2
        add.l   d1,a2
        move.l  d0,R_LINE(a2)
        move.l  a1,-(sp)
        move.l  a2,a1
        bsr     copy_str
        move.l  (sp)+,a0
        lea     R_TEXT(a2),a1
        clr.b   (a1)
        cmp.l   #0,a0
        beq.s   .counted
        bsr     copy_str
.counted:
        addq.w  #1,n_results
        move.w  #1,changed
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        lea     field,a0                        ; the field: what is looked for
        moveq   #PAD,d1
        moveq   #PAD,d2
        move.l  #FIELD_W,d3
        moveq   #FIELD_H,d4
        bsr     letters                         ; → D0: the cursor no further than its end
        move.l  fcur,d5
        cmp.l   d0,d5
        bls.s   .infront
        move.l  d0,d5
.infront:
        tst.w   infront
        bne.s   .cursor
        moveq   #-1,d5
.cursor:
        rom     ROM_GUIFIELD
        lea     txt_modes,a0                    ; Names | Contents
        move.l  #SEG_X,d1
        moveq   #SEG_W,d3
        moveq   #0,d5
        move.w  mode,d5
        rom     ROM_GUISEGMENTS
        lea     txt_find,a0                     ; Find, or Stop while it looks
        tst.w   searching
        beq.s   .btn
        lea     txt_stop,a0
.btn:   move.l  #BTN_X,d1
        moveq   #BTN_W,d3
        moveq   #1,d5
        rom     ROM_GUIBUTTON
        lea     txt_in,a0                       ; "In: Nova HD"
        moveq   #PAD,d1
        moveq   #SCOPE_Y,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  d0,d1
        addq.l  #4,d1
        lea     scope,a0
        cmp.b   #'/',(a0)
        bne.s   .scope
        tst.b   1(a0)
        bne.s   .scope
        lea     txt_drive,a0
.scope: moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  d0,d1
        add.l   #12,d1
        lea     txt_drop,a0
        moveq   #C_TEXTDIM,d3
        rom     ROM_GFXTEXT
        bsr     draw_rows
        bsr     draw_status
        bra     none

; The rows found, from top, as many as there is room for
draw_rows:
        bsr     fit_top
        move.w  top,d7
.row:   cmp.w   n_results,d7
        bhs     .done
        bsr     row_top                         ; → D2
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #STATUS_H+ROW_H+2,d0
        cmp.l   d0,d2
        bgt     .done
        moveq   #0,d6                           ; its ground: chosen, or every other one striped
        btst    #0,d7
        beq.s   .plain
        moveq   #2,d6
.plain: cmp.w   sel,d7
        bne.s   .ground
        moveq   #1,d6
.ground:
        moveq   #PAD,d1
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #PAD*2,d3
        moveq   #ROW_H,d4
        move.l  d6,d5
        lea     txt_none,a0
        rom     ROM_GUILISTROW
        addq.l  #(ROW_H-FONT_H)/2,d2
        moveq   #C_TEXT,d3                      ; its letters: white on the chosen one
        moveq   #C_TEXTDIM,d5
        cmp.w   #1,d6
        bne.s   .colour
        move.l  #C_ONACCENT,d3
        move.l  #C_ONACCENT,d5
.colour:
        move.w  d7,d0
        mulu.w  #RES_SIZE,d0
        move.l  results,a4
        add.l   d0,a4
        move.l  a4,a0                           ; its name: the last part of its path
        bsr     name_of                         ; → A0, into name_buf
        moveq   #PAD+4,d1
        moveq   #STYLE_BOLD,d4
        move.l  #PAD+NAME_W-6,d0
        bsr     clipped
        move.l  R_LINE(a4),d0                   ; then its line: "12: the line"
        beq.s   .folder
        lea     line_buf,a1
        bsr     number
        lea     txt_colon,a0
        bsr     append
        lea     R_TEXT(a4),a0
        bsr     append
        lea     line_buf,a0
        moveq   #0,d4
        bra.s   .detail
.folder:
        move.l  a4,a0                           ; or the folder it is in
        bsr     folder_of                       ; → A0
        moveq   #0,d4
        move.l  d5,d3
.detail:
        move.l  #PAD+NAME_W,d1
        moveq   #0,d0
        move.w  win_w,d0
        sub.l   #PAD+4,d0
        bsr     clipped
        addq.w  #1,d7
        bra     .row
.done:  rts

; The text A0 at D1, D2 (colour D3, style D4), cut at x D0
clipped:
        movem.l d0-d4,-(sp)
        move.l  d0,d3
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp),d0-d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; Row D7's top → D2
row_top:
        moveq   #0,d2
        move.w  d7,d2
        sub.w   top,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y,d2
        rts

; → D0: how many rows there is room for
room_rows:
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #LIST_Y+STATUS_H+2,d0
        bpl.s   .some
        moveq   #0,d0
.some:  divu.w  #ROW_H,d0
        and.l   #$FFFF,d0
        bne.s   .done
        moveq   #1,d0
.done:  rts

; top kept within the rows (the one chosen shown, if follow says so)
fit_top:
        movem.l d0-d1,-(sp)
        bsr     room_rows
        tst.w   follow
        beq.s   .clamp
        clr.w   follow
        move.w  sel,d1
        bmi.s   .clamp
        cmp.w   top,d1
        bhs.s   .below
        move.w  d1,top
.below: sub.w   d0,d1
        addq.w  #1,d1
        cmp.w   top,d1
        ble.s   .clamp
        move.w  d1,top
.clamp: move.w  n_results,d1
        sub.w   d0,d1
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

; The status line: how far it has looked, what it found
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
        addq.l  #1,d2
        moveq   #STATUS_H-1,d4
        moveq   #C_TITLEOFF,d5
        rom     ROM_GFXFILL
        lea     line_buf,a1
        tst.w   searching
        bne.s   .looking
        tst.l   n_files
        bne.s   .found
        tst.l   n_folders
        bne.s   .found
        lea     txt_hint,a0                     ; before it has looked: how
        bsr     append
        bra.s   .say
.looking:
        lea     txt_looking,a0                  ; "Looking … 12 folders, 345 files, 6 found"
        bsr     append
        bsr     .counts
        bra.s   .say
.found: moveq   #0,d0                           ; "6 found in 345 files, 12 folders"
        move.w  n_results,d0
        bsr     number
        lea     txt_foundin,a0
        bsr     append
        move.l  n_files,d0
        bsr     number
        lea     txt_files,a0
        bsr     append
        move.l  n_folders,d0
        bsr     number
        lea     txt_folders,a0
        bsr     append
        tst.w   overflow
        beq.s   .say
        lea     txt_first,a0
        bsr     append
.say:   lea     line_buf,a0
        moveq   #8,d1
        move.l  d7,d2
        addq.l  #(STATUS_H-FONT_H)/2,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts
.counts:
        move.l  n_folders,d0
        bsr     number
        lea     txt_folders_c,a0
        bsr     append
        move.l  n_files,d0
        bsr     number
        lea     txt_files_c,a0
        bsr     append
        moveq   #0,d0
        move.w  n_results,d0
        bsr     number
        lea     txt_found,a0
        bra     append

; ── Pressed, typed ──────────────────────────────────────────────────────────

; Pressed at D1, D2 (D3: Alt, a double-click): Names or Contents, Find or Stop, a row
press:  move.l  d1,d5
        move.l  d2,d6
        move.w  d3,mods
        moveq   #1,d7                           ; Names, Contents
.seg:   move.l  d7,d1
        mulu.w  #SEG_W,d1
        add.l   #SEG_X,d1
        moveq   #PAD,d2
        moveq   #SEG_W,d3
        moveq   #FIELD_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .mode
        dbf     d7,.seg
        move.l  #BTN_X,d1                       ; Find or Stop
        moveq   #PAD,d2
        moveq   #BTN_W,d3
        moveq   #FIELD_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .button
        moveq   #PAD,d1                         ; the field: its cursor where it is pressed
        moveq   #PAD,d2
        move.l  #FIELD_W,d3
        moveq   #FIELD_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notfield
        lea     field,a0
        move.l  d5,d2
        move.l  fcur,d5
        rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        bra     redraw
.notfield:
        move.l  d6,d0                           ; a row
        sub.l   #LIST_Y,d0
        bmi     none
        divu.w  #ROW_H,d0
        add.w   top,d0
        cmp.w   n_results,d0
        bhs     none
        move.w  d0,sel
        btst    #4,mods+1                       ; (a double-click: opened)
        bne     open_chosen
        bra     redraw
.mode:  move.w  d7,mode
        bra     redraw
.button:
        tst.w   searching
        bne.s   .stop
        bsr     start
        bra     redraw
.stop:  clr.w   searching
        bra     redraw

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    move.w  d3,mods
        cmp.l   #9,d1                           ; Tab: Names or Contents
        beq.s   .tab
        tst.l   d1
        beq.s   .notbs
.field: lea     field,a0                        ; the field's keys (the ROM's): letters at the cursor,
        move.l  #QUERY_MAX+1,d4                 ; the arrows, Backspace, Delete, Cmd+C, X and V
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        btst    #GFK_CHANGED,d0
        beq.s   .moved
        move.w  #1,edited
.moved: and.l   #$FFFF,d0
        move.l  d0,fcur
        bra     redraw
.tab:   eor.w   #1,mode
        move.w  #1,edited
        bra     redraw
.notbs: cmp.w   #KEY_ESC,d2                     ; Esc: stopped; nothing to stop, the field emptied;
        bne.s   .notesc                         ; nothing typed, the whole drive
        tst.w   searching
        beq.s   .idle
        clr.w   searching
        bra     redraw
.idle:  tst.b   field
        beq.s   .drive
        clr.b   field
        move.w  #1,edited
        bra     redraw
.drive: move.b  #'/',scope
        clr.b   scope+1
        bra     redraw
.notesc:
        cmp.w   #KEY_RETURN,d2                  ; Return: the row chosen opened, or looked for
        beq.s   .return
        cmp.w   #KEY_ENTER,d2
        bne.s   .notret
.return:
        tst.w   edited
        bne.s   .look
        tst.w   sel
        bpl     open_chosen
.look:  bsr     start
        bra     redraw
.notret:
        moveq   #-1,d0
        cmp.w   #KEY_UP,d2
        beq.s   .move
        moveq   #1,d0
        cmp.w   #KEY_DOWN,d2
        bne     .field
.move:  tst.w   n_results
        beq     none
        add.w   sel,d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.w   n_results,d0
        blo.s   .chose
        move.w  n_results,d0
        subq.w  #1,d0
.chose: move.w  d0,sel
        move.w  #1,follow
        bra     redraw

; The wheel: the rows scrolled
wheel:  add.w   d1,top
        bra     redraw

; The row chosen opened (with Alt held, the folder it is in): as a double-click opens it, or a line
; in a text in the editor, at that line
open_chosen:
        move.w  sel,d0
        bmi     beep_none
        mulu.w  #RES_SIZE,d0
        move.l  results,a2
        add.l   d0,a2
        lea     open_path,a1
        move.l  a2,a0
        bsr     copy_str
        btst    #2,mods+1                       ; (Alt: its folder)
        bne.s   .folder
        move.l  R_LINE(a2),d0
        beq.s   .open
        move.l  d0,a1
        lea     open_path,a0
        move.l  #APP_EDIT|APP_LINE|APP_REDRAW,d0
        rts
.folder:
        lea     open_path,a0                    ; its folder: the path to its last / (a folder's:
        bsr     length                          ; the one before)
        lea     (a0,d0.l),a1
        subq.l  #1,a1
.up:    cmp.l   a0,a1
        bls.s   .top
        cmp.b   #'/',-1(a1)
        beq.s   .cut
        subq.l  #1,a1
        bra.s   .up
.cut:   clr.b   (a1)
        bra.s   .open
.top:   move.b  #'/',(a0)
        clr.b   1(a0)
.open:  lea     open_path,a0
        move.l  #APP_OPEN|APP_REDRAW,d0
        rts

; ── Small things ────────────────────────────────────────────────────────────

; The path A0 → A0: its last part (a folder's without its /), in name_buf
name_of:
        movem.l d0/a1,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        cmp.b   #'/',-1(a1)                     ; (a folder's / left out)
        bne.s   .back
        subq.l  #1,a1
.back:  cmp.l   a0,a1
        bls.s   .copy
        cmp.b   #'/',-1(a1)
        beq.s   .copy
        subq.l  #1,a1
        bra.s   .back
.copy:  lea     name_buf,a0
.cp:    move.b  (a1)+,d0
        beq.s   .done
        cmp.b   #'/',d0
        beq.s   .done
        move.b  d0,(a0)+
        bra.s   .cp
.done:  clr.b   (a0)
        lea     name_buf,a0
        movem.l (sp)+,d0/a1
        rts

; The path A0 → A0: the folder it is in, in name_buf ("/" for the drive's top)
folder_of:
        movem.l d0/a1,-(sp)
        lea     name_buf,a1
        bsr     copy_str
        lea     name_buf,a0
        sub.l   a0,a1                           ; its length
        move.l  a1,d0
        subq.l  #1,d0                           ; (a folder's / passed over)
.back:  subq.l  #1,d0
        bls.s   .top
        cmp.b   #'/',(a0,d0.l)
        bne.s   .back
        clr.b   1(a0,d0.l)
        bra.s   .done
.top:   move.b  #'/',(a0)
        clr.b   1(a0)
.done:  movem.l (sp)+,d0/a1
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

; → D0: the letters (not bytes) of the text A0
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

; The character D0 (Unicode) as UTF-8 at A1, A1 after it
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
.three: cmp.l   #$10000,d0
        bhs.s   .four
        move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        or.b    #$E0,d1
        bra.s   .third
.four:  move.l  d0,d1
        swap    d1
        lsr.w   #2,d1
        or.b    #$F0,d1
        move.b  d1,(a1)+
        move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        and.b   #$3F,d1
        or.b    #$80,d1
.third: move.b  d1,(a1)+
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

; The text A0 after A1: A1 left at its end
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; The number D0 after A1
number: movem.l d0-d1/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        bsr.s   append
        movem.l (sp)+,d0-d1/a0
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

title:          dc.b    "Find",0
txt_modes:      dc.b    "Names",0,"Contents",0,0
txt_find:       dc.b    "Find",0
txt_stop:       dc.b    "Stop",0
txt_in:         dc.b    "In:",0
txt_drive:      dc.b    "Nova HD",0
txt_drop:       dc.b    "(drop a folder here to look in it)",0
txt_hint:       dc.b    "Type a name, or with Contents words in texts, and Return",0
txt_looking:    dc.b    "Looking ... ",0
txt_folders_c:  dc.b    " folders, ",0
txt_files_c:    dc.b    " files, ",0
txt_found:      dc.b    " found",0
txt_foundin:    dc.b    " found in ",0
txt_files:      dc.b    " files, ",0
txt_folders:    dc.b    " folders",0
txt_first:      dc.b    " (the first shown)",0
txt_colon:      dc.b    ": ",0
txt_none:       dc.b    0
text_kinds:     dc.b    "txt",0,"md",0,"s",0,"i",0,"inc",0,"asm",0,"bas",0,"c",0,"h",0,"py",0
                dc.b    "cs",0,"json",0,"csv",0,"log",0,"xml",0,"html",0,"js",0,"css",0,0
        even
icon_pic:       incbin  "find_icon.bin"

        bss

results:        ds.l    1                       ; what is found (in room) …
fbuf:           ds.l    1                       ; … and a text looked through
n_files:        ds.l    1
n_folders:      ds.l    1
lv_index:       ds.l    DEPTH_MAX               ; the folders being looked through: each one's next
lv_path:        ds.b    DEPTH_MAX*PATH          ; … and its path
cur_path:       ds.b    PATH+64
open_path:      ds.b    PATH+4
scope:          ds.b    PATH+4                  ; the folder looked in ("/" the drive)
field:          ds.b    QUERY_MAX+8             ; what is typed
        even
fcur:           ds.l    1                       ; its cursor: before its letter fcur
query:          ds.b    QUERY_MAX+8             ; what is looked for, small letters
ent_buf:        ds.b    64
snip_buf:       ds.b    SNIP_MAX+8
name_buf:       ds.b    PATH+4
line_buf:       ds.b    128
num_buf:        ds.b    16
        even
n_results:      ds.w    1
overflow:       ds.w    1
depth:          ds.w    1
searching:      ds.w    1
mode:           ds.w    1                       ; 0 names, 1 contents
wild:           ds.w    1                       ; * or ? in what is looked for
edited:         ds.w    1                       ; typed since it looked
changed:        ds.w    1
since:          ds.w    1
sel:            ds.w    1
top:            ds.w    1
follow:         ds.w    1
infront:        ds.w    1
win_w:          ds.w    1
win_h:          ds.w    1
mods:           ds.w    1                       ; the keys held, as it was pressed or typed
lc_table:       ds.b    256                     ; each byte as a small letter (made as it opens)
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
