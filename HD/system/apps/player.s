; Player: NovaOS's music player, an app (see the manual's Apps).
;
; NovaOS opens it when a song is double-clicked (.n68s, a tracker song, a MOD, an XM, a YM, a SID,
; an SNDH or an MP3: the kinds its header's APP_TYPES lists) and gives it the song (EV_FILE): the songs in its
; folder go on its list, that one plays, then the next. Songs, or a folder of them, dropped on its
; window go on the list too, and Add... shows the drive's folders to choose them from (a double-click
; on a song adds it, Add All the folder's songs). The host makes an .n68s of each song (HOST_SONG),
; and the ROM plays it (ROM_MUSICPLAY); an MP3 the host decodes itself, and plays into the sound
; chip's stream (an "N68P" header with its ring: the ROM tells the host, HOST_SOUNDPLAY).
;
; Its display shows the song, where it is, how long it has played and a light for each channel;
; under its buttons the list, what the song's file says about itself (Info), or what is heard: as
; a scope (the wave, held still where it rises through 0) or a spectrum (32 bands, from a 512-point
; FFT of the last samples, its window Hann's). The sound chip copies what is heard into a ring here
; (AUD_TAP_…) while the scope or the spectrum is shown.
;
; A SID or an SNDH with several tunes plays its own first; ↑ and ↓ (or a press on the display's
; "◀ Tune 3 of 12 ▶") play the one before and after (HOST_SONG's ARG3).
;
; Space plays or stops, ← and → play the song before and after, Tab shows the next view, the wheel
; scrolls the list.
;
; A song it cannot play is passed over: the one after it plays (or, gone back to with ←, the one
; before it), a song each frame, until one plays or all of them have been tried (a beep).
;
; Build:  double-click player.s in NovaOS, or
;         rmac -p -m68040 -i../../../sdk -o player.app player.s

        include "nova68.i"

W               equ     448                     ; its contents' size
H               equ     277
PATH            equ     192                     ; a path, at most
LIST_MAX        equ     512                     ; the songs on the list, at most
SONG_MAX        equ     $800000                 ; the song that plays: up to 8 MB (the largest seen 1.7)
        include "player_form.i"                 ; its form's ids: ID_BACK, ID_PLAY, ID_FORWARD, ID_VIEW,
                                                ; ID_ADD
INFO_MAX        equ     4096                    ; what a song's file says about itself, at most
DISP_X          equ     8                       ; the display: the song, where it is, its time, its
DISP_Y          equ     8                       ; channels
DISP_W          equ     432
DISP_H          equ     50
BUTTONS_Y       equ     66                      ; the buttons (as its form has them)
BUTTON_H        equ     22
AREA_X          equ     8                       ; under them: the list, the info, the scope …
AREA_Y          equ     96
AREA_W          equ     432
AREA_H          equ     174
LIST_Y          equ     98                      ; the list: its first row …
ROW_H           equ     14                      ; … each this high …
ROWS            equ     12                      ; … as many as are seen
BHEAD_H         equ     22                      ; the browser: its heading …
BROW_H          equ     16                      ; … its rows, with their icons …
BROWS           equ     9                       ; … as many as are seen
BR_MAX          equ     512                     ; … a folder's entries, at most
BTN_ALL_W       equ     70                      ; (its Add All)
LIGHTS          equ     32                      ; a light for each channel, at most
TAP_N           equ     2048                    ; what is heard: a ring of samples (AUD_TAP_…)
FFT_N           equ     512
NBANDS          equ     32
BLOCKS          equ     24                      ; a band's blocks, as on a stereo's display
BAND_W          equ     13
V_LIST          equ     0                       ; the views
V_INFO          equ     1
V_SCOPE         equ     2
V_SPECTRUM      equ     3
I_FOLDER        equ     1                       ; NovaOS's icons (system/icons.bin): a folder's …
I_MUSIC         equ     7                       ; … and a song's
SMALL_ICONS     equ     11264                   ; (where the 16 × 16 ones start)

; NovaOS's palette (system/assets.i): the display's colours stay as they are, whatever the look
C_SNOW          equ     255                     ; white
C_INK           equ     13                      ; dark: the display's ground
C_TEXTDIM       equ     8
C_RED           equ     19
C_SILVER        equ     67                      ; a light grey
C_GREEN         equ     24
C_YELLOW        equ     36
C_DARK          equ     40                      ; (a light off, the scope's lines)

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
        dc.l    APPK_MUSIC                               ; its window keeps its size

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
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
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        bne.s   none
        sub.l   a0,a0                           ; opened: the theme's colours, the icons, the FFT's
        rom     ROM_GUITHEME                    ; tables, its name
        move.l  d0,theme
        bsr     load_icons
        bsr     fft_tables
        lea     txt_player,a0
        bsr     set_title
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Its window closes: its song stops; NovaOS makes way for a program: the chip no longer writes here
close:  bsr     stop
leave:  bsr     tap_off
        bra.s   none

; Each frame: at the song's end the next; while it plays, drawn again (every fourth frame; the scope
; and the spectrum every second); after a song it could not play, the next one tried
tick:   tst.w   playing
        bne.s   .playing
        tst.w   failed
        beq.s   none
        move.w  failed,d0                       ; (all of them tried: none can be played)
        cmp.w   count,d0
        bhs.s   .none
        move.w  cur,d0                          ; the one after it, or before it
        add.w   way,d0
        bpl.s   .low
        move.w  count,d0
        subq.w  #1,d0
.low:   cmp.w   count,d0
        blo.s   .try
        moveq   #0,d0
.try:   clr.w   tune
        bsr     try
        bra     redraw
.none:  clr.w   failed
        bsr     beep
        bra     redraw
.playing:
        rom     ROM_MUSICPOS
        tst.l   d0
        bpl.s   .on
        clr.w   playing
        bra     next
.on:    addq.w  #1,ticks
        move.w  ticks,d0
        moveq   #3,d1
        cmp.w   #V_SCOPE,view
        blo.s   .every
        tst.w   browsing
        bne.s   .every
        moveq   #1,d1
.every: and.w   d1,d0
        bne     none
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.l  theme,a5
        bsr     draw_display
        lea     txt_play,a0                     ; the buttons: Play or Stop, Add... or Done
        tst.w   playing
        beq.s   .label
        lea     txt_stop,a0
.label: move.l  a0,values+((ID_PLAY-1)*4)
        clr.l   values+((ID_ADD-1)*4)
        tst.w   browsing
        beq.s   .add
        move.l  #txt_done,values+((ID_ADD-1)*4)
.add:   moveq   #0,d0
        move.w  view,d0
        move.l  d0,values+((ID_VIEW-1)*4)
        lea     form,a0
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        moveq   #AREA_X,d1                      ; a line under them
        moveq   #AREA_Y-4,d2
        move.l  #AREA_W,d3
        moveq   #1,d4
        moveq   #0,d5
        move.b  TH_SHADE(a5),d5
        rom     ROM_GFXFILL
        tst.w   browsing
        bne     draw_browser
        move.w  view,d0
        cmp.w   #V_INFO,d0
        beq     draw_info
        cmp.w   #V_SCOPE,d0
        beq     draw_scope
        cmp.w   #V_SPECTRUM,d0
        beq     draw_spectrum

; The list: each song's name, the one it is at chosen
draw_list:
        tst.w   count
        bne.s   .songs
        lea     txt_empty,a0
        moveq   #AREA_X+4,d1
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
        moveq   #AREA_X,d1
        move.w  d6,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y-1,d2
        move.l  #AREA_W,d3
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

; The display: dark, the song's name and its time in white, where it is, a light for each channel
draw_display:
        moveq   #DISP_X,d1
        moveq   #DISP_Y,d2
        move.l  #DISP_W,d3
        moveq   #DISP_H,d4
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        bsr     shown_name                      ; → A0, cut before the time
        moveq   #0,d1
        moveq   #0,d2
        move.l  #DISP_X+DISP_W-64,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        moveq   #DISP_X+10,d1
        moveq   #DISP_Y+7,d2
        move.l  #C_SNOW,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        tst.w   playing                         ; its time: "2:15", at the right
        beq.s   .where
        move.l  SYS+SYS_FRAME_COUNT,d0
        sub.l   play_start,d0
        divu.l  #60,d0                          ; seconds
        divul.l #60,d1:d0                       ; minutes, and the seconds after them
        lea     line,a1
        bsr     number
        move.b  #':',(a1)+
        move.l  d1,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        clr.b   (a1)
        lea     line,a0
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  #DISP_X+DISP_W-10,d1
        sub.l   d0,d1
        moveq   #DISP_Y+7,d2
        move.l  #C_SNOW,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
.where: lea     txt_stopped,a0                  ; where it is: "Position 3 of 12, row 17"
        tst.w   playing
        beq     .say
        rom     ROM_MUSICPOS
        tst.l   d0
        bmi.s   .say
        move.l  d0,d7
        lea     line,a1
        cmp.l   #"N68S",song                    ; a stream or a sound: "1:23 of 4:56"
        bne.s   .time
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
        bra.s   .said
.time:  move.l  d7,d0
        clr.w   d0
        swap    d0
        bsr     minutes
        bsr     song_seconds                    ; → D0, or −1
        bmi.s   .said
        lea     txt_of,a0
        bsr     append
        bsr     minutes
.said:  lea     line,a0
.say:   moveq   #DISP_X+10,d1
        moveq   #DISP_Y+22,d2
        moveq   #C_SILVER,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bsr     draw_tunes
        tst.w   loaded                          ; a light for each channel (a voice): green while it
        beq     .done                           ; is heard (a sound, an MP3: none, it is the stream)
        cmp.l   #"N68P",song
        beq     .done
        moveq   #0,d7
        move.w  song+$06,d6
        clr.w   ym_lights
        cmp.l   #"N68R",song                    ; a stream on the YM: its three channels
        bne.s   .count
        btst    #0,song+$25
        beq.s   .count
        move.w  #1,ym_lights
        moveq   #3,d6
.count: cmp.w   #LIGHTS,d6
        bls.s   .light
        moveq   #LIGHTS,d6
.light: cmp.w   d6,d7
        bhs.s   .done
        moveq   #C_DARK,d5
        tst.w   playing
        beq.s   .fill
        tst.w   ym_lights
        bne.s   .ym
        lea     AUD,a0
        move.w  d7,d0
        mulu.w  #AUD_VOICE,d0
        btst    #0,AUD_CMD+3(a0,d0.l)
        beq.s   .fill
        tst.l   AUD_VOLUME(a0,d0.l)             ; (sounding, and loud enough to be heard)
        beq.s   .fill
        bra.s   .lit
.ym:    lea     AUD+AUD_YM,a0                   ; a YM channel: a level (or the envelope's), or
        move.w  d7,d0                           ; an effect
        lsl.w   #2,d0
        moveq   #$1F,d1
        and.l   8*4(a0,d0.w),d1
        bne.s   .lit
        lsl.w   #2,d0
        tst.l   AUD_YM_FX-AUD_YM(a0,d0.w)
        beq.s   .fill
.lit:   moveq   #C_GREEN,d5
.fill:  move.w  d7,d1
        mulu.w  #9,d1
        add.l   #DISP_X+10,d1
        moveq   #DISP_Y+37,d2
        moveq   #7,d3
        moveq   #6,d4
        rom     ROM_GFXFILL
        addq.w  #1,d7
        bra.s   .light
.done:  rts

; "◀ Tune 3 of 12 ▶" at the display's right, for a SID with several tunes (tune_x: where it starts,
; 0 when it is not there)
draw_tunes:
        movem.l d0-d7/a0-a1,-(sp)
        clr.w   tune_x
        tst.w   loaded
        beq     .done
        bsr     has_tunes
        bne     .done
        cmp.w   #1,song+$22
        bls     .done
        lea     line,a1
        lea     txt_tune,a0
        bsr     append
        moveq   #0,d0
        move.w  song+$20,d0
        bsr     number
        lea     txt_of,a0
        bsr     append
        moveq   #0,d0
        move.w  song+$22,d0
        bsr     number
        lea     line,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW                    ; → D0, its width
        move.l  #DISP_X+DISP_W-10-5-6,d1
        sub.l   d0,d1
        move.l  d1,d6                           ; (where it starts)
        moveq   #DISP_Y+22,d2
        moveq   #C_SILVER,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  #C_SNOW,d5                     ; ▶ after it and ◀ before it: a column a pixel,
        moveq   #0,d7                           ; shorter by two each
.arrow: move.l  #DISP_X+DISP_W-10-5,d1
        add.l   d7,d1
        moveq   #DISP_Y+23,d2
        add.l   d7,d2
        moveq   #1,d3
        moveq   #9,d4
        sub.l   d7,d4
        sub.l   d7,d4
        rom     ROM_GFXFILL
        move.l  d6,d1
        sub.l   #6+5-4,d1
        sub.l   d7,d1
        rom     ROM_GFXFILL
        addq.l  #1,d7
        cmp.l   #5,d7
        blo.s   .arrow
        sub.l   #6+5,d6
        move.w  d6,tune_x
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Z set if the song loaded says which of its file's tunes it is (a stream's, a SID's, or a sound's, an
; SNDH's: at $20, of $22)
has_tunes:
        cmp.l   #"N68R",song
        beq.s   .yes
        cmp.l   #"N68P",song
.yes:   rts

; The info: what the song's file says about itself, a line a row, from info_top, cut at the right
draw_info:
        moveq   #0,d1
        moveq   #0,d2
        move.l  #AREA_X+AREA_W-4,d3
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
        beq     .ended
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
        moveq   #AREA_X+4,d1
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
.done:  moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        bra     none
.ended: subq.l  #1,a0
        bra     .skipgo

; The scope: the last samples heard, a pixel each, from where the wave rises through 0, twice as
; loud as they are
draw_scope:
        bsr     dark_area                       ; → D7 its middle line
        tst.w   playing
        beq     none
        lea     tap,a2
        move.l  AUD+AUD_GLOBAL+AUD_TAP_POS,d6
        sub.l   #AREA_W+400,d6                  ; where it rises, in the 400 before the last
        moveq   #0,d5
.find:  move.l  d6,d0
        and.l   #TAP_N-1,d0
        add.l   d0,d0
        tst.w   (a2,d0.l)
        bpl.s   .notyet
        move.l  d6,d0                           ; below 0: the next at or above?
        addq.l  #1,d0
        and.l   #TAP_N-1,d0
        add.l   d0,d0
        tst.w   (a2,d0.l)
        bmi.s   .notyet
        addq.l  #1,d6
        bra.s   .found
.notyet:
        addq.l  #1,d6
        addq.w  #1,d5
        cmp.w   #400,d5
        blo.s   .find
        move.l  AUD+AUD_GLOBAL+AUD_TAP_POS,d6   ; (none: the last ones as they are)
        sub.l   #AREA_W,d6
.found: moveq   #0,d4                           ; the column
        move.l  d7,a4                           ; (the last y)
.column:
        move.l  d6,d0
        add.l   d4,d0
        and.l   #TAP_N-1,d0
        add.l   d0,d0
        move.w  (a2,d0.l),d0                    ; the sample → y: the middle less it, twice as
        muls.w  #(AREA_H/2)-6,d0                ; loud (music is seldom loud), kept in the area
        asr.l   #8,d0
        asr.l   #6,d0
        cmp.l   #(AREA_H/2)-4,d0
        ble.s   .high
        move.l  #(AREA_H/2)-4,d0
.high:  cmp.l   #4-(AREA_H/2),d0
        bge.s   .low
        move.l  #4-(AREA_H/2),d0
.low:   move.l  d7,d2
        sub.l   d0,d2
        move.l  a4,d3                           ; a line from the last y to this one
        move.l  d2,a4
        cmp.l   d3,d2
        ble.s   .top
        exg     d2,d3
.top:   sub.l   d2,d3
        addq.l  #1,d3
        moveq   #AREA_X,d1
        add.l   d4,d1
        move.l  d4,-(sp)
        move.l  d3,d4
        moveq   #1,d3
        moveq   #C_GREEN,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d4
        addq.w  #1,d4
        cmp.w   #AREA_W,d4
        blo.s   .column
        bra     none

; The area dark, a line along its middle → D7 the middle's y
dark_area:
        moveq   #AREA_X,d1
        moveq   #AREA_Y,d2
        move.l  #AREA_W,d3
        move.l  #AREA_H,d4
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        move.l  #AREA_Y+(AREA_H/2),d7
        move.l  d7,d2
        moveq   #1,d4
        moveq   #C_DARK,d5
        rom     ROM_GFXFILL
        rts

; The spectrum: 32 bands of blocks, green, then yellow and red as they rise; the highest of late
; a white block that falls slowly
draw_spectrum:
        moveq   #AREA_X,d1
        moveq   #AREA_Y,d2
        move.l  #AREA_W,d3
        move.l  #AREA_H,d4
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        tst.w   playing
        beq.s   .bars
        bsr     spectrum                        ; the bands' levels now
.bars:  moveq   #0,d7                           ; the band
.band:  lea     shown,a0
        moveq   #0,d6
        move.b  (a0,d7.w),d6                    ; its blocks lit
        lea     peaks,a0
        moveq   #0,d0
        move.b  (a0,d7.w),d0
        move.l  d0,a4                           ; (its highest)
        moveq   #0,d4                           ; the block
.block: moveq   #C_DARK,d5
        cmp.w   d6,d4
        bhs.s   .peak
        moveq   #C_GREEN,d5
        cmp.w   #14,d4
        blo.s   .put
        moveq   #C_YELLOW,d5
        cmp.w   #20,d4
        blo.s   .put
        moveq   #C_RED,d5
        bra.s   .put
.peak:  move.l  a4,d0
        subq.l  #1,d0
        cmp.l   d0,d4
        bne.s   .put
        move.l  #C_SNOW,d5
.put:   move.l  d7,d1
        mulu.w  #BAND_W,d1
        add.l   #AREA_X+8,d1
        move.l  d4,d2
        addq.l  #1,d2
        mulu.w  #7,d2
        neg.l   d2
        add.l   #AREA_Y+AREA_H-4,d2
        moveq   #BAND_W-2,d3
        move.l  d4,-(sp)
        moveq   #6,d4
        rom     ROM_GFXFILL
        move.l  (sp)+,d4
        addq.w  #1,d4
        cmp.w   #BLOCKS,d4
        blo.s   .block
        addq.w  #1,d7
        cmp.w   #NBANDS,d7
        blo.s   .band
        bra     none

; ── The spectrum: a 512-point FFT of the last samples heard ────────────────

; The FFT's tables: the bits of each place reversed, the twiddles (cos, sin · 16384) and Hann's
; window (· 32767)
fft_tables:
        movem.l d0-d3/a0,-(sp)
        lea     bitrev,a0
        moveq   #0,d0
.rev:   move.l  d0,d1
        moveq   #0,d2
        moveq   #8,d3                           ; (nine bits)
.bit:   lsr.l   #1,d1
        addx.l  d2,d2
        dbf     d3,.bit
        move.w  d2,(a0)+
        addq.l  #1,d0
        cmp.l   #FFT_N,d0
        blo.s   .rev
        lea     tw_cos,a0
        moveq   #0,d0
.tw:    fmove.l d0,fp0
        fmul.d  #0.01227184630308513,fp0        ; (2π / 512)
        fcos.x  fp0,fp1
        fsin.x  fp0,fp2
        fmul.d  #16384.0,fp1
        fmul.d  #16384.0,fp2
        fmove.w fp1,(a0)
        fmove.w fp2,FFT_N(a0)                   ; (tw_sin: the half after)
        addq.l  #2,a0
        addq.l  #1,d0
        cmp.l   #FFT_N/2,d0
        blo.s   .tw
        lea     hann,a0
        moveq   #0,d0
.win:   fmove.l d0,fp0
        fmul.d  #0.012295862687014,fp0          ; (2π / 511)
        fcos.x  fp0,fp1
        fmove.d #1.0,fp2
        fsub.x  fp1,fp2
        fmul.d  #16383.5,fp2
        fmove.w fp2,(a0)+
        addq.l  #1,d0
        cmp.l   #FFT_N,d0
        blo.s   .win
        movem.l (sp)+,d0-d3/a0
        rts

; The last FFT_N samples heard, windowed, through the FFT: each band's level (its loudest bin, on a
; scale of decibels) into shown, falling a block a time, and its highest of late into peaks
spectrum:
        movem.l d0-d7/a0-a5,-(sp)
        lea     fft_re,a0                       ; in, at their places bit-reversed
        lea     fft_im,a1
        lea     tap,a2
        lea     hann,a4
        lea     bitrev,a5
        move.l  AUD+AUD_GLOBAL+AUD_TAP_POS,d7
        sub.l   #FFT_N,d7
        moveq   #0,d6
.in:    move.l  d7,d0
        add.l   d6,d0
        and.l   #TAP_N-1,d0
        add.l   d0,d0
        move.w  (a2,d0.l),d1
        move.l  d6,d0
        add.l   d0,d0
        muls.w  (a4,d0.l),d1
        asr.l   #8,d1
        asr.l   #7,d1
        move.w  (a5,d0.l),d0
        add.w   d0,d0
        move.w  d1,(a0,d0.w)
        clr.w   (a1,d0.w)
        addq.l  #1,d6
        cmp.l   #FFT_N,d6
        blo.s   .in
        bsr     fft
        lea     band_edges,a2                   ; the bands: their loudest bins
        moveq   #0,d7
.band:  move.w  (a2)+,d5
        move.w  (a2),d6
        moveq   #0,d4
.bin:   cmp.w   d6,d5
        bhs.s   .level
        move.w  d5,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d1                    ; |re|, |im| → max + min / 2
        bpl.s   .re
        neg.w   d1
.re:    move.w  (a1,d0.w),d2
        bpl.s   .im
        neg.w   d2
.im:    cmp.w   d1,d2
        bls.s   .order
        exg     d1,d2
.order: lsr.w   #1,d2
        add.w   d2,d1
        and.l   #$FFFF,d1
        cmp.l   d4,d1
        bls.s   .nextbin
        move.l  d1,d4
.nextbin:
        addq.w  #1,d5
        bra.s   .bin
.level: bsr     level                           ; → D0 blocks
        lea     shown,a3                        ; lit: as high as now, or a block lower than before
        move.b  (a3,d7.w),d1
        subq.b  #1,d1
        bpl.s   .fall
        moveq   #0,d1
.fall:  cmp.b   d1,d0
        bhs.s   .lit
        move.b  d1,d0
.lit:   move.b  d0,(a3,d7.w)
        lea     peaks,a3                        ; its highest: held a while, then falling
        lea     holds,a4
        cmp.b   (a3,d7.w),d0
        blo.s   .older
        move.b  d0,(a3,d7.w)
        move.b  #12,(a4,d7.w)
        bra.s   .next
.older: tst.b   (a4,d7.w)
        beq.s   .drop
        subq.b  #1,(a4,d7.w)
        bra.s   .next
.drop:  tst.b   (a3,d7.w)
        beq.s   .next
        subq.b  #1,(a3,d7.w)
.next:  addq.w  #1,d7
        cmp.w   #NBANDS,d7
        blo     .band
        movem.l (sp)+,d0-d7/a0-a5
        rts

; The magnitude D4 → D0 its blocks, 0 – BLOCKS: a quarter of its bits' count (6 dB a step of four)
level:  movem.l d1-d2,-(sp)
        move.l  d4,d1
        moveq   #0,d0
        cmp.l   #4,d1
        blo.s   .small
.shift: cmp.l   #8,d1                           ; shifted down to 4 – 7, counted: 4 · shifts + it + 4
        blo.s   .got
        lsr.l   #1,d1
        addq.l  #4,d0
        bra.s   .shift
.got:   add.l   d1,d0
        addq.l  #4,d0
        bra.s   .scale
.small: move.l  d1,d0
.scale: sub.l   #12,d0                          ; 40 steps of 1.5 dB over the blocks
        bpl.s   .some
        moveq   #0,d0
.some:  mulu.w  #BLOCKS,d0
        divu.w  #40,d0
        and.l   #$FFFF,d0
        cmp.l   #BLOCKS,d0
        bls.s   .done
        moveq   #BLOCKS,d0
.done:  movem.l (sp)+,d1-d2
        rts

; The FFT of fft_re, fft_im (in place, its input bit-reversed): radix 2, a half at each stage so that
; nothing overflows
fft:    movem.l d0-d7/a0-a6,-(sp)
        lea     fft_re,a0
        lea     fft_im,a1
        moveq   #2,d0
        move.l  d0,fft_size
.stage: move.l  fft_size,d0
        cmp.l   #FFT_N,d0
        bhi     .done
        move.l  d0,d1
        add.l   d1,d1
        move.l  d1,fft_jstep                    ; (the size, in bytes)
        move.l  d0,a6                           ; (half of it, in bytes)
        move.l  #FFT_N,d1
        divu.w  d0,d1
        and.l   #$FFFF,d1
        add.l   d1,d1
        move.l  d1,fft_tstep                    ; the twiddles' step, in bytes
        clr.l   fft_tw
        moveq   #0,d6                           ; k, in bytes
.k:     cmp.l   a6,d6
        bhs     .next
        move.l  fft_tw,d1                       ; its twiddle: cos, −sin
        lea     tw_cos,a2
        move.w  (a2,d1.l),d2
        lea     tw_sin,a2
        move.w  (a2,d1.l),d3
        neg.w   d3
        move.l  d6,d7                           ; j
.j:     cmp.l   #FFT_N*2,d7
        bhs.s   .nextk
        lea     (a0,d7.l),a2                    ; a = j, b = j + half
        lea     (a1,d7.l),a3
        lea     (a2,a6.l),a4
        lea     (a3,a6.l),a5
        move.w  (a4),d0                         ; t = b · w
        move.w  (a5),d1
        move.w  d0,d4
        muls.w  d2,d4
        move.w  d1,d5
        muls.w  d3,d5
        sub.l   d5,d4
        asr.l   #8,d4
        asr.l   #6,d4                           ; its real part
        muls.w  d3,d0
        muls.w  d2,d1
        add.l   d1,d0
        asr.l   #8,d0
        asr.l   #6,d0                           ; its imaginary part
        move.w  (a2),d1                         ; a, b = (a + t) / 2, (a − t) / 2
        ext.l   d1
        move.l  d1,d5
        sub.l   d4,d5
        asr.l   #1,d5
        move.w  d5,(a4)
        add.l   d4,d1
        asr.l   #1,d1
        move.w  d1,(a2)
        move.w  (a3),d1
        ext.l   d1
        move.l  d1,d5
        sub.l   d0,d5
        asr.l   #1,d5
        move.w  d5,(a5)
        add.l   d0,d1
        asr.l   #1,d1
        move.w  d1,(a3)
        add.l   fft_jstep,d7
        bra.s   .j
.nextk: move.l  fft_tstep,d1
        add.l   d1,fft_tw
        addq.l  #2,d6
        bra     .k
.next:  move.l  fft_size,d0
        add.l   d0,d0
        move.l  d0,fft_size
        bra     .stage
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The chip copies what is heard into tap (while the scope or the spectrum is shown), or no longer
tap_on: movem.l a0,-(sp)
        lea     AUD+AUD_GLOBAL,a0
        move.l  #TAP_N,AUD_TAP_FRAMES(a0)
        move.l  #tap,AUD_TAP_ADDR(a0)
        movem.l (sp)+,a0
        rts

tap_off:
        clr.l   AUD+AUD_GLOBAL+AUD_TAP_ADDR
        rts

; ── The browser: the drive's folders, to add songs from ────────────────────

; Add...: the folder of the song it is at (or /Music/, or the drive's top) shown
browse_open:
        move.w  #1,browsing
        tst.w   count
        beq.s   .music
        move.w  cur,d0                          ; the song's folder
        bsr     path_of
        lea     browse_dir,a1
        bsr     copy
        bsr     cut_name
        bra.s   .read
.music: lea     txt_music,a0                    ; /Music/, if there is one
        move.l  a0,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #info,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bpl.s   .there
        lea     txt_top,a0
.there: lea     browse_dir,a1
        bsr     copy
.read:  bra     browse_read

; browse_dir: the last part of the path in it off (to its last /)
cut_name:
        movem.l d0/a0-a1,-(sp)
        lea     browse_dir,a0
        move.l  a0,a1
.scan:  move.b  (a0)+,d0
        beq.s   .cut
        cmp.b   #'/',d0
        bne.s   .scan
        move.l  a0,a1
        bra.s   .scan
.cut:   clr.b   (a1)
        movem.l (sp)+,d0/a0-a1
        rts

; The folder browse_dir's folders and songs into brw (the folder above first, as ".."), none chosen
browse_read:
        movem.l d0-d2/a0-a1,-(sp)
        clr.w   brn
        clr.w   btop
        move.w  #-1,bsel
        lea     brw,a1
        cmp.b   #'/',browse_dir                 ; not the top: the folder above
        bne.s   .up
        tst.b   browse_dir+1
        beq.s   .list
.up:    move.l  #-2,(a1)
        move.b  #'.',8(a1)
        move.b  #'.',9(a1)
        clr.b   10(a1)
        lea     64(a1),a1
        addq.w  #1,brn
.list:  moveq   #0,d2
.entry: cmp.w   #BR_MAX,brn
        bhs.s   .done
        move.l  #browse_dir,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  a1,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        addq.l  #1,d2
        cmp.l   #-1,(a1)                        ; a folder: kept
        beq.s   .keep
        lea     8(a1),a0                        ; a song: kept; the rest: not
        bsr     is_song_name
        bne.s   .entry
.keep:  lea     64(a1),a1
        addq.w  #1,brn
        bra.s   .entry
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The browser: the folder (and Add All), then its rows, each with its icon
draw_browser:
        moveq   #0,d1                           ; the folder's path, cut before Add All
        moveq   #0,d2
        move.l  #AREA_X+AREA_W-BTN_ALL_W-8,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        lea     browse_dir,a0
        moveq   #AREA_X+4,d1
        moveq   #AREA_Y+5,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        bsr     all_place
        lea     txt_addall,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        moveq   #0,d6                           ; the rows
.row:   move.w  btop,d7
        add.w   d6,d7
        cmp.w   brn,d7
        bhs     none
        bsr     brow_top                        ; → D2
        moveq   #AREA_X,d1
        move.l  #AREA_W,d3
        moveq   #BROW_H,d4
        moveq   #0,d5
        btst    #0,d6
        beq.s   .plain
        moveq   #2,d5
.plain: cmp.w   bsel,d7
        bne.s   .ground
        moveq   #1,d5
.ground:
        lea     txt_blank,a0
        rom     ROM_GUILISTROW
        move.l  d5,-(sp)
        move.w  d7,d0                           ; its entry: its icon and its name
        mulu.w  #64,d0
        lea     brw,a4
        add.l   d0,a4
        lea     icon_song,a0
        tst.l   (a4)
        bpl.s   .icon
        lea     icon_folder,a0
.icon:  moveq   #AREA_X+4,d1
        moveq   #16,d3
        moveq   #16,d4
        rom     ROM_GFXPICTURE
        lea     8(a4),a0
        lea     line,a1                         ; (a folder's name without its /)
        moveq   #62,d0
.cp:    move.b  (a0)+,d1
        beq.s   .named
        cmp.b   #'/',d1
        beq.s   .named
        move.b  d1,(a1)+
        dbf     d0,.cp
.named: clr.b   (a1)
        lea     line,a0
        moveq   #AREA_X+24,d1
        addq.l  #3,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        move.l  (sp)+,d5
        cmp.w   #1,d5
        bne.s   .text
        move.b  TH_ONACCENT(a5),d3
.text:  moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d6
        cmp.w   #BROWS,d6
        blo     .row
        bra     none

; Row D7's top in the browser → D2
brow_top:
        moveq   #0,d2
        move.w  d7,d2
        sub.w   btop,d2
        mulu.w  #BROW_H,d2
        add.l   #AREA_Y+BHEAD_H,d2
        rts

; → D1 … D4: Add All's place
all_place:
        move.l  #AREA_X+AREA_W-BTN_ALL_W,d1
        moveq   #AREA_Y,d2
        moveq   #BTN_ALL_W,d3
        moveq   #20,d4
        rts

; Pressed in the browser at D4, D5 (D3: a double-click): Add All, or a row (twice: opened)
browse_press:
        move.l  d3,d7
        move.l  d4,a0                           ; (the point: kept from all_place)
        move.l  d5,d6
        bsr     all_place
        move.l  a0,d5
        rom     ROM_GUIHIT
        move.l  d6,d5
        tst.l   d0
        bne     add_all
        move.l  d5,d0                           ; a row
        sub.l   #AREA_Y+BHEAD_H,d0
        bmi     none
        divu.w  #BROW_H,d0
        cmp.w   #BROWS,d0
        bhs     none
        add.w   btop,d0
        cmp.w   brn,d0
        bhs     none
        move.w  d0,bsel
        btst    #4,d7
        bne.s   browse_enter
        bra     redraw

; The row chosen opened: a folder (or ..) shown, a song added to the list (played if none plays)
browse_enter:
        move.w  bsel,d0
        bmi     none
        mulu.w  #64,d0
        lea     brw,a4
        add.l   d0,a4
        cmp.l   #-2,(a4)
        beq.s   .up
        cmp.l   #-1,(a4)
        bne.s   .song
        lea     browse_dir,a1                   ; a folder: in it (if its path fits)
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        move.l  a1,d0
        sub.l   #browse_dir,d0
        cmp.l   #PATH-60,d0
        bhs     beep_none
        lea     8(a4),a0
        bsr     append
        bra.s   .read
.up:    lea     browse_dir,a0                   ; ..: the folder above
        move.l  a0,a1
.last:  tst.b   (a1)+
        bne.s   .last
        subq.l  #2,a1                           ; (its last /)
.back:  cmp.l   a0,a1
        bls.s   .read
        cmp.b   #'/',-1(a1)
        beq.s   .cut
        subq.l  #1,a1
        bra.s   .back
.cut:   clr.b   (a1)
.read:  bsr     browse_read
        bra     redraw
.song:  lea     browse_dir,a0                   ; a song: its path on the list
        lea     made,a1
        bsr     copy
        lea     8(a4),a0
        bsr     copy
        move.w  count,d7
        lea     made,a0
        bsr     add
        bne     redraw
        tst.w   playing
        bne     redraw
        move.w  d7,d0
        bsr     play
        bra     redraw

; Add All: the folder's songs on the list (the first of them played if none plays)
add_all:
        move.w  count,d7
        lea     browse_dir,a0
        bsr     add_folder
        cmp.w   count,d7
        beq     beep_none
        tst.w   playing
        bne     redraw
        move.w  d7,d0
        bsr     play
        bra     redraw

; ── Pressed, typed, scrolled ───────────────────────────────────────────────

press:  move.l  d1,d4                           ; x
        move.l  d2,d5                           ; y
        cmp.l   #BUTTONS_Y,d5
        blt     .display
        cmp.l   #BUTTONS_Y+BUTTON_H,d5
        bge.s   .below
        lea     form,a0                         ; a button of its form
        rom     ROM_FORMHIT
        cmp.w   #ID_BACK,d0
        beq     prev
        cmp.w   #ID_PLAY,d0
        beq     toggle
        cmp.w   #ID_FORWARD,d0
        beq     next
        cmp.w   #ID_ADD,d0                      ; Add... (or Done)
        bne.s   .view
        tst.w   browsing
        beq.s   .browse
        clr.w   browsing
        bra     redraw
.browse:
        bsr     browse_open
        bra     redraw
.view:  cmp.w   #ID_VIEW,d0                     ; List, Info, Scope or Spectrum
        bne     none
        swap    d0
        bsr     set_view
        bra     redraw
.below: cmp.l   #AREA_Y,d5
        blt     none
        tst.w   browsing
        bne     browse_press
        tst.w   view                            ; (the list: its rows to press)
        bne     none
        sub.l   #LIST_Y-1,d5                    ; a row of the list: that song
        bmi     none
        divu.w  #ROW_H,d5
        cmp.w   #ROWS,d5
        bhs     none
        move.w  top,d0
        add.w   d5,d0
        cmp.w   count,d0
        bhs     none
        bsr     play
        bra     redraw
.display:                                       ; "◀ Tune 3 of 12 ▶": its left half the tune
        moveq   #0,d0                           ; before, its right the one after
        move.w  tune_x,d0
        beq     none
        cmp.l   #DISP_Y+18,d5
        blt     none
        cmp.l   #DISP_Y+34,d5
        bge     none
        cmp.l   d0,d4
        blt     none
        add.l   #DISP_X+DISP_W-10,d0
        lsr.l   #1,d0
        cmp.l   d0,d4
        blt.s   .before
        moveq   #1,d0
        bra     tune_step
.before:
        moveq   #-1,d0
        bra     tune_step

; The view D0 shown (the browser closed): the chip copies what is heard for the scope and the
; spectrum
set_view:
        and.w   #3,d0
        move.w  d0,view
        clr.w   browsing
        cmp.w   #V_SCOPE,d0
        blo.s   .off
        bra     tap_on
.off:   bra     tap_off

; Play or Stop
toggle: tst.w   playing
        beq.s   .start
        bsr     stop
        bra     redraw
.start: move.w  cur,d0
        bsr     replay                          ; (the tune it was at)
        bra     redraw

; The tune D0 (1 or −1) after or before the one of the SID that is loaded, round: played
tune_step:
        tst.w   loaded
        beq     none
        bsr     has_tunes
        bne     none
        move.w  song+$22,d1                     ; its tunes
        cmp.w   #1,d1
        bls     none
        add.w   song+$20,d0
        bgt.s   .low
        move.w  d1,d0                           ; (before the first: the last)
.low:   cmp.w   d1,d0
        bls.s   .play
        moveq   #1,d0                           ; (after the last: the first)
.play:  move.w  d0,tune
        move.w  cur,d0
        bsr     replay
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
        move.w  #-1,way                         ; (one it cannot play: the one before it next)
        bra     redraw

; Space plays or stops, ← and → the song before and after, Tab the next view; in the browser the
; arrows choose, Return opens, Backspace goes up, Esc is done
key:    move.l  d3,d4
        tst.w   browsing
        bne.s   .browser
        cmp.l   #' ',d1
        beq     toggle
        cmp.l   #9,d1
        bne.s   .nottab
        move.w  view,d0
        addq.w  #1,d0
        bsr     set_view
        bra     redraw
.nottab:
        tst.l   d1
        bne     none
        cmp.l   #KEY_LEFT,d2
        beq     prev
        cmp.l   #KEY_RIGHT,d2
        beq     next
        moveq   #-1,d0                          ; ↑ ↓ the tune before and after
        cmp.l   #KEY_UP,d2
        beq     tune_step
        moveq   #1,d0
        cmp.l   #KEY_DOWN,d2
        beq     tune_step
        bra     none
.browser:
        tst.l   d1
        bne     none
        cmp.l   #KEY_ESC,d2
        bne.s   .notesc
        clr.w   browsing
        bra     redraw
.notesc:
        cmp.l   #KEY_RETURN,d2
        beq     browse_enter
        cmp.l   #KEY_BACKSPACE,d2
        bne.s   .notbs
        tst.w   brn                             ; (the folder above: its row, if there is one)
        beq     none
        cmp.l   #-2,brw
        bne     none
        clr.w   bsel
        bra     browse_enter
.notbs: moveq   #-1,d0
        cmp.l   #KEY_UP,d2
        beq.s   .move
        moveq   #1,d0
        cmp.l   #KEY_DOWN,d2
        bne     none
.move:  tst.w   brn
        beq     none
        add.w   bsel,d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.w   brn,d0
        blo.s   .chose
        move.w  brn,d0
        subq.w  #1,d0
.chose: move.w  d0,bsel
        cmp.w   btop,d0                         ; (seen)
        bge.s   .below
        move.w  d0,btop
.below: sub.w   #BROWS-1,d0
        cmp.w   btop,d0
        ble.s   .seen
        move.w  d0,btop
.seen:  bra     redraw

; The wheel: three rows a step, the last at the bottom at most
scroll: tst.w   browsing
        beq.s   .notbrowser
        muls.w  #3,d1
        add.w   btop,d1
        move.w  brn,d0
        sub.w   #BROWS,d0
        bra.s   .clamp
.notbrowser:
        cmp.w   #V_INFO,view                    ; the info: its lines
        bne.s   .list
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
.list:  tst.w   view
        bne     none
        muls.w  #3,d1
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
.clamp: cmp.w   d0,d1                           ; (the browser)
        ble.s   .bmost
        move.w  d0,d1
.bmost: tst.w   d1
        bpl.s   .bleast
        moveq   #0,d1
.bleast:
        move.w  d1,btop
        bra     redraw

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

; Song D0 of the list made an .n68s by the host and played by the ROM (once: then the next): its
; own first tune; replay: the tune chosen (tune, 0 its own first). One it cannot play is counted
; (failed), and tick tries the next (way: after it, or before it); try: the next tried
play:   clr.w   tune
replay: clr.w   failed                          ; (chosen: none passed over yet)
        move.w  #1,way
try:    movem.l d0-d1/a0,-(sp)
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
        moveq   #0,d1
        move.w  tune,d1
        move.l  d1,HOST+HOST_ARG3
        move.l  #HOST_SONG,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .failed
        cmp.l   #SONG_MAX,d0                    ; (too large: not played)
        bhi.s   .failed
        lea     song,a0
        cmp.l   #"N68S",(a0)                    ; a tracker's song, or a register stream (a YM's)
        beq.s   .song
        cmp.l   #"N68R",(a0)
        beq.s   .song
        cmp.l   #"N68P",(a0)                    ; (a sound the host decodes: an MP3)
        bne.s   .failed
.song:  move.w  #1,loaded
        moveq   #0,d1
        rom     ROM_MUSICPLAY
        tst.l   d0
        bne.s   .failed
        move.w  #1,playing
        move.l  SYS+SYS_FRAME_COUNT,play_start
        clr.w   failed
        bra.s   .done
.failed:
        addq.w  #1,failed
.done:  movem.l (sp)+,d0-d1/a0
        rts

; D0 seconds as "m:ss" after A1
minutes:
        movem.l d0-d1/a0,-(sp)
        divu.w  #60,d0
        move.l  d0,d1
        and.l   #$FFFF,d0
        bsr     number
        move.b  #':',(a1)+
        swap    d1
        cmp.w   #10,d1
        bhs.s   .two
        move.b  #'0',(a1)+
.two:   moveq   #0,d0
        move.w  d1,d0
        bsr     number
        clr.b   (a1)
        movem.l (sp)+,d0-d1/a0
        rts

; → D0: the stream's or the sound's length in seconds, or −1 (N set) if it is not known
song_seconds:
        move.l  d1,-(sp)
        cmp.l   #"N68P",song
        bne.s   .stream
        move.l  song+$0C,d0                     ; a sound: its frames over its rate
        move.l  song+$08,d1
        bra.s   .div
.stream:
        move.l  song+$10,d0                     ; a register stream: its frames over its rate (16.16)
        move.l  song+$08,d1
        swap    d1
        and.l   #$FFFF,d1
.div:   tst.l   d0
        beq.s   .none
        tst.l   d1
        beq.s   .none
        divul.l d1,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  move.l  (sp)+,d1
        tst.l   d0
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

; NovaOS's small icons for a folder and a song, from its icons (16 × 16, a byte a pixel)
load_icons:
        movem.l d0-d4/a0,-(sp)
        lea     icons_path,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d4
        move.l  d4,d1
        move.l  #SMALL_ICONS+(I_FOLDER*256),d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  d4,d1
        lea     icon_folder,a0
        move.l  #256,d2
        rom     ROM_READ
        move.l  d4,d1
        move.l  #SMALL_ICONS+(I_MUSIC*256),d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  d4,d1
        lea     icon_song,a0
        move.l  #256,d2
        rom     ROM_READ
        move.l  d4,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d4/a0
        rts

        data

; The spectrum's bands: their first bins (93.75 Hz each), from 94 Hz to 18 kHz, a log scale (each at
; least a bin)
band_edges:
        dc.w    1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,23,27,32,37,44,52,61,72,84,100,117,138
        dc.w    163,192

txt_player:     dc.b    "Player",0
txt_none:       dc.b    "No song",0
txt_empty:      dc.b    "Add... finds songs, or drag songs or a folder of them here",0
txt_noinfo:     dc.b    "Its file tells no more about it",0
txt_play:       dc.b    "Play",0
txt_stop:       dc.b    "Stop",0
txt_done:       dc.b    "Done",0
txt_addall:     dc.b    "Add All",0
txt_blank:      dc.b    0
txt_stopped:    dc.b    "Stopped",0
txt_position:   dc.b    "Position ",0
txt_of:         dc.b    " of ",0
txt_tune:       dc.b    "Tune ",0
txt_row:        dc.b    ", row ",0
txt_music:      dc.b    "/Music/",0
txt_top:        dc.b    "/",0
icons_path:     dc.b    "/system/icons.bin",0
song_exts:      dc.b    "n68s",0,"amostrk",0,"mod",0,"xm",0,"ym",0,"sid",0,"sndh",0,"mp3",0,0  ; (APP_TYPES)
icon_pic:       incbin  "player_icon.bin"       ; 32 × 32 in NovaOS's palette (make_assets.py draws it)
        even
form:           incbin  "player.form"           ; its buttons (the form designer's)
        even

        bss

values:         ds.l    ID_ADD                      ; its form's values: Play or Stop, the view, Done
info_top:       ds.w    1                           ; the info's first line seen
song_info:      ds.b    INFO_MAX                    ; what the song's file says about itself

theme:      ds.l    1                           ; the theme's colours
play_start: ds.l    1                           ; the frame its song started
fft_size:   ds.l    1                           ; the FFT's stage: its size …
fft_jstep:  ds.l    1                           ; … in bytes
fft_tstep:  ds.l    1                           ; its twiddles' step …
fft_tw:     ds.l    1                           ; … and the one now
count:      ds.w    1                           ; the list: how many songs …
cur:        ds.w    1                           ; … the one it is at …
top:        ds.w    1                           ; … the first row seen
playing:    ds.w    1                           ; 1: its song plays
failed:     ds.w    1                           ; songs it could not play, one after the other …
way:        ds.w    1                           ; … and the next tried: 1 after, −1 before
tune:       ds.w    1                           ; the tune asked for (a SID's, from 1; 0 its own first) …
tune_x:     ds.w    1                           ; … and where "◀ Tune 3 of 12 ▶" starts (0 not shown)
ym_lights:  ds.w    1                           ; 1: the lights are the YM's channels
loaded:     ds.w    1                           ; 1: a song is in song (its title, its channels)
ticks:      ds.w    1
view:       ds.w    1                           ; V_…
browsing:   ds.w    1                           ; 1: the browser shown
brn:        ds.w    1                           ; the browser: its entries …
bsel:       ds.w    1                           ; … the one chosen …
btop:       ds.w    1                           ; … the first row seen
fft_re:     ds.w    FFT_N
fft_im:     ds.w    FFT_N
tw_cos:     ds.w    FFT_N/2                     ; (then tw_sin, as many)
tw_sin:     ds.w    FFT_N/2
hann:       ds.w    FFT_N
bitrev:     ds.w    FFT_N
tap:        ds.w    TAP_N                       ; what is heard (AUD_TAP_…)
shown:      ds.b    NBANDS                      ; the bands' blocks lit …
peaks:      ds.b    NBANDS                      ; … their highest of late …
holds:      ds.b    NBANDS                      ; … held so many drawings more
title:      ds.b    64                          ; the window's title
line:       ds.b    80                          ; (a line being made)
digits:     ds.b    8
folder:     ds.b    PATH
browse_dir: ds.b    PATH                        ; the browser's folder
made:       ds.b    PATH*2                      ; (a path being made)
info:       ds.b    64                          ; an entry of a folder (HOST_DIRINFO)
icon_folder:    ds.b    16*16
icon_song:      ds.b    16*16
paths:      ds.b    LIST_MAX*PATH               ; the list's songs, their paths
        even
brw:        ds.b    BR_MAX*64                   ; the browser's entries (HOST_DIRINFO's)
        even
song:       ds.l    1                           ; the song that plays, as an .n68s: in the memory
                                                ; after the BSS (APP_MEMORY), not cleared
