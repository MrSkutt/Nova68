; ════════════════════════════════════════════════════════════════════════
; Disks: a disk's image on the drive (an Atari ST's .st or .msa, an Amiga's .adf or .dms) goes in drive A,
; a CD's (.iso) in the CD drive, with Insert Disk in the right button's menu on it; a hard disk's image, as
; the emulators keep them (.hdf, .hda, .img, .ima, .hd, .vhd), is a third drive, HD:, with Mount Drive.
; What is on it is unpacked by the host (HOST_ARCEXTRACT) into a folder of its own that is not shown,
; /.disk-a, /.disk-cd or /.disk-hd, as the Trash is: an icon on the desktop under the drive's, A:, CD: or
; HD:, opens it as any folder, to copy from. Eject, in the icon's menu, takes it out. A drive is heard:
; recordings of it (system/sounds/disk, system/sounds/cd; see the README there), played one after the other
; in one of the sound chip's voices; the hard disk is not heard.
; The Control Panel's Drives (disk_set): bit 0 the drives are not heard; bit 1 they are as slow as they
; were: a copy from a disk then takes the time the drive took, and drive A is heard reading all the while.
; Where a drive is told, it is D4: 0 drive A, 1 the CD's, 2 the hard disk's.
; At the end of the code: what is before it stays within a bsr's reach.
; ════════════════════════════════════════════════════════════════════════

DESK_DISK       equ     3                       ; the desktop's icons: 1 the drive, 2 the Trash, 3 the disk in A,
DESK_CD         equ     4                       ; 4 the CD, 5 the hard disk
DESK_HD         equ     5
DRIVES          equ     3
DISK_GAP        equ     58                      ; a disk's icon: so far under the one above it
DISK_VOICE      equ     30                      ; the voice a drive is heard in
DISK_RATE       equ     22050                   ; its recordings: so many a second, 16 bits
DISK_READS      equ     6                       ; the recordings: 1–6 the drive reading (access1.raw …),
DISK_INSERT     equ     7                       ; a disk put in,
DISK_EJECT      equ     8                       ; and taken out (the CD's: these and 8 more)
DISK_FRAME      equ     200                     ; as slow as they were: the bytes a frame from a disk (12 KB a
CD_FRAME        equ     2500                    ; second), from a CD (150 KB)
HD_FRAME        equ     8333                    ; and from the hard drive (500 KB)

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
        bsr     disk_look                       ; (its own icon, if it has one)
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
        cmp.w   #1,d4
        beq.s   .a
        lea     txt_hd_dir,a0
.a:     rts
disk_top:
        lea     txt_disk_top,a0
        tst.w   d4
        beq.s   .a
        lea     txt_cd_top,a0
        cmp.w   #1,d4
        beq.s   .a
        lea     txt_hd_top,a0
.a:     rts
; Drive D4 → A0: its name (A:, CD:, HD:)
disk_name:
        lea     txt_disk,a0
        tst.w   d4
        beq.s   .a
        lea     txt_cd,a0
        cmp.w   #1,d4
        beq.s   .a
        lea     txt_hd,a0
.a:     rts

; Z set if the name A0 is a disk's image, by its ending; is_hard: a hard disk's, A0 an entry's name (its size
; before it): an .img or .ima no larger than a disk (2 MB) is a disk's, as a PC's disk read into one
is_hard:
        movem.l a1,-(sp)
        lea     ext_hards,a1
        cmp.l   #(2048*1024)+1,-8(a0)
        bhs.s   in_exts
        lea     ext_never,a1
        bra.s   in_exts
is_image:
        movem.l a1,-(sp)
        lea     ext_images,a1
in_exts:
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

; Z set if window A3 shows a disk's top, and then A0 its name (A:, CD:, HD:); is_disk: Z only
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
.found: bsr     disk_name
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

; The image chosen in window A3 put in its drive (a .iso the CD's, a hard disk's its own): the disk that was
; there out first; a box if it is not a disk that can be read, or there is no room for what is on it. The
; busy pointer while it is unpacked; then its window opens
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
        bne.s   .hard
        moveq   #1,d4
        bra.s   .drive
.hard:  move.w  W_SEL(a3),d0
        jsr     entry_name
        bsr     is_hard
        bne.s   .drive
        moveq   #2,d4
.drive: bsr     disk_put
        bra.s   .done
.cannot:
        jsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; The image src_buf put in the drive D4 (0 drive A, 1 the CD's, 2 the hard disk's): unpacked, shown on the
; desktop and opened; if it cannot be, that is said by the main loop (disk_why)
disk_put:
        movem.l d0-d4/a0-a1,-(sp)
        lea     src_buf,a0                      ; (kept while the disk that is in the drive is asked about)
        lea     disk_src,a1
        jsr     copy_str
        bsr     disk_keep                       ; what was changed on that one is written first, if it is wanted
        bne     .done
        lea     disk_src,a0
        lea     src_buf,a1
        jsr     copy_str
        bsr     disk_out
        move.w  #1,busy
        jsr     draw_pointer
        rom     ROM_WAITVBL
        move.l  #src_buf,HOST+HOST_ARG0
        bsr     disk_top
        move.l  a0,HOST+HOST_ARG1
        clr.l   HOST+HOST_ARG2
        move.l  #1,HOST+HOST_ARG3
        tst.w   d4                              ; (drive A's: the host notes whose image the folder holds, and an
        bne.s   .plain                          ;   empty disk, formatted, is one too)
        move.l  #1+4,HOST+HOST_ARG3
.plain: move.l  #HOST_ARCEXTRACT,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        clr.w   busy
        jsr     draw_pointer
        tst.l   d0
        bmi.s   .bad                            ; (not a disk that can be read)
        bne.s   .in
        tst.w   d4                              ; nothing on it: an empty disk goes in drive A, to be filled
        bne.s   .bad
.in:    bsr     disk_flag
        move.w  #1,(a1)
        bsr     disk_look                       ; (its own icon, if it has one)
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
        moveq   #1,d1                           ; said in a box, by the main loop: it cannot be read (1; 2 a hard
        cmp.w   #2,d4                           ; disk's), or there is no room for it (3, 4)
        bne.s   .kind
        moveq   #2,d1
.kind:  cmp.l   #ERR_FULL,d0
        bne.s   .why
        addq.w  #2,d1
.why:   move.w  d1,disk_why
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
        bsr     eject_drive
.done:  movem.l (sp)+,d0/d4/a1
        rts

; The disk in drive D4 taken out, if one is in it
eject_drive:
        movem.l d0/a1,-(sp)
        bsr     disk_flag
        tst.w   (a1)
        beq.s   .done
        bsr     disk_keep                       ; (what was changed on it is written first, if it is wanted)
        bne.s   .done
        bsr     disk_out
        moveq   #DISK_EJECT,d0
        bsr     disk_heard
        clr.w   desk_sel
        jsr     render_desktop
        st      dirty
.done:  movem.l (sp)+,d0/a1
        rts

; Drive D4's disk before it leaves the drive. Drive A's, if what is on it has been changed: its image is written
; from it, if that is wanted (the host compares the folder with the image and lays the image out anew:
; HOST_DISKSAVE), and the drive is heard → Z set: it may leave. Z clear: it stays in (Cancel; more on it than it
; holds; the image could not be written). Return writes and Esc cancels; only a button leaves without writing.
; A real drive's disk that is shown as it is (rd_real = 1) is asked about in the same way, and written to the
; disk itself (keep_real, in realdisk.s)
disk_keep:
        movem.l d0-d2/a0-a2,-(sp)
        moveq   #0,d2                           ; (D2 = 1: it stays)
        tst.w   d4
        bne     .out
        bsr     disk_flag
        tst.w   (a1)
        beq     .out
        cmp.w   #1,rd_real                      ; (a real drive's disk, shown as it is: written to the disk itself)
        beq     .real
        moveq   #0,d1
        bsr     .host
        cmp.l   #2,d0
        beq     .fixed
        cmp.l   #4,d0
        beq     .gone
        cmp.l   #1,d0
        beq.s   .changed
        cmp.l   #3,d0
        bne     .out                            ; (as it was, or not an image's disk)
.changed:
        lea     txt_dk_changed,a0
        lea     txt_dk_write,a1
        bsr     .ask
        cmp.l   #2,d0                           ; Don't Write: it leaves as its image is
        beq     .out
        cmp.l   #1,d0
        bne     .stay                           ; (Cancel)
        move.w  #1,busy
        jsr     draw_pointer
        rom     ROM_WAITVBL
        moveq   #1,d1
        bsr     .host
        clr.w   busy
        jsr     draw_pointer
        tst.l   d0
        bne.s   .failed
        bsr     disk_read                       ; (heard: the drive writes)
        bsr     disk_read
        bra     .out
.failed:
        lea     txt_dk_failed,a0
        cmp.l   #3,d0
        bne.s   .tell
        lea     disk_say,a1                     ; more than it holds: how much it is, and how much the disk has
        lea     txt_dk_full1,a0
        jsr     copy_str
        move.l  disk_stat,d0
        jsr     put_number
        lea     txt_dk_full2,a0
        jsr     copy_str
        move.l  disk_stat+4,d0
        jsr     put_number
        lea     txt_dk_full3,a0
        jsr     copy_str
        lea     disk_say,a0
.tell:  sub.l   a1,a1                           ; (OK)
        lea     txt_dk_title,a2
        moveq   #ALERT_WARNING,d1
        rom     ROM_ALERT
        bra.s   .stay
.gone:  lea     txt_dk_gone,a0                  ; (its image moved, renamed or deleted since it went in)
        bra.s   .leave
.fixed: lea     txt_dk_fixed,a0
.leave: lea     txt_dk_eject,a1
        bsr     .ask
        cmp.l   #1,d0
        beq.s   .out
.stay:  moveq   #1,d2
.out:   tst.w   d2
        movem.l (sp)+,d0-d2/a0-a2
        rts
.real:  moveq   #0,d1                           ; what is in its folder is not what its list of files tells?
        bsr     .host
        cmp.l   #1,d0
        bne     .out
        lea     txt_rk_changed,a0
        lea     txt_dk_write,a1
        bsr     .ask
        cmp.l   #2,d0                           ; Don't Write: it leaves, and the disk is as it was
        beq     .out
        cmp.l   #1,d0
        bne     .stay                           ; (Cancel)
        jsr     keep_real                       ; → D0 = 1: not written, and as it was: it stays (why is said)
        cmp.w   #1,d0
        beq     .stay
        bra     .out
.host:  bsr     disk_top                        ; → D0: HOST_DISKSAVE told (D1 = 0) or the image written (1)
        move.l  a0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  #disk_stat,HOST+HOST_ARG2
        move.l  #HOST_DISKSAVE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        rts
.ask:   lea     txt_dk_title,a2                 ; → D0: the button pressed
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT
        rts

; Drive D4's folder away, and the windows on it closed
disk_out:
        movem.l d0/d2/a0-a1/a3,-(sp)
        tst.w   d4                              ; (drive A's: not the real drive's disk any more)
        bne.s   .other
        clr.w   rd_real
.other:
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
        tst.w   d4
        bne.s   .out
        clr.l   disk_own                        ; (and its own icon)
.out:   movem.l (sp)+,d0/d2/a0-a1/a3
        rts

; Where drive D4's icon is on the desktop → D0, D1: under the drive's, and under those of the drives before it
; that have a disk in
disk_place:
        jsr     drive_place
        add.w   #DISK_GAP,d1
        movem.l d2/a1,-(sp)
        lea     disk_in,a1
        move.w  d4,d2
        bra.s   .next
.each:  tst.w   (a1)+
        beq.s   .next
        add.w   #DISK_GAP,d1
.next:  dbf     d2,.each
        movem.l (sp)+,d2/a1
        rts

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
        cmp.w   #1,d4
        beq.s   .draw
        lea     icons+(I_DRIVE*1024),a0         ; (the hard disk: as the drive's own)
        lea     txt_hd,a1
.draw:  moveq   #DESK_DISK,d6
        add.w   d4,d6
        tst.w   d4                              ; drive A's disk with an icon of its own: that one
        bne.s   .plain
        tst.w   disk_own
        beq.s   .plain
        movem.l d2-d3,-(sp)
        lea     disk_pic,a0
        move.w  disk_own,d2
        move.w  disk_own+2,d3
        jsr     desk_icon_of
        movem.l (sp)+,d2-d3
        bra.s   .next
.plain: jsr     desk_icon
.next:  dbf     d4,.each
        movem.l (sp)+,d0-d1/d4/d6/a0-a1
        rts

; Drive A's disk: its own icon, if it has one, as an Amiga's disk may (Disk.info, at its top). The host reads
; it (HOST_ICONREAD): the picture in the colours of the Amiga's desktop, no larger than DICON_W × DICON_H, a
; long a pixel. Each pixel is made the nearest of NovaOS's colours for pictures and icons (40–255); what is
; around the picture stays see-through (0). disk_own its width and height, 0 if it has none.
; (The recording's room is where the host writes it: nothing is heard from it just now.)
disk_look:
        movem.l d0-d7/a0-a3,-(sp)
        clr.l   disk_own
        tst.w   d4
        bne     .done
        tst.w   disk_snd                        ; (a recording is heard from that room: not now)
        bne     .done
        move.l  #txt_disk_icon,HOST+HOST_ARG0
        move.l  #disk_clip,HOST+HOST_ARG1
        move.l  #(DICON_W<<16)|DICON_H,HOST+HOST_ARG2
        move.l  #HOST_ICONREAD,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble     .done
        lea     disk_clip,a0
        moveq   #0,d6
        moveq   #0,d7
        move.w  (a0)+,d6                        ; D6 × D7
        move.w  (a0)+,d7
        beq     .done
        tst.w   d6
        beq     .done
        cmp.w   #DICON_W,d6
        bhi     .done
        cmp.w   #DICON_H,d7
        bhi     .done
        move.w  d6,d5
        mulu.w  d7,d5                           ; D5 = its pixels
        lea     disk_pic,a1
        moveq   #0,d3                           ; D3 = the pixel before, D4 = what it was made
        moveq   #0,d4
.pixel: move.l  (a0)+,d0
        bmi.s   .solid
        moveq   #0,d4                           ; (see-through)
        moveq   #0,d3
        bra.s   .put
.solid: cmp.l   d3,d0                           ; (as the one before: the same again)
        beq.s   .put
        move.l  d0,d3
        bsr.s   .nearest
.put:   move.b  d4,(a1)+
        subq.l  #1,d5
        bne.s   .pixel
        move.w  d6,disk_own
        move.w  d7,disk_own+2
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
.nearest:                                       ; the colour D0 ($xxRRGGBB) → D4 = the nearest of colours 40–255
        movem.l d0-d3/d5-d7/a0,-(sp)
        move.l  d0,d5                           ; D5, D6, D7 = its red, green and blue
        swap    d5
        and.l   #$FF,d5
        move.l  d0,d6
        lsr.w   #8,d6
        and.l   #$FF,d6
        move.l  d0,d7
        and.l   #$FF,d7
        lea     palette+(40*4),a0
        moveq   #40,d2                          ; D2 = the colour tried
        move.l  #$7FFFFFFF,d3                   ; D3 = the nearest so far: how far it is
.try:   addq.l  #1,a0                           ; ($AARRGGBB)
        moveq   #0,d0
        move.b  (a0)+,d0
        sub.w   d5,d0
        muls.w  d0,d0
        moveq   #0,d1
        move.b  (a0)+,d1
        sub.w   d6,d1
        muls.w  d1,d1
        add.l   d1,d0
        moveq   #0,d1
        move.b  (a0)+,d1
        sub.w   d7,d1
        muls.w  d1,d1
        add.l   d1,d0
        cmp.l   d3,d0
        bhs.s   .far
        move.l  d0,d3
        move.w  d2,d4
.far:   addq.w  #1,d2
        cmp.w   #256,d2
        blo.s   .try
        movem.l (sp)+,d0-d3/d5-d7/a0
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
        btst    #0,disk_set                     ; (the drives are not heard)
        bne.s   .done
        cmp.w   #2,d4                           ; (nor the hard disk: there is no recording of one)
        beq.s   .done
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
        tst.w   disk_why
        beq.s   .read
        bsr     disk_tell
.read:  movem.l d0/a0,-(sp)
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

; A box: the disk could not be read
disk_tell:
        movem.l d0-d1/a0-a2,-(sp)
        move.w  disk_why,d0
        clr.w   disk_why
        cmp.w   #5,d0                           ; (5 and on: a real disk's)
        blo.s   .image
        lea     txt_rd_title,a2
        subq.w  #5,d0
        lsl.w   #2,d0
        lea     rd_whys,a0
        move.l  (a0,d0.w),a0
        bra.s   .say
.image: lea     txt_i_insert,a2
        btst    #0,d0                           ; (2 and 4: a hard disk's)
        bne.s   .title
        lea     txt_i_mount,a2
.title: lea     txt_disk_room,a0
        cmp.w   #3,d0
        bhs.s   .say
        lea     txt_disk_none,a0
        cmp.w   #1,d0
        beq.s   .say
        lea     txt_hd_none,a0
.say:   sub.l   a1,a1                           ; (OK)
        moveq   #ALERT_WARNING,d1
        rom     ROM_ALERT
        movem.l (sp)+,d0-d1/a0-a2
        rts

txt_disk_none:  dc.b    "There are no files on this disk that NovaOS can read. It may load its own way, as many a game's or a demo's disk does, or be empty.",0
txt_hd_none:    dc.b    "NovaOS cannot read this hard disk's image. It reads the Amiga's own file systems (OFS and FFS) and FAT, as the Atari and the PC have; this one may be of another kind, as PFS or SFS.",0
txt_disk_room:  dc.b    "There is not room on the drive for what is on this image.",0
disk_sounds:    dc.b    "/system/sounds/disk/",0
disk_names:     dc.b    "access1",0,"access2",0,"access3",0,"access4",0,"access5",0,"access6",0,"insert",0,"eject",0
txt_dotraw:     dc.b    ".raw",0
txt_disk_dir:   dc.b    ".disk-a/",0
txt_disk_top:   dc.b    "/.disk-a/",0
txt_disk_icon:  dc.b    "/.disk-a/Disk.info",0
txt_disk:       dc.b    "A:",0
cd_sounds:      dc.b    "/system/sounds/cd/",0
txt_cd_dir:     dc.b    ".disk-cd/",0
txt_cd_top:     dc.b    "/.disk-cd/",0
txt_cd:         dc.b    "CD:",0
txt_hd_dir:     dc.b    ".disk-hd/",0
txt_hd_top:     dc.b    "/.disk-hd/",0
txt_hd:         dc.b    "HD:",0
ext_iso:        dc.b    "iso",0
txt_dk_title:   dc.b    "Drive A",0
txt_dk_changed: dc.b    "What is on the disk in drive A has been changed. Write it to the disk's image?",0
txt_dk_write:   dc.b    "Write|Don't Write|Cancel",0
txt_dk_fixed:   dc.b    "What has been changed on the disk in drive A cannot be kept: NovaOS writes to a PC's, an Atari ST's and an Amiga's plain images (.img, .st, .adf), not to one of this kind.",0
txt_dk_gone:    dc.b    "The image of the disk in drive A is not where it was (moved, renamed or deleted), so what is on the disk cannot be written to it. Eject the disk, and what is on it is gone.",0
txt_dk_eject:   dc.b    "Eject|Cancel",0
txt_dk_full1:   dc.b    "What is on the disk in drive A is more than it holds: ",0
txt_dk_full2:   dc.b    " KB, and the disk has room for ",0
txt_dk_full3:   dc.b    " KB. The disk stays in the drive: take something away, or eject it with Don't Write.",0
txt_dk_failed:  dc.b    "The disk's image could not be written. The disk stays in the drive.",0
txt_i_insert:   dc.b    "Insert Disk",0
txt_i_mount:    dc.b    "Mount Drive",0
txt_i_eject:    dc.b    "Eject",0
ext_images:     dc.b    "st",0,"msa",0,"adf",0,"dms",0,"iso",0
ext_hards:      dc.b    "hdf",0,"hda",0,"img",0,"ima",0,"hd",0,"vhd",0,0
ext_never:      dc.b    "hdf",0,"hda",0,"hd",0,"vhd",0,0       ; (those that are never a disk's)
        even
ctx_hard:                                       ; a hard disk's image: as any file's, and Mount Drive
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_INSERT
        dc.l    txt_i_mount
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
ctx_image:                                      ; a disk's image: as any file's, Insert Disk and Write to Real Disk
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_INSERT
        dc.l    txt_i_insert
        dc.w    ACT_WRITEDISK
        dc.l    txt_rd_write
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
ctx_real:                                       ; … a real drive's, shown in drive A (realdisk.s)
        dc.w    ACT_OPENDESK
        dc.l    txt_i_open
        dc.w    ACT_IMAGEDISK
        dc.l    txt_rd_make
        dc.w    ACT_WRITEDISK                   ; (here: what was changed in drive A, written to the disk)
        dc.l    txt_rk_item
        dc.w    ACT_EJECT
        dc.l    txt_i_eject
        dc.w    -1
