; Nova 68 – system ROM
;
; Starts the machine, sets up the vector table in RAM and a text screen in
; mode 1 (640 × 360, 80 × 45 characters), and offers an API through TRAP #1
; with the function number in D0. If the host has a start-up program, it is
; loaded and run. See docs/manual/34-rom.md.
;
; Build:  rmac -fr -m68040 -i../sdk -o nova68.rom nova68.s
;   (or vasmm68k_mot -Fbin -m68040 -quiet -I../sdk -o nova68.rom nova68.s)

        include "hardware.i"

ROM_VERSION     equ     $00000016       ; 0.22 (upper word = major, lower = minor)

; --- RAM used by the ROM -----------------------------------------------------

SUPER_STACK     equ     $00010000       ; the supervisor stack grows down from here
TEXT_SCREEN     equ     $00010000       ; the text screen's frame buffer (230 400 bytes)
FREE_RAM        equ     $00100000       ; first address the ROM does not use
PROGRAM_BASE    equ     FREE_RAM        ; programs are loaded here
PROGRAM_STACK   equ     RAM_SIZE        ; the program's stack grows down from the end of RAM
STACK_RESERVE   equ     $00100000       ; 1 MB the program must not fill

SCREEN_W        equ     640
SCREEN_H        equ     360
TEXT_COLS       equ     SCREEN_W/8      ; 80
TEXT_ROWS       equ     SCREEN_H/8      ; 45

; ROM variables, $0400–$0FFF
SV_START        equ     $0400
sv_vblcount     equ     $0400           ; L  vblanks since start
sv_vblhook      equ     $0404           ; L  the user's vblank routine or 0
sv_curx         equ     $0408           ; W  cursor column (0–80, 80 = end of line)
sv_cury         equ     $040A           ; W  cursor row (0–44)
sv_fg           equ     $040C           ; B  text colour (palette index)
sv_bg           equ     $040D           ; B  background colour (palette index)
sv_screen       equ     $0410           ; L  address of the text screen
sv_exitsp       equ     $0414           ; L  the ROM's stack while a program runs, 0 = no program
sv_progend      equ     $0418           ; L  first free address after the program's BSS
sv_path         equ     $0500           ; 256 bytes: the start-up program's path
SV_PATH_SIZE    equ     256
sv_header       equ     $0600           ; 28 bytes: the program header
sv_dir          equ     $0700           ; 128 bytes: the program list's folder ("" or "asm/demo/")
SV_DIR_SIZE     equ     128
sv_sel          equ     $0780           ; L  the chosen entry
sv_count        equ     $0784           ; L  entries in the folder
sv_top          equ     $0788           ; L  the first entry shown
sv_last         equ     $078C           ; L  the last program's exit code or error
sv_lastkind     equ     $0790           ; W  0 nothing to tell, 1 it ended, 2 it could not start
sv_name         equ     $0800           ; 64 bytes: an entry's name
sv_full         equ     $0840           ; 256 bytes: the path of the program to start
sv_rundir       equ     $0A00           ; 128 bytes: the running program's folder from the drive's top
sv_shell        equ     $0A80           ; 256 bytes: the program to start again when one ends ("" = none)
sv_next         equ     $0B80           ; 256 bytes: the program ROM_RUN asked for ("" = none)
sv_runpath      equ     $0C80           ; 256 bytes: the path of a program being started, from the top
sv_inshell      equ     $0D80           ; B  the running program is the shell
sv_chain        equ     $0D81           ; B  the program ended by asking for another: no message
sv_entry0       equ     $0D84           ; L  D0 for the next program (the shell: how the other ended)
sv_entry1       equ     $0D88           ; L  D1 (its exit code or error)
sv_cvbuf        equ     $0D90           ; L  the canvas drawn on (gui.s)
sv_cvstride     equ     $0D94           ; W  its bytes a line
sv_cvw          equ     $0D96           ; W  its width
sv_cvh          equ     $0D98           ; W  its height
sv_clipx0       equ     $0D9A           ; W  the clip: left, top, right, bottom (the last two not included)
sv_clipy0       equ     $0D9C           ; W
sv_clipx1       equ     $0D9E           ; W
sv_clipy1       equ     $0DA0           ; W
sv_theme        equ     $0DA4           ; 8 bytes: the controls' colours
sv_alerthook    equ     $0DAC           ; L  what shows alerts instead of the ROM (NovaOS's), 0 none
sv_memcount     equ     $0DB0           ; W  the program's blocks (MemAlloc) in AM_TABLE
sv_memhook      equ     $0DB4           ; L  what gives memory instead of the ROM (NovaOS's), 0 none
sv_appwinhook   equ     $0DB8           ; L  what opens an app's own windows (NovaOS), 0 none
sv_confont      equ     $0DBC           ; L  the console's font (ConsoleFont: an 8 × 8 .n68f), 0 the ROM's
sv_guifont      equ     $0DC0           ; L  the GUI's font (GuiFont: an .n68f, 10 rows at most), 0 the ROM's
sv_printhook    equ     $0DC4           ; L  what shows Print's sheet (PrintAsk: NovaOS's), 0 none
sv_guishape     equ     $0DC8           ; W  the controls' corners round (0), square (1), or square and raised (2) …
sv_guilight     equ     $0DCA           ; B  … with this colour along their top and left …
sv_guidark      equ     $0DCB           ; B  … and this along their foot and right (GuiShape)
SV_END          equ     $1000

; Standard colours (palette indices)
COL_BLACK       equ     0
COL_LIGHTBLUE   equ     3
COL_RED         equ     9
COL_LIGHTGRAY   equ     14
COL_WHITE       equ     15

; ============================================================================
; ROM header
; ============================================================================

        org     ROM_BASE

        dc.l    SUPER_STACK             ; $00  initial SSP
        dc.l    start                   ; $04  initial PC
        dc.b    "N68R"                  ; $08  magic
        dc.l    ROM_VERSION             ; $0C  version
        dc.l    font                    ; $10  the system font, 256 × 8 bytes
        dc.l    FREE_RAM                ; $14  first free RAM address
        dc.l    0,0                     ; $18  reserved

; ============================================================================
; Start-up
; ============================================================================

start:
        move.w  #$2700,sr
        lea     SUPER_STACK,sp
        moveq   #0,d0
        movec   d0,vbr

        ; Clear the ROM variables.
        lea     (SV_START).w,a0
        move.w  #(SV_END-SV_START)/4-1,d0
.clrsv: clr.l   (a0)+
        dbf     d0,.clrsv

        bsr     init_system
        bsr     boot_screen

        ; Does the host have a start-up program? Then load and run it.
        move.l  #sv_path,d1
        move.l  #SV_PATH_SIZE,d2
        moveq   #HOST_BOOTPATH,d0
        bsr     host_call
        tst.l   d0
        ble.s   .desktop
        lea     (sv_path).w,a1          ; an app (.app): NovaOS, which opens it
        bsr     str_end
        cmp.l   #sv_path+4,a1
        blo.s   .program
        cmp.b   #'.',-4(a1)
        bne.s   .program
        move.l  -4(a1),d0
        or.l    #$00202020,d0           ; (in small letters)
        cmp.l   #".app",d0
        beq.s   .novaos
.program:
        lea     (sv_path).w,a0
        bsr     run_chain
        bra.s   .list
        ; If not, NovaOS if it is on the drive (Shift held: the program list)
.desktop:
        btst    #1,INP+INP_KEYS+28      ; left Shift ($E1)
        bne.s   .list
        btst    #5,INP+INP_KEYS+28      ; right Shift ($E5)
        bne.s   .list
.novaos:
        lea     txt_novaos(pc),a0       ; its path, in RAM where the host reads it
        lea     (sv_runpath).w,a1
.name:  move.b  (a0)+,(a1)+
        bne.s   .name
        move.l  #sv_runpath,d1
        moveq   #0,d2
        moveq   #HOST_OPEN,d0
        bsr     host_call
        tst.l   d0
        bmi.s   .list
        move.l  d0,d1
        moveq   #HOST_CLOSE,d0
        bsr     host_call
        lea     (sv_runpath).w,a0
        bsr     run_chain
.list:  bra     launcher

; Idle (no drive): a blinking cursor, and what is typed is printed.
idle:
        bsr     wait_vbl
        move.l  d0,d3                   ; the vblank counter
        move.l  INP+INP_CHAR,d2
        beq.s   .blink
.char:  move.b  (sv_bg).w,d1            ; erase the cursor
        bsr     fill_cell
        cmp.l   #27,d2                  ; Esc prints nothing
        beq.s   .nextchar
        move.l  d2,d1
        bsr     put_char
.nextchar:
        move.l  INP+INP_CHAR,d2
        bne.s   .char
        move.b  (sv_fg).w,d1            ; the cursor shows at once after typing
        bsr     fill_cell
        bra.s   idle
.blink: move.l  d3,d1
        and.w   #31,d1
        bne.s   idle
        move.b  (sv_fg).w,d1
        btst    #5,d3
        beq.s   .draw
        move.b  (sv_bg).w,d1
.draw:  bsr     fill_cell
        bra.s   idle

; Vectors, video, text screen and interrupts as after reset. Leaves SR = $2000.
init_system:
        movem.l d0/a0-a1,-(sp)
        move.w  #$2700,sr

        ; All vectors from 2 upwards go to the error screen, except the ones we handle.
        lea     (8).w,a0
        lea     exception(pc),a1
        move.w  #256-2-1,d0
.vec:   move.l  a1,(a0)+
        dbf     d0,.vec
        lea     vblank(pc),a1
        move.l  a1,(VEC_LEVEL6).w
        lea     trap1(pc),a1
        move.l  a1,(VEC_TRAP1).w
        clr.l   (sv_vblhook).w
        clr.l   (sv_alerthook).w
        clr.l   (sv_memhook).w
        clr.w   (sv_memcount).w
        clr.l   (sv_appwinhook).w
        clr.l   (sv_confont).w
        clr.l   (sv_guifont).w
        clr.l   (sv_printhook).w
        clr.l   (sv_guishape).w
        bsr     gui_init

        ; Video: mode 1 with the text screen as the bitmap; no sprites, tile layers, scroll
        ; or line list left over from the program before.
        lea     VID,a0
        move.w  #0,VID_CTRL(a0)
        move.w  #1,VID_MODE(a0)
        move.l  #TEXT_SCREEN,VID_BITMAP(a0)
        move.l  #$000B0E1A,VID_BACKDROP(a0)
        clr.l   VID_COPPER(a0)
        clr.l   VID_SCROLLX(a0)
        clr.l   VID_MODULO(a0)
        clr.w   VID_TILE+TL_CTRL(a0)
        clr.w   VID_TILE+VID_TILE_SIZE+TL_CTRL(a0)
        lea     VID_SPRITE(a0),a1
        move.w  #VID_SPRITES-1,d0
.spr:   clr.w   SPR_CTRL(a1)
        lea     VID_SPRITE_SIZE(a1),a1
        dbf     d0,.spr
        bsr     init_palette

        move.l  #TEXT_SCREEN,(sv_screen).w
        move.b  #COL_LIGHTGRAY,(sv_fg).w
        move.b  #COL_BLACK,(sv_bg).w
        bsr     cls
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL

        ; The input as after reset: the keyboard plays controller 0, the computer's pointer shows
        move.w  #INP_KEYPAD,INP+INP_CTRL

        ; No music, and silent voices
        clr.l   SYS+SYS_TIMER_CTRL
        clr.b   (m_playing).w
        lea     AUD,a0
        moveq   #AUD_VOICES-1,d0
.cut:   move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.cut

        ; Only vblank enabled, nothing pending. Let the interrupts through.
        move.l  #-1,SYS+SYS_IRQ_PENDING
        move.l  #1<<IRQ_VBLANK,SYS+SYS_IRQ_ENABLE
        move.w  #$2000,sr
        movem.l (sp)+,d0/a0-a1
        rts

boot_screen:
        movem.l d1-d2/a0,-(sp)
        moveq   #COL_LIGHTBLUE,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        moveq   #2,d1
        moveq   #1,d2
        bsr     locate
        lea     txt_title(pc),a0
        bsr     print

        moveq   #COL_LIGHTGRAY,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        moveq   #2,d1
        moveq   #3,d2
        bsr     locate
        lea     txt_machine(pc),a0
        bsr     print
        moveq   #2,d1
        moveq   #4,d2
        bsr     locate
        lea     txt_rom(pc),a0
        bsr     print

        moveq   #COL_WHITE,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        moveq   #2,d1
        moveq   #6,d2
        bsr     locate
        lea     txt_ready(pc),a0
        bsr     print
        moveq   #2,d1
        moveq   #7,d2
        bsr     locate
        movem.l (sp)+,d1-d2/a0
        rts

; Palette: 16 colours of our own, a 6×6×6 colour cube (16–231) and 24 greys (232–255).
init_palette:
        movem.l d0-d5/a0-a1,-(sp)
        lea     VID+VID_PALETTE,a0
        lea     base_palette(pc),a1
        moveq   #16-1,d0
.base:  move.l  (a1)+,(a0)+
        dbf     d0,.base

        moveq   #0,d1                   ; red 0–5
.red:   moveq   #0,d2                   ; green 0–5
.green: moveq   #0,d3                   ; blue 0–5
.blue:  move.l  d1,d4
        mulu.w  #51,d4
        swap    d4                      ; $00RR0000
        move.w  d2,d5
        mulu.w  #51,d5
        lsl.w   #8,d5
        move.w  d5,d4                   ; $00RRGG00
        move.w  d3,d5
        mulu.w  #51,d5
        or.b    d5,d4                   ; $00RRGGBB
        or.l    #$FF000000,d4
        move.l  d4,(a0)+
        addq.w  #1,d3
        cmp.w   #6,d3
        bne.s   .blue
        addq.w  #1,d2
        cmp.w   #6,d2
        bne.s   .green
        addq.w  #1,d1
        cmp.w   #6,d1
        bne.s   .red

        moveq   #0,d1                   ; greys: 8, 18, …, 238
.gray:  move.w  d1,d4
        mulu.w  #10,d4
        addq.w  #8,d4
        move.l  d4,d5
        lsl.l   #8,d5
        or.b    d4,d5
        lsl.l   #8,d5
        or.b    d4,d5
        or.l    #$FF000000,d5
        move.l  d5,(a0)+
        addq.w  #1,d1
        cmp.w   #24,d1
        bne.s   .gray
        movem.l (sp)+,d0-d5/a0-a1
        rts

; ============================================================================
; Programs
; ============================================================================

; Loads and runs the program at path A0. The program starts in supervisor mode
; with SR = $2000, A0 = the load address, A1 = the first free address after
; the BSS and SP = the end of RAM. It ends with RTS or Exit (function 16), and
; the ROM then restores the machine and prints the code in D0.
run_program:
        movem.l d0-d7/a0-a6,-(sp)
        lea     (sv_full).w,a1          ; the path, for the program list's message
        cmp.l   a0,a1
        beq.s   .kept
        move.l  a0,a2
        move.w  #255-1,d0
.copy:  move.b  (a2)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
.kept:  move.l  a0,a5
        bsr     music_halt              ; (its song may be where the program goes)
        clr.l   (m_mute).w              ; (and its channels all heard)
        clr.l   (sv_alerthook).w        ; (its alerts the ROM's, until it says otherwise)
        clr.l   (sv_memhook).w          ; (its memory the ROM's, none given yet)
        clr.w   (sv_memcount).w
        clr.l   (sv_appwinhook).w       ; (no windows of its own: NovaOS gives those)
        clr.l   (sv_confont).w          ; (the console's font the ROM's)
        clr.l   (sv_guifont).w          ; (and the GUI's)
        clr.l   (sv_guishape).w         ; (its controls round, as they are made)
        clr.l   (sv_printhook).w        ; (Print's sheet: NovaOS's, when it says so)
        bsr     load_program
        tst.l   d0
        bmi.s   run_failed
        move.l  sp,(sv_exitsp).w
        lea     PROGRAM_STACK,sp
        lea     PROGRAM_BASE,a0
        move.l  (sv_progend).w,a1
        move.l  (sv_entry0).w,d0        ; 0, or for a shell started again: how the other ended
        move.l  (sv_entry1).w,d1
        clr.l   (sv_entry0).w
        clr.l   (sv_entry1).w
        moveq   #0,d2
        moveq   #0,d3
        moveq   #0,d4
        moveq   #0,d5
        moveq   #0,d6
        moveq   #0,d7
        jsr     (a0)
program_exit:                           ; D0 = the exit code, from RTS or Exit
        move.w  #$2700,sr
        move.l  (sv_exitsp).w,sp
        clr.l   (sv_exitsp).w
        move.l  d0,d7
        move.l  d0,(sv_last).w
        move.w  #1,(sv_lastkind).w
        bsr     init_system
        tst.b   (sv_chain).w            ; it asked for another program: nothing to tell
        beq.s   .tell
        clr.b   (sv_chain).w
        clr.w   (sv_lastkind).w
        bra.s   run_done
.tell:  lea     txt_exit(pc),a0
        bsr     print
        move.l  d7,d1
        bsr     print_dec
        lea     txt_exit2(pc),a0
        bsr     print
        bra.s   run_done
run_failed:
        move.l  d0,d7
        move.l  d0,(sv_last).w
        move.w  #2,(sv_lastkind).w
        moveq   #COL_RED,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        lea     txt_load1(pc),a0
        bsr     print
        move.l  a5,a0
        bsr     print
        lea     txt_load2(pc),a0
        bsr     print
        move.l  d7,d0
        bsr     error_text
        bsr     print
        moveq   #10,d1
        bsr     put_char
        moveq   #COL_LIGHTGRAY,d1
        bsr     set_color
run_done:
        movem.l (sp)+,d0-d7/a0-a6
        rts

; ============================================================================
; The program list: the drive's folders and programs, chosen with the keys
; ============================================================================

LIST_TOP        equ     9               ; the first row of the list
LIST_ROWS       equ     30
LIST_LEFT       equ     4
LIST_WIDTH      equ     60

KEY_RETURN      equ     $28
KEY_ESC         equ     $29
KEY_BACKSPACE   equ     $2A
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
KEY_DOWN        equ     $51
KEY_UP          equ     $52
KEY_ENTER       equ     $58             ; on the keypad

launcher:
        clr.b   (sv_dir).w
        clr.l   (sv_sel).w
        clr.l   (sv_top).w
.again: clr.b   (sv_name).w             ; the list is from the drive's top ("")
        move.l  #sv_name,d1
        moveq   #HOST_SETDIR,d0
        bsr     host_call
        bsr     list_count
        tst.l   d0
        bmi     idle                    ; no drive: the plain screen
        bsr     list_screen
.keys:  bsr     wait_vbl
.drain: tst.l   INP+INP_CHAR            ; typed text is not wanted here
        bne.s   .drain
.next:  move.l  INP+INP_KEY,d0
        beq.s   .keys
        bpl.s   .next                   ; let go of
        and.l   #$FFFF,d0
        move.l  (sv_sel).w,d1
        move.l  (sv_count).w,d2
        cmp.w   #KEY_UP,d0
        bne.s   .k1
        subq.l  #1,d1
        bra.s   .move
.k1:    cmp.w   #KEY_DOWN,d0
        bne.s   .k2
        addq.l  #1,d1
        bra.s   .move
.k2:    cmp.w   #KEY_PAGEUP,d0
        bne.s   .k3
        sub.l   #LIST_ROWS-1,d1
        bra.s   .move
.k3:    cmp.w   #KEY_PAGEDOWN,d0
        bne.s   .k4
        add.l   #LIST_ROWS-1,d1
        bra.s   .move
.k4:    cmp.w   #KEY_HOME,d0
        bne.s   .k5
        moveq   #0,d1
        bra.s   .move
.k5:    cmp.w   #KEY_END,d0
        bne.s   .k6
        move.l  d2,d1
        bra.s   .move
.k6:    cmp.w   #KEY_RETURN,d0
        beq.s   .enter
        cmp.w   #KEY_ENTER,d0
        beq.s   .enter
        cmp.w   #KEY_BACKSPACE,d0
        beq     .back
        cmp.w   #KEY_ESC,d0
        beq     .back
        bra.s   .next
        ; a new choice, kept inside the list and on the screen
.move:  cmp.l   d2,d1
        blt.s   .max
        move.l  d2,d1
        subq.l  #1,d1
.max:   tst.l   d1
        bpl.s   .min
        moveq   #0,d1
.min:   move.l  d1,(sv_sel).w
        bsr     list_scroll
        bsr     list_draw
        bra     .next

.enter: tst.l   (sv_count).w
        beq     .next
        move.l  (sv_sel).w,d0
        bsr     list_entry              ; → sv_name, D0 = its length
        lea     (sv_name).w,a0
        cmp.b   #'/',-1(a0,d0.l)
        bne.s   .start
        ; a folder: into it
        lea     (sv_dir).w,a1
        bsr     str_end
        move.l  a1,d1
        sub.l   #sv_dir,d1
        add.l   d0,d1
        cmp.l   #SV_DIR_SIZE-1,d1
        bhs     .next                   ; too deep
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        clr.l   (sv_sel).w
        clr.l   (sv_top).w
        bra     .again
.start: ; a program: it runs in its own folder, so its files are found beside it
        lea     (sv_dir).w,a0
        lea     (sv_runpath).w,a1
.path:  move.b  (a0)+,(a1)+
        bne.s   .path
        subq.l  #1,a1
        lea     (sv_name).w,a0
.pname: move.b  (a0)+,(a1)+
        bne.s   .pname
        lea     (sv_runpath).w,a0
        bsr     run_chain
        bra     .again

.back:  lea     (sv_dir).w,a1           ; up a folder: "asm/demo/" → "asm/"
        tst.b   (a1)
        beq     .next
        bsr     str_end
        subq.l  #1,a1                   ; the last /
.up:    cmp.l   #sv_dir,a1
        beq.s   .root
        cmp.b   #'/',-1(a1)
        beq.s   .cut
        subq.l  #1,a1
        bra.s   .up
.root:
.cut:   clr.b   (a1)
        clr.l   (sv_sel).w
        clr.l   (sv_top).w
        bra     .again

; ============================================================================
; Programs that start programs: ROM_RUN, and the shell started again
; ============================================================================

; Runs the program at A0 (a path from the drive's top), then any it asks for with ROM_RUN. When
; one ends and a program has made itself the shell (by asking), the shell starts again, with
; D0 = 1 if the other ended (D1 its exit code) or 2 if it could not start (D1 the error).
run_chain:
        movem.l d0/a0-a1,-(sp)
        clr.b   (sv_inshell).w
.run:   bsr     run_path
        tst.b   (sv_next).w
        beq.s   .ended
        lea     (sv_next).w,a0          ; the next one: taken, as it may ask for another
        lea     (sv_runpath).w,a1
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        clr.b   (sv_next).w
        clr.b   (sv_inshell).w
        lea     (sv_runpath).w,a0
        bra.s   .run
.ended: tst.b   (sv_shell).w
        beq.s   .done
        tst.b   (sv_inshell).w
        bne.s   .gone                   ; the shell itself ended
        moveq   #0,d0
        move.w  (sv_lastkind).w,d0
        move.l  d0,(sv_entry0).w
        move.l  (sv_last).w,(sv_entry1).w
        lea     (sv_shell).w,a0
        lea     (sv_runpath).w,a1
.shell: move.b  (a0)+,(a1)+
        bne.s   .shell
        st      (sv_inshell).w
        lea     (sv_runpath).w,a0
        bra.s   .run
.gone:  clr.b   (sv_shell).w
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Runs the program at A0, a path from the drive's top (a / before it or not), in its own folder
run_path:
        movem.l d0-d1/a0-a2,-(sp)
        cmp.b   #'/',(a0)
        bne.s   .nolead
        addq.l  #1,a0
.nolead:
        lea     (sv_runpath).w,a1       ; into sv_runpath, unless it is there already
        cmp.l   a0,a1
        beq.s   .split
        move.w  #255-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
.split: lea     (sv_runpath).w,a0       ; the name starts after the last /
        move.l  a0,a2
.find:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .find
        move.l  a0,a2
        bra.s   .find
.found: lea     (sv_runpath).w,a0       ; the folder: what is before the name
        lea     (sv_rundir).w,a1
        move.w  #127-1,d0
.dir:   cmp.l   a2,a0
        beq.s   .dirend
        move.b  (a0)+,(a1)+
        dbf     d0,.dir
.dirend:
        clr.b   (a1)
        move.l  #sv_rundir,d1
        moveq   #HOST_SETDIR,d0
        bsr     host_call
        move.l  a2,a0
        tst.l   d0                      ; a folder it may not go to: the whole path, for its error
        bpl.s   .go
        lea     (sv_runpath).w,a0
.go:    bsr     run_program
        movem.l (sp)+,d0-d1/a0-a2
        rts

; ROM_RUN: A0 = the path of a program from the drive's top. It starts instead of the caller,
; which starts again when it ends. Returns only if it cannot (D0 = the error).
f_run:  tst.l   (sv_exitsp).w
        beq.s   .none
        move.l  a0,a1                   ; there, as "/path", in sv_next
        cmp.b   #'/',(a1)
        bne.s   .lead
        addq.l  #1,a1
.lead:  lea     (sv_next).w,a2
        move.b  #'/',(a2)+
        move.w  #254-1,d0
.copy:  move.b  (a1)+,(a2)+
        dbeq    d0,.copy
        clr.b   (a2)
        move.l  #sv_next,d1             ; is it there?
        moveq   #0,d2
        moveq   #HOST_OPEN,d0
        bsr     host_call
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d1
        moveq   #HOST_CLOSE,d0
        bsr     host_call
        lea     (sv_rundir).w,a1        ; the caller becomes the shell: its folder and its name
        lea     (sv_shell).w,a2
.sdir:  move.b  (a1)+,(a2)+
        bne.s   .sdir
        subq.l  #1,a2
        lea     (sv_full).w,a1
.sname: move.b  (a1)+,(a2)+
        bne.s   .sname
        st      (sv_chain).w
        moveq   #0,d0
        bra     program_exit
.fail:  clr.b   (sv_next).w
        rts
.none:  moveq   #-1,d0
        rts

; A1 = a string → A1 = its zero byte
str_end:
.find:  tst.b   (a1)+
        bne.s   .find
        subq.l  #1,a1
        rts

; → D0 = how many entries the folder has, or a negative error (no drive)
list_count:
        movem.l d1-d3,-(sp)
        moveq   #0,d2
.count: move.l  #sv_dir,d1
        move.l  #sv_name,d3
        moveq   #HOST_DIRENTRY,d0
        bsr     host_call
        tst.l   d0
        bmi.s   .done
        beq.s   .end
        addq.l  #1,d2
        bra.s   .count
.end:   move.l  d2,(sv_count).w
        move.l  d2,d0
.done:  movem.l (sp)+,d1-d3
        rts

; D0 = an entry → its name in sv_name, D0 = the length
list_entry:
        movem.l d1-d3,-(sp)
        move.l  d0,d2
        move.l  #sv_dir,d1
        move.l  #sv_name,d3
        moveq   #HOST_DIRENTRY,d0
        bsr     host_call
        movem.l (sp)+,d1-d3
        rts

; Keeps the chosen entry among the rows shown
list_scroll:
        move.l  (sv_sel).w,d0
        cmp.l   (sv_top).w,d0
        bge.s   .below
        move.l  d0,(sv_top).w
.below: sub.l   #LIST_ROWS-1,d0
        cmp.l   (sv_top).w,d0
        ble.s   .ok
        move.l  d0,(sv_top).w
.ok:    rts

; The whole screen: the title, the folder, the list, the keys, and what the last program did
list_screen:
        movem.l d0-d3/a0,-(sp)
        bsr     cls
        bsr     boot_screen
        moveq   #COL_LIGHTGRAY,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        moveq   #2,d1
        moveq   #6,d2
        bsr     locate
        lea     txt_drive(pc),a0
        bsr     print
        moveq   #COL_WHITE,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        lea     (sv_dir).w,a0
        bsr     print
        moveq   #2,d1
        moveq   #LIST_TOP+LIST_ROWS+2,d2
        bsr     locate
        moveq   #COL_LIGHTGRAY,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        lea     txt_keys(pc),a0
        bsr     print
        ; what the last program did
        move.w  (sv_lastkind).w,d0
        beq.s   .quiet
        clr.w   (sv_lastkind).w
        moveq   #2,d1
        moveq   #LIST_TOP+LIST_ROWS+4,d2
        bsr     locate
        moveq   #COL_LIGHTGRAY,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        cmp.w   #1,d0
        bne.s   .failed
        lea     txt_ended(pc),a0
        bsr     print
        move.l  (sv_last).w,d1
        bsr     print_dec
        moveq   #')',d1
        bsr     put_char
        bra.s   .quiet
.failed:
        moveq   #COL_RED,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        lea     txt_load1(pc),a0
        bsr     print
        lea     (sv_full).w,a0
        bsr     print
        lea     txt_load2(pc),a0
        bsr     print
        move.l  (sv_last).w,d0
        bsr     error_text
        bsr     print
.quiet: bsr     list_draw
        movem.l (sp)+,d0-d3/a0
        rts

; The rows of the list, the chosen one marked
list_draw:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7                   ; the row
.row:   move.l  (sv_top).w,d6
        add.l   d7,d6                   ; the entry
        moveq   #LIST_LEFT-2,d1
        move.l  d7,d2
        add.l   #LIST_TOP,d2
        bsr     locate
        moveq   #COL_WHITE,d1
        moveq   #COL_BLACK,d2
        cmp.l   (sv_count).w,d6
        bhs.s   .empty
        move.l  d6,d0
        bsr     list_entry
        lea     (sv_name).w,a0
        moveq   #COL_WHITE,d1
        cmp.b   #'/',-1(a0,d0.l)
        bne.s   .file
        moveq   #COL_LIGHTBLUE,d1       ; folders
.file:  moveq   #COL_BLACK,d2
        cmp.l   (sv_sel).w,d6
        bne.s   .colour
        moveq   #COL_WHITE,d1               ; the chosen one: reversed
        moveq   #COL_LIGHTBLUE,d2
.colour:
        bsr     set_color
        moveq   #' ',d1
        bsr     put_char
        bsr     put_char
        lea     (sv_name).w,a0
        bsr     print
        bra.s   .pad
.empty: bsr     set_color
        tst.l   (sv_count).w
        bne.s   .pad
        tst.l   d7
        bne.s   .pad
        moveq   #COL_LIGHTGRAY,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        lea     txt_none(pc),a0
        bsr     print
.pad:   moveq   #' ',d1                 ; to the list's right edge
        move.w  (sv_curx).w,d0
        cmp.w   #LIST_LEFT+LIST_WIDTH,d0
        bhs.s   .next
        bsr     put_char
        bra.s   .pad
.next:  addq.l  #1,d7
        cmp.l   #LIST_ROWS,d7
        blo     .row
        moveq   #COL_LIGHTGRAY,d1
        moveq   #COL_BLACK,d2
        bsr     set_color
        movem.l (sp)+,d0-d7/a0
        rts

; A0 = a program's path: loaded at PROGRAM_BASE → D0 = 0 or an error; sv_progend after it
load_program:
        move.l  a1,-(sp)
        lea     PROGRAM_BASE,a1
        move.l  d1,-(sp)
        move.l  #PROGRAM_STACK-STACK_RESERVE-PROGRAM_BASE,d1
        bsr.s   load_at
        move.l  (sp)+,d1
        tst.l   d0
        bmi.s   .out
        add.l   #PROGRAM_BASE+1,d0      ; first free address, even
        and.b   #$FE,d0
        move.l  d0,(sv_progend).w
        moveq   #0,d0
.out:   move.l  (sp)+,a1
        rts

; A0 = a program's path, A1 = where it goes (even), D1 = the room there: loaded, its BSS cleared,
; and moved to that address (its relocation table read after it, in the room)
; → D0 = how much of the room it takes (text, data and BSS), or an error
load_at:
        movem.l d1-d7/a0-a4,-(sp)
        move.l  a1,a3                   ; where
        move.l  d1,a4                   ; the room
        move.l  a0,d1
        moveq   #0,d2                   ; read mode
        moveq   #HOST_OPEN,d0
        bsr     host_call
        tst.l   d0
        bmi     .out
        move.l  d0,d6                   ; the handle

        ; The header: $601A, text size, data size, BSS size, symbol size,
        ; two reserved longs and the absolute flag ($1A).
        move.l  d6,d1
        move.l  #sv_header,d2
        moveq   #28,d3
        moveq   #HOST_READ,d0
        bsr     host_call
        moveq   #ERR_NOT_PROGRAM,d7
        cmp.l   #28,d0
        bne     .close
        lea     (sv_header).w,a2
        cmp.w   #$601A,(a2)
        bne     .close

        move.l  2(a2),d4                ; text + data
        add.l   6(a2),d4
        bcs     .close
        move.l  d4,d5                   ; + BSS
        add.l   10(a2),d5
        bcs     .close
        moveq   #ERR_TOO_BIG,d7
        cmp.l   a4,d5
        bhi     .close

        move.l  d6,d1                   ; text and data
        move.l  a3,d2
        move.l  d4,d3
        moveq   #HOST_READ,d0
        bsr     host_call
        moveq   #ERR_NOT_PROGRAM,d7
        cmp.l   d4,d0
        bne     .close

        lea     (a3,d4.l),a0            ; clear the BSS
        move.l  10(a2),d0
        move.l  d0,d1
        lsr.l   #2,d0
        bra.s   .bssl2
.bssl:  clr.l   (a0)+
.bssl2: subq.l  #1,d0
        bcc.s   .bssl
        and.w   #3,d1
        bra.s   .bssb2
.bssb:  clr.b   (a0)+
.bssb2: dbf     d1,.bssb

        move.l  d5,d7                   ; (what it takes: the answer, unless something fails)
        tst.w   26(a2)                  ; absolute program: no relocation
        bne     .close

        move.l  d6,d1                   ; skip the symbols
        move.l  14(a2),d2
        moveq   #1,d3
        moveq   #HOST_SEEK,d0
        bsr     host_call
        tst.l   d0
        bmi     .failed

        ; The rest of the file is the relocation table. Read it after the BSS, in the room.
        lea     1(a3,d5.l),a1
        move.l  a1,d0
        and.b   #$FE,d0
        move.l  d0,a1
        move.l  a4,d3                   ; the room left, less the zero after it
        sub.l   a1,d3
        add.l   a3,d3
        subq.l  #1,d3
        moveq   #ERR_TOO_BIG,d0
        cmp.l   #4,d3
        blt     .failed
        move.l  d6,d1
        move.l  a1,d2
        moveq   #HOST_READ,d0
        bsr     host_call
        tst.l   d0
        bmi.s   .failed
        cmp.l   #4,d0
        blo.s   .close                  ; no table
        clr.b   (a1,d0.l)               ; the table always ends with a zero

        ; The first long: the offset of the first address, 0 = none.
        ; Then one byte per address: the distance to the next, 1 = move on 254 bytes, 0 = end.
        move.l  (a1)+,d0
        beq.s   .close
        moveq   #ERR_NOT_PROGRAM,d7
        cmp.l   d4,d0
        bhs.s   .close
        move.l  a3,a0
        move.l  a0,d1                   ; the load address is added
        lea     -4(a0,d4.l),a2          ; the last address allowed
        add.l   d0,a0
.fix:   cmp.l   a2,a0
        bhi.s   .close
        add.l   d1,(a0)
.next:  moveq   #0,d0
        move.b  (a1)+,d0
        beq.s   .reloc_ok
        cmp.b   #1,d0
        bne.s   .step
        lea     254(a0),a0
        bra.s   .next
.step:  add.l   d0,a0
        bra.s   .fix
.reloc_ok:
        move.l  d5,d7
        bra.s   .close
.failed:
        move.l  d0,d7

.close: move.l  d6,d1
        moveq   #HOST_CLOSE,d0
        bsr     host_call
        move.l  d7,d0
.out:   movem.l (sp)+,d1-d7/a0-a4
        rts

; 39 LoadAt: A0 = a program's path, A1 = where (even), D1 = the room there → D0 = what it takes, or
;   an error: a program loaded and moved to run there, as a part of the caller (an app in NovaOS)
f_load_at:
        bra     load_at

; Out: A0 = the text for error code D0.
error_text:
        move.l  d1,-(sp)
        lea     err_table(pc),a0
.find:  move.w  (a0)+,d1                ; error code, 0 = end of the table
        beq.s   .unknown
        cmp.w   d0,d1
        beq.s   .found
        addq.l  #2,a0
        bra.s   .find
.found: move.w  (a0),d1
        lea     err_table(pc),a0
        add.w   d1,a0
        bra.s   .done
.unknown:
        lea     txt_err_unknown(pc),a0
.done:  move.l  (sp)+,d1
        rts

; D0 = command, D1–D3 = arguments. Out: D0 = result.
host_call:
        move.l  a0,-(sp)
        lea     HOST,a0
        move.l  d1,HOST_ARG0(a0)
        move.l  d2,HOST_ARG1(a0)
        move.l  d3,HOST_ARG2(a0)
        move.l  d0,HOST_CMD(a0)
        move.l  HOST_RESULT(a0),d0
        move.l  (sp)+,a0
        rts

; ============================================================================
; Interrupts and exceptions
; ============================================================================

vblank:
        move.l  #1<<IRQ_VBLANK,SYS+SYS_IRQ_PENDING ; acknowledge
        addq.l  #1,(sv_vblcount).w
        tst.l   (sv_vblhook).w
        beq.s   .done
        movem.l d0-d7/a0-a6,-(sp)
        move.l  (sv_vblhook).w,a0
        jsr     (a0)
        movem.l (sp)+,d0-d7/a0-a6
.done:  rte

; Unhandled exception: show the vector and PC, and stop the machine.
; The 68040 frame always starts with SR (word), PC (long), format/vector (word).
exception:
        move.w  #$2700,sr
        move.w  6(sp),d7
        and.w   #$0FFF,d7
        lsr.w   #2,d7                   ; vector number
        move.l  2(sp),d6                ; PC
        lea     SUPER_STACK,sp

        moveq   #COL_WHITE,d1
        moveq   #COL_RED,d2
        bsr     set_color
        tst.w   (sv_curx).w
        beq.s   .col0
        bsr     newline
.col0:  lea     txt_exc1(pc),a0
        bsr     print
        moveq   #0,d1
        move.w  d7,d1
        bsr     print_dec
        cmp.w   #2,d7
        blo.s   .noname
        cmp.w   #11,d7
        bhi.s   .noname
        lea     txt_paren(pc),a0
        bsr     print
        lea     exc_names(pc),a0
        move.w  d7,d0
        subq.w  #2,d0
        add.w   d0,d0
        add.w   (a0,d0.w),a0
        bsr     print
        moveq   #')',d1
        bsr     put_char
.noname:
        lea     txt_exc2(pc),a0
        bsr     print
        move.l  d6,d1
        moveq   #8,d2
        bsr     print_hex
        lea     txt_exc3(pc),a0
        bsr     print
.halt:  stop    #$2700
        bra.s   .halt

; ============================================================================
; TRAP #1 – the ROM API. D0 = function number, result in D0. Other registers are preserved.
; ============================================================================

trap1:
        cmp.l   #(functab_end-functab)/2,d0
        bhs.s   .bad
        movem.l d1-d7/a0-a6,-(sp)
        add.w   d0,d0
        lea     functab(pc),a6
        move.w  (a6,d0.w),d0
        jsr     (a6,d0.w)
        movem.l (sp)+,d1-d7/a0-a6
        rte
.bad:   moveq   #-1,d0
        rte

functab:
        dc.w    f_version-functab       ; 0  Version
        dc.w    f_put_char-functab      ; 1  PutChar      D1 = Unicode character
        dc.w    f_print-functab         ; 2  Print        A0 = UTF-8 string, zero-terminated
        dc.w    f_locate-functab        ; 3  Locate       D1 = column, D2 = row
        dc.w    f_cls-functab           ; 4  Cls
        dc.w    f_set_color-functab     ; 5  SetColor     D1 = text, D2 = background
        dc.w    f_wait_vbl-functab      ; 6  WaitVbl      → D0 = the vblank counter
        dc.w    f_print_hex-functab     ; 7  PrintHex     D1 = value, D2 = digits 1–8
        dc.w    f_print_dec-functab     ; 8  PrintDec     D1 = signed value
        dc.w    f_get_cursor-functab    ; 9  GetCursor    → D0 = column << 16 | row
        dc.w    f_set_vbl_hook-functab  ; 10 SetVblHook   A0 = routine or 0
        dc.w    f_open-functab          ; 11 Open         A0 = path, D1 = mode → handle
        dc.w    f_close-functab         ; 12 Close        D1 = handle
        dc.w    f_read-functab          ; 13 Read         D1 = handle, A0 = buffer, D2 = length → count
        dc.w    f_write-functab         ; 14 Write        D1 = handle, A0 = buffer, D2 = length → count
        dc.w    f_seek-functab          ; 15 Seek         D1 = handle, D2 = position, D3 = origin → position
        dc.w    f_exit-functab          ; 16 Exit         D1 = exit code
        dc.w    f_load-functab          ; 17 Load         A0 = path, A1 = buffer, D1 = max → count
        dc.w    f_music_play-functab    ; 18 MusicPlay    A0 = song, D1 = loop
        dc.w    f_music_stop-functab    ; 19 MusicStop
        dc.w    f_music_pos-functab     ; 20 MusicPos     → position << 16 | row, −1 = not playing
        dc.w    f_get_char-functab      ; 21 GetChar      D1 = 0: at once, ≠ 0: wait → character
        dc.w    f_run-functab           ; 22 Run          A0 = path from the drive's top: it runs, then the caller again
        dc.w    f_gfx_canvas-functab    ; 23 GfxCanvas    A0 = pixels, D1 = bytes a line, D2 = width, D3 = height
        dc.w    f_gfx_clip-functab      ; 24 GfxClip      D1, D2 = top left, D3, D4 = bottom right
        dc.w    f_gfx_fill-functab      ; 25 GfxFill      D1 = x, D2 = y, D3 = w, D4 = h, D5 = colour
        dc.w    f_gfx_frame-functab     ; 26 GfxFrame     the same, a frame
        dc.w    f_gfx_text-functab      ; 27 GfxText      A0 = text, D1 = x, D2 = y, D3 = colour, D4 = style → x after
        dc.w    f_gfx_text_width-functab ; 28 GfxTextWidth A0 = text, D1 = style → width
        dc.w    f_gfx_picture-functab   ; 29 GfxPicture   A0 = pixels, D1 = x, D2 = y, D3 = w, D4 = h
        dc.w    f_gui_button-functab    ; 30 GuiButton    A0 = label, D1 = x, D2 = y, D3 = w, D4 = h, D5 = default
        dc.w    f_gui_theme-functab     ; 31 GuiTheme     A0 = 8 colours or 0 → the theme's address
        dc.w    f_gui_segments-functab  ; 32 GuiSegments  A0 = labels, D1 = x, D2 = y, D3 = each w, D4 = h, D5 = chosen
        dc.w    f_gui_checkbox-functab  ; 33 GuiCheckbox  A0 = label, D1 = x, D2 = y, D5 = ticked → width
        dc.w    f_gui_slider-functab    ; 34 GuiSlider    D1 = x, D2 = y, D3 = w, D5 = value 0–1000
        dc.w    f_gui_field-functab     ; 35 GuiField     A0 = text, D1 = x, D2 = y, D3 = w, D4 = h, D5 = cursor
        dc.w    f_gui_list_row-functab  ; 36 GuiListRow   A0 = text, D1 = x, D2 = y, D3 = w, D4 = h, D5 = kind
        dc.w    f_gui_stepper-functab   ; 37 GuiStepper   A0 = text, D1 = x, D2 = y, D3 = w, D4 = h
        dc.w    f_gui_hit-functab       ; 38 GuiHit       D1–D4 = a rectangle, D5, D6 = a point → 1 in it
        dc.w    f_load_at-functab       ; 39 LoadAt       A0 = path, A1 = where, D1 = room → what it takes
        dc.w    f_form_draw-functab     ; 40 FormDraw     A0 = form, A1 = values, D1 = the field with the cursor
        dc.w    f_form_hit-functab      ; 41 FormHit      A0 = form, D1, D2 = a point → part << 16 | id
        dc.w    f_form_find-functab     ; 42 FormFind     A0 = form, D1 = id → its control, or 0
        dc.w    f_gfx_canvas_get-functab ; 43 GfxCanvasGet D1 = 0 pixels, 1 bytes a line, 2 width, 3 height
        dc.w    f_music_mute-functab    ; 44 MusicMute    D1 = the channels not heard (bit n: channel n)
        dc.w    f_music_speed-functab   ; 45 MusicSpeed   D1 = speed, D2 = tempo (0: as they are)
        dc.w    f_alert-functab         ; 46 Alert        A0 = message, A1 = buttons, A2 = title, D1 = icon → button
        dc.w    f_alert_draw-functab    ; 47 AlertDraw    D1, D2 = where, D3 = the button pressed
        dc.w    f_alert_hit-functab     ; 48 AlertHit     D1, D2 = a point in the box → its button
        dc.w    f_alert_hook-functab    ; 49 AlertHook    A0 = what shows alerts instead, or 0
        dc.w    f_mem_alloc-functab     ; 50 MemAlloc     D1 = bytes (−1 the most), D2 bit 0 cleared → D0
        dc.w    f_mem_free-functab      ; 51 MemFree      A0 = a block MemAlloc gave
        dc.w    f_mem_hook-functab      ; 52 MemHook      A0 = what gives memory instead, or 0
        dc.w    f_form_text-functab     ; 53 FormText     A0 = a form, D1 = an id, A1 = its text
        dc.w    f_gui_radio-functab     ; 54 GuiRadio     A0 = label, D1, D2 = place, D5 chosen
        dc.w    f_gui_popup-functab     ; 55 GuiPopup     A0 = text, D1–D4 = place and size
        dc.w    f_gui_progress-functab  ; 56 GuiProgress  D1–D4 = place and size, D5 = 0–1000
        dc.w    f_app_window-functab    ; 57 AppWindow    D1 = its number, D2 × D3, A0 = title, D4 modal
        dc.w    f_app_winclose-functab  ; 58 AppWinClose  D1 = its number (0: all, the app ends)
        dc.w    f_app_winhook-functab   ; 59 AppWinHook   A0 = what opens them, or 0
        dc.w    f_gui_fieldkey-functab  ; 60 GuiFieldKey  A0 = text, D4 = room, D5 = cursor, D1–D3 a key
        dc.w    f_gui_field_hit-functab ; 61 GuiFieldHit  A0 = text, D1 = x, D2 = press x, D3 = w, D5 = cursor
        dc.w    f_font_text-functab     ; 62 FontText     A0 = text, A1 = font, D1 = x, D2 = y, D3 = colour, D4 = style
        dc.w    f_font_text_width-functab ; 63 FontTextWidth A0 = text, A1 = font, D1 = style → width
        dc.w    f_console_font-functab  ; 64 ConsoleFont  A0 = an 8 × 8 font, or 0 the ROM's
        dc.w    f_music_sync-functab    ; 65 MusicSync    D1 = 0 the markers, 1–255 an instrument, $101–$110 a pad
        dc.w    f_gui_font-functab      ; 66 GuiFont      A0 = a font 10 rows high at most, or 0 the ROM's
        dc.w    f_print_ask-functab     ; 67 PrintAsk     D1 = pages, D2 = the page shown, A1 = 0 or six bytes → 1 print, 0 not
        dc.w    f_print_hook-functab    ; 68 PrintHook    A0 = what shows Print's sheet, or 0
        dc.w    f_gui_shape-functab     ; 69 GuiShape     D1 = 0 round, 1 square, 2 raised, D2 = light, D3 = dark
functab_end:

f_version:
        move.l  #ROM_VERSION,d0
        rts
f_put_char:
        bsr     put_char
        bra.s   ok
f_print:
        bsr     print
        bra.s   ok
f_locate:
        bsr     locate
        bra.s   ok
f_cls:
        bsr     cls
        bra.s   ok
f_set_color:
        bsr     set_color
        bra.s   ok
f_wait_vbl:
        bra     wait_vbl
f_print_hex:
        bsr     print_hex
        bra.s   ok
f_print_dec:
        bsr     print_dec
        bra.s   ok
f_get_cursor:
        move.w  (sv_curx).w,d0
        swap    d0
        move.w  (sv_cury).w,d0
        rts
f_set_vbl_hook:
        move.l  a0,(sv_vblhook).w
ok:     moveq   #0,d0
        rts
f_open:
        move.l  d1,d2
        move.l  a0,d1
        moveq   #HOST_OPEN,d0
        bra     host_call
f_close:
        moveq   #HOST_CLOSE,d0
        bra     host_call
f_read:
        moveq   #HOST_READ,d0
        bra.s   f_transfer
f_write:
        moveq   #HOST_WRITE,d0
f_transfer:
        move.l  d2,d3
        move.l  a0,d2
        bra     host_call
f_seek:
        moveq   #HOST_SEEK,d0
        bra     host_call
f_exit:
        tst.l   (sv_exitsp).w
        beq.s   .none
        move.l  d1,d0
        bra     program_exit
.none:  moveq   #-1,d0
        rts
f_load:
        move.l  a1,a2
        move.l  d1,d4
        move.l  a0,d1
        moveq   #0,d2                   ; read mode
        moveq   #HOST_OPEN,d0
        bsr     host_call
        tst.l   d0
        bmi.s   .done
        move.l  d0,d5
        move.l  d5,d1
        move.l  a2,d2
        move.l  d4,d3
        moveq   #HOST_READ,d0
        bsr     host_call
        move.l  d0,d4
        move.l  d5,d1
        moveq   #HOST_CLOSE,d0
        bsr     host_call
        move.l  d4,d0
.done:  rts
f_music_play:
        bra     music_play
f_music_stop:
        bsr     music_halt
        moveq   #0,d0
        rts
f_music_pos:
        bra     music_position
f_music_mute:
        move.l  d1,(m_mute).w
        moveq   #0,d0
        rts
f_music_speed:
        bra     music_speed
f_music_sync:
        bra     music_sync
f_get_char:
        move.l  INP+INP_CHAR,d0
        bne.s   .done
        tst.l   d1
        beq.s   .done
        bsr     wait_vbl
        bra.s   f_get_char
.done:  rts

; ============================================================================
; The text screen. All routines preserve registers except where a result is given.
; ============================================================================

; Waits for the next vblank. Out: D0 = the vblank counter.
wait_vbl:
        move.l  (sv_vblcount).w,d0
.wait:  move.w  #$2700,sr                       ; interrupts wait while we look, and STOP lets them in: a vblank between the
        cmp.l   (sv_vblcount).w,d0              ; two would otherwise be slept through until the next interrupt
        bne.s   .new
        stop    #$2000
        bra.s   .wait
.new:   move.w  #$2000,sr
        move.l  (sv_vblcount).w,d0
        rts

; D1 = text colour, D2 = background colour.
set_color:
        move.b  d1,(sv_fg).w
        move.b  d2,(sv_bg).w
        rts

; D1 = column, D2 = row. Values outside the screen are clamped to the edge.
locate:
        movem.l d1-d2,-(sp)
        tst.w   d1
        bpl.s   .x1
        moveq   #0,d1
.x1:    cmp.w   #TEXT_COLS-1,d1
        ble.s   .x2
        moveq   #TEXT_COLS-1,d1
.x2:    tst.w   d2
        bpl.s   .y1
        moveq   #0,d2
.y1:    cmp.w   #TEXT_ROWS-1,d2
        ble.s   .y2
        moveq   #TEXT_ROWS-1,d2
.y2:    move.w  d1,(sv_curx).w
        move.w  d2,(sv_cury).w
        movem.l (sp)+,d1-d2
        rts

; Clears the screen with the background colour and moves the cursor home.
cls:
        movem.l d0-d1/a0,-(sp)
        move.l  (sv_screen).w,a0
        bsr     bg_long
        move.w  #SCREEN_W*SCREEN_H/16-1,d1
.fill:  move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        dbf     d1,.fill
        clr.l   (sv_curx).w             ; column and row
        movem.l (sp)+,d0-d1/a0
        rts

; Out: D0 = the background colour in all four bytes.
bg_long:
        move.l  d1,-(sp)
        moveq   #0,d0
        move.b  (sv_bg).w,d0
        move.l  d0,d1
        lsl.l   #8,d1
        or.l    d1,d0
        move.l  d0,d1
        swap    d1
        or.l    d1,d0
        move.l  (sp)+,d1
        rts

; Prints a zero-terminated UTF-8 string. A0 = the string.
; Characters outside Latin-1 and malformed sequences become '?'.
print:
        movem.l d0-d2/a0,-(sp)
.next:  moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   .done
        bpl.s   .put                    ; ASCII
        move.b  d1,d0
        and.b   #$E0,d0
        cmp.b   #$C0,d0
        bne.s   .bad                    ; a 3–4 byte sequence or a stray continuation byte
        move.b  (a0),d0                 ; two-byte sequence: U+0080–U+07FF
        move.b  d0,d2
        and.b   #$C0,d2
        cmp.b   #$80,d2
        bne.s   .bad
        addq.l  #1,a0
        and.w   #$1F,d1
        lsl.w   #6,d1
        and.w   #$3F,d0
        or.w    d0,d1
        bra.s   .put
.bad:   moveq   #'?',d1
.skip:  move.b  (a0),d0                 ; skip continuation bytes
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .put
        addq.l  #1,a0
        bra.s   .skip
.put:   bsr     put_char
        bra.s   .next
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Prints a character. D1.L = Unicode code point.
; Control characters: 8 backspace, 9 tab, 10 new line, 12 clear screen, 13 carriage return.
put_char:
        movem.l d0-d1,-(sp)
        cmp.l   #32,d1
        bhs.s   .glyph
        cmp.b   #10,d1
        beq.s   .lf
        cmp.b   #13,d1
        beq.s   .cr
        cmp.b   #8,d1
        beq.s   .bs
        cmp.b   #9,d1
        beq.s   .tab
        cmp.b   #12,d1
        beq.s   .ff
        bra.s   .done                   ; other control characters are ignored
.glyph: cmp.l   #255,d1
        bls.s   .latin1
        moveq   #'?',d1
.latin1:
        cmp.w   #TEXT_COLS,(sv_curx).w
        blo.s   .draw
        bsr     newline                 ; delayed line wrap
.draw:  bsr     draw_glyph
        addq.w  #1,(sv_curx).w
        bra.s   .done
.lf:    bsr     newline
        bra.s   .done
.cr:    clr.w   (sv_curx).w
        bra.s   .done
.bs:    move.w  (sv_curx).w,d0
        beq.s   .done
        cmp.w   #TEXT_COLS,d0
        bls.s   .bs1
        moveq   #TEXT_COLS,d0
.bs1:   subq.w  #1,d0
        move.w  d0,(sv_curx).w
        bra.s   .done
.tab:   move.w  (sv_curx).w,d0
        addq.w  #8,d0
        and.w   #~7,d0
        cmp.w   #TEXT_COLS,d0
        bhs.s   .lf
        move.w  d0,(sv_curx).w
        bra.s   .done
.ff:    bsr     cls
.done:  movem.l (sp)+,d0-d1
        rts

; The cursor to the start of the next line. Scrolls the screen on the last line.
newline:
        clr.w   (sv_curx).w
        addq.w  #1,(sv_cury).w
        cmp.w   #TEXT_ROWS,(sv_cury).w
        blo.s   .done
        bsr     scroll
        move.w  #TEXT_ROWS-1,(sv_cury).w
.done:  rts

; Moves the whole text screen up one line and clears the bottom one.
scroll:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  (sv_screen).w,a1
        lea     SCREEN_W*8(a1),a0
        move.w  #SCREEN_W*(SCREEN_H-8)/32-1,d1
.copy:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        dbf     d1,.copy
        bsr     bg_long
        move.w  #SCREEN_W*8/16-1,d1
.clear: move.l  d0,(a1)+
        move.l  d0,(a1)+
        move.l  d0,(a1)+
        move.l  d0,(a1)+
        dbf     d1,.clear
        movem.l (sp)+,d0-d1/a0-a1
        rts

; Out: A0 = the address of the cursor's character cell. Column 80 counts as 79.
cell_address:
        move.l  d0,-(sp)
        move.w  (sv_cury).w,d0
        mulu.w  #SCREEN_W*8,d0
        move.l  (sv_screen).w,a0
        add.l   d0,a0
        move.w  (sv_curx).w,d0
        cmp.w   #TEXT_COLS-1,d0
        bls.s   .clamped
        moveq   #TEXT_COLS-1,d0
.clamped: lsl.w   #3,d0
        add.w   d0,a0
        move.l  (sp)+,d0
        rts

; Draws character D1 (0–255) at the cursor in the current colours.
draw_glyph:
        movem.l d0-d5/a0-a1,-(sp)
        bsr     cell_address
        and.w   #$FF,d1
        bsr     console_letter
        move.b  (sv_fg).w,d4
        move.b  (sv_bg).w,d5
        moveq   #8-1,d2
.row:   move.b  (a1)+,d0
        moveq   #8-1,d3
.px:    add.b   d0,d0
        bcc.s   .bg
        move.b  d4,(a0)+
        dbf     d3,.px
        bra.s   .next
.bg:    move.b  d5,(a0)+
        dbf     d3,.px
.next:  lea     SCREEN_W-8(a0),a0
        dbf     d2,.row
        movem.l (sp)+,d0-d5/a0-a1
        rts

; D1 = a character (0–255) → A1 = its 8 rows: the console's font's (ConsoleFont), else the ROM's
console_letter:
        movem.l d0-d1,-(sp)
        move.l  (sv_confont).w,d0
        beq.s   .rom
        move.l  d0,a1
        move.w  d1,d0
        sub.w   FNT_FIRST(a1),d0
        bmi.s   .rom
        cmp.w   FNT_COUNT(a1),d0
        bhs.s   .rom
        move.w  FNT_COUNT(a1),d1                ; its rows: after the widths (even)
        addq.w  #1,d1
        and.w   #$FFFE,d1
        add.w   #FNT_WIDTHS,d1
        add.w   d1,a1
        lsl.w   #3,d0
        add.w   d0,a1
        movem.l (sp)+,d0-d1
        rts
.rom:   lea     font(pc),a1
        lsl.w   #3,d1
        add.w   d1,a1
        movem.l (sp)+,d0-d1
        rts

; 64 ConsoleFont: A0 = an 8 × 8 font (.n68f: 8 rows, a byte each, every letter 8 wide), or 0: the ROM's.
;   PutChar, Print and the rest draw its letters (those it lacks the ROM's) → D0 = 0, −1 if it is not one
f_console_font:
        move.l  a0,d0
        beq.s   .set
        cmp.l   #'N68F',(a0)
        bne.s   .not
        cmp.w   #8,FNT_H(a0)
        bne.s   .not
        cmp.w   #1,FNT_RB(a0)
        bne.s   .not
        cmp.w   #8,FNT_FIXED(a0)
        bne.s   .not
.set:   move.l  a0,(sv_confont).w
        moveq   #0,d0
        rts
.not:   moveq   #-1,d0
        rts

; Fills the cursor's character cell with colour D1.
fill_cell:
        movem.l d0/d2/a0,-(sp)
        bsr     cell_address
        moveq   #8-1,d0
.row:   moveq   #8-1,d2
.px:    move.b  d1,(a0)+
        dbf     d2,.px
        lea     SCREEN_W-8(a0),a0
        dbf     d0,.row
        movem.l (sp)+,d0/d2/a0
        rts

; Prints D1 in hex with D2 digits (1–8, clamped).
print_hex:
        movem.l d0-d3/a0,-(sp)
        move.l  d1,d0
        move.l  d2,d3
        subq.l  #1,d3
        cmp.l   #7,d3
        bls.s   .ok
        moveq   #7,d3
.ok:    lea     hex_digits(pc),a0
.digit: move.w  d3,d2
        lsl.w   #2,d2
        move.l  d0,d1
        lsr.l   d2,d1
        and.l   #$F,d1
        move.b  (a0,d1.w),d1
        bsr     put_char
        dbf     d3,.digit
        movem.l (sp)+,d0-d3/a0
        rts

; Prints D1 as a signed decimal number.
print_dec:
        movem.l d0-d3,-(sp)
        move.l  d1,d0
        bpl.s   .pos
        moveq   #'-',d1
        bsr     put_char
        neg.l   d0                      ; $80000000 comes out right as an unsigned number
.pos:   moveq   #0,d3
.div:   divul.l #10,d2:d0               ; d0 = d0/10, d2 = remainder
        add.w   #'0',d2
        move.w  d2,-(sp)
        addq.w  #1,d3
        tst.l   d0
        bne.s   .div
.out:   moveq   #0,d1
        move.w  (sp)+,d1
        bsr     put_char
        subq.w  #1,d3
        bne.s   .out
        movem.l (sp)+,d0-d3
        rts

; ============================================================================
; Data
; ============================================================================

base_palette:
        dc.l    $FF0B0E1A               ; 0  black (almost, bluish)
        dc.l    $FF1D2B53               ; 1  dark blue
        dc.l    $FF2E5FD0               ; 2  blue
        dc.l    $FF5FA8FF               ; 3  light blue
        dc.l    $FF2EC4C4               ; 4  cyan
        dc.l    $FF1E7A3C               ; 5  dark green
        dc.l    $FF4CC85A               ; 6  green
        dc.l    $FFF2D64B               ; 7  yellow
        dc.l    $FFF08A2E               ; 8  orange
        dc.l    $FFE0453A               ; 9  red
        dc.l    $FFF27BB0               ; 10 pink
        dc.l    $FF8A4FD8               ; 11 purple
        dc.l    $FF7A5233               ; 12 brown
        dc.l    $FF5A6170               ; 13 grey
        dc.l    $FFA9B1C0               ; 14 light grey
        dc.l    $FFF4F6FA               ; 15 white

hex_digits:
        dc.b    "0123456789ABCDEF"

exc_names:
        dc.w    .n2-exc_names, .n3-exc_names, .n4-exc_names, .n5-exc_names
        dc.w    .n6-exc_names, .n7-exc_names, .n8-exc_names, .n9-exc_names
        dc.w    .n10-exc_names, .n11-exc_names
.n2:    dc.b    "bus error",0
.n3:    dc.b    "address error",0
.n4:    dc.b    "illegal instruction",0
.n5:    dc.b    "zero divide",0
.n6:    dc.b    "CHK",0
.n7:    dc.b    "TRAPV",0
.n8:    dc.b    "privilege violation",0
.n9:    dc.b    "trace",0
.n10:   dc.b    "line A",0
.n11:   dc.b    "line F",0

txt_novaos:     dc.b    "system/novaos.n68",0
txt_title:      dc.b    "N O V A   6 8",0
txt_machine:    dc.b    "68040 · 100 MHz · 128 MB RAM",0
txt_rom:        dc.b    "System ROM 0.22",0
txt_ready:      dc.b    "Ready.",0
txt_drive:      dc.b    "The drive: /",0
txt_keys:       dc.b    "Up/Down choose · Return starts or opens · Backspace goes back",0
txt_none:       dc.b    "  (no programs here)",0
txt_ended:      dc.b    "The program ended (code ",0
txt_exc1:       dc.b    "*** Exception ",0
txt_paren:      dc.b    " (",0
txt_exc2:       dc.b    " at $",0
txt_exc3:       dc.b    " ***",0
txt_exit:       dc.b    "Program exited with code ",0
txt_exit2:      dc.b    ".",10,0
txt_load1:      dc.b    "Could not start ",0
txt_load2:      dc.b    ": ",0
        even                            ; the label must sit on the word data

err_table:
        dc.w    ERR_NOT_FOUND,.e1-err_table
        dc.w    ERR_ACCESS,.e3-err_table
        dc.w    ERR_IO,.e5-err_table
        dc.w    ERR_NO_DRIVE,.e7-err_table
        dc.w    ERR_NOT_PROGRAM,.e20-err_table
        dc.w    ERR_TOO_BIG,.e21-err_table
        dc.w    ERR_NOT_SONG,.e22-err_table
        dc.w    0
.e1:    dc.b    "file not found",0
.e3:    dc.b    "access denied",0
.e5:    dc.b    "read error",0
.e7:    dc.b    "no drive mounted",0
.e20:   dc.b    "not a Nova 68 program",0
.e21:   dc.b    "the program does not fit in RAM",0
.e22:   dc.b    "not a Nova 68 song",0
txt_err_unknown:
        dc.b    "unknown error",0
        even

        include "music.s"
        include "gui.s"
        include "alert.s"
        include "memory.s"

; The system font: 256 characters (Latin-1) × 8 bytes, bit 7 = leftmost pixel.
font:
        include "font8x8.s"
