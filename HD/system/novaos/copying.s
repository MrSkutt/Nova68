; ════════════════════════════════════════════════════════════════════════
; A copy, and the box that tells how far it is
; ════════════════════════════════════════════════════════════════════════
; A copy is made a step each frame (HOST_COPYSTART, HOST_COPYSTEP): so many bytes, then the screen again. One
; that is made in its first step shows nothing. One that takes longer has a box in the middle of the screen: the
; file at hand, a bar and how far it is in percent, which file of how many and how many are left, how much of
; how much, and Stop (Esc, or the box's close button), which ends the copy and removes what was made of the
; file or folder at hand.
; Several files copied one after the other (pasted, or dragged) are counted first (copy_plan), so that the box
; tells of all of them; it goes away when the last is made (copy_done).
; From a drive set to be as slow as it was (the Control Panel's Drives: a disk's and a CD's, or the hard drive):
; no more bytes a frame than the drive gave, drive A heard reading all the while, and a second button, Full
; Speed, for the rest.
; At the end of the code, as Print's sheet is: called by jsr.

CP_W            equ     360                     ; the box's inside
CP_H            equ     112
CP_X            equ     16
CP_NAME_Y       equ     12                      ; "Copying README.TXT"
CP_BAR_Y        equ     34                      ; the bar, and the percent after it
CP_BAR_W        equ     (CP_W-(2*CP_X)-44)
CP_BAR_H        equ     12
CP_FILE_Y       equ     56                      ; "File 3 of 12, 10 left"
CP_SIZE_Y       equ     72                      ; "340 KB of 1.2 MB"
CP_BTN_W        equ     82                      ; Stop, and Full Speed before it
CP_BTN_H        equ     22
CP_BTN_X        equ     (CP_W-CP_BTN_W-CP_X)
CP_BTN_Y        equ     (CP_H-CP_BTN_H-10)
CP_FAST         equ     2*1024*1024             ; the most bytes a frame, at full speed

; The list A1's files (gather's) counted before they are copied one after the other: the box tells of all of them
copy_plan:
        movem.l d0/d3/d7/a0,-(sp)
        bsr     copy_clear
        moveq   #0,d7
.each:  cmp.w   (a1),d7
        bhs.s   .done
        move.w  d7,d0
        jsr     take                            ; → src_buf
        addq.w  #1,d7
        move.l  #src_buf,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1                  ; (only counted)
        move.l  #cp_plan,HOST+HOST_ARG2
        move.l  #HOST_COPYSTART,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bne.s   .each
        move.l  cp_plan,d0
        add.l   d0,cp_all
        move.l  cp_plan+8,d0
        add.l   d0,cp_all+4
        bra.s   .each
.done:  movem.l (sp)+,d0/d3/d7/a0
        rts

; The copies are made, or stopped: the box away, and nothing counted any more
copy_done:
        movem.l d0-d1/a0-a1,-(sp)
        moveq   #0,d0
        move.w  cp_win,d0
        beq.s   .none
        subq.w  #1,d0
        jsr     close_window
        clr.w   dirty
        jsr     compose
        jsr     draw_pointer
        jsr     let_go                          ; (a press on Stop: not one on what was under it)
        st      dirty
.none:  bsr     copy_clear
        movem.l (sp)+,d0-d1/a0-a1
        rts

copy_clear:
        clr.l   cp_all
        clr.l   cp_all+4
        clr.l   cp_done
        clr.l   cp_done+4
        clr.l   cp_now
        clr.l   cp_now+8
        clr.w   cp_win
        clr.w   cp_stop
        clr.w   cp_fast
        clr.w   cp_real
        rts

; A copy of src_buf as dst_buf (try_names'), a step each frame, with the box if it is not made at once
; → D0 = 0, or the host's error (ERR_EXISTS: something has that name). Stopped: an error, and cp_stop set,
; so that those after it are not copied either
copy_run:
        movem.l d1-d7/a0-a6,-(sp)
        moveq   #-1,d0
        tst.w   cp_stop
        bne     .out
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #dst_buf,HOST+HOST_ARG1
        move.l  #cp_plan,HOST+HOST_ARG2
        move.l  #HOST_COPYSTART,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        beq.s   .begun
        cmp.l   #ERR_BAD_CMD,d0                 ; (a host that does not know it: all at once, as it was)
        bne     .out
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #dst_buf,HOST+HOST_ARG1
        move.l  #HOST_COPY,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bra     .out
.begun: tst.l   cp_all                          ; not counted before: this one is all there is
        bne.s   .counted
        move.l  cp_plan,cp_all
        move.l  cp_plan+8,cp_all+4
        clr.l   cp_done
        clr.l   cp_done+4
.counted:
        clr.l   cp_now
        clr.l   cp_now+8
        bsr     cp_speed                        ; → D5 = the most bytes a frame
.step:  move.l  d5,HOST+HOST_ARG0
        move.l  #cp_now,HOST+HOST_ARG1
        move.l  #cp_name,HOST+HOST_ARG2
        move.l  #HOST_COPYSTEP,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     .out                            ; (it could not be copied: the host has ended it)
        beq.s   .made
        bsr     cp_show                         ; more of it: the box, and a frame
        bsr     cp_frame                        ; → D0 = 1 Stop, 2 Full Speed
        cmp.w   #1,d0
        beq.s   .stop
        cmp.w   #2,d0
        bne.s   .step
        clr.w   cp_slow
        move.w  #1,cp_fast                      ; (and those after it)
        move.l  #CP_FAST,d5
        move.l  #-1,cp_shown                    ; (drawn again: without that button)
        bra.s   .step
.stop:  move.l  #HOST_COPYSTOP,HOST+HOST_CMD
        move.w  #1,cp_stop
        moveq   #-1,d0
        bra.s   .out
.made:  move.l  cp_now+4,d0                     ; its files and bytes: copied
        add.l   d0,cp_done
        move.l  cp_now+12,d0
        add.l   d0,cp_done+4
        clr.l   cp_now
        clr.l   cp_now+8
        moveq   #0,d0
.out:   movem.l (sp)+,d1-d7/a0-a6
        rts

; → D5 = the most bytes a frame: all there is time for, or what the drive src_buf is on gave, if it is set to
; be as slow as it was (cp_slow: 1 drive A, 2 the CD, 3 the hard drive; 0 at full speed)
cp_speed:
        movem.l d0-d1/a0-a1,-(sp)
        clr.w   cp_slow
        move.l  #CP_FAST,d5
        tst.w   cp_fast                         ; (Full Speed was pressed: for the rest of them)
        bne.s   .done
        lea     src_buf,a0
        cmp.b   #'/',(a0)
        bne.s   .from
        addq.l  #1,a0
.from:  lea     txt_disk_dir,a1
        bsr.s   .under
        bne.s   .cd
        cmp.w   #1,rd_real                      ; (a real disk shown as it is: as slow as it is, and heard for itself)
        beq.s   .done
        moveq   #1,d0
        move.l  #DISK_FRAME,d1
        bra.s   .disk
.cd:    lea     txt_cd_dir,a1
        bsr.s   .under
        bne.s   .hard
        moveq   #2,d0
        move.l  #CD_FRAME,d1
.disk:  btst    #1,disk_set
        beq.s   .done
        bra.s   .slow
.hard:  btst    #2,disk_set
        beq.s   .done
        moveq   #3,d0
        move.l  #HD_FRAME,d1
.slow:  move.w  d0,cp_slow
        move.l  d1,d5
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts
.under: movem.l d0/a0,-(sp)                     ; Z set if the path A0 begins as A1 does
.same:  move.b  (a1)+,d0
        beq.s   .is
        cmp.b   (a0)+,d0
        beq.s   .same
        moveq   #1,d0
        bra.s   .isnt
.is:    cmp.w   d0,d0
.isnt:  movem.l (sp)+,d0/a0
        rts

; → D0 = how far the copies are, 0–100 (by their bytes), D1 = the file at hand (from 1), D2 = the files in all
cp_far: tst.w   cp_real                         ; (a real disk: by its tracks; D1 = all that the box tells)
        beq.s   .copy
        move.l  rd_state,d0
        move.l  rd_state+4,d2
        bne.s   .tracks
        moveq   #1,d2
.tracks:
        mulu.w  #100,d0
        divu.w  d2,d0
        and.l   #$FFFF,d0
        cmp.w   #100,d0
        bls.s   .whole
        moveq   #100,d0
.whole: move.l  rd_state+12,d1
        ror.l   #4,d1
        add.l   rd_state+8,d1
        lsl.l   #8,d1
        add.l   rd_state,d1
        rts
.copy:  move.l  cp_done+4,d0
        add.l   cp_now+8,d0
        move.l  cp_all+4,d2
        lsr.l   #7,d0                           ; (so that a hundred times as much is a long still)
        lsr.l   #7,d2
        bne.s   .some
        moveq   #1,d2
.some:  mulu.l  #100,d0
        divu.l  d2,d0
        cmp.l   #100,d0
        bls.s   .far
        moveq   #100,d0
.far:   move.l  cp_done,d1
        add.l   cp_now,d1
        move.l  cp_all,d2
        cmp.l   d2,d1
        bhs.s   .last
        addq.l  #1,d1
.last:  rts

; The box: opened if it is not there yet, and drawn again when what it tells has changed
cp_show:
        movem.l d0-d4/a0,-(sp)
        tst.w   cp_win
        bne.s   .open
        moveq   #ALERT_COPY,d1
        move.w  #CP_W+2,d2
        move.w  #CP_H+TITLE_H+1,d3
        jsr     new_alert
        jsr     front
        bmi.s   .done
        move.l  d0,d4
        jsr     win_ptr
        cmp.w   #KIND_ALERT,W_KIND(a0)          ; (no window to be had: copied without it)
        bne.s   .done
        cmp.w   #ALERT_COPY,W_VIEW(a0)
        bne.s   .done
        addq.w  #1,d4
        move.w  d4,cp_win
        move.w  #1,cp_held                      ; (the mouse's button: let go first)
        move.l  #-1,cp_shown
.open:  bsr     cp_far
        cmp.l   cp_shown,d0
        bne.s   .draw
        cmp.l   cp_shown+4,d1
        beq.s   .done
.draw:  move.l  d0,cp_shown
        move.l  d1,cp_shown+4
        moveq   #0,d0
        move.w  cp_win,d0
        subq.w  #1,d0
        jsr     win_ptr
        jsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d4/a0
        rts

; A frame while a copy goes on: the drive heard, the pointer where the mouse is, the box's buttons and Esc
; → D0 = 0, 1 Stop (its button, or Esc), 2 Full Speed
cp_frame:
        movem.l d1-d7/a0-a4,-(sp)
        moveq   #0,d7
        rom     ROM_WAITVBL
        addq.l  #1,frame
        jsr     mouse_place
        jsr     power_poll                      ; (the power button: kept for the main loop)
        cmp.w   #1,cp_slow                      ; drive A, as slow as it was: heard reading all the while
        bne.s   .heard
        tst.w   disk_snd
        bne.s   .heard
        moveq   #0,d4
        jsr     disk_read
.heard: jsr     disk_sound
.chars: tst.l   INP+INP_CHAR                    ; (typed: nobody's)
        bne.s   .chars
.key:   move.l  INP+INP_KEY,d0
        beq.s   .mouse
        bpl.s   .key                            ; (let go: no matter)
        and.l   #$FFFF,d0
        cmp.w   #KEY_ESC,d0
        bne.s   .key
        moveq   #1,d7
        bra.s   .key
.mouse: btst    #0,INP+INP_MOUSE_BTN+1
        bne.s   .down
        clr.w   cp_held
        bra     .shown
.down:  tst.w   cp_held                         ; (held: the press was before)
        bne     .shown
        move.w  #1,cp_held
        moveq   #0,d0
        move.w  cp_win,d0
        beq     .shown
        subq.w  #1,d0
        jsr     win_ptr
        move.w  mouse_x,d5                      ; the pointer in the box
        sub.w   W_X(a0),d5
        subq.w  #1,d5
        ext.l   d5
        move.w  mouse_y,d6
        sub.w   W_Y(a0),d6
        sub.w   #TITLE_H,d6
        ext.l   d6
        bpl.s   .inside                         ; (its close button, in the title bar: Stop)
        cmp.l   #-TITLE_H,d6
        blt     .shown
        cmp.l   #26,d5
        bhs     .shown
        moveq   #1,d7
        bra     .shown
.inside:
        move.l  #CP_BTN_X,d1
        moveq   #CP_BTN_Y,d2
        moveq   #CP_BTN_W,d3
        moveq   #CP_BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .other
        moveq   #1,d7
        bra     .shown
.other: tst.w   cp_slow
        beq     .shown
        move.l  #CP_BTN_X-CP_BTN_W-8,d1
        rom     ROM_GUIHIT
        tst.l   d0
        beq     .shown
        moveq   #2,d7
.shown: tst.w   dirty
        beq.s   .still
        clr.w   dirty
        jsr     compose
.still: jsr     draw_pointer
        move.l  d7,d0
        movem.l (sp)+,d1-d7/a0-a4
        rts

; The box drawn, on its window A3's inside (render_alert's)
cp_draw:
        tst.w   cp_real
        beq.s   .copy
        jmp     rd_draw
.copy:  movem.l d0-d7/a0-a2,-(sp)
        jsr     app_canvas
        lea     cp_text,a1                      ; the file at hand
        lea     txt_cp_copying,a0
        jsr     copy_str
        lea     cp_name,a0
        moveq   #CP_NAMES-1,d0                  ; (as much of its name as there is room for)
.name:  move.b  (a0)+,(a1)+
        dbeq    d0,.name
        beq.s   .named
        tst.b   (a0)                            ; (all of it, just)
        bne.s   .cut
        clr.b   (a1)
        bra.s   .named
.cut:   move.b  (a0),d1                         ; (cut between two letters, not in one)
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .whole
.back:  move.b  -(a1),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .back
.whole: move.b  #'.',(a1)+
        move.b  #'.',(a1)+
        move.b  #'.',(a1)+
        clr.b   (a1)
.named: lea     cp_text,a0
        moveq   #CP_X,d0
        moveq   #CP_NAME_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        bsr     cp_far
        move.l  d0,d6                           ; D6 = how far, D7 = the file, D5 = of so many
        move.l  d1,d7
        move.l  d2,d5
        bsr     cp_bar
        lea     cp_text,a1                      ; which file of how many, and how many are left
        lea     txt_cp_file,a0
        jsr     copy_str
        move.l  d7,d0
        jsr     put_number
        lea     txt_cp_of,a0
        jsr     copy_str
        move.l  d5,d0
        jsr     put_number
        lea     txt_cp_comma,a0
        jsr     copy_str
        move.l  cp_all,d0
        sub.l   cp_done,d0
        sub.l   cp_now,d0
        bpl.s   .left
        moveq   #0,d0
.left:  jsr     put_number
        lea     txt_cp_left,a0
        jsr     copy_str
        lea     cp_text,a0
        moveq   #CP_X,d0
        moveq   #CP_FILE_Y,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        jsr     draw_text
        lea     cp_text,a1                      ; how much of how much
        move.l  cp_done+4,d0
        add.l   cp_now+8,d0
        jsr     format_size
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        lea     txt_cp_of,a0
        jsr     copy_str
        move.l  cp_all+4,d0
        jsr     format_size
        lea     cp_text,a0
        moveq   #CP_X,d0
        moveq   #CP_SIZE_Y,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
        lea     txt_cp_stop,a0                  ; Stop, and Full Speed before it while the drive is slow
        move.l  #CP_BTN_X,d1
        moveq   #CP_BTN_Y,d2
        moveq   #CP_BTN_W,d3
        moveq   #CP_BTN_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        tst.w   cp_slow
        beq.s   .done
        lea     txt_s_dfast,a0
        move.l  #CP_BTN_X-CP_BTN_W-8,d1
        rom     ROM_GUIBUTTON
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The bar, filled as far as D6 (0–100), and that in percent after it
cp_bar: movem.l d0-d4/a0-a1,-(sp)
        moveq   #CP_X,d0                        ; the bar
        moveq   #CP_BAR_Y,d1
        move.w  #CP_BAR_W,d2
        moveq   #CP_BAR_H,d3
        moveq   #C_TRACK,d4
        jsr     fill_rect
        moveq   #C_BORDERDARK,d4
        jsr     frame_rect
        move.l  d6,d0
        mulu.w  #CP_BAR_W-2,d0
        divu.w  #100,d0
        move.w  d0,d2
        beq.s   .empty
        moveq   #CP_X+1,d0
        moveq   #CP_BAR_Y+1,d1
        moveq   #CP_BAR_H-2,d3
        moveq   #C_ACCENT,d4
        jsr     fill_rect
.empty: lea     cp_text,a1
        move.l  d6,d0
        jsr     put_number
        move.b  #' ',(a1)+
        move.b  #'%',(a1)+
        clr.b   (a1)
        lea     cp_text,a0
        move.w  #CP_X+CP_BAR_W+8,d0
        moveq   #CP_BAR_Y+1,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        jsr     draw_text
        movem.l (sp)+,d0-d4/a0-a1
        rts

; → A0 = the box's title
cp_title:
        lea     txt_cp_title,a0
        tst.w   cp_real
        beq.s   .copy
        lea     txt_rd_title,a0
.copy:  rts

CP_NAMES        equ     34                      ; a name's bytes shown, at most

txt_cp_title:   dc.b    "Copy",0
txt_cp_copying: dc.b    "Copying ",0
txt_cp_file:    dc.b    "File ",0
txt_cp_of:      dc.b    " of ",0
txt_cp_comma:   dc.b    ", ",0
txt_cp_left:    dc.b    " left",0
txt_cp_stop:    dc.b    "Stop",0
        even
