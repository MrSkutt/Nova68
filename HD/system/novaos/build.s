; ════════════════════════════════════════════════════════════════════════
; Basic programs (and sources) built and run
; ════════════════════════════════════════════════════════════════════════

; Find (system/apps/find.app) opened, or brought to the front, to look in the folder chosen in
; folder window A3, or in A3's own (as a folder dropped on it: EV_FILE)
find_in:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  W_SEL(a3),d0
        bmi.s   .own
        bsr     entry_path                      ; → A0 = path_buf, D1 its icon
        cmp.w   #I_FOLDER,d1
        beq.s   .slash
.own:   lea     W_PATH(a3),a0                   ; ("" the drive's top, or "asm/demo/")
        lea     path_buf,a1
        bsr     copy_str
.slash: lea     path_buf,a0                     ; a folder's path ends with /
        tst.b   (a0)
        beq.s   .open
.end:   tst.b   (a0)+
        bne.s   .end
        cmp.b   #'/',-2(a0)
        beq.s   .open
        move.b  #'/',-1(a0)
        clr.b   (a0)
.open:  lea     path_buf,a0
        lea     find_app_path,a1
        moveq   #0,d3
        bsr     open_in_app
        movem.l (sp)+,d0-d3/a0-a1
        rts

; Entry D0 of window A3: its path from the drive's top into path_buf → A0 = path_buf, D1 = its icon
entry_path:
        movem.l d0/a1-a2,-(sp)
        bsr     entry_name
        move.l  a0,a2
        lea     path_buf,a1
        lea     W_PATH(a3),a0
        bsr     copy_str
        move.l  a2,a0
        bsr     copy_str
        move.l  a2,a0
        bsr     icon_of
        moveq   #0,d1
        move.w  d0,d1
        lea     path_buf,a0
        movem.l (sp)+,d0/a1-a2
        rts

; Z set if the name A0 is a source that can be built: .bas or .s
is_source:
        move.l  a1,-(sp)
        lea     ext_bas,a1
        bsr     has_ext
        beq.s   .done
        lea     ext_s,a1
        bsr     has_ext
.done:  move.l  (sp)+,a1
        rts

; The source A0 (.bas or .s, from the drive's top) built into the program beside it, if that is
; older, by the host (BUILD), and run; what went wrong in a window
build_run:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     build_source
        tst.l   d0
        bne.s   .done
        lea     ext_app,a0                      ; an app (the host names it .app): in a window
        bsr.s   .beside
        bsr     is_app_file
        beq.s   .app
        lea     ext_n68,a0                      ; a program (.n68; an app built before, too)
        bsr.s   .beside
        bsr     is_app_file
        bne.s   .program
.app:   lea     path_buf,a0
        bsr     open_app
        bra.s   .done
.program:
        lea     path_buf,a0
        bsr     launch
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts
; (the source's name with the extension A0, in path_buf → A0)
.beside:
        move.l  a0,-(sp)
        lea     build_src,a0
        lea     path_buf,a1
        bsr     copy_str
.dot:   cmp.b   #'.',-(a1)
        bne.s   .dot
        addq.l  #1,a1
        move.l  (sp)+,a0
        bsr     copy_str
        lea     path_buf,a0
        rts

; Z set if the file A0 (from the drive's top) is an app: a program with "NAPP" first in its text
is_app_file:
        movem.l d0-d1/a0-a1,-(sp)
        lea     app_path,a1
        move.b  #'/',(a1)+
        bsr     copy_str
        lea     app_path,a0
        lea     app_peek,a1
        moveq   #32,d1
        rom     ROM_LOAD
        cmp.l   #32,d0
        bne.s   .no
        cmp.w   #$601A,app_peek
        bne.s   .no
        cmp.l   #"NAPP",app_peek+28             ; (Z: an app)
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d1/a0-a1               ; (the flags kept)
        rts

; The source A0 built into the program beside it, if that is older → D0 = 0 when it is, else an
; error: what went wrong is shown (ERR_BUILD: the errors, with Show Line), or beeped
build_source:
        movem.l d1/a0-a1,-(sp)
        lea     build_src,a1                    ; kept, for the errors' window
        bsr     copy_str
        move.w  #1,busy                         ; the busy pointer while it is built
        bsr     draw_pointer
        rom     ROM_WAITVBL
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     build_src,a0
        bsr     copy_str
        move.l  #file_buf,HOST+HOST_ARG0
        move.l  #build_msg,HOST+HOST_ARG1
        move.l  #HOST_BUILD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bra.s   .check
.wait:  rom     ROM_WAITVBL                     ; built as the frame goes on: asked again after it
        move.l  #HOST_BUILT,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
.check: cmp.l   #1,d0
        beq.s   .wait
        clr.w   busy
        bsr     draw_pointer
        tst.l   d0
        beq.s   .done
        cmp.l   #ERR_BUILD,d0
        bne.s   .cannot
        bsr     open_errors
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; The source that could not be built, in the app for texts, at its first error's line
show_error:
        movem.l d0/d3/a0,-(sp)
        move.l  build_msg,d3                    ; the line, from 1 (0: none)
        bpl.s   .line
        moveq   #0,d3
.line:  lea     build_src,a0
        bsr     open_text
        movem.l (sp)+,d0/d3/a0
        rts
