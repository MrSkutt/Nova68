; Sound Effects: NovaOS's sound effect workshop, an app (see the manual's Apps and Sound effects).
;
; It makes and changes the effects of a sound bank, the same banks as the editor's workshop (Music →
; Sound Effects) makes: an .amostrk whose instruments are the effects, which a Basic program plays
; with TRACK SFX LOAD "sfx.amostrk" and TRACK SFX "Coin", "C-4". The host reads a bank into an image
; of the effects' numbers (HOST_SFXREAD, BNK_… in nova68.i), makes new numbers of a kind as the
; editor's workshop does (HOST_SFXMAKE), an effect's sound as an .n68s the ROM's player plays
; (HOST_SFXSOUND), and writes the bank back (HOST_SFXWRITE): an effect not changed stays as the file
; had it, so an instrument made in a tracker is kept as it is.
;
; Its window: the bank's effects at the left; at the top the kinds (Coin, Laser, Explosion, Power-up,
; Hit, Jump, Blip, Random: the one chosen made anew of that kind, each press another), the waves,
; Mutate (it changed a little) and Undo; under them a slider for each of its numbers (the pitch's,
; how long it sounds, its filter, its volume and echo); then Play, New, Copy and Delete, its name,
; and the lines a Basic program plays it with. It is played when it is made or a slider let go.
; Keys: Space plays it, Up and Down choose, 1–8 the kinds, M mutates; Cmd+Z undoes, Cmd+N a new
; bank, Cmd+O opens one, Cmd+S saves it (Shift: as). A bank dropped on its window opens.
;
; Build:  rmac -p -m68040 -i../../../sdk -o sfx.app sfx.s

        include "nova68.i"

W               equ     624                     ; its contents' size
H               equ     320                     ; (the two lines of Basic clear of the status line)
PATH            equ     192
SONG_MAX        equ     $40000                  ; an effect played, as an .n68s
UNDO_N          equ     24                      ; steps undone
UNDO_SLOT       equ     (EFX_SIZE+4)             ; each: the effect's number, its block
NAME_MAX        equ     32                      ; a name's bytes, its 0 too (EFX_NAME's)
KINDS           equ     8
LIST_X          equ     6                       ; the effects
LIST_Y          equ     6
LIST_W          equ     122
ROW_H           equ     15
STATUS_H        equ     16
CURVE_H         equ     70                      ; under them its curve: its pitch and its volume
CURVE_Y         equ     (H-STATUS_H-6-CURVE_H)
ROWS            equ     ((CURVE_Y-8-LIST_Y)/ROW_H)
AREA_X          equ     136                     ; the rest, at the right of them
KIND_Y          equ     6                       ; the kinds …
KIND_W          equ     56
KIND_H          equ     22
KIND_STEP       equ     60
WAVE_Y          equ     34                      ; … the waves …
WAVE_W          equ     61                      ; (Sawtooth has room, in Phosphor's letters too; Undo
WAVE_H          equ     20                      ; ends where Random does)
MUT_X           equ     (AREA_X+(6*WAVE_W)+8)   ; … Mutate and Undo …
MUT_W           equ     54
UNDO_X          equ     (MUT_X+MUT_W+4)
UNDO_W          equ     44
SL_Y            equ     66                      ; … the sliders: two columns of nine …
SL_STEP         equ     19
COL_W           equ     240
LABEL_W         equ     76                      ; (in the ROM's letters: measure gives a look's wider
SLIDER_W        equ     84                      ; ones their room, and the slider what is left)
SLIDER_MIN      equ     40
VALUE_W         equ     (COL_W-LABEL_W-SLIDER_W-8)
BTN_Y           equ     242                     ; … the buttons …
BTN_H           equ     22
PLAY_X          equ     AREA_X
PLAY_W          equ     64
NEW_X           equ     (PLAY_X+PLAY_W+6)
NEW_W           equ     52
COPY_X          equ     (NEW_X+NEW_W+6)
COPY_W          equ     52
DEL_X           equ     (COPY_X+COPY_W+6)
DEL_W           equ     60
NAME_X          equ     (DEL_X+DEL_W+14)        ; … its name …
FIELD_X         equ     (NAME_X+40)
FIELD_W         equ     (W-FIELD_X-8)
HINT_Y          equ     272                     ; … and the Basic that plays it
P_VOLUME        equ     0                       ; its numbers, as EFX_VOLUME … has them
P_WIDTH         equ     1
P_REPEAT        equ     7
P_CUTOFF        equ     13

M_NEW           equ     1                       ; its menu
M_OPEN          equ     2
M_SAVE          equ     3
M_SAVEAS        equ     4
M_NEWFX         equ     5
M_COPYFX        equ     6
M_DELFX         equ     7
M_MUTATE        equ     8
M_UNDO          equ     9
M_PLAY          equ     10
M_SAVEINST      equ     11

B_OPEN          equ     1                       ; what the file sheet is for
B_SAVE          equ     2
B_INST          equ     3

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12
C_ACCENT        equ     9
C_ACCENTLIGHT   equ     10
C_BUTTON        equ     17

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    BNK_SIZE+SONG_MAX+(UNDO_N*UNDO_SLOT)  ; after its BSS
        dc.l    0                               ; (banks are opened from it, or dropped on it)
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPK_MUSIC

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_KEY,d0
        beq     key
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
redraw: bsr     make_title
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a bank, closed ────────────────────────────────────────────

; Opened: its memory shared out, a new bank; started again (D1 = 1), the bank it had back
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,bank
        add.l   #BNK_SIZE,a0
        move.l  a0,song
        add.l   #SONG_MAX,a0
        move.l  a0,undo_mem
        clr.w   dragging
        clr.w   field_on
        clr.w   after_save
        clr.l   HOST+HOST_ARG0                  ; the chance's start: the time
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        add.l   #$5F3759DF,d0
        move.l  d0,seed
        bsr     new_bank
        tst.l   d7
        beq.s   .new
        tst.b   keep                            ; (started again: the bank it had)
        beq.s   .new
        lea     keep,a0
        bsr     open_bank
.new:   move.l  #txt_hello,msg
        bra     none

; A file given: a bank opened (not over changes not saved)
file:   tst.w   modified
        bne.s   .busy
        move.l  d1,a0
        bsr     open_bank
        bne     redraw
        bsr     play
        bra     redraw
.busy:  move.l  #txt_savefirst,msg
        bsr     beep
        bra     redraw

; Closing: changed and not saved, asked first
close:  tst.w   modified
        beq     none
        lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        lea     title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Save, 2 Don't Save, 3 Cancel
        cmp.l   #2,d0
        beq     none
        cmp.l   #1,d0
        bne.s   .stay
        tst.b   bank_path                       ; saved, then closed
        beq.s   .sheet
        lea     bank_path,a0
        bsr     save_bank
        bne.s   .stay
        bra     none
.sheet: move.w  #1,after_save
        bsr     ask_save_as
.stay:  moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: a bank with a file saved, the file kept to open again
leave:  tst.w   modified
        beq.s   .kept
        tst.b   bank_path
        beq.s   .kept
        lea     bank_path,a0
        bsr     save_bank
.kept:  lea     bank_path,a0
        lea     keep,a1
        bsr     copy
        bra     none

; ── The bank ────────────────────────────────────────────────────────────────

; A new bank, a coin in it, no file
new_bank:
        move.l  a0,-(sp)
        lea     txt_nothing,a0
        bsr     read_bank
        clr.b   bank_path
        move.l  (sp)+,a0
        rts

; The bank A0 (a path from the drive's top) opened → Z set if it was
open_bank:
        movem.l a0-a1,-(sp)
        move.l  a0,-(sp)
        bsr     read_bank
        move.l  (sp)+,a0
        bne.s   .no
        lea     bank_path,a1
        bsr     copy
        movem.l (sp)+,a0-a1
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    movem.l (sp)+,a0-a1
        rts

; The bank A0 ("": a new one) read by the host into the image, the first effect chosen → Z set if it
; was (else msg says why, and a new bank there)
read_bank:
        movem.l d0/a0,-(sp)
        move.l  a0,HOST+HOST_ARG0
        move.l  bank,HOST+HOST_ARG1
        move.l  #BNK_SIZE,HOST+HOST_ARG2
        move.l  #HOST_SFXREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        move.l  #txt_notbank,msg
        cmp.l   #BNK_REST,d0
        blt.s   .no
        move.l  #txt_toolarge,msg
        cmp.l   #BNK_SIZE,d0
        bhi.s   .new
        clr.l   msg
        bsr     fresh
        movem.l (sp)+,d0/a0
        cmp.w   d0,d0                           ; (Z set)
        rts
.new:   lea     txt_nothing,a0                  ; (read in part: a new bank instead)
        bsr     read_bank
.no:    bsr     beep
        movem.l (sp)+,d0/a0
        moveq   #1,d0                           ; (Z clear)
        rts

; A bank just read: its first effect chosen, nothing to undo, no changes
fresh:  move.w  #-1,chosen
        bsr     count
        tst.w   d0
        beq.s   .none
        clr.w   chosen
.none:  clr.w   top
        clr.w   ucount
        clr.w   ubase
        clr.w   modified
        clr.w   field_on
        clr.w   dragging
        rts

; The bank saved as the file A0 (from the drive's top), read again from it (each effect then as the
; file has it) → Z set if it was (a beep, a message if not)
save_bank:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,HOST+HOST_ARG0
        move.l  bank,HOST+HOST_ARG1
        move.l  #HOST_SFXWRITE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bne.s   .fail
        lea     bank_path,a1
        cmp.l   a0,a1
        beq.s   .same
        bsr     copy
.same:  move.w  chosen,-(sp)                    ; (read again, the one chosen kept)
        move.w  top,-(sp)
        lea     bank_path,a0
        bsr     read_bank
        move.w  (sp)+,top
        move.w  (sp)+,d0
        bsr     count_to                        ; (as many as it has)
        move.l  #txt_saved,msg
        movem.l (sp)+,d0/a0-a1
        cmp.w   d0,d0                           ; (Z set)
        rts
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        movem.l (sp)+,d0/a0-a1
        moveq   #1,d0
        rts

; Effect D0 chosen (−1: none), no further than the last; the list scrolled to show it
count_to:
        movem.l d0-d1,-(sp)
        move.w  d0,d1
        bsr     count
        cmp.w   d0,d1
        blt.s   .in
        move.w  d0,d1
        subq.w  #1,d1
.in:    move.w  d1,chosen
        bsr     in_sight
        movem.l (sp)+,d0-d1
        rts

; → D0: its effects (a long)
count:  move.l  a0,-(sp)
        move.l  bank,a0
        moveq   #0,d0
        move.w  BNK_COUNT(a0),d0
        move.l  (sp)+,a0
        rts

; Effect D0 → A0: its block
fx_at:  move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.w  #EFX_SIZE,d0
        move.l  bank,a0
        lea     BNK_EFFECTS(a0,d0.l),a0
        move.l  (sp)+,d0
        rts

; → A0: the effect chosen's block (Z set: none)
chosen_fx:
        move.l  d0,-(sp)
        move.w  chosen,d0
        bmi.s   .none
        bsr     fx_at
        move.l  (sp)+,d0
        cmp.l   #0,a0                           ; (Z clear)
        rts
.none:  sub.l   a0,a0
        move.l  (sp)+,d0
        cmp.w   d0,d0                           ; (Z set)
        rts

; The list scrolled so that the effect chosen is in sight
in_sight:
        movem.l d0-d1,-(sp)
        move.w  chosen,d0
        bmi.s   .done
        cmp.w   top,d0
        bge.s   .below
        move.w  d0,top
        bra.s   .done
.below: move.w  d0,d1
        sub.w   #ROWS-1,d1
        cmp.w   top,d1
        ble.s   .done
        move.w  d1,top
.done:  movem.l (sp)+,d0-d1
        rts

; ── The effects ─────────────────────────────────────────────────────────────

; → D0: a new seed for the host's chance (a step of a linear congruential generator)
next_seed:
        move.l  seed,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,seed
        lsr.l   #1,d0
        rts

; The block A0 given new numbers by the host: of kind D0 (EFXK_…)
host_make:
        movem.l d0-d1,-(sp)
        move.l  a0,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        bsr     next_seed
        move.l  d0,HOST+HOST_ARG2
        move.l  #HOST_SFXMAKE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        movem.l (sp)+,d0-d1
        rts

; The effect chosen made anew of kind D0 (none chosen: a new one of it), and heard; its name, if it
; was a kind's (or none), this kind's
make_kind:
        movem.l d0-d1/a0-a2,-(sp)
        tst.w   chosen
        bpl.s   .anew
        bsr     add_effect
        bra.s   .done
.anew:  bsr     remember
        bsr     chosen_fx
        bsr     host_make
        move.l  d0,d1
        lea     EFX_NAME(a0),a2
        move.l  a2,a0
        bsr     kind_named                      ; (a kind's name, or none: this kind's)
        bne.s   .named
        move.l  d1,d0
        bsr     kind_name                       ; → A0
        moveq   #0,d0
        move.w  chosen,d0
        bsr     unique                          ; → A0
        move.l  a2,a1
        bsr     copy_name
.named: bsr     changed
        bsr     play
        moveq   #0,d0
        move.w  chosen,d0
        bsr     fx_at
        lea     EFX_NAME(a0),a0
        lea     line_buf,a1                     ; "A new laser: press Laser again for another …"
        lea     txt_made1,a2
        bsr     say_with
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; msg: the text A2 with the name A0 after it (and txt_made2)
say_with:
        movem.l a0-a1,-(sp)
        lea     said,a1
        exg     a0,a2
        bsr     append
        move.l  a2,a0
        bsr     append
        lea     txt_made2,a0
        bsr     append
        move.l  #said,msg
        movem.l (sp)+,a0-a1
        rts

; A new effect of kind D0 after the last, chosen and heard → Z set if there was room
add_effect:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  d0,d2
        bsr     count
        cmp.w   #BNK_MAX,d0
        bhs.s   .full
        bsr     fx_at
        move.l  a0,a1                           ; (an empty block)
        move.w  #EFX_SIZE/2-1,d1
.clear: clr.w   (a1)+
        dbf     d1,.clear
        move.l  d0,d1                           ; (its number)
        move.l  d2,d0
        bsr     host_make
        move.l  a0,-(sp)
        bsr     kind_name
        moveq   #-1,d0
        bsr     unique
        move.l  (sp)+,a1
        lea     EFX_NAME(a1),a1
        bsr     copy_name
        move.l  bank,a0
        addq.w  #1,BNK_COUNT(a0)
        move.w  d1,chosen
        bsr     in_sight
        bsr     changed
        bsr     play
        movem.l (sp)+,d0-d2/a0-a1
        cmp.w   d0,d0
        rts
.full:  move.l  #txt_full,msg
        bsr     beep
        movem.l (sp)+,d0-d2/a0-a1
        moveq   #1,d0
        rts

; The effect chosen copied after it, chosen → Z set if there was room
copy_effect:
        movem.l d0-d2/a0-a1,-(sp)
        tst.w   chosen
        bmi     .no
        bsr     count
        cmp.w   #BNK_MAX,d0
        bhs.s   .full
        bsr     fx_at_end                       ; those after it a place on, from the end back
        moveq   #0,d0
        move.w  chosen,d0
        addq.l  #1,d0
        bsr     fx_at
        move.l  a0,d2                           ; (the next one's place)
        move.l  d1,a0
        lea     EFX_SIZE(a0),a1
.move:  cmp.l   d2,a0
        bls.s   .moved
        move.w  -(a0),-(a1)
        bra.s   .move
.moved: moveq   #0,d0                           ; the copy: its block, a new one, a name its own
        move.w  chosen,d0
        bsr     fx_at
        lea     EFX_SIZE(a0),a1
        move.w  #EFX_SIZE/2-1,d1
.copy:  move.w  (a0)+,(a1)+
        dbf     d1,.copy
        lea     -EFX_SIZE(a1),a1
        clr.w   EFX_FROM(a1)
        move.l  bank,a0
        addq.w  #1,BNK_COUNT(a0)
        lea     EFX_NAME(a1),a0
        moveq   #-1,d0
        bsr     unique
        lea     EFX_NAME(a1),a1
        bsr     copy_name
        addq.w  #1,chosen
        bsr     in_sight
        bsr     changed
        movem.l (sp)+,d0-d2/a0-a1
        cmp.w   d0,d0
        rts
.full:  move.l  #txt_full,msg
        bsr     beep
.no:    movem.l (sp)+,d0-d2/a0-a1
        moveq   #1,d0
        rts

; The effect chosen taken away, the next chosen (or the last); nothing to undo then
delete_effect:
        movem.l d0-d1/a0-a1,-(sp)
        tst.w   chosen
        bmi.s   .done
        moveq   #0,d0
        move.w  chosen,d0
        bsr     fx_at                           ; those after it a place back
        move.l  a0,a1
        lea     EFX_SIZE(a0),a0
        bsr     count
        bsr     fx_at_end                       ; → D1: the end
        bra.s   .test
.move:  move.w  (a0)+,(a1)+
.test:  cmp.l   d1,a0
        blo.s   .move
        move.l  bank,a0
        subq.w  #1,BNK_COUNT(a0)
        clr.w   ucount
        clr.w   ubase
        move.w  chosen,d0
        bsr     count_to
        bsr     changed
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; → D1: where the effects end (after the last)
fx_at_end:
        movem.l d0/a0,-(sp)
        bsr     count
        bsr     fx_at
        move.l  a0,d1
        movem.l (sp)+,d0/a0
        rts

; The effect chosen's wave D0
set_wave:
        movem.l a0,-(sp)
        bsr     chosen_fx
        beq.s   .done
        cmp.w   EFX_WAVE(a0),d0
        beq.s   .done
        bsr     remember
        move.w  d0,EFX_WAVE(a0)
        bsr     changed
        bsr     play
.done:  movem.l (sp)+,a0
        rts

; The effect chosen's name from the field (a name no other has), the field closed
rename: movem.l d0/a0-a1,-(sp)
        clr.w   field_on
        bsr     chosen_fx
        beq.s   .done
        tst.b   name_buf                        ; (none typed: as it was)
        beq.s   .done
        move.l  a0,a1
        lea     name_buf,a0
        moveq   #0,d0
        move.w  chosen,d0
        bsr     unique
        lea     EFX_NAME(a1),a1
        bsr     same_name
        beq.s   .done
        bsr     copy_name
        bsr     changed
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Changed: the bank not saved
changed:
        move.w  #1,modified
        rts

; ── Names ───────────────────────────────────────────────────────────────────

; Kind D0's name → A0
kind_name:
        move.l  d0,-(sp)
        and.l   #7,d0
        lsl.l   #2,d0
        lea     kind_names,a0
        move.l  (a0,d0.l),a0
        move.l  (sp)+,d0
        rts

; Z set if the name A0 is none, a kind's, or a kind's with more after a space ("Coin 2")
kind_named:
        movem.l d0-d1/a1-a2,-(sp)
        tst.b   (a0)
        beq.s   .yes
        moveq   #KINDS-1,d1
        lea     kind_names,a2
.kind:  move.l  (a2)+,a1
        move.l  a0,-(sp)
.ch:    move.b  (a1)+,d0
        beq.s   .end
        cmp.b   (a0)+,d0
        beq.s   .ch
        move.l  (sp)+,a0
        bra.s   .next
.end:   move.b  (a0),d0                         ; (all of it, then the name's end or a space)
        move.l  (sp)+,a0
        tst.b   d0
        beq.s   .yes
        cmp.b   #' ',d0
        beq.s   .yes
.next:  dbf     d1,.kind
        moveq   #1,d0                           ; (Z clear)
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0-d1/a1-a2
        rts

; A name no effect has but effect D0 (−1: any), as the editor's workshop makes one: the name A0, or
; its stem (without a number at its end) with 2, 3 … after it → A0 (uniq_buf)
unique: movem.l d0-d3/a1-a2,-(sp)
        move.l  d0,d3
        lea     uniq_buf,a1
        bsr     copy_name
        lea     uniq_buf,a0
        bsr     taken
        bne.s   .done                           ; (no other has it)
        lea     uniq_buf,a0                     ; its stem: a number at its end, after a space, off
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        move.l  a1,a2
.digits:
        cmp.l   a0,a2
        beq.s   .stem
        move.b  -1(a2),d0
        cmp.b   #'0',d0
        blo.s   .stem
        cmp.b   #'9',d0
        bhi.s   .stem
        subq.l  #1,a2
        bra.s   .digits
.stem:  cmp.l   a2,a1                           ; (digits, a space before them: cut there)
        beq.s   .cut
        cmp.l   a0,a2
        beq.s   .cut
        cmp.b   #' ',-1(a2)
        bne.s   .cut
        clr.b   -1(a2)
.cut:   lea     uniq_buf,a0                     ; (the stem, cut to leave room for its number)
        lea     stem_buf,a1
        bsr     copy_name
        clr.b   stem_buf+NAME_MAX-5
        moveq   #2,d2
.try:   lea     stem_buf,a0
        lea     uniq_buf,a1
        bsr     append
        move.b  #' ',(a1)+
        move.l  d2,d0
        bsr     put_num
        lea     uniq_buf,a0
        bsr     taken
        bne.s   .done
        addq.l  #1,d2
        bra.s   .try
.done:  lea     uniq_buf,a0
        movem.l (sp)+,d0-d3/a1-a2
        rts

; Z set if an effect but effect D3 has the name A0 (big letters as small)
taken:  movem.l d0-d2/a1-a2,-(sp)
        bsr     count
        move.l  d0,d1
        move.l  bank,a2
        lea     BNK_EFFECTS+EFX_NAME(a2),a2
        moveq   #0,d2
        bra.s   .test
.each:  cmp.l   d3,d2
        beq.s   .next
        move.l  a2,a1
        bsr     same_name
        beq.s   .yes
.next:  lea     EFX_SIZE(a2),a2
        addq.l  #1,d2
.test:  cmp.l   d1,d2
        blo.s   .each
        moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0-d2/a1-a2
        rts

; Z set if the names A0 and A1 are the same (big letters as small)
same_name:
        movem.l d0-d1/a0-a1,-(sp)
.ch:    move.b  (a0)+,d0
        bsr     lower
        move.b  d0,d1
        move.b  (a1)+,d0
        bsr     lower
        cmp.b   d0,d1
        bne.s   .done
        tst.b   d0
        bne.s   .ch
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

lower:  cmp.b   #'A',d0
        blo.s   .done
        cmp.b   #'Z',d0
        bhi.s   .done
        add.b   #32,d0
.done:  rts

; The name A0 copied to A1 (NAME_MAX bytes at most, its 0 too; cut at a letter's start)
copy_name:
        movem.l d0/a0-a1,-(sp)
        move.w  #NAME_MAX-2,d0
.ch:    move.b  (a0)+,(a1)+
        dbeq    d0,.ch
        beq.s   .done
.cut:   move.b  -(a1),d0                        ; (not in a letter's middle)
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .cut
        clr.b   (a1)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Undoing ─────────────────────────────────────────────────────────────────

; Before a change: the effect chosen as it is kept, to be undone (the oldest forgotten)
remember:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     chosen_fx
        beq.s   .done
        move.w  ubase,d0
        add.w   ucount,d0
        bsr     uslot                           ; → A1
        move.w  chosen,(a1)+
        addq.l  #2,a1
        move.w  #EFX_SIZE/2-1,d1
.copy:  move.w  (a0)+,(a1)+
        dbf     d1,.copy
        cmp.w   #UNDO_N,ucount
        blo.s   .more
        addq.w  #1,ubase
        cmp.w   #UNDO_N,ubase
        blo.s   .done
        clr.w   ubase
        bra.s   .done
.more:  addq.w  #1,ucount
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Slot D0 (any number: taken round) → A1
uslot:  move.l  d0,-(sp)
        and.l   #$FFFF,d0
        divu.w  #UNDO_N,d0
        swap    d0
        and.l   #$FFFF,d0
        mulu.w  #UNDO_SLOT,d0
        move.l  undo_mem,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; The last change undone: that effect chosen as it was, and heard → Z set if there was one
undo:   movem.l d0-d1/a0-a1,-(sp)
        tst.w   ucount
        beq.s   .none
        subq.w  #1,ucount
        move.w  ubase,d0
        add.w   ucount,d0
        bsr     uslot
        move.w  (a1)+,d0
        addq.l  #2,a1
        move.l  d0,d1
        bsr     count
        cmp.w   d0,d1
        bhs.s   .none
        move.w  d1,chosen
        move.l  d1,d0
        bsr     fx_at
        move.w  #EFX_SIZE/2-1,d1
.copy:  move.w  (a1)+,(a0)+
        dbf     d1,.copy
        bsr     in_sight
        bsr     changed
        bsr     play
        movem.l (sp)+,d0-d1/a0-a1
        cmp.w   d0,d0
        rts
.none:  move.l  #txt_noundo,msg
        bsr     beep
        movem.l (sp)+,d0-d1/a0-a1
        moveq   #1,d0
        rts

; ── Hearing ─────────────────────────────────────────────────────────────────

; The effect chosen played once (the host makes it an .n68s; the ROM's player plays it)
play:   movem.l d0-d1/a0,-(sp)
        tst.w   chosen
        bmi.s   .done
        move.l  bank,HOST+HOST_ARG0
        moveq   #0,d0
        move.w  chosen,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  song,HOST+HOST_ARG2
        move.l  #SONG_MAX,HOST+HOST_ARG3
        move.l  #HOST_SFXSOUND,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        cmp.l   #SONG_MAX,d0
        bhi.s   .done
        move.l  song,a0
        moveq   #0,d1                           ; (once)
        rom     ROM_MUSICPLAY
.done:  movem.l (sp)+,d0-d1/a0
        rts

; ── The sliders ─────────────────────────────────────────────────────────────

; Slider D0 (0–17, as they are laid out) → D1, D2: its x and y; D3: its number's (P_…)
slider_at:
        movem.l d0/a0,-(sp)
        moveq   #0,d3
        lea     layout,a0
        move.b  (a0,d0.w),d3
        moveq   #0,d1
        move.w  label_w,d1
        add.l   #AREA_X,d1
        cmp.w   #9,d0
        blo.s   .first
        sub.w   #9,d0
        add.l   #COL_W,d1
.first: moveq   #0,d2
        move.w  d0,d2
        mulu.w  #SL_STEP,d2
        add.l   #SL_Y,d2
        movem.l (sp)+,d0/a0
        rts

; Number D3 (P_…) of the effect A0 → D0: where its slider's knob is, 0–1000
knob:   movem.l d1-d4/a1,-(sp)
        bsr     range                           ; → D1 least, D2 most (thousandths)
        move.l  EFX_VOLUME(a0,d3.w*4),d0
        sub.l   d1,d0
        bpl.s   .in
        moveq   #0,d0
.in:    sub.l   d1,d2                           ; (its span)
        cmp.l   #4000000,d2
        bhi.s   .large
        mulu.l  #1000,d0
        divu.l  d2,d0
        bra.s   .clamp
.large: divu.l  #1000,d2
        divu.l  d2,d0
.clamp: cmp.l   #1000,d0
        bls.s   .done
        move.l  #1000,d0
.done:  movem.l (sp)+,d1-d4/a1
        rts

; Number D3 of the effect A0 set from a place on its slider (D0: 0–1000)
set_number:
        movem.l d0-d2,-(sp)
        tst.l   d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.l   #1000,d0
        bls.s   .high
        move.l  #1000,d0
.high:  bsr     range
        sub.l   d1,d2
        cmp.l   #4000000,d2
        bhi.s   .large
        mulu.l  d2,d0
        divu.l  #1000,d0
        bra.s   .put
.large: divu.l  #1000,d2
        mulu.l  d2,d0
.put:   add.l   d1,d0
        move.l  d0,EFX_VOLUME(a0,d3.w*4)
        movem.l (sp)+,d0-d2
        rts

; Number D3's range → D1 its least, D2 its most (thousandths)
range:  move.l  a1,-(sp)
        lea     ranges,a1
        move.l  (a1,d3.w*8),d1
        move.l  4(a1,d3.w*8),d2
        move.l  (sp)+,a1
        rts

; The slider dragged (dragging: its place + 1) set from the pointer's x (D1)
slide_to:
        movem.l d0-d4/a0,-(sp)
        bsr     chosen_fx
        beq.s   .done
        move.l  d1,d4
        moveq   #0,d0
        move.w  dragging,d0
        subq.w  #1,d0
        bsr     slider_at                       ; → D1 its x, D3 its number
        move.l  d4,d0
        sub.l   d1,d0
        subq.l  #5,d0
        mulu.l  #1000,d0                        ; (as the ROM's: (x − its x − 5) × 1000 / (width − 10))
        moveq   #0,d1
        move.w  slider_w,d1
        sub.l   #10,d1
        divs.l  d1,d0
        bsr     set_number
        bsr     changed
.done:  movem.l (sp)+,d0-d4/a0
        rts

; ── Pressed ─────────────────────────────────────────────────────────────────

press:  move.l  d1,d5                           ; (the point, for ROM_GUIHIT)
        move.l  d2,d6
        clr.l   msg
        tst.w   field_on                        ; a press out of the field: its name taken
        beq.s   .list
        bsr     field_box
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .field
        bsr     rename
.list:  moveq   #LIST_X,d1                      ; the effects: one chosen, and heard
        moveq   #LIST_Y,d2
        move.l  #LIST_W,d3
        move.l  #ROWS*ROW_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .kinds
        move.l  d6,d0
        sub.l   #LIST_Y,d0
        divu.w  #ROW_H,d0
        add.w   top,d0
        move.w  d0,d1
        bsr     count
        cmp.w   d0,d1
        bhs     redraw
        move.w  d1,chosen
        bsr     play
        bra     redraw
.kinds: moveq   #0,d7                           ; the kinds
.kind:  bsr     kind_box
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nextk
        move.l  d7,d0
        bsr     make_kind
        bra     redraw
.nextk: addq.l  #1,d7
        cmp.l   #KINDS,d7
        blo.s   .kind
        tst.w   chosen                          ; the rest is the effect chosen's
        bmi     none
        move.l  #AREA_X,d1                      ; the waves
        moveq   #WAVE_Y,d2
        move.l  #6*WAVE_W,d3
        moveq   #WAVE_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .mutate
        move.l  d5,d0
        sub.l   #AREA_X,d0
        divu.w  #WAVE_W,d0
        and.l   #$FFFF,d0
        bsr     set_wave
        bra     redraw
.mutate:
        move.l  #MUT_X,d1
        moveq   #WAVE_Y,d2
        moveq   #MUT_W,d3
        moveq   #WAVE_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     do_mutate
        move.l  #UNDO_X,d1
        moveq   #WAVE_Y,d2
        moveq   #UNDO_W,d3
        moveq   #WAVE_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .sliders
        bsr     undo
        bra     redraw
.sliders:
        moveq   #0,d7                           ; a slider: dragged from here (one step to undo)
.slider:
        move.l  d7,d0
        bsr     slider_at
        moveq   #0,d3
        move.w  slider_w,d3
        moveq   #14,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nexts
        bsr     remember
        move.w  d7,dragging
        addq.w  #1,dragging
        move.l  d5,d1
        bsr     slide_to
        bra     redraw
.nexts: addq.l  #1,d7
        cmp.l   #18,d7
        blo.s   .slider
        move.l  #PLAY_X,d1                      ; the buttons
        move.l  #BTN_Y,d2
        moveq   #PLAY_W,d3
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notplay
        bsr     play
        bra     redraw
.notplay:
        move.l  #NEW_X,d1
        move.l  #BTN_Y,d2
        moveq   #NEW_W,d3
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notnew
        moveq   #6,d0                           ; (a blip, to make into what you like)
        bsr     add_effect
        bra     redraw
.notnew:
        move.l  #COPY_X,d1
        move.l  #BTN_Y,d2
        moveq   #COPY_W,d3
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notcopy
        bsr     copy_effect
        bra     redraw
.notcopy:
        move.l  #DEL_X,d1
        move.l  #BTN_Y,d2
        moveq   #DEL_W,d3
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notdel
        bsr     delete_effect
        bra     redraw
.notdel:
        bsr     field_box                       ; its name: typed in
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        tst.w   field_on
        bne.s   .field
        bsr     chosen_fx
        lea     EFX_NAME(a0),a0
        lea     name_buf,a1
        bsr     copy_name
        move.w  #1,field_on
        move.l  #-1,fcur
.field: lea     name_buf,a0                     ; (the cursor where it was pressed)
        move.l  #FIELD_X,d1
        move.l  d5,d2
        move.l  #FIELD_W,d3
        move.l  fcur,d5
        bpl.s   .hit
        move.l  #$7FFF,d5
.hit:   rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        bra     redraw

do_mutate:
        bsr     remember
        bsr     chosen_fx
        moveq   #EFXK_MUTATE,d0
        bsr     host_make
        bsr     changed
        bsr     play
        bra     redraw

; Kind D7's button → D1–D4: its box (D5, D6 kept)
kind_box:
        move.l  a1,-(sp)
        lea     kind_x,a1
        moveq   #0,d1
        move.w  (a1,d7.w*2),d1
        lea     kind_w,a1
        moveq   #0,d3
        move.w  (a1,d7.w*2),d3
        move.l  (sp)+,a1
        moveq   #KIND_Y,d2
        moveq   #KIND_H,d4
        rts

; The look's letters measured, before it is drawn. With the ROM's it is as it was laid out; wider
; ones (Phosphor's) have their room: the sliders' labels their widest's, the sliders what is left of
; a column beside the widest value, and the kinds' buttons each its name's share of their row when
; a name would not fit an equal one
measure:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d6                           ; the widest label
        moveq   #17,d7
        lea     labels,a2
.label: move.l  (a2)+,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        cmp.l   d6,d0
        ble.s   .lnext
        move.l  d0,d6
.lnext: dbf     d7,.label
        addq.l  #6,d6
        cmp.l   #LABEL_W,d6
        bge.s   .lset
        moveq   #LABEL_W,d6
.lset:  move.w  d6,label_w
        lea     txt_widest,a0                   ; the widest value
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        addq.l  #2,d0
        sub.l   #VALUE_W,d0                     ; (what it takes more than it had)
        bpl.s   .more
        moveq   #0,d0
.more:  add.l   d6,d0
        sub.l   #LABEL_W,d0                     ; … and the label: off the slider
        moveq   #SLIDER_W,d1
        sub.l   d0,d1
        cmp.l   #SLIDER_MIN,d1
        bge.s   .sset
        moveq   #SLIDER_MIN,d1
.sset:  move.w  d1,slider_w
        moveq   #0,d6                           ; the kinds' names: all of them, and the widest
        moveq   #0,d5
        moveq   #0,d7
        lea     kind_w,a2
.name:  move.l  d7,d0
        bsr     kind_name
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.w  d0,(a2)+
        add.l   d0,d6
        cmp.l   d5,d0
        ble.s   .nnext
        move.l  d0,d5
.nnext: addq.l  #1,d7
        cmp.l   #KINDS,d7
        blo.s   .name
        lea     kind_x,a1
        lea     kind_w,a2
        move.l  #AREA_X,d1                      ; (the next one's x)
        moveq   #KINDS-1,d7
        addq.l  #4,d5
        cmp.l   #KIND_W,d5
        bgt.s   .share
.equal: move.w  d1,(a1)+                        ; each as wide
        move.w  #KIND_W,(a2)+
        add.l   #KIND_STEP,d1
        dbf     d7,.equal
        bra.s   .done
.share: move.l  #KINDS*KIND_W,d0                ; what is left of the row, shared out
        sub.l   d6,d0
        bpl.s   .left
        moveq   #0,d0
.left:  lsr.l   #3,d0                           ; (KINDS of them)
.each:  move.w  d1,(a1)+
        add.w   d0,(a2)
        add.w   (a2)+,d1
        addq.l  #KIND_STEP-KIND_W,d1
        dbf     d7,.each
        move.l  #AREA_X+((KINDS-1)*KIND_STEP)+KIND_W,d0 ; the last ends where the row does
        sub.w   -2(a1),d0
        move.w  d0,-2(a2)
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The name's field → D1–D4: its box
field_box:
        move.l  #FIELD_X,d1
        move.l  #BTN_Y,d2
        move.l  #FIELD_W,d3
        moveq   #BTN_H,d4
        rts

; Dragged: the slider pressed follows the pointer
drag:   tst.w   dragging
        beq     none
        bsr     slide_to
        bra     redraw

; Each frame: a slider let go is heard
tick:   tst.w   dragging
        beq     none
        btst    #0,INP+INP_MOUSE_BTN+1
        bne     none
        clr.w   dragging
        bsr     play
        bra     redraw

; The wheel over the list: it scrolls
wheel:  move.w  top,d2
        add.w   d1,d2
        bsr     count
        sub.w   #ROWS,d0                        ; (the most it scrolls)
        cmp.w   d0,d2
        ble.s   .most
        move.w  d0,d2
.most:  tst.w   d2
        bpl.s   .least
        moveq   #0,d2
.least: move.w  d2,top
        bra     redraw

; ── Keys ────────────────────────────────────────────────────────────────────

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    tst.w   field_on                        ; its name being typed
        beq.s   .notfield
        tst.l   d1
        bne.s   .type
        cmp.w   #KEY_RETURN,d2                  ; Return takes it, Esc not
        beq.s   .take
        cmp.w   #KEY_ENTER,d2
        beq.s   .take
        cmp.w   #KEY_ESC,d2
        bne.s   .type
        clr.w   field_on
        bra     redraw
.take:  bsr     rename
        bra     redraw
.type:  lea     name_buf,a0
        moveq   #NAME_MAX,d4
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        and.l   #$FFFF,d0
        move.l  d0,fcur
        bra     redraw
.notfield:
        btst    #3,d3                           ; Cmd: the bank's (Z undoes, N a new one, O, S)
        bne     .cmd
        tst.l   d1
        beq.s   .keys
        cmp.b   #' ',d1                         ; Space: heard
        bne.s   .notspace
        bsr     play
        bra     none
.notspace:
        cmp.b   #'m',d1                         ; M: mutated
        beq     do_mutate
        cmp.b   #'1',d1                         ; 1–8: the kinds
        blo     none
        cmp.b   #'8',d1
        bhi     none
        moveq   #0,d0
        move.b  d1,d0
        sub.b   #'1',d0
        bsr     make_kind
        bra     redraw
.keys:  cmp.w   #KEY_UP,d2                      ; Up, Down: the one before, after
        bne.s   .notup
        move.w  chosen,d0
        ble     none
        subq.w  #1,d0
        bra.s   .choose
.notup: cmp.w   #KEY_DOWN,d2
        bne     none
        move.w  chosen,d0
        addq.w  #1,d0
        move.w  d0,d1
        bsr     count
        cmp.w   d0,d1
        bhs     none
        move.w  d1,d0
.choose:
        move.w  d0,chosen
        bsr     in_sight
        bsr     play
        bra     redraw
.cmd:   tst.l   d1
        bne     none
        cmp.w   #KEY_Z,d2
        bne.s   .notz
        bsr     undo
        bra     redraw
.notz:  moveq   #M_NEW,d1
        cmp.w   #KEY_N,d2
        beq     menu_chosen
        moveq   #M_OPEN,d1
        cmp.w   #KEY_O,d2
        beq     menu_chosen
        cmp.w   #KEY_S,d2
        bne     none
        moveq   #M_SAVE,d1
        btst    #0,d3
        beq     menu_chosen
        moveq   #M_SAVEAS,d1
        bra     menu_chosen

; ── The menu, the file sheet ────────────────────────────────────────────────

menu_chosen:
        clr.l   msg
        cmp.w   #M_NEW,d1
        beq.s   menu_new
        cmp.w   #M_OPEN,d1
        beq     menu_open
        cmp.w   #M_SAVE,d1
        beq     menu_save
        cmp.w   #M_SAVEAS,d1
        beq     menu_saveas
        cmp.w   #M_SAVEINST,d1
        beq     menu_saveinst
        cmp.w   #M_NEWFX,d1
        bne.s   .notnew
        moveq   #6,d0
        bsr     add_effect
        bra     redraw
.notnew:
        cmp.w   #M_COPYFX,d1
        bne.s   .notcopy
        bsr     copy_effect
        bra     redraw
.notcopy:
        cmp.w   #M_DELFX,d1
        bne.s   .notdel
        bsr     delete_effect
        bra     redraw
.notdel:
        cmp.w   #M_MUTATE,d1
        bne.s   .notmut
        tst.w   chosen
        bmi     none
        bra     do_mutate
.notmut:
        cmp.w   #M_UNDO,d1
        bne.s   .notundo
        bsr     undo
        bra     redraw
.notundo:
        cmp.w   #M_PLAY,d1
        bne     none
        bsr     play
        bra     none

menu_new:
        tst.w   modified                        ; (changed: asked first)
        beq.s   .new
        lea     txt_asknew,a0
        lea     txt_asknew_buttons,a1
        lea     title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Throw Away, 2 Cancel
        cmp.l   #1,d0
        bne     redraw
.new:   bsr     new_bank
        bra     redraw

menu_open:
        tst.w   modified
        beq.s   .open
        lea     txt_asknew,a0
        lea     txt_asknew_buttons,a1
        lea     title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT
        cmp.l   #1,d0
        bne     redraw
.open:  moveq   #FS_OPEN,d0
        moveq   #B_OPEN,d1
        lea     bank_path,a0
        tst.b   (a0)
        bne.s   .from
        sub.l   a0,a0
.from:  lea     kinds_bank,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

menu_save:
        tst.b   bank_path
        beq.s   menu_saveas
        lea     bank_path,a0
        bsr     save_bank
        bne     redraw
        bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

menu_saveas:
        bsr     ask_save_as
        bra     redraw

; Save as Instrument: the effect chosen as an .amosinst, its name beside the bank (or at the top)
menu_saveinst:
        bsr     chosen_fx
        bne.s   .has
        bsr     beep
        bra     none
.has:   move.l  a0,a2
        lea     inst_path,a1
        move.b  #'/',(a1)
        clr.b   1(a1)
        tst.b   bank_path                       ; (the bank's folder)
        beq.s   .top
        lea     bank_path,a0
        bsr     copy
        lea     inst_path,a0
        bsr     last_part
        move.l  a0,a1
        clr.b   (a1)
        bra.s   .name
.top:   addq.l  #1,a1
.name:  lea     EFX_NAME(a2),a0
        bsr     append
        lea     txt_instext,a0
        bsr     append
        moveq   #FS_SAVE,d0
        moveq   #B_INST,d1
        lea     inst_path,a0
        lea     kinds_inst,a1
        lea     txt_t_inst,a2
        bsr     fs_start
        bra     redraw

; The effect chosen saved as an instrument at A0 → Z set if it was
save_inst:
        movem.l d0/a0,-(sp)
        move.l  a0,HOST+HOST_ARG0
        move.l  bank,HOST+HOST_ARG1
        moveq   #0,d0
        move.w  chosen,d0
        move.l  d0,HOST+HOST_ARG2
        move.l  #HOST_SFXINST,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bne.s   .fail
        move.l  #txt_instsaved,msg
        movem.l (sp)+,d0/a0
        cmp.w   d0,d0
        rts
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        movem.l (sp)+,d0/a0
        moveq   #1,d0
        rts

; The file sheet to save as (where it is, or sfx.amostrk at the drive's top)
ask_save_as:
        movem.l d0-d1/a0-a2,-(sp)
        lea     bank_path,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0
.named: moveq   #FS_SAVE,d0
        moveq   #B_SAVE,d1
        lea     kinds_bank,a1
        lea     txt_t_save,a2
        bsr     fs_start
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The file sheet's file chosen (A0, D1 what for): a bank opened or saved, an effect saved as an instrument
fs_chosen:
        cmp.w   #B_INST,d1
        bne.s   .bank
        bsr     save_inst
        bra     redraw
.bank:  cmp.w   #B_OPEN,d1
        bne.s   .save
        bsr     open_bank
        bne     redraw
        bsr     play
        bra     redraw
.save:  bsr     save_bank
        bne     redraw
        tst.w   after_save                      ; (saved as it was to close: closed)
        beq.s   .saved
        clr.w   after_save
        moveq   #APP_CLOSE,d0
        rts
.saved: bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   bsr     measure
        bsr     draw_list
        bsr     draw_kinds
        bsr     chosen_fx
        beq.s   .empty
        bsr     draw_effect
        bsr     draw_curve
        bra.s   .status
.empty: lea     txt_empty,a0                    ; (no effects: what to do)
        move.l  #AREA_X,d1
        moveq   #WAVE_Y+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.status:
        bsr     draw_status
        bra     none

; The effects, a row each
draw_list:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7
.row:   moveq   #LIST_X,d1
        move.l  d7,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y,d2
        move.l  #LIST_W,d3
        moveq   #ROW_H,d4
        moveq   #0,d0
        move.w  top,d0
        add.l   d7,d0
        move.l  d0,d6
        bsr     count
        cmp.l   d0,d6
        bhs.s   .blank
        move.l  d6,d0
        bsr     fx_at
        lea     EFX_NAME(a0),a0
        moveq   #0,d5
        btst    #0,d6                           ; (every other striped)
        beq.s   .plain
        moveq   #2,d5
.plain: cmp.w   chosen,d6
        bne.s   .put
        moveq   #1,d5
        bra.s   .put
.blank: lea     txt_nothing,a0
        moveq   #0,d5
.put:   rom     ROM_GUILISTROW
        addq.l  #1,d7
        cmp.l   #ROWS,d7
        blo.s   .row
        moveq   #LIST_X-1,d1                    ; its edge
        moveq   #LIST_Y-1,d2
        move.l  #LIST_W+2,d3
        move.l  #(ROWS*ROW_H)+2,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFRAME
        movem.l (sp)+,d0-d7/a0
        rts

; The chosen effect's curve under the list, as the editor's workshop draws it (the host draws it:
; HOST_SFXCURVE): its pitch the line, its volume the shape under it, C-4 dotted; how long, at its top
draw_curve:
        movem.l d0-d5/a0-a1,-(sp)
        bsr     chosen_fx
        beq     .done
        move.l  a0,HOST+HOST_ARG0
        move.l  #curve_px,HOST+HOST_ARG1
        move.l  #LIST_W|(CURVE_H<<16),HOST+HOST_ARG2
        move.l  #C_WHITE|(C_ACCENTLIGHT<<8)|(C_ACCENT<<16)|(C_TEXTDIM<<24),HOST+HOST_ARG3
        move.l  #HOST_SFXCURVE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d5
        bmi.s   .done
        lea     curve_px,a0
        moveq   #LIST_X,d1
        move.l  #CURVE_Y,d2
        moveq   #LIST_W,d3
        moveq   #CURVE_H,d4
        rom     ROM_GFXPICTURE
        moveq   #LIST_X-1,d1                    ; its edge
        move.l  #CURVE_Y-1,d2
        move.l  #LIST_W+2,d3
        move.l  #CURVE_H+2,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFRAME
        move.l  HOST+HOST_RESULT,d0             ; "250 ms"
        lea     said+128,a1
        bsr     put_num
        move.b  #' ',(a1)+
        lea     u_ms,a0
        bsr     append
        lea     said+128,a0
        moveq   #LIST_X+3,d1
        move.l  #CURVE_Y+2,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; The kinds' buttons
draw_kinds:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7
.kind:  move.l  d7,d0
        bsr     kind_name
        bsr     kind_box
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        addq.l  #1,d7
        cmp.l   #KINDS,d7
        blo.s   .kind
        movem.l (sp)+,d0-d7/a0
        rts

; The effect A0: its wave, Mutate and Undo, its sliders, the buttons, its name, its Basic
draw_effect:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  a0,a3
        lea     wave_labels,a0
        move.l  #AREA_X,d1
        moveq   #WAVE_Y,d2
        moveq   #WAVE_W,d3
        moveq   #WAVE_H,d4
        moveq   #0,d5
        move.w  EFX_WAVE(a3),d5
        rom     ROM_GUISEGMENTS
        lea     txt_mutate,a0
        move.l  #MUT_X,d1
        moveq   #WAVE_Y,d2
        moveq   #MUT_W,d3
        moveq   #WAVE_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_undo,a0
        move.l  #UNDO_X,d1
        moveq   #WAVE_Y,d2
        moveq   #UNDO_W,d3
        moveq   #WAVE_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        moveq   #0,d7                           ; the sliders
.slider:
        move.l  d7,d0
        bsr     slider_at                       ; → D1, D2, D3 its number
        move.l  d3,d6
        lea     labels,a0                       ; its label …
        move.l  (a0,d6.w*4),a0
        movem.l d1-d2,-(sp)
        moveq   #0,d0
        move.w  label_w,d0
        sub.l   d0,d1
        addq.l  #2,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d2
        move.l  a3,a0                           ; … the slider …
        move.l  d6,d3
        bsr     knob
        move.l  d0,d5
        moveq   #0,d3
        move.w  slider_w,d3
        rom     ROM_GUISLIDER
        lea     line_buf,a1                     ; … and its value
        move.l  d6,d0
        move.l  EFX_VOLUME(a3,d6.w*4),d1
        bsr     value_text
        move.l  d7,d0
        bsr     slider_at
        lea     line_buf,a0
        moveq   #0,d0
        move.w  slider_w,d0
        addq.l  #8,d0
        add.l   d0,d1
        addq.l  #2,d2
        moveq   #C_TEXTDIM,d3
        cmp.w   #P_WIDTH,d6                     ; (the pulse's width: of the pulse only)
        bne.s   .lit
        cmp.w   #1,EFX_WAVE(a3)
        beq.s   .lit
        moveq   #C_SEPARATOR,d3
.lit:   moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.l  #1,d7
        cmp.l   #18,d7
        blo     .slider
        lea     txt_play,a0                     ; the buttons
        move.l  #PLAY_X,d1
        move.l  #BTN_Y,d2
        moveq   #PLAY_W,d3
        moveq   #BTN_H,d4
        moveq   #1,d5
        rom     ROM_GUIBUTTON
        lea     txt_new,a0
        move.l  #NEW_X,d1
        move.l  #BTN_Y,d2
        moveq   #NEW_W,d3
        moveq   #BTN_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_copy,a0
        move.l  #COPY_X,d1
        move.l  #BTN_Y,d2
        moveq   #COPY_W,d3
        moveq   #BTN_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_delete,a0
        move.l  #DEL_X,d1
        move.l  #BTN_Y,d2
        moveq   #DEL_W,d3
        moveq   #BTN_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_name,a0                     ; its name
        move.l  #NAME_X,d1
        move.l  #BTN_Y+5,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     EFX_NAME(a3),a0
        moveq   #-1,d5
        tst.w   field_on
        beq.s   .shown
        lea     name_buf,a0
        move.l  fcur,d5
.shown: bsr     field_box
        rom     ROM_GUIFIELD
        lea     line_buf,a1                     ; the Basic that plays it
        lea     txt_load1,a0
        bsr     append
        lea     bank_path,a0
        bsr     last_part
        tst.b   (a0)
        bne.s   .file
        lea     txt_sfxfile,a0
.file:  bsr     append
        move.b  #'"',(a1)+
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #AREA_X,d1
        move.l  #HINT_Y,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     line_buf,a1
        lea     txt_play1,a0
        bsr     append
        lea     EFX_NAME(a3),a0
        bsr     append
        lea     txt_play2,a0
        bsr     append
        lea     line_buf,a0
        move.l  #AREA_X,d1
        move.l  #HINT_Y+12,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d7/a0-a3
        rts

; Number D1 (thousandths) of D0 (P_…) as the editor's workshop says it at A1 ("12 semitones",
; "0.85 ms", "none", "once"), A1 after it
value_text:
        movem.l d0-d3/a0,-(sp)
        move.l  d0,d3
        cmp.w   #P_CUTOFF,d3                    ; the filter at its most: none
        bne.s   .notcut
        cmp.l   #17999000,d1
        blt.s   .notcut
        lea     txt_none,a0
        bra     .word
.notcut:
        tst.w   d3                              ; the volume: a percent
        bne.s   .notvol
        move.l  d1,d0
        add.l   #5,d0
        divu.l  #10,d0
        bsr     put_num
        lea     txt_percent,a0
        bra     .word
.notvol:
        cmp.w   #P_REPEAT,d3                    ; no repeat: once
        bne.s   .number
        cmp.l   #1000,d1
        bge.s   .number
        lea     txt_once,a0
        bra.s   .word
.number:
        tst.l   d1
        bpl.s   .pos
        move.b  #'-',(a1)+
        neg.l   d1
.pos:   cmp.l   #10000,d1                       ; less than 10, not whole: two decimals
        bhs.s   .whole
        move.l  d1,d0
        divul.l #1000,d2:d0
        tst.l   d2
        beq.s   .whole
        move.l  d1,d0
        add.l   #5,d0
        divu.l  #10,d0                          ; (hundredths)
        divul.l #100,d2:d0
        bsr     put_num
        move.b  #'.',(a1)+
        move.l  d2,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        bra.s   .unit
.whole: move.l  d1,d0
        add.l   #500,d0
        divu.l  #1000,d0
        bsr     put_num
.unit:  lea     units,a0
        move.l  (a0,d3.w*4),a0
        tst.b   (a0)
        beq.s   .done
        move.b  #' ',(a1)+
.word:  bsr     append
.done:  clr.b   (a1)
        movem.l (sp)+,d0-d3/a0
        rts

; The status line: a message, or how many effects the bank has; at the right its file
draw_status:
        movem.l d0-d5/a0-a1,-(sp)
        moveq   #0,d1
        move.l  #H-STATUS_H,d2
        move.l  #W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        move.l  msg,d0
        bne.s   .msg
        lea     said,a1                         ; "12 effects"
        bsr     count
        bsr     put_num
        lea     txt_effects,a0
        bsr     append
        lea     said,a0
        bra.s   .put
.msg:   move.l  d0,a0
.put:   moveq   #8,d1
        move.l  #H-STATUS_H+3,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  d0,d5                           ; (where it ends)
        lea     bank_path,a0
        bsr     last_part
        tst.b   (a0)
        bne.s   .named
        lea     txt_unsaved,a0
.named: move.l  a0,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,a0
        move.l  #W-8,d1
        sub.l   d0,d1
        add.l   #10,d5                          ; its file: where the message leaves it room (a long
        cmp.l   d1,d5                           ; one in a look's wide letters does not)
        bgt.s   .full
        move.l  #H-STATUS_H+3,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.full:  movem.l (sp)+,d0-d5/a0-a1
        rts

; The window's title: the bank's file (a star before it when it is changed and not saved)
make_title:
        movem.l a0-a1,-(sp)
        lea     title,a1
        tst.w   modified
        beq.s   .name
        move.b  #'*',(a1)+
        move.b  #' ',(a1)+
.name:  lea     bank_path,a0
        bsr     last_part
        tst.b   (a0)
        bne.s   .copy
        lea     txt_title,a0
.copy:  bsr     append
        movem.l (sp)+,a0-a1
        rts

; ── Small things ────────────────────────────────────────────────────────────

; The text A0 copied to A1 (its 0 too), PATH bytes at most; A1 left at its 0
copy:   move.l  d0,-(sp)
        move.w  #PATH-2,d0
.ch:    move.b  (a0)+,(a1)+
        dbeq    d0,.ch
        bne.s   .cut
        subq.l  #1,a1
        bra.s   .done
.cut:   clr.b   (a1)
.done:  move.l  (sp)+,d0
        rts

; The text A0 at A1 (its 0 too), A1 left at that 0
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; → A0: the path A0's last part (after its last /)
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

; The file sheet
        include "../files.s"

        data

menu:   dc.l    txt_menu
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    M_SAVEINST
        dc.l    txt_m_saveinst
        dc.w    0
        dc.l    0
        dc.w    M_NEWFX
        dc.l    txt_m_newfx
        dc.w    M_COPYFX
        dc.l    txt_m_copyfx
        dc.w    M_DELFX
        dc.l    txt_m_delfx
        dc.w    0
        dc.l    0
        dc.w    M_PLAY
        dc.l    txt_m_play
        dc.w    M_MUTATE
        dc.l    txt_m_mutate
        dc.w    M_UNDO
        dc.l    txt_m_undo
        dc.w    -1

; Each number's range, its least and its most in thousandths (SoundEffect.Ranges's, in its order)
ranges: dc.l    0,1000                          ; Volume
        dc.l    5000,95000                      ; Pulse width
        dc.l    -36000,36000                    ; Pitch
        dc.l    -3000,3000                      ; Slide
        dc.l    -200,200                        ; Curve
        dc.l    -24000,24000                    ; Jump
        dc.l    0,500000                        ; Jump after
        dc.l    0,500000                        ; Repeat every
        dc.l    0,200000                        ; Vibrato
        dc.l    1000,30000                      ; Vibrato speed
        dc.l    0,500000                        ; Attack
        dc.l    20000,2000000                   ; Length
        dc.l    0,1000000                       ; Release
        dc.l    100000,18000000                 ; Filter
        dc.l    -8000000,8000000                ; Filter sweep
        dc.l    0,90000                         ; Resonance
        dc.l    0,100000                        ; Echo
        dc.l    20000,1000000                   ; Echo time
labels: dc.l    t_volume,t_width,t_pitch,t_slide,t_curve,t_jump,t_jumpafter,t_repeat,t_vibrato
        dc.l    t_vibrate,t_attack,t_length,t_release,t_cutoff,t_sweep,t_resonance,t_echo,t_echotime
units:  dc.l    u_none,u_percent,u_semi,u_tick,u_none,u_semi,u_ms,u_ms,u_cents
        dc.l    u_hz,u_ms,u_ms,u_ms,u_hz,u_hz,u_percent,u_percent,u_ms
kind_names:
        dc.l    k_coin,k_laser,k_explosion,k_powerup,k_hit,k_jump,k_blip,k_random
; The sliders as they are laid out: the pitch's in the first column, how it sounds in the second
layout: dc.b    2,3,4,5,6,7,8,9,0,10,11,12,13,14,15,1,16,17
        even

t_volume:       dc.b    "Volume",0
t_width:        dc.b    "Pulse width",0
t_pitch:        dc.b    "Pitch",0
t_slide:        dc.b    "Slide",0
t_curve:        dc.b    "Curve",0
t_jump:         dc.b    "Jump",0
t_jumpafter:    dc.b    "Jump after",0
t_repeat:       dc.b    "Repeat every",0
t_vibrato:      dc.b    "Vibrato",0
t_vibrate:      dc.b    "Vibrato speed",0
t_attack:       dc.b    "Attack",0
t_length:       dc.b    "Length",0
t_release:      dc.b    "Release",0
t_cutoff:       dc.b    "Filter",0
t_sweep:        dc.b    "Filter sweep",0
t_resonance:    dc.b    "Resonance",0
t_echo:         dc.b    "Echo",0
t_echotime:     dc.b    "Echo time",0
u_none:         dc.b    0
u_percent:      dc.b    "%",0
u_semi:         dc.b    "semitones",0
u_tick:         dc.b    "a tick",0
u_ms:           dc.b    "ms",0
u_cents:        dc.b    "cents",0
u_hz:           dc.b    "Hz",0
k_coin:         dc.b    "Coin",0
k_laser:        dc.b    "Laser",0
k_explosion:    dc.b    "Explosion",0
k_powerup:      dc.b    "Power-up",0
k_hit:          dc.b    "Hit",0
k_jump:         dc.b    "Jump",0
k_blip:         dc.b    "Blip",0
k_random:       dc.b    "Random",0
wave_labels:    dc.b    "Square",0,"Pulse",0,"Triangle",0,"Sawtooth",0,"Sine",0,"Noise",0,0
kinds_bank:     dc.b    ".amostrk",0,0
txt_menu:       dc.b    "Sound Effects",0
txt_m_new:      dc.b    "New Bank",9,"Cmd+N",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_saveinst: dc.b    "Save as Instrument",0
txt_t_inst:     dc.b    "Save the Effect as an Instrument",0
txt_instext:    dc.b    ".amosinst",0
txt_instsaved:  dc.b    "Saved as an instrument: the tracker's Instrument menu loads it",0
kinds_inst:     dc.b    ".amosinst",0,0
txt_m_newfx:    dc.b    "New Effect",0
txt_m_copyfx:   dc.b    "Copy Effect",0
txt_m_delfx:    dc.b    "Delete Effect",0
txt_m_play:     dc.b    "Play",9,"Space",0
txt_m_mutate:   dc.b    "Mutate",9,"M",0
txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_t_open:     dc.b    "Open a Sound Bank",0
txt_t_save:     dc.b    "Save the Sound Bank",0
txt_untitled:   dc.b    "/sfx.amostrk",0
txt_title:      dc.b    "Sound Effects",0
txt_unsaved:    dc.b    "A new bank, not saved yet",0
txt_hello:      dc.b    "Press a kind for an effect of it, again for another; the sliders change it",0
txt_empty:      dc.b    "No effects: press a kind above to make one",0
txt_made1:      dc.b    "Made anew: ",0
txt_made2:      dc.b    ". Press again for another, Mutate to change it a little, Undo for the one before",0
txt_effects:    dc.b    " effects in the bank",0
txt_saved:      dc.b    "Saved: a Basic program beside it plays them with TRACK SFX",0
txt_notsaved:   dc.b    "Not saved: the drive would not take it",0
txt_notbank:    dc.b    "Not a sound bank (a tracker song)",0
txt_toolarge:   dc.b    "Too large a bank: a new one instead",0
txt_full:       dc.b    "The bank is full: 255 effects",0
txt_noundo:     dc.b    "Nothing to undo",0
txt_savefirst:  dc.b    "Save the bank first",0
txt_mutate:     dc.b    "Mutate",0
txt_undo:       dc.b    "Undo",0
txt_play:       dc.b    "Play",0
txt_new:        dc.b    "New",0
txt_copy:       dc.b    "Copy",0
txt_delete:     dc.b    "Delete",0
txt_name:       dc.b    "Name",0
txt_none:       dc.b    "none",0
txt_widest:     dc.b    "-24 semitones",0       ; (the widest a value is said)
txt_once:       dc.b    "once",0
txt_percent:    dc.b    " %",0
txt_load1:      dc.b    "TRACK SFX LOAD ",34,0
txt_sfxfile:    dc.b    "sfx.amostrk",0
txt_play1:      dc.b    "TRACK SFX ",34,0
txt_play2:      dc.b    34,", ",34,"C-4",34,0
txt_nothing:    dc.b    0
txt_ask:        dc.b    "Save the changes to the sound bank before closing?",0
txt_ask_buttons: dc.b   "Save|Don't Save|Cancel",0
txt_asknew:     dc.b    "The bank has changes not saved. Throw them away?",0
txt_asknew_buttons: dc.b "Throw Away|Cancel",0
title:          dc.b    "Sound Effects"
                dcb.b   64-13,0
        even
icon_pic:       incbin  "sfx_icon.bin"          ; (make_assets.py draws it)

        bss

keep:           ds.b    APP_KEEPSIZE            ; (its start: the bank's file, opened again)
bank:           ds.l    1                       ; its memory: the bank's image (HOST_SFXREAD's) …
song:           ds.l    1                       ; … an effect to be heard, an .n68s …
undo_mem:       ds.l    1                       ; … and the steps to undo
seed:           ds.l    1                       ; (the host's chance)
msg:            ds.l    1                       ; a message in the status line, or 0
fcur:           ds.l    1                       ; the name's cursor (−1 its end)
chosen:         ds.w    1                       ; the effect chosen (−1: none)
top:            ds.w    1                       ; the list's first row shown
modified:       ds.w    1
dragging:       ds.w    1                       ; a slider held: its place + 1 (0 none)
label_w:        ds.w    1                       ; the sliders' labels' room, and a slider's width
slider_w:       ds.w    1                       ; (measure's)
kind_x:         ds.w    KINDS                   ; the kinds' buttons: where each is, and how wide
kind_w:         ds.w    KINDS
field_on:       ds.w    1                       ; its name being typed
after_save:     ds.w    1                       ; (saved as it closed: closed then)
ubase:          ds.w    1                       ; the oldest step kept …
ucount:         ds.w    1                       ; … and the steps to undo
bank_path:      ds.b    PATH                    ; its file, "" none yet
inst_path:      ds.b    PATH                    ; (Save as Instrument's, to start from)
curve_px:       ds.b    LIST_W*CURVE_H          ; (its curve, as the host draws it)
name_buf:       ds.b    NAME_MAX                ; the name being typed
uniq_buf:       ds.b    NAME_MAX+8
stem_buf:       ds.b    NAME_MAX+8
line_buf:       ds.b    256
said:           ds.b    256
num_buf:        ds.b    16
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
