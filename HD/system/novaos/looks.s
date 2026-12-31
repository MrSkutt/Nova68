; ════════════════════════════════════════════════════════════════════════
; Looks: NovaOS's colours from a file in system/themes (Light, Dark, …), chosen in the Control
; Panel. A look gives the roles their colours (a window's inside, its title bar, text, …); what is
; drawn is drawn in the roles, so the palette changed changes all on the screen at once
; ════════════════════════════════════════════════════════════════════════

; The look chosen (look_name: system/themes/look_name.theme) put into effect: the roles as
; NovaOS has them (palette.bin: Light), then each colour the file names, then the accent's light
apply_look:
        movem.l d0-d3/a0-a1,-(sp)
        tst.b   look_name                       ; (none chosen yet: Light)
        bne.s   .named
        lea     txt_light,a0
        lea     look_name,a1
        jsr     copy_str
.named: lea     palette+(C_WHITE*4),a0          ; the roles as made
        lea     VID+VID_PALETTE+(C_WHITE*4),a1
        moveq   #C_YELLOWDARK-C_WHITE,d0
.made:  move.l  (a0)+,(a1)+
        dbf     d0,.made
        move.w  #LOOK_MIX,look_mix
        clr.l   look_frame                      ; (and its shapes)
        clr.l   look_buttons
        clr.l   look_shadow                     ; (and look_accent)
        clr.l   look_menus                      ; (and look_signs)
        clr.w   look_controls
        clr.l   look_icons                      ; (and look_pointer)
        clr.w   look_desks
        lea     look_path,a1                    ; its file
        lea     looks_path,a0
        jsr     copy_str
        lea     look_name,a0
        jsr     copy_str
        lea     txt_dottheme,a0
        jsr     copy_str
        lea     look_path,a0
        lea     look_buf,a1
        move.l  #LOOK_FILE_MAX-1,d1
        clr.b   look_font                       ; (no font named: the ROM's)
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .mixed                          ; (not there: Light's)
        clr.b   (a1,d0.l)
        move.l  a1,a0
        bsr     read_look
.mixed: bsr     apply_accent
        bsr     apply_font
        bsr     apply_icons
        moveq   #0,d1                           ; the controls, NovaOS's and its apps'
        move.w  look_controls,d1
        moveq   #0,d2
        not.b   d2                              ; (C_SNOW)
        moveq   #C_BORDERDARK,d3
        rom     ROM_GUISHAPE
        movem.l (sp)+,d0-d3/a0-a1
        rts

; The look's icons and its pointer (look_icons, look_pointer: a set's, system/themes/bench.icons and
; bench.pointer, drawn by make_assets.py) put in the place of NovaOS's own, which are kept and come back
; with a look that names none; a set whose file is not there, or not whole: NovaOS's own
apply_icons:
        movem.l d0-d2/a0-a2,-(sp)
        tst.w   icons_kept
        bne.s   .kept
        move.w  #1,icons_kept
        lea     icons,a0
        lea     icons_made,a1
        bsr     .icons
        lea     pictures+P_POINTER,a0
        lea     pointer_made,a1
        bsr     .arrow
.kept:  move.w  look_icons,d2
        cmp.w   icons_now,d2
        beq.s   .pointer
        move.w  d2,icons_now
        lea     icons_made,a0                   ; NovaOS's own, then the set's over them
        lea     icons,a1
        bsr     .icons
        tst.w   d2
        beq.s   .pointer
        lea     txt_doticons,a2
        bsr     .path
        lea     icons,a1
        move.l  #ICONS*(1024+256),d1
        rom     ROM_LOAD
        cmp.l   #ICONS*(1024+256),d0
        beq.s   .pointer
        lea     icons_made,a0
        lea     icons,a1
        bsr     .icons
.pointer:
        move.w  look_pointer,d2
        cmp.w   pointer_now,d2
        beq.s   .done
        move.w  d2,pointer_now
        lea     pointer_made,a0
        lea     pictures+P_POINTER,a1
        bsr     .arrow
        tst.w   d2
        beq.s   .done
        lea     txt_dotpointer,a2
        bsr     .path
        lea     pictures+P_POINTER,a1
        move.l  #P_POINTER_W*P_POINTER_H,d1
        rom     ROM_LOAD
        cmp.l   #P_POINTER_W*P_POINTER_H,d0
        beq.s   .done
        lea     pointer_made,a0
        lea     pictures+P_POINTER,a1
        bsr     .arrow
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts
; (the icons, or the pointer, from A0 to A1)
.icons: move.w  #ICONS*(1024+256)/4-1,d0
.icon:  move.l  (a0)+,(a1)+
        dbf     d0,.icon
        rts
.arrow: moveq   #P_POINTER_W*P_POINTER_H/4-1,d0
.dot:   move.l  (a0)+,(a1)+
        dbf     d0,.dot
        rts
; (set D2's file, ending as A2 says → A0, look_path)
.path:  movem.l d2/a1,-(sp)
        lea     look_path,a1
        lea     looks_path,a0
        jsr     copy_str
        lea     icon_sets,a0
.set:   subq.w  #1,d2
        beq.s   .named
.past:  tst.b   (a0)+
        bne.s   .past
        bra.s   .set
.named: jsr     copy_str
        move.l  a2,a0
        jsr     copy_str
        lea     look_path,a0
        movem.l (sp)+,d2/a1
        rts

; The look's font (look_font: system/fonts/look_font.n68f) the text of all NovaOS and its apps is
; drawn with (the ROM's GuiFont); none named, or not one for it: the ROM's own
apply_font:
        movem.l d0-d1/a0-a1,-(sp)
        tst.b   look_font
        beq.s   .rom
        lea     look_path,a1
        lea     fonts_path,a0
        jsr     copy_str
        lea     look_font,a0
        jsr     copy_str
        lea     txt_dotn68f,a0
        jsr     copy_str
        lea     look_path,a0
        lea     gui_font,a1
        move.l  #GUI_FONT_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .rom
        move.l  a1,a0
        rom     ROM_GUIFONT
        tst.l   d0
        beq.s   .done
.rom:   suba.l  a0,a0
        rom     ROM_GUIFONT
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The look's text A0 (ending with 0) read into the palette: a line a colour, its role's name and
; #RRGGBB, or accentlight and a percent; ; begins a remark, and what is not understood is left
read_look:
        movem.l d0-d3/a0-a2,-(sp)
.line:  move.b  (a0),d0                         ; (spaces before it)
        cmp.b   #' ',d0
        beq.s   .lead
        cmp.b   #9,d0
        bne.s   .word
.lead:  addq.l  #1,a0
        bra.s   .line
.word:  lea     look_word,a1                    ; its name, in small letters
        moveq   #LOOK_WORD-2,d1
.letter:
        move.b  (a0),d0
        cmp.b   #'0',d0
        blo.s   .worded
        cmp.b   #'9',d0
        bls.s   .take
        cmp.b   #'A',d0
        blo.s   .worded
        cmp.b   #'Z',d0
        bls.s   .upper
        cmp.b   #'a',d0
        blo.s   .worded
        cmp.b   #'z',d0
        bhi.s   .worded
        bra.s   .take
.upper: add.b   #'a'-'A',d0
.take:  addq.l  #1,a0
        tst.w   d1                              ; (too long: the rest of it left out)
        bmi.s   .letter
        move.b  d0,(a1)+
        subq.w  #1,d1
        bra.s   .letter
.worded:
        clr.b   (a1)
        tst.b   look_word
        beq     .skip
.gap:   move.b  (a0),d0                         ; between it and its value: spaces, = or :
        cmp.b   #' ',d0
        beq.s   .gapped
        cmp.b   #9,d0
        beq.s   .gapped
        cmp.b   #'=',d0
        beq.s   .gapped
        cmp.b   #':',d0
        bne.s   .value
.gapped:
        addq.l  #1,a0
        bra.s   .gap
.value: lea     txt_font,a2                     ; font: a name, the rest of the line
        bsr     .same
        beq     .font
        cmp.b   #'#',d0
        beq     .colour
        or.b    #$20,d0                         ; a word: one of the shapes
        cmp.b   #'a',d0
        blo.s   .percent
        cmp.b   #'z',d0
        bls     .shape
.percent:
        moveq   #0,d2                           ; a number: the accent's light, a percent of it
        moveq   #0,d3
.digit: moveq   #0,d1
        move.b  (a0),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .number
        mulu.w  #10,d2
        add.l   d1,d2
        addq.w  #1,d3
        addq.l  #1,a0
        cmp.w   #4,d3
        blo.s   .digit
.number:
        tst.w   d3
        beq     .skip
        cmp.l   #100,d2
        bhi     .skip
        lea     txt_accentlight,a2
        bsr     .same
        bne     .skip
        move.w  d2,look_mix
        bra     .skip
.colour:
        addq.l  #1,a0                           ; #RRGGBB
        moveq   #0,d2
        moveq   #5,d3
.hex:   moveq   #0,d1
        move.b  (a0),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bls.s   .nibble
        move.b  (a0),d1
        or.b    #$20,d1                         ; (a–f, A–F)
        sub.b   #'a',d1
        cmp.b   #5,d1
        bhi     .skip
        add.b   #10,d1
.nibble:
        addq.l  #1,a0
        lsl.l   #4,d2
        or.b    d1,d2
        dbf     d3,.hex
        lea     txt_lookdesk,a2                  ; the desktop's, all of it or its foot …
        bsr     .same
        beq.s   .desk
        bsr     .same
        beq.s   .foot
        bsr     .same                           ; an accent of its own: in the last one's place
        beq.s   .ownaccent
        lea     look_roles,a2                   ; … or its role's place in the palette
.role:  moveq   #0,d0
        move.b  (a2)+,d0
        beq.s   .skip                           ; (no role of that name)
        bsr     .same
        bne.s   .role
        lsl.w   #2,d0
        or.l    #$FF000000,d2
        lea     VID+VID_PALETTE,a1
        move.l  d2,(a1,d0.w)
.skip:  move.b  (a0),d0                         ; on to the next line
        beq.s   .done
        addq.l  #1,a0
        cmp.b   #10,d0
        bne.s   .skip
        bra     .line
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts
.ownaccent:
        or.l    #$FF000000,d2
        move.l  d2,VID+VID_PALETTE+(C_SWATCH7*4)
        move.w  #8,look_accent
        bra     .skip
.desk:  lea     look_desk,a1
        move.w  #1,look_desks
        bsr.s   .three
.foot:  lea     look_desk+3,a1
        bsr.s   .three
        bra.s   .skip
.three: move.b  d2,2(a1)
        lsr.l   #8,d2
        move.b  d2,1(a1)
        move.l  d2,d3
        lsr.l   #8,d3
        move.b  d3,(a1)
        lsl.l   #8,d2                           ; (D2 as it was, for the foot)
        move.b  2(a1),d2
        rts
.font:  lea     look_font,a1                    ; up to the line's end or a remark
        moveq   #LOOK_FONT-2,d1
.fchar: move.b  (a0),d0
        beq.s   .fend
        cmp.b   #10,d0
        beq.s   .fend
        cmp.b   #13,d0
        beq.s   .fend
        cmp.b   #';',d0
        beq.s   .fend
        addq.l  #1,a0
        tst.w   d1
        bmi.s   .fchar
        move.b  d0,(a1)+
        subq.w  #1,d1
        bra.s   .fchar
.fend:  cmp.l   #look_font,a1                   ; (the spaces after it left out)
        beq.s   .fdone
        cmp.b   #' ',-1(a1)
        beq.s   .fback
        cmp.b   #9,-1(a1)
        bne.s   .fdone
.fback: subq.l  #1,a1
        bra.s   .fend
.fdone: clr.b   (a1)
        bra     .skip
.shape: lea     look_shapes,a2                  ; which of them it is about …
        moveq   #-2,d2
.which: addq.w  #2,d2
        tst.b   (a2)
        beq     .skip                           ; (none)
        bsr     .same
        beq.s   .about
.past:  tst.b   (a2)                            ; (past what that one can be)
        beq.s   .nextone
.pastone:
        tst.b   (a2)+
        bne.s   .pastone
        bra.s   .past
.nextone:
        addq.l  #1,a2
        bra.s   .which
.about: lea     look_word,a1                    ; … and what it is to be
        moveq   #LOOK_WORD-2,d1
.aletter:
        move.b  (a0),d0
        or.b    #$20,d0
        cmp.b   #'a',d0
        blo.s   .read
        cmp.b   #'z',d0
        bhi.s   .read
        addq.l  #1,a0
        tst.w   d1
        bmi.s   .aletter
        move.b  d0,(a1)+
        subq.w  #1,d1
        bra.s   .aletter
.read:  clr.b   (a1)
        moveq   #0,d3
.choice:
        tst.b   (a2)
        beq     .skip                           ; (not one it can be)
        bsr     .same
        beq.s   .chosen
        addq.w  #1,d3
        bra.s   .choice
.chosen:
        lea     look_shape,a1
        move.w  d3,(a1,d2.w)
        bra     .skip
; Z set if look_word is the name at A2; A2 after that name's 0 either way
.same:  movem.l d1/d3/a1,-(sp)
        lea     look_word,a1
        moveq   #0,d1
.char:  move.b  (a2)+,d3
        cmp.b   (a1)+,d3
        beq.s   .alike
        moveq   #1,d1
.alike: tst.b   d3
        bne.s   .char
        tst.w   d1
        movem.l (sp)+,d1/d3/a1
        rts

; The looks there are: the files in system/themes/ that end with .theme, their names without it,
; in the alphabet's order → look_count, looks (LOOK_NAME bytes each), look_ptrs (their addresses)
read_looks:
        movem.l d0-d4/a0-a3,-(sp)
        clr.w   look_count
        moveq   #0,d4                           ; the entry
.entry: move.l  #looks_dir,HOST+HOST_ARG0
        move.l  d4,HOST+HOST_ARG1
        move.l  #look_info,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .done
        addq.l  #1,d4
        cmp.l   #-1,look_info                   ; (a folder)
        beq.s   .entry
        lea     look_info+8,a0
        lea     ext_theme,a1
        jsr     has_ext
        bne.s   .entry
        cmp.w   #LOOKS_MAX,look_count
        bhs.s   .entry
        move.l  a0,a1                           ; its name's length, without .theme
.len:   tst.b   (a1)+
        bne.s   .len
        sub.l   a0,a1
        subq.l  #7,a1
        move.l  a1,d1
        ble.s   .entry
        cmp.l   #LOOK_NAME-1,d1
        bhi.s   .entry
        lea     looks,a2                        ; its place: after those before it
        moveq   #0,d2
.where: cmp.w   look_count,d2
        beq.s   .here
        bsr     look_before
        bmi.s   .here
        lea     LOOK_NAME(a2),a2
        addq.w  #1,d2
        bra.s   .where
.here:  move.w  look_count,d3                   ; those after it a place on
        sub.w   d2,d3
        mulu.w  #LOOK_NAME,d3
        move.w  look_count,d0
        mulu.w  #LOOK_NAME,d0
        lea     looks,a1
        add.l   d0,a1
        lea     LOOK_NAME(a1),a3
        bra.s   .moved
.move:  move.b  -(a1),-(a3)
.moved: dbf     d3,.move
        move.l  a2,a1                           ; and it there
        move.w  d1,d3
        subq.w  #1,d3
.copy:  move.b  (a0)+,(a1)+
        dbf     d3,.copy
        clr.b   (a1)
        addq.w  #1,look_count
        bra     .entry
.done:  lea     looks,a0
        lea     look_ptrs,a1
        moveq   #LOOKS_MAX-1,d0
.ptr:   move.l  a0,(a1)+
        lea     LOOK_NAME(a0),a0
        dbf     d0,.ptr
        movem.l (sp)+,d0-d4/a0-a3
        rts

; N set if the name A0 (D1 letters) comes before the name A2 (ending with 0) in the alphabet, big
; and small letters alike
look_before:
        movem.l d0-d3/a0/a2,-(sp)
        move.w  d1,d3
        subq.w  #1,d3
.char:  move.b  (a0)+,d0
        bsr.s   .small
        move.b  d0,d2
        move.b  (a2)+,d0
        beq.s   .after                          ; (A2's is shorter)
        bsr.s   .small
        cmp.b   d0,d2
        blo.s   .before
        bhi.s   .after
        dbf     d3,.char
        tst.b   (a2)                            ; the same so far: the shorter first
        beq.s   .after
.before:
        moveq   #-1,d0
        bra.s   .done
.after: moveq   #1,d0
.done:  tst.l   d0
        movem.l (sp)+,d0-d3/a0/a2
        rts
.small: cmp.b   #'A',d0
        blo.s   .smallok
        cmp.b   #'Z',d0
        bhi.s   .smallok
        add.b   #'a'-'A',d0
.smallok:
        rts

; → D0 = the look chosen's number among the looks, or −1 (N set) if it is not one of them
look_number:
        movem.l a0-a1,-(sp)
        moveq   #0,d0
        lea     looks,a0
.each:  cmp.w   look_count,d0
        bhs.s   .none
        lea     look_name,a1
        jsr     same_text
        beq.s   .found
        lea     LOOK_NAME(a0),a0
        addq.w  #1,d0
        bra.s   .each
.none:  moveq   #-1,d0
.found: tst.l   d0
        movem.l (sp)+,a0-a1
        rts

; Look D0 chosen (one of looks): put into effect, kept, the Control Panel drawn again
choose_look:
        movem.l d0-d2/a0-a1,-(sp)
        move.w  look_accent,d2                  ; (the look's there was)
        lea     look_name,a1                    ; (all of it: novaos.cfg keeps it)
        moveq   #LOOK_NAME-1,d1
.clear: clr.b   (a1)+
        dbf     d1,.clear
        mulu.w  #LOOK_NAME,d0
        lea     looks,a0
        add.l   d0,a0
        lea     look_name,a1
        jsr     copy_str
        bsr     apply_look
        tst.w   look_desks                      ; the desktop in the look's own colours, or, coming
        beq.s   .nodesk                         ; from one that had such, as it was before
        cmp.w   #THEMES,theme
        beq.s   .desk
        move.w  theme,theme_was
        move.w  #THEMES,theme
        bra.s   .desk
.nodesk:
        cmp.w   #THEMES,theme
        bne.s   .desk
        move.w  theme_was,theme
.desk:  jsr     build_list
        move.w  look_accent,d0                  ; the accent as well
        beq.s   .noaccent
        tst.w   d2
        bne.s   .bring
        move.w  accent,accent_was
.bring: subq.w  #1,d0
        move.w  d0,accent
        bra.s   .accent
.noaccent:
        subq.w  #1,d2                           ; (unless another has been chosen since)
        bmi.s   .accent
        cmp.w   accent,d2
        bne.s   .accent
        move.w  accent_was,accent
.accent:
        bsr     apply_accent
        jsr     layout_menus                    ; (the menus' places: the look's letters may be wider)
        jsr     save_cfg
        jsr     render_desktop                  ; (all of it again: the look's font may be another)
        jsr     render_dock
        jsr     render_bar
        jsr     render_all
        jsr     render_panels
        st      dirty
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Each role a look may give a colour: its place in the palette, its name in a look's file
look_roles:
        dc.b    C_WHITE,"window",0
        dc.b    C_TITLE,"title",0
        dc.b    C_TITLEOFF,"titleoff",0
        dc.b    C_BORDER,"border",0
        dc.b    C_BORDERDARK,"borderdark",0
        dc.b    C_TEXT,"text",0
        dc.b    C_TEXTDIM,"textdim",0
        dc.b    C_MENUBAR,"menubar",0
        dc.b    C_SEPARATOR,"separator",0
        dc.b    C_TRACK,"track",0
        dc.b    C_THUMB,"thumb",0
        dc.b    C_BUTTON,"button",0
        dc.b    C_BUTTONEDGE,"buttonedge",0
        dc.b    C_GREY,"grey",0
        dc.b    C_GREYDARK,"greydark",0
        dc.b    C_GRIP,"grip",0
        dc.b    C_STRIPE,"stripe",0
        dc.b    C_RED,"red",0
        dc.b    C_REDDARK,"reddark",0
        dc.b    C_YELLOW,"yellow",0
        dc.b    C_YELLOWDARK,"yellowdark",0
        dc.b    C_GREEN,"green",0
        dc.b    C_GREENDARK,"greendark",0
        dc.b    0
; The shapes a look may say, in look_shape's order: each one's name, and what it can be
look_shapes:
        dc.b    "frame",0,"round",0,"square",0,0
        dc.b    "bar",0,"flat",0,"raised",0,"lined",0,"dotted",0,"striped",0,0
        dc.b    "buttons",0,"dots",0,"boxes",0,"keys",0,"right",0,0
        dc.b    "name",0,"middle",0,"left",0,0
        dc.b    "shadow",0,"yes",0,"none",0,"line",0,0
        dc.b    "accent",0,"any",0,"blue",0,"purple",0,"pink",0,"red",0,"orange",0,"yellow",0
        dc.b    "green",0,"grey",0,0
        dc.b    "menus",0,"shown",0,"held",0,0
        dc.b    "signs",0,"squares",0,"crosses",0,"arrows",0,"frames",0,0
        dc.b    "controls",0,"round",0,"square",0,"raised",0,0
        dc.b    "icons",0,"plain",0,"bench",0,"sixteen",0,0
        dc.b    "pointer",0,"plain",0,"bench",0,"sixteen",0,0
        dc.b    0
txt_lookdesk:    dc.b    "desktop",0,"desktopfoot",0,"accent",0
txt_accentlight: dc.b   "accentlight",0
txt_light:      dc.b    "Light",0
txt_dottheme:   dc.b    ".theme",0
txt_font:       dc.b    "font",0
icon_sets:      dc.b    "bench",0,"sixteen",0           ; (as look_shapes names them, after plain)
txt_doticons:   dc.b    ".icons",0
txt_dotpointer: dc.b    ".pointer",0
txt_dotn68f:    dc.b    ".n68f",0
fonts_path:     dc.b    "/system/fonts/",0
ext_theme:      dc.b    "theme",0
looks_dir:      dc.b    "system/themes/",0
looks_path:     dc.b    "/system/themes/",0
        even
