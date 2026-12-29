; Three Moons: the operator's menu, as an arcade machine's. ← → ← → ↑ ↑ ↓ on the title opens it: up and down
; choose a line, left and right change it, a kick does what it says (the sound test plays its sound); Esc, or
; EXIT, goes back. Kept in threemoons.cfg.

        text
OPT_POINTS      equ     0                       ; points that win a round: 3 + n
OPT_TIME        equ     1                       ; seconds a round: 30 + 10 · n
OPT_FIRST       equ     2                       ; the first round: 1 + n
OPT_SKILL       equ     3                       ; the computer: easy, normal, hard, maniac
OPT_SPEED       equ     4                       ; the fight's speed: 75 + 25 · n %
OPT_JUMP        equ     5                       ; how high the jumps are: 100 + 25 · n %
OPT_THROW       equ     6                       ; how far a blow throws: 50 + 50 · n %
OPT_PAUSE       equ     7                       ; how long all stand still at a blow: not, a moment, longer
OPT_HOME        equ     8                       ; 1: a player who comes last is out
OPT_ROUNDS      equ     9                       ; rounds that win a match online: 1 + n
OPT_MUSIC       equ     10                      ; 1: heard
OPT_SOUND       equ     11                      ; the sound test's
OPT_BONUS       equ     12                      ; 1: bonus rounds
OPTS            equ     13
OPTS_FIRST      equ     12                      ; (as many as there were in the first files)
OPTS_MAGIC      equ     $544D4F31               ; "TMO1"

; A line: its words, the names of its values (or a deed's routine), the setting, how it shows, how many values,
; a number's first and step
MI_LABEL        equ     0
MI_NAMES        equ     4
MI_OPT          equ     8
MI_KIND         equ     10
MI_COUNT        equ     12
MI_BASE         equ     14
MI_STEP         equ     16
MI_SIZE         equ     18
MK_NUMBER       equ     0
MK_PERCENT      equ     1
MK_NAMES        equ     2
MK_ACTION       equ     3

; D0 = what was pressed just now (bits IN_…) → Z clear: the code has just been keyed
code_step:
        movem.l d0-d2/a0-a1,-(sp)
        and.w   #(1<<IN_LEFT)|(1<<IN_RIGHT)|(1<<IN_UP)|(1<<IN_DOWN),d0
        beq.s   .none
        moveq   #0,d1                           ; 1 left, 2 right, 3 up, 4 down
.which: addq.w  #1,d1
        lsr.w   #1,d0
        bcc.s   .which
        lea     code_keys,a0                    ; the last CODE_LEN, the newest last
        moveq   #CODE_LEN-2,d2
.shift: move.b  1(a0),(a0)+
        dbf     d2,.shift
        move.b  d1,(a0)
        lea     code_keys,a0
        lea     the_code(pc),a1
        moveq   #CODE_LEN-1,d2
.same:  cmpm.b  (a0)+,(a1)+
        dbne    d2,.same
        bne.s   .none
        lea     code_keys,a0                    ; (keyed: from nothing again)
        moveq   #CODE_LEN-1,d2
.clear: clr.b   (a0)+
        dbf     d2,.clear
        movem.l (sp)+,d0-d2/a0-a1
        andi.b  #$FB,ccr
        rts
.none:  movem.l (sp)+,d0-d2/a0-a1
        ori.b   #4,ccr
        rts

CODE_LEN        equ     7
the_code:       dc.b    1,2,1,2,3,3,4           ; ← → ← → ↑ ↑ ↓
        even

service_open:
        clr.w   svc_line
        clr.w   svc_done
        clr.w   title_mode                      ; (its last keys chose there)
        move.w  #ST_MENU,state
        moveq   #5,d0
        bra     sfx_on

; A frame of the menu, the title's fight behind it
run_menu:
        bsr     fight_on
        tst.w   svc_done                        ; (DONE is seen a while)
        beq.s   .keys
        subq.w  #1,svc_done
.keys:  tst.w   esc_new
        bne     service_close
        move.w  new1,d5
        move.w  svc_line,d6
        btst    #IN_UP,d5
        beq.s   .noup
        subq.w  #1,d6
        bpl.s   .noup
        moveq   #SVC_ITEMS-1,d6                 ; round to the last
.noup:  btst    #IN_DOWN,d5
        beq.s   .nodown
        addq.w  #1,d6
        cmp.w   #SVC_ITEMS,d6
        blo.s   .nodown
        moveq   #0,d6
.nodown:
        cmp.w   svc_line,d6
        beq.s   .same
        move.w  d6,svc_line
        clr.w   svc_done
        moveq   #0,d0
        bsr     sfx
.same:  mulu.w  #MI_SIZE,d6
        lea     svc_items,a2
        add.l   d6,a2                           ; A2: its line
        moveq   #-1,d1
        btst    #IN_LEFT,d5
        bne.s   .change
        moveq   #1,d1
        btst    #IN_RIGHT,d5
        beq.s   .kick
.change:
        bsr     svc_change
.kick:  tst.w   start_new
        beq.s   .done
        cmp.w   #MK_ACTION,MI_KIND(a2)
        bne.s   .test
        move.l  MI_NAMES(a2),d0                 ; a deed: its routine (0: EXIT)
        beq     service_close
        move.l  d0,a0
        jsr     (a0)
        move.w  #60,svc_done
        moveq   #0,d0
        bra     sfx
.test:  cmp.w   #OPT_SOUND,MI_OPT(a2)           ; the sound test: its sound
        bne.s   .done
        moveq   #0,d0
        move.b  opts+OPT_SOUND,d0
        bra     sfx_on
.done:  rts

service_close:
        bsr     save_options
        move.w  #ST_TITLE,state
        clr.w   state_t
        rts

; A2 = a line, D1 = 1 or −1: its setting one on or back
svc_change:
        movem.l d0-d2/a0,-(sp)
        cmp.w   #MK_ACTION,MI_KIND(a2)
        beq.s   .done
        lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d2
        move.b  (a0),d2
        add.w   d1,d2
        cmp.w   MI_COUNT(a2),d2                 ; (−1 is too large as well)
        bhs.s   .done
        move.b  d2,(a0)
        bsr     use_options
        cmp.w   #OPT_MUSIC,MI_OPT(a2)
        bne.s   .heard
        bsr     use_music
.heard: moveq   #0,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d2/a0
        rts

svc_factory:
        movem.l d0/a0-a1,-(sp)
        lea     opts_default(pc),a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy
        bsr     use_options
        bsr     use_music
        movem.l (sp)+,d0/a0-a1
        rts

; The settings into what the fight goes by
use_options:
        move.l  d0,-(sp)
        moveq   #3,d0
        add.b   opts+OPT_POINTS,d0
        move.w  d0,max_points
        move.l  (sp)+,d0
        rts

; The music as the setting says: off, or on from its start
use_music:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #0,d0
        tst.b   opts+OPT_MUSIC
        bne.s   .on
        moveq   #-1,d0
.on:    cmp.w   music_off,d0
        beq.s   .done
        move.w  d0,music_off
        beq.s   .play
        rom     ROM_MUSICSTOP
        bra.s   .done
.play:  move.l  song_now,d0
        beq.s   .done                           ; (none yet)
        move.l  d0,a0
        bsr     again
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; A0 = settings, from a file or another machine: any that cannot be is as it came
check_options:
        movem.l d0-d2/a0-a2,-(sp)
        lea     svc_items,a2
        moveq   #SVC_ITEMS-1,d2
.one:   cmp.w   #MK_ACTION,MI_KIND(a2)
        beq.s   .next
        move.w  MI_OPT(a2),d0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        cmp.w   MI_COUNT(a2),d1
        blo.s   .next
        lea     opts_default(pc),a1
        move.b  (a1,d0.w),(a0,d0.w)
.next:  lea     MI_SIZE(a2),a2
        dbf     d2,.one
        movem.l (sp)+,d0-d2/a0-a2
        rts

; The settings from threemoons.cfg (none, or not settings: as they came)
load_options:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     svc_factory                     ; (what an older file lacks)
        lea     cfg_name(pc),a0
        lea     opts_file,a1
        moveq   #4+OPTS,d1
        rom     ROM_LOAD
        cmp.l   #4+OPTS_FIRST,d0
        blt.s   .new
        cmp.l   #OPTS_MAGIC,opts_file
        beq.s   .use
.new:   bsr     svc_factory
.use:   lea     opts,a0
        bsr     check_options
        bsr     use_options
        bsr     use_music
        movem.l (sp)+,d0-d1/a0-a1
        rts

save_options:
        movem.l d0-d2/a0,-(sp)
        move.l  #OPTS_MAGIC,opts_file
        lea     cfg_name(pc),a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     opts_file,a0
        moveq   #4+OPTS,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The menu's words: a line each, the one chosen in gold with a mark; its value at the right
draw_menu:
        lea     txt_service(pc),a0
        moveq   #10,d2
        moveq   #1,d3
        bsr     text_c
        lea     svc_items,a2
        moveq   #0,d7
.line:  move.w  d7,d2
        mulu.w  #18,d2
        add.w   #38,d2
        moveq   #0,d3
        cmp.w   svc_line,d7
        bne.s   .words
        moveq   #1,d3
        lea     txt_mark(pc),a0
        moveq   #90,d1
        bsr     text
.words: move.l  MI_LABEL(a2),a0
        move.w  #116,d1
        bsr     text
        bsr.s   svc_value
        bsr     length
        move.w  #538,d1
        sub.w   d0,d1
        bsr     text
        lea     MI_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #SVC_ITEMS,d7
        blo.s   .line
        lea     txt_svc_keys(pc),a0
        move.w  #334,d2
        moveq   #0,d3
        bra     text_c

; A2 = a line, D7 = its number → A0: its value's words (a deed: DONE a moment after it is done, else none)
svc_value:
        movem.l d0-d2/a1,-(sp)
        moveq   #0,d0
        move.w  MI_KIND(a2),d1
        cmp.w   #MK_ACTION,d1
        bne.s   .set
        lea     txt_none(pc),a0
        tst.w   svc_done
        beq.s   .done
        cmp.w   svc_line,d7
        bne.s   .done
        lea     txt_done(pc),a0
        bra.s   .done
.set:   lea     opts,a0
        add.w   MI_OPT(a2),a0
        move.b  (a0),d0
        cmp.w   #MK_NAMES,d1
        bne.s   .number
        move.l  MI_NAMES(a2),a0
        move.l  (a0,d0.w*4),a0
        bra.s   .done
.number:
        mulu.w  MI_STEP(a2),d0
        add.w   MI_BASE(a2),d0
        bsr     number
        cmp.w   #MK_PERCENT,d1
        bne.s   .done
        lea     line_buf,a1
        bsr     copy
        move.b  #'%',(a1)+
        clr.b   (a1)
        lea     line_buf,a0
.done:  movem.l (sp)+,d0-d2/a1
        rts

opts_default:   dc.b    3,3,0,1,1,0,1,1,1,2,1,0,1
cfg_name:       dc.b    "threemoons.cfg",0
txt_service:    dc.b    "OPERATOR SETTINGS",0
txt_svc_keys:   dc.b    "UP/DOWN - LEFT/RIGHT - KICK - ESC: BACK",0
txt_mark:       dc.b    ">",0
txt_none:       dc.b    0
txt_done:       dc.b    "DONE",0
sl_points:      dc.b    "POINTS TO WIN A ROUND",0
sl_time:        dc.b    "SECONDS A ROUND",0
sl_first:       dc.b    "FIRST ROUND",0
sl_skill:       dc.b    "THE COMPUTER",0
sl_speed:       dc.b    "SPEED",0
sl_jump:        dc.b    "JUMPS",0
sl_throw:       dc.b    "THROWN BY A BLOW",0
sl_pause:       dc.b    "PAUSE AT A BLOW",0
sl_home:        dc.b    "THE THIRD GOES HOME",0
sl_bonus:       dc.b    "BONUS ROUNDS",0
sl_rounds:      dc.b    "ONLINE: ROUNDS TO WIN",0
sl_music:       dc.b    "MUSIC",0
sl_sound:       dc.b    "SOUND TEST",0
sl_factory:     dc.b    "FACTORY SETTINGS",0
sl_clear:       dc.b    "CLEAR THE BEST",0
sl_exit:        dc.b    "EXIT",0
sv_easy:        dc.b    "EASY",0
sv_normal:      dc.b    "NORMAL",0
sv_hard:        dc.b    "HARD",0
sv_maniac:      dc.b    "MANIAC",0
sv_none:        dc.b    "NONE",0
sv_short:       dc.b    "SHORT",0
sv_long:        dc.b    "LONG",0
sv_no:          dc.b    "NO",0
sv_yes:         dc.b    "YES",0
sv_off:         dc.b    "OFF",0
sv_on:          dc.b    "ON",0
        even
sn_skill:       dc.l    sv_easy,sv_normal,sv_hard,sv_maniac
sn_pause:       dc.l    sv_none,sv_short,sv_long
sn_yesno:       dc.l    sv_no,sv_yes
sn_onoff:       dc.l    sv_off,sv_on

SVC_ITEMS       equ     16
svc_items:      dc.l    sl_points,0
                dc.w    OPT_POINTS,MK_NUMBER,6,3,1
                dc.l    sl_time,0
                dc.w    OPT_TIME,MK_NUMBER,7,30,10
                dc.l    sl_first,0
                dc.w    OPT_FIRST,MK_NUMBER,12,1,1
                dc.l    sl_skill,sn_skill
                dc.w    OPT_SKILL,MK_NAMES,4,0,0
                dc.l    sl_speed,0
                dc.w    OPT_SPEED,MK_PERCENT,4,75,25
                dc.l    sl_jump,0
                dc.w    OPT_JUMP,MK_PERCENT,4,100,25
                dc.l    sl_throw,0
                dc.w    OPT_THROW,MK_PERCENT,4,50,50
                dc.l    sl_pause,sn_pause
                dc.w    OPT_PAUSE,MK_NAMES,3,0,0
                dc.l    sl_home,sn_yesno
                dc.w    OPT_HOME,MK_NAMES,2,0,0
                dc.l    sl_bonus,sn_yesno
                dc.w    OPT_BONUS,MK_NAMES,2,0,0
                dc.l    sl_rounds,0
                dc.w    OPT_ROUNDS,MK_NUMBER,5,1,1
                dc.l    sl_music,sn_onoff
                dc.w    OPT_MUSIC,MK_NAMES,2,0,0
                dc.l    sl_sound,0
                dc.w    OPT_SOUND,MK_NUMBER,8,0,1
                dc.l    sl_factory,svc_factory
                dc.w    -1,MK_ACTION,0,0,0
                dc.l    sl_clear,svc_clear
                dc.w    -1,MK_ACTION,0,0,0
                dc.l    sl_exit,0
                dc.w    -1,MK_ACTION,0,0,0

        bss
        even
opts_file:      ds.l    1                       ; threemoons.cfg: OPTS_MAGIC,
opts:           ds.b    OPTS                    ;   the settings
                even
max_points:     ds.w    1                       ; points that win a round
svc_line:       ds.w    1
svc_done:       ds.w    1                       ; frames DONE is shown
code_keys:      ds.b    8                       ; the title's last arrows
        text
