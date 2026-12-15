; ════════════════════════════════════════════════════════════════════════
; The volume: the speaker in the menu bar, and its menu (the sound chip's mixer's master)
; ════════════════════════════════════════════════════════════════════════

; The speaker at x D0 of the bar: its waves as loud as the master is, a cross when all is muted; on
; the accent when its menu is open
draw_speaker:
        movem.l d0-d7,-(sp)
        move.w  d0,d7
        moveq   #C_TEXT,d6
        tst.w   vol_open
        beq.s   .plain
        subq.w  #4,d0
        moveq   #0,d1
        moveq   #VOL_W+8,d2
        moveq   #MENU_H-1,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        moveq   #C_WHITE,d6
.plain: move.w  d6,d4
        move.w  d7,d0                           ; its box …
        moveq   #8,d1
        moveq   #3,d2
        moveq   #5,d3
        bsr     fill_rect
        moveq   #0,d5                           ; … and its cone, a pixel taller each way a column
.cone:  move.w  d7,d0
        addq.w  #3,d0
        add.w   d5,d0
        moveq   #8,d1
        sub.w   d5,d1
        moveq   #1,d2
        moveq   #5,d3
        add.w   d5,d3
        add.w   d5,d3
        bsr     fill_rect
        addq.w  #1,d5
        cmp.w   #4,d5
        blo.s   .cone
        move.l  AUD+AUD_GLOBAL+AUD_MIX_MASTER_FLAGS,d0
        btst    #0,d0
        bne.s   .muted
        move.l  AUD+AUD_GLOBAL+AUD_MIX_MASTER,d5
        swap    d5                              ; (whole percent)
        moveq   #1,d2
        tst.w   d5
        beq.s   .done
        move.w  d7,d0                           ; a wave for some, two for more, three for most
        add.w   #9,d0
        moveq   #8,d1
        moveq   #5,d3
        bsr     fill_rect
        cmp.w   #34,d5
        blo.s   .done
        addq.w  #2,d0
        moveq   #6,d1
        moveq   #9,d3
        bsr     fill_rect
        cmp.w   #67,d5
        blo.s   .done
        addq.w  #2,d0
        moveq   #4,d1
        moveq   #13,d3
        bsr     fill_rect
        bra.s   .done
.muted: tst.w   vol_open                        ; a cross
        bne.s   .white
        moveq   #C_RED,d4
.white: moveq   #1,d2
        moveq   #1,d3
        moveq   #0,d5
.cross: move.w  d7,d0
        add.w   #9,d0
        add.w   d5,d0
        moveq   #8,d1
        add.w   d5,d1
        subq.w  #1,d1
        bsr     fill_rect
        move.w  d7,d0
        add.w   #14,d0
        sub.w   d5,d0
        bsr     fill_rect
        addq.w  #1,d5
        cmp.w   #6,d5
        blo.s   .cross
.done:  movem.l (sp)+,d0-d7
        rts

; Is x D0 on the bar the speaker? → Z set if so
speaker_at:
        movem.l d0-d1,-(sp)
        move.w  vol_x,d1
        subq.w  #4,d1
        cmp.w   d1,d0
        blt.s   .no
        add.w   #VOL_W+8,d1
        cmp.w   d1,d0
        bge.s   .no
        cmp.w   d0,d0
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d1
        rts

; The volume's menu, under the speaker: its slider, Mute, the mixer
open_volume:
        move.l  d0,-(sp)
        move.l  #vol_items,ctx_items
        move.w  vol_x,d0
        add.w   #VOL_W+4-VOL_MENU_W,d0
        move.w  d0,ctx_at_x
        move.w  #MENU_H-1,ctx_at_y
        clr.w   ctx_flip
        move.w  #VOL_MENU_W,ctx_minw
        clr.w   ctx_held
        clr.w   ctx_app
        moveq   #MENUS,d0
        jsr     open_menu
        move.w  #1,vol_open
        bsr     render_bar
        st      dirty
        move.l  (sp)+,d0
        rts

; The slider in the volume's menu, in the row at D6 of the menu's canvas: its track, lit as far as
; the master's fader, and its knob there
draw_vol_slider:
        movem.l d0-d7,-(sp)
        move.w  d6,d7
        moveq   #14,d0                          ; the track
        move.w  d7,d1
        addq.w  #ITEM_H/2-1,d1
        move.w  menu_mw,d2
        sub.w   #28,d2
        move.w  d2,d6                           ; (its length)
        moveq   #3,d3
        moveq   #C_TRACK,d4
        bsr     fill_rect
        move.l  AUD+AUD_GLOBAL+AUD_MIX_MASTER,d0
        bsr     fader_pos                       ; → D0, 0–1000
        mulu.w  d6,d0
        divu.w  #1000,d0
        move.w  d0,d5                           ; the knob's place on it
        moveq   #14,d0                          ; lit up to it
        move.w  d5,d2
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        moveq   #14-5,d0                        ; the knob: a box with an edge
        add.w   d5,d0
        move.w  d7,d1
        addq.w  #2,d1
        moveq   #10,d2
        moveq   #ITEM_H-4,d3
        moveq   #C_BORDER,d4
        bsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        movem.l (sp)+,d0-d7
        rts

; The volume's slider pressed or held: the master's fader where the pointer is on it
volume_at_pointer:
        movem.l d0-d2/a2,-(sp)
        bsr     measure_menu
        move.w  mouse_x,d0
        sub.w   menu_left,d0
        sub.w   #14,d0
        bpl.s   .left
        moveq   #0,d0
.left:  move.w  menu_mw,d1
        sub.w   #28,d1
        cmp.w   d1,d0
        ble.s   .right
        move.w  d1,d0
.right: mulu.w  #1000,d0
        divu.w  d1,d0
        and.l   #$FFFF,d0
        bsr     fader_gain                      ; → D0
        move.l  d0,AUD+AUD_GLOBAL+AUD_MIX_MASTER
        bsr     render_menu
        bsr     render_bar
        st      dirty
        movem.l (sp)+,d0-d2/a2
        rts

; A fader's place D0 (0–1000) → D0 its gain, percent in 16.16, as a real fader's: the square of its
; place, so the quiet end has room
fader_gain:
        mulu.l  d0,d0                           ; ≤ 1 000 000
        lsl.l   #8,d0                           ; × 256 …
        divu.l  #625,d0                         ; … / 625, × 16: (place / 1000)² × 100 << 16
        lsl.l   #4,d0
        rts

; A gain D0 (percent in 16.16) → D0 its fader's place, 0–1000
fader_pos:
        movem.l d1-d3,-(sp)
        cmp.l   #100<<16,d0
        bls.s   .in
        move.l  #100<<16,d0
.in:    lsr.l   #4,d0                           ; (place / 1000)² = gain / 100: place² = gain × 625 / 4096
        mulu.l  #625,d0
        lsr.l   #8,d0
        moveq   #0,d1                           ; its square root, a bit at a time
        move.l  #1<<30,d2
.bit:   cmp.l   d0,d2
        bls.s   .go
        lsr.l   #2,d2
        bne.s   .bit
        bra.s   .root
.go:    move.l  d1,d3
        add.l   d2,d3
        cmp.l   d3,d0
        blo.s   .no
        sub.l   d3,d0
        lsr.l   #1,d1
        add.l   d2,d1
        bra.s   .next
.no:    lsr.l   #1,d1
.next:  lsr.l   #2,d2
        bne.s   .go
.root:  move.l  d1,d0
        cmp.l   #1000,d0
        bls.s   .done
        move.l  #1000,d0
.done:  movem.l (sp)+,d1-d3
        rts

; ── The mixer in novaos.cfg ──────────────────────────────────────────────

; Its master's fader and flags, then each strip's, written at A1 (moved on)
mix_save:
        movem.l d0/a0,-(sp)
        lea     AUD+AUD_GLOBAL,a0
        move.l  AUD_MIX_MASTER(a0),(a1)+
        move.l  AUD_MIX_MASTER_FLAGS(a0),(a1)+
        lea     AUD_MIX_STRIP(a0),a0
        moveq   #MIX_STRIPS-1,d0
.strip: move.l  MIX_GAIN(a0),(a1)+
        move.l  MIX_FLAGS(a0),(a1)+
        lea     MIX_STRIP_SIZE(a0),a0
        dbf     d0,.strip
        movem.l (sp)+,d0/a0
        rts

; … read from A1 (moved on) into the mixer
mix_load:
        movem.l d0/a0,-(sp)
        lea     AUD+AUD_GLOBAL,a0
        move.l  (a1)+,AUD_MIX_MASTER(a0)
        move.l  (a1)+,AUD_MIX_MASTER_FLAGS(a0)
        lea     AUD_MIX_STRIP(a0),a0
        moveq   #MIX_STRIPS-1,d0
.strip: move.l  (a1)+,MIX_GAIN(a0)
        move.l  (a1)+,MIX_FLAGS(a0)
        lea     MIX_STRIP_SIZE(a0),a0
        dbf     d0,.strip
        movem.l (sp)+,d0/a0
        rts

; The mixer as it is now: what novaos.cfg has (mix_seen)
mix_seen_now:
        move.l  a1,-(sp)
        lea     mix_seen,a1
        bsr     mix_save
        move.l  (sp)+,a1
        rts

; Twice a second: the mixer changed (here, or by the mixer, or a program) → novaos.cfg written again,
; and the speaker drawn as it is
mix_watch:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  frame,d0
        and.w   #31,d0
        bne.s   .done
        lea     mix_now,a1                      ; (as it is now, beside what was kept)
        bsr     mix_save
        lea     mix_now,a0
        lea     mix_seen,a1
        move.w  #MIX_CFG/4-1,d0
.cmp:   cmpm.l  (a0)+,(a1)+
        bne.s   .changed
        dbf     d0,.cmp
        bra.s   .done
.changed:
        bsr     mix_seen_now
        st      cfg_dirty
        bsr     render_bar
        st      dirty
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

        data
vol_items:
        dc.w    ACT_VOLUME
        dc.l    empty
        dc.w    0
        dc.l    0
        dc.w    ACT_MUTE
        dc.l    txt_mute
        dc.w    ACT_MIXER
        dc.l    txt_mixer
        dc.w    -1
        text
