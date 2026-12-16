; ════════════════════════════════════════════════════════════════════════
; The Apps menu's names: an app's own title, read from its file
; ════════════════════════════════════════════════════════════════════════

; The app at the path A0: its title (APP_TITLE) into A1, 26 letters at most, when its file has it
; (in its text or data: not one it makes as it runs, in its BSS); else A1 as it was
app_title:
        movem.l d0-d5/a0-a2,-(sp)
        move.l  a1,a2
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .done
        move.l  d0,d4
        move.l  d4,d1
        lea     app_peek,a0
        moveq   #28+APP_TITLE+4,d2              ; its header, and the app's to its title
        rom     ROM_READ
        cmp.l   d2,d0
        bne     .close
        cmp.w   #$601A,app_peek
        bne     .close
        cmp.l   #"NAPP",app_peek+28
        bne     .close
        move.l  app_peek+2,d5                   ; its text and data
        add.l   app_peek+6,d5
        move.l  app_peek+28+APP_TITLE,d3        ; (from its text's start)
        cmp.l   #APP_HEADER,d3
        blo     .close
        cmp.l   d5,d3
        bhs     .close
        move.l  d4,d1
        move.l  d3,d2
        add.l   #28,d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        tst.l   d0
        bmi     .close
        move.l  d4,d1
        lea     app_title_buf,a0
        moveq   #26,d2
        rom     ROM_READ
        tst.l   d0
        ble     .close
        lea     app_title_buf,a0
        clr.b   (a0,d0.l)
        tst.b   (a0)
        beq     .close
.copy:  move.b  (a0)+,(a2)+
        bne.s   .copy
.close: move.l  d4,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts
