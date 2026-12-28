; An app that cannot be opened says why, where NovaOS only beeped: there is no room for it in the
; memory that is left (a third window of a large app's), or no window left. open_app notes the reason
; and the app's file (cannot_note); the main loop shows the box when it comes to it (cannot_check), so
; it is never asked in the middle of something else — an app's answer, the windows opened at the start.

; Where open_app gives up: the reason D0 (1 no room in memory, 2 no window) and the app A2 (its path)
; kept for the box
cannot_note:
        movem.l d1/a0-a1,-(sp)
        move.w  d0,cannot_why
        move.l  a2,a0                           ; its file's name: what is after the last /
        move.l  a2,a1
.find:  move.b  (a1)+,d1
        beq.s   .found
        cmp.b   #'/',d1
        bne.s   .find
        move.l  a1,a0
        bra.s   .find
.found: lea     cannot_title,a1
        moveq   #39,d1                          ; (40 letters of it at most)
.name:  tst.b   (a0)
        beq.s   .named
        move.b  (a0)+,(a1)+
        dbf     d1,.name
.named: lea     txt_cannot_title,a0
.rest:  move.b  (a0)+,(a1)+
        bne.s   .rest
        movem.l (sp)+,d1/a0-a1
        rts

; In the main loop: the box, if an app could not be opened since it was last here
cannot_check:
        tst.w   cannot_why
        beq.s   .done
        movem.l d0-d1/a0-a2,-(sp)
        lea     txt_cannot_memory,a0
        cmp.w   #1,cannot_why
        beq.s   .say
        lea     txt_cannot_windows,a0
.say:   clr.w   cannot_why
        sub.l   a1,a1                           ; (OK)
        lea     cannot_title,a2
        moveq   #ALERT_WARNING,d1
        rom     ROM_ALERT
        movem.l (sp)+,d0-d1/a0-a2
.done:  rts

txt_cannot_title:
                dc.b    " cannot be opened",0
txt_cannot_memory:
                dc.b    "There is not room for it in the memory that is left. Close an app or a window you do not need, and open it again.",0
txt_cannot_windows:
                dc.b    "NovaOS has no window left for it. Close a window, and open it again.",0
        even
