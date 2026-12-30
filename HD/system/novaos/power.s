; The machine's power button, and Shut Down. Closing the machine's window is its power button
; (HOST_POWER): NovaOS asks for it each frame, so the window stays when it is closed and the press
; is NovaOS's to answer. It asks first, as NovaOS → Shut Down... does: Shut Down (Return) has
; every app save what it must (EV_LEAVE), keeps the windows as they are (novaos.cfg) and switches
; the machine off; Cancel (Esc) leaves it on. A host that does not switch it off (an older one)
; leaves NovaOS as it was.

; The button asked for: each frame, and while an alert or Print's sheet waits (a press then is
; kept until NovaOS's own loop goes on)
power_poll:
        move.l  #POWER_BUTTON,HOST+HOST_ARG0
        move.l  #HOST_POWER,HOST+HOST_CMD
        cmp.l   #1,HOST+HOST_RESULT
        bne.s   .not
        move.w  #1,power_pending
.not:   rts

; Another program is to start in NovaOS's place: the button, and the keys with Cmd, the machine's window's again
power_leave:
        move.l  #POWER_LEAVE,HOST+HOST_ARG0
        move.l  #HOST_POWER,HOST+HOST_CMD
        rts

; In the main loop: the button asked for, and a press of it answered
power_check:
        bsr.s   power_poll
        tst.w   power_pending
        beq.s   .done
        clr.w   power_pending
        bsr.s   shut_ask
.done:  rts

; Shut Down, asked about first
shut_ask:
        movem.l d0-d1/a0-a2,-(sp)
        moveq   #-1,d0                          ; (a menu open as the button was pressed: shut)
        jsr     open_menu
        lea     txt_shut_ask,a0
        lea     txt_shut_buttons,a1
        lea     txt_shut_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT
        cmp.l   #1,d0
        bne.s   .stay
        jsr     leave_apps                      ; every app saves what it must …
        jsr     save_cfg                        ; … and the windows are kept as they are
        move.l  #POWER_OFF,HOST+HOST_ARG0       ; (the host closes the machine when this frame is done)
        move.l  #HOST_POWER,HOST+HOST_CMD
        bra.s   .done
.stay:  move.l  #POWER_STAY,HOST+HOST_ARG0
        move.l  #HOST_POWER,HOST+HOST_CMD
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

txt_shut_title: dc.b    "Shut down NovaOS?",0
txt_shut_ask:   dc.b    "The apps save their work, and the windows open again as they are next time.",0
txt_shut_buttons:
                dc.b    "Shut Down|Cancel",0
        even
