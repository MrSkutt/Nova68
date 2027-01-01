; ════════════════════════════════════════════════════════════════════════
; The Control Panel: the look, the accent, the desktop's colours and picture (Appearance); the
; double-click, the Dock, the picture tube, the monitor, the screen (General); whether the disk
; drives are heard, and whether they are as slow as they were (Drives)
; ════════════════════════════════════════════════════════════════════════

; Every setting put into effect: at the start, after novaos.cfg
apply_settings:
        jsr     disk_check                      ; (a disk left in the drive)
        jsr     apply_look                      ; the look, and the accent on it
        jsr     build_list                      ; the desktop's colours
        bsr     apply_dclick
        bsr     apply_screen
        bsr     load_desk_pic
        rts

; The accent colour (9) from swatch number accent, and its light (10): look_mix percent of it on
; the window's colour (2), as the look has it
apply_accent:
        movem.l d0-d5/a0,-(sp)
        move.w  accent,d0
        add.w   #C_SWATCH0,d0
        lsl.w   #2,d0
        lea     VID+VID_PALETTE,a0              ; (as shown: the last may be the look's own)
        move.l  (a0,d0.w),d0                    ; $AARRGGBB
        move.l  d0,VID+VID_PALETTE+(C_ACCENT*4)
        moveq   #0,d5                           ; how far it goes to the window's: 64ths
        move.w  look_mix,d5
        mulu.w  #64,d5
        divu.w  #100,d5
        neg.w   d5
        add.w   #64,d5
        moveq   #0,d2
        moveq   #16,d3
.part:  move.l  d0,d1                           ; each part a + (w − a) · that / 64
        lsr.l   d3,d1
        and.l   #$FF,d1
        move.l  VID+VID_PALETTE+(C_WHITE*4),d4
        lsr.l   d3,d4
        and.l   #$FF,d4
        sub.w   d1,d4
        muls.w  d5,d4
        asr.l   #6,d4
        add.l   d4,d1
        and.l   #$FF,d1
        lsl.l   d3,d1
        or.l    d1,d2
        subq.w  #8,d3
        bpl.s   .part
        or.l    #$FF000000,d2
        move.l  d2,VID+VID_PALETTE+(C_ACCENTLIGHT*4)
        movem.l (sp)+,d0-d5/a0
        rts

; The frames between the clicks of a double-click, from dclick (slow, medium, fast)
apply_dclick:
        movem.l d0/a0,-(sp)
        move.w  dclick,d0
        lsl.w   #2,d0
        lea     dclick_frames(pc),a0
        move.l  (a0,d0.w),double_time
        movem.l (sp)+,d0/a0
        rts
dclick_frames:
        dc.l    40,28,18

; The picture tube and the monitor: NovaOS's wish to the host, kept by the programs it starts
; unless they wish otherwise (0 for both: as the user chose)
apply_screen:
        movem.l d0/a0-a1,-(sp)
        move.w  tube,d0
        bne.s   .notuser
        move.w  #CRT_USER,VID+VID_CRT
        bra.s   .frame
.notuser:
        cmp.w   #1,d0
        bne.s   .look
        move.w  #CRT_OFF,VID+VID_CRT
        bra.s   .frame
.look:  subq.w  #2,d0
        mulu.w  #12,d0
        lea     tubes(pc),a0
        add.l   d0,a0
        lea     VID+VID_CRT_SCAN,a1
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.w  #CRT_ON,VID+VID_CRT
.frame: move.w  monitor,VID+VID_FRAME
        movem.l (sp)+,d0/a0-a1
        rts

; The host's looks, as percent: scanlines, curve, mask, vignette, brightness, softness
tubes:  dc.w    55,50,50,50,122,100             ; Standard
        dc.w    25,15,20,25,108,60              ; Subtle
        dc.w    75,30,70,40,135,70              ; Arcade monitor
        dc.w    60,90,60,90,128,100             ; Old TV
        dc.w    45,0,0,0,112,0                  ; Sharp and flat
tube_names:
        dc.l    txt_s_default,txt_s_off,txt_s_standard,txt_s_subtle,txt_s_arcade,txt_s_oldtv,txt_s_sharp
monitor_names:
        dc.l    txt_s_default,txt_s_none,txt_s_c64,txt_s_atari,txt_s_tv,txt_s_vga
dclick_names:
        dc.l    txt_s_slow,txt_s_medium,txt_s_fast
dock_names:
        dc.l    txt_s_always,txt_s_autohide
tab_names:
        dc.l    txt_p_appearance,txt_p_general,txt_p_drives
dsound_names:
        dc.l    txt_s_on,txt_s_off
dspeed_names:
        dc.l    txt_s_dfast,txt_s_dslow
dreal_names:
        dc.l    txt_s_dasked,txt_s_dputin
way_names:
        dc.l    txt_s_look,txt_s_shown,txt_s_held
screen_names:
        dc.l    txt_s_640,txt_s_1280,txt_s_480
screen_modes:
        dc.w    1,3,5                           ; the video chip's modes for them

; Segments, one chosen: D0, D1 their left top, D2 each one's width, D3 how many, D4 the one
; chosen, A0 their names (a table): the ROM's (ROM_GUISEGMENTS), the names one after another
draw_segments:
        movem.l d0-d5/a0-a2,-(sp)
        lea     line_buf,a1
        subq.w  #1,d3
.name:  move.l  (a0)+,a2
.copy:  move.b  (a2)+,(a1)+
        bne.s   .copy
        dbf     d3,.name
        clr.b   (a1)
        lea     line_buf,a0
        move.w  d4,d5
        ext.l   d5
        move.w  d2,d3
        moveq   #22,d4
        move.w  d1,d2
        move.w  d0,d1
        rom     ROM_GUISEGMENTS
        movem.l (sp)+,d0-d5/a0-a2
        rts

; The screen's size from novaos.cfg, before anything is made for it
early_screen:
        movem.l d0-d1/a0-a1,-(sp)
        clr.w   screen
        lea     txt_cfg,a0
        lea     cfg_buf,a1
        move.l  #CFG_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #18,d0
        blt.s   .done
        cmp.l   #"NOS5",cfg_buf
        beq.s   .sized
        cmp.l   #"NOS6",cfg_buf
        beq.s   .sized
        cmp.l   #"NOS7",cfg_buf
        beq.s   .sized
        cmp.l   #"NOS8",cfg_buf
        beq.s   .sized
        cmp.l   #"NOS9",cfg_buf
        beq.s   .sized
        cmp.l   #"NOSA",cfg_buf
        bne.s   .done
.sized: move.w  cfg_buf+16,d0
        cmp.w   #SCREENS,d0
        bhs.s   .done
        move.w  d0,screen
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; NovaOS again from its start, in the screen's new size: its windows kept (novaos.cfg), and all
; that is made for the screen made again
restart:
        bsr     anim_end
        bsr     leave_apps
        bsr     save_cfg
        rom     ROM_MUSICSTOP                   ; (a song an app plays: its room is made again)
        move.l  start_sp,sp
        clr.l   entry_kind
        lea     wins,a0
        moveq   #MAX_WIN-1,d0
.gone:  clr.w   W_FLAGS(a0)
        lea     W_SIZE(a0),a0
        dbf     d0,.gone
        clr.w   zcount
        clr.w   mini_count
        clr.w   dock_lit
        clr.w   drag
        clr.w   dragging
        clr.w   desk_sel
        clr.w   desk_hover
        clr.w   panel_lit
        clr.w   busy
        clr.l   edit_pending
        move.l  #3,entry_kind                   ; (NovaOS again: the windows as they were)
        jmp     again

; The desktop's picture (desk_pic) read into desk_pic_buf → desk_has, desk_pw, desk_ph; one that
; cannot be read is forgotten
load_desk_pic:
        movem.l d0-d1/a0-a1,-(sp)
        clr.w   desk_has
        tst.b   desk_pic
        beq     .done
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     desk_pic,a0
        bsr     copy_str
        lea     file_buf,a0
        move.l  png_file,a1
        move.l  #PIC_FILE_MAX,d1
        bsr     picture_load
        tst.l   d0
        ble.s   .fail
        move.l  png_file,a0
        move.l  desk_pic_buf,a1
        cmp.l   #$89504E47,(a0)                 ; \x89 P N G
        bne.s   .n68i
        jsr     png_decode
        bra.s   .decoded
.n68i:  cmp.l   #"N68I",(a0)
        bne.s   .fail
        bsr     n68i_decode
.decoded:
        tst.l   d0
        bmi.s   .fail
        move.w  d0,desk_ph
        beq.s   .fail                           ; (nothing in it)
        swap    d0
        move.w  d0,desk_pw
        beq.s   .fail
        move.w  #1,desk_has
        bsr     cover_size
        bra.s   .done
.fail:  clr.b   desk_pic
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; desk_pw × desk_ph → cov_w × cov_h (as large as covers the screen, its shape kept), cov_x, cov_y
; (how much of it is cut off at the left and the top); a small picture is tiled instead (desk_tiled),
; and one so long and narrow that it would be cut to almost nothing
COV_MAX         equ     32000
cover_size:
        movem.l d0-d2,-(sp)
        clr.w   desk_tiled
        move.w  scr_w,d0
        lsr.w   #1,d0
        cmp.w   desk_pw,d0
        blo.s   .cover
        move.w  scr_h,d0
        lsr.w   #1,d0
        cmp.w   desk_ph,d0
        blo.s   .cover
.tile:  move.w  #1,desk_tiled
        bra     .done
.cover: moveq   #0,d0
        move.w  desk_pw,d0
        mulu.w  scr_h,d0
        moveq   #0,d1
        move.w  desk_ph,d1
        mulu.w  scr_w,d1
        cmp.l   d1,d0
        bls.s   .bywidth
        move.w  scr_h,cov_h                     ; wider than the screen: as high as it
        moveq   #0,d2
        move.w  desk_ph,d2
        divu.l  d2,d0
        cmp.l   #COV_MAX,d0
        bhi.s   .tile
        move.w  d0,cov_w
        bra.s   .cut
.bywidth:
        move.w  scr_w,cov_w                     ; as wide as it
        moveq   #0,d2
        move.w  desk_pw,d2
        divu.l  d2,d1
        cmp.l   #COV_MAX,d1
        bhi.s   .tile
        move.w  d1,cov_h
.cut:   move.w  cov_w,d0
        sub.w   scr_w,d0
        asr.w   #1,d0
        move.w  d0,cov_x
        move.w  cov_h,d0
        sub.w   scr_h,d0
        asr.w   #1,d0
        move.w  d0,cov_y
.done:  movem.l (sp)+,d0-d2
        rts

; The desktop's picture in D0, D1, D2 × D3 on the canvas, as it is on the whole screen (tiled, or
; covering it): its see-through pixels leave what is there
draw_desk_pic:
        movem.l d0-d7/a0-a2,-(sp)
        tst.w   desk_has
        beq     .done
        move.l  cv_buf,a1
        moveq   #0,d4
        move.w  d1,d4
        mulu.w  cv_stride,d4
        add.l   d4,a1
        ext.l   d0
        add.l   d0,a1                           ; its top left
        moveq   #0,d4
        move.w  desk_pw,d4
        moveq   #0,d5
        move.w  desk_ph,d5
        lea     pic_cols,a0                     ; each column's column of the picture
        moveq   #0,d6
.col:   move.l  d6,d7                           ; where on the screen
        mulu.w  scr_w,d7
        divu.w  d2,d7
        and.l   #$FFFF,d7
        tst.w   desk_tiled
        beq.s   .ccover
        divu.w  d4,d7
        swap    d7
        bra.s   .cput
.ccover:
        add.w   cov_x,d7
        mulu.w  d4,d7
        divu.w  cov_w,d7
.cput:  move.w  d7,(a0)+
        addq.w  #1,d6
        cmp.w   d2,d6
        blo.s   .col
        moveq   #0,d6                           ; the rows
.row:   move.l  d6,d7
        mulu.w  scr_h,d7
        divu.w  d3,d7
        and.l   #$FFFF,d7
        tst.w   desk_tiled
        beq.s   .rcover
        divu.w  d5,d7
        swap    d7
        and.l   #$FFFF,d7
        bra.s   .rput
.rcover:
        add.w   cov_y,d7
        mulu.w  d5,d7
        divu.w  cov_h,d7
        and.l   #$FFFF,d7
.rput:  mulu.l  d4,d7
        move.l  desk_pic_buf,a2
        add.l   d7,a2                           ; its row of the picture
        lea     pic_cols,a0
        moveq   #0,d7
.px:    move.w  (a0)+,d0
        move.b  (a2,d0.w),d0
        beq.s   .clear
        move.b  d0,(a1,d7.w)
.clear: addq.w  #1,d7
        cmp.w   d2,d7
        blo.s   .px
        add.w   cv_stride,a1
        addq.w  #1,d6
        cmp.w   d3,d6
        blo.s   .row
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Theme D4's gradient in D0, D1, D2 × D3 on the canvas, dithered in the colour cube
draw_gradient:
        movem.l d0-d7/a0-a6,-(sp)
        exg     d0,d4
        move.l  a1,-(sp)
        bsr     theme_at
        move.l  a1,a4
        move.l  (sp)+,a1
        exg     d0,d4
        move.l  cv_buf,a0
        moveq   #0,d4
        move.w  d1,d4
        mulu.w  cv_stride,d4
        add.l   d4,a0
        ext.l   d0
        add.l   d0,a0                           ; the top left
        lea     dither,a2
        lea     4096(a2),a5
        lea     8192(a2),a6
        lea     grad4,a3
        moveq   #0,d7
.row:   moveq   #0,d0                           ; how far down, 0–255
        move.w  d7,d0
        lsl.l   #8,d0
        divu.w  d3,d0
        moveq   #0,d4                           ; its red, green and blue
        move.b  (a4),d4
        moveq   #0,d1
        move.b  3(a4),d1
        sub.w   d4,d1
        muls.w  d0,d1
        asr.l   #8,d1
        add.w   d1,d4
        moveq   #0,d5
        move.b  1(a4),d5
        moveq   #0,d1
        move.b  4(a4),d1
        sub.w   d5,d1
        muls.w  d0,d1
        asr.l   #8,d1
        add.w   d1,d5
        moveq   #0,d6
        move.b  2(a4),d6
        moveq   #0,d1
        move.b  5(a4),d1
        sub.w   d6,d1
        muls.w  d0,d1
        asr.l   #8,d1
        add.w   d1,d6
        lea     4(a3),a1                        ; the row's four colours, one for each column of the
        moveq   #3,d1                           ; Bayer matrix
.four:  move.w  d7,d0
        and.w   #3,d0
        lsl.w   #2,d0
        or.w    d1,d0
        lsl.w   #8,d0
        move.w  d1,-(sp)
        move.w  d0,d1
        add.w   d4,d1
        move.b  (a2,d1.w),-(a1)
        move.w  d0,d1
        add.w   d5,d1
        move.b  (a5,d1.w),d1
        add.b   d1,(a1)
        add.w   d6,d0
        move.b  (a6,d0.w),d1
        add.b   d1,(a1)
        move.w  (sp)+,d1
        dbf     d1,.four
        move.l  a0,a1
        moveq   #0,d0
.col:   move.w  d0,d1
        and.w   #3,d1
        move.b  (a3,d1.w),(a1)+
        addq.w  #1,d0
        cmp.w   d2,d0
        blo.s   .col
        add.w   cv_stride,a0
        addq.w  #1,d7
        cmp.w   d3,d7
        blo     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The desktop's colours D0 → A1: their top's red, green, blue and their bottom's (THEMES: the look's)
theme_at:
        lea     themes,a1
        cmp.w   #THEMES,d0
        blo.s   .there
        tst.w   look_desks                      ; (it has none: the first)
        beq.s   .done
        lea     look_desk,a1
        rts
.there: move.l  d0,-(sp)
        mulu.w  #6,d0
        add.l   d0,a1
        move.l  (sp)+,d0
.done:  rts

; The squares of the desktop's colours → D0 from one to the next, D1 how many: closer when the look
; brings one of its own
desk_squares:
        moveq   #64,d0
        moveq   #THEMES,d1
        tst.w   look_desks
        beq.s   .done
        moveq   #54,d0
        addq.w  #1,d1
.done:  rts

; The desktop's colours: each theme's top and bottom, red, green, blue
themes: dc.b    30,48,110,122,70,150            ; twilight
        dc.b    12,58,112,36,148,168            ; ocean
        dc.b    18,56,38,96,140,78              ; forest
        dc.b    70,36,96,232,118,84             ; sunset
        dc.b    34,36,44,112,116,128            ; graphite
        dc.b    6,8,22,44,34,86                 ; midnight
        even

; The picture A0 (a path from the drive's top: PNG, .n68i, or the ST's or the Amiga's) on the desktop, kept
set_desk_pic:
        movem.l d0/a0-a1,-(sp)
        bsr     is_picture
        bne.s   .cannot
.pic:   lea     desk_pic,a1
        moveq   #PATH_MAX-2,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        move.w  #1,busy                         ; the busy pointer while it is read
        bsr     draw_pointer
        rom     ROM_WAITVBL
        bsr     load_desk_pic
        clr.w   busy
        bsr     draw_pointer
        tst.w   desk_has
        beq.s   .cannot
        jsr     render_desktop
        bsr     render_panels
        bsr     save_cfg
        st      dirty
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The Control Panel's window drawn again, if it is open
render_panels:
        movem.l d0/a0,-(sp)
        lea     wins,a0
        moveq   #MAX_WIN-1,d0
.win:   tst.w   W_FLAGS(a0)
        beq.s   .next
        cmp.w   #KIND_PANEL,W_KIND(a0)
        bne.s   .next
        jsr     render_window                   ; (far)
        st      dirty
.next:  lea     W_SIZE(a0),a0
        dbf     d0,.win
        movem.l (sp)+,d0/a0
        rts

; Opens the Control Panel, or brings it forward
open_panel:
        movem.l d0-d1/a0-a1,-(sp)
        lea     wins,a1
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   #KIND_PANEL,W_KIND(a1)
        bne.s   .next
        jsr     to_front
        bra     .done
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        jsr     free_window                     ; (far: rmac cannot bsr.l)
        bmi.s   .done
        jsr     win_ptr
        move.w  #1,W_FLAGS(a0)
        move.w  #KIND_PANEL,W_KIND(a0)
        clr.b   W_PATH(a0)
        move.w  #PANEL_W,W_W(a0)
        move.w  #PANEL_H,W_H(a0)
        move.w  scr_w,d1
        sub.w   #PANEL_W,d1
        asr.w   #1,d1
        move.w  d1,W_X(a0)
        move.l  d0,-(sp)                        ; in the middle of the room for windows
        bsr     usable_bottom
        move.w  d0,d1
        move.l  (sp)+,d0
        sub.w   #MENU_H+PANEL_H-16,d1           ; (as if a little lower than it is)
        asr.w   #1,d1
        bpl.s   .top
        moveq   #0,d1
.top:   add.w   #MENU_H,d1
        move.w  d1,W_Y(a0)
        clr.w   W_PRESSED(a0)
        clr.w   W_ZPRESSED(a0)
        clr.w   W_BPRESSED(a0)
        clr.w   W_ZOOMED(a0)
        clr.w   W_COUNT(a0)
        clr.w   panel_tab                       ; (Appearance first)
        jsr     push_front
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A stepper: the name A0 between < and >, at D0, D1 (STEP_W × 22): the ROM's (ROM_GUISTEPPER)
draw_stepper:
        movem.l d0-d4,-(sp)
        move.w  d1,d2
        move.w  d0,d1
        move.w  #STEP_W,d3
        moveq   #22,d4
        rom     ROM_GUISTEPPER
        movem.l (sp)+,d0-d4
        rts

; The Control Panel drawn: its tabs, and the settings of the one chosen (panel_tab)
render_panel:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        jsr     set_clip
        moveq   #TAB_X,d0                       ; the tabs: Appearance, General, Drives
        moveq   #TAB_Y,d1
        moveq   #TAB_W,d2
        moveq   #3,d3
        move.w  panel_tab,d4
        lea     tab_names(pc),a0
        bsr     draw_segments
        cmp.w   #2,panel_tab
        beq     .drives
        tst.w   panel_tab
        bne     .general
        ; the look: its name between < and >
        lea     txt_p_look,a0
        moveq   #20,d0
        moveq   #LOOK_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        lea     look_name,a0
        moveq   #20,d0
        moveq   #LOOK_Y+16,d1
        bsr     draw_stepper
        ; the accent colour
        lea     txt_p_accent,a0
        move.w  #RIGHT_X,d0
        moveq   #LOOK_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #0,d7
.swatch:
        move.w  d7,d0
        mulu.w  #ACCENT_STEP,d0
        add.w   #RIGHT_X,d0
        moveq   #LOOK_Y+18,d1
        cmp.w   accent,d7
        bne.s   .plain
        movem.w d0-d1,-(sp)
        subq.w  #3,d0
        subq.w  #3,d1
        moveq   #24,d2
        moveq   #24,d3
        moveq   #C_TEXTDIM,d4
        jsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        jsr     fill_rect
        movem.w (sp)+,d0-d1
.plain: moveq   #18,d2
        moveq   #18,d3
        move.w  d7,d4
        add.w   #C_SWATCH0,d4
        jsr     fill_rect
        moveq   #C_WHITE,d4
        jsr     round_corners_c                 ; (far: windows.s)
        addq.w  #1,d7
        cmp.w   #8,d7
        blo.s   .swatch
        ; the desktop: its colours
        lea     txt_p_desktop,a0
        moveq   #20,d0
        moveq   #DESK_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #0,d7
.theme: bsr     desk_squares
        move.w  d0,d6                           ; D6 one's width
        subq.w  #8,d6
        mulu.w  d7,d0
        add.w   #20,d0
        move.w  #SWATCH_Y,d1
        cmp.w   theme,d7                        ; the one chosen: in a frame
        bne.s   .unchosen
        movem.w d0-d1,-(sp)
        subq.w  #3,d0
        subq.w  #3,d1
        move.w  d6,d2
        addq.w  #6,d2
        moveq   #30+6,d3
        moveq   #C_ACCENT,d4
        jsr     fill_rect
        addq.w  #2,d0
        addq.w  #2,d1
        subq.w  #4,d2
        subq.w  #4,d3
        moveq   #C_WHITE,d4
        jsr     fill_rect
        movem.w (sp)+,d0-d1
.unchosen:
        move.w  d6,d2
        moveq   #30,d3
        move.w  d7,d4
        bsr     draw_gradient
        addq.w  #1,d7
        bsr     desk_squares
        cmp.w   d1,d7
        blo     .theme
        ; its picture: the desktop in small, where a picture is dropped
        lea     txt_p_picture,a0
        moveq   #20,d0
        move.w  #WELL_Y+24,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
        moveq   #WELL_X-1,d0
        move.w  #WELL_Y-1,d1
        moveq   #WELL_W+2,d2
        moveq   #WELL_H+2,d3
        moveq   #C_BORDER,d4
        tst.w   panel_lit
        beq.s   .well
        moveq   #WELL_X-2,d0
        move.w  #WELL_Y-2,d1
        moveq   #WELL_W+4,d2
        moveq   #WELL_H+4,d3
        moveq   #C_ACCENT,d4
.well:  jsr     fill_rect
        moveq   #WELL_X,d0
        move.w  #WELL_Y,d1
        moveq   #WELL_W,d2
        moveq   #WELL_H,d3
        move.w  theme,d4
        bsr     draw_gradient
        bsr     draw_desk_pic
        tst.w   desk_has
        bne.s   .named
        lea     txt_p_drag,a0                   ; none: how to give it one
        move.w  #WELL_X+WELL_W+16,d0
        move.w  #WELL_Y+12,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
        lea     txt_p_drag2,a0
        move.w  #WELL_X+WELL_W+16,d0
        move.w  #WELL_Y+26,d1
        jsr     draw_text
        bra     .done
.named: lea     desk_pic,a0                     ; its name, and None
        move.l  a0,a2
.last:  move.b  (a0)+,d0
        beq.s   .lastend
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.lastend:
        move.l  a2,a0
        lea     line_buf,a1
        move.w  #PANEL_W-WELL_X-WELL_W-32,d0
        moveq   #0,d3
        jsr     fit_text
        lea     line_buf,a0
        move.w  #WELL_X+WELL_W+16,d0
        move.w  #WELL_Y+8,d1
        moveq   #C_TEXT,d2
        jsr     draw_text
        move.w  #WELL_X+WELL_W+16,d0
        move.w  #NONE_Y,d1
        moveq   #70,d2
        moveq   #22,d3
        lea     txt_s_none,a0
        moveq   #0,d5
        jsr     draw_button
        bra     .done
.drives:
        lea     txt_p_dsound,a0                 ; the drives: heard, or not
        moveq   #20,d0
        moveq   #ROW2_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #20,d0
        moveq   #ROW2_Y+16,d1
        moveq   #DRIVE_SEG,d2
        moveq   #2,d3
        moveq   #0,d4
        btst    #0,disk_set
        sne     d4
        and.w   #1,d4
        lea     dsound_names(pc),a0
        bsr     draw_segments
        lea     txt_p_dspeed,a0                 ; as fast as can be, or as slow as they were
        moveq   #20,d0
        moveq   #ROW3_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #20,d0
        move.w  #ROW3_Y+16,d1
        moveq   #DRIVE_SEG,d2
        moveq   #2,d3
        moveq   #0,d4
        btst    #1,disk_set
        sne     d4
        and.w   #1,d4
        lea     dspeed_names(pc),a0
        bsr     draw_segments
        lea     txt_p_hspeed,a0                 ; and the hard drive
        moveq   #20,d0
        move.w  #ROW4_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #20,d0
        move.w  #ROW4_Y+16,d1
        moveq   #DRIVE_SEG,d2
        moveq   #2,d3
        moveq   #0,d4
        btst    #2,disk_set
        sne     d4
        and.w   #1,d4
        lea     dspeed_names(pc),a0
        bsr     draw_segments
        lea     txt_p_dreal,a0                  ; a real drive: its disk read when that is asked for, or when
        moveq   #20,d0                          ; it is put in
        move.w  #ROW5_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #20,d0
        move.w  #ROW5_Y+16,d1
        moveq   #DRIVE_SEG,d2
        moveq   #2,d3
        moveq   #0,d4
        btst    #3,disk_set
        sne     d4
        and.w   #1,d4
        lea     dreal_names(pc),a0
        bsr     draw_segments
        bra     .done
.general:
        ; the double-click: slow, medium, fast
        lea     txt_p_dclick,a0
        moveq   #20,d0
        moveq   #ROW2_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #20,d0
        moveq   #ROW2_Y+16,d1
        moveq   #SEG_W,d2
        moveq   #3,d3
        move.w  dclick,d4
        lea     dclick_names(pc),a0
        bsr     draw_segments
        lea     txt_p_dock,a0                   ; the Dock: always there, or hiding
        move.w  #RIGHT_X,d0
        moveq   #ROW2_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        move.w  #RIGHT_X,d0
        moveq   #ROW2_Y+16,d1
        moveq   #DOCK_SEG,d2
        moveq   #2,d3
        move.w  dock_hide,d4
        lea     dock_names(pc),a0
        bsr     draw_segments
        ; the picture tube and the monitor
        lea     txt_p_tube,a0
        moveq   #20,d0
        move.w  #ROW3_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        move.w  tube,d0
        lsl.w   #2,d0
        lea     tube_names(pc),a0
        move.l  (a0,d0.w),a0
        moveq   #20,d0
        move.w  #ROW3_Y+16,d1
        bsr     draw_stepper
        lea     txt_p_monitor,a0
        move.w  #RIGHT_X,d0
        move.w  #ROW3_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        move.w  monitor,d0
        lsl.w   #2,d0
        lea     monitor_names(pc),a0
        move.l  (a0,d0.w),a0
        move.w  #RIGHT_X,d0
        move.w  #ROW3_Y+16,d1
        bsr     draw_stepper
        ; the screen's size
        lea     txt_p_screen,a0
        moveq   #20,d0
        move.w  #ROW4_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #20,d0
        move.w  #ROW4_Y+16,d1
        moveq   #SCREEN_SEG,d2
        moveq   #SCREENS,d3
        move.w  screen,d4
        lea     screen_names(pc),a0
        bsr     draw_segments
        lea     txt_p_menus,a0                  ; how the menus are opened
        moveq   #20,d0
        move.w  #ROW5_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        moveq   #20,d0
        move.w  #ROW5_Y+16,d1
        moveq   #MENU_SEG,d2
        moveq   #MENU_WAYS,d3
        move.w  menu_way,d4
        lea     way_names(pc),a0
        bsr     draw_segments
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Z set if the pointer is on the Control Panel's (A3) picture well
on_well:
        movem.l d0,-(sp)
        tst.w   panel_tab                       ; (only on Appearance)
        bne.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #WELL_X,d0
        bmi.s   .no
        cmp.w   #WELL_W,d0
        bge.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        sub.w   #WELL_Y,d0
        bmi.s   .no
        cmp.w   #WELL_H,d0
        bge.s   .no
        cmp.w   d0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0
        rts

; Z set if D0, D1 is in the box D2, D3, D4 × D5
in_box:
        movem.l d0-d1,-(sp)
        sub.w   d2,d0
        bmi.s   .no
        cmp.w   d4,d0
        bge.s   .no
        sub.w   d3,d1
        bmi.s   .no
        cmp.w   d5,d1
        bge.s   .no
        cmp.w   d0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d1
        rts

; A click at D0, D1 in the Control Panel (A3): a tab chosen, or a setting changed, put into effect
; and kept
panel_press:
        movem.l d0-d7/a0,-(sp)
        moveq   #TAB_X,d2                       ; a tab?
        moveq   #TAB_Y,d3
        move.w  #3*TAB_W,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .nottab
        sub.w   #TAB_X,d0
        ext.l   d0
        divu.w  #TAB_W,d0
        move.w  d0,panel_tab
        bra     .drawn
.nottab:
        cmp.w   #2,panel_tab
        beq     .drives
        tst.w   panel_tab
        bne     .general
        moveq   #20,d2                          ; the look?
        moveq   #LOOK_Y+16,d3
        move.w  #STEP_W,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notlook
        jsr     read_looks                      ; (as system/themes is now)
        tst.w   look_count
        beq     .done
        move.w  d0,d6                           ; on its name: the list
        sub.w   d2,d6
        cmp.w   #22,d6
        blo.s   .lookstep
        cmp.w   #STEP_W-22,d6
        bhs.s   .lookstep
        lea     look_ptrs,a0
        move.w  look_count,d5
        moveq   #ACT_LOOK0,d6
        bsr     open_dropdown
        bra     .done
.lookstep:
        move.w  d0,d7
        jsr     look_number                     ; (−1, not one of them: the first next)
        move.w  d0,d6
        move.w  d7,d0
        move.w  look_count,d5
        moveq   #20,d2
        bsr     step_it
        move.w  d6,d0
        jsr     choose_look
        bra     .done
.notlook:
        moveq   #0,d7                           ; an accent?
.accent:
        move.w  d7,d2
        mulu.w  #ACCENT_STEP,d2
        add.w   #RIGHT_X,d2
        moveq   #LOOK_Y+18,d3
        moveq   #18,d4
        moveq   #18,d5
        bsr     in_box
        bne.s   .notaccent
        move.w  d7,accent
        bsr     apply_accent
        bra     .changed
.notaccent:
        addq.w  #1,d7
        cmp.w   #8,d7
        blo.s   .accent
        moveq   #0,d7                           ; the desktop's colours?
.theme: movem.l d0-d1,-(sp)                     ; (where the pointer is)
        bsr     desk_squares
        move.w  d0,d4
        subq.w  #8,d4
        move.w  d0,d2
        move.w  d1,d6
        movem.l (sp)+,d0-d1
        mulu.w  d7,d2
        add.w   #20,d2
        move.w  #SWATCH_Y,d3
        moveq   #30,d5
        bsr     in_box
        bne.s   .nottheme
        move.w  d7,theme
        jsr     build_list
        bra     .changed
.nottheme:
        addq.w  #1,d7
        cmp.w   d6,d7
        blo.s   .theme
        tst.w   desk_has                        ; None: no picture
        beq     .done
        move.w  #WELL_X+WELL_W+16,d2
        move.w  #NONE_Y,d3
        moveq   #70,d4
        moveq   #22,d5
        bsr     in_box
        bne     .done
        clr.w   desk_has
        clr.b   desk_pic
        jsr     render_desktop
        bra     .changed
.general:
        moveq   #20,d2                          ; the double-click?
        moveq   #ROW2_Y+16,d3
        move.w  #3*SEG_W,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notdclick
        sub.w   #20,d0
        ext.l   d0
        divu.w  #SEG_W,d0
        move.w  d0,dclick
        bsr     apply_dclick
        bra     .changed
.notdclick:
        move.w  #RIGHT_X,d2                     ; the Dock: always there, or hiding?
        moveq   #ROW2_Y+16,d3
        move.w  #2*DOCK_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notdock
        sub.w   #RIGHT_X,d0
        ext.l   d0
        divu.w  #DOCK_SEG,d0
        move.w  d0,dock_hide
        bra     .changed
.notdock:
        moveq   #20,d2                          ; the picture tube?
        move.w  #ROW3_Y+16,d3
        move.w  #STEP_W,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .nottube
        move.w  d0,d6                           ; on its name: the list
        sub.w   d2,d6
        cmp.w   #22,d6                          ; (its ends as wide as it is high, as the ROM draws them)
        blo.s   .tubestep
        cmp.w   #STEP_W-22,d6
        bhs.s   .tubestep
        lea     tube_names(pc),a0
        moveq   #TUBES,d5
        moveq   #ACT_TUBE0,d6
        bsr     open_dropdown
        bra     .done
.tubestep:
        move.w  tube,d6
        moveq   #TUBES,d5
        moveq   #20,d2
        bsr     step_it
        move.w  d6,tube
        bsr     apply_screen
        bra     .changed
.nottube:
        move.w  #RIGHT_X,d2                     ; the monitor?
        move.w  #ROW3_Y+16,d3
        move.w  #STEP_W,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notmonitor
        move.w  d0,d6                           ; on its name: the list
        sub.w   d2,d6
        cmp.w   #22,d6                          ; (its ends as wide as it is high, as the ROM draws them)
        blo.s   .monstep
        cmp.w   #STEP_W-22,d6
        bhs.s   .monstep
        lea     monitor_names(pc),a0
        moveq   #MONITORS,d5
        moveq   #ACT_MON0,d6
        bsr     open_dropdown
        bra     .done
.monstep:
        move.w  monitor,d6
        moveq   #MONITORS,d5
        move.w  #RIGHT_X,d2
        bsr     step_it
        move.w  d6,monitor
        bsr     apply_screen
        bra     .changed
.notmonitor:
        moveq   #20,d2                          ; the menus?
        move.w  #ROW5_Y+16,d3
        move.w  #MENU_WAYS*MENU_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notway
        sub.w   #20,d0
        ext.l   d0
        divu.w  #MENU_SEG,d0
        move.w  d0,menu_way
        jsr     render_bar
        bra     .changed
.notway:
        moveq   #20,d2                          ; the screen's size: NovaOS again, in it
        move.w  #ROW4_Y+16,d3
        move.w  #SCREENS*SCREEN_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne     .done
        sub.w   #20,d0
        ext.l   d0
        divu.w  #SCREEN_SEG,d0
        cmp.w   screen,d0
        beq     .done
        move.w  d0,screen
        bra     restart
.drives:
        moveq   #20,d2                          ; the drives heard?
        moveq   #ROW2_Y+16,d3
        move.w  #2*DRIVE_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notsound
        bclr    #0,disk_set
        cmp.w   #20+DRIVE_SEG,d0
        blo     .changed
        bset    #0,disk_set
        bra     .changed
.notsound:
        moveq   #20,d2                          ; as slow as they were?
        move.w  #ROW3_Y+16,d3
        move.w  #2*DRIVE_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .nothow
        bclr    #1,disk_set
        cmp.w   #20+DRIVE_SEG,d0
        blo     .changed
        bset    #1,disk_set
        bra     .changed
.nothow:
        moveq   #20,d2                          ; and the hard drive?
        move.w  #ROW4_Y+16,d3
        move.w  #2*DRIVE_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notreal
        bclr    #2,disk_set
        cmp.w   #20+DRIVE_SEG,d0
        blo     .changed
        bset    #2,disk_set
        bra     .changed
.notreal:
        moveq   #20,d2                          ; a real disk read when it is put in?
        move.w  #ROW5_Y+16,d3
        move.w  #2*DRIVE_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne     .done
        bclr    #3,disk_set
        cmp.w   #20+DRIVE_SEG,d0
        blo     .changed
        bset    #3,disk_set
.changed:
        bsr     save_cfg
.drawn: move.l  a3,a0
        jsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0
        rts

; A list of choices under the box at D2, D3 of window A3 (STEP_W wide): D5 of them, named in the
; table A0, their actions from D6 on, the one chosen checked. A menu: let go on a choice, or click it
open_dropdown:
        movem.l d0/d5-d6/a0-a1,-(sp)
        lea     drop_items,a1
        subq.w  #1,d5
.item:  move.w  d6,(a1)+
        move.l  (a0)+,(a1)+
        addq.w  #1,d6
        dbf     d5,.item
        move.w  #-1,(a1)
        move.l  #drop_items,ctx_items
        move.w  W_X(a3),d0                      ; under the box, as wide; above it if no room
        add.w   d2,d0
        move.w  d0,ctx_at_x
        move.w  W_Y(a3),d0
        add.w   d3,d0
        add.w   #22,d0
        move.w  d0,ctx_at_y
        move.w  #22,ctx_flip
        move.w  #STEP_W,ctx_minw
        move.w  #1,ctx_held                     ; (the button down: let go on a choice)
        move.w  mouse_x,ctx_px
        move.w  mouse_y,ctx_py
        moveq   #MENUS,d0
        jsr     open_menu
        movem.l (sp)+,d0/d5-d6/a0-a1
        rts

; The Control Panel's list chose D0: a look, a picture tube or a monitor, put into effect and kept
panel_choice:
        movem.l d0,-(sp)
        cmp.w   #ACT_LOOK0,d0
        blo.s   .screen
        sub.w   #ACT_LOOK0,d0
        jsr     choose_look
        bra.s   .done
.screen:
        sub.w   #ACT_TUBE0,d0
        cmp.w   #TUBES,d0
        bhs.s   .monitor
        move.w  d0,tube
        bra.s   .set
.monitor:
        sub.w   #TUBES,d0
        move.w  d0,monitor
.set:   bsr     apply_screen
        bsr     save_cfg
        bsr     render_panels
        st      dirty
.done:  movem.l (sp)+,d0
        rts

; D6, one of D5, one on (a click on the stepper at D2's right half) or back (its left), round
step_it:
        add.w   #STEP_W/2,d2
        cmp.w   d2,d0
        blt.s   .back
        addq.w  #1,d6
        cmp.w   d5,d6
        blo.s   .done
        moveq   #0,d6
        bra.s   .done
.back:  subq.w  #1,d6
        bpl.s   .done
        move.w  d5,d6
        subq.w  #1,d6
.done:  rts
