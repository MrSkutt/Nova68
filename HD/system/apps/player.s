; Player: NovaOS's music player, an app (see the manual's Apps).
;
; NovaOS opens it when a song is double-clicked (.n68s, a tracker song, a MOD, an XM, a YM or a
; SID: the kinds its header's APP_TYPES lists) and gives it the song (EV_FILE): the songs in its
; folder go on its list, that one plays, then the next. Songs, or a folder of them, dropped on its window go on the list too. The host
; makes an .n68s of each song (HOST_SONG), and the ROM plays it (ROM_MUSICPLAY).
;
; Space plays or stops, ← and → play the song before and after, the wheel scrolls the list.
;
; Build:  double-click player.s in NovaOS, or
;         rmac -p -m68040 -i../../../sdk -o player.app player.s

        include "nova68.i"

W               equ     360                     ; its contents' size
H               equ     277
PATH            equ     128                     ; a path, at most
LIST_MAX        equ     512                     ; the songs on the list, at most
SONG_MAX        equ     $2000000                ; the song that plays: up to 32 MB
NAME_X          equ     56                      ; the song's name, where it is, its channels
BUTTONS_Y       equ     64                      ; the buttons: back, Play or Stop, forward
BUTTON_H        equ     22                      ; (as its form, player.form, has them)
        include "player_form.i"                 ; its form's buttons: ID_BACK, ID_PLAY, ID_FORWARD; ID_VIEW
INFO_MAX        equ     4096                    ; what a song's file says about itself, at most
LIST_Y          equ     98                      ; the list: its first row …
ROW_H           equ     14                      ; … each this high …
ROWS            equ     12                      ; … as many as are seen
LIGHTS          equ     16                      ; a light for each channel, at most
I_MUSIC         equ     7                       ; a song's icon in NovaOS's icons (system/icons.bin)
C_GREY          equ     21                      ; NovaOS's palette: a light off …
C_GREEN         equ     24                      ; … and on

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    SONG_MAX                        ; memory after its BSS: the song that plays
        dc.l    song_exts                       ; the files it opens: songs
        dc.l    icon_pic                        ; its icon
        dc.l    0                               ; no menu of its own
        dc.l    0                               ; nothing kept for it
        dc.l    0                               ; its window keeps its size

; D0 = what happened, D1, D2 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_SCROLL,d0
        beq     scroll
        cmp.l   #EV_CLOSE,d0
        beq.s   close
        cmp.l   #EV_OPEN,d0
        bne.s   none
        sub.l   a0,a0                           ; opened: the theme's colours, the icon, its name
        rom     ROM_GUITHEME
        move.l  d0,theme
        bsr     load_icon
        lea     txt_player,a0
        bsr     set_title
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

close:  bsr     stop                            ; its song stops with it
        bra.s   none

; Each frame: at the song's end the next; while it plays, drawn again (where it is, its lights)
tick:   tst.w   playing
        beq.s   none
        rom     ROM_MUSICPOS
        tst.l   d0
        bpl.s   .on
        clr.w   playing
        bra     next
.on:    addq.w  #1,ticks
        move.w  ticks,d0
        and.w   #3,d0
        bne.s   none
        bra.s   redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   lea     icon,a0
        moveq   #14,d1
        moveq   #12,d2
        moveq   #32,d3
        moveq   #32,d4
        rom     ROM_GFXPICTURE
        move.l  theme,a5

        ; its name: the song's title, or its file's
        bsr     shown_name                      ; → A0
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W-12,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        move.l  #NAME_X,d1
        moveq   #12,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP

        ; where it is: "Position 3 of 12, row 17", or "Stopped"
        lea     txt_stopped,a0
        tst.w   playing
        beq.s   .where
        rom     ROM_MUSICPOS
        tst.l   d0
        bmi.s   .where
        move.l  d0,d7
        lea     line,a1
        lea     txt_position,a0
        bsr     append
        move.l  d7,d0
        clr.w   d0
        swap    d0
        addq.l  #1,d0
        bsr     number
        lea     txt_of,a0
        bsr     append
        moveq   #0,d0
        move.w  song+$0C,d0
        bsr     number
        lea     txt_row,a0
        bsr     append
        moveq   #0,d0
        move.w  d7,d0
        bsr     number
        lea     line,a0
.where: move.l  #NAME_X,d1
        moveq   #28,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT

        ; a light for each channel (a voice): green while it is heard
        tst.w   loaded
        beq.s   .button
        moveq   #0,d7
        move.w  song+$06,d6
        cmp.w   #LIGHTS,d6
        bls.s   .light
        moveq   #LIGHTS,d6
.light: cmp.w   d6,d7
        bhs.s   .button
        moveq   #C_GREY,d5
        tst.w   playing
        beq.s   .fill
        lea     AUD,a0
        move.w  d7,d0
        mulu.w  #AUD_VOICE,d0
        btst    #0,AUD_CMD+3(a0,d0.l)
        beq.s   .fill
        tst.l   AUD_VOLUME(a0,d0.l)             ; (sounding, and loud enough to be heard)
        beq.s   .fill
        moveq   #C_GREEN,d5
.fill:  move.w  d7,d1
        mulu.w  #12,d1
        add.l   #NAME_X,d1
        moveq   #46,d2
        moveq   #8,d3
        moveq   #8,d4
        rom     ROM_GFXFILL
        addq.w  #1,d7
        bra.s   .light

        ; the buttons: back, Play or Stop, forward (its form, player.form)
.button:
        lea     txt_play,a0
        tst.w   playing
        beq.s   .label
        lea     txt_stop,a0
.label: move.l  a0,values+((ID_PLAY-1)*4)
        lea     form,a0
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW

        ; the list: each song's name, the one it is at chosen
        moveq   #8,d1
        moveq   #LIST_Y-6,d2
        move.l  #W-16,d3
        moveq   #1,d4
        moveq   #0,d5
        move.b  TH_SHADE(a5),d5
        rom     ROM_GFXFILL
        tst.l   values+((ID_VIEW-1)*4)          ; Info: what the song's file says, not the list
        bne     draw_info
        tst.w   count
        bne.s   .songs
        lea     txt_empty,a0
        moveq   #12,d1
        moveq   #LIST_Y+2,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra     none
.songs: moveq   #0,d6                           ; the row
.row:   move.w  top,d7
        add.w   d6,d7                           ; its song
        cmp.w   count,d7
        bhs     none
        move.w  d7,d0
        bsr     path_of
        bsr     last_part
        moveq   #6,d1
        move.w  d6,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y-1,d2
        move.l  #W-12,d3
        moveq   #ROW_H,d4
        moveq   #0,d5
        cmp.w   cur,d7
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUILISTROW
        addq.w  #1,d6
        cmp.w   #ROWS,d6
        blo.s   .row
        bra     none

; The info: what the song's file says about itself, a line a row, from info_top, cut at the right
draw_info:
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W-10,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        lea     song_info,a0
        lea     txt_noinfo,a1
        tst.b   (a0)
        bne.s   .some
        tst.w   count
        beq.s   .say
        move.l  a1,a0
.say:   tst.w   count
        bne.s   .some
        lea     txt_none,a0
.some:  move.w  info_top,d6                     ; (lines above, skipped)
        bra.s   .skipgo
.skip:  tst.b   (a0)
        beq.s   .done
.past:  move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #10,d0
        bne.s   .past
.skipgo:
        dbf     d6,.skip
        moveq   #0,d7                           ; the row
.row:   tst.b   (a0)
        beq.s   .done
        lea     line,a1                         ; its line, as much as fits
        moveq   #62,d0
.cp:    move.b  (a0)+,d1
        beq.s   .last
        cmp.b   #10,d1
        beq.s   .cut
        move.b  d1,(a1)+
        dbf     d0,.cp
.long:  move.b  (a0)+,d1                        ; (the rest of a long line skipped)
        beq.s   .last
        cmp.b   #10,d1
        bne.s   .long
        bra.s   .cut
.last:  subq.l  #1,a0                           ; (the end: stays on its 0)
.cut:   clr.b   (a1)
        move.l  a0,-(sp)
        lea     line,a0
        moveq   #12,d1
        move.w  d7,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y+1,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #0,d4
        cmp.b   #' ',(a0)                       ; (a heading's lines, under it: dim)
        bne.s   .colour
        move.b  TH_TEXTDIM(a5),d3
.colour:
        rom     ROM_GFXTEXT
        move.l  (sp)+,a0
        addq.w  #1,d7
        cmp.w   #ROWS,d7
        blo.s   .row
.done:  bra     none
.ended: subq.l  #1,a0
        bra.s   .skipgo

; → D0: the info's lines
info_lines:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        lea     song_info,a0
        tst.b   (a0)
        beq.s   .done
        moveq   #1,d0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        cmp.b   #10,d1
        bne.s   .byte
        addq.w  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; → A0 = the name shown: the song's title, or its file's name
shown_name:
        lea     txt_none,a0
        tst.w   count
        beq.s   .done
        tst.w   loaded
        beq.s   .file
        lea     song,a0
        move.l  $28(a0),d0                      ; its title
        beq.s   .file
        cmp.l   #SONG_MAX,d0
        bhs.s   .file
        add.l   d0,a0
        tst.b   (a0)
        bne.s   .done
.file:  move.w  cur,d0
        bsr     path_of
        bsr     last_part
.done:  rts

; ── Pressed, typed, scrolled ───────────────────────────────────────────────

press:  move.l  d1,d4                           ; x
        move.l  d2,d5                           ; y
        cmp.l   #BUTTONS_Y,d5
        blt     none
        cmp.l   #BUTTONS_Y+BUTTON_H,d5
        bge.s   .list
        lea     form,a0                         ; a button of its form
        rom     ROM_FORMHIT
        cmp.w   #ID_BACK,d0
        beq     prev
        cmp.w   #ID_PLAY,d0
        beq.s   toggle
        cmp.w   #ID_FORWARD,d0
        beq     next
        cmp.w   #ID_VIEW,d0                     ; List or Info
        bne     none
        swap    d0
        and.l   #$FFFF,d0
        move.l  d0,values+((ID_VIEW-1)*4)
        bra     redraw
.list:  tst.l   values+((ID_VIEW-1)*4)          ; (the info shown: no rows to press)
        bne     none
        sub.l   #LIST_Y-1,d5                    ; a row of the list: that song
        bmi     none
        cmp.l   #6,d4
        blt     none
        divu.w  #ROW_H,d5
        cmp.w   #ROWS,d5
        bhs     none
        move.w  top,d0
        add.w   d5,d0
        cmp.w   count,d0
        bhs     none
        bsr     play
        bra     redraw

; Play or Stop
toggle: tst.w   playing
        beq.s   .start
        bsr     stop
        bra     redraw
.start: move.w  cur,d0
        bsr     play
        bra     redraw

; The next song on the list, after the last the first; and the one before
next:   move.w  cur,d0
        addq.w  #1,d0
        cmp.w   count,d0
        blo.s   .play
        moveq   #0,d0
.play:  bsr     play
        bra     redraw

prev:   move.w  cur,d0
        subq.w  #1,d0
        bpl.s   .play
        move.w  count,d0
        subq.w  #1,d0
        bpl.s   .play
        moveq   #0,d0
.play:  bsr     play
        bra     redraw

key:    cmp.l   #' ',d1                         ; Space: Play or Stop
        beq.s   toggle
        tst.l   d1
        bne     none
        cmp.l   #KEY_LEFT,d2
        beq.s   prev
        cmp.l   #KEY_RIGHT,d2
        beq.s   next
        bra     none

; The wheel: three rows a step, the last at the bottom at most
scroll: tst.l   values+((ID_VIEW-1)*4)          ; the info: its lines
        beq.s   .list
        muls.w  #3,d1
        add.w   info_top,d1
        bsr     info_lines                      ; → D0
        sub.w   #ROWS,d0
        cmp.w   d0,d1
        ble.s   .imost
        move.w  d0,d1
.imost: tst.w   d1
        bpl.s   .ileast
        moveq   #0,d1
.ileast:
        cmp.w   info_top,d1
        beq     none
        move.w  d1,info_top
        bra     redraw
.list:  muls.w  #3,d1
        add.w   top,d1
        move.w  count,d0
        sub.w   #ROWS,d0
        cmp.w   d0,d1
        ble.s   .most
        move.w  d0,d1
.most:  tst.w   d1
        bpl.s   .least
        moveq   #0,d1
.least: cmp.w   top,d1
        beq     none
        move.w  d1,top
        bra     redraw

; ── A file given to it ─────────────────────────────────────────────────────

; D1 = its path, D2 = 0: opened with it, the songs in its folder on the list and it played;
; 1: dropped on the window, it (or a folder's songs) after the others, played if none plays
file:   move.l  d1,a2
        tst.l   d2
        bne.s   .dropped
        clr.w   count
        clr.w   cur
        clr.w   top
        move.l  a2,a0                           ; its folder: the path to its last /
        lea     folder,a1
        bsr     copy
        lea     folder,a0
        move.l  a0,a1
.scan:  move.b  (a0)+,d0
        beq.s   .cut
        cmp.b   #'/',d0
        bne.s   .scan
        move.l  a0,a1
        bra.s   .scan
.cut:   clr.b   (a1)
        lea     folder,a0
        bsr     add_folder
        move.l  a2,a0
        bsr     find                            ; → D0
        bpl.s   .found
        bsr     add                             ; (not among them: after them)
        move.w  count,d0
        subq.w  #1,d0
        bpl.s   .found
        moveq   #0,d0
.found: bsr     play
        bra     redraw
.dropped:
        move.w  count,d7                        ; where the new ones start
        move.l  a2,a0
.end:   tst.b   (a0)+
        bne.s   .end
        cmp.b   #'/',-2(a0)                     ; a folder: its songs
        bne.s   .one
        move.l  a2,a0
        bsr     add_folder
        bra.s   .added
.one:   move.l  a2,a0
        bsr     is_song_name
        bne     none
        bsr     add
.added: cmp.w   count,d7
        beq     none
        tst.w   playing
        bne     redraw
        move.w  d7,d0
        bsr     play
        bra     redraw

; The songs in the folder A0 (ending with /) onto the list
add_folder:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d2                           ; the entry
.entry: move.l  a2,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  #info,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        addq.l  #1,d2
        cmp.l   #-1,info                        ; a folder: not a song
        beq.s   .entry
        lea     info+8,a0
        bsr     is_song_name
        bne.s   .entry
        move.l  a2,a0                           ; the folder and the name
        lea     made,a1
        bsr     copy
        lea     info+8,a0
        bsr     copy
        lea     made,a0
        bsr     add
        beq.s   .entry
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The song A0 at the end of the list → Z set, or Z clear if the list is full
add:    movem.l d0/a0-a1,-(sp)
        move.w  count,d0
        cmp.w   #LIST_MAX,d0
        bhs.s   .full
        move.l  a0,a1
        bsr     path_of                         ; → A0, where it goes
        exg     a0,a1
        bsr     copy
        addq.w  #1,count
        moveq   #0,d0
        bra.s   .done
.full:  moveq   #1,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The song A0 on the list → D0 = its place (N clear), or −1 (N set)
find:   movem.l d1/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d1
.next:  cmp.w   count,d1
        bhs.s   .none
        move.w  d1,d0
        bsr     path_of
        move.l  a2,a1
.cmp:   cmpm.b  (a0)+,(a1)+
        bne.s   .other
        tst.b   -1(a0)
        bne.s   .cmp
        moveq   #0,d0
        move.w  d1,d0
        bra.s   .done
.other: addq.w  #1,d1
        bra.s   .next
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0-a2
        tst.l   d0
        rts

; Z set if the name A0 is a song's: its extension one the player plays (any case)
is_song_name:
        movem.l d0-d1/a0-a2,-(sp)
        sub.l   a2,a2                           ; after its last .
.dot:   move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .dot
        move.l  a0,a2
        bra.s   .dot
.ended: move.l  a2,d0
        beq.s   .no
        lea     song_exts,a1
.ext:   tst.b   (a1)
        beq.s   .no
        move.l  a2,a0
.cmp:   move.b  (a0)+,d0
        cmp.b   #'A',d0
        blo.s   .low
        cmp.b   #'Z',d0
        bhi.s   .low
        add.b   #32,d0
.low:   move.b  (a1)+,d1
        cmp.b   d0,d1
        bne.s   .skip
        tst.b   d1
        bne.s   .cmp
        bra.s   .done                           ; (Z set)
.skip:  tst.b   d1                              ; the next extension
        beq.s   .ext
.rest:  tst.b   (a1)+
        bne.s   .rest
        bra.s   .ext
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; ── Played ──────────────────────────────────────────────────────────────────

; Song D0 of the list made an .n68s by the host and played by the ROM (once: then the next)
play:   movem.l d0-d1/a0,-(sp)
        tst.w   count
        beq     .done
        move.w  d0,cur
        bsr     show_cur
        bsr     stop
        clr.w   loaded
        bsr     path_of                         ; → A0
        move.l  a0,-(sp)
        move.l  a0,HOST+HOST_ARG0               ; what its file says about itself (HOST_SONGINFO)
        move.l  #song_info,HOST+HOST_ARG1
        move.l  #INFO_MAX,HOST+HOST_ARG2
        move.l  #HOST_SONGINFO,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bgt.s   .told
        clr.b   song_info
.told:  clr.w   info_top
        bsr     last_part
        bsr     set_title                       ; the window: the song's file
        move.l  (sp)+,HOST+HOST_ARG0
        move.l  #song,HOST+HOST_ARG1
        move.l  #SONG_MAX,HOST+HOST_ARG2
        move.l  #HOST_SONG,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        cmp.l   #SONG_MAX,d0                    ; (too large: not played)
        bhi.s   .done
        lea     song,a0
        cmp.l   #"N68S",(a0)                    ; a tracker's song, or a register stream (a YM's)
        beq.s   .song
        cmp.l   #"N68R",(a0)
        bne.s   .done
.song:  move.w  #1,loaded
        moveq   #0,d1
        rom     ROM_MUSICPLAY
        tst.l   d0
        bne.s   .done
        move.w  #1,playing
.done:  movem.l (sp)+,d0-d1/a0
        rts

stop:   tst.w   playing
        beq.s   .done
        move.l  d0,-(sp)                        ; (D0 kept: play has the song's number in it)
        clr.w   playing
        rom     ROM_MUSICSTOP
        move.l  (sp)+,d0
.done:  rts

; The list scrolled so that the song it is at is seen
show_cur:
        movem.l d0-d1,-(sp)
        move.w  cur,d1
        cmp.w   top,d1
        bge.s   .below
        move.w  d1,top
        bra.s   .done
.below: move.w  top,d0
        add.w   #ROWS,d0
        cmp.w   d0,d1
        blt.s   .done
        sub.w   #ROWS-1,d1
        move.w  d1,top
.done:  movem.l (sp)+,d0-d1
        rts

; ── Little helpers ──────────────────────────────────────────────────────────

; Song D0 of the list → A0, its path
path_of:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.w  #PATH,d0
        lea     paths,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; The path A0 → A0, its last part (its file's name)
last_part:
        move.l  a1,-(sp)
        move.l  a0,a1
.scan:  tst.b   (a1)
        beq.s   .done
        cmp.b   #'/',(a1)+
        bne.s   .scan
        tst.b   (a1)
        beq.s   .done
        move.l  a1,a0
        bra.s   .scan
.done:  move.l  (sp)+,a1
        rts

; The window's title: the name A0, 60 bytes at most
set_title:
        movem.l d0/a0-a1,-(sp)
        lea     title,a1
        moveq   #59,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        movem.l (sp)+,d0/a0-a1
        rts

; The text A0 into A1, PATH bytes at most from A1's start on: A1 left at its end (its 0)
copy:   move.l  d0,-(sp)
        move.l  #PATH-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
        tst.b   -1(a1)
        bne.s   .done
        subq.l  #1,a1
.done:  move.l  (sp)+,d0
        rts

; The text A0 after A1: A1 left at its end
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; The number D0 (0 – 65535) after A1, in digits: A1 left at its end (its 0)
number: movem.l d0-d1/a0,-(sp)
        lea     digits+6,a0
        clr.b   (a0)
.digit: divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,-(a0)
        clr.w   d0
        swap    d0
        tst.w   d0
        bne.s   .digit
        bsr.s   append
        movem.l (sp)+,d0-d1/a0
        rts

; NovaOS's song icon, from its icons (32 × 32, a byte a pixel)
load_icon:
        movem.l d0-d4/a0,-(sp)
        lea     icons_path,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d4
        move.l  d4,d1
        move.l  #I_MUSIC*1024,d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  d4,d1
        lea     icon,a0
        move.l  #1024,d2
        rom     ROM_READ
        move.l  d4,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d4/a0
        rts

        data

txt_player:     dc.b    "Player",0
txt_none:       dc.b    "No song",0
txt_empty:      dc.b    "Drag songs or a folder of them here",0
txt_noinfo:     dc.b    "Its file tells no more about it",0
txt_play:       dc.b    "Play",0
txt_stop:       dc.b    "Stop",0
txt_stopped:    dc.b    "Stopped",0
txt_position:   dc.b    "Position ",0
txt_of:         dc.b    " of ",0
txt_row:        dc.b    ", row ",0
icons_path:     dc.b    "/system/icons.bin",0
song_exts:      dc.b    "n68s",0,"amostrk",0,"mod",0,"xm",0,"ym",0,"sid",0,0    ; (APP_TYPES)
icon_pic:       incbin  "player_icon.bin"       ; 32 × 32 in NovaOS's palette (make_assets.py draws it)
        even
form:           incbin  "player.form"           ; its buttons (the form designer's)
        even
        even

        bss

values:         ds.l    ID_VIEW                     ; its form's values: 2 Play or Stop, 4 List or Info
info_top:       ds.w    1                           ; the info's first line seen
song_info:      ds.b    INFO_MAX                    ; what the song's file says about itself

theme:      ds.l    1                           ; the theme's colours
count:      ds.w    1                           ; the list: how many songs …
cur:        ds.w    1                           ; … the one it is at …
top:        ds.w    1                           ; … the first row seen
playing:    ds.w    1                           ; 1: its song plays
loaded:     ds.w    1                           ; 1: a song is in song (its title, its channels)
ticks:      ds.w    1
title:      ds.b    64                          ; the window's title
line:       ds.b    64                          ; (a line being made)
digits:     ds.b    8
folder:     ds.b    PATH
made:       ds.b    PATH*2                      ; (a path being made)
info:       ds.b    64                          ; an entry of a folder (HOST_DIRINFO)
icon:       ds.b    32*32
paths:      ds.b    LIST_MAX*PATH               ; the list's songs, their paths
        even
song:       ds.l    1                           ; the song that plays, as an .n68s: in the memory
                                                ; after the BSS (APP_MEMORY), not cleared
