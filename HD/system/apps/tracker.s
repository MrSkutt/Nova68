; Tracker: NovaOS's tracker, an app (see the manual's Apps and Songs).
;
; It edits the tracker songs of the editor's tracker and AMOS Like Basic (.amostrk): the host reads
; one into an image (HOST_TRACKREAD, TRK_… in nova68.i) whose patterns are edited here, writes it
; back into the file with all the rest as it was (HOST_TRACKWRITE: the instruments are made and
; changed in the editor's tracker), and makes what is to be heard of it an .n68s for the ROM's
; player (HOST_TRACKSONG). A ProTracker or FastTracker 2 module (.mod, .xm) is read the same way,
; as a song with no file of its own: saved, it becomes an .amostrk (never written over the module),
; its samples WAV files beside it.
;
; The keys are the editor's tracker's: the piano's on the letters (Z S X D C V … the octave chosen,
; Q 2 W 3 E … the one above), 1 lets go of a note; hex digits in the instrument, volume and effect
; columns (letters, too, for the effect); the arrows move (Shift chooses a block), Tab to the next
; channel, Space turns editing on and off, Delete or Backspace clears; F1 and F2 the octave; Return
; plays the song (F5 is the machine's own), F6 the pattern, F7 from the cursor, Esc stops; F4 (or
; Follow) whether the cursor goes with the song as it plays, Edit on or off.
; A channel can have a pattern of its own at a position (its number is said over it): Alt+N gives it one, a copy of what
; it plays there, Alt+Up and Alt+Down have it play another.
; F9 (its menu's Arrange) shows the song as clips and the one chosen as a piano roll (tracker_arrange.i, tracker_notes.i).
; Cmd+L has Play the Song go round the cursor's position (or the loop made on that page's rulers), and again: all of it.
; Its menu's 303 Line... and Drum Groove... open windows of their own (tracker_make.i), Effects... one that says
; what each effect does (tracker_fx.i).
; Cmd+Z, Shift+Cmd+Z undo and redo, Cmd+X, C, V and A the block, Cmd+Up and Down transpose (Shift:
; an octave), Cmd+I puts a row in, Cmd+Backspace takes one out (Shift: in every channel). Alt+S
; saves (Shift: as), Cmd+O opens.
;
; Build:  rmac -p -m68040 -i../../../sdk -o tracker.app tracker.s

        include "nova68.i"

W               equ     596                     ; its contents' size, at first
H               equ     300
PATH            equ     192
SONG_MAX        equ     $800000                 ; what is heard, as an .n68s
UNDO_N          equ     24                      ; edits kept to be undone
UNDO_HEAD       equ     80                      ; each: the position's pattern and its rows, each channel's pattern …
UNDO_SLOT       equ     (UNDO_HEAD+TRK_PATSIZE) ; … and their cells; or −1 and the order list as it was, how many positions
                                                ;   and patterns, the cursor's position, and the channels' own patterns
LINE_H          equ     11
MONO_W          equ     6
TOP_H           equ     50                      ; the controls
STATUS_H        equ     16
ORD_W           equ     52                      ; the order list
HEAD_H          equ     14                      ; the channels' numbers over them
NUM_W           equ     26                      ; the rows' numbers
CH_W            equ     84                      ; a channel: 13 letters and a gap
ASK_W           equ     300
ASK_H           equ     92
BTN_W           equ     82
BTN_H           equ     22
NOTE_TOP        equ     119                     ; the highest note the keys play (B-8)
IP_ROWS         equ     7                       ; the instrument's page: its parameters in three columns …
IP_ROW_H        equ     17
IP_COL_W        equ     166
IP_LABEL_W      equ     62                      ; … each a label, then a stepper
IP_STEP_W       equ     100
SEG_W           equ     41
PAGES           equ     8
IP_TOP          equ     28                      ; the parameters' first row
NEWI_W          equ     44                      ; its New Instrument button
; a parameter's entry in ip_table
IPT_AT          equ     0                       ; W  its place in the block (IP_…)
IPT_MIN         equ     2
IPT_MAX         equ     4
IPT_STEP        equ     6                       ; W  a press …
IPT_BIG         equ     8                       ; W  … with Shift
IPT_KIND        equ     10                      ; W  0 whole, 1 tenths, 2 a choice, 3 hundredths, 4 a point
                                                ;    (P1 …) or Off, 5 a step or Stay, 6 semitones (in
                                                ;    hundredths), 7 a width or Same, 8 semitones or Same,
                                                ;    9 a note, 10 tenths of a percent or Once;
                                                ;    IPK_… with it
IPT_LABEL       equ     12                      ; L
IPT_UNIT        equ     16                      ; L  its unit, or the choices one after another
IPT_SIZE        equ     20

; the place in the keep block (APP_KEEP) of what NovaOS keeps: the file's path first, then
K_POS           equ     PATH                    ; W  the position
K_ROW           equ     (PATH+2)                ; W  the row
K_CHAN          equ     (PATH+4)                ; W  the channel
K_COL           equ     (PATH+6)                ; W  the column
K_OCTAVE        equ     (PATH+8)                ; W
K_INST          equ     (PATH+10)               ; W
K_NOFOLLOW      equ     (PATH+12)               ; W  not following the song as it plays

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_PANEL         equ     4
C_BORDER        equ     5
C_BORDERDARK    equ     6
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_RED           equ     19
C_SILVER        equ     67                      ; (the colours that stay as they are, whatever the look:
C_SNOW          equ     255                     ; silver, white and ink)
C_GROUND        equ     13                      ; the patterns': ink, dark
C_BEAT          equ     40                      ; every fourth row
C_CURROW        equ     83                      ; the cursor's row: the cube's dark blue
C_DIMMED        equ     45                      ; what is dim on that ground, whatever the look
C_PLAYROW       equ     25                      ; the row playing
C_SEL           equ     65                      ; a block chosen
C_EMPTY         equ     45                      ; (as C_DIMMED)
C_NOTE          equ     255                     ; (white)
C_INST          equ     58
C_VOL           equ     46
C_FX            equ     60

; the keys it uses beyond nova68.i's
KEY_TAB         equ     $2B
KEY_F1          equ     $3A
KEY_F3          equ     $3C
KEY_F4          equ     $3D
KEY_F6          equ     $3F
KEY_F7          equ     $40
KEY_F8          equ     $41
KEY_F9          equ     $42
KEY_I           equ     $0C
KEY_L           equ     $0F
KEY_K           equ     $0E
KEY_U           equ     $18
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
KEY_INSERT      equ     $49
KEY_1           equ     $1E
KEY_EQUALS      equ     $2E
KEY_R           equ     $15

; what plays (playing)
PL_SONG         equ     1
PL_PATTERN      equ     2
PL_NOTE         equ     3

; its controls (the table ctls)
CT_BUTTON       equ     0
CT_STEPPER      equ     1
CT_TOGGLE       equ     2
ID_PLAY         equ     1
ID_PATTERN      equ     2
ID_STOP         equ     3
ID_EDIT         equ     4
ID_SPEED        equ     5
ID_TEMPO        equ     6
ID_OCTAVE       equ     7
ID_INST         equ     8
ID_PAT          equ     9
ID_INSPOS       equ     10
ID_DELPOS       equ     11
ID_NEWPAT       equ     12
ID_ROWS         equ     13
ID_STEP         equ     14
ID_CHANS        equ     15
ID_FOLLOW       equ     16
NAME_X          equ     30                      ; the instrument's name, a field on its page
NAME_W          equ     80
NAME_MAX        equ     23                      ; its bytes at most (IP_NAME's room, its 0 after)
SEG_X           equ     (ORD_W+NAME_X+NAME_W+6) ; its pages' segments: Sound, LFO 1, LFO 2, Echo,
                                                ;   its envelope, its pan envelope, its table, its sample
PG_PLAIN        equ     0                       ; a page's kind: parameters only …
PG_ENV          equ     1                       ; … the volume envelope's graph with them …
PG_PANENV       equ     2                       ; … the pan envelope's …
PG_TABLE        equ     3                       ; … the table's steps …
PG_SAMPLE       equ     4                       ; … its sample's waves
IPK_STEP        equ     $100                    ; a parameter of the table's step chosen
IPK_OWN         equ     $200                    ; the tracker's own (not given to the host)
TSEL            equ     IP_SIZE                 ; the table's step chosen: after iblock's parameters
GR_X            equ     (ORD_W+10+IP_COL_W+4)   ; the graph, the steps' list: right of the parameters
GR_Y            equ     (TOP_H+IP_TOP)

; its menu's items
M_NEW           equ     1
M_OPEN          equ     2
M_SAVE          equ     3
M_SAVEAS        equ     4
M_PLAY          equ     5
M_PLAYPAT       equ     6
M_PLAYCUR       equ     7
M_STOP          equ     8
M_EDIT          equ     9
M_INSPOS        equ     10
M_DELPOS        equ     11
M_NEWPAT        equ     12
M_CLONE         equ     13
M_UP            equ     14
M_DOWN          equ     15
M_INSROW        equ     16
M_DELROW        equ     17
M_TAKEINST      equ     18
M_INSTVIEW      equ     19
M_NEWINST       equ     20
M_FOLLOW        equ     21
M_LINE          equ     22
M_DRUMS         equ     23
M_ARRANGE       equ     24
M_FX            equ     25
M_OWN           equ     26
M_LOOP          equ     27
M_DOUBLE        equ     28                      ; the piano roll's: the notes copied to after themselves, put in time …
M_INTIME        equ     29
M_CURVES        equ     30                      ; … the curves under it, one of them smoothed …
M_SMOOTH        equ     31
M_GRID          equ     40                      ; … and the grid: M_GRID + every so many rows

; what the file sheet is for, and what comes after the question about changes
S_OPEN          equ     1
S_SAVE          equ     2
S_INSTS         equ     3
S_SAMPLE        equ     4
ASK_CLOSE       equ     0
ASK_OPEN        equ     1
ASK_NEW         equ     2

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    TRK_SIZE+SONG_MAX+(UNDO_N*UNDO_SLOT)+TRK_PATSIZE+(2*MK_ROOM)    ; memory after its BSS
        dc.l    0                               ; (songs: the player's, on a double-click)
        dc.l    icon_pic                        ; its icon
        dc.l    menu                            ; its menu
        dc.l    keep                            ; what NovaOS keeps for it
        dc.l    APPF_SIZE|APPF_FILLS|APPF_RIGHT|APPK_MUSIC ; sized; all it shows its own; the right button

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  bsr     ticks
        cmp.l   #EV_PRESS,d0                    ; the right button: the piano roll's only
        bne.s   .drags
        clr.w   righted
        btst    #5,d3                           ; (MOD_RIGHT)
        beq.s   .which
        move.w  #1,righted
        tst.l   d4
        bne     none
        move.w  fs_on,d5
        or.w    asking,d5
        bne     none
        cmp.w   #VIEW_ARR,view
        bne     none
        bra.s   .which
.drags: cmp.l   #EV_DRAG,d0
        bne.s   .which
        tst.w   righted
        bne     none
.which: cmp.l   #WIN_FX,d4                      ; in Effects, a window of its own (tracker_fx.i)
        bne.s   .nofx
        jmp     fx_event
.nofx:  tst.l   d4                              ; in 303 Line or Drum Groove, theirs (tracker_make.i)
        beq.s   .own
        jmp     mk_event
.own:
        tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        bne.s   .notick
        jmp     mk_tick
.notick:
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Opened, a song read, saved ─────────────────────────────────────────────

; Opened: its memory shared out; with what NovaOS kept (D1 = 1), its song read again
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,image
        add.l   #TRK_SIZE,a0
        move.l  a0,song
        add.l   #SONG_MAX,a0
        move.l  a0,undo
        add.l   #(UNDO_N*UNDO_SLOT),a0
        move.l  a0,clip
        add.l   #TRK_PATSIZE,a0
        jsr     mk_open_app
        move.w  #W,win_w
        move.w  #H,win_h
        move.w  #3,octave
        move.w  #1,step
        move.w  #1,inst
        move.w  #1,edit
        move.w  #1,follow
        tst.l   d7
        beq.s   .new
        tst.b   keep
        beq.s   .new
        tst.w   keep+K_NOFOLLOW
        beq.s   .follows
        clr.w   follow
.follows:
        lea     keep,a0
        bsr     read_song
        bne.s   .gone
        move.w  keep+K_POS,pos                  ; where it was
        move.w  keep+K_ROW,row
        move.w  keep+K_CHAN,chan
        move.w  keep+K_COL,col
        move.w  keep+K_OCTAVE,octave
        move.w  keep+K_INST,inst
        bsr     tidy
        bra.s   .done
.gone:  clr.b   keep                            ; (no longer there)
.new:   bsr     new_song
.done:  bsr     make_title
        bra     none

; A new song (the host's: four channels, a pattern of 64 rows, no instruments), no file
new_song:
        lea     empty,a0
        bsr     read_song
        clr.b   keep
        rts

; The song A0 ("" a new one) read into the image → Z set if it was (the one there kept if not)
read_song:
        movem.l d1/a0,-(sp)
        move.l  a0,HOST+HOST_ARG0
        move.l  image,HOST+HOST_ARG1
        move.l  #TRK_SIZE,HOST+HOST_ARG2
        move.l  #HOST_TRACKREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .no
        cmp.l   #TRK_SIZE,d0
        bhi.s   .no
        bsr     stop
        clr.w   pos
        clr.w   row
        clr.w   chan
        clr.w   col
        clr.w   top_row
        clr.w   left_ch
        clr.w   ord_top
        clr.w   sel_on
        clr.w   modified
        clr.w   ucount
        clr.w   rcount
        clr.w   upos
        clr.l   msg
        clr.w   iblock_for
        bsr     own_clear
        bsr     tidy
        jsr     mk_newsong
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0
        tst.l   d0
        rts

; The song saved to its file (keep) → the answer; without one (or a module read), the sheet asks
; for a name
save:   tst.b   keep
        beq     save_as
        lea     keep,a0
        bsr     is_song
        bne     save_as
save_keep:
        lea     keep,a0
        move.l  a0,HOST+HOST_ARG0
        move.l  image,HOST+HOST_ARG1
        move.l  #HOST_TRACKWRITE,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bne.s   .fail
        lea     keep,a0                         ; (its samples looked for beside it now)
        move.l  image,a1
        lea     TRK_PATH(a1),a1
        bsr     copy
        clr.w   modified
        bsr     make_title
        move.l  #txt_saved,msg
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.fail:  move.l  #txt_notsaved,msg
        bra     redraw

; The sheet, to save as a name chosen
save_as:
        moveq   #FS_SAVE,d0
        moveq   #S_SAVE,d1
        lea     keep,a0
        tst.b   (a0)
        beq.s   .new
        bsr     is_song
        beq.s   .named
        bsr     song_name                       ; a module: its name as a tracker song
        bra.s   .named
.new:   lea     txt_newname,a0
.named: lea     kinds,a1
        lea     txt_saveas,a2
        bsr     fs_start
        bra     redraw

; The sheet, to open another
open_sheet:
        moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     keep,a0
        tst.b   (a0)
        bne.s   .named
        sub.l   a0,a0
.named: lea     kinds_open,a1
        lea     txt_opensong,a2
        bsr     fs_start
        bra     redraw

; The sheet chose A0 (D1 what for)
fs_chosen:
        cmp.w   #S_INSTS,d1
        beq     take_insts
        cmp.w   #S_SAMPLE,d1
        beq     sample_chosen
        cmp.w   #S_OPEN,d1
        bne.s   .save
        lea     pend,a1
        bsr     copy
        tst.w   modified
        beq     open_pend
        move.w  #ASK_OPEN,ask_then
        move.w  #1,asking
        bra     redraw
.save:  lea     keep,a1
        bsr     copy
        bra     save_keep

; The song in pend opened
open_pend:
        lea     pend,a0
        bsr     read_song
        bne.s   .no
        lea     pend,a0
        lea     keep,a1
        bsr     copy
        bsr     make_title
        bra     redraw
.no:    move.l  #txt_notsong,msg
        bra     redraw

; A file given (D1 its path, D2 = 1 dropped): a tracker song or a module opened, asked first with
; changes
file:   move.l  d1,a0
        bsr     is_song
        beq.s   .song
        bsr     is_module
        bne.s   .not
.song:  lea     pend,a1
        bsr     copy
        tst.w   modified
        beq     open_pend
        move.w  #ASK_OPEN,ask_then
        move.w  #1,asking
        bra     redraw
.not:   move.l  #txt_notsong,msg
        bra     redraw

; Z set if the path A0 ends with .amostrk
is_song:
        movem.l a1,-(sp)
        lea     ext_song,a1
        bsr     ends_with
        movem.l (sp)+,a1                        ; (the flags as they were)
        rts

; Z set if the path A0 is a module the tracker reads (.mod, .xm)
is_module:
        movem.l a1,-(sp)
        lea     ext_mod,a1
        bsr     ends_with
        beq.s   .done
        lea     ext_xm,a1
        bsr     ends_with
.done:  movem.l (sp)+,a1
        rts

; Z set if the path A0 ends with A1 (".mod" …, in small letters), small and capital letters alike
ends_with:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2                           ; the path's end, its length
.plen:  tst.b   (a2)+
        bne.s   .plen
        subq.l  #1,a2
        move.l  a2,d2
        sub.l   a0,d2
        move.l  a1,a0                           ; the ending's, its length
.elen:  tst.b   (a0)+
        bne.s   .elen
        subq.l  #1,a0
        move.l  a0,d1
        sub.l   a1,d1
        cmp.l   d1,d2
        blo.s   .no                             ; (the path is shorter)
        tst.w   d1
        beq.s   .yes
        subq.w  #1,d1
.cmp:   move.b  -(a2),d0
        cmp.b   #'A',d0
        blo.s   .low
        cmp.b   #'Z',d0
        bhi.s   .low
        add.b   #32,d0
.low:   cmp.b   -(a0),d0
        bne.s   .done                           ; (Z clear)
        dbf     d1,.cmp
.yes:   moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The module read (keep) named as a tracker song, .amostrk in place of its ending → A0 (suggest)
song_name:
        movem.l d0/a1-a2,-(sp)
        lea     keep,a0
        lea     suggest,a1
        sub.l   a2,a2                           ; (its last .)
.copy:  move.b  (a0)+,d0
        move.b  d0,(a1)+
        beq.s   .copied
        cmp.b   #'.',d0
        bne.s   .copy
        lea     -1(a1),a2
        bra.s   .copy
.copied:
        cmp.l   #0,a2
        bne.s   .dot
        lea     -1(a1),a2                       ; (none: at its end)
.dot:   lea     ext_song,a0
.ext:   move.b  (a0)+,(a2)+
        bne.s   .ext
        lea     suggest,a0
        movem.l (sp)+,d0/a1-a2
        rts

; Its window closes: with changes, asked first (and kept open)
close:  tst.w   modified
        bne.s   .ask
        bsr     stop
        bsr     unmute
        bra     none
.ask:   move.w  #ASK_CLOSE,ask_then
        move.w  #1,asking
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: the changes saved (a song without a file in a new one at the
; drive's top), where it was kept
leave:  bsr     unmute
        bsr     noted
        tst.w   modified
        beq     none
        lea     keep,a0                         ; (none, or a module read: a name of its own)
        bsr     is_song
        beq.s   .save
        bsr     free_name                       ; → keep
        tst.b   keep
        beq     none
.save:  bsr     save_keep
        bra     none

; Where it is, for NovaOS to keep (each frame: NovaOS may write it down at any time)
noted:  move.w  pos,keep+K_POS
        move.w  row,keep+K_ROW
        move.w  chan,keep+K_CHAN
        move.w  col,keep+K_COL
        move.w  octave,keep+K_OCTAVE
        move.w  inst,keep+K_INST
        move.l  d0,-(sp)
        moveq   #1,d0
        sub.w   follow,d0
        move.w  d0,keep+K_NOFOLLOW
        move.l  (sp)+,d0
        rts

; keep: a name at the drive's top that no file has, /untitled.amostrk, /untitled 2.amostrk … (none,
; keep empty, if they all are)
free_name:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #1,d2
.try:   lea     keep,a1
        lea     txt_untitled,a0
        bsr     append
        cmp.l   #1,d2
        beq.s   .ext
        move.b  #' ',(a1)+
        move.l  d2,d0
        moveq   #1,d1
        bsr     decimal
.ext:   lea     ext_song,a0
        bsr     append
        lea     keep,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        rom     ROM_CLOSE
        addq.l  #1,d2
        cmp.l   #100,d2
        blo.s   .try
        clr.b   keep
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; Its title: its file's name, a star after it when it has changes
make_title:
        movem.l d0/a0-a1,-(sp)
        lea     keep,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_tracker,a0
        bra.s   .put
.named: move.l  a0,a1                           ; the part after the last /
.last:  move.b  (a1)+,d0
        beq.s   .put
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a1,a0
        bra.s   .last
.put:   lea     title,a1
        moveq   #60,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        subq.l  #1,a1
        clr.b   (a1)
        tst.w   modified
        beq.s   .done
        lea     txt_star,a0
        bsr     append
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Changed: a star in its title
changed:
        move.w  #1,mk_stale
        tst.w   modified
        bne.s   .done
        move.w  #1,modified
        bsr     make_title
.done:  rts

; ── The song's parts ───────────────────────────────────────────────────────

; → A0 the image (its header's fields at TRK_…)
img:    move.l  image,a0
        rts

; The pattern at the position → D0
cur_pat:
        move.w  pos,d0
; The pattern at position D0 → D0
main_of:
        move.l  a0,-(sp)
        move.l  image,a0
        lea     TRK_ORDER(a0),a0
        and.l   #$FF,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        move.l  (sp)+,a0
        rts

; What the cursor's channel plays at the position: its own pattern there, or the position's → D0
chan_pat:
        move.l  d1,-(sp)
        move.w  pos,d0
        move.w  chan,d1
        bsr.s   pat_of
        move.l  (sp)+,d1
        rts
; What channel D1 plays at position D0 → D0
pat_of: movem.l d1/a0,-(sp)
        move.l  image,a0
        btst    #0,TRK_FLAGS+1(a0)              ; (TRKF_OWNORDER)
        beq.s   .main
        bsr.s   own_at
        move.w  (a0),d1
        beq.s   .main
        moveq   #0,d0
        move.w  d1,d0
        subq.w  #1,d0
        bra.s   .done
.main:  bsr.s   main_of
.done:  movem.l (sp)+,d1/a0
        rts

; Where channel D1's own pattern at position D0 is kept (+ 1, 0 none) → A0
own_at: movem.l d0-d1,-(sp)
        move.l  image,a0
        add.l   #TRK_OWN,a0
        and.l   #$FF,d0
        lsl.l   #6,d0
        add.l   d0,a0
        and.l   #$1F,d1
        add.l   d1,d1
        add.l   d1,a0
        movem.l (sp)+,d0-d1
        rts

; Whether a channel plays another pattern than position D0's there → Z set if none does
place_own:
        movem.l d0-d3/a0,-(sp)
        move.l  image,a0
        moveq   #0,d3
        btst    #0,TRK_FLAGS+1(a0)
        beq.s   .done
        move.w  TRK_CHANNELS(a0),d2
        subq.w  #1,d2
        moveq   #0,d1
        bsr.s   own_at
        bsr     main_of
.each:  move.w  (a0)+,d1
        beq.s   .next
        subq.w  #1,d1
        cmp.w   d0,d1
        beq.s   .next
        moveq   #1,d3
.next:  dbf     d2,.each
.done:  tst.l   d3
        movem.l (sp)+,d0-d3/a0
        rts

; Pattern D0's rows → D0
rows_of:
        move.l  a0,-(sp)
        and.l   #$FF,d0
        move.l  image,a0
        lea     TRK_ROWS(a0),a0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        move.l  (sp)+,a0
        rts

; The pattern at the position's rows → D0
cur_rows:
        bsr     cur_pat
        bra     rows_of

; Pattern D0's cells → A1
pat_addr:
        move.l  d0,-(sp)
        and.l   #$FF,d0
        swap    d0
        move.l  image,a1
        add.l   #TRK_PAT,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; The cell at row D0, channel D1 at the position → A1: of its own pattern there, if it has one (after that one's
; last row an empty cell of no pattern's)
cell_at:
        movem.l d0-d3,-(sp)
        and.l   #$FF,d0
        move.l  d0,d2
        move.w  pos,d0
        bsr     pat_of
        move.l  d0,d3
        bsr     rows_of
        cmp.w   d0,d2
        bhs.s   .none
        move.l  d3,d0
        bsr     pat_addr
        lsl.l   #8,d2
        add.l   d2,a1
        and.l   #$1F,d1
        lsl.l   #3,d1
        add.l   d1,a1
.done:  movem.l (sp)+,d0-d3
        rts
.none:  lea     no_cell,a1
        bsr     empty_cell
        bra.s   .done

; The song's channels → D0
channels:
        move.l  a0,-(sp)
        move.l  image,a0
        moveq   #0,d0
        move.w  TRK_CHANNELS(a0),d0
        move.l  (sp)+,a0
        rts

; The cursor and the views kept within the song
tidy:   movem.l d0-d1/a0,-(sp)
        move.l  image,a0
        move.w  TRK_NPOS(a0),d1
        cmp.w   pos,d1
        bhi.s   .pos
        subq.w  #1,d1
        move.w  d1,pos
.pos:   bsr     cur_rows
        cmp.w   row,d0
        bhi.s   .row
        subq.w  #1,d0
        move.w  d0,row
.row:   bsr     channels
        cmp.w   chan,d0
        bhi.s   .chan
        subq.w  #1,d0
        move.w  d0,chan
.chan:  cmp.w   #8,col
        blo.s   .col
        clr.w   col
.col:   move.w  octave,d0
        cmp.w   #8,d0
        bls.s   .oct
        move.w  #3,octave
.oct:   move.w  TRK_NINST(a0),d0
        beq.s   .noinst
        cmp.w   inst,d0
        bhs.s   .inst
        move.w  d0,inst
.inst:  tst.w   inst
        bne.s   .done
.noinst:
        move.w  #1,inst
.done:  movem.l (sp)+,d0-d1/a0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     layout
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        bsr     draw_top
        bsr     draw_order
        cmp.w   #VIEW_ARR,view
        beq.s   .arr
        tst.w   view
        bne.s   .inst
        bsr     draw_pattern
        bra.s   .status
.arr:   bsr     draw_arr
        bra.s   .status
.inst:  bsr     draw_inst
.status:
        bsr     draw_status
        tst.w   asking
        beq     none
        bsr     draw_ask
        bra     none

; How many rows and channels are shown, and which: the cursor's among them
layout: movem.l d0-d2,-(sp)
        moveq   #0,d0                           ; the rows: under the channels' numbers
        move.w  win_h,d0
        sub.w   #TOP_H+HEAD_H+STATUS_H+2,d0
        bpl.s   .rh
        moveq   #0,d0
.rh:    divu.w  #LINE_H,d0
        tst.w   d0
        bne.s   .rh1
        moveq   #1,d0
.rh1:   move.w  d0,shown_rows
        moveq   #0,d0                           ; the channels: as many as are whole
        move.w  win_w,d0
        sub.w   #ORD_W+1+NUM_W+4,d0
        bpl.s   .cw
        moveq   #0,d0
.cw:    divu.w  #CH_W,d0
        tst.w   d0
        bne.s   .cw1
        moveq   #1,d0
.cw1:   move.w  d0,shown_chans
        move.w  row,d0                          ; the cursor's row among those shown
        cmp.w   top_row,d0
        bhs.s   .below
        move.w  d0,top_row
.below: move.w  top_row,d1
        add.w   shown_rows,d1
        cmp.w   d1,d0
        blo.s   .rowok
        sub.w   shown_rows,d0
        addq.w  #1,d0
        move.w  d0,top_row
.rowok: bsr     cur_rows                        ; (no rows hidden below the last)
        sub.w   shown_rows,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.w   top_row,d0
        bhs.s   .top
        move.w  d0,top_row
.top:   move.w  chan,d0                         ; the cursor's channel
        cmp.w   left_ch,d0
        bhs.s   .right
        move.w  d0,left_ch
.right: move.w  left_ch,d1
        add.w   shown_chans,d1
        cmp.w   d1,d0
        blo.s   .chok
        sub.w   shown_chans,d0
        addq.w  #1,d0
        move.w  d0,left_ch
.chok:  moveq   #0,d0                           ; the order list: the position among those shown
        move.w  win_h,d0
        sub.w   #TOP_H+STATUS_H+4,d0
        divu.w  #LINE_H,d0
        tst.w   d0
        bne.s   .o1
        moveq   #1,d0
.o1:    move.w  d0,shown_ord
        move.w  pos,d0
        cmp.w   ord_top,d0
        bhs.s   .obelow
        move.w  d0,ord_top
.obelow:
        move.w  ord_top,d1
        add.w   shown_ord,d1
        cmp.w   d1,d0
        blo.s   .done
        sub.w   shown_ord,d0
        addq.w  #1,d0
        move.w  d0,ord_top
.done:  movem.l (sp)+,d0-d2
        rts

; The controls at the top
draw_top:
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #TOP_H-1,d4
        moveq   #C_PANEL,d5
        rom     ROM_GFXFILL
        moveq   #TOP_H-1,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     ctls,a2
.ctl:   move.w  (a2),d6                         ; kind, −1 after the last
        bmi.s   .done
        move.w  10(a2),d0                       ; its label → A0
        bsr     label
        moveq   #0,d1
        move.w  2(a2),d1
        moveq   #0,d2
        move.w  4(a2),d2
        moveq   #0,d3
        move.w  6(a2),d3
        moveq   #0,d4
        move.w  8(a2),d4
        cmp.w   #CT_STEPPER,d6
        bne.s   .button
        rom     ROM_GUISTEPPER
        bra.s   .next
.button:
        move.w  10(a2),d0                       ; a button on (lit): editing, what plays
        bsr     lit_control
        move.l  d0,d5
        rom     ROM_GUIBUTTON
.next:  lea     12(a2),a2
        bra.s   .ctl
.done:  rts

; Control D0 lit → D0 = 1, or 0
lit_control:
        cmp.w   #ID_EDIT,d0
        bne.s   .follow
        moveq   #0,d0
        move.w  edit,d0
        rts
.follow:
        cmp.w   #ID_FOLLOW,d0
        bne.s   .play
        moveq   #0,d0
        move.w  follow,d0
        rts
.play:  cmp.w   #ID_PLAY,d0
        bne.s   .patt
        cmp.w   #PL_SONG,playing
        seq     d0
        and.l   #1,d0
        rts
.patt:  cmp.w   #ID_PATTERN,d0
        bne.s   .off
        cmp.w   #PL_PATTERN,playing
        seq     d0
        and.l   #1,d0
        rts
.off:   moveq   #0,d0
        rts

; Control D0's label → A0 (in lbl_buf when it has a number)
label:  movem.l d0-d2/a1,-(sp)
        lea     lbl_buf,a1
        move.l  image,a0
        cmp.w   #ID_SPEED,d0
        bne.s   .tempo
        moveq   #0,d0
        move.w  TRK_SPEED(a0),d0
        lea     txt_l_speed,a0
        bra     .num
.tempo: cmp.w   #ID_TEMPO,d0
        bne.s   .oct
        moveq   #0,d0
        move.w  TRK_TEMPO(a0),d0
        lea     txt_l_tempo,a0
        bra     .num
.oct:   cmp.w   #ID_OCTAVE,d0
        bne.s   .rows
        moveq   #0,d0
        move.w  octave,d0
        lea     txt_l_octave,a0
        bra     .num
.rows:  cmp.w   #ID_ROWS,d0
        bne.s   .chans
        bsr     cur_rows
        lea     txt_l_rows,a0
        bra     .num
.chans: cmp.w   #ID_CHANS,d0                    ; the channels: "4 ch"
        bne.s   .step
        moveq   #0,d0
        move.w  TRK_CHANNELS(a0),d0
        moveq   #1,d1
        bsr     decimal
        lea     txt_l_ch,a0
        bsr     append
        bra     .made
.step:  cmp.w   #ID_STEP,d0
        bne.s   .pat
        moveq   #0,d0
        move.w  step,d0
        lea     txt_l_step,a0
        bra     .num
.pat:   cmp.w   #ID_PAT,d0
        bne.s   .inst
        bsr     cur_pat
        lea     txt_l_pattern,a0
        bsr     append
        moveq   #2,d1
        bsr     decimal
        bra     .made
.inst:  cmp.w   #ID_INST,d0
        bne.s   .fixed
        tst.w   TRK_NINST(a0)
        bne.s   .named
        lea     txt_noinst,a0
        bra     .done
.named: moveq   #0,d0                           ; its number in hex, then its name
        move.w  inst,d0
        bsr     hex2
        move.b  #' ',(a1)+
        move.w  inst,d0
        subq.w  #1,d0
        mulu.w  #32,d0
        lea     TRK_NAMES(a0),a0
        add.l   d0,a0
        moveq   #19,d0                          ; (cut to fit)
.name:  move.b  (a0)+,(a1)+
        dbeq    d0,.name
        subq.l  #1,a1
        bra.s   .made
.fixed: lea     labels,a0                       ; a button's own
        subq.w  #1,d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),a0
        bra.s   .done
.num:   bsr     append                          ; A0 its name, D0 its number
        moveq   #1,d1
        bsr     decimal
.made:  clr.b   (a1)
        lea     lbl_buf,a0
.done:  movem.l (sp)+,d0-d2/a1
        rts

; The order list, at the left
draw_order:
        moveq   #0,d1
        moveq   #TOP_H,d2
        moveq   #ORD_W,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #TOP_H+STATUS_H,d4
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        moveq   #ORD_W,d1
        moveq   #1,d3
        moveq   #C_BORDERDARK,d5
        rom     ROM_GFXFILL
        move.l  image,a3
        moveq   #0,d7
        move.w  ord_top,d7                      ; each position shown
        moveq   #0,d6                           ; its line
.line:  cmp.w   TRK_NPOS(a3),d7
        bhs     .done
        cmp.w   shown_ord,d6
        bhs     .done
        move.l  d6,d2
        mulu.w  #LINE_H,d2
        add.l   #TOP_H+3,d2
        cmp.w   pos,d7                          ; the position: lit
        bne.s   .plain
        moveq   #0,d1
        subq.l  #1,d2
        moveq   #ORD_W,d3
        moveq   #LINE_H,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        addq.l  #1,d2
.plain: lea     lbl_buf,a1                      ; "position pattern"
        move.l  d7,d0
        moveq   #3,d1
        bsr     decimal
        move.b  #' ',(a1)+
        move.l  d7,d0
        bsr     place_own                       ; (a channel has a pattern of its own there: a +)
        beq.s   .same
        move.b  #'+',-1(a1)
.same:  bsr     main_of
        moveq   #3,d1
        bsr     decimal
        clr.b   (a1)
        lea     lbl_buf,a0
        moveq   #4,d1
        moveq   #C_SILVER,d3
        cmp.w   playpos,d7                      ; the one playing: green
        bne.s   .colour
        cmp.w   #PL_SONG,playing
        bne.s   .colour
        moveq   #C_VOL,d3
.colour:
        cmp.w   pos,d7
        bne.s   .t2
        move.l  #C_SNOW,d3
.t2:    moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        addq.w  #1,d6
        bra     .line
.done:  rts

; The pattern at the position: the channels' numbers, then its rows
draw_pattern:
        moveq   #ORD_W+1,d1
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   d1,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #TOP_H+STATUS_H,d4
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        bsr     channels
        move.l  d0,d6                           ; the song's channels
        moveq   #0,d7                           ; the channels' numbers
.head:  move.w  left_ch,d0
        add.w   d7,d0
        cmp.w   d6,d0
        bhs     .rows
        cmp.w   shown_chans,d7
        bhs.s   .rows
        addq.w  #1,d0
        lea     lbl_buf,a1
        moveq   #1,d1
        bsr     decimal
        clr.b   (a1)
        moveq   #C_DIMMED,d3                    ; muted: red, and said
        move.w  left_ch,d2
        add.w   d7,d2
        move.l  mute,d1
        btst    d2,d1
        beq.s   .heard
        lea     txt_muted,a0
        bsr     append
        clr.b   (a1)
        moveq   #C_RED,d3
.heard: move.w  d2,d1                           ; its own pattern here: which
        move.w  pos,d0
        bsr     pat_of
        move.l  d0,d2
        bsr     cur_pat
        cmp.w   d0,d2
        beq.s   .placed
        move.b  #' ',(a1)+
        move.b  #'P',(a1)+
        move.l  d2,d0
        moveq   #2,d1
        bsr     decimal
        clr.b   (a1)
        cmp.b   #C_RED,d3
        beq.s   .placed
        moveq   #C_SILVER,d3
.placed:
        lea     lbl_buf,a0
        bsr     chan_x                          ; → D1
        moveq   #TOP_H+3,d2
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        bra     .head
.rows:  bsr     cur_rows
        move.w  d0,d5                           ; its rows
        moveq   #0,d7                           ; each row shown
.row:   move.w  top_row,d0
        add.w   d7,d0
        cmp.w   d5,d0
        bhs     .done
        cmp.w   shown_rows,d7
        bhs     .done
        move.w  d0,d4
        bsr     draw_row
        addq.w  #1,d7
        bra.s   .row
.done:  rts

; Channel D7's (of those shown) x → D1
chan_x: moveq   #0,d1
        move.w  d7,d1
        mulu.w  #CH_W,d1
        add.l   #ORD_W+1+NUM_W+4,d1
        rts

; Row D4 (D7 of those shown, D6 the song's channels) drawn
draw_row:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d2                           ; its y
        move.w  d7,d2
        mulu.w  #LINE_H,d2
        add.l   #TOP_H+HEAD_H,d2
        move.l  d2,a3
        moveq   #0,d5                           ; its stripe: playing, the cursor's, a beat
        bsr     play_here
        tst.l   d0
        bne.s   .notplay
        moveq   #C_PLAYROW,d5
        bra.s   .stripe
.notplay:
        cmp.w   row,d4
        bne.s   .notcur
        moveq   #C_CURROW,d5
        bra.s   .stripe
.notcur:
        move.w  d4,d0
        and.w   #3,d0
        bne.s   .nostripe
        moveq   #C_BEAT,d5
.stripe:
        moveq   #ORD_W+1,d1
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   d1,d3
        move.l  d4,-(sp)
        moveq   #LINE_H,d4
        rom     ROM_GFXFILL
        move.l  (sp)+,d4
.nostripe:
        tst.w   sel_on                          ; the block chosen, on this row
        beq.s   .nosel
        bsr     block                           ; → D0 – D3: rows, channels
        cmp.w   d0,d4
        blo.s   .nosel
        cmp.w   d1,d4
        bhi.s   .nosel
        move.w  d2,d0                           ; its channels among those shown
        sub.w   left_ch,d0
        bpl.s   .sfirst
        moveq   #0,d0
.sfirst:
        move.w  d3,d1
        sub.w   left_ch,d1
        bmi.s   .nosel
        cmp.w   shown_chans,d1
        blo.s   .slast
        move.w  shown_chans,d1
        subq.w  #1,d1
.slast: cmp.w   d0,d1
        blt.s   .nosel
        sub.w   d0,d1
        addq.w  #1,d1
        mulu.w  #CH_W,d1
        move.l  d1,d3
        move.l  d7,-(sp)
        move.w  d0,d7
        bsr     chan_x
        move.l  (sp)+,d7
        subq.l  #3,d1
        move.l  a3,d2
        move.l  d4,-(sp)
        moveq   #LINE_H,d4
        moveq   #C_SEL,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d4
.nosel: lea     lbl_buf,a1                      ; its number
        moveq   #0,d0
        move.w  d4,d0
        moveq   #3,d1
        bsr     decimal
        clr.b   (a1)
        lea     lbl_buf,a0
        moveq   #ORD_W+4,d1
        move.l  a3,d2
        addq.l  #1,d2
        moveq   #C_DIMMED,d3
        move.l  d4,-(sp)
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,d4
        moveq   #0,d7                           ; its cells
.cell:  move.w  left_ch,d1
        add.w   d7,d1
        cmp.w   d6,d1
        bhs.s   .done
        cmp.w   shown_chans,d7
        bhs.s   .done
        move.w  d4,d0
        bsr     cell_at                         ; → A1
        move.l  d1,-(sp)
        bsr     chan_x
        move.l  d1,d0                           ; (its x)
        move.l  (sp)+,d1
        cmp.w   row,d4                          ; the cursor: its column lit
        bne.s   .drawcell
        cmp.w   chan,d1
        bne.s   .drawcell
        movem.l d0-d5,-(sp)
        move.w  col,d2
        add.w   d2,d2
        lea     col_x,a0
        moveq   #0,d1
        move.w  (a0,d2.w),d1
        add.l   d0,d1
        subq.l  #1,d1
        lea     col_w,a0
        moveq   #0,d3
        move.w  (a0,d2.w),d3
        addq.l  #2,d3
        move.l  a3,d2
        moveq   #LINE_H,d4
        moveq   #C_ACCENT,d5
        tst.w   edit
        bne.s   .lit
        moveq   #C_BORDERDARK,d5
.lit:   rom     ROM_GFXFILL
        movem.l (sp)+,d0-d5
.drawcell:
        move.l  d0,d1
        move.l  a3,d2
        addq.l  #1,d2
        bsr     draw_cell
        addq.w  #1,d7
        bra     .cell
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Row D4 of the pattern shown: the one playing → D0 = 0
play_here:
        moveq   #1,d0
        tst.w   playing
        beq.s   .done
        cmp.w   #PL_NOTE,playing
        beq.s   .done
        cmp.w   #PL_PATTERN,playing
        bne.s   .song
        bsr.s   same_here
        bne.s   .no
        bra.s   .row
.song:  move.w  playpos,d0
        cmp.w   pos,d0
        bne.s   .no
.row:
        moveq   #0,d0
        cmp.w   playrow,d4
        beq.s   .done
.no:    moveq   #1,d0
.done:  rts

; The position that plays alone (PL_PATTERN) is the one shown, or plays the same → Z set
same_here:
        movem.l d0-d1,-(sp)
        move.w  playpat,d0
        cmp.w   pos,d0
        beq.s   .done
        bsr     place_own
        bne.s   .done
        bsr     main_of
        move.w  d0,d1
        move.w  pos,d0
        bsr     place_own
        bne.s   .done
        bsr     main_of
        cmp.w   d0,d1
.done:  movem.l (sp)+,d0-d1
        rts

; The cell A1 at D1, D2: "C-4 01 40 A04", what is empty dim
draw_cell:
        movem.l d0-d4/a0-a2,-(sp)
        moveq   #STYLE_FIXED,d4
        lea     cell_txt,a2
        moveq   #0,d0                           ; the note
        move.b  (a1),d0
        bne.s   .note
        move.l  #$2D2D2D00,(a2)
        moveq   #C_EMPTY,d3
        bra.s   .put
.note:  cmp.b   #$FF,d0
        bne.s   .named
        move.l  #$3D3D3D00,(a2)
        moveq   #C_SILVER,d3
        bra.s   .put
.named: divu.w  #12,d0                          ; its name, then its octave
        move.l  d0,d3
        swap    d3
        add.w   d3,d3
        lea     note_names,a0
        move.b  (a0,d3.w),(a2)
        move.b  1(a0,d3.w),1(a2)
        subq.w  #1,d0
        add.b   #'0',d0
        move.b  d0,2(a2)
        clr.b   3(a2)
        move.l  #C_NOTE,d3
.put:   move.l  a2,a0
        rom     ROM_GFXTEXT
        add.l   #4*MONO_W,d1
        move.b  1(a1),d0                        ; the instrument
        moveq   #C_INST,d3
        bsr     .hex
        add.l   #3*MONO_W,d1
        move.b  2(a1),d0                        ; the volume
        cmp.b   #$FF,d0
        bne.s   .vol
        moveq   #0,d0
        bra.s   .vol0
.vol:   addq.b  #1,d0                           ; (0 shows as 00, none as ..)
.vol0:  moveq   #C_VOL,d3
        bsr     .hexv
        add.l   #3*MONO_W,d1
        move.b  3(a1),d0                        ; the effect
        bne.s   .fx
        move.l  #$2E2E2E00,(a2)
        moveq   #C_EMPTY,d3
        bra.s   .fxput
.fx:    move.b  d0,(a2)
        lea     1(a2),a0
        moveq   #0,d0
        move.b  4(a1),d0
        bsr     hex_at
        clr.b   3(a2)
        moveq   #C_FX,d3
.fxput: move.l  a2,a0
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4/a0-a2
        rts
; Two hex digits of D0 in colour D3, ".." for 0
.hex:   tst.b   d0
        bne.s   .digits
        move.l  #$2E2E0000,(a2)
        move.l  d3,-(sp)
        moveq   #C_EMPTY,d3
        move.l  a2,a0
        rom     ROM_GFXTEXT
        move.l  (sp)+,d3
        rts
.digits:
        move.l  a2,a0
        and.l   #$FF,d0
        bsr     hex_at
        clr.b   2(a2)
        rom     ROM_GFXTEXT
        rts
; The volume: D0 = 0 none, otherwise one more than it
.hexv:  tst.b   d0
        beq.s   .hex
        subq.b  #1,d0
        bra.s   .digits

; The line at the bottom: editing, where the cursor is, a message
draw_status:
        moveq   #0,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #STATUS_H,d4
        moveq   #C_PANEL,d5
        rom     ROM_GFXFILL
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        addq.l  #4,d2
        moveq   #8,d1
        lea     txt_editing,a0
        moveq   #C_RED,d3
        tst.w   edit
        bne.s   .ed
        lea     txt_playing,a0
        moveq   #C_TEXTDIM,d3
.ed:    moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #60,d1
        lea     lbl_buf,a1                      ; "Position 3 of 12 · Row 12 · Channel 2"
        lea     txt_s_pos,a0
        bsr     append
        moveq   #0,d0
        move.w  pos,d0
        moveq   #1,d1
        bsr     decimal
        lea     txt_s_of,a0
        bsr     append
        move.l  image,a0
        move.w  TRK_NPOS(a0),d0
        bsr     decimal
        lea     txt_s_row,a0
        bsr     append
        move.w  row,d0
        bsr     decimal
        lea     txt_s_chan,a0
        bsr     append
        move.w  chan,d0
        addq.w  #1,d0
        bsr     decimal
        bsr     cur_pat                         ; ", pattern 07 of its own"
        move.l  d0,d2
        bsr     chan_pat
        cmp.w   d0,d2
        beq.s   .said
        lea     txt_s_plays,a0
        bsr     append
        moveq   #2,d1
        bsr     decimal
        lea     txt_s_own,a0
        bsr     append
.said:  moveq   #0,d2                           ; (its y again)
        move.w  win_h,d2
        sub.w   #STATUS_H-4,d2
        clr.b   (a1)
        lea     lbl_buf,a0
        moveq   #60,d1
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  d0,d1                           ; then the message
        add.l   #16,d1
        move.l  msg,d0
        beq.s   .done
        move.l  d0,a0
        moveq   #C_TEXTDIM,d3
        rom     ROM_GFXTEXT
.done:  rts

; The question when it closes (or opens another) with changes
draw_ask:
        bsr     ask_box                         ; → D1, D2 its top left
        movem.l d1-d2,-(sp)
        move.l  #ASK_W,d3
        move.l  #ASK_H,d4
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        movem.l (sp),d1-d2
        add.l   #16,d1
        add.l   #14,d2
        lea     txt_ask,a0
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        add.l   #16,d2
        lea     title,a0
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #2,d7                           ; the buttons
.btn:   movem.l (sp),d1-d2
        bsr     ask_button                      ; → D1 … D4, A0
        moveq   #0,d5
        cmp.w   #2,d7
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUIBUTTON
        dbf     d7,.btn
        addq.l  #8,sp
        rts

; → D1, D2: the question's top left, in the middle of the window
ask_box:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #ASK_W,d1
        asr.l   #1,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #ASK_H,d2
        asr.l   #1,d2
        rts

; Button D7 (0 Don't Save, 1 Cancel, 2 Save) of the question at D1, D2 → D1 … D4 its place, A0
; its label
ask_button:
        add.l   #ASK_H-BTN_H-12,d2
        move.l  #ASK_W-12-BTN_W,d0
        lea     txt_save,a0
        cmp.w   #2,d7
        beq.s   .place
        sub.l   #BTN_W+8,d0
        lea     txt_cancel,a0
        cmp.w   #1,d7
        beq.s   .place
        moveq   #12,d0
        lea     txt_dontsave,a0
.place: add.l   d0,d1
        move.l  #BTN_W,d3
        moveq   #BTN_H,d4
        rts

; ── Pressed, dragged, scrolled ─────────────────────────────────────────────

; Pressed at D1, D2 (D3: Shift …)
press:  move.l  d1,d5
        move.l  d2,d6
        move.l  d3,d4
        clr.w   dragging
        tst.w   asking
        bne     ask_press
        tst.w   naming                          ; in the name being typed: its cursor there
        beq.s   .nmgiven
        bsr     name_place
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nmgiven
        lea     name_buf,a0
        move.l  d5,d2
        move.l  name_cur,d5                     ; (as it is drawn: −1 at its end)
        bpl.s   .nmhit
        move.l  #$7FFF,d5
.nmhit: rom     ROM_GUIFIELDHIT
        move.l  d0,name_cur
        bra     redraw
.nmgiven:
        bsr     name_commit                     ; (a name being typed: given first)
        cmp.l   #TOP_H,d6                       ; the controls
        blt     press_ctl
        moveq   #0,d0
        move.w  win_h,d0
        sub.w   #STATUS_H,d0
        cmp.l   d0,d6
        bge     none
        cmp.l   #ORD_W,d5                       ; the order list: a position chosen
        bge.s   .right
        bra.s   .order
.right: cmp.w   #VIEW_ARR,view                  ; the clips and the piano roll
        beq     arr_press
        tst.w   view                            ; the instrument's page
        bne     inst_press
        cmp.l   #TOP_H+HEAD_H,d6                ; a channel's number: muted, or alone (Shift)
        blt     mute_press
        bra     .grid
.order:
        move.l  d6,d0
        sub.l   #TOP_H+2,d0
        bmi     none
        divu.w  #LINE_H,d0
        add.w   ord_top,d0
        move.l  image,a0
        cmp.w   TRK_NPOS(a0),d0
        bhs     none
        move.w  d0,pos
        clr.w   sel_on
        bsr     tidy
        bra     redraw
.grid:  bsr     grid_at                         ; → D0 row, D1 channel, D2 column; N none
        bmi     none
        btst    #0,d4                           ; Shift: the block to there
        beq.s   .place
        tst.w   sel_on
        bne.s   .to
        move.w  row,sel_row
        move.w  chan,sel_chan
        move.w  #1,sel_on
.to:    move.w  d0,row
        move.w  d1,chan
        bra     redraw
.place: move.w  d0,row
        move.w  d1,chan
        move.w  d2,col
        clr.w   sel_on
        move.w  d0,sel_row                      ; (dragged: a block from here)
        move.w  d1,sel_chan
        move.w  #1,dragging
        bra     redraw

; The button held: the block to where it is
drag:   tst.w   dragging
        beq     none
        cmp.w   #2,dragging                     ; (2: an envelope's point, 3 a sample's loop)
        beq     env_drag
        cmp.w   #3,dragging
        beq     sample_drag
        bhi     arr_drag                        ; (4 and up: the Arrange page's, DR_…)
        move.l  d1,d5
        move.l  d2,d6
        bsr     grid_at
        bmi     none
        cmp.w   row,d0
        bne.s   .moved
        cmp.w   chan,d1
        beq     none
.moved: move.w  d0,row
        move.w  d1,chan
        move.w  #1,sel_on
        bra     redraw

; The cell at D5, D6 → D0 row, D1 channel, D2 column (N set if not on one; the nearest row)
grid_at:
        move.l  d6,d0
        sub.l   #TOP_H+HEAD_H,d0
        bpl.s   .y
        moveq   #0,d0
.y:     divu.w  #LINE_H,d0
        and.l   #$FFFF,d0
        add.w   top_row,d0
        move.l  d0,-(sp)
        bsr     cur_rows
        move.l  d0,d1
        move.l  (sp)+,d0
        cmp.w   d1,d0
        blo.s   .rowok
        move.w  d1,d0
        subq.w  #1,d0
.rowok: move.l  d5,d1
        sub.l   #ORD_W+1+NUM_W+4-3,d1
        bmi.s   .no
        divu.w  #CH_W,d1
        move.l  d1,d2                           ; (in it: the remainder)
        swap    d2
        and.l   #$FFFF,d1
        cmp.w   shown_chans,d1
        bhs.s   .no
        add.w   left_ch,d1
        move.l  d0,d3
        bsr     channels
        cmp.w   d0,d1
        bhs.s   .no
        move.l  d3,d0
        and.l   #$FFFF,d2                       ; the column: the last that starts before it
        subq.w  #3,d2
        lea     col_x,a0
        moveq   #7,d3
.col:   move.w  d3,d7
        add.w   d7,d7
        cmp.w   (a0,d7.w),d2
        bge.s   .found
        subq.w  #1,d3
        bne.s   .col
.found: move.l  d3,d2
        moveq   #0,d3                           ; (N clear)
        rts
.no:    moveq   #-1,d3
        rts

; The wheel: the cursor's row moved
wheel:  cmp.w   #VIEW_ARR,view
        beq     arr_wheel
        move.l  d1,d0
        muls.w  #2,d0
        add.w   row,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,row
        bsr     clamp_row
        bra     redraw

; The cursor's row within the pattern
clamp_row:
        move.l  d0,-(sp)
        bsr     cur_rows
        cmp.w   row,d0
        bhi.s   .ok
        subq.w  #1,d0
        move.w  d0,row
.ok:    move.l  (sp)+,d0
        rts

; A press among the controls (D5, D6; D4 the keys held)
press_ctl:
        lea     ctls,a2
.ctl:   move.w  (a2),d7
        bmi     none
        moveq   #0,d1
        move.w  2(a2),d1
        moveq   #0,d2
        move.w  4(a2),d2
        moveq   #0,d3
        move.w  6(a2),d3
        moveq   #0,d0
        move.w  8(a2),d0
        move.l  d4,-(sp)
        move.l  d0,d4
        rom     ROM_GUIHIT                      ; (D5, D6 the point)
        move.l  (sp)+,d4
        tst.l   d0
        bne.s   .hit
        lea     12(a2),a2
        bra.s   .ctl
.hit:   moveq   #0,d0                           ; a stepper: which end (−1, +1, 0 the middle)
        cmp.w   #CT_STEPPER,d7
        bne.s   .act
        move.l  d5,d0                           ; (its ends as wide as it is high)
        sub.l   d1,d0
        cmp.w   8(a2),d0
        blt.s   .less
        add.l   d1,d3
        sub.w   8(a2),d3
        cmp.l   d3,d5
        bge.s   .more
        cmp.w   #ID_INST,10(a2)                 ; the instrument's name: its page
        beq     toggle_view
        bra     none
.more:
        moveq   #1,d0
        bra.s   .act
.less:  moveq   #-1,d0
.act:   moveq   #1,d2                           ; (with Shift: ten or 16 at a time)
        btst    #0,d4
        beq.s   .one
        moveq   #10,d2
.one:   muls.w  d2,d0
        move.w  10(a2),d1
        bra     control

; Control D1 used (D0: a stepper's change; ±10 with Shift)
control:
        move.l  image,a0
        cmp.w   #ID_PLAY,d1
        beq     play_song
        cmp.w   #ID_PATTERN,d1
        beq     play_pattern
        cmp.w   #ID_STOP,d1
        beq     stop_now
        cmp.w   #ID_EDIT,d1
        beq     toggle_edit
        cmp.w   #ID_FOLLOW,d1
        beq     toggle_follow
        cmp.w   #ID_INSPOS,d1
        beq     ins_pos
        cmp.w   #ID_DELPOS,d1
        beq     del_pos
        cmp.w   #ID_NEWPAT,d1
        beq     new_pat
        cmp.w   #ID_SPEED,d1
        bne.s   .tempo
        lea     TRK_SPEED(a0),a1
        moveq   #1,d1
        moveq   #31,d2
        bra.s   .speed
.tempo: cmp.w   #ID_TEMPO,d1
        bne.s   .chans
        lea     TRK_TEMPO(a0),a1
        moveq   #32,d1
        move.l  #255,d2
.speed: bsr     step_word                       ; heard at once, the song playing on
        bsr     changed
        bsr     live_speed
        bra     redraw
.chans: cmp.w   #ID_CHANS,d1
        bne.s   .oct
        lea     TRK_CHANNELS(a0),a1
        moveq   #3,d1
        moveq   #32,d2
        bsr     step_word
        bsr     changed
        bsr     restructured
        bsr     tidy
        bra     redraw
.oct:   cmp.w   #ID_OCTAVE,d1
        bne.s   .step
        lea     octave,a1
        moveq   #0,d1
        moveq   #8,d2
        bra     .own
.step:  cmp.w   #ID_STEP,d1
        bne.s   .inst
        lea     step,a1
        moveq   #0,d1
        moveq   #16,d2
        bra     .own
.inst:  cmp.w   #ID_INST,d1
        bne.s   .pat
        lea     inst,a1
        moveq   #1,d1
        moveq   #0,d2
        move.w  TRK_NINST(a0),d2
        bne     .own
        moveq   #1,d2
        bra.s   .own
.pat:   cmp.w   #ID_PAT,d1
        bne.s   .rows
        move.l  d0,-(sp)
        move.w  pos,d0
        add.w   #$1000,d0
        bsr     keep_order
        move.l  (sp)+,d0
        lea     TRK_ORDER(a0),a1
        moveq   #0,d1
        move.w  pos,d1
        add.l   d1,a1
        add.l   d1,a1
        moveq   #0,d1
        moveq   #0,d2
        move.w  TRK_NPAT(a0),d2
        subq.w  #1,d2
        bra.s   .song
.rows:  cmp.w   #ID_ROWS,d1
        bne     none
        move.l  d0,-(sp)                        ; (undone as an edit of the pattern)
        bsr     cur_pat
        bsr     keep_undo
        lea     TRK_ROWS(a0),a1
        add.l   d0,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        moveq   #1,d1
        move.l  #256,d2
        bsr     step_word
        bsr     clamp_row
        bsr     changed
        bsr     restructured
        bra     redraw
.song:  bsr     step_word                       ; the song's: a change
        bsr     changed
        bsr     restructured
        bra     redraw
.own:   bsr     step_word
        clr.w   iblock_for                      ; (another instrument: its page read again)
        bra     redraw

; The word at A1 changed by D0, kept within D1 – D2
step_word:
        move.l  d3,-(sp)
        move.w  (a1),d3
        ext.l   d3
        add.l   d0,d3
        cmp.l   d1,d3
        bge.s   .low
        move.l  d1,d3
.low:   cmp.l   d2,d3
        ble.s   .high
        move.l  d2,d3
.high:  move.w  d3,(a1)
        move.l  (sp)+,d3
        rts

; ── Keys ────────────────────────────────────────────────────────────────────

; A key (D2, D3 the keys held); typed characters are not wanted
key:    move.l  d3,d4
        tst.w   asking
        bne     ask_keys
        tst.w   naming
        bne     name_keys
        tst.l   d1
        bne     none
        move.l  d2,d0
        and.l   #$FFFF,d0
        cmp.w   #DR_CLIP,dragging               ; (a clip held: Esc lets it be)
        beq     clip_key
        clr.l   msg
        cmp.w   #VIEW_ARR,view                  ; (no blocks there, no columns: its notes)
        bne.s   .held
        clr.w   sel_on
        clr.w   col
.held:  move.w  d4,d1
        and.w   #MOD_CMD|MOD_CTRL,d1
        bne     cmd_keys
        btst    #2,d4                           ; Alt: saving
        bne     alt_keys
        cmp.w   #KEY_F3,d0                      ; F3: the instrument's page, or the pattern again
        beq     toggle_view
        cmp.w   #KEY_F9,d0                      ; F9: the arrangement, or the pattern again
        beq     toggle_arr
        cmp.w   #1,view
        beq     inst_keys
        blo.s   .rows
        bsr     arr_key                         ; (back if it is not one of its own)
.rows:  cmp.w   #KEY_UP,d0
        bne.s   .down
        moveq   #-1,d1
        bra     move_rows
.down:  cmp.w   #KEY_DOWN,d0
        bne.s   .pgup
        moveq   #1,d1
        bra     move_rows
.pgup:  cmp.w   #KEY_PAGEUP,d0
        bne.s   .pgdn
        moveq   #-16,d1
        bra     move_rows
.pgdn:  cmp.w   #KEY_PAGEDOWN,d0
        bne.s   .home
        moveq   #16,d1
        bra     move_rows
.home:  cmp.w   #KEY_HOME,d0
        bne.s   .endk
        move.w  #-256,d1
        bra     move_rows
.endk:  cmp.w   #KEY_END,d0
        bne.s   .left
        move.w  #256,d1
        bra     move_rows
.left:  cmp.w   #KEY_LEFT,d0
        bne.s   .right
        btst    #0,d4
        bne     chan_left
        tst.w   col
        beq.s   .prevch
        subq.w  #1,col
        clr.w   sel_on
        bra     redraw
.prevch:
        move.w  #7,col
        bra     chan_left
.right: cmp.w   #KEY_RIGHT,d0
        bne.s   .tab
        btst    #0,d4
        bne     chan_right
        cmp.w   #7,col
        beq.s   .nextch
        addq.w  #1,col
        clr.w   sel_on
        bra     redraw
.nextch:
        clr.w   col
        bra     chan_right
.tab:   cmp.w   #KEY_TAB,d0
        bne.s   .f1
        clr.w   col
        btst    #0,d4
        bne     chan_left
        bra     chan_right
.f1:    cmp.w   #KEY_F1,d0
        bne.s   .f2
        lea     octave,a1
        moveq   #-1,d0
        bra.s   .octave
.f2:    cmp.w   #KEY_F2,d0
        bne.s   .f6
        lea     octave,a1
        moveq   #1,d0
.octave:
        moveq   #0,d1
        moveq   #8,d2
        bsr     step_word
        bra     redraw
.f6:    cmp.w   #KEY_F6,d0
        beq     play_pattern
        cmp.w   #KEY_F7,d0
        beq     play_cursor
        cmp.w   #KEY_F8,d0
        beq     play_song
        cmp.w   #KEY_F4,d0
        beq     toggle_follow
        cmp.w   #KEY_RETURN,d0
        bne.s   .esc
        btst    #0,d4
        bne     play_pattern
        bra     play_song
.esc:   cmp.w   #KEY_ESC,d0
        beq     stop_now
        cmp.w   #KEY_SPACE,d0
        beq     toggle_edit
        cmp.w   #KEY_DELETE,d0
        beq.s   .clear
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .ins
.clear: tst.w   sel_on
        bne     clear_block
        tst.w   edit
        beq     none
        bsr     clear_field
        bra     advance
.ins:   cmp.w   #KEY_INSERT,d0
        bne.s   .typed
        tst.w   edit
        beq     none
        bra     ins_row
.typed: cmp.w   #128,d0                         ; the rest: notes, digits, effects
        bhs     none
        tst.w   col
        bne     digit_key
        cmp.w   #KEY_1,d0                       ; 1 or =: the note let go
        beq.s   .off
        cmp.w   #KEY_EQUALS,d0
        bne.s   .piano
.off:   tst.w   edit
        beq     none
        moveq   #-1,d0
        bra     put_note
.piano: lea     piano,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        beq     none
        subq.w  #1,d1                           ; its semitone in the octaves from the one chosen
        move.w  octave,d0
        addq.w  #1,d0
        mulu.w  #12,d0
        add.w   d1,d0
        cmp.w   #NOTE_TOP,d0
        bhi     none
        bsr     hear_note
        tst.w   edit
        beq     none
        bra     put_note

; Key D0 in the instrument, volume or effect columns: a hex digit, or the effect's letter
digit_key:
        tst.w   edit
        beq     none
        cmp.w   #5,col
        bne.s   .hex
        lea     fx_keys,a0                      ; the effect: a digit or a letter
        move.b  (a0,d0.w),d1
        beq     none
        moveq   #0,d0
        move.w  row,d0
        move.l  d1,-(sp)
        move.w  chan,d1
        bsr     cell_at
        move.l  (sp)+,d1
        bsr     edit_cell
        move.b  d1,3(a1)
        bra     advance
.hex:   lea     hex_keys,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        beq     none
        subq.w  #1,d1                           ; the digit
        moveq   #0,d0
        move.w  row,d0
        move.l  d1,-(sp)
        move.w  chan,d1
        bsr     cell_at
        move.l  (sp)+,d1
        bsr     edit_cell
        move.w  col,d0
        cmp.w   #1,d0
        bne.s   .ilo
        move.b  1(a1),d2                        ; the instrument's high digit
        and.b   #$0F,d2
        lsl.b   #4,d1
        or.b    d1,d2
        move.b  d2,1(a1)
        bra     advance
.ilo:   cmp.w   #2,d0
        bne.s   .vhi
        move.b  1(a1),d2
        and.b   #$F0,d2
        or.b    d1,d2
        move.b  d2,1(a1)
        bra     advance
.vhi:   cmp.w   #3,d0                           ; the volume: up to 40 (hex), a high digit above 4
        bne.s   .vlo                            ; taken as 4
        moveq   #0,d2
        cmp.w   #4,d1
        blo.s   .v4
        moveq   #4,d1
        bra.s   .vput
.v4:    move.b  2(a1),d2
        cmp.b   #$FF,d2
        bne.s   .vkeep
        moveq   #0,d2
.vkeep: and.b   #$0F,d2
.vput:  lsl.b   #4,d1
        or.b    d1,d2
        bra.s   .vmax
.vlo:   cmp.w   #4,d0
        bne.s   .phi
        move.b  2(a1),d2
        cmp.b   #$FF,d2
        bne.s   .vlkeep
        moveq   #0,d2
.vlkeep:
        and.b   #$F0,d2
        or.b    d1,d2
.vmax:  cmp.b   #64,d2
        bls.s   .vok
        moveq   #64,d2
.vok:   move.b  d2,2(a1)
        bra     advance
.phi:   tst.b   3(a1)                           ; the effect's value: the effect 0 if it had none
        bne.s   .hasfx
        move.b  #'0',3(a1)
.hasfx: cmp.w   #6,d0
        bne.s   .plo
        move.b  4(a1),d2
        and.b   #$0F,d2
        lsl.b   #4,d1
        or.b    d1,d2
        move.b  d2,4(a1)
        bra     advance
.plo:   move.b  4(a1),d2
        and.b   #$F0,d2
        or.b    d1,d2
        move.b  d2,4(a1)
        bra     advance

; Note D0 (−1: let go) in the cursor's cell, with the instrument chosen
put_note:
        move.l  d0,d2
        moveq   #0,d0
        move.w  row,d0
        moveq   #0,d1
        move.w  chan,d1
        bsr     cell_at
        bsr     edit_cell
        tst.l   d2
        bpl.s   .note
        move.b  #$FF,(a1)
        bra     advance
.note:  move.b  d2,(a1)
        move.b  inst+1,1(a1)
        bra     advance

; The cursor down by the step
advance:
        bsr     changed
        move.w  row,d0
        add.w   step,d0
        move.w  d0,row
        bsr     clamp_row
        bra     redraw

; The field at the cursor cleared
clear_field:
        moveq   #0,d0
        move.w  row,d0
        moveq   #0,d1
        move.w  chan,d1
        bsr     cell_at
        bsr     edit_cell
        move.w  col,d0
        bne.s   .inst
        clr.w   (a1)                            ; the note, and its instrument
        rts
.inst:  cmp.w   #2,d0
        bhi.s   .vol
        clr.b   1(a1)
        rts
.vol:   cmp.w   #4,d0
        bhi.s   .fx
        move.b  #$FF,2(a1)
        rts
.fx:    clr.w   3(a1)
        rts

; Before the cell A1 (of the pattern at the position) is changed: the pattern kept to be undone,
; unless the last edit was of this cell too (typing in it is undone at once)
edit_cell:
        movem.l d0,-(sp)
        cmp.l   last_cell,a1
        bne.s   .keep
        tst.w   rcount
        bne.s   .keep
        tst.w   ucount
        bne.s   .done
.keep:  bsr     cur_pat
        bsr     keep_undo
        move.l  a1,last_cell
.done:  movem.l (sp)+,d0
        rts

; Rows moved by D1 (with Shift: the block to there)
move_rows:
        btst    #0,d4
        beq.s   .plain
        bsr     sel_start
        bra.s   .move
.plain: clr.w   sel_on
.move:  move.w  row,d0
        add.w   d1,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,row
        bsr     clamp_row
        bra     redraw

; A block starts at the cursor, unless one is chosen
sel_start:
        tst.w   sel_on
        bne.s   .done
        move.w  row,sel_row
        move.w  chan,sel_chan
        move.w  #1,sel_on
.done:  rts

; The channel to the left (Shift: the block to there) or the right
chan_left:
        btst    #0,d4
        beq.s   .plain
        bsr     sel_start
        bra.s   .move
.plain: clr.w   sel_on
.move:  move.w  chan,d0
        bne.s   .one
        bsr     channels
.one:   subq.w  #1,d0
        move.w  d0,chan
        bra     redraw
chan_right:
        btst    #0,d4
        beq.s   .plain
        bsr     sel_start
        bra.s   .move
.plain: clr.w   sel_on
.move:  move.w  chan,d1
        addq.w  #1,d1
        bsr     channels
        cmp.w   d0,d1
        blo.s   .in
        moveq   #0,d1
.in:    move.w  d1,chan
        bra     redraw

toggle_edit:
        eor.w   #1,edit
        bra     redraw

; Its menu's ticks as things are: Edit and Follow the Song ticked while they are on
ticks:  and.w   #$FFFF-MENU_CHECKED,mi_edit
        and.w   #$FFFF-MENU_CHECKED,mi_arr
        cmp.w   #VIEW_ARR,view
        bne.s   .noarr
        or.w    #MENU_CHECKED,mi_arr
.noarr: and.w   #$FFFF-MENU_CHECKED,mi_loop
        bsr     loop_now
        beq.s   .noloop
        or.w    #MENU_CHECKED,mi_loop
.noloop:
        movem.l d0-d1/a0,-(sp)                  ; the grid the notes are put on
        bsr     grid_now
        add.w   #M_GRID,d1
        lea     mi_grids,a0
        moveq   #5-1,d0
.grid:  and.w   #$FFFF-MENU_CHECKED,(a0)
        cmp.w   (a0),d1
        bne.s   .nogrid
        or.w    #MENU_CHECKED,(a0)
.nogrid:
        addq.l  #6,a0
        dbf     d0,.grid
        and.w   #$FFFF-MENU_CHECKED,mi_curves
        cmp.w   #VIEW_ARR,view
        bne.s   .nocurves
        tst.w   cu_y
        beq.s   .nocurves
        or.w    #MENU_CHECKED,mi_curves
.nocurves:
        movem.l (sp)+,d0-d1/a0
        and.w   #$FFFF-MENU_CHECKED,mi_follow
        tst.w   edit
        beq.s   .follow
        or.w    #MENU_CHECKED,mi_edit
.follow:
        tst.w   follow
        beq.s   .done
        or.w    #MENU_CHECKED,mi_follow
.done:  rts

; The cursor's row in the middle of the rows shown, as the song goes (the layout keeps none hidden
; below the last)
center_row:
        movem.l d0-d1,-(sp)
        move.w  row,d0
        move.w  shown_rows,d1
        lsr.w   #1,d1
        sub.w   d1,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,top_row
        movem.l (sp)+,d0-d1
        rts

; Following the song as it plays, or not: the cursor goes with it (to its row, its position)
toggle_follow:
        eor.w   #1,follow
        move.w  #-1,playrow                     ; (on: there at once, the next frame)
        bra     redraw

; With Cmd or Ctrl: undo, the block, transposing, rows in and out, opening
cmd_keys:
        cmp.w   #KEY_Z,d0
        bne.s   .redo
        btst    #0,d4
        bne     redo
        bra     undo_edit
.redo:  cmp.w   #KEY_Y,d0
        beq     redo
        cmp.w   #KEY_L,d0
        beq     loop_toggle
        cmp.w   #KEY_U,d0
        beq     quantise
        cmp.w   #KEY_K,d0
        beq     curves_toggle
        cmp.w   #VIEW_ARR,view                  ; (there it is the notes chosen)
        bne.s   .copy
        bsr     arr_cmd
.copy:
        cmp.w   #KEY_C,d0
        beq     copy_block
        cmp.w   #KEY_X,d0
        bne.s   .paste
        bsr     copy_clip
        bra     clear_block
.paste: cmp.w   #KEY_V,d0
        beq     paste
        cmp.w   #KEY_A,d0
        beq     select_all
        cmp.w   #KEY_O,d0
        beq     open_sheet
        cmp.w   #KEY_UP,d0
        bne.s   .dn
        moveq   #1,d5
        bra.s   .tr
.dn:    cmp.w   #KEY_DOWN,d0
        bne.s   .insrow
        moveq   #-1,d5
.tr:    btst    #0,d4
        beq     transpose
        muls.w  #12,d5
        bra     transpose
.insrow:
        cmp.w   #KEY_I,d0
        beq     ins_row
        cmp.w   #KEY_BACKSPACE,d0
        beq     del_row
        cmp.w   #KEY_LEFT,d0                    ; the position before or after
        bne.s   .after
        tst.w   pos
        beq     none
        subq.w  #1,pos
        bra.s   .moved
.after: cmp.w   #KEY_RIGHT,d0
        bne     none
        move.w  pos,d0
        addq.w  #1,d0
        move.l  image,a0
        cmp.w   TRK_NPOS(a0),d0
        bhs     none
        move.w  d0,pos
.moved: clr.w   sel_on
        bsr     tidy
        bra     redraw

; With Alt: Alt+S saves, Shift+Alt+S as
alt_keys:
        cmp.w   #1,view
        beq.s   .save
        moveq   #1,d5                           ; the channel's own pattern at the position
        cmp.w   #KEY_UP,d0
        beq     own_step
        moveq   #-1,d5
        cmp.w   #KEY_DOWN,d0
        beq     own_step
        cmp.w   #KEY_N,d0
        beq     own_new
.save:  cmp.w   #KEY_S,d0
        bne     none
        btst    #0,d4
        bne     save_as
        bra     save

; ── The block ───────────────────────────────────────────────────────────────

; The block (or the cursor's cell) → D0, D1 its first and last rows, D2, D3 its channels
block:  move.w  row,d0
        move.w  d0,d1
        move.w  chan,d2
        move.w  d2,d3
        tst.w   sel_on
        beq.s   .done
        cmp.w   sel_row,d0
        bls.s   .rlo
        move.w  sel_row,d0
.rlo:   cmp.w   sel_row,d1
        bhs.s   .rhi
        move.w  sel_row,d1
.rhi:   cmp.w   sel_chan,d2
        bls.s   .clo
        move.w  sel_chan,d2
.clo:   cmp.w   sel_chan,d3
        bhs.s   .done
        move.w  sel_chan,d3
.done:  and.l   #$FFFF,d0
        and.l   #$FFFF,d1
        and.l   #$FFFF,d2
        and.l   #$FFFF,d3
        rts

select_all:
        clr.w   sel_row
        clr.w   sel_chan
        bsr     cur_rows
        subq.w  #1,d0
        move.w  d0,row
        bsr     channels
        subq.w  #1,d0
        move.w  d0,chan
        move.w  #1,sel_on
        bra     redraw

copy_block:
        bsr     copy_clip
        move.l  #txt_copied,msg
        bra     redraw

; The block into the clipboard
copy_clip:
        clr.w   rl_nclip                        ; (what Cmd+V puts: what was copied last, a block or notes)
        movem.l d0-d7/a0-a2,-(sp)
        bsr     block
        move.w  d1,d6
        sub.w   d0,d6
        addq.w  #1,d6
        move.w  d6,clip_rows
        move.w  d3,d7
        sub.w   d2,d7
        addq.w  #1,d7
        move.w  d7,clip_chans
        move.l  clip,a2
        move.w  d0,d4                           ; each row of it
.row:   move.w  d2,d5
.cell:  move.l  d4,d0
        move.l  d5,d1
        bsr     cell_at
        move.l  (a1)+,(a2)+
        move.l  (a1)+,(a2)+
        addq.w  #1,d5
        cmp.w   d3,d5
        bls.s   .cell
        addq.w  #1,d4
        cmp.w   d1,d4
        bls.s   .row
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The block's cells emptied
clear_block:
        bsr     cur_pat
        bsr     keep_undo
        bsr     block
        move.w  d0,d4
.row:   move.w  d2,d5
.cell:  move.l  d4,d0
        move.l  d5,d1
        bsr     cell_at
        bsr     empty_cell
        addq.w  #1,d5
        cmp.w   d3,d5
        bls.s   .cell
        addq.w  #1,d4
        bsr     block
        cmp.w   d1,d4
        bls.s   .row
        bsr     changed
        bra     redraw

; The cell A1 emptied
empty_cell:
        move.l  #$0000FF00,(a1)
        clr.l   4(a1)
        rts

; The clipboard at the cursor (as much as fits)
paste:  tst.w   rl_nclip
        bne     paste_notes
        tst.w   clip_rows
        beq     none
        bsr     cur_pat
        bsr     keep_undo
        bsr     cur_rows
        move.w  d0,d6                           ; the pattern's rows
        bsr     channels
        move.w  d0,d7                           ; its channels
        move.l  clip,a2
        moveq   #0,d4
.row:   moveq   #0,d5
.cell:  move.w  row,d0
        add.w   d4,d0
        move.w  chan,d1
        add.w   d5,d1
        cmp.w   d6,d0
        bhs.s   .skip
        cmp.w   d7,d1
        bhs.s   .skip
        bsr     cell_at
        move.l  (a2),(a1)
        move.l  4(a2),4(a1)
.skip:  addq.l  #8,a2
        addq.w  #1,d5
        cmp.w   clip_chans,d5
        blo.s   .cell
        addq.w  #1,d4
        cmp.w   clip_rows,d4
        blo.s   .row
        clr.w   sel_on
        bsr     changed
        bra     redraw

; The block's notes moved by D5 semitones (kept within C-0 – B-9)
transpose:
        bsr     cur_pat
        bsr     keep_undo
        bsr     block
        move.w  d0,d4
        move.w  d1,d7
.row:   move.w  d2,d6
.cell:  move.l  d4,d0
        move.l  d6,d1
        bsr     cell_at
        moveq   #0,d0
        move.b  (a1),d0
        beq.s   .next
        cmp.b   #$FF,d0
        beq.s   .next
        add.w   d5,d0
        cmp.w   #12,d0
        bge.s   .low
        moveq   #12,d0
.low:   cmp.w   #131,d0
        ble.s   .high
        move.w  #131,d0
.high:  move.b  d0,(a1)
.next:  addq.w  #1,d6
        cmp.w   d3,d6
        bls.s   .cell
        addq.w  #1,d4
        cmp.w   d7,d4
        bls.s   .row
        bsr     changed
        bra     redraw

; A row put in at the cursor, the rest down a row (with Shift in every channel), or taken out
ins_row:
        moveq   #0,d7
        bra.s   rows_shift
del_row:
        moveq   #1,d7
rows_shift:
        bsr     cur_pat
        bsr     keep_undo
        move.w  chan,d2                         ; its channels
        move.w  d2,d3
        btst    #0,d4
        beq.s   .chans
        moveq   #0,d2
        bsr     channels
        move.w  d0,d3
        subq.w  #1,d3
.chans: bsr     cur_rows
        move.w  d0,d6                           ; the rows
        move.w  d2,d5
.chan:  tst.w   d7
        bne.s   .out
        move.w  d6,d4                           ; in: from the last down to the cursor's
        subq.w  #1,d4
.down:  cmp.w   row,d4
        bls.s   .clear
        move.l  d4,d0
        subq.w  #1,d0
        move.l  d5,d1
        bsr     cell_at
        move.l  a1,a2
        move.l  d4,d0
        bsr     cell_at
        move.l  (a2),(a1)
        move.l  4(a2),4(a1)
        subq.w  #1,d4
        bra.s   .down
.clear: move.w  row,d0
        move.l  d5,d1
        bsr     cell_at
        bsr     empty_cell
        bra.s   .nextch
.out:   move.w  row,d4                          ; out: from the cursor's up
.up:    move.l  d4,d0
        addq.w  #1,d0
        cmp.w   d6,d0
        bhs.s   .last
        move.l  d5,d1
        bsr     cell_at
        move.l  a1,a2
        move.l  d4,d0
        bsr     cell_at
        move.l  (a2),(a1)
        move.l  4(a2),4(a1)
        addq.w  #1,d4
        bra.s   .up
.last:  move.l  d4,d0
        move.l  d5,d1
        bsr     cell_at
        bsr     empty_cell
.nextch:
        addq.w  #1,d5
        cmp.w   d3,d5
        bls.s   .chan
        bsr     changed
        bra     redraw

; ── The order list and the patterns ────────────────────────────────────────

; A position put in after the cursor's, playing the same pattern
ins_pos:
        move.l  image,a0
        move.w  TRK_NPOS(a0),d1
        cmp.w   #256,d1
        bhs     none
        moveq   #0,d0
        bsr     keep_order
        lea     TRK_ORDER(a0),a1
        move.w  d1,d0                           ; from the last down
.move:  cmp.w   pos,d0
        bls.s   .put
        move.w  d0,d2
        add.w   d2,d2
        move.w  -2(a1,d2.w),(a1,d2.w)
        subq.w  #1,d0
        bra.s   .move
.put:   add.l   #TRK_OWN,a0                     ; the channels' own patterns go with them, and it has the same
        move.l  d1,d0
        sub.w   pos,d0
        lsl.w   #4,d0                           ; (a position's: 16 longs)
        and.l   #$FFFF,d1
        lsl.l   #6,d1
        add.l   d1,a0
        lea     64(a0),a1
        subq.w  #1,d0
.own:   move.l  -(a0),-(a1)
        dbf     d0,.own
        move.l  image,a0
        addq.w  #1,TRK_NPOS(a0)
        move.w  pos,d0
        cmp.w   playpos,d0                      ; (what plays after it is a position on)
        bhs.s   .playing
        addq.w  #1,playpos
        addq.w  #1,playpat
.playing:
        addq.w  #1,pos
        bsr     changed
        bsr     restructured
        bsr     tidy
        bra     redraw

; The cursor's position taken out
del_pos:
        move.l  image,a0
        move.w  TRK_NPOS(a0),d1
        cmp.w   #1,d1
        bls     none
        moveq   #0,d0
        bsr     keep_order
        lea     TRK_ORDER(a0),a1
        move.w  pos,d0
.move:  addq.w  #1,d0
        cmp.w   d1,d0
        bhs.s   .done
        move.w  d0,d2
        add.w   d2,d2
        move.w  (a1,d2.w),-2(a1,d2.w)
        bra.s   .move
.done:  add.l   #TRK_OWN,a0                     ; the channels' own patterns with them, the last's none
        moveq   #0,d0
        move.w  pos,d0
        sub.w   d0,d1
        lsl.l   #6,d0
        add.l   d0,a0
        lea     64(a0),a1
        lsl.w   #4,d1
        sub.w   #17,d1
        bmi.s   .last
.own:   move.l  (a1)+,(a0)+
        dbf     d1,.own
.last:  moveq   #15,d1
.none:  clr.l   (a0)+
        dbf     d1,.none
        move.l  image,a0
        subq.w  #1,TRK_NPOS(a0)
        bsr     own_flag
        move.w  pos,d0
        cmp.w   playpos,d0                      ; (what plays after it is a position back)
        bhs.s   .playing
        subq.w  #1,playpos
        subq.w  #1,playpat
.playing:
        bsr     changed
        bsr     restructured
        bsr     tidy
        bra     redraw

; A new pattern, empty, of 64 rows (D7 = 1: a copy of the one at the position), played there
new_pat:
        moveq   #0,d7
        bra.s   make_pat
clone_pat:
        moveq   #1,d7
make_pat:
        move.l  image,a0
        moveq   #0,d6
        move.w  TRK_NPAT(a0),d6
        cmp.w   #256,d6
        bhs     none
        moveq   #0,d0
        bsr     keep_order
        bsr     cur_pat
        move.l  d0,d5                           ; the one there
        move.l  d6,d0
        bsr     pat_addr
        move.l  a1,a2                           ; the new one's cells
        lea     TRK_ROWS(a0),a3
        add.l   d6,a3
        add.l   d6,a3
        tst.w   d7
        bne.s   .copy
        move.w  #64,(a3)
        move.w  #(TRK_PATSIZE/8)-1,d1
.empty: move.l  a2,a1
        bsr     empty_cell
        addq.l  #8,a2
        dbf     d1,.empty
        bra.s   .made
.copy:  move.l  d5,d0
        bsr     rows_of
        move.w  d0,(a3)
        move.l  d5,d0
        bsr     pat_addr
        move.w  #(TRK_PATSIZE/4)-1,d1
.cp:    move.l  (a1)+,(a2)+
        dbf     d1,.cp
.made:  addq.w  #1,TRK_NPAT(a0)
        lea     TRK_ORDER(a0),a1
        moveq   #0,d0
        move.w  pos,d0
        add.w   d0,d0
        move.w  d6,(a1,d0.w)
        bsr     changed
        bsr     restructured
        bsr     tidy
        bra     redraw

; The cursor's channel alone plays another pattern at the position: the next (D5 = 1), the one before (−1)
own_step:
        bsr     chan_pat
        add.w   d5,d0
        bmi     none
        move.l  image,a0
        cmp.w   TRK_NPAT(a0),d0
        bhs     none
        move.l  d0,-(sp)
        move.w  pos,d0                          ; (stepped on there: one step to undo)
        lsl.w   #5,d0
        or.w    chan,d0
        add.w   #$2000,d0
        bsr     keep_order
        move.l  (sp)+,d0
own_chosen:
        bsr     own_put
        clr.w   sel_on
        bsr     changed
        bsr     restructured
        bra     redraw

; It gets a new pattern, a copy of what it plays there (as many rows as the position has)
own_new:
        move.l  image,a0
        cmp.w   #256,TRK_NPAT(a0)
        bhs     none
        moveq   #0,d0
        bsr     keep_order
        bsr     cur_rows
        moveq   #0,d1
        move.w  chan,d1
        bsr.s   copy_column
        bra.s   own_chosen

; A new pattern of D0 rows with what the cursor's channel plays at the position in its channel D1 → D0 its number
; (there is room for it)
copy_column:
        movem.l d1-d3/a0-a2,-(sp)
        move.l  d0,d3
        bsr.s   new_empty
        move.l  d0,d2                           ; its number
        bsr     pat_addr
        lea     (a1,d1.w*8),a2
        bsr     cur_rows                        ; (as many of them as the position has)
        cmp.w   d0,d3
        bls.s   .rows
        move.w  d0,d3
.rows:  moveq   #0,d0
        moveq   #0,d1
        move.w  chan,d1
.row:   bsr     cell_at
        move.l  (a1),(a2)
        move.l  4(a1),4(a2)
        lea     TRK_ROWSIZE(a2),a2
        addq.w  #1,d0
        cmp.w   d3,d0
        blo.s   .row
        move.l  d2,d0
        movem.l (sp)+,d1-d3/a0-a2
        rts

; A new pattern of D0 rows, empty, played nowhere yet → D0 its number (there is room for it)
new_empty:
        movem.l d1-d2/a0-a1,-(sp)
        move.l  image,a0
        moveq   #0,d2
        move.w  TRK_NPAT(a0),d2
        addq.w  #1,TRK_NPAT(a0)
        lea     TRK_ROWS(a0),a1
        move.w  d0,(a1,d2.w*2)
        move.l  d2,d0
        bsr     pat_addr
        move.w  #(TRK_PATSIZE/8)-1,d1
.empty: bsr     empty_cell
        addq.l  #8,a1
        dbf     d1,.empty
        movem.l (sp)+,d1-d2/a0-a1
        rts

; The cursor's channel plays pattern D0 at the position (the position's: none of its own)
own_put:
        movem.l d0-d2,-(sp)
        move.l  d0,d2
        move.w  pos,d0
        move.w  chan,d1
        bsr.s   own_set
        movem.l (sp)+,d0-d2
        rts
; Channel D1 plays pattern D2 at position D0
own_set:
        movem.l d0-d3/a0,-(sp)
        move.l  d0,d3
        bsr     main_of
        cmp.w   d0,d2
        bne.s   .own
        moveq   #-1,d2
.own:   addq.w  #1,d2
        move.l  d3,d0
        bsr     own_at
        move.w  d2,(a0)
        bsr.s   own_flag
        movem.l (sp)+,d0-d3/a0
        rts

; Whether any channel has a pattern of its own (TRKF_OWNORDER) seen to
own_flag:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  image,a1
        move.l  a1,a0
        add.l   #TRK_OWN,a0
        bclr    #0,TRK_FLAGS+1(a1)
        move.w  #(TRK_OWNSIZE/4)-1,d0
        moveq   #0,d1
.each:  or.l    (a0)+,d1
        dbf     d0,.each
        tst.l   d1
        beq.s   .done
        bset    #0,TRK_FLAGS+1(a1)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A song read that has none: the table is given only with one that has
own_clear:
        movem.l d0/a0,-(sp)
        move.l  image,a0
        btst    #0,TRK_FLAGS+1(a0)
        bne.s   .done
        add.l   #TRK_OWN,a0
        move.w  #(TRK_OWNSIZE/4)-1,d0
.each:  clr.l   (a0)+
        dbf     d0,.each
.done:  movem.l (sp)+,d0/a0
        rts

; ── Undone ──────────────────────────────────────────────────────────────────

; The place upos of the edits kept → A2
undo_slot:
        move.l  d1,-(sp)
        moveq   #0,d1
        move.w  upos,d1
        mulu.l  #UNDO_SLOT,d1
        move.l  undo,a2
        add.l   d1,a2
        move.l  (sp)+,d1
        rts

; Channel D1's column of the slot A2: in the song → A0, in the slot → A1
undo_column:
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.w  4(a2,d1.w*2),d0
        bsr     pat_addr
        lsl.l   #3,d1
        lea     (a1,d1.l),a0
        lea     UNDO_HEAD(a2,d1.l),a1
        movem.l (sp)+,d0-d1
        rts

; What the position shows kept as it is, to be undone (redone no more): each channel's column of the pattern it plays there
keep_undo:
        movem.l d0-d2/a0-a2,-(sp)
        bsr.s   undo_slot
        bsr     cur_pat
        move.w  d0,(a2)
        bsr     rows_of
        move.w  d0,2(a2)
        moveq   #0,d1
.chan:  move.w  pos,d0
        bsr     pat_of
        move.w  d0,4(a2,d1.w*2)
        bsr.s   undo_column
        move.w  #255,d2
.cp:    move.l  (a0),(a1)
        move.l  4(a0),4(a1)
        lea     TRK_ROWSIZE(a0),a0
        lea     TRK_ROWSIZE(a1),a1
        dbf     d2,.cp
        addq.w  #1,d1
        cmp.w   #TRK_ROWSIZE/8,d1
        blo.s   .chan
        bsr.s   undo_kept
        movem.l (sp)+,d0-d2/a0-a2
        rts

; The order list, the channels' own patterns and how many patterns there are kept as they are, to be undone. D0: what is
; stepped (once more, and it is the same step to undo), or 0
keep_order:
        movem.l d0-d1/a0-a2,-(sp)
        tst.w   d0
        beq.s   .keep
        cmp.w   last_order,d0
        bne.s   .keep
        tst.w   rcount
        bne.s   .keep
        tst.w   ucount
        bne.s   .done
.keep:  bsr     undo_slot
        move.l  image,a0
        move.w  #-1,(a2)
        move.w  TRK_NPOS(a0),2(a2)
        move.w  TRK_NPAT(a0),4(a2)
        move.w  pos,6(a2)
        lea     UNDO_HEAD(a2),a1
        lea     TRK_ORDER(a0),a2
        moveq   #(512/4)-1,d1
.order: move.l  (a2)+,(a1)+
        dbf     d1,.order
        add.l   #TRK_OWN,a0
        move.w  #(TRK_OWNSIZE/4)-1,d1
.own:   move.l  (a0)+,(a1)+
        dbf     d1,.own
        move.w  d0,d1
        bsr.s   undo_kept
        move.w  d1,last_order
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; The slot at upos is kept: the next one's place
undo_kept:
        move.w  upos,d0
        addq.w  #1,d0
        cmp.w   #UNDO_N,d0
        blo.s   .wrap
        moveq   #0,d0
.wrap:  move.w  d0,upos
        cmp.w   #UNDO_N,ucount
        bhs.s   .full
        addq.w  #1,ucount
.full:  clr.w   rcount
        clr.l   last_cell
        clr.w   last_order
        clr.w   rl_nudge
        tst.w   relive                          ; (heard while it plays)
        bne.s   .heard
        move.w  #1,relive
.heard: rts

undo_edit:
        tst.w   ucount
        beq     none
        move.w  upos,d0
        bne.s   .back
        moveq   #UNDO_N,d0
.back:  subq.w  #1,d0
        move.w  d0,upos
        bsr     swap_undo
        subq.w  #1,ucount
        addq.w  #1,rcount
        bra.s   undone

redo:   tst.w   rcount
        beq     none
        bsr     swap_undo
        move.w  upos,d0
        addq.w  #1,d0
        cmp.w   #UNDO_N,d0
        blo.s   .wrap
        moveq   #0,d0
.wrap:  move.w  d0,upos
        subq.w  #1,rcount
        addq.w  #1,ucount
undone: clr.l   last_cell
        clr.w   last_order
        clr.w   rl_nudge
        clr.w   sel_on
        bsr     changed
        tst.w   relive
        bne.s   .heard
        move.w  #1,relive                       ; (its rows the same: its cells heard)
.heard: bsr     tidy
        bra     redraw

; What is kept at upos and the song's swapped (what it was ↔ what it is); shown
swap_undo:
        bsr     undo_slot
        cmp.w   #-1,(a2)
        beq     swap_order
        moveq   #0,d0
        move.w  (a2),d0                         ; the position's pattern: its rows
        move.l  image,a0
        lea     TRK_ROWS(a0),a1
        add.l   d0,a1
        add.l   d0,a1
        move.w  (a1),d1
        move.w  2(a2),(a1)
        move.w  d1,2(a2)
        moveq   #0,d1                           ; each channel's column
.chan:  bsr     undo_column
        move.w  #255,d0
.sw:    move.l  (a1),d2
        move.l  (a0),(a1)
        move.l  d2,(a0)
        move.l  4(a1),d2
        move.l  4(a0),4(a1)
        move.l  d2,4(a0)
        lea     TRK_ROWSIZE(a0),a0
        lea     TRK_ROWSIZE(a1),a1
        dbf     d0,.sw
        addq.w  #1,d1
        cmp.w   #TRK_ROWSIZE/8,d1
        blo.s   .chan
        move.l  image,a0                        ; shown: at a position where the channels play these …
        move.w  pos,d2
        bsr.s   .plays
        beq.s   .done
        moveq   #0,d2
.find:  bsr.s   .plays
        beq.s   .there
        addq.w  #1,d2
        cmp.w   TRK_NPOS(a0),d2
        blo.s   .find
        bsr     cur_pat                         ; … or (their own are others now) at one of the pattern's
        cmp.w   (a2),d0
        beq.s   .done
        moveq   #0,d2
.main:  move.l  d2,d0
        bsr     main_of
        cmp.w   (a2),d0
        beq.s   .there
        addq.w  #1,d2
        cmp.w   TRK_NPOS(a0),d2
        blo.s   .main
        rts
.there: move.w  d2,pos
.done:  rts
; Whether position D2 has the patterns of the slot A2 → Z set
.plays: move.l  d2,d0
        bsr     main_of
        cmp.w   (a2),d0
        bne.s   .not
        moveq   #0,d1
.each:  move.l  d2,d0
        bsr     pat_of
        cmp.w   4(a2,d1.w*2),d0
        bne.s   .not
        addq.w  #1,d1
        cmp.w   #TRK_ROWSIZE/8,d1
        blo.s   .each
        moveq   #0,d0
.not:   rts
; The slot A2 is an order list's
swap_order:
        move.l  image,a0
        move.w  TRK_NPOS(a0),d0
        move.w  2(a2),TRK_NPOS(a0)
        move.w  d0,2(a2)
        move.w  TRK_NPAT(a0),d0
        move.w  4(a2),TRK_NPAT(a0)
        move.w  d0,4(a2)
        move.w  pos,d0
        move.w  6(a2),pos
        move.w  d0,6(a2)
        lea     UNDO_HEAD(a2),a1
        lea     TRK_ORDER(a0),a2
        moveq   #(512/4)-1,d1
        bsr.s   .swap
        move.l  a0,a2
        add.l   #TRK_OWN,a2
        move.w  #(TRK_OWNSIZE/4)-1,d1
        bsr.s   .swap
        bsr     own_flag
        bra     restructured
.swap:  move.l  (a2),d0
        move.l  (a1),(a2)+
        move.l  d0,(a1)+
        dbf     d1,.swap
        rts

; ── Heard ───────────────────────────────────────────────────────────────────

play_song:
        moveq   #TRK_PLAYSONG,d0
        moveq   #0,d1
        move.w  pos,d1
        moveq   #0,d2
        moveq   #PL_SONG,d3
        bra.s   play
play_cursor:
        moveq   #TRK_PLAYSONG,d0
        moveq   #0,d1
        move.w  pos,d1
        moveq   #0,d2
        move.w  row,d2
        moveq   #PL_SONG,d3
        bra.s   play
play_pattern:                                   ; (the position's alone, the channels' own there with it)
        moveq   #0,d1
        move.w  pos,d1
        moveq   #TRK_PLAYPLACE,d0
        moveq   #0,d2
        moveq   #PL_PATTERN,d3

; What the host makes of the image (TRK_PLAY D0, D1, D2) played (D3 what: PL_…)
play:   bsr     start
        bra     redraw

; The same, as a routine → Z set if it plays
start:  movem.l d0-d3/a0,-(sp)
        move.l  image,a0
        move.w  d0,TRK_PLAY(a0)
        move.w  d1,TRK_PLAYA(a0)
        move.w  d2,TRK_PLAYB(a0)
        move.l  a0,HOST+HOST_ARG0
        move.l  song,HOST+HOST_ARG1
        move.l  #SONG_MAX,HOST+HOST_ARG2
        move.l  #HOST_TRACKSONG,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .cannot
        cmp.l   #SONG_MAX,d0
        bhi.s   .cannot
        move.l  mute,d1                         ; the channels muted, but for a note
        cmp.w   #PL_NOTE,d3
        bne.s   .muted
        moveq   #0,d1
.muted: rom     ROM_MUSICMUTE
        move.l  song,a0
        moveq   #1,d1                           ; (again at the end, but a note)
        cmp.w   #PL_NOTE,d3
        bne.s   .loop
        moveq   #0,d1
.loop:  rom     ROM_MUSICPLAY
        tst.l   d0
        bne.s   .cannot
        movem.l (sp),d0-d3
        move.w  d3,playing
        move.w  d1,playpos
        move.w  d1,playpat
        move.w  #-1,playrow
        clr.w   relive
        bsr     loop_played
        moveq   #0,d0
        bra.s   .done
.cannot:
        move.l  #txt_cantplay,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d0-d3/a0
        tst.l   d0
        rts

; What plays now (D3) is counted from: the loop's first position and row, if it is the song and there is one
loop_played:
        movem.l d0-d1/a0,-(sp)
        clr.w   lp_first
        clr.w   lp_row
        cmp.w   #PL_SONG,d3
        bne.s   .done
        bsr     loop_now
        beq.s   .done
        move.l  image,a0
        move.w  TRK_LOOPFROM(a0),d0
        subq.w  #1,d0
        move.w  d0,lp_first
        bsr     loop_rows
        beq.s   .done
        move.w  d0,lp_row
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Note D0 heard with the instrument chosen, unless a song or a pattern plays
hear_note:
        movem.l d0-d3,-(sp)
        cmp.w   #PL_SONG,playing
        beq.s   .done
        cmp.w   #PL_PATTERN,playing
        beq.s   .done
        move.l  d0,d1
        moveq   #0,d2
        move.w  inst,d2
        moveq   #TRK_PLAYNOTE,d0
        moveq   #PL_NOTE,d3
        bsr     start
.done:  movem.l (sp)+,d0-d3
        rts

stop_now:
        bsr     stop
        bra     redraw

; What plays stopped
stop:   tst.w   playing
        beq.s   .done
        rom     ROM_MUSICSTOP
        clr.w   playing
        bsr     unmute                          ; (another's song all heard)
.done:  rts

; Each frame: what was changed heard, where the song is; the cursor follows it while following
tick:   cmp.w   #DR_CLIP,dragging               ; a clip, the loop, a band dragged: let go when it is dragged no more
        blo.s   .live
        subq.w  #1,dc_held
        beq     drag_drop
.live:  tst.w   relive
        beq.s   .where
        bsr     live
.where: tst.w   playing
        beq     none
        rom     ROM_MUSICPOS
        tst.l   d0
        bmi     .ended
        cmp.w   #PL_NOTE,playing
        beq     none
        move.l  d0,d1
        swap    d1                              ; the position heard (one alone: which it is)
        add.w   lp_first,d1                     ; (in a loop: counted from its first position and row)
        add.w   lp_row,d0
        cmp.w   #PL_PATTERN,playing
        bne.s   .row
        move.w  playpat,d1
.row:   cmp.w   playpos,d1
        bne.s   .moved
        cmp.w   playrow,d0
        beq     none
.moved: move.w  d1,playpos
        move.w  d0,playrow
        tst.w   follow
        beq     redraw
        cmp.w   #1,view
        beq     redraw
        cmp.w   #PL_PATTERN,playing             ; following: the cursor with it (a pattern's: shown)
        bne.s   .follow
        bsr     same_here
        bne     redraw
        move.w  playrow,row
        bsr     clamp_row
        bsr     center_row
        bra     redraw
.follow:
        move.l  image,a0
        cmp.w   TRK_NPOS(a0),d1
        bhs     redraw
        move.w  d1,pos
        move.w  playrow,row
        clr.w   sel_on
        bsr     tidy
        bsr     center_row
        bra     redraw
.ended: clr.w   playing
        bsr     unmute
        bra     redraw

; What was changed heard while the song or a pattern plays: the pattern's cells put into the song
; playing (relive 1); the song made again over it, as it plays on (3: an instrument changed, heard
; from its next note; 1 too when channels have patterns of their own, which it has put together), or (2: its rows, the order, the speed … changed, or not laid out the same)
; from the row after the one heard
live:   movem.l d0-d3/a0,-(sp)
        move.w  relive,d3
        clr.w   relive
        cmp.w   #PL_SONG,playing
        beq.s   .on
        cmp.w   #PL_PATTERN,playing
        bne     .done
.on:    cmp.w   #3,d3
        bne.s   .cells
.place: move.l  image,a0                        ; made again in place
        moveq   #TRK_PLAYSONG,d0
        move.w  playpos,d1
        cmp.w   #PL_PATTERN,playing
        bne.s   .what
        moveq   #TRK_PLAYPLACE,d0
        move.w  playpat,d1
.what:  move.w  d0,TRK_PLAY(a0)
        move.w  d1,TRK_PLAYA(a0)
        clr.w   TRK_PLAYB(a0)
        move.w  #1,TRK_PLAYFLAGS(a0)
        move.l  a0,HOST+HOST_ARG0
        move.l  song,HOST+HOST_ARG1
        move.l  #SONG_MAX,HOST+HOST_ARG2
        move.l  #HOST_TRACKSONG,HOST+HOST_CMD
        clr.w   TRK_PLAYFLAGS(a0)
        tst.l   HOST+HOST_RESULT
        bpl.s   .done
        bra.s   .again
.cells: cmp.w   #1,d3
        bne.s   .again
        move.l  image,a0
        btst    #0,TRK_FLAGS+1(a0)
        bne.s   .place
        cmp.w   #PL_SONG,playing                ; (a loop of some rows: a pattern made of them plays)
        bne.s   .pat
        bsr     loop_rows
        bne     .place
.pat:   bsr     cur_pat
        bsr     patch_pattern
        beq.s   .done
.again: moveq   #0,d2
        move.w  playrow,d2
        addq.w  #1,d2
        cmp.w   #PL_PATTERN,playing
        beq.s   .pattern
        moveq   #TRK_PLAYSONG,d0
        moveq   #0,d1
        move.w  playpos,d1
        moveq   #PL_SONG,d3
        bra.s   .start
.pattern:
        moveq   #TRK_PLAYPLACE,d0
        moveq   #0,d1
        move.w  playpat,d1
        moveq   #PL_PATTERN,d3
.start: bsr     start
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Pattern D0's cells into the song playing (its .n68s: as many rows, its channels) → Z set if they
; were (not: its rows differ)
patch_pattern:
        movem.l d1-d7/a0-a2,-(sp)
        moveq   #0,d7
        move.b  d0,d7
        move.l  song,a2
        cmp.w   $0E(a2),d7                      ; (a pattern the song has)
        bhs.s   .no
        move.l  $18(a2),d1                      ; its place, by the pattern table
        move.l  d7,d2
        lsl.l   #2,d2
        add.l   d2,d1
        move.l  (a2,d1.l),d1
        lea     (a2,d1.l),a0
        move.l  d7,d0
        bsr     rows_of
        cmp.w   (a0)+,d0
        bne.s   .no
        move.w  d0,d6
        subq.w  #1,d6
        moveq   #0,d5
        move.w  6(a2),d5                        ; its channels
        subq.w  #1,d5
        move.l  d7,d0
        bsr     pat_addr
.row:   move.l  a1,a2
        move.w  d5,d4
.cell:  move.l  (a2)+,(a0)+
        move.l  (a2)+,(a0)+
        dbf     d4,.cell
        lea     TRK_ROWSIZE(a1),a1
        dbf     d6,.row
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a2
        tst.l   d0
        rts

; Changed what the song plays (not only a pattern's cells): heard made again
restructured:
        move.w  #2,relive
        rts

; ── Muted, alone ────────────────────────────────────────────────────────────

; A press on a channel's number (D5; D4 the keys held): muted, or heard again; with Shift it alone
; (all heard again, if it was)
mute_press:
        move.l  d5,d1
        sub.l   #ORD_W+1+NUM_W+4-3,d1
        bmi     none
        divu.w  #CH_W,d1
        and.l   #$FFFF,d1
        cmp.w   shown_chans,d1
        bhs     none
        add.w   left_ch,d1
        bsr     channels
        cmp.w   d0,d1
        bhs     none
; Channel D1 muted or heard again; with Shift (D4) alone
mute_chan:
        moveq   #0,d2
        bset    d1,d2                           ; its bit
        btst    #0,d4
        bne.s   .alone
        move.l  mute,d0
        eor.l   d2,d0
        bra.s   .set
.alone: move.l  d2,d0                           ; all but it muted, or all heard if they were
        not.l   d0
        cmp.l   mute,d0
        bne.s   .set
        moveq   #0,d0
.set:   move.l  d0,mute
        cmp.w   #PL_SONG,playing                ; heard at once while the song or a pattern plays
        beq.s   .now
        cmp.w   #PL_PATTERN,playing
        bne     redraw
.now:   move.l  d0,d1
        rom     ROM_MUSICMUTE
        bra     redraw

; All channels heard (stopped, the window closes, NovaOS makes way): another's song is not muted
unmute: movem.l d0-d1,-(sp)
        moveq   #0,d1
        rom     ROM_MUSICMUTE
        movem.l (sp)+,d0-d1
        rts

; ── The instrument's page ───────────────────────────────────────────────────

; Page D0 of the instrument's shown (0 its sound, 1 LFO 1, 2 LFO 2, 3 its echo)
show_page:
        bsr     name_commit
        move.w  d0,ip_page
        clr.w   ip_sel
        move.w  #-1,env_pt
        bra     redraw

toggle_view:
        bsr     name_commit
        cmp.w   #1,view
        seq     d0
        addq.b  #1,d0                           ; (from it the pattern, else it)
        and.w   #1,d0
        move.w  d0,view
        clr.w   iblock_for
        clr.w   sel_on
        bra     redraw

; The instrument chosen's parameters in iblock (if they are not there yet) → D0 = 0 if it has
; them (Z set), not 0 if the song has no instruments
load_iblock:
        move.l  a0,-(sp)
        move.l  image,a0
        tst.w   TRK_NINST(a0)
        beq.s   .none
        move.w  inst,d0
        cmp.w   iblock_for,d0
        beq.s   .have
        move.l  a0,HOST+HOST_ARG0
        moveq   #0,d0
        move.w  inst,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #iblock,HOST+HOST_ARG2
        move.l  #HOST_TRACKINSTGET,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bne.s   .none
        move.w  inst,iblock_for
.have:  moveq   #0,d0
        bra.s   .done
.none:  moveq   #1,d0
.done:  move.l  (sp)+,a0
        tst.l   d0
        rts

; The page: the instrument's number and name, New Instrument, its parameters in two columns
draw_inst:
        moveq   #ORD_W+1,d1
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   d1,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #TOP_H+STATUS_H,d4
        moveq   #C_PANEL,d5
        rom     ROM_GFXFILL
        bsr     newi_place
        lea     txt_new,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     load_iblock
        bne     .none
        bsr     seg_place                       ; its pages
        lea     txt_pages,a0
        moveq   #0,d5
        move.w  ip_page,d5
        rom     ROM_GUISEGMENTS
        lea     lbl_buf,a1                      ; its number, then its name in a field
        moveq   #0,d0
        move.w  inst,d0
        bsr     hex2
        clr.b   (a1)
        lea     lbl_buf,a0
        moveq   #ORD_W+10,d1
        moveq   #TOP_H+10,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        bsr     name_place
        lea     iblock+IP_NAME,a0
        moveq   #-1,d5
        tst.w   naming
        beq.s   .field
        lea     name_buf,a0                     ; (being typed: its cursor, no further than its end)
        moveq   #0,d5
        move.l  a0,a1
.count: move.b  (a1)+,d0
        beq.s   .counted
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .count
        addq.l  #1,d5
        bra.s   .count
.counted:
        cmp.l   name_cur,d5
        bls.s   .field
        move.l  name_cur,d5
.field: rom     ROM_GUIFIELD
        bsr     tsel_fix
        moveq   #0,d7                           ; each parameter: its label, its value in a stepper
.param: bsr     ip_place                        ; → D1, D2, A2
        move.l  IPT_LABEL(a2),a0
        moveq   #C_TEXT,d3
        moveq   #0,d4
        cmp.w   ip_sel,d7
        bne.s   .plain
        moveq   #C_ACCENT,d3
        moveq   #STYLE_BOLD,d4
.plain: addq.l  #3,d2
        rom     ROM_GFXTEXT
        subq.l  #3,d2
        bsr     ip_value                        ; → A0
        add.l   #IP_LABEL_W,d1
        move.l  #IP_STEP_W,d3
        moveq   #16,d4
        rom     ROM_GUISTEPPER
        addq.w  #1,d7
        bsr     page_table
        cmp.w   d0,d7
        blo.s   .param
        bsr     page_kind                       ; the page's graph, its steps, its sample
        cmp.w   #PG_TABLE,d0
        beq     draw_steps
        cmp.w   #PG_SAMPLE,d0
        beq     draw_sample
        tst.w   d0
        bne     draw_env
        rts
.none:  lea     txt_noinsts,a0
        moveq   #ORD_W+10,d1
        moveq   #TOP_H+40,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_noinsts2,a0
        add.l   #14,d2
        rom     ROM_GFXTEXT
        rts

; Parameter D7's place → D1, D2 its label's top left, A2 its entry in ip_table
ip_place:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  d7,d0
        divu.w  #IP_ROWS,d0                     ; its column, its row in the upper word
        moveq   #0,d1
        move.w  d0,d1
        mulu.w  #IP_COL_W,d1
        add.l   #ORD_W+10,d1
        swap    d0
        moveq   #0,d2
        move.w  d0,d2
        mulu.w  #IP_ROW_H,d2
        add.l   #TOP_H+IP_TOP,d2
        bsr     page_table                      ; → A2, D0 its parameters
        moveq   #0,d0
        move.w  d7,d0
        mulu.w  #IPT_SIZE,d0
        add.l   d0,a2
        move.l  (sp)+,d0
        rts

; The page shown's parameters → A2 their table, D0 how many
page_table:
        move.l  a0,-(sp)
        lea     pages,a0
        moveq   #0,d0
        move.w  ip_page,d0
        lsl.w   #3,d0
        move.l  (a0,d0.w),a2
        move.w  4(a0,d0.w),d0
        move.l  (sp)+,a0
        rts

; The pages' segments' place → D1 – D4 (each D3 wide)
seg_place:
        move.l  #SEG_X,d1
        moveq   #TOP_H+5,d2
        moveq   #SEG_W,d3
        moveq   #20,d4
        rts

; New Instrument's place → D1 – D4
newi_place:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #NEWI_W+10,d1
        moveq   #TOP_H+5,d2
        moveq   #NEWI_W,d3
        moveq   #20,d4
        rts

; Parameter A2's word in iblock → A1 (a step's: in the table's step chosen)
ip_field:
        move.l  d0,-(sp)
        lea     iblock,a1
        add.w   IPT_AT(a2),a1
        btst    #0,IPT_KIND(a2)                 ; (IPK_STEP)
        beq.s   .done
        moveq   #0,d0
        move.w  iblock+TSEL,d0
        lsl.l   #3,d0
        add.l   d0,a1
        add.w   #IP_STEPS,a1
.done:  move.l  (sp)+,d0
        rts

; The value of the parameter A2 (in iblock) as text → A0: its number and unit, or its choice
ip_value:
        movem.l d0-d2/a1,-(sp)
        bsr     ip_field
        move.w  (a1),d0
        lea     lbl_buf,a1
        move.b  IPT_KIND+1(a2),d2               ; its kind
        cmp.b   #2,d2
        bne.s   .number
        move.l  IPT_UNIT(a2),a0                 ; a choice: its name, after those before it
        bra.s   .find
.skip:  tst.b   (a0)+
        bne.s   .skip
.find:  dbf     d0,.skip
.word:  bsr     append
        bra     .made
.number:
        ext.l   d0
        cmp.b   #9,d2                           ; a note: C-4
        bne.s   .once
        divu.w  #12,d0                          ; its octave (+1), its semitone in the upper word
        move.l  d0,d1
        swap    d1
        add.w   d1,d1
        lea     note_names,a0
        move.b  (a0,d1.w),(a1)+
        move.b  1(a0,d1.w),(a1)+
        subq.w  #1,d0
        and.l   #$FFFF,d0
        moveq   #1,d1
        bsr     decimal
        bra     .made
.once:  cmp.b   #10,d2                          ; tenths of a percent, or Once
        bne.s   .point
        lea     txt_once,a0
        tst.l   d0
        beq     .word
        moveq   #1,d2
        bra     .plus
.point: cmp.b   #4,d2                           ; a point (P1 the first), or Off
        bne.s   .step
        lea     txt_off,a0
        tst.l   d0
        bmi     .word
        move.b  #'P',(a1)+
        addq.l  #1,d0
        moveq   #1,d1
        bsr     decimal
        bra     .made
.step:  cmp.b   #5,d2                           ; a step, or Stay
        bne.s   .width
        lea     txt_stay,a0
        tst.l   d0
        bmi     .word
        bra.s   .plus
.width: cmp.b   #7,d2                           ; a width, or Same
        bne.s   .osc2
        lea     txt_same,a0
        tst.l   d0
        beq     .word
        bra.s   .plus
.osc2:  cmp.b   #8,d2                           ; osc 2's semitones, or Same
        bne.s   .semi
        lea     txt_same,a0
        cmp.l   #-9600,d0
        blt     .word
        bra.s   .semis
.semi:  cmp.b   #6,d2
        bne.s   .sign
.semis: bsr     semitones
        bra.s   .made
.sign:  tst.l   d0
        bpl.s   .plus
        move.b  #'-',(a1)+
        neg.l   d0
.plus:  moveq   #1,d1
        cmp.b   #3,d2
        bne.s   .tenths
        divu.w  #100,d0                         ; hundredths
        bsr     decimal
        move.b  #'.',(a1)+
        swap    d0
        moveq   #2,d1
        bsr     decimal
        bra.s   .unit
.tenths:
        cmp.b   #1,d2
        bne.s   .whole
        divu.w  #10,d0                          ; tenths
        bsr     decimal
        move.b  #'.',(a1)+
        swap    d0
        bsr     decimal
        bra.s   .unit
.whole: bsr     decimal
.unit:  move.l  IPT_UNIT(a2),a0
        bsr     append
.made:  clr.b   (a1)
        lea     lbl_buf,a0
        movem.l (sp)+,d0-d2/a1
        rts

; D0 (semitones in hundredths, signed) at A1: +12, -16.5, 0, +0.25 (A1 after it)
semitones:
        movem.l d0-d1,-(sp)
        tst.l   d0
        bne.s   .sign
        move.b  #'0',(a1)+
        bra.s   .done
.sign:  move.b  #'+',(a1)+
        tst.l   d0
        bpl.s   .up
        move.b  #'-',-1(a1)
        neg.l   d0
.up:    divu.w  #100,d0                         ; whole, the hundredths in the upper word
        moveq   #1,d1
        bsr     decimal
        swap    d0
        tst.w   d0
        beq.s   .done
        move.b  #'.',(a1)+
        and.l   #$FFFF,d0
        divu.w  #10,d0                          ; tenths, hundredths
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        tst.w   d0
        beq.s   .done
        add.b   #'0',d0
        move.b  d0,(a1)+
.done:  movem.l (sp)+,d0-d1
        rts

; A press on the page (D5, D6; D4 the keys held): New Instrument, or a parameter's stepper
inst_press:
        move.l  d4,-(sp)
        bsr     name_place                      ; its name: to be typed
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notname
        addq.l  #4,sp
        bra     name_start
.notname:
        bsr     seg_place                       ; a page chosen
        move.l  #SEG_W*PAGES,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notseg
        addq.l  #4,sp
        move.l  d5,d0
        sub.l   d1,d0
        divu.w  #SEG_W,d0
        bra     show_page
.notseg:
        bsr     newi_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .new
        moveq   #0,d7
.param: bsr     ip_place
        add.l   #IP_LABEL_W,d1
        move.l  #IP_STEP_W,d3
        moveq   #16,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        addq.w  #1,d7
        bsr     page_table
        cmp.w   d0,d7
        blo.s   .param
        move.l  (sp)+,d4                        ; the page's graph, its steps, its sample
        bsr     page_kind
        cmp.w   #PG_TABLE,d0
        beq     steps_press
        cmp.w   #PG_SAMPLE,d0
        beq     sample_press
        tst.w   d0
        bne     env_press
        bra     none
.new:   addq.l  #4,sp
        bra     new_inst
.hit:   move.w  d7,ip_sel                       ; chosen; at an end of its stepper changed
        move.l  (sp)+,d4
        move.l  d5,d2
        sub.l   d1,d2
        cmp.l   #14,d2
        blt.s   .less
        cmp.l   #IP_STEP_W-14,d2
        blt     redraw
        moveq   #1,d0
        bra     change_param
.less:  moveq   #-1,d0
        bra     change_param

; Keys on the page: Up and Down choose a parameter, Left and Right change it (Shift: more), the
; piano's keys try the instrument, the playing keys play
inst_keys:
        cmp.w   #KEY_TAB,d0                     ; Tab: the next page (Shift: the one before)
        bne.s   .up
        move.w  ip_page,d0
        addq.w  #1,d0
        btst    #0,d4
        beq.s   .page
        subq.w  #2,d0
.page:  tst.w   d0
        bpl.s   .pg
        moveq   #PAGES-1,d0
.pg:    cmp.w   #PAGES,d0
        blo     show_page
        moveq   #0,d0
        bra     show_page
.up:    cmp.w   #KEY_UP,d0
        bne.s   .down
        tst.w   ip_sel
        beq     none
        subq.w  #1,ip_sel
        bra     redraw
.down:  cmp.w   #KEY_DOWN,d0
        bne.s   .left
        bsr     page_table
        subq.w  #1,d0
        cmp.w   ip_sel,d0
        bls     none
        addq.w  #1,ip_sel
        bra     redraw
.left:  cmp.w   #KEY_LEFT,d0
        bne.s   .right
        moveq   #-1,d0
        bra     change_param
.right: cmp.w   #KEY_RIGHT,d0
        bne.s   .ret
        moveq   #1,d0
        bra     change_param
.ret:   cmp.w   #KEY_RETURN,d0
        bne.s   .f6
        btst    #0,d4
        bne     play_pattern
        bra     play_song
.f6:    cmp.w   #KEY_F6,d0
        beq     play_pattern
        cmp.w   #KEY_F7,d0
        beq     play_cursor
        cmp.w   #KEY_F8,d0
        beq     play_song
        cmp.w   #KEY_ESC,d0
        beq     stop_now
        cmp.w   #KEY_F1,d0
        bne.s   .f2
        moveq   #-1,d0
        bra.s   .oct
.f2:    cmp.w   #KEY_F2,d0
        bne.s   .piano
        moveq   #1,d0
.oct:   lea     octave,a1
        moveq   #0,d1
        moveq   #8,d2
        bsr     step_word
        bra     redraw
.piano: move.w  d0,d7                           ; the table's page: steps put in, taken out, chosen
        bsr     page_kind
        exg     d0,d7
        cmp.w   #PG_SAMPLE,d7
        beq.s   .notes
        cmp.w   #PG_TABLE,d7
        bne.s   .envk
        cmp.w   #KEY_INSERT,d0
        beq     ins_step
        cmp.w   #KEY_BACKSPACE,d0
        beq     del_step
        cmp.w   #KEY_DELETE,d0
        beq     del_step
        cmp.w   #KEY_PAGEUP,d0
        beq     step_up
        cmp.w   #KEY_PAGEDOWN,d0
        beq     step_down
        bra.s   .notes
.envk:  tst.w   d7                              ; an envelope's: its point chosen taken away
        beq.s   .notes
        cmp.w   #KEY_BACKSPACE,d0
        beq     env_del
        cmp.w   #KEY_DELETE,d0
        beq     env_del
.notes: cmp.w   #128,d0
        bhs     none
        lea     piano,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        beq     none
        subq.w  #1,d1
        move.w  octave,d0
        addq.w  #1,d0
        mulu.w  #12,d0
        add.w   d1,d0
        cmp.w   #NOTE_TOP,d0
        bhi     none
        bsr     hear_note
        bra     none

; The parameter chosen changed by D0 steps (D4: with Shift the large ones), the instrument given it
change_param:
        move.l  d0,d6
        bsr     load_iblock
        bne     none
        move.w  ip_sel,d7
        bsr     ip_place                        ; → A2
        move.w  IPT_STEP(a2),d1
        btst    #0,d4
        beq.s   .small
        move.w  IPT_BIG(a2),d1
.small: muls.w  d1,d6
        bsr     ip_field                        ; → A1
        move.w  (a1),d0
        ext.l   d0
        move.b  IPT_KIND+1(a2),d1               ; from Same, up: a width of 50, osc 2 at the note
        tst.l   d6
        ble.s   .add
        cmp.b   #7,d1
        bne.s   .osc2
        tst.l   d0
        bne.s   .add
        moveq   #50,d0
        bra.s   .clamp
.osc2:  cmp.b   #8,d1
        bne.s   .add
        cmp.l   #-9600,d0
        bge.s   .add
        moveq   #0,d0
        bra.s   .clamp
.add:   add.l   d6,d0
.clamp: move.w  IPT_MIN(a2),d1
        ext.l   d1
        cmp.l   d1,d0
        bge.s   .low
        move.l  d1,d0
.low:   move.w  IPT_MAX(a2),d1
        ext.l   d1
        cmp.l   d1,d0
        ble.s   .high
        move.l  d1,d0
.high:  cmp.w   (a1),d0
        beq     redraw
        move.w  d0,(a1)
        btst    #1,IPT_KIND(a2)                 ; the tracker's own (the step chosen): kept here
        beq.s   .host
        bsr     tsel_fix
        bra     redraw
.host:  btst    #0,IPT_KIND(a2)                 ; a step's: the table as long as it needs to be
        beq.s   .give
        move.w  iblock+TSEL,d0
        cmp.w   iblock+IP_TABLE,d0
        blo.s   .give
        addq.w  #1,d0
        move.w  d0,iblock+IP_TABLE
.give:  bsr     give_inst
        bra     redraw

; The instrument given iblock's parameters (iblock read again from the host, as it has them now),
; heard as the song plays on
give_inst:
        move.l  d0,-(sp)
        move.l  image,HOST+HOST_ARG0
        moveq   #0,d0
        move.w  inst,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #iblock,HOST+HOST_ARG2
        move.l  #HOST_TRACKINSTSET,HOST+HOST_CMD
        clr.w   iblock_for
        tst.l   HOST+HOST_RESULT
        bmi.s   .fail
        bsr     changed
        cmp.w   #2,relive                       ; (unless it starts again anyway)
        beq.s   .done
        move.w  #3,relive
.done:  move.l  (sp)+,d0
        rts
.fail:  move.l  #txt_cantchange,msg
        bra.s   .done

; ── The envelopes' graphs and the table's steps ────────────────────────────

; The page shown's kind → D0 (PG_…)
page_kind:
        move.l  a0,-(sp)
        lea     pages,a0
        moveq   #0,d0
        move.w  ip_page,d0
        lsl.w   #3,d0
        move.w  6(a0,d0.w),d0
        move.l  (sp)+,a0
        rts

; The envelope the page shows → A3 (its part of iblock, IPE_…)
env_base:
        move.l  d0,-(sp)
        lea     iblock+IP_ENV,a3
        bsr     page_kind
        cmp.w   #PG_PANENV,d0
        bne.s   .vol
        lea     iblock+IP_PANENV,a3
.vol:   move.l  (sp)+,d0
        rts

; The graph's (and the steps' list's) size: gr_w, gr_h
graph_size:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  win_w,d0
        sub.l   #GR_X+10,d0
        cmp.l   #40,d0
        bge.s   .wide
        moveq   #40,d0
.wide:  move.w  d0,gr_w
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #GR_Y+STATUS_H+18,d0
        cmp.l   #24,d0
        bge.s   .high
        moveq   #24,d0
.high:  move.w  d0,gr_h
        move.l  (sp)+,d0
        rts

; Its size, and the ticks envelope A3's graph shows across (gr_span): its last point's and a
; little more, 32 at least
graph_calc:
        movem.l d0-d1,-(sp)
        bsr     graph_size
        moveq   #0,d0
        move.w  IPE_COUNT(a3),d0
        beq.s   .span
        subq.w  #1,d0
        lsl.w   #2,d0
        move.w  IPE_POINTS(a3,d0.w),d0
.span:  move.l  d0,d1                           ; · 1.15, and 4
        mulu.w  #3,d1
        divu.w  #20,d1
        and.l   #$FFFF,d1
        add.l   d1,d0
        addq.l  #4,d0
        cmp.l   #32,d0
        bhs.s   .most
        moveq   #32,d0
.most:  move.l  d0,gr_span
        movem.l (sp)+,d0-d1
        rts

; The graph's place → D1 – D4
graph_place:
        move.l  #GR_X,d1
        move.l  #GR_Y,d2
        moveq   #0,d3
        move.w  gr_w,d3
        moveq   #0,d4
        move.w  gr_h,d4
        rts

; A tick D0 → its x, D1
tick_x: move.l  d0,-(sp)
        and.l   #$FFFF,d0
        moveq   #0,d1
        move.w  gr_w,d1
        subq.l  #1,d1
        mulu.l  d1,d0
        divu.l  gr_span,d0
        add.l   #GR_X,d0
        move.l  d0,d1
        move.l  (sp)+,d0
        rts

; A level D0 (0 – 64) → its y, D2
level_y:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        moveq   #0,d2
        move.w  gr_h,d2
        subq.l  #1,d2
        mulu.w  d2,d0
        lsr.l   #6,d0
        neg.l   d0
        add.l   d2,d0
        add.l   #GR_Y,d0
        move.l  d0,d2
        move.l  (sp)+,d0
        rts

; Point D0 of envelope A3 → D1, D2 where it is drawn
point_xy:
        movem.l d0/d3,-(sp)
        move.w  d0,d3
        lsl.w   #2,d3
        move.w  IPE_POINTS(a3,d3.w),d0
        bsr     tick_x
        move.w  IPE_POINTS+2(a3,d3.w),d0
        bsr     level_y
        movem.l (sp)+,d0/d3
        rts

; The place D5, D6 on the graph → D0 its tick (9999 at most), D1 its level (0 – 64)
point_at:
        movem.l d2-d3,-(sp)
        move.l  d5,d0
        sub.l   #GR_X,d0
        bpl.s   .across
        moveq   #0,d0
.across:
        mulu.l  gr_span,d0
        moveq   #0,d2
        move.w  gr_w,d2
        subq.l  #1,d2
        move.l  d2,d3
        lsr.l   #1,d3
        add.l   d3,d0                           ; (to the nearest)
        divu.l  d2,d0
        cmp.l   #9999,d0
        bls.s   .level
        move.l  #9999,d0
.level: moveq   #0,d2
        move.w  gr_h,d2
        subq.l  #1,d2
        move.l  d2,d1                           ; its level: up from the bottom
        add.l   #GR_Y,d1
        sub.l   d6,d1
        bpl.s   .up
        moveq   #0,d1
.up:    lsl.l   #6,d1
        move.l  d2,d3
        lsr.l   #1,d3
        add.l   d3,d1
        divu.l  d2,d1
        cmp.l   #64,d1
        bls.s   .done
        moveq   #64,d1
.done:  movem.l (sp)+,d2-d3
        rts

; A line from D1, D2 to D3, D4 in colour D5, on the canvas (what is outside it not drawn)
line:   movem.l d0-d7/a0-a2,-(sp)
        move.w  #1,a1                           ; across: which way, how far
        move.l  d3,d6
        sub.l   d1,d6
        bpl.s   .dx
        neg.l   d6
        move.w  #-1,a1
.dx:    move.w  #1,a2                           ; up or down (negative: how far)
        move.l  d2,d7
        sub.l   d4,d7
        bmi.s   .dy
        neg.l   d7
        move.w  #-1,a2
.dy:    move.l  d6,d0
        add.l   d7,d0
.plot:  bsr     plot
        cmp.l   d1,d3
        bne.s   .on
        cmp.l   d2,d4
        beq.s   .done
.on:    move.l  d0,a0
        add.l   a0,a0
        cmpa.l  d7,a0
        blt.s   .ny
        add.l   d7,d0
        add.l   a1,d1
.ny:    cmpa.l  d6,a0
        bgt.s   .plot
        add.l   d6,d0
        add.l   a2,d2
        bra.s   .plot
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The pixel D1, D2 in colour D5, on the canvas (not outside it)
plot:   movem.l d0/a0,-(sp)
        cmp.l   cv_w,d1
        bhs.s   .out
        cmp.l   cv_h,d2
        bhs.s   .out
        move.l  d2,d0
        mulu.l  cv_stride,d0
        add.l   d1,d0
        move.l  cv_addr,a0
        move.b  d5,(a0,d0.l)
.out:   movem.l (sp)+,d0/a0
        rts

; Two lines of help, A0 and A1, under the page's parameters (if there is room)
hints:  bsr     page_table                      ; → D0 how many
        moveq   #0,d2
        move.w  d0,d2
        mulu.w  #IP_ROW_H,d2
        add.l   #TOP_H+IP_TOP+4,d2
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #STATUS_H+26,d0
        cmp.l   d0,d2
        bgt.s   .done
        move.l  #ORD_W+10,d1
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  a1,a0
        add.l   #13,d2
        rom     ROM_GFXTEXT
.done:  rts

; The envelope's graph: its loop shaded, its sustain point marked, its points joined, the one chosen
; filled; under it, the point chosen (or how many there are)
draw_env:
        bsr     env_base
        tst.w   IPE_ON(a3)                      ; (drawn with points: how)
        beq.s   .graph
        lea     txt_hint_env1,a0
        lea     txt_hint_env2,a1
        bsr     hints
.graph: bsr     graph_calc
        moveq   #0,d1                           ; the canvas, to draw lines on
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_addr
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_stride
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_w
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_h
        bsr     graph_place
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        moveq   #16,d7                          ; levels 16, 32 and 48 across
.grid:  move.l  d7,d0
        bsr     level_y
        move.l  #GR_X,d1
        moveq   #0,d3
        move.w  gr_w,d3
        moveq   #1,d4
        moveq   #C_EMPTY,d5
        rom     ROM_GFXFILL
        add.w   #16,d7
        cmp.w   #64,d7
        blo.s   .grid
        bsr     page_kind                       ; pan: right at the top, left at the bottom
        cmp.w   #PG_PANENV,d0
        bne.s   .on
        moveq   #0,d1
        move.w  gr_w,d1
        add.l   #GR_X-10,d1
        move.l  #GR_Y+2,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        lea     txt_r,a0
        rom     ROM_GFXTEXT
        moveq   #0,d2
        move.w  gr_h,d2
        add.l   #GR_Y-13,d2
        lea     txt_l,a0
        rom     ROM_GFXTEXT
.on:    tst.w   IPE_ON(a3)
        beq     .off
        move.w  IPE_COUNT(a3),d6
        move.w  IPE_LOOPSTART(a3),d0            ; the loop shaded
        bmi.s   .sus
        move.w  IPE_LOOPEND(a3),d7
        cmp.w   d0,d7
        blt.s   .sus
        cmp.w   d6,d7
        bhs.s   .sus
        bsr     point_xy
        move.l  d1,-(sp)
        move.w  d7,d0
        bsr     point_xy
        move.l  d1,d3
        move.l  (sp)+,d1
        sub.l   d1,d3
        cmp.l   #2,d3
        bge.s   .wide
        moveq   #2,d3
.wide:  move.l  #GR_Y,d2
        moveq   #0,d4
        move.w  gr_h,d4
        moveq   #C_BEAT,d5
        rom     ROM_GFXFILL
.sus:   move.w  IPE_SUSTAIN(a3),d0              ; the sustain point: a line, an S
        bmi.s   .lines
        cmp.w   d6,d0
        bhs.s   .lines
        bsr     point_xy
        move.l  #GR_Y,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  gr_h,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        lea     txt_s,a0
        addq.l  #3,d1
        addq.l  #1,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.lines: moveq   #0,d0                           ; the points joined
        bsr     point_xy
        moveq   #1,d7
.join:  cmp.w   d6,d7
        bhs.s   .marks
        move.l  d1,a1
        move.l  d2,a2
        move.w  d7,d0
        bsr     point_xy
        move.l  d1,d3
        move.l  d2,d4
        move.l  a1,d1
        move.l  a2,d2
        moveq   #C_VOL,d5
        bsr     line
        move.l  d3,d1
        move.l  d4,d2
        addq.w  #1,d7
        bra.s   .join
.marks: moveq   #0,d7                           ; each point a small square, the one chosen filled
.mark:  cmp.w   d6,d7
        bhs.s   .info
        move.w  d7,d0
        bsr     point_xy
        subq.l  #2,d1
        subq.l  #2,d2
        moveq   #5,d3
        moveq   #5,d4
        move.l  #C_NOTE,d5
        cmp.w   env_pt,d7
        beq.s   .chosen
        rom     ROM_GFXFRAME
        bra.s   .next
.chosen:
        subq.l  #1,d1
        subq.l  #1,d2
        moveq   #7,d3
        moveq   #7,d4
        rom     ROM_GFXFILL
.next:  addq.w  #1,d7
        bra.s   .mark
.info:  lea     lbl_buf,a1                      ; under it: the point chosen, or them all
        move.w  env_pt,d7
        bmi.s   .all
        cmp.w   d6,d7
        bhs.s   .all
        lea     txt_point,a0
        bsr     append
        moveq   #0,d0
        move.w  d7,d0
        addq.l  #1,d0
        moveq   #1,d1
        bsr     decimal
        lea     txt_attick,a0
        bsr     append
        lsl.w   #2,d7
        move.w  IPE_POINTS(a3,d7.w),d0
        bsr     decimal
        lea     txt_atlevel,a0
        bsr     append
        move.w  IPE_POINTS+2(a3,d7.w),d0
        bsr     decimal
        bra.s   .say
.all:   moveq   #0,d0
        move.w  d6,d0
        moveq   #1,d1
        bsr     decimal
        lea     txt_points,a0
        bsr     append
        move.w  d6,d0
        subq.w  #1,d0
        lsl.w   #2,d0
        move.w  IPE_POINTS(a3,d0.w),d0
        bsr     decimal
        lea     txt_ticks,a0
        bsr     append
.say:   clr.b   (a1)
        lea     lbl_buf,a0
        move.l  #GR_X,d1
        moveq   #0,d2
        move.w  gr_h,d2
        add.l   #GR_Y+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts
.off:   lea     txt_envoff,a0                   ; not drawn with points
        bsr     page_kind
        cmp.w   #PG_PANENV,d0
        bne.s   .say_off
        lea     txt_panoff,a0
.say_off:
        move.l  #GR_X+8,d1
        move.l  #GR_Y+8,d2
        move.l  #C_NOTE,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; A press on the envelope's graph: on a point, that one chosen and dragged (Alt: taken away);
; elsewhere a new point there (not on another's tick)
env_press:
        move.w  d4,held
        bsr     load_iblock
        bne     none
        bsr     env_base
        tst.w   IPE_ON(a3)
        beq     none
        bsr     graph_calc
        bsr     graph_place
        subq.l  #4,d1                           ; (its points on its edges too)
        subq.l  #4,d2
        addq.l  #8,d3
        addq.l  #8,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        moveq   #0,d7
.hit:   cmp.w   IPE_COUNT(a3),d7
        bhs.s   .new
        move.w  d7,d0
        bsr     point_xy
        sub.l   d5,d1
        bpl.s   .ax
        neg.l   d1
.ax:    cmp.l   #4,d1
        bgt.s   .miss
        sub.l   d6,d2
        bpl.s   .ay
        neg.l   d2
.ay:    cmp.l   #4,d2
        ble.s   .on
.miss:  addq.w  #1,d7
        bra.s   .hit
.on:    move.w  d7,env_pt
        btst    #2,held+1                       ; (MOD_ALT)
        bne     env_remove
        move.w  #2,dragging
        bra     redraw
.new:   cmp.w   #IPE_MAX,IPE_COUNT(a3)
        bhs     none
        bsr     point_at                        ; → D0 tick, D1 level
        moveq   #0,d7                           ; its place: before the first with a tick not less
.find:  cmp.w   IPE_COUNT(a3),d7
        bhs.s   .put
        move.w  d7,d2
        lsl.w   #2,d2
        cmp.w   IPE_POINTS(a3,d2.w),d0
        beq     none                            ; (its tick taken)
        blo.s   .put
        addq.w  #1,d7
        bra.s   .find
.put:   move.w  IPE_COUNT(a3),d2                ; those from there one further on
.move:  cmp.w   d7,d2
        bls.s   .in
        subq.w  #1,d2
        move.w  d2,d3
        lsl.w   #2,d3
        move.l  IPE_POINTS(a3,d3.w),IPE_POINTS+4(a3,d3.w)
        bra.s   .move
.in:    move.w  d7,d3
        lsl.w   #2,d3
        move.w  d0,IPE_POINTS(a3,d3.w)
        move.w  d1,IPE_POINTS+2(a3,d3.w)
        addq.w  #1,IPE_COUNT(a3)
        move.w  d7,d0
        moveq   #1,d1
        bsr     env_moved
        move.w  d7,env_pt
        move.w  #2,dragging
        bsr     give_inst
        bra     redraw

; The point being dragged to D1, D2: between its neighbours' ticks (the first stays at 0)
env_drag:
        move.l  d1,d5
        move.l  d2,d6
        bsr     load_iblock
        bne     none
        bsr     env_base
        tst.w   IPE_ON(a3)
        beq     none
        move.w  env_pt,d7
        bmi     none
        cmp.w   IPE_COUNT(a3),d7
        bhs     none
        bsr     graph_calc
        bsr     point_at                        ; → D0 tick, D1 level
        move.w  d7,d3
        lsl.w   #2,d3
        tst.w   d7
        bne.s   .lo
        moveq   #0,d0
        bra.s   .put
.lo:    moveq   #0,d2                           ; after the one before …
        move.w  IPE_POINTS-4(a3,d3.w),d2
        addq.l  #1,d2
        cmp.l   d2,d0
        bge.s   .hi
        move.l  d2,d0
.hi:    move.w  d7,d2                           ; … before the one after (the last: on as far as it goes)
        addq.w  #1,d2
        cmp.w   IPE_COUNT(a3),d2
        bhs.s   .put
        moveq   #0,d2
        move.w  IPE_POINTS+4(a3,d3.w),d2
        subq.l  #1,d2
        cmp.l   d2,d0
        ble.s   .put
        move.l  d2,d0
.put:   cmp.w   IPE_POINTS(a3,d3.w),d0
        bne.s   .moved
        cmp.w   IPE_POINTS+2(a3,d3.w),d1
        beq     none
.moved: move.w  d0,IPE_POINTS(a3,d3.w)
        move.w  d1,IPE_POINTS+2(a3,d3.w)
        bsr     give_inst
        bra     redraw

; Envelope A3's sustain and loop points follow theirs: a point put in at D0 (D1 = 1), or the one
; there taken away (D1 = −1: one on it is then on the one after, or the last)
env_moved:
        movem.l d2-d3/a0,-(sp)
        lea     IPE_SUSTAIN(a3),a0
        moveq   #2,d2
.each:  move.w  (a0),d3
        bmi.s   .next
        cmp.w   d0,d3
        blt.s   .next
        bgt.s   .move
        tst.w   d1
        bmi.s   .last
.move:  add.w   d1,d3
.last:  cmp.w   IPE_COUNT(a3),d3
        blo.s   .put
        move.w  IPE_COUNT(a3),d3
        subq.w  #1,d3
.put:   move.w  d3,(a0)
.next:  addq.l  #2,a0
        dbf     d2,.each
        movem.l (sp)+,d2-d3/a0
        rts

; The point chosen of envelope A3 taken away (not the first; two stay)
env_remove:
        move.w  env_pt,d7
        ble     none
        cmp.w   #2,IPE_COUNT(a3)
        bls     none
        cmp.w   IPE_COUNT(a3),d7
        bhs     none
        move.w  d7,d2
.down:  addq.w  #1,d2
        cmp.w   IPE_COUNT(a3),d2
        bhs.s   .out
        move.w  d2,d3
        lsl.w   #2,d3
        move.l  IPE_POINTS(a3,d3.w),IPE_POINTS-4(a3,d3.w)
        bra.s   .down
.out:   subq.w  #1,IPE_COUNT(a3)
        move.w  d7,d0
        moveq   #-1,d1
        bsr     env_moved
        move.w  #-1,env_pt
        bsr     give_inst
        bra     redraw

; Backspace on an envelope's page: its point chosen taken away
env_del:
        bsr     load_iblock
        bne     none
        bsr     env_base
        tst.w   IPE_ON(a3)
        beq     none
        bra     env_remove

; The table's step chosen: no further than its last (0 with none)
tsel_fix:
        move.l  d0,-(sp)
        move.w  iblock+IP_TABLE,d0
        beq.s   .zero
        subq.w  #1,d0
        cmp.w   iblock+TSEL,d0
        bhs.s   .done
        move.w  d0,iblock+TSEL
        bra.s   .done
.zero:  clr.w   iblock+TSEL
.done:  move.l  (sp)+,d0
        rts

; Spaces at A1 up to column D0 of lbl_buf
pad_to: move.l  a0,-(sp)
        lea     lbl_buf,a0
        add.w   d0,a0
.sp:    cmp.l   a0,a1
        bhs.s   .done
        move.b  #' ',(a1)+
        bra.s   .sp
.done:  move.l  (sp)+,a0
        rts

; Step D5 of the table as a line of its list → lbl_buf: its number, wave, semitones, width, osc 2's
step_text:
        movem.l d0-d1/a0-a2,-(sp)
        lea     iblock+IP_STEPS,a2
        moveq   #0,d0
        move.w  d5,d0
        lsl.l   #3,d0
        add.l   d0,a2
        lea     lbl_buf,a1
        moveq   #0,d0
        move.w  d5,d0
        moveq   #2,d1
        bsr     decimal
        moveq   #4,d0
        bsr     pad_to
        lea     txt_dash,a0
        move.w  IPS_WAVE(a2),d0
        beq.s   .wave
        lea     ch_stepwaves,a0
        bra.s   .find
.skip:  tst.b   (a0)+
        bne.s   .skip
.find:  dbf     d0,.skip
.wave:  bsr     append
        moveq   #16,d0
        bsr     pad_to
        move.w  IPS_SEMI(a2),d0
        ext.l   d0
        bsr     semitones
        moveq   #24,d0
        bsr     pad_to
        moveq   #0,d0
        move.w  IPS_WIDTH(a2),d0
        bne.s   .width
        lea     txt_dash,a0
        bsr     append
        bra.s   .osc2
.width: moveq   #1,d1
        bsr     decimal
.osc2:  moveq   #30,d0
        bsr     pad_to
        move.w  IPS_OSC2(a2),d0
        ext.l   d0
        cmp.l   #-9600,d0
        bge.s   .semis
        lea     txt_dash,a0
        bsr     append
        bra.s   .close
.semis: bsr     semitones
.close: clr.b   (a1)
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The table's steps in a list: the one chosen marked, those it goes on again from with a bar
draw_steps:
        lea     txt_hint_tab1,a0
        lea     txt_hint_tab2,a1
        bsr     hints
        bsr     graph_size
        bsr     graph_place
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        lea     txt_stephead,a0
        move.l  #GR_X+4,d1
        move.l  #GR_Y+2,d2
        moveq   #C_TEXTDIM,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        lea     iblock,a3
        moveq   #0,d6                           ; the rows there is room for
        move.w  gr_h,d6
        sub.w   #LINE_H+4,d6
        divu.w  #LINE_H,d6
        tst.w   d6
        bne.s   .rows
        moveq   #1,d6
.rows:  move.w  TSEL(a3),d0                     ; the step chosen among them
        cmp.w   st_top,d0
        bhs.s   .below
        move.w  d0,st_top
.below: move.w  st_top,d1
        add.w   d6,d1
        cmp.w   d1,d0
        blo.s   .shown
        sub.w   d6,d0
        addq.w  #1,d0
        move.w  d0,st_top
.shown: move.w  IP_TABLE(a3),d0                 ; (none hidden below the last)
        sub.w   d6,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.w   st_top,d0
        bhs.s   .top
        move.w  d0,st_top
.top:   tst.w   IP_TABLE(a3)
        beq     .none
        moveq   #0,d7
.step:  cmp.w   d6,d7
        bhs     .done
        move.w  st_top,d5
        add.w   d7,d5                           ; its step
        cmp.w   IP_TABLE(a3),d5
        bhs     .done
        moveq   #0,d2
        move.w  d7,d2
        mulu.w  #LINE_H,d2
        add.l   #GR_Y+3+LINE_H,d2               ; its top
        cmp.w   TSEL(a3),d5
        bne.s   .bar
        movem.l d2/d5,-(sp)
        move.l  #GR_X,d1
        subq.l  #1,d2
        moveq   #0,d3
        move.w  gr_w,d3
        moveq   #LINE_H,d4
        moveq   #C_CURROW,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d2/d5
.bar:   move.w  IP_TLOOP(a3),d0                 ; in the loop: a bar before it
        bmi.s   .words
        cmp.w   d0,d5
        blt.s   .words
        movem.l d2/d5,-(sp)
        move.l  #GR_X,d1
        subq.l  #1,d2
        moveq   #2,d3
        moveq   #LINE_H,d4
        moveq   #C_VOL,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d2/d5
.words: bsr     step_text
        lea     lbl_buf,a0
        move.l  #GR_X+4,d1
        move.l  #C_NOTE,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        bra     .step
.none:  lea     txt_nosteps,a0
        move.l  #GR_X+4,d1
        move.l  #GR_Y+3+LINE_H,d2
        move.l  #C_NOTE,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; A press on the table's list: the step there chosen
steps_press:
        bsr     load_iblock
        bne     none
        bsr     graph_size
        move.l  d5,d0
        sub.l   #GR_X,d0
        bmi     none
        cmp.w   gr_w,d0
        bhs     none
        move.l  d6,d0
        sub.l   #GR_Y+2+LINE_H,d0
        bmi     none
        divu.w  #LINE_H,d0
        add.w   st_top,d0
        cmp.w   iblock+IP_TABLE,d0
        bhs     none
        move.w  d0,iblock+TSEL
        bra     redraw

; Insert: a new step before the one chosen (one that changes nothing; the loop from the same step)
ins_step:
        bsr     load_iblock
        bne     none
        lea     iblock,a3
        move.w  IP_TABLE(a3),d2
        cmp.w   #IPS_MAX,d2
        bhs     none
        move.w  TSEL(a3),d7
        cmp.w   d2,d7
        bls.s   .from
        move.w  d2,d7
.from:  lea     IP_STEPS(a3),a0                 ; those from there one further on
.move:  cmp.w   d7,d2
        bls.s   .in
        subq.w  #1,d2
        move.w  d2,d3
        lsl.w   #3,d3
        move.l  (a0,d3.w),IPS_SIZE(a0,d3.w)
        move.l  4(a0,d3.w),IPS_SIZE+4(a0,d3.w)
        bra.s   .move
.in:    move.w  d7,d3
        lsl.w   #3,d3
        clr.l   IPS_WAVE(a0,d3.w)
        clr.w   IPS_WIDTH(a0,d3.w)
        move.w  #IPS_NOOSC2,IPS_OSC2(a0,d3.w)
        addq.w  #1,IP_TABLE(a3)
        move.w  IP_TLOOP(a3),d0
        bmi.s   .give
        cmp.w   d7,d0
        blo.s   .give
        addq.w  #1,IP_TLOOP(a3)
.give:  move.w  d7,TSEL(a3)
        bsr     give_inst
        bra     redraw

; Backspace: the step chosen taken out (the loop from the same step, or the last there is)
del_step:
        bsr     load_iblock
        bne     none
        lea     iblock,a3
        move.w  TSEL(a3),d7
        cmp.w   IP_TABLE(a3),d7
        bhs     none
        lea     IP_STEPS(a3),a0
        move.w  d7,d2
.move:  addq.w  #1,d2
        cmp.w   IP_TABLE(a3),d2
        bhs.s   .out
        move.w  d2,d3
        lsl.w   #3,d3
        move.l  (a0,d3.w),-IPS_SIZE(a0,d3.w)
        move.l  4(a0,d3.w),-IPS_SIZE+4(a0,d3.w)
        bra.s   .move
.out:   subq.w  #1,IP_TABLE(a3)
        move.w  IP_TLOOP(a3),d0
        bmi.s   .give
        cmp.w   d7,d0
        bls.s   .last
        subq.w  #1,d0
.last:  cmp.w   IP_TABLE(a3),d0
        blt.s   .put
        move.w  IP_TABLE(a3),d0
        subq.w  #1,d0
.put:   move.w  d0,IP_TLOOP(a3)
.give:  bsr     tsel_fix
        bsr     give_inst
        bra     redraw

; Page Up and Down: the step before, or after
step_up:
        bsr     load_iblock
        bne     none
        tst.w   iblock+TSEL
        beq     none
        subq.w  #1,iblock+TSEL
        bra     redraw
step_down:
        bsr     load_iblock
        bne     none
        move.w  iblock+TSEL,d0
        addq.w  #1,d0
        cmp.w   iblock+IP_TABLE,d0
        bhs     none
        move.w  d0,iblock+TSEL
        bra     redraw

; Choose…'s place on the sample's page → D1 – D4
choose_place:
        moveq   #ORD_W+10,d1
        move.l  #TOP_H+IP_TOP+(3*IP_ROW_H)+2,d2
        moveq   #100,d3
        moveq   #20,d4
        rts

; Tenths of a percent of the sample at D1 = 0 – 1000 → its x, D1
tenths_x:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  gr_w,d0
        subq.l  #1,d0
        mulu.w  d1,d0
        divu.w  #1000,d0
        and.l   #$FFFF,d0
        add.l   #GR_X,d0
        move.l  d0,d1
        move.l  (sp)+,d0
        rts

; The sample's page: Choose…, its waves (each 512th's loudness, up and down from the middle), its loop
; shaded between its ends; under them its file, length and rate
draw_sample:
        bsr     choose_place
        lea     txt_choose,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     iblock,a3
        tst.l   IP_SFRAMES(a3)
        beq.s   .graph
        lea     txt_hint_smp1,a0
        lea     txt_hint_smp2,a1
        moveq   #ORD_W+10,d1
        move.l  #TOP_H+IP_TOP+(3*IP_ROW_H)+30,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  a1,a0
        add.l   #13,d2
        rom     ROM_GFXTEXT
.graph: bsr     graph_size
        bsr     graph_place
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        tst.l   IP_SFRAMES(a3)
        beq     .none
        move.w  IP_SLOOPEND(a3),d1              ; the loop shaded, its ends marked
        beq.s   .start
        bsr     tenths_x
        move.l  d1,d3
        move.w  IP_SLOOP(a3),d1
        bsr     tenths_x
        sub.l   d1,d3
        ble.s   .start
        move.l  #GR_Y,d2
        moveq   #0,d4
        move.w  gr_h,d4
        moveq   #C_BEAT,d5
        rom     ROM_GFXFILL
        move.w  IP_SLOOPEND(a3),d1
        bsr     tenths_x
        moveq   #1,d3
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
.start: move.w  IP_SLOOP(a3),d1
        bne.s   .mark
        tst.w   IP_SLOOPEND(a3)
        beq.s   .waves
.mark:  bsr     tenths_x
        move.l  #GR_Y,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  gr_h,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
.waves: lea     IP_SPEAKS(a3),a2
        moveq   #0,d6                           ; the middle, and how far up a full one goes
        move.w  gr_h,d6
        lsr.w   #1,d6
        moveq   #0,d7                           ; each column: its 512th
.col:   cmp.w   gr_w,d7
        bhs.s   .info
        moveq   #0,d0
        move.w  d7,d0
        lsl.l   #8,d0
        add.l   d0,d0
        divu.w  gr_w,d0
        moveq   #0,d4
        move.b  (a2,d0.w),d4
        move.l  d6,d0
        subq.l  #2,d0
        mulu.w  d0,d4
        divu.w  #255,d4
        and.l   #$FFFF,d4                       ; half its height
        move.l  #GR_Y,d2
        add.l   d6,d2
        sub.l   d4,d2
        add.l   d4,d4
        addq.l  #1,d4
        moveq   #0,d1
        move.w  d7,d1
        add.l   #GR_X,d1
        moveq   #1,d3
        moveq   #C_VOL,d5
        rom     ROM_GFXFILL
        addq.w  #1,d7
        bra.s   .col
.info:  lea     lbl_buf,a1                      ; its file's name, its length, its rate
        bsr     sample_name
        lea     txt_comma,a0
        bsr     append
        move.l  IP_SFRAMES(a3),d0               ; seconds, to hundredths
        moveq   #100,d1
        mulu.l  d1,d0
        divu.l  IP_SRATE(a3),d0
        divu.w  #100,d0
        moveq   #1,d1
        bsr     decimal
        move.b  #'.',(a1)+
        swap    d0
        moveq   #2,d1
        bsr     decimal
        lea     txt_seconds,a0
        bsr     append
        move.l  IP_SRATE(a3),d0
        moveq   #1,d1
        cmp.l   #$FFFF,d0
        bhi.s   .say
        bsr     decimal
        lea     txt_hz,a0
        bsr     append
        bra.s   .say
.none:  lea     lbl_buf,a1                      ; none, or not found
        lea     txt_nosample,a0
        tst.b   IP_SAMPLE(a3)
        beq.s   .what
        lea     txt_notfound,a0
        bsr     append
        bsr     sample_name
        bra.s   .say
.what:  bsr     append
.say:   clr.b   (a1)
        lea     lbl_buf,a0
        move.l  #GR_X,d1
        moveq   #0,d2
        move.w  gr_h,d2
        add.l   #GR_Y+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; The sample's file's name (after its last /), 48 letters at most, at A1 (A1 after it)
sample_name:
        movem.l d0/a0,-(sp)
        lea     iblock+IP_SAMPLE,a0
        move.l  a0,d0
.last:  tst.b   (a0)
        beq.s   .from
        cmp.b   #'/',(a0)+
        bne.s   .last
        move.l  a0,d0
        bra.s   .last
.from:  move.l  d0,a0
        moveq   #47,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        bne.s   .done
        subq.l  #1,a1
.done:  movem.l (sp)+,d0/a0
        rts

; A press on the sample's page: Choose…, or in its waves the nearer end of its loop (with none, its
; end at the right) to there, and dragged
sample_press:
        bsr     load_iblock
        bne     none
        bsr     choose_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne     sample_sheet
        lea     iblock,a3
        tst.l   IP_SFRAMES(a3)
        beq     none
        bsr     graph_size
        bsr     graph_place
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        bsr     sample_at                       ; → D0
        move.w  IP_SLOOP(a3),d1                 ; the nearer end
        sub.w   d0,d1
        bpl.s   .tostart
        neg.w   d1
.tostart:
        move.w  IP_SLOOPEND(a3),d2
        bne.s   .toend
        move.w  #1000,d2
.toend: sub.w   d0,d2
        bpl.s   .near
        neg.w   d2
.near:  clr.w   smark
        cmp.w   d1,d2
        bhs.s   .start
        move.w  #1,smark
.start: move.w  #3,dragging
        bra     sample_move

; The button held on the sample's waves: the loop's end chosen to there
sample_drag:
        move.l  d1,d5
        move.l  d2,d6
        bsr     load_iblock
        bne     none
        lea     iblock,a3
        tst.l   IP_SFRAMES(a3)
        beq     none
        bsr     graph_size
        bsr     sample_at
        ; (falls through)

; The loop's end smark to D0 (tenths of a percent): its start before its end, its end after its start
sample_move:
        tst.w   smark
        bne.s   .end
        move.w  IP_SLOOPEND(a3),d1
        beq.s   .put0
        subq.w  #1,d1
        cmp.w   d1,d0
        bls.s   .put0
        move.w  d1,d0
.put0:  cmp.w   IP_SLOOP(a3),d0
        beq     none
        move.w  d0,IP_SLOOP(a3)
        bra.s   .give
.end:   move.w  IP_SLOOP(a3),d1
        addq.w  #1,d1
        cmp.w   d1,d0
        bhs.s   .put1
        move.w  d1,d0
.put1:  cmp.w   #1000,d0
        bls.s   .put
        move.w  #1000,d0
.put:   cmp.w   IP_SLOOPEND(a3),d0
        beq     none
        move.w  d0,IP_SLOOPEND(a3)
.give:  bsr     give_inst
        bra     redraw

; The place D5 across the waves → D0 tenths of a percent of the sample (0 – 1000)
sample_at:
        move.l  d1,-(sp)
        move.l  d5,d0
        sub.l   #GR_X,d0
        bpl.s   .in
        moveq   #0,d0
.in:    mulu.w  #1000,d0
        moveq   #0,d1
        move.w  gr_w,d1
        subq.l  #1,d1
        divu.l  d1,d0
        cmp.l   #1000,d0
        bls.s   .done
        move.l  #1000,d0
.done:  move.l  (sp)+,d1
        rts

; Choose…: the sheet, to choose a WAV file (from the sample's folder, or the song's)
sample_sheet:
        moveq   #FS_OPEN,d0
        moveq   #S_SAMPLE,d1
        lea     iblock+IP_SAMPLE,a0
        cmp.b   #'/',(a0)
        beq.s   .from
        lea     keep,a0
        tst.b   (a0)
        bne.s   .from
        sub.l   a0,a0
.from:  lea     kinds_wav,a1
        lea     txt_choosesample,a2
        bsr     fs_start
        bra     redraw

; The WAV file A0 the instrument's sample: its wave Sample, its loop none, from its start
sample_chosen:
        move.l  a0,-(sp)
        bsr     load_iblock
        move.l  (sp)+,a0
        bne     redraw
        lea     iblock+IP_SAMPLE,a1
        bsr     copy
        move.w  #6,iblock+IP_WAVE               ; (Sample)
        clr.w   iblock+IP_SLOOP
        clr.w   iblock+IP_SLOOPEND
        bsr     give_inst
        bra     redraw

; A new instrument after the last (as the editor's tracker makes one), chosen, its page shown
new_inst:
        move.l  image,a0
        cmp.w   #255,TRK_NINST(a0)
        bhs     none
        move.l  a0,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #iblock,HOST+HOST_ARG2
        move.l  #HOST_TRACKINSTSET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     none
        move.w  d0,inst
        clr.w   iblock_for
        move.w  #1,view
        bsr     changed
        bsr     restructured
        bra     redraw

; The sheet, to take another song's instruments
take_sheet:
        moveq   #FS_OPEN,d0
        moveq   #S_INSTS,d1
        lea     keep,a0
        tst.b   (a0)
        bne.s   .named
        sub.l   a0,a0
.named: lea     kinds,a1
        lea     txt_takefrom,a2
        bsr     fs_start
        bra     redraw

; The song A0's instruments taken for this one's
take_insts:
        move.l  image,HOST+HOST_ARG0
        move.l  a0,HOST+HOST_ARG1
        move.l  #HOST_TRACKINSTS,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi.s   .not
        clr.w   iblock_for
        move.l  #txt_taken,msg
        bsr     changed
        bsr     restructured
        bsr     tidy
        bra     redraw
.not:   move.l  #txt_notsong,msg
        bra     redraw

; The speed and tempo heard at once while the song or a pattern plays (MusicSpeed), and kept in the
; song playing (so that it is still laid out as the image's)
live_speed:
        cmp.w   #PL_SONG,playing
        beq.s   .on
        cmp.w   #PL_PATTERN,playing
        bne.s   .done
.on:    move.l  image,a0
        move.l  song,a1
        moveq   #0,d1
        move.w  TRK_SPEED(a0),d1
        move.w  d1,8(a1)
        moveq   #0,d2
        move.w  TRK_TEMPO(a0),d2
        move.w  d2,10(a1)
        rom     ROM_MUSICSPEED
.done:  rts

; ── The instrument's name ───────────────────────────────────────────────────

; Its field's place → D1 – D4
name_place:
        move.l  #ORD_W+NAME_X,d1                ; (more than moveq takes)
        moveq   #TOP_H+5,d2
        move.l  #NAME_W,d3
        moveq   #20,d4
        rts

; A press on the field: the name to be typed, its cursor at its end
name_start:
        bsr     load_iblock
        bne     none
        lea     iblock+IP_NAME,a0
        lea     name_buf,a1
        moveq   #NAME_MAX,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   -1(a1)
        move.l  #-1,name_cur                    ; (its cursor at its end)
        move.w  #1,naming
        bra     redraw

; Keys while the name is typed: Return gives it the instrument, Esc leaves it as it was; the rest
; the field's (the ROM's): letters at its cursor, Left, Right, Backspace, Delete, Cmd+C, X and V
name_keys:
        tst.l   d1
        bne.s   .field
        cmp.w   #KEY_RETURN,d2
        bne.s   .esc
        bsr     name_commit
        bra     redraw
.esc:   cmp.w   #KEY_ESC,d2
        bne.s   .field
        clr.w   naming
        bra     redraw
.field: lea     name_buf,a0
        moveq   #NAME_MAX+1,d4
        move.l  name_cur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        and.l   #$FFFF,d0
        move.l  d0,name_cur
        bra     redraw

; The name typed given to the instrument (if it is being typed)
name_commit:
        tst.w   naming
        beq.s   .done
        clr.w   naming
        bsr     load_iblock
        bne.s   .done
        lea     name_buf,a0
        lea     iblock+IP_NAME,a1
        moveq   #NAME_MAX,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   -1(a1)
        move.l  image,HOST+HOST_ARG0
        moveq   #0,d0
        move.w  inst,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #iblock,HOST+HOST_ARG2
        move.l  #HOST_TRACKINSTSET,HOST+HOST_CMD
        clr.w   iblock_for
        tst.l   HOST+HOST_RESULT
        bmi.s   .done
        bsr     changed
.done:  rts

; ── The menu ────────────────────────────────────────────────────────────────

menu_chosen:
        moveq   #0,d4                           ; (no keys held)
        cmp.w   #M_NEW,d1
        bne.s   .open
        tst.w   modified
        beq.s   .new
        move.w  #ASK_NEW,ask_then
        move.w  #1,asking
        bra     redraw
.new:   bsr     new_song
        bsr     make_title
        bra     redraw
.open:  cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_SAVE,d1
        beq     save
        cmp.w   #M_SAVEAS,d1
        beq     save_as
        cmp.w   #M_PLAY,d1
        beq     play_song
        cmp.w   #M_PLAYPAT,d1
        beq     play_pattern
        cmp.w   #M_PLAYCUR,d1
        beq     play_cursor
        cmp.w   #M_STOP,d1
        beq     stop_now
        cmp.w   #M_EDIT,d1
        beq     toggle_edit
        cmp.w   #M_FOLLOW,d1
        beq     toggle_follow
        cmp.w   #M_INSPOS,d1
        beq     ins_pos
        cmp.w   #M_DELPOS,d1
        beq     del_pos
        cmp.w   #M_NEWPAT,d1
        beq     new_pat
        cmp.w   #M_CLONE,d1
        beq     clone_pat
        cmp.w   #M_UP,d1
        bne.s   .down
        moveq   #1,d5
        bra     transpose
.down:  cmp.w   #M_DOWN,d1
        bne.s   .ins
        moveq   #-1,d5
        bra     transpose
.ins:   cmp.w   #M_INSROW,d1
        beq     ins_row
        cmp.w   #M_DELROW,d1
        beq     del_row
        cmp.w   #M_TAKEINST,d1
        beq     take_sheet
        cmp.w   #M_INSTVIEW,d1
        beq     toggle_view
        cmp.w   #M_NEWINST,d1
        beq     new_inst
        cmp.w   #M_LINE,d1
        beq     open_line
        cmp.w   #M_DRUMS,d1
        beq     open_drums
        cmp.w   #M_ARRANGE,d1
        beq     toggle_arr
        cmp.w   #M_FX,d1
        beq     open_fx
        cmp.w   #M_OWN,d1
        beq     own_new
        cmp.w   #M_LOOP,d1
        beq     loop_toggle
        cmp.w   #M_CURVES,d1
        beq     curves_toggle
        cmp.w   #M_INTIME,d1
        beq     quantise
        cmp.w   #M_SMOOTH,d1
        beq     curve_smooth
        cmp.w   #M_DOUBLE,d1
        beq     double_notes
        sub.w   #M_GRID,d1                      ; a grid: chosen, and used at once
        bls     none
        move.w  d1,rq_grid
; The notes put in time, on the page they are chosen on
quantise:
        cmp.w   #VIEW_ARR,view
        bne     toggle_arr
        bra     quantise_notes

; ── The question about changes ──────────────────────────────────────────────

; Pressed while asking: one of its buttons
ask_press:
        moveq   #2,d7
.btn:   bsr     ask_box
        bsr     ask_button
        move.l  d4,-(sp)
        rom     ROM_GUIHIT                      ; (D5, D6 the point)
        move.l  (sp)+,d4
        tst.l   d0
        bne.s   .hit
        dbf     d7,.btn
        bra     none
.hit:   move.w  d7,d0
        bra.s   ask_answer

; Return saves, Esc cancels, D doesn't save
ask_keys:
        tst.l   d1
        bne     none
        moveq   #2,d0
        cmp.w   #KEY_RETURN,d2
        beq.s   ask_answer
        moveq   #1,d0
        cmp.w   #KEY_ESC,d2
        beq.s   ask_answer
        moveq   #0,d0
        cmp.w   #KEY_D,d2
        beq.s   ask_answer
        bra     none

; Answer D0: 0 don't save, 1 cancel, 2 save; then what was asked for
ask_answer:
        clr.w   asking
        cmp.w   #1,d0
        beq     redraw
        cmp.w   #2,d0
        bne.s   .then
        tst.b   keep                            ; saved first (without a file: the sheet, and
        beq     save_as                         ; what was asked for no more)
        bsr     save_keep
        tst.w   modified
        bne     redraw
.then:  clr.w   modified
        move.w  ask_then,d0
        cmp.w   #ASK_OPEN,d0
        beq     open_pend
        cmp.w   #ASK_NEW,d0
        bne.s   .close
        bsr     new_song
        bsr     make_title
        bra     redraw
.close: bsr     stop
        bsr     unmute
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts

; ── Pieces ──────────────────────────────────────────────────────────────────

; A0 copied to A1 (with its 0), at most PATH bytes
copy:   movem.l d0/a0-a1,-(sp)
        move.w  #PATH-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   -1(a1)
        movem.l (sp)+,d0/a0-a1
        rts

; A0 put at A1 (A1 after it, no 0 written)
append: move.l  a0,-(sp)
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
        subq.l  #1,a1
        move.l  (sp)+,a0
        rts

; D0 in decimal at A1, at least D1 digits (A1 after it)
decimal:
        movem.l d0-d2/a0,-(sp)
        and.l   #$FFFF,d0
        lea     num_buf+8,a0
        moveq   #0,d2
.dig:   divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,-(a0)
        clr.w   d0
        swap    d0
        addq.w  #1,d2
        tst.l   d0
        bne.s   .dig
.pad:   cmp.w   d1,d2
        bhs.s   .cp
        move.b  #'0',-(a0)
        addq.w  #1,d2
        bra.s   .pad
.cp:    subq.w  #1,d2
.c2:    move.b  (a0)+,(a1)+
        dbf     d2,.c2
        movem.l (sp)+,d0-d2/a0
        rts

; D0's two hex digits at A1 (A1 after them)
hex2:   move.l  a0,-(sp)
        move.l  a1,a0
        bsr     hex_at
        addq.l  #2,a1
        move.l  (sp)+,a0
        rts

; D0's two hex digits at A0
hex_at: movem.l d0-d1/a1,-(sp)
        lea     hex_digits,a1
        move.w  d0,d1
        lsr.w   #4,d1
        and.w   #$0F,d1
        move.b  (a1,d1.w),(a0)
        and.w   #$0F,d0
        move.b  (a1,d0.w),1(a0)
        movem.l (sp)+,d0-d1/a1
        rts

        include "../files.s"                    ; (first: its branches back are short ones)
        include "tracker_arrange.i"
        include "tracker_notes.i"
        include "tracker_curves.i"
        include "tracker_fx.i"
        include "tracker_make.i"

        data

; The controls: kind, x, y, width, height, id. A stepper is as wide as its widest text (Speed 31, Tempo 255,
; Oct 8, 32 ch, Pattern 255, Rows 256, Step 16: measured in the ROM's font) between its ends, each as wide
; as it is high, with a little room each side; the buttons as their labels
ctls:   dc.w    CT_BUTTON,8,5,40,20,ID_PLAY
        dc.w    CT_BUTTON,52,5,54,20,ID_PATTERN
        dc.w    CT_BUTTON,110,5,40,20,ID_STOP
        dc.w    CT_TOGGLE,154,5,38,20,ID_EDIT
        dc.w    CT_TOGGLE,196,5,46,20,ID_FOLLOW
        dc.w    CT_STEPPER,250,6,87,18,ID_SPEED
        dc.w    CT_STEPPER,341,6,96,18,ID_TEMPO
        dc.w    CT_STEPPER,441,6,70,18,ID_OCTAVE
        dc.w    CT_STEPPER,515,6,71,18,ID_CHANS
        dc.w    CT_STEPPER,8,28,172,18,ID_INST
        dc.w    CT_STEPPER,184,28,105,18,ID_PAT
        dc.w    CT_BUTTON,293,27,34,20,ID_INSPOS
        dc.w    CT_BUTTON,331,27,34,20,ID_DELPOS
        dc.w    CT_BUTTON,369,27,36,20,ID_NEWPAT
        dc.w    CT_STEPPER,409,28,90,18,ID_ROWS
        dc.w    CT_STEPPER,503,28,80,18,ID_STEP
        dc.w    -1

; The buttons' labels, by id
labels: dc.l    txt_b_play,txt_b_pattern,txt_b_stop,txt_b_edit,0,0,0,0,0
        dc.l    txt_b_ins,txt_b_del,txt_b_new,0,0,0,txt_b_follow

; Where each column of a cell starts, and how wide it is
col_x:  dc.w    0,24,30,42,48,60,66,72
col_w:  dc.w    18,6,6,6,6,6,6,6

; The instrument's pages: their parameters, how many
pages:  dc.l    ip_table
        dc.w    19,PG_PLAIN
        dc.l    ip_lfo1
        dc.w    7,PG_PLAIN
        dc.l    ip_lfo2
        dc.w    7,PG_PLAIN
        dc.l    ip_echo
        dc.w    4,PG_PLAIN
        dc.l    ip_env
        dc.w    5,PG_ENV
        dc.l    ip_panenv
        dc.w    4,PG_PANENV
        dc.l    ip_steps
        dc.w    7,PG_TABLE
        dc.l    ip_sample
        dc.w    3,PG_SAMPLE

; Its envelopes and table, as their pages show them
ip_env: dc.w    IP_ENV+IPE_ON,0,1,1,1,2
        dc.l    txt_ip_envelope,ch_envkind
        dc.w    IP_ENV+IPE_SUSTAIN,-1,IPE_MAX-1,1,1,4
        dc.l    txt_ip_sustain,txt_u_none
        dc.w    IP_ENV+IPE_LOOPSTART,-1,IPE_MAX-1,1,1,4
        dc.l    txt_ip_loopfrom,txt_u_none
        dc.w    IP_ENV+IPE_LOOPEND,-1,IPE_MAX-1,1,1,4
        dc.l    txt_ip_loopto,txt_u_none
        dc.w    IP_FADEOUT,0,20000,10,100,0
        dc.l    txt_ip_fadeout,txt_u_ms
ip_panenv:
        dc.w    IP_PANENV+IPE_ON,0,1,1,1,2
        dc.l    txt_ip_envelope,ch_pankind
        dc.w    IP_PANENV+IPE_SUSTAIN,-1,IPE_MAX-1,1,1,4
        dc.l    txt_ip_sustain,txt_u_none
        dc.w    IP_PANENV+IPE_LOOPSTART,-1,IPE_MAX-1,1,1,4
        dc.l    txt_ip_loopfrom,txt_u_none
        dc.w    IP_PANENV+IPE_LOOPEND,-1,IPE_MAX-1,1,1,4
        dc.l    txt_ip_loopto,txt_u_none
ip_sample:
        dc.w    IP_SNOTE,12,119,1,12,9
        dc.l    txt_ip_note,txt_u_none
        dc.w    IP_SLOOP,0,1000,1,10,1
        dc.l    txt_ip_loopfrom,txt_u_pc
        dc.w    IP_SLOOPEND,0,1000,1,10,10
        dc.l    txt_ip_loopto,txt_u_pc
ip_steps:
        dc.w    IP_TABLE,0,IPS_MAX,1,8,0
        dc.l    txt_ip_steps,txt_u_none
        dc.w    IP_TLOOP,-1,IPS_MAX-1,1,8,5
        dc.l    txt_ip_loopfrom,txt_u_none
        dc.w    TSEL,0,IPS_MAX-1,1,8,IPK_OWN
        dc.l    txt_ip_step,txt_u_none
        dc.w    IPS_WAVE,0,10,1,1,IPK_STEP|2
        dc.l    txt_ip_wave,ch_stepwaves
        dc.w    IPS_SEMI,-9600,9600,100,1200,IPK_STEP|6
        dc.l    txt_ip_semi,txt_u_none
        dc.w    IPS_WIDTH,0,99,1,10,IPK_STEP|7
        dc.l    txt_ip_width,txt_u_pc
        dc.w    IPS_OSC2,IPS_NOOSC2,9600,100,1200,IPK_STEP|8
        dc.l    txt_ip_osc2,txt_u_none

; Its LFOs and echo, as their pages show them
ip_lfo1:
        dc.w    IP_LFO1+IPL_TARGET,0,8,1,1,2
        dc.l    txt_ip_moves,ch_targets
        dc.w    IP_LFO1+IPL_SHAPE,0,5,1,1,2
        dc.l    txt_ip_wave,ch_shapes
        dc.w    IP_LFO1+IPL_DEPTH,-1200,1200,1,10,0
        dc.l    txt_ip_depth,txt_u_none
        dc.w    IP_LFO1+IPL_RATE,5,5000,10,100,3
        dc.l    txt_ip_rate,txt_u_hz
        dc.w    IP_LFO1+IPL_ROWS,0,64,1,4,0
        dc.l    txt_ip_rows,txt_u_none
        dc.w    IP_LFO1+IPL_DELAY,0,5000,10,100,0
        dc.l    txt_ip_delay,txt_u_ms
        dc.w    IP_LFO1+IPL_RESTART,0,1,1,1,2
        dc.l    txt_ip_restart,ch_noyes
ip_lfo2:
        dc.w    IP_LFO2+IPL_TARGET,0,8,1,1,2
        dc.l    txt_ip_moves,ch_targets
        dc.w    IP_LFO2+IPL_SHAPE,0,5,1,1,2
        dc.l    txt_ip_wave,ch_shapes
        dc.w    IP_LFO2+IPL_DEPTH,-1200,1200,1,10,0
        dc.l    txt_ip_depth,txt_u_none
        dc.w    IP_LFO2+IPL_RATE,5,5000,10,100,3
        dc.l    txt_ip_rate,txt_u_hz
        dc.w    IP_LFO2+IPL_ROWS,0,64,1,4,0
        dc.l    txt_ip_rows,txt_u_none
        dc.w    IP_LFO2+IPL_DELAY,0,5000,10,100,0
        dc.l    txt_ip_delay,txt_u_ms
        dc.w    IP_LFO2+IPL_RESTART,0,1,1,1,2
        dc.l    txt_ip_restart,ch_noyes
ip_echo:
        dc.w    IP_ECHOMIX,0,100,1,10,0
        dc.l    txt_ip_mix,txt_u_pc
        dc.w    IP_ECHOTIME,10,2000,10,100,0
        dc.l    txt_ip_time,txt_u_ms
        dc.w    IP_ECHOFB,0,90,1,10,0
        dc.l    txt_ip_feedback,txt_u_pc
        dc.w    IP_ECHOROWS,0,16,1,4,0
        dc.l    txt_ip_rows,txt_u_none

; The instrument's sound, as its first page shows it: place, least, most, a step, with Shift,
; kind, label, unit (or choices)
ip_table:
        dc.w    IP_WAVE,0,10,1,1,2              ; the sound
        dc.l    txt_ip_wave,ch_waves
        dc.w    IP_VOLUME,0,100,1,10,0
        dc.l    txt_ip_volume,txt_u_pc
        dc.w    IP_WIDTH,1,99,1,10,0
        dc.l    txt_ip_width,txt_u_pc
        dc.w    IP_PWM,0,49,1,10,0
        dc.l    txt_ip_pwm,txt_u_pc
        dc.w    IP_PWMRATE,0,200,1,10,1
        dc.l    txt_ip_pwmrate,txt_u_hz
        dc.w    IP_PAN,-100,100,1,10,0
        dc.l    txt_ip_pan,txt_u_none
        dc.w    IP_VIBRATO,0,200,1,10,0
        dc.l    txt_ip_vibrato,txt_u_c
        dc.w    IP_ATTACK,1,5000,10,100,0       ; its envelope and filter
        dc.l    txt_ip_attack,txt_u_ms
        dc.w    IP_DECAY,1,5000,10,100,0
        dc.l    txt_ip_decay,txt_u_ms
        dc.w    IP_SUSTAIN,0,100,1,10,0
        dc.l    txt_ip_sustain,txt_u_pc
        dc.w    IP_RELEASE,1,5000,10,100,0
        dc.l    txt_ip_release,txt_u_ms
        dc.w    IP_FILTER,0,3,1,1,2
        dc.l    txt_ip_filter,ch_filters
        dc.w    IP_CUTOFF,20,18000,50,500,0
        dc.l    txt_ip_cutoff,txt_u_hz
        dc.w    IP_RESONANCE,0,100,1,10,0
        dc.l    txt_ip_reso,txt_u_pc
        dc.w    IP_VIBRATE,0,300,1,10,1         ; the vibrato's rate, the second oscillator
        dc.l    txt_ip_vibrate,txt_u_hz
        dc.w    IP_OSC2,0,6,1,1,2
        dc.l    txt_ip_osc2,ch_osc2
        dc.w    IP_SEMI,-24,24,1,12,0
        dc.l    txt_ip_semi,txt_u_none
        dc.w    IP_DETUNE,-100,100,1,10,0
        dc.l    txt_ip_detune,txt_u_c
        dc.w    IP_MIX,0,100,1,10,0
        dc.l    txt_ip_mix,txt_u_pc

menu:   dc.l    txt_menu
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_PLAY
        dc.l    txt_m_play
        dc.w    M_PLAYPAT
        dc.l    txt_m_playpat
        dc.w    M_PLAYCUR
        dc.l    txt_m_playcur
        dc.w    M_STOP
        dc.l    txt_m_stop
mi_edit:
        dc.w    M_EDIT                          ; (MENU_CHECKED while on: ticks)
        dc.l    txt_m_edit
mi_follow:
        dc.w    M_FOLLOW
        dc.l    txt_m_follow
        dc.w    0
        dc.l    0
        dc.w    M_LINE
        dc.l    txt_m_line
        dc.w    M_DRUMS
        dc.l    txt_m_drums
mi_arr: dc.w    M_ARRANGE
        dc.l    txt_m_arrange
        dc.w    M_FX
        dc.l    txt_m_fx
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB                        ; (all of them in one menu are more than the screen has room for)
        dc.l    menu_pos
        dc.w    MENU_SUB
        dc.l    menu_rows
        dc.w    MENU_SUB
        dc.l    menu_roll
        dc.w    MENU_SUB
        dc.l    menu_insts
        dc.w    -1
menu_pos:
        dc.l    txt_m_positions
        dc.w    M_INSPOS
        dc.l    txt_m_inspos
        dc.w    M_DELPOS
        dc.l    txt_m_delpos
        dc.w    M_NEWPAT
        dc.l    txt_m_newpat
        dc.w    M_CLONE
        dc.l    txt_m_clone
        dc.w    M_OWN
        dc.l    txt_m_own
mi_loop:
        dc.w    M_LOOP
        dc.l    txt_m_loop
        dc.w    -1
menu_rows:
        dc.l    txt_m_rows
        dc.w    M_UP
        dc.l    txt_m_up
        dc.w    M_DOWN
        dc.l    txt_m_down
        dc.w    M_INSROW
        dc.l    txt_m_insrow
        dc.w    M_DELROW
        dc.l    txt_m_delrow
        dc.w    -1
menu_roll:
        dc.l    txt_m_roll
        dc.w    M_DOUBLE
        dc.l    txt_m_double
        dc.w    M_INTIME
        dc.l    txt_m_intime
mi_grids:
        dc.w    M_GRID+2
        dc.l    txt_m_grid2
        dc.w    M_GRID+3
        dc.l    txt_m_grid3
        dc.w    M_GRID+4
        dc.l    txt_m_grid4
        dc.w    M_GRID+6
        dc.l    txt_m_grid6
        dc.w    M_GRID+8
        dc.l    txt_m_grid8
mi_curves:
        dc.w    M_CURVES
        dc.l    txt_m_curves
        dc.w    M_SMOOTH
        dc.l    txt_m_smooth
        dc.w    -1
menu_insts:
        dc.l    txt_m_insts
        dc.w    M_INSTVIEW
        dc.l    txt_m_instview
        dc.w    M_NEWINST
        dc.l    txt_m_newinst
        dc.w    M_TAKEINST
        dc.l    txt_m_takeinst
        dc.w    -1

; The piano's keys (by key code): the semitone from the octave chosen, plus 1 (0: not one)
piano:  dc.b    0,0,0,0                         ; $00 – $03
        dc.b    0,8,5,4,17,0,7,9,25,11,0,14     ; A B C D E F G H I J K L
        dc.b    12,10,27,29,13,18,2,20,24,6,15,3,22,1  ; M N O P Q R S T U V W X Y Z
        dc.b    0,14,16,0,19,21,23,0,26,28      ; 1 – 0
        dc.b    0,0,0,0,0,0,0,0,0,0,0,0,0,0     ; $28 – $35
        dc.b    13,15                           ; , and .
        dcb.b   72,0
; Hex digits (by key code), plus 1
hex_keys:
        dc.b    0,0,0,0
        dc.b    11,12,13,14,15,16               ; A – F
        dcb.b   20,0                            ; G – Z
        dc.b    2,3,4,5,6,7,8,9,10,1            ; 1 – 0
        dcb.b   49,0                            ; $28 – $58
        dc.b    2,3,4,5,6,7,8,9,10,1            ; the keypad's 1 – 0
        dcb.b   30,0
; The effect's letter (by key code), or 0
fx_keys:
        dc.b    0,0,0,0
        dc.b    "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        dc.b    "1234567890"
        dcb.b   49,0
        dc.b    "1234567890"
        dcb.b   30,0

note_names:     dc.b    "C-C#D-D#E-F-F#G-G#A-A#B-"
hex_digits:     dc.b    "0123456789ABCDEF"
kinds:          dc.b    ".amostrk",0,0
kinds_open:     dc.b    ".amostrk",0,".mod",0,".xm",0,0
ext_song:       dc.b    ".amostrk",0
ext_mod:        dc.b    ".mod",0
ext_xm:         dc.b    ".xm",0
empty:          dc.b    0
txt_tracker:    dc.b    "Tracker",0
txt_star:       dc.b    " *",0
txt_untitled:   dc.b    "/untitled",0
txt_newname:    dc.b    "/untitled.amostrk",0
txt_saveas:     dc.b    "Save the song as",0
txt_opensong:   dc.b    "Open a song",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "Could not be saved",0
txt_notsong:    dc.b    "Not a song the tracker can read (.amostrk, .mod, .xm)",0
txt_cantplay:   dc.b    "Cannot be played here",0
txt_copied:     dc.b    "Copied",0
txt_noinst:     dc.b    "No instruments",0
txt_editing:    dc.b    "EDIT",0
txt_playing:    dc.b    "PLAY",0
txt_s_pos:      dc.b    "Position ",0
txt_s_of:       dc.b    " of ",0
txt_s_row:      dc.b    "   Row ",0
txt_s_chan:     dc.b    "   Channel ",0
txt_s_plays:    dc.b    ", pattern ",0
txt_s_own:      dc.b    " of its own",0
txt_l_speed:    dc.b    "Speed ",0
txt_l_tempo:    dc.b    "Tempo ",0
txt_l_octave:   dc.b    "Oct ",0
txt_l_rows:     dc.b    "Rows ",0
txt_l_step:     dc.b    "Step ",0
txt_l_ch:       dc.b    " ch",0
txt_l_pattern:  dc.b    "Pattern ",0
txt_b_play:     dc.b    "Play",0
txt_b_pattern:  dc.b    "Pattern",0
txt_b_stop:     dc.b    "Stop",0
txt_b_edit:     dc.b    "Edit",0
txt_b_follow:   dc.b    "Follow",0
txt_b_ins:      dc.b    "Ins",0
txt_b_del:      dc.b    "Del",0
txt_b_new:      dc.b    "New",0
txt_ask:        dc.b    "Save the changes to the song?",0
txt_save:       dc.b    "Save",0
txt_cancel:     dc.b    "Cancel",0
txt_dontsave:   dc.b    "Don't Save",0
txt_menu:       dc.b    "Song",0
txt_m_positions: dc.b   "Positions",0
txt_m_rows:     dc.b    "Notes and Rows",0
txt_m_insts:    dc.b    "Instruments",0
txt_m_roll:     dc.b    "The Piano Roll",0
txt_m_double:   dc.b    "Duplicate the Notes",9,"Cmd+D",0
txt_m_intime:   dc.b    "Quantise the Notes",9,"Cmd+U",0
txt_m_grid2:    dc.b    "  to Every 2nd Row",0
txt_m_grid3:    dc.b    "  to Every 3rd Row",0
txt_m_grid4:    dc.b    "  to Every 4th Row (the Beats)",0
txt_m_grid6:    dc.b    "  to Every 6th Row",0
txt_m_grid8:    dc.b    "  to Every 8th Row",0
txt_m_curves:   dc.b    "Curves",9,"Cmd+K",0
txt_m_smooth:   dc.b    "Smooth the Curve Shown",0
txt_m_new:      dc.b    "New Song",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Alt+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Alt+S",0
txt_m_play:     dc.b    "Play the Song",9,"Return",0
txt_m_playpat:  dc.b    "Play the Pattern",9,"F6",0
txt_m_playcur:  dc.b    "Play from the Cursor",9,"F7",0
txt_m_stop:     dc.b    "Stop",9,"Esc",0
txt_m_edit:     dc.b    "Edit",9,"Space",0
txt_m_follow:   dc.b    "Follow the Song",9,"F4",0
txt_m_arrange:  dc.b    "Arrange",9,"F9",0
txt_m_fx:       dc.b    "Effects...",0
txt_m_inspos:   dc.b    "Insert a Position",0
txt_m_delpos:   dc.b    "Delete the Position",0
txt_m_newpat:   dc.b    "New Pattern",0
txt_m_clone:    dc.b    "Copy the Pattern as New",0
txt_m_own:      dc.b    "One of the Channel's Own",9,"Alt+N",0
txt_m_loop:     dc.b    "Loop the Position",9,"Cmd+L",0
txt_m_up:       dc.b    "Transpose Up",9,"Cmd+Up",0
txt_m_down:     dc.b    "Transpose Down",9,"Cmd+Down",0
txt_m_insrow:   dc.b    "Insert a Row",9,"Cmd+I",0
txt_m_delrow:   dc.b    "Delete the Row",9,"Cmd+Backspace",0
txt_m_instview: dc.b    "The Instrument",9,"F3",0
txt_m_newinst:  dc.b    "New Instrument",0
txt_m_takeinst: dc.b    "Take the Instruments From",0
txt_takefrom:   dc.b    "Take the instruments of",0
txt_taken:      dc.b    "The instruments taken",0
txt_muted:      dc.b    " muted",0
txt_cantchange: dc.b    "Could not be changed",0
txt_newinst:    dc.b    "New Instrument",0
txt_noinsts:    dc.b    "No instruments yet: New Instrument makes one, or the Song menu's",0
txt_noinsts2:   dc.b    "Take the Instruments From takes another song's.",0
txt_ip_wave:    dc.b    "Wave",0
txt_ip_volume:  dc.b    "Volume",0
txt_ip_width:   dc.b    "Width",0
txt_ip_pwm:     dc.b    "PWM",0
txt_ip_pwmrate: dc.b    "PWM rate",0
txt_ip_attack:  dc.b    "Attack",0
txt_ip_decay:   dc.b    "Decay",0
txt_ip_sustain: dc.b    "Sustain",0
txt_ip_release: dc.b    "Release",0
txt_ip_pan:     dc.b    "Pan",0
txt_ip_filter:  dc.b    "Filter",0
txt_ip_cutoff:  dc.b    "Cutoff",0
txt_ip_reso:    dc.b    "Reso",0
txt_ip_vibrato: dc.b    "Vibrato",0
txt_ip_vibrate: dc.b    "Vib rate",0
txt_ip_osc2:    dc.b    "Osc 2",0
txt_ip_semi:    dc.b    "Semi",0
txt_ip_detune:  dc.b    "Detune",0
txt_ip_mix:     dc.b    "Mix",0
txt_u_pc:       dc.b    " %",0
txt_u_hz:       dc.b    " Hz",0
txt_u_ms:       dc.b    " ms",0
txt_u_c:        dc.b    " c",0
txt_u_none:     dc.b    0
ch_waves:       dc.b    "Pulse",0,"Square",0,"Triangle",0,"Sawtooth",0,"Sine",0,"Noise",0,"Sample",0
                dc.b    "PulseSaw",0,"PulseTri",0,"SawTri",0,"PulseSawTri",0
ch_filters:     dc.b    "Off",0,"Low",0,"High",0,"Band",0
ch_osc2:        dc.b    "Off",0,"Pulse",0,"Square",0,"Triangle",0,"Sawtooth",0,"Sine",0,"Noise",0
ch_targets:     dc.b    "Off",0,"Pitch",0,"Volume",0,"Cutoff",0,"Resonance",0,"Pulse width",0
                dc.b    "Osc 2 pitch",0,"Osc 2 mix",0,"Pan",0
ch_shapes:      dc.b    "Sine",0,"Triangle",0,"Square",0,"Saw up",0,"Saw down",0,"Random",0
ch_noyes:       dc.b    "No",0,"Yes",0
txt_pages:      dc.b    "Sound",0,"LFO 1",0,"LFO 2",0,"Echo",0,"Env",0,"Pan",0,"Table",0,"Sample",0,0
txt_ip_note:    dc.b    "Note",0
txt_once:       dc.b    "Once",0
txt_choose:     dc.b    "Choose...",0
txt_choosesample: dc.b  "Choose a sample (WAV)",0
txt_nosample:   dc.b    "No sample: Choose... takes a WAV file from the drive",0
txt_notfound:   dc.b    "Not found: ",0
txt_seconds:    dc.b    " s, ",0
txt_hz:         dc.b    " Hz",0
txt_comma:      dc.b    ", ",0
txt_hint_smp1:  dc.b    "Drag in the waves: where",0
txt_hint_smp2:  dc.b    "its loop starts and ends",0
kinds_wav:      dc.b    ".wav",0,0
ch_envkind:     dc.b    "ADSR",0,"Points",0
ch_pankind:     dc.b    "Off",0,"Points",0
ch_stepwaves:   dc.b    "Same",0,"Pulse",0,"Square",0,"Triangle",0,"Sawtooth",0,"Sine",0,"Noise",0
                dc.b    "PulseSaw",0,"PulseTri",0,"SawTri",0,"PulseSawTri",0
txt_ip_envelope: dc.b   "Envelope",0
txt_ip_loopfrom: dc.b   "Loop from",0
txt_ip_loopto:  dc.b    "Loop to",0
txt_ip_fadeout: dc.b    "Fade out",0
txt_ip_steps:   dc.b    "Steps",0
txt_ip_step:    dc.b    "Step",0
txt_off:        dc.b    "Off",0
txt_stay:       dc.b    "Stay",0
txt_same:       dc.b    "Same",0
txt_dash:       dc.b    "-",0
txt_s:          dc.b    "S",0
txt_l:          dc.b    "L",0
txt_r:          dc.b    "R",0
txt_point:      dc.b    "Point ",0
txt_attick:     dc.b    ": tick ",0
txt_atlevel:    dc.b    ", level ",0
txt_points:     dc.b    " points, the last at tick ",0
txt_ticks:      dc.b    0
txt_envoff:     dc.b    "ADSR: the Sound page's Attack, Decay, Sustain, Release",0
txt_panoff:     dc.b    "Off: the pan stays where the Sound page puts it",0
txt_hint_env1:  dc.b    "Click: a new point, to drag",0
txt_hint_env2:  dc.b    "Alt+click, Backspace: away",0
txt_hint_tab1:  dc.b    "One step a tick. Insert,",0
txt_hint_tab2:  dc.b    "Backspace; Page Up, Down",0
txt_stephead:   dc.b    "    Wave        Semi    Width Osc 2",0
txt_nosteps:    dc.b    "No steps: Steps or Insert makes one",0
txt_new:        dc.b    "New",0
txt_ip_moves:   dc.b    "Moves",0
txt_ip_depth:   dc.b    "Depth",0
txt_ip_rate:    dc.b    "Rate",0
txt_ip_rows:    dc.b    "Rows",0
txt_ip_delay:   dc.b    "Delay",0
txt_ip_restart: dc.b    "Restart",0
txt_ip_time:    dc.b    "Time",0
txt_ip_feedback: dc.b   "Feedback",0
        even
icon_pic:       incbin  "tracker_icon.bin"

        bss

keep:       ds.b    APP_KEEPSIZE                ; what NovaOS keeps: its file's path first
title:      ds.b    PATH
pend:       ds.b    PATH                        ; a song to open, after the question
suggest:    ds.b    PATH+16                     ; a module's name as a tracker song
lbl_buf:    ds.b    96
num_buf:    ds.b    8
cell_txt:   ds.b    8
iblock:     ds.b    IP_SIZE+2                   ; the instrument's parameters (HOST_TRACKINSTGET),
                                                ;   then the table's step chosen (TSEL)
name_buf:   ds.b    NAME_MAX+1                  ; its name as it is typed
utf_buf:    ds.b    8
        even
image:      ds.l    1                           ; the song (in room) …
song:       ds.l    1                           ; … what is heard …
undo:       ds.l    1                           ; … the edits kept …
clip:       ds.l    1                           ; … and the clipboard
msg:        ds.l    1                           ; a message in the status line, or 0
no_cell:    ds.l    2                           ; the cell of a row its channel's own pattern has not
last_cell:  ds.l    1                           ; the cell edited last (its typing undone at once)
last_order: ds.w    1                           ; what of the order list was stepped last (the same)
dc_from:    ds.w    1                           ; a clip dragged: the position and the channel it is at …
dc_chan:    ds.w    1
dc_pos:     ds.w    1                           ; … those it would go to …
dc_lane:    ds.w    1
dc_copy:    ds.w    1                           ; … a copy of it …
dc_held:    ds.w    1                           ; … the frames until it is let go, …
dc_wait:    ds.w    1                           ; … and until the page is scrolled on
mute:       ds.l    1                           ; the channels not heard (bit n: channel n)
win_w:      ds.w    1
win_h:      ds.w    1
pos:        ds.w    1                           ; the cursor: the position, its row, channel, column
row:        ds.w    1
chan:       ds.w    1
col:        ds.w    1
top_row:    ds.w    1                           ; the first row shown, channel, position
left_ch:    ds.w    1
ord_top:    ds.w    1
shown_rows: ds.w    1
shown_chans: ds.w   1
shown_ord:  ds.w    1
octave:     ds.w    1
step:       ds.w    1
inst:       ds.w    1
edit:       ds.w    1                           ; editing (notes typed go in)
follow:     ds.w    1                           ; the cursor going with the song as it plays
modified:   ds.w    1
sel_on:     ds.w    1                           ; a block: from sel_row, sel_chan to the cursor
sel_row:    ds.w    1
sel_chan:   ds.w    1
dragging:   ds.w    1
clip_rows:  ds.w    1
clip_chans: ds.w    1
upos:       ds.w    1                           ; the edits kept: the next one's place …
ucount:     ds.w    1                           ; … how many can be undone …
rcount:     ds.w    1                           ; … and redone
playing:    ds.w    1                           ; PL_…, 0 nothing
playpos:    ds.w    1                           ; where it is heard
playrow:    ds.w    1
playpat:    ds.w    1                           ; the position playing alone (PL_PATTERN)
relive:     ds.w    1                           ; changed while it plays: 1 a pattern's cells, 2 more
view:       ds.w    1                           ; 1: the instrument's page, 2: the arrangement (VIEW_ARR)
righted:    ds.w    1                           ; the right button was the one pressed
ar_lanes:   ds.w    1                           ; the arrangement: lanes shown, the first one's channel …
ar_top:     ds.w    1
ar_places:  ds.w    1                           ; … positions shown, the first …
ar_left:    ds.w    1
ar_ry:      ds.w    1                           ; … the roll's y, its keys, its pattern's rows, a row's width …
ar_keys:    ds.w    1
ar_rows:    ds.w    1
ar_rw:      ds.w    1
rl_high:    ds.w    1                           ; … and the highest note shown
rl_grab:    ds.w    1                           ; a note dragged: the row it was taken at …
rl_kept:    ds.w    1                           ; … the pattern kept to be undone …
rl_lifts:   ds.w    1                           ; … it was there before (rl_start to rl_to) …
rl_start:   ds.w    1
rl_to:      ds.w    1
rl_from:    ds.w    1                           ; … its row, length, note, instrument and volume now
rl_len:     ds.w    1
rl_note:    ds.w    1
rl_inst:    ds.w    1
rl_note0:   ds.w    1                           ; … (what they were)
rl_len0:    ds.w    1
rl_set:     ds.w    1                           ; the notes handled (rl_notes) are the ones chosen …
rl_n:       ds.w    1                           ; … so many …
rl_by:      ds.w    1                           ; … and go so many rows on, semitones up and rows longer …
rl_up:      ds.w    1
rl_more:    ds.w    1
rl_stay:    ds.w    1                           ; (… they are on their own rows)
rl_by0:     ds.w    1                           ; … as far as they have room for (these four in a row)
rl_by1:     ds.w    1
rl_up0:     ds.w    1
rl_up1:     ds.w    1
rl_nudge:   ds.w    1                           ; the last change was an arrow's: the next is the same step to undo
rl_lost:    ds.w    1                           ; a note's effect had no room
rl_edges:   ds.w    1                           ; the notes chosen are drawn with an edge
rl_nclip:   ds.w    1                           ; the notes copied (rl_clip)
np_fx1:     ds.w    1                           ; the effects of the note put
np_fx2:     ds.w    1
bd_row:     ds.w    1                           ; a band: from this row and note …
bd_note:    ds.w    1
bd_row2:    ds.w    1                           ; … to these
bd_note2:   ds.w    1
lp_npos:    ds.w    1                           ; the loop: how many positions there were when it was made …
lp_first:   ds.w    1                           ; … its first position and row, as it plays …
lp_row:     ds.w    1
lp_x:       ds.w    1                           ; … being made: where it was pressed, from what, begun, by rows
lp_from:    ds.w    1
lp_on:      ds.w    1
lp_fine:    ds.w    1
cu_mode:    ds.w    1                           ; the curves under the roll: 0 shown if there is room, 1 not, 2 asked for
cu_y:       ds.w    1                           ; … where they are (0 not shown)
cu_only:    ds.w    1                           ; … the one shown alone, from 1 (0: all of them)
cu_kept:    ds.w    1                           ; one being drawn: the pattern is kept to be undone …
cu_straight: ds.w   1                           ; … as a straight line …
cu_wipe:    ds.w    1                           ; … or its values are taken away …
cu_from:    ds.w    1                           ; … from this row and value on, now at this value
cu_fromval: ds.w    1
cu_now:     ds.w    1
cu_dry:     ds.w    1                           ; only counted, nothing set
cu_r0:      ds.w    1                           ; a line's first row, and its values
cu_v0:      ds.w    1
cu_v1:      ds.w    1
cu_lastrow: ds.w    1                           ; the value set last: its row, itself, its kind (and its clip, cu_lastfor)
cu_lastval: ds.w    1
cu_lastkind: ds.w   1
cu_inst:    ds.w    1                           ; a curve being shown: the channel's instrument, the last value's row and itself
cu_open:    ds.w    1
cu_openval: ds.w    1
rq_grid:    ds.w    1                           ; the notes are put on every so many rows (0: none chosen yet)
rq_all:     ds.w    1                           ; … all of the clip's, none was chosen …
rq_off:     ds.w    1                           ; … and so many were beside them
ac_x:       ds.w    1                           ; a clip being drawn: where, its channel, rows and notes
ac_y:       ds.w    1
ac_chan:    ds.w    1
ac_lane:    ds.w    1
ac_rows:    ds.w    1
ac_has:     ds.w    1                           ; (… and as many of them as its own pattern has)
ac_low:     ds.w    1
ac_span:    ds.w    1
fx_top:     ds.w    1                           ; the effects' window: its first line shown
fx_w:       ds.w    1                           ; … its size, and the lines shown
fx_h:       ds.w    1
fx_lines_now: ds.w  1
fx_grab:    ds.w    1                           ; where on its scroll bar's thumb it is held (−1 not)
        even
rl_for:     ds.l    1                           ; the clip the roll's keys were chosen for
rl_was:     ds.l    512                         ; the clip's column as it was before the drag
rl_on:      ds.b    256                         ; the notes chosen, by the rows they start on …
rl_on0:     ds.b    256                         ; … and as they were before a band
rl_notes:   ds.b    256*NT_SIZE                 ; notes being handled …
rl_clip:    ds.b    256*NT_SIZE                 ; … and copied (NT_…)
rl_says:    ds.b    72
cu_lastfor: ds.l    1
cu_was:     ds.w    256                         ; the values of a clip's rows
cu_says:    ds.b    32
rq_open:    ds.b    256                         ; which rows' notes sound till the next one
rq_to:      ds.w    256                         ; which note goes to a row (its number in rl_notes, from 1)
rq_new:     ds.w    256                         ; the rows they go to
ip_sel:     ds.w    1                           ; its parameter chosen
iblock_for: ds.w    1                           ; the instrument whose parameters iblock has (0 none)
naming:     ds.w    1                           ; its name being typed
        even
name_cur:   ds.l    1                           ; its cursor: before its letter name_cur (−1 its end)
ip_page:    ds.w    1                           ; the instrument's page shown
env_pt:     ds.w    1                           ; an envelope's point chosen (−1 none)
st_top:     ds.w    1                           ; the table's first step shown
held:       ds.w    1                           ; the keys held at a press
smark:      ds.w    1                           ; the sample's loop end being dragged: 0 start, 1 end
gr_w:       ds.w    1                           ; the graph's (or the steps' list's) size
gr_h:       ds.w    1
gr_span:    ds.l    1                           ; the ticks across the graph
cv_addr:    ds.l    1                           ; the canvas, to draw lines on: its pixels …
cv_stride:  ds.l    1                           ; … its bytes a line …
cv_w:       ds.l    1                           ; … and its size
cv_h:       ds.l    1
asking:     ds.w    1
ask_then:   ds.w    1
        even
room:       ds.b    16                          ; (APP_MEMORY follows)
