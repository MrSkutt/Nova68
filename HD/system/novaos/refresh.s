; Refresh (View → Refresh, Cmd+U, the right button's menu in a folder), and the folders shown read again by
; themselves when something else than NovaOS changes what is in them: a file saved by a program, or put in the
; drive's folder on the computer it is on. What is chosen in them is so still, and they are scrolled as they were.

KEY_U           equ     $18                     ; (Cmd+U: Cmd+R is the machine's window's, a recording)
WATCH_FRAMES    equ     16                      ; so often one of them is looked at, in turn

; Every folder window read again
refresh_folders:
        movem.l d0-d2/a0/a3,-(sp)
        moveq   #0,d2
.win:   bsr.s   folder_win
        bne.s   .next
        bsr     refresh_window
.next:  addq.w  #1,d2
        cmp.w   #MAX_WIN,d2
        blo.s   .win
        jsr     check_trash
        st      dirty
        movem.l (sp)+,d0-d2/a0/a3
        rts

; Is window D2 a folder's? → Z set, A3 it
folder_win:
        move.l  d0,-(sp)
        move.l  d2,d0
        jsr     win_ptr
        move.l  (sp)+,d0
        move.l  a0,a3
        cmp.w   #1,W_FLAGS(a3)
        bne.s   .no
        cmp.w   #KIND_FOLDER,W_KIND(a3)
.no:    rts

; Each frame: now and then the next of the folders shown looked at, and read again if what is in it changed;
; not while something is done with them (the button down, a menu, a name being typed)
folder_watch:
        movem.l d0-d3/a0/a3,-(sp)
        moveq   #WATCH_FRAMES-1,d0
        and.l   frame,d0
        bne     .done
        tst.w   buttons
        bne     .done
        tst.l   edit_pending
        bne.s   .done
        tst.w   menu_open
        bpl.s   .done
        tst.w   edit_win
        bpl.s   .done
        tst.w   anim_win
        bpl.s   .done
        moveq   #MAX_WIN-1,d3
        moveq   #0,d2
        move.w  watch_win,d2
.next:  addq.w  #1,d2
        cmp.w   #MAX_WIN,d2
        blo.s   .one
        moveq   #0,d2
.one:   bsr.s   folder_win
        beq.s   .look
        dbf     d3,.next
        bra.s   .done
.look:  move.w  d2,watch_win
        lea     W_PATH(a3),a0
        move.l  a0,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_DIRSTAMP,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   W_STAMP(a3),d0
        beq.s   .done
        tst.l   d0
        bpl.s   .again
        cmp.l   #ERR_NOT_FOUND,d0               ; (gone: closed; it cannot be told: left as it is)
        bne.s   .done
.again: bsr.s   refresh_window
        jsr     check_trash
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; Folder window A3, number D2, read again and drawn, those chosen in it kept by name; closed if the folder is gone
refresh_window:
        movem.l d0-d5/a0-a2,-(sp)
        lea     sel_name,a1
        clr.b   (a1)
        move.w  W_SEL(a3),d0
        bmi.s   .marks
        jsr     entry_name
        jsr     copy_str
.marks: lea     kept_marks,a2                   ; the others chosen: their names, summed
        moveq   #0,d3                           ; D3 how many
        moveq   #0,d0
.mark:  cmp.w   W_COUNT(a3),d0
        bhs.s   .read
        move.w  d0,d1
        lsr.w   #3,d1
        lea     W_MARK(a3),a0
        btst    d0,(a0,d1.w)
        beq.s   .mnext
        bsr.s   .sum
        move.l  d1,(a2)+
        addq.w  #1,d3
.mnext: addq.w  #1,d0
        bra.s   .mark
.read:  move.l  a3,a0
        jsr     load_folder
        bpl.s   .there
        move.l  d2,d0
        jsr     close_window
        bra.s   .done
.there: lea     sel_name,a0
        jsr     find_entry
        move.w  d0,W_SEL(a3)
        tst.w   d3
        beq.s   .draw
        moveq   #0,d0
.again: cmp.w   W_COUNT(a3),d0
        bhs.s   .draw
        bsr.s   .sum
        lea     kept_marks,a2
        move.w  d3,d4
        subq.w  #1,d4
.same:  cmp.l   (a2)+,d1
        dbeq    d4,.same
        bne.s   .anext
        move.w  d0,d5
        lsr.w   #3,d5
        lea     W_MARK(a3),a0
        bset    d0,(a0,d5.w)
.anext: addq.w  #1,d0
        bra.s   .again
.draw:  move.l  a3,a0
        jsr     render_window
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts
; Entry D0's name summed → D1
.sum:   movem.l d0/d2,-(sp)
        jsr     entry_name
        moveq   #0,d1
        moveq   #0,d2
.letter:
        move.b  (a0)+,d2
        beq.s   .summed
        rol.l   #5,d1
        add.l   d2,d1
        mulu.l  #$01000193,d1
        bra.s   .letter
.summed:
        movem.l (sp)+,d0/d2
        rts
