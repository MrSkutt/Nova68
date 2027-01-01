; ════════════════════════════════════════════════════════════════════════
; Disks: a disk's image on the drive (an Atari ST's .st or .msa, an Amiga's .adf or .dms) goes in drive A,
; a CD's (.iso) in the CD drive, with Insert Disk in the right button's menu on it. What is on it is
; unpacked by the host (HOST_ARCEXTRACT) into a folder of its own that is not shown, /.disk-a or /.disk-cd,
; as the Trash is: an icon on the desktop under the drive's, A: or CD:, opens it as any folder, to copy
; from. Eject, in the icon's menu, takes it out. A drive is heard: recordings of it (system/sounds/disk,
; system/sounds/cd; see the README there), played one after the other in one of the sound chip's voices.
; Where a drive is told, it is D4: 0 drive A, 1 the CD's.
; At the end of the code: what is before it stays within a bsr's reach.
; ════════════════════════════════════════════════════════════════════════

DESK_DISK       equ     3                       ; the desktop's icons: 1 the drive, 2 the Trash, 3 the disk in A,
DESK_CD         equ     4                       ; 4 the CD
DRIVES          equ     2
DISK_GAP        equ     58                      ; a disk's icon: so far under the one above it
DISK_VOICE      equ     30                      ; the voice a drive is heard in
DISK_RATE       equ     22050                   ; its recordings: so many a second, 16 bits
DISK_READS      equ     6                       ; the recordings: 1–6 the drive reading (access1.raw …),
DISK_INSERT     equ     7                       ; a disk put in,
DISK_EJECT      equ     8                       ; and taken out (the CD's: these and 8 more)

; At the start: is there a disk in a drive? (its folder is there)
disk_check:
        movem.l d0/d4/a0-a1,-(sp)
        moveq   #DRIVES-1,d4
.each:  bsr     disk_flag
        clr.w   (a1)
        bsr     disk_dir
        move.l  a0,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_DIRSTAMP,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi.s   .none
        move.w  #1,(a1)
.none:  dbf     d4,.each
        movem.l (sp)+,d0/d4/a0-a1
        rts

; Drive D4 → A1: where its flag is (a disk is in it); disk_dir → A0 its folder; disk_top: with "/" first
disk_flag:
        lea     disk_in,a1
        adda.w  d4,a1
        adda.w  d4,a1
        rts
disk_dir:
        lea     txt_disk_dir,a0
        tst.w   d4
        beq.s   .a
        lea     txt_cd_dir,a0
.a:     rts
disk_top:
        lea     txt_disk_top,a0
        tst.w   d4
        beq.s   .a
        lea     txt_cd_top,a0
.a:     rts

; Z set if the name A0 is a disk's image, by its ending
is_image:
        movem.l a1,-(sp)
        lea     ext_images,a1
.each:  tst.b   (a1)
        beq.s   .no
        jsr     has_ext
        beq.s   .yes
.past:  tst.b   (a1)+
        bne.s   .past
        bra.s   .each
.no:    moveq   #1,d0
        movem.l (sp)+,a1
        rts
.yes:   movem.l (sp)+,a1
        cmp.w   d0,d0
        rts

; Z set if window A3 shows a disk's top, and then A0 its name (A:, CD:); is_disk: Z only
disk_title:
        movem.l d4/a1,-(sp)
        moveq   #DRIVES-1,d4
.each:  move.l  a0,-(sp)
        bsr     disk_dir
        move.l  a0,a1
        lea     W_PATH(a3),a0
        jsr     same_text
        move.l  (sp)+,a0
        beq.s   .found
        dbf     d4,.each
        moveq   #1,d4                           ; (Z clear)
        bra.s   .out
.found: lea     txt_disk,a0
        tst.w   d4
        beq.s   .out
        lea     txt_cd,a0
        cmp.w   d4,d4
.out:   movem.l (sp)+,d4/a1
        rts
is_disk:
        move.l  a0,-(sp)
        bsr     disk_title
        move.l  (sp)+,a0
        rts

; Z set if window A3 shows drive D4's disk, or a folder on it
is_on_disk:
        movem.l d0/a0-a1,-(sp)
        bsr     disk_dir
        move.l  a0,a1
        lea     W_PATH(a3),a0
.cmp:   move.b  (a1)+,d0
        beq.s   .yes
        cmp.b   (a0)+,d0
        beq.s   .cmp
        moveq   #1,d0
        bra.s   .out
.yes:   cmp.w   d0,d0
.out:   movem.l (sp)+,d0/a0-a1
        rts

; The image chosen in window A3 put in its drive (a .iso the CD's): the disk that was there out first; a
; beep if it is not a disk that can be read. Its window opens
insert_disk:
        movem.l d0-d4/a0-a1,-(sp)
        move.w  W_SEL(a3),d0
        bmi     .cannot
        jsr     entry_source                    ; → src_buf its path, D3 = 1 a folder
        tst.w   d3
        bne     .cannot
        lea     name_buf,a0
        bsr     is_image
        bne     .cannot
        moveq   #0,d4
        lea     ext_iso,a1
        jsr     has_ext
        bne.s   .drive
        moveq   #1,d4
.drive: bsr     disk_out
        move.l  #src_buf,HOST+HOST_ARG0
        bsr     disk_top
        move.l  a0,HOST+HOST_ARG1
        clr.l   HOST+HOST_ARG2
        move.l  #1,HOST+HOST_ARG3
        move.l  #HOST_ARCEXTRACT,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi.s   .bad
        bsr     disk_dir                        ; (a disk with nothing on it: its folder all the same)
        move.l  a0,HOST+HOST_ARG0
        move.l  #HOST_MKDIR,HOST+HOST_CMD
        bsr     disk_flag
        move.w  #1,(a1)
        moveq   #DISK_INSERT,d0                 ; heard: the disk goes in, and the drive reads twice
        bsr     disk_heard
        bsr     disk_read
        bsr     disk_read
        jsr     render_desktop
        bsr     disk_dir
        jsr     open_window
        st      dirty
        bra.s   .done
.bad:   bsr     disk_out                        ; (what was unpacked of it, if anything)
        jsr     render_desktop
        st      dirty
.cannot:
        jsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; The disk chosen on the desktop taken out (its menu): its windows close, and it is heard
eject_disk:
        movem.l d0/d4/a1,-(sp)
        move.w  desk_sel,d4
        sub.w   #DESK_DISK,d4
        bmi.s   .done
        cmp.w   #DRIVES,d4
        bhs.s   .done
        bsr     disk_flag
        tst.w   (a1)
        beq.s   .done
        bsr     disk_out
        moveq   #DISK_EJECT,d0
        bsr     disk_heard
        clr.w   desk_sel
        jsr     render_desktop
        st      dirty
.done:  movem.l (sp)+,d0/d4/a1
        rts

; Drive D4's folder away, and the windows on it closed
disk_out:
        movem.l d0/d2/a0-a1/a3,-(sp)
        moveq   #MAX_WIN-1,d2
.win:   move.l  d2,d0
        jsr     win_ptr
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .next
        bsr     is_on_disk
        bne.s   .next
        move.l  d2,d0
        jsr     close_window
.next:  dbf     d2,.win
        bsr     disk_top
        move.l  a0,HOST+HOST_ARG0
        move.l  #HOST_DELETE,HOST+HOST_CMD
        bsr     disk_flag
        clr.w   (a1)
        movem.l (sp)+,d0/d2/a0-a1/a3
        rts

; Where drive D4's icon is on the desktop → D0, D1: under the drive's, the CD's under the disk's if one is in
disk_place:
        jsr     drive_place
        add.w   #DISK_GAP,d1
        tst.w   d4
        beq.s   .done
        tst.w   disk_in
        beq.s   .done
        add.w   #DISK_GAP,d1
.done:  rts

; The disks' icons on the desktop, of those that are in (render_desktop's)
disk_icon:
        movem.l d0-d1/d4/d6/a0-a1,-(sp)
        moveq   #DRIVES-1,d4
.each:  bsr     disk_flag
        tst.w   (a1)
        beq.s   .next
        bsr     disk_place
        lea     pictures+P_FLOPPY,a0
        lea     txt_disk,a1
        tst.w   d4
        beq.s   .draw
        lea     pictures+P_CD,a0
        lea     txt_cd,a1
.draw:  moveq   #DESK_DISK,d6
        add.w   d4,d6
        jsr     desk_icon
.next:  dbf     d4,.each
        movem.l (sp)+,d0-d1/d4/d6/a0-a1
        rts

; Z set if the pointer is on a disk's icon, and then D3 which (DESK_DISK, DESK_CD) (desk_at's)
disk_at:
        movem.l d0-d2/d4/a1,-(sp)
        moveq   #DRIVES-1,d4
.each:  bsr     disk_flag
        tst.w   (a1)
        beq.s   .next
        bsr     disk_place
        move.w  mouse_x,d2
        sub.w   d0,d2
        bmi.s   .next
        cmp.w   #DRIVE_W,d2
        bge.s   .next
        move.w  mouse_y,d2
        sub.w   d1,d2
        bmi.s   .next
        cmp.w   #50,d2
        bge.s   .next
        moveq   #DESK_DISK,d3
        add.w   d4,d3
        cmp.w   d2,d2
        bra.s   .out
.next:  dbf     d4,.each
        moveq   #1,d2
.out:   movem.l (sp)+,d0-d2/d4/a1
        rts

; Drive D4 heard reading: one of its six recordings, another one each time
disk_read:
        move.l  d0,-(sp)
        move.w  disk_turn,d0
        addq.w  #1,d0
        cmp.w   #DISK_READS,d0
        bls.s   .turn
        moveq   #1,d0
.turn:  move.w  d0,disk_turn
        bsr     disk_heard
        move.l  (sp)+,d0
        rts

; Recording D0 (DISK_…) of drive D4 heard: now, or after those that are waiting (three wait at most)
disk_heard:
        movem.l d0-d1/a0,-(sp)
        tst.w   d4
        beq.s   .which
        addq.w  #8,d0                           ; (the CD's)
.which:
        tst.w   disk_snd
        beq.s   .now
        lea     disk_queue,a0
        moveq   #2,d1
.free:  tst.b   (a0)+
        dbeq    d1,.free
        bne.s   .done                           ; (no room: left out)
        move.b  d0,-(a0)
        bra.s   .done
.now:   bsr     disk_start
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Recording D0 read from its file and started in the drive's voice; disk_snd the frames it lasts
; (0 if it is not there: nothing is heard)
disk_start:
        movem.l d0-d2/a0-a2,-(sp)
        move.w  d0,d2
        lea     look_path,a1                    ; (a path's room: /system/sounds/disk/access1.raw)
        lea     disk_sounds,a0
        cmp.w   #8,d2
        bls.s   .folder
        subq.w  #8,d2                           ; (the CD's: the same names, in its folder)
        lea     cd_sounds,a0
.folder:
        jsr     copy_str
        lea     disk_names,a0
.name:  subq.w  #1,d2
        beq.s   .named
.past:  tst.b   (a0)+
        bne.s   .past
        bra.s   .name
.named: jsr     copy_str
        lea     txt_dotraw,a0
        jsr     copy_str
        lea     AUD+(DISK_VOICE*AUD_VOICE),a2
        move.l  #CMD_CUT,AUD_CMD(a2)
        lea     look_path,a0
        lea     disk_clip,a1
        move.l  #DISK_ROOM,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     .done
        lsr.l   #1,d0                           ; its frames
        move.l  #disk_clip,AUD_SMP_ADDR(a2)
        move.l  d0,AUD_SMP_LENGTH(a2)
        clr.l   AUD_LOOP_START(a2)
        clr.l   AUD_LOOP_END(a2)
        move.l  #DISK_RATE,AUD_SMP_RATE(a2)
        move.l  #60<<16,AUD_SMP_NOTE(a2)
        move.l  #60<<16,AUD_PITCH(a2)
        move.l  #2,AUD_SMP_FORMAT(a2)
        clr.l   AUD_OSC2(a2)
        clr.l   AUD_FILTER(a2)
        move.l  #80<<16,AUD_VOLUME(a2)
        clr.l   AUD_PAN(a2)
        clr.l   AUD_ATTACK(a2)
        clr.l   AUD_DECAY(a2)
        move.l  #100<<16,AUD_SUSTAIN(a2)
        move.l  #40<<16,AUD_RELEASE(a2)
        move.l  #CMD_KEYON,AUD_CMD(a2)
        mulu.l  #50,d0                          ; so many frames of the screen's, and one more
        divu.l  #DISK_RATE,d0
        addq.w  #1,d0
        move.w  d0,disk_snd
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; Each frame: the drive while it is heard. A recording at its end: the next that waits, or the voice an
; oscillator's again
disk_sound:
        movem.l d0/a0,-(sp)
        move.w  disk_snd,d0
        beq.s   .done
        subq.w  #1,d0
        move.w  d0,disk_snd
        bne.s   .done
        lea     AUD+(DISK_VOICE*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        clr.l   AUD_SMP_FORMAT(a0)
        lea     disk_queue,a0
        moveq   #0,d0
        move.b  (a0),d0
        beq.s   .done
        move.b  1(a0),(a0)+                     ; (those behind it a place forward)
        move.b  1(a0),(a0)+
        clr.b   (a0)
        bsr     disk_start
.done:  movem.l (sp)+,d0/a0
        rts

disk_sounds:    dc.b    "/system/sounds/disk/",0
disk_names:     dc.b    "access1",0,"access2",0,"access3",0,"access4",0,"access5",0,"access6",0,"insert",0,"eject",0
txt_dotraw:     dc.b    ".raw",0
txt_disk_dir:   dc.b    ".disk-a/",0
txt_disk_top:   dc.b    "/.disk-a/",0
txt_disk:       dc.b    "A:",0
cd_sounds:      dc.b    "/system/sounds/cd/",0
txt_cd_dir:     dc.b    ".disk-cd/",0
txt_cd_top:     dc.b    "/.disk-cd/",0
txt_cd:         dc.b    "CD:",0
ext_iso:        dc.b    "iso",0
txt_i_insert:   dc.b    "Insert Disk",0
txt_i_eject:    dc.b    "Eject",0
ext_images:     dc.b    "st",0,"msa",0,"adf",0,"dms",0,"iso",0,0
        even
ctx_image:                                      ; a disk's image: as any file's, and Insert Disk
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_INSERT
        dc.l    txt_i_insert
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    -1
ctx_disk:                                       ; the disk on the desktop
        dc.w    ACT_OPENDESK
        dc.l    txt_i_open
        dc.w    ACT_EJECT
        dc.l    txt_i_eject
        dc.w    -1
